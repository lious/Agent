import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

import 'caption_source_anchor_test.dart' as src;

ProjectDocument _makeDocWithCaptions({
  required List<CaptionCue> captions,
  bool trackLocked = false,
}) {
  final raw = jsonDecode(jsonEncode(src.linked().$1.toJson())) as Map<String, dynamic>;
  final tracks = (((raw['sequences'] as List).first as Map<String, dynamic>)['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      t['locked'] = trackLocked;
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'cap-batch5-track';
    final template = Map<String, dynamic>.from(tracks.first);
    template['id'] = capTrackId;
    template['kind'] = 'caption';
    template['name'] = 'Captions';
    template['locked'] = trackLocked;
    template['muted'] = false;
    template['solo'] = false;
    template['order'] = tracks.length;
    template['items'] = <dynamic>[];
    tracks.add(template);
  }
  raw['captions'] = [
    for (final c in captions) c.toProjectJson(capTrackId),
  ];
  return ProjectDocument.fromJson(raw);
}

void main() {
  group('Batch 5: caption sidecar import diagnostics & manual-lock conflicts', () {
    test(
      '1. maps all SRT/VTT/ASS import warnings to Chinese and reports RTL/Emoji/multiline/29.97fps stats',
      () {
        const allImportWarnings = <String>{
          'SUBTITLE_MARKUP_DROPPED',
          'ASS_OVERRIDE_DROPPED',
          'ASS_STYLE_FORMAT_DROPPED',
          'ASS_STYLE_FIELDS_DROPPED',
          'ASS_STYLE_FONT_NOT_RENDERED',
          'ASS_STYLE_FONT_UNRESOLVED:MissingSans',
          'ASS_EVENT_DROPPED',
          'ASS_EVENT_STYLE_DROPPED',
          'WEBVTT_METADATA_DROPPED',
          'WEBVTT_CUE_SETTINGS_DROPPED',
          'ASS_FONT_FALLBACK_SUBSTITUTED:MissingSans->Noto Sans',
          'ASS_FONT_LAYOUT_CHANGED:MissingSans->Noto Sans',
        };
        final descriptions = describeCaptionImportWarnings(allImportWarnings);
        expect(descriptions.length, allImportWarnings.length);
        final chineseRe = RegExp(r'[\u4E00-\u9FFF]');
        for (final desc in descriptions) {
          expect(desc.trim(), isNotEmpty);
          expect(chineseRe.hasMatch(desc), isTrue, reason: desc);
        }

        const vttText = '''WEBVTT

NOTE header metadata

00:00:00.033 --> 00:00:01.034 align:start position:10%
<b>مرحبا</b> 😀
第二行中文
''';
        final vttReport = inspectCaptionSidecarImport(
          vttText,
          CaptionFormat.vtt,
        );
        expect(vttReport.importReady, isTrue);
        expect(vttReport.cues, hasLength(1));
        expect(
          vttReport.warnings,
          containsAll(<String>[
            'WEBVTT_METADATA_DROPPED',
            'WEBVTT_CUE_SETTINGS_DROPPED',
            'SUBTITLE_MARKUP_DROPPED',
          ]),
        );
        expect(vttReport.warningDescriptions.length, vttReport.warnings.length);
        expect(vttReport.hasRtl, isTrue);
        expect(vttReport.hasEmoji, isTrue);
        expect(vttReport.hasMultiline, isTrue);
        expect(vttReport.hasNonIntegerTimecodes, isTrue);
        expect(vttReport.detectedScripts, containsAll(<String>['Arab', 'Zsye', 'Han']));

        const assText = '''[Script Info]
Title: Test

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,MissingSans,48,&H00FFFFFF,&H000000FF,&H00000000,&H64000000,0,0,0,0,100,100,0,0,1,2,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Comment: 0,0:00:00.00,0:00:01.00,Default,,0,0,0,,ignored comment
Dialogue: 0,0:00:00.00,0:00:02.00,CustomStyle,,0,0,0,,{\\b1}Hello\\NWorld
''';
        final fontPolicy = AssFontLayoutPolicy(
          requestedFontFamily: 'MissingSans',
          fallbackFontFamilies: const ['Noto Sans'],
          availableFontFamilies: const {'Noto Sans'},
          scriptCoverage: const {'Noto Sans': {'Latn'}},
        );
        final assReport = inspectCaptionSidecarImport(
          assText,
          CaptionFormat.ass,
          fontPolicy: fontPolicy,
        );
        expect(assReport.importReady, isTrue);
        expect(
          assReport.warnings,
          containsAll(<String>[
            'ASS_STYLE_FIELDS_DROPPED',
            'ASS_STYLE_FONT_NOT_RENDERED',
            'ASS_EVENT_DROPPED',
            'ASS_OVERRIDE_DROPPED',
            'ASS_FONT_SUBSTITUTED:MissingSans->Noto Sans',
            'ASS_LAYOUT_MAY_CHANGE',
          ]),
        );
        expect(assReport.warningDescriptions.length, assReport.warnings.length);
      },
    );

    test(
      '2. reports internal overlapping cues as importReady == false without throwing or weakening CaptionStore',
      () {
        const overlappingSrt = '''1
00:00:00,000 --> 00:00:02,500
第一句

2
00:00:02,000 --> 00:00:04,000
第二句重叠
''';
        final report = inspectCaptionSidecarImport(
          overlappingSrt,
          CaptionFormat.srt,
        );
        expect(report.importReady, isFalse);
        expect(report.internalOverlaps, hasLength(1));
        expect(report.internalOverlaps.first.overlapRange.start, Q.of(2));
        expect(report.internalOverlaps.first.overlapRange.end, Q.of(5, 2));
        expect(report.internalOverlaps.first.overlapDuration, Q.of(1, 2));

        // CaptionStore fail-closed admission remains strictly intact.
        expect(
          () => CaptionStore(report.cues),
          throwsA(
            isA<StudioException>().having((e) => e.code, 'code', 'CAPTION_OVERLAP'),
          ),
        );
      },
    );

    test(
      '3. detects manualFields & locked caption track conflicts without mutating document, and clean import toJson is byte-deterministic',
      () {
        final manualCue = CaptionCue(
          'c-manual',
          TimeRange(Q.of(1), Q.of(2)),
          '手改字幕不可被覆盖',
          manualFields: const {'text', 'timing'},
        );
        final manualDoc = _makeDocWithCaptions(
          trackLocked: false,
          captions: <CaptionCue>[manualCue],
        );
        final beforeJson = jsonEncode(manualDoc.toJson());

        const collidingSrt = '''1
00:00:02,000 --> 00:00:04,000
新导入字幕
''';
        final conflictReport = inspectCaptionSidecarImport(
          collidingSrt,
          CaptionFormat.srt,
          targetDocument: manualDoc,
        );
        expect(conflictReport.importReady, isFalse);
        expect(conflictReport.internalOverlaps, isEmpty);
        expect(conflictReport.documentOverlaps, hasLength(1));
        expect(conflictReport.manualConflicts, hasLength(1));
        final conflict = conflictReport.manualConflicts.first;
        expect(conflict.importedCueIndex, 0);
        expect(conflict.existingCueId, 'c-manual');
        expect(conflict.manualFields, containsAll(<String>['text', 'timing']));
        expect(conflict.trackLocked, isFalse);
        expect(conflict.overlapStart, Q.of(2));
        expect(conflict.overlapEnd, Q.of(3));
        // Original document is untouched.
        expect(jsonEncode(manualDoc.toJson()), beforeJson);

        final lockedCue = CaptionCue(
          'c-locked',
          TimeRange(Q.of(1), Q.of(2)),
          '锁定轨道字幕',
        );
        final lockedDoc = _makeDocWithCaptions(
          trackLocked: true,
          captions: <CaptionCue>[lockedCue],
        );
        final lockedReport = inspectCaptionSidecarImport(
          collidingSrt,
          CaptionFormat.srt,
          targetDocument: lockedDoc,
        );
        expect(lockedReport.importReady, isFalse);
        expect(lockedReport.manualConflicts, hasLength(1));
        expect(lockedReport.manualConflicts.first.existingCueId, 'c-locked');
        expect(lockedReport.manualConflicts.first.trackLocked, isTrue);

        // Clean non-overlapping import (exact adjacency at 3.0s is NOT overlap).
        const cleanSrt = '''1
00:00:03,000 --> 00:00:05,000
无冲突新增字幕
''';
        final clean1 = inspectCaptionSidecarImport(
          cleanSrt,
          CaptionFormat.srt,
          targetDocument: manualDoc,
        );
        final clean2 = inspectCaptionSidecarImport(
          cleanSrt,
          CaptionFormat.srt,
          targetDocument: manualDoc,
        );
        expect(clean1.importReady, isTrue);
        expect(clean1.internalOverlaps, isEmpty);
        expect(clean1.documentOverlaps, isEmpty);
        expect(clean1.manualConflicts, isEmpty);
        expect(jsonEncode(clean1.toJson()), jsonEncode(clean2.toJson()));
      },
    );
  });
}
