/// Group A #4: five local AI kinds (stem split, inpaint, super resolution,
/// TTS, local music generation) on the shared background scheduler, with
/// parameter forwarding, all stems retained, upstream dependency staleness
/// and cascade rerun, cross-restart persistence, and single-step undo when
/// results are applied.
///
/// Web-safe: zero dart:io, dart:ffi, dart:isolate, dart:html, DateTime.now, Timer.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_propanels_models_localai_stateview_4panels_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'effect_dependency_cascade.dart';
import 'local_ai_task_persistence.dart';
import 'workbench_session.dart';

enum LocalAiBackgroundKind {
  stemSplit,
  inpaint,
  superResolution,
  tts,
  musicGeneration;

  BackgroundTaskKind get taskKind => switch (this) {
    LocalAiBackgroundKind.stemSplit => BackgroundTaskKind.aiStemSplit,
    LocalAiBackgroundKind.inpaint => BackgroundTaskKind.aiInpaint,
    LocalAiBackgroundKind.superResolution =>
      BackgroundTaskKind.aiSuperResolution,
    LocalAiBackgroundKind.tts => BackgroundTaskKind.aiTts,
    LocalAiBackgroundKind.musicGeneration =>
      BackgroundTaskKind.localMusicGeneration,
  };

  String get titleZh =>
      WorkbenchProPanelsI18n.zhDefault.localAiKindTitleByName(name);

  String localizedTitle(StudioUiLocale locale) =>
      WorkbenchProPanelsI18n(locale).localAiKindTitleByName(name);

  bool get usesClipInput =>
      this == LocalAiBackgroundKind.stemSplit ||
      this == LocalAiBackgroundKind.inpaint ||
      this == LocalAiBackgroundKind.superResolution;

  bool get isVisual =>
      this == LocalAiBackgroundKind.inpaint ||
      this == LocalAiBackgroundKind.superResolution;

  int get topologicalOrder => switch (this) {
    LocalAiBackgroundKind.stemSplit => 0,
    LocalAiBackgroundKind.inpaint => 1,
    LocalAiBackgroundKind.superResolution => 2,
    LocalAiBackgroundKind.tts => 3,
    LocalAiBackgroundKind.musicGeneration => 4,
  };
}

enum LocalAiTaskState {
  queued,
  running,
  completed,
  failed,
  canceled,
  stale,
  upstreamUnavailable,
  discarded,
  interrupted,
}

final class LocalAiBackgroundRequest {
  const LocalAiBackgroundRequest({
    required this.kind,
    this.inputPath,
    this.params = const {},
    required this.cancelled,
  });
  final LocalAiBackgroundKind kind;
  final String? inputPath;
  final Map<String, String> params;
  final Future<void> cancelled;
}

final class LocalAiArtifact {
  const LocalAiArtifact({
    required this.role,
    required this.path,
    required this.sha256Hex,
    required this.durationUs,
    required this.mediaType,
  });
  final String role;
  final String path;
  final String sha256Hex;
  final int durationUs;
  final String mediaType;
}

final class LocalAiBackgroundResult {
  const LocalAiBackgroundResult.ok(this.artifacts)
    : isOk = true,
      errorCode = null,
      message = null;
  const LocalAiBackgroundResult.failure({
    required String this.errorCode,
    this.message,
  }) : isOk = false,
       artifacts = const [];
  final bool isOk;
  final List<LocalAiArtifact> artifacts;
  final String? errorCode;
  final String? message;
}

abstract interface class LocalAiBackgroundExecutor {
  bool get isAvailable;
  String get capabilityNote;
  Future<LocalAiBackgroundResult> run(LocalAiBackgroundRequest request);
}

final class UnavailableLocalAiBackgroundExecutor
    implements LocalAiBackgroundExecutor {
  const UnavailableLocalAiBackgroundExecutor();
  @override
  bool get isAvailable => false;
  @override
  String get capabilityNote => 'LOCAL_RUNTIME_UNAVAILABLE';
  @override
  Future<LocalAiBackgroundResult> run(LocalAiBackgroundRequest request) async =>
      const LocalAiBackgroundResult.failure(
        errorCode: 'LOCAL_RUNTIME_UNAVAILABLE',
      );
}

/// Per-session registry for the desktop executor. Web never registers one.
abstract final class LocalAiBackgroundExecutorRegistry {
  static final Expando<LocalAiBackgroundExecutor> _executors =
      Expando<LocalAiBackgroundExecutor>('localAiBackgroundExecutor');

  static void register(
    DesktopWorkbenchSession session,
    LocalAiBackgroundExecutor executor,
  ) {
    _executors[session] = executor;
  }

  static LocalAiBackgroundExecutor of(DesktopWorkbenchSession session) =>
      _executors[session] ?? const UnavailableLocalAiBackgroundExecutor();

  static void unregister(DesktopWorkbenchSession session) {
    _executors[session] = null;
  }
}

/// Session-scoped shared controller registry (Web-safe via Expando).
abstract final class LocalAiBackgroundTaskRegistry {
  static final Expando<LocalAiBackgroundTaskController> _shared =
      Expando<LocalAiBackgroundTaskController>('localAiBackgroundTasks');

  static LocalAiBackgroundTaskController of(DesktopWorkbenchSession session) {
    final existing = _shared[session];
    if (existing != null && !existing.isDisposed) return existing;
    final created = LocalAiBackgroundTaskController(session: session)
      .._isShared = true;
    _shared[session] = created;
    return created;
  }

  static LocalAiBackgroundTaskController? peek(
    DesktopWorkbenchSession session,
  ) => _shared[session];

  static void release(DesktopWorkbenchSession session) {
    final c = _shared[session];
    _shared[session] = null;
    c?.dispose();
  }
}

final class LocalAiTaskRecord {
  LocalAiTaskRecord({
    required this.jobId,
    String? recordId,
    required this.kind,
    required this.clipId,
    required this.inputPath,
    required this.params,
    required this.draftId,
    required this.generation,
    this.previousJobId,
    this.previousRecordId,
    this.previousSchedulerJobId,
  }) : recordId = recordId ?? jobId;

  final String recordId;
  final String jobId;
  final LocalAiBackgroundKind kind;
  final String? clipId;
  final String? inputPath;
  final Map<String, String> params;
  final String? draftId;
  final int generation;
  final String? previousJobId;
  final String? previousRecordId;
  final String? previousSchedulerJobId;

  LocalAiTaskState state = LocalAiTaskState.queued;
  double progress = 0;
  String? errorCode;
  String? upstreamLabel;
  String? resolvedInputPath;
  String inputFingerprint = '';
  List<String> dependsOnJobs = const [];
  List<String> dependencyRecordIds = const [];
  List<String> cascadeNodeIds = const [];
  List<LocalAiArtifact> artifacts = const [];
  List<LocalAiArtifact> staleArtifactRefs = const [];
  String? supersededByRecordId;
  bool userCanceled = false;
  bool restoredFromDisk = false;
  bool missingUpstreamInpaintMarker = false;
  final Completer<void> cancelSignal = Completer<void>();

