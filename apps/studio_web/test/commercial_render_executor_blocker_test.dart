import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_web_media/studio_web_media.dart';

import 'web_encode_fixture.dart';

/// ADR 0593/0594 / Phase 40 CST-W1: Web host wires WebMediaRenderExecutor
/// with real WebCodecs+mediabunny fixture bytes (not studweb1).
/// Formal 60s V-007/I-020 acceptance remains open.
RenderExecutionRequest _req({
  ExportPreset preset = ExportPreset.h264,
  List<RenderInputClip>? inputs,
}) => RenderExecutionRequest(
  jobId: 'cst-w1',
  preset: preset,
  outputPath: 'opfs://unused-web-output.mp4',
  inputs:
      inputs ??
      const [
        RenderInputClip(
          path: 'opfs://clip.mp4',
          timelineStartUs: 0,
          durationUs: 1000000,
        ),
      ],
  fingerprint: 'cst-w1-fingerprint',
  range: InterchangeRange.fromStartDuration(
    start: InterchangeTime.zero,
    duration: InterchangeTime.seconds(1),
  ),
);

WebMediaRenderExecutor _capable() => WebMediaRenderExecutor(
  codecHost: FakeWebCodecHost(
    supportedCodecs: {'avc1.42001e', 'mp4a.40.2', 'vp09.00.10.08', 'opus'},
  ),
  storage: FakeOpfsStorage(
    quotaBytes: 8 * 1024 * 1024,
    persistentGranted: true,
  ),
  browser: WebBrowser.chrome,
  webCodecsApiPresent: true,
  encodePipeline: fixtureEncodePipeline(),
);

void main() {
  test(
    'WebMediaRenderExecutor supports local encode and emits real ftyp MP4',
    () async {
      final executor = _capable();
      expect(executor.supportsLocalEncode, isTrue);
      expect(executor.capabilityNote, contains('WebCodecs'));
      expect(executor.capabilityNote, contains('非 ffmpeg.wasm'));

      final result = await executor.execute(_req());
      expect(result.bytes, greaterThan(0));
      expect(result.encoderNote, contains('webcodecs+mediabunny'));
      final out = executor.vault.bytesFor(result.outputPath)!;
      expect(looksLikeMp4Ftyp(out), isTrue);
      expect(looksLikeStudwebSynthetic(out), isFalse);
      expect(looksLikeMp4HasAudioTrack(out), isTrue);
      expect(result.encoderNote, contains('audio=mp4a.40.2'));
      await executor.cancel('cst-w1');
    },
  );

  test(
    'unsupported codec / durable storage / cancel still refuse honestly',
    () async {
      final executor = _capable();
      await expectLater(
        executor.execute(_req(preset: ExportPreset.prores)),
        throwsA(
          isA<RenderExecutionException>().having(
            (e) => e.code,
            'code',
            codecUnsupported,
          ),
        ),
      );

      final undurable = WebMediaRenderExecutor(
        codecHost: FakeWebCodecHost(supportedCodecs: {'avc1.42001e'}),
        storage: FakeOpfsStorage(quotaBytes: 1024, persistentGranted: false),
        browser: WebBrowser.chrome,
        webCodecsApiPresent: true,
        encodePipeline: fixtureEncodePipeline(),
      );
      expect(undurable.supportsLocalEncode, isFalse);
      await expectLater(
        undurable.execute(_req()),
        throwsA(
          isA<RenderExecutionException>().having(
            (e) => e.code,
            'code',
            webStorageNotDurable,
          ),
        ),
      );
    },
  );

  test('studio_web host entrypoint wires WebMediaRenderExecutor (not Unavailable / not Ffmpeg)', () {
    final mainFile = File('lib/main.dart');
    expect(mainFile.existsSync(), isTrue);
    final text = mainFile.readAsStringSync();
    expect(text, contains('createStudioWebRenderExecutor()'));
    expect(text, isNot(contains('UnavailableRenderExecutor()')));
    expect(text, isNot(contains('FfmpegRenderExecutor')));
    final host = File('lib/web_render_host.dart').readAsStringSync();
    expect(host, contains('BrowserJsWebEncodePipeline'));
    expect(File('web/studio_web_encode.mjs').existsSync(), isTrue);
  });
}
