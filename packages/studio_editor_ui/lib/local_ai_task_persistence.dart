/// Group A #4: Web-safe persistence port, registry, pure-Dart JSON codec,
/// and per-session persistence manager for local AI background tasks and
/// upstream effect cascade artifacts.
///
/// Web-safe: pure Dart only, no platform IO, no wall-clock, no periodic timers.
library;

import 'dart:async';
import 'dart:convert';

import 'local_ai_background_tasks.dart';
import 'workbench_session.dart';

const String kLocalAiTasksFormat = 'studio.localAiTasks';
const int kLocalAiTasksSchemaVersion = 1;
const int kLocalAiMaxPersistedTasks = 200;
const int kLocalAiMaxPersistedBytes = 2 * 1024 * 1024;

final RegExp _sha256Pattern = RegExp(r'^[a-fA-F0-9]{64}$');

enum LocalAiFileCheck { valid, missing, mismatch }

abstract interface class LocalAiTaskStoragePort {
  Future<String?> read({required String draftId});
  Future<void> write({required String draftId, required String jsonText});
  Future<String?> hashFile(String path);
  Future<LocalAiFileCheck> checkArtifact(String path, String? sha256Hex);
}

/// Optional backup & corrupt-file rotation interface implemented by desktop
/// storage and in-memory test ports.
abstract interface class LocalAiTaskBackupPort {
  Future<String?> readBackup({required String draftId});
  Future<void> archiveCorrupt({required String draftId});
}

abstract final class LocalAiTaskStorageRegistry {
  static final Expando<LocalAiTaskStoragePort> _ports =
      Expando<LocalAiTaskStoragePort>('localAiTaskStorage');

  static void register(
    DesktopWorkbenchSession session,
    LocalAiTaskStoragePort port,
  ) {
    _ports[session] = port;
  }

  static LocalAiTaskStoragePort? of(DesktopWorkbenchSession session) =>
      _ports[session];

  static void unregister(DesktopWorkbenchSession session) {
    _ports[session] = null;
  }
}

final class LocalAiRecoverySummary {
  const LocalAiRecoverySummary({
    required this.completedCount,
    required this.interruptedCount,
    required this.staleCount,
    this.restoredFromBackup = false,
  });

  final int completedCount;
  final int interruptedCount;
  final int staleCount;
  final bool restoredFromBackup;

  bool get hasAny =>
      completedCount > 0 || interruptedCount > 0 || staleCount > 0;
}

enum LocalAiSnapshotDecodeStatus { ok, corrupt, newerVersion }

final class DecodedLocalAiTaskEntry {
  const DecodedLocalAiTaskEntry({
    required this.recordId,
    required this.jobId,
    required this.previousRecordId,
    required this.supersededByRecordId,
    required this.kind,
    required this.clipId,
    required this.inputPath,
    required this.resolvedInputPath,
    required this.params,
    required this.state,
    required this.progress,
    required this.errorCode,
    required this.userCanceled,
    required this.upstreamLabel,
    required this.inputFingerprint,
    required this.dependencyRecordIds,
    required this.cascadeNodeIds,
    required this.artifacts,
    required this.missingUpstreamInpaintMarker,
  });

  final String recordId;
  final String jobId;
  final String? previousRecordId;
  final String? supersededByRecordId;
  final LocalAiBackgroundKind kind;
  final String? clipId;
  final String? inputPath;
  final String? resolvedInputPath;
  final Map<String, String> params;
  final LocalAiTaskState state;
  final double progress;
  final String? errorCode;
  final bool userCanceled;
  final String? upstreamLabel;
  final String inputFingerprint;
  final List<String> dependencyRecordIds;
  final List<String> cascadeNodeIds;
  final List<LocalAiArtifact> artifacts;
  final bool missingUpstreamInpaintMarker;
}

final class DecodedLocalAiSnapshot {
  const DecodedLocalAiSnapshot({
    required this.status,
    this.draftId,
    this.revision = 0,
    this.savedAt = '',
    this.autoRerunEnabled = true,
    this.cascade = const {},
    this.tasks = const [],
  });

  final LocalAiSnapshotDecodeStatus status;
  final String? draftId;
  final int revision;
  final String savedAt;
  final bool autoRerunEnabled;
  final Map<String, Object?> cascade;
  final List<DecodedLocalAiTaskEntry> tasks;
}

