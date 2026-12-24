// Slice U8b PanelPreviewSession latency benchmark (cloud Linux CPU only).
// Uses the exact same seed100() project and 50-op panelOps sequence as
// packages/studio_store/tool/u4_undo_redo_benchmark_20261224.dart (runB4),
// without modifying the official U4 benchmark tool.
//
// Usage (from repo root):
//   dart run packages/studio_document/tool/u8b_preview_session_benchmark_20261225.dart [--warmup=5] [--samples=50] [--out=FILE]
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:studio_document/studio_document.dart';

Map<String, dynamic> _baseRaw() =>
    jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
        as Map<String, dynamic>;

dynamic _clone(dynamic v) => jsonDecode(jsonEncode(v));

/// 100 clips: 2 video tracks x 25 clips + 2 audio tracks x 25 clips (identical to U4 seed100).
ProjectDocument seed100() {
  final d = _baseRaw()..['revision'] = '0';
  final seq = (d['sequences'] as List).first as Map<String, dynamic>;
  final vt = (seq['tracks'] as List).first as Map<String, dynamic>;
  final clip = _clone((vt['items'] as List).first) as Map<String, dynamic>;
  List<Map<String, dynamic>> clips(
    String prefix,
    String trackId, {
    String? stream,
  }) => [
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
            : (Map<String, dynamic>.from(clip['source'] as Map)
                ..['streamId'] = stream),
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

String semanticHash(ProjectDocument p) =>
    contentHash(_stripVolatile(p.toJson()));

List<String> clipIds(ProjectDocument p, {String? kind}) => [
  for (final t in p.toJson()['sequences'][0]['tracks'] as List)
    if (kind == null || t['kind'] == kind)
      for (final c in t['items'] as List) c['id'] as String,
];

List<EditOperation> panelOps(ProjectDocument p, int count) {
  final video = clipIds(p, kind: 'video');
  return [
    for (var i = 0; i < count; i++)
      SetClipOpacity(video[i % video.length], 0.1 + ((i * 3) % 85) / 100),
  ];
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

String _cpu() {
  try {
    for (final l in File('/proc/cpuinfo').readAsLinesSync()) {
      if (l.startsWith('model name')) return l.split(':').last.trim();
    }
  } catch (_) {}
  return 'unknown';
}

void main(List<String> args) {
  var warmup = 5;
  var samples = 50;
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

  final seed = seed100();
  final video = clipIds(seed, kind: 'video');
  // Match runB4 pre-state: 1 applied opacity edit on video[0] before panel opens.
  var preGen = 0;
  final before = applyEdit(
    seed,
    SetClipOpacity(video[0], 0.5),
    newId: () => 'pre-${preGen++}',
    nextVersion: (_) => '${10 + preGen}',
  );
  final ops = panelOps(seed, 50);
  final h0 = semanticHash(before);

  // Reference sequential applyEdit result for byte-level parity verification
  var refGen = 0;
  var refFinal = before;
  for (final op in ops) {
    refFinal = applyEdit(
      refFinal,
      op,
      newId: () => 'preview-${refGen++}',
      nextVersion: (_) => '${1000 + refGen}',
    );
  }
  final refFinalCanonical = refFinal.canonicalJson;

  final pureCancelUs = <int>[];
  final materializeCancelUs = <int>[];
  var pureOk = true;
  var materializeOk = true;

  // Row A: B-4-session (preview x 50 + cancel)
  for (var run = 0; run < warmup + samples; run++) {
    final measure = run >= warmup;
    final us = timed(() {
      final session = PanelPreviewSession.open(before);
      var gen = 0;
      for (final op in ops) {
        session.previewStep(
          op,
          newId: () => 'preview-${gen++}',
          nextVersion: (_) => '${1000 + gen}',
        );
      }
      final restored = session.cancel();
      if (!identical(restored, before) || semanticHash(restored) != h0) {
        pureOk = false;
      }
    });
    if (measure) pureCancelUs.add(us);
  }

  // Row B: B-4-session (preview x 50 + 1x materialize + cancel)
  for (var run = 0; run < warmup + samples; run++) {
    final measure = run >= warmup;
    final us = timed(() {
      final session = PanelPreviewSession.open(before);
      var gen = 0;
      for (final op in ops) {
        session.previewStep(
          op,
          newId: () => 'preview-${gen++}',
          nextVersion: (_) => '${1000 + gen}',
        );
      }
      final mat = session.materialize();
      if (mat.canonicalJson != refFinalCanonical) {
        materializeOk = false;
      }
      final restored = session.cancel();
      if (!identical(restored, before) || semanticHash(restored) != h0) {
        materializeOk = false;
      }
    });
    if (measure) materializeCancelUs.add(us);
  }

  final report = <String, Object?>{
    'environment': {
      'cpu': _cpu(),
      'cores': Platform.numberOfProcessors,
      'dart': Platform.version,
      'os': Platform.operatingSystemVersion,
      'scope': 'cloud Linux CPU only',
    },
    'warmupRuns': warmup,
    'sampleRuns': samples,
    'B4_session_preview50_cancel': {
      'scenario': 'B-4-session (preview x 50 + cancel)',
      'timing': stats(pureCancelUs),
      'baselineRestoredAndExact': pureOk,
    },
    'B4_session_preview50_materialize_cancel': {
      'scenario': 'B-4-session (preview x 50 + 1x materialize + cancel)',
      'timing': stats(materializeCancelUs),
      'baselineRestoredAndMaterializeByteParity': materializeOk,
    },
  };

  final json = const JsonEncoder.withIndent('  ').convert(report);
  if (out != null) File(out).writeAsStringSync(json);
  stdout.writeln(json);
}
