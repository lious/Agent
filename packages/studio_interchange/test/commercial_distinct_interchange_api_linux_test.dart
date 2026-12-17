import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

/// ADR 0606 — cover catalogued interchange product surfaces with real fixtures.
void main() {
  const edl = EdlCodec();
  const otio = OtioCodec();
  const fcpxml = FcpxmlCodec();

  InterchangeTimeline simpleCut({
    FrameRate rate = FrameRate.film24,
    int frames = 48,
  }) {
    InterchangeTime f(int n) => InterchangeTime.fromFrames(n, rate);
    return InterchangeTimeline(
      id: 't1',
      name: 'Simple Cut',
      frameRate: rate,
      tracks: [
        InterchangeTrack(
          id: 'v1',
          name: 'V1',
          kind: TrackKind.video,
          items: [
            InterchangeClip(
              id: 'c1',
              name: 'A',
              timelineStart: f(0),
              duration: f(frames),
              sourceIn: f(0),
              sourceOut: f(frames),
              media: const MediaReference(name: 'REEL1'),
            ),
          ],
        ),
      ],
      markers: [
        InterchangeMarker(
          id: 'm1',
          time: f(frames ~/ 2),
          name: 'Mid',
          color: 'RED',
        ),
      ],
    );
  }

  test('L0606 FrameRate film24 display fps', () {
    expect(FrameRate.film24.displayFps, 24);
    expect(FrameRate.film24.dropFrame, isFalse);
  });

  test('L0606 FrameRate ntsc drop vs non-drop distinct', () {
    expect(FrameRate.ntsc2997Drop.dropFrame, isTrue);
    expect(FrameRate.ntsc2997NonDrop.dropFrame, isFalse);
    expect(
      FrameRate.ntsc2997Drop.numerator,
      FrameRate.ntsc2997NonDrop.numerator,
    );
  });

  test('L0606 FrameRate rejects non-positive', () {
    expect(() => FrameRate(numerator: 0, denominator: 1), throwsArgumentError);
  });

  test('L0606 FrameRate known list includes pal and film', () {
    expect(FrameRate.known, contains(FrameRate.pal25));
    expect(FrameRate.known, contains(FrameRate.film23976));
  });

  test('L0606 InterchangeTime fromFrames and seconds', () {
    final t = InterchangeTime.fromFrames(24, FrameRate.film24);
    expect(t, InterchangeTime.seconds(1));
  });

  test('L0606 InterchangeTime FCPXML parse roundtrip', () {
    final t = InterchangeTime.parseFcpxml('1001/24000s');
    expect(t.toFcpxml(), '1001/24000s');
  });

  test('L0606 InterchangeTime zero compare', () {
    expect(InterchangeTime.zero.compareTo(InterchangeTime.seconds(0)), 0);
    expect(InterchangeTime.seconds(1) > InterchangeTime.zero, isTrue);
  });

  test('L0606 InterchangeTime rejects zero denominator', () {
    expect(() => InterchangeTime.rational(1, 0), throwsArgumentError);
  });

  test('L0606 EdlCodec export deterministic TITLE and FCM', () {
    final timeline = simpleCut();
    final a = edl.export(timeline);
    final b = edl.export(timeline);
    expect(a.document, b.document);
    expect(a.document.startsWith('TITLE: Simple Cut'), isTrue);
    expect(a.document.contains('FCM: NON-DROP FRAME'), isTrue);
  });

  test('L0606 EdlCodec roundtrip clip name and duration', () {
    final original = simpleCut(frames: 48);
    final exported = edl.export(original);
    final imported = edl.import(exported.document);
    expect(imported.hasErrors, isFalse);
    final round = imported.timeline!;
    expect(round.name, 'Simple Cut');
    expect(round.tracks.single.clips.single.name, 'A');
    expect(
      round.tracks.single.clips.single.duration,
      InterchangeTime.fromFrames(48, FrameRate.film24),
    );
  });

  test('L0606 EdlCodec drop-frame uses semicolon timecode', () {
    const rate = FrameRate.ntsc2997Drop;
    final timeline = simpleCut(rate: rate, frames: 1800);
    final exported = edl.export(timeline);
    expect(exported.document.contains('FCM: DROP FRAME'), isTrue);
    expect(exported.document.contains(';'), isTrue);
  });

  test('L0606 EdlCodec invalid document yields warnings', () {
    final imported = edl.import('NOT AN EDL');
    expect(imported.warnings, isNotEmpty);
  });

  test('L0606 EdlCodec marker comment appears in export', () {
    final exported = edl.export(simpleCut());
    expect(exported.document.contains('* LOC:'), isTrue);
    expect(exported.document.contains('Mid'), isTrue);
  });

  test('L0606 OtioCodec export import roundtrip name', () {
    final original = simpleCut();
    final exported = otio.export(original);
    final imported = otio.import(exported.document);
    expect(imported.hasErrors, isFalse);
    expect(imported.timeline!.name, 'Simple Cut');
    expect(imported.timeline!.frameRate, FrameRate.film24);
  });

  test('L0606 OtioCodec preserves marker', () {
    final original = simpleCut();
    final exported = otio.export(original);
    final imported = otio.import(exported.document);
    expect(imported.timeline!.markers, isNotEmpty);
    expect(imported.timeline!.markers.first.name, 'Mid');
  });

  test('L0606 FcpxmlCodec export contains fcpxml root', () {
    final exported = fcpxml.export(simpleCut());
    expect(exported.document.toLowerCase(), contains('fcpxml'));
  });

  test('L0606 FcpxmlCodec roundtrip clip count', () {
    final original = simpleCut(frames: 24);
    final exported = fcpxml.export(original);
    final imported = fcpxml.import(exported.document);
    expect(imported.hasErrors, isFalse);
    expect(imported.timeline!.tracks.single.clips.length, 1);
  });

  test('L0606 MediaReference equality and json', () {
    const a = MediaReference(mediaId: 'm1', name: 'N');
    const b = MediaReference(mediaId: 'm1', name: 'N');
    expect(a, b);
    expect(MediaReference.fromJson(a.toJson()), a);
  });

  test('L0606 InterchangeEffect fingerprint is stable', () {
    final fx = InterchangeEffect(
      id: 'e1',
      effectId: 'blur',
      name: 'Blur',
      parameters: const {'radius': '2', 'sigma': '1'},
    );
    expect(fx.fingerprintSource, contains('blur'));
    expect(fx.fingerprintSource, contains('radius=2'));
    expect(InterchangeEffect.fromJson(fx.toJson()), fx);
  });

  test('L0606 InterchangeTrack extent follows clip end', () {
    final rate = FrameRate.film24;
    final track = InterchangeTrack(
      id: 'v1',
      name: 'V1',
      kind: TrackKind.video,
      items: [
        InterchangeClip(
          id: 'c1',
          name: 'A',
          timelineStart: InterchangeTime.fromFrames(10, rate),
          duration: InterchangeTime.fromFrames(20, rate),
          sourceIn: InterchangeTime.zero,
          sourceOut: InterchangeTime.fromFrames(20, rate),
        ),
      ],
    );
    expect(track.extent, InterchangeTime.fromFrames(30, rate));
  });

  test('L0606 InterchangeTimeline computedDuration', () {
    final t = simpleCut(frames: 60);
    expect(
      t.computedDuration,
      InterchangeTime.fromFrames(60, FrameRate.film24),
    );
  });

  test('L0606 InterchangeTimeline JSON roundtrip id and rate', () {
    final t = simpleCut();
    final copy = InterchangeTimeline.fromJson(t.toJson());
    expect(copy.id, t.id);
    expect(copy.frameRate, t.frameRate);
    expect(copy.tracks.length, 1);
  });

  test('L0606 TrackKind video audio caption are distinct', () {
    expect(TrackKind.video, isNot(TrackKind.audio));
    expect(TrackKind.caption, isNot(TrackKind.video));
  });

  test('L0606 TransitionType dissolve distinct from cut', () {
    expect(TransitionType.dissolve, isNot(TransitionType.cut));
  });

  test('L0606 ExportPreset catalog exposes named delivery presets', () {
    expect(ExportPreset.builtins, isNotEmpty);
    final ids = ExportPreset.builtins.map((p) => p.id).toSet();
    expect(ids.length, ExportPreset.builtins.length);
  });

  test('L0606 FrameRate formatTimecode film24 second', () {
    final tc = FrameRate.film24.formatTimecode(24);
    expect(tc, contains('00:00:01'));
  });

  test('L0606 WarningSink accumulates structured codes', () {
    final sink = WarningSink();
    sink.add(
      code: InterchangeWarningCode.edlInvalidLine,
      severity: WarningSeverity.error,
      message: 'bad',
    );
    expect(sink.warnings.single.code, InterchangeWarningCode.edlInvalidLine);
    expect(sink.warnings.single.severity, WarningSeverity.error);
  });

  test('L0606 Edl multi-video warns unsupported second track', () {
    final rate = FrameRate.film24;
    InterchangeTime f(int n) => InterchangeTime.fromFrames(n, rate);
    final timeline = InterchangeTimeline(
      id: 'multi',
      name: 'Multi',
      frameRate: rate,
      tracks: [
        for (final id in ['v1', 'v2'])
          InterchangeTrack(
            id: id,
            name: id.toUpperCase(),
            kind: TrackKind.video,
            items: [
              InterchangeClip(
                id: '$id-c',
                name: id,
                timelineStart: f(0),
                duration: f(24),
                sourceIn: f(0),
                sourceOut: f(24),
                media: const MediaReference(name: 'R'),
              ),
            ],
          ),
      ],
    );
    final exported = edl.export(timeline);
    expect(
      exported.warnings.map((w) => w.code),
      contains(InterchangeWarningCode.edlUnsupportedMultiVideoTrack),
    );
  });

  test('L0606 InterchangeClip copy equality via json', () {
    final rate = FrameRate.pal25;
    final clip = InterchangeClip(
      id: 'c',
      name: 'N',
      timelineStart: InterchangeTime.zero,
      duration: InterchangeTime.fromFrames(25, rate),
      sourceIn: InterchangeTime.zero,
      sourceOut: InterchangeTime.fromFrames(25, rate),
    );
    expect(InterchangeClip.fromJson(clip.toJson()), clip);
  });

  test('L0606 Otio and Edl documents differ for same timeline', () {
    final t = simpleCut();
    final a = edl.export(t).document;
    final b = otio.export(t).document;
    expect(a, isNot(b));
  });

  test('L0606 InterchangeMarker color optional roundtrip', () {
    final m = InterchangeMarker(
      id: 'm',
      time: InterchangeTime.seconds(1),
      name: 'Beat',
      color: 'BLUE',
      comment: 'hit',
    );
    final copy = InterchangeMarker.fromJson(m.toJson());
    expect(copy.color, 'BLUE');
    expect(copy.comment, 'hit');
  });
}