abstract final class LocalAiTaskSnapshotCodec {
  static DecodedLocalAiSnapshot decode(
    String rawJson, {
    required String expectedDraftId,
  }) {
    Object? parsed;
    try {
      parsed = jsonDecode(rawJson);
    } catch (_) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    if (parsed is! Map) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    if (parsed['format'] != kLocalAiTasksFormat) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    final version = parsed['schemaVersion'];
    if (version is! int) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    if (version > kLocalAiTasksSchemaVersion) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.newerVersion,
      );
    }
    if (version < 1) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    final draftId = parsed['draftId'];
    if (draftId is! String || draftId.isEmpty || draftId != expectedDraftId) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    final revision = parsed['revision'];
    if (revision is! int || revision < 0) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    final savedAt = parsed['savedAt'];
    if (savedAt is! String) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    final autoRerun = parsed['autoRerunEnabled'];
    if (autoRerun is! bool) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    final cascadeRaw = parsed['cascade'];
    if (cascadeRaw is! Map) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }
    final tasksRaw = parsed['tasks'];
    if (tasksRaw is! List) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }

    final entries = <DecodedLocalAiTaskEntry>[];
    final seenIds = <String>{};
    for (final item in tasksRaw) {
      if (item is! Map) {
        return const DecodedLocalAiSnapshot(
          status: LocalAiSnapshotDecodeStatus.corrupt,
        );
      }
      final recordId = item['recordId'];
      if (recordId is! String || recordId.isEmpty || !seenIds.add(recordId)) {
        return const DecodedLocalAiSnapshot(
          status: LocalAiSnapshotDecodeStatus.corrupt,
        );
      }
      final kindName = item['kind'];
      final kind = _parseKind(kindName);
      if (kind == null) {
        return const DecodedLocalAiSnapshot(
          status: LocalAiSnapshotDecodeStatus.corrupt,
        );
      }
      final stateName = item['state'];
      final state = _parseState(stateName);
      if (state == null) {
        return const DecodedLocalAiSnapshot(
          status: LocalAiSnapshotDecodeStatus.corrupt,
        );
      }
      // Ignore discarded records per Section 5.6.
      if (state == LocalAiTaskState.discarded) {
        continue;
      }
      final progressRaw = item['progress'];
      if (progressRaw is! num || progressRaw < 0 || progressRaw > 1) {
        return const DecodedLocalAiSnapshot(
          status: LocalAiSnapshotDecodeStatus.corrupt,
        );
      }
      final paramsRaw = item['params'];
      if (paramsRaw is! Map) {
        return const DecodedLocalAiSnapshot(
          status: LocalAiSnapshotDecodeStatus.corrupt,
        );
      }
      final params = <String, String>{};
      for (final pe in paramsRaw.entries) {
        if (pe.key is! String || pe.value is! String) {
          return const DecodedLocalAiSnapshot(
            status: LocalAiSnapshotDecodeStatus.corrupt,
          );
        }
        params[pe.key as String] = pe.value as String;
      }

      final depsRaw = item['dependencyRecordIds'];
      final deps = <String>[];
      if (depsRaw != null) {
        if (depsRaw is! List) {
          return const DecodedLocalAiSnapshot(
            status: LocalAiSnapshotDecodeStatus.corrupt,
          );
        }
        for (final d in depsRaw) {
          if (d is! String || d.isEmpty) {
            return const DecodedLocalAiSnapshot(
              status: LocalAiSnapshotDecodeStatus.corrupt,
            );
          }
          deps.add(d);
        }
      }

      final cascadeIdsRaw = item['cascadeNodeIds'];
      final cascadeIds = <String>[];
      if (cascadeIdsRaw != null) {
        if (cascadeIdsRaw is! List) {
          return const DecodedLocalAiSnapshot(
            status: LocalAiSnapshotDecodeStatus.corrupt,
          );
        }
        for (final c in cascadeIdsRaw) {
          if (c is! String) {
            return const DecodedLocalAiSnapshot(
              status: LocalAiSnapshotDecodeStatus.corrupt,
            );
          }
          cascadeIds.add(c);
        }
      }

      final artifactsRaw = item['artifacts'];
      if (artifactsRaw is! List) {
        return const DecodedLocalAiSnapshot(
          status: LocalAiSnapshotDecodeStatus.corrupt,
        );
      }
      final artifacts = <LocalAiArtifact>[];
      for (final a in artifactsRaw) {
        if (a is! Map) {
          return const DecodedLocalAiSnapshot(
            status: LocalAiSnapshotDecodeStatus.corrupt,
          );
        }
        final role = a['role'];
        final path = a['path'];
        final sha = a['sha256'];
        final dur = a['durationUs'];
        final mediaType = a['mediaType'];
        if (role is! String ||
            path is! String ||
            sha is! String ||
            dur is! int ||
            mediaType is! String) {
          return const DecodedLocalAiSnapshot(
            status: LocalAiSnapshotDecodeStatus.corrupt,
          );
        }
        if (sha.isNotEmpty && !_sha256Pattern.hasMatch(sha)) {
          return const DecodedLocalAiSnapshot(
            status: LocalAiSnapshotDecodeStatus.corrupt,
          );
        }
        artifacts.add(
          LocalAiArtifact(
            role: role,
            path: path,
            sha256Hex: sha,
            durationUs: dur,
            mediaType: mediaType,
          ),
        );
      }

      entries.add(
        DecodedLocalAiTaskEntry(
          recordId: recordId,
          jobId: item['jobId'] is String ? item['jobId'] as String : recordId,
          previousRecordId: item['previousRecordId'] as String?,
          supersededByRecordId: item['supersededByRecordId'] as String?,
          kind: kind,
          clipId: item['clipId'] as String?,
          inputPath: item['inputPath'] as String?,
          resolvedInputPath: item['resolvedInputPath'] as String?,
          params: Map.unmodifiable(params),
          state: state,
          progress: progressRaw.toDouble(),
          errorCode: item['errorCode'] as String?,
          userCanceled: item['userCanceled'] == true,
          upstreamLabel: item['upstreamLabel'] as String?,
          inputFingerprint: item['inputFingerprint'] is String
              ? item['inputFingerprint'] as String
              : '',
          dependencyRecordIds: List.unmodifiable(deps),
          cascadeNodeIds: List.unmodifiable(cascadeIds),
          artifacts: List.unmodifiable(artifacts),
          missingUpstreamInpaintMarker:
              item['missingUpstreamInpaintMarker'] == true,
        ),
      );
    }

    // Validate dependency references exist and are acyclic.
    final byId = <String, DecodedLocalAiTaskEntry>{
      for (final e in entries) e.recordId: e,
    };
    for (final e in entries) {
      for (final dep in e.dependencyRecordIds) {
        if (!byId.containsKey(dep)) {
          return const DecodedLocalAiSnapshot(
            status: LocalAiSnapshotDecodeStatus.corrupt,
          );
        }
      }
    }
    if (_hasCycle(byId)) {
      return const DecodedLocalAiSnapshot(
        status: LocalAiSnapshotDecodeStatus.corrupt,
      );
    }

    final cascade = <String, Object?>{
      for (final e in cascadeRaw.entries) e.key.toString(): e.value,
    };

    return DecodedLocalAiSnapshot(
      status: LocalAiSnapshotDecodeStatus.ok,
      draftId: draftId,
      revision: revision,
      savedAt: savedAt,
      autoRerunEnabled: autoRerun,
      cascade: cascade,
      tasks: List.unmodifiable(entries),
    );
  }

  static LocalAiBackgroundKind? _parseKind(Object? name) {
    if (name is! String) return null;
    for (final k in LocalAiBackgroundKind.values) {
      if (k.name == name) return k;
    }
    return null;
  }

  static LocalAiTaskState? _parseState(Object? name) {
    if (name is! String) return null;
    for (final s in LocalAiTaskState.values) {
      if (s.name == name) return s;
    }
    return null;
  }

  static bool _hasCycle(Map<String, DecodedLocalAiTaskEntry> byId) {
    final visiting = <String>{};
    final visited = <String>{};
    bool dfs(String id) {
      if (visiting.contains(id)) return true;
      if (visited.contains(id)) return false;
      visiting.add(id);
      final node = byId[id];
      if (node != null) {
        for (final dep in node.dependencyRecordIds) {
          if (dfs(dep)) return true;
        }
      }
      visiting.remove(id);
      visited.add(id);
      return false;
    }

    for (final id in byId.keys) {
      if (dfs(id)) return true;
    }
    return false;
  }

  /// Prunes oldest superseded or canceled/discarded records that are not
  /// referenced as dependencies by any remaining record, enforcing the
  /// 200-task and 2 MiB JSON limits. Returns null if limits cannot be met.
  static String? encodeWithLimits(Map<String, Object?> snapshot) {
    final copy = Map<String, Object?>.from(snapshot);
    final rawTasks = copy['tasks'];
    final tasks = rawTasks is List
        ? List<Map<String, Object?>>.from(
            rawTasks.map((e) => Map<String, Object?>.from(e as Map)),
          )
        : <Map<String, Object?>>[];
    copy['tasks'] = tasks;

    bool withinLimits(String encoded) =>
        tasks.length <= kLocalAiMaxPersistedTasks &&
        utf8.encode(encoded).length <= kLocalAiMaxPersistedBytes;

    var encoded = jsonEncode(copy);
    if (withinLimits(encoded)) return encoded;

    while (!withinLimits(encoded)) {
      final referenced = <String>{};
      for (final t in tasks) {
        final deps = t['dependencyRecordIds'];
        if (deps is List) {
          for (final d in deps) {
            if (d is String) referenced.add(d);
          }
        }
      }
      final removeIdx = tasks.indexWhere((t) {
        final id = t['recordId']?.toString() ?? '';
        if (referenced.contains(id)) return false;
        final superseded = t['supersededByRecordId'] != null;
        final state = t['state']?.toString();
        return superseded || state == 'canceled' || state == 'discarded';
      });
      if (removeIdx < 0) return null;
      tasks.removeAt(removeIdx);
      encoded = jsonEncode(copy);
    }
    return encoded;
  }
}

