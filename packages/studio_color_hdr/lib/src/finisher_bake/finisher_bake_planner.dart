/// Deterministic color finisher-bake planner.
/// Web-safe: no `dart:io`.
library;

import 'package:studio_contracts/studio_contracts.dart';

import '../colorhold/colorhold_models.dart';
import '../colorhold/colorhold_planner.dart';
import '../exposure/exposure_models.dart';
import '../exposure/exposure_planner.dart';
import 'finisher_bake_codes.dart';
import 'finisher_bake_models.dart';
import 'finisher_bake_preset.dart';

/// Composes catalogued exposure / colorhold presets into a
/// deterministic export-bound FFmpeg 7.1.5 `filter_complex`.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports `dart:io`, never launches
/// FFmpeg, and never hand-writes a second `exposure=` /
/// `colorhold=` semantic. Child planners own those locked short
/// graphs; this planner only stitches and rewrites pads.
final class ColorFinisherBakePlanner {
  const ColorFinisherBakePlanner({
    this.exposurePlanner = const ExposurePlanner(),
    this.colorholdPlanner = const ColorholdPlanner(),
  });

  final ExposurePlanner exposurePlanner;
  final ColorholdPlanner colorholdPlanner;

  /// Plan a bake from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used, if any).
  ColorFinisherBakePlan plan(
    ColorFinisherBakeRequest request, {
    ColorFinisherBakePreset? preset,
  }) {
    ColorFinisherBakePreset? target = preset;
    if (preset != null &&
        request.presetId != null &&
        preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    if (target == null && request.presetId != null) {
      try {
        target = ColorFinisherBakePreset.fromId(request.presetId!);
      } on StudioException catch (error) {
        if (error.code == colorFinisherBakeUnknownPreset) {
          return _failedPlan(
            request: request,
            preset: null,
            requested: request.segmentPresetIds ?? const <String>[],
            skipped: const <String>[],
            errorCode: invalidBakeSpec,
            messageZh:
                '未知调色精修烘焙预设 “${request.presetId}”。已返回空烘焙图，不会伪造滤镜语义，也不会夹紧后发出滤镜。',
            messageEn:
                'Unknown color finisher-bake preset "${request.presetId}". An empty bake graph was returned; no filter semantics are invented and values are not clamped into a graph.',
          );
        }
        rethrow;
      }
    }

    if (target != null && target.reportOnly) {
      return ColorFinisherBakePlan(
        ok: true,
        request: request,
        preset: target,
        requestedSegmentPresetIds: const <String>[],
        appliedSegmentPresetIds: const <String>[],
        skippedSegmentPresetIds: const <String>[],
        segments: const <ColorFinisherBakeSegment>[],
        filterGraph: '',
        filterNames: const <String>[],
        appliedFilter: false,
        reportOnly: true,
        pixelsUnchanged: true,
        frameCount: request.frameCount,
        diagnostics: List<ColorFinisherBakeDiagnostic>.unmodifiable([
          ColorFinisherBakeDiagnostic(
            code: colorFinisherBakeReportOnly,
            severity: ColorFinisherBakeSeverity.info,
            messageZh:
                '仅报告烘焙预设不输出滤镜，也不改变像素；画幅=${request.width}x${request.height}。未伪造曝光测光或键色检测。',
            messageEn:
                'The report-only bake preset emits no filter and leaves pixels unchanged; frame=${request.width}x${request.height}. No exposure metering or key-color detection is invented.',
          ),
        ]),
      );
    }

    final requested = _resolveRequestedSegments(
      request: request,
      preset: target,
    );
    if (requested == null) {
      return _failedPlan(
        request: request,
        preset: target,
        requested: const <String>[],
        skipped: const <String>[],
        errorCode: insufficientBakeSpec,
        messageZh:
            '声明不完整：缺少可施加的调色段或已知烘焙预设。已返回空烘焙图，不会假装已烘焙。',
        messageEn:
            'Incomplete declaration: missing applicable color segments or a known bake preset. An empty bake graph was returned; nothing is pretended to have been baked.',
      );
    }

    // Validate segment ids and domain order before calling children.
    final orderError = _validateSegmentOrder(requested);
    if (orderError != null) {
      return _failedPlan(
        request: request,
        preset: target,
        requested: requested,
        skipped: const <String>[],
        errorCode: invalidBakeSpec,
        messageZh:
            '非法调色精修烘焙组合（$orderError）。已返回空烘焙图；域内顺序为 exposure → colorhold，不会静默交换。',
        messageEn:
            'Illegal color finisher-bake combination ($orderError). An empty bake graph was returned; in-domain order is exposure → colorhold and is not silently swapped.',
      );
    }

    final diagnostics = <ColorFinisherBakeDiagnostic>[];
    final pending = <_PendingSegment>[];
    final skipped = <String>[];

    for (final segmentId in requested) {
      ColorFinisherBakeSegmentFamily? family;
      try {
        family = tryResolveColorFinisherBakeSegmentFamily(segmentId);
      } on StudioException catch (error) {
        if (error.code == colorFinisherBakeUnknownPreset ||
            error.code == colorFinisherBakeInvalid) {
          return _failedPlan(
            request: request,
            preset: target,
            requested: requested,
            skipped: skipped,
            errorCode: invalidBakeSpec,
            messageZh:
                '未知或禁止的调色烘焙段 “$segmentId”。已返回空烘焙图，不会用 selectivecolor / eq / hue / vibrance / chromashift 冒充。',
            messageEn:
                'Unknown or forbidden color bake segment "$segmentId". An empty bake graph was returned; selectivecolor / eq / hue / vibrance / chromashift are never used as substitutes.',
          );
        }
        rethrow;
      }
      if (family == null) {
        skipped.add(segmentId);
        diagnostics.add(
          ColorFinisherBakeDiagnostic(
            code: colorFinisherBakeSegmentSkipped,
            severity: ColorFinisherBakeSeverity.info,
            messageZh: '已跳过仅报告段 “$segmentId”。',
            messageEn: 'Skipped report-only segment "$segmentId".',
          ),
        );
        continue;
      }

      final child = _planChildSegment(
        family: family,
        segmentId: segmentId,
        request: request,
      );
      if (!_isAppliedChild(child)) {
        skipped.add(segmentId);
        diagnostics.add(
          ColorFinisherBakeDiagnostic(
            code: colorFinisherBakeSegmentSkipped,
            severity: ColorFinisherBakeSeverity.info,
            messageZh:
                '已跳过空图/不足规格/失败段 “$segmentId”（child ok=${child.ok}, reportOnly=${child.reportOnly}）。',
            messageEn:
                'Skipped empty / insufficient / failed segment "$segmentId" (child ok=${child.ok}, reportOnly=${child.reportOnly}).',
          ),
        );
        continue;
      }
      pending.add(
        _PendingSegment(
          segmentId: segmentId,
          family: family,
          sourceGraph: child.filterGraph,
          filterNames: child.filterNames,
        ),
      );
    }

    if (pending.isEmpty) {
      return _failedPlan(
        request: request,
        preset: target,
        requested: requested,
        skipped: skipped,
        errorCode: insufficientBakeSpec,
        messageZh:
            '全部候选调色段均被跳过（report_only / 空图 / 不足规格）。已返回空烘焙图，不会假装已烘焙。',
        messageEn:
            'Every candidate color segment was skipped (report_only / empty graph / insufficient). An empty bake graph was returned; nothing is pretended to have been baked.',
        extraDiagnostics: diagnostics,
      );
    }

    final rewritten = <ColorFinisherBakeSegment>[];
    final parts = <String>[];
    final names = <String>[];
    for (var i = 0; i < pending.length; i++) {
      final item = pending[i];
      final inputPad = i == 0
          ? colorFinisherBakeInputPad
          : '$colorFinisherBakePadPrefix${i - 1}';
      final outputPad = i == pending.length - 1
          ? colorFinisherBakeOutputPad
          : '$colorFinisherBakePadPrefix$i';
      final piece = rewriteColorFinisherBakePads(
        sourceGraph: item.sourceGraph,
        inputPad: inputPad,
        outputPad: outputPad,
      );
      parts.add(piece);
      names.addAll(item.filterNames);
      rewritten.add(
        ColorFinisherBakeSegment(
          segmentPresetId: item.segmentId,
          family: item.family,
          sourceFilterGraph: item.sourceGraph,
          rewrittenFilterGraph: piece,
          filterNames: item.filterNames,
        ),
      );
    }

    final graph = parts.join(';');
    diagnostics.add(
      ColorFinisherBakeDiagnostic(
        code: colorFinisherBakeApplied,
        severity: ColorFinisherBakeSeverity.info,
        messageZh:
            '已按锁定顺序串接 ${rewritten.length} 个已落地调色规划器短图并重写 pad，终点为 [$colorFinisherBakeOutputPad]。未手写第二套 exposure=/colorhold= 语义，也未拉起 FFmpeg。',
        messageEn:
            'Stitched ${rewritten.length} already-landed color planner short graphs with rewritten pads; endpoint is [$colorFinisherBakeOutputPad]. No second exposure=/colorhold= semantic was hand-written and FFmpeg was not launched.',
      ),
    );

    return ColorFinisherBakePlan(
      ok: true,
      request: request,
      preset: target,
      requestedSegmentPresetIds: requested,
      appliedSegmentPresetIds: [
        for (final item in rewritten) item.segmentPresetId,
      ],
      skippedSegmentPresetIds: skipped,
      segments: rewritten,
      filterGraph: graph,
      filterNames: names,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      frameCount: request.frameCount,
      diagnostics: List<ColorFinisherBakeDiagnostic>.unmodifiable(
        diagnostics,
      ),
    );
  }

  /// Convenience: plan one of the catalogued bake-chain presets by id.
  ColorFinisherBakePlan planPreset(
    ColorFinisherBakePresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    List<String>? segmentPresetIds,
  }) {
    return plan(
      ColorFinisherBakeRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        segmentPresetIds: segmentPresetIds,
      ),
    );
  }

  List<String>? _resolveRequestedSegments({
    required ColorFinisherBakeRequest request,
    required ColorFinisherBakePreset? preset,
  }) {
    if (request.segmentPresetIds != null) {
      return List<String>.from(request.segmentPresetIds!);
    }
    if (preset != null) {
      return List<String>.from(preset.segmentPresetIds);
    }
    return null;
  }

  String? _validateSegmentOrder(List<String> requested) {
    var seenColorhold = false;
    for (final segmentId in requested) {
      ColorFinisherBakeSegmentFamily? family;
      try {
        family = tryResolveColorFinisherBakeSegmentFamily(segmentId);
      } on StudioException {
        // Unknown ids are handled in the main loop so diagnostics
        // can name the offending segment; order validation only
        // cares about known families.
        continue;
      }
      if (family == null) continue;
      if (family == ColorFinisherBakeSegmentFamily.colorhold) {
        seenColorhold = true;
      } else if (seenColorhold &&
          family == ColorFinisherBakeSegmentFamily.exposure) {
        return 'colorhold before exposure';
      }
    }
    return null;
  }

  _ChildPlanView _planChildSegment({
    required ColorFinisherBakeSegmentFamily family,
    required String segmentId,
    required ColorFinisherBakeRequest request,
  }) {
    switch (family) {
      case ColorFinisherBakeSegmentFamily.exposure:
        final plan = exposurePlanner.plan(
          ExposureRequest(
            width: request.width,
            height: request.height,
            frameRate: request.frameRate,
            durationSeconds: request.durationSeconds,
            presetId: segmentId,
          ),
        );
        return _ChildPlanView(
          ok: plan.ok,
          reportOnly: plan.reportOnly,
          appliedFilter: plan.appliedFilter,
          filterGraph: plan.filterGraph,
          filterNames: plan.filterNames,
        );
      case ColorFinisherBakeSegmentFamily.colorhold:
        final plan = colorholdPlanner.plan(
          ColorholdRequest(
            width: request.width,
            height: request.height,
            frameRate: request.frameRate,
            durationSeconds: request.durationSeconds,
            presetId: segmentId,
          ),
        );
        return _ChildPlanView(
          ok: plan.ok,
          reportOnly: plan.reportOnly,
          appliedFilter: plan.appliedFilter,
          filterGraph: plan.filterGraph,
          filterNames: plan.filterNames,
        );
    }
  }
}

