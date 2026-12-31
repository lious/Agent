import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart' hide FrameRate;
import 'package:studio_sdk/preview_cache.dart' show SourcePreviewFrame;
import 'package:studio_sdk/clip_retime_source_override.dart'
    show resolveClipRetimeSourceTime;
import 'package:studio_sdk/s1_native_cpu_frame_source.dart'
    show
        ClipAdjustmentLayerException,
        ClipAdjustmentLayerSpec,
        ClipColorGradeSpec,
        ClipMotionMaskException,
        ClipMotionMaskSpec,
        ClipRetimeException,
        ClipRetimeSpec,
        S1NativeCpuFrameSource;
import 'package:studio_web_media/studio_web_media.dart';

import 'export_media_snapshot_web.dart';

final _wasmNamespace = Namespace('studio_web', 'local', 'wasm');

/// Wait until index.html finished `bootstrapStudioMediaWasmHost`.
Future<bool> ensureStudioMediaWasmHostReady() async {
  final ready = globalContext.getProperty('__studioMediaWasmReady'.toJS);
  if (ready != null) {
    try {
      await (ready as JSPromise).toDart;
    } catch (_) {
      /* fall through */
    }
  }
  return WasmStudioMedia.isHostInstalled;
}

/// Resolve workbench media-bin URI for an asset id (with/without `asset-` prefix).
typedef PreviewAssetUriResolver = String? Function(String assetId);

/// Build S1 compositor whose native frames come from the SAME wasm
/// `studio_media.cpp` (`sm_preview`), not WebCodecs / ffmpeg.wasm.
S1ProgramCompositor? tryCreateWasmProgramCompositor({
  required int canvasWidth,
  required int canvasHeight,
  required ProjectDocument Function() liveDocument,
  required PreviewAssetUriResolver resolveAssetUri,
  Namespace? namespace,
}) {
  if (!WasmStudioMedia.isHostInstalled) return null;
  final ns = namespace ?? _wasmNamespace;
  return S1ProgramCompositor(
    canvasWidth: canvasWidth,
    canvasHeight: canvasHeight,
    nativeFrameSource: (input) {
      final source = S1NativeCpuFrameSource(
        liveDocument: liveDocument,
        previewDocumentAt: (document, time) => wasmPreviewDocumentAt(
          document: document,
          time: time,
          resolveAssetUri: resolveAssetUri,
          namespace: ns,
        ),
      );
      return source(input);
    },
  );
}

