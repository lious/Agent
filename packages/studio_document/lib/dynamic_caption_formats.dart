import 'package:studio_contracts/studio_contracts.dart';

import 'bilingual_subtitles.dart';
import 'caption.dart';
import 'dynamic_captions.dart';
import 'time.dart';

/// ASS karaoke highlight tag. [none] writes plain dialogue text.
enum AssKaraokeMode { none, k, kf }

/// Extended SRT / VTT / ASS export for bilingual tracks and word-level
/// karaoke tags. Existing [CaptionFormats] subset encode/decode is unchanged.
final class DynamicCaptionFormats {
  static const bilingualNotePrefix = 'studio-bilingual';

  static CaptionExport exportWordTimed(
    List<WordTimedCaption> captions,
    CaptionFormat format, {
    AssFontLayoutPolicy? fontPolicy,
    AssKaraokeMode karaoke = AssKaraokeMode.none,
    bool embedBidiIsolates = false,
  }) {
    final store = _storeFor(captions, embedBidiIsolates: embedBidiIsolates);
    if (format != CaptionFormat.ass || karaoke == AssKaraokeMode.none) {
      return CaptionFormats.export(store, format, fontPolicy: fontPolicy);
    }
    return _exportAss(
      cues: [
        for (final caption in store.cues)
          (
            id: caption.id,
            startMs: _ms(caption.range.start),
            endMs: _ms(caption.range.end),
            style: fontPolicy?.styleName ?? 'Default',
            name: '',
            layer: 0,
            marginL: 0,
            marginR: 0,
            marginV: 0,
            text: _karaokeOrPlain(
              _captionOf(captions, caption.id),
              caption.text,
              karaoke,
            ),
          ),
      ],
      texts: [for (final c in captions) c.text],
      fontPolicy: fontPolicy,
      extraStyles: const [],
      warnings: {
        for (final c in captions)
          if (karaoke != AssKaraokeMode.none && c.words.isEmpty)
            'CAPTION_KARAOKE_FALLBACK',
      },
    );
  }

  static CaptionExport exportBilingual(
    BilingualSubtitleTrack track,
    CaptionFormat format, {
    AssFontLayoutPolicy? fontPolicy,
    AssKaraokeMode karaoke = AssKaraokeMode.none,
    bool embedBidiIsolates = false,
    BilingualLayoutResult? layout,
  }) {
    switch (format) {
      case CaptionFormat.srt:
      case CaptionFormat.vtt:
        return _exportTimedText(track, format, embedBidiIsolates);
      case CaptionFormat.ass:
        return _exportBilingualAss(
          track,
          fontPolicy: fontPolicy,
          karaoke: karaoke,
          embedBidiIsolates: embedBidiIsolates,
          layout: layout,
        );
    }
  }

  static BilingualSubtitleTrack decodeBilingual(
    String input,
    CaptionFormat format, {
    String primaryLanguage = 'und',
    String secondaryLanguage = 'und',
  }) {
    if (format == CaptionFormat.ass) {
      return _decodeBilingualAss(
        input,
        primaryLanguage: primaryLanguage,
        secondaryLanguage: secondaryLanguage,
      );
    }
    return _decodeBilingualTimedText(
      input,
      format,
      primaryLanguage: primaryLanguage,
      secondaryLanguage: secondaryLanguage,
    );
  }

  static List<WordTimedCaption> decodeWordTimed(
    String input,
    CaptionFormat format, {
    String language = 'und',
  }) {
    if (format == CaptionFormat.ass) {
      return _decodeAssWordTimed(input, language: language);
    }
    final decoded = CaptionFormats.decode(input, format);
    return [
      for (final cue in decoded.captions.cues)
        WordTimedCaption(
          id: cue.id,
          startMs: _ms(cue.range.start),
          endMs: _ms(cue.range.end),
          language: language == 'und' ? cue.language : language,
          text: cue.text,
        ),
    ];
  }

