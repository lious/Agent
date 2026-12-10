import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

/// Design 3.10 / user t552u: one export request carries the chosen resolution
/// and frame rate. Data path only; no encoder change, no audio bitrate change.
void main() {
  group('ExportOutputSelection resolution', () {
    test('default selection has no fixed size and follows sequence fps', () {
      const sel = ExportOutputSelection.raw();
      expect(sel.resolution, isNull);
      expect(sel.frameRate, ExportFrameRateOption.followSequence);
      expect(sel.videoBitrateTier, isNull);
      final seq = const ExportRational(30000, 1001);
      expect(sel.resolveOutputSize(), isNull);
      expect(sel.resolveFrameRate(seq), seq);
    });

    test('named tiers give landscape size; portrait swaps', () {
      final p4k = ExportOutputSelection(resolution: ExportResolutionOption.p4k);
      expect(p4k.resolveOutputSize(), (3840, 2160));
      final p4kPortrait = ExportOutputSelection(
        resolution: ExportResolutionOption.p4k,
        portrait: true,
      );
      expect(p4kPortrait.resolveOutputSize(), (2160, 3840));
      final p720Portrait = ExportOutputSelection(
        resolution: ExportResolutionOption.p720,
        portrait: true,
      );
      expect(p720Portrait.resolveOutputSize(), (720, 1280));
    });

    test('custom uses the caller size and is not forced to a named size', () {
      final custom = ExportOutputSelection(
        resolution: ExportResolutionOption.custom,
        customWidth: 1000,
        customHeight: 1500,
      );
      expect(custom.resolveOutputSize(), (1000, 1500));
    });

    test('custom without a size is rejected, not silently defaulted', () {
      expect(
        () =>
            ExportOutputSelection(resolution: ExportResolutionOption.custom)
                .resolveOutputSize(),
        throwsArgumentError,
      );
      expect(
        () => ExportOutputSelection(
          resolution: ExportResolutionOption.p1080,
          customWidth: 1000,
          customHeight: 1000,
        ),
        throwsArgumentError,
      );
    });
  });

  group('ExportOutputSelection frame rate', () {
    test('explicit fps is an integer rational; sequence rational kept', () {
      const seq = ExportRational(30000, 1001);
      final sel30 = ExportOutputSelection(
        frameRate: ExportFrameRateOption.fps30,
      );
      expect(sel30.resolveFrameRate(seq), const ExportRational(30, 1));
      const follow = ExportOutputSelection.raw();
      expect(follow.resolveFrameRate(seq), seq);
    });
  });

  group('render queue carries the selection', () {
    test(
      'enqueue stores selection on the job and keeps it across status changes',
      () {
        final queue = RenderQueueManager();
        final sel = ExportOutputSelection(
          resolution: ExportResolutionOption.p2k,
          portrait: true,
          frameRate: ExportFrameRateOption.fps25,
          videoBitrateTier: ExportVideoBitrateTier.higher,
        );
        final id = queue.enqueue(
          timelineId: 't',
          outputName: 'o.mp4',
          preset: ExportPreset.h264,
          outputSelection: sel,
        );
        expect(queue.job(id)!.outputSelection, sel);
        queue.startNext();
        expect(queue.job(id)!.outputSelection, sel);
      },
    );

    test(
      'jobs without a selection default to follow-sequence and no fixed size',
      () {
        final queue = RenderQueueManager();
        final id = queue.enqueue(
          timelineId: 't',
          outputName: 'o.mp4',
          preset: ExportPreset.h264,
        );
        final sel = queue.job(id)!.outputSelection;
        expect(sel.resolution, isNull);
        expect(sel.frameRate, ExportFrameRateOption.followSequence);
      },
    );

    test('selecting a video bitrate tier does not change preset bitrates', () {
      final queue = RenderQueueManager();
      final id = queue.enqueue(
        timelineId: 't',
        outputName: 'o.mp4',
        preset: ExportPreset.h264,
        outputSelection: ExportOutputSelection(
          videoBitrateTier: ExportVideoBitrateTier.higher,
        ),
      );
      final job = queue.job(id)!;
      expect(
        job.outputSelection.videoBitrateTier,
        ExportVideoBitrateTier.higher,
      );
      expect(job.preset.videoBitrateKbps, 12000);
      expect(job.preset.audioBitrateKbps, 320);
      expect(ExportPreset.webm.videoBitrateKbps, 8000);
      expect(ExportPreset.webm.audioBitrateKbps, 160);
      expect(ExportPreset.audioOnly.audioBitrateKbps, 256);
    });
  });

  group('ExportOutputSelection audio sample rate (design 3.10 two layers)', () {
    test(
      'default keeps program 48 kHz; 44.1 is post-compose file rate only',
      () {
        const raw = ExportOutputSelection.raw();
        expect(raw.audioSampleRate, ExportAudioSampleRate.hz48000);
        expect(raw.resolveAudioSampleRateHz(), 48000);
        final sel441 = ExportOutputSelection(
          audioSampleRate: ExportAudioSampleRate.hz44100,
        );
        expect(sel441.resolveAudioSampleRateHz(), 44100);
        // Video bitrate tier remains label-only; audio bitrate numbers stay unset.
        expect(sel441.videoBitrateTier, isNull);
        expect(sel441.audioBitrateBps, isNull);
      },
    );
  });

  group('buildExportOutputSelectionFromUi', () {
    test('maps product-shell keys to selection including 44.1 kHz', () {
      final sel = buildExportOutputSelectionFromUi(
        resolutionKey: '720',
        portrait: true,
        frameRateKey: '24',
        audioSampleRateKey: '44100',
        videoBitrateTierKey: 'recommended',
      );
      expect(sel.resolveOutputSize(), (720, 1280));
      expect(
        sel.resolveFrameRate(const ExportRational(30, 1)),
        const ExportRational(24, 1),
      );
      expect(sel.resolveAudioSampleRateHz(), 44100);
      expect(sel.videoBitrateTier, ExportVideoBitrateTier.recommended);
      expect(sel.audioBitrateBps, isNull);
    });

    test('followCanvas + followSequence + 48000 is raw-equivalent', () {
      final sel = buildExportOutputSelectionFromUi(
        resolutionKey: 'followCanvas',
        frameRateKey: 'followSequence',
        audioSampleRateKey: '48000',
      );
      expect(sel.resolveOutputSize(), isNull);
      expect(sel.frameRate, ExportFrameRateOption.followSequence);
      expect(sel.resolveAudioSampleRateHz(), 48000);
    });
  });
}
