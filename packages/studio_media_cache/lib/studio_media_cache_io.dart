/// Desktop-only external-tool delegate. Never export from the Web-safe library.
library;

export 'src/io/local_whisper_asr_transcriber.dart';
export 'src/io/local_process_vision_tracker.dart';
export 'src/io/local_process_voice_enhancer.dart';
export 'src/io/local_process_portrait_matter.dart';
export 'src/io/ffmpeg_proxy_transcoder.dart';
export 'src/io/ffmpeg_prerender_executor.dart';
export 'src/io/local_process_caption_translator.dart';
export 'src/io/local_process_scene_cut_detector.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:studio_interchange/studio_interchange.dart';

import 'studio_media_cache.dart';

Future<void> _verify(MediaCacheSource source) async {
  final file = File(source.uri);
  if (!await file.exists()) throw const MediaCacheException('MEDIA_OFFLINE');
  if ((await sha256.bind(file.openRead()).first).toString() !=
      source.sourceHash) {
    throw const MediaCacheException('SOURCE_HASH_MISMATCH');
  }
}

Future<ProcessResult> _run(String binary, List<String> args) async {
  try {
    final process = await Process.start(binary, args);
    Future<List<int>> output() async {
      final bytes = <int>[];
      await for (final chunk in process.stdout) {
        if (bytes.length + chunk.length > 64000000) {
          process.kill(ProcessSignal.sigkill);
          throw const MediaCacheException('FFMPEG_OUTPUT_LIMIT');
        }
        bytes.addAll(chunk);
      }
      return bytes;
    }

    final values =
        await Future.wait<Object>([
          output(),
          process.stderr
              .transform(const Utf8Decoder(allowMalformed: true))
              .join(),
          process.exitCode,
        ]).timeout(
          const Duration(seconds: 60),
          onTimeout: () {
            process.kill(ProcessSignal.sigkill);
            throw const MediaCacheException('FFMPEG_TIMEOUT');
          },
        );
    final result = ProcessResult(
      process.pid,
      values[2] as int,
      values[0],
      values[1],
    );
    if (result.exitCode != 0) {
      throw const MediaCacheException('FFMPEG_EXTRACTION_FAILED');
    }
    return result;
  } on ProcessException {
    throw const MediaCacheException('FFMPEG_UNAVAILABLE');
  }
}

final class FfmpegFilmstripExtractor implements FilmstripCachePort {
  FfmpegFilmstripExtractor({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
  });
  final String cacheDirectory, ffmpeg;
  @override
  Future<List<Uint8List>> read(FilmstripRequest request) async {
    await _verify(request.source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final frames = <Uint8List>[];
    for (var i = 0; i < request.frameCount; i++) {
      final file = File('${root.path}/${request.key}-$i.png');
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (isPng(bytes)) {
          frames.add(bytes);
          continue;
        }
      }
      final time = request.source.durationUs * i / request.frameCount / 1e6;
      final result = await _run(ffmpeg, [
        '-v',
        'error',
        '-nostdin',
        '-ss',
        '$time',
        '-i',
        request.source.uri,
        '-frames:v',
        '1',
        '-vf',
        'scale=${request.thumbWidth}:-1',
        '-threads',
        '1',
        '-f',
        'image2pipe',
        '-c:v',
        'png',
        'pipe:1',
      ]);
      final bytes = Uint8List.fromList(result.stdout as List<int>);
      if (!isPng(bytes)) throw const MediaCacheException('FILMSTRIP_INVALID');
      final temporary = await File('${file.path}.stage')
          .writeAsBytes(bytes, flush: true);
      await temporary.rename(file.path);
      frames.add(bytes);
    }
    return frames;
  }
}

