import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0599 — distinct Linux marker/snap/retime refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

TimelineMarker mk({
  String id = 'm1',
  String label = 'ok',
  Q? time,
  Q? duration,
  String anchorKind = 'absolute',
  String? anchorClipId,
  List<num> color = const [1, 0.8, 0.2, 1],
}) =>
    TimelineMarker(
      id,
      sequenceId: 'seq1',
      label: label,
      time: time ?? Q.of(0),
      duration: duration,
      anchorKind: anchorKind,
      anchorClipId: anchorClipId,
      colorRGBA: color,
    );

void main() {
  test('L0599 EXC.MARKER_INVALID label too long', () {
    expect(() => mk(label: 'x' * 1025), code('MARKER_INVALID'));
  });

  test('L0599 EXC.MARKER_INVALID null in label', () {
    expect(() => mk(label: 'a\u0000b'), code('MARKER_INVALID'));
  });

  test('L0599 EXC.INVALID_RANGE marker negative time', () {
    expect(() => mk(time: Q.of(0) - Q.of(1)), code('INVALID_RANGE'));
  });

  test('L0599 EXC.MARKER_INVALID color out of range', () {
    expect(() => mk(color: [1, 1, 1, 2]), code('MARKER_INVALID'));
  });

  test('L0599 EXC.ANCHOR_INVALID absolute with clipId', () {
    expect(
      () => mk(anchorKind: 'absolute', anchorClipId: 'c1'),
      code('ANCHOR_INVALID'),
    );
  });

  test('L0599 EXC.ANCHOR_INVALID clipLocal without clipId', () {
    expect(() => mk(anchorKind: 'clipLocal'), code('ANCHOR_INVALID'));
  });

  test('L0599 EXC.MARKER_ANCHOR_NOT_IMPLEMENTED unknown kind', () {
    expect(() => mk(anchorKind: 'source'), code('MARKER_ANCHOR_NOT_IMPLEMENTED'));
  });

  test('L0599 EXC.ANCHOR_OUT_OF_RANGE anchoredToClip', () {
    final m = mk(time: Q.of(5), duration: Q.of(1));
    expect(
      () => m.anchoredToClip('c1', Q.of(0), Q.of(4)),
      code('ANCHOR_OUT_OF_RANGE'),
    );
  });

  test('L0599 EXC.SNAP_SCALE_INVALID zero pps', () {
    expect(
      () => TimelineViewport(origin: Q.of(0), pixelsPerSecond: Q.of(0)),
      code('SNAP_SCALE_INVALID'),
    );
  });

  test('L0599 EXC.SNAP_POINT_INVALID negative time', () {
    expect(
      () => SnapPoint(SnapKind.playhead, 'p1', Q.of(0) - Q.of(1)),
      code('SNAP_POINT_INVALID'),
    );
  });

  test('L0599 EXC.SNAP_OWNER_REQUIRED cut without owner', () {
    expect(
      () => SnapPoint(SnapKind.cut, 'cut1', Q.of(1)),
      code('SNAP_OWNER_REQUIRED'),
    );
  });

  test('L0599 EXC.EMPTY_SELECTION resolveMoveSnap no sources', () {
    expect(
      () => resolveMoveSnap(
        sources: const [],
        targets: [SnapPoint(SnapKind.playhead, 't1', Q.of(1))],
        excludedClipIds: {},
        requestedDelta: Q.of(0),
        viewport: TimelineViewport(origin: Q.of(0), pixelsPerSecond: Q.of(100)),
        referenceTime: Q.of(0),
        quantize: (q) => q,
      ),
      code('EMPTY_SELECTION'),
    );
  });

  test('L0599 EXC.INVALID_RANGE RetimeMap.linear zero rate', () {
    expect(
      () => RetimeMap.linear(rate: Q.of(0), duration: Q.of(1)),
      code('INVALID_RANGE'),
    );
  });

  test('L0599 EXC.INVALID_RANGE RetimeMap.linear zero duration', () {
    expect(
      () => RetimeMap.linear(rate: Q.of(1), duration: Q.of(0)),
      code('INVALID_RANGE'),
    );
  });

  test('L0599 EXC.INVALID_RANGE GainPoint negative time', () {
    expect(() => GainPoint(Q.of(0) - Q.of(1), 0.0), code('INVALID_RANGE'));
  });
}
