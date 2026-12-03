import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const compiler = AiPipelineRenderCompiler();

  group('deterministic compile', () {
    test('the same spec always yields the same argv and filter graph', () {
      final spec = _fullSpec();
      final first = compiler.compile(spec);
      final second = compiler.compile(spec);
      expect(first.args, second.args);
      expect(first.filterComplex, second.filterComplex);
      expect(first.mappedStreams, second.mappedStreams);
      expect(first.args, isNot(contains('ffmpeg')));
      expect(first.args.take(3).toList(), ['-y', '-nostdin', '-hide_banner']);
      expect(first.args.last, spec.outputPath);
    });
  });

  group('7.02 / 6.03 reframe crop and scale', () {
    test('9:16 crop+scale uses crop=w:h:x:y and scale=720:1280', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          reframe: ReframeSpec(
            crop: CropBox(width: 720, height: 720, x: 280, y: 0),
            target: TargetFrameSize.nineBySixteen(width: 720),
          ),
        ),
      );
      expect(
        result.filterComplex,
        contains('crop=720:720:280:0,scale=720:1280'),
      );
      expect(result.metadata['aspectPreset'], '9:16');
      expect(result.metadata['targetWidth'], 720);
      expect(result.metadata['targetHeight'], 1280);
      expect(result.mappedStreams, contains('[rf]'));
    });

    test('1:1 crop+scale uses scale=1080:1080', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          reframe: ReframeSpec(
            crop: CropBox(width: 720, height: 720, x: 280, y: 0),
            target: TargetFrameSize.oneByOne(size: 1080),
          ),
        ),
      );
      expect(
        result.filterComplex,
        contains('crop=720:720:280:0,scale=1080:1080'),
      );
      expect(result.metadata['aspectPreset'], '1:1');
    });

    test('16:9 crop+scale uses scale=1920:1080', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          reframe: ReframeSpec(
            crop: CropBox(width: 1920, height: 1080, x: 0, y: 0),
            target: TargetFrameSize.sixteenByNine(width: 1920),
          ),
        ),
      );
      expect(
        result.filterComplex,
        contains('crop=1920:1080:0:0,scale=1920:1080'),
      );
      expect(result.metadata['aspectPreset'], '16:9');
    });

    test('custom even target size is accepted', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          reframe: ReframeSpec(
            crop: CropBox(width: 640, height: 480, x: 10, y: 20),
            target: TargetFrameSize.custom(width: 1280, height: 800),
          ),
        ),
      );
      expect(result.filterComplex, contains('scale=1280:800'));
      expect(result.metadata['aspectPreset'], 'custom');
    });
  });

  group('8.01 portrait matte source modes', () {
    test('replaceMain uses the matte product as the primary video source', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          portraitMatte: PortraitMatteSpec(
            path: '/tmp/matte.mov',
            mode: PortraitMatteSourceMode.replaceMain,
          ),
        ),
      );
      expect(result.args, containsAllInOrder(['-i', '/tmp/src.mp4']));
      expect(result.args, containsAllInOrder(['-i', '/tmp/matte.mov']));
      expect(result.mappedStreams.first, '1:v');
      expect(result.filterComplex, isEmpty);
      expect(
        result.metadata['capabilities'],
        contains('portraitMatte.replaceMain'),
      );
    });

    test(
      'overlay composites the matte with explicit coordinates and scale',
      () {
        final result = compiler.compile(
          AiRenderPipelineSpec(
            inputVideoPath: '/tmp/src.mp4',
            outputPath: '/tmp/out.mp4',
            portraitMatte: PortraitMatteSpec(
              path: '/tmp/matte.mov',
              mode: PortraitMatteSourceMode.overlay,
              overlayX: 48,
              overlayY: 64,
              overlayWidth: 320,
              overlayHeight: 560,
            ),
          ),
        );
        expect(result.filterComplex, contains('[1:v]scale=320:560[fg]'));
        expect(result.filterComplex, contains('[0:v][fg]overlay=48:64[ov]'));
        expect(result.mappedStreams.first, '[ov]');
        expect(
          result.metadata['capabilities'],
          contains('portraitMatte.overlay'),
        );
      },
    );
  });

  group('8.02 voice replace and 6.04 loudnorm', () {
    test('YouTube preset emits loudnorm=I=-14:TP=-1.0:LRA=11', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          voiceReplace: VoiceReplaceSpec(denoisedAudioPath: '/tmp/voice.wav'),
          loudness: PlatformLoudnessSpec.youtube,
        ),
      );
      expect(result.args, containsAllInOrder(['-i', '/tmp/voice.wav']));
      expect(
        result.filterComplex,
        contains('[1:a]loudnorm=I=-14:TP=-1.0:LRA=11[aout]'),
      );
      expect(result.mappedStreams, contains('[aout]'));
      expect(result.metadata['loudnorm'], 'loudnorm=I=-14:TP=-1.0:LRA=11');
    });

    test('Apple Podcasts preset emits I=-16 with default TP=-1.0', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          loudness: PlatformLoudnessSpec.applePodcasts,
        ),
      );
      expect(result.filterComplex, contains('loudnorm=I=-16:TP=-1.0:LRA=11'));
    });

    test('EBU R128 preset emits I=-23 with default TP=-1.0', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          loudness: PlatformLoudnessSpec.ebuR128,
        ),
      );
      expect(result.filterComplex, contains('loudnorm=I=-23:TP=-1.0:LRA=11'));
    });

    test('explicit TP=-1.5 override is encoded deterministically', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          voiceReplace: VoiceReplaceSpec(denoisedAudioPath: '/tmp/voice.wav'),
          loudness: PlatformLoudnessSpec.preset('youtube', truePeakDbTp: -1.5),
        ),
      );
      expect(result.filterComplex, contains('loudnorm=I=-14:TP=-1.5:LRA=11'));
      expect(result.filterComplex, isNot(contains('TP=-1.0')));
    });
  });

  group('8.04 bilingual subtitles', () {
    test('SRT hard-burn escapes filtergraph special characters', () {
      const raw = r"/tmp/subs/O'Brien:[take],file;end.srt";
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          subtitle: SubtitleSpec(
            path: raw,
            format: SubtitleFormat.srt,
            mode: SubtitleMuxMode.hardBurn,
          ),
        ),
      );
      final escaped = AiPipelineRenderCompiler.escapeFilterPath(raw);
      expect(escaped, r"/tmp/subs/O\'Brien\:\[take\]\,file\;end.srt");
      expect(
        result.filterComplex,
        " [0:v]subtitles=filename='$escaped'[vsub]".trim(),
      );
      expect(result.args, isNot(contains(raw)));
      expect(result.mappedStreams, contains('[vsub]'));
    });

    test('ASS hard-burn uses the ass filter and escapes backslashes', () {
      const raw = r'C:\media\captions\zh-en.ass';
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          subtitle: SubtitleSpec(
            path: raw,
            format: SubtitleFormat.ass,
            mode: SubtitleMuxMode.hardBurn,
          ),
        ),
      );
      final escaped = AiPipelineRenderCompiler.escapeFilterPath(raw);
      expect(escaped, r'C\:\\media\\captions\\zh-en.ass');
      expect(result.filterComplex, contains("ass=filename='$escaped'"));
    });

    test('soft mux adds a subtitle input, map, and mov_text codec', () {
      final result = compiler.compile(
        AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out.mp4',
          subtitle: SubtitleSpec(
            path: '/tmp/bilingual.srt',
            format: SubtitleFormat.srt,
            mode: SubtitleMuxMode.softMux,
          ),
        ),
      );
      expect(result.args, containsAllInOrder(['-i', '/tmp/bilingual.srt']));
      expect(result.args, containsAllInOrder(['-map', '1:s']));
      expect(result.args, containsAllInOrder(['-c:s', 'mov_text']));
      expect(result.filterComplex, isNot(contains('subtitles=')));
      expect(result.filterComplex, isNot(contains('ass=')));
      expect(result.mappedStreams, contains('1:s'));
    });

    test('NUL, newline, and other control characters are rejected', () {
      expect(
        () => SubtitleSpec(
          path: 'foo\nbar.srt',
          format: SubtitleFormat.srt,
          mode: SubtitleMuxMode.hardBurn,
        ),
        _throwsCode('INVALID_PATH'),
      );
      expect(
        () => SubtitleSpec(
          path: 'foo\tbar.srt',
          format: SubtitleFormat.srt,
          mode: SubtitleMuxMode.hardBurn,
        ),
        _throwsCode('INVALID_PATH'),
      );
      expect(
        () => SubtitleSpec(
          path: 'foo\u0000bar.srt',
          format: SubtitleFormat.srt,
          mode: SubtitleMuxMode.hardBurn,
        ),
        _throwsCode('INVALID_PATH'),
      );
      expect(
        () => SubtitleSpec(
          path: '',
          format: SubtitleFormat.ass,
          mode: SubtitleMuxMode.hardBurn,
        ),
        _throwsCode('EMPTY_PATH'),
      );
      expect(
        () => AiPipelineRenderCompiler.escapeFilterPath('a\rb.ass'),
        _throwsCode('INVALID_PATH'),
      );
    });
  });

  group('combined pipeline and JSON', () {
    test('a full four-capability chain compiles in a stable order', () {
      final result = compiler.compile(_fullSpec());
      expect(
        result.args,
        containsAllInOrder([
          '-i',
          '/tmp/src.mp4',
          '-i',
          '/tmp/matte.mov',
          '-i',
          '/tmp/voice.wav',
        ]),
      );
      expect(result.filterComplex, contains('[1:v]scale=360:640[fg]'));
      expect(result.filterComplex, contains('[0:v][fg]overlay=40:80[ov]'));
      expect(
        result.filterComplex,
        contains('[ov]crop=720:720:280:0,scale=720:1280[rf]'),
      );
      expect(
        result.filterComplex,
        contains("[rf]subtitles=filename='/tmp/bilingual.srt'[vsub]"),
      );
      expect(
        result.filterComplex,
        contains('[2:a]loudnorm=I=-14:TP=-1.5:LRA=11[aout]'),
      );
      expect(result.mappedStreams, ['[vsub]', '[aout]']);
      expect(result.args, containsAllInOrder(['-c:v', 'libx264']));
      expect(result.args, containsAllInOrder(['-pix_fmt', 'yuv420p']));
      expect(result.args, containsAllInOrder(['-c:a', 'aac']));
      expect(result.args, containsAllInOrder(['-ar', '48000']));
      expect(result.args, containsAllInOrder(['-preset', 'ultrafast']));
      expect(result.args, containsAllInOrder(['-movflags', '+faststart']));
      expect(result.metadata['capabilities'], [
        'reframe',
        'portraitMatte.overlay',
        'voiceReplace',
        'loudness',
        'subtitle.hardBurn',
      ]);
    });

    test('JSON round-trips a full spec and recompiles identically', () {
      final original = _fullSpec();
      final decoded = AiRenderPipelineSpec.fromJson(
        Map<String, Object?>.from(original.toJson()),
      );
      expect(decoded.inputVideoPath, original.inputVideoPath);
      expect(decoded.reframe, original.reframe);
      expect(decoded.portraitMatte, original.portraitMatte);
      expect(decoded.voiceReplace, original.voiceReplace);
      expect(decoded.loudness, original.loudness);
      expect(decoded.subtitle, original.subtitle);
      expect(decoded.encode, original.encode);
      expect(compiler.compile(decoded).args, compiler.compile(original).args);
    });

    test('catalog loudness presets also survive JSON round-trip', () {
      for (final preset in PlatformLoudnessSpec.catalog) {
        final copy = PlatformLoudnessSpec.fromJson(
          Map<String, Object?>.from(preset.toJson()),
        );
        expect(copy.presetId, preset.presetId);
        expect(copy.integratedLufs, preset.integratedLufs);
        expect(copy.truePeakDbTp, preset.truePeakDbTp);
        expect(copy.filterString, preset.filterString);
      }
    });
  });

  group('illegal parameters are rejected', () {
    test('empty or control-character media paths are rejected', () {
      expect(
        () => AiRenderPipelineSpec(
          inputVideoPath: '',
          outputPath: '/tmp/out.mp4',
        ),
        _throwsCode('EMPTY_PATH'),
      );
      expect(
        () => AiRenderPipelineSpec(
          inputVideoPath: '/tmp/src.mp4',
          outputPath: '/tmp/out\n.mp4',
        ),
        _throwsCode('INVALID_PATH'),
      );
    });

    test('invalid crop and odd or non-matching frame sizes are rejected', () {
      expect(
        () => CropBox(width: 0, height: 720, x: 0, y: 0),
        _throwsCode('INVALID_CROP'),
      );
      expect(
        () => CropBox(width: 720, height: 720, x: -1, y: 0),
        _throwsCode('INVALID_CROP'),
      );
      expect(
        () => TargetFrameSize.custom(width: 721, height: 1280),
        _throwsCode('INVALID_FRAME_SIZE'),
      );
      expect(
        () => TargetFrameSize(
          width: 720,
          height: 1282,
          preset: AiAspectPreset.nineBySixteen,
        ),
        _throwsCode('INVALID_FRAME_SIZE'),
      );
    });

    test('out-of-range loudness parameters are rejected', () {
      expect(
        () => PlatformLoudnessSpec(integratedLufs: 1),
        _throwsCode('INVALID_LOUDNESS'),
      );
      expect(
        () => PlatformLoudnessSpec(integratedLufs: -14, truePeakDbTp: 0.5),
        _throwsCode('INVALID_LOUDNESS'),
      );
      expect(
        () => PlatformLoudnessSpec(integratedLufs: -14, lra: 0),
        _throwsCode('INVALID_LOUDNESS'),
      );
      expect(
        () => PlatformLoudnessSpec.preset('spotify'),
        _throwsCode('INVALID_LOUDNESS'),
      );
    });

    test('illegal encode tokens and incomplete overlay scale are rejected', () {
      expect(
        () => AiRenderEncodeSpec(videoCodec: 'libx264;rm'),
        _throwsCode('INVALID_ENCODE'),
      );
      expect(
        () => AiRenderEncodeSpec(audioSampleRate: 100),
        _throwsCode('INVALID_ENCODE'),
      );
      expect(
        () => PortraitMatteSpec(
          path: '/tmp/matte.mov',
          mode: PortraitMatteSourceMode.overlay,
          overlayWidth: 320,
        ),
        _throwsCode('INVALID_OVERLAY'),
      );
    });
  });
}

AiRenderPipelineSpec _fullSpec() => AiRenderPipelineSpec(
  inputVideoPath: '/tmp/src.mp4',
  outputPath: '/tmp/out.mp4',
  reframe: ReframeSpec(
    crop: CropBox(width: 720, height: 720, x: 280, y: 0),
    target: TargetFrameSize.nineBySixteen(width: 720),
  ),
  portraitMatte: PortraitMatteSpec(
    path: '/tmp/matte.mov',
    mode: PortraitMatteSourceMode.overlay,
    overlayX: 40,
    overlayY: 80,
    overlayWidth: 360,
    overlayHeight: 640,
  ),
  voiceReplace: VoiceReplaceSpec(denoisedAudioPath: '/tmp/voice.wav'),
  loudness: PlatformLoudnessSpec.preset('youtube', truePeakDbTp: -1.5),
  subtitle: SubtitleSpec(
    path: '/tmp/bilingual.srt',
    format: SubtitleFormat.srt,
    mode: SubtitleMuxMode.hardBurn,
  ),
  encode: AiRenderEncodeSpec(videoPreset: 'ultrafast'),
);

Matcher _throwsCode(String code) => throwsA(
  isA<AiPipelineRenderException>().having((error) => error.code, 'code', code),
);
