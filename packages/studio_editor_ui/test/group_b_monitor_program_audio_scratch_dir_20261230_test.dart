import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

import 'support/fake_program_yuv420.dart';

const _sampleCount = 4800;

/// Mirrors the strict create-new PCM contract and leaves successful output.
final class _DiskEvaluator implements ProductShellProgramAudioEvaluator {
  final List<String> directories = [];
  final List<String> documents = [];
  final List<String> errors = [];
  final List<ProductShellProgramAudioEvaluation> played = [];

  int get prepareCalls => directories.length;

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    directories.add(directory);
    documents.add(jsonEncode(projectDocument));
    Directory(directory).createSync(recursive: true);
    final mix = File('$directory/mix.f32');
    if (mix.existsSync()) {
      errors.add('PCM_OUTPUT_MUST_BE_NEW at ${mix.path}');
      throw StudioException('PCM_OUTPUT_MUST_BE_NEW', mix.path);
    }
    final pcm = Float32List(_sampleCount * 2);
    for (var i = 0; i < pcm.length; i++) {
      pcm[i] = 0.001 * directories.length;
    }
    mix.writeAsBytesSync(pcm.buffer.asUint8List());
    return ProductShellProgramAudioEvaluation(
      path: mix.path,
      sampleCount: _sampleCount,
      appliedLimiter: limiterChoice.enabled,
      peak: 0.25,
    );
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {
    played.add(evaluation);
  }

