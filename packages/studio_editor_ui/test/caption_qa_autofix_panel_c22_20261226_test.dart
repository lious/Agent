import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_qa_autofix_panel.dart';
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
  List<String> manualFields = const <String>[],
}) {
  return doc.CaptionCue(
    id,
    doc.TimeRange(doc.Q.of(startMs, 1000), doc.Q.of(endMs - startMs, 1000)),
    text,
    language: 'en',
    manualFields: manualFields.toSet(),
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

Widget _wrapPanel(ProfessionalWorkbenchController controller) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionQaAutoFixPanel(controller: controller),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Slice C22: CaptionQaAutoFixPanel CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 4-state statusBadgeKey, dark emptyCardKey & Fail-Closed hides copy controls',
      (tester) async {
        // 1. Empty state -> statusBadgeKey = 状态：无字幕, emptyCardKey + c6-qa-empty-state, copy controls hidden.
        final emptyCtrl = _controllerWith(const <Map<String, dynamic>>[]);

        await tester.pumpWidget(_wrapPanel(emptyCtrl));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('c6-qa-panel')), findsOneWidget);
        expect(
          find.byKey(CaptionQaAutoFixPanel.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.text('状态：无字幕'), findsOneWidget);
        expect(find.byKey(CaptionQaAutoFixPanel.emptyCardKey), findsOneWidget);
        expect(find.byKey(const Key('c6-qa-empty-state')), findsOneWidget);
        expect(find.byKey(const Key('c6-qa-honesty-locks')), findsOneWidget);
        expect(
          find.byKey(CaptionQaAutoFixPanel.copySummaryButtonKey),
          findsNothing,
        );
        expect(find.byKey(CaptionQaAutoFixPanel.copiedBadgeKey), findsNothing);

        // 2. Clean cue -> 状态：体检通过 + copy button visible.
        final cleanCtrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(
            id: 'c-ok',
            startMs: 0,
            endMs: 2000,
            text: 'Hello Studio',
            manualFields: const <String>['text'],
          ),
        ]);

        await tester.pumpWidget(_wrapPanel(cleanCtrl));
        await tester.pumpAndSettle();

        expect(find.text('状态：体检通过'), findsOneWidget);
        expect(find.byKey(CaptionQaAutoFixPanel.emptyCardKey), findsNothing);
        expect(find.byKey(const Key('c6-qa-summary')), findsOneWidget);
        expect(
          find.byKey(CaptionQaAutoFixPanel.copySummaryButtonKey),
          findsOneWidget,
        );

        // 3. Overlapping cues -> error state 状态：发现错误.
        final errCtrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(id: 'c-1', startMs: 0, endMs: 2000, text: 'First cue'),
          _cueJson(id: 'c-2', startMs: 1000, endMs: 3000, text: 'Overlap cue'),
        ]);

        await tester.pumpWidget(_wrapPanel(errCtrl));
        await tester.pumpAndSettle();

        expect(find.text('状态：发现错误'), findsOneWidget);
        expect(find.byKey(const Key('c6-qa-violations')), findsOneWidget);
        expect(
          find.byKey(CaptionQaAutoFixPanel.copySummaryButtonKey),
          findsOneWidget,
        );

        // 4. Warning-only / fast CPS cue -> 状态：存在警告 or 发现错误.
        final warnCtrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(
            id: 'c-w',
            startMs: 0,
            endMs: 1000,
            text: 'This single line has way too many characters for one second of reading speed',
          ),
        ]);

        await tester.pumpWidget(_wrapPanel(warnCtrl));
        await tester.pumpAndSettle();

        final badgeText = tester
            .widget<Text>(
              find.descendant(
                of: find.byKey(CaptionQaAutoFixPanel.statusBadgeKey),
                matching: find.byType(Text),
              ),
            )
            .data;
        expect(badgeText == '状态：存在警告' || badgeText == '状态：发现错误', isTrue);
      },
    );

    testWidgets(
      'T2: exposes Semantics(button: true, selected, enabled) on preset chips & action buttons',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final ctrl = _controllerWith(<Map<String, dynamic>>[
            _cueJson(id: 'c-1', startMs: 0, endMs: 2000, text: 'Hello'),
          ]);

          await tester.pumpWidget(_wrapPanel(ctrl));
          await tester.pumpAndSettle();

          final netflixFlags = tester
              .getSemantics(find.byKey(const Key('c6-qa-preset-netflix')))
              .flagsCollection;
          final youtubeFlags = tester
              .getSemantics(find.byKey(const Key('c6-qa-preset-youtube')))
              .flagsCollection;
          expect(netflixFlags.isButton, isTrue);
          expect(netflixFlags.isSelected, Tristate.isTrue);
          expect(netflixFlags.isEnabled, Tristate.isTrue);
          expect(youtubeFlags.isButton, isTrue);
          expect(youtubeFlags.isSelected, Tristate.isFalse);
          expect(youtubeFlags.isEnabled, Tristate.isTrue);

          final inspectFlags = tester
              .getSemantics(find.byKey(const Key('c6-qa-inspect-btn')))
              .flagsCollection;
          expect(inspectFlags.isButton, isTrue);
          expect(inspectFlags.isEnabled, Tristate.isTrue);

          await tester.tap(find.byKey(const Key('c6-qa-preset-youtube')));
          await tester.pumpAndSettle();

          final youtubeAfter = tester
              .getSemantics(find.byKey(const Key('c6-qa-preset-youtube')))
              .flagsCollection;
          expect(youtubeAfter.isSelected, Tristate.isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: deterministic zero-clock QA summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (tester) async {
        final summaryA = CaptionQaAutoFixPanel.buildDeterministicQaSummary(
          preset: CaptionQaPresetOption.netflix,
          cueCount: 2,
          protectedCount: 1,
          errorCount: 1,
          warningCount: 0,
          affectedCueCount: 2,
          violationCodes: const <String>['OVERLAP'],
        );
        final summaryB = CaptionQaAutoFixPanel.buildDeterministicQaSummary(
          preset: CaptionQaPresetOption.netflix,
          cueCount: 2,
          protectedCount: 1,
          errorCount: 1,
          warningCount: 0,
          affectedCueCount: 2,
          violationCodes: const <String>['OVERLAP'],
        );
        expect(summaryA, equals(summaryB));
        for (final lock in CaptionQaAutoFixPanel.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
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
          _cueJson(
            id: 'c-1',
            startMs: 0,
            endMs: 2000,
            text: 'Hello Studio',
            manualFields: const <String>['text'],
          ),
        ]);

        await tester.pumpWidget(_wrapPanel(ctrl));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(CaptionQaAutoFixPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(copied, isNotNull);
        expect(copied, contains('panel=CaptionQaAutoFixPanel'));
        expect(copied, contains('preset=netflix'));
        expect(copied, contains('sidecarOnlyNoBurnIn=true'));
        expect(copied, contains('asrManualEditProtected=true'));
        expect(
          find.byKey(CaptionQaAutoFixPanel.copiedBadgeKey),
          findsOneWidget,
        );

        // Route 1: switching preset resets copiedBadgeKey without Timer.
        await tester.tap(find.byKey(const Key('c6-qa-preset-youtube')));
        await tester.pumpAndSettle();
        expect(find.byKey(CaptionQaAutoFixPanel.copiedBadgeKey), findsNothing);

        // Copy again, then Route 2: running inspect resets copiedBadgeKey.
        await tester.tap(
          find.byKey(CaptionQaAutoFixPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionQaAutoFixPanel.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('c6-qa-inspect-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(CaptionQaAutoFixPanel.copiedBadgeKey), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & >=48x48dp touch targets across 1280x800, 390x844, 844x390',
      (tester) async {
        final ctrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(id: 'c-1', startMs: 0, endMs: 2000, text: 'Hello'),
        ]);

        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(_wrapPanel(ctrl));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          for (final key in <Key>[
            const Key('c6-qa-preset-netflix'),
            const Key('c6-qa-preset-youtube'),
            const Key('c6-qa-preset-shortVideoVertical'),
            const Key('c6-qa-inspect-btn'),
            const Key('c6-qa-autofix-btn'),
            const Key('c6-qa-undo-btn'),
            const Key('c6-qa-redo-btn'),
            CaptionQaAutoFixPanel.copySummaryButtonKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0));
            expect(rect.height, greaterThanOrEqualTo(48.0));
          }
        }
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/caption_qa_autofix_panel.dart', () {
      final src = File('lib/caption_qa_autofix_panel.dart').readAsStringSync();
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

      expect(CaptionQaAutoFixPanel.permanentHonestyLocks.length, equals(6));
      expect(
        CaptionQaAutoFixPanel.permanentHonestyLocks,
        containsAll(<String>[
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
