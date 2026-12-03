import 'dart:math' as math;

import '../auto_reframe.dart';
import '../json_values.dart';
import '../local_vision_tracker.dart';
import '../platform_safe_zone.dart';
import '../tracking.dart';
import 'social_delivery_preset.dart';

/// Kind of a delivery overlay placed in the *target output* frame.
enum DeliveryOverlayKind { caption, logo, other }

/// A caption, logo or other overlay, normalized in the export frame [0, 1].
final class DeliveryOverlay {
  DeliveryOverlay({required this.id, required this.kind, required this.rect}) {
    if (id.isEmpty) throw ArgumentError('Overlay id must not be empty');
  }

  final String id;
  final DeliveryOverlayKind kind;
  final NormalizedRect rect;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'rect': rect.toJson(),
  };

  factory DeliveryOverlay.fromJson(Map<String, dynamic> j) => DeliveryOverlay(
    id: j['id'] as String,
    kind: DeliveryOverlayKind.values.byName(j['kind'] as String),
    rect: NormalizedRect.fromJson(j['rect']),
  );
}

/// Shared master-project facts used to derive a multi-platform delivery matrix.
final class DeliveryMasterSpec {
  DeliveryMasterSpec({
    required this.projectId,
    required this.sourceAspect,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.sourceFps,
    required this.durationMs,
    this.measuredLoudnessLufs,
    this.measuredTruePeakDb,
    this.motionTrackPath,
    this.visionTrackResult,
    List<DeliveryOverlay> overlays = const [],
    List<String> offlineMediaRefs = const [],
    this.preferredCoverFrameTimestampMs,
    List<int> candidateCoverFrameTimestampsMs = const [],
    List<int> blackFrameTimestampsMs = const [],
  }) : overlays = List.unmodifiable(overlays),
       offlineMediaRefs = List.unmodifiable(offlineMediaRefs),
       candidateCoverFrameTimestampsMs = List.unmodifiable(
         candidateCoverFrameTimestampsMs,
       ),
       blackFrameTimestampsMs = List.unmodifiable(blackFrameTimestampsMs) {
    if (projectId.isEmpty) {
      throw ArgumentError('projectId must not be empty');
    }
    if (sourceWidth <= 0 || sourceHeight <= 0) {
      throw ArgumentError('Source resolution must be positive');
    }
    finite(sourceFps, 'sourceFps');
    if (sourceFps <= 0) throw ArgumentError('sourceFps must be positive');
    if (durationMs < 0) throw ArgumentError('durationMs must be >= 0');
    if (measuredLoudnessLufs != null) {
      finite(measuredLoudnessLufs!, 'measuredLoudnessLufs');
    }
    if (measuredTruePeakDb != null) {
      finite(measuredTruePeakDb!, 'measuredTruePeakDb');
    }
    if (preferredCoverFrameTimestampMs != null &&
        preferredCoverFrameTimestampMs! < 0) {
      throw ArgumentError('preferredCoverFrameTimestampMs must be >= 0');
    }
    for (final ts in candidateCoverFrameTimestampsMs) {
      if (ts < 0) {
        throw ArgumentError('candidate cover timestamps must be >= 0');
      }
    }
    for (final ts in blackFrameTimestampsMs) {
      if (ts < 0) {
        throw ArgumentError('black-frame timestamps must be >= 0');
      }
    }
    final ids = <String>{};
    for (final overlay in overlays) {
      if (!ids.add(overlay.id)) {
        throw ArgumentError('Duplicate overlay id: ${overlay.id}');
      }
    }
  }

