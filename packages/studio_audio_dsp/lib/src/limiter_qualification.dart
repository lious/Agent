/// Local CPU fixture qualification for V-024 / I-060.
///
/// Runs the synthesised pulse / sine / overload / flush checks that
/// can be verified on this machine. Does **not** flip official
/// advanced-dsp, does **not** update task-status, and does **not** put
/// the limiter on the default export path. Gaps (frozen AppProfile /
/// device fingerprint / native audio_dsp / store-device runs) are
/// recorded explicitly.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'buffer.dart';
import 'fixtures.dart';
import 'limiter.dart';
import 'limiter_export_policy.dart';
import 'limiter_fallback.dart';
import 'limiter_registry.dart';
import 'limiter_stream.dart';
import 'normalizer.dart';
import 'presets.dart';
import 'sha256.dart';
import 'true_peak.dart';

final class QualificationCheck {
  const QualificationCheck({
    required this.id,
    required this.task,
    required this.coveredLocally,
    required this.passed,
    required this.detail,
  });

  final String id;
  final String task; // V-024 | I-060
  final bool coveredLocally;
  final bool passed;
  final String detail;

  Map<String, Object?> toJson() => {
        'id': id,
        'task': task,
        'coveredLocally': coveredLocally,
        'passed': passed,
        'detail': detail,
      };
}

final class LocalCpuLimiterQualificationReport {
  const LocalCpuLimiterQualificationReport({
    required this.candidate,
    required this.checks,
    required this.gaps,
    required this.defaultExportUsesLimiter,
    required this.advancedDspQualified,
    required this.v024Claimed,
    required this.i060Claimed,
    required this.fixtureFingerprint,
  });

  final String candidate;
  final List<QualificationCheck> checks;
  final List<String> gaps;
  final bool defaultExportUsesLimiter;
  final bool advancedDspQualified;
  final bool v024Claimed;
  final bool i060Claimed;
  final String fixtureFingerprint;

  bool get allCoveredLocalChecksPassed =>
      checks.where((c) => c.coveredLocally).every((c) => c.passed);

  Map<String, Object?> toJson() => {
        'candidate': candidate,
        'checks': [for (final c in checks) c.toJson()],
        'gaps': gaps,
        'defaultExportUsesLimiter': defaultExportUsesLimiter,
        'advancedDspQualified': advancedDspQualified,
        'v024Claimed': v024Claimed,
        'i060Claimed': i060Claimed,
        'fixtureFingerprint': fixtureFingerprint,
        'allCoveredLocalChecksPassed': allCoveredLocalChecksPassed,
        'officialGatePassed': false,
      };

  String toPrettyJson() =>
      const JsonEncoder.withIndent('  ').convert(toJson());
}

/// Selects the Dart CPU DSP candidate (ADR 0366) and exercises the
/// local fixtures required by V-024 steps.
final class LocalCpuLimiterQualification {
  LocalCpuLimiterQualification({
    TruePeakLimiterNode? node,
    LoudnessNormalizer? normalizer,
  })  : node = node ?? TruePeakLimiterNode(),
        normalizer = normalizer ?? LoudnessNormalizer();

  final TruePeakLimiterNode node;
  final LoudnessNormalizer normalizer;

  static const candidateId =
      'dart-TruePeakLimiterNode@studio_audio_dsp/ADR-0366';

