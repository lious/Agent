/// SQLite-backed [TimelineEditPort] bridging [StudioWorkspace] to
/// [TimelineCapabilityRouter] (Slice A4).
library;

import 'package:studio_agent/timeline_capability_router.dart';

import 'studio_sdk.dart';

/// Adapts a persistent SQLite [StudioWorkspace] to [TimelineEditPort] so that
/// routed single-step and multi-step [CompoundEditOperation] plans execute
/// through the official repository command stack with optimistic revision CAS.
final class WorkspaceTimelineEditPort implements TimelineEditPort {
  WorkspaceTimelineEditPort(this.workspace);

  final StudioWorkspace workspace;

  @override
  ProjectDocument get current => workspace.current;

  @override
  BigInt get revision => workspace.current.revision;

  @override
  bool get supportsCompound => true;

  bool get canUndo => workspace.canUndo;
  bool get canRedo => workspace.canRedo;
  List<Map<String, String>> get commandLog => workspace.commandLog;

  @override
  Future<ProjectDocument> commit(
    EditOperation op, {
    required BigInt expectedRevision,
  }) async => workspace.edit(op, expectedRevision: expectedRevision);

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) async =>
      workspace.undo(expectedRevision: expectedRevision);

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) async =>
      workspace.redo(expectedRevision: expectedRevision);
}
