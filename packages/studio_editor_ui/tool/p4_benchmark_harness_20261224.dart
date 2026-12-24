// P4 reproducible benchmark harness: save / autosave / streaming archive /
// path synchronization / unpack + reopen. Real production code paths only
// (AtomicDraftFileStore, DraftSaveScheduler, encodeDraftsJsonAsync,
// ProjectAssetResolver, StreamingProjectArchive). No mocks.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:studio_document/project_asset_resolver.dart';
import 'package:studio_store/atomic_draft_storage.dart';
import 'package:studio_store/project_archive.dart' show ArchiveExportMode;
import 'package:studio_store/streaming_project_archive.dart';

// Real production DraftSaveScheduler + background JSON encoder from
// studio_editor_ui (both pure Dart, no Flutter import).
import 'package:studio_editor_ui/draft_json_encoder.dart';
import 'package:studio_editor_ui/draft_save_scheduler.dart';

String _join(String a, [String? b, String? c]) =>
    [a, ?b, ?c].join('/');
String _base(String path) => path.split('/').last;
String _ext(String path) {
  final name = _base(path);
  final i = name.lastIndexOf('.');
  return i <= 0 ? '' : name.substring(i);
}
bool _isAbs(String path) => path.startsWith('/');

const double _mib = 1024 * 1024;

double _r(double v) => (v * 1000).roundToDouble() / 1000;

/// Nearest-rank percentile (no interpolation).
double percentile(List<double> values, double pct) {
  final sorted = [...values]..sort();
  final rank = (pct / 100 * sorted.length).ceil().clamp(1, sorted.length);
  return sorted[rank - 1];
}

final class LatencyStats {
  LatencyStats(List<double> samplesMs)
      : samples = List<double>.unmodifiable(samplesMs),
        count = samplesMs.length,
        minMs = samplesMs.reduce(min),
        p50Ms = percentile(samplesMs, 50),
        p95Ms = percentile(samplesMs, 95),
        maxMs = samplesMs.reduce(max),
        meanMs = samplesMs.reduce((a, b) => a + b) / samplesMs.length;

  final List<double> samples;
  final int count;
  final double minMs;
  final double p50Ms;
  final double p95Ms;
  final double maxMs;
  final double meanMs;

  Map<String, Object?> toJson() => {
        'count': count,
        'minMs': _r(minMs),
        'p50Ms': _r(p50Ms),
        'p95Ms': _r(p95Ms),
        'maxMs': _r(maxMs),
        'meanMs': _r(meanMs),
        'samplesMs': [for (final s in samples) _r(s)],
      };
}

final class ProcMem {
  const ProcMem(this.vmRssKb, this.vmHwmKb);
  final int vmRssKb;
  final int vmHwmKb;
  Map<String, Object?> toJson() => {
        'vmRssKiB': vmRssKb,
        'vmHwmKiB': vmHwmKb,
        'vmRssMiB': _r(vmRssKb / 1024),
        'vmHwmMiB': _r(vmHwmKb / 1024),
      };
}

ProcMem readProcMem() {
  var rss = -1;
  var hwm = -1;
  for (final line in File('/proc/self/status').readAsLinesSync()) {
    if (line.startsWith('VmRSS:')) {
      rss = int.parse(line.split(RegExp(r'\s+'))[1]);
    } else if (line.startsWith('VmHWM:')) {
      hwm = int.parse(line.split(RegExp(r'\s+'))[1]);
    }
  }
  return ProcMem(rss, hwm);
}

final class RssSampler {
  Timer? _timer;
  int peakRssKb = 0;
  int samples = 0;

  void start() {
    _sample();
    _timer = Timer.periodic(const Duration(milliseconds: 20), (_) => _sample());
  }

  void _sample() {
    final m = readProcMem();
    samples++;
    if (m.vmRssKb > peakRssKb) peakRssKb = m.vmRssKb;
  }

  ProcMem stop() {
    _timer?.cancel();
    _sample();
    return readProcMem();
  }
}

/// Event-loop stall probe: max gap between nominal 1 ms periodic ticks.
final class EventLoopStallProbe {
  static const int _intervalUs = 1000;
  Timer? _timer;
  final Stopwatch _sw = Stopwatch();
  int _lastUs = 0;
  int maxGapUs = 0;

