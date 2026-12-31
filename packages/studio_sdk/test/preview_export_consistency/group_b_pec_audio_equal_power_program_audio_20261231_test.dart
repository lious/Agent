import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:test/test.dart';

Map<String, dynamic> _clone(Object? v) =>
    jsonDecode(jsonEncode(v)) as Map<String, dynamic>;

/// Video V1 [0,2) plus audio A1 a0 [0,1) / a1 [1,2) with one audioEqualPower.
Map<String, dynamic> doc({bool withTransition = true, bool reverse = false}) {
  final d = _clone(
    jsonDecode(File('fixtures/project/local-video.json').readAsStringSync()),
  );
  final asset = (d['assets'] as List)[0] as Map<String, dynamic>;
  for (final st in asset['streams'] as List) {
    (st as Map)['duration'] = Q.of(60).toJson();
  }
  final audioAsset = _clone(asset)..['id'] = 'asset-audio-1';
  final aStream = _clone((asset["streams"] as List)[0]);
  aStream
    ..['id'] = 'stream-audio-1'
    ..['type'] = 'audio'
    ..['duration'] = Q.of(60).toJson();
  // Keep the cloned stream list but make it audio-only.
  audioAsset['streams'] = [aStream];
  audioAsset['kind'] = 'audio';
  (d['assets'] as List).add(audioAsset);
  for (final r in d['rightsRecords'] as List? ?? const []) {
    if (r is Map && (r['assetIds'] as List).contains(asset['id'])) {
      (r['assetIds'] as List).add('asset-audio-1');
    }
  }
  final s = d['sequences'][0] as Map<String, dynamic>;
  final v = (s['tracks'] as List)[0] as Map<String, dynamic>;
  v['id'] = 'V1';
  final template = _clone((v['items'] as List)[0]);
  v['items'] = [
    {
      ..._clone(template),
      'id': 'v0',
      'trackId': 'V1',
      'timelineRange': {
        'start': Q.of(0).toJson(),
        'duration': Q.of(2).toJson(),
      },
      'sourceRange': {'start': Q.of(0).toJson(), 'duration': Q.of(2).toJson()},
    },
  ];
  Map<String, dynamic> aclip(String id, int start) => {
    ..._clone(template),
    'id': id,
    'trackId': 'A1',
    'source': {
      'kind': 'asset',
      'id': 'asset-audio-1',
      'version': audioAsset['version'],
      'streamId': 'stream-audio-1',
    },
    'timelineRange': {
      'start': Q.of(start).toJson(),
      'duration': Q.of(1).toJson(),
    },
    'sourceRange': {
      'start': Q.of(start + 2).toJson(),
      'duration': Q.of(1).toJson(),
    },
  };
  (s['tracks'] as List).add({
    'id': 'A1',
    'sequenceId': s['id'],
    'name': 'A1',
    'kind': 'audio',
    'order': 1,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'targeted': true,
    'busId': s['masterBusId'] ?? 'bus-master',
    'items': [aclip('a0', 0), aclip('a1', 1)],
  });
  s['duration'] = Q.of(2).toJson();
  d['transitions'] = [
    if (withTransition)
      {
        'id': 'axf-1',
        'version': '1',
        'sequenceId': s['id'],
        'trackId': 'A1',
        'leftClipId': 'a0',
        'rightClipId': 'a1',
        'cut': Q.of(1).toJson(),
        'before': Q.of(1, 5).toJson(),
        'after': Q.of(1, 5).toJson(),
        'kind': 'audioEqualPower',
        'curve': 'linear',
        'missingHandlePolicy': 'reject',
        'enabled': true,
      },
  ];
  if (reverse) {
    d['_clipRetimeByClipId'] = {
      'a0': {'pecReverse': true},
    };
  }
  return d;
}

int _si(Q t) => sampleIndex(t, 48000, Rounding.tiesToEven).toInt();

/// Product-shell evaluator segment planning (pure part, no native probe).
List<Map<String, dynamic>> evaluatorSegments(Map<String, dynamic> d) {
  final planned = planProductShellProgramAudioRetime(
    projectDocument: d,
    includeEmbeddedAudioInProgramAudio: false,
  );
  final segments = <Map<String, dynamic>>[];
  for (final item in planned) {
    final c = item.contribution;
    final start = _si(c.rootStart);
    final end = _si(c.rootStart + c.rootDuration);
    segments.add({
      'path': '/fake/${c.leafAssetId}',
      'streamIndex': 0,
      'destStart': start,
      'sampleCount': end - start,
      'decodeSampleCount': _si(c.leafSourceDuration),
      'startSample': _si(c.leafSourceStart),
      'trackId': c.rootTrackId,
      'busId': c.busId,
      'pecAudioRetime': ?item.pecAudioRetime,
    });
  }
  final seq = (d['sequences'] as List).first as Map;
  applyAudioEqualPowerToProgramAudioSegments(
    document: d,
    contributions: [for (final item in planned) item.contribution],
    segments: segments,
    pecAudioRetimeByIndex: [for (final item in planned) item.pecAudioRetime],
    programSampleCount: audioEqualPowerProgramSampleCount(seq['duration']),
  );
  return segments;
}

