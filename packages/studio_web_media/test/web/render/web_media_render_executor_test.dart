import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_web_media/studio_web_media.dart';
import 'package:test/test.dart';

import '../../web_encode_fixture.dart';

/// ADR 0593/0594 — WebMediaRenderExecutor contract (VM fakes + real MP4 fixture).
/// Does not claim V-007/I-020 60s formal Chrome/Edge acceptance.
RenderExecutionRequest req({
  ExportPreset preset = ExportPreset.h264,
  String jobId = 'job-1',
  bool Function()? isCancelled,
  void Function(double)? onProgress,
  List<RenderInputClip>? inputs,
  String output = 'opfs://out/job-1.mp4',
}) => RenderExecutionRequest(
  jobId: jobId,
  preset: preset,
  outputPath: output,
  inputs:
      inputs ??
      const [
        RenderInputClip(
          path: 'opfs://in/clip.mp4',
          timelineStartUs: 0,
          durationUs: 1000000,
        ),
      ],
  fingerprint: 'fp-$jobId',
  range: InterchangeRange.fromStartDuration(
    start: InterchangeTime.zero,
    duration: InterchangeTime.seconds(1),
  ),
  isCancelled: isCancelled,
  onProgress: onProgress,
);

WebMediaRenderExecutor executor({
  Set<String>? codecs,
  FakeOpfsStorage? storage,
  WebBrowser browser = WebBrowser.chrome,
  bool api = true,
  WebOutputVault? vault,
  WebEncodePipeline? encodePipeline,
}) => WebMediaRenderExecutor(
  codecHost: FakeWebCodecHost(
    supportedCodecs:
        codecs ?? {'avc1.42001e', 'mp4a.40.2', 'vp09.00.10.08', 'opus'},
  ),
  storage:
      storage ??
      FakeOpfsStorage(quotaBytes: 8 * 1024 * 1024, persistentGranted: true),
  browser: browser,
  webCodecsApiPresent: api,
  vault: vault ?? WebOutputVault(),
  encodePipeline: encodePipeline ?? fixtureEncodePipeline(),
);

