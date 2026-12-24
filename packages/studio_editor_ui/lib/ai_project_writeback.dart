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

import 'ai_workbench_actions.dart';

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
  _MemoryEditSession({required this.label, required this.base})
      : preview = base;

  final String label;
  final ProjectDocument base;
  final List<EditOperation> operations = [];
  ProjectDocument preview;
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
  int get activeEditSessionOpCount => _session?.operations.length ?? 0;
  @override
  bool get activeEditSessionHasChanges =>
      _session != null && _session!.preview.hash != _session!.base.hash;
  @override
  ProjectDocument get editSessionPreview => _session?.preview ?? _current;
  @override
  bool get manualEditingAvailable => true;

  @override
  void beginEditSession({String label = ''}) {
    if (_session != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    _session = _MemoryEditSession(label: label, base: _current);
  }

  @override
  ProjectDocument previewEditSession(EditOperation operation) {
    final s = _session;
    if (s == null) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    final tempVersions = Map<String, BigInt>.from(_versions);
    var tempId = _nextId;
    final after = applyEdit(
      s.preview,
      operation,
      nextVersion: (key) {
        final next = (tempVersions[key] ?? BigInt.zero) + BigInt.one;
        tempVersions[key] = next;
        return next.toString();
      },
      newId: () => 'ai-preview-id-${++tempId}',
    );
    s.operations.add(operation);
    s.preview = after;
    return after;
  }

  @override
  void cancelEditSession() {
    _session = null;
  }

  @override
  Future<ProjectDocument> commitEditSession() async {
    final s = _session;
    if (s == null) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    _session = null;
    if (s.operations.isEmpty || s.preview.hash == s.base.hash) {
      return _current;
    }
    final compound = CompoundEditOperation(
      s.operations,
      label: s.label,
    );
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

/// Applies a succeeded [EditorAiActionOutcome] as one official
/// [EditOperation] (SetCaptions or SetMarkers) and records undo/redo.
final class EditorAiWritebackController extends ChangeNotifier {
  EditorAiWritebackController({required this.port});

  final ProjectCommandPort port;

  var appliedCount = 0;
  String? lastErrorCode;
  String lastStatus = 'idle';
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
      final operation = _operation(
        before,
        outcome,
        captions: captions,
        attachments: attachments,
      );
      final next = await port.edit(
        operation,
        expectedRevision: beforeRevision,
      );
      if (next.revision == beforeRevision) {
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

  EditOperation _operation(
    ProjectDocument before,
    EditorAiActionOutcome outcome, {
    List<CaptionCue>? captions,
    List<AiIndexedAttachment>? attachments,
  }) {
    if (outcome.capabilityId == 'asrSubtitles') {
      return _captionsOperation(before, outcome, captions);
    }
    return _markersOperation(before, outcome, attachments);
  }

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
