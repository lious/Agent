import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/preset_thumbnail_preview_grid.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';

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

DesktopWorkbenchSession _buildSession() {
  final session = DesktopWorkbenchSession();
  session.professional.bindNleDocument(_buildTwoAdjacentVideoClipsDoc());
  session.selectClip(_firstClipId);
  return session;
}

Widget _wrap(Widget child, {double width = 1280, double height = 800}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: Size(width, height)),
      child: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

bool _hasLiveRegionAncestor(WidgetTester tester, Finder target) {
  final semantics = tester.widgetList<Semantics>(
    find.ancestor(of: target, matching: find.byType(Semantics)),
  );
  return semantics.any((s) => s.properties.liveRegion == true);
}

void main() {
  testWidgets(
    'T1: all 3 grids expose static public Keys, legacy Keys, and liveRegion on statusBadgeKey / hoverBarKey / errorNoticeKey',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final session = _buildSession();
      final c = session.professional;

      await tester.pumpWidget(
        _wrap(
          Column(
            children: [
              FilterPresetThumbnailGrid(controller: c),
              TransitionPresetThumbnailGrid(controller: c),
              CaptionStyleThumbnailGrid(controller: c),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(FilterPresetThumbnailGrid.cardKeyPrefix, 'filter-preset-card');
      expect(
        TransitionPresetThumbnailGrid.cardKeyPrefix,
        'transition-preset-card',
      );
      expect(CaptionStyleThumbnailGrid.cardKeyPrefix, 'caption-preset-card');

      expect(find.byKey(FilterPresetThumbnailGrid.statusBadgeKey), findsOneWidget);
      expect(
        find.byKey(TransitionPresetThumbnailGrid.statusBadgeKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionStyleThumbnailGrid.statusBadgeKey),
        findsOneWidget,
      );

      expect(
        _hasLiveRegionAncestor(
          tester,
          find.byKey(FilterPresetThumbnailGrid.statusBadgeKey),
        ),
        isTrue,
      );
      expect(
        _hasLiveRegionAncestor(
          tester,
          find.byKey(TransitionPresetThumbnailGrid.statusBadgeKey),
        ),
        isTrue,
      );
      expect(
        _hasLiveRegionAncestor(
          tester,
          find.byKey(CaptionStyleThumbnailGrid.statusBadgeKey),
        ),
        isTrue,
      );

      // Hover shows liveRegion hoverBarKey without mutating document.
      final warmCard = find.byKey(const Key('filter-preset-card-warm_film'));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(warmCard));
      await tester.pump();

      expect(find.byKey(FilterPresetThumbnailGrid.hoverBarKey), findsOneWidget);
      expect(
        _hasLiveRegionAncestor(
          tester,
          find.byKey(FilterPresetThumbnailGrid.hoverBarKey),
        ),
        isTrue,
      );
      await mouse.moveTo(const Offset(1, 1));
      await tester.pump();

      // Clear selection and tap filter card -> errorNoticeKey exposes liveRegion.
      session.selectClip('');
      await tester.tap(warmCard);
      await tester.pumpAndSettle();
      expect(
        find.byKey(FilterPresetThumbnailGrid.errorNoticeKey),
        findsOneWidget,
      );
      expect(
        _hasLiveRegionAncestor(
          tester,
          find.byKey(FilterPresetThumbnailGrid.errorNoticeKey),
        ),
        isTrue,
      );

      semantics.dispose();
    },
  );

  testWidgets(
    'T2: preset cards expose MergeSemantics + button/enabled/selected, >=48x48dp touch targets, and reversible tap selection',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final session = _buildSession();
      final c = session.professional;

      await tester.pumpWidget(
        _wrap(FilterPresetThumbnailGrid(controller: c)),
      );
      await tester.pumpAndSettle();

      final warmCard = find.byKey(const Key('filter-preset-card-warm_film'));
      final size = tester.getSize(warmCard);
      expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      expect(
        find.ancestor(of: warmCard, matching: find.byType(MergeSemantics)),
        findsAtLeastNWidgets(1),
      );
      final beforeData = tester.getSemantics(warmCard).getSemanticsData();
      expect(beforeData.flagsCollection.isButton, isTrue);
      expect(beforeData.flagsCollection.isEnabled != Tristate.isFalse, isTrue);
      expect(beforeData.flagsCollection.isSelected == Tristate.isTrue, isFalse);

      final beforeDoc = jsonEncode(c.nleDocument.toJson());
      await tester.tap(warmCard);
      await tester.pumpAndSettle();

      final afterData = tester.getSemantics(warmCard).getSemanticsData();
      expect(afterData.flagsCollection.isSelected == Tristate.isTrue, isTrue);
      expect(jsonEncode(c.nleDocument.toJson()), isNot(equals(beforeDoc)));

      // Undo restores document cleanly.
      session.undo();
      await tester.pumpAndSettle();
      expect(jsonEncode(c.nleDocument.toJson()), equals(beforeDoc));

      semantics.dispose();
    },
  );

  test('T3: 6 permanentHonestyLocks & zero-clock buildDeterministicSummaryText are deterministic', () {
    expect(PresetThumbnailPreviewGrid.permanentHonestyLocks.length, 6);
    expect(
      PresetThumbnailPreviewGrid.permanentHonestyLocks,
      containsAll(<String>[
        'decodedVideoPixelsInThumbnail=false',
        'captionBurnedIntoMp4OrPreview=false',
        'directRtcAvailable=false',
        'verifiedOnCloudLinuxOnly=true',
        'sixPlatformVerified=false',
        'previewExportConsistent=false',
      ]),
    );

    final s1 = PresetThumbnailPreviewGrid.buildDeterministicSummaryText(
      title: '滤镜预设网格',
      itemCount: 6,
      selectedId: 'warm_film',
      hoveredId: null,
      errorText: null,
    );
    final s2 = PresetThumbnailPreviewGrid.buildDeterministicSummaryText(
      title: '滤镜预设网格',
      itemCount: 6,
      selectedId: 'warm_film',
      hoveredId: null,
      errorText: null,
    );
    expect(s1, equals(s2));
    expect(s1, contains('title=滤镜预设网格'));
    expect(s1, contains('itemCount=6'));
    expect(s1, contains('selectedId=warm_film'));
    expect(s1, contains('decodedVideoPixelsInThumbnail=false'));
    expect(s1, contains('captionBurnedIntoMp4OrPreview=false'));
  });

  testWidgets(
    'T4: zero RenderFlex overflow, zero dialogs, >=48dp across 3 viewports, and empty state fallback',
    (tester) async {
      final session = _buildSession();
      final c = session.professional;

      for (final viewport in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        await tester.binding.setSurfaceSize(viewport);
        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                FilterPresetThumbnailGrid(controller: c),
                CaptionStyleThumbnailGrid(controller: c),
                PresetThumbnailPreviewGrid<String>(
                  title: '空预设网格',
                  honestyLabel: '参考色块预览',
                  items: const <String>[],
                  idOf: (s) => s,
                  labelOf: (s) => s,
                  cardKeyPrefix: 'empty-card',
                  selectedId: null,
                  hoveredId: null,
                  onHoverChanged: (_) {},
                  onSelect: (_) {},
                  thumbnailBuilder: (_, _, _) => const SizedBox.shrink(),
                  statusBadgeKey: const Key('empty-status-badge'),
                ),
              ],
            ),
            width: viewport.width,
            height: viewport.height,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(WorkbenchStateView), findsOneWidget);
        expect(find.byKey(const Key('empty-status-badge')), findsOneWidget);

        final warmCard = find.byKey(const Key('filter-preset-card-warm_film'));
        final cardSize = tester.getSize(warmCard);
        expect(cardSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(cardSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      }

      await tester.binding.setSurfaceSize(null);
    },
  );

  test('T5: static Web-safe, redline, Clip.antiAlias, and 6-lock guard', () {
    final source = File(
      'lib/preset_thumbnail_preview_grid.dart',
    ).readAsStringSync();
    final codeLines = source
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');

    expect(codeLines, isNot(contains('package:flutter/material.dart')));
    expect(codeLines, isNot(contains("dart:io")));
    expect(codeLines, isNot(contains("dart:ffi")));
    expect(codeLines, isNot(contains("dart:isolate")));
    expect(codeLines, isNot(contains("dart:html")));
    expect(codeLines, isNot(contains('package:studio_sdk/studio_sdk.dart')));
    expect(codeLines, isNot(contains('Color(0x')));
    expect(codeLines, isNot(contains('DateTime.now')));
    expect(codeLines, isNot(contains('Timer.')));
    expect(codeLines, isNot(contains('showDialog')));
    expect(codeLines, isNot(contains('AlertDialog')));
    expect(codeLines, isNot(contains('SimpleDialog')));
    expect(codeLines, isNot(contains('showModalBottomSheet')));
    expect(codeLines, contains('Clip.antiAlias'));
    expect(codeLines, contains('permanentHonestyLocks'));
    expect(codeLines, contains('buildDeterministicSummaryText'));
    expect(codeLines, contains('liveRegion: true'));
    expect(codeLines, contains('MergeSemantics'));
  });
}
