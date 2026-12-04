/// Deterministic filler-cut plan, keep/cut statistics, FFmpeg command
/// list, and the success / error outcome wrapper. Web-safe: no dart:io.
library;

import 'filler_cut_config.dart';
import 'filler_cut_json.dart';
import 'filler_cut_models.dart';

/// Compiled result of a successful [FillerCutPlanner] run: ripple-cut
/// intervals, retained segments, suppression records, and a
/// deterministic FFmpeg trim/concat command plan.
///
/// This increment only emits cut points. Room-tone fill after a ripple
/// delete is Increment 22.01's responsibility.
final class FillerCutPlan {
  FillerCutPlan({
    required this.config,
    required int sourceDurationMs,
    required List<FillerRippleCutInterval> cuts,
    required List<FillerKeptSegment> keptSegments,
    required List<int> keptWords,
    required List<FillerCutSuppressedHit> suppressed,
    required List<FillerCutFfmpegCommand> ffmpegCutCommands,
    required int totalWordCount,
  }) : sourceDurationMs = _source(sourceDurationMs),
       fps = config.fps,
       cuts = unmodifiableList(cuts),
       keptSegments = unmodifiableList(keptSegments),
       keptWords = unmodifiableList(keptWords),
       suppressed = unmodifiableList(suppressed),
       ffmpegCutCommands = unmodifiableList(ffmpegCutCommands),
       totalWordCount = _nonNegative(totalWordCount, 'totalWordCount'),
       remainingDurationMs = _remaining(
         sourceDurationMs,
         cuts,
         keptSegments,
       ) {
    _validateCuts(this.sourceDurationMs, this.cuts);
    _validateKept(this.sourceDurationMs, this.keptSegments, this.cuts);
    if (this.ffmpegCutCommands.isEmpty) {
      throw ArgumentError.value(
        this.ffmpegCutCommands,
        'ffmpegCutCommands',
        'must contain at least one command (use a copy no-op when there '
            'are no cuts)',
      );
    }
  }

  static const jsonKeys = <String>[
    'config',
    'cuts',
    'ffmpegCutCommands',
    'fps',
    'keptSegments',
    'keptWordCount',
    'keptWords',
    'remainingDurationMs',
    'sourceDurationMs',
    'suppressed',
    'totalWordCount',
  ];

  final FillerCutConfig config;
  final int sourceDurationMs;
  final double fps;
  final List<FillerRippleCutInterval> cuts;
  final List<FillerKeptSegment> keptSegments;
  final List<int> keptWords;
  final List<FillerCutSuppressedHit> suppressed;
  final List<FillerCutFfmpegCommand> ffmpegCutCommands;
  final int remainingDurationMs;
  final int totalWordCount;

  int get keptWordCount => keptWords.length;

  int get cutDurationMs => sourceDurationMs - remainingDurationMs;

