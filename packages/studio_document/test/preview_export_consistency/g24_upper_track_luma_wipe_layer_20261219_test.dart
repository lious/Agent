import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// PEC G24 document-layer tests (D1-D8):
/// - single-track copy filtering for studio.fx/lumaWipe & studio.craft.luma-wipe.v1;
/// - pure-Dart Web-safe upper-track lumaWipe transition layer with premultiplied
///   geometric coverage blending and per-pixel lumaWipeWeight on black-backed
///   incoming linear RGB (including coverage and right opacity).

Uint8List _solidRgba(int w, int h, int r, int g, int b, int a) {
  final buf = Uint8List(w * h * 4);
  for (var i = 0; i < buf.length; i += 4) {
    buf[i] = r;
    buf[i + 1] = g;
    buf[i + 2] = b;
    buf[i + 3] = a;
  }
  return buf;
}

/// Horizontal luma ramp with distinct channel values so weight varies per pixel.
Uint8List _rampRgba(
  int w,
  int h, {
  required int blueOffset,
  int Function(int x, int y)? alpha,
}) {
  final buf = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      final t = w <= 1 ? 0 : (x * 255 ~/ (w - 1));
      buf[i] = t;
      buf[i + 1] = ((t * 3 + y * 17) ~/ 4).clamp(0, 255);
      buf[i + 2] = (blueOffset + t ~/ 2).clamp(0, 255);
      buf[i + 3] = alpha == null ? 255 : alpha(x, y);
    }
  }
  return buf;
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

