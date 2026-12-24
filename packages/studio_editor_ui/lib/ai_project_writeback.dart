/// Web-safe AI outcome writeback onto the official project document
/// command / undo stack. This library does not import dart:io and does
/// not invent a parallel project state.
/// Official V-017 remainingAcceptance stays exactly:
/// 4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。
/// Official V-025 remainingAcceptance stays exactly:
/// 已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'package:studio_agent/timeline_capability_router.dart';

import 'ai_workbench_actions.dart';
import 'command_port_timeline_edit_port.dart';

export 'command_port_timeline_edit_port.dart';

const aiWritebackNotApplied = 'AI_WRITEBACK_NOT_APPLIED';
const aiWritebackManualCaptionProtected = 'AI_WRITEBACK_MANUAL_CAPTION_PROTECTED';
const aiWritebackInvalid = 'AI_WRITEBACK_INVALID';
const aiWritebackGatedRefused = 'AI_WRITEBACK_GATED_REFUSED';
const aiWritebackMarkerPrefix = '[studio-ai]';

/// Official command-stack port. Desktop binds [StudioWorkspace]; tests
/// and Web may bind an [applyEdit]-based memory or browser store adapter.
abstract class ProjectCommandPort {
  ProjectDocument get current;
  bool get canUndo;
  bool get canRedo;
  bool get manualEditingAvailable => true;
  Future<ProjectDocument> edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  });
  Future<ProjectDocument> undo({required BigInt expectedRevision});
  Future<ProjectDocument> redo({required BigInt expectedRevision});
}

/// Extended command-stack port supporting transactional panel EditSessions
/// (Slice U2: MemoryProjectCommandPort & DraftBoundProjectPort).
abstract interface class SessionProjectCommandPort implements ProjectCommandPort {
  int get undoDepth;
  int get redoDepth;
  bool get hasActiveEditSession;
  String? get activeEditSessionLabel;
  int get activeEditSessionOpCount;
  bool get activeEditSessionHasChanges;
  ProjectDocument get editSessionPreview;

  void beginEditSession({String label = ''});
  ProjectDocument previewEditSession(EditOperation operation);
  void cancelEditSession();
  Future<ProjectDocument> commitEditSession();
}

final class _MemoryEditSession {
  _MemoryEditSession({
    required this.label,
    required ProjectDocument base,
    required Map<String, BigInt> versions,
    required int nextId,
  }) : previewSession = PanelPreviewSession.open(base),
       tempVersions = Map<String, BigInt>.from(versions),
       tempNextId = nextId;

  final String label;
  final PanelPreviewSession previewSession;
  final Map<String, BigInt> tempVersions;
  int tempNextId;

  String nextPreviewVersion(String key) {
    final next = (tempVersions[key] ?? BigInt.zero) + BigInt.one;
    tempVersions[key] = next;
    return next.toString();
  }

  String newPreviewId() => 'ai-preview-id-${++tempNextId}';
}

/// In-memory command stack that uses the official [applyEdit] algebra
/// and bumps revision once per successful mutation, matching the
/// browser store's content-hash + revision rule.
final class MemoryProjectCommandPort implements SessionProjectCommandPort {
  MemoryProjectCommandPort(ProjectDocument seed) : _current = seed {
    _ingestVersions(seed);
  }

  ProjectDocument _current;
  final _undo = <ProjectDocument>[];
  final _redo = <ProjectDocument>[];
  _MemoryEditSession? _session;
  final _versions = <String, BigInt>{};
  var _nextId = 0;

  @override
  ProjectDocument get current => _current;
  @override
  bool get canUndo => _undo.isNotEmpty;
  @override
  bool get canRedo => _redo.isNotEmpty;
  @override
  int get undoDepth => _undo.length;
  @override
  int get redoDepth => _redo.length;
  @override
  bool get hasActiveEditSession => _session != null;
  @override
  String? get activeEditSessionLabel => _session?.label;
  @override
  int get activeEditSessionOpCount => _session?.previewSession.stepCount ?? 0;
  @override
  bool get activeEditSessionHasChanges {
    final s = _session;
    if (s == null || !s.previewSession.hasOperations) return false;
    final preview = s.previewSession.materialize();
    return documentContentHashWithoutClocks(preview) !=
        documentContentHashWithoutClocks(s.previewSession.base);
  }

  @override
  ProjectDocument get editSessionPreview =>
      _session?.previewSession.materialize() ?? _current;
  @override
  bool get manualEditingAvailable => true;