/// Timeline sample → MEMFS mount → `WasmStudioMedia.preview` (sm_preview).
Future<SourcePreviewFrame> wasmPreviewDocumentAt({
  required ProjectDocument document,
  required Q time,
  required PreviewAssetUriResolver resolveAssetUri,
  required Namespace namespace,
}) async {
  final json = Map<String, dynamic>.from(document.toJson());
  final hadCaptions = (json['captions'] as List?)?.isNotEmpty ?? false;
  final graph = TimelineVideoGraph(
    document,
    allowSourceCanvasMismatch: true,
    ignoreCaptionsForSampling: hadCaptions,
  );
  final layers = graph.sampleLayersAt(time);
  if (layers.isEmpty) {
    final rgba = Uint8List(graph.previewWidth * graph.previewHeight * 4);
    for (var i = 3; i < rgba.length; i += 4) {
      rgba[i] = 255;
    }
    return SourcePreviewFrame({
      'width': graph.previewWidth,
      'height': graph.previewHeight,
      'rgba': rgba,
      'pts': '0',
      'startPts': '0',
      'timeBase': Q.of(1).toJson(),
      'packetsRead': 0,
    });
  }
  if (layers.length > 1) {
    throw const StudioException(
      'UNSUPPORTED_EDIT_TECHNIQUE',
      'WEB_WASM_PREVIEW_NEST_MULTILAYER_UNSUPPORTED',
    );
  }
  final point = layers.single;
  if (point.isBackground) {
    if (point.transform2d != null) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'WEB_WASM_PREVIEW_NEST_BACKGROUND_TRANSFORM_UNSUPPORTED',
      );
    }
    final bg8 =
        parseOpaqueSequenceBackgroundRgba(point.backgroundRGBA) ??
        const [0, 0, 0, 255];
    final op = point.opacityQ16;
    final r = (bg8[0] * op + 32768) >> 16;
    final g = (bg8[1] * op + 32768) >> 16;
    final b = (bg8[2] * op + 32768) >> 16;
    final rgba = Uint8List(graph.previewWidth * graph.previewHeight * 4);
    for (var i = 0; i < rgba.length; i += 4) {
      rgba[i] = r;
      rgba[i + 1] = g;
      rgba[i + 2] = b;
      rgba[i + 3] = 255;
    }
    return SourcePreviewFrame({
      'width': graph.previewWidth,
      'height': graph.previewHeight,
      'rgba': rgba,
      'pts': '0',
      'startPts': '0',
      'timeBase': Q.of(1).toJson(),
      'packetsRead': 0,
    });
  }
  final assetId = point.assetId!;
  final uri = resolveAssetUri(assetId);
  if (uri == null || uri.isEmpty) {
    throw const StudioException('WEB_WASM_MEDIA_URI_MISSING');
  }
  final bytes = webExportByteSnapshotStore.mediaBytes(uri);
  if (bytes == null) {
    throw const StudioException('WEB_WASM_MEDIA_BYTES_MISSING');
  }
  final virt = _virtualPathForUri(uri);
  WasmStudioMedia.mountBytes(virt, bytes);
  Map<String, dynamic>? secondaryRecipe;
  final secondary = point.secondary;
  if (secondary != null && !secondary.isGap) {
    final otherId = secondary.assetId!;
    final otherUri = resolveAssetUri(otherId);
    if (otherUri == null) {
      throw const StudioException('WEB_WASM_MEDIA_URI_MISSING');
    }
    final otherBytes = webExportByteSnapshotStore.mediaBytes(otherUri);
    if (otherBytes == null) {
      throw const StudioException('WEB_WASM_MEDIA_BYTES_MISSING');
    }
    final otherVirt = _virtualPathForUri(otherUri);
    WasmStudioMedia.mountBytes(otherVirt, otherBytes);
    secondaryRecipe = {
      'path': otherVirt,
      'time': secondary.sourceTime.toJson(),
      'indexed': true,
      'opacityQ16': secondary.opacityQ16,
      if (secondary.transform2d != null) 'transform2d': secondary.transform2d,
      if (secondary.rasterEffects != null)
        'rasterEffects': secondary.rasterEffects,
    };
  }
  final media = WasmStudioMedia.create(namespace);
  try {
    final hasNonDissolve =
        point.lumaWipe != null ||
        point.push != null ||
        point.slide != null ||
        point.wipe != null ||
        point.dipToColor != null ||
        point.irisWipe != null ||
        point.clockWipe != null ||
        point.zoom != null;
    final recipe = <String, dynamic>{
      'path': virt,
      'time': resolveClipRetimeSourceTime(
        point.clipId,
        point.sourceTime,
      ).toJson(),
      'indexed': true,
      if (point.opacityQ16 != 65536) 'opacityQ16': point.opacityQ16,
      if (point.transform2d != null) 'transform2d': point.transform2d,
      if (point.rasterEffects != null) 'rasterEffects': point.rasterEffects,
      'secondary': ?secondaryRecipe,
      if (secondaryRecipe != null && !hasNonDissolve)
        'mixQ16': point.mixQ16,
      'lumaWipe': ?point.lumaWipe?.toRecipe(),
      'push': ?point.push?.toRecipe(),
      'slide': ?point.slide?.toRecipe(),
      'wipe': ?point.wipe?.toRecipe(),
      'dipToColor': ?point.dipToColor?.toRecipe(),
      'irisWipe': ?point.irisWipe?.toRecipe(),
      'clockWipe': ?point.clockWipe?.toRecipe(),
      'zoom': ?point.zoom?.toRecipe(),
    };
    final value = media.preview(recipe);
    return SourcePreviewFrame(value);
  } finally {
    media.close();
  }
}

const int _maxWebExportRasterSplitSubSegmentsPerSegment = 32;
const int _maxWebExportRasterSplitTotalSubSegments = 64;
const int _maxWebExportRecipeUtf8Bytes = 4 * 1024 * 1024;

bool _supportsNativeLinearRasterKeyframes(WasmStudioMedia media) {
  try {
    final raw = media.capabilities;
    final caps = raw['value'] is Map ? raw['value'] as Map : raw;
    return caps['linearRasterKeyframesV1'] == true;
  } catch (_) {
    return false;
  }
}

