/// In-memory four-zone workbench session: transport, timeline clips,
/// layout split fractions, undo/redo, and drawer / settings selection.
/// This library does not import dart:io and can be used by Linux and Web.
library;

import 'package:studio_document/project_asset_resolver.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'workbench_playback_clock.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'workbench_motion_language.dart';

import 'dart:async' show scheduleMicrotask, unawaited;
import 'dart:convert';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

export 'dart:typed_data' show Uint8List;
export 'package:studio_media_cache/studio_media_cache.dart'
    show MediaBinEntry, MediaBinType;

import 'professional_workbench_controller.dart';
import 'closed_items_entry_shell.dart';
import 'os_clipboard.dart';
import 'professional_nle_adapter.dart';
import 'live_preview_math.dart';

import 'package:flutter/foundation.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'workbench_session_i18n.dart';

/// Kind of pending explicit transition-removal confirmation for retime edits.
enum PendingRetimeKind { constantRate, speedCurve }

/// Single mutually-exclusive pending request created when a constant-rate
/// stretch or speed-curve edit is refused solely because of removable
/// transition conflicts and preflight removal succeeds.
final class PendingRetimeTransitionRemoval {
  PendingRetimeTransitionRemoval({
    required this.kind,
    required this.editVersion,
    required List<String> targetClipIds,
    required Map<String, double> targetRatesBefore,
    required Set<String> conflictTransitionIds,
    this.requestedRate,
    this.speedCurveClipId,
    List<doc.SpeedCurvePoint>? speedCurvePoints,
  }) : targetClipIds = List.unmodifiable(targetClipIds),
       targetRatesBefore = Map.unmodifiable(targetRatesBefore),
       conflictTransitionIds = Set.unmodifiable(conflictTransitionIds),
       speedCurvePoints = speedCurvePoints == null
           ? null
           : List.unmodifiable(speedCurvePoints);

  final PendingRetimeKind kind;
  final int editVersion;
  final List<String> targetClipIds;
  final Map<String, double> targetRatesBefore;
  final Set<String> conflictTransitionIds;
  final double? requestedRate;
  final String? speedCurveClipId;
  final List<doc.SpeedCurvePoint>? speedCurvePoints;
}

/// Immutable in-memory session clipboard snapshot (Step 4B).
/// Never persisted, never reads or writes the OS clipboard.
final class WorkbenchSessionClipboard {
  WorkbenchSessionClipboard({
    required this.payload,
    required this.draftId,
    required this.copySequence,
    required Map<String, ({double gainDb, bool muted})> clipAudioBySourceId,
  }) : clipAudioBySourceId = Map.unmodifiable(clipAudioBySourceId);

  final doc.ClipboardPayload payload;
  final String? draftId;
  final int copySequence;
  final Map<String, ({double gainDb, bool muted})> clipAudioBySourceId;
}

const defaultLeftFraction = 0.22;
const defaultRightFraction = 0.24;
const defaultTimelineFraction = 0.30;
const minLeftFraction = 0.12;
const minRightFraction = 0.16;
const minCenterFraction = 0.28;
const minTimelineFraction = 0.16;
const maxTimelineFraction = 0.52;
const frameDurationUs = 33333;
const secondDurationUs = 1000000;
const minZoom = 0.25;
const maxZoom = 8.0;

final class WorkbenchClip {
  const WorkbenchClip({
    required this.id,
    required this.trackId,
    required this.label,
    required this.startUs,
    required this.durationUs,
    this.muted = false,
    this.selected = false,
    this.rate = 1,
    this.gainDb = 0,
    this.sourceInUs = 0,
    this.assetId,
  });

  final String id;
  final String trackId;
  final String label;
  final int startUs;
  final int durationUs;
  final bool muted;
  final bool selected;
  final double rate;
  final double gainDb;
  final int sourceInUs;
  final String? assetId;

  int get endUs => startUs + durationUs;

  WorkbenchClip copyWith({
    int? startUs,
    int? durationUs,
    bool? muted,
    bool? selected,
    String? label,
    double? rate,
    double? gainDb,
    int? sourceInUs,
  }) => WorkbenchClip(
    id: id,
    trackId: trackId,
    label: label ?? this.label,
    startUs: startUs ?? this.startUs,
    durationUs: durationUs ?? this.durationUs,
    muted: muted ?? this.muted,
    selected: selected ?? this.selected,
    rate: rate ?? this.rate,
    gainDb: gainDb ?? this.gainDb,
    sourceInUs: sourceInUs ?? this.sourceInUs,
    assetId: assetId,
  );
}


/// Result of [DesktopWorkbenchSession.batchRelinkOfflineMedia].
final class BatchRelinkReport {
  const BatchRelinkReport({
    required this.relinkedIds,
    required this.unresolvedIds,
  });

  final List<String> relinkedIds;
  final List<String> unresolvedIds;
}

/// Portable subtitle sidecar reference stored under `projectRoot/captions/`.
final class WorkbenchCaptionSidecar {
  const WorkbenchCaptionSidecar({
    required this.id,
    required this.uri,
    required this.format,
    required this.hash,
    this.offline = false,
  });

  final String id;
  final String uri;
  final String format;
  final String hash;
  final bool offline;

  WorkbenchCaptionSidecar copyWith({String? uri, bool? offline}) =>
      WorkbenchCaptionSidecar(
        id: id,
        uri: uri ?? this.uri,
        format: format,
        hash: hash,
        offline: offline ?? this.offline,
      );

  Map<String, dynamic> toJson({String? serializedUri}) => {
    'id': id,
    'uri': serializedUri ?? uri,
    'format': format,
    'hash': hash,
    'offline': offline,
  };

  factory WorkbenchCaptionSidecar.fromJson(Map<String, dynamic> d) =>
      WorkbenchCaptionSidecar(
        id: d['id'] as String,
        uri: d['uri'] as String,
        format: d['format'] as String? ?? 'srt',
        hash: d['hash'] as String? ?? '',
        offline: d['offline'] as bool? ?? false,
      );
}

/// Summary of legacy absolute-path migration performed during [restoreProjectJson].
final class ProjectAssetMigrationReport {
  const ProjectAssetMigrationReport({
    required this.hadLegacyAbsolutePaths,
    required this.migratedCount,
    required this.offlineEntryIds,
    required this.missingFontRefs,
    required this.droppedUnresolvedProxies,
  });

  final bool hadLegacyAbsolutePaths;
  final int migratedCount;
  final List<String> offlineEntryIds;
  final List<String> missingFontRefs;
  final int droppedUnresolvedProxies;
}

final class WorkbenchTrack {
  const WorkbenchTrack({
    required this.id,
    this.muted = false,
    this.locked = false,
    this.solo = false,
    this.visible = true,
    this.gainDb = 0,
    this.syncLock = true,
  });

  final String id;
  final bool muted;
  final bool locked;
  final bool solo;
  final bool visible;
  final double gainDb;
  final bool syncLock;

  WorkbenchTrack copyWith({
    bool? muted,
    bool? locked,
    bool? solo,
    bool? visible,
    double? gainDb,
    bool? syncLock,
  }) => WorkbenchTrack(
    id: id,
    muted: muted ?? this.muted,
    locked: locked ?? this.locked,
    solo: solo ?? this.solo,
    visible: visible ?? this.visible,
    gainDb: gainDb ?? this.gainDb,
    syncLock: syncLock ?? this.syncLock,
  );
}

enum AppliedPrefabKind { lut, sticker, caption, transition, template, other }

AppliedPrefabKind appliedPrefabKindFor(String type) => switch (type) {
  'lutCube' => AppliedPrefabKind.lut,
  'sticker' => AppliedPrefabKind.sticker,
  'captionStyle' => AppliedPrefabKind.caption,
  'transitionPreset' => AppliedPrefabKind.transition,
  'playCover' => AppliedPrefabKind.template,
  _ => AppliedPrefabKind.other,
};

/// A prefab currently mounted on the project or a selected clip.
final class AppliedPrefab {
  const AppliedPrefab({
    required this.id,
    required this.assetId,
    required this.label,
    required this.type,
    this.clipId,
    this.view = 'front',
    this.expression = 'neutral',
  });

  final String id;
  final String assetId;
  final String label;
  final String type;
  final String? clipId;
  final String view;
  final String expression;

  AppliedPrefabKind get kind => appliedPrefabKindFor(type);
}

final class _PanelSessionState {
  _PanelSessionState({
    required this.label,
    required this.base,
    required this.baseFingerprint,
    required this.baseProjectJson,
  });

  final String label;
  final _Snapshot base;
  final String baseFingerprint;
  final Map<String, dynamic> baseProjectJson;
  final List<_Snapshot> localUndo = [];
  final List<_Snapshot> localRedo = [];
  int localUndoPushSeq = 0;
  bool inLocalGroup = false;
  _Snapshot? localGroupBase;
  String? localGroupBaseFingerprint;
  int opCount = 0;
}

Object? _deepCopyJsonValue(Object? value) {
  if (value is Map) {
    return <String, dynamic>{
      for (final entry in value.entries)
        '${entry.key}': _deepCopyJsonValue(entry.value),
    };
  }
  if (value is List) {
    return <Object?>[for (final item in value) _deepCopyJsonValue(item)];
  }
  return value;
}

Map<String, dynamic> _deepCopyJsonMap(Map<String, dynamic> source) =>
    <String, dynamic>{
      for (final entry in source.entries)
        entry.key: _deepCopyJsonValue(entry.value),
    };

