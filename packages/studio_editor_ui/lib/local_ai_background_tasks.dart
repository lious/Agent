/// Group A #4: five local AI kinds (stem split, inpaint, super resolution,
/// TTS, local music generation) on the shared background scheduler, with
/// parameter forwarding, all stems retained, upstream dependency staleness
/// and cascade rerun, and single-step undo when results are applied.
///
/// Web-safe: zero dart:io, dart:ffi, dart:isolate, dart:html, DateTime.now, Timer.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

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
    LocalAiBackgroundKind.superResolution => BackgroundTaskKind.aiSuperResolution,
    LocalAiBackgroundKind.tts => BackgroundTaskKind.aiTts,
    LocalAiBackgroundKind.musicGeneration => BackgroundTaskKind.localMusicGeneration,
  };

  String get titleZh => switch (this) {
    LocalAiBackgroundKind.stemSplit => 'AI 人声分轨',
    LocalAiBackgroundKind.inpaint => 'AI 智能擦除',
    LocalAiBackgroundKind.superResolution => 'AI 超分辨率',
    LocalAiBackgroundKind.tts => 'AI 语音合成',
    LocalAiBackgroundKind.musicGeneration => '本地音乐生成',
  };

  bool get usesClipInput =>
      this == LocalAiBackgroundKind.stemSplit ||
      this == LocalAiBackgroundKind.inpaint ||
      this == LocalAiBackgroundKind.superResolution;

  bool get isVisual =>
      this == LocalAiBackgroundKind.inpaint ||
      this == LocalAiBackgroundKind.superResolution;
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

final class LocalAiTaskRecord {
  LocalAiTaskRecord({
    required this.jobId,
    required this.kind,
    required this.clipId,
    required this.inputPath,
    required this.params,
    required this.draftId,
    required this.generation,
    this.previousJobId,
  });

  final String jobId;
  final LocalAiBackgroundKind kind;
  final String? clipId;
  final String? inputPath;
  final Map<String, String> params;
  final String? draftId;
  final int generation;
  final String? previousJobId;

