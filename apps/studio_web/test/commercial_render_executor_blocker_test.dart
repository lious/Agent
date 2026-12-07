import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// Phase 40 CST-W1: Web commercial-launch blocker evidence.
/// Does not implement a Web encode executor; proves the honest refuse path.
void main() {
  test('UnavailableRenderExecutor refuses local encode with RENDER_EXECUTOR_UNAVAILABLE', () async {
    const executor = UnavailableRenderExecutor();
    expect(executor.supportsLocalEncode, isFalse);
    expect(executor.capabilityNote, contains('Web'));

    final request = RenderExecutionRequest(
      jobId: 'cst-w1',
      preset: ExportPreset.h264,
      outputPath: 'memory://unused-web-output.mp4',
      inputs: const [
        RenderInputClip(
          path: 'memory://clip.mp4',
          timelineStartUs: 0,
          durationUs: 1000000,
        ),
      ],
      fingerprint: 'cst-w1-fingerprint',
      range: InterchangeRange.fromStartDuration(
        start: InterchangeTime.zero,
        duration: InterchangeTime.seconds(1),
      ),
    );

    await expectLater(
      executor.execute(request),
      throwsA(
        isA<RenderExecutionException>().having(
          (e) => e.code,
          'code',
          'RENDER_EXECUTOR_UNAVAILABLE',
        ),
      ),
    );
    await executor.cancel('cst-w1');
  });

  test('studio_web host entrypoint still wires UnavailableRenderExecutor', () {
    final mainFile = File('lib/main.dart');
    expect(mainFile.existsSync(), isTrue);
    final text = mainFile.readAsStringSync();
    expect(text, contains('UnavailableRenderExecutor()'));
    expect(text, isNot(contains('FfmpegRenderExecutor')));
  });
}
