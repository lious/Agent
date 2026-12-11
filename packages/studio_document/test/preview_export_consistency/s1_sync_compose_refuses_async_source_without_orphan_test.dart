import 'dart:async';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

void main() {
  test(
    'sync compose refuses async native source without orphan unhandled error',
    () async {
      var bodyEntered = 0;
      final errors = <Object>[];
      await runZonedGuarded(() async {
        final compositor = S1ProgramCompositor(
          canvasWidth: 2,
          canvasHeight: 2,
          nativeFrameSource: (input) async {
            bodyEntered++;
            await Future<void>.delayed(Duration.zero);
            throw StateError('orphan-async-body');
          },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
        final input = ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        );
        expect(
          () => compositor.compose(input),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'S1_USE_COMPOSE_ASYNC',
            ),
          ),
        );
        // Allow any scheduled microtask/future from a mistaken invoke to run.
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }, (e, _) => errors.add(e));

      expect(
        errors,
        isEmpty,
        reason: 'sync compose must not leave an unhandled async error '
            'after refusing with S1_USE_COMPOSE_ASYNC',
      );
      // Prefer not invoking the async body at all; if invoked, errors must
      // still be swallowed so tearDown cannot race a closed workspace.
      expect(bodyEntered, anyOf(0, 1));
    },
  );
}
