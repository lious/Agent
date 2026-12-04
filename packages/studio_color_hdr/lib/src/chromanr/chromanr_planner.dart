/// Deterministic chroma-denoise planner.
/// Web-safe: no `dart:io`.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'chromanr_codes.dart';
import 'chromanr_models.dart';
import 'chromanr_preset.dart';

/// Compiles a catalogued [ChromanrPreset] or a caller `thres` into
/// a deterministic FFmpeg 7.1.5 `chromanr` graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, never imports `dart:io`, never launches FFmpeg, never
/// invents a chroma-noise detection intensity, and never reads a
/// denoise diagnostic sidecar. It never emits `hqdn3d`, `nlmeans`,
/// `atadenoise`, `fftdnoiz`, `dctdnoiz`, `vaguedenoiser`,
/// `removegrain`, `median`, `cas`, `fspp`, `gradfun`, `deband`,
/// `deblock`, `unsharp`, `eq` or `enable=`, and it never shares
/// state keys with `denoise*`.
final class ChromanrPlanner {
  const ChromanrPlanner();

  /// Plan chroma denoise from [request] (and an optional
  /// already-resolved [preset]; when omitted the request preset id
  /// is used, if any).
  ChromanrPlan plan(ChromanrRequest request, {ChromanrPreset? preset}) {
    ChromanrPreset? target = preset;
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    if (target == null && request.presetId != null) {
      try {
        target = ChromanrPreset.fromId(request.presetId!);
      } on StudioException catch (error) {
        if (error.code == chromanrUnknownPreset) {
          return _failedPlan(
            request: request,
            preset: null,
            thres: request.thres,
            sizew: request.sizew,
            sizeh: request.sizeh,
            stepw: request.stepw,
            steph: request.steph,
            threy: request.threy,
            threu: request.threu,
            threv: request.threv,
            distance: request.distance,
            messageZh:
                '未知色度降噪预设 “${request.presetId}”。已返回空滤镜图，不会伪造噪声检测，也不会读取降噪诊断副面。',
            messageEn:
                'Unknown chromanr preset "${request.presetId}". An empty filter graph was returned; no chroma-noise detection is invented and no denoise diagnostic sidecar is read.',
          );
        }
        rethrow;
      }
    }

    // Supporting keys fall back to the catalog preset, then to the
    // documented FFmpeg 7.1.5 defaults so a caller-supplied `thres`
    // alone still writes every locked key.
    final thres = request.thres ?? target?.thres;
    final sizew = request.sizew ?? target?.sizew ?? chromanrDefaultPatchSize;
    final sizeh = request.sizeh ?? target?.sizeh ?? chromanrDefaultPatchSize;
    final stepw = request.stepw ?? target?.stepw ?? chromanrDefaultStep;
    final steph = request.steph ?? target?.steph ?? chromanrDefaultStep;
    final threy =
        request.threy ?? target?.threy ?? chromanrDefaultPlaneThreshold;
    final threu =
        request.threu ?? target?.threu ?? chromanrDefaultPlaneThreshold;
    final threv =
        request.threv ?? target?.threv ?? chromanrDefaultPlaneThreshold;
    final distance =
        request.distance ?? target?.distance.id ?? chromanrDefaultDistance;

    if (target == null && request.thres == null) {
      return _failedPlan(
        request: request,
        preset: target,
        thres: thres,
        sizew: sizew,
        sizeh: sizeh,
        stepw: stepw,
        steph: steph,
        threy: threy,
        threu: threu,
        threv: threv,
        distance: distance,
        messageZh: '声明不完整：缺少 thres 或已知预设。已返回空滤镜图，不会伪造噪声检测，也不会读取降噪诊断副面。',
        messageEn: 'Incomplete declaration: missing thres or a known preset. An empty filter graph was returned; no chroma-noise detection is invented and no denoise diagnostic sidecar is read.',
      );
    }

    final illegal = _illegalSpec(
      thres: thres,
      sizew: sizew,
      sizeh: sizeh,
      stepw: stepw,
      steph: steph,
      threy: threy,
      threu: threu,
      threv: threv,
      distance: distance,
    );
    if (illegal != null) {
      return _failedPlan(
        request: request,
        preset: target,
        thres: thres,
        sizew: sizew,
        sizeh: sizeh,
        stepw: stepw,
        steph: steph,
        threy: threy,
        threu: threu,
        threv: threv,
        distance: distance,
        messageZh: '非法色度降噪参数（$illegal）。已返回空滤镜图，不会夹紧后发出滤镜，也不会伪造噪声检测。',
        messageEn:
            'Illegal chromanr parameter ($illegal). An empty filter graph was returned; values are not clamped into a graph and no chroma-noise detection is invented.',
      );
    }

    if (target != null && target.reportOnly) {
      return ChromanrPlan(
        ok: true,
        request: request,
        preset: target,
        filterGraph: '',
        filterNames: const <String>[],
        thres: thres,
        sizew: sizew,
        sizeh: sizeh,
        stepw: stepw,
        steph: steph,
        threy: threy,
        threu: threu,
        threv: threv,
        distance: distance,
        appliedFilter: false,
        reportOnly: true,
        pixelsUnchanged: true,
        frameCount: request.frameCount,
        diagnostics: List<ChromanrDiagnostic>.unmodifiable([
          ChromanrDiagnostic(
            code: chromanrReportOnly,
            severity: ChromanrSeverity.info,
            messageZh:
                '仅报告预设不输出滤镜，也不改变像素；回显阈值与尺寸：thres=$thres，sizew=$sizew，sizeh=$sizeh，画幅=${request.width}x${request.height}。未伪造噪声检测。',
            messageEn:
                'The report-only preset emits no filter and leaves pixels unchanged; echoing threshold and size: thres=$thres, sizew=$sizew, sizeh=$sizeh, frame=${request.width}x${request.height}. No chroma-noise detection is invented.',
          ),
        ]),
      );
    }

    final graph = compileChromanrFilter(
      thres: thres!,
      sizew: sizew,
      sizeh: sizeh,
      stepw: stepw,
      steph: steph,
      threy: threy,
      threu: threu,
      threv: threv,
      distance: distance,
    );
    return ChromanrPlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: graph,
      filterNames: const <String>['chromanr'],
      thres: thres,
      sizew: sizew,
      sizeh: sizeh,
      stepw: stepw,
      steph: steph,
      threy: threy,
      threu: threu,
      threv: threv,
      distance: distance,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      frameCount: request.frameCount,
      diagnostics: List<ChromanrDiagnostic>.unmodifiable([
        ChromanrDiagnostic(
          code: chromanrApplied,
          severity: ChromanrSeverity.info,
          messageZh:
              '已按调用方/预设阈值规划确定性 FFmpeg chromanr 滤镜，未运行噪声检测，也未读取降噪诊断副面。thres=$thres，sizew=$sizew，sizeh=$sizeh。更高 thres 是更强的色度抑制。',
          messageEn:
              'A deterministic FFmpeg chromanr filter was planned from the caller/preset threshold; no chroma-noise detection was run and no denoise diagnostic sidecar was read. thres=$thres, sizew=$sizew, sizeh=$sizeh. A higher thres is stronger chroma suppression.',
        ),
      ]),
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  ChromanrPlan planPreset(
    ChromanrPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    double? thres,
    int? sizew,
    int? sizeh,
    int? stepw,
    int? steph,
    double? threy,
    double? threu,
    double? threv,
    String? distance,
  }) {
    return plan(
      ChromanrRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        thres: thres,
        sizew: sizew,
        sizeh: sizeh,
        stepw: stepw,
        steph: steph,
        threy: threy,
        threu: threu,
        threv: threv,
        distance: distance,
      ),
    );
  }
}

