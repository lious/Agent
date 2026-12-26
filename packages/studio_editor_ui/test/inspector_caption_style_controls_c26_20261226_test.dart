import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_caption_style_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

File _resolveFixture() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('local-video.json fixture not found');
}

doc.ProjectDocument _buildDocument({
  bool includeCaptions = true,
  bool lockTrack1 = false,
}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final blobs = raw['blobs'] as List;
  final videoBlobHash = (blobs.first as Map)['hash'] as String;

  (raw['fontRefs'] as List).add({
    'id': 'font-noto',
    'family': 'Noto Sans CJK SC',
    'style': 'Regular',
    'hash': videoBlobHash,
    'licenseRef': null,
    'embedAllowed': true,
    'fallbackFamilies': <String>[],
  });

  if (includeCaptions) {
    final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
    final tracks = seq['tracks'] as List;
    tracks.add({
      'id': 't-cap-1',
      'sequenceId': seq['id'],
      'name': 'Captions 1',
      'kind': 'caption',
      'order': tracks.length,
      'locked': lockTrack1,
      'muted': false,
      'solo': false,
      'syncLock': true,
      'targeted': true,
      'busId': null,
      'items': <Object>[],
    });
    (raw['captions'] as List).addAll([
      doc.CaptionCue(
        'cap-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
        '第一条手改字幕',
      ).toProjectJson('t-cap-1'),
      doc.CaptionCue(
        'cap-2',
        doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
        '第二条字幕',
      ).toProjectJson('t-cap-1'),
    ]);
  }

  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _mountSession(doc.ProjectDocument initial) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(initial);
  return session;
}

