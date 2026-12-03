import 'platform_safe_zone.dart';
import 'json_values.dart';
import 'local_vision_tracker.dart';
import 'tracking.dart';

/// Admitted source / target pixel aspect, expressed as integer width:height.
final class AspectRatio {
  AspectRatio(this.width, this.height) {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Aspect components must be positive');
    }
  }
  final int width, height;
  double get value => width / height;
  List<int> toJson() => [width, height];
  factory AspectRatio.fromJson(Object? j) {
    final l = j as List;
    if (l.length != 2) throw const FormatException('Invalid aspect');
    return AspectRatio(number(l[0]).round(), number(l[1]).round());
  }
  @override
  bool operator ==(Object other) =>
      other is AspectRatio && other.width == width && other.height == height;
  @override
  int get hashCode => Object.hash(width, height);
}

/// Documented 16:9 source and the three admitted reframe targets.
final class AdmittedAspects {
  static final source16x9 = AspectRatio(16, 9);
  static final nineBySixteen = AspectRatio(9, 16);
  static final oneByOne = AspectRatio(1, 1);
  static final fourByFive = AspectRatio(4, 5);
  static final targets = List<AspectRatio>.unmodifiable([
    nineBySixteen,
    oneByOne,
    fourByFive,
  ]);
}

enum ReframeSmoothingKind { none, exponentialDamping, trailingWindow }

/// Deterministic crop-center smoother. No random or clock input.
final class ReframeSmoothing {
  const ReframeSmoothing.none()
    : kind = ReframeSmoothingKind.none,
      damping = 0,
      windowSize = 1;
  ReframeSmoothing.exponential({required this.damping})
    : kind = ReframeSmoothingKind.exponentialDamping,
      windowSize = 1 {
    finite(damping, 'damping');
    if (damping < 0 || damping >= 1) {
      throw ArgumentError('damping must be in [0, 1)');
    }
  }
  ReframeSmoothing.trailingWindow({required this.windowSize})
    : kind = ReframeSmoothingKind.trailingWindow,
      damping = 0 {
    if (windowSize < 1) throw ArgumentError('windowSize must be >= 1');
  }
  final ReframeSmoothingKind kind;
  final double damping;
  final int windowSize;
  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'damping': damping,
    'windowSize': windowSize,
  };
  factory ReframeSmoothing.fromJson(Map<String, dynamic> j) {
    final kind = ReframeSmoothingKind.values.byName(j['kind'] as String);
    return switch (kind) {
      ReframeSmoothingKind.none => const ReframeSmoothing.none(),
      ReframeSmoothingKind.exponentialDamping => ReframeSmoothing.exponential(
        damping: number(j['damping']),
      ),
      ReframeSmoothingKind.trailingWindow => ReframeSmoothing.trailingWindow(
        windowSize: number(j['windowSize']).round(),
      ),
    };
  }
}

/// Suggested output pixel size for a target aspect. Not an encoding guarantee.
final class ExportResolutionSuggestion {
  const ExportResolutionSuggestion({
    required this.width,
    required this.height,
    this.note = 'Suggested pixel size for the target aspect; not a platform encoding guarantee.',
  });
  final int width, height;
  final String note;
  Map<String, dynamic> toJson() => {
    'width': width,
    'height': height,
    'note': note,
  };
  factory ExportResolutionSuggestion.fromJson(Map<String, dynamic> j) =>
      ExportResolutionSuggestion(
        width: number(j['width']).round(),
        height: number(j['height']).round(),
        note: j['note'] as String,
      );

  /// Short side 1080, long side rounded to the exact aspect.
  factory ExportResolutionSuggestion.forAspect(AspectRatio aspect) {
    const short = 1080;
    final width = aspect.width >= aspect.height
        ? (short * aspect.value).round()
        : short;
    final height = aspect.height >= aspect.width
        ? (short / aspect.value).round()
        : short;
    return ExportResolutionSuggestion(width: width, height: height);
  }
}

enum ReframeDriver { motionTrackPath, centeredFallback }

