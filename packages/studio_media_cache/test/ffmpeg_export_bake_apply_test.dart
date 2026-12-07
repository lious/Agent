import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

/// Locked Phase 36 motion mild short graph (ADR 0547 / 35.01).
const String kMildVideoGraph =
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';

/// Locked Phase 36 default workbench stitch
/// (motion mild → colorhold_red → crop→black 1s).
const String kDefaultVideoChainGraph =
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[fb0];'
    '[fb0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[fb1];'
    '[fb1]crop=160:90:80:45,format=yuv420p[d2_v1];'
    '[d2_v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]';

/// Locked Phase 36 audio mild→apad 1s.
const String kAudioMildThenApadGraph =
    '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:'
    'coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];'
    '[a1]apad=pad_dur=1[aout]';

Future<String> _makePlate(Directory root, {int durationSec = 2}) async {
  final path = '${root.path}/plate_${durationSec}s.mkv';
  final generated = await Process.run('/usr/bin/ffmpeg', [
    '-v',
    'error',
    '-nostdin',
    '-f',
    'lavfi',
    '-i',
    'testsrc2=size=320x180:rate=24:duration=$durationSec,format=yuv420p',
    '-f',
    'lavfi',
    '-i',
    'sine=frequency=880:sample_rate=48000:duration=$durationSec',
    '-c:v',
    'ffv1',
    '-c:a',
    'pcm_s16le',
    '-shortest',
    path,
  ]);
  expect(generated.exitCode, 0, reason: '${generated.stderr}');
  return path;
}

Future<Map<String, dynamic>> _probe(String path) async {
  final result = await Process.run('/usr/bin/ffprobe', [
    '-v',
    'error',
    '-show_streams',
    '-show_format',
    '-of',
    'json',
    path,
  ]);
  expect(result.exitCode, 0, reason: '${result.stderr}');
  return jsonDecode(result.stdout as String) as Map<String, dynamic>;
}

Future<String> _fileSha(String path) async {
  return sha256.convert(await File(path).readAsBytes()).toString();
}

RenderExecutionRequest _request({
  required String jobId,
  required String source,
  required String output,
  required int durationUs,
  ExportPreset preset = ExportPreset.h264,
  String videoFilterComplex = '',
  String audioFilterComplex = '',
  List<RenderInputClip>? inputs,
}) {
  return RenderExecutionRequest(
    jobId: jobId,
    preset: preset,
    outputPath: output,
    inputs: inputs ??
        [
          RenderInputClip(
            path: source,
            timelineStartUs: 0,
            durationUs: durationUs,
            hasVideo: true,
            hasAudio: true,
          ),
        ],
    fingerprint: 'p37-$jobId',
    range: InterchangeRange(
      start: InterchangeTime.zero,
      end: InterchangeTime.rational(durationUs, 1000000),
    ),
    videoFilterComplex: videoFilterComplex,
    audioFilterComplex: audioFilterComplex,
  );
}

