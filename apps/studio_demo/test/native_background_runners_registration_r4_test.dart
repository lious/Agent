import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/main.dart' as demo_main;
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

void main() {
  test('R4 §3.1 & §4: native host registers real BackgroundTaskRunners for all 6 required kinds and creates single-permit scheduler-managed media ports', () async {
    final root = await Directory.systemTemp.createTemp('studio-demo-r4-runners-');
    addTearDown(() => root.delete(recursive: true));

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);

    final ports = demo_main.createNativeSchedulerManagedMediaPorts(
      dataRoot: root.path,
    );
    expect(ports.filmstripExtractor.managedByScheduler, isTrue);
    expect(ports.waveformExtractor.managedByScheduler, isTrue);
    expect(
      identical(ports.waveformExtractor.scheduler, session.backgroundScheduler),
      isFalse,
    );

    demo_main.registerNativeBackgroundRunners(
      session: session,
      dataRoot: root.path,
      filmstripExtractor: ports.filmstripExtractor,
      waveformExtractor: ports.waveformExtractor,
    );

    final coord = session.professional.backgroundCoordinator;
    for (final kind in const [
      BackgroundTaskKind.sourceProbe,
      BackgroundTaskKind.filmstrip,
      BackgroundTaskKind.waveform,
      BackgroundTaskKind.highResProxy,
      BackgroundTaskKind.smartPreRender,
      BackgroundTaskKind.captionDelivery,
    ]) {
      expect(
        coord.hasRunnerFor(kind),
        isTrue,
        reason: 'Expected native host to register real runner for ${kind.name}',
      );
    }
  });

  test('R4 §3.1: coordinator-run captionDelivery runner executes sidecar export once without enqueuing a duplicate nested job', () async {
    final root = await Directory.systemTemp.createTemp('studio-demo-r4-caption-');
    addTearDown(() => root.delete(recursive: true));

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);

    final ports = demo_main.createNativeSchedulerManagedMediaPorts(
      dataRoot: root.path,
    );
    demo_main.registerNativeBackgroundRunners(
      session: session,
      dataRoot: root.path,
      filmstripExtractor: ports.filmstripExtractor,
      waveformExtractor: ports.waveformExtractor,
    );

    expect(session.captionBurnExecutionWired, isFalse);
    expect(session.professional.subtitleExport, isNull);

    session.ensureBackgroundSchedulerReady();
    final coord = session.professional.backgroundCoordinator;
    final enqueued = coord.enqueue(
      BackgroundMediaJobRequest(
        fingerprint: 'caption-delivery:vtt:coordinator-direct-test',
        priority: MediaJobPriority.playheadDirtyPrerender,
        kind: BackgroundTaskKind.captionDelivery,
        userInitiated: true,
        estimatedBytes: 64 * 1024,
        createdAt: DateTime.now().toUtc(),
        metadata: const {'format': 'vtt'},
      ),
    );

    await coord.waitForIdle().timeout(const Duration(seconds: 5));

    final captionJobs = session.backgroundScheduler
        .snapshot()
        .jobs
        .where((j) => j.kind == BackgroundTaskKind.captionDelivery)
        .toList();
    expect(
      captionJobs,
      hasLength(1),
      reason: 'Coordinator-run captionDelivery must not enqueue a duplicate nested captionDelivery job',
    );
    expect(captionJobs.single.jobId, enqueued.job.jobId);
    expect(captionJobs.single.status, BackgroundMediaJobStatus.completed);
    expect(session.professional.subtitleExport, isNotNull);
    expect(session.professional.subtitleExportKind, 'vtt');
    expect(session.captionBurnExecutionWired, isFalse);
  });
}
