import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_render_node_probe/studio_render_node_probe.dart';
import 'package:test/test.dart';

/// ADR 0603 — RenderNodeGraphAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

RenderNodeDraft source({
  String id = 'src-1',
  List<String> inputs = const [],
  String? fingerprint = 'fp-src',
  Map<String, String>? identity,
}) =>
    RenderNodeDraft(
      id: id,
      kind: 'SourceNode',
      identity: identity ??
          const {
            'assetVersion': '1',
            'streamId': 'v0',
            'sourceAt': '0',
            'decoderLease': 'lease-1',
          },
      extent: '1920x1080',
      pixelFormat: 'rgba8',
      color: 'srgb',
      alphaMode: 'premul',
      inputIds: inputs,
      fingerprint: fingerprint,
    );

void main() {
  final a = RenderNodeGraphAdmission();

  test('L0603 EXC.RENDER_NODE_UNKNOWN', () {
    expect(
      () => a.admit(RenderNodeGraphRequest(
        nodes: [
          const RenderNodeDraft(
            id: 'x',
            kind: 'MysteryNode',
            extent: '1x1',
            pixelFormat: 'rgba8',
            color: 'srgb',
            alphaMode: 'opaque',
            fingerprint: 'fp',
          ),
        ],
        cacheKey: 'fp',
      )),
      code('RENDER_NODE_UNKNOWN'),
    );
  });

  test('L0603 EXC.RENDER_NODE_IDENTITY_REQUIRED empty id', () {
    expect(
      () => a.admit(RenderNodeGraphRequest(
        nodes: [source(id: '')],
        cacheKey: 'fp-src',
      )),
      code('RENDER_NODE_IDENTITY_REQUIRED'),
    );
  });

  test('L0603 EXC.RENDER_NODE_IDENTITY_REQUIRED missing field', () {
    expect(
      () => a.admit(RenderNodeGraphRequest(
        nodes: [
          source(identity: const {
            'assetVersion': '1',
            'streamId': 'v0',
            'sourceAt': '0',
            // decoderLease missing
          }),
        ],
        cacheKey: 'fp-src',
      )),
      code('RENDER_NODE_IDENTITY_REQUIRED'),
    );
  });

  test('L0603 EXC.RENDER_NODE_OUTPUT_REQUIRED', () {
    expect(
      () => a.admit(const RenderNodeGraphRequest(
        nodes: [
          RenderNodeDraft(
            id: 'src-1',
            kind: 'SourceNode',
            identity: {
              'assetVersion': '1',
              'streamId': 'v0',
              'sourceAt': '0',
              'decoderLease': 'lease-1',
            },
            fingerprint: 'fp-src',
          ),
        ],
        cacheKey: 'fp-src',
      )),
      code('RENDER_NODE_OUTPUT_REQUIRED'),
    );
  });

  test('L0603 EXC.RENDER_GRAPH_INPUT_UNKNOWN', () {
    expect(
      () => a.admit(RenderNodeGraphRequest(
        nodes: [source(inputs: const ['missing-upstream'])],
        cacheKey: 'fp-src',
      )),
      code('RENDER_GRAPH_INPUT_UNKNOWN'),
    );
  });

  test('L0603 EXC.RENDER_GRAPH_CYCLE', () {
    final aNode = source(id: 'a', inputs: const ['b'], fingerprint: 'fp-a');
    final bNode = RenderNodeDraft(
      id: 'b',
      kind: 'OutputNode',
      identity: const {'presetId': 'p1'},
      extent: '1920x1080',
      pixelFormat: 'rgba8',
      color: 'srgb',
      alphaMode: 'premul',
      inputIds: const ['a'],
      fingerprint: 'fp-b',
    );
    expect(
      () => a.admit(RenderNodeGraphRequest(
        nodes: [aNode, bNode],
        cacheKey: 'fp-a|fp-b',
      )),
      code('RENDER_GRAPH_CYCLE'),
    );
  });

  test('L0603 EXC.CACHE_KEY_FILENAME_ONLY', () {
    expect(
      () => a.admit(RenderNodeGraphRequest(
        nodes: [source()],
        cacheKey: 'clip.mp4',
        cacheKeyIsSourceFilenameOnly: true,
      )),
      code('CACHE_KEY_FILENAME_ONLY'),
    );
  });

  test('L0603 RenderNodeGraphAdmission happy acyclic', () {
    final r = a.admit(RenderNodeGraphRequest(
      nodes: [source()],
      cacheKey: 'cache:fp-src',
    ));
    expect(r.acyclic, isTrue);
    expect(r.fingerprintInCacheKey, isTrue);
  });
}
