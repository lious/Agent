import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

final _fixed = DateTime.utc(2026, 12, 31, 2);
const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

MediaBinEntry _media(String id, {String hash = _hashA}) => MediaBinEntry(
  name: '$id.mp4',
  type: MediaBinType.video,
  source: MediaCacheSource(
    assetId: id,
    uri: '/media/$id-$hash.mp4',
    sourceHash: hash,
    durationUs: 4000000,
    sampleRate: 48000,
    channels: 2,
  ),
);

final class _FakeQuota implements MediaCacheQuotaPort {
  bool manual = false;
  Object? error;
  int enforceCalls = 0;
  int clearCalls = 0;
  int active = 0;
  int maxActive = 0;
  Set<String> hashes = {};
  final List<Set<String>> hashesAtCleanup = [];
  final List<Completer<void>> pending = [];

  MediaCacheUsage current = const MediaCacheUsage(
    framesBytes: 100,
    peaksBytes: 20,
    proxiesBytes: 30,
    quotaBytes: 256 * 1024 * 1024,
    pinnedCount: 1,
  );

  int get calls => enforceCalls + clearCalls;

  @override
  int get quotaBytes => current.quotaBytes;

  @override
  Future<MediaCacheUsage> usage() async => current;

  @override
  Future<void> setQuotaBytes(int bytes) async {}

  @override
  void setProjectSourceHashes(Iterable<String> values) {
    hashes = values.toSet();
  }

  @override
  Future<MediaCacheCleanupResult> enforceQuota() {
    enforceCalls++;
    return _clean(false);
  }

  @override
  Future<MediaCacheCleanupResult> clearUnpinned() {
    clearCalls++;
    return _clean(true);
  }

  Future<MediaCacheCleanupResult> _clean(bool clear) async {
    hashesAtCleanup.add(Set<String>.of(hashes));
    active++;
    if (active > maxActive) maxActive = active;
    try {
      if (manual) {
        final gate = Completer<void>();
        pending.add(gate);
        await gate.future;
      }
      final failure = error;
      if (failure != null) throw failure;
      current = MediaCacheUsage(
        framesBytes: clear ? 2 : 10,
        peaksBytes: clear ? 3 : 4,
        proxiesBytes: 0,
        quotaBytes: quotaBytes,
        pinnedCount: hashes.length,
      );
      return MediaCacheCleanupResult(
        usage: current,
        removedBytes: 100,
        blockedByPins: clear,
        message: clear ? '已清空非 pin 缓存，保留被 pin 的缓存' : 'LRU 清理完成',
      );
    } finally {
      active--;
    }
  }

  void release() {
    for (final gate in pending) {
      if (!gate.isCompleted) gate.complete();
    }
    pending.clear();
  }
}

DesktopWorkbenchSession _session(String draft, _FakeQuota quota) {
  final s = DesktopWorkbenchSession()..bindDraft(draftId: draft);
  s.backgroundSchedulerClock = () => _fixed;
  addTearDown(() {
    quota.release();
    s.dispose();
  });
  return s;
}

Future<void> _flush(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.microtask(() {});
    await tester.pump();
  }
}

Future<void> _mount(
  WidgetTester tester,
  DesktopWorkbenchSession session,
  _FakeQuota quota, {
  bool expand = true,
}) async {
  tester.view.physicalSize = const Size(1280, 960);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MediaBinPanel(session: session, mediaCacheQuota: quota),
      ),
    ),
  );
  await _flush(tester);
  if (expand) await _tap(tester, 'media-cache-toggle');
}

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _flush(tester);
}

String _text(WidgetTester tester, String key) {
  final finder = find.byKey(Key(key));
  if (finder.evaluate().isEmpty) return '';
  return tester.widget<Text>(finder).data ?? '';
}

