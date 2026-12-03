import 'package:studio_contracts/studio_contracts.dart';

import 'json_values.dart';
import 'multicam_codes.dart';
import 'multicam_sync_planner.dart';

const String multicamSwitchSessionSchemaVersion =
    'studio.multicamSwitchSession.v1';
const String multicamFlattenedEditPlanSchemaVersion =
    'studio.multicamFlattenedEditPlan.v1';

/// Audio policy applied when flattening a multicam switch session.
enum MulticamAudioMode { audioFollowVideo, lockedMasterAudio }

/// One video-angle change on the synchronized timeline.
final class MulticamSwitchPoint {
  MulticamSwitchPoint({
    required this.atMs,
    required this.angleId,
    this.transitionKind = defaultTransitionKind,
    this.note,
  }) {
    if (angleId.isEmpty) {
      throw ArgumentError('angleId must not be empty');
    }
    if (transitionKind.isEmpty) {
      throw ArgumentError('transitionKind must not be empty');
    }
  }

  static const defaultTransitionKind = 'cut';

  final int atMs;
  final String angleId;
  final String transitionKind;
  final String? note;

  Map<String, dynamic> toJson() => {
    'atMs': atMs,
    'angleId': angleId,
    'transitionKind': transitionKind,
    if (note != null) 'note': note,
  };

  factory MulticamSwitchPoint.fromJson(Map<String, dynamic> j) =>
      MulticamSwitchPoint(
        atMs: integer(j['atMs'] ?? j['at_ms']),
        angleId: (j['angleId'] as String?) ?? (j['angle_id'] as String?) ?? '',
        transitionKind:
            (j['transitionKind'] as String?) ??
            (j['transition_kind'] as String?) ??
            defaultTransitionKind,
        note: optionalString(j['note']),
      );

  @override
  bool operator ==(Object other) =>
      other is MulticamSwitchPoint &&
      other.atMs == atMs &&
      other.angleId == angleId &&
      other.transitionKind == transitionKind &&
      other.note == note;

  @override
  int get hashCode => Object.hash(atMs, angleId, transitionKind, note);
}

/// One contiguous video or audio instruction on the flattened timeline.
final class MulticamTimelineEditOp {
  MulticamTimelineEditOp({
    required this.kind,
    required this.timelineStartMs,
    required this.timelineEndMs,
    required this.angleId,
    required this.mediaRef,
    required this.sourceInMs,
    required this.sourceOutMs,
    this.transitionKind,
    this.note,
  }) : durationMs = timelineEndMs - timelineStartMs {
    if (kind != MulticamTimelineEditKind.video &&
        kind != MulticamTimelineEditKind.audio) {
      throw ArgumentError('unsupported edit kind');
    }
    if (angleId.isEmpty) throw ArgumentError('angleId must not be empty');
    if (mediaRef.isEmpty) throw ArgumentError('mediaRef must not be empty');
    if (timelineStartMs < 0) {
      throw ArgumentError('timelineStartMs must be >= 0');
    }
    if (timelineEndMs <= timelineStartMs) {
      throw ArgumentError('timelineEndMs must be > timelineStartMs');
    }
    if (sourceInMs < 0) throw ArgumentError('sourceInMs must be >= 0');
    if (sourceOutMs <= sourceInMs) {
      throw ArgumentError('sourceOutMs must be > sourceInMs');
    }
    if (sourceOutMs - sourceInMs != durationMs) {
      throw ArgumentError('sourceOutMs - sourceInMs must equal durationMs');
    }
  }

