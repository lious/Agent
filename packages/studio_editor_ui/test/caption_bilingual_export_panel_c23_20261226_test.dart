import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_bilingual_export_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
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

doc.ProjectDocument _buildDoc(List<Map<String, dynamic>> captions) {
  final raw =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'n': '20', 'd': 1};
  final vTrack = (seq['tracks'] as List).first as Map<String, dynamic>;
  final vItem = (vTrack['items'] as List).first as Map<String, dynamic>;
  (vItem['timelineRange'] as Map<String, dynamic>)['duration'] = {
    'n': '20',
    'd': 1,
  };
  (vItem['sourceRange'] as Map<String, dynamic>)['duration'] = {
    'n': '20',
    'd': 1,
  };
  final asset = (raw['assets'] as List).first as Map<String, dynamic>;
  final stream = (asset['streams'] as List).first as Map<String, dynamic>;
  stream['duration'] = {'n': '20', 'd': 1};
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
  raw['captions'] = captions;
  return doc.ProjectDocument.fromJson(raw);
}

Map<String, dynamic> _cueJson({
  required String id,
  required int startMs,
  required int endMs,
  required String text,
  String language = 'zh',
}) {
  return doc.CaptionCue(
    id,
    doc.TimeRange(doc.Q.of(startMs, 1000), doc.Q.of(endMs - startMs, 1000)),
    text,
    language: language,
  ).toProjectJson('t-cap-1');
}

ProfessionalWorkbenchController _controllerWith(
  List<Map<String, dynamic>> captions,
) {
  final session = DesktopWorkbenchSession();
  final controller = ProfessionalWorkbenchController(session);
  controller.bindNleDocument(_buildDoc(captions));
  return controller;
}