  @override
  void seekProgramAudio({required int sample}) {}

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {}

  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

final class _EncodeExecutor implements exchange.RenderJobExecutor {
  @override
  String get capabilityNote => 'test executor';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<exchange.RenderExecutionResult> execute(
    exchange.RenderExecutionRequest request,
  ) async {
    throw StateError('product export must not call renderExecutor.execute');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

final class _Env {
  _Env(this.tmp, this.session, this.evaluator) {
    session.professional
      ..programAudioEvaluator = evaluator
      ..programAudioScratchDirectory = root
      ..renderOutputDirectory = '${tmp.path}/renders'
      ..renderExecutor = _EncodeExecutor();
  }

  final Directory tmp;
  final DesktopWorkbenchSession session;
  final _DiskEvaluator evaluator;
  String get root => '${tmp.path}/nested/program-audio';

  late final S1ProgramCompositor compositor = S1ProgramCompositor(
    canvasWidth: 64,
    canvasHeight: 36,
    nativeFrameSource: (input) => ProgramFramePixels(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId: 'scratch-${input.deliveryFrameIndex}',
      ),
      width: 64,
      height: 36,
      rgba: Uint8List(64 * 36 * 4),
    ),
    rgbaToYuv420: fakeProgramRgbaToYuv420,
    yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
  );
}

_Env _newEnv() {
  final tmp = Directory.systemTemp.createTempSync('monitor-mix-');
  addTearDown(() {
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });
  Directory('${tmp.path}/renders').createSync();
  final session = DesktopWorkbenchSession();
  addTearDown(session.dispose);
  session.insertClip(
    label: 'scratch-1',
    assetId: 'scratch-asset-1',
    trackId: 'A1',
    durationUs: 10 * 1000000,
  );
  session.insertClip(
    label: 'scratch-2',
    assetId: 'scratch-asset-2',
    trackId: 'A1',
    durationUs: 10 * 1000000,
  );
  return _Env(tmp, session, _DiskEvaluator());
}

ProgramCompositorMonitorState _state(WidgetTester tester) =>
    tester.state<ProgramCompositorMonitorState>(
      find.byType(ProgramCompositorMonitor),
    );

Future<ProgramCompositorMonitorState> _mount(
  WidgetTester tester,
  _Env env,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ProgramCompositorMonitor(
          session: env.session,
          compositor: env.compositor,
          includeEmbeddedAudioInProgramAudio: true,
        ),
      ),
    ),
  );
  await tester.pump();
  return _state(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Future<void> _play(WidgetTester tester, _Env env) async {
  env.session.isPlaying = true;
  env.session.notifyListeners();
  await _settle(tester);
}

Future<void> _pause(WidgetTester tester, _Env env) async {
  env.session.isPlaying = false;
  env.session.notifyListeners();
  await _settle(tester);
}

String _name(String path) {
  final parts = path.split(RegExp(r'[/\\]'));
  return parts.last;
}

int _sequence(String path) {
  final match = RegExp(r'^monitor-r(\d+)-p(\d+)$').firstMatch(_name(path));
  expect(match, isNotNull, reason: path);
  return int.parse(match!.group(2)!);
}

void _expectMonitorDirs(_Env env, List<String> dirs) {
  expect(dirs, isNotEmpty);
  for (var i = 0; i < dirs.length; i++) {
    final dir = dirs[i];
    expect(RegExp(r'monitor-r\d+-p\d+$').hasMatch(dir), isTrue, reason: dir);
    expect(dir, '${env.root}/${_name(dir)}');
    expect(File('$dir/mix.f32').existsSync(), isTrue, reason: dir);
    if (i > 0) {
      expect(_sequence(dir), greaterThan(_sequence(dirs[i - 1])));
    }
    for (var j = 0; j < i; j++) {
      expect(dir, isNot(dirs[j]));
    }
  }
}

void _expectPlaying(WidgetTester tester, _Env env) {
  final state = _state(tester);
  expect(env.evaluator.errors, isEmpty);
  expect(find.textContaining('PCM_OUTPUT_MUST_BE_NEW'), findsNothing);
  expect(state.debugPlayedProgramAudio, isTrue);
  expect(env.evaluator.played, isNotEmpty);
  final path = '${env.evaluator.directories.last}/mix.f32';
  expect(env.evaluator.played.last.path, path);
  expect(state.debugLastProgramAudioEvaluation?.path, path);
  expect(File(path).existsSync(), isTrue);
}

List<int> _bytes(String dir) => File('$dir/mix.f32').readAsBytesSync();

void main() {
  testWidgets('T1: pause and replay write distinct monitor directories', (
    tester,
  ) async {
    final env = _newEnv();
    // A leftover root mix from the previous implementation must not block.
    Directory(env.root).createSync(recursive: true);
    final legacy = File('${env.root}/mix.f32')..writeAsBytesSync([1, 2, 3, 4]);

    final state = await _mount(tester, env);
    await _play(tester, env);
    expect(env.evaluator.prepareCalls, 1);
    _expectPlaying(tester, env);
    final first = env.evaluator.directories.single;
    final firstBytes = _bytes(first);

    await _pause(tester, env);
    expect(state.debugPlayedProgramAudio, isFalse);

    await _play(tester, env);
    expect(env.evaluator.prepareCalls, 2);
    _expectPlaying(tester, env);
    expect(env.evaluator.played, hasLength(2));
    _expectMonitorDirs(env, env.evaluator.directories);
    final second = env.evaluator.directories.last;
    expect(_bytes(first), orderedEquals(firstBytes));
    expect(_bytes(second), isNot(orderedEquals(firstBytes)));
    expect(legacy.readAsBytesSync(), [1, 2, 3, 4]);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'T2: live gain, mute and track fader changes re-prepare cleanly',
    (tester) async {
      final env = _newEnv();
      expect(Directory(env.root).existsSync(), isFalse);
      final clipId = env.session.clips
          .firstWhere((c) => c.assetId == 'scratch-asset-1')
          .id;
      final state = await _mount(tester, env);
      await _play(tester, env);
      _expectPlaying(tester, env);

      final changes = <String, void Function()>{
        'clip gain': () => env.session.setClipGain(clipId, -6),
        'clip mute': () {
          env.session.selectClip(clipId);
          env.session.toggleMuteSelected();
        },
        'clip unmute': () {
          env.session.selectClip(clipId);
          env.session.toggleMuteSelected();
        },
        'track fader': () => env.session.setTrack('A1', gainDb: -3),
      };
      for (final change in changes.entries) {
        final beforePrepare = env.evaluator.prepareCalls;
        final beforePlay = env.evaluator.played.length;
        final previous = env.evaluator.directories.last;
        final previousBytes = _bytes(previous);
        final previousDocument = env.evaluator.documents.last;

        change.value();
        env.session.notifyListeners();
        await _settle(tester);

        expect(env.session.isPlaying, isTrue, reason: change.key);
        expect(
          env.evaluator.prepareCalls,
          beforePrepare + 1,
          reason: change.key,
        );
        expect(env.evaluator.played.length, beforePlay + 1, reason: change.key);
        expect(state.debugPlayedProgramAudio, isTrue, reason: change.key);
        _expectPlaying(tester, env);
        expect(
          env.evaluator.documents.last,
          isNot(previousDocument),
          reason: change.key,
        );
        final current = env.evaluator.directories.last;
        expect(current, isNot(previous), reason: change.key);
        expect(
          File('$current/mix.f32').existsSync(),
          isTrue,
          reason: change.key,
        );
        expect(
          _bytes(previous),
          orderedEquals(previousBytes),
          reason: change.key,
        );
        expect(
          _bytes(current),
          isNot(orderedEquals(previousBytes)),
          reason: change.key,
        );
        if (change.key == 'clip mute') {
          expect(
            env.session.clips.firstWhere((c) => c.id == clipId).muted,
            isTrue,
          );
        }
      }

      final count = env.evaluator.prepareCalls;
      expect(count, 1 + changes.length);
      _expectMonitorDirs(env, env.evaluator.directories);
      expect(File('${env.root}/mix.f32').existsSync(), isFalse);

      // An unchanged notification must neither allocate nor re-prepare.
      env.session.notifyListeners();
      await _settle(tester);
      expect(env.evaluator.prepareCalls, count);
      _expectPlaying(tester, env);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('T3: unmount and remount continue the process-wide sequence', (
    tester,
  ) async {
    final env = _newEnv();
    final firstState = await _mount(tester, env);
    await _play(tester, env);
    _expectPlaying(tester, env);
    final first = env.evaluator.directories.single;

    await _pause(tester, env);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(firstState.mounted, isFalse);

    final secondState = await _mount(tester, env);
    expect(identical(firstState, secondState), isFalse);
    expect(env.session.professional.programAudioScratchDirectory, env.root);
    await _play(tester, env);
    _expectPlaying(tester, env);

    // Also rebuild a new monitor directly while the session is playing.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProgramCompositorMonitor(
            key: const ValueKey('rebuilt-monitor'),
            session: env.session,
            compositor: env.compositor,
            includeEmbeddedAudioInProgramAudio: true,
          ),
        ),
      ),
    );
    await _settle(tester);
    expect(secondState.mounted, isFalse);
    _expectPlaying(tester, env);

    expect(env.evaluator.prepareCalls, 3);
    _expectMonitorDirs(env, env.evaluator.directories);
    final sequences = env.evaluator.directories.map(_sequence).toList();
    expect(sequences, [sequences[0], sequences[0] + 1, sequences[0] + 2]);
    final epochs = env.evaluator.directories
        .map((d) => _name(d).split('-p').first)
        .toSet();
    expect(epochs, hasLength(1));
    expect(File('$first/mix.f32').existsSync(), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('T4: formatMonitorProgramAudioScratchDirectory', () {
    const epoch = 1798620000000000;
    String format(String root, {int runEpochUs = epoch, int sequence = 3}) =>
        formatMonitorProgramAudioScratchDirectory(
          root,
          runEpochUs: runEpochUs,
          sequence: sequence,
        );
    const name = 'monitor-r$epoch-p3';

    test('POSIX paths', () {
      expect(format('/tmp/scratch'), '/tmp/scratch/$name');
      expect(format('/tmp/scratch/'), '/tmp/scratch/$name');
      expect(format('/tmp/scratch///'), '/tmp/scratch/$name');
      expect(format('/'), '/$name');
      expect(format('///'), '/$name');
      expect(format('relative/scratch/'), 'relative/scratch/$name');
      expect(format(r'/tmp/scratch/\/'), '/tmp/scratch/$name');
    });

    test('Windows paths preserve drive roots', () {
      const backslash = r'\';
      expect(format(r'C:\tmp\scratch'), r'C:\tmp\scratch/' + name);
      expect(format(r'C:\tmp\scratch\'), r'C:\tmp\scratch/' + name);
      expect(format(r'C:\tmp\scratch\\'), r'C:\tmp\scratch/' + name);
      expect(format(r'C:\'), 'C:/$name');
      expect(format('C:/'), 'C:/$name');
      expect(format(r'd:\\'), 'd:/$name');
      for (final root in [r'C:\', 'C:/', r'C:\\/', 'Z:/']) {
        final result = format(root);
        expect(result, isNot('${root.substring(0, 2)}$name'));
        expect(
          result.startsWith('${root.substring(0, 2)}/') ||
              result.startsWith('${root.substring(0, 2)}$backslash'),
          isTrue,
          reason: '$root -> $result',
        );
      }
    });

    test('different process epochs and sequences never collide', () {
      final tmp = Directory.systemTemp.createTempSync('monitor-mix-epoch-');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final before = format(tmp.path, runEpochUs: epoch, sequence: 1);
      final after = format(tmp.path, runEpochUs: epoch + 1, sequence: 1);
      final next = format(tmp.path, runEpochUs: epoch, sequence: 2);
      expect({before, after, next}, hasLength(3));

      // Simulate a previous process leaving its first preparation on disk.
      Directory(before).createSync(recursive: true);
      File('$before/mix.f32').writeAsBytesSync([0, 0, 0, 0]);
      expect(File('$after/mix.f32').existsSync(), isFalse);
    });

    test('monitor prefix is disjoint from export directories', () {
      for (final sequence in [1, 2, 1000]) {
        final result = format('/scratch', sequence: sequence);
        final child = result.substring('/scratch/'.length);
        expect(child, startsWith('monitor-'));
        expect(child, matches(RegExp(r'^monitor-r\d+-p\d+$')));
        expect(RegExp(r'^g\d+').hasMatch(child), isFalse);
        for (final gen in [0, 1, 2]) {
          final exports = {'g$gen', 'g$gen-p$sequence', 'g$gen-s2-p$sequence'};
          expect(exports, isNot(contains(child)));
        }
      }
    });
  });

  testWidgets(
    'T5: monitor playback coexists with audio-only controller export',
    (tester) async {
      final env = _newEnv();
      final ctrl = env.session.professional;
      await _mount(tester, env);

      Future<String> exportAudio() async {
        final before = env.evaluator.prepareCalls;
        final id = ctrl.enqueue(exchange.ExportPreset.audioOnly);
        var done = false;
        Object? failure;
        ctrl
            .runQueuedJob(id)
            .then(
              (_) => done = true,
              onError: (Object e) {
                failure = e;
                done = true;
              },
            );
        for (var i = 0; i < 100 && !done; i++) {
          await tester.pump(const Duration(milliseconds: 20));
          if (!done) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 5)),
            );
          }
        }
        expect(done, isTrue);
        expect(failure, isNull);
        await tester.pump();
        expect(
          ctrl.queue.job(id)?.status,
          exchange.RenderJobStatus.completed,
          reason: 'export errors: ${env.evaluator.errors}',
        );
        expect(ctrl.jobResults.containsKey(id), isTrue);
        expect(env.evaluator.prepareCalls, before + 1);
        final dir = env.evaluator.directories.last;
        expect(File('$dir/mix.f32').existsSync(), isTrue);
        final output = ctrl.jobResults[id]!.outputPath;
        expect(File(output).existsSync(), isTrue);
        expect(File(output).lengthSync(), greaterThan(0));
        return dir;
      }

      final exportBefore = await exportAudio();
      expect(exportBefore, '${env.root}/g0');

      await _play(tester, env);
      _expectPlaying(tester, env);
      final monitorFirst = env.evaluator.directories.last;

      final exportDuring = await exportAudio();
      expect(env.evaluator.errors, isEmpty);
      expect(_state(tester).debugPlayedProgramAudio, isTrue);
      expect(env.evaluator.played.last.path, '$monitorFirst/mix.f32');
      expect(
        _state(tester).debugLastProgramAudioEvaluation?.path,
        '$monitorFirst/mix.f32',
      );

      await _pause(tester, env);
      await _play(tester, env);
      _expectPlaying(tester, env);
      final monitorSecond = env.evaluator.directories.last;

      final monitorDirs = [monitorFirst, monitorSecond];
      final exportDirs = [exportBefore, exportDuring];
      _expectMonitorDirs(env, monitorDirs);
      for (final dir in exportDirs) {
        expect(dir.substring(0, dir.lastIndexOf('/')), env.root);
        expect(_name(dir), startsWith('g0'));
      }
      expect(env.evaluator.directories, hasLength(4));
      expect(env.evaluator.directories.toSet(), hasLength(4));
      expect(monitorDirs.toSet().intersection(exportDirs.toSet()), isEmpty);
      expect(env.evaluator.errors, isEmpty);
      expect(File('${env.root}/mix.f32').existsSync(), isFalse);
      final children = Directory(env.root)
          .listSync()
          .map((e) => e.path)
          .toSet();
      expect(children, env.evaluator.directories.toSet());

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
