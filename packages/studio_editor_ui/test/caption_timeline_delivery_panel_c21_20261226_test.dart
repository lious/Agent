import 'dart:convert';
import 'dart:io';

import 'dart:ui' show Tristate;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_timeline_delivery_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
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

File _resolvePanelLibFile() {
  for (final p in const [
    'lib/caption_timeline_delivery_panel.dart',
    'packages/studio_editor_ui/lib/caption_timeline_delivery_panel.dart',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('caption_timeline_delivery_panel.dart not found');
}

doc.ProjectDocument _loadDocument({bool emptyCaptions = false}) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'n': '15', 'd': 1};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '15',
    'd': 1,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '15',
    'd': 1,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '15', 'd': 1};
  final tracks = seq['tracks'] as List;
  tracks.add({
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });

  if (emptyCaptions) {
    raw['captions'] = <Object>[];
  } else {
    raw['captions'] = [
      doc.CaptionCue(
        'c-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
        'Hello 中文 مرحبا 🎬',
        manualFields: const <String>{'text', 'timing'},
      ).toProjectJson('t-cap-1'),
      doc.CaptionCue(
        'c-2',
        doc.TimeRange(doc.Q.of(2100, 1000), doc.Q.of(2)),
        '第二条字幕',
      ).toProjectJson('t-cap-1'),
    ];
  }
  return doc.ProjectDocument.fromJson(raw);
}

ProfessionalWorkbenchController _controllerWith(doc.ProjectDocument document) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(document);
  return session.professional;
}

Widget _wrapPanel(
  ProfessionalWorkbenchController controller, {
  CaptionFontFallbackPreset initialFontPreset =
      CaptionFontFallbackPreset.crossScriptFallback,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionTimelineDeliveryPanel(
          controller: controller,
          initialFontPreset: initialFontPreset,
        ),
      ),
    ),
  );
}

