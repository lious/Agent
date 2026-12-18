// Workbench UI Batch 2 Slice 1 (2026-12-18):
// G6 slide 4-direction transition controls + Desktop Shell File LUT picker passthrough.
// Linux widget tests only; not six-platform acceptance; preview/export remain inconsistent.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

import '../professional/project_fixture.dart';

const _greenCube = '''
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

doc.ProjectDocument _threeClips({bool lockedTrack = false}) {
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

List<Map> _slides(DesktopWorkbenchSession s) =>
    doc.slideTransitionEffects(s.professional.nleDocument.toJson());

List<Map> _fileLuts(DesktopWorkbenchSession s) => [
  for (final e in s.professional.nleDocument.toJson()['effects'] as List)
    if (doc.isS2FileLutEffectType('${(e as Map)['type']}')) e,
];

Future<void> _pumpInspector(
  WidgetTester t,
  DesktopWorkbenchSession s,
  String tab, {
  FileLutCubeTextPicker? picker,
}) async {
  const size = Size(900, 4400);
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

Future<void> _pumpDesktopShell(
  WidgetTester t,
  DesktopWorkbenchSession s, {
  FileLutCubeTextPicker? fileLutCubeTextPicker,
}) async {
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
      fileLutCubeTextPicker: fileLutCubeTextPicker,
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

String _textOf(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data ?? '';

void main() {
  group('Slice 1A: G6 slide 4-direction transition controls', () {
    testWidgets(
      'four directions write studio.fx/slideTransition@1.0.0 with >=48dp targets; undo/redo & remove',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        await _pumpInspector(t, s, '动效');

        expect(find.byKey(const Key('inspector-slide-section')), findsOneWidget);
        expect(_textOf(t, 'inspector-slide-pair'), contains('clip-0'));
        expect(_textOf(t, 'inspector-slide-pair'), contains('clip-1'));
        expect(_textOf(t, 'inspector-slide-state'), contains('无'));

        for (final d in ['left', 'right', 'up', 'down']) {
          final f = find.byKey(Key('inspector-slide-dir-$d'));
          expect(f, findsOneWidget);
          final size = t.getSize(f);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        expect(
          t.getSize(find.byKey(const Key('inspector-slide-apply'))).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          t.getSize(find.byKey(const Key('inspector-slide-remove'))).height,
          greaterThanOrEqualTo(48),
        );

        for (final d in ['left', 'right', 'up', 'down']) {
          await _tapKey(t, 'inspector-slide-dir-$d');
          await _tapKey(t, 'inspector-slide-apply');
          expect(_slides(s), hasLength(1), reason: d);
          final e = _slides(s).single;
          expect(e['type'], doc.slideTransitionEffectType);
          expect(e['pluginVersion'], doc.slideTransitionPluginVersion);
          final p = e['parameters'] as Map;
          expect(p['direction'], d);
          expect(p['leftClipId'], 'clip-0');
          expect(p['rightClipId'], 'clip-1');
          doc.requireClosedSlideParameters(p);
          expect(find.byKey(const Key('inspector-slide-error')), findsNothing);
          expect(
            _textOf(t, 'inspector-slide-status'),
            contains(d),
          );
        }

        // Undo / redo direction change
        s.undo();
        await t.pumpAndSettle();
        expect((_slides(s).single['parameters'] as Map)['direction'], 'up');
        s.redo();
        await t.pumpAndSettle();
        expect((_slides(s).single['parameters'] as Map)['direction'], 'down');

        // Remove & undo restore
        await _tapKey(t, 'inspector-slide-remove');
        expect(_slides(s), isEmpty);
        s.undo();
        await t.pumpAndSettle();
        expect(_slides(s), hasLength(1));
      },
    );

    testWidgets('duration before/after frames written and invalid range refused',
        (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(_threeClips());
      s.selectClip('clip-0');
      await _pumpInspector(t, s, '动效');

      // 0 + 0 frames -> TRANSITION_RANGE, zero mutation
      final beforeJson = s.professional.nleDocument.canonicalJson;
      await t.enterText(find.byKey(const Key('inspector-slide-before')), '0');
      await t.enterText(find.byKey(const Key('inspector-slide-after')), '0');
      await _tapKey(t, 'inspector-slide-apply');
      expect(
        _textOf(t, 'inspector-slide-error'),
        contains('TRANSITION_RANGE'),
      );
      expect(s.professional.nleDocument.canonicalJson, beforeJson);

      // Valid before=3, after=9
      await t.enterText(find.byKey(const Key('inspector-slide-before')), '3');
      await t.enterText(find.byKey(const Key('inspector-slide-after')), '9');
      await _tapKey(t, 'inspector-slide-dir-right');
      await _tapKey(t, 'inspector-slide-apply');
      final p = _slides(s).single['parameters'] as Map;
      expect(
        doc.Q.fromJson(Map<String, dynamic>.from(p['before'])),
        doc.Q.of(3, 30),
      );
      expect(
        doc.Q.fromJson(Map<String, dynamic>.from(p['after'])),
        doc.Q.of(9, 30),
      );
    });

    testWidgets(
      'last clip has no right neighbour: TRANSITION_NOT_ADJACENT; remove missing -> NOT_FOUND',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-2');
        await _pumpInspector(t, s, '动效');

        await _tapKey(t, 'inspector-slide-apply');
        expect(
          _textOf(t, 'inspector-slide-error'),
          contains('TRANSITION_NOT_ADJACENT'),
        );
        expect(_slides(s), isEmpty);

        final rem = s.professional.removeInspectorSlideTransition('clip-0');
        expect(rem.ok, isFalse);
        expect(rem.code, 'NOT_FOUND');
      },
    );

    testWidgets('locked track refuses slide with FIELD_LOCKED', (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(_threeClips(lockedTrack: true));
      s.selectClip('clip-0');
      await _pumpInspector(t, s, '动效');
      final before = s.professional.nleDocument.canonicalJson;
      await _tapKey(t, 'inspector-slide-apply');
      expect(_textOf(t, 'inspector-slide-error'), contains('FIELD_LOCKED'));
      expect(s.professional.nleDocument.canonicalJson, before);
    });

    testWidgets(
      'mutual exclusion with push, dissolve, lumaWipe, speedCurve returns UNSUPPORTED_EDIT_TECHNIQUE',
      (t) async {
        Future<void> expectRefused(doc.ProjectDocument prepared, String label) async {
          final s = DesktopWorkbenchSession();
          addTearDown(s.dispose);
          s.professional.bindNleDocument(prepared);
          s.selectClip('clip-0');
          await _pumpInspector(t, s, '动效');
          final before = s.professional.nleDocument.canonicalJson;
          await _tapKey(t, 'inspector-slide-apply');
          expect(
            _textOf(t, 'inspector-slide-error'),
            contains('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: label,
          );
          expect(
            s.professional.nleDocument.canonicalJson,
            before,
            reason: label,
          );
          expect(_slides(s), isEmpty, reason: label);
        }

        // 1. push
        final withPush = doc.applyEdit(
          _threeClips(),
          doc.SetPushTransition(
            'clip-0',
            'clip-1',
            doc.Q.of(6, 30),
            doc.Q.of(6, 30),
          ),
          nextVersion: (_) => '2',
          newId: () => 'push-0',
        );
        await expectRefused(withPush, 'mutual exclusion with push');

        // 2. dissolve
        final withDissolve = doc.applyEdit(
          _threeClips(),
          doc.SetDissolve(
            'clip-0',
            'clip-1',
            doc.Q.of(6, 30),
            doc.Q.of(6, 30),
          ),
          nextVersion: (_) => '2',
          newId: () => 'dissolve-0',
        );
        await expectRefused(withDissolve, 'mutual exclusion with dissolve');

        // 3. lumaWipe
        final withLuma = doc.applyEdit(
          _threeClips(),
          doc.SetLumaWipe(
            'clip-0',
            'clip-1',
            doc.Q.of(6, 30),
            doc.Q.of(6, 30),
            softness: 0.2,
          ),
          nextVersion: (_) => '2',
          newId: () => 'luma-0',
        );
        await expectRefused(withLuma, 'mutual exclusion with lumaWipe');

        // 4. speedCurve
        final withCurve = doc.applyEdit(
          _threeClips(),
          doc.SetSpeedCurve('clip-0', [
            doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1)),
            doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
          ]),
          nextVersion: (_) => '2',
          newId: () => 'curve-0',
        );
        await expectRefused(withCurve, 'mutual exclusion with speedCurve');
      },
    );
  });

  group('Slice 1B: Desktop Shell fileLutCubeTextPicker passthrough', () {
    testWidgets(
      'StudioDesktopShellApp passes fileLutCubeTextPicker down to ProfessionalInspector',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        var pickerCalls = 0;
        String? nextCube;
        await _pumpDesktopShell(
          t,
          s,
          fileLutCubeTextPicker: () async {
            pickerCalls++;
            return nextCube;
          },
        );
        await _tapKey(t, 'pro-tab-调色');
        expect(find.byKey(const Key('inspector-file-lut-pick')), findsOneWidget);
        // When picker is injected, inline paste field is hidden
        expect(find.byKey(const Key('inspector-file-lut-text')), findsNothing);

        // Cancel (returns null) -> no-op
        await _tapKey(t, 'inspector-file-lut-pick');
        expect(pickerCalls, 1);
        expect(_fileLuts(s), isEmpty);

        // Supply valid .cube -> writes fileLut
        nextCube = _greenCube;
        await _tapKey(t, 'inspector-file-lut-pick');
        expect(pickerCalls, 2);
        expect(_fileLuts(s), hasLength(1));
        expect(
          _fileLuts(s).single['parameters']['cubeText'],
          contains('LUT_3D_SIZE 2'),
        );

        // Also verify 动效 tab exposes slide controls in Desktop Shell
        await _tapKey(t, 'pro-tab-动效');
        expect(find.byKey(const Key('inspector-slide-section')), findsOneWidget);
        expect(find.byKey(const Key('inspector-slide-apply')), findsOneWidget);
      },
    );

    testWidgets(
      'StudioDesktopShellApp with null fileLutCubeTextPicker keeps inline paste fallback',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        await _pumpDesktopShell(t, s);
        await _tapKey(t, 'pro-tab-调色');
        expect(find.byKey(const Key('inspector-file-lut-text')), findsOneWidget);

        await t.enterText(
          find.byKey(const Key('inspector-file-lut-text')),
          _greenCube,
        );
        await _tapKey(t, 'inspector-file-lut-pick');
        expect(_fileLuts(s), hasLength(1));
      },
    );
  });
}
