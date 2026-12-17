import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  const codec = OtioCodec();

  test('export is deterministic byte-for-byte', () {
    final timeline = richTimeline();
    final first = codec.export(timeline).document;
    final second = codec.export(timeline).document;
    expect(second, first);
    expect(first.contains('"OTIO_SCHEMA": "Timeline.1"'), isTrue);
    expect(first.contains('"OTIO_SCHEMA": "Clip.2"'), isTrue);
    expect(first.contains('"OTIO_SCHEMA": "Transition.1"'), isTrue);
    expect(first.contains('"OTIO_SCHEMA": "Marker.2"'), isTrue);
    expect(first.contains('"OTIO_SCHEMA": "RationalTime.1"'), isTrue);
  });

  test(
    '23.976 multi-track timeline round-trips clips, effects, and markers',
    () {
      final original = richTimeline();
      final exported = codec.export(original);
      final imported = codec.import(exported.document);
      expect(imported.hasErrors, isFalse);
      final round = imported.timeline!;
      expect(round.id, original.id);
      expect(round.name, original.name);
      expect(round.frameRate, original.frameRate);
      expect(
        round.tracks.map((track) => track.id),
        original.tracks.map((t) => t.id),
      );
      expect(
        clipOf(round, 'v1-c1')!.sourceIn,
        clipOf(original, 'v1-c1')!.sourceIn,
      );
      expect(clipOf(round, 'v1-c1')!.effects.single.parameters['radius'], '12');
      expect(clipOf(round, 'a2-c1')!.effects.single.effectId, 'parametric_eq');
      expect(round.markers.single.name, 'Beat');
      expect(round.markers.single.color, 'RED');
      expect(round.markers.single.comment, 'Downbeat');
      expect(round.metadata['show'], 'pilot');
      final dissolve = round.tracks.first.transitions.single;
      expect(dissolve.type, TransitionType.dissolve);
      expect(dissolve.outgoingClipId, 'v1-c1');
      expect(codec.export(round).document, exported.document);
    },
  );

  test(
    'import warns on unknown schema and unknown fields without crashing',
    () {
      const document = '''
{
  "OTIO_SCHEMA": "Timeline.1",
  "name": "X",
  "mystery": true,
  "tracks": {
    "OTIO_SCHEMA": "Stack.1",
    "name": "tracks",
    "children": [
      {
        "OTIO_SCHEMA": "Track.1",
        "name": "V",
        "kind": "Video",
        "children": [
          {
            "OTIO_SCHEMA": "MysteryItem.9",
            "name": "nope"
          },
          {
            "OTIO_SCHEMA": "Clip.2",
            "name": "A",
            "bonus": 1,
            "source_range": {
              "OTIO_SCHEMA": "TimeRange.1",
              "start_time": {"OTIO_SCHEMA": "RationalTime.1", "rate": 24, "value": 0},
              "duration": {"OTIO_SCHEMA": "RationalTime.1", "rate": 24, "value": 24}
            }
          }
        ]
      }
    ]
  }
}
''';
      final result = codec.import(document);
      expect(result.timeline, isNotNull);
      expect(
        result.warnings.map((w) => w.code),
        containsAll([
          InterchangeWarningCode.otioUnknownField,
          InterchangeWarningCode.otioUnknownSchema,
        ]),
      );
      expect(result.timeline!.tracks.single.clips.single.name, 'A');
    },
  );

  test('corrupt JSON is a structured error, not a silent empty timeline', () {
    final result = codec.import('{not json');
    expect(result.timeline, isNull);
    expect(result.hasErrors, isTrue);
    expect(
      result.warnings.single.code,
      InterchangeWarningCode.otioInvalidDocument,
    );
  });

  test('non-object JSON is rejected', () {
    final result = codec.import('[]');
    expect(result.timeline, isNull);
    expect(result.hasErrors, isTrue);
  });
}
