import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Admitted single-video-track graph with scalar/keyframed opacity over black.
/// Multi-video-track stacking for the program compositor lives in
/// [S1NativeCpuFrameSource] (design §4.7); this graph API stays single-track.
/// Selection and source mapping use exact project rationals and half-open ranges.
final class TimelineVideoPoint {
  const TimelineVideoPoint(
    this.clipId,
    this.assetId,
    this.sourceVersion,
    this.sourceTime, [
    this.opacityQ16 = 65536,
    this.transform2d,
    this.secondary,
    this.mixQ16 = 0,
    this.rasterEffects,
    this.lumaWipe,
    this.push,
    this.slide,
    this.wipe,
    this.dipToColor,
    this.irisWipe,
    this.clockWipe,
    this.zoom,
    this.isBackground = false,
    this.backgroundRGBA,
    this.leafLocalTime,
    this.isNestedResolved = false,
    this.pathClipIds = const [],
  ]) : groupStack = const [],
       sourceDocumentJson = null;

  const TimelineVideoPoint.nestedLayer({
    required this.clipId,
    required this.assetId,
    required this.sourceVersion,
    required this.sourceTime,
    this.opacityQ16 = 65536,
    this.transform2d,
    this.rasterEffects,
    this.isBackground = false,
    this.backgroundRGBA,
    this.leafLocalTime,
    this.isNestedResolved = true,
    this.pathClipIds = const [],
    this.groupStack = const [],
    this.sourceDocumentJson,
  }) : secondary = null,
       mixQ16 = 0,
       lumaWipe = null,
       push = null,
       slide = null,
       wipe = null,
       dipToColor = null,
       irisWipe = null,
       clockWipe = null,
       zoom = null;

  final String clipId;
  final String? assetId, sourceVersion;
  final Q sourceTime;
  final int opacityQ16;
  final TimelineVideoPoint? secondary;
  final int mixQ16;
  final Map<String, double>? transform2d;
  final Map<String, Map<String, double>>? rasterEffects;
  final LumaWipeSample? lumaWipe;
  final PushTransitionSample? push;
  final SlideTransitionSample? slide;
  final WipeTransitionSample? wipe;
  final DipToColorTransitionSample? dipToColor;
  final IrisWipeTransitionSample? irisWipe;
  final ClockWipeTransitionSample? clockWipe;
  final ZoomTransitionSample? zoom;
  final bool isBackground;
  final List<double>? backgroundRGBA;
  final Q? leafLocalTime;
  final bool isNestedResolved;
  final List<String> pathClipIds;
  final List<NestedOpacityGroup> groupStack;
  final Map<String, dynamic>? sourceDocumentJson;
  bool get isGap => assetId == null && !isBackground;
}

