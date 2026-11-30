import 'dart:io';
import 'dart:typed_data';

import 'package:studio_assets/craft/signed_import/importer.dart';
import 'package:studio_assets/craft/signed_import/shelf.dart';
import 'package:studio_assets/craft/signed_import/shelf_io.dart';
import 'package:studio_assets/craft/signed_import/strict_json.dart';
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
  late PackFixture pack;
  late BuildTimeSignaturePolicy pinned;
  late ImportUserActionPort ui;
  late ImportAppSnapshot state;
  late SkillShelf shelf;
  late FilmSkillRepository importer;

  ImportAppSnapshot snapshot({
    BuildTimeSignaturePolicy? p,
    int now = 100,
    bool confident = true,
    bool rollback = false,
    Set<String> grants = const {'media.analyze'},
    Map<String, dynamic>? namespace,
    Set<String> allowlist = const {'media.analyze'},
  }) => ImportAppSnapshot(
    profile: AppProfile(appId: 'studio', region: 'test', features: {}),
    namespace: namespace ?? ns,
    policy: p ?? pinned,
    nowSeconds: now,
    clockConfident: confident,
    clockRollback: rollback,
    installedAllowlist: allowlist,
    sessionGrant: grants,
    branchScope: {'media.analyze'},
  );

  SkillVerificationReport load({Uint8List? bytes}) => importer.importPack(
    SkillReadToken.capture(bytes ?? pack.envelope([signer])),
    ns,
    state.policy,
  );

  setUp(() {
    signer = FixtureSigner(0);
    pack = PackFixture();
    pinned = BuildTimeSignaturePolicy(policy([signer]));
    state = snapshot();
    ui = ImportUserActionPort.forTrustedUi();
    shelf = MemorySkillShelf();
    importer = FilmSkillRepository(crypto, () => state, ui, shelf: shelf);
  });
  tearDown(() => signer.dispose());

  test(
    'verified ack plus explicit install persists exact bytes and hashes',
    () {
      final bytes = pack.envelope([signer]);
      final report = load(bytes: bytes);
      expect(report.trustState, 'verified');
      final ack = importer.acknowledge(
        ui.explicitPreviewConsent(report.previewId),
      );
      expect(ack.documentWrites, 0);
      expect(ack.executionAuthority, false);
      expect(shelf.list(), isEmpty);
      final record = importer.install(
        ui.explicitInstallConsent(report.previewId),
      );
      expect(record.trustState, 'verified');
      expect(record.envelopeSha256, digest(bytes));
      expect(record.payloadHash, report.payloadHash);
      expect(record.contentHash, report.contentHash);
      expect(record.skillId, 'camera.test');
      expect(record.version, '1.0.0');
      expect(record.documentWrites, 0);
      expect(record.executionAuthority, false);
      expect(record.privilegeEnlarged, false);
      expect(shelf.envelopeBytes(record.installId), bytes);
      expect(state.installedAllowlist, {'media.analyze'});
      expect(state.sessionGrant, {'media.analyze'});
    },
  );

  test(
    'acknowledgment alone writes no shelf record, with or without a shelf',
    () {
      final withShelf = load();
      importer.acknowledge(ui.explicitPreviewConsent(withShelf.previewId));
      expect(shelf.list(), isEmpty);
      final bareUi = ImportUserActionPort.forTrustedUi();
      final bare = FilmSkillRepository(crypto, () => state, bareUi);
      final report = bare.importPack(
        SkillReadToken.capture(pack.envelope([signer])),
        ns,
        state.policy,
      );
      bare.acknowledge(bareUi.explicitPreviewConsent(report.previewId));
      expect(
        () => bare.install(bareUi.explicitInstallConsent(report.previewId)),
        fails('INSTALL_REFUSED'),
      );
    },
  );

  test(
    'unsigned packs cannot be installed as verified after acknowledgment',
    () {
      final report = load(bytes: pack.envelope(const []));
      expect(report.trustState, 'unsignedUntrusted');
      importer.acknowledge(ui.explicitPreviewConsent(report.previewId));
      expect(
        () => importer.install(ui.explicitInstallConsent(report.previewId)),
        fails('INSTALL_REFUSED'),
      );
      expect(shelf.list(), isEmpty);
    },
  );

  test('install is refused without a hold, after discard, or with a reused or foreign gesture', () {
    expect(
      () => importer.install(ui.explicitInstallConsent('missing')),
      fails('INSTALL_REFUSED'),
    );
    final report = load();
    importer.acknowledge(ui.explicitPreviewConsent(report.previewId));
    importer.discard(report.previewId);
    expect(
      () => importer.install(ui.explicitInstallConsent(report.previewId)),
      fails('INSTALL_REFUSED'),
    );
    final again = load();
    importer.acknowledge(ui.explicitPreviewConsent(again.previewId));
    final gesture = ui.explicitInstallConsent(again.previewId);
    importer.install(gesture);
    expect(() => importer.install(gesture), fails('PREVIEW_STALE'));
    final other = ImportUserActionPort.forTrustedUi();
    final foreign = load();
    importer.acknowledge(ui.explicitPreviewConsent(foreign.previewId));
    expect(
      () => importer.install(other.explicitInstallConsent(foreign.previewId)),
      fails('PREVIEW_STALE'),
    );
  });

  test('stale policy, clock, or enlarged grants refuse install', () {
    final report = load();
    importer.acknowledge(ui.explicitPreviewConsent(report.previewId));
    final allowlist = Set<String>.from(state.installedAllowlist);
    final extra = FixtureSigner(3);
    addTearDown(extra.dispose);
    state = snapshot(p: BuildTimeSignaturePolicy(policy([signer, extra])));
    expect(
      () => importer.install(ui.explicitInstallConsent(report.previewId)),
      fails('PREVIEW_STALE'),
    );
    state = snapshot();
    final clock = load();
    importer.acknowledge(ui.explicitPreviewConsent(clock.previewId));
    state = snapshot(confident: false);
    expect(
      () => importer.install(ui.explicitInstallConsent(clock.previewId)),
      fails('PREVIEW_STALE'),
    );
    state = snapshot();
    final grants = load();
    importer.acknowledge(ui.explicitPreviewConsent(grants.previewId));
    state = snapshot(grants: {'media.analyze', 'media.edit'});
    expect(
      () => importer.install(ui.explicitInstallConsent(grants.previewId)),
      fails('PREVIEW_STALE'),
    );
    expect(allowlist, {'media.analyze'});
    expect(shelf.list(), isEmpty);
  });

  test('cross-namespace snapshot change at install time is refused', () {
    final report = load();
    importer.acknowledge(ui.explicitPreviewConsent(report.previewId));
    state = snapshot(
      namespace: {
        'appId': 'studio',
        'tenantId': 'test',
        'workspaceId': 'other',
      },
    );
    expect(
      () => importer.install(ui.explicitInstallConsent(report.previewId)),
      fails('SCOPE'),
    );
    expect(shelf.list(), isEmpty);
  });

  test('directory shelf reopens the same record and is idempotent for identical bytes', () {
    final dir = Directory.systemTemp.createTempSync('skill-shelf-369-');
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
    final reopened = DirectorySkillShelf(dir.path);
    final loaded = reopened.findByInstallId(record.installId)!;
    expect(loaded.envelopeSha256, record.envelopeSha256);
    expect(reopened.envelopeBytes(record.installId), bytes);
    final secondUi = ImportUserActionPort.forTrustedUi();
    final second = FilmSkillRepository(
      crypto,
      () => state,
      secondUi,
      shelf: DirectorySkillShelf(dir.path),
    );
    final again = second.importPack(
      SkillReadToken.capture(bytes),
      ns,
      state.policy,
    );
    second.acknowledge(secondUi.explicitPreviewConsent(again.previewId));
    final idempotent = second.install(
      secondUi.explicitInstallConsent(again.previewId),
    );
    expect(idempotent.installId, record.installId);
    expect(DirectorySkillShelf(dir.path).list(), hasLength(1));
  });

  test('at most sixteen install-eligible holds are retained', () {
    late SkillVerificationReport last;
    for (var i = 0; i < 16; i++) {
      last = load();
      importer.acknowledge(ui.explicitPreviewConsent(last.previewId));
    }
    final overflow = load();
    expect(
      () => importer.acknowledge(ui.explicitPreviewConsent(overflow.previewId)),
      fails('LIMIT'),
    );
  });
}