const List<String> _webExportTransitionProgressFields = [
  'mixFramesQ16',
  'lumaWipe',
  'push',
  'slide',
  'wipe',
  'dipToColor',
  'irisWipe',
  'clockWipe',
  'zoom',
];

bool _isWebExportTransitionSegment(Map<String, dynamic> seg) =>
    seg.containsKey('secondary') ||
    _webExportTransitionProgressFields.any(seg.containsKey);

/// Recursive field equality for rasterEffects maps (null == absent effect).
bool _webExportRasterEffectsEqual(Object? a, Object? b) {
  if (a == null || b == null) return a == null && b == null;
  if (a is! Map || b is! Map) return false;
  if (a.length != b.length) return false;
  for (final key in a.keys) {
    if (!b.containsKey(key)) return false;
    final av = a[key];
    final bv = b[key];
    if (av is Map && bv is Map) {
      if (av.length != bv.length) return false;
      for (final inner in av.keys) {
        if (!bv.containsKey(inner) || av[inner] != bv[inner]) return false;
      }
    } else if (av is Map || bv is Map || av != bv) {
      return false;
    }
  }
  return true;
}

Map<String, dynamic> _withWebExportRasterEffects(
  Map<String, dynamic> source,
  Object? raster,
) {
  final copy = Map<String, dynamic>.from(source);
  if (raster == null) {
    copy.remove('rasterEffects');
  } else {
    copy['rasterEffects'] = raster;
  }
  return copy;
}

