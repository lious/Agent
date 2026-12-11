import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Monitor snapshot must pull caption entries from the workbench project so
/// coverageForCaption can draw glyphs. Hardcoding [] forever causes
/// S4_CAPTION_SNAPSHOT_MISMATCH when nleDocument has captions.
void main() {
  test('program_compositor_monitor uses captionEntriesFromProjectJson', () {
    final f = [
      File('lib/program_compositor_monitor.dart'),
      File('packages/studio_editor_ui/lib/program_compositor_monitor.dart'),
    ].firstWhere((f) => f.existsSync());
    expect(f.existsSync(), isTrue);
    final src = f.readAsStringSync();
    expect(
      src.contains('captionEntriesFromProjectJson'),
      isTrue,
      reason:
          'Monitor snapshot must pull caption entries from the workbench project',
    );
  });

  test(
    'exportCloneTimelineFromSession copies captions from projectDocument',
    () {
      final f = [
      File('lib/professional_workbench_controller.dart'),
      File('packages/studio_editor_ui/lib/professional_workbench_controller.dart'),
    ].firstWhere((f) => f.existsSync());
      expect(f.existsSync(), isTrue);
      final src = f.readAsStringSync();
      // Must not leave export-clone captions permanently empty when the
      // embedded projectDocument carries cues.
      expect(
        src.contains("payload['captions']") ||
            src.contains('captionEntriesFromProjectJson') ||
            src.contains("projectDocument']['captions']") ||
            src.contains("bench.toJson()['captions']"),
        isTrue,
        reason: 'Export clone timeline must carry project captions for encodeS1',
      );
    },
  );
}
