/// P0-A UI Batch 26 + Slice A7 + Slice A11: Main-shell inline collapsible host
/// for all 6 audio I-023 and V-024/I-060 diagnostic strips with optional live
/// [ValueListenable] subscription refresh, session reset, and read-only
/// deterministic JSON evidence summary preview/copy. Pure Flutter Web-safe;
/// never fabricates passing soak or parity samples; preserves I-023 & V-024
/// honesty locks.
library;

import 'dart:convert' show JsonEncoder;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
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

  int get activeStripCount {
    var count = 0;
    if (underrunSamples != null && underrunSamples!.isNotEmpty) count++;
    if (soakRuns != null && soakRuns!.isNotEmpty) count++;
    if (trendBaseline != null && trendCandidate != null) count++;
    if (closureSoakReport != null) count++;
    if (v024ParityReport != null) count++;
    if (v024QualificationRecords != null &&
        v024QualificationRecords!.isNotEmpty) {
      count++;
    }
    return count;
  }

  bool get hasAnyCapture => activeStripCount > 0;

  Map<String, Object?> toDeterministicEvidenceMap() =>
      AudioDiagnosticsDock.buildDeterministicEvidenceMap(this);

  String toDeterministicEvidenceJson({bool pretty = true}) =>
      AudioDiagnosticsDock.buildDeterministicEvidenceJson(this, pretty: pretty);
}

/// Inline collapsible audio I-023 / V-024 diagnostic host mounted inside
/// `ProfessionalInspector` ('混音' tab).
class AudioDiagnosticsDock extends StatefulWidget {
  const AudioDiagnosticsDock({
    super.key,
    this.data,
    this.dataListenable,
    this.onResetLiveCapture,
    this.onEvidenceJsonCopied,
    this.initiallyExpanded = false,
  });

  static const int supportedStripCount = 6;
  static const String evidenceSchemaVersion =
      'studio.audio.diagnostics.evidence.v1';
  static const Key dockKey = Key('audio-diagnostics-dock');
  static const Key toggleHeaderKey = Key('audio-diagnostics-dock-toggle');
  static const Key emptyStateKey = Key('audio-diagnostics-dock-empty');
  static const Key liveSummaryKey = Key('audio-diagnostics-dock-live-summary');
  static const Key resetLiveCaptureKey = Key('audio-diagnostics-dock-reset-live');
  static const Key toggleEvidenceJsonKey =
      Key('audio-diagnostics-dock-toggle-json');
  static const Key copyEvidenceJsonKey =
      Key('audio-diagnostics-dock-copy-json');
  static const Key evidenceJsonPreviewKey =
      Key('audio-diagnostics-dock-json-preview');
  static const Key copiedNoticeKey =
      Key('audio-diagnostics-dock-copied-notice');

  static Map<String, Object?> buildDeterministicEvidenceMap(
    AudioDiagnosticsBundleData? data,
  ) {
    final activeStrips = data?.activeStripCount ?? 0;
    final hasAny = data != null && data.hasAnyCapture;
    return <String, Object?>{
      'schema': evidenceSchemaVersion,
      'supportedStripCount': supportedStripCount,
      'activeStripCount': activeStrips,
      'hasAnyCapture': hasAny,
      'counts': <String, Object?>{
        'underrunSampleCount': data?.underrunSamples?.length ?? 0,
        'soakRunCount': data?.soakRuns?.length ?? 0,
        'hasTrendComparison':
            data?.trendBaseline != null && data?.trendCandidate != null,
        'hasClosureSoakReport': data?.closureSoakReport != null,
        'hasClosureTrendReport': data?.closureTrendReport != null,
        'hasV024ParityReport': data?.v024ParityReport != null,
        'v024QualificationRecordCount':
            data?.v024QualificationRecords?.length ?? 0,
      },
      'i023HonestyLocks': const <String, Object?>{
        'clockSource': 'pulse-service-noninterpolated',
        'pumpPolicy': 'pulse-event-poll-max2000us',
        'physicalPresentationVerified': false,
        'i023Closed': false,
        'canCloseI023': false,
        'verifiedOnLinuxNullSinkOnly': true,
        'singleRunPassIsSufficient': false,
        'provesPhysicalHardwareFix': false,
      },
      'v024HonestyLocks': const <String, Object?>{
        'defaultExportUsesLimiter': false,
        'v024OfficialGateFlipped': false,
        'verifiedOnLinuxCpuOnly': true,
        'platformReviewAccepted': false,
      },
    };
  }

  static String buildDeterministicEvidenceJson(
    AudioDiagnosticsBundleData? data, {
    bool pretty = true,
  }) {
    final map = buildDeterministicEvidenceMap(data);
    final encoder =
        pretty ? const JsonEncoder.withIndent('  ') : const JsonEncoder();
    return encoder.convert(map);
  }

  final AudioDiagnosticsBundleData? data;

  /// Optional live subscription source. When non-null, strictly takes
  /// precedence over static [data] (including when its current value is
  /// `null`, which shows the honest empty state rather than stale [data]).
  final ValueListenable<AudioDiagnosticsBundleData?>? dataListenable;

