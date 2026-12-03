import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

void main() {
  const compiler = TimelineFiltergraphCompiler();

  test('atempoChain splits arbitrary rates into legal factors', () {
    expect(atempoChain(1), [1.0]);
    expect(atempoChain(2), [2.0]);
    expect(atempoChain(0.5), [0.5]);
    expect(atempoChain(4), [2.0, 2.0]);
    expect(atempoChain(0.25), [0.5, 0.5]);
    expect(atempoChain(3), [2.0, 1.5]);
    expect(() => atempoChain(0), throwsA(isA<TimelineFiltergraphException>()));
  });

  test('multi clip dissolve + rate + gain/fade argv golden and coverage', () {
    final plan = compiler.compile(
      TimelineFiltergraphRequest(
        outputPath: '/tmp/out.mp4',
        clips: const [
          TimelineClipSpec(
            id: 'a',
            path: '/in/a.mp4',
            durationUs: 1000000,
            rate: 2,
            gainDb: -3,
            fadeInUs: 100000,
            lutPath: '/luts/warm.cube',
            eqContrast: 1.1,
          ),
          TimelineClipSpec(
            id: 'b',
            path: '/in/b.mp4',
            durationUs: 1000000,
            fadeOutUs: 100000,
            eqBrightness: 0.05,
          ),
        ],
        transitions: const [
          TimelineTransitionSpec(
            kind: TimelineTransitionKind.dissolve,
            durationUs: 250000,
          ),
        ],
        subtitlePath: '/subs/main.srt',
        includeLoudnorm: true,
        unsupported: const TimelineUnsupportedRequest(
          speedCurve: true,
          aiMask: true,
        ),
      ),
    );

    expect(plan.argv.take(8).toList(), [
      '-y',
      '-nostdin',
      '-hide_banner',
      '-i',
      '/in/a.mp4',
      '-i',
      '/in/b.mp4',
      '-filter_complex',
    ]);
    expect(plan.filterComplex, contains('xfade=transition=fade'));
    expect(plan.filterComplex, contains('acrossfade'));
    expect(plan.filterComplex, contains('atempo=2'));
    expect(plan.filterComplex, contains('volume=-3.0dB'));
    expect(plan.filterComplex, contains('afade=t=in'));
    expect(plan.filterComplex, contains('afade=t=out'));
    expect(plan.filterComplex, contains('lut3d='));
    expect(plan.filterComplex, contains('eq=brightness='));
    expect(plan.filterComplex, contains('subtitles='));
    expect(plan.filterComplex, contains('loudnorm=I=-14.0'));
    expect(plan.argv, containsAll(['-map', '-c:v', 'libx264', '-c:a', 'aac']));
    expect(
      plan.coverage.compiledOperators,
      containsAll([
        'xfade',
        'acrossfade',
        'atempo',
        'volume',
        'afade',
        'lut3d',
        'eq',
        'subtitles',
        'loudnorm',
      ]),
    );
    expect(plan.coverage.unsupportedOperators, ['speedCurve', 'aiMask']);
    expect(plan.filterComplex.contains('speedCurve'), isFalse);
    expect(plan.filterComplex.contains('aiMask'), isFalse);
    // Deterministic fingerprint payload.
    final again = compiler.compile(
      TimelineFiltergraphRequest(
        outputPath: '/tmp/out.mp4',
        clips: const [
          TimelineClipSpec(
            id: 'a',
            path: '/in/a.mp4',
            durationUs: 1000000,
            rate: 2,
            gainDb: -3,
            fadeInUs: 100000,
            lutPath: '/luts/warm.cube',
            eqContrast: 1.1,
          ),
          TimelineClipSpec(
            id: 'b',
            path: '/in/b.mp4',
            durationUs: 1000000,
            fadeOutUs: 100000,
            eqBrightness: 0.05,
          ),
        ],
        transitions: const [
          TimelineTransitionSpec(
            kind: TimelineTransitionKind.dissolve,
            durationUs: 250000,
          ),
        ],
        subtitlePath: '/subs/main.srt',
        includeLoudnorm: true,
        unsupported: const TimelineUnsupportedRequest(
          speedCurve: true,
          aiMask: true,
        ),
      ),
    );
    expect(again.argv, plan.argv);
    expect(again.fingerprintCanonicalJson, plan.fingerprintCanonicalJson);
    expect(plan.estimatedDurationUs, greaterThan(0));
  });

  test('single clip concat-free graph and empty timeline refusal', () {
    final plan = compiler.compile(
      const TimelineFiltergraphRequest(
        outputPath: '/tmp/one.mp4',
        clips: [
          TimelineClipSpec(
            id: 'solo',
            path: '/in/solo.mp4',
            durationUs: 500000,
          ),
        ],
      ),
    );
    expect(plan.filterComplex.contains('xfade'), isFalse);
    expect(plan.filterComplex, contains('[0:v]trim='));
    expect(
      () => compiler.compile(
        const TimelineFiltergraphRequest(outputPath: '/tmp/x.mp4', clips: []),
      ),
      throwsA(isA<TimelineFiltergraphException>()),
    );
  });
}
