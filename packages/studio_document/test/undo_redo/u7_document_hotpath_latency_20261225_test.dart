import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

String _repoRoot() {
  for (final candidate in const ['.', '../..']) {
    if (File('$candidate/packages/studio_document/lib/studio_document.dart')
        .existsSync()) {
      return candidate;
    }
  }
  throw StateError('Unable to resolve repo root');
}

ProjectDocument _localVideoFixture() {
  final root = _repoRoot();
  final raw = File('$root/fixtures/project/local-video.json').readAsStringSync();
  return ProjectDocument.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

ProjectDocument _localVideoWithAudioFixture() {
  final base = _localVideoFixture();
  final d = base.toJson();
  final seq = (d['sequences'] as List).first as Map<String, dynamic>;
  final vt = (seq['tracks'] as List).first as Map<String, dynamic>;
  final videoClip = (vt['items'] as List).first as Map<String, dynamic>;
  final st = Map<String, dynamic>.from(d['assets'][0]['streams'][0] as Map)
    ..addAll({
      'id': 'u7-audio-stream',
      'type': 'audio',
      'codec': 'aac',
      'profile': 'LC',
      'width': null,
      'height': null,
      'pixelFormat': null,
      'color': null,
      'nominalFrameRate': null,
      'sampleRate': 48000,
      'channels': 2,
      'channelLayout': 'stereo',
      'timeBase': Q.of(1, 48000).toJson(),
    });
  (d['assets'][0]['streams'] as List).add(st);
  const audioTrackId = 'u7-audio-track-1';
  const audioClipId = 'u7-audio-clip-1';
  final audioClip = jsonDecode(jsonEncode(videoClip)) as Map<String, dynamic>
    ..['id'] = audioClipId
    ..['trackId'] = audioTrackId
    ..['effectIds'] = <dynamic>[]
    ..['lockedFields'] = <dynamic>[]
    ..['source'] = (Map<String, dynamic>.from(videoClip['source'] as Map)
      ..['streamId'] = 'u7-audio-stream');
  (seq['tracks'] as List).add({
    'id': audioTrackId,
    'sequenceId': seq['id'],
    'name': 'Audio 1',
    'kind': 'audio',
    'order': 1,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': false,
    'targeted': false,
    'busId': 'bus-master',
    'items': [audioClip],
  });
  return ProjectDocument.fromJson(d);
}

ProjectDocument _apply(ProjectDocument before, EditOperation op) {
  final versions = <String, BigInt>{};
  void collect(dynamic node) {
    if (node is Map) {
      if (node['id'] is String && node['version'] is String) {
        final v = BigInt.tryParse(node['version'] as String);
        if (v != null && v > (versions[node['id']] ?? BigInt.zero)) {
          versions[node['id'] as String] = v;
        }
      }
      for (final child in node.values) {
        collect(child);
      }
    } else if (node is List) {
      for (final child in node) {
        collect(child);
      }
    }
  }

  collect(before.toJson());
  final allocated = <String, String>{};
  var serial = 0;
  return applyEdit(
    before,
    op,
    nextVersion: (id) => allocated.putIfAbsent(
      id,
      () => ((versions[id] ?? BigInt.zero) + BigInt.one).toString(),
    ),
    newId: () => 'u7-id-${serial++}',
  );
}

Matcher _throwsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void main() {
  group('Slice U7 ProjectDocument immutability & cache isolation', () {
    test('mutating toJson() map and nested collections never pollutes ProjectDocument', () {
      final doc = _localVideoFixture();
      final origCanonical = doc.canonicalJson;
      final origHash = doc.hash;
      final origProjectId = doc.projectId;
      final origTitle = doc.title;
      final origRevision = doc.revision;
      final origNamespace = doc.namespace;

      expect(origHash, equals(contentHash(doc.toJson())));

      final mutated = doc.toJson();
      mutated['title'] = 'POLLUTED TITLE';
      mutated['projectId'] = 'polluted-project';
      mutated['revision'] = '999999';
      (mutated['namespace'] as Map)['appId'] = 'polluted-app';
      final seqs = mutated['sequences'] as List;
      (seqs[0] as Map)['name'] = 'Polluted Sequence';
      final tracks = (seqs[0] as Map)['tracks'] as List;
      final items = (tracks[0] as Map)['items'] as List;
      (items[0] as Map)['id'] = 'polluted-clip';
      items.clear();
      (mutated['extensions'] as Map)['injected'] = {'bad': true};

      expect(doc.canonicalJson, equals(origCanonical));
      expect(doc.hash, equals(origHash));
      expect(doc.projectId, equals(origProjectId));
      expect(doc.title, equals(origTitle));
      expect(doc.revision, equals(origRevision));
      expect(doc.namespace.appId, equals(origNamespace.appId));
      expect(doc.namespace.tenantId, equals(origNamespace.tenantId));
      expect(doc.namespace.workspaceId, equals(origNamespace.workspaceId));

      final fresh = doc.toJson();
      expect(fresh['title'], equals(origTitle));
      expect(fresh['projectId'], equals(origProjectId));
      expect(
        ((fresh['sequences'] as List)[0]['tracks'][0]['items'] as List).length,
        greaterThan(0),
      );
      expect((fresh['extensions'] as Map).containsKey('injected'), isFalse);
      expect(contentHash(fresh), equals(origHash));
    });
  });

  group('Slice U7 CompoundEditOperation parity & atomic rollback', () {
    test('50-op CompoundEditOperation matches 50 sequential applyEdit byte-for-byte', () {
      final before = _localVideoFixture();
      final clipId =
          before.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
              as String;
      final ops = <EditOperation>[
        for (var i = 0; i < 50; i++)
          SetClipOpacity(clipId, 0.1 + ((i * 3) % 85) / 100),
      ];

      var seqSerial = 0;
      var seqVer = 100;
      var seqDoc = before;
      for (final op in ops) {
        seqDoc = applyEdit(
          seqDoc,
          op,
          nextVersion: (_) => '${++seqVer}',
          newId: () => 'ref-${seqSerial++}',
        );
      }

      var cmpSerial = 0;
      var cmpVer = 100;
      final cmpDoc = applyEdit(
        before,
        CompoundEditOperation(ops, label: 'U7 50-op parity'),
        nextVersion: (_) => '${++cmpVer}',
        newId: () => 'ref-${cmpSerial++}',
      );

      expect(cmpDoc.canonicalJson, equals(seqDoc.canonicalJson));
      expect(cmpDoc.hash, equals(seqDoc.hash));
      expect(cmpDoc.hash, equals(contentHash(cmpDoc.toJson())));
      expect(
        documentContentHashWithoutClocks(cmpDoc),
        equals(documentContentHashWithoutClocks(seqDoc)),
      );
    });

    test('mid-batch failure rolls back atomically with exact error code', () {
      final before = _localVideoFixture();
      final origCanonical = before.canonicalJson;
      final origHash = before.hash;
      final clipId =
          before.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
              as String;

      final failing = CompoundEditOperation([
        const RenameProject('Transient Title'),
        SetClipOpacity(clipId, 0.42),
        SetClipOpacity(clipId, 1.5), // OPACITY_RANGE
        const RenameProject('Unreachable'),
      ]);

      expect(() => _apply(before, failing), _throwsCode('OPACITY_RANGE'));
      expect(before.canonicalJson, equals(origCanonical));
      expect(before.hash, equals(origHash));
    });
  });

  group('Slice U7 Caption & Audio invariant parity (R1 non-blocking reminders)', () {
    test('Caption ASR MANUAL_FIELD_LOCKED & locked caption track FIELD_LOCKED preserved', () {
      final base = _localVideoFixture();
      final cueManual = CaptionCue(
        'cap-u7-1',
        TimeRange(Q.of(0), Q.of(1)),
        'Hand-edited line',
        manualFields: const {'text'},
      );
      final withCaption = _apply(
        base,
        SetCaptions(CaptionStore([cueManual]), automatic: false),
      );
      final capTrackId =
          (withCaption.toJson()['sequences'][0]['tracks'] as List)
              .firstWhere((t) => t['kind'] == 'caption')['id'] as String;

      // ASR automatic update attempting to overwrite manual text must fail-closed.
      final asrOverwrite = CaptionCue(
        'cap-u7-1',
        TimeRange(Q.of(0), Q.of(1)),
        'ASR overwritten text',
      );
      expect(
        () => _apply(
          withCaption,
          SetCaptions(CaptionStore([asrOverwrite]), automatic: true),
        ),
        _throwsCode('MANUAL_FIELD_LOCKED'),
      );

      // Style & motion succeed on unlocked caption track, refuse FIELD_LOCKED when locked.
      final styled = _apply(
        withCaption,
        CompoundEditOperation([
          SetCaptionStyle(
            captionId: 'cap-u7-1',
            parameters: const {'fontSize': 44, 'color': '#FFFFFF'},
          ),
          SetCaptionMotion(
            captionId: 'cap-u7-1',
            spec: CaptionMotionSpec(
              enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 120),
            ),
          ),
        ]),
      );
      expect(styled.hash, equals(contentHash(styled.toJson())));

      final lockedCap = _apply(
        styled,
        SetTrackState(capTrackId, locked: true),
      );
      expect(
        () => _apply(
          lockedCap,
          SetCaptionStyle(
            captionId: 'cap-u7-1',
            parameters: const {'fontSize': 36},
          ),
        ),
        _throwsCode('FIELD_LOCKED'),
      );
      expect(
        () => _apply(
          lockedCap,
          const SetCaptionMotion(captionId: 'cap-u7-1', spec: null),
        ),
        _throwsCode('FIELD_LOCKED'),
      );
    });

    test('Audio CompoundEditOperation, I-009 gain keyframes, SetAudioTrackState, SetMasterAudio, video/caption mute/solo refusal, and syncLock preserved', () {
      final withAudio = _localVideoWithAudioFixture();
      final tracks0 = withAudio.toJson()['sequences'][0]['tracks'] as List;
      final videoTrackId = tracks0.firstWhere((t) => t['kind'] == 'video')['id']
          as String;
      final audioTrack =
          tracks0.firstWhere((t) => t['kind'] == 'audio') as Map;
      final audioTrackId = audioTrack['id'] as String;
      final audioClipId = (audioTrack['items'] as List)[0]['id'] as String;

      // Audio track refuses SetVisualTrackMuteSolo (VISUAL_TRACK_REQUIRED);
      // video track refuses SetAudioTrackState; unsupported feature fails local admission.
      expect(
        () => _apply(
          withAudio,
          SetVisualTrackMuteSolo(audioTrackId, muted: true, solo: false),
        ),
        _throwsCode('VISUAL_TRACK_REQUIRED'),
      );
      expect(
        () => _apply(
          withAudio,
          SetAudioTrackState(videoTrackId, muted: true, solo: false),
        ),
        throwsA(isA<StudioException>()),
      );

      // Compound audio edit: I-009 gain keyframes + SetAudioTrackState + SetMasterAudio + syncLock.
      final afterAudio = _apply(
        withAudio,
        CompoundEditOperation([
          SetGainKeyframe(audioClipId, Q.of(0), -6.0),
          SetGainKeyframe(audioClipId, Q.of(1), -2.5),
          SetAudioTrackState(audioTrackId, muted: true, solo: false),
          const SetMasterAudio(gainDb: -1.5, pan: 0.1, muted: false),
          SetTrackState(videoTrackId, syncLock: true),
        ], label: 'Audio & syncLock compound'),
      );

      final afterJson = afterAudio.toJson();
      final masterBus = (afterJson['audioBuses'] as List).first as Map;
      expect(masterBus['gainDb'], equals(-1.5));
      final tracksAfter = afterJson['sequences'][0]['tracks'] as List;
      final vTrackAfter =
          tracksAfter.firstWhere((t) => t['id'] == videoTrackId) as Map;
      final aTrackAfter =
          tracksAfter.firstWhere((t) => t['id'] == audioTrackId) as Map;
      expect(vTrackAfter['syncLock'], isTrue);
      expect(aTrackAfter['muted'], isTrue);
      expect(aTrackAfter['solo'], isFalse);

      final gainEffects = (afterJson['effects'] as List)
          .where((e) => e['type'] == 'gain')
          .toList();
      expect(gainEffects, hasLength(1));
      expect((gainEffects.single['keyframes'] as List).length, equals(2));
      expect(afterAudio.hash, equals(contentHash(afterJson)));

      // Atomic rollback on invalid gain keyframe inside compound.
      expect(
        () => _apply(
          afterAudio,
          CompoundEditOperation([
            const SetMasterAudio(gainDb: -9.0),
            SetGainKeyframe(audioClipId, Q.of(0), double.nan),
          ]),
        ),
        throwsA(isA<StudioException>()),
      );
    });
  });

  group('Slice U7 Static/structural hot-path guards', () {
    test('ProjectDocument caches decoded state & hash instead of re-decoding on every getter', () {
      final root = _repoRoot();
      final src = File('$root/packages/studio_document/lib/studio_document.dart')
          .readAsStringSync();
      expect(src, contains('_decoded'));
      expect(src, contains('_hash'));
      expect(src, isNot(contains("String get projectId => toJson()['projectId']")));
      expect(src, isNot(contains("String get hash => contentHash(toJson())")));
    });

    test('DocumentValidator caches decoded schema and compiled RegExps', () {
      final root = _repoRoot();
      final src = File('$root/packages/studio_document/lib/validator.dart')
          .readAsStringSync();
      expect(src, contains('_sharedSchema'));
      expect(src, contains('_regexCache'));
      expect(
        src,
        isNot(
          contains('_schema = jsonDecode(projectSchemaJson) as Map<String, dynamic>'),
        ),
      );
    });

    test('CompoundEditOperation uses deferred batch validation', () {
      final root = _repoRoot();
      final src = File('$root/packages/studio_document/lib/compound_edit.dart')
          .readAsStringSync();
      expect(src, contains('runCompoundBatch'));
    });
  });
}