  final String projectId;
  final AspectRatio sourceAspect;
  final int sourceWidth, sourceHeight, durationMs;
  final double sourceFps;
  final double? measuredLoudnessLufs;
  final double? measuredTruePeakDb;
  final MotionTrackPath? motionTrackPath;
  final VisionTrackResult? visionTrackResult;
  final List<DeliveryOverlay> overlays;
  final List<String> offlineMediaRefs;
  final int? preferredCoverFrameTimestampMs;
  final List<int> candidateCoverFrameTimestampsMs;
  final List<int> blackFrameTimestampsMs;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'projectId': projectId,
    'sourceAspect': sourceAspect.toJson(),
    'sourceWidth': sourceWidth,
    'sourceHeight': sourceHeight,
    'sourceFps': sourceFps,
    'durationMs': durationMs,
    if (measuredLoudnessLufs != null)
      'measuredLoudnessLufs': measuredLoudnessLufs,
    if (measuredTruePeakDb != null) 'measuredTruePeakDb': measuredTruePeakDb,
    if (motionTrackPath != null) 'motionTrackPath': motionTrackPath!.toJson(),
    if (visionTrackResult != null)
      'visionTrackResult': visionTrackResult!.toJson(),
    'overlays': overlays.map((o) => o.toJson()).toList(),
    'offlineMediaRefs': offlineMediaRefs,
    if (preferredCoverFrameTimestampMs != null)
      'preferredCoverFrameTimestampMs': preferredCoverFrameTimestampMs,
    'candidateCoverFrameTimestampsMs': candidateCoverFrameTimestampsMs,
    'blackFrameTimestampsMs': blackFrameTimestampsMs,
  };

  factory DeliveryMasterSpec.fromJson(Map<String, dynamic> j) {
    version(j);
    return DeliveryMasterSpec(
      projectId: j['projectId'] as String,
      sourceAspect: AspectRatio.fromJson(j['sourceAspect']),
      sourceWidth: number(j['sourceWidth']).round(),
      sourceHeight: number(j['sourceHeight']).round(),
      sourceFps: number(j['sourceFps']),
      durationMs: number(j['durationMs']).round(),
      measuredLoudnessLufs: j['measuredLoudnessLufs'] == null
          ? null
          : number(j['measuredLoudnessLufs']),
      measuredTruePeakDb: j['measuredTruePeakDb'] == null
          ? null
          : number(j['measuredTruePeakDb']),
      motionTrackPath: j['motionTrackPath'] == null
          ? null
          : MotionTrackPath.fromJson(object(j['motionTrackPath'])),
      visionTrackResult: j['visionTrackResult'] == null
          ? null
          : VisionTrackResult.fromJson(object(j['visionTrackResult'])),
      overlays: [
        for (final item in (j['overlays'] as List? ?? const []))
          DeliveryOverlay.fromJson(object(item)),
      ],
      offlineMediaRefs: (j['offlineMediaRefs'] as List? ?? const [])
          .cast<String>(),
      preferredCoverFrameTimestampMs:
          j['preferredCoverFrameTimestampMs'] == null
          ? null
          : number(j['preferredCoverFrameTimestampMs']).round(),
      candidateCoverFrameTimestampsMs: [
        for (final ts
            in (j['candidateCoverFrameTimestampsMs'] as List? ?? const []))
          number(ts).round(),
      ],
      blackFrameTimestampsMs: [
        for (final ts in (j['blackFrameTimestampsMs'] as List? ?? const []))
          number(ts).round(),
      ],
    );
  }
}

/// One platform variant inside a [BatchDeliveryMatrix].
final class DeliveryMatrixVariant {
  DeliveryMatrixVariant({
    required this.preset,
    required this.reframePlan,
    required this.suggestedGainDb,
    required this.coverFrameTimestampMs,
    this.loudnessGainAvailable = true,
  }) {
    finite(suggestedGainDb, 'suggestedGainDb');
    if (coverFrameTimestampMs < 0) {
      throw ArgumentError('coverFrameTimestampMs must be >= 0');
    }
  }

  final SocialDeliveryPreset preset;
  final AutoReframePlan reframePlan;
  final double suggestedGainDb;
  final bool loudnessGainAvailable;
  final int coverFrameTimestampMs;

  DeliverySafeZone get safeZone => preset.safeZone;
  NormalizedRect get safeZoneRect => preset.safeZoneRect;
  double get targetLoudnessLufs => preset.targetLoudnessLufs;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'preset': preset.toJson(),
    'reframePlan': reframePlan.toJson(),
    'safeZone': safeZone.toJson(),
    'safeZoneRect': safeZoneRect.toJson(),
    'targetLoudnessLufs': targetLoudnessLufs,
    'suggestedGainDb': suggestedGainDb,
    'loudnessGainAvailable': loudnessGainAvailable,
    'coverFrameTimestampMs': coverFrameTimestampMs,
  };

  factory DeliveryMatrixVariant.fromJson(Map<String, dynamic> j) {
    version(j);
    return DeliveryMatrixVariant(
      preset: SocialDeliveryPreset.fromJson(object(j['preset'])),
      reframePlan: AutoReframePlan.fromJson(object(j['reframePlan'])),
      suggestedGainDb: number(j['suggestedGainDb']),
      coverFrameTimestampMs: number(j['coverFrameTimestampMs']).round(),
      loudnessGainAvailable: j['loudnessGainAvailable'] as bool? ?? true,
    );
  }
}