final class AutoReframeMetadata {
  AutoReframeMetadata({
    required this.sourceAspect,
    required this.targetAspect,
    required this.suggestedExportResolution,
    required this.smoothing,
    required this.driver,
    required this.honesty,
    required List<String> safeZonePlatforms,
    this.performsModelInference = false,
    this.runnerId = '',
    this.modelId = '',
    this.modelLicense = '',
    this.backend = '',
    this.inferenceDeclaration = '',
    this.usableSampleCount = 0,
    this.heldUnusableCount = 0,
  }) : safeZonePlatforms = List.unmodifiable(safeZonePlatforms) {
    // Rule-based plans, or any claim without a named local runner/model,
    // must not set performsModelInference to true. A real VisionTrackResult
    // from planFromVisionTrack may set it only when runnerId and modelId
    // are both present.
    if (performsModelInference && (runnerId.isEmpty || modelId.isEmpty)) {
      throw ArgumentError('AutoReframePlanner must not claim model inference');
    }
  }
  final AspectRatio sourceAspect, targetAspect;
  final ExportResolutionSuggestion suggestedExportResolution;
  final ReframeSmoothing smoothing;
  final ReframeDriver driver;
  final String honesty;
  final List<String> safeZonePlatforms;
  final bool performsModelInference;
  final String runnerId, modelId, modelLicense, backend, inferenceDeclaration;
  final int usableSampleCount, heldUnusableCount;

  static const defaultHonesty =
      'Rule-based auto-reframe driven by an explicit MotionTrackPath when '
      'supplied, otherwise a centered crop. Crop rectangles are deterministically '
      'smoothed and clamped to the source frame. This planner does not perform '
      'general-purpose AI subject detection or model inference.';

  static const localVisionHonesty =
      'Auto-reframe used a MotionTrackPath converted from a local open-source '
      'vision runner that executed real model or detector inference. Crop '
      'rectangles are still deterministically smoothed and clamped by this '
      'planner. This is not a claim of general-purpose cloud AI or official '
      'platform subject detection.';

  Map<String, dynamic> toJson() => {
    'version': 1,
    'sourceAspect': sourceAspect.toJson(),
    'targetAspect': targetAspect.toJson(),
    'suggestedExportResolution': suggestedExportResolution.toJson(),
    'smoothing': smoothing.toJson(),
    'safeZonePlatforms': safeZonePlatforms,
    'driver': driver.name,
    'honesty': honesty,
    'performsModelInference': performsModelInference,
    'usableSampleCount': usableSampleCount,
    'heldUnusableCount': heldUnusableCount,
    if (runnerId.isNotEmpty) 'runnerId': runnerId,
    if (modelId.isNotEmpty) 'modelId': modelId,
    if (modelLicense.isNotEmpty) 'modelLicense': modelLicense,
    if (backend.isNotEmpty) 'backend': backend,
    if (inferenceDeclaration.isNotEmpty)
      'inferenceDeclaration': inferenceDeclaration,
  };
  factory AutoReframeMetadata.fromJson(Map<String, dynamic> j) {
    version(j);
    return AutoReframeMetadata(
      sourceAspect: AspectRatio.fromJson(j['sourceAspect']),
      targetAspect: AspectRatio.fromJson(j['targetAspect']),
      suggestedExportResolution: ExportResolutionSuggestion.fromJson(
        object(j['suggestedExportResolution']),
      ),
      smoothing: ReframeSmoothing.fromJson(object(j['smoothing'])),
      driver: ReframeDriver.values.byName(j['driver'] as String),
      honesty: j['honesty'] as String,
      safeZonePlatforms: (j['safeZonePlatforms'] as List).cast<String>(),
      performsModelInference: j['performsModelInference'] as bool? ?? false,
      runnerId: j['runnerId'] as String? ?? '',
      modelId: j['modelId'] as String? ?? '',
      modelLicense: j['modelLicense'] as String? ?? '',
      backend: j['backend'] as String? ?? '',
      inferenceDeclaration: j['inferenceDeclaration'] as String? ?? '',
      usableSampleCount: number(j['usableSampleCount']).round(),
      heldUnusableCount: number(j['heldUnusableCount']).round(),
    );
  }
}

final class CropKeyframe {
  CropKeyframe({required this.time, required this.rect}) {
    finite(time, 'time');
    if (time < 0) throw ArgumentError('Negative time');
  }
  final double time;
  final NormalizedRect rect;
  Map<String, dynamic> toJson() => {'time': time, 'rect': rect.toJson()};
  factory CropKeyframe.fromJson(Map<String, dynamic> j) => CropKeyframe(
    time: number(j['time']),
    rect: NormalizedRect.fromJson(j['rect']),
  );
}

