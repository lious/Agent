import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_roundtrip_audit_strip.dart';

doc.ProjectDocument _docWithCues(List<doc.CaptionCue> cues) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-roundtrip-ui-1',
                namespace: Namespace('studio', 'local', 'test'),
                title: 'Batch10 Roundtrip UI Test',
              ).toJson(),
            ),
          )
          as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'track-cap-b10';
    tracks.add(<String, dynamic>{
      'id': capTrackId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'Captions',
      'locked': false,
      'syncLock': false,
      'targeted': false,
      'busId': null,
      'muted': false,
      'solo': false,
      'order': tracks.length,
      'items': <dynamic>[],
    });
  }
  var maxEnd = doc.Q.of(0);
  for (final cue in cues) {
    final end = cue.range.start + cue.range.duration;
    if (end.compareTo(maxEnd) > 0) {
      maxEnd = end;
    }
  }
  seq['duration'] = maxEnd.toJson();
  raw['captions'] = <dynamic>[
    for (final cue in cues) cue.toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

doc.ProjectDocument _nonIntegerFrameDoc() {
  // 29.97fps frame 1 = 1001/30000 s (~33.3667 ms) -> quantizes in SRT (ms) & ASS (cs).
  return _docWithCues([
    doc.CaptionCue(
      'cue-ntsc-1',
      doc.TimeRange(doc.Q.of(1001, 30000), doc.Q.of(30030, 30000)),
      'Hello 29.97fps 字幕',
      manualFields: const {'text'},
    ),
  ]);
}

doc.ProjectDocument _overlappingDoc() {
  return _docWithCues([
    doc.CaptionCue(
      'cue-ov-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
      'First overlapping cue',
    ),
    doc.CaptionCue(
      'cue-ov-2',
      doc.TimeRange(doc.Q.of(2), doc.Q.of(3)),
      'Second overlapping cue',
    ),
  ]);
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 900, child: child),
      ),
    ),
  );
}

void main() {
  group('CaptionSidecarRoundtripAuditStrip (Batch 10 TDD)', () {
    testWidgets(
      'T1: switches SRT/VTT/ASS and honestly displays quantized drift with lossless=false',
      (tester) async {
        final reports = <doc.CaptionSidecarRoundtripAuditReport>[];
        await tester.pumpWidget(
          _wrap(
            CaptionSidecarRoundtripAuditStrip(
              document: _nonIntegerFrameDoc(),
              initialFormat: doc.CaptionFormat.srt,
              onReportUpdated: reports.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(reports, isNotEmpty);
        expect(reports.last.format, doc.CaptionFormat.srt);
        expect(reports.last.ready, isTrue);
        expect(reports.last.lossless, isFalse);
        expect(reports.last.quantizedCueIds, contains('cue-ntsc-1'));

        expect(find.textContaining('可导出（非无损）'), findsOneWidget);
        expect(find.textContaining('cue-ntsc-1'), findsWidgets);

        await tester.tap(
          find.byKey(const Key('roundtrip-format-chip-vtt')),
        );
        await tester.pumpAndSettle();
        expect(reports.last.format, doc.CaptionFormat.vtt);
        expect(reports.last.ready, isTrue);

        await tester.tap(
          find.byKey(const Key('roundtrip-rerun-btn')),
        );
        await tester.pumpAndSettle();
        expect(reports.length, greaterThanOrEqualTo(3));
      },
    );

    testWidgets(
      'T2: fail-closed displays ASS_EXPORT_FONT_POLICY_REQUIRED and CAPTION_OVERLAP blockers',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            CaptionSidecarRoundtripAuditStrip(
              document: _nonIntegerFrameDoc(),
              initialFormat: doc.CaptionFormat.ass,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('已阻断'), findsOneWidget);
        expect(
          find.textContaining('ASS_EXPORT_FONT_POLICY_REQUIRED'),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _wrap(
            CaptionSidecarRoundtripAuditStrip(
              document: _overlappingDoc(),
              initialFormat: doc.CaptionFormat.srt,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('已阻断'), findsOneWidget);
        expect(find.textContaining('CAPTION_OVERLAP'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: enforces >=48x48dp touch targets, zero dialogs, and permanent honesty notice',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            CaptionSidecarRoundtripAuditStrip(
              document: _nonIntegerFrameDoc(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final key in const [
          Key('roundtrip-format-chip-srt'),
          Key('roundtrip-format-chip-vtt'),
          Key('roundtrip-format-chip-ass'),
          Key('roundtrip-rerun-btn'),
        ]) {
          final size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key width');
          expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key height');
        }

        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.textContaining('仅审计独立字幕边车往返，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。'),
          findsOneWidget,
        );
      },
    );
  });
}
