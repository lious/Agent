import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

const _hashA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

ClipDependencyInput _clipA({
  List<ClipEffectSpec> visualEffects = const [
    ClipEffectSpec(
      effectId: 'fx-crop',
      type: 'crop',
      enabled: true,
      order: 0,
      parameters: {'left': 0.1, 'right': 0.1},
    ),
    ClipEffectSpec(
      effectId: 'fx-color',
      type: 'colorBasic',
      enabled: true,
      order: 1,
      parameters: {'exposure': 0.25},
    ),
  ],
  Map<String, Object?> denoiseParams = const {'preset': 'podcast'},
  bool includeAiCutout = true,
  bool includeAiMaskTracking = true,
  bool includeAiDenoise = true,
  bool includeLocalAsr = true,
  bool includeSmartPreRender = true,
  bool includeExportRender = true,
}) {
  return ClipDependencyInput(
    clipId: 'clip-a',
    sourceContentHash: _hashA,
    sourceStartUs: 0,
    sourceEndUs: 5000000,
    speed: 1.0,
    visualEffects: visualEffects,
    includeAiCutout: includeAiCutout,
    includeAiMaskTracking: includeAiMaskTracking,
    includeAiDenoise: includeAiDenoise,
    aiDenoiseParams: denoiseParams,
    includeLocalAsr: includeLocalAsr,
    includeSmartPreRender: includeSmartPreRender,
    includeExportRender: includeExportRender,
  );
}

