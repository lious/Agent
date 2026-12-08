import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0601 — nest DAG + CaptionStore distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

CaptionCue cue(String id, int start, int dur) => CaptionCue(
      id,
      TimeRange(Q.of(start), Q.of(dur)),
      'hello',
    );

void main() {
  test('L0601 EXC.NEST_CYCLE cyclic nest edges', () {
    final r = NestResolver({
      'a': [NestEdge(clipId: 'c1', childSequenceId: 'b', version: '1')],
      'b': [NestEdge(clipId: 'c2', childSequenceId: 'a', version: '1')],
    });
    expect(() => r.validate(root: 'a'), code('NEST_CYCLE'));
  });

  test('L0601 EXC.NEST_DEPTH over maxDepth edges', () {
    final edges = <String, List<NestEdge>>{};
    final depth = NestResolver.maxDepth + 2;
    for (var i = 0; i < depth; i++) {
      edges['s$i'] = [
        NestEdge(
          clipId: 'c$i',
          childSequenceId: 's${i + 1}',
          version: '1',
        ),
      ];
    }
    edges['s$depth'] = const [];
    final r = NestResolver(edges);
    expect(() => r.validate(root: 's0'), code('NEST_DEPTH'));
  });

  test('L0601 EXC.NEST_DEPTH sourceAt stack too deep', () {
    final r = NestResolver({});
    final stack = <RetimeMap>[];
    final limit = NestResolver.maxDepth + 1;
    for (var i = 0; i < limit; i++) {
      stack.add(RetimeMap.linear(rate: Q.of(1), duration: Q.of(1)));
    }
    expect(() => r.sourceAt(Q.of(0), stack), code('NEST_DEPTH'));
  });

  test('L0601 nest validate acyclic ok', () {
    final r = NestResolver({
      'root': [NestEdge(clipId: 'c1', childSequenceId: 'child', version: '1')],
      'child': const [],
    });
    r.validate(root: 'root');
  });

  test('L0601 EXC.CAPTION_RESOURCE_LIMIT CaptionStore', () {
    final cues = [
      for (var i = 0; i < 10001; i++)
        cue('c$i', i * 2, 1),
    ];
    expect(() => CaptionStore(cues), code('CAPTION_RESOURCE_LIMIT'));
  });

  test('L0601 EXC.DUPLICATE_ID CaptionStore', () {
    expect(
      () => CaptionStore([
        cue('c1', 0, 1),
        cue('c1', 2, 1),
      ]),
      code('DUPLICATE_ID'),
    );
  });

  test('L0601 EXC.CAPTION_OVERLAP CaptionStore', () {
    expect(
      () => CaptionStore([
        cue('a', 0, 2),
        cue('b', 1, 2),
      ]),
      code('CAPTION_OVERLAP'),
    );
  });

  test('L0601 CaptionStore sorted non-overlapping ok', () {
    final store = CaptionStore([
      cue('a', 0, 1),
      cue('b', 2, 1),
    ]);
    expect(store.cues, hasLength(2));
  });
}
