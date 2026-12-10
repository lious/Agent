import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' show fitProgramRgbaIntoOutput;

import 'preview_cache.dart';

/// Real S1 program-frame source: [TimelineVideoGraph] sampling + native
/// `sm_preview` CPU compose of timeline media (same node as Foundation export).
///
/// Reads [ProgramCompositorInput.snapshot]:
/// - When [NormalizedTimelineSnapshot.fixedProjectJson] is set (export task),
///   samples that frozen ProjectDocument — not later live edits.
/// - When null (monitor), samples [liveDocument].
///
/// Honest limits (do not read a green test as product consistency):
/// - After design v6 §6.4 S1, native `preview_pixels` returns the composed
///   frame size (source limited by FRAME_SIZE_LIMIT 8192 after t552u). Monitor
///   display may still proportionally downscale after compose.
/// - Requires a [ProjectDocument] admitted by [TimelineVideoGraph] (single
///   video track, rate=1, black background, etc.). Caption-bearing projects
///   are sampled via a caption-stripped copy; captions must be redrawn by
///   [S1ProgramCompositor.coverageForCaption].
///
/// Bind with workbench timeline (not StudioWorkspace.current):
/// `S1NativeCpuFrameSource(liveDocument: () => session.nleDocument,
///   previewDocumentAt: workspace.previewTimelineDocumentAt)`.
final class S1NativeCpuFrameSource {
  S1NativeCpuFrameSource({
    required this.liveDocument,
    required this.previewDocumentAt,
  });

  /// Live workbench ProjectDocument (monitor / RealtimePlaybackOutlet).
  /// Product binds the session nleDocument, not StudioWorkspace.current.
  final ProjectDocument Function() liveDocument;

  /// Preview a specific document at time. Export must pass the frozen document
  /// so live edits after export-start do not change that task's frames.
  final Future<SourcePreviewFrame> Function(ProjectDocument document, Q time)
  previewDocumentAt;

  /// Callable as [S1NativeProgramFrameSource].
  Future<ProgramFramePixels> call(ProgramCompositorInput input) async {
    final fixed = input.snapshot.fixedProjectJson;
    final ProjectDocument liveOrFixed;
    if (fixed != null) {
      liveOrFixed = ProjectDocument.fromJson(Map<String, dynamic>.from(fixed));
    } else {
      liveOrFixed = liveDocument();
    }
    // TimelineVideoGraph still refuses caption-bearing docs
    // (CAPTION_RENDER_POLICY_NOT_IMPLEMENTED). Strip captions for video
    // sampling only; S1ProgramCompositor draws them after via
    // coverageForCaption — not a silent product drop.
    final raw = Map<String, dynamic>.from(liveOrFixed.toJson());
    final hadCaptions = (raw['captions'] as List?)?.isNotEmpty ?? false;
    final doc = hadCaptions
        ? ProjectDocument.fromJson(
            projectDocumentJsonWithoutCaptionsForVideoGraph(raw),
          )
        : liveOrFixed;
    if (hadCaptions && input.snapshot.captionEntries.isEmpty) {
      // Snapshot omitted captions while the project still has them — would
      // silently lose cues. Refuse rather than drop.
      throw const StudioException('S4_CAPTION_SNAPSHOT_MISMATCH');
    }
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
    final point = graph.sampleFrame(time);
    final preview = await previewDocumentAt(doc, time);
    var width = preview.width;
    var height = preview.height;
    var rgba = Uint8List.fromList(preview.rgba);
    // Image Asset clips have no stream size guard. Place the decoded still on
    // the opaque-black program canvas (design 3.10 proportional fit + pad).
    if (!point.isGap && point.assetId != null) {
      final assets = doc.toJson()['assets'] as List;
      final asset = assets.cast<Map>().where((a) => a['id'] == point.assetId);
      if (asset.isNotEmpty && asset.first['kind'] == 'image') {
        if (width != graph.previewWidth || height != graph.previewHeight) {
          final fitted = fitProgramRgbaIntoOutput(
            sourceWidth: width,
            sourceHeight: height,
            sourceRgba: rgba,
            outputWidth: graph.previewWidth,
            outputHeight: graph.previewHeight,
          );
          width = fitted.width;
          height = fitted.height;
          rgba = fitted.rgba;
        }
      }
    }
    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId:
            's1-native-cpu-${doc.hash}-f${input.deliveryFrameIndex}',
      ),
      width: width,
      height: height,
      rgba: rgba,
    );
  }
}
