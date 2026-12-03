import 'dart:convert';

import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:test/test.dart';

AdjustmentLayerClip layer(
  String id,
  int track, {
  double start = 1,
  double end = 4,
  bool enabled = true,
  KeyframeTrack? intensityTrack,
  MaskStack? masks,
}) => AdjustmentLayerClip(
  id: id,
  start: start,
  end: end,
  trackIndex: track,
  enabled: enabled,
  effects: [
    AdjustmentEffect(id: 'color.exposure', parameters: {'stops': 1}),
  ],
  intensity: .8,
  intensityTrack: intensityTrack,
  masks: masks,
);
void main() {
  const resolver = AdjustmentStackResolver();
  test('only below video tracks, inclusive/exclusive timing and stable track/id order', () {
    final layers = [
      layer('z', 3),
      layer('below', 0),
      layer('a', 3),
      layer('mid', 2),
      layer('disabled', 4, enabled: false),
    ];
    final active = resolver.resolve(layers, time: 1, videoTrackIndex: 1);
    expect(active.map((r) => r.layer.id), ['mid', 'a', 'z']);
    expect(resolver.resolve(layers, time: 4, videoTrackIndex: 1), isEmpty);
    expect(resolver.resolve(layers, time: 0, videoTrackIndex: 1), isEmpty);
    expect(resolver.resolve(layers, time: 2, videoTrackIndex: 3), isEmpty);
    expect(
      resolver.resolve(layers, time: 2, videoTrackIndex: 0, isVideo: false),
      isEmpty,
    );
    expect(layers.first.id, 'z');
  });
  test(
    'local intensity keyframes and mask sampling are explicitly separated',
    () {
      final track = KeyframeTrack(
        property: 'opacity',
        keys: [
          BezierKeyframe(time: 0, value: 0),
          BezierKeyframe(time: 2, value: 1),
        ],
      );
      final m = MaskStack([
            MaskStackEntry(ShapeMask(id: 'm', shape: MaskShape.circle)),
          ]),
          l = layer('adjust', 2, intensityTrack: track, masks: m);
      final pending = resolver.resolve([l], time: 2, videoTrackIndex: 0).single;
      expect(pending.intensity, closeTo(.4, 1e-12));
      expect(pending.requiresMaskSampling, isTrue);
      expect(pending.maskCoverage, isNull);
      final inside = resolver
              .resolve([l], time: 2, videoTrackIndex: 0, x: .5, y: .5)
              .single,
          outside = resolver
              .resolve([l], time: 2, videoTrackIndex: 0, x: 0, y: 0)
              .single;
      expect(inside.maskCoverage, 1);
      expect(inside.requiresMaskSampling, isFalse);
      expect(outside.maskCoverage, 0);
      expect(
        AdjustmentLayerClip.fromJson(
          jsonDecode(jsonEncode(l.toJson())) as Map<String, dynamic>,
        ).toJson(),
        l.toJson(),
      );
    },
  );
  test(
    'invalid interval/duplicate identities/nonfinite parameters rejected',
    () {
      expect(() => layer('x', 1, start: 4, end: 1), throwsArgumentError);
      expect(
        () => resolver.resolve(
          [layer('same', 1), layer('same', 2)],
          time: 2,
          videoTrackIndex: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => resolver.resolve([], time: 2, videoTrackIndex: 0, x: 0),
        throwsArgumentError,
      );
      expect(
        () => AdjustmentEffect(id: 'e', parameters: {'v': double.nan}),
        throwsArgumentError,
      );
    },
  );
}
