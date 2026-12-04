/// Deterministic FFmpeg delivery-bumper graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'delivery_bumper_color.dart';
import 'delivery_bumper_enums.dart';
import 'delivery_bumper_exceptions.dart';
import 'delivery_bumper_json.dart';
import 'delivery_bumper_plan.dart';
import 'delivery_bumper_preset.dart';
import 'delivery_bumper_request.dart';

/// Compiles a [DeliveryBumperRequest] into a deterministic packaging
/// plan, FFmpeg `-filter_complex` graphs and a companion ASS document.
///
/// The open bumper always starts at `0`. The end card is flush with
/// the program tail. Layout rectangles are clipped to the safe area.
/// For [DeliveryBumperPreset.podcastVideo], each lower-third body
/// window equals the speaker appearance window; a short fade margin
/// may extend the enable window. Repeated calls with equal input are
/// byte-identical. Web-safe: no `dart:io`.
final class DeliveryBumperPlanner {
  /// Creates a stateless planner.
  const DeliveryBumperPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview pixel format written at the end of the preview graph.
  static const previewPixelFormat = 'rgb24';

  /// Compiles [request] into a deterministic [DeliveryBumperPlan].
  DeliveryBumperPlan plan(DeliveryBumperRequest request) {
    final safeZone = _safeZoneRect(request);
    final warnings = <String>[];
    final segments = <DeliveryBumperSegment>[
      _buildOpenBumper(request, safeZone),
      ..._buildLowerThirds(request, safeZone, warnings),
      _buildEndCard(request, safeZone),
    ];
    segments.sort(_compareSegments);
    _warnOrientation(request, warnings);
    final exportGraph = _compileGraph(
      request: request,
      segments: segments,
      safeZone: safeZone,
      outputFormat: exportPixelFormat,
      preview: false,
    );
    final previewGraph = _compileGraph(
      request: request,
      segments: segments,
      safeZone: safeZone,
      outputFormat: previewPixelFormat,
      preview: true,
    );
    final filterGraph = request.intent == DeliveryBumperOutputIntent.preview
        ? previewGraph
        : exportGraph;
    final outputPixelFormat =
        request.intent == DeliveryBumperOutputIntent.preview
        ? previewPixelFormat
        : exportPixelFormat;
    return DeliveryBumperPlan(
      request: request,
      segments: segments,
      safeZone: safeZone,
      filterGraph: filterGraph,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      assDocument: _compileAss(request, segments, safeZone),
      outputPixelFormat: outputPixelFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      warnings: warnings,
    );
  }

