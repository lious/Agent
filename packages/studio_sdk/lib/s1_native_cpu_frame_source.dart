import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'preview_cache.dart';

/// Real S1 program-frame source: [TimelineVideoGraph] sampling + native
/// `sm_preview` CPU compose of timeline media (same node as Foundation export).
///
/// Honest limits (do not read a green test as product consistency):
/// - Native `preview_pixels` still caps RGBA long edge at 128. For canvases
///   whose long edge is ≤128 this buffer **is** full canvas size; for larger
///   canvases it is a downsampled view of the same YUV420 compose node.
/// - Requires a [ProjectDocument] admitted by [TimelineVideoGraph] (single
///   video track, rate=1, no captions, black background, etc.).
///
/// Bind with:
/// `S1NativeCpuFrameSource(document: () => workspace.current,
///   previewTimelineAt: workspace.previewTimelineAt)`.
final class S1NativeCpuFrameSource {
  S1NativeCpuFrameSource({
    required this.document,
    required this.previewTimelineAt,
  });

  /// Current project document (re-read each compose so edits are visible).
  final ProjectDocument Function() document;

  /// Foundation still-preview entry: TimelineVideoGraph + NativeMedia.
  final Future<SourcePreviewFrame> Function(Q time) previewTimelineAt;

  /// Callable as [S1NativeProgramFrameSource].
  Future<ProgramFramePixels> call(ProgramCompositorInput input) async {
    final doc = document();
    // Admit the same S1 graph constraints the encoder uses.
    final graph = TimelineVideoGraph(doc);
    final seq = doc.toJson()['sequences'][0] as Map;
    final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
    final frameCount = fps.frameIndex(graph.duration, Rounding.tiesToEven);
    if (input.deliveryFrameIndex < 0 ||
        BigInt.from(input.deliveryFrameIndex) >= frameCount) {
      throw const StudioException('S1_DELIVERY_FRAME_OUT_OF_RANGE');
    }
    final time = fps.frameTime(BigInt.from(input.deliveryFrameIndex));
    // sampleFrame aligns presentation to the same delivery grid as export.
    graph.sampleFrame(time);
    final preview = await previewTimelineAt(time);
    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId:
            's1-native-cpu-${doc.hash}-f${input.deliveryFrameIndex}',
      ),
      width: preview.width,
      height: preview.height,
      rgba: Uint8List.fromList(preview.rgba),
    );
  }
}