Widget _wrapPanel(
  ProfessionalWorkbenchController controller, {
  CaptionBilingualFontPreset fontPreset =
      CaptionBilingualFontPreset.crossScriptFallback,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionBilingualExportPanel(
          controller: controller,
          initialFontPreset: fontPreset,
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Slice C23: CaptionBilingualExportPanel CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 4-state statusBadgeKey, emptyCardKey & Fail-Closed hides copy controls',
      (tester) async {
        // 1. Empty state -> 状态：无字幕, emptyCardKey + c7-empty-state, copy hidden.
        final emptyCtrl = _controllerWith(const <Map<String, dynamic>>[]);
        await tester.pumpWidget(_wrapPanel(emptyCtrl));
        await tester.pumpAndSettle();

        expect(
          find.byKey(CaptionBilingualExportPanel.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.text('状态：无字幕'), findsOneWidget);
        expect(
          find.byKey(CaptionBilingualExportPanel.emptyCardKey),
          findsOneWidget,
        );
        expect(find.byKey(const Key('c7-empty-state')), findsOneWidget);
        expect(find.byKey(const Key('c7-honesty-locks')), findsOneWidget);
        expect(
          find.byKey(CaptionBilingualExportPanel.copySummaryButtonKey),
          findsNothing,
        );
        expect(
          find.byKey(CaptionBilingualExportPanel.copiedBadgeKey),
          findsNothing,
        );

        // 2. Populated cue with crossScriptFallback -> ready or warning + copy button visible.
        final okCtrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(
            id: 'c-1',
            startMs: 0,
            endMs: 2000,
            text: '你好世界',
            language: 'zh',
          ),
        ]);
        await tester.pumpWidget(_wrapPanel(okCtrl));
        await tester.pumpAndSettle();

        expect(
          find.byKey(CaptionBilingualExportPanel.emptyCardKey),
          findsNothing,
        );
        expect(find.byKey(const Key('c7-summary')), findsOneWidget);
        expect(find.byKey(const Key('c7-audit-srt')), findsOneWidget);
        expect(find.byKey(const Key('c7-audit-vtt')), findsOneWidget);
        expect(find.byKey(const Key('c7-audit-ass')), findsOneWidget);
        expect(
          find.byKey(CaptionBilingualExportPanel.copySummaryButtonKey),
          findsOneWidget,
        );

        final okBadge = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(CaptionBilingualExportPanel.statusBadgeKey),
                matching: find.byType(Text),
              ),
            )
            .data;
        expect(okBadge == '状态：侧车就绪' || okBadge == '状态：存在警告', isTrue);

        // 3. Missing requested font -> blocking issue -> 状态：审计异常.
        await tester.tap(find.byKey(const Key('c7-font-missingRequested')));
        await tester.pumpAndSettle();
        expect(find.text('状态：审计异常'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: exposes Semantics(button: true, selected, enabled) on chips & copy button',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final ctrl = _controllerWith(<Map<String, dynamic>>[
            _cueJson(id: 'c-1', startMs: 0, endMs: 2000, text: '你好'),
          ]);
          await tester.pumpWidget(_wrapPanel(ctrl));
          await tester.pumpAndSettle();

          final enFlags = tester
              .getSemantics(find.byKey(const Key('c7-lang-en')))
              .flagsCollection;
          final arFlags = tester
              .getSemantics(find.byKey(const Key('c7-lang-ar')))
              .flagsCollection;
          expect(enFlags.isButton, isTrue);
          expect(enFlags.isSelected, Tristate.isTrue);
          expect(enFlags.isEnabled, Tristate.isTrue);
          expect(arFlags.isButton, isTrue);
          expect(arFlags.isSelected, Tristate.isFalse);
          expect(arFlags.isEnabled, Tristate.isTrue);

          final copyFlags = tester
              .getSemantics(
                find.byKey(CaptionBilingualExportPanel.copySummaryButtonKey),
              )
              .flagsCollection;
          expect(copyFlags.isButton, isTrue);
          expect(copyFlags.isEnabled, Tristate.isTrue);

          await tester.tap(find.byKey(const Key('c7-lang-ar')));
          await tester.pumpAndSettle();

          final arAfter = tester
              .getSemantics(find.byKey(const Key('c7-lang-ar')))
              .flagsCollection;
          expect(arAfter.isSelected, Tristate.isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (tester) async {
        final s1 =
            CaptionBilingualExportPanel.buildDeterministicBilingualSummary(
              primaryLanguage: 'zh',
              secondaryLanguage: 'en',
              secondaryDirection: doc.CaptionDirection.auto,
              stack: doc.BilingualStack.secondaryBelow,
              fontPreset: CaptionBilingualFontPreset.crossScriptFallback,
              cueCount: 2,
              filledSecondaryCount: 2,
              blockingCount: 0,
              warningCount: 1,
              errorCode: null,
            );
        final s2 =
            CaptionBilingualExportPanel.buildDeterministicBilingualSummary(
              primaryLanguage: 'zh',
              secondaryLanguage: 'en',
              secondaryDirection: doc.CaptionDirection.auto,
              stack: doc.BilingualStack.secondaryBelow,
              fontPreset: CaptionBilingualFontPreset.crossScriptFallback,
              cueCount: 2,
              filledSecondaryCount: 2,
              blockingCount: 0,
              warningCount: 1,
              errorCode: null,
            );
        expect(s1, equals(s2));
        for (final lock in CaptionBilingualExportPanel.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        String? copied;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                copied = (call.arguments as Map)['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final ctrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(id: 'c-1', startMs: 0, endMs: 2000, text: '你好世界'),
        ]);
        await tester.pumpWidget(_wrapPanel(ctrl));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(CaptionBilingualExportPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(copied, isNotNull);
        expect(copied, contains('panel=CaptionBilingualExportPanel'));
        expect(copied, contains('sidecarOnlyNoBurnIn=true'));
        expect(copied, contains('timelineReadOnlyNoMutation=true'));
        expect(
          find.byKey(CaptionBilingualExportPanel.copiedBadgeKey),
          findsOneWidget,
        );

        // Route 1: switching secondary language resets copiedBadgeKey without Timer.
        await tester.tap(find.byKey(const Key('c7-lang-ar')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBilingualExportPanel.copiedBadgeKey),
          findsNothing,
        );

        // Copy again, then Route 2: editing secondary text field resets copiedBadgeKey.
        await tester.tap(
          find.byKey(CaptionBilingualExportPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBilingualExportPanel.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('c7-secondary-input-c-1')),
          'مرحبا بالعالم',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBilingualExportPanel.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final ctrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(id: 'c-1', startMs: 0, endMs: 2000, text: '你好世界'),
        ]);

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(_wrapPanel(ctrl));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            const Key('c7-lang-en'),
            const Key('c7-lang-ar'),
            const Key('c7-lang-zh'),
            const Key('c7-dir-auto'),
            const Key('c7-dir-ltr'),
            const Key('c7-dir-rtl'),
            const Key('c7-stack-secondaryBelow'),
            const Key('c7-stack-primaryBelow'),
            const Key('c7-font-strictNone'),
            const Key('c7-font-crossScriptFallback'),
            const Key('c7-font-missingRequested'),
            CaptionBilingualExportPanel.copySummaryButtonKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0));
            expect(rect.height, greaterThanOrEqualTo(48.0));
          }
        }
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/caption_bilingual_export_panel.dart', () {
      final src = File('lib/caption_bilingual_export_panel.dart')
          .readAsStringSync();
      final code = src
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final pat in <RegExp>[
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
        expect(pat.hasMatch(code), isFalse, reason: 'Forbidden pattern: $pat');
      }

      expect(
        CaptionBilingualExportPanel.permanentHonestyLocks.length,
        equals(6),
      );
      expect(
        CaptionBilingualExportPanel.permanentHonestyLocks,
        containsAll(<String>[
          'sidecarOnlyNoBurnIn=true',
          'timelineReadOnlyNoMutation=true',
          'arbitraryAssLosslessRoundtrip=false',
          'previewExportConsistent=false',
          'sixPlatformHardwareVerified=false',
          'verifiedOnLinuxOnly=true',
        ]),
      );
    });
  });
}