/// Session-scoped coordinator managing disk load, microtask-coalesced saves,
/// draft-switch protection, backup/corrupt recovery, and shutdown flush.
class LocalAiTaskPersistenceManager {
  LocalAiTaskPersistenceManager({required this.session}) {
    _controller = LocalAiBackgroundTaskRegistry.of(session);
    _controller.addListener(_onStateChanged);
    session.professional.effectDependencyCascade.addListener(_onStateChanged);
  }

  final DesktopWorkbenchSession session;
  late final LocalAiBackgroundTaskController _controller;

  String? _activeDraftId;
  int _activeGeneration = 0;
  int _openEpoch = 0;
  int _revision = 0;
  bool _loaded = false;
  bool _writeBlocked = false;
  bool _saveScheduled = false;
  bool _disposed = false;
  Future<void> _serialWrite = Future<void>.value();

  final Map<String, String> _lastSavedCanonicalByDraft = {};
  final Map<String, Map<String, Object?>> _lastDurableOrPendingSnapshotByDraft = {};
  final Map<String, String> _hashCache = {};

  LocalAiTaskStoragePort? get _storage => LocalAiTaskStorageRegistry.of(session);

  void _onStateChanged() {
    if (_disposed || !_loaded || _writeBlocked) return;
    final draftId = _activeDraftId;
    if (draftId == null) return;
    if (session.boundDraftId != draftId ||
        session.projectGeneration != _activeGeneration) {
      return;
    }
    _capturePendingSnapshot(draftId);
    if (_saveScheduled) return;
    _saveScheduled = true;
    scheduleMicrotask(() {
      _saveScheduled = false;
      if (_disposed || !_loaded || _writeBlocked) return;
      if (_activeDraftId != draftId ||
          session.boundDraftId != draftId ||
          session.projectGeneration != _activeGeneration) {
        return;
      }
      unawaited(_writeDraftSnapshot(draftId));
    });
  }

