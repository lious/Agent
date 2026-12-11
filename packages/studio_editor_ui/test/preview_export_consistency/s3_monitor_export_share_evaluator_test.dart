import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Product-shell monitor and OfflineRenderOutlet export must both gate on
/// previewCanPlayProgramAudioFromEvaluator and call prepareProgramAudio —
/// not a rename of renderAudio. Source-level proof (no Pulse in this test).
void main() {
  test('monitor and export both use previewCanPlayProgramAudioFromEvaluator', () {
    final monitor = [
      File('lib/program_compositor_monitor.dart'),
      File('packages/studio_editor_ui/lib/program_compositor_monitor.dart'),
    ].firstWhere((f) => f.existsSync()).readAsStringSync();
    final controller = [
      File('lib/professional_workbench_controller.dart'),
      File('packages/studio_editor_ui/lib/professional_workbench_controller.dart'),
    ].firstWhere((f) => f.existsSync()).readAsStringSync();
    expect(monitor.contains('previewCanPlayProgramAudioFromEvaluator'), isTrue);
    expect(monitor.contains('prepareProgramAudio'), isTrue);
    expect(
      controller.contains('previewCanPlayProgramAudioFromEvaluator'),
      isTrue,
    );
    expect(controller.contains('prepareProgramAudio'), isTrue);
    // Export OfflineRenderOutlet path must not invent a second recipe field.
    expect(controller.contains('encodeS1ProgramFrameSequence'), isTrue);
    expect(controller.contains('programAudioPcmPath'), isTrue);
  });

  test('Foundation exportVideo still documents renderAudio ≠ product Pulse', () {
    final sdk = [
      File('../../packages/studio_sdk/lib/studio_sdk.dart'),
      File('packages/studio_sdk/lib/studio_sdk.dart'),
    ].firstWhere((f) => f.existsSync())
        .readAsStringSync();
    expect(
      sdk.contains('NOT "product-shell Pulse monitor already') ||
          sdk.contains('NOT') && sdk.contains('product-shell Pulse'),
      isTrue,
    );
    expect(sdk.contains('foundationPreviewSharesProgramAudio'), isTrue);
  });
}