/// Deterministic multi-platform export matrix derived from one master.
final class BatchDeliveryMatrix {
  BatchDeliveryMatrix({
    required this.master,
    required List<DeliveryMatrixVariant> variants,
    this.disclaimer = SocialDeliveryPreset.defaultDisclaimer,
  }) : variants = List.unmodifiable(variants) {
    if (variants.isEmpty) {
      throw ArgumentError('Delivery matrix must contain at least one variant');
    }
    final ids = <SocialDeliveryPresetId>{};
    for (final variant in variants) {
      if (!ids.add(variant.preset.id)) {
        throw ArgumentError('Duplicate preset in matrix: ${variant.preset.id}');
      }
    }
  }

  final DeliveryMasterSpec master;
  final List<DeliveryMatrixVariant> variants;
  final String disclaimer;

  Map<String, dynamic> toJson() => {
    'version': 1,
    'master': master.toJson(),
    'variants': variants.map((v) => v.toJson()).toList(),
    'disclaimer': disclaimer,
  };

  factory BatchDeliveryMatrix.fromJson(Map<String, dynamic> j) {
    version(j);
    return BatchDeliveryMatrix(
      master: DeliveryMasterSpec.fromJson(object(j['master'])),
      variants: [
        for (final item in j['variants'] as List)
          DeliveryMatrixVariant.fromJson(object(item)),
      ],
      disclaimer: j['disclaimer'] as String,
    );
  }
}

/// Derives a [BatchDeliveryMatrix] from one master and target presets.
///
/// When the target aspect is 9:16, 1:1 or 4:5 and the master is 16:9, the
/// planner reuses 6.03/7.02 [AutoReframePlanner] (rule path or
/// [VisionTrackResult]). When aspects already match, a full-frame
/// `[0, 0, 1, 1]` plan is emitted with no crop.
final class BatchDeliveryMatrixPlanner {
  const BatchDeliveryMatrixPlanner({this.reframe = const AutoReframePlanner()});

  final AutoReframePlanner reframe;

  /// Default edge avoidance for automatically chosen cover frames, in ms.
  static const defaultCoverEdgeAvoidanceMs = 500;
  static const defaultCoverInteriorFraction = 0.15;
  static const maxReframeSamples = 61;

  BatchDeliveryMatrix plan({
    required DeliveryMasterSpec master,
    required List<SocialDeliveryPreset> presets,
  }) {
    if (presets.isEmpty) {
      throw ArgumentError('At least one delivery preset is required');
    }
    final unique = <SocialDeliveryPresetId, SocialDeliveryPreset>{};
    final ordered = <SocialDeliveryPreset>[];
    for (final preset in presets) {
      if (unique.containsKey(preset.id)) continue;
      unique[preset.id] = preset;
      ordered.add(preset);
    }
    final cover = resolveCoverFrameTimestampMs(master);
    return BatchDeliveryMatrix(
      master: master,
      variants: [
        for (final preset in ordered)
          DeliveryMatrixVariant(
            preset: preset,
            reframePlan: _planReframe(master, preset),
            suggestedGainDb: _suggestedGainDb(master, preset),
            loudnessGainAvailable: master.measuredLoudnessLufs != null,
            coverFrameTimestampMs: cover,
          ),
      ],
    );
  }

  /// Deterministic cover-frame pick, clamped to `[0, durationMs]`.
  ///
  /// An explicit [DeliveryMasterSpec.preferredCoverFrameTimestampMs] is
  /// honored after clamping. Otherwise interior candidates are preferred,
  /// black frames and extreme start/end times are avoided, and a 15%
  /// interior default is used when nothing else qualifies.
  static int resolveCoverFrameTimestampMs(DeliveryMasterSpec master) {
    final duration = master.durationMs;
    if (duration <= 0) return 0;
    if (master.preferredCoverFrameTimestampMs != null) {
      return master.preferredCoverFrameTimestampMs!.clamp(0, duration);
    }
    final avoid = _edgeAvoidanceMs(duration);
    final defaultTs = _defaultCoverTimestampMs(duration, avoid);
    final black = master.blackFrameTimestampsMs;
    bool isBlack(int ts) {
      for (final b in black) {
        if ((ts - b).abs() <= 40) return true;
      }
      return false;
    }

    bool isInterior(int ts) => ts >= avoid && ts <= duration - avoid;

    final usable = <int>[
      for (final ts in master.candidateCoverFrameTimestampsMs)
        if (ts >= 0 && ts <= duration && !isBlack(ts)) ts,
    ];
    for (final ts in usable) {
      if (isInterior(ts)) return ts;
    }
    if (usable.isNotEmpty) {
      usable.sort(
        (a, b) => (a - defaultTs).abs().compareTo((b - defaultTs).abs()),
      );
      return usable.first;
    }
    if (!isBlack(defaultTs)) return defaultTs;
    // Walk toward the midpoint until a non-black frame is found.
    final mid = (duration / 2).round();
    for (var step = 1; step <= duration; step++) {
      final late = (defaultTs + step).clamp(0, duration);
      if (!isBlack(late)) return late;
      final early = (defaultTs - step).clamp(0, duration);
      if (!isBlack(early)) return early;
    }
    return mid;
  }

