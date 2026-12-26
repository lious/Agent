import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_import_diagnostics_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _projectWithManualCaption({bool lockedTrack = false}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-caption-c30',
                namespace: Namespace('studio', 'local', 'test'),
                title: '字幕预检 C30 测试工程',
              ).toJson(),
            ),
          )
          as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      t['locked'] = lockedTrack;
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'track-cap-1';
    tracks.add(<String, dynamic>{
      'id': capTrackId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'Captions',
      'locked': lockedTrack,
      'syncLock': false,
      'targeted': false,
      'busId': null,
      'muted': false,
      'solo': false,
      'order': tracks.length,
      'items': <dynamic>[],
    });
  }
  seq['duration'] = doc.Q.of(2).toJson();
  raw['captions'] = <dynamic>[
    doc.CaptionCue(
      'cue-manual-c30',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '手改过的原字幕',
      manualFields: const {'text'},
    ).toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

const String _validSrtSample = '''1
00:00:00,000 --> 00:00:01,500
第一句安全字幕
''';

const String _overlappingSrtSample = '''1
00:00:00,000 --> 00:00:02,000
第一句

2
00:00:01,000 --> 00:00:03,000
重叠的第二句
''';

const String _warningAssSample = '''[Script Info]
Title: C30 Demo
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Custom,MissingFont,28,&H00FFFFFF,&H000000FF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,2,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
Dialogue: 0,0:00:00.00,0:00:01.50,Custom,,0,0,0,,{\\b1}Hello 😀\\Nשלום
''';

bool _hasLiveRegion(WidgetTester tester, Finder finder) {
  final widget = tester.widget(finder);
  if (widget is Semantics && widget.properties.liveRegion == true) {
    return true;
  }
  final ancestor = find.ancestor(
    of: finder,
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.liveRegion == true,
    ),
  );
  if (ancestor.evaluate().isNotEmpty) {
    return true;
  }
  final descendant = find.descendant(
    of: finder,
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.liveRegion == true,
    ),
  );
  return descendant.evaluate().isNotEmpty;
}

Semantics _findButtonSemanticsFor(WidgetTester tester, Finder target) {
  final ancestor = find.ancestor(
    of: target,
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.button == true,
    ),
  );
  expect(
    ancestor,
    findsWidgets,
    reason: 'Target $target must be wrapped in Semantics(button: true)',
  );
  final mergeAncestor = find.ancestor(
    of: target,
    matching: find.byType(MergeSemantics),
  );
  expect(
    mergeAncestor,
    findsWidgets,
    reason: 'Target $target must be wrapped in MergeSemantics',
  );
  return tester.widget<Semantics>(ancestor.first);
}

