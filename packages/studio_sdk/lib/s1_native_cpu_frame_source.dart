import 'dart:convert';
import 'dart:math' as math;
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
        KeyframeEvaluator,
        KeyframeTrack,
        ShapeMask,
        clipMotionVisualPropertyDefaults,
        applyClipAdjustmentLayerToRgba8,
        applyClipMotionMaskToRgba8,
        blendClipAdjustmentLayerRgba8;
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
/// Deduplicated coverage inputs for one inner or root adjustment (PEC 2-c3-b2).
final class _AdjustmentCoverageInputs {
  const _AdjustmentCoverageInputs({
    required this.spec,
    required this.localTimeSec,
    required this.transform2d,
    required this.motion,
    required this.extraMask,
    required this.extraOpacityTrack,
    required this.needsOverride,
  });
  final ClipAdjustmentLayerSpec spec;
  final double localTimeSec;
  final Map<String, double>? transform2d;
  final ClipMotionMaskSpec? motion;
  final ShapeMask? extraMask;
  final KeyframeTrack? extraOpacityTrack;
  final bool needsOverride;
}

/// Ordered inner step for the offscreen compound compositor (PEC 2-b).
/// Future PEC 2-c extends this sealed hierarchy with a recursive nested step.
typedef _CompoundMask = ({ClipMotionMaskSpec spec, Q localTime});

sealed class _CompoundInnerStep {
  const _CompoundInnerStep();
}

final class _CompoundInnerLeafStep extends _CompoundInnerStep {
  const _CompoundInnerLeafStep({
    required this.leafId,
    required this.trackId,
    required this.opacityQ16,
    this.mask,
  });

  final String leafId;
  final String trackId;
  final int opacityQ16;
  final _CompoundMask? mask;
}

final class _CompoundInnerAdjustmentStep extends _CompoundInnerStep {
  const _CompoundInnerAdjustmentStep({
    required this.clipId,
    required this.trackId,
    required this.opacityQ16,
    required this.localTime,
    required this.spec,
    this.coverage,
  });

  final String clipId;
  final String trackId;
  final int opacityQ16;
  final Q localTime;
  final ClipAdjustmentLayerSpec spec;
  final _AdjustmentCoverageInputs? coverage;
}

/// One container hop along a recursive compound path for single-leaf isolation.
typedef _CompoundContainerHop = ({
  String seqId,
  String trackId,
  String clipId,
});

final class _CompoundInnerNestedStep extends _CompoundInnerStep {
  const _CompoundInnerNestedStep({
    required this.clipId,
    required this.trackId,
    required this.childSeqId,
    required this.opacityQ16,
    required this.innerBackgroundRgba8,
    required this.innerSteps,
    this.transform2d,
    this.mask,
  });

  final String clipId;
  final String trackId;
  final String childSeqId;
  final int opacityQ16;
  final List<int> innerBackgroundRgba8;
  final List<_CompoundInnerStep> innerSteps;
  final Map<String, double>? transform2d;
  final _CompoundMask? mask;
}

/// Compound-clip path-grade plan. [innerBackgroundRgba8] is non-null when the
/// offscreen inner compositor is used (multi-leaf, inner adjustment layer, or
/// non-transparent inner bg).
typedef _CompoundGradePlan = ({
  String compoundId,
  String? leafId,
  List<_CompoundInnerStep> innerSteps,
  List<int>? innerBackgroundRgba8,
  int outerOpacityQ16,
  String? childSeqId,
  Map<String, double>? rootTransform2d,
  bool offscreenContainerTransforms,
  _CompoundMask? rootMask,
});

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

