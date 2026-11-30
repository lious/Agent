import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_assets/craft/signed_import/importer.dart';
import 'package:studio_assets/craft/signed_import/retrieve.dart';
import 'package:studio_assets/craft/signed_import/shelf.dart';
import 'package:studio_assets/craft/signed_import/shelf_io.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

import 'backend_test.dart' show backend;
import 'fixture.dart';

Matcher fails(String part) => throwsA(
  isA<StudioException>().having(
    (x) => x.code,
    'code',
    equals('SKILL_IMPORT_$part'),
  ),
);

void main() {
  final crypto = backend();
  late FixtureSigner signer;
  late BuildTimeSignaturePolicy pinned;
  late ImportUserActionPort ui;
  late ImportAppSnapshot state;
  late MemorySkillShelf shelf;
  late FilmSkillRepository importer;

  ImportAppSnapshot snapshot({
    Set<String> grants = const {'media.analyze'},
    Map<String, dynamic>? namespace,
  }) => ImportAppSnapshot(
    profile: AppProfile(appId: 'studio', region: 'test', features: {}),
    namespace: namespace ?? ns,
    policy: pinned,
    nowSeconds: 100,
    clockConfident: true,
    installedAllowlist: {'media.analyze'},
    sessionGrant: grants,
    branchScope: {'media.analyze'},
  );

  SkillShelfRecord installPack({
    required String id,
    String title = '测试镜头',
    List<String> tags = const [],
    List<String> uses = const [],
    List<String> counters = const [],
    List<String> tools = const ['media.analyze'],
  }) {
    final pack = PackFixture();
    pack.film['id'] = id;
    pack.film['title'] = title;
    pack.film['tags'] = tags;
    pack.film['narrativeUses'] = uses;
    pack.film['counterExamples'] = counters;
    pack.film['requiredTools'] = tools;
    pack.manifest['requiredTools'] = tools;
    pack.payloadSkillId = id;
    pack.payloadVersion = pack.film['version'] as String;
    final bytes = pack.envelope([signer]);
    final report = importer.importPack(
      SkillReadToken.capture(bytes),
      ns,
      state.policy,
    );
    importer.acknowledge(ui.explicitPreviewConsent(report.previewId));
    return importer.install(ui.explicitInstallConsent(report.previewId));
  }

  setUp(() {
    signer = FixtureSigner(0);
    pinned = BuildTimeSignaturePolicy(policy([signer]));
    state = snapshot();
    ui = ImportUserActionPort.forTrustedUi();
    shelf = MemorySkillShelf();
    importer = FilmSkillRepository(crypto, () => state, ui, shelf: shelf);
  });
  tearDown(() => signer.dispose());

  test('verified installed pack is retrieved by title or tag', () {
    installPack(id: 'camera.alpha', title: '测试镜头', tags: ['lens', 'close-up']);
    final byTitle = importer.retrieve(SkillRetrieveQuery(text: '测试'));
    expect(byTitle, hasLength(1));
    expect(byTitle.single.skillId, 'camera.alpha');
    expect(byTitle.single.executionAuthority, isFalse);
    expect(byTitle.single.privilegeEnlarged, isFalse);
    expect(byTitle.single.documentWrites, 0);
    expect(byTitle.single.tags, ['lens', 'close-up']);
    final byTag = importer.retrieve(SkillRetrieveQuery(tags: ['lens']));
    expect(byTag.single.skillId, 'camera.alpha');
  });

  test(
    'acknowledgment alone, or a repository without a shelf, returns no hits',
    () {
      final pack = PackFixture();
      final bytes = pack.envelope([signer]);
      final report = importer.importPack(
        SkillReadToken.capture(bytes),
        ns,
        state.policy,
      );
      importer.acknowledge(ui.explicitPreviewConsent(report.previewId));
      expect(importer.retrieve(SkillRetrieveQuery()), isEmpty);
      final bareUi = ImportUserActionPort.forTrustedUi();
      final bare = FilmSkillRepository(crypto, () => state, bareUi);
      expect(bare.retrieve(SkillRetrieveQuery(text: '测试')), isEmpty);
    },
  );

  test(
    'cross-namespace snapshot and missing-tool grants filter a pack out',
    () {
      installPack(id: 'camera.alpha', title: '测试镜头', tags: ['lens']);
      expect(importer.retrieve(SkillRetrieveQuery()), hasLength(1));
      state = snapshot(
        namespace: {
          'appId': 'studio',
          'tenantId': 'test',
          'workspaceId': 'other',
        },
      );
      expect(importer.retrieve(SkillRetrieveQuery()), isEmpty);
      state = snapshot();
      expect(importer.retrieve(SkillRetrieveQuery()), hasLength(1));
      state = snapshot(grants: {});
      expect(importer.retrieve(SkillRetrieveQuery()), isEmpty);
    },
  );

  test('at most three hits are returned in official rank order', () {
    installPack(id: 'camera.delta', title: '其他', tags: ['misc']);
    installPack(id: 'camera.alpha', title: '镜头A', tags: ['lens']);
    installPack(id: 'camera.bravo', title: '镜头B镜头', tags: ['lens']);
    installPack(
      id: 'camera.charlie',
      title: '含镜头标题',
      tags: ['lens', 'close-up'],
    );
    final hits = importer.retrieve(
      SkillRetrieveQuery(text: '镜头', tags: ['lens']),
    );
    expect(hits.map((h) => h.skillId).toList(), [
      'camera.alpha',
      'camera.bravo',
      'camera.charlie',
    ]);
    expect(hits, hasLength(3));
  });

  test('returned summaries stay within the 1200-byte UTF-8 bound', () {
    final long = '详' * 400;
    final hit = SkillKnowledgeHit(
      skillId: 'camera.long',
      version: '1.0.0',
      contentHash: 'sha256:${'0' * 64}',
      title: '长摘要',
      tags: const [],
      narrativeUses: [long],
      counterExamples: [long],
      requiredTools: const ['media.analyze'],
    );
    expect(
      utf8.encode(jsonEncode([hit.toSummary()])).length,
      greaterThan(retrieveSummaryBudgetBytes),
    );
    final hits = boundRetrieveHits([(0, hit)]);
    expect(hits, hasLength(1));
    expect(hits.single.identityOnly, isTrue);
    final encoded = utf8.encode(jsonEncode([hits.single.toSummary()]));
    expect(encoded.length, lessThanOrEqualTo(retrieveSummaryBudgetBytes));
    expect(hits.single.toSummary().keys, {'skillId', 'version', 'contentHash'});
  });

  test('a shelf record whose stored bytes no longer match is dropped', () {
    final dir = Directory.systemTemp.createTempSync('skill-retrieve-370-');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final disk = DirectorySkillShelf(dir.path);
    final firstUi = ImportUserActionPort.forTrustedUi();
    final first = FilmSkillRepository(
      crypto,
      () => state,
      firstUi,
      shelf: disk,
    );
    final pack = PackFixture();
    pack.film['id'] = 'camera.alpha';
    pack.film['title'] = '测试镜头';
    pack.payloadSkillId = 'camera.alpha';
    pack.payloadVersion = pack.film['version'] as String;
    final bytes = pack.envelope([signer]);
    final report = first.importPack(
      SkillReadToken.capture(bytes),
      ns,
      state.policy,
    );
    first.acknowledge(firstUi.explicitPreviewConsent(report.previewId));
    final record = first.install(
      firstUi.explicitInstallConsent(report.previewId),
    );
    expect(first.retrieve(SkillRetrieveQuery()), hasLength(1));
    File('${dir.path}/${record.installId}.envelope')
        .writeAsBytesSync(Uint8List.fromList([...bytes, 0]));
    expect(
      () => DirectorySkillShelf(dir.path).envelopeBytes(record.installId),
      fails('HASH'),
    );
    final reopened = FilmSkillRepository(
      crypto,
      () => state,
      ImportUserActionPort.forTrustedUi(),
      shelf: DirectorySkillShelf(dir.path),
    );
    // list()/envelopeBytes may throw HASH; retrieve must drop rather than
    // surface a trusted hit. If reopen cannot list, treat as no hits via catch.
    List<SkillKnowledgeHit> hits;
    try {
      hits = reopened.retrieve(SkillRetrieveQuery());
    } on StudioException catch (e) {
      expect(e.code, 'SKILL_IMPORT_HASH');
      hits = const [];
    }
    expect(hits, isEmpty);
  });

  test('oversized retrieve queries are refused', () {
    expect(() => SkillRetrieveQuery(text: 'x' * 257), fails('LIMIT'));
    expect(() => SkillRetrieveQuery(tags: List.filled(9, 't')), fails('LIMIT'));
  });
}
