/// P0-A UI Batch 26 + Slice A7 + Slice A11 + Slice A23: Main-shell inline
/// collapsible host for all 6 audio I-023 and V-024/I-060 diagnostic strips
/// with optional live [ValueListenable] subscription refresh, session reset,
/// CapCut-style 5-state liveRegion overview badge, I-023 / V-024 partition
/// filter chips, accessible touch targets, and read-only deterministic JSON
/// evidence summary preview/copy with timer-free auto-reset. Pure Flutter
/// Web-safe; never fabricates passing soak or parity samples; preserves all
/// I-023 & V-024 honesty locks.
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
import 'package:studio_editor_ui/audio_diagnostics_dock_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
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

  int get i023ActiveStripCount {
    var count = 0;
    if (underrunSamples != null && underrunSamples!.isNotEmpty) count++;
    if (soakRuns != null && soakRuns!.isNotEmpty) count++;
    if (trendBaseline != null && trendCandidate != null) count++;
    if (closureSoakReport != null) count++;
    return count;
  }

  int get v024ActiveStripCount {
    var count = 0;
    if (v024ParityReport != null) count++;
    if (v024QualificationRecords != null &&
        v024QualificationRecords!.isNotEmpty) {
      count++;
    }
    return count;
  }

  int get activeStripCount => i023ActiveStripCount + v024ActiveStripCount;

  bool get hasAnyCapture => activeStripCount > 0;

  Map<String, Object?> toDeterministicEvidenceMap() =>
      AudioDiagnosticsDock.buildDeterministicEvidenceMap(this);

  String toDeterministicEvidenceJson({bool pretty = true}) =>
      AudioDiagnosticsDock.buildDeterministicEvidenceJson(this, pretty: pretty);
}

enum _AudioDiagnosticsPartitionFilter {
  all,
  i023,
  v024,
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
  static const Key statusBadgeKey = Key('audio-diagnostics-dock-status-badge');
  static const Key filterAllKey = Key('audio-diagnostics-dock-filter-all');
  static const Key filterI023Key = Key('audio-diagnostics-dock-filter-i023');
  static const Key filterV024Key = Key('audio-diagnostics-dock-filter-v024');
  static const Key filterEmptyKey = Key('audio-diagnostics-dock-filter-empty');

  static const List<String> permanentHonestyLocks = <String>[
    'clockSource=pulse-service-noninterpolated',
    'pumpPolicy=pulse-event-poll-max2000us',
    'physicalPresentationVerified=false',
    'i023Closed=false',
    'canCloseI023=false',
    'verifiedOnLinuxNullSinkOnly=true',
    'singleRunPassIsSufficient=false',
    'provesPhysicalHardwareFix=false',
    'defaultExportUsesLimiter=false',
    'v024OfficialGateFlipped=false',
    'verifiedOnLinuxCpuOnly=true',
    'platformReviewAccepted=false',
  ];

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
  EditingBayPalette _palette = EditingBayPalette.resolve(
    skinMode: EditingBaySkinMode.darkPro,
    accentPreset: EditingBayAccentPreset.iceBlue,
  );
  AudioDiagnosticsDockStrings _strings =
      AudioDiagnosticsDockStrings.forLocale(StudioUiLocale.zhHans);
  late bool _expanded = widget.initiallyExpanded;
  bool _jsonExpanded = false;
  bool _copiedNoticeVisible = false;
  _AudioDiagnosticsPartitionFilter _partitionFilter =
      _AudioDiagnosticsPartitionFilter.all;

  @override
  void initState() {
    super.initState();
    widget.dataListenable?.addListener(_handleLiveDataChanged);
  }

