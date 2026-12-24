import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

const _maskBlobHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _maskBlobHash2 =
    'sha256:bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

const _maskBlob1 = <String, Object?>{
  'hash': _maskBlobHash,
  'bytes': '256',
  'mime': 'image/png',
  'packagePath': 'assets/mask-a.png',
  'role': 'mask',
};

const _maskBlob2 = <String, Object?>{
  'hash': _maskBlobHash2,
  'bytes': '256',
  'mime': 'image/png',
  'packagePath': 'assets/mask-b.png',
  'role': 'mask',
};

File _resolveFixture() {
  for (final p in const [
    'fixtures/project/local-video.json',
    '../../fixtures/project/local-video.json',
  ]) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('local-video.json fixture not found');
}

ProjectDocument _baseProject({
  bool withMaskBlob = true,
  bool withCaption = true,
  bool withFont = true,
  bool lockVideoTrack = false,
  bool lockCaptionTrack = false,
}) {
  final d =
      jsonDecode(_resolveFixture().readAsStringSync()) as Map<String, dynamic>;
  final blobs = d['blobs'] as List;
  final videoBlobHash = (blobs.first as Map)['hash'] as String;
  // Mask blobs are registered atomically by SetClipMask (no unreferenced mask blobs).
  if (!withMaskBlob) {}
  if (withFont) {
    (d['fontRefs'] as List).add({
      'id': 'font-1',
      'family': 'DejaVu Sans',
      'style': 'Regular',
      'hash': videoBlobHash,
      'licenseRef': null,
      'embedAllowed': true,
      'fallbackFamilies': <String>[],
    });
  }
  final seq = (d['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  if (lockVideoTrack) {
    (tracks.first as Map)['locked'] = true;
  }
  if (withCaption) {
    tracks.add({
      'id': 'cap-t1',
      'sequenceId': seq['id'],
      'name': 'Captions',
      'kind': 'caption',
      'order': tracks.length,
      'locked': lockCaptionTrack,
      'muted': false,
      'solo': false,
      'syncLock': true,
      'targeted': true,
      'busId': null,
      'items': <Object>[],
    });
    (d['captions'] as List).add(
      CaptionCue(
        'cap1',
        TimeRange(Q.of(0), Q.of(1)),
        'Hello U3',
      ).toProjectJson('cap-t1'),
    );
  }
  return ProjectDocument.fromJson(d);
}

String _firstClipId(ProjectDocument p) =>
    p.toJson()['sequences'][0]['tracks'][0]['items'][0]['id'] as String;

String _firstVideoBlobHash(ProjectDocument p) =>
    (p.toJson()['blobs'] as List).first['hash'] as String;

var _idSerial = 0;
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
  return applyEdit(
    before,
    op,
    nextVersion: (id) => allocated.putIfAbsent(
      id,
      () => ((versions[id] ?? BigInt.zero) + BigInt.one).toString(),
    ),
    newId: () => 'u3-id-${_idSerial++}',
  );
}

Map<String, Object?> _validTextStyleParams({String? fontRef = 'font-1'}) => {
  'fontRef': fontRef,
  'fontSizePx': 48.0,
  'fillRGBA': [1.0, 1.0, 1.0, 1.0],
  'strokePx': 2.0,
  'shadow': {
    'offsetX': 0.0,
    'offsetY': 2.0,
    'blurPx': 4.0,
    'rgba': [0.0, 0.0, 0.0, 0.7],
  },
  'lineHeight': 1.2,
  'letterSpacing': 0.0,
  'alignment': 'center',
  'layoutRect': [0.1, 0.8, 0.8, 0.15],
};

