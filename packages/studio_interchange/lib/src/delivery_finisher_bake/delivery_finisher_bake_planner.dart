/// Deterministic delivery finisher bake graph composer.
/// Web-safe: no dart:io.
///
/// This planner only stitches locked short graphs from already-
/// landed delivery planners in this package (crop / scale /
/// fillborders / black pad). It does not hand-write a second set of
/// `crop=` / `tpad=` / `scale=` semantics, does not emit
/// `stop_mode=clone`, does not modify freeze_hold, and does not
/// substitute letterbox_crop / social_fit. Domain order is geometry
/// first, then black pad — reversing that returns
/// [DeliveryFinisherBakeIssueCode.invalidBakeSpec] and an empty
/// graph (never auto-reordered). report_only / empty / insufficient
/// child segments are skipped; when every segment is skipped the
/// planner returns
/// [DeliveryFinisherBakeIssueCode.insufficientBakeSpec] and an
/// empty graph — never a passthrough of the source as a successful
/// bake. Intermediate pads are rewritten (`v1`…); the final pad is
/// always `[vout]`. The planner itself never launches FFmpeg.
library;

import '../delivery_black_pad/delivery_black_pad.dart';
import '../delivery_crop/delivery_crop.dart';
import '../delivery_fillborders/delivery_fillborders.dart';
import '../delivery_scale/delivery_scale.dart';
import 'delivery_finisher_bake_config.dart';
import 'delivery_finisher_bake_models.dart';
import 'delivery_finisher_bake_plan.dart';

/// Compiles a [DeliveryFinisherBakeRequest] into a deterministic
/// [DeliveryFinisherBakePlan].
///
/// Repeated calls with equal input are byte-identical. The planner
/// never mutates its inputs, never reads the clock, never uses a
/// RNG, never imports `dart:io`, never invents crop/tpad tokens,
/// and never launches FFmpeg.
final class DeliveryFinisherBakePlanner {
  /// Creates a stateless planner.
  const DeliveryFinisherBakePlanner();

  static const DeliveryCropPlanner _cropPlanner = DeliveryCropPlanner();
  static const DeliveryScalePlanner _scalePlanner = DeliveryScalePlanner();
  static const DeliveryFillbordersPlanner _fillbordersPlanner =
      DeliveryFillbordersPlanner();
  static const DeliveryBlackPadPlanner _blackPadPlanner =
      DeliveryBlackPadPlanner();

