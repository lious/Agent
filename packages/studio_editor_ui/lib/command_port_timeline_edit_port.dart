/// Web-safe [TimelineEditPort] adapter over [ProjectCommandPort]
/// (Workspace / Memory / DraftBound / Browser) for Slice A4.
library;

import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_document/studio_document.dart';

import 'ai_project_writeback.dart';

/// Adapts any [ProjectCommandPort] to [TimelineEditPort] so that the same
/// [TimelineCapabilityRouter] executes identically across SQLite workspace,
/// in-memory, draft-bound, and browser command stacks.
final class CommandPortTimelineEditPort implements TimelineEditPort {
  CommandPortTimelineEditPort(
    this.port, {
    this.supportsCompound = true,
  });

  final ProjectCommandPort port;

  @override
  final bool supportsCompound;

  @override
  ProjectDocument get current => port.current;

  @override
  BigInt get revision => port.current.revision;

  bool get canUndo => port.canUndo;
  bool get canRedo => port.canRedo;

  @override
  Future<ProjectDocument> commit(
    EditOperation op, {
    required BigInt expectedRevision,
  }) => port.edit(op, expectedRevision: expectedRevision);

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) =>
      port.undo(expectedRevision: expectedRevision);

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) =>
      port.redo(expectedRevision: expectedRevision);
}