final class AutoReframePlan {
  AutoReframePlan({required List<CropKeyframe> keys, required this.metadata})
    : keys = List.unmodifiable(keys) {
    if (keys.isEmpty) throw ArgumentError('Empty reframe plan');
    for (var i = 0; i < keys.length; i++) {
      if (i > 0 && keys[i].time <= keys[i - 1].time) {
        throw ArgumentError('Times must increase strictly');
      }
    }
  }
  final List<CropKeyframe> keys;
  final AutoReframeMetadata metadata;
  Map<String, dynamic> toJson() => {
    'version': 1,
    'keys': keys.map((k) => k.toJson()).toList(),
    'metadata': metadata.toJson(),
  };
  factory AutoReframePlan.fromJson(Map<String, dynamic> j) {
    version(j);
    return AutoReframePlan(
      keys: (j['keys'] as List)
          .map((k) => CropKeyframe.fromJson(object(k)))
          .toList(),
      metadata: AutoReframeMetadata.fromJson(object(j['metadata'])),
    );
  }
}

/// Largest unit-frame crop of [target] inside a [source] aspect frame.
final class CropWindow {
  CropWindow._(this.width, this.height);
  final double width, height;

  /// For a 16:9 source, 9:16 / 1:1 / 4:5 all take full height and a narrower width.
  factory CropWindow.fit({
    required AspectRatio source,
    required AspectRatio target,
  }) {
    final ratio = target.value / source.value;
    if (ratio <= 1) {
      return CropWindow._(ratio, 1);
    }
    return CropWindow._(1, 1 / ratio);
  }
}

/// Rule-based, MotionTrackPath-driven auto-reframe.
///
/// The default [plan] path never claims model inference. Use
/// [planFromVisionTrack] to attach a validated local-vision result; inference
/// is claimed only when that result itself reports a named runner and model.
final class AutoReframePlanner {
  const AutoReframePlanner();

  /// Width and height of the largest target-aspect crop in a unit source frame.
  CropWindow cropWindow({
    required AspectRatio sourceAspect,
    required AspectRatio targetAspect,
  }) => CropWindow.fit(source: sourceAspect, target: targetAspect);

  AutoReframePlan plan({
    AspectRatio? sourceAspect,
    required AspectRatio targetAspect,
    MotionTrackPath? path,
    required List<double> times,
    ReframeSmoothing? smoothing,
    double minimumConfidence = 0.5,
  }) {
    final source = sourceAspect ?? AdmittedAspects.source16x9;
    final smooth = smoothing ?? ReframeSmoothing.exponential(damping: 0.35);
    finite(minimumConfidence, 'minimumConfidence');
    if (minimumConfidence < 0 || minimumConfidence > 1) {
      throw ArgumentError('Invalid confidence threshold');
    }
    if (times.isEmpty) throw ArgumentError('Empty sample times');
    for (var i = 0; i < times.length; i++) {
      finite(times[i], 'time');
      if (times[i] < 0) throw ArgumentError('Negative time');
      if (i > 0 && times[i] <= times[i - 1]) {
        throw ArgumentError('Times must increase strictly');
      }
    }
    final window = CropWindow.fit(source: source, target: targetAspect);
    final halfW = window.width / 2, halfH = window.height / 2;
    MotionPoint? lastUsable;
    var usable = 0, held = 0;
    final desired = <({double x, double y})>[];
    for (final time in times) {
      var subject = MotionPoint(0.5, 0.5);
      if (path != null) {
        final binding = path.evaluate(
          time,
          minimumConfidence: minimumConfidence,
        );
        if (binding.usable) {
          subject = binding.sample.position;
          lastUsable = subject;
          usable++;
        } else if (lastUsable != null) {
          subject = lastUsable;
          held++;
        } else {
          held++;
        }
      }
      desired.add((x: subject.x - halfW, y: subject.y - halfH));
    }
    final origins = _smooth(desired, smooth);
    final keys = <CropKeyframe>[
      for (var i = 0; i < times.length; i++)
        CropKeyframe(
          time: times[i],
          rect: NormalizedRect(
            origins[i].x.clamp(0.0, 1.0 - window.width).toDouble(),
            origins[i].y.clamp(0.0, 1.0 - window.height).toDouble(),
            window.width,
            window.height,
          ),
        ),
    ];
    return _assemble(
      keys: keys,
      source: source,
      targetAspect: targetAspect,
      smoothing: smooth,
      path: path,
      usable: usable,
      held: held,
    );
  }

