import 'dart:io';
import 'dart:typed_data';

import 'package:studio_assets/craft/signed_import/importer.dart';
import 'package:studio_assets/craft/signed_import/preview.dart';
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

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((x) => x.code, 'code', equals(code)));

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

  SkillShelfRecord installPack({String id = 'camera.test'}) {
    final pack = PackFixture();
    pack.film['id'] = id;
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

  test('verified installed pack previews admitted steps without applying', () {
    final record = installPack();
    final preview = importer.previewCompiled(record.contentHash);
    expect(preview.skillId, record.skillId);
    expect(preview.version, record.version);
    expect(preview.contentHash, record.contentHash);
    expect(preview.steps, hasLength(1));
    expect(preview.steps.single.id, 'a');
    expect(preview.steps.single.action, 'analyze');
    expect(preview.steps.single.toolId, 'media.analyze');
    expect(preview.editPatchGroups, isEmpty);
    expect(preview.shotDesignPatchGroups, isEmpty);
    expect(preview.commands, isEmpty);
    expect(preview.inverseKind, 'restoreSnapshot');
    expect(preview.gatesStillRequired, compilePreviewGatesStillRequired);
    expect(preview.executionAuthority, isFalse);
    expect(preview.privilegeEnlarged, isFalse);
    expect(preview.documentWrites, 0);
    expect(preview.commandCoordinatorInvoked, isFalse);
  });

  test(
    'retrieve contentHash can be previewed; acknowledgment alone cannot',
    () {
      final record = installPack(id: 'camera.alpha');
      final hits = importer.retrieve(SkillRetrieveQuery(text: 'camera.alpha'));
      expect(hits, hasLength(1));
      final preview = importer.previewCompiled(hits.single.contentHash);
      expect(preview.skillId, 'camera.alpha');
      expect(preview.contentHash, record.contentHash);
      expect(preview.commandCoordinatorInvoked, isFalse);

      final ackOnly = FilmSkillRepository(crypto, () => state, ui);
      final pack = PackFixture();
      pack.film['id'] = 'camera.beta';
      pack.payloadSkillId = 'camera.beta';
      pack.payloadVersion = pack.film['version'] as String;
      final report = ackOnly.importPack(
        SkillReadToken.capture(pack.envelope([signer])),
        ns,
        state.policy,
      );
      ackOnly.acknowledge(ui.explicitPreviewConsent(report.previewId));
      expect(
        () => ackOnly.previewCompiled(record.contentHash),
        fails('INSTALL_REFUSED'),
      );
    },
  );

  test('unknown or malformed hashes are refused', () {
    expect(
      () => importer.previewCompiled('sha256:${'a' * 64}'),
      fails('INSTALL_REFUSED'),
    );
    expect(() => importer.previewCompiled('not-a-hash'), fails('HASH'));
    expect(() => importer.previewCompiled('abcd'), fails('HASH'));
  });

  test('cross-namespace snapshot is refused and missing grants are TOOL_NOT_ALLOWED', () {
    final record = installPack();
    state = snapshot(
      namespace: {
        'appId': 'other',
        'tenantId': ns['tenantId'],
        'workspaceId': ns['workspaceId'],
      },
    );
    expect(() => importer.previewCompiled(record.contentHash), fails('SCOPE'));
    state = snapshot(grants: const {});
    expect(
      () => importer.previewCompiled(record.contentHash),
      failsCode('TOOL_NOT_ALLOWED'),
    );
  });

  test('corrupt stored envelope is not a trusted preview', () {
    final dir = Directory.systemTemp.createTempSync('skill-preview-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final disk = DirectorySkillShelf(dir.path);
    final first = FilmSkillRepository(crypto, () => state, ui, shelf: disk);
    final pack = PackFixture();
    final envelope = pack.envelope([signer]);
    final report = first.importPack(
      SkillReadToken.capture(envelope),
      ns,
      state.policy,
    );
    first.acknowledge(ui.explicitPreviewConsent(report.previewId));
    final installed = first.install(
      ui.explicitInstallConsent(report.previewId),
    );
    File('${dir.path}/${installed.installId}.envelope')
        .writeAsBytesSync(Uint8List.fromList([...envelope, 0]));
    final reopened = FilmSkillRepository(
      crypto,
      () => state,
      ImportUserActionPort.forTrustedUi(),
      shelf: DirectorySkillShelf(dir.path),
    );
    expect(
      () => reopened.previewCompiled(installed.contentHash),
      throwsA(
        isA<StudioException>().having(
          (x) => x.code,
          'code',
          anyOf('SKILL_IMPORT_HASH', 'SKILL_IMPORT_INSTALL_REFUSED'),
        ),
      ),
    );
  });
}
