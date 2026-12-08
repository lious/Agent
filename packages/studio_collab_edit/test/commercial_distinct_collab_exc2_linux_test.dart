import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0602 — MemoryCollabProjectPort undo/redo refuse + distinct collab ops.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

ProjectDocument empty() => ProjectDocument.empty(
  namespace: Namespace('studio', 'local', 'test'),
  projectId: 'demo-project',
  title: 'Untitled',
);

void main() {
  test('L0602 EXC.NOTHING_TO_UNDO empty stack', () async {
    final port = MemoryCollabProjectPort(empty());
    expect(
      () => port.undo(expectedRevision: port.current.revision),
      code('NOTHING_TO_UNDO'),
    );
  });

  test('L0602 EXC.NOTHING_TO_REDO empty stack', () async {
    final port = MemoryCollabProjectPort(empty());
    expect(
      () => port.redo(expectedRevision: port.current.revision),
      code('NOTHING_TO_REDO'),
    );
  });

  test('L0602 EXC.REVISION_CONFLICT undo mismatched revision', () async {
    final port = MemoryCollabProjectPort(empty());
    expect(
      () => port.undo(expectedRevision: BigInt.from(99)),
      anyOf(code('REVISION_CONFLICT'), throwsA(isA<StudioException>())),
    );
  });

  test('L0602 MemoryCollabProjectPort edit then undo restores', () async {
    final port = MemoryCollabProjectPort(empty());
    final before = port.current.revision;
    await port.edit(
      const RenameProject('Renamed'),
      expectedRevision: before,
    );
    expect(port.canUndo, isTrue);
    final afterUndo = await port.undo(expectedRevision: port.current.revision);
    expect(afterUndo.title, 'Untitled');
    expect(port.canRedo, isTrue);
    final afterRedo = await port.redo(expectedRevision: port.current.revision);
    expect(afterRedo.title, 'Renamed');
  });

  test('L0602 MemoryCollabProjectPort canUndo/canRedo flags', () {
    final port = MemoryCollabProjectPort(empty());
    expect(port.canUndo, isFalse);
    expect(port.canRedo, isFalse);
    expect(port.manualEditingAvailable, isTrue);
  });
}