  DeliveryBumperRect _safeZoneRect(DeliveryBumperRequest request) {
    final x = (request.safeInsets.left * request.width).ceil();
    final y = (request.safeInsets.top * request.height).ceil();
    final right = ((1.0 - request.safeInsets.right) * request.width).floor();
    final bottom = ((1.0 - request.safeInsets.bottom) * request.height).floor();
    final width = right - x;
    final height = bottom - y;
    if (width < 16 || height < 16) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'safe zone pixel box must be at least 16x16, got ${width}x$height',
      );
    }
    return DeliveryBumperRect(
      x: x,
      y: y,
      width: width,
      height: height,
      frameWidth: request.width,
      frameHeight: request.height,
    );
  }

  DeliveryBumperSegment _buildOpenBumper(
    DeliveryBumperRequest request,
    DeliveryBumperRect safeZone,
  ) {
    final preset = request.preset;
    final lines = <DeliveryBumperTextLine>[];
    final padX = _minMax(8, (safeZone.width * 0.06).round(), safeZone.width ~/ 4);
    final padY = _minMax(8, (safeZone.height * 0.08).round(), safeZone.height ~/ 4);
    final textX = safeZone.x + padX;
    final textW = safeZone.width - padX * 2;
    final textY = safeZone.y + padY;
    final textH = safeZone.height - padY * 2;
    final rows = _openRows(request);
    final rowH = (textH / rows.length).floor();
    final titleSize = _fitFontSize(
      preferred: _minMax(16, (safeZone.height * 0.11).round(), 96),
      text: request.title,
      maxWidth: textW,
      maxSize: _minMax(16, (rowH * 0.7).round(), 96),
    );
    final bodySize = _minMax(12, (titleSize * 0.55).round(), titleSize - 2);
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final fontSize = row.role == 'title' ? titleSize : bodySize;
      final boxY = textY + i * rowH;
      lines.add(
        DeliveryBumperTextLine(
          role: row.role,
          text: row.text,
          box: DeliveryBumperRect(
            x: textX,
            y: boxY,
            width: textW,
            height: rowH > 0 ? rowH : 1,
            frameWidth: request.width,
            frameHeight: request.height,
          ),
          color: request.brandKit.text,
          fontSize: fontSize,
        ),
      );
    }
    return DeliveryBumperSegment(
      id: 'open_bumper',
      role: DeliveryBumperLayerRole.openBumper,
      startMs: 0,
      endMs: preset.openDurationMs,
      visibleStartMs: 0,
      visibleEndMs: preset.openDurationMs,
      plate: safeZone,
      plateColor: request.brandKit.background,
      accentBar: DeliveryBumperRect(
        x: safeZone.x,
        y: safeZone.y,
        width: _minMax(6, (safeZone.width * 0.035).round(), 24),
        height: safeZone.height,
        frameWidth: request.width,
        frameHeight: request.height,
      ),
      accentColor: request.brandKit.primary,
      lines: lines,
    );
  }

  List<DeliveryBumperSegment> _buildLowerThirds(
    DeliveryBumperRequest request,
    DeliveryBumperRect safeZone,
    List<String> warnings,
  ) {
    final placements = <_LowerThirdPlacement>[];
    for (final speaker in request.speakers) {
      final window = _lowerThirdWindow(request, speaker, warnings);
      if (window == null) {
        continue;
      }
      placements.add(
        _LowerThirdPlacement(speaker: speaker, window: window, lane: 0),
      );
    }
    _assignLanes(placements);
    final laneHeight = _laneHeight(request, safeZone, placements);
    final gap = _minMax(4, (safeZone.height * 0.02).round(), 16);
    final plateWidth = _minMax(64, (safeZone.width * 0.78).round(), safeZone.width);
    final plateX = safeZone.x;
    final segments = <DeliveryBumperSegment>[];
    for (final placement in placements) {
      final bottom = safeZone.bottom - placement.lane * (laneHeight + gap);
      final plateY = bottom - laneHeight;
      if (plateY < safeZone.y) {
        warnings.add(
          'Lower third for "${placement.speaker.speakerId}" was clamped '
          'to the safe area; overlapping name supers may be tight.',
        );
      }
      final y = plateY < safeZone.y ? safeZone.y : plateY;
      final height = (y + laneHeight <= safeZone.bottom)
          ? laneHeight
          : safeZone.bottom - y;
      if (height < 12) {
        warnings.add(
          'Lower third for "${placement.speaker.speakerId}" was skipped '
          'because it would not fit in the safe area.',
        );
        continue;
      }
      final plate = DeliveryBumperRect(
        x: plateX,
        y: y,
        width: plateWidth,
        height: height,
        frameWidth: request.width,
        frameHeight: request.height,
      );
      final accentW = _minMax(6, (plate.width * 0.045).round(), 18);
      final accent = DeliveryBumperRect(
        x: plate.x,
        y: plate.y,
        width: accentW,
        height: plate.height,
        frameWidth: request.width,
        frameHeight: request.height,
      );
      final textX = plate.x + accentW + _minMax(6, (plate.width * 0.03).round(), 16);
      final textW = plate.right - textX;
      if (textW < 8) {
        warnings.add(
          'Lower third for "${placement.speaker.speakerId}" was skipped '
          'because the text box is too narrow.',
        );
        continue;
      }
      final hasTitle = placement.speaker.speakerTitle != null;
      final nameH = hasTitle ? (plate.height * 0.58).round() : plate.height;
      final nameSize = _minMax(12, (nameH * 0.55).round(), plate.height - 2);
      final lines = <DeliveryBumperTextLine>[
        DeliveryBumperTextLine(
          role: 'speaker_name',
          text: placement.speaker.speakerName,
          box: DeliveryBumperRect(
            x: textX,
            y: plate.y,
            width: textW,
            height: nameH > 0 ? nameH : plate.height,
            frameWidth: request.width,
            frameHeight: request.height,
          ),
          color: request.brandKit.text,
          fontSize: nameSize,
        ),
      ];
      if (hasTitle) {
        final titleH = plate.height - nameH;
        if (titleH >= 8) {
          lines.add(
            DeliveryBumperTextLine(
              role: 'speaker_title',
              text: placement.speaker.speakerTitle!,
              box: DeliveryBumperRect(
                x: textX,
                y: plate.y + nameH,
                width: textW,
                height: titleH,
                frameWidth: request.width,
                frameHeight: request.height,
              ),
              color: request.brandKit.text,
              fontSize: _minMax(10, (titleH * 0.55).round(), nameSize - 1),
            ),
          );
        }
      }
      segments.add(
        DeliveryBumperSegment(
          id: 'lower_third_${placement.speaker.speakerId}',
          role: DeliveryBumperLayerRole.lowerThird,
          startMs: placement.window.startMs,
          endMs: placement.window.endMs,
          visibleStartMs: placement.window.visibleStartMs,
          visibleEndMs: placement.window.visibleEndMs,
          speakerId: placement.speaker.speakerId,
          plate: plate,
          plateColor: request.brandKit.primary,
          accentBar: accent,
          accentColor: request.brandKit.accent,
          lines: lines,
        ),
      );
    }
    return segments;
  }

  _TimeWindow? _lowerThirdWindow(
    DeliveryBumperRequest request,
    DeliveryBumperSpeaker speaker,
    List<String> warnings,
  ) {
    final preset = request.preset;
    final fade = preset.fadeMs;
    late int visibleStart;
    late int visibleEnd;
    if (preset.lowerThirdFollowsAppearance) {
      visibleStart = speaker.appearanceStartMs;
      visibleEnd = speaker.appearanceEndMs;
    } else {
      visibleStart = speaker.appearanceStartMs < request.openEndMs
          ? request.openEndMs
          : speaker.appearanceStartMs;
      visibleEnd = visibleStart + preset.lowerThirdDurationMs;
      if (visibleEnd > speaker.appearanceEndMs) {
        visibleEnd = speaker.appearanceEndMs;
      }
      if (visibleEnd > request.endStartMs) {
        visibleEnd = request.endStartMs;
      }
    }
    if (visibleEnd <= visibleStart) {
      warnings.add(
        'Lower third for "${speaker.speakerId}" was skipped because the '
        'visible window is empty after clamping to the program body.',
      );
      return null;
    }
    var start = visibleStart - fade;
    var end = visibleEnd + fade;
    if (start < 0) {
      start = 0;
    }
    if (end > request.programDurationMs) {
      end = request.programDurationMs;
    }
    if (end <= start) {
      warnings.add(
        'Lower third for "${speaker.speakerId}" was skipped because the '
        'enable window is empty after fade clamping.',
      );
      return null;
    }
    if (preset.lowerThirdFollowsAppearance &&
        (visibleStart < request.openEndMs || visibleEnd > request.endStartMs)) {
      warnings.add(
        'Lower third for "${speaker.speakerId}" overlaps the open bumper '
        'or end card; the body window still follows the appearance window.',
      );
    }
    return _TimeWindow(
      startMs: start,
      endMs: end,
      visibleStartMs: visibleStart,
      visibleEndMs: visibleEnd,
    );
  }

  void _assignLanes(List<_LowerThirdPlacement> placements) {
    placements.sort((a, b) {
      final byStart = a.window.visibleStartMs.compareTo(b.window.visibleStartMs);
      if (byStart != 0) {
        return byStart;
      }
      return a.speaker.speakerId.compareTo(b.speaker.speakerId);
    });
    final laneEnds = <int>[];
    for (final placement in placements) {
      var lane = 0;
      var found = false;
      for (var i = 0; i < laneEnds.length; i++) {
        if (placement.window.visibleStartMs >= laneEnds[i]) {
          lane = i;
          found = true;
          break;
        }
      }
      if (!found) {
        lane = laneEnds.length;
        laneEnds.add(placement.window.visibleEndMs);
      } else {
        laneEnds[lane] = placement.window.visibleEndMs;
      }
      placement.lane = lane;
    }
  }

  int _laneHeight(
    DeliveryBumperRequest request,
    DeliveryBumperRect safeZone,
    List<_LowerThirdPlacement> placements,
  ) {
    var maxLane = 0;
    for (final placement in placements) {
      if (placement.lane > maxLane) {
        maxLane = placement.lane;
      }
    }
    final laneCount = placements.isEmpty ? 1 : maxLane + 1;
    final preferred = request.preset.id == DeliveryBumperPreset.tiktokShortId
        ? _minMax(20, (safeZone.height * 0.14).round(), 72)
        : _minMax(24, (safeZone.height * 0.16).round(), 96);
    final gap = _minMax(4, (safeZone.height * 0.02).round(), 16);
    final budget = (safeZone.height - gap * (laneCount - 1)) ~/ laneCount;
    if (budget < 16) {
      return 16;
    }
    return preferred < budget ? preferred : budget;
  }

  DeliveryBumperSegment _buildEndCard(
    DeliveryBumperRequest request,
    DeliveryBumperRect safeZone,
  ) {
    final start = request.endStartMs;
    final end = request.programDurationMs;
    final padX = _minMax(8, (safeZone.width * 0.06).round(), safeZone.width ~/ 4);
    final padY = _minMax(8, (safeZone.height * 0.08).round(), safeZone.height ~/ 4);
    final textX = safeZone.x + padX;
    final textW = safeZone.width - padX * 2;
    final textY = safeZone.y + padY;
    final textH = safeZone.height - padY * 2;
    final rows = <_LabeledText>[
      _LabeledText('title', request.title),
      _LabeledText('tagline', request.preset.endTagline),
      _LabeledText('version', request.version),
      _LabeledText('date', request.date),
    ];
    final rowH = (textH / rows.length).floor();
    final titleSize = _fitFontSize(
      preferred: _minMax(16, (safeZone.height * 0.10).round(), 96),
      text: request.title,
      maxWidth: textW,
      maxSize: _minMax(16, (rowH * 0.7).round(), 96),
    );
    final bodySize = _minMax(12, (titleSize * 0.55).round(), titleSize - 2);
    final lines = <DeliveryBumperTextLine>[];
    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      final fontSize = row.role == 'title' ? titleSize : bodySize;
      lines.add(
        DeliveryBumperTextLine(
          role: row.role,
          text: row.text,
          box: DeliveryBumperRect(
            x: textX,
            y: textY + i * rowH,
            width: textW,
            height: rowH > 0 ? rowH : 1,
            frameWidth: request.width,
            frameHeight: request.height,
          ),
          color: request.brandKit.text,
          fontSize: fontSize,
        ),
      );
    }
    return DeliveryBumperSegment(
      id: 'end_card',
      role: DeliveryBumperLayerRole.endCard,
      startMs: start,
      endMs: end,
      visibleStartMs: start,
      visibleEndMs: end,
      plate: safeZone,
      plateColor: request.brandKit.background,
      accentBar: DeliveryBumperRect(
        x: safeZone.x,
        y: safeZone.y,
        width: _minMax(6, (safeZone.width * 0.035).round(), 24),
        height: safeZone.height,
        frameWidth: request.width,
        frameHeight: request.height,
      ),
      accentColor: request.brandKit.accent,
      lines: lines,
    );
  }

  List<_LabeledText> _openRows(DeliveryBumperRequest request) {
    final rows = <_LabeledText>[
      if (request.preset.formalSlate) _LabeledText('label', 'SLATE'),
      _LabeledText('title', request.title),
      _LabeledText(
        'version',
        request.preset.formalSlate ? 'VERSION: ${request.version}' : request.version,
      ),
      _LabeledText(
        'date',
        request.preset.formalSlate ? 'DATE: ${request.date}' : request.date,
      ),
    ];
    if (request.preset.formalSlate) {
      if (request.scene != null) {
        rows.add(_LabeledText('scene', 'SCENE: ${request.scene}'));
      }
      if (request.take != null) {
        rows.add(_LabeledText('take', 'TAKE: ${request.take}'));
      }
      if (request.production != null) {
        rows.add(_LabeledText('production', 'PRODUCTION: ${request.production}'));
      }
    }
    return rows;
  }

  String _compileGraph({
    required DeliveryBumperRequest request,
    required List<DeliveryBumperSegment> segments,
    required DeliveryBumperRect safeZone,
    required String outputFormat,
    required bool preview,
  }) {
    final chunks = <String>['[0:v]format=${preview ? 'rgb24' : 'yuv444p'}'];
    for (final segment in segments) {
      chunks.add(_drawbox(segment.plate, segment.plateColor, segment, 1.0));
      if (segment.accentBar != null && segment.accentColor != null) {
        chunks.add(_drawbox(segment.accentBar!, segment.accentColor!, segment, 1.0));
      }
    }
    for (final segment in segments) {
      for (final line in segment.lines) {
        chunks.add(_drawtext(request, segment, line));
      }
    }
    if (preview && request.includeSafeZoneGuide) {
      chunks.add(
        ',drawbox=x=${safeZone.x}:y=${safeZone.y}:w=${safeZone.width}:'
        'h=${safeZone.height}:color=${request.brandKit.accent.ffmpegColor}'
        '@0.8000:t=2',
      );
    }
    chunks.add(',format=$outputFormat');
    if (preview && request.generatePreviewFrame) {
      chunks.add(",select='eq(n\\,${request.previewFrameIndex})'");
    }
    chunks.add('[vout]');
    return chunks.join();
  }

  String _drawbox(
    DeliveryBumperRect box,
    DeliveryBumperRgb color,
    DeliveryBumperSegment segment,
    double alpha,
  ) {
    return ',drawbox=x=${box.x}:y=${box.y}:w=${box.width}:h=${box.height}:'
        'color=${color.ffmpegColor}@${formatFilterDouble(alpha)}:t=fill:'
        "enable='${_enableExpr(segment)}'";
  }

  String _drawtext(
    DeliveryBumperRequest request,
    DeliveryBumperSegment segment,
    DeliveryBumperTextLine line,
  ) {
    final centered =
        segment.role != DeliveryBumperLayerRole.lowerThird;
    final xExpr = centered
        ? '${line.box.x}+(${line.box.width}-text_w)/2'
        : '${line.box.x}';
    final yExpr = '${line.box.y}+(${line.box.height}-text_h)/2';
    return ",drawtext=font='${_escapeDrawtext(request.brandKit.fontFamily)}':"
        "text='${_escapeDrawtext(line.text)}':x=$xExpr:y=$yExpr:"
        'fontsize=${line.fontSize}:fontcolor=${line.color.ffmpegColor}:'
        "enable='${_enableExpr(segment)}'";
  }

  /// Body-visible window as an FFmpeg enable expression. Commas are
  /// avoided so the expression is legal inside `-filter_complex`.
  String _enableExpr(DeliveryBumperSegment segment) {
    return 'gte(t,${formatFilterSeconds(segment.visibleStartMs)})*'
        'lt(t,${formatFilterSeconds(segment.visibleEndMs)})';
  }

  String _compileAss(
    DeliveryBumperRequest request,
    List<DeliveryBumperSegment> segments,
    DeliveryBumperRect safeZone,
  ) {
    final font = request.brandKit.fontFamily;
    final textColour = request.brandKit.text.assColour;
    final buffer = StringBuffer();
    buffer.writeln('[Script Info]');
    buffer.writeln('Title: Delivery Bumper Plan');
    buffer.writeln('ScriptType: v4.00+');
    buffer.writeln('WrapStyle: 2');
    buffer.writeln('ScaledBorderAndShadow: yes');
    buffer.writeln('YCbCr Matrix: TV.709');
    buffer.writeln('PlayResX: ${request.width}');
    buffer.writeln('PlayResY: ${request.height}');
    buffer.writeln();
    buffer.writeln('[V4+ Styles]');
    buffer.writeln(
      'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, '
      'OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, '
      'ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, '
      'Alignment, MarginL, MarginR, MarginV, Encoding',
    );
    buffer.writeln(
      'Style: Default,$font,24,$textColour,&H000000FF,&H00000000,'
      '&H00000000,0,0,0,0,100,100,0,0,1,0,0,5,${safeZone.x},'
      '${request.width - safeZone.right},${safeZone.y},1',
    );
    buffer.writeln();
    buffer.writeln('[Events]');
    buffer.writeln(
      'Format: Layer, Start, End, Style, Name, MarginL, MarginR, '
      'MarginV, Effect, Text',
    );
    for (final segment in segments) {
      final fade = request.preset.fadeMs;
      final fadeTag = fade > 0 &&
              segment.role == DeliveryBumperLayerRole.lowerThird
          ? '{\\fad($fade,$fade)}'
          : '';
      for (final line in segment.lines) {
        // ASS \pos is the center of the event with Alignment 5.
        final posX = line.box.x + line.box.width ~/ 2;
        final posY = line.box.y + line.box.height ~/ 2;
        final start = formatAssTimecode(segment.visibleStartMs);
        final end = formatAssTimecode(segment.visibleEndMs);
        final text = '$fadeTag{\\pos($posX,$posY)\\fs${line.fontSize}}'
            '${_escapeAss(line.text)}';
        buffer.writeln(
          'Dialogue: 0,$start,$end,Default,${segment.id},0,0,0,,$text',
        );
      }
    }
    return buffer.toString().trimRight();
  }

  void _warnOrientation(DeliveryBumperRequest request, List<String> warnings) {
    if (request.preset.id == DeliveryBumperPreset.tiktokShortId &&
        request.orientation != DeliveryBumperOrientation.portrait) {
      warnings.add(
        'Preset tiktok_short is intended for portrait frames; '
        'got ${request.orientation.id} ${request.sizeToken}.',
      );
    }
  }

  int _fitFontSize({
    required int preferred,
    required String text,
    required int maxWidth,
    required int maxSize,
  }) {
    var size = preferred < maxSize ? preferred : maxSize;
    if (size < 8) {
      size = 8;
    }
    if (text.isEmpty) {
      return size;
    }
    final estimated = (text.length * size * 0.62).ceil();
    if (estimated <= maxWidth) {
      return size;
    }
    final fitted = (maxWidth / (text.length * 0.62)).floor();
    if (fitted < 8) {
      return 8;
    }
    return fitted < size ? fitted : size;
  }

  int _minMax(int min, int value, int max) {
    if (max < min) {
      return min;
    }
    if (value < min) {
      return min;
    }
    if (value > max) {
      return max;
    }
    return value;
  }

  int _compareSegments(DeliveryBumperSegment a, DeliveryBumperSegment b) {
    final byStart = a.startMs.compareTo(b.startMs);
    if (byStart != 0) {
      return byStart;
    }
    final byRole = a.role.index.compareTo(b.role.index);
    if (byRole != 0) {
      return byRole;
    }
    final aSpeaker = a.speakerId ?? '';
    final bSpeaker = b.speakerId ?? '';
    final bySpeaker = aSpeaker.compareTo(bSpeaker);
    if (bySpeaker != 0) {
      return bySpeaker;
    }
    return a.id.compareTo(b.id);
  }

  String _escapeDrawtext(String value) {
    final buffer = StringBuffer();
    for (final code in value.codeUnits) {
      switch (code) {
        case 0x5C: // \
          buffer.write('\\\\');
        case 0x27: // '
          buffer.write("\\'");
        case 0x3A: // :
          buffer.write('\\:');
        case 0x25: // %
          buffer.write('\\%');
        case 0x2C: // ,
          buffer.write('\\,');
        case 0x3B: // ;
          buffer.write('\\;');
        case 0x5B: // [
          buffer.write('\\[');
        case 0x5D: // ]
          buffer.write('\\]');
        default:
          buffer.writeCharCode(code);
      }
    }
    return buffer.toString();
  }

  String _escapeAss(String value) {
    final buffer = StringBuffer();
    for (final code in value.codeUnits) {
      switch (code) {
        case 0x5C: // \
          buffer.write('\\\\');
        case 0x7B: // {
          buffer.write('\\{');
        case 0x7D: // }
          buffer.write('\\}');
        case 0x0A: // newline
          buffer.write('\\N');
        default:
          buffer.writeCharCode(code);
      }
    }
    return buffer.toString();
  }
}

class _LabeledText {
  const _LabeledText(this.role, this.text);

  final String role;
  final String text;
}

class _TimeWindow {
  const _TimeWindow({
    required this.startMs,
    required this.endMs,
    required this.visibleStartMs,
    required this.visibleEndMs,
  });

  final int startMs;
  final int endMs;
  final int visibleStartMs;
  final int visibleEndMs;
}

class _LowerThirdPlacement {
  _LowerThirdPlacement({
    required this.speaker,
    required this.window,
    required this.lane,
  });

  final DeliveryBumperSpeaker speaker;
  final _TimeWindow window;
  int lane;
}
