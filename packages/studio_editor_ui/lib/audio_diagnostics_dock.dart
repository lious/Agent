/// P0-A UI Batch 26: Main-shell inline collapsible host for all 6 audio I-023
/// and V-024/I-060 diagnostic strips. Pure Flutter Web-safe; never fabricates
/// passing soak or parity samples; preserves I-023 & V-024 honesty locks.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_i023_closure_evidence_gate_strip.dart';
import 'package:studio_editor_ui/audio_i023_multi_run_soak_strip.dart';
import 'package:studio_editor_ui/audio_i023_soak_trend_strip.dart';
import 'package:studio_editor_ui/audio_i023_underrun_phase_strip.dart';
import 'package:studio_editor_ui/audio_v024_parity_diagnostics_strip.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

/// Optional real audio diagnostic captures injected from the host. Omitted
/// fields stay uncollected and never synthesize passing samples.
class AudioDiagnosticsBundleData {
  const AudioDiagnosticsBundleData({
    this.underrunSamples,
    this.soakRuns,
    this.trendBaseline,
    this.trendCandidate,
    this.closureSoakReport,
    this.closureTrendReport,
    this.v024ParityReport,
    this.v024QualificationRecords,
  });

  final List<I023PulsePhaseSample>? underrunSamples;
  final List<I023PulseSoakRunInput>? soakRuns;
  final I023PulseMultiRunSoakReport? trendBaseline;
  final I023PulseMultiRunSoakReport? trendCandidate;
  final I023PulseMultiRunSoakReport? closureSoakReport;
  final I023PulseSoakTrendComparisonReport? closureTrendReport;
  final dsp.V024AutomationManualGainParityReport? v024ParityReport;
  final List<dsp.V024SliceEvidenceRecord>? v024QualificationRecords;

  bool get hasAnyCapture =>
      (underrunSamples != null && underrunSamples!.isNotEmpty) ||
      (soakRuns != null && soakRuns!.isNotEmpty) ||
      (trendBaseline != null && trendCandidate != null) ||
      closureSoakReport != null ||
      v024ParityReport != null ||
      (v024QualificationRecords != null &&
          v024QualificationRecords!.isNotEmpty);
}

/// Inline collapsible audio I-023 / V-024 diagnostic host mounted inside
/// `ProfessionalInspector` ('混音' tab).
class AudioDiagnosticsDock extends StatefulWidget {
  const AudioDiagnosticsDock({
    super.key,
    this.data,
    this.initiallyExpanded = false,
  });

  static const int supportedStripCount = 6;
  static const Key dockKey = Key('audio-diagnostics-dock');
  static const Key toggleHeaderKey = Key('audio-diagnostics-dock-toggle');
  static const Key emptyStateKey = Key('audio-diagnostics-dock-empty');

  final AudioDiagnosticsBundleData? data;
  final bool initiallyExpanded;

  @override
  State<AudioDiagnosticsDock> createState() => _AudioDiagnosticsDockState();
}

class _AudioDiagnosticsDockState extends State<AudioDiagnosticsDock> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final hasAny = d != null && d.hasAnyCapture;
    return Container(
      key: AudioDiagnosticsDock.dockKey,
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.canvas),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: AudioDiagnosticsDock.toggleHeaderKey,
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.graphic_eq_outlined,
                      size: 18,
                      color: Color(EditingBayTokens.textPrimary),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '音频 I-023 / V-024 诊断与证据门禁（6 项）',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(EditingBayTokens.textPrimary),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'I-023 未关闭 · 默认导出未启用 Limiter · 仅限云端 Linux 本机验证',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(EditingBayTokens.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: const Color(EditingBayTokens.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: !hasAny
                  ? Container(
                      key: AudioDiagnosticsDock.emptyStateKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surface),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: const Text(
                        '未采集本机音频诊断样本（I-023 仍未关闭，V-024 官方门禁未翻转，不伪造通过样例）。',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(EditingBayTokens.textSecondary),
                        ),
                      ),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (d.underrunSamples != null &&
                            d.underrunSamples!.isNotEmpty) ...[
                          AudioI023UnderrunPhaseStrip(
                            samples: d.underrunSamples!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.soakRuns != null && d.soakRuns!.isNotEmpty) ...[
                          AudioI023MultiRunSoakStrip(runs: d.soakRuns!),
                          const SizedBox(height: 8),
                        ],
                        if (d.trendBaseline != null &&
                            d.trendCandidate != null) ...[
                          AudioI023SoakTrendStrip(
                            baseline: d.trendBaseline!,
                            candidate: d.trendCandidate!,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.closureSoakReport != null) ...[
                          AudioI023ClosureEvidenceGateStrip(
                            soakReport: d.closureSoakReport!,
                            trendReport: d.closureTrendReport,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.v024ParityReport != null) ...[
                          AudioV024ParityDiagnosticsStrip(
                            initialReport: d.v024ParityReport,
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (d.v024QualificationRecords != null &&
                            d.v024QualificationRecords!.isNotEmpty)
                          AudioV024QualificationBundleStrip(
                            records: d.v024QualificationRecords!,
                          ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }
}