  @override
  void beginEditSession({String label = ''}) {
    if (_session != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    _session = _MemoryEditSession(
      label: label,
      base: _current,
      versions: _versions,
      nextId: _nextId,
    );
  }

  /// Applies a lightweight deferred preview step without immediately paying
  /// full-document canonicalize/validate; callers read [editSessionPreview]
  /// when a materialized [ProjectDocument] is needed.
  void previewEditSessionStep(EditOperation operation) {
    final s = _session;
    if (s == null) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    final savedVersions = Map<String, BigInt>.from(s.tempVersions);
    final savedNextId = s.tempNextId;
    try {
      s.previewSession.previewStep(
        operation,
        nextVersion: s.nextPreviewVersion,
        newId: s.newPreviewId,
      );
    } catch (_) {
      s.tempVersions
        ..clear()
        ..addAll(savedVersions);
      s.tempNextId = savedNextId;
      rethrow;
    }
  }

  /// Backward-compatible synchronous preview step.
  ///
  /// Because the [SessionProjectCommandPort] contract returns a validated
  /// [ProjectDocument] synchronously, each call triggers one cached
  /// [PanelPreviewSession.materialize]. For high-frequency continuous slider
  /// streams that only materialize per frame, prefer [previewEditSessionStep]
  /// followed by reading [editSessionPreview].
  @override
  ProjectDocument previewEditSession(EditOperation operation) {
    previewEditSessionStep(operation);
    return _session!.previewSession.materialize();
  }

  @override
  void cancelEditSession() {
    final s = _session;
    if (s == null) return;
    _session = null;
    s.previewSession.cancel();
  }

  @override
  Future<ProjectDocument> commitEditSession() async {
    final s = _session;
    if (s == null) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    final compound = s.previewSession.buildApplyOperation(
      label: s.label,
      currentRevision: _current.revision,
    );
    _session = null;
    if (compound == null) {
      return _current;
    }
    return edit(compound, expectedRevision: _current.revision);
  }

  @override
  Future<ProjectDocument> edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  }) async {
    if (_session != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    if (_current.revision != expectedRevision) {
      throw const StudioException('REVISION_CONFLICT');
    }
    final before = _current;
    final after = applyEdit(
      before,
      operation,
      nextVersion: _nextVersion,
      newId: () => 'ai-id-${++_nextId}',
    );
    if (after.hash == before.hash) {
      return before;
    }
    final next = after.withTitle(after.title, before.revision + BigInt.one);
    _undo.add(before);
    _redo.clear();
    _current = next;
    _ingestVersions(next);
    return next;
  }

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) async {
    if (_session != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    if (_current.revision != expectedRevision) {
      throw const StudioException('REVISION_CONFLICT');
    }
    if (_undo.isEmpty) {
      throw const StudioException('NOTHING_TO_UNDO');
    }
    final previous = _undo.removeLast();
    _redo.add(_current);
    _current = previous.withTitle(
      previous.title,
      _current.revision + BigInt.one,
    );
    return _current;
  }

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) async {
    if (_session != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    if (_current.revision != expectedRevision) {
      throw const StudioException('REVISION_CONFLICT');
    }
    if (_redo.isEmpty) {
      throw const StudioException('NOTHING_TO_REDO');
    }
    final next = _redo.removeLast();
    _undo.add(_current);
    _current = next.withTitle(next.title, _current.revision + BigInt.one);
    return _current;
  }

  String _nextVersion(String key) {
    final next = (_versions[key] ?? BigInt.zero) + BigInt.one;
    _versions[key] = next;
    return next.toString();
  }

  void _ingestVersions(ProjectDocument project) {
    final d = project.toJson();
    void take(dynamic raw) {
      if (raw is! Map) return;
      final id = raw['id'];
      final version = raw['version'];
      if (id is String && version is String) {
        final parsed = BigInt.parse(version);
        final known = _versions[id] ?? BigInt.zero;
        if (parsed > known) _versions[id] = parsed;
      }
    }

    for (final sequence in d['sequences'] as List) {
      take(sequence);
      for (final track in sequence['tracks'] as List) {
        take(track);
        for (final item in track['items'] as List) {
          take(item);
        }
      }
    }
    for (final cue in d['captions'] as List) {
      take(cue);
    }
    for (final marker in d['markers'] as List) {
      take(marker);
    }
  }
}