final class TimelineVideoGraph {
  /// [allowSourceCanvasMismatch] is for compositor program-frame sampling
  /// only (S1NativeCpuFrameSource): a video source whose size differs from
  /// the sequence canvas is placed on the canvas by proportional fit + pad
  /// after decode, the same way image Asset clips already are. Preserved
  /// resource adoption and every other caller keep the default refusal.
  TimelineVideoGraph(
    ProjectDocument project, {
    this.allowSourceCanvasMismatch = false,

    /// Sampling-only: keep caption-bearing docs without drawing captions here.
    /// Callers must redraw via the program compositor (design 3.11 item 5).
    bool ignoreCaptionsForSampling = false,
    this.snapshotBytes,
    this.allowOffscreenGroupOpacity = false,
  }) : snapshotHash = project.hash {
    requireLocalEditingWritable(project);
    final d = project.toJson(), s = d['sequences'][0];
    if (!ignoreCaptionsForSampling && (d['captions'] as List).isNotEmpty) {
      throw const StudioException('CAPTION_RENDER_POLICY_NOT_IMPLEMENTED');
    }
    duration = Q.fromJson(s['duration']);
    // PEC G15: any opaque [r, g, b, 1] canvas background is admitted;
    // transparent (a != 1), out-of-range or non-finite values stay refused.
    final parsedBackground = parseOpaqueSequenceBackgroundRgba(
      s['backgroundRGBA'],
    );
    if (parsedBackground == null) {
      throw const StudioException('TIMELINE_BACKGROUND_UNSUPPORTED');
    }
    backgroundRgba8 = parsedBackground;
    final canvas = s['canvas'];
    if (Q.fromJson(canvas['pixelAspect']) != Q.of(1)) {
      throw const StudioException('TIMELINE_PIXEL_ASPECT_UNSUPPORTED');
    }
    final width = canvas['width'] as int, height = canvas['height'] as int;
    // Design v6 §6.4 S1: program/gap frames use composed canvas size.
    // Monitor display may still proportionally downscale after compose.
    // Design 3.10 / user t552u: spatial limit matches schema canvas max 8192.
    if (width < 1 || height < 1 || width > 8192 || height > 8192) {
      throw const StudioException('FRAME_SIZE_LIMIT');
    }
    previewWidth = width;
    previewHeight = height;
    _document = d;
    _frameRate = FrameRate(s['frameRate']['n'], s['frameRate']['d']);
    final assets = {for (final a in d['assets']) a['id']: a};
    final tracks = (s['tracks'] as List)
        .where((t) => t['kind'] == 'video')
        .toList();
    // S5: this graph is single-video-track only. Multi-track compose/export
    // use encodeS1 stack and skip constructing TimelineVideoGraph. Refuse
    // here before tracks.single StateError.
    admitS5ProgramScope(videoTrackCount: tracks.length, clipRates: const []);
    _videoTrackId = tracks.isEmpty ? null : tracks.single['id'] as String?;
    _items = tracks.isEmpty
        ? []
        : List<Map<String, dynamic>>.from(
            (tracks.single['items'] as List).map(
              (v) => Map<String, dynamic>.from(v as Map),
            ),
          );
    final assetsById = <String, Map>{
      for (final entry in assets.entries)
        entry.key as String: entry.value as Map,
    };
    for (final clip in _items) {
      for (final field in ['start', 'duration']) {
        final t = Q.fromJson(clip['timelineRange'][field]);
        if (_frameRate.quantize(t, Rounding.tiesToEven) != t) {
          throw const StudioException('TIMELINE_FRAME_GRID_UNSUPPORTED');
        }
      }
      if (clip['source'] != null) {
        final source = clip['source'] as Map;
        if (source['kind'] == 'sequence') {
          validateNestedClipForRender(
            _document,
            clip,
            allowSourceCanvasMismatch: allowSourceCanvasMismatch,
            assetsById: assetsById,
            canvas: canvas as Map,
            snapshotBytes: snapshotBytes,
          );
          continue;
        }
        final asset = assets[source['id']];
        // I-008 / s4: image Asset clips use streamId=null and empty streams.
        // Do not singleWhere on streams — that threw StateError and blocked S1.
        if (asset != null && asset['kind'] == 'image') {
          if (source['streamId'] != null) {
            throw const StudioException('SOURCE_STREAM_MISMATCH');
          }
        } else {
          if (asset == null) {
            throw const StudioException('REF_NOT_FOUND');
          }
          final stream = (asset['streams'] as List).singleWhere(
            (s) => s['id'] == source['streamId'],
          );
          if (!allowSourceCanvasMismatch &&
              (stream['width'] != canvas['width'] ||
                  stream['height'] != canvas['height'])) {
            throw const StudioException('TIMELINE_SCALING_UNSUPPORTED');
          }
        }
      }
      if (clip['source'] != null) {
        // Design 3.11 item 10 + G3: linear/piecewise via RetimeMap, or admitted
        // speedCurve (validated by requireSpeedCurveProfile / clipSourceOffsetAt).
        if (speedCurveMapForClip(_document, clip as Map) == null) {
          RetimeMap.fromClipTimeMap(clip as Map);
        }
      }
    }
  }
  final String snapshotHash;
  final bool allowSourceCanvasMismatch;
  final bool allowOffscreenGroupOpacity;
  final Map<String, List<int>>? snapshotBytes;
  late final Q duration;
  late final Map<String, dynamic> _document;
  late final FrameRate _frameRate;
  late final int previewWidth, previewHeight;