void _expectEnabled(WidgetTester tester, bool enabled) {
  for (final key in ['media-cache-lru', 'media-cache-clear']) {
    final button = tester.widget<TextButton>(find.byKey(Key(key)));
    expect(button.onPressed, enabled ? isNotNull : isNull, reason: key);
  }
}

List<BackgroundMediaJob> _jobs(DesktopWorkbenchSession s) => [
  for (final j in s.backgroundScheduler.snapshot().jobs)
    if (j.metadata['scope'] == 'media_cache') j,
]..sort((a, b) => a.enqueuedSeq.compareTo(b.enqueuedSeq));

BackgroundMediaJob _job(DesktopWorkbenchSession s, String id) =>
    s.backgroundScheduler.job(id)!;

int _blockerSeq = 0;
Future<Completer<void>> _holdLock(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  String lock = 'media-cache:write',
  BackgroundTaskKind kind = BackgroundTaskKind.exportRender,
}) async {
  s.ensureBackgroundSchedulerReady();
  final gate = Completer<void>();
  String? id;
  unawaited(
    s.professional.backgroundCoordinator.runScheduled<void>(
      BackgroundMediaJobRequest(
        fingerprint: 'test-cache-blocker-${++_blockerSeq}',
        priority: MediaJobPriority.playheadDirtyPrerender,
        kind: kind,
        userInitiated: true,
        writeLocks: {lock},
        // User exports outrank cleanup; an empty resource set isolates the
        // write lock being tested.
        requiredResources: kind == BackgroundTaskKind.exportRender
            ? const <TaskResourceSlot>{}
            : null,
        estimatedBytes: 0,
        createdAt: _fixed,
      ),
      (context) => gate.future,
      onJobEnqueued: (value) => id = value,
    ).catchError((Object error) {
      // The blocker itself may be canceled by a project switch.
      if (error is! ScheduledTaskCanceledException) throw error;
    }),
  );
  await _flush(tester);
  expect(_job(s, id!).status, BackgroundMediaJobStatus.running);
  return gate;
}

void _expectCanceled(DesktopWorkbenchSession s, String id) {
  final job = s.backgroundScheduler.job(id);
  expect(
    job == null || job.status == BackgroundMediaJobStatus.canceled,
    isTrue,
  );
}