  LocalCpuLimiterQualificationReport run() {
    final checks = <QualificationCheck>[];
    const ceiling = -1.0;

    for (final entry in [
      ('pulse', GoldenSignals.impulsePulse()),
      (
        'sine_hot',
        GoldenSignals.sine(
          frequencyHz: 1000,
          peak: 2.0,
          sampleRate: 48000,
          seconds: 1,
        ),
      ),
      ('overload_step', GoldenSignals.clippedStep()),
      ('inter_sample', GoldenSignals.interSamplePeak()),
    ]) {
      final name = entry.$1;
      final input = entry.$2;
      final (output, trace) = node.process(input, ceilingDbTp: ceiling);
      final tp = TruePeakEstimator().peakLinearBuffer(output.planes);
      final tpDb = TruePeakEstimator.toDbTp(tp);
      var hasNaN = false;
      for (final plane in output.planes) {
        for (final s in plane) {
          if (!s.isFinite) hasNaN = true;
        }
      }
      final lengthErr = (output.frames - input.frames).abs();
      final ceilingOk = tpDb.isFinite && tpDb <= ceiling + 0.1;
      checks.add(
        QualificationCheck(
          id: 'v024_ceiling_$name',
          task: 'V-024',
          coveredLocally: true,
          passed: ceilingOk && !hasNaN && lengthErr <= 1,
          detail:
              'tpDb=${tpDb.isFinite ? tpDb.toStringAsFixed(3) : 'NaN'} '
              'lengthErr=$lengthErr maxGR=${trace.maxGainReductionDb.toStringAsFixed(2)}',
        ),
      );
    }

    final stream = TruePeakLimiterStream(node: node);
    final underCeiling = GoldenSignals.sine(
      frequencyHz: 440,
      peak: 0.2,
      sampleRate: 48000,
      seconds: 0.5,
    );
    final (_, flushReport) =
        stream.processWithFlush(underCeiling, ceilingDbTp: ceiling);
    checks.add(
      QualificationCheck(
        id: 'v024_flush_length_phase',
        task: 'V-024',
        coveredLocally: true,
        passed: flushReport.meetsV024Length &&
            flushReport.meetsV024Phase &&
            flushReport.meetsV024NaN &&
            flushReport.meetsV024Ceiling,
        detail: flushReport.toJson().toString(),
      ),
    );

    final fixture = GoldenSignals.hotMultiTone(seconds: 1);
    final (first, _) = node.process(fixture, ceilingDbTp: ceiling);
    final (second, _) = node.process(fixture, ceilingDbTp: ceiling);
    var identical = first.frames == second.frames;
    if (identical) {
      for (var c = 0; c < first.channels; c++) {
        for (var i = 0; i < first.frames; i++) {
          if (first.planes[c][i] != second.planes[c][i]) {
            identical = false;
            break;
          }
        }
      }
    }
    final fingerprint = fingerprintBuffer(first);
    checks.add(
      QualificationCheck(
        id: 'v024_fixture_repeatability',
        task: 'V-024',
        coveredLocally: true,
        passed: identical,
        detail: 'fingerprint=$fingerprint',
      ),
    );

    final registry = AudioDspRegistry(limiter: node, normalizer: normalizer);
    checks.add(
      QualificationCheck(
        id: 'i060_same_preview_export_node',
        task: 'I-060',
        coveredLocally: true,
        passed: registry.samePreviewExportNode &&
            registry.descriptorFor('preview').id ==
                registry.descriptorFor('export').id,
        detail:
            'preview=${registry.descriptorFor('preview').id} '
            'export=${registry.descriptorFor('export').id}',
      ),
    );

    final history = LoudnessPresetHistory();
    history.setPreset(LoudnessPreset.podcastMobile);
    history.setPreset(LoudnessPreset.ebuR128);
    history.undo();
    final undoOk = history.current.id == LoudnessPreset.podcastMobile.id;
    history.undo();
    final undoOk2 = history.current.id == LoudnessPreset.youtubeWeb.id;
    checks.add(
      QualificationCheck(
        id: 'i060_preset_undo',
        task: 'I-060',
        coveredLocally: true,
        passed: undoOk && undoOk2,
        detail: 'current=${history.current.id}',
      ),
    );

    final manualNormalizer = LoudnessNormalizer(limiter: node);
    manualNormalizer.setManualGainDb(-1.5);
    final before = manualNormalizer.manualGainDb;
    manualNormalizer.normalizeTwoPass(
      GoldenSignals.calibrationSine20dB(seconds: 3.5),
      targetLufs: -14.0,
    );
    final after = manualNormalizer.manualGainDb;
    checks.add(
      QualificationCheck(
        id: 'i060_manual_gain_protected',
        task: 'I-060',
        coveredLocally: true,
        passed: before == -1.5 && after == -1.5,
        detail: 'before=$before after=$after',
      ),
    );

    checks.add(
      QualificationCheck(
        id: 'i060_truepeak_length_via_v024',
        task: 'I-060',
        coveredLocally: true,
        passed: checks
            .where((c) => c.id.startsWith('v024_ceiling_'))
            .every((c) => c.passed),
        detail: 'inherits local V-024 ceiling/length checks',
      ),
    );

    final admission =
        LimiterExportAdmission(node: node, normalizer: normalizer);
    final option = admission.optionState();
    final noOptIn = admission.admit(const LimiterExportRequest());
    var optInRefused = false;
    try {
      admission.admit(const LimiterExportRequest(userOptIn: true));
    } catch (_) {
      optInRefused = true;
    }
    checks.add(
      QualificationCheck(
        id: 'export_option_unavailable_until_v024',
        task: 'I-060',
        coveredLocally: true,
        passed: !option.available &&
            !option.defaultEnabled &&
            !noOptIn.limiterApplied &&
            optInRefused &&
            !admission.defaultExportUsesLimiter,
        detail: option.reasonEn,
      ),
    );

    final fallback = LimiterFallbackProcessor();
    final hot = GoldenSignals.sine(
      frequencyHz: 1000,
      peak: 2.0,
      sampleRate: 48000,
      seconds: 0.25,
    );
    final fb = fallback.applyBasicGain(
      hot,
      manualGainDb: 0,
      ceilingDbTp: ceiling,
    );
    checks.add(
      QualificationCheck(
        id: 'v024_failure_keeps_basic_gain',
        task: 'V-024',
        coveredLocally: true,
        passed: !fb.advancedLimiterEnabled &&
            fb.warning != null &&
            fb.manualGainDb == 0,
        detail: fb.warning?.detailEn ?? 'no-warning',
      ),
    );

    const gaps = <String>[
      'Official frozen AppProfileVersion / DeviceRuntimeModelFingerprint not run',
      'tools/spikes/limiter acceptance against a device-signed profile not run',
      'native/studio_media/audio_dsp/ not opened (ADR 0366 selected Dart CPU candidate)',
      'Official task-status V-024 / I-060 remain planned; remainingAcceptance unchanged',
      'Store / paid / real-device suites not executed',
      'Local CPU green does not authorize advancedDspQualified=true for export',
    ];

    checks.add(
      const QualificationCheck(
        id: 'v024_official_frozen_profile',
        task: 'V-024',
        coveredLocally: false,
        passed: false,
        detail: 'Requires frozen profile + device fingerprint; not run here',
      ),
    );
    checks.add(
      const QualificationCheck(
        id: 'i060_official_advanced_dsp_gate',
        task: 'I-060',
        coveredLocally: false,
        passed: false,
        detail: 'Gate V-024=advanced-dsp not granted by official acceptance',
      ),
    );

    return LocalCpuLimiterQualificationReport(
      candidate: candidateId,
      checks: checks,
      gaps: gaps,
      defaultExportUsesLimiter: false,
      advancedDspQualified: false,
      v024Claimed: false,
      i060Claimed: false,
      fixtureFingerprint: fingerprint,
    );
  }

  /// Stable SHA-256 of IEEE-754 little-endian sample bytes. Uses only
  /// 32-bit-safe APIs (no 64-bit integer literals) for dart2js.
  static String fingerprintBuffer(AudioBuffer buffer) {
    final header = ByteData(12);
    header.setUint32(0, buffer.sampleRate, Endian.little);
    header.setUint32(4, buffer.channels, Endian.little);
    header.setUint32(8, buffer.frames, Endian.little);
    final bytes = <int>[
      ...header.buffer.asUint8List(),
    ];
    final sample = ByteData(8);
    for (final plane in buffer.planes) {
      for (final value in plane) {
        sample.setFloat64(0, value, Endian.little);
        bytes.addAll(sample.buffer.asUint8List());
      }
    }
    return Sha256.hashBytes(bytes);
  }
}