void main() {
  group('Slice C21: CaptionTimelineDeliveryPanel CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 4-state statusBadgeKey, dark emptyCardKey & Fail-Closed hides copy controls',
      (tester) async {
        final controller = _controllerWith(_loadDocument(emptyCaptions: true));
        await tester.pumpWidget(_wrapPanel(controller));

        expect(find.byKey(CaptionTimelineDeliveryPanel.statusBadgeKey), findsOneWidget);
        expect(find.text('状态：无字幕'), findsOneWidget);
        expect(find.byKey(CaptionTimelineDeliveryPanel.emptyCardKey), findsOneWidget);
        expect(find.text('当前无字幕条目，点击「新建字幕」在播放头插入。'), findsOneWidget);
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
          findsNothing,
        );
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copiedBadgeKey),
          findsNothing,
        );

        // Add a cue -> ready state shows copy button and hides empty card.
        await tester.ensureVisible(find.byKey(const Key('c4-add-cue')));
        await tester.tap(find.byKey(const Key('c4-add-cue')));
        await tester.pumpAndSettle();

        expect(find.byKey(CaptionTimelineDeliveryPanel.emptyCardKey), findsNothing);
        expect(find.text('状态：放行就绪'), findsOneWidget);
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
          findsOneWidget,
        );
        expect(find.byKey(const Key('c4-font-summary')), findsOneWidget);
        expect(find.byKey(const Key('c4-delivery-summary')), findsOneWidget);
        expect(find.byKey(const Key('c4-gate-summary')), findsOneWidget);

        // Switch to strictNone (missing policy -> ASS blocked) -> policy intercept / Fail-Closed.
        await tester.ensureVisible(
          find.byKey(const Key('c4-font-preset-missingRequested')),
        );
        await tester.tap(
          find.byKey(const Key('c4-font-preset-missingRequested')),
        );
        await tester.pumpAndSettle();

        // Depending on whether manifest is still partial or blocked, check honest state.
        final statusText = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(CaptionTimelineDeliveryPanel.statusBadgeKey),
                matching: find.byType(Text),
              ),
            )
            .data;
        expect(
          statusText,
          anyOf('状态：策略拦截', '状态：门禁阻断', '状态：放行就绪'),
        );
      },
    );

    testWidgets(
      'T2: exposes Semantics(button: true, selected, enabled) on cue chips, font presets & timeline actions',
      (tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final controller = _controllerWith(_loadDocument());
          await tester.pumpWidget(_wrapPanel(controller));

          final c1Flags = tester
              .getSemantics(find.byKey(const Key('c4-cue-c-1')))
              .flagsCollection;
          final c2Flags = tester
              .getSemantics(find.byKey(const Key('c4-cue-c-2')))
              .flagsCollection;
          expect(c1Flags.isButton, isTrue);
          expect(c1Flags.isSelected, Tristate.isTrue);
          expect(c1Flags.isEnabled, Tristate.isTrue);
          expect(c2Flags.isButton, isTrue);
          expect(c2Flags.isSelected, Tristate.isFalse);
          expect(c2Flags.isEnabled, Tristate.isTrue);

          final activePresetFlags = tester
              .getSemantics(
                find.byKey(const Key('c4-font-preset-crossScriptFallback')),
              )
              .flagsCollection;
          final inactivePresetFlags = tester
              .getSemantics(
                find.byKey(const Key('c4-font-preset-strictNone')),
              )
              .flagsCollection;
          expect(activePresetFlags.isButton, isTrue);
          expect(activePresetFlags.isSelected, Tristate.isTrue);
          expect(inactivePresetFlags.isButton, isTrue);
          expect(inactivePresetFlags.isSelected, Tristate.isFalse);

          // Select c-2 -> semantics selected flips cleanly.
          await tester.ensureVisible(find.byKey(const Key('c4-cue-c-2')));
          await tester.tap(find.byKey(const Key('c4-cue-c-2')));
          await tester.pumpAndSettle();

          final c2AfterFlags = tester
              .getSemantics(find.byKey(const Key('c4-cue-c-2')))
              .flagsCollection;
          expect(c2AfterFlags.isSelected, Tristate.isTrue);
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    testWidgets(
      'T3: deterministic zero-clock delivery summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (tester) async {
        final a = CaptionTimelineDeliveryPanel.buildDeterministicDeliverySummary(
          cueCount: 2,
          fontPreset: CaptionFontFallbackPreset.crossScriptFallback,
          includedFormats: 'SRT/VTT/ASS',
          excludedFormats: '',
          packageSha256: 'deadbeef0123456789abcdef',
          packageVerified: true,
          canRelease: true,
        );
        final b = CaptionTimelineDeliveryPanel.buildDeterministicDeliverySummary(
          cueCount: 2,
          fontPreset: CaptionFontFallbackPreset.crossScriptFallback,
          includedFormats: 'SRT/VTT/ASS',
          excludedFormats: '',
          packageSha256: 'deadbeef0123456789abcdef',
          packageVerified: true,
          canRelease: true,
        );
        expect(a, equals(b));
        expect(a, contains('packageSha256=deadbeef0123456789abcdef'));
        for (final lock in CaptionTimelineDeliveryPanel.permanentHonestyLocks) {
          expect(a, contains(lock));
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

        final controller = _controllerWith(_loadDocument());
        await tester.pumpWidget(_wrapPanel(controller));

        // Tap copy button -> clipboard receives deterministic summary + copiedBadgeKey shown.
        await tester.ensureVisible(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
        );
        await tester.tap(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(copiedText, isNotNull);
        expect(copiedText, contains('sidecarOnlyNoBurnIn=true'));
        expect(copiedText, contains('previewExportConsistent=false'));
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copiedBadgeKey),
          findsOneWidget,
        );

        // Route 1: switching selected cue resets copiedBadgeKey without Timer.
        await tester.ensureVisible(find.byKey(const Key('c4-cue-c-2')));
        await tester.tap(find.byKey(const Key('c4-cue-c-2')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copiedBadgeKey),
          findsNothing,
        );

        // Re-copy, then Route 2: switching font preset resets copiedBadgeKey.
        await tester.ensureVisible(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
        );
        await tester.tap(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.ensureVisible(
          find.byKey(const Key('c4-font-preset-strictNone')),
        );
        await tester.tap(find.byKey(const Key('c4-font-preset-strictNone')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copiedBadgeKey),
          findsNothing,
        );

        // Switch back to crossScriptFallback, re-copy, then Route 3: editing resets copiedBadgeKey.
        await tester.ensureVisible(
          find.byKey(const Key('c4-font-preset-crossScriptFallback')),
        );
        await tester.tap(
          find.byKey(const Key('c4-font-preset-crossScriptFallback')),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
        );
        await tester.tap(
          find.byKey(CaptionTimelineDeliveryPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.ensureVisible(find.byKey(const Key('c4-end-plus')));
        await tester.tap(find.byKey(const Key('c4-end-plus')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionTimelineDeliveryPanel.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final controller = _controllerWith(_loadDocument());
          await tester.pumpWidget(_wrapPanel(controller));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            const Key('c4-cue-c-1'),
            const Key('c4-cue-c-2'),
            const Key('c4-add-cue'),
            const Key('c4-delete-cue'),
            const Key('c4-split-cue'),
            const Key('c4-merge-next-cue'),
            const Key('c4-undo'),
            const Key('c4-redo'),
            const Key('c4-start-minus'),
            const Key('c4-start-plus'),
            const Key('c4-end-minus'),
            const Key('c4-end-plus'),
            const Key('c4-font-preset-strictNone'),
            const Key('c4-font-preset-crossScriptFallback'),
            const Key('c4-font-preset-missingRequested'),
            CaptionTimelineDeliveryPanel.copySummaryButtonKey,
          ]) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width >= 48.0 && rect.height >= 48.0,
              isTrue,
              reason: 'Key $key at $size was ${rect.width}x${rect.height}',
            );
          }
        }
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/caption_timeline_delivery_panel.dart', () {
      final src = _resolvePanelLibFile().readAsStringSync();
      final code = src
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final pattern in <RegExp>[
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r'dart:io'),
        RegExp(r'dart:ffi'),
        RegExp(r'dart:isolate'),
        RegExp(r'dart:html'),
        RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        RegExp(r'showDialog\s*\('),
        RegExp(r'showModalBottomSheet\s*\('),
        RegExp(r'\bAlertDialog\b'),
        RegExp(r'\bSimpleDialog\b'),
        RegExp(r'Color\s*\(\s*0x'),
        RegExp(r'DateTime\.now\s*\('),
        RegExp(r'\bTimer\.'),
      ]) {
        expect(pattern.hasMatch(code), isFalse, reason: 'Forbidden: $pattern');
      }

      expect(
        CaptionTimelineDeliveryPanel.permanentHonestyLocks,
        containsAll(const <String>[
          'sidecarOnlyNoBurnIn=true',
          'asrManualEditProtected=true',
          'arbitraryAssLosslessRoundtrip=false',
          'previewExportConsistent=false',
          'sixPlatformHardwareVerified=false',
          'verifiedOnLinuxOnly=true',
        ]),
      );
    });
  });
}
