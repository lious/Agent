import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/src/audio/i023_pulse_telemetry_summary.dart';
import 'package:test/test.dart';

/// I-023 Slice 3: Pure-Dart fail-closed Pulse telemetry aggregator tests +
/// Linux local dual `module-null-sink` 15-cycle interleaved combined soak test
/// (start -> play -> rapid seek -> pause -> resume -> rebind -> near-tail seek
/// -> pause/resume).
///
/// Scope & honesty note:
/// - Verifies Linux local virtual `module-null-sink` behavior only.
/// - Single green run NEVER proves intermittent real-hardware underruns are
///   permanently fixed or accepted across 6 platforms; I-023 stays open.
String? _resolveMediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) {
    return env;
  }
  final candidates = [
    '${Directory.current.path}/../../native/studio_media/build/libstudio_media.so',
    '${Directory.current.path}/native/studio_media/build/libstudio_media.so',
  ];
  for (final path in candidates) {
    final normalized = File(path).absolute.path;
    if (File(normalized).existsSync()) return normalized;
  }
  return null;
}

typedef _MallocNative = ffi.Pointer<ffi.Uint8> Function(ffi.IntPtr);
typedef _MallocDart = ffi.Pointer<ffi.Uint8> Function(int);
typedef _FreeNative = ffi.Void Function(ffi.Pointer<ffi.Uint8>);
typedef _FreeDart = void Function(ffi.Pointer<ffi.Uint8>);
typedef _SetEnvNative = ffi.Int32 Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
  ffi.Int32,
);
typedef _SetEnvDart = int Function(
  ffi.Pointer<ffi.Uint8>,
  ffi.Pointer<ffi.Uint8>,
  int,
);

void _setProcessEnv(String key, String value) {
  final libc = ffi.DynamicLibrary.process();
  final malloc = libc.lookupFunction<_MallocNative, _MallocDart>('malloc');
  final free = libc.lookupFunction<_FreeNative, _FreeDart>('free');
  final setenv = libc.lookupFunction<_SetEnvNative, _SetEnvDart>('setenv');

  ffi.Pointer<ffi.Uint8> toCString(String text) {
    final bytes = utf8.encode(text);
    final ptr = malloc(bytes.length + 1);
    final view = ptr.asTypedList(bytes.length + 1);
    view.setAll(0, bytes);
    view[bytes.length] = 0;
    return ptr;
  }

  final keyPtr = toCString(key);
  final valPtr = toCString(value);
  try {
    final rc = setenv(keyPtr, valPtr, 1);
    if (rc != 0) {
      throw StateError('setenv($key) failed with rc=$rc');
    }
  } finally {
    free(keyPtr);
    free(valPtr);
  }
}

void _writeStereoSineF32(File file, int sampleCount) {
  final data = Float32List(sampleCount * 2);
  const twoPiFreq = 2.0 * math.pi * 440.0 / 48000.0;
  for (var i = 0; i < sampleCount; i++) {
    final v = (0.15 * math.sin(i * twoPiFreq)).toDouble();
    data[i * 2] = v;
    data[i * 2 + 1] = v;
  }
  file.writeAsBytesSync(data.buffer.asUint8List(), flush: true);
}

