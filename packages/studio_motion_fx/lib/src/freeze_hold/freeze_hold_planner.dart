/// Deterministic FFmpeg single-stream tpad freeze-hold graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'freeze_hold_enums.dart';
import 'freeze_hold_exceptions.dart';
import 'freeze_hold_json.dart';
import 'freeze_hold_plan.dart';
import 'freeze_hold_preset.dart';
import 'freeze_hold_request.dart';

/// Compiles a [FreezeHoldRequest] into deterministic preview and
/// export FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents a freeze
/// detection in/out point, never changes playback rate, and never
/// emits `setpts` / `atempo`, bookend `fade`, two-input `xfade`, or
/// `loop` as a substitute for a single-stream `tpad` clone hold.
/// Durations that fall outside the accepted range are clamped with a
/// warning. When the source is too short to clone a frame, or when
/// the caller supplies a mid-timeline in-point that `tpad` cannot
/// express, the plan carries a structured error code and an empty
/// filter graph. Repeated calls with equal input are byte-identical.
/// Web-safe: no `dart:io`.
final class FreezeHoldPlanner {
  /// Creates a stateless planner.
  const FreezeHoldPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [FreezeHoldPlan].
  FreezeHoldPlan plan(FreezeHoldRequest request) {
    final warnings = <FreezeHoldWarning>[];
    final preset = request.preset;

    final sourceFrames = request.durationSeconds * request.frameRate;
    if (sourceFrames < 1.0) {
      warnings.add(
        FreezeHoldWarning(
          code: FreezeHoldWarningCode.insufficientFreezeRoom,
          message:
              'Source duration (${request.durationSeconds.toStringAsFixed(6)}s) '
              'at ${request.frameRate.toStringAsFixed(3)} fps is shorter than '
              'one frame, so a clone hold cannot be planned. Emitting an '
              'empty filter graph with insufficientFreezeRoom.',
        ),
      );
      final clamped = _clampPair(
        requestedHead: request.requestedHeadHoldSeconds,
        requestedTail: request.requestedTailHoldSeconds,
        sourceDuration: request.durationSeconds,
        warnings: warnings,
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        appliedHeadHoldSeconds: clamped.head,
        appliedTailHoldSeconds: clamped.tail,
        position: FreezeHoldPosition.none,
        reportOnly: preset.reportOnly,
        ok: false,
        errorCode: FreezeHoldErrorCode.insufficientFreezeRoom,
        outputDurationSeconds: request.durationSeconds,
      );
    }

    final inPointError = _inPointError(request);
    if (inPointError != null) {
      warnings.add(
        FreezeHoldWarning(
          code: FreezeHoldWarningCode.invalidFreezeSpec,
          message: inPointError,
        ),
      );
      final clamped = _clampPair(
        requestedHead: request.requestedHeadHoldSeconds,
        requestedTail: request.requestedTailHoldSeconds,
        sourceDuration: request.durationSeconds,
        warnings: warnings,
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        appliedHeadHoldSeconds: clamped.head,
        appliedTailHoldSeconds: clamped.tail,
        position: FreezeHoldPosition.none,
        reportOnly: preset.reportOnly,
        ok: false,
        errorCode: FreezeHoldErrorCode.invalidFreezeSpec,
        outputDurationSeconds: request.durationSeconds,
      );
    }

    var requestedHead = request.requestedHeadHoldSeconds;
    var requestedTail = request.requestedTailHoldSeconds;
    final inPoint = request.inPointSeconds;
    if (inPoint != null) {
      // A supplied in-point selects a single end; the opposite side
      // is forced to zero so tpad stays single-stream head-or-tail.
      if (_isHeadInPoint(inPoint, request)) {
        requestedTail = 0.0;
      } else {
        requestedHead = 0.0;
      }
    }

    final clamped = _clampPair(
      requestedHead: requestedHead,
      requestedTail: requestedTail,
      sourceDuration: request.durationSeconds,
      warnings: warnings,
    );

    if (preset.reportOnly) {
      warnings.add(
        FreezeHoldWarning(
          code: FreezeHoldWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels stay '
              'unchanged. Clamped hold summary: head='
              '${clamped.head.toStringAsFixed(3)}s, tail='
              '${clamped.tail.toStringAsFixed(3)}s.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        appliedHeadHoldSeconds: clamped.head,
        appliedTailHoldSeconds: clamped.tail,
        position: _positionFor(clamped.head, clamped.tail),
        reportOnly: true,
        ok: true,
        errorCode: null,
        outputDurationSeconds: request.durationSeconds,
      );
    }

    if (clamped.head <= 0.0 && clamped.tail <= 0.0) {
      if (request.requestedHeadHoldSeconds > 0.0 ||
          request.requestedTailHoldSeconds > 0.0) {
        warnings.add(
          FreezeHoldWarning(
            code: FreezeHoldWarningCode.insufficientFreezeRoom,
            message:
                'Requested holds were clamped to zero because no freeze '
                'room remains under the ${freezeHoldMaxDurationSeconds}s '
                'output-duration cap. Emitting an empty filter graph '
                'with insufficientFreezeRoom.',
          ),
        );
        return _emptyPlan(
          request: request,
          warnings: warnings,
          appliedHeadHoldSeconds: 0.0,
          appliedTailHoldSeconds: 0.0,
          position: FreezeHoldPosition.none,
          reportOnly: false,
          ok: false,
          errorCode: FreezeHoldErrorCode.insufficientFreezeRoom,
          outputDurationSeconds: request.durationSeconds,
        );
      }
      return _emptyPlan(
        request: request,
        warnings: warnings,
        appliedHeadHoldSeconds: 0.0,
        appliedTailHoldSeconds: 0.0,
        position: FreezeHoldPosition.none,
        reportOnly: false,
        ok: true,
        errorCode: null,
        outputDurationSeconds: request.durationSeconds,
      );
    }

    final core = compileFreezeHoldExpression(
      headHoldSeconds: clamped.head,
      tailHoldSeconds: clamped.tail,
    );
    final exportGraph = '$core,format=$exportPixelFormat';
    final previewParts = <String>[core, 'format=$previewPixelFormat'];
    if (request.generatePreviewFrame) {
      previewParts.add('select=eq(n\\,${request.previewFrameIndex})');
    }
    final previewGraph = previewParts.join(',');
    final selected = request.intent == FreezeHoldOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == FreezeHoldOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'tpad',
      'format',
      if (request.intent == FreezeHoldOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];
    final outputDuration = canonicalDouble(
      request.durationSeconds + clamped.head + clamped.tail,
      'outputDurationSeconds',
    );

    return FreezeHoldPlan(
      request: request,
      coreFilter: core,
      filterGraph: selected,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      sourceDurationSeconds: request.durationSeconds,
      outputDurationSeconds: outputDuration,
      appliedHeadHoldSeconds: clamped.head,
      appliedTailHoldSeconds: clamped.tail,
      appliedHeadHoldFrames: _framesFor(clamped.head, request.frameRate),
      appliedTailHoldFrames: _framesFor(clamped.tail, request.frameRate),
      position: _positionFor(clamped.head, clamped.tail),
      padMode: FreezeHoldPadMode.clone,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: freezeHoldHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the four built-in presets by id.
  FreezeHoldPlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? headHoldSeconds,
    double? tailHoldSeconds,
    double? inPointSeconds,
    FreezeHoldOutputIntent intent = FreezeHoldOutputIntent.export,
  }) {
    return plan(
      FreezeHoldRequest(
        preset: FreezeHoldPreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        headHoldSeconds: headHoldSeconds,
        tailHoldSeconds: tailHoldSeconds,
        inPointSeconds: inPointSeconds,
        intent: intent,
      ),
    );
  }
}

/// Compiles a verified FFmpeg 7.1.5 single-stream `tpad` expression.
///
/// Uses time-based `start_duration` / `stop_duration` with
/// `start_mode=clone` / `stop_mode=clone` only. Zero-duration ends
/// are omitted. Never emits `setpts`, `atempo`, `fade`, `xfade`, or
/// `loop`, and never uses `add` color pads or `stop=-1`.
String compileFreezeHoldExpression({
  required double headHoldSeconds,
  required double tailHoldSeconds,
}) {
  final head = canonicalDouble(headHoldSeconds, 'headHoldSeconds');
  final tail = canonicalDouble(tailHoldSeconds, 'tailHoldSeconds');
  final parts = <String>[];
  if (head > 0.0) {
    parts.add(
      'start_mode=${FreezeHoldPadMode.clone.id}:start_duration='
      '${_formatSeconds(head)}',
    );
  }
  if (tail > 0.0) {
    parts.add(
      'stop_mode=${FreezeHoldPadMode.clone.id}:stop_duration='
      '${_formatSeconds(tail)}',
    );
  }
  if (parts.isEmpty) {
    return '';
  }
  return 'tpad=${parts.join(':')}';
}

class _ClampedHolds {
  const _ClampedHolds(this.head, this.tail);

