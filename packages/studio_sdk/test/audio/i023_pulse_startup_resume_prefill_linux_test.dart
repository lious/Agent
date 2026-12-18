import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_media/studio_media.dart';
import 'package:test/test.dart';

/// I-023 PulseAudio startup/resume prefill gate + write-callback pump +
/// read-only diagnostics verification on Linux local `module-null-sink`.
///
/// Scope & honesty note:
/// - Verifies Linux local null-sink behavior only.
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
    test('Linux-only PulseAudio test skipped on non-Linux', () {
      print('SKIP: non-Linux host');
    });
    return;
  }

  final lib = _resolveMediaLibrary();
  const sinkName = 'studio_i023_null';

  Process? pulseProc;
  Directory? tempRoot;
  var pulseReady = false;

  setUpAll(() async {
    if (lib == null) {
      fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
    }
    final which = Process.runSync('which', ['pulseaudio']);
    if (which.exitCode != 0) {
      print('SKIP: pulseaudio binary not installed');
      return;
    }

    tempRoot = Directory.systemTemp.createTempSync('studio-i023-pa-');
    final runDir = Directory('${tempRoot!.path}/run')..createSync();
    final homeDir = Directory('${tempRoot!.path}/home')..createSync();
    final sockPath = '${tempRoot!.path}/pulse.sock';

    pulseProc = await Process.start(
      'pulseaudio',
      [
        '--daemonize=no',
        '--exit-idle-time=-1',
        '--disallow-exit',
        '--no-cpu-limit',
        '--use-pid-file=no',
        '--load=module-native-protocol-unix auth-anonymous=1 socket=$sockPath',
        '--load=module-null-sink sink_name=$sinkName',
        '-n',
      ],
      environment: {
        ...Platform.environment,
        'DBUS_SESSION_BUS_ADDRESS': '',
        'XDG_RUNTIME_DIR': runDir.path,
        'HOME': homeDir.path,
      },
    );

    final deadline = DateTime.now().add(const Duration(seconds: 3));
    while (DateTime.now().isBefore(deadline)) {
      if (FileSystemEntity.typeSync(sockPath) !=
          FileSystemEntityType.notFound) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    final check = Process.runSync(
      'pactl',
      ['list', 'short', 'sinks'],
      environment: {
        ...Platform.environment,
        'PULSE_SERVER': 'unix:$sockPath',
      },
    );
    if (check.exitCode == 0 && check.stdout.toString().contains(sinkName)) {
      _setProcessEnv('PULSE_SERVER', 'unix:$sockPath');
      pulseReady = true;
    } else {
      print(
        'SKIP: isolated PulseAudio null-sink failed to initialize: '
        '${check.stderr}',
      );
    }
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
    try {
      tempRoot?.deleteSync(recursive: true);
    } catch (_) {}
  });

  test(
    '20x open->play->pause->resume->seek->stop prefill gate & write callback diagnostics (Linux null-sink)',
    () async {
      if (!pulseReady) return;
      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 'i023-prefill-stress'),
      );
      addTearDown(media.close);
      expect(media.capabilities['pulseServicePlaybackV1'], isTrue);

      const sampleCount = 96000; // 2.0s @ 48kHz stereo f32
      final pcm = File('${tempRoot!.path}/tone_2s.f32');
      _writeStereoSineF32(pcm, sampleCount);

      var totalUnderruns = 0;
      var maxWorkerGapUsec = 0;
      var totalWriteCallbacks = 0;
      var minSubmittedAtUncork = 1 << 30;
      var minUncorkTarget = 1 << 30;

      void recordDiagnostics(Map<String, dynamic> st) {
        expect(st['pumpPolicy'], equals('pulse-event-poll-max2000us'));
        expect(st['clockSource'], equals('pulse-service-noninterpolated'));
        expect(st['physicalPresentationVerified'], isFalse);

        final target = st['uncorkPrebufferTargetFrames'] as int;
        final submittedAtUncork = st['submittedAtUncorkFrames'] as int;
        final writeCbs = st['writeCallbacksDispatched'] as int;
        final underruns = st['underruns'] as int;
        final gapUsec = st['maxWorkerLoopGapUsec'] as int;

        expect(target, greaterThan(0));
        expect(
          submittedAtUncork,
          greaterThanOrEqualTo(target),
          reason:
              'Stream must not uncork before prefill target: status=$st',
        );
        expect(writeCbs, greaterThan(0));

        totalUnderruns += underruns;
        totalWriteCallbacks += writeCbs;
        if (gapUsec > maxWorkerGapUsec) maxWorkerGapUsec = gapUsec;
        if (submittedAtUncork < minSubmittedAtUncork) {
          minSubmittedAtUncork = submittedAtUncork;
        }
        if (target < minUncorkTarget) minUncorkTarget = target;
      }

      for (var cycle = 0; cycle < 20; cycle++) {
        media.playback({
          'op': 'open',
          'path': pcm.absolute.path,
          'sampleCount': sampleCount,
          'startSample': 0,
          'paused': false,
          'sink': sinkName,
        });
        final playing = await _waitForStatus(
          media,
          (s) => s['state'] == 'playing' && s['clockValid'] == true,
        );
        recordDiagnostics(playing);

        await Future<void>.delayed(const Duration(milliseconds: 50));

        media.playback({'op': 'pause'});
        await _waitForStatus(
          media,
          (s) => s['state'] == 'paused' && s['clockValid'] == true,
        );

        media.playback({'op': 'resume'});
        final resumed = await _waitForStatus(
          media,
          (s) => s['state'] == 'playing' && s['clockValid'] == true,
        );
        recordDiagnostics(resumed);

        media.playback({'op': 'seek', 'sample': 24000});
        final sought = await _waitForStatus(
          media,
          (s) => s['state'] == 'playing' && s['clockValid'] == true,
        );
        recordDiagnostics(sought);

        final stopped = media.playback({'op': 'stop'});
        expect(stopped['state'], equals('stopped'));
      }

      print(
        'I023_LINUX_NULL_SINK_20X_SUMMARY: '
        'cycles=20 totalUnderruns=$totalUnderruns '
        'maxWorkerLoopGapUsec=$maxWorkerGapUsec '
        'minUncorkTarget=$minUncorkTarget '
        'minSubmittedAtUncork=$minSubmittedAtUncork '
        'totalWriteCallbacks=$totalWriteCallbacks '
        '(Linux null-sink only; I-023 stays open)',
      );
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );

  test(
    'Short audio (< tlength) clamps uncork target to total-base and never deadlocks',
    () async {
      if (!pulseReady) return;
      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 'i023-prefill-short'),
      );
      addTearDown(media.close);

      const shortFrames = 512; // ~10.7ms @ 48kHz, strictly < tlength
      final pcm = File('${tempRoot!.path}/short_512.f32');
      _writeStereoSineF32(pcm, shortFrames);

      media.playback({
        'op': 'open',
        'path': pcm.absolute.path,
        'sampleCount': shortFrames,
        'startSample': 0,
        'paused': false,
        'sink': sinkName,
      });

      final active = await _waitForStatus(
        media,
        (s) => s['state'] == 'playing' || s['state'] == 'finished',
      );
      expect(active['pumpPolicy'], equals('pulse-event-poll-max2000us'));
      expect(active['clockSource'], equals('pulse-service-noninterpolated'));
      expect(active['physicalPresentationVerified'], isFalse);
      expect(active['uncorkPrebufferTargetFrames'], equals(shortFrames));
      expect(active['submittedAtUncorkFrames'], equals(shortFrames));

      media.playback({'op': 'stop'});
    },
  );

  test(
    'Paused open remains corked with submittedAtUncorkFrames == -1',
    () async {
      if (!pulseReady) return;
      final media = NativeMedia.open(
        lib!,
        Namespace('studio', 'local', 'i023-prefill-paused'),
      );
      addTearDown(media.close);

      const sampleCount = 48000;
      final pcm = File('${tempRoot!.path}/paused_1s.f32');
      _writeStereoSineF32(pcm, sampleCount);

      media.playback({
        'op': 'open',
        'path': pcm.absolute.path,
        'sampleCount': sampleCount,
        'startSample': 0,
        'paused': true,
        'sink': sinkName,
      });

      final paused = await _waitForStatus(
        media,
        (s) => s['state'] == 'paused' && (s['uncorkPrebufferTargetFrames'] as int) > 0,
      );
      expect(paused['submittedAtUncorkFrames'], equals(-1));
      expect(paused['pumpPolicy'], equals('pulse-event-poll-max2000us'));
      expect(paused['physicalPresentationVerified'], isFalse);

      media.playback({'op': 'stop'});
    },
  );
}