  void _capturePendingSnapshot(String draftId) {
    final savedAt = session.backgroundSchedulerClock().toUtc().toIso8601String();
    final snap = _controller.encodeSnapshot(
      draftId: draftId,
      revision: _revision + 1,
      savedAtIso: savedAt,
    );
    _lastDurableOrPendingSnapshotByDraft[draftId] = snap;
  }

  /// Flushes the currently active draft's pre-switch snapshot BEFORE
  /// [DesktopWorkbenchSession.bindDraft] mutates project identity.
  /// Returns false when a disk write failed and the caller should stay on the
  /// current draft.
  Future<bool> flushBeforeDraftSwitch() async {
    if (_disposed) return true;
    final draftId = _activeDraftId;
    if (draftId == null || !_loaded || _writeBlocked || _storage == null) {
      _activeDraftId = null;
      _loaded = false;
      return true;
    }
    if (session.boundDraftId == draftId &&
        session.projectGeneration == _activeGeneration) {
      _capturePendingSnapshot(draftId);
    }
    final ok = await _writeDraftSnapshot(draftId);
    if (ok) {
      // Unbind write handle so subsequent _syncProjectIdentity() discarding
      // cannot overwrite the saved snapshot on disk.
      _activeDraftId = null;
      _loaded = false;
    }
    return ok;
  }

