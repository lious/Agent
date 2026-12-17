import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// Design 3.10 status (pending other-bot review): do not invent kbps values.
///
/// Records current facts only:
/// - S1 H.264 encode does not apply ExportPreset.h264's 12000 kbps `-b:v`.
/// - `videoBitrateTier` is a label on ExportOutputSelection and does not change
///   ExportPreset / S1 encoder args.
/// Does not claim preview=export. Does not change product encoder settings.
void main() {
  test('S1 H.264 source omits ExportPreset.h264 12000 kbps -b:v', () {
    final src = File(
      'packages/studio_document/lib/src/s1_offline_program_frame_export_io.dart',
    ).readAsStringSync();
    expect(src.contains("'libx264'"), isTrue);
    expect(src.contains("'veryfast'"), isTrue);
    expect(
      src.contains("12000 kbps -b:v"),
      isTrue,
      reason: 'S1 H.264 must keep documented no -b:v policy',
    );
    final h264Case = src.split('case ExportPresetId.h264:')[1].split(
      'case ExportPresetId.prores:',
    )[0];
    expect(
      h264Case.contains("'-b:v'"),
      isFalse,
      reason: 'S1 H.264 videoCodecArgs must not set -b:v (status quo)',
    );
    expect(
      h264Case.contains('videoBitrateKbps'),
      isFalse,
      reason: 'S1 H.264 must not read ExportPreset.videoBitrateKbps',
    );
    expect(ExportPreset.h264.videoBitrateKbps, 12000);
  });

  test('videoBitrateTier is label-only on ExportOutputSelection', () {
    final src = File(
      'packages/studio_interchange/lib/src/render/export_parameter_options.dart',
    ).readAsStringSync();
    expect(
      src.contains('videoBitrateTier] is a label only'),
      isTrue,
      reason: 'API docs must state tier is label-only',
    );
    final withTier = ExportOutputSelection(
      resolution: ExportResolutionOption.p1080,
      frameRate: ExportFrameRateOption.fps30,
      videoBitrateTier: ExportVideoBitrateTier.recommended,
    );
    final withoutTier = ExportOutputSelection(
      resolution: ExportResolutionOption.p1080,
      frameRate: ExportFrameRateOption.fps30,
    );
    expect(withTier.videoBitrateTier, ExportVideoBitrateTier.recommended);
    expect(withoutTier.videoBitrateTier, isNull);
    expect(withTier.resolution, withoutTier.resolution);
    expect(withTier.frameRate, withoutTier.frameRate);
    // Selecting a tier must not mutate ExportPreset builtin kbps.
    expect(ExportPreset.h264.videoBitrateKbps, 12000);
    expect(ExportPreset.webm.videoBitrateKbps, 8000);
  });
}