  /// Plan a delivery finisher bake graph from [request] (and an
  /// optional already-resolved [preset]; when omitted the request
  /// preset id is used).
  DeliveryFinisherBakePlan plan(
    DeliveryFinisherBakeRequest request, {
    DeliveryFinisherBakePreset? preset,
  }) {
    final target = preset ?? DeliveryFinisherBakePreset.fromId(request.presetId);
    if (preset != null && preset.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id}',
      );
    }
    final config = DeliveryFinisherBakeConfig.fromPreset(target);
    final issues = <DeliveryFinisherBakeIssue>[];

    final usedPresetSegments = !request.hasExplicitSegmentIds;
    final rawSegments = request.segmentIds ?? target.defaultSegmentIds;

    if (rawSegments.isEmpty) {
      issues.add(
        _insufficient(
          'No delivery bake segment list was provided. This planner '
          'does not invent a bake chain, does not treat an empty '
          'segment list as a successful bake, and will not pass the '
          'source through as if it were finished for delivery.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    for (final id in rawSegments) {
      if (deliveryFinisherBakeSegmentKind(id) == null) {
        issues.add(
          _invalid(
            'Unknown delivery segment id "$id". This planner only '
            'composes already-landed crop / scale / fillborders / '
            'black-pad presets (plus report_only skips) and will '
            'not invent a substitute segment.',
            details: <String, Object?>{
              'presetId': target.id,
              'reason': 'unknown segment id',
              'segmentId': id,
            },
          ),
        );
        return _rejected(request, config, issues);
      }
    }

    if (deliveryFinisherBakeHasInvalidGeometryPadOrder(rawSegments)) {
      issues.add(
        _invalid(
          'Black pad must follow geometry (scale / crop / '
          'fillborders). Emitting black pad before crop is '
          'invalidBakeSpec — this planner does not clamp or '
          'auto-reorder a caller-invalid sequence into a success.',
          details: <String, Object?>{
            'presetId': target.id,
            'reason': 'black pad before geometry',
            'segmentIds': rawSegments,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    if (usedPresetSegments) {
      issues.add(
        DeliveryFinisherBakeIssue(
          code: DeliveryFinisherBakeIssueCode.bakeFromPresetDefaults,
          severity: DeliveryFinisherBakeIssueSeverity.info,
          message:
              'The delivery finisher bake segment chain was taken '
              'from preset "${target.id}" locked defaults '
              '(${rawSegments.join(" → ")}) and written into the '
              'plan.',
          details: <String, Object?>{
            'defaultSegmentIds': rawSegments,
            'presetId': target.id,
          },
        ),
      );
    }

    // report_only bake preset with a non-empty explicit segment
    // list is still allowed to plan those segments; the catalogued
    // report_only default is empty and already rejected above.
    if (!target.emitsBakeGraph && usedPresetSegments) {
      // Unreachable: report_only defaults are empty and rejected.
      // Keep a defensive empty OK path for symmetry with siblings.
      return DeliveryFinisherBakePlan(
        ok: true,
        request: request,
        config: config,
        filterGraph: '',
        outputPixelFormat: request.outputPixelFormat,
        applied: null,
        issues: issues,
        filterNames: const <String>[],
      );
    }

    var currentWidth = request.width;
    var currentHeight = request.height;
    var currentDurationMs = request.durationMs;
    final appliedSegments = <PlannedDeliveryFinisherBakeSegment>[];
    final skipped = <String>[];

    for (final segmentId in rawSegments) {
      final kind = deliveryFinisherBakeSegmentKind(segmentId)!;
      if (kind == DeliveryFinisherBakeSegmentKind.skip) {
        skipped.add(segmentId);
        continue;
      }

      final planned = _planChildSegment(
        segmentId: segmentId,
        kind: kind,
        width: currentWidth,
        height: currentHeight,
        fps: request.fps,
        durationMs: currentDurationMs,
        outputPixelFormat: request.outputPixelFormat,
      );

      if (planned.outcome == _ChildOutcome.skip) {
        skipped.add(segmentId);
        continue;
      }
      if (planned.outcome == _ChildOutcome.invalid) {
        issues.add(
          _invalid(
            planned.message ??
                'Segment "$segmentId" was rejected by its landed '
                    'planner as invalid. The bake does not clamp or '
                    'substitute another filter.',
            details: <String, Object?>{
              'presetId': target.id,
              'reason': 'child invalid',
              'segmentId': segmentId,
              if (planned.childIssueCodes != null)
                'childIssueCodes': planned.childIssueCodes,
            },
          ),
        );
        return _rejected(request, config, issues);
      }

      final segment = planned.segment!;
      appliedSegments.add(segment);
      currentWidth = segment.outputWidth;
      currentHeight = segment.outputHeight;
      currentDurationMs = segment.outputDurationMs;
    }

    if (appliedSegments.isEmpty) {
      issues.add(
        _insufficient(
          'Every delivery bake segment was skipped '
          '(report_only / empty / insufficient child). This '
          'planner will not pass the source through as a '
          'successful bake.',
          details: <String, Object?>{
            'presetId': target.id,
            'segmentIds': rawSegments,
            'skippedSegmentIds': skipped,
          },
        ),
      );
      return _rejected(request, config, issues);
    }

    final cores = [
      for (final segment in appliedSegments) segment.coreFilter,
    ];
    final graph = deliveryFinisherBakeStitchCores(cores);
    if (graph.contains('stop_mode=clone')) {
      issues.add(
        _invalid(
          'Refusing to emit stop_mode=clone. Delivery black pad '
          'only allows stop_mode=add; clone remains freeze_hold '
          'territory.',
          details: <String, Object?>{'presetId': target.id},
        ),
      );
      return _rejected(request, config, issues);
    }

    final filterNames = <String>[
      for (final segment in appliedSegments) ...segment.filterNames,
    ];

    final applied = PlannedDeliveryFinisherBake(
      sourceWidth: request.width,
      sourceHeight: request.height,
      sourceDurationMs: request.durationMs,
      segmentIds: rawSegments,
      segments: appliedSegments,
      outputWidth: currentWidth,
      outputHeight: currentHeight,
      outputDurationMs: currentDurationMs,
      fromPresetDefaults: usedPresetSegments,
    );

    return DeliveryFinisherBakePlan(
      ok: true,
      request: request,
      config: config,
      filterGraph: graph,
      outputPixelFormat: request.outputPixelFormat,
      applied: applied,
      issues: issues,
      filterNames: filterNames,
    );
  }

  /// Convenience: plan one of the catalogued bake presets by id.
  DeliveryFinisherBakePlan planPreset(
    DeliveryFinisherBakePreset preset, {
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    List<String>? segmentIds,
    String outputPixelFormat = deliveryFinisherBakeDefaultOutputPixelFormat,
  }) {
    return plan(
      DeliveryFinisherBakeRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: preset.id,
        segmentIds: segmentIds,
        outputPixelFormat: outputPixelFormat,
      ),
      preset: preset,
    );
  }

  _ChildPlanResult _planChildSegment({
    required String segmentId,
    required DeliveryFinisherBakeSegmentKind kind,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String outputPixelFormat,
  }) {
    switch (kind) {
      case DeliveryFinisherBakeSegmentKind.geometry:
        if (segmentId.startsWith('crop_')) {
          return _fromCrop(
            segmentId: segmentId,
            width: width,
            height: height,
            fps: fps,
            durationMs: durationMs,
            outputPixelFormat: outputPixelFormat,
          );
        }
        if (segmentId.startsWith('scale_')) {
          return _fromScale(
            segmentId: segmentId,
            width: width,
            height: height,
            fps: fps,
            durationMs: durationMs,
            outputPixelFormat: outputPixelFormat,
          );
        }
        if (segmentId.startsWith('fill_')) {
          return _fromFillborders(
            segmentId: segmentId,
            width: width,
            height: height,
            fps: fps,
            durationMs: durationMs,
            outputPixelFormat: outputPixelFormat,
          );
        }
        return _ChildPlanResult.invalid(
          'Unsupported geometry segment "$segmentId".',
        );
      case DeliveryFinisherBakeSegmentKind.blackPad:
        return _fromBlackPad(
          segmentId: segmentId,
          width: width,
          height: height,
          fps: fps,
          durationMs: durationMs,
          outputPixelFormat: outputPixelFormat,
        );
      case DeliveryFinisherBakeSegmentKind.skip:
        return _ChildPlanResult.skip();
    }
  }

  _ChildPlanResult _fromCrop({
    required String segmentId,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String outputPixelFormat,
  }) {
    final plan = _cropPlanner.plan(
      DeliveryCropRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: segmentId,
        outputPixelFormat: outputPixelFormat,
      ),
    );
    if (!plan.ok || plan.filterGraph.isEmpty) {
      if (plan.invalidCropIssue != null) {
        return _ChildPlanResult.invalid(
          plan.invalidCropIssue!.message,
          childIssueCodes: [
            for (final issue in plan.issues) issue.code.id,
          ],
        );
      }
      return _ChildPlanResult.skip(
        childIssueCodes: [
          for (final issue in plan.issues) issue.code.id,
        ],
      );
    }
    final applied = plan.applied!;
    return _ChildPlanResult.apply(
      PlannedDeliveryFinisherBakeSegment(
        segmentId: segmentId,
        kind: DeliveryFinisherBakeSegmentKind.geometry,
        childFilterGraph: plan.filterGraph,
        coreFilter: deliveryFinisherBakeExtractCoreFilter(plan.filterGraph),
        inputWidth: width,
        inputHeight: height,
        outputWidth: applied.outputWidth,
        outputHeight: applied.outputHeight,
        outputDurationMs: durationMs,
        filterNames: plan.filterNames,
      ),
    );
  }

  _ChildPlanResult _fromScale({
    required String segmentId,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String outputPixelFormat,
  }) {
    final plan = _scalePlanner.plan(
      DeliveryScaleRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: segmentId,
        outputPixelFormat: outputPixelFormat,
      ),
    );
    if (!plan.ok || plan.filterGraph.isEmpty) {
      if (plan.invalidScaleIssue != null) {
        return _ChildPlanResult.invalid(
          plan.invalidScaleIssue!.message,
          childIssueCodes: [
            for (final issue in plan.issues) issue.code.id,
          ],
        );
      }
      return _ChildPlanResult.skip(
        childIssueCodes: [
          for (final issue in plan.issues) issue.code.id,
        ],
      );
    }
    // Preserve ADR 0533: child graph already writes flags= + setsar=1.
    final applied = plan.applied!;
    return _ChildPlanResult.apply(
      PlannedDeliveryFinisherBakeSegment(
        segmentId: segmentId,
        kind: DeliveryFinisherBakeSegmentKind.geometry,
        childFilterGraph: plan.filterGraph,
        coreFilter: deliveryFinisherBakeExtractCoreFilter(plan.filterGraph),
        inputWidth: width,
        inputHeight: height,
        outputWidth: applied.outputWidth,
        outputHeight: applied.outputHeight,
        outputDurationMs: durationMs,
        filterNames: plan.filterNames,
      ),
    );
  }

  _ChildPlanResult _fromFillborders({
    required String segmentId,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String outputPixelFormat,
  }) {
    final plan = _fillbordersPlanner.plan(
      DeliveryFillbordersRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: segmentId,
        outputPixelFormat: outputPixelFormat,
      ),
    );
    if (!plan.ok || plan.filterGraph.isEmpty) {
      if (plan.invalidFillbordersIssue != null) {
        return _ChildPlanResult.invalid(
          plan.invalidFillbordersIssue!.message,
          childIssueCodes: [
            for (final issue in plan.issues) issue.code.id,
          ],
        );
      }
      return _ChildPlanResult.skip(
        childIssueCodes: [
          for (final issue in plan.issues) issue.code.id,
        ],
      );
    }
    final applied = plan.applied!;
    return _ChildPlanResult.apply(
      PlannedDeliveryFinisherBakeSegment(
        segmentId: segmentId,
        kind: DeliveryFinisherBakeSegmentKind.geometry,
        childFilterGraph: plan.filterGraph,
        coreFilter: deliveryFinisherBakeExtractCoreFilter(plan.filterGraph),
        inputWidth: width,
        inputHeight: height,
        outputWidth: applied.outputWidth,
        outputHeight: applied.outputHeight,
        outputDurationMs: durationMs,
        filterNames: plan.filterNames,
      ),
    );
  }

  _ChildPlanResult _fromBlackPad({
    required String segmentId,
    required int width,
    required int height,
    required double fps,
    required int durationMs,
    required String outputPixelFormat,
  }) {
    final plan = _blackPadPlanner.plan(
      DeliveryBlackPadRequest(
        width: width,
        height: height,
        fps: fps,
        durationMs: durationMs,
        presetId: segmentId,
        outputPixelFormat: outputPixelFormat,
      ),
    );
    if (!plan.ok || plan.filterGraph.isEmpty) {
      if (plan.invalidBlackPadIssue != null) {
        return _ChildPlanResult.invalid(
          plan.invalidBlackPadIssue!.message,
          childIssueCodes: [
            for (final issue in plan.issues) issue.code.id,
          ],
        );
      }
      return _ChildPlanResult.skip(
        childIssueCodes: [
          for (final issue in plan.issues) issue.code.id,
        ],
      );
    }
    final applied = plan.applied!;
    return _ChildPlanResult.apply(
      PlannedDeliveryFinisherBakeSegment(
        segmentId: segmentId,
        kind: DeliveryFinisherBakeSegmentKind.blackPad,
        childFilterGraph: plan.filterGraph,
        coreFilter: deliveryFinisherBakeExtractCoreFilter(plan.filterGraph),
        inputWidth: width,
        inputHeight: height,
        outputWidth: applied.sourceWidth,
        outputHeight: applied.sourceHeight,
        outputDurationMs: applied.outputDurationMs,
        filterNames: plan.filterNames,
      ),
    );
  }

  DeliveryFinisherBakeIssue _insufficient(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryFinisherBakeIssue(
      code: DeliveryFinisherBakeIssueCode.insufficientBakeSpec,
      severity: DeliveryFinisherBakeIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryFinisherBakeIssue _invalid(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    return DeliveryFinisherBakeIssue(
      code: DeliveryFinisherBakeIssueCode.invalidBakeSpec,
      severity: DeliveryFinisherBakeIssueSeverity.error,
      message: message,
      details: details,
    );
  }

  DeliveryFinisherBakePlan _rejected(
    DeliveryFinisherBakeRequest request,
    DeliveryFinisherBakeConfig config,
    List<DeliveryFinisherBakeIssue> issues,
  ) {
    return DeliveryFinisherBakePlan(
      ok: false,
      request: request,
      config: config,
      filterGraph: '',
      outputPixelFormat: request.outputPixelFormat,
      applied: null,
      issues: issues,
      filterNames: const <String>[],
    );
  }
}

enum _ChildOutcome { apply, skip, invalid }

final class _ChildPlanResult {
  const _ChildPlanResult._({
    required this.outcome,
    this.segment,
    this.message,
    this.childIssueCodes,
  });

  factory _ChildPlanResult.apply(PlannedDeliveryFinisherBakeSegment segment) =>
      _ChildPlanResult._(outcome: _ChildOutcome.apply, segment: segment);

  factory _ChildPlanResult.skip({List<String>? childIssueCodes}) =>
      _ChildPlanResult._(
        outcome: _ChildOutcome.skip,
        childIssueCodes: childIssueCodes,
      );

  factory _ChildPlanResult.invalid(
    String message, {
    List<String>? childIssueCodes,
  }) =>
      _ChildPlanResult._(
        outcome: _ChildOutcome.invalid,
        message: message,
        childIssueCodes: childIssueCodes,
      );

  final _ChildOutcome outcome;
  final PlannedDeliveryFinisherBakeSegment? segment;
  final String? message;
  final List<String>? childIssueCodes;
}