bool _jsonValueEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_jsonValueEquals(a[key], b[key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_jsonValueEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Group A #4: the single active offline media / caption scan of a session.
final class _ActiveOfflineScan {
  _ActiveOfflineScan({
    required this.includeCaptionSidecars,
    required this.exists,
    required this.draftId,
    required this.generation,
    required this.projectRoot,
    required this.epoch,
  });

  final bool includeCaptionSidecars;
  final Future<bool> Function(String uri) exists;
  final String? draftId;
  final int generation;
  final String? projectRoot;
  final int epoch;

  /// Outer wrapped future: cancellation completes normally.
  late Future<void> future;
  String? jobId;
  bool canceledBySession = false;
  bool invalidatedBySourceMedia = false;
  bool wroteBack = false;
}

/// Group A #4: one in-flight Web media byte restore registered in the
/// background task center.
final class _ActiveWebMediaRestore {
  _ActiveWebMediaRestore({
    required this.port,
    required this.draftId,
    required this.boundDraftId,
    required this.generation,
    required this.projectRoot,
    required this.epoch,
  });

  final WebMediaByteStoragePort port;

  /// Storage key passed by the caller.
  final String draftId;

  /// Session draft binding captured when the restore started (may be null).
  final String? boundDraftId;
  final int generation;
  final String? projectRoot;
  final int epoch;

  /// Outer wrapped future: cancellation completes normally with an empty report.
  late Future<WebMediaRestoreReport> future;
  String? jobId;
  bool canceledBySession = false;
  bool invalidatedBySourceMedia = false;
  bool wroteBack = false;
}

/// One item read from Web byte storage, kept as raw bytes until the final
/// synchronous writeback decides the item still matches the current project.
final class _WebMediaRestoreRead {
  const _WebMediaRestoreRead.restored(Uint8List this.bytes)
    : quotaExceeded = false;
  const _WebMediaRestoreRead.offline({this.quotaExceeded = false})
    : bytes = null;

  final Uint8List? bytes;
  final bool quotaExceeded;
}

/// Immutable read-only view of one step in the editing history timeline.
final class WorkbenchHistoryStep {
  const WorkbenchHistoryStep({
    required this.index,
    required this.label,
    required this.isCurrent,
    required this.isRedo,
    required this.clipCount,
    required this.trackCount,
  });

  final int index;
  final String label;
  final bool isCurrent;
  final bool isRedo;
  final int clipCount;
  final int trackCount;
}

final class _Snapshot {
  const _Snapshot({
    required this.clips,
    required this.tracks,
    required this.playheadUs,
    required this.appliedPrefabs,
    this.mountedTemplateId,
    this.mountedTemplateLabel,
    this.prefabSeq = 0,
    this.markers = const [],
    this.snapping = true,
    this.media = const [],
    this.captionSidecars = const [],
    this.fontRefUris = const {},
    this.proxyMode = ProxyMode.original,
    this.keyframes = const [],
    this.previewStrength = 1,
    this.professional = const {},
    this.inPointUs,
    this.outPointUs,
    this.actionLabel,
    this.nestedEditContext,
  });

  final Map<String, dynamic> professional;
  final List<AdmittedKeyframeMark> keyframes;
  final double previewStrength;
  final List<MediaBinEntry> media;
  final List<WorkbenchCaptionSidecar> captionSidecars;
  final Map<String, String> fontRefUris;
  final ProxyMode proxyMode;
  final List<int> markers;
  final bool snapping;
  final List<WorkbenchClip> clips;
  final List<WorkbenchTrack> tracks;
  final int playheadUs;
  final List<AppliedPrefab> appliedPrefabs;
  final String? mountedTemplateId;
  final String? mountedTemplateLabel;
  final int prefabSeq;
  final int? inPointUs;
  final int? outPointUs;

  /// Semantic name of the edit that moved the timeline away from this
  /// snapshot (e.g. '调色面板应用'). Null falls back to '撤销步 #N'.
  final String? actionLabel;
  final NestedEditorEditContext? nestedEditContext;

  _Snapshot copyWith({
    List<WorkbenchClip>? clips,
    List<WorkbenchTrack>? tracks,
    String? actionLabel,
    NestedEditorEditContext? nestedEditContext,
  }) => _Snapshot(
    professional: professional,
    keyframes: keyframes,
    previewStrength: previewStrength,
    media: media,
    captionSidecars: captionSidecars,
    fontRefUris: fontRefUris,
    proxyMode: proxyMode,
    markers: markers,
    snapping: snapping,
    clips: clips ?? this.clips,
    tracks: tracks ?? this.tracks,
    playheadUs: playheadUs,
    appliedPrefabs: appliedPrefabs,
    mountedTemplateId: mountedTemplateId,
    mountedTemplateLabel: mountedTemplateLabel,
    prefabSeq: prefabSeq,
    inPointUs: inPointUs,
    outPointUs: outPointUs,
    actionLabel: actionLabel ?? this.actionLabel,
    nestedEditContext: nestedEditContext ?? this.nestedEditContext,
  );
}

/// Right-rail modes. Export / delivery / interchange / review replace the inspector.
enum WorkbenchRightRailKind {
  tools,
  export,
  delivery,
  smartCaptions,
  interchange,
  review,
}

/// Editing-bay workbench state the shell binds shortcuts and pointers to.
/// Real autosave snapshot record for the current project (D7 / P-028).
final class WorkbenchAutosaveRecord {
  const WorkbenchAutosaveRecord({
    required this.id,
    required this.sequence,
    required this.savedAtMs,
    required this.label,
    required this.projectJson,
  });

  final String id;
  final int sequence;
  final int savedAtMs;
  final String label;
  final Map<String, dynamic> projectJson;

  Map<String, dynamic> toJson() => {
    'id': id,
    'sequence': sequence,
    'savedAtMs': savedAtMs,
    'label': label,
    'projectJson': projectJson,
  };

  factory WorkbenchAutosaveRecord.fromJson(Map<String, dynamic> d) =>
      WorkbenchAutosaveRecord(
        id: d['id'] as String? ?? 'autosave-0',
        sequence: (d['sequence'] as num?)?.toInt() ?? 0,
        savedAtMs: (d['savedAtMs'] as num?)?.toInt() ?? 0,
        label: d['label'] as String? ?? WorkbenchSessionI18n.autosaveDefaultLabel(StudioUiLocale.zhHans),
        projectJson: d['projectJson'] is Map
            ? Map<String, dynamic>.from(d['projectJson'] as Map)
            : <String, dynamic>{},
      );
}

/// Host-injected Web-safe media collector (e.g. backed by ProjectSandboxMediaStore).
typedef MediaCollector = Future<MediaBinEntry> Function(
  MediaBinEntry entry, {
  required String projectRoot,
  bool Function()? isCancelled,
});

/// Returns `true` only when a [BackgroundTaskCancellationToken] reason
/// represents an explicit cancellation rather than export preemption
/// (`STOPPED`) or idle-throttle pause (`PAUSED_BY_THROTTLE`).
bool isTrueBackgroundTaskCancelReason(String? reason) =>
    reason == 'CANCELED' || reason == 'CANCELED_ALL';

/// Returns `true` when [jobId] is canceled, missing, or stale in
/// [session.backgroundScheduler], or the active draft / project generation
/// changed since [startDraftId] / [startGeneration].
bool isBackgroundJobCanceledOrStale(
  DesktopWorkbenchSession session,
  String? jobId, {
  required String? startDraftId,
  required int startGeneration,
}) {
  if (session.boundDraftId != startDraftId ||
      session.projectGeneration != startGeneration) {
    return true;
  }
  if (jobId == null) return false;
  final scheduler = session.backgroundScheduler;
  final job = scheduler.job(jobId);
  if (job == null) return true;
  if (job.status == BackgroundMediaJobStatus.canceled) return true;
  if (!scheduler.isJobCurrent(job)) return true;
  return false;
}

/// Prepared payload for two-phase [DesktopWorkbenchSession.collectExternalMedia].
final class PreparedExternalMediaCollection {
  const PreparedExternalMediaCollection({
    required this.draftId,
    required this.updates,
    required this.report,
  });

  final String? draftId;
  final Map<String, MediaBinEntry> updates;
  final ExternalMediaCollectionReport report;
}

/// Prepared payload for two-phase [DesktopWorkbenchSession.batchRelinkOfflineMedia].
final class PreparedBatchRelinkOfflineMedia {
  const PreparedBatchRelinkOfflineMedia({
    required this.draftId,
    required this.replacements,
    required this.report,
  });

  final String? draftId;
  final Map<String, MediaBinEntry> replacements;
  final BatchRelinkReport report;
}

/// Result of [DesktopWorkbenchSession.collectExternalMedia].
final class ExternalMediaCollectionReport {
  const ExternalMediaCollectionReport({
    required this.collectedIds,
    required this.offlineIds,
    required this.failedIds,
  });

  final List<String> collectedIds;
  final List<String> offlineIds;
  final List<String> failedIds;
}

/// Thrown by [WebMediaByteStoragePort] when browser storage quota is exceeded.
final class WebMediaStorageQuotaException implements Exception {
  const WebMediaStorageQuotaException([
    this.message = WorkbenchSessionI18n.defaultStorageQuotaMessageZh,
  ]);

  final String message;

  @override
  String toString() => 'WebMediaStorageQuotaException($message)';
}

/// Result of restoring Web media/caption/font bytes on draft load.
final class WebMediaRestoreReport {
  const WebMediaRestoreReport({
    required this.restoredCount,
    required this.offlineIds,
    this.quotaExceeded = false,
    this.notice,
  });

  final int restoredCount;
  final List<String> offlineIds;
  final bool quotaExceeded;
  final String? notice;
}

/// Web-safe byte storage port (IndexedDB on Web; pure Dart interface in UI).
abstract interface class WebMediaByteStoragePort {
  Future<void> putAssetBytes({
    required String draftId,
    required String relativePath,
    required String contentHash,
    required Uint8List bytes,
  });

  Future<Uint8List?> getAssetBytes({
    required String draftId,
    required String relativePath,
    String? contentHash,
  });

  Future<void> deleteDraftAssets(String draftId);

  String createRuntimeBlobUrl(Uint8List bytes, {String? mimeType});
}

/// Host-injected read-only byte reader for Agent `timeline.audio.appendAsset`.
/// Returns `null` when original bytes are unavailable; never mutates media bin.
/// Pure-Dart SHA-256 hex digest helper for real original audio bytes.
String agentAudioBytesSha256Hex(Uint8List bytes) => exchange.sha256Hex(bytes);
dynamic agentJsonDecode(String source) => jsonDecode(source);
String agentJsonEncode(Object? value) => jsonEncode(value);
String agentLatin1Decode(List<int> bytes) => latin1.decode(bytes, allowInvalid: true);

typedef AgentOriginalMediaByteReader = Future<Uint8List?> Function({
  required String draftId,
  required String mediaBinId,
  required String sourceHash,
  required String uri,
});

/// Result of loading persisted autosave recovery records for a draft.
final class AutosaveRecoveryLoadResult {
  const AutosaveRecoveryLoadResult({
    required this.records,
    this.unavailable = false,
    this.unavailableReason,
  });

  final List<WorkbenchAutosaveRecord> records;
  final bool unavailable;
  final String? unavailableReason;
}

/// Web-safe persistence port for per-draft autosave recovery records (last 20).
abstract interface class AutosaveRecoveryStorePort {
  Future<void> saveRecords({
    required String draftId,
    String? projectRoot,
    required List<WorkbenchAutosaveRecord> records,
  });

  Future<AutosaveRecoveryLoadResult> loadRecords({
    required String draftId,
    String? projectRoot,
  });
}

final class DesktopWorkbenchSession extends ChangeNotifier {
  StudioUiLocale _activeLocale = StudioUiLocale.zhHans;
  StudioUiLocale get activeLocale => _activeLocale;

  void setActiveLocale(StudioUiLocale locale) {
    if (_activeLocale == locale) return;
    _activeLocale = locale;
    notifyListeners();
  }

  static const int defaultMaxHistoryEntries = 100;

  DesktopWorkbenchSession({
    int Function()? playbackMonotonicClockUs,
    StudioOsClipboardAdapter? osClipboardAdapter,
    this.maxHistoryEntries = defaultMaxHistoryEntries,
  }) : osClipboardAdapter =
           osClipboardAdapter ?? const FlutterOsClipboardAdapter(),
       playbackClock = WorkbenchPlaybackClock(
         monotonicNowUs: playbackMonotonicClockUs,
       ) {
    if (maxHistoryEntries < 1) {
      throw ArgumentError.value(
        maxHistoryEntries,
        'maxHistoryEntries',
        'must be at least 1',
      );
    }
    _clips = [
      const WorkbenchClip(
        id: 'clip-v1',
        trackId: 'V1',
        label: 'A-roll',
        startUs: 0,
        durationUs: 4000000,
      ),
      const WorkbenchClip(
        id: 'clip-v2',
        trackId: 'V1',
        label: 'B-roll',
        startUs: 5000000,
        durationUs: 3000000,
      ),
      const WorkbenchClip(
        id: 'clip-a1',
        trackId: 'A1',
        label: 'VO',
        startUs: 0,
        durationUs: 8000000,
      ),
    ];
    _tracks = const [WorkbenchTrack(id: 'V1'), WorkbenchTrack(id: 'A1')];
    refreshPlaybackBudget(notify: false);
    // S1 compose / export freeze sample the workbench timeline (nleDocument),
    // not a separate StudioWorkspace.current / openDemo project.
    professional.workbenchProgramDocument = () => professional.nleDocument;
    professional.liveProgramDocument = () => professional.nleDocument;
  }

  Map<String, dynamic> _professional = {};

  /// Counts full-document JSON round trips of the professional map.
  /// Used to prove in-session slider ticks skip those copies.
  int debugProfessionalJsonRoundTrips = 0;

  Map<String, dynamic> get professionalData {
    debugProfessionalJsonRoundTrips++;
    return jsonDecode(jsonEncode(_professional)) as Map<String, dynamic>;
  }

  /// Live professional map for an active panel preview.
  /// The panel baseline is a deep copy taken by [_snap], so replacing nested
  /// child maps here does not alias [cancelPanelSession]'s restore source.
  Map<String, dynamic> get professionalPanelPreview => _professional;
  /// Group B keyframe rows: non-undo view switch (default collapsed).
  bool keyframesExpanded = false;

  /// Group B explicit auto-close move: session-only, never persisted, default OFF.
  bool _autoCloseMoveEnabled = false;
  bool get autoCloseMoveEnabled => _autoCloseMoveEnabled;

  /// Toolbar toggle. Not an edit: no undo entry is pushed.
  void setAutoCloseMoveEnabled(bool value) {
    if (_autoCloseMoveEnabled == value) return;
    _autoCloseMoveEnabled = value;
    notifyListeners();
  }

  void setKeyframesExpanded(bool value) {
    if (keyframesExpanded == value) return;
    keyframesExpanded = value;
    notifyListeners();
  }

  void toggleKeyframesExpanded() => setKeyframesExpanded(!keyframesExpanded);

  late final professional = ProfessionalWorkbenchController(this);
  /// Pure-Dart Web-safe playback clock (PEC Slice L1 / G54).
  final WorkbenchPlaybackClock playbackClock;
  bool _advancingPlayheadFromClock = false;
  int? _lastClockDeliveryFrameIndex;

  /// True only while [tickPlaybackClock] is notifying listeners of a
  /// clock-driven playhead advance (so the monitor does not issue audio seeks).
  bool get isAdvancingPlayheadFromClock => _advancingPlayheadFromClock;

  /// Active playback clock source (`audioPresentedSample` vs `monotonicFallback`).
  PlaybackClockSource get playbackClockSource => playbackClock.source;

  /// Honest status label (`无节目声音时钟` when in monotonic fallback, null when
  /// driven by native-confirmed Pulse `presentedSample`).
  String? get playbackClockStatusLabel => playbackClock.statusLabel;
  /// Slice A honest entry / read-only nested surface (not persistable edit).
  final closedItems = ClosedItemsEntryController();
  /// Stores an in-session professional preview without a full JSON round trip.
  /// Outside a panel session this falls back to [commitProfessional].
  void commitProfessionalPanelPreview(
    Map<String, dynamic> next, {
    String? message,
  }) {
    if (_panelSession == null) {
      commitProfessional(next, message: message);
      return;
    }
    _pushUndo();
    _professional = next;
    editMessage = message;
    notifyListeners();
  }

  bool _clipsContentEqual(List<WorkbenchClip> a, List<WorkbenchClip> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.trackId != y.trackId ||
          x.label != y.label ||
          x.startUs != y.startUs ||
          x.durationUs != y.durationUs ||
          x.sourceInUs != y.sourceInUs ||
          x.assetId != y.assetId ||
          x.rate != y.rate ||
          x.gainDb != y.gainDb ||
          x.muted != y.muted) {
        return false;
      }
    }
    return true;
  }

  bool _tracksContentEqual(List<WorkbenchTrack> a, List<WorkbenchTrack> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i];
      final y = b[i];
      if (x.id != y.id ||
          x.locked != y.locked ||
          x.solo != y.solo ||
          x.visible != y.visible ||
          x.gainDb != y.gainDb ||
          x.muted != y.muted ||
          x.syncLock != y.syncLock) {
        return false;
      }
    }
    return true;
  }

  bool _intListEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void commitProfessional(
    Map<String, dynamic> next, {
    List<WorkbenchClip>? clips,
    List<WorkbenchTrack>? tracks,
    List<int>? markers,
    String? message,
    Map<String, dynamic>? baselineNleDocument,
  }) {
    debugProfessionalJsonRoundTrips++;
    final copy = _deepCopyJsonMap(next);
    final profChanged = !_jsonValueEquals(copy, _professional);
    final clipsChanged = clips != null && !_clipsContentEqual(clips, _clips);
    final tracksChanged = tracks != null && !_tracksContentEqual(tracks, _tracks);
    final markersChanged =
        markers != null && !_intListEqual(markers, this.markers);
    if (!profChanged && !clipsChanged && !tracksChanged && !markersChanged) {
      if (message != null && message != editMessage) {
        editMessage = message;
        notifyListeners();
      }
      return;
    }
    final prevTracks = List<WorkbenchTrack>.of(_tracks);
    final prevProf = _deepCopyJsonMap(_professional);
    _pushUndo();
    _professional = copy;
    if (clips != null) _clips = List.of(clips);
    if (tracks != null) _tracks = List.of(tracks);
    if (markers != null) this.markers = List.of(markers);
    if (preRenderSegments.isNotEmpty) {
      syncPreRenderSegmentsFromTimeline(notify: false);
    }
    _pendingRetimeTransitionRemoval = null;
    _editVersion++;
    editMessage = message;
    if (_panelSession == null) {
      _notifyDomainsForCommitDiff(
        oldTracks: prevTracks,
        newTracks: _tracks,
        oldProfessional: prevProf,
        newProfessional: _professional,
        clipsChanged: clipsChanged,
        baselineNleDocument: baselineNleDocument,
      );
    }
    notifyListeners();
  }

  Map<String, dynamic> _normalizeVisualProfessional(
    Map<String, dynamic> source,
  ) {
    final copy = _deepCopyJsonMap(source)
      ..remove('captions')
      ..remove('captionStyle')
      ..remove('mixer')
      ..remove('audioMixer')
      ..remove('gainDb')
      ..remove('lastNleOp');
    final nleDoc = copy['nleDocument'];
    if (nleDoc is Map) {
      nleDoc.remove('revision');
      final seqs = nleDoc['sequences'];
      if (seqs is List) {
        for (final seq in seqs) {
          if (seq is Map) {
            seq.remove('version');
            final tracks = seq['tracks'];
            if (tracks is List) {
              for (final track in tracks) {
                if (track is Map) {
                  track.remove('syncLock');
                }
              }
            }
          }
        }
      }
    }
    return copy;
  }

  void _notifyDomainsForCommitDiff({
    required List<WorkbenchTrack> oldTracks,
    required List<WorkbenchTrack> newTracks,
    required Map<String, dynamic> oldProfessional,
    required Map<String, dynamic> newProfessional,
    required bool clipsChanged,
    Map<String, dynamic>? baselineNleDocument,
  }) {
    final oldById = {for (final t in oldTracks) t.id: t};
    final newById = {for (final t in newTracks) t.id: t};
    final allTrackIds = {...oldById.keys, ...newById.keys};
    final emitted = <ChangeDomain>{};

    for (final id in allTrackIds) {
      final o = oldById[id];
      final n = newById[id];
      final muteSoloChanged =
          o == null || n == null || o.muted != n.muted || o.solo != n.solo;
      final gainChanged = o != null && n != null && o.gainDb != n.gainDb;
      final ref = n ?? o!;
      if (muteSoloChanged) {
        final kind = _trackKindFor(ref);
        if (kind == 'video') {
          emitted.add(ChangeDomain.videoTrackMuteSolo);
        } else if (kind == 'caption') {
          emitted.add(ChangeDomain.captionTrackMuteSolo);
        } else {
          emitted.add(ChangeDomain.audioTrackMuteSolo);
        }
      } else if (gainChanged) {
        emitted.add(ChangeDomain.audioGain);
      }
    }

    final captionChanged =
        !_jsonValueEquals(oldProfessional['captions'], newProfessional['captions']) ||
        !_jsonValueEquals(oldProfessional['captionStyle'], newProfessional['captionStyle']);
    if (captionChanged) {
      emitted.add(ChangeDomain.captionTextOrStyle);
    }

    final oldBaseline = _deepCopyJsonMap(oldProfessional);
    if (oldBaseline['nleDocument'] == null &&
        newProfessional['nleDocument'] is Map &&
        baselineNleDocument != null) {
      final baseDoc = _deepCopyJsonMap(baselineNleDocument);
      oldBaseline['nleDocument'] = baseDoc;
      final seqs = baseDoc['sequences'];
      final rootId = baseDoc['rootSequenceId'];
      if (seqs is List) {
        final rootSeq = seqs
            .whereType<Map>()
            .where((s) => s['id'] == rootId)
            .firstOrNull;
        if (rootSeq != null && rootSeq['tracks'] is List) {
          oldBaseline['trackKinds'] = <String, dynamic>{
            for (final track in rootSeq['tracks'] as List)
              if (track is Map && track['id'] is String)
                track['id'] as String: track['kind'],
          };
        }
      }
    }
    final oldVisual = _normalizeVisualProfessional(oldBaseline);
    final newVisual = _normalizeVisualProfessional(newProfessional);
    if (!_jsonValueEquals(oldVisual, newVisual)) {
      emitted.add(ChangeDomain.videoEffect);
    }
    if (!_jsonValueEquals(oldProfessional['gainDb'], newProfessional['gainDb'])) {
      emitted.add(ChangeDomain.audioGain);
    }
    if (clipsChanged && emitted.isEmpty) {
      emitted.add(ChangeDomain.clipRange);
    }

    for (final domain in emitted) {
      notifyProjectChanged(domain: domain, reason: 'commit_professional');
    }
  }

  void professionalStatus(String message) {
    editMessage = message;
    notifyListeners();
  }

  /// Notify listeners after closed-items UI state changes.
  void bumpClosedItems() => notifyListeners();

  final int maxHistoryEntries;
  final _undo = <_Snapshot>[];
  final _redo = <_Snapshot>[];
  int _undoPushSeq = 0;
  bool _disposed = false;
  bool get isDisposed => _disposed;
  _PanelSessionState? _panelSession;

  // Session-only undo coalescing for continuous caption text-field input.
  // Never persisted and never part of the project JSON.
  Object? _undoCoalesceOwner;
  Object? _activeCoalesceWriteOwner;
  bool _undoCoalescePushed = false;
  bool _undoCoalesceInPanelSession = false;
  String? _undoCoalesceBaseFingerprint;
  _Snapshot? _undoCoalescePushedEntry;
  _Snapshot? _undoCoalesceEvictedEntry;
  List<_Snapshot>? _undoCoalesceSavedRedo;

  /// Target undo/redo stacks of the active coalescing group, or null when the
  /// panel-session context changed since the group began.
  (List<_Snapshot>, List<_Snapshot>)? _undoCoalesceTargetStacks() {
    final active = _panelSession;
    if (_undoCoalesceInPanelSession) {
      if (active == null) return null;
      return (active.localUndo, active.localRedo);
    }
    if (active != null) return null;
    return (_undo, _redo);
  }

  /// Opens an undo coalescing group owned by [owner] (e.g. a caption text
  /// field gaining focus). Idempotent for the same owner.
  void beginUndoCoalesce(Object owner) {
    final current = _undoCoalesceOwner;
    if (current != null) {
      if (identical(current, owner)) return;
      endUndoCoalesce(current, notify: true);
    }
    _undoCoalesceOwner = owner;
    _undoCoalescePushed = false;
    _undoCoalesceInPanelSession = _panelSession != null;
    _undoCoalesceBaseFingerprint = _panelEditFingerprint();
    _undoCoalescePushedEntry = null;
    _undoCoalesceEvictedEntry = null;
    _undoCoalesceSavedRedo = null;
  }

  /// Runs [action] as a write attributed to [owner]. Only writes made inside
  /// this scope are merged into [owner]'s coalescing group.
  void runInUndoCoalesce(Object owner, void Function() action) {
    if (!identical(_undoCoalesceOwner, owner)) {
      beginUndoCoalesce(owner);
    }
    final prev = _activeCoalesceWriteOwner;
    _activeCoalesceWriteOwner = owner;
    try {
      action();
    } finally {
      _activeCoalesceWriteOwner = prev;
    }
  }

  /// Closes [owner]'s coalescing group. If the group pushed exactly one undo
  /// entry that is still on top and the project content is unchanged since the
  /// group began, that empty entry is removed and the redo stack restored.
  void endUndoCoalesce(
    Object owner, {
    bool deferNotify = false,
    bool notify = true,
  }) {
    if (!identical(_undoCoalesceOwner, owner)) return;
    var stackChanged = false;
    final stacks = _undoCoalesceTargetStacks();
    if (stacks != null && _undoCoalescePushed) {
      final (targetUndo, targetRedo) = stacks;
      if (targetUndo.isNotEmpty &&
          identical(targetUndo.last, _undoCoalescePushedEntry) &&
          _panelEditFingerprint() == _undoCoalesceBaseFingerprint) {
        targetUndo.removeLast();
        final evicted = _undoCoalesceEvictedEntry;
        if (evicted != null) {
          targetUndo.insert(0, evicted);
        }
        final savedRedo = _undoCoalesceSavedRedo;
        if (savedRedo != null) {
          targetRedo
            ..clear()
            ..addAll(savedRedo);
        }
        stackChanged = true;
      }
    }
    _undoCoalesceOwner = null;
    _undoCoalescePushed = false;
    _undoCoalesceInPanelSession = false;
    _undoCoalesceBaseFingerprint = null;
    _undoCoalescePushedEntry = null;
    _undoCoalesceEvictedEntry = null;
    _undoCoalesceSavedRedo = null;
    if (stackChanged && notify && !_disposed) {
      if (deferNotify) {
        scheduleMicrotask(() {
          if (!_disposed) notifyListeners();
        });
      } else {
        notifyListeners();
      }
    }
  }

  /// Deterministic boundary: silently close any active coalescing group.
  void _closeUndoCoalesceAtBoundary() {
    final owner = _undoCoalesceOwner;
    if (owner != null) {
      endUndoCoalesce(owner, notify: false);
    }
  }

  final Map<Object, bool Function()> _timelineGestureProbes =
      <Object, bool Function()>{};

  void registerTimelineGestureProbe(Object owner, bool Function() probe) {
    _timelineGestureProbes[owner] = probe;
  }

  void unregisterTimelineGestureProbe(Object owner) {
    _timelineGestureProbes.remove(owner);
  }

  bool get isTimelineGestureActive =>
      _timelineGestureProbes.values.any((probe) => probe());

  @override
  void dispose() {
    _disposed = true;
    _timelineGestureProbes.clear();
    final activeScan = _activeOfflineScan;
    if (activeScan != null) {
      _cancelOfflineScanRecord(activeScan);
    }
    final activeRestore = _activeWebMediaRestore;
    if (activeRestore != null) {
      _cancelWebMediaRestoreRecord(activeRestore);
    }
    super.dispose();
  }

  void _appendHistoryEntry(List<_Snapshot> stack, _Snapshot snap) {
    stack.add(snap);
    if (stack.length > maxHistoryEntries) {
      stack.removeRange(0, stack.length - maxHistoryEntries);
    }
  }

  void _pushGlobalUndoEntry(_Snapshot snap) {
    _appendHistoryEntry(_undo, snap);
    _undoPushSeq++;
  }

  void _pushPanelLocalUndoEntry(_PanelSessionState active, _Snapshot snap) {
    _appendHistoryEntry(active.localUndo, snap);
    active.localUndoPushSeq++;
  }
  int _editVersion = 0;
  int get editVersion => _editVersion;

  PendingRetimeTransitionRemoval? _pendingRetimeTransitionRemoval;
  PendingRetimeTransitionRemoval? get pendingRetimeTransitionRemoval =>
      _pendingRetimeTransitionRemoval;

  void setPendingRetimeTransitionRemoval(
    PendingRetimeTransitionRemoval? value, {
    bool notify = false,
  }) {
    _pendingRetimeTransitionRemoval = value;
    if (notify) notifyListeners();
  }

  void clearPendingRetimeTransitionRemoval({bool notify = false}) {
    if (_pendingRetimeTransitionRemoval == null) return;
    _pendingRetimeTransitionRemoval = null;
    if (notify) notifyListeners();
  }

  bool _storedNleHasAnyTransition() {
    final nle = _professional['nleDocument'];
    if (nle is! Map) return false;
    final transitions = nle['transitions'];
    if (transitions is List && transitions.isNotEmpty) return true;
    final effects = nle['effects'];
    if (effects is List) {
      for (final e in effects) {
        if (e is Map && doc.allEffectTransitionTypes.contains(e['type'])) {
          return true;
        }
      }
    }
    return false;
  }

  /// Explicitly removes the recorded conflicting transitions and applies the
  /// pending constant-rate stretch or speed-curve edit in a single undo step.
  InspectorEditOutcome applyPendingRetimeRemovingConflictingTransitions() =>
      professional.applyPendingRetimeRemovingConflictingTransitions();
  int _cachedPanelHasChangesVersion = -1;
  bool _cachedPanelHasChanges = false;
  int _transactionDepth = 0;
  bool get hasActiveEditTransaction => _transactionDepth > 0;

  void attachNestedEditContextToLastUndo(NestedEditorEditContext context) {
    if (_undo.isEmpty) return;
    _undo[_undo.length - 1] = _undo.last.copyWith(nestedEditContext: context);
  }
  late List<WorkbenchClip> _clips;
  late List<WorkbenchTrack> _tracks;
  List<AppliedPrefab> _appliedPrefabs = const [];
  int _prefabSeq = 0;
  String? boundDraftId;
  bool _skipNextSyncRestoreCancel = false;

  /// Group A #4: bumped whenever the project content identity changes in a way
  /// that invalidates an in-flight offline scan (draft switch, non-undoable
  /// restore, undo/redo snapshot restore).
  int _offlineScanEpoch = 0;

  /// Monotonic per-session sequence for offline scan fingerprints.
  int _offlineScanSequence = 0;
  _ActiveOfflineScan? _activeOfflineScan;

  /// Group A #4: bumped whenever the project content identity changes in a way
  /// that invalidates an in-flight Web media byte restore (draft switch,
  /// successful project JSON restore including undoable autosave snapshot
  /// restore, undo/redo snapshot restore).
  int _webMediaRestoreEpoch = 0;

  /// Monotonic per-session sequence for Web media restore fingerprints.
  int _webMediaRestoreSequence = 0;
  _ActiveWebMediaRestore? _activeWebMediaRestore;

  static const WebMediaRestoreReport _emptyWebMediaRestoreReport =
      WebMediaRestoreReport(
        restoredCount: 0,
        offlineIds: <String>[],
        quotaExceeded: false,
        notice: null,
      );

  /// Monotonically increasing project/session generation counter (R4 §3.4.2 #6 & §7 #3-6).
  int get projectGeneration => backgroundScheduler.currentGeneration;

  void _cancelOldProjectTasksAndAdvanceGeneration(String? nextProjectId) {
    backgroundScheduler.advanceProjectGeneration(
      projectId: nextProjectId,
      cancelPrevious: true,
    );
    for (final reconciler in List.of(_backgroundSchedulerReconcilers)) {
      reconciler();
    }
    preRenderSegments = const [];
    staleExportJobIds.clear();
    proxyBusy = false;
    prerenderBusy = false;
  }
  final List<WorkbenchAutosaveRecord> _autosaveRecords = [];
  int _autosaveSeq = 0;

  /// Real autosave snapshots recorded for the current project (empty until saved).
  List<WorkbenchAutosaveRecord> get autosaveRecords =>
      List.unmodifiable(_autosaveRecords);

  /// Records a real autosave snapshot for the current project without touching Undo/Redo.
  WorkbenchAutosaveRecord recordAutosaveSnapshot({
    String? label,
    Map<String, dynamic>? projectJson,
    int? savedAtMs,
  }) {
    final seq = ++_autosaveSeq;
    final ts = savedAtMs ?? DateTime.now().toUtc().millisecondsSinceEpoch;
    final snapshot = jsonDecode(
      jsonEncode(projectJson ?? toProjectJson()),
    ) as Map<String, dynamic>;
    final record = WorkbenchAutosaveRecord(
      id: 'autosave-$seq',
      sequence: seq,
      savedAtMs: ts,
      label: label ?? WorkbenchSessionI18n.autosaveIndexedLabel(_activeLocale, seq),
      projectJson: snapshot,
    );
    _autosaveRecords.add(record);
    if (_autosaveRecords.length > 20) {
      _autosaveRecords.removeAt(0);
    }
    return record;
  }

  bool _autosaveRecoveryUnavailable = false;
  String? _autosaveRecoveryUnavailableReason;
  bool get autosaveRecoveryUnavailable => _autosaveRecoveryUnavailable;
  String? get autosaveRecoveryUnavailableReason => _autosaveRecoveryUnavailableReason;

  /// Restores persisted per-draft recovery records without touching Undo/Redo.
  void restoreAutosaveRecords(
    List<WorkbenchAutosaveRecord> records, {
    bool unavailable = false,
    String? unavailableReason,
  }) {
    _autosaveRecords.clear();
    _autosaveRecoveryUnavailable = unavailable;
    _autosaveRecoveryUnavailableReason = unavailableReason;
    final trimmed = records.length > 20
        ? records.sublist(records.length - 20)
        : records;
    _autosaveRecords.addAll(trimmed);
    var maxSeq = 0;
    for (final r in _autosaveRecords) {
      if (r.sequence > maxSeq) maxSeq = r.sequence;
    }
    _autosaveSeq = maxSeq;
  }

  void clearAutosaveRecords() {
    _autosaveRecords.clear();
    _autosaveSeq = 0;
    _autosaveRecoveryUnavailable = false;
    _autosaveRecoveryUnavailableReason = null;
  }
  String? mountedTemplateId;
  String? mountedTemplateLabel;

  List<MediaBinEntry> _media = const [];
  List<MediaBinEntry> get media => List.unmodifiable(_media);

  /// EditingBay-compatible left-rail search query (UI chrome; not project JSON).
  /// Desktop commercial shell mounts [Key('workbench-rail-search')] against this.
  String railQuery = '';
  void setRailQuery(String value) {
    if (railQuery == value) return;
    railQuery = value;
    notifyListeners();
  }

  bool _railMatches(String haystack) {
    final q = railQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return haystack.toLowerCase().contains(q);
  }

  /// Media entries matching [railQuery] (name, assetId, tags).
  Iterable<MediaBinEntry> get railMatchingMedia {
    final q = railQuery.trim();
    if (q.isEmpty) return const Iterable<MediaBinEntry>.empty();
    return _media.where(
      (e) =>
          _railMatches(e.name) ||
          _railMatches(e.source.assetId) ||
          e.tags.any(_railMatches),
    );
  }

  /// Timeline clips matching [railQuery] (label / assetId) — EditingBay parity.
  Iterable<WorkbenchClip> get railMatchingClips {
    final q = railQuery.trim();
    if (q.isEmpty) return const Iterable<WorkbenchClip>.empty();
    return _clips.where(
      (c) =>
          _railMatches(c.label) ||
          (c.assetId != null && _railMatches(c.assetId!)),
    );
  }

  ProxyMode proxyMode = ProxyMode.original;
  bool preferProxyForEdit = true;
  final ProxyPlaybackSwitchController proxyPlaybackSwitch =
      ProxyPlaybackSwitchController(preferProxyForEdit: true);
  ProxyTranscoderPort proxyTranscoder = const UnavailableProxyTranscoder();
  PreRenderExecutorPort preRenderExecutor =
      const UnavailablePreRenderExecutor();
  HighResProxyPlan? lastHighResProxyPlan;
  String? highResProxyPath;
  bool highResProxyReady = false;
  bool proxyBusy = false;
  bool prerenderBusy = false;
  int _proxyRunToken = 0;
  int _prerenderRunToken = 0;
  X56LocalizedText? _proxyPrerenderNoteLocalized;
  String? _proxyPrerenderNoteRaw;
  String? get proxyPrerenderNote => _proxyPrerenderNoteLocalized != null
      ? _proxyPrerenderNoteLocalized!(_activeLocale)
      : _proxyPrerenderNoteRaw;
  set proxyPrerenderNote(String? value) {
    _proxyPrerenderNoteLocalized = null;
    _proxyPrerenderNoteRaw = value;
  }
  void _setProxyPrerenderNote(X56LocalizedText fn) {
    _proxyPrerenderNoteLocalized = fn;
    _proxyPrerenderNoteRaw = null;
  }
  String? localizedProxyPrerenderNote(StudioUiLocale locale) =>
      _proxyPrerenderNoteLocalized != null
      ? _proxyPrerenderNoteLocalized!(locale)
      : _proxyPrerenderNoteRaw;
  List<TimelinePreRenderSegment> preRenderSegments = const [];
  int preRenderValidCount = 0;
  int preRenderStaleCount = 0;
  String? demoProxySourcePath;
  String? demoPreRenderSourcePath;
  String demoProxyOutputDir = '';
  String demoPreRenderOutputDir = '';
  /// Source geometry for [generateDemoHighResProxy]. Defaults match the
  /// historical demo-4K placeholder. Callers set these to the real source
  /// size when known; this library stays free of dart:io probing.
  int demoProxySourceWidth = 3840;
  int demoProxySourceHeight = 2160;

  /// Optional host probe for the real source size. This library stays free of
  /// dart:io. When null, the placeholder 3840×2160 remains.
  Future<({int width, int height})?> Function(String path)?
  demoProxyDimensionProbe;
  // Background task scheduler & B2 invalidation / real-signal state (Web-safe).
  final BackgroundMediaJobScheduler backgroundScheduler =
      BackgroundMediaJobScheduler();
  bool backgroundSchedulerSimPlaying = false;
  DateTime Function() backgroundSchedulerClock = DateTime.now;
  DateTime? _backgroundSchedulerLastActivityAt;
  X56LocalizedText? _backgroundSchedulerNoteLocalized;
  String? _backgroundSchedulerNoteRaw;
  String? get backgroundSchedulerNote =>
      _backgroundSchedulerNoteLocalized != null
      ? _backgroundSchedulerNoteLocalized!(_activeLocale)
      : _backgroundSchedulerNoteRaw;
  set backgroundSchedulerNote(String? value) {
    _backgroundSchedulerNoteLocalized = null;
    _backgroundSchedulerNoteRaw = value;
  }
  void _setBackgroundSchedulerNote(X56LocalizedText fn) {
    _backgroundSchedulerNoteLocalized = fn;
    _backgroundSchedulerNoteRaw = null;
  }
  String? localizedBackgroundSchedulerNote(StudioUiLocale locale) =>
      _backgroundSchedulerNoteLocalized != null
      ? _backgroundSchedulerNoteLocalized!(locale)
      : _backgroundSchedulerNoteRaw;
  int backgroundSchedulerPendingCount = 0;
  int backgroundSchedulerRunningCount = 0;
  bool backgroundSchedulerSeeded = false;

  /// B4: reconcilers invoked after the session drives
  /// [backgroundScheduler.applySignals] directly (playback pause / idle resume),
  /// so coordinator-launched runners yield during playback and relaunch on idle.
  final List<void Function()> _backgroundSchedulerReconcilers = [];

  void addBackgroundSchedulerReconciler(void Function() reconciler) {
    _backgroundSchedulerReconcilers.add(reconciler);
  }

  void removeBackgroundSchedulerReconciler(void Function() reconciler) {
    _backgroundSchedulerReconcilers.remove(reconciler);
  }

  /// B4: listeners invoked after [undo] / [redo] restores a prior timeline
  /// state, so background-task caches can be reused by fingerprint.
  final List<void Function()> _historyRestoreListeners = [];

  void addHistoryRestoreListener(void Function() listener) {
    _historyRestoreListeners.add(listener);
  }

  void removeHistoryRestoreListener(void Function() listener) {
    _historyRestoreListeners.remove(listener);
  }

  void _notifyHistoryRestored() {
    for (final listener in List.of(_historyRestoreListeners)) {
      listener();
    }
  }

  /// Deterministic fingerprint of the current timeline content that affects
  /// rendered background artifacts (clips, prefabs, keyframes, preview
  /// strength). Independent of playhead, selection and panel state.
  String _keyframeValuesFingerprint() {
    final sorted = keyframes.toList()
      ..sort((a, b) {
        final byCh = a.channel.name.compareTo(b.channel.name);
        if (byCh != 0) return byCh;
        final byTime = a.timeSeconds.compareTo(b.timeSeconds);
        if (byTime != 0) return byTime;
        return a.interpolation.name.compareTo(b.interpolation.name);
      });
    return [
      for (final k in sorted)
        '${k.channel.name}@${k.timeSeconds.toStringAsFixed(6)}=${k.value.toStringAsFixed(6)}:${k.interpolation.name}',
    ].join(',');
  }

  String _trackKindFor(WorkbenchTrack t) {
    final id = t.id.toLowerCase();
    if (id.startsWith('v') || id.contains('video')) return 'video';
    if (id.startsWith('c') || id.contains('caption') || id.contains('sub')) {
      return 'caption';
    }
    return 'audio';
  }

  Map<String, dynamic> _visualProfessionalPayload() {
    final out = <String, dynamic>{};
    for (final e in _professional.entries) {
      if (e.key == 'captions' ||
          e.key == 'captionStyle' ||
          e.key == 'mixer' ||
          e.key == 'audioMixer') {
        continue;
      }
      out[e.key] = e.value;
    }
    return out;
  }

  String videoPreRenderFingerprint() {
    final sources = [
      for (final e in _media)
        '${e.id}:${e.source.sourceHash}',
    ]..sort();
    final videoTracks = [
      for (final t in _tracks)
        if (_trackKindFor(t) == 'video')
          '${t.id}:m=${t.muted}:s=${t.solo}:v=${t.visible}',
    ]..sort();
    final parts = <String>[
      'sources:${sources.join(',')}',
      for (final c in _clips)
        [
          c.id,
          c.trackId,
          c.assetId,
          c.startUs,
          c.endUs,
          c.rate,
          c.sourceInUs,
        ].join('|'),
      'videoTracks:${videoTracks.join(',')}',
      'prefabs:${([for (final p in _appliedPrefabs) '${p.assetId}@${p.clipId}']..sort()).join(',')}',
      'keyframes:${_keyframeValuesFingerprint()}',
      'visualPro:${jsonEncode(_visualProfessionalPayload())}',
      'lut:${jsonEncode(_extractSequenceFileLutFingerprint())}',
      'previewStrength:$previewStrength',
    ];
    return parts.join(';');
  }

  String captionOverlayFingerprint() {
    final capTracks = [
      for (final t in _tracks)
        if (_trackKindFor(t) == 'caption')
          '${t.id}:m=${t.muted}:s=${t.solo}:v=${t.visible}',
    ]..sort();
    final sidecars = [
      for (final c in _captionSidecars) '${c.id}:${c.hash}:${c.uri}',
    ]..sort();
    final fonts = [
      for (final e in _fontRefUris.entries) '${e.key}=${e.value}',
    ]..sort();
    return [
      'capTracks:${capTracks.join(',')}',
      'captions:${jsonEncode(_professional['captions'])}',
      'captionStyle:${jsonEncode(_professional['captionStyle'])}',
      'sidecars:${sidecars.join(',')}',
      'fonts:${fonts.join(',')}',
    ].join(';');
  }

  String audioAndExportFingerprint() {
    final allTracks = [
      for (final t in _tracks)
        '${t.id}:m=${t.muted}:s=${t.solo}:g=${t.gainDb}',
    ]..sort();
    final clipAudio = [
      for (final c in _clips)
        '${c.id}:m=${c.muted}:g=${c.gainDb}',
    ];
    return [
      videoPreRenderFingerprint(),
      'allTracks:${allTracks.join(',')}',
      'clipAudio:${clipAudio.join(',')}',
    ].join(';');
  }

  String backgroundContentFingerprintForKind(
    BackgroundTaskKind? kind, {
    String? prerenderScope,
  }) {
    if (kind == BackgroundTaskKind.captionDelivery) {
      return captionOverlayFingerprint();
    }
    if (kind == BackgroundTaskKind.smartPreRender &&
        prerenderScope == 'videoOnly') {
      return videoPreRenderFingerprint();
    }
    if (kind == BackgroundTaskKind.highResProxy ||
        kind == BackgroundTaskKind.sourceProbe ||
        kind == BackgroundTaskKind.waveform) {
      final sources = [
        for (final e in _media) '${e.id}:${e.source.sourceHash}',
      ]..sort();
      return 'sources:${sources.join(',')}';
    }
    return audioAndExportFingerprint();
  }

  String backgroundContentFingerprint() => audioAndExportFingerprint();
  int projectRevision = 0;
  final Map<String, TimelinePreRenderSegment> _validPreRenderByFingerprint = {};
  final List<void Function(ProjectChangeInput change)>
      _projectChangeListeners = [];

  void addProjectChangeListener(
    void Function(ProjectChangeInput change) listener,
  ) {
    _projectChangeListeners.add(listener);
  }

  void removeProjectChangeListener(
    void Function(ProjectChangeInput change) listener,
  ) {
    _projectChangeListeners.remove(listener);
  }

  void recordUserActivity([DateTime? at]) {
    _backgroundSchedulerLastActivityAt = (at ?? backgroundSchedulerClock()).toUtc();
  }

  void notifyProjectChanged({
    required ChangeDomain domain,
    Set<String> affectedClipIds = const {},
    Set<String> affectedTrackIds = const {},
    int? affectedStartUs,
    int? affectedEndUs,
    String? reason,
  }) {
    projectRevision += 1;
    recordUserActivity();
    if (preRenderSegments.isNotEmpty &&
        InvalidationPolicy.doesDomainAffectKind(
          domain,
          BackgroundTaskKind.smartPreRender,
        )) {
      syncPreRenderSegmentsFromTimeline(notify: false);
    }
    // Group A #4: mark before listeners run, because the invalidation bridge
    // listener synchronously cancels lightweight sourceProbe closure jobs.
    if (domain == ChangeDomain.sourceMedia) {
      final scan = _activeOfflineScan;
      final scanJobId = scan?.jobId;
      if (scan != null &&
          _isOfflineScanContextValid(scan) &&
          scanJobId != null &&
          backgroundScheduler.job(scanJobId)?.status.isActive == true) {
        scan.invalidatedBySourceMedia = true;
      }
      final restore = _activeWebMediaRestore;
      final restoreJobId = restore?.jobId;
      if (restore != null &&
          _isWebMediaRestoreContextValid(restore) &&
          restoreJobId != null &&
          backgroundScheduler.job(restoreJobId)?.status.isActive == true) {
        restore.invalidatedBySourceMedia = true;
      }
    }
    final change = ProjectChangeInput(
      domain: domain,
      affectedClipIds: affectedClipIds,
      affectedTrackIds: affectedTrackIds,
      affectedStartUs: affectedStartUs,
      affectedEndUs: affectedEndUs,
      projectRevision: projectRevision,
      reason: reason,
    );
    for (final listener in List.of(_projectChangeListeners)) {
      listener(change);
    }
  }
  Map<String, MediaCacheSource> get mediaSources {
    final manager = ProxyMediaManager()..globalMode = proxyMode;
    final result = <String, MediaCacheSource>{};
    for (final entry in _media) {
      try {
        result[entry.id] = manager.playbackSource(entry);
      } on MediaCacheException {
        /* Requested proxy unavailable: no false real frame. */
      }
    }
    return result;
  }

  /// Media-bin original file URIs keyed by media-bin id. Unlike
  /// [mediaSources] this ignores proxyMode / proxyOverride, so program audio
  /// reads the same original file that product picture sampling uses.

  /// Runtime-only sandbox root injected by the host. Never written to draft JSON.
  String? projectRoot;

  /// Host-injected read-only original media byte reader for Agent audio append.
  AgentOriginalMediaByteReader? agentOriginalMediaByteReader;

  /// Set true while an uncommitted edit session / panel preview is active
  /// (e.g. U1/U2 WorkspaceEditSession preview). Debounced autosave never
  /// persists uncommitted preview state.
  bool hasUncommittedEditSession = false;

  /// Pure-Dart path resolver for portable relative-path serialization.
  ProjectAssetResolver assetResolver = const ProjectAssetResolver();

  /// Migration summary from the most recent [restoreProjectJson] call.
  ProjectAssetMigrationReport? lastMigrationReport;

  List<WorkbenchCaptionSidecar> _captionSidecars = const [];
  Map<String, String> _fontRefUris = const {};

  List<WorkbenchCaptionSidecar> get captionSidecars =>
      List.unmodifiable(_captionSidecars);

  Map<String, String> get fontRefUriById => Map.unmodifiable(_fontRefUris);

  void putCaptionSidecar(WorkbenchCaptionSidecar sidecar) {
    final existing = _captionSidecars
        .where((s) => s.id == sidecar.id)
        .firstOrNull;
    if (existing != null &&
        existing.uri == sidecar.uri &&
        existing.format == sidecar.format &&
        existing.hash == sidecar.hash) {
      return;
    }
    _pushUndo();
    _captionSidecars = [
      ..._captionSidecars.where((s) => s.id != sidecar.id),
      sidecar,
    ];
    _editVersion++;
    notifyProjectChanged(
      domain: ChangeDomain.captionTextOrStyle,
      reason: 'caption_sidecar_updated',
    );
    notifyListeners();
  }

  void putFontRefUri(String fontRef, String uri) {
    if (_fontRefUris[fontRef] == uri) return;
    _pushUndo();
    _fontRefUris = {..._fontRefUris, fontRef: uri};
    _editVersion++;
    notifyListeners();
  }

  /// Active offline detection (CapCut / 剪映 semantics): called immediately on
  /// draft open so missing media displays the inline offline banner & Relink.
  /// Active offline detection (CapCut / 剪映 semantics): called immediately on
  /// draft open so missing media displays the inline offline banner & Relink.
  ///
  /// Group A #4: registered in the background task center through
  /// professional.backgroundCoordinator.runScheduled. The returned future
  /// completes when the detection finishes, is canceled (cancellation
  /// completes normally) or fails (failure is rethrown).
  Future<void> detectOfflineMedia(
    Future<bool> Function(String uri) exists, {
    bool includeCaptionSidecars = true,
    bool userInitiated = false,
  }) {
    if (_disposed) return Future<void>.value();
    var effectiveIncludeCaptions = includeCaptionSidecars;
    final existing = _activeOfflineScan;
    if (existing != null) {
      final existingJobId = existing.jobId;
      final ended =
          existing.wroteBack ||
          (existingJobId != null &&
              backgroundScheduler.job(existingJobId)?.status.isActive != true);
      if (!ended) {
        final sameContext =
            existing.draftId == boundDraftId &&
            existing.generation == projectGeneration &&
            existing.projectRoot == projectRoot &&
            existing.epoch == _offlineScanEpoch &&
            !_disposed;
        if (sameContext && existing.exists == exists) {
          if (existing.includeCaptionSidecars || !includeCaptionSidecars) {
            return existing.future;
          }
          // Media-only scan running, full scan requested: upgrade.
          _cancelOfflineScanRecord(existing);
          effectiveIncludeCaptions = true;
        } else {
          _cancelOfflineScanRecord(existing);
          if (sameContext && existing.includeCaptionSidecars) {
            // Never lose a caption scan that belonged to this project.
            effectiveIncludeCaptions = true;
          }
        }
      }
    }
    if (_media.isEmpty &&
        (!effectiveIncludeCaptions || _captionSidecars.isEmpty)) {
      return Future<void>.value();
    }
    final record = _ActiveOfflineScan(
      includeCaptionSidecars: effectiveIncludeCaptions,
      exists: exists,
      draftId: boundDraftId,
      generation: projectGeneration,
      projectRoot: projectRoot,
      epoch: _offlineScanEpoch,
    );
    _activeOfflineScan = record;
    final future = _runOfflineScanLoop(
      record,
      userInitiated: userInitiated,
    );
    record.future = future;
    return future;
  }

  bool _isOfflineScanContextValid(_ActiveOfflineScan record) =>
      !_disposed &&
      boundDraftId == record.draftId &&
      projectGeneration == record.generation &&
      projectRoot == record.projectRoot &&
      _offlineScanEpoch == record.epoch;

  /// Session-initiated cancellation: marks the record first so a resulting
  /// [ScheduledTaskCanceledException] never triggers an automatic restart.
  void _cancelOfflineScanRecord(_ActiveOfflineScan record) {
    record.canceledBySession = true;
    final jobId = record.jobId;
    if (jobId != null &&
        backgroundScheduler.job(jobId)?.status.isActive == true) {
      professional.backgroundCoordinator.cancel(jobId);
    }
  }

  Future<void> _runOfflineScanLoop(
    _ActiveOfflineScan record, {
    required bool userInitiated,
  }) async {
    var autoRestarts = 0;
    try {
      ensureBackgroundSchedulerReady();
      while (true) {
        final draft = record.draftId;
        try {
          await professional.backgroundCoordinator.runScheduled<void>(
            BackgroundMediaJobRequest(
              fingerprint:
                  'source-probe:offline-scan:${++_offlineScanSequence}',
              priority: MediaJobPriority.playheadDirtyPrerender,
              kind: BackgroundTaskKind.sourceProbe,
              estimatedBytes: 256 * 1024,
              writeLocks: const <String>{},
              projectId: (draft != null && draft.isNotEmpty) ? draft : null,
              generation: record.generation,
              userInitiated: userInitiated,
              createdAt: backgroundSchedulerClock().toUtc(),
              metadata: {
                'operation': 'offline_media_scan',
                'titleZh': record.includeCaptionSidecars
                    ? WorkbenchSessionI18n.offlineScanWithCaptionsTitleZh
                    : WorkbenchSessionI18n.offlineScanTitleZh,
                'trigger': userInitiated ? 'manual' : 'auto',
              },
            ),
            (context) => _executeOfflineScan(context, record),
            supportsCooperativePause: false,
            retryOnFailure: false,
            onJobEnqueued: (jobId) {
              // Also refreshes the id after a sourceMedia auto-restart.
              record.jobId = jobId;
            },
          );
          return;
        } on ScheduledTaskCanceledException {
          if (record.invalidatedBySourceMedia &&
              !record.canceledBySession &&
              _isOfflineScanContextValid(record) &&
              autoRestarts < 2) {
            record.invalidatedBySourceMedia = false;
            autoRestarts++;
            continue;
          }
          // Intentional cap (< 2) or user/session/project cancellation:
          // finish normally without writeback.
          return;
        }
      }
    } finally {
      if (identical(_activeOfflineScan, record)) {
        _activeOfflineScan = null;
      }
    }
  }

  Future<void> _executeOfflineScan(
    BackgroundTaskContext context,
    _ActiveOfflineScan record,
  ) async {
    final token = context.cancellationToken;
    bool stopped() => token.isCanceled || !_isOfflineScanContextValid(record);
    void abandonIfContextLost() {
      if (!token.isCanceled && !_isOfflineScanContextValid(record)) {
        _cancelOfflineScanRecord(record);
      }
    }

    if (record.wroteBack) return;
    if (stopped()) {
      abandonIfContextLost();
      return;
    }
    final mediaSnapshot = List<MediaBinEntry>.of(_media);
    final captionSnapshot = record.includeCaptionSidecars
        ? List<WorkbenchCaptionSidecar>.of(_captionSidecars)
        : const <WorkbenchCaptionSidecar>[];
    final total = mediaSnapshot.length + captionSnapshot.length;
    var done = 0;
    final mediaOffline = <int, bool>{};
    final captionOffline = <int, bool>{};
    const stage = 'offline_media_scan';

    Future<bool?> probe(String uri) async {
      if (stopped()) return null;
      bool online;
      try {
        online = await record.exists(uri);
      } catch (_) {
        if (stopped()) return null;
        rethrow;
      }
      if (stopped()) return null;
      return online;
    }

    for (var i = 0; i < mediaSnapshot.length; i++) {
      final online = await probe(mediaSnapshot[i].source.uri);
      if (online == null) {
        abandonIfContextLost();
        return;
      }
      mediaOffline[i] = !online;
      done++;
      if (total > 0) context.reportProgress(done / total, stage: stage);
    }
    for (var i = 0; i < captionSnapshot.length; i++) {
      final online = await probe(captionSnapshot[i].uri);
      if (online == null) {
        abandonIfContextLost();
        return;
      }
      captionOffline[i] = !online;
      done++;
      if (total > 0) context.reportProgress(done / total, stage: stage);
    }

    // Synchronous merge writeback: no await between the final check and here.
    if (record.wroteBack) return;
    if (stopped()) {
      abandonIfContextLost();
      return;
    }
    record.wroteBack = true;
    var changed = false;
    final mediaById = <String, int>{
      for (var i = 0; i < mediaSnapshot.length; i++) mediaSnapshot[i].id: i,
    };
    final nextMedia = <MediaBinEntry>[];
    for (final current in _media) {
      final index = mediaById[current.id];
      if (index != null) {
        final snap = mediaSnapshot[index];
        final detected = mediaOffline[index]!;
        if (current.source.uri == snap.source.uri &&
            current.source.sourceHash == snap.source.sourceHash &&
            current.offline == snap.offline &&
            current.offline != detected) {
          nextMedia.add(current.copyWith(offline: detected));
          changed = true;
          continue;
        }
      }
      nextMedia.add(current);
    }
    List<WorkbenchCaptionSidecar>? nextCaptions;
    if (record.includeCaptionSidecars) {
      final captionById = <String, int>{
        for (var i = 0; i < captionSnapshot.length; i++)
          captionSnapshot[i].id: i,
      };
      final merged = <WorkbenchCaptionSidecar>[];
      for (final current in _captionSidecars) {
        final index = captionById[current.id];
        if (index != null) {
          final snap = captionSnapshot[index];
          final detected = captionOffline[index]!;
          if (current.uri == snap.uri &&
              current.hash == snap.hash &&
              current.offline == snap.offline &&
              current.offline != detected) {
            merged.add(current.copyWith(offline: detected));
            changed = true;
            continue;
          }
        }
        merged.add(current);
      }
      nextCaptions = merged;
    }
    _media = nextMedia;
    if (nextCaptions != null) {
      _captionSidecars = nextCaptions;
    }
    if (changed && !_disposed) {
      notifyListeners();
    }
  }

  /// Host-injected Web-safe collector (copy + SHA-256 verify into projectRoot).
  MediaCollector? mediaCollector;

  /// True on Web hosts where drafts serialize POSIX logical relative paths and
  /// persist media/caption/font bytes in IndexedDB.
  bool webLogicalRelativePaths = false;

  /// Machine-private reconnect URIs for external media not yet collected into
  /// `projectRoot`. Never serialized into portable project JSON.
  final Map<String, String> _privateExternalReconnectUris = <String, String>{};

  Map<String, String> get privateExternalReconnectUris =>
      Map.unmodifiable(_privateExternalReconnectUris);

  bool get isPortableProjectRoot =>
      webLogicalRelativePaths || (projectRoot != null && projectRoot!.trim().isNotEmpty);

  static String _safePathExt(String uri) {
    final norm = uri.replaceAll(r'\', '/');
    final slash = norm.lastIndexOf('/');
    final name = slash >= 0 ? norm.substring(slash + 1) : norm;
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    final ext = name.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{1,12}$').hasMatch(ext) ? ext : '';
  }

  bool _isUriUnderProjectRoot(String uri) {
    final root = projectRoot;
    if (root == null || root.trim().isEmpty) return false;
    try {
      assetResolver.toRelative(uri, projectRoot: root);
      return true;
    } on ProjectAssetPathException {
      return false;
    }
  }

  /// Media entries whose runtime source URI is outside `projectRoot` and have
  /// not yet been collected into the project directory.
  List<MediaBinEntry> get uncollectedExternalMedia {
    if (webLogicalRelativePaths) return const <MediaBinEntry>[];
    final root = projectRoot;
    if (root == null || root.trim().isEmpty) return const <MediaBinEntry>[];
    final out = <MediaBinEntry>[];
    for (final entry in _media) {
      final uri = entry.source.uri;
      final originalNeedsCollect =
          uri.isNotEmpty &&
          assetResolver.classifyLegacy(uri) != LegacyAssetPathKind.relative &&
          !_isUriUnderProjectRoot(uri);
      final proxyNeedsCollect = entry.proxies.any((p) {
        final pUri = p.uri.trim();
        return pUri.isNotEmpty &&
            assetResolver.classifyLegacy(pUri) != LegacyAssetPathKind.relative &&
            !_isUriUnderProjectRoot(pUri);
      });
      if (originalNeedsCollect || proxyNeedsCollect) {
        out.add(entry);
      }
    }
    return out;
  }

  bool get hasUncollectedExternalMedia => uncollectedExternalMedia.isNotEmpty;

  String _fallbackMediaRelativePath(MediaBinEntry entry) {
    final hash = entry.source.sourceHash.trim();
    if (hash.isEmpty) {
      throw ProjectAssetPathException(
        ProjectAssetPathErrorCode.invalid,
        'UNRECOVERABLE_EXTERNAL_ASSET: media ${entry.id} has no sourceHash and is outside projectRoot',
      );
    }
    final ext = _safePathExt(entry.source.uri);
    return assetResolver.normalizeRelative('originals/$hash$ext');
  }

  String _serializePortableUri(String uri, {required String fallbackRelative}) {
    if (webLogicalRelativePaths) {
      final kind = assetResolver.classifyLegacy(uri);
      if (kind == LegacyAssetPathKind.relative) {
        try {
          return assetResolver.normalizeRelative(uri);
        } on ProjectAssetPathException {
          return assetResolver.normalizeRelative(fallbackRelative);
        }
      }
      return assetResolver.normalizeRelative(fallbackRelative);
    }
    final root = projectRoot;
    if (root == null || root.isEmpty) return uri;
    try {
      return assetResolver.toRelative(uri, projectRoot: root);
    } on ProjectAssetPathException {
      return assetResolver.normalizeRelative(fallbackRelative);
    }
  }

  Map<String, dynamic> _serializeMediaEntry(MediaBinEntry entry) {
    final root = projectRoot;
    if (!webLogicalRelativePaths && (root == null || root.isEmpty)) {
      return entry.toJson();
    }
    final json = entry.toJson();
    if (webLogicalRelativePaths) {
      json['uri'] = _serializePortableUri(
        entry.source.uri,
        fallbackRelative: _fallbackMediaRelativePath(entry),
      );
    } else {
      try {
        json['uri'] = assetResolver.toRelative(entry.source.uri, projectRoot: root!);
        _privateExternalReconnectUris.remove(entry.id);
      } on ProjectAssetPathException {
        final fallback = _fallbackMediaRelativePath(entry);
        json['uri'] = fallback;
        // Keep machine-private reconnect info strictly outside portable JSON.
        _privateExternalReconnectUris[entry.id] = entry.source.uri;
      }
    }
    json['proxies'] = [
      for (final p in entry.proxies)
        {
          ...p.toJson(),
          'uri': _serializePortableUri(
            p.uri,
            fallbackRelative: 'proxies/${p.sourceHash}-${p.mode.name}.mkv',
          ),
        },
    ];
    return json;
  }

  /// Local-AI media path keys inside `professional` (top level and
  /// `professional.clips[*]`) that must be portable: serialized relative to
  /// `projectRoot` and relocated to the current root on restore.
  static const List<String> _portableProfessionalMediaPathKeys = <String>[
    'asrMediaPath',
    'visionMediaPath',
    'mattingMediaPath',
  ];

  static bool _isLegacyAbsoluteKind(LegacyAssetPathKind kind) =>
      kind == LegacyAssetPathKind.posixAbsolute ||
      kind == LegacyAssetPathKind.windowsDrive ||
      kind == LegacyAssetPathKind.windowsUnc ||
      kind == LegacyAssetPathKind.fileUri;

  static Map<String, dynamic> _deepCopyJsonObject(Map<String, dynamic> raw) =>
      jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;

  /// Portable relative path of the `_media` entry (or proxy) whose runtime URI
  /// exactly equals [trimmed]; `null` when no entry matches.
  String? _portableRelativeForKnownMediaUri(String trimmed) {
    for (final entry in _media) {
      if (entry.source.uri == trimmed) {
        final root = projectRoot;
        if (!webLogicalRelativePaths && root != null && root.isNotEmpty) {
          try {
            return assetResolver.toRelative(trimmed, projectRoot: root);
          } on ProjectAssetPathException {
            // External, uncollected media: use its portable fallback name.
          }
        }
        try {
          return _fallbackMediaRelativePath(entry);
        } on ProjectAssetPathException {
          return null;
        }
      }
      for (final p in entry.proxies) {
        if (p.uri == trimmed) {
          final root = projectRoot;
          if (!webLogicalRelativePaths && root != null && root.isNotEmpty) {
            try {
              return assetResolver.toRelative(trimmed, projectRoot: root);
            } on ProjectAssetPathException {
              // External proxy: use its portable fallback name.
            }
          }
          try {
            return assetResolver.normalizeRelative(
              'proxies/${p.sourceHash}-${p.mode.name}.mkv',
            );
          } on ProjectAssetPathException {
            return null;
          }
        }
      }
    }
    return null;
  }

  /// Returns a portable deep copy of the professional payload. Never mutates
  /// the in-memory professional state.
  Map<String, dynamic> _portableProfessionalForJson(
    Map<String, dynamic> raw, {
    required String? root,
    required bool webLogicalRelative,
  }) {
    final copy = _deepCopyJsonObject(raw);
    if (!webLogicalRelative && (root == null || root.isEmpty)) {
      return copy;
    }
    void rewrite(Map<dynamic, dynamic> map) {
      for (final key in _portableProfessionalMediaPathKeys) {
        final value = map[key];
        if (value is! String) continue;
        final trimmed = value.trim();
        if (trimmed.isEmpty) continue;
        String? portable;
        if (webLogicalRelative) {
          try {
            portable = assetResolver.normalizeRelative(trimmed);
          } on ProjectAssetPathException {
            portable = null;
          }
        } else {
          try {
            portable = assetResolver.toRelative(trimmed, projectRoot: root!);
          } on ProjectAssetPathException {
            portable = null;
          }
        }
        portable ??= _portableRelativeForKnownMediaUri(trimmed);
        if (portable != null) {
          map[key] = portable;
          continue;
        }
        if (_isLegacyAbsoluteKind(assetResolver.classifyLegacy(trimmed))) {
          map.remove(key);
        }
      }
    }

    rewrite(copy);
    final clips = copy['clips'];
    if (clips is Map) {
      for (final clip in clips.values) {
        if (clip is Map) rewrite(clip);
      }
    }
    return copy;
  }

  /// Extracts `originals/...` or `proxies/...` from a legacy absolute path by
  /// taking the last occurrence of `/originals/` or `/proxies/` (innermost
  /// project asset directory wins). Returns a validated relative path or null.
  String? _legacyProjectAssetTail(String legacy) {
    final normalized = legacy.replaceAll(r'\', '/');
    final candidates = <int>[
      normalized.lastIndexOf('/originals/'),
      normalized.lastIndexOf('/proxies/'),
    ]..sort((a, b) => b.compareTo(a));
    for (final index in candidates) {
      if (index < 0) continue;
      final tail = normalized.substring(index + 1);
      try {
        return assetResolver.normalizeRelative(tail);
      } on ProjectAssetPathException {
        continue;
      }
    }
    return null;
  }

  /// Relocates local-AI media paths in a freshly decoded professional payload
  /// to the current [root]. Mutates [loadedProfessional] in place.
  ({bool hadLegacyAbsolute, int migrated}) _restorePortableProfessionalPaths(
    Map<String, dynamic> loadedProfessional, {
    required String root,
    String? previousProjectRoot,
    Map<String, String> legacyMediaUriRemap = const {},
  }) {
    var hadLegacyAbsolute = false;
    var migrated = 0;

    void relocate(Map<dynamic, dynamic> map) {
      for (final key in _portableProfessionalMediaPathKeys) {
        final value = map[key];
        if (value is! String) continue;
        final trimmed = value.trim();
        if (trimmed.isEmpty) continue;
        final kind = assetResolver.classifyLegacy(trimmed);
        if (_isLegacyAbsoluteKind(kind)) {
          hadLegacyAbsolute = true;
          // 1. Exact remap recorded while restoring media/proxies.
          final remapped = legacyMediaUriRemap[trimmed];
          if (remapped != null) {
            map[key] = remapped;
            migrated++;
            continue;
          }
          // 2. Previous project root prefix.
          final extracted = assetResolver.tryExtractLegacyRelative(
            trimmed,
            previousProjectRoot: previousProjectRoot,
          );
          if (extracted != null) {
            map[key] = assetResolver.resolve(extracted, projectRoot: root);
            migrated++;
            continue;
          }
          // 3. Known project asset directory suffix.
          final tail = _legacyProjectAssetTail(trimmed);
          if (tail != null) {
            map[key] = assetResolver.resolve(tail, projectRoot: root);
            migrated++;
            continue;
          }
          // 4. Unmigratable foreign path.
          map.remove(key);
          continue;
        }
        try {
          final norm = assetResolver.normalizeRelative(trimmed);
          map[key] = assetResolver.resolve(norm, projectRoot: root);
        } on ProjectAssetPathException {
          map.remove(key);
        }
      }
    }

    relocate(loadedProfessional);
    final clips = loadedProfessional['clips'];
    if (clips is Map) {
      for (final clip in clips.values) {
        if (clip is Map) relocate(clip);
      }
    }
    return (hadLegacyAbsolute: hadLegacyAbsolute, migrated: migrated);
  }

  /// Runtime-only mapping from serialized relative paths to live host paths
  /// for archive packing (so uncollected but readable external media can be
  /// archived without writing absolute paths into project JSON or manifest).
  Map<String, String> runtimeSourcePathsForArchive() {
    final out = <String, String>{};
    final root = projectRoot;
    if (root == null || root.trim().isEmpty) return out;
    for (final entry in _media) {
      if (entry.source.uri.isEmpty) continue;
      if (!_isUriUnderProjectRoot(entry.source.uri) &&
          assetResolver.classifyLegacy(entry.source.uri) != LegacyAssetPathKind.relative) {
        if (entry.source.sourceHash.trim().isNotEmpty) {
          out[_fallbackMediaRelativePath(entry)] = entry.source.uri;
        }
      }
      for (final p in entry.proxies) {
        if (!_isUriUnderProjectRoot(p.uri) &&
            assetResolver.classifyLegacy(p.uri) != LegacyAssetPathKind.relative) {
          out['proxies/${p.sourceHash}-${p.mode.name}.mkv'] = p.uri;
        }
      }
    }
    for (final c in _captionSidecars) {
      if (!_isUriUnderProjectRoot(c.uri) &&
          assetResolver.classifyLegacy(c.uri) != LegacyAssetPathKind.relative) {
        out['captions/${c.id}.${c.format}'] = c.uri;
      }
    }
    for (final e in _fontRefUris.entries) {
      if (!_isUriUnderProjectRoot(e.value) &&
          assetResolver.classifyLegacy(e.value) != LegacyAssetPathKind.relative) {
        out['fonts/${e.key}.ttf'] = e.value;
      }
    }
    return out;
  }

  /// Async phase of [collectExternalMedia]: copies/probes external media
  /// without mutating session state, pushing undo, or notifying project changes.
  Future<PreparedExternalMediaCollection> prepareExternalMediaCollection(
    MediaCollector collector, {
    bool Function()? isCancelled,
  }) async {
    final draft = boundDraftId;
    final root = projectRoot;
    if (root == null || root.trim().isEmpty) {
      return PreparedExternalMediaCollection(
        draftId: draft,
        updates: const {},
        report: const ExternalMediaCollectionReport(
          collectedIds: [],
          offlineIds: [],
          failedIds: [],
        ),
      );
    }
    final candidates = uncollectedExternalMedia;
    final collectedIds = <String>[];
    final offlineIds = <String>[];
    final failedIds = <String>[];
    final updates = <String, MediaBinEntry>{};

    for (final entry in candidates) {
      if (isCancelled?.call() == true || boundDraftId != draft) {
        return PreparedExternalMediaCollection(
          draftId: draft,
          updates: const {},
          report: ExternalMediaCollectionReport(
            collectedIds: const [],
            offlineIds: const [],
            failedIds: [for (final c in candidates) c.id],
          ),
        );
      }
      try {
        final collected = await collector(
          entry,
          projectRoot: root,
          isCancelled: () => (isCancelled?.call() == true) || boundDraftId != draft,
        );
        if (isCancelled?.call() == true || boundDraftId != draft) {
          return PreparedExternalMediaCollection(
            draftId: draft,
            updates: const {},
            report: const ExternalMediaCollectionReport(
              collectedIds: [],
              offlineIds: [],
              failedIds: [],
            ),
          );
        }
        updates[entry.id] = collected;
        collectedIds.add(entry.id);
      } catch (e) {
        final msg = e.toString();
        if (msg.contains('MISSING') || msg.contains('No such file')) {
          updates[entry.id] = entry.copyWith(offline: true);
          offlineIds.add(entry.id);
        } else {
          failedIds.add(entry.id);
        }
      }
    }

    return PreparedExternalMediaCollection(
      draftId: draft,
      updates: Map.unmodifiable(updates),
      report: ExternalMediaCollectionReport(
        collectedIds: List.unmodifiable(collectedIds),
        offlineIds: List.unmodifiable(offlineIds),
        failedIds: List.unmodifiable(failedIds),
      ),
    );
  }

  /// Sync commit phase of [collectExternalMedia] (one undoable step).
  ExternalMediaCollectionReport commitExternalMediaCollection(
    PreparedExternalMediaCollection prepared,
  ) {
    if (prepared.updates.isNotEmpty && boundDraftId == prepared.draftId) {
      _pushUndo();
      final changedAssetIds = _changedSourceAssetIds(prepared.updates);
      _media = [for (final e in _media) prepared.updates[e.id] ?? e];
      for (final id in prepared.report.collectedIds) {
        _privateExternalReconnectUris.remove(id);
      }
      if (changedAssetIds.isNotEmpty) {
        notifyProjectChanged(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: _clipIdsReferencingAssets(changedAssetIds),
          reason: 'media_collected_external:${prepared.report.collectedIds.length}',
        );
      }
      notifyListeners();
    }
    return prepared.report;
  }

  /// Collects readable external media into `projectRoot` and marks missing
  /// ones offline in a single undoable step.
  Future<ExternalMediaCollectionReport> collectExternalMedia(
    MediaCollector collector, {
    bool Function()? isCancelled,
  }) async {
    final prepared = await prepareExternalMediaCollection(
      collector,
      isCancelled: isCancelled,
    );
    return commitExternalMediaCollection(prepared);
  }

  /// Restores Web media, caption sidecar, and font bytes from IndexedDB into
  /// runtime blob URLs; marks missing or quota-blocked entries offline.
  ///
  /// Group A #4: registered in the background task center through
  /// professional.backgroundCoordinator.runScheduled. Cancellation (task
  /// center, draft switch, project restore, undo/redo, dispose) completes
  /// normally with an empty report and never writes back.
  Future<WebMediaRestoreReport> restoreWebMediaBytes(
    WebMediaByteStoragePort port, {
    required String draftId,
    bool userInitiated = false,
  }) {
    if (_disposed) {
      return Future<WebMediaRestoreReport>.value(_emptyWebMediaRestoreReport);
    }
    final existing = _activeWebMediaRestore;
    if (existing != null) {
      final existingJobId = existing.jobId;
      final ended =
          existing.wroteBack ||
          (existingJobId != null &&
              backgroundScheduler.job(existingJobId)?.status.isActive != true);
      if (!ended) {
        if (_isWebMediaRestoreContextValid(existing) &&
            identical(existing.port, port) &&
            existing.draftId == draftId) {
          return existing.future;
        }
        _cancelWebMediaRestoreRecord(existing);
      }
    }
    final pendingTotal =
        _media.where((e) => !e.source.uri.startsWith('blob:')).length +
        _captionSidecars.where((c) => !c.uri.startsWith('blob:')).length +
        _fontRefUris.values.where((u) => !u.startsWith('blob:')).length;
    if (pendingTotal == 0) {
      return Future<WebMediaRestoreReport>.value(_emptyWebMediaRestoreReport);
    }
    final record = _ActiveWebMediaRestore(
      port: port,
      draftId: draftId,
      boundDraftId: boundDraftId,
      generation: projectGeneration,
      projectRoot: projectRoot,
      epoch: _webMediaRestoreEpoch,
    );
    _activeWebMediaRestore = record;
    final future = _runWebMediaRestoreLoop(record, userInitiated: userInitiated);
    record.future = future;
    return future;
  }

  bool _isWebMediaRestoreContextValid(_ActiveWebMediaRestore record) =>
      !_disposed &&
      boundDraftId == record.boundDraftId &&
      projectGeneration == record.generation &&
      projectRoot == record.projectRoot &&
      _webMediaRestoreEpoch == record.epoch;

  /// Session-initiated cancellation: marks the record first so a resulting
  /// [ScheduledTaskCanceledException] never triggers an automatic restart.
  void _cancelWebMediaRestoreRecord(_ActiveWebMediaRestore record) {
    record.canceledBySession = true;
    final jobId = record.jobId;
    if (jobId != null &&
        backgroundScheduler.job(jobId)?.status.isActive == true) {
      professional.backgroundCoordinator.cancel(jobId);
    }
  }

  void _invalidateActiveWebMediaRestore() {
    _webMediaRestoreEpoch++;
    final active = _activeWebMediaRestore;
    if (active != null) {
      _cancelWebMediaRestoreRecord(active);
    }
  }

  Future<WebMediaRestoreReport> _runWebMediaRestoreLoop(
    _ActiveWebMediaRestore record, {
    required bool userInitiated,
  }) async {
    var autoRestarts = 0;
    try {
      ensureBackgroundSchedulerReady();
      while (true) {
        final bound = record.boundDraftId;
        final projectId = (bound != null && bound.isNotEmpty)
            ? bound
            : (record.draftId.isNotEmpty ? record.draftId : null);
        try {
          return await professional.backgroundCoordinator
              .runScheduled<WebMediaRestoreReport>(
                BackgroundMediaJobRequest(
                  fingerprint:
                      'source-probe:web-media-restore:${++_webMediaRestoreSequence}',
                  priority: MediaJobPriority.playheadDirtyPrerender,
                  kind: BackgroundTaskKind.sourceProbe,
                  estimatedBytes: 256 * 1024,
                  writeLocks: const <String>{},
                  projectId: projectId,
                  generation: record.generation,
                  userInitiated: userInitiated,
                  createdAt: backgroundSchedulerClock().toUtc(),
                  metadata: {
                    'operation': 'web_media_restore',
                    'titleZh': WorkbenchSessionI18n.webMediaRestoreTitleZh,
                    'trigger': userInitiated ? 'manual' : 'auto',
                  },
                ),
                (context) => _executeWebMediaRestore(context, record),
                supportsCooperativePause: false,
                retryOnFailure: false,
                onJobEnqueued: (jobId) {
                  // Also refreshes the id after a sourceMedia auto-restart.
                  record.jobId = jobId;
                },
              );
        } on ScheduledTaskCanceledException {
          if (record.invalidatedBySourceMedia &&
              !record.canceledBySession &&
              _isWebMediaRestoreContextValid(record) &&
              autoRestarts < 2) {
            record.invalidatedBySourceMedia = false;
            autoRestarts++;
            continue;
          }
          // Intentional cap (< 2) or user/session/project cancellation:
          // finish normally without writeback.
          return _emptyWebMediaRestoreReport;
        }
      }
    } finally {
      if (identical(_activeWebMediaRestore, record)) {
        _activeWebMediaRestore = null;
      }
    }
  }

  Future<WebMediaRestoreReport> _executeWebMediaRestore(
    BackgroundTaskContext context,
    _ActiveWebMediaRestore record,
  ) async {
    final token = context.cancellationToken;
    final port = record.port;
    final draftId = record.draftId;
    bool stopped() =>
        token.isCanceled ||
        record.canceledBySession ||
        !_isWebMediaRestoreContextValid(record);
    void abandonIfContextLost() {
      if (!token.isCanceled &&
          !record.canceledBySession &&
          !_isWebMediaRestoreContextValid(record)) {
        _cancelWebMediaRestoreRecord(record);
      }
    }

    if (record.wroteBack) return _emptyWebMediaRestoreReport;
    if (stopped()) {
      abandonIfContextLost();
      return _emptyWebMediaRestoreReport;
    }
    final mediaSnapshot = [
      for (final e in _media)
        if (!e.source.uri.startsWith('blob:')) e,
    ];
    final captionSnapshot = [
      for (final c in _captionSidecars)
        if (!c.uri.startsWith('blob:')) c,
    ];
    final fontSnapshot = <String, String>{
      for (final entry in _fontRefUris.entries)
        if (!entry.value.startsWith('blob:')) entry.key: entry.value,
    };
    final total =
        mediaSnapshot.length + captionSnapshot.length + fontSnapshot.length;
    if (total == 0) {
      context.reportProgress(1.0, stage: 'web_media_restore');
      return _emptyWebMediaRestoreReport;
    }
    var processed = 0;
    const stage = 'web_media_restore';
    final mediaReads = <int, _WebMediaRestoreRead>{};
    final captionReads = <int, _WebMediaRestoreRead>{};
    final fontReads = <String, _WebMediaRestoreRead>{};

    // Reads bytes only; runtime blob URLs are created later, during the final
    // synchronous writeback, so canceled / switched / deleted items never leak
    // orphan blob: URLs.
    Future<_WebMediaRestoreRead?> read(
      String relativePath,
      String? contentHash,
    ) async {
      if (stopped()) return null;
      _WebMediaRestoreRead result;
      try {
        final bytes = await port.getAssetBytes(
          draftId: draftId,
          relativePath: relativePath,
          contentHash: contentHash,
        );
        result = (bytes != null && bytes.isNotEmpty)
            ? _WebMediaRestoreRead.restored(bytes)
            : const _WebMediaRestoreRead.offline();
      } on ScheduledTaskCanceledException {
        rethrow;
      } on WebMediaStorageQuotaException {
        result = const _WebMediaRestoreRead.offline(quotaExceeded: true);
      } catch (_) {
        result = const _WebMediaRestoreRead.offline();
      }
      // Cancellation / context checks stay outside the storage catch.
      if (stopped()) return null;
      processed++;
      context.reportProgress(processed / total, stage: stage);
      return result;
    }

    for (var i = 0; i < mediaSnapshot.length; i++) {
      final snap = mediaSnapshot[i];
      final result = await read(snap.source.uri, snap.source.sourceHash);
      if (result == null) {
        abandonIfContextLost();
        return _emptyWebMediaRestoreReport;
      }
      mediaReads[i] = result;
    }
    for (var i = 0; i < captionSnapshot.length; i++) {
      final snap = captionSnapshot[i];
      final result = await read(snap.uri, snap.hash);
      if (result == null) {
        abandonIfContextLost();
        return _emptyWebMediaRestoreReport;
      }
      captionReads[i] = result;
    }
    for (final entry in fontSnapshot.entries) {
      final result = await read(entry.value, null);
      if (result == null) {
        abandonIfContextLost();
        return _emptyWebMediaRestoreReport;
      }
      fontReads[entry.key] = result;
    }

    // Synchronous merge writeback: no await between the final check and here.
    if (record.wroteBack) return _emptyWebMediaRestoreReport;
    if (stopped()) {
      abandonIfContextLost();
      return _emptyWebMediaRestoreReport;
    }
    record.wroteBack = true;
    var changed = false;
    var restoredCount = 0;
    var quotaExceeded = false;
    final offlineIds = <String>[];

    final mediaById = <String, int>{
      for (var i = 0; i < mediaSnapshot.length; i++) mediaSnapshot[i].id: i,
    };
    final nextMedia = <MediaBinEntry>[];
    for (final current in _media) {
      final index = mediaById[current.id];
      if (index != null && !current.source.uri.startsWith('blob:')) {
        final snap = mediaSnapshot[index];
        final readResult = mediaReads[index]!;
        if (current.source.uri == snap.source.uri &&
            current.source.sourceHash == snap.source.sourceHash) {
          final bytes = readResult.bytes;
          if (bytes != null) {
            final blobUrl = port.createRuntimeBlobUrl(bytes);
            nextMedia.add(
              current.copyWith(
                offline: false,
                source: MediaCacheSource(
                  assetId: current.source.assetId,
                  sourceHash: current.source.sourceHash,
                  uri: blobUrl,
                  durationUs: current.source.durationUs,
                  sampleRate: current.source.sampleRate,
                  channels: current.source.channels,
                ),
              ),
            );
            restoredCount++;
          } else {
            nextMedia.add(current.copyWith(offline: true));
            offlineIds.add(current.id);
            if (readResult.quotaExceeded) quotaExceeded = true;
          }
          changed = true;
          continue;
        }
      }
      nextMedia.add(current);
    }

    final captionById = <String, int>{
      for (var i = 0; i < captionSnapshot.length; i++) captionSnapshot[i].id: i,
    };
    final nextCaptions = <WorkbenchCaptionSidecar>[];
    for (final current in _captionSidecars) {
      final index = captionById[current.id];
      if (index != null && !current.uri.startsWith('blob:')) {
        final snap = captionSnapshot[index];
        final readResult = captionReads[index]!;
        if (current.uri == snap.uri && current.hash == snap.hash) {
          final bytes = readResult.bytes;
          if (bytes != null) {
            nextCaptions.add(
              current.copyWith(
                uri: port.createRuntimeBlobUrl(bytes),
                offline: false,
              ),
            );
            restoredCount++;
          } else {
            nextCaptions.add(current.copyWith(offline: true));
            offlineIds.add(current.id);
            if (readResult.quotaExceeded) quotaExceeded = true;
          }
          changed = true;
          continue;
        }
      }
      nextCaptions.add(current);
    }

    Map<String, String>? nextFonts;
    for (final entry in fontSnapshot.entries) {
      final key = entry.key;
      if (!_fontRefUris.containsKey(key) || _fontRefUris[key] != entry.value) {
        continue;
      }
      final readResult = fontReads[key]!;
      final bytes = readResult.bytes;
      if (bytes != null) {
        nextFonts ??= Map<String, String>.of(_fontRefUris);
        nextFonts[key] = port.createRuntimeBlobUrl(bytes);
        restoredCount++;
        changed = true;
      } else {
        offlineIds.add('font:$key');
        if (readResult.quotaExceeded) quotaExceeded = true;
      }
    }

    _media = nextMedia;
    _captionSidecars = nextCaptions;
    if (nextFonts != null) {
      _fontRefUris = nextFonts;
    }
    if ((changed || offlineIds.isNotEmpty) && !_disposed) {
      notifyListeners();
    }
    final notice = offlineIds.isEmpty
        ? null
        : WorkbenchSessionI18n.webMediaRestoreNotice(_activeLocale, quotaExceeded: quotaExceeded);
    return WebMediaRestoreReport(
      restoredCount: restoredCount,
      offlineIds: List.unmodifiable(offlineIds),
      quotaExceeded: quotaExceeded,
      notice: notice,
    );
  }

  Map<String, String> get originalMediaBinUriByAssetId => {
    for (final entry in _media) entry.id: entry.source.uri,
  };

  /// Group A: true when [previous] and [next] share the same source media
  /// identity and stream parameters (only proxies / proxyOverride / name /
  /// tags may differ). `proxyOverride` is intentionally not part of the
  /// source identity.
  static bool _mediaSourceIdentityUnchanged(
    MediaBinEntry previous,
    MediaBinEntry next,
  ) =>
      previous.type == next.type &&
      previous.offline == next.offline &&
      previous.source.assetId == next.source.assetId &&
      previous.source.sourceHash == next.source.sourceHash &&
      previous.source.uri == next.source.uri &&
      previous.source.durationUs == next.source.durationUs &&
      previous.source.sampleRate == next.source.sampleRate &&
      previous.source.channels == next.source.channels;

  /// Group A: matches an NLE document source id against workbench asset ids,
  /// following the same rules as `ProfessionalNleAdapter._resolveWorkbenchAssetId`
  /// (direct equality, `asset-placeholder-` prefix, then `asset-` prefix).
  static bool _matchesWorkbenchAssetIds(
    Object? rawSourceId,
    Set<String> assetIds,
  ) {
    if (rawSourceId is! String || rawSourceId.isEmpty) return false;
    if (assetIds.contains(rawSourceId)) return true;
    const placeholderPrefix = 'asset-placeholder-';
    if (rawSourceId.startsWith(placeholderPrefix)) {
      final stripped = rawSourceId.substring(placeholderPrefix.length);
      if (stripped.isNotEmpty && assetIds.contains(stripped)) return true;
    }
    const assetPrefix = 'asset-';
    if (rawSourceId.startsWith(assetPrefix)) {
      final stripped = rawSourceId.substring(assetPrefix.length);
      if (stripped.isNotEmpty && assetIds.contains(stripped)) return true;
    }
    return false;
  }

  /// Group A: clip ids referencing any of [assetIds], scanning both the
  /// workbench `_clips` and every sequence of `_professional['nleDocument']`,
  /// propagating upward through nested compound (`source.kind == 'sequence'`)
  /// references with a cycle guard.
  Set<String> _clipIdsReferencingAssets(Set<String> assetIds) {
    if (assetIds.isEmpty) return const <String>{};
    final result = <String>{
      for (final c in _clips)
        if (c.assetId != null && assetIds.contains(c.assetId)) c.id,
    };
    final nleDoc = _professional['nleDocument'];
    if (nleDoc is Map) {
      final seqs = nleDoc['sequences'];
      if (seqs is List) {
        final affectedSeqIds = <String>{};
        // Pass 1: direct asset references across all NLE sequences
        for (final seq in seqs) {
          if (seq is! Map) continue;
          final seqId = seq['id'];
          final tracks = seq['tracks'];
          if (tracks is! List) continue;
          for (final track in tracks) {
            if (track is! Map) continue;
            final items = track['items'];
            if (items is! List) continue;
            for (final item in items) {
              if (item is! Map) continue;
              final source = item['source'];
              if (source is Map &&
                  source['kind'] == 'asset' &&
                  _matchesWorkbenchAssetIds(source['id'], assetIds)) {
                final itemId = item['id'];
                if (itemId is String && itemId.isNotEmpty) {
                  result.add(itemId);
                }
                if (seqId is String && seqId.isNotEmpty) {
                  affectedSeqIds.add(seqId);
                }
              }
            }
          }
        }
        // Pass 2: propagate upward through nested sequence references (cycle-safe)
        var frontier = affectedSeqIds;
        final visitedSeqIds = <String>{...affectedSeqIds};
        while (frontier.isNotEmpty) {
          final nextFrontier = <String>{};
          for (final seq in seqs) {
            if (seq is! Map) continue;
            final seqId = seq['id'];
            final tracks = seq['tracks'];
            if (tracks is! List) continue;
            for (final track in tracks) {
              if (track is! Map) continue;
              final items = track['items'];
              if (items is! List) continue;
              for (final item in items) {
                if (item is! Map) continue;
                final source = item['source'];
                if (source is Map &&
                    source['kind'] == 'sequence' &&
                    frontier.contains(source['id'])) {
                  final itemId = item['id'];
                  if (itemId is String && itemId.isNotEmpty) {
                    result.add(itemId);
                  }
                  if (seqId is String &&
                      seqId.isNotEmpty &&
                      visitedSeqIds.add(seqId)) {
                    nextFrontier.add(seqId);
                  }
                }
              }
            }
          }
          frontier = nextFrontier;
        }
      }
    }
    return result;
  }

  /// Group A: collects the asset ids of entries in [updates] (keyed by entry
  /// id) whose source identity actually changed relative to `_media`.
  Set<String> _changedSourceAssetIds(Map<String, MediaBinEntry> updates) {
    final changed = <String>{};
    if (updates.isEmpty) return changed;
    final previousById = <String, MediaBinEntry>{
      for (final e in _media) e.id: e,
    };
    for (final MapEntry(key: id, value: next) in updates.entries) {
      final previous = previousById[id];
      if (previous == null || !_mediaSourceIdentityUnchanged(previous, next)) {
        changed
          ..add(next.id)
          ..add(next.source.assetId);
        if (previous != null) changed.add(previous.source.assetId);
      }
    }
    return changed;
  }

  void putMedia(MediaBinEntry entry) {
    MediaBinEntry? previous;
    for (final e in _media) {
      if (e.id == entry.id) {
        previous = e;
        break;
      }
    }
    _pushUndo();
    _media = [..._media.where((e) => e.id != entry.id), entry];
    final lookupAssetIds = <String>{
      entry.id,
      entry.source.assetId,
      if (previous != null) previous.source.assetId,
    };
    if (previous == null) {
      // Brand-new media: only broadcast when some clip (workbench or NLE,
      // including nested compound clips / placeholders) references it.
      final affectedClipIds = _clipIdsReferencingAssets(lookupAssetIds);
      if (affectedClipIds.isNotEmpty) {
        notifyProjectChanged(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: affectedClipIds,
          reason: 'media_updated:${entry.id}',
        );
      }
    } else if (!_mediaSourceIdentityUnchanged(previous, entry)) {
      // Existing media whose source identity actually changed: always
      // broadcast so sourceId-keyed derived jobs are invalidated too.
      notifyProjectChanged(
        domain: ChangeDomain.sourceMedia,
        affectedClipIds: _clipIdsReferencingAssets(lookupAssetIds),
        reason: 'media_updated:${entry.id}',
      );
    }
    // Existing media with unchanged source identity (proxies / proxyOverride /
    // name / tags only): no sourceMedia broadcast.
    notifyListeners();
  }

  void relinkMedia(String id, MediaBinEntry candidate) {
    final old = _media.where((e) => e.id == id).first;
    final next = const OfflineRelinkService().relink(old, candidate);
    putMedia(next);
  }


  /// Offline media-bin ids (CapCut style: clips using these are marked offline on the timeline).
  Set<String> get offlineMediaIds => {
    for (final e in _media)
      if (e.offline) e.id,
  };

  /// True when [clip] references an offline media-bin entry.
  bool isClipMediaOffline(WorkbenchClip clip) {
    final id = clip.assetId;
    if (id == null) return false;
    for (final e in _media) {
      if (e.offline && (e.id == id || e.source.assetId == id)) return true;
    }
    return false;
  }

  /// Replace media (CapCut replace): swaps the source file of media-bin [id]
  /// while keeping the bin id, so every timeline clip referencing it keeps its
  /// position, track and edit structure. Type must match; a shorter replacement
  /// is rejected when any referencing clip would read past its end.
  void replaceMedia(String id, MediaBinEntry candidate) {
    final old = _media.firstWhere(
      (e) => e.id == id,
      orElse: () => throw const MediaCacheException('MEDIA_NOT_FOUND'),
    );
    if (candidate.offline) {
      throw const MediaCacheException('REPLACE_SOURCE_OFFLINE');
    }
    if (candidate.type != old.type) {
      throw const MediaCacheException('REPLACE_TYPE_MISMATCH');
    }
    final newDuration = candidate.source.durationUs;
    for (final c in _clips) {
      if (c.assetId != id) continue;
      final needed = c.sourceInUs + (c.durationUs * c.rate).round();
      if (needed > newDuration) {
        throw const MediaCacheException('REPLACE_SOURCE_TOO_SHORT');
      }
    }
    putMedia(
      old.copyWith(
        offline: false,
        proxies: const [],
        source: MediaCacheSource(
          assetId: old.id,
          sourceHash: candidate.source.sourceHash,
          uri: candidate.source.uri,
          durationUs: newDuration,
          sampleRate: candidate.source.sampleRate,
          channels: candidate.source.channels,
        ),
      ),
    );
  }

  /// Async phase of [batchRelinkOfflineMedia]: probes & collects matched
  /// candidates without mutating session state, pushing undo, or notifying
  /// project changes.
  Future<PreparedBatchRelinkOfflineMedia> prepareBatchRelinkOfflineMedia({
    required List<String> candidatePaths,
    required MediaProbe probe,
    MediaCollector? collectMedia,
    bool Function()? isCancelled,
  }) async {
    String baseName(String path) {
      final n = path.replaceAll(String.fromCharCode(92), '/');
      final i = n.lastIndexOf('/');
      return i < 0 ? n : n.substring(i + 1);
    }

    final byName = <String, List<String>>{};
    for (final path in candidatePaths) {
      byName.putIfAbsent(baseName(path), () => <String>[]).add(path);
    }
    final draft = boundDraftId;
    final offlineBefore = [for (final e in _media) if (e.offline) e];
    final relinked = <String>[];
    final unresolved = <String>[];
    final replacements = <String, MediaBinEntry>{};
    PreparedBatchRelinkOfflineMedia canceledResult() =>
        PreparedBatchRelinkOfflineMedia(
          draftId: draft,
          replacements: const {},
          report: BatchRelinkReport(
            relinkedIds: const [],
            unresolvedIds: [for (final e in offlineBefore) e.id],
          ),
        );

    for (final entry in offlineBefore) {
      if (isCancelled?.call() == true || boundDraftId != draft) {
        return canceledResult();
      }
      final names = <String>{entry.name, baseName(entry.source.uri)};
      final paths = <String>[
        for (final n in names) ...?byName[n],
      ];
      MediaBinEntry? match;
      for (final path in paths) {
        if (isCancelled?.call() == true || boundDraftId != draft) {
          return canceledResult();
        }
        try {
          final candidate = await probe(path);
          if (isCancelled?.call() == true || boundDraftId != draft) {
            return canceledResult();
          }
          match = const OfflineRelinkService().relink(entry, candidate);
          break;
        } catch (_) {
          // Try the next same-named candidate; never relink on mismatch.
        }
      }
      if (isCancelled?.call() == true || boundDraftId != draft) {
        return canceledResult();
      }
      if (match == null) {
        unresolved.add(entry.id);
      } else {
        final collector = collectMedia ?? mediaCollector;
        final root = projectRoot;
        final effectiveRoot = (root != null && root.trim().isNotEmpty)
            ? root
            : (webLogicalRelativePaths ? draft : null);
        if (collector != null &&
            effectiveRoot != null &&
            effectiveRoot.trim().isNotEmpty) {
          try {
            match = await collector(
              match,
              projectRoot: effectiveRoot,
              isCancelled: () =>
                  (isCancelled?.call() == true) || boundDraftId != draft,
            );
          } catch (_) {
            unresolved.add(entry.id);
            continue;
          }
        }
        if (isCancelled?.call() == true || boundDraftId != draft) {
          return canceledResult();
        }
        replacements[entry.id] = match;
        relinked.add(entry.id);
      }
    }
    return PreparedBatchRelinkOfflineMedia(
      draftId: draft,
      replacements: Map.unmodifiable(replacements),
      report: BatchRelinkReport(
        relinkedIds: List.unmodifiable(relinked),
        unresolvedIds: List.unmodifiable(unresolved),
      ),
    );
  }

  /// Sync commit phase of [batchRelinkOfflineMedia] (one undoable step).
  BatchRelinkReport commitBatchRelinkOfflineMedia(
    PreparedBatchRelinkOfflineMedia prepared,
  ) {
    if (prepared.replacements.isNotEmpty && boundDraftId == prepared.draftId) {
      _pushUndo();
      final changedAssetIds = _changedSourceAssetIds(prepared.replacements);
      _media = [
        for (final e in _media) prepared.replacements[e.id] ?? e,
      ];
      if (changedAssetIds.isNotEmpty) {
        notifyProjectChanged(
          domain: ChangeDomain.sourceMedia,
          affectedClipIds: _clipIdsReferencingAssets(changedAssetIds),
          reason: 'media_batch_relinked:${prepared.report.relinkedIds.length}',
        );
      }
      notifyListeners();
    }
    return prepared.report;
  }

  /// Batch directory relink: for every offline entry, look for a same-named
  /// file among [candidatePaths] (files found in the directory the user picked)
  /// and relink only when identity matches (hash / type / duration).
  /// One undo step. Unmatched entries stay offline and are reported.
  Future<BatchRelinkReport> batchRelinkOfflineMedia({
    required List<String> candidatePaths,
    required MediaProbe probe,
    MediaCollector? collectMedia,
    bool Function()? isCancelled,
  }) async {
    final prepared = await prepareBatchRelinkOfflineMedia(
      candidatePaths: candidatePaths,
      probe: probe,
      collectMedia: collectMedia,
      isCancelled: isCancelled,
    );
    return commitBatchRelinkOfflineMedia(prepared);
  }

  void refreshMediaStatus(List<MediaBinEntry> entries) {
    if (entries.length != _media.length) return;
    if (List.generate(
      entries.length,
      (i) =>
          entries[i].id == _media[i].id &&
          entries[i].offline == _media[i].offline,
    ).every((v) => v)) {
      return;
    }
    _media = List.of(entries);
    notifyListeners();
  }

  void setProxyMode(ProxyMode mode) {
    _pushUndo();
    proxyMode = mode;
    notifyListeners();
  }

  void setPreferProxyForEdit(bool value) {
    preferProxyForEdit = value;
    proxyPlaybackSwitch.preferProxyForEdit = value;
    notifyListeners();
  }

  void setBackgroundSchedulerSimPlaying(bool playing) {
    isPlaying = playing;
    backgroundSchedulerSimPlaying = playing;
    _backgroundSchedulerLastActivityAt = backgroundSchedulerClock().toUtc();
    refreshBackgroundSchedulerStatus();
  }

  void _syncPlaybackToBackgroundScheduler({bool notify = false}) {
    backgroundSchedulerSimPlaying = isPlaying;
    _backgroundSchedulerLastActivityAt = backgroundSchedulerClock().toUtc();
    if (backgroundSchedulerSeeded ||
        backgroundScheduler.snapshot().jobs.isNotEmpty) {
      refreshBackgroundSchedulerStatus(notify: notify);
    }
  }

  /// L3/G56: the playback signal handed to [backgroundScheduler];
  /// always equals the real [isPlaying].
  bool get backgroundSchedulerPlaybackSignal => isPlaying;

  void seedDemoBackgroundSchedulerJobs() {
    final now = backgroundSchedulerClock().toUtc();
    // L3/G56: playback signal is the real transport state only.
    final effectivePlaying = isPlaying;
    backgroundSchedulerSimPlaying = isPlaying;
    final lastActivity = effectivePlaying
        ? now
        : (_backgroundSchedulerLastActivityAt ??
              now.subtract(const Duration(seconds: 30)));
    backgroundScheduler.applySignals(
      SchedulerRuntimeSignals(
        isPlaying: effectivePlaying,
        lastActivityAt: lastActivity,
        now: now,
        batteryLevelPercent: 80,
        isCharging: true,
        thermalState: SchedulerThermalState.nominal,
        availableDiskBudgetBytes: 8 * 1024 * 1024 * 1024,
      ),
    );
    if (!backgroundSchedulerSeeded) {
      backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          fingerprint: 'demo.prerender.dirty.near',
          priority: MediaJobPriority.playheadDirtyPrerender,
          estimatedBytes: 12 * 1024 * 1024,
          distanceToPlayheadMs: 120,
          sourceId: 'workbench-demo',
          metadata: const {'demo': 'true'},
        ),
      );
      backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          fingerprint: 'demo.proxy.selected',
          priority: MediaJobPriority.selectedHighResProxy,
          estimatedBytes: 40 * 1024 * 1024,
          distanceToPlayheadMs: 0,
          sourceId: 'workbench-demo',
          metadata: const {'demo': 'true'},
        ),
      );
      backgroundScheduler.enqueue(
        BackgroundMediaJobRequest(
          fingerprint: 'demo.proxy.project',
          priority: MediaJobPriority.projectBackgroundProxy,
          estimatedBytes: 120 * 1024 * 1024,
          distanceToPlayheadMs: 5000,
          sourceId: 'workbench-demo',
          metadata: const {'demo': 'true'},
        ),
      );
      backgroundSchedulerSeeded = true;
    }
    refreshBackgroundSchedulerStatus();
  }

  /// Ensures [backgroundScheduler] has runtime signals initialized so newly
  /// enqueued tasks can be admitted when not blocked by playback or export.
  void ensureBackgroundSchedulerReady() {
    if (backgroundScheduler.signals == null) {
      final now = backgroundSchedulerClock().toUtc();
      final effectivePlaying = isPlaying;
      backgroundSchedulerSimPlaying = effectivePlaying;
      backgroundScheduler.applySignals(
        SchedulerRuntimeSignals(
          isPlaying: effectivePlaying,
          lastActivityAt: effectivePlaying
              ? now
              : now.subtract(const Duration(seconds: 30)),
          now: now,
          batteryLevelPercent: 80,
          isCharging: true,
          thermalState: SchedulerThermalState.nominal,
          availableDiskBudgetBytes: 8 * 1024 * 1024 * 1024,
        ),
      );
    }
  }

  void refreshBackgroundSchedulerStatus({bool notify = true}) {
    final now = backgroundSchedulerClock().toUtc();
    // L3/G56: playback signal is the real transport state only.
    final effectivePlaying = isPlaying;
    backgroundSchedulerSimPlaying = isPlaying;
    final lastActivity = effectivePlaying
        ? now
        : (_backgroundSchedulerLastActivityAt ??
              now.subtract(const Duration(seconds: 30)));
    final decision = backgroundScheduler.applySignals(
      SchedulerRuntimeSignals(
        isPlaying: effectivePlaying,
        lastActivityAt: lastActivity,
        now: now,
        batteryLevelPercent: 80,
        isCharging: true,
        thermalState: SchedulerThermalState.nominal,
        availableDiskBudgetBytes: 8 * 1024 * 1024 * 1024,
      ),
    );
    for (final reconciler in List.of(_backgroundSchedulerReconcilers)) {
      reconciler();
    }
    final snap = backgroundScheduler.snapshot();
    backgroundSchedulerPendingCount =
        snap.countOf(BackgroundMediaJobStatus.queued) +
        snap.countOf(BackgroundMediaJobStatus.paused);
    backgroundSchedulerRunningCount = snap.countOf(
      BackgroundMediaJobStatus.running,
    );
    final isPaused = decision.isPaused;
    final primaryReason = decision.primaryReason.wireName;
    final pending = backgroundSchedulerPendingCount;
    final running = backgroundSchedulerRunningCount;
    final msg = decision.messageZh;
    _setBackgroundSchedulerNote(
      (loc) => WorkbenchSessionI18n.backgroundSchedulerSummary(
        loc,
        effectivePlaying: effectivePlaying,
        isPaused: isPaused,
        primaryReasonWireName: primaryReason,
        pendingCount: pending,
        runningCount: running,
        decisionMessage: msg,
      ),
    );
    if (notify) {
      notifyListeners();
    }
  }

  ProxyPlaybackDecision currentPlaybackDecision({
    String masterUri = 'master://demo-4k',
  }) {
    return proxyPlaybackSwitch.resolvePathForPlayback(
      masterUri: masterUri,
      proxyUri: highResProxyPath,
      proxyReady: highResProxyReady,
    );
  }

  String exportMasterPath({String masterUri = 'master://demo-4k'}) =>
      proxyPlaybackSwitch.resolvePathForExport(
        masterUri: masterUri,
        proxyUri: highResProxyPath,
      );

  Object? _extractSequenceFileLutFingerprint() {
    final luts = <Object?>[];
    if (_professional.containsKey('fileLut')) {
      luts.add(_professional['fileLut']);
    }
    if (_professional.containsKey('lut')) {
      luts.add(_professional['lut']);
    }
    final nleDoc = _professional['nleDocument'];
    if (nleDoc is Map) {
      bool isLutEffect(Map eff) {
        if (eff['enabled'] == false) return false;
        final type = (eff['type']?.toString() ?? '').toLowerCase();
        return type == 'filelut' ||
            type == 'file_lut' ||
            type == 'lut' ||
            type == 'lut3d' ||
            type.contains('lut');
      }
      final topEffects = nleDoc['effects'];
      if (topEffects is List) {
        for (final eff in topEffects) {
          if (eff is Map && isLutEffect(eff)) {
            luts.add(eff);
          }
        }
      }
      final seqs = nleDoc['sequences'];
      if (seqs is List) {
        for (final seq in seqs) {
          if (seq is Map && seq['effects'] is List) {
            for (final eff in (seq['effects'] as List)) {
              if (eff is Map && isLutEffect(eff)) {
                luts.add(eff);
              }
            }
          }
        }
      }
    }
    return luts.isEmpty ? null : luts;
  }

  Map<String, Object?> _extractVisualProfessionalForClip(String clipId) {
    final out = <String, Object?>{};
    final clipsMap = _professional['clips'];
    if (clipsMap is Map && clipsMap[clipId] != null) {
      out['clip'] = clipsMap[clipId];
    }
    for (final key in const [
      'captions',
      'captionStyle',
      'colorSpace',
      'colorWheels',
      'finisherBake',
      'motion',
      'masks',
      'effects',
    ]) {
      if (_professional.containsKey(key)) {
        out[key] = _professional[key];
      }
    }
    final seqLut = _extractSequenceFileLutFingerprint();
    if (seqLut != null) {
      out['sequenceFileLut'] = seqLut;
    }
    final nleDoc = _professional['nleDocument'];
    if (nleDoc is Map) {
      final documentVisual = <String, Object?>{};
      final effects = nleDoc['effects'];
      final clipEffects = <Object?>[];
      if (effects is List) {
        for (final eff in effects) {
          if (eff is! Map || eff['enabled'] == false) continue;
          final type = (eff['type']?.toString() ?? '').toLowerCase();
          if (type.contains('lut') || type == 'gain') continue;
          final owner = eff['owner'];
          if (owner is Map && owner['kind'] == 'clip') {
            if (owner['id'] == clipId) clipEffects.add(eff);
          } else {
            clipEffects.add(eff);
          }
        }
      }
      if (clipEffects.isNotEmpty) documentVisual['effects'] = clipEffects;
      final seqs = nleDoc['sequences'];
      if (seqs is List) {
        for (final seq in seqs) {
          if (seq is! Map) continue;
          if (nleDoc['rootSequenceId'] != null &&
              seq['id'] != nleDoc['rootSequenceId']) {
            continue;
          }
          final seqEffects = seq['effects'];
          if (seqEffects is List) {
            final visual = [
              for (final eff in seqEffects)
                if (eff is Map &&
                    eff['enabled'] != false &&
                    !(eff['type']?.toString() ?? '').toLowerCase().contains('lut') &&
                    eff['type'] != 'gain')
                  eff,
            ];
            if (visual.isNotEmpty) documentVisual['sequenceEffects'] = visual;
          }
          for (final key in const ['backgroundRGBA', 'canvas', 'workingColor']) {
            if (seq[key] != null) documentVisual[key] = seq[key];
          }
          final tracks = seq['tracks'];
          if (tracks is List) {
            for (final track in tracks) {
              if (track is! Map || track['items'] is! List) continue;
              for (final item in track['items'] as List) {
                if (item is Map && item['id'] == clipId) {
                  final clipVisual = <String, Object?>{
                    for (final key in const [
                      'enabled', 'effectIds', 'timeMap', 'transform',
                      'mask', 'masks', 'opacity', 'crop',
                    ])
                      if (item[key] != null) key: item[key],
                  };
                  documentVisual['clip'] = clipVisual;
                }
              }
            }
          }
        }
      }
      for (final key in const ['captions', 'transitions', 'masks']) {
        final value = nleDoc[key];
        if (value is List && value.isNotEmpty) documentVisual[key] = value;
        if (value is Map && value.isNotEmpty) documentVisual[key] = value;
      }
      if (documentVisual.isNotEmpty) out['nleDocument'] = documentVisual;
    }
    return out;
  }

  /// Build real timeline pre-render segments from current [_clips], preserving
  /// unchanged valid segments and reusing cached fingerprints across Undo/Redo.
  /// Includes visual-affecting [professional] config and sequence fileLut.
  void syncPreRenderSegmentsFromTimeline({bool notify = true}) {
    const planner = TimelinePreRenderPlanner();
    final existingById = {
      for (final seg in preRenderSegments) seg.id: seg,
    };
    for (final seg in preRenderSegments) {
      if (seg.status == TimelinePreRenderStatus.valid) {
        _validPreRenderByFingerprint[seg.contentFingerprint] = seg;
      }
    }

    final sortedClips = List<WorkbenchClip>.of(_clips)
      ..sort((a, b) => a.startUs.compareTo(b.startUs));
    if (sortedClips.isEmpty) {
      preRenderSegments = const [];
      preRenderValidCount = 0;
      preRenderStaleCount = 0;
      _setProxyPrerenderNote(WorkbenchSessionI18n.prerenderEmpty);
      if (notify) {
        notifyListeners();
      }
      return;
    }
    final prefabIds = [for (final p in _appliedPrefabs) p.assetId]..sort();
    final built = <TimelinePreRenderSegment>[];
    for (final clip in sortedClips) {
      final startMs = clip.startUs ~/ 1000;
      final endMs = (clip.endUs ~/ 1000) > startMs
          ? (clip.endUs ~/ 1000)
          : (startMs + 1);
      final visualPro = _extractVisualProfessionalForClip(clip.id);
      final raw = planner.buildSegment(
        id: 'seg-${clip.id}',
        startMs: startMs,
        endMs: endMs,
        content: {
          'clipId': clip.id,
          'trackId': clip.trackId,
          'label': clip.label,
          'assetId': clip.assetId,
          'startUs': clip.startUs,
          'endUs': clip.endUs,
          'rate': clip.rate,
          'gainDb': clip.gainDb,
          'muted': clip.muted,
          'sourceInUs': clip.sourceInUs,
          'previewStrength': previewStrength,
          'prefabs': prefabIds,
          if (visualPro.isNotEmpty) 'professional': jsonEncode(visualPro),
        },
      );
      final prior = existingById[raw.id];
      final cachedByFp = _validPreRenderByFingerprint[raw.contentFingerprint];
      if (prior != null &&
          prior.status == TimelinePreRenderStatus.valid &&
          prior.contentFingerprint == raw.contentFingerprint) {
        built.add(
          raw.copyWith(
            status: TimelinePreRenderStatus.valid,
            cacheUri: prior.cacheUri,
            sizeBytes: prior.sizeBytes,
            lastRenderedAt: prior.lastRenderedAt,
          ),
        );
      } else if (cachedByFp != null) {
        built.add(
          raw.copyWith(
            status: TimelinePreRenderStatus.valid,
            cacheUri: cachedByFp.cacheUri,
            sizeBytes: cachedByFp.sizeBytes,
            lastRenderedAt: cachedByFp.lastRenderedAt,
          ),
        );
      } else {
        built.add(raw);
      }
    }

    final validCount = built
        .where((s) => s.status == TimelinePreRenderStatus.valid)
        .length;
    final staleCount = built.length - validCount;
    preRenderSegments = built;
    preRenderValidCount = validCount;
    preRenderStaleCount = staleCount;
    _setProxyPrerenderNote(
      (loc) => WorkbenchSessionI18n.prerenderTimelineCounts(
        loc,
        validCount: validCount,
        staleCount: staleCount,
      ),
    );
    if (notify) {
      notifyListeners();
    }
  }

  /// Compatibility entry point: now generates real timeline pre-render segments
  /// from [_clips] instead of hardcoded demo segments.
  void seedDemoPreRenderSegments() {
    syncPreRenderSegmentsFromTimeline();
  }

  Future<void> generateDemoHighResProxy() async {
    var sourceForProbe = demoProxySourcePath;
    if (sourceForProbe == null || sourceForProbe.isEmpty) {
      for (final entry in _media) {
        if (entry.type == MediaBinType.video && entry.source.uri.isNotEmpty) {
          sourceForProbe = entry.source.uri;
          break;
        }
      }
    }
    final probe = demoProxyDimensionProbe;
    if (probe != null && sourceForProbe != null && sourceForProbe.isNotEmpty) {
      final size = await probe(sourceForProbe);
      if (size != null && size.width >= 2 && size.height >= 2) {
        demoProxySourceWidth = size.width;
        demoProxySourceHeight = size.height;
      }
    }
    final policy = const HighResProxyPolicy();
    // Design 3.10: product demo generates the proxy720p tier (not quarter for
    // hardcoded 4K). Short side <= 720 returns null and skips.
    final plan = policy.plan(
      sourceHash:
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
      width: demoProxySourceWidth,
      height: demoProxySourceHeight,
      preferredTier: HighResProxyTier.proxy720p,
    );
    lastHighResProxyPlan = plan;
    if (plan == null) {
      // Design 3.10: proxy720p is not generated when source short side <= 720.
      highResProxyReady = false;
      highResProxyPath = null;
      _setProxyPrerenderNote(WorkbenchSessionI18n.proxySkippedShortEdge720);
      notifyListeners();
      return;
    }
    var source = demoProxySourcePath;
    if (source == null || source.isEmpty) {
      for (final entry in _media) {
        if (entry.type == MediaBinType.video && entry.source.uri.isNotEmpty) {
          source = entry.source.uri;
          break;
        }
      }
    }
    if (source == null || source.isEmpty || demoProxyOutputDir.isEmpty) {
      // UI-only path: mark plan ready without IO when no desktop source wired.
      if (proxyTranscoder is UnavailableProxyTranscoder) {
        highResProxyReady = false;
        highResProxyPath = null;
        final unavailable = proxyTranscoder is UnavailableProxyTranscoder;
        _setProxyPrerenderNote(
          (loc) => WorkbenchSessionI18n.proxyPlanBlocked(
            loc,
            tierName: plan.tier.name,
            width: plan.outputWidth,
            height: plan.outputHeight,
            transcoderUnavailable: unavailable,
          ),
        );
        notifyListeners();
        return;
      }
      _setProxyPrerenderNote(WorkbenchSessionI18n.proxyMissingSourcePath);
      notifyListeners();
      return;
    }
    final startGeneration = projectGeneration;
    final startDraftId = boundDraftId;
    final startPlanCacheKey = plan.cacheKey;
    final startProxyFingerprint = backgroundContentFingerprintForKind(
      BackgroundTaskKind.highResProxy,
    );
    final startSourcePath = demoProxySourcePath;
    final runToken = ++_proxyRunToken;
    bool isSameProjectAndRun() =>
        projectGeneration == startGeneration &&
        boundDraftId == startDraftId &&
        _proxyRunToken == runToken;
    bool isCurrentProxyTarget() {
      if (!isSameProjectAndRun()) return false;
      if (lastHighResProxyPlan?.cacheKey != startPlanCacheKey) return false;
      if (demoProxySourcePath != startSourcePath) return false;
      if (backgroundContentFingerprintForKind(BackgroundTaskKind.highResProxy) !=
          startProxyFingerprint) {
        return false;
      }
      final currentPlan = policy.plan(
        sourceHash:
            '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
        width: demoProxySourceWidth,
        height: demoProxySourceHeight,
        preferredTier: HighResProxyTier.proxy720p,
      );
      return currentPlan?.cacheKey == startPlanCacheKey;
    }
    ensureBackgroundSchedulerReady();
    proxyBusy = true;
    _setProxyPrerenderNote((loc) => WorkbenchSessionI18n.proxyGenerating(loc, width: plan.outputWidth, height: plan.outputHeight));
    notifyListeners();
    try {
      final out = '$demoProxyOutputDir/proxy_${plan.cacheKey}.mp4';
      final nowUtc = backgroundSchedulerClock().toUtc();
      final result = await professional.backgroundCoordinator
          .runScheduled<ProxyTranscodeResult>(
            BackgroundMediaJobRequest(
              fingerprint: 'highres-proxy:${plan.cacheKey}',
              priority: MediaJobPriority.projectBackgroundProxy,
              kind: BackgroundTaskKind.highResProxy,
              writeLocks: {'proxy:${plan.cacheKey}'},
              estimatedBytes: 1024 * 1024,
              createdAt: nowUtc,
              metadata: {
                'sourcePath': source,
                'outputPath': out,
                'tier': plan.tier.name,
                'outputWidth': '${plan.outputWidth}',
                'outputHeight': '${plan.outputHeight}',
              },
            ),
            (context) async {
              context.reportIndeterminateProgress(stage: 'transcoding_proxy');
              final r = await proxyTranscoder.transcode(
                sourcePath: source!,
                outputPath: out,
                plan: plan,
                onProgress: (p) =>
                    context.reportProgress(p, stage: 'transcoding_proxy'),
                shouldCancel: () => context.cancellationToken.isCanceled,
              );
              if (!r.cancelled) {
                context.reportProgress(1.0, stage: 'completed');
              }
              return r;
            },
          );
      // R4 §3.4.2 #6: guard late completion against project switch & proxy plan/fingerprint drift.
      if (!isCurrentProxyTarget()) {
        return;
      }
      if (result.cancelled) {
        highResProxyReady = false;
        _setProxyPrerenderNote(WorkbenchSessionI18n.proxyCanceled);
      } else {
        highResProxyReady = true;
        highResProxyPath = result.outputPath;
        _setProxyPrerenderNote(
          (loc) => WorkbenchSessionI18n.proxyReady(
            loc,
            width: result.outputWidth,
            height: result.outputHeight,
            cacheHit: result.cacheHit,
          ),
        );
      }
    } on ScheduledTaskCanceledException {
      if (!isCurrentProxyTarget()) {
        return;
      }
      highResProxyReady = false;
      _setProxyPrerenderNote(WorkbenchSessionI18n.proxyCanceled);
    } catch (e) {
      if (!isCurrentProxyTarget()) {
        return;
      }
      highResProxyReady = false;
      final errText = '$e'; _setProxyPrerenderNote((loc) => WorkbenchSessionI18n.proxyFailed(loc, errText));
    } finally {
      if (isSameProjectAndRun()) {
        proxyBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> runDirtyPreRenders() async {
    if (preRenderSegments.isEmpty) {
      preRenderValidCount = 0;
      preRenderStaleCount = 0;
      _setProxyPrerenderNote(WorkbenchSessionI18n.prerenderEmpty);
      notifyListeners();
      return;
    }
    const planner = TimelinePreRenderPlanner();
    final plan = planner.plan(
      desired: preRenderSegments,
      existing: preRenderSegments,
      playheadMs: playheadUs ~/ 1000,
    );
    preRenderValidCount = plan.validCount;
    preRenderStaleCount = plan.staleCount;
    if (plan.renderOrderIds.isEmpty) {
      _setProxyPrerenderNote(WorkbenchSessionI18n.prerenderAllReusable);
      notifyListeners();
      return;
    }
    if (preRenderExecutor is UnavailablePreRenderExecutor ||
        demoPreRenderSourcePath == null ||
        demoPreRenderSourcePath!.isEmpty ||
        demoPreRenderOutputDir.isEmpty) {
      // D7 / P-026: honest status — never forge valid/mem:// or 2048 bytes.
      final execUnavailable = preRenderExecutor is UnavailablePreRenderExecutor;
      final missingSrc =
          demoPreRenderSourcePath == null || demoPreRenderSourcePath!.isEmpty;
      final reason = WorkbenchSessionI18n.prerenderUnavailableReason(
        _activeLocale,
        executorUnavailable: execUnavailable,
        missingSourcePath: missingSrc,
      );
      final next = <TimelinePreRenderSegment>[];
      for (final s in plan.segments) {
        if (plan.renderOrderIds.contains(s.id)) {
          next.add(
            s.copyWith(
              status: TimelinePreRenderStatus.stale,
              cacheUri: '',
              sizeBytes: 0,
              errorMessage: reason,
            ),
          );
        } else {
          next.add(s);
        }
      }
      preRenderSegments = next;
      preRenderValidCount = next
          .where((s) => s.status == TimelinePreRenderStatus.valid)
          .length;
      preRenderStaleCount = next
          .where(
            (s) =>
                s.status == TimelinePreRenderStatus.stale ||
                s.status == TimelinePreRenderStatus.failed,
          )
          .length;
      _setProxyPrerenderNote((loc) => WorkbenchSessionI18n.prerenderNotRun(loc, executorUnavailable: execUnavailable, missingSourcePath: missingSrc));
      notifyListeners();
      return;
    }
    final startGeneration = projectGeneration;
    final startDraftId = boundDraftId;
    final runToken = ++_prerenderRunToken;
    bool isSameProjectAndRun() =>
        projectGeneration == startGeneration &&
        boundDraftId == startDraftId &&
        _prerenderRunToken == runToken;
    ensureBackgroundSchedulerReady();
    prerenderBusy = true;
    final dirtyCount = plan.renderOrderIds.length; _setProxyPrerenderNote((loc) => WorkbenchSessionI18n.prerenderRunning(loc, dirtyCount));
    notifyListeners();
    try {
      final byId = {for (final s in plan.segments) s.id: s};
      for (final segId in plan.renderOrderIds) {
        if (projectGeneration != startGeneration || boundDraftId != startDraftId) {
          return;
        }
        final s = byId[segId];
        if (s == null) continue;
        final out = '$demoPreRenderOutputDir/prerender_${s.id}.mp4';
        final nowUtc = backgroundSchedulerClock().toUtc();
        final result = await professional.backgroundCoordinator
            .runScheduled<PreRenderExecuteResult>(
              BackgroundMediaJobRequest(
                fingerprint: 'prerender:${s.id}:${s.contentFingerprint}',
                priority: MediaJobPriority.playheadDirtyPrerender,
                kind: BackgroundTaskKind.smartPreRender,
                writeLocks: {'prerender:${s.id}'},
                distanceToPlayheadMs: (s.startMs - (playheadUs ~/ 1000)).abs(),
                estimatedBytes: 2 * 1024 * 1024,
                createdAt: nowUtc,
                metadata: {
                  'segmentId': s.id,
                  'contentFingerprint': s.contentFingerprint,
                  'prerenderScope': 'video',
                  'sourcePath': demoPreRenderSourcePath!,
                  'outputPath': out,
                },
              ),
              (context) async {
                context.reportIndeterminateProgress(stage: 'prerendering_segment');
                final r = await preRenderExecutor.renderSegment(
                  sourcePath: demoPreRenderSourcePath!,
                  segment: s,
                  outputPath: out,
                  onProgress: (p) =>
                      context.reportProgress(p, stage: 'prerendering_segment'),
                  shouldCancel: () => context.cancellationToken.isCanceled,
                );
                if (!r.cancelled) {
                  context.reportProgress(1.0, stage: 'completed');
                }
                return r;
              },
            );
        // R4 §3.4.2 #6: guard late completion against project switch & fingerprint drift.
        if (projectGeneration != startGeneration || boundDraftId != startDraftId) {
          return;
        }
        final updatedSeg = result.cancelled
            ? s.copyWith(
                status: TimelinePreRenderStatus.stale,
                errorMessage: 'cancelled',
              )
            : s.copyWith(
                status: TimelinePreRenderStatus.valid,
                cacheUri: result.outputPath,
                sizeBytes: result.sizeBytes,
                lastRenderedAt: DateTime.now().toUtc(),
                errorMessage: '',
              );
        if (updatedSeg.status == TimelinePreRenderStatus.valid) {
          _validPreRenderByFingerprint[updatedSeg.contentFingerprint] =
              updatedSeg;
        }
        preRenderSegments = [
          for (final currentSeg in preRenderSegments)
            if (currentSeg.id == s.id &&
                currentSeg.contentFingerprint == s.contentFingerprint)
              updatedSeg
            else
              currentSeg,
        ];
        preRenderValidCount = preRenderSegments
            .where((seg) => seg.status == TimelinePreRenderStatus.valid)
            .length;
        preRenderStaleCount = preRenderSegments
            .where(
              (seg) =>
                  seg.status == TimelinePreRenderStatus.stale ||
                  seg.status == TimelinePreRenderStatus.failed,
            )
            .length;
      }
      if (projectGeneration != startGeneration || boundDraftId != startDraftId) {
        return;
      }
      final vCount = preRenderValidCount;
      final sCount = preRenderStaleCount;
      _setProxyPrerenderNote(
        (loc) => WorkbenchSessionI18n.prerenderDone(
          loc,
          validCount: vCount,
          staleCount: sCount,
        ),
      );
    } on ScheduledTaskCanceledException {
      if (projectGeneration != startGeneration || boundDraftId != startDraftId) {
        return;
      }
      _setProxyPrerenderNote(WorkbenchSessionI18n.prerenderCanceled);
    } catch (e) {
      if (projectGeneration != startGeneration || boundDraftId != startDraftId) {
        return;
      }
      final errText = '$e'; _setProxyPrerenderNote((loc) => WorkbenchSessionI18n.prerenderFailed(loc, errText));
    } finally {
      if (isSameProjectAndRun()) {
        prerenderBusy = false;
        notifyListeners();
      }
    }
  }

  int playheadUs = 0;

  StudioOsClipboardAdapter osClipboardAdapter;
  String? _osClipboardStatus;
  String? _osClipboardErrorCode;
  bool _osClipboardBusy = false;
  int _clipboardClearEpoch = 0;

  String? get osClipboardStatus => _osClipboardStatus;
  String? get osClipboardErrorCode => _osClipboardErrorCode;
  bool get isOsClipboardBusy => _osClipboardBusy;
  int get clipboardClearEpoch => _clipboardClearEpoch;

  WorkbenchSessionClipboard? _clipboard;
  int _clipboardCopySeq = 0;

  /// Current in-memory session clipboard snapshot, or null when empty.
  WorkbenchSessionClipboard? get clipboard => _clipboard;

  /// True when a session clipboard exists and belongs to the bound draft.
  bool get hasClipboard =>
      _clipboard != null && _clipboard!.draftId == boundDraftId;

  /// Copies currently selected clips into the in-memory session clipboard.
  /// Does not mutate timeline, revision, undo stack, or OS clipboard.
  bool copySelectedClipsToClipboard() {
    final ids = [for (final c in selected) c.id];
    if (ids.isEmpty) {
      _setEditMessage(WorkbenchSessionI18n.noSelectedClipsToCopy);
      notifyListeners();
      return false;
    }
    try {
      final payload = doc.buildClipboard(professional.nleDocument, ids);
      final byId = {for (final c in _clips) c.id: c};
      final audioMap = <String, ({double gainDb, bool muted})>{};
      for (final srcId in payload.clipIds) {
        final clip = byId[srcId];
        if (clip == null) {
          _setEditMessage(WorkbenchSessionI18n.copyFailedSourceNotInSession);
          notifyListeners();
          return false;
        }
        audioMap[srcId] = (gainDb: clip.gainDb, muted: clip.muted);
      }
      _clipboardCopySeq += 1;
      _clipboard = WorkbenchSessionClipboard(
        payload: payload,
        draftId: boundDraftId,
        copySequence: _clipboardCopySeq,
        clipAudioBySourceId: audioMap,
      );
      final n = payload.clipIds.length; _setEditMessage((loc) => WorkbenchSessionI18n.copiedToSessionClipboard(loc, n));
      notifyListeners();
      return true;
    } on StudioException catch (e) {
      final code = e.code; _setEditMessage((loc) => WorkbenchSessionI18n.copyRejected(loc, code));
      notifyListeners();
      return false;
    } catch (e) {
      final err = '$e'; _setEditMessage((loc) => WorkbenchSessionI18n.copyFailed(loc, err));
      notifyListeners();
      return false;
    }
  }

  /// Clears the in-memory session clipboard without touching undo history.
  void clearClipboard() {
    _osClipboardStatus = null;
    _osClipboardErrorCode = null;
    _clipboard = null;
    _clipboardClearEpoch += 1;
    notifyListeners();
  }

  /// Pastes the current session clipboard at [playheadUs] as a single undo step.
  bool pasteClipboardAtPlayhead({String mode = 'reject'}) {
    final snap = _clipboard;
    if (snap == null || snap.draftId != boundDraftId) {
      _setEditMessage(WorkbenchSessionI18n.sessionClipboardEmpty);
      notifyListeners();
      return false;
    }
    final at = doc.Q(BigInt.from(playheadUs), BigInt.from(1000000));
    final outcome = professional.applyDocumentEditOperation(
      doc.PasteClips(snap.payload, at: at, mode: mode),
      okMessage: WorkbenchSessionI18n.pastedClipboardClips(_activeLocale),
      idPrefix: 'pro-paste',
    );
    return outcome.ok;
  }

  Set<String> _existingNleClipIds() {
    final ids = <String>{};
    final raw = professional.nleDocument.toJson();
    final sequences = raw['sequences'];
    if (sequences is! List || sequences.isEmpty) return ids;
    final rootSeq = sequences.first;
    if (rootSeq is! Map) return ids;
    final tracks = rootSeq['tracks'];
    if (tracks is! List) return ids;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is Map) {
          final id = item['id'];
          if (id is String && id.isNotEmpty) {
            ids.add(id);
          }
        }
      }
    }
    return ids;
  }

  String _osClipboardErrorMessage(String? code, String? fallback) {
    switch (code) {
      default:
        return WorkbenchSessionI18n.osClipboardError(
          _activeLocale,
          code: code,
          fallback: fallback,
        );
    }
  }

  /// Copies selected clips into the session clipboard and writes a same-project
  /// `studio.clip.v1` envelope to the OS clipboard.
  Future<bool> copySelectedClipsToOsClipboard({bool gestureActive = false}) async {
    if (gestureActive) {
      _osClipboardErrorCode = 'GESTURE_IN_PROGRESS';
      _osClipboardStatus =
          'Cannot access OS clipboard while a timeline gesture is active.';
      _setEditMessage(WorkbenchSessionI18n.osClipboardWriteBlockedGesture);
      notifyListeners();
      return false;
    }
    if (_osClipboardBusy) {
      _osClipboardErrorCode = 'OS_CLIPBOARD_BUSY';
      _setEditMessage((loc) => WorkbenchSessionI18n.osClipboardError(loc, code: 'OS_CLIPBOARD_BUSY'));
      notifyListeners();
      return false;
    }
    final startDraftId = boundDraftId;
    final startGeneration = projectGeneration;
    final startClearEpoch = _clipboardClearEpoch;
    if (!copySelectedClipsToClipboard()) {
      _osClipboardErrorCode = null;
      notifyListeners();
      return false;
    }
    final snap = _clipboard!;
    _osClipboardBusy = true;
    final StudioOsClipboardResult result;
    try {
      result = await StudioOsClipboardController(
        adapter: osClipboardAdapter,
      ).copyClips(
        projectId: snap.payload.projectId,
        clipIds: snap.payload.clipIds,
        payloadHash: snap.payload.hash,
        gestureActive: false,
      );
    } finally {
      _osClipboardBusy = false;
    }
    final currentSnap = _clipboard;
    final isSameSnap =
        identical(currentSnap, snap) ||
        (currentSnap != null &&
            currentSnap.copySequence == snap.copySequence &&
            currentSnap.draftId == snap.draftId);
    if (boundDraftId != startDraftId ||
        projectGeneration != startGeneration ||
        _clipboardClearEpoch != startClearEpoch ||
        !isSameSnap) {
      return false;
    }
    if (result.isOk) {
      _osClipboardErrorCode = null;
      _osClipboardStatus = result.message;
      final n = snap.payload.clipIds.length; _setEditMessage((loc) => WorkbenchSessionI18n.copiedToSessionAndOsClipboard(loc, n));
      notifyListeners();
      return true;
    }
    _osClipboardErrorCode = result.errorCode;
    _osClipboardStatus = result.message;
    final ec = result.errorCode; _setEditMessage((loc) => WorkbenchSessionI18n.copiedSessionOsWriteDenied(loc, ec));
    notifyListeners();
    return false;
  }

  /// Reads and validates a `studio.clip.v1` envelope from the OS clipboard,
  /// then pastes the matching in-memory session clip package at [playheadUs].
  Future<bool> pasteClipsFromOsClipboard({
    String mode = 'reject',
    bool gestureActive = false,
    bool Function()? isGestureActive,
  }) async {
    if (gestureActive || (isGestureActive?.call() ?? false)) {
      _osClipboardErrorCode = 'GESTURE_IN_PROGRESS';
      _osClipboardStatus =
          'Cannot access OS clipboard while a timeline gesture is active.';
      _setEditMessage((loc) => WorkbenchSessionI18n.osClipboardError(loc, code: 'GESTURE_IN_PROGRESS'));
      notifyListeners();
      return false;
    }
    if (_osClipboardBusy) {
      _osClipboardErrorCode = 'OS_CLIPBOARD_BUSY';
      _setEditMessage((loc) => WorkbenchSessionI18n.osClipboardError(loc, code: 'OS_CLIPBOARD_BUSY'));
      notifyListeners();
      return false;
    }
    final startDraftId = boundDraftId;
    final startGeneration = projectGeneration;
    final startClearEpoch = _clipboardClearEpoch;
    final startProjectId = professional.nleDocument.projectId;
    final startExistingIds = _existingNleClipIds();
    final startSnap = _clipboard;
    final expectedHash =
        (startSnap != null && startSnap.draftId == startDraftId)
            ? startSnap.payload.hash
            : null;
    _osClipboardBusy = true;
    final StudioOsClipboardResult result;
    try {
      result = await StudioOsClipboardController(
        adapter: osClipboardAdapter,
      ).readClipsForPaste(
        currentProjectId: startProjectId,
        existingClipIds: startExistingIds,
        expectedPayloadHash: expectedHash,
        gestureActive: false,
      );
    } finally {
      _osClipboardBusy = false;
    }
    if (boundDraftId != startDraftId ||
        projectGeneration != startGeneration ||
        _clipboardClearEpoch != startClearEpoch) {
      return false;
    }
    if (startSnap != null) {
      final currentSnap = _clipboard;
      final isSameSnap =
          identical(currentSnap, startSnap) ||
          (currentSnap != null &&
              currentSnap.copySequence == startSnap.copySequence &&
              currentSnap.draftId == startSnap.draftId);
      if (!isSameSnap) {
        return false;
      }
    }
    if (isGestureActive?.call() ?? false) {
      _osClipboardErrorCode = 'GESTURE_IN_PROGRESS';
      _osClipboardStatus =
          'Cannot access OS clipboard while a timeline gesture is active.';
      _setEditMessage((loc) => WorkbenchSessionI18n.osClipboardError(loc, code: 'GESTURE_IN_PROGRESS'));
      notifyListeners();
      return false;
    }
    if (!result.isOk) {
      _osClipboardErrorCode = result.errorCode;
      _osClipboardStatus = result.message;
      editMessage = _osClipboardErrorMessage(result.errorCode, result.message);
      notifyListeners();
      return false;
    }
    final currentSnap = _clipboard;
    final envelopeHash = result.envelope?.payloadHash;
    if (currentSnap == null ||
        currentSnap.draftId != startDraftId ||
        envelopeHash == null ||
        currentSnap.payload.hash != envelopeHash) {
      _osClipboardErrorCode = 'OS_CLIPBOARD_PAYLOAD_INVALID';
      _osClipboardStatus =
          'OS clipboard payloadHash does not match the session clip package.';
      _setEditMessage((loc) => WorkbenchSessionI18n.osClipboardError(loc, code: 'OS_CLIPBOARD_PAYLOAD_INVALID'));
      notifyListeners();
      return false;
    }
    final pasted = pasteClipboardAtPlayhead(mode: mode);
    if (pasted) {
      _osClipboardErrorCode = null;
      _osClipboardStatus = result.message;
      notifyListeners();
      return true;
    }
    return false;
  }
  List<int> markers = [];
  bool snapping = true;
  X56LocalizedText? _editMessageLocalized;
  String? _editMessageRaw;
  String? get editMessage => _editMessageLocalized != null
      ? _editMessageLocalized!(_activeLocale)
      : _editMessageRaw;
  set editMessage(String? value) {
    _editMessageLocalized = null;
    _editMessageRaw = value;
  }
  void _setEditMessage(X56LocalizedText fn) {
    _editMessageLocalized = fn;
    _editMessageRaw = null;
  }
  String? localizedEditMessage(StudioUiLocale locale) =>
      _editMessageLocalized != null
      ? _editMessageLocalized!(locale)
      : _editMessageRaw;
  List<AdmittedKeyframeMark> keyframes = const [];
  double previewValue(AdmittedKeyframeChannel channel) =>
      interpolateAdmittedKeyframes(
        marks: keyframes.where((m) => m.channel == channel).toList(),
        timeSeconds: playheadUs / 1e6,
        defaultValue: channel == AdmittedKeyframeChannel.gain ? 0 : 1,
      );
  void setKeyframe(AdmittedKeyframeChannel channel, double value) {
    if (!value.isFinite) return;
    _pushUndo();
    final time = playheadUs / 1e6;
    keyframes = [
      ...keyframes.where((m) => m.channel != channel || m.timeSeconds != time),
      AdmittedKeyframeMark(channel: channel, timeSeconds: time, value: value),
    ];
    notifyListeners();
  }

  double previewStrength = 1;
  void setPreviewStrength(double value) {
    if (!value.isFinite) return;
    _pushUndo();
    previewStrength = value.clamp(0, 1);
    notifyListeners();
  }

  int? inPointUs;
  int? outPointUs;
  bool isPlaying = false;
  int shuttleRate = 0;

  /// Set by [scrubTo] when the playhead drag started while playing.
  /// The monitor consumes it: native pause, then seek. Not a stop.
  bool pauseProgramAudioBeforeSeek = false;

  /// Discrete J-K-L HUD rates: -2, -1, 0, 1, 2 (does not climb to ±8).
  static const List<int> kShuttleHudRates = [-2, -1, 0, 1, 2];

  /// Target preview FPS for the playback performance HUD (≈ frameDurationUs).
  int previewTargetFps = 30;

  /// Phase 11.02 — frame budget + multitrack prefetch (Web-safe).
  final PlaybackFrameBudgetEngine playbackBudgetEngine =
      PlaybackFrameBudgetEngine();
  final MultiTrackFramePrefetcher playbackPrefetcher =
      MultiTrackFramePrefetcher();
  AdaptivePreviewQuality playbackPreviewQuality = AdaptivePreviewQuality.full;
  int playbackPrefetchCount = 0;
  int playbackDroppedStreak = 0;
  bool playbackShouldSkip = false;
  X56LocalizedText? _playbackBudgetNoteLocalized;
  String? _playbackBudgetNoteRaw;
  String? get playbackBudgetNote => _playbackBudgetNoteLocalized != null
      ? _playbackBudgetNoteLocalized!(_activeLocale)
      : _playbackBudgetNoteRaw;
  set playbackBudgetNote(String? value) {
    _playbackBudgetNoteLocalized = null;
    _playbackBudgetNoteRaw = value;
  }
  void _setPlaybackBudgetNote(X56LocalizedText fn) {
    _playbackBudgetNoteLocalized = fn;
    _playbackBudgetNoteRaw = null;
  }
  String? localizedPlaybackBudgetNote(StudioUiLocale locale) =>
      _playbackBudgetNoteLocalized != null
      ? _playbackBudgetNoteLocalized!(locale)
      : _playbackBudgetNoteRaw;

  static const List<int> kPreviewTargetFpsChoices = [24, 25, 30, 60];

  void setPreviewTargetFps(int fps) {
    if (!kPreviewTargetFpsChoices.contains(fps)) return;
    previewTargetFps = fps;
    playbackBudgetEngine.setTargetFramesPerSecond(fps);
    refreshPlaybackBudget();
  }

  void setShuttleRateHud(int rate) {
    var next = rate;
    if (!kShuttleHudRates.contains(next)) {
      next = kShuttleHudRates.reduce(
        (a, b) => (a - rate).abs() <= (b - rate).abs() ? a : b,
      );
    }
    shuttleRate = next;
    isPlaying = next != 0;
    _syncPlaybackToBackgroundScheduler();
    refreshPlaybackBudget();
  }

  /// L3/G56: real monitor composite-duration samples (never synthetic).
  final List<PlaybackFrameSample> _compositeSamples = <PlaybackFrameSample>[];

  /// Samples recorded while the transport was actually playing. Only these
  /// drive adaptive quality: a paused first-open / scrub composite (cold
  /// caches, JIT) is a real duration for the HUD but is not a playback drop,
  /// so paused preview and scrub keep full-resolution program frames.
  final List<PlaybackFrameSample> _playbackCompositeSamples =
      <PlaybackFrameSample>[];
  int playbackDroppedDeliveryFramesTotal = 0;
  double? playbackLastCompositeMs;
  static const int _maxCompositeSamples = 120;

  int get playbackCompositeSampleCount => _compositeSamples.length;

  bool _budgetOnlyNotification = false;

  /// True while the latest [notifyListeners] came only from recording a real
  /// composite sample, so the monitor does not recompose because of it.
  bool get budgetOnlyNotification => _budgetOnlyNotification;

  /// Record one REAL composite duration measured by the program monitor.
  void recordCompositeDurationSample({
    required int frameIndex,
    required int durationUs,
    required int droppedDeliveryFrames,
  }) {
    final ms = durationUs < 0 ? 0.0 : durationUs / 1000.0;
    playbackLastCompositeMs = ms;
    if (droppedDeliveryFrames > 0) {
      playbackDroppedDeliveryFramesTotal += droppedDeliveryFrames;
    }
    _compositeSamples.add(
      PlaybackFrameSample(
        frameIndex: frameIndex < 0 ? 0 : frameIndex,
        frameTimeMs: ms,
        dropped: droppedDeliveryFrames > 0 ? true : null,
        activeOverlayTracks: 1,
        hasPrerenderCache: preRenderValidCount > 0,
        hasProxySource: highResProxyReady,
        playbackRate: shuttleRate == 0 ? 1.0 : shuttleRate.toDouble(),
      ),
    );
    if (_compositeSamples.length > _maxCompositeSamples) {
      _compositeSamples.removeAt(0);
    }
    if (isPlaying) {
      _playbackCompositeSamples.add(_compositeSamples.last);
      if (_playbackCompositeSamples.length > _maxCompositeSamples) {
        _playbackCompositeSamples.removeAt(0);
      }
    }
    _budgetOnlyNotification = true;
    try {
      refreshPlaybackBudget();
    } finally {
      _budgetOnlyNotification = false;
    }
  }

  /// Re-run the budget engine and prefetcher over the REAL composite-duration
  /// samples recorded by the program monitor (L3/G56). No fixed 8 ms / 80 ms
  /// synthetic samples are injected; with no samples the HUD says so.
  void refreshPlaybackBudget({bool notify = true}) {
    playbackBudgetEngine.setTargetFramesPerSecond(previewTargetFps);
    playbackBudgetEngine.reset();
    final rate = shuttleRate.toDouble();
    PlaybackFrameDecision? last;
    for (final sample in _playbackCompositeSamples) {
      last = playbackBudgetEngine.recordFrame(sample);
    }
    playbackPreviewQuality = playbackBudgetEngine.quality;
    playbackDroppedStreak = playbackBudgetEngine
        .snapshot()
        .consecutiveDroppedFrames;
    playbackShouldSkip = last?.shouldDropFrame ?? false;
    final playheadFrame = (playheadUs / frameDurationUs).round().clamp(
      0,
      1 << 20,
    );
    final quality = playbackPreviewQuality;
    final plan = playbackPrefetcher.plan(
      playheadFrame: playheadFrame,
      playbackRate: rate,
      tracks: [
        PrefetchTrackSpec(
          trackId: 'V1',
          startFrame: 0,
          endFrame: 300,
          bytesPerFullQualityFrame: 2 * 1024 * 1024,
          quality: quality,
          hasPrerenderCache: preRenderValidCount > 0,
          hasProxySource: highResProxyReady,
        ),
        PrefetchTrackSpec(
          trackId: 'A1',
          kind: PrefetchTrackKind.audio,
          startFrame: 0,
          endFrame: 300,
          bytesPerFullQualityFrame: 8 * 1024,
          quality: quality,
        ),
      ],
      memoryBudgetBytes: 64 * 1024 * 1024,
      qualityOverride: quality,
    );
    playbackPrefetchCount = plan.entries.length;
    if (_compositeSamples.isEmpty) {
      final lookahead = plan.entries.length; _setPlaybackBudgetNote((loc) => WorkbenchSessionI18n.playbackBudgetNoSamples(loc, lookahead));
    } else {
      final lastMs = playbackLastCompositeMs ?? 0;
      final qWire = quality.wireName;
      final streak = playbackDroppedStreak;
      final totalDropped = playbackDroppedDeliveryFramesTotal;
      final sampleCount = _compositeSamples.length;
      final shouldSkip = playbackShouldSkip;
      final lookahead = plan.entries.length;
      _setPlaybackBudgetNote(
        (loc) => WorkbenchSessionI18n.playbackBudgetSummary(
          loc,
          qualityWireName: qWire,
          droppedStreak: streak,
          droppedDeliveryTotal: totalDropped,
          lastMs: lastMs,
          sampleCount: sampleCount,
          shouldSkip: shouldSkip,
          lookaheadCount: lookahead,
        ),
      );
    }
    if (notify) notifyListeners();
  }

  /// L3/G56 rules 2/3: post-composite proportional display downscale only.
  /// Returns 0 for full resolution. Never changes effect evaluation and never
  /// affects export (export always encodes the master program frame).
  int monitorDisplayMaxLongEdge({required int fullLongEdge}) {
    if (fullLongEdge <= 1) return 0;
    var edge = 0;
    final decision = currentPlaybackDecision();
    if (decision.usingProxy) {
      edge = fullLongEdge ~/ 2;
    }
    var qDiv = 1;
    switch (playbackPreviewQuality) {
      case AdaptivePreviewQuality.full:
        qDiv = 1;
      case AdaptivePreviewQuality.half:
        qDiv = 2;
      case AdaptivePreviewQuality.quarter:
        qDiv = 4;
      case AdaptivePreviewQuality.draft:
        qDiv = 8;
    }
    if (qDiv > 1) {
      final qEdge = fullLongEdge ~/ qDiv;
      edge = edge == 0 ? qEdge : (qEdge < edge ? qEdge : edge);
    }
    if (edge <= 0 || edge >= fullLongEdge) return 0;
    return edge;
  }

  /// L3/G56 HUD label for the playback picture source (inline, no dialog).
  String get playbackSourceHudLabel {
    final decision = currentPlaybackDecision();
    if (decision.usingProxy) {
      return WorkbenchSessionI18n.playbackSourceProxy(_activeLocale);
    }
    if (decision.fellBackToMaster) {
      return WorkbenchSessionI18n.playbackSourceMasterFallback(_activeLocale);
    }
    return WorkbenchSessionI18n.playbackSourceMaster(_activeLocale);
  }

  /// L3/G56 rule 4: a pre-rendered frame may be shown only when its segment is
  /// valid and its content fingerprint equals the current timeline content.
  bool canDisplayPreRenderedFrame({
    required String segmentId,
    required String renderedContentFingerprint,
  }) {
    for (final seg in preRenderSegments) {
      if (seg.id != segmentId) continue;
      return seg.status == TimelinePreRenderStatus.valid &&
          seg.contentFingerprint == renderedContentFingerprint;
    }
    return false;
  }

  /// L3b: while playing at a J-K-L shuttle rate other than 1x (reverse
  /// -1x/-2x or fast-forward >= 2x), program audio is silenced; the shuttle
  /// is picture-only. 1x playback and the paused state (0) keep the normal
  /// audio transport.
  bool get shuttleSilencesProgramAudio =>
      isPlaying && shuttleRate != 0 && shuttleRate != 1;

  /// L3b (audio review R1 Q2): non-1x J-K-L shuttle is picture-only and
  /// program audio is paused until the transport returns to 1x. Covers both
  /// reverse (< 0, including -1x) and fast-forward (>= 2x). Inline, no dialog.
  String get shuttlePictureOnlyHudNote {
    if (shuttleRate == 0 || shuttleRate == 1) return '';
    if (shuttleRate < 0) {
      return WorkbenchSessionI18n.shuttleAudioMutedReverse(_activeLocale);
    }
    return WorkbenchSessionI18n.shuttleAudioMutedForward(_activeLocale);
  }

  String get shuttleRateHudLabel {
    if (shuttleRate == 0) return WorkbenchSessionI18n.shuttlePaused(_activeLocale);
    final sign = shuttleRate < 0 ? '-' : '';
    return '$sign${shuttleRate.abs()}x';
  }

  double get preRenderHitRate {
    final total = preRenderValidCount + preRenderStaleCount;
    if (total <= 0) return 0;
    return preRenderValidCount / total;
  }

  double zoom = 1;
  double scrollOffset = 0;
  double leftFraction = defaultLeftFraction;
  double rightFraction = defaultRightFraction;
  double timelineFraction = defaultTimelineFraction;
  bool cheatsheetOpen = false;
  bool settingsOpen = false;
  bool leftCollapsed = false;
  StudioFeatureEntry? drawerTool;
  StudioFeatureEntry? settingsEntry;
  int saveCount = 0;
  int exportCount = 0;
  WorkbenchRightRailKind rightRail = WorkbenchRightRailKind.tools;
  bool exportRailShowDeliveryHost = false;
  int leftMediaTabIndex = 0;
  final Set<String> staleExportJobIds = {};
  bool exportRangeWholeSequence = true;
  bool captionBurnEnabled = false;
  bool exportCaptionsHaveMotion = false;
  bool captionBurnExecutionWired = false;
  bool captionBurnWebLibassMissing = false;
  String? contextMenuForClip;
  String? contextMenuForDraft;

  List<WorkbenchClip> get clips => List.unmodifiable(_clips);
  List<WorkbenchTrack> get tracks => List.unmodifiable(_tracks);
  List<AppliedPrefab> get appliedPrefabs => List.unmodifiable(_appliedPrefabs);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  int get undoDepth => _undo.length;
  int get redoDepth => _redo.length;

  /// Current active index in [historyTimelineEntries].
  int get currentHistoryIndex => _undo.length;

  /// Chronological editing history entries: undo steps (0..undoDepth-1),
  /// current state (undoDepth), and redo steps (undoDepth+1..undoDepth+redoDepth).
  List<WorkbenchHistoryStep> get historyTimelineEntries {
    final entries = <WorkbenchHistoryStep>[];
    for (var i = 0; i < _undo.length; i++) {
      final snap = _undo[i];
      final action = snap.actionLabel?.trim();
      final counts = WorkbenchSessionI18n.historyCounts(_activeLocale, clips: snap.clips.length, tracks: snap.tracks.length);
      entries.add(
        WorkbenchHistoryStep(
          index: i,
          label: (action != null && action.isNotEmpty)
              ? '$action（$counts）'
              : WorkbenchSessionI18n.undoStepLabel(_activeLocale, index: i + 1, counts: counts),
          isCurrent: false,
          isRedo: false,
          clipCount: snap.clips.length,
          trackCount: snap.tracks.length,
        ),
      );
    }
    final trimmedMessage = editMessage?.trim();
    final currentLabel =
        (trimmedMessage != null && trimmedMessage.isNotEmpty)
            ? trimmedMessage
            : WorkbenchSessionI18n.currentHistoryState(_activeLocale);
    entries.add(
      WorkbenchHistoryStep(
        index: _undo.length,
        label: currentLabel,
        isCurrent: true,
        isRedo: false,
        clipCount: _clips.length,
        trackCount: _tracks.length,
      ),
    );
    var redoStepNumber = 1;
    for (var i = _redo.length - 1; i >= 0; i--) {
      final snap = _redo[i];
      final action = snap.actionLabel?.trim();
      final counts = WorkbenchSessionI18n.historyCounts(_activeLocale, clips: snap.clips.length, tracks: snap.tracks.length);
      entries.add(
        WorkbenchHistoryStep(
          index: _undo.length + redoStepNumber,
          label: (action != null && action.isNotEmpty)
              ? WorkbenchSessionI18n.redoNamedStepLabel(
                  _activeLocale,
                  action: action,
                  counts: counts,
                )
              : WorkbenchSessionI18n.redoStepLabel(
                  _activeLocale,
                  stepNumber: redoStepNumber,
                  counts: counts,
                ),
          isCurrent: false,
          isRedo: true,
          clipCount: snap.clips.length,
          trackCount: snap.tracks.length,
        ),
      );
      redoStepNumber++;
    }
    return List<WorkbenchHistoryStep>.unmodifiable(entries);
  }

  /// Jumps directly to [targetIndex] in [historyTimelineEntries] by replaying
  /// existing [undo] / [redo] transactions. Fails closed during an active
  /// panel edit session or out-of-range / no-op target indices.
  bool jumpToHistoryIndex(int targetIndex) {
    if (_panelSession != null ||
        targetIndex < 0 ||
        targetIndex > _undo.length + _redo.length ||
        targetIndex == _undo.length) {
      return false;
    }
    if (targetIndex < _undo.length) {
      final steps = _undo.length - targetIndex;
      for (var i = 0; i < steps; i++) {
        undo();
      }
    } else {
      final steps = targetIndex - _undo.length;
      for (var i = 0; i < steps; i++) {
        redo();
      }
    }
    return true;
  }

  bool get hasActivePanelSession => _panelSession != null;
  String? get activePanelSessionLabel => _panelSession?.label;
  int get activePanelSessionOpCount => _panelSession?.opCount ?? 0;
  bool get activePanelSessionHasChanges {
    final active = _panelSession;
    if (active == null) return false;
    if (_cachedPanelHasChangesVersion == _editVersion) {
      return _cachedPanelHasChanges;
    }
    final changed = _panelEditFingerprint() != active.baseFingerprint;
    _cachedPanelHasChangesVersion = _editVersion;
    _cachedPanelHasChanges = changed;
    return changed;
  }

  bool get canPanelLocalUndo =>
      _panelSession != null && _panelSession!.localUndo.isNotEmpty;

  bool get canPanelLocalRedo =>
      _panelSession != null && _panelSession!.localRedo.isNotEmpty;

  void beginPanelLocalGroup() {
    _closeUndoCoalesceAtBoundary();
    final active = _panelSession;
    if (active == null || active.inLocalGroup) return;
    active.inLocalGroup = true;
    active.localGroupBase = _snap();
    active.localGroupBaseFingerprint = _panelEditFingerprint();
  }

  void endPanelLocalGroup() {
    _closeUndoCoalesceAtBoundary();
    final active = _panelSession;
    if (active == null || !active.inLocalGroup) return;
    active.inLocalGroup = false;
    final base = active.localGroupBase;
    final baseFp = active.localGroupBaseFingerprint;
    active.localGroupBase = null;
    active.localGroupBaseFingerprint = null;
    if (base != null && baseFp != null && _panelEditFingerprint() != baseFp) {
      _pushPanelLocalUndoEntry(active, base);
      active.localRedo.clear();
      active.opCount += 1;
      _editVersion++;
      notifyListeners();
    }
  }

  void panelLocalUndo() {
    _closeUndoCoalesceAtBoundary();
    final active = _panelSession;
    if (active == null || active.localUndo.isEmpty) return;
    final prevPlayheadUs = playheadUs;
    _appendHistoryEntry(active.localRedo, _snap());
    _restore(active.localUndo.removeLast());
    _reanchorClockIfPlayheadClamped(prevPlayheadUs);
    if (preRenderSegments.isNotEmpty) {
      syncPreRenderSegmentsFromTimeline(notify: false);
    }
    final rem = active.localUndo.length; _setEditMessage((loc) => WorkbenchSessionI18n.panelLocalUndo(loc, rem));
    _notifyHistoryRestored();
    _editVersion++;
    notifyListeners();
  }

  void panelLocalRedo() {
    _closeUndoCoalesceAtBoundary();
    final active = _panelSession;
    if (active == null || active.localRedo.isEmpty) return;
    final prevPlayheadUs = playheadUs;
    _pushPanelLocalUndoEntry(active, _snap());
    _restore(active.localRedo.removeLast());
    _reanchorClockIfPlayheadClamped(prevPlayheadUs);
    if (preRenderSegments.isNotEmpty) {
      syncPreRenderSegmentsFromTimeline(notify: false);
    }
    final rem = active.localRedo.length; _setEditMessage((loc) => WorkbenchSessionI18n.panelLocalRedo(loc, rem));
    _notifyHistoryRestored();
    _editVersion++;
    notifyListeners();
  }

  int get panelLocalUndoDepth => _panelSession?.localUndo.length ?? 0;
  int get panelLocalRedoDepth => _panelSession?.localRedo.length ?? 0;
  bool get canUndoActiveScope =>
      _panelSession != null ? canPanelLocalUndo : canUndo;
  bool get canRedoActiveScope =>
      _panelSession != null ? canPanelLocalRedo : canRedo;

  /// Scope-aware Undo aligned with CapCut / Adobe Premiere Pro:
  /// inside an active panel edit session, routes strictly to [panelLocalUndo]
  /// (never penetrating the global undo stack); outside a panel session,
  /// delegates to global [undo].
  bool undoActiveScope() {
    if (_panelSession != null) {
      if (!canPanelLocalUndo) return false;
      panelLocalUndo();
      return true;
    }
    if (!canUndo) return false;
    undo();
    return true;
  }

  /// Scope-aware Redo symmetric to [undoActiveScope].
  bool redoActiveScope() {
    if (_panelSession != null) {
      if (!canPanelLocalRedo) return false;
      panelLocalRedo();
      return true;
    }
    if (!canRedo) return false;
    redo();
    return true;
  }

  /// Panel edit fingerprint: persisted edit content only, ignoring playhead,
  /// snapping preference, clip selection, and runtime offline status.
  String _panelEditFingerprint() {
    final json = Map<String, dynamic>.of(toProjectJson())
      ..remove('playheadUs')
      ..remove('snapping');
    final clips = json['clips'] as List?;
    if (clips != null) {
      json['clips'] = [
        for (final c in clips)
          if (c is Map)
            Map<String, dynamic>.of(c.cast<String, dynamic>())..remove('selected')
          else
            c,
      ];
    }
    final media = json['media'] as List?;
    if (media != null) {
      json['media'] = [
        for (final m in media)
          if (m is Map)
            Map<String, dynamic>.of(m.cast<String, dynamic>())..remove('offline')
          else
            m,
      ];
    }
    final captions = json['captionSidecars'] as List?;
    if (captions != null) {
      json['captionSidecars'] = [
        for (final cap in captions)
          if (cap is Map)
            Map<String, dynamic>.of(cap.cast<String, dynamic>())..remove('offline')
          else
            cap,
      ];
    }
    return jsonEncode(json);
  }

  /// Unified synchronous edit transaction: merges all writes inside [action]
  /// into a single undo step if there is a net content change; rolls back
  /// completely on error without touching undo/redo history.
  bool runEditTransaction(String label, void Function() action) {
    if (_transactionDepth > 0) {
      action();
      return true;
    }
    _closeUndoCoalesceAtBoundary();
    final base = _snap();
    final baseFp = _panelEditFingerprint();
    final undoLen = _undo.length;
    final redoCopy = List<_Snapshot>.of(_redo);
    _transactionDepth++;
    try {
      action();
    } catch (_) {
      _transactionDepth--;
      _restore(base);
      if (_undo.length > undoLen) {
        _undo.removeRange(undoLen, _undo.length);
      }
      _redo
        ..clear()
        ..addAll(redoCopy);
      _editVersion++;
      notifyListeners();
      rethrow;
    }
    _transactionDepth--;
    final afterFp = _panelEditFingerprint();
    if (afterFp == baseFp) {
      return false;
    }
    final trimmedLabel = label.trim();
    final labeledBase = trimmedLabel.isEmpty
        ? base
        : base.copyWith(actionLabel: trimmedLabel);
    final active = _panelSession;
    if (active != null) {
      if (!active.inLocalGroup) {
        _pushPanelLocalUndoEntry(active, labeledBase);
        active.localRedo.clear();
        active.opCount += 1;
      }
    } else {
      _pushGlobalUndoEntry(labeledBase);
      _redo.clear();
    }
    _editVersion++;
    notifyListeners();
    return true;
  }

  void setInPoint(int? value) {
    if (inPointUs == value) return;
    _pushUndo();
    inPointUs = value;
    _editVersion++;
    notifyListeners();
  }

  void setOutPoint(int? value) {
    if (outPointUs == value) return;
    _pushUndo();
    outPointUs = value;
    _editVersion++;
    notifyListeners();
  }

  /// Open a transactional panel edit session (CapCut-aligned).
  /// Mutations while active preview live without touching undo/redo stacks.
  void beginPanelSession({String label = ''}) {
    if (_panelSession != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    _closeUndoCoalesceAtBoundary();
    _panelSession = _PanelSessionState(
      label: label,
      base: _snap(),
      baseFingerprint: _panelEditFingerprint(),
      baseProjectJson:
          jsonDecode(jsonEncode(toProjectJson())) as Map<String, dynamic>,
    );
    _cachedPanelHasChangesVersion = _editVersion;
    _cachedPanelHasChanges = false;
    notifyListeners();
  }

  /// Roll back seamlessly to exact pre-panel state; undo/redo stacks stay intact.
  void cancelPanelSession() {
    final active = _panelSession;
    if (active == null) return;
    _closeUndoCoalesceAtBoundary();
    final prevPlayheadUs = playheadUs;
    _panelSession = null;
    _cachedPanelHasChangesVersion = -1;
    _restore(active.base);
    if (isPlaying && playheadUs != prevPlayheadUs) {
      playbackClock.stop();
      _lastClockDeliveryFrameIndex = null;
    }
    _editVersion++;
    notifyListeners();
  }

  /// Commit all staged panel edits as ONE atomic undo step.
  /// Net no-op returns false and does not pollute undo/redo history.
  bool applyPanelSession() {
    final active = _panelSession;
    if (active == null) return false;
    _closeUndoCoalesceAtBoundary();
    _panelSession = null;
    _cachedPanelHasChangesVersion = -1;
    final currentFingerprint = _panelEditFingerprint();
    if (currentFingerprint == active.baseFingerprint) {
      notifyListeners();
      return false;
    }
    final panelLabel = active.label.trim();
    _pushGlobalUndoEntry(
      active.base.copyWith(
        actionLabel: WorkbenchSessionI18n.panelApplyActionLabel(_activeLocale, panelLabel),
      ),
    );
    _redo.clear();
    _editVersion++;
    _notifyDomainsForCommitDiff(
      oldTracks: active.base.tracks,
      newTracks: _tracks,
      oldProfessional: active.base.professional,
      newProfessional: _professional,
      clipsChanged: !_clipsContentEqual(active.base.clips, _clips),
    );
    _notifyHistoryRestored();
    notifyListeners();
    return true;
  }
  Iterable<WorkbenchClip> get selected => _clips.where((c) => c.selected);
  int get timelineDurationUs {
    var maxEnd = secondDurationUs * 10;
    for (final clip in _clips) {
      if (clip.endUs > maxEnd) maxEnd = clip.endUs;
    }
    return maxEnd;
  }

  WorkbenchTrack trackById(String id) => _tracks.firstWhere(
    (t) => t.id == id,
    orElse: () => WorkbenchTrack(id: id),
  );

  bool isTrackLocked(String trackId) => trackById(trackId).locked;

  void handleShortcut(DesktopShortcutId id) {
    if (professional.isNestedEditorActive) {
      switch (id) {
        case DesktopShortcutId.undo:
          undoActiveScope();
          return;
        case DesktopShortcutId.redo:
          redoActiveScope();
          return;
        case DesktopShortcutId.escape:
          professional.handleNestedEditorEscape();
          return;
        case DesktopShortcutId.goStart:
          professional.handleNestedEditorGoEdge(toEnd: false);
          return;
        case DesktopShortcutId.goEnd:
          professional.handleNestedEditorGoEdge(toEnd: true);
          return;
        case DesktopShortcutId.split:
          professional.splitNestedEditorClipAtPlayhead();
          return;
        case DesktopShortcutId.deleteSelection:
          professional.deleteNestedEditorClip();
          return;
        case DesktopShortcutId.extractSelection:
          professional.deleteNestedEditorClip(ripple: true);
          return;
        case DesktopShortcutId.duplicateSelection:
          professional.duplicateNestedEditorClip();
          return;
        case DesktopShortcutId.splitAll:
        case DesktopShortcutId.trimInToHead:
        case DesktopShortcutId.trimOutToHead:
        case DesktopShortcutId.copy:
        case DesktopShortcutId.paste:
        case DesktopShortcutId.selectAll:
        case DesktopShortcutId.markIn:
        case DesktopShortcutId.markOut:
        case DesktopShortcutId.toggleMarker:
          professional.reportNestedEditorUnsupportedShortcut();
          return;
        default:
          break;
      }
    }
    switch (id) {
      case DesktopShortcutId.playPause:
        isPlaying = !isPlaying;
        shuttleRate = isPlaying ? 1 : 0;
        if (!isPlaying) {
          playbackClock.stop();
          _lastClockDeliveryFrameIndex = null;
        }
        _syncPlaybackToBackgroundScheduler();
      case DesktopShortcutId.shuttleReverse:
        shuttleRate = shuttleRate > 0 || shuttleRate == 0
            ? -1
            : (shuttleRate * 2).clamp(-8, -1);
        isPlaying = true;
        _syncPlaybackToBackgroundScheduler();
      case DesktopShortcutId.shuttlePause:
        isPlaying = false;
        shuttleRate = 0;
        playbackClock.stop();
        _lastClockDeliveryFrameIndex = null;
        _syncPlaybackToBackgroundScheduler();
      case DesktopShortcutId.shuttleForward:
        shuttleRate = shuttleRate < 0 || shuttleRate == 0
            ? 1
            : (shuttleRate * 2).clamp(1, 8);
        isPlaying = true;
        _syncPlaybackToBackgroundScheduler();
      case DesktopShortcutId.frameBack:
        stepBackwardFrame();
        return;
      case DesktopShortcutId.frameForward:
        stepForwardFrame();
        return;
      case DesktopShortcutId.skipBack1s:
        _nudgePlayhead(-secondDurationUs);
      case DesktopShortcutId.skipForward1s:
        _nudgePlayhead(secondDurationUs);
      case DesktopShortcutId.goStart:
        playheadUs = 0;
        isPlaying = false;
        playbackClock.stop();
        _lastClockDeliveryFrameIndex = null;
      case DesktopShortcutId.goEnd:
        playheadUs = timelineDurationUs;
        isPlaying = false;
        playbackClock.stop();
        _lastClockDeliveryFrameIndex = null;
      case DesktopShortcutId.markIn:
        setInPoint(playheadUs);
        return;
      case DesktopShortcutId.markOut:
        setOutPoint(playheadUs);
        return;
      case DesktopShortcutId.undo:
        undoActiveScope();
        return;
      case DesktopShortcutId.redo:
        redoActiveScope();
        return;
      case DesktopShortcutId.split:
        splitAtPlayhead();
        return;
      case DesktopShortcutId.toggleSnapping:
        toggleSnapping();
        return;
      case DesktopShortcutId.toggleMarker:
        toggleMarker();
        return;
      case DesktopShortcutId.trimInToHead:
        trimSelectionToPlayhead(left: true);
        return;
      case DesktopShortcutId.trimOutToHead:
        trimSelectionToPlayhead(left: false);
        return;
      case DesktopShortcutId.splitAll:
        splitAllAtPlayhead();
        return;
      case DesktopShortcutId.extractSelection:
        extractSelected();
        return;
      case DesktopShortcutId.duplicateSelection:
        duplicateSelected();
        return;
      case DesktopShortcutId.deleteSelection:
        deleteSelected();
        return;
      case DesktopShortcutId.selectAll:
        selectAll();
        return;
      case DesktopShortcutId.escape:
        clearSelection();
        cheatsheetOpen = false;
        contextMenuForClip = null;
        contextMenuForDraft = null;
        if (rightRail != WorkbenchRightRailKind.tools) {
          closeRightRail();
          return;
        }
        if (settingsOpen && settingsEntry == null) {
          settingsOpen = false;
        } else if (settingsEntry != null) {
          settingsEntry = null;
        }
      case DesktopShortcutId.save:
        saveCount += 1;
      case DesktopShortcutId.export:
        exportCount += 1;
        openExportRail();
        return;
      case DesktopShortcutId.newDraft:
        // Routed by the shell so the drafts controller can create one.
        break;
      case DesktopShortcutId.zoomIn:
        zoomTimeline(zoom * 1.25);
      case DesktopShortcutId.zoomOut:
        zoomTimeline(zoom / 1.25);
      case DesktopShortcutId.zoomFit:
        zoomTimeline(1);
        scrollOffset = 0;
      case DesktopShortcutId.toggleCheatsheet:
        cheatsheetOpen = !cheatsheetOpen;
      case DesktopShortcutId.copy:
        unawaited(
          copySelectedClipsToOsClipboard(gestureActive: isTimelineGestureActive),
        );
        return;
      case DesktopShortcutId.paste:
        unawaited(
          pasteClipsFromOsClipboard(
            mode: 'reject',
            gestureActive: isTimelineGestureActive,
            isGestureActive: () => isTimelineGestureActive,
          ),
        );
        return;
      case DesktopShortcutId.gotoPrevMarker:
        gotoPreviousMarker();
        return;
      case DesktopShortcutId.gotoNextMarker:
        gotoNextMarker();
        return;
    }
    notifyListeners();
  }

  bool gotoPreviousMarker() => _gotoMarker(forward: false);
  bool gotoNextMarker() => _gotoMarker(forward: true);

  bool _gotoMarker({required bool forward}) {
    if (isTimelineGestureActive) {
      professionalStatus(WorkbenchSessionI18n.markerJumpBlockedGesture(_activeLocale));
      return false;
    }
    final sorted = List<int>.of(markers)..sort();
    int? target;
    if (forward) {
      for (final m in sorted) {
        if (m > playheadUs) {
          target = m;
          break;
        }
      }
    } else {
      for (final m in sorted.reversed) {
        if (m < playheadUs) {
          target = m;
          break;
        }
      }
    }
    if (target == null) {
      professionalStatus(
        WorkbenchSessionI18n.markerNone(
          _activeLocale,
          forward: forward,
          timelineEmpty: markers.isEmpty,
        ),
      );
      return false;
    }
    if (target < 0 || target > timelineDurationUs) {
      professionalStatus(WorkbenchSessionI18n.markerOutOfRange(_activeLocale));
      return false;
    }
    scrubTo(target);
    professionalStatus(WorkbenchSessionI18n.markerJumped(_activeLocale, forward: forward));
    return true;
  }

  void zoomTimeline(double next) {
    zoom = next.clamp(minZoom, maxZoom);
    notifyListeners();
  }

  void panTimeline(double delta) {
    scrollOffset = (scrollOffset + delta).clamp(0, 4000);
    notifyListeners();
  }

  void handlePointerScroll({
    required DesktopPointerIntent intent,
    required double delta,
  }) {
    switch (intent) {
      case DesktopPointerIntent.zoomTimeline:
        zoomTimeline(delta < 0 ? zoom * 1.1 : zoom / 1.1);
      case DesktopPointerIntent.panTimeline:
        panTimeline(delta);
      case DesktopPointerIntent.none:
        break;
    }
  }

  /// Playhead drag is seek. Picture follows the new playhead.
  ///
  /// If the transport was playing before this seek, pause it first, then seek.
  /// If it was not playing, seek only. Does not use stop for this drag.
  void scrubTo(int us) {
    if (isPlaying) {
      isPlaying = false;
      shuttleRate = 0;
      pauseProgramAudioBeforeSeek = true;
    }
    playbackClock.stop();
    _lastClockDeliveryFrameIndex = null;
    playheadUs = us.clamp(0, timelineDurationUs);
    notifyListeners();
  }

  /// Step forward by exactly 1 frame on the sequence frame-rate grid
  /// (`fpsNum / fpsDen`), without writing to undo history.
  void stepForwardFrame() {
    final fps = professional.sequenceFrameRate;
    playbackClock.stop();
    _lastClockDeliveryFrameIndex = null;
    isPlaying = false;
    shuttleRate = 0;
    _syncPlaybackToBackgroundScheduler();
    playheadUs = stepForwardFrameUs(
      currentPlayheadUs: playheadUs,
      fpsNum: fps.numerator,
      fpsDen: fps.denominator,
      durationUs: timelineDurationUs,
    );
    notifyListeners();
  }

  /// Step backward by exactly 1 frame on the sequence frame-rate grid
  /// (`fpsNum / fpsDen`), without writing to undo history.
  void stepBackwardFrame() {
    final fps = professional.sequenceFrameRate;
    playbackClock.stop();
    _lastClockDeliveryFrameIndex = null;
    isPlaying = false;
    shuttleRate = 0;
    _syncPlaybackToBackgroundScheduler();
    playheadUs = stepBackwardFrameUs(
      currentPlayheadUs: playheadUs,
      fpsNum: fps.numerator,
      fpsDen: fps.denominator,
      durationUs: timelineDurationUs,
    );
    notifyListeners();
  }

  /// Advance [playheadUs] during active playback using [WorkbenchPlaybackClock].
  ///
  /// Does not write to undo/redo history. Auto-stops cleanly at [durationUs]
  /// (defaults to [timelineDurationUs]).
  PlaybackClockTick? tickPlaybackClock({
    PlaybackAudioStatus? audioStatus,
    int? durationUs,
    bool allowMonotonicFallback = true,
  }) {
    if (!isPlaying) {
      playbackClock.stop();
      _lastClockDeliveryFrameIndex = null;
      return null;
    }
    final fps = professional.sequenceFrameRate;
    final effectiveDurationUs =
        (durationUs != null && durationUs > 0) ? durationUs : timelineDurationUs;
    final status =
        audioStatus ?? professional.programAudioEvaluator?.readStatus();
    if (!playbackClock.isActive) {
      playbackClock.start(
        startPlayheadUs: playheadUs,
        durationUs: effectiveDurationUs,
        fpsNum: fps.numerator,
        fpsDen: fps.denominator,
        initialAudioStatus: status,
        allowMonotonicFallback: allowMonotonicFallback,
      );
      _lastClockDeliveryFrameIndex = deliveryFrameIndexForPlaybackUs(
        playheadUs: playheadUs,
        durationUs: effectiveDurationUs,
        fpsNum: fps.numerator,
        fpsDen: fps.denominator,
      );
    }
    final prevSource = playbackClock.source;
    final tick = playbackClock.sample(
      audioStatus: status,
      allowMonotonicFallback: allowMonotonicFallback,
      playbackRate: shuttleRate == 0 ? 1 : shuttleRate,
    );
    final frameChanged =
        tick.deliveryFrameIndex != _lastClockDeliveryFrameIndex;
    final sourceChanged = tick.source != prevSource;
    playheadUs = tick.playheadUs;
    _lastClockDeliveryFrameIndex = tick.deliveryFrameIndex;

    if (tick.reachedEnd) {
      isPlaying = false;
      shuttleRate = 0;
      _lastClockDeliveryFrameIndex = null;
      _syncPlaybackToBackgroundScheduler();
      notifyListeners();
      return tick;
    }
    if (frameChanged || sourceChanged) {
      _advancingPlayheadFromClock = true;
      try {
        notifyListeners();
      } finally {
        _advancingPlayheadFromClock = false;
      }
    }
    return tick;
  }

  void selectClip(String id, {bool additive = false}) {
    _clips = [
      for (final clip in _clips)
        clip.copyWith(
          selected: clip.id == id ? true : (additive ? clip.selected : false),
        ),
    ];
    notifyListeners();
  }

  void selectAll() {
    _clips = [for (final clip in _clips) clip.copyWith(selected: true)];
    notifyListeners();
  }

  void clearSelection() {
    _clips = [for (final clip in _clips) clip.copyWith(selected: false)];
    notifyListeners();
  }

  void splitAtPlayhead() {
    if (selected.any((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedClipRejected);
      notifyListeners();
    }
    final targets = selected.isEmpty
        ? _clips.where(
            (c) =>
                playheadUs > c.startUs &&
                playheadUs < c.endUs &&
                !isTrackLocked(c.trackId),
          )
        : selected.where(
            (c) =>
                playheadUs > c.startUs &&
                playheadUs < c.endUs &&
                !isTrackLocked(c.trackId),
          );
    if (targets.isEmpty) return;
    _pushUndo();
    final keep = <WorkbenchClip>[];
    for (final clip in _clips) {
      if (!targets.any((t) => t.id == clip.id)) {
        keep.add(clip);
        continue;
      }
      keep.add(
        clip.copyWith(durationUs: playheadUs - clip.startUs, selected: false),
      );
      keep.add(
        WorkbenchClip(
          id: _uniqueClipId('${clip.id}-r'),
          assetId: clip.assetId,
          rate: clip.rate,
          gainDb: clip.gainDb,
          sourceInUs:
              clip.sourceInUs +
              ((playheadUs - clip.startUs) * clip.rate).round(),
          trackId: clip.trackId,
          label: clip.label,
          startUs: playheadUs,
          durationUs: clip.endUs - playheadUs,
          muted: clip.muted,
        ),
      );
    }
    final targetIds = {for (final t in targets) t.id};
    var minStart = 1 << 60;
    var maxEnd = 0;
    for (final t in targets) {
      if (t.startUs < minStart) minStart = t.startUs;
      if (t.endUs > maxEnd) maxEnd = t.endUs;
    }
    _clips = keep;
    notifyProjectChanged(
      domain: ChangeDomain.clipRange,
      affectedClipIds: targetIds,
      affectedStartUs: maxEnd > minStart ? minStart : null,
      affectedEndUs: maxEnd > minStart ? maxEnd : null,
      reason: 'clip_split',
    );
    notifyListeners();
  }

  void deleteSelected() {
    if (selected.any((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedClipRejected);
      notifyListeners();
    }
    final ids = selected
        .where((c) => !isTrackLocked(c.trackId))
        .map((c) => c.id)
        .toSet();
    if (ids.isEmpty) return;
    _pushUndo();
    _clips = [
      for (final clip in _clips)
        if (!ids.contains(clip.id)) clip,
    ];
    notifyListeners();
  }

  void toggleMuteSelected() {
    if (selected.any((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedClipRejected);
      notifyListeners();
    }
    final ids = selected
        .where((c) => !isTrackLocked(c.trackId))
        .map((c) => c.id)
        .toSet();
    if (ids.isEmpty) return;
    _pushUndo();
    _clips = [
      for (final clip in _clips)
        ids.contains(clip.id) ? clip.copyWith(muted: !clip.muted) : clip,
    ];
    _editVersion++;
    notifyProjectChanged(
      domain: ChangeDomain.clipMute,
      affectedClipIds: ids,
      reason: 'clip_mute_toggled',
    );
    notifyListeners();
  }

  void duplicateSelected() {
    if (selected.any((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedClipRejected);
      notifyListeners();
    }
    final targets = selected.where((c) => !isTrackLocked(c.trackId)).toList()
      ..sort((a, b) => b.startUs.compareTo(a.startUs));
    if (targets.isEmpty) return;
    _pushUndo();
    for (final c in targets) {
      _clips = [
        for (final other in _clips)
          other.trackId == c.trackId && other.startUs >= c.endUs
              ? other.copyWith(startUs: other.startUs + c.durationUs)
              : other,
        WorkbenchClip(
          id: _uniqueClipId('${c.id}-copy'),
          trackId: c.trackId,
          label: WorkbenchSessionI18n.duplicateClipLabel(_activeLocale, c.label),
          assetId: c.assetId,
          startUs: c.endUs,
          durationUs: c.durationUs,
          rate: c.rate,
          gainDb: c.gainDb,
          sourceInUs: c.sourceInUs,
          muted: c.muted,
        ),
      ];
    }
    notifyListeners();
  }

  String _uniqueClipId(String base) {
    var id = base;
    var n = 1;
    while (_clips.any((c) => c.id == id)) {
      id = '$base-${n++}';
    }
    return id;
  }

  /// Extract removes each selected interval and ripples only its unlocked track.
  void extractSelected() {
    if (selected.any((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedClipRejected);
      notifyListeners();
    }
    final targets = selected.where((c) => !isTrackLocked(c.trackId)).toList()
      ..sort((a, b) => b.startUs.compareTo(a.startUs));
    if (targets.isEmpty) return;
    _pushUndo();
    for (final target in targets) {
      _clips = [
        for (final c in _clips)
          if (c.id != target.id)
            c.trackId == target.trackId && c.startUs >= target.endUs
                ? c.copyWith(startUs: c.startUs - target.durationUs)
                : c,
      ];
    }
    notifyListeners();
  }

  void rateStretchSelected(double rate) {
    if (selected.any((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedClipRejected);
      notifyListeners();
    }
    if (![0.5, 1.0, 1.5, 2.0].contains(rate)) return;
    final targets = selected.where((c) => !isTrackLocked(c.trackId)).toList()
      ..sort((a, b) => b.startUs.compareTo(a.startUs));
    if (targets.isEmpty) return;
    final anyRateChange = targets.any((c) => c.rate != rate);
    if (anyRateChange) {
      if (_storedNleHasAnyTransition()) {
        final refusal = professional.preflightConstantRateStretch(
          targets: targets,
          rate: rate,
        );
        if (refusal != null) {
          editMessage = refusal;
          notifyListeners();
          return;
        }
      } else {
        _pendingRetimeTransitionRemoval = null;
      }
    }
    _pushUndo();
    for (final target in targets) {
      final duration = (target.durationUs * target.rate / rate).round().clamp(
        1,
        1 << 53,
      );
      final delta = duration - target.durationUs;
      _clips = [
        for (final c in _clips)
          c.id == target.id
              ? c.copyWith(rate: rate, durationUs: duration)
              : c.trackId == target.trackId && c.startUs >= target.endUs
              ? c.copyWith(startUs: c.startUs + delta)
              : c,
      ];
    }
    notifyListeners();
  }

  /// Group B desktop linked Slip/Slide: read-only link index built from the
  /// stored professional nleDocument. Never writes session state.
  ///
  /// [partnersByClipId] maps each clip of a complete link group (every member
  /// present in the current clips) to all members of that group.
  /// [incompleteGroupClipIds] holds existing clips that belong to a link group
  /// with at least one member missing from the current clips.
  ({
    Map<String, Set<String>> partnersByClipId,
    Set<String> incompleteGroupClipIds,
  })
  _desktopLinkIndex() {
    final partners = <String, Set<String>>{};
    final incomplete = <String>{};
    final empty = (
      partnersByClipId: partners,
      incompleteGroupClipIds: incomplete,
    );
    final nle = professionalPanelPreview['nleDocument'];
    if (nle is! Map) return empty;
    final groups = nle['linkGroups'];
    if (groups == null) return empty;
    if (groups is! List) return empty;
    final present = {for (final c in _clips) c.id};
    for (final raw in groups) {
      if (raw is! Map) return empty;
      final members = raw['members'];
      if (members is! List) return empty;
      final ids = <String>{};
      for (final m in members) {
        if (m is! Map || m['clipId'] is! String) return empty;
        ids.add(m['clipId'] as String);
      }
      if (ids.isEmpty) continue;
      final existing = ids.where(present.contains).toSet();
      if (existing.length != ids.length) {
        incomplete.addAll(existing);
      } else {
        for (final id in ids) {
          partners[id] = ids;
        }
      }
    }
    return empty;
  }

  WorkbenchClip? _desktopClipById(String id) {
    for (final c in _clips) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Slip: keep timeline start/duration fixed; shift source window.
  /// Matches document [SlipClip] / NLE [SlipClipOp] semantics (session µs).
  /// Linked A/V partners slip by the same source delta (Group B R2).
  void slipSelected({int sourceDeltaUs = 100000}) {
    if (sourceDeltaUs == 0) return;
    final selection = selected.toList();
    if (selection.isNotEmpty &&
        selection.every((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.slipRejectedTrackLocked);
      notifyListeners();
      return;
    }
    final skippedLocked = selection.any((c) => isTrackLocked(c.trackId));
    final targets = selection
        .where(
          (c) => !isTrackLocked(c.trackId) && c.sourceInUs + sourceDeltaUs >= 0,
        )
        .map((c) => c.id)
        .toSet();
    if (targets.isEmpty) {
      _setEditMessage(WorkbenchSessionI18n.slipRejectedOutOfRange);
      notifyListeners();
      return;
    }
    final links = _desktopLinkIndex();
    if (targets.any(links.incompleteGroupClipIds.contains)) {
      _setEditMessage(WorkbenchSessionI18n.slipRejectedMissingPartner);
      notifyListeners();
      return;
    }
    final expanded = <String>{...targets};
    for (final id in targets) {
      final group = links.partnersByClipId[id];
      if (group == null) continue;
      for (final partnerId in group) {
        if (targets.contains(partnerId)) continue;
        final partner = _desktopClipById(partnerId);
        if (partner == null) continue;
        if (isTrackLocked(partner.trackId)) {
          _setEditMessage(WorkbenchSessionI18n.slipRejectedPartnerLocked);
          notifyListeners();
          return;
        }
        if (partner.sourceInUs + sourceDeltaUs < 0) {
          _setEditMessage(WorkbenchSessionI18n.slipRejectedPartnerOutOfRange);
          notifyListeners();
          return;
        }
        expanded.add(partnerId);
      }
    }
    _pushUndo();
    _clips = [
      for (final c in _clips)
        expanded.contains(c.id)
            ? c.copyWith(sourceInUs: c.sourceInUs + sourceDeltaUs)
            : c,
    ];
    _setEditMessage(
      (loc) => WorkbenchSessionI18n.slipApplied(
        loc,
        sourceDeltaUs: sourceDeltaUs,
        skippedLocked: skippedLocked,
      ),
    );
    notifyListeners();
  }

  /// Slide mid clip between adjacent neighbors on the same track.
  /// Positive [timelineDeltaUs] moves mid later (extend left out / shorten right in).
  /// Matches document [SlideClip] / NLE [SlideClipOp] adjacency rules.
  /// Linked A/V partner triplets slide together (Group B R2).
  void slideSelected({int timelineDeltaUs = 100000}) {
    if (timelineDeltaUs == 0) return;
    final selection = selected.toList();
    if (selection.isNotEmpty &&
        selection.every((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.slideRejectedTrackLocked);
      notifyListeners();
      return;
    }
    final skippedLocked = selection.any((c) => isTrackLocked(c.trackId));
    final unlocked = selection.where((c) => !isTrackLocked(c.trackId)).toList();
    if (unlocked.length != 1) {
      _setEditMessage(WorkbenchSessionI18n.slideRejectedSingleClip);
      notifyListeners();
      return;
    }
    final mid = unlocked.single;
    final row = _clips.where((c) => c.trackId == mid.trackId).toList()
      ..sort((a, b) => a.startUs.compareTo(b.startUs));
    final i = row.indexWhere((c) => c.id == mid.id);
    if (i <= 0 || i + 1 >= row.length) {
      _setEditMessage(WorkbenchSessionI18n.slideRejectedNeedNeighbors);
      notifyListeners();
      return;
    }
    final left = row[i - 1];
    final right = row[i + 1];
    // Require abutment (no gap/overlap) like document SlideClip.
    if (left.endUs != mid.startUs || mid.endUs != right.startUs) {
      _setEditMessage(WorkbenchSessionI18n.slideRejectedContiguousNeighbors);
      notifyListeners();
      return;
    }
    if (timelineDeltaUs > 0) {
      if (right.durationUs <= timelineDeltaUs) {
        _setEditMessage(WorkbenchSessionI18n.slideRejectedRightShort);
        notifyListeners();
        return;
      }
    } else {
      if (left.durationUs <= -timelineDeltaUs) {
        _setEditMessage(WorkbenchSessionI18n.slideRejectedLeftShort);
        notifyListeners();
        return;
      }
    }
    final rightSourceDeltaUs = (timelineDeltaUs * right.rate).round();
    if (right.sourceInUs + rightSourceDeltaUs < 0) {
      _setEditMessage(WorkbenchSessionI18n.slideRejectedRightInPoint);
      notifyListeners();
      return;
    }
    final links = _desktopLinkIndex();
    if ([
      left.id,
      mid.id,
      right.id,
    ].any(links.incompleteGroupClipIds.contains)) {
      _setEditMessage(WorkbenchSessionI18n.slideRejectedMissingPartner);
      notifyListeners();
      return;
    }
    List<WorkbenchClip> membersOf(WorkbenchClip c) {
      final group = links.partnersByClipId[c.id];
      if (group == null) return [c];
      return [
        for (final id in group)
          if (_desktopClipById(id) != null) _desktopClipById(id)!,
      ];
    }

    // Pair every mid member with same-track adjacent left/right members,
    // exactly like NLE _slideClip.
    final lefts = membersOf(left);
    final mids = membersOf(mid);
    final rights = membersOf(right);
    final triples = <(WorkbenchClip, WorkbenchClip, WorkbenchClip)>[];
    final usedLefts = <String>{};
    final usedRights = <String>{};
    var paired = true;
    for (final m in mids) {
      WorkbenchClip? leftPartner;
      WorkbenchClip? rightPartner;
      for (final a in lefts) {
        if (a.trackId == m.trackId && a.endUs == m.startUs) {
          leftPartner = a;
          break;
        }
      }
      for (final b in rights) {
        if (b.trackId == m.trackId && m.endUs == b.startUs) {
          rightPartner = b;
          break;
        }
      }
      if (leftPartner == null || rightPartner == null) {
        paired = false;
        break;
      }
      usedLefts.add(leftPartner.id);
      usedRights.add(rightPartner.id);
      triples.add((leftPartner, m, rightPartner));
    }
    if (!paired ||
        usedLefts.length != lefts.map((c) => c.id).toSet().length ||
        usedRights.length != rights.map((c) => c.id).toSet().length) {
      _setEditMessage(WorkbenchSessionI18n.slideRejectedPartnerNeighbors);
      notifyListeners();
      return;
    }
    final d = timelineDeltaUs;
    for (final (a, m, b) in triples) {
      if (m.id == mid.id) continue; // primary triplet already validated
      if ([a, m, b].any((c) => isTrackLocked(c.trackId))) {
        _setEditMessage(WorkbenchSessionI18n.slideRejectedPartnerLocked);
        notifyListeners();
        return;
      }
      if (d > 0 && b.durationUs <= d) {
        _setEditMessage(WorkbenchSessionI18n.slideRejectedPartnerRightShort);
        notifyListeners();
        return;
      }
      if (d < 0 && a.durationUs <= -d) {
        _setEditMessage(WorkbenchSessionI18n.slideRejectedPartnerLeftShort);
        notifyListeners();
        return;
      }
      if (b.sourceInUs + (d * b.rate).round() < 0) {
        _setEditMessage(WorkbenchSessionI18n.slideRejectedPartnerRightInPoint);
        notifyListeners();
        return;
      }
    }
    final leftIds = {for (final (a, _, _) in triples) a.id};
    final midIds = {for (final (_, m, _) in triples) m.id};
    final rightIds = {for (final (_, _, b) in triples) b.id};
    _pushUndo();
    _clips = [
      for (final c in _clips)
        if (leftIds.contains(c.id))
          c.copyWith(durationUs: c.durationUs + d)
        else if (midIds.contains(c.id))
          c.copyWith(startUs: c.startUs + d)
        else if (rightIds.contains(c.id))
          c.copyWith(
            startUs: c.startUs + d,
            durationUs: c.durationUs - d,
            sourceInUs: c.sourceInUs + (d * c.rate).round(),
          )
        else
          c,
    ];
    _setEditMessage(
      (loc) => WorkbenchSessionI18n.slideApplied(
        loc,
        timelineDeltaUs: timelineDeltaUs,
        skippedLocked: skippedLocked,
      ),
    );
    notifyListeners();
  }

  /// Positive left delta advances source in; positive right delta extends out.
  void trimSelected({int leftDeltaUs = 0, int rightDeltaUs = 0}) {
    final targets = selected
        .where(
          (c) =>
              !isTrackLocked(c.trackId) &&
              c.durationUs - leftDeltaUs + rightDeltaUs > 0 &&
              c.startUs + leftDeltaUs >= 0 &&
              c.sourceInUs + (leftDeltaUs * c.rate).round() >= 0,
        )
        .map((c) => c.id)
        .toSet();
    if (targets.isEmpty) return;
    _pushUndo();
    var minStart = 1 << 60;
    var maxEnd = 0;
    for (final c in _clips) {
      if (targets.contains(c.id)) {
        if (c.startUs < minStart) minStart = c.startUs;
        if (c.endUs > maxEnd) maxEnd = c.endUs;
      }
    }
    _clips = [
      for (final c in _clips)
        targets.contains(c.id)
            ? c.copyWith(
                startUs: c.startUs + leftDeltaUs,
                sourceInUs: c.sourceInUs + (leftDeltaUs * c.rate).round(),
                durationUs: c.durationUs - leftDeltaUs + rightDeltaUs,
              )
            : c,
    ];
    for (final c in _clips) {
      if (targets.contains(c.id)) {
        if (c.startUs < minStart) minStart = c.startUs;
        if (c.endUs > maxEnd) maxEnd = c.endUs;
      }
    }
    notifyProjectChanged(
      domain: ChangeDomain.clipRange,
      affectedClipIds: targets,
      affectedStartUs: maxEnd > minStart ? minStart : null,
      affectedEndUs: maxEnd > minStart ? maxEnd : null,
      reason: 'clip_trimmed',
    );
    notifyListeners();
  }

  void insertClip({
    String? label,
    String? assetId,
    String trackId = 'V1',
    int durationUs = 2000000,
    bool overwrite = false,
  }) {
    if (durationUs <= 0 || isTrackLocked(trackId)) return;
    _pushUndo();
    final at = playheadUs;
    final end = at + durationUs;
    final next = <WorkbenchClip>[];
    for (final c in _clips) {
      if (c.trackId != trackId || c.endUs <= at) {
        next.add(c);
        continue;
      }
      if (c.startUs < at) {
        next.add(c.copyWith(durationUs: at - c.startUs));
        if (!overwrite || c.endUs > end) {
          final sourceAt = overwrite ? end : at;
          next.add(
            WorkbenchClip(
              id: _uniqueClipId('${c.id}-insert-tail'),
              trackId: c.trackId,
              label: c.label,
              assetId: c.assetId,
              startUs: end,
              durationUs: c.endUs - sourceAt,
              rate: c.rate,
              gainDb: c.gainDb,
              muted: c.muted,
              sourceInUs:
                  c.sourceInUs + ((sourceAt - c.startUs) * c.rate).round(),
            ),
          );
        }
      } else if (!overwrite) {
        next.add(c.copyWith(startUs: c.startUs + durationUs));
      } else if (c.startUs >= end) {
        next.add(c);
      } else if (c.endUs > end) {
        next.add(
          c.copyWith(
            startUs: end,
            durationUs: c.endUs - end,
            sourceInUs: c.sourceInUs + ((end - c.startUs) * c.rate).round(),
          ),
        );
      }
    }
    next.add(
      WorkbenchClip(
        id: _uniqueClipId('insert'),
        assetId: assetId,
        trackId: trackId,
        label: label ?? WorkbenchSessionI18n.newMediaDefaultLabel(_activeLocale),
        startUs: at,
        durationUs: durationUs,
      ),
    );
    _clips = next;
    notifyListeners();
  }

  void setCharacterPose(String appliedId, {String? view, String? expression}) {
    if (view != null && !['front', 'back', 'left', 'right'].contains(view)) {
      return;
    }
    if (expression != null &&
        !['neutral', 'smile', 'surprised', 'focused'].contains(expression)) {
      return;
    }
    if (!_appliedPrefabs.any((a) => a.id == appliedId)) return;
    _pushUndo();
    _appliedPrefabs = [
      for (final a in _appliedPrefabs)
        a.id != appliedId
            ? a
            : AppliedPrefab(
                id: a.id,
                assetId: a.assetId,
                label: a.label,
                type: a.type,
                clipId: a.clipId,
                view: view ?? a.view,
                expression: expression ?? a.expression,
              ),
    ];
    notifyListeners();
  }

  /// Serializes only committed project state: when a panel preview session is
  /// active, returns the pre-panel committed snapshot so autosave and archive
  /// never persist unapplied panel previews.
  Map<String, dynamic> toCommittedProjectJson() {
    final active = _panelSession;
    if (active != null) {
      return jsonDecode(jsonEncode(active.baseProjectJson))
          as Map<String, dynamic>;
    }
    return toProjectJson();
  }

  Map<String, dynamic> toProjectJson() => {
    'professional': _portableProfessionalForJson(
      professionalData,
      root: projectRoot,
      webLogicalRelative: webLogicalRelativePaths,
    ),
    'media': [for (final e in _media) _serializeMediaEntry(e)],
    if (_captionSidecars.isNotEmpty)
      'captionSidecars': [
        for (final c in _captionSidecars)
          c.toJson(
            serializedUri: _serializePortableUri(
              c.uri,
              fallbackRelative: 'captions/${c.id}.${c.format}',
            ),
          ),
      ],
    if (_fontRefUris.isNotEmpty)
      'fontRefUris': {
        for (final e in _fontRefUris.entries)
          e.key: _serializePortableUri(
            e.value,
            fallbackRelative: 'fonts/${e.key}.ttf',
          ),
      },
    'proxyMode': proxyMode.name,
    'playheadUs': playheadUs,
    'inPointUs': inPointUs,
    'outPointUs': outPointUs,
    'previewStrength': previewStrength,
    'keyframes': [
      for (final m in keyframes)
        {
          'channel': m.channel.name,
          'time': m.timeSeconds,
          'value': m.value,
          'interpolation': m.interpolation.name,
        },
    ],
    'markers': markers,
    'snapping': snapping,
    'prefabSeq': _prefabSeq,
    'mountedTemplateId': mountedTemplateId,
    'mountedTemplateLabel': mountedTemplateLabel,
    'clips': [
      for (final c in _clips)
        {
          'id': c.id,
          'trackId': c.trackId,
          'label': c.label,
          'startUs': c.startUs,
          'durationUs': c.durationUs,
          'sourceInUs': c.sourceInUs,
          'assetId': c.assetId,
          'rate': c.rate,
          'gainDb': c.gainDb,
          'muted': c.muted,
          'selected': c.selected,
        },
    ],
    'tracks': [
      for (final t in _tracks)
        {
          'id': t.id,
          'locked': t.locked,
          'solo': t.solo,
          'visible': t.visible,
          'gainDb': t.gainDb,
          'muted': t.muted,
          'syncLock': t.syncLock,
        },
    ],
    'prefabs': [
      for (final a in _appliedPrefabs)
        {
          'id': a.id,
          'assetId': a.assetId,
          'label': a.label,
          'type': a.type,
          'clipId': a.clipId,
          'view': a.view,
          'expression': a.expression,
        },
    ],
  };

  bool restoreProjectJsonUndoable(
    Map<String, dynamic> json, {
    String? previousProjectRoot,
    String? Function(String sourceHash, String directory)? findByHash,
  }) => restoreProjectJson(
    json,
    previousProjectRoot: previousProjectRoot,
    findByHash: findByHash,
    undoable: true,
  );

  bool restoreProjectJson(
    Map<String, dynamic> json, {
    String? previousProjectRoot,
    String? Function(String sourceHash, String directory)? findByHash,
    bool undoable = false,
  }) {
    try {
      final clips = [
        for (final c in json['clips'] as List)
          WorkbenchClip(
            id: c['id'] as String,
            assetId: c['assetId'] as String?,
            trackId: c['trackId'] as String,
            label: c['label'] as String,
            startUs: c['startUs'] as int,
            durationUs: c['durationUs'] as int,
            sourceInUs: c['sourceInUs'] as int? ?? 0,
            rate: (c['rate'] as num? ?? 1).toDouble(),
            gainDb: (c['gainDb'] as num? ?? 0).toDouble(),
            muted: c['muted'] as bool? ?? false,
            selected: c['selected'] as bool? ?? false,
          ),
      ];
      if (clips.any(
            (c) =>
                c.startUs < 0 ||
                c.durationUs <= 0 ||
                c.sourceInUs < 0 ||
                !c.gainDb.isFinite ||
                !c.rate.isFinite ||
                c.rate <= 0,
          ) ||
          clips.map((c) => c.id).toSet().length != clips.length) {
        return false;
      }
      final tracks = [
        for (final t in json['tracks'] as List)
          WorkbenchTrack(
            id: t['id'] as String,
            locked: t['locked'] as bool,
            solo: t['solo'] as bool? ?? false,
            visible: t['visible'] as bool? ?? true,
            gainDb: (t['gainDb'] as num? ?? 0).toDouble(),
            muted: t['muted'] as bool,
            syncLock: t['syncLock'] as bool? ?? true,
          ),
      ];
      final prefabs = [
        for (final a in json['prefabs'] as List)
          AppliedPrefab(
            id: a['id'] as String,
            assetId: a['assetId'] as String,
            label: a['label'] as String,
            type: a['type'] as String,
            clipId: a['clipId'] as String?,
            view: a['view'] as String? ?? 'front',
            expression: a['expression'] as String? ?? 'neutral',
          ),
      ];
      if (prefabs.any(
        (a) =>
            !['front', 'back', 'left', 'right'].contains(a.view) ||
            ![
              'neutral',
              'smile',
              'surprised',
              'focused',
            ].contains(a.expression),
      )) {
        return false;
      }
      final playhead = json['playheadUs'] as int;
      final seq = json['prefabSeq'] as int;
      final template = json['mountedTemplateId'] as String?;
      final templateLabel = json['mountedTemplateLabel'] as String?;
      final loadedMarkers = List<int>.from(json['markers'] as List? ?? []);
      final loadedSnapping = json['snapping'] as bool? ?? true;
      final loadedKeys = [
        for (final m in json['keyframes'] as List? ?? [])
          AdmittedKeyframeMark(
            channel: AdmittedKeyframeChannel.values.byName(
              m['channel'] as String,
            ),
            timeSeconds: (m['time'] as num).toDouble(),
            value: (m['value'] as num).toDouble(),
            interpolation: AdmittedKeyframeInterpolation.values.byName(
              m['interpolation'] as String,
            ),
          ),
      ];
      final loadedStrength = (json['previewStrength'] as num? ?? 1).toDouble();
      final loadedInPoint = json['inPointUs'] as int?;
      final loadedOutPoint = json['outPointUs'] as int?;
      if ((loadedInPoint != null && loadedInPoint < 0) ||
          (loadedOutPoint != null && loadedOutPoint < 0)) {
        return false;
      }
      if (!loadedStrength.isFinite ||
          loadedStrength < 0 ||
          loadedStrength > 1 ||
          loadedKeys.any(
            (m) =>
                !m.value.isFinite ||
                !m.timeSeconds.isFinite ||
                m.timeSeconds < 0,
          ) ||
          loadedMarkers.any((m) => m < 0) ||
          tracks.any((t) => !t.gainDb.isFinite)) {
        return false;
      }
      var hadLegacyAbsolutePaths = false;
      var migratedCount = 0;
      final offlineEntryIds = <String>[];
      final missingFontRefs = <String>[];
      var droppedUnresolvedProxies = 0;
      final root = projectRoot;
      // Legacy absolute media/proxy URI -> relocated runtime URI. Only
      // entries genuinely relocated under the new root are recorded, so an
      // unmigrated offline entry (oldAbs -> oldAbs) never short-circuits the
      // professional AI path relocation fallbacks.
      final legacyMediaUriRemap = <String, String>{};
      final recordLegacyRemap =
          root != null && root.isNotEmpty && !webLogicalRelativePaths;

      final rawMedia = [
        for (final e in json['media'] as List? ?? [])
          MediaBinEntry.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
      final loadedMedia = <MediaBinEntry>[];
      for (final entry in rawMedia) {
        if (root == null || root.isEmpty) {
          loadedMedia.add(entry);
          continue;
        }
        String resolvedUri = entry.source.uri;
        bool isOffline = entry.offline;
        final kind = assetResolver.classifyLegacy(entry.source.uri);
        if (kind == LegacyAssetPathKind.relative) {
          resolvedUri = assetResolver.resolve(
            entry.source.uri,
            projectRoot: root,
          );
        } else {
          hadLegacyAbsolutePaths = true;
          final extracted =
              assetResolver.tryExtractLegacyRelative(
                entry.source.uri,
                previousProjectRoot: previousProjectRoot,
              ) ??
              findByHash?.call(entry.source.sourceHash, 'originals');
          if (extracted != null) {
            resolvedUri = assetResolver.resolve(extracted, projectRoot: root);
            migratedCount++;
          } else {
            isOffline = true;
            offlineEntryIds.add(entry.id);
          }
        }
        if (recordLegacyRemap &&
            resolvedUri != entry.source.uri &&
            _isUriUnderProjectRoot(resolvedUri)) {
          legacyMediaUriRemap[entry.source.uri] = resolvedUri;
        }

        final resolvedProxies = <ProxyArtifact>[];
        for (final proxy in entry.proxies) {
          final proxiesBefore = resolvedProxies.length;
          final pKind = assetResolver.classifyLegacy(proxy.uri);
          if (pKind == LegacyAssetPathKind.relative) {
            resolvedProxies.add(
              ProxyArtifact(
                uri: assetResolver.resolve(proxy.uri, projectRoot: root),
                sourceHash: proxy.sourceHash,
                hash: proxy.hash,
                mode: proxy.mode,
                width: proxy.width,
                height: proxy.height,
              ),
            );
          } else {
            hadLegacyAbsolutePaths = true;
            final pExtracted =
                assetResolver.tryExtractLegacyRelative(
                  proxy.uri,
                  previousProjectRoot: previousProjectRoot,
                ) ??
                findByHash?.call(proxy.sourceHash, 'proxies');
            if (pExtracted != null) {
              resolvedProxies.add(
                ProxyArtifact(
                  uri: assetResolver.resolve(pExtracted, projectRoot: root),
                  sourceHash: proxy.sourceHash,
                  hash: proxy.hash,
                  mode: proxy.mode,
                  width: proxy.width,
                  height: proxy.height,
                ),
              );
              migratedCount++;
            } else {
              // Proxies are regenerable cache; drop unresolved legacy path.
              droppedUnresolvedProxies++;
            }
          }
          if (recordLegacyRemap &&
              resolvedProxies.length > proxiesBefore &&
              proxy.uri != resolvedProxies.last.uri &&
              _isUriUnderProjectRoot(resolvedProxies.last.uri)) {
            legacyMediaUriRemap[proxy.uri] = resolvedProxies.last.uri;
          }
        }

        loadedMedia.add(
          entry.copyWith(
            source: MediaCacheSource(
              assetId: entry.source.assetId,
              sourceHash: entry.source.sourceHash,
              uri: resolvedUri,
              durationUs: entry.source.durationUs,
              sampleRate: entry.source.sampleRate,
              channels: entry.source.channels,
            ),
            offline: isOffline,
            proxies: resolvedProxies,
          ),
        );
      }

      final rawCaptions = [
        for (final c in json['captionSidecars'] as List? ?? [])
          WorkbenchCaptionSidecar.fromJson(Map<String, dynamic>.from(c as Map)),
      ];
      final loadedCaptions = <WorkbenchCaptionSidecar>[];
      for (final cap in rawCaptions) {
        if (root == null || root.isEmpty) {
          loadedCaptions.add(cap);
          continue;
        }
        final cKind = assetResolver.classifyLegacy(cap.uri);
        if (cKind == LegacyAssetPathKind.relative) {
          loadedCaptions.add(
            cap.copyWith(
              uri: assetResolver.resolve(cap.uri, projectRoot: root),
            ),
          );
        } else {
          hadLegacyAbsolutePaths = true;
          final cExtracted =
              assetResolver.tryExtractLegacyRelative(
                cap.uri,
                previousProjectRoot: previousProjectRoot,
              ) ??
              (cap.hash.isNotEmpty
                  ? findByHash?.call(cap.hash, 'captions')
                  : null);
          if (cExtracted != null) {
            loadedCaptions.add(
              cap.copyWith(
                uri: assetResolver.resolve(cExtracted, projectRoot: root),
              ),
            );
            migratedCount++;
          } else {
            loadedCaptions.add(cap.copyWith(offline: true));
            offlineEntryIds.add(cap.id);
          }
        }
      }

      final rawFonts = json['fontRefUris'] as Map? ?? const {};
      final loadedFonts = <String, String>{};
      for (final entry in rawFonts.entries) {
        final key = entry.key as String;
        final val = entry.value as String;
        if (root == null || root.isEmpty) {
          loadedFonts[key] = val;
          continue;
        }
        final fKind = assetResolver.classifyLegacy(val);
        if (fKind == LegacyAssetPathKind.relative) {
          loadedFonts[key] = assetResolver.resolve(val, projectRoot: root);
        } else {
          hadLegacyAbsolutePaths = true;
          final fExtracted =
              assetResolver.tryExtractLegacyRelative(
                val,
                previousProjectRoot: previousProjectRoot,
              ) ??
              findByHash?.call(key, 'fonts');
          if (fExtracted != null) {
            loadedFonts[key] = assetResolver.resolve(
              fExtracted,
              projectRoot: root,
            );
            migratedCount++;
          } else {
            missingFontRefs.add(key);
          }
        }
      }
      final loadedMode = ProxyMode.values.byName(
        json['proxyMode'] as String? ?? 'original',
      );
      if (loadedMedia.map((e) => e.id).toSet().length != loadedMedia.length) {
        return false;
      }
      // Validation succeeded: the restore will be applied. A failed
      // validation above returns false without dropping a coalescing group.
      _closeUndoCoalesceAtBoundary();
      final loadedProfessional = jsonDecode(
        jsonEncode(json['professional'] ?? <String, dynamic>{}),
      ) as Map<String, dynamic>;
      final preRestoreSnap = undoable ? _snap() : null;
      final preRestoreFp = undoable ? _panelEditFingerprint() : null;
      if (root != null && root.isNotEmpty && !webLogicalRelativePaths) {
        final professionalRelocation = _restorePortableProfessionalPaths(
          loadedProfessional,
          root: root,
          previousProjectRoot: previousProjectRoot,
          legacyMediaUriRemap: legacyMediaUriRemap,
        );
        if (professionalRelocation.hadLegacyAbsolute) {
          hadLegacyAbsolutePaths = true;
        }
        migratedCount += professionalRelocation.migrated;
      }
      _professional = loadedProfessional;
      keyframes = loadedKeys;
      previewStrength = loadedStrength;
      _media = loadedMedia;
      _captionSidecars = loadedCaptions;
      _fontRefUris = loadedFonts;
      lastMigrationReport = root == null || root.isEmpty
          ? null
          : ProjectAssetMigrationReport(
              hadLegacyAbsolutePaths: hadLegacyAbsolutePaths,
              migratedCount: migratedCount,
              offlineEntryIds: List.unmodifiable(offlineEntryIds),
              missingFontRefs: List.unmodifiable(missingFontRefs),
              droppedUnresolvedProxies: droppedUnresolvedProxies,
            );
      final preservedSnapping = snapping;
      proxyMode = loadedMode;
      _clips = clips;
      markers = loadedMarkers;
      snapping = undoable ? preservedSnapping : loadedSnapping;
      _tracks = tracks;
      _appliedPrefabs = prefabs;
      playheadUs = playhead;
      inPointUs = loadedInPoint;
      outPointUs = loadedOutPoint;
      _prefabSeq = seq;
      mountedTemplateId = template;
      mountedTemplateLabel = templateLabel;
      // Group A #4: any successful restore replaces media/caption/font state,
      // including an undoable autosave snapshot restore.
      _invalidateActiveWebMediaRestore();
      if (undoable) {
        _editVersion++;
        final postRestoreFp = _panelEditFingerprint();
        if (postRestoreFp != preRestoreFp && preRestoreSnap != null) {
          final active = _panelSession;
          if (active != null) {
            _pushPanelLocalUndoEntry(active, preRestoreSnap);
            active.localRedo.clear();
            active.opCount += 1;
          } else {
            _pushGlobalUndoEntry(preRestoreSnap);
            _redo.clear();
          }
          _notifyHistoryRestored();
        }
      } else {
        _offlineScanEpoch++;
        _autoCloseMoveEnabled = false;
        keyframesExpanded = false;
        _pendingRetimeTransitionRemoval = null;
        _panelSession = null;
        _cachedPanelHasChangesVersion = -1;
        _osClipboardStatus = null;
        _osClipboardErrorCode = null;
        _clipboard = null;
        _clipboardClearEpoch += 1;
        _undo.clear();
        _redo.clear();
        _editVersion++;
        if (_skipNextSyncRestoreCancel) {
          _skipNextSyncRestoreCancel = false;
        } else {
          _cancelOldProjectTasksAndAdvanceGeneration(boundDraftId);
        }
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void setClipGain(String id, double value) {
    if (!value.isFinite || value < -60 || value > 12) return;
    final c = _clips.where((c) => c.id == id).firstOrNull;
    if (c == null) return;
    if (isTrackLocked(c.trackId)) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedEditRejected);
      notifyListeners();
      return;
    }
    if (c.gainDb == value) return;
    _pushUndo();
    _clips = [
      for (final c in _clips) c.id == id ? c.copyWith(gainDb: value) : c,
    ];
    _editVersion++;
    notifyProjectChanged(
      domain: ChangeDomain.audioGain,
      affectedClipIds: {id},
      affectedTrackIds: {c.trackId},
      affectedStartUs: c.startUs,
      affectedEndUs: c.endUs,
      reason: 'clip_gain_updated',
    );
    notifyListeners();
  }

  void toggleSnapping() {
    snapping = !snapping;
    notifyListeners();
  }

  void toggleMarker() {
    _pushUndo();
    markers = markers.contains(playheadUs)
        ? markers.where((m) => m != playheadUs).toList()
        : ([...markers, playheadUs]..sort());
    notifyListeners();
  }

  void setTrack(
    String id, {
    bool? muted,
    bool? solo,
    bool? locked,
    bool? visible,
    double? gainDb,
    bool? syncLock,
  }) {
    final existing = _tracks.where((t) => t.id == id).firstOrNull;
    if (existing == null) return;
    final updated = existing.copyWith(
      muted: muted,
      solo: solo,
      locked: locked,
      visible: visible,
      gainDb: gainDb,
      syncLock: syncLock,
    );
    if (updated.muted == existing.muted &&
        updated.solo == existing.solo &&
        updated.locked == existing.locked &&
        updated.visible == existing.visible &&
        updated.gainDb == existing.gainDb &&
        updated.syncLock == existing.syncLock) {
      return;
    }
    _pushUndo();
    _tracks = [
      for (final t in _tracks) t.id != id ? t : updated,
    ];
    _editVersion++;
    notifyListeners();
  }

  void addTrack(String kind) {
    if (!['V', 'A', 'C', 'FX'].contains(kind)) return;
    _pushUndo();
    var n = 1;
    while (_tracks.any((t) => t.id == '$kind$n')) {
      n++;
    }
    _tracks = [..._tracks, WorkbenchTrack(id: '$kind$n')];
    notifyListeners();
  }

  bool trackAudible(String id) {
    final t = trackById(id);
    return !t.muted && (!_tracks.any((t) => t.solo) || t.solo);
  }

  int snapPosition(String clipId, int us, {int toleranceUs = 100000}) {
    var result = us.clamp(0, 1 << 53);
    if (!snapping) return result;
    var distance = toleranceUs + 1;
    for (final edge in [
      0,
      playheadUs,
      for (final c in _clips)
        if (c.id != clipId) ...[c.startUs, c.endUs],
    ]) {
      final d = (edge - us).abs();
      if (d < distance && d <= toleranceUs) {
        result = edge;
        distance = d;
      }
    }
    return result;
  }

  /// Commit a single pointer transaction. Overlap and locked tracks fail closed.
  bool editClip(String id, {int? startUs, int? endUs, bool trimLeft = false}) {
    final matches = _clips.where((c) => c.id == id);
    if (matches.isEmpty) return false;
    final c = matches.first;
    if (isTrackLocked(c.trackId)) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedEditRejected);
      notifyListeners();
      return false;
    }
    final start = startUs ?? c.startUs;
    final end = endUs ?? (trimLeft ? c.endUs : start + c.durationUs);
    final source = trimLeft
        ? c.sourceInUs + ((start - c.startUs) * c.rate).round()
        : c.sourceInUs;
    if (start < 0 ||
        end <= start ||
        source < 0 ||
        _clips.any(
          (o) =>
              o.id != id &&
              o.trackId == c.trackId &&
              start < o.endUs &&
              end > o.startUs,
        )) {
      _setEditMessage(WorkbenchSessionI18n.boundaryOrOverlapRejected);
      notifyListeners();
      return false;
    }
    if (start == c.startUs && end == c.endUs) return false;
    _pushUndo();
    _clips = [
      for (final other in _clips)
        other.id == id
            ? other.copyWith(
                startUs: start,
                durationUs: end - start,
                sourceInUs: source,
              )
            : other,
    ];
    editMessage = null;
    notifyListeners();
    return true;
  }

  void trimSelectionToPlayhead({required bool left}) {
    if (selected.any((c) => isTrackLocked(c.trackId))) {
      _setEditMessage(WorkbenchSessionI18n.trackLockedClipRejected);
      notifyListeners();
    }
    final targets = selected.toList();
    if (targets.isEmpty) return;
    // One command for multi-selection; boundaries outside a clip are ignored.
    final valid = targets
        .where(
          (c) =>
              !isTrackLocked(c.trackId) &&
              playheadUs > c.startUs &&
              playheadUs < c.endUs,
        )
        .toList();
    if (valid.isEmpty) return;
    _pushUndo();
    _clips = [
      for (final c in _clips)
        !valid.any((v) => v.id == c.id)
            ? c
            : left
            ? c.copyWith(
                startUs: playheadUs,
                durationUs: c.endUs - playheadUs,
                sourceInUs:
                    c.sourceInUs + ((playheadUs - c.startUs) * c.rate).round(),
              )
            : c.copyWith(durationUs: playheadUs - c.startUs),
    ];
    notifyListeners();
  }

  void splitAllAtPlayhead() {
    if (!_clips.any(
      (c) =>
          !isTrackLocked(c.trackId) &&
          playheadUs > c.startUs &&
          playheadUs < c.endUs,
    )) {
      return;
    }
    final before = _clips;
    final active = _panelSession;
    final undoSeqBefore = _undoPushSeq;
    final localUndoSeqBefore = active?.localUndoPushSeq ?? 0;
    _clips = [for (final c in _clips) c.copyWith(selected: false)];
    splitAtPlayhead();
    // Preserve original selection in the inverse snapshot without mutating
    // pre-panel undo history or dropping snapshot fields.
    if (active != null) {
      if (active.localUndoPushSeq > localUndoSeqBefore &&
          active.localUndo.isNotEmpty) {
        active.localUndo[active.localUndo.length - 1] =
            active.localUndo.last.copyWith(clips: before);
      }
    } else if (_undoPushSeq > undoSeqBefore && _undo.isNotEmpty) {
      _undo[_undo.length - 1] = _undo.last.copyWith(clips: before);
    }
  }

  void undo() {
    _closeUndoCoalesceAtBoundary();
    if (_panelSession != null || _undo.isEmpty) return;
    final prevPlayheadUs = playheadUs;
    final popped = _undo.removeLast();
    final undoneLabel = popped.actionLabel;
    final undoneNested = popped.nestedEditContext;
    _appendHistoryEntry(
      _redo,
      _snap().copyWith(
        actionLabel: undoneLabel,
        nestedEditContext: undoneNested,
      ),
    );
    _restore(popped);
    _reanchorClockIfPlayheadClamped(prevPlayheadUs);
    if (preRenderSegments.isNotEmpty) {
      syncPreRenderSegmentsFromTimeline(notify: false);
    }
    professional.onNestedEditorHistoryRestored(undoneNested);
    _notifyHistoryRestored();
    notifyListeners();
  }

  void redo() {
    _closeUndoCoalesceAtBoundary();
    if (_panelSession != null || _redo.isEmpty) return;
    final prevPlayheadUs = playheadUs;
    final popped = _redo.removeLast();
    final redoneLabel = popped.actionLabel;
    final redoneNested = popped.nestedEditContext;
    _pushGlobalUndoEntry(
      _snap().copyWith(
        actionLabel: redoneLabel,
        nestedEditContext: redoneNested,
      ),
    );
    _restore(popped);
    _reanchorClockIfPlayheadClamped(prevPlayheadUs);
    if (preRenderSegments.isNotEmpty) {
      syncPreRenderSegmentsFromTimeline(notify: false);
    }
    professional.onNestedEditorHistoryRestored(redoneNested);
    _notifyHistoryRestored();
    notifyListeners();
  }

  /// Rebind the in-memory session to a draft. Auto-mounts a play-cover
  /// template when the draft carries a prefab id.
  void bindDraft({
    required String draftId,
    String? prefabId,
    String? prefabLabel,
  }) {
    if (boundDraftId == draftId) return;
    _offlineScanEpoch++;
    _invalidateActiveWebMediaRestore();
    _closeUndoCoalesceAtBoundary();
    _autoCloseMoveEnabled = false;
    keyframesExpanded = false;
    _pendingRetimeTransitionRemoval = null;
    _professional = {};
    professional.clearInputs();
    professional.clearNestedEditorOnDraftChange();
    professional.resetTransientSyncEditOptions();
    professional.resetRenderQueueForProjectSwitch();
    professional.setUnsavedQueueMigrationBlocked(false);
    _media = const [];
    proxyMode = ProxyMode.original;
    markers = [];
    snapping = true;
    keyframes = const [];
    previewStrength = 1;
    editMessage = null;
    final fresh = DesktopWorkbenchSession();
    _clips = List.of(fresh._clips);
    _tracks = List.of(fresh._tracks);
    fresh.dispose();
    playheadUs = 0;
    isPlaying = false;
    inPointUs = null;
    outPointUs = null;
    boundDraftId = draftId;
    _osClipboardStatus = null;
    _osClipboardErrorCode = null;
    _clipboard = null;
    _clipboardClearEpoch += 1;
    _cancelOldProjectTasksAndAdvanceGeneration(draftId);
    _skipNextSyncRestoreCancel = true;
    scheduleMicrotask(() {
      _skipNextSyncRestoreCancel = false;
    });
    clearAutosaveRecords();
    _appliedPrefabs = const [];
    _panelSession = null;
    _undo.clear();
    _redo.clear();
    _prefabSeq = 0;
    mountedTemplateId = null;
    mountedTemplateLabel = null;
    if (prefabId != null) {
      applyPrefab(
        assetId: prefabId,
        label: prefabLabel ?? prefabId,
        type: 'playCover',
      );
      return;
    }
    notifyListeners();
  }

  void applyPrefab({
    required String assetId,
    required String label,
    required String type,
    String? clipId,
  }) {
    _pushUndo();
    String? target = clipId;
    if (target == null) {
      for (final clip in _clips) {
        if (clip.selected) {
          target = clip.id;
          break;
        }
      }
    }
    _prefabSeq += 1;
    _appliedPrefabs = [
      ..._appliedPrefabs,
      AppliedPrefab(
        id: 'applied-$_prefabSeq',
        assetId: assetId,
        label: label,
        type: type,
        clipId: target,
        view:
            assetId.startsWith('look.') &&
                [
                  'front',
                  'back',
                  'left',
                  'right',
                ].contains(assetId.split('.').last)
            ? assetId.split('.').last
            : 'front',
        expression: type == 'lookExpression'
            ? assetId.split('.').last
            : 'neutral',
      ),
    ];
    if (type == 'playCover') {
      mountedTemplateId = assetId;
      mountedTemplateLabel = label;
    }
    final targetClip = target == null
        ? null
        : _clips.where((c) => c.id == target).firstOrNull;
    notifyProjectChanged(
      domain: ChangeDomain.videoEffect,
      affectedClipIds: target == null ? const {} : {target},
      affectedStartUs: targetClip?.startUs,
      affectedEndUs: targetClip?.endUs,
      reason: 'prefab_applied:$assetId',
    );
    notifyListeners();
  }

  void removePrefab(String appliedId) {
    final match = _appliedPrefabs.where((item) => item.id == appliedId);
    if (match.isEmpty) return;
    _pushUndo();
    final removed = match.first;
    _appliedPrefabs = [
      for (final item in _appliedPrefabs)
        if (item.id != appliedId) item,
    ];
    if (removed.assetId == mountedTemplateId &&
        !_appliedPrefabs.any((item) => item.assetId == mountedTemplateId)) {
      mountedTemplateId = null;
      mountedTemplateLabel = null;
    }
    final targetClip = removed.clipId == null
        ? null
        : _clips.where((c) => c.id == removed.clipId).firstOrNull;
    notifyProjectChanged(
      domain: ChangeDomain.videoEffect,
      affectedClipIds: removed.clipId == null ? const {} : {removed.clipId!},
      affectedStartUs: targetClip?.startUs,
      affectedEndUs: targetClip?.endUs,
      reason: 'prefab_removed:${removed.assetId}',
    );
    notifyListeners();
  }

  void setLeftFraction(double value) {
    leftFraction = _clampPane(value, minLeftFraction, 0.4);
    notifyListeners();
  }

  void setRightFraction(double value) {
    rightFraction = _clampPane(value, minRightFraction, 0.45);
    notifyListeners();
  }

  void setTimelineFraction(double value) {
    timelineFraction = value.clamp(minTimelineFraction, maxTimelineFraction);
    notifyListeners();
  }

  void resetLayout() {
    leftFraction = defaultLeftFraction;
    rightFraction = defaultRightFraction;
    timelineFraction = defaultTimelineFraction;
    leftCollapsed = false;
    notifyListeners();
  }

  void focusMediaBin() {
    leftMediaTabIndex = 1;
    notifyListeners();
  }

  void openInterchangeRail() {
    professional.requestLeavePanelSession(
      destinationLabel: WorkbenchSessionI18n.destinationExchange(_activeLocale),
      onLeave: () {
        rightRail = WorkbenchRightRailKind.interchange;
        exportRailShowDeliveryHost = false;
        drawerTool = null;
        settingsOpen = false;
        professional.selectInspector('');
        notifyListeners();
      },
    );
  }

  void openReviewRail() {
    professional.requestLeavePanelSession(
      destinationLabel: WorkbenchSessionI18n.destinationReview(_activeLocale),
      onLeave: () {
        rightRail = WorkbenchRightRailKind.review;
        exportRailShowDeliveryHost = false;
        drawerTool = null;
        settingsOpen = false;
        professional.selectInspector('');
        notifyListeners();
      },
    );
  }

  void openExportRail({bool includeDeliveryHost = false}) {
    professional.requestLeavePanelSession(
      destinationLabel: WorkbenchSessionI18n.destinationExport(_activeLocale),
      onLeave: () {
        rightRail = WorkbenchRightRailKind.export;
        exportRailShowDeliveryHost = includeDeliveryHost;
        drawerTool = null;
        settingsOpen = false;
        professional.selectInspector('');
        notifyListeners();
      },
    );
  }

  void openDeliveryCheckRail() {
    professional.requestLeavePanelSession(
      destinationLabel: WorkbenchSessionI18n.destinationDeliveryCheck(_activeLocale),
      onLeave: () {
        rightRail = WorkbenchRightRailKind.delivery;
        exportRailShowDeliveryHost = false;
        drawerTool = null;
        settingsOpen = false;
        professional.selectInspector('');
        notifyListeners();
      },
    );
  }

  void closeRightRail() {
    rightRail = WorkbenchRightRailKind.tools;
    exportRailShowDeliveryHost = false;
    notifyListeners();
  }

  void refreshUi() => notifyListeners();

  void openDrawer(StudioFeatureEntry entry) {
    rightRail = WorkbenchRightRailKind.tools;
    exportRailShowDeliveryHost = false;
    if (!workbenchDrawerEntries.contains(entry)) return;
    drawerTool = entry;
    notifyListeners();
  }

  void openSettings([StudioFeatureEntry? entry]) {
    if (entry != null && !settingsCenterEntries.contains(entry)) return;
    professional.requestLeavePanelSession(
      destinationLabel: WorkbenchSessionI18n.destinationSettings(_activeLocale),
      onLeave: () {
        settingsOpen = true;
        settingsEntry = entry;
        notifyListeners();
      },
    );
  }

  void closeSettings() {
    settingsOpen = false;
    settingsEntry = null;
    notifyListeners();
  }

  void _nudgePlayhead(int delta) {
    playbackClock.stop();
    _lastClockDeliveryFrameIndex = null;
    playheadUs = (playheadUs + delta).clamp(0, timelineDurationUs);
    isPlaying = false;
  }

  void _pushUndo() {
    _editVersion++;
    if (_transactionDepth > 0) return;
    final coalesceOwner = _undoCoalesceOwner;
    var coalesceFirstPush = false;
    if (coalesceOwner != null) {
      if (identical(_activeCoalesceWriteOwner, coalesceOwner)) {
        if (_undoCoalescePushed) return;
        coalesceFirstPush = true;
      } else {
        // Unrelated write while a caption field holds focus: close the
        // caption group first, then record this write as its own step.
        endUndoCoalesce(coalesceOwner, notify: false);
      }
    }
    final active = _panelSession;
    if (active != null) {
      if (active.inLocalGroup) return;
      if (coalesceFirstPush) {
        _undoCoalesceSavedRedo = List<_Snapshot>.of(active.localRedo);
        _undoCoalesceEvictedEntry =
            active.localUndo.length >= maxHistoryEntries &&
                active.localUndo.isNotEmpty
            ? active.localUndo.first
            : null;
      }
      final snap = _snap();
      _pushPanelLocalUndoEntry(active, snap);
      active.localRedo.clear();
      active.opCount += 1;
      if (coalesceFirstPush) {
        _undoCoalescePushedEntry = snap;
        _undoCoalescePushed = true;
      }
      return;
    }
    if (coalesceFirstPush) {
      _undoCoalesceSavedRedo = List<_Snapshot>.of(_redo);
      _undoCoalesceEvictedEntry =
          _undo.length >= maxHistoryEntries && _undo.isNotEmpty
          ? _undo.first
          : null;
    }
    final snap = _snap();
    _pushGlobalUndoEntry(snap);
    _redo.clear();
    if (coalesceFirstPush) {
      _undoCoalescePushedEntry = snap;
      _undoCoalescePushed = true;
    }
  }

  _Snapshot _snap() => _Snapshot(
    professional: _deepCopyJsonMap(_professional),
    clips: [for (final c in _clips) c],
    tracks: [for (final t in _tracks) t],
    playheadUs: playheadUs,
    appliedPrefabs: [for (final item in _appliedPrefabs) item],
    mountedTemplateId: mountedTemplateId,
    mountedTemplateLabel: mountedTemplateLabel,
    prefabSeq: _prefabSeq,
    markers: List.of(markers),
    snapping: snapping,
    media: List.of(_media),
    captionSidecars: List.of(_captionSidecars),
    fontRefUris: Map.of(_fontRefUris),
    proxyMode: proxyMode,
    keyframes: keyframes,
    previewStrength: previewStrength,
    inPointUs: inPointUs,
    outPointUs: outPointUs,
  );

  /// While playing, a restore that had to clamp the kept playhead (timeline
  /// got shorter) re-anchors the playback clock so it restarts from the
  /// clamped position instead of drifting from the old anchor.
  void _reanchorClockIfPlayheadClamped(int prevPlayheadUs) {
    if (isPlaying && playheadUs != prevPlayheadUs) {
      playbackClock.stop();
      _lastClockDeliveryFrameIndex = null;
    }
  }

  void _restore(_Snapshot snap) {
    _offlineScanEpoch++;
    _invalidateActiveWebMediaRestore();
    _professional = _deepCopyJsonMap(snap.professional);
    _media = List.of(snap.media);
    _captionSidecars = List.of(snap.captionSidecars);
    _fontRefUris = Map.of(snap.fontRefUris);
    proxyMode = snap.proxyMode;
    keyframes = snap.keyframes;
    previewStrength = snap.previewStrength;
    _clips = [for (final c in snap.clips) c];
    _tracks = [for (final t in snap.tracks) t];
    // LP-10 / LP-11: undo / redo / panel cancel keep the user's current
    // playhead instead of restoring the snapshot playhead; only clamp it when
    // the restored timeline is shorter. The snapshot still records playheadUs
    // so snapshot construction stays unchanged.
    playheadUs = playheadUs.clamp(0, timelineDurationUs);
    _appliedPrefabs = [for (final item in snap.appliedPrefabs) item];
    mountedTemplateId = snap.mountedTemplateId;
    mountedTemplateLabel = snap.mountedTemplateLabel;
    _prefabSeq = snap.prefabSeq;
    markers = List.of(snap.markers);
    // Snapping is an edit preference: keep current snapping across undo/redo/cancel.
    inPointUs = snap.inPointUs;
    outPointUs = snap.outPointUs;
    _editVersion++;
  }

  double _clampPane(double value, double min, double max) =>
      value.clamp(min, max);
}
