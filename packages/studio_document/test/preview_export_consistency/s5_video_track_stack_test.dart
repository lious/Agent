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

  test('projectJsonWithSingleVideoTrack drops effects of removed clips', () {
    final json = {
      'effects': [
        {
          'id': 'e-keep',
          'type': 'opacity',
          'owner': {'kind': 'clip', 'id': 'c2'},
          'parameters': {'value': 0.5},
        },
        {
          'id': 'e-drop',
          'type': 'opacity',
          'owner': {'kind': 'clip', 'id': 'c1'},
          'parameters': {'value': 0.5},
        },
      ],
      'sequences': [
        {
          'tracks': [
            {
              'id': 'v1',
              'kind': 'video',
              'order': 0,
              'items': [
                {'id': 'c1'},
              ],
            },
            {
              'id': 'v2',
              'kind': 'video',
              'order': 1,
              'items': [
                {'id': 'c2'},
              ],
            },
          ],
        },
      ],
    };
    final one = projectJsonWithSingleVideoTrack(
      projectJson: json,
      videoTrack: {
        'id': 'v2',
        'kind': 'video',
        'order': 1,
        'items': [
          {'id': 'c2'},
        ],
      },
    );
    final ids = (one['effects'] as List).map((e) => e['id']).toList();
    expect(ids, ['e-keep']);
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

  test('half opacity applied once blends; opacity-onto-black then source-over doubles darken', () {
    // Lower red, upper blue at 50%.
    final red = Uint8List.fromList([200, 0, 0, 255]);
    final blue = Uint8List.fromList([0, 0, 200, 255]);

    final once = Uint8List.fromList(red);
    sourceOverVideoTrackRgba(
      destination: once,
      source: blue,
      opacityQ16: 32768,
    );
    // once: R=100, B=100
    expect(once[0], 100);
    expect(once[2], 100);

    // Buggy path: native composites opacity onto black first, then stack
    // applies opacityQ16 again.
    final ontoBlack = Uint8List.fromList([0, 0, 0, 255]);
    sourceOverVideoTrackRgba(
      destination: ontoBlack,
      source: blue,
      opacityQ16: 32768,
    );
    expect(ontoBlack[2], 100);
    final twice = Uint8List.fromList(red);
    sourceOverVideoTrackRgba(
      destination: twice,
      source: ontoBlack,
      opacityQ16: 32768,
    );
    // twice: R=100, B=50 — blue channel half of correct once-blend
    expect(twice[0], 100);
    expect(twice[2], 50);
    expect(once[2], greaterThan(twice[2]));
  });

  test('projectJsonWithFullOpacityForTrackStack forces clip opacity to 1.0', () {
    final json = {
      'effects': [
        {
          'id': 'e1',
          'type': 'opacity',
          'owner': {'kind': 'clip', 'id': 'c-upper'},
          'enabled': true,
          'parameters': {'value': 0.5},
          'keyframes': <dynamic>[],
        },
        {
          'id': 'e2',
          'type': 'opacity',
          'owner': {'kind': 'clip', 'id': 'c-other'},
          'enabled': true,
          'parameters': {'value': 0.25},
          'keyframes': <dynamic>[],
        },
      ],
      'sequences': [
        {
          'tracks': [
            {
              'id': 'v1',
              'kind': 'video',
              'order': 0,
              'items': [
                {
                  'id': 'c-upper',
                  'effectIds': ['e1'],
                },
              ],
            },
          ],
        },
      ],
    };
    final full = projectJsonWithFullOpacityForTrackStack(
      json,
      clipId: 'c-upper',
    );
    final effects = full['effects'] as List;
    final upper = effects.cast<Map>().singleWhere((e) => e['id'] == 'e1');
    final other = effects.cast<Map>().singleWhere((e) => e['id'] == 'e2');
    expect(upper['parameters']['value'], 1.0);
    expect(other['parameters']['value'], 0.25);
    // Original unchanged.
    expect((json['effects'] as List).first['parameters']['value'], 0.5);
  });

  test('sourceOverVideoTrackRgba transparent source pad leaves destination', () {
    final dst = Uint8List.fromList([200, 0, 0, 255]);
    final src = Uint8List.fromList([0, 0, 0, 0]); // letterbox pad
    sourceOverVideoTrackRgba(
      destination: dst,
      source: src,
      opacityQ16: 65536,
    );
    expect(dst, equals(Uint8List.fromList([200, 0, 0, 255])));
  });

  test('sourceOverVideoTrackRgba multiplies source alpha with clip opacity', () {
    final dst = Uint8List.fromList([200, 0, 0, 255]);
    final src = Uint8List.fromList([0, 0, 200, 128]); // half-alpha blue
    sourceOverVideoTrackRgba(
      destination: dst,
      source: src,
      opacityQ16: 65536,
    );
    // aQ16 = srcA * opacityQ16 ~/ 255
    final aQ16 = (128 * 65536) ~/ 255;
    final expectR = (0 * aQ16 + 200 * (65536 - aQ16)) ~/ 65536;
    final expectB = (200 * aQ16 + 0 * (65536 - aQ16)) ~/ 65536;
    expect(dst[0], expectR);
    expect(dst[2], expectB);
    expect(dst[3], 255);
  });

  test('sourceOverVideoTrackRgba half clip opacity with half source alpha compounds once', () {
    final dst = Uint8List.fromList([200, 0, 0, 255]);
    final src = Uint8List.fromList([0, 0, 200, 128]);
    sourceOverVideoTrackRgba(
      destination: dst,
      source: src,
      opacityQ16: 32768, // 50% clip opacity
    );
    final aQ16 = (128 * 32768) ~/ 255;
    final expectR = (0 * aQ16 + 200 * (65536 - aQ16)) ~/ 65536;
    final expectB = (200 * aQ16 + 0 * (65536 - aQ16)) ~/ 65536;
    expect(dst[0], expectR);
    expect(dst[2], expectB);
    expect(dst[3], 255);
  });
}
