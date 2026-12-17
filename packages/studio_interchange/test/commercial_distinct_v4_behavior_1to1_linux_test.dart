/// ADR 0608 — v4 1:1 BEHAVIOR coverage (named test title = catalog id).
import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  test(
    'BEHAVIOR.type.studio_interchange.FrameRate distinct product assert',
    () {
      expect(FrameRate.film24.displayFps, 24);
    },
  );

  test(
    'BEHAVIOR.type.studio_interchange.InterchangeTime distinct product assert',
    () {
      expect(
        InterchangeTime.fromFrames(24, FrameRate.film24),
        InterchangeTime.seconds(1),
      );
    },
  );

  test('BEHAVIOR.type.studio_interchange.EdlCodec distinct product assert', () {
    const c = EdlCodec();
    final t = InterchangeTimeline(
      id: 't',
      name: 'N',
      frameRate: FrameRate.film24,
    );
    expect(c.export(t).document, contains('TITLE:'));
  });

  test(
    'BEHAVIOR.surface.studio_interchange.OtioCodec distinct product assert',
    () {
      const c = OtioCodec();
      final t = InterchangeTimeline(
        id: 't',
        name: 'N',
        frameRate: FrameRate.film24,
      );
      expect(c.export(t).document, isNotEmpty);
    },
  );

  test(
    'BEHAVIOR.type.studio_interchange.FcpxmlCodec distinct product assert',
    () {
      const c = FcpxmlCodec();
      final t = InterchangeTimeline(
        id: 't',
        name: 'N',
        frameRate: FrameRate.film24,
      );
      expect(c.export(t).document.toLowerCase(), contains('fcpxml'));
    },
  );

  test('BEHAVIOR.type.studio_interchange.InterchangeTimeline distinct product assert', () {
    final t = InterchangeTimeline(
      id: 't',
      name: 'N',
      frameRate: FrameRate.pal25,
    );
    expect(t.frameRate, FrameRate.pal25);
  });

  test('BEHAVIOR.surface.studio_interchange.InterchangeTrack distinct product assert', () {
    final tr = InterchangeTrack(id: 'v1', name: 'V1', kind: TrackKind.video);
    expect(tr.clips, isEmpty);
  });

  test(
    'BEHAVIOR.type.studio_interchange.InterchangeClip distinct product assert',
    () {
      final c = InterchangeClip(
        id: 'c',
        name: 'A',
        timelineStart: InterchangeTime.zero,
        duration: InterchangeTime.seconds(1),
        sourceIn: InterchangeTime.zero,
        sourceOut: InterchangeTime.seconds(1),
      );
      expect(c.name, 'A');
    },
  );

  test(
    'BEHAVIOR.type.studio_interchange.MediaReference distinct product assert',
    () {
      expect(const MediaReference(name: 'R').name, 'R');
    },
  );

  test(
    'BEHAVIOR.type.studio_interchange.ExportPreset distinct product assert',
    () {
      expect(ExportPreset.builtins, isNotEmpty);
    },
  );

  test(
    'BEHAVIOR.type.studio_interchange.WarningSink distinct product assert',
    () {
      final s = WarningSink();
      s.add(
        code: InterchangeWarningCode.edlInvalidLine,
        message: 'x',
        severity: WarningSeverity.error,
      );
      expect(s.warnings, isNotEmpty);
    },
  );

  test('BEHAVIOR.surface.studio_interchange.InterchangeMarker distinct product assert', () {
    final m = InterchangeMarker(
      id: 'm',
      time: InterchangeTime.seconds(1),
      name: 'B',
    );
    expect(m.name, 'B');
  });
}