Future<Map<String, dynamic>> _waitForStatus(
  NativeMedia media,
  bool Function(Map<String, dynamic>) predicate, {
  Duration timeout = const Duration(seconds: 3),
}) async {
  final sw = Stopwatch()..start();
  Map<String, dynamic> last = const {};
  while (sw.elapsed < timeout) {
    last = media.playback({'op': 'status'});
    if (predicate(last)) return last;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  throw StateError('Timed out waiting for playback status; last=$last');
}

void main() {
  group('I023PulseTelemetryAggregator (pure-Dart fail-closed)', () {
    Map<String, Object?> healthySnapshot({
      int underruns = 0,
      int underflowIndexBytes = -1,
      int writableBytesAtUnderflow = -1,
      int uncorkPrefillElapsedUsec = 420,
      String clockSource = 'pulse-service-noninterpolated',
      bool physicalPresentationVerified = false,
      String? fault,
    }) {
      return <String, Object?>{
        'underruns': underruns,
        'underflowIndexBytes': underflowIndexBytes,
        'writableBytesAtUnderflow': writableBytesAtUnderflow,
        'uncorkPrefillElapsedUsec': uncorkPrefillElapsedUsec,
        'clockSource': clockSource,
        'physicalPresentationVerified': physicalPresentationVerified,
        'fault': ?fault,
      };
    }

    test('fails closed on underrun, fault, clockSource drift, or physicalPresentationVerified=true', () {
      final cleanA = I023PulseTelemetryAggregator.summarize([
        healthySnapshot(uncorkPrefillElapsedUsec: 310),
        healthySnapshot(uncorkPrefillElapsedUsec: 790),
      ]);
      final cleanB = I023PulseTelemetryAggregator.summarize([
        healthySnapshot(uncorkPrefillElapsedUsec: 310),
        healthySnapshot(uncorkPrefillElapsedUsec: 790),
      ]);
      expect(cleanA.passed, isTrue);
      expect(cleanA.sampleCount, 2);
      expect(cleanA.totalUnderruns, 0);
      expect(cleanA.faultCount, 0);
      expect(cleanA.maxUncorkPrefillElapsedUsec, 790);
      expect(cleanA.minWritableBytesAtUnderflow, isNull);
      expect(cleanA.allClockSourcesNonInterpolated, isTrue);
      expect(cleanA.anyPhysicalPresentationClaimed, isFalse);
      expect(cleanA.verifiedOnLinuxNullSinkOnly, isTrue);
      expect(cleanA.realHardwareAccepted, isFalse);
      expect(cleanA.i023Closed, isFalse);
      expect(jsonEncode(cleanA.toJson()), jsonEncode(cleanB.toJson()));

      // Empty snapshots fail closed.
      final empty = I023PulseTelemetryAggregator.summarize(const []);
      expect(empty.passed, isFalse);
      expect(empty.sampleCount, 0);

      // Underrun > 0 fails closed and records minWritableBytesAtUnderflow.
      final withUnderrun = I023PulseTelemetryAggregator.summarize([
        healthySnapshot(),
        healthySnapshot(
          underruns: 1,
          underflowIndexBytes: 4096,
          writableBytesAtUnderflow: 16384,
        ),
      ]);
      expect(withUnderrun.passed, isFalse);
      expect(withUnderrun.totalUnderruns, 1);
      expect(withUnderrun.minWritableBytesAtUnderflow, 16384);

      // Fault string fails closed.
      final withFault = I023PulseTelemetryAggregator.summarize([
        healthySnapshot(fault: 'underrun'),
      ]);
      expect(withFault.passed, isFalse);
      expect(withFault.faultCount, 1);

      // Clock source drift fails closed.
      final withClockDrift = I023PulseTelemetryAggregator.summarize([
        healthySnapshot(clockSource: 'wall-clock-interpolated'),
      ]);
      expect(withClockDrift.passed, isFalse);
      expect(withClockDrift.allClockSourcesNonInterpolated, isFalse);

      // False physicalPresentationVerified claim fails closed.
      final withFalsePhysicalClaim = I023PulseTelemetryAggregator.summarize([
        healthySnapshot(physicalPresentationVerified: true),
      ]);
      expect(withFalsePhysicalClaim.passed, isFalse);
      expect(withFalsePhysicalClaim.anyPhysicalPresentationClaimed, isTrue);
    });
  });

  if (!Platform.isLinux) {
    test('Linux-only PulseAudio Slice 3 combined soak skipped on non-Linux', () {
      print('SKIP: non-Linux host');
    });
    return;
  }

  final lib = _resolveMediaLibrary();
  const sinkA = 'studio_i023_soak_a';
  const sinkB = 'studio_i023_soak_b';

  Process? pulseProc;
  Directory? tempRoot;

  setUpAll(() async {
    if (lib == null) {
      fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
    }
    tempRoot = Directory.systemTemp.createTempSync('studio_i023_slice3_');
    final runtimeDir = Directory('${tempRoot!.path}/run')..createSync();
    final homeDir = Directory('${tempRoot!.path}/home')..createSync();
    final socketPath = '${runtimeDir.path}/pulse.sock';
    final serverUri = 'unix:$socketPath';

    pulseProc = await Process.start(
      'pulseaudio',
      [
        '--daemonize=no',
        '--disallow-exit',
        '--exit-idle-time=-1',
        '--use-pid-file=no',
        '--load=module-native-protocol-unix auth-anonymous=1 socket=$socketPath',
        '--load=module-null-sink sink_name=$sinkA',
        '--load=module-null-sink sink_name=$sinkB',
      ],
      environment: {
        ...Platform.environment,
        'HOME': homeDir.path,
        'XDG_RUNTIME_DIR': runtimeDir.path,
        'DBUS_SESSION_BUS_ADDRESS': '',
      },
    );

    final sw = Stopwatch()..start();
    var ready = false;
    while (sw.elapsed < const Duration(seconds: 5)) {
      if (File(socketPath).existsSync()) {
        final probe = await Process.run(
          'pactl',
          ['list', 'short', 'sinks'],
          environment: {
            ...Platform.environment,
            'HOME': homeDir.path,
            'XDG_RUNTIME_DIR': runtimeDir.path,
            'PULSE_SERVER': serverUri,
            'DBUS_SESSION_BUS_ADDRESS': '',
          },
        );
        final out = probe.stdout.toString();
        if (probe.exitCode == 0 && out.contains(sinkA) && out.contains(sinkB)) {
          ready = true;
          break;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (!ready) {
      fail('isolated PulseAudio dual null-sink did not become ready');
    }

    _setProcessEnv('PULSE_SERVER', serverUri);
    _setProcessEnv('XDG_RUNTIME_DIR', runtimeDir.path);
  });

  tearDownAll(() async {
    pulseProc?.kill(ProcessSignal.sigterm);
    await pulseProc?.exitCode.timeout(
      const Duration(seconds: 2),
      onTimeout: () {
        pulseProc?.kill(ProcessSignal.sigkill);
        return -1;
      },
    );
    if (tempRoot != null && tempRoot!.existsSync()) {
      tempRoot!.deleteSync(recursive: true);
    }
  });

  test('dual null-sink 15-cycle interleaved combined soak passes fail-closed telemetry summary', () async {
    final pcmFile = File('${tempRoot!.path}/combined_soak_48k.f32');
    const sampleCount = 48000 * 6; // 6s @ 48kHz stereo f32le
    _writeStereoSineF32(pcmFile, sampleCount);

    final media = NativeMedia.open(lib!, Namespace('studio', 'local', 'i023-slice3'));
    final snapshots = <Map<String, Object?>>[];

    try {
      media.playback({
        'op': 'open',
        'path': pcmFile.path,
        'sampleCount': sampleCount,
        'startSample': 0,
        'paused': false,
        'sink': sinkA,
      });

      final initial = await _waitForStatus(
        media,
        (s) => s['state'] == 'playing' && (s['timingUpdates'] as int? ?? 0) >= 1,
      );
      snapshots.add(Map<String, Object?>.from(initial));

      for (var cycle = 0; cycle < 15; cycle++) {
        final targetSink = cycle.isEven ? sinkB : sinkA;
        final midSeek = ((cycle + 1) * 11003) % (sampleCount - 4096);
        final nearTailSeek = sampleCount - 512;

        // 1. Rapid seek while playing.
        final beforeSeek = media.playback({'op': 'status'});
        final beforeSeekEpoch = beforeSeek['epoch'] as int;
        media.playback({'op': 'seek', 'sample': midSeek});
        final afterMidSeek = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > beforeSeekEpoch &&
              s['state'] == 'playing' &&
              (s['submittedAtUncorkFrames'] as int? ?? -1) >= 0,
        );
        expect(afterMidSeek['baseSample'], midSeek);
        snapshots.add(Map<String, Object?>.from(afterMidSeek));

        // 2. Pause -> resume.
        media.playback({'op': 'pause'});
        await _waitForStatus(media, (s) => s['state'] == 'paused');
        final beforeResumeEpoch = media.playback({'op': 'status'})['epoch'] as int;
        media.playback({'op': 'resume'});
        final afterResume = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) >= beforeResumeEpoch &&
              s['state'] == 'playing' &&
              (s['timingUpdates'] as int? ?? 0) >= 1,
        );
        snapshots.add(Map<String, Object?>.from(afterResume));

        // 3. Rebind to alternate null-sink -> resume.
        final beforeRebindEpoch = media.playback({'op': 'status'})['epoch'] as int;
        media.playback({'op': 'rebind', 'sink': targetSink});
        await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > beforeRebindEpoch &&
              s['state'] == 'paused' &&
              s['sink'] == targetSink,
        );
        media.playback({'op': 'resume'});
        final afterRebindResume = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > beforeRebindEpoch &&
              s['state'] == 'playing' &&
              s['sink'] == targetSink &&
              (s['timingUpdates'] as int? ?? 0) >= 1,
        );
        snapshots.add(Map<String, Object?>.from(afterRebindResume));

        // 4. Near-tail seek (< tlength) -> pause -> seek back & resume.
        final beforeTailEpoch = media.playback({'op': 'status'})['epoch'] as int;
        media.playback({'op': 'seek', 'sample': nearTailSeek});
        final afterTail = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > beforeTailEpoch &&
              (s['state'] == 'playing' || s['state'] == 'finished') &&
              (s['submittedAtUncorkFrames'] as int? ?? -1) >= 0,
        );
        snapshots.add(Map<String, Object?>.from(afterTail));

        media.playback({'op': 'pause'});
        await _waitForStatus(
          media,
          (s) => s['state'] == 'paused' || s['state'] == 'finished',
        );
        final beforeResetEpoch = media.playback({'op': 'status'})['epoch'] as int;
        media.playback({'op': 'seek', 'sample': 0});
        media.playback({'op': 'resume'});
        final afterResetResume = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > beforeResetEpoch &&
              s['state'] == 'playing' &&
              (s['timingUpdates'] as int? ?? 0) >= 1,
        );
        snapshots.add(Map<String, Object?>.from(afterResetResume));
      }

      media.playback({'op': 'stop'});

      final summary = I023PulseTelemetryAggregator.summarize(snapshots);
      print('I-023 Slice 3 Linux dual null-sink 15-cycle combined soak summary: ${jsonEncode(summary.toJson())}');

      expect(summary.sampleCount, 1 + 15 * 5);
      expect(summary.totalUnderruns, 0);
      expect(summary.faultCount, 0);
      expect(summary.allClockSourcesNonInterpolated, isTrue);
      expect(summary.anyPhysicalPresentationClaimed, isFalse);
      expect(summary.passed, isTrue);
      expect(summary.verifiedOnLinuxNullSinkOnly, isTrue);
      expect(summary.realHardwareAccepted, isFalse);
      expect(summary.i023Closed, isFalse);
    } finally {
      try {
        media.playback({'op': 'stop'});
      } catch (_) {
        // already stopped
      }
      media.close();
    }
  });
}
