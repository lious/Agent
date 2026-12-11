import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart' hide Namespace;

/// Task 13 program-audio matrix: monitor prepareProgramAudio mix.f32
/// ↔ exportVideo pre-AAC program PCM (temp studio-offline-audio-*/mix.f32
/// captured during export; no product side-effect file beside destination).
/// AAC decode is not consistency evidence. Does not claim preview=export.

String? _lib() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  return File(rebuilt).existsSync() ? rebuilt : null;
}

const _inputMp4 =
    '/workspace/studio-preview-export-consistency-v6-code/artifacts/local-video/input.mp4';

final _rows = <String>[];
void _row(String name, String result, String note) {
  _rows.add('| $name | $result | $note |');
  // ignore: avoid_print
  print('AUDIO_MATRIX: $name => $result · $note');
}

void _rewrite(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads',
      [doc.hash, doc.canonicalJson],
    );
    db.execute('UPDATE project_heads SET snapshot_hash=?', [doc.hash]);
  } finally {
    db.dispose();
  }
}

Future<File> _avClip(
  Directory root,
  String name, {
  String color = 'red',
  String size = '160x90',
  int seconds = 1,
  int freq = 440,
}) async {
  final f = File('${root.path}/$name.mp4');
  final r = await Process.run('ffmpeg', [
    '-v', 'error', '-y',
    '-f', 'lavfi', '-i', 'color=c=$color:s=$size:r=30:d=$seconds',
    '-f', 'lavfi', '-i', 'sine=frequency=$freq:sample_rate=48000:duration=$seconds',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-c:a', 'aac', '-ar', '48000', '-ac', '2', '-shortest',
    f.path,
  ]);
  if (r.exitCode != 0) throw StateError('${r.stderr}');
  return f;
}

StudioWorkspace _open(Directory root, String id, String lib) =>
    StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: id,
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );

({int firstDiff, int maxAbsBits, int differingSamples}) _pcmDiff(
  Uint8List a,
  Uint8List b,
) {
  final n = a.length < b.length ? a.length : b.length;
  final ba = ByteData.sublistView(a);
  final bb = ByteData.sublistView(b);
  var first = -1;
  var maxBits = 0;
  var samples = 0;
  final floats = n ~/ 4;
  for (var i = 0; i < floats; i++) {
    final fa = ba.getFloat32(i * 4, Endian.host);
    final fb = bb.getFloat32(i * 4, Endian.host);
    final d = (fa - fb).abs();
    if (d > 0) {
      if (first < 0) first = i;
      final bits = (d * 1e9).round(); // scale for int report
      if (bits > maxBits) maxBits = bits;
      samples++;
    }
  }
  if (a.length != b.length && first < 0) first = floats;
  return (firstDiff: first, maxAbsBits: maxBits, differingSamples: samples);
}

bool _bytesEqual(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}


