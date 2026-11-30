import 'package:studio_assets/craft/signed_import/importer.dart';
import 'package:studio_assets/craft/signed_import/shelf.dart';
import 'package:studio_assets/craft/signed_import/upgrade.dart';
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

  SkillShelfRecord installPack({
    String id = 'camera.test',
    String version = '1.0.0',
    String title = '测试镜头',
  }) {
    final pack = PackFixture();
    pack.film['id'] = id;
    pack.film['version'] = version;
    pack.film['title'] = title;
    pack.payloadSkillId = id;
    pack.payloadVersion = version;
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

  test('pin compared with its own contentHash does not rewrite a timeline', () {
    final record = installPack();
    final pin = SkillPinnedRef(
      skillId: record.skillId,
      version: record.version,
      contentHash: record.contentHash,
    );
    final diff = importer.previewUpgrade(pin, record.contentHash);
    expect(diff.requiresExplicitRecompile, isFalse);
    expect(diff.silentTimelineRewrite, isFalse);
    expect(diff.candidateContentHash, record.contentHash);
    expect(diff.executionAuthority, isFalse);
    expect(diff.privilegeEnlarged, isFalse);
    expect(diff.documentWrites, 0);
    expect(diff.commandCoordinatorInvoked, isFalse);
    expect(diff.inverseKind, 'restoreSnapshot');
  });

  test('same-skillId installed pack with a different hash requires explicit recompile', () {
    final first = installPack(id: 'camera.alpha', title: '测试镜头');
    final second = installPack(id: 'camera.alpha', title: '测试镜头二');
    expect(second.contentHash, isNot(first.contentHash));
    expect(second.version, first.version);
    final pin = SkillPinnedRef(
      skillId: first.skillId,
      version: first.version,
      contentHash: first.contentHash,
    );
    final diff = importer.previewUpgrade(pin, second.contentHash);
    expect(diff.requiresExplicitRecompile, isTrue);
    expect(diff.silentTimelineRewrite, isFalse);
    expect(diff.candidateSkillId, 'camera.alpha');
    expect(diff.candidateVersion, first.version);
    expect(diff.candidateContentHash, second.contentHash);
    expect(diff.executionAuthority, isFalse);
    expect(diff.documentWrites, 0);
    expect(diff.commandCoordinatorInvoked, isFalse);
  });

  test('acknowledgment alone cannot supply a changed candidate; wrong skill and namespace are refused', () {
    final first = installPack(id: 'camera.alpha');
    final other = installPack(id: 'camera.bravo');
    final pin = SkillPinnedRef(
      skillId: first.skillId,
      version: first.version,
      contentHash: first.contentHash,
    );
    expect(
      () => importer.previewUpgrade(pin, other.contentHash),
      failsCode('INVALID_ID'),
    );

    final ackOnly = FilmSkillRepository(crypto, () => state, ui);
    expect(
      () => ackOnly.previewUpgrade(pin, 'sha256:${'a' * 64}'),
      fails('INSTALL_REFUSED'),
    );

    final second = installPack(id: 'camera.alpha', title: '测试镜头二');
    state = snapshot(
      namespace: {
        'appId': 'other',
        'tenantId': ns['tenantId'],
        'workspaceId': ns['workspaceId'],
      },
    );
    expect(
      () => importer.previewUpgrade(pin, second.contentHash),
      fails('SCOPE'),
    );
  });

  test('unknown or malformed candidate hashes are refused', () {
    final record = installPack();
    final pin = SkillPinnedRef(
      skillId: record.skillId,
      version: record.version,
      contentHash: record.contentHash,
    );
    expect(
      () => importer.previewUpgrade(pin, 'sha256:${'a' * 64}'),
      fails('INSTALL_REFUSED'),
    );
    expect(() => importer.previewUpgrade(pin, 'not-a-hash'), fails('HASH'));
    expect(
      () => SkillPinnedRef(
        skillId: record.skillId,
        version: record.version,
        contentHash: 'abcd',
      ),
      fails('HASH'),
    );
  });
}
