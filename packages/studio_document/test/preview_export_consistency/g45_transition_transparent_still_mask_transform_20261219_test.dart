import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G45 document-layer tests (D1-D5): dissolve transition window and
/// out-of-window transparent still + non-identity invertible static
/// mask.transform (+ optional same-clip non-identity static effects).
/// G45 does not modify packages/studio_document; these tests pin existing
/// document-layer admission and isolated-leg semantics.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

Map<String, dynamic> _base() {
  final candidates = [
    '../../fixtures/project/local-video.json',
    'fixtures/project/local-video.json',
  ];
  final f = candidates.map(File.new).firstWhere((f) => f.existsSync());
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

Q _q(int n, int d) => Q(BigInt.from(n), BigInt.from(d));

int _serial = 0;
ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  newId: () => 'g45-edit-${_serial++}',
  nextVersion: (id) => '90',
);

const _left = 'g45-left';
const _right = 'g45-right';
const _maskHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

ProjectDocument _transitionFixture(String kind) {
  final d = _base();
  final s = d['sequences'][0], t = s['tracks'][0], left = t['items'][0];
  left['id'] = _left;
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = jsonDecode(jsonEncode(left)) as Map<String, dynamic>;
  right['id'] = _right;
  right['timelineRange']['start'] = Q.of(1).toJson();
  right['sourceRange']['start'] = Q.of(1).toJson();
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  final p = ProjectDocument.fromJson(d);
  final b = _q(1, 6);
  final op = switch (kind) {
    'dissolve' => SetDissolve(_left, _right, b, b),
    'wipe' => SetWipeTransition(_left, _right, b, b),
    _ => throw ArgumentError(kind),
  };
  return _edit(p, op);
}

Map _clipById(Map<String, dynamic> d, String id) {
  for (final i in d['sequences'][0]['tracks'][0]['items'] as List) {
    if ((i as Map)['id'] == id) return i;
  }
  throw StateError(id);
}

Map<String, dynamic> _attachMask(
  Map<String, dynamic> d,
  String clipId, {
  List<num> transform = const [1, 0, 0, 1, 4, 0],
  bool invert = false,
  List<Map<String, dynamic>> keyframes = const [],
}) {
  final copy = jsonDecode(jsonEncode(d)) as Map<String, dynamic>;
  final blobs = copy['blobs'] as List;
  if (!blobs.any((b) => (b as Map)['hash'] == _maskHash)) {
    blobs.add({
      'hash': _maskHash,
      'bytes': '128',
      'mime': 'image/png',
      'packagePath': 'assets/g45-mask.png',
      'role': 'mask',
    });
  }
  final eid = 'g45-mask-$clipId';
  (copy['effects'] as List).add({
    'id': eid,
    'version': '1',
    'owner': {'kind': 'clip', 'id': clipId},
    'pluginVersion': '1.0.0',
    'type': 'mask',
    'enabled': true,
    'parameters': {
      'blobHash': _maskHash,
      'invert': invert,
      'transform': transform,
    },
    'keyframes': keyframes,
    'extensions': <String, dynamic>{},
  });
  (_clipById(copy, clipId)['effectIds'] as List).add(eid);
  return ProjectDocument.fromJson(copy).toJson();
}

void main() {
  test('D1: dissolve left leg transparent-still shape + non-identity mt admits clipMaskTransformSpec', () {
    final p = _transitionFixture('dissolve');
    final d = _attachMask(p.toJson(), _left, transform: const [1, 0, 0, 1, 4, 0]);
    final spec = clipMaskTransformSpec(d, _left);
    expect(spec, isNotNull);
    expect(spec!.blobHash, _maskHash);
    expect(spec.transform, equals([1.0, 0.0, 0.0, 1.0, 4.0, 0.0]));
    expect(spec.invert, isFalse);
  });

  test('D2: dissolve left leg + non-identity mt + crop left 0.25 admits clipMaskTransformWithSameClipEffectsSpec', () {
    final p = _edit(
      _transitionFixture('dissolve'),
      SetClipCrop(_left, {...identityCrop, 'left': 0.25}),
    );
    final d = _attachMask(p.toJson(), _left, transform: const [1, 0, 0, 1, 4, 0]);
    final spec = clipMaskTransformWithSameClipEffectsSpec(d, _left);
    expect(spec, isNotNull);
    expect(spec!.blobHash, _maskHash);
    expect(spec.transform, equals([1.0, 0.0, 0.0, 1.0, 4.0, 0.0]));
    expect(spec.invert, isFalse);
  });

  test('D3: singular mt and mask keyframes fail-closed with UNSUPPORTED_EDIT_TECHNIQUE', () {
    final p = _transitionFixture('dissolve');
    final singular = _attachMask(p.toJson(), _left, transform: const [0, 0, 0, 0, 0, 0]);
    expect(
      () => clipMaskTransformSpec(singular, _left),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')),
    );

    final kf = _attachMask(
      p.toJson(),
      _left,
      transform: const [1, 0, 0, 1, 4, 0],
      keyframes: [
        {
          'id': 'kf-1',
          'param': 'invert',
          'localTime': Q.of(0).toJson(),
          'value': 1,
          'interpolation': 'hold',
          'easing': null,
        },
      ],
    );
    expect(
      () => clipMaskTransformSpec(kf, _left),
      throwsA(isA<StudioException>().having((e) => e.code, 'code', 'UNSUPPORTED_EDIT_TECHNIQUE')),
    );
  });

  test('D4: projectJsonWithIsolatedTransitionLeg removes track transition while preserving mask and effects', () {
    final p = _edit(
      _transitionFixture('dissolve'),
      SetClipCrop(_left, {...identityCrop, 'left': 0.25}),
    );
    final d = _attachMask(p.toJson(), _left, transform: const [1, 0, 0, 1, 4, 0]);
    final doc = ProjectDocument.fromJson(d);
    final graph = TimelineVideoGraph(doc);
    final pt = graph.sampleFrame(Q.of(1));
    expect(pt.secondary, isNotNull);
    final iso = projectJsonWithIsolatedTransitionLeg(d, leg: pt, time: Q.of(1));
    expect((iso['transitions'] as List), isEmpty);
    final fx = (iso['effects'] as List).cast<Map>();
    expect(fx.any((e) => e['type'] == 'mask' && (e['owner'] as Map)['id'] == _left), isTrue);
    expect(fx.any((e) => e['type'] == 'crop' && (e['owner'] as Map)['id'] == _left), isTrue);
    final spec = clipMaskTransformWithSameClipEffectsSpec(iso, _left);
    expect(spec, isNotNull);
    expect(spec!.transform, equals([1.0, 0.0, 0.0, 1.0, 4.0, 0.0]));
  });

  test('D5: isCrossDissolvePoint is true for dissolve and false for wipe', () {
    final dis = _transitionFixture('dissolve');
    final wipe = _transitionFixture('wipe');
    final disPt = TimelineVideoGraph(dis).sampleFrame(Q.of(1));
    final wipePt = TimelineVideoGraph(wipe).sampleFrame(Q.of(1));
    expect(disPt.secondary, isNotNull);
    expect(wipePt.secondary, isNotNull);
    expect(isCrossDissolvePoint(disPt), isTrue);
    expect(isCrossDissolvePoint(wipePt), isFalse);
  });
}
