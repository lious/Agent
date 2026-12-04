/// Deterministic exposure-compensation planner.
/// Web-safe: no `dart:io`.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'exposure_codes.dart';
import 'exposure_models.dart';
import 'exposure_preset.dart';

/// Compiles a catalogued [ExposurePreset] or caller-declared
/// `exposure` / `black` into a deterministic FFmpeg 7.1.5
/// `exposure` graph.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports `dart:io`, never launches
/// FFmpeg, and never invents an automatic exposure meter. It never
/// emits `eq`, `vibrance`, `curves`, `hue`, `colorbalance`, a bare
/// `exposure`, `format=yuv420p` or `enable=`, and it never shares
/// state keys with `chromaShift*`, `chromaNr*` or `denoise*`.
final class ExposurePlanner {
  const ExposurePlanner();

  /// Plan exposure compensation from [request] (and an optional
  /// already-resolved [preset]; when omitted the request preset id
  /// is used, if any).
  ExposurePlan plan(
    ExposureRequest request, {
    ExposurePreset? preset,
  }) {
    ExposurePreset? target = preset;
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    if (target == null && request.presetId != null) {
      try {
        target = ExposurePreset.fromId(request.presetId!);
      } on StudioException catch (error) {
        if (error.code == exposureUnknownPreset) {
          return _failedPlan(
            request: request,
            preset: null,
            exposure: request.exposure,
            black: request.black,
            errorCode: invalidExposureSpec,
            messageZh:
                '未知曝光补偿预设 “${request.presetId}”。已返回空滤镜图，不会伪造自动测光，也不会夹紧后发出滤镜。',
            messageEn:
                'Unknown exposure preset "${request.presetId}". An empty filter graph was returned; no automatic exposure metering is invented and values are not clamped into a graph.',
          );
        }
        rethrow;
      }
    }

    final declaredAny =
        request.exposure != null || request.black != null;

    if (target == null && !declaredAny) {
      return _failedPlan(
        request: request,
        preset: target,
        exposure: request.exposure,
        black: request.black,
        errorCode: insufficientExposureSpec,
        messageZh:
            '声明不完整：缺少 exposure/black 或已知预设。已返回空滤镜图，不会伪造自动测光，也不会把 exposure=0:black=0 当作已补偿。',
        messageEn:
            'Incomplete declaration: missing exposure/black or a known preset. An empty filter graph was returned; no automatic exposure metering is invented and exposure=0:black=0 is not treated as already applied.',
      );
    }

    // Missing keys fall back to the catalog preset, then to the
    // documented FFmpeg 7.1.5 defaults (exposure=0, black=0) so a
    // caller who supplies any non-zero exposure or black still
    // writes every locked key. A resulting double-zero is rejected
    // later and never emitted as an applied identity graph.
    final exposure =
        request.exposure ?? target?.exposure ?? exposureDefaultExposure;
    final black = request.black ?? target?.black ?? exposureDefaultBlack;

    final illegal = _illegalSpec(exposure: exposure, black: black);
    if (illegal != null) {
      return _failedPlan(
        request: request,
        preset: target,
        exposure: exposure,
        black: black,
        errorCode: invalidExposureSpec,
        messageZh:
            '非法曝光补偿参数（$illegal）。已返回空滤镜图，不会夹紧后发出滤镜，也不会伪造自动测光。',
        messageEn:
            'Illegal exposure parameter ($illegal). An empty filter graph was returned; values are not clamped into a graph and no automatic exposure metering is invented.',
      );
    }

    if (target != null && target.reportOnly) {
      return ExposurePlan(
        ok: true,
        request: request,
        preset: target,
        filterGraph: '',
        filterNames: const <String>[],
        exposure: exposure,
        black: black,
        appliedFilter: false,
        reportOnly: true,
        pixelsUnchanged: true,
        frameCount: request.frameCount,
        diagnostics: List<ExposureDiagnostic>.unmodifiable([
          ExposureDiagnostic(
            code: exposureReportOnly,
            severity: ExposureSeverity.info,
            messageZh:
                '仅报告预设不输出滤镜，也不改变像素；回显已声明的 exposure/black 与画幅：exposure=${formatExposureNumber(exposure)}，black=${formatExposureNumber(black)}，画幅=${request.width}x${request.height}。未伪造自动测光。',
            messageEn:
                'The report-only preset emits no filter and leaves pixels unchanged; echoing the declared exposure/black and frame size: exposure=${formatExposureNumber(exposure)}, black=${formatExposureNumber(black)}, frame=${request.width}x${request.height}. No automatic exposure metering is invented.',
          ),
        ]),
      );
    }

    if (exposure == exposureDefaultExposure &&
        black == exposureDefaultBlack) {
      return _failedPlan(
        request: request,
        preset: target,
        exposure: exposure,
        black: black,
        errorCode: insufficientExposureSpec,
        messageZh:
            'exposure=0 且 black=0。裸 exposure 与 exposure=0:black=0 不是恒等，仍会改像素，不能当作已补偿且画面不变，也不能当作仅报告；已返回空滤镜图。',
        messageEn:
            'exposure=0 and black=0. A bare exposure and exposure=0:black=0 are not identity and still change pixels, so they cannot count as already compensated with an unchanged picture, and this path is not report_only; an empty filter graph was returned.',
      );
    }

    final graph = compileExposureFilter(exposure: exposure, black: black);
    return ExposurePlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: graph,
      filterNames: const <String>['exposure'],
      exposure: exposure,
      black: black,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      frameCount: request.frameCount,
      diagnostics: List<ExposureDiagnostic>.unmodifiable([
        ExposureDiagnostic(
          code: exposureApplied,
          severity: ExposureSeverity.info,
          messageZh:
              '已按调用方/预设声明的 EV 规划确定性 FFmpeg exposure 滤镜，未运行自动测光。exposure=${formatExposureNumber(exposure)}，black=${formatExposureNumber(black)}。',
          messageEn:
              'A deterministic FFmpeg exposure filter was planned from the caller/preset EV; no automatic exposure metering was run. exposure=${formatExposureNumber(exposure)}, black=${formatExposureNumber(black)}.',
        ),
      ]),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  ExposurePlan planPreset(
    ExposurePresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    double? exposure,
    double? black,
  }) {
    return plan(
      ExposureRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        exposure: exposure,
        black: black,
      ),
    );
  }
}

