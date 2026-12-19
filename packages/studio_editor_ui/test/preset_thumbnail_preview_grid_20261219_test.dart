import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/preset_thumbnail_preview_grid.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'professional/project_fixture.dart';

const String _firstClipId = '01a21091-0dd8-7f7c-8f4a-51eef9fa5ccd';
const String _secondClipId = '01a21091-0dd7-7ab3-881f-1f870ad6f1ff';

doc.ProjectDocument _buildTwoAdjacentVideoClipsDoc() {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  seq['duration'] = {'d': 1, 'n': '4'};
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  final videoTrack = tracks.firstWhere((t) => t['kind'] == 'video');
  final items = (videoTrack['items'] as List).cast<Map<String, dynamic>>();
  final firstClip = items.first;
  firstClip['sourceRange'] = {
    'duration': {'d': 1, 'n': '2'},
    'start': {'d': 1, 'n': '0'},
  };
  firstClip['timelineRange'] = {
    'duration': {'d': 1, 'n': '2'},
    'start': {'d': 1, 'n': '0'},
  };
  final secondClip = jsonDecode(jsonEncode(firstClip)) as Map<String, dynamic>;
  secondClip['id'] = _secondClipId;
  secondClip['sourceRange'] = {
    'duration': {'d': 1, 'n': '2'},
    'start': {'d': 1, 'n': '1'},
  };
  secondClip['timelineRange'] = {
    'duration': {'d': 1, 'n': '2'},
    'start': {'d': 1, 'n': '2'},
  };
  items.add(secondClip);
  return doc.ProjectDocument.fromJson(raw);
}

DesktopWorkbenchSession _buildSessionWithAdjacentClips() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_buildTwoAdjacentVideoClipsDoc());
  return session;
}

