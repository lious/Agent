/// Deterministic chroma-shift planner.
/// Web-safe: no `dart:io`.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'chromashift_codes.dart';
import 'chromashift_models.dart';
import 'chromashift_preset.dart';

/// Compiles a catalogued [ChromashiftPreset] or caller-declared
/// `cbh` / `cbv` / `crh` / `crv` into a deterministic FFmpeg 7.1.5
/// `chromashift` graph.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports `dart:io`, never launches
/// FFmpeg, and never invents an automatic chromatic-aberration
/// detection. It never emits `rgbashift`, `lenscorrection`, `eq`,
/// `hue`, `chromanr`, `hqdn3d`, a bare `chromashift`,
/// `format=yuv420p` or `enable=`, and it never shares state keys
/// with `chromaNr*` or `denoise*`.
final class ChromashiftPlanner {
  const ChromashiftPlanner();

  /// Plan chroma shift from [request] (and an optional
  /// already-resolved [preset]; when omitted the request preset id
  /// is used, if any).
  ChromashiftPlan plan(
    ChromashiftRequest request, {
    ChromashiftPreset? preset,
  }) {
    ChromashiftPreset? target = preset;
    if (preset != null && preset.id.id != request.presetId) {
      throw ArgumentError.value(
        request.presetId,
        'request.presetId',
        'must match preset.id ${preset.id.id}',
      );
    }
    if (target == null && request.presetId != null) {
      try {
        target = ChromashiftPreset.fromId(request.presetId!);
      } on StudioException catch (error) {
        if (error.code == chromashiftUnknownPreset) {
          return _failedPlan(
            request: request,
            preset: null,
            cbh: request.cbh,
            cbv: request.cbv,
            crh: request.crh,
            crv: request.crv,
            edge: request.edge,
            errorCode: invalidChromashiftSpec,
            messageZh:
                '未知色度位移预设 “${request.presetId}”。已返回空滤镜图，不会伪造自动色差检测，也不会夹紧后发出滤镜。',
            messageEn:
                'Unknown chromashift preset "${request.presetId}". An empty filter graph was returned; no automatic chromatic-aberration detection is invented and values are not clamped into a graph.',
          );
        }
        rethrow;
      }
    }

    final declaredAnyShift =
        request.cbh != null ||
        request.cbv != null ||
        request.crh != null ||
        request.crv != null;

    if (target == null && !declaredAnyShift) {
      return _failedPlan(
        request: request,
        preset: target,
        cbh: request.cbh,
        cbv: request.cbv,
        crh: request.crh,
        crv: request.crv,
        edge: request.edge,
        errorCode: insufficientChromashiftSpec,
        messageZh: '声明不完整：缺少 cbh/cbv/crh/crv 或已知预设。已返回空滤镜图，不会伪造自动色差检测，也不会把全 0 位移当作已移位。',
        messageEn: 'Incomplete declaration: missing cbh/cbv/crh/crv or a known preset. An empty filter graph was returned; no automatic chromatic-aberration detection is invented and a zero shift is not treated as already applied.',
      );
    }

    // Missing keys fall back to the catalog preset, then to the
    // documented FFmpeg 7.1.5 defaults (0 / smear) so a caller
    // who supplies any non-zero shift still writes every locked
    // key. A resulting zero vector is rejected later and never
    // emitted as an applied identity graph.
    final cbh = request.cbh ?? target?.cbh ?? chromashiftDefaultShift;
    final cbv = request.cbv ?? target?.cbv ?? chromashiftDefaultShift;
    final crh = request.crh ?? target?.crh ?? chromashiftDefaultShift;
    final crv = request.crv ?? target?.crv ?? chromashiftDefaultShift;
    final edge = request.edge ?? target?.edge.id ?? chromashiftDefaultEdge;

    final illegal = _illegalSpec(
      cbh: cbh,
      cbv: cbv,
      crh: crh,
      crv: crv,
      edge: edge,
    );
    if (illegal != null) {
      return _failedPlan(
        request: request,
        preset: target,
        cbh: cbh,
        cbv: cbv,
        crh: crh,
        crv: crv,
        edge: edge,
        errorCode: invalidChromashiftSpec,
        messageZh: '非法色度位移参数（$illegal）。已返回空滤镜图，不会夹紧后发出滤镜，也不会伪造自动色差检测。',
        messageEn:
            'Illegal chromashift parameter ($illegal). An empty filter graph was returned; values are not clamped into a graph and no automatic chromatic-aberration detection is invented.',
      );
    }

    if (target != null && target.reportOnly) {
      return ChromashiftPlan(
        ok: true,
        request: request,
        preset: target,
        filterGraph: '',
        filterNames: const <String>[],
        cbh: cbh,
        cbv: cbv,
        crh: crh,
        crv: crv,
        edge: edge,
        appliedFilter: false,
        reportOnly: true,
        pixelsUnchanged: true,
        frameCount: request.frameCount,
        diagnostics: List<ChromashiftDiagnostic>.unmodifiable([
          ChromashiftDiagnostic(
            code: chromashiftReportOnly,
            severity: ChromashiftSeverity.info,
            messageZh:
                '仅报告预设不输出滤镜，也不改变像素；回显四项位移、edge 与画幅：cbh=$cbh，cbv=$cbv，crh=$crh，crv=$crv，edge=$edge，画幅=${request.width}x${request.height}。未伪造自动色差检测。',
            messageEn:
                'The report-only preset emits no filter and leaves pixels unchanged; echoing the four shifts, edge and frame size: cbh=$cbh, cbv=$cbv, crh=$crh, crv=$crv, edge=$edge, frame=${request.width}x${request.height}. No automatic chromatic-aberration detection is invented.',
          ),
        ]),
      );
    }

    if (cbh == 0 && cbv == 0 && crh == 0 && crv == 0) {
      return _failedPlan(
        request: request,
        preset: target,
        cbh: cbh,
        cbv: cbv,
        crh: crh,
        crv: crv,
        edge: edge,
        errorCode: insufficientChromashiftSpec,
        messageZh:
            '四项色度位移均为 0。裸 chromashift 与全 0 + edge=smear 是位级恒等，不能当作已移位；已返回空滤镜图。',
        messageEn: 'All four chroma shifts are 0. A bare chromashift and an all-zero shift with edge=smear are bit-identical identity and cannot count as already shifted; an empty filter graph was returned.',
      );
    }

    final graph = compileChromashiftFilter(
      cbh: cbh,
      cbv: cbv,
      crh: crh,
      crv: crv,
      edge: edge,
    );
    return ChromashiftPlan(
      ok: true,
      request: request,
      preset: target,
      filterGraph: graph,
      filterNames: const <String>['chromashift'],
      cbh: cbh,
      cbv: cbv,
      crh: crh,
      crv: crv,
      edge: edge,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      frameCount: request.frameCount,
      diagnostics: List<ChromashiftDiagnostic>.unmodifiable([
        ChromashiftDiagnostic(
          code: chromashiftApplied,
          severity: ChromashiftSeverity.info,
          messageZh:
              '已按调用方/预设声明的位移规划确定性 FFmpeg chromashift 滤镜，未运行自动色差检测。cbh=$cbh，cbv=$cbv，crh=$crh，crv=$crv，edge=$edge。',
          messageEn:
              'A deterministic FFmpeg chromashift filter was planned from the caller/preset shifts; no automatic chromatic-aberration detection was run. cbh=$cbh, cbv=$cbv, crh=$crh, crv=$crv, edge=$edge.',
        ),
      ]),
    );
  }

