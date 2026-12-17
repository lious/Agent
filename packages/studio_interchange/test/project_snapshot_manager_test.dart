import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  final rate = FrameRate.film23976;
  InterchangeTime f(int frames) => InterchangeTime.fromFrames(frames, rate);

  Map<String, Object?> proConfig() => {
    'color': {
      'lut': 'rec709',
      'grade': {'exposure': 0.1, 'contrast': 1.05},
    },
    'mix': {'preset': 'dialogue', 'lufs': -14},
    'exportPreset': 'h264_1080',
    'keymapPreset': 'defaultStudio',
  };

  InterchangeTimeline rewrite({
    InterchangeTimeline? base,
    String? name,
    List<InterchangeTrack>? tracks,
    List<InterchangeMarker>? markers,
    Map<String, String>? metadata,
  }) {
    final source = base ?? richTimeline();
    return InterchangeTimeline(
      id: source.id,
      name: name ?? source.name,
      frameRate: source.frameRate,
      tracks: tracks ?? source.tracks,
      markers: markers ?? source.markers,
      metadata: metadata ?? source.metadata,
      startTimecode: source.startTimecode,
      duration: source.duration,
      width: source.width,
      height: source.height,
    );
  }

  InterchangeTimeline mapClip(
    InterchangeTimeline timeline,
    String id,
    InterchangeClip Function(InterchangeClip clip) update,
  ) {
    return rewrite(
      base: timeline,
      tracks: [
        for (final track in timeline.tracks)
          InterchangeTrack(
            id: track.id,
            name: track.name,
            kind: track.kind,
            enabled: track.enabled,
            locked: track.locked,
            items: [
              for (final item in track.items)
                if (item is InterchangeClip && item.id == id)
                  update(item)
                else
                  item,
            ],
          ),
      ],
    );
  }

  InterchangeClip rebuildClip(
    InterchangeClip clip, {
    String? name,
    InterchangeTime? timelineStart,
    InterchangeTime? duration,
    InterchangeTime? sourceIn,
    InterchangeTime? sourceOut,
    List<InterchangeEffect>? effects,
    MediaReference? media,
    bool replaceMedia = false,
  }) {
    return InterchangeClip(
      id: clip.id,
      name: name ?? clip.name,
      timelineStart: timelineStart ?? clip.timelineStart,
      duration: duration ?? clip.duration,
      sourceIn: sourceIn ?? clip.sourceIn,
      sourceOut: sourceOut ?? clip.sourceOut,
      media: replaceMedia ? media : (media ?? clip.media),
      enabled: clip.enabled,
      speed: clip.speed,
      effects: effects ?? clip.effects,
      metadata: clip.metadata,
    );
  }

  test('create, list, get, and delete snapshots in timestamp order', () {
    final manager = ProjectSnapshotManager();
    final first = manager.create(
      id: 'snap-b',
      timestamp: '2026-12-03T02:00:00Z',
      description: 'later',
      timeline: richTimeline(),
      proConfig: proConfig(),
    );
    final second = manager.create(
      id: 'snap-a',
      timestamp: '2026-12-03T01:00:00+00:00',
      note: 'earlier',
      timeline: richTimeline(includeCaption: false),
      proConfig: const {},
    );
    expect(manager.list().map((s) => s.id), ['snap-a', 'snap-b']);
    expect(manager.get('snap-b'), first);
    expect(second.description, 'earlier');
    expect(first.timestamp, '2026-12-03T02:00:00.000Z');
    expect(manager.remove('snap-a'), isTrue);
    expect(manager.list().single.id, 'snap-b');
    expect(manager.get('snap-a'), isNull);
  });

  test('identical snapshots produce an empty diff', () {
    final manager = ProjectSnapshotManager();
    manager.create(
      id: 'a',
      timestamp: '2026-12-03T00:00:00Z',
      timeline: richTimeline(),
      proConfig: proConfig(),
    );
    manager.create(
      id: 'b',
      timestamp: '2026-12-03T00:01:00Z',
      timeline: richTimeline(),
      proConfig: proConfig(),
    );
    final diff = manager.diff('a', 'b');
    expect(diff.isEmpty, isTrue);
    expect(diff.summary.totalChanges, 0);
    expect(
      manager.get('a')!.contentChecksum,
      manager.get('b')!.contentChecksum,
    );
  });

  test('clip in/out, name, effect, add, and delete changes are exact', () {
    final original = richTimeline();
    var edited = mapClip(original, 'v1-c1', (clip) {
      return rebuildClip(
        clip,
        name: 'Interview A — take 4',
        sourceIn: f(30),
        sourceOut: f(78),
        duration: f(48),
        effects: [
          InterchangeEffect(
            id: 'fx-blur',
            effectId: 'gaussian_blur',
            name: 'Gaussian Blur',
            parameters: const {'radius': '18', 'sigma': '3.5'},
          ),
        ],
      );
    });
    edited = rewrite(
      base: edited,
      tracks: [
        for (final track in edited.tracks)
          if (track.id == 'v1')
            InterchangeTrack(
              id: track.id,
              name: track.name,
              kind: track.kind,
              items: [
                ...track.items.where((item) => item.id != 'v1-c2'),
                InterchangeClip(
                  id: 'v1-c3',
                  name: 'Room tone',
                  timelineStart: f(48),
                  duration: f(24),
                  sourceIn: f(0),
                  sourceOut: f(24),
                  media: const MediaReference(
                    mediaId: 'asset-rt',
                    name: 'ROOM',
                    targetUrl: 'file:///media/room.wav',
                  ),
                ),
              ],
            )
          else
            track,
      ],
    );

    final diff = ProjectSnapshotManager.compareProject(
      beforeTimeline: original,
      afterTimeline: edited,
    );
    expect(diff.clip('v1-c1')!.kind, SnapshotChangeKind.changed);
    expect(diff.clip('v1-c1')!.hasField('name'), isTrue);
    expect(diff.clip('v1-c1')!.field('sourceIn')!.before, f(24).toFcpxml());
    expect(diff.clip('v1-c1')!.field('sourceIn')!.after, f(30).toFcpxml());
    expect(diff.clip('v1-c1')!.field('sourceOut')!.after, f(78).toFcpxml());
    expect(
      diff.clip('v1-c1')!.field('effects/0/parameters/radius')!.before,
      '12',
    );
    expect(
      diff.clip('v1-c1')!.field('effects/0/parameters/radius')!.after,
      '18',
    );
    expect(diff.clip('v1-c2')!.kind, SnapshotChangeKind.removed);
    expect(diff.clip('v1-c3')!.kind, SnapshotChangeKind.added);
    expect(diff.clip('v1-c3')!.after!['name'], 'Room tone');
    expect(diff.summary.changedClips, 1);
    expect(diff.summary.removedClips, 1);
    expect(diff.summary.addedClips, 1);
  });

  test('track, marker, transition, and nested proConfig diffs hit exactly', () {
    final original = richTimeline();
    final edited = rewrite(
      base: original,
      name: 'Rich Cut v2',
      tracks: [
        for (final track in original.tracks)
          if (track.id == 'v2')
            InterchangeTrack(
              id: track.id,
              name: 'B-roll lane',
              kind: track.kind,
              locked: true,
              items: track.items,
            )
          else if (track.id != 'cc1')
            track,
        InterchangeTrack(
          id: 'v3',
          name: 'VFX',
          kind: TrackKind.video,
          items: [
            InterchangeClip(
              id: 'v3-c1',
              name: 'Spark',
              timelineStart: f(0),
              duration: f(12),
              sourceIn: InterchangeTime.zero,
              sourceOut: f(12),
            ),
          ],
        ),
      ],
      markers: [
        InterchangeMarker(
          id: 'mk-1',
          time: f(18),
          name: 'New Beat',
          duration: f(1),
          color: 'BLUE',
          comment: 'Moved',
          trackId: 'v1',
        ),
        InterchangeMarker(id: 'mk-2', time: f(60), name: 'End card'),
      ],
    );
    final editedTransitions = rewrite(
      base: edited,
      tracks: [
        for (final track in edited.tracks)
          if (track.id == 'v1')
            InterchangeTrack(
              id: track.id,
              name: track.name,
              kind: track.kind,
              items: [
                for (final item in track.items)
                  if (item is InterchangeTransition)
                    InterchangeTransition(
                      id: item.id,
                      name: 'Dip to black',
                      type: TransitionType.dissolve,
                      timelineStart: item.timelineStart,
                      duration: f(18),
                      outgoingClipId: item.outgoingClipId,
                      incomingClipId: item.incomingClipId,
                    )
                  else
                    item,
              ],
            )
          else
            track,
      ],
    );

    final afterConfig = {
      'color': {
        'lut': 'alexa',
        'grade': {'exposure': 0.2, 'contrast': 1.05},
      },
      'mix': {'preset': 'dialogue', 'lufs': -16},
      'exportPreset': 'prores_422',
      'keymapPreset': 'premiereStyle',
      'watermark': {'enabled': true},
    };

    final manager = ProjectSnapshotManager();
    manager.create(
      id: 'before',
      timestamp: '2026-12-03T00:00:00Z',
      timeline: original,
      proConfig: proConfig(),
    );
    manager.create(
      id: 'after',
      timestamp: '2026-12-03T00:02:00Z',
      timeline: editedTransitions,
      proConfig: afterConfig,
    );
    final diff = manager.diff('before', 'after');

    expect(diff.timelineFields.any((c) => c.path == 'name'), isTrue);
    expect(diff.track('v2')!.kind, SnapshotChangeKind.changed);
    expect(diff.track('v2')!.hasField('name'), isTrue);
    expect(diff.track('v2')!.field('locked')!.after, isTrue);
    expect(diff.track('cc1')!.kind, SnapshotChangeKind.removed);
    expect(diff.track('v3')!.kind, SnapshotChangeKind.added);
    expect(diff.clip('v3-c1')!.kind, SnapshotChangeKind.added);
    expect(diff.transition('v1-d1')!.hasField('name'), isTrue);
    expect(
      diff.transition('v1-d1')!.field('duration')!.after,
      f(18).toFcpxml(),
    );
    expect(diff.marker('mk-1')!.hasField('time'), isTrue);
    expect(diff.marker('mk-1')!.field('color')!.after, 'BLUE');
    expect(diff.marker('mk-2')!.kind, SnapshotChangeKind.added);
    expect(diff.proConfigField('color/lut')!.before, 'rec709');
    expect(diff.proConfigField('color/lut')!.after, 'alexa');
    expect(diff.proConfigField('color/grade/exposure')!.after, 0.2);
    expect(diff.proConfigField('mix/lufs')!.after, -16);
    expect(diff.proConfigField('exportPreset')!.after, 'prores_422');
    expect(
      diff.proConfigField('watermark/enabled')!.kind,
      SnapshotChangeKind.added,
    );
    expect(diff.proConfigField('watermark/enabled')!.after, isTrue);
    expect(diff.isEmpty, isFalse);
  });

  test(
    'rollback restores timeline and proConfig without polluting history',
    () {
      final manager = ProjectSnapshotManager();
      final originalConfig = proConfig();
      final snapshot = manager.create(
        id: 'v1',
        timestamp: '2026-12-03T00:00:00Z',
        description: 'locked cut',
        timeline: richTimeline(),
        proConfig: originalConfig,
      );
      final result = manager.rollbackTo('v1');
      expect(result.timeline, snapshot.timeline);
      expect(result.proConfig, snapshot.proConfig);
      expect(result.requiresMediaRelink, isTrue);
      expect(result.boundaryNote, contains('must be relinked'));
      expect(
        result.mediaReferences.map((h) => h.targetUrl),
        contains('file:///media/int_a.mov'),
      );
      expect(result.mediaReferences.any((h) => h.clipId == 'v1-c1'), isTrue);

      expect(
        () => result.proConfig['exportPreset'] = 'webm',
        throwsUnsupportedError,
      );
      final color = result.proConfig['color']! as Map;
      expect(() => color['lut'] = 'mutated', throwsUnsupportedError);
      originalConfig['exportPreset'] = 'mutated';
      (originalConfig['color']! as Map)['lut'] = 'mutated';
      expect(manager.get('v1')!.proConfig['exportPreset'], 'h264_1080');
      expect((manager.get('v1')!.proConfig['color']! as Map)['lut'], 'rec709');

      final recovered = result.timeline;
      final mutated = mapClip(
        recovered,
        'v1-c1',
        (clip) => rebuildClip(clip, name: 'should not leak'),
      );
      expect(clipOf(manager.get('v1')!.timeline, 'v1-c1')!.name, 'Interview A');
      expect(clipOf(mutated, 'v1-c1')!.name, 'should not leak');
    },
  );

  test('rollback of an empty project does not claim media is packaged', () {
    final empty = InterchangeTimeline(
      id: 'empty',
      name: 'Empty',
      frameRate: FrameRate.film24,
    );
    final manager = ProjectSnapshotManager();
    manager.create(
      id: 'empty',
      timestamp: '2026-12-03T00:00:00Z',
      timeline: empty,
    );
    final result = manager.rollbackTo('empty');
    expect(result.timeline.tracks, isEmpty);
    expect(result.requiresMediaRelink, isFalse);
    expect(result.mediaReferences, isEmpty);
    expect(result.boundaryNote, contains('not packaged'));
    expect(result.proConfig, isEmpty);
  });

  test('unknown snapshot ids and duplicate creates are rejected', () {
    final manager = ProjectSnapshotManager();
    expect(() => manager.rollbackTo('missing'), throwsArgumentError);
    expect(() => manager.diff('a', 'b'), throwsArgumentError);
    manager.create(
      id: 'snap-1',
      timestamp: '2026-12-03T00:00:00Z',
      timeline: richTimeline(),
    );
    expect(
      () => manager.create(
        id: 'snap-1',
        timestamp: '2026-12-03T00:01:00Z',
        timeline: richTimeline(),
      ),
      throwsArgumentError,
    );
  });

  test(
    'canonical snapshot JSON is deterministic and rejects corrupt input',
    () {
      final manager = ProjectSnapshotManager();
      manager.create(
        id: 'cut-late',
        timestamp: '2026-12-03T00:00:00Z',
        description: 'cut',
        timeline: richTimeline(),
        proConfig: proConfig(),
      );
      manager.create(
        id: 'cut-early',
        timestamp: '2026-12-02T23:00:00Z',
        description: 'earliest',
        timeline: richTimeline(includeEffects: false),
        proConfig: const {'exportPreset': 'webm'},
      );
      final first = manager.exportJson();
      expect(manager.exportJson(), first);
      expect(first.contains('"schema": "studio.project_snapshots.v1"'), isTrue);
      expect(
        first.indexOf('"id": "cut-early"'),
        lessThan(first.indexOf('"id": "cut-late"')),
      );

      final fresh = ProjectSnapshotManager();
      final imported = fresh.importJson(first);
      expect(imported.ok, isTrue, reason: imported.warnings.toString());
      expect(fresh.list().map((s) => s.id), ['cut-early', 'cut-late']);
      expect(fresh.exportJson(), first);
      expect(fresh.diff('cut-early', 'cut-late').isEmpty, isFalse);

      expect(fresh.importJson('[]').ok, isFalse);
      expect(fresh.importJson('{not json').ok, isFalse);
      final missingSchema = fresh.importJson('{"snapshots": []}');
      expect(missingSchema.ok, isFalse);

      final tampered = first.replaceFirst(
        '"contentChecksum": "${manager.get('cut-late')!.contentChecksum}"',
        '"contentChecksum": "deadbeefdeadbeef"',
      );
      final bad = ProjectSnapshotManager().importJson(tampered);
      expect(bad.ok, isFalse);
      expect(
        bad.warnings.any(
          (w) => w.code == InterchangeWarningCode.snapshotChecksumMismatch,
        ),
        isTrue,
      );
    },
  );

  test('stored snapshots stay isolated from later mutations of inputs', () {
    final config = proConfig();
    final manager = ProjectSnapshotManager();
    final snapshot = manager.create(
      id: 'iso',
      timestamp: '2026-12-03T00:00:00Z',
      timeline: richTimeline(),
      proConfig: config,
    );
    config['exportPreset'] = 'changed';
    (config['mix']! as Map)['lufs'] = 0;
    expect(snapshot.proConfig['exportPreset'], 'h264_1080');
    expect((snapshot.proConfig['mix']! as Map)['lufs'], -14);
    expect(
      () => snapshot.mediaReferences.add(const MediaRelinkHint(mediaId: 'x')),
      throwsUnsupportedError,
    );
    expect(() => manager.list().add(snapshot), throwsUnsupportedError);
  });

  test('diffAgainstCurrent compares a live project with a stored snapshot', () {
    final manager = ProjectSnapshotManager();
    manager.create(
      id: 'base',
      timestamp: '2026-12-03T00:00:00Z',
      timeline: richTimeline(),
      proConfig: proConfig(),
    );
    final live = mapClip(
      richTimeline(),
      'v1-c1',
      (clip) => rebuildClip(clip, name: 'Live take'),
    );
    final diff = manager.diffAgainstCurrent(
      snapshotId: 'base',
      currentTimeline: live,
      currentProConfig: proConfig(),
    );
    expect(diff.clip('v1-c1')!.field('name')!.after, 'Live take');
    expect(diff.summary.changedClips, 1);
  });
}