/// Group B #1 PEC: expand compiled Web export segments so keyframed crop /
/// colorBasic follow the per-frame preview sampling instead of freezing the
/// segment's first-frame rasterEffects. Runs after single-segment padding and
/// the gap / duration checks, before the monitor compose and export host.
List<Map<String, dynamic>> _splitWebExportRasterKeyframeSegments({
  required TimelineVideoGraph graph,
  required Map<String, dynamic> json,
  required List<Map<String, dynamic>> clips,
  required List<Map<String, dynamic>> segments,
  required List<int> compiledFrameCounts,
  required int fpsNum,
  required int fpsDen,
  bool supportsRasterEffectsFrames = false,
}) {
  final animated = clips.any(
    (clip) => clip['enabled'] != false && clipHasAnimatedRaster(json, clip),
  );
  if (!animated) return segments;

  final seqRate = (json['sequences'] as List).first as Map;
  final rate = seqRate['frameRate'] as Map;
  final sequenceRate = FrameRate(
    (rate['n'] as num).toInt(),
    (rate['d'] as num).toInt(),
  );
  final outputRate = FrameRate(fpsNum, fpsDen);

  final out = <Map<String, dynamic>>[];
  var splitTotal = 0;

  for (var s = 0; s < segments.length; s++) {
    final seg = segments[s];
    final start = seg['startFrame'] as int;
    final count = seg['frameCount'] as int;
    final original = s < compiledFrameCounts.length
        ? compiledFrameCounts[s]
        : count;
    final sampledCount = original < count ? original : count;

    if (_isWebExportTransitionSegment(seg)) {
      Object? primary;
      Object? secondaryRaster;
      String? primaryClip;
      String? secondaryClip;
      var primaryVaries = false;
      var secondaryVaries = false;
      final primaryValues = <Object?>[];
      final secondaryValues = <Object?>[];
      for (var f = 0; f < sampledCount; f++) {
        final layers = graph.sampleLayersAt(
          sequenceRate.frameTime(BigInt.from(start + f)),
        );
        if (layers.length != 1 ||
            layers.first.isBackground ||
            layers.first.secondary == null) {
          throw StudioException(
            'DISSOLVE_RECIPE_FIELDS',
            'transition segment at frame $start sampled a non-transition layer at frame ${start + f}',
          );
        }
        final point = layers.first;
        final sec = point.secondary!;
        primaryValues.add(point.rasterEffects);
        secondaryValues.add(sec.rasterEffects);
        if (f == 0) {
          primary = point.rasterEffects;
          secondaryRaster = sec.rasterEffects;
          primaryClip = point.clipId;
          secondaryClip = sec.clipId;
          continue;
        }
        if (point.clipId != primaryClip || sec.clipId != secondaryClip) {
          throw StudioException(
            'DISSOLVE_RECIPE_FIELDS',
            'transition segment at frame $start changed clips at frame ${start + f}',
          );
        }
        if (!_webExportRasterEffectsEqual(point.rasterEffects, primary)) {
          primaryVaries = true;
        }
        if (!_webExportRasterEffectsEqual(sec.rasterEffects, secondaryRaster)) {
          secondaryVaries = true;
        }
      }
      if ((primaryVaries || secondaryVaries) &&
          !supportsRasterEffectsFrames) {
        final side = primaryVaries && secondaryVaries
            ? 'primary and secondary'
            : primaryVaries
            ? 'primary'
            : 'secondary';
        throw StudioException(
          'WEB_EXPORT_TRANSITION_RASTER_KEYFRAMES_UNSUPPORTED',
          'raster keyframes vary on the $side side inside transition frames [$start, ${start + count})',
        );
      }
      if (sampledCount == 0) {
        out.add(seg);
        continue;
      }
      if (supportsRasterEffectsFrames && (primaryVaries || secondaryVaries)) {
        // PEC 3-b: capable host carries per-frame raster schedules on each
        // transition leg. Padded tail frames hold the last sampled value.
        while (primaryValues.length < count) {
          primaryValues.add(primaryValues.last);
          secondaryValues.add(secondaryValues.last);
        }
        final copy = Map<String, dynamic>.from(seg);
        if (primaryVaries) {
          copy.remove('rasterEffects');
          copy['rasterEffectsFrames'] = List<Object?>.of(primaryValues);
        } else if (!_webExportRasterEffectsEqual(
          primary,
          seg['rasterEffects'],
        )) {
          if (primary == null) {
            copy.remove('rasterEffects');
          } else {
            copy['rasterEffects'] = primary;
          }
        }
        final rawSecondary = seg['secondary'];
        if (rawSecondary is Map) {
          final secCopy = Map<String, dynamic>.from(rawSecondary);
          if (secondaryVaries) {
            secCopy.remove('rasterEffects');
            secCopy['rasterEffectsFrames'] = List<Object?>.of(secondaryValues);
            copy['secondary'] = secCopy;
          } else if (!_webExportRasterEffectsEqual(
            secondaryRaster,
            rawSecondary['rasterEffects'],
          )) {
            copy['secondary'] = _withWebExportRasterEffects(
              secCopy,
              secondaryRaster,
            );
          }
        }
        out.add(copy);
        continue;
      }
      final primarySame = _webExportRasterEffectsEqual(
        primary,
        seg['rasterEffects'],
      );
      final rawSecondary = seg['secondary'];
      final secondarySame =
          rawSecondary is! Map ||
          _webExportRasterEffectsEqual(
            secondaryRaster,
            rawSecondary['rasterEffects'],
          );
      if (primarySame && secondarySame) {
        out.add(seg);
        continue;
      }
      final copy = primarySame
          ? Map<String, dynamic>.from(seg)
          : _withWebExportRasterEffects(seg, primary);
      if (!secondarySame) {
        copy['secondary'] = _withWebExportRasterEffects(
          Map<String, dynamic>.from(rawSecondary),
          secondaryRaster,
        );
      }
      out.add(copy);
      continue;
    }

    // Normal segment: sample each original frame, reuse the last original
    // sample for padded frames, and coalesce consecutive equal values.
    final values = <Object?>[];
    String? clipId;
    Object? lastOriginal;
    for (var f = 0; f < count; f++) {
      if (f >= sampledCount && sampledCount > 0) {
        values.add(lastOriginal);
        continue;
      }
      final layers = graph.sampleLayersAt(
        sequenceRate.frameTime(BigInt.from(start + f)),
      );
      if (layers.length != 1 ||
          layers.first.isBackground ||
          layers.first.isGap ||
          layers.first.secondary != null) {
        throw StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'WEB_EXPORT_RASTER_KEYFRAMES_SAMPLE_MISMATCH at frame ${start + f}',
        );
      }
      final point = layers.first;
      if (clipId != null && point.clipId != clipId) {
        throw StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'WEB_EXPORT_RASTER_KEYFRAMES_SAMPLE_MISMATCH at frame ${start + f}',
        );
      }
      clipId = point.clipId;
      lastOriginal = point.rasterEffects;
      values.add(lastOriginal);
    }

    final runs = <List<int>>[]; // [a, b)
    for (var f = 0; f < values.length; f++) {
      if (runs.isNotEmpty &&
          _webExportRasterEffectsEqual(values[f], values[runs.last[0]])) {
        runs.last[1] = f + 1;
      } else {
        runs.add([f, f + 1]);
      }
    }

    if (runs.length <= 1) {
      if (runs.isEmpty ||
          _webExportRasterEffectsEqual(values[0], seg['rasterEffects'])) {
        out.add(seg);
      } else {
        out.add(_withWebExportRasterEffects(seg, values[0]));
      }
      continue;
    }

    if (supportsRasterEffectsFrames) {
      final copy = Map<String, dynamic>.from(seg);
      copy.remove('rasterEffects');
      copy['rasterEffectsFrames'] = values;
      out.add(copy);
      continue;
    }

    if (runs.length > _maxWebExportRasterSplitSubSegmentsPerSegment) {
      throw StudioException(
        'WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED',
        'segment at frame $start splits into ${runs.length} raster sub-segments (limit $_maxWebExportRasterSplitSubSegmentsPerSegment)',
      );
    }
    splitTotal += runs.length;
    if (splitTotal > _maxWebExportRasterSplitTotalSubSegments) {
      throw StudioException(
        'WEB_EXPORT_RASTER_KEYFRAMES_DENSE_UNSUPPORTED',
        'raster keyframe splits total $splitTotal sub-segments (limit $_maxWebExportRasterSplitTotalSubSegments)',
      );
    }

    for (final run in runs) {
      final a = run[0];
      final b = run[1];
      final sub = _withWebExportRasterEffects(seg, values[a]);
      sub['startFrame'] = start + a;
      sub['frameCount'] = b - a;
      if (a > 0 && seg['sourceStart'] != null) {
        sub['sourceStart'] =
            (Q.fromJson(seg['sourceStart']) +
                    outputRate.frameTime(BigInt.from(a)))
                .toJson();
      }
      for (final key in const ['opacityFramesQ16', 'transformFrames']) {
        final arr = seg[key];
        if (arr is List) {
          sub[key] = arr.sublist(a, b > arr.length ? arr.length : b);
        }
      }
      out.add(sub);
    }
  }

  if (out.length > 10000) {
    throw StudioException(
      'SEGMENT_LIMIT',
      'raster keyframe split produced ${out.length} segments (limit 10000)',
    );
  }
  return out;
}

