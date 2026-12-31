import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/linux_ai_action_runner.dart';
import 'package:studio_demo/linux_local_ai_background_executor.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/local_ai_background_tasks.dart';
import 'package:studio_model_install/studio_model_install.dart';

late Directory _tmp;

File _write(String name, List<int> bytes) {
  final file = File('${_tmp.path}/$name');
  file.writeAsBytesSync(bytes);
  return file;
}

final class _Recorder {
  final List<EditorAiActionRequest> requests = [];
  String? artifactPath;
  EditorAiActionStatus status = EditorAiActionStatus.succeeded;
  String? refusalCode;
  Completer<void>? hold;

  LinuxAiCapabilityBinding binding() {
    return (request, {required cancelled}) async {
      requests.add(request);
      final gate = hold;
      if (gate != null) {
        await Future.any([gate.future, cancelled]);
      }
      return EditorAiActionOutcome(
        capabilityId: request.capabilityId,
        status: status,
        refusalCode: refusalCode,
        summary: 'fake',
        artifactPath: artifactPath,
        networkRequestCount: 0,
        licenseStatus: 'unknown',
        licenseDisposition: 'allow_with_warning',
        runnerInvoked: true,
      );
    };
  }
}

LinuxEditorAiActionRunner _runner(_Recorder recorder) {
  final binding = recorder.binding();
  return LinuxEditorAiActionRunner(
    bindings: {
      'imageInpaint': binding,
      'superResolution': binding,
      'tts': binding,
      'localMusicGeneration': binding,
      'audioStemSplit': binding,
    },
  );
}

