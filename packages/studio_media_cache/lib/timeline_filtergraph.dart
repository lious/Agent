/// Deterministic timeline → FFmpeg filter_complex compiler.
/// Web-safe: this library does not import dart:io.
library;

import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart'
    show
        exportBakeApplyAudioTerminalPad,
        exportBakeApplyEmitsBareApad,
        exportBakeApplyEndsAtTerminal,
        exportBakeApplyHasUnparseablePads,
        exportBakeApplyNormalizeFilterComplex,
        exportBakeApplyVideoTerminalPad;

/// One timeline contribution with optional constant-rate retiming and audio gain.
final class TimelineClipSpec {
  const TimelineClipSpec({
    required this.id,
    required this.path,
    required this.durationUs,
    this.sourceInUs = 0,
    this.rate = 1,
    this.gainDb = 0,
    this.fadeInUs = 0,
    this.fadeOutUs = 0,
    this.lutPath,
    this.eqBrightness,
    this.eqContrast,
    this.hasVideo = true,
    this.hasAudio = true,
  });

  final String id;
  final String path;
  final int sourceInUs;
  final int durationUs;
  final double rate;
  final double gainDb;
  final int fadeInUs;
  final int fadeOutUs;
  final String? lutPath;
  final double? eqBrightness;
  final double? eqContrast;
  final bool hasVideo;
  final bool hasAudio;

  Map<String, Object?> toJson() => {
    'id': id,
    'path': path,
    'sourceInUs': sourceInUs,
    'durationUs': durationUs,
    'rate': rate,
    'gainDb': gainDb,
    'fadeInUs': fadeInUs,
    'fadeOutUs': fadeOutUs,
    'lutPath': lutPath,
    'eqBrightness': eqBrightness,
    'eqContrast': eqContrast,
    'hasVideo': hasVideo,
    'hasAudio': hasAudio,
  };
}

enum TimelineTransitionKind { none, dissolve }

/// Transition between clip[i] and clip[i+1].
final class TimelineTransitionSpec {
  const TimelineTransitionSpec({
    this.kind = TimelineTransitionKind.dissolve,
    this.durationUs = 250000,
  });

  final TimelineTransitionKind kind;
  final int durationUs;

  Map<String, Object?> toJson() => {
    'kind': kind.name,
    'durationUs': durationUs,
  };
}

/// Optional operators that may be requested but are not yet compiled.
final class TimelineUnsupportedRequest {
  const TimelineUnsupportedRequest({
    this.speedCurve = false,
    this.nestedSequence = false,
    this.aiMask = false,
    this.motionTrackedEffect = false,
    this.multiCamSwitch = false,
  });

  final bool speedCurve;
  final bool nestedSequence;
  final bool aiMask;
  final bool motionTrackedEffect;
  final bool multiCamSwitch;

  Map<String, bool> toJson() => {
    'speedCurve': speedCurve,
    'nestedSequence': nestedSequence,
    'aiMask': aiMask,
    'motionTrackedEffect': motionTrackedEffect,
    'multiCamSwitch': multiCamSwitch,
  };

  List<String> get requested {
    return [
      if (speedCurve) 'speedCurve',
      if (nestedSequence) 'nestedSequence',
      if (aiMask) 'aiMask',
      if (motionTrackedEffect) 'motionTrackedEffect',
      if (multiCamSwitch) 'multiCamSwitch',
    ];
  }
}

final class TimelineFiltergraphRequest {
  const TimelineFiltergraphRequest({
    required this.clips,
    required this.outputPath,
    this.transitions = const [],
    this.subtitlePath,
    this.videoCodec = 'libx264',
    this.audioCodec = 'aac',
    this.container = 'mp4',
    this.videoBitrateKbps = 6000,
    this.audioBitrateKbps = 192,
    this.unsupported = const TimelineUnsupportedRequest(),
    this.includeLoudnorm = false,
    this.loudnormTargetLufs = -14,
    this.videoFilterComplex = '',
    this.audioFilterComplex = '',
  });