  /// Marks that project JSON failed to restore; preserves existing task
  /// snapshot on disk without overwriting.
  void markProjectRestoreFailed(String draftId) {
    _openEpoch++;
    _activeDraftId = draftId;
    _activeGeneration = session.projectGeneration;
    _loaded = true;
    _writeBlocked = true;
    _controller.setPersistenceState(
      errorCode: 'LOCAL_AI_PROJECT_RESTORE_FAILED',
      readOnly: true,
      canArchiveCorrupt: false,
    );
  }

  /// Loads and verifies persisted tasks + upstream cascade artifacts for
  /// [draftId] after project content has been restored.
  Future<void> openDraft(String draftId) async {
    if (_disposed) return;
    if (_loaded &&
        !_writeBlocked &&
        _activeDraftId == draftId &&
        _activeGeneration == session.projectGeneration &&
        _controller.persistenceErrorCode == null) {
      return;
    }

    final epoch = ++_openEpoch;
    final startGeneration = session.projectGeneration;
    _activeDraftId = draftId;
    _activeGeneration = startGeneration;
    _loaded = false;
    _writeBlocked = false;

    final port = _storage;
    if (port == null) {
      _loaded = true;
      _controller.setRestoring(false);
      _controller.setPersistenceState(
        errorCode: null,
        readOnly: false,
        canArchiveCorrupt: false,
      );
      return;
    }

    _controller.setRestoring(true);
    String? raw;
    try {
      raw = await port.read(draftId: draftId);
    } catch (_) {
      raw = null;
    }

    if (_isStaleLoad(epoch, draftId, startGeneration)) return;

    if (raw == null || raw.trim().isEmpty) {
      _loaded = true;
      _revision = 0;
      _controller.setRestoring(false);
      _controller.setPersistenceState(
        errorCode: null,
        readOnly: false,
        canArchiveCorrupt: false,
      );
      return;
    }

    var decoded = LocalAiTaskSnapshotCodec.decode(
      raw,
      expectedDraftId: draftId,
    );
    var restoredFromBackup = false;

    if (decoded.status == LocalAiSnapshotDecodeStatus.newerVersion) {
      _loaded = true;
      _writeBlocked = true;
      _controller.setRestoring(false);
      _controller.setPersistenceState(
        errorCode: 'LOCAL_AI_PERSIST_NEWER_VERSION',
        readOnly: true,
        canArchiveCorrupt: false,
      );
      return;
    }

    if (decoded.status == LocalAiSnapshotDecodeStatus.corrupt) {
      if (port is LocalAiTaskBackupPort) {
        String? bak;
        try {
          bak = await (port as LocalAiTaskBackupPort).readBackup(
            draftId: draftId,
          );
        } catch (_) {
          bak = null;
        }
        if (_isStaleLoad(epoch, draftId, startGeneration)) return;
        if (bak != null && bak.trim().isNotEmpty) {
          final bakDecoded = LocalAiTaskSnapshotCodec.decode(
            bak,
            expectedDraftId: draftId,
          );
          if (bakDecoded.status == LocalAiSnapshotDecodeStatus.ok) {
            decoded = bakDecoded;
            restoredFromBackup = true;
          }
        }
      }
      if (decoded.status != LocalAiSnapshotDecodeStatus.ok) {
        _loaded = true;
        _writeBlocked = true;
        _controller.setRestoring(false);
        _controller.setPersistenceState(
          errorCode: 'LOCAL_AI_PERSIST_CORRUPT',
          readOnly: true,
          canArchiveCorrupt: true,
        );
        return;
      }
    }

    // Check all referenced cascade & task artifact files asynchronously.
    final cascadeChecks = <String, String>{};
    final taskChecks = <String, LocalAiFileCheck>{};
    final pathsToCheck = <String, String?>{};

    final fxList = decoded.cascade['effectChainArtifacts'];
    if (fxList is List) {
      for (final item in fxList) {
        if (item is Map && item['path'] is String) {
          final p = item['path'] as String;
          if (p.isNotEmpty) {
            pathsToCheck[p] = item['sha256'] as String?;
          }
        }
      }
    }
    final nodeList = decoded.cascade['nodes'];
    if (nodeList is List) {
      for (final item in nodeList) {
        if (item is Map && item['artifactPath'] is String) {
          final p = item['artifactPath'] as String;
          if (p.isNotEmpty) {
            pathsToCheck[p] = item['artifactSha256'] as String?;
          }
        }
      }
    }
    for (final t in decoded.tasks) {
      for (final a in t.artifacts) {
        if (a.path.isNotEmpty) {
          pathsToCheck[a.path] = a.sha256Hex.isEmpty ? null : a.sha256Hex;
        }
      }
    }

    for (final entry in pathsToCheck.entries) {
      final res = await port.checkArtifact(entry.key, entry.value);
      if (_isStaleLoad(epoch, draftId, startGeneration)) return;
      taskChecks[entry.key] = res;
      cascadeChecks[entry.key] = res.name;
    }

    if (_isStaleLoad(epoch, draftId, startGeneration)) return;

    // 1. Restore cascade preference & upstream artifacts first.
    final cascade = session.professional.effectDependencyCascade;
    cascade.restoreAutoRerunEnabled(decoded.autoRerunEnabled);
    cascade.restorePersistentSnapshot(decoded.cascade, cascadeChecks);

    // 2. Restore local AI tasks against the restored cascade.
    _revision = decoded.revision;
    _controller.applyRestoredSnapshot(
      decoded,
      taskChecks,
      restoredFromBackup: restoredFromBackup,
    );

    _loaded = true;
    _writeBlocked = false;
    _controller.setRestoring(false);
    _controller.setPersistenceState(
      errorCode: null,
      readOnly: false,
      canArchiveCorrupt: false,
    );
    _lastSavedCanonicalByDraft[draftId] = _canonicalWithoutMeta(
      _controller.encodeSnapshot(
        draftId: draftId,
        revision: 0,
        savedAtIso: '',
      ),
    );
  }

