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

const packA = 'fixture.alpha';
const packB = 'fixture.beta';
const packC = 'fixture.gamma';
const signatureA =
    '1111111111111111111111111111111111111111111111111111111111111111';
const signatureB =
    '2222222222222222222222222222222222222222222222222222222222222222';
const signatureC =
    '3333333333333333333333333333333333333333333333333333333333333333';
const payloadA = <int>[0, 1, 2, 3, 4, 5, 6, 7];
const payloadB = <int>[8, 9, 10, 11, 12, 13, 14, 15];
const payloadC = <int>[16, 17, 18, 19, 20, 21, 22, 23];

ModelInstallManifest manifest(String id, List<int> bytes, String signature) {
  return ModelInstallManifest(
    packId: id,
    version: '1.0.0',
    digestSha256: sha256Hex(bytes),
    signatureSha256: signature,
    sizeBytes: bytes.length,
  );
}

ModelMemoryAccount account({
  int weights = 10,
  int kv = 4,
  int temp = 3,
  int panel = 2,
  int fileSize = 1000,
}) {
  return ModelMemoryAccount(
    weightsBytes: weights,
    kvBytes: kv,
    tempBufferBytes: temp,
    mediaPanelBytes: panel,
    fileSizeBytes: fileSize,
  );
}

void main() {
  late MemoryModelPackStore store;
  late ModelPackInstaller installer;
  late ModelPackLifecycle lifecycle;

  final uriA = Uri.parse('http://127.0.0.1/a');
  final uriB = Uri.parse('http://127.0.0.1/b');
  final uriC = Uri.parse('http://127.0.0.1/c');

  Future<void> installAll() async {
    await installer.downloadAndInstall(
      payloadUrl: uriA,
      manifest: manifest(packA, payloadA, signatureA),
    );
    await installer.downloadAndInstall(
      payloadUrl: uriB,
      manifest: manifest(packB, payloadB, signatureB),
    );
    await installer.downloadAndInstall(
      payloadUrl: uriC,
      manifest: manifest(packC, payloadC, signatureC),
    );
  }

  setUp(() {
    store = MemoryModelPackStore();
    installer = ModelPackInstaller(
      store: store,
      transport: RoutedModelPackTransport({
        uriA: payloadA,
        uriB: payloadB,
        uriC: payloadC,
      }),
      trustedSignatures: {
        packA: signatureA,
        packB: signatureB,
        packC: signatureC,
      },
      chunkSize: 4,
    );
    lifecycle = ModelPackLifecycle(installer: installer, memoryBudgetBytes: 40);
  });

  test('load requires installed and starts in load, not ready', () async {
    expect(
      () => lifecycle.load(packA, account()),
      code(modelNotInstalled, packA),
    );
    expect(lifecycle.state(packA), ModelPointerState.unload);
    await installAll();
    lifecycle.load(packA, account());
    expect(lifecycle.state(packA), ModelPointerState.load);
    expect(lifecycle.state(packA) == ModelPointerState.ready, isFalse);
    final gate = ModelDependentFeature(
      installer,
      requiredPackIds: [packA],
      lifecycle: lifecycle,
      requiredReadyPackIds: [packA],
    );
    expect(() => gate.use(), code(modelPackNotReady, packA));
    lifecycle.markReady(packA);
    expect(lifecycle.state(packA), ModelPointerState.ready);
    gate.use();
  });

  test('busy must not unload the pointer', () async {
    await installAll();
    lifecycle.load(packA, account());
    lifecycle.markReady(packA);
    lifecycle.beginUse(packA);
    expect(lifecycle.isBusy(packA), isTrue);
    expect(() => lifecycle.unload(packA), code(modelPackBusy, packA));
    expect(lifecycle.state(packA), ModelPointerState.ready);
    expect(lifecycle.reservedPeakRam, account().peakRamBytes);
    lifecycle.drain(packA);
    expect(lifecycle.state(packA), ModelPointerState.drain);
    expect(() => lifecycle.unload(packA), code(modelPackBusy, packA));
    expect(lifecycle.state(packA), ModelPointerState.drain);
    lifecycle.endUse(packA);
    lifecycle.unload(packA);
    expect(lifecycle.state(packA), ModelPointerState.unload);
    expect(lifecycle.reservedPeakRam, 0);
  });

  test(
    'unload from ready without drain is illegal; load can unload if not busy',
    () async {
      await installAll();
      lifecycle.load(packA, account());
      expect(() => lifecycle.unload(packA), returnsNormally);
      expect(lifecycle.state(packA), ModelPointerState.unload);
      lifecycle.load(packA, account());
      lifecycle.markReady(packA);
      expect(() => lifecycle.unload(packA), code(modelPackIllegalState, packA));
      expect(lifecycle.state(packA), ModelPointerState.ready);
      lifecycle.drain(packA);
      lifecycle.unload(packA);
      expect(lifecycle.state(packA), ModelPointerState.unload);
    },
  );

  test(
    'peak RAM is weights+KV+temp+panel and file size is not peak RAM',
    () async {
      await installAll();
      final smallPeakLargeFile = account(
        weights: 8,
        kv: 4,
        temp: 4,
        panel: 4,
        fileSize: 10000,
      );
      expect(smallPeakLargeFile.peakRamBytes, 20);
      expect(
        smallPeakLargeFile.fileSizeBytes,
        isNot(smallPeakLargeFile.peakRamBytes),
      );
      lifecycle.load(packA, smallPeakLargeFile);
      expect(lifecycle.reservedPeakRam, 20);

      final largePeakSmallFile = account(
        weights: 20,
        kv: 10,
        temp: 10,
        panel: 5,
        fileSize: 1,
      );
      expect(largePeakSmallFile.peakRamBytes, 45);
      expect(
        largePeakSmallFile.fileSizeBytes < largePeakSmallFile.peakRamBytes,
        isTrue,
      );
      expect(
        () => lifecycle.load(packB, largePeakSmallFile),
        code(modelPackMemoryInsufficient, packB),
      );
      expect(lifecycle.state(packB), ModelPointerState.unload);
      expect(lifecycle.state(packA), ModelPointerState.load);
      expect(lifecycle.reservedPeakRam, 20);
    },
  );

  test(
    'a second load that would exceed the budget leaves the first pointer',
    () async {
      await installAll();
      lifecycle.load(packA, account(weights: 20, kv: 4, temp: 3, panel: 2));
      expect(lifecycle.reservedPeakRam, 29);
      expect(
        () => lifecycle.load(
          packB,
          account(weights: 10, kv: 4, temp: 3, panel: 2),
        ),
        code(modelPackMemoryInsufficient, packB),
      );
      expect(lifecycle.state(packA), ModelPointerState.load);
      expect(lifecycle.state(packB), ModelPointerState.unload);
      lifecycle.unload(packA);
      lifecycle.load(packB, account(weights: 10, kv: 4, temp: 3, panel: 2));
      expect(lifecycle.state(packB), ModelPointerState.load);
    },
  );

  test(
    'multi-model ready gate names a miss and does not substitute another pack',
    () async {
      await installAll();
      final small = account(weights: 4, kv: 2, temp: 1, panel: 1);
      lifecycle.load(packA, small);
      lifecycle.markReady(packA);
      lifecycle.load(packC, small);
      lifecycle.markReady(packC);
      final gate = ModelDependentFeature(
        installer,
        requiredPackIds: [packA, packB],
        lifecycle: lifecycle,
        requiredReadyPackIds: [packA, packB],
      );
      expect(gate.missingPackIds, isEmpty);
      expect(gate.notReadyPackIds, [packB]);
      expect(() => gate.use(), code(modelPackNotReady, packB));
      expect(gate.manualEditAllowed, isTrue);
      expect(gate.paidCloudAutoPromoted, isFalse);
      lifecycle.load(packB, small);
      expect(() => gate.use(), code(modelPackNotReady, packB));
      lifecycle.markReady(packB);
      expect(gate.notReadyPackIds, isEmpty);
      gate.use();
    },
  );

  test(
    'manual editing stays possible when a pack is not loaded or not ready',
    () async {
      await installAll();
      final gate = ModelDependentFeature(
        installer,
        requiredPackIds: [packA],
        lifecycle: lifecycle,
        requiredReadyPackIds: [packA],
      );
      expect(() => gate.use(), code(modelPackNotReady, packA));
      expect(gate.manualEditAllowed, isTrue);
      expect(
        () => installer.refusePaidCloudAutoPromote(),
        code(paidCloudAutoPromoteForbidden),
      );
      expect(gate.recoveryOptions, [
        localRecoveryRetry,
        localRecoveryChangeParams,
        localRecoverySupplement,
      ]);
    },
  );

  test(
    'beginUse is only legal in ready; endUse cannot go below zero',
    () async {
      await installAll();
      expect(() => lifecycle.beginUse(packA), code(modelPackNotReady, packA));
      lifecycle.load(packA, account());
      expect(() => lifecycle.beginUse(packA), code(modelPackNotReady, packA));
      lifecycle.markReady(packA);
      lifecycle.beginUse(packA);
      lifecycle.endUse(packA);
      expect(() => lifecycle.endUse(packA), code(modelPackIllegalState, packA));
    },
  );
}