  bool get isTerminal =>
      state != LocalAiTaskState.queued && state != LocalAiTaskState.running;
}

class LocalAiBackgroundTaskController extends ChangeNotifier {
  LocalAiBackgroundTaskController({required this.session}) {
    _draftId = session.boundDraftId;
    _generation = session.projectGeneration;
    session.addProjectChangeListener(_onProjectChanged);
    session.addHistoryRestoreListener(_onHistoryRestored);
    session.addListener(_onSessionChanged);
    session.professional.effectDependencyCascade.addListener(_onCascadeChanged);
  }

  final DesktopWorkbenchSession session;
  final List<LocalAiTaskRecord> _tasks = [];
  final Map<String, _CompletedSnapshot> _completedByFingerprint = {};
  final Map<String, List<Completer<void>>> _terminalWaiters = {};
  final Object _undoOwner = Object();
  String? _draftId;
  int _generation = 0;
  bool _deferredReconcile = false;
  bool _disposed = false;
  bool _isShared = false;
  bool _isRestoring = false;
  bool _resumeInFlight = false;
  int _serial = 0;
  int _recordSerial = 0;
  String? lastErrorCode;
  String? lastApplyMessageKey;
  LocalAiRecoverySummary? _recoverySummary;
  String? _persistenceErrorCode;
  bool _persistenceReadOnly = false;
  bool _canArchiveCorrupt = false;

  bool get isDisposed => _disposed;
  bool get isShared => _isShared;
  bool get isRestoring => _isRestoring;
  bool get isResuming => _resumeInFlight;
  LocalAiRecoverySummary? get recoverySummary => _recoverySummary;
  String? get persistenceErrorCode => _persistenceErrorCode;
  bool get isPersistenceReadOnly => _persistenceReadOnly;
  bool get canArchiveCorrupt => _canArchiveCorrupt;
  bool get hasUnboundDraftNotice => session.boundDraftId == null;

  List<LocalAiTaskRecord> get tasks => List.unmodifiable(_tasks);

  List<LocalAiTaskRecord> get visibleTasks => List.unmodifiable(
    _tasks.where(
      (t) =>
          t.supersededByRecordId == null &&
          t.state != LocalAiTaskState.discarded &&
          _sameProject(t),
    ),
  );

  LocalAiTaskRecord? task(String jobId) {
    for (final t in _tasks) {
      if (t.jobId == jobId) return t;
    }
    return null;
  }

  LocalAiTaskRecord? taskByRecordId(String recordId) {
    for (final t in _tasks) {
      if (t.recordId == recordId) return t;
    }
    return null;
  }

  LocalAiBackgroundExecutor get executor =>
      LocalAiBackgroundExecutorRegistry.of(session);

  bool get executorAvailable => executor.isAvailable;

  String _nextRecordId() {
    while (true) {
      final candidate = 'r${++_recordSerial}';
      if (taskByRecordId(candidate) == null) return candidate;
    }
  }

  void setRestoring(bool value) {
    if (_isRestoring == value) return;
    _isRestoring = value;
    _notify();
  }

  void setPersistenceState({
    required String? errorCode,
    required bool readOnly,
    required bool canArchiveCorrupt,
  }) {
    _persistenceErrorCode = errorCode;
    _persistenceReadOnly = readOnly;
    _canArchiveCorrupt = canArchiveCorrupt;
    _notify();
  }

  void clearAllForFreshStart() {
    _tasks.clear();
    _completedByFingerprint.clear();
    _recoverySummary = null;
    _notify();
  }

  Future<void> openDraftForPersistence(String draftId) {
    return LocalAiTaskPersistenceRegistry.of(session).openDraft(draftId);
  }

  void _notify() {
    if (_disposed || session.isDisposed) return;
    for (final entry in _terminalWaiters.entries.toList()) {
      final rec = taskByRecordId(entry.key);
      if (rec == null || rec.isTerminal) {
        _terminalWaiters.remove(entry.key);
        for (final c in entry.value) {
          if (!c.isCompleted) c.complete();
        }
      }
    }
    notifyListeners();
  }