/// Capture export's pre-AAC 48 kHz mix.f32 from a *new* temp audio dir export
/// creates (`studio-offline-audio-*/mix.f32`) while [action] runs. Prefer the
/// read whose byte length matches [expectedSamples]*8 (stereo f32). No product
/// side-effect.
Future<Uint8List> _captureExportProgramPcm(
  Future<void> Function() action, {
  int? expectedSamples,
}) async {
  final before = <String>{};
  for (final entity in Directory.systemTemp.listSync(followLinks: false)) {
    if (entity is Directory &&
        entity.path.split(Platform.pathSeparator).last.startsWith(
              'studio-offline-audio-',
            )) {
      before.add(entity.path);
    }
  }
  Uint8List? captured;
  Uint8List? sizedMatch;
  var stop = false;
  final poller = () async {
    while (!stop) {
      try {
        for (final entity in Directory.systemTemp.listSync(followLinks: false)) {
          if (entity is! Directory) continue;
          final base = entity.path.split(Platform.pathSeparator).last;
          if (!base.startsWith('studio-offline-audio-')) continue;
          if (before.contains(entity.path)) continue;
          final mix = File('${entity.path}/mix.f32');
          if (!mix.existsSync()) continue;
          final bytes = mix.readAsBytesSync();
          if (bytes.isEmpty) continue;
          captured = bytes;
          if (expectedSamples != null &&
              bytes.length == expectedSamples * 8) {
            sizedMatch = bytes;
          }
        }
      } catch (_) {
        // Dir may vanish between list and read as export finally-deletes.
      }
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
  }();
  try {
    await action();
  } finally {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    stop = true;
    await poller;
  }
  final out = sizedMatch ?? captured;
  if (out == null) {
    throw StateError('export mix.f32 not observed in new studio-offline-audio-*');
  }
  return out;
}

Future<void> _compareAudio(
  String name,
  Future<void> Function(Directory root, StudioWorkspace w) setup, {
  bool includeEmbedded = true,
  ProgramLimiterChoice limiter = const ProgramLimiterChoice(enabled: false),
  ExportOutputSelection outputSelection = const ExportOutputSelection.raw(),
  bool reopen = false,
  void Function(StudioWorkspace w)? afterReopen,
}) async {
  final lib = _lib();
  if (lib == null) {
    _row(name, 'SKIP', 'no libstudio_media.so');
    return;
  }
  final root = Directory.systemTemp.createTempSync('audio-matrix-$name-');
  addTearDown(() {
    try {
      root.deleteSync(recursive: true);
    } catch (_) {}
  });
  try {
    var w = _open(root, 'audio-$name', lib);
    addTearDown(w.close);
    w.openDemo();
    await setup(root, w);
    if (reopen) {
      try {
        w.close();
      } catch (_) {}
      w = _open(root, 'audio-$name', lib);
      addTearDown(w.close);
      w.openDemo();
      afterReopen?.call(w);
    } else {
      afterReopen?.call(w);
    }

    final media = NativeMedia.open(
      lib,
      Namespace('studio', 'local', 'audio-matrix-$name'),
    );
    addTearDown(media.close);
    final evaluator = NativeProductShellProgramAudioEvaluator(
      media: media,
      resolveBlobFile: w.resolveBlob,
    );
    final prepDir = Directory('${root.path}/prep')..createSync();
    final preview = await evaluator.prepareProgramAudio(
      projectDocument: Map<String, dynamic>.from(w.current.toJson()),
      includeEmbeddedAudioInProgramAudio: includeEmbedded,
      limiterChoice: limiter,
      directory: prepDir.path,
    );
    final previewBytes = File(preview.path).readAsBytesSync();

    final out = File('${root.path}/export.mp4');
    late Map<String, dynamic> receipt;
    // Two-pass: export once to learn audioSamples, then export again while
    // capturing only a new temp mix.f32 whose size matches that sample count.
    receipt = await w.exportVideo(
      out,
      captureFrames: const [0],
      includeEmbeddedAudio: includeEmbedded,
      includeEmbeddedAudioInProgramAudio: includeEmbedded,
      limiterChoice: limiter,
      outputSelection: outputSelection,
    );
    final exportSamples = receipt['audioSamples'] as int?;
    if (exportSamples == null) {
      _row(name, 'DIFF', 'export missing audioSamples; audio=${receipt['audio']}');
      fail('$name: no audioSamples');
      return;
    }
    final out2 = File('${root.path}/export2.mp4');
    final exportBytes = await _captureExportProgramPcm(
      () async {
        receipt = await w.exportVideo(
          out2,
          captureFrames: const [0],
          includeEmbeddedAudio: includeEmbedded,
          includeEmbeddedAudioInProgramAudio: includeEmbedded,
          limiterChoice: limiter,
          outputSelection: outputSelection,
        );
      },
      expectedSamples: exportSamples,
    );
    if (exportBytes.length != exportSamples * 8) {
      _row(
        name,
        'DIFF',
        'temp mix.f32 size=${exportBytes.length} want=${exportSamples * 8} '
        '(could not observe export pre-AAC PCM without product side-effect)',
      );
      fail('$name: could not capture export mix.f32 at audioSamples');
      return;
    }
    // Product must not leave a durable PCM beside the destination.
    expect(
      File('${out.path}.program48k.f32').existsSync(),
      isFalse,
      reason: '$name: product must not write destination.program48k.f32',
    );
    expect(receipt.containsKey('programAudioPcmPath'), isFalse);
    final equal = _bytesEqual(previewBytes, exportBytes);
    if (equal) {
      _row(
        name,
        'EQUAL',
        'samples=${preview.sampleCount} lim=${preview.appliedLimiter} '
        'exportSamples=${receipt['audioSamples']} '
        'fileHz=${outputSelection.resolveAudioSampleRateHz()} '
        'via=temp-mix.f32',
      );
      expect(receipt['audioSamples'], preview.sampleCount);
    } else {
      final d = _pcmDiff(previewBytes, exportBytes);
      _row(
        name,
        'DIFF',
        'previewBytes=${previewBytes.length} exportBytes=${exportBytes.length} '
        'firstFloat=${d.firstDiff} differing≈${d.differingSamples}',
      );
      expect(equal, isTrue, reason: '$name PCM mismatch');
    }
  } catch (e, st) {
    _row(name, 'ERROR', '$e');
    // ignore: avoid_print
    print('$name stack: $st');
    rethrow;
  }
}


/// After video-only import of an A/V asset, add an audio-track clip on the same
/// asset so [setClipGain] / gain keyframes are writable (audio-track only).
Future<String> _ensureAudioClip(
  StudioWorkspace w,
  Directory root, {
  double? staticGainDb,
  List<Map<String, dynamic>>? gainKeyframes,
}) async {
  final json = Map<String, dynamic>.from(w.current.toJson());
  final seq = Map<String, dynamic>.from((json['sequences'] as List).first as Map);
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  for (final t in tracks) {
    if (t['kind'] == 'audio' && (t['items'] as List).isNotEmpty) {
      return (t['items'] as List).first['id'] as String;
    }
  }
  final video = tracks.firstWhere((t) => t['kind'] == 'video');
  final vItem = Map<String, dynamic>.from((video['items'] as List).first as Map);
  final source = Map<String, dynamic>.from(vItem['source'] as Map);
  final assetId = source['id'] as String;
  final assets = (json['assets'] as List).cast<Map>();
  final asset = assets.firstWhere((a) => a['id'] == assetId);
  final streams = (asset['streams'] as List).cast<Map>();
  final audioStream = streams.firstWhere((s) => s['type'] == 'audio');
  final audioTrackId = const Uuid().v7();
  final audioClipId = const Uuid().v7();
  final gainId = const Uuid().v7();
  final wantGain = staticGainDb != null || gainKeyframes != null;
  final audioTrack = {
    ...video,
    'id': audioTrackId,
    'name': 'Audio',
    'kind': 'audio',
    'order': tracks.length,
    'muted': false,
    'solo': false,
    'busId': seq['masterBusId'] ?? video['busId'],
    'items': [
      {
        ...vItem,
        'id': audioClipId,
        'trackId': audioTrackId,
        'name': 'Audio clip',
        'effectIds': wantGain ? <dynamic>[gainId] : <dynamic>[],
        'source': {
          ...source,
          'streamId': audioStream['id'],
        },
      },
    ],
  };
  tracks.add(audioTrack);
  seq['tracks'] = tracks;
  json['sequences'] = [seq];
  if (wantGain) {
    final effects = List<dynamic>.from(json['effects'] as List? ?? const []);
    effects.add({
      'id': gainId,
      'type': 'gain',
      'enabled': true,
      'pluginVersion': '1.0.0',
      'version': '1',
      'owner': {'kind': 'clip', 'id': audioClipId},
      'extensions': <String, dynamic>{},
      'parameters': {'gainDb': staticGainDb ?? 0.0},
      'keyframes': gainKeyframes ?? <dynamic>[],
    });
    json['effects'] = effects;
  }
  final mutated = ProjectDocument.fromJson(json);
  w.close();
  _rewrite('${root.path}/db', mutated);
  return audioClipId;
}

String _firstVideoClipId(StudioWorkspace w) {
  final tracks = w.current.toJson()['sequences'][0]['tracks'] as List;
  for (final t in tracks) {
    if (t is! Map || t['kind'] != 'video') continue;
    final items = t['items'] as List;
    if (items.isNotEmpty) return items.first['id'] as String;
  }
  throw StateError('no video clip');
}

String _firstAudioClipId(StudioWorkspace w) {
  final tracks = w.current.toJson()['sequences'][0]['tracks'] as List;
  for (final t in tracks) {
    if (t is! Map || t['kind'] != 'audio') continue;
    final items = t['items'] as List;
    if (items.isNotEmpty) return items.first['id'] as String;
  }
  // Fall back: embedded path uses video clip with includeEmbedded
  return _firstVideoClipId(w);
}

void main() {
  tearDownAll(() {
    // ignore: avoid_print
    print('\n## Program audio PCM matrix\n');
    // ignore: avoid_print
    print('| case | result | note |');
    // ignore: avoid_print
    print('| --- | --- | --- |');
    for (final r in _rows) {
      // ignore: avoid_print
      print(r);
    }
  });

  test('library present', () {
    expect(_lib(), isNotNull);
    expect(File(_inputMp4).existsSync(), isTrue);
  });

  test('fade_in_out_constructibility', () {
    // Schema / edit algebra have no clip fade fields. Product
    // planBookendAfade writes bookendAfade into session professionalData
    // only ("未运行 FFmpeg"); prepareProgramAudio / exportVideo / NLE do not
    // read it — same class as file LUT appliedPrefabs (session plan, not
    // program audio). setClipGain / SetGainKeyframe are gain only, not fade
    // envelopes. Record — do not invent UI or schema.
    _row(
      'fade_in_out',
      'CANNOT_CONSTRUCT',
      'bookendAfade is professionalData plan only (not read by prepareProgramAudio/'
      'exportVideo); no NLE fade fields; gain keyframes are not a fade write path',
    );
  });


  test('bookend_afade_session_plan_not_program_audio', () {
    // planBookendAfade → professionalData['bookendAfade']; note says 未运行 FFmpeg.
    // SDK/document/media have zero readers of bookendAfade. Neither monitor
    // prepareProgramAudio nor exportVideo consult professionalData for fades.
    // Same recording pattern as file LUT appliedPrefabs: session plan, not
    // program path. Not a preview/export asymmetry.
    _row(
      'bookend_afade_session_plan',
      'SESSION_PLAN_NOT_PROGRAM_AUDIO',
      'professionalData only; neither prepareProgramAudio nor exportVideo reads it',
    );
  });

  test('static_clip_gain', () async {
    await _compareAudio(
      'static_clip_gain',
      (root, w) async {
        final av = await _avClip(root, 'g');
        await w.importVideo(
          LocalFileGrant.fromUserSelection(av),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        await _ensureAudioClip(w, root, staticGainDb: -6.0);
      },
      includeEmbedded: false,
      reopen: true,
    );
  });

  test('gain_keyframes', () async {
    await _compareAudio(
      'gain_keyframes',
      (root, w) async {
        final av = await _avClip(root, 'gk');
        await w.importVideo(
          LocalFileGrant.fromUserSelection(av),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        await _ensureAudioClip(
          w,
          root,
          staticGainDb: 0.0,
          gainKeyframes: [
            {
              'id': const Uuid().v7(),
              'localTime': Q.of(0).toJson(),
              'param': 'gainDb',
              'value': 0.0,
              'interpolation': 'linear',
              'easing': null,
            },
            {
              'id': const Uuid().v7(),
              'localTime': Q.of(1, 2).toJson(),
              'param': 'gainDb',
              'value': -12.0,
              'interpolation': 'linear',
              'easing': null,
            },
          ],
        );
      },
      includeEmbedded: false,
      reopen: true,
    );
  });

  test('overlapping_mix', () async {
    await _compareAudio('overlapping_mix', (root, w) async {
      final a = await _avClip(root, 'oa', color: 'red', freq: 440);
      final b = await _avClip(root, 'ob', color: 'blue', freq: 660);
      await w.importVideo(
        LocalFileGrant.fromUserSelection(a),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(b),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      // Overlap both video clips on timeline (embedded audio with flag) —
      // rewrite timeline ranges to overlap on one video track as two items
      // cannot share track; put on two video tracks OR use audio tracks.
      // Simpler: two imports create two clips on video track sequential —
      // move second to start=0 overlapping first via rewrite.
      final json = Map<String, dynamic>.from(w.current.toJson());
      final seq = Map<String, dynamic>.from(
        (json['sequences'] as List).first as Map,
      );
      final rawTracks = (seq['tracks'] as List)
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();
      final tracks = <Map<String, dynamic>>[];
      for (final t in rawTracks) {
        if (t['kind'] != 'video') {
          tracks.add(t);
          continue;
        }
        final items = (t['items'] as List)
            .map((i) => Map<String, dynamic>.from(i as Map))
            .toList();
        if (items.length < 2) {
          tracks.add(t);
          continue;
        }
        for (final item in items) {
          item['timelineRange'] = {
            'start': Q.of(0).toJson(),
            'duration': Q.of(1).toJson(),
          };
        }
        final lower = Map<String, dynamic>.from(t);
        final upper = Map<String, dynamic>.from(t);
        final upperId = const Uuid().v7();
        final aItem = Map<String, dynamic>.from(items[0]);
        final bItem = Map<String, dynamic>.from(items[1]);
        aItem['trackId'] = lower['id'];
        bItem['trackId'] = upperId;
        lower['items'] = [aItem];
        lower['order'] = 0;
        upper['id'] = upperId;
        upper['items'] = [bItem];
        upper['order'] = 1;
        tracks.add(lower);
        tracks.add(upper);
      }
      seq['tracks'] = tracks;
      seq['duration'] = Q.of(1).toJson();
      json['sequences'] = [seq];
      final mutated = ProjectDocument.fromJson(json);
      w.close();
      _rewrite('${root.path}/db', mutated);
    }, reopen: true);
  });

  test('limiter_off', () async {
    await _compareAudio(
      'limiter_off',
      (root, w) async {
        final av = await _avClip(root, 'lo');
        await w.importVideo(
          LocalFileGrant.fromUserSelection(av),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        await _ensureAudioClip(w, root, staticGainDb: 12.0);
      },
      includeEmbedded: false,
      reopen: true,
      limiter: const ProgramLimiterChoice(enabled: false),
    );
  });

  test('limiter_on', () async {
    await _compareAudio(
      'limiter_on',
      (root, w) async {
        final av = await _avClip(root, 'lon');
        await w.importVideo(
          LocalFileGrant.fromUserSelection(av),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        await _ensureAudioClip(w, root, staticGainDb: 12.0);
      },
      includeEmbedded: false,
      reopen: true,
      limiter: const ProgramLimiterChoice(enabled: true),
    );
  });

  test('embedded_video_audio', () async {
    await _compareAudio('embedded_video_audio', (root, w) async {
      final av = await _avClip(root, 'emb');
      await w.importVideo(
        LocalFileGrant.fromUserSelection(av),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
    }, includeEmbedded: true);
  });

  test('linear_rate_2x_audio', () async {
    await _compareAudio('linear_rate_2x_audio', (root, w) async {
      final av = await _avClip(root, 'r2', seconds: 2);
      await w.importVideo(
        LocalFileGrant.fromUserSelection(av),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final video = (w.current.toJson()['sequences'][0]['tracks'] as List)
          .cast<Map>()
          .firstWhere((t) => t['kind'] == 'video');
      final clipId = (video['items'] as List).cast<Map>().first['id'] as String;
      final payload = buildClipboard(w.current, [clipId]);
      final body = Map<String, dynamic>.from(payload.toJson())..remove('hash');
      final clips = <Map<String, dynamic>>[];
      final rate = Q.of(2);
      for (final raw in body['clips'] as List) {
        final item = Map<String, dynamic>.from(raw as Map);
        final srDur = Q.fromJson(
          Map<String, dynamic>.from(item['sourceRange']['duration'] as Map),
        );
        final trStart = Q.fromJson(
          Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
        );
        final trDur = srDur / rate;
        item['timeMap'] = {'kind': 'linear', 'rate': rate.toJson()};
        item['timelineRange'] = {
          'start': trStart.toJson(),
          'duration': trDur.toJson(),
        };
        clips.add(item);
      }
      body['clips'] = clips;
      final rated = ClipboardPayload.fromJson({
        ...body,
        'hash': contentHash(body),
      });
      w.edit(
        DeleteClip(clipId, ripple: true),
        expectedRevision: w.current.revision,
      );
      w.edit(PasteClips(rated, at: Q.of(0)), expectedRevision: w.current.revision);
    });
  });

  test('piecewise_audio', () async {
    await _compareAudio('piecewise_audio', (root, w) async {
      final av = await _avClip(root, 'pw', seconds: 2);
      await w.importVideo(
        LocalFileGrant.fromUserSelection(av),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final json = Map<String, dynamic>.from(w.current.toJson());
      final seq = Map<String, dynamic>.from(
        (json['sequences'] as List).first as Map,
      );
      final tracks = (seq['tracks'] as List)
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();
      for (final t in tracks) {
        final items = (t['items'] as List)
            .map((i) => Map<String, dynamic>.from(i as Map))
            .toList();
        for (final item in items) {
          final dur = Q.fromJson(
            Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
          );
          final half = dur / Q.of(2);
          final quarter = dur / Q.of(4);
          item['timeMap'] = {
            'kind': 'piecewise',
            'knots': [
              {'u': Q.of(0).toJson(), 'v': Q.of(0).toJson()},
              {'u': half.toJson(), 'v': quarter.toJson()},
              {'u': dur.toJson(), 'v': dur.toJson()},
            ],
            'interpolation': 'linear',
          };
        }
        t['items'] = items;
      }
      seq['tracks'] = tracks;
      json['sequences'] = [seq];
      final mutated = ProjectDocument.fromJson(json);
      w.close();
      _rewrite('${root.path}/db', mutated);
    }, reopen: true);
  });

  test('multi_audio_track', () async {
    // Two dedicated audio-track clips (not embedded mode).
    await _compareAudio(
      'multi_audio_track',
      (root, w) async {
        final a = await _avClip(root, 'ma', freq: 440);
        final b = await _avClip(root, 'mb', color: 'green', freq: 880);
        await w.importVideo(
          LocalFileGrant.fromUserSelection(a),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        await w.importVideo(
          LocalFileGrant.fromUserSelection(b),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        final json = Map<String, dynamic>.from(w.current.toJson());
        final seq = Map<String, dynamic>.from(
          (json['sequences'] as List).first as Map,
        );
        final tracks = (seq['tracks'] as List)
            .map((t) => Map<String, dynamic>.from(t as Map))
            .toList();
        final video = tracks.firstWhere((t) => t['kind'] == 'video');
        final vItems = (video['items'] as List)
            .map((i) => Map<String, dynamic>.from(i as Map))
            .toList();
        expect(vItems.length, greaterThanOrEqualTo(2));
        final assets = (json['assets'] as List).cast<Map>();
        Map audioStreamFor(Map clip) {
          final src = Map<String, dynamic>.from(clip['source'] as Map);
          final asset = assets.firstWhere((a) => a['id'] == src['id']);
          final streams = (asset['streams'] as List).cast<Map>();
          return streams.firstWhere((s) => s['type'] == 'audio');
        }
        final audioTracks = <Map<String, dynamic>>[];
        for (var i = 0; i < 2; i++) {
          final vItem = vItems[i];
          final source = Map<String, dynamic>.from(vItem['source'] as Map);
          final aStream = audioStreamFor(vItem);
          final trackId = const Uuid().v7();
          final clipId = const Uuid().v7();
          audioTracks.add({
            ...video,
            'id': trackId,
            'name': 'Audio $i',
            'kind': 'audio',
            'order': tracks.length + i,
            'muted': false,
            'solo': false,
            'busId': seq['masterBusId'] ?? video['busId'],
            'items': [
              {
                ...vItem,
                'id': clipId,
                'trackId': trackId,
                'name': 'Audio clip $i',
                'effectIds': <dynamic>[],
                'timelineRange': {
                  'start': Q.of(0).toJson(),
                  'duration': Q.of(1).toJson(),
                },
                'source': {
                  ...source,
                  'streamId': aStream['id'],
                },
              },
            ],
          });
        }
        // Keep one video clip for picture; audio comes from audio tracks.
        video['items'] = [vItems[0]];
        tracks
          ..removeWhere((t) => t['kind'] == 'audio')
          ..addAll(audioTracks);
        // Fix video track reference after mutations
        final vIdx = tracks.indexWhere((t) => t['kind'] == 'video');
        tracks[vIdx] = video;
        seq['tracks'] = tracks;
        seq['duration'] = Q.of(1).toJson();
        json['sequences'] = [seq];
        final mutated = ProjectDocument.fromJson(json);
        w.close();
        _rewrite('${root.path}/db', mutated);
      },
      includeEmbedded: false,
      reopen: true,
    );
  });

  test('export_44100_program_pcm_still_48k', () async {
    // Design 3.10: program sound is evaluated at 48 kHz; 44.1 is file remux.
    await _compareAudio(
      'export_44100_program_pcm_still_48k',
      (root, w) async {
        final av = await _avClip(root, 'hz');
        await w.importVideo(
          LocalFileGrant.fromUserSelection(av),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
      },
      outputSelection: ExportOutputSelection(
        audioSampleRate: ExportAudioSampleRate.hz44100,
      ),
    );
  });

  test('bus_audio_effect_both_refuse', () async {
    final lib = _lib();
    if (lib == null) {
      _row('bus_audio_effect', 'SKIP', 'no lib');
      return;
    }
    final root = Directory.systemTemp.createTempSync('audio-fx-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    var w = _open(root, 'audio-fx', lib);
    addTearDown(w.close);
    w.openDemo();
    final av = await _avClip(root, 'fx');
    await w.importVideo(
      LocalFileGrant.fromUserSelection(av),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
    final json = Map<String, dynamic>.from(w.current.toJson());
    final buses = (json['audioBuses'] as List)
        .map((b) => Map<String, dynamic>.from(b as Map))
        .toList();
    expect(buses, isNotEmpty);
    final fxId = const Uuid().v7();
    buses.first['effectIds'] = [fxId];
    json['audioBuses'] = buses;
    final effects = List<dynamic>.from(json['effects'] as List? ?? const []);
    effects.add({
      'id': fxId,
      'type': 'gain',
      'enabled': true,
      'pluginVersion': '1.0.0',
      'version': '1',
      'owner': {'kind': 'audioBus', 'id': buses.first['id']},
      'extensions': <String, dynamic>{},
      'parameters': {'gainDb': 0},
      'keyframes': <dynamic>[],
    });
    json['effects'] = effects;
    Object? previewErr;
    Object? exportErr;
    try {
      ProjectDocument.fromJson(json); // may validate
      final mutated = ProjectDocument.fromJson(json);
      w.close();
      _rewrite('${root.path}/db', mutated);
      w = _open(root, 'audio-fx', lib);
      addTearDown(w.close);
      w.openDemo();
      final media = NativeMedia.open(lib, Namespace('studio', 'local', 'fx'));
      addTearDown(media.close);
      final evaluator = NativeProductShellProgramAudioEvaluator(
        media: media,
        resolveBlobFile: w.resolveBlob,
      );
      try {
        await evaluator.prepareProgramAudio(
          projectDocument: Map<String, dynamic>.from(w.current.toJson()),
          includeEmbeddedAudioInProgramAudio: true,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
          directory: '${root.path}/prep',
        );
      } catch (e) {
        previewErr = e;
      }
      try {
        await w.exportVideo(
          File('${root.path}/o.mp4'),
          captureFrames: const [0],
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
      } catch (e) {
        exportErr = e;
      }
    } catch (e) {
      _row('bus_audio_effect', 'CANNOT_CONSTRUCT', 'schema/fromJson: $e');
      return;
    }
    final pc = previewErr is StudioException ? previewErr.code : '$previewErr';
    final ec = exportErr is StudioException ? exportErr.code : '$exportErr';
    final same = pc == 'AUDIO_EFFECT_NOT_IMPLEMENTED' &&
        ec == 'AUDIO_EFFECT_NOT_IMPLEMENTED';
    _row(
      'bus_audio_effect',
      same ? 'BOTH_REFUSE_SAME' : 'ASYMMETRY',
      'preview=$pc export=$ec',
    );
    expect(same, isTrue);
  });

  test('canvas_nondefault_both_refuse', () async {
    final lib = _lib();
    if (lib == null) {
      _row('canvas_nondefault', 'SKIP', 'no lib');
      return;
    }
    final root = Directory.systemTemp.createTempSync('canvas-pol-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });
    var w = _open(root, 'canvas-pol', lib);
    addTearDown(w.close);
    w.openDemo();
    final av = await _avClip(root, 'cv');
    await w.importVideo(
      LocalFileGrant.fromUserSelection(av),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
    final json = Map<String, dynamic>.from(w.current.toJson());
    final seq = Map<String, dynamic>.from(
      (json['sequences'] as List).first as Map,
    );
    final canvas = Map<String, dynamic>.from(seq['canvas'] as Map);
    canvas['pixelAspect'] = Q.of(2, 1).toJson(); // non-square
    seq['canvas'] = canvas;
    json['sequences'] = [seq];
    Object? exportErr;
    try {
      final mutated = ProjectDocument.fromJson(json);
      w.close();
      _rewrite('${root.path}/db', mutated);
      w = _open(root, 'canvas-pol', lib);
      addTearDown(w.close);
      w.openDemo();
      try {
        await w.exportVideo(
          File('${root.path}/o.mp4'),
          captureFrames: const [0],
          includeEmbeddedAudio: true,
          includeEmbeddedAudioInProgramAudio: true,
        );
      } catch (e) {
        exportErr = e;
      }
    } catch (e) {
      _row('canvas_nondefault', 'CANNOT_CONSTRUCT', '$e');
      return;
    }
    final ec = exportErr is StudioException ? exportErr.code : '$exportErr';
    // Design inventory: non-default canvas refuses. Preview TimelineVideoGraph
    // uses TIMELINE_BACKGROUND for background; export uses CANVAS_RENDER_POLICY.
    _row(
      'canvas_nondefault',
      ec == 'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED'
          ? 'EXPORT_REFUSES_AS_DESIGNED'
          : 'UNEXPECTED',
      'export=$ec; design keeps non-default canvas refused (not a support gap to invent)',
    );
    expect(ec, 'CANVAS_RENDER_POLICY_NOT_IMPLEMENTED');
  });
}