  final List<TimelineClipSpec> clips;
  final List<TimelineTransitionSpec> transitions;
  final String outputPath;
  final String? subtitlePath;
  final String videoCodec;
  final String audioCodec;
  final String container;
  final int videoBitrateKbps;
  final int audioBitrateKbps;
  final TimelineUnsupportedRequest unsupported;
  final bool includeLoudnorm;
  final double loudnormTargetLufs;

  /// Optional Phase 36 baked video `filter_complex` to splice after the
  /// timeline main graph. Empty (default) means no video bake splice.
  /// Non-empty graphs must already end at `[vout]`; this compiler only
  /// rewrites pads onto the timeline terminal and never invents a second
  /// set of exposure / colorhold / tpad semantics.
  final String videoFilterComplex;

  /// Optional Phase 36 baked audio `filter_complex` to splice after the
  /// timeline main graph. Empty (default) means no audio bake splice.
  /// Non-empty graphs must already end at `[aout]`.
  final String audioFilterComplex;
}

/// Honest coverage declaration — never implies unsupported ops were burned in.
final class FiltergraphCoverageReport {
  const FiltergraphCoverageReport({
    required this.compiledOperators,
    required this.unsupportedOperators,
    required this.notes,
  });

  final List<String> compiledOperators;
  final List<String> unsupportedOperators;
  final List<String> notes;

  Map<String, Object?> toJson() => {
    'compiledOperators': compiledOperators,
    'unsupportedOperators': unsupportedOperators,
    'notes': notes,
  };

  @override
  String toString() =>
      'compiled=${compiledOperators.join(",")} unsupported=${unsupportedOperators.join(",")}';
}

/// Deterministic compile result suitable for argv goldens and local encode.
final class TimelineFiltergraphPlan {
  const TimelineFiltergraphPlan({
    required this.argv,
    required this.filterComplex,
    required this.graphDescription,
    required this.fingerprintPayload,
    required this.coverage,
    required this.outputPath,
    required this.estimatedDurationUs,
  });

  final List<String> argv;
  final String filterComplex;
  final String graphDescription;
  final Map<String, Object?> fingerprintPayload;
  final FiltergraphCoverageReport coverage;
  final String outputPath;
  final int estimatedDurationUs;

  String get fingerprintCanonicalJson {
    final keys = fingerprintPayload.keys.toList()..sort();
    final ordered = {for (final k in keys) k: fingerprintPayload[k]};
    return jsonEncode(ordered);
  }
}

final class TimelineFiltergraphException implements Exception {
  const TimelineFiltergraphException(this.code, [this.detail]);
  final String code;
  final String? detail;
  @override
  String toString() => detail == null ? code : '$code: $detail';
}

/// Splits an arbitrary positive rate into FFmpeg-legal atempo factors ∈ [0.5, 2].
List<double> atempoChain(double rate) {
  if (!rate.isFinite || rate <= 0) {
    throw const TimelineFiltergraphException('INVALID_RATE');
  }
  final factors = <double>[];
  var remaining = rate;
  while (remaining > 2.0 + 1e-12) {
    factors.add(2.0);
    remaining /= 2.0;
  }
  while (remaining < 0.5 - 1e-12) {
    factors.add(0.5);
    remaining /= 0.5;
  }
  factors.add(double.parse(remaining.toStringAsFixed(6)));
  return factors;
}

String _sec(int us) => (us / 1e6).toStringAsFixed(6);

