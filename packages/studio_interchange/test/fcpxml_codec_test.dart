import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  const codec = FcpxmlCodec();

  test('export is deterministic and uses FCPXML 1.11 timebase notation', () {
    final timeline = richTimeline();
    final first = codec.export(timeline);
    final second = codec.export(timeline);
    expect(second.document, first.document);
    expect(first.document.contains('<fcpxml version="1.11">'), isTrue);
    expect(first.document.contains('<!DOCTYPE fcpxml>'), isTrue);
    expect(first.document.contains('frameDuration="1001/24000s"'), isTrue);
    expect(first.document.contains('<spine>'), isTrue);
    expect(first.document.contains('<asset-clip'), isTrue);
    expect(first.document.contains('<transition'), isTrue);
    expect(first.document.contains('<marker'), isTrue);
    expect(
      first.warnings.map((w) => w.code),
      contains(InterchangeWarningCode.fcpxmlLayoutLaneSiblings),
    );
    expect(
      first.warnings.map((w) => w.code),
      contains(InterchangeWarningCode.fcpxmlEffectSidecar),
    );
  });

  test(
    'round-trip preserves tracks, source ins/outs, effects, and markers',
    () {
      final original = richTimeline();
      final exported = codec.export(original);
      final imported = codec.import(exported.document);
      expect(imported.hasErrors, isFalse);
      final round = imported.timeline!;
      expect(round.id, original.id);
      expect(round.frameRate, original.frameRate);
      expect(round.width, 1920);
      expect(round.height, 1080);
      expect(round.tracks.map((track) => '${track.id}:${track.kind.name}'), [
        'v1:video',
        'v2:video',
        'a1:audio',
        'a2:audio',
        'cc1:caption',
      ]);
      final clip = clipOf(round, 'v1-c1')!;
      expect(clip.sourceIn, clipOf(original, 'v1-c1')!.sourceIn);
      expect(clip.sourceOut, clipOf(original, 'v1-c1')!.sourceOut);
      expect(clip.effects.single.parameters['sigma'], '3.5');
      expect(clip.metadata['scene'], '1');
      expect(round.markers.single.comment, 'Downbeat');
      expect(round.metadata['show'], 'pilot');
      expect(codec.export(round).document, exported.document);
    },
  );

  test('missing frame size emits a default-format warning', () {
    final timeline = InterchangeTimeline(
      id: 't',
      name: 't',
      frameRate: FrameRate.pal25,
      tracks: [
        InterchangeTrack(
          id: 'v',
          name: 'V',
          kind: TrackKind.video,
          items: [
            InterchangeClip(
              id: 'c',
              name: 'c',
              timelineStart: InterchangeTime.zero,
              duration: InterchangeTime.seconds(1),
              sourceIn: InterchangeTime.zero,
              sourceOut: InterchangeTime.seconds(1),
            ),
          ],
        ),
      ],
    );
    final result = codec.export(timeline);
    expect(
      result.warnings.map((w) => w.code),
      contains(InterchangeWarningCode.fcpxmlAssumedDefaultFormat),
    );
  });

  test(
    'unknown elements and attributes are reported, not dropped silently',
    () {
      const document = '''
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE fcpxml>
<fcpxml version="1.11">
  <resources>
    <format id="r1" frameDuration="1/24s" width="1920" height="1080"/>
  </resources>
  <library>
    <event name="E">
      <project name="P">
        <sequence format="r1" duration="1s" tcStart="0s" tcFormat="NDF" mystery="1">
          <spine>
            <gap name="Studio Sequence" offset="0s" start="0s" duration="1s">
              <asset-clip name="A" offset="0s" start="0s" duration="1s" lane="1"/>
              <weird-clip name="X"/>
            </gap>
          </spine>
        </sequence>
      </project>
    </event>
  </library>
</fcpxml>
''';
      final result = codec.import(document);
      expect(result.timeline, isNotNull);
      expect(
        result.warnings.map((w) => w.code),
        containsAll([
          InterchangeWarningCode.fcpxmlUnknownAttribute,
          InterchangeWarningCode.fcpxmlUnknownElement,
        ]),
      );
    },
  );

  test('invalid XML is a structured error', () {
    final result = codec.import('<not-fcpxml/>');
    expect(result.timeline, isNull);
    expect(result.hasErrors, isTrue);
    expect(
      result.warnings.single.code,
      InterchangeWarningCode.fcpxmlInvalidDocument,
    );
  });
}
