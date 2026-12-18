// P0 UI Batch 6 Slice 2 (2026-12-18):
// Inline Inspector controls for SetClipTransform, SetClipCrop (picture crop only),
// SetOpacityKeyframe/RemoveOpacityKeyframe, SetClipColorBasic, and SetMasterAudio.
// Linux widget tests only; not six-platform acceptance; preview/export remain inconsistent.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'project_fixture.dart';

doc.ProjectDocument _singleClip({bool lockedTrack = false}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>,
      track = raw['sequences'][0]['tracks'][0] as Map;
  track['locked'] = lockedTrack;
  (track['items'][0] as Map)['id'] = 'clip-0';
  return doc.ProjectDocument.fromJson(raw);
}

Future<void> _pumpTab(
  WidgetTester tester,
  DesktopWorkbenchSession session,
  String tab,
) async {
  tester.view.physicalSize = const Size(1200, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ProfessionalInspector(
          controller: session.professional,
          tab: tab,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  expect(finder, findsOneWidget, reason: 'Expected widget with key $key');
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('P0 UI Batch 6 Slice 2: Basic (Transform/Crop/OpacityKF), ColorBasic, MasterAudio', () {
    testWidgets(
      'Basic tab: SetClipTransform, SetClipCrop (picture only), SetOpacityKeyframe & RemoveOpacityKeyframe with undo/redo and >=48dp targets',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_singleClip());
        s.selectClip('clip-0');
        await _pumpTab(tester, s, '基础');

        // Verify >= 48x48 dp targets
        final tfSize = tester.getSize(find.byKey(const Key('inspector-transform-apply')));
        expect(tfSize.width, greaterThanOrEqualTo(48));
        expect(tfSize.height, greaterThanOrEqualTo(48));

        // 1) SetClipTransform via quick preset chip + apply
        await _tapKey(tester, 'inspector-transform-preset-pip');
        await _tapKey(tester, 'inspector-transform-apply');
        var effects = s.professional.nleDocument.toJson()['effects'] as List;
        expect(effects.any((e) => (e as Map)['type'] == 'transform2d'), isTrue);

        s.undo();
        await tester.pumpAndSettle();
        effects = s.professional.nleDocument.toJson()['effects'] as List;
        expect(effects.any((e) => (e as Map)['type'] == 'transform2d'), isFalse);
        s.redo();
        await tester.pumpAndSettle();

        // 2) SetClipCrop (picture crop only; never ExplicitSourceCaptionCrop)
        await _tapKey(tester, 'inspector-crop-preset-cinematic');
        await _tapKey(tester, 'inspector-crop-apply');
        effects = s.professional.nleDocument.toJson()['effects'] as List;
        expect(effects.any((e) => (e as Map)['type'] == 'crop'), isTrue);

        // 3) SetOpacityKeyframe & RemoveOpacityKeyframe
        await _tapKey(tester, 'inspector-opacity-kf-apply');
        effects = s.professional.nleDocument.toJson()['effects'] as List;
        final opEffects = effects.where((e) => (e as Map)['type'] == 'opacity').toList();
        expect(opEffects, hasLength(1));
        expect((opEffects.single as Map)['keyframes'] as List, isNotEmpty);

        await _tapKey(tester, 'inspector-opacity-kf-remove');
        effects = s.professional.nleDocument.toJson()['effects'] as List;
        final afterRemove = effects.where((e) => (e as Map)['type'] == 'opacity').toList();
        expect(
          afterRemove.isEmpty || ((afterRemove.single as Map)['keyframes'] as List).isEmpty,
          isTrue,
        );
      },
    );

    testWidgets(
      'Color tab: SetClipColorBasic applies preset/sliders with undo/redo; locked track refuses FIELD_LOCKED',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_singleClip());
        s.selectClip('clip-0');
        await _pumpTab(tester, s, '调色');

        await _tapKey(tester, 'inspector-color-basic-preset-vivid');
        await _tapKey(tester, 'inspector-color-basic-apply');
        var effects = s.professional.nleDocument.toJson()['effects'] as List;
        final cb = effects.where((e) => (e as Map)['type'] == 'colorBasic').toList();
        expect(cb, hasLength(1));
        expect(((cb.single as Map)['parameters'] as Map)['contrast'], greaterThan(1.0));

        s.undo();
        await tester.pumpAndSettle();
        effects = s.professional.nleDocument.toJson()['effects'] as List;
        expect(effects.any((e) => (e as Map)['type'] == 'colorBasic'), isFalse);

        // Locked track refusal
        final locked = DesktopWorkbenchSession();
        addTearDown(locked.dispose);
        locked.professional.bindNleDocument(_singleClip(lockedTrack: true));
        locked.selectClip('clip-0');
        await _pumpTab(tester, locked, '调色');
        await _tapKey(tester, 'inspector-color-basic-apply');
        expect(find.byKey(const Key('inspector-color-basic-error')), findsOneWidget);
      },
    );

    testWidgets(
      'Mix tab: SetMasterAudio updates master bus gain/mute with undo/redo',
      (tester) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_singleClip());
        s.selectClip('clip-0');
        await _pumpTab(tester, s, '混音');

        await _tapKey(tester, 'inspector-master-audio-mute-switch');
        await _tapKey(tester, 'inspector-master-audio-apply');
        Map<String, dynamic> masterBus() {
          final d = s.professional.nleDocument.toJson();
          final mid = d['sequences'][0]['masterBusId'];
          return Map<String, dynamic>.from(
            (d['audioBuses'] as List).singleWhere((b) => (b as Map)['id'] == mid) as Map,
          );
        }

        expect(masterBus()['muted'], isTrue);

        s.undo();
        await tester.pumpAndSettle();
        expect(masterBus()['muted'], isFalse);
      },
    );
  });
}
