import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

Matcher code(String value, [String? path]) {
  var matcher = isA<StudioException>().having((e) => e.code, 'code', value);
  if (path != null) {
    matcher = matcher.having((e) => e.path, 'path', path);
  }
  return throwsA(matcher);
}

const packId = 'fixture.tiny';
const versionA = '1.0.0';
const signatureA =
    '1111111111111111111111111111111111111111111111111111111111111111';
const terms =
    'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';
const payload = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];

ModelInstallManifest manifestFor(
  List<int> bytes, {
  ModelLicenseEvidence? licenseEvidence,
  bool trustRemoteCode = false,
  String payloadKind = 'opaque',
}) {
  return ModelInstallManifest(
    packId: packId,
    version: versionA,
    digestSha256: sha256Hex(bytes),
    signatureSha256: signatureA,
    sizeBytes: bytes.length,
    licenseEvidence: licenseEvidence,
    trustRemoteCode: trustRemoteCode,
    payloadKind: payloadKind,
  );
}

void main() {
  late MemoryModelPackStore store;
  final uri = Uri.parse('http://127.0.0.1/fixture.tiny');

  ModelPackInstaller installer() {
    return ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(payload),
      trustedSignatures: {packId: signatureA},
      chunkSize: 4,
    );
  }

  setUp(() => store = MemoryModelPackStore());

  test(
    'omitted license evidence still installs with LICENSE_EVIDENCE_MISSING',
    () async {
      final record = await installer().downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(payload),
      );
      expect(record.installed, isTrue);
      expect(record.licenseStatus, 'missing');
      expect(record.warnings, [licenseEvidenceMissing]);
      expect(record.grantRef, isNull);
      expect(store.hasInstalled(packId), isTrue);
      final module = installer();
      expect(module.paidCloudAutoPromoted, isFalse);
      expect(module.manualEditAllowed, isTrue);
    },
  );

  test('restricted commercial evidence warns and still installs', () async {
    final record = await installer().downloadAndInstall(
      payloadUrl: uri,
      manifest: manifestFor(
        payload,
        licenseEvidence: ModelLicenseEvidence(status: 'restricted'),
      ),
    );
    expect(record.installed, isTrue);
    expect(record.licenseStatus, 'restricted');
    expect(record.warnings, [commercialLicenseRequired]);
    expect(record.grantRef, isNull);
    expect(installer().paidCloudAutoPromoted, isFalse);
  });

  test(
    'allowed evidence with termsSha256 records no warning and no minted grant',
    () async {
      final record = await installer().downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(
          payload,
          licenseEvidence: ModelLicenseEvidence(
            status: 'allowed',
            licenseId: 'apache-2.0',
            termsSha256: terms,
          ),
        ),
      );
      expect(record.installed, isTrue);
      expect(record.licenseStatus, 'allowed');
      expect(record.warnings, isEmpty);
      expect(record.grantRef, isNull);
    },
  );

  test('fabricated grantRef without termsSha256 is refused as integrity', () {
    expect(
      () => ModelLicenseEvidence(status: 'missing', grantRef: 'forged-grant'),
      code('INVALID_ID', 'grantRef'),
    );
    expect(
      () => ModelLicenseEvidence(status: 'allowed'),
      code('INVALID_ID', 'termsSha256'),
    );
    expect(
      () => ModelLicenseEvidence(
        status: 'allowed',
        evidenceUrl: 'https://example.invalid/license',
      ),
      code('INVALID_ID', 'evidenceUrl'),
    );
  });

  test(
    'trust_remote_code and untrusted payload kinds are not installed',
    () async {
      await expectLater(
        installer().downloadAndInstall(
          payloadUrl: uri,
          manifest: manifestFor(payload, trustRemoteCode: true),
        ),
        code(untrustedModelPackFormat, 'trustRemoteCode'),
      );
      expect(store.hasInstalled(packId), isFalse);
      expect(store.isIsolated(packId, versionA), isTrue);

      store = MemoryModelPackStore();
      await expectLater(
        installer().downloadAndInstall(
          payloadUrl: uri,
          manifest: manifestFor(payload, payloadKind: 'pickle'),
        ),
        code(untrustedModelPackFormat, 'payloadKind'),
      );
      expect(store.hasInstalled(packId), isFalse);

      store = MemoryModelPackStore();
      await expectLater(
        installer().downloadAndInstall(
          payloadUrl: uri,
          manifest: manifestFor(payload, payloadKind: 'yaml-new'),
        ),
        code(untrustedModelPackFormat, 'payloadKind'),
      );
      expect(store.hasInstalled(packId), isFalse);
      expect(installer().paidCloudAutoPromoted, isFalse);
    },
  );

  test('license warning does not bypass a bad signature', () async {
    final unsigned = ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(payload),
      trustedSignatures: const {},
      chunkSize: 4,
    );
    await expectLater(
      unsigned.downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(
          payload,
          licenseEvidence: ModelLicenseEvidence(status: 'restricted'),
        ),
      ),
      code(modelPackBadSignature),
    );
    expect(store.hasInstalled(packId), isFalse);
  });
}

extension on ModelPackInstaller {
  bool get manualEditAllowed {
    assertManualEditAllowed();
    return true;
  }
}
