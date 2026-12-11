import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import '../support/fake_program_yuv420.dart';

/// Design 4.6: pinned finisher bake is not applied by S1 or program-PCM.
/// Export must fail honestly instead of dropping the planned bake.
final class _CountingExecutor implements RenderJobExecutor {
  int executeCount = 0;

  @override
  String get capabilityNote => 'test local encode ok';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    executeCount++;
    throw StateError('finisher bake must not fall back to trim/concat');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

S1ProgramCompositor _boundCompositor() {
  return S1ProgramCompositor(
    canvasWidth: 32,
    canvasHeight: 18,
    nativeFrameSource: (input) {
      return ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: input.deliveryFrameIndex,
          effectEvaluationId: 'bake-${input.deliveryFrameIndex}',
        ),
        width: 32,
        height: 18,
        rgba: Uint8List(32 * 18 * 4),
      );
    },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
}

void main() {
  test('pinned finisher bake fails honestly on bound S1 video export', () async {
    final root = Directory.systemTemp.createTempSync('finisher-bake-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final executor = _CountingExecutor();
    session.professional.renderOutputDirectory = root.path;
    session.professional.renderExecutor = executor;
    session.professional.programCompositor = _boundCompositor();

    session.professional.planFinisherBake();
    expect(session.professional.finisherBakeVideoFilterGraph, isNotEmpty);

    final id = session.professional.enqueue(ExportPreset.h264);
    final pinned =
        session.professional.queue.job(id)!.pinnedParameters['finisherBakeVideo'];
    expect(pinned, isNotEmpty);

    await session.professional.runQueuedJob(id);

    final job = session.professional.queue.job(id)!;
    expect(job.status, RenderJobStatus.failed);
    expect(job.errorMessage, contains('成片精修烘焙'));
    expect(job.errorMessage, contains('都不施加这套 bake'));
    expect(executor.executeCount, 0);
    expect(session.professional.jobResults[id], isNull);
  });

  test('empty finisher bake does not use the bake refusal', () async {
    final root = Directory.systemTemp.createTempSync('finisher-bake-empty-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.professional.renderOutputDirectory = root.path;
    session.professional.renderExecutor = _CountingExecutor();
    expect(session.professional.finisherBakeVideoFilterGraph, isEmpty);
    expect(session.professional.finisherBakeAudioFilterGraph, isEmpty);

    final id = session.professional.enqueue(ExportPreset.h264);
    await session.professional.runQueuedJob(id);
    final job = session.professional.queue.job(id)!;
    expect(job.errorMessage ?? '', isNot(contains('成片精修烘焙')));
  });
}