/// Validate a Phase 36 baked export graph for timeline splice.
///
/// Empty graphs are legal (no-op). Non-empty graphs must parse, must not
/// contain forbidden export tokens, and must end at [terminalPad]. Does
/// not clamp, reorder, or invent filter semantics.
void _validateExportBakeGraph({
  required String graph,
  required String stream,
  required String terminalPad,
}) {
  if (graph.isEmpty) {
    return;
  }
  if (exportBakeApplyHasUnparseablePads(graph)) {
    throw TimelineFiltergraphException(
      'insufficientExportBakeSpec',
      'Export bake $stream filter_complex has unparseable pad labels.',
    );
  }
  if (graph.contains('stop_mode=clone')) {
    throw const TimelineFiltergraphException(
      'invalidExportBakeSpec',
      'Export bake filter_complex contains stop_mode=clone.',
    );
  }
  if (graph.contains('loudnorm')) {
    throw const TimelineFiltergraphException(
      'invalidExportBakeSpec',
      'Export bake filter_complex contains loudnorm.',
    );
  }
  if (graph.contains('enable=')) {
    throw const TimelineFiltergraphException(
      'invalidExportBakeSpec',
      'Export bake filter_complex contains enable=.',
    );
  }
  if (exportBakeApplyEmitsBareApad(graph)) {
    throw const TimelineFiltergraphException(
      'invalidExportBakeSpec',
      'Export bake filter_complex contains a bare apad stage.',
    );
  }
  if (!exportBakeApplyEndsAtTerminal(graph, terminalPad)) {
    throw TimelineFiltergraphException(
      'insufficientExportBakeSpec',
      'Export bake $stream filter_complex must end at [$terminalPad].',
    );
  }
}

/// Rewrite a Phase 36 baked graph so its external `[0:v]` / `[0:a]`
/// entry becomes [sourcePad], every non-terminal intermediate pad is
/// uniquely renamed under [prefix], and the terminal pad is preserved.
///
/// Only bracket pad labels are rewritten. Filter bodies — including
/// colorhold `format=gbrp,…,format=yuv420p` sandwiches and Phase 36
/// domain order — stay intact. Never invents filter tokens.
String _rewriteBakeGraphPads({
  required String bakeGraph,
  required String sourcePad,
  required String terminalPad,
  required String streamSelector,
  required String prefix,
}) {
  final matches = RegExp(r'\[([^\]]+)\]').allMatches(bakeGraph).toList();
  if (matches.isEmpty) {
    throw TimelineFiltergraphException(
      'insufficientExportBakeSpec',
      'Export bake graph has no pad labels to splice onto [$sourcePad].',
    );
  }

  final rename = <String, String>{};
  var intermediateIndex = 0;
  for (final match in matches) {
    final name = match.group(1)!;
    if (rename.containsKey(name)) {
      continue;
    }
    if (name == terminalPad) {
      rename[name] = terminalPad;
    } else if (name == streamSelector) {
      rename[name] = sourcePad;
    } else {
      rename[name] = '$prefix$intermediateIndex';
      intermediateIndex += 1;
    }
  }

  if (!rename.containsKey(streamSelector)) {
    throw TimelineFiltergraphException(
      'insufficientExportBakeSpec',
      'Export bake graph missing [$streamSelector] entry pad.',
    );
  }

  final buffer = StringBuffer();
  var last = 0;
  for (final match in matches) {
    buffer.write(bakeGraph.substring(last, match.start));
    buffer.write('[${rename[match.group(1)!]}]');
    last = match.end;
  }
  buffer.write(bakeGraph.substring(last));
  return buffer.toString();
}

/// Pure Dart compiler. Paths are opaque strings (no filesystem access).
final class TimelineFiltergraphCompiler {
  const TimelineFiltergraphCompiler();