final class FfmpegWaveformPeakExtractor implements WaveformPeakCachePort {
  FfmpegWaveformPeakExtractor({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
  });
  final String cacheDirectory, ffmpeg;
  @override
  Future<WaveformPeaks> read(MediaCacheSource source) async {
    await _verify(source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final file = File('${root.path}/${waveformKey(source)}.wfpeak');
    if (await file.exists()) {
      try {
        return WaveformPeaks.decode(await file.readAsBytes());
      } on MediaCacheException {
        /* Rebuild a corrupt derived cache, not the source. */
      }
    }
    // Bound decoded PCM: long-form background streaming is a later capability.
    if (source.durationUs > 60000000) {
      throw const MediaCacheException('PCM_EXTRACTION_LIMIT');
    }
    final result = await _run(ffmpeg, [
      '-v',
      'error',
      '-nostdin',
      '-i',
      source.uri,
      '-map',
      '0:a:0',
      '-vn',
      '-t',
      '60',
      '-ar',
      '${source.sampleRate}',
      '-ac',
      '${source.channels}',
      '-f',
      'f32le',
      '-c:a',
      'pcm_f32le',
      'pipe:1',
    ]);
    final raw = Uint8List.fromList(result.stdout as List<int>);
    if (raw.isEmpty || raw.length % 4 != 0) {
      throw const MediaCacheException('PCM_INVALID');
    }
    final data = ByteData.sublistView(raw);
    final values = [
      for (var i = 0; i < raw.length; i += 4) data.getFloat32(i, Endian.little),
    ];
    final peaks = WaveformPeaks.fromInterleavedPcm(
      values,
      sampleRate: source.sampleRate,
      channels: source.channels,
    );
    final temporary = await File('${file.path}.stage')
        .writeAsBytes(peaks.encode(), flush: true);
    await temporary.rename(file.path);
    return peaks;
  }
}

final class FfmpegMediaProbe {
  FfmpegMediaProbe({this.ffprobe = 'ffprobe'});
  final String ffprobe;
  Future<MediaBinEntry> inspect(String uri) async {
    final file = File(uri);
    if (!await file.exists()) throw const MediaCacheException('MEDIA_OFFLINE');
    final hash = (await sha256.bind(file.openRead()).first).toString();
    final result = await _run(ffprobe, [
      '-v',
      'error',
      '-show_streams',
      '-show_format',
      '-of',
      'json',
      uri,
    ]);
    final doc = jsonDecode(utf8.decode(result.stdout as List<int>)) as Map;
    final streams = doc['streams'] as List;
    final video = streams.where((s) => s['codec_type'] == 'video');
    final audio = streams.where((s) => s['codec_type'] == 'audio');
    if (video.isEmpty && audio.isEmpty) {
      throw const MediaCacheException('MEDIA_TYPE_UNSUPPORTED');
    }
    final seconds = double.tryParse('${(doc['format'] as Map)['duration']}');
    if (seconds == null || !seconds.isFinite || seconds <= 0) {
      throw const MediaCacheException('MEDIA_DURATION_UNKNOWN');
    }
    return MediaBinEntry(
      source: MediaCacheSource(
        assetId: hash.substring(0, 24),
        sourceHash: hash,
        uri: uri,
        durationUs: (seconds * 1e6).round(),
        sampleRate: audio.isEmpty
            ? 48000
            : int.parse('${audio.first['sample_rate']}'),
        channels: audio.isEmpty ? 1 : audio.first['channels'] as int,
      ),
      name: file.uri.pathSegments.last,
      type: video.isNotEmpty ? MediaBinType.video : MediaBinType.audio,
    );
  }
}

final class FfmpegProxyGenerator implements ProxyGeneratorPort {
  FfmpegProxyGenerator({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
    this.ffprobe = 'ffprobe',
  });
  final String cacheDirectory, ffmpeg, ffprobe;
  @override
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode) async {
    if (mode == ProxyMode.original || entry.type != MediaBinType.video) {
      throw const MediaCacheException('PROXY_MODE_INVALID');
    }
    await _verify(entry.source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final stage = await root.createTemp('proxy-');
    final output = '${stage.path}/output.mkv';
    final divisor = mode == ProxyMode.half ? 2 : 4;
    try {
      await _run(ffmpeg, [
        '-v',
        'error',
        '-nostdin',
        '-i',
        entry.source.uri,
        '-map',
        '0:v:0',
        '-map',
        '0:a:0?',
        '-vf',
        'scale=trunc(iw/$divisor/2)*2:trunc(ih/$divisor/2)*2',
        '-c:v',
        'mpeg4',
        '-q:v',
        '3',
        '-c:a',
        'pcm_s16le',
        output,
      ]);
      final probe = await _run(ffprobe, [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height',
        '-of',
        'json',
        output,
      ]);
      final data = jsonDecode(utf8.decode(probe.stdout as List<int>)) as Map;
      final stream = (data['streams'] as List).single as Map;
      final hash = (await sha256.bind(File(output).openRead()).first)
          .toString();
      final destination =
          '${root.path}/${entry.source.sourceHash}-${mode.name}.mkv';
      await File(output).rename(destination);
      return ProxyArtifact(
        uri: destination,
        sourceHash: entry.source.sourceHash,
        hash: hash,
        mode: mode,
        width: stream['width'] as int,
        height: stream['height'] as int,
      );
    } finally {
      await stage.delete(recursive: true);
    }
  }
}

/// Real local FFmpeg encoder for [RenderQueueManager] jobs.
/// Desktop-only. Never import this library from Web.
final class FfmpegRenderExecutor implements RenderJobExecutor {
  FfmpegRenderExecutor({
    required this.outputDirectory,
    this.ffmpeg = 'ffmpeg',
    this.ffprobe = 'ffprobe',
    this.payloadExists,
  });

  final String outputDirectory;
  final String ffmpeg;
  final String ffprobe;
  final RenderPayloadExists? payloadExists;
  final Map<String, Process> _running = {};

  @override
  String get capabilityNote =>
      '桌面本地 FFmpeg 真实编码（H.264/ProRes/WebM/纯音频）+ TimelineFiltergraphPlan（xfade/变速/LUT/增益淡化）；取消 kill 进程；失败清理半成品并保留 stderr；缓存命中需输出文件真实存在且非空。';

  @override
  bool get supportsLocalEncode => true;

  Future<bool> _existsNonEmpty(String path) async {
    if (payloadExists != null) return payloadExists!(path);
    final file = File(path);
    return await file.exists() && await file.length() > 0;
  }

