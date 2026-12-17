// Workbench UI Slice B (2026-12-17): inspector File LUT + push transition.
// Linux widget tests only; not six-platform acceptance; preview/export
// remain inconsistent.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

import '../professional/project_fixture.dart';

const greenCube = '''
TITLE "all-green"
LUT_3D_SIZE 2
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
''';

doc.ProjectDocument threeClips({bool lockedTrack = false}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>,
      track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['locked'] = lockedTrack;
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

List<Map> fileLuts(DesktopWorkbenchSession s) => [
  for (final e in s.professional.nleDocument.toJson()['effects'] as List)
    if (doc.isS2FileLutEffectType('${(e as Map)['type']}')) e,
];

List<Map> pushes(DesktopWorkbenchSession s) =>
    doc.pushTransitionEffects(s.professional.nleDocument.toJson());

Future<void> pumpInspector(
  WidgetTester t,
  DesktopWorkbenchSession s,
  String tab, {
  FileLutCubeTextPicker? picker,
}) async {
  const size = Size(900, 4000);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: s,
          builder: (context, _) => ProfessionalInspector(
            controller: s.professional,
            tab: tab,
            fileLutCubeTextPicker: picker,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

String textOf(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data ?? '';

void main() {
  group('B1 inspector file LUT', () {
    testWidgets('paste .cube -> apply writes fileLut; clear removes; undo/redo',
        (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips());
      await pumpInspector(t, s, '调色');
      expect(find.byKey(const Key('inspector-file-lut-section')), findsOneWidget);
      expect(fileLuts(s), isEmpty);
      expect(
        t.widget<OutlinedButton>(
          find.byKey(const Key('inspector-file-lut-clear')),
        ).onPressed,
        isNull,
      );

      await t.enterText(
        find.byKey(const Key('inspector-file-lut-text')),
        greenCube,
      );
      await tapKey(t, 'inspector-file-lut-pick');
      expect(fileLuts(s), hasLength(1));
      expect(fileLuts(s).single['type'], 'fileLut');
      expect(
        fileLuts(s).single['parameters']['cubeText'],
        contains('LUT_3D_SIZE 2'),
      );
      expect(textOf(t, 'inspector-file-lut-status'), contains('已写入'));
      expect(find.byKey(const Key('inspector-file-lut-error')), findsNothing);
      expect(textOf(t, 'inspector-file-lut-state'), contains('LUT_3D_SIZE 2'));

      s.undo();
      await t.pumpAndSettle();
      expect(fileLuts(s), isEmpty);
      s.redo();
      await t.pumpAndSettle();
      expect(fileLuts(s), hasLength(1));

      await tapKey(t, 'inspector-file-lut-clear');
      expect(fileLuts(s), isEmpty);
      s.undo();
      await t.pumpAndSettle();
      expect(fileLuts(s), hasLength(1));
    });

    testWidgets('invalid cube shows S2_LUT_CUBE_INVALID and does not mutate',
        (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips());
      await pumpInspector(t, s, '调色');
      final before = s.professional.nleDocument.canonicalJson;
      await t.enterText(
        find.byKey(const Key('inspector-file-lut-text')),
        'LUT_3D_SIZE 2\nnot a cube\n',
      );
      await tapKey(t, 'inspector-file-lut-pick');
      expect(textOf(t, 'inspector-file-lut-error'), contains('S2_LUT_CUBE_INVALID'));
      expect(s.professional.nleDocument.canonicalJson, before);
      expect(s.editMessage, contains('S2_LUT_CUBE_INVALID'));
    });

    testWidgets('empty paste shows S2_LUT_CUBE_UNAVAILABLE honestly', (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips());
      await pumpInspector(t, s, '调色');
      await tapKey(t, 'inspector-file-lut-pick');
      expect(
        textOf(t, 'inspector-file-lut-error'),
        contains('S2_LUT_CUBE_UNAVAILABLE'),
      );
      expect(fileLuts(s), isEmpty);
    });

    testWidgets('host picker supplies cube text; cancel is a no-op', (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips());
      String? next;
      await pumpInspector(t, s, '调色', picker: () async => next);
      expect(find.byKey(const Key('inspector-file-lut-text')), findsNothing);
      await tapKey(t, 'inspector-file-lut-pick');
      expect(fileLuts(s), isEmpty);
      next = greenCube;
      await tapKey(t, 'inspector-file-lut-pick');
      expect(fileLuts(s), hasLength(1));
    });

    testWidgets('locked video track refuses with FIELD_LOCKED', (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips(lockedTrack: true));
      await pumpInspector(t, s, '调色');
      expect(find.byKey(const Key('inspector-file-lut-locked')), findsOneWidget);
      final before = s.professional.nleDocument.canonicalJson;
      await t.enterText(
        find.byKey(const Key('inspector-file-lut-text')),
        greenCube,
      );
      await tapKey(t, 'inspector-file-lut-pick');
      expect(textOf(t, 'inspector-file-lut-error'), contains('FIELD_LOCKED'));
      expect(s.professional.nleDocument.canonicalJson, before);
    });
  });

  group('B2 inspector push transition', () {
    testWidgets('four directions write studio.fx/pushTransition@1.0.0; undo/redo',
        (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips());
      s.selectClip('clip-0');
      await pumpInspector(t, s, '动效');
      expect(find.byKey(const Key('inspector-push-section')), findsOneWidget);
      for (final d in ['left', 'right', 'up', 'down']) {
        final f = find.byKey(Key('inspector-push-dir-$d'));
        expect(f, findsOneWidget);
        final size = t.getSize(f);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      for (final d in ['left', 'right', 'up', 'down']) {
        await tapKey(t, 'inspector-push-dir-$d');
        await tapKey(t, 'inspector-push-apply');
        expect(pushes(s), hasLength(1), reason: d);
        final e = pushes(s).single;
        expect(e['type'], doc.pushTransitionEffectType);
        expect(e['pluginVersion'], doc.pushTransitionPluginVersion);
        final p = e['parameters'] as Map;
        expect(p['direction'], d);
        expect(p['leftClipId'], 'clip-0');
        expect(p['rightClipId'], 'clip-1');
        doc.requireClosedPushParameters(p);
        expect(find.byKey(const Key('inspector-push-error')), findsNothing);
      }
      // Direction switch is undoable back to the previous direction.
      s.undo();
      await t.pumpAndSettle();
      expect((pushes(s).single['parameters'] as Map)['direction'], 'up');
      s.redo();
      await t.pumpAndSettle();
      expect((pushes(s).single['parameters'] as Map)['direction'], 'down');

      await tapKey(t, 'inspector-push-remove');
      expect(pushes(s), isEmpty);
      s.undo();
      await t.pumpAndSettle();
      expect(pushes(s), hasLength(1));
    });

    testWidgets('duration fields are written as before/after frames', (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips());
      s.selectClip('clip-0');
      await pumpInspector(t, s, '动效');
      await t.enterText(find.byKey(const Key('inspector-push-before')), '3');
      await t.enterText(find.byKey(const Key('inspector-push-after')), '9');
      await tapKey(t, 'inspector-push-dir-up');
      await tapKey(t, 'inspector-push-apply');
      final p = pushes(s).single['parameters'] as Map;
      expect(doc.Q.fromJson(Map<String, dynamic>.from(p['before'])),
          doc.Q.of(3, 30));
      expect(doc.Q.fromJson(Map<String, dynamic>.from(p['after'])),
          doc.Q.of(9, 30));
    });

    testWidgets('last clip has no right neighbour: TRANSITION_NOT_ADJACENT',
        (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips());
      s.selectClip('clip-2');
      await pumpInspector(t, s, '动效');
      await tapKey(t, 'inspector-push-apply');
      expect(
        textOf(t, 'inspector-push-error'),
        contains('TRANSITION_NOT_ADJACENT'),
      );
      expect(pushes(s), isEmpty);
    });

    testWidgets('locked track refuses push with FIELD_LOCKED', (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(threeClips(lockedTrack: true));
      s.selectClip('clip-0');
      await pumpInspector(t, s, '动效');
      final before = s.professional.nleDocument.canonicalJson;
      await tapKey(t, 'inspector-push-apply');
      expect(textOf(t, 'inspector-push-error'), contains('FIELD_LOCKED'));
      expect(s.professional.nleDocument.canonicalJson, before);
    });

    testWidgets('speedCurve clip refuses push with UNSUPPORTED_EDIT_TECHNIQUE',
        (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final base = threeClips();
      final curved = doc.applyEdit(
        base,
        doc.SetSpeedCurve('clip-0', [
          doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1)),
          doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
        ]),
        nextVersion: (_) => '2',
        newId: () => 'curve-0',
      );
      s.professional.bindNleDocument(curved);
      s.selectClip('clip-0');
      await pumpInspector(t, s, '动效');
      final before = s.professional.nleDocument.canonicalJson;
      await tapKey(t, 'inspector-push-apply');
      expect(
        textOf(t, 'inspector-push-error'),
        contains('UNSUPPORTED_EDIT_TECHNIQUE'),
      );
      expect(s.professional.nleDocument.canonicalJson, before);
    });

    testWidgets('desktop shell 调色/动效 tabs expose the new inline sections',
        (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      const size = Size(1600, 1100);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        StudioDesktopShellApp(
          kindOverride: StudioPlatformUxKind.webDesktop,
          session: s,
          initialWidth: size.width,
          initialRoute: StudioDesktopRoute.workbench,
          interactionOverride: DesktopInteractionPlatform.linux,
          renderExecutor: const UnavailableRenderExecutor(),
          asrTranscriber: const UnavailableLocalAsrTranscriber(),
          visionTracker: const motion.UnavailableLocalVisionTracker(),
          portraitMatter: const motion.UnavailableLocalPortraitMatter(),
          voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
          proxyTranscoder: const UnavailableProxyTranscoder(),
          preRenderExecutor: const UnavailablePreRenderExecutor(),
        ),
      );
      await t.pumpAndSettle();
      await tapKey(t, 'pro-tab-调色');
      expect(find.byKey(const Key('inspector-file-lut-pick')), findsOneWidget);
      await tapKey(t, 'pro-tab-动效');
      expect(find.byKey(const Key('inspector-push-apply')), findsOneWidget);
    });
  });
}
