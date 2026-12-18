import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

/// I-023 Slice 2: Linux local dual `module-null-sink` `rebind -> resume`
/// and 30x rapid `seek` storm stress test + `uncorkPrefillElapsedUsec`
/// read-only diagnostic verification.
///
/// Scope & honesty note:
/// - Verifies Linux local virtual `module-null-sink` behavior only.
/// - Does NOT claim I-023 is permanently fixed on real audio hardware or
///   verified across all 6 target platforms (remainingAcceptance stays open).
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
  if (!Platform.isLinux) {
    test('Linux-only PulseAudio Slice 2 test skipped on non-Linux', () {
      print('SKIP: non-Linux host');
    });
    return;
  }

  final lib = _resolveMediaLibrary();
  const sinkA = 'studio_i023_null_a';
  const sinkB = 'studio_i023_null_b';

  Process? pulseProc;
  Directory? tempRoot;

  setUpAll(() async {
    if (lib == null) {
      fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
    }
    tempRoot = Directory.systemTemp.createTempSync('studio_i023_slice2_');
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

  test('dual null-sink 10x rebind -> resume honors prefill gate and diagnostics',
      () async {
    final pcmFile = File('${tempRoot!.path}/rebind_48k.f32');
    const sampleCount = 48000 * 6; // 6s @ 48kHz stereo f32le
    _writeStereoSineF32(pcmFile, sampleCount);

    final media = NativeMedia.open(lib!, Namespace('studio', 'local', 'i023-slice2'));
    var totalUnderruns = 0;
    var maxLoopGapUsec = 0;
    var maxPrefillElapsedUsec = 0;
    var totalWriteCallbacks = 0;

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
      expect(initial['sink'], sinkA);
      expect(initial['clockSource'], 'pulse-service-noninterpolated');
      expect(initial['physicalPresentationVerified'], isFalse);
      expect(initial['uncorkPrefillElapsedUsec'], isA<int>());
      expect(initial['uncorkPrefillElapsedUsec'] as int, greaterThanOrEqualTo(0));

      for (var round = 0; round < 10; round++) {
        final targetSink = round.isEven ? sinkB : sinkA;
        final beforeRebind = media.playback({'op': 'status'});
        final beforeEpoch = beforeRebind['epoch'] as int;

        media.playback({'op': 'rebind', 'sink': targetSink});

        final rebound = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > beforeEpoch &&
              s['state'] == 'paused' &&
              s['sink'] == targetSink,
        );
        expect(rebound['submittedAtUncorkFrames'], -1,
            reason: 'round $round rebind must remain corked until resume');
        expect(rebound['uncorkPrefillElapsedUsec'], -1,
            reason: 'round $round rebind must not report uncork elapsed while paused');
        expect(rebound['physicalPresentationVerified'], isFalse);

        media.playback({'op': 'resume'});
        final playing = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > beforeEpoch &&
              s['state'] == 'playing' &&
              (s['timingUpdates'] as int? ?? 0) >= 1,
        );
        expect(playing['sink'], targetSink);
        expect(playing['clockSource'], 'pulse-service-noninterpolated');
        expect(playing['pumpPolicy'], 'pulse-event-poll-max2000us');
        expect(playing['physicalPresentationVerified'], isFalse);

        final target = playing['uncorkPrebufferTargetFrames'] as int;
        final atUncork = playing['submittedAtUncorkFrames'] as int;
        final elapsed = playing['uncorkPrefillElapsedUsec'] as int;
        final callbacks = playing['writeCallbacksDispatched'] as int;
        final underruns = playing['underruns'] as int;
        final gap = playing['maxWorkerLoopGapUsec'] as int;

        expect(target, greaterThan(0));
        expect(atUncork, greaterThanOrEqualTo(target));
        expect(elapsed, greaterThanOrEqualTo(0));
        expect(callbacks, greaterThan(0));

        totalUnderruns += underruns;
        totalWriteCallbacks += callbacks;
        if (gap > maxLoopGapUsec) maxLoopGapUsec = gap;
        if (elapsed > maxPrefillElapsedUsec) maxPrefillElapsedUsec = elapsed;
      }

      media.playback({'op': 'stop'});
      print(
        'I-023 Slice 2 Linux dual-sink 10x rebind->resume summary: '
        'totalUnderruns=$totalUnderruns '
        'maxWorkerLoopGapUsec=$maxLoopGapUsec '
        'maxUncorkPrefillElapsedUsec=$maxPrefillElapsedUsec '
        'totalWriteCallbacks=$totalWriteCallbacks',
      );
      expect(totalUnderruns, 0);
    } finally {
      try {
        media.playback({'op': 'stop'});
      } catch (_) {
        // already stopped
      }
      media.close();
    }
  });

  test('30x rapid seek storm (including near-tail < tlength) never deadlocks',
      () async {
    final pcmFile = File('${tempRoot!.path}/seek_storm_48k.f32');
    const sampleCount = 48000 * 4; // 4s @ 48kHz stereo f32le
    _writeStereoSineF32(pcmFile, sampleCount);

    final media = NativeMedia.open(lib!, Namespace('studio', 'local', 'i023-slice2'));
    var totalUnderruns = 0;
    var maxLoopGapUsec = 0;
    var maxPrefillElapsedUsec = 0;
    var minNearTailTarget = 1 << 30;

    try {
      media.playback({
        'op': 'open',
        'path': pcmFile.path,
        'sampleCount': sampleCount,
        'startSample': 0,
        'paused': false,
        'sink': sinkA,
      });

      await _waitForStatus(
        media,
        (s) => s['state'] == 'playing' && (s['timingUpdates'] as int? ?? 0) >= 1,
      );

      final targets = <int>[
        for (var i = 0; i < 30; i++)
          if (i % 6 == 5)
            sampleCount - 512 // near-tail remainder < tlength (2048 frames)
          else
            (i * 5717) % (sampleCount - 4096),
      ];

      for (var i = 0; i < targets.length; i++) {
        final seekSample = targets[i];
        final prev = media.playback({'op': 'status'});
        final prevEpoch = prev['epoch'] as int;

        media.playback({'op': 'seek', 'sample': seekSample});

        final st = await _waitForStatus(
          media,
          (s) =>
              (s['epoch'] as int? ?? 0) > prevEpoch &&
              (s['state'] == 'playing' || s['state'] == 'finished') &&
              (s['submittedAtUncorkFrames'] as int? ?? -1) >= 0,
        );

        final target = st['uncorkPrebufferTargetFrames'] as int;
        final atUncork = st['submittedAtUncorkFrames'] as int;
        final elapsed = st['uncorkPrefillElapsedUsec'] as int;
        final underruns = st['underruns'] as int;
        final gap = st['maxWorkerLoopGapUsec'] as int;

        expect(st['baseSample'], seekSample);
        expect(target, greaterThan(0));
        expect(atUncork, greaterThanOrEqualTo(target));
        expect(elapsed, greaterThanOrEqualTo(0));
        expect(st['clockSource'], 'pulse-service-noninterpolated');
        expect(st['physicalPresentationVerified'], isFalse);

        if (seekSample == sampleCount - 512 && target < minNearTailTarget) {
          minNearTailTarget = target;
        }
        totalUnderruns += underruns;
        if (gap > maxLoopGapUsec) maxLoopGapUsec = gap;
        if (elapsed > maxPrefillElapsedUsec) maxPrefillElapsedUsec = elapsed;
      }

      media.playback({'op': 'stop'});
      print(
        'I-023 Slice 2 Linux 30x rapid seek storm summary: '
        'totalUnderruns=$totalUnderruns '
        'maxWorkerLoopGapUsec=$maxLoopGapUsec '
        'maxUncorkPrefillElapsedUsec=$maxPrefillElapsedUsec '
        'minNearTailTarget=$minNearTailTarget',
      );
      expect(minNearTailTarget, lessThanOrEqualTo(512));
      expect(totalUnderruns, 0);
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