  /// PEC G15: quantized opaque canvas background `[R, G, B, 255]`.
  late final List<int> backgroundRgba8;
  late final String? _videoTrackId;
  late final List<Map<String, dynamic>> _items;

  /// G13: the whole-segment encoder writes one static rasterEffects per clip,
  /// which would freeze animated crop / colorBasic. Refuse instead.
  Map<String, Map<String, double>>? _segmentRasterEffects(Map clip) {
    if (clipHasAnimatedRaster(_document, clip)) {
      throw const StudioException('RASTER_ANIMATION_NOT_IMPLEMENTED');
    }
    return clipRasterEffects(_document, clip);
  }

  /// Same admitted source/range nodes as preview, compiled for the original-file
  /// native encoder. Never encodes the reduced proxy/Flutter framebuffer.
  Map<String, dynamic> encoderSegment(
    String clipId, {
    required String originalPath,
    required int streamIndex,
    required FrameRate frameRate,
  }) {
    final clip = _items.singleWhere((c) => c['id'] == clipId);
    if (clip['source'] == null || clip['enabled'] == false) {
      throw const StudioException('GRAPH_SOURCE_REQUIRED');
    }
    return {
      'path': originalPath,
      'startFrame': frameRate
          .frameIndex(
            Q.fromJson(clip['timelineRange']['start']),
            Rounding.tiesToEven,
          )
          .toInt(),
      'frameCount': frameRate
          .frameIndex(
            Q.fromJson(clip['timelineRange']['duration']),
            Rounding.tiesToEven,
          )
          .toInt(),
      'sourceStart': Q.fromJson(clip['sourceRange']['start']).toJson(),
      ...transformRecipeFields(
        transformScheduleRange(
          _document,
          clip,
          frameRate,
          Q.of(0),
          frameRate
              .frameIndex(
                Q.fromJson(clip['timelineRange']['duration']),
                Rounding.tiesToEven,
              )
              .toInt(),
        ),
      ),
      'rasterEffects': ?_segmentRasterEffects(clip),
      'streamIndex': streamIndex,
      if ((clip['effectIds'] as List).isNotEmpty &&
          (_document['effects'] as List).any(
            (e) =>
                e['type'] == 'opacity' &&
                (clip['effectIds'] as List).contains(e['id']) &&
                (e['keyframes'] as List).isNotEmpty,
          ))
        'opacityFramesQ16': opacityScheduleQ16(_document, clip, frameRate)
      else if (clipOpacityQ16(_document, clip) != 65536)
        'opacityQ16': clipOpacityQ16(_document, clip),
    };
  }

  /// A presentation sample, phased to the same delivery frame as the encoder.
  /// Exact source-time queries retain their original semantics via [sample].
  TimelineVideoPoint _pointFromNestedLayer(ResolvedNestedVideoLayer layer) =>
      TimelineVideoPoint.nestedLayer(
        clipId: layer.leafClipId,
        assetId: layer.assetId,
        sourceVersion: layer.sourceVersion,
        sourceTime: layer.sourceTime,
        opacityQ16: layer.opacityQ16,
        transform2d: layer.transform2d,
        rasterEffects: layer.rasterEffects,
        isBackground: layer.isBackground,
        backgroundRGBA: layer.backgroundRGBA,
        leafLocalTime: layer.leafLocalTime,
        isNestedResolved: true,
        pathClipIds: layer.pathClipIds,
        groupStack: layer.groupStack,
        sourceDocumentJson: layer.sourceDocumentJson,
      );

