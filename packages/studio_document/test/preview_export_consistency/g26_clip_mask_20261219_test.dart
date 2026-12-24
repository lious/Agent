import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G26 document-layer tests (D1-D8): clip-owned 'mask' effect admission
/// (bounded subset: static, identity mask transform, identity/absent crop /
/// transform2d / colorBasic) and pure-Dart coverage application.
/// Linux host CPU verification only; preview/export remain inconsistent overall.

const _maskHash =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';

Matcher _code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Map<String, dynamic> _base() {
  final candidates = [
    '../../fixtures/project/local-video.json',
    'fixtures/project/local-video.json',
  ];
  final f = candidates.map(File.new).firstWhere((f) => f.existsSync());
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

String _clipId(Map<String, dynamic> d) =>
    d['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

Map _clip(Map<String, dynamic> d) =>
    d['sequences'][0]['tracks'][0]['items'][0] as Map;

int _serial = 0;
ProjectDocument _edit(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  newId: () => 'g26-edit-${_serial++}',
  nextVersion: (id) => '90',
);

Map<String, dynamic> _maskEffect(
  String clipId, {
  String id = 'g26-mask-1',
  String blobHash = _maskHash,
  List<num> transform = const [1, 0, 0, 1, 0, 0],
  bool invert = false,
  bool enabled = true,
  String pluginVersion = '1.0.0',
  Map<String, dynamic>? extensions,
  List<dynamic>? keyframes,
  Map<String, dynamic>? extraParams,
}) => {
  'id': id,
  'version': '1',
  'owner': {'kind': 'clip', 'id': clipId},
  'pluginVersion': pluginVersion,
  'enabled': enabled,
  'keyframes': keyframes ?? <dynamic>[],
  'extensions': extensions ?? <String, dynamic>{},
  'type': 'mask',
  'parameters': {
    'blobHash': blobHash,
    'transform': transform,
    'invert': invert,
    ...?extraParams,
  },
};

/// Adds a mask blob + clip mask effect to [d] (mutates and returns it).
Map<String, dynamic> _withMask(
  Map<String, dynamic> d, {
  String role = 'mask',
  bool attach = true,
  bool addBlob = true,
  Map<String, dynamic>? effect,
}) {
  final clipId = _clipId(d);
  final e = effect ?? _maskEffect(clipId);
  if (addBlob) {
    (d['blobs'] as List).add({
      'hash': e['parameters']['blobHash'],
      'bytes': '100',
      'mime': 'image/png',
      'packagePath': role == 'original'
          ? 'originals/${(e['parameters']['blobHash'] as String).substring(7)}'
          : 'assets/g26-mask.png',
      'role': role,
    });
  }
  (d['effects'] as List).add(e);
  if (attach) (_clip(d)['effectIds'] as List).add(e['id']);
  return d;
}

Uint8List _ramp(int w, int h) {
  final b = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    b[i * 4] = (i * 37) % 256;
    b[i * 4 + 1] = (i * 91 + 20) % 256;
    b[i * 4 + 2] = (255 - i * 13) % 256;
    b[i * 4 + 3] = (i * 53 + 7) % 256;
  }
  return b;
}

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void main() {
  group('PEC G26 clip mask document layer (D1-D8)', () {
    test('D1: no mask -> null; disabled mask -> null', () {
      final d = _base();
      expect(clipMaskSpec(d, _clipId(d)), isNull);
      final e = _withMask(_base(), effect: _maskEffect(_clipId(d), enabled: false));
      expect(clipMaskSpec(e, _clipId(e)), isNull);
      expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(e)),
          returnsNormally);
    });

    test('D2: valid identity mask returns blobHash/invert; out-of-subset -> UNSUPPORTED_EDIT_TECHNIQUE', () {
      final d = _withMask(_base());
      final spec = clipMaskSpec(d, _clipId(d))!;
      expect(spec.blobHash, _maskHash);
      expect(spec.invert, isFalse);
      final di = _withMask(_base(),
          effect: _maskEffect(_clipId(_base()), invert: true));
      expect(clipMaskSpec(di, _clipId(di))!.invert, isTrue);

      final cid = _clipId(_base());
      final bad = <String, Map<String, dynamic>>{
        'non-identity transform':
            _maskEffect(cid, transform: [1, 0, 0, 1, 3, 0]),
        'keyframes': _maskEffect(cid, keyframes: [
          {
            'id': 'k1',
            'param': 'invert',
            'localTime': {'n': '0', 'd': 1},
            'value': 1,
            'interpolation': 'hold',
            'easing': null,
          },
        ]),
        'extensions': _maskEffect(cid, extensions: {'x': 1}),
        'pluginVersion': _maskEffect(cid, pluginVersion: '2.0.0'),
        'extra param': _maskEffect(cid, extraParams: {'feather': 1}),
      };
      bad.forEach((name, eff) {
        final doc = _withMask(_base(), effect: eff);
        expect(() => clipMaskSpec(doc, _clipId(doc)),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: name);
        if (name == 'non-identity transform') {
          // PEC G36 (§3.8 #1 migration): non-identity invertible mask
          // transform is admitted by clipMaskTransformSpec; clipMaskSpec
          // above still refuses it.
          expect(() => admittedClipEffects(doc, _clip(doc)), returnsNormally,
              reason: name);
          final mask = (doc['effects'] as List)
              .cast<Map>()
              .singleWhere((e) => e['type'] == 'mask');
          expect(isSkippableClipMask(doc, _clip(doc), mask), isTrue,
              reason: name);
          return;
        }
        expect(() => admittedClipEffects(doc, _clip(doc)),
            _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: name);
      });

      final two = _withMask(_base());
      (two['effects'] as List).add(_maskEffect(cid, id: 'g26-mask-2'));
      (_clip(two)['effectIds'] as List).add('g26-mask-2');
      expect(() => clipMaskSpec(two, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'));
    });

    test('D3: non-identity crop/transform2d/colorBasic on same clip refused; opacity 0.5 allowed', () {
      final cid = _clipId(_base());
      for (final op in <EditOperation>[
        SetClipCrop(cid, {...identityCrop, 'left': 0.1}),
        SetClipTransform(cid, {...identityTransform2d, 'scaleX': 0.5}),
        SetClipColorBasic(cid, {...identityColorBasic, 'exposureStops': 1}),
      ]) {
        final p = _edit(ProjectDocument.fromJson(_base()), op);
        final d = _withMask(p.toJson());
        expect(() => clipMaskSpec(d, cid), _code('UNSUPPORTED_EDIT_TECHNIQUE'),
            reason: '${op.runtimeType}');
      }
      var p = ProjectDocument.fromJson(_base());
      p = _edit(p, SetClipCrop(cid, {...identityCrop}));
      p = _edit(p, SetClipTransform(cid, {...identityTransform2d}));
      p = _edit(p, SetClipColorBasic(cid, {...identityColorBasic}));
      p = _edit(p, SetClipOpacity(cid, .5));
      final d = _withMask(p.toJson());
      expect(clipMaskSpec(d, cid)!.blobHash, _maskHash);
      expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
          returnsNormally);
    });

    test('D4: missing blob -> REF_NOT_FOUND; blob role != mask -> RESOURCE_ROLE_MISMATCH', () {
      final miss = _withMask(_base(), addBlob: false);
      expect(() => clipMaskSpec(miss, _clipId(miss)), _code('REF_NOT_FOUND'));
      final orig = _withMask(_base(), role: 'original');
      expect(() => clipMaskSpec(orig, _clipId(orig)),
          _code('RESOURCE_ROLE_MISMATCH'));
    });

    test('D5: requireLocalEditingWritable & admittedClipEffects admit valid mask; visualEffectOrder stays 4', () {
      final d = _withMask(_base());
      expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
          returnsNormally);
      expect(admittedClipEffects(d, _clip(d)), isEmpty);
      expect(
          visualEffectOrder, ['crop', 'transform2d', 'colorBasic', 'opacity']);
      expect(visualEffectOrder.length, 4);
    });

    test('D6: coverage layer math', () {
      const w = 4, h = 1;
      final src = _ramp(w, h);
      final mask = Uint8List.fromList([255, 0, 128, 64]);
      final out = applyClipMaskToCoverageLayer(
        rgba: src,
        width: w,
        height: h,
        maskGray: mask,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );
      expect(out.sublist(0, 4), src.sublist(0, 4));
      expect(out.sublist(4, 8), [0, 0, 0, 0]);
      expect(out[8 + 3], (src[8 + 3] * 128 / 255).round());
      expect(out.sublist(8, 11), src.sublist(8, 11));
      expect(out[12 + 3], (src[12 + 3] * 64 / 255).round());
      final inv = applyClipMaskToCoverageLayer(
        rgba: src,
        width: w,
        height: h,
        maskGray: mask,
        maskWidth: w,
        maskHeight: h,
        invert: true,
      );
      expect(inv.sublist(0, 4), [0, 0, 0, 0]);
      expect(inv.sublist(4, 8), src.sublist(4, 8));
      expect(inv[8 + 3], (src[8 + 3] * (255 - 128) / 255).round());
    });

    test('D7: black composite math (linear light)', () {
      const w = 4, h = 1;
      final src = _ramp(w, h);
      for (var i = 0; i < w; i++) {
        src[i * 4 + 3] = 255;
      }
      final mask = Uint8List.fromList([255, 0, 128, 64]);
      final out = applyClipMaskToBlackComposite(
        rgba: src,
        width: w,
        height: h,
        maskGray: mask,
        maskWidth: w,
        maskHeight: h,
        invert: false,
      );
      expect(out.sublist(0, 4), src.sublist(0, 4));
      expect(out.sublist(4, 8), [0, 0, 0, 255]);
      for (final px in [2, 3]) {
        final m = mask[px] / 255;
        for (var ch = 0; ch < 3; ch++) {
          final expectV = encodeBt709(decodeBt709(src[px * 4 + ch]) * m);
          expect((out[px * 4 + ch] - expectV).abs(), lessThanOrEqualTo(1));
        }
        expect(out[px * 4 + 3], 255);
      }
      final inv = applyClipMaskToBlackComposite(
        rgba: src,
        width: w,
        height: h,
        maskGray: Uint8List.fromList([0, 255, 255, 255]),
        maskWidth: w,
        maskHeight: h,
        invert: true,
      );
      expect(inv.sublist(0, 4), src.sublist(0, 4));
      expect(inv.sublist(4, 8), [0, 0, 0, 255]);
    });

    test('D8: size/buffer mismatch fail-closed; unreferenced mask effect still UNSUPPORTED_EDIT_TECHNIQUE', () {
      final src = _ramp(4, 1);
      // PEC G53 migration: mask size != frame size now admitted (M1 bilinear clamp).
      final scaledOut = applyClipMaskToCoverageLayer(
        rgba: src,
        width: 4,
        height: 1,
        maskGray: Uint8List(8),
        maskWidth: 8,
        maskHeight: 1,
        invert: false,
      );
      expect(scaledOut, orderedEquals(Uint8List(16)));
      expect(
        () => applyClipMaskToBlackComposite(
          rgba: src,
          width: 4,
          height: 1,
          maskGray: Uint8List(3),
          maskWidth: 4,
          maskHeight: 1,
          invert: false,
        ),
        throwsA(isA<StudioException>()),
      );
      expect(
        () => applyClipMaskToBlackComposite(
          rgba: src.sublist(0, 12),
          width: 4,
          height: 1,
          maskGray: Uint8List(4),
          maskWidth: 4,
          maskHeight: 1,
          invert: false,
        ),
        throwsA(isA<StudioException>()),
      );
      // A clip-owned effect missing from the clip's effectIds is rejected by
      // project semantics (EFFECT_OWNER_MISMATCH) before local admission.
      final orphan = _withMask(_base(), attach: false);
      expect(() => ProjectDocument.fromJson(orphan),
          _code('EFFECT_OWNER_MISMATCH'));
      // Sequence-owned mask effect referenced by no clip: local admission
      // still refuses it with UNSUPPORTED_EDIT_TECHNIQUE (unchanged).
      final base = _base();
      final seqOwned = _maskEffect(
        (base['sequences'][0] as Map)['id'] as String,
      );
      (seqOwned['owner'] as Map)['kind'] = 'sequence';
      final unref = _withMask(base, attach: false, effect: seqOwned);
      expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(unref)),
          _code('UNSUPPORTED_EDIT_TECHNIQUE'));
      // Mask blob referenced by no clip mask effect: PROXY_RESOURCE_UNREFERENCED.
      final stray = _base();
      (stray['blobs'] as List).add({
        'hash': _maskHash,
        'bytes': '100',
        'mime': 'image/png',
        'packagePath': 'assets/g26-mask.png',
        'role': 'mask',
      });
      expect(() => requireLocalEditingWritable(ProjectDocument.fromJson(stray)),
          _code('PROXY_RESOURCE_UNREFERENCED'));
      final full = _ramp(4, 1);
      final same = applyClipMaskToCoverageLayer(
        rgba: full,
        width: 4,
        height: 1,
        maskGray: Uint8List.fromList([255, 255, 255, 255]),
        maskWidth: 4,
        maskHeight: 1,
        invert: false,
      );
      expect(_eq(same, full), isTrue);
    });
  });
}
