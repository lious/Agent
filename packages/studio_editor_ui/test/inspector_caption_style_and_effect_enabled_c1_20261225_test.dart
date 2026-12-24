import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_caption_style_controls.dart';
import 'package:studio_editor_ui/inspector_effect_enabled_controls.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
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

doc.ProjectDocument _buildFixtureDocument({
  bool lockCaptionTrack = false,
  bool lockVideoTrack = false,
  bool includeCaption = true,
  bool includeEffect = true,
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
  final videoTrack = tracks.first as Map<String, dynamic>;
  if (includeCaption) {
    tracks.add({
      'id': 't-cap-1',
      'sequenceId': seq['id'],
      'name': 'Captions',
      'kind': 'caption',
      'order': tracks.length,
      'locked': lockCaptionTrack,
      'muted': false,
      'solo': false,
      'syncLock': true,
      'targeted': true,
      'busId': null,
      'items': <Object>[],
    });
    (raw['captions'] as List).add(
      doc.CaptionCue(
        'cap-1',
        doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
        '你好，剪映样式',
      ).toProjectJson('t-cap-1'),
    );
  }

  var built = doc.ProjectDocument.fromJson(raw);
  if (includeEffect) {
    final firstClip = (videoTrack['items'] as List).first as Map<String, dynamic>;
    final clipId = firstClip['id'] as String;
    var v = 2;
    built = doc.applyEdit(
      built,
      doc.SetClipMask(
        clipId,
        blobHash:
            'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
        blob: const {
          'hash':
              'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          'bytes': '256',
          'mime': 'image/png',
          'packagePath': 'assets/mask-a.png',
          'role': 'mask',
        },
      ),
      nextVersion: (_) => '${v++}',
      newId: () => 'fx-1',
    );
  }
  if (lockVideoTrack) {
    final lockedJson = built.toJson();
    final lockedSeq = (lockedJson['sequences'] as List).first as Map<String, dynamic>;
    ((lockedSeq['tracks'] as List).first as Map<String, dynamic>)['locked'] = true;
    built = doc.ProjectDocument.fromJson(lockedJson);
  }
  return built;
}

Widget _wrap(Widget child, {Size size = const Size(420, 900)}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SizedBox(width: size.width, height: size.height, child: child),
    ),
  );
}