  Future<_EncoderChoice> _chooseWebm() async {
    try {
      final result = await Process.run(ffmpeg, ['-hide_banner', '-encoders']);
      final text = '${result.stdout}\n${result.stderr}';
      final video = text.contains('libvpx-vp9')
          ? 'libvpx-vp9'
          : (text.contains('libvpx') ? 'libvpx' : null);
      final audio = text.contains('libopus') ? 'libopus' : 'opus';
      if (video == null) {
        throw const RenderExecutionException(
          'WEBM_ENCODER_UNAVAILABLE',
          '本机 FFmpeg 缺少 libvpx / libvpx-vp9',
        );
      }
      return _EncoderChoice(
        video: video,
        audio: audio,
        note: 'webm via $video + $audio',
      );
    } on ProcessException {
      throw const RenderExecutionException('FFMPEG_UNAVAILABLE');
    }
  }

  List<String> _codecArgs(ExportPreset preset, _EncoderChoice? webm) {
    switch (preset.id) {
      case ExportPresetId.h264:
        return [
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p',
          '-b:v',
          '${preset.videoBitrateKbps ?? 12000}k',
          '-c:a',
          'aac',
          '-b:a',
          '${preset.audioBitrateKbps ?? 320}k',
          '-movflags',
          '+faststart',
        ];
      case ExportPresetId.prores:
        return ['-c:v', 'prores_ks', '-profile:v', '3', '-c:a', 'pcm_s24le'];
      case ExportPresetId.webm:
        final choice = webm!;
        return [
          '-c:v',
          choice.video,
          '-b:v',
          '${preset.videoBitrateKbps ?? 8000}k',
          '-c:a',
          choice.audio,
          '-b:a',
          '${preset.audioBitrateKbps ?? 160}k',
        ];
      case ExportPresetId.audioOnly:
        return [
          '-vn',
          '-c:a',
          'aac',
          '-b:a',
          '${preset.audioBitrateKbps ?? 256}k',
        ];
    }
  }

  Future<void> _validateInputs(List<RenderInputClip> inputs) async {
    if (inputs.isEmpty) {
      throw const RenderExecutionException(
        'RENDER_INPUT_EMPTY',
        '没有可导出的真实媒体输入；未伪造空白片',
      );
    }
    for (final clip in inputs) {
      if (clip.durationUs <= 0 || !clip.rate.isFinite || clip.rate <= 0) {
        throw const RenderExecutionException('RENDER_INPUT_INVALID');
      }
      final file = File(clip.path);
      if (!await file.exists() || await file.length() == 0) {
        throw RenderExecutionException('RENDER_INPUT_MISSING', clip.path);
      }
    }
  }

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    await Directory(outputDirectory).create(recursive: true);
    await _validateInputs(request.inputs);
    if (await _existsNonEmpty(request.outputPath)) {
      // Caller may already have decided cache hit; still validate non-empty.
    }
    final webm = request.preset.id == ExportPresetId.webm
        ? await _chooseWebm()
        : null;
    final output = File(request.outputPath);
    await output.parent.create(recursive: true);
    final stage = File(
      '${output.parent.path}/${request.jobId}.stage.${request.preset.container}',
    );
    if (await stage.exists()) {
      await stage.delete();
    }

    for (final clip in request.inputs) {
      if (clip.rate != 1) {
        throw const RenderExecutionException(
          'RENDER_RATE_UNSUPPORTED',
          '非 1.0 变速请改用 executePlan(TimelineFiltergraphPlan)；本路径仅支持 rate=1 裁剪拼接',
        );
      }
    }

    // Phase 37.02: validate/apply Phase 36 bake graphs via the 37.01
    // contract. Never invent a second filter semantics set here.
    final bakePlan = const ExportBakeApplyPlanner().planRequest(request);
    if (!bakePlan.ok) {
      await _cleanupStage(stage);
      final issue = bakePlan.invalidExportBakeIssue ??
          bakePlan.insufficientExportBakeIssue ??
          (bakePlan.issues.isEmpty ? null : bakePlan.issues.first);
      final code = issue?.code.id ??
          ExportBakeApplyIssueCode.invalidExportBakeSpec.id;
      throw RenderExecutionException(
        code,
        issue?.message ?? 'export bake apply rejected',
      );
    }
    // Phase 38.02: multi-input + bake is allowed only when every input
    // is homogeneous under ExportMultiInputBakePreflight. Never delete
    // this gate in favor of blind concat (FFmpeg can exit 0 while
    // stealing the first clip's geometry/sample params).
    if (!bakePlan.isNoOp && request.inputs.length > 1) {
      final requireAudio = bakePlan.appliedAudioFilterComplex.isNotEmpty;
      final facts = <ExportMultiInputStreamFacts>[];
      for (final clip in request.inputs) {
        try {
          facts.add(
            await _probeExportMultiInputFacts(
              clip,
              requireAudioParams: requireAudio || clip.hasAudio,
            ),
          );
        } on RenderExecutionException {
          await _cleanupStage(stage);
          rethrow;
        }
      }
      final preflight = const ExportMultiInputBakePreflight().plan(
        inputCount: request.inputs.length,
        bakeIsNoOp: false,
        facts: facts,
        requireAudioParams: requireAudio,
      );
      if (!preflight.ok) {
        await _cleanupStage(stage);
        final issue = preflight.issues.isEmpty ? null : preflight.issues.first;
        throw RenderExecutionException(
          issue?.code.id ??
              ExportMultiInputBakeIssueCode.probeFailed.id,
          issue?.message ??
              'multi-input finisher-bake preflight rejected',
        );
      }
    }

