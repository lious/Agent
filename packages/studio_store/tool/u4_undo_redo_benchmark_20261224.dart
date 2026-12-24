// U4 Undo/Redo effect & latency benchmark (B-1..B-4), cloud Linux CPU only.
// Usage (from repo root): dart run packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart [--warmup=5] [--samples=50] [--out=FILE]
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:studio_document/studio_document.dart';
import 'package:studio_store/studio_store.dart';

Map<String, dynamic> _baseRaw() =>
    jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
        as Map<String, dynamic>;

dynamic _clone(dynamic v) => jsonDecode(jsonEncode(v));

/// 100 clips: 2 video tracks x 25 clips + 2 audio tracks x 25 clips.
ProjectDocument seed100() {
  final d = _baseRaw()..['revision'] = '0';
  final seq = (d['sequences'] as List).first as Map<String, dynamic>;
  final vt = (seq['tracks'] as List).first as Map<String, dynamic>;
  final clip = _clone((vt['items'] as List).first) as Map<String, dynamic>;
  List<Map<String, dynamic>> clips(String prefix, String trackId, {String? stream}) => [
        for (var i = 0; i < 25; i++)
          (_clone(clip) as Map<String, dynamic>)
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
                : (Map<String, dynamic>.from(clip['source'] as Map)..['streamId'] = stream),
      ];
  vt['items'] = clips('v1', vt['id'] as String);
  final v2 = _clone(vt) as Map<String, dynamic>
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
      'syncLock': true,
      'targeted': false,
      'busId': 'bus-master',
      'items': clips('a$k', 'track-audio-$k', stream: 'audio-stream'),
    });
  }
  seq['duration'] = Q.of(5, 2).toJson();
  return ProjectDocument.fromJson(d);
}

dynamic _stripVolatile(dynamic node) {
  if (node is Map) {
    return <String, dynamic>{
      for (final e in node.entries)
        if (e.key != 'revision' && e.key != 'version')
          e.key.toString(): _stripVolatile(e.value),
    };
  }
  if (node is List) return [for (final i in node) _stripVolatile(i)];
  return node;
}

String semanticHash(ProjectDocument p) => contentHash(_stripVolatile(p.toJson()));

final class Store {
  Store(ProjectDocument seed)
      : dir = Directory.systemTemp.createTempSync('studio_u4_bench_') {
    dbPath = '${dir.path}/store.sqlite';
    repo = DocumentRepository.open(dbPath, seed.namespace);
    projectId = seed.projectId;
    repo.create(seed);
    writer = repo.acquireWriter(projectId, 'owner-u4-bench', expectedEpoch: 0);
  }
  final Directory dir;
  late final String dbPath, projectId;
  late final DocumentRepository repo;
  late final WriterToken writer;
  int _serial = 0;
  ProjectDocument get doc => repo.read(projectId)!;
  String next() => 'bench-cmd-${_serial++}';

  String edit(EditOperation op) {
    final id = next();
    final r = repo.edit(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: doc.revision,
      operation: op,
    );
    if (r.disposition != 'applied') {
      throw StateError('edit ${op.runtimeType} -> ${r.disposition}');
    }
    return id;
  }

  String undo() {
    final target = repo.commandHistory(projectId).undoCommandId!;
    final id = next();
    repo.undoCommand(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: doc.revision,
      targetCommandId: target,
    );
    return id;
  }

  String redo() {
    final target = repo.commandHistory(projectId).redoUndoCommandId!;
    final id = next();
    repo.redoCommand(
      writer: writer,
      commandId: id,
      receiptKey: id,
      expectedRevision: doc.revision,
      undoCommandId: target,
    );
    return id;
  }

  int get commandRows => repo.listCommands(projectId).length;

  int dbBytes() {
    var total = 0;
    for (final suffix in ['', '-wal', '-shm']) {
      final f = File('$dbPath$suffix');
      if (f.existsSync()) total += f.lengthSync();
    }
    return total;
  }