  /// Convenience: plan one of the three catalogued presets by id.
  ChromashiftPlan planPreset(
    ChromashiftPresetId presetId, {
    required int width,
    required int height,
    required double frameRate,
    required double durationSeconds,
    int? cbh,
    int? cbv,
    int? crh,
    int? crv,
    String? edge,
  }) {
    return plan(
      ChromashiftRequest(
        width: width,
        height: height,
        frameRate: frameRate,
        durationSeconds: durationSeconds,
        presetId: presetId.id,
        cbh: cbh,
        cbv: cbv,
        crh: crh,
        crv: crv,
        edge: edge,
      ),
    );
  }
}

/// Compile the locked-order FFmpeg 7.1.5 `chromashift` graph,
/// including the `[0:v]` / `[vout]` labels and every key. A bare
/// `chromashift` is never emitted, and `format=yuv420p` is never
/// appended.
String compileChromashiftFilter({
  required int cbh,
  required int cbv,
  required int crh,
  required int crv,
  required String edge,
}) =>
    '[0:v]chromashift='
    'cbh=$cbh:'
    'cbv=$cbv:'
    'crh=$crh:'
    'crv=$crv:'
    'edge=$edge'
    '[vout]';

String? _illegalSpec({
  required int cbh,
  required int cbv,
  required int crh,
  required int crv,
  required String edge,
}) {
  if (!isLegalChromashiftShift(cbh)) {
    return 'cbh';
  }
  if (!isLegalChromashiftShift(cbv)) {
    return 'cbv';
  }
  if (!isLegalChromashiftShift(crh)) {
    return 'crh';
  }
  if (!isLegalChromashiftShift(crv)) {
    return 'crv';
  }
  if (!isLegalChromashiftEdge(edge)) {
    return 'edge';
  }
  return null;
}

ChromashiftPlan _failedPlan({
  required ChromashiftRequest request,
  required ChromashiftPreset? preset,
  required int? cbh,
  required int? cbv,
  required int? crh,
  required int? crv,
  required String? edge,
  required String errorCode,
  required String messageZh,
  required String messageEn,
}) {
  return ChromashiftPlan(
    ok: false,
    errorCode: errorCode,
    request: request,
    preset: preset,
    filterGraph: '',
    filterNames: const <String>[],
    cbh: cbh,
    cbv: cbv,
    crh: crh,
    crv: crv,
    edge: edge,
    appliedFilter: false,
    reportOnly: false,
    pixelsUnchanged: true,
    frameCount: request.frameCount,
    diagnostics: List<ChromashiftDiagnostic>.unmodifiable([
      ChromashiftDiagnostic(
        code: errorCode,
        severity: ChromashiftSeverity.error,
        messageZh: messageZh,
        messageEn: messageEn,
      ),
    ]),
  );
}
