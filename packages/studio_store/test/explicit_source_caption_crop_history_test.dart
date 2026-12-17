import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_store/studio_store.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

int _serial = 0;
ProjectDocument change(ProjectDocument p, EditOperation op) {
  var max = 0;
  void scan(dynamic v) {
    if (v is Map) {
      if (v['version'] is String) {
        final n = int.tryParse(v['version']);
        if (n != null && n > max) max = n;
      }
      for (final c in v.values) {
        scan(c);
      }
    } else if (v is List) {
      for (final c in v) {
        scan(c);
      }
    }
  }

  scan(p.toJson());
  final allocations = <String, String>{};
  return applyEdit(
    p,
    op,
    nextVersion: (id) => allocations.putIfAbsent(id, () => '${++max}'),
    newId: () => 'setup-${_serial++}',
  );
}

ProjectDocument avFixture() {
  final d = jsonDecode(
    File('fixtures/project/local-video.json').readAsStringSync(),
  ) as Map<String, dynamic>;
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
  return ProjectDocument.fromJson(d);
}

List<Map> media(ProjectDocument p) => [
  for (final t in p.toJson()['sequences'][0]['tracks'])
    for (final c in t['items'])
      if (c['source'] != null) c as Map,
];

Map clipOf(ProjectDocument p, String id) =>
    media(p).singleWhere((c) => c['id'] == id);

Map cueOf(ProjectDocument p, [String id = 'cue-1']) =>
    (p.toJson()['captions'] as List).cast<Map>().singleWhere(
      (c) => c['id'] == id,
    );

List<String> captionIds(ProjectDocument p) => [
  for (final c in p.toJson()['captions'] as List) c['id'] as String,
];

String content(ProjectDocument p) =>
    contentHash(p.toJson()..remove('revision'));

String sidecar(ProjectDocument p, CaptionFormat format) {
  final cues = (p.toJson()['captions'] as List)
      .map(
        (c) => CaptionCue.fromProjectJson(Map<String, dynamic>.from(c as Map)),
      )
      .toList();
  return CaptionFormats.export(
    CaptionStore(cues),
    format,
    fontPolicy: format == CaptionFormat.ass
        ? AssFontLayoutPolicy(
            requestedFontFamily: 'Noto Sans',
            availableFontFamilies: {'Noto Sans'},
          )
        : null,
  ).text;
}

(ProjectDocument, String) sourceCue({Q? duration}) {
  var p = avFixture();
  final video = media(p).single['id'] as String;
  p = change(p, ExtractAudioClip(video, 'audio-stream'));
  final host = clipOf(p, video);
  final cue =
      CaptionCue(
        'cue-1',
        TimeRange(
          Q.fromJson(host['timelineRange']['start']),
          duration ?? Q.of(1),
        ),
        'hello',
        manualFields: {'text', 'timing'},
      ).anchoredToSource(
        clipId: video,
        clipStart: Q.fromJson(host['timelineRange']['start']),
        clipDuration: Q.fromJson(host['timelineRange']['duration']),
        sourceDuration: Q.fromJson(host['sourceRange']['duration']),
        rate: Q.fromJson(host['timeMap']['rate']),
      );
  return (change(p, SetCaptions(CaptionStore([cue]))), video);
}

ProjectDocument absoluteCue() {
  var p = avFixture();
  final video = media(p).single['id'] as String;
  p = change(p, ExtractAudioClip(video, 'audio-stream'));
  return change(
    p,
    SetCaptions(
      CaptionStore([
        CaptionCue('cue-abs', TimeRange(Q.of(0), Q.of(1, 2)), 'plain'),
      ]),
    ),
  );
}

class Harness {
  Harness(ProjectDocument p) {
    dir = Directory.systemTemp.createTempSync('crop-history-');
    path = '${dir.path}/project.db';
    repo = DocumentRepository.open(path, p.namespace);
    repo.create(p);
    writer = repo.acquireWriter(p.projectId, 'owner', expectedEpoch: 0);
    projectId = p.projectId;
    db = sqlite3.open(path);
  }
  late final Directory dir;
  late final String path;
  late final DocumentRepository repo;
  late final WriterToken writer;
  late final String projectId;
  late final Database db;