  static CaptionStore _storeFor(
    List<WordTimedCaption> captions, {
    required bool embedBidiIsolates,
  }) => CaptionStore([
    for (final caption in captions)
      CaptionCue(
        caption.id,
        TimeRange(Q.of(caption.startMs, 1000), Q.of(caption.durationMs, 1000)),
        embedBidiIsolates
            ? BidiIsolates.wrapRuns(
                caption.text,
                paragraph: resolveCaptionDirection(
                  requested: CaptionDirection.auto,
                  language: caption.language,
                  text: caption.text,
                ),
              )
            : caption.text,
        language: caption.language,
      ),
  ]);

  static WordTimedCaption? _captionOf(
    List<WordTimedCaption> captions,
    String id,
  ) {
    for (final caption in captions) {
      if (caption.id == id) return caption;
    }
    return null;
  }

  static String _line(String text, bool embed, CaptionDirection direction) =>
      embed ? BidiIsolates.wrapRuns(text, paragraph: direction) : text;

  static CaptionExport _exportTimedText(
    BilingualSubtitleTrack track,
    CaptionFormat format,
    bool embedBidiIsolates,
  ) {
    String clock(int ms) => _clockMs(ms, format);
    final out = StringBuffer(format == CaptionFormat.vtt ? 'WEBVTT\n\n' : '');
    if (format == CaptionFormat.vtt) {
      out.writeln(
        'NOTE $bilingualNotePrefix '
        'primary=${track.primaryLanguage} '
        'secondary=${track.secondaryLanguage} '
        'primaryDir=${track.primaryDirection.name} '
        'secondaryDir=${track.secondaryDirection.name}\n',
      );
    }
    var index = 0;
    for (final cue in track.cues) {
      final start = sampleIndex(Q.of(cue.startMs, 1000), 1000, Rounding.tiesToEven);
      final end = sampleIndex(Q.of(cue.endMs, 1000), 1000, Rounding.tiesToEven);
      if (end <= start) {
        throw const StudioException('SUBTITLE_TIME_QUANTIZATION');
      }
      final primary = _line(
        cue.primaryText,
        embedBidiIsolates,
        cue.resolvedPrimaryDirection,
      );
      final secondary = _line(
        cue.secondaryText,
        embedBidiIsolates,
        cue.resolvedSecondaryDirection,
      );
      for (final text in [primary, secondary]) {
        if (text.startsWith('\n') ||
            text.endsWith('\n') ||
            text.contains('\n\n')) {
          throw const StudioException('SUBTITLE_BLANK_LINE_UNREPRESENTABLE');
        }
      }
      final body = secondary.isEmpty
          ? _escapeTimed(primary)
          : '${_escapeTimed(primary)}\n${_escapeTimed(secondary)}';
      out.writeln('${++index}\n${clock(_msQ(start))} --> ${clock(_msQ(end))}\n$body\n');
    }
    return CaptionExport(out.toString());
  }

