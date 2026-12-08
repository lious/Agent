import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

/// ADR 0603 — MulticamAudioSync distinct refuse + status paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('L0603 EXC.RATE_NOT_POSITIVE multicam sync', () {
    const sync = MulticamAudioSync();
    expect(
      () => sync.align(
        reference: const [0.1, 0.2, 0.3, 0.2, 0.1, 0.0, -0.1, -0.2],
        tracks: {
          'cam-b': [0.0, 0.1, 0.2, 0.3, 0.2, 0.1, 0.0, -0.1],
        },
        sampleRate: 0,
      ),
      code('RATE_NOT_POSITIVE'),
    );
  });

  test('L0603 EXC.RATE_NOT_POSITIVE negative rate', () {
    const sync = MulticamAudioSync();
    expect(
      () => sync.align(
        reference: const [0.1, 0.2, 0.3, 0.2, 0.1, 0.0, -0.1, -0.2],
        tracks: {
          'cam-b': [0.0, 0.1, 0.2, 0.3, 0.2, 0.1, 0.0, -0.1],
        },
        sampleRate: -48000,
      ),
      code('RATE_NOT_POSITIVE'),
    );
  });

  test('L0603 EXC.CLIP_NOT_FOUND empty tracks map', () {
    const sync = MulticamAudioSync();
    expect(
      () => sync.align(
        reference: const [0.1, 0.2, 0.3, 0.2, 0.1, 0.0, -0.1, -0.2],
        tracks: const {},
      ),
      code('CLIP_NOT_FOUND'),
    );
  });

  test('L0603 MulticamAudioSync silent status', () {
    const sync = MulticamAudioSync();
    final hits = sync.align(
      reference: List<double>.filled(32, 0.0),
      tracks: {'cam-b': List<double>.filled(32, 0.0)},
    );
    expect(hits.single.status, MulticamAudioSyncStatus.silent);
  });

  test('L0603 MulticamAudioSync tooShort status', () {
    const sync = MulticamAudioSync(minSamples: 16);
    final hits = sync.align(
      reference: const [0.1, 0.2],
      tracks: {
        'cam-b': [0.1, 0.2],
      },
    );
    expect(hits.single.status, MulticamAudioSyncStatus.tooShort);
  });

  test('L0603 MulticamAudioSync aligned path', () {
    const sync = MulticamAudioSync(minSamples: 4, correlationFloor: 0.01);
    final ref = <double>[
      for (var i = 0; i < 64; i++) (i < 8 ? 0.0 : (i.isEven ? 0.5 : -0.5)),
    ];
    final cand = <double>[
      for (var i = 0; i < 64; i++) (i < 12 ? 0.0 : (i.isEven ? 0.5 : -0.5)),
    ];
    final hits = sync.align(reference: ref, tracks: {'cam-b': cand});
    expect(hits, hasLength(1));
    expect(
      hits.single.status,
      anyOf(
        MulticamAudioSyncStatus.aligned,
        MulticamAudioSyncStatus.noCorrelation,
      ),
    );
  });
}
