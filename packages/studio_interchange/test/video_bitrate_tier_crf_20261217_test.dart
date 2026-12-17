import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

/// G1 video bitrate tier → H.264 CRF (plan 2026-12-17).
/// customVideoCrf legal range is 1–51 after Linux libx264 measured
/// `-profile:v main -crf 0` → "main profile doesn't support lossless".
void main() {
  group('resolveH264CrfFromVideoBitrateTier', () {
    test('null tier → no explicit CRF (default-23 label)', () {
      final r = resolveH264CrfFromVideoBitrateTier(
        const ExportOutputSelection.raw(),
      );
      expect(r.explicitCrf, isNull);
      expect(r.h264CrfLabel, 'default-23');
      expect(r.videoBitrateTierApplied, isFalse);
    });

    test('recommended → CRF 23', () {
      final r = resolveH264CrfFromVideoBitrateTier(
        ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.recommended),
      );
      expect(r.explicitCrf, 23);
      expect(r.h264CrfLabel, '23');
      expect(r.videoBitrateTierApplied, isTrue);
    });

    test('lower → CRF 28', () {
      final r = resolveH264CrfFromVideoBitrateTier(
        ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.lower),
      );
      expect(r.explicitCrf, 28);
      expect(r.h264CrfLabel, '28');
      expect(r.videoBitrateTierApplied, isTrue);
    });

    test('higher → CRF 18', () {
      final r = resolveH264CrfFromVideoBitrateTier(
        ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.higher),
      );
      expect(r.explicitCrf, 18);
      expect(r.h264CrfLabel, '18');
      expect(r.videoBitrateTierApplied, isTrue);
    });

    test('custom with legal CRF 1 and 51', () {
      final r1 = resolveH264CrfFromVideoBitrateTier(
        ExportOutputSelection(
          videoBitrateTier: ExportVideoBitrateTier.custom,
          customVideoCrf: 1,
        ),
      );
      expect(r1.explicitCrf, 1);
      expect(r1.h264CrfLabel, '1');
      final r51 = resolveH264CrfFromVideoBitrateTier(
        ExportOutputSelection(
          videoBitrateTier: ExportVideoBitrateTier.custom,
          customVideoCrf: 51,
        ),
      );
      expect(r51.explicitCrf, 51);
      expect(r51.h264CrfLabel, '51');
    });

    test('custom missing / 0 / -1 / 52 refuse S1_VIDEO_BITRATE_CUSTOM_INVALID', () {
      for (final crf in <int?>[null, 0, -1, 52]) {
        expect(
          () => resolveH264CrfFromVideoBitrateTier(
            ExportOutputSelection(
              videoBitrateTier: ExportVideoBitrateTier.custom,
              customVideoCrf: crf,
            ),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'S1_VIDEO_BITRATE_CUSTOM_INVALID',
            ),
          ),
          reason: 'customVideoCrf=$crf',
        );
      }
    });

    test('non-custom tier with customVideoCrf refuses CUSTOM_INVALID', () {
      expect(
        () => resolveH264CrfFromVideoBitrateTier(
          ExportOutputSelection(
            videoBitrateTier: ExportVideoBitrateTier.lower,
            customVideoCrf: 20,
          ),
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'S1_VIDEO_BITRATE_CUSTOM_INVALID',
          ),
        ),
      );
    });
  });

  group('requireH264VideoBitrateTierForPreset', () {
    test('H.264 allows any tier including null', () {
      requireH264VideoBitrateTierForPreset(
        ExportPreset.h264,
        ExportOutputSelection(videoBitrateTier: ExportVideoBitrateTier.lower),
      );
      requireH264VideoBitrateTierForPreset(
        ExportPreset.h264,
        const ExportOutputSelection.raw(),
      );
    });

    test('ProRes/WebM with non-null tier refuse TIER_PRESET_UNSUPPORTED', () {
      for (final preset in [ExportPreset.prores, ExportPreset.webm]) {
        expect(
          () => requireH264VideoBitrateTierForPreset(
            preset,
            ExportOutputSelection(
              videoBitrateTier: ExportVideoBitrateTier.recommended,
            ),
          ),
          throwsA(
            isA<StudioException>().having(
              (e) => e.code,
              'code',
              'S1_VIDEO_BITRATE_TIER_PRESET_UNSUPPORTED',
            ),
          ),
          reason: preset.id.name,
        );
      }
    });

    test('ProRes/WebM with null tier are allowed', () {
      requireH264VideoBitrateTierForPreset(
        ExportPreset.prores,
        const ExportOutputSelection.raw(),
      );
      requireH264VideoBitrateTierForPreset(
        ExportPreset.webm,
        const ExportOutputSelection.raw(),
      );
    });
  });

  group('ExportOutputSelection.customVideoCrf equality', () {
    test('customVideoCrf participates in == and hashCode', () {
      final a = ExportOutputSelection(
        videoBitrateTier: ExportVideoBitrateTier.custom,
        customVideoCrf: 12,
      );
      final b = ExportOutputSelection(
        videoBitrateTier: ExportVideoBitrateTier.custom,
        customVideoCrf: 12,
      );
      final c = ExportOutputSelection(
        videoBitrateTier: ExportVideoBitrateTier.custom,
        customVideoCrf: 18,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });

    test('buildExportOutputSelectionFromUi passes customVideoCrf', () {
      final sel = buildExportOutputSelectionFromUi(
        resolutionKey: 'followCanvas',
        frameRateKey: 'followSequence',
        audioSampleRateKey: '48000',
        videoBitrateTierKey: 'custom',
        customVideoCrf: 22,
      );
      expect(sel.videoBitrateTier, ExportVideoBitrateTier.custom);
      expect(sel.customVideoCrf, 22);
    });
  });
}