enum _IsolatedTransitionMode {
  upperCoverage,
  singleBlack,
  baseOpaqueBlackEdges,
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
    _refuseRootNestedSequenceClipIfRetimed(docJson, fps, time, input.snapshot);
    final point = graph.sampleFrame(time);
    final singleCompoundPlan = _admitCompoundGradeTrack(
      layers: pointLayers,
      point: point,
      docJson: docJson,
      fps: fps,
      time: time,
      snapshot: input.snapshot,
      rootAdjustmentAbove: false,
      rootAdjustmentTransitionAbove: false,
    );
    _refuseNestedSnapshotEffects(
      pointLayers,
      input.snapshot,
      allowedInnerAdjustmentIds: _admittedInnerAdjustmentIds(
        singleCompoundPlan,
      ),
      allowedMotionMaskIds: _admittedCompoundMotionMaskIds(
        singleCompoundPlan,
      ),
      allowedAdjustmentCoverageIds: _admittedAdjustmentCoverageIds(singleCompoundPlan),
    );
    if (singleCompoundPlan != null && previewLayerDocumentAt == null) {
      throw const StudioException('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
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
    if (singleBackground == null) {
      throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
    }
    final singleTransitionActive =
        !point.isGap &&
        point.secondary != null &&
        !point.isNestedResolved &&
        !point.secondary!.isNestedResolved;
    final singleHasColorGrade =
        singleTransitionActive &&
        _transitionHasNonIdentityColorGrade(point, input.snapshot);
    final singleHasMotionMask =
        singleTransitionActive &&
        _transitionHasNonIdentityMotionMask(point, input.snapshot);
    final singleHasAdjustmentLayer =
        singleTransitionActive &&
        _transitionHasNonIdentityAdjustmentLayer(point, input.snapshot);
    final singleHasRetime =
        singleTransitionActive &&
        _transitionHasNonIdentityRetime(point, input.snapshot);
    final singleTransitionGradedOrMasked =
        singleHasColorGrade ||
        singleHasMotionMask ||
        singleHasAdjustmentLayer ||
        singleHasRetime;
    final singleMotionNonIdentity =
        !point.isGap &&
        !point.isNestedResolved &&
        point.secondary == null &&
        _isOpaqueBlack(singleBackground) &&
        _hasNonIdentityClipMotionMask(point.clipId, input.snapshot);

    late int width;
    late int height;
    late Uint8List rgba;

    if (singleCompoundPlan != null &&
        singleCompoundPlan.innerBackgroundRgba8 != null) {
      final cw = graph.previewWidth;
      final ch = graph.previewHeight;
      rgba = await _renderInnerCompositedCompound(
        plan: singleCompoundPlan,
        sampleDoc: doc,
        time: time,
        outputWidth: cw,
        outputHeight: ch,
        snapshot: input.snapshot,
      );
      rgba = await _stackOverBackground(
        width: cw,
        height: ch,
        backgroundRgba8: singleBackground,
        layers: [
          (rgba: rgba, opacityQ16: singleCompoundPlan.outerOpacityQ16),
        ],
      );
      width = cw;
      height = ch;
    } else if (singleCompoundPlan != null) {
      final layer = await previewLayerDocumentAt!(doc, time);
      var lw = layer.width;
      var lh = layer.height;
      var lrgba = Uint8List.fromList(layer.rgba);
      lrgba = _gradeCompoundPathRgba(lrgba, singleCompoundPlan, input.snapshot);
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
      final contentLayers = pointLayers
          .where((l) => l.isNestedResolved && !l.isBackground)
          .toList();
      final nestedOpacityQ16 = contentLayers.isNotEmpty
          ? contentLayers.single.opacityQ16
          : point.opacityQ16;
      rgba = await _stackOverBackground(
        width: cw,
        height: ch,
        backgroundRgba8: singleBackground,
        layers: [(rgba: lrgba, opacityQ16: nestedOpacityQ16)],
      );
      width = cw;
      height = ch;
    } else if (singleTransitionGradedOrMasked) {
      final cw = graph.previewWidth;
      final ch = graph.previewHeight;
      final black = _isOpaqueBlack(singleBackground);
      final composed = await _composeIsolatedTransitionCoverageLayer(
        singleTrackJson: docJson,
        outerDocJson: docJson,
        point: point,
        fps: fps,
        time: time,
        width: cw,
        height: ch,
        snapshot: input.snapshot,
        mode: black
            ? _IsolatedTransitionMode.singleBlack
            : _IsolatedTransitionMode.baseOpaqueBlackEdges,
      );
      rgba = await _stackOverBackground(
        width: cw,
        height: ch,
        backgroundRgba8: singleBackground,
        layers: [
          (rgba: composed, opacityQ16: black ? 65536 : point.opacityQ16),
        ],
      );
      width = cw;
      height = ch;
    } else if (singleMotionNonIdentity) {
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

  static ClipColorGradeSpec? _effectiveClipColorGradeSpec(
    String clipId,
    NormalizedTimelineSnapshot snapshot, {
    ClipAdjustmentLayerSpec? adjustmentSpec,
  }) {
    final grades = snapshot.clipColorGradesByClipId;
    if (grades == null || grades.isEmpty) return null;
    final raw = grades[clipId];
    if (raw == null || raw.isEmpty) return null;
    final adj = adjustmentSpec ?? _clipAdjustmentLayerSpec(clipId, snapshot);
    if (adj != null &&
        adj.enabled &&
        adj.exposureStops.abs() > 1e-9 &&
        raw.containsKey('lift')) {
      final filtered = Map<String, dynamic>.from(raw)..remove('lift');
      return ClipColorGradeSpec.fromProfessionalClipConfig(filtered);
    }
    return ClipColorGradeSpec.fromProfessionalClipConfig(raw);
  }

  static Uint8List _gradeClipRgba(
    Uint8List rgba,
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _effectiveClipColorGradeSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) return rgba;
    return applyClipColorGradeToRgba8(rgba, spec);
  }

  static bool _transitionHasNonIdentityColorGrade(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return false;
    final left = _hasNonIdentityClipColorGrade(point.clipId, snapshot);
    final right = _hasNonIdentityClipColorGrade(secondary.clipId, snapshot);
    return left || right;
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

  /// PEC 2-c3-b3: true when any clip on the nested path (root compound,
  /// intermediate containers, leaves) carries a non-identity motion mask.
  static bool _compoundPathHasNonIdentityMotionMask(
    List<TimelineVideoPoint> nested,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final ids = <String>{};
    for (final layer in nested) {
      if (layer.pathClipIds.isNotEmpty) {
        ids.addAll(layer.pathClipIds);
      } else {
        ids.add(layer.clipId);
      }
    }
    for (final id in ids) {
      if (_hasNonIdentityClipMotionMask(id, snapshot)) return true;
    }
    return false;
  }

  static bool _transitionHasNonIdentityMotionMask(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return false;
    final left = _hasNonIdentityClipMotionMask(point.clipId, snapshot);
    final right = _hasNonIdentityClipMotionMask(secondary.clipId, snapshot);
    return left || right;
  }

  static bool _isolatedLegHasActiveDocMask(
    Map<String, dynamic> isolatedDocJson,
    String clipId,
  ) {
    final sequences = isolatedDocJson['sequences'];
    if (sequences is! List || sequences.isEmpty) return false;
    final seq = sequences.first;
    if (seq is! Map) return false;
    final tracks = seq['tracks'];
    if (tracks is! List) return false;
    Set<String>? clipEffectIds;
    for (final rawTrack in tracks) {
      if (rawTrack is! Map || rawTrack['kind'] != 'video') continue;
      final items = rawTrack['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is Map && item['id'] == clipId) {
          final rawIds = item['effectIds'];
          clipEffectIds = rawIds is List
              ? rawIds.whereType<String>().toSet()
              : const <String>{};
          break;
        }
      }
      if (clipEffectIds != null) break;
    }
    if (clipEffectIds == null || clipEffectIds.isEmpty) return false;
    final effects = isolatedDocJson['effects'];
    if (effects is! List) return false;
    for (final e in effects) {
      if (e is! Map) continue;
      if (!clipEffectIds.contains(e['id'])) continue;
      if (e['type'] != 'mask') continue;
      if (e['enabled'] == false) continue;
      final owner = e['owner'];
      if (owner is Map && owner['kind'] == 'clip' && owner['id'] == clipId) {
        return true;
      }
    }
    return false;
  }

  Future<Uint8List> _composeIsolatedTransitionCoverageLayer({
    required Map<String, dynamic> singleTrackJson,
    required Map<String, dynamic> outerDocJson,
    required TimelineVideoPoint point,
    required FrameRate fps,
    required Q time,
    required int width,
    required int height,
    required NormalizedTimelineSnapshot snapshot,
    required _IsolatedTransitionMode mode,
  }) async {
    final coverageSampler =
        previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
    if (coverageSampler == null) {
      throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
    }
    final rightPoint = point.secondary!;
    final leftDocJson = projectJsonWithIsolatedTransitionLeg(
      singleTrackJson,
      leg: point,
      time: time,
    );
    final rightDocJson = projectJsonWithIsolatedTransitionLeg(
      singleTrackJson,
      leg: rightPoint,
      time: time,
    );
    final leftDoc = ProjectDocument.fromJson(leftDocJson);
    final rightDoc = ProjectDocument.fromJson(rightDocJson);
    final leftRetimeOverrides = _computeClipRetimeSourceOverride(
      docJson: singleTrackJson,
      clipId: point.clipId,
      fps: fps,
      time: time,
      snapshot: snapshot,
    );
    final rightRetimeOverrides = _computeClipRetimeSourceOverride(
      docJson: singleTrackJson,
      clipId: rightPoint.clipId,
      fps: fps,
      time: time,
      snapshot: snapshot,
    );
    final leftPreview = await runWithClipRetimeSourceOverride(
      leftRetimeOverrides,
      () => coverageSampler(leftDoc, time),
    );
    final rightPreview = await runWithClipRetimeSourceOverride(
      rightRetimeOverrides,
      () => coverageSampler(rightDoc, time),
    );
    if (leftPreview.width != rightPreview.width ||
        leftPreview.height != rightPreview.height) {
      throw const StudioException('DISSOLVE_SOURCE_MISMATCH');
    }
    final baseEdges = mode != _IsolatedTransitionMode.upperCoverage;
    final leftHasDocMask =
        baseEdges && _isolatedLegHasActiveDocMask(leftDocJson, point.clipId);
    final rightHasDocMask =
        baseEdges &&
        _isolatedLegHasActiveDocMask(rightDocJson, rightPoint.clipId);

    var lw = leftPreview.width;
    var lh = leftPreview.height;
    var lRgba = _gradeClipRgba(
      Uint8List.fromList(leftPreview.rgba),
      point.clipId,
      snapshot,
    );
    if (baseEdges && !leftHasDocMask) {
      lRgba = composeCoverageLayerOverBlack(
        rgba: lRgba,
        width: lw,
        height: lh,
      );
    }
    final lMotion = _applyClipMotionMaskRgba(
      rgba: lRgba,
      width: lw,
      height: lh,
      clipId: point.clipId,
      docJson: outerDocJson,
      time: time,
      snapshot: snapshot,
    );
    lRgba = _attenuateStraightRgbaAlpha(lMotion.rgba, lMotion.opacityFactor);

    var rw = rightPreview.width;
    var rh = rightPreview.height;
    var rRgba = _gradeClipRgba(
      Uint8List.fromList(rightPreview.rgba),
      rightPoint.clipId,
      snapshot,
    );
    if (baseEdges && !rightHasDocMask) {
      rRgba = composeCoverageLayerOverBlack(
        rgba: rRgba,
        width: rw,
        height: rh,
      );
    }
    final rMotion = _applyClipMotionMaskRgba(
      rgba: rRgba,
      width: rw,
      height: rh,
      clipId: rightPoint.clipId,
      docJson: outerDocJson,
      time: time,
      snapshot: snapshot,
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
        padAlpha: (baseEdges && !leftHasDocMask) ? 255 : 0,
      );
      lw = fittedL.width;
      lh = fittedL.height;
      lRgba = fittedL.rgba;
    }
    if (rw != width || rh != height) {
      final fittedR = fitProgramRgbaIntoOutput(
        sourceWidth: rw,
        sourceHeight: rh,
        sourceRgba: rRgba,
        outputWidth: width,
        outputHeight: height,
        padAlpha: (baseEdges && !rightHasDocMask) ? 255 : 0,
      );
      rw = fittedR.width;
      rh = fittedR.height;
      rRgba = fittedR.rgba;
    }
    final expectedBytes = width * height * 4;
    if (lw != width ||
        lh != height ||
        rw != width ||
        rh != height ||
        lRgba.length != expectedBytes ||
        rRgba.length != expectedBytes) {
      throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
    }

    if (baseEdges) {
      lRgba = _applyClipAdjustmentLayerRgba(
        rgba: lRgba,
        width: width,
        height: height,
        clipId: point.clipId,
        docJson: outerDocJson,
        time: time,
        snapshot: snapshot,
        layerOpacity: point.opacityQ16 / 65536.0,
      );
      rRgba = _applyClipAdjustmentLayerRgba(
        rgba: rRgba,
        width: width,
        height: height,
        clipId: rightPoint.clipId,
        docJson: outerDocJson,
        time: time,
        snapshot: snapshot,
        layerOpacity: rightPoint.opacityQ16 / 65536.0,
      );
    }

    if (mode == _IsolatedTransitionMode.singleBlack &&
        point.opacityQ16 != 65536) {
      lRgba = _attenuateStraightRgbaAlpha(
        lRgba,
        point.opacityQ16.clamp(0, 65536) / 65536.0,
      );
    }

    return _dispatchNativeTransitionCoverageLayer(
      point: point,
      width: width,
      height: height,
      left: lRgba,
      right: rRgba,
      rightOpacityQ16: effectiveRightOpacityQ16,
      snapshot: snapshot,
    );
  }

  static Uint8List _dispatchNativeTransitionCoverageLayer({
    required TimelineVideoPoint point,
    required int width,
    required int height,
    required Uint8List left,
    required Uint8List right,
    required int rightOpacityQ16,
    required NormalizedTimelineSnapshot snapshot,
  }) {
    if (isCrossDissolvePoint(point)) {
      return composeDissolveCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        mixQ16: point.mixQ16,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (isWipeTransitionPoint(point)) {
      final wipe = point.wipe!;
      return composeWipeCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        progress: wipeSampleProgressAsDouble(wipe),
        direction: wipe.direction,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (isPushTransitionPoint(point)) {
      final push = point.push!;
      return composePushCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        progress: pushSampleProgressAsDouble(push),
        direction: push.direction,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (isSlideTransitionPoint(point)) {
      final slide = point.slide!;
      return composeSlideCoverageLayer(
        width: width,
        height: height,
        outgoing: left,
        incoming: right,
        progress: slideSampleProgressAsDouble(slide),
        direction: slide.direction,
        incomingOpacityQ16: rightOpacityQ16,
      );
    }
    if (isDipToColorTransitionPoint(point)) {
      final dip = point.dipToColor!;
      return composeDipToColorCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        progress: dipToColorSampleProgressAsDouble(dip),
        colorRgb: dip.colorRgb,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (isIrisWipeTransitionPoint(point)) {
      final iris = point.irisWipe!;
      return composeIrisWipeCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        progress: irisWipeSampleProgressAsDouble(iris),
        mode: iris.mode,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (isClockWipeTransitionPoint(point)) {
      final clock = point.clockWipe!;
      return composeClockWipeCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        progress: clockWipeSampleProgressAsDouble(clock),
        direction: clock.direction,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (isLumaWipeTransitionPoint(point)) {
      final luma = point.lumaWipe!;
      return composeLumaWipeCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        progress: lumaWipeSampleProgressAsDouble(luma),
        softness: luma.softness,
        invert: luma.invert,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (isZoomTransitionPoint(point)) {
      final zoom = point.zoom!;
      return composeZoomCoverageLayer(
        width: width,
        height: height,
        left: left,
        right: right,
        progress: zoomSampleProgressAsDouble(zoom),
        mode: zoom.mode,
        rightOpacityQ16: rightOpacityQ16,
      );
    }
    if (_transitionHasNonIdentityColorGrade(point, snapshot)) {
      throw const StudioException('CLIP_COLOR_GRADE_TRANSITION_UNSUPPORTED');
    }
    if (_transitionHasNonIdentityAdjustmentLayer(point, snapshot)) {
      throw const StudioException(
        'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
      );
    }
    if (_transitionHasNonIdentityRetime(point, snapshot)) {
      throw const StudioException('CLIP_RETIME_TRANSITION_UNSUPPORTED');
    }
    throw const StudioException('CLIP_MOTION_MASK_TRANSITION_UNSUPPORTED');
  }

  Future<Uint8List> _composeUpperAdjustmentTransitionLayer({
    required Map<String, dynamic> singleTrackJson,
    required Map<String, dynamic> outerDocJson,
    required TimelineVideoPoint point,
    required ClipAdjustmentLayerSpec? leftAdj,
    required ClipAdjustmentLayerSpec? rightAdj,
    required Uint8List belowRgba,
    required Future<Uint8List> Function(
      List<({Uint8List rgba, int opacityQ16})> currentLayers,
    )
    composeCurrentStack,
    required FrameRate fps,
    required Q time,
    required int width,
    required int height,
    required NormalizedTimelineSnapshot snapshot,
  }) async {
    final expectedBytes = width * height * 4;
    Future<Uint8List> evalUpperLeg(
      TimelineVideoPoint leg,
      ClipAdjustmentLayerSpec? legAdj,
    ) async {
      if (legAdj != null && legAdj.enabled) {
        return _applyUpperAdjustmentLayerStackRgba(
          belowRgba: belowRgba,
          width: width,
          height: height,
          clipId: leg.clipId,
          docJson: outerDocJson,
          time: time,
          snapshot: snapshot,
          adjSpec: legAdj,
          layerOpacity: leg.opacityQ16 / 65536.0,
        );
      }
      final coverageSampler =
          previewIsolatedTransitionLegAt ?? previewLayerDocumentAt;
      if (coverageSampler == null) {
        throw const StudioException('S5_TRACK_STACK_ADAPTER_UNAVAILABLE');
      }
      final legDocJson = projectJsonWithIsolatedTransitionLeg(
        singleTrackJson,
        leg: leg,
        time: time,
      );
      final legDoc = ProjectDocument.fromJson(legDocJson);
      final legRetimeOverrides = _computeClipRetimeSourceOverride(
        docJson: singleTrackJson,
        clipId: leg.clipId,
        fps: fps,
        time: time,
        snapshot: snapshot,
      );
      final legPreview = await runWithClipRetimeSourceOverride(
        legRetimeOverrides,
        () => coverageSampler(legDoc, time),
      );
      var rw = legPreview.width;
      var rh = legPreview.height;
      var regRgba = _gradeClipRgba(
        Uint8List.fromList(legPreview.rgba),
        leg.clipId,
        snapshot,
      );
      final motion = _applyClipMotionMaskRgba(
        rgba: regRgba,
        width: rw,
        height: rh,
        clipId: leg.clipId,
        docJson: outerDocJson,
        time: time,
        snapshot: snapshot,
      );
      regRgba = motion.rgba;
      if (rw != width || rh != height) {
        final fitted = fitProgramRgbaIntoOutput(
          sourceWidth: rw,
          sourceHeight: rh,
          sourceRgba: regRgba,
          outputWidth: width,
          outputHeight: height,
          padAlpha: 0,
        );
        rw = fitted.width;
        rh = fitted.height;
        regRgba = fitted.rgba;
      }
      if (rw != width || rh != height || regRgba.length != expectedBytes) {
        throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
      }
      final effectiveLegOpacityQ16 = _effectiveOpacityQ16(
        leg.opacityQ16,
        motion.opacityFactor,
      );
      return composeCurrentStack([
        (rgba: belowRgba, opacityQ16: 65536),
        (rgba: regRgba, opacityQ16: effectiveLegOpacityQ16),
      ]);
    }

    final lRgba = await evalUpperLeg(point, leftAdj);
    final rRgba = await evalUpperLeg(point.secondary!, rightAdj);
    return _dispatchNativeTransitionCoverageLayer(
      point: point,
      width: width,
      height: height,
      left: lRgba,
      right: rRgba,
      rightOpacityQ16: 65536,
      snapshot: snapshot,
    );
  }

  static const _upperAdjustmentGeoUnsupported = StudioException(
    'CLIP_ADJUSTMENT_LAYER_TRANSITION_UNSUPPORTED',
    'upper-track adjustment layer does not support Push/Slide/Zoom geometric transitions',
  );

  static double _srgbByteToLinear(int byte) {
    final s = byte / 255.0;
    return s <= 0.04045
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  static int _linearToSrgbByte(double linear) {
    if (linear <= 0.0) return 0;
    if (linear >= 1.0) return 255;
    final s = linear <= 0.0031308
        ? linear * 12.92
        : 1.055 * math.pow(linear, 1.0 / 2.4).toDouble() - 0.055;
    return (s * 255.0).round().clamp(0, 255);
  }

  static void _refuseUpperAdjustmentGeometricTransform2d(
    Map<String, dynamic> docJson,
    String clipId,
    Q time,
  ) {
    final clip = _findClipById(docJson, clipId);
    if (clip == null) return;
    var localTime = time;
    final range = clip['timelineRange'];
    if (range is Map && range['start'] is Map) {
      final clipStart = Q.fromJson(
        Map<String, dynamic>.from(range['start'] as Map),
      );
      localTime = time - clipStart;
      if (localTime < Q.of(0)) localTime = Q.of(0);
    }
    for (final e in admittedClipEffects(docJson, clip)) {
      if (e['type'] != 'transform2d' || e['enabled'] == false) continue;
      final keyframes = e['keyframes'];
      if (keyframes is List && keyframes.isNotEmpty) {
        throw _upperAdjustmentGeoUnsupported;
      }
    }
    if (clipTransform2d(docJson, clip, localTime) != null) {
      throw _upperAdjustmentGeoUnsupported;
    }
  }

  /// Pre-validates upper-track Push / Slide / Zoom adjustment-layer transitions
  /// across all non-bottom visible video tracks BEFORE any track or off-track
  /// preview sampling occurs so Fail-Closed refusals guarantee zero sampling.
  static void _precheckUpperAdjustmentGeometricTransitions({
    required Map<String, dynamic> docJson,
    required List<Map<String, dynamic>> videoTracks,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
    required Map<String, List<int>>? snapshotBytes,
  }) {
    if (videoTracks.length < 2) return;
    for (var trackIndex = 1; trackIndex < videoTracks.length; trackIndex++) {
      final track = videoTracks[trackIndex];
      final trackId = track['id'] as String;
      final singleJson = projectJsonWithSingleVideoTrack(
        projectJson: docJson,
        videoTrack: track,
      );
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
      final point = graph.sampleFrame(time);
      if (point.isGap || point.secondary == null) continue;
      final upperGeoAdmitted =
          upperTrackPushAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isPushTransition: isPushTransitionPoint(point),
          ) ||
          upperTrackSlideAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isSlideTransition: isSlideTransitionPoint(point),
          ) ||
          upperTrackZoomAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isZoomTransition: isZoomTransitionPoint(point),
          );
      if (!upperGeoAdmitted) continue;
      if (point.isNestedResolved || point.secondary!.isNestedResolved) continue;
      _transitionHasNonIdentityRetime(point, snapshot);
      final leftAdj = _clipAdjustmentLayerSpec(point.clipId, snapshot);
      final rightAdj = _clipAdjustmentLayerSpec(
        point.secondary!.clipId,
        snapshot,
      );
      final leftEnabled = leftAdj != null && leftAdj.enabled;
      final rightEnabled = rightAdj != null && rightAdj.enabled;
      if (!leftEnabled && !rightEnabled) continue;
      if (!(leftEnabled && rightEnabled)) {
        throw _upperAdjustmentGeoUnsupported;
      }
      _refuseUpperAdjustmentGeometricTransform2d(docJson, point.clipId, time);
      _refuseUpperAdjustmentGeometricTransform2d(
        docJson,
        point.secondary!.clipId,
        time,
      );
    }
  }

  static ({int r, int g, int b}) _evalAdjustmentLegPixelWithWeight({
    required Uint8List belowRgba,
    required Uint8List? gradedRgba,
    required ClipAdjustmentLayerSpec spec,
    required int off,
    required double weight,
  }) {
    var r = belowRgba[off];
    var g = belowRgba[off + 1];
    var b = belowRgba[off + 2];
    final w = weight.clamp(0.0, 1.0);
    if (w <= 1e-9) {
      return (r: r, g: g, b: b);
    }
    if (gradedRgba != null) {
      if (w >= 1.0 - 1e-9) {
        r = gradedRgba[off];
        g = gradedRgba[off + 1];
        b = gradedRgba[off + 2];
      } else {
        final inv = 1.0 - w;
        r = (r * inv + gradedRgba[off] * w).round().clamp(0, 255);
        g = (g * inv + gradedRgba[off + 1] * w).round().clamp(0, 255);
        b = (b * inv + gradedRgba[off + 2] * w).round().clamp(0, 255);
      }
    }
    final effectiveStops = spec.exposureStops * w;
    if (effectiveStops.abs() > 1e-9) {
      final gain = math.pow(2.0, effectiveStops).toDouble();
      r = _linearToSrgbByte(_srgbByteToLinear(r) * gain);
      g = _linearToSrgbByte(_srgbByteToLinear(g) * gain);
      b = _linearToSrgbByte(_srgbByteToLinear(b) * gain);
    }
    return (r: r, g: g, b: b);
  }

  /// Composes an upper-track Push / Slide / Zoom geometric transition between
  /// two enabled adjustment layers. Moves/scales only the effect coverage
  /// region (and any spatial mask); [belowRgba] pixels stay stationary.
  static Uint8List _composeUpperAdjustmentGeometricTransitionLayer({
    required Map<String, dynamic> outerDocJson,
    required TimelineVideoPoint point,
    required ClipAdjustmentLayerSpec leftAdj,
    required ClipAdjustmentLayerSpec rightAdj,
    required Uint8List belowRgba,
    required Q time,
    required int width,
    required int height,
    required NormalizedTimelineSnapshot snapshot,
  }) {
    if (width < 1 || height < 1) {
      throw const StudioException('FRAME_SIZE_LIMIT');
    }
    final expectedBytes = width * height * 4;
    if (belowRgba.length != expectedBytes) {
      throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
    }
    final leftClipId = point.clipId;
    final rightClipId = point.secondary!.clipId;
    final leftOpacity = point.opacityQ16.clamp(0, 65536) / 65536.0;
    final rightOpacity =
        point.secondary!.opacityQ16.clamp(0, 65536) / 65536.0;

    // Evaluate both legs up front so Stage A LUT validation remains fail-closed
    // even at zero opacity / zero intensity / endpoint progress.
    final ea = _applyUpperAdjustmentLayerStackRgba(
      belowRgba: belowRgba,
      width: width,
      height: height,
      clipId: leftClipId,
      docJson: outerDocJson,
      time: time,
      snapshot: snapshot,
      adjSpec: leftAdj,
      layerOpacity: leftOpacity,
    );
    final eb = _applyUpperAdjustmentLayerStackRgba(
      belowRgba: belowRgba,
      width: width,
      height: height,
      clipId: rightClipId,
      docJson: outerDocJson,
      time: time,
      snapshot: snapshot,
      adjSpec: rightAdj,
      layerOpacity: rightOpacity,
    );

    final leftLocalSec = _clipLocalTimeSec(outerDocJson, leftClipId, time);
    final rightLocalSec = _clipLocalTimeSec(outerDocJson, rightClipId, time);
    final leftEvalTime =
        leftLocalSec.isFinite && leftLocalSec > 0.0 ? leftLocalSec : 0.0;
    final rightEvalTime =
        rightLocalSec.isFinite && rightLocalSec > 0.0 ? rightLocalSec : 0.0;
    final leftBaseWeight =
        (leftAdj.evaluateIntensity(leftLocalSec).clamp(0.0, 1.0) * leftOpacity)
            .clamp(0.0, 1.0);
    final rightBaseWeight =
        (rightAdj.evaluateIntensity(rightLocalSec).clamp(0.0, 1.0) *
                rightOpacity)
            .clamp(0.0, 1.0);

    Uint8List? leftGraded;
    Uint8List? rightGraded;
    if (leftAdj.masks != null) {
      final leftGradeSpec = _effectiveClipColorGradeSpec(
        leftClipId,
        snapshot,
        adjustmentSpec: leftAdj,
      );
      if (leftGradeSpec != null && !leftGradeSpec.isIdentity) {
        leftGraded = applyClipColorGradeToRgba8(belowRgba, leftGradeSpec);
      }
    }
    if (rightAdj.masks != null) {
      final rightGradeSpec = _effectiveClipColorGradeSpec(
        rightClipId,
        snapshot,
        adjustmentSpec: rightAdj,
      );
      if (rightGradeSpec != null && !rightGradeSpec.isIdentity) {
        rightGraded = applyClipColorGradeToRgba8(belowRgba, rightGradeSpec);
      }
    }

    if (isPushTransitionPoint(point)) {
      final push = point.push!;
      final progress = pushSampleProgressAsDouble(push);
      final direction = push.direction;
      if (!progress.isFinite || progress < 0.0 || progress > 1.0) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (!pushTransitionDirections.contains(direction)) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      final horizontal = direction == 'left' || direction == 'right';
      final extent = horizontal ? width : height;
      var s = pushEvenDisplacement(p: progress, extent: extent);
      if (direction == 'right' || direction == 'down') s = -s;
      if (progress == 0.0) return Uint8List.fromList(ea);
      if (progress == 1.0) return Uint8List.fromList(eb);

      final out = Uint8List(expectedBytes);
      final leftMasks = leftAdj.masks;
      final rightMasks = rightAdj.masks;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final src = pushSourceForPixel(
            x: x,
            y: y,
            width: width,
            height: height,
            s: s,
            direction: direction,
          );
          if (src == null) {
            throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
          }
          final off = (y * width + x) * 4;
          if (!src.fromRight) {
            if (leftMasks == null) {
              out[off] = ea[off];
              out[off + 1] = ea[off + 1];
              out[off + 2] = ea[off + 2];
            } else {
              final cov = leftMasks
                  .coverageAt(
                    (src.sx + 0.5) / width,
                    (src.sy + 0.5) / height,
                    time: leftEvalTime,
                  )
                  .clamp(0.0, 1.0);
              final px = _evalAdjustmentLegPixelWithWeight(
                belowRgba: belowRgba,
                gradedRgba: leftGraded,
                spec: leftAdj,
                off: off,
                weight: leftBaseWeight * cov,
              );
              out[off] = px.r;
              out[off + 1] = px.g;
              out[off + 2] = px.b;
            }
          } else {
            if (rightMasks == null) {
              out[off] = eb[off];
              out[off + 1] = eb[off + 1];
              out[off + 2] = eb[off + 2];
            } else {
              final cov = rightMasks
                  .coverageAt(
                    (src.sx + 0.5) / width,
                    (src.sy + 0.5) / height,
                    time: rightEvalTime,
                  )
                  .clamp(0.0, 1.0);
              final px = _evalAdjustmentLegPixelWithWeight(
                belowRgba: belowRgba,
                gradedRgba: rightGraded,
                spec: rightAdj,
                off: off,
                weight: rightBaseWeight * cov,
              );
              out[off] = px.r;
              out[off + 1] = px.g;
              out[off + 2] = px.b;
            }
          }
          out[off + 3] = belowRgba[off + 3];
        }
      }
      return out;
    }

    if (isSlideTransitionPoint(point)) {
      final slide = point.slide!;
      final progress = slideSampleProgressAsDouble(slide);
      final direction = slide.direction;
      if (!progress.isFinite || progress < 0.0 || progress > 1.0) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      if (!slideTransitionDirections.contains(direction)) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      final horizontal = direction == 'left' || direction == 'right';
      final extent = horizontal ? width : height;
      final s = slideEvenDisplacement(p: progress, extent: extent);
      if (progress == 0.0) return Uint8List.fromList(ea);
      if (progress == 1.0) return Uint8List.fromList(eb);

      final out = Uint8List(expectedBytes);
      final rightMasks = rightAdj.masks;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final src = slideSourceForPixel(
            x: x,
            y: y,
            width: width,
            height: height,
            s: s,
            direction: direction,
          );
          final off = (y * width + x) * 4;
          if (src == null) {
            out[off] = ea[off];
            out[off + 1] = ea[off + 1];
            out[off + 2] = ea[off + 2];
          } else if (rightMasks == null) {
            out[off] = eb[off];
            out[off + 1] = eb[off + 1];
            out[off + 2] = eb[off + 2];
          } else {
            final cov = rightMasks
                .coverageAt(
                  (src.sx + 0.5) / width,
                  (src.sy + 0.5) / height,
                  time: rightEvalTime,
                )
                .clamp(0.0, 1.0);
            final px = _evalAdjustmentLegPixelWithWeight(
              belowRgba: belowRgba,
              gradedRgba: rightGraded,
              spec: rightAdj,
              off: off,
              weight: rightBaseWeight * cov,
            );
            out[off] = px.r;
            out[off + 1] = px.g;
            out[off + 2] = px.b;
          }
          out[off + 3] = belowRgba[off + 3];
        }
      }
      return out;
    }

    if (isZoomTransitionPoint(point)) {
      final zoom = point.zoom!;
      final progress = zoomSampleProgressAsDouble(zoom);
      final mode = zoom.mode;
      if (!progress.isFinite || progress < 0.0 || progress > 1.0) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE');
      }
      requireValidZoomMode(mode);
      if (progress == 0.0) return Uint8List.fromList(ea);
      if (progress == 1.0) return Uint8List.fromList(eb);

      final scales = zoomTransitionScales(progress, mode);
      final invP = 1.0 - progress;
      final out = Uint8List(expectedBytes);
      final leftMasks = leftAdj.masks;
      final rightMasks = rightAdj.masks;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final off = (y * width + x) * 4;
          final coordA = zoomTransitionSampleCoords(
            x,
            y,
            width,
            height,
            scales.scaleA,
          );
          final coordB = zoomTransitionSampleCoords(
            x,
            y,
            width,
            height,
            scales.scaleB,
          );
          final inA =
              coordA.u > -1.0 &&
              coordA.v > -1.0 &&
              coordA.u < width &&
              coordA.v < height;
          final inB =
              coordB.u > -1.0 &&
              coordB.v > -1.0 &&
              coordB.u < width &&
              coordB.v < height;
          final wA = !inA
              ? 0.0
              : leftBaseWeight *
                    (leftMasks == null
                        ? 1.0
                        : leftMasks
                              .coverageAt(
                                (coordA.u + 0.5) / width,
                                (coordA.v + 0.5) / height,
                                time: leftEvalTime,
                              )
                              .clamp(0.0, 1.0));
          final wB = !inB
              ? 0.0
              : rightBaseWeight *
                    (rightMasks == null
                        ? 1.0
                        : rightMasks
                              .coverageAt(
                                (coordB.u + 0.5) / width,
                                (coordB.v + 0.5) / height,
                                time: rightEvalTime,
                              )
                              .clamp(0.0, 1.0));
          if (wA <= 1e-9 && wB <= 1e-9) {
            out[off] = belowRgba[off];
            out[off + 1] = belowRgba[off + 1];
            out[off + 2] = belowRgba[off + 2];
            out[off + 3] = belowRgba[off + 3];
            continue;
          }
          final int rA;
          final int gA;
          final int bA;
          if (wA <= 1e-9) {
            rA = belowRgba[off];
            gA = belowRgba[off + 1];
            bA = belowRgba[off + 2];
          } else if (leftMasks == null) {
            rA = ea[off];
            gA = ea[off + 1];
            bA = ea[off + 2];
          } else {
            final pxA = _evalAdjustmentLegPixelWithWeight(
              belowRgba: belowRgba,
              gradedRgba: leftGraded,
              spec: leftAdj,
              off: off,
              weight: wA,
            );
            rA = pxA.r;
            gA = pxA.g;
            bA = pxA.b;
          }
          final int rB;
          final int gB;
          final int bB;
          if (wB <= 1e-9) {
            rB = belowRgba[off];
            gB = belowRgba[off + 1];
            bB = belowRgba[off + 2];
          } else if (rightMasks == null) {
            rB = eb[off];
            gB = eb[off + 1];
            bB = eb[off + 2];
          } else {
            final pxB = _evalAdjustmentLegPixelWithWeight(
              belowRgba: belowRgba,
              gradedRgba: rightGraded,
              spec: rightAdj,
              off: off,
              weight: wB,
            );
            rB = pxB.r;
            gB = pxB.g;
            bB = pxB.b;
          }
          out[off] = (invP * rA + progress * rB).round().clamp(0, 255);
          out[off + 1] = (invP * gA + progress * gB).round().clamp(0, 255);
          out[off + 2] = (invP * bA + progress * bB).round().clamp(0, 255);
          out[off + 3] = belowRgba[off + 3];
        }
      }
      return out;
    }

