import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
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
                projectId: 'proj-roundtrip-c15-1',
                namespace: Namespace('studio', 'local', 'test'),
                title: 'Slice C15 Roundtrip UI Test',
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
    capTrackId = 'track-cap-c15';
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

doc.ProjectDocument _mixedExactAndDriftedDoc() {
  return _docWithCues([
    doc.CaptionCue(
      'cue-exact-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
      'Exact integer timing cue',
      manualFields: const {'text'},
    ),
    doc.CaptionCue(
      'cue-ntsc-drift-2',
      doc.TimeRange(doc.Q.of(60060, 30000), doc.Q.of(30031, 30000)),
      'Non-integer 29.97fps cue 字幕',
      manualFields: const {'text'},
    ),
  ]);
}

doc.ProjectDocument _exactOnlyDoc() {
  return _docWithCues([
    doc.CaptionCue(
      'cue-pure-exact-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      'Pure integer second cue',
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

Widget _wrapViewport(Widget child, Size size) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: size.width, child: child),
      ),
    ),
  );
}

void main() {
  group('Slice C15: CaptionSidecarRoundtripAuditStrip polish TDD', () {
    testWidgets(
      'T1: live status badge, accent format chips with Semantics(selected) & all 4 legacy Keys preserved',
      (tester) async {
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarRoundtripAuditStrip(
              document: _mixedExactAndDriftedDoc(),
              initialFormat: doc.CaptionFormat.srt,
            ),
            const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('roundtrip-status-badge')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('roundtrip-status-badge')),
            matching: find.textContaining('可导出（非无损）'),
          ),
          findsOneWidget,
        );

        for (final key in const [
          Key('roundtrip-format-chip-srt'),
          Key('roundtrip-format-chip-vtt'),
          Key('roundtrip-format-chip-ass'),
          Key('roundtrip-rerun-btn'),
        ]) {
          expect(find.byKey(key), findsOneWidget);
        }

        final srtSemantics = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(const Key('roundtrip-format-chip-srt')),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(srtSemantics.properties.selected, isTrue);

        // Switch to ASS without fontPolicy -> fail-closed blocked badge.
        await tester.tap(find.byKey(const Key('roundtrip-format-chip-ass')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('roundtrip-status-badge')),
            matching: find.textContaining('已阻断（不可导出）'),
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('ASS_EXPORT_FONT_POLICY_REQUIRED'),
          findsOneWidget,
        );

        // Switch to overlapping doc in SRT -> CAPTION_OVERLAP blocker.
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarRoundtripAuditStrip(
              document: _overlappingDoc(),
              initialFormat: doc.CaptionFormat.srt,
            ),
            const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('roundtrip-format-chip-srt')));
        await tester.pumpAndSettle();
        expect(find.textContaining('CAPTION_OVERLAP'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: cue diff filter chips (all / drifted / exact) & inline empty state',
      (tester) async {
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarRoundtripAuditStrip(
              document: _mixedExactAndDriftedDoc(),
              initialFormat: doc.CaptionFormat.srt,
            ),
            const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('roundtrip-filter-all')), findsOneWidget);
        expect(
          find.byKey(const Key('roundtrip-filter-drifted')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('roundtrip-filter-exact')), findsOneWidget);
        expect(find.textContaining('cue-exact-1'), findsOneWidget);
        expect(find.textContaining('cue-ntsc-drift-2'), findsOneWidget);

        await tester.tap(find.byKey(const Key('roundtrip-filter-drifted')));
        await tester.pumpAndSettle();
        expect(find.textContaining('cue-exact-1'), findsNothing);
        expect(find.textContaining('cue-ntsc-drift-2'), findsOneWidget);

        await tester.tap(find.byKey(const Key('roundtrip-filter-exact')));
        await tester.pumpAndSettle();
        expect(find.textContaining('cue-exact-1'), findsOneWidget);
        expect(find.textContaining('cue-ntsc-drift-2'), findsNothing);

        // Pure exact doc with drifted filter -> inline empty state.
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarRoundtripAuditStrip(
              document: _exactOnlyDoc(),
              initialFormat: doc.CaptionFormat.srt,
            ),
            const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('roundtrip-filter-drifted')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('roundtrip-filter-empty')), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic audit summary with 6 permanent honesty locks, clipboard copy & auto-reset receipt',
      (tester) async {
        final report = doc.auditCaptionSidecarRoundtrip(
          _mixedExactAndDriftedDoc(),
          doc.CaptionFormat.srt,
        );
        final summary1 =
            CaptionSidecarRoundtripAuditStrip.buildDeterministicAuditSummaryText(
          report,
        );
        final summary2 =
            CaptionSidecarRoundtripAuditStrip.buildDeterministicAuditSummaryText(
          report,
        );
        expect(summary1, equals(summary2));
        for (final lock in const [
          'burnedIntoMp4OrPreview=false',
          'claimsArbitraryAssLosslessRoundtrip=false',
          'hasAnyRealDeviceVerification=false',
          'sixPlatformVerified=false',
          'previewExportConsistent=false',
          'i023Closed=false',
        ]) {
          expect(summary1, contains(lock));
        }

        String? copiedText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarRoundtripAuditStrip(
              document: _mixedExactAndDriftedDoc(),
              initialFormat: doc.CaptionFormat.srt,
            ),
            const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('roundtrip-copied-badge')), findsNothing);
        await tester.tap(find.byKey(const Key('roundtrip-copy-summary-btn')));
        await tester.pumpAndSettle();

        expect(copiedText, equals(summary1));
        expect(find.byKey(const Key('roundtrip-copied-badge')), findsOneWidget);

        // Auto-reset on format switch.
        await tester.tap(find.byKey(const Key('roundtrip-format-chip-vtt')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('roundtrip-copied-badge')), findsNothing);

        // Re-copy then auto-reset on rerun.
        await tester.tap(find.byKey(const Key('roundtrip-copy-summary-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('roundtrip-copied-badge')), findsOneWidget);
        await tester.tap(find.byKey(const Key('roundtrip-rerun-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('roundtrip-copied-badge')), findsNothing);

        // Re-copy then auto-reset on didUpdateWidget document change.
        await tester.tap(find.byKey(const Key('roundtrip-copy-summary-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('roundtrip-copied-badge')), findsOneWidget);
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarRoundtripAuditStrip(
              document: _exactOnlyDoc(),
              initialFormat: doc.CaptionFormat.srt,
            ),
            const Size(1280, 800),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('roundtrip-copied-badge')), findsNothing);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, >=48x48dp touch & zero dialogs',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() => FlutterError.onError = prevOnError);

        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(
            _wrapViewport(
              CaptionSidecarRoundtripAuditStrip(
                document: _mixedExactAndDriftedDoc(),
                initialFormat: doc.CaptionFormat.srt,
              ),
              size,
            ),
          );
          await tester.pumpAndSettle();

          for (final key in const [
            Key('roundtrip-format-chip-srt'),
            Key('roundtrip-format-chip-vtt'),
            Key('roundtrip-format-chip-ass'),
            Key('roundtrip-rerun-btn'),
            Key('roundtrip-copy-summary-btn'),
            Key('roundtrip-filter-all'),
            Key('roundtrip-filter-drifted'),
            Key('roundtrip-filter-exact'),
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height at $size',
            );
          }

          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
        }

        final overflowErrors = errors
            .where((e) => e.toString().contains('overflowed'))
            .toList();
        expect(overflowErrors, isEmpty);
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on caption_sidecar_roundtrip_audit_strip.dart',
      () {
        final file = File('lib/caption_sidecar_roundtrip_audit_strip.dart');
        expect(file.existsSync(), isTrue);
        final codeLines = file
            .readAsLinesSync()
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'showModalBottomSheet',
          'package:studio_sdk/studio_sdk.dart',
        ]) {
          expect(
            codeLines,
            isNot(contains(forbidden)),
            reason: 'Forbidden token found: $forbidden',
          );
        }
      },
    );
  });
}