  void start() {
    _sw.start();
    _lastUs = _sw.elapsedMicroseconds;
    _timer = Timer.periodic(const Duration(microseconds: _intervalUs), (_) {
      final now = _sw.elapsedMicroseconds;
      final gap = now - _lastUs;
      if (gap > maxGapUs) maxGapUs = gap;
      _lastUs = now;
    });
  }

  void reset() {
    maxGapUs = 0;
    _lastUs = _sw.elapsedMicroseconds;
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  double get maxStallMs => max(0, maxGapUs - _intervalUs) / 1000.0;
  double get maxGapMs => maxGapUs / 1000.0;
}
final class P4Fixture {
  P4Fixture({
    required this.root,
    required this.projectRoot,
    required this.draftsFile,
    required this.relativeProject,
    required this.absoluteProject,
    required this.envelope,
    required this.assetPaths,
    required this.uniqueOriginalBytes,
    required this.referencedBytes,
    required this.duplicateOriginalRefs,
  });

  final Directory root;
  final Directory projectRoot;
  final File draftsFile;
  final Map<String, dynamic> relativeProject;
  final Map<String, dynamic> absoluteProject;
  final Map<String, dynamic> envelope;
  final List<String> assetPaths;
  final int uniqueOriginalBytes;
  final int referencedBytes;
  final int duplicateOriginalRefs;
}

Future<void> _writeDeterministicFile(File f, int bytes, int seed) async {
  final raf = await f.open(mode: FileMode.write);
  try {
    const chunk = 1024 * 1024;
    final buf = Uint8List(chunk);
    var written = 0;
    var counter = (((seed & 0xffffffff) * 2654435761) & 0xffffffff) | 1;
    while (written < bytes) {
      final n = min(chunk, bytes - written);
      for (var i = 0; i < n; i++) {
        counter ^= (counter << 13) & 0xffffffff;
        counter ^= counter >> 17;
        counter ^= (counter << 5) & 0xffffffff;
        counter &= 0xffffffff;
        buf[i] = counter & 0xff;
      }
      await raf.writeFrom(buf, 0, n);
      written += n;
    }
    await raf.flush();
  } finally {
    await raf.close();
  }
}

String _pad(int v, int w) => v.toString().padLeft(w, '0');

/// Builds a realistic [clipCount]-clip workbench project with media originals,
/// proxies, caption sidecars and fonts, all stored as POSIX relative paths.
Future<P4Fixture> buildP4Fixture({
  required Directory root,
  int clipCount = 200,
  int mediaCount = 24,
  int originalMiB = 48,
  int duplicateOriginals = 6,
  int proxyKiB = 256,
}) async {
  final projectRoot = Directory(_join(root.path, 'projects', 'draft-p4'))
    ..createSync(recursive: true);
  for (final d in ['originals', 'proxies', 'captions', 'fonts']) {
    Directory(_join(projectRoot.path, d)).createSync(recursive: true);
  }

  final perMedia = (originalMiB * 1024 * 1024) ~/ mediaCount;
  final media = <Map<String, dynamic>>[];
  final assetPaths = <String>[];
  var uniqueBytes = 0;
  var referencedBytes = 0;

  for (var m = 0; m < mediaCount; m++) {
    final isAudio = m % 6 == 5;
    final ext = isAudio ? '.wav' : '.mp4';
    final rel = 'originals/src_${_pad(m, 3)}$ext';
    await _writeDeterministicFile(
        File(_join(projectRoot.path, rel)), perMedia, 0x9e3779b9 ^ (m * 7919 + 1));
    uniqueBytes += perMedia;
    referencedBytes += perMedia;
    final proxies = <Map<String, dynamic>>[];
    if (!isAudio) {
      final proxyRel = 'proxies/src_${_pad(m, 3)}-quarter.mkv';
      await _writeDeterministicFile(
          File(_join(projectRoot.path, proxyRel)), proxyKiB * 1024, 0x1234 + m);
      referencedBytes += proxyKiB * 1024;
      proxies.add({'mode': 'quarter', 'uri': proxyRel, 'width': 480, 'height': 270});
      assetPaths.add(proxyRel);
    }
    assetPaths.add(rel);
    media.add({
      'id': 'm-$m',
      'name': 'src_${_pad(m, 3)}$ext',
      'type': isAudio ? 'audio' : 'video',
      'uri': rel,
      'hash': (m + 1).toRadixString(16).padLeft(64, '0'),
      'durationUs': 60000000,
      'proxies': proxies,
    });
  }

  // Byte-identical duplicates (same content imported twice under other names).
  for (var d = 0; d < duplicateOriginals; d++) {
    final srcIdx = d % mediaCount;
    final srcRel = media[srcIdx]['uri'] as String;
    final rel = 'originals/dup_${_pad(d, 2)}${_ext(srcRel)}';
    File(_join(projectRoot.path, srcRel)).copySync(_join(projectRoot.path, rel));
    referencedBytes += perMedia;
    assetPaths.add(rel);
    media.add({
      'id': 'm-dup-$d',
      'name': _base(rel),
      'type': media[srcIdx]['type'],
      'uri': rel,
      'hash': (srcIdx + 1).toRadixString(16).padLeft(64, '0'),
      'durationUs': 60000000,
      'proxies': <Map<String, dynamic>>[],
    });
  }

  final captions = <Map<String, dynamic>>[];
  for (var c = 0; c < 3; c++) {
    final rel = 'captions/track_$c.srt';
    final sb = StringBuffer();
    for (var i = 0; i < 120; i++) {
      final s = i * 5;
      sb.writeln('${i + 1}');
      sb.writeln('00:${_pad(s ~/ 60, 2)}:${_pad(s % 60, 2)},000 --> '
          '00:${_pad((s + 4) ~/ 60, 2)}:${_pad((s + 4) % 60, 2)},500');
      sb.writeln('字幕轨 $c 第 ${i + 1} 条 Caption line ${i + 1}');
      sb.writeln();
    }
    File(_join(projectRoot.path, rel)).writeAsStringSync(sb.toString());
    captions.add({'id': 'cap-$c', 'uri': rel, 'format': 'srt', 'hash': 'cap-$c'});
    assetPaths.add(rel);
  }

  final fonts = <String, dynamic>{};
  for (var k = 0; k < 3; k++) {
    final rel = 'fonts/font_$k.ttf';
    await _writeDeterministicFile(
        File(_join(projectRoot.path, rel)), 512 * 1024, 0xabc + k);
    fonts['font-$k'] = rel;
    assetPaths.add(rel);
  }

  final clips = <Map<String, dynamic>>[];
  final tracks = ['V1', 'V2', 'A1'];
  final cursor = <String, int>{'V1': 0, 'V2': 0, 'A1': 0};
  // 200 clips total: media clips on V1/V2/A1 + caption clips on T1.
  const captionClipCount = 40;
  for (var i = 0; i < clipCount - captionClipCount; i++) {
    final track = tracks[i % tracks.length];
    final mIdx = i % media.length;
    final dur = 1500000 + (i * 37000) % 3000000;
    clips.add({
      'id': 'c-$i',
      'trackId': track,
      'label': 'clip-$i',
      'startUs': cursor[track],
      'durationUs': dur,
      'sourceInUs': (i * 11000) % 500000,
      'assetId': media[mIdx]['id'],
      'rate': 1.0,
      'gainDb': 0.0,
      'muted': false,
      'selected': false,
    });
    cursor[track] = cursor[track]! + dur;
  }
  for (var i = 0; i < captionClipCount; i++) {
    clips.add({
      'id': 'cap-clip-$i',
      'trackId': 'T1',
      'label': '字幕 $i',
      'startUs': i * 5000000,
      'durationUs': 4500000,
      'sourceInUs': 0,
      'assetId': null,
      'rate': 1.0,
      'gainDb': 0.0,
      'muted': false,
      'selected': false,
    });
  }

  final project = <String, dynamic>{
    'professional': <String, dynamic>{},
    'media': media,
    'captionSidecars': captions,
    'fontRefUris': fonts,
    'proxyMode': 'quarter',
    'playheadUs': 0,
    'inPointUs': null,
    'outPointUs': null,
    'previewStrength': 1.0,
    'keyframes': [
      for (var k = 0; k < 80; k++)
        {
          'channel': 'opacity',
          'time': k * 0.5,
          'value': (k % 10) / 10,
          'interpolation': 'linear',
        },
    ],
    'markers': <Object?>[],
    'snapping': true,
    'prefabSeq': 0,
    'mountedTemplateId': null,
    'mountedTemplateLabel': null,
    'clips': clips,
    'tracks': [
      for (final t in ['V1', 'V2', 'A1', 'T1'])
        {
          'id': t,
          'locked': false,
          'solo': false,
          'visible': true,
          'gainDb': 0.0,
          'muted': false,
        },
    ],
    'prefabs': <Object?>[],
  };

  // Runtime absolute form (in-memory paths before relative serialization).
  final absolute = jsonDecode(jsonEncode(project)) as Map<String, dynamic>;
  const resolver = ProjectAssetResolver();
  String abs(String rel) => resolver.resolve(rel, projectRoot: projectRoot.path);
  for (final m in absolute['media'] as List) {
    final mm = m as Map<String, dynamic>;
    mm['uri'] = abs(mm['uri'] as String);
    for (final pr in mm['proxies'] as List) {
      (pr as Map<String, dynamic>)['uri'] = abs(pr['uri'] as String);
    }
  }
  for (final c in absolute['captionSidecars'] as List) {
    (c as Map<String, dynamic>)['uri'] = abs(c['uri'] as String);
  }
  final af = absolute['fontRefUris'] as Map<String, dynamic>;
  for (final k in af.keys.toList()) {
    af[k] = abs(af[k] as String);
  }

  final envelope = <String, dynamic>{
    'schema': 1,
    'drafts': [
      {
        'id': 'draft-p4',
        'title': 'P4 200-clip benchmark',
        'kind': 'video',
        'updatedAt': DateTime.utc(2026, 12, 24).toIso8601String(),
        'prefabId': null,
        'prefabLabel': null,
        'project': project,
      },
    ],
  };

  return P4Fixture(
    root: root,
    projectRoot: projectRoot,
    draftsFile: File(_join(root.path, 'drafts', 'drafts.json')),
    relativeProject: project,
    absoluteProject: absolute,
    envelope: envelope,
    assetPaths: assetPaths,
    uniqueOriginalBytes: uniqueBytes,
    referencedBytes: referencedBytes,
    duplicateOriginalRefs: duplicateOriginals,
  );
}
Map<String, dynamic> _clone(Map<String, dynamic> m) =>
    jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

Map<String, dynamic> _projectOf(Map<String, dynamic> env) =>
    ((env['drafts'] as List).first as Map<String, dynamic>)['project']
        as Map<String, dynamic>;

// ---------------------------------------------------------------------------
// Benchmark 1: save / autosave latency + UI isolate sync blocking
// ---------------------------------------------------------------------------

Future<Map<String, Object?>> runSaveAutosaveBenchmark(
  P4Fixture fx, {
  int iterations = 40,
}) async {
  fx.draftsFile.parent.createSync(recursive: true);
  final store = AtomicDraftFileStore(fx.draftsFile.path);
  final probe = EventLoopStallProbe()..start();
  await Future<void>.delayed(const Duration(milliseconds: 300));
  final idleGapMs = probe.maxGapMs;

  Map<String, dynamic> envelopeWithVersion(int v) {
    final env = _clone(fx.envelope);
    (_projectOf(env)['clips'] as List).first['label'] = 'clip-0-v$v';
    return env;
  }

  for (var i = 0; i < 5; i++) {
    await store.write(jsonEncode(envelopeWithVersion(-1 - i)));
  }

  // (a) Atomic draft save: UI-isolate jsonEncode + AtomicDraftFileStore.write.
  final saveTotal = <double>[];
  final saveEncode = <double>[];
  final saveWrite = <double>[];
  final saveStall = <double>[];
  for (var i = 0; i < iterations; i++) {
    final env = envelopeWithVersion(i);
    probe.reset();
    final total = Stopwatch()..start();
    final enc = Stopwatch()..start();
    final json = jsonEncode(env);
    enc.stop();
    final wr = Stopwatch()..start();
    await store.write(json);
    wr.stop();
    total.stop();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    saveTotal.add(total.elapsedMicroseconds / 1000);
    saveEncode.add(enc.elapsedMicroseconds / 1000);
    saveWrite.add(wr.elapsedMicroseconds / 1000);
    saveStall.add(probe.maxStallMs);
  }

  // (b) Debounced autosave through the real DraftSaveScheduler with the
  // production background encoder and the real AtomicDraftFileStore.
  // Production debounce policy: idle 1 s / max 10 s.
  var version = 1000;
  Completer<void>? savedCompleter;
  Object? schedulerError;
  final snapshotUs = <double>[];
  final autosaveLatency = <double>[];
  final autosaveStall = <double>[];
  final encodeMs = <double>[];
  final writeMs = <double>[];
  final scheduler = DraftSaveScheduler(
    snapshotDocument: () {
      final env = envelopeWithVersion(version);
      return DraftSaveSnapshot(
        fingerprint: computeCommittedProjectFingerprint(_projectOf(env)),
        payload: env,
      );
    },
    encodePayload: (payload) =>
        encodeDraftsJsonAsync(payload as Map<String, dynamic>),
    writeEncoded: store.write,
    onStatusChanged: (status, error) {
      if (status == DraftSaveStatus.error) schedulerError = error;
      if (status == DraftSaveStatus.saved) {
        final c = savedCompleter;
        if (c != null && !c.isCompleted) c.complete();
      }
    },
  );

  for (var i = 0; i < iterations; i++) {
    version++;
    savedCompleter = Completer<void>();
    probe.reset();
    final sw = Stopwatch()..start();
    scheduler.markChanged();
    await savedCompleter.future.timeout(const Duration(seconds: 30));
    sw.stop();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    autosaveLatency.add(sw.elapsedMicroseconds / 1000);
    autosaveStall.add(probe.maxStallMs);
    snapshotUs.add(scheduler.lastUiSnapshotUs / 1000);
    encodeMs.add(scheduler.lastEncodeMs.toDouble());
    writeMs.add(scheduler.lastWriteMs.toDouble());
  }

  // (c) Explicit flush path: synchronous time on the calling isolate inside
  // flush() up to its first await (snapshot + fingerprint).
  final flushLatency = <double>[];
  final flushCallSync = <double>[];
  for (var i = 0; i < iterations; i++) {
    version++;
    scheduler.markChanged();
    final total = Stopwatch()..start();
    final sync = Stopwatch()..start();
    final fut = scheduler.flush();
    sync.stop();
    await fut;
    total.stop();
    flushCallSync.add(sync.elapsedMicroseconds / 1000);
    flushLatency.add(total.elapsedMicroseconds / 1000);
  }
  final writesByScheduler = scheduler.writeCount;
  scheduler.dispose();
  probe.stop();

  final persisted =
      jsonDecode((await store.read())!) as Map<String, dynamic>;
  final persistedLabel =
      (_projectOf(persisted)['clips'] as List).first['label'];

  return {
    'iterations': iterations,
    'debouncePolicy': {'idleMs': 1000, 'maximumMs': 10000},
    'draftJsonBytes': utf8.encode(jsonEncode(fx.envelope)).length,
    'probeIdleMaxGapMs': _r(idleGapMs),
    'atomicSaveTotal': LatencyStats(saveTotal).toJson(),
    'atomicSaveJsonEncodeSync': LatencyStats(saveEncode).toJson(),
    'atomicSaveWrite': LatencyStats(saveWrite).toJson(),
    'atomicSaveEventLoopStall': LatencyStats(saveStall).toJson(),
    'autosaveDebouncedMarkToSaved': LatencyStats(autosaveLatency).toJson(),
    'autosaveEventLoopStall': LatencyStats(autosaveStall).toJson(),
    'autosaveUiSnapshotSync': LatencyStats(snapshotUs).toJson(),
    'autosaveEncodeAwait': LatencyStats(encodeMs).toJson(),
    'autosaveWriteAwait': LatencyStats(writeMs).toJson(),
    'flushTotal': LatencyStats(flushLatency).toJson(),
    'flushCallSyncBlocking': LatencyStats(flushCallSync).toJson(),
    'schedulerWriteCount': writesByScheduler,
    'schedulerError': schedulerError?.toString(),
    'persistedLatestLabel': persistedLabel,
    'expectedLatestLabel': 'clip-0-v$version',
  };
}

// ---------------------------------------------------------------------------
// Benchmark 3: path synchronization / relative-path rewriting
// ---------------------------------------------------------------------------

Map<String, dynamic> rewriteProjectPathsToRelative(
  Map<String, dynamic> runtimeProject,
  String projectRoot,
) {
  const resolver = ProjectAssetResolver();
  final out = _clone(runtimeProject);
  String rel(String v) => resolver.toRelative(v, projectRoot: projectRoot);
  for (final m in out['media'] as List) {
    final mm = m as Map<String, dynamic>;
    if (mm['uri'] is String) mm['uri'] = rel(mm['uri'] as String);
    final src = mm['source'];
    if (src is Map<String, dynamic> && src['uri'] is String) {
      src['uri'] = rel(src['uri'] as String);
    }
    for (final pr in (mm['proxies'] as List? ?? const [])) {
      final pp = pr as Map<String, dynamic>;
      if (pp['uri'] is String) pp['uri'] = rel(pp['uri'] as String);
    }
  }
  for (final c in (out['captionSidecars'] as List? ?? const [])) {
    final cc = c as Map<String, dynamic>;
    if (cc['uri'] is String) cc['uri'] = rel(cc['uri'] as String);
  }
  final fonts = out['fontRefUris'];
  if (fonts is Map<String, dynamic>) {
    for (final k in fonts.keys.toList()) {
      if (fonts[k] is String) fonts[k] = rel(fonts[k] as String);
    }
  }
  return out;
}

Future<Map<String, Object?>> runPathSyncBenchmark(
  P4Fixture fx, {
  int iterations = 40,
}) async {
  const resolver = ProjectAssetResolver();
  for (var i = 0; i < 5; i++) {
    rewriteProjectPathsToRelative(fx.absoluteProject, fx.projectRoot.path);
  }
  final rewrite = <double>[];
  final resolveAll = <double>[];
  Map<String, dynamic>? last;
  for (var i = 0; i < iterations; i++) {
    final sw = Stopwatch()..start();
    last = rewriteProjectPathsToRelative(fx.absoluteProject, fx.projectRoot.path);
    sw.stop();
    rewrite.add(sw.elapsedMicroseconds / 1000);

    final sw2 = Stopwatch()..start();
    for (final rel in fx.assetPaths) {
      resolver.resolve(resolver.normalizeRelative(rel),
          projectRoot: fx.projectRoot.path);
    }
    sw2.stop();
    resolveAll.add(sw2.elapsedMicroseconds / 1000);
  }
  final leaks = ProjectAssetResolver.scanProjectJsonForAbsolutePaths(last!);
  var rewrittenCount = 0;
  for (final m in last['media'] as List) {
    rewrittenCount += 2 + ((m as Map)['proxies'] as List).length;
  }
  rewrittenCount += (last['captionSidecars'] as List).length +
      (last['fontRefUris'] as Map).length;

  return {
    'iterations': iterations,
    'pathsRewrittenPerIteration': rewrittenCount,
    'assetGraphResolveCount': fx.assetPaths.length,
    'absoluteToRelativeRewrite': LatencyStats(rewrite).toJson(),
    'normalizeAndResolveAssetGraph': LatencyStats(resolveAll).toJson(),
    'absoluteLeaksAfterRewrite': leaks.length,
    'matchesPersistedRelativeDraft':
        jsonEncode(last['media']) == jsonEncode(fx.relativeProject['media']),
  };
}
// ---------------------------------------------------------------------------
// Benchmark 2 + 4: streaming archive throughput / RSS, unpack + reopen
// ---------------------------------------------------------------------------

List<String> collectAssetRefs(Map<String, dynamic> project) {
  final refs = <String>[];
  for (final m in (project['media'] as List? ?? const [])) {
    final mm = m as Map<String, dynamic>;
    if (mm['uri'] is String) refs.add(mm['uri'] as String);
    final src = mm['source'];
    if (src is Map<String, dynamic> && src['uri'] is String) {
      refs.add(src['uri'] as String);
    }
    for (final pr in (mm['proxies'] as List? ?? const [])) {
      final u = (pr as Map)['uri'];
      if (u is String) refs.add(u);
    }
  }
  for (final c in (project['captionSidecars'] as List? ?? const [])) {
    final u = (c as Map)['uri'];
    if (u is String) refs.add(u);
  }
  for (final v in ((project['fontRefUris'] as Map?) ?? const {}).values) {
    if (v is String) refs.add(v);
  }
  return refs;
}

Future<Map<String, Object?>> runArchiveAndUnpackBenchmark(
  P4Fixture fx, {
  int unpackIterations = 3,
}) async {
  final streaming = StreamingProjectArchive();
  final archiveFile = File(_join(fx.root.path, 'archive', 'p4_bundle.zip'));
  archiveFile.parent.createSync(recursive: true);

  final before = readProcMem();
  final sampler = RssSampler()..start();
  final packSw = Stopwatch()..start();
  final packed = await streaming.packWorkbenchBundle(
    projectJson: fx.relativeProject,
    projectRoot: fx.projectRoot.path,
    destination: archiveFile,
    mode: ArchiveExportMode.originals,
  );
  packSw.stop();
  final packMem = sampler.stop();

  final archiveBytes = archiveFile.lengthSync();
  final packSeconds = packSw.elapsedMicroseconds / 1e6;
  final referenced = packed.metrics.bytesRead;

  final unpackResults = <Map<String, Object?>>[];
  final unpackMs = <double>[];
  final reopenMs = <double>[];
  for (var i = 0; i < unpackIterations; i++) {
    final rnd = Random.secure().nextInt(1 << 32).toRadixString(16);
    final dest = Directory(_join(fx.root.path, 'relocated',
        'sandbox-$rnd-${DateTime.now().microsecondsSinceEpoch}'));
    final us = RssSampler()..start();
    final sw = Stopwatch()..start();
    final unpacked = await streaming.unpackWorkbenchBundle(archiveFile, dest);
    sw.stop();

    // Reopen from the relocated root: decode project.json, resolve every asset
    // relative path against the NEW root and check it is online.
    final reopen = Stopwatch()..start();
    final reopened = jsonDecode(
            File(_join(dest.path, 'project.json')).readAsStringSync())
        as Map<String, dynamic>;
    const resolver = ProjectAssetResolver();
    final refs = collectAssetRefs(reopened);
    var online = 0;
    var absoluteRefs = 0;
    var onlineBytes = 0;
    for (final r in refs) {
      if (_isAbs(r) ||
          r.startsWith('file:') ||
          RegExp(r'^[A-Za-z]:').hasMatch(r)) {
        absoluteRefs++;
        continue;
      }
      final resolved = resolver.resolve(r, projectRoot: dest.path);
      final f = File(resolved);
      if (f.existsSync()) {
        online++;
        onlineBytes += f.lengthSync();
      }
    }
    final leaks =
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(reopened).length;
    final clips = (reopened['clips'] as List).length;
    reopen.stop();
    final um = us.stop();
    unpackMs.add(sw.elapsedMicroseconds / 1000);
    reopenMs.add(reopen.elapsedMicroseconds / 1000);
    unpackResults.add({
      'destination': dest.path,
      'unpackMs': _r(sw.elapsedMicroseconds / 1000),
      'unpackMetricsElapsedMs': unpacked.metrics.elapsedMs,
      'unpackThroughputMiBPerSec': _r(unpacked.metrics.throughputMiBPerSec),
      'unpackInputThroughputMiBPerSec': _r(
          (archiveBytes / _mib) / (sw.elapsedMicroseconds / 1e6)),
      'reopenResolveVerifyMs': _r(reopen.elapsedMicroseconds / 1000),
      'assetRefs': refs.length,
      'assetsOnline': online,
      'onlineBytes': onlineBytes,
      'absoluteRefs': absoluteRefs,
      'absolutePathLeaks': leaks,
      'clips': clips,
      'checksumsVerifiedByUnpack': true,
      'vmHwmMiB': _r(um.vmHwmKb / 1024),
      'sampledPeakVmRssMiB': _r(us.peakRssKb / 1024),
    });
  }

  return {
    'mediaEntries': (fx.relativeProject['media'] as List).length,
    'duplicateOriginalRefs': fx.duplicateOriginalRefs,
    'uniqueOriginalBytes': fx.uniqueOriginalBytes,
    'fixtureReferencedAssetBytes': fx.referencedBytes,
    'packerBytesRead': referenced,
    'packerBytesWritten': packed.metrics.bytesWritten,
    'archiveFileBytes': archiveBytes,
    'archiveFileMiB': _r(archiveBytes / _mib),
    'entryCount': packed.metrics.entryCount,
    'deduplicatedCount': packed.metrics.deduplicatedCount,
    'manifestDeduplicatedCount': packed.manifest['deduplicatedCount'],
    'missingExternalRefs': packed.missingExternalRefs,
    'packWallMs': _r(packSw.elapsedMicroseconds / 1000),
    'packMetricsElapsedMs': packed.metrics.elapsedMs,
    'packThroughputMiBPerSecMetrics': _r(packed.metrics.throughputMiBPerSec),
    'packInputThroughputMiBPerSec': _r((referenced / _mib) / packSeconds),
    'packOutputThroughputMiBPerSec': _r((archiveBytes / _mib) / packSeconds),
    'packSyncedLeaks': ProjectAssetResolver.scanProjectJsonForAbsolutePaths(
            packed.syncedProjectJson)
        .length,
    'memBefore': before.toJson(),
    'memAfterPack': packMem.toJson(),
    'packSampledPeakVmRssMiB': _r(sampler.peakRssKb / 1024),
    'packRssSamples': sampler.samples,
    'metricsPeakRssMiB': _r(packed.metrics.peakRssBytes / _mib),
    'unpackIterations': unpackIterations,
    'unpack': LatencyStats(unpackMs).toJson(),
    'reopenResolveVerify': LatencyStats(reopenMs).toJson(),
    'unpackRuns': unpackResults,
  };
}

// ---------------------------------------------------------------------------
// Full run
// ---------------------------------------------------------------------------

Future<Map<String, Object?>> runP4Benchmarks({
  required int originalMiB,
  int saveIterations = 40,
  int pathIterations = 40,
  int unpackIterations = 3,
  int duplicateOriginals = 6,
  void Function(String)? log,
}) async {
  final root = Directory.systemTemp.createTempSync('studio_p4_bench_');
  final report = <String, Object?>{
    'startedAtUtc': DateTime.now().toUtc().toIso8601String(),
    'tempRoot': root.path,
    'originalMiBRequested': originalMiB,
  };
  try {
    final fxSw = Stopwatch()..start();
    final fx = await buildP4Fixture(
      root: root,
      originalMiB: originalMiB,
      duplicateOriginals: duplicateOriginals,
    );
    fxSw.stop();
    report['fixtureBuildMs'] = fxSw.elapsedMilliseconds;
    report['fixture'] = {
      'clips': (fx.relativeProject['clips'] as List).length,
      'mediaEntries': (fx.relativeProject['media'] as List).length,
      'assetPaths': fx.assetPaths.length,
      'uniqueOriginalMiB': _r(fx.uniqueOriginalBytes / _mib),
      'referencedAssetMiB': _r(fx.referencedBytes / _mib),
      'relativeDraftLeaks': ProjectAssetResolver.scanProjectJsonForAbsolutePaths(
              fx.relativeProject)
          .length,
    };
    log?.call('fixture built in ${fxSw.elapsedMilliseconds} ms');
    report['benchmark1_saveAutosave'] =
        await runSaveAutosaveBenchmark(fx, iterations: saveIterations);
    log?.call('benchmark 1 done');
    report['benchmark3_pathSync'] =
        await runPathSyncBenchmark(fx, iterations: pathIterations);
    log?.call('benchmark 3 done');
    report['benchmark2and4_archiveUnpack'] =
        await runArchiveAndUnpackBenchmark(fx, unpackIterations: unpackIterations);
    log?.call('benchmark 2/4 done');
  } finally {
    if (root.existsSync()) root.deleteSync(recursive: true);
    report['tempRootRemoved'] = !root.existsSync();
  }
  report['finishedAtUtc'] = DateTime.now().toUtc().toIso8601String();
  return report;
}

Map<String, Object?> environmentInfo() {
  var cpu = 'unknown';
  try {
    for (final line in File('/proc/cpuinfo').readAsLinesSync()) {
      if (line.startsWith('model name')) {
        cpu = line.split(':').last.trim();
        break;
      }
    }
  } catch (_) {}
  var memTotalKb = -1;
  try {
    for (final line in File('/proc/meminfo').readAsLinesSync()) {
      if (line.startsWith('MemTotal:')) {
        memTotalKb = int.parse(line.split(RegExp(r'\s+'))[1]);
        break;
      }
    }
  } catch (_) {}
  return {
    'cpuModel': cpu,
    'processors': Platform.numberOfProcessors,
    'memTotalMiB': memTotalKb > 0 ? (memTotalKb / 1024).round() : null,
    'os': Platform.operatingSystem,
    'osVersion': Platform.operatingSystemVersion,
    'dartVersion': Platform.version,
  };
}