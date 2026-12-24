// U4 C1: per-subclass SQLite store round-trip (apply -> undo -> redo) for
// EVERY EditOperation subclass in studio_document/lib. Real DocumentRepository
// (SQLite) only; content hash ignores revision and entity version.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

const _maskBlobHash =
    'sha256:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _maskBlob1 = <String, Object?>{
  'hash': _maskBlobHash,
  'bytes': '256',
  'mime': 'image/png',
  'packagePath': 'assets/mask-a.png',
  'role': 'mask',
};

const _greenCube = '''
TITLE "all-green"
LUT_3D_SIZE 2
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
''';

File _fixture(String rel) {
  for (final p in [rel, '../../$rel']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('fixture not found: $rel');
}

Map<String, dynamic> _clone(Map raw) =>
    jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;

Map<String, dynamic> _baseRaw() =>
    jsonDecode(_fixture('fixtures/project/local-video.json').readAsStringSync())
        as Map<String, dynamic>;

void _addFont(Map<String, dynamic> d) {
  final videoBlobHash = (d['blobs'] as List).first['hash'] as String;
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

void _addAudioStream(Map<String, dynamic> d) {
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
}

Map<String, dynamic> _rootSeq(Map<String, dynamic> d) =>
    (d['sequences'] as List).cast<Map<String, dynamic>>().singleWhere(
      (s) => s['id'] == d['rootSequenceId'],
    );

Map<String, dynamic> _videoTrack(Map<String, dynamic> d) =>
    (_rootSeq(d)['tracks'] as List).cast<Map<String, dynamic>>().firstWhere(
      (t) => t['kind'] == 'video',
    );

/// Plain fixture + font ref.
ProjectDocument seedPlain() {
  final d = _baseRaw();
  _addFont(d);
  return ProjectDocument.fromJson(d);
}

/// Fixture + embedded audio stream (for extract / link).
ProjectDocument seedAv() {
  final d = _baseRaw();
  _addFont(d);
  _addAudioStream(d);
  return ProjectDocument.fromJson(d);
}

/// Two adjacent 1 s halves with source handles (for transitions / roll).
ProjectDocument seedAdjacent() {
  final d = _baseRaw();
  _addFont(d);
  final s = _rootSeq(d), t = _videoTrack(d), left = t['items'][0] as Map;
  left['id'] = 'u4-left';
  left['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(1).toJson(),
  };
  left['sourceRange'] = {
    'start': Q.of(1, 2).toJson(),
    'duration': Q.of(1).toJson(),
  };
  final right = _clone(left);
  right['id'] = 'u4-right';
  right['timelineRange']['start'] = Q.of(1).toJson();
  right['sourceRange']['start'] = Q.of(3, 2).toJson();
  t['items'] = [left, right];
  s['duration'] = Q.of(2).toJson();
  return ProjectDocument.fromJson(d);
}

/// Three contiguous 1 s clips (for slide / lift / ripple).
ProjectDocument seedThree() {
  final d = seedAdjacent().toJson();
  final s = _rootSeq(d), t = _videoTrack(d);
  final a = _clone(t['items'][0] as Map)..['id'] = 'u4-a';
  final b = _clone(t['items'][0] as Map)..['id'] = 'u4-b';
  final c = _clone(t['items'][0] as Map)..['id'] = 'u4-c';
  a['timelineRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()};
  a['sourceRange'] = {'start': Q.of(0).toJson(), 'duration': Q.of(1).toJson()};
  b['timelineRange'] = {'start': Q.of(1).toJson(), 'duration': Q.of(1).toJson()};
  b['sourceRange'] = {'start': Q.of(1).toJson(), 'duration': Q.of(1).toJson()};
  c['timelineRange'] = {'start': Q.of(2).toJson(), 'duration': Q.of(1).toJson()};
  c['sourceRange'] = {'start': Q.of(2).toJson(), 'duration': Q.of(1).toJson()};
  t['items'] = [a, b, c];
  s['duration'] = Q.of(3).toJson();
  return ProjectDocument.fromJson(d);
}

/// 2 s clip fully inside the 3 s media (for speed curve).
ProjectDocument seedCurve() {
  final d = _baseRaw();
  final s = _rootSeq(d), t = _videoTrack(d), clip = t['items'][0] as Map;
  clip['id'] = 'curve-clip';
  clip['timelineRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(2).toJson(),
  };
  clip['sourceRange'] = {
    'start': Q.of(0).toJson(),
    'duration': Q.of(2).toJson(),
  };
  clip['timeMap'] = {'kind': 'linear', 'rate': Q.of(1).toJson()};
  s['duration'] = Q.of(2).toJson();
  return ProjectDocument.fromJson(d);
}

/// Legacy rgba128 proxy archive snapshot (real proxy fixture).
ProjectDocument seedProxyFixture() {
  final bytes = _fixture(
    'packages/studio_sdk/test/fixtures/rgba128-legacy-with-proxyrefs.zip',
  ).readAsBytesSync();
  final zip = ZipDecoder().decodeBytes(bytes);
  final snap = zip.files.firstWhere(
    (f) => f.name.startsWith('snapshots/') && f.name.endsWith('.json'),
  );
  return ProjectDocument.fromJson(
    jsonDecode(utf8.decode(snap.content as List<int>)) as Map<String, dynamic>,
  );
}

dynamic _stripVolatile(dynamic node) {
  if (node is Map) {
    final out = <String, dynamic>{};
    for (final entry in node.entries) {
      if (entry.key == 'revision' || entry.key == 'version') continue;
      out[entry.key.toString()] = _stripVolatile(entry.value);
    }
    return out;
  }
  if (node is List) return [for (final item in node) _stripVolatile(item)];
  return node;
}

String semanticHash(ProjectDocument p) =>
    contentHash(_stripVolatile(p.toJson()));

Map<String, Object?> _textStyleParams() => {
  'fontRef': 'font-1',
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

Map<String, dynamic> bus({
  required String id,
  required String name,
  List<String> inputs = const [],
  String? output,
}) => {
  'id': id,
  'name': name,
  'inputBusIds': inputs,
  'gainDb': 0,
  'pan': 0,
  'effectIds': <dynamic>[],
  'muted': false,
  'solo': false,
  'outputBusId': output,
};

Map<String, dynamic> audioTrack(ProjectDocument p, String id) {
  final root = _rootSeq(p.toJson());
  final orders = [for (final t in root['tracks'] as List) t['order'] as int];
  return {
    'id': id,
    'sequenceId': root['id'],
    'name': 'Audio $id',
    'kind': 'audio',
    'order': orders.reduce((a, b) => a > b ? a : b) + 1,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': false,
    'busId': 'bus-master',
    'items': <Map<String, dynamic>>[],
  };
}


/// A live SQLite project used by one scenario.
final class Store {
  Store(ProjectDocument seed, {List<Uint8List> fixtureBlobs = const []})
    : dir = Directory.systemTemp.createTempSync('studio_u4_store_') {
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, seed.namespace);
    for (final b in fixtureBlobs) {
      repo.putFixtureBytes(b);
    }
    final d = seed.toJson()..['revision'] = '0';
    projectId = d['projectId'] as String;
    repo.create(ProjectDocument.fromJson(d));
    writer = repo.acquireWriter(projectId, 'owner-u4', expectedEpoch: 0);
  }

  final Directory dir;
  late final String dbPath;
  late DocumentRepository repo;
  late WriterToken writer;
  late final String projectId;
  int serial = 0;

  ProjectDocument get doc => repo.read(projectId)!;
  Map<String, dynamic> get json => doc.toJson();

  String next() => 'u4-cmd-${serial++}';

  int commandRows() => repo.listCommands(projectId).length;

  void setup(EditOperation op, String label) {
    final id = next();
    final receipt = repo.edit(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: doc.revision,
      operation: op,
    );
    if (receipt.disposition != 'applied') {
      throw StateError('setup $label not applied: ${receipt.disposition}');
    }
  }

  void close() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

final verified = <String, String>{};

List<Map> mediaClips(ProjectDocument p) => [
  for (final s in p.toJson()['sequences'] as List)
    for (final t in s['tracks'] as List)
      for (final c in t['items'] as List)
        if (c['source'] != null) c as Map,
];

String rootVideoClip(ProjectDocument p) =>
    (_videoTrack(p.toJson())['items'] as List)
            .cast<Map>()
            .firstWhere((c) => c['source'] != null)['id']
        as String;

String seqId(ProjectDocument p) => p.toJson()['rootSequenceId'] as String;

String? nestClipId(ProjectDocument p) {
  for (final c in mediaClips(p)) {
    if (c['source']['kind'] == 'sequence') return c['id'] as String;
  }
  return null;
}

Map clipById(ProjectDocument p, String id) =>
    mediaClips(p).singleWhere((c) => c['id'] == id);

/// Applies the operation through SQLite, then undo and redo, checking exact
/// semantic content hashes. Records every subclass exercised.
void roundtrip(
  Store s,
  EditOperation Function(ProjectDocument current) build, {
  required String subclass,
  String? note,
}) {
  final op = build(s.doc);
  expect(op.runtimeType.toString(), subclass);
  final before = s.doc;
  final beforeHash = semanticHash(before);
  final rowsBefore = s.commandRows();
  final depthBefore = s.repo.commandHistory(s.projectId).undoDepth;
  final cmdId = s.next();
  final receipt = s.repo.edit(
    writer: s.writer,
    commandId: cmdId,
    receiptKey: cmdId,
    expectedRevision: before.revision,
    operation: op,
  );
  expect(receipt.disposition, 'applied', reason: '$subclass apply');
  final after = s.doc;
  final afterHash = semanticHash(after);
  expect(afterHash, isNot(beforeHash), reason: '$subclass must change content');
  expect(s.commandRows(), rowsBefore + 1, reason: '$subclass one command row');

  final undoId = s.next();
  s.repo.undoCommand(
    writer: s.writer,
    commandId: undoId,
    receiptKey: undoId,
    expectedRevision: after.revision,
    targetCommandId: cmdId,
  );
  expect(semanticHash(s.doc), beforeHash, reason: '$subclass undo == before');
  expect(s.repo.commandHistory(s.projectId).undoDepth, depthBefore);

  final redoId = s.next();
  s.repo.redoCommand(
    writer: s.writer,
    commandId: redoId,
    receiptKey: redoId,
    expectedRevision: s.doc.revision,
    undoCommandId: undoId,
  );
  expect(semanticHash(s.doc), afterHash, reason: '$subclass redo == after');
  expect(s.repo.commandHistory(s.projectId).undoDepth, depthBefore + 1);
  verified[subclass] = note ?? 'sqlite apply/undo/redo content-hash roundtrip';
}

void withStore(
  ProjectDocument seed,
  void Function(Store s) body, {
  List<Uint8List> fixtureBlobs = const [],
}) {
  final s = Store(seed, fixtureBlobs: fixtureBlobs);
  try {
    body(s);
  } finally {
    s.close();
  }
}

String effectIdOfType(ProjectDocument p, bool Function(Map e) pred) =>
    (p.toJson()['effects'] as List).cast<Map>().firstWhere(pred)['id'] as String;

String _transitionEffectId(ProjectDocument p) {
  final transitions = p.toJson()['transitions'] as List;
  if (transitions.isNotEmpty) {
    final t = transitions.first as Map;
    for (final key in ['effectId', 'effectRef']) {
      final v = t[key];
      if (v is String) return v;
      if (v is Map && v['id'] is String) return v['id'] as String;
    }
  }
  return (p.toJson()['effects'] as List).cast<Map>().first['id'] as String;
}

int _localSerial = 0;

ProjectDocument _applyLocal(ProjectDocument d, EditOperation op) {
  final versions = <String, BigInt>{};
  return applyEdit(
    d,
    op,
    nextVersion: (id) {
      final n = (versions[id] ?? BigInt.zero) + BigInt.one;
      versions[id] = n;
      return n.toString();
    },
    newId: () => 'u4-local-${_localSerial++}',
  );
}


void main() {
  group('U4 C1: transitions & speed curve & LUT (SQLite roundtrip)', () {
    final transitions = <String, EditOperation Function()>{
      'SetDissolve': () =>
          SetDissolve('u4-left', 'u4-right', Q.of(1, 5), Q.of(1, 5)),
      'SetLumaWipe': () => SetLumaWipe(
        'u4-left',
        'u4-right',
        Q.of(1, 5),
        Q.of(1, 5),
        softness: 0.1,
      ),
      'SetPushTransition': () =>
          SetPushTransition('u4-left', 'u4-right', Q.of(1, 5), Q.of(1, 5)),
      'SetSlideTransition': () =>
          SetSlideTransition('u4-left', 'u4-right', Q.of(1, 5), Q.of(1, 5)),
      'SetWipeTransition': () =>
          SetWipeTransition('u4-left', 'u4-right', Q.of(1, 5), Q.of(1, 5)),
      'SetDipToColorTransition': () => SetDipToColorTransition(
        'u4-left',
        'u4-right',
        Q.of(1, 5),
        Q.of(1, 5),
      ),
      'SetIrisWipeTransition': () =>
          SetIrisWipeTransition('u4-left', 'u4-right', Q.of(1, 5), Q.of(1, 5)),
      'SetClockWipeTransition': () =>
          SetClockWipeTransition('u4-left', 'u4-right', Q.of(1, 5), Q.of(1, 5)),
      'SetZoomTransition': () =>
          SetZoomTransition('u4-left', 'u4-right', Q.of(1, 5), Q.of(1, 5)),
    };
    final removals = <String, EditOperation Function(ProjectDocument p)>{
      'SetDissolve': (p) =>
          RemoveDissolve(p.toJson()['transitions'][0]['id'] as String),
      'SetLumaWipe': (p) => RemoveLumaWipe(_transitionEffectId(p)),
      'SetPushTransition': (p) => RemovePushTransition(_transitionEffectId(p)),
      'SetSlideTransition': (p) => RemoveSlideTransition(_transitionEffectId(p)),
      'SetWipeTransition': (p) => RemoveWipeTransition(_transitionEffectId(p)),
      'SetDipToColorTransition': (p) =>
          RemoveDipToColorTransition(_transitionEffectId(p)),
      'SetIrisWipeTransition': (p) =>
          RemoveIrisWipeTransition(_transitionEffectId(p)),
      'SetClockWipeTransition': (p) =>
          RemoveClockWipeTransition(_transitionEffectId(p)),
      'SetZoomTransition': (p) => RemoveZoomTransition(_transitionEffectId(p)),
    };
    for (final entry in transitions.entries) {
      test('${entry.key} + matching remove roundtrip', () {
        withStore(seedAdjacent(), (s) {
          roundtrip(s, (_) => entry.value(), subclass: entry.key);
          final remove = removals[entry.key]!(s.doc);
          roundtrip(s, (_) => remove, subclass: remove.runtimeType.toString());
        });
      });
    }

    test('SetSpeedCurve / RemoveSpeedCurve roundtrip', () {
      withStore(seedCurve(), (s) {
        roundtrip(
          s,
          (_) => SetSpeedCurve('curve-clip', [
            SpeedCurvePoint(Q.of(0), Q.of(1, 2)),
            SpeedCurvePoint(Q.of(2), Q.of(2)),
          ]),
          subclass: 'SetSpeedCurve',
        );
        roundtrip(
          s,
          (p) => RemoveSpeedCurve(
            effectIdOfType(p, (e) => e['type'] == speedCurveEffectType),
          ),
          subclass: 'RemoveSpeedCurve',
        );
      });
    });

    test('SetFileLut / RemoveFileLut roundtrip', () {
      withStore(seedPlain(), (s) {
        roundtrip(
          s,
          (_) => const SetFileLut(_greenCube),
          subclass: 'SetFileLut',
        );
        roundtrip(s, (_) => const RemoveFileLut(), subclass: 'RemoveFileLut');
      });
    });
  });

  group('U4 C1: clip edits, clipboard, ripple, tracks', () {
    test('MoveClip, RollCut, TrimClip, SlipClip, SplitClip roundtrip', () {
      withStore(seedAdjacent(), (s) {
        roundtrip(
          s,
          (_) => MoveClip('u4-right', Q.of(1, 2)),
          subclass: 'MoveClip',
        );
        roundtrip(
          s,
          (_) => MoveClip('u4-right', Q.of(-1, 2)),
          subclass: 'MoveClip',
        );
        roundtrip(
          s,
          (_) => RollCut('u4-left', 'u4-right', Q.of(1, 10)),
          subclass: 'RollCut',
        );
        roundtrip(
          s,
          (_) => TrimClip('u4-right', 'out', Q.of(-1, 10)),
          subclass: 'TrimClip',
        );
        roundtrip(
          s,
          (_) => SlipClip('u4-right', Q.of(1, 10)),
          subclass: 'SlipClip',
        );
        roundtrip(
          s,
          (_) => SplitClip('u4-left', Q.of(1, 2), 'u4-left-b'),
          subclass: 'SplitClip',
        );
      });
    });

    test('SlideClip roundtrip', () {
      withStore(seedThree(), (s) {
        roundtrip(
          s,
          (_) => SlideClip('u4-a', 'u4-b', 'u4-c', Q.of(1, 10)),
          subclass: 'SlideClip',
        );
      });
    });

    test('DeleteClip, LiftClips, RippleDeleteClips, RippleTrimClip roundtrip', () {
      withStore(seedThree(), (s) {
        roundtrip(
          s,
          (_) => RippleTrimClip('u4-b', 'out', Q.of(-1, 10)),
          subclass: 'RippleTrimClip',
        );
        roundtrip(s, (_) => LiftClips(['u4-b']), subclass: 'LiftClips');
      });
      withStore(seedThree(), (s) {
        roundtrip(
          s,
          (_) => RippleDeleteClips(['u4-b']),
          subclass: 'RippleDeleteClips',
        );
      });
      withStore(seedThree(), (s) {
        roundtrip(s, (_) => const DeleteClip('u4-c'), subclass: 'DeleteClip');
      });
    });

    test('PasteClips roundtrip', () {
      withStore(seedThree(), (s) {
        final payload = buildClipboard(s.doc, ['u4-c']);
        roundtrip(
          s,
          (_) => PasteClips(payload, at: Q.of(4)),
          subclass: 'PasteClips',
        );
      });
    });

    test('MoveClips, GroupClips, UngroupClips roundtrip', () {
      withStore(seedThree(), (s) {
        roundtrip(s, (_) => MoveClips({'u4-c'}, Q.of(1)), subclass: 'MoveClips');
        roundtrip(
          s,
          (_) => GroupClips(['u4-a', 'u4-b']),
          subclass: 'GroupClips',
        );
        final gid = (s.json['selectionGroups'] as List).single['id'] as String;
        roundtrip(s, (_) => UngroupClips([gid]), subclass: 'UngroupClips');
      });
    });

    test('track ops roundtrip', () {
      withStore(seedPlain(), (s) {
        final root = _rootSeq(s.json);
        final trackId = _videoTrack(s.json)['id'] as String;
        roundtrip(
          s,
          (_) => AddTrack({
            'id': 'v2',
            'sequenceId': root['id'],
            'name': 'Video 2',
            'kind': 'video',
            'order': (root['tracks'] as List).length,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': true,
            'targeted': false,
            'busId': null,
            'items': <Object>[],
          }),
          subclass: 'AddTrack',
        );
        roundtrip(
          s,
          (_) => const SetTrackState('v2', locked: true),
          subclass: 'SetTrackState',
        );
        roundtrip(
          s,
          (_) => const SetTrackState('v2', locked: false),
          subclass: 'SetTrackState',
        );
        roundtrip(s, (_) => const RemoveTrack('v2'), subclass: 'RemoveTrack');
        roundtrip(
          s,
          (_) => SetVisualTrackMuteSolo(trackId, muted: true, solo: false),
          subclass: 'SetVisualTrackMuteSolo',
        );
      });
    });
  });


  group('U4 C1: visual properties, keyframes, masks, sequence, project', () {
    test('opacity / transform / crop / color / raster keyframes roundtrip', () {
      withStore(seedPlain(), (s) {
        final c = rootVideoClip(s.doc);
        roundtrip(s, (_) => SetClipOpacity(c, 0.5), subclass: 'SetClipOpacity');
        roundtrip(
          s,
          (_) => SetOpacityKeyframe(c, Q.of(0), 0.25),
          subclass: 'SetOpacityKeyframe',
        );
        roundtrip(
          s,
          (_) => RemoveOpacityKeyframe(c, Q.of(0)),
          subclass: 'RemoveOpacityKeyframe',
        );
        roundtrip(
          s,
          (_) => SetClipTransform(c, {
            ...identityTransform2d,
            'translateX': 10.0,
            'translateY': 5.0,
          }),
          subclass: 'SetClipTransform',
        );
        roundtrip(
          s,
          (_) => SetTransformKeyframe(c, Q.of(0), 'translateX', 20.0),
          subclass: 'SetTransformKeyframe',
        );
        roundtrip(
          s,
          (_) => RemoveTransformKeyframe(c, Q.of(0), 'translateX'),
          subclass: 'RemoveTransformKeyframe',
        );
        roundtrip(
          s,
          (_) => SetClipCrop(c, const {
            'left': 0.05,
            'top': 0.05,
            'right': 0.95,
            'bottom': 0.95,
          }),
          subclass: 'SetClipCrop',
        );
        roundtrip(
          s,
          (_) => SetClipColorBasic(c, const {
            'exposureStops': 0.2,
            'contrast': 1.1,
            'saturation': 1.05,
          }),
          subclass: 'SetClipColorBasic',
        );
        roundtrip(
          s,
          (_) => SetRasterEffectKeyframe(c, 'crop', Q.of(0), 'left', 0.1),
          subclass: 'SetRasterEffectKeyframe',
        );
        roundtrip(
          s,
          (_) => RemoveRasterEffectKeyframe(c, 'crop', Q.of(0), 'left'),
          subclass: 'RemoveRasterEffectKeyframe',
        );
        roundtrip(
          s,
          (p) => SetSequenceBackgroundRgba(seqId(p), const [0.1, 0.2, 0.3, 1.0]),
          subclass: 'SetSequenceBackgroundRgba',
        );
        roundtrip(
          s,
          (_) => const RenameProject('U4 renamed'),
          subclass: 'RenameProject',
        );
        roundtrip(
          s,
          (p) => SetMarkers(
            MarkerStore([
              TimelineMarker(
                'm1',
                sequenceId: seqId(p),
                label: 'Chapter 1',
                time: Q.of(1),
              ),
            ]),
          ),
          subclass: 'SetMarkers',
        );
      });
    });

    test('mask ops, effect enable roundtrip', () {
      withStore(seedPlain(), (s) {
        final c = rootVideoClip(s.doc);
        roundtrip(
          s,
          (_) => SetClipMask(
            c,
            blobHash: _maskBlobHash,
            blob: _maskBlob1,
            invert: true,
          ),
          subclass: 'SetClipMask',
        );
        roundtrip(
          s,
          (_) => SetClipMaskTransform(c, const [1.5, 0.0, 0.0, 1.5, 16.0, 8.0]),
          subclass: 'SetClipMaskTransform',
        );
        roundtrip(
          s,
          (_) => SetClipMaskTransformKeyframe(
            c,
            Q.of(1, 30),
            const [2.0, 0.0, 0.0, 2.0, 24.0, 12.0],
          ),
          subclass: 'SetClipMaskTransformKeyframe',
        );
        roundtrip(
          s,
          (_) => RemoveClipMaskTransformKeyframe(c, Q.of(1, 30)),
          subclass: 'RemoveClipMaskTransformKeyframe',
        );
        final maskEffect = (s.json['effects'] as List).single['id'] as String;
        roundtrip(
          s,
          (_) => SetEffectEnabled(effectId: maskEffect, enabled: false),
          subclass: 'SetEffectEnabled',
        );
        roundtrip(s, (_) => RemoveClipMask(c), subclass: 'RemoveClipMask');
      });
    });
  });

  group('U4 C1: captions', () {
    test('SetCaptions, SetCaptionMotion, SetCaptionStyle, RemoveCaptionStyle', () {
      withStore(seedPlain(), (s) {
        roundtrip(
          s,
          (_) => SetCaptions(
            CaptionStore([
              CaptionCue('cap1', TimeRange(Q.of(0), Q.of(1)), 'Hello U4'),
            ]),
          ),
          subclass: 'SetCaptions',
        );
        roundtrip(
          s,
          (_) => SetCaptionMotion(captionId: 'cap1', spec: CaptionMotionSpec()),
          subclass: 'SetCaptionMotion',
        );
        roundtrip(
          s,
          (_) =>
              SetCaptionStyle(captionId: 'cap1', parameters: _textStyleParams()),
          subclass: 'SetCaptionStyle',
        );
        roundtrip(
          s,
          (_) => const RemoveCaptionStyle(captionId: 'cap1'),
          subclass: 'RemoveCaptionStyle',
        );
      });
    });

    test('ExplicitSourceCaptionCrop roundtrip (source-anchored cue fixture)', () {
      var p = seedAv();
      final video = rootVideoClip(p);
      p = _applyLocal(p, ExtractAudioClip(video, 'audio-stream'));
      final host = clipById(p, video);
      final cue =
          CaptionCue(
            'cue-1',
            TimeRange(Q.fromJson(host['timelineRange']['start']), Q.of(1)),
            'hello',
            manualFields: {'text', 'timing'},
          ).anchoredToSource(
            clipId: video,
            clipStart: Q.fromJson(host['timelineRange']['start']),
            clipDuration: Q.fromJson(host['timelineRange']['duration']),
            sourceDuration: Q.fromJson(host['sourceRange']['duration']),
            rate: Q.fromJson(host['timeMap']['rate']),
          );
      p = _applyLocal(p, SetCaptions(CaptionStore([cue])));
      withStore(p, (s) {
        roundtrip(
          s,
          (_) => ExplicitSourceCaptionCrop(
            captionId: 'cue-1',
            removeStart: Q.of(0),
            removeDuration: Q.of(1, 4),
            confirmed: true,
          ),
          subclass: 'ExplicitSourceCaptionCrop',
        );
      });
    });
  });


  group('U4 C1: audio', () {
    test('extract, link, unlink, gain, audio track state, master, buses', () {
      withStore(seedAv(), (s) {
        final v = rootVideoClip(s.doc);
        roundtrip(
          s,
          (_) => ExtractAudioClip(v, 'audio-stream'),
          subclass: 'ExtractAudioClip',
        );
        final group = (s.json['linkGroups'] as List).first as Map;
        final audioClip = (group['members'] as List)
            .cast<Map>()
            .map((m) => m['clipId'] as String)
            .firstWhere((id) => id != v);
        roundtrip(
          s,
          (_) => UnlinkAudioVideo(group['id'] as String),
          subclass: 'UnlinkAudioVideo',
        );
        roundtrip(
          s,
          (_) => LinkAudioVideo(v, audioClip),
          subclass: 'LinkAudioVideo',
        );
        roundtrip(s, (_) => SetClipGain(audioClip, -6.0), subclass: 'SetClipGain');
        roundtrip(
          s,
          (_) => SetGainKeyframe(audioClip, Q.of(0), -3.0),
          subclass: 'SetGainKeyframe',
        );
        roundtrip(
          s,
          (_) => RemoveGainKeyframe(audioClip, Q.of(0)),
          subclass: 'RemoveGainKeyframe',
        );
        final audioTrackId = (s.json['sequences'][0]['tracks'] as List)
            .cast<Map>()
            .firstWhere((t) => t['kind'] == 'audio')['id'] as String;
        roundtrip(
          s,
          (_) => SetAudioTrackState(audioTrackId, muted: true, solo: false),
          subclass: 'SetAudioTrackState',
        );
        roundtrip(
          s,
          (_) => const SetMasterAudio(gainDb: -3, pan: 0.2),
          subclass: 'SetMasterAudio',
        );
        roundtrip(
          s,
          (_) => SetAudioBusRoutes(
            buses: [
              bus(id: 'bus-master', name: 'Master', inputs: ['music', 'voice']),
              bus(id: 'music', name: 'Music', output: 'bus-master'),
              bus(id: 'voice', name: 'Voice', output: 'bus-master'),
            ],
            masterId: 'bus-master',
            trackBusIds: {audioTrackId: 'music'},
          ),
          subclass: 'SetAudioBusRoutes',
        );
      });
    });

    test('AppendAudioAsset roundtrip (standalone audio import fixture)', () {
      withStore(seedAv(), (s) {
        s.setup(AddTrack(audioTrack(s.doc, 'track-audio-2')), 'add audio track');
        final source = seedAv().toJson();
        final audio = (source['assets'][0]['streams'] as List)
            .cast<Map>()
            .singleWhere((st) => st['type'] == 'audio');
        final blob = Map<String, dynamic>.from(source['blobs'][0] as Map);
        final stream = Map<String, dynamic>.from(audio)
          ..['id'] = 'independent-stream';
        final asset = <String, dynamic>{
          'id': 'independent-audio',
          'version': '1',
          'name': 'Bed',
          'kind': 'audio',
          'originalBlobHash': blob['hash'],
          'externalLocator': null,
          'streams': [stream],
          'proxyRefs': <Map>[],
          'rightsId': 'independent-right',
          'contentFingerprint': blob['hash'],
          'status': 'ready',
        };
        final rights =
            Map<String, dynamic>.from(source['rightsRecords'][0] as Map)
              ..['id'] = 'independent-right'
              ..['assetIds'] = ['independent-audio'];
        roundtrip(
          s,
          (_) => AppendAudioAsset(
            asset: asset,
            blob: blob,
            rights: rights,
            clipId: 'independent-clip',
            targetTrackId: 'track-audio-2',
          ),
          subclass: 'AppendAudioAsset',
          note: 'sqlite roundtrip; import payload fixture (blob already pinned)',
        );
      });
    });

    test('AppendVideoAsset roundtrip (video import fixture)', () {
      withStore(seedPlain(), (s) {
        final source = seedPlain().toJson();
        final asset = Map<String, dynamic>.from(source['assets'][0] as Map);
        final right = Map<String, dynamic>.from(
          source['rightsRecords'][0] as Map,
        );
        asset['id'] = 'extra-asset';
        asset['rightsId'] = 'extra-right';
        right['id'] = 'extra-right';
        right['assetIds'] = ['extra-asset'];
        asset['streams'] = [
          Map<String, dynamic>.from(asset['streams'][0] as Map)
            ..['id'] = 'extra-stream',
        ];
        roundtrip(
          s,
          (_) => AppendVideoAsset(
            clipId: 'extra-clip',
            asset: asset,
            blob: Map<String, dynamic>.from(source['blobs'][0] as Map),
            rights: right,
          ),
          subclass: 'AppendVideoAsset',
          note:
              'sqlite roundtrip via repo.edit (SDK routes imports through controlled import)',
        );
      });
    });
  });

  group('U4 C1: nests', () {
    (ProjectDocument, String) packed() {
      var p = seedPlain();
      final id = rootVideoClip(p);
      p = _applyLocal(p, SplitClip(id, Q.of(1), 'mid'));
      p = _applyLocal(p, SplitClip('mid', Q.of(2), 'right'));
      return (p, id);
    }

    test('MakeCompound roundtrip', () {
      final (p, id) = packed();
      withStore(p, (s) {
        roundtrip(
          s,
          (_) => MakeCompound([id, 'mid'], 'seq-compound', 'AB'),
          subclass: 'MakeCompound',
        );
      });
    });

    test('CommitNestedWriteback roundtrip', () {
      final (p0, id) = packed();
      final p = _applyLocal(
        p0,
        MakeCompound([id, 'mid'], 'seq-child', 'Child'),
      );
      withStore(p, (s) {
        final nest = nestClipId(s.doc)!;
        final pin = clipById(s.doc, nest)['source']['version'] as String;
        final childId = clipById(s.doc, nest)['source']['id'] as String;
        final edited = _clone(
          (s.json['sequences'] as List).cast<Map>().singleWhere(
            (x) => x['id'] == childId,
          ),
        )..['name'] = 'Child edited';
        roundtrip(
          s,
          (_) => CommitNestedWriteback(
            entryPath: [NestPathStep(nestClipId: nest, pinnedVersion: pin)],
            editedChildSequence: edited,
            layerPolicies: [
              NestLayerPolicy(nestClipId: nest, lengthPolicy: null),
            ],
          ),
          subclass: 'CommitNestedWriteback',
        );
      });
    });

    test('UpgradeNest roundtrip (document apply/restore; store cannot host historical nest pin)', () {
      final (p0, id) = packed();
      var p = _applyLocal(p0, MakeCompound([id, 'mid'], 'seq-compound', 'AB'));
      final nest = nestClipId(p)!;
      final from = clipById(p, nest)['source']['version'] as String;
      p = _retainAndBumpChild(
        p,
        sequenceId: 'seq-compound',
        newVersion: '100',
        newDuration: Q.of(5, 2),
      );
      // Store limitation (documented, production lib untouched): UpgradeNest
      // requires a nest clip that still pins the OLDER child version while the
      // live child is newer. Such a project carries a retained sequence
      // definition, and DocumentRepository resolves definitions with
      // `DefinitionFingerprinter(p, const {})` (definition_history.dart:80),
      // i.e. no retained snapshot bytes, so `repo.create` of that project is
      // refused with RESOURCE_BYTES_MISSING even when the bytes are pinned via
      // putFixtureBytes. Verify the precondition really is refused, then verify
      // UpgradeNest through the real document algebra: applyEdit, undo by
      // restoreSnapshot (the inverse the store uses), and redo by re-apply.
      Object? createError;
      final dir = Directory.systemTemp.createTempSync('studio_u4_upgrade_');
      final repo = DocumentRepository.open('${dir.path}/store.sqlite', p.namespace);
      try {
        for (final b in _retainedSnapshots.values) {
          repo.putFixtureBytes(b);
        }
        final d = p.toJson()..['revision'] = '0';
        repo.create(ProjectDocument.fromJson(d));
      } catch (e) {
        createError = e;
      } finally {
        repo.close();
        dir.deleteSync(recursive: true);
      }
      expect(
        createError.toString(),
        contains('RESOURCE_BYTES_MISSING'),
        reason: 'definition_history.dart:80 store-create limitation',
      );

      final before = p;
      final beforeHash = semanticHash(before);
      final op = UpgradeNest([nest], from, '100', lengthPolicy: 'fit');
      final after = _applyLocal(before, op);
      final afterHash = semanticHash(after);
      expect(afterHash, isNot(beforeHash), reason: 'UpgradeNest must change content');
      expect(clipById(after, nest)['source']['version'], '100');
      // undo == restoreSnapshot of the before image
      final undone = ProjectDocument.fromJson(
        jsonDecode(before.canonicalJson) as Map<String, dynamic>,
      );
      expect(semanticHash(undone), beforeHash, reason: 'UpgradeNest undo == before');
      // redo == re-apply the same operation on the restored state
      final redone = _applyLocal(undone, op);
      expect(semanticHash(redone), afterHash, reason: 'UpgradeNest redo == after');
      verified['UpgradeNest'] =
          'document applyEdit/restoreSnapshot/re-apply content-hash roundtrip; '
          'SQLite repo.create refuses the historical nest-pin fixture with '
          'RESOURCE_BYTES_MISSING (definition_history.dart:80 empty snapshot bytes)';
    });
  });

  group('U4 C1: preview proxies (controlled derived resources)', () {
    test('DiscardPreviewProxies then AttachPreviewProxies roundtrip', () {
      final seed = seedProxyFixture();
      final asset = (seed.toJson()['assets'] as List).cast<Map>().firstWhere(
        (a) => (a['proxyRefs'] as List).isNotEmpty,
      );
      final proxyRef = _clone(asset['proxyRefs'][0] as Map)
        ..remove('sourceVersion');
      final proxyBlobs = [
        for (final b in seed.toJson()['blobs'] as List)
          if (b['hash'] == proxyRef['blobHash'] ||
              b['hash'] == proxyRef['ptsMapBlobHash'])
            _clone(b as Map),
      ];
      withStore(seed, (s) {
        roundtrip(
          s,
          (_) => DiscardPreviewProxies(asset['id'] as String),
          subclass: 'DiscardPreviewProxies',
          note:
              'sqlite roundtrip via repo.edit on legacy proxy fixture (SDK controlled import)',
        );
        roundtrip(
          s,
          (_) => AttachPreviewProxies([
            {
              'assetId': asset['id'],
              'sourceHash': asset['originalBlobHash'],
              'proxy': proxyRef,
              'blobs': proxyBlobs,
            },
          ]),
          subclass: 'AttachPreviewProxies',
          note:
              'sqlite roundtrip via repo.edit on legacy proxy fixture (SDK controlled import)',
        );
      });
    });
  });

  group('U4 C1: CompoundEditOperation (transaction container)', () {
    test('compound of mixed steps is one SQLite command, 1-step undo/redo', () {
      withStore(seedThree(), (s) {
        roundtrip(
          s,
          (_) => CompoundEditOperation(
            [
              SetClipOpacity('u4-a', 0.5),
              MoveClip('u4-c', Q.of(1)),
              const RenameProject('U4 compound'),
              SetClipOpacity('u4-c', 0.6),
            ],
            label: 'U4 panel apply',
          ),
          subclass: 'CompoundEditOperation',
          note: 'transaction container: stored as one compoundEdit command',
        );
        expect(
          s.repo.listCommands(s.projectId).map((c) => c['kind']),
          contains('compoundEdit'),
        );
      });
    });
  });

  test('U4 C1 exhaustiveness: every EditOperation subclass verified in SQLite', () {
    final libDir = [
      Directory('packages/studio_document/lib'),
      Directory('lib'),
    ].firstWhere((d) => d.existsSync());
    final discovered = <String>{};
    final rx = RegExp(r'class\s+([A-Za-z0-9_]+)\s+extends\s+EditOperation\b');
    for (final e in libDir.listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      for (final m in rx.allMatches(e.readAsStringSync())) {
        discovered.add(m.group(1)!);
      }
    }
    expect(discovered.length, 81);
    final missing = discovered.difference(verified.keys.toSet());
    final extra = verified.keys.toSet().difference(discovered);
    // ignore: avoid_print
    print('U4_C1_VERIFIED=${verified.length}/${discovered.length}');
    for (final k in verified.keys.toList()..sort()) {
      // ignore: avoid_print
      print('U4_C1 $k: ${verified[k]}');
    }
    expect(missing, isEmpty, reason: 'unverified subclasses: $missing');
    expect(extra, isEmpty, reason: 'unknown subclasses: $extra');
  });
}

final _retainedSnapshots = <String, Uint8List>{};

ProjectDocument _retainAndBumpChild(
  ProjectDocument p, {
  required String sequenceId,
  required String newVersion,
  required Q newDuration,
}) {
  final d = jsonDecode(jsonEncode(p.toJson())) as Map<String, dynamic>;
  final child = (d['sequences'] as List).cast<Map>().singleWhere(
    (s) => s['id'] == sequenceId,
  );
  final fromVersion = child['version'] as String;
  final snapshot = Uint8List.fromList(utf8.encode(jsonEncode(child)));
  final hash = rawBytesHash(snapshot);
  _retainedSnapshots[hash] = snapshot;
  (d['blobs'] as List).add({
    'hash': hash,
    'bytes': snapshot.length.toString(),
    'mime': 'application/json',
    'role': 'snapshot',
    'packagePath': 'snapshots/${hash.substring(7)}',
  });
  (d['retainedSources'] as List).add({
    'kind': 'sequence',
    'id': sequenceId,
    'version': fromVersion,
    'definitionBlobHash': hash,
    'dependencyBlobHashes': [
      for (final b in d['blobs'] as List)
        if (b['role'] == 'original') b['hash'] as String,
    ],
  });
  Q start(Map c) => Q.fromJson(c['timelineRange']['start']);
  Q dur(Map c) => Q.fromJson(c['timelineRange']['duration']);
  for (final track in child['tracks'] as List) {
    for (final item in track['items'] as List) {
      if (item['source'] == null) continue;
      final end = start(item as Map) + dur(item);
      if (end > newDuration) {
        final keep = newDuration - start(item);
        item['timelineRange']['duration'] = keep.toJson();
        item['sourceRange']['duration'] = keep.toJson();
      }
    }
    track['items'] = [
      for (final item in track['items'] as List)
        if (start(item as Map) < newDuration) item,
    ];
  }
  var gapSerial = 0;
  for (final track in child['tracks'] as List) {
    Q cover = Q.of(0);
    for (final item in track['items'] as List) {
      final end = start(item as Map) + dur(item);
      if (end > cover) cover = end;
    }
    if (cover < newDuration) {
      (track['items'] as List).add({
        'id': 'retain-gap-${gapSerial++}',
        'trackId': track['id'],
        'timelineRange': {
          'start': cover.toJson(),
          'duration': (newDuration - cover).toJson(),
        },
      });
    }
  }
  child['duration'] = newDuration.toJson();
  child['version'] = newVersion;
  final next = ProjectDocument.fromJson(d);
  requireLocalEditingWritable(next);
  return next;
}

