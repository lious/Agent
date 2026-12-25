import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

const zeroFingerprint =
    'sha256:0000000000000000000000000000000000000000000000000000000000000000';
const otherFingerprint =
    'sha256:1111111111111111111111111111111111111111111111111111111111111111';

const videoAssetId = 'asset-placeholder-clip-v1';
const videoStreamId = '$videoAssetId-video';
const videoRightId = 'right-placeholder-clip-v1';
const audioAssetId = 'asset-placeholder-clip-a1';
const audioStreamId = '$audioAssetId-audio';
const audioRightId = 'right-placeholder-clip-a1';
const videoClipId = 'clip-v1';
const audioClipId = 'clip-a1';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

/// Fail-closed: either local admission refuses with FEATURE_NOT_IMPLEMENTED,
/// or the project schema / semantic validation refuses the document outright.
final Matcher refused = throwsA(isA<StudioException>());

Map<String, dynamic> _fixture() {
  // Resolve whether the runner starts in the package dir or the repo root.
  final file = [
    '../../fixtures/project/local-video.json',
    'fixtures/project/local-video.json',
  ].map(File.new).firstWhere((f) => f.existsSync());
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

Map<String, dynamic> _stream(String id, String type) => {
  'id': id,
  'type': type,
  'codec': 'unknown',
  'profile': null,
  'timeBase': Q.of(1, type == 'audio' ? 48000 : 1000000).toJson(),
  'startPTS': '0',
  'duration': Q.of(12).toJson(),
  'variableFrameRate': false,
  'rotationDeg': 0,
  'nominalFrameRate': null,
  'width': null,
  'height': null,
  'pixelFormat': null,
  'color': null,
  'sampleRate': type == 'audio' ? 48000 : null,
  'channels': type == 'audio' ? 1 : null,
  'channelLayout': type == 'audio' ? 'unknown' : null,
};

Map<String, dynamic> _placeholderAsset(
  String id,
  String kind,
  String rightsId,
  String streamId,
) => {
  'id': id,
  'version': '1',
  'name': id,
  'kind': kind,
  'originalBlobHash': null,
  'externalLocator': null,
  'contentFingerprint': zeroFingerprint,
  'proxyRefs': <Object?>[],
  'rightsId': rightsId,
  'status': 'missing',
  'streams': [_stream(streamId, kind)],
};

Map<String, dynamic> _placeholderRight(String id, String assetId) => {
  'id': id,
  'kind': 'license',
  'holder': 'unknown',
  'statement': 'Timeline placeholder metadata only; no physical media bytes or commercial rights admitted.',
  'assetIds': [assetId],
  'allowedUses': <Object?>[],
  'territories': <Object?>[],
  'expiresAt': null,
  'evidenceBlobHash': null,
  'consentId': null,
  'providerTermsRef': null,
  'verified': false,
};

Map<String, dynamic> _clip(
  Map template,
  String id,
  String trackId,
  String assetId,
  String streamId,
) => {
  ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
  'id': id,
  'trackId': trackId,
  'source': {
    'kind': 'asset',
    'id': assetId,
    'version': '1',
    'streamId': streamId,
  },
};

/// Honest missing placeholder project: one video placeholder clip and one
/// audio placeholder clip, no blobs at all.
Map<String, dynamic> placeholderJson() {
  final d = _fixture();
  final seq = d['sequences'][0] as Map<String, dynamic>;
  final vTrack = seq['tracks'][0] as Map<String, dynamic>;
  final template = (vTrack['items'] as List).first as Map;
  vTrack['items'] = [
    _clip(
      template,
      videoClipId,
      vTrack['id'] as String,
      videoAssetId,
      videoStreamId,
    ),
  ];
  final aTrack = jsonDecode(jsonEncode(vTrack)) as Map<String, dynamic>;
  aTrack['id'] = 'track-audio-placeholder';
  aTrack['kind'] = 'audio';
  aTrack['order'] = 1;
  aTrack['busId'] = 'bus-master';
  aTrack['items'] = [
    _clip(
      template,
      audioClipId,
      'track-audio-placeholder',
      audioAssetId,
      audioStreamId,
    ),
  ];
  seq['tracks'] = [vTrack, aTrack];
  d['blobs'] = <Object?>[];
  d['assets'] = [
    _placeholderAsset(videoAssetId, 'video', videoRightId, videoStreamId),
    _placeholderAsset(audioAssetId, 'audio', audioRightId, audioStreamId),
  ];
  d['rightsRecords'] = [
    _placeholderRight(videoRightId, videoAssetId),
    _placeholderRight(audioRightId, audioAssetId),
  ];
  return d;
}

Map<String, dynamic> _asset(Map<String, dynamic> d, String id) =>
    (d['assets'] as List).cast<Map<String, dynamic>>().firstWhere(
      (a) => a['id'] == id,
    );

Map<String, dynamic> _right(Map<String, dynamic> d, String id) =>
    (d['rightsRecords'] as List).cast<Map<String, dynamic>>().firstWhere(
      (r) => r['id'] == id,
    );

void _dropClipsReferencing(Map<String, dynamic> d, String assetId) {
  for (final t in d['sequences'][0]['tracks'] as List) {
    t['items'] = [
      for (final c in t['items'] as List)
        if (c['source']?['id'] != assetId) c,
    ];
  }
}

int _ids = 0;
ProjectDocument _apply(ProjectDocument p, EditOperation op) => applyEdit(
  p,
  op,
  nextVersion: (_) => '${1000 + _ids}',
  newId: () => 'ag2-new-${_ids++}',
);

List<Map<String, dynamic>> _items(ProjectDocument p, String kind) {
  final d = p.toJson();
  return [
    for (final s in d['sequences'] as List)
      for (final t in s['tracks'] as List)
        if (t['kind'] == kind)
          for (final c in t['items'] as List)
            if (c['source'] != null) c as Map<String, dynamic>,
  ];
}

void main() {
  group('Slice AG2 honest missing placeholder local admission', () {
    test(
      'D1: placeholders meeting all 7 invariants admit structural edits',
      () {
        final p = ProjectDocument.fromJson(placeholderJson());
        expect(() => requireLocalEditingWritable(p), returnsNormally);
        final assets = p.toJson()['assets'] as List;
        for (final a in assets) {
          expect(a['status'], 'missing');
          expect(a['originalBlobHash'], isNull);
        }

        final split = _apply(
          p,
          SplitClip(videoClipId, Q.of(1), 'clip-v1-right'),
        );
        expect(
          _items(split, 'video').map((c) => c['id']),
          contains('clip-v1-right'),
        );

        final deleted = _apply(p, const DeleteClip(videoClipId));
        expect(
          _items(deleted, 'video').map((c) => c['id']),
          isNot(contains(videoClipId)),
        );

        final rippled = _apply(p, RippleDeleteClips([videoClipId]));
        expect(
          _items(rippled, 'video').map((c) => c['id']),
          isNot(contains(videoClipId)),
        );

        final trimmed = _apply(p, TrimClip(videoClipId, 'out', Q.of(-1)));
        final trimmedClip = _items(
          trimmed,
          'video',
        ).firstWhere((c) => c['id'] == videoClipId);
        expect(
          Q.fromJson(
            Map<String, dynamic>.from(
              trimmedClip['timelineRange']['duration'] as Map,
            ),
          ),
          Q.of(2),
        );

        final gained = _apply(p, const SetClipGain(audioClipId, -6));
        expect(gained.toJson()['effects'], isNotEmpty);
      },
    );

    test('D2: breaking any one invariant stays fail-closed', () {
      final mutations = <String, void Function(Map<String, dynamic>)>{
        'non-placeholder id': (d) {
          _asset(d, videoAssetId)['id'] = 'asset-other-clip-v1';
          _right(d, videoRightId)['assetIds'] = ['asset-other-clip-v1'];
          for (final t in d['sequences'][0]['tracks'] as List) {
            for (final c in t['items'] as List) {
              if (c['source']?['id'] == videoAssetId) {
                c['source']['id'] = 'asset-other-clip-v1';
              }
            }
          }
        },
        'non-zero fingerprint': (d) {
          _asset(d, videoAssetId)['contentFingerprint'] = otherFingerprint;
        },
        'non-null originalBlobHash': (d) {
          _asset(d, videoAssetId)['originalBlobHash'] = otherFingerprint;
        },
        'non-null externalLocator': (d) {
          _asset(d, videoAssetId)['externalLocator'] = 'locator-ag2';
        },
        'non-empty proxyRefs': (d) {
          _asset(d, videoAssetId)['proxyRefs'] = [
            {'blobHash': otherFingerprint, 'ptsMapBlobHash': otherFingerprint},
          ];
        },
        'rights verified true': (d) {
          _right(d, videoRightId)['verified'] = true;
        },
        'quarantined status': (d) {
          _asset(d, videoAssetId)['status'] = 'quarantined';
        },
        'offline status': (d) {
          _asset(d, videoAssetId)['status'] = 'offline';
        },
        'audio placeholder non-zero fingerprint': (d) {
          _asset(d, audioAssetId)['contentFingerprint'] = otherFingerprint;
        },
      };
      mutations.forEach((name, mutate) {
        final d = placeholderJson();
        mutate(d);
        expect(
          () => requireLocalEditingWritable(ProjectDocument.fromJson(d)),
          refused,
          reason: name,
        );
      });

      // A plain missing asset that is otherwise identical but lacks the
      // placeholder prefix is refused by admission itself.
      final plain = placeholderJson();
      mutations['non-placeholder id']!(plain);
      expect(
        () => requireLocalEditingWritable(ProjectDocument.fromJson(plain)),
        code('FEATURE_NOT_IMPLEMENTED'),
      );
      final verified = placeholderJson();
      mutations['rights verified true']!(verified);
      expect(
        () => requireLocalEditingWritable(ProjectDocument.fromJson(verified)),
        code('FEATURE_NOT_IMPLEMENTED'),
      );
    });

    test('D3: kind, rights binding and stream checks still apply', () {
      final ready = ProjectDocument.fromJson(_fixture());
      expect(() => requireLocalEditingWritable(ready), returnsNormally);

      final videoNoVideo = placeholderJson();
      _dropClipsReferencing(videoNoVideo, videoAssetId);
      _asset(videoNoVideo, videoAssetId)['streams'] = [
        _stream(videoStreamId, 'audio'),
      ];
      expect(
        () =>
            requireLocalEditingWritable(ProjectDocument.fromJson(videoNoVideo)),
        code('VIDEO_STREAM_REQUIRED'),
      );

      final audioNoAudio = placeholderJson();
      _dropClipsReferencing(audioNoAudio, audioAssetId);
      _asset(audioNoAudio, audioAssetId)['streams'] = [
        _stream(audioStreamId, 'video'),
      ];
      expect(
        () =>
            requireLocalEditingWritable(ProjectDocument.fromJson(audioNoAudio)),
        code('AUDIO_STREAM_REQUIRED'),
      );

      final rightsMismatch = placeholderJson();
      _right(rightsMismatch, videoRightId)['assetIds'] = <Object?>[];
      expect(
        () => requireLocalEditingWritable(
          ProjectDocument.fromJson(rightsMismatch),
        ),
        code('RIGHTS_REFERENCE_MISMATCH'),
      );

      final badDuration = placeholderJson();
      (_asset(badDuration, videoAssetId)['streams'] as List)[0]['duration'] = Q
          .of(0)
          .toJson();
      expect(
        () =>
            requireLocalEditingWritable(ProjectDocument.fromJson(badDuration)),
        refused,
      );

      final readyMissingBlob = _fixture();
      readyMissingBlob['blobs'] = <Object?>[];
      expect(
        () => requireLocalEditingWritable(
          ProjectDocument.fromJson(readyMissingBlob),
        ),
        refused,
      );
    });
  });
}