  ProjectDocument get current => repo.read(projectId)!;
  int get commandRows =>
      db.select('SELECT count(*) n FROM commands').single['n'] as int;
  int get undoDepth => repo.commandHistory(projectId).undoDepth;

  CommitReceipt edit(EditOperation op) {
    final id = 'cmd-${_serial++}';
    return repo.edit(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: current.revision,
      operation: op,
    );
  }

  // Same repository call StudioWorkspace.undo makes after reading
  // commandHistory(_activeProjectId).undoCommandId.
  CommitReceipt undo() {
    final id = 'undo-${_serial++}';
    return repo.undoCommand(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: current.revision,
      targetCommandId: repo.commandHistory(projectId).undoCommandId!,
    );
  }

  List<Map<String, dynamic>> payloads() => [
    for (final r in db.select(
      'SELECT payload_json FROM commands ORDER BY rowid',
    ))
      jsonDecode(r['payload_json'] as String) as Map<String, dynamic>,
  ];

  void close() {
    db.dispose();
    dir.deleteSync(recursive: true);
  }
}

ExplicitSourceCaptionCrop op(
  Q start,
  Q duration, {
  String id = 'cue-1',
  bool confirmed = true,
}) => ExplicitSourceCaptionCrop(
  captionId: id,
  removeStart: start,
  removeDuration: duration,
  confirmed: confirmed,
);

void expectCueRestored(ProjectDocument p) {
  expect(captionIds(p), ['cue-1']);
  final cue = cueOf(p);
  expect(cue['text'], 'hello');
  expect(cue['anchor']['kind'], 'source');
  expect(Q.fromJson(cue['anchor']['range']['start']), Q.of(0));
  expect(Q.fromJson(cue['anchor']['range']['duration']), Q.of(1));
  expect(Q.fromJson(cue['timelineRange']['start']), Q.of(0));
  expect(Q.fromJson(cue['timelineRange']['duration']), Q.of(1));
}