  static CaptionExport _exportBilingualAss(
    BilingualSubtitleTrack track, {
    required AssFontLayoutPolicy? fontPolicy,
    required AssKaraokeMode karaoke,
    required bool embedBidiIsolates,
    required BilingualLayoutResult? layout,
  }) {
    if (fontPolicy == null) {
      throw const StudioException('ASS_EXPORT_FONT_POLICY_REQUIRED');
    }
    final secondaryName = '${fontPolicy.styleName}-Secondary';
    final primarySize = layout?.primaryFontSize.round() ?? fontPolicy.fontSize;
    final secondarySize =
        layout?.secondaryFontSize.round() ??
        (fontPolicy.fontSize * 4 / 5).round().clamp(1, fontPolicy.fontSize);
    final primaryMarginV = layout == null
        ? fontPolicy.marginV
        : _marginV(fontPolicy.playResY, layout.primaryBox.bottom);
    final secondaryMarginV = layout == null
        ? fontPolicy.marginV + primarySize + 8
        : _marginV(fontPolicy.playResY, layout.secondaryBox.bottom);
    final warnings = <String>{
      ...?layout?.warnings,
      if (karaoke != AssKaraokeMode.none)
        for (final cue in track.cues)
          if (cue.primaryWords == null || cue.primaryWords!.words.isEmpty)
            'CAPTION_KARAOKE_FALLBACK',
    };
    String textOf({
      required String raw,
      required CaptionDirection direction,
      required WordTimedCaption? words,
    }) {
      final display = _line(raw, embedBidiIsolates, direction);
      return _karaokeOrPlain(words, display, karaoke);
    }

    return _exportAss(
      cues: [
        for (final cue in track.cues) ...[
          (
            id: cue.id,
            startMs: cue.startMs,
            endMs: cue.endMs,
            style: fontPolicy.styleName,
            name: 'primary',
            layer: 0,
            marginL: 0,
            marginR: 0,
            marginV: 0,
            text: textOf(
              raw: cue.primaryText,
              direction: cue.resolvedPrimaryDirection,
              words: cue.primaryWords,
            ),
          ),
          if (cue.secondaryText.isNotEmpty)
            (
              id: cue.id,
              startMs: cue.startMs,
              endMs: cue.endMs,
              style: secondaryName,
              name: 'secondary',
              layer: 1,
              marginL: 0,
              marginR: 0,
              marginV: 0,
              text: textOf(
                raw: cue.secondaryText,
                direction: cue.resolvedSecondaryDirection,
                words: cue.secondaryWords,
              ),
            ),
        ],
      ],
      texts: [
        for (final cue in track.cues) ...[cue.primaryText, cue.secondaryText],
      ],
      fontPolicy: fontPolicy,
      extraStyles: [
        'Style: $secondaryName,${fontPolicy.requestedFontFamily},$secondarySize,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,${fontPolicy.marginL},${fontPolicy.marginR},$secondaryMarginV,1',
      ],
      styleOverrides: {
        'fontsize': primarySize,
        'marginV': primaryMarginV,
      },
      warnings: warnings,
    );
  }

  static int _marginV(int playResY, double bottom) {
    final value = (playResY - bottom).round();
    return value < 0 ? 0 : value;
  }

  static String _karaokeOrPlain(
    WordTimedCaption? caption,
    String fallbackText,
    AssKaraokeMode karaoke,
  ) {
    if (karaoke == AssKaraokeMode.none) {
      return _escapeAss(fallbackText);
    }
    if (caption == null || caption.words.isEmpty) {
      return _escapeAss(fallbackText);
    }
    return _karaokeText(caption, karaoke);
  }

  static String _karaokeText(WordTimedCaption caption, AssKaraokeMode karaoke) {
    final tag = karaoke == AssKaraokeMode.kf ? r'\kf' : r'\k';
    final cueStart = _cs(caption.startMs);
    final cueEnd = _cs(caption.endMs);
    final cueDur = cueEnd - cueStart;
    if (cueDur <= 0) {
      throw const StudioException('SUBTITLE_TIME_QUANTIZATION');
    }
    final parts = <String>[];
    var cursor = 0;
    var consumed = 0;
    for (final word in caption.words) {
      var start = _cs(word.startMs) - cueStart;
      var end = _cs(word.endMs) - cueStart;
      if (start < cursor) start = cursor;
      if (start < 0) start = 0;
      if (end < start) end = start;
      if (end > cueDur) end = cueDur;
      if (start > cursor) {
        parts.add('{$tag${start - cursor}}');
        consumed += start - cursor;
        cursor = start;
      }
      final dur = end - start;
      parts.add('{$tag$dur}${_escapeAss(word.text)}');
      consumed += dur;
      cursor = end;
    }
    if (cursor < cueDur) {
      parts.add('{$tag${cueDur - cursor}}');
      consumed += cueDur - cursor;
    }
    if (consumed != cueDur && parts.isNotEmpty) {
      // Adjust the last tag so cumulative centiseconds match the cue.
      final delta = cueDur - consumed;
      final last = _retargetLastKaraoke(parts.last, delta);
      parts[parts.length - 1] = last;
    }
    return parts.join();
  }

  static String _retargetLastKaraoke(String part, int delta) {
    final match = RegExp(r'^\{(\\kf?)(\d+)\}(.*)$', dotAll: true).firstMatch(part);
    if (match == null) return part;
    final next = int.parse(match[2]!) + delta;
    if (next < 0) return part;
    return '{${match[1]!}$next}${match[3]!}';
  }

