import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_sdk/studio_sdk.dart';

void main() {
  testWidgets(
    'NLE Caption editor exports animated ASS sidecar with warnings & Chinese summary while keeping static Export ASS intact',
    (tester) async {
      final dir = Directory.systemTemp.createTempSync('caption-anim-ass-ui-');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata'},
        ),
        databasePath: '${dir.path}/db',
        tenantId: 'local',
        workspaceId: 'anim-ass-ui',
      );
      addTearDown(() async {
        w.close();
        dir.deleteSync(recursive: true);
        await tester.binding.setSurfaceSize(null);
      });
      await tester.binding.setSurfaceSize(const Size(1100, 2400));
      await tester.pumpWidget(FoundationApp(workspace: w));
      await tester.tap(find.byKey(const Key('caption-panel')));
      await tester.pumpAndSettle();

      Future<void> enter(String key, String value) async {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.enterText(find.byKey(Key(key)), value);
      }

      Future<void> tap(String key) async {
        await tester.ensureVisible(find.byKey(Key(key)));
        await tester.tap(find.byKey(Key(key)));
        await tester.pumpAndSettle();
      }

      await enter('caption-text', '你好🙂 שלום\nline');
      await enter('caption-start', '100');
      await enter('caption-duration', '1200');
      await tap('caption-add');

      final captionId =
          ((w.current.toJson()['captions'] as List).single
                  as Map<String, dynamic>)['id']
              as String;
      w.setCaptionMotion(
        captionId: captionId,
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 300),
          exit: CaptionMotionExit(preset: 'fadeOut', durationMs: 300),
          loop: CaptionMotionLoop(preset: 'sway', cycleMs: 1000, amplitudePermille: 100),
        ),
        expectedRevision: w.current.revision,
      );

      final output = File('${dir.path}/animated.ass');
      await enter('caption-path', output.path);
      // Policy-less export is refused.
      await tap('caption-export-animated-ass');
      expect(find.byKey(const Key('error')), findsOneWidget);
      expect(find.text('ASS_EXPORT_FONT_POLICY_REQUIRED'), findsOneWidget);
      expect(output.existsSync(), isFalse);

      await enter('caption-ass-font', 'MissingLicensedFont');
      await enter('caption-ass-fallback', 'StudioTestNoto');
      await enter('caption-ass-available', 'StudioTestNoto');
      await enter('caption-ass-play-res', '1920x1080');
      await tap('caption-export-animated-ass');

      expect(find.byKey(const Key('error')), findsNothing);
      expect(output.existsSync(), isTrue);
      final text = output.readAsStringSync();
      expect(text, contains(r'{\fad(300,300)}你好🙂 שלום\Nline'));

      await tester.ensureVisible(
        find.byKey(const Key('caption-export-status')),
      );
      final status = tester
          .widget<Text>(find.byKey(const Key('caption-export-status')))
          .data!;
      expect(status, contains('Animated ASS sidecar exported from revision'));
      expect(status, contains('$kAssMotionDegradedPrefix$captionId:sway'));
      expect(
        status,
        contains('ASS_FONT_SUBSTITUTED:MissingLicensedFont->StudioTestNoto'),
      );
      expect(status, contains('无法在 ASS 边车无损表达，已降级'));
      expect(status, contains('字体回退替换'));

      // Static Export ASS button still produces static ASS without override tags.
      final staticOut = File('${dir.path}/static.ass');
      await enter('caption-path', staticOut.path);
      await tap('caption-export-ass');
      expect(staticOut.existsSync(), isTrue);
      expect(staticOut.readAsStringSync(), isNot(contains(r'\fad(')));
    },
  );
}
