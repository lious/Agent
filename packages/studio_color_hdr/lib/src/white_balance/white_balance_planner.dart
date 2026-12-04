/// Deterministic kelvin white-balance apply planner.
/// Web-safe: no `dart:io`.
library;

import '../optical/optical_json.dart';
import 'white_balance_codes.dart';
import 'white_balance_models.dart';
import 'white_balance_preset.dart';

/// Compiles a catalogued [WhiteBalancePreset] plus optional Kelvin /
/// mix / pl overrides into a deterministic FFmpeg 7.1.5
/// `colortemperature` graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, never imports `dart:io`, and never invents an AWB
/// detection timestamp. It never emits `colorbalance`, LUT, `eq`,
/// look-match recipe markdown, optical CPU looks, denoise or
/// deflicker filters.
final class WhiteBalancePlanner {
  const WhiteBalancePlanner();

  /// Plan white-balance from [request] (and an optional already-
  /// resolved [preset]; when omitted the request preset id is used).
  WhiteBalancePlan plan(
    WhiteBalanceRequest request, {
    WhiteBalancePreset? preset,
  }) {
    final target = preset ?? WhiteBalancePreset.fromId(request.presetId);
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${target.id.id}',
      );
    }

    final rawKelvin = request.temperatureKelvin ?? target.temperatureKelvin;
    final temperature = clampWhiteBalanceKelvin(rawKelvin);
    final kelvinClamped =
        (rawKelvin - temperature).abs() > whiteBalanceEpsilon;

    final rawMix = request.mix ?? target.mix;
    final mix = clampWhiteBalanceMixPl(rawMix, 'mix');
    final rawPl = request.pl ?? target.pl;
    final pl = clampWhiteBalanceMixPl(rawPl, 'pl');
    final mixPlClamped =
        (rawMix - mix).abs() > whiteBalanceEpsilon ||
        (rawPl - pl).abs() > whiteBalanceEpsilon;

    final applyFilter = !target.reportOnly;

    return WhiteBalancePlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: applyFilter
          ? _compileFilter(
              temperatureKelvin: temperature,
              mix: mix,
              pl: pl,
            )
          : '',
      filterNames: applyFilter
          ? const <String>['colortemperature']
          : const <String>[],
      temperatureKelvin: temperature,
      mix: mix,
      pl: pl,
      kelvinClamped: kelvinClamped,
      mixPlClamped: mixPlClamped,
      appliedFilter: applyFilter,
      reportOnly: target.reportOnly,
      pixelsUnchanged: !applyFilter,
      frameCount: request.frameCount,
      diagnostics: _diagnostics(
        target: target,
        kelvinClamped: kelvinClamped,
        mixPlClamped: mixPlClamped,
        applyFilter: applyFilter,
        temperatureKelvin: temperature,
      ),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  WhiteBalancePlan planPreset(
    WhiteBalancePresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    double? temperatureKelvin,
    double? mix,
    double? pl,
  }) {
    return plan(
      WhiteBalanceRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        temperatureKelvin: temperatureKelvin,
        mix: mix,
        pl: pl,
      ),
    );
  }
}

/// Canonical FFmpeg 7.1.5 graph: long option names in help order
/// (`temperature`, then `mix`, then `pl`).
String _compileFilter({
  required double temperatureKelvin,
  required double mix,
  required double pl,
}) =>
    'colortemperature='
    'temperature=${formatCanonicalDouble(temperatureKelvin)}:'
    'mix=${formatCanonicalDouble(mix)}:'
    'pl=${formatCanonicalDouble(pl)}';

List<WhiteBalanceDiagnostic> _diagnostics({
  required WhiteBalancePreset target,
  required bool kelvinClamped,
  required bool mixPlClamped,
  required bool applyFilter,
  required double temperatureKelvin,
}) {
  final diagnostics = <WhiteBalanceDiagnostic>[];
  if (kelvinClamped) {
    diagnostics.add(
      WhiteBalanceDiagnostic(
        code: whiteBalanceKelvinClamped,
        severity: WhiteBalanceSeverity.warning,
        messageZh:
            '调用方开尔文超出 FFmpeg 合法范围，已夹紧到 [$whiteBalanceMinKelvin, $whiteBalanceMaxKelvin]，当前为 $temperatureKelvin K。',
        messageEn:
            'Caller Kelvin was outside the FFmpeg-legal range and was clamped into [$whiteBalanceMinKelvin, $whiteBalanceMaxKelvin]; resolved value is $temperatureKelvin K.',
      ),
    );
  }
  if (mixPlClamped) {
    diagnostics.add(
      WhiteBalanceDiagnostic(
        code: whiteBalanceMixPlClamped,
        severity: WhiteBalanceSeverity.warning,
        messageZh: '调用方 mix/pl 超出 [0, 1]，已夹紧到合法范围。',
        messageEn:
            'Caller mix/pl was outside [0, 1] and was clamped into the legal range.',
      ),
    );
  }
  if (target.reportOnly) {
    diagnostics.add(
      WhiteBalanceDiagnostic(
        code: whiteBalanceReportOnly,
        severity: WhiteBalanceSeverity.info,
        messageZh: '仅报告预设不输出滤镜，也不改变像素；未伪造自动白平衡检测时间戳。',
        messageEn:
            'The report-only preset emits no filter and leaves pixels unchanged; no AWB detection timestamp is invented.',
      ),
    );
  }
  if (applyFilter) {
    diagnostics.add(
      WhiteBalanceDiagnostic(
        code: whiteBalanceApplied,
        severity: WhiteBalanceSeverity.info,
        messageZh:
            '已按调用方/预设开尔文规划确定性 FFmpeg colortemperature 滤镜，未运行 AWB 检测。',
        messageEn:
            'A deterministic FFmpeg colortemperature filter was planned from the caller/preset Kelvin; no AWB detection was run.',
      ),
    );
  }
  return List<WhiteBalanceDiagnostic>.unmodifiable(diagnostics);
}
