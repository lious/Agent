import 'package:studio_document/audio_bus.dart';
import 'package:studio_document/clip_gain.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/time.dart';
import 'package:test/test.dart';

/// Recording compositor: stamps a single evaluation id so outlets cannot
/// pretend they re-evaluated effects.
final class _RecordingCompositor implements ProgramCompositor {
  int composeCount = 0;
  ProgramCompositorInput? lastInput;

  @override
  ProgramCompositorOutput compose(ProgramCompositorInput input) {
    composeCount += 1;
    lastInput = input;
    final evaluationId = 'eval-$composeCount-frame-${input.deliveryFrameIndex}';
    return ProgramCompositorOutput(
      frame: ProgramFrame(
        deliveryFrameIndex: input.deliveryFrameIndex,
        effectEvaluationId: evaluationId,
      ),
      audio: ProgramAudio(
        effectEvaluationId: evaluationId,
        includesEmbeddedAudio: input.snapshot.includeEmbeddedAudioInProgramAudio,
        appliedLimiter: input.limiterChoice.enabled,
      ),
    );
  }
}

NormalizedTimelineSnapshot _sampleSnapshot({
  bool includeEmbedded = false,
}) {
  return NormalizedTimelineSnapshot(
    mediaVersionsByClipId: const {'v1': 'media-rev-a'},
    captionEntries: const [
      {
        'id': 'cap1',
        'timelineRange': {
          'start': {'n': 0, 'd': 1},
          'duration': {'n': 1, 'd': 1},
        },
        'text': 'hello',
      },
    ],
    captionFonts: const ['NotoSans'],
    clipGainsByClipId: {
      'a1': OfficialClipGain(
        staticDb: -3,
        automation: GainEnvelope([
          GainPoint(Q.of(0), -3, interpolation: GainInterpolation.hold),
          GainPoint(Q.of(1), 0, interpolation: GainInterpolation.linear),
        ]),
      ),
    },
    includeEmbeddedAudioInProgramAudio: includeEmbedded,
  );
}

void main() {
  test('snapshot carries media versions, captions/fonts, and officialClipGain',
      () {
    final snapshot = _sampleSnapshot();
    expect(snapshot.mediaVersionsByClipId['v1'], 'media-rev-a');
    expect(snapshot.captionEntries.single['id'], 'cap1');
    expect(snapshot.captionFonts, ['NotoSans']);
    final gain = snapshot.clipGainsByClipId['a1']!;
    expect(gain.staticDb, -3);
    expect(gain.automation, isNotNull);
    expect(gain.automation!.points.length, 2);
    expect(
      gain.automation!.points.last.interpolation,
      GainInterpolation.linear,
    );
  });

  test('compositor input is snapshot + delivery frame + limiter choice', () {
    final input = ProgramCompositorInput(
      snapshot: _sampleSnapshot(includeEmbedded: true),
      deliveryFrameIndex: 12,
      limiterChoice: const ProgramLimiterChoice(enabled: true),
    );
    expect(input.deliveryFrameIndex, 12);
    expect(input.limiterChoice.enabled, isTrue);
    expect(input.snapshot.includeEmbeddedAudioInProgramAudio, isTrue);
  });

  test('embedded audio flag rides the same compose evaluation, not a second path',
      () {
    final compositor = _RecordingCompositor();
    final withEmbedded = compositor.compose(
      ProgramCompositorInput(
        snapshot: _sampleSnapshot(includeEmbedded: true),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    final withoutEmbedded = compositor.compose(
      ProgramCompositorInput(
        snapshot: _sampleSnapshot(includeEmbedded: false),
        deliveryFrameIndex: 0,
        limiterChoice: const ProgramLimiterChoice(enabled: false),
      ),
    );
    expect(withEmbedded.audio.includesEmbeddedAudio, isTrue);
    expect(withoutEmbedded.audio.includesEmbeddedAudio, isFalse);
    expect(
      withEmbedded.audio.effectEvaluationId,
      withEmbedded.frame.effectEvaluationId,
    );
    expect(
      withoutEmbedded.audio.effectEvaluationId,
      withoutEmbedded.frame.effectEvaluationId,
    );
  });

  test('realtime and offline outlets only forward compositor output', () {
    final compositor = _RecordingCompositor();
    final realtime = RealtimePlaybackOutlet(compositor);
    final offline = OfflineRenderOutlet(compositor);
    final input = ProgramCompositorInput(
      snapshot: _sampleSnapshot(includeEmbedded: true),
      deliveryFrameIndex: 7,
      limiterChoice: const ProgramLimiterChoice(enabled: true),
    );

    final preview = realtime.present(input);
    final render = offline.encode(input);

    expect(compositor.composeCount, 2);
    expect(preview.frame.deliveryFrameIndex, 7);
    expect(render.frame.deliveryFrameIndex, 7);
    expect(preview.frame.effectEvaluationId, 'eval-1-frame-7');
    expect(render.frame.effectEvaluationId, 'eval-2-frame-7');
    expect(preview.audio.appliedLimiter, isTrue);
    expect(render.audio.appliedLimiter, isTrue);
    expect(preview.audio.includesEmbeddedAudio, isTrue);
    expect(render.audio.includesEmbeddedAudio, isTrue);

    // Outlets must not invent a second evaluation id or alter effect fields.
    expect(preview.audio.effectEvaluationId, preview.frame.effectEvaluationId);
    expect(render.audio.effectEvaluationId, render.frame.effectEvaluationId);
  });
}
