import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<ProxyCacheException>().having((error) => error.code, 'code', code),
);

void expectCanonicalRoundtrip<T>(
  T original,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) hashOf,
  Map<String, Object?> Function(T value) toJson,
) {
  final restored = fromJson(toJson(original));
  expect(hashOf(restored), hashOf(original));
  expect(canonicalize(toJson(restored)), canonicalize(toJson(original)));
  expect(restored, equals(original));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
  expect(hashOf(original), startsWith('sha256:'));
  expect(hashOf(original).length, 7 + 64);
}

String hashOf(String label) {
  final units = label.codeUnits.isEmpty ? 'x'.codeUnits : label.codeUnits;
  final chars = [
    for (var i = 0; i < 64; i++)
      ((units[i % units.length] + i) % 16).toRadixString(16),
  ].join();
  return 'sha256:$chars';
}

ProxySourceAsset asset({
  required String id,
  int width = 1920,
  int height = 1080,
  double? frameRate = 30,
  int bitrateKbps = 8000,
  String codec = 'h264',
  int bitDepth = 8,
  int durationMs = 60000,
  String? hash,
}) => ProxySourceAsset(
  assetId: id,
  width: width,
  height: height,
  frameRate: frameRate,
  bitrateKbps: bitrateKbps,
  codec: codec,
  bitDepth: bitDepth,
  durationMs: durationMs,
  sourceContentHash: hash ?? hashOf(id),
);

ExistingProxyArtifact proxy({
  required String assetId,
  String policyId = ProxyPolicyIds.halfResH264Fast,
  String? hash,
  String? path,
  int sizeBytes = 1000000,
  bool isValid = true,
}) => ExistingProxyArtifact(
  assetId: assetId,
  policyId: policyId,
  sourceContentHash: hash ?? hashOf(assetId),
  path: path ?? 'proxies/$assetId.mp4',
  sizeBytes: sizeBytes,
  isValid: isValid,
);

CacheEntry cacheEntry({
  required String id,
  CacheCategory category = CacheCategory.proxy,
  int sizeBytes = 1000,
  int lastAccessedEpochMs = 1000,
  int? lastModifiedEpochMs,
  String? projectId,
  String? assetId,
  bool pinned = false,
}) => CacheEntry(
  entryId: id,
  category: category,
  sizeBytes: sizeBytes,
  lastAccessedEpochMs: lastAccessedEpochMs,
  lastModifiedEpochMs: lastModifiedEpochMs,
  projectId: projectId,
  assetId: assetId,
  pinned: pinned,
);

