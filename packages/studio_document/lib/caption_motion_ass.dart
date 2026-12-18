/// Animated ASS sidecar export for `studio.caption_motion.v2`.
///
/// Pure Dart, Web-safe: zero `dart:io`.
/// Keeps static [CaptionFormats.export] untouched. Never burns subtitles into
/// MP4 or preview frames; S4 compositor remains the sole frame renderer.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'studio_document.dart';

/// Warning prefix emitted when a motion preset cannot be losslessly mapped to
/// the supported safe ASS override tag subset.
const String kAssMotionDegradedPrefix = 'ASS_MOTION_DEGRADED:';

String _escapeAssText(String raw) => raw
    .replaceAll(r'\', r'\\')
    .replaceAll('{', r'\{')
    .replaceAll('}', r'\}')
    .replaceAll('\n', r'\N')
    .replaceAll('\u00a0', r'\h');

String _assClock(BigInt cs) {
  if (cs > BigInt.from(3599999999999)) {
    throw const StudioException('SUBTITLE_TIMECODE_RANGE');
  }
  final t = cs.toInt(),
      h = t ~/ 360000,
      m = t ~/ 6000 % 60,
      s = t ~/ 100 % 60,
      f = t % 100;
  return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.${f.toString().padLeft(2, '0')}';
}

(int, int) _slideOffset(String? direction, int dx, int dy) => switch (direction) {
      'left' => (-dx, 0),
      'right' => (dx, 0),
      'up' => (0, -dy),
      'down' => (0, dy),
      _ => (-dx, 0),
    };

/// Export project captions to an ASS sidecar with safe motion override tags
/// (`\fad`, `\move`, `\fscx`/`\fscy`/`\t`) and explicit degradation warnings.
///
/// Sidecar export preserves all project captions regardless of track mute state
/// (never filters with `visibleOnly: true`), enforces [AssFontLayoutPolicy] and
/// [CaptionStore] overlap/timecode checks, and never claims lossless roundtrip
/// or cross-player pixel equivalence.
CaptionExport exportAnimatedAss(
  ProjectDocument project, {
  required AssFontLayoutPolicy? fontPolicy,
}) {
  if (fontPolicy == null) {
    throw const StudioException('ASS_EXPORT_FONT_POLICY_REQUIRED');
  }
  final docJson = project.toJson();
  final cues = (docJson['captions'] as List)
      .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
      .toList();
  final store = CaptionStore(cues);
  final resolved = fontPolicy.resolve(
    texts: [for (final c in store.cues) c.text],
  );
  final motionDoc = readProjectCaptionMotion(docJson);
  final warnings = <String>{...resolved.warnings};

  final cueIds = {for (final c in store.cues) c.id};
  for (final motionCueId in motionDoc.byCaptionId.keys) {
    if (!cueIds.contains(motionCueId)) {
      warnings.add('$kCaptionMotionOrphanPrefix$motionCueId');
    }
  }

  final out = StringBuffer()
    ..writeln('[Script Info]')
    ..writeln('ScriptType: v4.00+')
    ..writeln('PlayResX: ${fontPolicy.playResX}')
    ..writeln('PlayResY: ${fontPolicy.playResY}')
    ..writeln('WrapStyle: 0')
    ..writeln('ScaledBorderAndShadow: yes');
  if (resolved.substituted) {
    final coverage = resolved.warnings.any(
      (w) => w.startsWith('ASS_FONT_COVERAGE_SUBSTITUTED:'),
    );
    out.writeln(
      coverage
          ? '; Font policy: requested ${resolved.requestedFontFamily} does not declare coverage of the sidecar text; wrote ${resolved.usedFontFamily}; layout may change. This is not the original font, not a rendered preview, and not deterministic shaping.'
          : '; Font policy: requested ${resolved.requestedFontFamily} is unavailable; wrote ${resolved.usedFontFamily}; layout may change. This is not the original font and is not a rendered preview.',
    );
  }
  out
    ..writeln()
    ..writeln('[V4+ Styles]')
    ..writeln(
      'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding',
    )
    ..writeln(
      'Style: ${fontPolicy.styleName},${resolved.usedFontFamily},${fontPolicy.fontSize},&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,${fontPolicy.marginL},${fontPolicy.marginR},${fontPolicy.marginV},1',
    )
    ..writeln()
    ..writeln('[Events]')
    ..writeln(
      'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text',
    );

  final cx = fontPolicy.playResX ~/ 2;
  final rawCy = fontPolicy.playResY - fontPolicy.marginV;
  final cy = rawCy < 0 ? 0 : rawCy;
  final dx = fontPolicy.playResX ~/ 5;
  final dy = fontPolicy.playResY ~/ 8;

  for (final c in store.cues) {
    final startCs = sampleIndex(c.range.start, 100, Rounding.tiesToEven),
        endCs = sampleIndex(c.range.end, 100, Rounding.tiesToEven);
    if (endCs <= startCs) {
      throw const StudioException('SUBTITLE_TIME_QUANTIZATION');
    }
    final escaped = _escapeAssText(c.text);
    final spec = motionDoc.byCaptionId[c.id];
    if (spec == null ||
        (spec.enter.preset == 'none' &&
            spec.exit.preset == 'none' &&
            spec.loop.preset == 'none' &&
            spec.wordHighlight.mode == 'none')) {
      out.writeln(
        'Dialogue: 0,${_assClock(startCs)},${_assClock(endCs)},${fontPolicy.styleName},,0,0,0,,$escaped',
      );
      continue;
    }

    final durationMs = (endCs - startCs).toInt() * 10;
    final timing = resolveCaptionMotionTiming(spec, durationMs);
    if (timing.scaled) {
      warnings.add(kCaptionMotionDurationScaled);
    }

    final tags = <String>[];

    // Fade (\fad)
    final fadeInMs = spec.enter.preset == 'fadeIn' ? timing.enterMs : 0;
    final fadeOutMs = spec.exit.preset == 'fadeOut' ? timing.exitMs : 0;
    if (fadeInMs > 0 || fadeOutMs > 0) {
      tags.add(r'\fad(' '$fadeInMs,$fadeOutMs)');
    }

    // Slide (\move): single ASS \move cannot carry two independent trajectories.
    final hasSlideIn = spec.enter.preset == 'slideIn' && timing.enterMs > 0;
    final hasSlideOut = spec.exit.preset == 'slideOut' && timing.exitMs > 0;
    if (hasSlideIn && hasSlideOut) {
      final (ox, oy) = _slideOffset(spec.enter.direction, dx, dy);
      tags.add(r'\move(' '${cx + ox},${cy + oy},$cx,$cy,0,${timing.enterMs})');
      warnings.add('$kAssMotionDegradedPrefix${c.id}:slideOut');
    } else if (hasSlideIn) {
      final (ox, oy) = _slideOffset(spec.enter.direction, dx, dy);
      tags.add(r'\move(' '${cx + ox},${cy + oy},$cx,$cy,0,${timing.enterMs})');
    } else if (hasSlideOut) {
      final (ox, oy) = _slideOffset(spec.exit.direction, dx, dy);
      final exitStart = durationMs - timing.exitMs;
      tags.add(r'\move(' '$cx,$cy,${cx + ox},${cy + oy},$exitStart,$durationMs)');
    }

    // ScaleIn (\fscx/\fscy + \t)
    if (spec.enter.preset == 'scaleIn' && timing.enterMs > 0) {
      tags.add(
        r'\fscx80\fscy80\t(' '0,${timing.enterMs},' r'\fscx100\fscy100)',
      );
    }

    // Honest degradation warnings for non-lossless presets.
    if (spec.enter.preset == 'bounceIn' || spec.enter.preset == 'typewriter') {
      warnings.add('$kAssMotionDegradedPrefix${c.id}:${spec.enter.preset}');
    }
    if (spec.loop.preset != 'none') {
      warnings.add('$kAssMotionDegradedPrefix${c.id}:${spec.loop.preset}');
    }
    if (spec.wordHighlight.mode != 'none') {
      warnings.add(
        '$kAssMotionDegradedPrefix${c.id}:wordHighlight.${spec.wordHighlight.mode}',
      );
    }

    final payload = tags.isEmpty ? escaped : '{${tags.join()}}$escaped';
    out.writeln(
      'Dialogue: 0,${_assClock(startCs)},${_assClock(endCs)},${fontPolicy.styleName},,0,0,0,,$payload',
    );
  }

  return CaptionExport(out.toString(), warnings);
}

/// Pure-Dart helper that maps animated ASS export warning codes into concise
/// Chinese descriptions while preserving every original warning code.
List<String> describeAnimatedAssWarnings(Set<String> warnings) {
  if (warnings.isEmpty) return const <String>[];
  final sorted = warnings.toList()..sort();
  return sorted.map((code) {
    if (code.startsWith('ASS_FONT_SUBSTITUTED:')) {
      final body = code.substring('ASS_FONT_SUBSTITUTED:'.length);
      return '字体回退替换（$body），版式可能变化（$code）';
    }
    if (code.startsWith('ASS_FONT_COVERAGE_SUBSTITUTED:')) {
      final body = code.substring('ASS_FONT_COVERAGE_SUBSTITUTED:'.length);
      return '字形覆盖不足已替换为回退字体（$body）（$code）';
    }
    if (code == 'ASS_LAYOUT_MAY_CHANGE') {
      return '字体替换可能导致换行与布局变化（$code）';
    }
    if (code == 'captionMotionDurationScaled') {
      return '入场/退场动效总时长超过字幕时长，已按比例缩放（$code）';
    }
    if (code.startsWith(kAssMotionDegradedPrefix)) {
      final rest = code.substring(kAssMotionDegradedPrefix.length);
      final sep = rest.indexOf(':');
      if (sep > 0) {
        final id = rest.substring(0, sep);
        final preset = rest.substring(sep + 1);
        return '字幕 $id 的动效 $preset 无法在 ASS 边车无损表达，已降级（$code）';
      }
      return '动效无法在 ASS 边车无损表达，已降级（$code）';
    }
    if (code.startsWith('captionMotionOrphanCaption:')) {
      final id = code.substring('captionMotionOrphanCaption:'.length);
      return '发现未匹配字幕的动效配置：$id（$code）';
    }
    return '告警：$code';
  }).toList(growable: false);
}