    final sourceHasVideo = request.inputs.any((clip) => clip.hasVideo);
    final sourceHasAudio = request.inputs.any((clip) => clip.hasAudio);
    // Audio bake requires a real audio track; never pretend [aout] mapped.
    if (bakePlan.appliedAudioFilterComplex.isNotEmpty && !sourceHasAudio) {
      await _cleanupStage(stage);
      throw const RenderExecutionException(
        'EXPORT_BAKE_AUDIO_TRACK_MISSING',
        'export bake audio graph requires an audio track on the source; '
        'refusing to map [aout] without one',
      );
    }

    final args = <String>['-y', '-nostdin', '-hide_banner'];
    File? listFile;
    if (request.inputs.length == 1) {
      final clip = request.inputs.single;
      args.addAll([
        '-ss',
        (clip.sourceInUs / 1e6).toStringAsFixed(6),
        '-t',
        (clip.durationUs / 1e6).toStringAsFixed(6),
        '-i',
        clip.path,
      ]);
    } else {
      // Concat demuxer for ordered clips (deterministic; not a full filtergraph compiler).
      listFile = File('$outputDirectory/concat-${request.jobId}.txt');
      final buffer = StringBuffer();
      for (final clip in request.inputs) {
        final startSec = (clip.sourceInUs / 1e6).toStringAsFixed(6);
        final outSec = (clip.sourceInUs / 1e6 + clip.durationUs / 1e6)
            .toStringAsFixed(6);
        buffer.writeln("file '${clip.path.replaceAll("'", r"'\''")}'");
        buffer.writeln('inpoint $startSec');
        buffer.writeln('outpoint $outSec');
      }
      await listFile.writeAsString(buffer.toString());
      args.addAll(['-f', 'concat', '-safe', '0', '-i', listFile.path]);
    }

    final mapCoverageNotes = <String>[
      ...bakePlan.coverageNotes,
    ];
    // Empty bake => no -filter_complex (bit-compatible with pre-37 encode).
    if (!bakePlan.isNoOp) {
      args.addAll(bakePlan.filterComplexArgv);
      args.addAll(
        _exportBakeMapArgs(
          bakePlan,
          request.preset,
          sourceHasVideo: sourceHasVideo,
          sourceHasAudio: sourceHasAudio,
          coverageNotes: mapCoverageNotes,
        ),
      );
    }

    args.addAll([
      ..._codecArgs(request.preset, webm),
      '-progress',
      'pipe:1',
      stage.path,
    ]);

    // Request carried bake but argv would encode without hanging the
    // graph / terminal maps ⇒ fail closed (never mark success later).
    try {
      _assertExportBakeArgvHonesty(
        bakePlan: bakePlan,
        args: args,
        preset: request.preset,
      );
    } on RenderExecutionException {
      await _cleanupStage(stage);
      rethrow;
    }

    Process process;
    try {
      process = await Process.start(ffmpeg, args);
    } on ProcessException {
      await _cleanupStage(stage);
      throw const RenderExecutionException('FFMPEG_UNAVAILABLE');
    }
    _running[request.jobId] = process;

    final stderrBuf = StringBuffer();
    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(stderrBuf.write);

    final totalUs = request.inputs.fold<int>(0, (sum, c) => sum + c.durationUs);
    final progressLines = <String>[];
    try {
      await for (final line
          in process.stdout
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        progressLines.add(line);
        if (request.isCancelled?.call() == true) {
          process.kill(ProcessSignal.sigkill);
          throw const RenderExecutionException('RENDER_CANCELLED');
        }
        if (line.startsWith('out_time_us=')) {
          final us = int.tryParse(line.substring('out_time_us='.length)) ?? 0;
          if (totalUs > 0) {
            request.onProgress?.call((us / totalUs).clamp(0.0, 0.99));
          }
        } else if (line == 'progress=end') {
          request.onProgress?.call(1);
        }
      }
      final code = await process.exitCode;
      if (request.isCancelled?.call() == true) {
        await _cleanupStage(stage);
        throw const RenderExecutionException('RENDER_CANCELLED');
      }
      if (code != 0) {
        final excerpt = _stderrExcerpt(stderrBuf.toString());
        await _cleanupStage(stage);
        throw RenderExecutionException(
          'FFMPEG_ENCODE_FAILED',
          'exit=$code $excerpt',
        );
      }
      if (!await stage.exists() || await stage.length() == 0) {
        await _cleanupStage(stage);
        throw const RenderExecutionException(
          'FFMPEG_OUTPUT_EMPTY',
          '编码器未写出非空文件',
        );
      }
      if (await output.exists()) await output.delete();
      await stage.rename(output.path);
      final probe = await _probeDurationUs(output.path);
      request.onProgress?.call(1);
      final bakeNote = _exportBakeEncoderNote(
        bakePlan: bakePlan,
        coverageNotes: mapCoverageNotes,
      );
      return RenderExecutionResult(
        outputPath: output.path,
        cacheHit: false,
        durationUs: probe,
        encoderNote:
            '${webm?.note ?? 'ffmpeg ${request.preset.id.name}'}$bakeNote',
        bytes: await output.length(),
      );
    } on RenderExecutionException {
      await _cleanupStage(stage);
      rethrow;
    } finally {
      _running.remove(request.jobId);
      final pending = listFile;
      if (pending != null && await pending.exists()) {
        try {
          await pending.delete();
        } catch (_) {}
      }
    }
  }

