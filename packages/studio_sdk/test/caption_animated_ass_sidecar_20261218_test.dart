import 'dart:io';

import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

void main() {
  test(
    'StudioWorkspace.writeAnimatedAssSidecar writes animated ASS atomically, enforces fontPolicy, surfaces degradation warnings, and leaves static writeCaptionSidecar unchanged',
    () {
      final dir = Directory.systemTemp.createTempSync('sdk-animated-ass-');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata'},
        ),
        databasePath: '${dir.path}/db',
        tenantId: 'local',
        workspaceId: 'anim-ass-sdk',
      );
      addTearDown(() {
        w.close();
        dir.deleteSync(recursive: true);
      });

      w.openDemo();
      final cue = CaptionCue(
        'cap-1',
        TimeRange(Q.of(1, 1), Q.of(2, 1)),
        '你好🙂\nline2',
      );
      w.edit(
        SetCaptions(CaptionStore([cue])),
        expectedRevision: w.current.revision,
      );
      w.setCaptionMotion(
        captionId: 'cap-1',
        spec: CaptionMotionSpec(
          enter: CaptionMotionEnter(
            preset: 'fadeIn',
            durationMs: 1500,
          ),
          exit: CaptionMotionExit(
            preset: 'fadeOut',
            durationMs: 1500,
          ),
          loop: CaptionMotionLoop(preset: 'sway', cycleMs: 1000, amplitudePermille: 100),
        ),
        expectedRevision: w.current.revision,
      );

      final outAnimated = File('${dir.path}/animated.ass');
      expect(
        () => w.writeAnimatedAssSidecar(outAnimated, fontPolicy: null),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'ASS_EXPORT_FONT_POLICY_REQUIRED',
          ),
        ),
      );
      expect(outAnimated.existsSync(), isFalse);

      final policy = AssFontLayoutPolicy(
        requestedFontFamily: 'MissingLicensedFont',
        fallbackFontFamilies: const ['StudioTestNoto'],
        availableFontFamilies: const {'StudioTestNoto'},
        playResX: 1920,
        playResY: 1080,
      );
      final written = w.writeAnimatedAssSidecar(
        outAnimated,
        fontPolicy: policy,
      );
      expect(outAnimated.existsSync(), isTrue);
      final content = outAnimated.readAsStringSync();
      expect(content, contains(r'{\fad(1000,1000)}你好🙂\Nline2'));
      expect(written.warnings, contains('captionMotionDurationScaled'));
      expect(
        written.warnings,
        contains('${kAssMotionDegradedPrefix}cap-1:sway'),
      );
      expect(
        written.warnings,
        contains('ASS_FONT_SUBSTITUTED:MissingLicensedFont->StudioTestNoto'),
      );

      // Static writeCaptionSidecar remains untouched (no motion override tags).
      final outStatic = File('${dir.path}/static.ass');
      final staticWritten = w.writeCaptionSidecar(
        outStatic,
        CaptionFormat.ass,
        fontPolicy: policy,
      );
      final staticText = outStatic.readAsStringSync();
      expect(staticText, isNot(contains(r'\fad(')));
      expect(staticWritten.warnings, isNot(contains('captionMotionDurationScaled')));
    },
  );
}