    throw _upperAdjustmentGeoUnsupported;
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
    if (spec == null || !spec.enabled) return false;
    if (!spec.isIdentity) return true;
    final gradeSpec = _effectiveClipColorGradeSpec(
      clipId,
      snapshot,
      adjustmentSpec: spec,
    );
    return gradeSpec != null && !gradeSpec.isIdentity;
  }

  static bool _transitionHasNonIdentityAdjustmentLayer(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return false;
    final left = _hasNonIdentityClipAdjustmentLayer(point.clipId, snapshot);
    final right = _hasNonIdentityClipAdjustmentLayer(
      secondary.clipId,
      snapshot,
    );
    return left || right;
  }

  static Uint8List _applyUpperAdjustmentLayerStackRgba({
    required Uint8List belowRgba,
    required int width,
    required int height,
    required String clipId,
    required Map<String, dynamic> docJson,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
    required ClipAdjustmentLayerSpec adjSpec,
    required double layerOpacity,
    Float64List? coverageOverride,
  }) {
    final localTimeSec = _clipLocalTimeSec(docJson, clipId, time);
    var currentRgba = belowRgba;
    final gradeSpec = _effectiveClipColorGradeSpec(
      clipId,
      snapshot,
      adjustmentSpec: adjSpec,
    );
    if (gradeSpec != null && !gradeSpec.isIdentity) {
      // Stage A: validate & apply full 6-stage color grade BEFORE any
      // zero-opacity / zero-intensity skip so malformed .cube LUTs remain
      // fail-closed with CLIP_COLOR_GRADE_LUT_INVALID.
      final gradedRgba = applyClipColorGradeToRgba8(belowRgba, gradeSpec);
      currentRgba = blendClipAdjustmentLayerRgba8(
        baseRgba: belowRgba,
        targetRgba: gradedRgba,
        width: width,
        height: height,
        spec: adjSpec,
        localTimeSec: localTimeSec,
        layerOpacity: layerOpacity,
        coverageOverride: coverageOverride,
      );
    }
    // Stage B: color.exposure (0-LSB identical to existing exposure-only path).
    if (adjSpec.exposureStops.abs() > 1e-9) {
      currentRgba = applyClipAdjustmentLayerToRgba8(
        rgba: currentRgba,
        width: width,
        height: height,
        spec: adjSpec,
        localTimeSec: localTimeSec,
        layerOpacity: layerOpacity,
        coverageOverride: coverageOverride,
      );
    }
    return currentRgba;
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

  static bool _transitionHasNonIdentityRetime(
    TimelineVideoPoint point,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final secondary = point.secondary;
    if (secondary == null) return false;
    final left = _hasNonIdentityClipRetime(point.clipId, snapshot);
    final right = _hasNonIdentityClipRetime(secondary.clipId, snapshot);
    return left || right;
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
  /// - Reverse: `F(tFirst + tLast - clamp(tq, tFirst, tLast))`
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
      var tqClamped = tq;
      if (tqClamped < tFirst) tqClamped = tFirst;
      if (tqClamped > tLast) tqClamped = tLast;
      targetTimelineTime = tFirst + tLast - tqClamped;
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

  static const StudioException _nestSnapshotEffectUnsupported = StudioException(
    'UNSUPPORTED_EDIT_TECHNIQUE',
    'NEST_SNAPSHOT_EFFECT_UNSUPPORTED',
  );

  static Map<String, dynamic>? _compoundRootSequence(
    Map<String, dynamic> docJson,
  ) {
    final sequences = docJson['sequences'];
    if (sequences is! List || sequences.isEmpty) return null;
    final rootSeqId = docJson['rootSequenceId'] as String?;
    for (final raw in sequences) {
      if (raw is! Map) continue;
      if (rootSeqId == null || raw['id'] == rootSeqId) {
        return Map<String, dynamic>.from(raw);
      }
    }
    final first = sequences.first;
    return first is Map ? Map<String, dynamic>.from(first) : null;
  }

  static Map<String, dynamic>? _compoundSequenceById(
    Map<String, dynamic> docJson,
    String id,
  ) {
    final sequences = docJson['sequences'];
    if (sequences is! List) return null;
    for (final raw in sequences) {
      if (raw is Map && raw['id'] == id) return Map<String, dynamic>.from(raw);
    }
    return null;
  }

  static ({String trackId, Map<String, dynamic> clip})?
  _compoundClipAndTrackInSequence(Map<String, dynamic> seq, String clipId) {
    final tracks = seq['tracks'];
    if (tracks is! List) return null;
    for (final rawTrack in tracks) {
      if (rawTrack is! Map) continue;
      final trackId = rawTrack['id'];
      if (trackId is! String) continue;
      final items = rawTrack['items'];
      if (items is! List) continue;
      for (final rawItem in items) {
        if (rawItem is Map && rawItem['id'] == clipId) {
          return (trackId: trackId, clip: Map<String, dynamic>.from(rawItem));
        }
      }
    }
    return null;
  }

  static Map<String, dynamic>? _compoundClipInSequence(
    Map<String, dynamic> seq,
    String clipId,
  ) => _compoundClipAndTrackInSequence(seq, clipId)?.clip;

  static Q _compoundRangeField(
    Map<String, dynamic> clip,
    String range,
    String field,
  ) => Q.fromJson(
    Map<String, dynamic>.from((clip[range] as Map)[field] as Map),
  );

  static List<String> _compoundLayerPath(TimelineVideoPoint layer) =>
      layer.pathClipIds.isNotEmpty
      ? layer.pathClipIds
      : <String>[layer.clipId];

  static bool _compoundPathHasColorGrade(
    List<TimelineVideoPoint> layers,
    NormalizedTimelineSnapshot snapshot,
  ) {
    for (final layer in layers) {
      if (!layer.isNestedResolved) continue;
      for (final id in _compoundLayerPath(layer)) {
        if (_hasNonIdentityClipColorGrade(id, snapshot)) return true;
      }
    }
    return false;
  }

  /// Path clips may only carry document opacity / transform2d. Any other
  /// enabled document effect, non-unit document speed, speed curve, snapshot
  /// motion/mask, retime or enabled adjustment attached to the path refuses.
  static void _refuseCompoundPathUnsupportedEffects(
    Map<String, dynamic> docJson,
    Iterable<String> pathIds,
    NormalizedTimelineSnapshot snapshot, {
    Set<String> allowedMotionMaskIds = const <String>{},
  }) {
    final ids = pathIds.toSet();
    final effects = docJson['effects'];
    if (effects is List) {
      for (final raw in effects) {
        if (raw is! Map || raw['enabled'] == false) continue;
        final owner = raw['owner'];
        if (owner is! Map || owner['kind'] != 'clip') continue;
        final id = owner['id'];
        if (id is! String || !ids.contains(id)) continue;
        final type = raw['type'];
        if (type == 'opacity' || type == 'transform2d') continue;
        throw _nestSnapshotEffectUnsupported;
      }
    }
    for (final id in ids) {
      if ((!allowedMotionMaskIds.contains(id) &&
              _hasNonIdentityClipMotionMask(id, snapshot)) ||
          _hasNonIdentityClipRetime(id, snapshot) ||
          _hasNonIdentityClipAdjustmentLayer(id, snapshot)) {
        throw _nestSnapshotEffectUnsupported;
      }
      final adj = _clipAdjustmentLayerSpec(id, snapshot);
      if (adj != null && adj.enabled) throw _nestSnapshotEffectUnsupported;
      final clip = _findClipById(docJson, id);
      if (clip == null) continue;
      final tm = clip['timeMap'];
      if (tm is Map) {
        if (tm['kind'] != 'linear') throw _nestSnapshotEffectUnsupported;
        final rate = tm['rate'];
        if (rate is Map &&
            Q.fromJson(Map<String, dynamic>.from(rate)) != Q.of(1)) {
          throw _nestSnapshotEffectUnsupported;
        }
      }
      if (speedCurveMapForClip(docJson, clip) != null) {
        throw _nestSnapshotEffectUnsupported;
      }
    }
  }

  /// Returns true when any active single-level nested content layer carries an
  /// enabled adjustment layer (malformed configs throw immediately).
  static bool _compoundHasActiveInnerAdjustment(
    List<TimelineVideoPoint> nested,
    NormalizedTimelineSnapshot snapshot,
  ) {
    for (final layer in nested) {
      if (layer.isBackground || layer.pathClipIds.length < 2) continue;
      for (var i = 1; i < layer.pathClipIds.length; i++) {
        final adj = _clipAdjustmentLayerSpec(layer.pathClipIds[i], snapshot);
        if (adj != null && adj.enabled) return true;
      }
    }
    return false;
  }

  /// Visible video track index map for [childSeq] sorted by (order, id)
  /// ascending, matching nest_render_projection.dart _visibleVideoTracksSorted.
  static Map<String, int> _visibleChildVideoTrackOrder(
    Map<String, dynamic> childSeq,
  ) {
    final tracks = childSeq['tracks'];
    if (tracks is! List) return const {};
    final visible = <({String id, int order})>[];
    for (final raw in tracks) {
      if (raw is! Map) continue;
      if (raw['kind'] != 'video' || raw['muted'] == true) continue;
      final id = raw['id'];
      final order = raw['order'];
      if (id is! String || order is! num) continue;
      visible.add((id: id, order: order.toInt()));
    }
    visible.sort((a, b) {
      final c = a.order.compareTo(b.order);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return <String, int>{
      for (var i = 0; i < visible.length; i++) visible[i].id: i,
    };
  }

  static _AdjustmentCoverageInputs _adjustmentCoverageInputs({
    required String clipId,
    required ClipAdjustmentLayerSpec adjSpec,
    required double localTimeSec,
    required Map<String, double>? transform2d,
    required NormalizedTimelineSnapshot snapshot,
  }) {
    final m = _clipMotionMaskSpec(clipId, snapshot);
    ShapeMask? extraMask;
    KeyframeTrack? extraOpacityTrack;
    ClipMotionMaskSpec? motion;
    if (m != null) {
      String maskKey(ShapeMask mask) {
        final json = Map<String, dynamic>.from(mask.toJson())..remove('id');
        return jsonEncode(json);
      }

      final mm = m.mask;
      if (mm != null) {
        final entries = adjSpec.masks?.entries;
        final duplicate = entries != null &&
            entries.length == 1 &&
            maskKey(entries.single.mask) == maskKey(mm);
        if (!duplicate) extraMask = mm;
      }
      final o = m.visualTracks['opacity'];
      if (o != null) {
        final intensity = adjSpec.intensityTrack;
        final same = intensity != null &&
            jsonEncode(o.toJson()) == jsonEncode(intensity.toJson());
        if (!same && !o.keys.every((k) => k.value == 1.0)) {
          extraOpacityTrack = o;
        }
      }
      bool differs(String key) {
        final track = m.visualTracks[key];
        if (track == null) return false;
        final expected = clipMotionVisualPropertyDefaults[key]!;
        return track.keys.any((k) => (k.value - expected).abs() > 1e-9);
      }

      const geometry = <String>[
        'crop.left',
        'crop.right',
        'crop.top',
        'crop.bottom',
        'position.x',
        'position.y',
        'scale.x',
        'scale.y',
        'rotation',
      ];
      if (geometry.any(differs)) motion = m;
    }
    return _AdjustmentCoverageInputs(
      spec: adjSpec,
      localTimeSec: localTimeSec,
      transform2d: transform2d,
      motion: motion,
      extraMask: extraMask,
      extraOpacityTrack: extraOpacityTrack,
      needsOverride: transform2d != null ||
          motion != null ||
          extraMask != null ||
          extraOpacityTrack != null,
    );
  }

  static Float64List? _buildAdjustmentCoverage(
    _AdjustmentCoverageInputs inputs,
    int width,
    int height,
  ) {
    if (!inputs.needsOverride) return null;
    final out = Float64List(width > 0 && height > 0 ? width * height : 0);
    if (out.isEmpty) return out;
    final local = inputs.localTimeSec;
    final t = local.isFinite && local > 0.0 ? local : 0.0;
    const evaluator = KeyframeEvaluator();
    final motion = inputs.motion;
    double eval(String key) {
      final track = motion?.visualTracks[key];
      if (track == null) return clipMotionVisualPropertyDefaults[key]!;
      return evaluator.evaluate(track, t);
    }

    final cropLeft = eval('crop.left').clamp(0.0, 1.0);
    final cropRight = eval('crop.right').clamp(0.0, 1.0);
    final cropTop = eval('crop.top').clamp(0.0, 1.0);
    final cropBottom = eval('crop.bottom').clamp(0.0, 1.0);
    if (cropLeft + cropRight >= 1.0 || cropTop + cropBottom >= 1.0) {
      return out;
    }
    final positionX = eval('position.x');
    final positionY = eval('position.y');
    final motionScaleX = eval('scale.x');
    final motionScaleY = eval('scale.y');
    final motionRotation = eval('rotation');
    final mx = eval('anchor.x') * width;
    final my = eval('anchor.y') * height;
    final theta = motionRotation * math.pi / 180.0;
    final cosM = math.cos(theta);
    final sinM = math.sin(theta);
    final hasMotion = motion != null &&
        (positionX.abs() > 1e-9 ||
            positionY.abs() > 1e-9 ||
            (motionScaleX - 1.0).abs() > 1e-9 ||
            (motionScaleY - 1.0).abs() > 1e-9 ||
            motionRotation.abs() > 1e-9);
    if (hasMotion &&
        (motionScaleX.abs() < 1e-6 || motionScaleY.abs() < 1e-6)) {
      return out;
    }
    final extraOpacity = inputs.extraOpacityTrack;
    final opacity = extraOpacity == null
        ? 1.0
        : evaluator.evaluate(extraOpacity, t).clamp(0.0, 1.0);

    final tf = inputs.transform2d;
    final tx = tf?['translateX'] ?? 0.0;
    final ty = tf?['translateY'] ?? 0.0;
    final sx = tf?['scaleX'] ?? 1.0;
    final sy = tf?['scaleY'] ?? 1.0;
    final anchorX = (tf?['anchorX'] ?? 0.5) * width;
    final anchorY = (tf?['anchorY'] ?? 0.5) * height;
    final rad = (tf?['rotationDeg'] ?? 0.0).remainder(360.0) * math.pi / 180.0;
    final cosR = math.cos(rad);
    final sinR = math.sin(rad);
    double snap(double v) {
      final q = v - 0.5;
      final nearest = q.roundToDouble();
      return (q - nearest).abs() < 1e-9 ? nearest + 0.5 : v;
    }

    bool outside(double x, double y) =>
        !(x >= 0.0 && x < width && y >= 0.0 && y < height);

    final masks = inputs.spec.masks;
    final extraMask = inputs.extraMask;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        var ax = x + 0.5;
        var ay = y + 0.5;
        if (tf != null) {
          final dx = ax - tx - anchorX;
          final dy = ay - ty - anchorY;
          ax = snap((cosR * dx + sinR * dy) / sx + anchorX);
          ay = snap((-sinR * dx + cosR * dy) / sy + anchorY);
        }
        if (outside(ax, ay)) continue;
        var bx = ax;
        var by = ay;
        if (hasMotion) {
          final ux = ax - mx - positionX * width;
          final uy = ay - my - positionY * height;
          bx = mx + (ux * cosM + uy * sinM) / motionScaleX;
          by = my + (-ux * sinM + uy * cosM) / motionScaleY;
          if (outside(bx, by)) continue;
        }
        final u = bx / width;
        final v = by / height;
        if (!(u >= cropLeft &&
            u <= 1.0 - cropRight &&
            v >= cropTop &&
            v <= 1.0 - cropBottom)) {
          continue;
        }
        final coverage = (masks?.coverageAt(u, v, time: t) ?? 1.0) *
            (extraMask?.coverageAt(u, v, time: t) ?? 1.0) *
            opacity;
        out[y * width + x] = coverage.clamp(0.0, 1.0);
      }
    }
    return out;
  }

  static Set<String> _admittedAdjustmentCoverageIds(_CompoundGradePlan? plan) {
    if (plan == null || plan.innerBackgroundRgba8 == null) {
      return const <String>{};
    }
    final out = <String>{};
    void collect(List<_CompoundInnerStep> steps) {
      for (final step in steps) {
        switch (step) {
          case _CompoundInnerAdjustmentStep adj:
            if (adj.coverage != null) out.add(adj.clipId);
          case _CompoundInnerNestedStep nested:
            collect(nested.innerSteps);
          case _CompoundInnerLeafStep _:
            break;
        }
      }
    }

    collect(plan.innerSteps);
    return out;
  }

  /// Validates an inner upper-track pure-grading adjustment clip (PEC 2-b).
  static _AdjustmentCoverageInputs _validateCompoundInnerAdjustmentClip({
    required Map<String, dynamic> docJson,
    required Map<String, dynamic> clip,
    required String clipId,
    required Q localTime,
    required ClipAdjustmentLayerSpec adjSpec,
    required NormalizedTimelineSnapshot snapshot,
  }) {
    if (_hasNonIdentityClipRetime(clipId, snapshot)) {
      throw _nestSnapshotEffectUnsupported;
    }
    final effects = docJson['effects'];
    if (effects is List) {
      for (final raw in effects) {
        if (raw is! Map || raw['enabled'] == false) continue;
        final owner = raw['owner'];
        if (owner is! Map || owner['kind'] != 'clip' || owner['id'] != clipId) {
          continue;
        }
        final type = raw['type'];
        if (type == 'opacity' || type == 'transform2d') continue;
        throw _nestSnapshotEffectUnsupported;
      }
    }
    final transform2d = _compoundContainerTransform(docJson, clip, localTime);
    final tm = clip['timeMap'];
    if (tm is Map) {
      if (tm['kind'] != 'linear') throw _nestSnapshotEffectUnsupported;
      final rate = tm['rate'];
      if (rate is Map &&
          Q.fromJson(Map<String, dynamic>.from(rate)) != Q.of(1)) {
        throw _nestSnapshotEffectUnsupported;
      }
    }
    if (speedCurveMapForClip(docJson, clip) != null) {
      throw _nestSnapshotEffectUnsupported;
    }
    final gradeSpec = _effectiveClipColorGradeSpec(
      clipId,
      snapshot,
      adjustmentSpec: adjSpec,
    );
    final coverage = _adjustmentCoverageInputs(
      clipId: clipId,
      adjSpec: adjSpec,
      localTimeSec: _secondsFromQ(localTime),
      transform2d: transform2d,
      snapshot: snapshot,
    );
    if (gradeSpec != null && !gradeSpec.isIdentity) {
      applyClipColorGradeToRgba8(Uint8List(4), gradeSpec);
    }
    return coverage;
  }

  static void _collectInnerAdjustmentIds(
    List<_CompoundInnerStep> steps,
    Set<String> out,
  ) {
    for (final step in steps) {
      switch (step) {
        case _CompoundInnerAdjustmentStep adj:
          out.add(adj.clipId);
        case _CompoundInnerNestedStep nested:
          _collectInnerAdjustmentIds(nested.innerSteps, out);
        case _CompoundInnerLeafStep _:
          break;
      }
    }
  }

  static Set<String> _admittedInnerAdjustmentIds(_CompoundGradePlan? plan) {
    if (plan == null || plan.innerSteps.isEmpty) return const <String>{};
    final out = <String>{};
    _collectInnerAdjustmentIds(plan.innerSteps, out);
    return out;
  }

  static _CompoundMask? _compoundMask(
    String clipId,
    Q localTime,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _clipMotionMaskSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) return null;
    return (spec: spec, localTime: localTime);
  }

  static double _compoundMaskOpacityFactor(_CompoundMask? mask) {
    if (mask == null) return 1.0;
    final track = mask.spec.visualTracks['opacity'];
    if (track == null) return 1.0;
    final localTimeSec = _secondsFromQ(mask.localTime);
    final t = localTimeSec.isFinite && localTimeSec > 0.0 ? localTimeSec : 0.0;
    return const KeyframeEvaluator().evaluate(track, t).clamp(0.0, 1.0);
  }

  static void _collectCompoundMotionMaskIds(
    List<_CompoundInnerStep> steps,
    Set<String> out,
  ) {
    for (final step in steps) {
      switch (step) {
        case _CompoundInnerLeafStep leaf:
          if (leaf.mask != null) out.add(leaf.leafId);
        case _CompoundInnerNestedStep nested:
          if (nested.mask != null) out.add(nested.clipId);
          _collectCompoundMotionMaskIds(nested.innerSteps, out);
        case _CompoundInnerAdjustmentStep():
          break;
      }
    }
  }

  static Set<String> _admittedCompoundMotionMaskIds(_CompoundGradePlan? plan) {
    if (plan == null || plan.innerBackgroundRgba8 == null) {
      return const <String>{};
    }
    final out = <String>{};
    if (plan.rootMask != null) out.add(plan.compoundId);
    _collectCompoundMotionMaskIds(plan.innerSteps, out);
    return out;
  }

  static ({Uint8List rgba, double opacityFactor}) _applyCompoundMaskRgba(
    Uint8List rgba,
    int width,
    int height,
    _CompoundMask? mask,
  ) {
    if (mask == null) return (rgba: rgba, opacityFactor: 1.0);
    final result = applyClipMotionMaskToRgba8(
      rgba: rgba,
      width: width,
      height: height,
      spec: mask.spec,
      localTimeSec: _secondsFromQ(mask.localTime),
    );
    final out = Uint8List.fromList(result.rgba);
    for (var i = 3; i < out.length; i += 4) {
      if (out[i] == 0) {
        out[i - 3] = 0;
        out[i - 2] = 0;
        out[i - 1] = 0;
      }
    }
    return (rgba: out, opacityFactor: result.opacityFactor);
  }

  /// Applies an inner upper-track pure-grading adjustment step directly onto
  /// [innerRgba] using child-sequence local time, preserving alpha == 0 pixels.
  static Uint8List _applyInnerAdjustmentStepRgba({
    required Uint8List innerRgba,
    required int width,
    required int height,
    required _CompoundInnerAdjustmentStep step,
    required NormalizedTimelineSnapshot snapshot,
  }) {
    final localTimeSec = _secondsFromQ(step.localTime);
    final layerOpacity = step.opacityQ16 / 65536.0;
    final coverageInputs = step.coverage;
    final coverage = coverageInputs == null
        ? null
        : _buildAdjustmentCoverage(coverageInputs, width, height);
    var current = innerRgba;
    final gradeSpec = _effectiveClipColorGradeSpec(
      step.clipId,
      snapshot,
      adjustmentSpec: step.spec,
    );
    if (gradeSpec != null && !gradeSpec.isIdentity) {
      final graded = applyClipColorGradeToRgba8(innerRgba, gradeSpec);
      current = blendClipAdjustmentLayerRgba8(
        baseRgba: innerRgba,
        targetRgba: graded,
        width: width,
        height: height,
        spec: step.spec,
        localTimeSec: localTimeSec,
        layerOpacity: layerOpacity,
        coverageOverride: coverage,
      );
    }
    if (step.spec.exposureStops.abs() > 1e-9) {
      current = applyClipAdjustmentLayerToRgba8(
        rgba: current,
        width: width,
        height: height,
        spec: step.spec,
        localTimeSec: localTimeSec,
        layerOpacity: layerOpacity,
        coverageOverride: coverage,
      );
    }
    if (identical(current, innerRgba)) return innerRgba;
    final out = Uint8List.fromList(current);
    for (var i = 3; i < innerRgba.length && i < out.length; i += 4) {
      if (innerRgba[i] == 0) {
        out[i - 3] = innerRgba[i - 3];
        out[i - 2] = innerRgba[i - 2];
        out[i - 1] = innerRgba[i - 1];
        out[i] = 0;
      }
    }
    return out;
  }

  static void _validateCompoundGradeLut(
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _effectiveClipColorGradeSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) return;
    applyClipColorGradeToRgba8(Uint8List(4), spec);
  }

  /// Runs existing G first (invalid LUT throws even on a fully transparent
  /// frame), then restores original alpha == 0 pixels so transparent padding
  /// is never polluted.
  static Uint8List _gradeCompoundPathClipRgba(
    Uint8List rgba,
    String clipId,
    NormalizedTimelineSnapshot snapshot,
  ) {
    final spec = _effectiveClipColorGradeSpec(clipId, snapshot);
    if (spec == null || spec.isIdentity) return rgba;
    final graded = applyClipColorGradeToRgba8(rgba, spec);
    final out = Uint8List.fromList(graded);
    for (var i = 3; i < rgba.length && i < out.length; i += 4) {
      if (rgba[i] == 0) {
        out[i - 3] = rgba[i - 3];
        out[i - 2] = rgba[i - 2];
        out[i - 1] = rgba[i - 1];
        out[i] = 0;
      }
    }
    return out;
  }

  /// Inner-to-outer: I[1] = G[leaf](X0); I[0] = G[compound](I[1]).
  static Uint8List _gradeCompoundPathRgba(
    Uint8List rgba,
    _CompoundGradePlan plan,
    NormalizedTimelineSnapshot snapshot,
  ) {
    var out = rgba;
    final leaf = plan.leafId;
    if (leaf != null) {
      out = _gradeCompoundPathClipRgba(out, leaf, snapshot);
    }
    return _gradeCompoundPathClipRgba(out, plan.compoundId, snapshot);
  }

  /// Admission for one root track (R2 §3.1, §3.2, §4). Returns the path-grade
  /// plan when this track's nested compound needs the new coverage path.
  static _CompoundGradePlan? _admitCompoundGradeTrack({
    required List<TimelineVideoPoint> layers,
    required TimelineVideoPoint point,
    required Map<String, dynamic> docJson,
    required FrameRate fps,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
    required bool rootAdjustmentAbove,
    required bool rootAdjustmentTransitionAbove,
  }) {
    final nested = layers.where((l) => l.isNestedResolved).toList();
    if (nested.isEmpty) return null;
    final pathGrade = _compoundPathHasColorGrade(nested, snapshot);
    final hasInnerAdjustment = _compoundHasActiveInnerAdjustment(
      nested,
      snapshot,
    );
    final hasSnapshotDocEarly = nested.any((l) => l.sourceDocumentJson != null);
    // PEC 2-c3-b3: a non-identity motion mask on the non-history nested path
    // (root compound, intermediate containers, leaves) routes the path to the
    // offscreen inner compositor. Historical snapshot pins never set pathMask.
    var pathMask = false;
    if (!hasSnapshotDocEarly) {
      try {
        pathMask = _compoundPathHasNonIdentityMotionMask(nested, snapshot);
      } on StudioException {
        // Keep the original error ordering: paths that previously continued
        // past the early return report invalid masks at their later checks.
        if (pathGrade || hasInnerAdjustment || rootAdjustmentAbove) {
          pathMask = false;
        } else {
          rethrow;
        }
      }
    }
    if (!pathGrade &&
        !hasInnerAdjustment &&
        !rootAdjustmentAbove &&
        !pathMask) {
      return null;
    }

    if (point.secondary != null || nested.any((l) => l.secondary != null)) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_TRANSITION_UNSUPPORTED',
      );
    }
    if (rootAdjustmentTransitionAbove) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'NEST_TRANSITION_UNSUPPORTED',
      );
    }

    final content = nested.where((l) => !l.isBackground).toList();
    var hasRecursiveDepth = false;
    final projectedContentByPath = <String, TimelineVideoPoint>{};
    final projectedBgByPath = <String, TimelineVideoPoint>{};
    for (final layer in nested) {
      if (layer.pathClipIds.length > NestResolver.maxDepth) {
        throw const StudioException('NEST_DEPTH', 'NEST_DEPTH');
      }
      if (layer.isBackground) {
        if (layer.pathClipIds.isEmpty) throw _nestSnapshotEffectUnsupported;
        if (layer.pathClipIds.length >= NestResolver.maxDepth) {
          throw const StudioException('NEST_DEPTH', 'NEST_DEPTH');
        }
        if (layer.pathClipIds.length > 1) hasRecursiveDepth = true;
        final key = layer.pathClipIds.join('\u0000');
        if (projectedBgByPath.containsKey(key)) {
          throw _nestSnapshotEffectUnsupported;
        }
        projectedBgByPath[key] = layer;
      } else {
        if (layer.pathClipIds.length < 2) throw _nestSnapshotEffectUnsupported;
        if (layer.pathClipIds.length > 2) hasRecursiveDepth = true;
        final key = layer.pathClipIds.join('\u0000');
        if (projectedContentByPath.containsKey(key)) {
          throw _nestSnapshotEffectUnsupported;
        }
        projectedContentByPath[key] = layer;
      }
    }

    final compoundId = _compoundLayerPath(nested.first).first;
    for (final layer in nested) {
      if (_compoundLayerPath(layer).first != compoundId) {
        throw _nestSnapshotEffectUnsupported;
      }
    }

    final rootSeq = _compoundRootSequence(docJson);
    if (rootSeq == null) throw _nestSnapshotEffectUnsupported;
    final rootSeqId = rootSeq['id'];
    if (rootSeqId is! String) throw _nestSnapshotEffectUnsupported;
    final compound = _compoundClipInSequence(rootSeq, compoundId);
    if (compound == null) throw _nestSnapshotEffectUnsupported;
    final source = compound['source'];
    if (source is! Map || source['kind'] != 'sequence') {
      throw _nestSnapshotEffectUnsupported;
    }

    final hasSnapshotDoc = nested.any((l) => l.sourceDocumentJson != null);
    if (hasSnapshotDoc && (pathGrade || hasInnerAdjustment)) {
      throw _nestSnapshotEffectUnsupported;
    }

    final hasInnerBackground = nested.any((l) => l.isBackground);
    final useInnerCompositor =
        hasRecursiveDepth ||
        hasInnerAdjustment ||
        pathMask ||
        (pathGrade && (hasInnerBackground || content.length > 1));

    final t = fps.quantize(time, Rounding.floor);
    final c0Start = _compoundRangeField(compound, 'timelineRange', 'start');
    final c0Dur = _compoundRangeField(compound, 'timelineRange', 'duration');
    final l0 = t - c0Start;
    if (l0 < Q.of(0) || l0 >= c0Dur) throw _nestSnapshotEffectUnsupported;

    Map<String, dynamic>? childSeq;
    if (!hasSnapshotDoc && source['id'] is String) {
      childSeq = _compoundSequenceById(docJson, source['id'] as String);
    }

    final u1 = _compoundRangeField(compound, 'sourceRange', 'start') + l0;
    final compoundIds = <String>{compoundId};
    final leafIds = <String>[];
    final innerSteps = <_CompoundInnerStep>[];
    if (!hasSnapshotDoc) {
      if (childSeq == null) throw _nestSnapshotEffectUnsupported;
      final matchedContentKeys = <String>{};
      final visitingSeqIds = <String>{rootSeqId};
      innerSteps.addAll(
        _buildCompoundInnerSteps(
          docJson: docJson,
          seq: childSeq,
          seqTime: u1,
          depth: 2,
          parentPath: <String>[compoundId],
          visitingSeqIds: visitingSeqIds,
          projectedContentByPath: projectedContentByPath,
          projectedBgByPath: projectedBgByPath,
          snapshot: snapshot,
          outCompoundIds: compoundIds,
          outLeafIds: leafIds,
          outMatchedContentKeys: matchedContentKeys,
        ),
      );
      if (matchedContentKeys.length != projectedContentByPath.length) {
        throw _nestSnapshotEffectUnsupported;
      }
    } else {
      for (final layer in content) {
        for (var i = 1; i < layer.pathClipIds.length; i++) {
          final id = layer.pathClipIds[i];
          final adj = _clipAdjustmentLayerSpec(id, snapshot);
          if (adj != null && adj.enabled) throw _nestSnapshotEffectUnsupported;
          if (i == layer.pathClipIds.length - 1) {
            leafIds.add(id);
          } else {
            compoundIds.add(id);
          }
        }
      }
    }

    final admitOffscreenMasks =
        !hasSnapshotDoc &&
        useInnerCompositor &&
        (pathGrade || hasInnerAdjustment || pathMask);
    final rootMask = admitOffscreenMasks
        ? _compoundMask(compoundId, l0, snapshot)
        : null;
    final allowedMotionMaskIds = <String>{};
    if (admitOffscreenMasks) {
      if (rootMask != null) allowedMotionMaskIds.add(compoundId);
      _collectCompoundMotionMaskIds(innerSteps, allowedMotionMaskIds);
    }

    final pathIds = <String>{...compoundIds, ...leafIds};
    _refuseCompoundPathUnsupportedEffects(
      docJson,
      pathIds,
      snapshot,
      allowedMotionMaskIds: allowedMotionMaskIds,
    );

    for (final id in pathIds) {
      _validateCompoundGradeLut(id, snapshot);
    }

    if (!pathGrade && !hasInnerAdjustment && !pathMask) return null;
    if (!useInnerCompositor) {
      return (
        compoundId: compoundId,
        leafId: leafIds.isEmpty ? null : leafIds.single,
        innerSteps: const <_CompoundInnerStep>[],
        innerBackgroundRgba8: null,
        outerOpacityQ16: 65536,
        childSeqId: null,
        rootTransform2d: null,
        offscreenContainerTransforms: false,
        rootMask: null,
      );
    }

    // Unified offscreen inner compositor path (recursive depth >= 3,
    // multi-leaf, inner adjustment layer, or non-transparent inner background).
    if (childSeq == null || hasSnapshotDoc) {
      throw _nestSnapshotEffectUnsupported;
    }
    final childSeqId = childSeq['id'];
    if (childSeqId is! String) throw _nestSnapshotEffectUnsupported;

    final List<int> innerBackgroundRgba8;
    final rootBgLayer = projectedBgByPath[compoundId];
    if (rootBgLayer != null) {
      innerBackgroundRgba8 = _quantizeOpaqueInnerBackground(
        childSeq['backgroundRGBA'],
        rootBgLayer.backgroundRGBA,
      );
    } else {
      innerBackgroundRgba8 = const [0, 0, 0, 0];
    }

    // Outer clip's OWN transform2d (evaluated at root container localTime).
    final rootTransform2d = _compoundContainerTransform(docJson, compound, l0);
    final offscreenContainerTransforms = _hasOffscreenContainerTransforms(
      docJson: docJson,
      compoundIds: compoundIds,
      rootTransform2d: rootTransform2d,
      innerSteps: innerSteps,
    );

    final outerOpacityQ16 = _effectiveOpacityQ16(
      _outerCompoundOpacityQ16(docJson, compound, l0),
      _compoundMaskOpacityFactor(rootMask),
    );
    return (
      compoundId: compoundId,
      leafId: null,
      innerSteps: innerSteps,
      innerBackgroundRgba8: innerBackgroundRgba8,
      outerOpacityQ16: outerOpacityQ16,
      childSeqId: childSeqId,
      rootTransform2d: rootTransform2d,
      offscreenContainerTransforms: offscreenContainerTransforms,
      rootMask: rootMask,
    );
  }

  /// Recursively builds the ordered [_CompoundInnerStep] tree for child
  /// sequence [seq] at [seqTime] (depth 2..[NestResolver.maxDepth]).
  static List<_CompoundInnerStep> _buildCompoundInnerSteps({
    required Map<String, dynamic> docJson,
    required Map<String, dynamic> seq,
    required Q seqTime,
    required int depth,
    required List<String> parentPath,
    required Set<String> visitingSeqIds,
    required Map<String, TimelineVideoPoint> projectedContentByPath,
    required Map<String, TimelineVideoPoint> projectedBgByPath,
    required NormalizedTimelineSnapshot snapshot,
    required Set<String> outCompoundIds,
    required List<String> outLeafIds,
    required Set<String> outMatchedContentKeys,
  }) {
    final seqId = seq['id'];
    if (seqId is! String) throw _nestSnapshotEffectUnsupported;
    if (depth > NestResolver.maxDepth) {
      throw StudioException('NEST_DEPTH', seqId);
    }
    if (!visitingSeqIds.add(seqId)) {
      throw StudioException('NEST_CYCLE', seqId);
    }
    try {
      final rawDur = seq['duration'];
      if (rawDur is! Map) throw _nestSnapshotEffectUnsupported;
      final seqDur = Q.fromJson(Map<String, dynamic>.from(rawDur));
      if (seqTime < Q.of(0) || seqTime >= seqDur) {
        return const <_CompoundInnerStep>[];
      }

      final tracks = seq['tracks'];
      if (tracks is! List) return const <_CompoundInnerStep>[];
      final trackOrderById = _visibleChildVideoTrackOrder(seq);
      final visibleTracks = <({String id, int order, Map<String, dynamic> track})>[];
      for (final raw in tracks) {
        if (raw is! Map) continue;
        if (raw['kind'] != 'video' || raw['muted'] == true) continue;
        final id = raw['id'];
        final order = raw['order'];
        if (id is! String || order is! num) continue;
        visibleTracks.add((
          id: id,
          order: trackOrderById[id]!,
          track: Map<String, dynamic>.from(raw),
        ));
      }
      visibleTracks.sort((a, b) => a.order.compareTo(b.order));

      final steps = <_CompoundInnerStep>[];
      for (var trackOrder = 0; trackOrder < visibleTracks.length; trackOrder++) {
        final vt = visibleTracks[trackOrder];
        final items = vt.track['items'];
        if (items is! List) continue;
        for (final rawItem in items) {
          if (rawItem is! Map) continue;
          if (rawItem['source'] == null) continue;
          final clip = Map<String, dynamic>.from(rawItem);
          final cStart = _compoundRangeField(clip, 'timelineRange', 'start');
          final cDur = _compoundRangeField(clip, 'timelineRange', 'duration');
          final localTime = seqTime - cStart;
          if (localTime < Q.of(0) || localTime >= cDur) continue;
          if (clip['enabled'] == false) break;

          final clipId = clip['id'];
          final src = clip['source'];
          if (clipId is! String || src is! Map) {
            throw _nestSnapshotEffectUnsupported;
          }
          final childPath = <String>[...parentPath, clipId];
          final pathKey = childPath.join('\u0000');

          if (src['kind'] == 'sequence') {
            if (src['sourceDocumentJson'] != null) {
              throw _nestSnapshotEffectUnsupported;
            }
            if (depth + 1 > NestResolver.maxDepth) {
              throw StudioException('NEST_DEPTH', clipId);
            }
            final adjOnContainer = _clipAdjustmentLayerSpec(clipId, snapshot);
            if (adjOnContainer != null && adjOnContainer.enabled) {
              throw _nestSnapshotEffectUnsupported;
            }
            final tm = clip['timeMap'];
            if (tm is Map) {
              if (tm['kind'] != 'linear') throw _nestSnapshotEffectUnsupported;
              final rate = tm['rate'];
              if (rate is Map &&
                  Q.fromJson(Map<String, dynamic>.from(rate)) != Q.of(1)) {
                throw _nestSnapshotEffectUnsupported;
              }
            }
            if (speedCurveMapForClip(docJson, clip) != null) {
              throw _nestSnapshotEffectUnsupported;
            }
            final containerTransform2d = _compoundContainerTransform(
              docJson,
              clip,
              localTime,
            );
            final grandSeqId = src['id'];
            if (grandSeqId is! String) throw _nestSnapshotEffectUnsupported;
            final grandSeq = _compoundSequenceById(docJson, grandSeqId);
            if (grandSeq == null) throw _nestSnapshotEffectUnsupported;

            outCompoundIds.add(clipId);
            final childSeqTime =
                _compoundRangeField(clip, 'sourceRange', 'start') + localTime;
            final bgLayer = projectedBgByPath[pathKey];
            final grandBg = bgLayer != null
                ? _quantizeOpaqueInnerBackground(
                    grandSeq['backgroundRGBA'],
                    bgLayer.backgroundRGBA,
                  )
                : const [0, 0, 0, 0];
            final grandSteps = _buildCompoundInnerSteps(
              docJson: docJson,
              seq: grandSeq,
              seqTime: childSeqTime,
              depth: depth + 1,
              parentPath: childPath,
              visitingSeqIds: visitingSeqIds,
              projectedContentByPath: projectedContentByPath,
              projectedBgByPath: projectedBgByPath,
              snapshot: snapshot,
              outCompoundIds: outCompoundIds,
              outLeafIds: outLeafIds,
              outMatchedContentKeys: outMatchedContentKeys,
            );
            final opQ16 = _outerCompoundOpacityQ16(docJson, clip, localTime);
            final nestedMask = _compoundMask(clipId, localTime, snapshot);
            steps.add(
              _CompoundInnerNestedStep(
                clipId: clipId,
                trackId: vt.id,
                childSeqId: grandSeqId,
                opacityQ16: opQ16,
                innerBackgroundRgba8: grandBg,
                innerSteps: grandSteps,
                transform2d: containerTransform2d,
                mask: nestedMask,
              ),
            );
          } else {
            final layer = projectedContentByPath[pathKey];
            if (layer == null) throw _nestSnapshotEffectUnsupported;
            outMatchedContentKeys.add(pathKey);
            if (layer.leafLocalTime == null ||
                localTime != layer.leafLocalTime) {
              throw _nestSnapshotEffectUnsupported;
            }
            final opQ16 = clipOpacityQ16(docJson, clip, localTime);
            final adj = _clipAdjustmentLayerSpec(clipId, snapshot);
            if (adj != null && adj.enabled) {
              if (trackOrder == 0) throw _nestSnapshotEffectUnsupported;
              final adjustmentCoverage = _validateCompoundInnerAdjustmentClip(
                docJson: docJson,
                clip: clip,
                clipId: clipId,
                localTime: localTime,
                adjSpec: adj,
                snapshot: snapshot,
              );
              steps.add(
                _CompoundInnerAdjustmentStep(
                  clipId: clipId,
                  trackId: vt.id,
                  opacityQ16: opQ16,
                  localTime: localTime,
                  spec: adj,
                  coverage: adjustmentCoverage,
                ),
              );
            } else {
              outLeafIds.add(clipId);
              final leafMask = _compoundMask(clipId, localTime, snapshot);
              steps.add(
                _CompoundInnerLeafStep(
                  leafId: clipId,
                  trackId: vt.id,
                  opacityQ16: opQ16,
                  mask: leafMask,
                ),
              );
            }
          }
          break;
        }
      }
      return steps;
    } finally {
      visitingSeqIds.remove(seqId);
    }
  }

  /// Validates the child sequence background (4 finite numbers in [0,1]) and
  /// its consistency with the projected background layer, then quantizes with
  /// `u8(c) = (c * 255).round()`. A positive alpha that quantizes to 0 yields
  /// a fully transparent background.
  static List<int> _quantizeOpaqueInnerBackground(
    Object? raw,
    List<double>? layerBackground,
  ) {
    if (raw is! List || raw.length != 4) throw _nestSnapshotEffectUnsupported;
    final values = <double>[];
    for (final v in raw) {
      if (v is! num) throw _nestSnapshotEffectUnsupported;
      final d = v.toDouble();
      if (!d.isFinite || d < 0.0 || d > 1.0) {
        throw _nestSnapshotEffectUnsupported;
      }
      values.add(d);
    }
    if (layerBackground == null || layerBackground.length != 4) {
      throw _nestSnapshotEffectUnsupported;
    }
    for (var i = 0; i < 4; i++) {
      if (layerBackground[i] != values[i]) throw _nestSnapshotEffectUnsupported;
    }
    final bytes = <int>[
      for (final d in values) (d * 255.0).round().clamp(0, 255),
    ];
    if (bytes[3] == 0) return const [0, 0, 0, 0];
    return bytes;
  }

  /// Evaluates a compound container's own transform2d at [localTime], returning
  /// null when absent, disabled, or geometrically identity (including 360 deg
  /// multiples and anchor-only identity).
  static Map<String, double>? _compoundContainerTransform(
    Map<String, dynamic> docJson,
    Map<String, dynamic> clip,
    Q localTime,
  ) {
    final p = clipTransform2d(docJson, clip, localTime);
    if (p == null) return null;
    if (p['translateX'] == 0 &&
        p['translateY'] == 0 &&
        p['scaleX'] == 1 &&
        p['scaleY'] == 1 &&
        (p['rotationDeg']!.remainder(360.0) == 0)) {
      return null;
    }
    return p;
  }

  static bool _stepsHaveContainerTransform(List<_CompoundInnerStep> steps) {
    for (final step in steps) {
      if (step is _CompoundInnerNestedStep) {
        if (step.transform2d != null) return true;
        if (_stepsHaveContainerTransform(step.innerSteps)) return true;
      }
    }
    return false;
  }

  static bool _hasOffscreenContainerTransforms({
    required Map<String, dynamic> docJson,
    required Set<String> compoundIds,
    required Map<String, double>? rootTransform2d,
    required List<_CompoundInnerStep> innerSteps,
  }) {
    if (rootTransform2d != null) return true;
    if (_stepsHaveContainerTransform(innerSteps)) return true;
    final seqs = docJson['sequences'];
    if (seqs is! List) return false;
    for (final rawSeq in seqs) {
      if (rawSeq is! Map) continue;
      final tracks = rawSeq['tracks'];
      if (tracks is! List) continue;
      for (final rawTrack in tracks) {
        if (rawTrack is! Map) continue;
        final items = rawTrack['items'];
        if (items is! List) continue;
        for (final item in items) {
          if (item is! Map || !compoundIds.contains(item['id'])) continue;
          for (final e in admittedClipEffects(docJson, item)) {
            if (e['type'] != 'transform2d' || e['enabled'] == false) continue;
            final keyframes = e['keyframes'];
            if (keyframes is List && keyframes.isNotEmpty) return true;
          }
        }
      }
    }
    return false;
  }

  /// Applies an offscreen compound container's own [transform2d] to [rgba]
  /// using inverse bilinear resampling in linear-light premultiplied alpha.
  static Uint8List _transformCompoundContainerRgba({
    required Uint8List rgba,
    required int width,
    required int height,
    required Map<String, double>? transform2d,
  }) {
    if (transform2d == null) return rgba;
    final expectedBytes = width * height * 4;
    if (rgba.length != expectedBytes) {
      throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
    }
    final tx = transform2d['translateX']!;
    final ty = transform2d['translateY']!;
    final sx = transform2d['scaleX']!;
    final sy = transform2d['scaleY']!;
    final ax = transform2d['anchorX']! * width;
    final ay = transform2d['anchorY']! * height;
    final rad = transform2d['rotationDeg']!.remainder(360.0) * math.pi / 180.0;
    final cosR = math.cos(rad);
    final sinR = math.sin(rad);

    final out = Uint8List(expectedBytes);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final dx = x + 0.5 - tx - ax;
        final dy = y + 0.5 - ty - ay;
        var u = (cosR * dx + sinR * dy) / sx + ax - 0.5;
        var v = (-sinR * dx + cosR * dy) / sy + ay - 0.5;
        final ru = u.roundToDouble();
        if ((u - ru).abs() < 1e-9) u = ru;
        final rv = v.roundToDouble();
        if ((v - rv).abs() < 1e-9) v = rv;

        final ix = u.floor();
        final iy = v.floor();
        final fx = u - ix;
        final fy = v - iy;

        final dstOff = (y * width + x) * 4;
        if ((fx == 0.0 || fx == 1.0) && (fy == 0.0 || fy == 1.0)) {
          final sxp = fx == 1.0 ? ix + 1 : ix;
          final syp = fy == 1.0 ? iy + 1 : iy;
          if (sxp >= 0 && sxp < width && syp >= 0 && syp < height) {
            final srcOff = (syp * width + sxp) * 4;
            if (rgba[srcOff + 3] != 0) {
              out[dstOff] = rgba[srcOff];
              out[dstOff + 1] = rgba[srcOff + 1];
              out[dstOff + 2] = rgba[srcOff + 2];
              out[dstOff + 3] = rgba[srcOff + 3];
            }
          }
          continue;
        }

        final wxs0 = 1.0 - fx;
        final wxs1 = fx;
        final wys0 = 1.0 - fy;
        final wys1 = fy;

        var alphaAcc = 0.0;
        var rAcc = 0.0;
        var gAcc = 0.0;
        var bAcc = 0.0;

        for (var j = 0; j < 2; j++) {
          final wy = j == 0 ? wys0 : wys1;
          if (wy == 0.0) continue;
          final syp = iy + j;
          if (syp < 0 || syp >= height) continue;
          for (var i = 0; i < 2; i++) {
            final wx = i == 0 ? wxs0 : wxs1;
            if (wx == 0.0) continue;
            final sxp = ix + i;
            if (sxp < 0 || sxp >= width) continue;
            final srcOff = (syp * width + sxp) * 4;
            final srcA = rgba[srcOff + 3];
            if (srcA == 0) continue;
            final w = wx * wy * srcA / 255.0;
            alphaAcc += w;
            rAcc += decodeBt709(rgba[srcOff]) * w;
            gAcc += decodeBt709(rgba[srcOff + 1]) * w;
            bAcc += decodeBt709(rgba[srcOff + 2]) * w;
          }
        }
        final outA = (alphaAcc * 255.0).round().clamp(0, 255);
        if (outA == 0) continue;
        out[dstOff] = encodeBt709(rAcc / alphaAcc);
        out[dstOff + 1] = encodeBt709(gAcc / alphaAcc);
        out[dstOff + 2] = encodeBt709(bAcc / alphaAcc);
        out[dstOff + 3] = outA;
      }
    }
    return out;
  }

  /// Mirrors nest projection `_opacityQ16ForNestClipAt` for the outer clip.
  static int _outerCompoundOpacityQ16(
    Map<String, dynamic> docJson,
    Map<String, dynamic> compound,
    Q localTime,
  ) {
    final effectsById = <Object?, Map>{};
    final effects = docJson['effects'];
    if (effects is List) {
      for (final raw in effects) {
        if (raw is Map) effectsById[raw['id']] = raw;
      }
    }
    for (final rawId in (compound['effectIds'] as List?) ?? const []) {
      final e = effectsById[rawId];
      if (e != null && e['type'] == 'opacity') {
        if (e['enabled'] == false) return 65536;
        final points = validatedOpacityPoints(e, compound);
        final value = opacityValueAt(e, localTime, points: points);
        return (value * 65536.0).round().clamp(0, 65536);
      }
    }
    return 65536;
  }

  static Object? _deepCopyJson(Object? v) {
    if (v is Map) {
      return <String, dynamic>{
        for (final e in v.entries) e.key as String: _deepCopyJson(e.value),
      };
    }
    if (v is List) return <Object?>[for (final x in v) _deepCopyJson(x)];
    return v;
  }

  /// Offscreen inner compound compositor (PEC 2-a): initializes the inner
  /// canvas with [plan.innerBackgroundRgba8], isolates and grades each active
  /// leaf bottom-to-top with single-application leaf opacity and straight-alpha
  /// over, then applies the outer compound grade once. Outer offscreen group
  /// opacity is applied once by the root stack.
  /// Isolates a read-only single-leaf copy of [sampleDoc] along the full
  /// container hop chain [hops], clearing each hop sequence background to
  /// transparent and stripping opacity effects on path clips so group/leaf
  /// opacity is applied exactly once by the offscreen compositor.
  static ProjectDocument _isolateRecursiveLeafDoc({
    required ProjectDocument sampleDoc,
    required String rootCompoundId,
    required List<_CompoundContainerHop> hops,
    bool stripContainerTransforms = false,
  }) {
    final copyJson = _deepCopyJson(sampleDoc.toJson()) as Map<String, dynamic>;
    final removedTrackIds = <String>{};
    final removedClipIds = <String>{};
    final pathClipIds = <String>{rootCompoundId, for (final h in hops) h.clipId};
    final containerClipIds = <String>{
      rootCompoundId,
      for (var i = 0; i < hops.length - 1; i++) hops[i].clipId,
    };
    final seqs = copyJson['sequences'];
    if (seqs is! List) throw _nestSnapshotEffectUnsupported;

    for (final hop in hops) {
      var isolated = false;
      for (final rawSeq in seqs) {
        if (rawSeq is Map && rawSeq['id'] == hop.seqId) {
          rawSeq['backgroundRGBA'] = <num>[0, 0, 0, 0];
          final tracks = rawSeq['tracks'];
          if (tracks is! List) throw _nestSnapshotEffectUnsupported;
          Map<String, dynamic>? targetTrack;
          for (final rawTrack in tracks) {
            if (rawTrack is! Map) continue;
            final tid = rawTrack['id'];
            final items = rawTrack['items'];
            if (tid == hop.trackId) {
              targetTrack = Map<String, dynamic>.from(rawTrack);
            } else {
              if (tid is String) removedTrackIds.add(tid);
              if (items is List) {
                for (final item in items) {
                  if (item is Map && item['id'] is String) {
                    removedClipIds.add(item['id'] as String);
                  }
                }
              }
            }
          }
          if (targetTrack == null) throw _nestSnapshotEffectUnsupported;
          final items = targetTrack['items'];
          if (items is! List) throw _nestSnapshotEffectUnsupported;
          final hasTarget = items.any(
            (item) => item is Map && item['id'] == hop.clipId,
          );
          if (!hasTarget) throw _nestSnapshotEffectUnsupported;
          rawSeq['tracks'] = <Object?>[targetTrack];
          isolated = true;
          break;
        }
      }
      if (!isolated) throw _nestSnapshotEffectUnsupported;
    }

    // Strip opacity effects on path clips (and container transform2d effects
    // when offscreen container transforms are active) so previewLayerDocumentAt
    // returns unscaled leaf pixels with only leaf-own transform2d applied.
    final strippedEffectIds = <Object?>{};
    final effects = copyJson['effects'];
    if (effects is List) {
      effects.removeWhere((raw) {
        if (raw is! Map) return false;
        final owner = raw['owner'];
        if (owner is! Map) return false;
        final kind = owner['kind'];
        final id = owner['id'];
        if (kind == 'clip' && removedClipIds.contains(id)) return true;
        if (kind == 'track' && removedTrackIds.contains(id)) return true;
        if (kind == 'clip' &&
            pathClipIds.contains(id) &&
            raw['type'] == 'opacity') {
          strippedEffectIds.add(raw['id']);
          return true;
        }
        if (stripContainerTransforms &&
            kind == 'clip' &&
            containerClipIds.contains(id) &&
            raw['type'] == 'transform2d') {
          strippedEffectIds.add(raw['id']);
          return true;
        }
        return false;
      });
    }
    if (strippedEffectIds.isNotEmpty) {
      for (final rawSeq in seqs) {
        if (rawSeq is! Map) continue;
        final tracks = rawSeq['tracks'];
        if (tracks is! List) continue;
        for (final rawTrack in tracks) {
          if (rawTrack is! Map) continue;
          final items = rawTrack['items'];
          if (items is! List) continue;
          for (final item in items) {
            if (item is Map &&
                pathClipIds.contains(item['id']) &&
                item['effectIds'] is List) {
              (item['effectIds'] as List).removeWhere(
                strippedEffectIds.contains,
              );
            }
          }
        }
      }
    }

    if (removedTrackIds.isNotEmpty || removedClipIds.isNotEmpty) {
      final transitions = copyJson['transitions'];
      if (transitions is List) {
        transitions.removeWhere((raw) {
          if (raw is! Map) return false;
          return removedTrackIds.contains(raw['trackId']) ||
              removedClipIds.contains(raw['incomingClipId']) ||
              removedClipIds.contains(raw['outgoingClipId']);
        });
      }
      for (final key in const ['linkGroups', 'selectionGroups']) {
        final groups = copyJson[key];
        if (groups is List) {
          groups.removeWhere((raw) {
            if (raw is! Map) return false;
            final ids = raw['clipIds'];
            if (ids is List) {
              ids.removeWhere(removedClipIds.contains);
              if (ids.isEmpty) return true;
            }
            return false;
          });
        }
      }
      final markers = copyJson['markers'];
      if (markers is List) {
        markers.removeWhere((raw) {
          if (raw is! Map) return false;
          return removedTrackIds.contains(raw['trackId']) ||
              removedClipIds.contains(raw['clipId']);
        });
      }
    }
    return ProjectDocument.fromJson(copyJson);
  }

  /// Post-order recursive offscreen compound node renderer (PEC 2-c1).
  Future<Uint8List> _renderCompoundNodeRgba({
    required String rootCompoundId,
    required String clipId,
    required String childSeqId,
    required List<int> innerBackgroundRgba8,
    required List<_CompoundInnerStep> innerSteps,
    required List<_CompoundContainerHop> ancestorHops,
    required ProjectDocument sampleDoc,
    required Q time,
    required int outputWidth,
    required int outputHeight,
    required NormalizedTimelineSnapshot snapshot,
    required bool offscreenContainerTransforms,
    _CompoundMask? mask,
  }) async {
    final expectedBytes = outputWidth * outputHeight * 4;
    var inner = Uint8List(expectedBytes);
    if (innerBackgroundRgba8[0] != 0 ||
        innerBackgroundRgba8[1] != 0 ||
        innerBackgroundRgba8[2] != 0 ||
        innerBackgroundRgba8[3] != 0) {
      for (var i = 0; i < expectedBytes; i += 4) {
        inner[i] = innerBackgroundRgba8[0];
        inner[i + 1] = innerBackgroundRgba8[1];
        inner[i + 2] = innerBackgroundRgba8[2];
        inner[i + 3] = innerBackgroundRgba8[3];
      }
    }

    for (final step in innerSteps) {
      switch (step) {
        case _CompoundInnerAdjustmentStep adj:
          inner = _applyInnerAdjustmentStepRgba(
            innerRgba: inner,
            width: outputWidth,
            height: outputHeight,
            step: adj,
            snapshot: snapshot,
          );
        case _CompoundInnerNestedStep nested:
          var childRgba = await _renderCompoundNodeRgba(
            rootCompoundId: rootCompoundId,
            clipId: nested.clipId,
            childSeqId: nested.childSeqId,
            innerBackgroundRgba8: nested.innerBackgroundRgba8,
            innerSteps: nested.innerSteps,
            ancestorHops: <_CompoundContainerHop>[
              ...ancestorHops,
              (seqId: childSeqId, trackId: nested.trackId, clipId: nested.clipId),
            ],
            sampleDoc: sampleDoc,
            time: time,
            outputWidth: outputWidth,
            outputHeight: outputHeight,
            snapshot: snapshot,
            offscreenContainerTransforms: offscreenContainerTransforms,
            mask: nested.mask,
          );
          if (nested.transform2d != null) {
            childRgba = _transformCompoundContainerRgba(
              rgba: childRgba,
              width: outputWidth,
              height: outputHeight,
              transform2d: nested.transform2d,
            );
          }
          final oC = _effectiveOpacityQ16(
            nested.opacityQ16,
            _compoundMaskOpacityFactor(nested.mask),
          );
          if (oC != 65536) {
            childRgba = Uint8List.fromList(childRgba);
            for (var i = 3; i < childRgba.length; i += 4) {
              childRgba[i] = ((childRgba[i] * oC) + 32768) >> 16;
            }
          }
          _composeStraightAlphaOverRgba(inner, childRgba);
        case _CompoundInnerLeafStep leaf:
          final isolatedDoc = _isolateRecursiveLeafDoc(
            sampleDoc: sampleDoc,
            rootCompoundId: rootCompoundId,
            hops: <_CompoundContainerHop>[
              ...ancestorHops,
              (seqId: childSeqId, trackId: leaf.trackId, clipId: leaf.leafId),
            ],
            stripContainerTransforms: offscreenContainerTransforms,
          );
          final layer = await previewLayerDocumentAt!(isolatedDoc, time);
          var lw = layer.width;
          var lh = layer.height;
          var x = _gradeCompoundPathClipRgba(
            Uint8List.fromList(layer.rgba),
            leaf.leafId,
            snapshot,
          );
          if (x.length != lw * lh * 4) {
            throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
          }
          if (lw != outputWidth || lh != outputHeight) {
            final fitted = fitProgramRgbaIntoOutput(
              sourceWidth: lw,
              sourceHeight: lh,
              sourceRgba: x,
              outputWidth: outputWidth,
              outputHeight: outputHeight,
              padAlpha: 0,
            );
            lw = fitted.width;
            lh = fitted.height;
            x = Uint8List.fromList(fitted.rgba);
            for (var i = 3; i < x.length; i += 4) {
              if (x[i] == 0) {
                x[i - 3] = 0;
                x[i - 2] = 0;
                x[i - 1] = 0;
              }
            }
          }
          if (lw != outputWidth ||
              lh != outputHeight ||
              x.length != expectedBytes) {
            throw const StudioException('S5_TRACK_STACK_SIZE_MISMATCH');
          }
          final maskedLeaf = _applyCompoundMaskRgba(
            x,
            outputWidth,
            outputHeight,
            leaf.mask,
          );
          x = maskedLeaf.rgba;
          final oL = _effectiveOpacityQ16(
            leaf.opacityQ16,
            maskedLeaf.opacityFactor,
          );
          if (oL != 65536) {
            for (var i = 3; i < x.length; i += 4) {
              x[i] = ((x[i] * oL) + 32768) >> 16;
            }
          }
          _composeStraightAlphaOverRgba(inner, x);
      }
    }

    var graded = _gradeCompoundPathClipRgba(inner, clipId, snapshot);
    if (mask != null) {
      graded = _applyCompoundMaskRgba(
        graded,
        outputWidth,
        outputHeight,
        mask,
      ).rgba;
    }
    return graded;
  }

  Future<Uint8List> _renderInnerCompositedCompound({
    required _CompoundGradePlan plan,
    required ProjectDocument sampleDoc,
    required Q time,
    required int outputWidth,
    required int outputHeight,
    required NormalizedTimelineSnapshot snapshot,
  }) async {
    var out = await _renderCompoundNodeRgba(
      rootCompoundId: plan.compoundId,
      clipId: plan.compoundId,
      childSeqId: plan.childSeqId!,
      innerBackgroundRgba8: plan.innerBackgroundRgba8!,
      innerSteps: plan.innerSteps,
      ancestorHops: const <_CompoundContainerHop>[],
      sampleDoc: sampleDoc,
      time: time,
      outputWidth: outputWidth,
      outputHeight: outputHeight,
      snapshot: snapshot,
      offscreenContainerTransforms: plan.offscreenContainerTransforms,
      mask: plan.rootMask,
    );
    if (plan.rootTransform2d != null) {
      out = _transformCompoundContainerRgba(
        rgba: out,
        width: outputWidth,
        height: outputHeight,
        transform2d: plan.rootTransform2d,
      );
    }
    return out;
  }

  /// Builds the same single-track sampling copy used by the multi-track loop.
  static Map<String, dynamic> _compoundSingleTrackJson(
    Map<String, dynamic> docJson,
    Map<String, dynamic> track,
  ) {
    final singleJson = projectJsonWithSingleVideoTrack(
      projectJson: docJson,
      videoTrack: track,
    );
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
    return singleJson;
  }

  TimelineVideoGraph _compoundGraphFor(Map<String, dynamic> singleJson) {
    final singleDoc = ProjectDocument.fromJson(singleJson);
    final singleHadCaptions =
        ((singleDoc.toJson()['captions'] as List?)?.isNotEmpty) ?? false;
    return TimelineVideoGraph(
      singleDoc,
      allowSourceCanvasMismatch: true,
      ignoreCaptionsForSampling: singleHadCaptions,
      snapshotBytes: snapshotBytes,
      allowOffscreenGroupOpacity: true,
    );
  }

  /// Root upper-track adjustment layers above [trackIndex] (visible tracks,
  /// order ascending). Looks at the full root document via per-track graphs.
  ({bool active, bool transitioning}) _compoundRootAdjustmentAbove({
    required Map<String, dynamic> docJson,
    required List<Map<String, dynamic>> videoTracks,
    required int trackIndex,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
    required List<TimelineVideoPoint> lowerLayers,
    Map<String, _AdjustmentCoverageInputs>? rootAdjustmentCoverage,
  }) {
    final historical = lowerLayers.any(
      (l) => l.isNestedResolved && l.sourceDocumentJson != null,
    );
    var active = false;
    var transitioning = false;
    for (var j = trackIndex + 1; j < videoTracks.length; j++) {
      final graph = _compoundGraphFor(
        _compoundSingleTrackJson(docJson, videoTracks[j]),
      );
      final p = graph.sampleFrame(time);
      if (p.isGap) continue;
      final ids = <String>[p.clipId, if (p.secondary != null) p.secondary!.clipId];
      for (final id in ids) {
        final adj = _clipAdjustmentLayerSpec(id, snapshot);
        if (adj == null || !adj.enabled) continue;
        if (p.secondary != null) transitioning = true;
        if (!_hasNonIdentityClipAdjustmentLayer(id, snapshot)) continue;
        active = true;
        if (p.secondary != null) {
          final masks = adj.masks;
          if (masks != null && masks.entries.isNotEmpty) {
            throw _nestSnapshotEffectUnsupported;
          }
          if (_hasNonIdentityClipMotionMask(id, snapshot) ||
              _hasNonIdentityClipRetime(id, snapshot)) {
            throw _nestSnapshotEffectUnsupported;
          }
        } else {
          if (historical) {
            final masks = adj.masks;
            if (masks != null && masks.entries.isNotEmpty) {
              throw _nestSnapshotEffectUnsupported;
            }
            if (_hasNonIdentityClipMotionMask(id, snapshot) ||
                _hasNonIdentityClipRetime(id, snapshot)) {
              throw _nestSnapshotEffectUnsupported;
            }
          } else if (_hasNonIdentityClipRetime(id, snapshot)) {
            throw _nestSnapshotEffectUnsupported;
          }
          Map<String, dynamic>? rootClip;
          final items = videoTracks[j]['items'];
          if (items is List) {
            for (final item in items) {
              if (item is Map && item['id'] == id) {
                rootClip = item is Map<String, dynamic>
                    ? item
                    : Map<String, dynamic>.from(item);
                break;
              }
            }
          }
          if (rootClip == null) throw _nestSnapshotEffectUnsupported;
          final range = rootClip['timelineRange'] as Map;
          final clipStart = Q.fromJson(
            Map<String, dynamic>.from(range['start'] as Map),
          );
          var localTime = time - clipStart;
          if (_secondsFromQ(localTime) < 0.0) localTime = Q.of(0);
          final transform2d = _compoundContainerTransform(
            docJson,
            rootClip,
            localTime,
          );
          if (historical) {
            if (transform2d != null) throw _nestSnapshotEffectUnsupported;
          } else {
            final coverage = _adjustmentCoverageInputs(
              clipId: id,
              adjSpec: adj,
              localTimeSec: _secondsFromQ(localTime),
              transform2d: transform2d,
              snapshot: snapshot,
            );
            rootAdjustmentCoverage?[id] = coverage;
          }
        }
        // Validate the adjustment grade LUT before any sampling.
        final gradeSpec = _effectiveClipColorGradeSpec(
          id,
          snapshot,
          adjustmentSpec: adj,
        );
        if (gradeSpec != null && !gradeSpec.isIdentity) {
          applyClipColorGradeToRgba8(Uint8List(4), gradeSpec);
        }
      }
    }
    return (active: active, transitioning: transitioning);
  }

  /// Multi-track unified pre-check, run before any track is sampled.
  Map<int, _CompoundGradePlan> _precheckCompoundGradesMultiTrack({
    required Map<String, dynamic> docJson,
    required List<Map<String, dynamic>> videoTracks,
    required FrameRate fps,
    required Q time,
    required NormalizedTimelineSnapshot snapshot,
    Map<String, _AdjustmentCoverageInputs>? rootAdjustmentCoverage,
  }) {
    final plans = <int, _CompoundGradePlan>{};
    for (var i = 0; i < videoTracks.length; i++) {
      final singleJson = _compoundSingleTrackJson(docJson, videoTracks[i]);
      final graph = _compoundGraphFor(singleJson);
      final layers = graph.sampleLayersAt(time);
      if (!layers.any((l) => l.isNestedResolved)) continue;
      _refuseRootNestedSequenceClipIfRetimed(singleJson, fps, time, snapshot);
      final above = _compoundRootAdjustmentAbove(
        docJson: docJson,
        videoTracks: videoTracks,
        trackIndex: i,
        time: time,
        snapshot: snapshot,
        lowerLayers: layers,
        rootAdjustmentCoverage: rootAdjustmentCoverage,
      );
      final plan = _admitCompoundGradeTrack(
        layers: layers,
        point: graph.sampleFrame(time),
        docJson: docJson,
        fps: fps,
        time: time,
        snapshot: snapshot,
        rootAdjustmentAbove: above.active,
        rootAdjustmentTransitionAbove: above.transitioning && above.active,
      );
      _refuseNestedSnapshotEffects(
        layers,
        snapshot,
        allowedInnerAdjustmentIds: _admittedInnerAdjustmentIds(plan),
        allowedMotionMaskIds: _admittedCompoundMotionMaskIds(plan),
        allowedAdjustmentCoverageIds: _admittedAdjustmentCoverageIds(plan),
      );
      if (plan != null) {
        if (previewLayerDocumentAt == null) {
          throw const StudioException('CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
        }
        plans[i] = plan;
      }
    }
    return plans;
  }

  static void _refuseNestedSnapshotEffects(
    List<TimelineVideoPoint> layers,
    NormalizedTimelineSnapshot snapshot, {
    Set<String> allowedInnerAdjustmentIds = const <String>{},
    Set<String> allowedMotionMaskIds = const <String>{},
    Set<String> allowedAdjustmentCoverageIds = const <String>{},
  }) {
    for (final layer in layers) {
      if (!layer.isNestedResolved) continue;
      final ids = layer.pathClipIds.isNotEmpty
          ? layer.pathClipIds
          : <String>[layer.clipId];
      for (final id in ids) {
        final allowAdj = allowedInnerAdjustmentIds.contains(id);
        final allowMask = allowedMotionMaskIds.contains(id) ||
            allowedAdjustmentCoverageIds.contains(id);
        if ((!allowMask && _hasNonIdentityClipMotionMask(id, snapshot)) ||
            (!allowAdj && _hasNonIdentityClipAdjustmentLayer(id, snapshot)) ||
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
    final rootAdjustmentCoverage = <String, _AdjustmentCoverageInputs>{};
    final compoundPlans = _precheckCompoundGradesMultiTrack(
      docJson: docJson,
      videoTracks: videoTracks,
      fps: fps,
      time: time,
      snapshot: input.snapshot,
      rootAdjustmentCoverage: rootAdjustmentCoverage,
    );
    _precheckUpperAdjustmentGeometricTransitions(
      docJson: docJson,
      videoTracks: videoTracks,
      time: time,
      snapshot: input.snapshot,
      snapshotBytes: snapshotBytes,
    );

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
      _refuseNestedSnapshotEffects(
        pointLayers,
        input.snapshot,
        allowedInnerAdjustmentIds: _admittedInnerAdjustmentIds(
          compoundPlans[trackIndex],
        ),
        allowedMotionMaskIds: _admittedCompoundMotionMaskIds(
          compoundPlans[trackIndex],
        ),
        allowedAdjustmentCoverageIds: _admittedAdjustmentCoverageIds(compoundPlans[trackIndex]),
      );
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
        _transitionHasNonIdentityRetime(point, input.snapshot);
      }
      final upperTransitionAdmitted =
          upperTrackDissolveAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isCrossDissolve: isCrossDissolve,
          ) ||
          upperTrackWipeAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isWipeTransition: isWipeTransitionPoint(point),
          ) ||
          upperTrackPushAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isPushTransition: isPushTransitionPoint(point),
          ) ||
          upperTrackSlideAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isSlideTransition: isSlideTransitionPoint(point),
          ) ||
          upperTrackDipToColorAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isDipToColorTransition: isDipToColorTransitionPoint(point),
          ) ||
          upperTrackIrisWipeAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isIrisWipeTransition: isIrisWipeTransitionPoint(point),
          ) ||
          upperTrackClockWipeAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isClockWipeTransition: isClockWipeTransitionPoint(point),
          ) ||
          upperTrackLumaWipeAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isLumaWipeTransition: isLumaWipeTransitionPoint(point),
          ) ||
          upperTrackZoomAdmitted(
            visibleVideoTracks: videoTracks,
            trackId: trackId,
            isZoomTransition: isZoomTransitionPoint(point),
          );
      if (upperTransitionAdmitted) {
        if (!point.isNestedResolved && !point.secondary!.isNestedResolved) {
          final leftAdj = _clipAdjustmentLayerSpec(
            point.clipId,
            input.snapshot,
          );
          final rightAdj = _clipAdjustmentLayerSpec(
            point.secondary!.clipId,
            input.snapshot,
          );
          final leftEnabled = leftAdj != null && leftAdj.enabled;
          final rightEnabled = rightAdj != null && rightAdj.enabled;
          if (leftEnabled || rightEnabled) {
            if (isPushTransitionPoint(point) ||
                isSlideTransitionPoint(point) ||
                isZoomTransitionPoint(point)) {
              if (!(leftEnabled && rightEnabled)) {
                throw _upperAdjustmentGeoUnsupported;
              }
              _refuseUpperAdjustmentGeometricTransform2d(
                docJson,
                point.clipId,
                time,
              );
              _refuseUpperAdjustmentGeometricTransform2d(
                docJson,
                point.secondary!.clipId,
                time,
              );
              final belowRgba = layers.isEmpty
                  ? opaqueProgramBackgroundRgba(width, height, stackBackground)
                  : await composeCurrentStack(layers);
              final composed = _composeUpperAdjustmentGeometricTransitionLayer(
                outerDocJson: docJson,
                point: point,
                leftAdj: leftAdj,
                rightAdj: rightAdj,
                belowRgba: belowRgba,
                time: time,
                width: width,
                height: height,
                snapshot: input.snapshot,
              );
              layers
                ..clear()
                ..add((rgba: composed, opacityQ16: 65536));
              continue;
            }
            final belowRgba = layers.isEmpty
                ? opaqueProgramBackgroundRgba(width, height, stackBackground)
                : await composeCurrentStack(layers);
            final composed = await _composeUpperAdjustmentTransitionLayer(
              singleTrackJson: singleJson,
              outerDocJson: docJson,
              point: point,
              leftAdj: leftAdj,
              rightAdj: rightAdj,
              belowRgba: belowRgba,
              composeCurrentStack: composeCurrentStack,
              fps: fps,
              time: time,
              width: width,
              height: height,
              snapshot: input.snapshot,
            );
            layers
              ..clear()
              ..add((rgba: composed, opacityQ16: 65536));
            continue;
          }
        }
        final composed = await _composeIsolatedTransitionCoverageLayer(
          singleTrackJson: singleJson,
          outerDocJson: docJson,
          point: point,
          fps: fps,
          time: time,
          width: width,
          height: height,
          snapshot: input.snapshot,
          mode: _IsolatedTransitionMode.upperCoverage,
        );
        layers.add((rgba: composed, opacityQ16: point.opacityQ16));
        continue;
      }
      if (point.secondary != null) {
        if (!point.isNestedResolved && !point.secondary!.isNestedResolved) {
          final hasColorGrade = _transitionHasNonIdentityColorGrade(
            point,
            input.snapshot,
          );
          final hasMotionMask = _transitionHasNonIdentityMotionMask(
            point,
            input.snapshot,
          );
          final hasAdjustmentLayer = _transitionHasNonIdentityAdjustmentLayer(
            point,
            input.snapshot,
          );
          final hasRetime = _transitionHasNonIdentityRetime(
            point,
            input.snapshot,
          );
          if (hasColorGrade ||
              hasMotionMask ||
              hasAdjustmentLayer ||
              hasRetime) {
            final composed = await _composeIsolatedTransitionCoverageLayer(
              singleTrackJson: singleJson,
              outerDocJson: docJson,
              point: point,
              fps: fps,
              time: time,
              width: width,
              height: height,
              snapshot: input.snapshot,
              mode: _IsolatedTransitionMode.baseOpaqueBlackEdges,
            );
            layers.add((rgba: composed, opacityQ16: point.opacityQ16));
            continue;
          }
        }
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
          final coverageInputs = rootAdjustmentCoverage[point.clipId];
          final coverage = coverageInputs == null
              ? null
              : _buildAdjustmentCoverage(coverageInputs, width, height);
          final adjustedRgba = _applyUpperAdjustmentLayerStackRgba(
            belowRgba: belowRgba,
            width: width,
            height: height,
            clipId: point.clipId,
            docJson: docJson,
            time: time,
            snapshot: input.snapshot,
            adjSpec: adjSpec,
            layerOpacity: point.opacityQ16 / 65536.0,
            coverageOverride: coverage,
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
      final compoundPlan = compoundPlans[trackIndex];
      if (compoundPlan != null && compoundPlan.innerBackgroundRgba8 != null) {
        // Opaque inner background path: inner gaps skip sampling entirely;
        // grading and canvas fitting happen inside, exactly once.
        final innerRgba = await _renderInnerCompositedCompound(
          plan: compoundPlan,
          sampleDoc: previewDoc,
          time: time,
          outputWidth: width,
          outputHeight: height,
          snapshot: input.snapshot,
        );
        layers.add((
          rgba: innerRgba,
          opacityQ16: compoundPlan.outerOpacityQ16,
        ));
        continue;
      }
      final preview = await runWithClipRetimeSourceOverride(
        multiRetimeOverrides,
        () => compoundPlan != null
            ? previewLayerDocumentAt!(previewDoc, time)
            : sampleLayer(previewDoc, time),
      );
      var tw = preview.width;
      var th = preview.height;
      var rgba = Uint8List.fromList(preview.rgba);
      var effectiveOpacityQ16 =
          point.isNestedResolved ? 65536 : point.opacityQ16;
      if (compoundPlan != null) {
        rgba = _gradeCompoundPathRgba(rgba, compoundPlan, input.snapshot);
        final contentLayers = pointLayers
            .where((l) => l.isNestedResolved && !l.isBackground)
            .toList();
        effectiveOpacityQ16 = contentLayers.isNotEmpty
            ? contentLayers.single.opacityQ16
            : point.opacityQ16;
      }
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
      if (compoundPlan != null && (tw != width || th != height)) {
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
      } else if (point.assetId != null) {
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
