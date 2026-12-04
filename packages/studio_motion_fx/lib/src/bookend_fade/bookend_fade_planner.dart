/// Deterministic FFmpeg single-stream fade bookend graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'bookend_fade_enums.dart';
import 'bookend_fade_exceptions.dart';
import 'bookend_fade_json.dart';
import 'bookend_fade_plan.dart';
import 'bookend_fade_preset.dart';
import 'bookend_fade_request.dart';

/// Compiles a [BookendFadeRequest] into deterministic preview and
/// export FFmpeg filter graphs.
///
/// The compiler never launches FFmpeg, never invents a fade detection
/// timestamp, and never emits two-input `xfade` / `fadeblack` graphs or
/// delivery bumper cards as a substitute for a single-stream bookend.
/// Durations that fall outside the accepted range are clamped with a
/// warning. When fade-in plus fade-out still exceeds the program
/// duration, the plan carries
/// [BookendFadeErrorCode.insufficientBookendRoom] and an empty filter
/// graph. Repeated calls with equal input are byte-identical. Web-safe:
/// no `dart:io`.
final class BookendFadePlanner {
  /// Creates a stateless planner.
  const BookendFadePlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [BookendFadePlan].
  BookendFadePlan plan(BookendFadeRequest request) {
    final warnings = <BookendFadeWarning>[];
    final preset = request.preset;
    final color = request.requestedColor;

    if (request.color != null && request.color != preset.color) {
      warnings.add(
        BookendFadeWarning(
          code: BookendFadeWarningCode.colorOverride,
          message:
              'Request color ${request.color} overrides preset color '
              '${preset.color}.',
        ),
      );
    }

    if (preset.reportOnly) {
      warnings.add(
        BookendFadeWarning(
          code: BookendFadeWarningCode.reportOnlyEmpty,
          message:
              'report_only emits an empty filter graph; pixels stay unchanged.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        appliedFadeInSeconds: 0.0,
        appliedFadeOutSeconds: 0.0,
        fadeOutStartSeconds: 0.0,
        color: color,
        reportOnly: true,
        ok: true,
        errorCode: null,
      );
    }

    final clampedIn = _clampFadeDuration(
      requested: request.requestedFadeInSeconds,
      programDuration: request.durationSeconds,
      fieldName: 'fadeInSeconds',
      warnings: warnings,
    );
    final clampedOut = _clampFadeDuration(
      requested: request.requestedFadeOutSeconds,
      programDuration: request.durationSeconds,
      fieldName: 'fadeOutSeconds',
      warnings: warnings,
    );

    if (clampedIn + clampedOut > request.durationSeconds) {
      warnings.add(
        BookendFadeWarning(
          code: BookendFadeWarningCode.insufficientBookendRoom,
          message:
              'Fade-in (${clampedIn.toStringAsFixed(3)}s) plus fade-out '
              '(${clampedOut.toStringAsFixed(3)}s) exceeds program '
              'duration (${request.durationSeconds.toStringAsFixed(3)}s). '
              'Emitting an empty filter graph with '
              'insufficientBookendRoom; overlapping bookends are never '
              'invented.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        appliedFadeInSeconds: clampedIn,
        appliedFadeOutSeconds: clampedOut,
        fadeOutStartSeconds: 0.0,
        color: color,
        reportOnly: false,
        ok: false,
        errorCode: BookendFadeErrorCode.insufficientBookendRoom,
      );
    }

    final fadeOutStart = canonicalDouble(
      request.durationSeconds - clampedOut,
      'fadeOutStartSeconds',
    );
    final core = compileBookendFadeExpression(
      fadeInSeconds: clampedIn,
      fadeOutSeconds: clampedOut,
      fadeOutStartSeconds: fadeOutStart,
      color: color,
    );
    if (core.isEmpty) {
      // Both durations clamped to zero: treat as a no-op empty graph
      // without claiming a successful bookend application.
      warnings.add(
        BookendFadeWarning(
          code: BookendFadeWarningCode.fadeDurationClamped,
          message:
              'Both fade durations resolved to 0 after clamping; '
              'emitting an empty filter graph.',
        ),
      );
      return _emptyPlan(
        request: request,
        warnings: warnings,
        appliedFadeInSeconds: 0.0,
        appliedFadeOutSeconds: 0.0,
        fadeOutStartSeconds: 0.0,
        color: color,
        reportOnly: false,
        ok: true,
        errorCode: null,
      );
    }

    final exportGraph = '$core,format=$exportPixelFormat';
    final previewParts = <String>[core, 'format=$previewPixelFormat'];
    if (request.generatePreviewFrame) {
      previewParts.add('select=eq(n\\,${request.previewFrameIndex})');
    }
    final previewGraph = previewParts.join(',');
    final selected = request.intent == BookendFadeOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputFormat = request.intent == BookendFadeOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    final names = <String>[
      'fade',
      if (clampedIn > 0.0 && clampedOut > 0.0) 'fade',
      'format',
      if (request.intent == BookendFadeOutputIntent.preview &&
          request.generatePreviewFrame)
        'select',
    ];

    return BookendFadePlan(
      request: request,
      coreFilter: core,
      filterGraph: selected,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      outputPixelFormat: outputFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      outputDurationSeconds: request.durationSeconds,
      appliedFadeInSeconds: clampedIn,
      appliedFadeOutSeconds: clampedOut,
      fadeOutStartSeconds: clampedOut > 0.0 ? fadeOutStart : 0.0,
      color: color,
      appliedFilter: true,
      reportOnly: false,
      pixelsUnchanged: false,
      ok: true,
      errorCode: null,
      filterNames: names,
      honesty: bookendFadeHonesty,
      warnings: warnings,
    );
  }

  /// Convenience: plan one of the four built-in presets by id.
  BookendFadePlan planPreset(
    String presetId, {
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? fadeInSeconds,
    double? fadeOutSeconds,
    String? color,
    BookendFadeOutputIntent intent = BookendFadeOutputIntent.export,
  }) {
    return plan(
      BookendFadeRequest(
        preset: BookendFadePreset.byId(presetId),
        width: width,
        height: height,
        durationSeconds: durationSeconds,
        frameRate: frameRate,
        fadeInSeconds: fadeInSeconds,
        fadeOutSeconds: fadeOutSeconds,
        color: color,
        intent: intent,
      ),
    );
  }
}

/// Compiles a verified FFmpeg 7.1.5 single-stream `fade` expression.
///
/// Uses time-based options `t` / `st` / `d` / `c` only. Zero-duration
/// ends are omitted. Never emits `xfade` or `fadeblack`.
String compileBookendFadeExpression({
  required double fadeInSeconds,
  required double fadeOutSeconds,
  required double fadeOutStartSeconds,
  required String color,
}) {
  final parts = <String>[];
  final inSeconds = canonicalDouble(fadeInSeconds, 'fadeInSeconds');
  final outSeconds = canonicalDouble(fadeOutSeconds, 'fadeOutSeconds');
  final outStart = canonicalDouble(fadeOutStartSeconds, 'fadeOutStartSeconds');
  final colorToken = color.trim();
  if (colorToken.isEmpty) {
    throw const BookendFadeException(
      BookendFadeErrorCode.invalidField,
      'color must be a non-empty string',
    );
  }
  if (inSeconds > 0.0) {
    parts.add(
      'fade=t=${BookendFadeDirection.fadeIn.id}:st=0:d='
      '${_formatSeconds(inSeconds)}:c=$colorToken',
    );
  }
  if (outSeconds > 0.0) {
    parts.add(
      'fade=t=${BookendFadeDirection.fadeOut.id}:st='
      '${_formatSeconds(outStart)}:d=${_formatSeconds(outSeconds)}:c=$colorToken',
    );
  }
  return parts.join(',');
}

BookendFadePlan _emptyPlan({
  required BookendFadeRequest request,
  required List<BookendFadeWarning> warnings,
  required double appliedFadeInSeconds,
  required double appliedFadeOutSeconds,
  required double fadeOutStartSeconds,
  required String color,
  required bool reportOnly,
  required bool ok,
  required BookendFadeErrorCode? errorCode,
}) {
  return BookendFadePlan(
    request: request,
    coreFilter: '',
    filterGraph: '',
    exportFilterGraph: '',
    previewFilterGraph: '',
    outputPixelFormat: request.intent == BookendFadeOutputIntent.preview
        ? BookendFadePlanner.previewPixelFormat
        : BookendFadePlanner.exportPixelFormat,
    exportPixelFormat: BookendFadePlanner.exportPixelFormat,
    previewPixelFormat: BookendFadePlanner.previewPixelFormat,
    outputDurationSeconds: request.durationSeconds,
    appliedFadeInSeconds: appliedFadeInSeconds,
    appliedFadeOutSeconds: appliedFadeOutSeconds,
    fadeOutStartSeconds: fadeOutStartSeconds,
    color: color,
    appliedFilter: false,
    reportOnly: reportOnly,
    pixelsUnchanged: true,
    ok: ok,
    errorCode: errorCode,
    filterNames: const <String>[],
    honesty: bookendFadeHonesty,
    warnings: warnings,
  );
}

double _clampFadeDuration({
  required double requested,
  required double programDuration,
  required String fieldName,
  required List<BookendFadeWarning> warnings,
}) {
  final finite = canonicalDouble(requested, fieldName);
  var clamped = finite;
  if (clamped < 0.0) {
    clamped = 0.0;
  }
  if (clamped > bookendFadeMaxFadeSeconds) {
    clamped = bookendFadeMaxFadeSeconds;
  }
  if (clamped > programDuration) {
    clamped = programDuration;
  }
  clamped = canonicalDouble(clamped, fieldName);
  if (clamped != finite) {
    warnings.add(
      BookendFadeWarning(
        code: BookendFadeWarningCode.fadeDurationClamped,
        message:
            '$fieldName clamped from ${finite.toStringAsFixed(3)}s to '
            '${clamped.toStringAsFixed(3)}s '
            '(program ${programDuration.toStringAsFixed(3)}s).',
      ),
    );
  }
  return clamped;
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