/// Compile the locked-order FFmpeg 7.1.5 `chromanr` graph. Whole
/// numbers are written without a trailing decimal so catalog
/// contracts match the Phase 32 locked strings (`thres=30`, not
/// `thres=30.0`).
String compileChromanrFilter({
  required double thres,
  required int sizew,
  required int sizeh,
  required int stepw,
  required int steph,
  required double threy,
  required double threu,
  required double threv,
  required String distance,
}) =>
    'chromanr='
    'thres=${formatChromanrNumber(thres)}:'
    'sizew=$sizew:'
    'sizeh=$sizeh:'
    'stepw=$stepw:'
    'steph=$steph:'
    'threy=${formatChromanrNumber(threy)}:'
    'threu=${formatChromanrNumber(threu)}:'
    'threv=${formatChromanrNumber(threv)}:'
    'distance=$distance';

/// Format a `chromanr` numeric option. Exact integers stay unquoted
/// decimals without a trailing `.0`.
String formatChromanrNumber(double value) {
  if (value == value.roundToDouble()) {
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
  required double? thres,
  required int? sizew,
  required int? sizeh,
  required int? stepw,
  required int? steph,
  required double? threy,
  required double? threu,
  required double? threv,
  required String? distance,
}) {
  if (thres == null || !isLegalChromanrThreshold(thres)) {
    return 'thres';
  }
  if (threy == null || !isLegalChromanrThreshold(threy)) {
    return 'threy';
  }
  if (threu == null || !isLegalChromanrThreshold(threu)) {
    return 'threu';
  }
  if (threv == null || !isLegalChromanrThreshold(threv)) {
    return 'threv';
  }
  if (sizew == null ||
      sizew < chromanrMinPatchSize ||
      sizew > chromanrMaxPatchSize) {
    return 'sizew';
  }
  if (sizeh == null ||
      sizeh < chromanrMinPatchSize ||
      sizeh > chromanrMaxPatchSize) {
    return 'sizeh';
  }
  if (stepw == null || stepw < chromanrMinStep || stepw > chromanrMaxStep) {
    return 'stepw';
  }
  if (steph == null || steph < chromanrMinStep || steph > chromanrMaxStep) {
    return 'steph';
  }
  if (distance == null ||
      (distance != ChromanrDistance.manhattan.id &&
          distance != ChromanrDistance.euclidean.id)) {
    return 'distance';
  }
  return null;
}

ChromanrPlan _failedPlan({
  required ChromanrRequest request,
  required ChromanrPreset? preset,
  required double? thres,
  required int? sizew,
  required int? sizeh,
  required int? stepw,
  required int? steph,
  required double? threy,
  required double? threu,
  required double? threv,
  required String? distance,
  required String messageZh,
  required String messageEn,
}) {
  return ChromanrPlan(
    ok: false,
    errorCode: invalidChromanrSpec,
    request: request,
    preset: preset,
    filterGraph: '',
    filterNames: const <String>[],
    thres: thres,
    sizew: sizew,
    sizeh: sizeh,
    stepw: stepw,
    steph: steph,
    threy: threy,
    threu: threu,
    threv: threv,
    distance: distance,
    appliedFilter: false,
    reportOnly: false,
    pixelsUnchanged: true,
    frameCount: request.frameCount,
    diagnostics: List<ChromanrDiagnostic>.unmodifiable([
      ChromanrDiagnostic(
        code: invalidChromanrSpec,
        severity: ChromanrSeverity.error,
        messageZh: messageZh,
        messageEn: messageEn,
      ),
    ]),
  );
}