/// Exposes the export splitter to tests that need to exercise the segment
/// limit with precompiled segments.
const splitWebExportRasterKeyframeSegmentsForTesting =
    _splitWebExportRasterKeyframeSegments;

/// Register wasm `sm_export` encode path for Web (replaces IO stub refusal).
///
/// Gaps (honest refuse, same codes as product where possible):
/// - Multiple video tracks → [S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED]
/// - Piecewise/curve retime on a clip → [UNSUPPORTED_EDIT_TECHNIQUE] via RetimeMap
/// - Missing media bytes / URI → [WEB_WASM_MEDIA_*]
/// - Enabled speed curves → [WEB_WASM_EXPORT_RETIME_NOT_MAPPED]
/// - Hidden single video track → [WEB_WASM_EXPORT_HIDDEN_VIDEO_TRACK_UNSUPPORTED]
///
/// Single-track native transitions, document opacity, transforms and raster
/// effects are compiled by [TimelineVideoGraph.compileDissolves]; disabled
/// clips are omitted. Gaps left by disabled clips are refused.
void registerWasmEncodeS1Override({
  required PreviewAssetUriResolver resolveAssetUri,
  Namespace? namespace,
}) {
  final ns = namespace ?? _wasmNamespace;
  encodeS1ProgramFrameSequenceOverride =
      ({
        required S1ProgramCompositor compositor,
        required NormalizedTimelineSnapshot snapshot,
        required int frameCount,
        required String outputPath,
        required int fpsNum,
        required int fpsDen,
        ProgramLimiterChoice limiterChoice = const ProgramLimiterChoice(
          enabled: false,
        ),
        ProductShellProgramAudioPlan? programAudioPlan,
        String? programAudioPcmPath,
        int? programAudioSampleCount,
        ExportOutputSelection outputSelection =
            const ExportOutputSelection.raw(),
        ExportPreset preset = ExportPreset.h264,
        bool includeProgramFramesForCompare = false,
        List<int> captureFrames = const [],
      }) async {
    if (!WasmStudioMedia.isHostInstalled) {
      throw const StudioException('S1_OFFLINE_ENCODE_REQUIRES_IO');
    }
    if (compositor.nativeFrameSource == null) {
      throw const StudioException('S1_NATIVE_COMPOSE_REQUIRED');
    }
    final fixed = snapshot.fixedProjectJson;
    if (fixed == null) {
      throw const StudioException('EXPORT_CLONE_REQUIRED');
    }
    final clipColorGrades = snapshot.clipColorGradesByClipId;
    if (clipColorGrades != null) {
      for (final raw in clipColorGrades.values) {
        if (!ClipColorGradeSpec.fromProfessionalClipConfig(raw).isIdentity) {
          throw const StudioException('CLIP_COLOR_GRADE_WEB_EXPORT_UNSUPPORTED');
        }
      }
    }
    final clipMotionMasks = snapshot.clipMotionMasksByClipId;
    if (clipMotionMasks != null) {
      for (final raw in clipMotionMasks.values) {
        final ClipMotionMaskSpec spec;
        try {
          spec = ClipMotionMaskSpec.fromProfessionalClipConfig(raw);
        } on ClipMotionMaskException catch (error) {
          throw StudioException(error.code);
        }
        if (!spec.isIdentity) {
          throw const StudioException(
            'CLIP_MOTION_MASK_WEB_EXPORT_UNSUPPORTED',
          );
        }
      }
    }
    final clipAdjustmentLayers = snapshot.clipAdjustmentLayersByClipId;
    if (clipAdjustmentLayers != null) {
      for (final raw in clipAdjustmentLayers.values) {
        final ClipAdjustmentLayerSpec spec;
        try {
          spec = ClipAdjustmentLayerSpec.fromProfessionalClipConfig(raw);
        } on ClipAdjustmentLayerException catch (error) {
          throw StudioException(error.code);
        }
        if (!spec.isIdentity) {
          throw const StudioException(
            'CLIP_ADJUSTMENT_LAYER_WEB_EXPORT_UNSUPPORTED',
          );
        }
      }
    }
    final clipRetime = snapshot.clipRetimeByClipId;
    if (clipRetime != null) {
      for (final raw in clipRetime.values) {
        final ClipRetimeSpec spec;
        try {
          spec = ClipRetimeSpec.fromProfessionalClipConfig(raw);
        } on ClipRetimeException catch (error) {
          throw StudioException(error.code);
        }
        if (!spec.isIdentity) {
          throw const StudioException('CLIP_RETIME_WEB_EXPORT_UNSUPPORTED');
        }
      }
    }
    if (snapshot.burnCaptions && snapshot.captionEntries.isNotEmpty) {
      throw const StudioException('CAPTION_BURN_WEB_EXPORT_UNSUPPORTED');
    }
    final doc = ProjectDocument.fromJson(Map<String, dynamic>.from(fixed));
    final json = Map<String, dynamic>.from(doc.toJson());
    final tracks = videoTracksSortedByOrder(json);
    if (tracks.isEmpty) {
      throw const StudioException('S1_NO_VIDEO_TRACK');
    }
    if (tracks.length != 1) {
      throw const StudioException('S5_MULTI_VIDEO_TRACK_NOT_IMPLEMENTED');
    }
    final items = (tracks.first['items'] as List?) ?? const [];
    final clips = <Map<String, dynamic>>[
      for (final raw in items)
        if (raw is Map && raw['source'] != null)
          Map<String, dynamic>.from(raw),
    ];
    if (clips.isEmpty) {
      throw const StudioException('S1_EMPTY_TRACK');
    }
    // Refuse nested sequence clips before RetimeMap / media URI resolution.
    for (final clip in clips) {
      final src = clip['source'];
      if (src is Map && src['kind'] == 'sequence') {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'WEB_WASM_EXPORT_NEST_UNSUPPORTED',
        );
      }
    }
    // Retime: identity/linear-1x only for sm_export segment recipe.
    // Piecewise/curves refuse (same codes as RetimeMap / product).
    for (final clip in clips) {
      final tm = clip['timeMap'];
      if (tm is! Map) continue;
      final map = RetimeMap.fromClipTimeMap(clip);
      if (map.kind != 'linear' || map.rate != Q.of(1)) {
        throw const StudioException('WEB_WASM_EXPORT_RETIME_NOT_MAPPED');
      }
    }

    final seq0 = json['sequences'][0] as Map;
    if (!visibleVideoTrackIds(
      Map<String, dynamic>.from(seq0),
    ).contains(tracks.first['id'])) {
      throw const StudioException(
        'UNSUPPORTED_EDIT_TECHNIQUE',
        'WEB_WASM_EXPORT_HIDDEN_VIDEO_TRACK_UNSUPPORTED',
      );
    }
    final graph = TimelineVideoGraph(
      doc,
      allowSourceCanvasMismatch: true,
      ignoreCaptionsForSampling: true,
    );
    for (final clip in clips) {
      if (clip['enabled'] != false && speedCurveMapForClip(json, clip) != null) {
        throw const StudioException('WEB_WASM_EXPORT_RETIME_NOT_MAPPED');
      }
    }

    final byClip = <String, Map<String, dynamic>>{};
    for (final clip in clips) {
      if (clip['enabled'] == false) continue;
      final source = Map<String, dynamic>.from(clip['source'] as Map);
      if (source['kind'] != 'asset') continue;
      final assetId = source['id'] as String? ?? '';
      final uri = resolveAssetUri(assetId) ??
          snapshot.mediaBinUriByAssetId?[assetId] ??
          snapshot.mediaBinUriByAssetId?['asset-$assetId'];
      if (uri == null) {
        throw const StudioException('WEB_WASM_MEDIA_URI_MISSING');
      }
      final bytes = webExportByteSnapshotStore.mediaBytes(uri);
      if (bytes == null) {
        throw const StudioException('WEB_WASM_MEDIA_BYTES_MISSING');
      }
      final virtIn = _virtualPathForUri(uri);
      WasmStudioMedia.mountBytes(virtIn, bytes);
      byClip[clip['id'] as String] = {'path': virtIn, 'streamIndex': 0};
    }
    final segments = graph.compileDissolves(byClip);
    if (segments.isEmpty) {
      throw const StudioException('S1_EMPTY_TRACK');
    }
    // Cover the requested delivery length with a single span when only one
    // clip starts at 0; otherwise keep timeline placement (sm_export forbids gaps
    // between segments — fill by extending last / refusing holes).
    segments.sort(
      (a, b) => (a['startFrame'] as int).compareTo(b['startFrame'] as int),
    );
    var lastEnd = 0;
    for (final seg in segments) {
      final begin = seg['startFrame'] as int;
      final length = seg['frameCount'] as int;
      if (begin < lastEnd) {
        throw const StudioException('SEGMENT_OVERLAP_OR_RANGE');
      }
      if (begin > lastEnd) {
        // Timeline hole: sm_export cannot represent gaps; refuse honestly.
        throw const StudioException('WEB_WASM_EXPORT_TIMELINE_GAP');
      }
      lastEnd = begin + length;
    }
    final compiledFrameCounts = [
      for (final seg in segments) seg['frameCount'] as int,
    ];
    if (lastEnd < frameCount && segments.length == 1) {
      // Single clip shorter than sequence padding — extend encode length only
      // when the clip starts at 0 (common workbench pad-to-ruler case).
      if (segments.first['startFrame'] == 0) {
        segments.first['frameCount'] = frameCount;
        for (final key in const ['opacityFramesQ16', 'transformFrames']) {
          final values = segments.first[key];
          if (values is List && values.isNotEmpty) {
            segments.first[key] = <dynamic>[
              ...values,
              for (var i = values.length; i < frameCount; i++) values.last,
            ];
          }
        }
        lastEnd = frameCount;
      }
    }
    if (lastEnd < frameCount) {
      throw const StudioException('WEB_WASM_EXPORT_DURATION_SHORT');
    }
    const virtOut = '/export/out.mp4';
    WasmStudioMedia.unmountPath(virtOut);
    final media = WasmStudioMedia.create(ns);
    try {
      final supportsRasterFrames = _supportsNativeLinearRasterKeyframes(media);
      final exportSegments = _splitWebExportRasterKeyframeSegments(
        graph: graph,
        json: json,
        clips: clips,
        segments: segments,
        compiledFrameCounts: compiledFrameCounts,
        fpsNum: fpsNum,
        fpsDen: fpsDen,
        supportsRasterEffectsFrames: supportsRasterFrames,
      );

      var ew = outputSelection.customWidth ?? compositor.canvasWidth;
      var eh = outputSelection.customHeight ?? compositor.canvasHeight;
      if (ew.isOdd) ew += 1;
      if (eh.isOdd) eh += 1;
      final captures = captureFrames.isNotEmpty
          ? captureFrames.take(4).toList()
          : <int>[0];
      final recipe = {
        'outputPath': virtOut,
        'width': ew,
        'height': eh,
        'fps': {'n': fpsNum, 'd': fpsDen},
        'frameCount': lastEnd,
        'captureFrames': captures,
        'segments': exportSegments,
      };
      final recipeUtf8Bytes = utf8.encode(jsonEncode(recipe)).length;
      if (recipeUtf8Bytes > _maxWebExportRecipeUtf8Bytes) {
        throw StudioException(
          'RECIPE_LIMIT',
          'web export recipe is $recipeUtf8Bytes UTF-8 bytes (limit $_maxWebExportRecipeUtf8Bytes)',
        );
      }

      // Monitor path: composePixels for delivery frame 0 (same S1 native source).
      final monitor = await compositor.composePixels(
        ProgramCompositorInput(
          snapshot: snapshot,
          deliveryFrameIndex: 0,
          limiterChoice: limiterChoice,
        ),
      );

      final value = media.exportProgram(recipe);
      final mp4 = _readMemfsFile(virtOut);
      final stashKey = outputPath.startsWith('blob:') ||
              outputPath.startsWith('web-export:')
          ? outputPath
          : 'web-export:$outputPath';
      webExportByteSnapshotStore.registerMediaBytes(stashKey, mp4);
      final samples = (value['preEncoderSamples'] as List?) ?? const [];
      var preEncoderMatchMonitor = false;
      if (samples.isNotEmpty) {
        final sample = Map<String, dynamic>.from(samples.first as Map);
        final rgba = sample['rgba'];
        if (rgba is List &&
            rgba.length == monitor.rgba.length &&
            sample['width'] == monitor.width &&
            sample['height'] == monitor.height) {
          preEncoderMatchMonitor = true;
          for (var i = 0; i < rgba.length; i++) {
            if ((rgba[i] as int) != monitor.rgba[i]) {
              preEncoderMatchMonitor = false;
              break;
            }
          }
        }
      }
      return {
        'width': ew,
        'height': eh,
        'frameCount': value['frames'] ?? lastEnd,
        'outputPath': outputPath,
        'container': value['container'] ?? 'mp4',
        'encoder': value['encoder'] ?? 'libx264',
        'videoReencodedAfterCompose': false,
        'stage': 'wasm-sm_export',
        'preEncoderSampleCount': samples.length,
        'wasmMemfsOutputBytes': mp4.length,
        'monitorComposePixelsWidth': monitor.width,
        'monitorComposePixelsHeight': monitor.height,
        'preEncoderMatchMonitorComposePixels': preEncoderMatchMonitor,
        if (includeProgramFramesForCompare)
          'programFramesForCompare': [
            {
              'deliveryFrameIndex': 0,
              'width': monitor.width,
              'height': monitor.height,
              'rgba': monitor.rgba,
            },
          ],
        'encoderNote':
            'S1 wasm sm_export (same studio_media.cpp); monitor composePixels compared',
      };
    } finally {
      media.close();
    }
  };
}


String _virtualPathForUri(String uri) {
  final digest = sha256.convert(utf8.encode(uri)).toString().substring(0, 16);
  return '/media/$digest.bin';
}

Uint8List _readMemfsFile(String absPath) {
  final host = globalContext['studioMediaWasmHost'];
  if (host == null) {
    throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
  }
  final result = (host as JSObject).callMethod<JSAny?>(
    'readBytes'.toJS,
    absPath.toJS,
  );
  if (result == null) {
    throw const StudioException('WASM_MEMFS_READ_FAILED');
  }
  return Uint8List.fromList((result as JSUint8Array).toDart);
}
