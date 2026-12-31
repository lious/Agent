import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/mounted_cast_panel.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/preset_thumbnail_preview_grid.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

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

DesktopWorkbenchSession _createCastSession() {
  final session = DesktopWorkbenchSession();
  session.applyPrefab(
    assetId: 'look.hero',
    label: '主角小夏',
    type: 'characterLook',
  );
  session.applyPrefab(
    assetId: 'scene.studio_bay',
    label: '深色演播室',
    type: 'playScene',
  );
  session.applyPrefab(
    assetId: 'prop.clapper',
    label: '场记板道具',
    type: 'playProp',
  );
  return session;
}

const List<AppliedPrefab> _appliedItems = <AppliedPrefab>[
  AppliedPrefab(
    id: 'ap-1',
    assetId: 'lut.warm-cinema',
    label: '暖阳胶片 {name}',
    type: 'lutCube',
  ),
  AppliedPrefab(
    id: 'ap-2',
    assetId: 'sticker.star',
    label: '星光贴纸',
    type: 'sticker',
  ),
];

Widget _buildHost({
  required Widget child,
  ValueNotifier<ThemeData>? themeNotifier,
}) {
  final store = WorkbenchLocaleStore.shared;
  Widget app(ThemeData theme) {
    return MaterialApp(
      theme: theme,
      home: Scaffold(
        body: WorkbenchLocaleHost(
          store: store,
          builder: (_) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WorkbenchLanguagePickerBar(
                store: store,
                onClose: () {},
                maxHeight: 110,
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  final notifier = themeNotifier;
  if (notifier == null) {
    return app(EditingBayTokens.themeData());
  }
  return ValueListenableBuilder<ThemeData>(
    valueListenable: notifier,
    builder: (context, theme, _) => app(theme),
  );
}

Future<void> _setSurface(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _selectLocale(WidgetTester tester, StudioUiLocale locale) async {
  final finder = find.byKey(Key('workbench-language-option-${locale.bcp47}'));
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _settle(tester);
}

TextDirection? _nearestDirectionality(WidgetTester tester, Finder finder) {
  final element = tester.element(finder);
  TextDirection? result;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Directionality) {
      result = widget.textDirection;
      return false;
    }
    return true;
  });
  return result;
}

bool _hasLtrDirectionalityAncestor(WidgetTester tester, Finder finder) {
  return _nearestDirectionality(tester, finder) == TextDirection.ltr;
}

double _luminance(int argb) {
  double channel(int v) {
    final s = v / 255.0;
    return s <= 0.03928
        ? s / 12.92
        : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel((argb >> 16) & 0xff) +
      0.7152 * channel((argb >> 8) & 0xff) +
      0.0722 * channel(argb & 0xff);
}

double _contrast(int a, int b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void _expectNoOverflow(WidgetTester tester, String reason) {
  final exception = tester.takeException();
  expect(exception, isNull, reason: '$reason: $exception');
  expect(find.byType(AlertDialog), findsNothing);
  expect(find.byType(SimpleDialog), findsNothing);
  expect(find.byType(Dialog), findsNothing);
}

Finder _editableIn(Finder field) =>
    find.descendant(of: field, matching: find.byType(EditableText));

void main() {
  setUp(WorkbenchLocaleStore.shared.resetForTest);
  tearDown(WorkbenchLocaleStore.shared.resetForTest);

  group('Full-App i18n Slice 4: creative library, preset grids, cast panel', () {
    testWidgets(
      'T1: default zh-CN prefab library, lane/search retained across English switch, applied removal keeps id',
      (tester) async {
        await _setSurface(tester, const Size(1440, 1500));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final removed = <String>[];

        await tester.pumpWidget(
          _buildHost(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 420,
                  child: CreationHubTemplateGallery(onUseTemplate: (_) {}),
                ),
                SizedBox(
                  height: 520,
                  child: WorkbenchPrefabMediaPane(onApply: (_) {}),
                ),
                AppliedPrefabStatusBar(
                  items: _appliedItems,
                  onRemove: removed.add,
                ),
              ],
            ),
          ),
        );
        await _settle(tester);

        expect(find.text('模板玩法'), findsOneWidget);
        expect(find.text('素材库'), findsOneWidget);
        expect(find.text('当前：模板'), findsOneWidget);
        expect(find.text('已应用 2 项'), findsOneWidget);
        for (final key in const [
          'creation-hub-templates-title',
          'creation-hub-templates-gallery',
          'workbench-prefab-media-pane',
          'workbench-media-library-title',
          'workbench-prefab-active-lane-badge',
          'workbench-prefab-lane-lutCube',
          'workbench-prefab-lane-playCover',
          'workbench-prefab-lane-all',
          'workbench-applied-prefabs',
          'workbench-applied-prefabs-count-badge',
          'workbench-applied-ap-1',
        ]) {
          expect(find.byKey(Key(key)), findsOneWidget, reason: key);
        }

        await tester.tap(find.byKey(const Key('workbench-prefab-lane-lutCube')));
        await _settle(tester);
        expect(find.text('当前：滤镜'), findsOneWidget);
        final paneSearch = find.descendant(
          of: find.byKey(const Key('workbench-prefab-media-pane')),
          matching: find.byKey(const Key('prefab-search-field')),
        );
        expect(paneSearch, findsOneWidget);
        await tester.enterText(paneSearch, 'warm');
        await _settle(tester);

        await _selectLocale(tester, StudioUiLocale.en);
        expect(find.text('Asset library'), findsOneWidget);
        expect(find.text('Template playground'), findsOneWidget);
        expect(find.text('素材库'), findsNothing);
        expect(find.text('当前：滤镜'), findsNothing);
        final lutChip = tester.widget<ChoiceChip>(
          find.byKey(const Key('workbench-prefab-lane-lutCube')),
        );
        expect(lutChip.selected, isTrue);
        final searchField = tester.widget<EditableText>(_editableIn(paneSearch));
        expect(searchField.controller.text, 'warm');

        await _selectLocale(tester, StudioUiLocale.zhHans);
        expect(find.text('素材库'), findsOneWidget);
        expect(find.text('模板玩法'), findsOneWidget);
        expect(find.text('当前：滤镜'), findsOneWidget);
        expect(find.text('已应用 2 项'), findsOneWidget);
        expect(find.text('Asset library'), findsNothing);

        final deleteIcon = find.descendant(
          of: find.byKey(const Key('workbench-applied-ap-1')),
          matching: find.byType(Icon),
        );
        await tester.tap(deleteIcon);
        await _settle(tester);
        expect(removed, ['ap-1']);
        _expectNoOverflow(tester, 'T1');
      },
    );

    testWidgets(
      'T2: five-locale instant switching across library, filter grid and cast panel without project/undo/redo changes',
      (tester) async {
        await _setSurface(tester, const Size(1440, 1900));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = _buildSessionWithAdjacentClips();
        addTearDown(session.dispose);
        session.applyPrefab(
          assetId: 'look.hero',
          label: '主角小夏',
          type: 'characterLook',
        );
        final c = session.professional;
        final beforeDoc = jsonEncode(c.nleDocument.toJson());
        final undoBefore = session.undoDepth;
        final redoBefore = session.redoDepth;

        await tester.pumpWidget(
          _buildHost(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 420,
                    child: WorkbenchPrefabMediaPane(onApply: (_) {}),
                  ),
                  FilterPresetThumbnailGrid(controller: c),
                  MountedCastPanel(session: session),
                ],
              ),
            ),
          ),
        );
        await _settle(tester);

        const expectations = <StudioUiLocale, List<String>>{
          StudioUiLocale.en: ['Asset library', 'Filter preset grid'],
          StudioUiLocale.ja: ['素材ライブラリ', 'フィルタープリセットグリッド'],
          StudioUiLocale.es: [
            'Biblioteca de recursos',
            'Cuadrícula de ajustes de filtro',
          ],
          StudioUiLocale.ar: ['مكتبة الأصول', 'شبكة إعدادات المرشح المسبقة'],
        };
        const honesty = '原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026';
        expect(find.text('素材库'), findsOneWidget);
        expect(find.text('滤镜预设网格'), findsOneWidget);
        expect(find.text(honesty), findsOneWidget);

        for (final entry in expectations.entries) {
          await _selectLocale(tester, entry.key);
          expect(WorkbenchLocaleStore.shared.locale, entry.key);
          expect(
            find.text(entry.value[0]),
            findsOneWidget,
            reason: '${entry.key}',
          );
          expect(
            find.text(entry.value[1]),
            findsOneWidget,
            reason: '${entry.key}',
          );
          expect(find.text(honesty), findsNothing, reason: '${entry.key}');
          expect(find.text('主角小夏'), findsOneWidget);
          expect(jsonEncode(c.nleDocument.toJson()), beforeDoc);
          expect(session.undoDepth, undoBefore);
          expect(session.redoDepth, redoBefore);
        }

        await _selectLocale(tester, StudioUiLocale.zhHans);
        expect(find.text('素材库'), findsOneWidget);
        expect(find.text('滤镜预设网格'), findsOneWidget);
        expect(find.text(honesty), findsOneWidget);
        expect(jsonEncode(c.nleDocument.toJson()), beforeDoc);
        expect(session.undoDepth, undoBefore);
        expect(session.redoDepth, redoBefore);
        _expectNoOverflow(tester, 'T2');
      },
    );

    testWidgets(
      'T3: filter and transition preview/apply, localized no-clip refusal and hover progress',
      (tester) async {
        await _setSurface(tester, const Size(1440, 1700));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = _buildSessionWithAdjacentClips();
        addTearDown(session.dispose);
        final c = session.professional;
        session.selectClip('');

        await tester.pumpWidget(
          _buildHost(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilterPresetThumbnailGrid(controller: c),
                  TransitionPresetThumbnailGrid(controller: c),
                ],
              ),
            ),
          ),
        );
        await _settle(tester);

        final beforeJson = jsonEncode(c.nleDocument.toJson());
        final warmCard = find.byKey(const Key('filter-preset-card-warm_film'));
        await tester.tap(warmCard);
        await _settle(tester);
        expect(find.text('未选中片段，无法写入滤镜预设；工程未改动'), findsOneWidget);
        expect(jsonEncode(c.nleDocument.toJson()), beforeJson);

        await _selectLocale(tester, StudioUiLocale.ja);
        expect(find.text('未选中片段，无法写入滤镜预设；工程未改动'), findsNothing);
        expect(
          find.text('クリップが選択されていないため、フィルタープリセットを書き込めません。プロジェクトは変更されていません'),
          findsOneWidget,
        );
        expect(jsonEncode(c.nleDocument.toJson()), beforeJson);

        await _selectLocale(tester, StudioUiLocale.zhHans);
        session.selectClip(_firstClipId);
        await _settle(tester);
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await tester.pump();
        await mouse.moveTo(tester.getCenter(warmCard));
        await _settle(tester);
        expect(find.byKey(const Key('filter-preset-hover-bar')), findsOneWidget);
        expect(find.textContaining('分屏预览：暖阳胶片'), findsOneWidget);
        await mouse.moveTo(const Offset(1, 1));
        await _settle(tester);

        await tester.tap(warmCard);
        await _settle(tester);
        final appliedJson = jsonEncode(c.nleDocument.toJson());
        expect(appliedJson, isNot(beforeJson));
        expect(session.canUndo, isTrue);
        session.undo();
        await _settle(tester);
        expect(jsonEncode(c.nleDocument.toJson()), beforeJson);

        final dissolve = find.byKey(
          const Key('transition-preset-card-dissolve'),
        );
        await tester.ensureVisible(dissolve);
        await mouse.moveTo(tester.getCenter(dissolve));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('transition-preset-hover-bar')),
          findsOneWidget,
        );
        expect(find.textContaining('预览：交叉叠化（进度'), findsOneWidget);
        await _selectLocale(tester, StudioUiLocale.es);
        // Longer translated labels can reflow the card under the pointer, so
        // hover the dissolve card again before checking the preview text.
        await tester.ensureVisible(dissolve);
        await mouse.moveTo(tester.getCenter(dissolve));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          find.byKey(const Key('transition-preset-hover-bar')),
          findsOneWidget,
        );
        expect(find.textContaining('预览：交叉叠化'), findsNothing);
        expect(find.textContaining('progreso'), findsOneWidget);
        expect(find.textContaining('%'), findsWidgets);
        await mouse.moveTo(const Offset(1, 1));
        await _settle(tester);

        await _selectLocale(tester, StudioUiLocale.zhHans);
        session.selectClip(_firstClipId);
        await _settle(tester);
        final docBeforeTransition = jsonEncode(c.nleDocument.toJson());
        await tester.ensureVisible(dissolve);
        await tester.tap(dissolve);
        await _settle(tester);
        expect(
          jsonEncode(c.nleDocument.toJson()),
          isNot(docBeforeTransition),
          reason: 'dissolve transition should be written on the adjacent cut',
        );
        expect(
          find.byKey(const Key('transition-preset-error-notice')),
          findsNothing,
        );
        await mouse.removePointer();
        _expectNoOverflow(tester, 'T3');
      },
    );

    testWidgets(
      'T4: caption style selection keeps user text unburned; cast view/expression keep stored values; missing preview translated',
      (tester) async {
        await _setSurface(tester, const Size(1440, 1900));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = _createCastSession();
        addTearDown(session.dispose);
        final c = session.professional;
        final hero = session.appliedPrefabs.firstWhere(
          (a) => a.assetId == 'look.hero',
        );
        final controls = ValueNotifier<bool>(true);
        addTearDown(controls.dispose);

        await tester.pumpWidget(
          _buildHost(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CaptionStyleThumbnailGrid(controller: c),
                  ValueListenableBuilder<bool>(
                    valueListenable: controls,
                    builder: (context, value, _) =>
                        MountedCastPanel(session: session, controls: value),
                  ),
                ],
              ),
            ),
          ),
        );
        await _settle(tester);

        await tester.tap(find.byKey(const Key('caption-preset-card-bounce')));
        await _settle(tester);
        expect(c.text('captionStyle', 'karaoke'), 'bounce');

        c.set('primaryText', '用户手改字幕 Hello');
        await _settle(tester);

        await tester.tap(find.byKey(Key('cast-view-${hero.id}')));
        await _settle(tester);
        await tester.tap(find.text('back').last);
        await _settle(tester);
        await tester.tap(find.byKey(Key('cast-expression-${hero.id}')));
        await _settle(tester);
        await tester.tap(find.text('smile').last);
        await _settle(tester);
        var updated = session.appliedPrefabs.firstWhere((a) => a.id == hero.id);
        expect(updated.view, 'back');
        expect(updated.expression, 'smile');

        await _selectLocale(tester, StudioUiLocale.ar);
        expect(c.text('primaryText', ''), '用户手改字幕 Hello');
        expect(c.text('captionStyle', 'karaoke'), 'bounce');
        expect(find.textContaining('外挂字幕不烧录'), findsNothing);
        expect(find.text('用户手改字幕'), findsWidgets);
        expect(find.text('Hello'), findsWidgets);

        await _selectLocale(tester, StudioUiLocale.en);
        updated = session.appliedPrefabs.firstWhere((a) => a.id == hero.id);
        expect(updated.view, 'back');
        expect(updated.expression, 'smile');
        expect(find.text('Back'), findsOneWidget);
        expect(find.text('Smile'), findsOneWidget);
        expect(find.text('back'), findsNothing);

        controls.value = false;
        await _settle(tester);
        expect(find.text('预览资源不可用'), findsNothing);
        expect(find.text('Preview resource unavailable'), findsWidgets);

        await _selectLocale(tester, StudioUiLocale.zhHans);
        expect(find.text('预览资源不可用'), findsWidgets);
        expect(c.text('primaryText', ''), '用户手改字幕 Hello');
        _expectNoOverflow(tester, 'T4');
      },
    );

    testWidgets(
      'T5: Arabic RTL across four viewports keeps technical text LTR, media unmirrored, no overflow',
      (tester) async {
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const sizes = <Size>[
          Size(1440, 900),
          Size(320, 740),
          Size(390, 844),
          Size(844, 390),
        ];
        for (final size in sizes) {
          await _setSurface(tester, size);
          final session = _buildSessionWithAdjacentClips();
          session.applyPrefab(
            assetId: 'look.hero',
            label: '主角小夏',
            type: 'characterLook',
          );
          final c = session.professional;
          final removed = <String>[];
          await tester.pumpWidget(
            _buildHost(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 460,
                      child: WorkbenchPrefabMediaPane(onApply: (_) {}),
                    ),
                    AppliedPrefabStatusBar(
                      items: _appliedItems,
                      onRemove: removed.add,
                    ),
                    TransitionPresetThumbnailGrid(controller: c),
                    MountedCastPanel(session: session),
                  ],
                ),
              ),
            ),
          );
          await _settle(tester);
          await _selectLocale(tester, StudioUiLocale.ar);
          final tag = '$size';

          final firstLane = find.byKey(
            const Key('workbench-prefab-lane-lutCube'),
          );
          final lastLane = find.byKey(const Key('workbench-prefab-lane-all'));
          expect(firstLane, findsOneWidget, reason: 'lane chips at $tag');
          expect(lastLane, findsOneWidget, reason: 'lane chips at $tag');
          expect(
            tester.getCenter(firstLane).dx,
            greaterThan(tester.getCenter(lastLane).dx),
            reason: 'lanes should start from the right at $tag',
          );
          expect(
            Directionality.of(
              tester.element(
                find.byKey(const Key('workbench-prefab-media-pane')),
              ),
            ),
            TextDirection.rtl,
            reason: tag,
          );

          expect(find.text('暖阳胶片 {name}'), findsOneWidget, reason: tag);

          final dissolve = find.byKey(
            const Key('transition-preset-card-dissolve'),
          );
          await tester.ensureVisible(dissolve);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          await tester.pump();
          await mouse.moveTo(tester.getCenter(dissolve));
          await tester.pump(const Duration(milliseconds: 300));
          final hoverBar = find.byKey(
            const Key('transition-preset-hover-bar'),
          );
          expect(hoverBar, findsOneWidget, reason: tag);
          final percent = find.descendant(
            of: hoverBar,
            matching: find.textContaining('%'),
          );
          expect(percent, findsWidgets, reason: tag);
          expect(
            _hasLtrDirectionalityAncestor(tester, percent.first),
            isTrue,
            reason: 'transition percentage must be LTR at $tag',
          );
          await mouse.moveTo(const Offset(1, 1));
          await tester.pump();
          await mouse.removePointer();

          final summary = find.textContaining('characterLook · ');
          expect(summary, findsOneWidget, reason: tag);
          expect(
            _hasLtrDirectionalityAncestor(tester, summary),
            isTrue,
            reason: 'cast technical summary must be LTR at $tag',
          );
          expect(find.text('主角小夏'), findsOneWidget, reason: tag);

          for (final element in find.byType(Image).evaluate()) {
            final image = element.widget as Image;
            expect(image.matchTextDirection, isFalse, reason: tag);
          }
          for (final element in find.byType(Transform).evaluate()) {
            final t = element.widget as Transform;
            expect(
              t.transform.storage[0] >= 0,
              isTrue,
              reason: 'no horizontal mirror at $tag',
            );
          }

          final chipSize = tester.getSize(
            find.byKey(const Key('workbench-applied-ap-1')),
          );
          expect(chipSize.height, greaterThanOrEqualTo(48.0), reason: tag);
          final cardSize = tester.getSize(dissolve);
          expect(cardSize.height, greaterThanOrEqualTo(48.0), reason: tag);
          expect(cardSize.width, greaterThanOrEqualTo(48.0), reason: tag);

          _expectNoOverflow(tester, 'T5 $tag');
          session.dispose();
          await tester.pumpWidget(const SizedBox.shrink());
        }
      },
    );

    testWidgets(
      'T6: M47 dynamic skin across all 8 public widgets, WCAG contrast, painter refresh and static redlines',
      (tester) async {
        await _setSurface(tester, const Size(1440, 3400));
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = _buildSessionWithAdjacentClips();
        addTearDown(session.dispose);
        session.applyPrefab(
          assetId: 'look.hero',
          label: '主角小夏',
          type: 'characterLook',
        );
        final c = session.professional;
        final theme = ValueNotifier<ThemeData>(
          EditingBayTokens.themeDataFor(
            skinMode: EditingBaySkinMode.darkPro,
            accentPreset: EditingBayAccentPreset.iceBlue,
          ),
        );
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 360,
                    child: CreationHubTemplateGallery(onUseTemplate: (_) {}),
                  ),
                  SizedBox(
                    height: 420,
                    child: WorkbenchPrefabMediaPane(onApply: (_) {}),
                  ),
                  AppliedPrefabStatusBar(
                    items: _appliedItems,
                    onRemove: (_) {},
                  ),
                  PresetThumbnailPreviewGrid<String>(
                    title: 'Custom title',
                    honestyLabel: 'Custom honesty',
                    items: const <String>[],
                    idOf: (s) => s,
                    labelOf: (s) => s,
                    cardKeyPrefix: 'custom-card',
                    selectedId: null,
                    hoveredId: null,
                    onHoverChanged: (_) {},
                    onSelect: (_) {},
                    thumbnailBuilder: (context, item, hovered) =>
                        const SizedBox.shrink(),
                    statusBadgeKey: const Key('custom-status-badge'),
                  ),
                  FilterPresetThumbnailGrid(controller: c),
                  TransitionPresetThumbnailGrid(controller: c),
                  CaptionStyleThumbnailGrid(controller: c),
                  MountedCastPanel(session: session),
                ],
              ),
            ),
          ),
        );
        await _settle(tester);
        await _selectLocale(tester, StudioUiLocale.es);
        expect(find.text('Custom title'), findsOneWidget);
        expect(
          find.text('No hay ajustes preestablecidos disponibles'),
          findsOneWidget,
        );

        for (final skin in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            final palette = EditingBayPalette.resolve(
              skinMode: skin,
              accentPreset: accent,
            );
            theme.value = EditingBayTokens.themeDataFor(
              skinMode: skin,
              accentPreset: accent,
            );
            await _settle(tester);
            final tag = '${skin.id}/${accent.id}';

            final pane = tester.widget<Material>(
              find.byKey(const Key('workbench-prefab-media-pane')),
            );
            expect(pane.color, Color(palette.surface), reason: tag);
            final cast = tester.widget<Material>(
              find.byKey(const Key('mounted-cast-panel')),
            );
            expect(cast.color, Color(palette.surface), reason: tag);

            for (final badgeKey in const [
              'filter-preset-status-badge',
              'transition-preset-status-badge',
              'caption-preset-status-badge',
              'custom-status-badge',
            ]) {
              final badge = find.byKey(Key(badgeKey));
              expect(badge, findsOneWidget, reason: '$badgeKey $tag');
              final gridMaterial = tester.widget<Material>(
                find.ancestor(of: badge, matching: find.byType(Material)).first,
              );
              expect(
                gridMaterial.color,
                Color(palette.surface),
                reason: '$badgeKey grid surface $tag',
              );
              final label = tester.widget<Text>(
                find.descendant(of: badge, matching: find.byType(Text)).first,
              );
              final labelColor = label.style!.color!;
              final decoration =
                  tester.widget<Container>(badge).decoration! as BoxDecoration;
              expect(
                decoration.color,
                Color(palette.surfaceRaised),
                reason: '$badgeKey badge bg $tag',
              );
              if (skin == EditingBaySkinMode.lightStudio) {
                expect(
                  _contrast(labelColor.toARGB32(), palette.surfaceRaised),
                  greaterThanOrEqualTo(4.5),
                  reason: '$badgeKey $tag',
                );
              }
              if (skin == EditingBaySkinMode.highContrastLight) {
                expect(
                  _contrast(labelColor.toARGB32(), palette.surfaceRaised),
                  greaterThanOrEqualTo(7.0),
                  reason: '$badgeKey $tag',
                );
              }
            }

            final captionCanvas = tester
                .widgetList<Container>(
                  find.descendant(
                    of: find.byKey(const Key('caption-preset-card-karaoke')),
                    matching: find.byType(Container),
                  ),
                )
                .where((w) => w.color != null)
                .toList();
            expect(
              captionCanvas.any((w) => w.color == Color(palette.canvas)),
              isTrue,
              reason: 'caption thumbnail canvas $tag',
            );

            final honestyFinder = find.text('Custom honesty');
            final honesty = tester.widget<Text>(honestyFinder);
            expect(
              honesty.style?.color ??
                  DefaultTextStyle.of(tester.element(honestyFinder)).style.color,
              Color(palette.textSecondary),
              reason: tag,
            );
            expect(WorkbenchLocaleStore.shared.locale, StudioUiLocale.es);
          }
        }

        theme.value = EditingBayTokens.themeDataFor(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        await _settle(tester);
        expect(
          tester
              .widget<Material>(find.byKey(const Key('mounted-cast-panel')))
              .color,
          const Color(EditingBayTokens.surface),
        );

        final forbiddenTokenColor = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled|colorFor|contrastPairs)\b',
        );
        final forbiddenHexColor = RegExp(r'Color\(\s*0x[0-9a-fA-F]+\s*\)');
        const forbiddenPatterns = <String>[
          'package:flutter/material.dart',
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'DateTime.now',
          'Timer.',
          'showDialog(',
          'showModalBottomSheet(',
          'AlertDialog(',
        ];
        for (final relPath in const [
          'lib/prefab_shell_wiring.dart',
          'lib/preset_thumbnail_preview_grid.dart',
          'lib/mounted_cast_panel.dart',
        ]) {
          final src = File(relPath).readAsStringSync();
          expect(
            forbiddenTokenColor
                .allMatches(src)
                .map((m) => m.group(0))
                .toList(),
            isEmpty,
            reason: 'Residual static EditingBayTokens color in $relPath',
          );
          expect(forbiddenHexColor.hasMatch(src), isFalse, reason: relPath);
          for (final forbidden in forbiddenPatterns) {
            expect(
              src.contains(forbidden),
              isFalse,
              reason: '$relPath $forbidden',
            );
          }
          expect(
            src,
            contains('EditingBayPalette.of(context)'),
            reason: relPath,
          );
          expect(
            src,
            contains('WorkbenchLocaleScope.maybeOf(context)'),
            reason: relPath,
          );
        }
      },
    );
  });
}