void main() {
  group('ProxyTranscodePolicy presets', () {
    test('exposes exactly three built-in presets with stable ids', () {
      expect(ProxyTranscodePolicy.builtInPresets, hasLength(3));
      expect(
        [for (final p in ProxyTranscodePolicy.builtInPresets) p.id],
        [
          ProxyPolicyIds.halfResH264Fast,
          ProxyPolicyIds.quarterResMobileEdit,
          ProxyPolicyIds.proresProxy1080p,
        ],
      );
      expect(
        ProxyTranscodePolicy.builtInById(ProxyPolicyIds.halfResH264Fast),
        same(ProxyTranscodePolicy.halfResH264Fast),
      );
      expect(
        ProxyTranscodePolicy.builtInByTier(ProxyProfileTier.proresProxy1080p),
        same(ProxyTranscodePolicy.proresProxy1080p),
      );
      expect(ProxyTranscodePolicy.builtInById('missing'), isNull);
    });

    test('half_res_h264_fast scales 0.5 and caps at 1080p H.264/MP4', () {
      final policy = ProxyTranscodePolicy.halfResH264Fast;
      expect(policy.target.scaleFactor, 0.5);
      expect(policy.target.maxWidth, 1920);
      expect(policy.target.maxHeight, 1080);
      expect(policy.target.videoCodec, 'h264');
      expect(policy.target.container, 'mp4');
      expect(policy.target.maxFrameRate, 60);

      final uhd = policy.resolveTarget(
        asset(id: 'uhd', width: 3840, height: 2160),
      );
      expect(uhd.width, 1920);
      expect(uhd.height, 1080);

      final hd = policy.resolveTarget(asset(id: 'hd'));
      expect(hd.width, 960);
      expect(hd.height, 540);

      expect(policy.target.resolveSize(800, 600), (400, 300));
    });

    test('quarter_res_mobile_edit scales 0.25 and caps at 720p', () {
      final policy = ProxyTranscodePolicy.quarterResMobileEdit;
      expect(policy.target.scaleFactor, 0.25);
      expect(policy.target.maxWidth, 1280);
      expect(policy.target.maxHeight, 720);
      expect(policy.target.maxFrameRate, 30);
      expect(policy.target.videoProfile, 'baseline');
      expect(
        policy.target.targetVideoBitrateKbps <
            ProxyTranscodePolicy.halfResH264Fast.target.targetVideoBitrateKbps,
        isTrue,
      );

      final uhd = policy.resolveTarget(
        asset(id: 'uhd', width: 3840, height: 2160),
      );
      expect(uhd.width, 960);
      expect(uhd.height, 540);

      final eightK = policy.resolveTarget(
        asset(id: 'eightk', width: 7680, height: 4320),
      );
      expect(eightK.width, 1280);
      expect(eightK.height, 720);
    });

    test('prores_proxy_1080p is intra-frame 1080p and never upscales', () {
      final policy = ProxyTranscodePolicy.proresProxy1080p;
      expect(policy.target.scaleFactor, 1);
      expect(policy.target.maxWidth, 1920);
      expect(policy.target.maxHeight, 1080);
      expect(policy.target.videoCodec, 'prores_proxy');
      expect(policy.target.videoProfile, 'apco');
      expect(policy.target.container, 'mov');
      expect(policy.target.maxFrameRate, isNull);

      final hd = policy.resolveTarget(
        asset(id: 'hd', width: 1280, height: 720),
      );
      expect(hd.width, 1280);
      expect(hd.height, 720);

      final uhd = policy.resolveTarget(
        asset(id: 'uhd', width: 3840, height: 2160, frameRate: 59.94),
      );
      expect(uhd.width, 1920);
      expect(uhd.height, 1080);
      expect(uhd.frameRate, 59.94);
    });

    test('target dimensions are even-aligned and never exceed the source', () {
      final policy = ProxyTranscodePolicy.halfResH264Fast;
      expect(policy.target.resolveSize(1921, 1081), (960, 540));
      expect(policy.target.resolveSize(4096, 2160), (1920, 1012));
      expect(policy.target.resolveSize(641, 361), (320, 180));
      expect(
        ProxyTranscodePolicy.proresProxy1080p.target.resolveSize(641, 361),
        (640, 360),
      );
      expect(
        ProxyTranscodePolicy.proresProxy1080p.target.resolveSize(640, 360),
        (640, 360),
      );
    });

    test('frame rate is capped but never raised', () {
      final half = ProxyTranscodePolicy.halfResH264Fast.target;
      expect(half.resolveFrameRate(24), 24);
      expect(half.resolveFrameRate(60), 60);
      expect(half.resolveFrameRate(120), 60);
      expect(
        ProxyTranscodePolicy.proresProxy1080p.target.resolveFrameRate(120),
        120,
      );
    });
  });

  group('ProxyTranscodePolicy trigger thresholds', () {
    final policy = ProxyTranscodePolicy.halfResH264Fast;

    test('triggers on 4K width or 4K pixel count', () {
      expect(
        policy.shouldGenerateProxy(asset(id: 'uhd', width: 3840, height: 2160)),
        isTrue,
      );
      expect(
        policy.triggerReasons(asset(id: 'uhd', width: 3840, height: 2160)),
        contains(ProxyCacheCodes.triggerResolution),
      );
      // Width >= 3840 even when pixel count is below 3840x2160.
      expect(
        policy.shouldGenerateProxy(
          asset(id: 'wide', width: 3840, height: 1080),
        ),
        isTrue,
      );
      // 3000x3000 exceeds the 4K pixel floor without a 3840 width.
      expect(
        policy.shouldGenerateProxy(
          asset(id: 'square', width: 3000, height: 3000),
        ),
        isTrue,
      );
      expect(
        policy.shouldGenerateProxy(asset(id: 'hd', width: 1920, height: 1080)),
        isFalse,
      );
      expect(
        policy.shouldGenerateProxy(asset(id: 'qhd', width: 2560, height: 1440)),
        isFalse,
      );
    });

    test(
      'triggers on 10-bit HEVC, AV1, RAW, high frame rate and high bitrate',
      () {
        expect(
          policy.shouldGenerateProxy(
            asset(id: 'hevc10', codec: 'H.265', bitDepth: 10),
          ),
          isTrue,
        );
        expect(
          policy.triggerReasons(
            asset(id: 'hevc10', codec: 'H.265', bitDepth: 10),
          ),
          containsAll([
            ProxyCacheCodes.triggerCodec,
            ProxyCacheCodes.triggerBitDepth,
          ]),
        );
        expect(
          policy.shouldGenerateProxy(
            asset(id: 'hevc8', codec: 'hevc', bitDepth: 8),
          ),
          isTrue,
        );
        expect(
          policy.shouldGenerateProxy(asset(id: 'av1', codec: 'AV1')),
          isTrue,
        );
        expect(
          policy.shouldGenerateProxy(asset(id: 'raw', codec: 'BRAW')),
          isTrue,
        );
        expect(
          policy.shouldGenerateProxy(asset(id: 'hipps', frameRate: 120)),
          isTrue,
        );
        expect(
          policy.triggerReasons(asset(id: 'hipps', frameRate: 120)),
          contains(ProxyCacheCodes.triggerFrameRate),
        );
        expect(
          policy.shouldGenerateProxy(asset(id: '60fps', frameRate: 60)),
          isFalse,
        );
        expect(
          policy.shouldGenerateProxy(asset(id: 'hot', bitrateKbps: 80000)),
          isTrue,
        );
        expect(
          policy.triggerReasons(asset(id: 'hot', bitrateKbps: 80000)),
          contains(ProxyCacheCodes.triggerBitrate),
        );
        expect(
          policy.shouldGenerateProxy(asset(id: '10bit-avc', bitDepth: 10)),
          isTrue,
        );
      },
    );

    test('quarter-res bitrate floor is more sensitive than half-res', () {
      final mid = asset(id: 'mid', bitrateKbps: 30000);
      expect(
        ProxyTranscodePolicy.halfResH264Fast.shouldGenerateProxy(mid),
        isFalse,
      );
      expect(
        ProxyTranscodePolicy.quarterResMobileEdit.shouldGenerateProxy(mid),
        isTrue,
      );
    });
  });

  group('ProxyTranscodePolicy volume estimate', () {
    test('uses bitrate x duration + audio + container overhead', () {
      final spec = ProxyTranscodePolicy.halfResH264Fast.target;
      // 1920x1080 @ 30 fps uses the reference 8000 kbps plus 128 audio.
      final bytes = spec.estimateOutputBytes(
        durationMs: 10000,
        width: 1920,
        height: 1080,
        frameRate: 30,
      );
      const payload = (8000 + 128) * 10000 ~/ 8;
      const overhead = payload * 10 ~/ 1000;
      expect(bytes, payload + overhead);
      expect(
        spec.estimateOutputBytes(durationMs: 0, width: 1920, height: 1080),
        0,
      );
    });

    test('saturates huge products at the JS-safe integer maximum', () {
      final custom = ProxyTargetSpec(
        scaleFactor: 1,
        maxWidth: 1920,
        maxHeight: 1080,
        videoCodec: 'h264',
        container: 'mp4',
        targetVideoBitrateKbps: 100000000,
        targetAudioBitrateKbps: 100000000,
        containerOverheadPermille: 10,
      );
      final bytes = custom.estimateOutputBytes(
        durationMs: 1000000000,
        width: 1920,
        height: 1080,
        frameRate: 30,
      );
      expect(bytes, lessThanOrEqualTo(proxyCacheMaxSafeInt));
      expect(bytes, proxyCacheMaxSafeInt);
    });
  });

  group('ProxyTranscodePlanner', () {
    const planner = ProxyTranscodePlanner();
    final policy = ProxyTranscodePolicy.halfResH264Fast;

    test('classifies skip, reuse, generate and rebuild paths', () {
      final hd = asset(id: 'clip-hd');
      final fresh = asset(id: 'clip-fresh', width: 3840, height: 2160);
      final missing = asset(id: 'clip-missing', width: 3840, height: 2160);
      final stale = asset(
        id: 'clip-stale',
        width: 3840,
        height: 2160,
        hash: hashOf('clip-stale-v2'),
      );
      final invalid = asset(id: 'clip-invalid', width: 3840, height: 2160);
      final mismatch = asset(id: 'clip-mismatch', width: 3840, height: 2160);

      final plan = planner.plan(
        policy: policy,
        assets: [hd, fresh, missing, stale, invalid, mismatch],
        existingProxies: [
          proxy(assetId: 'clip-fresh'),
          proxy(
            assetId: 'clip-stale',
            hash: hashOf('clip-stale-old'),
            sizeBytes: 5000,
          ),
          proxy(assetId: 'clip-invalid', isValid: false, sizeBytes: 2000),
          proxy(
            assetId: 'clip-mismatch',
            policyId: ProxyPolicyIds.proresProxy1080p,
            sizeBytes: 3000,
          ),
        ],
      );

      expect(
        plan.decisionFor('clip-hd')!.action,
        ProxyPlanAction.skipNotNeeded,
      );
      expect(
        plan.decisionFor('clip-fresh')!.action,
        ProxyPlanAction.reuseValid,
      );
      expect(
        plan.decisionFor('clip-missing')!.action,
        ProxyPlanAction.generateNew,
      );
      expect(
        plan.decisionFor('clip-stale')!.action,
        ProxyPlanAction.rebuildStale,
      );
      expect(
        plan.decisionFor('clip-invalid')!.action,
        ProxyPlanAction.rebuildStale,
      );
      expect(
        plan.decisionFor('clip-mismatch')!.action,
        ProxyPlanAction.rebuildStale,
      );
      expect(
        plan.decisionFor('clip-stale')!.reasons,
        contains(ProxyCacheCodes.rebuildHashMismatch),
      );
      expect(
        plan.decisionFor('clip-invalid')!.reasons,
        contains(ProxyCacheCodes.rebuildInvalid),
      );
      expect(
        plan.decisionFor('clip-mismatch')!.reasons,
        contains(ProxyCacheCodes.rebuildPolicyMismatch),
      );

      expect(plan.summary.skipNotNeededCount, 1);
      expect(plan.summary.reuseValidCount, 1);
      expect(plan.summary.generateNewCount, 1);
      expect(plan.summary.rebuildStaleCount, 3);
      expect(plan.jobs, hasLength(4));
      expect(
        [for (final job in plan.jobs) job.assetId],
        containsAll([
          'clip-missing',
          'clip-stale',
          'clip-invalid',
          'clip-mismatch',
        ]),
      );
      expect(plan.estimatedReclaimedBytes, 5000 + 2000 + 3000);
      expect(plan.estimatedAddedBytes, greaterThan(0));
      expect(
        plan.estimatedNetDeltaBytes,
        plan.estimatedAddedBytes - plan.estimatedReclaimedBytes,
      );
      expect(plan.summary.estimatedAddedBytes, plan.estimatedAddedBytes);
    });

    test('sorts the transcode queue by priority then pixels then assetId', () {
      final generateSmall = asset(
        id: 'gen-b',
        width: 3840,
        height: 2160,
        durationMs: 1000,
      );
      final generateLarge = asset(
        id: 'gen-a',
        width: 7680,
        height: 4320,
        durationMs: 1000,
      );
      final rebuild = asset(id: 'reb-z', width: 3840, height: 2160);
      final plan = planner.plan(
        policy: policy,
        assets: [generateSmall, rebuild, generateLarge],
        existingProxies: [proxy(assetId: 'reb-z', hash: hashOf('old'))],
      );
      expect(
        [for (final job in plan.jobs) job.assetId],
        ['reb-z', 'gen-a', 'gen-b'],
      );
      expect(plan.jobs.first.action, ProxyPlanAction.rebuildStale);
      expect(plan.jobs.first.priority, greaterThan(plan.jobs[1].priority));
    });

    test('rejects duplicate source asset ids', () {
      expect(
        () => planner.plan(
          policy: policy,
          assets: [
            asset(id: 'dup'),
            asset(id: 'dup', width: 3840, height: 2160),
          ],
        ),
        throwsCode(ProxyCacheCodes.duplicateId),
      );
    });

    test('normalizes content hashes and rejects invalid digests', () {
      final raw = 'A' * 64;
      final item = ProxySourceAsset(
        assetId: 'norm',
        width: 1920,
        height: 1080,
        codec: 'h264',
        durationMs: 1000,
        sourceContentHash: raw,
      );
      expect(item.sourceContentHash, 'sha256:${'a' * 64}');
      expect(
        () => ProxySourceAsset(
          assetId: 'bad',
          width: 1920,
          height: 1080,
          codec: 'h264',
          durationMs: 1000,
          sourceContentHash: 'not-a-hash',
        ),
        throwsCode(ProxyCacheCodes.invalidHash),
      );
    });
  });

  group('CacheLifecycleManager', () {
    const manager = CacheLifecycleManager();
    const now = 1 * 24 * 60 * 60 * 1000; // day 1

    test('evicts non-protected orphans first even when under quota', () {
      final plan = manager.plan(
        policy: CachePolicy.bytes(maxQuotaBytes: 100000, maxRetentionDays: 30),
        nowEpochMs: now,
        entries: [
          cacheEntry(
            id: 'keep-proxy',
            sizeBytes: 100,
            lastAccessedEpochMs: now,
          ),
          cacheEntry(
            id: 'orphan-a',
            category: CacheCategory.orphan,
            sizeBytes: 40,
            lastAccessedEpochMs: now,
          ),
          cacheEntry(
            id: 'orphan-b',
            category: CacheCategory.orphan,
            sizeBytes: 50,
            lastAccessedEpochMs: now,
          ),
        ],
      );
      expect(plan.evicted.map((d) => d.entry.entryId), [
        'orphan-a',
        'orphan-b',
      ]);
      expect(
        plan.evicted.map((d) => d.reason),
        everyElement(CacheEvictionReason.orphan),
      );
      expect(plan.reclaimedBytes, 90);
      expect(plan.retainedBytes, 100);
      expect(plan.scannedBytes, 190);
      expect(plan.quotaSatisfied, isTrue);
    });

    test('can disable orphan-first eviction', () {
      final plan = manager.plan(
        policy: CachePolicy.bytes(
          maxQuotaBytes: 100000,
          maxRetentionDays: 30,
          evictOrphansFirst: false,
        ),
        nowEpochMs: now,
        entries: [
          cacheEntry(
            id: 'orphan-fresh',
            category: CacheCategory.orphan,
            sizeBytes: 40,
            lastAccessedEpochMs: now,
          ),
        ],
      );
      expect(plan.evicted, isEmpty);
      expect(plan.retainedBytes, 40);
    });

    test('evicts TTL-expired entries using the explicit nowEpochMs', () {
      final plan = manager.plan(
        policy: CachePolicy.bytes(maxQuotaBytes: 100000, maxRetentionDays: 2),
        nowEpochMs: 5 * proxyCacheDayDurationMs,
        entries: [
          cacheEntry(
            id: 'fresh',
            sizeBytes: 10,
            lastAccessedEpochMs: 4 * proxyCacheDayDurationMs,
          ),
          cacheEntry(
            id: 'old',
            sizeBytes: 20,
            lastAccessedEpochMs: 1 * proxyCacheDayDurationMs,
            lastModifiedEpochMs: 1 * proxyCacheDayDurationMs,
          ),
          cacheEntry(
            id: 'touched',
            sizeBytes: 30,
            lastAccessedEpochMs: 1 * proxyCacheDayDurationMs,
            lastModifiedEpochMs: 4 * proxyCacheDayDurationMs,
          ),
        ],
      );
      expect(plan.evicted.map((d) => d.entry.entryId), ['old']);
      expect(plan.evicted.single.reason, CacheEvictionReason.ttlExpired);
      expect(plan.retained.map((d) => d.entry.entryId), ['fresh', 'touched']);
    });

    test('LRU quota eviction is ordered by lastAccessed then entryId', () {
      final plan = manager.plan(
        policy: CachePolicy.bytes(maxQuotaBytes: 50, maxRetentionDays: 365),
        nowEpochMs: now,
        entries: [
          cacheEntry(id: 'c-new', sizeBytes: 20, lastAccessedEpochMs: 3000),
          cacheEntry(id: 'a-old', sizeBytes: 20, lastAccessedEpochMs: 1000),
          cacheEntry(id: 'b-old', sizeBytes: 20, lastAccessedEpochMs: 1000),
          cacheEntry(id: 'd-mid', sizeBytes: 20, lastAccessedEpochMs: 2000),
        ],
      );
      // 80 bytes scanned, quota 50: evict a-old then b-old (same time, entryId).
      expect(plan.evicted.map((d) => d.entry.entryId).toList(), [
        'a-old',
        'b-old',
      ]);
      expect(
        plan.evicted.map((d) => d.reason),
        everyElement(CacheEvictionReason.lruQuota),
      );
      expect(plan.retainedBytes, 40);
      expect(plan.reclaimedBytes, 40);
      expect(plan.quotaSatisfied, isTrue);
      expect(plan.quotaExceededByProtected, isFalse);
    });

    test('pinned, active project and locked assets are never evicted', () {
      final plan = manager.plan(
        policy: CachePolicy.bytes(maxQuotaBytes: 10, maxRetentionDays: 1),
        nowEpochMs: 10 * proxyCacheDayDurationMs,
        activeProjectIds: const ['proj-open'],
        lockedAssetIds: const ['asset-lock'],
        entries: [
          cacheEntry(
            id: 'pinned-old',
            sizeBytes: 20,
            lastAccessedEpochMs: 0,
            pinned: true,
          ),
          cacheEntry(
            id: 'active-old',
            sizeBytes: 20,
            lastAccessedEpochMs: 0,
            projectId: 'proj-open',
          ),
          cacheEntry(
            id: 'locked-old',
            sizeBytes: 20,
            lastAccessedEpochMs: 0,
            assetId: 'asset-lock',
          ),
          cacheEntry(id: 'victim', sizeBytes: 20, lastAccessedEpochMs: 0),
        ],
      );
      expect(plan.evicted.map((d) => d.entry.entryId), ['victim']);
      expect(plan.retained.map((d) => d.entry.entryId).toList(), [
        'active-old',
        'locked-old',
        'pinned-old',
      ]);
      expect(
        plan.decisionForProtected('pinned-old'),
        contains(ProxyCacheCodes.protectedPinned),
      );
      expect(
        plan.retained
            .firstWhere((d) => d.entry.entryId == 'pinned-old')
            .protectionReasons,
        contains(ProxyCacheCodes.protectedPinned),
      );
      expect(
        plan.retained
            .firstWhere((d) => d.entry.entryId == 'active-old')
            .protectionReasons,
        contains(ProxyCacheCodes.protectedActiveProject),
      );
      expect(
        plan.retained
            .firstWhere((d) => d.entry.entryId == 'locked-old')
            .protectionReasons,
        contains(ProxyCacheCodes.protectedLockedAsset),
      );
      expect(plan.quotaSatisfied, isFalse);
      expect(plan.quotaExceededByProtected, isTrue);
      expect(plan.retainedBytes, 60);
      expect(plan.reclaimedBytes, 20);
    });

    test(
      'protected categories are retained and flagged when they exceed quota',
      () {
        final plan = manager.plan(
          policy: CachePolicy.megabytes(
            maxQuotaMegabytes: 0,
            maxRetentionDays: 30,
            protectedCategories: const [CacheCategory.waveformThumbnail],
          ),
          nowEpochMs: now,
          entries: [
            cacheEntry(
              id: 'wave',
              category: CacheCategory.waveformThumbnail,
              sizeBytes: 500,
              lastAccessedEpochMs: 0,
            ),
            cacheEntry(
              id: 'preview',
              category: CacheCategory.renderPreview,
              sizeBytes: 500,
              lastAccessedEpochMs: 0,
            ),
          ],
        );
        expect(plan.evicted.map((d) => d.entry.entryId), ['preview']);
        expect(plan.retained.single.entry.entryId, 'wave');
        expect(plan.retained.single.protectionReasons, [
          ProxyCacheCodes.protectedCategory,
        ]);
        expect(plan.quotaExceededByProtected, isTrue);
        expect(plan.quotaSatisfied, isFalse);
        expect(
          CachePolicy.gigabytes(
            maxQuotaGigabytes: 2,
            maxRetentionDays: 7,
          ).maxQuotaBytes,
          2000000000,
        );
      },
    );

    test('category stats and decision lists are deterministically ordered', () {
      final plan = manager.plan(
        policy: CachePolicy.bytes(maxQuotaBytes: 100, maxRetentionDays: 30),
        nowEpochMs: now,
        entries: [
          cacheEntry(
            id: 'z-orphan',
            category: CacheCategory.orphan,
            sizeBytes: 10,
          ),
          cacheEntry(id: 'm-proxy', sizeBytes: 20, lastAccessedEpochMs: now),
          cacheEntry(
            id: 'a-wave',
            category: CacheCategory.waveformThumbnail,
            sizeBytes: 30,
            lastAccessedEpochMs: now,
          ),
        ],
      );
      expect(
        [for (final d in plan.decisions) d.entry.entryId],
        ['a-wave', 'm-proxy', 'z-orphan'],
      );
      expect(
        [for (final s in plan.categoryStats) s.category],
        [
          CacheCategory.orphan,
          CacheCategory.proxy,
          CacheCategory.renderPreview,
          CacheCategory.waveformThumbnail,
        ],
      );
      final orphanStats = plan.categoryStats.firstWhere(
        (s) => s.category == CacheCategory.orphan,
      );
      expect(orphanStats.evictedCount, 1);
      expect(orphanStats.evictedBytes, 10);
    });
  });

  group('canonical JSON round-trips', () {
    test('policies, thresholds and target specs are stable', () {
      for (final policy in ProxyTranscodePolicy.builtInPresets) {
        expectCanonicalRoundtrip(
          policy,
          ProxyTranscodePolicy.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
        expectCanonicalRoundtrip(
          policy.thresholds,
          ProxyTriggerThresholds.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
        expectCanonicalRoundtrip(
          policy.target,
          ProxyTargetSpec.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
      }
    });

    test('transcode plans and supporting models are stable', () {
      const planner = ProxyTranscodePlanner();
      final plan = planner.plan(
        policy: ProxyTranscodePolicy.halfResH264Fast,
        assets: [
          asset(id: 'skip'),
          asset(id: 'reuse', width: 3840, height: 2160),
          asset(id: 'fresh', width: 3840, height: 2160),
          asset(
            id: 'stale',
            width: 3840,
            height: 2160,
            hash: hashOf('stale-v2'),
          ),
        ],
        existingProxies: [
          proxy(assetId: 'reuse'),
          proxy(assetId: 'stale', hash: hashOf('stale-v1'), sizeBytes: 4096),
        ],
      );
      expectCanonicalRoundtrip(
        plan,
        ProxyTranscodePlan.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        plan.jobs.first,
        ProxyTranscodeJob.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        plan.decisions.first,
        ProxyPlanDecision.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        plan.summary,
        ProxyTranscodePlanSummary.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });

    test('cache policies, entries and eviction plans are stable', () {
      const manager = CacheLifecycleManager();
      final policy = CachePolicy.megabytes(
        maxQuotaMegabytes: 1,
        maxRetentionDays: 7,
        protectedCategories: const [CacheCategory.renderPreview],
      );
      final plan = manager.plan(
        policy: policy,
        nowEpochMs: 10 * proxyCacheDayDurationMs,
        activeProjectIds: const ['proj-b', 'proj-a'],
        lockedAssetIds: const ['asset-lock'],
        entries: [
          cacheEntry(
            id: 'e-pin',
            sizeBytes: 100,
            pinned: true,
            lastAccessedEpochMs: 0,
          ),
          cacheEntry(
            id: 'e-orphan',
            category: CacheCategory.orphan,
            sizeBytes: 200,
            lastAccessedEpochMs: 0,
          ),
          cacheEntry(
            id: 'e-lock',
            sizeBytes: 50,
            assetId: 'asset-lock',
            lastAccessedEpochMs: 0,
          ),
        ],
      );
      expectCanonicalRoundtrip(
        policy,
        CachePolicy.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        plan.decisions.first.entry,
        CacheEntry.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expectCanonicalRoundtrip(
        plan,
        CacheEvictionPlan.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expect(plan.activeProjectIds, ['proj-a', 'proj-b']);
    });
  });

  group('construction guards', () {
    test(
      'CachePolicy SI constructors convert MB and GB with overflow checks',
      () {
        expect(
          CachePolicy.megabytes(
            maxQuotaMegabytes: 3,
            maxRetentionDays: 1,
          ).maxQuotaBytes,
          3000000,
        );
        expect(
          CachePolicy.gigabytes(
            maxQuotaGigabytes: 1,
            maxRetentionDays: 1,
          ).maxQuotaBytes,
          1000000000,
        );
        expect(
          () => CachePolicy.gigabytes(
            maxQuotaGigabytes: 10000000,
            maxRetentionDays: 1,
          ),
          throwsCode(ProxyCacheCodes.invalidRange),
        );
      },
    );

    test('rejects negative sizes and empty identifiers', () {
      expect(
        () => asset(id: 'neg', width: -1),
        throwsCode(ProxyCacheCodes.invalidRange),
      );
      expect(
        () => cacheEntry(id: 'bad size', sizeBytes: 1),
        throwsCode(ProxyCacheCodes.invalidId),
      );
    });
  });
}

extension on CacheEvictionPlan {
  List<String> decisionForProtected(String entryId) =>
      retained.firstWhere((d) => d.entry.entryId == entryId).protectionReasons;
}
