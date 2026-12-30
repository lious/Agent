/// Project-change to background-task invalidation bridge, upstream fingerprint
/// chain, Undo artifact reuse, and stale export loop.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_interchange/studio_interchange.dart'
    show
        InterchangeRange,
        InterchangeTime,
        RenderJobStatus,
        RenderQueueManager,
        SmartRenderCache;

import 'background_job.dart';
import 'canonical_json.dart';
import 'invalidation.dart';
import 'task_coordinator.dart';
import 'task_kind.dart';

/// Deterministic upstream fingerprint chain over content hash, upstream outputs,
/// parameters, and timeline range (independent of absolute filesystem paths).
final class UpstreamFingerprintChain {
  const UpstreamFingerprintChain._();

  static String computeOutputFingerprint({
    required BackgroundTaskKind kind,
    required String sourceContentHash,
    List<String> upstreamOutputFingerprints = const [],
    Map<String, Object?> parameters = const {},
    int? startUs,
    int? endUs,
  }) {
    final encoded = canonicalJson({
      'endUs': endUs,
      'kind': kind.wireName,
      'parameters': parameters,
      'sourceContentHash': sourceContentHash,
      'startUs': startUs,
      'upstreamOutputFingerprints': upstreamOutputFingerprints,
      'version': 1,
    });
    return sha256.convert(utf8.encode(encoded)).toString();
  }
}

/// Completed artifact record cached for Undo/Redo fingerprint reuse.
final class CompletedArtifactRecord {
  const CompletedArtifactRecord({
    required this.jobId,
    required this.fingerprint,
    required this.kind,
    this.outputFingerprint,
    this.metadata = const {},
    this.completedAt,
  });

  final String jobId;
  final String fingerprint;
  final BackgroundTaskKind? kind;
  final String? outputFingerprint;
  final Map<String, String> metadata;
  final DateTime? completedAt;
}

/// Structured project/timeline change input for [ProjectInvalidationBridge].
final class ProjectChangeInput {
  const ProjectChangeInput({
    required this.domain,
    this.affectedClipIds = const {},
    this.affectedTrackIds = const {},
    this.upstreamChangedJobIds = const {},
    this.affectedStartUs,
    this.affectedEndUs,
    this.smartCacheFingerprint,
    this.projectRevision,
    this.reason,
    this.newFingerprintForJob,
  });

  final ChangeDomain domain;
  final Set<String> affectedClipIds;
  final Set<String> affectedTrackIds;
  final Set<String> upstreamChangedJobIds;
  final int? affectedStartUs;
  final int? affectedEndUs;
  final String? smartCacheFingerprint;
  final int? projectRevision;
  final String? reason;

  /// Optional callback to compute a new fingerprint when auto-requeuing a
  /// lightweight invalidated job.
  final String Function(BackgroundMediaJob job)? newFingerprintForJob;
}

/// Summary of one invalidation propagation pass across [SmartRenderCache],
/// [BackgroundTaskCoordinator], and [RenderQueueManager].
final class ProjectInvalidationResult {
  ProjectInvalidationResult({
    required this.invalidationReport,
    required List<InterchangeRange> invalidatedCacheRanges,
    required List<String> requeuedLightweightJobIds,
    required List<String> reusedFromCacheJobIds,
    required List<String> markedStaleExportJobIds,
  }) : invalidatedCacheRanges = List.unmodifiable(invalidatedCacheRanges),
       requeuedLightweightJobIds = List.unmodifiable(requeuedLightweightJobIds),
       reusedFromCacheJobIds = List.unmodifiable(reusedFromCacheJobIds),
       markedStaleExportJobIds = List.unmodifiable(markedStaleExportJobIds);

  final InvalidationReport invalidationReport;
  final List<InterchangeRange> invalidatedCacheRanges;
  final List<String> requeuedLightweightJobIds;
  final List<String> reusedFromCacheJobIds;
  final List<String> markedStaleExportJobIds;
}