  bool _isStaleLoad(int epoch, String draftId, int startGeneration) =>
      _disposed ||
      session.isDisposed ||
      epoch != _openEpoch ||
      session.boundDraftId != draftId ||
      session.projectGeneration != startGeneration;

  Future<bool> _writeDraftSnapshot(String draftId) {
    final completer = Completer<bool>();
    _serialWrite = _serialWrite.then((_) async {
      final ok = await _performWrite(draftId);
      if (!completer.isCompleted) completer.complete(ok);
    });
    return completer.future;
  }

  Future<bool> _performWrite(String draftId) async {
    final port = _storage;
    if (port == null || _writeBlocked) return true;
    final snap = _lastDurableOrPendingSnapshotByDraft[draftId];
    if (snap == null) return true;

    // Enrich cascade artifact paths with cached SHA-256 digests.
    await _enrichCascadeHashes(snap, port);

    final canonical = _canonicalWithoutMeta(snap);
    if (_lastSavedCanonicalByDraft[draftId] == canonical) {
      return true;
    }

    final toWrite = Map<String, Object?>.from(snap)
      ..['revision'] = ++_revision
      ..['savedAt'] = session.backgroundSchedulerClock().toUtc().toIso8601String();

    final encoded = LocalAiTaskSnapshotCodec.encodeWithLimits(toWrite);
    if (encoded == null) {
      _controller.setPersistenceState(
        errorCode: 'LOCAL_AI_PERSIST_LIMIT',
        readOnly: false,
        canArchiveCorrupt: false,
      );
      return false;
    }

    try {
      await port.write(draftId: draftId, jsonText: encoded);
      _lastSavedCanonicalByDraft[draftId] = canonical;
      if (_controller.persistenceErrorCode == 'LOCAL_AI_PERSIST_WRITE_FAILED' ||
          _controller.persistenceErrorCode == 'LOCAL_AI_PERSIST_LIMIT') {
        _controller.setPersistenceState(
          errorCode: null,
          readOnly: false,
          canArchiveCorrupt: false,
        );
      }
      return true;
    } catch (_) {
      _controller.setPersistenceState(
        errorCode: 'LOCAL_AI_PERSIST_WRITE_FAILED',
        readOnly: false,
        canArchiveCorrupt: false,
      );
      return false;
    }
  }