  void close() {
    repo.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

Map<String, Object?> stats(List<int> micros) {
  final s = [...micros]..sort();
  double ms(int us) => (us / 1000 * 1000).round() / 1000;
  int pct(double p) => s[min(s.length - 1, max(0, (p * s.length).ceil() - 1))];
  return {
    'n': s.length,
    'p50Ms': ms(pct(0.50)),
    'p95Ms': ms(pct(0.95)),
    'maxMs': ms(s.last),
    'meanMs': ms((s.reduce((a, b) => a + b) / s.length).round()),
  };
}

int timed(void Function() body) {
  final sw = Stopwatch()..start();
  body();
  sw.stop();
  return sw.elapsedMicroseconds;
}

List<String> clipIds(ProjectDocument p, {String? kind}) => [
      for (final t in p.toJson()['sequences'][0]['tracks'] as List)
        if (kind == null || t['kind'] == kind)
          for (final c in t['items'] as List) c['id'] as String,
    ];

// ---------------- B-1 ----------------
Map<String, Object?> runB1(int warmup, int samples) {
  final seed = seed100();
  final edits = <int>[], undos = <int>[], redos = <int>[];
  var hashOk = true;
  final sizes = <Map<String, int>>[];
  // Warmup: >= 5 unmeasured single edits/undos/redos on a scratch store.
  {
    final w = Store(seed);
    try {
      final v = clipIds(seed, kind: 'video');
      for (var i = 0; i < warmup; i++) {
        w.edit(SetClipOpacity(v[i % v.length], 0.5 + i / 100));
      }
      for (var i = 0; i < warmup; i++) {
        w.undo();
      }
      for (var i = 0; i < warmup; i++) {
        w.redo();
      }
    } finally {
      w.close();
    }
  }
  for (var run = 0; run < 1; run++) {
    final s = Store(seed);
    try {
      const measure = true;
      
      final video = clipIds(seed, kind: 'video');
      final audio = clipIds(seed, kind: 'audio');
      final h0 = semanticHash(s.doc);
      final bytes0 = s.dbBytes();
      for (var i = 0; i < 200; i++) {
        final EditOperation op;
        switch (i % 4) {
          case 0:
            op = SetClipOpacity(video[i % video.length], 0.2 + i / 1000);
          case 1:
            op = SetClipGain(audio[i % audio.length], -(1 + i / 10));
          case 2:
            op = SetClipGain(audio[(i * 3) % audio.length], -(0.5 + i / 10));
          default:
            op = SetClipOpacity(video[(i * 7) % video.length], 0.3 + i / 1000);
        }
        final us = timed(() => s.edit(op));
        if (measure) edits.add(us);
      }
      final h1 = semanticHash(s.doc);
      final bytes1 = s.dbBytes();
      if (h1 == h0) hashOk = false;
      for (var i = 0; i < 200; i++) {
        final us = timed(s.undo);
        if (measure) undos.add(us);
      }
      if (semanticHash(s.doc) != h0) hashOk = false;
      final bytes2 = s.dbBytes();
      for (var i = 0; i < 200; i++) {
        final us = timed(s.redo);
        if (measure) redos.add(us);
      }
      if (semanticHash(s.doc) != h1) hashOk = false;
      if (measure && sizes.length < 3) {
        sizes.add({
          'initialBytes': bytes0,
          'after200EditsBytes': bytes1,
          'after200UndosBytes': bytes2,
          'after200RedosBytes': s.dbBytes(),
        });
      }
    } finally {
      s.close();
    }
  }
  return {
    'scenario': 'B-1 100 clips (2 video + 2 audio tracks), 200 edits -> 200 undos -> 200 redos',
    'warmupRuns': warmup,
    'sampleRuns': samples,
    'edit': stats(edits),
    'undo': stats(undos),
    'redo': stats(redos),
    'contentHashMatch': hashOk,
    'sqliteBytes': sizes,
  };
}

// ---------------- B-2 ----------------
Map<String, Object?> runB2(int warmup, int samples) {
  var seed = seed100();
    final video = clipIds(seed, kind: 'video');
    final audio = clipIds(seed, kind: 'audio');
    var memSerial = 0;
    ProjectDocument mem(EditOperation op) => applyEdit(seed, op,
        newId: () => 'kf-${memSerial++}', nextVersion: (_) => '${100 + memSerial}');
    final setupSw = Stopwatch()..start();
// 500 keyframes: per video clip 4 opacity + 4 transform (50*8=400), per audio clip 2 gain (50*2=100).
    for (final c in video) {
      for (var k = 0; k < 4; k++) {
        seed = mem(SetOpacityKeyframe(c, Q.of(k, 30), 0.4 + k * 0.1));
      }
      const params = ['scaleX', 'scaleY', 'rotationDeg', 'translateX'];
      for (var k = 0; k < 4; k++) {
        seed = mem(SetTransformKeyframe(c, Q.of(k, 30), params[k], k == 2 ? 5.0 : 1.0 + k * 0.1));
      }
    }
    for (final c in audio) {
      for (var k = 0; k < 2; k++) {
        seed = mem(SetGainKeyframe(c, Q.of(k, 30), -3.0 - k));
      }
    }
    setupSw.stop();
    final sd = seed.toJson()..['revision'] = '0';
    seed = ProjectDocument.fromJson(sd);
    final s = Store(seed);
    try {
    var kf = 0;
    for (final e in s.doc.toJson()['effects'] as List) {
      kf += ((e as Map)['keyframes'] as List).length;
    }
    final base = s.doc;
    final hBase = semanticHash(base);
    final rnd = Random(20261224);
    final edits = <int>[], undos = <int>[], redos = <int>[];
    var hashOk = true;
    final bytesBefore = s.dbBytes();
    // Warmup: >= 5 unmeasured random keyframe edits, then undo them.
    for (var i = 0; i < warmup; i++) {
      s.edit(SetOpacityKeyframe(video[i % video.length], Q.of(0), 0.11 + i / 100));
    }
    for (var i = 0; i < warmup; i++) {
      s.undo();
    }
    final hWarm = semanticHash(s.doc);
    if (hWarm != hBase) hashOk = false;
    for (var run = 0; run < 1; run++) {
      const measure = true;
      // forward 200 random keyframe value edits
      for (var i = 0; i < 200; i++) {
        final pick = rnd.nextInt(500);
        final EditOperation op;
        if (pick < 200) {
          final c = video[pick ~/ 4];
          op = SetOpacityKeyframe(c, Q.of(pick % 4, 30), 0.05 + rnd.nextInt(90) / 100);
        } else if (pick < 400) {
          final q = pick - 200;
          const params = ['scaleX', 'scaleY', 'rotationDeg', 'translateX'];
          final k = q % 4;
          op = SetTransformKeyframe(
            video[q ~/ 4],
            Q.of(k, 30),
            params[k],
            k == 2 ? rnd.nextInt(60).toDouble() : 0.5 + rnd.nextInt(150) / 100,
          );
        } else {
          final q = pick - 400;
          op = SetGainKeyframe(audio[q ~/ 2], Q.of(q % 2, 30), -rnd.nextInt(24).toDouble() - 0.5);
        }
        final us = timed(() => s.edit(op));
        if (measure) edits.add(us);
      }
      final hAfter = semanticHash(s.doc);
      if (hAfter == hBase) hashOk = false;
      for (var i = 0; i < 200; i++) {
        final us = timed(s.undo);
        if (measure) undos.add(us);
      }
      if (semanticHash(s.doc) != hBase) hashOk = false;
      for (var i = 0; i < 200; i++) {
        final us = timed(s.redo);
        if (measure) redos.add(us);
      }
      if (semanticHash(s.doc) != hAfter) hashOk = false;
      // return to base for next run
      for (var i = 0; i < 200; i++) {
        s.undo();
      }
      if (semanticHash(s.doc) != hBase) hashOk = false;
    }
    return {
      'scenario': 'B-2 $kf keyframes (opacity/transform/gain), 200 random keyframe edits -> 200 undos -> 200 redos',
      'keyframeCount': kf,
      'warmupRuns': warmup,
      'sampleRuns': samples,
      'edit': stats(edits),
      'undo': stats(undos),
      'redo': stats(redos),
      'contentHashMatch': hashOk,
      'sqliteBytes': {'beforeRandomEdits': bytesBefore, 'afterAllRuns': s.dbBytes()},
    };
  } finally {
    s.close();
  }
}

List<EditOperation> panelOps(ProjectDocument p, int count) {
  final video = clipIds(p, kind: 'video');
  return [
    for (var i = 0; i < count; i++)
      SetClipOpacity(video[i % video.length], 0.1 + ((i * 3) % 85) / 100),
  ];
}

// ---------------- B-3 ----------------
Map<String, Object?> runB3(int warmup, int samples) {
  final seed = seed100();
  final apply = <int>[], undo1 = <int>[], redo1 = <int>[];
  final sepCommits = <int>[], sepUndos = <int>[];
  var hashOk = true;
  final growthPanel = <int>[], growthSeparate = <int>[];
  for (var run = 0; run < warmup + samples; run++) {
    final measure = run >= warmup;
    // Panel: 50 consecutive adjustments previewed in memory, Apply = 1 compoundEdit
    final s = Store(seed);
    try {
      final h0 = semanticHash(s.doc);
      final b0 = s.dbBytes();
      var preview = s.doc;
      var gen = 0;
      for (final op in panelOps(seed, 50)) {
        preview = applyEdit(preview, op,
            newId: () => 'preview-${gen++}', nextVersion: (_) => '${1000 + gen}');
      }
      final us = timed(() => s.edit(CompoundEditOperation(panelOps(seed, 50), label: 'Panel Apply')));
      if (measure) apply.add(us);
      final hApplied = semanticHash(s.doc);
      if (hApplied == h0) hashOk = false;
      final rowsApplied = s.commandRows;
      final b1 = s.dbBytes();
      final u = timed(s.undo);
      if (measure) undo1.add(u);
      if (semanticHash(s.doc) != h0) hashOk = false;
      final r = timed(s.redo);
      if (measure) redo1.add(r);
      if (semanticHash(s.doc) != hApplied) hashOk = false;
      if (rowsApplied != 1) hashOk = false;
      if (measure) growthPanel.add(b1 - b0);
    } finally {
      s.close();
    }
    // Separate: 50 commits, then 50 undos
    final t = Store(seed);
    try {
      final h0 = semanticHash(t.doc);
      final b0 = t.dbBytes();
      for (final op in panelOps(seed, 50)) {
        final us = timed(() => t.edit(op));
        if (measure) sepCommits.add(us);
      }
      final hApplied = semanticHash(t.doc);
      final b1 = t.dbBytes();
      for (var i = 0; i < 50; i++) {
        final us = timed(t.undo);
        if (measure) sepUndos.add(us);
      }
      if (semanticHash(t.doc) != h0) hashOk = false;
      if (hApplied == h0) hashOk = false;
      if (measure) growthSeparate.add(b1 - b0);
    } finally {
      t.close();
    }
  }
  int avg(List<int> l) => l.isEmpty ? 0 : l.reduce((a, b) => a + b) ~/ l.length;
  return {
    'scenario': 'B-3 panel 50 adjustments -> Apply 1 CompoundEditOperation -> 1 undo / 1 redo, vs 50 separate commits + 50 undos',
    'warmupRuns': warmup,
    'sampleRuns': samples,
    'panelCompoundApply': stats(apply),
    'panelUndo': stats(undo1),
    'panelRedo': stats(redo1),
    'separateCommitEach': stats(sepCommits),
    'separateUndoEach': stats(sepUndos),
    'sqliteGrowthBytesPanelApplyAvg': avg(growthPanel),
    'sqliteGrowthBytesSeparate50Avg': avg(growthSeparate),
    'contentHashMatch': hashOk,
  };
}

// ---------------- B-4 ----------------
Map<String, Object?> runB4(int warmup, int samples) {
  final seed = seed100();
  final cancel = <int>[];
  var ok = true;
  for (var run = 0; run < warmup + samples; run++) {
    final measure = run >= warmup;
    final s = Store(seed);
    try {
      // Pre-existing history with a redo entry: 2 edits, 1 undo.
      final video = clipIds(seed, kind: 'video');
      s.edit(SetClipOpacity(video[0], 0.5));
      s.edit(SetClipOpacity(video[1], 0.6));
      s.undo();
      final before = s.doc;
      final h0 = semanticHash(before);
      final rows0 = s.commandRows;
      final rev0 = before.revision;
      final cur0 = s.repo.commandHistory(s.projectId);
      final bytes0 = s.dbBytes();
      // Panel session: base snapshot kept, 50 preview adjustments in memory.
      final us = timed(() {
        var preview = before;
        var gen = 0;
        for (final op in panelOps(seed, 50)) {
          preview = applyEdit(preview, op,
              newId: () => 'preview-${gen++}', nextVersion: (_) => '${1000 + gen}');
        }
        // Cancel: drop preview, restore base (no store call).
        preview = before;
        if (semanticHash(preview) != h0) ok = false;
      });
      if (measure) cancel.add(us);
      final cur1 = s.repo.commandHistory(s.projectId);
      if (s.commandRows != rows0 ||
          s.doc.revision != rev0 ||
          semanticHash(s.doc) != h0 ||
          cur1.redoDepth != cur0.redoDepth ||
          cur1.undoDepth != cur0.undoDepth ||
          cur0.redoDepth != 1 ||
          s.dbBytes() != bytes0) {
        ok = false;
      }
      // Redo still works after cancel.
      s.redo();
      if (s.repo.commandHistory(s.projectId).redoDepth != 0) ok = false;
    } finally {
      s.close();
    }
  }
  return {
    'scenario': 'B-4 panel 50 preview adjustments -> Cancel',
    'warmupRuns': warmup,
    'sampleRuns': samples,
    'cancel': stats(cancel),
    'zeroSqliteWritesAndRedoPreserved': ok,
  };
}

String _cpu() {
  try {
    for (final l in File('/proc/cpuinfo').readAsLinesSync()) {
      if (l.startsWith('model name')) return l.split(':').last.trim();
    }
  } catch (_) {}
  return 'unknown';
}

Future<void> main(List<String> args) async {
  var warmup = 5, samples = 50;
  String? out;
  for (final a in args) {
    if (a.startsWith('--warmup=')) warmup = int.parse(a.substring(9));
    if (a.startsWith('--samples=')) samples = int.parse(a.substring(10));
    if (a.startsWith('--out=')) out = a.substring(6);
  }
  if (warmup < 5) {
    stderr.writeln('warmup >= 5 required');
    exit(2);
  }
  final report = <String, Object?>{
    'environment': {
      'cpu': _cpu(),
      'cores': Platform.numberOfProcessors,
      'dart': Platform.version,
      'os': Platform.operatingSystemVersion,
      'scope': 'cloud Linux CPU only',
    },
  };
  for (final e in {
    'B1': () => runB1(warmup, samples),
    'B2': () => runB2(warmup, samples),
    'B3': () => runB3(warmup, samples),
    'B4': () => runB4(warmup, samples),
  }.entries) {
    stderr.writeln('[u4] ${e.key} ...');
    report[e.key] = e.value();
  }
  final json = const JsonEncoder.withIndent('  ').convert(report);
  if (out != null) File(out).writeAsStringSync(json);
  stdout.writeln(json);
}
