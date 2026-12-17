import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  InterchangeRange range(int start, int end) => InterchangeRange(
    start: InterchangeTime.seconds(start),
    end: InterchangeTime.seconds(end),
  );

  test('fingerprints are deterministic and change with effects or presets', () {
    final blur = InterchangeEffect(
      id: 'e',
      effectId: 'blur',
      name: 'Blur',
      parameters: const {'radius': '4', 'mix': '0.2'},
    );
    final a = CacheFingerprint.compute(
      sourceContentHash: 'src-1',
      effects: [blur],
      parameters: const {'speed': '1/1', 'transform': 'none'},
      preset: ExportPreset.h264,
    );
    final b = CacheFingerprint.compute(
      sourceContentHash: 'src-1',
      effects: [
        InterchangeEffect(
          id: 'e',
          effectId: 'blur',
          name: 'Blur',
          parameters: const {'mix': '0.2', 'radius': '4'},
        ),
      ],
      parameters: const {'transform': 'none', 'speed': '1/1'},
      preset: ExportPreset.h264,
    );
    expect(a, b);
    expect(a, hasLength(16));
    final changedEffect = CacheFingerprint.compute(
      sourceContentHash: 'src-1',
      effects: [
        InterchangeEffect(
          id: 'e',
          effectId: 'blur',
          name: 'Blur',
          parameters: const {'radius': '8', 'mix': '0.2'},
        ),
      ],
      parameters: const {'speed': '1/1', 'transform': 'none'},
      preset: ExportPreset.h264,
    );
    expect(changedEffect, isNot(a));
    final changedPreset = CacheFingerprint.compute(
      sourceContentHash: 'src-1',
      effects: [blur],
      parameters: const {'speed': '1/1', 'transform': 'none'},
      preset: ExportPreset.prores,
    );
    expect(changedPreset, isNot(a));
  });

  test('query returns hits, missing gaps, and reusable coverage', () {
    final cache = SmartRenderCache();
    const fp = 'abc';
    cache.put(fingerprint: fp, range: range(0, 4), payloadRef: 'a');
    cache.put(fingerprint: fp, range: range(7, 10), payloadRef: 'b');
    final lookup = cache.query(fingerprint: fp, range: range(0, 10));
    expect(lookup.hits.map((h) => '${h.start.seconds}-${h.end.seconds}'), [
      '0.0-4.0',
      '7.0-10.0',
    ]);
    expect(lookup.missing, [range(4, 7)]);
    expect(lookup.reusedDuration, InterchangeTime.seconds(7));
    expect(lookup.isFullHit, isFalse);
    final miss = cache.query(fingerprint: 'other', range: range(0, 2));
    expect(miss.isMiss, isTrue);
    expect(miss.missing, [range(0, 2)]);
  });

  test('dirty-range invalidation trims segments and keeps reusable tails', () {
    final cache = SmartRenderCache();
    const fp = 'clip';
    cache.put(id: 'whole', fingerprint: fp, range: range(0, 10));
    final removed = cache.invalidate(fingerprint: fp, range: range(3, 7));
    expect(removed, [range(3, 7)]);
    final lookup = cache.query(fingerprint: fp, range: range(0, 10));
    expect(lookup.hits.map((h) => h.range), [range(0, 3), range(7, 10)]);
    expect(lookup.missing, [range(3, 7)]);
    expect(cache.stats.dirtyRanges, [range(3, 7)]);
    expect(cache.stats.hitRate, greaterThan(0));
  });

  test('LRU eviction honors a capacity budget', () {
    final cache = SmartRenderCache(maxSegments: 2);
    cache.put(id: 'a', fingerprint: 'f', range: range(0, 1));
    cache.put(id: 'b', fingerprint: 'f', range: range(1, 2));
    cache.query(fingerprint: 'f', range: range(0, 1)); // touch a
    cache.put(id: 'c', fingerprint: 'f', range: range(2, 3));
    expect(cache.length, 2);
    expect(cache.stats.segmentCount, 2);
    // b is the oldest unused segment and should have been evicted.
    final lookup = cache.query(fingerprint: 'f', range: range(0, 3));
    expect(lookup.hits.map((h) => h.id), containsAll(['a', 'c']));
    expect(lookup.hits.map((h) => h.id), isNot(contains('b')));
    cache.evictToBudget(1);
    expect(cache.length, 1);
    cache.evict(
      cache.query(fingerprint: 'f', range: range(0, 3)).hits.single.id,
    );
    expect(cache.length, 0);
  });

  test('empty ranges and unknown evictions are handled safely', () {
    final cache = SmartRenderCache();
    expect(
      () => cache.put(fingerprint: 'f', range: range(1, 1)),
      throwsArgumentError,
    );
    final empty = cache.query(fingerprint: 'f', range: range(2, 2));
    expect(empty.hits, isEmpty);
    expect(empty.missing, isEmpty);
    cache.evict('missing');
    expect(cache.stats.queryCount, 1);
    expect(cache.stats.hitRate, 0);
  });
}