/// Bridges real project/timeline mutations into:
/// 1. [SmartRenderCache.invalidate] (selective dirty-range invalidation that
///    preserves unchanged head/tail segments),
/// 2. [BackgroundTaskCoordinator.invalidateByDomain] (DAG + cost-tier policy),
/// 3. Lightweight auto-cancel & re-enqueue with new fingerprint,
/// 4. Undo/Redo fingerprint artifact reuse, and
/// 5. [staleExportJobIds] write/clear loop (exports NEVER auto-rerun).
final class ProjectInvalidationBridge {
  ProjectInvalidationBridge({
    required this.coordinator,
    required this.smartRenderCache,
    this.renderQueue,
    Set<String>? staleExportJobIds,
  }) : staleExportJobIds = staleExportJobIds ?? <String>{} {
    coordinator.addCompletionListener(_onJobCompleted);
  }

  final BackgroundTaskCoordinator coordinator;
  final SmartRenderCache smartRenderCache;
  final RenderQueueManager? renderQueue;
  final Set<String> staleExportJobIds;

  final Map<String, CompletedArtifactRecord> _completedByFingerprint = {};
  int _requeueSeq = 0;

  void _onJobCompleted(
    BackgroundMediaJob job,
    BackgroundTaskRunResult result,
  ) {
    recordCompletedArtifact(
      job,
      outputFingerprint: result.outputFingerprint,
      metadata: result.metadata,
    );
  }

  /// Record a completed job artifact so an Undo back to the same fingerprint
  /// can reuse it without re-running.
  void recordCompletedArtifact(
    BackgroundMediaJob job, {
    String? outputFingerprint,
    Map<String, String> metadata = const {},
  }) {
    _completedByFingerprint[job.fingerprint] = CompletedArtifactRecord(
      jobId: job.jobId,
      fingerprint: job.fingerprint,
      kind: job.kind,
      outputFingerprint: outputFingerprint,
      metadata: Map<String, String>.unmodifiable(metadata),
      completedAt: job.createdAt,
    );
  }

  bool hasCachedArtifact(String fingerprint) =>
      _completedByFingerprint.containsKey(fingerprint);

  CompletedArtifactRecord? cachedArtifact(String fingerprint) =>
      _completedByFingerprint[fingerprint];