void main() {
  group('Slice C30: CaptionSidecarImportDiagnosticsStrip CapCut dark a11y & honesty locks', () {
    testWidgets(
      'T1: preserves all legacy Keys via static constants, exposes 4-state liveRegion statusBadgeKey & alert liveRegions',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          expect(
            CaptionSidecarImportDiagnosticsStrip.stripKey,
            const Key('caption-import-diagnostics-strip'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.statusBadgeKey,
            const Key('caption-import-status-badge'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey,
            const Key('caption-import-copied-badge'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.textFieldKey,
            const Key('caption-import-text-field'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.inspectButtonKey,
            const Key('caption-import-inspect-button'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.applyButtonKey,
            const Key('caption-import-apply-button'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.clearButtonKey,
            const Key('caption-import-clear-button'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.copySummaryButtonKey,
            const Key('caption-import-copy-summary'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.parseErrorKey,
            const Key('caption-import-parse-error'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.internalOverlapsKey,
            const Key('caption-internal-overlaps-list'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.manualConflictsKey,
            const Key('caption-manual-conflicts-list'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.warningsListKey,
            const Key('caption-import-warnings-list'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.formatChipKey(
              doc.CaptionFormat.srt,
            ),
            const Key('caption-format-srt'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.formatChipKey(
              doc.CaptionFormat.vtt,
            ),
            const Key('caption-format-vtt'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.formatChipKey(
              doc.CaptionFormat.ass,
            ),
            const Key('caption-format-ass'),
          );
          expect(
            CaptionSidecarImportDiagnosticsStrip.manualConflictItemKey(
              0,
              'cue-manual-c30',
            ),
            const Key('caption-manual-conflict-0-cue-manual-c30'),
          );

          // State 1: Idle (empty initialText)
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.stripKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(CaptionSidecarImportDiagnosticsStrip.statusBadgeKey),
            ),
            isTrue,
          );
          expect(
            find.byKey(const Key('caption-import-ready-badge')),
            findsNothing,
          );
          expect(
            find.byKey(const Key('caption-import-blocked-badge')),
            findsNothing,
          );

          // State 2: Parse error (tap inspect with empty text)
          await tester.tap(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.inspectButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.parseErrorKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(CaptionSidecarImportDiagnosticsStrip.parseErrorKey),
            ),
            isTrue,
          );

          // State 3: Blocked with overlaps + manual conflicts
          final targetDoc = _projectWithManualCaption(lockedTrack: true);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    key: const ValueKey('blocked-strip'),
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _overlappingSrtSample,
                    targetDocument: targetDoc,
                    targetTrackId: 'track-cap-1',
                    onApplyVerifiedReport: (_) {},
                    onSelectConflictCueId: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('caption-import-blocked-badge')),
            findsOneWidget,
          );
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(CaptionSidecarImportDiagnosticsStrip.statusBadgeKey),
            ),
            isTrue,
          );
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(
                CaptionSidecarImportDiagnosticsStrip.internalOverlapsKey,
              ),
            ),
            isTrue,
          );
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(
                CaptionSidecarImportDiagnosticsStrip.manualConflictsKey,
              ),
            ),
            isTrue,
          );

          // State 4: Ready with ASS style/font warnings
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    key: ValueKey('ready-ass-strip'),
                    initialFormat: doc.CaptionFormat.ass,
                    initialText: _warningAssSample,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('caption-import-ready-badge')),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.warningsListKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(CaptionSidecarImportDiagnosticsStrip.warningsListKey),
            ),
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: format chips, 4 top actions & conflict items expose MergeSemantics + Semantics(button, selected, enabled) with fail-closed apply',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final targetDoc = _projectWithManualCaption(lockedTrack: true);
          var applyCount = 0;
          final selectedConflicts = <String>[];

          // Blocked case: overlap + manual conflict -> apply enabled == false
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    key: const ValueKey('sem-blocked'),
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _overlappingSrtSample,
                    targetDocument: targetDoc,
                    targetTrackId: 'track-cap-1',
                    onApplyVerifiedReport: (_) => applyCount++,
                    onSelectConflictCueId: selectedConflicts.add,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final srtSem = _findButtonSemanticsFor(
            tester,
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.formatChipKey(
                doc.CaptionFormat.srt,
              ),
            ),
          );
          expect(srtSem.properties.selected, isTrue);
          expect(srtSem.properties.enabled, isTrue);

          final vttSem = _findButtonSemanticsFor(
            tester,
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.formatChipKey(
                doc.CaptionFormat.vtt,
              ),
            ),
          );
          expect(vttSem.properties.selected, isFalse);
          expect(vttSem.properties.enabled, isTrue);

          final assSem = _findButtonSemanticsFor(
            tester,
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.formatChipKey(
                doc.CaptionFormat.ass,
              ),
            ),
          );
          expect(assSem.properties.selected, isFalse);
          expect(assSem.properties.enabled, isTrue);

          for (final key in [
            CaptionSidecarImportDiagnosticsStrip.inspectButtonKey,
            CaptionSidecarImportDiagnosticsStrip.clearButtonKey,
            CaptionSidecarImportDiagnosticsStrip.copySummaryButtonKey,
          ]) {
            final sem = _findButtonSemanticsFor(tester, find.byKey(key));
            expect(sem.properties.enabled, isTrue);
          }

          final blockedApplySem = _findButtonSemanticsFor(
            tester,
            find.byKey(CaptionSidecarImportDiagnosticsStrip.applyButtonKey),
          );
          expect(blockedApplySem.properties.enabled, isFalse);

          final conflictFinder = find.byKey(
            CaptionSidecarImportDiagnosticsStrip.manualConflictItemKey(
              0,
              'cue-manual-c30',
            ),
          );
          final conflictSem = _findButtonSemanticsFor(tester, conflictFinder);
          expect(conflictSem.properties.enabled, isTrue);
          await tester.tap(conflictFinder);
          await tester.pumpAndSettle();
          expect(selectedConflicts, ['cue-manual-c30']);
          expect(applyCount, 0);

          // Safe case without callback -> apply enabled == false (read-only mode)
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    key: ValueKey('sem-readonly'),
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _validSrtSample,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final readonlyApplySem = _findButtonSemanticsFor(
            tester,
            find.byKey(CaptionSidecarImportDiagnosticsStrip.applyButtonKey),
          );
          expect(readonlyApplySem.properties.enabled, isFalse);

          // Safe case with callback -> apply enabled == true
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    key: const ValueKey('sem-ready'),
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _validSrtSample,
                    onApplyVerifiedReport: (_) => applyCount++,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final readyApplySem = _findButtonSemanticsFor(
            tester,
            find.byKey(CaptionSidecarImportDiagnosticsStrip.applyButtonKey),
          );
          expect(readyApplySem.properties.enabled, isTrue);
          await tester.tap(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.applyButtonKey),
          );
          await tester.pumpAndSettle();
          expect(applyCount, 1);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock buildDeterministicImportSummaryText carries 6 permanentHonestyLocks, triggers onSummaryCopied & resets timer-free across routes',
      (tester) async {
        final handle = tester.ensureSemantics();
        final copiedTexts = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              copiedTexts.add(args['text'] as String);
            }
            return null;
          },
        );
        try {
          expect(
            CaptionSidecarImportDiagnosticsStrip.permanentHonestyLocks,
            const <String>[
              'sidecarOnly=true',
              'burnedIntoMp4=false',
              'burnedIntoPreview=false',
              'arbitraryAssLosslessClaimed=false',
              'previewExportConsistent=false',
              'silentOverwriteManualEdits=false',
            ],
          );

          final report = doc.inspectCaptionSidecarImport(
            _validSrtSample,
            doc.CaptionFormat.srt,
          );
          final summaryA = CaptionSidecarImportDiagnosticsStrip
              .buildDeterministicImportSummaryText(report);
          final summaryB = CaptionSidecarImportDiagnosticsStrip
              .buildDeterministicImportSummaryText(report);
          expect(summaryA, summaryB);
          for (final lock
              in CaptionSidecarImportDiagnosticsStrip.permanentHonestyLocks) {
            expect(summaryA, contains(lock));
          }

          var callbackCount = 0;
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _validSrtSample,
                    onSummaryCopied: () => callbackCount++,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Copy -> callback fires & liveRegion copiedBadge appears
          await tester.tap(
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.copySummaryButtonKey,
            ),
          );
          await tester.pumpAndSettle();
          expect(callbackCount, 1);
          expect(copiedTexts, [summaryA]);
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegion(
              tester,
              find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            ),
            isTrue,
          );

          // Route 1: text edit resets _copiedSummary
          await tester.enterText(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.textFieldKey),
            '$_validSrtSample ',
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Route 2: format switch resets _copiedSummary
          await tester.tap(
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.copySummaryButtonKey,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.formatChipKey(
                doc.CaptionFormat.ass,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsNothing,
          );

          // Switch back to SRT & copy -> Route 3: didUpdateWidget targetTrackId change resets
          await tester.tap(
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.formatChipKey(
                doc.CaptionFormat.srt,
              ),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.copySummaryButtonKey,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsOneWidget,
          );

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _validSrtSample,
                    targetTrackId: 'track-updated',
                    onSummaryCopied: () => callbackCount++,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again -> Route 4: Clear resets _copiedSummary
          await tester.tap(
            find.byKey(
              CaptionSidecarImportDiagnosticsStrip.copySummaryButtonKey,
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.clearButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarImportDiagnosticsStrip.copiedBadgeKey),
            findsNothing,
          );
          expect(callbackCount, 4);
        } finally {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow, zero dialogs & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final targetDoc = _projectWithManualCaption(lockedTrack: true);
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];

        for (final size in viewports) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: CaptionSidecarImportDiagnosticsStrip(
                    initialFormat: doc.CaptionFormat.srt,
                    initialText: _overlappingSrtSample,
                    targetDocument: targetDoc,
                    targetTrackId: 'track-cap-1',
                    onApplyVerifiedReport: (_) {},
                    onSelectConflictCueId: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'No RenderFlex overflow at $size',
          );
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(Dialog), findsNothing);

          for (final key in [
            CaptionSidecarImportDiagnosticsStrip.formatChipKey(
              doc.CaptionFormat.srt,
            ),
            CaptionSidecarImportDiagnosticsStrip.formatChipKey(
              doc.CaptionFormat.vtt,
            ),
            CaptionSidecarImportDiagnosticsStrip.formatChipKey(
              doc.CaptionFormat.ass,
            ),
            CaptionSidecarImportDiagnosticsStrip.inspectButtonKey,
            CaptionSidecarImportDiagnosticsStrip.applyButtonKey,
            CaptionSidecarImportDiagnosticsStrip.clearButtonKey,
            CaptionSidecarImportDiagnosticsStrip.copySummaryButtonKey,
            CaptionSidecarImportDiagnosticsStrip.manualConflictItemKey(
              0,
              'cue-manual-c30',
            ),
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48dp at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48dp at $size',
            );
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test(
      'T5: static Web-safe, zero-new-import, redline, Clip.antiAlias & 6 permanentHonestyLocks guard',
      () {
        final src = File(
          'lib/caption_sidecar_import_diagnostics_strip.dart',
        ).readAsStringSync();
        final codeLines = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
        ]) {
          expect(
            codeLines,
            isNot(contains(forbidden)),
            reason: 'Forbidden token found in code: $forbidden',
          );
        }

        expect(codeLines, contains('Clip.antiAlias'));
        expect(codeLines, contains('liveRegion: true'));
        expect(codeLines, contains('MergeSemantics'));
        expect(codeLines, contains('permanentHonestyLocks'));
        for (final lock
            in CaptionSidecarImportDiagnosticsStrip.permanentHonestyLocks) {
          expect(codeLines, contains(lock));
        }
      },
    );
  });
}
