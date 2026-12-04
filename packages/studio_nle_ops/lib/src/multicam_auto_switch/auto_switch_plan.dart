/// Immutable speaker-energy auto-switch plan, outcome wrapper, and the
/// FFmpeg trim/concat compiler. Web-safe: no dart:io.
///
/// The plan is a cut list plus a flattened, gapless shot table covering
/// `[0, sourceDurationMs]`. It does not run FFmpeg, and it does not
/// replace the Increment 19.01 sync planner or the ADR 0427 manual
/// switch session.
library;

import 'auto_switch_config.dart';
import 'auto_switch_json.dart';
import 'auto_switch_models.dart';

/// Deterministic auto-switch plan produced by
/// [SpeakerEnergyAutoSwitchPlanner].
final class SpeakerEnergyAutoSwitchPlan {
  SpeakerEnergyAutoSwitchPlan({
    required this.config,
    required int sourceDurationMs,
    required this.fps,
    required List<EnergyDrivenCutPoint> cuts,
    required List<AutoSwitchShotSegment> shots,
    required this.audioTrack,
    required List<SuppressedSwitchCandidate> suppressedCandidates,
    AutoSwitchFfmpegCompose? ffmpegCompose,
  }) : sourceDurationMs = _positive(sourceDurationMs, 'sourceDurationMs'),
       cuts = unmodifiableList(cuts),
       shots = unmodifiableList(shots),
       suppressedCandidates = unmodifiableList(suppressedCandidates),
       ffmpegCompose =
           ffmpegCompose ??
           compileAutoSwitchFfmpegCompose(
             shots: shots,
             audioTrack: audioTrack,
             sourceDurationMs: sourceDurationMs,
           ) {
    _validateCoverage(
      this.shots,
      this.sourceDurationMs,
      'shots',
    );
    _validateAudioCoverage(
      audioTrack.segments,
      this.sourceDurationMs,
    );
    for (final cut in this.cuts) {
      if (cut.atMs <= 0 || cut.atMs >= this.sourceDurationMs) {
        throw ArgumentError.value(
          cut.atMs,
          'cuts',
          'must lie strictly inside (0, sourceDurationMs)',
        );
      }
    }
    final expected = compileAutoSwitchFfmpegCompose(
      shots: this.shots,
      audioTrack: audioTrack,
      sourceDurationMs: this.sourceDurationMs,
    );
    if (this.ffmpegCompose != expected) {
      throw ArgumentError.value(
        this.ffmpegCompose.filterComplex,
        'ffmpegCompose',
        'does not match the deterministic trim/concat graph',
      );
    }
  }

  static const jsonKeys = <String>[
    'audioTrack',
    'config',
    'cuts',
    'ffmpegCompose',
    'fps',
    'shots',
    'sourceDurationMs',
    'suppressedCandidates',
  ];

  final SpeakerEnergyAutoSwitchConfig config;
  final int sourceDurationMs;
  final double fps;
  final List<EnergyDrivenCutPoint> cuts;
  final List<AutoSwitchShotSegment> shots;
  final AutoSwitchAudioTrack audioTrack;
  final List<SuppressedSwitchCandidate> suppressedCandidates;
  final AutoSwitchFfmpegCompose ffmpegCompose;

