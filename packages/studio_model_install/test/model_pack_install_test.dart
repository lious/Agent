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
const asrId = 'fixture.asr';
const denoiseId = 'fixture.denoise';
const otherId = 'fixture.other';
const versionA = '1.0.0';
const versionB = '1.0.1';
const signatureA =
    '1111111111111111111111111111111111111111111111111111111111111111';
const signatureAsr =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const signatureDenoise =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const signatureOther =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';
const payload = <int>[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
const payloadB = <int>[
  16,
  17,
  18,
  19,
  20,
  21,
  22,
  23,
  24,
  25,
  26,
  27,
  28,
  29,
  30,
  31,
];
const asrPayload = <int>[32, 33, 34, 35, 36, 37, 38, 39];
const denoisePayload = <int>[40, 41, 42, 43, 44, 45, 46, 47];
const otherPayload = <int>[48, 49, 50, 51, 52, 53, 54, 55];

ModelInstallManifest manifestFor(
  List<int> bytes, {
  String id = packId,
  String version = versionA,
  String signature = signatureA,
}) {
  return ModelInstallManifest(
    packId: id,
    version: version,
    digestSha256: sha256Hex(bytes),
    signatureSha256: signature,
    sizeBytes: bytes.length,
  );
}

void main() {
  late MemoryModelPackStore store;
  final trusted = {
    packId: signatureA,
    asrId: signatureAsr,
    denoiseId: signatureDenoise,
    otherId: signatureOther,
  };
  final uri = Uri.parse('http://127.0.0.1/fixture.tiny');
  final uriB = Uri.parse('http://127.0.0.1/fixture.tiny.v2');
  final asrUri = Uri.parse('http://127.0.0.1/fixture.asr');
  final denoiseUri = Uri.parse('http://127.0.0.1/fixture.denoise');
  final otherUri = Uri.parse('http://127.0.0.1/fixture.other');

  ModelPackInstaller installer({
    ModelPackTransport? transport,
    int chunkSize = 4,
    int? disk,
    bool blockManualEdit = false,
  }) {
    if (disk != null) store.availableBytes = disk;
    return ModelPackInstaller(
      store: store,
      transport: transport ?? MemoryModelPackTransport(payload),
      trustedSignatures: trusted,
      chunkSize: chunkSize,
      blockManualEdit: blockManualEdit,
    );
  }

  ModelDependentFeature feature({
    ModelPackInstaller? module,
    List<String>? required,
  }) {
    return ModelDependentFeature(
      module ?? installer(),
      requiredPackIds: required ?? const [packId],
    );
  }

  setUp(() => store = MemoryModelPackStore());

  test(
    'download goes to staging and becomes installed only after verify',
    () async {
      expect(() => feature().use(), code(modelNotInstalled, packId));
      expect(store.stagingBytes(packId, versionA), isNull);
      final record = await installer().downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(payload),
      );
      expect(record.installed, isTrue);
      expect(store.stagingBytes(packId, versionA), isNull);
      expect(store.installedBytes(packId), payload);
      feature().use();
    },
  );

  test(
    'sliced transfer resumes from the last complete chunk after interruption',
    () async {
      final failing = MemoryModelPackTransport(payload, failAfterChunks: 2);
      await expectLater(
        installer(
          transport: failing,
          chunkSize: 4,
        ).downloadAndInstall(payloadUrl: uri, manifest: manifestFor(payload)),
        code(modelPackTransferInterrupted),
      );
      expect(store.hasInstalled(packId), isFalse);
      expect(store.stagingLength(packId, versionA), 8);

      final record = await installer(
        transport: MemoryModelPackTransport(payload),
        chunkSize: 4,
      ).downloadAndInstall(payloadUrl: uri, manifest: manifestFor(payload));
      expect(record.installed, isTrue);
      expect(store.installedBytes(packId), payload);
      expect(store.stagingBytes(packId, versionA), isNull);
    },
  );

  test(
    'failed verify isolates the bad pack and keeps the previous version',
    () async {
      await installer().downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(payload),
      );
      expect(store.installedVersion(packId), versionA);

      final other = List<int>.from(payload)..[0] = 99;
      await expectLater(
        installer(transport: MemoryModelPackTransport(other))
            .downloadAndInstall(
              payloadUrl: uri,
              manifest: manifestFor(payload, version: versionB),
            ),
        code(modelPackBadSignature),
      );
      expect(store.isIsolated(packId, versionB), isTrue);
      expect(store.installedVersion(packId), versionA);
      expect(store.installedBytes(packId), payload);
      feature().use();
    },
  );

  test(
    'insufficient disk isolates the pack and keeps the previous version',
    () async {
      await installer().downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(payload),
      );
      await expectLater(
        installer(disk: 0).downloadAndInstall(
          payloadUrl: uri,
          manifest: manifestFor(payload, version: versionB),
        ),
        code(modelPackDiskInsufficient),
      );
      expect(store.isIsolated(packId, versionB), isTrue);
      expect(store.installedVersion(packId), versionA);
    },
  );

  test('feature refuses MODEL_NOT_INSTALLED and does not run a fake installed pack', () {
    final gate = feature();
    expect(() => gate.use(), code(modelNotInstalled, packId));
    expect(gate.paidCloudAutoPromoted, isFalse);
    expect(gate.recoveryOptions, [
      localRecoveryRetry,
      localRecoveryChangeParams,
      localRecoverySupplement,
    ]);
    expect(
      () => installer().refusePaidCloudAutoPromote(),
      code(paidCloudAutoPromoteForbidden),
    );
  });

  test('manual editing remains possible while the model is missing', () {
    final gate = feature();
    expect(() => gate.use(), code(modelNotInstalled, packId));
    expect(gate.manualEditAllowed, isTrue);
    expect(
      () => feature(module: installer(blockManualEdit: true)).manualEditAllowed,
      code(modelMissingBlocksManualEdit),
    );
  });

  test('bad signature never leaves staging as installed', () async {
    final unsigned = ModelPackInstaller(
      store: store,
      transport: MemoryModelPackTransport(payload),
      trustedSignatures: const {},
      chunkSize: 4,
    );
    await expectLater(
      unsigned.downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(payload),
      ),
      code(modelPackBadSignature),
    );
    expect(store.hasInstalled(packId), isFalse);
    expect(store.isIsolated(packId, versionA), isTrue);
  });

  test(
    'update uses the same pipeline and keeps the old version until verify',
    () async {
      final module = installer(
        transport: RoutedModelPackTransport({uri: payload, uriB: payloadB}),
      );
      await expectLater(
        module.update(payloadUrl: uri, manifest: manifestFor(payload)),
        code(modelNotInstalled, packId),
      );
      await module.downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(payload),
      );
      expect(store.installedVersion(packId), versionA);

      final failing = installer(
        transport: RoutedModelPackTransport(
          {uriB: payloadB},
          failAfterChunks: {uriB: 2},
        ),
      );
      await expectLater(
        failing.update(
          payloadUrl: uriB,
          manifest: manifestFor(payloadB, version: versionB),
        ),
        code(modelPackTransferInterrupted),
      );
      expect(store.installedVersion(packId), versionA);
      expect(store.stagingLength(packId, versionB), 8);

      final record =
          await installer(transport: RoutedModelPackTransport({uriB: payloadB}))
              .update(
                payloadUrl: uriB,
                manifest: manifestFor(payloadB, version: versionB),
              );
      expect(record.installed, isTrue);
      expect(record.version, versionB);
      expect(store.installedVersion(packId), versionB);
      expect(store.installedBytes(packId), payloadB);
      expect(store.installedBytes(packId, version: versionA), payload);
      expect(store.installedVersions(packId), [versionA, versionB]);
    },
  );

  test(
    'failed update isolates the new version and keeps the old one',
    () async {
      await installer().downloadAndInstall(
        payloadUrl: uri,
        manifest: manifestFor(payload),
      );
      final tampered = List<int>.from(payloadB)..[0] = 0;
      await expectLater(
        installer(transport: MemoryModelPackTransport(tampered)).update(
          payloadUrl: uriB,
          manifest: manifestFor(payloadB, version: versionB),
        ),
        code(modelPackBadSignature),
      );
      expect(store.isIsolated(packId, versionB), isTrue);
      expect(store.installedVersion(packId), versionA);
      expect(store.installedBytes(packId), payload);
    },
  );

  test(
    'multi-model feature waits for every required pack and names a miss',
    () async {
      final module = installer(
        transport: RoutedModelPackTransport({
          asrUri: asrPayload,
          denoiseUri: denoisePayload,
          otherUri: otherPayload,
        }),
      );
      final gate = feature(module: module, required: [asrId, denoiseId]);
      expect(gate.missingPackIds, [asrId, denoiseId]);
      expect(() => gate.use(), code(modelNotInstalled, '$asrId,$denoiseId'));
      expect(gate.manualEditAllowed, isTrue);
      expect(gate.paidCloudAutoPromoted, isFalse);

      await module.downloadAndInstall(
        payloadUrl: asrUri,
        manifest: manifestFor(asrPayload, id: asrId, signature: signatureAsr),
      );
      expect(gate.missingPackIds, [denoiseId]);
      expect(() => gate.use(), code(modelNotInstalled, denoiseId));
      expect(gate.manualEditAllowed, isTrue);

      await module.downloadAndInstall(
        payloadUrl: otherUri,
        manifest: manifestFor(
          otherPayload,
          id: otherId,
          signature: signatureOther,
        ),
      );
      expect(gate.missingPackIds, [denoiseId]);
      expect(() => gate.use(), code(modelNotInstalled, denoiseId));

      await module.downloadAndInstall(
        payloadUrl: denoiseUri,
        manifest: manifestFor(
          denoisePayload,
          id: denoiseId,
          signature: signatureDenoise,
        ),
      );
      expect(gate.missingPackIds, isEmpty);
      gate.use();
    },
  );
}
