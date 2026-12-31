import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart'
    show ClipColorGradeSpec, applyClipColorGradeToRgba8;
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        ClipAdjustmentLayerException,
        ClipAdjustmentLayerSpec,
        ClipMotionMaskException,
        ClipMotionMaskSpec,
        ClipRetimeException,
        ClipRetimeSpec,
        applyClipAdjustmentLayerToRgba8,
        applyClipMotionMaskToRgba8;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' show fitProgramRgbaIntoOutput;

import 'clip_retime_source_override.dart';
import 'preview_cache.dart';

export 'package:studio_color_hdr/studio_color_hdr.dart' show ClipColorGradeSpec;
export 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        ClipAdjustmentLayerException,
        ClipAdjustmentLayerSpec,
        ClipMotionMaskException,
        ClipMotionMaskSpec,
        ClipRetimeException,
        ClipRetimeSpec;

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
final class NestedRenderedRgbaLayer {
  const NestedRenderedRgbaLayer({
    required this.rgba,
    this.groupStack = const [],
  });

  final Uint8List rgba;
  final List<NestedOpacityGroup> groupStack;
}

void _composeStraightAlphaOverRgba(Uint8List dst, List<int> src) {
  final len = dst.length;
  for (var i = 0; i < len; i += 4) {
    final sa = src[i + 3];
    if (sa == 0) continue;
    if (sa == 255) {
      dst[i] = src[i];
      dst[i + 1] = src[i + 1];
      dst[i + 2] = src[i + 2];
      dst[i + 3] = 255;
      continue;
    }
    final da = dst[i + 3];
    if (da == 0) {
      dst[i] = src[i];
      dst[i + 1] = src[i + 1];
      dst[i + 2] = src[i + 2];
      dst[i + 3] = sa;
      continue;
    }
    final saF = sa / 255.0;
    final daF = da / 255.0;
    final invSa = 1.0 - saF;
    final outA = saF + daF * invSa;
    dst[i] = ((src[i] * saF + dst[i] * daF * invSa) / outA)
        .round()
        .clamp(0, 255);
    dst[i + 1] = ((src[i + 1] * saF + dst[i + 1] * daF * invSa) / outA)
        .round()
        .clamp(0, 255);
    dst[i + 2] = ((src[i + 2] * saF + dst[i + 2] * daF * invSa) / outA)
        .round()
        .clamp(0, 255);
    dst[i + 3] = (outA * 255.0).round().clamp(0, 255);
  }
}

Uint8List composeNestedRgbaLayerStack({
  required int width,
  required int height,
  required List<NestedRenderedRgbaLayer> layers,
  required bool layerCoverage,
}) {
  final byteCount = width * height * 4;
  final canvas = Uint8List(byteCount);
  if (!layerCoverage) {
    for (var i = 3; i < byteCount; i += 4) {
      canvas[i] = 255;
    }
  }
  final stack = <({NestedOpacityGroup group, Uint8List buffer})>[];

  void popOne() {
    final popped = stack.removeLast();
    final buf = popped.buffer;
    final op = popped.group.opacityQ16;
    if (op < 65536) {
      for (var i = 3; i < byteCount; i += 4) {
        buf[i] = ((buf[i] * op) + 32768) >> 16;
      }
    }
    final target = stack.isEmpty ? canvas : stack.last.buffer;
    _composeStraightAlphaOverRgba(target, buf);
  }

  for (final layer in layers) {
    final targetStack = layer.groupStack;
    var common = 0;
    final minLen =
        stack.length < targetStack.length ? stack.length : targetStack.length;
    while (common < minLen &&
        stack[common].group.groupKey == targetStack[common].groupKey) {
      common++;
    }
    while (stack.length > common) {
      popOne();
    }
    for (var i = common; i < targetStack.length; i++) {
      stack.add((group: targetStack[i], buffer: Uint8List(byteCount)));
    }
    final dst = stack.isEmpty ? canvas : stack.last.buffer;
    _composeStraightAlphaOverRgba(dst, layer.rgba);
  }
  while (stack.isNotEmpty) {
    popOne();
  }
  return canvas;
}

final class S1NativeCpuFrameSource {
  S1NativeCpuFrameSource({
    required this.liveDocument,
    required this.previewDocumentAt,
    this.previewLayerDocumentAt,
    this.previewIsolatedTransitionLegAt,
    this.composeVideoTrackStack,
    this.admitPictureSamplingDocument,
    this.snapshotBytes,
  });

  /// Live workbench ProjectDocument (monitor / RealtimePlaybackOutlet).
  /// Product binds the session nleDocument, not StudioWorkspace.current.
  final ProjectDocument Function() liveDocument;

  /// Preview a specific document at time. Export must pass the frozen document
  /// so live edits after export-start do not change that task's frames.
  final Future<SourcePreviewFrame> Function(ProjectDocument document, Q time)
  previewDocumentAt;

  /// PEC G12: straight BT.709 RGB + geometric coverage alpha C layer sampler.
  /// When provided (StudioWorkspace monitor / Foundation / encodeS1), multi-track
  /// stacking samples layers via native sm_preview_layer_coverage.
  final Future<SourcePreviewFrame> Function(ProjectDocument document, Q time)?
  previewLayerDocumentAt;

  /// PEC G40: optional sampler for isolated upper-track transition legs.
  /// Same signature as [previewLayerDocumentAt]. StudioWorkspace supplies a
  /// sampler that keeps transparent still + non-identity mask transform
  /// refused on isolated legs. When null, falls back to
  /// [previewLayerDocumentAt] (known limitation for external callers).
  final Future<SourcePreviewFrame> Function(ProjectDocument document, Q time)?
  previewIsolatedTransitionLegAt;