  Map<String, Object?> toJson() => {
    'audioTrack': audioTrack.toJson(),
    'config': config.toJson(),
    'cuts': [for (final cut in cuts) cut.toJson()],
    'ffmpegCompose': ffmpegCompose.toJson(),
    'fps': fps,
    'shots': [for (final shot in shots) shot.toJson()],
    'sourceDurationMs': sourceDurationMs,
    'suppressedCandidates': [
      for (final item in suppressedCandidates) item.toJson(),
    ],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeakerEnergyAutoSwitchPlan.fromJson(Map<String, Object?> json) =>
      SpeakerEnergyAutoSwitchPlan(
        config: SpeakerEnergyAutoSwitchConfig.fromJson(
          requireJsonMap(json, 'config'),
        ),
        sourceDurationMs: requireJsonInt(json, 'sourceDurationMs'),
        fps: requireJsonFinite(json, 'fps'),
        cuts: [
          for (final item in requireJsonList(json, 'cuts'))
            EnergyDrivenCutPoint.fromJson(asJsonMap(item, 'cuts[]')),
        ],
        shots: [
          for (final item in requireJsonList(json, 'shots'))
            AutoSwitchShotSegment.fromJson(asJsonMap(item, 'shots[]')),
        ],
        audioTrack: AutoSwitchAudioTrack.fromJson(
          requireJsonMap(json, 'audioTrack'),
        ),
        suppressedCandidates: [
          for (final item in requireJsonList(json, 'suppressedCandidates'))
            SuppressedSwitchCandidate.fromJson(
              asJsonMap(item, 'suppressedCandidates[]'),
            ),
        ],
        ffmpegCompose: AutoSwitchFfmpegCompose.fromJson(
          requireJsonMap(json, 'ffmpegCompose'),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is SpeakerEnergyAutoSwitchPlan &&
      other.config == config &&
      other.sourceDurationMs == sourceDurationMs &&
      other.fps == fps &&
      listEquals(other.cuts, cuts) &&
      listEquals(other.shots, shots) &&
      other.audioTrack == audioTrack &&
      listEquals(other.suppressedCandidates, suppressedCandidates) &&
      other.ffmpegCompose == ffmpegCompose;

  @override
  int get hashCode => Object.hash(
    config,
    sourceDurationMs,
    fps,
    Object.hashAll(cuts),
    Object.hashAll(shots),
    audioTrack,
    Object.hashAll(suppressedCandidates),
    ffmpegCompose,
  );

  @override
  String toString() =>
      'SpeakerEnergyAutoSwitchPlan(duration=$sourceDurationMs '
      'cuts=${cuts.length} shots=${shots.length})';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// Success-or-error wrapper returned by
/// [SpeakerEnergyAutoSwitchPlanner.plan].
final class SpeakerEnergyAutoSwitchOutcome {
  SpeakerEnergyAutoSwitchOutcome._({
    required this.isOk,
    this.errorCode,
    this.errorMessage,
    this.plan,
  });

  factory SpeakerEnergyAutoSwitchOutcome.ok(SpeakerEnergyAutoSwitchPlan plan) =>
      SpeakerEnergyAutoSwitchOutcome._(isOk: true, plan: plan);

  factory SpeakerEnergyAutoSwitchOutcome.error(String code, String message) {
    if (code.isEmpty) {
      throw ArgumentError.value(code, 'code', 'must not be empty');
    }
    return SpeakerEnergyAutoSwitchOutcome._(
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
  final SpeakerEnergyAutoSwitchPlan? plan;

  Map<String, Object?> toJson() => {
    'errorCode': errorCode,
    'errorMessage': errorMessage,
    'isOk': isOk,
    'plan': plan?.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeakerEnergyAutoSwitchOutcome.fromJson(Map<String, Object?> json) {
    final isOk = requireJsonBool(json, 'isOk');
    final planJson = json['plan'];
    if (isOk) {
      if (planJson == null) {
        throw ArgumentError.value(
          planJson,
          'plan',
          'required when isOk is true',
        );
      }
      return SpeakerEnergyAutoSwitchOutcome.ok(
        SpeakerEnergyAutoSwitchPlan.fromJson(asJsonMap(planJson, 'plan')),
      );
    }
    return SpeakerEnergyAutoSwitchOutcome.error(
      requireJsonString(json, 'errorCode'),
      requireJsonString(json, 'errorMessage'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SpeakerEnergyAutoSwitchOutcome &&
      other.isOk == isOk &&
      other.errorCode == errorCode &&
      other.errorMessage == errorMessage &&
      other.plan == plan;

  @override
  int get hashCode => Object.hash(isOk, errorCode, errorMessage, plan);

  @override
  String toString() => isOk
      ? 'SpeakerEnergyAutoSwitchOutcome.ok($plan)'
      : 'SpeakerEnergyAutoSwitchOutcome.error($errorCode: $errorMessage)';
}

void _validateCoverage(
  List<AutoSwitchShotSegment> shots,
  int sourceDurationMs,
  String name,
) {
  if (shots.isEmpty) {
    throw ArgumentError.value(shots, name, 'must not be empty');
  }
  if (shots.first.startMs != 0) {
    throw ArgumentError.value(
      shots.first.startMs,
      name,
      'must start at 0',
    );
  }
  if (shots.last.endMs != sourceDurationMs) {
    throw ArgumentError.value(
      shots.last.endMs,
      name,
      'must end at sourceDurationMs ($sourceDurationMs)',
    );
  }
  for (var i = 0; i < shots.length; i++) {
    final shot = shots[i];
    if (shot.endMs <= shot.startMs) {
      throw ArgumentError.value(shot.endMs, name, 'must be ordered');
    }
    if (i > 0 && shot.startMs != shots[i - 1].endMs) {
      throw ArgumentError.value(
        shot.startMs,
        name,
        'must be contiguous and non-overlapping',
      );
    }
  }
}

void _validateAudioCoverage(
  List<AutoSwitchAudioSegment> segments,
  int sourceDurationMs,
) {
  if (segments.isEmpty) {
    throw ArgumentError.value(segments, 'audioTrack.segments', 'must not be empty');
  }
  if (segments.first.startMs != 0) {
    throw ArgumentError.value(
      segments.first.startMs,
      'audioTrack.segments',
      'must start at 0',
    );
  }
  if (segments.last.endMs != sourceDurationMs) {
    throw ArgumentError.value(
      segments.last.endMs,
      'audioTrack.segments',
      'must end at sourceDurationMs ($sourceDurationMs)',
    );
  }
  for (var i = 1; i < segments.length; i++) {
    if (segments[i].startMs != segments[i - 1].endMs) {
      throw ArgumentError.value(
        segments[i].startMs,
        'audioTrack.segments',
        'must be contiguous and non-overlapping',
      );
    }
  }
}

/// Compile the deterministic FFmpeg trim / concat graph for [shots].
///
/// Inputs are listed in lexicographic `angleId` order. Each picture
/// shot is `trim`med from its angle (source times already include the
/// inverse sync offset) and concatenated. Audio either follows those
/// same windows or, when [audioTrack.lockedMaster] is true, is a
/// single `atrim` of the master angle covering the whole timeline.
AutoSwitchFfmpegCompose compileAutoSwitchFfmpegCompose({
  required List<AutoSwitchShotSegment> shots,
  required AutoSwitchAudioTrack audioTrack,
  required int sourceDurationMs,
  String outputFilename = AutoSwitchFfmpegCompose.outputPlaceholder,
}) {
  if (shots.isEmpty) {
    throw ArgumentError.value(shots, 'shots', 'must not be empty');
  }

  final angleIds = <String>{
    for (final shot in shots) shot.angleId,
    for (final segment in audioTrack.segments) segment.angleId,
  };
  final orderedIds = angleIds.toList()..sort();
  final inputs = <AutoSwitchFfmpegInput>[
    for (var i = 0; i < orderedIds.length; i++)
      AutoSwitchFfmpegInput(
        angleId: orderedIds[i],
        inputIndex: i,
        pathPlaceholder: AutoSwitchFfmpegCompose.anglePlaceholder(orderedIds[i]),
      ),
  ];
  final indexById = <String, int>{
    for (var i = 0; i < orderedIds.length; i++) orderedIds[i]: i,
  };

  final parts = <String>[];
  final videoPads = <String>[];
  for (var i = 0; i < shots.length; i++) {
    final shot = shots[i];
    final inputIndex = indexById[shot.angleId]!;
    final start = formatSecondsFromMs(_nonNegativeSource(shot.sourceInMs));
    final end = formatSecondsFromMs(_nonNegativeSource(shot.sourceOutMs));
    parts.add(
      '[$inputIndex:v]trim=start=$start:end=$end,setpts=PTS-STARTPTS[v$i]',
    );
    videoPads.add('[v$i]');
  }
  parts.add('${videoPads.join()}concat=n=${shots.length}:v=1:a=0[vout]');

  if (audioTrack.lockedMaster) {
    final masterId = audioTrack.masterAngleId!;
    final inputIndex = indexById[masterId]!;
    final first = audioTrack.segments.first;
    final last = audioTrack.segments.last;
    final start = formatSecondsFromMs(_nonNegativeSource(first.sourceInMs));
    final end = formatSecondsFromMs(_nonNegativeSource(last.sourceOutMs));
    parts.add(
      '[$inputIndex:a]atrim=start=$start:end=$end,asetpts=PTS-STARTPTS[aout]',
    );
  } else {
    final audioPads = <String>[];
    for (var i = 0; i < audioTrack.segments.length; i++) {
      final segment = audioTrack.segments[i];
      final inputIndex = indexById[segment.angleId]!;
      final start = formatSecondsFromMs(
        _nonNegativeSource(segment.sourceInMs),
      );
      final end = formatSecondsFromMs(
        _nonNegativeSource(segment.sourceOutMs),
      );
      parts.add(
        '[$inputIndex:a]atrim=start=$start:end=$end,asetpts=PTS-STARTPTS[a$i]',
      );
      audioPads.add('[a$i]');
    }
    parts.add(
      '${audioPads.join()}concat=n=${audioTrack.segments.length}:v=0:a=1[aout]',
    );
  }

  final filterComplex = parts.join(';');
  final args = <String>[
    '-hide_banner',
    '-loglevel',
    'error',
    '-y',
  ];
  for (final input in inputs) {
    args.addAll(['-i', input.pathPlaceholder]);
  }
  args.addAll([
    '-filter_complex',
    filterComplex,
    '-map',
    '[vout]',
    '-map',
    '[aout]',
    '-c:v',
    'libx264',
    '-preset',
    'ultrafast',
    '-pix_fmt',
    'yuv420p',
    '-c:a',
    'aac',
    '-ar',
    '48000',
    '-ac',
    '2',
    '-shortest',
    outputFilename,
  ]);

  return AutoSwitchFfmpegCompose(
    args: args,
    filterComplex: filterComplex,
    inputs: inputs,
    outputFilename: outputFilename,
  );
}

int _nonNegativeSource(int value) {
  if (value < 0) {
    throw ArgumentError.value(value, 'source time', 'must be >= 0 for FFmpeg trim');
  }
  requireSafeInt(value, 'source time');
  return value;
}