void main() {
  setUp(MediaCacheDirectoryRegistry.reset);

  testWidgets(
    'T1: LRU cleanup is scheduled with effective locks and updates UI',
    (tester) async {
      final quota = _FakeQuota()..manual = true;
      final s = _session('draft-cache-t1', quota);
      s.putMedia(_media('m1'));
      s.putMedia(_media('m2'));
      s.undo();
      await _mount(tester, s, quota);
      expect(s.backgroundScheduler.signals, isNull);

      final undo = s.undoDepth;
      final redo = s.redoDepth;
      final changes = <ProjectChangeInput>[];
      s.addProjectChangeListener(changes.add);

      await _tap(tester, 'media-cache-lru');
      final job = _jobs(s).single;
      expect(job.kind, BackgroundTaskKind.projectArchive);
      expect(job.userInitiated, isTrue);
      expect(job.writeLocks, {'archive:write', 'media-cache:write'});
      expect(job.requiredResources, {TaskResourceSlot.diskIo});
      expect(job.projectId, 'draft-cache-t1');
      expect(job.generation, s.projectGeneration);
      expect(job.estimatedBytes, 150);
      expect(job.metadata['operation'], 'enforce_quota_lru');
      expect(job.metadata['titleZh'], '按配额清理 LRU 媒体缓存');
      expect(job.metadata['pinnedSourceCount'], s.media.length.toString());
      expect(
        job.fingerprint,
        'media-cache-cleanup:enforce_quota_lru:${_fixed.microsecondsSinceEpoch}:1',
      );
      expect(job.status, BackgroundMediaJobStatus.running);
      expect(job.progressIndeterminate, isTrue);
      expect(_text(tester, 'media-cache-message'), '按配额清理 LRU 中…');
      _expectEnabled(tester, false);

      quota.release();
      await _flush(tester);
      expect(quota.enforceCalls, 1);
      expect(quota.clearCalls, 0);
      expect(_job(s, job.jobId).status, BackgroundMediaJobStatus.completed);
      expect(_job(s, job.jobId).progress, 1.0);
      expect(
        _text(tester, 'media-cache-usage'),
        'frames 10 B · peaks 4 B · proxies 0 B',
      );
      expect(_text(tester, 'media-cache-message'), 'LRU 清理完成');
      _expectEnabled(tester, true);
      expect(s.undoDepth, undo);
      expect(s.redoDepth, redo);
      expect(changes, isEmpty);
    },
  );

  testWidgets(
    'T2: clear unpinned refreshes source hashes and shows pin result',
    (tester) async {
      final quota = _FakeQuota()..manual = true;
      final s = _session('draft-cache-t2', quota);
      s.putMedia(_media('m1'));
      await _mount(tester, s, quota);
      quota.hashes = {'stale-hash'};

      await _tap(tester, 'media-cache-clear');
      final job = _jobs(s).single;
      expect(job.kind, BackgroundTaskKind.projectArchive);
      expect(job.metadata['operation'], 'clear_unpinned');
      expect(job.metadata['titleZh'], '清空非 pin 媒体缓存');
      expect(job.writeLocks, {'archive:write', 'media-cache:write'});
      expect(_text(tester, 'media-cache-message'), '清空非 pin 缓存中…');
      expect(quota.hashesAtCleanup, [
        s.media.map((e) => e.source.sourceHash).toSet(),
      ]);

      quota.release();
      await _flush(tester);
      expect(quota.clearCalls, 1);
      expect(quota.enforceCalls, 0);
      expect(_job(s, job.jobId).status, BackgroundMediaJobStatus.completed);
      expect(_text(tester, 'media-cache-message'), '已清空非 pin 缓存，保留被 pin 的缓存');
      expect(
        _text(tester, 'media-cache-usage'),
        'frames 2 B · peaks 3 B · proxies 0 B',
      );
      _expectEnabled(tester, true);
    },
  );

  testWidgets(
    'T3: reentry guard, media-cache lock, and preemption never duplicate cleanup',
    (tester) async {
      final quota = _FakeQuota()..manual = true;
      final s = _session('draft-cache-t3', quota);
      await _mount(tester, s, quota);

      final blocker = await _holdLock(tester, s);
      await _tap(tester, 'media-cache-lru');
      final first = _jobs(s).single;
      expect(first.status, BackgroundMediaJobStatus.queued);
      expect(first.waitReason, 'WRITE_LOCK_BUSY:media-cache:write');
      expect(quota.calls, 0);
      _expectEnabled(tester, false);

      blocker.complete();
      await _flush(tester);
      expect(quota.enforceCalls, 1);
      _expectEnabled(tester, false);
      await tester.tap(
        find.byKey(const Key('media-cache-lru')),
        warnIfMissed: false,
      );
      await tester.tap(
        find.byKey(const Key('media-cache-clear')),
        warnIfMissed: false,
      );
      await _flush(tester);
      expect(_jobs(s), hasLength(1));

      final c = s.professional;
      var now = _fixed;
      s.backgroundSchedulerClock = () => now;
      s.setBackgroundSchedulerSimPlaying(true);
      c.backgroundCoordinator.reconcileWithScheduler();
      await _flush(tester);
      expect(_job(s, first.jobId).status, BackgroundMediaJobStatus.paused);
      expect(quota.enforceCalls, 1);
      s.setBackgroundSchedulerSimPlaying(false);
      now = now.add(const Duration(seconds: 30));
      s.refreshBackgroundSchedulerStatus();
      c.backgroundCoordinator.reconcileWithScheduler();
      await _flush(tester);
      expect(_job(s, first.jobId).status, BackgroundMediaJobStatus.running);
      expect(quota.enforceCalls, 1);

      final exportId = c.enqueue(exchange.ExportPreset.h264);
      await _flush(tester);
      expect(
        _job(s, first.jobId).status,
        isNot(BackgroundMediaJobStatus.running),
      );
      expect(quota.enforceCalls, 1);
      // End the export without needing render output.
      c.queue.cancel(exportId);
      await _flush(tester);
      expect(_job(s, first.jobId).status, BackgroundMediaJobStatus.running);
      expect(quota.enforceCalls, 1);

      quota.release();
      await _flush(tester);
      expect(_job(s, first.jobId).status, BackgroundMediaJobStatus.completed);
      _expectEnabled(tester, true);

      await _tap(tester, 'media-cache-clear');
      final second = _jobs(s).last;
      final export2 = c.enqueue(exchange.ExportPreset.h264);
      await _flush(tester);
      c.queue.cancel(export2);
      c.backgroundCoordinator.pauseAll();
      await _flush(tester);
      c.backgroundCoordinator.resumeAll();
      await _flush(tester);
      expect(quota.clearCalls, 1);
      quota.release();
      await _flush(tester);
      expect(_job(s, second.jobId).status, BackgroundMediaJobStatus.completed);
      expect(quota.enforceCalls, 1);
      expect(quota.clearCalls, 1);
      expect(quota.maxActive, 1);

      final archive = await _holdLock(
        tester,
        s,
        lock: 'archive:write',
        kind: BackgroundTaskKind.projectArchive,
      );
      quota.manual = false;
      await _tap(tester, 'media-cache-lru');
      expect(_jobs(s).last.status, BackgroundMediaJobStatus.queued);
      expect(_jobs(s).last.waitReason, 'WRITE_LOCK_BUSY:archive:write');
      archive.complete();
      await _flush(tester);
      expect(_jobs(s).last.status, BackgroundMediaJobStatus.completed);
      expect(quota.enforceCalls, 2);
    },
  );

  testWidgets('T4: active export defers cleanup while paused export does not', (
    tester,
  ) async {
    final quota = _FakeQuota();
    final s = _session('draft-cache-t4', quota);
    await _mount(tester, s, quota);
    final c = s.professional;
    s.ensureBackgroundSchedulerReady();

    final exportId = c.enqueue(exchange.ExportPreset.h264);
    expect(c.queue.startNext()!.id, exportId);
    await _flush(tester);
    await _tap(tester, 'media-cache-lru');
    final queued = _jobs(s).single;
    expect(queued.status, BackgroundMediaJobStatus.queued);
    expect(queued.waitReason, 'EXPORT_ACTIVE_DEGRADED');
    expect(quota.calls, 0);
    _expectEnabled(tester, false);

    c.queue.updateProgress(exportId, 1.0);
    c.jobResults[exportId] = const exchange.RenderExecutionResult(
      outputPath: '/tmp/cache-test-export.mp4',
      cacheHit: false,
      durationUs: 5000000,
      encoderNote: 'libx264',
    );
    c.queue.complete(exportId);
    await _flush(tester);
    expect(quota.enforceCalls, 1);
    expect(_job(s, queued.jobId).status, BackgroundMediaJobStatus.completed);
    _expectEnabled(tester, true);

    final pausedId = c.enqueue(exchange.ExportPreset.webm);
    c.pauseRenderJob(pausedId);
    await _flush(tester);
    expect(c.queue.job(pausedId)!.status, exchange.RenderJobStatus.paused);
    await _tap(tester, 'media-cache-clear');
    expect(quota.clearCalls, 1);
    expect(_jobs(s).last.status, BackgroundMediaJobStatus.completed);
    expect(c.queue.job(pausedId)!.status, exchange.RenderJobStatus.paused);
  });

  testWidgets(
    'T5(a): queued cancellation and draft switch never delete cache',
    (tester) async {
      final quota = _FakeQuota();
      final s = _session('draft-cache-t5a', quota);
      await _mount(tester, s, quota);
      final c = s.professional;

      final blocker = await _holdLock(tester, s);
      await _tap(tester, 'media-cache-lru');
      final first = _jobs(s).single;
      expect(first.status, BackgroundMediaJobStatus.queued);
      c.backgroundCoordinator.cancel(first.jobId);
      await _flush(tester);
      _expectCanceled(s, first.jobId);
      expect(quota.calls, 0);
      expect(_text(tester, 'media-cache-message'), '媒体缓存清理已取消');
      _expectEnabled(tester, true);

      // Retry immediately under the same fixed clock; it gets its own job.
      await _tap(tester, 'media-cache-lru');
      final retry = _jobs(s).last;
      expect(_jobs(s), hasLength(2));
      expect(retry.fingerprint, isNot(first.fingerprint));
      expect(retry.status, BackgroundMediaJobStatus.queued);
      blocker.complete();
      await _flush(tester);
      expect(_job(s, retry.jobId).status, BackgroundMediaJobStatus.completed);
      expect(quota.enforceCalls, 1);

      final blocker2 = await _holdLock(tester, s);
      await _tap(tester, 'media-cache-clear');
      final switching = _jobs(s).last;
      expect(switching.status, BackgroundMediaJobStatus.queued);
      s.bindDraft(draftId: 'draft-cache-t5a-next');
      await _flush(tester);
      _expectCanceled(s, switching.jobId);
      expect(quota.calls, 1);
      expect(quota.clearCalls, 0);
      expect(_text(tester, 'media-cache-message'), isNot('媒体缓存清理已取消'));
      _expectEnabled(tester, true);
      blocker2.complete();
      await _flush(tester);
      expect(quota.clearCalls, 0);

      // A running cleanup finishing after a draft switch must not write the UI.
      quota.manual = true;
      await _tap(tester, 'media-cache-lru');
      final running = _jobs(s).last;
      final usageBefore = _text(tester, 'media-cache-usage');
      s.bindDraft(draftId: 'draft-cache-t5a-third');
      await _flush(tester);
      _expectCanceled(s, running.jobId);
      _expectEnabled(tester, false);
      quota.release();
      await _flush(tester);
      expect(_text(tester, 'media-cache-usage'), usageBefore);
      expect(_text(tester, 'media-cache-message'), isNot('LRU 清理完成'));
      expect(_text(tester, 'media-cache-message'), isNot('媒体缓存清理已取消'));
      _expectEnabled(tester, true);
    },
  );

  testWidgets(
    'T5(b): sourceMedia changes do not cancel queued or running cleanup',
    (tester) async {
      final quota = _FakeQuota()..manual = true;
      final s = _session('draft-cache-t5b', quota);
      s.putMedia(_media('m1'));
      await _mount(tester, s, quota);
      final domains = <ChangeDomain>[];
      s.addProjectChangeListener((change) => domains.add(change.domain));

      final blocker = await _holdLock(tester, s);
      await _tap(tester, 'media-cache-clear');
      final queued = _jobs(s).single;
      expect(queued.status, BackgroundMediaJobStatus.queued);

      s.putMedia(_media('m1', hash: _hashB));
      await _flush(tester);
      expect(domains, contains(ChangeDomain.sourceMedia));
      expect(_job(s, queued.jobId).status, BackgroundMediaJobStatus.queued);

      // Simulate outdated protected hashes just before admission.
      quota.hashes = {'outdated'};
      blocker.complete();
      await _flush(tester);
      expect(quota.clearCalls, 1);
      expect(quota.hashesAtCleanup.single, contains(_hashB));
      expect(
        quota.hashesAtCleanup.single,
        s.media.map((e) => e.source.sourceHash).toSet(),
      );

      domains.clear();
      s.putMedia(_media('m1', hash: _hashA));
      await _flush(tester);
      expect(domains, contains(ChangeDomain.sourceMedia));
      expect(_job(s, queued.jobId).status, BackgroundMediaJobStatus.running);

      quota.release();
      await _flush(tester);
      expect(quota.clearCalls, 1);
      expect(_job(s, queued.jobId).status, BackgroundMediaJobStatus.completed);
      expect(
        _text(tester, 'media-cache-usage'),
        'frames 2 B · peaks 3 B · proxies 0 B',
      );
      expect(_text(tester, 'media-cache-message'), '已清空非 pin 缓存，保留被 pin 的缓存');

      await _tap(tester, 'media-cache-lru');
      final running = _jobs(s).last;
      s.notifyProjectChanged(
        domain: ChangeDomain.sourceMedia,
        reason: 'test-source-media',
      );
      await _flush(tester);
      expect(_job(s, running.jobId).status, BackgroundMediaJobStatus.running);
      quota.release();
      await _flush(tester);
      expect(_job(s, running.jobId).status, BackgroundMediaJobStatus.completed);
      expect(
        _text(tester, 'media-cache-usage'),
        'frames 10 B · peaks 4 B · proxies 0 B',
      );
      expect(_text(tester, 'media-cache-message'), 'LRU 清理完成');
      _expectEnabled(tester, true);
    },
  );

  testWidgets(
    'T6(a): cancel while running waits for cleanup and refreshes usage',
    (tester) async {
      final quota = _FakeQuota()..manual = true;
      final s = _session('draft-cache-t6a', quota);
      await _mount(tester, s, quota);
      final before = _text(tester, 'media-cache-usage');

      await _tap(tester, 'media-cache-lru');
      final job = _jobs(s).single;
      s.professional.backgroundCoordinator.cancel(job.jobId);
      await _flush(tester);
      _expectCanceled(s, job.jobId);
      _expectEnabled(tester, false);
      expect(_text(tester, 'media-cache-usage'), before);

      quota.release();
      await _flush(tester);
      expect(
        _text(tester, 'media-cache-usage'),
        'frames 10 B · peaks 4 B · proxies 0 B',
      );
      expect(_text(tester, 'media-cache-message'), '媒体缓存清理已取消');
      _expectEnabled(tester, true);
      expect(quota.enforceCalls, 1);
    },
  );

  testWidgets('T6(b): cleanup exceptions fail the job and restore buttons', (
    tester,
  ) async {
    final quota = _FakeQuota();
    final s = _session('draft-cache-t6b', quota);
    await _mount(tester, s, quota);
    final before = _text(tester, 'media-cache-usage');

    quota.error = const MediaCacheException('MEDIA_CACHE_IO_ERROR');
    await _tap(tester, 'media-cache-lru');
    expect(_jobs(s).last.status, BackgroundMediaJobStatus.failed);
    expect(_text(tester, 'media-cache-message'), 'MEDIA_CACHE_IO_ERROR');
    expect(_text(tester, 'media-cache-usage'), before);
    _expectEnabled(tester, true);

    quota.error = StateError('unexpected cleanup failure');
    await _tap(tester, 'media-cache-lru');
    expect(_jobs(s), hasLength(2));
    expect(_jobs(s).last.status, BackgroundMediaJobStatus.failed);
    expect(
      _text(tester, 'media-cache-message'),
      contains('unexpected cleanup failure'),
    );
    _expectEnabled(tester, true);

    final originalClock = s.backgroundSchedulerClock;
    s.backgroundSchedulerClock = () => throw StateError('clock unavailable');
    await _tap(tester, 'media-cache-clear');
    expect(_text(tester, 'media-cache-message'), contains('clock unavailable'));
    _expectEnabled(tester, true);
    s.backgroundSchedulerClock = originalClock;

    quota.error = null;
    await _tap(tester, 'media-cache-lru');
    expect(_jobs(s).last.status, BackgroundMediaJobStatus.completed);
  });

  testWidgets(
    'T7(a): unmount cancels active cleanup and ignores late completion',
    (tester) async {
      for (final failLater in [false, true]) {
        final quota = _FakeQuota()..manual = true;
        final s = _session('draft-cache-t7a-$failLater', quota);
        await _mount(tester, s, quota);
        await _tap(tester, 'media-cache-lru');
        final job = _jobs(s).single;
        expect(job.status, BackgroundMediaJobStatus.running);

        await tester.pumpWidget(const MaterialApp(home: SizedBox()));
        await _flush(tester);
        _expectCanceled(s, job.jobId);

        if (failLater) {
          quota.error = const MediaCacheException('MEDIA_CACHE_IO_ERROR');
        }
        quota.release();
        await _flush(tester);
        expect(tester.takeException(), isNull);
        expect(quota.enforceCalls, 1);
        expect(quota.active, 0);
      }

      final quota = _FakeQuota();
      final s = _session('draft-cache-t7a-queued', quota);
      await _mount(tester, s, quota);
      final blocker = await _holdLock(tester, s);
      await _tap(tester, 'media-cache-clear');
      final queued = _jobs(s).single;
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await _flush(tester);
      _expectCanceled(s, queued.jobId);
      blocker.complete();
      await _flush(tester);
      expect(quota.calls, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T7(b): switching session keeps cleanup locked until old work ends',
    (tester) async {
      final oldQuota = _FakeQuota()..manual = true;
      final newQuota = _FakeQuota();
      final oldSession = _session('draft-cache-t7b-old', oldQuota);
      final newSession = _session('draft-cache-t7b-new', newQuota);
      await _mount(tester, oldSession, oldQuota);
      final state = tester.state(find.byType(MediaBinPanel));

      await _tap(tester, 'media-cache-clear');
      final oldJob = _jobs(oldSession).single;
      expect(oldJob.status, BackgroundMediaJobStatus.running);

      await _mount(tester, newSession, newQuota, expand: false);
      expect(tester.state(find.byType(MediaBinPanel)), same(state));
      _expectCanceled(oldSession, oldJob.jobId);
      expect(_text(tester, 'media-cache-message'), isEmpty);
      _expectEnabled(tester, false);
      final usageAfterSwitch = _text(tester, 'media-cache-usage');

      await tester.tap(
        find.byKey(const Key('media-cache-clear')),
        warnIfMissed: false,
      );
      await tester.tap(
        find.byKey(const Key('media-cache-lru')),
        warnIfMissed: false,
      );
      await _flush(tester);
      expect(newQuota.calls, 0);
      expect(_jobs(newSession), isEmpty);
      expect(oldQuota.clearCalls, 1);

      oldQuota.release();
      await _flush(tester);
      expect(_text(tester, 'media-cache-message'), isEmpty);
      expect(_text(tester, 'media-cache-usage'), usageAfterSwitch);
      _expectEnabled(tester, true);

      await _tap(tester, 'media-cache-lru');
      expect(newQuota.enforceCalls, 1);
      expect(
        _jobs(newSession).single.status,
        BackgroundMediaJobStatus.completed,
      );
      expect(_text(tester, 'media-cache-message'), 'LRU 清理完成');

      // Switching sessions while the old cleanup is only queued releases the
      // panel without ever running that queued cleanup.
      final blocker = await _holdLock(tester, newSession);
      await _tap(tester, 'media-cache-clear');
      final queued = _jobs(newSession).last;
      expect(queued.status, BackgroundMediaJobStatus.queued);
      await _mount(tester, oldSession, oldQuota, expand: false);
      _expectCanceled(newSession, queued.jobId);
      expect(newQuota.clearCalls, 0);
      expect(_text(tester, 'media-cache-message'), isEmpty);
      _expectEnabled(tester, true);
      blocker.complete();
      await _flush(tester);
      expect(newQuota.clearCalls, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
