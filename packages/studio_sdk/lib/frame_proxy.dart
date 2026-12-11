import 'preview_cache.dart';

final class TimelinePreviewFrame {
  const TimelinePreviewFrame({
    required this.pixels,
    required this.snapshotHash,
    required this.playbackGeneration,
    required this.clockEpoch,
    required this.clockSample,
    required this.clipId,
    required this.assetId,
    required this.proxyIndex,
    required this.gap,
  });
  final SourcePreviewFrame pixels;
  final String snapshotHash, clipId;
  final String? assetId;
  final int playbackGeneration, clockEpoch, clockSample, proxyIndex;
  final bool gap;
}
