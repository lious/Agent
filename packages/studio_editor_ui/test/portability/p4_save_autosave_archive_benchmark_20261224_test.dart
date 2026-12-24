// P4 regression test: save / autosave / streaming archive / path sync /
// unpack + reopen benchmarks on the real production code paths.
// Small payload (default 32 MiB unique originals) so `dart test` stays fast;
// the >= 1 GiB run is reproduced with
//   dart run tool/p4_save_autosave_archive_benchmark_20261224.dart --original-mib=1024
// 云端 Linux CPU 口径，不冒充 iOS / Android / macOS / Windows 真机沙盒验收。
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/p4_benchmark_harness_20261224.dart';

Map<String, dynamic> _m(Object? o) => o as Map<String, dynamic>;

void _expectStats(Object? raw, int iterations) {
  final s = _m(raw);
  expect(s['count'], iterations);
  final p50 = (s['p50Ms'] as num).toDouble();
  final p95 = (s['p95Ms'] as num).toDouble();
  final mx = (s['maxMs'] as num).toDouble();
  expect(p50, greaterThanOrEqualTo(0));
  expect(p95, greaterThanOrEqualTo(p50));
  expect(mx, greaterThanOrEqualTo(p95));
  expect((s['samplesMs'] as List).length, iterations);
}

void main() {
  late Map<String, Object?> report;
  const iterations = 32;
  final originalMiB =
      int.tryParse(Platform.environment['P4_TEST_ORIGINAL_MIB'] ?? '') ?? 32;

  setUpAll(() async {
    report = await runP4Benchmarks(
      originalMiB: originalMiB,
      saveIterations: iterations,
      pathIterations: iterations,
      unpackIterations: 3,
    );
    // Machine-readable evidence for the benchmark report.
    stdout.writeln('P4_BENCHMARK_JSON=${jsonEncode(report)}');
  });

  test('fixture is a 200-clip project with POSIX relative asset paths', () {
    final fx = _m(report['fixture']);
    expect(fx['clips'], 200);
    expect(fx['mediaEntries'], 30);
    expect(fx['relativeDraftLeaks'], 0);
  });

  test('benchmark 1: atomic save + debounced autosave latency and UI sync blocking',
      () {
    final b = _m(report['benchmark1_saveAutosave']);
    expect(b['iterations'], iterations);
    for (final k in [
      'atomicSaveTotal',
      'atomicSaveJsonEncodeSync',
      'atomicSaveWrite',
      'atomicSaveEventLoopStall',
      'autosaveDebouncedMarkToSaved',
      'autosaveEventLoopStall',
      'autosaveUiSnapshotSync',
      'flushTotal',
      'flushCallSyncBlocking',
    ]) {
      _expectStats(b[k], iterations);
    }
    expect(b['schedulerError'], isNull);
    // Every autosave + flush iteration really wrote through the scheduler.
    expect(b['schedulerWriteCount'], iterations * 2);
    expect(b['persistedLatestLabel'], b['expectedLatestLabel']);
    // Debounced autosave honours the production 1 s idle policy.
    expect(
      (_m(b['autosaveDebouncedMarkToSaved'])['minMs'] as num).toDouble(),
      greaterThanOrEqualTo(1000),
    );
  });

  test('benchmark 3: relative-path rewrite produces the persisted relative draft',
      () {
    final b = _m(report['benchmark3_pathSync']);
    _expectStats(b['absoluteToRelativeRewrite'], iterations);
    _expectStats(b['normalizeAndResolveAssetGraph'], iterations);
    expect(b['absoluteLeaksAfterRewrite'], 0);
    expect(b['matchesPersistedRelativeDraft'], isTrue);
  });

  test('benchmark 2: streaming archive dedups duplicates and reports RSS', () {
    final b = _m(report['benchmark2and4_archiveUnpack']);
    expect(b['duplicateOriginalRefs'], 6);
    expect(b['deduplicatedCount'], 6);
    expect(b['manifestDeduplicatedCount'], 6);
    expect(b['missingExternalRefs'], isEmpty);
    expect(b['packSyncedLeaks'], 0);
    expect((b['archiveFileBytes'] as num) > 0, isTrue);
    expect((b['packInputThroughputMiBPerSec'] as num) > 0, isTrue);
    expect((_m(b['memAfterPack'])['vmHwmKiB'] as num) > 0, isTrue);
    expect((b['packSampledPeakVmRssMiB'] as num) > 0, isTrue);
  });

  test('benchmark 4: unpack to fresh random dirs, checksums, reopen, all online',
      () {
    final b = _m(report['benchmark2and4_archiveUnpack']);
    final runs = (b['unpackRuns'] as List).map(_m).toList();
    expect(runs.length, 3);
    expect(runs.map((r) => r['destination']).toSet().length, 3);
    for (final r in runs) {
      expect(r['clips'], 200);
      expect(r['assetsOnline'], r['assetRefs']);
      expect(r['absoluteRefs'], 0);
      expect(r['absolutePathLeaks'], 0);
      expect(r['checksumsVerifiedByUnpack'], isTrue);
    }
    _expectStats(b['unpack'], 3);
    _expectStats(b['reopenResolveVerify'], 3);
  });

  test('temporary benchmark files are removed after the run', () {
    expect(report['tempRootRemoved'], isTrue);
    expect(Directory(report['tempRoot'] as String).existsSync(), isFalse);
  });
}
