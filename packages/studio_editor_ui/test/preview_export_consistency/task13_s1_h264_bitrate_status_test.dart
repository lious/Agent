import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_interchange/studio_interchange.dart';

/// Design 3.10 / plan 2026-12-17 G1: H.264 video bitrate tier → CRF wiring.
///
/// Not a frozen remainingAcceptance test. Updated after four-bot approval of
/// video-bitrate-tier-and-prores-policy-plan-20261217.md.
/// Still does not apply ExportPreset.h264's 12000 kbps `-b:v`.
/// Does not claim preview=export.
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
      reason: 'S1 H.264 videoCodecArgs must not set -b:v',
    );
    expect(
      h264Case.contains('videoBitrateKbps'),
      isFalse,
      reason: 'S1 H.264 must not read ExportPreset.videoBitrateKbps',
    );
    expect(
      h264Case.contains("'-crf'"),
      isTrue,
      reason: 'S1 H.264 must wire optional -crf from videoBitrateTier',
    );
    expect(ExportPreset.h264.videoBitrateKbps, 12000);
  });

  test('videoBitrateTier maps to H.264 CRF (not label-only)', () {
    final src = File(
      'packages/studio_interchange/lib/src/render/export_parameter_options.dart',
    ).readAsStringSync();
    expect(
      src.contains('videoBitrateTier] selects an H.264 CRF'),
      isTrue,
      reason: 'API docs must state tier selects H.264 CRF',
    );
    expect(
      src.contains('label only'),
      isFalse,
      reason: 'label-only wording must be retired after CRF wiring',
    );
    final nullTier = resolveH264CrfFromVideoBitrateTier(
      const ExportOutputSelection.raw(),
    );
    expect(nullTier.explicitCrf, isNull);
    expect(nullTier.h264CrfLabel, 'default-23');
    final recommended = resolveH264CrfFromVideoBitrateTier(
      ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.recommended),
    );
    expect(recommended.explicitCrf, 23);
    expect(ExportPreset.h264.videoBitrateKbps, 12000);
    expect(ExportPreset.webm.videoBitrateKbps, 8000);
  });
}