  /// PEC G12: native FP32 linear-light premultiplied source-over stack composer.
  /// When null (synthetic pure-Dart tests without NativeMedia), falls back to
  /// [composeVideoTrackStackLinearLightReference] (same linear-light math).
  final Future<Uint8List> Function({
    required int width,
    required int height,
    required List<({Uint8List rgba, int opacityQ16})> layers,
  })?
  composeVideoTrackStack;

  /// Sampling-only admission for workbench media that has no CAS blob.
  /// Applied before [TimelineVideoGraph], which still uses writable admission.
  final Future<ProjectDocument> Function(
    ProjectDocument document, [
    Map<String, String>? mediaBinUriByAssetId,
  ])?
  admitPictureSamplingDocument;

  final Map<String, List<int>>? snapshotBytes;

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
    if (input.snapshot.burnCaptions &&
        hadCaptions &&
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
        rgba: _backgroundFill(seq0, width, height),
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
      snapshotBytes: snapshotBytes,
      allowOffscreenGroupOpacity: true,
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
    final pointLayers = graph.sampleLayersAt(time);
    _refuseNestedSnapshotEffects(pointLayers, input.snapshot);
    _refuseRootNestedSequenceClipIfRetimed(docJson, fps, time, input.snapshot);
    final point = graph.sampleFrame(time);
    if (!point.isGap && point.secondary != null) {
      _refuseNativeTransitionIfGraded(point, input.snapshot);
      _refuseNativeTransitionIfMotionMasked(point, input.snapshot);
      _refuseNativeTransitionIfAdjustmentLayer(point, input.snapshot);
      _refuseNativeTransitionIfRetimed(point, input.snapshot);
    }
    final singleRetimeOverrides =
        (!point.isGap && !point.isNestedResolved && point.secondary == null)
        ? _computeClipRetimeSourceOverride(
            docJson: docJson,
            clipId: point.clipId,
            fps: fps,
            time: time,
            snapshot: input.snapshot,
          )
        : const <String, Q>{};
    final singleBackground = parseOpaqueSequenceBackgroundRgba(
      seq['backgroundRGBA'],
    );
    final singleMotionNonIdentity =
        !point.isGap &&
        !point.isNestedResolved &&
        point.secondary == null &&
        singleBackground != null &&
        _isOpaqueBlack(singleBackground) &&
        _hasNonIdentityClipMotionMask(point.clipId, input.snapshot);

    late int width;
    late int height;
    late Uint8List rgba;

    if (singleMotionNonIdentity) {
      // Single-track opaque black with non-identity motion/mask: resample at
      // full opacity through previewDocumentAt when point.opacityQ16 != 65536
      // so document opacity is not applied twice, then stack once over black.
      final ProjectDocument sampleDoc;
      if (point.opacityQ16 == 65536) {
        sampleDoc = doc;
      } else {
        sampleDoc = ProjectDocument.fromJson(
          projectJsonWithFullOpacityForTrackStack(
            Map<String, dynamic>.from(doc.toJson()),
            clipId: point.clipId,
          ),
        );
      }
      final preview = await runWithClipRetimeSourceOverride(
        singleRetimeOverrides,
        () => previewDocumentAt(sampleDoc, time),
      );
      width = preview.width;
      height = preview.height;
      rgba = Uint8List.fromList(preview.rgba);
      rgba = _gradeClipRgba(rgba, point.clipId, input.snapshot);
      final motionResult = _applyClipMotionMaskRgba(
        rgba: rgba,
        width: width,
        height: height,
        clipId: point.clipId,
        docJson: docJson,
        time: time,
        snapshot: input.snapshot,
      );
      rgba = motionResult.rgba;
      final cw = graph.previewWidth;
      final ch = graph.previewHeight;
      if (width != cw || height != ch) {
        final fitted = fitProgramRgbaIntoOutput(
          sourceWidth: width,
          sourceHeight: height,
          sourceRgba: rgba,
          outputWidth: cw,
          outputHeight: ch,
          padAlpha: 0,
        );
        width = fitted.width;
        height = fitted.height;
        rgba = fitted.rgba;
      }
      if (width != cw || height != ch || rgba.length != cw * ch * 4) {
        throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
      }
      rgba = _applyClipAdjustmentLayerRgba(
        rgba: rgba,
        width: width,
        height: height,
        clipId: point.clipId,
        docJson: docJson,
        time: time,
        snapshot: input.snapshot,
        layerOpacity: point.opacityQ16 / 65536.0,
      );
      rgba = await _stackOverBackground(
        width: cw,
        height: ch,
        backgroundRgba8: singleBackground,
        layers: [
          (
            rgba: rgba,
            opacityQ16: _effectiveOpacityQ16(
              point.opacityQ16,
              motionResult.opacityFactor,
            ),
          ),
        ],
      );
      width = cw;
      height = ch;
    } else {
      final preview = await runWithClipRetimeSourceOverride(
        singleRetimeOverrides,
        () => previewDocumentAt(doc, time),
      );
      width = preview.width;
      height = preview.height;
      rgba = Uint8List.fromList(preview.rgba);
      if (!point.isGap &&
          !point.isNestedResolved &&
          point.secondary == null &&
          singleBackground != null &&
          _isOpaqueBlack(singleBackground)) {
        rgba = _gradeClipRgba(rgba, point.clipId, input.snapshot);
      }
      // Image Asset clips have no stream size guard. Place the decoded still on
      // the opaque-black program canvas (design 3.10 proportional fit + pad).
      if (!point.isGap && point.assetId != null) {
        final assets = doc.toJson()['assets'] as List;
        final asset = assets.cast<Map>().where((a) => a['id'] == point.assetId);
        if (asset.isNotEmpty &&
            (asset.first['kind'] == 'image' ||
                asset.first['kind'] == 'video')) {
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
      if (!point.isGap &&
          !point.isNestedResolved &&
          point.secondary == null &&
          singleBackground != null &&
          _isOpaqueBlack(singleBackground)) {
        rgba = _applyClipAdjustmentLayerRgba(
          rgba: rgba,
          width: width,
          height: height,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
          layerOpacity: point.opacityQ16 / 65536.0,
        );
      }
      if (singleBackground == null) {
        throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
      }
      if (!_isOpaqueBlack(singleBackground)) {
        // PEC G15: gaps fill the canvas background; visible clips are sampled as
        // straight-color + coverage layers (opacity applied once in the linear
        // light stack) and composited over the opaque background cloth, so
        // opacity < 1, crop, scale and letterbox reveal the background exactly
        // as encodeS1 export does.
        if (point.isGap) {
          rgba = opaqueProgramBackgroundRgba(
            graph.previewWidth,
            graph.previewHeight,
            singleBackground,
          );
          width = graph.previewWidth;
          height = graph.previewHeight;
        } else {
          final layerSample = previewLayerDocumentAt;
          if (layerSample == null) {
            // Without coverage sampling the clip is already blended onto black;
            // refuse rather than silently show black where background shows.
            throw const StudioException('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
          }
          final ProjectDocument layerDoc;
          if (point.isNestedResolved || point.opacityQ16 == 65536) {
            layerDoc = doc;
          } else {
            layerDoc = ProjectDocument.fromJson(
              projectJsonWithFullOpacityForTrackStack(
                Map<String, dynamic>.from(doc.toJson()),
                clipId: point.clipId,
              ),
            );
          }
          final layer = await runWithClipRetimeSourceOverride(
            singleRetimeOverrides,
            () => layerSample(layerDoc, time),
          );
          var lw = layer.width;
          var lh = layer.height;
          var lrgba = Uint8List.fromList(layer.rgba);
          var effectiveOpacityQ16 =
              point.isNestedResolved ? 65536 : point.opacityQ16;
          if (point.secondary == null && !point.isNestedResolved) {
            lrgba = _gradeClipRgba(lrgba, point.clipId, input.snapshot);
            final motionResult = _applyClipMotionMaskRgba(
              rgba: lrgba,
              width: lw,
              height: lh,
              clipId: point.clipId,
              docJson: docJson,
              time: time,
              snapshot: input.snapshot,
            );
            lrgba = motionResult.rgba;
            effectiveOpacityQ16 = _effectiveOpacityQ16(
              point.opacityQ16,
              motionResult.opacityFactor,
            );
          }
          final cw = graph.previewWidth;
          final ch = graph.previewHeight;
          if (lw != cw || lh != ch) {
            final fitted = fitProgramRgbaIntoOutput(
              sourceWidth: lw,
              sourceHeight: lh,
              sourceRgba: lrgba,
              outputWidth: cw,
              outputHeight: ch,
              padAlpha: 0,
            );
            lw = fitted.width;
            lh = fitted.height;
            lrgba = fitted.rgba;
          }
          if (lw != cw || lh != ch || lrgba.length != cw * ch * 4) {
            throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
          }
          if (point.secondary == null && !point.isNestedResolved) {
            lrgba = _applyClipAdjustmentLayerRgba(
              rgba: lrgba,
              width: lw,
              height: lh,
              clipId: point.clipId,
              docJson: docJson,
              time: time,
              snapshot: input.snapshot,
              layerOpacity: point.opacityQ16 / 65536.0,
            );
          }
          rgba = await _stackOverBackground(
            width: cw,
            height: ch,
            backgroundRgba8: singleBackground,
            layers: [(rgba: lrgba, opacityQ16: effectiveOpacityQ16)],
          );
          width = cw;
          height = ch;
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

  static ClipColorGradeSpec? _clipColorGradeSpec(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final grades = snapshot.clipColorGradesByClipId;
    if (grades == null || grades.isEmpty) return null;
    final raw = grades[clipId];
    if (raw == null || raw.isEmpty) return null;
    return ClipColorGradeSpec.fromProfessionalClipConfig(raw);
  }

  static bool _hasNonIdentityClipColorGrade(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _clipColorGradeSpec(clipId, snapshot);
    return spec != null && !spec.isIdentity;
  }

  static Uint8List _gradeClipRgba(
    Uint8List rgba,
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _clipColorGradeSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) return rgba;
    return applyClipColorGradeToRgba8(rgba, spec);
  }

  static void _refuseNativeTransitionIfGraded(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return;
    if (_hasNonIdentityClipColorGrade(point.clipId, snapshot) ||
        _hasNonIdentityClipColorGrade(secondary.clipId, snapshot)) {
      throw const StudioException('CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED');
    }
  }

  static ClipMotionMaskSpec? _clipMotionMaskSpec(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final masks = snapshot.clipMotionMasksByClipId;
    if (masks == null || masks.isEmpty) return null;
    final raw = masks[clipId];
    if (raw == null || raw.isEmpty) return null;
    try {
      return ClipMotionMaskSpec.fromProfessionalClipConfig(raw);
    } on ClipMotionMaskException catch (error) {
      throw StudioException(error.code);
    }
  }

  static bool _hasNonIdentityClipMotionMask(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _clipMotionMaskSpec(clipId, snapshot);
    return spec != null && !spec.isIdentity;
  }

  static void _refuseNativeTransitionIfMotionMasked(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return;
    if (_hasNonIdentityClipMotionMask(point.clipId, snapshot) ||
        _hasNonIdentityClipMotionMask(secondary.clipId, snapshot)) {
      throw const StudioException('CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED');
    }
  }

  static ClipAdjustmentLayerSpec? _clipAdjustmentLayerSpec(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final adjustments = snapshot.clipAdjustmentLayersByClipId;
    if (adjustments == null || adjustments.isEmpty) return null;
    final raw = adjustments[clipId];
    if (raw == null || raw.isEmpty) return null;
    try {
      return ClipAdjustmentLayerSpec.fromProfessionalClipConfig(raw);
    } on ClipAdjustmentLayerException catch (error) {
      throw StudioException(error.code);
    }
  }

  static bool _hasNonIdentityClipAdjustmentLayer(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _clipAdjustmentLayerSpec(clipId, snapshot);
    return spec != null && !spec.isIdentity;
  }

  static void _refuseNativeTransitionIfAdjustmentLayer(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return;
    if (_hasNonIdentityClipAdjustmentLayer(point.clipId, snapshot) ||
        _hasNonIdentityClipAdjustmentLayer(secondary.clipId, snapshot)) {
      throw const StudioException(
        'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
      );
    }
  }

  static Uint8List _applyClipAdjustmentLayerRgba({
    required Uint8List rgba,
    required int width,
    required int height,
    required String clipId,
    required Map<String, dynamic> docJson,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
    required double layerOpacity,
  }) {
    final spec = _clipAdjustmentLayerSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) return rgba;
    return applyClipAdjustmentLayerToRgba8(
      rgba: rgba,
      width: width,
      height: height,
      spec: spec,
      localTimeSec: _clipLocalTimeSec(docJson, clipId, time),
      layerOpacity: layerOpacity,
    );
  }

  static ClipRetimeSpec? _clipRetimeSpec(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final retimes = snapshot.clipRetimeByClipId;
    if (retimes == null || retimes.isEmpty) return null;
    final raw = retimes[clipId];
    if (raw == null || raw.isEmpty) return null;
    try {
      return ClipRetimeSpec.fromProfessionalClipConfig(raw);
    } on ClipRetimeException catch (error) {
      throw StudioException(error.code);
    }
  }

  static bool _hasNonIdentityClipRetime(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _clipRetimeSpec(clipId, snapshot);
    return spec != null && !spec.isIdentity;
  }

  static void _refuseNativeTransitionIfRetimed(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return;
    if (_hasNonIdentityClipRetime(point.clipId, snapshot) ||
        _hasNonIdentityClipRetime(secondary.clipId, snapshot)) {
      throw const StudioException('CLIP_RETIME_TRANSITION_UNSUPPORTED');
    }
  }

  static void _refuseRootNestedSequenceClipIfRetimed(
    Map<String, dynamic> docJson,
    FrameRate fps,
    Q time,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final retimes = snapshot.clipRetimeByClipId;
    if (retimes == null || retimes.isEmpty) return;
    final tq = fps.quantize(time, Rounding.floor);
    final sequences = docJson['sequences'];
    if (sequences is! List || sequences.isEmpty) return;
    final rootSeqId = docJson['rootSequenceId'] as String?;
    Map? rootSeq;
    for (final rawSeq in sequences) {
      if (rawSeq is! Map) continue;
      if (rootSeqId == null || rawSeq['id'] == rootSeqId) {
        rootSeq = rawSeq;
        break;
      }
    }
    rootSeq ??= sequences.first as Map?;
    final tracks = rootSeq?['tracks'];
    if (tracks is! List) return;
    for (final rawTrack in tracks) {
      if (rawTrack is! Map || rawTrack['kind'] != 'video') continue;
      final items = rawTrack['items'];
      if (items is! List) continue;
      for (final rawItem in items) {
        if (rawItem is! Map || rawItem['enabled'] == false) continue;
        final source = rawItem['source'];
        if (source is! Map || source['kind'] != 'sequence') continue;
        final range = rawItem['timelineRange'];
        if (range is! Map || range['start'] is! Map || range['duration'] is! Map) {
          continue;
        }
        final start = Q.fromJson(
          Map<String, dynamic>.from(range['start'] as Map),
        );
        final duration = Q.fromJson(
          Map<String, dynamic>.from(range['duration'] as Map),
        );
        if (tq < start || tq >= start + duration) continue;
        final id = rawItem['id'];
        if (id is String && _hasNonIdentityClipRetime(id, snapshot)) {
          throw const StudioException(
            'UNSUPPORTED_EDIT_TECHNIQUE',
            'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
          );
        }
      }
    }
  }

  /// Exact rational source-time remapping for a retimed clip at delivery [time].
  ///
  /// Formula:
  /// - `tFirst = T0`
  /// - `tLast = fps.quantize(T0 + D, Rounding.floor)` (minus `delta` if `== T0 + D`)
  /// - `F(tq) = sourceRange.start + clipSourceOffsetAt(clip, tq - T0, project)`
  /// - Freeze wins when both freeze and reverse are true: `F(tFirst)`
  /// - Reverse: `F(tFirst + tLast - tq)`
  static Q computeClipRetimeSourceTime({
    required Map<String, dynamic> docJson,
    required Map<String, dynamic> clip,
    required FrameRate fps,
    required Q time,
    required ClipRetimeSpec spec,
  }) {
    final range = clip['timelineRange'] as Map;
    final t0 = Q.fromJson(Map<String, dynamic>.from(range['start'] as Map));
    final dur = Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
    final sourceRange = clip['sourceRange'] as Map;
    final sourceStart = Q.fromJson(
      Map<String, dynamic>.from(sourceRange['start'] as Map),
    );
    final tq = fps.quantize(time, Rounding.floor);
    final delta = fps.frameTime(BigInt.one);
    final tFirst = t0;
    final tEnd = t0 + dur;
    var tLast = fps.quantize(tEnd, Rounding.floor);
    if (tLast == tEnd) {
      tLast = tLast - delta;
    }
    if (tLast < tFirst) {
      tLast = tFirst;
    }
    final Q targetTimelineTime;
    if (spec.freeze) {
      targetTimelineTime = tFirst;
    } else if (spec.reverse) {
      targetTimelineTime = tFirst + tLast - tq;
    } else {
      targetTimelineTime = tq;
    }
    return sourceStart +
        clipSourceOffsetAt(
          clip,
          targetTimelineTime - t0,
          project: docJson,
        );
  }

  static Map<String, dynamic>? _findClipById(
    Map<String, dynamic> docJson,
    String clipId,
  ) {
    final sequences = docJson['sequences'];
    if (sequences is! List) return null;
    for (final rawSeq in sequences) {
      if (rawSeq is! Map) continue;
      final tracks = rawSeq['tracks'];
      if (tracks is! List) continue;
      for (final rawTrack in tracks) {
        if (rawTrack is! Map) continue;
        final items = rawTrack['items'];
        if (items is! List) continue;
        for (final rawItem in items) {
          if (rawItem is Map && rawItem['id'] == clipId) {
            return Map<String, dynamic>.from(rawItem);
          }
        }
      }
    }
    return null;
  }

  static Map<String, Q> _computeClipRetimeSourceOverride({
    required Map<String, dynamic> docJson,
    required String clipId,
    required FrameRate fps,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
  }) {
    final spec = _clipRetimeSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) return const <String, Q>{};
    final clip = _findClipById(docJson, clipId);
    if (clip == null) return const <String, Q>{};
    final source = clip['source'];
    if (source is Map && source['kind'] == 'sequence') {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
      );
    }
    final targetSourceTime = computeClipRetimeSourceTime(
      docJson: docJson,
      clip: clip,
      fps: fps,
      time: time,
      spec: spec,
    );
    return <String, Q>{clipId: targetSourceTime};
  }

  static void _refuseNestedSnapshotEffects(
    List<TimelineVideoPoint> layers,
    NormalizedTimelineSnapshot snapshot,
  ) {
    for (final layer in layers) {
      if (!layer.isNestedResolved) continue;
      final ids = layer.pathClipIds.isNotEmpty
          ? layer.pathClipIds
          : <String>[layer.clipId];
      for (final id in ids) {
        if (_hasNonIdentityClipColorGrade(id, snapshot) ||
            _hasNonIdentityClipMotionMask(id, snapshot) ||
            _hasNonIdentityClipAdjustmentLayer(id, snapshot) ||
            _hasNonIdentityClipRetime(id, snapshot)) {
          throw const StudioException(
            'UNSUPPORTED_EDIT_TECHNIQUE',
            'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
          );
        }
      }
    }
  }

  static double _secondsFromQ(Q q) => q.n / q.d;

  static double _clipLocalTimeSec(
    Map<String, dynamic> docJson,
    String clipId,
    Q time,
  ) {
    final sequences = docJson['sequences'];
    if (sequences is List) {
      for (final rawSeq in sequences) {
        if (rawSeq is! Map) continue;
        final tracks = rawSeq['tracks'];
        if (tracks is! List) continue;
        for (final rawTrack in tracks) {
          if (rawTrack is! Map) continue;
          final items = rawTrack['items'];
          if (items is! List) continue;
          for (final rawItem in items) {
            if (rawItem is! Map || rawItem['id'] != clipId) continue;
            final range = rawItem['timelineRange'];
            if (range is Map && range['start'] is Map) {
              final clipStart = Q.fromJson(
                Map<String, dynamic>.from(range['start'] as Map),
              );
              final sec = _secondsFromQ(time - clipStart);
              return sec < 0.0 ? 0.0 : sec;
            }
          }
        }
      }
    }
    final fallback = _secondsFromQ(time);
    return fallback < 0.0 ? 0.0 : fallback;
  }

  static ({Uint8List rgba, double opacityFactor}) _applyClipMotionMaskRgba({
    required Uint8List rgba,
    required int width,
    required int height,
    required String clipId,
    required Map<String, dynamic> docJson,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
  }) {
    final spec = _clipMotionMaskSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) {
      return (rgba: rgba, opacityFactor: 1.0);
    }
    final localTimeSec = _clipLocalTimeSec(docJson, clipId, time);
    return applyClipMotionMaskToRgba8(
      rgba: rgba,
      width: width,
      height: height,
      spec: spec,
      localTimeSec: localTimeSec,
    );
  }

  static int _effectiveOpacityQ16(int baseOpacityQ16, double opacityFactor) =>
      (baseOpacityQ16 * opacityFactor).round().clamp(0, 65536);

  static Uint8List _attenuateStraightRgbaAlpha(
    Uint8List rgba,
    double opacityFactor,
  ) {
    if ((opacityFactor - 1.0).abs() <= 1e-9) return rgba;
    final out = Uint8List.fromList(rgba);
    for (var i = 3; i < out.length; i += 4) {
      out[i] = (out[i] * opacityFactor).round().clamp(0, 255);
    }
    return out;
  }

  static bool _isOpaqueBlack(List<int> bg) =>
      bg[0] == 0 && bg[1] == 0 && bg[2] == 0;

  /// PEC G15: background fill for frames without visible video. Opaque black
  /// keeps the legacy buffer; invalid backgrounds refuse fail-closed.
  static Uint8List _backgroundFill(Map seq, int width, int height) {
    final bg = parseOpaqueSequenceBackgroundRgba(seq['backgroundRGBA']);
    if (bg == null) {
      throw const StudioException('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
    }
    if (_isOpaqueBlack(bg)) return opaqueBlackProgramRgba(width, height);
    return opaqueProgramBackgroundRgba(width, height, bg);
  }

  /// PEC G15: stack [layers] bottom-to-top over an opaque [backgroundRgba8]
  /// cloth. A fully opaque background layer is prepended so the native G12
  /// linear-light stack (which starts from black) yields the same result as
  /// the pure-Dart reference initialized with the background.
  Future<Uint8List> _stackOverBackground({
    required int width,
    required int height,
    required List<int> backgroundRgba8,
    required List<({Uint8List rgba, int opacityQ16})> layers,
  }) async {
    final nativeCompose = composeVideoTrackStack;
    if (nativeCompose != null) {
      final bgLayer = opaqueProgramBackgroundRgba(
        width,
        height,
        backgroundRgba8,
      );
      return nativeCompose(
        width: width,
        height: height,
        layers: [(rgba: bgLayer, opacityQ16: 65536), ...layers],
      );
    }
    return composeVideoTrackStackLinearLightReference(
      width: width,
      height: height,
      layers: [
        for (final l in layers)
          LinearTrackStackLayer(rgba: l.rgba, opacityQ16: l.opacityQ16),
      ],
      backgroundRgba8: backgroundRgba8,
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
    final expectedBytes = width * height * 4;
    final sampleLayer = previewLayerDocumentAt ?? previewDocumentAt;
    final stackBackground = parseOpaqueSequenceBackgroundRgba(
      seq['backgroundRGBA'],
    );
    if (stackBackground == null) {
      throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
    }
    Future<Uint8List> composeCurrentStack(
      List<({Uint8List rgba, int opacityQ16})> currentLayers,
    ) async {
      final nativeCompose = composeVideoTrackStack;
      if (!_isOpaqueBlack(stackBackground)) {
        return _stackOverBackground(
          width: width,
          height: height,
          backgroundRgba8: stackBackground,
          layers: currentLayers,
        );
      } else if (nativeCompose != null) {
        return nativeCompose(
          width: width,
          height: height,
          layers: currentLayers,
        );
      } else {
        return composeVideoTrackStackLinearLightReference(
          width: width,
          height: height,
          layers: [
            for (final l in currentLayers)
              LinearTrackStackLayer(rgba: l.rgba, opacityQ16: l.opacityQ16),
          ],
        );
      }
    }
    final layers = <({Uint8List rgba, int opacityQ16})>[];

    for (var trackIndex = 0; trackIndex < videoTracks.length; trackIndex++) {
      final track = videoTracks[trackIndex];
      final trackId = track['id'] as String;
      final singleJson = projectJsonWithSingleVideoTrack(
        projectJson: docJson,
        videoTrack: track,
      );
      // projectJsonWithSingleVideoTrack appends the kept video track after
      // non-video tracks (existing contract). Local admission requires the
      // leading track to be video, so move it to the front of this sampling
      // copy only (PEC G12: multi-track projects that also carry captions).
      final singleSeqs = singleJson['sequences'] as List;
      if (singleSeqs.isNotEmpty) {
        final rootSeqId =
            (singleJson['rootSequenceId'] as String?) ??
            ((singleSeqs.first as Map)['id'] as String);
        for (final rawSeq in singleSeqs) {
          final seqMap = rawSeq as Map;
          if (seqMap['id'] != rootSeqId) continue;
          final seqTracks = seqMap['tracks'] as List;
          final vi = seqTracks.indexWhere(
            (t) => t is Map && t['kind'] == 'video',
          );
          if (vi > 0) {
            final vt = seqTracks.removeAt(vi);
            seqTracks.insert(0, vt);
          }
        }
      }
      final singleDoc = ProjectDocument.fromJson(singleJson);
      final singleHadCaptions =
          ((singleDoc.toJson()['captions'] as List?)?.isNotEmpty) ?? false;
      final graph = TimelineVideoGraph(
        singleDoc,
        allowSourceCanvasMismatch: true,
        ignoreCaptionsForSampling: singleHadCaptions,
        snapshotBytes: snapshotBytes,
        allowOffscreenGroupOpacity: true,
      );
      final pointLayers = graph.sampleLayersAt(time);
      _refuseNestedSnapshotEffects(pointLayers, input.snapshot);
      _refuseRootNestedSequenceClipIfRetimed(
        singleJson,
        fps,
        time,
        input.snapshot,
      );
      final point = graph.sampleFrame(time);
      if (point.isGap) continue;
      final isCrossDissolve = isCrossDissolvePoint(point);
      admitMultiTrackLayerTransition(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        hasTransition: point.secondary != null,
        isCrossDissolve: isCrossDissolve,
        isWipeTransition: isWipeTransitionPoint(point),
        isPushTransition: isPushTransitionPoint(point),
        isSlideTransition: isSlideTransitionPoint(point),
        isDipToColorTransition: isDipToColorTransitionPoint(point),
        isIrisWipeTransition: isIrisWipeTransitionPoint(point),
        isClockWipeTransition: isClockWipeTransitionPoint(point),
        isLumaWipeTransition: isLumaWipeTransitionPoint(point),
        isZoomTransition: isZoomTransitionPoint(point),
      );
      if (point.secondary != null) {
        _refuseNativeTransitionIfAdjustmentLayer(point, input.snapshot);
        _refuseNativeTransitionIfRetimed(point, input.snapshot);
      }
      if (upperTrackDissolveAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isCrossDissolve: isCrossDissolve,
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final dissolved = composeDissolveCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          mixQ16: point.mixQ16,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: dissolved, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G18: non-bottom visible track directional wipe. Sample both legs
      // as isolated single clips with geometric coverage (G17 isolation), then
      // hard-edge select per pixel with the same even boundary as single-track
      // wipe, keeping the chosen leg coverage (incoming attenuated by right
      // clip opacity). Preview and encodeS1 share this frame source.
      if (upperTrackWipeAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isWipeTransition: isWipeTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final wipe = point.wipe!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final wiped = composeWipeCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          progress: wipeSampleProgressAsDouble(wipe),
          direction: wipe.direction,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: wiped, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G19: non-bottom visible track directional push. Sample both legs
      // as isolated single clips with geometric coverage (G17 isolation), then
      // move RGB and coverage by the same even
      // displacement and source-coordinate rule as single-track push, keeping
      // the moved leg coverage (incoming attenuated by right
      // clip opacity). Preview and encodeS1 share this frame source.
      if (upperTrackPushAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isPushTransition: isPushTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final push = point.push!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final pushed = composePushCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          progress: pushSampleProgressAsDouble(push),
          direction: push.direction,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: pushed, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G20: non-bottom visible track directional slide. Sample both legs
      // as isolated single clips with geometric coverage (G17 isolation), then
      // keep outgoing stationary and composite the shifted incoming leg over it
      // in linear light using geometric coverage (incoming attenuated by
      // incoming clip opacity). Preview and encodeS1 share this frame source.
      if (upperTrackSlideAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isSlideTransition: isSlideTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final slide = point.slide!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final slid = composeSlideCoverageLayer(
          width: width,
          height: height,
          outgoing: lRgba,
          incoming: rRgba,
          progress: slideSampleProgressAsDouble(slide),
          direction: slide.direction,
          incomingOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: slid, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G21: non-bottom visible track dipToColor. Sample both legs as
      // isolated single clips with geometric coverage (G17 isolation), then
      // blend the current leg (left in phase 1, right attenuated by right clip
      // opacity in phase 2) with the opaque colorRgb in premultiplied BT.709
      // linear light, interpolating coverage toward 1. Preview and encodeS1
      // share this frame source.
      if (upperTrackDipToColorAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isDipToColorTransition: isDipToColorTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final dip = point.dipToColor!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final dipped = composeDipToColorCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          progress: dipToColorSampleProgressAsDouble(dip),
          colorRgb: dip.colorRgb,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: dipped, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G22: non-bottom visible track irisWipe. Sample both legs as
      // isolated single clips with geometric coverage (G17 isolation), then
      // select one leg per pixel with the hard-edged centered circle rule
      // identical to native render_iris_wipe_frame (irisWipeSelectsIncoming),
      // keeping the selected leg's coverage (incoming attenuated by the right
      // clip opacity). Preview and encodeS1 share this frame source.
      if (upperTrackIrisWipeAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isIrisWipeTransition: isIrisWipeTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final iris = point.irisWipe!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final irised = composeIrisWipeCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          progress: irisWipeSampleProgressAsDouble(iris),
          mode: iris.mode,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: irised, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G23: non-bottom visible track clockWipe. Sample both legs as
      // isolated single clips with geometric coverage (G17 isolation), then
      // select one leg per pixel with the hard-edged 12-o'clock polar sector
      // rule identical to native render_clock_wipe_frame
      // (clockWipeSelectsIncoming), keeping the selected leg's coverage
      // (incoming attenuated by the right clip opacity). Preview and encodeS1
      // share this frame source.
      if (upperTrackClockWipeAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isClockWipeTransition: isClockWipeTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final clock = point.clockWipe!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final clocked = composeClockWipeCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          progress: clockWipeSampleProgressAsDouble(clock),
          direction: clock.direction,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: clocked, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G24: non-bottom visible track lumaWipe. Sample both legs as
      // isolated single clips with geometric coverage (G17 isolation), then
      // blend in linear light with per-pixel lumaWipeWeight computed on
      // incoming black-backed linear RGB (including coverage and right
      // opacity). Preview and encodeS1 share this frame source.
      if (upperTrackLumaWipeAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isLumaWipeTransition: isLumaWipeTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final luma = point.lumaWipe!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final lumad = composeLumaWipeCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          progress: lumaWipeSampleProgressAsDouble(luma),
          softness: luma.softness,
          invert: luma.invert,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: lumad, opacityQ16: point.opacityQ16));
        continue;
      }
      // PEC G25: non-bottom visible track zoom transition. Sample both legs as
      // isolated single clips with geometric coverage (G17 isolation), then
      // resample premultiplied linear RGB + coverage with bilinear weights
      // (outside-source neighbors P = 0, K = 0) and blend by progress.
      // Preview and encodeS1 share this frame source.
      if (upperTrackZoomAdmitted(
        visibleVideoTracks: videoTracks,
        trackId: trackId,
        isZoomTransition: isZoomTransitionPoint(point),
      )) {
        final coverageSampler =
            previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
        if (coverageSampler == null) {
          throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
        }
        final zoom = point.zoom!;
        final leftDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: point,
            time: time,
          ),
        );
        final rightPoint = point.secondary!;
        final rightDoc = ProjectDocument.fromJson(
          projectJsonWithIsolatedTransitionLeg(
            singleJson,
            leg: rightPoint,
            time: time,
          ),
        );
        final leftPreview = await coverageSampler(leftDoc, time);
        final rightPreview = await coverageSampler(rightDoc, time);
        if (leftPreview.width != rightPreview.width ||
            leftPreview.height != rightPreview.height) {
          throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
        }
        var lw = leftPreview.width;
        var lh = leftPreview.height;
        var lRgba = _gradeClipRgba(
          Uint8List.fromList(leftPreview.rgba),
          point.clipId,
          input.snapshot,
        );
        final lMotion = _applyClipMotionMaskRgba(
          rgba: lRgba,
          width: lw,
          height: lh,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        lRgba = _attenuateStraightRgbaAlpha(
          lMotion.rgba,
          lMotion.opacityFactor,
        );
        var rw = rightPreview.width;
        var rh = rightPreview.height;
        var rRgba = _gradeClipRgba(
          Uint8List.fromList(rightPreview.rgba),
          rightPoint.clipId,
          input.snapshot,
        );
        final rMotion = _applyClipMotionMaskRgba(
          rgba: rRgba,
          width: rw,
          height: rh,
          clipId: rightPoint.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rRgba = rMotion.rgba;
        final effectiveRightOpacityQ16 = _effectiveOpacityQ16(
          rightPoint.opacityQ16,
          rMotion.opacityFactor,
        );
        if (lw != width || lh != height) {
          final fittedL = fitProgramRgbaIntoOutput(
            sourceWidth: lw,
            sourceHeight: lh,
            sourceRgba: lRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          lw = fittedL.width;
          lh = fittedL.height;
          lRgba = fittedL.rgba;
          final fittedR = fitProgramRgbaIntoOutput(
            sourceWidth: rw,
            sourceHeight: rh,
            sourceRgba: rRgba,
            outputWidth: width,
            outputHeight: height,
            padAlpha: 0,
          );
          rw = fittedR.width;
          rh = fittedR.height;
          rRgba = fittedR.rgba;
        }
        if (lw != width ||
            lh != height ||
            rw != width ||
            rh != height ||
            lRgba.length != expectedBytes ||
            rRgba.length != expectedBytes) {
          throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
        }
        final zoomed = composeZoomCoverageLayer(
          width: width,
          height: height,
          left: lRgba,
          right: rRgba,
          progress: zoomSampleProgressAsDouble(zoom),
          mode: zoom.mode,
          rightOpacityQ16: effectiveRightOpacityQ16,
        );
        layers.add((rgba: zoomed, opacityQ16: point.opacityQ16));
        continue;
      }
      if (point.secondary != null) {
        _refuseNativeTransitionIfGraded(point, input.snapshot);
        _refuseNativeTransitionIfMotionMasked(point, input.snapshot);
        _refuseNativeTransitionIfAdjustmentLayer(point, input.snapshot);
        _refuseNativeTransitionIfRetimed(point, input.snapshot);
      }
      final multiRetimeOverrides =
          (!point.isNestedResolved && point.secondary == null)
          ? _computeClipRetimeSourceOverride(
              docJson: singleJson,
              clipId: point.clipId,
              fps: fps,
              time: time,
              snapshot: input.snapshot,
            )
          : const <String, Q>{};
      if (trackIndex > 0 &&
          point.secondary == null &&
          !point.isNestedResolved) {
        final adjSpec = _clipAdjustmentLayerSpec(point.clipId, input.snapshot);
        if (adjSpec != null && adjSpec.enabled) {
          final belowRgba = layers.isEmpty
              ? opaqueProgramBackgroundRgba(width, height, stackBackground)
              : await composeCurrentStack(layers);
          final adjustedRgba = applyClipAdjustmentLayerToRgba8(
            rgba: belowRgba,
            width: width,
            height: height,
            spec: adjSpec,
            localTimeSec: _clipLocalTimeSec(docJson, point.clipId, time),
            layerOpacity: point.opacityQ16 / 65536.0,
          );
          layers
            ..clear()
            ..add((rgba: adjustedRgba, opacityQ16: 65536));
          continue;
        }
      }
      // Sample layer at full opacity; apply point.opacityQ16 once in linear-light
      // source-over. Otherwise opacity is applied onto black and doubled.
      final ProjectDocument previewDoc;
      if (point.isNestedResolved || point.opacityQ16 == 65536) {
        previewDoc = singleDoc;
      } else {
        previewDoc = ProjectDocument.fromJson(
          projectJsonWithFullOpacityForTrackStack(
            singleJson,
            clipId: point.clipId,
          ),
        );
      }
      final preview = await runWithClipRetimeSourceOverride(
        multiRetimeOverrides,
        () => sampleLayer(previewDoc, time),
      );
      var tw = preview.width;
      var th = preview.height;
      var rgba = Uint8List.fromList(preview.rgba);
      var effectiveOpacityQ16 =
          point.isNestedResolved ? 65536 : point.opacityQ16;
      if (point.secondary == null && !point.isNestedResolved) {
        rgba = _gradeClipRgba(rgba, point.clipId, input.snapshot);
        final motionResult = _applyClipMotionMaskRgba(
          rgba: rgba,
          width: tw,
          height: th,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
        );
        rgba = motionResult.rgba;
        effectiveOpacityQ16 = _effectiveOpacityQ16(
          point.opacityQ16,
          motionResult.opacityFactor,
        );
      }
      if (point.assetId != null) {
        final assets = singleDoc.toJson()['assets'] as List;
        final asset =
            assets.cast<Map>().where((a) => a['id'] == point.assetId);
        if (asset.isNotEmpty &&
            (asset.first['kind'] == 'image' ||
                asset.first['kind'] == 'video')) {
          if (tw != width || th != height) {
            // Multi-track stack only: transparent letterbox so pads do not
            // cover lower tracks (design §4.7). Content pixels retain their
            // own geometric coverage alpha C.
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
      if (tw != width || th != height || rgba.length != expectedBytes) {
        throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
      }
      if (trackIndex == 0 &&
          point.secondary == null &&
          !point.isNestedResolved) {
        rgba = _applyClipAdjustmentLayerRgba(
          rgba: rgba,
          width: tw,
          height: th,
          clipId: point.clipId,
          docJson: docJson,
          time: time,
          snapshot: input.snapshot,
          layerOpacity: point.opacityQ16 / 65536.0,
        );
      }
      layers.add((rgba: rgba, opacityQ16: effectiveOpacityQ16));
    }

    final acc = await composeCurrentStack(layers);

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
