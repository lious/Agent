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

ProjectDocument _seed100() {
  final root = _repoRoot();
  final d =
      jsonDecode(
            File('$root/fixtures/project/local-video.json').readAsStringSync(),
          )
          as Map<String, dynamic>;
  d['revision'] = '0';
  final seq = (d['sequences'] as List).first as Map<String, dynamic>;
  final vt = (seq['tracks'] as List).first as Map<String, dynamic>;
  final clip =
      jsonDecode(jsonEncode((vt['items'] as List).first))
          as Map<String, dynamic>;
  List<Map<String, dynamic>> clips(
    String prefix,
    String trackId, {
    String? stream,
  }) => [
    for (var i = 0; i < 25; i++)
      (jsonDecode(jsonEncode(clip)) as Map<String, dynamic>)
        ..['id'] = '$prefix-clip-$i'
        ..['trackId'] = trackId
        ..['timelineRange'] = {
          'start': Q.of(i, 10).toJson(),
          'duration': Q.of(1, 10).toJson(),
        }
        ..['sourceRange'] = {
          'start': Q.of(i, 10).toJson(),
          'duration': Q.of(1, 10).toJson(),
        }
        ..['source'] = stream == null
            ? clip['source']
            : (Map<String, dynamic>.from(clip['source'] as Map)
                ..['streamId'] = stream),
  ];
  vt['items'] = clips('v1', vt['id'] as String);
  final v2 = jsonDecode(jsonEncode(vt)) as Map<String, dynamic>
    ..['id'] = 'track-video-2'
    ..['order'] = 1
    ..['name'] = 'Video 2'
    ..['targeted'] = false;
  v2['items'] = clips('v2', 'track-video-2');
  (seq['tracks'] as List).add(v2);
  final st = Map<String, dynamic>.from(d['assets'][0]['streams'][0] as Map)
    ..addAll({
      'id': 'audio-stream',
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
  for (var k = 0; k < 2; k++) {
    (seq['tracks'] as List).add({
      'id': 'track-audio-$k',
      'sequenceId': seq['id'],
      'name': 'Audio $k',
      'kind': 'audio',
      'order': 2 + k,
      'locked': false,
      'muted': false,
      'solo': false,
      'syncLock': false,
      'targeted': false,
      'busId': 'bus-master',
      'items': clips('a$k', 'track-audio-$k', stream: 'audio-stream'),
    });
  }
  seq['duration'] = Q.of(5, 2).toJson();
  return ProjectDocument.fromJson(d);
}

ProjectDocument _localVideoWithAudioFixture() {
  final base = _localVideoFixture();
  final d = base.toJson();
  final seq = (d['sequences'] as List).first as Map<String, dynamic>;
  final vt = (seq['tracks'] as List).first as Map<String, dynamic>;
  final videoClip = (vt['items'] as List).first as Map<String, dynamic>;
  final st = Map<String, dynamic>.from(d['assets'][0]['streams'][0] as Map)
    ..addAll({
      'id': 'u8b-audio-stream',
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
  const audioTrackId = 'u8b-audio-track-1';
  const audioClipId = 'u8b-audio-clip-1';
  final audioClip = jsonDecode(jsonEncode(videoClip)) as Map<String, dynamic>
    ..['id'] = audioClipId
    ..['trackId'] = audioTrackId
    ..['effectIds'] = <dynamic>[]
    ..['lockedFields'] = <dynamic>[]
    ..['source'] = (Map<String, dynamic>.from(videoClip['source'] as Map)
      ..['streamId'] = 'u8b-audio-stream');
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

List<String> _clipIds(ProjectDocument doc, {required String kind}) => [
  for (final t in doc.toJson()['sequences'][0]['tracks'] as List)
    if (t['kind'] == kind)
      for (final c in t['items'] as List) c['id'] as String,
];

List<EditOperation> _panelOps(ProjectDocument doc, int count) {
  final video = _clipIds(doc, kind: 'video');
  return [
    for (var i = 0; i < count; i++)
      SetClipOpacity(video[i % video.length], 0.1 + ((i * 3) % 85) / 100),
  ];
}

ProjectDocument _applySingle(ProjectDocument before, EditOperation op) {
  final versions = <String, BigInt>{};
  void collect(dynamic node) {
    if (node is Map) {
      if (node['id'] is String && node['version'] is String) {
        final v = BigInt.tryParse(node['version'] as String);
        if (v != null && v > (versions[node['id']] ?? BigInt.zero)) {
          versions[node['id'] as String] = v;
        }
      }
      for (final v in node.values) {
        collect(v);
      }
    } else if (node is List) {
      for (final v in node) {
        collect(v);
      }
    }
  }

  collect(before.toJson());
  var idSerial = 0;
  return applyEdit(
    before,
    op,
    nextVersion: (id) {
      final next = (versions[id] ?? BigInt.zero) + BigInt.one;
      versions[id] = next;
      return next.toString();
    },
    newId: () => 'u8b-id-${++idSerial}',
  );
}

Matcher _throwsCode(String code) => throwsA(
  isA<StudioException>().having((e) => e.code, 'code', equals(code)),
);

void main() {
  group('Slice U8b PanelPreviewSession TDD (T1-T11)', () {
    test('T1: 50-op panelOps preview materialize() matches sequential applyEdit byte-for-byte', () {
      final base = _seed100();
      final ops = _panelOps(base, 50);

      var seqGen = 0;
      var seqDoc = base;
      for (final op in ops) {
        seqDoc = applyEdit(
          seqDoc,
          op,
          newId: () => 'preview-${seqGen++}',
          nextVersion: (_) => '${1000 + seqGen}',
        );
      }

      final session = PanelPreviewSession.open(base);
      var sesGen = 0;
      for (final op in ops) {
        session.previewStep(
          op,
          newId: () => 'preview-${sesGen++}',
          nextVersion: (_) => '${1000 + sesGen}',
        );
      }
      expect(session.stepCount, equals(50));
      final materialized = session.materialize();
      // Repeated materialize() on unchanged state returns cached validated doc.
      expect(identical(session.materialize(), materialized), isTrue);

      expect(materialized.canonicalJson, equals(seqDoc.canonicalJson));
      expect(materialized.hash, equals(seqDoc.hash));
      expect(
        documentContentHashWithoutClocks(materialized),
        equals(documentContentHashWithoutClocks(seqDoc)),
      );
    });

    test('T2 & T3: cancel() restores exact baseline without mutation, preserving caption manualFields & studio.caption_motion.v2', () {
      final base0 = _localVideoFixture();
      final cueManual = CaptionCue(
        'cap-u8b-1',
        TimeRange(Q.of(0), Q.of(1)),
        'Hand-edited subtitle',
        manualFields: const {'text', 'timing'},
      );
      final withCap = _applySingle(
        base0,
        SetCaptions(CaptionStore([cueManual]), automatic: false),
      );
      final base = _applySingle(
        withCap,
        SetCaptionMotion(
          captionId: 'cap-u8b-1',
          spec: CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 160),
          ),
        ),
      );
      final origCanonical = base.canonicalJson;
      final origHash = base.hash;
      final origMotionJson = jsonEncode(
        base.toJson()['extensions']['studio.caption_motion.v2'],
      );
      final origManualFields = jsonEncode(
        (base.toJson()['captions'] as List).first['manualFields'],
      );

      final session = PanelPreviewSession.open(base);
      var gen = 0;
      session.previewStep(
        SetCaptionMotion(
          captionId: 'cap-u8b-1',
          spec: CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'slideIn', durationMs: 300, direction: 'up'),
          ),
        ),
        newId: () => 'p-${gen++}',
        nextVersion: (_) => '${200 + gen}',
      );
      session.previewStep(
        SetCaptionStyle(
          captionId: 'cap-u8b-1',
          parameters: const {'fontSize': 56, 'color': '#FFD700'},
        ),
        newId: () => 'p-${gen++}',
        nextVersion: (_) => '${200 + gen}',
      );

      final restored = session.cancel();
      expect(session.isClosed, isTrue);
      expect(identical(restored, base), isTrue);
      expect(restored.canonicalJson, equals(origCanonical));
      expect(restored.hash, equals(origHash));
      expect(base.canonicalJson, equals(origCanonical));
      expect(
        jsonEncode(restored.toJson()['extensions']['studio.caption_motion.v2']),
        equals(origMotionJson),
      );
      expect(
        jsonEncode((restored.toJson()['captions'] as List).first['manualFields']),
        equals(origManualFields),
      );
      // Calling previewStep after cancel must fail closed.
      expect(
        () => session.previewStep(
          const RenameProject('After Cancel'),
          newId: () => 'x',
          nextVersion: (_) => '1',
        ),
        _throwsCode('PREVIEW_SESSION_CLOSED'),
      );
    });

    test('T4: buildApplyOperation() produces single CompoundEditOperation matching sequential applyEdit byte-for-byte', () {
      final base = _seed100();
      final ops = _panelOps(base, 50);

      final session = PanelPreviewSession.open(base);
      var pGen = 0;
      for (final op in ops) {
        session.previewStep(
          op,
          newId: () => 'p-${pGen++}',
          nextVersion: (_) => '${500 + pGen}',
        );
      }
      final compound = session.buildApplyOperation(
        label: 'Panel Apply U8b',
        currentRevision: base.revision,
      );
      expect(compound, isNotNull);
      expect(compound!.operations, hasLength(50));
      expect(compound.label, equals('Panel Apply U8b'));

      var seqGen = 0;
      var seqDoc = base;
      for (final op in ops) {
        seqDoc = applyEdit(
          seqDoc,
          op,
          newId: () => 'apply-${seqGen++}',
          nextVersion: (_) => '${900 + seqGen}',
        );
      }

      var cmpGen = 0;
      final applied = applyEdit(
        base,
        compound,
        newId: () => 'apply-${cmpGen++}',
        nextVersion: (_) => '${900 + cmpGen}',
      );
      expect(applied.canonicalJson, equals(seqDoc.canonicalJson));
      expect(applied.hash, equals(seqDoc.hash));
      expect(
        documentContentHashWithoutClocks(applied),
        equals(documentContentHashWithoutClocks(seqDoc)),
      );
    });

    test('T5: empty or net-no-op session buildApplyOperation() returns null (does not pollute undo stack)', () {
      final base = _localVideoFixture();
      final clipId = _clipIds(base, kind: 'video').first;

      // Empty session
      final emptySession = PanelPreviewSession.open(base);
      expect(
        emptySession.buildApplyOperation(currentRevision: base.revision),
        isNull,
      );
      expect(emptySession.applyOperations(currentRevision: base.revision), isEmpty);

      // Net-no-op session 1: rename to temp then back to original title
      final renameNoop = PanelPreviewSession.open(base);
      var gen = 0;
      renameNoop.previewStep(
        const RenameProject('Temporary Preview Title'),
        newId: () => 'n-${gen++}',
        nextVersion: (_) => '${100 + gen}',
      );
      renameNoop.previewStep(
        RenameProject(base.title),
        newId: () => 'n-${gen++}',
        nextVersion: (_) => '${100 + gen}',
      );
      expect(
        renameNoop.buildApplyOperation(currentRevision: base.revision),
        isNull,
      );

      // Net-no-op session 2: clip already has opacity 0.5 -> 0.8 -> 0.5
      final baseWithOpacity = _applySingle(base, SetClipOpacity(clipId, 0.5));
      final opacityNoop = PanelPreviewSession.open(baseWithOpacity);
      opacityNoop.previewStep(
        SetClipOpacity(clipId, 0.8),
        newId: () => 'n-${gen++}',
        nextVersion: (_) => '${100 + gen}',
      );
      opacityNoop.previewStep(
        SetClipOpacity(clipId, 0.5),
        newId: () => 'n-${gen++}',
        nextVersion: (_) => '${100 + gen}',
      );
      expect(
        opacityNoop.buildApplyOperation(currentRevision: baseWithOpacity.revision),
        isNull,
      );
    });

    test('T6: mid-session failing step throws exact error code and preserves prior valid preview state atomically', () {
      final base = _localVideoFixture();
      final clipId = _clipIds(base, kind: 'video').first;
      final session = PanelPreviewSession.open(base);
      var gen = 0;

      session.previewStep(
        SetClipOpacity(clipId, 0.42),
        newId: () => 'ok-${gen++}',
        nextVersion: (_) => '${10 + gen}',
      );
      final beforeFail = session.materialize();
      expect(session.stepCount, equals(1));

      // Invalid opacity must throw OPACITY_RANGE on previewStep itself
      expect(
        () => session.previewStep(
          SetClipOpacity(clipId, 1.5),
          newId: () => 'bad-${gen++}',
          nextVersion: (_) => '${10 + gen}',
        ),
        _throwsCode('OPACITY_RANGE'),
      );
      // Session remains intact at step 1
      expect(session.stepCount, equals(1));
      expect(session.materialize().canonicalJson, equals(beforeFail.canonicalJson));
      expect(session.materialize().hash, equals(beforeFail.hash));
    });

    test('T7: audio invariants (I-009 gain keyframes, SetClipGain, SetAudioTrackState, SetMasterAudio, FIELD_LOCKED, video/caption mute/solo FEATURE_NOT_IMPLEMENTED, syncLock) match applyEdit 100%', () {
      final base = _localVideoWithAudioFixture();
      final tracks0 = base.toJson()['sequences'][0]['tracks'] as List;
      final videoTrackId =
          tracks0.firstWhere((t) => t['kind'] == 'video')['id'] as String;
      final audioTrack = tracks0.firstWhere((t) => t['kind'] == 'audio') as Map;
      final audioTrackId = audioTrack['id'] as String;
      final audioClipId = (audioTrack['items'] as List)[0]['id'] as String;

      // Add a caption track too so we can verify both video and caption mute/solo refusal
      final withCap = _applySingle(
        base,
        SetCaptions(
          CaptionStore([
            CaptionCue('cap-aud-1', TimeRange(Q.of(0), Q.of(1)), 'Hello'),
          ]),
          automatic: false,
        ),
      );
      final captionTrackId =
          (withCap.toJson()['sequences'][0]['tracks'] as List)
              .firstWhere((t) => t['kind'] == 'caption')['id'] as String;

      final session = PanelPreviewSession.open(withCap);
      var gen = 0;
      String nextVer(String _) => '${300 + (++gen)}';
      String nextId() => 'aud-${++gen}';

      // Audio track refuses SetVisualTrackMuteSolo (VISUAL_TRACK_REQUIRED)
      expect(
        () => session.previewStep(
          SetVisualTrackMuteSolo(audioTrackId, muted: true, solo: false),
          nextVersion: nextVer,
          newId: nextId,
        ),
        _throwsCode('VISUAL_TRACK_REQUIRED'),
      );
      // Video & caption tracks refuse SetAudioTrackState with exact same error code as applyEdit
      String captureErrorCode(void Function() fn) {
        try {
          fn();
          fail('Expected StudioException');
        } on StudioException catch (e) {
          return e.code;
        }
      }
      final refVideoErr = captureErrorCode(
        () => _applySingle(
          withCap,
          SetAudioTrackState(videoTrackId, muted: true, solo: false),
        ),
      );
      final sesVideoErr = captureErrorCode(
        () => session.previewStep(
          SetAudioTrackState(videoTrackId, muted: true, solo: false),
          nextVersion: nextVer,
          newId: nextId,
        ),
      );
      expect(sesVideoErr, equals(refVideoErr));

      final refCaptionErr = captureErrorCode(
        () => _applySingle(
          withCap,
          SetAudioTrackState(captionTrackId, muted: false, solo: true),
        ),
      );
      final sesCaptionErr = captureErrorCode(
        () => session.previewStep(
          SetAudioTrackState(captionTrackId, muted: false, solo: true),
          nextVersion: nextVer,
          newId: nextId,
        ),
      );
      expect(sesCaptionErr, equals(refCaptionErr));

      // Valid audio sequence: SetClipGain, I-009 SetGainKeyframe, SetAudioTrackState, SetMasterAudio
      final audioOps = <EditOperation>[
        SetClipGain(audioClipId, -4.5),
        SetGainKeyframe(audioClipId, Q.of(0), -6.0),
        SetGainKeyframe(audioClipId, Q.of(1), -2.0),
        SetAudioTrackState(audioTrackId, muted: true, solo: false),
        const SetMasterAudio(gainDb: -1.5, pan: 0.1, muted: false),
      ];
      var sGen = 0;
      for (final op in audioOps) {
        session.previewStep(
          op,
          newId: () => 'ag-${sGen++}',
          nextVersion: (_) => '${400 + sGen}',
        );
      }

      // Compare byte-for-byte against sequential applyEdit
      var refGen = 0;
      var refDoc = withCap;
      for (final op in audioOps) {
        refDoc = applyEdit(
          refDoc,
          op,
          newId: () => 'ag-${refGen++}',
          nextVersion: (_) => '${400 + refGen}',
        );
      }
      final mat = session.materialize();
      expect(mat.canonicalJson, equals(refDoc.canonicalJson));
      expect(mat.hash, equals(refDoc.hash));

      // Verify syncLock remains false on audio track
      final aTrackAfter =
          (mat.toJson()['sequences'][0]['tracks'] as List)
              .firstWhere((t) => t['id'] == audioTrackId) as Map;
      expect(aTrackAfter['syncLock'], isFalse);

      // Invalid NaN gain keyframe rejected immediately on previewStep
      expect(
        () => session.previewStep(
          SetGainKeyframe(audioClipId, Q.of(0), double.nan),
          nextVersion: nextVer,
          newId: nextId,
        ),
        throwsA(isA<StudioException>()),
      );

      // Locked audio track rejects SetClipGain / SetGainKeyframe immediately with FIELD_LOCKED
      final lockedAudioDoc = _applySingle(
        withCap,
        SetTrackState(audioTrackId, locked: true),
      );
      final lockedSession = PanelPreviewSession.open(lockedAudioDoc);
      expect(
        () => lockedSession.previewStep(
          SetClipGain(audioClipId, -3.0),
          nextVersion: nextVer,
          newId: nextId,
        ),
        _throwsCode('FIELD_LOCKED'),
      );
      expect(
        () => lockedSession.previewStep(
          SetGainKeyframe(audioClipId, Q.of(0), -3.0),
          nextVersion: nextVer,
          newId: nextId,
        ),
        _throwsCode('FIELD_LOCKED'),
      );
    });

    test('T8: caption invariants reject FIELD_LOCKED & ASR MANUAL_FIELD_LOCKED immediately on previewStep', () {
      final base = _localVideoFixture();
      final cueManual = CaptionCue(
        'cap-u8b-lock',
        TimeRange(Q.of(0), Q.of(1)),
        'Manual line',
        manualFields: const {'text'},
      );
      final withCap = _applySingle(
        base,
        SetCaptions(CaptionStore([cueManual]), automatic: false),
      );
      final capTrackId =
          (withCap.toJson()['sequences'][0]['tracks'] as List)
              .firstWhere((t) => t['kind'] == 'caption')['id'] as String;

      final session = PanelPreviewSession.open(withCap);
      var gen = 0;
      String nextVer(String _) => '${600 + (++gen)}';
      String nextId() => 'cap-${++gen}';

      // ASR automatic overwrite of manual text must throw MANUAL_FIELD_LOCKED immediately on previewStep (not deferred to materialize)
      final asrOverwrite = CaptionCue(
        'cap-u8b-lock',
        TimeRange(Q.of(0), Q.of(1)),
        'ASR overwrite',
      );
      expect(
        () => session.previewStep(
          SetCaptions(CaptionStore([asrOverwrite]), automatic: true),
          nextVersion: nextVer,
          newId: nextId,
        ),
        _throwsCode('MANUAL_FIELD_LOCKED'),
      );
      expect(session.stepCount, equals(0));

      // Valid style & motion preview steps match sequential applyEdit byte-for-byte
      final capOps = <EditOperation>[
        SetCaptionStyle(
          captionId: 'cap-u8b-lock',
          parameters: const {'fontSize': 44, 'color': '#FFFFFF'},
        ),
        SetCaptionMotion(
          captionId: 'cap-u8b-lock',
          spec: CaptionMotionSpec(
            enter: CaptionMotionEnter(preset: 'fadeIn', durationMs: 120),
          ),
        ),
      ];
      var sGen = 0;
      for (final op in capOps) {
        session.previewStep(
          op,
          newId: () => 'cs-${sGen++}',
          nextVersion: (_) => '${700 + sGen}',
        );
      }
      var rGen = 0;
      var refDoc = withCap;
      for (final op in capOps) {
        refDoc = applyEdit(
          refDoc,
          op,
          newId: () => 'cs-${rGen++}',
          nextVersion: (_) => '${700 + rGen}',
        );
      }
      expect(session.materialize().canonicalJson, equals(refDoc.canonicalJson));

      // Locked caption track refuses style/motion immediately on previewStep with FIELD_LOCKED
      final lockedCap = _applySingle(
        refDoc,
        SetTrackState(capTrackId, locked: true),
      );
      final lockedSession = PanelPreviewSession.open(lockedCap);
      expect(
        () => lockedSession.previewStep(
          SetCaptionStyle(
            captionId: 'cap-u8b-lock',
            parameters: const {'fontSize': 32},
          ),
          nextVersion: nextVer,
          newId: nextId,
        ),
        _throwsCode('FIELD_LOCKED'),
      );
      expect(
        () => lockedSession.previewStep(
          const SetCaptionMotion(captionId: 'cap-u8b-lock', spec: null),
          nextVersion: nextVer,
          newId: nextId,
        ),
        _throwsCode('FIELD_LOCKED'),
      );
    });

    test('T9: external revision change triggers REVISION_CONFLICT on buildApplyOperation / applyOperations', () {
      final base = _localVideoFixture();
      final clipId = _clipIds(base, kind: 'video').first;
      final session = PanelPreviewSession.open(base);
      session.previewStep(
        SetClipOpacity(clipId, 0.35),
        newId: () => 'r-1',
        nextVersion: (_) => '11',
      );

      final advancedRevision = base.revision + BigInt.one;
      expect(
        () => session.buildApplyOperation(currentRevision: advancedRevision),
        _throwsCode('REVISION_CONFLICT'),
      );
      expect(
        () => session.applyOperations(currentRevision: advancedRevision),
        _throwsCode('REVISION_CONFLICT'),
      );
    });

    test('T10: materialize() returns fully validated document and mutating toJson() never pollutes session or baseline', () {
      final base = _localVideoFixture();
      final clipId = _clipIds(base, kind: 'video').first;
      final session = PanelPreviewSession.open(base);
      session.previewStep(
        SetClipOpacity(clipId, 0.65),
        newId: () => 'iso-1',
        nextVersion: (_) => '21',
      );

      final mat = session.materialize();
      final origHash = mat.hash;
      final json = mat.toJson();
      json['title'] = 'MUTATED';
      (json['extensions'] as Map)['injected'] = true;

      expect(mat.title, isNot(equals('MUTATED')));
      expect(mat.hash, equals(origHash));
      expect(session.materialize().hash, equals(origHash));
      expect(base.toJson()['title'], isNot(equals('MUTATED')));
    });

    test('T11: static Web-safe guard — panel_preview_session.dart has no dart:io import', () {
      final root = _repoRoot();
      final src = File(
        '$root/packages/studio_document/lib/panel_preview_session.dart',
      ).readAsStringSync();
      expect(src, isNot(contains("dart:io")));
      expect(src, contains('PanelPreviewSession'));
    });
  });
}