  Map<String, Object?> toJson() => {
    'config': config.toJson(),
    'cuts': [for (final cut in cuts) cut.toJson()],
    'ffmpegCutCommands': [
      for (final command in ffmpegCutCommands) command.toJson(),
    ],
    'fps': fps,
    'keptSegments': [for (final segment in keptSegments) segment.toJson()],
    'keptWordCount': keptWordCount,
    'keptWords': List<int>.from(keptWords),
    'remainingDurationMs': remainingDurationMs,
    'sourceDurationMs': sourceDurationMs,
    'suppressed': [for (final hit in suppressed) hit.toJson()],
    'totalWordCount': totalWordCount,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerCutPlan.fromJson(Map<String, Object?> json) => FillerCutPlan(
    config: FillerCutConfig.fromJson(requireJsonMap(json, 'config')),
    sourceDurationMs: requireJsonInt(json, 'sourceDurationMs'),
    cuts: [
      for (final item in requireJsonList(json, 'cuts'))
        FillerRippleCutInterval.fromJson(asJsonMap(item, 'cuts[]')),
    ],
    keptSegments: [
      for (final item in requireJsonList(json, 'keptSegments'))
        FillerKeptSegment.fromJson(asJsonMap(item, 'keptSegments[]')),
    ],
    keptWords: requireJsonIntList(json, 'keptWords'),
    suppressed: [
      for (final item in requireJsonList(json, 'suppressed'))
        FillerCutSuppressedHit.fromJson(asJsonMap(item, 'suppressed[]')),
    ],
    ffmpegCutCommands: [
      for (final item in requireJsonList(json, 'ffmpegCutCommands'))
        FillerCutFfmpegCommand.fromJson(asJsonMap(item, 'ffmpegCutCommands[]')),
    ],
    totalWordCount: requireJsonInt(json, 'totalWordCount'),
  );

  @override
  bool operator ==(Object other) =>
      other is FillerCutPlan &&
      other.config == config &&
      other.sourceDurationMs == sourceDurationMs &&
      other.fps == fps &&
      listEquals(other.cuts, cuts) &&
      listEquals(other.keptSegments, keptSegments) &&
      listEquals(other.keptWords, keptWords) &&
      listEquals(other.suppressed, suppressed) &&
      listEquals(other.ffmpegCutCommands, ffmpegCutCommands) &&
      other.remainingDurationMs == remainingDurationMs &&
      other.totalWordCount == totalWordCount;

  @override
  int get hashCode => Object.hash(
    config,
    sourceDurationMs,
    fps,
    Object.hashAll(cuts),
    Object.hashAll(keptSegments),
    Object.hashAll(keptWords),
    Object.hashAll(suppressed),
    Object.hashAll(ffmpegCutCommands),
    remainingDurationMs,
    totalWordCount,
  );

  @override
  String toString() =>
      'FillerCutPlan(source=$sourceDurationMs remaining=$remainingDurationMs '
      'cuts=${cuts.length} kept=${keptSegments.length})';

  static int _source(int value) {
    requirePositiveInt(value, 'sourceDurationMs');
    requireSafeInt(value, 'sourceDurationMs');
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }

  static int _remaining(
    int sourceDurationMs,
    List<FillerRippleCutInterval> cuts,
    List<FillerKeptSegment> keptSegments,
  ) {
    var cutSum = 0;
    for (final cut in cuts) {
      cutSum += cut.durationMs;
    }
    var keepSum = 0;
    for (final segment in keptSegments) {
      keepSum += segment.durationMs;
    }
    final remaining = sourceDurationMs - cutSum;
    if (remaining < 0) {
      throw ArgumentError.value(
        cutSum,
        'cuts',
        'cut duration $cutSum exceeds source $sourceDurationMs',
      );
    }
    if (keepSum != remaining) {
      throw ArgumentError.value(
        keepSum,
        'keptSegments',
        'kept duration $keepSum must equal source - cuts ($remaining)',
      );
    }
    return remaining;
  }

  static void _validateCuts(
    int sourceDurationMs,
    List<FillerRippleCutInterval> cuts,
  ) {
    for (var i = 0; i < cuts.length; i++) {
      final cut = cuts[i];
      if (cut.endMs > sourceDurationMs) {
        throw ArgumentError.value(
          cut.endMs,
          'cuts[$i].endMs',
          'must be <= sourceDurationMs ($sourceDurationMs)',
        );
      }
      if (i > 0 && cut.startMs < cuts[i - 1].endMs) {
        throw ArgumentError.value(
          cut.startMs,
          'cuts[$i].startMs',
          'must not overlap previous cut ending at ${cuts[i - 1].endMs}',
        );
      }
    }
  }

  static void _validateKept(
    int sourceDurationMs,
    List<FillerKeptSegment> kept,
    List<FillerRippleCutInterval> cuts,
  ) {
    for (var i = 0; i < kept.length; i++) {
      final segment = kept[i];
      if (segment.endMs > sourceDurationMs) {
        throw ArgumentError.value(
          segment.endMs,
          'keptSegments[$i].endMs',
          'must be <= sourceDurationMs ($sourceDurationMs)',
        );
      }
      if (i > 0 && segment.startMs < kept[i - 1].endMs) {
        throw ArgumentError.value(
          segment.startMs,
          'keptSegments[$i].startMs',
          'must not overlap or precede previous keep',
        );
      }
    }
  }
}

/// Success-or-error wrapper so missing / invalid word timestamps are
/// returned as a stable error code rather than a forged plan.
final class FillerCutOutcome {
  FillerCutOutcome._({
    required this.isOk,
    this.errorCode,
    this.errorMessage,
    this.plan,
  });

  factory FillerCutOutcome.ok(FillerCutPlan plan) =>
      FillerCutOutcome._(isOk: true, plan: plan);

  factory FillerCutOutcome.error(String code, String message) {
    if (code.isEmpty) {
      throw ArgumentError.value(code, 'code', 'must not be empty');
    }
    return FillerCutOutcome._(
      isOk: false,
      errorCode: code,
      errorMessage: message,
    );
  }

  static const jsonKeys = <String>[
    'errorCode',
    'errorMessage',
    'isOk',
    'plan',
  ];

  final bool isOk;
  final String? errorCode;
  final String? errorMessage;
  final FillerCutPlan? plan;

  Map<String, Object?> toJson() => {
    'errorCode': errorCode,
    'errorMessage': errorMessage,
    'isOk': isOk,
    'plan': plan?.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerCutOutcome.fromJson(Map<String, Object?> json) {
    final isOk = requireJsonBool(json, 'isOk');
    final planJson = json['plan'];
    if (isOk) {
      if (planJson == null) {
        throw ArgumentError.value(planJson, 'plan', 'required when isOk is true');
      }
      return FillerCutOutcome.ok(
        FillerCutPlan.fromJson(asJsonMap(planJson, 'plan')),
      );
    }
    return FillerCutOutcome.error(
      requireJsonString(json, 'errorCode'),
      requireJsonString(json, 'errorMessage'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FillerCutOutcome &&
      other.isOk == isOk &&
      other.errorCode == errorCode &&
      other.errorMessage == errorMessage &&
      other.plan == plan;

  @override
  int get hashCode => Object.hash(isOk, errorCode, errorMessage, plan);

  @override
  String toString() => isOk
      ? 'FillerCutOutcome.ok($plan)'
      : 'FillerCutOutcome.error($errorCode: $errorMessage)';
}
