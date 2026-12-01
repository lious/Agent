import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/linux_ai_action_runner.dart';
import 'package:studio_demo/linux_gated_download_bridge.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_model_install/studio_model_install.dart';

const _token = 'hf_UNIT_TEST_SECRET_TOKEN_DO_NOT_LEAK_4d74';

const _wired = <String>[
  'asrSubtitles',
  'audioStemSplit',
  'imageSmartMask',
  'imageCutout',
  'imageInpaint',
  'superResolution',
  'videoMaskTracking',
  'tts',
  'voiceClone',
  'localAgent',
  'localMusicGeneration',
  'offlineMultimodalIngest',
];

LinuxAiCapabilityBinding _ok(String summary, {String? artifact}) {
  return (request, {required cancelled}) async {
    return EditorAiActionOutcome(
      capabilityId: request.capabilityId,
      status: EditorAiActionStatus.succeeded,
      summary: summary,
      artifactPath: artifact ?? '/tmp/${request.capabilityId}.out',
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );
  };
}

Future<EditorAiActionOutcome> _run(
  LinuxEditorAiActionRunner runner,
  String capabilityId, {
  String? inputPath,
  Map<String, String> params = const {},
}) {
  return runner.run(
    EditorAiActionRequest(
      capabilityId: capabilityId,
      inputPath: inputPath,
      params: params,
    ),
    cancelled: Completer<void>().future,
  );
}

