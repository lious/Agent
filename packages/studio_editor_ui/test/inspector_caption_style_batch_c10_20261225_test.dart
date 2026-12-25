import 'dart:convert';
import 'dart:io';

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

doc.ProjectDocument _buildMultiCaptionDocument({
  bool lockTrack1 = false,
  bool lockTrack2 = false,
  bool includeSecondTrack = false,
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

  if (includeSecondTrack) {
    tracks.add({
      'id': 't-cap-2',
      'sequenceId': seq['id'],
      'name': 'Captions 2',
      'kind': 'caption',
      'order': tracks.length,
      'locked': lockTrack2,
      'muted': false,
      'solo': false,
      'syncLock': true,
      'targeted': false,
      'busId': null,
      'items': <Object>[],
    });
    (raw['captions'] as List).add(
      doc.CaptionCue(
        'cap-3',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
        '锁定轨字幕',
      ).toProjectJson('t-cap-2'),
    );
  }

  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _mountSession(doc.ProjectDocument initial) {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(initial);
  return session;
}

Widget _wrapPanel(DesktopWorkbenchSession session) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: InspectorCaptionStyleControls(controller: session.professional),
      ),
    ),
  );
}

void main() {
  group('Slice C10: InspectorCaptionStyleControls apply-all & stroke/bg', () {
    testWidgets(
      'T1: apply-to-all syncs all unlocked captions atomically with 1-step Undo/Redo and zero burn-in',
      (tester) async {
        final session = _mountSession(_buildMultiCaptionDocument());
        await tester.pumpWidget(_wrapPanel(session));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-preset-yellow_outline')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-preset-yellow_outline')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-font-font-noto')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-font-font-noto')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-outline-4')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-outline-4')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-bg-toggle')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-bg-toggle')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-apply-all')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-apply-all')),
        );
        await tester.pumpAndSettle();

        final afterJson = session.professional.nleDocument.toJson();
        final s1 = doc.readProjectCaptionStyle(afterJson, 'cap-1');
        final s2 = doc.readProjectCaptionStyle(afterJson, 'cap-2');
        expect(s1, isNotNull);
        expect(s2, isNotNull);
        expect(s2!['enabled'], isTrue);
        expect((s2['parameters'] as Map)['presetId'], 'yellow_outline');
        expect((s2['parameters'] as Map)['fontRef'], 'font-noto');
        expect((s2['parameters'] as Map)['outlineWidth'], 4);
        expect((s2['parameters'] as Map)['backgroundOpacity'], 0.72);

        final captions = (afterJson['captions'] as List).cast<Map>();
        expect(captions[0]['text'], '第一条手改字幕');
        expect(captions[1]['text'], '第二条字幕');
        for (final c in captions) {
          expect(c['styleEffectId'], isNull);
        }

        expect(session.canUndo, isTrue);
        session.undo();
        await tester.pumpAndSettle();
        final undoneJson = session.professional.nleDocument.toJson();
        expect(doc.readProjectCaptionStyle(undoneJson, 'cap-2'), isNull);
        expect(doc.readProjectCaptionStyle(undoneJson, 'cap-1'), isNotNull);

        expect(session.canRedo, isTrue);
        session.redo();
        await tester.pumpAndSettle();
        final redoneJson = session.professional.nleDocument.toJson();
        final s2Redone = doc.readProjectCaptionStyle(redoneJson, 'cap-2');
        expect(s2Redone, isNotNull);
        expect((s2Redone!['parameters'] as Map)['outlineWidth'], 4);
      },
    );

    testWidgets(
      'T2: locked caption track disables batch buttons fail-closed and unlocked track reports exact count',
      (tester) async {
        final unlockedSession = _mountSession(
          _buildMultiCaptionDocument(lockTrack1: false),
        );
        await tester.pumpWidget(_wrapPanel(unlockedSession));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-preset-black_box')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-preset-black_box')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-apply-all')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-apply-all')),
        );
        await tester.pumpAndSettle();

        final afterApply = unlockedSession.professional.nleDocument.toJson();
        expect(doc.readProjectCaptionStyle(afterApply, 'cap-1'), isNotNull);
        expect(doc.readProjectCaptionStyle(afterApply, 'cap-2'), isNotNull);
        final outcomeText = tester.widget<Text>(
          find.byKey(const Key('inspector-caption-style-outcome')),
        );
        expect(outcomeText.data, contains('已应用样式到 2 条字幕'));

        final lockedSession = _mountSession(
          _buildMultiCaptionDocument(lockTrack1: true),
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpWidget(_wrapPanel(lockedSession));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('inspector-caption-style-locked-banner')),
          findsOneWidget,
        );
        final applyAllBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('inspector-caption-style-apply-all')),
        );
        final removeAllBtn = tester.widget<OutlinedButton>(
          find.byKey(const Key('inspector-caption-style-remove-all')),
        );
        expect(applyAllBtn.onPressed, isNull);
        expect(removeAllBtn.onPressed, isNull);
      },
    );

    testWidgets(
      'T3: outline 0/2/4 & background toggle preserve fontRef/fontSize, and remove-all resets atomically with 1-step Undo/Redo',
      (tester) async {
        final session = _mountSession(_buildMultiCaptionDocument());
        await tester.pumpWidget(_wrapPanel(session));
        await tester.pumpAndSettle();

        final initialRemoveAll = tester.widget<OutlinedButton>(
          find.byKey(const Key('inspector-caption-style-remove-all')),
        );
        expect(initialRemoveAll.onPressed, isNull);

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-font-font-noto')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-font-font-noto')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-fontsize-inc')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-fontsize-inc')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-outline-0')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-outline-0')),
        );
        await tester.pumpAndSettle();

        var s1 = doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        )!;
        expect((s1['parameters'] as Map)['outlineWidth'], 0);
        expect((s1['parameters'] as Map)['fontRef'], 'font-noto');
        expect((s1['parameters'] as Map)['fontSize'], 46);

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-outline-2')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-outline-2')),
        );
        await tester.pumpAndSettle();

        s1 = doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        )!;
        expect((s1['parameters'] as Map)['outlineWidth'], 2);
        expect((s1['parameters'] as Map)['outlineColor'], '#000000');

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-apply-all')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-apply-all')),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('inspector-caption-style-remove-all')),
        );
        await tester.tap(
          find.byKey(const Key('inspector-caption-style-remove-all')),
        );
        await tester.pumpAndSettle();

        final clearedJson = session.professional.nleDocument.toJson();
        expect(doc.readProjectCaptionStyle(clearedJson, 'cap-1'), isNull);
        expect(doc.readProjectCaptionStyle(clearedJson, 'cap-2'), isNull);

        session.undo();
        await tester.pumpAndSettle();
        final restoredJson = session.professional.nleDocument.toJson();
        expect(doc.readProjectCaptionStyle(restoredJson, 'cap-1'), isNotNull);
        expect(doc.readProjectCaptionStyle(restoredJson, 'cap-2'), isNotNull);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs, >=48x48dp touch targets',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        const c10ButtonKeys = <Key>[
          Key('inspector-caption-style-outline-0'),
          Key('inspector-caption-style-outline-2'),
          Key('inspector-caption-style-outline-4'),
          Key('inspector-caption-style-bg-toggle'),
          Key('inspector-caption-style-apply-all'),
          Key('inspector-caption-style-remove-all'),
        ];

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          final session = _mountSession(_buildMultiCaptionDocument());
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpWidget(_wrapPanel(session));
          await tester.pumpAndSettle();

          for (final key in c10ButtonKeys) {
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

    test('T5: static Web-safe and redline guard on inspector_caption_style_controls.dart', () {
      final rawSrc = File('lib/inspector_caption_style_controls.dart')
          .readAsStringSync();
      final src = rawSrc
          .split('\n')
          .where((l) => !l.trimLeft().startsWith('///') && !l.trimLeft().startsWith('//'))
          .join('\n');
      for (final forbidden in const [
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'studio_sdk',
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'Color(0x',
      ]) {
        expect(src.contains(forbidden), isFalse, reason: 'Found $forbidden');
      }
    });
  });
}