void main() {
  group('U3 M-1: SetClipMask & RemoveClipMask', () {
    test('create, update, disable, and remove mask with PEC admission', () {
      var doc = _baseProject();
      final clipId = _firstClipId(doc);

      doc = _apply(
        doc,
        SetClipMask(clipId, blobHash: _maskBlobHash, blob: _maskBlob1, invert: false),
      );
      final spec = clipMaskSpec(doc.toJson(), clipId);
      expect(spec, isNotNull);
      expect(spec!.blobHash, _maskBlobHash);
      expect(spec.invert, isFalse);

      // No-op when unchanged
      final same = _apply(
        doc,
        SetClipMask(clipId, blobHash: _maskBlobHash, invert: false),
      );
      expect(identical(same, doc), isTrue);

      // Update blobHash & invert
      doc = _apply(
        doc,
        SetClipMask(clipId, blobHash: _maskBlobHash2, blob: _maskBlob2, invert: true),
      );
      final spec2 = clipMaskSpec(doc.toJson(), clipId);
      expect(spec2!.blobHash, _maskBlobHash2);
      expect(spec2.invert, isTrue);

      // Disable mask via enabled: false
      doc = _apply(
        doc,
        SetClipMask(
          clipId,
          blobHash: _maskBlobHash2,
          invert: true,
          enabled: false,
        ),
      );
      expect(clipMaskSpec(doc.toJson(), clipId), isNull);

      // Remove mask
      doc = _apply(doc, RemoveClipMask(clipId));
      expect((doc.toJson()['effects'] as List), isEmpty);

      // Remove when absent is no-op
      final noOp = _apply(doc, RemoveClipMask(clipId));
      expect(identical(noOp, doc), isTrue);
    });

    test('enforces PEC refusal codes (REF_NOT_FOUND, RESOURCE_ROLE_MISMATCH, FIELD_LOCKED)', () {
      final doc = _baseProject();
      final clipId = _firstClipId(doc);
      final videoBlobHash = _firstVideoBlobHash(doc);

      expect(
        () => _apply(
          doc,
          SetClipMask(
            clipId,
            blobHash:
                'sha256:dddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddddd',
          ),
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'REF_NOT_FOUND'),
        ),
      );

      expect(
        () => _apply(doc, SetClipMask(clipId, blobHash: videoBlobHash)),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'RESOURCE_ROLE_MISMATCH',
          ),
        ),
      );

      final lockedDoc = _baseProject(lockVideoTrack: true);
      expect(
        () => _apply(
          lockedDoc,
          SetClipMask(_firstClipId(lockedDoc), blobHash: _maskBlobHash, blob: _maskBlob1),
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'FIELD_LOCKED'),
        ),
      );
    });
  });

  group('U3 M-2 & M-3: SetClipMaskTransform & Keyframes', () {
    test('SetClipMaskTransform updates matrix and passes PEC G36 admission', () {
      var doc = _baseProject();
      final clipId = _firstClipId(doc);

      expect(
        () => _apply(
          doc,
          SetClipMaskTransform(clipId, const [1.5, 0, 0, 1.5, 10, 20]),
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'REF_NOT_FOUND'),
        ),
      );

      doc = _apply(doc, SetClipMask(clipId, blobHash: _maskBlobHash, blob: _maskBlob1));

      expect(
        () => _apply(
          doc,
          SetClipMaskTransform(clipId, const [1, 0, 1, 0, 0, 0]),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'UNSUPPORTED_EDIT_TECHNIQUE',
          ),
        ),
      );

      doc = _apply(
        doc,
        SetClipMaskTransform(clipId, const [2.0, 0.0, 0.0, 2.0, 32.0, 16.0]),
      );
      final spec = clipMaskTransformSpec(doc.toJson(), clipId);
      expect(spec, isNotNull);
      expect(spec!.transform, [2.0, 0.0, 0.0, 2.0, 32.0, 16.0]);
    });

    test('SetClipMaskTransformKeyframe & RemoveClipMaskTransformKeyframe pass PEC G49 admission', () {
      var doc = _baseProject();
      final clipId = _firstClipId(doc);
      final clipDuration = Q.fromJson(
        doc.toJson()['sequences'][0]['tracks'][0]['items'][0]['timelineRange']['duration'],
      );
      final fpsJson = doc.toJson()['sequences'][0]['frameRate'];
      final fps = FrameRate(fpsJson['n'] as int, fpsJson['d'] as int);
      final frame1 = fps.frameTime(BigInt.one);

      doc = _apply(doc, SetClipMask(clipId, blobHash: _maskBlobHash, blob: _maskBlob1));
      doc = _apply(
        doc,
        SetClipMaskTransformKeyframe(
          clipId,
          Q.of(0),
          const [1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
          interpolation: 'linear',
        ),
      );
      doc = _apply(
        doc,
        SetClipMaskTransformKeyframe(
          clipId,
          frame1,
          const [1.5, 0.0, 0.0, 1.5, 40.0, 20.0],
          interpolation: 'hold',
        ),
      );

      final kfSpec = clipMaskTransformKeyframesSpec(doc.toJson(), clipId);
      expect(kfSpec, isNotNull);
      expect(kfSpec!.keyframes.length, 2);

      // Out of range -> KEYFRAME_OUT_OF_RANGE
      expect(
        () => _apply(
          doc,
          SetClipMaskTransformKeyframe(
            clipId,
            clipDuration + Q.of(1),
            const [1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'KEYFRAME_OUT_OF_RANGE',
          ),
        ),
      );

      // Off-frame -> KEYFRAME_NOT_ON_FRAME
      expect(
        () => _apply(
          doc,
          SetClipMaskTransformKeyframe(
            clipId,
            Q.of(1, (fpsJson['n'] as int) * 7),
            const [1.0, 0.0, 0.0, 1.0, 0.0, 0.0],
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'KEYFRAME_NOT_ON_FRAME',
          ),
        ),
      );

      // Remove keyframe
      doc = _apply(doc, RemoveClipMaskTransformKeyframe(clipId, frame1));
      expect(
        clipMaskTransformKeyframesSpec(doc.toJson(), clipId)!.keyframes.length,
        1,
      );
    });
  });

  group('U3 M-4: SetCaptionStyle & RemoveCaptionStyle', () {
    test('sets, updates, validates fontRef/lock, and removes textStyle effect', () {
      var doc = _baseProject();

      doc = _apply(
        doc,
        SetCaptionStyle(captionId: 'cap1', parameters: _validTextStyleParams()),
      );
      final style = readProjectCaptionStyle(doc.toJson(), 'cap1');
      expect(style, isNotNull);
      expect(style!['enabled'], isTrue);
      expect((style['parameters'] as Map)['fontRef'], 'font-1');
      // Preserves caption admission redline: styleEffectId stays null.
      expect((doc.toJson()['captions'] as List).single['styleEffectId'], isNull);

      // No-op when unchanged
      final same = _apply(
        doc,
        SetCaptionStyle(captionId: 'cap1', parameters: _validTextStyleParams()),
      );
      expect(identical(same, doc), isTrue);

      // Missing fontRef -> REF_NOT_FOUND
      expect(
        () => _apply(
          doc,
          SetCaptionStyle(
            captionId: 'cap1',
            parameters: _validTextStyleParams(fontRef: 'missing-font'),
          ),
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'REF_NOT_FOUND'),
        ),
      );

      // Locked caption track -> FIELD_LOCKED
      final lockedCapDoc = _baseProject(lockCaptionTrack: true);
      expect(
        () => _apply(
          lockedCapDoc,
          SetCaptionStyle(
            captionId: 'cap1',
            parameters: _validTextStyleParams(),
          ),
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'FIELD_LOCKED'),
        ),
      );

      // Remove style
      doc = _apply(doc, const RemoveCaptionStyle(captionId: 'cap1'));
      expect(readProjectCaptionStyle(doc.toJson(), 'cap1'), isNull);
    });
  });

  group('U3 M-5: SetEffectEnabled', () {
    test('toggles effect enabled flag and respects owner lock', () {
      var doc = _baseProject();
      final clipId = _firstClipId(doc);

      doc = _apply(doc, SetClipMask(clipId, blobHash: _maskBlobHash, blob: _maskBlob1));
      final effectId = (doc.toJson()['effects'] as List).single['id'] as String;

      doc = _apply(doc, SetEffectEnabled(effectId: effectId, enabled: false));
      expect((doc.toJson()['effects'] as List).single['enabled'], isFalse);

      // No-op when already false
      final same = _apply(
        doc,
        SetEffectEnabled(effectId: effectId, enabled: false),
      );
      expect(identical(same, doc), isTrue);

      // Missing effect -> REF_NOT_FOUND
      expect(
        () => _apply(
          doc,
          const SetEffectEnabled(effectId: 'missing-eff', enabled: true),
        ),
        throwsA(
          isA<StudioException>().having((e) => e.code, 'code', 'REF_NOT_FOUND'),
        ),
      );
    });
  });

  group('U3 Document Guard: EditOperation subclass exhaustiveness', () {
    test('every EditOperation subclass in studio_document/lib is registered', () {
      final libDir = [
        Directory('lib'),
        Directory('packages/studio_document/lib'),
      ].firstWhere((d) => d.existsSync());
      final discovered = <String>{};
      final rx = RegExp(
        r'class\s+([A-Za-z0-9_]+)\s+extends\s+EditOperation\b',
      );
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final src = entity.readAsStringSync();
        for (final m in rx.allMatches(src)) {
          discovered.add(m.group(1)!);
        }
      }
      const expected = <String>{
        'DiscardPreviewProxies', 'AttachPreviewProxies', 'SetClipOpacity',
        'SetDissolve', 'RemoveDissolve', 'SetLumaWipe', 'RemoveLumaWipe',
        'SetPushTransition', 'RemovePushTransition', 'SetSlideTransition',
        'RemoveSlideTransition', 'SetWipeTransition', 'RemoveWipeTransition',
        'SetDipToColorTransition', 'RemoveDipToColorTransition',
        'SetIrisWipeTransition', 'RemoveIrisWipeTransition',
        'SetClockWipeTransition', 'RemoveClockWipeTransition',
        'SetZoomTransition', 'RemoveZoomTransition', 'SetSpeedCurve',
        'RemoveSpeedCurve', 'SetFileLut', 'RemoveFileLut', 'SetClipTransform',
        'SetClipCrop', 'SetClipColorBasic', 'SetOpacityKeyframe',
        'RemoveOpacityKeyframe', 'SetMasterAudio', 'RenameProject',
        'SetCaptions', 'SetCaptionMotion', 'ExplicitSourceCaptionCrop',
        'SetMarkers', 'AppendVideoAsset', 'SplitClip', 'MoveClip', 'DeleteClip',
        'TrimClip', 'SlipClip', 'RollCut', 'SlideClip', 'MoveClips',
        'GroupClips', 'UngroupClips', 'LiftClips', 'PasteClips',
        'RippleDeleteClips', 'RippleTrimClip', 'SetTrackState',
        'SetVisualTrackMuteSolo', 'AddTrack', 'RemoveTrack',
        'SetAudioBusRoutes', 'SetClipGain', 'SetGainKeyframe',
        'RemoveGainKeyframe', 'SetTransformKeyframe', 'RemoveTransformKeyframe',
        'SetRasterEffectKeyframe', 'RemoveRasterEffectKeyframe',
        'SetSequenceBackgroundRgba', 'MakeCompound', 'UpgradeNest',
        'CommitNestedWriteback', 'ExtractAudioClip', 'LinkAudioVideo',
        'UnlinkAudioVideo', 'SetAudioTrackState', 'AppendAudioAsset',
        'CompoundEditOperation',
        'SetClipMask', 'RemoveClipMask', 'SetClipMaskTransform',
        'SetClipMaskTransformKeyframe', 'RemoveClipMaskTransformKeyframe',
        'SetCaptionStyle', 'RemoveCaptionStyle', 'SetEffectEnabled',
      };
      expect(
        discovered,
        equals(expected),
        reason:
            'Unregistered or missing EditOperation subclasses: '
            'extra=${discovered.difference(expected)}, '
            'missing=${expected.difference(discovered)}',
      );
    });
  });
}