void main() {
  Harness? h;
  tearDown(() {
    h?.close();
    h = null;
  });

  int depth() => h!.undoDepth;
  int rows() => h!.commandRows;

  test('start trim: one command recorded, payload kept, SDK-path undo restores the cue', () {
    final (p, _) = sourceCue();
    h = Harness(p);
    final before = content(h!.current);
    final d0 = depth(), r0 = rows();
    final receipt = h!.edit(op(Q.of(0), Q.of(1, 4)));
    expect(receipt.disposition, 'applied');
    expect(depth(), d0 + 1);
    expect(rows(), r0 + 1);
    final cue = cueOf(h!.current);
    expect(Q.fromJson(cue['anchor']['range']['start']), Q.of(1, 4));
    expect(Q.fromJson(cue['anchor']['range']['duration']), Q.of(3, 4));
    final payload = h!.payloads().last;
    expect(payload, {
      'kind': 'explicitSourceCaptionCrop',
      'captionId': 'cue-1',
      'removeStart': Q.of(0).toJson(),
      'removeDuration': Q.of(1, 4).toJson(),
      'confirmed': true,
    });
    h!.undo();
    expect(content(h!.current), before);
    expectCueRestored(h!.current);
    expect(captionIds(h!.current), ['cue-1']);
    expect(Q.fromJson(cueOf(h!.current)['anchor']['range']['start']), Q.of(0));
    expect(
      Q.fromJson(cueOf(h!.current)['anchor']['range']['duration']),
      Q.of(1),
    );
  });

  test('end trim: one command recorded, undo restores the cue', () {
    final (p, _) = sourceCue();
    h = Harness(p);
    final before = content(h!.current);
    final d0 = depth();
    h!.edit(op(Q.of(3, 4), Q.of(1, 4)));
    expect(depth(), d0 + 1);
    expect(
      Q.fromJson(cueOf(h!.current)['anchor']['range']['duration']),
      Q.of(3, 4),
    );
    expect(Q.fromJson(cueOf(h!.current)['anchor']['range']['start']), Q.of(0));
    h!.undo();
    expect(content(h!.current), before);
    expectCueRestored(h!.current);
  });

  test('split: one command recorded, undo removes the right new id', () {
    final (p, _) = sourceCue();
    h = Harness(p);
    final before = content(h!.current);
    final d0 = depth();
    h!.edit(op(Q.of(1, 4), Q.of(1, 4)));
    expect(depth(), d0 + 1);
    expect(captionIds(h!.current).length, 2);
    final right = captionIds(h!.current).last;
    expect(right, isNot('cue-1'));
    h!.undo();
    expect(captionIds(h!.current), ['cue-1']);
    expect(captionIds(h!.current), isNot(contains(right)));
    expect(content(h!.current), before);
    expectCueRestored(h!.current);
  });

  test('whole-window removal deletes the cue; undo restores it', () {
    final (p, _) = sourceCue();
    h = Harness(p);
    final before = content(h!.current);
    final d0 = depth();
    h!.edit(op(Q.of(0), Q.of(1)));
    expect(depth(), d0 + 1);
    expect(captionIds(h!.current), isEmpty);
    h!.undo();
    expect(captionIds(h!.current), ['cue-1']);
    expect(content(h!.current), before);
    expectCueRestored(h!.current);
  });

  void expectRefusedNoCommand(void Function() run) {
    final before = content(h!.current);
    final d0 = depth(), r0 = rows();
    run();
    expect(depth(), d0);
    expect(rows(), r0);
    expect(content(h!.current), before);
  }

  test('refusals without a code record no command', () {
    final (p, _) = sourceCue();
    h = Harness(p);
    expectRefusedNoCommand(() {
      final r = h!.edit(op(Q.of(0), Q.of(1, 4), confirmed: false));
      expect(r.disposition, 'noDocumentChange');
    });
    expectRefusedNoCommand(() {
      final r = h!.edit(op(Q.of(2), Q.of(1, 2)));
      expect(r.disposition, 'noDocumentChange');
    });
  });

  test('a caption that is not source-anchored records no command', () {
    h = Harness(absoluteCue());
    expectRefusedNoCommand(() {
      final r = h!.edit(op(Q.of(0), Q.of(1, 4), id: 'cue-abs'));
      expect(r.disposition, 'noDocumentChange');
    });
  });

  test('coded refusals throw and record no command', () {
    final (p, _) = sourceCue();
    h = Harness(p);
    expectRefusedNoCommand(() {
      expect(
        () => h!.edit(op(Q.of(0), Q.of(1, 4), id: 'missing')),
        code('REF_NOT_FOUND'),
      );
    });
    expectRefusedNoCommand(() {
      expect(() => h!.edit(op(Q.of(0), Q.of(0))), code('INVALID_TIME_RANGE'));
    });
  });

  test(
    'locked caption track refuses with FIELD_LOCKED and records no command',
    () {
      final (p, _) = sourceCue();
      final d = p.toJson();
      for (final t in d['sequences'][0]['tracks'] as List) {
        if (t['kind'] == 'caption') t['locked'] = true;
      }
      h = Harness(ProjectDocument.fromJson(d));
      expectRefusedNoCommand(() {
        expect(() => h!.edit(op(Q.of(0), Q.of(1, 4))), code('FIELD_LOCKED'));
      });
    },
  );

  test('sidecars SRT/VTT/ASS return to the pre-crop export after undo', () {
    final (p, _) = sourceCue();
    h = Harness(p);
    final before = {
      for (final f in CaptionFormat.values) f: sidecar(h!.current, f),
    };
    h!.edit(op(Q.of(1, 4), Q.of(1, 4)));
    final cropped = {
      for (final f in CaptionFormat.values) f: sidecar(h!.current, f),
    };
    expect(cropped[CaptionFormat.srt], isNot(before[CaptionFormat.srt]));
    h!.undo();
    for (final f in CaptionFormat.values) {
      expect(sidecar(h!.current, f), before[f]);
    }
  });

  test('ordinary interval edit still refuses uncovering a source cue', () {
    final (base, _) = sourceCue(duration: Q.of(2));
    expect(
      () => change(
        base,
        RippleDeleteClips(const [], range: TimeRange(Q.of(1), Q.of(1))),
      ),
      code('ANCHOR_OUT_OF_RANGE'),
    );
  });
}
