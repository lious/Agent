import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:studio_video_tools/studio_video_tools.dart';
import 'package:test/test.dart';

/// Increment 3.80 official DEV SAM2 memory entrypoint on I-044
/// MaskTrackService. Legal only for trackerKind.memory. This is not
/// a real SAM2 runtime and not V-012 qualification.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

FrameMaskRef frame(int decodeIndex, int num, int den) => FrameMaskRef(
  sourceBlobId: 'src-1',
  sourceVersion: 'v1',
  pts: SourcePts(num, den),
  decodeIndex: decodeIndex,
  frameHash: 'frame-$decodeIndex',
);

List<FrameMaskRef> vfrSource() => [
  frame(0, 0, 1),
  frame(1, 1, 24),
  frame(2, 1, 10),
  frame(3, 1, 5),
];

void main() {
  test('flowAssisted and bboxOnly must not pose as SAM2 memory', () async {
    final packs = await SyntheticModelPacks.installAndReady([
      packSam21HieraTiny,
    ]);
    for (final kind in [TrackerKind.flowAssisted, TrackerKind.bboxOnly]) {
      final track = MaskTrackService(
        sourceBlobId: 'src-1',
        sourceFrames: vfrSource(),
        trackerKind: kind,
        modelInstall: packs.installer,
        modelLifecycle: packs.lifecycle,
      );
      expect(
        () => track.propagateMemory(objectId: 'obj-1'),
        code('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
    }
  });

  test('memory tracker without install reports MODEL_NOT_INSTALLED', () {
    final track = MaskTrackService(
      sourceBlobId: 'src-1',
      sourceFrames: vfrSource(),
      trackerKind: TrackerKind.memory,
    );
    expect(
      () => track.propagateMemory(objectId: 'obj-1'),
      code(modelNotInstalled),
    );
  });

  test(
    'memory tracker installed but not ready reports MODEL_PACK_NOT_READY',
    () async {
      final installer = await SyntheticModelPacks.install([packSam21HieraTiny]);
      final track = MaskTrackService(
        sourceBlobId: 'src-1',
        sourceFrames: vfrSource(),
        trackerKind: TrackerKind.memory,
        modelInstall: installer,
      );
      expect(
        () => track.propagateMemory(objectId: 'obj-1'),
        code(modelPackNotReady),
      );
    },
  );

  test('memory tracker after ready returns a DEV receipt; cut still clears memory pack-free', () async {
    final packs = await SyntheticModelPacks.installAndReady([
      packSam21HieraTiny,
    ]);
    final track = MaskTrackService(
      sourceBlobId: 'src-1',
      sourceFrames: vfrSource(),
      trackerKind: TrackerKind.memory,
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final receipt = track.propagateMemory(objectId: 'obj-1');
    expect(receipt.packId, packSam21HieraTiny);
    expect(receipt.memoryUsed, isTrue);
    expect(receipt.realInferenceClaimed, isFalse);
    expect(receipt.posedAsFlowTracker, isFalse);
    expect(track.realTrackerInvented, isFalse);
    track.confirmCut(const SourcePts(1, 10));
    expect(track.memoryClearedAtCut, isTrue);
    expect(track.paidApiCalled, isFalse);
  });
}