  /// Sample all composited video layers at quantized [time], bottom-to-top.
  /// Non-nested timelines return `[sampleFrame(time)]` (or `[]` on gap).
  List<TimelineVideoPoint> sampleLayersAt(Q time) {
    _requireTime(time);
    final qTime = _frameRate.quantize(time, Rounding.floor);
    for (final c in _items) {
      final range = c['timelineRange'];
      final start = Q.fromJson(range['start']);
      final length = Q.fromJson(range['duration']);
      if (qTime < start || qTime >= start + length) continue;
      if (c['enabled'] == false) continue;
      final source = c['source'];
      if (source is Map && source['kind'] == 'sequence') {
        final layers = resolveNestedVideoLayersAt(
          _document,
          qTime,
          onlyRootVideoTrackId: _videoTrackId,
          snapshotBytes: snapshotBytes,
          allowOffscreenGroupOpacity: allowOffscreenGroupOpacity,
        );
        return [for (final layer in layers) _pointFromNestedLayer(layer)];
      }
      break;
    }
    final point = sample(qTime);
    return point.isGap ? const [] : [point];
  }

  TimelineVideoPoint sampleFrame(Q time) {
    _requireTime(time);
    return sample(_frameRate.quantize(time, Rounding.floor));
  }

  void _requireTime(Q time) {
    if (time < Q.of(0) || time >= duration) {
      throw const StudioException('TIMELINE_TIME_OUT_OF_RANGE');
    }
  }

  TimelineVideoPoint _clipPoint(Map c, Q time) => TimelineVideoPoint(
    c['id'] as String,
    c['source']['id'] as String,
    c['source']['version'] as String,
    Q.fromJson(c['sourceRange']['start']) +
        clipSourceOffsetAt(
          c,
          time - Q.fromJson(c['timelineRange']['start']),
          project: _document,
        ),
    clipOpacityQ16(
      _document,
      c,
      time - Q.fromJson(c['timelineRange']['start']),
    ),
    clipTransform2d(
      _document,
      c,
      time - Q.fromJson(c['timelineRange']['start']),
    ),
    null,
    0,
    clipRasterEffects(
      _document,
      c,
      time - Q.fromJson(c['timelineRange']['start']),
    ),
  );

