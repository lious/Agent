/// Unified SRT/VTT/ASS sidecar export degradation warnings, non-destructive
/// exact rational [Q] overlap diagnostics, and deterministic Chinese warning
/// descriptions.
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero `package:flutter`.
/// Never burns subtitles into MP4 or preview frames; S4 compositor remains the
/// sole frame renderer. Never weakens [CaptionStore] fail-closed admission.
library;

import 'studio_document.dart';

/// Warning prefix emitted when a cue's caption motion spec cannot be exported
/// in the selected sidecar format (`srt`, `vtt`, or `ass_static`).
const String kCaptionMotionDroppedForFormatPrefix =
    'CAPTION_MOTION_DROPPED_FOR_FORMAT:';

/// Warning prefix emitted when an explicit [AssFontLayoutPolicy] is supplied
/// for a format (`srt` or `vtt`) that does not carry ASS style/font metadata.
const String kCaptionStyleFontDroppedForFormatPrefix =
    'CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:';

bool _hasActiveMotion(CaptionMotionSpec spec) =>
    spec.enter.preset != 'none' ||
    spec.exit.preset != 'none' ||
    spec.loop.preset != 'none' ||
    spec.wordHighlight.mode != 'none';

/// Unified SRT / WebVTT / ASS sidecar export facade over [ProjectDocument].
///
/// - When [format] is [CaptionFormat.ass] and [includeMotion] is `true`,
///   delegates directly to [exportAnimatedAss].
/// - When [format] is [CaptionFormat.ass] and [includeMotion] is `false`,
///   delegates to static [CaptionFormats.export] and emits
///   `CAPTION_MOTION_DROPPED_FOR_FORMAT:ass_static:<cueId>` for each cue with
///   active motion (plus orphan motion warnings if any).
/// - When [format] is [CaptionFormat.srt] or [CaptionFormat.vtt], delegates to
///   [CaptionFormats.export], emits
///   `CAPTION_MOTION_DROPPED_FOR_FORMAT:<srt|vtt>:<cueId>` for each cue with
///   active motion, and emits
///   `CAPTION_STYLE_FONT_DROPPED_FOR_FORMAT:<srt|vtt>` if [fontPolicy] is
///   provided.
///
/// Preserves all project captions regardless of track mute state. Never claims
/// lossless arbitrary ASS roundtrip or preview/export pixel equivalence.
CaptionExport exportCaptionSidecar(
  ProjectDocument document,
  CaptionFormat format, {
  AssFontLayoutPolicy? fontPolicy,
  bool includeMotion = true,
}) {
  if (format == CaptionFormat.ass && includeMotion) {
    return exportAnimatedAss(document, fontPolicy: fontPolicy);
  }

  final docJson = document.toJson();
  final cues = (docJson['captions'] as List)
      .map((c) => CaptionCue.fromProjectJson(c as Map<String, dynamic>))
      .toList();
  final store = CaptionStore(cues);

  final base = format == CaptionFormat.ass
      ? CaptionFormats.export(store, CaptionFormat.ass, fontPolicy: fontPolicy)
      : CaptionFormats.export(store, format);

  final warnings = <String>{...base.warnings};
  final formatTag = switch (format) {
    CaptionFormat.srt => 'srt',
    CaptionFormat.vtt => 'vtt',
    CaptionFormat.ass => 'ass_static',
  };

  final motionDoc = readProjectCaptionMotion(docJson);
  final cueIds = {for (final c in store.cues) c.id};
  for (final entry in motionDoc.byCaptionId.entries) {
    if (!cueIds.contains(entry.key)) {
      warnings.add('$kCaptionMotionOrphanPrefix${entry.key}');
      continue;
    }
    if (_hasActiveMotion(entry.value)) {
      warnings.add('$kCaptionMotionDroppedForFormatPrefix$formatTag:${entry.key}');
    }
  }

  if (format != CaptionFormat.ass && fontPolicy != null) {
    warnings.add('$kCaptionStyleFontDroppedForFormatPrefix$formatTag');
  }

  return CaptionExport(base.text, warnings);
}

/// Non-destructive overlap diagnostic between two [CaptionCue]s using exact
/// rational [Q] time ranges.
final class CaptionOverlapDiagnostic {
  const CaptionOverlapDiagnostic({
    required this.firstCueId,
    required this.secondCueId,
    required this.overlapRange,
  });

  final String firstCueId;
  final String secondCueId;
  final TimeRange overlapRange;

  /// Exact rational overlap duration (`overlapRange.duration`).
  Q get overlapDuration => overlapRange.duration;
}

int _compareCueOrder(CaptionCue a, CaptionCue b) {
  final startCmp = a.range.start.compareTo(b.range.start);
  if (startCmp != 0) return startCmp;
  final endCmp = a.range.end.compareTo(b.range.end);
  if (endCmp != 0) return endCmp;
  return a.id.compareTo(b.id);
}

