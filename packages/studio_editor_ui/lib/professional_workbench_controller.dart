/// Web-safe adapters for real engine calls and session-atomic history.
library;

import 'dart:async' show Completer, unawaited;
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show visibleForTesting;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_model_runtime/studio_model_runtime.dart' as runtime;
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_color_hdr/studio_color_hdr.dart' as color;
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart' as prefab;

import 'effect_dependency_cascade.dart';
import 'professional_nle_adapter.dart';
import 'reachable_document_clip_ids.dart';
import 'workbench_session.dart';

typedef ProfessionalPcmLoader = Future<audio.AudioBuffer?> Function(
  MediaCacheSource source,
);

/// Shared web-safe wrapper: parse `audio.gainDb` curve and map
/// [motion.ClipMotionMaskException] to [StudioException]
/// (`CLIP_MOTION_CURVE_INVALID`).
motion.KeyframeTrack? parseMappedClipAudioGainCurve(Object? rawConfig) {
  try {
    return motion.parseClipAudioGainCurve(rawConfig);
  } on motion.ClipMotionMaskException catch (e) {
    throw StudioException(e.code, e.detail ?? '');
  }
}

/// Shared web-safe wrapper: extract non-identity `audio.gainDb` curves from
/// `professionalData['clips']` and map [motion.ClipMotionMaskException] to
/// [StudioException] (`CLIP_MOTION_CURVE_INVALID`).
Map<String, Map<String, dynamic>>? extractMappedClipAudioGainCurvesByClipId(
  Object? rawClips, {
  Set<String>? clipIds,
}) {
  try {
    return motion.extractClipAudioGainCurvesByClipId(
      rawClips,
      clipIds: clipIds,
    );
  } on motion.ClipMotionMaskException catch (e) {
    throw StudioException(e.code, e.detail ?? '');
  }
}

/// Shared web-safe wrapper: parse clip adjustment layer config and map
/// [motion.ClipAdjustmentLayerException] to [StudioException]
/// (`CLIP_ADJUSTMENT_LAYER_INVALID`).
motion.ClipAdjustmentLayerSpec parseMappedClipAdjustmentLayerSpec(
  Map<String, dynamic> rawConfig,
) {
  try {
    return motion.parseClipAdjustmentLayerSpec(rawConfig);
  } on motion.ClipAdjustmentLayerException catch (e) {
    throw StudioException(e.code, e.detail ?? '');
  }
}

/// Shared web-safe wrapper: parse clip retime config and map
/// [motion.ClipRetimeException] to [StudioException] (`CLIP_RETIME_INVALID`).
motion.ClipRetimeSpec parseMappedClipRetimeSpec(
  Map<String, dynamic> rawConfig,
) {
  try {
    return motion.parseClipRetimeSpec(rawConfig);
  } on motion.ClipRetimeException catch (e) {
    throw StudioException(e.code, e.detail ?? '');
  }
}

/// Canonical fingerprint of audio bus topology + audio track busIds from a
/// ProjectDocument JSON map (used by monitor play re-prepare fingerprinting).
String programAudioBusGraphFingerprint(Map<String, dynamic> projectJson) {
  final rawBuses = projectJson['audioBuses'];
  final buses = <String>[];
  if (rawBuses is List) {
    final sorted = [
      for (final b in rawBuses)
        if (b is Map && b['id'] is String) Map<String, dynamic>.from(b),
    ]..sort((a, b) => (a['id'] as String).compareTo(b['id'] as String));
    for (final b in sorted) {
      final ins = [
        for (final i in (b['inputBusIds'] as List? ?? const [])) i.toString(),
      ]..sort();
      buses.add(
        '${b['id']}:${b['outputBusId'] ?? ''}:[${ins.join(',')}]:'
        'g=${b['gainDb']}:p=${b['pan']}:m=${b['muted']}:s=${b['solo']}',
      );
    }
  }
  final tracks = <String>[];
  final seqs = projectJson['sequences'];
  if (seqs is List && seqs.isNotEmpty && seqs.first is Map) {
    final rawTracks = (seqs.first as Map)['tracks'];
    if (rawTracks is List) {
      for (final t in rawTracks) {
        if (t is Map && t['kind'] == 'audio' && t['id'] is String) {
          tracks.add('${t['id']}=${t['busId'] ?? ''}');
        }
      }
      tracks.sort();
    }
  }
  return 'b=[${buses.join(';')}]|tb=[${tracks.join(',')}]';
}

/// Canonical fingerprint of extracted `audio.gainDb` curves map.
String programClipAudioGainCurvesFingerprint(
  Map<String, Map<String, dynamic>>? curvesByClipId,
) {
  if (curvesByClipId == null || curvesByClipId.isEmpty) return '';
  final keys = curvesByClipId.keys.toList()..sort();
  return [
    for (final k in keys) '$k=${jsonEncode(curvesByClipId[k])}',
  ].join('|');
}

/// Canonical fingerprint of extracted per-clip PEC retime (`pecReverse` /
/// `pecFreeze`) map.
String programClipRetimeFingerprint(
  Map<String, Map<String, dynamic>>? retimeByClipId,
) {
  if (retimeByClipId == null || retimeByClipId.isEmpty) return '';
  final keys = retimeByClipId.keys.toList()..sort();
  return [
    for (final k in keys) '$k=${jsonEncode(retimeByClipId[k])}',
  ].join('|');
}

enum ProfessionalEditMode { select, ripple, roll, slip, slide }

/// One nested-timeline entry. Empty stack means the root sequence.
final class NestedEntryFrame {
  NestedEntryFrame({
    required this.sequenceId,
    required this.nestClipId,
    required this.pinnedVersion,
    required this.parentSequenceId,
    required this.enteredAtRevision,
    this.defaultLengthPolicy,
    this.workingCopy,
    this.originalDuration,
  });

  final String sequenceId;
  final String nestClipId;
  String pinnedVersion;
  final String parentSequenceId;
  String? defaultLengthPolicy;
  final BigInt enteredAtRevision;
  Map<String, dynamic>? workingCopy;
  String? originalDuration;
  final List<Map<String, dynamic>> localUndo = [];
  final List<Map<String, dynamic>> localRedo = [];
}

final class ColorWheelGroupSpec {
  const ColorWheelGroupSpec({
    required this.group,
    required this.label,
    required this.defaultMaster,
    required this.min,
    required this.max,
    required this.chromaAmplitude,
    this.step = 0.01,
  });

  final String group;
  final String label;
  final double defaultMaster;
  final double min;
  final double max;
  final double chromaAmplitude;
  final double step;

  /// Fixed channel direction unit vectors (+x right, +y up; 0° along +x):
  /// R at 90° (0, 1), G at 210° (-sqrt(3)/2, -1/2), B at 330° (sqrt(3)/2, -1/2).
  static const double dirRx = 0.0;
  static const double dirRy = 1.0;
  static const double dirGx = -0.8660254037844386;
  static const double dirGy = -0.5;
  static const double dirBx = 0.8660254037844386;
  static const double dirBy = -0.5;

  static const ColorWheelGroupSpec lift = ColorWheelGroupSpec(
    group: 'lift',
    label: 'Lift',
    defaultMaster: 0.0,
    min: -0.2,
    max: 0.2,
    chromaAmplitude: 0.2,
  );

  static const ColorWheelGroupSpec gamma = ColorWheelGroupSpec(
    group: 'gamma',
    label: 'Gamma',
    defaultMaster: 1.0,
    min: 0.2,
    max: 2.0,
    chromaAmplitude: 0.4,
  );

  static const ColorWheelGroupSpec gain = ColorWheelGroupSpec(
    group: 'gain',
    label: 'Gain',
    defaultMaster: 1.0,
    min: 0.0,
    max: 2.0,
    chromaAmplitude: 0.4,
  );

  static const List<ColorWheelGroupSpec> all = [lift, gamma, gain];

  static ColorWheelGroupSpec byGroup(String group) => switch (group) {
    'lift' => lift,
    'gamma' => gamma,
    'gain' => gain,
    _ => throw ArgumentError.value(group, 'group', 'Unknown color wheel group'),
  };

  /// Converts a drag vector (dx, dy) normalized to unit wheel radius
  /// (+x right, +y up) into per-channel chroma offsets.
  /// Exact center yields (0, 0, 0). Outside the circle clamps rho to 1.
  ({double r, double g, double b}) offsetsFromWheelVector(
    double dx,
    double dy,
  ) {
    final len = math.sqrt(dx * dx + dy * dy);
    if (!len.isFinite || len == 0) {
      return (r: 0.0, g: 0.0, b: 0.0);
    }
    final rho = len > 1.0 ? 1.0 : len;
    final ux = dx / len;
    final uy = dy / len;
    return (
      r: rho * chromaAmplitude * (ux * dirRx + uy * dirRy),
      g: rho * chromaAmplitude * (ux * dirGx + uy * dirGy),
      b: rho * chromaAmplitude * (ux * dirBx + uy * dirBy),
    );
  }

  /// Restores the wheel dot position (+x right, +y up) from stored pre-clamp
  /// channel offsets. If restored vector length exceeds 1, clamps only the
  /// drawn dot to the unit circle without altering stored offsets.
  ({double x, double y}) wheelVectorFromOffsets({
    required double r,
    required double g,
    required double b,
  }) {
    final qR = r / chromaAmplitude;
    final qG = g / chromaAmplitude;
    final qB = b / chromaAmplitude;
    var vx = (2.0 / 3.0) * (qR * dirRx + qG * dirGx + qB * dirBx);
    var vy = (2.0 / 3.0) * (qR * dirRy + qG * dirGy + qB * dirBy);
    final len = math.sqrt(vx * vx + vy * vy);
    if (!len.isFinite || len == 0) {
      return (x: 0.0, y: 0.0);
    }
    if (len > 1.0) {
      vx /= len;
      vy /= len;
    }
    return (x: vx, y: vy);
  }
}


final class ProfessionalPixels {
  ProfessionalPixels(this.width, this.height, Uint8List bytes)
    : rgba = Uint8List.fromList(bytes) {
    if (width < 1 ||
        height < 1 ||
        width * height > 262144 ||
        rgba.length != width * height * 4) {
      throw ArgumentError('Invalid decoded frame');
    }
  }
  final int width, height;
  final Uint8List rgba;
}

/// Pinned on each product render job: the export-clone timeline fixed when
/// that job was enqueued. Later enqueue replaces the controller's single
/// [exportTimelineClone], so execution must read this job's pin.
const exportCloneTaskFixedTimelinePinKey = 'exportCloneTaskFixedTimeline';

/// Pinned on each product render job: media-bin URIs at enqueue.
/// Later relinks in the live bin must not change this job's program audio.
const exportMediaBinUriPinKey = 'exportMediaBinUriByAssetId';

/// Pinned on each product render job: fontRef → snapshot URI for caption fonts
/// fixed at enqueue (design 3.11 item 6 / 1.2 item 8).
const exportFontSnapshotUriPinKey = 'exportFontSnapshotUriByFontRef';

/// Copies local media-bin files into job-owned snapshot files at enqueue and
/// returns asset id → snapshot URI (design 3.9 item 2). Hosts that can touch
/// the filesystem (demo) inject this; the controller itself stays web-safe.
typedef ExportMediaSnapshotCopier = Map<String, String> Function(
  Map<String, String> uriByAssetId,
);

/// Copies caption font bytes into a job-owned store at enqueue and returns
/// fontRef → snapshot URI. Web hosts inject this without dart:io in this
/// library (design 3.11 item 6).
typedef ExportFontSnapshotCopier = Map<String, String> Function(
  List<String> fontRefs,
);

/// Active persistence mode for the render queue (D7 / P-025).
enum RenderQueueStorageMode {
  /// Native desktop saved project: `<projectRoot>/render_queue.json`.
  savedProjectFile,

  /// Native desktop unsaved project: `<appRoot>/unsaved-queues/<draftId>.json`.
  unsavedLocalTemp,

  /// Web browser localStorage: key `studio.renderQueue.<draftId>` (never indexedDB).
  webLocalStorage,

  /// Unsaved / unconfigured host: in-memory only.
  memoryOnly,
}

/// Host-injected persistence port for the render queue (no dart:io in studio_editor_ui).
abstract interface class RenderQueueStoragePort {
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  });

  Future<void> writeQueueJson({
    required String draftId,
    String? projectRoot,
    required String jsonText,
  });

  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  });

  RenderQueueStorageMode storageModeFor({String? projectRoot});
}

/// In-memory [RenderQueueStoragePort] for tests and non-IO hosts.
final class InMemoryRenderQueueStoragePort implements RenderQueueStoragePort {
  InMemoryRenderQueueStoragePort({this.isWeb = false});

  final bool isWeb;
  final Map<String, String> savedByProjectPath = {};
  final Map<String, String> unsavedByDraftId = {};
  final Map<String, String> webLocalStorage = {};

  String savedPathFor(String projectRoot) => '$projectRoot/render_queue.json';
  String webKeyFor(String draftId) => 'studio.renderQueue.$draftId';

  @override
  RenderQueueStorageMode storageModeFor({String? projectRoot}) {
    if (isWeb) return RenderQueueStorageMode.webLocalStorage;
    if (projectRoot != null && projectRoot.isNotEmpty) {
      return RenderQueueStorageMode.savedProjectFile;
    }
    return RenderQueueStorageMode.unsavedLocalTemp;
  }

  @override
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async {
    if (isWeb) {
      return webLocalStorage[webKeyFor(draftId)];
    }
    if (projectRoot != null && projectRoot.isNotEmpty) {
      final saved = savedByProjectPath[savedPathFor(projectRoot)];
      if (savedProjectOnly) return saved;
      return saved ?? unsavedByDraftId[draftId];
    }
    if (savedProjectOnly) return null;
    return unsavedByDraftId[draftId];
  }

  @override
  Future<void> writeQueueJson({
    required String draftId,
    String? projectRoot,
    required String jsonText,
  }) async {
    if (isWeb) {
      webLocalStorage[webKeyFor(draftId)] = jsonText;
      return;
    }
    if (projectRoot != null && projectRoot.isNotEmpty) {
      savedByProjectPath[savedPathFor(projectRoot)] = jsonText;
      return;
    }
    unsavedByDraftId[draftId] = jsonText;
  }

  @override
  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  }) async {
    if (isWeb || projectRoot.isEmpty) return false;
    final pending = unsavedByDraftId.remove(draftId);
    if (pending == null) return false;
    savedByProjectPath[savedPathFor(projectRoot)] = pending;
    return true;
  }
}

final class _LocalAiRunnerFailedException implements Exception {
  const _LocalAiRunnerFailedException(this.result);
  final Object result;
}

Float32List _mapSourceAtStereoPcmAtRate({
  required Float32List source,
  required int destFrames,
  required doc.Q duration,
  required doc.Q Function(doc.Q u) sourceAt,
  required int sampleRate,
}) {
  if (sampleRate < 1 || destFrames < 1 || source.length % 2 != 0) {
    throw const StudioException('AUDIO_PCM_INVALID');
  }
  final srcFrames = source.length ~/ 2;
  final out = Float32List(destFrames * 2);
  for (var i = 0; i < destFrames; i++) {
    final local = doc.Q.of(i, sampleRate);
    final u = local > duration ? duration : local;
    final sourceOffset = sourceAt(u);
    var srcIndex =
        doc.sampleIndex(sourceOffset, sampleRate, doc.Rounding.tiesToEven).toInt();
    if (srcIndex == srcFrames && srcFrames > 0) srcIndex = srcFrames - 1;
    if (srcIndex < 0 || srcIndex >= srcFrames) {
      throw const StudioException('AUDIO_PCM_INVALID');
    }
    out[i * 2] = source[srcIndex * 2];
    out[i * 2 + 1] = source[srcIndex * 2 + 1];
  }
  return out;
}

class ProfessionalWorkbenchController {
  ProfessionalWorkbenchController(this.session) {
    backgroundCoordinator = BackgroundTaskCoordinator(
      scheduler: session.backgroundScheduler,
      clock: () => session.backgroundSchedulerClock(),
    );
    invalidationBridge = ProjectInvalidationBridge(
      coordinator: backgroundCoordinator,
      smartRenderCache: cache,
      renderQueue: queue,
      staleExportJobIds: session.staleExportJobIds,
    );
    effectDependencyCascade = EffectDependencyCascadeController(
      session: session,
      controller: this,
    );
    session.addProjectChangeListener(_onSessionProjectChanged);
    session.addBackgroundSchedulerReconciler(
      backgroundCoordinator.reconcileWithScheduler,
    );
    session.addHistoryRestoreListener(_onSessionHistoryRestored);
    session.addListener(_handleMixerLufsProjectOrHistoryChange);
    backgroundCoordinator.addCompletionListener(_onBackgroundJobCompleted);
    queue.addListener(_onRenderQueueChanged);
  }

  /// B4: timeline content fingerprint captured when each background job
  /// completed, used to decide whether an Undo/Redo back to a prior state can
  /// reuse that job's cached artifact.
  final Map<String, String> _backgroundJobContentAtCompletion = {};
  final Map<String, String> _exportContentAtEnqueue = {};

  void _onBackgroundJobCompleted(
    BackgroundMediaJob job,
    BackgroundTaskRunResult result,
  ) {
    _backgroundJobContentAtCompletion[job.jobId] =
        session.backgroundContentFingerprintForKind(
          job.kind,
          prerenderScope: job.metadata['prerenderScope'],
        );
  }

  /// B4: after Undo/Redo, reuse cached background artifacts whose completion
  /// content matches the restored timeline (clears `stale`), and re-mark jobs
  /// whose completion content differs from the restored timeline. Exports are
  /// never auto re-rendered; only their stale marker follows the content.
  void _onSessionHistoryRestored() {
    final current = session.backgroundContentFingerprint();
    final scheduler = session.backgroundScheduler;
    final restore = <String, String>{};
    for (final job in scheduler.snapshot().jobs) {
      final at = _backgroundJobContentAtCompletion[job.jobId];
      if (at == null) continue;
      final currentForKind = session.backgroundContentFingerprintForKind(
        job.kind,
        prerenderScope: job.metadata['prerenderScope'],
      );
      if (at == currentForKind) {
        if (job.stale && invalidationBridge.hasCachedArtifact(job.fingerprint)) {
          restore[job.jobId] = job.fingerprint;
        }
      } else if (!job.stale &&
          job.status != BackgroundMediaJobStatus.canceled) {
        scheduler.markStale(job.jobId, reason: 'HISTORY_RESTORE_CONTENT_MISMATCH');
      }
    }
    if (restore.isNotEmpty) {
      invalidationBridge.restoreMatchingFingerprints(restore);
    }
    for (final export in queue.jobs) {
      final at = _exportContentAtEnqueue[export.id];
      if (at == null) continue;
      if (at == current) {
        session.staleExportJobIds.remove(export.id);
      } else {
        session.staleExportJobIds.add(export.id);
      }
    }
    _handleMixerLufsProjectOrHistoryChange();
    effectDependencyCascade.onHistoryRestored();
  }

  final DesktopWorkbenchSession session;
  late final BackgroundTaskCoordinator backgroundCoordinator;
  late final ProjectInvalidationBridge invalidationBridge;
  late final EffectDependencyCascadeController effectDependencyCascade;

  /// Inject a desktop [EffectChainProcessor]; Web leaves this null (honest unavailable).
  void setEffectChainProcessor(EffectChainProcessor? processor) {
    effectDependencyCascade.setProcessor(processor);
  }

  void _onSessionProjectChanged(ProjectChangeInput change) {
    invalidationBridge.propagateChange(change);
    effectDependencyCascade.onProjectChanged(change);
    _handleMixerLufsProjectOrHistoryChange();
  }

  /// Register real production [BackgroundTaskRunner]s on [backgroundCoordinator]
  /// for native hosts (R4 §3.1). Missing/Web runners remain explicitly unavailable.
  void registerProductionRunners({
    BackgroundTaskRunner? sourceProbeRunner,
    BackgroundTaskRunner? filmstripRunner,
    BackgroundTaskRunner? waveformRunner,
    BackgroundTaskRunner? highResProxyRunner,
    BackgroundTaskRunner? smartPreRenderRunner,
    BackgroundTaskRunner? captionDeliveryRunner,
    BackgroundTaskRunner? projectArchiveRunner,
  }) {
    if (sourceProbeRunner != null) {
      backgroundCoordinator.registerRunner(
        BackgroundTaskKind.sourceProbe,
        sourceProbeRunner,
      );
    }
    if (filmstripRunner != null) {
      backgroundCoordinator.registerRunner(
        BackgroundTaskKind.filmstrip,
        filmstripRunner,
      );
    }
    if (waveformRunner != null) {
      backgroundCoordinator.registerRunner(
        BackgroundTaskKind.waveform,
        waveformRunner,
      );
    }
    if (highResProxyRunner != null) {
      backgroundCoordinator.registerRunner(
        BackgroundTaskKind.highResProxy,
        highResProxyRunner,
      );
    }
    if (smartPreRenderRunner != null) {
      backgroundCoordinator.registerRunner(
        BackgroundTaskKind.smartPreRender,
        smartPreRenderRunner,
      );
    }
    if (captionDeliveryRunner != null) {
      backgroundCoordinator.registerRunner(
        BackgroundTaskKind.captionDelivery,
        captionDeliveryRunner,
      );
    }
    if (projectArchiveRunner != null) {
      backgroundCoordinator.registerRunner(
        BackgroundTaskKind.projectArchive,
        projectArchiveRunner,
      );
    }
  }

  /// One-click re-enqueue for a stale export job: enqueues a fresh job with the
  /// same preset & outputSelection and clears stale markers without dialogs.
  String reEnqueueStaleExport(String staleJobId) {
    final oldJob = queue.job(staleJobId);
    final preset = oldJob?.preset ?? exchange.ExportPreset.h264;
    final selection =
        oldJob?.outputSelection ?? const exchange.ExportOutputSelection.raw();
    final newId = enqueue(preset, outputSelection: selection);
    invalidationBridge.markExportReenqueued(
      replacedJobId: staleJobId,
      newJobId: newId,
    );
    session.refreshUi();
    return newId;
  }

  /// Dismiss a stale export marker without re-enqueuing.
  void dismissStaleExport(String staleJobId) {
    invalidationBridge.dismissStaleExport(staleJobId);
    session.refreshUi();
  }

  /// Optional enqueue-time snapshot copier. Null: pin the live media-bin URI
  /// map when [requireExportMediaSnapshot] is false. Web sets the require flag
  /// and injects a byte-store copier (design 3.11 item 6).
  ExportMediaSnapshotCopier? exportMediaSnapshotCopier;

  /// When true, enqueue refuses unless [exportMediaSnapshotCopier] produces a
  /// non-empty snapshot URI for every live media-bin asset. Copy failure is
  /// honest — never fall back to a live URI that can be rewritten later.
  bool requireExportMediaSnapshot = false;

  /// Optional font snapshot copier (fontRef → snapshot URI).
  ExportFontSnapshotCopier? exportFontSnapshotCopier;

  /// When true, enqueue refuses unless every [exportCaptionFontRefs] entry is
  /// snapshotted (design 3.11 item 6 / 1.2 item 8).
  bool requireExportFontSnapshot = false;

  /// Caption fontRefs that must be fixed into the export task when
  /// [requireExportFontSnapshot] is true.
  List<String> exportCaptionFontRefs = const [];

  /// Media-bin URI map pinned on a new export job.
  Map<String, String> _mediaBinUrisToPinAtEnqueue() {
    final live = {...session.originalMediaBinUriByAssetId};
    final copier = exportMediaSnapshotCopier;
    if (requireExportMediaSnapshot) {
      if (copier == null) {
        throw const StudioException('EXPORT_MEDIA_SNAPSHOT_REQUIRED');
      }
      late final Map<String, String> copied;
      try {
        copied = copier(Map<String, String>.unmodifiable(live));
      } catch (_) {
        throw const StudioException('EXPORT_MEDIA_SNAPSHOT_FAILED');
      }
      final out = <String, String>{};
      for (final e in live.entries) {
        final snap = copied[e.key];
        if (snap == null || snap.isEmpty) {
          throw const StudioException('EXPORT_MEDIA_SNAPSHOT_FAILED');
        }
        out[e.key] = snap;
      }
      return out;
    }
    if (copier == null) return live;
    Map<String, String> copied;
    try {
      copied = copier(Map<String, String>.unmodifiable(live));
    } catch (_) {
      return live;
    }
    return {
      for (final e in live.entries)
        e.key: (copied[e.key] != null && copied[e.key]!.isNotEmpty)
            ? copied[e.key]!
            : e.value,
    };
  }

  /// Font refs for this enqueue: explicit list, else project fontRefs/captionFonts.
  List<String> _captionFontRefsForEnqueue() {
    if (exportCaptionFontRefs.isNotEmpty) return [...exportCaptionFontRefs];
    final doc = workbenchProgramDocument?.call() ?? _nleDocumentIfPresent();
    if (doc == null) return const [];
    final project = doc.toJson();
    final out = <String>{};
    for (final key in const ['fontRefs', 'captionFonts']) {
      final raw = project[key];
      if (raw is! List) continue;
      for (final f in raw) {
        final s = f.toString();
        if (s.isNotEmpty) out.add(s);
      }
    }
    return out.toList();
  }

  Map<String, String> _fontSnapshotUrisToPinAtEnqueue() {
    final refs = _captionFontRefsForEnqueue();
    if (!requireExportFontSnapshot) return const {};
    if (refs.isEmpty) return const {};
    final copier = exportFontSnapshotCopier;
    if (copier == null) {
      throw const StudioException('EXPORT_FONT_SNAPSHOT_FAILED');
    }
    late final Map<String, String> copied;
    try {
      copied = copier(List<String>.unmodifiable(refs));
    } catch (_) {
      throw const StudioException('EXPORT_FONT_SNAPSHOT_FAILED');
    }
    final out = <String, String>{};
    for (final ref in refs) {
      final snap = copied[ref];
      if (snap == null || snap.isEmpty) {
        throw const StudioException('EXPORT_FONT_SNAPSHOT_FAILED');
      }
      out[ref] = snap;
    }
    return out;
  }


  /// Design 3.11 item 2: job-result durationUs is the pinned sequence program
  /// duration, not [session.timelineDurationUs] (which pads the ruler to ≥10s).
  int _sequenceProgramDurationUsForJob(exchange.RenderJob job) {
    final fixed = _exportProjectDocumentForJob(job);
    if (fixed != null) {
      final sequences = fixed['sequences'];
      if (sequences is List && sequences.isNotEmpty) {
        final seq = sequences.first;
        if (seq is Map) {
          final durRaw = seq['duration'];
          if (durRaw is Map) {
            final dur = doc.Q.fromJson(Map<String, dynamic>.from(durRaw));
            final us =
                doc.sampleIndex(dur, 1000000, doc.Rounding.tiesToEven).toInt();
            if (us >= 0) return us;
          }
        }
      }
    }
    // No pinned project: fall back to content end without inventing ruler pad.
    var maxEnd = 0;
    for (final clip in session.clips) {
      if (clip.endUs > maxEnd) maxEnd = clip.endUs;
    }
    return maxEnd;
  }

  String inspectorTab = "";
  String? pendingInspectorTab;
  String? pendingLeaveLabel;
  void Function()? _pendingLeaveAction;
  bool _sliderOwnsSession = false;
  bool _mobileDrawerSessionActive = false;

  /// Pure demo / diagnostic / unexecuted planning results kept in controller
  /// memory rather than persisted project data or Undo/Redo history.
  final Map<String, Map<String, dynamic>> demoPlanningMemory = {};

  void _storeDemoOrPlanningState(
    String key,
    Map<String, dynamic> payload, {
    required String message,
  }) {
    demoPlanningMemory[key] = Map<String, dynamic>.from(payload);
    session.professionalStatus(message);
  }

  bool get isMobileDrawerSessionActive =>
      _mobileDrawerSessionActive && session.hasActivePanelSession;

  bool get hasPendingPanelLeave =>
      _pendingLeaveAction != null ||
      (pendingInspectorTab != null && pendingInspectorTab!.isNotEmpty);

  void selectInspector(String tab) {
    if (session.hasActivePanelSession && _mobileDrawerSessionActive) {
      pendingInspectorTab = null;
      pendingLeaveLabel = null;
      _pendingLeaveAction = null;
      inspectorTab = tab;
      status("检查器：$tab");
      return;
    }
    if (session.hasActivePanelSession &&
        session.activePanelSessionHasChanges &&
        tab != inspectorTab) {
      pendingInspectorTab = tab;
      status('切换至「$tab」前请先应用或取消当前面板修改');
      return;
    }
    pendingInspectorTab = null;
    inspectorTab = tab;
    status("检查器：$tab");
  }

  /// Auto-start (or continue) the single outer mobile drawer panel session
  /// from an event callback (never from build()).
  void openMobileDrawerSession({required String tab}) {
    pendingInspectorTab = null;
    pendingLeaveLabel = null;
    _pendingLeaveAction = null;
    inspectorTab = tab;
    if (!session.hasActivePanelSession) {
      _mobileDrawerSessionActive = true;
      session.beginPanelSession(label: tab.isEmpty ? '基础' : tab);
    } else {
      _mobileDrawerSessionActive = true;
      status("检查器：$tab");
    }
  }

  /// Unified leave guard for closing drawer, switching category/export/settings,
  /// switching project, or going back to hub.
  bool requestLeavePanelSession({
    required String destinationLabel,
    required void Function() onLeave,
  }) {
    if (!session.hasActivePanelSession) {
      pendingLeaveLabel = null;
      _pendingLeaveAction = null;
      _mobileDrawerSessionActive = false;
      onLeave();
      return true;
    }
    if (!session.activePanelSessionHasChanges) {
      _sliderOwnsSession = false;
      _mobileDrawerSessionActive = false;
      pendingInspectorTab = null;
      pendingLeaveLabel = null;
      _pendingLeaveAction = null;
      session.cancelPanelSession();
      onLeave();
      return true;
    }
    pendingLeaveLabel = destinationLabel;
    _pendingLeaveAction = onLeave;
    status('离开至「$destinationLabel」前请先应用并离开或取消并离开');
    session.refreshUi();
    return false;
  }

  /// Open an inspector tab with an active CapCut-aligned panel edit session.
  void openPanelSession(String tab) {
    pendingInspectorTab = null;
    pendingLeaveLabel = null;
    _pendingLeaveAction = null;
    _mobileDrawerSessionActive = false;
    inspectorTab = tab;
    if (!session.hasActivePanelSession) {
      session.beginPanelSession(label: tab);
    } else {
      status("检查器：$tab");
    }
  }

  bool applyPanelSessionAndContinue() {
    _sliderOwnsSession = false;
    _mobileDrawerSessionActive = false;
    final committed = session.applyPanelSession();
    final leave = _pendingLeaveAction;
    _pendingLeaveAction = null;
    pendingLeaveLabel = null;
    final next = pendingInspectorTab;
    pendingInspectorTab = null;
    if (leave != null) {
      leave();
    } else if (next != null) {
      inspectorTab = next;
      status("检查器：$next");
    }
    return committed;
  }

  void cancelPanelSessionAndContinue() {
    _sliderOwnsSession = false;
    _mobileDrawerSessionActive = false;
    session.cancelPanelSession();
    final leave = _pendingLeaveAction;
    _pendingLeaveAction = null;
    pendingLeaveLabel = null;
    final next = pendingInspectorTab;
    pendingInspectorTab = null;
    if (leave != null) {
      leave();
    } else if (next != null) {
      inspectorTab = next;
      status("检查器：$next");
    }
  }

  void beginSliderGesture(String key) {
    if (!session.hasActivePanelSession) {
      session.beginPanelSession(label: 'slider:$key');
      _sliderOwnsSession = true;
    } else {
      session.beginPanelLocalGroup();
    }
  }

  void endSliderGesture() {
    if (_sliderOwnsSession) {
      _sliderOwnsSession = false;
      session.applyPanelSession();
    } else if (session.hasActivePanelSession) {
      session.endPanelLocalGroup();
    }
  }

  FilmstripCachePort? filmstripCache;
  ProfessionalPcmLoader? pcmLoader;
  final Map<String, ProfessionalPixels> pixels = {};
  final Map<String, audio.AudioBuffer> pcm = {};
  final queue = exchange.RenderQueueManager();
  final cache = exchange.SmartRenderCache();
  final Map<String, exchange.CacheLookup> jobCache = {};
  final Map<String, exchange.RenderExecutionResult> jobResults = {};
  final Set<String> _cancelRequested = {};
  exchange.RenderJobExecutor renderExecutor =
      const exchange.UnavailableRenderExecutor();
  exchange.RenderPayloadExists? renderPayloadExists;
  String? renderOutputDirectory;
  RenderQueueStoragePort? renderQueueStorage;
  bool isWebHost = false;
  final Set<String> interruptedJobIds = {};
  final Set<String> _clearedJobIds = {};
  bool _restoringRenderQueue = false;
  bool _renderQueuePersistSuspended = false;
  bool _renderQueuePersistDirtyWhileSuspended = false;
  final Set<Future<void>> _inFlightRenderQueueDiskOps = <Future<void>>{};
  int _renderQueueGeneration = 0;
  /// Running render pause/cancel state safety: monotonically increasing
  /// execution token and in-flight executions keyed by (generation, jobId).
  int _renderExecutionSeq = 0;
  final Map<(int, String), int> _activeRenderExecutionByKey = <(int, String), int>{};

  /// D7 restart collision: controller-level launch serial, allocated once per
  /// controller and persisted under a global reserved key so that a later
  /// process launch never reuses an earlier launch's output names or
  /// program-audio scratch directories.
  static const String _kRenderLaunchSerialDraftId =
      'studio-render-launch-serial';
  int? _renderLaunchSerial;
  Future<int>? _renderLaunchSerialFuture;
  final Set<int> _programAudioPreparedGenerations = <int>{};
  int _programAudioPrepSeq = 0;

  Future<int> _ensureRenderLaunchSerial() {
    final cached = _renderLaunchSerial;
    if (cached != null) return Future<int>.value(cached);
    final pending = _renderLaunchSerialFuture;
    if (pending != null) return pending;
    return _renderLaunchSerialFuture = _allocateRenderLaunchSerial();
  }

  Future<int> _allocateRenderLaunchSerial() async {
    final port = renderQueueStorage;
    if (port == null) {
      _renderLaunchSerial = 1;
      return 1;
    }
    int nextSerial;
    try {
      final raw = await port.readQueueJson(
        draftId: _kRenderLaunchSerialDraftId,
        projectRoot: '',
      );
      if (raw == null || raw.trim().isEmpty) {
        nextSerial = 1;
      } else {
        final decoded = jsonDecode(raw);
        final value = decoded is Map ? decoded['serial'] : null;
        if (decoded is Map &&
            decoded['schema'] == 1 &&
            decoded['kind'] == 'renderLaunchSerial' &&
            value is int &&
            value > 0) {
          nextSerial = value + 1;
        } else {
          nextSerial = DateTime.now().microsecondsSinceEpoch;
        }
      }
    } catch (_) {
      nextSerial = DateTime.now().microsecondsSinceEpoch;
    }
    // Persist before using: never name outputs with an unpersisted
    // sequential serial, or the next launch could read the old value again.
    try {
      await port.writeQueueJson(
        draftId: _kRenderLaunchSerialDraftId,
        projectRoot: '',
        jsonText: jsonEncode({
          'schema': 1,
          'kind': 'renderLaunchSerial',
          'serial': nextSerial,
        }),
      );
    } catch (_) {
      final fallback = DateTime.now().microsecondsSinceEpoch;
      _renderLaunchSerial = fallback;
      return fallback;
    }
    _renderLaunchSerial = nextSerial;
    return nextSerial;
  }

  String _formatRenderOutputPath(
    String root,
    int gen,
    int serial,
    String jobId,
    String outputName,
  ) => serial == 1
      ? '$root/g$gen-$jobId-$outputName'
      : '$root/g$gen-s$serial-$jobId-$outputName';

  /// Picks a fresh program-audio scratch subdirectory. [k] is incremented
  /// synchronously here, before prepareProgramAudio is called, so overlapping
  /// executions never share a directory.
  String _nextProgramAudioScratchDir(String dir, int gen, int serial) {
    final int k = ++_programAudioPrepSeq;
    if (serial == 1 && _programAudioPreparedGenerations.add(gen)) {
      return '$dir/g$gen';
    }
    if (serial == 1) {
      return '$dir/g$gen-p$k';
    }
    return '$dir/g$gen-s$serial-p$k';
  }

  bool _blockUnsavedQueueMigrationUntilDraftSwitch = false;

  int get renderQueueGeneration => _renderQueueGeneration;

  bool get isUnsavedQueueMigrationBlocked =>
      _blockUnsavedQueueMigrationUntilDraftSwitch;

  void setUnsavedQueueMigrationBlocked(bool value) {
    _blockUnsavedQueueMigrationUntilDraftSwitch = value;
  }

  bool _isStaleRenderExecution(int gen, String jobId) =>
      _renderQueueGeneration != gen || queue.job(jobId) == null;

  /// True when this execution must not write queue state any more: the
  /// generation changed or the job was removed, a newer execution of the
  /// same (generation, jobId) is registered, or the job is no longer
  /// running (paused, cancelled, or resumed back to queued).
  bool _isAbandonedRenderExecution(int gen, String jobId, int token) =>
      _isStaleRenderExecution(gen, jobId) ||
      _activeRenderExecutionByKey[(gen, jobId)] != token ||
      queue.job(jobId)?.status != exchange.RenderJobStatus.running;

  /// Clears in-memory render queue and companion state when switching projects
  /// or switching projectRoot (e.g. unpacked archive load). Does not emit queue
  /// change notifications or persist an empty queue to storage, and does not
  /// clear [_blockUnsavedQueueMigrationUntilDraftSwitch].
  void resetRenderQueueForProjectSwitch() {
    _renderQueueGeneration++;
    for (final job in queue.jobs) {
      if (job.status == exchange.RenderJobStatus.running) {
        unawaited(renderExecutor.cancel(job.id));
      }
    }
    queue.clear();
    _activeRenderExecutionByKey.clear();
    jobCache.clear();
    jobResults.clear();
    _cancelRequested.clear();
    interruptedJobIds.clear();
    _clearedJobIds.clear();
    _exportContentAtEnqueue.clear();
    exportTimelineClone = null;
    _syncExportActiveToScheduler();
  }

  void _syncExportActiveToScheduler() {
    final hasBlockingUserExport = queue.jobs.any(
      (j) =>
          j.status == exchange.RenderJobStatus.queued ||
          j.status == exchange.RenderJobStatus.running,
    );
    session.backgroundScheduler.setUserExportActive(hasBlockingUserExport);
    backgroundCoordinator.reconcileWithScheduler();
  }

  Future<void> suspendRenderQueuePersistence() async {
    _renderQueuePersistSuspended = true;
    _renderQueuePersistDirtyWhileSuspended = false;
    while (_inFlightRenderQueueDiskOps.isNotEmpty) {
      final batch = List<Future<void>>.of(_inFlightRenderQueueDiskOps);
      await Future.wait(
        batch.map((f) => f.catchError((Object _) {})),
      );
    }
  }

  bool resumeRenderQueuePersistence() {
    final hadSuppressed = _renderQueuePersistDirtyWhileSuspended;
    _renderQueuePersistSuspended = false;
    _renderQueuePersistDirtyWhileSuspended = false;
    return hadSuppressed;
  }

  void _onRenderQueueChanged(exchange.RenderJob _) {
    _syncExportActiveToScheduler();
    if (_restoringRenderQueue) return;
    if (_renderQueuePersistSuspended) {
      _renderQueuePersistDirtyWhileSuspended = true;
      return;
    }
    unawaited(persistRenderQueue());
  }

  bool isJobInterrupted(String jobId) => interruptedJobIds.contains(jobId);

  List<exchange.RenderJob> get visibleQueueJobs => queue.jobs
      .where((j) => !_clearedJobIds.contains(j.id))
      .toList(growable: false);

  RenderQueueStorageMode get renderQueueStorageMode {
    final port = renderQueueStorage;
    if (port != null) {
      return port.storageModeFor(projectRoot: session.projectRoot);
    }
    if (isWebHost) return RenderQueueStorageMode.webLocalStorage;
    return RenderQueueStorageMode.memoryOnly;
  }

  String get renderQueueStorageNotice {
    switch (renderQueueStorageMode) {
      case RenderQueueStorageMode.webLocalStorage:
        return 'Web 端无本地文件导出路径，队列记录保存在浏览器存储中（可能被浏览器清理）；不支持本地编码时任务按能力说明失败';
      case RenderQueueStorageMode.memoryOnly:
        return '工程未保存且未配置本地队列存储，重开后队列不会恢复';
      case RenderQueueStorageMode.savedProjectFile:
        return '队列持久化：已保存工程（${session.projectRoot}/render_queue.json）；重开后未完成任务恢复为「中断」';
      case RenderQueueStorageMode.unsavedLocalTemp:
        return '队列持久化：工程未保存，暂存本地临时队列目录；首次保存后自动迁移至工程目录旁';
    }
  }

  String _effectiveQueueDraftId([String? draftId]) =>
      (draftId != null && draftId.isNotEmpty)
          ? draftId
          : (session.boundDraftId ?? 'workbench');

  Map<String, dynamic> _encodeOutputSelection(
    exchange.ExportOutputSelection sel,
  ) => {
    'resolution': sel.resolution?.id.name,
    'portrait': sel.portrait,
    'customWidth': sel.customWidth,
    'customHeight': sel.customHeight,
    'frameRate': sel.frameRate.name,
    'videoBitrateTier': sel.videoBitrateTier?.name,
    'customVideoCrf': sel.customVideoCrf,
    'audioSampleRate': sel.audioSampleRate.name,
  };

  exchange.ExportOutputSelection _decodeOutputSelection(Object? raw) {
    if (raw is! Map) return const exchange.ExportOutputSelection.raw();
    final resName = raw['resolution']?.toString();
    exchange.ExportResolutionOption? res;
    if (resName != null) {
      for (final opt in [
        ...exchange.ExportResolutionOption.named,
        exchange.ExportResolutionOption.custom,
      ]) {
        if (opt.id.name == resName) {
          res = opt;
          break;
        }
      }
    }
    final fps = exchange.ExportFrameRateOption.values.firstWhere(
      (v) => v.name == raw['frameRate'],
      orElse: () => exchange.ExportFrameRateOption.followSequence,
    );
    exchange.ExportVideoBitrateTier? tier;
    final tierName = raw['videoBitrateTier']?.toString();
    if (tierName != null) {
      for (final v in exchange.ExportVideoBitrateTier.values) {
        if (v.name == tierName) {
          tier = v;
          break;
        }
      }
    }
    final sr = exchange.ExportAudioSampleRate.values.firstWhere(
      (v) => v.name == raw['audioSampleRate'],
      orElse: () => exchange.ExportAudioSampleRate.hz48000,
    );
    return exchange.ExportOutputSelection.raw(
      resolution: res,
      portrait: raw['portrait'] == true,
      customWidth: (raw['customWidth'] as num?)?.toInt(),
      customHeight: (raw['customHeight'] as num?)?.toInt(),
      frameRate: fps,
      videoBitrateTier: tier,
      customVideoCrf: (raw['customVideoCrf'] as num?)?.toInt(),
      audioSampleRate: sr,
    );
  }

  String serializeRenderQueueJson() {
    final entries = <Map<String, dynamic>>[];
    for (final job in visibleQueueJobs) {
      final result = jobResults[job.id];
      final interrupted = interruptedJobIds.contains(job.id);
      entries.add({
        'id': job.id,
        'timelineId': job.timelineId,
        'outputName': job.outputName,
        'presetId': job.preset.id.name,
        'priority': job.priority.name,
        'status': interrupted ? 'interrupted' : job.status.name,
        'progress': job.progress,
        'attemptCount': job.attemptCount,
        'maxAttempts': job.maxAttempts,
        'revision': job.revision,
        'pinnedParameters': Map<String, String>.from(job.pinnedParameters),
        'errorMessage': job.errorMessage,
        'outputSelection': _encodeOutputSelection(job.outputSelection),
        if (result != null)
          'result': {
            'outputPath': result.outputPath,
            'cacheHit': result.cacheHit,
            'durationUs': result.durationUs,
            'encoderNote': result.encoderNote,
          },
      });
    }
    return jsonEncode({
      'schema': 1,
      'draftId': _effectiveQueueDraftId(),
      'jobs': entries,
    });
  }

  Future<void> persistRenderQueue({
    String? draftId,
    String? projectRoot,
  }) async {
    if (_renderQueuePersistSuspended) {
      _renderQueuePersistDirtyWhileSuspended = true;
      return;
    }
    final port = renderQueueStorage;
    if (port == null) return;
    final op = port.writeQueueJson(
      draftId: _effectiveQueueDraftId(draftId),
      projectRoot: projectRoot ?? session.projectRoot,
      jsonText: serializeRenderQueueJson(),
    );
    _inFlightRenderQueueDiskOps.add(op);
    try {
      await op;
    } finally {
      _inFlightRenderQueueDiskOps.remove(op);
    }
  }

  /// Restores persisted render queue jobs for the current project/draft.
  /// Unfinished jobs (queued / running / paused / interrupted) are restored as
  /// interrupted so the user can retry or clear them; completed jobs are
  /// preserved with their output paths and never re-published automatically.
  Future<int> restoreRenderQueue({
    String? draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async {
    final port = renderQueueStorage;
    if (port == null) return 0;
    final expectedDraftId = _effectiveQueueDraftId(draftId);
    final gen = _renderQueueGeneration;
    final raw = await port.readQueueJson(
      draftId: expectedDraftId,
      projectRoot: projectRoot ?? session.projectRoot,
      savedProjectOnly: savedProjectOnly,
    );
    if (_renderQueueGeneration != gen ||
        _effectiveQueueDraftId() != expectedDraftId) {
      return 0;
    }
    if (raw == null || raw.trim().isEmpty) return 0;
    Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return 0;
    }
    if (decoded is! Map || decoded['jobs'] is! List) return 0;
    final list = decoded['jobs'] as List;
    var restoredCount = 0;
    _restoringRenderQueue = true;
    try {
      for (final item in list) {
        if (item is! Map) continue;
        final id = item['id']?.toString();
        if (id == null || id.isEmpty || queue.job(id) != null) continue;
        final presetName = item['presetId']?.toString() ?? 'h264';
        final presetId = exchange.ExportPresetId.values.firstWhere(
          (v) => v.name == presetName,
          orElse: () => exchange.ExportPresetId.h264,
        );
        final priority = exchange.RenderPriority.values.firstWhere(
          (v) => v.name == item['priority'],
          orElse: () => exchange.RenderPriority.normal,
        );
        final savedStatus = item['status']?.toString() ?? 'queued';
        final savedMax = (item['maxAttempts'] as num?)?.toInt() ?? 3;
        final savedAttempts = (item['attemptCount'] as num?)?.toInt() ?? 0;
        final pinned = <String, String>{};
        if (item['pinnedParameters'] is Map) {
          for (final e in (item['pinnedParameters'] as Map).entries) {
            pinned[e.key.toString()] = e.value?.toString() ?? '';
          }
        }
        final isUnfinished = savedStatus == 'queued' ||
            savedStatus == 'running' ||
            savedStatus == 'paused' ||
            savedStatus == 'interrupted';
        final effectiveMaxAttempts = isUnfinished
            ? math.max(savedMax, savedAttempts + 2)
            : math.max(1, savedMax);

        queue.enqueue(
          id: id,
          timelineId:
              item['timelineId']?.toString() ?? _effectiveQueueDraftId(draftId),
          outputName:
              item['outputName']?.toString() ??
              'export-${presetId.name}.${exchange.ExportPreset.byId(presetId).container}',
          preset: exchange.ExportPreset.byId(presetId),
          priority: priority,
          maxAttempts: effectiveMaxAttempts,
          revision: item['revision']?.toString(),
          pinnedParameters: pinned,
          outputSelection: _decodeOutputSelection(item['outputSelection']),
        );

        if (savedStatus == 'completed') {
          final started = queue.startNext();
          if (started != null && started.id == id) {
            queue.updateProgress(id, 1.0);
            queue.complete(id);
          }
          final res = item['result'];
          if (res is Map) {
            jobResults[id] = exchange.RenderExecutionResult(
              outputPath: res['outputPath']?.toString() ?? '',
              cacheHit: res['cacheHit'] == true,
              durationUs: (res['durationUs'] as num?)?.toInt() ?? 0,
              encoderNote: res['encoderNote']?.toString() ?? '',
            );
          }
        } else if (savedStatus == 'cancelled') {
          queue.cancel(id);
        } else if (isUnfinished) {
          final started = queue.startNext();
          if (started != null && started.id == id) {
            queue.fail(id, '上次会话中断，可重试或清除');
          }
          interruptedJobIds.add(id);
        } else if (savedStatus == 'failed') {
          final started = queue.startNext();
          if (started != null && started.id == id) {
            queue.fail(id, item['errorMessage']?.toString() ?? '导出失败');
          }
        }
        restoredCount++;
      }
    } finally {
      _restoringRenderQueue = false;
    }
    if (restoredCount > 0) {
      if (_renderQueueGeneration != gen ||
          _effectiveQueueDraftId() != expectedDraftId) {
        return 0;
      }
      await persistRenderQueue(draftId: draftId, projectRoot: projectRoot);
      if (_renderQueueGeneration != gen ||
          _effectiveQueueDraftId() != expectedDraftId) {
        return 0;
      }
      session.refreshUi();
    }
    return restoredCount;
  }

  Future<bool> migrateRenderQueueToSavedProject(String projectRoot) async {
    if (_renderQueuePersistSuspended) return false;
    final port = renderQueueStorage;
    if (port == null || projectRoot.isEmpty) return false;
    final gen = _renderQueueGeneration;
    final expectedDraftId = _effectiveQueueDraftId();
    var migrated = false;
    if (!_blockUnsavedQueueMigrationUntilDraftSwitch) {
      final op = port.migrateUnsavedToProject(
        draftId: expectedDraftId,
        projectRoot: projectRoot,
      );
      _inFlightRenderQueueDiskOps.add(op);
      try {
        migrated = await op;
      } finally {
        _inFlightRenderQueueDiskOps.remove(op);
      }
      if (_renderQueueGeneration != gen ||
          _effectiveQueueDraftId() != expectedDraftId) {
        return false;
      }
    }
    if (visibleQueueJobs.isNotEmpty) {
      await persistRenderQueue(projectRoot: projectRoot);
    }
    return migrated;
  }

  void retryRenderJob(String jobId) {
    interruptedJobIds.remove(jobId);
    queue.retry(jobId);
    unawaited(persistRenderQueue());
    session.refreshUi();
  }

  Future<void> clearRenderJob(String jobId) async {
    final gen = _renderQueueGeneration;
    final job = queue.job(jobId);
    if (job != null &&
        job.status != exchange.RenderJobStatus.completed &&
        job.status != exchange.RenderJobStatus.cancelled) {
      await cancelRender(jobId);
      if (_renderQueueGeneration != gen) return;
    }
    if (_renderQueueGeneration != gen) return;
    interruptedJobIds.remove(jobId);
    _clearedJobIds.add(jobId);
    await persistRenderQueue();
    if (_renderQueueGeneration != gen) return;
    session.refreshUi();
  }

  void pauseRenderJob(String jobId) {
    queue.pause(jobId);
    _syncExportActiveToScheduler();
    unawaited(persistRenderQueue());
    session.refreshUi();
  }

  void resumeRenderJob(String jobId) {
    queue.resume(jobId);
    _syncExportActiveToScheduler();
    unawaited(persistRenderQueue());
    session.refreshUi();
  }

  /// Export-clone data for presentation on the existing render-queue surface.
  /// Not a new control; marks come from [doc.ExportClonePresentationHints].
  doc.ExportTimelineClone? exportTimelineClone;

  doc.ExportClonePresentationHints? get exportClonePresentationHints =>
      exportTimelineClone?.presentationHints;

  /// Separate-edit list text for the existing render-queue dialog: this task's
  /// fixed clone version compared with the export-start snapshot (design 3.9
  /// item 5). Null when no export clone is bound.
  String? get exportCloneSeparateEditListText {
    final clone = exportTimelineClone;
    if (clone == null) return null;
    final edits = doc.listExportCloneEdits(clone);
    final fixed = clone.taskFixedContent != null;
    if (edits.isEmpty) {
      return fixed
          ? '这一次固定版相对导出开始时快照没有单独编辑'
          : '导出克隆尚未为导出任务固定；当前工作副本相对导出开始时快照没有单独编辑';
    }
    final header = fixed
        ? '这一次单独编辑清单（这一次任务固定版相对导出开始时快照）：'
        : '导出克隆尚未为导出任务固定；当前工作副本相对导出开始时快照的单独编辑：';
    return [header, for (final e in edits) '· ${e.summary}'].join('\n');
  }

  /// Optional S1 program compositor for monitor/export outlets.
  /// Product preview/export remain inconsistent until a native frame source
  /// (studio_media CPU compose + TimelineVideoGraph) is injected here.
  doc.S1ProgramCompositor? _programCompositor;
  doc.S1ProgramCompositor? get programCompositor => _programCompositor;
  set programCompositor(doc.S1ProgramCompositor? value) {
    _programCompositor = value;
    syncCaptionBurnExecutionWired();
  }

  /// Sync [DesktopWorkbenchSession.captionBurnExecutionWired] from the bound
  /// compositor's caption glyph coverage callback.
  void syncCaptionBurnExecutionWired() {
    final c = _programCompositor;
    session.captionBurnExecutionWired =
        c != null && (c.coverageForCaption != null || c.coverageForEntry != null);
  }

  /// Sync [DesktopWorkbenchSession.exportCaptionsHaveMotion] from the stored
  /// or live [nleDocument] when present.
  void syncExportCaptionsHaveMotion() {
    final raw = workbenchProgramDocument?.call().toJson() ?? _storedNleJson();
    if (raw == null) return;
    try {
      final motionDoc = doc.readProjectCaptionMotion(raw);
      session.exportCaptionsHaveMotion = motionDoc.byCaptionId.values.any(
        (s) =>
            s.enter.preset != 'none' ||
            s.exit.preset != 'none' ||
            s.loop.preset != 'none' ||
            s.wordHighlight.mode != 'none',
      );
    } on StudioException {
      // Leave prior flag untouched if document motion is corrupt; export bind refuses.
    }
  }

  /// Shared prepareAudio / mix48k + Pulse evaluator for monitor and S1 encode.
  doc.ProductShellProgramAudioEvaluator? programAudioEvaluator;

  /// Scratch directory path for prepareAudio mix.f32 (host sets; no dart:io here).
  String? programAudioScratchDirectory;

  /// Last successful shared program-audio evaluation (monitor play / export mux).
  doc.ProductShellProgramAudioEvaluation? lastProgramAudioEvaluation;

  /// Same flags monitor and S1 encode share (defaults match Foundation).
  bool includeEmbeddedAudioInProgramAudio = false;
  doc.ProgramLimiterChoice limiterChoice = const doc.ProgramLimiterChoice(
    enabled: false,
  );

  /// Honest note: default FFmpeg trim/concat path is not compositor frames.
  String? programCompositorExportNote;

  /// Timeline sequence frame rate used for delivery grid / S1 encode.
  exchange.FrameRate sequenceFrameRate = exchange.FrameRate.fps30;

  /// Optional live ProjectDocument for S1 native compose (monitor).
  /// Product shell binds this to the workbench session timeline (nleDocument),
  /// not a separate StudioWorkspace.current / openDemo project.
  doc.ProjectDocument Function()? liveProgramDocument;

  /// Workbench timeline as ProjectDocument (export-task freeze source).
  /// Product session binds this to nleDocument. Export must freeze this — not
  /// a separate workspace project via [liveProgramDocument].
  doc.ProjectDocument Function()? workbenchProgramDocument;

  /// Frozen ProjectDocument JSON fixed at export-task start.
  Map<String, dynamic>? _exportFixedProjectJson;

  /// Test/inspection: ProjectDocument JSON frozen for the in-progress export.
  Map<String, dynamic>? get debugExportFixedProjectJson =>
      _exportFixedProjectJson;

  /// Test/inspection: compositor snapshot used by the S1 export encode path.
  doc.NormalizedTimelineSnapshot debugExportComposeSnapshot([
    exchange.RenderJob? job,
  ]) =>
      _exportComposeSnapshot(job);

  void bindExportTimelineClone(doc.ExportTimelineClone? clone) {
    exportTimelineClone = clone;
    if (clone == null) {
      status('已清除导出克隆标明');
    } else if (clone.presentationHints.inProgressExportUsesTaskFixedContent) {
      status('导出克隆：进行中的成片用任务开始时固定的那一版');
    } else {
      status('导出克隆：已挂到渲染队列标明');
    }
  }

  /// Build export-clone timeline payload from the product session.
  Map<String, dynamic> exportCloneTimelineFromSession() =>
      _exportCloneTimelineFromSession(
        (workbenchProgramDocument?.call() ?? _nleDocumentIfPresent())?.toJson(),
      );

  Map<String, dynamic> _exportCloneTimelineFromSession(
    Map<String, dynamic>? nleDocumentJson,
  ) {
    final clips = session.clips;
    final effectClipIds = collectReachableDocumentClipIds(
      nleDocumentJson,
      clips.map((c) => c.id),
    );
    return {
      'clips': [
        for (final c in clips)
          {
            'id': c.id,
            'startUs': c.startUs,
            'durationUs': c.durationUs,
            'paid': false,
            'assetId': c.assetId,
            'trackId': c.trackId,
            'rate': c.rate,
            'sourceInUs': c.sourceInUs,
            'muted': c.muted,
          },
      ],
      'captions': <Map<String, dynamic>>[],
      'captionBurnEnabled': session.captionBurnEnabled,
      'captionMotionByCaptionId': <String, Map<String, dynamic>>{},
      'captionStylesByCaptionId': <String, Map<String, dynamic>>{},
      'captionWordsByCaptionId': <String, List<Map<String, dynamic>>>{},
      'mediaVersionsByClipId': {
        for (final c in clips)
          if (c.assetId != null) c.id: c.assetId!,
      },
      'captionFonts': <String>[],
      'clipGainsByClipId': {
        for (final c in clips) c.id: {'staticDb': c.gainDb},
      },
      // Design 3.11 item 8: session track gainDb pinned with the export clone.
      'trackGainsByTrackId': {
        for (final t in session.tracks) t.id: {'staticDb': t.gainDb},
      },
      'clipColorGradesByClipId':
          color.extractClipColorGradesByClipId(
            session.professionalData['clips'],
            clipIds: effectClipIds,
          ) ??
          <String, Map<String, dynamic>>{},
      'clipMotionMasksByClipId':
          motion.extractClipMotionMasksByClipId(
            session.professionalData['clips'],
            clipIds: effectClipIds,
          ) ??
          <String, Map<String, dynamic>>{},
      'clipAdjustmentLayersByClipId':
          motion.extractClipAdjustmentLayersByClipId(
            session.professionalData['clips'],
            clipIds: effectClipIds,
          ) ??
          <String, Map<String, dynamic>>{},
      'clipRetimeByClipId':
          motion.extractClipRetimeByClipId(
            session.professionalData['clips'],
            clipIds: effectClipIds,
          ) ??
          <String, Map<String, dynamic>>{},
      'programAudioMixerConfig': buildProgramAudioMixerSpec().toJson(),
      'clipAudioGainCurvesByClipId':
          extractMappedClipAudioGainCurvesByClipId(
            session.professionalData['clips'],
            clipIds: {for (final c in clips) c.id},
          ) ??
          <String, Map<String, dynamic>>{},
      'includeEmbeddedAudioInProgramAudio': includeEmbeddedAudioInProgramAudio,
      'limiterChoice': {'enabled': limiterChoice.enabled},
      // Sequence delivery grid at export start. Execution must not read a
      // later controller.sequenceFrameRate for this job.
      'sequenceFrameRate': {
        'n': sequenceFrameRate.numerator,
        'd': sequenceFrameRate.denominator,
      },
    };
  }

  /// Create, task-fix, and bind the export clone for this export start.
  void bindExportCloneForExportStart() {
    // Put the workbench ProjectDocument into the clone before the task fix,
    // so the fixed clone content is what export composition reads.
    // Do not keep a parallel copy taken from the workbench after the fix.
    // Prefer explicit workbench getter; if unbound, fall back to stored
    // nleDocument so captions are not left empty while the project still has
    // cues (would trip S4_CAPTION_SNAPSHOT_MISMATCH on native sampling).
    final bench = workbenchProgramDocument?.call() ?? _nleDocumentIfPresent();
    final Map<String, dynamic>? project = bench == null
        ? null
        : Map<String, dynamic>.from(
            jsonDecode(jsonEncode(bench.toJson())) as Map,
          );
    final payload = _exportCloneTimelineFromSession(project);
    if (project != null) {
      payload['projectDocument'] = project;
      payload['captionBurnEnabled'] = session.captionBurnEnabled;
      if (session.captionBurnEnabled) {
        payload['captions'] = doc.captionEntriesFromProjectJson(
          project,
          visibleOnly: true,
        );
        payload['captionMotionByCaptionId'] =
            doc.captionMotionByCaptionIdFromProjectJson(project) ??
            <String, Map<String, dynamic>>{};
        payload['captionStylesByCaptionId'] =
            doc.captionStylesByCaptionIdFromProjectJson(project) ??
            <String, Map<String, dynamic>>{};
        payload['captionWordsByCaptionId'] =
            doc.captionWordsByCaptionIdFromProjectJson(project) ??
            <String, List<Map<String, dynamic>>>{};
      } else {
        payload['captions'] = <Map<String, dynamic>>[];
        payload['captionMotionByCaptionId'] = <String, Map<String, dynamic>>{};
        payload['captionStylesByCaptionId'] = <String, Map<String, dynamic>>{};
        payload['captionWordsByCaptionId'] =
            <String, List<Map<String, dynamic>>>{};
      }
      final fonts = project['captionFonts'];
      if (fonts is List) {
        payload['captionFonts'] = [for (final f in fonts) f.toString()];
      }
    }
    final clone = doc.createExportTimelineClone(projectTimeline: payload);
    doc.fixExportCloneForTask(clone);
    bindExportTimelineClone(clone);
    final fixedTimeline = clone.taskFixedContent?.timeline;
    final embedded = fixedTimeline == null
        ? null
        : fixedTimeline['projectDocument'];
    if (embedded is Map) {
      _exportFixedProjectJson = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(embedded)) as Map,
      );
    } else {
      _exportFixedProjectJson = null;
    }
    final hasNative = programCompositor?.nativeFrameSource != null;
    programCompositorExportNote = hasNative
        ? '导出任务已绑定克隆；将经 OfflineRenderOutlet 编码合成器节目帧序列'
        : '导出任务已绑定克隆；缺 native CPU 合成源。非纯音频导出执行时诚实失败：'
              '节目合成器未接 native CPU 合成（真实媒体）。不以 trim/concat 或缓存冒充节目帧。';
    status(programCompositorExportNote!);
  }

  /// Stored workbench ProjectDocument when [workbenchProgramDocument] is null.
  doc.ProjectDocument? _nleDocumentIfPresent() {
    final stored = data['nleDocument'];
    if (stored is! Map) return null;
    return doc.ProjectDocument.fromJson(
      Map<String, dynamic>.from(jsonDecode(jsonEncode(stored)) as Map),
    );
  }

  /// ProjectDocument JSON stored in the task-fixed export clone, if present.
  Map<String, dynamic>? _projectDocumentFromTaskFixedClone() {
    final fixedTimeline = exportTimelineClone?.taskFixedContent?.timeline;
    final embedded = fixedTimeline == null
        ? null
        : fixedTimeline['projectDocument'];
    if (embedded is! Map) return null;
    return Map<String, dynamic>.from(jsonDecode(jsonEncode(embedded)) as Map);
  }

  /// Task-fixed export-clone timeline pinned on [job], if this job recorded one.
  Map<String, dynamic>? _taskFixedTimelinePinnedOnJob(exchange.RenderJob job) {
    final raw = job.pinnedParameters[exportCloneTaskFixedTimelinePinKey];
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return Map<String, dynamic>.from(jsonDecode(jsonEncode(decoded)) as Map);
  }

  /// Media-bin URIs pinned on [job] at enqueue, if recorded.
  Map<String, String>? _mediaBinUrisPinnedOnJob(exchange.RenderJob job) {
    final raw = job.pinnedParameters[exportMediaBinUriPinKey];
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return {
      for (final e in decoded.entries)
        if (e.key is String && e.value is String) e.key as String: e.value as String,
    };
  }

  Map<String, String> _mediaBinUrisForExportJob(exchange.RenderJob job) {
    return _mediaBinUrisPinnedOnJob(job) ??
        {...session.originalMediaBinUriByAssetId};
  }


  /// Clip mutes for this job's program-audio prepare copy.
  /// Prefer the export-clone pin on the job; else live session mutes
  /// (same fallback shape as clip static gains / media-bin URI pins).
  Set<String> _clipMutesForExportJob(exchange.RenderJob job) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    if (pinned != null) {
      // Job has a pinned clone: use its clips[].muted only.
      // Do not fall back to a later live session mute for this job.
      return doc.mutedClipIdsFromExportCloneTimeline(pinned);
    }
    return {for (final c in session.clips) if (c.muted) c.id};
  }

  /// Clip static gains for this job's program-audio prepare copy.
  /// Prefer the export-clone pin on the job; else live session gains
  /// (same fallback shape as media-bin URI pins).
  Map<String, double> _clipStaticGainsForExportJob(exchange.RenderJob job) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    if (pinned != null) {
      // Job has a pinned clone: use its clipGainsByClipId only (may be empty).
      // Do not fall back to a later live session gain for this job.
      return doc.staticDbByClipIdFromExportCloneTimeline(pinned);
    }
    return {for (final c in session.clips) c.id: c.gainDb};
  }

  /// Track gainDb for this job's program-audio prepare copy (design 3.11 item 8).
  /// Prefer the export-clone pin; else live session track gains.
  Map<String, double> _trackGainsForExportJob(exchange.RenderJob job) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    if (pinned != null) {
      return doc.gainDbByTrackIdFromExportCloneTimeline(pinned);
    }
    return {for (final t in session.tracks) t.id: t.gainDb};
  }

  /// Build [audio.ProgramAudioMixerSpec] from live (or supplied) professional
  /// data and session/pinned track `gainDb` fallbacks.
  audio.ProgramAudioMixerSpec buildProgramAudioMixerSpec({
    Map<String, dynamic>? professionalData,
    Map<String, double>? trackGainDbByTrackId,
  }) {
    final prof = professionalData ?? data;
    final trackGains = trackGainDbByTrackId ??
        {
          for (final t in session.tracks)
            if (isAudioTrack(t.id)) t.id: t.gainDb,
        };
    return audio.ProgramAudioMixerSpec.fromWorkbenchData(
      professionalData: prof,
      trackGainDbByTrackId: trackGains,
    );
  }

  Map<String, dynamic> _programAudioMixerConfigForExportJob(
    exchange.RenderJob job,
  ) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    if (pinned != null) {
      final raw = pinned['programAudioMixerConfig'];
      if (raw is Map && raw.isNotEmpty) {
        return Map<String, dynamic>.from(
          jsonDecode(jsonEncode(raw)) as Map,
        );
      }
      // Fallback for pinned clones created before mixerConfig was added:
      // build from pinned trackGainsByTrackId only.
      return buildProgramAudioMixerSpec(
        professionalData: const {},
        trackGainDbByTrackId: _trackGainsForExportJob(job),
      ).toJson();
    }
    return buildProgramAudioMixerSpec().toJson();
  }

  Map<String, Map<String, dynamic>>? _clipAudioGainCurvesForExportJob(
    exchange.RenderJob job,
  ) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    if (pinned != null) {
      final raw = pinned['clipAudioGainCurvesByClipId'];
      if (raw is Map && raw.isNotEmpty) {
        final out = <String, Map<String, dynamic>>{};
        for (final entry in raw.entries) {
          if (entry.key is String && entry.value is Map) {
            out[entry.key as String] = Map<String, dynamic>.from(
              jsonDecode(jsonEncode(entry.value)) as Map,
            );
          }
        }
        return out.isEmpty ? null : out;
      }
      return null;
    }
    return extractMappedClipAudioGainCurvesByClipId(
      session.professionalData['clips'],
      clipIds: {for (final c in session.clips) c.id},
    );
  }

  Map<String, Map<String, dynamic>>? _clipRetimeForExportJob(
    exchange.RenderJob job,
  ) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    if (pinned != null) {
      final raw = pinned['clipRetimeByClipId'];
      if (raw is Map && raw.isNotEmpty) {
        final out = <String, Map<String, dynamic>>{};
        for (final entry in raw.entries) {
          if (entry.key is String && entry.value is Map) {
            out[entry.key as String] = Map<String, dynamic>.from(
              jsonDecode(jsonEncode(entry.value)) as Map,
            );
          }
        }
        return out.isEmpty ? null : out;
      }
      return null;
    }
    return motion.extractClipRetimeByClipId(
      session.professionalData['clips'],
      clipIds: collectReachableDocumentClipIds(
        _exportProjectDocumentForJob(job) ??
            (workbenchProgramDocument?.call() ?? _nleDocumentIfPresent())
                ?.toJson(),
        {for (final c in session.clips) c.id},
      ),
    );
  }

  Map<String, dynamic>? _projectDocumentFromTimeline(
    Map<String, dynamic>? timeline,
  ) {
    final embedded = timeline == null ? null : timeline['projectDocument'];
    if (embedded is! Map) return null;
    return Map<String, dynamic>.from(jsonDecode(jsonEncode(embedded)) as Map);
  }

  doc.NormalizedTimelineSnapshot _snapshotFromTaskFixedTimeline(
    Map<String, dynamic> timeline, {
    Map<String, String>? mediaBinUriByAssetId,
  }) {
    final clone = doc.createExportTimelineClone(projectTimeline: timeline);
    doc.fixExportCloneForTask(clone);
    final base = clone.toNormalizedTimelineSnapshot();
    return doc.NormalizedTimelineSnapshot(
      mediaVersionsByClipId: base.mediaVersionsByClipId,
      captionEntries: base.captionEntries,
      captionFonts: base.captionFonts,
      clipGainsByClipId: base.clipGainsByClipId,
      includeEmbeddedAudioInProgramAudio:
          base.includeEmbeddedAudioInProgramAudio,
      fixedProjectJson: _projectDocumentFromTimeline(timeline),
      mediaBinUriByAssetId: mediaBinUriByAssetId,
      clipColorGradesByClipId: base.clipColorGradesByClipId,
      clipMotionMasksByClipId: base.clipMotionMasksByClipId,
      clipAdjustmentLayersByClipId: base.clipAdjustmentLayersByClipId,
      clipRetimeByClipId: base.clipRetimeByClipId,
      programAudioMixerConfig: base.programAudioMixerConfig,
      clipAudioGainCurvesByClipId: base.clipAudioGainCurvesByClipId,
      burnCaptions: base.burnCaptions,
      captionMotionByCaptionId: base.captionMotionByCaptionId,
      captionStylesByCaptionId: base.captionStylesByCaptionId,
      captionWordsByCaptionId: base.captionWordsByCaptionId,
    );
  }

  /// Sequence frame rate stored on a task-fixed export-clone timeline.
  /// Prefer the clone's own pin; else the embedded project sequence; else
  /// the live controller field.
  exchange.FrameRate _sequenceFrameRateForExportJob(exchange.RenderJob job) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    final fromPin = _frameRateFromTimeline(pinned);
    if (fromPin != null) return fromPin;
    final latest = exportTimelineClone?.taskFixedContent?.timeline;
    final fromLatest = _frameRateFromTimeline(
      latest == null ? null : Map<String, dynamic>.from(latest),
    );
    if (fromLatest != null) return fromLatest;
    return sequenceFrameRate;
  }

  exchange.FrameRate? _frameRateFromTimeline(Map<String, dynamic>? timeline) {
    if (timeline == null) return null;
    final direct = _frameRateFromJson(timeline['sequenceFrameRate']);
    if (direct != null) return direct;
    final project = timeline['projectDocument'];
    if (project is! Map) return null;
    final sequences = project['sequences'];
    if (sequences is! List || sequences.isEmpty) return null;
    final rootId = project['rootSequenceId'];
    Map? seq;
    for (final item in sequences) {
      if (item is Map && (rootId == null || item['id'] == rootId)) {
        seq = item;
        break;
      }
    }
    seq ??= sequences.first is Map ? sequences.first as Map : null;
    if (seq == null) return null;
    return _frameRateFromJson(seq['frameRate']);
  }

  exchange.FrameRate? _frameRateFromJson(Object? raw) {
    if (raw is! Map) return null;
    final n = raw['n'];
    final d = raw['d'];
    final ni = n is int ? n : int.tryParse('$n');
    final di = d is int ? d : int.tryParse('$d');
    if (ni == null || di == null || ni < 1 || di < 1) return null;
    return exchange.FrameRate(numerator: ni, denominator: di);
  }

  /// Limiter choice stored on a task-fixed export-clone timeline.
  doc.ProgramLimiterChoice _limiterChoiceFromTimeline(
    Map<String, dynamic>? timeline,
  ) {
    final raw = timeline == null ? null : timeline['limiterChoice'];
    final enabled = raw is Map && raw['enabled'] == true;
    return doc.ProgramLimiterChoice(enabled: enabled);
  }

  doc.NormalizedTimelineSnapshot _exportComposeSnapshot([
    exchange.RenderJob? job,
  ]) {
    if (job != null) {
      final pinned = _taskFixedTimelinePinnedOnJob(job);
      if (pinned != null) {
        return _snapshotFromTaskFixedTimeline(
          pinned,
          mediaBinUriByAssetId: _mediaBinUrisPinnedOnJob(job),
        );
      }
    }
    final clone = exportTimelineClone;
    final base =
        clone?.toNormalizedTimelineSnapshot() ??
        doc.NormalizedTimelineSnapshot(
          mediaVersionsByClipId: {
            for (final c in session.clips)
              if (c.assetId != null) c.id: c.assetId!,
          },
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
        );
    return doc.NormalizedTimelineSnapshot(
      mediaVersionsByClipId: base.mediaVersionsByClipId,
      captionEntries: base.captionEntries,
      captionFonts: base.captionFonts,
      clipGainsByClipId: base.clipGainsByClipId,
      includeEmbeddedAudioInProgramAudio:
          base.includeEmbeddedAudioInProgramAudio,
      fixedProjectJson:
          _projectDocumentFromTaskFixedClone() ?? _exportFixedProjectJson,
      mediaBinUriByAssetId: job == null ? null : _mediaBinUrisPinnedOnJob(job),
      clipColorGradesByClipId: base.clipColorGradesByClipId,
      clipMotionMasksByClipId: base.clipMotionMasksByClipId,
      clipAdjustmentLayersByClipId: base.clipAdjustmentLayersByClipId,
      clipRetimeByClipId: base.clipRetimeByClipId,
      programAudioMixerConfig: base.programAudioMixerConfig,
      clipAudioGainCurvesByClipId: base.clipAudioGainCurvesByClipId,
      burnCaptions: base.burnCaptions,
      captionMotionByCaptionId: base.captionMotionByCaptionId,
      captionStylesByCaptionId: base.captionStylesByCaptionId,
      captionWordsByCaptionId: base.captionWordsByCaptionId,
    );
  }

  /// Project document for this job's program-audio evaluation.
  /// Prefer the clone pinned on the job over the controller's latest clone
  /// and over the live workbench document.
  Map<String, dynamic>? _exportProjectDocumentForJob(exchange.RenderJob job) {
    final pinned = _taskFixedTimelinePinnedOnJob(job);
    final fromPin = _projectDocumentFromTimeline(pinned);
    if (fromPin != null) return fromPin;
    return _projectDocumentFromTaskFixedClone() ?? _exportFixedProjectJson;
  }

  LocalAsrTranscriber asrTranscriber = const UnavailableLocalAsrTranscriber();
  String? asrNote;
  AsrTranscriptionResult? asrResult;
  motion.LocalVisionTracker visionTracker =
      const motion.UnavailableLocalVisionTracker();
  String? visionNote;
  motion.VisionTrackResult? visionResult;
  motion.LocalPortraitMatter portraitMatter =
      const motion.UnavailableLocalPortraitMatter();
  String? mattingNote;
  motion.PortraitMatteResult? mattingResult;
  String mattingBackgroundMode = 'solidColor';
  audio.LocalVoiceEnhancer voiceEnhancer =
      const audio.UnavailableLocalVoiceEnhancer();
  String? voiceEnhanceNote;
  audio.VoiceEnhanceResult? voiceEnhanceResult;
  String voiceEnhancePresetId = 'podcast';
  String? captionAiNote;
  doc.CaptionPostProcessResult? captionAiResult;
  nle.LocalSceneCutDetector sceneCutDetector =
      const nle.UnavailableLocalSceneCutDetector();
  String? sceneCutNote;
  nle.SceneCutDetectResult? sceneCutResult;
  nle.SceneCutSplitPlan? sceneCutSplitPlan;
  doc.LocalCaptionTranslator captionTranslator =
      const doc.UnavailableLocalCaptionTranslator();
  String? captionTranslateNote;
  doc.CaptionTranslationResult? captionTranslateResult;
  doc.CaptionTranslationMergeResult? captionTranslateMerge;
  String? captionWordEditError;
  List<Map<String, dynamic>>? pendingAsrWords;
  String? pendingAsrWordsClipId;
  String? pendingAsrPrimaryText;
  String? pendingAsrPrimaryClipId;
  String? pendingCaptionTranslation;
  String? pendingCaptionTranslationClipId;
  String? aiPipelineCompileNote;
  exchange.AiPipelineCompileResult? aiPipelineCompileResult;
  bool handoffSimulatePeer = false;
  String? handoffNote;
  // Phase 10 workbench assembly state.
  String beatSyncMode = 'strongBeat';
  String? beatSyncNote;
  audio.BeatSyncCutPlan? beatSyncPlan;
  String? deliveryMatrixNote;
  motion.BatchDeliveryMatrix? deliveryMatrix;
  motion.DeliveryPreflightReport? deliveryPreflight;
  String archiveMode = 'fullMaster';
  String? archiveNote;
  exchange.ProjectArchiveManifest? archiveManifest;
  exchange.ProjectArchiveVerification? archiveVerification;
  // Phase 11 workbench assembly state.
  bool preferHardwareEncoder = false;
  bool get hardwareEncodingEnabled => false;
  String get activeVideoEncoderName => 'libx264';
  String get hardwareCodecStatusLabel =>
      '硬件编码：未启用 · 当前输出编码器：软件编码 (libx264)';
  String? hardwareCodecNote;
  exchange.AdaptiveEncoderPlan? hardwareCodecPlan;
  String colorTransformId = 'rec709';
  String? colorTransformNote;
  color.ColorSpaceTransformSpec? colorTransformSpec;
  double colorMatchStrength = 1;
  String? colorMatchNote;
  color.ShotColorMatchResult? colorMatchResult;
  String captionQaPresetId = 'netflix';
  String? captionQaNote;
  doc.CaptionQaReport? captionQaReport;
  doc.CaptionAutoFixResult? captionAutoFixResult;
  // Phase 12 workbench assembly state.
  String loudnessStandardId = 'ebu-r128';
  final Map<audio.MixBusId, bool> busMuted = {
    for (final id in audio.MixBusId.all) id: false,
  };
  final Map<audio.MixBusId, bool> busSolo = {
    for (final id in audio.MixBusId.all) id: false,
  };
  bool busDuckingEnabled = true;
  String? busMixNote;
  audio.BusMixPlan? busMixPlan;
  String? loudnessComplianceNote;
  audio.LoudnessComplianceReport? loudnessComplianceReport;
  String multicamSyncModeId = 'timecode';
  String multicamActiveAngleId = 'A';
  bool multicamAudioFollowVideo = true;
  String? multicamNote;
  nle.MulticamSyncPlan? multicamSyncPlan;
  nle.MulticamSwitchSession? multicamSwitchSession;
  nle.MulticamFlattenedEditPlan? multicamFlattenedPlan;
  String? compoundClipNote;
  bool compoundCycleDetected = false;
  List<String> compoundCyclePath = const [];
  doc.CompoundClipManager? compoundClipManager;
  doc.CompoundClipPackResult? compoundPackResult;
  doc.CompoundClipPropagateResult? compoundPropagateResult;
  doc.CompoundClipDecomposeResult? compoundDecomposeResult;
  String interchangeRoundtripFormatId = 'fcpxml';
  String? interchangeRoundtripNote;
  exchange.RoundtripAuditReport? interchangeRoundtripReport;
  exchange.InterchangeRoundtripProfile? interchangeRoundtripProfile;
  // Phase 13 workbench assembly state.
  String audioFxPresetId = 'podcast-voice';
  final Map<String, bool> audioFxStageBypass = {
    'eq': false,
    'gate': false,
    'compressor': false,
    'deesser': false,
    'limiter': false,
  };
  String? audioFxChainNote;
  audio.CompiledAudioFxChain? audioFxCompiled;
  String vectorMaskKindId = 'rectangle';
  String maskBooleanOpId = 'add';
  bool vectorMaskFeatherEnabled = true;
  bool vectorMaskInvert = false;
  String? vectorMaskNote;
  motion.VectorMaskShape? vectorMaskShape;
  motion.VectorMaskStack? vectorMaskStack;
  motion.TrackedMaskPlanner? trackedMaskPlanner;
  motion.EvaluatedTrackedMask? trackedMaskEvaluation;
  String keyframeEasingId = 'easeInOut';
  double keyframeProgress = 0.5;
  String? keyframeCurveNote;
  nle.KeyframeCurveTrack? keyframeCurveTrack;
  double? keyframeEvaluatedValue;
  double? keyframeEvaluatedSpeed;
  String? snapshotRecoveryNote;
  doc.ProjectSnapshotDiff? projectSnapshotDiff;
  doc.CrashRecoveryPlan? crashRecoveryPlan;
  // Phase 14 workbench assembly state.
  String retimePresetId = 'slow-optical';
  String? retimeNote;
  nle.SpeedRampRetimePlan? retimePlan;
  String secondaryQualifierId = 'skin';
  String powerWindowTypeId = 'circle';
  String secondaryCombineId = 'and';
  bool secondaryInvert = false;
  String? secondaryGradeNote;
  color.SecondaryColorGradeNode? secondaryGradeNode;
  color.SecondaryGradePixelResult? secondaryGradeSample;
  double? secondaryMaskAlpha;
  String kineticTitleTemplateId = 'lower_third_broadcast';
  String kineticTitleAspectId = '16x9';
  String kineticTitleStaggerId = 'glyph';
  double kineticTitleProgress = 0.5;
  static const kineticTitleDemoText = 'Studio 标题 Title 🎬';
  String? kineticTitleNote;
  motion.KineticTitleFrameState? kineticTitleFrame;
  doc.ReviewChecklistManager? reviewChecklist;
  String reviewFilterStatusId = 'all';
  String? reviewNote;
  String? reviewExportKind;
  String? reviewChecklistExportPreview;
  // Phase 15 workbench assembly state.
  String autoDuckPresetId = 'podcast_dialogue';
  String? autoDuckNote;
  audio.SidechainDuckingPlan? autoDuckPlan;
  audio.DialogueMusicBalanceReport? autoDuckAudit;
  String filmLookPresetId = 'kodak_2383_print';
  String? filmLookNote;
  color.OpticalLookPipeline? filmLookPipeline;
  color.Rgb? filmLookSample;
  int? filmLookUniformCount;
  double cameraProgress = 0.5;
  String? cameraNote;
  motion.CameraPathEvaluation? cameraEvaluation;
  String transitionPresetId = 'whip_pan_blur';
  double transitionProgress = 0.5;
  motion.CompiledTransitionUniforms? transitionUniforms;
  String subtitleLocaleId = 'zh-Hans';
  String? subtitleNote;
  String? subtitleExportKind;
  String? subtitleExportPreview;
  doc.TranslationGlossary? subtitleGlossary;
  List<doc.GlossaryViolation> subtitleViolations = const [];
  doc.LocaleComplianceReport? subtitleAudit;
  doc.MultilingualSubtitleExport? subtitleExport;
  List<doc.SubtitleLocaleTrack>? subtitleTracks;
  // Phase 16 workbench assembly state.
  String beatMeterId = '4/4';
  String? beatNote;
  audio.BeatMarkerTrack? beatTrack;
  audio.BeatMarkerItem? beatSnapHit;
  bool? beatSnapMissed;
  String lutPresetId = 'teal_orange_cinematic';
  String? lutNote;
  color.CubeLut3D? lut;
  color.LutRgbSample? lutSample;
  String? lutCubePreview;
  String scopeFixtureId = 'legal';
  color.VideoScopeReport? scopeReport;
  String thumbPresetId = 'youtube_16x9';
  String? thumbNote;
  motion.ThumbnailCompositionPlan? thumbPlan;
  String brandKitId = 'creator_clean_dark';
  String brandUsageKind = 'compliant';
  String? brandKitNote;
  doc.BrandKitProfile? brandProfile;
  doc.BrandComplianceReport? brandReport;
  // Phase 17 workbench assembly state.
  String stemTemplateId = 'youtube_creator_mix';
  bool stemDialogueMuted = false;
  double stemDialogueGainDb = 0.0;
  audio.StemMasteringPlan? stemPlan;
  String? stemNote;
  String batchHeroId = 'hero_neutral';
  color.BatchColorSyncReport? batchReport;
  bool batchApplied = false;
  String? batchNote;
  String graphicPresetId = 'chapter_progress_bar';
  String graphicAspectId = '16:9';
  int graphicTimeMs = 8000;
  motion.DataGraphicFrameState? graphicFrame;
  String? graphicNote;
  String relinkFilter = 'all';
  doc.RelinkPlan? relinkPlan;
  List<doc.AssetTagEntry> relinkHits = const [];
  doc.AssetBundleManifest? relinkManifest;
  String? relinkNote;
  // Phase 18 workbench assembly state.
  String jumpCutPresetId = 'podcast_tight';
  nle.SilenceJumpCutPlan? jumpCutPlan;
  String? jumpCutNote;
  String qcProfileId = 'youtube_4k_web';
  exchange.MasterQcReport? qcReport;
  String? qcMarkdown;
  String? qcNote;
  String stabProfileId = 'handheld_natural';
  motion.StabilizationPlanReport? stabPlan;
  String? stabNote;
  String publishPlatformId = 'youtube_long';
  doc.ChapterTimestampBuildResult? publishChapters;
  doc.PlatformMetadataValidationResult? publishPlatform;
  doc.MusicAttributionManifest? publishMusic;
  doc.CreatorPublishBundle? publishBundle;
  String? publishNote;
  // Phase 19 workbench assembly state.
  String syncStrategyId = 'timecode_first';
  audio.MulticamSyncPlan? syncPlan;
  String? syncNote;
  String highlightPresetId = 'tiktok_30s_hook';
  bool highlightPinHook = true;
  nle.HighlightReelPlan? highlightPlan;
  String? highlightNote;
  String proxyPolicyId = 'half_res_h264_fast';
  doc.ProxyTranscodePlan? proxyPlan;
  doc.CacheEvictionPlan? cachePlan;
  String? proxyNote;
  String exportPresetId = 'discord_25mb';
  String exportSceneId = 'high_motion_gaming';
  exchange.ExportQualityComparisonReport? exportReport;
  String? exportNote;
  // Phase 20 workbench assembly state.
  String cleanupPresetId = 'podcast_close_mic';
  audio.DialogueCleanupPlan? cleanupPlan;
  String? cleanupNote;
  String detectorPresetId = 'standard_editorial';
  nle.SceneCutDetectorPlan? detectorPlan;
  String? detectorNote;
  doc.TimelineHealthReport? healthReport;
  doc.TimelineFixPreview? healthPreview;
  String? healthNote;
  String matrixPresetId = 'global_social_pack';
  exchange.DeliverableMatrixPlan? matrixPlan;
  String? matrixNote;
  // Phase 21 workbench assembly state.
  String conformPresetId = 'ebu_r128_broadcast';
  audio.LoudnessConformPlan? conformPlan;
  String? conformNote;
  String brollPresetId = 'explainer_dense';
  nle.BrollInsertPlan? brollPlan;
  String? brollNote;
  doc.ReviewCommentStore? clientReviewStore;
  doc.ReviewPacket? clientReviewPacket;
  String? clientReviewMarkdown;
  String? clientReviewNote;
  double lookMatchStrength = 1.0;
  color.LookMatchPlan? lookMatchPlan;
  String? lookMatchNote;
  String roomTonePresetId = 'dialogue_edit';
  audio.RoomTonePlan? roomTonePlan;
  String? roomToneNote;
  String fillerCutPresetId = 'interview_safe';
  nle.FillerCutOutcome? fillerCutOutcome;
  nle.FillerCutPlan? fillerCutPlan;
  String? fillerCutMissingCode;
  String? fillerCutNote;
  String captionBurninPresetId = 'tiktok_center';
  motion.CaptionBurninPlan? captionBurninPlan;
  String? captionBurninNote;
  String chromaKeyPresetId = 'studio_green';
  motion.ChromaKeyPlan? chromaKeyPlan;
  String? chromaKeyNote;
  // Phase 23 workbench assembly state.
  String dubConformPresetId = 'interview_vo';
  audio.DubConformPlan? dubConformPlan;
  String? dubConformMissingCode;
  String? dubConformNote;
  String speakerEnergyPresetId = 'talk_show';
  nle.SpeakerEnergyAutoSwitchOutcome? speakerEnergyOutcome;
  nle.SpeakerEnergyAutoSwitchPlan? speakerEnergyPlan;
  String? speakerEnergyNote;
  String chapterSuggestPresetId = 'youtube_generic';
  doc.ChapterSuggestPlan? chapterSuggestPlan;
  String? chapterSuggestMissingCode;
  String? chapterSuggestNote;
  String deliveryBumperPresetId = 'youtube_standard';
  motion.DeliveryBumperPlan? deliveryBumperPlan;
  String? deliveryBumperNote;
  String editJoinSmoothPresetId = 'jump_cut_soft';
  audio.EditJoinSmoothPlan? editJoinSmoothPlan;
  String? editJoinSmoothNote;
  String editTransitionPresetId = 'youtube_dissolve';
  motion.EditTransitionPlan? editTransitionPlan;
  String? editTransitionNote;
  String splitEditHandlePresetId = 'interview_natural';
  nle.SplitEditHandleOutcome? splitEditHandleOutcome;
  nle.SplitEditHandlePlan? splitEditHandlePlan;
  String? splitEditHandleMissingCode;
  String? splitEditHandleNote;
  String broadcastLegalizePresetId = 'broadcast_legal';
  color.BroadcastLegalizePlan? broadcastLegalizePlan;
  String? broadcastLegalizeNote;
  String socialFitPresetId = 'youtube_letterbox';
  motion.SocialFitPlan? socialFitPlan;
  String? socialFitNote;
  String privacyBlurPresetId = 'boxblur_soft';
  exchange.PrivacyBlurPlan? privacyBlurPlan;
  String? privacyBlurMissingCode;
  String? privacyBlurNote;
  String deflickerPresetId = 'interview_lights';
  color.DeflickerPlan? deflickerPlan;
  String? deflickerNote;
  String declickPresetId = 'dialogue_pops';
  audio.DeclickPlan? declickPlan;
  String? declickNote;
  String deinterlacePresetId = 'broadcast_tff';
  motion.DeinterlacePlan? deinterlacePlan;
  String? deinterlaceNote;
  String letterboxCropPresetId = 'cinema_letterbox_unwrap';
  exchange.LetterboxCropPlan? letterboxCropPlan;
  String? letterboxCropMissingCode;
  String? letterboxCropNote;
  String denoisePresetId = 'interview_light';
  color.DenoisePlan? denoisePlan;
  String? denoiseNote;
  String adeclipPresetId = 'dialogue_soft';
  audio.AdeclipPlan? adeclipPlan;
  String? adeclipNote;
  String bookendFadePresetId = 'soft_black_inout';
  motion.BookendFadePlan? bookendFadePlan;
  String? bookendFadeNote;
  String deliveryWatermarkPresetId = 'corner_bug_text';
  exchange.DeliveryWatermarkPlan? deliveryWatermarkPlan;
  String? deliveryWatermarkMissingCode;
  String? deliveryWatermarkNote;
  String whiteBalancePresetId = 'daylight_5600';
  color.WhiteBalancePlan? whiteBalancePlan;
  String? whiteBalanceNote;
  String bookendAfadePresetId = 'soft_hsin_inout';
  audio.BookendAfadePlan? bookendAfadePlan;
  String? bookendAfadeNote;
  String freezeHoldPresetId = 'tail_hold_1s';
  motion.FreezeHoldPlan? freezeHoldPlan;
  String? freezeHoldNote;
  String deliveryOrientationPresetId = 'rotate_clock_90';
  exchange.DeliveryOrientationPlan? deliveryOrientationPlan;
  String? deliveryOrientationMissingCode;
  String? deliveryOrientationNote;
  String sharpenPresetId = 'subtle_luma';
  color.SharpenPlan? sharpenPlan;
  String? sharpenNote;
  String avDelayPresetId = 'audio_lag_40ms';
  audio.AvDelayPlan? avDelayPlan;
  String? avDelayNote;
  String deskewRotatePresetId = 'deskew_ccw_1deg';
  motion.DeskewRotatePlan? deskewRotatePlan;
  String? deskewRotateNote;
  String deliveryFlipPresetId = 'mirror_horizontal';
  exchange.DeliveryFlipPlan? deliveryFlipPlan;
  String? deliveryFlipMissingCode;
  String? deliveryFlipNote;
  String debandPresetId = 'subtle_deband';
  color.DebandPlan? debandPlan;
  String? debandNote;
  String rumbleHighpassPresetId = 'rumble_cut_40';
  audio.RumbleHighpassPlan? rumbleHighpassPlan;
  String? rumbleHighpassNote;
  String expandRotatePresetId = 'expand_ccw_30deg';
  motion.ExpandRotatePlan? expandRotatePlan;
  String? expandRotateNote;
  String deliveryPhotosensitivityPresetId = 'photosens_standard';
  exchange.DeliveryPhotosensitivityPlan? deliveryPhotosensitivityPlan;
  String? deliveryPhotosensitivityMissingCode;
  String? deliveryPhotosensitivityNote;
  String deblockPresetId = 'subtle_deblock';
  color.DeblockPlan? deblockPlan;
  String? deblockNote;
  String hissLowpassPresetId = 'hiss_cut_8k';
  audio.HissLowpassPlan? hissLowpassPlan;
  String? hissLowpassNote;
  String keystonePerspectivePresetId = 'keystone_mild';
  motion.KeystonePerspectivePlan? keystonePerspectivePlan;
  String? keystonePerspectiveNote;
  String deliveryDelogoPresetId = 'delogo_exact';
  exchange.DeliveryDelogoPlan? deliveryDelogoPlan;
  String? deliveryDelogoMissingCode;
  String? deliveryDelogoNote;
  String colorspaceMatrixPresetId = 'matrix_601_525_to_709';
  color.ColorspaceMatrixPlan? colorspaceMatrixPlan;
  String? colorspaceMatrixMissingCode;
  String? colorspaceMatrixNote;
  String mainsHumNotchPresetId = 'hum_notch_50';
  audio.MainsHumNotchPlan? mainsHumNotchPlan;
  String? mainsHumNotchNote;
  String inverseTelecinePresetId = 'ivtc_23_tff';
  motion.InverseTelecinePlan? inverseTelecinePlan;
  String? inverseTelecineNote;
  String deliveryFillbordersPresetId = 'fill_smear';
  exchange.DeliveryFillbordersPlan? deliveryFillbordersPlan;
  String? deliveryFillbordersMissingCode;
  String? deliveryFillbordersNote;
  String chromaNrPresetId = 'chromanr_medium';
  color.ChromanrPlan? chromaNrPlan;
  String? chromaNrMissingCode;
  String? chromaNrNote;
  String aemphasisPresetId = 'deemph_cd';
  audio.AemphasisPlan? aemphasisPlan;
  String? aemphasisNote;
  String frameShearPresetId = 'shear_horizontal';
  motion.ShearPlan? frameShearPlan;
  String? frameShearNote;
  String deliveryScalePresetId = 'scale_1920x1080';
  exchange.DeliveryScalePlan? deliveryScalePlan;
  String? deliveryScaleMissingCode;
  String? deliveryScaleNote;
  String chromaShiftPresetId = 'chroma_shift_mild';
  color.ChromashiftPlan? chromaShiftPlan;
  String? chromaShiftMissingCode;
  String? chromaShiftNote;
  String extraStereoPresetId = 'stereo_widen_mild';
  audio.ExtrastereoPlan? extraStereoPlan;
  String? extraStereoNote;
  String directionalBlurPresetId = 'dblur_horizontal';
  motion.DblurPlan? directionalBlurPlan;
  String? directionalBlurNote;
  String deliveryCropPresetId = 'crop_160x90';
  exchange.DeliveryCropPlan? deliveryCropPlan;
  String? deliveryCropMissingCode;
  String? deliveryCropNote;
  String exposureCompPresetId = 'exposure_plus_half';
  color.ExposurePlan? exposureCompPlan;
  String? exposureCompMissingCode;
  String? exposureCompNote;
  String dynaudNormPresetId = 'dynaudnorm_mild';
  audio.DynaudnormPlan? dynaudNormPlan;
  String? dynaudNormNote;
  String smartBlurPresetId = 'smartblur_mild';
  motion.SmartblurPlan? smartBlurPlan;
  String? smartBlurNote;
  String deliveryBlackPadPresetId = 'pad_black_1s';
  exchange.DeliveryBlackPadPlan? deliveryBlackPadPlan;
  String? deliveryBlackPadMissingCode;
  String? deliveryBlackPadNote;
  String colorHoldPresetId = 'colorhold_red';
  color.ColorholdPlan? colorHoldPlan;
  String? colorHoldMissingCode;
  String? colorHoldNote;
  String audioPadPresetId = 'apad_1s';
  audio.ApadPlan? audioPadPlan;
  String? audioPadNote;
  // Phase 36 · 成片精修烘焙（渲染队列；隔离于 p35-* / Phase 9–34 前缀）
  bool finisherBakeMotionEnabled = true;
  bool finisherBakeColorEnabled = true;
  bool finisherBakeDeliveryEnabled = true;
  bool finisherBakeDeliveryCropEnabled = true;
  bool finisherBakeAudioEnabled = true;
  String finisherBakeMotionPresetId = motion.motionBakeSmartblurMildId;
  String finisherBakeColorPresetId = 'color_bake_colorhold_red';
  String finisherBakeDeliveryPresetId = 'delivery_bake_crop_then_black_1s';
  String finisherBakeAudioPresetId =
      audio.AudioFinisherBakePresetId.audioBakeDynaudnormMildThenApad1s.id;
  motion.MotionFinisherBakePlan? finisherBakeMotionPlan;
  color.ColorFinisherBakePlan? finisherBakeColorPlan;
  exchange.DeliveryFinisherBakePlan? finisherBakeDeliveryPlan;
  audio.AudioFinisherBakePlan? finisherBakeAudioPlan;
  String finisherBakeVideoFilterGraph = '';
  String finisherBakeAudioFilterGraph = '';
  String? finisherBakeNote;
  void clearInputs() {
    pixels.clear();
    pcm.clear();
  }

  WorkbenchClip? get clip =>
      session.selected.firstOrNull ?? session.clips.firstOrNull;
  String get clipId => clip?.id ?? 'none';
  Map<String, dynamic> get data => session.professionalData;
  Map<String, dynamic> get config {
    final all = data['clips'];
    final value = all is Map ? all[clipId] : null;
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  double number(String key, double fallback) {
    final v = config[key];
    return v is num && v.isFinite ? v.toDouble() : fallback;
  }

  bool flag(String key) => config[key] == true;
  String text(String key, String fallback) =>
      config[key] is String ? config[key] as String : fallback;
  void set(String key, Object? value) {
    if (session.hasActivePanelSession) {
      final live = session.professionalPanelPreview;
      final clipsSrc = live['clips'];
      final all = clipsSrc is Map
          ? Map<String, dynamic>.from(clipsSrc)
          : <String, dynamic>{};
      final current = all[clipId];
      final clipMap = current is Map
          ? Map<String, dynamic>.from(current)
          : <String, dynamic>{};
      clipMap[key] = value;
      all[clipId] = clipMap;
      final next = Map<String, dynamic>.from(live);
      next['clips'] = all;
      session.commitProfessionalPanelPreview(
        next,
        message: '已更新 $key · ${clip?.label ?? "无片段"}',
      );
      return;
    }
    final d = data, all = Map<String, dynamic>.from(d['clips'] as Map? ?? {});
    all[clipId] = {...config, key: value};
    d['clips'] = all;
    session.commitProfessional(
      d,
      message: '已更新 $key · ${clip?.label ?? "无片段"}',
    );
  }

  void setMany(Map<String, Object?> updates, {String? message}) {
    if (updates.isEmpty) return;
    final msg =
        message ?? '已更新 ${updates.keys.join(",")} · ${clip?.label ?? "无片段"}';
    if (session.hasActivePanelSession) {
      final live = session.professionalPanelPreview;
      final clipsSrc = live['clips'];
      final all = clipsSrc is Map
          ? Map<String, dynamic>.from(clipsSrc)
          : <String, dynamic>{};
      final current = all[clipId];
      final clipMap = current is Map
          ? Map<String, dynamic>.from(current)
          : <String, dynamic>{};
      clipMap.addAll(updates);
      all[clipId] = clipMap;
      final next = Map<String, dynamic>.from(live);
      next['clips'] = all;
      session.commitProfessionalPanelPreview(next, message: msg);
      return;
    }
    final d = data, all = Map<String, dynamic>.from(d['clips'] as Map? ?? {});
    all[clipId] = {...config, ...updates};
    d['clips'] = all;
    session.commitProfessional(d, message: msg);
  }

  double colorWheelMaster(String group) {
    final spec = ColorWheelGroupSpec.byGroup(group);
    return number(spec.group, spec.defaultMaster);
  }

  double colorWheelChannelOffset(String group, String channel) =>
      number('$group$channel', 0.0);

  double colorWheelChannelRawFinal(String group, String channel) =>
      colorWheelMaster(group) + colorWheelChannelOffset(group, channel);

  double colorWheelChannelFinal(String group, String channel) {
    final spec = ColorWheelGroupSpec.byGroup(group);
    return colorWheelChannelRawFinal(
      group,
      channel,
    ).clamp(spec.min, spec.max).toDouble();
  }

  bool isColorWheelChannelClamped(String group, String channel) {
    final spec = ColorWheelGroupSpec.byGroup(group);
    final raw = colorWheelChannelRawFinal(group, channel);
    return raw < spec.min - 1e-9 || raw > spec.max + 1e-9;
  }

  ({double x, double y}) colorWheelDotVector(String group) {
    final spec = ColorWheelGroupSpec.byGroup(group);
    return spec.wheelVectorFromOffsets(
      r: colorWheelChannelOffset(group, 'R'),
      g: colorWheelChannelOffset(group, 'G'),
      b: colorWheelChannelOffset(group, 'B'),
    );
  }

  void setColorWheelOffsets(
    String group, {
    required double r,
    required double g,
    required double b,
  }) {
    ColorWheelGroupSpec.byGroup(group);
    setMany(
      {'${group}R': r, '${group}G': g, '${group}B': b},
      message: '已更新 $group 色轮 · ${clip?.label ?? "无片段"}',
    );
  }

  /// Writes channel offset from a user-entered final value [inputFinalValue].
  /// Clamps [inputFinalValue] to the group's range, stores offset = clamped - master,
  /// and returns true if clamping occurred.
  bool setColorWheelChannelFinalValue(
    String group,
    String channel,
    double inputFinalValue,
  ) {
    final spec = ColorWheelGroupSpec.byGroup(group);
    final clamped = inputFinalValue.clamp(spec.min, spec.max).toDouble();
    final wasClamped =
        inputFinalValue < spec.min - 1e-9 || inputFinalValue > spec.max + 1e-9;
    final offset = clamped - colorWheelMaster(group);
    set('$group$channel', offset);
    return wasClamped;
  }


  String? selectedTrimEdge;
  bool allowDesyncForTrim = false;
  int? jlCutFrames;
  final List<NestedEntryFrame> nestedEntryStack = [];
  Map<String, dynamic>? nestedChildWorkingCopy;
  String? nestedChildOriginalDuration;
  List<String> multicamAngleClipIds = [];
  List<String> multicamFlattenPreview = [];
  bool multicamFlattenAwaitingConfirm = false;

  ProfessionalEditMode? _editMode;

  ProfessionalEditMode get mode =>
      _editMode ??
      ProfessionalEditMode.values.firstWhere(
        (v) => v.name == data['editMode'],
        orElse: () => ProfessionalEditMode.select,
      );

  void setMode(ProfessionalEditMode mode) {
    _editMode = mode;
    status('专业编辑模式：${mode.name}');
  }

  void status(String message) => session.professionalStatus(message);
  static const motionPropertyIds = <String>[
    'opacity',
    'crop.left',
    'crop.right',
    'crop.top',
    'crop.bottom',
    'position.x',
    'position.y',
    'anchor.x',
    'anchor.y',
    'scale.x',
    'scale.y',
    'rotation',
    'audio.gainDb',
  ];

  String selectedMotionProperty = 'opacity';

  bool lockInspectorScrollForCurve = false;

  void setCurveCanvasScrollLock(bool locked) {
    if (lockInspectorScrollForCurve == locked) return;
    lockInspectorScrollForCurve = locked;
    session.bumpClosedItems();
  }

  void selectMotionProperty(String id) {
    if (!motionPropertyIds.contains(id)) return;
    selectedMotionProperty = id;
    session.bumpClosedItems();
  }

  Map<String, dynamic> _motionCurveBuckets() {
    final raw = config['curve'];
    if (raw is! Map) return <String, dynamic>{};
    final map = Map<String, dynamic>.from(raw);
    if (map['keys'] is List) {
      final prop = '${map['property'] ?? 'opacity'}';
      return <String, dynamic>{prop: map};
    }
    return map;
  }

  motion.KeyframeTrack? storedMotionCurve([String? property]) {
    final id = property ?? selectedMotionProperty;
    final raw = config['curve'];
    final isLegacySingleTrack = raw is Map && raw['keys'] is List;
    final bucket = _motionCurveBuckets()[id];
    if (bucket is! Map) return null;
    try {
      final track = motion.parseClipMotionCurveBucket(
        bucket,
        expectedProperty: id,
        requirePropertyMatch: !isLegacySingleTrack,
      );
      if (track.keys.isEmpty) return null;
      return track;
    } catch (_) {
      return null;
    }
  }

  void writeMotionCurve(motion.KeyframeTrack track) {
    final buckets = _motionCurveBuckets();
    final json = Map<String, dynamic>.from(track.toJson());
    json['property'] = selectedMotionProperty;
    json['schema'] = motion.AnimatedPropertySchema.registered(
      selectedMotionProperty,
    ).toJson();
    buckets[selectedMotionProperty] = json;
    set('curve', buckets);
  }

  String motionPropertyStatus(String id) {
    if (id == 'opacity') {
      return '文档通道已接入；本页曲线已接入节目监视器与桌面导出（Web 导出含曲线时显式拒绝）';
    }
    if (id == 'audio.gainDb') {
      return '文档增益关键帧与本页 audio.gainDb 曲线均已接入节目监视器与桌面导出（本页曲线默认 0 dB，作为增量叠加于片段基础增益）';
    }
    return '本页曲线已接入节目监视器与桌面导出（Web 导出含曲线时显式拒绝）';
  }

  motion.KeyframeTrack get motionTrack {
    final stored = storedMotionCurve();
    if (stored != null) return stored;
    final defaultValue = motion.defaultValueForMotionProperty(
      selectedMotionProperty,
    );
    return motion.KeyframeTrack(
      property: selectedMotionProperty,
      schema: motion.AnimatedPropertySchema.registered(selectedMotionProperty),
      keys: [
        motion.BezierKeyframe(time: 0, value: defaultValue),
        motion.BezierKeyframe(
          time: math.max(.001, (clip?.durationUs ?? 1000000) / 1e6),
          value: defaultValue,
        ),
      ],
    );
  }

  motion.SpeedRampCurve get ramp {
    final preset = motion.SpeedRampPreset.values.firstWhere(
      (p) => p.name == text('ramp', 'montage'),
      orElse: () => motion.SpeedRampPreset.montage,
    );
    final c = motion.SpeedRampCurve.preset(
      preset,
      sourceDuration: math.max(.001, (clip?.durationUs ?? 1000000) / 1e6),
      // Slice A: legacy reverse/freeze flags must not enter the motion curve.
      reverse: false,
      preservePitch: flag('preservePitch'),
    );
    return motion.SpeedRampCurve(
      points: c.points,
      reverse: false,
      preservePitch: c.preservePitch,
      freezes: const [],
    );
  }

  motion.MaskStack get masks {
    final raw = text('mask', 'none');
    if (raw.isEmpty || raw == 'none') {
      return motion.MaskStack(const []);
    }
    motion.MaskShape? kind;
    for (final v in motion.MaskShape.values) {
      if (v.name == raw) {
        kind = v;
        break;
      }
    }
    if (kind == null) {
      return motion.MaskStack(const []);
    }
    return motion.MaskStack([
      motion.MaskStackEntry(
        motion.ShapeMask(
          id: 'mask-$clipId',
          shape: kind,
          feather: number('feather', 0).clamp(0.0, 1.0),
          invert: flag('maskInvert'),
          polygon: [
            motion.MotionPoint(-.5, -.5),
            motion.MotionPoint(.5, -.5),
            motion.MotionPoint(0, .5),
          ],
        ),
      ),
    ]);
  }

  List<motion.AdjustmentLayerClip> get adjustments => flag('adjustment')
      ? [
          motion.AdjustmentLayerClip(
            id: 'adjust-$clipId',
            start: 0,
            end: math.max(.001, (clip?.durationUs ?? 1000000) / 1e6),
            trackIndex: 1,
            effects: [
              motion.AdjustmentEffect(
                id: 'color.exposure',
                parameters: {'stops': number('lift', 0)},
              ),
            ],
            intensityTrack: motionTrack,
            masks: masks,
          ),
        ]
      : [];
  bool isAudioTrack(String id) {
    final kinds = session.professionalPanelPreview['trackKinds'];
    return kinds is Map && kinds.containsKey(id)
        ? kinds[id] == 'audio'
        : id.startsWith('A');
  }

  MediaCacheSource? sourceFor(WorkbenchClip c) =>
      session.mediaSources[c.assetId ?? c.id];
  Future<void> readPixels() async {
    final c = clip, cache = filmstripCache;
    if (c == null || cache == null || sourceFor(c) == null) {
      status('无真实帧缓存；不以参考帧伪造像素示波器');
      return;
    }
    final source = sourceFor(c)!, draft = session.boundDraftId;
    try {
      final localUs = (session.playheadUs - c.startUs).clamp(0, c.durationUs);
      final sourceTimeUs = c.sourceInUs + (localUs * c.rate).round();
      final frames = await cache.read(
        FilmstripRequest(
          source,
          frameCount: 1,
          sourceInUs: sourceTimeUs,
          sourceSpanUs: 1,
        ),
      );
      if (frames == null || frames.isEmpty) {
        status('未生成真实抽取帧');
        return;
      }
      final codec = await ui.instantiateImageCodec(
        frames.first,
        targetWidth: 64,
      );
      try {
        final frame = await codec.getNextFrame();
        try {
          final bytes = await frame.image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          if (bytes != null &&
              session.boundDraftId == draft &&
              sourceFor(c)?.sourceHash == source.sourceHash) {
            pixels[c.id] = ProfessionalPixels(
              frame.image.width,
              frame.image.height,
              bytes.buffer.asUint8List(),
            );
            pixelSamplePlayheadUs[c.id] = session.playheadUs;
            pixelSampleSourceUs[c.id] = sourceTimeUs;
            pixelSampleClipId = c.id;
            status('已采样真实抽取帧像素（缩略图，非 GPU 实时解码）');
          }
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
    } catch (e) {
      status('真实帧采样失败：$e');
    }
  }

  Future<void> readPcm() async {
    final c = clip, loader = pcmLoader;
    if (c == null || loader == null || sourceFor(c) == null) {
      status('无 PCM 解码委托；峰值缓存不能还原真实 PCM');
      return;
    }
    final source = sourceFor(c)!, draft = session.boundDraftId;
    try {
      final buffer = await loader(source);
      if (session.boundDraftId != draft ||
          sourceFor(c)?.sourceHash != source.sourceHash) {
        return;
      }
      if (buffer == null) {
        status('未生成 PCM');
        return;
      }
      pcm[c.id] = buffer.copy();
      status('已读取真实 PCM ${buffer.frames} 帧；未声明设备播放完成');
    } catch (e) {
      status('PCM 解码失败：$e');
    }
  }

  final pixelSamplePlayheadUs = <String, int>{};
  final pixelSampleSourceUs = <String, int>{};
  String? pixelSampleClipId;
  final lutImportErrors = <String, String>{};

  bool get scopesStale {
    final id = clipId;
    if (!pixels.containsKey(id)) return false;
    final sampled = pixelSamplePlayheadUs[id];
    return sampled != null && sampled != session.playheadUs;
  }

  int? get sampledSourceUs => pixelSampleSourceUs[clipId];

  String? importStageCube(String stage, String cubeText) {
    if (!const {'inputLut', 'creativeLut', 'outputLut'}.contains(stage)) {
      return '未知 LUT 段';
    }
    try {
      final parsed = prefab.CubeLut.parseText(cubeText);
      set('${stage}Data', {
        'name': parsed.title,
        'size': parsed.size,
        'cubeText': cubeText,
      });
      lutImportErrors.remove(stage);
      return null;
    } catch (error) {
      final reason = '无法解析 .cube：$error';
      lutImportErrors[stage] = reason;
      return reason;
    }
  }

  List<Map<String, double>> curvePoints(String key) {
    final raw = config[key];
    if (raw is List && raw.isNotEmpty) {
      final points = <Map<String, double>>[];
      for (final item in raw) {
        if (item is Map && item['x'] is num && item['y'] is num) {
          points.add({
            'x': (item['x'] as num).toDouble(),
            'y': (item['y'] as num).toDouble(),
          });
        }
      }
      if (points.length >= 2) {
        points.sort((a, b) => a['x']!.compareTo(b['x']!));
        return points;
      }
    }
    if (key == 'lumaCurvePoints' && text('rgbCurve', 'linear') == 'contrast') {
      return [
        {'x': 0, 'y': 0},
        {'x': 0.5, 'y': 0.6},
        {'x': 1, 'y': 1},
      ];
    }
    return [
      {'x': 0, 'y': 0},
      {'x': 1, 'y': 1},
    ];
  }

  color.MonotoneCubicSpline _spline(String key) {
    return color.MonotoneCubicSpline([
      for (final p in curvePoints(key)) color.CurveControlPoint(p['x']!, p['y']!),
    ]);
  }

  List<Map<String, double>> clampCurvePoint(
    String key,
    int index,
    double x,
    double y,
  ) {
    final points = [
      for (final p in curvePoints(key)) {'x': p['x']!, 'y': p['y']!},
    ];
    if (index < 0 || index >= points.length) return points;
    final yy = y.clamp(0.0, 1.0);
    if (index == 0 || index == points.length - 1) {
      points[index]['y'] = yy;
      return points;
    }
    final minX = points[index - 1]['x']! + 0.01;
    final maxX = points[index + 1]['x']! - 0.01;
    points[index]['x'] = x.clamp(minX, maxX);
    points[index]['y'] = yy;
    return points;
  }

  void setCurvePoint(String key, int index, double x, double y) {
    set(key, clampCurvePoint(key, index, x, y));
  }

  double evaluateCurve(String key, double x) => _spline(key).evaluate(x);

  void addCurvePoint(String key) {
    final points = [
      for (final p in curvePoints(key)) {'x': p['x']!, 'y': p['y']!},
    ];
    var best = 0;
    var gap = 0.0;
    for (var i = 0; i < points.length - 1; i++) {
      final g = points[i + 1]['x']! - points[i]['x']!;
      if (g > gap) {
        gap = g;
        best = i;
      }
    }
    if (gap < 0.02) return;
    final x = (points[best]['x']! + points[best + 1]['x']!) / 2;
    final y = (points[best]['y']! + points[best + 1]['y']!) / 2;
    points.insert(best + 1, {'x': x, 'y': y.clamp(0.0, 1.0)});
    set(key, points);
  }

  void deleteCurvePoint(String key, int index) {
    final points = [
      for (final p in curvePoints(key)) {'x': p['x']!, 'y': p['y']!},
    ];
    if (index <= 0 || index >= points.length - 1) return;
    points.removeAt(index);
    set(key, points);
  }

  ProfessionalPixels? get gradedPixels {
    final input = pixels[clipId];
    if (input == null) return null;
    final spec = color.ClipColorGradeSpec.fromProfessionalClipConfig(config);
    final output = color.applyClipColorGradeToRgba8(
      Uint8List.fromList(input.rgba),
      spec,
    );
    return ProfessionalPixels(input.width, input.height, output);
  }

  color.VideoScopeSet? get scopes {
    final p = gradedPixels;
    return p == null
        ? null
        : const color.VideoScopesAnalyzer(
            lumaBins: 64,
            vectorscopeSize: 64,
          ).analyzeRgba8(p.rgba, width: p.width, height: p.height);
  }

  audio.AudioBuffer? mix() {
    final buffers = <String, audio.AudioBuffer>{};
    final strips = <audio.MixerTrack>[];
    for (final t in session.tracks.where((t) => isAudioTrack(t.id))) {
      final candidates = session.clips
          .where((c) => c.trackId == t.id && pcm[c.id] != null)
          .toList();
      if (candidates.isEmpty) continue;
      // Explicit bounded per-strip audition: selected/source PCM, not a timeline render.
      final c = candidates.first, buffer = pcm[c.id]!;
      buffers[t.id] = buffer;
      final stored = data['mixer'] is Map ? (data['mixer'] as Map)[t.id] : null;
      final m = stored is Map ? stored : const {};
      strips.add(
        audio.MixerTrack(
          id: t.id,
          faderDb: (m['gain'] as num? ?? t.gainDb).toDouble(),
          pan: (m['pan'] as num? ?? 0).toDouble(),
          muted: t.muted,
          solo: t.solo,
          eq: m['eq'] == true
              ? audio.ThreeBandParametricEq(sampleRate: buffer.sampleRate)
              : null,
          compressor: m['compressor'] == true
              ? audio.DynamicsCompressor(sampleRate: buffer.sampleRate)
              : null,
          gate: m['gate'] == true
              ? audio.NoiseGate(sampleRate: buffer.sampleRate)
              : null,
        ),
      );
    }
    if (buffers.isEmpty) return null;
    if (buffers.values.map((b) => b.sampleRate).toSet().length != 1) {
      throw StateError('PCM 采样率不同，需显式重采样后再混音');
    }
    if (data['ducking'] == true) {
      if (buffers.length < 2) throw StateError('自动闪避需要独立背景与人声 PCM');
      final keys = buffers.keys.toList(),
          bed = buffers[keys.first]!,
          voice = buffers[keys[1]]!;
      buffers[keys.first] = audio.AutoDuckingProcessor(
        sampleRate: bed.sampleRate,
      ).process(program: bed, sidechain: voice).$1;
    }
    return audio.AudioMixerGraph(
      sampleRate: buffers.values.first.sampleRate,
      tracks: strips,
    ).mix(buffers).master;
  }


  audio.AudioBuffer? timelineMixBuffer;
  String? timelineMixNote;
  List<String> timelineMixAudibleTracks = [];
  final List<Map<String, Object>> beatCandidates = [];
  bool get mixerTwoPassEnabled {
    final raw = session.professionalPanelPreview['mixerTwoPass'];
    return raw is Map && raw['enabled'] == true;
  }

  double get mixerTwoPassTargetLufs {
    final raw = session.professionalPanelPreview['mixerTwoPass'];
    final v = raw is Map ? raw['targetLufs'] : null;
    return v is num && v.isFinite ? v.toDouble() : -14.0;
  }

  double get mixerTwoPassCeilingDbTp {
    final raw = session.professionalPanelPreview['mixerTwoPass'];
    final v = raw is Map ? raw['ceilingDbTp'] : null;
    return v is num && v.isFinite ? v.toDouble() : -1.0;
  }
  String? mixerTwoPassNote;
  audio.AudioBuffer? mixerTwoPassBuffer;
  _ActiveMixerLufsRun? _activeMixerLufsRun;
  _PublishedMixerLufsRecord? _lastPublishedMixerLufs;
  int _mixerLufsSeq = 0;

  @visibleForTesting
  Future<void> Function(String stage)? debugMixerLufsYieldHook;

  @visibleForTesting
  Future<void> Function()? debugMixerLufsOnPreemptExitHook;

  @visibleForTesting
  int debugMixerLufsStage1Count = 0;

  @visibleForTesting
  int debugMixerLufsStage2Count = 0;

  bool get mixerTwoPassScheduledBusy => _activeMixerLufsRun != null;

  bool get mixerTwoPassResultStale {
    final pub = _lastPublishedMixerLufs;
    if (pub == null) return false;
    if (session.boundDraftId != pub.draftId ||
        session.projectGeneration != pub.generation) {
      _lastPublishedMixerLufs = null;
      return false;
    }
    return pub.stale;
  }

  Map<String, dynamic>? _storedNleJson() {
    final stored = data['nleDocument'];
    if (stored is Map) return Map<String, dynamic>.from(stored);
    return null;
  }

  Map? _documentClipIn(Map<String, dynamic> json, String clipId) {
    for (final seq in json['sequences'] as List? ?? const []) {
      if (seq is! Map) continue;
      for (final track in seq['tracks'] as List? ?? const []) {
        if (track is! Map) continue;
        for (final item in track['items'] as List? ?? const []) {
          if (item is Map && item['id'] == clipId) return item;
        }
      }
    }
    return null;
  }

  Map? _clipGainEffect(String clipId) {
    final json = _storedNleJson();
    if (json == null) return null;
    return _clipGainEffectIn(json, clipId);
  }

  Map? _clipGainEffectIn(Map<String, dynamic> json, String clipId) {
    final clip = _documentClipIn(json, clipId);
    if (clip == null) return null;
    final ids = clip['effectIds'];
    if (ids is! List) return null;
    for (final id in ids) {
      for (final effect in json['effects'] as List? ?? const []) {
        if (effect is Map && effect['id'] == id && effect['type'] == 'gain') {
          return effect;
        }
      }
    }
    return null;
  }

  bool clipGainKeyframesNonEmpty(String clipId) {
    final effect = _clipGainEffect(clipId);
    final keys = effect == null ? null : effect['keyframes'];
    return keys is List && keys.isNotEmpty;
  }

  double clipStaticGainDbForMixer(WorkbenchClip clip) {
    if (clipGainKeyframesNonEmpty(clip.id)) {
      final effect = _clipGainEffect(clip.id);
      final params = effect?['parameters'];
      if (params is Map && params['gainDb'] is num) {
        return (params['gainDb'] as num).toDouble();
      }
    }
    return clip.gainDb;
  }

  double clipGainDbAtLocalSeconds(WorkbenchClip clip, double localSeconds) {
    final effect = _clipGainEffect(clip.id);
    final keys = effect == null ? null : effect['keyframes'];
    if (effect == null || keys is! List || keys.isEmpty) {
      return clip.gainDb;
    }
    // Non-empty document keyframes never fall back to the session clip gain.
    return doc.gainDbAt(
      effect,
      doc.Q.of((localSeconds * 1000000).round(), 1000000),
    );
  }

  List<Map<String, String>> mixerAutomationRows(String trackId) {
    final rows = <Map<String, String>>[];
    final json = _storedNleJson();
    if (json == null) return rows;
    for (final clip in session.clips.where((c) => c.trackId == trackId)) {
      final effect = _clipGainEffectIn(json, clip.id);
      final keys = effect == null ? null : effect['keyframes'];
      if (keys is! List || keys.isEmpty) continue;
      for (final key in keys) {
        if (key is! Map) continue;
        rows.add({
          'clipId': clip.id,
          'localTime': _mixerLocalTime(key['localTime']),
          'value': '${key['value']}',
          'interpolation': '${key['interpolation'] ?? 'linear'}',
        });
      }
    }
    return rows;
  }

  String _mixerLocalTime(Object? time) {
    if (time is Map && time['n'] != null && time['d'] is num) {
      final n = double.tryParse('${time['n']}');
      final d = (time['d'] as num).toDouble();
      if (n != null && d != 0) {
        return '片段内 ${(n / d).toStringAsFixed(3)}s';
      }
    }
    return '$time';
  }

  audio.AudioBuffer? evaluateTimelineMix() {
    _invalidateActiveMixerLufsRun(suppressedNote: true);
    _lastPublishedMixerLufs = null;
    return _evaluateTimelineMixCore();
  }

  audio.AudioBuffer? _evaluateTimelineMixCore({_TimelineMixScratch? scratch}) {
    void writeFailure(String note) {
      if (scratch != null) {
        scratch.buffer = null;
        scratch.audibleTracks = const [];
        scratch.note = note;
      } else {
        timelineMixNote = note;
        status(timelineMixNote!);
      }
    }

    if (scratch != null) {
      scratch.buffer = null;
      scratch.audibleTracks = const [];
      scratch.note = null;
    } else {
      timelineMixBuffer = null;
      timelineMixAudibleTracks = [];
      mixerTwoPassBuffer = null;
      mixerTwoPassNote = null;
    }
    if (pcmLoader == null) {
      writeFailure('当前平台未注入 PCM 解码加载器，无法执行离线混音');
      return null;
    }
    final audioTracks = session.tracks.where((t) => isAudioTrack(t.id)).toList();
    final loaded = <WorkbenchClip>[];
    for (final track in audioTracks) {
      for (final clip in session.clips.where((c) => c.trackId == track.id)) {
        if (pcm[clip.id] != null) loaded.add(clip);
      }
    }
    if (loaded.isEmpty) {
      writeFailure('无 PCM 解码委托；峰值缓存不能还原真实 PCM');
      return null;
    }
    final document = _storedNleJson();
    final missingPcm = <String>[];
    for (final track in audioTracks) {
      for (final clip in session.clips.where((c) => c.trackId == track.id)) {
        if (pcm[clip.id] != null) continue;
        final item = document == null ? null : _documentClipIn(document, clip.id);
        if (item != null && item['source'] == null) continue; // timeline gap
        missingPcm.add(clip.id);
      }
    }
    final sampleRate = pcm[loaded.first.id]!.sampleRate;
    if (loaded.any((c) => pcm[c.id]!.sampleRate != sampleRate)) {
      writeFailure('PCM 采样率不同，需显式重采样后再混音');
      return null;
    }
    final mixerSpec = buildProgramAudioMixerSpec();
    final audioGainCurvesJson = extractMappedClipAudioGainCurvesByClipId(
      data['clips'],
      clipIds: {for (final c in loaded) c.id},
    );
    final audioGainCurves = <String, motion.KeyframeTrack>{
      if (audioGainCurvesJson != null)
        for (final entry in audioGainCurvesJson.entries)
          if (parseMappedClipAudioGainCurve(entry.value) != null)
            entry.key: parseMappedClipAudioGainCurve(entry.value)!,
    };
    final clipRetimeByClipId = <String, motion.ClipRetimeSpec>{};
    final explicitPreservePitchByClipId = <String, bool>{};
    final rawClipRetimes = motion.extractClipRetimeByClipId(
      data['clips'],
      clipIds: {for (final c in session.clips) c.id},
    );
    if (rawClipRetimes != null) {
      try {
        for (final entry in rawClipRetimes.entries) {
          clipRetimeByClipId[entry.key] =
              motion.ClipRetimeSpec.fromProfessionalClipConfig(entry.value);
          final parsedPitch = motion.parseClipPreservePitch(entry.value);
          if (entry.value.containsKey('preservePitch')) {
            explicitPreservePitchByClipId[entry.key] = parsedPitch;
          }
        }
      } on motion.ClipRetimeException catch (e) {
        writeFailure(
          '片段倒放/定格/保调配置非法（${e.code}）${e.detail == null ? '' : '：${e.detail}'}',
        );
        return null;
      }
    }
    final linkGroups = <Set<String>>[];
    final rawLinkGroups = document == null ? null : document['linkGroups'];
    if (rawLinkGroups is List) {
      for (final rawGroup in rawLinkGroups) {
        if (rawGroup is! Map) continue;
        final members = <String>{};
        final rawMembers = rawGroup['members'];
        if (rawMembers is List) {
          for (final m in rawMembers) {
            if (m is Map && m['clipId'] is String) {
              members.add(m['clipId'] as String);
            }
          }
        }
        final anchorId = rawGroup['anchorClipId'];
        if (anchorId is String) {
          members.add(anchorId);
        }
        if (members.length >= 2) {
          linkGroups.add(members);
        }
      }
    }
    motion.ClipRetimeSpec resolveClipRetime(String clipId) {
      final own = clipRetimeByClipId[clipId];
      if (own != null && !own.isIdentity) return own;
      motion.ClipRetimeSpec? inherited;
      for (final members in linkGroups) {
        if (!members.contains(clipId)) continue;
        for (final otherId in members) {
          if (otherId == clipId) continue;
          final partner = clipRetimeByClipId[otherId];
          if (partner == null || partner.isIdentity) continue;
          if (inherited == null) {
            inherited = partner;
          } else if (inherited != partner) {
            throw const motion.ClipRetimeException(
              motion.clipRetimeInvalidCode,
              'conflicting clip retime configs within link group',
            );
          }
        }
      }
      return inherited ?? motion.ClipRetimeSpec.identity;
    }
    bool resolvePreservePitch(String clipId) {
      final own = explicitPreservePitchByClipId[clipId];
      if (own == true) return true;
      bool? inherited;
      for (final members in linkGroups) {
        if (!members.contains(clipId)) continue;
        for (final otherId in members) {
          if (otherId == clipId) continue;
          final partner = explicitPreservePitchByClipId[otherId];
          if (partner == null) continue;
          if (inherited == null) {
            inherited = partner;
          } else if (inherited != partner) {
            throw const motion.ClipRetimeException(
              motion.clipRetimeInvalidCode,
              'conflicting preservePitch configs within link group',
            );
          }
        }
      }
      return inherited == true;
    }
    const curveEvaluator = motion.KeyframeEvaluator();

    var endUs = 0;
    for (final clip in loaded) {
      if (clip.endUs > endUs) endUs = clip.endUs;
    }
    var frames = math.max(1, (endUs * sampleRate / 1e6).round());
    // audioEqualPower pre-check (§3.1–§3.6) runs before the output buffer is
    // allocated, so invalid plans Fail-Closed without allocating.
    Map<String, _MixerEqualPowerClip> equalPowerPlans = const {};
    try {
      final precheck = _precheckMixerAudioEqualPower(
        document: document,
        audioTracks: audioTracks,
        sessionClips: session.clips,
        trackAudible: session.trackAudible,
        pcm: pcm,
        sampleRate: sampleRate,
        outputFrames: frames,
        resolveClipRetime: resolveClipRetime,
      );
      if (precheck != null) {
        equalPowerPlans = precheck.plans;
        final maxPlannedEndFrame = precheck.maxPlannedEndFrame;
        if (maxPlannedEndFrame != null) {
          frames = math.max(frames, maxPlannedEndFrame);
        }
      }
    } on motion.ClipRetimeException catch (e) {
      writeFailure(
        '片段倒放/定格/保调配置非法（${e.code}）${e.detail == null ? '' : '：${e.detail}'}',
      );
      return null;
    } on StudioException catch (e) {
      var message = '音频等功率转场无法混音（${e.code}）';
      if (e.path.isNotEmpty) message = '$message：${e.path}';
      writeFailure(message);
      return null;
    }
    final channels = math.max(2, pcm[loaded.first.id]!.channels);
    final planes = [
      for (var ch = 0; ch < channels; ch++) List<double>.filled(frames, 0),
    ];
    final audible = <String>[];
    final trackBuffers = <String, List<List<double>>>{};
    for (final track in audioTracks) {
      if (!session.trackAudible(track.id)) continue;
      final stripSpec =
          mixerSpec.tracksById[track.id] ??
          audio.ProgramAudioTrackStripSpec(faderDb: track.gainDb);
      final faderLinear = math.pow(10.0, stripSpec.faderDb / 20.0).toDouble();
      final panGains = audio.programTrackCosinePanGains(stripSpec.pan);
      final trackPlanes = [
        for (var ch = 0; ch < channels; ch++) List<double>.filled(frames, 0),
      ];
      var any = false;
      for (final clip in loaded.where((c) => c.trackId == track.id && !c.muted)) {
        final motion.ClipRetimeSpec clipRetime;
        final bool preservePitch;
        try {
          clipRetime = resolveClipRetime(clip.id);
          preservePitch = resolvePreservePitch(clip.id);
        } on motion.ClipRetimeException catch (e) {
          writeFailure(
            '片段倒放/定格/保调配置非法（${e.code}）${e.detail == null ? '' : '：${e.detail}'}',
          );
          return null;
        }
        if (clipRetime.freeze) continue;
        doc.SpeedCurveMap? speedCurve;
        doc.RetimeMap? piecewiseRetime;
        if (document != null) {
          final docClip = _documentClipIn(document, clip.id);
          if (docClip != null) {
            try {
              speedCurve = doc.speedCurveMapForClip(document, docClip);
            } on StudioException catch (e) {
              writeFailure(
                '片段 ${clip.id} 变速曲线配置非法（${e.code}）${e.path.isEmpty ? '' : '：${e.path}'}',
              );
              return null;
            }
            if (speedCurve == null) {
              final rawTimeMap = docClip['timeMap'];
              if (rawTimeMap is Map && rawTimeMap['kind'] != 'linear') {
                if (rawTimeMap['kind'] == 'piecewise') {
                  try {
                    piecewiseRetime = doc.RetimeMap.fromClipTimeMap(docClip);
                  } on StudioException catch (e) {
                    writeFailure(
                      '片段 ${clip.id} 分段 timeMap 配置非法（${e.code}）${e.path.isEmpty ? '' : '：${e.path}'}',
                    );
                    return null;
                  }
                } else {
                  if (preservePitch) {
                    writeFailure(
                      '片段 ${clip.id} 变速保调不支持非分段线性 timeMap（CLIP_PRESERVE_PITCH_SPEED_CURVE_UNSUPPORTED）',
                    );
                  } else {
                    writeFailure(
                      '片段 ${clip.id} 变速不支持非分段线性 timeMap（RETIME_RENDER_NOT_IMPLEMENTED）',
                    );
                  }
                  return null;
                }
              }
            }
          }
        }
        final buffer = pcm[clip.id]!;
        var startFrame = (clip.startUs * sampleRate / 1e6).round();
        var clipFrames = math.max(0, (clip.durationUs * sampleRate / 1e6).round());
        final equalPowerPlan = equalPowerPlans[clip.id];
        if (equalPowerPlan != null && !equalPowerPlan.freeze) {
          startFrame = equalPowerPlan.startFrame;
          clipFrames = equalPowerPlan.clipFrames;
        }
        final sourceStart = clip.sourceInUs * sampleRate / 1e6;
        final srcWindowFrames = math.max(0, (clipFrames * clip.rate).round());
        final usePreservePitch = preservePitch &&
            clipFrames > 0 &&
            (srcWindowFrames != clipFrames || (clip.rate - 1.0).abs() > 1e-6);
        Float32List? mappedStereo;
        if (speedCurve != null && preservePitch && clipFrames > 0) {
          final scSrcWindowFrames = math.max(
            0,
            doc
                .sampleIndex(
                  speedCurve.sourceDuration,
                  sampleRate,
                  doc.Rounding.tiesToEven,
                )
                .toInt(),
          );
          final srcStartFrame = sourceStart.round();
          final interleaved = Float32List(scSrcWindowFrames * 2);
          final leftPlane = buffer.planes[0];
          final rightPlane =
              buffer.planes.length > 1 ? buffer.planes[1] : buffer.planes[0];
          for (var s = 0; s < scSrcWindowFrames; s++) {
            final idx = srcStartFrame + s;
            if (idx >= 0 && idx < buffer.frames) {
              interleaved[s * 2] = leftPlane[idx];
              interleaved[s * 2 + 1] = rightPlane[idx];
            }
          }
          final segs = [
            for (final s in speedCurve.toFrameSegments(
              srcFrames: scSrcWindowFrames,
              destFrames: clipFrames,
              sampleRate: sampleRate,
            ))
              audio.WsolaPiecewiseSegment(
                srcStartFrame: s.srcStartFrame,
                srcEndFrame: s.srcEndFrame,
                destStartFrame: s.destStartFrame,
                destEndFrame: s.destEndFrame,
              ),
          ];
          var scaled = audio.wsolaTimeScalePiecewiseStereoPcm(
            source: interleaved,
            destFrames: clipFrames,
            sampleRate: sampleRate,
            segments: segs,
          );
          if (clipRetime.reverse && clipFrames > 1) {
            final rev = Float32List(clipFrames * 2);
            for (var k = 0; k < clipFrames; k++) {
              final mirror = clipFrames - 1 - k;
              rev[k * 2] = scaled[mirror * 2];
              rev[k * 2 + 1] = scaled[mirror * 2 + 1];
            }
            scaled = rev;
          }
          mappedStereo = scaled;
        }
        if (preservePitch &&
            mappedStereo == null &&
            piecewiseRetime != null &&
            clipFrames > 0) {
          final pwSrcWindowFrames = math.max(
            0,
            doc
                .sampleIndex(
                  piecewiseRetime.sourceDuration,
                  sampleRate,
                  doc.Rounding.tiesToEven,
                )
                .toInt(),
          );
          final srcStartFrame = sourceStart.round();
          final interleaved = Float32List(pwSrcWindowFrames * 2);
          final leftPlane = buffer.planes[0];
          final rightPlane =
              buffer.planes.length > 1 ? buffer.planes[1] : buffer.planes[0];
          for (var s = 0; s < pwSrcWindowFrames; s++) {
            final idx = srcStartFrame + s;
            if (idx >= 0 && idx < buffer.frames) {
              interleaved[s * 2] = leftPlane[idx];
              interleaved[s * 2 + 1] = rightPlane[idx];
            }
          }
          final segs = [
            for (final s in piecewiseRetime.toFrameSegments(
              srcFrames: pwSrcWindowFrames,
              destFrames: clipFrames,
              sampleRate: sampleRate,
            ))
              audio.WsolaPiecewiseSegment(
                srcStartFrame: s.srcStartFrame,
                srcEndFrame: s.srcEndFrame,
                destStartFrame: s.destStartFrame,
                destEndFrame: s.destEndFrame,
              ),
          ];
          var scaled = audio.wsolaTimeScalePiecewiseStereoPcm(
            source: interleaved,
            destFrames: clipFrames,
            sampleRate: sampleRate,
            segments: segs,
          );
          if (clipRetime.reverse && clipFrames > 1) {
            final rev = Float32List(clipFrames * 2);
            for (var k = 0; k < clipFrames; k++) {
              final mirror = clipFrames - 1 - k;
              rev[k * 2] = scaled[mirror * 2];
              rev[k * 2 + 1] = scaled[mirror * 2 + 1];
            }
            scaled = rev;
          }
          mappedStereo = scaled;
        }
        if (mappedStereo == null &&
            !preservePitch &&
            clipFrames > 0 &&
            (speedCurve != null || piecewiseRetime != null)) {
          final doc.Q srcDuration =
              speedCurve?.sourceDuration ?? piecewiseRetime!.sourceDuration;
          final doc.Q duration = speedCurve?.duration ?? piecewiseRetime!.duration;
          final doc.Q Function(doc.Q) sourceAt =
              speedCurve != null ? speedCurve.sourceAt : piecewiseRetime!.sourceAt;
          final windowFrames = math.max(
            0,
            doc.sampleIndex(srcDuration, sampleRate, doc.Rounding.tiesToEven).toInt(),
          );
          try {
            if (windowFrames < 1) throw const StudioException('AUDIO_PCM_INVALID');
            final srcStartFrame = sourceStart.round(); // 与既有保调分支同一源窗提取
            final interleaved = Float32List(windowFrames * 2);
            final leftPlane = buffer.planes[0];
            final rightPlane =
                buffer.planes.length > 1 ? buffer.planes[1] : buffer.planes[0];
            for (var s = 0; s < windowFrames; s++) {
              final idx = srcStartFrame + s;
              if (idx >= 0 && idx < buffer.frames) {
                interleaved[s * 2] = leftPlane[idx];
                interleaved[s * 2 + 1] = rightPlane[idx];
              }
            }
            var mapped = _mapSourceAtStereoPcmAtRate(
              source: interleaved,
              destFrames: clipFrames,
              duration: duration,
              sourceAt: sourceAt,
              sampleRate: sampleRate,
            );
            if (clipRetime.reverse && clipFrames > 1) {
              final rev = Float32List(clipFrames * 2);
              for (var k = 0; k < clipFrames; k++) {
                final mirror = clipFrames - 1 - k;
                rev[k * 2] = mapped[mirror * 2];
                rev[k * 2 + 1] = mapped[mirror * 2 + 1];
              }
              mapped = rev;
            }
            mappedStereo = mapped;
          } on StudioException catch (e) {
            writeFailure(
              '片段 ${clip.id} 变速曲线/分段 timeMap 音频映射失败（${e.code}）'
              '${e.path.isEmpty ? '' : '：${e.path}'}',
            );
            return null;
          }
        }
        if (mappedStereo == null && usePreservePitch) {
          final srcStartFrame = sourceStart.round();
          final interleaved = Float32List(srcWindowFrames * 2);
          final leftPlane = buffer.planes[0];
          final rightPlane =
              buffer.planes.length > 1 ? buffer.planes[1] : buffer.planes[0];
          for (var s = 0; s < srcWindowFrames; s++) {
            final idx = srcStartFrame + s;
            if (idx >= 0 && idx < buffer.frames) {
              interleaved[s * 2] = leftPlane[idx];
              interleaved[s * 2 + 1] = rightPlane[idx];
            }
          }
          var scaled = audio.wsolaTimeScaleStereoPcm(
            source: interleaved,
            destFrames: clipFrames,
            sampleRate: sampleRate,
          );
          if (clipRetime.reverse && clipFrames > 1) {
            final rev = Float32List(clipFrames * 2);
            for (var k = 0; k < clipFrames; k++) {
              final mirror = clipFrames - 1 - k;
              rev[k * 2] = scaled[mirror * 2];
              rev[k * 2 + 1] = scaled[mirror * 2 + 1];
            }
            scaled = rev;
          }
          mappedStereo = scaled;
        }
        final effect = document == null
            ? null
            : _clipGainEffectIn(document, clip.id);
        final keys = effect == null ? null : effect['keyframes'];
        final useKeys = keys is List && keys.isNotEmpty;
        final times = <double>[];
        final values = <double>[];
        final holds = <bool>[];
        if (useKeys) {
          final parsed = <(doc.Q, Map)>[];
          for (final raw in keys) {
            final point = raw as Map;
            final interpolation = point['interpolation'];
            if (interpolation != 'linear' && interpolation != 'hold') {
              throw StateError('片段 ${clip.id} 的增益关键帧插值不支持：$interpolation');
            }
            parsed.add((
              doc.Q.fromJson(
                Map<String, dynamic>.from(point['localTime'] as Map),
              ),
              point,
            ));
          }
          parsed.sort((a, b) => a.$1.compareTo(b.$1));
          for (final point in parsed) {
            times.add(point.$1.n.toDouble() / point.$1.d.toDouble());
            values.add((point.$2['value'] as num).toDouble());
            holds.add(point.$2['interpolation'] == 'hold');
          }
        }
        final audioCurve = audioGainCurves[clip.id];
        final staticClipGain =
            math.pow(10.0, clip.gainDb.clamp(-96.0, 12.0) / 20.0).toDouble();
        var segment = 1;
        double? previousDb;
        var previousGain = staticClipGain;
        for (var i = 0; i < clipFrames; i++) {
          final dest = startFrame + i;
          if (dest < 0 || dest >= frames) continue;
          var sourceIndex = 0;
          final plannedEqualPower =
              equalPowerPlan != null && !equalPowerPlan.freeze;
          if (mappedStereo == null) {
            if (plannedEqualPower) {
              final local = dest - equalPowerPlan.origStartFrame;
              sourceIndex = equalPowerPlan.reverse
                  ? equalPowerPlan.sourceStartFrame +
                      (equalPowerPlan.origClipFrames - 1 - local)
                  : equalPowerPlan.sourceStartFrame + local;
            } else {
              sourceIndex =
                  (sourceStart +
                          (clipRetime.reverse ? (clipFrames - 1 - i) : i) *
                              clip.rate)
                      .round();
            }
            if (sourceIndex < 0 || sourceIndex >= buffer.frames) continue;
          }
          final int curveIndex;
          if (plannedEqualPower) {
            if (dest < equalPowerPlan.origStartFrame) {
              curveIndex = 0;
            } else if (dest >=
                equalPowerPlan.origStartFrame + equalPowerPlan.origClipFrames) {
              curveIndex = equalPowerPlan.origClipFrames;
            } else {
              curveIndex = dest - equalPowerPlan.origStartFrame;
            }
          } else {
            curveIndex = i;
          }
          var crossfade = 1.0;
          if (plannedEqualPower) {
            for (final w in equalPowerPlan.windows) {
              if (dest >= w.$1 && dest < w.$2) {
                final p = (dest - w.$1) / (w.$2 - w.$1).toDouble();
                crossfade *= w.$3
                    ? math.cos(math.pi / 2 * p)
                    : math.sin(math.pi / 2 * p);
              }
            }
          }
          double clipGain;
          if (!useKeys && audioCurve == null) {
            clipGain = staticClipGain;
          } else {
            double baseDb;
            if (useKeys) {
              final localSeconds =
                  ((curveIndex / sampleRate) * 1000000).round() / 1000000;
              if (localSeconds <= times.first) {
                baseDb = values.first;
              } else {
                while (segment < times.length &&
                    localSeconds >= times[segment]) {
                  segment++;
                }
                if (segment == times.length) {
                  baseDb = values.last;
                } else if (holds[segment - 1]) {
                  baseDb = values[segment - 1];
                } else {
                  final left = segment - 1;
                  final alpha = (localSeconds - times[left]) /
                      (times[segment] - times[left]);
                  baseDb = values[left] +
                      (values[segment] - values[left]) * alpha;
                }
              }
            } else {
              baseDb = clip.gainDb;
            }
            final curveDb = audioCurve == null
                ? 0.0
                : curveEvaluator.evaluate(audioCurve, curveIndex / sampleRate);
            final totalDb = (baseDb + curveDb).clamp(-96.0, 12.0).toDouble();
            if (previousDb != totalDb) {
              previousGain = math.pow(10.0, totalDb / 20.0).toDouble();
              previousDb = totalDb;
            }
            clipGain = previousGain;
          }
          for (var ch = 0; ch < channels; ch++) {
            final double rawSample;
            if (mappedStereo != null) {
              // Mono duplicates planes[0] to right; >=2 channels map ch 0->L, ch>=1->R.
              rawSample = ch == 0
                  ? mappedStereo[i * 2]
                  : mappedStereo[i * 2 + 1];
            } else {
              final srcCh = ch < buffer.channels ? ch : buffer.channels - 1;
              rawSample = buffer.planes[srcCh][sourceIndex];
            }
            var sample = rawSample * crossfade * clipGain * faderLinear;
            if (channels >= 2) {
              if (ch == 0) sample *= panGains.left;
              if (ch == 1) sample *= panGains.right;
            }
            trackPlanes[ch][dest] += sample;
          }
          any = true;
        }
      }
      if (!any) continue;
      var processed = audio.AudioBuffer(sampleRate: sampleRate, planes: trackPlanes);
      if (stripSpec.eqEnabled) {
        processed = audio.ThreeBandParametricEq(
          sampleRate: sampleRate,
          low: audio.EqBandSettings(
            type: audio.EqBandType.lowShelf,
            frequencyHz: stripSpec.eqLowFreq,
            gainDb: stripSpec.eqLowGain,
            q: stripSpec.eqLowQ,
          ),
          mid: audio.EqBandSettings(
            type: audio.EqBandType.midPeak,
            frequencyHz: stripSpec.eqMidFreq,
            gainDb: stripSpec.eqMidGain,
            q: stripSpec.eqMidQ,
          ),
          high: audio.EqBandSettings(
            type: audio.EqBandType.highShelf,
            frequencyHz: stripSpec.eqHighFreq,
            gainDb: stripSpec.eqHighGain,
            q: stripSpec.eqHighQ,
          ),
        ).processBuffer(processed);
      }
      if (stripSpec.compressorEnabled) {
        processed = audio.DynamicsCompressor(
          sampleRate: sampleRate,
          thresholdDb: stripSpec.compThreshold,
          ratio: stripSpec.compRatio,
          attackMs: stripSpec.compAttack,
          releaseMs: stripSpec.compRelease,
        ).processBuffer(processed);
      }
      if (stripSpec.gateEnabled) {
        processed = audio.NoiseGate(
          sampleRate: sampleRate,
          thresholdDb: stripSpec.gateThreshold,
        ).processBuffer(processed);
      }
      trackBuffers[track.id] = processed.planes;
      audible.add(track.id);
    }
    if (mixerSpec.duckingEnabled && trackBuffers.length >= 2) {
      final keys = trackBuffers.keys.toList();
      final bed = audio.AudioBuffer(sampleRate: sampleRate, planes: trackBuffers[keys.first]!);
      final voice = audio.AudioBuffer(sampleRate: sampleRate, planes: trackBuffers[keys[1]]!);
      trackBuffers[keys.first] = audio.AutoDuckingProcessor(
        sampleRate: sampleRate,
      ).process(program: bed, sidechain: voice).$1.planes;
    }

    // Apply AudioBusGraph routing via mix48k when sub-buses or non-identity
    // master bus parameters are present; otherwise sum directly in double.
    final rawDoc = document ?? nleDocument.toJson();
    final rawBuses = rawDoc['audioBuses'] as List? ?? const [];
    final busList = [
      for (final b in rawBuses)
        if (b is Map) doc.AudioBus.fromJson(Map<String, dynamic>.from(b)),
    ];
    final masterId = masterAudioBusId;
    final hasNonIdentityBusGraph =
        busList.length > 1 ||
        busList.any(
          (b) => b.gainDb != 0 || b.pan != 0 || b.muted || b.solo,
        );
    if (hasNonIdentityBusGraph && busList.isNotEmpty && trackBuffers.isNotEmpty && channels == 2) {
      final graph = doc.AudioBusGraph(busList, masterId);
      final inputs = <doc.PcmInput>[];
      for (final entry in trackBuffers.entries) {
        final interleaved = Float32List(frames * 2);
        final p0 = entry.value[0];
        final p1 = entry.value.length > 1 ? entry.value[1] : p0;
        for (var i = 0; i < frames; i++) {
          interleaved[i * 2] = p0[i];
          interleaved[i * 2 + 1] = p1[i];
        }
        inputs.add(
          doc.PcmInput(
            busId: trackBusId(entry.key),
            samples: interleaved,
            channels: 2,
            gainDb: 0,
            pan: 0,
          ),
        );
      }
      final mixedBus = doc.mix48k(graph, inputs);
      for (var i = 0; i < frames; i++) {
        planes[0][i] = mixedBus.interleavedStereo[i * 2];
        planes[1][i] = mixedBus.interleavedStereo[i * 2 + 1];
      }
    } else {
      for (final planesOfTrack in trackBuffers.values) {
        for (var ch = 0; ch < channels; ch++) {
          final src = planesOfTrack[ch < planesOfTrack.length ? ch : planesOfTrack.length - 1];
          for (var i = 0; i < frames && i < src.length; i++) {
            planes[ch][i] += src[i];
          }
        }
      }
    }
    final mixed = audio.AudioBuffer(sampleRate: sampleRate, planes: planes);
    final reading = audio.LoudnessMeter().analyze(mixed);
    var peak = 0.0;
    var sumSq = 0.0;
    var count = 0;
    for (final plane in mixed.planes) {
      for (final sample in plane) {
        final a = sample.abs();
        if (a > peak) peak = a;
        sumSq += sample * sample;
        count++;
      }
    }
    final rms = count == 0 ? 0.0 : math.sqrt(sumSq / count);
    var note =
        '时间线离线混音：时长=${(frames / sampleRate).toStringAsFixed(3)}s · '
        '峰值=${peak.toStringAsFixed(4)} · RMS=${rms.toStringAsFixed(4)} · '
        '积分响度=${reading.integratedLufs?.toStringAsFixed(2) ?? '无'} LUFS · '
        '可听轨=${audible.join(',')} · '
        '仅混音页离线求值，未连接设备播放，未进入节目预览与导出';
    if (missingPcm.isNotEmpty) {
      note = '$note · 未加载 PCM 的片段：'
          '${missingPcm.join(',')}；无 PCM 解码委托；峰值缓存不能还原真实 PCM';
    }
    if (scratch != null) {
      scratch.buffer = mixed;
      scratch.audibleTracks = audible;
      scratch.note = note;
    } else {
      timelineMixBuffer = mixed;
      timelineMixAudibleTracks = audible;
      timelineMixNote = note;
      status(timelineMixNote!);
    }
    return mixed;
  }

  void proposeBeatCandidates() {
    beatCandidates.clear();
    if (pcmLoader == null) {
      status('未生成 PCM，未创建任何节拍候选');
      return;
    }
    final c = clip;
    final b = c == null ? null : pcm[c.id];
    if (c == null || b == null) {
      status('未生成 PCM，未创建任何节拍候选');
      return;
    }
    try {
      final hits = audio.BeatMarkerDetector().detect(b);
      for (final h in hits) {
        final timeUs = c.startUs +
            ((h.timeSeconds - c.sourceInUs / 1e6) / c.rate * 1e6).round();
        if (timeUs < c.startUs || timeUs > c.endUs) continue;
        beatCandidates.add({
          'timeUs': timeUs,
          'confidence': h.confidence,
        });
      }
      status('节拍候选 ${beatCandidates.length} 个，确认前不写入标记');
    } catch (e) {
      status('节拍检测失败：$e');
    }
  }

  void removeBeatCandidate(int index) {
    if (index < 0 || index >= beatCandidates.length) return;
    beatCandidates.removeAt(index);
    status('已删除节拍候选，未写入标记');
  }

  void confirmBeatCandidates() {
    if (beatCandidates.isEmpty) {
      status('没有可确认的节拍候选，标记未改动');
      return;
    }
    final detected = [
      for (final row in beatCandidates) row['timeUs'] as int,
    ];
    final markers = {...session.markers, ...detected}.toList()..sort();
    session.commitProfessional(
      data,
      markers: markers,
      message: '已确认写入节拍标记：${detected.length} 个',
    );
    beatCandidates.clear();
  }

  void setMixerTwoPassEnabled(bool enabled) {
    _invalidateActiveMixerLufsRun(suppressedNote: true);
    if (!enabled) {
      _lastPublishedMixerLufs = null;
    }
    final next = Map<String, dynamic>.from(data);
    next['mixerTwoPass'] = {
      'enabled': enabled,
      'targetLufs': mixerTwoPassTargetLufs,
      'ceilingDbTp': mixerTwoPassCeilingDbTp,
    };
    if (!enabled) {
      mixerTwoPassNote = '混音页两遍 LUFS 已关闭，保留手工增益';
      mixerTwoPassBuffer = null;
    }
    session.commitProfessional(
      next,
      message: enabled ? '已开启两遍 LUFS 节目响度标准化' : '已关闭两遍 LUFS，保留手工增益',
    );
  }

  void setMixerTwoPassTarget(double target) {
    _invalidateActiveMixerLufsRun(suppressedNote: true);
    final clamped = target.clamp(-36.0, -5.0).toDouble();
    final next = Map<String, dynamic>.from(data);
    next['mixerTwoPass'] = {
      'enabled': mixerTwoPassEnabled,
      'targetLufs': clamped,
      'ceilingDbTp': mixerTwoPassCeilingDbTp,
    };
    session.commitProfessional(
      next,
      message: '已设置两遍 LUFS 目标：${clamped.toStringAsFixed(1)} LUFS',
    );
  }

  _MixerTwoPassComputation _computeTwoPassLufs(
    audio.AudioBuffer mixed,
    audio.ProgramAudioTwoPassLufsSpec spec,
  ) {
    final frames = mixed.frames;
    final interleaved = Float32List(frames * 2);
    final p0 = mixed.planes[0];
    final p1 = mixed.planes.length > 1 ? mixed.planes[1] : p0;
    for (var i = 0; i < frames; i++) {
      interleaved[i * 2] = p0[i];
      interleaved[i * 2 + 1] = p1[i];
    }
    final result = audio.applyProgramTwoPassLufsAfterBusMix(
      interleavedStereo: interleaved,
      spec: spec,
      sampleRate: mixed.sampleRate,
    );
    if (result.isSilence || !result.appliedTwoPassLufs) {
      return const _MixerTwoPassComputation(
        buffer: null,
        note: '离线混音积分响度不可测，未施加标准化',
      );
    }
    final outLeft = List<double>.filled(frames, 0.0);
    final outRight = List<double>.filled(frames, 0.0);
    for (var i = 0; i < frames; i++) {
      outLeft[i] = result.interleavedStereo[i * 2];
      outRight[i] = result.interleavedStereo[i * 2 + 1];
    }
    final outBuffer = audio.AudioBuffer.stereo(
      outLeft,
      outRight,
      sampleRate: mixed.sampleRate,
    );
    final note =
        '混音页两遍 LUFS：第一遍=${result.measuredLufs!.toStringAsFixed(2)} LUFS · '
        '目标=${spec.targetLufs.toStringAsFixed(1)} · '
        '施加增益=${result.appliedLufsGainDb!.toStringAsFixed(2)} dB · '
        '第二遍=${result.outputLufs?.toStringAsFixed(2) ?? '无'} LUFS · '
        'true-peak=${result.truePeakDbTp?.toStringAsFixed(2) ?? '无'} dBTP · '
        '上限=${spec.ceilingDbTp} dBTP · 已接入桌面监视器与桌面导出（页内分析不连接设备播放）';
    return _MixerTwoPassComputation(buffer: outBuffer, note: note);
  }

  void runMixerTwoPassLufs() {
    if (!mixerTwoPassEnabled) {
      mixerTwoPassNote = '混音页两遍 LUFS 默认关闭，未处理离线混音 PCM';
      status(mixerTwoPassNote!);
      return;
    }
    _invalidateActiveMixerLufsRun(suppressedNote: true);
    _lastPublishedMixerLufs = null;
    // Always analyze the current timeline mix, not an earlier cached result.
    final mixed = _evaluateTimelineMixCore();
    if (mixed == null) {
      mixerTwoPassNote = timelineMixNote;
      return;
    }
    final spec = buildProgramAudioMixerSpec().twoPassLufs;
    final computed = _computeTwoPassLufs(mixed, spec);
    mixerTwoPassBuffer = computed.buffer;
    mixerTwoPassNote = computed.note;
    status(mixerTwoPassNote!);
  }

  void _safeCancelBackgroundJob(String? jobId) {
    if (jobId == null || jobId.isEmpty) return;
    final job = session.backgroundScheduler.job(jobId);
    if (job != null && job.status.isActive) {
      backgroundCoordinator.cancel(jobId);
    }
  }

  String _captureMixerLufsProjectBaselineJson() {
    final preview = session.professionalPanelPreview;
    return jsonEncode({
      'mixerTwoPassEnabled': mixerTwoPassEnabled,
      'mixerTwoPassTargetLufs': mixerTwoPassTargetLufs,
      'mixerTwoPassCeilingDbTp': mixerTwoPassCeilingDbTp,
      'audioAndExportFingerprint': session.audioAndExportFingerprint(),
      'programAudioMixerSpec': buildProgramAudioMixerSpec().toJson(),
      'nleDocument': nleDocument.toJson(),
      'previewClips': preview['clips'],
      'previewTrackKinds': preview['trackKinds'],
      'tracks': [
        for (final t in session.tracks)
          {
            'id': t.id,
            'isAudioTrack': isAudioTrack(t.id),
            'trackAudible': session.trackAudible(t.id),
            'gainDb': t.gainDb,
            'busId': isAudioTrack(t.id) ? trackBusId(t.id) : null,
          },
      ],
      'clips': [
        for (final c in session.clips)
          {
            'id': c.id,
            'trackId': c.trackId,
            'startUs': c.startUs,
            'endUs': c.endUs,
            'durationUs': c.durationUs,
            'sourceInUs': c.sourceInUs,
            'rate': c.rate,
            'muted': c.muted,
            'gainDb': c.gainDb,
          },
      ],
      'masterAudioBusId': masterAudioBusId,
    });
  }

  _MixerLufsInputBaseline _captureMixerLufsInputBaseline() {
    final pcmSnapshot = <String, _PcmBaselineEntry>{};
    for (final entry in pcm.entries) {
      final orig = entry.value;
      pcmSnapshot[entry.key] = _PcmBaselineEntry(
        original: orig,
        copy: audio.AudioBuffer(sampleRate: orig.sampleRate, planes: orig.planes),
      );
    }
    return _MixerLufsInputBaseline(
      projectBaselineJson: _captureMixerLufsProjectBaselineJson(),
      hasPcmLoader: pcmLoader != null,
      pcmSnapshot: pcmSnapshot,
    );
  }

  bool _isPcmBaselineUnchanged(_MixerLufsInputBaseline baseline) {
    if ((pcmLoader != null) != baseline.hasPcmLoader) return false;
    if (pcm.length != baseline.pcmSnapshot.length) return false;
    for (final entry in baseline.pcmSnapshot.entries) {
      final current = pcm[entry.key];
      if (current == null || !identical(current, entry.value.original)) {
        return false;
      }
      final copy = entry.value.copy;
      if (current.sampleRate != copy.sampleRate ||
          current.planes.length != copy.planes.length) {
        return false;
      }
      for (var p = 0; p < current.planes.length; p++) {
        final curPlane = current.planes[p];
        final copyPlane = copy.planes[p];
        if (curPlane.length != copyPlane.length) return false;
        for (var i = 0; i < curPlane.length; i++) {
          if (curPlane[i] != copyPlane[i]) return false;
        }
      }
    }
    return true;
  }

  bool _isMixerLufsRunSameProject(_ActiveMixerLufsRun run) =>
      !session.isDisposed &&
      session.boundDraftId == run.draftId &&
      session.projectGeneration == run.generation;

  bool _isMixerLufsRunBaselineValid(_ActiveMixerLufsRun run) {
    final baseline = run.baseline;
    if (baseline == null) return false;
    return _captureMixerLufsProjectBaselineJson() ==
            baseline.projectBaselineJson &&
        _isPcmBaselineUnchanged(baseline);
  }

  void _invalidateActiveMixerLufsRun({required bool suppressedNote}) {
    final run = _activeMixerLufsRun;
    if (run == null || run.published) return;
    run.staleInvalidated = true;
    if (suppressedNote) {
      run.suppressedNote = true;
    }
    run.ended = true;
    _safeCancelBackgroundJob(run.jobId);
  }

  void _handleMixerLufsProjectOrHistoryChange() {
    final run = _activeMixerLufsRun;
    if (run != null && !run.published) {
      if (!_isMixerLufsRunSameProject(run)) {
        run.ended = true;
        _safeCancelBackgroundJob(run.jobId);
      } else if (run.baseline != null && !_isMixerLufsRunBaselineValid(run)) {
        run.staleInvalidated = true;
        run.ended = true;
        _safeCancelBackgroundJob(run.jobId);
      }
    }
    final pub = _lastPublishedMixerLufs;
    if (pub != null) {
      if (session.boundDraftId != pub.draftId ||
          session.projectGeneration != pub.generation) {
        _lastPublishedMixerLufs = null;
      } else if (!pub.stale &&
          _captureMixerLufsProjectBaselineJson() != pub.projectBaselineJson) {
        pub.stale = true;
        final jobId = pub.jobId;
        if (jobId != null) {
          final job = session.backgroundScheduler.job(jobId);
          if (job != null &&
              !job.stale &&
              job.status != BackgroundMediaJobStatus.canceled) {
            session.backgroundScheduler.markStale(
              jobId,
              reason: 'MIXER_TWO_PASS_INPUT_CHANGED',
            );
          }
        }
      }
    }
  }

  void cancelMixerTwoPassLufsScheduled() {
    final run = _activeMixerLufsRun;
    if (run == null || run.published) return;
    run.userCanceled = true;
    run.ended = true;
    _safeCancelBackgroundJob(run.jobId);
  }

  Future<void> _runMixerLufsLoop(
    _ActiveMixerLufsRun run,
    Future<void> Function() selfGetter,
  ) async {
    try {
      bool shouldAbortTerminally() {
        final latestToken = run.latestContext?.cancellationToken;
        if (run.ended ||
            run.userCanceled ||
            run.staleInvalidated ||
            isTrueBackgroundTaskCancelReason(latestToken?.reason) ||
            !_isMixerLufsRunSameProject(run) ||
            !_isMixerLufsRunBaselineValid(run)) {
          if (!run.userCanceled &&
              !run.staleInvalidated &&
              isTrueBackgroundTaskCancelReason(latestToken?.reason)) {
            run.userCanceled = true;
          } else if (!run.userCanceled &&
              !run.staleInvalidated &&
              _isMixerLufsRunSameProject(run) &&
              !_isMixerLufsRunBaselineValid(run)) {
            run.staleInvalidated = true;
          }
          run.ended = true;
          return true;
        }
        return false;
      }

      bool isPreempted() {
        final latestToken = run.latestContext?.cancellationToken;
        return latestToken != null &&
            latestToken.isCanceled &&
            !isTrueBackgroundTaskCancelReason(latestToken.reason);
      }

      if (!run.mixCompleted) {
        await Future<void>.microtask(() {});
        if (debugMixerLufsYieldHook != null) {
          await debugMixerLufsYieldHook!('mixing_timeline_audio');
        }
        if (shouldAbortTerminally()) return;
        if (isPreempted()) {
          if (debugMixerLufsOnPreemptExitHook != null) {
            await debugMixerLufsOnPreemptExitHook!();
          }
          return;
        }
        run.latestContext?.reportProgress(0.0, stage: 'mixing_timeline_audio');
        final scratch = _TimelineMixScratch();
        debugMixerLufsStage1Count++;
        _evaluateTimelineMixCore(scratch: scratch);
        run.mixScratch = scratch;
        run.mixCompleted = true;
      }

      final mixed = run.mixScratch?.buffer;
      if (mixed != null && run.twoPassResult == null) {
        await Future<void>.microtask(() {});
        if (debugMixerLufsYieldHook != null) {
          await debugMixerLufsYieldHook!('analyzing_two_pass_lufs');
        }
        if (shouldAbortTerminally()) return;
        if (isPreempted()) {
          if (debugMixerLufsOnPreemptExitHook != null) {
            await debugMixerLufsOnPreemptExitHook!();
          }
          return;
        }
        run.latestContext?.reportProgress(0.5, stage: 'analyzing_two_pass_lufs');
        final spec = buildProgramAudioMixerSpec().twoPassLufs;
        debugMixerLufsStage2Count++;
        run.twoPassResult = _computeTwoPassLufs(mixed, spec);
      }

      // No yield between stage 2 and final publish.
      if (shouldAbortTerminally()) return;
      if (isPreempted()) {
        if (debugMixerLufsOnPreemptExitHook != null) {
          await debugMixerLufsOnPreemptExitHook!();
        }
        return;
      }

      final scratch = run.mixScratch!;
      final twoPass = run.twoPassResult;
      final finalTwoPassBuffer = mixed == null ? null : twoPass?.buffer;
      final finalTwoPassNote = mixed == null ? scratch.note : twoPass?.note;

      timelineMixBuffer = scratch.buffer;
      timelineMixAudibleTracks = List<String>.from(scratch.audibleTracks);
      timelineMixNote = scratch.note;
      mixerTwoPassBuffer = finalTwoPassBuffer;
      mixerTwoPassNote = finalTwoPassNote;
      run.finalResult = _MixerLufsResult(
        timelineMixBuffer: timelineMixBuffer,
        timelineMixAudibleTracks: timelineMixAudibleTracks,
        timelineMixNote: timelineMixNote,
        mixerTwoPassBuffer: mixerTwoPassBuffer,
        mixerTwoPassNote: mixerTwoPassNote,
      );
      run.published = true;
      _lastPublishedMixerLufs = _PublishedMixerLufsRecord(
        jobId: run.jobId ?? run.latestContext?.job.jobId,
        draftId: run.draftId,
        generation: run.generation,
        projectBaselineJson: run.baseline!.projectBaselineJson,
      );
      if (mixerTwoPassNote != null) {
        status(mixerTwoPassNote!);
      } else {
        session.refreshUi();
      }
      run.latestContext?.reportProgress(1.0, stage: 'completed');
    } finally {
      if (identical(run.inFlightLoopFuture, selfGetter())) {
        run.inFlightLoopFuture = null;
      }
    }
  }

  Future<void> runMixerTwoPassLufsScheduled() async {
    if (session.isDisposed) return;
    if (!mixerTwoPassEnabled) {
      mixerTwoPassNote = '混音页两遍 LUFS 默认关闭，未处理离线混音 PCM';
      status(mixerTwoPassNote!);
      return;
    }
    if (_activeMixerLufsRun != null) return;
    final seq = ++_mixerLufsSeq;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    final run = _ActiveMixerLufsRun(
      seq: seq,
      draftId: startDraftId,
      generation: startGeneration,
    );
    _activeMixerLufsRun = run;
    try {
      _lastPublishedMixerLufs = null;
      run.baseline = _captureMixerLufsInputBaseline();
      session.ensureBackgroundSchedulerReady();
      if (run.ended ||
          run.userCanceled ||
          run.staleInvalidated ||
          !_isMixerLufsRunSameProject(run) ||
          !_isMixerLufsRunBaselineValid(run)) {
        if (!run.userCanceled &&
            !run.staleInvalidated &&
            _isMixerLufsRunSameProject(run) &&
            !_isMixerLufsRunBaselineValid(run)) {
          run.staleInvalidated = true;
        }
        run.ended = true;
        throw ScheduledTaskCanceledException(
          run.jobId ?? 'mixer-two-pass-lufs-$seq',
          run.userCanceled ? 'CANCELED' : 'MIXER_LUFS_STALE',
        );
      }
      if (_isMixerLufsRunSameProject(run)) {
        mixerTwoPassNote = '两遍 LUFS 分析已加入后台任务中心';
        session.refreshUi();
      }
      final createdAt = session.backgroundSchedulerClock().toUtc();
      final request = BackgroundMediaJobRequest(
        fingerprint:
            'mixer-two-pass-lufs:${createdAt.microsecondsSinceEpoch}:$seq',
        kind: BackgroundTaskKind.highResProxy,
        priority: MediaJobPriority.selectedHighResProxy,
        requiredResources: const {TaskResourceSlot.cpuDecodeEncode},
        writeLocks: const {'mixer:two-pass-lufs'},
        estimatedBytes: 0,
        projectId: (startDraftId != null && startDraftId.isNotEmpty)
            ? startDraftId
            : null,
        generation: startGeneration,
        createdAt: createdAt,
        userInitiated: true,
        progressIndeterminate: true,
        metadata: const {
          'operation': 'mixer_two_pass_lufs',
          'scope': 'mixer_audio',
          'titleZh': '混音页两遍 LUFS 分析',
        },
      );
      await backgroundCoordinator.runScheduled<_MixerLufsResult>(
        request,
        (context) async {
          run.jobId ??= context.job.jobId;
          run.latestContext = context;
          while (true) {
            if (run.inFlightLoopFuture != null) {
              await run.inFlightLoopFuture;
            }
            if (run.published) {
              return run.finalResult!;
            }
            final token = context.cancellationToken;
            if (run.ended ||
                run.userCanceled ||
                run.staleInvalidated ||
                isTrueBackgroundTaskCancelReason(token.reason) ||
                !_isMixerLufsRunSameProject(run) ||
                !_isMixerLufsRunBaselineValid(run)) {
              if (!run.userCanceled &&
                  !run.staleInvalidated &&
                  isTrueBackgroundTaskCancelReason(token.reason)) {
                run.userCanceled = true;
              } else if (!run.userCanceled &&
                  !run.staleInvalidated &&
                  _isMixerLufsRunSameProject(run) &&
                  !_isMixerLufsRunBaselineValid(run)) {
                run.staleInvalidated = true;
              }
              run.ended = true;
              _safeCancelBackgroundJob(run.jobId ?? context.job.jobId);
              throw ScheduledTaskCanceledException(
                context.job.jobId,
                token.reason ??
                    (run.userCanceled
                        ? 'CANCELED'
                        : run.staleInvalidated
                            ? 'MIXER_LUFS_STALE'
                            : 'PROJECT_SWITCHED'),
              );
            }
            if (token.isCanceled) {
              throw ScheduledTaskCanceledException(
                context.job.jobId,
                token.reason ?? 'STOPPED',
              );
            }
            late final Future<void> loopFuture;
            loopFuture = _runMixerLufsLoop(run, () => loopFuture);
            run.inFlightLoopFuture = loopFuture;
          }
        },
        supportsCooperativePause: false,
        retryOnFailure: false,
        onJobEnqueued: (id) {
          run.jobId = id;
        },
      );
    } on ScheduledTaskCanceledException {
      if (_isMixerLufsRunSameProject(run) &&
          !run.published &&
          !run.suppressedNote) {
        mixerTwoPassNote = run.staleInvalidated
            ? '混音或素材已变化，两遍 LUFS 分析未发布，请重新分析'
            : '两遍 LUFS 分析已取消';
      }
    } catch (error) {
      if (_isMixerLufsRunSameProject(run) &&
          identical(_activeMixerLufsRun, run) &&
          !run.published) {
        mixerTwoPassBuffer = null;
        mixerTwoPassNote = '混音页两遍 LUFS 失败：$error';
        status(mixerTwoPassNote!);
      }
    } finally {
      run.ended = true;
      run.baseline?.clearPcmCopies();
      if (identical(_activeMixerLufsRun, run)) {
        _activeMixerLufsRun = null;
      }
      if (!session.isDisposed) {
        session.refreshUi();
      }
    }
  }

  // --- Audio Bus Routing Commands (via doc.SetAudioBusRoutes, undoable) ---

  List<Map<String, dynamic>> get audioBuses {
    final raw = nleDocument.toJson();
    final buses = raw['audioBuses'] as List? ?? const [];
    return [
      for (final b in buses)
        if (b is Map)
          Map<String, dynamic>.from(jsonDecode(jsonEncode(b)) as Map),
    ];
  }

  String get masterAudioBusId {
    final raw = nleDocument.toJson();
    final seqs = raw['sequences'] as List? ?? const [];
    if (seqs.isNotEmpty && seqs.first is Map) {
      final id = (seqs.first as Map)['masterBusId'];
      if (id is String && id.isNotEmpty) return id;
    }
    return 'bus-master';
  }

  String trackBusId(String trackId) {
    final raw = nleDocument.toJson();
    final seqs = raw['sequences'] as List? ?? const [];
    if (seqs.isNotEmpty && seqs.first is Map) {
      final tracks = (seqs.first as Map)['tracks'] as List? ?? const [];
      for (final t in tracks) {
        if (t is Map && t['id'] == trackId && t['busId'] is String) {
          return t['busId'] as String;
        }
      }
    }
    return masterAudioBusId;
  }

  InspectorEditOutcome _commitAudioBusRoutes({
    required List<Map<String, dynamic>> buses,
    required String masterId,
    Map<String, String> trackBusIds = const {},
    required String okMessage,
  }) {
    try {
      final op = doc.SetAudioBusRoutes(
        buses: buses,
        masterId: masterId,
        trackBusIds: trackBusIds,
      );
      return applyDocumentEditOperation(
        op,
        okMessage: okMessage,
        idPrefix: 'pro-bus',
      );
    } on StudioException catch (e) {
      final msg = '总线路由被拒绝（${e.code}）；工程未改动';
      status(msg);
      return InspectorEditOutcome.refused(e.code, msg);
    }
  }

  /// Create a sub-bus under [outputBusId] (defaults to sequence masterBusId),
  /// maintaining reciprocal `outputBusId` <-> parent `inputBusIds`.
  InspectorEditOutcome createAudioSubBus({
    String? id,
    String? name,
    String? outputBusId,
  }) {
    final buses = audioBuses;
    final masterId = masterAudioBusId;
    if (buses.length >= 64) {
      const msg = '总线数量已达上限 64 条；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_BUS_LIMIT', msg);
    }
    final targetParent =
        (outputBusId == null || outputBusId.isEmpty) ? masterId : outputBusId;
    final parent = buses.where((b) => b['id'] == targetParent).firstOrNull;
    if (parent == null) {
      const msg = '上级总线不存在（AUDIO_BUS_MISSING）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_BUS_MISSING', msg);
    }
    final existingIds = {for (final b in buses) b['id'] as String};
    var busId = id?.trim() ?? '';
    if (busId.isEmpty) {
      var n = 1;
      while (existingIds.contains('bus-sub-$n')) {
        n++;
      }
      busId = 'bus-sub-$n';
    }
    if (existingIds.contains(busId)) {
      const msg = '子总线 ID 重复（DUPLICATE_AUDIO_ROUTE）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('DUPLICATE_AUDIO_ROUTE', msg);
    }
    final busName = (name == null || name.trim().isEmpty) ? busId : name.trim();
    final parentInputs = List<String>.from(
      (parent['inputBusIds'] as List? ?? const []).map((e) => e.toString()),
    );
    if (!parentInputs.contains(busId)) {
      parentInputs.add(busId);
    }
    parent['inputBusIds'] = parentInputs;
    buses.add({
      'id': busId,
      'name': busName,
      'inputBusIds': <String>[],
      'gainDb': 0.0,
      'pan': 0.0,
      'effectIds': <String>[],
      'muted': false,
      'solo': false,
      'outputBusId': targetParent,
    });
    return _commitAudioBusRoutes(
      buses: buses,
      masterId: masterId,
      okMessage: '已新建子总线「$busName」',
    );
  }

  /// Delete a sub-bus (master bus forbidden), re-routing its child sub-buses
  /// and assigned audio tracks to `outputBusId ?? masterBusId` and maintaining
  /// reciprocal parent `inputBusIds` <-> child `outputBusId` atomically.
  InspectorEditOutcome deleteAudioSubBus(String busId) {
    final masterId = masterAudioBusId;
    if (busId == masterId) {
      const msg = '禁止删除主总线（AUDIO_MASTER_INVALID）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_MASTER_INVALID', msg);
    }
    final buses = audioBuses;
    final idx = buses.indexWhere((b) => b['id'] == busId);
    if (idx < 0) {
      const msg = '目标子总线不存在（AUDIO_BUS_MISSING）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_BUS_MISSING', msg);
    }
    final removed = buses.removeAt(idx);
    final newParentId = (removed['outputBusId'] as String?) ?? masterId;

    // Remove deleted busId from every remaining bus's inputBusIds.
    for (final b in buses) {
      final ins = List<String>.from(
        (b['inputBusIds'] as List? ?? const []).map((e) => e.toString()),
      )..removeWhere((id) => id == busId);
      b['inputBusIds'] = ins;
    }

    // Re-parent child sub-buses of the deleted bus to newParentId and update
    // newParent's inputBusIds reciprocally.
    final newParent = buses.where((b) => b['id'] == newParentId).firstOrNull;
    final newParentInputs = newParent == null
        ? <String>[]
        : List<String>.from(
            (newParent['inputBusIds'] as List? ?? const [])
                .map((e) => e.toString()),
          );
    for (final b in buses) {
      if (b['outputBusId'] == busId) {
        b['outputBusId'] = newParentId;
        final childId = b['id'] as String;
        if (!newParentInputs.contains(childId)) {
          newParentInputs.add(childId);
        }
      }
    }
    if (newParent != null) {
      newParent['inputBusIds'] = newParentInputs;
    }

    // Re-route any audio track currently assigned to busId to newParentId.
    final raw = nleDocument.toJson();
    final seqs = raw['sequences'] as List? ?? const [];
    final trackBusIds = <String, String>{};
    if (seqs.isNotEmpty && seqs.first is Map) {
      for (final t in ((seqs.first as Map)['tracks'] as List? ?? const [])) {
        if (t is Map &&
            t['kind'] == 'audio' &&
            t['id'] is String &&
            t['busId'] == busId) {
          trackBusIds[t['id'] as String] = newParentId;
        }
      }
    }
    return _commitAudioBusRoutes(
      buses: buses,
      masterId: masterId,
      trackBusIds: trackBusIds,
      okMessage: '已删除子总线 $busId 并改接下级至 $newParentId',
    );
  }

  /// Assign an audio track to [busId] via SetAudioBusRoutes.
  InspectorEditOutcome setTrackAudioBus(String trackId, String busId) {
    return _commitAudioBusRoutes(
      buses: audioBuses,
      masterId: masterAudioBusId,
      trackBusIds: {trackId: busId},
      okMessage: '已将轨道 $trackId 路由至总线 $busId',
    );
  }

  /// Re-parent sub-bus [busId] to [outputBusId], updating old parent's
  /// `inputBusIds`, new parent's `inputBusIds`, and `busId`'s `outputBusId`
  /// in the same atomic SetAudioBusRoutes commit.
  InspectorEditOutcome setAudioBusRouting(String busId, String outputBusId) {
    final masterId = masterAudioBusId;
    if (busId == masterId) {
      const msg = '主总线不可更改上级目标（AUDIO_MASTER_INVALID）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_MASTER_INVALID', msg);
    }
    final buses = audioBuses;
    final target = buses.where((b) => b['id'] == busId).firstOrNull;
    if (target == null) {
      const msg = '目标子总线不存在（AUDIO_BUS_MISSING）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_BUS_MISSING', msg);
    }
    final newParent = buses.where((b) => b['id'] == outputBusId).firstOrNull;
    if (newParent == null) {
      const msg = '目标上级总线不存在（AUDIO_BUS_MISSING）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_BUS_MISSING', msg);
    }
    final oldParentId = target['outputBusId'] as String?;
    if (oldParentId != null) {
      final oldParent = buses.where((b) => b['id'] == oldParentId).firstOrNull;
      if (oldParent != null) {
        final oldInputs = List<String>.from(
          (oldParent['inputBusIds'] as List? ?? const [])
              .map((e) => e.toString()),
        )..removeWhere((id) => id == busId);
        oldParent['inputBusIds'] = oldInputs;
      }
    }
    final newInputs = List<String>.from(
      (newParent['inputBusIds'] as List? ?? const []).map((e) => e.toString()),
    );
    if (!newInputs.contains(busId)) {
      newInputs.add(busId);
    }
    newParent['inputBusIds'] = newInputs;
    target['outputBusId'] = outputBusId;
    return _commitAudioBusRoutes(
      buses: buses,
      masterId: masterId,
      okMessage: '已将总线 $busId 改接至 $outputBusId',
    );
  }

  /// Update audio bus parameters (gainDb [-96, 12], pan [-1, 1], muted, solo)
  /// via SetAudioBusRoutes.
  InspectorEditOutcome setAudioBusParams(
    String busId, {
    double? gainDb,
    double? pan,
    bool? muted,
    bool? solo,
  }) {
    if (gainDb != null && (!gainDb.isFinite || gainDb < -96.0 || gainDb > 12.0)) {
      const msg = '总线增益超出范围 [-96, 12]（AUDIO_PARAMETER_RANGE）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_PARAMETER_RANGE', msg);
    }
    if (pan != null && (!pan.isFinite || pan < -1.0 || pan > 1.0)) {
      const msg = '总线声像超出范围 [-1, 1]（AUDIO_PARAMETER_RANGE）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_PARAMETER_RANGE', msg);
    }
    final buses = audioBuses;
    final target = buses.where((b) => b['id'] == busId).firstOrNull;
    if (target == null) {
      const msg = '目标总线不存在（AUDIO_BUS_MISSING）；工程未改动';
      status(msg);
      return const InspectorEditOutcome.refused('AUDIO_BUS_MISSING', msg);
    }
    if (gainDb != null) target['gainDb'] = gainDb;
    if (pan != null) target['pan'] = pan;
    if (muted != null) target['muted'] = muted;
    if (solo != null) target['solo'] = solo;
    return _commitAudioBusRoutes(
      buses: buses,
      masterId: masterAudioBusId,
      okMessage: '已更新总线 $busId 参数',
    );
  }

  void setMixer(String track, String key, Object value) {
    if (session.hasActivePanelSession) {
      final live = session.professionalPanelPreview;
      final mixerSrc = live['mixer'];
      final m = mixerSrc is Map
          ? Map<String, dynamic>.from(mixerSrc)
          : <String, dynamic>{};
      final trackSrc = m[track];
      final row = trackSrc is Map
          ? Map<String, dynamic>.from(trackSrc)
          : <String, dynamic>{};
      row[key] = value;
      m[track] = row;
      final next = Map<String, dynamic>.from(live);
      next['mixer'] = m;
      session.commitProfessionalPanelPreview(
        next,
        message: '已更新混音 $track / $key',
      );
      return;
    }
    final d = data,
        m = Map<String, dynamic>.from(d['mixer'] as Map? ?? {}),
        t = Map<String, dynamic>.from(m[track] as Map? ?? {});
    t[key] = value;
    m[track] = t;
    d['mixer'] = m;
    session.commitProfessional(d, message: '已更新混音 $track / $key');
  }

  void duck(bool enabled) => session.commitProfessional({
    ...data,
    'ducking': enabled,
  }, message: enabled ? '闪避开启：需双路真实 PCM' : '闪避关闭');
  void detectBeats() {
    proposeBeatCandidates();
  }

  void syncAudio() {
    final selected = session.selected.where((c) => pcm[c.id] != null).toList();
    if (selected.length < 2) {
      status('多机位对齐需要选中至少两条已有真实 PCM 的片段');
      return;
    }
    try {
      final ref = pcm[selected.first.id]!,
          hits = nle.MulticamAudioSync(sampleRate: ref.sampleRate).align(
            reference: ref.planes.first,
            tracks: {
              for (final c in selected.skip(1)) c.id: pcm[c.id]!.planes.first,
            },
            maxOffsetSamples: math.min(2048, ref.frames ~/ 2),
          );
      if (selected.any((c) => session.isTrackLocked(c.trackId))) {
        throw StateError('轨道已锁定');
      }
      if (hits.any((h) => h.status != nle.MulticamAudioSyncStatus.aligned)) {
        throw StateError('存在静音/不相关/过短候选，未移动');
      }
      final shifts = {
        for (final h in hits)
          h.trackId: selected.first.startUs - (h.seconds * 1e6).round(),
      };
      if (shifts.values.any((v) => v < 0)) throw StateError('对齐后越过零点，未移动');
      final clips = [
        for (final c in session.clips)
          shifts.containsKey(c.id) ? c.copyWith(startUs: shifts[c.id]) : c,
      ];
      for (final c in clips) {
        if (clips.any(
          (b) =>
              c.id != b.id &&
              c.trackId == b.trackId &&
              c.startUs < b.endUs &&
              b.startUs < c.endUs,
        )) {
          throw StateError('对齐将发生轨内碰撞');
        }
      }
      session.commitProfessional(
        data,
        clips: clips,
        message: '多机位 PCM 互相关对齐完成（无视频光流/解码推断）',
      );
    } catch (e) {
      status('多机位约束：$e');
    }
  }

  doc.WordTimedCaption caption({bool secondary = false}) {
    final textValue = text(secondary ? 'secondaryText' : 'primaryText', ''),
        language = text(
          secondary ? 'secondaryLanguage' : 'primaryLanguage',
          secondary ? 'en' : 'zh',
        );
    final duration = math.max(1, (clip?.durationUs ?? 1000000) ~/ 1000);
    if (!secondary) {
      final rawAsr = config['asrWords'];
      if (rawAsr is List && rawAsr.isNotEmpty) {
        final timed = <doc.TimedWord>[];
        for (var i = 0; i < rawAsr.length; i++) {
          final item = rawAsr[i];
          if (item is! Map) continue;
          final m = Map<String, dynamic>.from(item);
          final rawText = m['text'] as String? ?? '';
          if (rawText.isEmpty) continue;
          final t = rawText.trim().isEmpty ? rawText : rawText.trim();
          final start = (m['startMs'] as num?)?.round() ?? 0;
          var end = (m['endMs'] as num?)?.round() ?? start;
          if (end < start) end = start;
          timed.add(
            doc.TimedWord(text: t, startMs: start, endMs: end, index: i),
          );
        }
        if (timed.isNotEmpty) {
          final startMs = timed.first.startMs;
          var endMs = timed.last.endMs;
          if (endMs <= startMs) endMs = startMs + 1;
          return doc.WordTimedCaption(
            id: 'asr-primary',
            startMs: startMs,
            endMs: endMs,
            language: text('asrLanguage', language),
            text: timed.map((w) => w.text).join(' '),
            words: timed,
          );
        }
      }
    }
    final words = textValue.runes.map(String.fromCharCode).toList();
    return doc.WordTimedCaption(
      id: secondary ? 'caption-secondary' : 'caption-primary',
      startMs: 0,
      endMs: duration,
      language: language,
      text: textValue,
      words: [
        for (var i = 0; i < words.length; i++)
          doc.TimedWord(
            text: words[i],
            startMs: duration * i ~/ words.length,
            endMs: duration * (i + 1) ~/ words.length,
          ),
      ],
    );
  }

  int get captionClipDurationMs =>
      math.max(1, (clip?.durationUs ?? 1000000) ~/ 1000);

  /// Timeline captions associated with the currently selected clip ([clipId]).
  /// Only `clipLocal` or `source` anchors with `anchor.clipId == clipId` match;
  /// `absolute` captions are never associated.
  List<Map<String, dynamic>> targetTimelineCaptionsForSelectedClip() {
    final selectedId = clipId;
    if (selectedId.isEmpty) return const [];
    final raw = _storedNleJson();
    if (raw == null) return const [];
    final caps = raw['captions'];
    if (caps is! List) return const [];
    final out = <Map<String, dynamic>>[];
    for (final item in caps) {
      if (item is! Map) continue;
      final anchor = item['anchor'];
      if (anchor is! Map) continue;
      final kind = anchor['kind'];
      if ((kind == 'clipLocal' || kind == 'source') &&
          anchor['clipId'] == selectedId) {
        out.add(Map<String, dynamic>.from(item));
      }
    }
    return out;
  }

  /// Evaluate dynamic caption page preview using [doc.CaptionMotionSampler]
  /// with `WordTimedCaption.startMs == 0`, reading associated timeline caption
  /// extensions (`studio.caption_motion.v2`, `studio.caption_style.v1`,
  /// `studio.caption_words.v1`) instead of [caption].
  ({
    bool hasTargetCaptions,
    bool synced,
    String? activeCaptionId,
    doc.CaptionMotionFrame? motionFrame,
    doc.CaptionProgramStyleSpec styleSpec,
    List<doc.TimedWord> words,
    int? activeWordIndex,
    String styleName,
  }) evaluateDynamicCaptionPagePreview() {
    final styleName = text('captionStyle', 'karaoke');
    final targets = targetTimelineCaptionsForSelectedClip();
    if (targets.isEmpty) {
      return (
        hasTargetCaptions: false,
        synced: false,
        activeCaptionId: null,
        motionFrame: null,
        styleSpec: const doc.CaptionProgramStyleSpec.defaults(),
        words: const <doc.TimedWord>[],
        activeWordIndex: null,
        styleName: styleName,
      );
    }
    final raw = _storedNleJson()!;
    final hostClip = _documentClipIn(raw, clipId);
    final hostStart = hostClip != null && hostClip['timelineRange'] is Map
        ? doc.Q.fromJson(
            Map<String, dynamic>.from(
              (hostClip['timelineRange'] as Map)['start'] as Map,
            ),
          )
        : doc.Q(BigInt.from(clip?.startUs ?? 0), BigInt.from(1000000));

    final motionDoc = doc.readProjectCaptionMotion(raw);
    final wordsDoc = doc.readProjectCaptionWords(raw);
    final seq0 = (raw['sequences'] as List).first as Map;
    final canvasMap = seq0['canvas'] as Map?;
    final canvas = doc.CaptionCanvas(
      widthPx: (canvasMap?['width'] as int?) ?? 1920,
      heightPx: (canvasMap?['height'] as int?) ?? 1080,
    );

    final clipLocalPlayheadMs = math.max(
      0,
      (session.playheadUs - (clip?.startUs ?? 0)) ~/ 1000,
    );

    var anySynced = false;
    for (final cap in targets) {
      final id = cap['id'] as String;
      if (motionDoc.byCaptionId.containsKey(id) ||
          wordsDoc.containsKey(id) ||
          doc.readProjectCaptionStyle(raw, id) != null) {
        anySynced = true;
      }
    }

    for (final cap in targets) {
      final id = cap['id'] as String;
      final tr = cap['timelineRange'] as Map;
      final capStart = doc.Q.fromJson(
        Map<String, dynamic>.from(tr['start'] as Map),
      );
      final capDur = doc.Q.fromJson(
        Map<String, dynamic>.from(tr['duration'] as Map),
      );
      final offset = capStart - hostStart;
      final offsetMs =
          doc.sampleIndex(offset, 1000, doc.Rounding.tiesToEven).toInt();
      final capDurMs = math.max(
        1,
        doc.sampleIndex(capDur, 1000, doc.Rounding.tiesToEven).toInt(),
      );
      final captionLocalMs = clipLocalPlayheadMs - offsetMs;
      if (captionLocalMs < 0 || captionLocalMs >= capDurMs) continue;

      final hasMotion = motionDoc.byCaptionId.containsKey(id);
      final hasWords = wordsDoc.containsKey(id);
      final styleEntry = doc.readProjectCaptionStyle(raw, id);
      final capSynced = hasMotion || hasWords || styleEntry != null;
      if (!capSynced) {
        return (
          hasTargetCaptions: true,
          synced: false,
          activeCaptionId: id,
          motionFrame: null,
          styleSpec: const doc.CaptionProgramStyleSpec.defaults(),
          words: const <doc.TimedWord>[],
          activeWordIndex: null,
          styleName: styleName,
        );
      }
      final storedMotion = motionDoc.byCaptionId[id] ?? doc.CaptionMotionSpec();
      final storedWords = wordsDoc[id] ?? const <doc.TimedWord>[];
      final styleSpec = doc.CaptionProgramStyleSpec.fromStyleEntry(styleEntry);
      final wordCaption = doc.WordTimedCaption(
        id: id,
        startMs: 0,
        endMs: capDurMs,
        text: cap['text'] as String? ?? '',
        words: storedWords,
      );
      final frame = const doc.CaptionMotionSampler().sample(
        spec: storedMotion,
        caption: wordCaption,
        localTimeUs: captionLocalMs * 1000,
        captionDurationUs: capDurMs * 1000,
        canvas: canvas,
      );
      int? activeIdx;
      for (var i = 0; i < frame.units.length; i++) {
        if (frame.units[i].colorRole == 'highlight') {
          activeIdx = i;
          break;
        }
      }
      if (activeIdx == null && storedMotion.enter.preset == 'typewriter') {
        for (var i = frame.units.length - 1; i >= 0; i--) {
          if (frame.units[i].visible) {
            activeIdx = i;
            break;
          }
        }
      }
      return (
        hasTargetCaptions: true,
        synced: true,
        activeCaptionId: id,
        motionFrame: frame,
        styleSpec: styleSpec,
        words: storedWords,
        activeWordIndex: activeIdx,
        styleName: styleName,
      );
    }

    return (
      hasTargetCaptions: true,
      synced: anySynced,
      activeCaptionId: null,
      motionFrame: null,
      styleSpec: const doc.CaptionProgramStyleSpec.defaults(),
      words: const <doc.TimedWord>[],
      activeWordIndex: null,
      styleName: styleName,
    );
  }

  /// Explicitly and undoably sync the selected clip's dynamic caption preset
  /// and clip-local word timings into associated timeline captions'
  /// `studio.caption_motion.v2` and `studio.caption_words.v1` extensions.
  ///
  /// Does not create new captions, does not alter timeline caption `text`,
  /// `timelineRange`, or `manualFields`, and preserves `asrWords`
  /// `manualEdited` flags.
  ({bool ok, String message}) syncDynamicCaptionToTimeline() {
    final targets = targetTimelineCaptionsForSelectedClip();
    if (targets.isEmpty) {
      const msg = '当前选中片段没有关联的时间线字幕，未新建字幕（仅关联 clipLocal / source 锚定字幕）';
      status(msg);
      return (ok: false, message: msg);
    }
    final stored = _storedNleJson();
    if (stored == null) {
      const msg = '当前工程没有时间线文档，无法同步字幕';
      status(msg);
      return (ok: false, message: msg);
    }
    final nextJson = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(stored)) as Map,
    );
    final seq0 = (nextJson['sequences'] as List).first as Map;
    final tracks = (seq0['tracks'] as List).cast<Map>();
    for (final cap in targets) {
      final trackId = cap['trackId'] as String?;
      final isLocked = tracks.any(
        (t) => t['id'] == trackId && t['kind'] == 'caption' && t['locked'] == true,
      );
      if (isLocked) {
        const msg = '目标字幕轨已锁定（FIELD_LOCKED），整次同步已拒绝';
        status(msg);
        return (ok: false, message: msg);
      }
    }

    final hostClip = _documentClipIn(nextJson, clipId);
    final hostStart = hostClip != null && hostClip['timelineRange'] is Map
        ? doc.Q.fromJson(
            Map<String, dynamic>.from(
              (hostClip['timelineRange'] as Map)['start'] as Map,
            ),
          )
        : doc.Q(BigInt.from(clip?.startUs ?? 0), BigInt.from(1000000));

    // Read clip-local words from config['asrWords'] (including manualEdited == true)
    // without mutating or clearing manualEdited.
    final clipWords = <({String text, int startMs, int endMs})>[];
    final rawAsr = config['asrWords'];
    if (rawAsr is List && rawAsr.isNotEmpty) {
      for (final item in rawAsr) {
        if (item is! Map) continue;
        final wText = item['text'] as String? ?? '';
        if (wText.isEmpty) continue;
        final start = (item['startMs'] as num?)?.round() ?? 0;
        var end = (item['endMs'] as num?)?.round() ?? start;
        if (end < start) end = start;
        clipWords.add((text: wText, startMs: start, endMs: end));
      }
    } else {
      final primary = text('primaryText', '');
      final runes = primary.runes.map(String.fromCharCode).toList();
      final dur = captionClipDurationMs;
      for (var i = 0; i < runes.length; i++) {
        clipWords.add((
          text: runes[i],
          startMs: dur * i ~/ runes.length,
          endMs: dur * (i + 1) ~/ runes.length,
        ));
      }
    }

    final styleName = text('captionStyle', 'karaoke');
    var motionDoc = doc.readProjectCaptionMotion(nextJson);
    final wordsMap = Map<String, List<doc.TimedWord>>.from(
      doc.readProjectCaptionWords(nextJson),
    );

    for (final cap in targets) {
      final capId = cap['id'] as String;
      final tr = cap['timelineRange'] as Map;
      final capStart = doc.Q.fromJson(
        Map<String, dynamic>.from(tr['start'] as Map),
      );
      final capDur = doc.Q.fromJson(
        Map<String, dynamic>.from(tr['duration'] as Map),
      );
      final offset = capStart - hostStart;
      final offsetMs =
          doc.sampleIndex(offset, 1000, doc.Rounding.tiesToEven).toInt();
      final capDurMs = math.max(
        1,
        doc.sampleIndex(capDur, 1000, doc.Rounding.tiesToEven).toInt(),
      );

      final motionSpec = doc.mapLegacyCaptionStyle(
        styleName,
        captionDurationMs: capDurMs,
      );
      motionDoc = motionDoc.upsert(capId, motionSpec);

      final converted = <doc.TimedWord>[];
      for (final w in clipWords) {
        final localStart = w.startMs - offsetMs;
        final localEnd = w.endMs - offsetMs;
        if (localStart == localEnd) {
          if (localStart < 0 || localStart >= capDurMs) continue;
        } else {
          if (localEnd <= 0 || localStart >= capDurMs) continue;
        }
        final clampedStart = localStart.clamp(0, capDurMs);
        final clampedEnd = localEnd.clamp(clampedStart, capDurMs);
        converted.add(
          doc.TimedWord(
            text: w.text,
            startMs: clampedStart,
            endMs: clampedEnd,
            index: converted.length,
          ),
        );
      }
      if (converted.isEmpty) {
        wordsMap.remove(capId);
      } else {
        wordsMap[capId] = converted;
      }
    }

    var updated = doc.writeProjectCaptionMotion(nextJson, motionDoc);
    updated = doc.writeProjectCaptionWords(updated, wordsMap);
    final validated = doc.ProjectDocument.fromJson(updated);
    const okMsg = '已同步动态字幕动效与词级时间到时间线（可撤销）';
    session.commitProfessional(
      {
        ...data,
        'nleDocument': validated.toJson(),
        'lastNleOp': 'SyncDynamicCaptionToTimeline',
      },
      message: okMsg,
    );
    syncExportCaptionsHaveMotion();
    status(okMsg);
    return (ok: true, message: okMsg);
  }

  bool get hasAsrWordTimings {
    final raw = config['asrWords'];
    return raw is List && raw.isNotEmpty;
  }

  bool get manualPrimaryEdited => flag('manualPrimaryEdited');

  bool get hasPendingAsrWordConflict =>
      pendingAsrWords != null &&
      pendingAsrWords!.isNotEmpty &&
      pendingAsrWordsClipId == clipId;

  bool get hasPendingAsrPrimaryOverwrite =>
      manualPrimaryEdited &&
      pendingAsrPrimaryClipId == clipId &&
      pendingAsrPrimaryText != null &&
      pendingAsrPrimaryText != text('primaryText', '');

  bool get hasPendingCaptionTranslation =>
      pendingCaptionTranslation != null &&
      pendingCaptionTranslation!.isNotEmpty &&
      pendingCaptionTranslationClipId == clipId;

  int get manualEditedWordCount {
    final raw = config['asrWords'];
    if (raw is! List) return 0;
    var count = 0;
    for (final item in raw) {
      if (item is Map && item['manualEdited'] == true) count++;
    }
    return count;
  }

  List<Map<String, dynamic>> captionWordEntries() {
    final raw = config['asrWords'];
    if (raw is List && raw.isNotEmpty) {
      final result = <Map<String, dynamic>>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final m = Map<String, dynamic>.from(item);
        final rawText = m['text'] as String? ?? '';
        if (rawText.isEmpty) continue;
        final start = (m['startMs'] as num?)?.round() ?? 0;
        var end = (m['endMs'] as num?)?.round() ?? start;
        if (end < start) end = start;
        result.add(<String, dynamic>{
          ...m,
          'text': rawText.trim().isEmpty ? rawText : rawText.trim(),
          'startMs': start,
          'endMs': end,
          'manualEdited': m['manualEdited'] == true,
        });
      }
      if (result.isNotEmpty) return result;
    }
    final cue = caption();
    return [
      for (final w in cue.words)
        <String, dynamic>{
          'text': w.text,
          'startMs': w.startMs,
          'endMs': w.endMs,
          'manualEdited': false,
        },
    ];
  }

  bool isCaptionWordManualEdited(int index) {
    final entries = captionWordEntries();
    if (index < 0 || index >= entries.length) return false;
    return entries[index]['manualEdited'] == true;
  }

  void setPrimaryCaptionText(String value) {
    setMany(
      {'primaryText': value, 'manualPrimaryEdited': true},
      message: '已更新 primaryText · ${clip?.label ?? "无片段"}',
    );
  }

  bool updateCaptionWordTiming(
    int index, {
    required String startText,
    required String endText,
  }) {
    final entries = captionWordEntries();
    if (index < 0 || index >= entries.length) {
      captionWordEditError = '词条索引越界，已保留原值';
      status(captionWordEditError!);
      return false;
    }
    final startTrimmed = startText.trim();
    final endTrimmed = endText.trim();
    final startMs = int.tryParse(startTrimmed);
    final endMs = int.tryParse(endTrimmed);
    if (startTrimmed.isEmpty ||
        endTrimmed.isEmpty ||
        startMs == null ||
        endMs == null) {
      captionWordEditError =
          '第 ${index + 1} 词：起止时间必须为有效数字（毫秒），已保留原值';
      status(captionWordEditError!);
      return false;
    }
    if (startMs >= endMs) {
      captionWordEditError =
          '第 ${index + 1} 词：开始时间必须严格小于结束时间（start < end），已保留原值';
      status(captionWordEditError!);
      return false;
    }
    final maxMs = captionClipDurationMs;
    if (startMs < 0 || endMs > maxMs) {
      captionWordEditError =
          '第 ${index + 1} 词：时间超出字幕片段区间 [0, ${maxMs}ms]，已保留原值';
      status(captionWordEditError!);
      return false;
    }
    if (index > 0) {
      final prevEnd = (entries[index - 1]['endMs'] as num).round();
      if (startMs < prevEnd) {
        captionWordEditError =
            '第 ${index + 1} 词：开始时间（${startMs}ms）与上一词结束时间（${prevEnd}ms）重叠，已保留原值';
        status(captionWordEditError!);
        return false;
      }
    }
    if (index + 1 < entries.length) {
      final nextStart = (entries[index + 1]['startMs'] as num).round();
      if (endMs > nextStart) {
        captionWordEditError =
            '第 ${index + 1} 词：结束时间（${endMs}ms）与下一词开始时间（${nextStart}ms）重叠，已保留原值';
        status(captionWordEditError!);
        return false;
      }
    }
    final oldStart = (entries[index]['startMs'] as num).round();
    final oldEnd = (entries[index]['endMs'] as num).round();
    if (startMs == oldStart && endMs == oldEnd) {
      captionWordEditError = null;
      return true;
    }
    captionWordEditError = null;
    final updated = <Map<String, dynamic>>[
      for (var i = 0; i < entries.length; i++)
        if (i == index)
          <String, dynamic>{
            ...entries[i],
            'startMs': startMs,
            'endMs': endMs,
            'manualEdited': true,
          }
        else
          Map<String, dynamic>.from(entries[i]),
    ];
    setMany(
      {'asrWords': updated},
      message: '已修订第 ${index + 1} 词起止时间（可撤销）',
    );
    return true;
  }

  void confirmOverwriteManualAsrWords() {
    if (!hasPendingAsrWordConflict) return;
    final nextWords = [
      for (final w in pendingAsrWords!) Map<String, dynamic>.from(w),
    ];
    pendingAsrWords = null;
    pendingAsrWordsClipId = null;
    setMany(
      {'asrWords': nextWords},
      message: '已用新识别结果覆盖词级时间（可撤销）',
    );
  }

  void keepManualAsrWords() {
    if (!hasPendingAsrWordConflict) return;
    pendingAsrWords = null;
    pendingAsrWordsClipId = null;
    status('已保留原人工修订词级时间');
  }

  void applyPendingAsrPrimaryText() {
    if (!hasPendingAsrPrimaryOverwrite) return;
    final nextPrimary = pendingAsrPrimaryText!;
    pendingAsrPrimaryText = null;
    pendingAsrPrimaryClipId = null;
    setMany(
      {'primaryText': nextPrimary, 'manualPrimaryEdited': false},
      message: '已用识别文本覆盖主字幕文字（可撤销）',
    );
  }

  void confirmPendingCaptionTranslation() {
    if (!hasPendingCaptionTranslation) return;
    final candidate = pendingCaptionTranslation!;
    pendingCaptionTranslation = null;
    pendingCaptionTranslationClipId = null;
    setMany(
      {'secondaryText': candidate},
      message: '已确认写入翻译副字幕（可撤销）',
    );
  }

  void dismissPendingCaptionTranslation() {
    if (!hasPendingCaptionTranslation) return;
    pendingCaptionTranslation = null;
    pendingCaptionTranslationClipId = null;
    status('已放弃待确认译文候选，保留原副字幕');
  }

  static String _normalizeWordToken(Object? value) =>
      (value?.toString() ?? '').trim().toLowerCase();

  doc.BilingualSubtitleTrack get bilingual {
    final a = caption(), b = caption(secondary: true);
    return doc.BilingualSubtitleTrack(
      primaryLanguage: a.language,
      secondaryLanguage: b.language,
      cues: [
        doc.BilingualSubtitleCue(
          id: 'paired',
          startMs: 0,
          endMs: a.endMs,
          primaryText: a.text,
          secondaryText: b.text,
          primaryLanguage: a.language,
          secondaryLanguage: b.language,
          primaryWords: a,
          secondaryWords: b,
        ),
      ],
    );
  }

  String captionExport(
    doc.CaptionFormat format, {
    doc.AssFontLayoutPolicy? fontPolicy,
  }) => doc.DynamicCaptionFormats.exportBilingual(
    bilingual,
    format,
    karaoke: doc.AssKaraokeMode.kf,
    fontPolicy: fontPolicy,
  ).text;
  exchange.InterchangeTimeline get interchange => exchange.InterchangeTimeline(
    id: session.boundDraftId ?? 'workbench',
    name: '当前工作台',
    frameRate: sequenceFrameRate,
    tracks: [
      for (final t in session.tracks)
        exchange.InterchangeTrack(
          id: t.id,
          name: t.id,
          kind: isAudioTrack(t.id)
              ? exchange.TrackKind.audio
              : exchange.TrackKind.video,
          locked: t.locked,
          items: [
            for (final c in session.clips.where((c) => c.trackId == t.id))
              exchange.InterchangeClip(
                id: c.id,
                name: c.label,
                timelineStart: exchange.InterchangeTime.rational(
                  c.startUs,
                  1000000,
                ),
                duration: exchange.InterchangeTime.rational(
                  c.durationUs,
                  1000000,
                ),
                sourceIn: exchange.InterchangeTime.rational(
                  c.sourceInUs,
                  1000000,
                ),
                sourceOut: exchange.InterchangeTime.rational(
                  c.sourceInUs + (c.durationUs * c.rate).round(),
                  1000000,
                ),
                speed: exchange.InterchangeTime.rational(
                  (c.rate * 1000).round(),
                  1000,
                ),
              ),
          ],
        ),
    ],
  );
  exchange.InterchangeExportResult exportProject(String format) =>
      switch (format) {
        'FCPXML' => exchange.FcpxmlCodec().export(interchange),
        'EDL' => exchange.EdlCodec().export(interchange),
        _ => exchange.OtioCodec().export(interchange),
      };
  exchange.InterchangeImportResult importPreview(String format, String input) =>
      switch (format) {
        'FCPXML' => exchange.FcpxmlCodec().import(input),
        'EDL' => exchange.EdlCodec().import(input),
        _ => exchange.OtioCodec().import(input),
      };
  void importTimeline(exchange.InterchangeTimeline timeline) {
    if (timeline.tracks.map((t) => t.id).toSet().length !=
            timeline.tracks.length ||
        timeline.tracks
                .expand((t) => t.clips)
                .map((c) => c.id)
                .toSet()
                .length !=
            timeline.tracks.expand((t) => t.clips).length) {
      status('工程导入拒绝：重复标识');
      return;
    }
    final clips = [
      for (final t in timeline.tracks)
        for (final c in t.clips)
          WorkbenchClip(
            id: c.id,
            trackId: t.id,
            label: c.name,
            startUs: (c.timelineStart.seconds * 1e6).round(),
            durationUs: (c.duration.seconds * 1e6).round(),
            sourceInUs: (c.sourceIn.seconds * 1e6).round(),
            rate: c.speed.seconds,
          ),
    ];
    if (clips.any(
      (c) => c.durationUs <= 0 || c.rate <= 0 || !c.rate.isFinite,
    )) {
      status('工程导入拒绝：不支持的变速/时长');
      return;
    }
    session.commitProfessional(
      {...data}..remove('nleDocument'),
      clips: clips,
      tracks: [
        for (final t in timeline.tracks)
          WorkbenchTrack(id: t.id, locked: t.locked),
      ],
      message: '已导入中立时间线元数据；媒体尚未重连，未声称媒体可播放',
    );
  }

  String fingerprintFor(exchange.ExportPreset preset) {
    final sources = <String, String>{
      for (final entry in session.mediaSources.entries)
        entry.key: entry.value.sourceHash,
    };
    final bake = data['finisherBake'];
    final bakePayload = bake is Map
        ? Map<String, dynamic>.from(bake)
        : <String, dynamic>{
            'videoFilterGraph': finisherBakeVideoFilterGraph,
            'audioFilterGraph': finisherBakeAudioFilterGraph,
          };
    final videoGraph =
        (bakePayload['videoFilterGraph'] ?? finisherBakeVideoFilterGraph)
            .toString();
    final audioGraph =
        (bakePayload['audioFilterGraph'] ?? finisherBakeAudioFilterGraph)
            .toString();
    return exchange.CacheFingerprint.compute(
      sourceContentHash: jsonEncode(sources),
      parameters: {
        'project': jsonEncode(session.toProjectJson()),
        'clips': jsonEncode([
          for (final c in session.clips)
            {
              'id': c.id,
              'trackId': c.trackId,
              'startUs': c.startUs,
              'durationUs': c.durationUs,
              'sourceInUs': c.sourceInUs,
              'rate': c.rate,
              'gainDb': c.gainDb,
              'muted': c.muted,
              'assetId': c.assetId,
            },
        ]),
        'tracks': jsonEncode([
          for (final t in session.tracks)
            {
              'id': t.id,
              'muted': t.muted,
              'solo': t.solo,
              'gainDb': t.gainDb,
            },
        ]),
        // Phase 36: same codec preset + different bake must not hit old cache.
        'finisherBake': jsonEncode(bakePayload),
        'finisherBakeVideo': videoGraph,
        'finisherBakeAudio': audioGraph,
      },
      preset: preset,
    );
  }

  exchange.InterchangeRange get renderRange => exchange.InterchangeRange(
    start: exchange.InterchangeTime.zero,
    end: exchange.InterchangeTime.rational(
      math.max(1, session.timelineDurationUs),
      1000000,
    ),
  );

  List<exchange.RenderInputClip> resolveRenderInputs({
    required bool audioOnly,
  }) {
    final clips = session.clips.toList()
      ..sort((a, b) => a.startUs.compareTo(b.startUs));
    final inputs = <exchange.RenderInputClip>[];
    for (final clip in clips) {
      if (clip.rate != 1) {
        continue; // Phase 6 filtergraph; skip dishonest stretch.
      }
      final source = sourceFor(clip);
      if (source == null) {
        continue;
      }
      final isAudio = isAudioTrack(clip.trackId);
      if (audioOnly && !isAudio) {
        continue;
      }
      if (!audioOnly && isAudio) {
        continue;
      }
      inputs.add(
        exchange.RenderInputClip(
          path: source.uri,
          timelineStartUs: clip.startUs,
          durationUs: clip.durationUs,
          sourceInUs: clip.sourceInUs,
          rate: clip.rate,
          hasVideo: !isAudio,
          hasAudio: true,
        ),
      );
    }
    if (inputs.isEmpty) {
      // Fall back to any bound media source so a single imported clip still exports.
      for (final source in session.mediaSources.values) {
        inputs.add(
          exchange.RenderInputClip(
            path: source.uri,
            timelineStartUs: 0,
            durationUs: source.durationUs,
            hasVideo: !audioOnly,
            hasAudio: true,
          ),
        );
        break;
      }
    }
    return inputs;
  }

  String enqueue(
    exchange.ExportPreset preset, {
    exchange.ExportOutputSelection outputSelection =
        const exchange.ExportOutputSelection.raw(),
  }) {
    // Product export start: bind export timeline clone for queue marks.
    bindExportCloneForExportStart();
    final fingerprint = fingerprintFor(preset);
    final pinnedClone = exportTimelineClone?.taskFixedContent?.timeline;
    final mediaPins = _mediaBinUrisToPinAtEnqueue();
    final fontPins = _fontSnapshotUrisToPinAtEnqueue();
    // Restored jobs keep their IDs, while a new queue starts its own counter.
    // Preserve automatic numbering for an empty queue; otherwise choose an ID
    // that cannot collide with restored or cleared jobs.
    String? nextId;
    if (queue.jobs.isNotEmpty || _clearedJobIds.isNotEmpty) {
      var maxId = 0;
      for (final existing in [
        ...queue.jobs.map((j) => j.id),
        ..._clearedJobIds,
      ]) {
        final match = RegExp(r'^rq-(\d+)$').firstMatch(existing);
        if (match != null) {
          maxId = math.max(maxId, int.tryParse(match.group(1)!) ?? 0);
        }
      }
      var n = maxId + 1;
      while (queue.job('rq-$n') != null || _clearedJobIds.contains('rq-$n')) {
        n++;
      }
      nextId = 'rq-$n';
    }
    final id = queue.enqueue(
      id: nextId,
      timelineId: session.boundDraftId ?? 'workbench',
      outputName: 'export-${preset.id.name}.${preset.container}',
      preset: preset,
      revision: jsonEncode(session.toProjectJson()),
      pinnedParameters: {
        'fingerprint': fingerprint,
        'finisherBakeVideo': finisherBakeVideoFilterGraph,
        'finisherBakeAudio': finisherBakeAudioFilterGraph,
        if (pinnedClone != null)
          exportCloneTaskFixedTimelinePinKey: jsonEncode(pinnedClone),
        exportMediaBinUriPinKey: jsonEncode(mediaPins),
        if (fontPins.isNotEmpty)
          exportFontSnapshotUriPinKey: jsonEncode(fontPins),
      },
      // Design 3.10: pin selection at enqueue so later dialog edits do not
      // rewrite an already queued job; S1 encode reads started.outputSelection.
      outputSelection: outputSelection,
    );
    jobCache[id] = cache.query(fingerprint: fingerprint, range: renderRange);
    _exportContentAtEnqueue[id] = session.backgroundContentFingerprint();
    return id;
  }

  Future<void> runQueuedJob(String? preferredId) async {
    if (preferredId != null) {
      final current = queue.job(preferredId);
      if (current == null ||
          current.status != exchange.RenderJobStatus.queued) {
        status('没有可执行的排队任务，或已有任务在运行');
        return;
      }
    }
    // Whatever preferredId is, startNext() pops peekNext().
    final candidate = queue.peekNext();
    if (candidate == null) {
      status('没有可执行的排队任务，或已有任务在运行');
      return;
    }
    if (_activeRenderExecutionByKey.containsKey(
      (_renderQueueGeneration, candidate.id),
    )) {
      status('上一次执行尚未结束，请稍后再开始');
      return;
    }
    final started = queue.startNext();
    if (started == null) {
      status('没有可执行的排队任务，或已有任务在运行');
      return;
    }
    await _executeStarted(started);
  }

  Future<void> _executeStarted(exchange.RenderJob started) async {
    final gen = _renderQueueGeneration;
    final execKey = (gen, started.id);
    final token = ++_renderExecutionSeq;
    _activeRenderExecutionByKey[execKey] = token;
    try {
    if (_isAbandonedRenderExecution(gen, started.id, token)) return;
    _cancelRequested.remove(started.id);
    // Non-audio-only product export requires the same S1 compositor + native
    // CPU source the monitor uses. Without it, fail honestly: do not reuse a
    // SmartRenderCache hit filled by the ffmpeg fallback, and do not fall
    // through to trim/concat. Audio-only keeps the program-PCM path below.
    // Design 4.6: a kept finisher bake must be handled by the same compositor
    // at both the monitor and the export, or shown the same way in the monitor.
    // S1 and the program-PCM audio-only path do not apply the pinned ffmpeg
    // bake graphs. Refuse instead of encoding a program frame that drops them.
    final pinnedBakeVideo =
        started.pinnedParameters['finisherBakeVideo'] ?? '';
    final pinnedBakeAudio =
        started.pinnedParameters['finisherBakeAudio'] ?? '';
    if (pinnedBakeVideo.isNotEmpty || pinnedBakeAudio.isNotEmpty) {
      if (_isAbandonedRenderExecution(gen, started.id, token)) return;
      const note =
          '成片精修烘焙已钉在这次导出任务上，节目合成器的监视器和导出都不施加这套 bake。'
          '不以导出专用滤镜冒充节目帧。';
      queue.fail(started.id, note);
      status(note);
      return;
    }
    final s1Bound = programCompositor != null &&
        programCompositor!.nativeFrameSource != null;
    if (!started.preset.isAudioOnly && !s1Bound) {
      if (_isAbandonedRenderExecution(gen, started.id, token)) return;
      const note =
          '节目合成器未接 native CPU 合成（真实媒体）。不以 trim/concat 或缓存冒充节目帧。';
      queue.fail(started.id, note);
      status(note);
      return;
    }
    final fingerprint =
        started.pinnedParameters['fingerprint'] ??
        fingerprintFor(started.preset);
    final lookup = cache.query(fingerprint: fingerprint, range: renderRange);
    jobCache[started.id] = lookup;
    // SmartRenderCache is filled only by the ffmpeg fallback. A hit can be a
    // non-compositor / non-program-audio export. When the S1 native compositor
    // is bound, or this job is audio-only (program PCM → m4a), do not reuse
    // that payload.
    final skipStaleSmartCache =
        started.preset.isAudioOnly ||
        (programCompositor != null &&
            programCompositor!.nativeFrameSource != null);
    if (!skipStaleSmartCache && lookup.isFullHit && lookup.hits.isNotEmpty) {
      final ref = lookup.hits.first.payloadRef;
      if (ref != null) {
        final exists = renderPayloadExists == null
            ? false
            : await renderPayloadExists!(ref);
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        if (exists) {
          queue.updateProgress(started.id, 1);
          queue.complete(started.id);
          jobResults[started.id] = exchange.RenderExecutionResult(
            outputPath: ref,
            cacheHit: true,
            durationUs: _sequenceProgramDurationUsForJob(started),
            encoderNote: 'SmartRenderCache hit',
          );
          unawaited(persistRenderQueue());
          status('缓存命中，跳过重编码：$ref');
          return;
        }
      }
    }
    if (!renderExecutor.supportsLocalEncode) {
      if (_isAbandonedRenderExecution(gen, started.id, token)) return;
      queue.fail(started.id, renderExecutor.capabilityNote);
      status(renderExecutor.capabilityNote);
      return;
    }
    final root = renderOutputDirectory;
    if (root == null || root.isEmpty) {
      if (_isAbandonedRenderExecution(gen, started.id, token)) return;
      queue.fail(started.id, '未配置本地渲染输出目录');
      status('未配置本地渲染输出目录');
      return;
    }
    // S1: when a native CPU frame source is bound, encode compositor program
    // frames via OfflineRenderOutlet (composePixels sequence). Not trim/concat.
    final s1 = programCompositor;
    if (s1 != null &&
        s1.nativeFrameSource != null &&
        !started.preset.isAudioOnly) {
      final snapshot = _exportComposeSnapshot(started);
      final durationUs = session.timelineDurationUs;
      final exportFps = _sequenceFrameRateForExportJob(started);
      final fpsNum = exportFps.numerator;
      final fpsDen = exportFps.denominator;
      final frameUs = 1000000 * fpsDen ~/ fpsNum;
      // Delivery-frame count must match the fixed sequence duration that
      // S1NativeCpuFrameSource admits — not session.timelineDurationUs, which
      // pads to ≥10s for the UI ruler. Padding would request out-of-range
      // delivery indices (S1_DELIVERY_FRAME_OUT_OF_RANGE) after content ends.
      // Prefer rational tiesToEven of fixedProjectJson sequence duration
      // (same grid as TimelineVideoGraph / encodeS1). Fall back to integer
      // ceil of session duration only when no fixed project is bound.
      final int frameCount;
      final fixed = snapshot.fixedProjectJson;
      if (fixed != null) {
        final seq = (fixed['sequences'] as List).first as Map;
        final dur = doc.Q.fromJson(
          Map<String, dynamic>.from(seq['duration'] as Map),
        );
        final fpsDoc = doc.FrameRate(fpsNum, fpsDen);
        final n = fpsDoc.frameIndex(dur, doc.Rounding.tiesToEven).toInt();
        frameCount = n < 1 ? 1 : n;
      } else {
        frameCount = durationUs <= 0
            ? 1
            : (durationUs + frameUs - 1) ~/ frameUs;
      }
      final launchSerial = await _ensureRenderLaunchSerial();
      if (_isAbandonedRenderExecution(gen, started.id, token)) return;
      final outputPath = _formatRenderOutputPath(
        root,
        gen,
        launchSerial,
        started.id,
        started.outputName,
      );
      try {
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        queue.updateProgress(started.id, 0.05);
        final evaluator = programAudioEvaluator;
        final canPlay = doc.previewCanPlayProgramAudioFromEvaluator(evaluator);
        final pinnedTimeline = _taskFixedTimelinePinnedOnJob(started);
        final programAudioPlan = doc.planProductShellProgramAudio(
          includeEmbeddedAudioInProgramAudio: pinnedTimeline == null
              ? includeEmbeddedAudioInProgramAudio
              : pinnedTimeline['includeEmbeddedAudioInProgramAudio'] == true,
          limiterChoice: pinnedTimeline == null
              ? limiterChoice
              : _limiterChoiceFromTimeline(pinnedTimeline),
          previewCanPlayProgramAudio: canPlay,
        );
        String? programAudioPcmPath;
        int? programAudioSampleCount;
        if (canPlay && evaluator != null) {
          final dir = programAudioScratchDirectory;
          if (dir == null || dir.isEmpty) {
            if (_isAbandonedRenderExecution(gen, started.id, token)) return;
            queue.fail(started.id, '节目声音求值目录未配置');
            status('节目声音求值目录未配置');
            return;
          }
          final projectRaw =
              _exportProjectDocumentForJob(started) ??
              workbenchProgramDocument?.call().toJson();
          if (projectRaw == null) {
            if (_isAbandonedRenderExecution(gen, started.id, token)) return;
            queue.fail(started.id, '节目声音求值缺少工程文档');
            status('节目声音求值缺少工程文档');
            return;
          }
          final project = Map<String, dynamic>.from(projectRaw);
          doc.patchProductShellAssetExternalLocators(
            project,
            uriByAssetId: _mediaBinUrisForExportJob(started),
          );
          doc.patchProductShellClipStaticGains(
            project,
            staticDbByClipId: _clipStaticGainsForExportJob(started),
          );
          doc.patchProductShellClipProgramAudioMutes(
            project,
            mutedClipIds: _clipMutesForExportJob(started),
          );
          doc.patchProductShellProgramAudioMixerConfig(
            project,
            mixerConfig: _programAudioMixerConfigForExportJob(started),
          );
          doc.patchProductShellClipAudioGainCurves(
            project,
            audioGainCurvesByClipId: _clipAudioGainCurvesForExportJob(started),
          );
          doc.patchProductShellClipRetime(
            project,
            clipRetimeByClipId: _clipRetimeForExportJob(started),
          );
          try {
            final evaluation = await evaluator.prepareProgramAudio(
              projectDocument: project,
              includeEmbeddedAudioInProgramAudio:
                  programAudioPlan.includeEmbeddedAudioInProgramAudio,
              limiterChoice: programAudioPlan.limiterChoice,
              directory: _nextProgramAudioScratchDir(dir, gen, launchSerial),
            );
            if (_isAbandonedRenderExecution(gen, started.id, token)) return;
            lastProgramAudioEvaluation = evaluation;
            programAudioPcmPath = evaluation.path;
            programAudioSampleCount = evaluation.sampleCount;
          } on StudioException catch (e) {
            if (_isAbandonedRenderExecution(gen, started.id, token)) return;
            // No contributions / missing media: silent program-frame video
            // (same as monitor showing a frame without play). Do not fail the
            // encode; do not invent export-only sound.
            if (e.code == 'PERSISTENT_AUDIO_REQUIRED' ||
                e.code == 'EMBEDDED_AUDIO_REQUIRED' ||
                e.code == 'MEDIA_BYTES_UNAVAILABLE') {
              lastProgramAudioEvaluation = null;
              programAudioPcmPath = null;
              programAudioSampleCount = null;
            } else {
              rethrow;
            }
          }
        }
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        final encoded = await doc.encodeS1ProgramFrameSequence(
          compositor: s1,
          snapshot: doc.NormalizedTimelineSnapshot(
            mediaVersionsByClipId: snapshot.mediaVersionsByClipId,
            captionEntries: snapshot.captionEntries,
            captionFonts: snapshot.captionFonts,
            clipGainsByClipId: snapshot.clipGainsByClipId,
            includeEmbeddedAudioInProgramAudio:
                programAudioPlan.includeEmbeddedAudioInProgramAudio,
            fixedProjectJson: snapshot.fixedProjectJson,
            mediaBinUriByAssetId: snapshot.mediaBinUriByAssetId,
            clipColorGradesByClipId: snapshot.clipColorGradesByClipId,
            clipMotionMasksByClipId: snapshot.clipMotionMasksByClipId,
            clipAdjustmentLayersByClipId: snapshot.clipAdjustmentLayersByClipId,
            clipRetimeByClipId: snapshot.clipRetimeByClipId,
            programAudioMixerConfig: snapshot.programAudioMixerConfig,
            clipAudioGainCurvesByClipId: snapshot.clipAudioGainCurvesByClipId,
            burnCaptions: snapshot.burnCaptions,
            captionMotionByCaptionId: snapshot.captionMotionByCaptionId,
            captionStylesByCaptionId: snapshot.captionStylesByCaptionId,
            captionWordsByCaptionId: snapshot.captionWordsByCaptionId,
          ),
          frameCount: frameCount.clamp(1, 120000),
          outputPath: outputPath,
          fpsNum: fpsNum,
          fpsDen: fpsDen,
          limiterChoice: programAudioPlan.limiterChoice,
          programAudioPlan: programAudioPlan,
          programAudioPcmPath: programAudioPcmPath,
          programAudioSampleCount: programAudioSampleCount,
          // Design 3.10: size/fps/44.1 map on uncompressed program frames
          // inside encodeS1 before the first encode (not a remux of MP4).
          outputSelection: started.outputSelection,
          // Queued ExportPreset (h264/prores/webm); audioOnly uses program PCM path.
          preset: started.preset,
        );
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        queue.updateProgress(started.id, 1);
        queue.complete(started.id);
        programCompositorExportNote =
            '已经 OfflineRenderOutlet 编码合成器节目帧序列（${encoded['width']}x${encoded['height']}×${encoded['frameCount']}）';
        jobResults[started.id] = exchange.RenderExecutionResult(
          outputPath: outputPath,
          cacheHit: false,
          durationUs: _sequenceProgramDurationUsForJob(started),
          encoderNote:
              encoded['encoderNote'] as String? ??
              'S1 OfflineRenderOutlet program frames',
        );
        status(programCompositorExportNote!);
        return;
      } catch (e) {
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        queue.fail(started.id, 'S1 合成器节目帧导出失败：$e');
        status('S1 合成器节目帧导出失败：$e');
        return;
      }
    }

    // Audio-only: encode the same prepared program PCM the product monitor
    // plays (m4a/AAC). Do not trim/concat an arbitrary bound media file.
    if (started.preset.isAudioOnly) {
      final launchSerial = await _ensureRenderLaunchSerial();
      if (_isAbandonedRenderExecution(gen, started.id, token)) return;
      final outputPath = _formatRenderOutputPath(
        root,
        gen,
        launchSerial,
        started.id,
        started.outputName,
      );
      try {
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        queue.updateProgress(started.id, 0.05);
        final evaluator = programAudioEvaluator;
        final canPlay = doc.previewCanPlayProgramAudioFromEvaluator(evaluator);
        if (!canPlay || evaluator == null) {
          if (_isAbandonedRenderExecution(gen, started.id, token)) return;
          queue.fail(started.id, '纯音频导出需要监视器可播的节目声音（prepareAudio/mix48k）');
          status('纯音频导出需要监视器可播的节目声音');
          return;
        }
        final pinnedTimeline = _taskFixedTimelinePinnedOnJob(started);
        final programAudioPlan = doc.planProductShellProgramAudio(
          includeEmbeddedAudioInProgramAudio: pinnedTimeline == null
              ? includeEmbeddedAudioInProgramAudio
              : pinnedTimeline['includeEmbeddedAudioInProgramAudio'] == true,
          limiterChoice: pinnedTimeline == null
              ? limiterChoice
              : _limiterChoiceFromTimeline(pinnedTimeline),
          previewCanPlayProgramAudio: canPlay,
        );
        final dir = programAudioScratchDirectory;
        if (dir == null || dir.isEmpty) {
          if (_isAbandonedRenderExecution(gen, started.id, token)) return;
          queue.fail(started.id, '节目声音求值目录未配置');
          status('节目声音求值目录未配置');
          return;
        }
        final projectRaw =
            _exportProjectDocumentForJob(started) ??
            workbenchProgramDocument?.call().toJson();
        if (projectRaw == null) {
          if (_isAbandonedRenderExecution(gen, started.id, token)) return;
          queue.fail(started.id, '节目声音求值缺少工程文档');
          status('节目声音求值缺少工程文档');
          return;
        }
        final project = Map<String, dynamic>.from(projectRaw);
        doc.patchProductShellAssetExternalLocators(
          project,
          uriByAssetId: _mediaBinUrisForExportJob(started),
        );
        doc.patchProductShellClipStaticGains(
          project,
          staticDbByClipId: _clipStaticGainsForExportJob(started),
        );
        doc.patchProductShellClipProgramAudioMutes(
          project,
          mutedClipIds: _clipMutesForExportJob(started),
        );
        doc.patchProductShellProgramAudioMixerConfig(
          project,
          mixerConfig: _programAudioMixerConfigForExportJob(started),
        );
        doc.patchProductShellClipAudioGainCurves(
          project,
          audioGainCurvesByClipId: _clipAudioGainCurvesForExportJob(started),
        );
        doc.patchProductShellClipRetime(
          project,
          clipRetimeByClipId: _clipRetimeForExportJob(started),
        );
        final doc.ProductShellProgramAudioEvaluation evaluation;
        try {
          evaluation = await evaluator.prepareProgramAudio(
            projectDocument: project,
            includeEmbeddedAudioInProgramAudio:
                programAudioPlan.includeEmbeddedAudioInProgramAudio,
            limiterChoice: programAudioPlan.limiterChoice,
            directory: _nextProgramAudioScratchDir(dir, gen, launchSerial),
          );
        } on StudioException catch (e) {
          if (_isAbandonedRenderExecution(gen, started.id, token)) return;
          // No contributions / missing media: fail honestly for audio-only.
          // Do not invent export-only sound; do not fall back to bound media.
          lastProgramAudioEvaluation = null;
          queue.fail(started.id, '纯音频导出节目声音准备失败：${e.code}');
          status('纯音频导出节目声音准备失败：${e.code}');
          return;
        }
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        lastProgramAudioEvaluation = evaluation;
        if (evaluation.path.isEmpty || evaluation.sampleCount < 1) {
          queue.fail(started.id, '纯音频导出节目声音无有效 PCM');
          status('纯音频导出节目声音无有效 PCM');
          return;
        }
        final encoded = await doc.encodeProductShellProgramAudioOnly(
          outputPath: outputPath,
          programAudioPcmPath: evaluation.path,
          programAudioSampleCount: evaluation.sampleCount,
          programAudioPlan: programAudioPlan,
          outputSelection: started.outputSelection,
          preset: started.preset,
        );
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        queue.updateProgress(started.id, 1);
        queue.complete(started.id);
        programCompositorExportNote =
            encoded['encoderNote'] as String? ??
            'product-shell program PCM → audio-only';
        jobResults[started.id] = exchange.RenderExecutionResult(
          outputPath: outputPath,
          cacheHit: false,
          durationUs: _sequenceProgramDurationUsForJob(started),
          encoderNote: programCompositorExportNote,
        );
        status(programCompositorExportNote!);
        return;
      } catch (e) {
        if (_isAbandonedRenderExecution(gen, started.id, token)) return;
        queue.fail(started.id, '纯音频节目声音导出失败：$e');
        status('纯音频节目声音导出失败：$e');
        return;
      }
    }

    // No trim/concat tail: every product job returns earlier.
    // - non-audio-only + unbound (compositor null or nativeFrameSource null):
    //   honest refusal at the top of _executeStarted;
    // - non-audio-only + bound: S1 OfflineRenderOutlet branch (returns);
    // - audio-only: program-PCM branch (returns).
    // SmartRenderCache.query is synchronous with no callbacks and the stale
    // cache-hit block is skipped for every job that passes the top guard, so
    // nothing can await and rebind the compositor between the guard and S1.
    } finally {
      if (_activeRenderExecutionByKey[execKey] == token) {
        _activeRenderExecutionByKey.remove(execKey);
      }
    }
  }

  // --- Phase 6 creator-workflow UI state (Web-safe) ---
  final reviewStore = exchange.ReviewAnnotationStore();
  final snapshotManager = exchange.ProjectSnapshotManager();
  audio.SilenceDetectionResult? silenceResult;
  String? silenceNote;
  final Set<int> selectedWordIndexes = {};
  doc.TextBasedEditResult? textEditResult;
  String? textEditNote;
  String aspectTargetKey = '9:16';
  String? safeZoneKey;
  motion.AutoReframePlan? reframePlan;
  String? reframeNote;
  String loudnessPresetId = audio.PlatformLoudnessPreset.youtube.id;
  audio.PlatformLoudnessPlan? loudnessPlan;
  String? loudnessNote;
  String brandKitChoice = 'starter';
  String brandTemplateId = prefab.BuiltInTitleCardTemplates.centerCard.id;
  prefab.BrandKitApplyResult? brandApplyResult;
  String? brandNote;
  TimelineFiltergraphPlan? filtergraphPlan;
  String? filtergraphNote;
  String? lastSnapshotId;
  String? reviewExportPreview;
  String? snapshotDiffNote;
  String? rollbackNote;

  motion.AspectRatio get aspectTarget => switch (aspectTargetKey) {
    '1:1' => motion.AdmittedAspects.oneByOne,
    '4:5' => motion.AdmittedAspects.fourByFive,
    '16:9' => motion.AdmittedAspects.source16x9,
    _ => motion.AdmittedAspects.nineBySixteen,
  };

  motion.PlatformSafeZoneSpec? get activeSafeZone {
    if (safeZoneKey == null) return null;
    return motion.PlatformSafeZoneSpec.all.firstWhere(
      (s) => s.id.name == safeZoneKey,
      orElse: () => motion.PlatformSafeZoneSpec.youtubeShorts,
    );
  }

  audio.AudioBuffer _pcmOrFixture({bool withGaps = true}) {
    final loaded = clip == null ? null : pcm[clipId];
    if (loaded != null) return loaded;
    // Deterministic UI fixture when no clip PCM is loaded yet.
    if (!withGaps) {
      return audio.GoldenSignals.sine(
        frequencyHz: 440,
        peak: 0.2,
        sampleRate: 48000,
        seconds: 0.5,
        channels: 1,
      );
    }
    final a = audio.GoldenSignals.sine(
      frequencyHz: 440,
      peak: 0.2,
      sampleRate: 48000,
      seconds: 0.2,
      channels: 1,
    );
    final gap = audio.AudioBuffer.silence(
      sampleRate: 48000,
      frames: 24000,
      channels: 1,
    );
    final b = audio.GoldenSignals.sine(
      frequencyHz: 440,
      peak: 0.2,
      sampleRate: 48000,
      seconds: 0.2,
      channels: 1,
    );
    final frames = a.frames + gap.frames + b.frames;
    final plane = List<double>.filled(frames, 0);
    plane.setRange(0, a.frames, a.planes.first);
    plane.setRange(a.frames + gap.frames, frames, b.planes.first);
    return audio.AudioBuffer(sampleRate: 48000, planes: [plane]);
  }

  void detectSilenceCandidates() {
    try {
      final result = const audio.SilenceCandidateDetector().detect(
        _pcmOrFixture(),
      );
      silenceResult = result;
      silenceNote =
          '能量检测（${result.method}）：${result.candidates.length} 个气口/静音候选；'
          '非 ASR、不做说话人分离。';
      status(silenceNote!);
    } catch (e) {
      silenceNote = '静音检测约束：$e';
      status(silenceNote!);
    }
  }

  void applySilenceRipple() {
    final plan = silenceResult?.plan;
    if (plan == null) {
      silenceNote = '请先检测气口/静音候选';
      status(silenceNote!);
      return;
    }
    session.commitProfessional({
      ...data,
      'silenceRipplePlan': plan.toJson(),
      'silenceAnalysisMethod': silenceResult!.method,
    }, message: '已应用气口/静音波纹删除计划（可撤销）');
    silenceNote =
        '已写入可撤销波纹计划：${plan.operations.length} 步 · ${silenceResult!.method}';
  }

  void toggleWordSelection(int index) {
    if (selectedWordIndexes.contains(index)) {
      selectedWordIndexes.remove(index);
    } else {
      selectedWordIndexes.add(index);
    }
    status('已选择 ${selectedWordIndexes.length} 个词块');
  }

  void applyWordDeletes() {
    final cue = caption();
    final binding = doc.WordLevelCaptionBinding(captions: [cue]);
    final specs = [
      for (final i in selectedWordIndexes.toList()..sort())
        doc.WordDeletionSpec.index(captionId: cue.id, wordIndex: i),
    ];
    final result = const doc.TextBasedEditEngine().deleteWords(
      binding: binding,
      selection: specs,
    );
    textEditResult = result;
    if (result.status == doc.TextBasedEditStatus.degraded) {
      textEditNote =
          '字级删字降级：${result.degradeReason.code} — ${result.degradeReason.message}';
      status(textEditNote!);
      return;
    }
    if (result.status == doc.TextBasedEditStatus.noOp) {
      textEditNote = '未选择可删词，或删除为空操作';
      status(textEditNote!);
      return;
    }
    final leftover = result.captions.isEmpty
        ? ''
        : result.captions.first.words.map((w) => w.text).join();
    selectedWordIndexes.clear();
    session.commitProfessional({
      ...data,
      'clips': {
        ...Map<String, dynamic>.from(data['clips'] as Map? ?? {}),
        clipId: {
          ...config,
          'primaryText': leftover,
          'textEditHash': result.canonicalHash,
        },
      },
    }, message: '字级删字 ripple 已应用（可撤销）');
    textEditNote =
        '已删词并 ripple：${result.intervals.length} 区间 · hash=${result.canonicalHash}';
    status(textEditNote!);
  }

  String? resolveAsrMediaPath() {
    final configured = text('asrMediaPath', '');
    if (configured.isNotEmpty) return configured;
    for (final source in session.mediaSources.values) {
      if (source.uri.isNotEmpty) return source.uri;
    }
    return null;
  }

  Future<void> _localAiMutexTail = Future<void>.value();

  Future<void Function()> _acquireLocalAiMutex() async {
    final prev = _localAiMutexTail;
    final completer = Completer<void>();
    _localAiMutexTail = completer.future;
    await prev;
    var released = false;
    return () {
      if (released) return;
      released = true;
      if (!completer.isCompleted) {
        completer.complete();
      }
    };
  }

  bool _hasActiveLocalAiJob(String operation, String targetClipId) {
    for (final job in session.backgroundScheduler.snapshot().jobs) {
      if (!job.status.isActive) continue;
      if (job.metadata['operation'] == operation &&
          job.targetClipId == targetClipId) {
        return true;
      }
    }
    return false;
  }


  /// Targeted cascade input for [targetClipId] when no upstream processed
  /// artifact exists: the target clip's own configured path, then its own
  /// media URI. Never falls back to another clip or the first media-bin entry.
  String? _cascadeTargetOwnMediaPath(String targetClipId, {required bool video}) {
    final cfg = _previewClipConfig(targetClipId);
    if (video) {
      final v = cfg['visionMediaPath'];
      if (v is String && v.trim().isNotEmpty) return v;
    }
    final a = cfg['asrMediaPath'];
    if (a is String && a.trim().isNotEmpty) return a;
    for (final c in session.clips) {
      if (c.id != targetClipId || c.assetId == null) continue;
      for (final m in session.media) {
        if (m.source.assetId == c.assetId && m.source.uri.isNotEmpty) {
          return m.source.uri;
        }
      }
    }
    return null;
  }

  Map<String, dynamic> _previewClipConfig(String targetClipId) {
    final clips = session.professionalPanelPreview['clips'];
    if (clips is Map) {
      final raw = clips[targetClipId];
      if (raw is Map) {
        return Map<String, dynamic>.from(raw);
      }
    }
    return const <String, dynamic>{};
  }

  String? _resolveMediaEntryIdForPath(String? path) {
    if (path == null || path.isEmpty) return null;
    for (final m in session.media) {
      if (m.source.uri == path || m.proxies.any((p) => p.uri == path)) {
        return m.id;
      }
    }
    return null;
  }

  MediaBinEntry? _findMediaEntryById(String? mediaId) {
    if (mediaId == null || mediaId.isEmpty) return null;
    for (final m in session.media) {
      if (m.id == mediaId || m.source.assetId == mediaId) {
        return m;
      }
    }
    return null;
  }

  Map<String, Object?> _mediaEntrySourceIdentity(MediaBinEntry entry) =>
      <String, Object?>{
        'id': entry.id,
        'type': entry.type.name,
        'offline': entry.offline,
        'sourceHash': entry.source.sourceHash,
        'sourceUri': entry.source.uri,
        'sourceDurationUs': entry.source.durationUs,
        'sampleRate': entry.source.sampleRate,
        'channels': entry.source.channels,
      };

  String? _effectiveConfiguredMediaPath(
    Map<String, dynamic> cfg,
    List<String> configuredMediaPathKeys,
    String? resolvedInputPath,
  ) {
    for (final key in configuredMediaPathKeys) {
      final raw = cfg[key]?.toString().trim();
      if (raw != null && raw.isNotEmpty) {
        return raw;
      }
    }
    final fallback = resolvedInputPath?.trim();
    return (fallback != null && fallback.isNotEmpty) ? fallback : null;
  }

  String _clipSourceMediaFingerprint(
    String targetClipId, {
    required String? resolvedInputPath,
    required String? resolvedInputMediaId,
    List<String> configuredMediaPathKeys = const [],
  }) {
    WorkbenchClip? target;
    for (final c in session.clips) {
      if (c.id == targetClipId) {
        target = c;
        break;
      }
    }
    if (target == null) {
      return 'missing';
    }
    final clipMedia = _findMediaEntryById(target.assetId);
    final inputMedia = _findMediaEntryById(resolvedInputMediaId);
    final cfg = _previewClipConfig(targetClipId);
    return jsonEncode(<String, Object?>{
      'assetId': target.assetId,
      'sourceInUs': target.sourceInUs,
      'durationUs': target.durationUs,
      'rate': target.rate,
      'resolvedInputPath': resolvedInputPath,
      'resolvedInputMediaId': resolvedInputMediaId,
      'effectiveInputPath': _effectiveConfiguredMediaPath(
        cfg,
        configuredMediaPathKeys,
        resolvedInputPath,
      ),
      if (clipMedia != null) 'clipMedia': _mediaEntrySourceIdentity(clipMedia),
      if (inputMedia != null)
        'inputMedia': _mediaEntrySourceIdentity(inputMedia),
    });
  }

  String _asrOwnFingerprint(String targetClipId) {
    final cfg = _previewClipConfig(targetClipId);
    return jsonEncode({
      'primaryText': cfg['primaryText'],
      'manualPrimaryEdited': cfg['manualPrimaryEdited'],
      'asrWords': cfg['asrWords'],
      'asrLanguage': cfg['asrLanguage'],
      'asrModel': cfg['asrModel'],
    });
  }

  String _visionOwnFingerprint(String targetClipId) {
    final cfg = _previewClipConfig(targetClipId);
    final keys = cfg.keys
        .where((k) => k.startsWith('vision') || k == 'reframePlan')
        .toList()
      ..sort();
    return jsonEncode({for (final k in keys) k: cfg[k]});
  }

  String _mattingOwnFingerprint(String targetClipId) {
    final cfg = _previewClipConfig(targetClipId);
    final keys = cfg.keys.where((k) => k.startsWith('matting')).toList()
      ..sort();
    return jsonEncode({
      'controllerMattingBackgroundMode': mattingBackgroundMode,
      for (final k in keys) k: cfg[k],
    });
  }

  String _voiceEnhanceOwnFingerprint(String targetClipId) {
    final cfg = _previewClipConfig(targetClipId);
    final keys = cfg.keys.where((k) => k.startsWith('voiceEnhance')).toList()
      ..sort();
    return jsonEncode({
      'controllerVoiceEnhancePresetId': voiceEnhancePresetId,
      for (final k in keys) k: cfg[k],
    });
  }

  String _sceneCutOwnFingerprint(String targetClipId) {
    WorkbenchClip? target;
    for (final c in session.clips) {
      if (c.id == targetClipId) {
        target = c;
        break;
      }
    }
    if (target == null) return 'missing';
    return jsonEncode({
      'assetId': target.assetId,
      'sourceInUs': target.sourceInUs,
      'durationUs': target.durationUs,
    });
  }

  String _currentCaptionSourceText(String targetClipId) {
    final cfg = _previewClipConfig(targetClipId);
    final primaryRaw = '${cfg['primaryText'] ?? ''}'.trim();
    if (primaryRaw.isNotEmpty) return primaryRaw;
    return caption().text.trim();
  }

  Future<void> _runScheduledLocalAi<T>({
    required BackgroundTaskKind kind,
    required String operation,
    required String titleZh,
    required String startClipId,
    required String? startDraftId,
    required int startGeneration,
    required String Function() captureBaseline,
    required Future<T> Function() runRunner,
    required bool Function(T result) isSuccess,
    required void Function(
      T result,
      String baseline,
      bool Function() isCanceledOrStale,
    )
    handleWriteback,
    required void Function(T failedResult) onFailedResult,
    required void Function() onCanceled,
    String Function()? captureSourceBaseline,
    void Function()? onSourceStale,
    Set<String> dependsOn = const {},
    Map<String, String> extraMetadata = const {},
    bool Function()? isCascadeStale,
    void Function(T result, String? jobId)? onCascadeCommitted,
    bool Function()? canCommit,
    void Function(bool accepted)? onWritebackOutcome,
  }) async {
    session.ensureBackgroundSchedulerReady();
    final coordinator = session.professional.backgroundCoordinator;
    final scheduler = session.backgroundScheduler;
    final nowUtc = session.backgroundSchedulerClock().toUtc();
    final entrySourceBaseline = captureSourceBaseline?.call();
    String? jobId;

    bool isCanceledOrStale() => isBackgroundJobCanceledOrStale(
      session,
      jobId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
    );

    void cancelIfActive() {
      final id = jobId;
      if (id == null) return;
      final job = scheduler.job(id);
      if (job != null && job.status.isActive) {
        coordinator.cancel(id);
      }
    }

    Future<void>? inFlightExecution;
    BackgroundTaskCancellationToken? latestToken;
    var runnerLaunched = false;
    Object? inFlightError;
    StackTrace? inFlightStackTrace;
    var inFlightCanceled = false;
    var writebackHandled = false;

    Future<void> launchExecution() {
      late final Future<void> ownExecution;
      ownExecution = () async {
        final release = await _acquireLocalAiMutex();
        try {
          final token = latestToken;
          if (isTrueBackgroundTaskCancelReason(token?.reason) ||
              isCanceledOrStale()) {
            inFlightCanceled = true;
            cancelIfActive();
            if (identical(inFlightExecution, ownExecution)) {
              inFlightExecution = null;
            }
            return;
          }
          if (canCommit != null && !canCommit()) {
            if (!writebackHandled) {
              writebackHandled = true;
              onWritebackOutcome?.call(false);
            }
            return;
          }
          if (token != null &&
              token.isCanceled &&
              !isTrueBackgroundTaskCancelReason(token.reason)) {
            if (identical(inFlightExecution, ownExecution)) {
              inFlightExecution = null;
            }
            return;
          }
          runnerLaunched = true;
          if (captureSourceBaseline != null &&
              captureSourceBaseline() != entrySourceBaseline) {
            if (!writebackHandled) {
              writebackHandled = true;
              onSourceStale?.call();
            }
            return;
          }
          final baseline = captureBaseline();
          final result = await runRunner();
          if (!isSuccess(result)) {
            throw _LocalAiRunnerFailedException(result as Object);
          }
          if (!writebackHandled) {
            writebackHandled = true;
            if ((captureSourceBaseline != null &&
                    captureSourceBaseline() != entrySourceBaseline) ||
                (isCascadeStale?.call() ?? false)) {
              onSourceStale?.call();
            } else if (canCommit != null && !canCommit()) {
              onWritebackOutcome?.call(false);
            } else {
              handleWriteback(result, baseline, () {
                final latest = latestToken;
                return isTrueBackgroundTaskCancelReason(latest?.reason) ||
                    isCanceledOrStale() ||
                    (isCascadeStale?.call() ?? false);
              });
              if (!(isCascadeStale?.call() ?? false)) {
                onCascadeCommitted?.call(result, jobId);
              }
            }
          }
        } on ScheduledTaskCanceledException {
          inFlightCanceled = true;
        } catch (error, stackTrace) {
          inFlightError = error;
          inFlightStackTrace = stackTrace;
        } finally {
          release();
        }
      }();
      inFlightExecution = ownExecution;
      return ownExecution;
    }

    try {
      await coordinator.runScheduled<void>(
        BackgroundMediaJobRequest(
          fingerprint:
              'local-ai:$operation:$startClipId:${nowUtc.microsecondsSinceEpoch}',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: kind,
          targetClipId: startClipId,
          writeLocks: const {'professional:ai-write'},
          estimatedBytes: 1024 * 1024,
          userInitiated: true,
          createdAt: nowUtc,
          dependsOn: dependsOn.toList(growable: false),
          metadata: {
            'operation': operation,
            'titleZh': titleZh,
            ...extraMetadata,
          },
        ),
        (context) async {
          jobId = context.job.jobId;
          latestToken = context.cancellationToken;
          while (true) {
            if (isTrueBackgroundTaskCancelReason(
                  context.cancellationToken.reason,
                ) ||
                isCanceledOrStale()) {
              cancelIfActive();
              throw ScheduledTaskCanceledException(
                context.job.jobId,
                'LOCAL_AI_CANCELED',
              );
            }
            final current = inFlightExecution ?? launchExecution();
            try {
              await current;
            } catch (_) {
              // Errors are captured on inFlightError and rethrown below.
            }
            if (inFlightError != null) {
              Error.throwWithStackTrace(
                inFlightError!,
                inFlightStackTrace ?? StackTrace.current,
              );
            }
            if (isTrueBackgroundTaskCancelReason(
                  context.cancellationToken.reason,
                ) ||
                isCanceledOrStale() ||
                inFlightCanceled) {
              cancelIfActive();
              throw ScheduledTaskCanceledException(
                context.job.jobId,
                'LOCAL_AI_CANCELED',
              );
            }
            if (runnerLaunched) {
              return;
            }
            if (context.cancellationToken.isCanceled) {
              return;
            }
            if (identical(inFlightExecution, current)) {
              inFlightExecution = null;
            }
          }
        },
        supportsCooperativePause: true,
        retryOnFailure: false,
        onJobEnqueued: (id) {
          jobId = id;
        },
      );
    } on _LocalAiRunnerFailedException catch (e) {
      onFailedResult(e.result as T);
    } on ScheduledTaskCanceledException {
      onCanceled();
    }
  }

  Future<void> runLocalWhisperAsr({String? mediaPath, String? targetClipId}) async {
    if (!asrTranscriber.supportsLocalInference) {
      asrNote = asrTranscriber.capabilityNote;
      status(asrNote!);
      return;
    }
    final path =
        mediaPath ??
        effectDependencyCascade.resolveUpstreamInputPath(
          targetClipId ?? clipId,
          BackgroundTaskKind.localAsr,
        ) ??
      (targetClipId != null
            ? _cascadeTargetOwnMediaPath(targetClipId, video: false)
            : resolveAsrMediaPath());
    if (path == null || path.isEmpty) {
      asrNote = '请先导入本地音视频，或设置 asrMediaPath';
      status(asrNote!);
      return;
    }
    final resolvedInputMediaId = _resolveMediaEntryIdForPath(path);
    final targeted = targetClipId != null;
    final startClipId = targetClipId ?? clipId;
    var writebackAccepted = false;
    bool showsInInspector() => !targeted || clipId == startClipId;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    if (_hasActiveLocalAiJob('local_whisper_asr', startClipId)) {
      asrNote = '本地 Whisper 识别已在后台任务中，请等待或在任务中心取消';
      status(asrNote!);
      return;
    }
    final cascadeToken = effectDependencyCascade.captureRunToken(
      startClipId,
      EffectDependencyStage.localAsr,
    );
    final cascadeDep = effectDependencyCascade.jobDependencyInfoFor(
      startClipId,
      BackgroundTaskKind.localAsr,
      completedOnly: targeted,
    );
    asrNote = '本地 Whisper 识别中…';
    status(asrNote!);
    await _runScheduledLocalAi<AsrTranscriptionResult>(
      kind: BackgroundTaskKind.localAsr,
      dependsOn: cascadeDep.dependsOn,
      extraMetadata: cascadeDep.metadata,
      isCascadeStale: () => targeted
          ? !effectDependencyCascade.isTargetedRunCurrent(
              startClipId,
              EffectDependencyStage.localAsr,
              cascadeToken,
            )
          : !effectDependencyCascade.isRunTokenCurrent(
              startClipId,
              EffectDependencyStage.localAsr,
              cascadeToken,
            ),
      canCommit: targeted
          ? () => effectDependencyCascade.isCascadeCommitAllowed(startClipId)
          : null,
      onCascadeCommitted: (result, committedJobId) {
        if (targeted && !writebackAccepted) return;
        effectDependencyCascade.registerAiCompletion(
          clipId: startClipId,
          kind: BackgroundTaskKind.localAsr,
          token: cascadeToken,
          jobId: committedJobId,
        );
      },
      operation: 'local_whisper_asr',
      titleZh: '本地 Whisper 识别',
      startClipId: startClipId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
      captureBaseline: () => _asrOwnFingerprint(startClipId),
      captureSourceBaseline: () => _clipSourceMediaFingerprint(
        startClipId,
        resolvedInputPath: path,
        resolvedInputMediaId: resolvedInputMediaId,
        configuredMediaPathKeys:
            (mediaPath != null && mediaPath.isNotEmpty)
            ? const []
            : const ['asrMediaPath'],
      ),
      onSourceStale: () {
        asrNote = '源媒体或片段区间已变更，本地 Whisper 结果已丢弃';
        status(asrNote!);
      },
      runRunner: () => asrTranscriber.transcribe(
        AsrTranscriptionRequest(mediaPath: path, captionId: 'asr-primary'),
      ),
      isSuccess: (result) => result.isOk,
      onFailedResult: (result) {
        if (showsInInspector()) asrResult = result;
        asrNote =
            '本地 Whisper 失败：${result.errorCode ?? "ASR_FAILED"} — ${result.errorMessage ?? result.capabilityNote ?? ""}（保留均分时间戳）';
        status(asrNote!);
      },
      onCanceled: () {
        asrNote = (session.boundDraftId != startDraftId ||
                session.projectGeneration != startGeneration)
            ? '工程已切换，本地 Whisper 结果已丢弃'
            : '本地 Whisper 识别已取消';
        status(asrNote!);
      },
      handleWriteback: (result, baseline, isCanceledOrStale) {
        if (showsInInspector()) asrResult = result;
        if (isCanceledOrStale()) return;
        if (session.boundDraftId != startDraftId ||
            session.projectGeneration != startGeneration) {
          asrNote = '工程已切换，本地 Whisper 结果已丢弃';
          status(asrNote!);
          return;
        }
        if (!session.clips.any((c) => c.id == startClipId)) {
          asrNote = '时间线无目标片段，结果未写入';
          status(asrNote!);
          return;
        }
        if (!targeted && clipId != startClipId) {
          asrNote = '已切换目标片段，本地 Whisper 结果已丢弃';
          status(asrNote!);
          return;
        }
        if (_asrOwnFingerprint(startClipId) != baseline) {
          asrNote = '字幕字段在运行期间已变更，本地 Whisper 结果已丢弃';
          status(asrNote!);
          return;
        }
        final latestConfig = _previewClipConfig(startClipId);
        final binding = toWordLevelCaptionBinding(
          result,
          captionId: 'asr-primary',
        );
        final joined = binding.captions.first.words
            .map((w) => w.text)
            .join(' ');
        final incomingWords = <Map<String, dynamic>>[
          for (final w in result.words)
            <String, dynamic>{
              'text': w.text,
              'startMs': w.startMs,
              'endMs': w.endMs,
              'confidence': w.confidence,
              'manualEdited': false,
            },
        ];
        final rawExisting = latestConfig['asrWords'];
        final existingWords = <Map<String, dynamic>>[
          if (rawExisting is List)
            for (final item in rawExisting)
              if (item is Map) Map<String, dynamic>.from(item),
        ];
        final hasManualWords = existingWords.any(
          (w) => w['manualEdited'] == true,
        );
        List<Map<String, dynamic>> nextWords;
        var preservedManualWords = 0;
        var wordConflictPending = false;
        if (!hasManualWords) {
          nextWords = incomingWords;
          pendingAsrWords = null;
          pendingAsrWordsClipId = null;
        } else {
          var allAligned = true;
          for (var i = 0; i < existingWords.length; i++) {
            if (existingWords[i]['manualEdited'] != true) continue;
            if (i >= incomingWords.length ||
                _normalizeWordToken(incomingWords[i]['text']) !=
                    _normalizeWordToken(existingWords[i]['text'])) {
              allAligned = false;
              break;
            }
          }
          if (allAligned) {
            nextWords = <Map<String, dynamic>>[];
            for (var i = 0; i < incomingWords.length; i++) {
              final incoming = incomingWords[i];
              if (i < existingWords.length &&
                  existingWords[i]['manualEdited'] == true &&
                  _normalizeWordToken(incoming['text']) ==
                      _normalizeWordToken(existingWords[i]['text'])) {
                nextWords.add(<String, dynamic>{
                  ...incoming,
                  'startMs':
                      (existingWords[i]['startMs'] as num?)?.round() ??
                      incoming['startMs'],
                  'endMs':
                      (existingWords[i]['endMs'] as num?)?.round() ??
                      incoming['endMs'],
                  'manualEdited': true,
                });
                preservedManualWords++;
              } else {
                nextWords.add(incoming);
              }
            }
            pendingAsrWords = null;
            pendingAsrWordsClipId = null;
          } else {
            nextWords = existingWords;
            pendingAsrWords = incomingWords;
            pendingAsrWordsClipId = startClipId;
            wordConflictPending = true;
          }
        }
        final keepManualPrimary = latestConfig['manualPrimaryEdited'] == true;
        final currentPrimary = '${latestConfig['primaryText'] ?? ''}';
        final String nextPrimary;
        if (keepManualPrimary) {
          nextPrimary = currentPrimary;
          if (joined != currentPrimary) {
            pendingAsrPrimaryText = joined;
            pendingAsrPrimaryClipId = startClipId;
          } else {
            pendingAsrPrimaryText = null;
            pendingAsrPrimaryClipId = null;
          }
        } else {
          nextPrimary = joined;
          pendingAsrPrimaryText = null;
          pendingAsrPrimaryClipId = null;
        }
        final preview = session.professionalPanelPreview;
        session.commitProfessional({
          ...preview,
          'clips': {
            ...Map<String, dynamic>.from(preview['clips'] as Map? ?? {}),
            startClipId: {
              ...latestConfig,
              'primaryText': nextPrimary,
              'manualPrimaryEdited': keepManualPrimary,
              'asrLanguage': result.language ?? 'en',
              'asrMediaPath': path,
              'asrModel': result.model,
              'asrWords': nextWords,
            },
          },
        }, message: '本地 Whisper 词级字幕已写入（可撤销）');
        writebackAccepted = true;
        if (showsInInspector()) selectedWordIndexes.clear();
        final notes = <String>[
          'Whisper ${result.model} · ${result.words.length} 词 · ${result.elapsedMs}ms · 非云端 API',
          if (preservedManualWords > 0) '已保留 $preservedManualWords 个人工修订词条',
          if (wordConflictPending) '存在人工修订词条待页内确认',
          if (keepManualPrimary) '已保留人工主字幕文字',
        ];
        asrNote = notes.join(' · ');
        status(asrNote!);
      },
    );
  }

  void setAspectTarget(String key) {
    aspectTargetKey = key;
    planAutoReframe();
  }

  void setSafeZone(String? key) {
    safeZoneKey = key;
    status(key == null ? '已关闭平台安全区叠层' : '安全区：$key（几何预留，非官方认证）');
  }

  void planAutoReframe() {
    try {
      final plan = const motion.AutoReframePlanner().plan(
        targetAspect: aspectTarget,
        times: const [0, 0.5, 1.0],
      );
      reframePlan = plan;
      reframeNote =
          '重构图 $aspectTargetKey · driver=${plan.metadata.driver.name} · '
          'honesty=${plan.metadata.honesty} · performsModelInference='
          '${plan.metadata.performsModelInference}';
      status(reframeNote!);
    } catch (e) {
      reframeNote = '重构图约束：$e';
      status(reframeNote!);
    }
  }

  String? resolveVisionMediaPath() {
    final configured = text('visionMediaPath', '');
    if (configured.isNotEmpty) return configured;
    return resolveAsrMediaPath();
  }

  Future<void> runLocalVisionTrack({String? mediaPath, String? targetClipId}) async {
    if (!visionTracker.isAvailable) {
      visionNote = visionTracker.availabilityNote;
      status(visionNote!);
      return;
    }
    final path =
        mediaPath ??
        effectDependencyCascade.resolveUpstreamInputPath(
          targetClipId ?? clipId,
          BackgroundTaskKind.aiMaskTracking,
        ) ??
      (targetClipId != null
            ? _cascadeTargetOwnMediaPath(targetClipId, video: true)
            : resolveVisionMediaPath());
    if (path == null || path.isEmpty) {
      visionNote = '请先导入本地视频，或设置 visionMediaPath / asrMediaPath';
      status(visionNote!);
      return;
    }
    final resolvedInputMediaId = _resolveMediaEntryIdForPath(path);
    final targeted = targetClipId != null;
    final startClipId = targetClipId ?? clipId;
    var writebackAccepted = false;
    bool showsInInspector() => !targeted || clipId == startClipId;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    final startAspectTarget = aspectTarget;
    if (_hasActiveLocalAiJob('vision_track', startClipId)) {
      visionNote = '视觉主体追踪已在后台任务中，请等待或在任务中心取消';
      status(visionNote!);
      return;
    }
    visionNote = '本地视觉主体追踪中…';
    status(visionNote!);
    final cascadeToken = effectDependencyCascade.captureRunToken(
      startClipId,
      EffectDependencyStage.aiMaskTracking,
    );
    final cascadeDep = effectDependencyCascade.jobDependencyInfoFor(
      startClipId,
      BackgroundTaskKind.aiMaskTracking,
      completedOnly: targeted,
    );
    await _runScheduledLocalAi<motion.VisionTrackResult>(
      kind: BackgroundTaskKind.aiMaskTracking,
      dependsOn: cascadeDep.dependsOn,
      extraMetadata: cascadeDep.metadata,
      isCascadeStale: () => targeted
          ? !effectDependencyCascade.isTargetedRunCurrent(
              startClipId,
              EffectDependencyStage.aiMaskTracking,
              cascadeToken,
            )
          : !effectDependencyCascade.isRunTokenCurrent(
              startClipId,
              EffectDependencyStage.aiMaskTracking,
              cascadeToken,
            ),
      canCommit: targeted
          ? () => effectDependencyCascade.isCascadeCommitAllowed(startClipId)
          : null,
      onCascadeCommitted: (result, committedJobId) {
        if (targeted && !writebackAccepted) return;
        effectDependencyCascade.registerAiCompletion(
          clipId: startClipId,
          kind: BackgroundTaskKind.aiMaskTracking,
          token: cascadeToken,
          jobId: committedJobId,
        );
      },
      operation: 'vision_track',
      titleZh: '视觉主体追踪',
      startClipId: startClipId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
      captureBaseline: () => _visionOwnFingerprint(startClipId),
      captureSourceBaseline: () => _clipSourceMediaFingerprint(
        startClipId,
        resolvedInputPath: path,
        resolvedInputMediaId: resolvedInputMediaId,
        configuredMediaPathKeys:
            (mediaPath != null && mediaPath.isNotEmpty)
            ? const []
            : const ['visionMediaPath', 'asrMediaPath'],
      ),
      onSourceStale: () {
        visionNote = '源媒体或片段区间已变更，视觉主体追踪结果已丢弃';
        status(visionNote!);
      },
      runRunner: () => visionTracker.track(
        motion.VisionTrackRequest(mediaRef: path),
      ),
      isSuccess: (result) => result.available,
      onFailedResult: (result) {
        if (showsInInspector()) visionResult = result;
        visionNote =
            '本地视觉追踪不可用：${result.unavailableReasonCode ?? "unavailable"} — ${result.honesty}';
        status(visionNote!);
      },
      onCanceled: () {
        visionNote = (session.boundDraftId != startDraftId ||
                session.projectGeneration != startGeneration)
            ? '工程已切换，视觉主体追踪结果已丢弃'
            : '视觉主体追踪已取消';
        status(visionNote!);
      },
      handleWriteback: (result, baseline, isCanceledOrStale) {
        if (showsInInspector()) visionResult = result;
        if (isCanceledOrStale()) return;
        if (session.boundDraftId != startDraftId ||
            session.projectGeneration != startGeneration) {
          visionNote = '工程已切换，视觉主体追踪结果已丢弃';
          status(visionNote!);
          return;
        }
        if (!session.clips.any((c) => c.id == startClipId)) {
          visionNote = '时间线无目标片段，结果未写入';
          status(visionNote!);
          return;
        }
        if (!targeted && clipId != startClipId) {
          visionNote = '已切换目标片段，视觉主体追踪结果已丢弃';
          status(visionNote!);
          return;
        }
        if (_visionOwnFingerprint(startClipId) != baseline) {
          visionNote = '视觉追踪字段在运行期间已变更，结果已丢弃';
          status(visionNote!);
          return;
        }
        try {
          final plan = const motion.AutoReframePlanner().planFromVisionTrack(
            targetAspect: startAspectTarget,
            vision: result,
          );
          if (showsInInspector()) reframePlan = plan;
          visionNote =
              '视觉追踪 ${result.runnerId} · model=${result.modelId} · '
              'frames=${result.usableFrameCount} · '
              'performsModelInference=${plan.metadata.performsModelInference} · '
              'driver=${plan.metadata.driver.name}';
          reframeNote = visionNote;
          final latestConfig = _previewClipConfig(startClipId);
          final preview = session.professionalPanelPreview;
          session.commitProfessional({
            ...preview,
            'clips': {
              ...Map<String, dynamic>.from(preview['clips'] as Map? ?? {}),
              startClipId: {
                ...latestConfig,
                'visionMediaPath': path,
                'visionRunnerId': result.runnerId,
                'visionModelId': result.modelId,
                'visionBackend': result.backend,
                'visionPerformsModelInference': result.performsModelInference,
                'visionUsableFrames': result.usableFrameCount,
                'reframePlan': plan.toJson(),
              },
            },
          }, message: '本地视觉主体追踪已驱动 AutoReframe（可撤销）');
        writebackAccepted = true;
          status(visionNote!);
        } catch (e) {
          visionNote = '视觉追踪结果无法驱动重构图：$e';
          status(visionNote!);
        }
      },
    );
  }

  Future<void> runLocalPortraitMatte({String? mediaPath, String? targetClipId}) async {
    if (!portraitMatter.isAvailable) {
      mattingNote = portraitMatter.availabilityNote;
      status(mattingNote!);
      return;
    }
    final path =
        mediaPath ??
        effectDependencyCascade.resolveUpstreamInputPath(
          targetClipId ?? clipId,
          BackgroundTaskKind.aiCutout,
        ) ??
      (targetClipId != null
            ? _cascadeTargetOwnMediaPath(targetClipId, video: true)
            : resolveVisionMediaPath() ??
        resolveAsrMediaPath());
    if (path == null || path.isEmpty) {
      mattingNote = '请先导入本地视频，或设置 visionMediaPath / asrMediaPath';
      status(mattingNote!);
      return;
    }
    final resolvedInputMediaId = _resolveMediaEntryIdForPath(path);
    final targeted = targetClipId != null;
    final startClipId = targetClipId ?? clipId;
    var writebackAccepted = false;
    bool showsInInspector() => !targeted || clipId == startClipId;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    final startMattingBackgroundMode = mattingBackgroundMode;
    final customImgRaw =
        '${_previewClipConfig(startClipId)['mattingCustomImageRef'] ?? ''}';
    final customImageRef = customImgRaw.isNotEmpty
        ? customImgRaw
        : 'studio://placeholder-bg';
    if (_hasActiveLocalAiJob('portrait_matte', startClipId)) {
      mattingNote = '人像抠像已在后台任务中，请等待或在任务中心取消';
      status(mattingNote!);
      return;
    }
    final background = switch (startMattingBackgroundMode) {
      'gaussianBlur' => motion.BackgroundReplacementSpec.gaussianBlur(
        blurRadius: 21,
      ),
      'customImage' => motion.BackgroundReplacementSpec.customImage(
        imageRef: customImageRef,
      ),
      _ => motion.BackgroundReplacementSpec.solidColor('#00FF00'),
    };
    mattingNote = '本地人像抠像中…';
    status(mattingNote!);
    final cascadeToken = effectDependencyCascade.captureRunToken(
      startClipId,
      EffectDependencyStage.aiCutout,
    );
    final cascadeDep = effectDependencyCascade.jobDependencyInfoFor(
      startClipId,
      BackgroundTaskKind.aiCutout,
      completedOnly: targeted,
    );
    await _runScheduledLocalAi<motion.PortraitMatteResult>(
      kind: BackgroundTaskKind.aiCutout,
      dependsOn: cascadeDep.dependsOn,
      extraMetadata: cascadeDep.metadata,
      isCascadeStale: () => targeted
          ? !effectDependencyCascade.isTargetedRunCurrent(
              startClipId,
              EffectDependencyStage.aiCutout,
              cascadeToken,
            )
          : !effectDependencyCascade.isRunTokenCurrent(
              startClipId,
              EffectDependencyStage.aiCutout,
              cascadeToken,
            ),
      canCommit: targeted
          ? () => effectDependencyCascade.isCascadeCommitAllowed(startClipId)
          : null,
      onCascadeCommitted: (result, committedJobId) {
        if (targeted && !writebackAccepted) return;
        effectDependencyCascade.registerAiCompletion(
          clipId: startClipId,
          kind: BackgroundTaskKind.aiCutout,
          token: cascadeToken,
          artifactPath: result.outputRef.isEmpty ? null : result.outputRef,
          jobId: committedJobId,
        );
      },
      operation: 'portrait_matte',
      titleZh: '人像抠像',
      startClipId: startClipId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
      captureBaseline: () => _mattingOwnFingerprint(startClipId),
      captureSourceBaseline: () => _clipSourceMediaFingerprint(
        startClipId,
        resolvedInputPath: path,
        resolvedInputMediaId: resolvedInputMediaId,
        configuredMediaPathKeys:
            (mediaPath != null && mediaPath.isNotEmpty)
            ? const []
            : const ['visionMediaPath', 'asrMediaPath'],
      ),
      onSourceStale: () {
        mattingNote = '源媒体或片段区间已变更，人像抠像结果已丢弃';
        status(mattingNote!);
      },
      runRunner: () => portraitMatter.matte(
        motion.PortraitMatteRequest(mediaRef: path, background: background),
      ),
      isSuccess: (result) => result.available,
      onFailedResult: (result) {
        if (showsInInspector()) mattingResult = result;
        mattingNote =
            '本地人像抠像不可用：${result.reasonCode ?? "unavailable"} — ${result.message}';
        status(mattingNote!);
      },
      onCanceled: () {
        mattingNote = (session.boundDraftId != startDraftId ||
                session.projectGeneration != startGeneration)
            ? '工程已切换，人像抠像结果已丢弃'
            : '人像抠像已取消';
        status(mattingNote!);
      },
      handleWriteback: (result, baseline, isCanceledOrStale) {
        if (showsInInspector()) mattingResult = result;
        if (isCanceledOrStale()) return;
        if (session.boundDraftId != startDraftId ||
            session.projectGeneration != startGeneration) {
          mattingNote = '工程已切换，人像抠像结果已丢弃';
          status(mattingNote!);
          return;
        }
        if (!session.clips.any((c) => c.id == startClipId)) {
          mattingNote = '时间线无目标片段，结果未写入';
          status(mattingNote!);
          return;
        }
        if (!targeted && clipId != startClipId) {
          mattingNote = '已切换目标片段，人像抠像结果已丢弃';
          status(mattingNote!);
          return;
        }
        if (_mattingOwnFingerprint(startClipId) != baseline) {
          mattingNote = '人像抠像参数在运行期间已变更，结果已丢弃';
          status(mattingNote!);
          return;
        }
        mattingNote =
            '人像抠像 ${result.runnerId} · model=${result.modelId} · '
            'frames=${result.frameCount} · meanFG=${result.meanForegroundRatio.toStringAsFixed(4)} · '
            'performsModelInference=${result.performsModelInference} · mode=${result.backgroundReplacement.mode.name}';
        final latestConfig = _previewClipConfig(startClipId);
        final preview = session.professionalPanelPreview;
        session.commitProfessional({
          ...preview,
          'clips': {
            ...Map<String, dynamic>.from(preview['clips'] as Map? ?? {}),
            startClipId: {
              ...latestConfig,
              'mattingMediaPath': path,
              'mattingModelId': result.modelId,
              'mattingRunnerId': result.runnerId,
              'mattingPerformsModelInference': result.performsModelInference,
              'mattingBackgroundMode': result.backgroundReplacement.mode.name,
              'mattingMeanForegroundRatio': result.meanForegroundRatio,
            },
          },
        }, message: '本地人像抠像与背景替换已写入（可撤销）');
        writebackAccepted = true;
        status(mattingNote!);
      },
    );
  }

  void setMattingBackgroundMode(String mode) {
    mattingBackgroundMode = mode;
    effectDependencyCascade.notifyAiParameterChanged(clipId);
    status('抠像背景模式：$mode');
  }

  void setVoiceEnhancePreset(String id) {
    voiceEnhancePresetId = id;
    effectDependencyCascade.notifyAiParameterChanged(clipId);
    status('语音降噪预设：$id');
  }

  Future<void> runLocalVoiceEnhance({String? mediaPath, String? targetClipId}) async {
    if (!voiceEnhancer.isAvailable) {
      voiceEnhanceNote = voiceEnhancer.capabilityNote;
      status(voiceEnhanceNote!);
      return;
    }
    final path =
        mediaPath ??
        effectDependencyCascade.resolveUpstreamInputPath(
          targetClipId ?? clipId,
          BackgroundTaskKind.aiDenoise,
        ) ??
      (targetClipId != null
            ? _cascadeTargetOwnMediaPath(targetClipId, video: false)
            : resolveAsrMediaPath());
    if (path == null || path.isEmpty) {
      voiceEnhanceNote = '请先导入本地音视频，或设置 asrMediaPath';
      status(voiceEnhanceNote!);
      return;
    }
    final resolvedInputMediaId = _resolveMediaEntryIdForPath(path);
    final targeted = targetClipId != null;
    final startClipId = targetClipId ?? clipId;
    var writebackAccepted = false;
    bool showsInInspector() => !targeted || clipId == startClipId;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    final startVoiceEnhancePresetId = voiceEnhancePresetId;
    if (_hasActiveLocalAiJob('voice_enhance', startClipId)) {
      voiceEnhanceNote = '语音降噪已在后台任务中，请等待或在任务中心取消';
      status(voiceEnhanceNote!);
      return;
    }
    final preset =
        audio.VoiceEnhancePreset.tryParse(startVoiceEnhancePresetId) ??
        audio.VoiceEnhancePreset.podcast;
    voiceEnhanceNote = '本地语音降噪中…';
    status(voiceEnhanceNote!);
    final cascadeToken = effectDependencyCascade.captureRunToken(
      startClipId,
      EffectDependencyStage.aiDenoise,
    );
    final cascadeDep = effectDependencyCascade.jobDependencyInfoFor(
      startClipId,
      BackgroundTaskKind.aiDenoise,
      completedOnly: targeted,
    );
    await _runScheduledLocalAi<audio.VoiceEnhanceResult>(
      kind: BackgroundTaskKind.aiDenoise,
      dependsOn: cascadeDep.dependsOn,
      extraMetadata: cascadeDep.metadata,
      isCascadeStale: () => targeted
          ? !effectDependencyCascade.isTargetedRunCurrent(
              startClipId,
              EffectDependencyStage.aiDenoise,
              cascadeToken,
            )
          : !effectDependencyCascade.isRunTokenCurrent(
              startClipId,
              EffectDependencyStage.aiDenoise,
              cascadeToken,
            ),
      canCommit: targeted
          ? () => effectDependencyCascade.isCascadeCommitAllowed(startClipId)
          : null,
      onCascadeCommitted: (result, committedJobId) {
        if (targeted && !writebackAccepted) return;
        effectDependencyCascade.registerAiCompletion(
          clipId: startClipId,
          kind: BackgroundTaskKind.aiDenoise,
          token: cascadeToken,
          artifactPath: result.outputPath.isEmpty ? null : result.outputPath,
          jobId: committedJobId,
        );
      },
      operation: 'voice_enhance',
      titleZh: '语音降噪',
      startClipId: startClipId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
      captureBaseline: () => _voiceEnhanceOwnFingerprint(startClipId),
      captureSourceBaseline: () => _clipSourceMediaFingerprint(
        startClipId,
        resolvedInputPath: path,
        resolvedInputMediaId: resolvedInputMediaId,
        configuredMediaPathKeys:
            (mediaPath != null && mediaPath.isNotEmpty)
            ? const []
            : const ['asrMediaPath'],
      ),
      onSourceStale: () {
        voiceEnhanceNote = '源媒体或片段区间已变更，语音降噪结果已丢弃';
        status(voiceEnhanceNote!);
      },
      runRunner: () => voiceEnhancer.enhance(
        audio.VoiceEnhanceRequest(
          inputPath: path,
          outputPath: '/tmp/studio-voice-enhance-workbench.wav',
          preset: preset,
        ),
      ),
      isSuccess: (result) => result.ok,
      onFailedResult: (result) {
        if (showsInInspector()) voiceEnhanceResult = result;
        voiceEnhanceNote =
            '本地语音降噪失败：${result.errorCode.isEmpty ? "FAILED" : result.errorCode} — ${result.message.isEmpty ? voiceEnhancer.capabilityNote : result.message}';
        status(voiceEnhanceNote!);
      },
      onCanceled: () {
        voiceEnhanceNote = (session.boundDraftId != startDraftId ||
                session.projectGeneration != startGeneration)
            ? '工程已切换，语音降噪结果已丢弃'
            : '语音降噪已取消';
        status(voiceEnhanceNote!);
      },
      handleWriteback: (result, baseline, isCanceledOrStale) {
        if (showsInInspector()) voiceEnhanceResult = result;
        if (isCanceledOrStale()) return;
        if (session.boundDraftId != startDraftId ||
            session.projectGeneration != startGeneration) {
          voiceEnhanceNote = '工程已切换，语音降噪结果已丢弃';
          status(voiceEnhanceNote!);
          return;
        }
        if (!session.clips.any((c) => c.id == startClipId)) {
          voiceEnhanceNote = '时间线无目标片段，结果未写入';
          status(voiceEnhanceNote!);
          return;
        }
        if (!targeted && clipId != startClipId) {
          voiceEnhanceNote = '已切换目标片段，语音降噪结果已丢弃';
          status(voiceEnhanceNote!);
          return;
        }
        if (_voiceEnhanceOwnFingerprint(startClipId) != baseline) {
          voiceEnhanceNote = '语音降噪参数在运行期间已变更，结果已丢弃';
          status(voiceEnhanceNote!);
          return;
        }
        voiceEnhanceNote =
            '语音降噪 ${result.engineId} · preset=${result.preset.id} · '
            'noiseFloorReductionDb=${result.noiseFloorReductionDb.toStringAsFixed(2)} · '
            'performsModelInference=${result.performsModelInference}';
        final latestConfig = _previewClipConfig(startClipId);
        final preview = session.professionalPanelPreview;
        session.commitProfessional({
          ...preview,
          'clips': {
            ...Map<String, dynamic>.from(preview['clips'] as Map? ?? {}),
            startClipId: {
              ...latestConfig,
              'voiceEnhancePresetId': result.preset.id,
              'voiceEnhanceEngineId': result.engineId,
              'voiceEnhanceNoiseFloorReductionDb': result.noiseFloorReductionDb,
              'voiceEnhancePerformsModelInference':
                  result.performsModelInference,
            },
          },
        }, message: '本地语音降噪结果已写入（可撤销）');
        writebackAccepted = true;
        status(voiceEnhanceNote!);
      },
    );
  }

  void runCaptionAiPostProcess() {
    final glossary = [
      doc.GlossaryRule(from: 'AI', to: '人工智能', wholeWord: true),
      doc.GlossaryRule(from: 'Studio', to: '工作室', caseSensitive: false),
    ];
    final processor = doc.CaptionPostProcessor(glossary: glossary);
    final asrWords = config['asrWords'];
    List<doc.TimedWord> words = [];
    if (asrWords is List && asrWords.isNotEmpty) {
      for (final raw in asrWords) {
        if (raw is! Map) continue;
        words.add(
          doc.TimedWord(
            text: '${raw['text'] ?? ''}',
            startMs: (raw['startMs'] as num?)?.round() ?? 0,
            endMs: (raw['endMs'] as num?)?.round() ?? 0,
          ),
        );
      }
    }
    if (words.isEmpty) {
      // Demo fixture when Whisper words are not present yet.
      words = [
        doc.TimedWord(text: '你好', startMs: 0, endMs: 300),
        doc.TimedWord(text: 'Studio', startMs: 300, endMs: 700),
        doc.TimedWord(text: 'AI', startMs: 700, endMs: 1000),
        doc.TimedWord(text: '剪辑', startMs: 1000, endMs: 1400),
        doc.TimedWord(text: '工作台', startMs: 1400, endMs: 1900),
      ];
    }
    final primary = processor.processWords(words, captionId: 'asr-primary');
    final protected = processor.processCues([
      doc.CaptionPostProcessInput(
        caption: doc.WordTimedCaption(
          id: 'hand-edited',
          startMs: 0,
          endMs: 1000,
          language: 'zh',
          words: [
            doc.TimedWord(text: '手改', startMs: 0, endMs: 500),
            doc.TimedWord(text: '字幕', startMs: 500, endMs: 1000),
          ],
        ),
        handEdited: true,
      ),
      doc.CaptionPostProcessInput(
        caption: doc.WordTimedCaption(
          id: 'open',
          startMs: 1000,
          endMs: 1900,
          language: 'zh',
          words: words.length >= 2 ? words.sublist(0, 2) : words,
        ),
      ),
    ]);
    captionAiResult = primary;
    captionAiNote =
        '智能断句 cues=${primary.cues.length} · glossary=${primary.glossaryReplacements.length} · '
        'warnings=${primary.warnings.length} · protectedSkipped=${protected.protectedSkipped.length}';
    session.commitProfessional({
      ...data,
      'clips': {
        ...Map<String, dynamic>.from(data['clips'] as Map? ?? {}),
        clipId: {
          ...config,
          'captionAiCueCount': primary.cues.length,
          'captionAiGlossaryCount': primary.glossaryReplacements.length,
          'captionAiProtectedSkipped': protected.protectedSkipped.length,
          'primaryText': primary.captions.isEmpty
              ? text('primaryText', '')
              : primary.captions.first.words.map((w) => w.text).join(''),
        },
      },
    }, message: 'AI 字幕智能断句/专词表预览已写入（可撤销）');
    status(captionAiNote!);
  }

  Future<void> runLocalSceneCutDetect({String? mediaPath}) async {
    if (!sceneCutDetector.isAvailable) {
      sceneCutNote = sceneCutDetector.availabilityNote;
      status(sceneCutNote!);
      return;
    }
    var resolved = mediaPath ?? '';
    if (resolved.isEmpty) {
      resolved = text('visionMediaPath', '');
    }
    if (resolved.isEmpty) {
      resolved = text('asrMediaPath', '');
    }
    if (resolved.isEmpty) {
      sceneCutResult = nle.SceneCutDetectResult(
        available: true,
        status: nle.SceneCutDetectStatus.available,
        engineId: sceneCutDetector.engineId,
        fps: 25,
        durationMs: 6000,
        sceneCount: 3,
        performsModelInference: false,
        cutTimestampsMs: const [2000, 4000],
        cuts: [
          nle.SceneCutPoint(timestampMs: 2000, confidence: 0.9, reason: 'demo'),
          nle.SceneCutPoint(timestampMs: 4000, confidence: 0.9, reason: 'demo'),
        ],
        mediaRef: 'demo://scene',
        message: '示例切点（未绑定本地视频）',
      );
      sceneCutSplitPlan = const nle.SceneCutSplitPlanner().plan(
        result: sceneCutResult!,
        clipId: clipId,
        trackId: 'V1',
        clipStartMs: 0,
        durationMs: 6000,
      );
      sceneCutNote =
          '镜头切点示例：cuts=${sceneCutResult!.cutTimestampsMs} · '
          'segments=${sceneCutSplitPlan!.segments.length}（请设置 visionMediaPath 跑真实检测）';
      status(sceneCutNote!);
      return;
    }
    final resolvedInputMediaId = _resolveMediaEntryIdForPath(resolved);
    final startClipId = clipId;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    if (_hasActiveLocalAiJob('scene_cut_detect', startClipId)) {
      sceneCutNote = '镜头切点检测已在后台任务中，请等待或在任务中心取消';
      status(sceneCutNote!);
      return;
    }
    sceneCutNote = '本地镜头切点检测中…';
    status(sceneCutNote!);
    await _runScheduledLocalAi<nle.SceneCutDetectResult>(
      kind: BackgroundTaskKind.aiMaskTracking,
      operation: 'scene_cut_detect',
      titleZh: '镜头切点检测',
      startClipId: startClipId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
      captureBaseline: () => _sceneCutOwnFingerprint(startClipId),
      captureSourceBaseline: () => _clipSourceMediaFingerprint(
        startClipId,
        resolvedInputPath: resolved,
        resolvedInputMediaId: resolvedInputMediaId,
        configuredMediaPathKeys:
            (mediaPath != null && mediaPath.isNotEmpty)
            ? const []
            : const ['visionMediaPath', 'asrMediaPath'],
      ),
      onSourceStale: () {
        sceneCutNote = '源媒体或片段区间已变更，镜头切点结果已丢弃';
        status(sceneCutNote!);
      },
      runRunner: () => sceneCutDetector.detect(
        nle.SceneCutDetectRequest(mediaRef: resolved),
      ),
      isSuccess: (result) => result.available,
      onFailedResult: (result) {
        sceneCutResult = result;
        sceneCutSplitPlan = null;
        sceneCutNote =
            '镜头切点不可用：${result.reasonCode ?? "unavailable"} — ${result.message}';
        status(sceneCutNote!);
      },
      onCanceled: () {
        sceneCutNote = (session.boundDraftId != startDraftId ||
                session.projectGeneration != startGeneration)
            ? '工程已切换，镜头切点检测结果已丢弃'
            : '镜头切点检测已取消';
        status(sceneCutNote!);
      },
      handleWriteback: (result, baseline, isCanceledOrStale) {
        sceneCutResult = result;
        if (isCanceledOrStale()) return;
        if (session.boundDraftId != startDraftId ||
            session.projectGeneration != startGeneration) {
          sceneCutNote = '工程已切换，镜头切点检测结果已丢弃';
          status(sceneCutNote!);
          return;
        }
        if (!session.clips.any((c) => c.id == startClipId)) {
          sceneCutNote = '时间线无目标片段，结果未写入';
          status(sceneCutNote!);
          return;
        }
        if (clipId != startClipId) {
          sceneCutNote = '已切换目标片段，镜头切点检测结果已丢弃';
          status(sceneCutNote!);
          return;
        }
        if (_sceneCutOwnFingerprint(startClipId) != baseline) {
          sceneCutNote = '目标片段范围在运行期间已变更，镜头切点结果已丢弃';
          status(sceneCutNote!);
          return;
        }
        sceneCutSplitPlan = const nle.SceneCutSplitPlanner().plan(
          result: result,
          clipId: startClipId,
          trackId: 'V1',
          clipStartMs: 0,
          durationMs: result.durationMs > 0 ? result.durationMs : 6000,
        );
        sceneCutNote =
            '镜头切点：cuts=${result.cutTimestampsMs} · scenes=${result.sceneCount} · '
            'segments=${sceneCutSplitPlan!.segments.length} · '
            'engine=${result.engineId} · performsModelInference=${result.performsModelInference}';
        status(sceneCutNote!);
      },
    );
  }

  Future<void> runLocalCaptionTranslate() async {
    if (!captionTranslator.isAvailable) {
      captionTranslateNote = captionTranslator.capabilityNote;
      pendingCaptionTranslation = null;
      pendingCaptionTranslationClipId = null;
      status(captionTranslateNote!);
      return;
    }
    final startClipId = clipId;
    final startDraftId = session.boundDraftId;
    final startGeneration = session.projectGeneration;
    final startConfig = _previewClipConfig(startClipId);
    final currentCue = caption();
    final primaryRaw = '${startConfig['primaryText'] ?? ''}'.trim();
    final sentSourceText =
        primaryRaw.isNotEmpty ? primaryRaw : currentCue.text.trim();
    if (sentSourceText.isEmpty) {
      captionTranslateNote = '当前片段无主字幕文本，请先输入主字幕文本后再翻译';
      pendingCaptionTranslation = null;
      pendingCaptionTranslationClipId = null;
      status(captionTranslateNote!);
      return;
    }
    if (_hasActiveLocalAiJob('caption_translate', startClipId)) {
      captionTranslateNote = '字幕翻译已在后台任务中，请等待或在任务中心取消';
      status(captionTranslateNote!);
      return;
    }
    final srcLangRaw = '${startConfig['primaryLanguage'] ?? 'zh'}'.trim();
    final dstLangRaw = '${startConfig['secondaryLanguage'] ?? 'en'}'.trim();
    final srcLang = srcLangRaw.isEmpty ? 'zh' : srcLangRaw;
    final dstLang = dstLangRaw.isEmpty ? 'en' : dstLangRaw;
    final segments = <doc.CaptionTranslationSegment>[
      doc.CaptionTranslationSegment(
        id: startClipId,
        startMs: currentCue.startMs,
        endMs: math.max(currentCue.endMs, currentCue.startMs + 1),
        sourceText: sentSourceText,
      ),
    ];
    final request = doc.CaptionTranslationRequest(
      sourceLang: srcLang,
      targetLang: dstLang,
      segments: segments,
    );
    captionTranslateNote = '本地离线字幕翻译中…';
    status(captionTranslateNote!);
    await _runScheduledLocalAi<doc.CaptionTranslationResult>(
      kind: BackgroundTaskKind.localAsr,
      operation: 'caption_translate',
      titleZh: '字幕翻译',
      startClipId: startClipId,
      startDraftId: startDraftId,
      startGeneration: startGeneration,
      captureBaseline: () => sentSourceText,
      runRunner: () => captionTranslator.translate(request),
      isSuccess: (result) => result.ok,
      onFailedResult: (result) {
        captionTranslateResult = result;
        captionTranslateNote =
            '本地离线翻译失败：${result.errorCode} — ${result.message}';
        pendingCaptionTranslation = null;
        pendingCaptionTranslationClipId = null;
        status(captionTranslateNote!);
      },
      onCanceled: () {
        captionTranslateNote = (session.boundDraftId != startDraftId ||
                session.projectGeneration != startGeneration)
            ? '工程已切换，字幕翻译结果已丢弃'
            : '字幕翻译已取消';
        status(captionTranslateNote!);
      },
      handleWriteback: (result, baseline, isCanceledOrStale) {
        captionTranslateResult = result;
        if (isCanceledOrStale()) return;
        if (session.boundDraftId != startDraftId ||
            session.projectGeneration != startGeneration) {
          captionTranslateNote = '工程已切换，字幕翻译结果已丢弃';
          status(captionTranslateNote!);
          return;
        }
        if (!session.clips.any((c) => c.id == startClipId)) {
          captionTranslateNote = '时间线无目标片段，结果未写入';
          status(captionTranslateNote!);
          return;
        }
        if (clipId != startClipId) {
          captionTranslateNote = '已切换目标片段，字幕翻译结果已丢弃';
          status(captionTranslateNote!);
          return;
        }
        final currentSourceText = _currentCaptionSourceText(startClipId);
        if (currentSourceText != sentSourceText) {
          captionTranslateNote = '源字幕在运行期间已变更，旧原文译文已丢弃';
          status(captionTranslateNote!);
          return;
        }
        final latestConfig = _previewClipConfig(startClipId);
        final track = doc.BilingualSubtitleTrack(
          primaryLanguage: srcLang,
          secondaryLanguage: dstLang,
          cues: [
            for (final s in segments)
              doc.BilingualSubtitleCue(
                id: s.id,
                startMs: s.startMs,
                endMs: s.endMs,
                primaryText: s.sourceText,
                secondaryText: '${latestConfig['secondaryText'] ?? ''}',
                primaryLanguage: srcLang,
                secondaryLanguage: dstLang,
              ),
          ],
        );
        captionTranslateMerge = const doc.CaptionTranslationMerger().merge(
          track: track,
          translation: result,
          protectedIds: const {},
        );
        final translatedText = result.segments
            .map((s) => s.translatedText.trim())
            .where((t) => t.isNotEmpty)
            .join(' ');
        if (translatedText.isNotEmpty) {
          pendingCaptionTranslation = translatedText;
          pendingCaptionTranslationClipId = startClipId;
        } else {
          pendingCaptionTranslation = null;
          pendingCaptionTranslationClipId = null;
        }
        captionTranslateNote =
            '本地离线翻译候选已生成（待确认写入副字幕） · engine=${result.engine} · modelId=${result.modelId} · '
            'performsModelInference=${result.performsModelInference} · '
            'updated=${captionTranslateMerge!.updatedCount} · '
            'protectedSkipped=${captionTranslateMerge!.skippedProtectedCount}';
        status(captionTranslateNote!);
      },
    );
  }

  void compileAiPipelinePreview({
    bool includeReframe = true,
    bool includeLoudness = true,
    bool includeSubtitle = false,
  }) {
    try {
      final configured = text('visionMediaPath', '');
      final video = configured.isNotEmpty
          ? configured
          : '/tmp/studio_p9_ai_render_e2e/src.mp4';
      final out = '/tmp/studio_p9_ai_render_e2e/workbench_preview.mp4';
      final voice = text('asrMediaPath', '');
      final spec = exchange.AiRenderPipelineSpec(
        inputVideoPath: video,
        outputPath: out,
        inputAudioPath: voice.isEmpty ? null : voice,
        reframe: includeReframe
            ? exchange.ReframeSpec(
                crop: exchange.CropBox(width: 720, height: 720, x: 280, y: 0),
                target: exchange.TargetFrameSize.nineBySixteen(width: 720),
              )
            : null,
        loudness: includeLoudness
            ? exchange.PlatformLoudnessSpec.preset('youtube')
            : null,
        subtitle: includeSubtitle
            ? exchange.SubtitleSpec(
                path: '/tmp/studio_p9_ai_render_e2e/bilingual.srt',
                format: exchange.SubtitleFormat.srt,
                mode: exchange.SubtitleMuxMode.hardBurn,
              )
            : null,
        voiceReplace: voice.isEmpty
            ? null
            : exchange.VoiceReplaceSpec(denoisedAudioPath: voice),
      );
      final compiled = const exchange.AiPipelineRenderCompiler().compile(spec);
      aiPipelineCompileResult = compiled;
      aiPipelineCompileNote =
          'AI 全链路导出编译：filter_complex=${compiled.filterComplex} · '
          'args=${compiled.args.length} · maps=${compiled.mappedStreams.join(",")}';
      final d = Map<String, dynamic>.from(data);
      d['aiPipelineCompile'] = {
        'filterComplex': compiled.filterComplex,
        'argCount': compiled.args.length,
        'mappedStreams': compiled.mappedStreams,
        'metadata': compiled.metadata,
      };
      session.commitProfessional(d, message: '已生成 AI 全链路导出编译预览');
      status(aiPipelineCompileNote!);
    } on exchange.AiPipelineRenderException catch (e) {
      aiPipelineCompileResult = null;
      aiPipelineCompileNote = 'AI 导出编译失败：${e.code} ${e.detail ?? ""}';
      status(aiPipelineCompileNote!);
    }
  }

  void refreshCrossDeviceHandoffStatus({bool? simulatePeer}) {
    if (simulatePeer != null) handoffSimulatePeer = simulatePeer;
    final now = DateTime.utc(2026, 12, 3, 10, 0, 0);
    final coordinator = runtime.CrossDeviceHandoffCoordinator(
      defaultLeaseTtlMs: 60 * 1000,
    );
    if (handoffSimulatePeer) {
      coordinator.registerPeer(
        capability: const runtime.HandoffPeerCapability(
          peerId: 'peer.linux.demo',
          platform: runtime.StudioPlatform.linux,
          availableMemoryMb: 8192,
          supportedJobs: {
            runtime.HandoffJobKind.asr,
            runtime.HandoffJobKind.renderExport,
            runtime.HandoffJobKind.translation,
          },
        ),
        now: now,
      );
    }
    final started = coordinator.startJob(
      jobId: 'workbench-demo-render',
      sessionId: 'session-demo',
      jobKind: runtime.HandoffJobKind.renderExport,
      totalStages: 1,
      chunks: [
        runtime.HandoffChunkSnapshot(chunkId: 'chunk-0', index: 0, stage: 1),
      ],
      now: now,
    );
    final job = started.job;
    final code = started.code;
    final pending = job?.status == runtime.HandoffJobStatus.handoffPending;
    final wire = code.wireCode;
    handoffNote =
        '跨端断点接力：status=${job?.status.name ?? "none"} · owner=${job?.ownerPeerId ?? "-"} · '
        'progress=${((job?.progress ?? 0) * 100).round()}% · code=$wire · '
        '${pending ? "诚实挂起并保留检查点" : "已分配/可接管"} · ${started.reasonZh}';
    status(handoffNote!);
  }

  static const _demoLinuxEncoders = '''
Encoders:
 V..... = Video
 A..... = Audio
 ------
 V....D libx264              libx264 H.264 / AVC / MPEG-4 AVC / MPEG-4 part 10 (codec h264)
 V....D libx264rgb           libx264 H.264 / AVC / MPEG-4 AVC / MPEG-4 part 10 RGB (codec h264)
 V....D h264_nvenc           NVIDIA NVENC H.264 encoder (codec h264)
 V..... h264_qsv             H.264 / AVC (Intel Quick Sync Video acceleration) (codec h264)
 V....D h264_vaapi           H.264/AVC (VAAPI) (codec h264)
 V....D libx265              libx265 H.265 / HEVC (codec hevc)
 V....D hevc_nvenc           NVIDIA NVENC hevc encoder (codec hevc)
 V..... hevc_qsv             HEVC (Intel Quick Sync Video acceleration) (codec hevc)
 V....D hevc_vaapi           H.265/HEVC (VAAPI) (codec hevc)
 VFS... prores_ks            Apple ProRes (iCodec Pro) (codec prores)
 V....D libvpx               libvpx VP8 (codec vp8)
 V....D libvpx-vp9           libvpx VP9 (codec vp9)
 V....D vp9_vaapi            VP9 (VAAPI) (codec vp9)
 V..... vp9_qsv              VP9 video (Intel Quick Sync Video acceleration) (codec vp9)
 A....D aac                  AAC (Advanced Audio Coding)
 A....D libopus              libopus Opus (codec opus)
''';

  static const _demoLinuxHwaccels = '''
Hardware acceleration methods:
vdpau
cuda
vaapi
qsv
drm
''';

  void setPreferHardwareEncoder(bool prefer) {
    preferHardwareEncoder = prefer;
    planHardwareCodec();
  }

  void planHardwareCodec() {
    // D7 / P-028: hardware encoding stays disabled; output encoder is software libx264.
    // Demo probe record does NOT write into Undo/Redo history.
    const disabledHardwareEncoders = {
      'h264_nvenc',
      'h264_qsv',
      'h264_vaapi',
      'hevc_nvenc',
      'hevc_qsv',
      'hevc_vaapi',
      'h264_videotoolbox',
      'h264_amf',
    };
    try {
      final plan = const exchange.AdaptiveEncoderPlanner().planFromProbeTexts(
        encodersText: _demoLinuxEncoders,
        hwaccelsText: _demoLinuxHwaccels,
        request: exchange.AdaptiveEncoderRequest(
          targetCodec: exchange.VideoCodecFamily.h264,
          platform: exchange.TargetPlatformKind.linux,
          failedEncoders: disabledHardwareEncoders,
        ),
      );
      hardwareCodecPlan = plan;
      hardwareCodecNote =
          '硬件编码：未启用（未宣称硬件编解码资格） · '
          '输出编码器：软件编码 (${plan.encoder}) · '
          'backend=${plan.selected.backend.id} · '
          'usedFallback=${plan.usedFallback}';
      status(hardwareCodecNote!);
    } on exchange.HardwareCodecPlannerException catch (e) {
      hardwareCodecPlan = null;
      hardwareCodecNote = '编码器规划失败：${e.code} ${e.detail ?? ""}';
      status(hardwareCodecNote!);
    }
  }

  color.ColorSpaceTransformSpec _colorTransformById(String id) {
    return switch (id) {
      'srgb' => color.ColorSpaceTransformSpec.srgb,
      'displayP3' => color.ColorSpaceTransformSpec.displayP3,
      'rec2020Hlg' => color.ColorSpaceTransformSpec.rec2020HlgToRec709,
      'rec2020Pq' => color.ColorSpaceTransformSpec.rec2020PqToRec709,
      'logToRec709' => color.ColorSpaceTransformSpec.logToRec709,
      _ => color.ColorSpaceTransformSpec.rec709,
    };
  }

  void setColorTransformId(String id) {
    colorTransformId = id;
    final spec = _colorTransformById(id);
    colorTransformSpec = spec;
    colorTransformNote =
        '色彩空间：id=${spec.id} · gamutCompression=${spec.gamutCompressionRequired} · '
        'hdrToneMap=${spec.hdrToneMappingRequired} · '
        '${spec.warningMessageZh}';
    status(colorTransformNote!);
  }

  void setColorMatchStrength(double strength) {
    colorMatchStrength = strength;
    runShotColorMatch();
  }

  color.ShotColorStats _demoSourceStats() => color.ShotColorStats(
    shadows: color.TonalZoneStats(
      meanR: 0.08,
      meanG: 0.10,
      meanB: 0.16,
      stdR: 0.04,
      stdG: 0.04,
      stdB: 0.05,
    ),
    midtones: color.TonalZoneStats(
      meanR: 0.32,
      meanG: 0.36,
      meanB: 0.44,
      stdR: 0.06,
      stdG: 0.05,
      stdB: 0.06,
    ),
    highlights: color.TonalZoneStats(
      meanR: 0.62,
      meanG: 0.66,
      meanB: 0.74,
      stdR: 0.07,
      stdG: 0.06,
      stdB: 0.06,
    ),
  );

  color.ShotColorStats _demoReferenceStats() => color.ShotColorStats(
    shadows: color.TonalZoneStats(
      meanR: 0.16,
      meanG: 0.11,
      meanB: 0.08,
      stdR: 0.04,
      stdG: 0.04,
      stdB: 0.03,
    ),
    midtones: color.TonalZoneStats(
      meanR: 0.52,
      meanG: 0.44,
      meanB: 0.34,
      stdR: 0.05,
      stdG: 0.05,
      stdB: 0.05,
    ),
    highlights: color.TonalZoneStats(
      meanR: 0.86,
      meanG: 0.78,
      meanB: 0.64,
      stdR: 0.06,
      stdG: 0.06,
      stdB: 0.06,
    ),
  );

  void runShotColorMatch() {
    final spec = _colorTransformById(colorTransformId);
    colorTransformSpec = spec;
    final result = const color.ShotColorMatcher().match(
      source: _demoSourceStats(),
      reference: _demoReferenceStats(),
      strength: colorMatchStrength,
      targetSpec: spec,
    );
    colorMatchResult = result;
    final p = result.params;
    colorMatchNote =
        '镜头配色：strength=${result.strength} · cst=${spec.id} · '
        'lift=${p.lift.r.toStringAsFixed(3)},${p.lift.g.toStringAsFixed(3)},${p.lift.b.toStringAsFixed(3)} · '
        'gamma=${p.gamma.r.toStringAsFixed(3)},${p.gamma.g.toStringAsFixed(3)},${p.gamma.b.toStringAsFixed(3)} · '
        'gain=${p.gain.r.toStringAsFixed(3)},${p.gain.g.toStringAsFixed(3)},${p.gain.b.toStringAsFixed(3)} · '
        'sat=${p.saturation.toStringAsFixed(3)} · gamutWarning=${p.gamutWarning}';
    colorTransformNote =
        '色彩空间：id=${spec.id} · gamutCompression=${spec.gamutCompressionRequired} · '
        'hdrToneMap=${spec.hdrToneMappingRequired} · '
        '${spec.warningMessageZh}';
    final d = Map<String, dynamic>.from(data);
    d['shotColorMatch'] = {
      'strength': result.strength,
      'cst': spec.id,
      'saturation': p.saturation,
      'gamutWarning': p.gamutWarning,
    };
    session.commitProfessional(d, message: '已生成参考镜头色彩匹配');
    status(colorMatchNote!);
  }

  doc.CaptionQaPreset _captionQaPresetById(String id) => switch (id) {
    'youtube' => doc.CaptionQaPreset.youtube,
    'shortVideoVertical' => doc.CaptionQaPreset.shortVideoVertical,
    _ => doc.CaptionQaPreset.netflix,
  };

  List<doc.CaptionQaCue> _demoCaptionQaCues() => [
    doc.CaptionQaCue(
      id: 'c1',
      startMs: 0,
      endMs: 2000,
      text: 'Hello world from the first cue.',
    ),
    doc.CaptionQaCue(
      id: 'c2',
      startMs: 1500,
      endMs: 3600,
      text: 'This cue overlaps the previous one on purpose.',
    ),
    doc.CaptionQaCue(
      id: 'c3',
      startMs: 4000,
      endMs: 5200,
      text: '这是一段故意写得很长很长很长很长很长很长很长很长很长很长的中文字幕用来触发超长行检查。',
    ),
    doc.CaptionQaCue(
      id: 'c4',
      startMs: 8000,
      endMs: 9500,
      text: '这是一段被用户手改过的超长超长超长超长超长超长超长超长超长超长中文字幕绝不能被自动换行。',
      userEdited: true,
    ),
  ];

  void setCaptionQaPresetId(String id) {
    captionQaPresetId = id;
    status('字幕质检规范：$id');
  }

  void runCaptionQaInspect() {
    final preset = _captionQaPresetById(captionQaPresetId);
    final report = doc.CaptionQaEngine(preset: preset)
        .inspect(_demoCaptionQaCues());
    captionQaReport = report;
    captionQaNote =
        '字幕质检：preset=${preset.id} · errors=${report.errorCount} · '
        'warnings=${report.warningCount} · affected=${report.affectedCueIds.length} · '
        'hash=${report.canonicalHash}';
    final d = Map<String, dynamic>.from(data);
    d['captionQa'] = {
      'preset': preset.id,
      'errors': report.errorCount,
      'warnings': report.warningCount,
      'hash': report.canonicalHash,
    };
    session.commitProfessional(d, message: '已运行字幕合规质检');
    status(captionQaNote!);
  }

  void runCaptionAutoFix() {
    final preset = _captionQaPresetById(captionQaPresetId);
    final result = doc.CaptionAutoFixer(preset: preset)
        .fix(_demoCaptionQaCues());
    captionAutoFixResult = result;
    captionQaReport = result.reportAfter;
    captionQaNote =
        '字幕自动修复：preset=${preset.id} · fixed=${result.changes.length} · '
        'skippedUserEdited=${result.skippedUserEditedCount} · '
        'beforeE=${result.reportBefore.errorCount}/W=${result.reportBefore.warningCount} · '
        'afterE=${result.reportAfter.errorCount}/W=${result.reportAfter.warningCount}';
    final d = Map<String, dynamic>.from(data);
    d['captionAutoFix'] = {
      'preset': preset.id,
      'fixed': result.changes.length,
      'skippedUserEdited': result.skippedUserEditedCount,
    };
    session.commitProfessional(d, message: '已执行非破坏性字幕自动修复');
    status(captionQaNote!);
  }

  void setBeatSyncMode(String mode) {
    beatSyncMode = mode;
    status('节拍卡点模式：$mode');
  }

  void runBeatSyncCutPreview() {
    // Deterministic 120 BPM demo grid (8s, 4/4) without dart:io audio IO.
    const bpm = 120.0;
    const durationSec = 8.0;
    final interval = 60.0 / bpm;
    final markers = <audio.BeatMarker>[
      for (var i = 0; i * interval < durationSec - 1e-9; i++)
        audio.BeatMarker(
          timeSeconds: i * interval,
          sampleIndex: (i * interval * 48000).round(),
          strength: (i % 4 == 0) ? 1.0 : 0.55,
          confidence: 0.95,
        ),
    ];
    final mode = switch (beatSyncMode) {
      'measure' => audio.BeatSyncCutMode.measure,
      'everyBeat' => audio.BeatSyncCutMode.everyBeat,
      _ => audio.BeatSyncCutMode.strongBeat,
    };
    final policy = audio.BeatSyncCutPolicy(mode: mode, beatsPerMeasure: 4);
    final plan = const audio.BeatSyncCutPlanner().planFromMarkers(
      markers,
      totalDurationSec: durationSec,
      policy: policy,
    );
    beatSyncPlan = plan;
    final transitions = plan.points
        .map((p) => p.recommendedTransition.wireName)
        .toSet()
        .join(',');
    beatSyncNote =
        '音乐节拍自动卡点：mode=${mode.name} · beats=${plan.stats.markerCount} · '
        'cuts=${plan.points.length} · segments=${plan.segments.length} · '
        'transitions=$transitions';
    final d = Map<String, dynamic>.from(data);
    d['beatSyncPreview'] = {
      'mode': mode.name,
      'markerCount': plan.stats.markerCount,
      'cutCount': plan.points.length,
      'segmentCount': plan.segments.length,
    };
    session.commitProfessional(d, message: '已生成音乐节拍卡点预览');
    status(beatSyncNote!);
  }

  void setArchiveMode(String mode) {
    archiveMode = mode;
    status('归档模式：$mode');
  }

  void runProjectArchivePlan() {
    final mode = archiveMode == 'trimmedWithHandles'
        ? exchange.ProjectArchiveMode.trimmedWithHandles
        : exchange.ProjectArchiveMode.fullMaster;
    final masterBytes = List<int>.generate(64, (i) => i);
    final proxyBytes = List<int>.generate(32, (i) => 200 - i);
    final captionBytes = 'demo caption'.codeUnits;
    final masterSha = exchange.sha256Hex(masterBytes);
    final proxySha = exchange.sha256Hex(proxyBytes);
    final captionSha = exchange.sha256Hex(captionBytes);
    final sources = [
      exchange.ArchiveAssetSource(
        assetId: 'media.master',
        kind: exchange.ArchiveAssetKind.media,
        originalPath: r'C:\Projects\demo\master.mp4',
        byteLength: masterBytes.length,
        sha256: masterSha,
        sourceDurationMs: 8000,
        usages: const [
          exchange.SourceUsageInterval(startMs: 1000, endMs: 5000),
        ],
      ),
      exchange.ArchiveAssetSource(
        assetId: 'media.proxy',
        kind: exchange.ArchiveAssetKind.media,
        originalPath: '/cache/proxies/master_1_4.mp4',
        byteLength: proxyBytes.length,
        sha256: proxySha,
        isProxy: true,
      ),
      exchange.ArchiveAssetSource(
        assetId: 'caption.main',
        kind: exchange.ArchiveAssetKind.caption,
        originalPath: '/Users/demo/captions/main.srt',
        byteLength: captionBytes.length,
        sha256: captionSha,
      ),
    ];
    final manifest = const exchange.ProjectArchivePlanner().plan(
      projectId: 'workbench-demo',
      projectName: 'Phase10 Archive Demo',
      mode: mode,
      assets: sources,
      handleMs: 500,
    );
    archiveManifest = manifest;
    final unpacked = [
      for (final asset in manifest.assets)
        exchange.UnpackedArchiveFile(
          relativePath: asset.archiveRelativePath,
          byteLength: asset.byteLength,
          sha256: asset.sha256,
        ),
    ];
    final verification = const exchange.ProjectArchiveVerifier().verify(
      manifest: manifest,
      unpacked: unpacked,
    );
    archiveVerification = verification;
    final remapped = manifest.assets
        .map((a) => '${a.assetId}->${a.archiveRelativePath}')
        .join(', ');
    archiveNote =
        '一键归档：mode=${mode.name} · packed=${manifest.assets.length} · '
        'omitted=${manifest.omitted.length} · '
        'integrity=${manifest.integrityTable.length} · '
        'sha256Ok=${verification.passed} · remapped=[$remapped]';
    final d = Map<String, dynamic>.from(data);
    d['projectArchive'] = {
      'mode': mode.name,
      'packed': manifest.assets.length,
      'omitted': manifest.omitted.length,
      'sha256Ok': verification.passed,
    };
    session.commitProfessional(d, message: '已生成工程归档打包计划');
    status(archiveNote!);
  }

  void runBatchDeliveryMatrixAndPreflight() {
    final master = motion.DeliveryMasterSpec(
      projectId: 'workbench-demo',
      sourceAspect: motion.AdmittedAspects.source16x9,
      sourceWidth: 1920,
      sourceHeight: 1080,
      sourceFps: 30,
      durationMs: 45000,
      measuredLoudnessLufs: -16.0,
      measuredTruePeakDb: -1.2,
    );
    final presets = [
      motion.SocialDeliveryPreset.youtube16x9,
      motion.SocialDeliveryPreset.tiktok9x16,
      motion.SocialDeliveryPreset.bilibili16x9At60fps,
    ];
    final matrix = const motion.BatchDeliveryMatrixPlanner().plan(
      master: master,
      presets: presets,
    );
    final report = const motion.DeliveryPreflightChecker().checkMatrix(matrix);
    deliveryMatrix = matrix;
    deliveryPreflight = report;
    final variants = matrix.variants
        .map(
          (v) => '${v.preset.displayName}@${v.preset.width}x${v.preset.height}',
        )
        .join(' / ');
    deliveryMatrixNote =
        '多平台分发矩阵：variants=${matrix.variants.length} · $variants · '
        'blocking=${report.blockingCount} · warning=${report.warningCount} · '
        'canExport=${report.canExport}';
    final d = Map<String, dynamic>.from(data);
    d['deliveryMatrix'] = {
      'variantCount': matrix.variants.length,
      'blocking': report.blockingCount,
      'warning': report.warningCount,
      'canExport': report.canExport,
      'presets': [for (final v in matrix.variants) v.preset.id.name],
    };
    session.commitProfessional(d, message: '已生成多平台分发矩阵与质检');
    status(deliveryMatrixNote!);
  }

  void setLoudnessPreset(String id) {
    loudnessPresetId = id;
    planPlatformLoudness();
  }

  void planPlatformLoudness() {
    try {
      final preset = audio.PlatformLoudnessPreset.byId(loudnessPresetId);
      final plan = audio.PlatformLoudnessPlanner().plan(
        _pcmOrFixture(withGaps: false),
        preset: preset,
      );
      loudnessPlan = plan;
      loudnessNote =
          '${preset.label} · I=${plan.pass1.integratedLufs?.toStringAsFixed(1) ?? "silence"} '
          '· reviewClaimed=${plan.platformReviewClaimed}';
      session.commitProfessional({
        ...data,
        'loudnessPresetId': preset.id,
        'loudnessFingerprint': plan.fingerprint.toJson(),
        'loudnorm': plan.loudnorm?.toJson(),
      }, message: '已规划平台响度预设 ${preset.id}（≠平台过审）');
      status(loudnessNote!);
    } catch (e) {
      loudnessNote = '响度规划约束：$e';
      status(loudnessNote!);
    }
  }

  prefab.BrandKit _brandKitByChoice() {
    if (brandKitChoice == 'incomplete') {
      return prefab.BrandKit(
        id: 'brand.incomplete',
        name: 'Incomplete',
        palette: prefab.BuiltInBrandKits.starter.palette,
        watermark: prefab.BuiltInBrandKits.starter.watermark,
        intro: prefab.BuiltInBrandKits.starter.intro,
        outro: prefab.BuiltInBrandKits.starter.outro,
        rights: prefab.BuiltInBrandKits.starter.rights,
      );
    }
    return prefab.BuiltInBrandKits.starter;
  }

  void selectBrandKit(String choice) {
    brandKitChoice = choice;
    status('Brand Kit: $choice');
  }

  void selectBrandTemplate(String id) {
    brandTemplateId = id;
    status('标题卡模板：$id');
  }

  void applyBrandKit() {
    try {
      final kit = _brandKitByChoice();
      final template = prefab.BuiltInTitleCardTemplates.all.firstWhere(
        (t) => t.id == brandTemplateId,
        orElse: () => prefab.BuiltInTitleCardTemplates.centerCard,
      );
      final result = const prefab.BrandKitApplier().apply(
        kit: kit,
        template: template,
        project: prefab.BrandProjectSnapshot(
          projectId: session.boundDraftId ?? 'workbench',
        ),
      );
      brandApplyResult = result;
      brandNote =
          '已套用 ${kit.name} + ${template.name} · diff=${result.diff.changes.length} · '
          'mogrtBinary=${template.adobeMogrtBinaryCompatible}';
      session.commitProfessional({
        ...data,
        'brandKitId': kit.id,
        'brandApply': result.after.toJson(),
        'brandDiffCount': result.diff.changes.length,
      }, message: 'Brand Kit 已套用（可撤销）');
      status(brandNote!);
    } catch (e) {
      brandApplyResult = null;
      brandNote = 'Brand Kit 拒签：$e';
      status(brandNote!);
    }
  }

  void addReviewNote(String body) {
    final timeUs = session.playheadUs;
    final note = reviewStore.add(
      author: 'editor',
      body: body,
      time: exchange.InterchangeTime.rational(timeUs, 1000000),
    );
    reviewExportPreview = reviewStore.exportMarkdown();
    status('已添加审片批注 ${note.id} @ ${note.timecode}');
  }

  void resolveReviewNote(String id) {
    reviewStore.resolve(id);
    reviewExportPreview = reviewStore.exportMarkdown();
    status('已解决审片批注 $id');
  }

  void saveProjectSnapshot() {
    final snap = snapshotManager.create(
      description: '工作台快照',
      timeline: interchange,
      proConfig: Map<String, Object?>.from(data),
    );
    lastSnapshotId = snap.id;
    status('已保存工程快照 ${snap.id}');
  }

  void diffCurrentAgainstSnapshot() {
    final id = lastSnapshotId;
    if (id == null) {
      snapshotDiffNote = '尚无快照';
      status(snapshotDiffNote!);
      return;
    }
    final diff = snapshotManager.diffAgainstCurrent(
      snapshotId: id,
      currentTimeline: interchange,
      currentProConfig: Map<String, Object?>.from(data),
    );
    final hits = [
      ...diff.timelineFields,
      ...diff.tracks,
      ...diff.clips,
      ...diff.proConfig,
    ];
    snapshotDiffNote = 'Diff 命中 ${hits.length} 项（相对 $id）';
    status(snapshotDiffNote!);
  }

  void rollbackSnapshot() {
    final id = lastSnapshotId;
    if (id == null) {
      rollbackNote = '尚无快照可回滚';
      status(rollbackNote!);
      return;
    }
    final result = snapshotManager.rollbackTo(id);
    session.commitProfessional(
      Map<String, dynamic>.from(result.proConfig),
      message: '已回滚到快照 $id',
    );
    rollbackNote = result.requiresMediaRelink
        ? '已回滚 $id；外部媒体需 Relink（requiresMediaRelink=true）'
        : '已回滚 $id；无外部媒体 Relink 提示';
    status(rollbackNote!);
  }

  void compileFiltergraphPreview() {
    try {
      final clips = session.clips.isEmpty
          ? [
              const TimelineClipSpec(
                id: 'empty',
                path: 'clip:placeholder',
                durationUs: 1000000,
              ),
            ]
          : [
              for (final c in session.clips)
                TimelineClipSpec(
                  id: c.id,
                  path: 'clip:${c.id}',
                  durationUs: c.durationUs <= 0 ? 1000000 : c.durationUs,
                  sourceInUs: c.sourceInUs,
                  rate: c.rate,
                  gainDb: number('gainDb', 0),
                ),
            ];
      final transitions = [
        for (var i = 0; i + 1 < clips.length; i++)
          const TimelineTransitionSpec(
            kind: TimelineTransitionKind.dissolve,
            durationUs: 200000,
          ),
      ];
      final includeLoudnorm = loudnessPlan?.loudnorm != null;
      final plan = const TimelineFiltergraphCompiler().compile(
        TimelineFiltergraphRequest(
          clips: clips,
          transitions: transitions,
          outputPath: 'preview.mp4',
          includeLoudnorm: includeLoudnorm,
          loudnormTargetLufs: audio.PlatformLoudnessPreset.byId(
            loudnessPresetId,
          ).targetLufs,
          unsupported: const TimelineUnsupportedRequest(
            speedCurve: true,
            aiMask: true,
          ),
        ),
      );
      filtergraphPlan = plan;
      filtergraphNote =
          'compiled=${plan.coverage.compiledOperators.join(",")} · '
          'unsupported=${plan.coverage.unsupportedOperators.join(",")}';
      status('Filtergraph 预览已编译');
    } catch (e) {
      filtergraphNote = 'Filtergraph 约束：$e';
      status(filtergraphNote!);
    }
  }

  Future<void> cancelRender(String id) async {
    final gen = _renderQueueGeneration;
    _cancelRequested.add(id);
    await renderExecutor.cancel(id);
    if (_renderQueueGeneration != gen) return;
    final job = queue.job(id);
    if (job != null &&
        job.status != exchange.RenderJobStatus.completed &&
        job.status != exchange.RenderJobStatus.cancelled) {
      try {
        queue.cancel(id);
      } catch (_) {}
    }
    status('已请求取消 $id');
  }

  audio.LoudnessStandardPreset _loudnessStandardById(String id) =>
      audio.LoudnessStandardPreset.byId(id);

  void setLoudnessStandardId(String id) {
    loudnessStandardId = id;
    runLoudnessComplianceAudit();
  }

  void setBusMuted(audio.MixBusId id, bool muted) {
    busMuted[id] = muted;
    if (muted) busSolo[id] = false;
    status('母线 ${id.id}：${muted ? "静音" : "取消静音"}');
  }

  void setBusSolo(audio.MixBusId id, bool solo) {
    busSolo[id] = solo;
    if (solo) busMuted[id] = false;
    status('母线 ${id.id}：${solo ? "独奏" : "取消独奏"}');
  }

  void setBusDuckingEnabled(bool enabled) {
    busDuckingEnabled = enabled;
    status(enabled ? '已启用对白侧链闪避' : '已关闭对白侧链闪避');
  }

  audio.AudioBuffer _demoBusTone({
    required int frames,
    required int sampleRate,
    required double amplitude,
    required double hz,
  }) {
    final plane = List<double>.generate(
      frames,
      (i) => amplitude * math.sin(2 * math.pi * hz * i / sampleRate),
    );
    return audio.AudioBuffer.stereo(plane, plane, sampleRate: sampleRate);
  }

  void runBusMixPreview() {
    const sampleRate = 48000;
    const frames = 2048;
    final preset = _loudnessStandardById(loudnessStandardId);
    final buses = [
      for (final id in audio.MixBusId.all)
        audio.BusChannelSpec(
          id: id,
          muted: busMuted[id] ?? false,
          solo: busSolo[id] ?? false,
        ),
    ];
    final config = audio.MultiChannelBusMixerConfig(
      sampleRate: sampleRate,
      outputChannels: 2,
      ducking: audio.SidechainDuckSpec(enabled: busDuckingEnabled),
      tracks: const [
        audio.BusTrackSpec(id: 'vo', bus: audio.MixBusId.dialog),
        audio.BusTrackSpec(id: 'bed', bus: audio.MixBusId.music, faderDb: -6),
        audio.BusTrackSpec(id: 'hit', bus: audio.MixBusId.sfx, faderDb: -3),
      ],
      buses: buses,
    );
    final mixer = audio.MultiChannelBusMixer(config: config);
    final result = mixer.mix({
      'vo': _demoBusTone(
        frames: frames,
        sampleRate: sampleRate,
        amplitude: 0.55,
        hz: 440,
      ),
      'bed': _demoBusTone(
        frames: frames,
        sampleRate: sampleRate,
        amplitude: 0.28,
        hz: 220,
      ),
      'hit': _demoBusTone(
        frames: frames,
        sampleRate: sampleRate,
        amplitude: 0.22,
        hz: 880,
      ),
    }, preset: preset);
    busMixPlan = result.plan;
    final audibleBuses = result.plan.audibleBusIds.join(',');
    final audibleTracks = result.plan.audibleTrackIds.join(',');
    busMixNote =
        '母线混音：preset=${preset.id} · ducking=${result.plan.ducking.enabled} · '
        'maxReduction=${result.plan.ducking.maxReductionDb.toStringAsFixed(2)}dB · '
        'limiterRequired=${result.plan.limiterPlan.limiterRequired} · '
        'truePeak=${result.plan.limiterPlan.masterTruePeakDbtp.toStringAsFixed(2)}dBTP · '
        'audibleBuses=$audibleBuses · audibleTracks=$audibleTracks';
    _storeDemoOrPlanningState('busMix', {
      'preset': preset.id,
      'ducking': result.plan.ducking.enabled,
      'limiterRequired': result.plan.limiterPlan.limiterRequired,
    }, message: '已预览多声道母线混音');
    status(busMixNote!);
  }

  void runLoudnessComplianceAudit() {
    final preset = _loudnessStandardById(loudnessStandardId);
    // Deterministic demo programme measurements (same order of magnitude as
    // the 12.01 FFmpeg E2E input). Not a platform-review claim.
    const integrated = -8.65;
    const lra = 5.0;
    const truePeak = -4.41;
    final report = const audio.LoudnessComplianceAuditor().audit(
      integratedLufs: integrated,
      loudnessRangeLu: lra,
      truePeakDbtp: truePeak,
      preset: preset,
    );
    loudnessComplianceReport = report;
    final codes = report.violations.map((v) => v.code).join(',');
    loudnessComplianceNote =
        '响度合规：preset=${preset.id} · status=${report.status} · '
        'compliant=${report.compliant} · violations=${report.violations.length}'
        '${codes.isEmpty ? '' : '($codes)'} · '
        'I=${integrated.toStringAsFixed(2)}LUFS · TP=${truePeak.toStringAsFixed(2)}dBTP · '
        'gainAdjustmentDb=${report.correction.gainAdjustmentDb.toStringAsFixed(2)} · '
        'loudnormI=${report.correction.loudnorm.fields['I']} · '
        '${report.remediationZh} / ${report.remediationEn}';
    _storeDemoOrPlanningState('loudnessCompliance', {
      'preset': preset.id,
      'status': report.status,
      'compliant': report.compliant,
      'violations': report.violations.length,
      'gainAdjustmentDb': report.correction.gainAdjustmentDb,
    }, message: '已运行响度合规质检（演示测量值）');
    status(loudnessComplianceNote!);
  }

  nle.MulticamSyncMode _multicamSyncModeById(String id) => switch (id) {
    'audioPeakOffset' => nle.MulticamSyncMode.audioPeakOffset,
    'clapMarker' => nle.MulticamSyncMode.clapMarker,
    _ => nle.MulticamSyncMode.timecode,
  };


  List<WorkbenchClip> multicamCandidateClips() {
    final ids = multicamAngleClipIds.isEmpty
        ? session.selected.map((c) => c.id).toList()
        : multicamAngleClipIds;
    return [
      for (final id in ids)
        ...session.clips.where((c) => c.id == id),
    ];
  }

  bool multicamHasSyncEvidence(List<WorkbenchClip> clips) {
    if (clips.length < 2) return false;
    return clips.every((c) => pcm[c.id] != null);
  }

  void setMulticamAngleClipIds(List<String> ids) {
    multicamAngleClipIds = List.of(ids);
    status('已指定多机位片段：${ids.join(', ')}');
  }

  List<nle.MulticamAngleSource> projectMulticamAngles() {
    final clips = multicamCandidateClips();
    final fps = sequenceFrameRate;
    final rate = fps.denominator == 0 ? 30.0 : fps.numerator / fps.denominator;
    final offsets = <String, int>{};
    if (clips.length >= 2 && clips.every((c) => pcm[c.id] != null)) {
      final ref = pcm[clips.first.id]!;
      try {
        final hits = nle.MulticamAudioSync(sampleRate: ref.sampleRate).align(
          reference: ref.planes.first,
          tracks: {
            for (final c in clips.skip(1)) c.id: pcm[c.id]!.planes.first,
          },
          maxOffsetSamples: math.min(2048, ref.frames ~/ 2),
        );
        for (final hit in hits) {
          offsets[hit.trackId] = (hit.seconds * 1000).round();
        }
      } catch (_) {
        // Leave offsets empty; caller refuses when PCM evidence is unusable.
      }
    }
    return [
      for (final c in clips)
        nle.MulticamAngleSource(
          angleId: c.id,
          label: c.label,
          mediaRef: c.assetId ?? c.id,
          durationMs: math.max(1, c.durationUs ~/ 1000),
          fps: rate,
          startTimecode: '00:00:00:00',
          audioPeakOffsetMs: offsets[c.id] ?? 0,
          clapMarkerMs: 0,
        ),
    ];
  }

  void setMulticamSyncMode(String id) {
    multicamSyncModeId = id;
    runMulticamSync();
  }

  void setMulticamActiveAngle(String angleId) {
    multicamActiveAngleId = angleId;
    if (multicamSyncPlan == null) runMulticamSync();
    _rebuildMulticamSession();
  }

  void setMulticamAudioFollowVideo(bool follow) {
    multicamAudioFollowVideo = follow;
    if (multicamSyncPlan == null) runMulticamSync();
    _rebuildMulticamSession();
  }

  void runMulticamSync() {
    final chosen = multicamCandidateClips();
    if (chosen.length < 2 || !multicamHasSyncEvidence(chosen)) {
      multicamSyncPlan = null;
      multicamSwitchSession = null;
      multicamNote = '多机位对齐需要选中至少两条已有真实 PCM 的片段';
      status(multicamNote!);
      return;
    }
    final angles = projectMulticamAngles();
    final mode = _multicamSyncModeById(multicamSyncModeId);
    final plan = const nle.MulticamSyncPlanner().plan(
      angles: angles,
      config: nle.MulticamSyncConfig(mode: mode, referenceAngleId: angles.first.angleId),
    );
    multicamSyncPlan = plan;
    _rebuildMulticamSession(commit: false);
    multicamNote =
        '多机位同步：mode=${mode.name} · grade=${plan.quality.grade.name} · '
        'maxDrift=${plan.quality.maxObservedDriftMs}ms · '
        'allowed=${plan.quality.maxAllowedDriftMs}ms · '
        'within=${plan.quality.driftWithinTolerance} · '
        'overlap=${plan.quality.commonOverlapDurationMs}ms';
    final d = Map<String, dynamic>.from(data);
    d['multicamSync'] = {
      'mode': mode.name,
      'grade': plan.quality.grade.name,
      'maxDriftMs': plan.quality.maxObservedDriftMs,
    };
    status(multicamNote!);
  }

  void confirmMulticamFlatten() {
    if (!multicamFlattenAwaitingConfirm || multicamFlattenedPlan == null) {
      status('请先预览多机位展平');
      return;
    }
    final flat = multicamFlattenedPlan!;
    final angles = {for (final c in multicamCandidateClips()) c.id: c};
    final additions = <WorkbenchClip>[];
    for (final segment in flat.videoSegments) {
      final source = angles[segment.angleId];
      if (source == null) continue;
      final startUs = segment.timelineStartMs * 1000;
      final durationUs = math.max(1, (segment.timelineEndMs - segment.timelineStartMs) * 1000);
      additions.add(
        source.copyWith(
          startUs: startUs,
          durationUs: durationUs,
          selected: false,
        ),
      );
    }
    if (additions.isEmpty) {
      status('展平没有可写入的片段');
      return;
    }
    // Replace matching angle clips with flattened segments in one undo step.
    final remove = angles.keys.toSet();
    final clips = [
      for (final c in session.clips)
        if (!remove.contains(c.id)) c,
      ...additions,
    ];
    session.commitProfessional(
      data,
      clips: clips,
      message: '已确认多机位展平并写入时间线（可撤销）',
    );
    multicamFlattenAwaitingConfirm = false;
    status('已确认多机位展平并写入时间线（可撤销）');
  }


  void _rebuildMulticamSession({bool commit = true}) {
    final plan = multicamSyncPlan;
    if (plan == null) return;
    final follow = multicamAudioFollowVideo;
    var sessionSwitch = const nle.MulticamAngleSwitcher().create(
      syncPlan: plan,
      initialAngleId: plan.angles.isEmpty ? 'A' : plan.angles.first.angleId,
      audioMode: follow
          ? nle.MulticamAudioMode.audioFollowVideo
          : nle.MulticamAudioMode.lockedMasterAudio,
      masterAudioAngleId: plan.angles.isEmpty ? null : plan.angles.first.angleId,
      editStartMs: plan.quality.commonOverlapStartMs,
      editEndMs: plan.quality.commonOverlapEndMs,
    );
    final known = {for (final angle in plan.angles) angle.angleId};
    if (!known.contains(multicamActiveAngleId) && plan.angles.isNotEmpty) {
      multicamActiveAngleId = plan.angles.first.angleId;
    }
    if (multicamActiveAngleId != (plan.angles.isEmpty ? 'A' : plan.angles.first.angleId)) {
      final mid =
          (plan.quality.commonOverlapStartMs +
              plan.quality.commonOverlapEndMs) ~/
          2;
      sessionSwitch = sessionSwitch.addSwitch(
        nle.MulticamSwitchPoint(atMs: mid, angleId: multicamActiveAngleId),
      );
    }
    multicamSwitchSession = sessionSwitch;
    if (!commit) return;
    final mode = follow ? 'audioFollowVideo' : 'lockedMasterAudio';
    multicamNote =
        '多机位切换：mode=$mode · active=$multicamActiveAngleId · '
        'switches=${sessionSwitch.switchPoints.length} · '
        'grade=${plan.quality.grade.name}';
    final d = Map<String, dynamic>.from(data);
    d['multicamSwitch'] = {
      'audioMode': mode,
      'active': multicamActiveAngleId,
      'switches': sessionSwitch.switchPoints.length,
    };
    // Preview only: do not write undo history.
    status(multicamNote!);
  }

  void flattenMulticamToTimeline() {
    if (projectMulticamAngles().isEmpty) {
      status('当前工程没有可展平的机位片段');
      return;
    }
    if (multicamSwitchSession == null) runMulticamSync();
    if (multicamSwitchSession == null) return;
    final flat = multicamSwitchSession!.flattenToTimeline();
    multicamFlattenedPlan = flat;
    multicamNote =
        '一键展平预览：audioMode=${flat.audioMode.name} · '
        'video=${flat.videoSegments.length} · audio=${flat.audioSegments.length} · '
        'switches=${flat.switchPoints.length} · duration=${flat.durationMs}ms'
        '${flat.masterAudioAngleId == null ? '' : ' · masterAudio=${flat.masterAudioAngleId}'}';
    final d = Map<String, dynamic>.from(data);
    d['multicamFlatten'] = {
      'audioMode': flat.audioMode.name,
      'video': flat.videoSegments.length,
      'audio': flat.audioSegments.length,
    };
    // Preview only: do not write undo history.
    multicamFlattenPreview = [
      for (final segment in flat.videoSegments)
        'video ${segment.angleId} ${segment.timelineStartMs}-${segment.timelineEndMs}ms',
      for (final segment in flat.audioSegments)
        'audio ${segment.angleId} ${segment.timelineStartMs}-${segment.timelineEndMs}ms',
    ];
    multicamFlattenAwaitingConfirm = true;
    status('${multicamNote!}；确认后写入时间线');
  }

  doc.CompoundClipManager _demoCompoundBase() => doc.CompoundClipManager(
    timeline: [
      doc.TimelineClip(
        id: 'c1',
        trackId: 'V1',
        startMs: 0,
        durationMs: 3000,
        name: 'A',
      ),
      doc.TimelineClip(
        id: 'c2',
        trackId: 'V1',
        startMs: 2000,
        durationMs: 3000,
        name: 'B',
      ),
      doc.TimelineClip(
        id: 'c3',
        trackId: 'V2',
        startMs: 500,
        durationMs: 2000,
        name: 'C',
      ),
    ],
  );

  void packCompoundClipPreview() {
    final packed = _demoCompoundBase().pack(
      itemIds: const ['c1', 'c2'],
      definitionId: 'cmp-demo',
      name: '访谈A',
      instanceId: 'inst-demo',
    );
    compoundClipManager = packed.manager;
    compoundPackResult = packed;
    compoundPropagateResult = null;
    compoundDecomposeResult = null;
    compoundCycleDetected = false;
    compoundCyclePath = const [];
    compoundClipNote =
        '复合片段打包：definition=${packed.definition.id} · '
        'instance=${packed.instance.instanceId} · '
        'members=${packed.definition.members.length} · '
        'envelope=${packed.definition.envelopeDurationMs}ms · '
        'timeline=${packed.manager.timeline.length}';
    final d = Map<String, dynamic>.from(data);
    d['compoundClip'] = {
      'action': 'pack',
      'definition': packed.definition.id,
      'envelope': packed.definition.envelopeDurationMs,
    };
    // Preview only: do not write undo history.
    status(compoundClipNote!);
  }

  void stepInCompoundClipPreview() {
    if (compoundClipManager == null ||
        !compoundClipManager!.definitions.containsKey('cmp-demo')) {
      packCompoundClipPreview();
    }
    final result = compoundClipManager!.stepInEdit(
      compoundClipId: 'cmp-demo',
      members: [
        doc.TimelineClip(
          id: 'c1',
          trackId: 'V1',
          startMs: 0,
          durationMs: 1200,
          name: 'A',
        ),
      ],
    );
    compoundClipManager = result.manager;
    compoundPropagateResult = result;
    compoundClipNote =
        '步入编辑传播：revision=${result.definition.revision} · '
        'affected=${result.affectedInstances.length} · '
        'warnings=${result.warnings.length} · '
        'envelope=${result.definition.envelopeDurationMs}ms';
    final d = Map<String, dynamic>.from(data);
    d['compoundClip'] = {
      'action': 'stepIn',
      'revision': result.definition.revision,
      'warnings': result.warnings.length,
    };
    // Preview only: do not write undo history.
    status(compoundClipNote!);
  }

  void decomposeCompoundClipPreview() {
    if (compoundClipManager == null ||
        compoundClipManager!.instanceById('inst-demo') == null) {
      packCompoundClipPreview();
    }
    final result = compoundClipManager!.decomposeInPlace(
      instanceId: 'inst-demo',
    );
    compoundClipManager = result.manager;
    compoundDecomposeResult = result;
    compoundClipNote =
        '就地分解：instance=${result.instanceId} · '
        'expanded=${result.expandedItems.length} · '
        'timeline=${result.manager.timeline.length} · '
        'recursive=${result.recursive}';
    final d = Map<String, dynamic>.from(data);
    d['compoundClip'] = {
      'action': 'decompose',
      'expanded': result.expandedItems.length,
      'timeline': result.manager.timeline.length,
    };
    // Preview only: do not write undo history.
    status(compoundClipNote!);
  }

  void probeCompoundClipCycle() {
    try {
      final packed = _demoCompoundBase().pack(
        itemIds: const ['c1', 'c2'],
        definitionId: 'cmp-demo',
        name: '访谈A',
        instanceId: 'inst-demo',
      );
      packed.manager.addMember(
        compoundClipId: 'cmp-demo',
        member: doc.NestedTimelineRef(
          instanceId: 'self-ref',
          compoundClipId: 'cmp-demo',
          timelineStartMs: packed.definition.envelopeDurationMs,
          trackId: 'V1',
          sourceInMs: 0,
          sourceOutMs: packed.definition.envelopeDurationMs,
          syncedRevision: packed.definition.revision,
        ),
      );
      compoundCycleDetected = false;
      compoundCyclePath = const [];
      compoundClipNote = '循环嵌套检测：未发现循环';
    } on doc.CompoundClipException catch (e) {
      compoundCycleDetected = e.code == doc.CompoundClipCodes.cycleDetected;
      compoundCyclePath = List<String>.from(e.cyclePath);
      compoundClipNote =
          '循环嵌套检测：code=${e.code} · path=${e.cyclePath.join(' -> ')}';
    }
    final d = Map<String, dynamic>.from(data);
    d['compoundClip'] = {
      'action': 'cycle',
      'detected': compoundCycleDetected,
      'path': compoundCyclePath,
    };
    // Preview only: do not write undo history.
    status(compoundClipNote!);
  }

  exchange.InterchangeRoundtripFormat _roundtripFormatById(String id) =>
      switch (id) {
        'otio' => exchange.InterchangeRoundtripFormat.otio,
        'edl' => exchange.InterchangeRoundtripFormat.edl,
        _ => exchange.InterchangeRoundtripFormat.fcpxml,
      };

  void setInterchangeRoundtripFormat(String id) {
    interchangeRoundtripFormatId = id;
    interchangeRoundtripProfile = exchange
        .InterchangeRoundtripProfile.forFormat(_roundtripFormatById(id));
    status('工程交换格式：$id');
  }

  void runInterchangeRoundtripAudit() {
    final format = _roundtripFormatById(interchangeRoundtripFormatId);
    final profile = exchange.InterchangeRoundtripProfile.forFormat(format);
    interchangeRoundtripProfile = profile;
    // Modest deterministic stress size keeps the workbench interactive
    // while still exercising real codec round-trips and EDL limitations.
    final report = const exchange.RoundtripStressRunner().run(
      exchange.RoundtripStressConfig(
        formats: [format],
        clipCount: 24,
        videoTrackCount: 2,
        audioTrackCount: 1,
        captionTrackCount: 1,
        markerCount: 8,
        subtitleCount: 10,
        speedRampCount: 2,
        nestedReferenceCount: 2,
        seed: 12,
      ),
    );
    interchangeRoundtripReport = report;
    final warningPreview = report.warnings
        .take(2)
        .map((w) => '${w.messageZh} / ${w.messageEn}')
        .join(' · ');
    interchangeRoundtripNote =
        'Round-Trip 审计：format=${format.name} · '
        'passed=${report.passed} · '
        'driftBudget=${report.frameDrift.maxFrameDriftFrames} · '
        'maxDrift=${report.frameDrift.maxDriftFrames} · '
        'withinBudget=${report.frameDrift.withinDriftBudget} · '
        'degraded=${report.degradedItems.length} · '
        'missing=${report.missingItems.length} · '
        'warnings=${report.warnings.length}'
        '${warningPreview.isEmpty ? '' : ' · $warningPreview'}';
    // D7 / P-028: synthetic roundtrip stress audit does NOT write into Undo/Redo history.
    status(interchangeRoundtripNote!);
  }

  static const _audioFxPlanner = audio.AudioFxChainPlanner();
  static const _snapshotDiffEngine = doc.ProjectSnapshotDiffEngine();
  static const _crashRecoveryPlanner = doc.CrashRecoveryPlanner();

  void setAudioFxPresetId(String id) {
    audioFxPresetId = id;
    compileAudioFxChain();
  }

  void setAudioFxStageBypass(String kind, bool bypass) {
    audioFxStageBypass[kind] = bypass;
    compileAudioFxChain();
  }

  audio.AudioFxStage _stageWithBypass(audio.AudioFxStage stage) {
    final bypass = audioFxStageBypass[stage.kind.id] ?? false;
    return switch (stage) {
      audio.EqAudioFxStage(:final eq) => audio.EqAudioFxStage(
        eq.copyWith(bypass: bypass),
      ),
      audio.GateAudioFxStage(:final gate) => audio.GateAudioFxStage(
        gate.copyWith(bypass: bypass),
      ),
      audio.CompressorAudioFxStage(:final compressor) =>
        audio.CompressorAudioFxStage(compressor.copyWith(bypass: bypass)),
      audio.DeEsserAudioFxStage(:final deesser) => audio.DeEsserAudioFxStage(
        deesser.copyWith(bypass: bypass),
      ),
      audio.LimiterAudioFxStage(:final limiter) => audio.LimiterAudioFxStage(
        limiter.copyWith(bypass: bypass),
      ),
    };
  }

  void compileAudioFxChain() {
    final preset = audio.AudioFxPreset.fromId(audioFxPresetId);
    final base = audio.AudioFxChainSpec.preset(preset);
    final spec = base.copyWith(
      stages: [for (final stage in base.stages) _stageWithBypass(stage)],
    );
    final compiled = _audioFxPlanner.compile(spec);
    audioFxCompiled = compiled;
    audioFxChainNote =
        '效果链：preset=${preset.id} · name=${preset.nameEn} · '
        'bypassed=${compiled.bypassed} · stages=${spec.stages.length} · '
        'active=${compiled.activeFilters.length} · '
        'graph=${compiled.filterGraph}';
    final d = Map<String, dynamic>.from(data);
    d['audioFxChain'] = {
      'presetId': preset.id,
      'bypassed': compiled.bypassed,
      'filterGraph': compiled.filterGraph,
      'activeFilters': compiled.activeFilters.length,
    };
    session.commitProfessional(d, message: '已编译音频动态效果链');
    status(audioFxChainNote!);
  }

  void setVectorMaskKind(String id) {
    vectorMaskKindId = id;
    previewVectorMask();
  }

  void setMaskBooleanOp(String id) {
    maskBooleanOpId = id;
    previewVectorMask();
  }

  void setVectorMaskFeatherEnabled(bool enabled) {
    vectorMaskFeatherEnabled = enabled;
    previewVectorMask();
  }

  void setVectorMaskInvert(bool invert) {
    vectorMaskInvert = invert;
    previewVectorMask();
  }

  motion.MaskBooleanOp _maskBooleanOpById(String id) => switch (id) {
    'subtract' => motion.MaskBooleanOp.subtract,
    'intersect' => motion.MaskBooleanOp.intersect,
    _ => motion.MaskBooleanOp.add,
  };

  motion.VectorMaskShape _demoPrimaryMask() {
    final feather = vectorMaskFeatherEnabled ? 0.05 : 0.0;
    final invert = vectorMaskInvert;
    return switch (vectorMaskKindId) {
      'ellipse' => motion.VectorMaskShape.ellipse(
        id: 'mask-ellipse',
        centerX: 0.4,
        centerY: 0.5,
        radiusX: 0.18,
        radiusY: 0.16,
        feather: feather,
        invert: invert,
      ),
      'cubicBezierPath' => motion.VectorMaskShape.cubicBezierPath(
        id: 'mask-bezier',
        knots: [
          motion.BezierKnot.corner(0.30, 0.28),
          motion.BezierKnot.corner(0.58, 0.32),
          motion.BezierKnot.corner(0.54, 0.62),
          motion.BezierKnot.corner(0.28, 0.58),
        ],
        feather: feather,
        invert: invert,
      ),
      _ => motion.VectorMaskShape.rectangle(
        id: 'mask-rect',
        x: 0.25,
        y: 0.30,
        width: 0.30,
        height: 0.28,
        feather: feather,
        invert: invert,
      ),
    };
  }

  void previewVectorMask() {
    final primary = _demoPrimaryMask();
    final hole = motion.VectorMaskShape.ellipse(
      id: 'mask-secondary',
      centerX: 0.42,
      centerY: 0.48,
      radiusX: 0.08,
      radiusY: 0.08,
      feather: vectorMaskFeatherEnabled ? 0.02 : 0.0,
    );
    final op = _maskBooleanOpById(maskBooleanOpId);
    final stack = motion.VectorMaskStack([
      motion.VectorMaskLayer(shape: primary),
      motion.VectorMaskLayer(shape: hole, op: op),
    ]);
    final keys = [
      motion.MaskTrackKeyframe(timeMs: 0, centerX: 0.40, centerY: 0.50),
      motion.MaskTrackKeyframe(timeMs: 1000, centerX: 0.60, centerY: 0.50),
    ];
    final planner = motion.TrackedMaskPlanner.forStack(
      stack: stack,
      keyframes: keys,
      referenceTimeMs: 0,
    );
    final evaluated = planner.evaluate(500);
    vectorMaskShape = primary;
    vectorMaskStack = stack;
    trackedMaskPlanner = planner;
    trackedMaskEvaluation = evaluated;
    final mid = stack.sampleAlpha(0.42, 0.48);
    vectorMaskNote =
        '矢量蒙版：kind=${primary.kind.name} · op=${op.name} · '
        'feather=$vectorMaskFeatherEnabled · invert=$vectorMaskInvert · '
        'midAlpha=${mid.toStringAsFixed(3)} · '
        'followCenter=${evaluated.centerX.toStringAsFixed(3)},'
        '${evaluated.centerY.toStringAsFixed(3)} · '
        'clamped=${evaluated.clampedToFrame}';
    final d = Map<String, dynamic>.from(data);
    d['vectorMask'] = {
      'kind': primary.kind.name,
      'op': op.name,
      'feather': vectorMaskFeatherEnabled,
      'invert': vectorMaskInvert,
      'followCenterX': evaluated.centerX,
      'followCenterY': evaluated.centerY,
    };
    // D3: Phase 13 demo mask preview stays out of undo history.
    status(vectorMaskNote!);
  }

  void setKeyframeEasing(String id) {
    keyframeEasingId = id;
    evaluateKeyframeCurve();
  }

  void setKeyframeProgress(double progress) {
    keyframeProgress = progress.clamp(0.0, 1.0);
    evaluateKeyframeCurve();
  }

  void evaluateKeyframeCurve() {
    final stored = storedMotionCurve();
    if (stored == null || stored.keys.isEmpty) {
      keyframeCurveTrack = null;
      keyframeEvaluatedValue = null;
      keyframeEvaluatedSpeed = null;
      keyframeCurveNote =
          '无关键帧：当前选中片段的 $selectedMotionProperty 没有已保存的动效曲线';
      status(keyframeCurveNote!);
      return;
    }
    final start = stored.keys.first.time;
    final end = stored.keys.last.time;
    final span = math.max(end - start, 0.0);
    final time = start + span * keyframeProgress;
    const evaluator = motion.KeyframeEvaluator();
    final value = evaluator.evaluate(stored, time);
    keyframeEvaluatedValue = value;
    keyframeEvaluatedSpeed = stored.keys.length < 2
        ? 0
        : evaluator.speed(stored, time);
    keyframeCurveNote =
        '关键帧曲线：clip=$clipId · property=$selectedMotionProperty · '
        'keys=${stored.keys.length} · progress=$keyframeProgress · '
        'time=${time.toStringAsFixed(4)} · value=${value.toStringAsFixed(4)} · '
        'speed=${keyframeEvaluatedSpeed!.toStringAsFixed(4)}/s';
    status(keyframeCurveNote!);
  }

  doc.ProjectSnapshotRecord _recoverySnapshot({
    required String snapshotId,
    required int revision,
    required int createdAtMs,
    String label = '',
    List<doc.SnapshotClip>? clips,
    List<doc.SnapshotCaption>? captions,
    List<doc.SnapshotMarker>? markers,
    Map<String, Object?> metadata = const {'title': 'Demo', 'fps': 30},
  }) {
    return doc.ProjectSnapshotRecord(
      snapshotId: snapshotId,
      projectId: 'proj-demo',
      revision: revision,
      createdAtMs: createdAtMs,
      label: label,
      clips:
          clips ??
          [
            doc.SnapshotClip(
              id: 'clip-a',
              trackId: 'track-v',
              startMs: 0,
              durationMs: 2000,
              name: 'A',
            ),
          ],
      captions:
          captions ??
          [
            doc.SnapshotCaption(
              id: 'cap-a',
              startMs: 0,
              endMs: 800,
              text: 'Hello',
              trackId: 'track-c',
              language: 'en',
            ),
          ],
      markers:
          markers ??
          [doc.SnapshotMarker(id: 'mk-a', timeMs: 400, name: 'Beat')],
      tracks: [
        doc.SnapshotTrack(
          id: 'track-v',
          name: 'Video',
          type: 'video',
          index: 0,
        ),
        doc.SnapshotTrack(
          id: 'track-c',
          name: 'Captions',
          type: 'caption',
          index: 1,
        ),
      ],
      metadata: metadata,
    );
  }

  void runProjectSnapshotDiff() {
    final base = _recoverySnapshot(
      snapshotId: 'snap-base',
      revision: 1,
      createdAtMs: 100,
    );
    final target = _recoverySnapshot(
      snapshotId: 'snap-target',
      revision: 2,
      createdAtMs: 200,
      label: 'dirty',
      clips: [
        doc.SnapshotClip(
          id: 'clip-a',
          trackId: 'track-v',
          startMs: 0,
          durationMs: 2000,
          name: 'A',
        ),
        doc.SnapshotClip(
          id: 'clip-b',
          trackId: 'track-v',
          startMs: 2000,
          durationMs: 1500,
          name: 'B',
        ),
      ],
      captions: [
        doc.SnapshotCaption(
          id: 'cap-a',
          startMs: 0,
          endMs: 800,
          text: 'Hello world',
          trackId: 'track-c',
          language: 'en',
        ),
      ],
      markers: const [],
      metadata: const {'title': 'Dirty', 'fps': 30},
    );
    final diff = _snapshotDiffEngine.diff(base, target);
    projectSnapshotDiff = diff;
    snapshotRecoveryNote =
        '快照对比：added=${diff.stats.added} · removed=${diff.stats.removed} · '
        'modified=${diff.stats.modified} · total=${diff.stats.totalChanges} · '
        'hash=${diff.canonicalHash}';
    // D7 / P-028: snapshot diff preview does NOT write into Undo/Redo history.
    status(snapshotRecoveryNote!);
  }

  doc.ProjectSnapshotRecord _snapshotFromAutosaveRecord(
    WorkbenchAutosaveRecord record,
  ) {
    final projectId = session.boundDraftId ?? 'workbench';
    final rawClips = record.projectJson['clips'];
    final clips = <doc.SnapshotClip>[];
    if (rawClips is List) {
      for (final item in rawClips) {
        if (item is Map) {
          final startUs = (item['startUs'] as num?)?.toInt() ?? 0;
          final endUs = (item['endUs'] as num?)?.toInt() ?? startUs;
          clips.add(
            doc.SnapshotClip(
              id: item['id']?.toString() ?? 'clip',
              trackId: item['trackId']?.toString() ?? 'v1',
              startMs: startUs ~/ 1000,
              durationMs: math.max(1, (endUs - startUs) ~/ 1000),
              name: item['label']?.toString() ?? '',
            ),
          );
        }
      }
    }
    return _recoverySnapshot(
      snapshotId: record.id,
      revision: record.sequence,
      createdAtMs: record.savedAtMs,
      label: record.label,
      clips: clips,
      captions: const [],
      markers: const [],
      metadata: {'projectId': projectId, 'label': record.label},
    );
  }

  doc.ProjectSnapshotRecord _currentLiveDirtySnapshot() {
    final projectId = session.boundDraftId ?? 'workbench';
    final clips = [
      for (final c in session.clips)
        doc.SnapshotClip(
          id: c.id,
          trackId: c.trackId,
          startMs: c.startUs ~/ 1000,
          durationMs: math.max(1, c.durationUs ~/ 1000),
          name: c.label,
        ),
    ];
    return _recoverySnapshot(
      snapshotId: 'live-${session.projectRevision}',
      revision: session.projectRevision,
      createdAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      label: 'current',
      clips: clips,
      captions: const [],
      markers: const [],
      metadata: {'projectId': projectId},
    );
  }

  /// D7 / P-028: reads real autosave records for the current project (no demo
  /// snap-ok entries) and does NOT write into Undo/Redo history.
  void runCrashRecoveryPlan() {
    if (session.autosaveRecoveryUnavailable) {
      crashRecoveryPlan = null;
      final reason = session.autosaveRecoveryUnavailableReason ?? '浏览器站点数据已清理或存储配额不足';
      snapshotRecoveryNote = '恢复记录不可用：$reason';
      status(snapshotRecoveryNote!);
      return;
    }
    final records = session.autosaveRecords;
    if (records.isEmpty) {
      crashRecoveryPlan = null;
      snapshotRecoveryNote = '崩溃恢复：当前工程暂无自动保存记录（空态）';
      status(snapshotRecoveryNote!);
      return;
    }
    final journal = <Object>[
      for (final rec in records)
        doc.encodeAutosaveJournalEntry(
          entryId: 'entry-${rec.id}',
          sequence: rec.sequence,
          savedAtMs: rec.savedAtMs,
          snapshot: _snapshotFromAutosaveRecord(rec),
        ),
    ];
    final plan = _crashRecoveryPlanner.plan(
      journal: journal,
      currentDirtyState: _currentLiveDirtySnapshot(),
    );
    crashRecoveryPlan = plan;
    snapshotRecoveryNote =
        '崩溃恢复（真实自动保存记录）：outcome=${plan.outcome.name} · '
        'recoverable=${plan.isRecoverable} · '
        'valid=${plan.validCount} · truncated=${plan.truncatedCount} · '
        'corrupted=${plan.corruptedCount} · '
        'recovery=${plan.recoverySnapshot?.snapshotId} · '
        '${plan.summaryZh}';
    status(snapshotRecoveryNote!);
  }

  /// Loads a user-selected real autosave snapshot via normal project loading.
  bool restoreAutosaveRecord(String recordId) {
    WorkbenchAutosaveRecord? target;
    for (final rec in session.autosaveRecords) {
      if (rec.id == recordId) {
        target = rec;
        break;
      }
    }
    if (target == null) {
      snapshotRecoveryNote = '未找到自动保存记录：$recordId';
      status(snapshotRecoveryNote!);
      return false;
    }
    final ok = session.restoreProjectJsonUndoable(target.projectJson);
    if (!ok) {
      snapshotRecoveryNote = '自动保存快照损坏，未恢复：${target.id}';
      status(snapshotRecoveryNote!);
      return false;
    }
    snapshotRecoveryNote = '已恢复自动保存快照：${target.label}（${target.id}）';
    status(snapshotRecoveryNote!);
    return true;
  }

  static const _retimePlanner = nle.SpeedRampRetimePlanner();
  static const _titleEvaluator = motion.KineticTitleEvaluator();

  void setRetimePreset(String id) {
    retimePresetId = id;
    compileSpeedRampRetime();
  }

  void compileSpeedRampRetime() {
    const sourceDurationSec = 2.0;
    const sourceFps = 30.0;
    late final nle.SpeedRampRetimeSpec spec;
    switch (retimePresetId) {
      case 'fast-nearest':
        spec = nle.SpeedRampRetimeSpec.seconds(
          sourceDurationSec: sourceDurationSec,
          sourceFps: sourceFps,
          targetFps: sourceFps,
          curve: nle.SpeedRampCurve.constant(2.0),
          interpMode: nle.RetimeFrameInterpMode.nearest,
        );
      case 'freeze':
        spec = nle.SpeedRampRetimeSpec.seconds(
          sourceDurationSec: sourceDurationSec,
          sourceFps: sourceFps,
          targetFps: sourceFps,
          curve: nle.SpeedRampCurve.constant(1.0),
          interpMode: nle.RetimeFrameInterpMode.nearest,
          freezeSegments: [
            nle.FreezeFrameSegment.seconds(
              sourceTimeSec: 1.0,
              holdDurationSec: 0.5,
            ),
          ],
        );
      case 'reverse':
        spec = nle.SpeedRampRetimeSpec.seconds(
          sourceDurationSec: sourceDurationSec,
          sourceFps: sourceFps,
          targetFps: sourceFps,
          curve: nle.SpeedRampCurve.constant(1.0),
          interpMode: nle.RetimeFrameInterpMode.nearest,
          reverseSegments: [
            nle.ReverseSegment.seconds(
              sourceStartSec: 0,
              sourceEndSec: sourceDurationSec,
            ),
          ],
        );
      default:
        retimePresetId = 'slow-optical';
        spec = nle.SpeedRampRetimeSpec.seconds(
          sourceDurationSec: sourceDurationSec,
          sourceFps: sourceFps,
          targetFps: sourceFps,
          curve: nle.SpeedRampCurve.constant(0.5),
          interpMode: nle.RetimeFrameInterpMode.opticalFlow,
        );
    }
    final plan = _retimePlanner.compile(spec);
    retimePlan = plan;
    retimeNote =
        '变速规划：preset=$retimePresetId · speed=${plan.averageSpeed.toStringAsFixed(3)} · '
        'duration=${plan.outputDurationSec.toStringAsFixed(3)}s · '
        'interp=${plan.spec.interpMode.name} · '
        'vf=${plan.videoFilterGraph} · af=${plan.audioFilterGraph}';
    final d = Map<String, dynamic>.from(data);
    d['speedRampRetime'] = {
      'presetId': retimePresetId,
      'outputDurationSec': plan.outputDurationSec,
      'interpMode': plan.spec.interpMode.name,
      'videoFilterGraph': plan.videoFilterGraph,
      'audioFilterGraph': plan.audioFilterGraph,
    };
    // D3: Phase 14 demo planner stays out of undo history.
    status(retimeNote!);
  }

  void setSecondaryQualifier(String id) {
    secondaryQualifierId = id;
    previewSecondaryGrade();
  }

  void setPowerWindowType(String id) {
    powerWindowTypeId = id;
    previewSecondaryGrade();
  }

  void setSecondaryCombine(String id) {
    secondaryCombineId = id;
    previewSecondaryGrade();
  }

  void setSecondaryInvert(bool invert) {
    secondaryInvert = invert;
    previewSecondaryGrade();
  }

  color.HslQualifierSpec _secondaryQualifier() {
    final invert = secondaryInvert;
    return switch (secondaryQualifierId) {
      'sky' => color.HslQualifierSpec(
        hueCenterDeg: 210,
        hueWidthDeg: 50,
        hueSoftnessDeg: 12,
        satCenter: 0.45,
        satWidth: 0.7,
        satSoftness: 0.08,
        lumaCenter: 0.55,
        lumaWidth: 0.7,
        lumaSoftness: 0.08,
        invert: invert,
      ),
      'foliage' => color.HslQualifierSpec(
        hueCenterDeg: 120,
        hueWidthDeg: 50,
        hueSoftnessDeg: 12,
        satCenter: 0.45,
        satWidth: 0.7,
        satSoftness: 0.08,
        lumaCenter: 0.45,
        lumaWidth: 0.7,
        lumaSoftness: 0.08,
        invert: invert,
      ),
      'full' => color.HslQualifierSpec(invert: invert),
      _ => color.HslQualifierSpec(
        hueCenterDeg: 30,
        hueWidthDeg: 50,
        hueSoftnessDeg: 12,
        satCenter: 0.4,
        satWidth: 0.55,
        satSoftness: 0.08,
        lumaCenter: 0.55,
        lumaWidth: 0.6,
        lumaSoftness: 0.08,
        invert: invert,
      ),
    };
  }

  color.PowerWindowSpec _secondaryWindow() {
    final invert = secondaryInvert;
    return switch (powerWindowTypeId) {
      'linear' => color.PowerWindowSpec.linearGradient(
        centerX: 0.5,
        centerY: 0.5,
        rotationDeg: 0,
        feather: 0.12,
        invert: invert,
      ),
      'polygon' => color.PowerWindowSpec.polygon(
        vertices: [
          color.PowerWindowVertex(x: 0.25, y: 0.25),
          color.PowerWindowVertex(x: 0.75, y: 0.25),
          color.PowerWindowVertex(x: 0.75, y: 0.75),
          color.PowerWindowVertex(x: 0.25, y: 0.75),
        ],
        feather: 0.04,
        invert: invert,
      ),
      _ => color.PowerWindowSpec.circle(
        centerX: 0.5,
        centerY: 0.5,
        radius: 0.35,
        aspectRatio: 1.2,
        feather: 0.08,
        invert: invert,
      ),
    };
  }

  void previewSecondaryGrade() {
    if (secondaryQualifierId != 'skin' &&
        secondaryQualifierId != 'sky' &&
        secondaryQualifierId != 'foliage' &&
        secondaryQualifierId != 'full') {
      secondaryQualifierId = 'skin';
    }
    if (powerWindowTypeId != 'circle' &&
        powerWindowTypeId != 'linear' &&
        powerWindowTypeId != 'polygon') {
      powerWindowTypeId = 'circle';
    }
    final combine = switch (secondaryCombineId) {
      'or' => color.QualifierCombineMode.or,
      'subtract' => color.QualifierCombineMode.subtract,
      _ => color.QualifierCombineMode.and,
    };
    secondaryCombineId = combine.name;
    final node = color.SecondaryColorGradeNode(
      qualifier: _secondaryQualifier(),
      window: _secondaryWindow(),
      combineMode: combine,
      adjustment: color.SecondaryGradeAdjustment(
        hueShiftDeg: 12,
        saturation: 1.15,
        lumaOffset: 0.04,
        temperature: 0.08,
        mix: 1,
      ),
    );
    // Mid-skin sample at the window centre — high mask for the skin preset.
    const sampleR = 0.72,
        sampleG = 0.54,
        sampleB = 0.45,
        sampleX = 0.5,
        sampleY = 0.5;
    final result = node.applyToPixel(
      sampleR,
      sampleG,
      sampleB,
      sampleX,
      sampleY,
    );
    secondaryGradeNode = node;
    secondaryGradeSample = result;
    secondaryMaskAlpha = result.maskAlpha;
    secondaryGradeNote =
        '二级调色：qualifier=$secondaryQualifierId · window=$powerWindowTypeId · '
        'combine=${combine.name} · invert=$secondaryInvert · '
        'mask=${result.maskAlpha.toStringAsFixed(3)} · '
        'rgb=${result.r.toStringAsFixed(3)},${result.g.toStringAsFixed(3)},${result.b.toStringAsFixed(3)}';
    final d = Map<String, dynamic>.from(data);
    d['secondaryGrade'] = {
      'qualifierId': secondaryQualifierId,
      'windowType': powerWindowTypeId,
      'combineMode': combine.name,
      'invert': secondaryInvert,
      'maskAlpha': result.maskAlpha,
    };
    session.commitProfessional(d, message: '已预览局部二级调色');
    status(secondaryGradeNote!);
  }

  void setKineticTitleTemplate(String id) {
    kineticTitleTemplateId = id;
    evaluateKineticTitle();
  }

  void setKineticTitleAspect(String id) {
    kineticTitleAspectId = id;
    evaluateKineticTitle();
  }

  void setKineticTitleStagger(String id) {
    kineticTitleStaggerId = id;
    evaluateKineticTitle();
  }

  void setKineticTitleProgress(double progress) {
    kineticTitleProgress = progress;
    evaluateKineticTitle();
  }

  void evaluateKineticTitle() {
    final template = motion.KineticTitleTemplate.byId(kineticTitleTemplateId);
    final aspect = switch (kineticTitleAspectId) {
      '9x16' => motion.TitleAspectRatioPreset.portrait9x16,
      '1x1' => motion.TitleAspectRatioPreset.square1x1,
      _ => motion.TitleAspectRatioPreset.landscape16x9,
    };
    kineticTitleAspectId = switch (aspect) {
      motion.TitleAspectRatioPreset.portrait9x16 => '9x16',
      motion.TitleAspectRatioPreset.square1x1 => '1x1',
      motion.TitleAspectRatioPreset.landscape16x9 => '16x9',
    };
    final stagger = kineticTitleStaggerId == 'word'
        ? motion.TitleStaggerUnit.word
        : motion.TitleStaggerUnit.glyph;
    kineticTitleStaggerId = stagger.name;
    final timeUs = (template.totalDurationUs * kineticTitleProgress).round();
    final frame = _titleEvaluator.evaluate(
      template: template,
      text: kineticTitleDemoText,
      timeUs: timeUs,
      staggerUnit: stagger,
      aspectRatio: aspect,
    );
    kineticTitleFrame = frame;
    final visible = frame.units.where((unit) => unit.visible).length;
    kineticTitleNote =
        '动态标题：template=${frame.templateId} · name=${template.displayNameZh} · '
        'progress=$kineticTitleProgress · phase=${frame.phase.name} · '
        'stagger=${frame.staggerUnit.name} · aspect=${frame.aspectRatio.name} · '
        'units=${frame.units.length} · visible=$visible · '
        'anchor=${frame.clampedAnchorX.toStringAsFixed(3)},${frame.clampedAnchorY.toStringAsFixed(3)} · '
        'clamped=${frame.wasAnchorClampedToSafeArea}';
    final d = Map<String, dynamic>.from(data);
    d['kineticTitle'] = {
      'templateId': frame.templateId,
      'progress': kineticTitleProgress,
      'phase': frame.phase.name,
      'unitCount': frame.units.length,
      'aspectRatio': frame.aspectRatio.name,
    };
    session.commitProfessional(d, message: '已求值动态标题动画');
    status(kineticTitleNote!);
  }

  List<doc.ReviewCommentThread> get reviewFilteredThreads {
    final manager = reviewChecklist;
    if (manager == null) return const [];
    return switch (reviewFilterStatusId) {
      'open' => manager.filter(status: doc.ReviewCommentStatus.open),
      'resolved' => manager.filter(status: doc.ReviewCommentStatus.resolved),
      'unresolved' => manager.filter(
        statuses: [
          doc.ReviewCommentStatus.open,
          doc.ReviewCommentStatus.inProgress,
        ],
      ),
      _ => manager.filter(),
    };
  }

  void _publishReviewNote(String action) {
    final manager = reviewChecklist!;
    final stats = manager.stats();
    final filtered = reviewFilteredThreads;
    reviewNote =
        '审片清单：action=$action · filter=$reviewFilterStatusId · '
        'shown=${filtered.length} · total=${stats.total} · '
        'unresolved=${stats.unresolvedCount} · resolved=${stats.resolvedCount} · '
        'hash=${manager.canonicalHash}';
    if (reviewChecklistExportPreview != null && reviewExportKind != null) {
      reviewNote = '$reviewNote · export=$reviewExportKind';
    }
    final d = Map<String, dynamic>.from(data);
    d['reviewChecklist'] = {
      'filter': reviewFilterStatusId,
      'total': stats.total,
      'unresolved': stats.unresolvedCount,
      'hash': manager.canonicalHash,
      'exportKind': reviewExportKind,
    };
    session.commitProfessional(d, message: '已更新时间码评审批注');
    status(reviewNote!);
  }

  doc.ReviewChecklistManager _demoReviewChecklist() {
    final logo = doc.ReviewCommentThread(
      threadId: 'thread-logo',
      rootComment: doc.ReviewCommentItem(
        commentId: 'c-logo',
        authorId: 'alice',
        authorName: 'Alice',
        body: '请检查 Logo。',
        createdAtMs: 1700000000000,
        startMs: 10000,
        annotationPoint: doc.NormalizedAnnotationPoint(x: 0.72, y: 0.18),
      ),
    );
    final audioThread = doc.ReviewCommentThread(
      threadId: 'thread-audio',
      rootComment: doc.ReviewCommentItem(
        commentId: 'c-audio',
        authorId: 'bob',
        authorName: 'Bob',
        body: '对白太轻。',
        createdAtMs: 1700000001000,
        startMs: 20000,
        endMs: 25000,
      ),
      status: doc.ReviewCommentStatus.inProgress,
    );
    return doc.ReviewChecklistManager(
      projectId: 'proj-demo',
      title: 'Feature Cut v3',
      fps: 24,
      threads: [logo, audioThread],
    );
  }

  void seedReviewChecklist() {
    reviewChecklist = _demoReviewChecklist();
    reviewExportKind = null;
    reviewChecklistExportPreview = null;
    reviewFilterStatusId = 'all';
    _publishReviewNote('seed');
  }

  void addReviewComment() {
    var manager = reviewChecklist ?? _demoReviewChecklist();
    if (manager.threadById('thread-added') != null) {
      reviewChecklist = manager;
      _publishReviewNote('add-exists');
      return;
    }
    manager = manager.addThread(
      doc.ReviewCommentThread(
        threadId: 'thread-added',
        rootComment: doc.ReviewCommentItem(
          commentId: 'c-added',
          authorId: 'carol',
          authorName: 'Carol',
          body: '字幕出安全区。',
          createdAtMs: 1700000002000,
          startMs: 32000,
          endMs: 36000,
        ),
      ),
    );
    reviewChecklist = manager;
    _publishReviewNote('add');
  }

  void resolveReviewComment() {
    var manager = reviewChecklist ?? _demoReviewChecklist();
    final target =
        manager.threadById('thread-logo') ??
        manager.threads
            .where((thread) => thread.status.isUnresolved)
            .firstOrNull;
    if (target == null) {
      reviewChecklist = manager;
      _publishReviewNote('resolve-none');
      return;
    }
    if (target.status.isClosed) {
      reviewChecklist = manager;
      _publishReviewNote('resolve-already');
      return;
    }
    reviewChecklist = manager.transitionThread(
      target.threadId,
      doc.ReviewCommentStatus.resolved,
      actorId: 'alice',
      actorName: 'Alice',
      atMs: 1700000005000,
      note: '已在工作台标记解决',
    );
    _publishReviewNote('resolve');
  }

  void setReviewFilter(String id) {
    reviewFilterStatusId = id;
    reviewChecklist ??= _demoReviewChecklist();
    _publishReviewNote('filter');
  }

  void exportReviewChecklist(String kind) {
    final manager = reviewChecklist ?? _demoReviewChecklist();
    reviewChecklist = manager;
    final preview = switch (kind) {
      'csv' => manager.exportCsv(),
      'edl' => manager.exportEdl(),
      _ => manager.exportMarkdown(),
    };
    reviewExportKind = kind == 'csv' || kind == 'edl' ? kind : 'markdown';
    reviewChecklistExportPreview = preview;
    _publishReviewNote('export');
  }

  void setAutoDuckPreset(String id) {
    autoDuckPresetId = id;
    compileAutoDucking();
  }

  void compileAutoDucking() {
    final preset = audio.AutoDuckingPreset.fromId(autoDuckPresetId);
    final spec = audio.AutoDuckingSpec.preset(preset);
    const musicDurationSec = 6.0;
    final plan = const audio.SidechainDuckingPlanner().plan(
      spec: spec,
      musicDurationSec: musicDurationSec,
      speechRegions: [audio.DuckingSpeechRegion(startSec: 1.5, endSec: 3.5)],
    );
    // Deterministic loudness fixture: dialogue stays above the ducked bed
    // so every catalogued preset still grades `pass`. Headroom follows the
    // planned duck amount.
    const dialogueDb = -8.0;
    const unduckedDb = -14.0;
    final duckedDb = unduckedDb - spec.duckAmountDb;
    final audit = const audio.DialogueMusicBalanceAuditor().audit(
      dialogueActiveLoudnessDb: dialogueDb,
      musicUnduckedLoudnessDb: unduckedDb,
      musicDuckedLoudnessDb: duckedDb,
      plan: plan,
    );
    autoDuckPlan = plan;
    autoDuckAudit = audit;
    autoDuckNote =
        '演示规划（固定 6.0 秒示例与 1.5–3.5 秒语音区间，不读取真实片段 PCM）· 侧链闪避：preset=${preset.id} · ${preset.nameZh} · '
        'duck=${spec.duckAmountDb.toStringAsFixed(1)}dB · '
        'headroom=${audit.duckingHeadroomDb.toStringAsFixed(1)}dB · '
        'snrDucked=${audit.snrDuckedDb.toStringAsFixed(1)}dB · '
        'status=${audit.status.id} · vf=${plan.sidechainFilterGraph}';
    final d = Map<String, dynamic>.from(data);
    d['autoDucking'] = {
      'presetId': preset.id,
      'duckAmountDb': spec.duckAmountDb,
      'headroomDb': audit.duckingHeadroomDb,
      'status': audit.status.id,
      'sidechainFilterGraph': plan.sidechainFilterGraph,
    };
    // D5: Phase 15 demo ducking stays out of undo history.
    status(autoDuckNote!);
  }

  void setFilmLookPreset(String id) {
    filmLookPresetId = id;
    previewFilmOpticalLook();
  }

  void previewFilmOpticalLook() {
    final preset = color.FilmStockLookPreset.byId(filmLookPresetId);
    final pipeline = color.OpticalLookPipeline.fromPreset(preset);
    final uniforms = pipeline.compileUniforms();
    // Mid-frame highlight sample so bloom / monochrome differences are visible.
    const srcR = 0.85, srcG = 0.55, srcB = 0.35;
    final sample = pipeline.evaluatePixel(srcR, srcG, srcB, u: 0.5, v: 0.5);
    filmLookPipeline = pipeline;
    filmLookSample = sample;
    filmLookUniformCount = uniforms.length;
    filmLookNote =
        '胶片光学：preset=${preset.id} · ${preset.nameZh} · '
        'uniforms=${uniforms.length} · '
        'src=($srcR,$srcG,$srcB) · '
        'out=(${sample.r.toStringAsFixed(3)},'
        '${sample.g.toStringAsFixed(3)},'
        '${sample.b.toStringAsFixed(3)}) · '
        'luma=${sample.rec709Luminance.toStringAsFixed(3)} · '
        'mono=${preset.monochromeMix.toStringAsFixed(2)}';
    final d = Map<String, dynamic>.from(data);
    d['filmOpticalLook'] = {
      'presetId': preset.id,
      'uniformCount': uniforms.length,
      'outR': sample.r,
      'outG': sample.g,
      'outB': sample.b,
    };
    session.commitProfessional(d, message: '已预览胶片与光学模拟');
    status(filmLookNote!);
  }

  void setCameraProgress(double progress) {
    cameraProgress = progress;
    evaluateCameraPath();
  }

  void setTransitionPreset(String id) {
    transitionPresetId = id;
    evaluateCameraPath();
  }

  void setTransitionProgress(double progress) {
    transitionProgress = progress;
    evaluateCameraPath();
  }

  void evaluateCameraPath() {
    const pathEndMs = 2000.0;
    final evaluator = motion.CameraPathEvaluator(
      keyframes: [
        motion.CameraRig3DKeyframe(
          timeMs: 0,
          interpolation: motion.CameraInterpolationMode.easeInOut,
        ),
        motion.CameraRig3DKeyframe(
          timeMs: 2000,
          x: 2,
          y: 0.5,
          z: -1,
          yawDeg: 30,
          interpolation: motion.CameraInterpolationMode.linear,
        ),
      ],
    );
    final evaluation = evaluator.evaluate(pathEndMs * cameraProgress);
    final preset = motion.TransitionShaderSpec.byId(transitionPresetId);
    final compiled = preset.compile(
      progress: transitionProgress,
      shutter: evaluator.shutter,
    );
    cameraEvaluation = evaluation;
    transitionUniforms = compiled;
    cameraNote =
        '3D 摄像机：t=${evaluation.timeMs.toStringAsFixed(0)}ms · '
        'pos=(${evaluation.x.toStringAsFixed(3)},'
        '${evaluation.y.toStringAsFixed(3)},'
        '${evaluation.z.toStringAsFixed(3)}) · '
        'yaw=${evaluation.yawDeg.toStringAsFixed(2)} · '
        'blur=${evaluation.motionBlurIntensity.toStringAsFixed(3)} · '
        'shutter=${evaluation.shutter.shutterAngleDeg.toStringAsFixed(0)}° · '
        '转场=${preset.id} · ${preset.nameZh} · '
        'progress=${compiled.progress.toStringAsFixed(2)} · '
        'uniforms=${compiled.uniforms.length} · '
        'mix=${compiled.uniforms['u_mix']!.toStringAsFixed(3)}';
    final d = Map<String, dynamic>.from(data);
    d['cameraTransition'] = {
      'timeMs': evaluation.timeMs,
      'x': evaluation.x,
      'y': evaluation.y,
      'z': evaluation.z,
      'motionBlurIntensity': evaluation.motionBlurIntensity,
      'transitionPresetId': preset.id,
      'transitionProgress': compiled.progress,
      'uniformCount': compiled.uniforms.length,
    };
    session.commitProfessional(d, message: '已求值 3D 摄像机与转场着色器');
    status(cameraNote!);
  }

  List<doc.SubtitleLocaleTrack> _demoSubtitleTracks() {
    const start = 0;
    const mid = 2000;
    const end = 4000;
    return [
      doc.SubtitleLocaleTrack(
        trackId: 'track-en',
        locale: 'en-US',
        primaryLocale: 'en-US',
        secondaryLocale: 'zh-Hans',
        cues: [
          doc.LocalizedSubtitleCue(
            cueId: 'cue-welcome',
            startMs: start,
            endMs: mid,
            sourceText: 'Welcome to Studio.',
            translatedText: 'Welcome to Studio.',
            status: doc.SubtitleTranslationStatus.reviewed,
          ),
          doc.LocalizedSubtitleCue(
            cueId: 'cue-pack',
            startMs: mid + 200,
            endMs: end,
            sourceText: 'Studio pack',
            translatedText: 'Studio pack',
            status: doc.SubtitleTranslationStatus.machineDraft,
          ),
        ],
      ),
      doc.SubtitleLocaleTrack(
        trackId: 'track-zh',
        locale: 'zh-Hans',
        primaryLocale: 'en-US',
        secondaryLocale: 'zh-Hans',
        cues: [
          doc.LocalizedSubtitleCue(
            cueId: 'cue-welcome',
            startMs: start,
            endMs: mid,
            sourceText: 'Welcome to Studio.',
            translatedText: '欢迎来到工作室。',
            status: doc.SubtitleTranslationStatus.reviewed,
          ),
          doc.LocalizedSubtitleCue(
            cueId: 'cue-pack',
            startMs: mid + 200,
            endMs: end,
            sourceText: 'Studio pack',
            translatedText: 'Studio 套件',
            status: doc.SubtitleTranslationStatus.machineDraft,
          ),
        ],
      ),
      doc.SubtitleLocaleTrack(
        trackId: 'track-ar',
        locale: 'ar-SA',
        cues: [
          doc.LocalizedSubtitleCue(
            cueId: 'cue-welcome',
            startMs: start,
            endMs: mid,
            sourceText: 'Welcome to Studio.',
            translatedText: 'مرحبًا في Studio.',
            status: doc.SubtitleTranslationStatus.machineDraft,
          ),
        ],
      ),
    ];
  }

  doc.TranslationGlossary _demoSubtitleGlossary() => doc.TranslationGlossary(
    glossaryId: 'glossary-studio',
    entries: [
      doc.TranslationGlossaryEntry(
        entryId: 'term-studio',
        sourceTerm: 'Studio',
        translations: const {'zh-Hans': '工作室', 'ar-SA': 'ستوديو'},
        caseSensitive: false,
        wholeWord: true,
      ),
      doc.TranslationGlossaryEntry(
        entryId: 'term-grok',
        sourceTerm: 'Grok',
        doNotTranslate: true,
        caseSensitive: true,
        wholeWord: true,
      ),
    ],
  );

  doc.SubtitleLocaleTrack? get subtitleSelectedTrack {
    final tracks = subtitleTracks;
    if (tracks == null || tracks.isEmpty) return null;
    for (final track in tracks) {
      if (track.locale == subtitleLocaleId) return track;
    }
    return tracks.first;
  }

  void seedSubtitleLocalization() {
    subtitleTracks = _demoSubtitleTracks();
    subtitleGlossary = _demoSubtitleGlossary();
    subtitleViolations = const [];
    subtitleAudit = null;
    subtitleExport = null;
    subtitleExportKind = null;
    subtitleExportPreview = null;
    _publishSubtitleNote('seed');
  }

  void setSubtitleLocale(String id) {
    subtitleLocaleId = id;
    subtitleTracks ??= _demoSubtitleTracks();
    subtitleGlossary ??= _demoSubtitleGlossary();
    _publishSubtitleNote('locale');
  }

  void checkSubtitleGlossary() {
    subtitleTracks ??= _demoSubtitleTracks();
    subtitleGlossary ??= _demoSubtitleGlossary();
    final track = subtitleSelectedTrack!;
    subtitleViolations = subtitleGlossary!.detectViolations(
      track,
      targetLocale: track.locale,
    );
    _publishSubtitleNote('glossary');
  }

  void auditSubtitleTiming() {
    subtitleTracks ??= _demoSubtitleTracks();
    final track = subtitleSelectedTrack!;
    subtitleAudit = const doc.LocaleTimingComplianceAuditor().audit(track);
    _publishSubtitleNote('audit');
  }

  void _executeSubtitleBundleExport(String normalizedKind) {
    subtitleTracks ??= _demoSubtitleTracks();
    final format = switch (normalizedKind) {
      'vtt' => doc.SubtitleExportFormat.vtt,
      'ass' => doc.SubtitleExportFormat.ass,
      _ => doc.SubtitleExportFormat.srt,
    };
    subtitleExportKind = normalizedKind;
    final bundle = const doc.LocaleTimingComplianceAuditor().exportBatch(
      subtitleTracks!,
      formats: {format},
    );
    subtitleExport = bundle;
    final keys = bundle.files.keys.toList();
    final preview = StringBuffer();
    preview.writeln('files=${keys.join(",")}');
    preview.writeln('hash=${bundle.canonicalHash}');
    final preferred = keys.firstWhere(
      (key) => key.startsWith(subtitleLocaleId),
      orElse: () => keys.first,
    );
    preview.write(bundle.files[preferred]);
    subtitleExportPreview = preview.toString();
    _publishSubtitleNote('export');
  }

  /// Executes the sidecar subtitle bundle export directly without enqueuing a
  /// new [BackgroundTaskKind.captionDelivery] job. Used by registered
  /// [BackgroundTaskRunner] implementations already running under the unified
  /// scheduler (R4 §3.1). Caption burn-in remains unwired
  /// (`captionBurnExecutionWired = false`).
  void executeScheduledSubtitleBundleExport(String kind) {
    final normalizedKind = kind == 'vtt' || kind == 'ass' ? kind : 'srt';
    _executeSubtitleBundleExport(normalizedKind);
  }

  /// R4 §3.1: sidecar caption delivery (SRT/VTT/ASS) is registered on the
  /// unified scheduler as a user-initiated [BackgroundTaskKind.captionDelivery]
  /// task. Caption burn-in remains unwired (`captionBurnExecutionWired = false`).
  void exportSubtitleBundle(String kind) {
    final normalizedKind = kind == 'vtt' || kind == 'ass' ? kind : 'srt';
    session.ensureBackgroundSchedulerReady();
    final scheduler = session.backgroundScheduler;
    final nowUtc = session.backgroundSchedulerClock().toUtc();
    final startGeneration = session.projectGeneration;
    final startDraftId = session.boundDraftId;
    final request = BackgroundMediaJobRequest(
      fingerprint:
          'caption-delivery:$normalizedKind:$subtitleLocaleId:${session.backgroundContentFingerprintForKind(BackgroundTaskKind.captionDelivery)}:${nowUtc.microsecondsSinceEpoch}',
      priority: MediaJobPriority.playheadDirtyPrerender,
      kind: BackgroundTaskKind.captionDelivery,
      userInitiated: true,
      estimatedBytes: 64 * 1024,
      createdAt: nowUtc,
      metadata: {
        'format': normalizedKind,
        'locale': subtitleLocaleId,
      },
    );

    if (scheduler.isUserExportActive ||
        scheduler.isManuallyPaused ||
        session.isPlaying) {
      unawaited(
        backgroundCoordinator
            .runScheduled<void>(request, (context) async {
              if (session.projectGeneration != startGeneration ||
                  session.boundDraftId != startDraftId) {
                return;
              }
              context.reportProgress(0.5, stage: 'building_caption_bundle');
              _executeSubtitleBundleExport(normalizedKind);
              context.reportProgress(1.0, stage: 'completed');
            })
            .catchError((_) {}),
      );
      return;
    }

    final enqueued = scheduler.enqueue(request);
    if (enqueued.job.status == BackgroundMediaJobStatus.running) {
      _executeSubtitleBundleExport(normalizedKind);
      final current = scheduler.job(enqueued.job.jobId);
      if (current != null &&
          current.status == BackgroundMediaJobStatus.running) {
        scheduler.complete(enqueued.job.jobId);
      }
      return;
    }

    // Queued for another reason (e.g. resource contention): hand off to coordinator.
    scheduler.cancel(enqueued.job.jobId);
    unawaited(
      backgroundCoordinator
          .runScheduled<void>(request, (context) async {
            if (session.projectGeneration != startGeneration ||
                session.boundDraftId != startDraftId) {
              return;
            }
            context.reportProgress(0.5, stage: 'building_caption_bundle');
            _executeSubtitleBundleExport(normalizedKind);
            context.reportProgress(1.0, stage: 'completed');
          })
          .catchError((_) {}),
    );
  }

  void _publishSubtitleNote(String action) {
    final track = subtitleSelectedTrack;
    final audit = subtitleAudit;
    subtitleNote =
        '多语言字幕：action=$action · locale=$subtitleLocaleId · '
        'tracks=${subtitleTracks?.length ?? 0} · '
        'cues=${track?.cues.length ?? 0} · '
        'rtl=${track?.isRtl ?? false} · '
        'glossaryHits=${subtitleViolations.length} · '
        'audit=${audit == null ? "pending" : (audit.passed ? "pass" : "issues=${audit.issues.length}")} · '
        'export=${subtitleExportKind ?? "none"}';
    final d = Map<String, dynamic>.from(data);
    d['multilocaleSubtitles'] = {
      'action': action,
      'locale': subtitleLocaleId,
      'trackCount': subtitleTracks?.length ?? 0,
      'glossaryHits': subtitleViolations.length,
      'exportKind': subtitleExportKind,
    };
    session.commitProfessional(d, message: '已更新多语言字幕本地化');
    status(subtitleNote!);
  }

  void setBeatMeter(String id) {
    beatMeterId = audio.BeatTimeSignature.fromId(id).id;
    if (beatTrack != null) {
      detectBeatEnergyMarkers();
    } else {
      status('已选择拍号 $beatMeterId');
    }
  }

  List<double> _phase16KickTrain({
    required int sampleRateHz,
    required double durationSec,
    required double bpm,
  }) {
    final frames = (sampleRateHz * durationSec).round();
    final mono = List<double>.filled(frames, 0.0);
    final interval = 60.0 / bpm;
    var beat = 0;
    var t = 0.0;
    while (t + 0.001 < durationSec) {
      final amp = beat % 4 == 0 ? 0.95 : 0.65;
      final start = (t * sampleRateHz).round();
      final n = (0.045 * sampleRateHz).round();
      for (var i = 0; i < n && start + i < frames; i++) {
        final localT = i / sampleRateHz;
        final env = math.exp(-localT / 0.010);
        mono[start + i] = amp * env * math.sin(2 * math.pi * 80.0 * localT);
      }
      beat++;
      t += interval;
    }
    return mono;
  }

  void detectBeatEnergyMarkers() {
    final meter = audio.BeatTimeSignature.fromId(beatMeterId);
    final samples = _phase16KickTrain(
      sampleRateHz: 48000,
      durationSec: 6.0,
      bpm: 120.0,
    );
    final detector = audio.AudioBeatEnergyDetector(
      config: audio.AudioBeatEnergyConfig(timeSignature: meter),
    );
    beatTrack = detector.detect(samples: samples, sampleRateHz: 48000);
    beatSnapHit = null;
    beatSnapMissed = null;
    _publishBeatNote('detect');
  }

  void snapBeats() {
    final track = beatTrack;
    if (track == null) {
      detectBeatEnergyMarkers();
    }
    final live = beatTrack!;
    beatSnapHit = live.snapToNearestBeat(2010, 25);
    beatSnapMissed = live.snapToNearestBeat(250, 20) == null;
    _publishBeatNote('snap');
  }

  void _publishBeatNote(String action) {
    final track = beatTrack;
    final downbeats = [
      for (final marker in track?.markers ?? const <audio.BeatMarkerItem>[])
        if (marker.isDownbeat) marker.timeMs,
    ];
    beatNote =
        '节拍能量：action=$action · meter=$beatMeterId · '
        'bpm=${track?.estimatedBpm.toStringAsFixed(2) ?? "pending"} · '
        'beats=${track?.markers.length ?? 0} · '
        'downbeats=${downbeats.map((t) => t.toStringAsFixed(0)).join("/")} · '
        'snap=${beatSnapHit == null ? "pending" : beatSnapHit!.timeMs.toStringAsFixed(1)} · '
        'miss=${beatSnapMissed ?? false}';
    final d = Map<String, dynamic>.from(data);
    d['beatMarkers'] = {
      'action': action,
      'meter': beatMeterId,
      'bpm': track?.estimatedBpm,
      'beats': track?.markers.length ?? 0,
    };
    session.commitProfessional(d, message: '已检测音频节拍能量标点');
    status(beatNote!);
  }

  void setLutPreset(String id) {
    lutPresetId = id;
    previewLutAndScopes();
  }

  void setScopeFixture(String id) {
    scopeFixtureId = id;
    previewLutAndScopes();
  }

  color.CubeLut3D _phase16Lut() {
    return switch (lutPresetId) {
      'identity' => color.CubeLut3D.identity(),
      'warm_vintage_fade' => color.CubeLut3D.warmVintageFade(),
      _ => color.CubeLut3D.tealOrangeCinematic(),
    };
  }

  color.ScopeRgbBuffer _phase16ScopeBuffer() {
    if (scopeFixtureId == 'illegal') {
      const width = 16;
      const height = 8;
      final rgb = List<double>.filled(width * height * 3, 0.0);
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final v = x >= width / 2 ? 1.0 : 0.0;
          final o = (y * width + x) * 3;
          rgb[o] = v;
          rgb[o + 1] = v;
          rgb[o + 2] = v;
        }
      }
      return color.ScopeRgbBuffer.fromNormalizedRgb(width, height, rgb);
    }
    return color.ScopeRgbBuffer.solid(
      width: 16,
      height: 8,
      r: 0.5,
      g: 0.5,
      b: 0.5,
    );
  }

  void previewLutAndScopes() {
    final compiled = _phase16Lut();
    lutPresetId = compiled.id;
    lut = compiled;
    lutSample = compiled.sample(0.10, 0.10, 0.10);
    final cube = compiled.toCubeString();
    lutCubePreview = cube.length <= 280 ? cube : '${cube.substring(0, 280)}…';
    scopeReport = color.VideoScopeAnalyzer().analyze(_phase16ScopeBuffer());
    lutNote =
        'LUT 与示波器：lut=${compiled.id} · title=${compiled.title} · '
        'size=${compiled.size} · '
        'sample=${lutSample!.r.toStringAsFixed(3)},'
        '${lutSample!.g.toStringAsFixed(3)},'
        '${lutSample!.b.toStringAsFixed(3)} · '
        'scope=$scopeFixtureId · '
        'legal=${scopeReport!.gamutAudit.isBroadcastLegal} · '
        'superBlack=${scopeReport!.gamutAudit.superBlackRatio.toStringAsFixed(2)} · '
        'superWhite=${scopeReport!.gamutAudit.superWhiteRatio.toStringAsFixed(2)}';
    final d = Map<String, dynamic>.from(data);
    d['lutScopes'] = {
      'lut': lutPresetId,
      'scope': scopeFixtureId,
      'legal': scopeReport!.gamutAudit.isBroadcastLegal,
    };
    session.commitProfessional(d, message: '已预览 3D LUT 与专业示波器');
    status(lutNote!);
  }

  void setThumbPreset(String id) {
    thumbPresetId = id;
    composeThumbnail();
  }

  motion.ThumbnailNormRect _phase16ThumbSubject(String presetId) {
    return switch (presetId) {
      'shorts_tiktok_9x16' => motion.ThumbnailNormRect(
        left: 0.20,
        top: 0.40,
        width: 0.48,
        height: 0.32,
      ),
      'instagram_feed_4x5' || 'x_card_16x9' => motion.ThumbnailNormRect(
        left: 0.30,
        top: 0.28,
        width: 0.40,
        height: 0.44,
      ),
      _ => motion.ThumbnailNormRect(
        left: 0.58,
        top: 0.16,
        width: 0.37,
        height: 0.68,
      ),
    };
  }

  void composeThumbnail() {
    final preset = motion.PlatformThumbnailPreset.byId(thumbPresetId);
    thumbPresetId = preset.id;
    final subject = _phase16ThumbSubject(preset.id);
    thumbPlan = const motion.ThumbnailLayoutEngine().compose(
      motion.ThumbnailLayoutRequest(
        preset: preset,
        subject: motion.ThumbnailFocalSubject(bounds: subject, label: 'hero'),
        headline: 'Studio 封面 Title',
        subtitle: 'Phase 16',
        badgeText: 'NEW',
        foregroundColor: motion.ThumbnailRgbColor.white,
        backgroundColor: motion.ThumbnailRgbColor.black,
      ),
    );
    final plan = thumbPlan!;
    thumbNote =
        '跨平台封面：preset=${plan.presetId} · ${preset.nameZh} · '
        'slot=${plan.headline.ruleOfThirdsSlot} · '
        'collision=${plan.collision.isCollisionFree ? "free" : "hit"} · '
        'wcag=${plan.readability.wcagLevel.name} · '
        'contrast=${plan.readability.contrastRatio.toStringAsFixed(1)}';
    _storeDemoOrPlanningState('thumbnailLayout', {
      'preset': thumbPresetId,
      'slot': plan.headline.ruleOfThirdsSlot,
      'collisionFree': plan.collision.isCollisionFree,
      'wcag': plan.readability.wcagLevel.name,
    }, message: '已规划跨平台封面构图');
    status(thumbNote!);
  }

  void setBrandKit(String id) {
    brandKitId = id;
    auditBrandKit(deviant: brandUsageKind == 'deviant');
  }

  doc.BrandUsageSnapshot _phase16BrandUsage(
    doc.BrandKitProfile profile, {
    required bool deviant,
  }) {
    if (deviant) {
      return doc.BrandUsageSnapshot(
        usedColors: ['#FF1000', profile.palette.primary],
        usedFonts: const ['Comic Sans MS', 'Inter'],
        contrastPairs: [
          doc.BrandContrastPair(
            foreground: '#CCCCCC',
            background: '#FFFFFF',
            id: 'caption',
          ),
        ],
        introDurationMs: profile.bumper.maxIntroDurationMs + 1000,
      );
    }
    final width = profile.watermark.recommendedWidthFraction;
    return doc.BrandUsageSnapshot(
      usedColors: [
        profile.palette.primary,
        profile.palette.text,
        profile.palette.background,
      ],
      contrastPairs: [
        doc.BrandContrastPair(
          foreground: profile.palette.text,
          background: profile.palette.background,
          id: 'title',
        ),
      ],
      usedFonts: [
        profile.typography.primaryFontFamily,
        if (profile.typography.fallbackFontFamilies.isNotEmpty)
          profile.typography.fallbackFontFamilies.first,
      ],
      watermark: doc.BrandWatermarkUsage(
        anchor: profile.watermark.defaultAnchor,
        opacity: profile.watermark.defaultOpacity,
        widthFraction: width,
        heightFraction: width,
        rect: doc.placeWatermarkRect(
          anchor: profile.watermark.defaultAnchor,
          width: width,
          height: width,
          insets: profile.watermark.safeInsets,
        ),
      ),
      introDurationMs: profile.bumper.recommendedIntroDurationMs ?? 2000,
      outroDurationMs: profile.bumper.recommendedOutroDurationMs ?? 2000,
    );
  }

  void auditBrandKit({bool deviant = false}) {
    final profile =
        doc.BrandKitProfile.builtInById(brandKitId) ??
        doc.BrandKitProfile.creatorCleanDark;
    brandKitId = profile.id;
    brandProfile = profile;
    brandUsageKind = deviant ? 'deviant' : 'compliant';
    brandReport = const doc.BrandComplianceAuditor().audit(
      profile: profile,
      usage: _phase16BrandUsage(profile, deviant: deviant),
    );
    final fixes = [
      for (final finding in brandReport!.findings)
        if (finding.suggestion != null) finding.suggestion!,
    ];
    brandKitNote =
        '品牌套件：profile=${profile.id} · ${profile.displayName} · '
        'usage=$brandUsageKind · verdict=${brandReport!.verdict.name} · '
        'fails=${brandReport!.stats.failCount} · '
        'warns=${brandReport!.stats.warnCount} · fixes=${fixes.length}';
    final d = Map<String, dynamic>.from(data);
    d['brandKit'] = {
      'profile': brandKitId,
      'usage': brandUsageKind,
      'verdict': brandReport!.verdict.name,
      'fixes': fixes.length,
    };
    session.commitProfessional(d, message: '已运行品牌套件合规审计');
    status(brandKitNote!);
  }

  void setStemTemplate(String id) {
    stemTemplateId = audio.StemMixTemplate.fromId(id).id;
    planStemMastering();
  }

  void setStemDialogueMuted(bool muted) {
    stemDialogueMuted = muted;
    if (stemPlan != null) {
      planStemMastering();
    } else {
      status(muted ? '已静音对白分轨' : '已恢复对白分轨');
    }
  }

  void setStemDialogueGain(double gainDb) {
    stemDialogueGainDb = gainDb;
    if (stemPlan != null) {
      planStemMastering();
    } else {
      status('已设置对白增益 ${gainDb.toStringAsFixed(1)} dB');
    }
  }

  List<audio.StemTrackInput> _phase17StemTracks() => [
    audio.StemTrackInput(
      id: 'dialogue',
      inputIndex: 0,
      role: audio.AudioStemRole.dialogue,
      gainOffsetDb: stemDialogueGainDb,
      muted: stemDialogueMuted,
      nominalPeakDb: -2.0,
    ),
    audio.StemTrackInput(
      id: 'music',
      inputIndex: 1,
      role: audio.AudioStemRole.music,
      nominalPeakDb: -10.0,
    ),
    audio.StemTrackInput(
      id: 'sfx',
      inputIndex: 2,
      role: audio.AudioStemRole.sfx,
      nominalPeakDb: -8.0,
    ),
  ];

  void planStemMastering() {
    final template = audio.StemMixTemplate.fromId(stemTemplateId);
    stemTemplateId = template.id;
    stemPlan = const audio.StemMasteringPlanner().plan(
      template: template,
      tracks: _phase17StemTracks(),
    );
    final plan = stemPlan!;
    stemNote =
        '分轨母带：template=${plan.template.id} · ${plan.template.nameZh} · '
        'mutedDialogue=$stemDialogueMuted · gain=${stemDialogueGainDb.toStringAsFixed(1)} · '
        'audit=${plan.audit.status.id} · risk=${plan.audit.clippingRisk.id} · '
        'ceiling=${plan.audit.masterTruePeakCeilingDbTp.toStringAsFixed(1)} · '
        'meEmpty=${plan.musicAndEffects.isEmpty}';
    _storeDemoOrPlanningState('stemMastering', {
      'template': stemTemplateId,
      'mutedDialogue': stemDialogueMuted,
      'gain': stemDialogueGainDb,
      'audit': plan.audit.status.id,
    }, message: '已规划多轨分轨母带与 M&E 总线');
    status(stemNote!);
  }

  void setBatchHero(String id) {
    batchHeroId = id;
    batchApplied = false;
    planBatchColorSync();
  }

  color.ShotExposureWhiteBalanceStats _phase17Shot(String id) {
    final buffer = switch (id) {
      'hero_warm' || 'shot_warm' => color.ScopeRgbBuffer.solid(
        width: 6,
        height: 4,
        r: 0.62,
        g: 0.42,
        b: 0.22,
      ),
      'shot_plus1ev' => color.ScopeRgbBuffer.solid(
        width: 4,
        height: 4,
        r: 0.36,
        g: 0.36,
        b: 0.36,
      ),
      _ => color.ScopeRgbBuffer.solid(
        width: 8,
        height: 4,
        r: 0.18,
        g: 0.18,
        b: 0.18,
      ),
    };
    return color.ShotExposureWhiteBalanceStats.fromRgbBuffer(id, buffer);
  }

  void planBatchColorSync() {
    const heroChoices = {'hero_neutral', 'hero_warm'};
    if (!heroChoices.contains(batchHeroId)) {
      batchHeroId = 'hero_neutral';
    }
    final hero = _phase17Shot(batchHeroId);
    final targets = [
      for (final id in ['hero_neutral', 'shot_warm', 'shot_plus1ev'])
        if (id != batchHeroId) _phase17Shot(id),
    ];
    batchReport = color.BatchColorSyncPlanner().plan(
      heroShot: hero,
      targetShots: targets,
    );
    batchApplied = false;
    final report = batchReport!;
    batchNote =
        '批量调色同步：hero=${report.heroShotId} · shots=${report.totalShots} · '
        'confidence=${report.averageConfidence.toStringAsFixed(2)} · '
        'deltaBefore=${report.meanColorDeltaBefore.toStringAsFixed(3)} · '
        'deltaAfter=${report.meanColorDeltaAfter.toStringAsFixed(3)} · '
        'convergence=${report.convergenceRatio.toStringAsFixed(3)}';
    _storeDemoOrPlanningState('batchColorSync', {
      'hero': batchHeroId,
      'shots': report.totalShots,
      'convergence': report.convergenceRatio,
    }, message: '已规划跨镜头曝光与白平衡同步');
    status(batchNote!);
  }

  void applyBatchColorPreview() {
    if (batchReport == null) {
      planBatchColorSync();
    }
    batchApplied = true;
    final report = batchReport!;
    batchNote =
        '已预览套用批量校正：hero=${report.heroShotId} · applied=${report.totalShots} · '
        'meanEV=${[if (report.corrections.isEmpty) 0.0 else report.corrections.map((item) => item.exposureDeltaEv).reduce((a, b) => a + b) / report.corrections.length].first.toStringAsFixed(2)} · '
        'convergence=${report.convergenceRatio.toStringAsFixed(3)}';
    _storeDemoOrPlanningState('batchColorSync', {
      'hero': batchHeroId,
      'applied': true,
      'shots': report.totalShots,
    }, message: '已生成批量调色套用预览（未烘焙像素）');
    status(batchNote!);
  }

  void setGraphicPreset(String id) {
    graphicPresetId = motion.DataGraphicWidgetSpec.byId(id).id;
    evaluateDataGraphic();
  }

  void setGraphicAspect(String id) {
    graphicAspectId = motion.DataGraphicAspectRatio.parse(id).id;
    if (graphicFrame != null) {
      evaluateDataGraphic();
    } else {
      status('已选择画幅 $graphicAspectId');
    }
  }

  void setGraphicTime(int timeMs) {
    graphicTimeMs = timeMs;
    if (graphicFrame != null) {
      evaluateDataGraphic();
    } else {
      status('已选择时间 $graphicTimeMs ms');
    }
  }

  void evaluateDataGraphic() {
    final spec = motion.DataGraphicWidgetSpec.byId(graphicPresetId);
    graphicPresetId = spec.id;
    final aspect = motion.DataGraphicAspectRatio.parse(graphicAspectId);
    graphicAspectId = aspect.id;
    graphicFrame = const motion.DataGraphicEvaluator().evaluate(
      spec: spec,
      timeMs: graphicTimeMs,
      aspectRatio: aspect,
    );
    final frame = graphicFrame!;
    graphicNote =
        '数据图形：preset=${spec.id} · ${spec.nameZh} · t=${frame.timeMs} · '
        'aspect=${frame.aspectRatio.id} · active=${frame.isActive} · '
        'progress=${frame.normalizedProgress.toStringAsFixed(3)} · '
        'opacity=${frame.opacity.toStringAsFixed(2)} · '
        'canvas=${frame.canvasWidthPx}x${frame.canvasHeightPx}';
    final d = Map<String, dynamic>.from(data);
    d['dataGraphics'] = {
      'preset': graphicPresetId,
      'aspect': graphicAspectId,
      'timeMs': graphicTimeMs,
      'active': frame.isActive,
    };
    session.commitProfessional(d, message: '已求值数据驱动动态图形');
    status(graphicNote!);
  }

  static const _phase17HashA =
      'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  static const _phase17HashC =
      'sha256:cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

  List<doc.ProjectMediaDependency> _phase17Dependencies() => [
    doc.ProjectMediaDependency(
      assetId: 'clip-a',
      logicalPath: '/proj/clip-a.mov',
      contentHash: _phase17HashA,
      mediaType: doc.MediaType.video,
      durationMs: 10000,
    ),
    doc.ProjectMediaDependency(
      assetId: 'clip-b',
      logicalPath: '/proj/interview.mov',
      mediaType: doc.MediaType.video,
      durationMs: 10000,
      onlineState: doc.MediaOnlineState.offline,
    ),
    doc.ProjectMediaDependency(
      assetId: 'clip-c',
      logicalPath: '/proj/missing.mov',
      contentHash: _phase17HashC,
      mediaType: doc.MediaType.video,
      durationMs: 8000,
      onlineState: doc.MediaOnlineState.missing,
    ),
  ];

  List<doc.MediaRelinkCandidate> _phase17Candidates() => [
    doc.MediaRelinkCandidate(
      uri: '/disk/clip-a.mov',
      contentHash: _phase17HashA,
      mediaType: doc.MediaType.video,
      durationMs: 10000,
    ),
    doc.MediaRelinkCandidate(
      uri: '/disk/interview.mov',
      mediaType: doc.MediaType.video,
      durationMs: 10000,
    ),
    doc.MediaRelinkCandidate(
      uri: '/other/interview.mov',
      mediaType: doc.MediaType.video,
      durationMs: 10000,
    ),
  ];

  doc.AssetTagCatalog _phase17Catalog() => doc.AssetTagCatalog(
    id: 'workbench',
    entries: [
      doc.AssetTagEntry(
        assetId: 'clip-a',
        tags: const ['interview'],
        rating: 5,
        colorLabel: doc.AssetColorLabel.blue,
        collections: const ['a-roll'],
      ),
      doc.AssetTagEntry(
        assetId: 'clip-b',
        tags: const ['broll'],
        rating: 3,
        collections: const ['b-roll'],
      ),
      doc.AssetTagEntry(assetId: 'clip-c'),
    ],
  );

  void setRelinkFilter(String id) {
    relinkFilter = id;
    if (relinkPlan != null) {
      _publishRelinkQuery();
    } else {
      status(id == 'interview' ? '已筛选 interview 标签' : '已显示全部素材标签');
    }
  }

  void planMediaRelink() {
    final dependencies = _phase17Dependencies();
    relinkPlan = doc.MediaRelinkPlanner().plan(
      dependencies: dependencies,
      candidates: _phase17Candidates(),
    );
    _publishRelinkQuery();
  }

  void _publishRelinkQuery() {
    final dependencies = _phase17Dependencies();
    final catalog = _phase17Catalog();
    final query = relinkFilter == 'interview'
        ? doc.AssetCatalogQuery(requiredTags: const ['interview'])
        : doc.AssetCatalogQuery();
    relinkHits = catalog.query(query, dependencies: dependencies);
    relinkManifest = catalog.exportBundleManifest(
      id: 'workbench-bundle',
      dependencies: dependencies,
      relinkPlan: relinkPlan,
    );
    final plan = relinkPlan!;
    final manifest = relinkManifest!;
    relinkNote =
        '缺媒重连：matched=${plan.summary.matchedCount} · '
        'ambiguous=${plan.summary.ambiguousCount} · '
        'missing=${plan.summary.missingCount} · '
        'filter=$relinkFilter · hits=${relinkHits.length} · '
        'bundle=${manifest.summary.totalCount}/'
        '${manifest.summary.resolvedCount}/'
        '${manifest.summary.ambiguousCount}/'
        '${manifest.summary.missingCount}/'
        '${manifest.summary.taggedCount}';
    _storeDemoOrPlanningState('mediaRelink', {
      'matched': plan.summary.matchedCount,
      'ambiguous': plan.summary.ambiguousCount,
      'missing': plan.summary.missingCount,
      'filter': relinkFilter,
      'hits': relinkHits.length,
    }, message: '已规划素材重连与标签目录');
    status(relinkNote!);
  }

  void setJumpCutPreset(String id) {
    jumpCutPresetId = nle.SilenceJumpCutPreset.fromId(id).id;
    planSilenceJumpCut();
  }

  List<nle.TimeRangeMs> _phase18JumpCutSilences() => [
    nle.TimeRangeMs.seconds(startSec: 0.0, endSec: 0.5),
    nle.TimeRangeMs.seconds(startSec: 2.0, endSec: 4.0),
    nle.TimeRangeMs.seconds(startSec: 5.2, endSec: 6.8),
    nle.TimeRangeMs.seconds(startSec: 7.8, endSec: 8.0),
  ];

  void planSilenceJumpCut() {
    final preset = nle.SilenceJumpCutPreset.fromId(jumpCutPresetId);
    jumpCutPresetId = preset.id;
    final config = nle.SilenceJumpCutConfig.preset(preset);
    jumpCutPlan = const nle.SilenceJumpCutPlanner().planFromSilenceRanges(
      sourceDurationMs: 8000,
      silenceRanges: _phase18JumpCutSilences(),
      config: config,
    );
    final plan = jumpCutPlan!;
    jumpCutNote =
        '静音跳切：preset=${preset.id} · ${preset.nameZh} · '
        'source=${plan.sourceDurationMs.toStringAsFixed(0)} · '
        'output=${plan.outputDurationMs.toStringAsFixed(3)} · '
        'saved=${plan.savedDurationMs.toStringAsFixed(3)} · '
        'ratio=${plan.compressionRatio.toStringAsFixed(3)} · '
        'kept=${plan.retainedSegments.length}';
    _storeDemoOrPlanningState('silenceJumpCut', {
      'preset': jumpCutPresetId,
      'output': plan.outputDurationMs,
      'saved': plan.savedDurationMs,
      'kept': plan.retainedSegments.length,
    }, message: '已规划智能静音跳切（未执行 FFmpeg）');
    status(jumpCutNote!);
  }

  void setQcProfile(String id) {
    qcProfileId = exchange.MasterQcProfile.byId(id).profileId;
    if (qcReport != null) {
      analyzeMasterQc();
    } else {
      status('已选择成片质检档位 $qcProfileId');
    }
  }

  exchange.MasterQcProbeInput _phase18QcProbe() => exchange.MasterQcProbeInput(
    masterId: 'review_master',
    title: 'Phase 18 成片质检演示',
    durationMs: 10000,
    fps: 25,
    width: 1920,
    height: 1080,
    blackSegments: [
      exchange.VideoSegmentProbe(startMs: 0, endMs: 200),
      exchange.VideoSegmentProbe(startMs: 3000, endMs: 4500),
    ],
    freezeSegments: [exchange.VideoSegmentProbe(startMs: 6000, endMs: 7800)],
    avSyncSamples: [
      exchange.AvSyncDriftSample(timestampMs: 2000, offsetMs: 30),
    ],
    integratedLoudnessLufs: -14.0,
    audioSegments: [
      exchange.AudioLoudnessSegment(
        startMs: 0,
        endMs: 10000,
        truePeakDbtp: 0.2,
        clippedSampleCount: 12,
      ),
    ],
    subtitleCues: [
      exchange.SubtitleCueBounds(
        cueId: 'cue-overflow',
        startMs: 1000,
        endMs: 4000,
        left: 0.04,
        top: 0.88,
        right: 0.98,
        bottom: 1.02,
      ),
    ],
  );

  void analyzeMasterQc() {
    final profile = exchange.MasterQcProfile.byId(qcProfileId);
    qcProfileId = profile.profileId;
    qcReport = const exchange.MasterQcAnalyzer().analyze(
      profile: profile,
      input: _phase18QcProbe(),
    );
    final report = qcReport!;
    qcMarkdown = report.toMarkdown();
    qcNote =
        '成片质检：profile=${profile.profileId} · ${profile.displayName} · '
        'verdict=${report.verdict.name} · '
        'blocker=${report.blockerCount} · warning=${report.warningCount} · '
        'info=${report.infoCount}';
    _storeDemoOrPlanningState('masterQc', {
      'profile': qcProfileId,
      'verdict': report.verdict.name,
      'blockers': report.blockerCount,
      'warnings': report.warningCount,
    }, message: '已运行播出与平台成片质检（探针演示，未解码媒体）');
    status(qcNote!);
  }

  void setStabProfile(String id) {
    stabProfileId = motion.StabilizationPresetKind.parse(id).wireKey;
    planStabilization();
  }

  List<motion.CameraMotionFrameSample> _phase18StabSamples() => [
    for (var i = 0; i < 60; i++)
      motion.CameraMotionFrameSample(
        frameIndex: i,
        dx:
            0.003 +
            0.012 * math.sin(2 * math.pi * i / 5.0) +
            (i == 24 ? 0.18 : 0.0),
        dy: 0.012 * 0.55 * math.sin(2 * math.pi * i / 5.0 + 1.2),
        rotationDeg:
            0.45 * math.sin(2 * math.pi * i / 5.0 + 0.4) +
            (i == 24 ? 6.0 : 0.0),
      ),
  ];

  void planStabilization() {
    final kind = motion.StabilizationPresetKind.parse(stabProfileId);
    final profile = motion.StabilizationProfile.forKind(kind);
    stabProfileId = profile.id;
    stabPlan = const motion.StabilizationTrajectoryPlanner().plan(
      samples: _phase18StabSamples(),
      profile: profile,
    );
    final plan = stabPlan!;
    stabNote =
        '视频防抖：preset=${profile.id} · ${profile.nameZh} · '
        'budget=${profile.maxCropScale.toStringAsFixed(2)}x · '
        'reduction=${plan.jitterRmsReductionPercent.toStringAsFixed(1)}% · '
        'minZoom=${plan.requiredMinZoom.toStringAsFixed(3)} · '
        'applied=${plan.appliedGlobalZoom.toStringAsFixed(3)} · '
        'alerts=${plan.budgetAlertFrames.length}';
    _storeDemoOrPlanningState('stabilization', {
      'preset': stabProfileId,
      'reduction': plan.jitterRmsReductionPercent,
      'minZoom': plan.requiredMinZoom,
      'alerts': plan.budgetAlertFrames.length,
    }, message: '已规划视频防抖平滑轨迹与裁切预算（未扭曲像素）');
    status(stabNote!);
  }

  void setPublishPlatform(String id) {
    publishPlatformId =
        doc.PlatformMetadataSpec.builtInById(id)?.platformId ??
        publishPlatformId;
    if (publishPlatform != null || publishBundle != null) {
      buildPublishMetadata();
    } else {
      status('已选择发布平台 $publishPlatformId');
    }
  }

  void buildPublishMetadata() {
    const totalDurationMs = 120000;
    final spec =
        doc.PlatformMetadataSpec.builtInById(publishPlatformId) ??
        doc.PlatformMetadataSpec.youtubeLong;
    publishPlatformId = spec.platformId;
    publishChapters = const doc.ChapterTimestampBuilder().build(
      markers: [
        doc.TimelineChapterMarker(startMs: 0, title: '开场'),
        doc.TimelineChapterMarker(startMs: 20000, title: '讲解'),
        doc.TimelineChapterMarker(startMs: 45000, title: '演示'),
        doc.TimelineChapterMarker(startMs: 80000, title: '结尾'),
      ],
      totalDurationMs: totalDurationMs,
    );
    publishPlatform = const doc.PlatformMetadataTemplate().validate(
      doc.PlatformMetadataDraft(
        platformId: spec.platformId,
        title: 'Studio Phase 18 发布演示',
        description: '章节时间戳、多平台文案模板与音乐版权致谢。',
        tags: const ['studio', 'nle', 'demo'],
      ),
      spec: spec,
    );
    publishMusic = doc.MusicAttributionManifest(
      id: 'workbench-credits',
      totalDurationMs: totalDurationMs,
      tracks: [
        doc.MusicTrackAttribution(
          trackId: 'bgm-1',
          title: 'Morning Desk',
          artist: 'River Keys',
          licenseType: doc.MusicLicenseType.ccBy,
          licenseId: 'CC-BY-4.0',
          startMs: 0,
          endMs: 40000,
          sourceUrl: 'https://example.com/morning-desk',
        ),
        doc.MusicTrackAttribution(
          trackId: 'bgm-2',
          title: 'Close Out',
          artist: 'North Room',
          licenseType: doc.MusicLicenseType.royaltyFree,
          licenseId: 'RF-8821',
          startMs: 50000,
          endMs: 90000,
        ),
      ],
    );
    publishBundle = doc.CreatorPublishBundle(
      id: 'workbench-bundle',
      title: 'Studio Phase 18 发布演示',
      author: 'Grok Bot',
      chapters: publishChapters,
      platformMetadata: publishPlatform,
      music: publishMusic!,
    );
    final chapters = publishChapters!;
    final platform = publishPlatform!;
    final music = publishMusic!;
    final bundle = publishBundle!;
    publishNote =
        '发布元数据：chapters=${chapters.isValid} · '
        'platform=${platform.platformId} valid=${platform.isValid} · '
        'title=${platform.title.length}/${platform.spec.maxTitleChars} · '
        'tracks=${music.tracks.length} · hash=${bundle.canonicalHash}';
    _storeDemoOrPlanningState('publishMetadata', {
      'platform': publishPlatformId,
      'chaptersValid': chapters.isValid,
      'platformValid': platform.isValid,
      'tracks': music.tracks.length,
    }, message: '已生成创作者发布元数据套件预览');
    status(publishNote!);
  }

  void setMulticamStrategy(String id) {
    syncStrategyId = audio.MulticamSyncStrategy.fromId(id).id;
    planMulticamSync();
  }

  List<double> _phase19SyncEnvelope({required int pulseAtHop}) {
    const hops = 600;
    return [
      for (var i = 0; i < hops; i++)
        (i >= pulseAtHop && i < pulseAtHop + 40) ? 1.0 : 0.02,
    ];
  }

  List<audio.MulticamCameraTrack> _phase19SyncCameras() => [
    audio.MulticamCameraTrack(
      cameraId: 'cam_a',
      durationMs: 6000,
      rmsEnvelope: _phase19SyncEnvelope(pulseAtHop: 200),
      envelopeHopMs: 10,
      startTimecode: audio.SmpteTimecode.parse('01:00:00:00', frameRate: 30),
    ),
    audio.MulticamCameraTrack(
      cameraId: 'cam_b',
      durationMs: 6000,
      rmsEnvelope: _phase19SyncEnvelope(pulseAtHop: 140),
      envelopeHopMs: 10,
      startTimecode: audio.SmpteTimecode.parse('01:00:00:18', frameRate: 30),
    ),
    audio.MulticamCameraTrack(
      cameraId: 'cam_c',
      durationMs: 6000,
      rmsEnvelope: _phase19SyncEnvelope(pulseAtHop: 230),
      envelopeHopMs: 10,
      startTimecode: audio.SmpteTimecode.parse('00:59:59:21', frameRate: 30),
    ),
  ];

  void planMulticamSync() {
    final strategy = audio.MulticamSyncStrategy.fromId(syncStrategyId);
    syncStrategyId = strategy.id;
    syncPlan = const audio.MulticamSyncEngine().sync(
      config: audio.MulticamSyncConfig(
        strategy: strategy,
        frameRate: 30,
        referenceCameraId: 'cam_a',
        envelopeHopMs: 10,
      ),
      cameras: _phase19SyncCameras(),
    );
    final plan = syncPlan!;
    final offsets = [
      for (final alignment in plan.alignments)
        '${alignment.cameraId}:'
            '${alignment.relativeOffsetMs.toStringAsFixed(3)}ms/'
            '${alignment.offsetFrames.toStringAsFixed(3)}f/'
            'c${alignment.confidence.toStringAsFixed(4)}',
    ].join(' · ');
    final overlap = plan.commonOverlap;
    syncNote =
        '多机位对齐：strategy=${strategy.id} · ref=${plan.referenceCameraId} · '
        '$offsets · overlap=${overlap.hasCommonOverlap ? "yes" : "no"} '
        '${overlap.commonOverlapStartMs.toStringAsFixed(3)}-'
        '${overlap.commonOverlapEndMs.toStringAsFixed(3)} '
        '(${overlap.commonOverlapDurationMs.toStringAsFixed(3)} ms)';
    _storeDemoOrPlanningState('multicamSync', {
      'strategy': syncStrategyId,
      'reference': plan.referenceCameraId,
      'overlapMs': overlap.commonOverlapDurationMs,
    }, message: '已规划多机位时间码与音频对齐（未执行 FFmpeg）');
    status(syncNote!);
  }

  void setHighlightPreset(String id) {
    highlightPresetId = nle.HighlightReelConfig.byId(id).id;
    planHighlightReel();
  }

  void setHighlightPinHook(bool value) {
    highlightPinHook = value;
    if (highlightPlan != null) {
      planHighlightReel();
    } else {
      status(highlightPinHook ? '已开启黄金钩子置顶' : '已关闭黄金钩子置顶');
    }
  }

  nle.HighlightReelConfig _phase19HighlightConfig() {
    final base = nle.HighlightReelConfig.byId(highlightPresetId);
    highlightPresetId = base.id;
    if (highlightPinHook == base.pinGoldenHookFirst) {
      return base;
    }
    return nle.HighlightReelConfig(
      id: base.id,
      kind: base.kind,
      nameEn: base.nameEn,
      nameZh: base.nameZh,
      targetDurationMs: base.targetDurationMs,
      pinGoldenHookFirst: highlightPinHook,
      goldenHookMaxDurationMs: base.goldenHookMaxDurationMs,
      minSegmentDurationMs: base.minSegmentDurationMs,
      maxSegmentDurationMs: base.maxSegmentDurationMs,
      weights: base.weights,
      transitionOverlapMs: base.transitionOverlapMs,
      mergeGapMs: base.mergeGapMs,
    );
  }

  List<nle.HighlightCandidateSegment> _phase19HighlightCandidates() => [
    nle.HighlightCandidateSegment(
      id: 'hook',
      sourceStartMs: 1000,
      sourceEndMs: 5000,
      audioEnergy: 0.82,
      visualMotion: 0.74,
      subtitleKeywordScore: 0.55,
      preferredRole: nle.HighlightNarrativeRole.hook,
    ),
    nle.HighlightCandidateSegment(
      id: 'build',
      sourceStartMs: 12000,
      sourceEndMs: 16000,
      audioEnergy: 0.56,
      visualMotion: 0.52,
      subtitleKeywordScore: 0.40,
    ),
    nle.HighlightCandidateSegment(
      id: 'climax',
      sourceStartMs: 28000,
      sourceEndMs: 33000,
      audioEnergy: 0.98,
      visualMotion: 0.96,
      subtitleKeywordScore: 0.70,
    ),
    nle.HighlightCandidateSegment(
      id: 'cta',
      sourceStartMs: 50000,
      sourceEndMs: 54000,
      audioEnergy: 0.72,
      visualMotion: 0.60,
      subtitleKeywordScore: 0.80,
      preferredRole: nle.HighlightNarrativeRole.cta,
    ),
  ];

  void planHighlightReel() {
    final config = _phase19HighlightConfig();
    highlightPlan = const nle.HighlightReelPlanner().plan(
      candidates: _phase19HighlightCandidates(),
      config: config,
      sourceTotalDurationMs: 60000,
    );
    final plan = highlightPlan!;
    final roles = [for (final segment in plan.segments) segment.role.id]
        .join(',');
    highlightNote =
        '高光剪辑：preset=${config.id} · ${config.nameZh} · '
        'pin=${config.pinGoldenHookFirst} · '
        'duration=${plan.totalReelDurationMs} · '
        'coverage=${plan.sourceCoverageRatio.toStringAsFixed(3)} · '
        'roles=$roles';
    _storeDemoOrPlanningState('highlightReel', {
      'preset': highlightPresetId,
      'pinHook': highlightPinHook,
      'duration': plan.totalReelDurationMs,
      'coverage': plan.sourceCoverageRatio,
      'segments': plan.segments.length,
    }, message: '已规划高光钩子剪辑（未执行 FFmpeg）');
    status(highlightNote!);
  }

  void setProxyPolicy(String id) {
    final policy = doc.ProxyTranscodePolicy.builtInById(id);
    if (policy == null) {
      throw ArgumentError.value(id, 'id', 'unknown built-in proxy policy');
    }
    proxyPolicyId = policy.id;
    planProxyCache();
  }

  static const _phase19HashA =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
  static const _phase19HashB =
      'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
  static const _phase19HashC =
      'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';
  static const _phase19HashD =
      'dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd';
  static const _phase19HashStale =
      'eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee';

  List<doc.ProxySourceAsset> _phase19ProxyAssets() => [
    doc.ProxySourceAsset(
      assetId: 'clip_4k_hevc',
      width: 3840,
      height: 2160,
      codec: 'hevc',
      durationMs: 60000,
      sourceContentHash: _phase19HashA,
      frameRate: 30,
      bitrateKbps: 50000,
      bitDepth: 10,
    ),
    doc.ProxySourceAsset(
      assetId: 'clip_1080_h264',
      width: 1920,
      height: 1080,
      codec: 'h264',
      durationMs: 30000,
      sourceContentHash: _phase19HashB,
      frameRate: 30,
      bitrateKbps: 8000,
      bitDepth: 8,
    ),
    doc.ProxySourceAsset(
      assetId: 'clip_reuse_ok',
      width: 3840,
      height: 2160,
      codec: 'hevc',
      durationMs: 45000,
      sourceContentHash: _phase19HashC,
      frameRate: 24,
      bitrateKbps: 60000,
      bitDepth: 10,
    ),
    doc.ProxySourceAsset(
      assetId: 'clip_stale_4k',
      width: 3840,
      height: 2160,
      codec: 'av1',
      durationMs: 40000,
      sourceContentHash: _phase19HashD,
      frameRate: 30,
      bitrateKbps: 45000,
      bitDepth: 10,
    ),
  ];

  List<doc.ExistingProxyArtifact> _phase19ExistingProxies(String policyId) => [
    doc.ExistingProxyArtifact(
      assetId: 'clip_reuse_ok',
      policyId: policyId,
      sourceContentHash: _phase19HashC,
      path: 'cache/proxy/clip_reuse_ok.mov',
      sizeBytes: 12 * 1000 * 1000,
      isValid: true,
    ),
    doc.ExistingProxyArtifact(
      assetId: 'clip_stale_4k',
      policyId: policyId,
      sourceContentHash: _phase19HashStale,
      path: 'cache/proxy/clip_stale_4k.mov',
      sizeBytes: 8 * 1000 * 1000,
      isValid: true,
    ),
  ];

  List<doc.CacheEntry> _phase19CacheEntries() => [
    doc.CacheEntry(
      entryId: 'pinned_proxy',
      category: doc.CacheCategory.proxy,
      sizeBytes: 8 * 1000 * 1000,
      lastAccessedEpochMs: 19 * 24 * 60 * 60 * 1000,
      projectId: 'proj_open',
      assetId: 'hero_clip',
      pinned: true,
    ),
    doc.CacheEntry(
      entryId: 'active_preview',
      category: doc.CacheCategory.renderPreview,
      sizeBytes: 3 * 1000 * 1000,
      lastAccessedEpochMs: 19 * 24 * 60 * 60 * 1000,
      projectId: 'proj_open',
    ),
    doc.CacheEntry(
      entryId: 'locked_wave',
      category: doc.CacheCategory.waveformThumbnail,
      sizeBytes: 2 * 1000 * 1000,
      lastAccessedEpochMs: 18 * 24 * 60 * 60 * 1000,
      assetId: 'locked_clip',
    ),
    doc.CacheEntry(
      entryId: 'orphan_old',
      category: doc.CacheCategory.orphan,
      sizeBytes: 4 * 1000 * 1000,
      lastAccessedEpochMs: 2 * 24 * 60 * 60 * 1000,
    ),
    doc.CacheEntry(
      entryId: 'expired_proxy',
      category: doc.CacheCategory.proxy,
      sizeBytes: 5 * 1000 * 1000,
      lastAccessedEpochMs: 1 * 24 * 60 * 60 * 1000,
    ),
    doc.CacheEntry(
      entryId: 'lru_preview',
      category: doc.CacheCategory.renderPreview,
      sizeBytes: 6 * 1000 * 1000,
      lastAccessedEpochMs: 18 * 24 * 60 * 60 * 1000,
    ),
  ];

  void planProxyCache() {
    final policy =
        doc.ProxyTranscodePolicy.builtInById(proxyPolicyId) ??
        doc.ProxyTranscodePolicy.halfResH264Fast;
    proxyPolicyId = policy.id;
    proxyPlan = const doc.ProxyTranscodePlanner().plan(
      policy: policy,
      assets: _phase19ProxyAssets(),
      existingProxies: _phase19ExistingProxies(policy.id),
    );
    const nowEpochMs = 20 * 24 * 60 * 60 * 1000;
    cachePlan = const doc.CacheLifecycleManager().plan(
      policy: doc.CachePolicy.megabytes(
        maxQuotaMegabytes: 15,
        maxRetentionDays: 7,
      ),
      entries: _phase19CacheEntries(),
      nowEpochMs: nowEpochMs,
      activeProjectIds: const ['proj_open'],
      lockedAssetIds: const ['locked_clip'],
    );
    final transcode = proxyPlan!;
    final eviction = cachePlan!;
    final queue = [
      for (final job in transcode.jobs) '${job.assetId}:${job.action.name}',
    ].join(',');
    proxyNote =
        '代理缓存：policy=${policy.id} · '
        'skip=${transcode.summary.skipNotNeededCount} · '
        'reuse=${transcode.summary.reuseValidCount} · '
        'generate=${transcode.summary.generateNewCount} · '
        'rebuild=${transcode.summary.rebuildStaleCount} · '
        'net=${transcode.summary.estimatedNetDeltaBytes} · '
        'evicted=${eviction.decisions.where((item) => item.evicted).length} · '
        'reclaimed=${eviction.reclaimedBytes} · '
        'retained=${eviction.retainedBytes} · '
        'quota=${eviction.quotaSatisfied}';
    _storeDemoOrPlanningState('proxyCache', {
      'policy': proxyPolicyId,
      'generate': transcode.summary.generateNewCount,
      'rebuild': transcode.summary.rebuildStaleCount,
      'reuse': transcode.summary.reuseValidCount,
      'skip': transcode.summary.skipNotNeededCount,
      'evicted': eviction.decisions.where((item) => item.evicted).length,
      'queue': queue,
    }, message: '已规划代理转码与缓存生命周期（干跑，未写盘）');
    status(proxyNote!);
  }

  void setExportPreset(String id) {
    exportPresetId = exchange.ExportBudgetPreset.byId(id).presetId;
    planExportBudget();
  }

  void setExportScene(String id) {
    exportSceneId = exchange.ExportSceneComplexity.fromId(id).id;
    planExportBudget();
  }

  void planExportBudget() {
    final preset = exchange.ExportBudgetPreset.byId(exportPresetId);
    final scene = exchange.ExportSceneComplexity.fromId(exportSceneId);
    exportPresetId = preset.presetId;
    exportSceneId = scene.id;
    exportReport = const exchange.ExportBudgetPlanner().compare(
      exchange.ExportBudgetRequest(
        durationSeconds: 180,
        sourceWidth: 3840,
        sourceHeight: 2160,
        sourceFps: 60,
        sceneComplexity: scene,
        preset: preset,
      ),
    );
    final report = exportReport!;
    final recommended = report.recommendedPlan;
    exportNote =
        '导出预算：preset=${preset.presetId} · scene=${scene.id} · '
        'rec=${recommended.codec.id} · '
        '${recommended.outputWidth}x${recommended.outputHeight} @ '
        '${recommended.outputFps.toStringAsFixed(3)} · '
        '${recommended.videoBitrateKbps} kbps · '
        'q=${recommended.qualityScore.toStringAsFixed(1)} · '
        'vmaf=${recommended.estimatedVmafLow.toStringAsFixed(1)}-'
        '${recommended.estimatedVmafHigh.toStringAsFixed(1)} · '
        'size=${recommended.estimatedTotalSizeMb.toStringAsFixed(2)} MB · '
        '2pass=${recommended.recommendTwoPass}';
    _storeDemoOrPlanningState('exportBudget', {
      'preset': exportPresetId,
      'scene': exportSceneId,
      'codec': recommended.codec.id,
      'width': recommended.outputWidth,
      'height': recommended.outputHeight,
      'fps': recommended.outputFps,
      'quality': recommended.qualityScore,
    }, message: '已规划导出体积预算与画质对比（未编码）');
    status(exportNote!);
  }

  void setCleanupPreset(String id) {
    cleanupPresetId = audio.DialogueCleanupPresetId.fromId(id).id;
    planDialogueCleanup();
  }

  audio.DialogueDiagnosticProfile _phase20CleanupProfile() =>
      audio.DialogueDiagnosticProfile(
        integratedLufs: -12,
        truePeakDbTp: -0.5,
        noiseFloorDb: -40,
        lowFreqRumbleDb: -4,
        sibilanceExcessDb: 6,
        reverbRt60Sec: 0.35,
      );

  void planDialogueCleanup() {
    final presetId = audio.DialogueCleanupPresetId.fromId(cleanupPresetId);
    cleanupPresetId = presetId.id;
    cleanupPlan = const audio.DialogueCleanupPlanner().plan(
      profile: _phase20CleanupProfile(),
      presetId: presetId,
    );
    final plan = cleanupPlan!;
    final estimate = plan.estimate;
    cleanupNote =
        '人声清音：preset=${plan.presetId.id} · '
        'snr=${estimate.estimatedSnrImprovementDb.toStringAsFixed(3)} dB · '
        'rumble=${estimate.estimatedRumbleReductionDb.toStringAsFixed(3)} dB · '
        'sibilance=${estimate.estimatedSibilanceReductionDb.toStringAsFixed(3)} dB · '
        'lufs=${estimate.estimatedOutputLufs.toStringAsFixed(3)} · '
        'peak=${estimate.estimatedOutputTruePeakDbTp.toStringAsFixed(3)} dBTP';
    _storeDemoOrPlanningState('dialogueCleanup', {
      'preset': cleanupPresetId,
      'snr': estimate.estimatedSnrImprovementDb,
      'rumble': estimate.estimatedRumbleReductionDb,
      'sibilance': estimate.estimatedSibilanceReductionDb,
    }, message: '已规划人声清音与修复链（未运行 FFmpeg）');
    status(cleanupNote!);
  }

  void setDetectorPreset(String id) {
    detectorPresetId = nle.SceneCutConfig.byId(id).id;
    planSceneCutDetector();
  }

  List<nle.FrameChangeSample> _phase20SceneCutSamples({
    int durationMs = 9000,
    double fps = 30,
    List<int> cutTimestampsMs = const [2000, 4500, 7000],
  }) {
    final frameCount = (durationMs / 1000.0 * fps).round();
    final cutFrames = {
      for (final stamp in cutTimestampsMs) (stamp / 1000.0 * fps).round(),
    };
    return [
      for (var i = 0; i < frameCount; i++)
        nle.FrameChangeSample(
          frameIndex: i,
          timestampMs: (i / fps * 1000.0).round(),
          sceneScore: cutFrames.contains(i) ? 0.85 : 0.02,
          lumaMean: 0.45,
          histogramDiff: cutFrames.contains(i) ? 0.85 : 0.02,
        ),
    ];
  }

  void planSceneCutDetector() {
    final config = nle.SceneCutConfig.byId(detectorPresetId);
    detectorPresetId = config.id;
    detectorPlan = const nle.SceneCutDetectorPlanner().plan(
      config: config,
      sourceDurationMs: 9000,
      samples: _phase20SceneCutSamples(),
    );
    final plan = detectorPlan!;
    final cuts = [
      for (final cut in plan.cuts) '${cut.kind.id}@${cut.timestampMs}ms',
    ].join(',');
    final shots = [
      for (final shot in plan.shots) '${shot.shotId}:${shot.durationMs}',
    ].join(',');
    detectorNote =
        '镜头切点：preset=${config.id} · cuts=${plan.cuts.length} $cuts · '
        'shots=${plan.shots.length} $shots · '
        'slices=${plan.ffmpegSliceCommands.length}';
    _storeDemoOrPlanningState('sceneCutDetector', {
      'preset': detectorPresetId,
      'cutCount': plan.cuts.length,
      'shotCount': plan.shots.length,
    }, message: '已规划镜头切点检测与分镜切片（未运行 FFmpeg）');
    status(detectorNote!);
  }

  doc.TimelineHealthSnapshot _phase20HealthSnapshot() =>
      doc.TimelineHealthSnapshot(
        projectId: 'p20-health',
        timelineId: 'timeline-health',
        programDurationMs: 2000,
        tracks: [
          doc.TimelineHealthTrack(
            trackId: 'v1',
            kind: doc.TimelineHealthTrackKind.video,
            clips: [
              doc.TimelineHealthClip(
                clipId: 'c1',
                trackId: 'v1',
                assetId: 'asset-a',
                startMs: 0,
                endMs: 1000,
                sourceInMs: 0,
                sourceOutMs: 1000,
              ),
              doc.TimelineHealthClip(
                clipId: 'c2',
                trackId: 'v1',
                assetId: 'asset-a',
                startMs: 1040,
                endMs: 2000,
                sourceInMs: 0,
                sourceOutMs: 960,
              ),
            ],
          ),
          doc.TimelineHealthTrack(
            trackId: 'a1',
            kind: doc.TimelineHealthTrackKind.audio,
            clips: [
              doc.TimelineHealthClip(
                clipId: 'c-audio',
                trackId: 'a1',
                assetId: 'asset-b',
                startMs: 0,
                endMs: 2000,
                sourceInMs: 0,
                sourceOutMs: 2000,
              ),
            ],
          ),
          doc.TimelineHealthTrack(
            trackId: 'empty-v',
            kind: doc.TimelineHealthTrackKind.video,
          ),
          doc.TimelineHealthTrack(
            trackId: 's1',
            kind: doc.TimelineHealthTrackKind.subtitle,
          ),
        ],
        captions: [
          doc.TimelineHealthCaption(
            captionId: 'cap-ok',
            trackId: 's1',
            startMs: 0,
            endMs: 800,
            text: 'Intro',
          ),
          doc.TimelineHealthCaption(
            captionId: 'cap-empty',
            trackId: 's1',
            startMs: 900,
            endMs: 1100,
            text: '   ',
          ),
          doc.TimelineHealthCaption(
            captionId: 'cap-overrun',
            trackId: 's1',
            startMs: 1600,
            endMs: 2400,
            text: 'Outro overflow',
          ),
        ],
        keyframes: [
          doc.TimelineHealthKeyframe(
            keyframeId: 'kf-ok',
            clipId: 'c1',
            property: 'opacity',
            timeMs: 500,
            value: 0.5,
          ),
          doc.TimelineHealthKeyframe(
            keyframeId: 'kf-clamp',
            clipId: 'c1',
            property: 'opacity',
            timeMs: 1500,
            value: 0.2,
          ),
          doc.TimelineHealthKeyframe(
            keyframeId: 'kf-orphan',
            clipId: 'missing-clip',
            property: 'opacity',
            timeMs: 200,
            value: 1,
          ),
        ],
        assets: [
          doc.TimelineHealthAsset(
            assetId: 'asset-a',
            isOnline: true,
            durationMs: 10000,
          ),
          doc.TimelineHealthAsset(
            assetId: 'asset-b',
            isOnline: true,
            durationMs: 10000,
          ),
          doc.TimelineHealthAsset(
            assetId: 'orphan-asset',
            isOnline: true,
            durationMs: 4000,
          ),
        ],
      );

  void planTimelineHealth() {
    final snapshot = _phase20HealthSnapshot();
    healthReport = const doc.TimelineAutoFixPlanner().plan(snapshot);
    final report = healthReport!;
    healthPreview = const doc.TimelineAutoFixPlanner().applySafeFixes(
      snapshot,
      report,
    );
    final preview = healthPreview!;
    final kinds = [for (final action in report.fixActions) action.kind.name]
        .join(',');
    healthNote =
        '时间线体检：score=${report.healthScore} · grade=${report.grade.name} · '
        'issues=${report.stats.issueCount} '
        'e${report.stats.errorCount}/w${report.stats.warningCount}/'
        'i${report.stats.infoCount} · fixes=${report.fixActions.length} '
        '$kinds · manual=${report.manualReviewIssueIds.length} · '
        'preview=${preview.appliedActions.length}';
    _storeDemoOrPlanningState('timelineHealth', {
      'score': report.healthScore,
      'grade': report.grade.name,
      'issues': report.stats.issueCount,
      'fixes': report.fixActions.length,
    }, message: '已规划时间线健康体检与无损修复预览');
    status(healthNote!);
  }

  void setMatrixPreset(String id) {
    matrixPresetId = exchange.DeliverableMatrixSpec.byId(id).presetId ?? id;
    planDeliverableMatrix();
  }

  void planDeliverableMatrix() {
    final spec = exchange.DeliverableMatrixSpec.byId(
      matrixPresetId,
      projectName: 'Studio Phase20',
      deliveryDate: '2026-12-04',
      durationSeconds: 60,
      sourceWidth: 1920,
      sourceHeight: 1080,
      sourceFps: 30,
      versionTag: 'v20',
      hasSafeZoneVerified: true,
    );
    matrixPresetId = spec.presetId ?? matrixPresetId;
    matrixPlan = const exchange.DeliverableMatrixPlanner().plan(spec);
    final plan = matrixPlan!;
    matrixNote =
        '交付矩阵：preset=${spec.presetId} · variants=${plan.totalVariants} '
        'ready=${plan.readyVariants} blocked=${plan.blockedVariants} · '
        'size=${plan.totalEstimatedSizeMb.toStringAsFixed(2)} MB · '
        'render=${plan.totalEstimatedRenderSeconds.toStringAsFixed(2)} s';
    _storeDemoOrPlanningState('deliverableMatrix', {
      'preset': matrixPresetId,
      'variants': plan.totalVariants,
      'sizeMb': plan.totalEstimatedSizeMb,
      'renderSeconds': plan.totalEstimatedRenderSeconds,
    }, message: '已规划多版本批量交付矩阵（未编码）');
    status(matrixNote!);
  }

  void setConformPreset(String id) {
    conformPresetId = audio.LoudnessConformPreset.fromId(id).id.id;
    planLoudnessConform();
  }

  audio.LoudnessConformInput _phase21ConformInput() =>
      audio.LoudnessConformInput(
        integratedLufs: -9.5,
        shortTermLufs: -9.4,
        loudnessRangeLu: 0.0,
        truePeakDbTp: -0.2,
      );

  void planLoudnessConform() {
    final preset = audio.LoudnessConformPreset.fromId(conformPresetId);
    conformPresetId = preset.id.id;
    conformPlan = const audio.LoudnessConformPlanner().plan(
      input: _phase21ConformInput(),
      preset: preset,
    );
    final plan = conformPlan!;
    conformNote =
        '演示测量预设（非真实 PCM 响度）· 响度合规：preset=${plan.preset.id.id} · '
        'gain=${plan.requiredGainDb.toStringAsFixed(3)} dB · '
        'I=${plan.estimate.estimatedIntegratedLufs.toStringAsFixed(3)} LUFS · '
        'TP=${plan.estimate.estimatedTruePeakDbTp.toStringAsFixed(3)} dBTP · '
        'twoPass=${plan.recommendTwoPass} · limiter=${plan.limiterRequired}';
    final d = Map<String, dynamic>.from(data);
    d['loudnessConform'] = {
      'preset': conformPresetId,
      'gain': plan.requiredGainDb,
      'estimatedI': plan.estimate.estimatedIntegratedLufs,
      'estimatedTp': plan.estimate.estimatedTruePeakDbTp,
    };
    // D5: demo loudness preset stays out of undo history.
    status(conformNote!);
  }

  void setBrollPreset(String id) {
    brollPresetId = nle.BrollInsertConfig.byId(id).id;
    planBrollInsert();
  }

  List<nle.DialogueCue> _phase21BrollCues() => [
    nle.DialogueCue(
      cueId: 'cue_intro',
      startMs: 200,
      endMs: 1400,
      keywords: const ['forest'],
      topicTags: const ['nature'],
    ),
    nle.DialogueCue(
      cueId: 'cue_city',
      startMs: 3000,
      endMs: 5000,
      keywords: const ['city', 'skyline'],
      topicTags: const ['urban'],
    ),
    nle.DialogueCue(
      cueId: 'cue_ocean',
      startMs: 5600,
      endMs: 7500,
      keywords: const ['ocean'],
      topicTags: const ['water'],
    ),
  ];

  List<nle.BrollCandidate> _phase21BrollCandidates() => [
    nle.BrollCandidate(
      clipId: 'broll_red',
      durationMs: 4000,
      tags: const ['city', 'skyline'],
      priority: 8,
      sourceLabel: 'red plate',
    ),
    nle.BrollCandidate(
      clipId: 'broll_blue',
      durationMs: 4000,
      tags: const ['ocean', 'water'],
      priority: 7,
      sourceLabel: 'blue plate',
    ),
    nle.BrollCandidate(
      clipId: 'broll_yellow',
      durationMs: 3000,
      tags: const ['forest', 'nature'],
      priority: 3,
      sourceLabel: 'yellow plate',
    ),
  ];

  void planBrollInsert() {
    final config = nle.BrollInsertConfig.byId(brollPresetId);
    brollPresetId = config.id;
    brollPlan = const nle.BrollInsertPlanner().plan(
      config: config,
      sourceDurationMs: 8000,
      cues: _phase21BrollCues(),
      candidates: _phase21BrollCandidates(),
    );
    final plan = brollPlan!;
    final windows = [
      for (final insert in plan.inserts)
        '${insert.insertId} ${insert.clipId} '
            '${insert.videoStartMs}-${insert.videoEndMs}',
    ].join(',');
    brollNote =
        'B 卷插镜：preset=${config.id} · inserts=${plan.inserts.length} '
        '$windows · coverage=${plan.coverage.coverageRatio.toStringAsFixed(4)} · '
        'suppressed=${plan.suppressed.length}';
    _storeDemoOrPlanningState('brollInsert', {
      'preset': brollPresetId,
      'insertCount': plan.inserts.length,
      'coverage': plan.coverage.coverageRatio,
    }, message: '已规划对白驱动 B 卷插镜（未运行 FFmpeg）');
    status(brollNote!);
  }

  doc.ReviewCommentStore _phase21ClientReviewStore() {
    const sessionId = 'session-p21';
    const createdAt = 1700000000000;
    final session = doc.ReviewSession(
      sessionId: sessionId,
      round: 1,
      projectId: 'project-p21',
      timelineId: 'timeline-p21',
      title: 'Phase 21 Client Review',
      createdAtEpochMs: createdAt,
      createdBy: 'client-ada',
      programDurationMs: 8000,
    );
    final comments = [
      doc.ReviewComment(
        commentId: 'c-blocker',
        sessionId: sessionId,
        startMs: 800,
        severity: doc.ReviewSeverity.blocker,
        status: doc.ReviewStatus.open,
        authorId: 'client-ada',
        body: 'Hook typography is unreadable.',
        createdAtEpochMs: createdAt,
        updatedAtEpochMs: createdAt,
      ),
      doc.ReviewComment(
        commentId: 'c-fix-a',
        sessionId: sessionId,
        startMs: 3000,
        endMs: 4500,
        severity: doc.ReviewSeverity.shouldFix,
        status: doc.ReviewStatus.open,
        authorId: 'client-ada',
        assigneeId: 'editor-li',
        body: 'B-roll does not match the city mention.',
        createdAtEpochMs: createdAt,
        updatedAtEpochMs: createdAt,
      ),
      doc.ReviewComment(
        commentId: 'c-fix-b',
        sessionId: sessionId,
        startMs: 4000,
        endMs: 5200,
        severity: doc.ReviewSeverity.nit,
        status: doc.ReviewStatus.open,
        authorId: 'client-ben',
        body: 'Lower-third overlaps the skyline.',
        createdAtEpochMs: createdAt,
        updatedAtEpochMs: createdAt,
      ),
      doc.ReviewComment(
        commentId: 'c-praise',
        sessionId: sessionId,
        startMs: 7000,
        endMs: 7800,
        severity: doc.ReviewSeverity.praise,
        status: doc.ReviewStatus.open,
        authorId: 'client-ada',
        body: 'Nice ending sting.',
        createdAtEpochMs: createdAt,
        updatedAtEpochMs: createdAt,
      ),
    ];
    return doc.ReviewCommentStore(session: session, comments: comments).resolve(
      commentId: 'c-praise',
      actorId: 'editor-li',
      actedAtEpochMs: createdAt + 60000,
      reason: 'Noted, no picture change.',
      eventId: 'evt-resolve-praise',
    );
  }

  void planClientReview() {
    final store = _phase21ClientReviewStore();
    const exporter = doc.ReviewPacketExporter();
    clientReviewStore = store;
    clientReviewPacket = exporter.exportPacket(store);
    clientReviewMarkdown = exporter.exportMarkdown(store);
    final packet = clientReviewPacket!;
    final conflicts = packet.conflicts.length;
    clientReviewNote =
        '客户审片：comments=${packet.comments.length} · '
        'open=${packet.stats.openCount} · blockers=${packet.stats.blockerOpenCount} · '
        'resolved=${packet.stats.resolvedCount} · '
        'unresolved=${packet.stats.unresolvedCount} · conflicts=$conflicts';
    _storeDemoOrPlanningState('clientReview', {
      'comments': packet.comments.length,
      'open': packet.stats.openCount,
      'resolved': packet.stats.resolvedCount,
      'conflicts': conflicts,
    }, message: '已规划客户审片批注、决议与审片包导出');
    status(clientReviewNote!);
  }

  void setLookMatchStrength(double strength) {
    lookMatchStrength = strength;
    planLookMatch();
  }

  void planLookMatch() {
    final reference = color.GradeRecipe(
      shotId: 'hero',
      recipeId: 'hero-look',
      exposureEv: 0.8,
      temperatureKelvin: 5600,
      tint: 4,
      contrast: 1.15,
      saturation: 1.2,
    );
    lookMatchPlan = color.LookMatchPlanner().plan(
      referenceRecipe: reference,
      targets: [
        color.LookMatchTargetShot(shotId: 'shot_a'),
        color.LookMatchTargetShot(shotId: 'shot_b'),
      ],
      transferStrength: lookMatchStrength,
    );
    final plan = lookMatchPlan!;
    final ev = [
      for (final item in plan.transfers)
        '${item.shotId}:${item.transferredRecipe.exposureEv.toStringAsFixed(3)}',
    ].join(',');
    lookMatchNote =
        '调色迁移：strength=${plan.transferStrength.toStringAsFixed(2)} · '
        'shots=${plan.totalShots} · ev=$ev · '
        'meanEv=${plan.meanAbsExposureDelta.toStringAsFixed(3)} · '
        'clamped=${plan.clampedShotCount}';
    _storeDemoOrPlanningState('lookMatch', {
      'strength': plan.transferStrength,
      'shots': plan.totalShots,
      'meanEv': plan.meanAbsExposureDelta,
    }, message: '已规划镜头级调色配方迁移（未渲染）');
    status(lookMatchNote!);
  }

  void setRoomTonePreset(String id) {
    roomTonePresetId = audio.RoomTonePresetId.fromId(id).id;
    planRoomTone();
  }

  audio.RoomToneInput _phase22RoomToneInput() => audio.RoomToneInput(
    sampleRateHz: 48000,
    programDurationSec: 6.0,
    gaps: [audio.RoomToneGap(id: 'jump_cut', startSec: 2.0, endSec: 2.8)],
    windows: [
      audio.RoomToneSampleWindow(
        id: 'speech',
        startSec: 0.0,
        endSec: 1.5,
        rmsDb: -14.009738,
        speechLikelihood: 0.95,
        musicLikelihood: 0.0,
        windRumbleDb: -34.009738,
      ),
      audio.RoomToneSampleWindow(
        id: 'bed',
        startSec: 1.5,
        endSec: 2.0,
        rmsDb: -43.198232,
        speechLikelihood: 0.0,
        musicLikelihood: 0.0,
        windRumbleDb: -55.0,
      ),
      audio.RoomToneSampleWindow(
        id: 'wind',
        startSec: 4.5,
        endSec: 5.5,
        rmsDb: -23.135547,
        speechLikelihood: 0.0,
        musicLikelihood: 0.0,
        windRumbleDb: -23.242740,
      ),
    ],
  );

  void planRoomTone() {
    final preset = audio.RoomTonePreset.fromId(roomTonePresetId);
    roomTonePresetId = preset.id.id;
    roomTonePlan = const audio.RoomTonePlanner().plan(
      input: _phase22RoomToneInput(),
      preset: preset,
    );
    final plan = roomTonePlan!;
    final fill = plan.fills.isEmpty ? null : plan.fills.first;
    roomToneNote =
        '房间声填补：preset=${plan.preset.id.id} · '
        'canFill=${plan.canFill} · '
        'selected=${fill?.sample?.id ?? "none"} · '
        'looped=${fill?.looped ?? false} · '
        'loop=${fill?.loopCount ?? 0} · '
        'size=${fill?.cycleSamples ?? 0} · '
        'xfade=${(fill?.edgeCrossfadeSec ?? 0).toStringAsFixed(3)}/'
        '${(fill?.loopCrossfadeSec ?? 0).toStringAsFixed(3)}s';
    _storeDemoOrPlanningState('roomTone', {
      'preset': roomTonePresetId,
      'canFill': plan.canFill,
      'selected': fill?.sample?.id,
      'looped': fill?.looped,
      'loopCount': fill?.loopCount,
    }, message: '已规划房间声填补（未运行 FFmpeg）');
    status(roomToneNote!);
  }

  void setFillerCutPreset(String id) {
    fillerCutPresetId = nle.FillerCutConfig.byId(id).id;
    planFillerCut();
  }

  List<nle.FillerCutWordTimestamp> _phase22FillerWords() => [
    nle.FillerCutWordTimestamp(
      wordIndex: 0,
      text: 'Um',
      startMs: 0,
      endMs: 400,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 1,
      text: 'today',
      startMs: 400,
      endMs: 1000,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 2,
      text: 'we',
      startMs: 1000,
      endMs: 1600,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 3,
      text: 'talk',
      startMs: 1600,
      endMs: 2000,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 4,
      text: 'um',
      startMs: 2000,
      endMs: 2400,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 5,
      text: 'about',
      startMs: 2400,
      endMs: 3200,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 6,
      text: 'you',
      startMs: 3200,
      endMs: 3500,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 7,
      text: 'know',
      startMs: 3500,
      endMs: 3800,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 8,
      text: 'like',
      startMs: 3800,
      endMs: 4100,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 9,
      text: 'a',
      startMs: 4100,
      endMs: 4300,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 10,
      text: 'plan',
      startMs: 4300,
      endMs: 4800,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 11,
      text: 'and',
      startMs: 4800,
      endMs: 5200,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 12,
      text: '嗯',
      startMs: 5200,
      endMs: 5600,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 13,
      text: 'ideas',
      startMs: 5600,
      endMs: 6400,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 14,
      text: 'uh',
      startMs: 6400,
      endMs: 6800,
      locked: true,
    ),
    nle.FillerCutWordTimestamp(
      wordIndex: 15,
      text: 'thanks',
      startMs: 6800,
      endMs: 8000,
    ),
  ];

  void planFillerCut() {
    final config = nle.FillerCutConfig.byId(fillerCutPresetId);
    fillerCutPresetId = config.id;
    const planner = nle.FillerCutPlanner();
    final missing = planner.plan(config: config, sourceDurationMs: 8000);
    fillerCutMissingCode = missing.errorCode;
    fillerCutOutcome = planner.plan(
      config: config,
      sourceDurationMs: 8000,
      words: _phase22FillerWords(),
    );
    final outcome = fillerCutOutcome!;
    fillerCutPlan = outcome.plan;
    final plan = fillerCutPlan;
    final cuts = plan == null
        ? ''
        : [
            for (final cut in plan.cuts)
              '${cut.startMs}-${cut.endMs} ${cut.matchedLexeme}',
          ].join(',');
    final suppressed = plan == null
        ? ''
        : [
            for (final hit in plan.suppressed)
              '${hit.matchedLexeme}:${hit.reason}',
          ].join(',');
    fillerCutNote =
        '填充词切除：preset=${config.id} · '
        'missing=${fillerCutMissingCode ?? "none"} · '
        'ok=${outcome.isOk} · cuts=${plan?.cuts.length ?? 0} $cuts · '
        'suppressed=$suppressed · remaining=${plan?.remainingDurationMs ?? 0}';
    _storeDemoOrPlanningState('fillerCut', {
      'preset': fillerCutPresetId,
      'missing': fillerCutMissingCode,
      'cutCount': plan?.cuts.length ?? 0,
      'remainingMs': plan?.remainingDurationMs,
    }, message: '已规划口头禅/填充词切除（未运行 FFmpeg）');
    status(fillerCutNote!);
  }

  void setCaptionBurninPreset(String id) {
    captionBurninPresetId = motion.CaptionStylePreset.byId(id).id;
    planCaptionBurnin();
  }

  void planCaptionBurnin() {
    final preset = motion.CaptionStylePreset.byId(captionBurninPresetId);
    captionBurninPresetId = preset.id;
    captionBurninPlan = const motion.CaptionBurninPlanner().plan(
      motion.CaptionBurninRequest(
        frame: motion.CaptionFrameSize(width: 360, height: 640),
        presetId: captionBurninPresetId,
        words: [
          motion.CaptionWordCue(
            text: 'HELLO',
            startMs: 0,
            endMs: 800,
            lineId: 'hook',
          ),
          motion.CaptionWordCue(
            text: 'WORLD',
            startMs: 800,
            endMs: 1600,
            lineId: 'hook',
          ),
          motion.CaptionWordCue(
            text: 'CREW',
            startMs: 1600,
            endMs: 2400,
            lineId: 'hook',
          ),
        ],
      ),
    );
    final plan = captionBurninPlan!;
    final box = plan.safeRectPx;
    captionBurninNote =
        '花字烧录：preset=${plan.presetId} · '
        'frame=${plan.frame.width}x${plan.frame.height} · '
        'safe=${box.x},${box.y},${box.width},${box.height} · '
        'highlight=${plan.typography.highlightColor.toHex()} · '
        'words=${plan.words.length} · hash=${plan.canonicalHash}';
    _storeDemoOrPlanningState('captionBurnin', {
      'preset': captionBurninPresetId,
      'hash': plan.canonicalHash,
      'safe': '${box.x},${box.y},${box.width},${box.height}',
    }, message: '已规划字级高亮社交花字烧录（未运行 FFmpeg）');
    status(captionBurninNote!);
  }

  void setChromaKeyPreset(String id) {
    chromaKeyPresetId = motion.ChromaKeyPreset.byId(id).id;
    planChromaKey();
  }

  void planChromaKey() {
    final preset = motion.ChromaKeyPreset.byId(chromaKeyPresetId);
    chromaKeyPresetId = preset.id;
    chromaKeyPlan = const motion.ChromaKeyPlanner().plan(
      motion.ChromaKeyRequest(
        preset: preset,
        background: motion.ChromaKeyBackground.solid(
          motion.ChromaKeyRgb.defaultReplacement,
        ),
        width: 320,
        height: 240,
        frameRate: 30,
        intent: motion.ChromaKeyOutputIntent.export,
        generatePreviewFrame: true,
        previewFrameIndex: 0,
      ),
    );
    final plan = chromaKeyPlan!;
    chromaKeyNote =
        '色键抠像：preset=${plan.request.preset.id} · '
        'similarity=${plan.request.preset.similarity.toStringAsFixed(2)} · '
        'shrinkPx=${plan.edgeShrinkPixels} · '
        'export=${plan.exportPixelFormat} · '
        'preview=${plan.previewPixelFormat}';
    _storeDemoOrPlanningState('chromaKey', {
      'preset': chromaKeyPresetId,
      'edgeShrinkPixels': plan.edgeShrinkPixels,
      'exportFormat': plan.exportPixelFormat,
    }, message: '已规划色键抠像与溢色抑制（未运行 FFmpeg）');
    status(chromaKeyNote!);
  }

  void setDubConformPreset(String id) {
    dubConformPresetId = audio.DubConformPreset.fromId(id).id.id;
    planDubConform();
  }

  void planDubConform() {
    final preset = audio.DubConformPreset.fromId(dubConformPresetId);
    dubConformPresetId = preset.id.id;
    const planner = audio.DubConformPlanner();
    final missing = planner.plan(
      input: audio.DubConformInput(),
      preset: preset,
    );
    dubConformMissingCode = [
      for (final warning in missing.warnings) warning.code,
    ].join(',');
    dubConformPlan = planner.plan(
      input: audio.DubConformInput(
        measuredDurationSec: 5.0,
        targetDurationSec: 4.0,
      ),
      preset: preset,
    );
    final plan = dubConformPlan!;
    dubConformNote =
        '配音时值对齐：preset=${plan.preset.id.id} · '
        'canConform=${plan.canConform} · '
        'required=${plan.requiredRate} · '
        'applied=${plan.appliedRate} · '
        'clamped=${plan.rateClamped} · '
        'expected=${plan.expectedOutputDurationSec}s · '
        'remainder=${plan.remainderSec}s · '
        'missing=${dubConformMissingCode ?? "none"} · '
        'warnings=${[for (final warning in plan.warnings) warning.code].join(",")}'
        ' · filter=${plan.filterGraph}';
    _storeDemoOrPlanningState('dubConform', {
      'preset': dubConformPresetId,
      'appliedRate': plan.appliedRate,
      'rateClamped': plan.rateClamped,
      'remainderSec': plan.remainderSec,
      'missing': dubConformMissingCode,
    }, message: '已规划配音/旁白时值对齐（未运行 FFmpeg）');
    status(dubConformNote!);
  }

  void setSpeakerEnergyPreset(String id) {
    speakerEnergyPresetId = nle.SpeakerEnergyAutoSwitchConfig.byId(id).id;
    planSpeakerEnergy();
  }

  List<nle.SpeakerEnergyAngleInput> _phase23SpeakerEnergyAngles() {
    nle.EnergyEnvelopeSample sample(int timestampMs, double energy) =>
        nle.EnergyEnvelopeSample(timestampMs: timestampMs, energy: energy);
    nle.SpeakerEnergyAngleInput angle(
      String id,
      List<nle.EnergyEnvelopeSample> samples, {
      bool isMaster = false,
    }) => nle.SpeakerEnergyAngleInput(
      angleId: id,
      energySamples: samples,
      isMaster: isMaster,
    );
    return [
      angle('cam_a', [sample(0, 0.85), sample(3000, 0.08)], isMaster: true),
      angle('cam_b', [sample(0, 0.08), sample(3000, 0.90), sample(6000, 0.08)]),
      angle('cam_c', [sample(0, 0.08), sample(6000, 0.88)]),
    ];
  }

  void planSpeakerEnergy() {
    final config = nle.SpeakerEnergyAutoSwitchConfig.byId(
      speakerEnergyPresetId,
    );
    speakerEnergyPresetId = config.id;
    speakerEnergyOutcome = const nle.SpeakerEnergyAutoSwitchPlanner().plan(
      config: config,
      sourceDurationMs: 8000,
      angles: _phase23SpeakerEnergyAngles(),
    );
    final outcome = speakerEnergyOutcome!;
    speakerEnergyPlan = outcome.plan;
    final plan = speakerEnergyPlan;
    final cuts = plan == null
        ? ''
        : [for (final cut in plan.cuts) '${cut.atMs}:${cut.toAngleId}']
              .join(',');
    final shots = plan == null
        ? ''
        : [
            for (final shot in plan.shots)
              '${shot.startMs}-${shot.endMs}:${shot.angleId}',
          ].join(',');
    speakerEnergyNote =
        '讲者能量自动切换：preset=${config.id} · '
        'ok=${outcome.isOk} · cuts=$cuts · shots=$shots · '
        'audioLocked=${plan?.audioTrack.lockedMaster ?? false} · '
        'audioAngle=${plan?.audioTrack.masterAngleId ?? "none"}';
    _storeDemoOrPlanningState('speakerEnergy', {
      'preset': speakerEnergyPresetId,
      'ok': outcome.isOk,
      'cutCount': plan?.cuts.length ?? 0,
      'audioLocked': plan?.audioTrack.lockedMaster,
    }, message: '已规划讲者能量多机位自动切换（未运行 FFmpeg）');
    status(speakerEnergyNote!);
  }

  void setChapterSuggestPreset(String id) {
    final preset = doc.ChapterSuggestPreset.tryById(id);
    if (preset == null) {
      throw ArgumentError.value(id, 'id', 'unknown chapter-suggest preset');
    }
    chapterSuggestPresetId = preset.id;
    planChapterSuggest();
  }

  doc.ChapterSuggestRequest _phase23ChapterSuggestRequest(String presetId) =>
      doc.ChapterSuggestRequest(
        programDurationMs: 60000,
        presetId: presetId,
        captions: [
          doc.ChapterSuggestCue(text: 'Cold Open', startMs: 0, endMs: 8000),
          doc.ChapterSuggestCue(
            text: 'Studio Interview',
            startMs: 20000,
            endMs: 32000,
          ),
          doc.ChapterSuggestCue(
            text: 'Q&A Highlights',
            startMs: 40000,
            endMs: 52000,
          ),
        ],
        pauses: [
          doc.ChapterSuggestPause(startMs: 18000, endMs: 20000),
          doc.ChapterSuggestPause(atMs: 38000, durationMs: 2000),
        ],
        highlights: [
          doc.ChapterSuggestHighlight(
            startMs: 20000,
            endMs: 32000,
            title: 'Studio Interview',
          ),
          doc.ChapterSuggestHighlight(
            startMs: 40000,
            endMs: 52000,
            title: 'Q&A Highlights',
          ),
        ],
      );

  void planChapterSuggest() {
    final preset = doc.ChapterSuggestPreset.tryById(chapterSuggestPresetId);
    if (preset == null) {
      throw ArgumentError.value(
        chapterSuggestPresetId,
        'chapterSuggestPresetId',
        'unknown chapter-suggest preset',
      );
    }
    chapterSuggestPresetId = preset.id;
    const planner = doc.ChapterSuggestPlanner();
    final missing = planner.plan(
      doc.ChapterSuggestRequest(
        programDurationMs: 60000,
        presetId: chapterSuggestPresetId,
      ),
    );
    chapterSuggestMissingCode = missing.errorCode;
    chapterSuggestPlan = planner.plan(
      _phase23ChapterSuggestRequest(chapterSuggestPresetId),
    );
    final plan = chapterSuggestPlan!;
    final markers = [
      for (final marker in plan.markers) '${marker.startMs} ${marker.title}',
    ].join(' · ');
    chapterSuggestNote =
        '自动章节建议：preset=${plan.presetId} · '
        'ok=${plan.ok} · missing=${chapterSuggestMissingCode ?? "none"} · '
        'chapters=${plan.markers.length} · $markers · '
        'hash=${plan.canonicalHash}';
    _storeDemoOrPlanningState('chapterSuggest', {
      'preset': chapterSuggestPresetId,
      'ok': plan.ok,
      'missing': chapterSuggestMissingCode,
      'chapterCount': plan.markers.length,
      'hash': plan.canonicalHash,
    }, message: '已规划自动章节建议（未运行 FFmpeg）');
    status(chapterSuggestNote!);
  }

  void setDeliveryBumperPreset(String id) {
    deliveryBumperPresetId = motion.DeliveryBumperPreset.byId(id).id;
    planDeliveryBumper();
  }

  void planDeliveryBumper() {
    final preset = motion.DeliveryBumperPreset.byId(deliveryBumperPresetId);
    deliveryBumperPresetId = preset.id;
    deliveryBumperPlan = const motion.DeliveryBumperPlanner().plan(
      motion.DeliveryBumperRequest(
        preset: preset,
        title: 'Studio Daily',
        version: 'v1.2',
        date: '2026-12-04',
        speakers: [
          motion.DeliveryBumperSpeaker(
            speakerId: 'ada',
            speakerName: 'Ada Lovelace',
            speakerTitle: 'Mathematician',
            appearanceStartMs: 4000,
            appearanceEndMs: 8000,
          ),
        ],
        brandKit: motion.DeliveryBumperBrandKit.defaults,
        width: 320,
        height: 240,
        programDurationMs: 12000,
        safeInsets: motion.DeliveryBumperSafeInsets.even10,
        frameRate: 30,
        intent: motion.DeliveryBumperOutputIntent.export,
      ),
    );
    final plan = deliveryBumperPlan!;
    final lower = plan.lowerThirds.isEmpty ? null : plan.lowerThirds.single;
    deliveryBumperNote =
        '交付包装：preset=${plan.request.preset.id} · '
        'open=${plan.openBumper.startMs}-${plan.openBumper.endMs} · '
        'lower=${lower == null ? "none" : "${lower.visibleStartMs}-${lower.visibleEndMs}"} · '
        'end=${plan.endCard.startMs}-${plan.endCard.endMs} · '
        'safe=${plan.safeZone.x},${plan.safeZone.y} '
        '${plan.safeZone.width}x${plan.safeZone.height} · '
        'export=${plan.exportPixelFormat}';
    _storeDemoOrPlanningState('deliveryBumper', {
      'preset': deliveryBumperPresetId,
      'openEndMs': plan.openBumper.endMs,
      'endStartMs': plan.endCard.startMs,
      'exportFormat': plan.exportPixelFormat,
    }, message: '已规划片头板/姓名条/片尾卡交付包装（未运行 FFmpeg）');
    status(deliveryBumperNote!);
  }

  void setEditJoinSmoothPreset(String id) {
    editJoinSmoothPresetId = audio.EditJoinSmoothPresetId.fromId(id).id;
    planEditJoinSmooth();
  }

  audio.EditJoinSmoothInput _phase24EditJoinSmoothInput() =>
      audio.EditJoinSmoothInput.twoWindows(
        incomingDurationSec: 1.0,
        outgoingDurationSec: 1.0,
        sampleRateHz: 48000,
      );

  void planEditJoinSmooth() {
    final presetId = audio.EditJoinSmoothPresetId.fromId(
      editJoinSmoothPresetId,
    );
    editJoinSmoothPresetId = presetId.id;
    editJoinSmoothPlan = const audio.EditJoinSmoothPlanner().plan(
      input: _phase24EditJoinSmoothInput(),
      presetId: presetId,
    );
    final plan = editJoinSmoothPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    editJoinSmoothNote =
        '编辑切点交叉淡化：preset=${plan.presetId.id} · '
        'canSmooth=${plan.canSmooth} · hard=${plan.isHardCutReport} · '
        'fade=${plan.totalAppliedCrossfadeSec}s · '
        'out=${plan.expectedOutputDurationSec}s · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('editJoinSmooth', {
      'preset': editJoinSmoothPresetId,
      'canSmooth': plan.canSmooth,
      'expectedOutputDurationSec': plan.expectedOutputDurationSec,
      'filterGraph': plan.filter.filterGraph,
    }, message: '已规划编辑切点音频交叉淡化（未运行 FFmpeg）');
    status(editJoinSmoothNote!);
  }

  void setEditTransitionPreset(String id) {
    editTransitionPresetId = motion.EditTransitionPreset.byId(id).id;
    planEditTransition();
  }

  List<motion.EditTransitionClip> _phase24EditTransitionClips() => [
    motion.EditTransitionClip(id: 'clip_a', inPoint: 0, outPoint: 2.0),
    motion.EditTransitionClip(id: 'clip_b', inPoint: 0, outPoint: 2.0),
  ];

  void planEditTransition() {
    final preset = motion.EditTransitionPreset.byId(editTransitionPresetId);
    editTransitionPresetId = preset.id;
    editTransitionPlan = const motion.EditTransitionPlanner().plan(
      motion.EditTransitionRequest(
        preset: preset,
        clips: _phase24EditTransitionClips(),
        width: 320,
        height: 240,
        frameRate: 30,
      ),
    );
    final plan = editTransitionPlan!;
    editTransitionNote =
        '编辑向转场：preset=${plan.request.preset.id} · '
        'xfade=${plan.request.preset.transition.id} · '
        'requested=${plan.requestedDurationSeconds}s · '
        'applied=${plan.appliedDurationSeconds}s · '
        'out=${plan.outputDurationSeconds}s · '
        'export=${plan.exportPixelFormat}';
    _storeDemoOrPlanningState('editTransition', {
      'preset': editTransitionPresetId,
      'appliedDurationSeconds': plan.appliedDurationSeconds,
      'outputDurationSeconds': plan.outputDurationSeconds,
      'exportFilterGraph': plan.exportFilterGraph,
    }, message: '已规划编辑向 xfade 转场包（未运行 FFmpeg）');
    status(editTransitionNote!);
  }

  void setSplitEditHandlePreset(String id) {
    splitEditHandlePresetId = nle.SplitEditHandleConfig.byId(id).id;
    planSplitEditHandle();
  }

  List<nle.SplitEditShotSpan> _phase24SplitEditHandleShots() => [
    nle.SplitEditShotSpan(
      shotId: 'shot_a',
      videoClipId: 'v_a',
      audioClipId: 'a_a',
      startMs: 0,
      endMs: 3000,
      sourceInMs: 0,
      sourceOutMs: 3000,
      mediaDurationMs: 8000,
    ),
    nle.SplitEditShotSpan(
      shotId: 'shot_b',
      videoClipId: 'v_b',
      audioClipId: 'a_b',
      startMs: 3000,
      endMs: 6000,
      sourceInMs: 3000,
      sourceOutMs: 6000,
      mediaDurationMs: 8000,
    ),
    nle.SplitEditShotSpan(
      shotId: 'shot_c',
      videoClipId: 'v_c',
      audioClipId: 'a_c',
      startMs: 6000,
      endMs: 8000,
      sourceInMs: 6000,
      sourceOutMs: 8000,
      mediaDurationMs: 8000,
    ),
  ];

  void planSplitEditHandle({bool requireWordTimestamps = false}) {
    final config = nle.SplitEditHandleConfig.byId(splitEditHandlePresetId);
    splitEditHandlePresetId = config.id;
    splitEditHandleOutcome = const nle.SplitEditHandlePlanner().plan(
      config: config,
      sourceDurationMs: 8000,
      shots: _phase24SplitEditHandleShots(),
      requireWordTimestamps: requireWordTimestamps,
    );
    final outcome = splitEditHandleOutcome!;
    splitEditHandlePlan = outcome.plan;
    splitEditHandleMissingCode = outcome.isOk ? null : outcome.errorCode;
    if (outcome.isOk) {
      final plan = outcome.plan!;
      splitEditHandleNote =
          'J/L 切句柄：preset=${plan.config.id} · '
          'handles=${[for (final h in plan.handles) '${h.atMs}:${h.kind.id}:j${h.audioLeadMs}:l${h.audioLagMs}'].join(",")} · '
          'suppressed=${plan.suppressedHandles.length}';
    } else {
      splitEditHandleNote =
          'J/L 切句柄：preset=$splitEditHandlePresetId · '
          'missing=${outcome.errorCode}';
    }
    _storeDemoOrPlanningState('splitEditHandle', {
      'preset': splitEditHandlePresetId,
      'ok': outcome.isOk,
      'missing': splitEditHandleMissingCode,
      'handles': splitEditHandlePlan == null
          ? const <String>[]
          : [
              for (final h in splitEditHandlePlan!.handles)
                '${h.atMs}:${h.kind.id}:j${h.audioLeadMs}:l${h.audioLagMs}',
            ],
    }, message: '已规划对白驱动 J/L 切句柄（未运行 FFmpeg）');
    status(splitEditHandleNote!);
  }

  void planSplitEditHandleRequireWords() =>
      planSplitEditHandle(requireWordTimestamps: true);

  void setBroadcastLegalizePreset(String id) {
    broadcastLegalizePresetId = color.BroadcastLegalizePresetId.fromId(id).id;
    planBroadcastLegalize();
  }

  void planBroadcastLegalize() {
    final presetId = color.BroadcastLegalizePresetId.fromId(
      broadcastLegalizePresetId,
    );
    broadcastLegalizePresetId = presetId.id;
    broadcastLegalizePlan = const color.BroadcastLegalizePlanner().planPreset(
      presetId,
      width: 320,
      height: 160,
      sourceRange: color.SampleRangeKind.full,
      colorSpace: color.ColorSpaceKind.rec709Srgb,
      bitDepth: color.BitDepth.bit8,
    );
    final plan = broadcastLegalizePlan!;
    broadcastLegalizeNote =
        '播出合法化：preset=${plan.request.presetId} · '
        'range=${plan.targetRange.name} · '
        'legal=${plan.legalMinCode}-${plan.legalMaxCode} · '
        'gray=${plan.midGrayCode} preserved=${plan.midGrayPreserved} · '
        'hard=${plan.appliedHardLimit} · soft=${plan.appliedSoftShoulder} · '
        'diag=${[for (final d in plan.diagnostics) d.code].join(",")}';
    _storeDemoOrPlanningState('broadcastLegalize', {
      'preset': broadcastLegalizePresetId,
      'legalMinCode': plan.legalMinCode,
      'legalMaxCode': plan.legalMaxCode,
      'midGrayPreserved': plan.midGrayPreserved,
      'canonicalHash': plan.canonicalHash,
      'filterGraph': plan.filterGraph,
    }, message: '已规划播出合法范围合法化（未运行 FFmpeg）');
    status(broadcastLegalizeNote!);
  }

  void setSocialFitPreset(String id) {
    socialFitPresetId = motion.SocialFitPreset.byId(id).id;
    planSocialFit();
  }

  void planSocialFit() {
    final preset = motion.SocialFitPreset.byId(socialFitPresetId);
    socialFitPresetId = preset.id;
    socialFitPlan = const motion.SocialFitPlanner().plan(
      motion.SocialFitRequest(
        preset: preset,
        sourceWidth: 320,
        sourceHeight: 180,
        durationSeconds: 2.0,
        frameRate: 30,
      ),
    );
    final plan = socialFitPlan!;
    socialFitNote =
        '社媒画幅适配：preset=${plan.request.preset.id} · '
        'out=${plan.width}x${plan.height} · '
        'duration=${plan.outputDurationSeconds}s · '
        'blur=${plan.appliedBlurLumaRadius}/${plan.appliedBlurLumaPower}';
    _storeDemoOrPlanningState('socialFit', {
      'preset': socialFitPresetId,
      'width': plan.width,
      'height': plan.height,
      'outputDurationSeconds': plan.outputDurationSeconds,
      'exportFilterGraph': plan.exportFilterGraph,
    }, message: '已规划社媒画幅适配渲染（未运行 FFmpeg）');
    status(socialFitNote!);
  }

  void setPrivacyBlurPreset(String id) {
    privacyBlurPresetId = exchange.PrivacyBlurPreset.fromId(id).id;
    planPrivacyBlur();
  }

  List<exchange.PrivacyBlurRegion> _phase25PrivacyBlurRegions() => [
    exchange.PrivacyBlurRegion(
      id: 'box',
      rect: exchange.PrivacyBlurRect(x: 80, y: 60, width: 192, height: 128),
      startMs: 2000,
      endMs: 6000,
    ),
  ];

  void planPrivacyBlur({bool emptyRegions = false}) {
    privacyBlurPresetId = exchange.PrivacyBlurPreset.fromId(privacyBlurPresetId)
        .id;
    privacyBlurPlan = const exchange.PrivacyBlurPlanner().plan(
      exchange.PrivacyBlurRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: privacyBlurPresetId,
        regions: emptyRegions
            ? const <exchange.PrivacyBlurRegion>[]
            : _phase25PrivacyBlurRegions(),
      ),
    );
    final plan = privacyBlurPlan!;
    privacyBlurMissingCode = plan.ok
        ? null
        : plan.issues
              .where(
                (issue) =>
                    issue.code ==
                    exchange.PrivacyBlurIssueCode.insufficientPrivacyRegions,
              )
              .map((issue) => issue.code.id)
              .firstOrNull;
    if (plan.ok) {
      privacyBlurNote =
          '隐私遮盖：preset=${plan.request.presetId} · '
          'regions=${plan.appliedRegions.length} · '
          'graph=${plan.filterGraph.length}';
    } else {
      privacyBlurNote =
          '隐私遮盖：preset=$privacyBlurPresetId · '
          'missing=${privacyBlurMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('privacyBlur', {
      'preset': privacyBlurPresetId,
      'ok': plan.ok,
      'missing': privacyBlurMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划隐私模糊/马赛克（未运行 FFmpeg）');
    status(privacyBlurNote!);
  }

  void planPrivacyBlurEmpty() => planPrivacyBlur(emptyRegions: true);

  void setDeflickerPreset(String id) {
    deflickerPresetId = color.DeflickerPresetId.fromId(id).id;
    planDeflicker();
  }

  void planDeflicker() {
    final presetId = color.DeflickerPresetId.fromId(deflickerPresetId);
    deflickerPresetId = presetId.id;
    deflickerPlan = const color.DeflickerPlanner().planPreset(
      presetId,
      width: 160,
      height: 90,
      frameRate: 24,
      durationSeconds: 2.0,
    );
    final plan = deflickerPlan!;
    deflickerNote =
        '帧间去闪烁：preset=${plan.request.presetId} · '
        'size=${plan.size} · mode=${plan.mode.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged}';
    _storeDemoOrPlanningState('deflicker', {
      'preset': deflickerPresetId,
      'size': plan.size,
      'mode': plan.mode.id,
      'appliedFilter': plan.appliedFilter,
      'filterGraph': plan.filterGraph,
      'canonicalHash': plan.canonicalHash,
    }, message: '已规划帧间闪烁修复（未运行 FFmpeg）');
    status(deflickerNote!);
  }

  void setDeclickPreset(String id) {
    declickPresetId = audio.DeclickPresetId.fromId(id).id;
    planDeclick();
  }

  void planDeclick() {
    final presetId = audio.DeclickPresetId.fromId(declickPresetId);
    declickPresetId = presetId.id;
    declickPlan = const audio.DeclickPlanner().plan(
      input: audio.DeclickInput(durationSec: 1.0, sampleRateHz: 48000),
      presetId: presetId,
    );
    final plan = declickPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    declickNote =
        '脉冲去咔嗒：preset=${plan.preset.id.id} · '
        'repair=${plan.appliesRepair} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('declick', {
      'preset': declickPresetId,
      'appliesRepair': plan.appliesRepair,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
    }, message: '已规划脉冲去咔嗒（未运行 FFmpeg）');
    status(declickNote!);
  }

  void setDeinterlacePreset(String id) {
    deinterlacePresetId = motion.DeinterlacePreset.byId(id).id;
    planDeinterlace();
  }

  void planDeinterlace() {
    final preset = motion.DeinterlacePreset.byId(deinterlacePresetId);
    deinterlacePresetId = preset.id;
    deinterlacePlan = const motion.DeinterlacePlanner().plan(
      motion.DeinterlaceRequest(
        preset: preset,
        width: 320,
        height: 240,
        durationSeconds: 2.0,
        frameRate: 30,
        interlacedDeclared: preset.id != 'report_only',
      ),
    );
    final plan = deinterlacePlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.id];
    deinterlaceNote =
        '解交织：preset=${plan.request.preset.id} · '
        'engine=${plan.engine.id} · mode=${plan.mode.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('deinterlace', {
      'preset': deinterlacePresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
    }, message: '已规划解交织（未运行 FFmpeg）');
    status(deinterlaceNote!);
  }

  void setLetterboxCropPreset(String id) {
    letterboxCropPresetId = exchange.LetterboxCropPreset.fromId(id).id;
    planLetterboxCrop();
  }

  void planLetterboxCrop({bool emptyGeometry = false}) {
    letterboxCropPresetId = exchange.LetterboxCropPreset.fromId(
      letterboxCropPresetId,
    ).id;
    letterboxCropPlan = const exchange.LetterboxCropPlanner().plan(
      exchange.LetterboxCropRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: letterboxCropPresetId,
        insets: emptyGeometry
            ? exchange.LetterboxCropInsets(top: 0, bottom: 0, left: 0, right: 0)
            : null,
      ),
    );
    final plan = letterboxCropPlan!;
    letterboxCropMissingCode = plan.ok
        ? null
        : plan.insufficientGeometryIssue?.code.id;
    if (plan.ok) {
      final crop = plan.appliedCrop;
      letterboxCropNote =
          '已知黑边裁切：preset=${plan.request.presetId} · '
          'out=${crop?.width}x${crop?.height} · '
          'graph=${plan.filterGraph.length}';
    } else {
      letterboxCropNote =
          '已知黑边裁切：preset=$letterboxCropPresetId · '
          'missing=${letterboxCropMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('letterboxCrop', {
      'preset': letterboxCropPresetId,
      'ok': plan.ok,
      'missing': letterboxCropMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划已知黑边交付裁切（未运行 FFmpeg）');
    status(letterboxCropNote!);
  }

  void planLetterboxCropEmpty() => planLetterboxCrop(emptyGeometry: true);

  void setDenoisePreset(String id) {
    denoisePresetId = color.DenoisePresetId.fromId(id).id;
    planDenoise();
  }

  void planDenoise() {
    final presetId = color.DenoisePresetId.fromId(denoisePresetId);
    denoisePresetId = presetId.id;
    denoisePlan = const color.DenoisePlanner().planPreset(
      presetId,
      width: 160,
      height: 90,
      frameRate: 24,
      durationSeconds: 2.0,
      noiseIntensity: 0.35,
    );
    final plan = denoisePlan!;
    denoiseNote =
        '视频降噪：preset=${plan.request.presetId} · '
        'kind=${plan.filterKind.id} · applied=${plan.appliedFilter} · '
        'reportOnly=${plan.reportOnly} · unchanged=${plan.pixelsUnchanged}';
    _storeDemoOrPlanningState('denoise', {
      'preset': denoisePresetId,
      'filterKind': plan.filterKind.id,
      'appliedFilter': plan.appliedFilter,
      'filterGraph': plan.filterGraph,
      'canonicalHash': plan.canonicalHash,
    }, message: '已规划视频降噪（未运行 FFmpeg）');
    status(denoiseNote!);
  }

  void setAdeclipPreset(String id) {
    adeclipPresetId = audio.AdeclipPresetId.fromId(id).id;
    planAdeclip();
  }

  void planAdeclip() {
    final presetId = audio.AdeclipPresetId.fromId(adeclipPresetId);
    adeclipPresetId = presetId.id;
    adeclipPlan = const audio.AdeclipPlanner().plan(
      input: audio.AdeclipInput(durationSec: 1.0, sampleRateHz: 48000),
      presetId: presetId,
    );
    final plan = adeclipPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    adeclipNote =
        '限幅修复：preset=${plan.preset.id.id} · '
        'repair=${plan.appliesRepair} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('adeclip', {
      'preset': adeclipPresetId,
      'appliesRepair': plan.appliesRepair,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
    }, message: '已规划限幅修复 adeclip（未运行 FFmpeg）');
    status(adeclipNote!);
  }

  void setBookendFadePreset(String id) {
    bookendFadePresetId = motion.BookendFadePreset.byId(id).id;
    planBookendFade();
  }

  void planBookendFade() {
    final preset = motion.BookendFadePreset.byId(bookendFadePresetId);
    bookendFadePresetId = preset.id;
    bookendFadePlan = const motion.BookendFadePlanner().plan(
      motion.BookendFadeRequest(
        preset: preset,
        width: 320,
        height: 240,
        durationSeconds: 2.0,
        frameRate: 30,
      ),
    );
    final plan = bookendFadePlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.id];
    bookendFadeNote =
        '视频书签淡化：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('bookendFade', {
      'preset': bookendFadePresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
    }, message: '已规划视频书签淡化（未运行 FFmpeg）');
    status(bookendFadeNote!);
  }

  void setDeliveryWatermarkPreset(String id) {
    deliveryWatermarkPresetId = exchange.DeliveryWatermarkPreset.fromId(id).id;
    planDeliveryWatermark();
  }

  void planDeliveryWatermark({bool emptyPayload = false}) {
    deliveryWatermarkPresetId = exchange.DeliveryWatermarkPreset.fromId(
      deliveryWatermarkPresetId,
    ).id;
    deliveryWatermarkPlan = const exchange.DeliveryWatermarkPlanner().plan(
      exchange.DeliveryWatermarkRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: deliveryWatermarkPresetId,
        text: emptyPayload
            ? exchange.DeliveryWatermarkTextPayload(text: '')
            : null,
        logo: null,
      ),
    );
    final plan = deliveryWatermarkPlan!;
    deliveryWatermarkMissingCode = plan.ok
        ? null
        : plan.insufficientPayloadIssue?.code.id;
    if (plan.ok) {
      deliveryWatermarkNote =
          '持久水印：preset=${plan.request.presetId} · '
          'text=${plan.appliedText?.text ?? "none"} · '
          'logo=${plan.appliedLogo?.padName ?? "none"} · '
          'graph=${plan.filterGraph.length}';
    } else {
      deliveryWatermarkNote =
          '持久水印：preset=$deliveryWatermarkPresetId · '
          'missing=${deliveryWatermarkMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryWatermark', {
      'preset': deliveryWatermarkPresetId,
      'ok': plan.ok,
      'missing': deliveryWatermarkMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划持久交付水印（未运行 FFmpeg）');
    status(deliveryWatermarkNote!);
  }

  void planDeliveryWatermarkEmpty() =>
      planDeliveryWatermark(emptyPayload: true);

  void setWhiteBalancePreset(String id) {
    whiteBalancePresetId = color.WhiteBalancePresetId.fromId(id).id;
    planWhiteBalance();
  }

  void planWhiteBalance() {
    final presetId = color.WhiteBalancePresetId.fromId(whiteBalancePresetId);
    whiteBalancePresetId = presetId.id;
    whiteBalancePlan = const color.WhiteBalancePlanner().planPreset(
      presetId,
      width: 160,
      height: 90,
      frameRate: 24,
      durationSeconds: 2.0,
    );
    final plan = whiteBalancePlan!;
    whiteBalanceNote =
        '白平衡：preset=${plan.request.presetId} · '
        'K=${plan.temperatureKelvin} · mix=${plan.mix} · pl=${plan.pl} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged}';
    _storeDemoOrPlanningState('whiteBalance', {
      'preset': whiteBalancePresetId,
      'temperatureKelvin': plan.temperatureKelvin,
      'appliedFilter': plan.appliedFilter,
      'filterGraph': plan.filterGraph,
      'canonicalHash': plan.canonicalHash,
    }, message: '已规划开尔文白平衡（未运行 FFmpeg）');
    status(whiteBalanceNote!);
  }

  void setBookendAfadePreset(String id) {
    bookendAfadePresetId = audio.BookendAfadePresetId.fromId(id).id;
    planBookendAfade();
  }

  void planBookendAfade() {
    final presetId = audio.BookendAfadePresetId.fromId(bookendAfadePresetId);
    bookendAfadePresetId = presetId.id;
    bookendAfadePlan = const audio.BookendAfadePlanner().plan(
      input: audio.BookendAfadeInput(durationSec: 3.0, sampleRateHz: 48000),
      presetId: presetId,
    );
    final plan = bookendAfadePlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    bookendAfadeNote =
        '音频书签淡化：preset=${plan.preset.id.id} · '
        'fade=${plan.appliesFade} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('bookendAfade', {
      'preset': bookendAfadePresetId,
      'appliesFade': plan.appliesFade,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划节目级音频书签淡化（未运行 FFmpeg）');
    status(bookendAfadeNote!);
  }

  void setFreezeHoldPreset(String id) {
    freezeHoldPresetId = motion.FreezeHoldPreset.byId(id).id;
    planFreezeHold();
  }

  void planFreezeHold() {
    final preset = motion.FreezeHoldPreset.byId(freezeHoldPresetId);
    freezeHoldPresetId = preset.id;
    freezeHoldPlan = const motion.FreezeHoldPlanner().plan(
      motion.FreezeHoldRequest(
        preset: preset,
        width: 320,
        height: 240,
        durationSeconds: 2.0,
        frameRate: 30,
      ),
    );
    final plan = freezeHoldPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.id];
    freezeHoldNote =
        '冻结帧 hold：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'out=${plan.outputDurationSeconds}s · '
        'error=${plan.errorCode?.name ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('freezeHold', {
      'preset': freezeHoldPresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'errorCode': plan.errorCode?.name,
    }, message: '已规划冻结帧 hold（未运行 FFmpeg）');
    status(freezeHoldNote!);
  }

  void setDeliveryOrientationPreset(String id) {
    deliveryOrientationPresetId = exchange.DeliveryOrientationPreset.fromId(id)
        .id;
    planDeliveryOrientation();
  }

  void planDeliveryOrientation({bool emptySpec = false}) {
    deliveryOrientationPresetId = exchange.DeliveryOrientationPreset.fromId(
      deliveryOrientationPresetId,
    ).id;
    final presetId = emptySpec
        ? exchange.DeliveryOrientationPreset.reportOnly.id
        : deliveryOrientationPresetId;
    deliveryOrientationPlan = const exchange.DeliveryOrientationPlanner().plan(
      exchange.DeliveryOrientationRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: presetId,
        orientationId: emptySpec
            ? null
            : (presetId == exchange.DeliveryOrientationPreset.reportOnly.id
                  ? 'clock'
                  : null),
      ),
    );
    final plan = deliveryOrientationPlan!;
    deliveryOrientationMissingCode = plan.ok
        ? null
        : plan.insufficientOrientationIssue?.code.id;
    if (plan.ok) {
      final applied = plan.appliedOrientation!;
      deliveryOrientationNote =
          '交付取向：preset=${plan.request.presetId} · '
          'kind=${applied.kind.id} · '
          'out=${applied.outputWidth}x${applied.outputHeight} · '
          'graph=${plan.filterGraph.length}';
    } else {
      deliveryOrientationNote =
          '交付取向：preset=$presetId · '
          'missing=${deliveryOrientationMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryOrientation', {
      'preset': deliveryOrientationPresetId,
      'ok': plan.ok,
      'missing': deliveryOrientationMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付取向校正（未运行 FFmpeg）');
    status(deliveryOrientationNote!);
  }

  void planDeliveryOrientationEmpty() =>
      planDeliveryOrientation(emptySpec: true);

  void setSharpenPreset(String id) {
    sharpenPresetId = color.SharpenPresetId.fromId(id).id;
    planSharpen();
  }

  void planSharpen() {
    final presetId = color.SharpenPresetId.fromId(sharpenPresetId);
    sharpenPresetId = presetId.id;
    sharpenPlan = const color.SharpenPlanner().planPreset(
      presetId,
      width: 160,
      height: 90,
      frameRate: 24,
      durationSeconds: 2.0,
    );
    final plan = sharpenPlan!;
    sharpenNote =
        '画面锐化：preset=${plan.request.presetId} · '
        'la=${plan.lumaAmount} · applied=${plan.appliedFilter} · '
        'reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged}';
    _storeDemoOrPlanningState('sharpen', {
      'preset': sharpenPresetId,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'filterGraph': plan.filterGraph,
      'canonicalHash': plan.canonicalHash,
    }, message: '已规划画面锐化 unsharp（未运行 FFmpeg）');
    status(sharpenNote!);
  }

  void setAvDelayPreset(String id) {
    avDelayPresetId = audio.AvDelayPresetId.fromId(id).id;
    planAvDelay();
  }

  void planAvDelay() {
    final presetId = audio.AvDelayPresetId.fromId(avDelayPresetId);
    avDelayPresetId = presetId.id;
    avDelayPlan = const audio.AvDelayPlanner().plan(
      input: audio.AvDelayInput(
        durationSec: 1.0,
        sampleRateHz: 48000,
        channelCount: 2,
      ),
      presetId: presetId,
    );
    final plan = avDelayPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    avDelayNote =
        '音画延迟：preset=${plan.preset.id.id} · '
        'delay=${plan.appliesDelay} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('avDelay', {
      'preset': avDelayPresetId,
      'appliesDelay': plan.appliesDelay,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划通用音画延迟（未运行 FFmpeg）');
    status(avDelayNote!);
  }

  void setDeskewRotatePreset(String id) {
    deskewRotatePresetId = motion.DeskewRotatePreset.byId(id).id;
    planDeskewRotate();
  }

  void planDeskewRotate() {
    final preset = motion.DeskewRotatePreset.byId(deskewRotatePresetId);
    deskewRotatePresetId = preset.id;
    deskewRotatePlan = const motion.DeskewRotatePlanner().planPreset(
      deskewRotatePresetId,
      width: 640,
      height: 360,
      durationSeconds: 2.0,
      frameRate: 30,
    );
    final plan = deskewRotatePlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.id];
    deskewRotateNote =
        '水平微调：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'angle=${plan.appliedAngleDegrees}deg · '
        'expr=${plan.angleExpression.isEmpty ? "empty" : plan.angleExpression} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('deskewRotate', {
      'preset': deskewRotatePresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'appliedAngleDegrees': plan.appliedAngleDegrees,
      'angleExpression': plan.angleExpression,
    }, message: '已规划小角度水平微调（未运行 FFmpeg）');
    status(deskewRotateNote!);
  }

  void setDeliveryFlipPreset(String id) {
    deliveryFlipPresetId = exchange.DeliveryFlipPreset.fromId(id).id;
    planDeliveryFlip();
  }

  void planDeliveryFlip({bool emptySpec = false}) {
    deliveryFlipPresetId = exchange.DeliveryFlipPreset.fromId(
      deliveryFlipPresetId,
    ).id;
    final presetId = emptySpec
        ? exchange.DeliveryFlipPreset.reportOnly.id
        : deliveryFlipPresetId;
    deliveryFlipPlan = const exchange.DeliveryFlipPlanner().plan(
      exchange.DeliveryFlipRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: presetId,
        flipId: emptySpec
            ? null
            : (presetId == exchange.DeliveryFlipPreset.reportOnly.id
                  ? 'horizontal'
                  : null),
      ),
    );
    final plan = deliveryFlipPlan!;
    deliveryFlipMissingCode = plan.ok
        ? null
        : plan.insufficientFlipIssue?.code.id;
    if (plan.ok) {
      final applied = plan.appliedFlip!;
      deliveryFlipNote =
          '交付镜像：preset=${plan.request.presetId} · '
          'kind=${applied.kind.id} · '
          'out=${applied.outputWidth}x${applied.outputHeight} · '
          'graph=${plan.filterGraph.length}';
    } else {
      deliveryFlipNote =
          '交付镜像：preset=$presetId · '
          'missing=${deliveryFlipMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryFlip', {
      'preset': deliveryFlipPresetId,
      'ok': plan.ok,
      'missing': deliveryFlipMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付镜像翻转（未运行 FFmpeg）');
    status(deliveryFlipNote!);
  }

  void planDeliveryFlipEmpty() => planDeliveryFlip(emptySpec: true);

  void setDebandPreset(String id) {
    debandPresetId = color.DebandPresetId.fromId(id).id;
    planDeband();
  }

  void planDeband() {
    final presetId = color.DebandPresetId.fromId(debandPresetId);
    debandPresetId = presetId.id;
    debandPlan = const color.DebandPlanner().planPreset(
      presetId,
      width: 320,
      height: 180,
      frameRate: 24,
      durationSeconds: 2.0,
    );
    final plan = debandPlan!;
    debandNote =
        '画面去带：preset=${plan.request.presetId} · '
        '1thr=${plan.planeThr1} · range=${plan.range} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged}';
    _storeDemoOrPlanningState('deband', {
      'preset': debandPresetId,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'filterGraph': plan.filterGraph,
      'canonicalHash': plan.canonicalHash,
    }, message: '已规划画面去带 deband（未运行 FFmpeg）');
    status(debandNote!);
  }

  void setRumbleHighpassPreset(String id) {
    rumbleHighpassPresetId = audio.RumbleHighpassPresetId.fromId(id).id;
    planRumbleHighpass();
  }

  void planRumbleHighpass() {
    final presetId = audio.RumbleHighpassPresetId.fromId(
      rumbleHighpassPresetId,
    );
    rumbleHighpassPresetId = presetId.id;
    rumbleHighpassPlan = const audio.RumbleHighpassPlanner().plan(
      input: audio.RumbleHighpassInput(
        durationSec: 3.0,
        sampleRateHz: 48000,
        channelCount: 2,
      ),
      presetId: presetId,
    );
    final plan = rumbleHighpassPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    rumbleHighpassNote =
        '隆隆高通：preset=${plan.preset.id.id} · '
        'highpass=${plan.appliesHighpass} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('rumbleHighpass', {
      'preset': rumbleHighpassPresetId,
      'appliesHighpass': plan.appliesHighpass,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划单独隆隆高通（未运行 FFmpeg）');
    status(rumbleHighpassNote!);
  }

  void setExpandRotatePreset(String id) {
    expandRotatePresetId = motion.ExpandRotatePreset.byId(id).id;
    planExpandRotate();
  }

  void planExpandRotate({double? angleDegrees}) {
    final preset = motion.ExpandRotatePreset.byId(expandRotatePresetId);
    expandRotatePresetId = preset.id;
    expandRotatePlan = const motion.ExpandRotatePlanner().planPreset(
      expandRotatePresetId,
      width: 640,
      height: 360,
      durationSeconds: 2.0,
      frameRate: 30,
      angleDegrees: angleDegrees,
    );
    final plan = expandRotatePlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.id];
    expandRotateNote =
        '包围盒旋转：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'angle=${plan.appliedAngleDegrees}deg · '
        'out=${plan.outputWidth}x${plan.outputHeight} · '
        'error=${plan.errorCode?.name ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('expandRotate', {
      'preset': expandRotatePresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'appliedAngleDegrees': plan.appliedAngleDegrees,
      'outputWidth': plan.outputWidth,
      'outputHeight': plan.outputHeight,
      'errorCode': plan.errorCode?.name,
    }, message: '已规划包围盒扩张旋转（未运行 FFmpeg）');
    status(expandRotateNote!);
  }

  void planExpandRotateZero() => planExpandRotate(angleDegrees: 0);

  void planExpandRotateRightAngle() => planExpandRotate(angleDegrees: 90);

  void setDeliveryPhotosensitivityPreset(String id) {
    deliveryPhotosensitivityPresetId =
        exchange.DeliveryPhotosensitivityPreset.fromId(id).id;
    planDeliveryPhotosensitivity();
  }

  void planDeliveryPhotosensitivity({bool emptySpec = false}) {
    deliveryPhotosensitivityPresetId =
        exchange.DeliveryPhotosensitivityPreset.fromId(
          deliveryPhotosensitivityPresetId,
        ).id;
    final presetId = emptySpec
        ? exchange.DeliveryPhotosensitivityPreset.reportOnly.id
        : deliveryPhotosensitivityPresetId;
    final preset = exchange.DeliveryPhotosensitivityPreset.fromId(presetId);
    final echoReportOnly =
        !emptySpec &&
        preset == exchange.DeliveryPhotosensitivityPreset.reportOnly;
    deliveryPhotosensitivityPlan =
        const exchange.DeliveryPhotosensitivityPlanner().planPreset(
          preset,
          width: 640,
          height: 360,
          fps: 30,
          durationMs: 8000,
          frames: echoReportOnly ? 30 : null,
          threshold: echoReportOnly ? 1.0 : null,
          skip: echoReportOnly ? 1 : null,
        );
    final plan = deliveryPhotosensitivityPlan!;
    deliveryPhotosensitivityMissingCode = plan.ok
        ? null
        : plan.insufficientPhotosensitivityIssue?.code.id;
    if (plan.ok) {
      deliveryPhotosensitivityNote =
          '交付观感：preset=${plan.request.presetId} · '
          'ok=${plan.ok} · graph=${plan.filterGraph.length}';
    } else {
      deliveryPhotosensitivityNote =
          '交付观感：preset=$presetId · '
          'missing=${deliveryPhotosensitivityMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryPhotosensitivity', {
      'preset': deliveryPhotosensitivityPresetId,
      'ok': plan.ok,
      'missing': deliveryPhotosensitivityMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付观感安全（未运行 FFmpeg）');
    status(deliveryPhotosensitivityNote!);
  }

  void planDeliveryPhotosensitivityEmpty() =>
      planDeliveryPhotosensitivity(emptySpec: true);

  void setDeblockPreset(String id) {
    deblockPresetId = color.DeblockPresetId.fromId(id).id;
    planDeblock();
  }

  void planDeblock() {
    final presetId = color.DeblockPresetId.fromId(deblockPresetId);
    deblockPresetId = presetId.id;
    deblockPlan = const color.DeblockPlanner().planPreset(
      presetId,
      width: 320,
      height: 180,
      frameRate: 24,
      durationSeconds: 2.0,
    );
    final plan = deblockPlan!;
    deblockNote =
        '画面去块：preset=${plan.presetId} · '
        'filter=${plan.filter.id} · block=${plan.block} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged}';
    _storeDemoOrPlanningState('deblock', {
      'preset': deblockPresetId,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'filterGraph': plan.filterGraph,
      'canonicalHash': plan.canonicalHash,
    }, message: '已规划画面去块 deblock（未运行 FFmpeg）');
    status(deblockNote!);
  }

  void setHissLowpassPreset(String id) {
    hissLowpassPresetId = audio.HissLowpassPresetId.fromId(id).id;
    planHissLowpass();
  }

  void planHissLowpass() {
    final presetId = audio.HissLowpassPresetId.fromId(hissLowpassPresetId);
    hissLowpassPresetId = presetId.id;
    hissLowpassPlan = const audio.HissLowpassPlanner().plan(
      input: audio.HissLowpassInput(
        durationSec: 3.0,
        sampleRateHz: 48000,
        channelCount: 2,
      ),
      presetId: presetId,
    );
    final plan = hissLowpassPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    hissLowpassNote =
        '嘶声低通：preset=${plan.preset.id.id} · '
        'lowpass=${plan.appliesLowpass} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('hissLowpass', {
      'preset': hissLowpassPresetId,
      'appliesLowpass': plan.appliesLowpass,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划单独嘶声低通（未运行 FFmpeg）');
    status(hissLowpassNote!);
  }

  void setKeystonePerspectivePreset(String id) {
    keystonePerspectivePresetId = motion.KeystonePerspectivePreset.byId(id).id;
    planKeystonePerspective();
  }

  void planKeystonePerspective({
    bool emptySpec = false,
    bool invalidQuad = false,
  }) {
    keystonePerspectivePresetId = motion.KeystonePerspectivePreset.byId(
      keystonePerspectivePresetId,
    ).id;
    const planner = motion.KeystonePerspectivePlanner();
    if (emptySpec) {
      keystonePerspectivePlan = planner.plan(
        motion.KeystonePerspectiveRequest(
          preset: motion.KeystonePerspectivePreset(
            id: 'custom_caller_corners',
            nameEn: 'Custom Caller Corners',
            nameZh: '调用方角点',
            requireCallerCorners: true,
          ),
          width: 640,
          height: 360,
          durationSeconds: 2.0,
          frameRate: 30,
        ),
      );
    } else if (invalidQuad) {
      keystonePerspectivePlan = planner.planPreset(
        keystonePerspectivePresetId,
        width: 640,
        height: 360,
        durationSeconds: 2.0,
        frameRate: 30,
        corners: motion.KeystoneQuad(
          x0: 0,
          y0: 0,
          x1: 640,
          y1: 0,
          x2: 624,
          y2: 360,
          x3: 16,
          y3: 360,
        ),
      );
    } else {
      keystonePerspectivePlan = planner.planPreset(
        keystonePerspectivePresetId,
        width: 640,
        height: 360,
        durationSeconds: 2.0,
        frameRate: 30,
      );
    }
    final plan = keystonePerspectivePlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.id];
    keystonePerspectiveNote =
        '梯形校正：preset=${plan.presetId} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'out=${plan.outputWidth}x${plan.outputHeight} · '
        'error=${plan.errorCode?.name ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('keystonePerspective', {
      'preset': keystonePerspectivePresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'outputWidth': plan.outputWidth,
      'outputHeight': plan.outputHeight,
      'errorCode': plan.errorCode?.name,
    }, message: '已规划梯形透视校正（未运行 FFmpeg）');
    status(keystonePerspectiveNote!);
  }

  void planKeystonePerspectiveEmpty() =>
      planKeystonePerspective(emptySpec: true);

  void planKeystonePerspectiveInvalid() =>
      planKeystonePerspective(invalidQuad: true);

  void setDeliveryDelogoPreset(String id) {
    deliveryDelogoPresetId = exchange.DeliveryDelogoPreset.fromId(id).id;
    planDeliveryDelogo();
  }

  void planDeliveryDelogo({bool emptySpec = false, bool invalidSpec = false}) {
    deliveryDelogoPresetId = exchange.DeliveryDelogoPreset.fromId(
      deliveryDelogoPresetId,
    ).id;
    const planner = exchange.DeliveryDelogoPlanner();
    if (emptySpec) {
      deliveryDelogoPlan = planner.planPreset(
        exchange.DeliveryDelogoPreset.reportOnly,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
    } else if (invalidSpec) {
      deliveryDelogoPlan = planner.planPreset(
        exchange.DeliveryDelogoPreset.delogoExact,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        x: -1,
        y: 20,
        w: 40,
        h: 24,
      );
    } else {
      final preset = exchange.DeliveryDelogoPreset.fromId(
        deliveryDelogoPresetId,
      );
      deliveryDelogoPlan = planner.planPreset(
        preset,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        x: preset == exchange.DeliveryDelogoPreset.reportOnly ? 20 : null,
        y: preset == exchange.DeliveryDelogoPreset.reportOnly ? 20 : null,
        w: preset == exchange.DeliveryDelogoPreset.reportOnly ? 40 : null,
        h: preset == exchange.DeliveryDelogoPreset.reportOnly ? 24 : null,
      );
    }
    final plan = deliveryDelogoPlan!;
    deliveryDelogoMissingCode = plan.ok
        ? null
        : plan.insufficientDelogoIssue?.code.id;
    if (plan.ok) {
      deliveryDelogoNote =
          '交付去标：preset=${plan.request.presetId} · '
          'ok=${plan.ok} · graph=${plan.filterGraph.length}';
    } else {
      deliveryDelogoNote =
          '交付去标：preset=$deliveryDelogoPresetId · '
          'missing=${deliveryDelogoMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryDelogo', {
      'preset': deliveryDelogoPresetId,
      'ok': plan.ok,
      'missing': deliveryDelogoMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付去标（未运行 FFmpeg）');
    status(deliveryDelogoNote!);
  }

  void planDeliveryDelogoEmpty() => planDeliveryDelogo(emptySpec: true);

  void planDeliveryDelogoInvalid() => planDeliveryDelogo(invalidSpec: true);

  void setColorspaceMatrixPreset(String id) {
    colorspaceMatrixPresetId = color.ColorspaceMatrixPresetId.fromId(id).id;
    planColorspaceMatrix();
  }

  void planColorspaceMatrix({bool emptySpec = false}) {
    final presetId = color.ColorspaceMatrixPresetId.fromId(
      colorspaceMatrixPresetId,
    );
    colorspaceMatrixPresetId = presetId.id;
    const planner = color.ColorspaceMatrixPlanner();
    if (emptySpec) {
      colorspaceMatrixPlan = planner.planPreset(
        color.ColorspaceMatrixPresetId.reportOnly,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
      );
    } else if (presetId == color.ColorspaceMatrixPresetId.reportOnly) {
      colorspaceMatrixPlan = planner.planPreset(
        presetId,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
        inputMatrix: 'smpte170m',
        outputMatrix: 'bt709',
        inputRange: 'tv',
        outputRange: 'tv',
      );
    } else {
      colorspaceMatrixPlan = planner.planPreset(
        presetId,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
      );
    }
    final plan = colorspaceMatrixPlan!;
    colorspaceMatrixMissingCode = plan.ok ? null : plan.errorCode;
    if (plan.ok) {
      colorspaceMatrixNote =
          '色域矩阵：preset=${plan.request.presetId ?? colorspaceMatrixPresetId} · '
          'ok=${plan.ok} · graph=${plan.filterGraph.length}';
    } else {
      colorspaceMatrixNote =
          '色域矩阵：preset=$colorspaceMatrixPresetId · '
          'missing=${colorspaceMatrixMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('colorspaceMatrix', {
      'preset': colorspaceMatrixPresetId,
      'ok': plan.ok,
      'missing': colorspaceMatrixMissingCode,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划 SDR 色域矩阵转换（未运行 FFmpeg）');
    status(colorspaceMatrixNote!);
  }

  void planColorspaceMatrixEmpty() => planColorspaceMatrix(emptySpec: true);

  void setMainsHumNotchPreset(String id) {
    mainsHumNotchPresetId = audio.MainsHumNotchPresetId.fromId(id).id;
    planMainsHumNotch();
  }

  void planMainsHumNotch({bool invalidFrequency = false}) {
    final presetId = audio.MainsHumNotchPresetId.fromId(mainsHumNotchPresetId);
    mainsHumNotchPresetId = presetId.id;
    mainsHumNotchPlan = const audio.MainsHumNotchPlanner().plan(
      input: audio.MainsHumNotchInput(
        durationSec: 3.0,
        sampleRateHz: 48000,
        channelCount: 2,
        fundamentalHz: invalidFrequency ? 3000 : null,
      ),
      presetId: presetId,
    );
    final plan = mainsHumNotchPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    mainsHumNotchNote =
        '市电哼声：preset=${plan.preset.id.id} · '
        'bandreject=${plan.appliesBandreject} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('mainsHumNotch', {
      'preset': mainsHumNotchPresetId,
      'appliesBandreject': plan.appliesBandreject,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划单独市电哼声陷波（未运行 FFmpeg）');
    status(mainsHumNotchNote!);
  }

  void planMainsHumNotchInvalid() => planMainsHumNotch(invalidFrequency: true);

  void setInverseTelecinePreset(String id) {
    inverseTelecinePresetId = motion.InverseTelecinePreset.byId(id).id;
    planInverseTelecine();
  }

  void planInverseTelecine({bool emptySpec = false, bool invalidSpec = false}) {
    inverseTelecinePresetId = motion.InverseTelecinePreset.byId(
      inverseTelecinePresetId,
    ).id;
    const planner = motion.InverseTelecinePlanner();
    if (emptySpec) {
      inverseTelecinePlan = planner.plan(
        motion.InverseTelecineRequest(
          preset: motion.InverseTelecinePreset(
            id: 'custom_undeclared',
            nameEn: 'Custom Undeclared',
            nameZh: '未声明场序',
          ),
          width: 320,
          height: 180,
          durationSeconds: 2.0,
          frameRate: 30,
        ),
      );
    } else if (invalidSpec) {
      inverseTelecinePlan = planner.planPreset(
        inverseTelecinePresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 30,
        declaredFieldOrder: 'auto',
      );
    } else {
      inverseTelecinePlan = planner.planPreset(
        inverseTelecinePresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 30,
      );
    }
    final plan = inverseTelecinePlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.id];
    inverseTelecineNote =
        '逆电编：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'out=${plan.outputWidth}x${plan.outputHeight} · '
        'fps=${plan.outputFrameRate} · '
        'error=${plan.errorCode?.name ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('inverseTelecine', {
      'preset': inverseTelecinePresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'outputWidth': plan.outputWidth,
      'outputHeight': plan.outputHeight,
      'outputFrameRate': plan.outputFrameRate,
      'errorCode': plan.errorCode?.name,
    }, message: '已规划 2:3 逆电编（未运行 FFmpeg）');
    status(inverseTelecineNote!);
  }

  void planInverseTelecineEmpty() => planInverseTelecine(emptySpec: true);

  void planInverseTelecineInvalid() => planInverseTelecine(invalidSpec: true);

  void setDeliveryFillbordersPreset(String id) {
    deliveryFillbordersPresetId = exchange.DeliveryFillbordersPreset.fromId(id)
        .id;
    planDeliveryFillborders();
  }

  void planDeliveryFillborders({
    bool emptySpec = false,
    bool invalidSpec = false,
  }) {
    deliveryFillbordersPresetId = exchange.DeliveryFillbordersPreset.fromId(
      deliveryFillbordersPresetId,
    ).id;
    const planner = exchange.DeliveryFillbordersPlanner();
    if (emptySpec) {
      deliveryFillbordersPlan = planner.planPreset(
        exchange.DeliveryFillbordersPreset.reportOnly,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
    } else if (invalidSpec) {
      deliveryFillbordersPlan = planner.planPreset(
        exchange.DeliveryFillbordersPreset.fillSmear,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        left: 160,
        right: 160,
        top: 8,
        bottom: 8,
      );
    } else {
      final preset = exchange.DeliveryFillbordersPreset.fromId(
        deliveryFillbordersPresetId,
      );
      final reportOnly =
          preset == exchange.DeliveryFillbordersPreset.reportOnly;
      deliveryFillbordersPlan = planner.planPreset(
        preset,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        left: reportOnly ? 8 : null,
        right: reportOnly ? 8 : null,
        top: reportOnly ? 8 : null,
        bottom: reportOnly ? 8 : null,
      );
    }
    final plan = deliveryFillbordersPlan!;
    deliveryFillbordersMissingCode = plan.ok
        ? null
        : (plan.insufficientFillbordersIssue?.code.id ??
              plan.invalidFillbordersIssue?.code.id);
    if (plan.ok) {
      deliveryFillbordersNote =
          '交付边缘填补：preset=${plan.request.presetId} · '
          'ok=${plan.ok} · graph=${plan.filterGraph.length}';
    } else {
      deliveryFillbordersNote =
          '交付边缘填补：preset=$deliveryFillbordersPresetId · '
          'missing=${deliveryFillbordersMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryFillborders', {
      'preset': deliveryFillbordersPresetId,
      'ok': plan.ok,
      'missing': deliveryFillbordersMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付边缘填补（未运行 FFmpeg）');
    status(deliveryFillbordersNote!);
  }

  void planDeliveryFillbordersEmpty() =>
      planDeliveryFillborders(emptySpec: true);

  void planDeliveryFillbordersInvalid() =>
      planDeliveryFillborders(invalidSpec: true);

  void setChromaNrPreset(String id) {
    chromaNrPresetId = color.ChromanrPresetId.fromId(id).id;
    planChromaNr();
  }

  void planChromaNr({bool emptySpec = false, bool invalidSpec = false}) {
    const planner = color.ChromanrPlanner();
    if (emptySpec) {
      chromaNrPlan = planner.plan(
        color.ChromanrRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        ),
      );
    } else if (invalidSpec) {
      chromaNrPlan = planner.plan(
        color.ChromanrRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
          presetId: chromaNrPresetId,
          thres: 0,
        ),
      );
    } else {
      final presetId = color.ChromanrPresetId.fromId(chromaNrPresetId);
      chromaNrPresetId = presetId.id;
      chromaNrPlan = planner.planPreset(
        presetId,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
      );
    }
    final plan = chromaNrPlan!;
    chromaNrMissingCode = plan.ok ? null : plan.errorCode;
    if (plan.ok) {
      chromaNrNote =
          '色度降噪：preset=${plan.request.presetId ?? chromaNrPresetId} · '
          'ok=${plan.ok} · applied=${plan.appliedFilter} · '
          'reportOnly=${plan.reportOnly} · graph=${plan.filterGraph.length}';
    } else {
      chromaNrNote =
          '色度降噪：preset=$chromaNrPresetId · '
          'missing=${chromaNrMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('chromaNr', {
      'preset': chromaNrPresetId,
      'ok': plan.ok,
      'missing': chromaNrMissingCode,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划色度降噪（未运行 FFmpeg）');
    status(chromaNrNote!);
  }

  void planChromaNrEmpty() => planChromaNr(emptySpec: true);

  void planChromaNrInvalid() => planChromaNr(invalidSpec: true);

  void setAemphasisPreset(String id) {
    aemphasisPresetId = audio.AemphasisPresetId.fromId(id).id;
    planAemphasis();
  }

  void planAemphasis({bool invalidSpec = false}) {
    final presetId = audio.AemphasisPresetId.fromId(aemphasisPresetId);
    aemphasisPresetId = presetId.id;
    aemphasisPlan = const audio.AemphasisPlanner().plan(
      input: audio.AemphasisInput(
        durationSec: 3.0,
        sampleRateHz: 48000,
        channelCount: 2,
        type: invalidSpec ? 'cd' : null,
        mode: invalidSpec ? 'production' : null,
      ),
      presetId: presetId,
    );
    final plan = aemphasisPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    aemphasisNote =
        '去加重：preset=${plan.preset.id.id} · '
        'aemphasis=${plan.appliesAemphasis} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('aemphasis', {
      'preset': aemphasisPresetId,
      'appliesAemphasis': plan.appliesAemphasis,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划去加重（未运行 FFmpeg）');
    status(aemphasisNote!);
  }

  void planAemphasisInvalid() => planAemphasis(invalidSpec: true);

  void setFrameShearPreset(String id) {
    frameShearPresetId = motion.ShearPreset.byId(id).id;
    planFrameShear();
  }

  void planFrameShear({bool emptySpec = false, bool invalidSpec = false}) {
    frameShearPresetId = motion.ShearPreset.byId(frameShearPresetId).id;
    const planner = motion.ShearPlanner();
    if (emptySpec) {
      frameShearPlan = planner.planPreset(
        frameShearPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
        shx: 0,
        shy: 0,
      );
    } else if (invalidSpec) {
      frameShearPlan = planner.planPreset(
        frameShearPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
        shx: 3,
        shy: 0,
      );
    } else {
      frameShearPlan = planner.planPreset(
        frameShearPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
      );
    }
    final plan = frameShearPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.name];
    frameShearNote =
        '保尺寸错切：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'out=${plan.outputWidth}x${plan.outputHeight} · '
        'error=${plan.errorCode?.name ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('frameShear', {
      'preset': frameShearPresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'outputWidth': plan.outputWidth,
      'outputHeight': plan.outputHeight,
      'errorCode': plan.errorCode?.name,
    }, message: '已规划保尺寸错切（未运行 FFmpeg）');
    status(frameShearNote!);
  }

  void planFrameShearEmpty() => planFrameShear(emptySpec: true);

  void planFrameShearInvalid() => planFrameShear(invalidSpec: true);

  void setDeliveryScalePreset(String id) {
    deliveryScalePresetId = exchange.DeliveryScalePreset.fromId(id).id;
    planDeliveryScale();
  }

  void planDeliveryScale({bool emptySpec = false, bool invalidSpec = false}) {
    deliveryScalePresetId = exchange.DeliveryScalePreset.fromId(
      deliveryScalePresetId,
    ).id;
    const planner = exchange.DeliveryScalePlanner();
    if (emptySpec) {
      deliveryScalePlan = planner.planPreset(
        exchange.DeliveryScalePreset.reportOnly,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
    } else if (invalidSpec) {
      deliveryScalePlan = planner.planPreset(
        exchange.DeliveryScalePreset.scale1920x1080,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        targetWidth: 641,
        targetHeight: 360,
      );
    } else {
      final preset = exchange.DeliveryScalePreset.fromId(deliveryScalePresetId);
      final reportOnly = preset == exchange.DeliveryScalePreset.reportOnly;
      deliveryScalePlan = planner.planPreset(
        preset,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        targetWidth: reportOnly ? 640 : null,
        targetHeight: reportOnly ? 360 : null,
      );
    }
    final plan = deliveryScalePlan!;
    deliveryScaleMissingCode = plan.ok
        ? null
        : (plan.insufficientScaleIssue?.code.id ??
              plan.invalidScaleIssue?.code.id);
    if (plan.ok) {
      deliveryScaleNote =
          '交付缩放：preset=${plan.request.presetId} · '
          'ok=${plan.ok} · graph=${plan.filterGraph.length}';
    } else {
      deliveryScaleNote =
          '交付缩放：preset=$deliveryScalePresetId · '
          'missing=${deliveryScaleMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryScale', {
      'preset': deliveryScalePresetId,
      'ok': plan.ok,
      'missing': deliveryScaleMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付缩放（未运行 FFmpeg）');
    status(deliveryScaleNote!);
  }

  void planDeliveryScaleEmpty() => planDeliveryScale(emptySpec: true);

  void planDeliveryScaleInvalid() => planDeliveryScale(invalidSpec: true);

  void setChromaShiftPreset(String id) {
    chromaShiftPresetId = color.ChromashiftPresetId.fromId(id).id;
    planChromaShift();
  }

  void planChromaShift({bool emptySpec = false, bool invalidSpec = false}) {
    const planner = color.ChromashiftPlanner();
    if (emptySpec) {
      chromaShiftPlan = planner.plan(
        color.ChromashiftRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        ),
      );
    } else if (invalidSpec) {
      chromaShiftPlan = planner.plan(
        color.ChromashiftRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
          presetId: chromaShiftPresetId,
          cbh: 256,
        ),
      );
    } else {
      final presetId = color.ChromashiftPresetId.fromId(chromaShiftPresetId);
      chromaShiftPresetId = presetId.id;
      chromaShiftPlan = planner.planPreset(
        presetId,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
      );
    }
    final plan = chromaShiftPlan!;
    chromaShiftMissingCode = plan.ok ? null : plan.errorCode;
    if (plan.ok) {
      chromaShiftNote =
          '色度位移：preset=${plan.request.presetId ?? chromaShiftPresetId} · '
          'ok=${plan.ok} · applied=${plan.appliedFilter} · '
          'reportOnly=${plan.reportOnly} · graph=${plan.filterGraph.length}';
    } else {
      chromaShiftNote =
          '色度位移：preset=$chromaShiftPresetId · '
          'missing=${chromaShiftMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('chromaShift', {
      'preset': chromaShiftPresetId,
      'ok': plan.ok,
      'missing': chromaShiftMissingCode,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划色度位移（未运行 FFmpeg）');
    status(chromaShiftNote!);
  }

  void planChromaShiftEmpty() => planChromaShift(emptySpec: true);

  void planChromaShiftInvalid() => planChromaShift(invalidSpec: true);

  void setExtraStereoPreset(String id) {
    extraStereoPresetId = audio.ExtrastereoPresetId.fromId(id).id;
    planExtraStereo();
  }

  void planExtraStereo({bool emptySpec = false, bool invalidSpec = false}) {
    final presetId = audio.ExtrastereoPresetId.fromId(extraStereoPresetId);
    extraStereoPresetId = presetId.id;
    extraStereoPlan = const audio.ExtrastereoPlanner().plan(
      input: audio.ExtrastereoInput(
        durationSec: 3.0,
        sampleRateHz: 48000,
        channelCount: invalidSpec ? 1 : 2,
        m: emptySpec ? 1 : null,
      ),
      presetId: presetId,
    );
    final plan = extraStereoPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    extraStereoNote =
        '立体声加宽：preset=${plan.preset.id.id} · '
        'extrastereo=${plan.appliesExtrastereo} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('extraStereo', {
      'preset': extraStereoPresetId,
      'appliesExtrastereo': plan.appliesExtrastereo,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划立体声加宽（未运行 FFmpeg）');
    status(extraStereoNote!);
  }

  void planExtraStereoEmpty() => planExtraStereo(emptySpec: true);

  void planExtraStereoInvalid() => planExtraStereo(invalidSpec: true);

  void setDirectionalBlurPreset(String id) {
    directionalBlurPresetId = motion.DblurPreset.byId(id).id;
    planDirectionalBlur();
  }

  void planDirectionalBlur({bool emptySpec = false, bool invalidSpec = false}) {
    directionalBlurPresetId = motion.DblurPreset.byId(directionalBlurPresetId)
        .id;
    const planner = motion.DblurPlanner();
    if (emptySpec) {
      directionalBlurPlan = planner.planPreset(
        directionalBlurPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
        radius: 0,
      );
    } else if (invalidSpec) {
      directionalBlurPlan = planner.planPreset(
        directionalBlurPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
        angle: 361,
      );
    } else {
      directionalBlurPlan = planner.planPreset(
        directionalBlurPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
      );
    }
    final plan = directionalBlurPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.name];
    directionalBlurNote =
        '方向模糊：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'out=${plan.outputWidth}x${plan.outputHeight} · '
        'error=${plan.errorCode?.name ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('directionalBlur', {
      'preset': directionalBlurPresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'outputWidth': plan.outputWidth,
      'outputHeight': plan.outputHeight,
      'errorCode': plan.errorCode?.name,
    }, message: '已规划方向模糊（未运行 FFmpeg）');
    status(directionalBlurNote!);
  }

  void planDirectionalBlurEmpty() => planDirectionalBlur(emptySpec: true);

  void planDirectionalBlurInvalid() => planDirectionalBlur(invalidSpec: true);

  void setDeliveryCropPreset(String id) {
    deliveryCropPresetId = exchange.DeliveryCropPreset.fromId(id).id;
    planDeliveryCrop();
  }

  void planDeliveryCrop({bool emptySpec = false, bool invalidSpec = false}) {
    deliveryCropPresetId = exchange.DeliveryCropPreset.fromId(
      deliveryCropPresetId,
    ).id;
    const planner = exchange.DeliveryCropPlanner();
    if (emptySpec) {
      deliveryCropPlan = planner.planPreset(
        exchange.DeliveryCropPreset.reportOnly,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
    } else if (invalidSpec) {
      deliveryCropPlan = planner.planPreset(
        exchange.DeliveryCropPreset.crop160x90,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        targetWidth: 161,
        targetHeight: 90,
      );
    } else {
      final preset = exchange.DeliveryCropPreset.fromId(deliveryCropPresetId);
      final reportOnly = preset == exchange.DeliveryCropPreset.reportOnly;
      deliveryCropPlan = planner.planPreset(
        preset,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        targetWidth: reportOnly ? 160 : null,
        targetHeight: reportOnly ? 90 : null,
        x: reportOnly ? 80 : null,
        y: reportOnly ? 45 : null,
      );
    }
    final plan = deliveryCropPlan!;
    deliveryCropMissingCode = plan.ok
        ? null
        : (plan.insufficientCropIssue?.code.id ??
              plan.invalidCropIssue?.code.id);
    if (plan.ok) {
      deliveryCropNote =
          '交付裁切：preset=${plan.request.presetId} · '
          'ok=${plan.ok} · graph=${plan.filterGraph.length}';
    } else {
      deliveryCropNote =
          '交付裁切：preset=$deliveryCropPresetId · '
          'missing=${deliveryCropMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryCrop', {
      'preset': deliveryCropPresetId,
      'ok': plan.ok,
      'missing': deliveryCropMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付裁切（未运行 FFmpeg）');
    status(deliveryCropNote!);
  }

  void planDeliveryCropEmpty() => planDeliveryCrop(emptySpec: true);

  void planDeliveryCropInvalid() => planDeliveryCrop(invalidSpec: true);

  void setExposureCompPreset(String id) {
    exposureCompPresetId = color.ExposurePresetId.fromId(id).id;
    planExposureComp();
  }

  void planExposureComp({bool emptySpec = false, bool invalidSpec = false}) {
    const planner = color.ExposurePlanner();
    if (emptySpec) {
      exposureCompPlan = planner.plan(
        color.ExposureRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        ),
      );
    } else if (invalidSpec) {
      exposureCompPlan = planner.plan(
        color.ExposureRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
          presetId: exposureCompPresetId,
          exposure: 4,
        ),
      );
    } else {
      final presetId = color.ExposurePresetId.fromId(exposureCompPresetId);
      exposureCompPresetId = presetId.id;
      exposureCompPlan = planner.planPreset(
        presetId,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
      );
    }
    final plan = exposureCompPlan!;
    exposureCompMissingCode = plan.ok ? null : plan.errorCode;
    if (plan.ok) {
      exposureCompNote =
          '曝光补偿：preset=${plan.request.presetId ?? exposureCompPresetId} · '
          'ok=${plan.ok} · applied=${plan.appliedFilter} · '
          'reportOnly=${plan.reportOnly} · graph=${plan.filterGraph.length}';
    } else {
      exposureCompNote =
          '曝光补偿：preset=$exposureCompPresetId · '
          'missing=${exposureCompMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('exposureComp', {
      'preset': exposureCompPresetId,
      'ok': plan.ok,
      'missing': exposureCompMissingCode,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划曝光补偿（未运行 FFmpeg）');
    status(exposureCompNote!);
  }

  void planExposureCompEmpty() => planExposureComp(emptySpec: true);

  void planExposureCompInvalid() => planExposureComp(invalidSpec: true);

  void setDynaudNormPreset(String id) {
    dynaudNormPresetId = audio.DynaudnormPresetId.fromId(id).id;
    planDynaudNorm();
  }

  void planDynaudNorm({bool emptySpec = false, bool invalidSpec = false}) {
    final presetId = audio.DynaudnormPresetId.fromId(dynaudNormPresetId);
    dynaudNormPresetId = presetId.id;
    if (emptySpec) {
      dynaudNormPlan = const audio.DynaudnormPlanner().plan(
        input: audio.DynaudnormInput(
          durationSec: 3.0,
          sampleRateHz: 48000,
          channelCount: 2,
        ),
      );
    } else if (invalidSpec) {
      dynaudNormPlan = const audio.DynaudnormPlanner().plan(
        input: audio.DynaudnormInput(
          durationSec: 3.0,
          sampleRateHz: 48000,
          channelCount: 2,
          gausssize: 4,
        ),
        presetId: presetId,
      );
    } else {
      dynaudNormPlan = const audio.DynaudnormPlanner().plan(
        input: audio.DynaudnormInput(
          durationSec: 3.0,
          sampleRateHz: 48000,
          channelCount: 2,
        ),
        presetId: presetId,
      );
    }
    final plan = dynaudNormPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    dynaudNormNote =
        '动态响度归一：preset=${plan.preset.id.id} · '
        'dynaudnorm=${plan.appliesDynaudnorm} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('dynaudNorm', {
      'preset': dynaudNormPresetId,
      'appliesDynaudnorm': plan.appliesDynaudnorm,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划动态响度归一（未运行 FFmpeg）');
    status(dynaudNormNote!);
  }

  void planDynaudNormEmpty() => planDynaudNorm(emptySpec: true);

  void planDynaudNormInvalid() => planDynaudNorm(invalidSpec: true);

  void setSmartBlurPreset(String id) {
    smartBlurPresetId = motion.SmartblurPreset.byId(id).id;
    planSmartBlur();
  }

  void planSmartBlur({bool emptySpec = false, bool invalidSpec = false}) {
    smartBlurPresetId = motion.SmartblurPreset.byId(smartBlurPresetId).id;
    const planner = motion.SmartblurPlanner();
    if (emptySpec) {
      smartBlurPlan = planner.planPreset(
        smartBlurPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
        lumaStrength: 0,
      );
    } else if (invalidSpec) {
      smartBlurPlan = planner.planPreset(
        smartBlurPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
        lumaRadius: 6,
      );
    } else {
      smartBlurPlan = planner.planPreset(
        smartBlurPresetId,
        width: 320,
        height: 180,
        durationSeconds: 2.0,
        frameRate: 24,
      );
    }
    final plan = smartBlurPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code.name];
    smartBlurNote =
        '保边柔化：preset=${plan.request.preset.id} · '
        'applied=${plan.appliedFilter} · reportOnly=${plan.reportOnly} · '
        'unchanged=${plan.pixelsUnchanged} · ok=${plan.ok} · '
        'out=${plan.outputWidth}x${plan.outputHeight} · '
        'error=${plan.errorCode?.name ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('smartBlur', {
      'preset': smartBlurPresetId,
      'coreFilter': plan.coreFilter,
      'filterGraph': plan.filterGraph,
      'appliedFilter': plan.appliedFilter,
      'reportOnly': plan.reportOnly,
      'ok': plan.ok,
      'outputWidth': plan.outputWidth,
      'outputHeight': plan.outputHeight,
      'errorCode': plan.errorCode?.name,
    }, message: '已规划保边柔化（未运行 FFmpeg）');
    status(smartBlurNote!);
  }

  void planSmartBlurEmpty() => planSmartBlur(emptySpec: true);

  void planSmartBlurInvalid() => planSmartBlur(invalidSpec: true);

  void setDeliveryBlackPadPreset(String id) {
    deliveryBlackPadPresetId = exchange.DeliveryBlackPadPreset.fromId(id).id;
    planDeliveryBlackPad();
  }

  void planDeliveryBlackPad({
    bool emptySpec = false,
    bool invalidSpec = false,
  }) {
    deliveryBlackPadPresetId = exchange.DeliveryBlackPadPreset.fromId(
      deliveryBlackPadPresetId,
    ).id;
    const planner = exchange.DeliveryBlackPadPlanner();
    if (emptySpec) {
      deliveryBlackPadPlan = planner.planPreset(
        exchange.DeliveryBlackPadPreset.reportOnly,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
      );
    } else if (invalidSpec) {
      deliveryBlackPadPlan = planner.planPreset(
        exchange.DeliveryBlackPadPreset.padBlack1s,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        stopDuration: -1,
      );
    } else {
      final preset = exchange.DeliveryBlackPadPreset.fromId(
        deliveryBlackPadPresetId,
      );
      final reportOnly = preset == exchange.DeliveryBlackPadPreset.reportOnly;
      deliveryBlackPadPlan = planner.planPreset(
        preset,
        width: 320,
        height: 180,
        fps: 24,
        durationMs: 2000,
        stopDuration: reportOnly ? 1.0 : null,
        color: reportOnly ? 'black' : null,
      );
    }
    final plan = deliveryBlackPadPlan!;
    deliveryBlackPadMissingCode = plan.ok
        ? null
        : (plan.insufficientBlackPadIssue?.code.id ??
              plan.invalidBlackPadIssue?.code.id);
    if (plan.ok) {
      deliveryBlackPadNote =
          '交付黑帧垫长：preset=${plan.request.presetId} · '
          'ok=${plan.ok} · graph=${plan.filterGraph.length}';
    } else {
      deliveryBlackPadNote =
          '交付黑帧垫长：preset=$deliveryBlackPadPresetId · '
          'missing=${deliveryBlackPadMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('deliveryBlackPad', {
      'preset': deliveryBlackPadPresetId,
      'ok': plan.ok,
      'missing': deliveryBlackPadMissingCode,
      'filterGraph': plan.filterGraph,
    }, message: '已规划交付黑帧垫长（未运行 FFmpeg）');
    status(deliveryBlackPadNote!);
  }

  void planDeliveryBlackPadEmpty() => planDeliveryBlackPad(emptySpec: true);

  void planDeliveryBlackPadInvalid() => planDeliveryBlackPad(invalidSpec: true);

  void setColorHoldPreset(String id) {
    colorHoldPresetId = color.ColorholdPresetId.fromId(id).id;
    planColorHold();
  }

  void planColorHold({bool emptySpec = false, bool invalidSpec = false}) {
    const planner = color.ColorholdPlanner();
    if (emptySpec) {
      colorHoldPlan = planner.plan(
        color.ColorholdRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
        ),
      );
    } else if (invalidSpec) {
      colorHoldPlan = planner.plan(
        color.ColorholdRequest(
          width: 320,
          height: 180,
          frameRate: 24,
          durationSeconds: 2,
          presetId: colorHoldPresetId,
          similarity: 1.5,
        ),
      );
    } else {
      final presetId = color.ColorholdPresetId.fromId(colorHoldPresetId);
      colorHoldPresetId = presetId.id;
      colorHoldPlan = planner.planPreset(
        presetId,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
      );
    }
    final plan = colorHoldPlan!;
    colorHoldMissingCode = plan.ok ? null : plan.errorCode;
    if (plan.ok) {
      colorHoldNote =
          '选色保留：preset=${plan.request.presetId ?? colorHoldPresetId} · '
          'ok=${plan.ok} · applied=${plan.appliedFilter} · '
          'reportOnly=${plan.reportOnly} · graph=${plan.filterGraph.length}';
    } else {
      colorHoldNote =
          '选色保留：preset=$colorHoldPresetId · '
          'missing=${colorHoldMissingCode ?? "none"}';
    }
    _storeDemoOrPlanningState('colorHold', {
      'preset': colorHoldPresetId,
      'ok': plan.ok,
      'missing': colorHoldMissingCode,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划选色保留（未运行 FFmpeg）');
    status(colorHoldNote!);
  }

  void planColorHoldEmpty() => planColorHold(emptySpec: true);

  void planColorHoldInvalid() => planColorHold(invalidSpec: true);

  void setAudioPadPreset(String id) {
    audioPadPresetId = audio.ApadPresetId.fromId(id).id;
    planAudioPad();
  }

  void planAudioPad({bool emptySpec = false, bool invalidSpec = false}) {
    final presetId = audio.ApadPresetId.fromId(audioPadPresetId);
    audioPadPresetId = presetId.id;
    if (emptySpec) {
      audioPadPlan = const audio.ApadPlanner().plan(
        input: audio.ApadInput(
          durationSec: 3.0,
          sampleRateHz: 48000,
          channelCount: 2,
        ),
      );
    } else if (invalidSpec) {
      audioPadPlan = const audio.ApadPlanner().plan(
        input: audio.ApadInput(
          durationSec: 3.0,
          sampleRateHz: 48000,
          channelCount: 2,
          padDur: -1,
        ),
        presetId: presetId,
      );
    } else {
      audioPadPlan = const audio.ApadPlanner().plan(
        input: audio.ApadInput(
          durationSec: 3.0,
          sampleRateHz: 48000,
          channelCount: 2,
        ),
        presetId: presetId,
      );
    }
    final plan = audioPadPlan!;
    final warningCodes = [for (final w in plan.warnings) w.code];
    audioPadNote =
        '节目静音垫长：preset=${plan.preset.id.id} · '
        'apad=${plan.appliesApad} · reportOnly=${plan.isReportOnly} · '
        'out=${plan.expectedOutputDurationSec}s · '
        'error=${plan.errorCode ?? "none"} · '
        'warnings=${warningCodes.isEmpty ? "none" : warningCodes.join(",")}';
    _storeDemoOrPlanningState('audioPad', {
      'preset': audioPadPresetId,
      'appliesApad': plan.appliesApad,
      'isReportOnly': plan.isReportOnly,
      'filterGraph': plan.filterGraph,
      'errorCode': plan.errorCode,
    }, message: '已规划节目静音垫长（未运行 FFmpeg）');
    status(audioPadNote!);
  }

  void planAudioPadEmpty() => planAudioPad(emptySpec: true);

  void planAudioPadInvalid() => planAudioPad(invalidSpec: true);

  /// Rewrite domain bake graphs onto a single `[vout]` chain (motion → color → delivery).
  static String stitchFinisherBakeVideoGraphs(List<String> graphs) {
    final applied = <String>[
      for (final raw in graphs)
        if (raw.trim().isNotEmpty) raw.trim(),
    ];
    if (applied.isEmpty) {
      return '';
    }
    if (applied.length == 1) {
      return applied.single;
    }
    final parts = <String>[];
    for (var i = 0; i < applied.length; i++) {
      var g = applied[i];
      final inLabel = i == 0 ? '0:v' : 'fb${i - 1}';
      final outLabel = i == applied.length - 1 ? 'vout' : 'fb$i';
      g = g.replaceAllMapped(RegExp(r'\[([^\]]+)\]'), (match) {
        final pad = match.group(1)!;
        if (pad == '0:v' || pad == 'vout') {
          return match.group(0)!;
        }
        return '[d${i}_$pad]';
      });
      if (!g.startsWith('[0:v]')) {
        throw StateError('domain bake graph must start with [0:v]: $g');
      }
      g = '[$inLabel]${g.substring(5)}';
      final last = g.lastIndexOf('[vout]');
      if (last < 0) {
        throw StateError('domain bake graph must end with [vout]: $g');
      }
      g = '${g.substring(0, last)}[$outLabel]${g.substring(last + 6)}';
      parts.add(g);
    }
    return parts.join(';');
  }

  void setFinisherBakeMotionEnabled(bool enabled) {
    finisherBakeMotionEnabled = enabled;
    planFinisherBake();
  }

  void setFinisherBakeColorEnabled(bool enabled) {
    finisherBakeColorEnabled = enabled;
    planFinisherBake();
  }

  void setFinisherBakeDeliveryEnabled(bool enabled) {
    finisherBakeDeliveryEnabled = enabled;
    planFinisherBake();
  }

  void setFinisherBakeDeliveryCropEnabled(bool enabled) {
    finisherBakeDeliveryCropEnabled = enabled;
    planFinisherBake();
  }

  void setFinisherBakeAudioEnabled(bool enabled) {
    finisherBakeAudioEnabled = enabled;
    planFinisherBake();
  }

  void setFinisherBakeMotionPreset(String id) {
    finisherBakeMotionPresetId = motion.MotionFinisherBakePreset.byId(id).id;
    planFinisherBake();
  }

  void setFinisherBakeColorPreset(String id) {
    finisherBakeColorPresetId = color.ColorFinisherBakePresetId.fromId(id).id;
    planFinisherBake();
  }

  void setFinisherBakeDeliveryPreset(String id) {
    finisherBakeDeliveryPresetId = exchange.DeliveryFinisherBakePreset.fromId(
      id,
    ).id;
    planFinisherBake();
  }

  void setFinisherBakeAudioPreset(String id) {
    finisherBakeAudioPresetId = audio.AudioFinisherBakePresetId.fromId(id).id;
    planFinisherBake();
  }

  void planFinisherBake() {
    final videoGraphs = <String>[];

    if (finisherBakeMotionEnabled) {
      finisherBakeMotionPresetId = motion.MotionFinisherBakePreset.byId(
        finisherBakeMotionPresetId,
      ).id;
      finisherBakeMotionPlan = const motion.MotionFinisherBakePlanner()
          .planPreset(
            finisherBakeMotionPresetId,
            width: 320,
            height: 180,
            durationSeconds: 2.0,
            frameRate: 24,
          );
      final mp = finisherBakeMotionPlan!;
      if (mp.ok && mp.appliedFilter && mp.filterGraph.isNotEmpty) {
        videoGraphs.add(mp.filterGraph);
      }
    } else {
      finisherBakeMotionPlan = null;
    }

    if (finisherBakeColorEnabled) {
      final colorId = color.ColorFinisherBakePresetId.fromId(
        finisherBakeColorPresetId,
      );
      finisherBakeColorPresetId = colorId.id;
      finisherBakeColorPlan = const color.ColorFinisherBakePlanner().planPreset(
        colorId,
        width: 320,
        height: 180,
        frameRate: 24,
        durationSeconds: 2,
      );
      final cp = finisherBakeColorPlan!;
      if (cp.ok && cp.appliedFilter && cp.filterGraph.isNotEmpty) {
        videoGraphs.add(cp.filterGraph);
      }
    } else {
      finisherBakeColorPlan = null;
    }

    if (finisherBakeDeliveryEnabled) {
      final deliveryPreset = exchange.DeliveryFinisherBakePreset.fromId(
        finisherBakeDeliveryPresetId,
      );
      finisherBakeDeliveryPresetId = deliveryPreset.id;
      final segmentIds =
          deliveryPreset == exchange.DeliveryFinisherBakePreset.reportOnly
          ? null
          : (finisherBakeDeliveryCropEnabled ? null : <String>['pad_black_1s']);
      finisherBakeDeliveryPlan = const exchange.DeliveryFinisherBakePlanner()
          .planPreset(
            deliveryPreset,
            width: 320,
            height: 180,
            fps: 24,
            durationMs: 2000,
            segmentIds: segmentIds,
          );
      final dp = finisherBakeDeliveryPlan!;
      if (dp.ok && dp.filterGraph.isNotEmpty) {
        videoGraphs.add(dp.filterGraph);
      }
    } else {
      finisherBakeDeliveryPlan = null;
    }

    finisherBakeVideoFilterGraph = stitchFinisherBakeVideoGraphs(videoGraphs);

    if (finisherBakeAudioEnabled) {
      final audioId = audio.AudioFinisherBakePresetId.fromId(
        finisherBakeAudioPresetId,
      );
      finisherBakeAudioPresetId = audioId.id;
      finisherBakeAudioPlan = const audio.AudioFinisherBakePlanner().planPreset(
        audioId,
        durationSec: 3.0,
        sampleRateHz: 48000,
        channelCount: 2,
      );
      final ap = finisherBakeAudioPlan!;
      finisherBakeAudioFilterGraph = (ap.ok && ap.appliesBake)
          ? ap.filterGraph
          : '';
    } else {
      finisherBakeAudioPlan = null;
      finisherBakeAudioFilterGraph = '';
    }

    finisherBakeNote =
        '成片精修烘焙：motion=${finisherBakeMotionEnabled ? finisherBakeMotionPresetId : "off"} · '
        'color=${finisherBakeColorEnabled ? finisherBakeColorPresetId : "off"} · '
        'delivery=${finisherBakeDeliveryEnabled ? finisherBakeDeliveryPresetId : "off"}'
        '${finisherBakeDeliveryEnabled && !finisherBakeDeliveryCropEnabled ? "(pad-only)" : ""} · '
        'audio=${finisherBakeAudioEnabled ? finisherBakeAudioPresetId : "off"} · '
        'v=${finisherBakeVideoFilterGraph.length} · a=${finisherBakeAudioFilterGraph.length}';

    final d = Map<String, dynamic>.from(data);
    d['finisherBake'] = {
      'motionEnabled': finisherBakeMotionEnabled,
      'colorEnabled': finisherBakeColorEnabled,
      'deliveryEnabled': finisherBakeDeliveryEnabled,
      'deliveryCropEnabled': finisherBakeDeliveryCropEnabled,
      'audioEnabled': finisherBakeAudioEnabled,
      'motionPreset': finisherBakeMotionPresetId,
      'colorPreset': finisherBakeColorPresetId,
      'deliveryPreset': finisherBakeDeliveryPresetId,
      'audioPreset': finisherBakeAudioPresetId,
      'videoFilterGraph': finisherBakeVideoFilterGraph,
      'audioFilterGraph': finisherBakeAudioFilterGraph,
      'motionGraph': finisherBakeMotionPlan?.filterGraph,
      'colorGraph': finisherBakeColorPlan?.filterGraph,
      'deliveryGraph': finisherBakeDeliveryPlan?.filterGraph,
      'audioGraph': finisherBakeAudioPlan?.filterGraph,
    };
    session.commitProfessional(d, message: '已更新成片精修烘焙参数');
    status(finisherBakeNote!);
  }
}


/// Mixer-side plan for one clip taking part in an active audioEqualPower
/// crossfade (Group B #1 PEC / #3 audio, mixer & two-pass LUFS parity R2).
final class _MixerEqualPowerClip {
  _MixerEqualPowerClip({
    required this.clipId,
    required this.origStartFrame,
    required this.origClipFrames,
    required this.startFrame,
    required this.endFrame,
    required this.sourceStartFrame,
    required this.reverse,
    required this.freeze,
    required this.windows,
  });

  final String clipId;
  final int origStartFrame;
  final int origClipFrames;

  /// Extended destination range [startFrame, endFrame).
  final int startFrame;
  final int endFrame;
  final int sourceStartFrame;
  final bool reverse;
  final bool freeze;

  /// Quantized windows: (startFrame, endFrame, isLeftRole).
  final List<(int, int, bool)> windows;

  int get clipFrames => endFrame - startFrame;
}

final class _MixerEqualPowerPrecheck {
  const _MixerEqualPowerPrecheck(this.plans, this.maxPlannedEndFrame);

  final Map<String, _MixerEqualPowerClip> plans;

  /// Largest extended end among active, non-freeze planned clips.
  final int? maxPlannedEndFrame;
}

doc.Q? _mixerEqualPowerQ(Object? v) {
  if (v is! Map) return null;
  try {
    return doc.Q.fromJson(Map<String, dynamic>.from(v));
  } catch (_) {
    return null;
  }
}

/// §3.1–§3.6 pre-check. Returns null when the document has no enabled
/// audioEqualPower transition (original hard-cut path). Throws
/// [StudioException] for every Fail-Closed condition. [outputFrames] is the
/// mixer's original output length; window bounds are checked against the
/// length extended to cover active planned ends.
_MixerEqualPowerPrecheck? _precheckMixerAudioEqualPower({
  required Map<String, dynamic>? document,
  required List<WorkbenchTrack> audioTracks,
  required List<WorkbenchClip> sessionClips,
  required bool Function(String trackId) trackAudible,
  required Map<String, audio.AudioBuffer> pcm,
  required int sampleRate,
  required int outputFrames,
  required motion.ClipRetimeSpec Function(String clipId) resolveClipRetime,
}) {
  if (document == null) return null;
  final transitions = document['transitions'];
  if (transitions is! List) return null;
  final endpointIds = <String>{};
  for (final t in transitions) {
    if (t is! Map || t['enabled'] != true || t['kind'] != 'audioEqualPower') {
      continue;
    }
    final left = t['leftClipId'];
    final right = t['rightClipId'];
    if (left is String) endpointIds.add(left);
    if (right is String) endpointIds.add(right);
  }
  if (endpointIds.isEmpty) return null;
  if (sampleRate < 1) {
    throw const StudioException('AUDIO_PCM_INVALID');
  }
  int toFrame(doc.Q t) =>
      doc.sampleIndex(t, sampleRate, doc.Rounding.tiesToEven).toInt();

  final sequences = document['sequences'];
  final rootId = document['rootSequenceId'];
  Object? rootSeqId = rootId;
  if (rootSeqId == null && sequences is List && sequences.isNotEmpty) {
    final first = sequences.first;
    if (first is Map) rootSeqId = first['id'];
  }
  // Document clips by id, with the id of the sequence that holds them.
  final docClips = <String, (Map, Object?)>{};
  final docTracks = <String, Map>{};
  if (sequences is List) {
    for (final s in sequences) {
      if (s is! Map) continue;
      for (final tr in (s['tracks'] as List? ?? const [])) {
        if (tr is! Map) continue;
        if (tr['id'] is String) docTracks[tr['id'] as String] = tr;
        for (final c in (tr['items'] as List? ?? const [])) {
          if (c is Map && c['id'] is String) {
            docClips[c['id'] as String] = (c, s['id']);
          }
        }
      }
    }
  }
  final sessionById = <String, WorkbenchClip>{
    for (final c in sessionClips) c.id: c,
  };
  final audioTrackIds = {for (final t in audioTracks) t.id};

  final contributions = <doc.AudioEqualPowerContribution>[];
  final owners = <WorkbenchClip?>[];
  final timelineInvalid = <bool>[];
  final sourceInvalid = <bool>[];
  final sourceStarts = <doc.Q?>[];
  final freezes = <bool>[];
  final reverses = <bool>[];

  void addEndpoint(String clipId, String trackId, WorkbenchClip? clip) {
    final entry = docClips[clipId];
    final docClip = entry?.$1;
    if (docClip != null && docClip['enabled'] != true) return;
    final retime = resolveClipRetime(clipId);
    final tl = docClip == null ? null : docClip['timelineRange'];
    final rootStart = tl is Map ? _mixerEqualPowerQ(tl['start']) : null;
    final rootDuration = tl is Map ? _mixerEqualPowerQ(tl['duration']) : null;
    final sr = docClip == null ? null : docClip['sourceRange'];
    final srcStart = sr is Map ? _mixerEqualPowerQ(sr['start']) : null;
    final srcDuration = sr is Map ? _mixerEqualPowerQ(sr['duration']) : null;
    final seqId = entry?.$2;
    contributions.add(
      doc.AudioEqualPowerContribution(
        leafClipId: clipId,
        rootTrackId: trackId,
        rootStart: rootStart ?? doc.Q.of(0),
        rootDuration: rootDuration ?? doc.Q.of(0),
        leafSourceStart: srcStart ?? doc.Q.of(0),
        leafSourceDuration: srcDuration ?? doc.Q.of(0),
        isNested: rootSeqId != null && seqId != null && seqId != rootSeqId,
        embeddedFromVideo: false,
        reverse: retime.reverse,
        freeze: retime.freeze,
      ),
    );
    owners.add(clip);
    timelineInvalid.add(rootStart == null || rootDuration == null);
    sourceInvalid.add(srcStart == null || srcDuration == null);
    sourceStarts.add(srcStart);
    freezes.add(retime.freeze);
    reverses.add(retime.reverse);
  }

  final seen = <String>{};
  for (final track in audioTracks) {
    for (final clip in sessionClips.where((c) => c.trackId == track.id)) {
      if (!endpointIds.contains(clip.id)) continue;
      seen.add(clip.id);
      if (!trackAudible(track.id)) continue;
      if (clip.muted) continue;
      addEndpoint(clip.id, track.id, clip);
    }
  }
  // Endpoints that exist only in the document (e.g. nested sequences) are
  // still contributed so the shared planner can reject them explicitly.
  for (final clipId in endpointIds) {
    if (seen.contains(clipId) || sessionById.containsKey(clipId)) continue;
    final entry = docClips[clipId];
    if (entry == null) continue;
    final trackId = entry.$1['trackId'];
    if (trackId is! String) continue;
    final docTrack = docTracks[trackId];
    if (docTrack != null && docTrack['kind'] != 'audio') continue;
    if (audioTrackIds.contains(trackId) && !trackAudible(trackId)) continue;
    addEndpoint(clipId, trackId, null);
  }

  final plans = doc.planAudioEqualPowerTransitions(
    document: document,
    contributions: contributions,
  );

  final result = <String, _MixerEqualPowerClip>{};
  int? maxPlannedEnd;
  for (var i = 0; i < contributions.length; i++) {
    final plan = plans[i];
    if (plan == null) continue;
    final c = contributions[i];
    final clipId = c.leafClipId;
    if (timelineInvalid[i]) {
      throw const StudioException('TRANSITION_RANGE');
    }
    if (!freezes[i] && sourceInvalid[i]) {
      throw const StudioException('TRANSITION_HANDLE_MISSING');
    }
    final clip = owners[i];
    final docClip = docClips[clipId]?.$1;
    // §3.6 consistency: session rate and mixer-detected retime maps.
    if (clip != null && clip.rate != 1.0) {
      throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
    }
    if (docClip != null) {
      if (doc.speedCurveMapForClip(document, docClip) != null) {
        throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
      }
      final rawTimeMap = docClip['timeMap'];
      if (rawTimeMap is Map && rawTimeMap['kind'] != 'linear') {
        throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
      }
      if (rawTimeMap is Map) {
        final rate = _mixerEqualPowerQ(rawTimeMap['rate']);
        if (rate != null && rate != doc.Q.of(1)) {
          throw const StudioException('TRANSITION_PROFILE_UNSUPPORTED');
        }
      }
    }
    final origStartFrame = toFrame(c.rootStart);
    final origEndFrame = toFrame(c.rootStart + c.rootDuration);
    final origClipFrames = origEndFrame - origStartFrame;
    final startFrame = toFrame(c.rootStart - plan.headExt);
    final endFrame = toFrame(c.rootStart + c.rootDuration + plan.tailExt);
    if (!freezes[i]) {
      if (startFrame < 0 || endFrame <= startFrame || origClipFrames <= 0) {
        throw const StudioException('AUDIO_SEGMENT_RANGE');
      }
      if (maxPlannedEnd == null || endFrame > maxPlannedEnd) {
        maxPlannedEnd = endFrame;
      }
    }
    final windows = <(int, int, bool)>[
      for (final w in plan.windows)
        (toFrame(w.start), toFrame(w.end), w.role == 'left'),
    ];
    final sourceStart = sourceStarts[i];
    result[clipId] = _MixerEqualPowerClip(
      clipId: clipId,
      origStartFrame: origStartFrame,
      origClipFrames: origClipFrames,
      startFrame: startFrame,
      endFrame: endFrame,
      sourceStartFrame: sourceStart == null ? 0 : toFrame(sourceStart),
      reverse: reverses[i],
      freeze: freezes[i],
      windows: windows,
    );
  }
  if (result.isEmpty) {
    return const _MixerEqualPowerPrecheck({}, null);
  }
  final frames = maxPlannedEnd == null
      ? outputFrames
      : math.max(outputFrames, maxPlannedEnd);

  for (final p in result.values) {
    if (p.freeze) continue;
    if (p.startFrame < 0 ||
        p.endFrame <= p.startFrame ||
        p.origClipFrames <= 0 ||
        p.endFrame > frames) {
      throw const StudioException('AUDIO_SEGMENT_RANGE');
    }
    for (final w in p.windows) {
      if (w.$2 <= w.$1 ||
          w.$1 < p.startFrame ||
          w.$2 > p.startFrame + p.clipFrames ||
          w.$1 < 0 ||
          w.$2 > frames) {
        throw const StudioException('TRANSITION_RANGE');
      }
    }
    for (var a = 0; a < p.windows.length; a++) {
      for (var b = a + 1; b < p.windows.length; b++) {
        final wa = p.windows[a];
        final wb = p.windows[b];
        if (wa.$1 < wb.$2 && wb.$1 < wa.$2) {
          throw const StudioException('TRANSITION_RANGE');
        }
      }
    }
    // §3.3 loaded PCM handle check.
    final buffer = pcm[p.clipId];
    if (buffer == null) {
      throw const StudioException('TRANSITION_HANDLE_MISSING');
    }
    for (var dest = p.startFrame; dest < p.endFrame; dest++) {
      final local = dest - p.origStartFrame;
      final sourceIndex = p.reverse
          ? p.sourceStartFrame + (p.origClipFrames - 1 - local)
          : p.sourceStartFrame + local;
      if (sourceIndex < 0 || sourceIndex >= buffer.frames) {
        throw const StudioException('TRANSITION_HANDLE_MISSING');
      }
      for (final plane in buffer.planes) {
        if (sourceIndex >= plane.length) {
          throw const StudioException('TRANSITION_HANDLE_MISSING');
        }
      }
    }
  }
  return _MixerEqualPowerPrecheck(result, maxPlannedEnd);
}

class _TimelineMixScratch {
  audio.AudioBuffer? buffer;
  List<String> audibleTracks = const [];
  String? note;
}

class _MixerTwoPassComputation {
  const _MixerTwoPassComputation({
    required this.buffer,
    required this.note,
  });

  final audio.AudioBuffer? buffer;
  final String note;
}

class _PcmBaselineEntry {
  const _PcmBaselineEntry({
    required this.original,
    required this.copy,
  });

  final audio.AudioBuffer original;
  final audio.AudioBuffer copy;
}

class _MixerLufsInputBaseline {
  _MixerLufsInputBaseline({
    required this.projectBaselineJson,
    required this.hasPcmLoader,
    required this.pcmSnapshot,
  });

  final String projectBaselineJson;
  final bool hasPcmLoader;
  final Map<String, _PcmBaselineEntry> pcmSnapshot;

  void clearPcmCopies() {
    pcmSnapshot.clear();
  }
}

class _MixerLufsResult {
  const _MixerLufsResult({
    required this.timelineMixBuffer,
    required this.timelineMixAudibleTracks,
    required this.timelineMixNote,
    required this.mixerTwoPassBuffer,
    required this.mixerTwoPassNote,
  });

  final audio.AudioBuffer? timelineMixBuffer;
  final List<String> timelineMixAudibleTracks;
  final String? timelineMixNote;
  final audio.AudioBuffer? mixerTwoPassBuffer;
  final String? mixerTwoPassNote;
}

class _ActiveMixerLufsRun {
  _ActiveMixerLufsRun({
    required this.seq,
    required this.draftId,
    required this.generation,
  });

  final int seq;
  final String? draftId;
  final int generation;
  _MixerLufsInputBaseline? baseline;
  String? jobId;
  BackgroundTaskContext? latestContext;
  Future<void>? inFlightLoopFuture;
  bool mixCompleted = false;
  _TimelineMixScratch? mixScratch;
  _MixerTwoPassComputation? twoPassResult;
  bool published = false;
  _MixerLufsResult? finalResult;
  bool userCanceled = false;
  bool staleInvalidated = false;
  bool suppressedNote = false;
  bool ended = false;
}

class _PublishedMixerLufsRecord {
  _PublishedMixerLufsRecord({
    required this.jobId,
    required this.draftId,
    required this.generation,
    required this.projectBaselineJson,
  });

  final String? jobId;
  final String? draftId;
  final int generation;
  final String projectBaselineJson;
  bool stale = false;
}
