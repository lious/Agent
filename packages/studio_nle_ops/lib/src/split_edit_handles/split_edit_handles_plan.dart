/// Immutable J/L-cut handle plan, outcome wrapper, and the FFmpeg
/// trim / atrim / concat / acrossfade compiler. Web-safe: no dart:io.
///
/// The plan does not run FFmpeg and does not replace the existing
/// `SplitEditJLCutOp` apply path.
library;

import 'split_edit_handles_config.dart';
import 'split_edit_handles_json.dart';
import 'split_edit_handles_models.dart';

/// Deterministic handle plan produced by [SplitEditHandlePlanner].
final class SplitEditHandlePlan {
  SplitEditHandlePlan({
    required this.config,
    required int sourceDurationMs,
    required this.fps,
    required List<SplitEditShotSpan> shots,
    required List<PlannedSplitEditHandle> handles,
    required List<SplitEditAudioWindow> audioWindows,
    required List<SuppressedSplitEditHandle> suppressedHandles,
    SplitEditHandleFfmpegCompose? ffmpegCompose,
  }) : sourceDurationMs = _positive(sourceDurationMs, 'sourceDurationMs'),
       shots = unmodifiableList(shots),
       handles = unmodifiableList(handles),
       audioWindows = unmodifiableList(audioWindows),
       suppressedHandles = unmodifiableList(suppressedHandles),
       ffmpegCompose =
           ffmpegCompose ??
           compileSplitEditHandleFfmpegCompose(
             shots: shots,
             handles: handles,
             audioWindows: audioWindows,
             sourceDurationMs: sourceDurationMs,
           ) {
    _validateShots(this.shots, this.sourceDurationMs);
    if (this.handles.length != this.shots.length - 1) {
      throw ArgumentError.value(
        this.handles.length,
        'handles',
        'must equal shots.length - 1',
      );
    }
    for (var i = 0; i < this.handles.length; i++) {
      final handle = this.handles[i];
      final outgoing = this.shots[i];
      final incoming = this.shots[i + 1];
      if (handle.atMs != incoming.startMs || handle.atMs != outgoing.endMs) {
        throw ArgumentError.value(
          handle.atMs,
          'handles[$i].atMs',
          'must equal the picture joint at ${incoming.startMs}',
        );
      }
      if (handle.outgoingShotId != outgoing.shotId ||
          handle.incomingShotId != incoming.shotId) {
        throw ArgumentError.value(
          handle.cutId,
          'handles[$i]',
          'shot ids must match the surrounding shots',
        );
      }
    }
    _validateAudioWindows(this.audioWindows, this.sourceDurationMs);
    final expected = compileSplitEditHandleFfmpegCompose(
      shots: this.shots,
      handles: this.handles,
      audioWindows: this.audioWindows,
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
    'audioWindows',
    'config',
    'ffmpegCompose',
    'fps',
    'handles',
    'shots',
    'sourceDurationMs',
    'suppressedHandles',
  ];

  final SplitEditHandleConfig config;
  final int sourceDurationMs;
  final double fps;
  final List<SplitEditShotSpan> shots;
  final List<PlannedSplitEditHandle> handles;
  final List<SplitEditAudioWindow> audioWindows;
  final List<SuppressedSplitEditHandle> suppressedHandles;
  final SplitEditHandleFfmpegCompose ffmpegCompose;

  Map<String, Object?> toJson() => {
    'audioWindows': [for (final window in audioWindows) window.toJson()],
    'config': config.toJson(),
    'ffmpegCompose': ffmpegCompose.toJson(),
    'fps': fps,
    'handles': [for (final handle in handles) handle.toJson()],
    'shots': [for (final shot in shots) shot.toJson()],
    'sourceDurationMs': sourceDurationMs,
    'suppressedHandles': [
      for (final item in suppressedHandles) item.toJson(),
    ],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditHandlePlan.fromJson(Map<String, Object?> json) =>
      SplitEditHandlePlan(
        config: SplitEditHandleConfig.fromJson(requireJsonMap(json, 'config')),
        sourceDurationMs: requireJsonInt(json, 'sourceDurationMs'),
        fps: requireJsonFinite(json, 'fps'),
        shots: [
          for (final item in requireJsonList(json, 'shots'))
            SplitEditShotSpan.fromJson(asJsonMap(item, 'shots[]')),
        ],
        handles: [
          for (final item in requireJsonList(json, 'handles'))
            PlannedSplitEditHandle.fromJson(asJsonMap(item, 'handles[]')),
        ],
        audioWindows: [
          for (final item in requireJsonList(json, 'audioWindows'))
            SplitEditAudioWindow.fromJson(asJsonMap(item, 'audioWindows[]')),
        ],
        suppressedHandles: [
          for (final item in requireJsonList(json, 'suppressedHandles'))
            SuppressedSplitEditHandle.fromJson(
              asJsonMap(item, 'suppressedHandles[]'),
            ),
        ],
        ffmpegCompose: SplitEditHandleFfmpegCompose.fromJson(
          requireJsonMap(json, 'ffmpegCompose'),
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is SplitEditHandlePlan &&
      other.config == config &&
      other.sourceDurationMs == sourceDurationMs &&
      other.fps == fps &&
      listEquals(other.shots, shots) &&
      listEquals(other.handles, handles) &&
      listEquals(other.audioWindows, audioWindows) &&
      listEquals(other.suppressedHandles, suppressedHandles) &&
      other.ffmpegCompose == ffmpegCompose;

  @override
  int get hashCode => Object.hash(
    config,
    sourceDurationMs,
    fps,
    Object.hashAll(shots),
    Object.hashAll(handles),
    Object.hashAll(audioWindows),
    Object.hashAll(suppressedHandles),
    ffmpegCompose,
  );

  @override
  String toString() =>
      'SplitEditHandlePlan(duration=$sourceDurationMs '
      'handles=${handles.length} suppressed=${suppressedHandles.length})';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// Success-or-error wrapper returned by [SplitEditHandlePlanner.plan].
final class SplitEditHandleOutcome {
  SplitEditHandleOutcome._({
    required this.isOk,
    this.errorCode,
    this.errorMessage,
    this.plan,
  });

  factory SplitEditHandleOutcome.ok(SplitEditHandlePlan plan) =>
      SplitEditHandleOutcome._(isOk: true, plan: plan);

  factory SplitEditHandleOutcome.error(String code, String message) {
    if (code.isEmpty) {
      throw ArgumentError.value(code, 'code', 'must not be empty');
    }
    return SplitEditHandleOutcome._(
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
  final SplitEditHandlePlan? plan;

  Map<String, Object?> toJson() => {
    'errorCode': errorCode,
    'errorMessage': errorMessage,
    'isOk': isOk,
    'plan': plan?.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditHandleOutcome.fromJson(Map<String, Object?> json) {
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
      return SplitEditHandleOutcome.ok(
        SplitEditHandlePlan.fromJson(asJsonMap(planJson, 'plan')),
      );
    }
    return SplitEditHandleOutcome.error(
      requireJsonString(json, 'errorCode'),
      requireJsonString(json, 'errorMessage'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SplitEditHandleOutcome &&
      other.isOk == isOk &&
      other.errorCode == errorCode &&
      other.errorMessage == errorMessage &&
      other.plan == plan;

  @override
  int get hashCode => Object.hash(isOk, errorCode, errorMessage, plan);

  @override
  String toString() => isOk
      ? 'SplitEditHandleOutcome.ok($plan)'
      : 'SplitEditHandleOutcome.error($errorCode: $errorMessage)';
}

void _validateShots(List<SplitEditShotSpan> shots, int sourceDurationMs) {
  if (shots.isEmpty) {
    throw ArgumentError.value(shots, 'shots', 'must not be empty');
  }
  if (shots.first.startMs != 0) {
    throw ArgumentError.value(shots.first.startMs, 'shots', 'must start at 0');
  }
  if (shots.last.endMs != sourceDurationMs) {
    throw ArgumentError.value(
      shots.last.endMs,
      'shots',
      'must end at sourceDurationMs ($sourceDurationMs)',
    );
  }
  for (var i = 0; i < shots.length; i++) {
    final shot = shots[i];
    if (shot.endMs <= shot.startMs) {
      throw ArgumentError.value(shot.endMs, 'shots', 'must be ordered');
    }
    if (i > 0 && shot.startMs != shots[i - 1].endMs) {
      throw ArgumentError.value(
        shot.startMs,
        'shots',
        'must be contiguous and non-overlapping',
      );
    }
  }
}

void _validateAudioWindows(
  List<SplitEditAudioWindow> windows,
  int sourceDurationMs,
) {
  if (windows.isEmpty) {
    throw ArgumentError.value(windows, 'audioWindows', 'must not be empty');
  }
  if (windows.first.timelineStartMs != 0) {
    throw ArgumentError.value(
      windows.first.timelineStartMs,
      'audioWindows',
      'must start at 0',
    );
  }
  if (windows.last.timelineEndMs != sourceDurationMs) {
    throw ArgumentError.value(
      windows.last.timelineEndMs,
      'audioWindows',
      'must end at sourceDurationMs ($sourceDurationMs)',
    );
  }
  for (var i = 1; i < windows.length; i++) {
    final prev = windows[i - 1];
    final next = windows[i];
    if (next.timelineStartMs > prev.timelineEndMs) {
      throw ArgumentError.value(
        next.timelineStartMs,
        'audioWindows',
        'must not leave a timeline gap',
      );
    }
    if (next.timelineStartMs < 0) {
      throw ArgumentError.value(
        next.timelineStartMs,
        'audioWindows',
        'must be non-negative',
      );
    }
    // Overlaps are legal (documentary overlap) but a window must not
    // start after the previous one ends, and must not be reversed.
    if (next.timelineEndMs <= next.timelineStartMs) {
      throw ArgumentError.value(
        next.timelineEndMs,
        'audioWindows',
        'must be ordered',
      );
    }
  }
}

/// Compile the deterministic FFmpeg trim / atrim / concat / acrossfade
/// graph for [shots] and [audioWindows].
///
/// Picture cuts stay on the shot joints. Audio windows already include
/// J/L handle offsets; adjacent windows that overlap are joined with
/// `acrossfade`, otherwise with `concat`.
SplitEditHandleFfmpegCompose compileSplitEditHandleFfmpegCompose({
  required List<SplitEditShotSpan> shots,
  required List<PlannedSplitEditHandle> handles,
  required List<SplitEditAudioWindow> audioWindows,
  required int sourceDurationMs,
  String outputFilename = SplitEditHandleFfmpegCompose.defaultOutputFilename,
}) {
  if (shots.isEmpty) {
    throw ArgumentError.value(shots, 'shots', 'must not be empty');
  }
  if (audioWindows.isEmpty) {
    throw ArgumentError.value(
      audioWindows,
      'audioWindows',
      'must not be empty',
    );
  }
  if (handles.length != shots.length - 1) {
    throw ArgumentError.value(
      handles.length,
      'handles',
      'must equal shots.length - 1',
    );
  }
  if (sourceDurationMs <= 0) {
    throw ArgumentError.value(
      sourceDurationMs,
      'sourceDurationMs',
      'must be > 0',
    );
  }

  final inputs = <SplitEditHandleFfmpegInput>[
    for (var i = 0; i < shots.length; i++)
      SplitEditHandleFfmpegInput(
        shotId: shots[i].shotId,
        inputIndex: i,
        pathPlaceholder: SplitEditHandleFfmpegCompose.shotPlaceholder(
          shots[i].shotId,
        ),
      ),
  ];
  final indexById = <String, int>{
    for (var i = 0; i < shots.length; i++) shots[i].shotId: i,
  };

  final parts = <String>[];
  final videoPads = <String>[];
  for (var i = 0; i < shots.length; i++) {
    final shot = shots[i];
    final start = formatSecondsFromMs(shot.sourceInMs);
    final end = formatSecondsFromMs(shot.sourceOutMs);
    parts.add(
      '[$i:v]trim=start=$start:end=$end,setpts=PTS-STARTPTS[v$i]',
    );
    videoPads.add('[v$i]');
  }
  parts.add('${videoPads.join()}concat=n=${shots.length}:v=1:a=0[vout]');

  final audioPads = <String>[];
  for (var i = 0; i < audioWindows.length; i++) {
    final window = audioWindows[i];
    final inputIndex = indexById[window.shotId];
    if (inputIndex == null) {
      throw ArgumentError.value(
        window.shotId,
        'audioWindows[$i].shotId',
        'does not match a shot',
      );
    }
    final start = formatSecondsFromMs(window.sourceInMs);
    final end = formatSecondsFromMs(window.sourceOutMs);
    final pad = audioWindows.length == 1 ? '[aout]' : '[a$i]';
    parts.add(
      '[$inputIndex:a]atrim=start=$start:end=$end,asetpts=PTS-STARTPTS$pad',
    );
    audioPads.add(pad);
  }

  if (audioWindows.length > 1) {
    var currentPad = audioPads.first;
    var currentEnd = audioWindows.first.timelineEndMs;
    for (var i = 1; i < audioWindows.length; i++) {
      final window = audioWindows[i];
      final overlap = currentEnd - window.timelineStartMs;
      final outPad = i == audioWindows.length - 1 ? '[aout]' : '[ax$i]';
      if (overlap > 0) {
        final overlapSec = formatSecondsFromMs(overlap);
        parts.add(
          '$currentPad${audioPads[i]}acrossfade=d=$overlapSec:c1=tri:c2=tri'
          '$outPad',
        );
      } else if (overlap == 0) {
        parts.add(
          '$currentPad${audioPads[i]}concat=n=2:v=0:a=1$outPad',
        );
      } else {
        throw ArgumentError.value(
          overlap,
          'audioWindows',
          'must not leave a gap between windows',
        );
      }
      currentPad = outPad;
      currentEnd = window.timelineEndMs;
    }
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

  return SplitEditHandleFfmpegCompose(
    args: args,
    filterComplex: filterComplex,
    inputs: inputs,
    outputFilename: outputFilename,
  );
}