  static int _edgeAvoidanceMs(int durationMs) {
    if (durationMs < 2000) return math.max(0, (durationMs / 4).round());
    final fractional = (durationMs * defaultCoverInteriorFraction).round();
    return math.min(defaultCoverEdgeAvoidanceMs, fractional);
  }

  static int _defaultCoverTimestampMs(int durationMs, int avoid) {
    if (durationMs < 2000) return (durationMs / 2).round();
    final interior = (durationMs * defaultCoverInteriorFraction).round();
    final ts = math.max(avoid, interior);
    return ts.clamp(avoid, durationMs - avoid);
  }

  double _suggestedGainDb(
    DeliveryMasterSpec master,
    SocialDeliveryPreset preset,
  ) {
    final measured = master.measuredLoudnessLufs;
    if (measured == null) return 0;
    return preset.targetLoudnessLufs - measured;
  }

  AutoReframePlan _planReframe(
    DeliveryMasterSpec master,
    SocialDeliveryPreset preset,
  ) {
    if (master.sourceAspect == preset.targetAspect) {
      return _fullFramePlan(master, preset);
    }
    final times = _sampleTimes(master);
    final vision = master.visionTrackResult;
    if (vision != null) {
      return reframe.planFromVisionTrack(
        sourceAspect: master.sourceAspect,
        targetAspect: preset.targetAspect,
        vision: vision,
        times: times,
      );
    }
    return reframe.plan(
      sourceAspect: master.sourceAspect,
      targetAspect: preset.targetAspect,
      path: master.motionTrackPath,
      times: times,
    );
  }

  AutoReframePlan _fullFramePlan(
    DeliveryMasterSpec master,
    SocialDeliveryPreset preset,
  ) {
    final keys = <CropKeyframe>[
      CropKeyframe(time: 0, rect: NormalizedRect(0, 0, 1, 1)),
    ];
    final durationSec = master.durationMs / 1000.0;
    if (durationSec > 0) {
      keys.add(
        CropKeyframe(time: durationSec, rect: NormalizedRect(0, 0, 1, 1)),
      );
    }
    return AutoReframePlan(
      keys: keys,
      metadata: AutoReframeMetadata(
        sourceAspect: master.sourceAspect,
        targetAspect: preset.targetAspect,
        suggestedExportResolution: ExportResolutionSuggestion(
          width: preset.width,
          height: preset.height,
          note:
              'Target aspect matches the master; no crop is applied. Full-frame '
              '[0, 0, 1, 1] delivery. Suggested pixel size is the preset '
              'export resolution, not a platform encoding guarantee.',
        ),
        smoothing: const ReframeSmoothing.none(),
        driver: ReframeDriver.centeredFallback,
        honesty:
            'Target aspect matches the master; no crop is applied. Full-frame '
            '[0, 0, 1, 1] delivery. This planner does not perform '
            'general-purpose AI subject detection or model inference.',
        safeZonePlatforms: [
          if (preset.safeZone.platformSafeZoneId != null)
            preset.safeZone.platformSafeZoneId!.name,
        ],
      ),
    );
  }

  List<double> _sampleTimes(DeliveryMasterSpec master) {
    final durationSec = master.durationMs / 1000.0;
    final vision = master.visionTrackResult;
    if (vision != null) {
      final times = <double>[
        for (final frame in vision.frames)
          if (frame.box != null) frame.timeSeconds,
      ];
      if (times.isNotEmpty) return times;
    }
    final path = master.motionTrackPath;
    if (path != null && path.samples.isNotEmpty) {
      return [for (final sample in path.samples) sample.time];
    }
    if (durationSec <= 0) return const [0.0];
    final interval = math.max(
      1 / math.max(master.sourceFps, 1),
      durationSec / (maxReframeSamples - 1),
    );
    final times = <double>[];
    var t = 0.0;
    while (t < durationSec - 1e-9 && times.length < maxReframeSamples - 1) {
      times.add(t);
      t += interval;
    }
    times.add(durationSec);
    return times;
  }
}