/// One non-caption AI attachment, stem, layer, or index entry stored as
/// official project marker metadata.
final class AiIndexedAttachment {
  const AiIndexedAttachment({
    required this.id,
    required this.capabilityId,
    required this.label,
    this.artifactPath,
    this.time,
  });

  final String id, capabilityId, label;
  final String? artifactPath;
  final Q? time;
}

/// Applies a succeeded [EditorAiActionOutcome] or structured [TimelineEditPlan]
/// through [TimelineCapabilityRouter] onto the official project document
/// command / undo stack and records undo/redo.
final class EditorAiWritebackController extends ChangeNotifier {
  EditorAiWritebackController({
    required this.port,
    TimelineCapabilityRouter? router,
    TimelineCapabilityCatalog? catalog,
  }) : _router = router ??
           TimelineCapabilityRouter(
             catalog: catalog ?? TimelineCapabilityCatalog.defaults(),
             port: CommandPortTimelineEditPort(port),
           );

  final ProjectCommandPort port;
  final TimelineCapabilityRouter _router;
  TimelineCapabilityRouter get router => _router;

  var appliedCount = 0;
  String? lastErrorCode;
  String lastStatus = 'idle';
  TimelinePlanResult? lastPlanResult;
  var _writebackSeq = 0;

  bool get manualEditingAvailable => true;
  bool get canUndo => port.canUndo;
  bool get canRedo => port.canRedo;
  ProjectDocument get project => port.current;
  BigInt get revision => port.current.revision;

  List<CaptionCue> captionsOf(ProjectDocument document) => [
    for (final raw in document.toJson()['captions'] as List)
      CaptionCue.fromProjectJson(raw as Map<String, dynamic>),
  ];

  List<TimelineMarker> markersOf(ProjectDocument document) => [
    for (final raw in document.toJson()['markers'] as List)
      TimelineMarker.fromJson(Map<String, dynamic>.from(raw as Map)),
  ];

  List<TimelineMarker> aiMarkersOf(ProjectDocument document) => [
    for (final marker in markersOf(document))
      if (marker.label.startsWith(aiWritebackMarkerPrefix)) marker,
  ];

  /// Preview a structured [TimelineEditPlan] in dry-run mode without mutating
  /// the underlying command port or undo stack.
  Future<TimelinePlanResult> previewTimelinePlan(
    TimelineEditPlan plan,
  ) async {
    lastErrorCode = null;
    final dryRunPlan = TimelineEditPlan(
      planId: plan.planId,
      expectedRevision: plan.expectedRevision,
      mode: TimelinePlanMode.dryRun,
      steps: plan.steps,
      label: plan.label,
      approvalToken: plan.approvalToken,
    );
    final result = await _router.execute(dryRunPlan);
    lastPlanResult = result;
    if (result.ok) {
      lastStatus = 'previewed';
    } else {
      lastErrorCode = result.error?.code ?? aiWritebackInvalid;
      lastStatus = 'refused';
    }
    notifyListeners();
    return result;
  }

  /// Apply a structured [TimelineEditPlan] through [TimelineCapabilityRouter].
  /// Multi-step plans commit atomically as a single [CompoundEditOperation].
  Future<TimelinePlanResult> applyTimelinePlan(
    TimelineEditPlan plan, {
    String? approvalToken,
  }) async {
    lastErrorCode = null;
    final beforeRevision = port.current.revision;
    final applyPlan = TimelineEditPlan(
      planId: plan.planId,
      expectedRevision: plan.expectedRevision,
      mode: TimelinePlanMode.apply,
      steps: plan.steps,
      label: plan.label,
      approvalToken: approvalToken ?? plan.approvalToken,
    );
    final result = await _router.execute(applyPlan);
    lastPlanResult = result;
    if (!result.ok) {
      lastErrorCode = result.error?.code ?? aiWritebackInvalid;
      lastStatus = 'refused';
    } else if (result.noDocumentChange ||
        port.current.revision == beforeRevision) {
      lastStatus = 'noop';
    } else {
      appliedCount++;
      lastStatus = 'applied';
    }
    notifyListeners();
    return result;
  }

