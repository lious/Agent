import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0603 — cover planned document APIs (luma wipe / proxy / opacity helpers).
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('L0603 lumaWipeBackendEnabled cpu true', () {
    expect(lumaWipeBackendEnabled('cpu'), isTrue);
  });

  test('L0603 lumaWipeBackendEnabled gpu false', () {
    expect(lumaWipeBackendEnabled('gpu'), isFalse);
  });

  test('L0603 lumaWipeBackendEnabled web false', () {
    expect(lumaWipeBackendEnabled('web'), isFalse);
  });

  test('L0603 isLumaWipeEffect true/false', () {
    expect(isLumaWipeEffect({'type': lumaWipeEffectType}), isTrue);
    expect(isLumaWipeEffect({'type': 'opacity'}), isFalse);
  });

  test('L0603 hasLumaWipeEffects empty project map', () {
    expect(hasLumaWipeEffects({'effects': <Map>[]}), isFalse);
    expect(
      hasLumaWipeEffects({
        'effects': [
          {'type': lumaWipeEffectType},
        ],
      }),
      isTrue,
    );
  });

  test('L0603 lumaWipeEffects filters', () {
    final list = lumaWipeEffects({
      'effects': [
        {'type': 'opacity'},
        {'type': lumaWipeEffectType, 'id': 'lw1'},
      ],
    });
    expect(list, hasLength(1));
    expect(list.single['id'], 'lw1');
  });

  test('L0603 lumaSmoothstep endpoints', () {
    expect(lumaSmoothstep(0, 1, -1), 0);
    expect(lumaSmoothstep(0, 1, 2), 1);
    expect(lumaSmoothstep(0, 1, 0.5), closeTo(0.5, 0.01));
  });

  test('L0603 lumaSmoothstep equal edges', () {
    expect(lumaSmoothstep(1, 1, 0.5), 0);
    expect(lumaSmoothstep(1, 1, 1.5), 1);
  });

  test('L0603 lumaWipeProgress endpoints', () {
    final cut = Q.of(10);
    final before = Q.of(2);
    final after = Q.of(2);
    expect(lumaWipeProgress(Q.of(0), cut, before, after), Q.of(0));
    expect(lumaWipeProgress(Q.of(100), cut, before, after), Q.of(1));
  });

  test('L0603 lumaWipeProgress mid', () {
    final p = lumaWipeProgress(Q.of(10), Q.of(10), Q.of(2), Q.of(2));
    expect(p > Q.of(0) && p < Q.of(1), isTrue);
  });

  test('L0603 lumaWipeWeight endpoints', () {
    expect(
      lumaWipeWeight(
        p: 0,
        red: 0.5,
        green: 0.5,
        blue: 0.5,
        softness: 0.1,
        invert: false,
      ),
      0,
    );
    expect(
      lumaWipeWeight(
        p: 1,
        red: 0.5,
        green: 0.5,
        blue: 0.5,
        softness: 0.1,
        invert: false,
      ),
      1,
    );
  });

  test('L0603 lumaWipeWeight invert mid', () {
    final w = lumaWipeWeight(
      p: 0.5,
      red: 1,
      green: 1,
      blue: 1,
      softness: 0.1,
      invert: true,
    );
    expect(w, inInclusiveRange(0.0, 1.0));
  });

  test('L0603 EXC.PROXY_METADATA_INVALID validatePreviewProxyMetadata', () {
    expect(
      () => validatePreviewProxyMetadata(
        {
          'version': '1',
          'streams': [
            {
              'type': 'video',
              'nominalFrameRate': {'n': 30, 'd': 1},
              'variableFrameRate': false,
            },
          ],
        },
        {
          'pipelineHash': 'bad',
          'colorPolicy': 'bad',
          'sourceVersion': '1',
          'frameRate': {'n': 30, 'd': 1},
          'blobHash': 'sha256:${'a' * 64}',
          'ptsMapBlobHash': 'sha256:${'b' * 64}',
          'width': 64,
          'height': 64,
        },
        {},
      ),
      code('PROXY_METADATA_INVALID'),
    );
  });

  test('L0603 EXC.PROXY_MAP_INVALID validatePreviewPtsMap', () {
    expect(
      () => validatePreviewPtsMap(
        {'protocol': 'wrong'},
        {
          'originalBlobHash': 'sha256:${'a' * 64}',
          'streams': [
            {'type': 'video'},
          ],
        },
        {'blobHash': 'sha256:${'b' * 64}'},
      ),
      code('PROXY_MAP_INVALID'),
    );
  });

  test('L0603 opacityValueAt empty keyframes uses parameter', () {
    final v = opacityValueAt({
      'parameters': {'value': 0.75},
      'keyframes': <Map>[],
    }, Q.of(0));
    expect(v, 0.75);
  });

  test('L0603 opacityValueAt hold before first key', () {
    final v = opacityValueAt({
      'parameters': {'value': 1.0},
      'keyframes': [
        {
          'localTime': Q.of(5).toJson(),
          'value': 0.2,
          'param': 'value',
          'interpolation': 'hold',
        },
      ],
    }, Q.of(0));
    expect(v, 0.2);
  });

  test('L0603 previewProxyPipelineHash stable', () {
    expect(previewProxyPipelineHash, startsWith('sha256:'));
  });

  test('L0603 previewProxyColorPolicy constant', () {
    expect(previewProxyColorPolicy, 'rec709-sdr-preview-v1');
  });

  test('L0603 lumaWipeEffectType constant', () {
    expect(lumaWipeEffectType, 'studio.fx/lumaWipe');
  });

  test('L0603 lumaWipeRequiredFeature constant', () {
    expect(lumaWipeRequiredFeature, contains('luma-wipe'));
  });
}
