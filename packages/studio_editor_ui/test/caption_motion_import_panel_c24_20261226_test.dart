import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_motion_import_panel.dart';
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

Widget _wrapPanel(ProfessionalWorkbenchController controller) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: CaptionMotionImportPanel(controller: controller),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Slice C24: CaptionMotionImportPanel CapCut polish', () {
    testWidgets(
      'T1: preserves legacy Keys, renders 4-state statusBadgeKey, emptyCardKey & Fail-Closed hides copy when empty',
      (tester) async {
        // 1. Empty state -> 状态：无字幕, emptyCardKey, copy hidden.
        final emptyCtrl = _controllerWith(const <Map<String, dynamic>>[]);
        await tester.pumpWidget(_wrapPanel(emptyCtrl));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('caption-motion-import-panel')),
          findsOneWidget,
        );
        expect(
          find.byKey(CaptionMotionImportPanel.statusBadgeKey),
          findsOneWidget,
        );
        expect(find.text('状态：无字幕'), findsOneWidget);
        expect(
          find.byKey(CaptionMotionImportPanel.emptyCardKey),
          findsOneWidget,
        );
        expect(
          find.byKey(CaptionMotionImportPanel.copySummaryButtonKey),
          findsNothing,
        );

        // Trigger empty import error -> 状态：操作异常.
        await tester.tap(find.byKey(const Key('c3_import_apply_manual')));
        await tester.pumpAndSettle();
        expect(find.text('状态：操作异常'), findsOneWidget);

        // 2. Populated cue without motion -> 状态：待设动效 + copy visible.
        final cueCtrl = _controllerWith(<Map<String, dynamic>>[
          _cueJson(id: 'c-1', startMs: 0, endMs: 2000, text: '你好世界'),
        ]);
        await tester.pumpWidget(_wrapPanel(cueCtrl));
        await tester.pumpAndSettle();

        expect(find.text('状态：待设动效'), findsOneWidget);
        expect(find.byKey(CaptionMotionImportPanel.emptyCardKey), findsNothing);
        expect(
          find.byKey(CaptionMotionImportPanel.copySummaryButtonKey),
          findsOneWidget,
        );

        // 3. Apply fade-in motion -> 状态：已设动效.
        await tester.tap(find.byKey(const Key('c3_motion_preset_fade_in')));
        await tester.pumpAndSettle();
        expect(find.text('状态：已设动效'), findsOneWidget);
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

          final srtFlags = tester
              .getSemantics(find.byKey(const Key('c3_format_srt')))
              .flagsCollection;
          final assFlags = tester
              .getSemantics(find.byKey(const Key('c3_format_ass')))
              .flagsCollection;
          expect(srtFlags.isButton, isTrue);
          expect(srtFlags.isSelected, Tristate.isTrue);
          expect(srtFlags.isEnabled, Tristate.isTrue);
          expect(assFlags.isButton, isTrue);
          expect(assFlags.isSelected, Tristate.isFalse);
          expect(assFlags.isEnabled, Tristate.isTrue);

          final copyFlags = tester
              .getSemantics(
                find.byKey(CaptionMotionImportPanel.copySummaryButtonKey),
              )
              .flagsCollection;
          expect(copyFlags.isButton, isTrue);
          expect(copyFlags.isEnabled, Tristate.isTrue);

          await tester.tap(find.byKey(const Key('c3_format_ass')));
          await tester.pumpAndSettle();
          final assAfter = tester
              .getSemantics(find.byKey(const Key('c3_format_ass')))
              .flagsCollection;
          expect(assAfter.isSelected, Tristate.isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, one-tap clipboard copy & multi-route timer-free auto-reset',
      (tester) async {
        final s1 =
            CaptionMotionImportPanel.buildDeterministicMotionImportSummary(
              cueCount: 2,
              selectedCueId: 'c-1',
              hasMotion: true,
              importFormat: doc.CaptionFormat.srt,
              mergeMode: doc.CaptionSidecarImportMergeMode.replaceUnlocked,
              manualProtectedCount: 1,
              motionIsError: false,
              importIsError: false,
            );
        final s2 =
            CaptionMotionImportPanel.buildDeterministicMotionImportSummary(
              cueCount: 2,
              selectedCueId: 'c-1',
              hasMotion: true,
              importFormat: doc.CaptionFormat.srt,
              mergeMode: doc.CaptionSidecarImportMergeMode.replaceUnlocked,
              manualProtectedCount: 1,
              motionIsError: false,
              importIsError: false,
            );
        expect(s1, equals(s2));
        for (final lock in CaptionMotionImportPanel.permanentHonestyLocks) {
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
          find.byKey(CaptionMotionImportPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(copied, isNotNull);
        expect(copied, contains('panel=CaptionMotionImportPanel'));
        expect(copied, contains('sidecarOnlyNoBurnIn=true'));
        expect(copied, contains('asrNeverOverwritesManualEdits=true'));
        expect(
          find.byKey(CaptionMotionImportPanel.copiedBadgeKey),
          findsOneWidget,
        );

        // Route 1: switching format resets copiedBadgeKey without Timer.
        await tester.tap(find.byKey(const Key('c3_format_vtt')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionMotionImportPanel.copiedBadgeKey),
          findsNothing,
        );

        // Copy again, then Route 2: editing import text field resets copiedBadgeKey.
        await tester.tap(
          find.byKey(CaptionMotionImportPanel.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionMotionImportPanel.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('c3_import_text_field')),
          'WEBVTT\n\n00:00:00.000 --> 00:00:01.000\nHello',
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionMotionImportPanel.copiedBadgeKey),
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
            const Key('c3-cue-chip-c-1'),
            const Key('c3_motion_preset_fade_in'),
            const Key('c3_motion_preset_slide_up'),
            const Key('c3_motion_preset_fade_out'),
            const Key('c3_motion_preset_karaoke'),
            const Key('c3_motion_clear'),
            const Key('c3_format_srt'),
            const Key('c3_format_vtt'),
            const Key('c3_format_ass'),
            const Key('c3_mode_replace_unlocked'),
            const Key('c3_mode_append'),
            const Key('c3_mode_strict'),
            const Key('c3_import_apply_manual'),
            const Key('c3_import_apply_asr'),
            CaptionMotionImportPanel.copySummaryButtonKey,
          ]) {
            final rect = tester.getRect(find.byKey(key));
            expect(rect.width, greaterThanOrEqualTo(48.0));
            expect(rect.height, greaterThanOrEqualTo(48.0));
          }
        }
      },
    );

    test('T5: static Web-safe, redline & 6 permanentHonestyLocks guard on lib/caption_motion_import_panel.dart', () {
      final src = File('lib/caption_motion_import_panel.dart')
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

      expect(CaptionMotionImportPanel.permanentHonestyLocks.length, equals(6));
      expect(
        CaptionMotionImportPanel.permanentHonestyLocks,
        containsAll(<String>[
          'sidecarOnlyNoBurnIn=true',
          'asrNeverOverwritesManualEdits=true',
          'arbitraryAssLosslessRoundtrip=false',
          'previewExportConsistent=false',
          'sixPlatformHardwareVerified=false',
          'verifiedOnLinuxOnly=true',
        ]),
      );
    });
  });
}