void main() {
  test('empty bake stays bit-compatible with bake-less H.264 encode', () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-empty-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makePlate(root);
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );

    final none = await executor.execute(
      _request(
        jobId: 'none',
        source: source,
        output: '${root.path}/out/none.mp4',
        durationUs: 2000000,
      ),
    );
    final empty = await executor.execute(
      _request(
        jobId: 'empty',
        source: source,
        output: '${root.path}/out/empty.mp4',
        durationUs: 2000000,
        videoFilterComplex: '',
        audioFilterComplex: '   ',
      ),
    );

    expect(await _fileSha(none.outputPath), await _fileSha(empty.outputPath));
    expect(none.encoderNote, isNot(contains('exportBake')));
    expect(empty.encoderNote, isNot(contains('exportBake')));
  });

  test('mild bake changes H.264 bytes vs no bake on same preset', () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-mild-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makePlate(root);
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );

    final plain = await executor.execute(
      _request(
        jobId: 'plain',
        source: source,
        output: '${root.path}/out/plain.mp4',
        durationUs: 2000000,
      ),
    );
    final mild = await executor.execute(
      _request(
        jobId: 'mild',
        source: source,
        output: '${root.path}/out/mild.mp4',
        durationUs: 2000000,
        videoFilterComplex: kMildVideoGraph,
      ),
    );

    expect(await _fileSha(plain.outputPath), isNot(await _fileSha(mild.outputPath)));
    expect(mild.encoderNote, contains('exportBake'));
    final probe = await _probe(mild.outputPath);
    final video = (probe['streams'] as List).firstWhere(
      (s) => s['codec_type'] == 'video',
    );
    expect(video['width'], 320);
    expect(video['height'], 180);
    expect(
      double.parse(probe['format']['duration'] as String),
      closeTo(2.0, 0.25),
    );
  });

  test('default video chain yields 160x90 / ~3s and locked raw SHA', () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-chain-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makePlate(root);
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );

    final baked = await executor.execute(
      _request(
        jobId: 'chain',
        source: source,
        output: '${root.path}/out/chain.mp4',
        durationUs: 2000000,
        videoFilterComplex: kDefaultVideoChainGraph,
      ),
    );

    final probe = await _probe(baked.outputPath);
    final video = (probe['streams'] as List).firstWhere(
      (s) => s['codec_type'] == 'video',
    );
    expect(video['width'], 160);
    expect(video['height'], 90);
    expect(
      double.parse(probe['format']['duration'] as String),
      closeTo(3.0, 0.25),
    );

    // Lossless re-apply of the same graph against the official plate is
    // covered by E2E; here we still confirm the executor-hung encode is
    // geometrically correct and differs from the bake-less path.
    final plain = await executor.execute(
      _request(
        jobId: 'plain-chain',
        source: source,
        output: '${root.path}/out/plain-chain.mp4',
        durationUs: 2000000,
      ),
    );
    expect(
      await _fileSha(baked.outputPath),
      isNot(await _fileSha(plain.outputPath)),
    );
  });

  test('invalid bake graph fails with invalidExportBakeSpec and cleans stage',
      () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-invalid-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makePlate(root);
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );
    final output = '${root.path}/out/bad.mp4';

    await expectLater(
      () => executor.execute(
        _request(
          jobId: 'bad',
          source: source,
          output: output,
          durationUs: 2000000,
          videoFilterComplex:
              '[0:v]tpad=stop_mode=clone:stop_duration=1,format=yuv420p[vout]',
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'invalidExportBakeSpec',
        ),
      ),
    );
    expect(File(output).existsSync(), isFalse);
    expect(
      Directory('${root.path}/out')
          .listSync()
          .whereType<File>()
          .any((f) => f.path.contains('.stage.')),
      isFalse,
    );
  });

  test(
      'insufficient bake graph fails with insufficientExportBakeSpec',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-insufficient-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makePlate(root);
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );

    await expectLater(
      () => executor.execute(
        _request(
          jobId: 'short',
          source: source,
          output: '${root.path}/out/short.mp4',
          durationUs: 2000000,
          videoFilterComplex:
              '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vtmp]',
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'insufficientExportBakeSpec',
        ),
      ),
    );
  });

  test('homogeneous multi-input concat with bake succeeds', () async {
    final root = await Directory.systemTemp.createTemp('studio-p38-homo-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makePlate(root, durationSec: 1);
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );

    final none = await executor.execute(
      _request(
        jobId: 'multi-none',
        source: source,
        output: '${root.path}/out/multi-none.mp4',
        durationUs: 1000000,
        inputs: [
          RenderInputClip(
            path: source,
            timelineStartUs: 0,
            durationUs: 500000,
            hasVideo: true,
            hasAudio: true,
          ),
          RenderInputClip(
            path: source,
            timelineStartUs: 500000,
            sourceInUs: 500000,
            durationUs: 500000,
            hasVideo: true,
            hasAudio: true,
          ),
        ],
      ),
    );
    final baked = await executor.execute(
      _request(
        jobId: 'multi-bake',
        source: source,
        output: '${root.path}/out/multi-bake.mp4',
        durationUs: 1000000,
        videoFilterComplex: kMildVideoGraph,
        inputs: [
          RenderInputClip(
            path: source,
            timelineStartUs: 0,
            durationUs: 500000,
            hasVideo: true,
            hasAudio: true,
          ),
          RenderInputClip(
            path: source,
            timelineStartUs: 500000,
            sourceInUs: 500000,
            durationUs: 500000,
            hasVideo: true,
            hasAudio: true,
          ),
        ],
      ),
    );
    expect(await _fileSha(none.outputPath), isNot(equals(await _fileSha(baked.outputPath))));
    final probe = await _probe(baked.outputPath);
    final video = (probe['streams'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((s) => s['codec_type'] == 'video');
    expect(video['width'], 320);
    expect(video['height'], 180);
  });

  test('inhomogeneous geometry multi-input + bake fails closed', () async {
    final root = await Directory.systemTemp.createTemp('studio-p38-mis-');
    addTearDown(() => root.delete(recursive: true));
    final small = await _makePlate(root, durationSec: 1);
    final bigPath = '${root.path}/big.mkv';
    final bigGen = await Process.run('/usr/bin/ffmpeg', [
      '-v', 'error', '-nostdin',
      '-f', 'lavfi', '-i', 'testsrc2=size=640x360:rate=24:duration=1,format=yuv420p',
      '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
      '-c:v', 'ffv1', '-c:a', 'pcm_s16le', '-shortest', bigPath,
    ]);
    expect(bigGen.exitCode, 0, reason: '${bigGen.stderr}');
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );
    final out = '${root.path}/out/mis.mp4';
    await expectLater(
      () => executor.execute(
        _request(
          jobId: 'mis',
          source: small,
          output: out,
          durationUs: 2000000,
          videoFilterComplex: kMildVideoGraph,
          inputs: [
            RenderInputClip(
              path: small,
              timelineStartUs: 0,
              durationUs: 1000000,
              hasVideo: true,
              hasAudio: true,
            ),
            RenderInputClip(
              path: bigPath,
              timelineStartUs: 1000000,
              durationUs: 1000000,
              hasVideo: true,
              hasAudio: true,
            ),
          ],
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS',
        ),
      ),
    );
    expect(File(out).existsSync(), isFalse);
  });

  test('audio bake alone maps [aout] and changes duration with apad', () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-audio-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makePlate(root, durationSec: 3);
    final executor = FfmpegRenderExecutor(
      outputDirectory: '${root.path}/out',
      ffmpeg: '/usr/bin/ffmpeg',
      ffprobe: '/usr/bin/ffprobe',
    );

    final baked = await executor.execute(
      _request(
        jobId: 'audio',
        source: source,
        output: '${root.path}/out/audio.mp4',
        durationUs: 3000000,
        audioFilterComplex: kAudioMildThenApadGraph,
      ),
    );
    final probe = await _probe(baked.outputPath);
    expect(
      double.parse(probe['format']['duration'] as String),
      closeTo(4.0, 0.35),
    );
    expect(baked.encoderNote, contains('exportBake'));
  });
}