void main() {
  group('Group A #4 T1: EffectDependencyGraph construction, topology & cycle guard', () {
    test('builds visual chain (crop -> colorBasic -> aiCutout -> aiMaskTracking) and independent audio chain (aiDenoise -> localAsr)', () {
      final graph = EffectDependencyGraph.build([_clipA()]);

      final sourceId = EffectDependencyGraph.sourceNodeId('clip-a');
      final cropId = EffectDependencyGraph.effectNodeId('clip-a', 'fx-crop');
      final colorId = EffectDependencyGraph.effectNodeId('clip-a', 'fx-color');
      final cutoutId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiCutout);
      final trackId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiMaskTracking);
      final denoiseId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiDenoise);
      final asrId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.localAsr);
      final prerenderId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.smartPreRender);
      final exportId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.exportRender);

      expect(graph.topologicalIndexOf(sourceId), lessThan(graph.topologicalIndexOf(cropId)));
      expect(graph.topologicalIndexOf(cropId), lessThan(graph.topologicalIndexOf(colorId)));
      expect(graph.topologicalIndexOf(colorId), lessThan(graph.topologicalIndexOf(cutoutId)));
      expect(graph.topologicalIndexOf(cutoutId), lessThan(graph.topologicalIndexOf(trackId)));
      expect(graph.topologicalIndexOf(sourceId), lessThan(graph.topologicalIndexOf(denoiseId)));
      expect(graph.topologicalIndexOf(denoiseId), lessThan(graph.topologicalIndexOf(asrId)));
      expect(graph.topologicalIndexOf(trackId), lessThan(graph.topologicalIndexOf(prerenderId)));
      expect(graph.topologicalIndexOf(asrId), lessThan(graph.topologicalIndexOf(exportId)));

      // Audio chain does not depend on visual effects.
      expect(graph.upstreamOf(denoiseId), equals([sourceId]));
      expect(graph.upstreamOf(asrId), equals([denoiseId]));
      // Visual chain connects sequentially.
      expect(graph.upstreamOf(cutoutId), equals([colorId]));
      expect(graph.upstreamOf(trackId), equals([cutoutId]));
    });

    test('fails closed with EFFECT_DEPENDENCY_CYCLE when a cycle is introduced', () {
      final cutoutId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiCutout);
      final cropId = EffectDependencyGraph.effectNodeId('clip-a', 'fx-crop');

      expect(
        () => EffectDependencyGraph.build(
          [_clipA()],
          extraEdges: [
            EffectDependencyEdge(fromNodeId: cutoutId, toNodeId: cropId),
          ],
        ),
        throwsA(
          isA<EffectDependencyCycleException>().having(
            (e) => e.code,
            'code',
            kEffectDependencyCycleErrorCode,
          ),
        ),
      );
    });
  });

  group('Group A #4 T2: upstream visual effect modify / delete / disable / reorder', () {
    test('modifying colorBasic invalidates cutout & tracking in topo order, leaving crop and audio untouched', () {
      final before = EffectDependencyGraph.build([_clipA()]);
      final after = EffectDependencyGraph.build([
        _clipA(
          visualEffects: const [
            ClipEffectSpec(
              effectId: 'fx-crop',
              type: 'crop',
              enabled: true,
              order: 0,
              parameters: {'left': 0.1, 'right': 0.1},
            ),
            ClipEffectSpec(
              effectId: 'fx-color',
              type: 'colorBasic',
              enabled: true,
              order: 1,
              parameters: {'exposure': 0.8},
            ),
          ],
        ),
      ]);

      final diff = diffEffectDependencyGraphs(before, after);
      final cropId = EffectDependencyGraph.effectNodeId('clip-a', 'fx-crop');
      final colorId = EffectDependencyGraph.effectNodeId('clip-a', 'fx-color');
      final cutoutId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiCutout);
      final trackId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiMaskTracking);
      final denoiseId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiDenoise);
      final asrId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.localAsr);

      expect(diff.directlyChangedNodeIds, contains(colorId));
      expect(diff.directlyChangedNodeIds, isNot(contains(cropId)));
      expect(diff.invalidatedDownstreamNodeIds, containsAllInOrder([cutoutId, trackId]));
      expect(diff.unaffectedNodeIds, containsAll([cropId, denoiseId, asrId]));
    });

    test('disabling, deleting, or reordering non-fixed visual effects invalidates downstream visual AI', () {
      final before = EffectDependencyGraph.build([
        _clipA(
          visualEffects: const [
            ClipEffectSpec(
              effectId: 'fx-blur',
              type: 'blur',
              enabled: true,
              order: 0,
              parameters: {'radius': 4.0},
            ),
            ClipEffectSpec(
              effectId: 'fx-lut',
              type: 'lut',
              enabled: true,
              order: 1,
              parameters: {'strength': 0.7},
            ),
          ],
        ),
      ]);

      // Disable fx-blur
      final disabled = EffectDependencyGraph.build([
        _clipA(
          visualEffects: const [
            ClipEffectSpec(
              effectId: 'fx-blur',
              type: 'blur',
              enabled: false,
              order: 0,
              parameters: {'radius': 4.0},
            ),
            ClipEffectSpec(
              effectId: 'fx-lut',
              type: 'lut',
              enabled: true,
              order: 1,
              parameters: {'strength': 0.7},
            ),
          ],
        ),
      ]);
      final cutoutId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiCutout);
      final trackId = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiMaskTracking);

      expect(
        diffEffectDependencyGraphs(before, disabled).invalidatedDownstreamNodeIds,
        containsAllInOrder([cutoutId, trackId]),
      );

      // Delete fx-lut
      final deleted = EffectDependencyGraph.build([
        _clipA(
          visualEffects: const [
            ClipEffectSpec(
              effectId: 'fx-blur',
              type: 'blur',
              enabled: true,
              order: 0,
              parameters: {'radius': 4.0},
            ),
          ],
        ),
      ]);
      expect(
        diffEffectDependencyGraphs(before, deleted).invalidatedDownstreamNodeIds,
        containsAllInOrder([cutoutId, trackId]),
      );

      // Reorder fx-lut before fx-blur
      final reordered = EffectDependencyGraph.build([
        _clipA(
          visualEffects: const [
            ClipEffectSpec(
              effectId: 'fx-lut',
              type: 'lut',
              enabled: true,
              order: 0,
              parameters: {'strength': 0.7},
            ),
            ClipEffectSpec(
              effectId: 'fx-blur',
              type: 'blur',
              enabled: true,
              order: 1,
              parameters: {'radius': 4.0},
            ),
          ],
        ),
      ]);
      expect(
        diffEffectDependencyGraphs(before, reordered).invalidatedDownstreamNodeIds,
        containsAllInOrder([cutoutId, trackId]),
      );
    });
  });

  group('Group A #4 T3: cross-clip and audio/video branch isolation', () {
    test('editing clip-a visual effect leaves clip-b and clip-a audio chain unaffected; editing clip-a denoise invalidates clip-a ASR only', () {
      final clipB = ClipDependencyInput(
        clipId: 'clip-b',
        sourceContentHash: _hashB,
        sourceStartUs: 0,
        sourceEndUs: 4000000,
        speed: 1.0,
        includeAiCutout: true,
        includeAiMaskTracking: true,
        includeAiDenoise: true,
        includeLocalAsr: true,
      );

      final before = EffectDependencyGraph.build([_clipA(), clipB]);
      final afterDenoise = EffectDependencyGraph.build([
        _clipA(denoiseParams: const {'preset': 'strong_denoise'}),
        clipB,
      ]);

      final diff = diffEffectDependencyGraphs(before, afterDenoise);
      final denoiseA = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiDenoise);
      final asrA = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.localAsr);
      final cutoutA = EffectDependencyGraph.stageNodeId('clip-a', EffectDependencyStage.aiCutout);
      final cutoutB = EffectDependencyGraph.stageNodeId('clip-b', EffectDependencyStage.aiCutout);
      final asrB = EffectDependencyGraph.stageNodeId('clip-b', EffectDependencyStage.localAsr);

      expect(diff.directlyChangedNodeIds, contains(denoiseA));
      expect(diff.invalidatedDownstreamNodeIds, contains(asrA));
      expect(diff.invalidatedDownstreamNodeIds, isNot(contains(cutoutA)));
      expect(diff.unaffectedNodeIds, containsAll([cutoutA, cutoutB, asrB]));
    });
  });

  group('Group A #4 Desktop FfmpegEffectChainProcessor', () {
    test('writes deterministic fingerprint path on success and fails honestly without source fallback on error', () async {
      final commands = <List<String>>[];
      final processor = FfmpegEffectChainProcessor(
        outputDirectory: '/tmp/studio-test-effect-chains',
        processRunner: (binary, args) async {
          commands.add([binary, ...args]);
          return const FfmpegProcessOutcome(exitCode: 0, stderr: '');
        },
      );

      final ok = await processor.process(
        const EffectChainProcessRequest(
          clipId: 'clip-a',
          sourcePath: '/media/clip-a.mp4',
          sourceStartUs: 1000000,
          sourceEndUs: 3000000,
          inputFingerprint: 'fp1234567890abcdef',
          effects: [
            ClipEffectSpec(
              effectId: 'fx-color',
              type: 'colorBasic',
              enabled: true,
              order: 0,
              parameters: {'exposure': 0.3},
            ),
          ],
        ),
      );

      expect(ok.isOk, isTrue);
      expect(ok.outputPath, contains('fp1234567890abcd'));
      expect(commands, hasLength(1));

      final failing = FfmpegEffectChainProcessor(
        outputDirectory: '/tmp/studio-test-effect-chains',
        processRunner: (binary, args) async {
          return const FfmpegProcessOutcome(
            exitCode: 1,
            stderr: 'ffmpeg failed',
          );
        },
      );

      final fail = await failing.process(
        const EffectChainProcessRequest(
          clipId: 'clip-a',
          sourcePath: '/media/clip-a.mp4',
          sourceStartUs: 0,
          sourceEndUs: 2000000,
          inputFingerprint: 'fp9999999999999999',
          effects: [
            ClipEffectSpec(
              effectId: 'fx-crop',
              type: 'crop',
              enabled: true,
              order: 0,
              parameters: {'left': 0.1},
            ),
          ],
        ),
      );

      expect(fail.isOk, isFalse);
      expect(fail.outputPath, isNull);
      expect(fail.errorCode, isNotNull);
    });
  });
}