  /// Build `-map` argv for a validated non-empty export bake plan.
  ///
  /// Increment 37.04: terminals are only `[vout]` / `[aout]`. Never invent
  /// maps for intermediate pads such as `ap_out` / `dn_out`. Coverage notes
  /// are appended for audioOnly ignore, dual/single maps, and missing audio.
  List<String> _exportBakeMapArgs(
    ExportBakeApplyPlan plan,
    ExportPreset preset, {
    required bool sourceHasVideo,
    required bool sourceHasAudio,
    required List<String> coverageNotes,
  }) {
    final hasVideo = plan.appliedVideoFilterComplex.isNotEmpty;
    final hasAudio = plan.appliedAudioFilterComplex.isNotEmpty;
    if (!hasVideo && !hasAudio) {
      return const <String>[];
    }

    final args = <String>[];
    if (preset.isAudioOnly) {
      // Valid video bake was already ignored by ExportBakeApplyPlanner with
      // audioOnlyIgnoredVideoFilterComplex; illegal video still fails earlier.
      if (hasAudio) {
        args.addAll(const <String>['-map', '[aout]']);
        coverageNotes.add('mappedAudioTerminalAout');
      }
      return args;
    }

    if (hasVideo) {
      args.addAll(const <String>['-map', '[vout]']);
      coverageNotes.add('mappedVideoTerminalVout');
    } else if (sourceHasVideo) {
      args.addAll(const <String>['-map', '0:v:0?']);
      coverageNotes.add('mappedPassthroughVideo');
    }

    if (hasAudio) {
      args.addAll(const <String>['-map', '[aout]']);
      coverageNotes.add('mappedAudioTerminalAout');
    } else if (sourceHasAudio) {
      args.addAll(const <String>['-map', '0:a:0?']);
      coverageNotes.add('mappedPassthroughAudio');
    } else {
      // Video-only bake on a video-only source: do not pretend audio mapped.
      coverageNotes.add('sourceMissingAudioTrack');
    }
    return args;
  }

  /// Observable bake + coverage fragment for [RenderExecutionResult.encoderNote].
  String _exportBakeEncoderNote({
    required ExportBakeApplyPlan bakePlan,
    required List<String> coverageNotes,
  }) {
    if (bakePlan.isNoOp) {
      return '';
    }
    if (coverageNotes.isEmpty) {
      return ' +exportBake';
    }
    return ' +exportBake coverage=${coverageNotes.join(',')}';
  }