/// Rewrite a child planner's labeled short graph so it consumes
/// [inputPad] and produces [outputPad]. The child graph must start
/// with `[0:v]` and end with `[vout]`; the filter body (including
/// any colorhold `format=gbrp,…,format=yuv420p` sandwich) is kept
/// intact.
String rewriteColorFinisherBakePads({
  required String sourceGraph,
  required String inputPad,
  required String outputPad,
}) {
  const leading = '[0:v]';
  const trailing = '[vout]';
  if (!sourceGraph.startsWith(leading) ||
      !sourceGraph.endsWith(trailing)) {
    throw ArgumentError.value(
      sourceGraph,
      'sourceGraph',
      'must start with [0:v] and end with [vout]',
    );
  }
  final body = sourceGraph.substring(
    leading.length,
    sourceGraph.length - trailing.length,
  );
  return '[$inputPad]$body[$outputPad]';
}

bool _isAppliedChild(_ChildPlanView child) {
  return child.ok &&
      child.appliedFilter &&
      !child.reportOnly &&
      child.filterGraph.isNotEmpty;
}

ColorFinisherBakePlan _failedPlan({
  required ColorFinisherBakeRequest request,
  required ColorFinisherBakePreset? preset,
  required List<String> requested,
  required List<String> skipped,
  required String errorCode,
  required String messageZh,
  required String messageEn,
  List<ColorFinisherBakeDiagnostic> extraDiagnostics =
      const <ColorFinisherBakeDiagnostic>[],
}) {
  return ColorFinisherBakePlan(
    ok: false,
    errorCode: errorCode,
    request: request,
    preset: preset,
    requestedSegmentPresetIds: requested,
    appliedSegmentPresetIds: const <String>[],
    skippedSegmentPresetIds: skipped,
    segments: const <ColorFinisherBakeSegment>[],
    filterGraph: '',
    filterNames: const <String>[],
    appliedFilter: false,
    reportOnly: false,
    pixelsUnchanged: true,
    frameCount: request.frameCount,
    diagnostics: List<ColorFinisherBakeDiagnostic>.unmodifiable([
      ...extraDiagnostics,
      ColorFinisherBakeDiagnostic(
        code: errorCode,
        severity: ColorFinisherBakeSeverity.error,
        messageZh: messageZh,
        messageEn: messageEn,
      ),
    ]),
  );
}

final class _PendingSegment {
  const _PendingSegment({
    required this.segmentId,
    required this.family,
    required this.sourceGraph,
    required this.filterNames,
  });

  final String segmentId;
  final ColorFinisherBakeSegmentFamily family;
  final String sourceGraph;
  final List<String> filterNames;
}

final class _ChildPlanView {
  const _ChildPlanView({
    required this.ok,
    required this.reportOnly,
    required this.appliedFilter,
    required this.filterGraph,
    required this.filterNames,
  });

  final bool ok;
  final bool reportOnly;
  final bool appliedFilter;
  final String filterGraph;
  final List<String> filterNames;
}