  /// Reframe from a local-vision track.
  ///
  /// Claims [AutoReframeMetadata.performsModelInference] only when [vision]
  /// is available, declares inference, names a runner and model, and carries
  /// at least one usable detection frame. Otherwise the planner falls back
  /// honestly: a path is still used when boxes exist, but inference is not
  /// claimed; if no path can be built, the crop is centered.
  AutoReframePlan planFromVisionTrack({
    AspectRatio? sourceAspect,
    required AspectRatio targetAspect,
    required VisionTrackResult vision,
    List<double>? times,
    ReframeSmoothing? smoothing,
    double minimumConfidence = 0.5,
  }) {
    final path = vision.tryToMotionTrackPath();
    final sampleTimes =
        times ??
        [
          for (final frame in vision.frames)
            if (frame.box != null) frame.timeSeconds,
        ];
    final basePlan = plan(
      sourceAspect: sourceAspect,
      targetAspect: targetAspect,
      path: path,
      times: sampleTimes.isEmpty ? const [0.0] : sampleTimes,
      smoothing: smoothing,
      minimumConfidence: minimumConfidence,
    );
    if (!vision.canClaimModelInference) {
      return basePlan;
    }
    final declaration =
        'Local vision inference by ${vision.runnerId} using ${vision.modelId}'
        '${vision.backend.isNotEmpty ? ' (${vision.backend})' : ''}.';
    return AutoReframePlan(
      keys: basePlan.keys,
      metadata: AutoReframeMetadata(
        sourceAspect: basePlan.metadata.sourceAspect,
        targetAspect: basePlan.metadata.targetAspect,
        suggestedExportResolution: basePlan.metadata.suggestedExportResolution,
        smoothing: basePlan.metadata.smoothing,
        driver: basePlan.metadata.driver,
        honesty: AutoReframeMetadata.localVisionHonesty,
        safeZonePlatforms: basePlan.metadata.safeZonePlatforms,
        performsModelInference: true,
        runnerId: vision.runnerId,
        modelId: vision.modelId,
        modelLicense: vision.modelLicense,
        backend: vision.backend,
        inferenceDeclaration: declaration,
        usableSampleCount: basePlan.metadata.usableSampleCount,
        heldUnusableCount: basePlan.metadata.heldUnusableCount,
      ),
    );
  }

  AutoReframePlan _assemble({
    required List<CropKeyframe> keys,
    required AspectRatio source,
    required AspectRatio targetAspect,
    required ReframeSmoothing smoothing,
    required MotionTrackPath? path,
    required int usable,
    required int held,
  }) {
    return AutoReframePlan(
      keys: keys,
      metadata: AutoReframeMetadata(
        sourceAspect: source,
        targetAspect: targetAspect,
        suggestedExportResolution: ExportResolutionSuggestion.forAspect(
          targetAspect,
        ),
        smoothing: smoothing,
        driver: path == null
            ? ReframeDriver.centeredFallback
            : ReframeDriver.motionTrackPath,
        honesty: AutoReframeMetadata.defaultHonesty,
        safeZonePlatforms: [
          for (final spec in PlatformSafeZoneSpec.all) spec.id.name,
        ],
        usableSampleCount: usable,
        heldUnusableCount: held,
      ),
    );
  }

  List<({double x, double y})> _smooth(
    List<({double x, double y})> desired,
    ReframeSmoothing smoothing,
  ) {
    switch (smoothing.kind) {
      case ReframeSmoothingKind.none:
        return List.of(desired);
      case ReframeSmoothingKind.exponentialDamping:
        final out = <({double x, double y})>[];
        var prev = desired.first;
        for (var i = 0; i < desired.length; i++) {
          if (i == 0) {
            out.add(desired[i]);
            prev = desired[i];
            continue;
          }
          final d = desired[i];
          final next = (
            x: smoothing.damping * prev.x + (1 - smoothing.damping) * d.x,
            y: smoothing.damping * prev.y + (1 - smoothing.damping) * d.y,
          );
          out.add(next);
          prev = next;
        }
        return out;
      case ReframeSmoothingKind.trailingWindow:
        final n = smoothing.windowSize;
        return [
          for (var i = 0; i < desired.length; i++)
            _average(desired.sublist(i - n + 1 < 0 ? 0 : i - n + 1, i + 1)),
        ];
    }
  }

  ({double x, double y}) _average(List<({double x, double y})> window) {
    var x = 0.0, y = 0.0;
    for (final p in window) {
      x += p.x;
      y += p.y;
    }
    return (x: x / window.length, y: y / window.length);
  }
}
