import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  test('v2 fingerprints separate ambiguous delimiters, empty and nested characters', () {
    final cases = <Map<String, String>>[
      {'a': 'b,c=d'},
      {'a': 'b', 'c': 'd'},
      {'a,b': 'c=d'},
      {'a=b': 'c,d'},
      {'a': 'b=c,d'},
      {'a': 'b=c', 'd': ''},
      {'': ''},
      {},
      {'a': ''},
      {'': 'a'},
      {'a': '{}'},
      {'a': '[]'},
      {'a': '{"b":"c,d=e"}'},
      {'a': '["b","c=d"]'},
      {'a': '\n"\\\u0000😀'},
      {'a': '\n"\\\u0000😃'},
    ];
    final keys = [
      for (final c in cases)
        CacheFingerprint.compute(sourceContentHash: 'same', parameters: c),
    ];
    expect(keys.toSet(), hasLength(cases.length));
    for (var i = 0; i < cases.length; i++) {
      expect(
        CacheFingerprint.compute(
          sourceContentHash: 'same',
          parameters: cases[i],
        ),
        keys[i],
      );
    }
  });
  test(
    'map insertion order ignored; field domains and effect order stay distinct',
    () {
      String fingerprint(
        Map<String, String> p, {
        Map<String, String> config = const {},
      }) => CacheFingerprint.compute(
        sourceContentHash: 's',
        parameters: p,
        exportConfig: config,
      );
      expect(
        fingerprint({'z': '2', 'a': '1'}),
        fingerprint({'a': '1', 'z': '2'}),
      );
      expect(
        fingerprint({'a': '1'}),
        isNot(fingerprint({}, config: {'a': '1'})),
      );
      final a = InterchangeEffect(
        id: 'a',
        effectId: 'test',
        name: 'Test',
        parameters: {'x': '1'},
      );
      final b = InterchangeEffect(
        id: 'b',
        effectId: 'test',
        name: 'Test',
        parameters: {'x': '2'},
      );
      expect(
        CacheFingerprint.compute(sourceContentHash: 's', effects: [a, b]),
        isNot(
          CacheFingerprint.compute(sourceContentHash: 's', effects: [b, a]),
        ),
      );
    },
  );
}
