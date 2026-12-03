import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

TimelineClip clip({
  required String id,
  String trackId = 'track-v',
  required int startMs,
  required int durationMs,
  String? name,
  int sourceOffsetMs = 0,
  Map<String, Object?> metadata = const {},
}) => TimelineClip(
  id: id,
  trackId: trackId,
  startMs: startMs,
  durationMs: durationMs,
  name: name ?? id,
  sourceOffsetMs: sourceOffsetMs,
  metadata: metadata,
);

Matcher throwsCode(String code) =>
    throwsA(isA<CompoundClipException>().having((e) => e.code, 'code', code));

CompoundClipManager managerWith(List<CompoundClipMember> timeline) =>
    CompoundClipManager(timeline: timeline);

void main() {
  group('pack', () {
    test(
      'packs a multi-track selection with envelope and relative offsets',
      () {
        final packed =
            managerWith([
              clip(
                id: 'clip-a',
                trackId: 'track-v',
                startMs: 1000,
                durationMs: 2000,
              ),
              clip(
                id: 'clip-b',
                trackId: 'track-a',
                startMs: 1500,
                durationMs: 2500,
              ),
              clip(
                id: 'clip-c',
                trackId: 'track-v',
                startMs: 3000,
                durationMs: 1000,
              ),
            ]).pack(
              itemIds: const ['clip-a', 'clip-b', 'clip-c'],
              definitionId: 'comp-main',
              name: 'Main compound',
              instanceId: 'nest-main',
            );

        expect(packed.anchorStartMs, 1000);
        expect(packed.definition.envelopeDurationMs, 3000);
        expect(packed.definition.revision, 1);
        expect(packed.definition.members, hasLength(3));

        final byId = {
          for (final member in packed.definition.members) member.id: member,
        };
        expect(byId['clip-a']!.startMs, 0);
        expect(byId['clip-a']!.durationMs, 2000);
        expect(byId['clip-a']!.trackId, 'track-v');
        expect(byId['clip-b']!.startMs, 500);
        expect(byId['clip-b']!.durationMs, 2500);
        expect(byId['clip-b']!.trackId, 'track-a');
        expect(byId['clip-c']!.startMs, 2000);
        expect(byId['clip-c']!.durationMs, 1000);
        expect(byId['clip-c']!.endMs, 3000);

        expect(packed.instance.instanceId, 'nest-main');
        expect(packed.instance.compoundClipId, 'comp-main');
        expect(packed.instance.timelineStartMs, 1000);
        expect(packed.instance.sourceInMs, 0);
        expect(packed.instance.sourceOutMs, 3000);
        expect(packed.instance.durationMs, 3000);
        expect(packed.instance.syncedRevision, 1);
        expect(packed.instance.trackId, 'track-v');
        expect(packed.manager.timeline, [packed.instance]);
      },
    );

    test('preserves original relative timing on a full decompose', () {
      final original = [
        clip(id: 'clip-a', trackId: 'track-v', startMs: 1000, durationMs: 2000),
        clip(id: 'clip-b', trackId: 'track-a', startMs: 1500, durationMs: 2500),
        clip(id: 'clip-c', trackId: 'track-v', startMs: 3000, durationMs: 1000),
      ];
      final packed = managerWith(original).pack(
        itemIds: const ['clip-a', 'clip-b', 'clip-c'],
        definitionId: 'comp-main',
        name: 'Main',
        instanceId: 'nest-main',
      );
      final restored = packed.manager.decomposeInPlace(instanceId: 'nest-main');
      expect(restored.expandedItems, hasLength(3));
      final bySource = {
        for (final item in restored.expandedItems)
          item.id: item as TimelineClip,
      };
      expect(bySource['nest-main:clip-a']!.startMs, 1000);
      expect(bySource['nest-main:clip-a']!.durationMs, 2000);
      expect(bySource['nest-main:clip-a']!.trackId, 'track-v');
      expect(bySource['nest-main:clip-a']!.sourceOffsetMs, 0);
      expect(bySource['nest-main:clip-b']!.startMs, 1500);
      expect(bySource['nest-main:clip-b']!.durationMs, 2500);
      expect(bySource['nest-main:clip-c']!.startMs, 3000);
      expect(bySource['nest-main:clip-c']!.durationMs, 1000);
      expect(restored.manager.timeline.whereType<NestedTimelineRef>(), isEmpty);
    });

    test('rejects an empty selection', () {
      expect(
        () =>
            managerWith([clip(id: 'clip-a', startMs: 0, durationMs: 1000)])
                .pack(itemIds: const [], definitionId: 'comp', name: 'Empty'),
        throwsCode(CompoundClipCodes.emptySelection),
      );
    });

    test('rejects unknown selection ids', () {
      expect(
        () => managerWith([clip(id: 'clip-a', startMs: 0, durationMs: 1000)])
            .pack(
              itemIds: const ['clip-missing'],
              definitionId: 'comp',
              name: 'Missing',
            ),
        throwsCode(CompoundClipCodes.memberNotFound),
      );
    });

    test('rejects illegal clip durations at construction', () {
      expect(
        () => clip(id: 'bad', startMs: 0, durationMs: 0),
        throwsCode(CompoundClipCodes.invalidDuration),
      );
      expect(
        () => clip(id: 'bad', startMs: 0, durationMs: -10),
        throwsCode(CompoundClipCodes.invalidDuration),
      );
      expect(
        () => NestedTimelineRef(
          instanceId: 'inst',
          compoundClipId: 'comp',
          timelineStartMs: 0,
          trackId: 'track-v',
          sourceInMs: 10,
          sourceOutMs: 10,
          syncedRevision: 1,
        ),
        throwsCode(CompoundClipCodes.invalidDuration),
      );
    });
  });

  group('multi-instance step-in propagate', () {
    late CompoundClipManager seeded;
    late CompoundClipDefinition definition;

    setUp(() {
      final packed =
          managerWith([
            clip(id: 'clip-a', startMs: 0, durationMs: 1000),
            clip(id: 'clip-b', startMs: 1000, durationMs: 2000),
          ]).pack(
            itemIds: const ['clip-a', 'clip-b'],
            definitionId: 'comp-main',
            name: 'Main',
            instanceId: 'nest-a',
          );
      seeded = packed.manager.instantiate(
        compoundClipId: 'comp-main',
        instanceId: 'nest-b',
        timelineStartMs: 5000,
        trackId: 'track-v',
        sourceInMs: 500,
        sourceOutMs: 2000,
      );
      definition = packed.definition;
    });

    test('preserves independent instance ids and source windows', () {
      expect(definition.envelopeDurationMs, 3000);
      final a = seeded.instanceById('nest-a')!;
      final b = seeded.instanceById('nest-b')!;
      expect(a.instanceId, 'nest-a');
      expect(b.instanceId, 'nest-b');
      expect(a.sourceInMs, 0);
      expect(a.sourceOutMs, 3000);
      expect(b.sourceInMs, 500);
      expect(b.sourceOutMs, 2000);
      expect(a.syncedRevision, 1);
      expect(b.syncedRevision, 1);
      expect(a.timelineStartMs, 0);
      expect(b.timelineStartMs, 5000);
    });

    test('propagates revision and clamps only overflowing sourceOutMs', () {
      final edited = seeded.stepInEdit(
        compoundClipId: 'comp-main',
        members: [
          clip(id: 'clip-a', startMs: 0, durationMs: 1000),
          clip(id: 'clip-b', startMs: 1000, durationMs: 800),
        ],
      );

      expect(edited.definition.envelopeDurationMs, 1800);
      expect(edited.definition.revision, 2);
      expect(edited.affectedInstances, hasLength(2));

      final a = edited.manager.instanceById('nest-a')!;
      final b = edited.manager.instanceById('nest-b')!;
      expect(a.instanceId, 'nest-a');
      expect(b.instanceId, 'nest-b');
      expect(a.timelineStartMs, 0);
      expect(b.timelineStartMs, 5000);
      expect(a.syncedRevision, 2);
      expect(b.syncedRevision, 2);

      // nest-a (0, 3000) overflows the new envelope and is clamped.
      expect(a.sourceInMs, 0);
      expect(a.sourceOutMs, 1800);
      // nest-b (500, 2000) also overflows sourceOut and is clamped.
      expect(b.sourceInMs, 500);
      expect(b.sourceOutMs, 1800);

      expect(edited.warnings, hasLength(2));
      expect(edited.warnings.map((w) => w.instanceId).toSet(), {
        'nest-a',
        'nest-b',
      });
      expect(
        edited.warnings.every((w) => w.code == CompoundClipCodes.sourceClamped),
        isTrue,
      );
    });

    test(
      'keeps in-range instance trims unchanged when the envelope shrinks',
      () {
        final edited = seeded.stepInEdit(
          compoundClipId: 'comp-main',
          members: [
            clip(id: 'clip-a', startMs: 0, durationMs: 1000),
            clip(id: 'clip-b', startMs: 1000, durationMs: 1500),
          ],
        );

        expect(edited.definition.envelopeDurationMs, 2500);
        final a = edited.manager.instanceById('nest-a')!;
        final b = edited.manager.instanceById('nest-b')!;
        expect(a.sourceInMs, 0);
        expect(a.sourceOutMs, 2500);
        expect(b.sourceInMs, 500);
        expect(b.sourceOutMs, 2000);
        expect(edited.warnings.map((w) => w.instanceId), ['nest-a']);
      },
    );
  });

  group('decompose-in-place', () {
    test('clips and filters members against the instance source window', () {
      final definition = CompoundClipDefinition(
        id: 'comp-main',
        name: 'Main',
        members: [
          clip(id: 'head', startMs: 0, durationMs: 3000),
          clip(id: 'mid', startMs: 4000, durationMs: 2000),
          clip(id: 'tail', startMs: 7000, durationMs: 2000),
          clip(id: 'after', startMs: 8000, durationMs: 1000),
        ],
      );
      final manager = CompoundClipManager(
        definitions: [definition],
        timeline: [
          NestedTimelineRef(
            instanceId: 'nest-cut',
            compoundClipId: 'comp-main',
            timelineStartMs: 10000,
            trackId: 'track-v',
            sourceInMs: 2000,
            sourceOutMs: 8000,
            syncedRevision: 1,
          ),
        ],
      );

      final result = manager.decomposeInPlace(instanceId: 'nest-cut');
      final byId = {
        for (final item in result.expandedItems) item.id: item as TimelineClip,
      };
      expect(
        byId.keys,
        unorderedEquals(['nest-cut:head', 'nest-cut:mid', 'nest-cut:tail']),
      );
      expect(byId.containsKey('nest-cut:after'), isFalse);

      expect(byId['nest-cut:head']!.startMs, 10000);
      expect(byId['nest-cut:head']!.durationMs, 1000);
      expect(byId['nest-cut:head']!.sourceOffsetMs, 2000);

      expect(byId['nest-cut:mid']!.startMs, 12000);
      expect(byId['nest-cut:mid']!.durationMs, 2000);
      expect(byId['nest-cut:mid']!.sourceOffsetMs, 0);

      expect(byId['nest-cut:tail']!.startMs, 15000);
      expect(byId['nest-cut:tail']!.durationMs, 1000);
      expect(byId['nest-cut:tail']!.sourceOffsetMs, 0);
    });

    test(
      'single-level decompose keeps inner nested refs, recursive flattens',
      () {
        final inner =
            managerWith([
              clip(id: 'inner-a', startMs: 0, durationMs: 1000),
              clip(id: 'inner-b', startMs: 1000, durationMs: 1000),
            ]).pack(
              itemIds: const ['inner-a', 'inner-b'],
              definitionId: 'comp-inner',
              name: 'Inner',
              instanceId: 'nest-inner',
            );
        final withExtra = inner.manager.withTimeline([
          ...inner.manager.timeline,
          clip(id: 'outer-tail', startMs: 2500, durationMs: 500),
        ]);
        final outer = withExtra.pack(
          itemIds: const ['nest-inner', 'outer-tail'],
          definitionId: 'comp-outer',
          name: 'Outer',
          instanceId: 'nest-outer',
        );

        expect(outer.definition.envelopeDurationMs, 3000);
        expect(outer.instance.timelineStartMs, 0);

        final oneLevel = outer.manager.decomposeInPlace(
          instanceId: 'nest-outer',
        );
        expect(oneLevel.expandedItems, hasLength(2));
        final innerRef = oneLevel.expandedItems
            .whereType<NestedTimelineRef>()
            .single;
        final tail = oneLevel.expandedItems.whereType<TimelineClip>().single;
        expect(innerRef.compoundClipId, 'comp-inner');
        expect(innerRef.timelineStartMs, 0);
        expect(innerRef.sourceInMs, 0);
        expect(innerRef.sourceOutMs, 2000);
        expect(tail.id, 'nest-outer:outer-tail');
        expect(tail.startMs, 2500);
        expect(tail.durationMs, 500);

        final flat = outer.manager.decomposeInPlace(
          instanceId: 'nest-outer',
          recursive: true,
        );
        expect(flat.expandedItems.whereType<NestedTimelineRef>(), isEmpty);
        final byId = {
          for (final item in flat.expandedItems) item.id: item as TimelineClip,
        };
        expect(byId['nest-outer:nest-inner:inner-a']!.startMs, 0);
        expect(byId['nest-outer:nest-inner:inner-a']!.durationMs, 1000);
        expect(byId['nest-outer:nest-inner:inner-b']!.startMs, 1000);
        expect(byId['nest-outer:nest-inner:inner-b']!.durationMs, 1000);
        expect(byId['nest-outer:outer-tail']!.startMs, 2500);
      },
    );

    test('multi-level decompose respects an outer instance trim window', () {
      final inner =
          managerWith([
            clip(id: 'inner-a', startMs: 0, durationMs: 1000),
            clip(id: 'inner-b', startMs: 1000, durationMs: 1000),
          ]).pack(
            itemIds: const ['inner-a', 'inner-b'],
            definitionId: 'comp-inner',
            name: 'Inner',
            instanceId: 'nest-inner',
          );
      final outer = inner.manager
          .withTimeline([
            ...inner.manager.timeline,
            clip(id: 'outer-tail', startMs: 2500, durationMs: 500),
          ])
          .pack(
            itemIds: const ['nest-inner', 'outer-tail'],
            definitionId: 'comp-outer',
            name: 'Outer',
            instanceId: 'nest-outer',
          );
      // Trim the outer instance to [500, 2500) so inner-a is half-cut,
      // inner-b is fully visible, and outer-tail is filtered.
      final trimmed = outer.manager.withTimeline([
        outer.instance.copyWith(sourceInMs: 500, sourceOutMs: 2500),
      ]);
      final flat = trimmed.decomposeInPlace(
        instanceId: 'nest-outer',
        recursive: true,
      );
      final byId = {
        for (final item in flat.expandedItems) item.id: item as TimelineClip,
      };
      expect(
        byId.keys,
        unorderedEquals([
          'nest-outer:nest-inner:inner-a',
          'nest-outer:nest-inner:inner-b',
        ]),
      );
      expect(byId['nest-outer:nest-inner:inner-a']!.startMs, 0);
      expect(byId['nest-outer:nest-inner:inner-a']!.durationMs, 500);
      expect(byId['nest-outer:nest-inner:inner-a']!.sourceOffsetMs, 500);
      expect(byId['nest-outer:nest-inner:inner-b']!.startMs, 500);
      expect(byId['nest-outer:nest-inner:inner-b']!.durationMs, 1000);
    });
  });

  group('cycle detection', () {
    test('rejects self-nesting A → A', () {
      final packed =
          managerWith([clip(id: 'clip-a', startMs: 0, durationMs: 1000)]).pack(
            itemIds: const ['clip-a'],
            definitionId: 'comp-a',
            name: 'A',
            instanceId: 'nest-a',
          );
      expect(
        () => packed.manager.addMember(
          compoundClipId: 'comp-a',
          member: NestedTimelineRef(
            instanceId: 'self-ref',
            compoundClipId: 'comp-a',
            timelineStartMs: 1000,
            trackId: 'track-v',
            sourceInMs: 0,
            sourceOutMs: 1000,
            syncedRevision: 1,
          ),
        ),
        throwsA(
          isA<CompoundClipException>()
              .having((e) => e.code, 'code', CompoundClipCodes.cycleDetected)
              .having((e) => e.cyclePath, 'cyclePath', ['comp-a', 'comp-a']),
        ),
      );
    });

    test('rejects a two-node cycle A → B → A', () {
      final a = _registeredLeaf('comp-a', 'clip-a');
      final ab = a.register(_leaf('comp-b', 'clip-b'));
      final aPointsAtB = ab
          .stepInEdit(
            compoundClipId: 'comp-a',
            members: [
              clip(id: 'clip-a', startMs: 0, durationMs: 1000),
              NestedTimelineRef(
                instanceId: 'a-to-b',
                compoundClipId: 'comp-b',
                timelineStartMs: 1000,
                trackId: 'track-v',
                sourceInMs: 0,
                sourceOutMs: 1000,
                syncedRevision: 1,
              ),
            ],
          )
          .manager;
      expect(
        () => aPointsAtB.addMember(
          compoundClipId: 'comp-b',
          member: NestedTimelineRef(
            instanceId: 'b-to-a',
            compoundClipId: 'comp-a',
            timelineStartMs: 1000,
            trackId: 'track-v',
            sourceInMs: 0,
            sourceOutMs: 1000,
            syncedRevision: 1,
          ),
        ),
        throwsA(
          isA<CompoundClipException>()
              .having((e) => e.code, 'code', CompoundClipCodes.cycleDetected)
              .having(
                (e) => e.cyclePath,
                'cyclePath',
                anyOf(
                  equals(['comp-a', 'comp-b', 'comp-a']),
                  equals(['comp-b', 'comp-a', 'comp-b']),
                ),
              ),
        ),
      );
    });

    test('rejects a three-node cycle A → B → C → A', () {
      final seeded = _registeredLeaf(
        'comp-a',
        'clip-a',
      ).register(_leaf('comp-b', 'clip-b')).register(_leaf('comp-c', 'clip-c'));
      final chained = seeded
          .addMember(
            compoundClipId: 'comp-a',
            member: _ref('a-to-b', 'comp-b', startMs: 1000),
          )
          .manager
          .addMember(
            compoundClipId: 'comp-b',
            member: _ref('b-to-c', 'comp-c', startMs: 1000),
          )
          .manager;
      expect(
        () => chained.addMember(
          compoundClipId: 'comp-c',
          member: _ref('c-to-a', 'comp-a', startMs: 1000),
        ),
        throwsA(
          isA<CompoundClipException>()
              .having((e) => e.code, 'code', CompoundClipCodes.cycleDetected)
              .having((e) => e.cyclePath.length, 'cycle length', 4)
              .having(
                (e) => e.cyclePath.first == e.cyclePath.last,
                'cycle closes',
                isTrue,
              ),
        ),
      );
    });
  });

  group('nesting depth limit', () {
    test(
      'allows a chain that reaches maxNestingDepth and rejects one more',
      () {
        var manager = managerWith([
          clip(id: 'leaf', startMs: 0, durationMs: 1000),
        ]);
        for (
          var depth = 1;
          depth <= CompoundClipManager.defaultMaxNestingDepth;
          depth++
        ) {
          final packed = manager.pack(
            itemIds: [manager.timeline.single.id],
            definitionId: 'comp-d$depth',
            name: 'D$depth',
            instanceId: 'nest-d$depth',
          );
          manager = packed.manager;
          expect(packed.definition.envelopeDurationMs, 1000);
        }
        expect(manager.definitions, hasLength(8));
        expect(
          () => manager.pack(
            itemIds: [manager.timeline.single.id],
            definitionId: 'comp-d9',
            name: 'D9',
            instanceId: 'nest-d9',
          ),
          throwsA(
            isA<CompoundClipException>()
                .having(
                  (e) => e.code,
                  'code',
                  CompoundClipCodes.maxDepthExceeded,
                )
                .having((e) => e.depth, 'depth', 9)
                .having(
                  (e) => e.maxDepth,
                  'maxDepth',
                  CompoundClipManager.defaultMaxNestingDepth,
                ),
          ),
        );
      },
    );

    test('honours a custom maxNestingDepth', () {
      final manager = CompoundClipManager(
        maxNestingDepth: 2,
        timeline: [clip(id: 'leaf', startMs: 0, durationMs: 1000)],
      );
      final d1 = manager.pack(
        itemIds: const ['leaf'],
        definitionId: 'comp-d1',
        name: 'D1',
        instanceId: 'nest-d1',
      );
      final d2 = d1.manager.pack(
        itemIds: const ['nest-d1'],
        definitionId: 'comp-d2',
        name: 'D2',
        instanceId: 'nest-d2',
      );
      expect(d2.definition.envelopeDurationMs, 1000);
      expect(
        () => d2.manager.pack(
          itemIds: const ['nest-d2'],
          definitionId: 'comp-d3',
          name: 'D3',
          instanceId: 'nest-d3',
        ),
        throwsCode(CompoundClipCodes.maxDepthExceeded),
      );
    });
  });

  group('canonical JSON and hash', () {
    test('definition, instance, and manager round-trip with stable hashes', () {
      final packed =
          managerWith([
            clip(
              id: 'clip-a',
              trackId: 'track-v',
              startMs: 100,
              durationMs: 400,
              metadata: const {'color': 'red'},
            ),
            clip(
              id: 'clip-b',
              trackId: 'track-a',
              startMs: 300,
              durationMs: 700,
            ),
          ]).pack(
            itemIds: const ['clip-a', 'clip-b'],
            definitionId: 'comp-main',
            name: 'Main',
            instanceId: 'nest-main',
            metadata: const {'author': 'studio'},
          );
      final manager = packed.manager.instantiate(
        compoundClipId: 'comp-main',
        instanceId: 'nest-copy',
        timelineStartMs: 4000,
        trackId: 'track-a',
        sourceInMs: 50,
        sourceOutMs: 800,
      );

      final defJson = jsonDecode(packed.definition.toCanonicalJson());
      final defRestored = CompoundClipDefinition.fromJson(
        defJson as Map<String, dynamic>,
      );
      expect(defRestored.canonicalHash, packed.definition.canonicalHash);
      expect(defRestored, packed.definition);
      expect(defRestored.envelopeDurationMs, 900);

      final instJson = jsonDecode(packed.instance.toCanonicalJson());
      final instRestored = NestedTimelineRef.fromJson(
        instJson as Map<String, dynamic>,
      );
      expect(instRestored.canonicalHash, packed.instance.canonicalHash);
      expect(instRestored, packed.instance);

      final mgrJson = jsonDecode(manager.toCanonicalJson());
      final mgrRestored = CompoundClipManager.fromJson(
        mgrJson as Map<String, dynamic>,
      );
      expect(mgrRestored.canonicalHash, manager.canonicalHash);
      expect(mgrRestored, manager);
      expect(mgrRestored.maxNestingDepth, 8);
      expect(mgrRestored.instanceById('nest-copy')!.sourceInMs, 50);
      expect(mgrRestored.instanceById('nest-copy')!.sourceOutMs, 800);

      final shuffled = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(manager.toJson())) as Map<String, dynamic>,
      );
      final keys = shuffled.keys.toList().reversed.toList();
      final reordered = {for (final key in keys) key: shuffled[key]};
      expect(
        CompoundClipManager.fromJson(reordered).canonicalHash,
        manager.canonicalHash,
      );
      expect(canonicalize(manager.toJson()), manager.toCanonicalJson());
      expect(manager.canonicalHash, startsWith('sha256:'));
    });

    test('contentHash remains identical across a pack/decompose no-trim cycle '
        'of the definition', () {
      final packed =
          managerWith([
            clip(id: 'clip-a', startMs: 0, durationMs: 500),
            clip(id: 'clip-b', startMs: 500, durationMs: 500),
          ]).pack(
            itemIds: const ['clip-a', 'clip-b'],
            definitionId: 'comp-main',
            name: 'Main',
            instanceId: 'nest-main',
          );
      final before = packed.definition.canonicalHash;
      final afterDecompose = packed.manager.decomposeInPlace(
        instanceId: 'nest-main',
      );
      expect(
        afterDecompose.manager.definitions['comp-main']!.canonicalHash,
        before,
      );
      final packedAgain = afterDecompose.manager.pack(
        itemIds: afterDecompose.expandedItems.map((item) => item.id),
        definitionId: 'comp-again',
        name: 'Again',
        instanceId: 'nest-again',
      );
      expect(packedAgain.definition.envelopeDurationMs, 1000);
      expect(packedAgain.definition.members.map((m) => m.startMs), [0, 500]);
    });
  });
}

CompoundClipDefinition _leaf(String id, String clipId) =>
    CompoundClipDefinition(
      id: id,
      name: id,
      members: [clip(id: clipId, startMs: 0, durationMs: 1000)],
    );

CompoundClipManager _registeredLeaf(String id, String clipId) =>
    CompoundClipManager(definitions: [_leaf(id, clipId)]);

NestedTimelineRef _ref(
  String instanceId,
  String compoundClipId, {
  required int startMs,
}) => NestedTimelineRef(
  instanceId: instanceId,
  compoundClipId: compoundClipId,
  timelineStartMs: startMs,
  trackId: 'track-v',
  sourceInMs: 0,
  sourceOutMs: 1000,
  syncedRevision: 1,
);