  /// Optional callback rendered inside the expanded dock to clear live
  /// session captures and return immediately to the honest empty state.
  final VoidCallback? onResetLiveCapture;

  /// Optional callback notified after the deterministic JSON evidence summary
  /// is copied to the clipboard.
  final ValueChanged<String>? onEvidenceJsonCopied;

  final bool initiallyExpanded;

  @override
  State<AudioDiagnosticsDock> createState() => _AudioDiagnosticsDockState();
}

class _AudioDiagnosticsDockState extends State<AudioDiagnosticsDock> {
  late bool _expanded = widget.initiallyExpanded;
  bool _jsonExpanded = false;
  bool _copiedNoticeVisible = false;

  Future<void> _copyEvidenceJson(AudioDiagnosticsBundleData? d) async {
    final json = AudioDiagnosticsDock.buildDeterministicEvidenceJson(d);
    await Clipboard.setData(ClipboardData(text: json));
    widget.onEvidenceJsonCopied?.call(json);
    if (!mounted) return;
    setState(() => _copiedNoticeVisible = true);
  }

  ButtonStyle _actionButtonStyle({bool highlighted = false}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      foregroundColor: Color(
        highlighted ? EditingBayTokens.accent : EditingBayTokens.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          highlighted ? EditingBayTokens.accent : EditingBayTokens.hairline,
        ),
      ),
      backgroundColor: const Color(EditingBayTokens.surface),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenable = widget.dataListenable;
    if (listenable != null) {
      return ValueListenableBuilder<AudioDiagnosticsBundleData?>(
        valueListenable: listenable,
        builder: (context, liveData, _) => _buildDock(liveData),
      );
    }
    return _buildDock(widget.data);
  }

  Widget _buildDock(AudioDiagnosticsBundleData? d) {
    final hasAny = d != null && d.hasAnyCapture;
    final activeStrips = d?.activeStripCount ?? 0;
    final sampleCount = d?.underrunSamples?.length ?? 0;
    final runCount = d?.soakRuns?.length ?? 0;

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
              constraints: const BoxConstraints(
                minHeight: EditingBayTokens.minTouch,
                minWidth: EditingBayTokens.minTouch,
              ),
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            '音频 I-023 / V-024 诊断与证据门禁（6 项）',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(EditingBayTokens.textPrimary),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'I-023 未关闭 · 默认导出未启用 Limiter · 仅限云端 Linux 本机验证',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(EditingBayTokens.textSecondary),
                            ),
                          ),
                          if (hasAny) ...[
                            const SizedBox(height: 2),
                            Text(
                              key: AudioDiagnosticsDock.liveSummaryKey,
                              '已采集 $activeStrips/${AudioDiagnosticsDock.supportedStripCount} 项 · I-023 $sampleCount 样本 / $runCount 轮',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(EditingBayTokens.textPrimary),
                              ),
                            ),
                          ],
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        key: AudioDiagnosticsDock.toggleEvidenceJsonKey,
                        onPressed: () =>
                            setState(() => _jsonExpanded = !_jsonExpanded),
                        style: _actionButtonStyle(highlighted: _jsonExpanded),
                        icon: Icon(
                          _jsonExpanded
                              ? Icons.data_object
                              : Icons.code_outlined,
                          size: 16,
                        ),
                        label: Text(
                          _jsonExpanded ? '收起 JSON 摘要' : '查看 JSON 摘要',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      OutlinedButton.icon(
                        key: AudioDiagnosticsDock.copyEvidenceJsonKey,
                        onPressed: () => _copyEvidenceJson(d),
                        style: _actionButtonStyle(),
                        icon: const Icon(Icons.copy_outlined, size: 16),
                        label: const Text(
                          '复制 JSON 摘要',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      if (widget.onResetLiveCapture != null)
                        OutlinedButton.icon(
                          key: AudioDiagnosticsDock.resetLiveCaptureKey,
                          onPressed: widget.onResetLiveCapture,
                          style: _actionButtonStyle(),
                          icon: const Icon(Icons.refresh_outlined, size: 16),
                          label: const Text(
                            '清空实时采样',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  if (_copiedNoticeVisible) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        key: AudioDiagnosticsDock.copiedNoticeKey,
                        '已复制确定性 JSON 证据摘要（含 I-023 / V-024 永久诚实锁）',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(EditingBayTokens.accent),
                        ),
                      ),
                    ),
                  ],
                  if (_jsonExpanded) ...[
                    const SizedBox(height: 8),
                    Container(
                      key: AudioDiagnosticsDock.evidenceJsonPreviewKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surface),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: const Color(EditingBayTokens.hairline),
                        ),
                      ),
                      child: SelectableText(
                        AudioDiagnosticsDock.buildDeterministicEvidenceJson(d),
                        style: const TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: Color(EditingBayTokens.textPrimary),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (!hasAny)
                    Container(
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
                  else ...[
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
                ],
              ),
            ),
        ],
      ),
    );
  }
}
