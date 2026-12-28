import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  test('builtins cover H.264, ProRes, WebM, and audio-only', () {
    expect(ExportPreset.builtins.map((p) => p.id), [
      ExportPresetId.h264,
      ExportPresetId.prores,
      ExportPresetId.webm,
      ExportPresetId.audioOnly,
    ]);
    expect(ExportPreset.h264.videoCodec, 'h264');
    expect(ExportPreset.h264.container, 'mp4');
    expect(ExportPreset.prores.videoCodec, 'prores');
    expect(ExportPreset.webm.videoCodec, 'vp9');
    expect(ExportPreset.audioOnly.isAudioOnly, isTrue);
    expect(ExportPreset.audioOnly.videoCodec, isNull);
    expect(ExportPreset.byId(ExportPresetId.prores), ExportPreset.prores);
  });

  test('enqueue sorts by priority then FIFO and notifies listeners', () {
    final queue = RenderQueueManager();
    final events = <String>[];
    queue.addListener((job) => events.add('${job.id}:${job.status.name}'));
    final low = queue.enqueue(
      id: 'low',
      timelineId: 't',
      outputName: 'low.mp4',
      preset: ExportPreset.h264,
      priority: RenderPriority.low,
    );
    final urgent = queue.enqueue(
      id: 'urgent',
      timelineId: 't',
      outputName: 'urgent.mov',
      preset: ExportPreset.prores,
      priority: RenderPriority.urgent,
    );
    final normalA = queue.enqueue(
      timelineId: 't',
      outputName: 'a.webm',
      preset: ExportPreset.webm,
    );
    final normalB = queue.enqueue(
      timelineId: 't',
      outputName: 'b.m4a',
      preset: ExportPreset.audioOnly,
      revision: 'rev-1',
      pinnedParameters: const {'width': '1920', 'height': '1080'},
    );
    expect(queue.jobs.map((job) => job.id), [urgent, normalA, normalB, low]);
    expect(queue.job(normalB)!.revision, 'rev-1');
    expect(queue.job(normalB)!.pinnedParameters['width'], '1920');
    expect(events, [
      'low:queued',
      'urgent:queued',
      '$normalA:queued',
      '$normalB:queued',
    ]);
  });

  test('sequential start, progress clamp, complete, and single runner', () {
    final queue = RenderQueueManager();
    queue.enqueue(
      id: 'a',
      timelineId: 't',
      outputName: 'a.mp4',
      preset: ExportPreset.h264,
      priority: RenderPriority.high,
    );
    queue.enqueue(
      id: 'b',
      timelineId: 't',
      outputName: 'b.mp4',
      preset: ExportPreset.h264,
    );
    final started = queue.startNext()!;
    expect(started.id, 'a');
    expect(started.status, RenderJobStatus.running);
    expect(started.attemptCount, 1);
    expect(queue.peekNext(), isNull);
    expect(queue.startNext(), isNull);
    queue.updateProgress('a', 1.5);
    expect(queue.job('a')!.progress, 1.0);
    queue.updateProgress('a', -0.2);
    expect(queue.job('a')!.progress, 0.0);
    queue.updateProgress('a', 0.4);
    expect(queue.job('a')!.progress, 0.4);
    expect(() => queue.updateProgress('a', double.nan), throwsArgumentError);
    queue.complete('a');
    expect(queue.job('a')!.status, RenderJobStatus.completed);
    expect(queue.job('a')!.progress, 1.0);
    expect(queue.startNext()!.id, 'b');
  });

  test('pause, resume, cancel, fail, and retry honor the state machine', () {
    final queue = RenderQueueManager(defaultMaxAttempts: 2);
    queue.enqueue(
      id: 'held',
      timelineId: 't',
      outputName: 'held.mp4',
      preset: ExportPreset.h264,
    );
    queue.enqueue(
      id: 'run',
      timelineId: 't',
      outputName: 'run.mp4',
      preset: ExportPreset.webm,
      priority: RenderPriority.high,
    );
    queue.pause('held');
    expect(queue.startNext()!.id, 'run');
    queue.pause('run');
    expect(queue.job('run')!.status, RenderJobStatus.paused);
    expect(queue.peekNext(), isNull);
    queue.resume('run');
    queue.resume('held');
    expect(queue.startNext()!.id, 'run');
    queue.fail('run', 'disk full');
    expect(queue.job('run')!.errorMessage, 'disk full');
    expect(queue.job('run')!.canRetry, isTrue);
    queue.retry('run');
    expect(queue.job('run')!.status, RenderJobStatus.queued);
    expect(queue.job('run')!.errorMessage, isNull);
    queue.startNext();
    queue.fail('run', 'again');
    expect(queue.job('run')!.canRetry, isFalse);
    expect(() => queue.retry('run'), throwsStateError);
    queue.cancel('held');
    expect(queue.job('held')!.status, RenderJobStatus.cancelled);
    expect(() => queue.cancel('held'), throwsStateError);
    expect(() => queue.pause('held'), throwsStateError);
    expect(() => queue.complete('run'), throwsStateError);
  });

  test('duplicate ids and illegal transitions are rejected', () {
    final queue = RenderQueueManager();
    queue.enqueue(
      id: 'x',
      timelineId: 't',
      outputName: 'x.mp4',
      preset: ExportPreset.h264,
    );
    expect(
      () => queue.enqueue(
        id: 'x',
        timelineId: 't',
        outputName: 'y.mp4',
        preset: ExportPreset.h264,
      ),
      throwsStateError,
    );
    expect(
      () => queue.enqueue(
        timelineId: 't',
        outputName: 'z.mp4',
        preset: ExportPreset.h264,
        maxAttempts: 0,
      ),
      throwsArgumentError,
    );
    expect(queue.job('missing'), isNull);
    expect(() => queue.cancel('missing'), throwsStateError);
    queue.startNext();
    queue.complete('x');
    expect(() => queue.cancel('x'), throwsStateError);
  });

  test('T1: clear() empties jobs and resets ids without emitting or dropping listeners', () {
    final queue = RenderQueueManager();
    final events = <String>[];
    queue.addListener((job) => events.add('${job.id}:${job.status.name}'));

    final firstId = queue.enqueue(
      timelineId: 'tl-a',
      outputName: 'a1.mp4',
      preset: ExportPreset.h264,
    );
    final secondId = queue.enqueue(
      timelineId: 'tl-a',
      outputName: 'a2.mp4',
      preset: ExportPreset.h264,
    );
    expect(firstId, 'rq-1');
    expect(secondId, 'rq-2');

    queue.startNext();
    queue.updateProgress('rq-1', 0.5);
    final countBeforeClear = events.length;
    expect(countBeforeClear, greaterThan(0));

    queue.clear();

    expect(queue.jobs, isEmpty);
    expect(queue.peekNext(), isNull);
    expect(queue.job('rq-1'), isNull);
    expect(queue.job('rq-2'), isNull);
    // Must not emit during clear()
    expect(events.length, countBeforeClear);

    // Existing listener must remain subscribed and new ids restart from rq-1
    final freshId = queue.enqueue(
      timelineId: 'tl-b',
      outputName: 'b1.mp4',
      preset: ExportPreset.h264,
    );
    expect(freshId, 'rq-1');
    expect(queue.jobs.length, 1);
    expect(events.length, countBeforeClear + 1);
    expect(events.last, 'rq-1:queued');
  });
}