  /// Fail closed when a non-no-op bake plan would encode without hanging
  /// `-filter_complex` and the required terminal `-map` args.
  void _assertExportBakeArgvHonesty({
    required ExportBakeApplyPlan bakePlan,
    required List<String> args,
    required ExportPreset preset,
  }) {
    if (bakePlan.isNoOp) {
      return;
    }
    if (!_argvHasFlag(args, '-filter_complex')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'non-empty export bake plan must hang -filter_complex before encode',
      );
    }
    final hasVideo = bakePlan.appliedVideoFilterComplex.isNotEmpty;
    final hasAudio = bakePlan.appliedAudioFilterComplex.isNotEmpty;
    if (hasVideo && !_argvMapsPad(args, '[vout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'video bake requires -map [vout]; refusing dishonest encode',
      );
    }
    if (hasAudio && !_argvMapsPad(args, '[aout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'audio bake requires -map [aout]; refusing dishonest encode',
      );
    }
    // Never treat intermediate pads as honest terminals.
    if (_argvMapsPad(args, '[ap_out]') || _argvMapsPad(args, '[dn_out]')) {
      throw const RenderExecutionException(
        'insufficientExportBakeSpec',
        'refusing to map intermediate ap_out/dn_out pads; terminal must be [aout]',
      );
    }
    if (preset.isAudioOnly && _argvMapsPad(args, '[vout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'audioOnly preset must not map [vout] after video ignore',
      );
    }
  }

  /// Honesty check for [executePlan] argv: if a filter_complex defines
  /// `[vout]` / `[aout]`, the argv must already `-map` them. Do not rewrite
  /// argv to invent a dishonest map (e.g. ap_out+dn_out as aout).
  void _assertTimelineArgvMapHonesty(List<String> args) {
    final filterComplex = _argvFlagValue(args, '-filter_complex');
    if (filterComplex == null || filterComplex.isEmpty) {
      return;
    }
    final hasVout = filterComplex.contains('[vout]');
    final hasAout = filterComplex.contains('[aout]');
    final hasApOut = filterComplex.contains('[ap_out]');
    final hasDnOut = filterComplex.contains('[dn_out]');
    if (hasApOut && hasDnOut && !hasAout) {
      throw const RenderExecutionException(
        'insufficientExportBakeSpec',
        'filter_complex leaves ap_out+dn_out without [aout]; '
        'refusing dishonest map',
      );
    }
    if (hasVout && !_argvMapsPad(args, '[vout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'filter_complex defines [vout] but argv lacks -map [vout]',
      );
    }
    if (hasAout && !_argvMapsPad(args, '[aout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'filter_complex defines [aout] but argv lacks -map [aout]',
      );
    }
  }

  bool _argvHasFlag(List<String> args, String flag) {
    for (var i = 0; i < args.length; i++) {
      if (args[i] == flag) {
        return true;
      }
    }
    return false;
  }

  String? _argvFlagValue(List<String> args, String flag) {
    for (var i = 0; i < args.length - 1; i++) {
      if (args[i] == flag) {
        return args[i + 1];
      }
    }
    return null;
  }

  bool _argvMapsPad(List<String> args, String pad) {
    for (var i = 0; i < args.length - 1; i++) {
      if (args[i] == '-map' && args[i + 1] == pad) {
        return true;
      }
    }
    return false;
  }


  /// Probe one concat input for Phase 38 multi-input bake preflight.
  Future<ExportMultiInputStreamFacts> _probeExportMultiInputFacts(
    RenderInputClip clip, {
    required bool requireAudioParams,
  }) async {
    final file = File(clip.path);
    if (!await file.exists() || await file.length() == 0) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'multi-input bake probe: missing or empty input ${clip.path}',
      );
    }
    late final Map<String, dynamic> doc;
    try {
      final result = await Process.run(ffprobe, [
        '-v',
        'error',
        '-show_streams',
        '-of',
        'json',
        clip.path,
      ]);
      if (result.exitCode != 0) {
        throw RenderExecutionException(
          ExportMultiInputBakeIssueCode.probeFailed.id,
          'ffprobe failed for ${clip.path}: exit=${result.exitCode}',
        );
      }
      doc = jsonDecode('${result.stdout}') as Map<String, dynamic>;
    } on ProcessException catch (e) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'ffprobe unavailable for ${clip.path}: $e',
      );
    } on FormatException catch (e) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'ffprobe JSON invalid for ${clip.path}: $e',
      );
    }
    final streams = (doc['streams'] as List?) ?? const <dynamic>[];
    Map<String, dynamic>? video;
    Map<String, dynamic>? audio;
    for (final raw in streams) {
      if (raw is! Map) continue;
      final s = Map<String, dynamic>.from(raw);
      final type = '${s['codec_type']}';
      if (type == 'video' && video == null) video = s;
      if (type == 'audio' && audio == null) audio = s;
    }
    if (clip.hasVideo && video == null) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'declared hasVideo but no video stream in ${clip.path}',
      );
    }
    if ((clip.hasAudio || requireAudioParams) && audio == null) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'audio params required but no audio stream in ${clip.path}',
      );
    }
    int? width;
    int? height;
    String? pixFmt;
    if (video != null) {
      width = int.tryParse('${video['width']}');
      height = int.tryParse('${video['height']}');
      final pf = '${video['pix_fmt']}'.trim();
      pixFmt = pf.isEmpty ? null : pf;
    }
    int? sampleRate;
    int? channels;
    if (audio != null) {
      sampleRate = int.tryParse('${audio['sample_rate']}');
      channels = int.tryParse('${audio['channels']}');
    }
    return ExportMultiInputStreamFacts(
      hasVideo: clip.hasVideo,
      hasAudio: clip.hasAudio,
      width: width,
      height: height,
      pixFmt: pixFmt,
      sampleRate: sampleRate,
      channels: channels,
      path: clip.path,
    );
  }

  Future<int> _probeDurationUs(String path) async {
    try {
      final result = await Process.run(ffprobe, [
        '-v',
        'error',
        '-show_entries',
        'format=duration',
        '-of',
        'default=noprint_wrappers=1:nokey=1',
        path,
      ]);
      if (result.exitCode != 0) return 0;
      final seconds = double.tryParse('${result.stdout}'.trim()) ?? 0;
      return (seconds * 1e6).round();
    } on ProcessException {
      return 0;
    }
  }

  /// Execute a compiled [TimelineFiltergraphPlan] with optional [SmartRenderCache].
  /// On failure/cancel: capture stderr excerpt and delete unfinished stage output.
  Future<FiltergraphExecutionResult> executePlan({
    required String jobId,
    required TimelineFiltergraphPlan plan,
    SmartRenderCache? cache,
    InterchangeRange? range,
    void Function(double progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    await Directory(outputDirectory).create(recursive: true);
    final fingerprint = CacheFingerprint.compute(
      sourceContentHash: plan.fingerprintCanonicalJson,
      parameters: {
        'kind': 'timeline-filtergraph-v1',
        'output': plan.outputPath,
      },
    );
    final estimated = plan.estimatedDurationUs <= 0
        ? 1
        : plan.estimatedDurationUs;
    final span =
        range ??
        InterchangeRange(
          start: InterchangeTime.zero,
          end: InterchangeTime.rational(estimated, 1000000),
        );
    if (cache != null) {
      final lookup = cache.query(fingerprint: fingerprint, range: span);
      if (lookup.isFullHit &&
          lookup.hits.isNotEmpty &&
          lookup.hits.first.payloadRef != null) {
        final ref = lookup.hits.first.payloadRef!;
        if (await _existsNonEmpty(ref)) {
          onProgress?.call(1);
          return FiltergraphExecutionResult(
            result: RenderExecutionResult(
              outputPath: ref,
              cacheHit: true,
              durationUs: plan.estimatedDurationUs,
              encoderNote: 'SmartRenderCache hit for filtergraph',
              bytes: await File(ref).length(),
            ),
            coverage: plan.coverage,
          );
        }
      }
    }

    final inputPaths = <String>[];
    for (var i = 0; i < plan.argv.length; i++) {
      if (plan.argv[i] == '-i' && i + 1 < plan.argv.length) {
        inputPaths.add(plan.argv[i + 1]);
      }
    }
    for (final clip in inputPaths) {
      final file = File(clip);
      if (!await file.exists() || await file.length() == 0) {
        throw RenderExecutionException('RENDER_INPUT_MISSING', clip);
      }
    }

    final output = File(plan.outputPath);
    await output.parent.create(recursive: true);
    final container = plan.outputPath.contains('.')
        ? plan.outputPath.split('.').last
        : 'mp4';
    final stage = File(
      '${output.parent.path}/$jobId.filtergraph.stage.$container',
    );
    if (await stage.exists()) {
      await stage.delete();
    }

    final args = <String>[
      for (final arg in plan.argv)
        if (arg == plan.outputPath) stage.path else arg,
    ];
    if (!args.contains('-progress')) {
      final outIndex = args.indexOf(stage.path);
      args.insertAll(outIndex < 0 ? args.length : outIndex, [
        '-progress',
        'pipe:1',
      ]);
    }

    try {
      _assertTimelineArgvMapHonesty(args);
    } on RenderExecutionException {
      await _cleanupStage(stage);
      rethrow;
    }

    late Process process;
    try {
      process = await Process.start(ffmpeg, args);
    } on ProcessException {
      throw const RenderExecutionException('FFMPEG_UNAVAILABLE');
    }
    _running[jobId] = process;
    final stderrBuf = StringBuffer();
    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(stderrBuf.write);

    String? cleaned;
    try {
      await for (final line
          in process.stdout
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        if (isCancelled?.call() == true) {
          process.kill(ProcessSignal.sigkill);
          throw const RenderExecutionException('RENDER_CANCELLED');
        }
        if (line.startsWith('out_time_us=')) {
          final us = int.tryParse(line.substring('out_time_us='.length)) ?? 0;
          if (plan.estimatedDurationUs > 0) {
            onProgress?.call((us / plan.estimatedDurationUs).clamp(0.0, 0.99));
          }
        } else if (line == 'progress=end') {
          onProgress?.call(1);
        }
      }
      final code = await process.exitCode;
      final excerpt = _stderrExcerpt(stderrBuf.toString());
      if (isCancelled?.call() == true) {
        cleaned = await _cleanupStage(stage);
        throw RenderExecutionException('RENDER_CANCELLED', excerpt);
      }
      if (code != 0) {
        cleaned = await _cleanupStage(stage);
        throw RenderExecutionException(
          'FFMPEG_ENCODE_FAILED',
          'exit=$code $excerpt',
        );
      }
      if (!await stage.exists() || await stage.length() == 0) {
        cleaned = await _cleanupStage(stage);
        throw RenderExecutionException('FFMPEG_OUTPUT_EMPTY', excerpt);
      }
      if (await output.exists()) {
        await output.delete();
      }
      await stage.rename(output.path);
      final probe = await _probeDurationUs(output.path);
      onProgress?.call(1);
      final result = RenderExecutionResult(
        outputPath: output.path,
        cacheHit: false,
        durationUs: probe,
        encoderNote: 'filtergraph ${plan.coverage.compiledOperators.join(",")}',
        bytes: await output.length(),
      );
      cache?.put(
        fingerprint: fingerprint,
        range: span,
        payloadRef: result.outputPath,
      );
      return FiltergraphExecutionResult(
        result: result,
        coverage: plan.coverage,
      );
    } on RenderExecutionException catch (e) {
      cleaned ??= await _cleanupStage(stage);
      final parts = <String>[
        if (e.detail != null && e.detail!.isNotEmpty) e.detail!,
        'cleaned=${cleaned ?? "none"}',
      ];
      throw RenderExecutionException(e.code, parts.join(' | '));
    } finally {
      _running.remove(jobId);
      // Belt-and-suspenders: never leave unfinished stage files behind.
      await _cleanupStage(stage);
    }
  }

  String _stderrExcerpt(String raw, {int maxChars = 4000}) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxChars) {
      return trimmed;
    }
    return trimmed.substring(trimmed.length - maxChars);
  }

  Future<String?> _cleanupStage(File stage) async {
    try {
      if (await stage.exists()) {
        await stage.delete();
        return stage.path;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> cancel(String jobId) async {
    final process = _running.remove(jobId);
    process?.kill(ProcessSignal.sigkill);
  }
}

/// Local encode result for compiled filtergraphs (keeps interchange result intact).
final class FiltergraphExecutionResult {
  const FiltergraphExecutionResult({
    required this.result,
    required this.coverage,
    this.stderrExcerpt,
    this.cleanedStagePath,
  });

  final RenderExecutionResult result;
  final FiltergraphCoverageReport coverage;
  final String? stderrExcerpt;
  final String? cleanedStagePath;
}

final class _EncoderChoice {
  const _EncoderChoice({
    required this.video,
    required this.audio,
    required this.note,
  });
  final String video;
  final String audio;
  final String note;
}


/// Desktop/IO helper that copies imported media and auxiliary project assets
/// (captions, fonts, LUTs, masks) into the draft's `projectRoot` using
/// streaming IO so drafts never depend on host-specific external absolute paths.
final class ProjectSandboxMediaStore {
  ProjectSandboxMediaStore({required this.projectRoot});

  final String projectRoot;

  static const Set<String> _allowedDirs = <String>{
    'assets',
    'originals',
    'fonts',
    'proxies',
    'thumbnails',
    'captions',
    'renders',
  };

  /// Streams [entry.source.uri] into `projectRoot/originals/<sourceHash><ext>`
  /// and returns an updated [MediaBinEntry] pointing to the sandboxed file.
  Future<MediaBinEntry> importMediaEntry(MediaBinEntry entry) async {
    final sourceFile = File(entry.source.uri);
    if (!await sourceFile.exists()) {
      throw MediaCacheException('MEDIA_SOURCE_MISSING: ${entry.source.uri}');
    }
    final ext = _safeExtension(entry.source.uri);
    final relPath = 'originals/${entry.source.sourceHash}$ext';
    final targetPath = await _streamCopyIfNeeded(sourceFile, relPath);
    return entry.copyWith(
      source: MediaCacheSource(
        assetId: entry.source.assetId,
        sourceHash: entry.source.sourceHash,
        uri: targetPath,
        durationUs: entry.source.durationUs,
        sampleRate: entry.source.sampleRate,
        channels: entry.source.channels,
      ),
      offline: false,
    );
  }

  /// Streams an auxiliary file (e.g. SRT/VTT/ASS caption sidecar or TTF/OTF
  /// font) into `projectRoot/<directory>/<sha256><ext>` and returns its
  /// relative POSIX path.
  Future<String> importAuxiliaryFile(
    String sourcePath, {
    required String directory,
  }) async {
    if (!_allowedDirs.contains(directory)) {
      throw MediaCacheException('ASSET_DIRECTORY_INVALID: $directory');
    }
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw MediaCacheException('ASSET_SOURCE_MISSING: $sourcePath');
    }
    final hash = (await sha256.bind(sourceFile.openRead()).first).toString();
    final ext = _safeExtension(sourcePath);
    final relPath = '$directory/$hash$ext';
    await _streamCopyIfNeeded(sourceFile, relPath);
    return relPath;
  }

  /// Searches `projectRoot/<directory>` for a file whose basename starts with
  /// [hash] and returns its relative POSIX path, or `null` if not found.
  String? findRelativeByHash(String hash, String directory) {
    if (hash.isEmpty || !_allowedDirs.contains(directory)) return null;
    final dir = Directory('$projectRoot/$directory');
    if (!dir.existsSync()) return null;
    for (final entity in dir.listSync(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name.startsWith(hash)) {
        return '$directory/$name';
      }
    }
    return null;
  }

  Future<String> _streamCopyIfNeeded(File source, String relativePath) async {
    final target = File('$projectRoot/$relativePath');
    await target.parent.create(recursive: true);
    if (source.absolute.path == target.absolute.path) {
      return target.path;
    }
    if (await target.exists() && await target.length() == await source.length()) {
      return target.path;
    }
    final stage = File('${target.path}.staging.${DateTime.now().microsecondsSinceEpoch}');
    final sink = stage.openWrite();
    try {
      await sink.addStream(source.openRead());
      await sink.flush();
      await sink.close();
      await stage.rename(target.path);
    } catch (_) {
      await sink.close();
      if (await stage.exists()) {
        await stage.delete();
      }
      rethrow;
    }
    return target.path;
  }

  static String _safeExtension(String path) {
    final slash = path.lastIndexOf('/');
    final back = path.lastIndexOf(r'\');
    final sep = slash > back ? slash : back;
    final name = sep >= 0 ? path.substring(sep + 1) : path;
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    final ext = name.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{1,12}$').hasMatch(ext) ? ext : '';
  }
}