/// Compile the locked-order FFmpeg 7.1.5 `exposure` graph,
/// including the `[0:v]` / `[vout]` labels and every key. A bare
/// `exposure` is never emitted, and `format=yuv420p` is never
/// appended.
String compileExposureFilter({
  required double exposure,
  required double black,
}) =>
    '[0:v]exposure='
    'exposure=${formatExposureNumber(exposure)}:'
    'black=${formatExposureNumber(black)}'
    '[vout]';

/// Format an `exposure` numeric option. Exact integers stay
/// unquoted decimals without a trailing `.0`.
String formatExposureNumber(double value) {
  if (value.isFinite && value == value.roundToDouble()) {
    return value.round().toString();
  }
  var text = value.toStringAsFixed(12);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = '${text}0';
  }
  return text;
}

String? _illegalSpec({
  required double exposure,
  required double black,
}) {
  if (!isLegalExposureValue(exposure)) {
    return 'exposure';
  }
  if (!isLegalExposureBlack(black)) {
    return 'black';
  }
  return null;
}

ExposurePlan _failedPlan({
  required ExposureRequest request,
  required ExposurePreset? preset,
  required double? exposure,
  required double? black,
  required String errorCode,
  required String messageZh,
  required String messageEn,
}) {
  return ExposurePlan(
    ok: false,
    errorCode: errorCode,
    request: request,
    preset: preset,
    filterGraph: '',
    filterNames: const <String>[],
    exposure: exposure,
    black: black,
    appliedFilter: false,
    reportOnly: false,
    pixelsUnchanged: true,
    frameCount: request.frameCount,
    diagnostics: List<ExposureDiagnostic>.unmodifiable([
      ExposureDiagnostic(
        code: errorCode,
        severity: ExposureSeverity.error,
        messageZh: messageZh,
        messageEn: messageEn,
      ),
    ]),
  );
}