  Future<void> _waitForRecordTerminal(LocalAiTaskRecord rec) async {
    if (rec.isTerminal || _disposed) return;
    final completer = Completer<void>();
    _terminalWaiters.putIfAbsent(rec.recordId, () => []).add(completer);
    await completer.future;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final list in _terminalWaiters.values) {
      for (final c in list) {
        if (!c.isCompleted) c.complete();
      }
    }
    _terminalWaiters.clear();
    session.removeProjectChangeListener(_onProjectChanged);
    session.removeHistoryRestoreListener(_onHistoryRestored);
    session.removeListener(_onSessionChanged);
    if (!session.isDisposed) {
      session.professional.effectDependencyCascade.removeListener(_onCascadeChanged);
    }
    super.dispose();
  }

  // ---------------------------------------------------------------- submit

  Future<String?> submit({
    required LocalAiBackgroundKind kind,
    String? clipId,
    String? inputPath,
    Map<String, String> params = const {},
    String? previousJobId,
    String? previousRecordId,
  }) async {
    lastErrorCode = null;
    _syncProjectIdentity();
    final exec = executor;
    if (!exec.isAvailable) {
      lastErrorCode = 'LOCAL_RUNTIME_UNAVAILABLE';
      _notify();
      return null;
    }
    final cleanParams = <String, String>{
      for (final e in params.entries) e.key: e.value,
    };
    if (kind == LocalAiBackgroundKind.inpaint &&
        (cleanParams['maskPath'] ?? '').trim().isEmpty) {
      lastErrorCode = 'LOCAL_AI_MASK_REQUIRED';
      _notify();
      return null;
    }
    if (kind == LocalAiBackgroundKind.tts &&
        (cleanParams['text'] ?? '').trim().isEmpty) {
      lastErrorCode = 'LOCAL_AI_TEXT_REQUIRED';
      _notify();
      return null;
    }
    WorkbenchClip? clip;
    if (clipId != null) {
      clip = _findClip(clipId);
      if (clip == null) {
        lastErrorCode = 'LOCAL_AI_CLIP_NOT_FOUND';
        _notify();
        return null;
      }
    }

    String? resolved = inputPath?.trim().isEmpty ?? true
        ? null
        : inputPath!.trim();
    String? upstreamLabel;
    final deps = <String>[];
    final depRecordIds = <String>[];
    var upstreamMissing = false;

    if (clip != null && kind.usesClipInput) {
      final upstream = _resolveUpstream(kind, clip);
      upstreamLabel = upstream.label;
      if (upstream.jobId != null) deps.add(upstream.jobId!);
      if (upstream.recordId != null) depRecordIds.add(upstream.recordId!);
      if (upstream.missing) {
        upstreamMissing = true;
      } else if (upstream.path != null) {
        resolved = upstream.path;
      }
      resolved ??= _sourcePathForClip(clip);
    }

    if (kind == LocalAiBackgroundKind.superResolution &&
        clip != null &&
        !upstreamMissing) {
      final pendingInpaint = _latestPending(
        clip.id,
        LocalAiBackgroundKind.inpaint,
      );
      if (pendingInpaint != null) {
        deps.add(pendingInpaint.jobId);
        if (!depRecordIds.contains(pendingInpaint.recordId)) {
          depRecordIds.add(pendingInpaint.recordId);
        }
        upstreamLabel = 'inpaint';
      }
    }

    if (kind.usesClipInput &&
        !upstreamMissing &&
        (resolved == null || resolved.isEmpty)) {
      lastErrorCode = 'AI_ACTION_INPUT_REQUIRED';
      _notify();
      return null;
    }

    final fingerprint = _fingerprint(
      kind,
      clip,
      resolved,
      cleanParams,
      upstreamLabel,
    );
    session.ensureBackgroundSchedulerReady();
    final serial = ++_serial;
    final req = BackgroundMediaJobRequest(
      fingerprint: 'local-ai-bg:${kind.name}:${clipId ?? '-'}:$serial:$fingerprint',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: kind.taskKind,
      targetClipId: clipId,
      estimatedBytes: 4 * 1024 * 1024,
      userInitiated: true,
      createdAt: session.backgroundSchedulerClock().toUtc(),
      dependsOn: deps,
      metadata: {
        'operation': 'localAiBackground:${kind.name}',
        'titleZh': kind.titleZh,
        'localAiKind': kind.name,
        'inputFingerprint': fingerprint,
        'upstreamLabel': ?upstreamLabel,
      },
    );

    final completer = Completer<String?>();
    late LocalAiTaskRecord record;
    final newRecordId = _nextRecordId();

    unawaited(
      session.professional.backgroundCoordinator
          .runScheduled<void>(
            req,
            (ctx) async {
              if (_disposed || !_sameProject(record)) {
                record.state = LocalAiTaskState.discarded;
                _notify();
                return;
              }
              if (record.userCanceled || ctx.cancellationToken.isCanceled) {
                record.state = LocalAiTaskState.canceled;
                _notify();
                return;
              }
              if (upstreamMissing) {
                record.state = LocalAiTaskState.upstreamUnavailable;
                record.errorCode = 'LOCAL_AI_UPSTREAM_UNAVAILABLE';
                _notify();
                return;
              }
              var runInput = record.resolvedInputPath;
              if (clip != null && kind.usesClipInput) {
                final fresh = _resolveUpstream(kind, clip);
                if (fresh.missing) {
                  record.state = LocalAiTaskState.upstreamUnavailable;
                  record.errorCode = 'LOCAL_AI_UPSTREAM_UNAVAILABLE';
                  _notify();
                  return;
                }
                if (fresh.path != null) {
                  runInput = fresh.path;
                  record.resolvedInputPath = runInput;
                  record.upstreamLabel = fresh.label;
                  record.inputFingerprint = _fingerprint(
                    kind,
                    clip,
                    runInput,
                    cleanParams,
                    fresh.label,
                  );
                }
              }
              record.state = LocalAiTaskState.running;
              _notify();
              final result = await exec.run(
                LocalAiBackgroundRequest(
                  kind: kind,
                  inputPath: runInput,
                  params: cleanParams,
                  cancelled: record.cancelSignal.future,
                ),
              );
              if (_disposed || !_sameProject(record)) {
                record.state = LocalAiTaskState.discarded;
                record.artifacts = const [];
                _notify();
                return;
              }
              if (record.userCanceled || ctx.cancellationToken.isCanceled) {
                record.state = LocalAiTaskState.canceled;
                record.artifacts = const [];
                _notify();
                return;
              }
              if (!result.isOk || result.artifacts.isEmpty) {
                record.state = LocalAiTaskState.failed;
                record.errorCode = result.errorCode ?? 'LOCAL_AI_FAILED';
                record.artifacts = const [];
                _notify();
                return;
              }
              record.artifacts = List.unmodifiable(result.artifacts);
              record.staleArtifactRefs = const [];
              record.missingUpstreamInpaintMarker = false;
              record.progress = 1;
              final current = _fingerprintForRecord(record);
              if (record.state == LocalAiTaskState.stale ||
                  current != record.inputFingerprint) {
                record.state = LocalAiTaskState.stale;
              } else {
                record.state = LocalAiTaskState.completed;
                _completedByFingerprint[_cacheKey(record)] = _CompletedSnapshot(
                  fingerprint: record.inputFingerprint,
                  artifacts: record.artifacts,
                );
              }
              _notify();
              _reconcile();
            },
            supportsCooperativePause: true,
            retryOnFailure: false,
            onJobEnqueued: (id) {
              record = LocalAiTaskRecord(
                jobId: id,
                recordId: newRecordId,
                kind: kind,
                clipId: clipId,
                inputPath: inputPath,
                params: Map.unmodifiable(cleanParams),
                draftId: session.boundDraftId,
                generation: session.projectGeneration,
                previousJobId: previousJobId,
                previousRecordId: previousRecordId,
              )
                ..inputFingerprint = fingerprint
                ..resolvedInputPath = resolved
                ..upstreamLabel = upstreamLabel
                ..dependsOnJobs = List.unmodifiable(deps)
                ..dependencyRecordIds = List.unmodifiable(depRecordIds);
              if (upstreamMissing) {
                record.state = LocalAiTaskState.upstreamUnavailable;
                record.errorCode = 'LOCAL_AI_UPSTREAM_UNAVAILABLE';
              }
              if (previousRecordId != null) {
                final old = taskByRecordId(previousRecordId);
                if (old != null) {
                  old.supersededByRecordId = record.recordId;
                }
              }
              _tasks.add(record);
              if (!completer.isCompleted) completer.complete(id);
              _notify();
            },
          )
          .catchError((Object error) {
            if (record.userCanceled) {
              record.state = LocalAiTaskState.canceled;
            } else if (!record.isTerminal) {
              record.state = LocalAiTaskState.failed;
              record.errorCode = 'LOCAL_AI_FAILED';
            }
            record.artifacts = const [];
            _notify();
          }),
    );
    return completer.future;
  }

  void cancel(String jobId) {
    final record = task(jobId);
    if (record == null) return;
    if (record.state == LocalAiTaskState.interrupted) {
      record.userCanceled = true;
      record.state = LocalAiTaskState.canceled;
      record.errorCode = 'LOCAL_AI_CANCELED';
      record.artifacts = const [];
      _notify();
      return;
    }
    if (record.isTerminal) return;
    record.userCanceled = true;
    if (!record.cancelSignal.isCompleted) record.cancelSignal.complete();
    session.professional.backgroundCoordinator.cancel(jobId);
    record.state = LocalAiTaskState.canceled;
    record.artifacts = const [];
    _notify();
  }

  void cancelAllInterrupted() {
    var changed = false;
    for (final t in visibleTasks) {
      if (t.state == LocalAiTaskState.interrupted) {
        t.userCanceled = true;
        t.state = LocalAiTaskState.canceled;
        t.errorCode = 'LOCAL_AI_CANCELED';
        t.artifacts = const [];
        changed = true;
      }
    }
    if (changed) _notify();
  }

  void clearFinishedRecords() {
    final referenced = <String>{};
    for (final t in _tasks) {
      if (t.state == LocalAiTaskState.queued ||
          t.state == LocalAiTaskState.running ||
          t.state == LocalAiTaskState.interrupted ||
          t.state == LocalAiTaskState.stale ||
          t.state == LocalAiTaskState.upstreamUnavailable) {
        referenced.addAll(t.dependencyRecordIds);
      }
    }
    final before = _tasks.length;
    _tasks.removeWhere((t) {
      if (referenced.contains(t.recordId)) return false;
      return t.state == LocalAiTaskState.completed ||
          t.state == LocalAiTaskState.canceled ||
          t.state == LocalAiTaskState.failed ||
          t.state == LocalAiTaskState.discarded;
    });
    if (_tasks.length != before) _notify();
  }

  Future<String?> retry(String jobId) => _resubmit(jobId);

  Future<String?> rerun(String jobId) => _resubmit(jobId);

  Future<String?> _resubmit(String jobId) async {
    final record = task(jobId);
    if (record == null) return null;
    return submit(
      kind: record.kind,
      clipId: record.clipId,
      inputPath: record.inputPath,
      params: record.params,
      previousJobId: jobId,
      previousRecordId: record.recordId,
    );
  }

  // ------------------------------------------------ persistence encode/decode

  Map<String, Object?> encodeSnapshot({
    required String draftId,
    required int revision,
    required String savedAtIso,
  }) {
    final cascade = session.professional.effectDependencyCascade;
    final serializedTasks = <Map<String, Object?>>[];
    for (final t in _tasks) {
      if (t.draftId != draftId) continue;
      if (t.state == LocalAiTaskState.discarded) continue;
      serializedTasks.add({
        'recordId': t.recordId,
        'jobId': t.previousSchedulerJobId ?? t.jobId,
        'previousRecordId': t.previousRecordId,
        'supersededByRecordId': t.supersededByRecordId,
        'kind': t.kind.name,
        'clipId': t.clipId,
        'inputPath': t.inputPath,
        'resolvedInputPath': t.resolvedInputPath,
        'params': t.params,
        'state': t.state.name,
        'progress': t.progress.clamp(0.0, 1.0),
        'errorCode': t.errorCode,
        'userCanceled': t.userCanceled,
        'upstreamLabel': t.upstreamLabel,
        'inputFingerprint': t.inputFingerprint,
        'dependencyRecordIds': t.dependencyRecordIds,
        'cascadeNodeIds': t.cascadeNodeIds,
        'missingUpstreamInpaintMarker': t.missingUpstreamInpaintMarker,
        'artifacts': [
          for (final a in t.artifacts)
            {
              'role': a.role,
              'path': a.path,
              'sha256': a.sha256Hex,
              'durationUs': a.durationUs,
              'mediaType': a.mediaType,
            },
        ],
      });
    }
    return <String, Object?>{
      'format': kLocalAiTasksFormat,
      'schemaVersion': kLocalAiTasksSchemaVersion,
      'draftId': draftId,
      'revision': revision,
      'savedAt': savedAtIso,
      'autoRerunEnabled': cascade.autoRerunEnabled,
      'cascade': cascade.exportPersistentSnapshot(),
      'tasks': serializedTasks,
    };
  }

  void applyRestoredSnapshot(
    DecodedLocalAiSnapshot decoded,
    Map<String, LocalAiFileCheck> fileChecks, {
    bool restoredFromBackup = false,
  }) {
    _tasks.clear();
    _completedByFingerprint.clear();
    _draftId = session.boundDraftId;
    _generation = session.projectGeneration;

    final draftNs = (decoded.draftId ?? 'draft').replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );
    var maxSerial = _recordSerial;
    final restoredRecords = <LocalAiTaskRecord>[];

    for (final entry in decoded.tasks) {
      final m = RegExp(r'^r(\d+)$').firstMatch(entry.recordId);
      if (m != null) {
        final n = int.tryParse(m.group(1)!) ?? 0;
        if (n > maxSerial) maxSerial = n;
      }

      final rec = LocalAiTaskRecord(
        jobId: 'restored-$draftNs-${entry.recordId}',
        recordId: entry.recordId,
        kind: entry.kind,
        clipId: entry.clipId,
        inputPath: entry.inputPath,
        params: entry.params,
        draftId: session.boundDraftId,
        generation: session.projectGeneration,
        previousRecordId: entry.previousRecordId,
        previousSchedulerJobId: entry.jobId,
      )
        ..resolvedInputPath = entry.resolvedInputPath
        ..upstreamLabel = entry.upstreamLabel
        ..inputFingerprint = entry.inputFingerprint
        ..dependencyRecordIds = entry.dependencyRecordIds
        ..cascadeNodeIds = entry.cascadeNodeIds
        ..supersededByRecordId = entry.supersededByRecordId
        ..userCanceled = entry.userCanceled
        ..restoredFromDisk = true
        ..missingUpstreamInpaintMarker = entry.missingUpstreamInpaintMarker;

      restoredRecords.add(rec);
      _tasks.add(rec);
    }
    _recordSerial = maxSerial;

    final sortedPairs =
        <({DecodedLocalAiTaskEntry entry, LocalAiTaskRecord rec})>[
          for (var i = 0; i < decoded.tasks.length; i++)
            (entry: decoded.tasks[i], rec: restoredRecords[i]),
        ]..sort(
          (a, b) => a.entry.kind.topologicalOrder.compareTo(
            b.entry.kind.topologicalOrder,
          ),
        );

    var completedCount = 0;
    var interruptedCount = 0;
    var staleCount = 0;

    for (final pair in sortedPairs) {
      final entry = pair.entry;
      final rec = pair.rec;

      if (entry.clipId != null && _findClip(entry.clipId!) == null) {
        rec.state = LocalAiTaskState.failed;
        rec.errorCode = 'LOCAL_AI_CLIP_NOT_FOUND';
        rec.artifacts = const [];
        continue;
      }

      switch (entry.state) {
        case LocalAiTaskState.queued:
        case LocalAiTaskState.running:
        case LocalAiTaskState.interrupted:
          rec.state = LocalAiTaskState.interrupted;
          rec.errorCode = 'LOCAL_AI_INTERRUPTED';
          rec.progress = 0;
          rec.artifacts = const [];
          if (rec.supersededByRecordId == null) interruptedCount++;
        case LocalAiTaskState.canceled:
          rec.state = LocalAiTaskState.canceled;
          rec.userCanceled = true;
          rec.errorCode = entry.errorCode;
          rec.artifacts = const [];
        case LocalAiTaskState.failed:
          rec.state = LocalAiTaskState.failed;
          rec.errorCode = entry.errorCode ?? 'LOCAL_AI_FAILED';
          rec.artifacts = const [];
        case LocalAiTaskState.discarded:
          rec.state = LocalAiTaskState.discarded;
          rec.artifacts = const [];
        case LocalAiTaskState.completed:
          final fileIssue = _checkEntryArtifacts(entry.artifacts, fileChecks);
          if (fileIssue != null) {
            rec.state = LocalAiTaskState.stale;
            rec.errorCode = fileIssue;
            rec.staleArtifactRefs = entry.artifacts;
            rec.artifacts = const [];
            if (rec.kind == LocalAiBackgroundKind.inpaint) {
              rec.missingUpstreamInpaintMarker = true;
            }
            if (rec.supersededByRecordId == null) staleCount++;
          } else {
            final depFailed = _hasInvalidDependency(rec);
            final currentFp = _fingerprintForRecord(rec);
            if (depFailed || currentFp != rec.inputFingerprint) {
              rec.state = LocalAiTaskState.stale;
              rec.errorCode = depFailed
                  ? 'LOCAL_AI_UPSTREAM_UNAVAILABLE'
                  : null;
              rec.artifacts = entry.artifacts;
              if (rec.supersededByRecordId == null) staleCount++;
            } else {
              rec.state = LocalAiTaskState.completed;
              rec.progress = 1;
              rec.errorCode = null;
              rec.artifacts = entry.artifacts;
              _completedByFingerprint[_cacheKey(rec)] = _CompletedSnapshot(
                fingerprint: rec.inputFingerprint,
                artifacts: rec.artifacts,
              );
              if (rec.supersededByRecordId == null) completedCount++;
            }
          }
        case LocalAiTaskState.stale:
        case LocalAiTaskState.upstreamUnavailable:
          final fileIssue = entry.artifacts.isEmpty
              ? 'LOCAL_AI_ARTIFACT_MISSING'
              : _checkEntryArtifacts(entry.artifacts, fileChecks);
          final depFailed = _hasInvalidDependency(rec);
          final currentFp = _fingerprintForRecord(rec);
          if (fileIssue == null &&
              !depFailed &&
              currentFp == rec.inputFingerprint &&
              entry.artifacts.isNotEmpty) {
            rec.state = LocalAiTaskState.completed;
            rec.progress = 1;
            rec.errorCode = null;
            rec.artifacts = entry.artifacts;
            _completedByFingerprint[_cacheKey(rec)] = _CompletedSnapshot(
              fingerprint: rec.inputFingerprint,
              artifacts: rec.artifacts,
            );
            if (rec.supersededByRecordId == null) completedCount++;
          } else {
            rec.state = entry.state;
            rec.errorCode = entry.errorCode ?? fileIssue;
            rec.staleArtifactRefs = entry.artifacts;
            rec.artifacts = fileIssue == null ? entry.artifacts : const [];
            if (rec.kind == LocalAiBackgroundKind.inpaint &&
                fileIssue != null) {
              rec.missingUpstreamInpaintMarker = true;
            }
            if (rec.supersededByRecordId == null) staleCount++;
          }
      }
    }

    _recoverySummary = LocalAiRecoverySummary(
      completedCount: completedCount,
      interruptedCount: interruptedCount,
      staleCount: staleCount,
      restoredFromBackup: restoredFromBackup,
    );
    _notify();
  }

  String? _checkEntryArtifacts(
    List<LocalAiArtifact> artifacts,
    Map<String, LocalAiFileCheck> fileChecks,
  ) {
    if (artifacts.isEmpty) return 'LOCAL_AI_ARTIFACT_MISSING';
    for (final a in artifacts) {
      final res = fileChecks[a.path] ?? LocalAiFileCheck.missing;
      if (res == LocalAiFileCheck.missing) return 'LOCAL_AI_ARTIFACT_MISSING';
      if (res == LocalAiFileCheck.mismatch) return 'LOCAL_AI_ARTIFACT_MISMATCH';
    }
    return null;
  }

  bool _hasInvalidDependency(LocalAiTaskRecord rec) {
    for (final depId in rec.dependencyRecordIds) {
      final latest = _followSuperseded(depId);
      if (latest == null || latest.state != LocalAiTaskState.completed) {
        return true;
      }
    }
    if (rec.clipId != null && rec.kind.usesClipInput) {
      final clip = _findClip(rec.clipId!);
      if (clip != null && _resolveUpstream(rec.kind, clip).missing) {
        return true;
      }
    }
    return false;
  }

  LocalAiTaskRecord? _followSuperseded(String recordId) {
    var cur = taskByRecordId(recordId);
    final seen = <String>{};
    while (cur != null &&
        cur.supersededByRecordId != null &&
        seen.add(cur.recordId)) {
      cur = taskByRecordId(cur.supersededByRecordId!);
    }
    return cur;
  }

  // ------------------------------------------------------- manual resume

  Future<void> resumeRecovered({String? recordId}) async {
    if (_disposed || _resumeInFlight) return;
    if (session.hasActivePanelSession) {
      lastErrorCode = 'LOCAL_AI_PANEL_SESSION_ACTIVE';
      _notify();
      return;
    }
    if (!executor.isAvailable) {
      lastErrorCode = 'LOCAL_RUNTIME_UNAVAILABLE';
      _notify();
      return;
    }

    _resumeInFlight = true;
    lastErrorCode = null;
    _notify();
    try {
      final startDraft = session.boundDraftId;
      final startGen = session.projectGeneration;

      final selected = <LocalAiTaskRecord>[];
      if (recordId != null) {
        final target = _followSuperseded(recordId);
        if (target != null && target.state == LocalAiTaskState.interrupted) {
          void addWithDeps(LocalAiTaskRecord r, Set<String> seen) {
            if (!seen.add(r.recordId)) return;
            for (final depId in r.dependencyRecordIds) {
              final dep = _followSuperseded(depId);
              if (dep != null && dep.state == LocalAiTaskState.interrupted) {
                addWithDeps(dep, seen);
              }
            }
            if (r.kind == LocalAiBackgroundKind.superResolution &&
                r.clipId != null) {
              for (final other in visibleTasks) {
                if (other.clipId == r.clipId &&
                    other.kind == LocalAiBackgroundKind.inpaint &&
                    other.state == LocalAiTaskState.interrupted) {
                  addWithDeps(other, seen);
                }
              }
            }
            selected.add(r);
          }

          addWithDeps(target, <String>{});
        }
      } else {
        for (final t in visibleTasks) {
          if (t.state == LocalAiTaskState.interrupted) {
            selected.add(t);
          }
        }
      }

      if (selected.isEmpty) return;

      final clips = <String>[];
      for (final r in selected) {
        if (r.clipId != null && !clips.contains(r.clipId!)) {
          clips.add(r.clipId!);
        }
      }
      final cascade = session.professional.effectDependencyCascade;
      for (final cid in clips) {
        if (_disposed ||
            session.boundDraftId != startDraft ||
            session.projectGeneration != startGen) {
          return;
        }
        final nodes = cascade.nodesForClip(cid);
        final needsCascade = nodes.any(
          (n) =>
              n.status == EffectCascadeNodeStatus.stale ||
              n.status == EffectCascadeNodeStatus.upstreamUnavailable ||
              n.status == EffectCascadeNodeStatus.queued ||
              n.status == EffectCascadeNodeStatus.failed,
        );
        if (needsCascade) {
          await cascade.resumeCanceledOrPendingForClip(cid);
        }
      }

      final originalIndex = <String, int>{
        for (var i = 0; i < _tasks.length; i++) _tasks[i].recordId: i,
      };
      selected.sort((a, b) {
        final cmp = a.kind.topologicalOrder.compareTo(b.kind.topologicalOrder);
        if (cmp != 0) return cmp;
        return (originalIndex[a.recordId] ?? 0).compareTo(
          originalIndex[b.recordId] ?? 0,
        );
      });

      for (final oldRec in selected) {
        if (_disposed ||
            session.boundDraftId != startDraft ||
            session.projectGeneration != startGen) {
          return;
        }
        if (oldRec.state != LocalAiTaskState.interrupted ||
            oldRec.supersededByRecordId != null) {
          continue;
        }

        var depBlocked = false;
        for (final depId in oldRec.dependencyRecordIds) {
          final dep = _followSuperseded(depId);
          if (dep != null && dep.state != LocalAiTaskState.completed) {
            depBlocked = true;
            break;
          }
        }
        if (depBlocked) {
          oldRec.state = LocalAiTaskState.upstreamUnavailable;
          oldRec.errorCode = 'LOCAL_AI_UPSTREAM_UNAVAILABLE';
          _notify();
          continue;
        }

        final newJobId = await submit(
          kind: oldRec.kind,
          clipId: oldRec.clipId,
          inputPath: oldRec.inputPath,
          params: oldRec.params,
          previousJobId: oldRec.jobId,
          previousRecordId: oldRec.recordId,
        );
        if (newJobId == null) continue;
        final newRec = task(newJobId);
        if (newRec != null && !newRec.isTerminal) {
          await _waitForRecordTerminal(newRec);
        }
      }
    } finally {
      _resumeInFlight = false;
      _notify();
    }
  }

  // ---------------------------------------------------------- dependencies

  WorkbenchClip? _findClip(String clipId) {
    for (final c in session.clips) {
      if (c.id == clipId) return c;
    }
    return null;
  }

  MediaBinEntry? _mediaForClip(WorkbenchClip clip) {
    final aid = clip.assetId;
    if (aid == null) return null;
    for (final m in session.media) {
      if (m.id == aid || m.source.assetId == aid) return m;
    }
    return null;
  }

  String? _sourcePathForClip(WorkbenchClip clip) =>
      _mediaForClip(clip)?.source.uri;

  List<Map<String, Object?>> _visualEffects(String clipId) {
    final nle = session.professionalPanelPreview['nleDocument'];
    if (nle is! Map) return const [];
    final clipsRaw = nle['clips'];
    final effectsRaw = nle['effects'];
    if (clipsRaw is! List || effectsRaw is! List) return const [];
    Map? clipMap;
    for (final c in clipsRaw) {
      if (c is Map && c['id'] == clipId) clipMap = c;
    }
    if (clipMap == null) return const [];
    final ids = clipMap['effectIds'];
    if (ids is! List) return const [];
    final byId = <String, Map>{};
    for (final e in effectsRaw) {
      if (e is Map && e['id'] is String) byId[e['id'] as String] = e;
    }
    final out = <Map<String, Object?>>[];
    for (var i = 0; i < ids.length; i++) {
      final fx = byId[ids[i]?.toString()];
      if (fx == null) continue;
      final type = fx['type']?.toString() ?? '';
      if (type.isEmpty || type == 'gain' || type == 'volume') continue;
      final enabled = fx['enabled'] is bool ? fx['enabled'] as bool : true;
      if (!enabled) continue;
      out.add({
        'id': fx['id'],
        'type': type,
        'order': i,
        'parameters': fx['parameters'] is Map ? fx['parameters'] : const {},
      });
    }
    return out;
  }

  LocalAiTaskRecord? _latestPending(String clipId, LocalAiBackgroundKind kind) {
    LocalAiTaskRecord? found;
    for (final t in _tasks) {
      if (t.clipId == clipId &&
          t.kind == kind &&
          t.supersededByRecordId == null &&
          (t.state == LocalAiTaskState.queued ||
              t.state == LocalAiTaskState.running)) {
        found = t;
      }
    }
    return found;
  }

  LocalAiTaskRecord? _latestInpaintRecord(String clipId) {
    LocalAiTaskRecord? found;
    for (final t in _tasks) {
      if (t.clipId == clipId &&
          t.kind == LocalAiBackgroundKind.inpaint &&
          t.supersededByRecordId == null &&
          t.state != LocalAiTaskState.discarded &&
          _sameProject(t)) {
        found = t;
      }
    }
    return found;
  }

  _Upstream _resolveUpstream(LocalAiBackgroundKind kind, WorkbenchClip clip) {
    final cascade = session.professional.effectDependencyCascade;
    if (kind == LocalAiBackgroundKind.stemSplit) {
      final nodes = cascade.nodesForClip(clip.id);
      final denoise = nodes.where(
        (n) => n.stage == EffectDependencyStage.aiDenoise,
      );
      if (denoise.isNotEmpty) {
        final path = cascade.artifactFor(
          clip.id,
          EffectDependencyStage.aiDenoise,
        );
        if (path == null || path.isEmpty) {
          return const _Upstream(label: 'denoise', missing: true);
        }
        return _Upstream(
          path: path,
          label: 'denoise',
          jobId: denoise.first.lastJobId,
        );
      }
      return const _Upstream(label: 'sourceAudio');
    }
    if (kind.isVisual) {
      String? path;
      String? label;
      String? jobId;
      String? recordId;
      if (kind == LocalAiBackgroundKind.superResolution) {
        final inp = _latestInpaintRecord(clip.id);
        if (inp != null) {
          if (inp.missingUpstreamInpaintMarker ||
              inp.state == LocalAiTaskState.stale ||
              inp.state == LocalAiTaskState.interrupted ||
              inp.state == LocalAiTaskState.upstreamUnavailable ||
              inp.state == LocalAiTaskState.failed ||
              inp.state == LocalAiTaskState.canceled) {
            return _Upstream(
              label: 'inpaint',
              missing: true,
              recordId: inp.recordId,
            );
          }
          if (inp.state == LocalAiTaskState.completed &&
              inp.artifacts.isNotEmpty) {
            path = inp.artifacts.first.path;
            label = 'inpaint';
            jobId = inp.restoredFromDisk ? null : inp.jobId;
            recordId = inp.recordId;
          }
        }
      }
      final effects = _visualEffects(clip.id);
      if (path == null && effects.isNotEmpty) {
        final fx = cascade.resolveUpstreamInputPath(
          clip.id,
          BackgroundTaskKind.aiCutout,
        );
        if (fx == null || fx.isEmpty) {
          return const _Upstream(label: 'visualEffects', missing: true);
        }
        path = fx;
        label = 'visualEffects';
      }
      return _Upstream(
        path: path,
        label: label ?? 'sourceVisual',
        jobId: jobId,
        recordId: recordId,
      );
    }
    return const _Upstream();
  }

  String _fingerprint(
    LocalAiBackgroundKind kind,
    WorkbenchClip? clip,
    String? resolved,
    Map<String, String> params,
    String? upstreamLabel,
  ) {
    final media = clip == null ? null : _mediaForClip(clip);
    final keys = params.keys.toList()..sort();
    return jsonEncode({
      'kind': kind.name,
      'clip': clip?.id,
      'source': media?.source.sourceHash,
      'sourceIn': clip?.sourceInUs,
      'duration': clip?.durationUs,
      'rate': clip?.rate,
      'effects': clip != null && kind.isVisual
          ? _visualEffects(clip.id)
          : const [],
      'upstream': upstreamLabel,
      'input': resolved,
      'params': {for (final k in keys) k: params[k]},
    });
  }

  String _fingerprintForRecord(LocalAiTaskRecord r) {
    final clip = r.clipId == null ? null : _findClip(r.clipId!);
    if (r.clipId != null && clip == null) return 'clip-missing';
    String? resolved = r.inputPath?.trim().isEmpty ?? true
        ? null
        : r.inputPath!.trim();
    String? label;
    if (clip != null && r.kind.usesClipInput) {
      final up = _resolveUpstream(r.kind, clip);
      label = up.label;
      if (up.path != null) resolved = up.path;
      resolved ??= _sourcePathForClip(clip);
    }
    return _fingerprint(r.kind, clip, resolved, r.params, label);
  }

  String _cacheKey(LocalAiTaskRecord r) =>
      '${r.kind.name}|${r.clipId ?? '-'}|${r.inputFingerprint}';

  bool _sameProject(LocalAiTaskRecord r) =>
      r.draftId == session.boundDraftId &&
      r.generation == session.projectGeneration;

  bool _syncProjectIdentity() {
    if (_draftId == session.boundDraftId &&
        _generation == session.projectGeneration) {
      return false;
    }
    _draftId = session.boundDraftId;
    _generation = session.projectGeneration;
    _recoverySummary = null;
    for (final t in _tasks) {
      if (!_sameProject(t) && t.state != LocalAiTaskState.discarded) {
        t.state = LocalAiTaskState.discarded;
        t.artifacts = const [];
      }
    }
    return true;
  }

  void _onProjectChanged(ProjectChangeInput change) {
    if (_disposed) return;
    if (_syncProjectIdentity()) {
      _notify();
      return;
    }
    if (session.hasActivePanelSession) {
      _deferredReconcile = true;
      return;
    }
    _reconcile();
  }

  void _onHistoryRestored() {
    if (_disposed) return;
    if (_syncProjectIdentity()) {
      _notify();
      return;
    }
    if (session.hasActivePanelSession) {
      _deferredReconcile = true;
      return;
    }
    _reconcile();
  }

  void _onSessionChanged() {
    if (_disposed) return;
    if (_deferredReconcile && !session.hasActivePanelSession) {
      _deferredReconcile = false;
      _reconcile();
    }
  }

  void _onCascadeChanged() {
    if (_disposed || _isRestoring || _resumeInFlight) return;
    if (session.hasActivePanelSession) {
      _deferredReconcile = true;
      return;
    }
    if (!session.professional.effectDependencyCascade.autoRerunEnabled) return;
    // If any active-project task was waiting on upstream cascade materialization
    // (stale or upstreamUnavailable) and its upstream is now available, rerun it.
    final ready = <LocalAiTaskRecord>[];
    for (final t in visibleTasks) {
      if (!t.kind.usesClipInput || t.clipId == null) continue;
      if (t.state != LocalAiTaskState.stale &&
          t.state != LocalAiTaskState.upstreamUnavailable) {
        continue;
      }
      final clip = _findClip(t.clipId!);
      if (clip == null) continue;
      if (!_resolveUpstream(t.kind, clip).missing) {
        t.state = LocalAiTaskState.stale;
        ready.add(t);
      }
    }
    if (ready.isNotEmpty) {
      ready.sort(
        (a, b) => a.kind.topologicalOrder.compareTo(b.kind.topologicalOrder),
      );
      unawaited(_rerunInOrder(ready));
    }
  }

  void _reconcile() {
    final sorted = [..._tasks]
      ..sort(
        (a, b) => a.kind.topologicalOrder.compareTo(b.kind.topologicalOrder),
      );
    final rerun = <LocalAiTaskRecord>[];
    for (final t in sorted) {
      if (!_sameProject(t) || t.supersededByRecordId != null) continue;
      if (t.state == LocalAiTaskState.canceled ||
          t.state == LocalAiTaskState.failed ||
          t.state == LocalAiTaskState.discarded ||
          t.state == LocalAiTaskState.upstreamUnavailable) {
        continue;
      }
      if (!t.kind.usesClipInput || t.clipId == null) continue;
      final current = _fingerprintForRecord(t);
      if (current == t.inputFingerprint) {
        if (t.state == LocalAiTaskState.stale) {
          final cached = _completedByFingerprint[_cacheKey(t)];
          if (cached != null) {
            t.artifacts = cached.artifacts;
            t.state = LocalAiTaskState.completed;
          }
        }
        continue;
      }
      if (t.state == LocalAiTaskState.interrupted) {
        t.errorCode = 'LOCAL_AI_INTERRUPTED';
        continue;
      }
      if (t.state == LocalAiTaskState.completed ||
          t.state == LocalAiTaskState.running ||
          t.state == LocalAiTaskState.queued ||
          t.state == LocalAiTaskState.stale) {
        t.state = LocalAiTaskState.stale;
        rerun.add(t);
      }
    }
    _notify();
    if (rerun.isEmpty) return;
    if (!session.professional.effectDependencyCascade.autoRerunEnabled) return;
    unawaited(_rerunInOrder(rerun));
  }

  Future<void> _rerunInOrder(List<LocalAiTaskRecord> stale) async {
    for (final t in stale) {
      if (_disposed) return;
      if (t.state != LocalAiTaskState.stale || t.supersededByRecordId != null) {
        continue;
      }
      final id = await submit(
        kind: t.kind,
        clipId: t.clipId,
        inputPath: t.inputPath,
        params: t.params,
        previousJobId: t.jobId,
        previousRecordId: t.recordId,
      );
      if (id == null) continue;
      final next = task(id);
      if (next != null && !next.isTerminal) {
        await _waitForRecordTerminal(next);
      }
    }
  }

  // ----------------------------------------------------------------- apply

  List<LocalAiArtifact> _selected(LocalAiTaskRecord t, Set<String>? roles) => [
    for (final a in t.artifacts)
      if (roles == null || roles.contains(a.role)) a,
  ];

  String _assetIdFor(LocalAiArtifact a) =>
      'local-ai-${a.role}-${a.sha256Hex.substring(0, 16)}';

  bool _alreadyInBin(LocalAiArtifact a) {
    final id = _assetIdFor(a);
    return session.media.any(
      (m) => m.id == id && m.source.sourceHash == a.sha256Hex,
    );
  }

  String? _checkApplicable(LocalAiTaskRecord? t) {
    if (t == null ||
        t.state != LocalAiTaskState.completed ||
        t.artifacts.isEmpty) {
      return 'LOCAL_AI_TASK_NOT_READY';
    }
    if (!_sameProject(t)) return 'LOCAL_AI_TASK_NOT_READY';
    if (session.hasActivePanelSession) return 'LOCAL_AI_PANEL_SESSION_ACTIVE';
    return null;
  }

  void _putArtifact(LocalAiArtifact a) {
    if (_alreadyInBin(a)) return;
    final id = _assetIdFor(a);
    session.putMedia(
      MediaBinEntry(
        name: '${a.role}-${a.path.split('/').last}',
        type: a.mediaType == 'image' ? MediaBinType.image : MediaBinType.audio,
        source: MediaCacheSource(
          assetId: id,
          sourceHash: a.sha256Hex,
          uri: a.path,
          durationUs: a.durationUs > 0 ? a.durationUs : 2000000,
        ),
      ),
    );
  }

  Future<String?> verifyAndApplyToMediaBin(
    String jobId, {
    Set<String>? roles,
  }) async {
    final t = task(jobId);
    final refusal = _checkApplicable(t);
    if (refusal != null) return refusal;
    final verifyError = await _verifyArtifactsBeforeApply(t!, roles);
    if (verifyError != null) return verifyError;
    return applyToMediaBin(jobId, roles: roles);
  }

  Future<String?> verifyAndApplyToTimeline(
    String jobId, {
    required String trackId,
    Set<String>? roles,
  }) async {
    final t = task(jobId);
    final refusal = _checkApplicable(t);
    if (refusal != null) return refusal;
    final verifyError = await _verifyArtifactsBeforeApply(t!, roles);
    if (verifyError != null) return verifyError;
    return applyToTimeline(jobId, trackId: trackId, roles: roles);
  }

  Future<String?> _verifyArtifactsBeforeApply(
    LocalAiTaskRecord t,
    Set<String>? roles,
  ) async {
    final port = LocalAiTaskStorageRegistry.of(session);
    if (port == null) return null;
    final items = _selected(t, roles);
    if (items.isEmpty) return 'LOCAL_AI_TASK_NOT_READY';
    for (final a in items) {
      final check = await port.checkArtifact(
        a.path,
        a.sha256Hex.isEmpty ? null : a.sha256Hex,
      );
      if (_disposed || !_sameProject(t)) return 'LOCAL_AI_TASK_NOT_READY';
      if (check != LocalAiFileCheck.valid) {
        final code = check == LocalAiFileCheck.mismatch
            ? 'LOCAL_AI_ARTIFACT_MISMATCH'
            : 'LOCAL_AI_ARTIFACT_MISSING';
        t.state = LocalAiTaskState.stale;
        t.errorCode = code;
        t.staleArtifactRefs = t.artifacts;
        t.artifacts = const [];
        if (t.kind == LocalAiBackgroundKind.inpaint) {
          t.missingUpstreamInpaintMarker = true;
        }
        _notify();
        return code;
      }
    }
    if (_fingerprintForRecord(t) != t.inputFingerprint) {
      t.state = LocalAiTaskState.stale;
      _notify();
      return 'LOCAL_AI_TASK_NOT_READY';
    }
    return null;
  }

  String? applyToMediaBin(String jobId, {Set<String>? roles}) {
    final t = task(jobId);
    final refusal = _checkApplicable(t);
    if (refusal != null) return refusal;
    final items = _selected(t!, roles);
    session.beginUndoCoalesce(_undoOwner);
    try {
      session.runInUndoCoalesce(_undoOwner, () {
        for (final a in items) {
          _putArtifact(a);
        }
      });
    } finally {
      session.endUndoCoalesce(_undoOwner);
    }
    _notify();
    return null;
  }

  String? applyToTimeline(
    String jobId, {
    required String trackId,
    Set<String>? roles,
  }) {
    final t = task(jobId);
    final refusal = _checkApplicable(t);
    if (refusal != null) return refusal;
    if (!session.tracks.any((tr) => tr.id == trackId)) {
      return 'LOCAL_AI_TRACK_NOT_FOUND';
    }
    if (session.isTrackLocked(trackId)) return 'LOCAL_AI_TRACK_LOCKED';
    final items = _selected(t!, roles);
    session.beginUndoCoalesce(_undoOwner);
    try {
      session.runInUndoCoalesce(_undoOwner, () {
        for (final a in items) {
          _putArtifact(a);
          session.insertClip(
            label: a.role,
            assetId: _assetIdFor(a),
            trackId: trackId,
            durationUs: a.durationUs > 0 ? a.durationUs : 2000000,
          );
        }
      });
    } finally {
      session.endUndoCoalesce(_undoOwner);
    }
    _notify();
    return null;
  }
}

final class _Upstream {
  const _Upstream({
    this.path,
    this.label,
    this.jobId,
    this.recordId,
    this.missing = false,
  });
  final String? path;
  final String? label;
  final String? jobId;
  final String? recordId;
  final bool missing;
}

final class _CompletedSnapshot {
  const _CompletedSnapshot({
    required this.fingerprint,
    required this.artifacts,
  });
  final String fingerprint;
  final List<LocalAiArtifact> artifacts;
}

/// Pure-technical LTR metadata badge for a [LocalAiBackgroundKind].
class LocalAiTaskKindTechnicalBadge extends StatelessWidget {
  const LocalAiTaskKindTechnicalBadge({
    required this.kind,
    super.key,
  });

  final LocalAiBackgroundKind kind;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return Directionality(
      key: const Key('x55_local_ai_tasks_technical_ltr'),
      textDirection: TextDirection.ltr,
      child: Text(
        '${kind.name} · ${kind.taskKind.name}',
        style: TextStyle(
          color: Color(palette.textSecondary),
          fontSize: 11,
        ),
      ),
    );
  }
}
