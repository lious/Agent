/// Deterministic deband planner.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import 'deband_codes.dart';
import 'deband_models.dart';
import 'deband_preset.dart';

/// Compiles a catalogued [DebandPreset] plus optional plane-threshold
/// / range / blur / coupling overrides into a deterministic FFmpeg
/// 7.1.5 `deband` graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, never imports `dart:io`, never launches FFmpeg, and
/// never invents a banding detection intensity. It never emits
/// `hqdn3d`, `nlmeans`, `unsharp`, `eq`, `curves`, `hue`,
/// `colorbalance`, `deflicker`, LUT, tone-map, look-match, optical
/// CPU looks, white-balance or `deblock` filters.
final class DebandPlanner {
  const DebandPlanner();

  /// Plan deband from [request] (and an optional already-resolved
  /// [preset]; when omitted the request preset id is used).
  DebandPlan plan(DebandRequest request, {DebandPreset? preset}) {
    final target = preset ?? DebandPreset.fromId(request.presetId);
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id.id}',
      );
    }

    final rawThr1 = request.planeThr1 ?? target.planeThr1;
    final rawThr2 = request.planeThr2 ?? target.planeThr2;
    final rawThr3 = request.planeThr3 ?? target.planeThr3;
    final rawThr4 = request.planeThr4 ?? target.planeThr4;
    final planeThr1 = clampDebandThreshold(rawThr1, 'planeThr1');
    final planeThr2 = clampDebandThreshold(rawThr2, 'planeThr2');
    final planeThr3 = clampDebandThreshold(rawThr3, 'planeThr3');
    final planeThr4 = clampDebandThreshold(rawThr4, 'planeThr4');
    final thresholdClamped =
        (rawThr1 - planeThr1).abs() > debandEpsilon ||
        (rawThr2 - planeThr2).abs() > debandEpsilon ||
        (rawThr3 - planeThr3).abs() > debandEpsilon ||
        (rawThr4 - planeThr4).abs() > debandEpsilon;

    final rawRange = request.range ?? target.range;
    final range = clampDebandRange(rawRange);
    final rangeClamped = range != rawRange;

    final blur = request.blur ?? target.blur;
    final coupling = request.coupling ?? target.coupling;

    final applyFilter = !target.reportOnly;

    return DebandPlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: applyFilter
          ? _compileFilter(
              planeThr1: planeThr1,
              planeThr2: planeThr2,
              planeThr3: planeThr3,
              planeThr4: planeThr4,
              range: range,
              blur: blur,
              coupling: coupling,
            )
          : '',
      filterNames: applyFilter ? const <String>['deband'] : const <String>[],
      planeThr1: planeThr1,
      planeThr2: planeThr2,
      planeThr3: planeThr3,
      planeThr4: planeThr4,
      range: range,
      blur: blur,
      coupling: coupling,
      thresholdClamped: thresholdClamped,
      rangeClamped: rangeClamped,
      appliedFilter: applyFilter,
      reportOnly: target.reportOnly,
      pixelsUnchanged: !applyFilter,
      frameCount: request.frameCount,
      diagnostics: _diagnostics(
        target: target,
        thresholdClamped: thresholdClamped,
        rangeClamped: rangeClamped,
        applyFilter: applyFilter,
        planeThr1: planeThr1,
        planeThr2: planeThr2,
        planeThr3: planeThr3,
        planeThr4: planeThr4,
        range: range,
        blur: blur,
        coupling: coupling,
      ),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DebandPlan planPreset(
    DebandPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    double? planeThr1,
    double? planeThr2,
    double? planeThr3,
    double? planeThr4,
    int? range,
    bool? blur,
    bool? coupling,
  }) {
    return plan(
      DebandRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        planeThr1: planeThr1,
        planeThr2: planeThr2,
        planeThr3: planeThr3,
        planeThr4: planeThr4,
        range: range,
        blur: blur,
        coupling: coupling,
      ),
    );
  }
}

/// Canonical FFmpeg 7.1.5 graph: long option names in help order of
/// the caller-controlled options (`1thr`, `2thr`, `3thr`, `4thr`,
/// `range`, `blur`, `coupling`). `direction` is omitted so FFmpeg
/// keeps its native `2*PI` default. Booleans are emitted as `1`/`0`.
String _compileFilter({
  required double planeThr1,
  required double planeThr2,
  required double planeThr3,
  required double planeThr4,
  required int range,
  required bool blur,
  required bool coupling,
}) =>
    'deband='
    '1thr=${formatCanonicalDouble(planeThr1)}:'
    '2thr=${formatCanonicalDouble(planeThr2)}:'
    '3thr=${formatCanonicalDouble(planeThr3)}:'
    '4thr=${formatCanonicalDouble(planeThr4)}:'
    'range=$range:'
    'blur=${blur ? 1 : 0}:'
    'coupling=${coupling ? 1 : 0}';

List<DebandDiagnostic> _diagnostics({
  required DebandPreset target,
  required bool thresholdClamped,
  required bool rangeClamped,
  required bool applyFilter,
  required double planeThr1,
  required double planeThr2,
  required double planeThr3,
  required double planeThr4,
  required int range,
  required bool blur,
  required bool coupling,
}) {
  final diagnostics = <DebandDiagnostic>[];
  if (thresholdClamped) {
    diagnostics.add(
      DebandDiagnostic(
        code: debandThresholdClamped,
        severity: DebandSeverity.warning,
        messageZh:
            '调用方平面阈值超出 [3e-05, 0.5]，已夹紧到本机 FFmpeg 7.1.5 合法范围，当前 1thr=$planeThr1，2thr=$planeThr2，3thr=$planeThr3，4thr=$planeThr4。',
        messageEn:
            'Caller plane threshold was outside [3e-05, 0.5] and was clamped into the native FFmpeg 7.1.5 range; resolved 1thr=$planeThr1, 2thr=$planeThr2, 3thr=$planeThr3, 4thr=$planeThr4.',
      ),
    );
  }
  if (rangeClamped) {
    diagnostics.add(
      DebandDiagnostic(
        code: debandRangeClamped,
        severity: DebandSeverity.warning,
        messageZh:
            '调用方 range 超出 [-65535, 65535]，已夹紧到文档化的 dart2js 安全窗口，当前 range=$range。',
        messageEn:
            'Caller range was outside [-65535, 65535] and was clamped into the documented dart2js-safe window; resolved range=$range.',
      ),
    );
  }
  if (target.reportOnly) {
    diagnostics.add(
      DebandDiagnostic(
        code: debandReportOnly,
        severity: DebandSeverity.info,
        messageZh: '仅报告预设不输出滤镜，也不改变像素；未伪造色带检测强度。',
        messageEn: 'The report-only preset emits no filter and leaves pixels unchanged; no banding detection intensity is invented.',
      ),
    );
  }
  if (applyFilter) {
    diagnostics.add(
      DebandDiagnostic(
        code: debandApplied,
        severity: DebandSeverity.info,
        messageZh:
            '已按调用方/预设阈值与范围规划确定性 FFmpeg deband 滤镜，未运行色带检测。blur=${blur ? 1 : 0}，coupling=${coupling ? 1 : 0}。',
        messageEn:
            'A deterministic FFmpeg deband filter was planned from the caller/preset thresholds and range; no banding detection was run. blur=${blur ? 1 : 0}, coupling=${coupling ? 1 : 0}.',
      ),
    );
  }
  return List<DebandDiagnostic>.unmodifiable(diagnostics);
}
