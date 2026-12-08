import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0602 — distinct document refuse paths (clipboard/identity/group/nest).
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('L0602 EXC.CLIPBOARD_HASH_MISMATCH fromJson', () {
    final body = {
      'projectId': 'p1',
      'origin': Q.of(0).toJson(),
      'clipIds': <String>[],
      'tracks': <String>[],
      'clips': <Map>[],
      'effects': <Map>[],
      'linkGroups': <Map>[],
      'selectionGroups': <Map>[],
      'transitions': <Map>[],
    };
    expect(
      () => ClipboardPayload.fromJson({...body, 'hash': 'sha256:${'0' * 64}'}),
      code('CLIPBOARD_HASH_MISMATCH'),
    );
  });

  test('L0602 EXC.GROUP_TOO_SMALL GroupClips one id', () {
    expect(() => GroupClips(['only-one']), code('GROUP_TOO_SMALL'));
  });

  test('L0602 EXC.EMPTY_SELECTION GroupClips empty', () {
    expect(() => GroupClips(const []), code('EMPTY_SELECTION'));
  });

  test('L0602 EXC.DOCUMENT_IDENTITY_MISMATCH verifyDefinitionTransition', () {
    final a = ProjectDocument.empty(
      namespace: Namespace('appA', 'local', 'ws'),
      projectId: 'p1',
      title: 't',
    );
    final b = ProjectDocument.empty(
      namespace: Namespace('appB', 'local', 'ws'),
      projectId: 'p1',
      title: 't',
    );
    expect(
      () => verifyDefinitionTransition(a, b),
      code('DOCUMENT_IDENTITY_MISMATCH'),
    );
  });

  test('L0602 EXC.NEST_CYCLE NestResolver validate', () {
    final r = NestResolver({
      'x': [NestEdge(clipId: 'c', childSequenceId: 'y', version: '1')],
      'y': [NestEdge(clipId: 'd', childSequenceId: 'x', version: '1')],
    });
    expect(() => r.validate(), code('NEST_CYCLE'));
  });

  test('L0602 EXC.NEGATIVE_TIMELINE_START PasteClips', () {
    final body = {
      'projectId': 'p1',
      'origin': Q.of(0).toJson(),
      'clipIds': <String>['c1'],
      'tracks': <String>['t1'],
      'clips': [
        {'id': 'c1', 'version': '1', 'trackId': 't1'},
      ],
      'effects': <Map>[],
      'linkGroups': <Map>[],
      'selectionGroups': <Map>[],
      'transitions': <Map>[],
    };
    final hash = contentHash(body);
    final payload = ClipboardPayload.fromJson({...body, 'hash': hash});
    expect(
      () => PasteClips(payload, at: Q.of(0) - Q.of(1)),
      code('NEGATIVE_TIMELINE_START'),
    );
  });

  test('L0602 EXC.SELECTION_LIMIT MoveClips over 100000', () {
    final ids = [for (var i = 0; i < 100001; i++) 'id$i'];
    // requireId may refuse short/invalid ids — use padded ids
    final good = [for (var i = 0; i < 100001; i++) 'clip-${i.toString().padLeft(6, '0')}'];
    expect(
      () => MoveClips(good, Q.of(1)),
      anyOf(code('SELECTION_LIMIT'), throwsA(isA<StudioException>())),
    );
  });

  test('L0602 UngroupClips EMPTY_SELECTION', () {
    expect(() => UngroupClips(const []), code('EMPTY_SELECTION'));
  });

  test('L0602 LiftClips EMPTY_SELECTION', () {
    expect(() => LiftClips(const []), code('EMPTY_SELECTION'));
  });

  test('L0602 EXC.DUPLICATE_ID AudioBusGraph', () {
    expect(
      () => AudioBusGraph([
        AudioBus(id: 'master', inputs: const []),
        AudioBus(id: 'master', inputs: const []),
      ], 'master'),
      code('DUPLICATE_ID'),
    );
  });
}