  static CaptionExport _exportAss({
    required List<
      ({
        String id,
        int startMs,
        int endMs,
        String style,
        String name,
        int layer,
        int marginL,
        int marginR,
        int marginV,
        String text,
      })
    >
    cues,
    required Iterable<String> texts,
    required AssFontLayoutPolicy? fontPolicy,
    required Set<String> warnings,
    List<String> extraStyles = const [],
    Map<String, int> styleOverrides = const {},
  }) {
    if (fontPolicy == null) {
      throw const StudioException('ASS_EXPORT_FONT_POLICY_REQUIRED');
    }
    final resolved = fontPolicy.resolve(texts: texts);
    final merged = {...resolved.warnings, ...warnings};
    final fontSize = styleOverrides['fontsize'] ?? fontPolicy.fontSize;
    final marginV = styleOverrides['marginV'] ?? fontPolicy.marginV;
    final used = resolved.usedFontFamily;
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
            ? '; Font policy: requested ${resolved.requestedFontFamily} does not declare coverage of the sidecar text; wrote $used; layout may change. This is not the original font, not a rendered preview, and not deterministic shaping.'
            : '; Font policy: requested ${resolved.requestedFontFamily} is unavailable; wrote $used; layout may change. This is not the original font and is not a rendered preview.',
      );
    }
    out
      ..writeln()
      ..writeln('[V4+ Styles]')
      ..writeln(
        'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding',
      )
      ..writeln(
        'Style: ${fontPolicy.styleName},$used,$fontSize,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,${fontPolicy.marginL},${fontPolicy.marginR},$marginV,1',
      );
    for (final style in extraStyles) {
      out.writeln(style.replaceFirst(',${fontPolicy.requestedFontFamily},', ',$used,'));
    }
    out
      ..writeln()
      ..writeln('[Events]')
      ..writeln(
        'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text',
      );
    for (final cue in cues) {
      final start = _cs(cue.startMs);
      final end = _cs(cue.endMs);
      if (end <= start) {
        throw const StudioException('SUBTITLE_TIME_QUANTIZATION');
      }
      out.writeln(
        'Dialogue: ${cue.layer},${_clockCs(start)},${_clockCs(end)},${cue.style},${cue.name},${cue.marginL},${cue.marginR},${cue.marginV},,${cue.text}',
      );
    }
    return CaptionExport(out.toString(), merged);
  }

  static BilingualSubtitleTrack _decodeBilingualTimedText(
    String input,
    CaptionFormat format, {
    required String primaryLanguage,
    required String secondaryLanguage,
  }) {
    var primary = primaryLanguage;
    var secondary = secondaryLanguage;
    var primaryDir = CaptionDirection.auto;
    var secondaryDir = CaptionDirection.auto;
    final prepared = input
        .replaceFirst(RegExp('^\ufeff'), '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    var body = prepared;
    if (format == CaptionFormat.vtt) {
      if (!RegExp(r'^WEBVTT(?:[^\n]*)\n(?:\n|$)').hasMatch('$prepared\n')) {
        throw const StudioException('WEBVTT_HEADER_REQUIRED');
      }
      final first = prepared.indexOf('\n');
      body = first < 0 ? '' : prepared.substring(first + 1);
    }
    final cues = <BilingualSubtitleCue>[];
    for (final block in body.split(RegExp(r'\n[ \t]*\n+'))) {
      final lines = block
          .replaceFirst(RegExp(r'^\n+'), '')
          .replaceFirst(RegExp(r'\n+$'), '')
          .split('\n');
      if (lines.every((s) => s.isEmpty)) continue;
      if (lines[0].startsWith('NOTE')) {
        final meta = _parseBilingualNote(lines.join(' '));
        if (meta != null) {
          primary = meta.primary;
          secondary = meta.secondary;
          primaryDir = meta.primaryDir;
          secondaryDir = meta.secondaryDir;
        }
        continue;
      }
      if (format == CaptionFormat.vtt &&
          (lines[0] == 'STYLE' || lines[0] == 'REGION')) {
        continue;
      }
      final timeLine = lines[0].contains('-->') ? 0 : 1;
      if (lines.length <= timeLine) {
        throw const StudioException('SUBTITLE_CUE_INVALID');
      }
      final m = RegExp(r'^(\S+)\s+-->\s+(\S+)(.*)$').firstMatch(lines[timeLine]);
      if (m == null) throw const StudioException('SUBTITLE_TIMECODE');
      final textLines = [
        for (final line in lines.skip(timeLine + 1)) _unescapeTimed(line),
      ];
      final primaryText = textLines.isEmpty
          ? ''
          : BidiIsolates.strip(textLines.first);
      final secondaryText = textLines.length < 2
          ? ''
          : BidiIsolates.strip(textLines.skip(1).join('\n'));
      cues.add(
        BilingualSubtitleCue(
          id: 'cue-${cues.length + 1}',
          startMs: _timeMs(m[1]!),
          endMs: _timeMs(m[2]!),
          primaryText: primaryText,
          secondaryText: secondaryText,
          primaryLanguage: primary,
          secondaryLanguage: secondary,
          primaryDirection: primaryDir,
          secondaryDirection: secondaryDir,
        ),
      );
    }
    return BilingualSubtitleTrack(
      primaryLanguage: primary,
      secondaryLanguage: secondary,
      primaryDirection: primaryDir,
      secondaryDirection: secondaryDir,
      cues: cues,
    );
  }

  static ({
    String primary,
    String secondary,
    CaptionDirection primaryDir,
    CaptionDirection secondaryDir,
  })?
  _parseBilingualNote(String line) {
    if (!line.contains(bilingualNotePrefix)) return null;
    String read(String key, String fallback) {
      final match = RegExp('$key=(\\S+)').firstMatch(line);
      return match?[1] ?? fallback;
    }

    CaptionDirection dir(String key) {
      switch (read(key, 'auto')) {
        case 'ltr':
          return CaptionDirection.ltr;
        case 'rtl':
          return CaptionDirection.rtl;
        default:
          return CaptionDirection.auto;
      }
    }

    return (
      primary: read('primary', 'und'),
      secondary: read('secondary', 'und'),
      primaryDir: dir('primaryDir'),
      secondaryDir: dir('secondaryDir'),
    );
  }

  static BilingualSubtitleTrack _decodeBilingualAss(
    String input, {
    required String primaryLanguage,
    required String secondaryLanguage,
  }) {
    final events = _parseAssEvents(input);
    final grouped = <String, List<_AssEvent>>{};
    for (final event in events) {
      grouped.putIfAbsent('${event.startCs}:${event.endCs}', () => []).add(event);
    }
    String primary = primaryLanguage;
    String secondary = secondaryLanguage;
    final note = RegExp(
      'NOTE $bilingualNotePrefix[^\\n]*',
    ).firstMatch(input);
    if (note != null) {
      final meta = _parseBilingualNote(note[0]!);
      if (meta != null) {
        primary = meta.primary;
        secondary = meta.secondary;
      }
    }
    final cues = <BilingualSubtitleCue>[];
    final keys = grouped.keys.toList()..sort();
    for (final key in keys) {
      final group = grouped[key]!;
      group.sort((a, b) => a.layer.compareTo(b.layer));
      final first = group.first;
      String primaryText;
      String secondaryText;
      WordTimedCaption? primaryWords;
      WordTimedCaption? secondaryWords;
      if (group.length == 1 && first.plainText.contains('\n')) {
        final lines = first.plainText.split('\n');
        primaryText = BidiIsolates.strip(lines.first);
        secondaryText = BidiIsolates.strip(lines.skip(1).join('\n'));
        primaryWords = first.words.isEmpty
            ? null
            : _wordsCaption(
                'cue-${cues.length + 1}',
                first,
                primary,
                primaryText,
              );
      } else {
        final primaryEvent = group.firstWhere(
          (e) => e.name == 'primary' || e.layer == 0,
          orElse: () => group.first,
        );
        _AssEvent? secondaryEvent;
        for (final event in group) {
          if (event.name == 'secondary' || event.layer == 1) {
            secondaryEvent = event;
            break;
          }
        }
        if (secondaryEvent == null && group.length > 1) {
          secondaryEvent = group[1];
        }
        primaryText = BidiIsolates.strip(primaryEvent.plainText);
        secondaryText = BidiIsolates.strip(secondaryEvent?.plainText ?? '');
        primaryWords = primaryEvent.words.isEmpty
            ? null
            : _wordsCaption(
                'cue-${cues.length + 1}',
                primaryEvent,
                primary,
                primaryText,
              );
        secondaryWords = secondaryEvent == null || secondaryEvent.words.isEmpty
            ? null
            : _wordsCaption(
                'cue-${cues.length + 1}-secondary',
                secondaryEvent,
                secondary,
                secondaryText,
              );
      }
      cues.add(
        BilingualSubtitleCue(
          id: 'cue-${cues.length + 1}',
          startMs: first.startMs,
          endMs: first.endMs,
          primaryText: primaryText,
          secondaryText: secondaryText,
          primaryLanguage: primary,
          secondaryLanguage: secondary,
          primaryWords: primaryWords,
          secondaryWords: secondaryWords,
        ),
      );
    }
    return BilingualSubtitleTrack(
      primaryLanguage: primary,
      secondaryLanguage: secondary,
      cues: cues,
    );
  }

  static List<WordTimedCaption> _decodeAssWordTimed(
    String input, {
    required String language,
  }) {
    return [
      for (final event in _parseAssEvents(input))
        _wordsCaption(event.id, event, language, event.plainText),
    ];
  }

  static WordTimedCaption _wordsCaption(
    String id,
    _AssEvent event,
    String language,
    String text,
  ) => WordTimedCaption(
    id: id,
    startMs: event.startMs,
    endMs: event.endMs,
    language: language,
    text: text,
    words: event.words,
  );

  static List<_AssEvent> _parseAssEvents(String input) {
    if (input.length > 4 * 1024 * 1024) {
      throw const StudioException('SUBTITLE_RESOURCE_LIMIT');
    }
    final normalized = input
        .replaceFirst(RegExp('^\ufeff'), '')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n');
    var events = false;
    var formatSeen = false;
    final out = <_AssEvent>[];
    for (final line in normalized.split('\n')) {
      if (line.startsWith('[')) {
        events = line.trim() == '[Events]';
        continue;
      }
      if (!events || line.trim().isEmpty || line.startsWith(';')) continue;
      if (line.startsWith('Format:')) {
        if (line.substring(7).replaceAll(' ', '') !=
            'Layer,Start,End,Style,Name,MarginL,MarginR,MarginV,Effect,Text') {
          throw const StudioException('ASS_FORMAT_UNSUPPORTED');
        }
        formatSeen = true;
        continue;
      }
      if (!line.startsWith('Dialogue:')) continue;
      if (!formatSeen) throw const StudioException('ASS_FORMAT_REQUIRED');
      final fields = line.substring(9).trimLeft().split(',');
      if (fields.length < 10) {
        throw const StudioException('ASS_DIALOGUE_INVALID');
      }
      final start = _parseAssClock(fields[1].trim());
      final end = _parseAssClock(fields[2].trim());
      final rawText = fields.sublist(9).join(',');
      final parsed = _parseKaraoke(rawText, start, end);
      out.add(
        _AssEvent(
          id: 'cue-${out.length + 1}',
          layer: int.tryParse(fields[0].trim()) ?? 0,
          startCs: start,
          endCs: end,
          style: fields[3].trim(),
          name: fields[4].trim(),
          rawText: rawText,
          plainText: parsed.plain,
          words: parsed.words,
        ),
      );
    }
    return out;
  }

  static int _parseAssClock(String raw) {
    final match = RegExp(
      r'^(\d{1,6}):([0-5]\d):([0-5]\d)\.(\d{2})$',
    ).firstMatch(raw);
    if (match == null) throw const StudioException('SUBTITLE_TIMECODE');
    final h = int.parse(match[1]!);
    final m = int.parse(match[2]!);
    final s = int.parse(match[3]!);
    final f = int.parse(match[4]!);
    return (h * 3600 + m * 60 + s) * 100 + f;
  }

  static ({String plain, List<TimedWord> words}) _parseKaraoke(
    String raw,
    int startCs,
    int _,
  ) {
    const lbrace = '\uE000', rbrace = '\uE001', slash = '\uE002';
    final text = raw
        .replaceAll(r'\\', slash)
        .replaceAll(r'\{', lbrace)
        .replaceAll(r'\}', rbrace);
    final words = <TimedWord>[];
    final plain = StringBuffer();
    var cursor = startCs;
    int? pendingCs;
    final token = RegExp(r'\{([^}]*)\}|([^{]+)');
    for (final match in token.allMatches(text)) {
      final tag = match[1];
      if (tag != null) {
        final karaoke = RegExp(r'\\k(?:f)?(\d+)|\\K(\d+)').firstMatch(tag);
        if (karaoke != null) {
          final dur = int.parse(karaoke[1] ?? karaoke[2]!);
          if (pendingCs != null) {
            cursor += pendingCs;
          }
          pendingCs = dur;
        }
        continue;
      }
      final literal = match[2]!
          .replaceAll(r'\N', '\n')
          .replaceAll(r'\n', '\n')
          .replaceAll(r'\h', '\u00a0')
          .replaceAll(lbrace, '{')
          .replaceAll(rbrace, '}')
          .replaceAll(slash, r'\');
      if (literal.isEmpty) continue;
      if (pendingCs != null) {
        final end = cursor + pendingCs;
        words.add(
          TimedWord(
            text: literal,
            startMs: cursor * 10,
            endMs: end * 10,
            index: words.length,
          ),
        );
        cursor = end;
        pendingCs = null;
      }
      plain.write(literal);
    }
    if (words.isEmpty) {
      return (plain: plain.toString(), words: const <TimedWord>[]);
    }
    final audible = [
      for (final word in words)
        if (word.text.isNotEmpty) word,
    ];
    return (plain: plain.toString(), words: audible);
  }

  static int _timeMs(String raw) {
    final match = RegExp(
      r'^(?:(\d{1,6}):)?([0-5]\d):([0-5]\d)[.,](\d{3})$',
    ).firstMatch(raw);
    if (match == null) throw const StudioException('SUBTITLE_TIMECODE');
    final h = int.parse(match[1] ?? '0');
    final m = int.parse(match[2]!);
    final s = int.parse(match[3]!);
    final f = int.parse(match[4]!);
    return (h * 3600 + m * 60 + s) * 1000 + f;
  }

  static String _escapeAss(String raw) => raw
      .replaceAll(r'\', r'\\')
      .replaceAll('{', r'\{')
      .replaceAll('}', r'\}')
      .replaceAll('\n', r'\N')
      .replaceAll('\u00a0', r'\h');

  static String _escapeTimed(String raw) => raw
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  static String _unescapeTimed(String raw) => raw
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');

  static String _clockMs(int ms, CaptionFormat format) {
    final sample = sampleIndex(Q.of(ms, 1000), 1000, Rounding.tiesToEven);
    if (sample > BigInt.from(3599999999999)) {
      throw const StudioException('SUBTITLE_TIMECODE_RANGE');
    }
    final t = sample.toInt();
    final h = t ~/ 3600000;
    final m = t ~/ 60000 % 60;
    final s = t ~/ 1000 % 60;
    final f = t % 1000;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}${format == CaptionFormat.srt ? ',' : '.'}${f.toString().padLeft(3, '0')}';
  }

  static String _clockCs(int cs) {
    if (cs > 3599999999999) {
      throw const StudioException('SUBTITLE_TIMECODE_RANGE');
    }
    final h = cs ~/ 360000;
    final m = cs ~/ 6000 % 60;
    final s = cs ~/ 100 % 60;
    final f = cs % 100;
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.${f.toString().padLeft(2, '0')}';
  }

  static int _cs(int ms) =>
      sampleIndex(Q.of(ms, 1000), 100, Rounding.tiesToEven).toInt();

  static int _ms(Q time) =>
      sampleIndex(time, 1000, Rounding.tiesToEven).toInt();

  static int _msQ(BigInt sample) => sample.toInt();
}

final class _AssEvent {
  const _AssEvent({
    required this.id,
    required this.layer,
    required this.startCs,
    required this.endCs,
    required this.style,
    required this.name,
    required this.rawText,
    required this.plainText,
    required this.words,
  });

  final String id, style, name, rawText, plainText;
  final int layer, startCs, endCs;
  final List<TimedWord> words;
  int get startMs => startCs * 10;
  int get endMs => endCs * 10;
}