  Future<void> _enrichCascadeHashes(
    Map<String, Object?> snap,
    LocalAiTaskStoragePort port,
  ) async {
    final cascadeRaw = snap['cascade'];
    if (cascadeRaw is! Map) return;
    final fxList = cascadeRaw['effectChainArtifacts'];
    if (fxList is List) {
      for (final item in fxList) {
        if (item is Map && item['path'] is String) {
          final p = item['path'] as String;
          if (p.isNotEmpty) {
            final h = _hashCache[p] ?? await port.hashFile(p);
            if (h != null) {
              _hashCache[p] = h;
              item['sha256'] = h;
            }
          }
        }
      }
    }
    final nodes = cascadeRaw['nodes'];
    if (nodes is List) {
      for (final item in nodes) {
        if (item is Map && item['artifactPath'] is String) {
          final p = item['artifactPath'] as String;
          if (p.isNotEmpty) {
            final h = _hashCache[p] ?? await port.hashFile(p);
            if (h != null) {
              _hashCache[p] = h;
              item['artifactSha256'] = h;
            }
          }
        }
      }
    }
  }

  String _canonicalWithoutMeta(Map<String, Object?> snap) {
    final copy = Map<String, Object?>.from(snap)
      ..remove('revision')
      ..remove('savedAt');
    return jsonEncode(copy);
  }

  Future<bool> flush() async {
    if (_disposed) return true;
    final draftId = _activeDraftId;
    if (draftId == null || !_loaded || _writeBlocked) return true;
    if (session.boundDraftId == draftId &&
        session.projectGeneration == _activeGeneration) {
      _capturePendingSnapshot(draftId);
    }
    return _writeDraftSnapshot(draftId);
  }

  Future<bool> retrySave() => flush();

  Future<void> archiveCorruptAndStartFresh() async {
    if (_disposed) return;
    final draftId = _activeDraftId;
    final port = _storage;
    if (draftId == null || port == null) return;
    if (port is LocalAiTaskBackupPort) {
      await (port as LocalAiTaskBackupPort).archiveCorrupt(draftId: draftId);
    }
    _writeBlocked = false;
    _loaded = true;
    _revision = 0;
    _lastSavedCanonicalByDraft.remove(draftId);
    _controller.clearAllForFreshStart();
    _controller.setPersistenceState(
      errorCode: null,
      readOnly: false,
      canArchiveCorrupt: false,
    );
    _capturePendingSnapshot(draftId);
    await _writeDraftSnapshot(draftId);
  }

  Future<void> detach() async {
    if (_disposed) return;
    final draftId = _activeDraftId;
    if (draftId != null && _loaded && !_writeBlocked) {
      if (!session.isDisposed &&
          session.boundDraftId == draftId &&
          session.projectGeneration == _activeGeneration) {
        _capturePendingSnapshot(draftId);
      }
    }
    _disposed = true;
    _controller.removeListener(_onStateChanged);
    if (!session.isDisposed) {
      session.professional.effectDependencyCascade.removeListener(
        _onStateChanged,
      );
    }
    if (draftId != null && _loaded && !_writeBlocked) {
      await _writeDraftSnapshot(draftId);
    }
    LocalAiBackgroundTaskRegistry.release(session);
  }
}

abstract final class LocalAiTaskPersistenceRegistry {
  static final Expando<LocalAiTaskPersistenceManager> _managers =
      Expando<LocalAiTaskPersistenceManager>('localAiTaskPersistence');

  static LocalAiTaskPersistenceManager of(DesktopWorkbenchSession session) {
    final existing = _managers[session];
    if (existing != null && !existing._disposed) return existing;
    final created = LocalAiTaskPersistenceManager(session: session);
    _managers[session] = created;
    return created;
  }

  static LocalAiTaskPersistenceManager? peek(DesktopWorkbenchSession session) =>
      _managers[session];
}