  Future<void> applySucceededOutcome(
    EditorAiActionOutcome outcome, {
    List<CaptionCue>? captions,
    List<AiIndexedAttachment>? attachments,
  }) async {
    lastErrorCode = null;
    final before = port.current;
    final beforeRevision = before.revision;
    try {
      if (outcome.status != EditorAiActionStatus.succeeded ||
          outcome.refusalCode != null) {
        throw const StudioException(aiWritebackNotApplied);
      }
      if (outcome.capabilityId == 'localSfxGated') {
        throw const StudioException(aiWritebackGatedRefused);
      }
      final plan = _planForOutcome(
        before,
        outcome,
        beforeRevision: beforeRevision,
        captions: captions,
        attachments: attachments,
      );
      final result = await _router.execute(plan);
      lastPlanResult = result;
      if (!result.ok) {
        throw StudioException(
          result.error?.code ?? aiWritebackInvalid,
          result.error?.path ?? '',
        );
      }
      if (result.noDocumentChange || port.current.revision == beforeRevision) {
        throw const StudioException(aiWritebackInvalid);
      }
      appliedCount++;
      lastStatus = 'applied';
    } catch (error) {
      lastErrorCode = error is StudioException ? error.code : aiWritebackInvalid;
      lastStatus = 'refused';
      if (port.current.revision != beforeRevision ||
          port.current.hash != before.hash) {
        // Honest ports mutate only after success. A dishonest port would
        // have left partial state; we still do not count an apply.
      }
      notifyListeners();
      rethrow;
    }
    notifyListeners();
  }

  Future<void> undo() async {
    lastErrorCode = null;
    final beforeRevision = port.current.revision;
    try {
      final next = await port.undo(expectedRevision: beforeRevision);
      if (next.revision == beforeRevision) {
        throw const StudioException('NOTHING_TO_UNDO');
      }
      if (appliedCount > 0) appliedCount--;
      lastStatus = 'undone';
    } catch (error) {
      lastErrorCode = error is StudioException ? error.code : aiWritebackInvalid;
      lastStatus = 'refused';
      notifyListeners();
      rethrow;
    }
    notifyListeners();
  }

  Future<void> redo() async {
    lastErrorCode = null;
    final beforeRevision = port.current.revision;
    try {
      final next = await port.redo(expectedRevision: beforeRevision);
      if (next.revision == beforeRevision) {
        throw const StudioException('NOTHING_TO_REDO');
      }
      appliedCount++;
      lastStatus = 'redone';
    } catch (error) {
      lastErrorCode = error is StudioException ? error.code : aiWritebackInvalid;
      lastStatus = 'refused';
      notifyListeners();
      rethrow;
    }
    notifyListeners();
  }

  TimelineEditPlan _planForOutcome(
    ProjectDocument before,
    EditorAiActionOutcome outcome, {
    required BigInt beforeRevision,
    List<CaptionCue>? captions,
    List<AiIndexedAttachment>? attachments,
  }) {
    final seq = ++_writebackSeq;
    if (outcome.capabilityId == 'asrSubtitles') {
      final op = _captionsOperation(before, outcome, captions);
      return TimelineEditPlan(
        planId: 'ai-wb-caption-$seq',
        expectedRevision: beforeRevision,
        mode: TimelinePlanMode.apply,
        label: 'ai-writeback:asrSubtitles',
        steps: [
          TimelinePlanStep(
            stepId: 'set-captions',
            capabilityId: 'timeline.caption.set',
            args: {
              'automatic': op.automatic,
              'cues': [
                for (final cue in op.cues) _captionCueArgs(cue),
              ],
            },
          ),
        ],
      );
    }
    final op = _markersOperation(before, outcome, attachments);
    return TimelineEditPlan(
      planId: 'ai-wb-marker-$seq',
      expectedRevision: beforeRevision,
      mode: TimelinePlanMode.apply,
      label: 'ai-writeback:${outcome.capabilityId}',
      steps: [
        TimelinePlanStep(
          stepId: 'set-markers',
          capabilityId: 'timeline.marker.set',
          args: {
            'markers': [
              for (final marker in op.markers) _markerArgs(marker),
            ],
          },
        ),
      ],
    );
  }

  Map<String, Object?> _captionCueArgs(CaptionCue cue) => {
    'id': cue.id,
    'start': cue.range.start.toJson(),
    'duration': cue.range.duration.toJson(),
    'text': cue.text,
    'language': cue.language,
    if (cue.manualFields.isNotEmpty)
      'manualFields': cue.manualFields.toList()..sort(),
    'anchorKind': cue.anchorKind,
    if (cue.anchorClipId != null) 'anchorClipId': cue.anchorClipId,
    if (cue.anchorRange != null)
      'anchorRange': {
        'start': cue.anchorRange!.start.toJson(),
        'duration': cue.anchorRange!.duration.toJson(),
      },
  };

