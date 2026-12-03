import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart';
import 'package:test/test.dart';

/// A compact, non-periodic burst so the correlation peak is unique.
List<double> burst({
  required int samples,
  int delay = 0,
  int length = 240,
}) {
  final out = List<double>.filled(samples, 0);
  for (var i = 0; i < length; i++) {
    final t = i + delay;
    if (t < 0 || t >= samples) continue;
    out[t] = math.sin(2 * math.pi * i / 17) * math.exp(-i / 70) +
        0.35 * math.sin(2 * math.pi * i / 11) +
        0.2 * math.sin(2 * math.pi * i / 29);
  }
  return out;
}

List<double> sine({
  required int samples,
  required int rate,
  double freq = 440,
  int delay = 0,
  double amplitude = 1,
}) {
  final out = List<double>.filled(samples, 0);
  for (var i = 0; i < samples; i++) {
    final t = i - delay;
    if (t < 0) continue;
    out[i] = amplitude * math.sin(2 * math.pi * freq * t / rate);
  }
  return out;
}

void main() {
  const sync = MulticamAudioSync(sampleRate: 8000, maxOffsetSeconds: 0.2);

  test('recovers a known positive delay with high confidence', () {
    const rate = 8000;
    const delay = 80;
    final reference = burst(samples: 2000);
    final delayed = burst(samples: 2000, delay: delay);
    final hits = sync.align(
      reference: reference,
      tracks: {'cam-b': delayed},
      sampleRate: rate,
    );
    expect(hits, hasLength(1));
    expect(hits.single.trackId, 'cam-b');
    expect(hits.single.status, MulticamAudioSyncStatus.aligned);
    expect(hits.single.sampleOffset, delay);
    expect(hits.single.seconds, closeTo(delay / rate, 1e-12));
    expect(hits.single.confidence, greaterThan(0.99));
  });

  test('recovers a known negative delay (candidate leads the reference)', () {
    const rate = 8000;
    const delay = 80;
    final earlier = burst(samples: 2000);
    final reference = burst(samples: 2000, delay: delay);
    final hits = sync.align(
      reference: reference,
      tracks: {'cam-lead': earlier},
      sampleRate: rate,
    );
    expect(hits.single.status, MulticamAudioSyncStatus.aligned);
    expect(hits.single.sampleOffset, -delay);
    expect(hits.single.confidence, greaterThan(0.99));
  });

  test('aligns several candidates and reports them in sorted track-id order', () {
    const rate = 8000;
    final reference = burst(samples: 2000);
    final hits = sync.align(
      reference: reference,
      tracks: {
        'cam-c': burst(samples: 2000, delay: 40),
        'cam-a': burst(samples: 2000, delay: 0),
        'cam-b': burst(samples: 2000, delay: 25),
      },
      sampleRate: rate,
    );
    expect(hits.map((h) => h.trackId).toList(), ['cam-a', 'cam-b', 'cam-c']);
    expect(hits[0].sampleOffset, 0);
    expect(hits[1].sampleOffset, 25);
    expect(hits[2].sampleOffset, 40);
    expect(hits.every((h) => h.status == MulticamAudioSyncStatus.aligned), isTrue);
  });

  test('silence, short buffers, and a too-small search window are deterministic', () {
    const rate = 8000;
    final reference = burst(samples: 2000);
    final silent = List<double>.filled(2000, 0);
    final short = burst(samples: 4, length: 4);
    final far = burst(samples: 2000, delay: 400);

    final silentHit = sync.align(
      reference: reference,
      tracks: {'silent': silent},
      sampleRate: rate,
    ).single;
    expect(silentHit.status, MulticamAudioSyncStatus.silent);
    expect(silentHit.sampleOffset, 0);
    expect(silentHit.confidence, 0);
    expect(silentHit.seconds, 0);

    final shortHit = sync.align(
      reference: reference,
      tracks: {'short': short},
      sampleRate: rate,
    ).single;
    expect(shortHit.status, MulticamAudioSyncStatus.tooShort);
    expect(shortHit.sampleOffset, 0);
    expect(shortHit.confidence, 0);

    final bothSilent = sync.align(
      reference: silent,
      tracks: {'also-silent': silent},
      sampleRate: rate,
    ).single;
    expect(bothSilent.status, MulticamAudioSyncStatus.silent);
    expect(bothSilent.sampleOffset, 0);

    // Actual delay is 400 samples; search window is only 10.
    final cramped = sync.align(
      reference: reference,
      tracks: {'far': far},
      sampleRate: rate,
      maxOffsetSamples: 10,
    ).single;
    expect(cramped.sampleOffset.abs(), lessThanOrEqualTo(10));
    expect(cramped.confidence, lessThan(0.5));
    expect(
      cramped.status,
      anyOf(
        MulticamAudioSyncStatus.noCorrelation,
        MulticamAudioSyncStatus.aligned,
      ),
    );
  });

  test('unrelated noise yields a low-confidence noCorrelation result', () {
    const rate = 8000;
    final reference = sine(samples: 2000, rate: rate, freq: 440);
    final other = sine(samples: 2000, rate: rate, freq: 137);
    // Decorrelate further with a deterministic hash-like perturbation.
    final noise = [
      for (var i = 0; i < other.length; i++)
        ((i * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff * 2 - 1,
    ];
    final hit = sync.align(
      reference: reference,
      tracks: {'noise': noise},
      sampleRate: rate,
    ).single;
    expect(hit.confidence, lessThan(0.2));
    expect(hit.status, MulticamAudioSyncStatus.noCorrelation);
  });

  test('refuses a non-positive sample rate and an empty candidate map', () {
    final reference = sine(samples: 200, rate: 8000);
    expect(
      () => sync.align(
        reference: reference,
        tracks: {'a': reference},
        sampleRate: 0,
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', rateNotPositive),
      ),
    );
    expect(
      () => sync.align(reference: reference, tracks: const {}),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', clipNotFound),
      ),
    );
  });
}