  LocalAiTaskState state = LocalAiTaskState.queued;
  double progress = 0;
  String? errorCode;
  String? upstreamLabel;
  String? resolvedInputPath;
  String inputFingerprint = '';
  List<String> dependsOnJobs = const [];
  List<LocalAiArtifact> artifacts = const [];
  bool userCanceled = false;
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
  }

  final DesktopWorkbenchSession session;
  final List<LocalAiTaskRecord> _tasks = [];
  final Map<String, _CompletedSnapshot> _completedByFingerprint = {};
  final Object _undoOwner = Object();
  String? _draftId;
  int _generation = 0;
  bool _deferredReconcile = false;
  bool _disposed = false;
  int _serial = 0;
  String? lastErrorCode;
  String? lastApplyMessageKey;

  List<LocalAiTaskRecord> get tasks => List.unmodifiable(_tasks);

  LocalAiTaskRecord? task(String jobId) {
    for (final t in _tasks) {
      if (t.jobId == jobId) return t;
    }
    return null;
  }

  LocalAiBackgroundExecutor get executor =>
      LocalAiBackgroundExecutorRegistry.of(session);

  bool get executorAvailable => executor.isAvailable;

  void _notify() {
    if (_disposed || session.isDisposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    session.removeProjectChangeListener(_onProjectChanged);
    session.removeHistoryRestoreListener(_onHistoryRestored);
    session.removeListener(_onSessionChanged);
    super.dispose();
  }

  // ---------------------------------------------------------------- submit

  Future<String?> submit({
    required LocalAiBackgroundKind kind,
    String? clipId,
    String? inputPath,
    Map<String, String> params = const {},
    String? previousJobId,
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
    String? resolved = inputPath?.trim().isEmpty ?? true ? null : inputPath!.trim();
    String? upstreamLabel;
    final deps = <String>[];
    var upstreamMissing = false;
    if (clip != null && kind.usesClipInput) {
      final upstream = _resolveUpstream(kind, clip);
      upstreamLabel = upstream.label;
      upstreamMissing = upstream.missing;
      if (upstream.path != null) resolved = upstream.path;
      if (upstream.jobId != null) deps.add(upstream.jobId!);
      if (kind == LocalAiBackgroundKind.superResolution && upstream.jobId == null) {
        final pending = _latestPending(clip.id, LocalAiBackgroundKind.inpaint);
        if (pending != null) deps.add(pending.jobId);
      }
      resolved ??= _sourcePathForClip(clip);
    }
    if (kind.usesClipInput && resolved == null) {
      lastErrorCode = 'LOCAL_AI_INPUT_REQUIRED';
      _notify();
      return null;
    }

    session.ensureBackgroundSchedulerReady();
    final coordinator = session.professional.backgroundCoordinator;
    final fingerprint = _fingerprint(kind, clip, resolved, cleanParams, upstreamLabel);
    late final LocalAiTaskRecord record;
    final completer = Completer<String?>();
    final serial = ++_serial;
    unawaited(
      coordinator
          .runScheduled<void>(
            BackgroundMediaJobRequest(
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
            ),
            (context) async {
              record.state = LocalAiTaskState.running;
              _notify();
              // Dependencies have completed by now: resolve the upstream input
              // again so a task queued behind an earlier local AI step reads
              // that step's output, and record the fingerprint actually used.
              var missingNow = upstreamMissing;
              var resolvedNow = resolved;
              if (clipId != null && kind.usesClipInput) {
                final currentClip = _findClip(clipId);
                if (currentClip != null) {
                  final up = _resolveUpstream(kind, currentClip);
                  missingNow = up.missing;
                  resolvedNow = up.path ?? _sourcePathForClip(currentClip) ?? resolved;
                  record.upstreamLabel = up.label;
                  record.inputFingerprint = _fingerprint(
                    kind,
                    currentClip,
                    resolvedNow,
                    cleanParams,
                    up.label,
                  );
                }
              }
              record.resolvedInputPath = resolvedNow;
              if (missingNow) {
                record.state = LocalAiTaskState.upstreamUnavailable;
                record.errorCode = 'LOCAL_AI_UPSTREAM_UNAVAILABLE';
                _notify();
                return;
              }
              final result = await exec.run(
                LocalAiBackgroundRequest(
                  kind: kind,
                  inputPath: resolvedNow,
                  params: Map.unmodifiable(cleanParams),
                  cancelled: record.cancelSignal.future,
                ),
              );
              if (record.userCanceled || context.cancellationToken.isCanceled) {
                record.state = LocalAiTaskState.canceled;
                record.artifacts = const [];
                _notify();
                return;
              }
              if (!_sameProject(record)) {
                record.state = LocalAiTaskState.discarded;
                record.artifacts = const [];
                _notify();
                return;
              }
              if (!result.isOk) {
                record.state = LocalAiTaskState.failed;
                record.errorCode = result.errorCode ?? 'LOCAL_AI_FAILED';
                _notify();
                return;
              }
              if (result.artifacts.isEmpty) {
                record.state = LocalAiTaskState.failed;
                record.errorCode = kind == LocalAiBackgroundKind.stemSplit
                    ? 'STEM_OUTPUT_EMPTY'
                    : 'LOCAL_AI_FAILED';
                _notify();
                return;
              }
              record.artifacts = List.unmodifiable(result.artifacts);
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
                kind: kind,
                clipId: clipId,
                inputPath: inputPath,
                params: Map.unmodifiable(cleanParams),
                draftId: session.boundDraftId,
                generation: session.projectGeneration,
                previousJobId: previousJobId,
              )
                ..inputFingerprint = fingerprint
                ..resolvedInputPath = resolved
                ..upstreamLabel = upstreamLabel
                ..dependsOnJobs = List.unmodifiable(deps);
              if (upstreamMissing) {
                record.state = LocalAiTaskState.upstreamUnavailable;
                record.errorCode = 'LOCAL_AI_UPSTREAM_UNAVAILABLE';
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
    if (record == null || record.isTerminal) return;
    record.userCanceled = true;
    if (!record.cancelSignal.isCompleted) record.cancelSignal.complete();
    session.professional.backgroundCoordinator.cancel(jobId);
    record.state = LocalAiTaskState.canceled;
    record.artifacts = const [];
    _notify();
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
    );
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

  String? _sourcePathForClip(WorkbenchClip clip) => _mediaForClip(clip)?.source.uri;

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
          (t.state == LocalAiTaskState.queued ||
              t.state == LocalAiTaskState.running)) {
        found = t;
      }
    }
    return found;
  }

  LocalAiTaskRecord? _latestUsable(String clipId, LocalAiBackgroundKind kind) {
    LocalAiTaskRecord? found;
    for (final t in _tasks) {
      if (t.clipId == clipId && t.kind == kind && t.artifacts.isNotEmpty) {
        if (t.state == LocalAiTaskState.completed || t.state == LocalAiTaskState.stale) {
          found = t;
        }
      }
    }
    return found;
  }

  _Upstream _resolveUpstream(LocalAiBackgroundKind kind, WorkbenchClip clip) {
    final cascade = session.professional.effectDependencyCascade;
    if (kind == LocalAiBackgroundKind.stemSplit) {
      final nodes = cascade.nodesForClip(clip.id);
      final denoise = nodes.where((n) => n.stage == EffectDependencyStage.aiDenoise);
      if (denoise.isNotEmpty) {
        final path = cascade.artifactFor(clip.id, EffectDependencyStage.aiDenoise);
        if (path == null || path.isEmpty) {
          return const _Upstream(label: 'denoise', missing: true);
        }
        return _Upstream(path: path, label: 'denoise', jobId: denoise.first.lastJobId);
      }
      return const _Upstream(label: 'sourceAudio');
    }
    if (kind.isVisual) {
      String? path;
      String? label;
      String? jobId;
      if (kind == LocalAiBackgroundKind.superResolution) {
        final inp = _latestUsable(clip.id, LocalAiBackgroundKind.inpaint);
        if (inp != null) {
          if (inp.state == LocalAiTaskState.stale) {
            return const _Upstream(label: 'inpaint', missing: true);
          }
          path = inp.artifacts.first.path;
          label = 'inpaint';
          jobId = inp.jobId;
        }
      }
      final effects = _visualEffects(clip.id);
      if (path == null && effects.isNotEmpty) {
        final fx = cascade.resolveUpstreamInputPath(clip.id, BackgroundTaskKind.aiCutout);
        if (fx == null || fx.isEmpty) {
          return const _Upstream(label: 'visualEffects', missing: true);
        }
        path = fx;
        label = 'visualEffects';
      }
      return _Upstream(path: path, label: label ?? 'sourceVisual', jobId: jobId);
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
      'effects': clip != null && kind.isVisual ? _visualEffects(clip.id) : const [],
      'upstream': upstreamLabel,
      'input': resolved,
      'params': {for (final k in keys) k: params[k]},
    });
  }

  String _fingerprintForRecord(LocalAiTaskRecord r) {
    final clip = r.clipId == null ? null : _findClip(r.clipId!);
    if (r.clipId != null && clip == null) return 'clip-missing';
    String? resolved = r.inputPath?.trim().isEmpty ?? true ? null : r.inputPath!.trim();
    String? label;
    if (clip != null && r.kind.usesClipInput) {
      final up = _resolveUpstream(r.kind, clip);
      label = up.label;
      if (up.path != null) resolved = up.path;
      resolved ??= _sourcePathForClip(clip);
    }
    return _fingerprint(r.kind, clip, resolved, r.params, label);
  }

  String _cacheKey(LocalAiTaskRecord r) => '${r.kind.name}|${r.clipId ?? '-'}|${r.inputFingerprint}';

  bool _sameProject(LocalAiTaskRecord r) =>
      r.draftId == session.boundDraftId && r.generation == session.projectGeneration;

  bool _syncProjectIdentity() {
    if (_draftId == session.boundDraftId && _generation == session.projectGeneration) {
      return false;
    }
    _draftId = session.boundDraftId;
    _generation = session.projectGeneration;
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

  /// Marks tasks stale when their input fingerprint changed, restores tasks
  /// whose fingerprint matches a cached completion (Undo/Redo), and reruns
  /// stale tasks in dependency order when automatic rerun is enabled.
  void _reconcile() {
    final order = [
      LocalAiBackgroundKind.stemSplit,
      LocalAiBackgroundKind.inpaint,
      LocalAiBackgroundKind.superResolution,
    ];
    final sorted = [..._tasks]..sort((a, b) => order.indexOf(a.kind).compareTo(order.indexOf(b.kind)));
    final rerun = <LocalAiTaskRecord>[];
    for (final t in sorted) {
      if (!_sameProject(t)) continue;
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
      if (t.state != LocalAiTaskState.stale) continue;
      final id = await submit(
        kind: t.kind,
        clipId: t.clipId,
        inputPath: t.inputPath,
        params: t.params,
        previousJobId: t.jobId,
      );
      if (id == null) continue;
      final next = task(id);
      while (next != null && !next.isTerminal) {
        await Future<void>.delayed(Duration.zero);
        final job = session.backgroundScheduler.job(id);
        if (job != null && !job.status.isActive && !next.isTerminal) break;
      }
    }
  }

  // ----------------------------------------------------------------- apply

  List<LocalAiArtifact> _selected(LocalAiTaskRecord t, Set<String>? roles) => [
    for (final a in t.artifacts)
      if (roles == null || roles.contains(a.role)) a,
  ];

  String _assetIdFor(LocalAiArtifact a) => 'local-ai-${a.role}-${a.sha256Hex.substring(0, 16)}';

  bool _alreadyInBin(LocalAiArtifact a) {
    final id = _assetIdFor(a);
    return session.media.any((m) => m.id == id && m.source.sourceHash == a.sha256Hex);
  }

  String? _checkApplicable(LocalAiTaskRecord? t) {
    if (t == null || t.state != LocalAiTaskState.completed || t.artifacts.isEmpty) {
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

  String? applyToTimeline(String jobId, {required String trackId, Set<String>? roles}) {
    final t = task(jobId);
    final refusal = _checkApplicable(t);
    if (refusal != null) return refusal;
    if (!session.tracks.any((tr) => tr.id == trackId)) return 'LOCAL_AI_TRACK_NOT_FOUND';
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
  const _Upstream({this.path, this.label, this.jobId, this.missing = false});
  final String? path;
  final String? label;
  final String? jobId;
  final bool missing;
}

final class _CompletedSnapshot {
  const _CompletedSnapshot({required this.fingerprint, required this.artifacts});
  final String fingerprint;
  final List<LocalAiArtifact> artifacts;
}
