import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

void main() {
  const compiler = TimelineFiltergraphCompiler();

  const soloClip = TimelineClipSpec(
    id: 'solo',
    path: '/in/solo.mp4',
    durationUs: 500000,
  );

  const lockedColorholdRed =
      '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]';
  const lockedAudioMild =
      '[0:a]dynaudnorm=f=10:g=3:p=0.5[eba_src];[eba_src]apad=pad_dur=1[aout]';

  TimelineFiltergraphRequest solo({
    String videoFilterComplex = '',
    String audioFilterComplex = '',
    bool hasVideo = true,
    bool hasAudio = true,
  }) {
    return TimelineFiltergraphRequest(
      outputPath: '/tmp/one.mp4',
      clips: [
        TimelineClipSpec(
          id: 'solo',
          path: '/in/solo.mp4',
          durationUs: 500000,
          hasVideo: hasVideo,
          hasAudio: hasAudio,
        ),
      ],
      videoFilterComplex: videoFilterComplex,
      audioFilterComplex: audioFilterComplex,
    );
  }

  test('no-bake single-clip golden and fingerprint stay baseline-compatible', () {
    final baseline = compiler.compile(
      const TimelineFiltergraphRequest(
        outputPath: '/tmp/one.mp4',
        clips: [soloClip],
      ),
    );
    final emptyBake = compiler.compile(solo());

    expect(emptyBake.filterComplex, baseline.filterComplex);
    expect(emptyBake.argv, baseline.argv);
    expect(emptyBake.filterComplex, contains('[0:v]trim='));
    expect(emptyBake.filterComplex.contains('xfade'), isFalse);
    expect(emptyBake.filterComplex.contains('[vout]'), isFalse);
    expect(emptyBake.argv, containsAll(['-map', '[v0]']));
    // Empty bake fields are present in the payload but do not change argv.
    expect(emptyBake.fingerprintPayload['videoFilterComplex'], '');
    expect(emptyBake.fingerprintPayload['audioFilterComplex'], '');
  });

  test('video bake splices onto timeline terminal as single [vout]', () {
    final plan = compiler.compile(
      solo(videoFilterComplex: lockedColorholdRed),
    );

    expect(plan.filterComplex, contains('[0:v]trim='));
    expect(plan.filterComplex, contains('[v0]format=gbrp,colorhold='));
    expect(
      plan.filterComplex,
      contains(
        'format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]',
      ),
    );
    // Sandwich must stay intact — no omitted format=gbrp.
    expect(plan.filterComplex.contains('colorhold=color=red'), isTrue);
    expect(plan.filterComplex.contains('format=gbrp'), isTrue);
    expect(plan.filterComplex.endsWith('[vout]'), isFalse); // audio may follow
    expect(plan.filterComplex, contains('[vout]'));
    expect(plan.argv, containsAll(['-map', '[vout]']));
    expect(plan.argv, isNot(contains('[v0]')));
    expect(plan.coverage.compiledOperators, contains('export_bake_video'));
    expect(plan.fingerprintPayload['videoFilterComplex'], lockedColorholdRed);
  });

  test('audio bake splices onto timeline terminal as single [aout]', () {
    final plan = compiler.compile(
      solo(audioFilterComplex: lockedAudioMild),
    );

    expect(plan.filterComplex, contains('[0:a]atrim='));
    expect(plan.filterComplex, contains('dynaudnorm='));
    expect(plan.filterComplex, contains('apad=pad_dur=1[aout]'));
    expect(plan.argv, containsAll(['-map', '[aout]']));
    expect(plan.coverage.compiledOperators, contains('export_bake_audio'));
    expect(plan.fingerprintPayload['audioFilterComplex'], lockedAudioMild);
  });

  test('fingerprint includes bake graphs so same timeline different bake diverge',
      () {
    final none = compiler.compile(solo());
    final red = compiler.compile(
      solo(videoFilterComplex: lockedColorholdRed),
    );
    const lockedColorholdBlue =
        '[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]';
    final blue = compiler.compile(
      solo(videoFilterComplex: lockedColorholdBlue),
    );

    expect(none.fingerprintCanonicalJson, isNot(red.fingerprintCanonicalJson));
    expect(red.fingerprintCanonicalJson, isNot(blue.fingerprintCanonicalJson));
    expect(
      red.fingerprintPayload['videoFilterComplex'],
      isNot(blue.fingerprintPayload['videoFilterComplex']),
    );
  });

  test('whitespace-only bake is legal no-op', () {
    final baseline = compiler.compile(solo());
    final spaced = compiler.compile(
      solo(videoFilterComplex: '   \n\t  ', audioFilterComplex: '  '),
    );
    expect(spaced.filterComplex, baseline.filterComplex);
    expect(spaced.argv, baseline.argv);
    expect(spaced.fingerprintPayload['videoFilterComplex'], '');
    expect(spaced.fingerprintPayload['audioFilterComplex'], '');
  });

  test('illegal bake stop_mode=clone → invalidExportBakeSpec', () {
    expect(
      () => compiler.compile(
        solo(
          videoFilterComplex:
              '[0:v]tpad=stop_mode=clone:stop_duration=1[vout]',
        ),
      ),
      throwsA(
        isA<TimelineFiltergraphException>().having(
          (e) => e.code,
          'code',
          'invalidExportBakeSpec',
        ),
      ),
    );
  });

  test('illegal bake bare apad → invalidExportBakeSpec', () {
    expect(
      () => compiler.compile(
        solo(audioFilterComplex: '[0:a]apad[aout]'),
      ),
      throwsA(
        isA<TimelineFiltergraphException>().having(
          (e) => e.code,
          'code',
          'invalidExportBakeSpec',
        ),
      ),
    );
  });

  test('illegal bake loudnorm → invalidExportBakeSpec', () {
    expect(
      () => compiler.compile(
        solo(audioFilterComplex: '[0:a]loudnorm=I=-14[aout]'),
      ),
      throwsA(
        isA<TimelineFiltergraphException>().having(
          (e) => e.code,
          'code',
          'invalidExportBakeSpec',
        ),
      ),
    );
  });

  test('illegal bake enable= → invalidExportBakeSpec', () {
    expect(
      () => compiler.compile(
        solo(videoFilterComplex: '[0:v]eq=brightness=0.1:enable=1[vout]'),
      ),
      throwsA(
        isA<TimelineFiltergraphException>().having(
          (e) => e.code,
          'code',
          'invalidExportBakeSpec',
        ),
      ),
    );
  });

  test('insufficient bake missing terminal → insufficientExportBakeSpec', () {
    expect(
      () => compiler.compile(
        solo(videoFilterComplex: '[0:v]format=yuv420p[vtmp]'),
      ),
      throwsA(
        isA<TimelineFiltergraphException>().having(
          (e) => e.code,
          'code',
          'insufficientExportBakeSpec',
        ),
      ),
    );
  });

  test('insufficient bake unparseable pads → insufficientExportBakeSpec', () {
    expect(
      () => compiler.compile(
        solo(videoFilterComplex: '[0:v]format=yuv420p[vout'),
      ),
      throwsA(
        isA<TimelineFiltergraphException>().having(
          (e) => e.code,
          'code',
          'insufficientExportBakeSpec',
        ),
      ),
    );
  });

  test('multi-segment bake rewrites intermediates without colliding timeline pads',
      () {
    const multi =
        '[0:v]smartblur=1.0:0.5:0.0[fb0];'
        '[fb0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[fb1];'
        '[fb1]crop=160:90:80:45,format=yuv420p[fb2];'
        '[fb2]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]';
    final plan = compiler.compile(solo(videoFilterComplex: multi));

    expect(plan.filterComplex, contains('[v0]smartblur='));
    expect(plan.filterComplex, contains('[ebv0]format=gbrp,colorhold='));
    expect(plan.filterComplex, contains('[ebv1]crop='));
    expect(plan.filterComplex, contains('[ebv2]tpad=stop_mode=add'));
    expect(plan.filterComplex, contains('[vout]'));
    // Original bake intermediate labels must not remain as terminals.
    expect(plan.filterComplex.contains('[fb0]'), isFalse);
    expect(plan.filterComplex.contains('[fb1]'), isFalse);
    expect(plan.filterComplex.contains('[fb2]'), isFalse);
    // Domain order preserved: smartblur before colorhold before crop before tpad.
    final smart = plan.filterComplex.indexOf('smartblur=');
    final color = plan.filterComplex.indexOf('colorhold=');
    final crop = plan.filterComplex.indexOf('crop=');
    final tpad = plan.filterComplex.indexOf('tpad=');
    expect(smart, lessThan(color));
    expect(color, lessThan(crop));
    expect(crop, lessThan(tpad));
    expect(plan.argv, containsAll(['-map', '[vout]']));
  });

  test('existing multi-clip dissolve golden unchanged without bake', () {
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

    expect(plan.filterComplex, contains('xfade=transition=fade'));
    expect(plan.filterComplex, contains('acrossfade'));
    expect(plan.filterComplex, contains('atempo=2'));
    expect(plan.filterComplex, contains('loudnorm=I=-14.0'));
    expect(plan.filterComplex.contains('[vout]'), isFalse);
    expect(plan.coverage.compiledOperators, isNot(contains('export_bake_video')));
  });
}