  /// Propagate one project change across [SmartRenderCache], background tasks,
  /// and queued/completed exports.
  ProjectInvalidationResult propagateChange(ProjectChangeInput change) {
    // 1. Selective SmartRenderCache.invalidate (only if domain affects smartPreRender).
    var invalidatedRanges = const <InterchangeRange>[];
    if (InvalidationPolicy.doesDomainAffectKind(
          change.domain,
          BackgroundTaskKind.smartPreRender,
        ) &&
        change.affectedStartUs != null &&
        change.affectedEndUs != null &&
        change.affectedEndUs! > change.affectedStartUs!) {
      final dirtyRange = InterchangeRange(
        start: InterchangeTime(
          numerator: change.affectedStartUs!,
          denominator: 1000000,
        ),
        end: InterchangeTime(
          numerator: change.affectedEndUs!,
          denominator: 1000000,
        ),
      );
      invalidatedRanges = smartRenderCache.invalidate(
        range: dirtyRange,
        fingerprint: change.smartCacheFingerprint,
      );
    }

    // Snapshot active job IDs before invalidation so we know which lightweight
    // jobs were in-flight and auto-canceled by coordinator.invalidateByDomain.
    final wasActiveIds = <String>{
      for (final j in coordinator.scheduler.snapshot().jobs)
        if (j.status.isActive) j.jobId,
    };

    // 2. Domain + DAG invalidation in coordinator/scheduler.
    final report = coordinator.invalidateByDomain(
      ChangeEvent(
        domain: change.domain,
        affectedClipIds: change.affectedClipIds,
        upstreamChangedJobIds: change.upstreamChangedJobIds,
        reason: change.reason,
      ),
    );

    // 3. Lightweight tasks: auto-cancel in-flight jobs (done by coordinator) &
    //    re-enqueue with new fingerprint (or reuse cached artifact on Undo).
    final requeuedLightweight = <String>[];
    final reusedFromCache = <String>[];
    for (final oldJobId in report.lightweightCancelAndRequeueJobIds) {
      final oldJob = coordinator.scheduler.job(oldJobId);
      if (oldJob == null) continue;
      final wasActive = wasActiveIds.contains(oldJobId);
      if (!wasActive && change.newFingerprintForJob == null) {
        // Completed lightweight job with no explicit new fingerprint: keep stale
        // so Undo can restore it or next render pass can supply the new fingerprint.
        continue;
      }
      final nextFp =
          change.newFingerprintForJob?.call(oldJob) ??
          '${oldJob.fingerprint}#rev${change.projectRevision ?? (++_requeueSeq)}';
      if (_completedByFingerprint.containsKey(nextFp)) {
        coordinator.scheduler.clearStale(oldJobId);
        reusedFromCache.add(oldJobId);
        continue;
      }
      if (oldJob.isClosureOwned) {
        continue;
      }
      final enqueued = coordinator.enqueue(
        BackgroundMediaJobRequest(
          fingerprint: nextFp,
          priority: oldJob.priority,
          estimatedBytes: oldJob.estimatedBytes,
          distanceToPlayheadMs: oldJob.distanceToPlayheadMs,
          metadata: oldJob.metadata,
          kind: oldJob.kind,
          dependsOn: oldJob.dependsOn,
          requiredResources: oldJob.requiredResources,
          writeLocks: oldJob.writeLocks,
          targetClipId: oldJob.targetClipId,
          userConfirmedWriteback: oldJob.userConfirmedWriteback,
        ),
      );
      requeuedLightweight.add(enqueued.job.jobId);
    }

    // 4. Export stale loop: NEVER silently rerun; record into staleExportJobIds.
    final markedStaleExports = <String>[];
    for (final exportJobId in report.exportStaleJobIds) {
      if (staleExportJobIds.add(exportJobId)) {
        markedStaleExports.add(exportJobId);
      }
    }
    if (renderQueue != null &&
        InvalidationPolicy.doesDomainAffectKind(
          change.domain,
          BackgroundTaskKind.exportRender,
        )) {
      for (final job in renderQueue!.jobs) {
        if (job.status == RenderJobStatus.cancelled ||
            job.status == RenderJobStatus.failed) {
          continue;
        }
        if (staleExportJobIds.add(job.id)) {
          markedStaleExports.add(job.id);
        }
      }
    }

    return ProjectInvalidationResult(
      invalidationReport: report,
      invalidatedCacheRanges: invalidatedRanges,
      requeuedLightweightJobIds: requeuedLightweight,
      reusedFromCacheJobIds: reusedFromCache,
      markedStaleExportJobIds: markedStaleExports,
    );
  }

  /// Undo/Redo fingerprint reuse: for each [jobId -> restoredFingerprint] whose
  /// fingerprint matches a previously completed cached artifact, clear [stale]
  /// on [jobId] without re-running it. Returns the list of reused job IDs.
  List<String> restoreMatchingFingerprints(
    Map<String, String> targetFingerprintsByJobId,
  ) {
    final reused = <String>[];
    for (final entry in targetFingerprintsByJobId.entries) {
      final job = coordinator.scheduler.job(entry.key);
      if (job == null) continue;
      if (_completedByFingerprint.containsKey(entry.value)) {
        if (job.stale) {
          coordinator.scheduler.clearStale(job.jobId);
        }
        reused.add(job.jobId);
      }
    }
    return List.unmodifiable(reused);
  }

  /// Clear stale markers after an export job is explicitly re-enqueued by user.
  void markExportReenqueued({
    String? replacedJobId,
    required String newJobId,
  }) {
    if (replacedJobId != null) {
      staleExportJobIds.remove(replacedJobId);
    }
    staleExportJobIds.remove(newJobId);
  }

  /// Dismiss a stale export warning without re-enqueuing.
  void dismissStaleExport(String jobId) {
    staleExportJobIds.remove(jobId);
  }
}