void main() {
  test('scripted bindings cover all twelve official packs plus V-025 ingest', () async {
    final runner = LinuxEditorAiActionRunner.scripted({
      for (final id in _wired) id: _ok('scripted $id'),
    });
    expect(runner.boundCapabilityIds, containsAll([..._wired, 'localSfxGated']));
    for (final id in _wired) {
      final outcome = await _run(runner, id, inputPath: '/tmp/fixture');
      expect(outcome.status, EditorAiActionStatus.succeeded, reason: id);
      expect(outcome.networkRequestCount, 0, reason: id);
      expect(outcome.licenseStatus, 'unknown', reason: id);
      expect(outcome.licenseDisposition, 'allow_with_warning', reason: id);
      expect(outcome.manualEditingAvailable, isTrue, reason: id);
      expect(outcome.runnerInvoked, isTrue, reason: id);
      expect(outcome.summary, 'scripted $id');
    }
  });

  test('YuE2 music engine is a distinct wired route', () async {
    var yue2 = 0;
    var ace = 0;
    final runner = LinuxEditorAiActionRunner.scripted({
      'localMusicGeneration': (request, {required cancelled}) async {
        if (request.params['engine'] == 'yue2') {
          yue2++;
          return _ok('yue2')(request, cancelled: cancelled);
        }
        ace++;
        return _ok('acestep')(request, cancelled: cancelled);
      },
    });
    final aceOut = await _run(runner, 'localMusicGeneration');
    final yueOut = await _run(
      runner,
      'localMusicGeneration',
      params: const {'engine': 'yue2'},
    );
    expect(aceOut.summary, 'acestep');
    expect(yueOut.summary, 'yue2');
    expect(ace, 1);
    expect(yue2, 1);
  });

  test('V-017 stays gated with GATED_TOKEN_REQUIRED and no invented pin', () async {
    final runner = LinuxEditorAiActionRunner.scripted(const {});
    final outcome = await _run(runner, 'localSfxGated');
    expect(outcome.status, EditorAiActionStatus.failed);
    expect(outcome.refusalCode, gatedTokenRequired);
    expect(outcome.networkRequestCount, 0);
    expect(officialV017StableAudioOpenSmallRepo.pinnedDigestsReady, isFalse);
    expect(outcome.summary, contains('pinnedDigestsReady=false'));
    expect(outcome.manualEditingAvailable, isTrue);
  });

  test('official runner refuses missing inputs without starting inference', () async {
    final runner = LinuxEditorAiActionRunner();
    addTearDown(() {});
    final asr = await _run(runner, 'asrSubtitles');
    expect(asr.refusalCode, aiActionInputRequired);
    expect(asr.networkRequestCount, 0);
    final mask = await _run(runner, 'imageSmartMask');
    expect(mask.refusalCode, aiActionInputRequired);
    final tts = await _run(runner, 'tts');
    expect(tts.refusalCode, aiActionInputRequired);
    final clone = await _run(runner, 'voiceClone');
    expect(clone.refusalCode, aiActionInputRequired);
    final agent = await _run(runner, 'localAgent');
    expect(agent.refusalCode, aiActionInputRequired);
    final gated = await _run(runner, 'localSfxGated');
    expect(gated.refusalCode, gatedTokenRequired);
    expect(officialV017StableAudioOpenSmallRepo.pinnedDigestsReady, isFalse);
  });

  test('official V-025 ingest indexes a local fixture with zero paid spend', () async {
    final tmp = Directory.systemTemp.createTempSync('studio-v025-');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final source = File('${tmp.path}/notes.txt')
      ..writeAsStringSync('OFFLINE INGEST FIXTURE TOKEN');
    final runner = LinuxEditorAiActionRunner();
    final outcome = await _run(
      runner,
      'offlineMultimodalIngest',
      inputPath: source.path,
      params: const {'sourceId': 'fixture-source'},
    );
    expect(outcome.status, EditorAiActionStatus.succeeded);
    expect(outcome.networkRequestCount, 0);
    expect(outcome.summary, contains('paidParseCount=0'));
    expect(outcome.summary, contains('vlVisualInferenceClaimed=false'));
    expect(outcome.licenseDisposition, 'allow_with_warning');
    expect(outcome.artifactPath, source.path);
  });

  test('cancellation completes a held binding as canceled', () async {
    final hold = Completer<void>();
    final runner = LinuxEditorAiActionRunner.scripted({
      'asrSubtitles': (request, {required cancelled}) async {
        await cancelled;
        return EditorAiActionOutcome(
          capabilityId: request.capabilityId,
          status: EditorAiActionStatus.canceled,
          summary: 'held cancel',
          runnerInvoked: true,
        );
      },
    });
    final cancel = Completer<void>();
    final future = runner.run(
      const EditorAiActionRequest(capabilityId: 'asrSubtitles', inputPath: '/tmp/a.wav'),
      cancelled: cancel.future,
    );
    cancel.complete();
    final outcome = await future;
    expect(outcome.status, EditorAiActionStatus.canceled);
    hold.complete();
  });

  test('gated bridge missing token fails closed with zero HTTP requests', () async {
    var requests = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((request) async {
      requests++;
      request.response.statusCode = HttpStatus.ok;
      await request.response.close();
    });
    final bridge = LinuxGatedDownloadBridge(
      probeUrl: Uri.parse('http://127.0.0.1:${server.port}/LICENSE'),
      channelFor: (provider) => GatedDownloadAuthChannel(
        tokenProvider: provider,
        allowedHosts: {'127.0.0.1'},
        allowInsecureLoopback: true,
      ),
    );
    final result = await bridge.attempt(token: '   ');
    expect(result.errorCode, gatedTokenRequired);
    expect(
      result.cardUrl.toString(),
      'https://huggingface.co/stabilityai/stable-audio-open-small',
    );
    expect(requests, 0);
    expect(bridge.tokenPersisted, isFalse);
    expect(bridge.officialDigestsPinned, isFalse);
    expect(bridge.grantMinted, isFalse);
  });

  test('gated bridge 401 and 403 surface official codes, card URL, and redaction', () async {
    Future<void> runCase(int status, String expected) async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      String? authorization;
      server.listen((request) async {
        authorization = request.headers.value(HttpHeaders.authorizationHeader);
        request.response.statusCode = status;
        if (status == HttpStatus.unauthorized) {
          request.response.headers.set('x-error-code', 'GatedRepo');
        }
        request.response.write('denied $_token');
        await request.response.close();
      });
      final scratch = Directory.systemTemp.createTempSync('studio-v017-bridge-');
      addTearDown(() => scratch.deleteSync(recursive: true));
      final bridge = LinuxGatedDownloadBridge(
        probeUrl: Uri.parse('http://127.0.0.1:${server.port}/LICENSE'),
        scratch: scratch,
        channelFor: (provider) => GatedDownloadAuthChannel(
          tokenProvider: provider,
          allowedHosts: {'127.0.0.1'},
          allowInsecureLoopback: true,
        ),
      );
      final result = await bridge.attempt(token: _token);
      expect(result.errorCode, expected);
      expect(
        result.cardUrl.toString(),
        'https://huggingface.co/stabilityai/stable-audio-open-small',
      );
      expect(result.statusCode, status);
      expect(result.diagnostics, isNot(contains(_token)));
      expect(result.toString(), isNot(contains(_token)));
      expect(authorization, 'Bearer $_token');
      expect(bridge.tokenPersisted, isFalse);
      expect(officialV017StableAudioOpenSmallRepo.pinnedDigestsReady, isFalse);
    }

    await runCase(HttpStatus.unauthorized, gatedAuthUnauthorized);
    await runCase(HttpStatus.forbidden, gatedLicenseNotAccepted);
  });

  test('authorized loopback probe does not pin digests or mint a grant', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    var requests = 0;
    server.listen((request) async {
      requests++;
      request.response.statusCode = HttpStatus.ok;
      request.response.write('license text only');
      await request.response.close();
    });
    final scratch = Directory.systemTemp.createTempSync('studio-v017-ok-');
    addTearDown(() => scratch.deleteSync(recursive: true));
    final bridge = LinuxGatedDownloadBridge(
      probeUrl: Uri.parse('http://127.0.0.1:${server.port}/LICENSE'),
      scratch: scratch,
      channelFor: (provider) => GatedDownloadAuthChannel(
        tokenProvider: provider,
        allowedHosts: {'127.0.0.1'},
        allowInsecureLoopback: true,
      ),
    );
    final catalog = EditorModelCatalogController(gatedPort: bridge);
    await catalog.submitGatedToken(_token);
    expect(catalog.gatedErrorCode, isNull);
    expect(catalog.gatedDiagnostics, contains('pinnedDigestsReady remains false'));
    expect(catalog.gatedDiagnostics, isNot(contains(_token)));
    expect(catalog.toString(), isNot(contains(_token)));
    expect(catalog.tokenPersisted, isFalse);
    expect(catalog.commercialGrantMinted, isFalse);
    expect(catalog.v017Entry.pinnedDigestsReady, isFalse);
    expect(catalog.v017Entry.status, ModelPackUiStatus.gatedUnpinned);
    expect(requests, 1);
    expect(catalog.manualEditingAvailable, isTrue);
  });
}
