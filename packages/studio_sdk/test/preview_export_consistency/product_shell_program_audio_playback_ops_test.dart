import 'package:studio_sdk/product_shell_program_audio_evaluator.dart';
import 'package:test/test.dart';

/// open starts play; seek is playhead drag and does not start play.
void main() {
  test('productShellProgramAudioPlaybackCommand opens with startSample', () {
    final cmd = productShellProgramAudioPlaybackCommand(
      path: '/tmp/mix.f32',
      sampleCount: 96000,
      startSample: 48000,
    );
    expect(cmd['op'], 'open');
    expect(cmd['path'], '/tmp/mix.f32');
    expect(cmd['sampleCount'], 96000);
    expect(cmd['startSample'], 48000);
    expect(cmd.containsKey('paused'), isFalse);
    expect(cmd.containsKey('sample'), isFalse);
  });

  test('productShellProgramAudioSeekCommand seeks sample only', () {
    final cmd = productShellProgramAudioSeekCommand(sample: 24000);
    expect(cmd['op'], 'seek');
    expect(cmd['sample'], 24000);
    expect(cmd.containsKey('path'), isFalse);
    expect(cmd.containsKey('startSample'), isFalse);
  });
}