  @override
  void didUpdateWidget(covariant AudioDiagnosticsDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dataListenable != widget.dataListenable) {
      oldWidget.dataListenable?.removeListener(_handleLiveDataChanged);
      widget.dataListenable?.addListener(_handleLiveDataChanged);
      if (_copiedNoticeVisible) {
        _copiedNoticeVisible = false;
      }
    } else if (oldWidget.data != widget.data && _copiedNoticeVisible) {
      _copiedNoticeVisible = false;
    }
  }

  @override
  void dispose() {
    widget.dataListenable?.removeListener(_handleLiveDataChanged);
    super.dispose();
  }

  void _handleLiveDataChanged() {
    if (_copiedNoticeVisible && mounted) {
      setState(() => _copiedNoticeVisible = false);
    }
  }

  Future<void> _copyEvidenceJson(AudioDiagnosticsBundleData? d) async {
    final json = AudioDiagnosticsDock.buildDeterministicEvidenceJson(d);
    await Clipboard.setData(ClipboardData(text: json));
    widget.onEvidenceJsonCopied?.call(json);
    if (!mounted) return;
    setState(() => _copiedNoticeVisible = true);
  }

  void _handleToggleExpanded() {
    setState(() {
      _expanded = !_expanded;
      _copiedNoticeVisible = false;
    });
  }

  void _handleToggleJsonPreview() {
    setState(() {
      _jsonExpanded = !_jsonExpanded;
      _copiedNoticeVisible = false;
    });
  }

  void _handleSelectFilter(_AudioDiagnosticsPartitionFilter next) {
    setState(() {
      _partitionFilter = next;
      _copiedNoticeVisible = false;
    });
  }

  void _handleResetLiveCapture() {
    if (_copiedNoticeVisible) {
      setState(() => _copiedNoticeVisible = false);
    }
    widget.onResetLiveCapture?.call();
  }

  ButtonStyle _actionButtonStyle({bool highlighted = false}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      foregroundColor: Color(
        highlighted ? _palette.onAccent : _palette.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          highlighted ? _palette.accent : _palette.hairline,
        ),
      ),
      backgroundColor: Color(
        highlighted ? _palette.accent : _palette.surfaceRaised,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
    );
  }

  ({String label, int colorHex}) _resolveStatusBadge(
    AudioDiagnosticsBundleData? d,
  ) {
    final activeStrips = d?.activeStripCount ?? 0;
    final i023Count = d?.i023ActiveStripCount ?? 0;
    final v024Count = d?.v024ActiveStripCount ?? 0;
    if (activeStrips == 0) {
      return (
        label: _strings.dockStatusUncollected,
        colorHex: _palette.textSecondary,
      );
    }
    if (activeStrips >= AudioDiagnosticsDock.supportedStripCount) {
      return (
        label: _strings.dockStatusAllSixCollected,
        colorHex: _palette.statusInfo,
      );
    }
    if (i023Count > 0 && v024Count > 0) {
      return (
        label: _strings.dockStatusCombined,
        colorHex: _palette.statusWarn,
      );
    }
    if (i023Count > 0) {
      return (
        label: _strings.dockStatusI023Only,
        colorHex: _palette.statusWarn,
      );
    }
    return (
      label: _strings.dockStatusV024Only,
      colorHex: _palette.statusInfo,
    );
  }

  Widget _buildFilterChip({
    required Key chipKey,
    required String label,
    required _AudioDiagnosticsPartitionFilter value,
  }) {
    final selected = _partitionFilter == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: OutlinedButton(
          key: chipKey,
          onPressed: () => _handleSelectFilter(value),
          style: _actionButtonStyle(highlighted: selected),
          child: Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _palette = EditingBayPalette.of(context);
    _strings = AudioDiagnosticsDockStrings.of(context);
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
    final i023Count = d?.i023ActiveStripCount ?? 0;
    final v024Count = d?.v024ActiveStripCount ?? 0;
    final sampleCount = d?.underrunSamples?.length ?? 0;
    final runCount = d?.soakRuns?.length ?? 0;
    final badge = _resolveStatusBadge(d);

    final showI023 =
        _partitionFilter == _AudioDiagnosticsPartitionFilter.all ||
            _partitionFilter == _AudioDiagnosticsPartitionFilter.i023;
    final showV024 =
        _partitionFilter == _AudioDiagnosticsPartitionFilter.all ||
            _partitionFilter == _AudioDiagnosticsPartitionFilter.v024;
    final visiblePartitionCount =
        (showI023 ? i023Count : 0) + (showV024 ? v024Count : 0);

    return Container(
      key: AudioDiagnosticsDock.dockKey,
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: Color(_palette.canvas),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(_palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: Semantics(
              button: true,
              expanded: _expanded,
              child: InkWell(
                key: AudioDiagnosticsDock.toggleHeaderKey,
                onTap: _handleToggleExpanded,
                borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.graphic_eq_outlined,
                            size: 18,
                            color: Color(_palette.textPrimary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    _strings.dockTitle,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Color(_palette.textPrimary),
                                    ),
                                  ),
                                  Semantics(
                                    liveRegion: true,
                                    child: Container(
                                      key: AudioDiagnosticsDock.statusBadgeKey,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Color(
                                          _palette.surfaceRaised,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          EditingBayTokens.cardRadius,
                                        ),
                                        border: Border.all(
                                          color: Color(badge.colorHex),
                                        ),
                                      ),
                                      child: Text(
                                        badge.label,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: Color(badge.colorHex),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _strings.dockHonestySubtitle,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(_palette.textSecondary),
                                ),
                              ),
                              if (hasAny) ...[
                                const SizedBox(height: 2),
                                Text(
                                  key: AudioDiagnosticsDock.liveSummaryKey,
                                  _strings.dockLiveSummary(activeStrips, AudioDiagnosticsDock.supportedStripCount, sampleCount, runCount),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Color(_palette.textPrimary),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(
                          _expanded ? Icons.expand_less : Icons.expand_more,
                          color: Color(_palette.textSecondary),
                        ),
                      ],
                    ),
                  ),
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
                  if (hasAny) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _buildFilterChip(
                          chipKey: AudioDiagnosticsDock.filterAllKey,
                          label:
                              _strings.dockFilterAllLabel(activeStrips, AudioDiagnosticsDock.supportedStripCount),
                          value: _AudioDiagnosticsPartitionFilter.all,
                        ),
                        _buildFilterChip(
                          chipKey: AudioDiagnosticsDock.filterI023Key,
                          label: 'I-023 ($i023Count/4)',
                          value: _AudioDiagnosticsPartitionFilter.i023,
                        ),
                        _buildFilterChip(
                          chipKey: AudioDiagnosticsDock.filterV024Key,
                          label: 'V-024 ($v024Count/2)',
                          value: _AudioDiagnosticsPartitionFilter.v024,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          selected: _jsonExpanded,
                          child: OutlinedButton.icon(
                            key: AudioDiagnosticsDock.toggleEvidenceJsonKey,
                            onPressed: _handleToggleJsonPreview,
                            style: _actionButtonStyle(
                              highlighted: _jsonExpanded,
                            ),
                            icon: Icon(
                              _jsonExpanded
                                  ? Icons.data_object
                                  : Icons.code_outlined,
                              size: 16,
                            ),
                            label: Text(
                              _jsonExpanded ? _strings.dockCollapseJson : _strings.dockViewJson,
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                      MergeSemantics(
                        child: Semantics(
                          button: true,
                          child: OutlinedButton.icon(
                            key: AudioDiagnosticsDock.copyEvidenceJsonKey,
                            onPressed: () => _copyEvidenceJson(d),
                            style: _actionButtonStyle(),
                            icon: Icon(Icons.copy_outlined, size: 16),
                            label: Text(
                              _strings.dockCopyJson,
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      ),
                      if (widget.onResetLiveCapture != null)
                        MergeSemantics(
                          child: Semantics(
                            button: true,
                            child: OutlinedButton.icon(
                              key: AudioDiagnosticsDock.resetLiveCaptureKey,
                              onPressed: _handleResetLiveCapture,
                              style: _actionButtonStyle(),
                              icon: Icon(Icons.refresh_outlined, size: 16),
                              label: Text(
                                _strings.dockResetLive,
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_copiedNoticeVisible) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          key: AudioDiagnosticsDock.copiedNoticeKey,
                          _strings.dockCopiedJsonNotice,
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(_palette.accent),
                          ),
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
                        color: Color(_palette.surface),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: Color(_palette.hairline),
                        ),
                      ),
                      child: SelectableText(
                        AudioDiagnosticsDock.buildDeterministicEvidenceJson(d),
                        style: TextStyle(
                          fontSize: 11,
                          fontFamily: 'monospace',
                          color: Color(_palette.textPrimary),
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
                        color: Color(_palette.surface),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: Color(_palette.hairline),
                        ),
                      ),
                      child: Text(
                        _strings.dockEmptyAll,
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(_palette.textSecondary),
                        ),
                      ),
                    )
                  else if (visiblePartitionCount == 0)
                    Container(
                      key: AudioDiagnosticsDock.filterEmptyKey,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Color(_palette.surfaceRaised),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(
                          color: Color(_palette.hairline),
                        ),
                      ),
                      child: Text(
                        _strings.dockEmptyFilter,
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(_palette.textSecondary),
                        ),
                      ),
                    )
                  else ...[
                    if (showI023 &&
                        d.underrunSamples != null &&
                        d.underrunSamples!.isNotEmpty) ...[
                      AudioI023UnderrunPhaseStrip(
                        samples: d.underrunSamples!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (showI023 &&
                        d.soakRuns != null &&
                        d.soakRuns!.isNotEmpty) ...[
                      AudioI023MultiRunSoakStrip(runs: d.soakRuns!),
                      const SizedBox(height: 8),
                    ],
                    if (showI023 &&
                        d.trendBaseline != null &&
                        d.trendCandidate != null) ...[
                      AudioI023SoakTrendStrip(
                        baseline: d.trendBaseline!,
                        candidate: d.trendCandidate!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (showI023 && d.closureSoakReport != null) ...[
                      AudioI023ClosureEvidenceGateStrip(
                        soakReport: d.closureSoakReport!,
                        trendReport: d.closureTrendReport,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (showV024 && d.v024ParityReport != null) ...[
                      AudioV024ParityDiagnosticsStrip(
                        initialReport: d.v024ParityReport,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (showV024 &&
                        d.v024QualificationRecords != null &&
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