  final double head;
  final double tail;
}

_ClampedHolds _clampPair({
  required double requestedHead,
  required double requestedTail,
  required double sourceDuration,
  required List<FreezeHoldWarning> warnings,
}) {
  var head = _clampOne(
    requested: requestedHead,
    fieldName: 'headHoldSeconds',
    warnings: warnings,
  );
  var tail = _clampOne(
    requested: requestedTail,
    fieldName: 'tailHoldSeconds',
    warnings: warnings,
  );
  final room = canonicalDouble(
    freezeHoldMaxDurationSeconds - sourceDuration,
    'freezeHoldRoom',
  );
  final available = room < 0.0 ? 0.0 : room;
  if (head + tail > available) {
    final originalHead = head;
    final originalTail = tail;
    if (head > available) {
      head = available;
      tail = 0.0;
    } else {
      tail = canonicalDouble(available - head, 'tailHoldSeconds');
    }
    warnings.add(
      FreezeHoldWarning(
        code: FreezeHoldWarningCode.holdDurationClamped,
        message:
            'Combined holds '
            '(head ${originalHead.toStringAsFixed(3)}s + '
            'tail ${originalTail.toStringAsFixed(3)}s) exceed remaining '
            'output room (${available.toStringAsFixed(3)}s under the '
            '${freezeHoldMaxDurationSeconds.toStringAsFixed(0)}s cap). '
            'Clamped to head ${head.toStringAsFixed(3)}s + tail '
            '${tail.toStringAsFixed(3)}s.',
      ),
    );
  }
  return _ClampedHolds(
    canonicalDouble(head, 'headHoldSeconds'),
    canonicalDouble(tail, 'tailHoldSeconds'),
  );
}

double _clampOne({
  required double requested,
  required String fieldName,
  required List<FreezeHoldWarning> warnings,
}) {
  final finite = canonicalDouble(requested, fieldName);
  var clamped = finite;
  if (clamped < 0.0) {
    clamped = 0.0;
  }
  if (clamped > freezeHoldMaxHoldSeconds) {
    clamped = freezeHoldMaxHoldSeconds;
  }
  clamped = canonicalDouble(clamped, fieldName);
  if (clamped != finite) {
    warnings.add(
      FreezeHoldWarning(
        code: FreezeHoldWarningCode.holdDurationClamped,
        message:
            '$fieldName clamped from ${finite.toStringAsFixed(3)}s to '
            '${clamped.toStringAsFixed(3)}s.',
      ),
    );
  }
  return clamped;
}

/// Returns an error message when [request.inPointSeconds] cannot be
/// honoured by single-stream `tpad`, or null when the in-point is
/// absent or unambiguously selects the head or tail.
String? _inPointError(FreezeHoldRequest request) {
  final inPoint = request.inPointSeconds;
  if (inPoint == null) {
    return null;
  }
  final head = request.requestedHeadHoldSeconds;
  final tail = request.requestedTailHoldSeconds;
  if (_isHeadInPoint(inPoint, request)) {
    if (head <= 0.0 && tail > 0.0) {
      return 'In-point ${inPoint.toStringAsFixed(6)}s is at the head, '
          'but only a tail hold was requested. Emitting an empty '
          'filter graph with invalidFreezeSpec; mid-timeline or '
          'contradictory holds are never invented.';
    }
    return null;
  }
  if (_isTailInPoint(inPoint, request)) {
    if (tail <= 0.0 && head > 0.0) {
      return 'In-point ${inPoint.toStringAsFixed(6)}s is at the tail, '
          'but only a head hold was requested. Emitting an empty '
          'filter graph with invalidFreezeSpec; mid-timeline or '
          'contradictory holds are never invented.';
    }
    return null;
  }
  return 'In-point ${inPoint.toStringAsFixed(6)}s is mid-timeline '
      '(source ${request.durationSeconds.toStringAsFixed(6)}s). '
      'Single-stream tpad can only clone the first or last frame. '
      'Emitting an empty filter graph with invalidFreezeSpec; '
      'trim/concat/loop mid-holds are never invented.';
}

bool _isHeadInPoint(double inPoint, FreezeHoldRequest request) {
  final halfFrame = 0.5 / request.frameRate;
  return inPoint <= halfFrame;
}

bool _isTailInPoint(double inPoint, FreezeHoldRequest request) {
  final halfFrame = 0.5 / request.frameRate;
  return inPoint >= request.durationSeconds - halfFrame;
}

FreezeHoldPosition _positionFor(double head, double tail) {
  if (head > 0.0 && tail > 0.0) {
    return FreezeHoldPosition.headAndTail;
  }
  if (head > 0.0) {
    return FreezeHoldPosition.head;
  }
  if (tail > 0.0) {
    return FreezeHoldPosition.tail;
  }
  return FreezeHoldPosition.none;
}

int _framesFor(double seconds, double frameRate) {
  final finite = canonicalDouble(seconds, 'holdSeconds');
  final rate = canonicalDouble(frameRate, 'frameRate');
  if (finite <= 0.0) {
    return 0;
  }
  final frames = (finite * rate).round();
  if (frames < 0) {
    return 0;
  }
  if (frames > freezeHoldMaxInt) {
    return freezeHoldMaxInt;
  }
  return frames;
}

FreezeHoldPlan _emptyPlan({
  required FreezeHoldRequest request,
  required List<FreezeHoldWarning> warnings,
  required double appliedHeadHoldSeconds,
  required double appliedTailHoldSeconds,
  required FreezeHoldPosition position,
  required bool reportOnly,
  required bool ok,
  required FreezeHoldErrorCode? errorCode,
  required double outputDurationSeconds,
}) {
  return FreezeHoldPlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == FreezeHoldOutputIntent.preview
        ? FreezeHoldPlanner.previewPixelFormat
        : FreezeHoldPlanner.exportPixelFormat,
    exportPixelFormat: FreezeHoldPlanner.exportPixelFormat,
    previewPixelFormat: FreezeHoldPlanner.previewPixelFormat,
    sourceDurationSeconds: request.durationSeconds,
    outputDurationSeconds: outputDurationSeconds,
    appliedHeadHoldSeconds: appliedHeadHoldSeconds,
    appliedTailHoldSeconds: appliedTailHoldSeconds,
    appliedHeadHoldFrames: _framesFor(
      appliedHeadHoldSeconds,
      request.frameRate,
    ),
    appliedTailHoldFrames: _framesFor(
      appliedTailHoldSeconds,
      request.frameRate,
    ),
    position: position,
    padMode: FreezeHoldPadMode.clone,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const <String>[],
    honesty: freezeHoldHonesty,
    warnings: warnings,
  );
}

/// Stable decimal formatting for FFmpeg duration tokens.
String _formatSeconds(double value) {
  final finite = canonicalDouble(value, 'seconds');
  if (finite == finite.roundToDouble()) {
    return finite.toInt().toString();
  }
  var text = finite.toStringAsFixed(6);
  while (text.contains('.') && text.endsWith('0')) {
    text = text.substring(0, text.length - 1);
  }
  if (text.endsWith('.')) {
    text = text.substring(0, text.length - 1);
  }
  return text;
}