  final MulticamTimelineEditKind kind;
  final int timelineStartMs;
  final int timelineEndMs;
  final int durationMs;
  final String angleId;
  final String mediaRef;
  final int sourceInMs;
  final int sourceOutMs;
  final String? transitionKind;
  final String? note;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'timelineStartMs': timelineStartMs,
    'timelineEndMs': timelineEndMs,
    'durationMs': durationMs,
    'angleId': angleId,
    'mediaRef': mediaRef,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    if (transitionKind != null) 'transitionKind': transitionKind,
    if (note != null) 'note': note,
  };

  factory MulticamTimelineEditOp.fromJson(
    Map<String, dynamic> j,
  ) => MulticamTimelineEditOp(
    kind: MulticamTimelineEditKind.values.byName(
      (j['kind'] as String?) ?? 'video',
    ),
    timelineStartMs: integer(j['timelineStartMs'] ?? j['timeline_start_ms']),
    timelineEndMs: integer(j['timelineEndMs'] ?? j['timeline_end_ms']),
    angleId: (j['angleId'] as String?) ?? (j['angle_id'] as String?) ?? '',
    mediaRef: (j['mediaRef'] as String?) ?? (j['media_ref'] as String?) ?? '',
    sourceInMs: integer(j['sourceInMs'] ?? j['source_in_ms']),
    sourceOutMs: integer(j['sourceOutMs'] ?? j['source_out_ms']),
    transitionKind: optionalString(j['transitionKind'] ?? j['transition_kind']),
    note: optionalString(j['note']),
  );

  @override
  bool operator ==(Object other) =>
      other is MulticamTimelineEditOp &&
      other.kind == kind &&
      other.timelineStartMs == timelineStartMs &&
      other.timelineEndMs == timelineEndMs &&
      other.durationMs == durationMs &&
      other.angleId == angleId &&
      other.mediaRef == mediaRef &&
      other.sourceInMs == sourceInMs &&
      other.sourceOutMs == sourceOutMs &&
      other.transitionKind == transitionKind &&
      other.note == note;

  @override
  int get hashCode => Object.hash(
    kind,
    timelineStartMs,
    timelineEndMs,
    durationMs,
    angleId,
    mediaRef,
    sourceInMs,
    sourceOutMs,
    transitionKind,
    note,
  );
}

enum MulticamTimelineEditKind { video, audio }

