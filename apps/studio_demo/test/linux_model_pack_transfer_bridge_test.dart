import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_demo/linux_model_pack_transfer_bridge.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
import 'package:studio_model_install/studio_model_install.dart';

List<int> _payload() => List<int>.generate(64, (index) => index + 3);

OfficialModelPackPin _pin(List<int> payload) {
  return OfficialModelPackPin(
    packId: packWhisperBase,
    version: '1.0.0',
    payloadUrl: Uri.parse('http://127.0.0.1/fixture/whisper.bin'),
    filename: 'whisper.bin',
    sizeBytes: payload.length,
    digestSha256: sha256Hex(payload),
    licenseEvidence: ModelLicenseEvidence(
      status: 'unknown',
      licenseId: 'mit',
    ),
  );
}

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('studio-pack-transfer-');
    expect(root.path, isNot(defaultStudioModelPackRoot));
    expect(root.path, isNot(contains('/workspace/studio-model-packs')));
  });

  tearDown(() {
    expect(root.path, isNot(defaultStudioModelPackRoot));
    if (root.path.contains(Directory.systemTemp.path) && root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  test('disk preflight on the store refuses with official code', () async {
    final payload = _payload();
    final pin = _pin(payload);
    final store = FilesystemModelPackStore(root, availableBytesOverride: 4);
    final bridge = LinuxModelPackTransferBridge(
      packRoot: root,
      store: store,
      transport: MemoryModelPackTransport(payload, failAfterChunks: 0),
      officialPins: {packWhisperBase: pin},
      chunkSize: 8,
      availableBytesOverride: 4,
    );
    expect(await bridge.probeAvailableDiskBytes(), 4);
    expect(bridge.totalBytes(packWhisperBase), payload.length);
    expect(bridge.stagedBytes(packWhisperBase), 0);
    await expectLater(
      () => bridge.installOrResume(
        packId: packWhisperBase,
        onProgress: (_) {},
        cancelled: Completer<void>().future,
        paused: Completer<void>().future,
      ),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          modelPackDiskInsufficient,
        ),
      ),
    );
    expect(store.hasInstalled(packWhisperBase), isFalse);
    expect(bridge.stagedBytes(packWhisperBase), 0);
    bridge.close();
  });

  test('install, interrupt, resume from staging, then uninstall in a temp dir',
      () async {
    final payload = _payload();
    final pin = _pin(payload);
    final store = FilesystemModelPackStore(
      root,
      availableBytesOverride: 1 << 20,
    );
    final interrupted = LinuxModelPackTransferBridge(
      packRoot: root,
      store: store,
      transport: MemoryModelPackTransport(payload, failAfterChunks: 2),
      officialPins: {packWhisperBase: pin},
      chunkSize: 8,
    );
    try {
      await interrupted.installOrResume(
        packId: packWhisperBase,
        onProgress: (_) {},
        cancelled: Completer<void>().future,
        paused: Completer<void>().future,
      );
      fail('expected transfer interrupt');
    } on StudioException catch (error) {
      expect(error.code, modelPackTransferInterrupted);
    }
    expect(store.hasInstalled(packWhisperBase), isFalse);
    final staged = interrupted.stagedBytes(packWhisperBase);
    expect(staged, 16);
    interrupted.close();

    final reports = <ModelPackTransferProgress>[];
    final resumed = LinuxModelPackTransferBridge(
      packRoot: root,
      store: store,
      transport: MemoryModelPackTransport(payload),
      officialPins: {packWhisperBase: pin},
      chunkSize: 8,
    );
    await resumed.installOrResume(
      packId: packWhisperBase,
      onProgress: reports.add,
      cancelled: Completer<void>().future,
      paused: Completer<void>().future,
    );
    expect(store.hasInstalled(packWhisperBase), isTrue);
    expect(reports.first.resumedFromBytes, 16);
    expect(reports.last.downloadedBytes, payload.length);
    final reclaimed = await resumed.uninstallPack(packWhisperBase);
    expect(reclaimed, greaterThan(0));
    expect(store.hasInstalled(packWhisperBase), isFalse);
    expect(Directory('${root.path}/$packWhisperBase').existsSync(), isFalse);
    expect(Directory(defaultStudioModelPackRoot).path, isNot(root.path));
    resumed.close();
  });

  test('V-017 is refused on the ungated official pin path', () async {
    final bridge = LinuxModelPackTransferBridge(
      packRoot: root,
      store: FilesystemModelPackStore(root, availableBytesOverride: 1 << 20),
      transport: MemoryModelPackTransport(const [1, 2, 3, 4]),
      officialPins: const {},
    );
    await expectLater(
      () => bridge.installOrResume(
        packId: 'v017-stable-audio-open-small',
        onProgress: (_) {},
        cancelled: Completer<void>().future,
        paused: Completer<void>().future,
      ),
      throwsA(
        isA<StudioException>().having(
          (error) => error.code,
          'code',
          gatedTokenRequired,
        ),
      ),
    );
    bridge.close();
  });
}