Widget _wrapPanel(
  DesktopWorkbenchSession session, {
  ValueChanged<String>? onSummaryCopied,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: InspectorCaptionStyleControls(
          controller: session.professional,
          onSummaryCopied: onSummaryCopied,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice C26: InspectorCaptionStyleControls CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 5-state liveRegion statusBadgeKey & Fail-Closed hides copy on empty',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          // 1) Empty state -> 无文档字幕 + copySummaryKey hidden Fail-Closed
          final emptySession = _mountSession(_buildDocument(includeCaptions: false));
          addTearDown(emptySession.dispose);
          await tester.pumpWidget(_wrapPanel(emptySession));
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('inspector-caption-style-section')),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('inspector-caption-style-empty')),
            findsOneWidget,
          );
          expect(
            find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            find.descendant(
              of: find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
              matching: find.textContaining('无文档字幕'),
            ),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
          expect(
            find.byKey(InspectorCaptionStyleControls.copySummaryKey),
            findsNothing,
          );

          // 2) Default (unwritten) -> 默认样式 · 未写入 + copySummaryKey shown
          final session = _mountSession(_buildDocument());
          addTearDown(session.dispose);
          await tester.pumpWidget(_wrapPanel(session));
          await tester.pumpAndSettle();

          expect(
            find.descendant(
              of: find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
              matching: find.textContaining('默认样式'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(InspectorCaptionStyleControls.copySummaryKey),
            findsOneWidget,
          );

          // 3) Enabled -> 样式已启用
          await tester.tap(
            find.byKey(const Key('inspector-caption-style-preset-black_box')),
          );
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
              matching: find.textContaining('样式已启用'),
            ),
            findsOneWidget,
          );

          // 4) Disabled -> 样式已停用
          await tester.tap(
            find.byKey(const Key('inspector-caption-style-toggle-enabled')),
          );
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
              matching: find.textContaining('样式已停用'),
            ),
            findsOneWidget,
          );

          // 5) Locked track -> 字幕轨已锁定（FIELD_LOCKED）
          final lockedSession = _mountSession(_buildDocument(lockTrack1: true));
          addTearDown(lockedSession.dispose);
          await tester.pumpWidget(_wrapPanel(lockedSession));
          await tester.pumpAndSettle();
          expect(
            find.descendant(
              of: find.byKey(InspectorCaptionStyleControls.statusBadgeKey),
              matching: find.textContaining('字幕轨已锁定'),
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const Key('inspector-caption-style-locked-banner')),
            findsOneWidget,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: exposes MergeSemantics + Semantics(button, selected, enabled) and liveRegion banners',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final session = _mountSession(_buildDocument());
          addTearDown(session.dispose);
          await tester.pumpWidget(_wrapPanel(session));
          await tester.pumpAndSettle();

          // cap-1 selected, cap-2 unselected
          final cap1Flags = tester
              .getSemantics(
                find.byKey(const Key('inspector-caption-style-select-cap-1')),
              )
              .flagsCollection;
          expect(cap1Flags.isButton, isTrue);
          expect(cap1Flags.isSelected, Tristate.isTrue);

          final cap2Flags = tester
              .getSemantics(
                find.byKey(const Key('inspector-caption-style-select-cap-2')),
              )
              .flagsCollection;
          expect(cap2Flags.isButton, isTrue);
          expect(cap2Flags.isSelected, isNot(Tristate.isTrue));

          // remove-all disabled initially
          final removeAllFlags = tester
              .getSemantics(
                find.byKey(const Key('inspector-caption-style-remove-all')),
              )
              .flagsCollection;
          expect(removeAllFlags.isButton, isTrue);
          expect(removeAllFlags.isEnabled, Tristate.isFalse);

          // Apply black_box -> preset selected, bg-toggle selected, toggle-enabled selected, outcome liveRegion
          await tester.tap(
            find.byKey(const Key('inspector-caption-style-preset-black_box')),
          );
          await tester.pumpAndSettle();

          expect(
            tester
                .getSemantics(
                  find.byKey(
                    const Key('inspector-caption-style-preset-black_box'),
                  ),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(const Key('inspector-caption-style-bg-toggle')),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    const Key('inspector-caption-style-toggle-enabled'),
                  ),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(const Key('inspector-caption-style-font-default')),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(const Key('inspector-caption-style-outcome')),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: zero-clock deterministic summary, clipboard copy, 3-route timer-free reset & didUpdateWidget reset',
      (tester) async {
        final handle = tester.ensureSemantics();
        String? clipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardText = args['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        try {
          final sessionA = _mountSession(_buildDocument());
          final sessionB = _mountSession(_buildDocument());
          addTearDown(sessionA.dispose);
          addTearDown(sessionB.dispose);

          final copiedHistory = <String>[];
          await tester.pumpWidget(
            _wrapPanel(sessionA, onSummaryCopied: copiedHistory.add),
          );
          await tester.pumpAndSettle();

          // Deterministic pure static summary
          final jsonA = sessionA.professional.nleDocument.toJson();
          final s1 = InspectorCaptionStyleControls
              .buildDeterministicStyleSummary(jsonA, activeCaptionId: 'cap-1');
          final s2 = InspectorCaptionStyleControls
              .buildDeterministicStyleSummary(jsonA, activeCaptionId: 'cap-1');
          expect(s1, equals(s2));
          for (final lock
              in InspectorCaptionStyleControls.permanentHonestyLocks) {
            expect(s1, contains(lock));
          }

          // Tap copy -> writes clipboard, fires callback, shows liveRegion copiedNoticeKey
          await tester.tap(
            find.byKey(InspectorCaptionStyleControls.copySummaryKey),
          );
          await tester.pumpAndSettle();
          expect(clipboardText, equals(s1));
          expect(copiedHistory, hasLength(1));
          expect(
            find.byKey(InspectorCaptionStyleControls.copiedNoticeKey),
            findsOneWidget,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(InspectorCaptionStyleControls.copiedNoticeKey),
                )
                .flagsCollection
                .isLiveRegion,
            isTrue,
          );

          // Route 1: switching selected caption resets copiedNoticeKey
          await tester.tap(
            find.byKey(const Key('inspector-caption-style-select-cap-2')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(InspectorCaptionStyleControls.copiedNoticeKey),
            findsNothing,
          );

          // Copy again -> Route 2: committing style edit resets copiedNoticeKey
          await tester.tap(
            find.byKey(InspectorCaptionStyleControls.copySummaryKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(InspectorCaptionStyleControls.copiedNoticeKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const Key('inspector-caption-style-preset-clean_white')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(InspectorCaptionStyleControls.copiedNoticeKey),
            findsNothing,
          );
          expect(
            find.byKey(const Key('inspector-caption-style-outcome')),
            findsOneWidget,
          );

          // Copy again -> Route 3: didUpdateWidget switching controller resets copiedNoticeKey & outcome
          await tester.tap(
            find.byKey(InspectorCaptionStyleControls.copySummaryKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(InspectorCaptionStyleControls.copiedNoticeKey),
            findsOneWidget,
          );
          await tester.pumpWidget(
            _wrapPanel(sessionB, onSummaryCopied: copiedHistory.add),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(InspectorCaptionStyleControls.copiedNoticeKey),
            findsNothing,
          );
          expect(
            find.byKey(const Key('inspector-caption-style-outcome')),
            findsNothing,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 360x640, 768x1024, 1440x900',
      (tester) async {
        final session = _mountSession(_buildDocument());
        addTearDown(session.dispose);

        for (final size in const [
          Size(360, 640),
          Size(768, 1024),
          Size(1440, 900),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_wrapPanel(session));
          await tester.pumpAndSettle();

          for (final key in const [
            InspectorCaptionStyleControls.copySummaryKey,
            Key('inspector-caption-style-select-cap-1'),
            Key('inspector-caption-style-preset-clean_white'),
            Key('inspector-caption-style-fontsize-dec'),
            Key('inspector-caption-style-fontsize-inc'),
            Key('inspector-caption-style-toggle-enabled'),
            Key('inspector-caption-style-remove'),
            Key('inspector-caption-style-outline-0'),
            Key('inspector-caption-style-bg-toggle'),
            Key('inspector-caption-style-apply-all'),
            Key('inspector-caption-style-remove-all'),
            Key('inspector-caption-style-font-default'),
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key width < 48 at $size',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height < 48 at $size',
            );
          }

          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(Dialog), findsNothing);
          expect(tester.takeException(), isNull);
        }
      },
    );

    test(
      'T5: static Web-safe, redline & 6 permanentHonestyLocks guard',
      () {
        expect(
          InspectorCaptionStyleControls.permanentHonestyLocks,
          equals(const [
            'burnInToMp4OrPreview=false',
            'styleEffectIdIsNull=true',
            'asrNeverOverwritesManualEdits=true',
            'arbitraryAssLosslessRoundtrip=false',
            'previewExportConsistent=false',
            'verifiedOnLinuxCpuOnly=true',
          ]),
        );

        final rawSrc = File('lib/inspector_caption_style_controls.dart')
            .readAsStringSync();
        final code = rawSrc
            .split('\n')
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');
        for (final forbidden in const [
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'Color(0x',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(code.contains(forbidden), isFalse, reason: 'Found $forbidden');
        }
      },
    );
  });
}
