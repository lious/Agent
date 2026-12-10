import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  test('sourceOverVideoTrackRgba full opacity replaces destination', () {
    final dst = opaqueBlackProgramRgba(1, 1);
    final src = Uint8List.fromList([10, 20, 30, 255]);
    sourceOverVideoTrackRgba(
      destination: dst,
      source: src,
      opacityQ16: 65536,
    );
    expect(dst, equals(Uint8List.fromList([10, 20, 30, 255])));
  });

  test('sourceOverVideoTrackRgba half opacity blends toward source', () {
    final dst = Uint8List.fromList([0, 0, 0, 255]);
    final src = Uint8List.fromList([100, 0, 0, 255]);
    sourceOverVideoTrackRgba(
      destination: dst,
      source: src,
      opacityQ16: 32768,
    );
    expect(dst[0], 50);
    expect(dst[3], 255);
  });

  test('sourceOverVideoTrackRgba zero opacity leaves destination', () {
    final dst = Uint8List.fromList([1, 2, 3, 255]);
    final src = Uint8List.fromList([9, 9, 9, 255]);
    sourceOverVideoTrackRgba(
      destination: dst,
      source: src,
      opacityQ16: 0,
    );
    expect(dst, equals(Uint8List.fromList([1, 2, 3, 255])));
  });

  test('videoTracksSortedByOrder ascending', () {
    final json = {
      'sequences': [
        {
          'tracks': [
            {'id': 'v2', 'kind': 'video', 'order': 2, 'items': []},
            {'id': 'a1', 'kind': 'audio', 'order': 0, 'items': []},
            {'id': 'v1', 'kind': 'video', 'order': 0, 'items': []},
          ],
        },
      ],
    };
    final sorted = videoTracksSortedByOrder(json);
    expect(sorted.map((t) => t['id']).toList(), ['v1', 'v2']);
  });

  test('projectJsonWithSingleVideoTrack drops other video tracks', () {
    final json = {
      'sequences': [
        {
          'tracks': [
            {'id': 'v1', 'kind': 'video', 'order': 0, 'items': []},
            {'id': 'v2', 'kind': 'video', 'order': 1, 'items': []},
            {'id': 'a1', 'kind': 'audio', 'order': 2, 'items': []},
          ],
        },
      ],
    };
    final one = projectJsonWithSingleVideoTrack(
      projectJson: json,
      videoTrack: {'id': 'v2', 'kind': 'video', 'order': 1, 'items': []},
    );
    final tracks = (one['sequences'] as List).first['tracks'] as List;
    expect(
      tracks.map((t) => t['id']).toList(),
      ['a1', 'v2'],
    );
  });

  test('sourceOver size mismatch refuses', () {
    expect(
      () => sourceOverVideoTrackRgba(
        destination: Uint8List(4),
        source: Uint8List(8),
        opacityQ16: 65536,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'S5_TRACK_STACK_SIZE_MISMATCH',
        ),
      ),
    );
  });
}