/// Flattened, gapless timeline instructions produced by a switch session.
final class MulticamFlattenedEditPlan {
  MulticamFlattenedEditPlan({
    required this.timelineStartMs,
    required this.timelineEndMs,
    required this.audioMode,
    required List<MulticamTimelineEditOp> videoSegments,
    required List<MulticamTimelineEditOp> audioSegments,
    List<MulticamSwitchPoint> switchPoints = const [],
    this.masterAudioAngleId,
    this.schemaVersion = multicamFlattenedEditPlanSchemaVersion,
  }) : videoSegments = List.unmodifiable(
         List<MulticamTimelineEditOp>.from(videoSegments),
       ),
       audioSegments = List.unmodifiable(
         List<MulticamTimelineEditOp>.from(audioSegments),
       ),
       switchPoints = List.unmodifiable(
         List<MulticamSwitchPoint>.from(switchPoints),
       ),
       durationMs = timelineEndMs - timelineStartMs {
    if (schemaVersion != multicamFlattenedEditPlanSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    if (timelineStartMs < 0) {
      throw ArgumentError('timelineStartMs must be >= 0');
    }
    if (timelineEndMs <= timelineStartMs) {
      throw ArgumentError('timelineEndMs must be > timelineStartMs');
    }
    _assertContiguous(
      this.videoSegments,
      expectedKind: MulticamTimelineEditKind.video,
    );
    for (final segment in this.audioSegments) {
      if (segment.kind != MulticamTimelineEditKind.audio) {
        throw ArgumentError('audioSegments must only contain audio ops');
      }
    }
    if (this.videoSegments.isEmpty) {
      throw ArgumentError('videoSegments must not be empty');
    }
    if (this.videoSegments.first.timelineStartMs != timelineStartMs ||
        this.videoSegments.last.timelineEndMs != timelineEndMs) {
      throw ArgumentError('videoSegments must cover the edit range exactly');
    }
  }

  final String schemaVersion;
  final int timelineStartMs;
  final int timelineEndMs;
  final int durationMs;
  final MulticamAudioMode audioMode;
  final String? masterAudioAngleId;
  final List<MulticamTimelineEditOp> videoSegments;
  final List<MulticamTimelineEditOp> audioSegments;
  final List<MulticamSwitchPoint> switchPoints;

  void _assertContiguous(
    List<MulticamTimelineEditOp> segments, {
    required MulticamTimelineEditKind expectedKind,
  }) {
    MulticamTimelineEditOp? previous;
    for (final segment in segments) {
      if (segment.kind != expectedKind) {
        throw ArgumentError('unexpected edit kind ${segment.kind.name}');
      }
      if (previous != null &&
          segment.timelineStartMs != previous.timelineEndMs) {
        throw ArgumentError('segments must be contiguous and gapless');
      }
      previous = segment;
    }
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'timelineStartMs': timelineStartMs,
    'timelineEndMs': timelineEndMs,
    'durationMs': durationMs,
    'audioMode': audioMode.name,
    if (masterAudioAngleId != null) 'masterAudioAngleId': masterAudioAngleId,
    'videoSegments': videoSegments.map((s) => s.toJson()).toList(),
    'audioSegments': audioSegments.map((s) => s.toJson()).toList(),
    'switchPoints': switchPoints.map((s) => s.toJson()).toList(),
  };

  factory MulticamFlattenedEditPlan.fromJson(Map<String, dynamic> j) =>
      MulticamFlattenedEditPlan(
        schemaVersion:
            (j['schemaVersion'] as String?) ??
            (j['schema_version'] as String?) ??
            multicamFlattenedEditPlanSchemaVersion,
        timelineStartMs: integer(
          j['timelineStartMs'] ?? j['timeline_start_ms'],
        ),
        timelineEndMs: integer(j['timelineEndMs'] ?? j['timeline_end_ms']),
        audioMode: MulticamAudioMode.values.byName(
          (j['audioMode'] as String?) ??
              (j['audio_mode'] as String?) ??
              'audioFollowVideo',
        ),
        masterAudioAngleId: optionalString(
          j['masterAudioAngleId'] ?? j['master_audio_angle_id'],
        ),
        videoSegments: [
          for (final item
              in (j['videoSegments'] as List? ??
                  j['video_segments'] as List? ??
                  const []))
            MulticamTimelineEditOp.fromJson(object(item)),
        ],
        audioSegments: [
          for (final item
              in (j['audioSegments'] as List? ??
                  j['audio_segments'] as List? ??
                  const []))
            MulticamTimelineEditOp.fromJson(object(item)),
        ],
        switchPoints: [
          for (final item
              in (j['switchPoints'] as List? ??
                  j['switch_points'] as List? ??
                  const []))
            MulticamSwitchPoint.fromJson(object(item)),
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is MulticamFlattenedEditPlan &&
      other.schemaVersion == schemaVersion &&
      other.timelineStartMs == timelineStartMs &&
      other.timelineEndMs == timelineEndMs &&
      other.audioMode == audioMode &&
      other.masterAudioAngleId == masterAudioAngleId &&
      listEquals(other.videoSegments, videoSegments) &&
      listEquals(other.audioSegments, audioSegments) &&
      listEquals(other.switchPoints, switchPoints);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    timelineStartMs,
    timelineEndMs,
    audioMode,
    masterAudioAngleId,
    Object.hashAll(videoSegments),
    Object.hashAll(audioSegments),
    Object.hashAll(switchPoints),
  );
}

/// Immutable snapshot of a [MulticamSwitchSession].
final class MulticamSwitchSnapshot {
  MulticamSwitchSnapshot({
    required this.syncPlan,
    required this.audioMode,
    required this.initialAngleId,
    required this.editStartMs,
    required this.editEndMs,
    required List<MulticamSwitchPoint> switchPoints,
    this.masterAudioAngleId,
    this.minSwitchIntervalMs = 0,
    this.schemaVersion = multicamSwitchSessionSchemaVersion,
  }) : switchPoints = List.unmodifiable(
         List<MulticamSwitchPoint>.from(switchPoints),
       ) {
    if (schemaVersion != multicamSwitchSessionSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    if (initialAngleId.isEmpty) {
      throw ArgumentError('initialAngleId must not be empty');
    }
    if (minSwitchIntervalMs < 0) {
      throw ArgumentError('minSwitchIntervalMs must be >= 0');
    }
    if (editEndMs <= editStartMs) {
      throw ArgumentError('editEndMs must be > editStartMs');
    }
  }

  final String schemaVersion;
  final MulticamSyncPlan syncPlan;
  final MulticamAudioMode audioMode;
  final String? masterAudioAngleId;
  final String initialAngleId;
  final int editStartMs;
  final int editEndMs;
  final int minSwitchIntervalMs;
  final List<MulticamSwitchPoint> switchPoints;

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'syncPlan': syncPlan.toJson(),
    'audioMode': audioMode.name,
    if (masterAudioAngleId != null) 'masterAudioAngleId': masterAudioAngleId,
    'initialAngleId': initialAngleId,
    'editStartMs': editStartMs,
    'editEndMs': editEndMs,
    'minSwitchIntervalMs': minSwitchIntervalMs,
    'switchPoints': switchPoints.map((s) => s.toJson()).toList(),
  };

  factory MulticamSwitchSnapshot.fromJson(Map<String, dynamic> j) =>
      MulticamSwitchSnapshot(
        schemaVersion:
            (j['schemaVersion'] as String?) ??
            (j['schema_version'] as String?) ??
            multicamSwitchSessionSchemaVersion,
        syncPlan: MulticamSyncPlan.fromJson(
          object(j['syncPlan'] ?? j['sync_plan']),
        ),
        audioMode: MulticamAudioMode.values.byName(
          (j['audioMode'] as String?) ??
              (j['audio_mode'] as String?) ??
              'audioFollowVideo',
        ),
        masterAudioAngleId: optionalString(
          j['masterAudioAngleId'] ?? j['master_audio_angle_id'],
        ),
        initialAngleId:
            (j['initialAngleId'] as String?) ??
            (j['initial_angle_id'] as String?) ??
            '',
        editStartMs: integer(j['editStartMs'] ?? j['edit_start_ms']),
        editEndMs: integer(j['editEndMs'] ?? j['edit_end_ms']),
        minSwitchIntervalMs: integer(
          j['minSwitchIntervalMs'] ?? j['min_switch_interval_ms'] ?? 0,
        ),
        switchPoints: [
          for (final item
              in (j['switchPoints'] as List? ??
                  j['switch_points'] as List? ??
                  const []))
            MulticamSwitchPoint.fromJson(object(item)),
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is MulticamSwitchSnapshot &&
      other.schemaVersion == schemaVersion &&
      other.syncPlan == syncPlan &&
      other.audioMode == audioMode &&
      other.masterAudioAngleId == masterAudioAngleId &&
      other.initialAngleId == initialAngleId &&
      other.editStartMs == editStartMs &&
      other.editEndMs == editEndMs &&
      other.minSwitchIntervalMs == minSwitchIntervalMs &&
      listEquals(other.switchPoints, switchPoints);

  @override
  int get hashCode => Object.hash(
    schemaVersion,
    syncPlan,
    audioMode,
    masterAudioAngleId,
    initialAngleId,
    editStartMs,
    editEndMs,
    minSwitchIntervalMs,
    Object.hashAll(switchPoints),
  );
}

/// Immutable live switch session. Mutations return a new session.
final class MulticamSwitchSession {
  MulticamSwitchSession._(this.snapshot);

  factory MulticamSwitchSession.fromSnapshot(MulticamSwitchSnapshot snapshot) {
    final normalized = MulticamAngleSwitcher().normalize(snapshot);
    return MulticamSwitchSession._(normalized);
  }

  final MulticamSwitchSnapshot snapshot;

  MulticamSyncPlan get syncPlan => snapshot.syncPlan;
  MulticamAudioMode get audioMode => snapshot.audioMode;
  String? get masterAudioAngleId => snapshot.masterAudioAngleId;
  String get initialAngleId => snapshot.initialAngleId;
  int get editStartMs => snapshot.editStartMs;
  int get editEndMs => snapshot.editEndMs;
  int get minSwitchIntervalMs => snapshot.minSwitchIntervalMs;
  List<MulticamSwitchPoint> get switchPoints => snapshot.switchPoints;

  MulticamSwitchSnapshot toSnapshot() => snapshot;

  MulticamSwitchSession addSwitch(MulticamSwitchPoint point) =>
      MulticamAngleSwitcher().addSwitch(this, point);

  MulticamSwitchSession addSwitches(Iterable<MulticamSwitchPoint> points) =>
      MulticamAngleSwitcher().addSwitches(this, points);

  MulticamFlattenedEditPlan flattenToTimeline() =>
      MulticamAngleSwitcher().flattenToTimeline(this);

  Map<String, dynamic> toJson() => snapshot.toJson();

  factory MulticamSwitchSession.fromJson(Map<String, dynamic> j) =>
      MulticamSwitchSession.fromSnapshot(MulticamSwitchSnapshot.fromJson(j));

  @override
  bool operator ==(Object other) =>
      other is MulticamSwitchSession && other.snapshot == snapshot;

  @override
  int get hashCode => snapshot.hashCode;
}

/// Real-time angle switcher that flattens to a standard timeline edit plan.
final class MulticamAngleSwitcher {
  const MulticamAngleSwitcher();

  /// Open a new immutable session on an existing [syncPlan].
  MulticamSwitchSession create({
    required MulticamSyncPlan syncPlan,
    required String initialAngleId,
    MulticamAudioMode audioMode = MulticamAudioMode.audioFollowVideo,
    String? masterAudioAngleId,
    int? editStartMs,
    int? editEndMs,
    int minSwitchIntervalMs = 0,
    List<MulticamSwitchPoint> switchPoints = const [],
  }) {
    final start = editStartMs ?? syncPlan.timelineStartMs;
    final end = editEndMs ?? syncPlan.timelineEndMs;
    if (start < syncPlan.timelineStartMs || end > syncPlan.timelineEndMs) {
      throw const StudioException(multicamSwitchOutOfRange, 'editRange');
    }
    if (end <= start) {
      throw const StudioException(multicamSwitchOutOfRange, 'editRange');
    }
    if (minSwitchIntervalMs < 0) {
      throw const StudioException(multicamSwitchInvalid, 'minSwitchIntervalMs');
    }
    _requireAngle(syncPlan, initialAngleId, path: 'initialAngleId');
    if (audioMode == MulticamAudioMode.lockedMasterAudio) {
      final master = masterAudioAngleId;
      if (master == null || master.isEmpty) {
        throw const StudioException(
          multicamSwitchInvalid,
          'masterAudioAngleId',
        );
      }
      _requireAngle(syncPlan, master, path: 'masterAudioAngleId');
    } else if (masterAudioAngleId != null &&
        !syncPlan.hasAngle(masterAudioAngleId)) {
      throw StudioException(multicamSwitchInvalid, 'masterAudioAngleId');
    }

    final snapshot = MulticamSwitchSnapshot(
      syncPlan: syncPlan,
      audioMode: audioMode,
      masterAudioAngleId: audioMode == MulticamAudioMode.lockedMasterAudio
          ? masterAudioAngleId
          : masterAudioAngleId,
      initialAngleId: initialAngleId,
      editStartMs: start,
      editEndMs: end,
      minSwitchIntervalMs: minSwitchIntervalMs,
      switchPoints: switchPoints,
    );
    return MulticamSwitchSession.fromSnapshot(snapshot);
  }

  MulticamSwitchSnapshot normalize(MulticamSwitchSnapshot snapshot) {
    final plan = snapshot.syncPlan;
    _requireAngle(plan, snapshot.initialAngleId, path: 'initialAngleId');
    if (snapshot.audioMode == MulticamAudioMode.lockedMasterAudio) {
      final master = snapshot.masterAudioAngleId;
      if (master == null || master.isEmpty || !plan.hasAngle(master)) {
        throw const StudioException(
          multicamSwitchInvalid,
          'masterAudioAngleId',
        );
      }
    }
    if (snapshot.editStartMs < plan.timelineStartMs ||
        snapshot.editEndMs > plan.timelineEndMs ||
        snapshot.editEndMs <= snapshot.editStartMs) {
      throw const StudioException(multicamSwitchOutOfRange, 'editRange');
    }

    final points = [...snapshot.switchPoints];
    final hasStart = points.any((p) => p.atMs == snapshot.editStartMs);
    if (!hasStart) {
      points.add(
        MulticamSwitchPoint(
          atMs: snapshot.editStartMs,
          angleId: snapshot.initialAngleId,
        ),
      );
    }

    points.sort((a, b) {
      final byTime = a.atMs.compareTo(b.atMs);
      if (byTime != 0) return byTime;
      return a.angleId.compareTo(b.angleId);
    });

    for (final point in points) {
      if (point.atMs < snapshot.editStartMs ||
          point.atMs >= snapshot.editEndMs) {
        throw StudioException(multicamSwitchOutOfRange, 'switchPoints.atMs');
      }
      _requireAngle(plan, point.angleId, path: 'switchPoints.${point.angleId}');
      final alignment = plan.alignment(point.angleId);
      if (!alignment.covers(point.atMs)) {
        throw StudioException(
          multicamSwitchOutOfRange,
          'switchPoints.${point.angleId}',
        );
      }
    }

    // Same-timestamp, different-angle cuts are a conflict even when one of
    // the cuts would later be dropped as a consecutive-angle redundant.
    for (var i = 1; i < points.length; i++) {
      if (points[i].atMs == points[i - 1].atMs &&
          points[i].angleId != points[i - 1].angleId) {
        throw StudioException(
          multicamSwitchConflict,
          'switchPoints.${points[i].atMs}',
        );
      }
    }

    final normalized = <MulticamSwitchPoint>[];
    for (final point in points) {
      if (normalized.isNotEmpty) {
        final previous = normalized.last;
        if (previous.atMs == point.atMs || previous.angleId == point.angleId) {
          continue;
        }
      }
      normalized.add(point);
    }

    if (snapshot.minSwitchIntervalMs > 0) {
      for (var i = 1; i < normalized.length; i++) {
        if (normalized[i].atMs - normalized[i - 1].atMs <
            snapshot.minSwitchIntervalMs) {
          throw StudioException(
            multicamSwitchConflict,
            'switchPoints.${normalized[i].atMs}',
          );
        }
      }
    }

    if (normalized.isEmpty || normalized.first.atMs != snapshot.editStartMs) {
      throw const StudioException(multicamSwitchInvalid, 'switchPoints');
    }

    // Coverage of each interval is checked at flatten / here so invalid
    // sessions never escape normalize().
    for (var i = 0; i < normalized.length; i++) {
      final start = normalized[i].atMs;
      final end = i + 1 < normalized.length
          ? normalized[i + 1].atMs
          : snapshot.editEndMs;
      final alignment = plan.alignment(normalized[i].angleId);
      if (!alignment.coversRange(start, end)) {
        throw StudioException(
          multicamSwitchOutOfRange,
          'switchPoints.${normalized[i].angleId}',
        );
      }
    }

    return MulticamSwitchSnapshot(
      schemaVersion: snapshot.schemaVersion,
      syncPlan: snapshot.syncPlan,
      audioMode: snapshot.audioMode,
      masterAudioAngleId: snapshot.masterAudioAngleId,
      initialAngleId: snapshot.initialAngleId,
      editStartMs: snapshot.editStartMs,
      editEndMs: snapshot.editEndMs,
      minSwitchIntervalMs: snapshot.minSwitchIntervalMs,
      switchPoints: normalized,
    );
  }

  MulticamSwitchSession addSwitch(
    MulticamSwitchSession session,
    MulticamSwitchPoint point,
  ) {
    return addSwitches(session, [point]);
  }

  MulticamSwitchSession addSwitches(
    MulticamSwitchSession session,
    Iterable<MulticamSwitchPoint> points,
  ) {
    final next = MulticamSwitchSnapshot(
      schemaVersion: session.snapshot.schemaVersion,
      syncPlan: session.syncPlan,
      audioMode: session.audioMode,
      masterAudioAngleId: session.masterAudioAngleId,
      initialAngleId: session.initialAngleId,
      editStartMs: session.editStartMs,
      editEndMs: session.editEndMs,
      minSwitchIntervalMs: session.minSwitchIntervalMs,
      switchPoints: [...session.switchPoints, ...points],
    );
    return MulticamSwitchSession.fromSnapshot(next);
  }

  MulticamFlattenedEditPlan flattenToTimeline(MulticamSwitchSession session) {
    final snapshot = normalize(session.snapshot);
    final plan = snapshot.syncPlan;
    final video = <MulticamTimelineEditOp>[];
    for (var i = 0; i < snapshot.switchPoints.length; i++) {
      final point = snapshot.switchPoints[i];
      final start = point.atMs;
      final end = i + 1 < snapshot.switchPoints.length
          ? snapshot.switchPoints[i + 1].atMs
          : snapshot.editEndMs;
      video.add(_op(plan, point, start, end, MulticamTimelineEditKind.video));
    }

    final List<MulticamTimelineEditOp> audio;
    switch (snapshot.audioMode) {
      case MulticamAudioMode.audioFollowVideo:
        audio = [
          for (final segment in video)
            MulticamTimelineEditOp(
              kind: MulticamTimelineEditKind.audio,
              timelineStartMs: segment.timelineStartMs,
              timelineEndMs: segment.timelineEndMs,
              angleId: segment.angleId,
              mediaRef: segment.mediaRef,
              sourceInMs: segment.sourceInMs,
              sourceOutMs: segment.sourceOutMs,
              transitionKind: segment.transitionKind,
              note: segment.note,
            ),
        ];
      case MulticamAudioMode.lockedMasterAudio:
        final masterId = snapshot.masterAudioAngleId!;
        final master = plan.alignment(masterId);
        final audioStart = snapshot.editStartMs > master.timelineStartMs
            ? snapshot.editStartMs
            : master.timelineStartMs;
        final audioEnd = snapshot.editEndMs < master.timelineEndMs
            ? snapshot.editEndMs
            : master.timelineEndMs;
        if (audioEnd <= audioStart) {
          throw StudioException(multicamSwitchOutOfRange, 'masterAudioAngleId');
        }
        audio = [
          MulticamTimelineEditOp(
            kind: MulticamTimelineEditKind.audio,
            timelineStartMs: audioStart,
            timelineEndMs: audioEnd,
            angleId: master.angleId,
            mediaRef: master.mediaRef,
            sourceInMs: master.sourceTimeAt(audioStart),
            sourceOutMs: master.sourceTimeAt(audioEnd),
          ),
        ];
    }

    return MulticamFlattenedEditPlan(
      timelineStartMs: snapshot.editStartMs,
      timelineEndMs: snapshot.editEndMs,
      audioMode: snapshot.audioMode,
      masterAudioAngleId: snapshot.masterAudioAngleId,
      videoSegments: video,
      audioSegments: audio,
      switchPoints: snapshot.switchPoints,
    );
  }

  static void _requireAngle(
    MulticamSyncPlan plan,
    String angleId, {
    required String path,
  }) {
    if (angleId.isEmpty || !plan.hasAngle(angleId)) {
      throw StudioException(multicamSwitchInvalid, path);
    }
  }

  static MulticamTimelineEditOp _op(
    MulticamSyncPlan plan,
    MulticamSwitchPoint point,
    int startMs,
    int endMs,
    MulticamTimelineEditKind kind,
  ) {
    final alignment = plan.alignment(point.angleId);
    if (!alignment.coversRange(startMs, endMs)) {
      throw StudioException(
        multicamSwitchOutOfRange,
        'switchPoints.${point.angleId}',
      );
    }
    return MulticamTimelineEditOp(
      kind: kind,
      timelineStartMs: startMs,
      timelineEndMs: endMs,
      angleId: alignment.angleId,
      mediaRef: alignment.mediaRef,
      sourceInMs: alignment.sourceTimeAt(startMs),
      sourceOutMs: alignment.sourceTimeAt(endMs),
      transitionKind: point.transitionKind,
      note: point.note,
    );
  }
}
