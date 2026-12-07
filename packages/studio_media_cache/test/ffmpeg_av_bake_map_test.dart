import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

/// Locked Phase 36 motion mild short graph.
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

Future<String> _makeAvPlate(Directory root, {int durationSec = 2}) async {
  final path = '${root.path}/plate_av_${durationSec}s.mkv';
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

Future<String> _makeVideoOnlyPlate(Directory root, {int durationSec = 2}) async {
  final path = '${root.path}/plate_v_${durationSec}s.mkv';
  final generated = await Process.run('/usr/bin/ffmpeg', [
    '-v',
    'error',
    '-nostdin',
    '-f',
    'lavfi',
    '-i',
    'testsrc2=size=320x180:rate=24:duration=$durationSec,format=yuv420p',
    '-c:v',
    'ffv1',
    '-an',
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
  bool hasVideo = true,
  bool hasAudio = true,
}) {
  return RenderExecutionRequest(
    jobId: jobId,
    preset: preset,
    outputPath: output,
    inputs: [
      RenderInputClip(
        path: source,
        timelineStartUs: 0,
        durationUs: durationUs,
        hasVideo: hasVideo,
        hasAudio: hasAudio,
      ),
    ],
    fingerprint: 'p37-av-$jobId',
    range: InterchangeRange(
      start: InterchangeTime.zero,
      end: InterchangeTime.rational(durationUs, 1000000),
    ),
    videoFilterComplex: videoFilterComplex,
    audioFilterComplex: audioFilterComplex,
  );
}

FfmpegRenderExecutor _executor(Directory root) {
  return FfmpegRenderExecutor(
    outputDirectory: '${root.path}/out',
    ffmpeg: '/usr/bin/ffmpeg',
    ffprobe: '/usr/bin/ffprobe',
  );
}

void main() {
  test('video-only bake maps [vout] and records coverage', () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-av-vonly-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root);
    final executor = _executor(root);

    final baked = await executor.execute(
      _request(
        jobId: 'vonly',
        source: source,
        output: '${root.path}/out/vonly.mp4',
        durationUs: 2000000,
        videoFilterComplex: kMildVideoGraph,
      ),
    );

    expect(baked.encoderNote, contains('exportBake'));
    expect(baked.encoderNote, contains('mappedVideoTerminalVout'));
    expect(baked.encoderNote, contains('mappedPassthroughAudio'));
    expect(baked.encoderNote, isNot(contains('mappedAudioTerminalAout')));

    final plain = await executor.execute(
      _request(
        jobId: 'plain-v',
        source: source,
        output: '${root.path}/out/plain-v.mp4',
        durationUs: 2000000,
      ),
    );
    expect(await _fileSha(baked.outputPath), isNot(await _fileSha(plain.outputPath)));
  });

  test('audio-only bake maps [aout] and records coverage', () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-av-aonly-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root, durationSec: 3);
    final executor = _executor(root);

    final baked = await executor.execute(
      _request(
        jobId: 'aonly',
        source: source,
        output: '${root.path}/out/aonly.mp4',
        durationUs: 3000000,
        audioFilterComplex: kAudioMildThenApadGraph,
      ),
    );

    expect(baked.encoderNote, contains('mappedAudioTerminalAout'));
    expect(baked.encoderNote, contains('mappedPassthroughVideo'));
    expect(baked.encoderNote, isNot(contains('mappedVideoTerminalVout')));
    final probe = await _probe(baked.outputPath);
    expect(
      double.parse(probe['format']['duration'] as String),
      closeTo(4.0, 0.35),
    );
  });

  test('dual A/V bake maps [vout] and [aout] together', () async {
    final root = await Directory.systemTemp.createTemp('studio-p37-av-dual-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root, durationSec: 3);
    final executor = _executor(root);

    final baked = await executor.execute(
      _request(
        jobId: 'dual',
        source: source,
        output: '${root.path}/out/dual.mp4',
        durationUs: 3000000,
        videoFilterComplex: kDefaultVideoChainGraph,
        audioFilterComplex: kAudioMildThenApadGraph,
      ),
    );

    expect(baked.encoderNote, contains('mappedVideoTerminalVout'));
    expect(baked.encoderNote, contains('mappedAudioTerminalAout'));
    final probe = await _probe(baked.outputPath);
    final video = (probe['streams'] as List).firstWhere(
      (s) => s['codec_type'] == 'video',
    );
    expect(video['width'], 160);
    expect(video['height'], 90);
    expect(
      double.parse(probe['format']['duration'] as String),
      closeTo(4.0, 0.4),
    );
  });

  test(
      'audioOnly preset ignores valid video bake with coverage note, maps [aout]',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-av-audioonly-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root, durationSec: 3);
    final executor = _executor(root);

    final baked = await executor.execute(
      _request(
        jobId: 'ao',
        source: source,
        output: '${root.path}/out/ao.m4a',
        durationUs: 3000000,
        preset: ExportPreset.audioOnly,
        videoFilterComplex: kMildVideoGraph,
        audioFilterComplex: kAudioMildThenApadGraph,
      ),
    );

    expect(
      baked.encoderNote,
      contains(exportBakeApplyAudioOnlyIgnoredVideoNote),
    );
    expect(baked.encoderNote, contains('mappedAudioTerminalAout'));
    expect(baked.encoderNote, isNot(contains('mappedVideoTerminalVout')));
    final probe = await _probe(baked.outputPath);
    expect(
      (probe['streams'] as List).any((s) => s['codec_type'] == 'video'),
      isFalse,
    );
    expect(
      double.parse(probe['format']['duration'] as String),
      closeTo(4.0, 0.35),
    );
  });

  test(
      'audioOnly preset still rejects illegal video bake before ignore',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-av-ao-illegal-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root);
    final executor = _executor(root);
    final output = '${root.path}/out/bad-ao.m4a';

    await expectLater(
      () => executor.execute(
        _request(
          jobId: 'bad-ao',
          source: source,
          output: output,
          durationUs: 2000000,
          preset: ExportPreset.audioOnly,
          videoFilterComplex:
              '[0:v]tpad=stop_mode=clone:stop_duration=1,format=yuv420p[vout]',
          audioFilterComplex: kAudioMildThenApadGraph,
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
  });

  test(
      'audio bake without source audio track fails and cleans stage',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-av-noaudio-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeVideoOnlyPlate(root);
    final executor = _executor(root);
    final output = '${root.path}/out/noaudio.mp4';

    await expectLater(
      () => executor.execute(
        _request(
          jobId: 'noaudio',
          source: source,
          output: output,
          durationUs: 2000000,
          audioFilterComplex: kAudioMildThenApadGraph,
          hasVideo: true,
          hasAudio: false,
        ),
      ),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'EXPORT_BAKE_AUDIO_TRACK_MISSING',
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
      'video-only bake on video-only source records missing-audio coverage',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-av-vonly-src-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeVideoOnlyPlate(root);
    final executor = _executor(root);

    final baked = await executor.execute(
      _request(
        jobId: 'vonly-src',
        source: source,
        output: '${root.path}/out/vonly-src.mp4',
        durationUs: 2000000,
        videoFilterComplex: kMildVideoGraph,
        hasVideo: true,
        hasAudio: false,
      ),
    );

    expect(baked.encoderNote, contains('mappedVideoTerminalVout'));
    expect(baked.encoderNote, contains('sourceMissingAudioTrack'));
    expect(baked.encoderNote, isNot(contains('mappedPassthroughAudio')));
  });

  test(
      'ap_out+dn_out without [aout] is rejected as insufficientExportBakeSpec',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-av-apdn-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root);
    final executor = _executor(root);

    await expectLater(
      () => executor.execute(
        _request(
          jobId: 'apdn',
          source: source,
          output: '${root.path}/out/apdn.mp4',
          durationUs: 2000000,
          audioFilterComplex:
              '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:'
              'targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:'
              'threshold=0[dn_out];[dn_out]anull[ap_out]',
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

  test(
      'executePlan refuses filter_complex with [vout] but missing -map [vout]',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-av-plan-map-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root, durationSec: 1);
    final executor = _executor(root);
    final out = '${root.path}/out/plan-bad.mp4';

    final dishonest = TimelineFiltergraphPlan(
      argv: [
        '-y',
        '-nostdin',
        '-i',
        source,
        '-filter_complex',
        '[0:v]format=yuv420p[vout]',
        // Intentionally omit -map [vout]
        '-c:v',
        'libx264',
        '-pix_fmt',
        'yuv420p',
        '-an',
        out,
      ],
      filterComplex: '[0:v]format=yuv420p[vout]',
      graphDescription: 'dishonest-missing-vout-map',
      fingerprintPayload: const {'kind': 'p37-av-dishonest'},
      coverage: const FiltergraphCoverageReport(
        compiledOperators: ['format'],
        unsupportedOperators: [],
        notes: [],
      ),
      outputPath: out,
      estimatedDurationUs: 1000000,
    );

    await expectLater(
      () => executor.executePlan(jobId: 'plan-bad', plan: dishonest),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'EXPORT_BAKE_ARGV_DISHONEST',
        ),
      ),
    );
    expect(File(out).existsSync(), isFalse);
  });

  test(
      'executePlan refuses ap_out+dn_out without [aout]',
      () async {
    final root =
        await Directory.systemTemp.createTemp('studio-p37-av-plan-apdn-');
    addTearDown(() => root.delete(recursive: true));
    final source = await _makeAvPlate(root, durationSec: 1);
    final executor = _executor(root);
    final out = '${root.path}/out/plan-apdn.mp4';
    const graph =
        '[0:a]anull[dn_out];[dn_out]anull[ap_out]';

    final dishonest = TimelineFiltergraphPlan(
      argv: [
        '-y',
        '-nostdin',
        '-i',
        source,
        '-filter_complex',
        graph,
        '-map',
        '[ap_out]',
        '-c:a',
        'aac',
        '-vn',
        out,
      ],
      filterComplex: graph,
      graphDescription: 'dishonest-ap-dn',
      fingerprintPayload: const {'kind': 'p37-av-apdn'},
      coverage: const FiltergraphCoverageReport(
        compiledOperators: ['anull'],
        unsupportedOperators: [],
        notes: [],
      ),
      outputPath: out,
      estimatedDurationUs: 1000000,
    );

    await expectLater(
      () => executor.executePlan(jobId: 'plan-apdn', plan: dishonest),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'insufficientExportBakeSpec',
        ),
      ),
    );
  });
}