/// Pure, non-mutating overlap diagnostic across an arbitrary [Iterable] of
/// [CaptionCue]s.
///
/// Uses exact rational [Q] comparisons: exact adjacency (`a.range.end ==
/// b.range.start`) is NOT an overlap. Does not mutate [cues] and does not
/// relax [CaptionStore]'s fail-closed `CAPTION_OVERLAP` admission.
List<CaptionOverlapDiagnostic> diagnoseCaptionOverlaps(
  Iterable<CaptionCue> cues,
) {
  final sorted = cues.toList()..sort(_compareCueOrder);
  final out = <CaptionOverlapDiagnostic>[];
  for (var i = 0; i < sorted.length; i++) {
    final a = sorted[i];
    for (var j = i + 1; j < sorted.length; j++) {
      final b = sorted[j];
      // Sorted by start ascending: once b.start >= a.end, no later cue can overlap a.
      if (b.range.start >= a.range.end) {
        break;
      }
      final overlapStart =
          a.range.start >= b.range.start ? a.range.start : b.range.start;
      final overlapEnd =
          a.range.end <= b.range.end ? a.range.end : b.range.end;
      if (overlapEnd > overlapStart) {
        out.add(
          CaptionOverlapDiagnostic(
            firstCueId: a.id,
            secondCueId: b.id,
            overlapRange: TimeRange(overlapStart, overlapEnd - overlapStart),
          ),
        );
      }
    }
  }
  return List<CaptionOverlapDiagnostic>.unmodifiable(out);
}

/// Deterministic Chinese warning descriptions covering all SRT/VTT/ASS
/// import/export warnings, animated ASS warnings, and format degradation
/// warnings while preserving every original warning code.
List<String> describeCaptionSidecarWarnings(Set<String> warnings) {
  if (warnings.isEmpty) return const <String>[];
  final sorted = warnings.toList()..sort();
  return sorted.map(_describeSingleWarning).toList(growable: false);
}

String _describeSingleWarning(String code) {
  if (code == 'SUBTITLE_MARKUP_DROPPED') {
    return '字幕内联富文本标记已剥离，仅保留纯文本（$code）';
  }
  if (code == 'WEBVTT_METADATA_DROPPED') {
    return 'WebVTT 头部元信息或注释块已忽略（$code）';
  }
  if (code == 'WEBVTT_CUE_SETTINGS_DROPPED') {
    return 'WebVTT 字幕定位/对齐参数已忽略（$code）';
  }
  if (code == 'ASS_OVERRIDE_DROPPED') {
    return 'ASS 内联样式覆盖标签已剥离，仅保留文本内容（$code）';
  }
  if (code == 'ASS_STYLE_FORMAT_DROPPED') {
    return 'ASS 样式表的非子集格式列已忽略（$code）';
  }
  if (code == 'ASS_STYLE_FIELDS_DROPPED') {
    return 'ASS 样式中的部分非子集字段已忽略（$code）';
  }
  if (code == 'ASS_STYLE_FONT_NOT_RENDERED') {
    return 'ASS 样式字体名仅作为边车声明，未执行本地字形渲染（$code）';
  }
  if (code.startsWith('ASS_STYLE_FONT_UNRESOLVED:')) {
    final font = code.substring('ASS_STYLE_FONT_UNRESOLVED:'.length);
    return 'ASS 样式字体无法在可用字体集中解析：$font（$code）';
  }
  if (code == 'ASS_FONT_UNAVAILABLE' ||
      code.startsWith('ASS_FONT_UNAVAILABLE:')) {
    return '请求字体与回退字体均不可用（$code）';
  }
  if (code == 'ASS_FONT_COVERAGE_UNAVAILABLE' ||
      code.startsWith('ASS_FONT_COVERAGE_UNAVAILABLE:')) {
    return '可用字体均无法声明覆盖当前字幕脚本/字形（$code）';
  }
  if (code == 'ASS_EVENT_DROPPED') {
    return '部分非 Dialogue 或超出子集的 ASS 事件行已忽略（$code）';
  }
  if (code == 'ASS_EVENT_STYLE_DROPPED') {
    return 'ASS 事件行的非默认样式引用已忽略（$code）';
  }
  if (code.startsWith(kCaptionMotionDroppedForFormatPrefix)) {
    final rest = code.substring(kCaptionMotionDroppedForFormatPrefix.length);
    final sep = rest.indexOf(':');
    if (sep > 0) {
      final fmt = rest.substring(0, sep);
      final cueId = rest.substring(sep + 1);
      return '格式 $fmt 不支持字幕动效，字幕 $cueId 的动效已降级省略（$code）';
    }
    return '当前边车格式不支持字幕动效，已降级省略（$code）';
  }
  if (code.startsWith(kCaptionStyleFontDroppedForFormatPrefix)) {
    final fmt = code.substring(kCaptionStyleFontDroppedForFormatPrefix.length);
    return '格式 $fmt 不支持 ASS 字体与样式策略，已降级省略（$code）';
  }
  if (code.startsWith(kBilingualStyleFlattenedPrefix)) {
    final fmt = code.substring(kBilingualStyleFlattenedPrefix.length);
    return '格式 $fmt 不支持独立双语分栏样式，已扁平化为边车换行文本（$code）';
  }
  return describeAnimatedAssWarnings({code}).first;
}