  /// Split only at delivery-grid boundaries; composite intervals have at most2
  /// decoded sources. source metadata/path verification stays in the SDK.
  List<Map<String, dynamic>> compileDissolves(
    Map<String, Map<String, dynamic>> byClip,
  ) {
    final total = _frameRate.frameIndex(duration, Rounding.tiesToEven);
    if (total < BigInt.one || total > BigInt.from(120000)) {
      throw const StudioException('RENDER_FRAME_LIMIT');
    }
    final boundaries = <Q>{Q.of(0), duration};
    for (final c in _items) {
      final start = Q.fromJson(c['timelineRange']['start']);
      boundaries.add(start);
      boundaries.add(start + Q.fromJson(c['timelineRange']['duration']));
    }
    for (final t in _document['transitions']) {
      if (t['kind'] != 'dissolve') continue;
      if (t['enabled'] == true) {
        boundaries.add(Q.fromJson(t['cut']) - Q.fromJson(t['before']));
        boundaries.add(Q.fromJson(t['cut']) + Q.fromJson(t['after']));
      }
    }
    for (final e in lumaWipeEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = lumaParamTime(p, 'cut'),
            before = lumaParamTime(p, 'before'),
            after = lumaParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    for (final e in pushTransitionEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = pushParamTime(p, 'cut'),
            before = pushParamTime(p, 'before'),
            after = pushParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    for (final e in slideTransitionEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = slideParamTime(p, 'cut'),
            before = slideParamTime(p, 'before'),
            after = slideParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    for (final e in wipeTransitionEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = wipeParamTime(p, 'cut'),
            before = wipeParamTime(p, 'before'),
            after = wipeParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    for (final e in dipToColorTransitionEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = dipToColorParamTime(p, 'cut'),
            before = dipToColorParamTime(p, 'before'),
            after = dipToColorParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    for (final e in irisWipeTransitionEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = irisWipeParamTime(p, 'cut'),
            before = irisWipeParamTime(p, 'before'),
            after = irisWipeParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    for (final e in clockWipeTransitionEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = clockWipeParamTime(p, 'cut'),
            before = clockWipeParamTime(p, 'before'),
            after = clockWipeParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    for (final e in zoomTransitionEffects(_document)) {
      if (e['enabled'] == true) {
        final p = e['parameters'] as Map;
        final cut = zoomParamTime(p, 'cut'),
            before = zoomParamTime(p, 'before'),
            after = zoomParamTime(p, 'after');
        boundaries.add(cut - before);
        boundaries.add(cut + after);
      }
    }
    final times = boundaries.toList()..sort();
    Map<String, dynamic> node(TimelineVideoPoint p, Q time, int count) {
      final clip = _items.singleWhere((c) => c['id'] == p.clipId),
          base = byClip[p.clipId];
      if (base == null) throw const StudioException('GRAPH_SOURCE_REQUIRED');
      final values = opacityScheduleRangeQ16(
        _document,
        clip,
        _frameRate,
        time - Q.fromJson(clip['timelineRange']['start']),
        count,
      );
      return {
        'path': base['path'],
        'streamIndex': base['streamIndex'],
        'sourceStart': p.sourceTime.toJson(),
        ...transformRecipeFields(
          transformScheduleRange(
            _document,
            clip,
            _frameRate,
            time - Q.fromJson(clip['timelineRange']['start']),
            count,
          ),
        ),
        if (p.rasterEffects != null) 'rasterEffects': p.rasterEffects,
        if (values.every((v) => v == values.first))
          'opacityQ16': values.first
        else
          'opacityFramesQ16': values,
      };
    }

    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < times.length - 1; i++) {
      final time = times[i], end = times[i + 1];
      if (time >= duration || end <= time) continue;
      final point = sample(time);
      if (point.isGap) continue;
      final count = _frameRate
          .frameIndex(end - time, Rounding.tiesToEven)
          .toInt();
      final recipe = {
        'startFrame': _frameRate.frameIndex(time, Rounding.tiesToEven).toInt(),
        'frameCount': count,
        ...node(point, time, count),
      };
      if (point.secondary != null) {
        recipe['secondary'] = node(point.secondary!, time, count);
        if (point.zoom != null) {
          final effect = zoomTransitionEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16 / lumaWipe / push / slide / wipe / dipToColor / irisWipe / clockWipe with zoom.
          recipe['zoom'] = {
            'mode': requireValidZoomMode(p['mode']),
            'progress': [
              for (var f = 0; f < count; f++)
                zoomTransitionProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  zoomParamTime(p, 'cut'),
                  zoomParamTime(p, 'before'),
                  zoomParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else if (point.clockWipe != null) {
          final effect = clockWipeTransitionEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16 / lumaWipe / push / slide / wipe / dipToColor / irisWipe with clockWipe.
          recipe['clockWipe'] = {
            'direction': requireValidClockWipeDirection(p['direction']),
            'progress': [
              for (var f = 0; f < count; f++)
                clockWipeTransitionProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  clockWipeParamTime(p, 'cut'),
                  clockWipeParamTime(p, 'before'),
                  clockWipeParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else if (point.irisWipe != null) {
          final effect = irisWipeTransitionEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16 / lumaWipe / push / slide / wipe / dipToColor with irisWipe.
          recipe['irisWipe'] = {
            'mode': requireValidIrisWipeMode(p['mode']),
            'progress': [
              for (var f = 0; f < count; f++)
                irisWipeTransitionProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  irisWipeParamTime(p, 'cut'),
                  irisWipeParamTime(p, 'before'),
                  irisWipeParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else if (point.dipToColor != null) {
          final effect = dipToColorTransitionEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16 / lumaWipe / push / slide / wipe with dipToColor.
          recipe['dipToColor'] = {
            'colorRgb': requireValidDipToColorRgb(p['colorRgb']),
            'progress': [
              for (var f = 0; f < count; f++)
                dipToColorTransitionProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  dipToColorParamTime(p, 'cut'),
                  dipToColorParamTime(p, 'before'),
                  dipToColorParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else if (point.wipe != null) {
          final effect = wipeTransitionEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16 / lumaWipe / push / slide with wipe.
          recipe['wipe'] = {
            'direction': p['direction'] as String,
            'progress': [
              for (var f = 0; f < count; f++)
                wipeTransitionProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  wipeParamTime(p, 'cut'),
                  wipeParamTime(p, 'before'),
                  wipeParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else if (point.slide != null) {
          final effect = slideTransitionEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16 / lumaWipe / push with slide.
          recipe['slide'] = {
            'direction': p['direction'] as String,
            'progress': [
              for (var f = 0; f < count; f++)
                slideTransitionProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  slideParamTime(p, 'cut'),
                  slideParamTime(p, 'before'),
                  slideParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else if (point.push != null) {
          final effect = pushTransitionEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16 / lumaWipe with push.
          recipe['push'] = {
            'direction': p['direction'] as String,
            'progress': [
              for (var f = 0; f < count; f++)
                pushTransitionProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  pushParamTime(p, 'cut'),
                  pushParamTime(p, 'before'),
                  pushParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else if (point.lumaWipe != null) {
          final effect = lumaWipeEffects(_document).singleWhere(
            (e) =>
                e['enabled'] == true &&
                e['parameters']['leftClipId'] == point.clipId &&
                e['parameters']['rightClipId'] == point.secondary!.clipId,
          );
          final p = effect['parameters'] as Map;
          // Never emit mixFramesQ16: a dissolve consumer must not silently
          // blend this pair.
          recipe['lumaWipe'] = {
            'softness': (p['softness'] as num).toDouble(),
            'invert': p['invert'] as bool,
            'progress': [
              for (var f = 0; f < count; f++)
                lumaWipeProgress(
                  time + _frameRate.frameTime(BigInt.from(f)),
                  lumaParamTime(p, 'cut'),
                  lumaParamTime(p, 'before'),
                  lumaParamTime(p, 'after'),
                ).toJson(),
            ],
          };
        } else {
          final transition = (_document['transitions'] as List).singleWhere(
            (t) =>
                t['enabled'] == true &&
                t['leftClipId'] == point.clipId &&
                t['rightClipId'] == point.secondary!.clipId,
          );
          final start =
                  Q.fromJson(transition['cut']) -
                  Q.fromJson(transition['before']),
              length =
                  Q.fromJson(transition['before']) +
                  Q.fromJson(transition['after']);
          recipe['mixFramesQ16'] = [
            for (var f = 0; f < count; f++)
              dissolveMixQ16(
                time + _frameRate.frameTime(BigInt.from(f)) - start,
                length,
              ),
          ];
        }
      }
      result.add(recipe);
    }
    return result;
  }

  TimelineVideoPoint sample(Q time) {
    _requireTime(time);
    for (final t in _document['transitions']) {
      if (t['kind'] != 'dissolve') continue;
      if (t['enabled'] != true) continue;
      final begin = Q.fromJson(t['cut']) - Q.fromJson(t['before']),
          length = Q.fromJson(t['before']) + Q.fromJson(t['after']);
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == t['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == t['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          dissolveMixQ16(time - begin, length),
          a.rasterEffects,
        );
      }
    }
    for (final e in lumaWipeEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = lumaParamTime(p, 'cut'),
          before = lumaParamTime(p, 'before'),
          after = lumaParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          LumaWipeSample(
            progress: lumaWipeProgress(time, cut, before, after),
            softness: (p['softness'] as num).toDouble(),
            invert: p['invert'] as bool,
          ),
        );
      }
    }
    for (final e in pushTransitionEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = pushParamTime(p, 'cut'),
          before = pushParamTime(p, 'before'),
          after = pushParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          null,
          PushTransitionSample(
            progress: pushTransitionProgress(time, cut, before, after),
            direction: p['direction'] as String,
          ),
        );
      }
    }
    for (final e in slideTransitionEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = slideParamTime(p, 'cut'),
          before = slideParamTime(p, 'before'),
          after = slideParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          null,
          null,
          SlideTransitionSample(
            progress: slideTransitionProgress(time, cut, before, after),
            direction: p['direction'] as String,
          ),
        );
      }
    }
    for (final e in wipeTransitionEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = wipeParamTime(p, 'cut'),
          before = wipeParamTime(p, 'before'),
          after = wipeParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          null,
          null,
          null,
          WipeTransitionSample(
            progress: wipeTransitionProgress(time, cut, before, after),
            direction: p['direction'] as String,
          ),
        );
      }
    }
    for (final e in dipToColorTransitionEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = dipToColorParamTime(p, 'cut'),
          before = dipToColorParamTime(p, 'before'),
          after = dipToColorParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          null,
          null,
          null,
          null,
          DipToColorTransitionSample(
            progress: dipToColorTransitionProgress(time, cut, before, after),
            colorRgb: requireValidDipToColorRgb(p['colorRgb']),
          ),
        );
      }
    }
    for (final e in irisWipeTransitionEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = irisWipeParamTime(p, 'cut'),
          before = irisWipeParamTime(p, 'before'),
          after = irisWipeParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          null,
          null,
          null,
          null,
          null,
          IrisWipeTransitionSample(
            progress: irisWipeTransitionProgress(time, cut, before, after),
            mode: requireValidIrisWipeMode(p['mode']),
          ),
        );
      }
    }
    for (final e in clockWipeTransitionEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = clockWipeParamTime(p, 'cut'),
          before = clockWipeParamTime(p, 'before'),
          after = clockWipeParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          null,
          null,
          null,
          null,
          null,
          null,
          ClockWipeTransitionSample(
            progress: clockWipeTransitionProgress(time, cut, before, after),
            direction: requireValidClockWipeDirection(p['direction']),
          ),
        );
      }
    }
    for (final e in zoomTransitionEffects(_document)) {
      if (e['enabled'] != true) continue;
      final p = e['parameters'] as Map;
      final cut = zoomParamTime(p, 'cut'),
          before = zoomParamTime(p, 'before'),
          after = zoomParamTime(p, 'after');
      final begin = cut - before, length = before + after;
      if (time >= begin && time < begin + length) {
        final left = _items.singleWhere((c) => c['id'] == p['leftClipId']),
            right = _items.singleWhere((c) => c['id'] == p['rightClipId']);
        final a = _clipPoint(left, time), b = _clipPoint(right, time);
        return TimelineVideoPoint(
          a.clipId,
          a.assetId,
          a.sourceVersion,
          a.sourceTime,
          a.opacityQ16,
          a.transform2d,
          b,
          0,
          a.rasterEffects,
          null,
          null,
          null,
          null,
          null,
          null,
          null,
          ZoomTransitionSample(
            progress: zoomTransitionProgress(time, cut, before, after),
            mode: requireValidZoomMode(p['mode']),
          ),
        );
      }
    }
    for (final c in _items) {
      final range = c['timelineRange'],
          start = Q.fromJson(range['start']),
          length = Q.fromJson(range['duration']);
      if (time < start || time >= start + length) continue;
      if (c['enabled'] == false) continue;
      final source = c['source'];
      if (source == null) {
        return TimelineVideoPoint(c['id'] as String, null, null, Q.of(0));
      }
      if (source is Map && source['kind'] == 'sequence') {
        final layers = resolveNestedVideoLayersAt(
          _document,
          time,
          onlyRootVideoTrackId: _videoTrackId,
          snapshotBytes: snapshotBytes,
          allowOffscreenGroupOpacity: allowOffscreenGroupOpacity,
        );
        if (layers.isEmpty) {
          return TimelineVideoPoint('gap', null, null, Q.of(0));
        }
        return _pointFromNestedLayer(layers.last);
      }
      return TimelineVideoPoint(
        c['id'] as String,
        source['id'] as String,
        source['version'] as String,
        Q.fromJson(c['sourceRange']['start']) +
            clipSourceOffsetAt(c, time - start, project: _document),
        clipOpacityQ16(_document, c, time - start),
        clipTransform2d(_document, c, time - start),
        null,
        0,
        clipRasterEffects(_document, c, time - start),
      );
    }
    return TimelineVideoPoint('gap', null, null, Q.of(0));
  }
}

int dissolveMixQ16(Q elapsed, Q duration) {
  final x = elapsed / duration;
  return ((x.n * BigInt.from(65536)) ~/ x.d).toInt();
}
