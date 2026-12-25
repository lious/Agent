// U8d Task 1: read-only structural sequence comparison & metadata views (Web-safe).
import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/src/document_internal.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

File _fixture(String name) {
  for (final p in ['fixtures/project/$name', '../../fixtures/project/$name']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('missing fixture $name');
}

File _lib(String rel) {
  for (final p in ['packages/studio_document/lib/$rel', 'lib/$rel']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('missing lib/$rel');
}

Map<String, dynamic> _raw() {
  final raw = jsonDecode(_fixture('local-video.json').readAsStringSync()) as Map<String, dynamic>;
  raw['namespace'] = Namespace('u8d-doc', 'local', 'fixture').toJson();
  raw['projectId'] = 'proj-u8d-doc';
  raw['revision'] = '0';
  return raw;
}

ProjectDocument _doc(void Function(Map<String, dynamic> raw)? mutate) {
  final raw = _raw();
  mutate?.call(raw);
  return ProjectDocument.fromJson(raw);
}

bool _hashSameSequences(ProjectDocument a, ProjectDocument b) =>
    contentHash(a.toJson()['sequences']) == contentHash(b.toJson()['sequences']);

void _expectAgrees(ProjectDocument a, ProjectDocument b, {bool? expected}) {
  final reference = _hashSameSequences(a, b);
  if (expected != null) expect(reference, expected);
  expect(a.hasSameSequencesAs(b), reference);
  expect(b.hasSameSequencesAs(a), reference);
}

void main() {
  group('U8d Task 1: hasSameSequencesAs agrees with contentHash(sequences)', () {
    test('T1: revision / title / top-level effects changes keep sequences equal', () {
      final base = _doc(null);
      _expectAgrees(base, base.withTitle(base.title, BigInt.from(7)), expected: true);
      _expectAgrees(base, base.withTitle('Renamed 标题', base.revision), expected: true);
      final clipId = base.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final withEffect = _doc((raw) {
        raw['sequences'][0]['tracks'][0]['items'][0]['effectIds'] = ['gain-u8d'];
        raw['effects'] = [
          {
            'id': 'gain-u8d',
            'version': '1',
            'owner': {'kind': 'clip', 'id': clipId},
            'type': 'gain',
            'pluginVersion': '1.0.0',
            'enabled': true,
            'parameters': {'gainDb': -3.0},
            'keyframes': <dynamic>[],
            'extensions': <String, dynamic>{},
          },
        ];
      });
      // Only compare if the effect document validates; otherwise fall back to title/revision.
      _expectAgrees(withEffect, withEffect.withTitle('x', BigInt.from(3)), expected: true);
      // Changing only the top-level gain keyframe value leaves sequences equal.
      final withKeyframe = _doc((raw) {
        raw['sequences'][0]['tracks'][0]['items'][0]['effectIds'] = ['gain-u8d'];
        raw['effects'] = [
          {
            ...(withEffect.toJson()['effects'] as List).single as Map<String, dynamic>,
            'parameters': {'gainDb': 0},
          },
        ];
      });
      _expectAgrees(withEffect, withKeyframe, expected: true);
    });

    test('T2: clip duration, track order/mute/lock, add/remove clips differ and agree', () {
      final base = _doc(null);
      final trimmed = _doc((raw) {
        raw['sequences'][0]['tracks'][0]['items'][0]['timelineRange']['duration'] = Q.of(2).toJson();
        raw['sequences'][0]['tracks'][0]['items'][0]['sourceRange']['duration'] = Q.of(2).toJson();
        raw['sequences'][0]['duration'] = Q.of(2).toJson();
      });
      _expectAgrees(base, trimmed, expected: false);
      final muted = _doc((raw) {
        raw['sequences'][0]['tracks'][0]['muted'] = true;
      });
      _expectAgrees(base, muted, expected: false);
      final locked = _doc((raw) {
        raw['sequences'][0]['tracks'][0]['locked'] = true;
      });
      _expectAgrees(base, locked, expected: false);
      final removed = _doc((raw) {
        raw['sequences'][0]['tracks'][0]['items'] = <dynamic>[];
        raw['sequences'][0]['duration'] = Q.of(0).toJson();
      });
      _expectAgrees(base, removed, expected: false);
      final renamedClip = _doc((raw) {
        raw['sequences'][0]['tracks'][0]['items'][0]['name'] = 'renamed.mp4';
      });
      _expectAgrees(base, renamedClip, expected: false);
      final reordered = _doc((raw) {
        final tracks = raw['sequences'][0]['tracks'] as List;
        if (tracks.length > 1) {
          final first = tracks.removeAt(0);
          tracks.add(first);
        }
      });
      _expectAgrees(base, reordered);
    });

    test('T3: rootSequenceId and rootSequenceDuration match toJson()', () {
      for (final d in [_doc(null), _doc((raw) => raw['revision'] = '5')]) {
        final json = d.toJson();
        expect(d.rootSequenceId, json['rootSequenceId']);
        expect(d.rootSequenceDuration, Q.fromJson(json['sequences'][0]['duration'] as Map<String, dynamic>));
      }
      final trimmed = _doc((raw) {
        raw['title'] = 'duration view';
      });
      expect(trimmed.rootSequenceDuration, Q.fromJson(trimmed.toJson()['sequences'][0]['duration'] as Map<String, dynamic>));
    });

    test('T4: int/double boundary follows canonicalJson (RFC 8785) normalization', () {
      // canonicalJson writes numbers via ECMAScript: 0, 0.0 and -0.0 all -> "0".
      expect(jsonValuesDeepEqual(0, 0.0), contentHash([0]) == contentHash([0.0]));
      expect(jsonValuesDeepEqual(0.0, -0.0), contentHash([0.0]) == contentHash([-0.0]));
      expect(jsonValuesDeepEqual(-0.0, 0), contentHash([-0.0]) == contentHash([0]));
      expect(jsonValuesDeepEqual(1, 1.0), contentHash([1]) == contentHash([1.0]));
      expect(jsonValuesDeepEqual(-6, -6.0), contentHash([-6]) == contentHash([-6.0]));
      expect(jsonValuesDeepEqual(1, 1.5), isFalse);
      expect(jsonValuesDeepEqual(0, 1), isFalse);
      // Audio gain keyframes held in a sequences-shaped subtree.
      Map<String, dynamic> gainSeq(num v) => {
        'sequences': [
          {
            'id': 'sequence-main',
            'tracks': [
              {
                'kind': 'audio',
                'items': [
                  {
                    'effectIds': ['gain-1'],
                    'gainKeyframes': [
                      {'localTime': {'n': '0', 'd': 1}, 'value': v, 'param': 'gainDb'},
                    ],
                  },
                ],
              },
            ],
          },
        ],
      };
      for (final pair in [(0, 0.0), (0.0, -0.0), (-6, -6.0), (0, -3.0), (-6, -6.5)]) {
        final a = gainSeq(pair.$1), b = gainSeq(pair.$2);
        expect(
          jsonValuesDeepEqual(a['sequences'], b['sequences']),
          contentHash(a['sequences']) == contentHash(b['sequences']),
          reason: 'gain keyframe ${pair.$1} vs ${pair.$2}',
        );
      }
      // Map key order is irrelevant, exactly like canonical JSON.
      expect(jsonValuesDeepEqual({'a': 1, 'b': [1, {'c': 0}]}, {'b': [1.0, {'c': 0.0}], 'a': 1}), isTrue);
      expect(jsonValuesDeepEqual([1, 2], [2, 1]), isFalse);
      expect(jsonValuesDeepEqual({'a': 1}, {'a': 1, 'b': 2}), isFalse);
      expect(jsonValuesDeepEqual('1', 1), isFalse);
      expect(jsonValuesDeepEqual(null, false), isFalse);
      expect(jsonValuesDeepEqual(true, true), isTrue);
    });

    test('T5: studio_document stays 100% pure Dart Web-safe', () {
      for (final rel in ['studio_document.dart', 'src/document_internal.dart']) {
        final src = _lib(rel).readAsStringSync();
        for (final bad in ["dart:io", "dart:ffi", "dart:isolate", "dart:html"]) {
          expect(src.contains(bad), isFalse, reason: '$rel imports $bad');
        }
      }
    });
  });
}