  Map<String, Object?> _markerArgs(TimelineMarker marker) => {
    'id': marker.id,
    'sequenceId': marker.sequenceId,
    'label': marker.label,
    'time': marker.time.toJson(),
    'duration': marker.duration.toJson(),
    'ripple': marker.ripple,
    'anchorKind': marker.anchorKind,
    if (marker.anchorClipId != null) 'anchorClipId': marker.anchorClipId,
    'colorRGBA': marker.colorRGBA,
  };

  SetCaptions _captionsOperation(
    ProjectDocument before,
    EditorAiActionOutcome outcome,
    List<CaptionCue>? captions,
  ) {
    final existing = captionsOf(before);
    final incoming = captions ?? _defaultCaptions(outcome, existing.length);
    if (incoming.isEmpty) {
      throw const StudioException(aiWritebackInvalid);
    }
    // Phase 39.02: append only non-overlapping automatic cues; never rewrite
    // hand-edited (non-empty manualFields) rows. Pure overlap / id clash with
    // nothing left to append keeps AI_WRITEBACK_MANUAL_CAPTION_PROTECTED.
    final plan = CaptionAsrReapplyPlanner.planGraphs(
      existing: CaptionStore(existing),
      proposed: incoming,
      mode: CaptionAsrReapplyMode.appendNonOverlapping,
    );
    if (!plan.ok) {
      throw StudioException(
        aiWritebackInvalid,
        plan.issues.isEmpty ? 'captionAsrReapply' : plan.issues.join(','),
      );
    }
    if (plan.appendedCueIds.isEmpty) {
      throw const StudioException(aiWritebackManualCaptionProtected);
    }
    return plan.toSetCaptions();
  }

  SetMarkers _markersOperation(
    ProjectDocument before,
    EditorAiActionOutcome outcome,
    List<AiIndexedAttachment>? attachments,
  ) {
    final incoming = attachments ?? _defaultAttachments(outcome);
    if (incoming.isEmpty) {
      throw const StudioException(aiWritebackInvalid);
    }
    final sequenceId = before.toJson()['rootSequenceId'] as String;
    final existing = markersOf(before);
    final used = {for (final marker in existing) marker.id};
    final added = <TimelineMarker>[];
    for (final attachment in incoming) {
      if (used.contains(attachment.id)) {
        throw const StudioException('DUPLICATE_ID');
      }
      used.add(attachment.id);
      added.add(
        TimelineMarker(
          attachment.id,
          sequenceId: sequenceId,
          label: _markerLabel(outcome, attachment),
          time: attachment.time ?? Q.of(0),
        ),
      );
    }
    return SetMarkers(MarkerStore([...existing, ...added]));
  }

  List<CaptionCue> _defaultCaptions(
    EditorAiActionOutcome outcome,
    int existingCount,
  ) {
    var text = outcome.summary.trim();
    if (text.isEmpty) {
      text = outcome.artifactPath ?? 'ASR subtitle';
    }
    if (text.length > 4096) text = text.substring(0, 4096);
    if (text.contains('\u0000')) {
      throw const StudioException(aiWritebackInvalid);
    }
    return [
      CaptionCue(
        'ai-asr-${existingCount + 1}',
        TimeRange(Q.of(0), Q.of(1)),
        text,
      ),
    ];
  }

  List<AiIndexedAttachment> _defaultAttachments(EditorAiActionOutcome outcome) {
    final path = outcome.artifactPath;
    if (path == null || path.trim().isEmpty) {
      if (outcome.summary.trim().isEmpty) {
        return const [];
      }
    }
    return [
      AiIndexedAttachment(
        id: 'ai-${outcome.capabilityId}-1',
        capabilityId: outcome.capabilityId,
        label: outcome.capabilityId,
        artifactPath: path,
      ),
    ];
  }

  String _markerLabel(
    EditorAiActionOutcome outcome,
    AiIndexedAttachment attachment,
  ) {
    final buffer = StringBuffer(aiWritebackMarkerPrefix)
      ..write(' capability=')
      ..write(attachment.capabilityId)
      ..write(' label=')
      ..write(attachment.label);
    if (attachment.artifactPath != null) {
      buffer
        ..write(' artifact=')
        ..write(attachment.artifactPath);
    }
    if (outcome.summary.isNotEmpty) {
      buffer
        ..write(' ')
        ..write(outcome.summary);
    }
    final text = buffer.toString();
    return text.length <= 1024 ? text : text.substring(0, 1024);
  }
}