void main() {
  setUp(() {
    _tmp = Directory.systemTemp.createTempSync('a4-local-ai-exec-');
  });
  tearDown(() {
    if (_tmp.existsSync()) _tmp.deleteSync(recursive: true);
  });

  test('D1 forwards mask, text and music params into EditorAiActionRequest', () async {
    final out = _write('out.bin', [1, 2, 3, 4]);
    final recorder = _Recorder()..artifactPath = out.path;
    final executor = LinuxLocalAiBackgroundExecutor(
      runner: _runner(recorder),
      probeDurationUs: (path, mediaType) async => 1500000,
    );
    final never = Completer<void>().future;

    final inpaint = await executor.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.inpaint,
        inputPath: '/media/p.png',
        params: const {'maskPath': '/masks/m.png'},
        cancelled: never,
      ),
    );
    final tts = await executor.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': '朗读这段话'},
        cancelled: never,
      ),
    );
    final music = await executor.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.musicGeneration,
        params: const {'engine': 'yue2', 'style': 'lofi', 'lyrics': '自定义歌词'},
        cancelled: never,
      ),
    );

    expect(inpaint.isOk, isTrue, reason: inpaint.errorCode);
    expect(tts.isOk, isTrue, reason: tts.errorCode);
    expect(music.isOk, isTrue, reason: music.errorCode);
    expect(recorder.requests.map((r) => r.capabilityId).toList(), [
      'imageInpaint',
      'tts',
      'localMusicGeneration',
    ]);
    expect(recorder.requests[0].params['maskPath'], '/masks/m.png');
    expect(recorder.requests[0].inputPath, '/media/p.png');
    expect(recorder.requests[1].params['text'], '朗读这段话');
    expect(recorder.requests[2].params['engine'], 'yue2');
    expect(recorder.requests[2].params['style'], 'lofi');
    expect(recorder.requests[2].params['lyrics'], '自定义歌词');
    expect(inpaint.artifacts.single.sha256Hex, sha256Hex([1, 2, 3, 4]));
    expect(inpaint.artifacts.single.durationUs, 1500000);
    expect(inpaint.artifacts.single.mediaType, 'image');
    expect(tts.artifacts.single.mediaType, 'audio');
  });

  test('D2 stem split keeps every HTDemucs stem', () async {
    final vocals = _write('vocals.wav', [10, 1]);
    final drums = _write('drums.wav', [10, 2]);
    final bass = _write('bass.wav', [10, 3]);
    final other = _write('other.wav', [10, 4]);
    final recorder = _Recorder();
    var separatedPath = '';
    final executor = LinuxLocalAiBackgroundExecutor(
      runner: _runner(recorder),
      separateStems: (String wavPath) async {
        separatedPath = wavPath;
        return {
          'vocals': vocals.path,
          'drums': drums.path,
          'bass': bass.path,
          'other': other.path,
        };
      },
      probeDurationUs: (path, mediaType) async => 2000000,
    );
    final result = await executor.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.stemSplit,
        inputPath: '/media/song.wav',
        cancelled: Completer<void>().future,
      ),
    );
    expect(result.isOk, isTrue, reason: result.errorCode);
    expect(separatedPath, '/media/song.wav');
    expect(recorder.requests, isEmpty, reason: 'stems must not go through single artifactPath');
    expect(result.artifacts.map((a) => a.role).toList(), ['vocals', 'drums', 'bass', 'other']);
    expect(result.artifacts.map((a) => a.path).toSet(), {
      vocals.path,
      drums.path,
      bass.path,
      other.path,
    });
    expect(result.artifacts.every((a) => a.mediaType == 'audio'), isTrue);
    expect(result.artifacts.map((a) => a.sha256Hex).toSet().length, 4);
  });

  test('D3 empty stems and probe failure are reported without invented output', () async {
    final empty = LinuxLocalAiBackgroundExecutor(
      runner: _runner(_Recorder()),
      separateStems: (String wavPath) async => <String, String>{},
      probeDurationUs: (path, mediaType) async => 2000000,
    );
    final emptyResult = await empty.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.stemSplit,
        inputPath: '/media/song.wav',
        cancelled: Completer<void>().future,
      ),
    );
    expect(emptyResult.isOk, isFalse);
    expect(emptyResult.errorCode, 'STEM_OUTPUT_EMPTY');
    expect(emptyResult.artifacts, isEmpty);

    final out = _write('speech.wav', [7, 7, 7]);
    final recorder = _Recorder()..artifactPath = out.path;
    final probeFail = LinuxLocalAiBackgroundExecutor(
      runner: _runner(recorder),
      probeDurationUs: (path, mediaType) async => null,
    );
    final probeResult = await probeFail.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'hi'},
        cancelled: Completer<void>().future,
      ),
    );
    expect(probeResult.isOk, isFalse);
    expect(probeResult.errorCode, 'ARTIFACT_PROBE_FAILED');

    final missing = LinuxLocalAiBackgroundExecutor(
      runner: _runner(_Recorder()..artifactPath = '${_tmp.path}/missing.wav'),
      probeDurationUs: (path, mediaType) async => 1000,
    );
    final missingResult = await missing.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'hi'},
        cancelled: Completer<void>().future,
      ),
    );
    expect(missingResult.isOk, isFalse);
    expect(missingResult.errorCode, 'ARTIFACT_PROBE_FAILED');
  });

  test('D4 runner failures propagate and cancellation discards output', () async {
    final out = _write('failed.wav', [5]);
    final recorder = _Recorder()
      ..artifactPath = out.path
      ..status = EditorAiActionStatus.failed
      ..refusalCode = 'MODEL_PACK_MISSING';
    final executor = LinuxLocalAiBackgroundExecutor(
      runner: _runner(recorder),
      probeDurationUs: (path, mediaType) async => 1000,
    );
    final failed = await executor.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.tts,
        params: const {'text': 'hi'},
        cancelled: Completer<void>().future,
      ),
    );
    expect(failed.isOk, isFalse);
    expect(failed.errorCode, 'MODEL_PACK_MISSING');
    expect(failed.artifacts, isEmpty);

    final held = _Recorder()
      ..artifactPath = out.path
      ..hold = Completer<void>();
    final cancelExec = LinuxLocalAiBackgroundExecutor(
      runner: _runner(held),
      probeDurationUs: (path, mediaType) async => 1000,
    );
    final cancel = Completer<void>();
    final pending = cancelExec.run(
      LocalAiBackgroundRequest(
        kind: LocalAiBackgroundKind.musicGeneration,
        params: const {'engine': 'acestep'},
        cancelled: cancel.future,
      ),
    );
    cancel.complete();
    held.hold!.complete();
    final canceled = await pending;
    expect(canceled.isOk, isFalse);
    expect(canceled.errorCode, 'LOCAL_AI_CANCELED');
    expect(canceled.artifacts, isEmpty);
  });

  test('D5 desktop executor source stays local and does not download weights', () {
    final source = File('lib/linux_local_ai_background_executor.dart').readAsStringSync();
    expect(source.contains('http://'), isFalse);
    expect(source.contains('https://'), isFalse);
    expect(source.contains('allowRedownload: true'), isFalse);
    expect(LinuxLocalAiBackgroundExecutor().isAvailable, isTrue);
  });
}
