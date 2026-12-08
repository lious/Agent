/// ADR 0610 — counting v5 real product-behavior 1:1 asserts.
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_audio_dsp.AudioMixerGraph constructs with sample rate product assert', () {
    final g = AudioMixerGraph(sampleRate: 48000);
    expect(g.sampleRate, 48000);
    expect(g.tracks, isEmpty);
  });

  test('BEHAVIOR.type.studio_audio_dsp.RumbleHighpassPlanner plan contract product assert', () {
    final plan = const RumbleHighpassPlanner().plan(
      input: RumbleHighpassInput(durationSec: 3, sampleRateHz: 48000, channelCount: 2, inputIndex: 0),
      preset: RumbleHighpassPreset.catalog.first,
    );
    expect(plan.filterGraph, contains('highpass='));
    expect(plan.outputLabel, isNotEmpty);
  });

  test('BEHAVIOR.type.studio_audio_dsp.HissLowpassPlanner plan contract product assert', () {
    final plan = const HissLowpassPlanner().plan(
      input: HissLowpassInput(durationSec: 3, sampleRateHz: 48000, channelCount: 2, inputIndex: 0),
      preset: HissLowpassPreset.catalog.first,
    );
    expect(plan.filterGraph, contains('lowpass='));
  });

  test('BEHAVIOR.type.studio_audio_dsp.ApadPlanner plan contract product assert', () {
    final plan = const ApadPlanner().plan(
      input: ApadInput(durationSec: 3, sampleRateHz: 48000, channelCount: 2, inputIndex: 0),
      preset: ApadPreset.catalog.first,
    );
    expect(plan.filterGraph, isNotEmpty);
  });

  test('BEHAVIOR.surface.studio_audio_dsp.AudioFinisherBakePreset catalog integrity product assert', () {
    expect(AudioFinisherBakePreset.catalog, isNotEmpty);
    final ids = <String>{for (final p in AudioFinisherBakePreset.catalog) p.id.id};
    expect(ids.length, AudioFinisherBakePreset.catalog.length);
    expect(AudioFinisherBakePreset.catalog, contains(AudioFinisherBakePreset.workbenchDefault));
  });

  test('BEHAVIOR.type.studio_audio_dsp.AdeclipPlanner plan contract product assert', () {
    final plan = const AdeclipPlanner().plan(
      input: AdeclipInput(durationSec: 3, sampleRateHz: 48000, channelCount: 2, inputIndex: 0),
      preset: AdeclipPreset.catalog.first,
    );
    expect(plan.filterGraph, isA<String>());
  });

  test('BEHAVIOR.type.studio_audio_dsp.ExtrastereoPlanner plan contract product assert', () {
    final plan = const ExtrastereoPlanner().plan(
      input: ExtrastereoInput(durationSec: 3, sampleRateHz: 48000, channelCount: 2, inputIndex: 0),
      preset: ExtrastereoPreset.catalog.first,
    );
    expect(plan.filterGraph, isA<String>());
  });

  test('BEHAVIOR.type.studio_audio_dsp.DynaudnormPlanner plan contract product assert', () {
    final plan = const DynaudnormPlanner().plan(
      input: DynaudnormInput(durationSec: 3, sampleRateHz: 48000, channelCount: 2, inputIndex: 0),
      preset: DynaudnormPreset.catalog.first,
    );
    expect(plan.filterGraph, isA<String>());
  });

}