void main() {
  test(
    'supportsLocalEncode true on Chrome with WebCodecs + durable storage',
    () {
      final ex = executor();
      expect(ex.supportsLocalEncode, isTrue);
      expect(ex.capabilityNote, contains('WebCodecs'));
      expect(ex.capabilityNote, contains('非 ffmpeg.wasm'));
    },
  );

  test(
    'supportsLocalEncode false when API missing / Safari / storage not durable',
    () {
      expect(executor(api: false).supportsLocalEncode, isFalse);
      expect(executor(browser: WebBrowser.safari).supportsLocalEncode, isFalse);
      expect(
        executor(
          storage: FakeOpfsStorage(quotaBytes: 1024, persistentGranted: false),
        ).supportsLocalEncode,
        isFalse,
      );
    },
  );

  test(
    'happy path commits real non-empty ftyp MP4 (not studweb1 synthetic)',
    () async {
      final vault = WebOutputVault();
      final ex = executor(vault: vault);
      final progress = <double>[];
      final result = await ex.execute(req(onProgress: progress.add));
      expect(result.bytes, greaterThan(0));
      expect(result.cacheHit, isFalse);
      expect(result.encoderNote, contains('webcodecs+mediabunny'));
      expect(vault.hasNonEmpty(result.outputPath), isTrue);
      final out = vault.bytesFor(result.outputPath)!;
      expect(out.length, result.bytes);
      expect(looksLikeMp4Ftyp(out), isTrue, reason: 'ADR 0594/0597 real MP4 ftyp');
      expect(looksLikeStudwebSynthetic(out), isFalse);
      expect(looksLikeMp4HasAudioTrack(out), isTrue, reason: 'ADR 0597 AAC mux');
      expect(result.encoderNote, contains('audio=mp4a.40.2'));
      expect(result.encoderNote, contains('multiInputDemux=false'));
      expect(progress.first, lessThan(0.2));
      expect(progress.last, 1);
    },
  );

  test('unsupported ProRes / HEVC refuses with CODEC_UNSUPPORTED', () async {
    final ex = executor();
    await expectLater(
      ex.execute(req(preset: ExportPreset.prores)),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          codecUnsupported,
        ),
      ),
    );
    final hevcOnly = executor(codecs: {'hvc1.1.6.L93.B0'});
    expect(hevcOnly.supportsLocalEncode, isFalse);
    await expectLater(
      hevcOnly.execute(req()),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          codecUnsupported,
        ),
      ),
    );
  });

  test('WEB_STORAGE_NOT_DURABLE when persist not granted / evicted', () async {
    final ex = executor(
      storage: FakeOpfsStorage(quotaBytes: 1024, persistentGranted: false),
    );
    await expectLater(
      ex.execute(req()),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          webStorageNotDurable,
        ),
      ),
    );
  });

  test(
    'BROWSER_FEATURE_UNVERIFIED on Safari/Firefox even if codecs listed',
    () async {
      final ex = executor(browser: WebBrowser.firefox);
      expect(ex.supportsLocalEncode, isFalse);
      await expectLater(
        ex.execute(req()),
        throwsA(
          isA<RenderExecutionException>().having(
            (e) => e.code,
            'code',
            browserFeatureUnverified,
          ),
        ),
      );
    },
  );

  test('cancel is idempotent and execute honors cancel', () async {
    final ex = executor();
    var cancel = false;
    final future = ex.execute(
      req(
        jobId: 'cancel-me',
        isCancelled: () => cancel,
        onProgress: (p) {
          if (p >= 0.05) cancel = true;
        },
      ),
    );
    await expectLater(
      future,
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'RENDER_CANCELLED',
        ),
      ),
    );
    await ex.cancel('cancel-me');
    await ex.cancel('cancel-me');
    await expectLater(
      ex.execute(req(jobId: 'cancel-me')),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'RENDER_CANCELLED',
        ),
      ),
    );
  });

  test('empty inputs refused; ffmpeg.wasm never default', () async {
    final ex = executor();
    await expectLater(
      ex.execute(req(inputs: const [])),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'RENDER_INPUT_EMPTY',
        ),
      ),
    );
    final wasmHost = FakeWebCodecHost(supportedCodecs: {'avc1.42001e'});
    expect(
      wasmHost.isConfigSupported(
        WebCodecConfig(
          codec: 'avc1.42001e',
          container: 'mp4',
          useFfmpegWasm: true,
        ),
      ),
      isFalse,
    );
  });

  test('ADR 0594 refuses studweb1 synthetic padding as encode output', () async {
    final synthetic = Uint8List.fromList(
      utf8.encode('studweb1|fake') + List.filled(64, 0x5a),
    );
    final ex = executor(encodePipeline: FixtureWebEncodePipeline(synthetic));
    await expectLater(
      ex.execute(req()),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'WEB_ENCODE_FIXTURE_INVALID',
        ),
      ),
    );
  });

  test('ADR 0594 Chrome spike fixture is real ftyp MP4 (not padding)', () {
    final bytes = loadWebRealEncodeFixture();
    expect(looksLikeMp4Ftyp(bytes), isTrue);
    expect(looksLikeStudwebSynthetic(bytes), isFalse);
    expect(bytes.length, greaterThan(1000));
  });

  test('ADR 0597 refuses multi-input without demux (honesty)', () async {
    final ex = executor();
    await expectLater(
      ex.execute(
        req(
          inputs: const [
            RenderInputClip(
              path: 'opfs://in/a.mp4',
              timelineStartUs: 0,
              durationUs: 500000,
            ),
            RenderInputClip(
              path: 'opfs://in/b.mp4',
              timelineStartUs: 500000,
              durationUs: 500000,
            ),
          ],
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'WEB_ENCODE_MULTI_INPUT_DEMUX_UNSUPPORTED',
        ),
      ),
    );
  });

  test('ADR 0597 A/V fixture has ftyp + mp4a/soun', () {
    final bytes = loadWebRealEncodeFixture(requireAudio: true);
    expect(looksLikeMp4Ftyp(bytes), isTrue);
    expect(looksLikeMp4HasAudioTrack(bytes), isTrue);
  });
}