ProjectDocument _twoVideoTrackLumaFixture() {
  const hash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  const assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f1c3';
  const streamId = '$assetId:stream-0';
  const rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c220';
  const v1Id = '01950000-0000-7000-8000-000000000103';
  const v2Id = '01950000-0000-7000-8000-000000000104';
  const c0Id = '01950000-0000-7000-8000-000000000110';
  const c1Id = '01950000-0000-7000-8000-000000000111';
  const c2Id = '01950000-0000-7000-8000-000000000112';

  Map<String, dynamic> clip(String id, String trackId, int startSec, int durSec) => {
    'candidateId': null,
    'effectIds': <String>[],
    'enabled': true,
    'id': id,
    'linkGroupId': null,
    'lockedFields': <String>[],
    'name': 'input.mp4',
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': assetId,
      'kind': 'asset',
      'streamId': streamId,
      'version': '1',
    },
    'sourceRange': {
      'duration': Q.of(durSec).toJson(),
      'start': Q.of(startSec).toJson(),
    },
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {
      'duration': Q.of(durSec).toJson(),
      'start': Q.of(startSec).toJson(),
    },
    'trackId': trackId,
    'version': '1',
  };

  final doc = ProjectDocument.fromJson({
    'assets': [
      {
        'contentFingerprint': hash,
        'externalLocator': null,
        'id': assetId,
        'kind': 'video',
        'name': 'input.mp4',
        'originalBlobHash': hash,
        'proxyRefs': <dynamic>[],
        'rightsId': rightsId,
        'status': 'ready',
        'streams': [
          {
            'channelLayout': null,
            'channels': null,
            'codec': 'h264',
            'color': {
              'alpha': 'none',
              'bitDepth': 8,
              'matrix': 'bt709',
              'primaries': 'bt709',
              'range': 'limited',
              'transfer': 'bt709',
            },
            'duration': Q.of(3).toJson(),
            'height': 180,
            'id': streamId,
            'nominalFrameRate': {'d': 1, 'n': 30},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 320,
          },
        ],
        'version': '1',
      },
    ],
    'audioBuses': [
      {
        'effectIds': <String>[],
        'gainDb': 0,
        'id': 'bus-master',
        'inputBusIds': <String>[],
        'muted': false,
        'name': 'Master',
        'outputBusId': null,
        'pan': 0,
        'solo': false,
      },
    ],
    'blobs': [
      {
        'bytes': '91961',
        'hash': hash,
        'mime': 'application/octet-stream',
        'packagePath': 'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'role': 'original',
      },
    ],
    'briefs': <dynamic>[],
    'captions': <dynamic>[],
    'characters': <dynamic>[],
    'defaultFontRef': null,
    'effects': <dynamic>[],
    'extensions': <String, dynamic>{},
    'fontRefs': <dynamic>[],
    'generationRecords': <dynamic>[],
    'imageDocuments': <dynamic>[],
    'linkGroups': <dynamic>[],
    'markers': <dynamic>[],
    'minReaderVersion': '2.0.0',
    'modelRefs': <dynamic>[],
    'namespace': {'appId': 'test', 'tenantId': 'local', 'workspaceId': 'test'},
    'projectId': 'g24-filter-fixture',
    'requiredFeatures': <String>[],
    'retainedSources': <dynamic>[],
    'revision': '0',
    'rightsRecords': [
      {
        'allowedUses': <String>[],
        'assetIds': [assetId],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'unknown',
        'id': rightsId,
        'kind': 'license',
        'providerTermsRef': null,
        'statement': 'Test fixture.',
        'territories': <String>[],
        'verified': false,
      },
    ],
    'rootSequenceId': 'sequence-main',
    'scenes': <dynamic>[],
    'schemaVersion': '2.0.0',
    'scripts': <dynamic>[],
    'selectionGroups': <dynamic>[],
    'sequences': [
      {
        'backgroundRGBA': [0, 0, 0, 1],
        'canvas': {
          'height': 180,
          'pixelAspect': {'d': 1, 'n': '1'},
          'width': 320,
        },
        'duration': Q.of(2).toJson(),
        'frameRate': {'d': 1, 'n': 30},
        'id': 'sequence-main',
        'markerIds': <String>[],
        'masterBusId': 'bus-master',
        'name': 'Main',
        'outputColor': 'rec709',
        'sampleRate': 48000,
        'tracks': [
          {
            'busId': null,
            'id': v1Id,
            'items': [clip(c0Id, v1Id, 0, 2)],
            'kind': 'video',
            'locked': false,
            'muted': false,
            'name': 'Video 1',
            'order': 0,
            'sequenceId': 'sequence-main',
            'solo': false,
            'syncLock': true,
            'targeted': true,
          },
          {
            'busId': null,
            'id': v2Id,
            'items': [clip(c1Id, v2Id, 0, 1), clip(c2Id, v2Id, 1, 1)],
            'kind': 'video',
            'locked': false,
            'muted': false,
            'name': 'Video 2',
            'order': 1,
            'sequenceId': 'sequence-main',
            'solo': false,
            'syncLock': true,
            'targeted': false,
          },
        ],
        'version': '1',
        'workingColor': 'linear-rec709',
      },
    ],
    'shots': <dynamic>[],
    'title': 'G24 Filter Fixture',
    'transitions': <dynamic>[],
  });
  var serial = 1;
  return applyEdit(
    doc,
    SetLumaWipe(c1Id, c2Id, Q.of(1, 5), Q.of(1, 5), softness: 0.1, invert: false),
    newId: () => 'lw-${serial++}',
    nextVersion: (_) => '${++serial}',
  );
}