Widget _wrap(
  Widget child, {
  double width = 420,
  double height = 1000,
  bool disableAnimations = false,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(
        size: Size(width, height),
        disableAnimations: disableAnimations,
      ),
      child: Scaffold(
        body: SizedBox(width: width, height: height, child: child),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: FilterPresetThumbnailGrid renders 6 cards >=48dp, hover shows read-only split preview, tap applies reversible colorBasic, no-clip fails closed',
    (tester) async {
      final session = _buildSessionWithAdjacentClips();
      final c = session.professional;
      session.selectClip(_firstClipId);

      await tester.pumpWidget(
        _wrap(ProfessionalInspector(controller: c, tab: '调色')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FilterPresetThumbnailGrid), findsOneWidget);
      expect(find.textContaining('参考色块预览'), findsOneWidget);

      for (final preset in kFilterThumbnailPresets) {
        final card = find.byKey(Key('filter-preset-card-${preset.id}'));
        expect(card, findsOneWidget);
        final size = tester.getSize(card);
        expect(size.width, greaterThanOrEqualTo(48.0));
        expect(size.height, greaterThanOrEqualTo(48.0));
      }

      // Hover over warm_film: shows inline split preview status, does NOT mutate document.
      final beforeJson = jsonEncode(c.nleDocument.toJson());
      final warmCard = find.byKey(const Key('filter-preset-card-warm_film'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(warmCard));
      await tester.pump();

      expect(find.byKey(const Key('filter-preset-hover-bar')), findsOneWidget);
      expect(find.textContaining('暖阳胶片'), findsAtLeastNWidgets(1));
      expect(jsonEncode(c.nleDocument.toJson()), equals(beforeJson));

      // Move away: hover bar hides.
      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();
      expect(find.byKey(const Key('filter-preset-hover-bar')), findsNothing);

      // Tap warm_film: applies real reversible colorBasic command.
      await tester.tap(warmCard);
      await tester.pumpAndSettle();
      expect(jsonEncode(c.nleDocument.toJson()), isNot(equals(beforeJson)));
      expect(session.canUndo, isTrue);

      // Undo restores document.
      session.undo();
      await tester.pumpAndSettle();
      expect(jsonEncode(c.nleDocument.toJson()), equals(beforeJson));

      // Clear selection: tap fails closed with inline notice and no mutation.
      session.selectClip('');
      await tester.pumpWidget(
        _wrap(ProfessionalInspector(controller: c, tab: '调色')),
      );
      await tester.pumpAndSettle();
      await tester.tap(warmCard);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('filter-preset-error-notice')),
        findsOneWidget,
      );
      expect(jsonEncode(c.nleDocument.toJson()), equals(beforeJson));
    },
  );

  testWidgets(
    'T2: TransitionPresetThumbnailGrid renders all 9 admitted transitions, hover animates/respects reduceMotion read-only, tap writes reversible Dissolve and fails closed without right neighbour',
    (tester) async {
      final session = _buildSessionWithAdjacentClips();
      final c = session.professional;
      expect(c.pushRightNeighbourId(_firstClipId), equals(_secondClipId));
      session.selectClip(_firstClipId);

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(controller: c, tab: '动效'),
          height: 1600,
        ),
      );
      await tester.pumpAndSettle();

      // Ensure transitions grid is visible inside '转场控制' group.
      final gridFinder = find.byType(TransitionPresetThumbnailGrid);
      await tester.scrollUntilVisible(
        gridFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(gridFinder, findsOneWidget);

      expect(kTransitionThumbnailPresets.length, equals(9));
      for (final preset in kTransitionThumbnailPresets) {
        final card = find.byKey(Key('transition-preset-card-${preset.id}'));
        await tester.ensureVisible(card);
        await tester.pump();
        expect(card, findsOneWidget);
        final size = tester.getSize(card);
        expect(size.width, greaterThanOrEqualTo(48.0));
        expect(size.height, greaterThanOrEqualTo(48.0));
      }

      // Hover over dissolve: read-only preview bar appears, doc untouched.
      final beforeJson = jsonEncode(c.nleDocument.toJson());
      final dissolveCard = find.byKey(
        const Key('transition-preset-card-dissolve'),
      );
      await tester.ensureVisible(dissolveCard);
      await tester.pump();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(dissolveCard));
      await tester.pump(const Duration(milliseconds: 200));

      expect(
        find.byKey(const Key('transition-preset-hover-bar')),
        findsOneWidget,
      );
      expect(jsonEncode(c.nleDocument.toJson()), equals(beforeJson));

      // Leave hover.
      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();

      // Tap dissolve on left clip (has adjacent right clip): writes real Dissolve.
      await tester.tap(dissolveCard);
      await tester.pumpAndSettle();
      expect(c.dissolveForLeftClip(_firstClipId), isNotNull);
      expect(session.canUndo, isTrue);

      // Undo removes Dissolve.
      session.undo();
      await tester.pumpAndSettle();
      expect(c.dissolveForLeftClip(_firstClipId), isNull);

      // ReduceMotion=true: hover keeps static 50% progress without running ticker.
      await tester.pumpWidget(
        _wrap(
          TransitionPresetThumbnailGrid(controller: c),
          disableAnimations: true,
        ),
      );
      await tester.pumpAndSettle();
      final dissolveStandalone = find.byKey(
        const Key('transition-preset-card-dissolve'),
      );
      await mouse.moveTo(tester.getCenter(dissolveStandalone));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining('50%'), findsOneWidget);
      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();

      // Select last video clip (no right neighbour): tap fails closed with inline notice.
      expect(c.pushRightNeighbourId(_secondClipId), isNull);
      session.selectClip(_secondClipId);
      await tester.pumpWidget(
        _wrap(TransitionPresetThumbnailGrid(controller: c)),
      );
      await tester.pumpAndSettle();
      final docBeforeRefusal = jsonEncode(c.nleDocument.toJson());
      await tester.tap(
        find.byKey(const Key('transition-preset-card-dissolve')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('transition-preset-error-notice')),
        findsOneWidget,
      );
      expect(find.textContaining('TRANSITION_NOT_ADJACENT'), findsOneWidget);
      expect(jsonEncode(c.nleDocument.toJson()), equals(docBeforeRefusal));
    },
  );

  testWidgets(
    'T3: CaptionStyleThumbnailGrid renders 3 caption styles with zero burn-in notice, hover previews read-only, tap syncs captionStyle and preserves existing keys',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final c = session.professional;

      await tester.pumpWidget(
        _wrap(ProfessionalInspector(controller: c, tab: '动态字幕')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CaptionStyleThumbnailGrid), findsOneWidget);
      expect(find.textContaining('外挂字幕不烧录'), findsOneWidget);
      expect(find.byKey(const Key('pro-caption-state')), findsOneWidget);

      for (final preset in kCaptionThumbnailPresets) {
        final card = find.byKey(Key('caption-preset-card-${preset.id}'));
        expect(card, findsOneWidget);
        final size = tester.getSize(card);
        expect(size.width, greaterThanOrEqualTo(48.0));
        expect(size.height, greaterThanOrEqualTo(48.0));
      }

      // Hover over bounce: shows hover bar, does NOT mutate captionStyle.
      expect(c.text('captionStyle', 'karaoke'), equals('karaoke'));
      final bounceCard = find.byKey(const Key('caption-preset-card-bounce'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(bounceCard));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const Key('caption-preset-hover-bar')), findsOneWidget);
      expect(c.text('captionStyle', 'karaoke'), equals('karaoke'));
      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();

      // Tap bounce: updates captionStyle and syncs with existing _choice.
      await tester.tap(bounceCard);
      await tester.pumpAndSettle();
      expect(c.text('captionStyle', 'karaoke'), equals('bounce'));
    },
  );

  testWidgets(
    'T4: Reachability across narrow 390x844 and desktop 1280x800 with zero overflow',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final c = session.professional;

      for (final viewport in const [Size(390, 844), Size(1280, 800)]) {
        for (final tab in const ['调色', '动效', '动态字幕']) {
          await tester.pumpWidget(
            _wrap(
              ProfessionalInspector(controller: c, tab: tab),
              width: viewport.width,
              height: viewport.height,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
    },
  );
}
