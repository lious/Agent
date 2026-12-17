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
    this.admitPictureSamplingDocument,
  });

  /// Live workbench ProjectDocument (monitor / RealtimePlaybackOutlet).
  /// Product binds the session nleDocument, not StudioWorkspace.current.
  final ProjectDocument Function() liveDocument;

  /// Preview a specific document at time. Export must pass the frozen document
  /// so live edits after export-start do not change that task's frames.
  final Future<SourcePreviewFrame> Function(ProjectDocument document, Q time)
  previewDocumentAt;

  /// Sampling-only admission for workbench media that has no CAS blob.
  /// Applied before [TimelineVideoGraph], which still uses writable admission.
  final Future<ProjectDocument> Function(
    ProjectDocument document, [
    Map<String, String>? mediaBinUriByAssetId,
  ])?
  admitPictureSamplingDocument;

  /// Callable as [S1NativeProgramFrameSource].
  Future<ProgramFramePixels> call(ProgramCompositorInput input) async {
    final fixed = input.snapshot.fixedProjectJson;
    final ProjectDocument liveOrFixed;
    if (fixed != null) {
      liveOrFixed = ProjectDocument.fromJson(Map<String, dynamic>.from(fixed));
    } else {
      liveOrFixed = liveDocument();
    }
    // TimelineVideoGraph still refuses caption-bearing docs by default.
    // Sampling uses ignoreCaptionsForSampling; S1ProgramCompositor redraws
    // via coverageForCaption — not a silent product drop.
    final raw = Map<String, dynamic>.from(liveOrFixed.toJson());
    final hadCaptions = (raw['captions'] as List?)?.isNotEmpty ?? false;
    final captionsVisible = isCaptionTrackVisibleInProject(raw);
    var doc = liveOrFixed;
    final admit = admitPictureSamplingDocument;
    if (admit != null) {
      doc = await admit(doc, input.snapshot.mediaBinUriByAssetId);
    }
    if (hadCaptions &&
        captionsVisible &&
        input.snapshot.captionEntries.isEmpty) {
      // Snapshot omitted captions while the project still has visible captions —
      // would silently lose cues. Refuse rather than drop.
      throw const StudioException('S4_CAPTION_SNAPSHOT_MISMATCH');
    }

    final docJson = Map<String, dynamic>.from(doc.toJson());
    final videoTracks = videoTracksSortedByOrder(docJson);
    // Design 3.11 item 10: linear + piecewise share RetimeMap.sourceAt with
    // program audio. Curves / missing knots still refuse.
    for (final track in videoTracks) {
      for (final item in (track['items'] as List? ?? const [])) {
        if (item is! Map) continue;
        if (item['timeMap'] is! Map) continue;
        RetimeMap.fromClipTimeMap(Map<String, dynamic>.from(item));
      }
    }

    final seq0 = Map<String, dynamic>.from(
      (docJson['sequences'] as List).first as Map,
    );
    final visibleIds = visibleVideoTrackIds(seq0);
    final visibleVideoTracks = [
      for (final track in videoTracks)
        if (visibleIds.contains(track['id'])) track,
    ];

    if (visibleVideoTracks.isEmpty) {
      final canvas = seq0['canvas'] as Map;
      final width = canvas['width'] as int;
      final height = canvas['height'] as int;
      final fps = FrameRate(seq0['frameRate']['n'], seq0['frameRate']['d']);
      final duration = Q.fromJson(
        Map<String, dynamic>.from(seq0['duration'] as Map),
      );
      final frameCount = fps.frameIndex(duration, Rounding.tiesToEven);
      if (input.deliveryFrameIndex < 0 ||
          BigInt.from(input.deliveryFrameIndex) >= frameCount) {
        throw const StudioException('S1_DELIVERY_FRAME_OUT_OF_RANGE');
      }
      return ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: input.deliveryFrameIndex,
          effectEvaluationId:
              's1-native-cpu-hidden-${doc.hash}-f${input.deliveryFrameIndex}',
        ),
        width: width,
        height: height,
        rgba: opaqueBlackProgramRgba(width, height),
      );
    }

    if (videoTracks.length > 1) {
      return _composeStackedVideoTracks(
        doc: doc,
        docJson: docJson,
        videoTracks: visibleVideoTracks,
        input: input,
      );
    }

    // Single-track (or empty): TimelineVideoGraph admit path.
    final graph = TimelineVideoGraph(
      doc,
      allowSourceCanvasMismatch: true,
      ignoreCaptionsForSampling: hadCaptions,
    );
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
      if (asset.isNotEmpty &&
          (asset.first['kind'] == 'image' || asset.first['kind'] == 'video')) {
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

  /// Design §4.7 multi-video-track: order ascending, source-over + clip opacity.
  /// Each track is sampled via a single-track TimelineVideoGraph (gaps skipped
  /// so upper-track black gaps do not erase lower tracks).
  Future<ProgramFramePixels> _composeStackedVideoTracks({
    required ProjectDocument doc,
    required Map<String, dynamic> docJson,
    required List<Map<String, dynamic>> videoTracks,
    required ProgramCompositorInput input,
  }) async {
    final seq = docJson['sequences'][0] as Map;
    final canvas = seq['canvas'] as Map;
    final width = canvas['width'] as int;
    final height = canvas['height'] as int;
    final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
    final duration = Q.fromJson(Map<String, dynamic>.from(seq['duration'] as Map));
    final frameCount = fps.frameIndex(duration, Rounding.tiesToEven);
    if (input.deliveryFrameIndex < 0 ||
        BigInt.from(input.deliveryFrameIndex) >= frameCount) {
      throw const StudioException('S1_DELIVERY_FRAME_OUT_OF_RANGE');
    }
    final time = fps.frameTime(BigInt.from(input.deliveryFrameIndex));
    final acc = opaqueBlackProgramRgba(width, height);

    for (final track in videoTracks) {
      final singleJson = projectJsonWithSingleVideoTrack(
        projectJson: docJson,
        videoTrack: track,
      );
      final singleDoc = ProjectDocument.fromJson(singleJson);
      final singleHadCaptions =
          ((singleDoc.toJson()['captions'] as List?)?.isNotEmpty) ?? false;
      final graph = TimelineVideoGraph(
        singleDoc,
        allowSourceCanvasMismatch: true,
        ignoreCaptionsForSampling: singleHadCaptions,
      );
      final point = graph.sampleFrame(time);
      if (point.isGap) continue;
      // Preview at full opacity; apply point.opacityQ16 once in source-over.
      // Otherwise _previewTimelineDocument composites opacity onto opaque black
      // and stacking multiplies opacity again (double darken / black covers lower).
      final ProjectDocument previewDoc;
      if (point.opacityQ16 == 65536) {
        previewDoc = singleDoc;
      } else {
        previewDoc = ProjectDocument.fromJson(
          projectJsonWithFullOpacityForTrackStack(
            singleJson,
            clipId: point.clipId,
          ),
        );
      }
      final preview = await previewDocumentAt(previewDoc, time);
      var tw = preview.width;
      var th = preview.height;
      var rgba = Uint8List.fromList(preview.rgba);
      if (point.assetId != null) {
        final assets = singleDoc.toJson()['assets'] as List;
        final asset =
            assets.cast<Map>().where((a) => a['id'] == point.assetId);
        if (asset.isNotEmpty &&
            (asset.first['kind'] == 'image' ||
                asset.first['kind'] == 'video')) {
          if (tw != width || th != height) {
            // Multi-track stack only: transparent letterbox so pads do not
            // cover lower tracks (design §4.7). Final program canvas remains
            // opaque black via the accumulator started as opaqueBlackProgramRgba.
            final fitted = fitProgramRgbaIntoOutput(
              sourceWidth: tw,
              sourceHeight: th,
              sourceRgba: rgba,
              outputWidth: width,
              outputHeight: height,
              padAlpha: 0,
            );
            tw = fitted.width;
            th = fitted.height;
            rgba = fitted.rgba;
          }
        }
      }
      if (tw != width || th != height || rgba.length != acc.length) {
        throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
      }
      sourceOverVideoTrackRgba(
        destination: acc,
        source: rgba,
        opacityQ16: point.opacityQ16,
      );
    }

    return ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId:
            's1-native-cpu-stack-${doc.hash}-f${input.deliveryFrameIndex}',
      ),
      width: width,
      height: height,
      rgba: acc,
    );
  }
}