void main() {
  testWidgets(
    'T1: InspectorCaptionStyleControls commits preset/fontSize/fontRef/toggle/remove via SetCaptionStyle & RemoveCaptionStyle with 1-step Undo/Redo and zero burn-in',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildFixtureDocument());

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动态字幕',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(InspectorCaptionStyleControls), findsOneWidget);
      expect(
        doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        ),
        isNull,
      );

      // Tap preset "黑描边黄字"
      final presetBtn = find.byKey(
        const Key('inspector-caption-style-preset-yellow_outline'),
      );
      await tester.ensureVisible(presetBtn);
      await tester.tap(presetBtn);
      await tester.pumpAndSettle();

      final styleAfterPreset = doc.readProjectCaptionStyle(
        session.professional.nleDocument.toJson(),
        'cap-1',
      );
      expect(styleAfterPreset, isNotNull);
      expect(styleAfterPreset!['enabled'], isTrue);
      final params = styleAfterPreset['parameters'] as Map<String, dynamic>;
      expect(params['textColor'], '#FFE047');
      expect(params['fontSize'], 48);

      // styleEffectId stays null (zero burn-in redline).
      final captionJson =
          (session.professional.nleDocument.toJson()['captions'] as List).single
              as Map<String, dynamic>;
      expect(captionJson['styleEffectId'], isNull);

      // 1-step Undo restores null style; 1-step Redo restores yellow outline.
      expect(session.canUndo, isTrue);
      session.undo();
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        ),
        isNull,
      );
      expect(session.canRedo, isTrue);
      session.redo();
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        ),
        isNotNull,
      );

      // Tap fontSize + stepper (48 -> 50)
      final incBtn = find.byKey(const Key('inspector-caption-style-fontsize-inc'));
      await tester.ensureVisible(incBtn);
      await tester.tap(incBtn);
      await tester.pumpAndSettle();
      expect(
        (doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        )!['parameters'] as Map)['fontSize'],
        50,
      );

      // Tap registered fontRef chip
      final fontChip = find.byKey(
        const Key('inspector-caption-style-font-font-noto'),
      );
      await tester.ensureVisible(fontChip);
      await tester.tap(fontChip);
      await tester.pumpAndSettle();
      expect(
        (doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        )!['parameters'] as Map)['fontRef'],
        'font-noto',
      );

      // Toggle style enabled -> false
      final toggleBtn = find.byKey(
        const Key('inspector-caption-style-toggle-enabled'),
      );
      await tester.ensureVisible(toggleBtn);
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        )!['enabled'],
        isFalse,
      );

      // RemoveCaptionStyle -> restores default (null) and 1-step Undo brings it back
      final removeBtn = find.byKey(const Key('inspector-caption-style-remove'));
      await tester.ensureVisible(removeBtn);
      await tester.tap(removeBtn);
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        ),
        isNull,
      );
      session.undo();
      await tester.pumpAndSettle();
      expect(
        doc.readProjectCaptionStyle(
          session.professional.nleDocument.toJson(),
          'cap-1',
        ),
        isNotNull,
      );
    },
  );

  testWidgets(
    'T2: Locked caption track refuses SetCaptionStyle inline with FIELD_LOCKED and zero document mutation',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(
        _buildFixtureDocument(lockCaptionTrack: true),
      );
      final beforeCanonical = session.professional.nleDocument.canonicalJson;

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动态字幕',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('inspector-caption-style-locked-banner')),
        findsOneWidget,
      );

      final presetBtn = find.byKey(
        const Key('inspector-caption-style-preset-clean_white'),
      );
      await tester.ensureVisible(presetBtn);
      await tester.tap(presetBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('inspector-caption-style-outcome')),
        findsOneWidget,
      );
      expect(find.textContaining('FIELD_LOCKED'), findsWidgets);
      expect(session.professional.nleDocument.canonicalJson, beforeCanonical);
    },
  );

  testWidgets(
    'T3: InspectorEffectEnabledControls toggles SetEffectEnabled with 1-step Undo/Redo',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildFixtureDocument());

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动效',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(InspectorEffectEnabledControls), findsOneWidget);
      bool currentEnabled() {
        final effects =
            session.professional.nleDocument.toJson()['effects'] as List;
        final fx = effects.firstWhere((e) => (e as Map)['id'] == 'fx-1') as Map;
        return fx['enabled'] as bool;
      }

      expect(currentEnabled(), isTrue);

      final toggleBtn = find.byKey(const Key('inspector-effect-toggle-fx-1'));
      await tester.ensureVisible(toggleBtn);
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(currentEnabled(), isFalse);

      // 1-step Undo restores enabled=true; Redo restores enabled=false.
      session.undo();
      await tester.pumpAndSettle();
      expect(currentEnabled(), isTrue);

      session.redo();
      await tester.pumpAndSettle();
      expect(currentEnabled(), isFalse);

      // Tap again re-enables -> true.
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();
      expect(currentEnabled(), isTrue);
    },
  );

  testWidgets(
    'T4: Locked effect owner track refuses SetEffectEnabled inline with FIELD_LOCKED and zero mutation',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(
        _buildFixtureDocument(lockVideoTrack: true),
      );
      final beforeCanonical = session.professional.nleDocument.canonicalJson;

      await tester.pumpWidget(
        _wrap(
          ProfessionalInspector(
            controller: session.professional,
            tab: '动效',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final toggleBtn = find.byKey(const Key('inspector-effect-toggle-fx-1'));
      await tester.ensureVisible(toggleBtn);
      await tester.tap(toggleBtn);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('inspector-effect-enabled-outcome')),
        findsOneWidget,
      );
      expect(find.textContaining('FIELD_LOCKED'), findsWidgets);
      expect(session.professional.nleDocument.canonicalJson, beforeCanonical);
    },
  );

  testWidgets(
    'T5: >=48x48dp touch targets and zero overflow at 390x844 and 1280x800',
    (tester) async {
      final session = DesktopWorkbenchSession();
      session.professional.bindNleDocument(_buildFixtureDocument());

      for (final viewport in [const Size(390, 844), const Size(1280, 800)]) {
        await tester.binding.setSurfaceSize(viewport);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _wrap(
            SingleChildScrollView(
              child: InspectorCaptionStyleControls(
                controller: session.professional,
              ),
            ),
            size: viewport,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        for (final keyName in [
          'inspector-caption-style-preset-clean_white',
          'inspector-caption-style-fontsize-dec',
          'inspector-caption-style-fontsize-inc',
          'inspector-caption-style-toggle-enabled',
          'inspector-caption-style-remove',
        ]) {
          final size = tester.getSize(find.byKey(Key(keyName)));
          expect(size.width, greaterThanOrEqualTo(48.0), reason: '$keyName width');
          expect(
            size.height,
            greaterThanOrEqualTo(48.0),
            reason: '$keyName height',
          );
        }

        await tester.pumpWidget(
          _wrap(
            SingleChildScrollView(
              child: InspectorEffectEnabledControls(
                controller: session.professional,
              ),
            ),
            size: viewport,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final toggleSize = tester.getSize(
          find.byKey(const Key('inspector-effect-toggle-fx-1')),
        );
        expect(toggleSize.width, greaterThanOrEqualTo(48.0));
        expect(toggleSize.height, greaterThanOrEqualTo(48.0));
      }
    },
  );

  test('T6: Static Web-safe and design-token redline guard', () {
    for (final path in [
      'lib/inspector_caption_style_controls.dart',
      'lib/inspector_effect_enabled_controls.dart',
    ]) {
      final source = File(path).readAsStringSync();
      expect(source, isNot(contains("import 'dart:io'")), reason: path);
      expect(
        source,
        isNot(contains('package:flutter/material.dart')),
        reason: path,
      );
      expect(source, isNot(contains('package:studio_sdk/')), reason: path);
      expect(source, isNot(contains('showDialog')), reason: path);
      expect(source, isNot(contains('showModalBottomSheet')), reason: path);
      expect(
        RegExp(r'Color\(\s*0x[0-9A-Fa-f]+').hasMatch(source),
        isFalse,
        reason: 'No hardcoded Color(0x...) in $path',
      );
    }
  });
}