/// SDK playTimeline / exportVideo segment planning (pure part; SDK paths do
/// not carry clip retime).
List<Map<String, dynamic>> sdkSegments(Map<String, dynamic> d) {
  final contributions = resolveNestedProgramAudioContributions(
    d,
    includeEmbeddedAudioInProgramAudio: false,
    allowGainAutomation: true,
  );
  final segments = <Map<String, dynamic>>[];
  for (final c in contributions) {
    final start = _si(c.rootStart);
    final end = _si(c.rootStart + c.rootDuration);
    segments.add({
      'path': '/fake/${c.leafAssetId}',
      'streamIndex': 0,
      'destStart': start,
      'sampleCount': end - start,
      'decodeSampleCount': _si(c.leafSourceDuration),
      'startSample': _si(c.leafSourceStart),
      'trackId': c.rootTrackId,
      'busId': c.busId,
    });
  }
  final seq = (d['sequences'] as List).first as Map;
  applyAudioEqualPowerToProgramAudioSegments(
    document: d,
    contributions: contributions,
    segments: segments,
    programSampleCount: audioEqualPowerProgramSampleCount(seq['duration']),
  );
  return segments;
}

void main() {
  test('fixture is a valid admitted document', () {
    final p = ProjectDocument.fromJson(doc());
    requireLocalEditingWritable(p);
  });

  test('T6 evaluator and SDK segment planning agree field by field', () {
    final d = doc();
    final a = evaluatorSegments(d);
    final b = sdkSegments(d);
    expect(a.length, b.length);
    expect(a.length, 2);
    for (var i = 0; i < a.length; i++) {
      final x = _clone(a[i])..remove('path');
      final y = _clone(b[i])..remove('path');
      expect(x, equals(y));
      expect(x.containsKey('pecAudioEqualPower'), isTrue);
    }
    expect(a[0]['sampleCount'], _si(Q.of(6, 5)));
    expect(a[1]['destStart'], _si(Q.of(4, 5)));
  });

  test('T6 same PCM function yields sample-identical crossfaded legs', () {
    final d = doc();
    final a = evaluatorSegments(d);
    final b = sdkSegments(d);
    for (var i = 0; i < a.length; i++) {
      final n = a[i]['sampleCount'] as int;
      final src = Float32List(n * 2);
      for (var k = 0; k < n * 2; k++) {
        src[k] = math.sin(k * 0.01) * (i == 0 ? 0.5 : 0.4);
      }
      final pa = applyAudioEqualPowerCrossfadeStereoPcm(
        src,
        destStart: a[i]['destStart'] as int,
        destFrames: n,
        plan: a[i]['pecAudioEqualPower'],
      );
      final pb = applyAudioEqualPowerCrossfadeStereoPcm(
        src,
        destStart: b[i]['destStart'] as int,
        destFrames: b[i]['sampleCount'] as int,
        plan: b[i]['pecAudioEqualPower'],
      );
      expect(pa, orderedEquals(pb));
      // Crossfade actually changed the overlap region.
      expect(pa, isNot(orderedEquals(src)));
    }
  });

  test('T6 documents without audioEqualPower keep segments unchanged', () {
    final d = doc(withTransition: false);
    final a = evaluatorSegments(d);
    for (final s in a) {
      expect(s.containsKey('pecAudioEqualPower'), isFalse);
      expect(s['sampleCount'], 48000);
    }
    expect(sdkSegments(d).map((s) => s['destStart']), [0, 48000]);
  });

  test(
    'T6 reverse on the evaluator path shifts startSample by the tail extension',
    () {
      final d = doc(reverse: true);
      final a = evaluatorSegments(d);
      final left = a.singleWhere(
        (s) => s['trackId'] == 'A1' && s['destStart'] == 0,
      );
      // ignore: avoid_print
      print('RETIME=${left['pecAudioRetime']} start=${left['startSample']}');
      expect(left['pecAudioRetime'], 'reverse');
      expect(left['startSample'], _si(Q.of(2)) - (_si(Q.of(6, 5)) - 48000));
    },
  );

  test('T2 SDK source skips audioEqualPower in adoptPreservedResources and only requires linearDissolveV1 for dissolve', () {
    final src = File('packages/studio_sdk/lib/studio_sdk.dart')
        .readAsStringSync();
    expect(
      src.contains(
        "if (t['enabled'] != true || t['kind'] != 'dissolve') continue;",
      ),
      isTrue,
    );
    expect(src.contains("(t) => t['kind'] == 'dissolve',"), isTrue);
    // Behavioural adoptPreservedResources / capability checks need
    // libstudio_media.so, which is not available on this machine.
  });
}
