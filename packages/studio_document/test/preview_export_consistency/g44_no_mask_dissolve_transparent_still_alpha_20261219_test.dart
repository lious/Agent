import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G44 document-layer tests (D1-D5): no-mask dissolve window with
/// decodable transparent still leg(s). G44 does not change
/// packages/studio_document; these tests pin existing document semantics.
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
  newId: () => 'g44-edit-${_serial++}',
  nextVersion: (id) => '90',
);

const _left = 'g44-left';
const _right = 'g44-right';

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

void _makeStill(Map<String, dynamic> d, String clipId) {
  final assetId = (_clipById(d, clipId)['source'] as Map)['id'];
  final asset =
      (d['assets'] as List).cast<Map>().singleWhere((a) => a['id'] == assetId);
  asset['kind'] = 'image';
  if (asset.containsKey('streams')) asset['streams'] = <dynamic>[];
  for (final t in d['sequences'][0]['tracks'] as List) {
    for (final i in (t as Map)['items'] as List) {
      final src = (i as Map)['source'];
      if (src is Map && src['id'] == assetId) src['streamId'] = null;
    }
  }
}

void main() {
  group('PEC G44 document layer: no-mask dissolve transparent still (D1-D5)', () {
    test('D1: single-track dissolve, left leg transparent still, no mask constructs and round-trips with no mask effect', () {
      final p = _transitionFixture('dissolve');
      final d = p.toJson();
      _makeStill(d, _left);
      final roundTrip = ProjectDocument.fromJson(d);
      final rt = roundTrip.toJson();
      expect(clipMaskSpec(rt, _left), isNull);
      expect(clipMaskSpec(rt, _right), isNull);
      expect(clipMaskWithSameClipEffectsSpec(rt, _left), isNull);
      final leftClip = _clipById(rt, _left);
      expect((leftClip['effectIds'] as List), isEmpty);
    });

    test('D2: stillImageAlphaEligible / stillImageAlphaMaskEligible / G33 eligibility remain false when inTransitionWindow is true', () {
      final p = _edit(
        _transitionFixture('dissolve'),
        SetClipCrop(_left, {...identityCrop, 'left': 0.25}),
      );
      final d = p.toJson();
      _makeStill(d, _left);
      final assetId = (_clipById(d, _left)['source'] as Map)['id'] as String;
      expect(
        stillImageAlphaEligible(
          project: d,
          clipId: _left,
          assetId: assetId,
          inTransitionWindow: true,
        ),
        isFalse,
      );
      expect(
        stillImageAlphaMaskEligible(
          project: d,
          clipId: _left,
          assetId: assetId,
          inTransitionWindow: true,
        ),
        isFalse,
      );
      expect(
        stillImageAlphaEffectsEligible(
          project: d,
          clipId: _left,
          assetId: assetId,
          rasterEffects: {'crop': {...identityCrop, 'left': 0.25}},
          inTransitionWindow: true,
        ),
        isFalse,
      );
    });

    test('D3: projectJsonWithIsolatedTransitionLeg strips transition and preserves still asset and static effects', () {
      final p = _edit(
        _transitionFixture('dissolve'),
        SetClipCrop(_left, {...identityCrop, 'left': 0.25}),
      );
      final d = p.toJson();
      _makeStill(d, _left);
      final doc = ProjectDocument.fromJson(d);
      final graph = TimelineVideoGraph(doc);
      final point = graph.sampleFrame(Q.of(1));
      expect(point.secondary, isNotNull);

      final isolated = projectJsonWithIsolatedTransitionLeg(
        d,
        leg: point,
        time: Q.of(1),
      );
      final isoDoc = ProjectDocument.fromJson(isolated);
      final isoGraph = TimelineVideoGraph(isoDoc);
      final isoPoint = isoGraph.sampleFrame(Q.of(1));
      expect(isoPoint.secondary, isNull);
      expect(isoPoint.clipId, _left);
      final isoAsset = (isolated['assets'] as List).cast<Map>().singleWhere(
            (a) => a['id'] == isoPoint.assetId,
          );
      expect(isoAsset['kind'], 'image');
      expect(
        stillImageAlphaEffectsEligible(
          project: isolated,
          clipId: isoPoint.clipId,
          assetId: isoPoint.assetId!,
          rasterEffects: {'crop': {...identityCrop, 'left': 0.25}},
          inTransitionWindow: false,
        ),
        isTrue,
      );
    });

    test('D4: right leg transparent still and both legs transparent stills construct and round-trip', () {
      for (final legs in [
        [_right],
        [_left, _right],
      ]) {
        final d = _transitionFixture('dissolve').toJson();
        for (final cid in legs) {
          _makeStill(d, cid);
        }
        final rt = ProjectDocument.fromJson(d);
        final graph = TimelineVideoGraph(rt);
        final pt = graph.sampleFrame(Q.of(1));
        expect(pt.secondary, isNotNull);
        expect(isCrossDissolvePoint(pt), isTrue);
      }
    });

    test('D5: isCrossDissolvePoint is true for dissolve and false for wipe', () {
      final dissolveGraph = TimelineVideoGraph(_transitionFixture('dissolve'));
      final dissolvePt = dissolveGraph.sampleFrame(Q.of(1));
      expect(isCrossDissolvePoint(dissolvePt), isTrue);

      final wipeGraph = TimelineVideoGraph(_transitionFixture('wipe'));
      final wipePt = wipeGraph.sampleFrame(Q.of(1));
      expect(wipePt.secondary, isNotNull);
      expect(isCrossDissolvePoint(wipePt), isFalse);
    });
  });
}