void main() {
  group('PEC G24 upper-track lumaWipe layer & filter fix (D1-D8)', () {
    test('D1: isLumaWipeTransitionPoint true iff secondary != null && lumaWipe != null; others false', () {
      final sec = TimelineVideoPoint('c2', 'a2', '1', Q.of(0));
      final half = Q(BigInt.one, BigInt.two);
      final lw = LumaWipeSample(progress: half, softness: 0.1, invert: false);
      final lumaPt = TimelineVideoPoint(
        'c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, lw,
      );
      final lumaNoSec = TimelineVideoPoint(
        'c1', 'a1', '1', Q.of(0), 65536, null, null, 0, null, lw,
      );
      final dissolvePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 32768);
      final pushPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null,
          PushTransitionSample(progress: half, direction: 'left'));
      final slidePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null,
          SlideTransitionSample(progress: half, direction: 'left'));
      final wipePt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null,
          WipeTransitionSample(progress: half, direction: 'left'));
      final dipPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null,
          DipToColorTransitionSample(progress: half, colorRgb: const [0, 0, 0]));
      final irisPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null,
          IrisWipeTransitionSample(progress: half, mode: 'open'));
      final clockPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null,
          ClockWipeTransitionSample(progress: half, direction: 'clockwise'));
      final zoomPt = TimelineVideoPoint('c1', 'a1', '1', Q.of(0), 65536, null, sec, 0, null, null, null, null, null, null, null, null,
          ZoomTransitionSample(progress: half, mode: 'zoomIn'));
      final plain = TimelineVideoPoint('c1', 'a1', '1', Q.of(0));

      expect(isLumaWipeTransitionPoint(lumaPt), isTrue);
      expect(isLumaWipeTransitionPoint(lumaNoSec), isFalse);
      for (final p in [dissolvePt, pushPt, slidePt, wipePt, dipPt, irisPt, clockPt, zoomPt, plain]) {
        expect(isLumaWipeTransitionPoint(p), isFalse);
      }
      expect(isCrossDissolvePoint(lumaPt), isFalse);
      expect(isClockWipeTransitionPoint(lumaPt), isFalse);
    });

    test('D2: projectJsonWithSingleVideoTrack filters other track lumaWipe & requiredFeature while preserving kept track lumaWipe', () {
      final doc = _twoVideoTrackLumaFixture();
      final json = doc.toJson();
      final tracks = videoTracksSortedByOrder(json);
      expect(tracks, hasLength(2));
      final v1 = tracks[0];
      final v2 = tracks[1];

      final copyV1 = projectJsonWithSingleVideoTrack(
        projectJson: json,
        videoTrack: v1,
      );
      expect(lumaWipeEffects(copyV1), isEmpty);
      expect(copyV1['requiredFeatures'], isNot(contains(lumaWipeRequiredFeature)));
      expect(() => ProjectDocument.fromJson(copyV1), returnsNormally);

      final copyV2 = projectJsonWithSingleVideoTrack(
        projectJson: json,
        videoTrack: v2,
      );
      expect(lumaWipeEffects(copyV2), hasLength(1));
      expect(copyV2['requiredFeatures'], contains(lumaWipeRequiredFeature));
      expect(() => ProjectDocument.fromJson(copyV2), returnsNormally);
    });

    test('D3: endpoints p=0 byte-exact left; p=1 oR=1 byte-exact right; p=1 oR=0.5 halves right coverage and clears RGB when C==0', () {
      const w = 12, h = 8;
      final left = _rampRgba(w, h, blueOffset: 20, alpha: (x, y) => x < 6 ? 200 : 0);
      final right = _rampRgba(w, h, blueOffset: 100, alpha: (x, y) => y < 4 ? 255 : (x == 0 ? 1 : 0));

      final at0 = composeLumaWipeCoverageLayer(
        width: w,
        height: h,
        left: left,
        right: right,
        progress: 0.0,
        softness: 0.1,
        invert: false,
        rightOpacityQ16: 32768,
      );
      expect(_bytesEqual(at0, left), isTrue);

      final at1Full = composeLumaWipeCoverageLayer(
        width: w,
        height: h,
        left: left,
        right: right,
        progress: 1.0,
        softness: 0.1,
        invert: false,
        rightOpacityQ16: 65536,
      );
      expect(_bytesEqual(at1Full, right), isTrue);

      final at1Half = composeLumaWipeCoverageLayer(
        width: w,
        height: h,
        left: left,
        right: right,
        progress: 1.0,
        softness: 0.1,
        invert: false,
        rightOpacityQ16: 32768,
      );
      for (var i = 0; i < right.length; i += 4) {
        final expectedC = (right[i + 3] * 0.5).round().clamp(0, 255);
        expect(at1Half[i + 3], expectedC);
        if (expectedC == 0) {
          expect([at1Half[i], at1Half[i + 1], at1Half[i + 2]], [0, 0, 0]);
        } else {
          expect([at1Half[i], at1Half[i + 1], at1Half[i + 2]], [right[i], right[i + 1], right[i + 2]]);
        }
      }
    });

    test('D4: full-frame C=255 opacity=1 matches (1-w)*L + w*R in linear light (<=1 8-bit error)', () {
      const w = 16, h = 8;
      final left = _rampRgba(w, h, blueOffset: 10);
      final right = _rampRgba(w, h, blueOffset: 90);
      for (final softness in [0.001, 0.1, 0.5]) {
        for (final invert in [false, true]) {
          for (final p in [0.25, 0.5, 0.75]) {
            final out = composeLumaWipeCoverageLayer(
              width: w,
              height: h,
              left: left,
              right: right,
              progress: p,
              softness: softness,
              invert: invert,
              rightOpacityQ16: 65536,
            );
            for (var i = 0; i < out.length; i += 4) {
              expect(out[i + 3], 255);
              final rLin = decodeBt709(right[i]);
              final gLin = decodeBt709(right[i + 1]);
              final bLin = decodeBt709(right[i + 2]);
              final weight = lumaWipeWeight(
                p: p,
                red: rLin,
                green: gLin,
                blue: bLin,
                softness: softness,
                invert: invert,
              );
              for (var ch = 0; ch < 3; ch++) {
                final lLin = decodeBt709(left[i + ch]);
                final rCh = decodeBt709(right[i + ch]);
                final expected = encodeBt709((1.0 - weight) * lLin + weight * rCh);
                expect((out[i + ch] - expected).abs(), lessThanOrEqualTo(1),
                    reason: 'softness=$softness invert=$invert p=$p px=${i ~/ 4} ch=$ch');
              }
            }
          }
        }
      }
    });

    test('D5: lumaWipeSampleProgressAsDouble matches Q ratio; invert flips m -> 1-m', () {
      final sample = LumaWipeSample(
        progress: Q(BigInt.from(3), BigInt.from(8)),
        softness: 0.1,
        invert: false,
      );
      expect(lumaWipeSampleProgressAsDouble(sample), closeTo(0.375, 1e-12));

      const w = 8, h = 4;
      final left = _solidRgba(w, h, 0, 0, 0, 255);
      final right = _solidRgba(w, h, 255, 255, 255, 255);
      final darkRight = _solidRgba(w, h, 30, 30, 30, 255);
      final outBrightNormal = composeLumaWipeCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.3, softness: 0.1, invert: false, rightOpacityQ16: 65536,
      );
      final outBrightInvert = composeLumaWipeCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.3, softness: 0.1, invert: true, rightOpacityQ16: 65536,
      );
      final outDarkInvert = composeLumaWipeCoverageLayer(
        width: w, height: h, left: left, right: darkRight,
        progress: 0.3, softness: 0.1, invert: true, rightOpacityQ16: 65536,
      );
      expect(outBrightNormal[0], 255);
      expect(outBrightInvert[0], 0);
      expect(outDarkInvert[0], 30);
    });

    test('D6: PiP coverage: uncovered clears RGB; oR=0.5 halves right C; uncovered incoming has luma 0 (invert -> 1)', () {
      const w = 4, h = 1;
      final left = Uint8List.fromList([
        200, 100, 50, 0,
        200, 50, 50, 255,
        0, 0, 0, 0,
        220, 20, 20, 255,
      ]);
      final right = Uint8List.fromList([
        0, 0, 0, 255,
        255, 255, 255, 0,
        255, 255, 255, 255,
        255, 255, 255, 0,
      ]);

      final outNormal = composeLumaWipeCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.2, softness: 0.05, invert: false, rightOpacityQ16: 65536,
      );
      expect(outNormal.sublist(0, 4), [0, 0, 0, 0]);
      expect(outNormal.sublist(12, 16), [220, 20, 20, 255]);

      final outInvert = composeLumaWipeCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.2, softness: 0.05, invert: true, rightOpacityQ16: 65536,
      );
      expect(outInvert.sublist(4, 8), [0, 0, 0, 0]);

      final outHalfRight = composeLumaWipeCoverageLayer(
        width: w, height: h, left: left, right: right,
        progress: 0.9, softness: 0.05, invert: false, rightOpacityQ16: 32768,
      );
      expect(outHalfRight[11], 128);
      expect(outHalfRight[8], 255);
    });

    test('D7: upperTrackLumaWipeAdmitted & admitMultiTrackLayerTransition; G17-G23 unchanged', () {
      final tracks = [
        {'id': 'v0', 'order': 0},
        {'id': 'v1', 'order': 1},
      ];
      expect(
        upperTrackLumaWipeAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          isLumaWipeTransition: true,
        ),
        isTrue,
      );
      expect(
        upperTrackLumaWipeAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v0',
          isLumaWipeTransition: true,
        ),
        isFalse,
      );
      expect(
        upperTrackLumaWipeAdmitted(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          isLumaWipeTransition: false,
        ),
        isFalse,
      );
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          hasTransition: true,
          isLumaWipeTransition: true,
        ),
        returnsNormally,
      );
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          hasTransition: true,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S5_MULTITRACK_UPPER_TRANSITION_UNSUPPORTED',
          ),
        ),
      );
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          hasTransition: true,
          isClockWipeTransition: true,
        ),
        returnsNormally,
      );
      expect(
        () => admitMultiTrackLayerTransition(
          visibleVideoTracks: tracks,
          trackId: 'v1',
          hasTransition: true,
          isIrisWipeTransition: true,
        ),
        returnsNormally,
      );
    });

    test('D8: fail-closed on invalid size, buffer length, progress, softness', () {
      final ok = Uint8List(4 * 4 * 4);
      final badLen = Uint8List(12);
      Matcher code(String c) =>
          throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

      expect(
        () => composeLumaWipeCoverageLayer(
          width: 0, height: 4, left: ok, right: ok,
          progress: 0.5, softness: 0.1, invert: false, rightOpacityQ16: 65536,
        ),
        code('FRAME_SIZE_LIMIT'),
      );
      expect(
        () => composeLumaWipeCoverageLayer(
          width: 4, height: -1, left: ok, right: ok,
          progress: 0.5, softness: 0.1, invert: false, rightOpacityQ16: 65536,
        ),
        code('FRAME_SIZE_LIMIT'),
      );
      expect(
        () => composeLumaWipeCoverageLayer(
          width: 4, height: 4, left: badLen, right: ok,
          progress: 0.5, softness: 0.1, invert: false, rightOpacityQ16: 65536,
        ),
        code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
      expect(
        () => composeLumaWipeCoverageLayer(
          width: 4, height: 4, left: ok, right: badLen,
          progress: 0.5, softness: 0.1, invert: false, rightOpacityQ16: 65536,
        ),
        code('S5_TRACK_STACK_SIZE_MISMATCH'),
      );
      for (final badP in [-0.01, 1.01, double.nan, double.infinity]) {
        expect(
          () => composeLumaWipeCoverageLayer(
            width: 4, height: 4, left: ok, right: ok,
            progress: badP, softness: 0.1, invert: false, rightOpacityQ16: 65536,
          ),
          code('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
      }
      for (final badS in [0.0, 0.0009, 0.501, -0.1, double.nan, double.infinity]) {
        expect(
          () => composeLumaWipeCoverageLayer(
            width: 4, height: 4, left: ok, right: ok,
            progress: 0.5, softness: badS, invert: false, rightOpacityQ16: 65536,
          ),
          code('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
      }
    });
  });
}