  TimelineFiltergraphPlan compile(TimelineFiltergraphRequest request) {
    if (request.clips.isEmpty) {
      throw const TimelineFiltergraphException('EMPTY_TIMELINE');
    }
    for (final clip in request.clips) {
      if (clip.durationUs <= 0 || !clip.rate.isFinite || clip.rate <= 0) {
        throw TimelineFiltergraphException('INVALID_CLIP', clip.id);
      }
    }
    if (request.transitions.length > request.clips.length - 1) {
      throw const TimelineFiltergraphException('TRANSITION_OVERFLOW');
    }

    final compiled = <String>{'trim', 'setpts', 'atrim', 'asetpts'};
    final notes = <String>[
      'Compiler emits deterministic argv/filter_complex only; it does not execute FFmpeg.',
      'Unsupported requested operators are listed explicitly and are not present in filter_complex.',
    ];
    final videoFilters = <String>[];
    final audioFilters = <String>[];
    final hasVideo = request.clips.any((c) => c.hasVideo);
    final hasAudio = request.clips.any((c) => c.hasAudio);

    // Per-clip trimmed/retimed labels.
    for (var i = 0; i < request.clips.length; i++) {
      final clip = request.clips[i];
      final start = _sec(clip.sourceInUs);
      final dur = _sec(clip.durationUs);
      if (clip.hasVideo && hasVideo) {
        final parts = <String>[
          'trim=start=$start:duration=$dur',
          'setpts=PTS-STARTPTS',
        ];
        if (clip.rate != 1.0) {
          parts.add('setpts=(PTS-STARTPTS)/${clip.rate}');
          compiled.add('setpts_rate');
        }
        // xfade requires a constant frame rate on every input pad.
        parts.add('fps=30');
        parts.add('format=yuv420p');
        compiled.add('fps');
        if (clip.lutPath != null && clip.lutPath!.isNotEmpty) {
          parts.add("lut3d=file='${_escape(clip.lutPath!)}'");
          compiled.add('lut3d');
        }
        if (clip.eqBrightness != null || clip.eqContrast != null) {
          final b = clip.eqBrightness ?? 0;
          final c = clip.eqContrast ?? 1;
          parts.add('eq=brightness=$b:contrast=$c');
          compiled.add('eq');
        }
        if (request.subtitlePath != null &&
            request.subtitlePath!.isNotEmpty &&
            i == request.clips.length - 1) {
          // Burn subtitles on the final video chain end instead.
        }
        videoFilters.add('[$i:v]${parts.join(",")}[v$i]');
      }
      if (clip.hasAudio && hasAudio) {
        final parts = <String>[
          'atrim=start=$start:duration=$dur',
          'asetpts=PTS-STARTPTS',
        ];
        if (clip.rate != 1.0) {
          for (final factor in atempoChain(clip.rate)) {
            parts.add('atempo=$factor');
          }
          compiled.add('atempo');
        }
        if (clip.gainDb != 0) {
          parts.add('volume=${clip.gainDb}dB');
          compiled.add('volume');
        }
        if (clip.fadeInUs > 0 || clip.fadeOutUs > 0) {
          final fade = <String>[];
          if (clip.fadeInUs > 0) {
            fade.add('afade=t=in:st=0:d=${_sec(clip.fadeInUs)}');
          }
          if (clip.fadeOutUs > 0) {
            final st = ((clip.durationUs / clip.rate) - clip.fadeOutUs) / 1e6;
            fade.add(
              'afade=t=out:st=${st.toStringAsFixed(6)}:d=${_sec(clip.fadeOutUs)}',
            );
          }
          parts.addAll(fade);
          compiled.add('afade');
        }
        audioFilters.add('[$i:a]${parts.join(",")}[a$i]');
      }
    }

    String? videoOut;
    String? audioOut;
    var estimatedUs = 0;

    if (hasVideo) {
      if (request.clips.length == 1) {
        videoOut = 'v0';
        estimatedUs =
            (request.clips.first.durationUs / request.clips.first.rate).round();
      } else {
        var current = 'v0';
        var timelineUs =
            (request.clips.first.durationUs / request.clips.first.rate).round();
        for (var i = 1; i < request.clips.length; i++) {
          final transition = i - 1 < request.transitions.length
              ? request.transitions[i - 1]
              : const TimelineTransitionSpec(kind: TimelineTransitionKind.none);
          final nextDur = (request.clips[i].durationUs / request.clips[i].rate)
              .round();
          final label = 'vx$i';
          if (transition.kind == TimelineTransitionKind.dissolve &&
              transition.durationUs > 0) {
            final fade = transition.durationUs;
            final offsetUs = timelineUs - fade;
            if (offsetUs <= 0) {
              throw TimelineFiltergraphException(
                'TRANSITION_TOO_LONG',
                'clip[$i]',
              );
            }
            videoFilters.add(
              '[$current][v$i]xfade=transition=fade:duration=${_sec(fade)}:offset=${_sec(offsetUs)}[$label]',
            );
            compiled.add('xfade');
            timelineUs = offsetUs + nextDur;
          } else {
            videoFilters.add('[$current][v$i]concat=n=2:v=1:a=0[$label]');
            compiled.add('concat');
            timelineUs += nextDur;
          }
          current = label;
        }
        videoOut = current;
        estimatedUs = timelineUs;
      }
      if (request.subtitlePath != null && request.subtitlePath!.isNotEmpty) {
        final burned = 'vsub';
        videoFilters.add(
          '[$videoOut]subtitles=${_escape(request.subtitlePath!)}[$burned]',
        );
        compiled.add('subtitles');
        videoOut = burned;
      }
    }

    if (hasAudio) {
      if (request.clips.length == 1) {
        audioOut = 'a0';
        estimatedUs = estimatedUs == 0
            ? (request.clips.first.durationUs / request.clips.first.rate)
                  .round()
            : estimatedUs;
      } else {
        var current = 'a0';
        var timelineUs =
            (request.clips.first.durationUs / request.clips.first.rate).round();
        for (var i = 1; i < request.clips.length; i++) {
          final transition = i - 1 < request.transitions.length
              ? request.transitions[i - 1]
              : const TimelineTransitionSpec(kind: TimelineTransitionKind.none);
          final nextDur = (request.clips[i].durationUs / request.clips[i].rate)
              .round();
          final label = 'ax$i';
          if (transition.kind == TimelineTransitionKind.dissolve &&
              transition.durationUs > 0) {
            final fade = transition.durationUs;
            audioFilters.add(
              '[$current][a$i]acrossfade=d=${_sec(fade)}[$label]',
            );
            compiled.add('acrossfade');
            timelineUs = timelineUs - fade + nextDur;
          } else {
            audioFilters.add('[$current][a$i]concat=n=2:v=0:a=1[$label]');
            compiled.add('concat');
            timelineUs += nextDur;
          }
          current = label;
        }
        audioOut = current;
        if (estimatedUs == 0) estimatedUs = timelineUs;
      }
      if (request.includeLoudnorm) {
        final loud = 'aloud';
        audioFilters.add(
          '[$audioOut]loudnorm=I=${request.loudnormTargetLufs}:TP=-1.5:LRA=11[$loud]',
        );
        compiled.add('loudnorm');
        audioOut = loud;
        notes.add(
          'loudnorm is attached as a filter parameter hook; two-pass measurement remains a later Increment.',
        );
      }
    }

    // Phase 37.03: optionally splice already-baked export graphs after
    // the timeline main graph. Empty bake = no-op (existing goldens /
    // argv unchanged). Illegal bake fails closed with contract codes.
    final bakeVideo = exportBakeApplyNormalizeFilterComplex(
      request.videoFilterComplex,
    );
    final bakeAudio = exportBakeApplyNormalizeFilterComplex(
      request.audioFilterComplex,
    );
    _validateExportBakeGraph(
      graph: bakeVideo,
      stream: 'video',
      terminalPad: exportBakeApplyVideoTerminalPad,
    );
    _validateExportBakeGraph(
      graph: bakeAudio,
      stream: 'audio',
      terminalPad: exportBakeApplyAudioTerminalPad,
    );

    if (bakeVideo.isNotEmpty) {
      if (videoOut == null) {
        throw const TimelineFiltergraphException(
          'insufficientExportBakeSpec',
          'Video bake graph supplied but timeline has no video terminal.',
        );
      }
      final rewritten = _rewriteBakeGraphPads(
        bakeGraph: bakeVideo,
        sourcePad: videoOut,
        terminalPad: exportBakeApplyVideoTerminalPad,
        streamSelector: '0:v',
        prefix: 'ebv',
      );
      videoFilters.addAll(
        rewritten.split(';').where((part) => part.isNotEmpty),
      );
      videoOut = exportBakeApplyVideoTerminalPad;
      compiled.add('export_bake_video');
      notes.add(
        'Spliced Phase 36 video bake filter_complex onto timeline '
        'terminal; pads rewritten to a single [vout].',
      );
    }

    if (bakeAudio.isNotEmpty) {
      if (audioOut == null) {
        throw const TimelineFiltergraphException(
          'insufficientExportBakeSpec',
          'Audio bake graph supplied but timeline has no audio terminal.',
        );
      }
      final rewritten = _rewriteBakeGraphPads(
        bakeGraph: bakeAudio,
        sourcePad: audioOut,
        terminalPad: exportBakeApplyAudioTerminalPad,
        streamSelector: '0:a',
        prefix: 'eba',
      );
      audioFilters.addAll(
        rewritten.split(';').where((part) => part.isNotEmpty),
      );
      audioOut = exportBakeApplyAudioTerminalPad;
      compiled.add('export_bake_audio');
      notes.add(
        'Spliced Phase 36 audio bake filter_complex onto timeline '
        'terminal; pads rewritten to a single [aout].',
      );
    }

    final filterComplex = [...videoFilters, ...audioFilters].join(';');
    final maps = <String>[];
    if (videoOut != null) {
      maps.addAll(['-map', '[$videoOut]']);
    }
    if (audioOut != null) {
      maps.addAll(['-map', '[$audioOut]']);
    }

    final argv = <String>[
      '-y',
      '-nostdin',
      '-hide_banner',
      for (final clip in request.clips) ...['-i', clip.path],
      if (filterComplex.isNotEmpty) ...['-filter_complex', filterComplex],
      ...maps,
      if (videoOut != null) ...[
        '-c:v',
        request.videoCodec,
        '-b:v',
        '${request.videoBitrateKbps}k',
        if (request.videoCodec == 'libx264') ...['-pix_fmt', 'yuv420p'],
      ],
      if (audioOut != null) ...[
        '-c:a',
        request.audioCodec,
        '-b:a',
        '${request.audioBitrateKbps}k',
      ],
      if (videoOut == null) '-vn',
      if (audioOut == null) '-an',
      '-progress',
      'pipe:1',
      request.outputPath,
    ];

    final unsupported = request.unsupported.requested;
    final graphDescription = StringBuffer()
      ..writeln('inputs=${request.clips.length}')
      ..writeln('filter_complex=$filterComplex')
      ..writeln('videoOut=${videoOut ?? "none"} audioOut=${audioOut ?? "none"}')
      ..writeln('estimatedDurationUs=$estimatedUs')
      ..writeln('unsupported=${unsupported.join(",")}');

    final fingerprintPayload = <String, Object?>{
      'version': 1,
      'clips': [for (final c in request.clips) c.toJson()],
      'transitions': [for (final t in request.transitions) t.toJson()],
      'subtitlePath': request.subtitlePath,
      'videoCodec': request.videoCodec,
      'audioCodec': request.audioCodec,
      'container': request.container,
      'videoBitrateKbps': request.videoBitrateKbps,
      'audioBitrateKbps': request.audioBitrateKbps,
      'includeLoudnorm': request.includeLoudnorm,
      'loudnormTargetLufs': request.loudnormTargetLufs,
      'videoFilterComplex': bakeVideo,
      'audioFilterComplex': bakeAudio,
      'filterComplex': filterComplex,
      'unsupported': request.unsupported.toJson(),
    };

    return TimelineFiltergraphPlan(
      argv: List.unmodifiable(argv),
      filterComplex: filterComplex,
      graphDescription: graphDescription.toString(),
      fingerprintPayload: Map.unmodifiable(fingerprintPayload),
      coverage: FiltergraphCoverageReport(
        compiledOperators: (compiled.toList()..sort()),
        unsupportedOperators: unsupported,
        notes: notes,
      ),
      outputPath: request.outputPath,
      estimatedDurationUs: estimatedUs,
    );
  }

  static String _escape(String path) => path
      .replaceAll(r'\', r'\\')
      .replaceAll(':', r'\:')
      .replaceAll("'", r"\'");
}
