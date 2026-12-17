import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = ExportBakeApplyPlanner();

  const lockedVideo =
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[fb0];'
      '[fb0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[fb1];'
      '[fb1]crop=160:90:80:45,format=yuv420p[fb2];'
      '[fb2]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]';

  const lockedAudio =
      '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];'
      '[a1]apad=pad_dur=1[aout]';

  const mildVideo =
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';

  RenderExecutionRequest baseRequest({
    ExportPreset preset = ExportPreset.h264,
    String videoFilterComplex = '',
    String audioFilterComplex = '',
  }) {
    return RenderExecutionRequest(
      jobId: 'job-1',
      preset: preset,
      outputPath: '/tmp/out.mp4',
      inputs: const [
        RenderInputClip(
          path: '/tmp/in.mp4',
          timelineStartUs: 0,
          durationUs: 2000000,
        ),
      ],
      fingerprint: 'fp',
      range: InterchangeRange.fromStartDuration(
        start: InterchangeTime.zero,
        duration: InterchangeTime.seconds(2),
      ),
      videoFilterComplex: videoFilterComplex,
      audioFilterComplex: audioFilterComplex,
    );
  }

  group('RenderExecutionRequest bake fields', () {
    test('default empty fields stay compatible with existing constructors', () {
      final request = RenderExecutionRequest(
        jobId: 'j',
        preset: ExportPreset.h264,
        outputPath: 'o.mp4',
        inputs: const [],
        fingerprint: 'f',
        range: InterchangeRange.fromStartDuration(
          start: InterchangeTime.zero,
          duration: InterchangeTime.seconds(1),
        ),
      );
      expect(request.videoFilterComplex, isEmpty);
      expect(request.audioFilterComplex, isEmpty);
      final plan = planner.planRequest(request);
      expect(plan.ok, isTrue);
      expect(plan.isNoOp, isTrue);
      expect(plan.filterComplexArgv, isEmpty);
      expect(plan.combinedFilterComplex, isEmpty);
    });
  });

  group('empty / report_only / all-skip', () {
    test('empty graphs are legal and do not hang -filter_complex', () {
      final plan = planner.planGraphs(preset: ExportPreset.h264);
      expect(plan.ok, isTrue);
      expect(plan.isNoOp, isTrue);
      expect(plan.appliedVideoFilterComplex, isEmpty);
      expect(plan.appliedAudioFilterComplex, isEmpty);
      expect(plan.filterComplexArgv, isEmpty);
      expect(plan.issues, isEmpty);
      expect(plan.coverageNotes, isEmpty);
    });

    test('whitespace-only graphs normalize to a no-op', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex: '   \n\t  ',
        audioFilterComplex: '  ',
      );
      expect(plan.ok, isTrue);
      expect(plan.isNoOp, isTrue);
      expect(plan.filterComplexArgv, isEmpty);
    });
  });

  group('terminal pads and argv assembly', () {
    test(
      'locked video ends at [vout] and assembles argv without executing',
      () {
        final plan = planner.planGraphs(
          preset: ExportPreset.h264,
          videoFilterComplex: lockedVideo,
        );
        expect(plan.ok, isTrue);
        expect(plan.appliedVideoFilterComplex, lockedVideo);
        expect(plan.appliedVideoFilterComplex, endsWith('[vout]'));
        expect(plan.filterComplexArgv, ['-filter_complex', lockedVideo]);
        expect(plan.combinedFilterComplex, lockedVideo);
        expect(plan.filterComplexArgv, isNot(contains(contains('ffmpeg'))));
      },
    );

    test('locked audio ends at [aout]', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        audioFilterComplex: lockedAudio,
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedAudioFilterComplex, endsWith('[aout]'));
      expect(plan.filterComplexArgv, ['-filter_complex', lockedAudio]);
    });

    test('dual graphs combine into one filter_complex argv fragment', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex: mildVideo,
        audioFilterComplex: lockedAudio,
      );
      expect(plan.ok, isTrue);
      expect(plan.combinedFilterComplex, '$mildVideo;$lockedAudio');
      expect(plan.filterComplexArgv, [
        '-filter_complex',
        '$mildVideo;$lockedAudio',
      ]);
    });
  });

  group('invalidExportBakeSpec rejections', () {
    test('stop_mode=clone is rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex: '[0:v]tpad=stop_mode=clone:stop_duration=1[vout]',
      );
      expect(plan.ok, isFalse);
      expect(plan.filterComplexArgv, isEmpty);
      expect(plan.appliedVideoFilterComplex, isEmpty);
      expect(plan.invalidExportBakeIssue, isNotNull);
      expect(
        plan.invalidExportBakeIssue!.code,
        ExportBakeApplyIssueCode.invalidExportBakeSpec,
      );
      expect(plan.invalidExportBakeIssue!.details['token'], 'stop_mode=clone');
    });

    test('bare apad is rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        audioFilterComplex: '[0:a]apad[aout]',
      );
      expect(plan.ok, isFalse);
      expect(plan.filterComplexArgv, isEmpty);
      expect(
        plan.invalidExportBakeIssue!.code,
        ExportBakeApplyIssueCode.invalidExportBakeSpec,
      );
      expect(plan.invalidExportBakeIssue!.details['token'], 'bareApad');
    });

    test('loudnorm is rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        audioFilterComplex: '[0:a]loudnorm=I=-16[aout]',
      );
      expect(plan.ok, isFalse);
      expect(
        plan.invalidExportBakeIssue!.code,
        ExportBakeApplyIssueCode.invalidExportBakeSpec,
      );
      expect(plan.invalidExportBakeIssue!.details['token'], 'loudnorm');
    });

    test('enable= is rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex: '[0:v]smartblur=lr=1.5:enable=gte(t\\,1)[vout]',
      );
      expect(plan.ok, isFalse);
      expect(
        plan.invalidExportBakeIssue!.code,
        ExportBakeApplyIssueCode.invalidExportBakeSpec,
      );
      expect(plan.invalidExportBakeIssue!.details['token'], 'enable=');
    });

    test('parameterized apad=pad_dur remains legal', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        audioFilterComplex: '[0:a]apad=pad_dur=1[aout]',
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedAudioFilterComplex, '[0:a]apad=pad_dur=1[aout]');
    });
  });

  group('insufficientExportBakeSpec rejections', () {
    test('unparseable pads are rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex: '[0:v]smartblur=lr=1.5[vout',
      );
      expect(plan.ok, isFalse);
      expect(plan.filterComplexArgv, isEmpty);
      expect(
        plan.insufficientExportBakeIssue!.code,
        ExportBakeApplyIssueCode.insufficientExportBakeSpec,
      );
      expect(
        plan.insufficientExportBakeIssue!.details['reason'],
        'unparseablePads',
      );
    });

    test('empty pad label is rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex: '[0:v]nullsink;[]copy[vout]',
      );
      expect(plan.ok, isFalse);
      expect(
        plan.insufficientExportBakeIssue!.code,
        ExportBakeApplyIssueCode.insufficientExportBakeSpec,
      );
    });

    test('video missing [vout] terminal is rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex:
            '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0[vtmp]',
      );
      expect(plan.ok, isFalse);
      expect(
        plan.insufficientExportBakeIssue!.code,
        ExportBakeApplyIssueCode.insufficientExportBakeSpec,
      );
      expect(
        plan.insufficientExportBakeIssue!.details['requiredTerminal'],
        'vout',
      );
    });

    test('audio missing [aout] terminal is rejected', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        audioFilterComplex: '[0:a]apad=pad_dur=1[ap_out]',
      );
      expect(plan.ok, isFalse);
      expect(
        plan.insufficientExportBakeIssue!.details['requiredTerminal'],
        'aout',
      );
    });
  });

  group('audioOnly ignore + coverage note', () {
    test('audioOnly ignores video graph and records coverage note', () {
      final plan = planner.planRequest(
        baseRequest(
          preset: ExportPreset.audioOnly,
          videoFilterComplex: mildVideo,
          audioFilterComplex: lockedAudio,
        ),
      );
      expect(plan.ok, isTrue);
      expect(plan.appliedVideoFilterComplex, isEmpty);
      expect(plan.appliedAudioFilterComplex, lockedAudio);
      expect(plan.coverageNotes, [exportBakeApplyAudioOnlyIgnoredVideoNote]);
      expect(plan.filterComplexArgv, ['-filter_complex', lockedAudio]);
    });

    test(
      'audioOnly with only video graph becomes a no-op with coverage note',
      () {
        final plan = planner.planGraphs(
          preset: ExportPreset.audioOnly,
          videoFilterComplex: mildVideo,
        );
        expect(plan.ok, isTrue);
        expect(plan.isNoOp, isTrue);
        expect(plan.coverageNotes, [exportBakeApplyAudioOnlyIgnoredVideoNote]);
        expect(plan.filterComplexArgv, isEmpty);
      },
    );

    test('audioOnly still rejects invalid video graphs', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.audioOnly,
        videoFilterComplex: '[0:v]tpad=stop_mode=clone:stop_duration=1[vout]',
      );
      expect(plan.ok, isFalse);
      expect(plan.coverageNotes, isEmpty);
      expect(
        plan.invalidExportBakeIssue!.code,
        ExportBakeApplyIssueCode.invalidExportBakeSpec,
      );
    });
  });

  group('spec / JSON / web-safety', () {
    test('ExportBakeApplySpec defaults and round-trip', () {
      final spec = ExportBakeApplySpec(
        videoFilterComplex: mildVideo,
        audioFilterComplex: lockedAudio,
      );
      expect(spec.isEmpty, isFalse);
      expect(ExportBakeApplySpec().isEmpty, isTrue);
      final roundTrip = ExportBakeApplySpec.fromJson(spec.toJson());
      expect(roundTrip, spec);
      expect(spec.toCanonicalJsonString(), contains('audioFilterComplex'));
    });

    test('plan JSON round-trip keeps sorted canonical keys', () {
      final plan = planner.planGraphs(
        preset: ExportPreset.h264,
        videoFilterComplex: mildVideo,
        audioFilterComplex: lockedAudio,
      );
      final encoded = plan.toCanonicalJsonString();
      expect(
        encoded.indexOf('"appliedAudioFilterComplex"'),
        lessThan(encoded.indexOf('"appliedVideoFilterComplex"')),
      );
      final restored = ExportBakeApplyPlan.fromJson(plan.toJson());
      expect(restored.ok, plan.ok);
      expect(restored.combinedFilterComplex, plan.combinedFilterComplex);
      expect(restored.filterComplexArgv, plan.filterComplexArgv);
    });

    test('max safe int ceiling is 2^53-1', () {
      expect(exportBakeApplyMaxSafeInt, (1 << 53) - 1);
    });

    test('issue code ids match the Phase 37 wire names', () {
      expect(
        ExportBakeApplyIssueCode.invalidExportBakeSpec.id,
        'invalidExportBakeSpec',
      );
      expect(
        ExportBakeApplyIssueCode.insufficientExportBakeSpec.id,
        'insufficientExportBakeSpec',
      );
    });
  });
}
