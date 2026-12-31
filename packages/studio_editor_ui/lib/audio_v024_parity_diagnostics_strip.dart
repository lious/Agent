/// Pure-Flutter read-only inline diagnostics strip for V-024 / I-060 Slice 3
/// automation + I-009 manual gain parity.
///
/// Directly wires [dsp.V024AutomationManualGainParityHarness] without touching
/// platform I/O or FFI, without opening modal dialogs, and without exposing
/// any Limiter official gate switch, `syncLock` toggle, or audio-path mutation.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_final_3panels_i18n.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_envelope_v024_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

enum _V024ParityFilter { all, failed, passed }

class AudioV024ParityDiagnosticsStrip extends StatefulWidget {
  const AudioV024ParityDiagnosticsStrip({
    super.key,
    this.initialReport,
    this.sampleRate = 48000,
    this.durationSeconds = 1.5,
    this.runDiagnostics,
    this.onSummaryCopied,
  });

  static const Key stripKey = Key('audio-v024-parity-diagnostics-strip');
  static const Key honestyBannerKey = Key('v024-parity-honesty-banner');
  static const Key runButtonKey = Key('v024-parity-run-button');
  static const Key copySummaryButtonKey = Key('a22-v024-parity-copy-summary');
  static const Key copiedBadgeKey = Key('a22-v024-parity-copied-badge');
  static const Key statusBadgeKey = Key('a22-v024-parity-status-badge');
  static const Key errorBannerKey = Key('a22-v024-parity-error-banner');
  static const Key filterAllKey = Key('a22-v024-parity-filter-all');
  static const Key filterFailedKey = Key('a22-v024-parity-filter-failed');
  static const Key filterPassedKey = Key('a22-v024-parity-filter-passed');
  static const Key filterEmptyKey = Key('a22-v024-parity-filter-empty');

  /// Fixed read-only honesty invariants locked into both the UI banner and the
  /// deterministic clipboard summary. Local Linux CPU parity evidence never
  /// enables the default-export limiter, flips the official V-024 gate, or
  /// closes I-023.
  static const List<String> permanentHonestyLocks = <String>[
    'defaultExportUsesLimiter=false',
    'v024OfficialGateFlipped=false',
    'verifiedOnLinuxCpuOnly=true',
    'canFlipOfficialExportGate=false',
    'i023Closed=false',
  ];

  /// Pure deterministic, zero-timestamp plain-text summary suitable for
  /// read-only clipboard export.
  static String buildDeterministicParitySummary(
    dsp.V024AutomationManualGainParityReport report,
  ) {
    final int passedCount =
        report.scenarios.where((s) => s.passed).length;
    final int failedCount = report.scenarios.length - passedCount;
    final StringBuffer buffer = StringBuffer()
      ..writeln('Audio V-024 Parity Diagnostics Summary (Read-Only)')
      ..writeln(
        'sampleRate=${report.sampleRate} '
        'durationSeconds=${report.durationSeconds.toStringAsFixed(2)} '
        'allPassed=${report.allPassed} '
        'i009ManualGainPreserved=${report.i009ManualGainPreserved}',
      )
      ..writeln(
        'scenariosTotal=${report.scenarios.length} '
        'scenariosPassed=$passedCount '
        'scenariosFailed=$failedCount',
      )
      ..writeln('honestyLocks=${permanentHonestyLocks.join(', ')}');

    for (final s in report.scenarios) {
      buffer.writeln(
        'scenario=${s.scenarioId} '
        'passed=${s.passed} '
        'ceilingDb=${s.ceilingDb.toStringAsFixed(2)} '
        'truePeakDbtp=${s.measuredTruePeakDbtp.toStringAsFixed(2)} '
        'preview512MaxDiff=${s.preview512VsExportMaxDiff.toStringAsExponential(2)} '
        'preview1024MaxDiff=${s.preview1024VsExportMaxDiff.toStringAsExponential(2)} '
        'defaultBypassMaxDiff=${s.defaultExportBypassMaxDiff.toStringAsExponential(2)} '
        'manualGainPreserved=${s.manualGainPreserved}',
      );
    }

    return buffer.toString().trimRight();
  }

  final dsp.V024AutomationManualGainParityReport? initialReport;
  final int sampleRate;
  final double durationSeconds;
  final dsp.V024AutomationManualGainParityReport Function()? runDiagnostics;
  final VoidCallback? onSummaryCopied;

  @override
  State<AudioV024ParityDiagnosticsStrip> createState() =>
      _AudioV024ParityDiagnosticsStripState();
}

class _AudioV024ParityDiagnosticsStripState
    extends State<AudioV024ParityDiagnosticsStrip> {
  EditingBayPalette _palette = EditingBayPalette.resolve(skinMode: EditingBaySkinMode.darkPro, accentPreset: EditingBayAccentPreset.iceBlue);
  AudioEnvelopeV024Strings _strings = AudioEnvelopeV024Strings.forLocale(StudioUiLocale.zhHans);

  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _bgRaised => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _accent => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _accentPass => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentFail => Color(_palette.statusError);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textMuted => Color(_palette.textSecondary);

  dsp.V024AutomationManualGainParityReport? _report;
  String? _error;
  _V024ParityFilter _filter = _V024ParityFilter.all;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _report = widget.initialReport;
  }

  @override
  void didUpdateWidget(covariant AudioV024ParityDiagnosticsStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialReport != widget.initialReport) {
      if (widget.initialReport != null) {
        _report = widget.initialReport;
      }
      _copiedSummary = false;
    }
  }

  void _runHarness() {
    try {
      final report = widget.runDiagnostics != null
          ? widget.runDiagnostics!()
          : dsp.V024AutomationManualGainParityHarness.run(
              sampleRate: widget.sampleRate,
              durationSeconds: widget.durationSeconds,
            );
      setState(() {
        _report = report;
        _error = null;
        _copiedSummary = false;
      });
    } catch (e) {
      setState(() {
        _error = '$e';
        _copiedSummary = false;
      });
    }
  }

  void _selectFilter(_V024ParityFilter next) {
    if (_filter == next && !_copiedSummary) {
      return;
    }
    setState(() {
      _filter = next;
      _copiedSummary = false;
    });
  }

  Future<void> _copySummary(
    dsp.V024AutomationManualGainParityReport report,
  ) async {
    final String summary =
        AudioV024ParityDiagnosticsStrip.buildDeterministicParitySummary(report);
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
    widget.onSummaryCopied?.call();
  }

  Widget _buildHonestyChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: _accentWarn.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: _accentWarn.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: _accentWarn,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _V024ParityFilter value,
  }) {
    final bool selected = _filter == value;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        label: label,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(8),
          onTap: () => _selectFilter(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _accent.withValues(alpha: 0.18) : _bgRaised,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? _accent : _borderColor,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _accent : _textPrimary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScenarioCard(dsp.V024AutomationParityScenarioResult s) {
    final badgeColor = s.passed ? _accentPass : _accentFail;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: s.passed ? _borderColor : _accentFail.withValues(alpha: 0.8),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                s.scenarioId,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  s.passed ? _strings.v024Passed : _strings.v024Failed,
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                '${_strings.v024Ceiling} ${s.ceilingDb.toStringAsFixed(2)} dB · ${_strings.v024MeasuredTruePeak} ${s.measuredTruePeakDbtp.toStringAsFixed(2)} dBTP',
                style: TextStyle(color: _textMuted, fontSize: 11),
              ),
              Text(
                '${_strings.v024Preview512Diff} ${s.preview512VsExportMaxDiff.toStringAsExponential(2)}',
                style: TextStyle(color: _textPrimary, fontSize: 11),
              ),
              Text(
                '${_strings.v024Preview1024Diff} ${s.preview1024VsExportMaxDiff.toStringAsExponential(2)}',
                style: TextStyle(color: _textPrimary, fontSize: 11),
              ),
              Text(
                '${_strings.v024DefaultBypassDiff} ${s.defaultExportBypassMaxDiff.toStringAsExponential(2)}',
                style: TextStyle(color: _textPrimary, fontSize: 11),
              ),
              Text(
                '${_strings.v024ManualGainPreserved}${s.manualGainPreserved ? _strings.yesWord : _strings.noWord}',
                style: TextStyle(
                  color: s.manualGainPreserved ? _accentPass : _accentFail,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _palette = EditingBayPalette.of(context);
    _strings = AudioEnvelopeV024Strings.of(context);
    final report = _report;
    final defaultExportUsesLimiter = report?.defaultExportUsesLimiter ?? false;
    final v024OfficialGateFlipped = report?.v024OfficialGateFlipped ?? false;
    final verifiedOnLinuxCpuOnly = report?.verifiedOnLinuxCpuOnly ?? true;
    final bool canCopySummary = report != null && _error == null;

    final int totalCount = report?.scenarios.length ?? 0;
    final int passedCount =
        report?.scenarios.where((s) => s.passed).length ?? 0;
    final int failedCount = totalCount - passedCount;

    final List<dsp.V024AutomationParityScenarioResult> visibleScenarios =
        report == null
            ? const <dsp.V024AutomationParityScenarioResult>[]
            : report.scenarios.where((s) {
                switch (_filter) {
                  case _V024ParityFilter.all:
                    return true;
                  case _V024ParityFilter.failed:
                    return !s.passed;
                  case _V024ParityFilter.passed:
                    return s.passed;
                }
              }).toList(growable: false);

    return Material(
      color: _bgSurface,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Container(
        key: AudioV024ParityDiagnosticsStrip.stripKey,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _bgSurface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _strings.v024Title,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Directionality(
                  key: const Key('a49_v024_parity_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    'V-024 · defaultExportUsesLimiter=false',
                    style: TextStyle(
                      color: _textMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Container(
                key: AudioV024ParityDiagnosticsStrip.honestyBannerKey,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _bgCard,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _accentWarn.withValues(alpha: 0.6)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _strings.v024HonestyBannerTitle,
                      style: TextStyle(
                        color: _accentWarn,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Directionality(
                      key: const Key('a42-v024-technical-ltr'),
                      textDirection: TextDirection.ltr,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildHonestyChip(
                            'defaultExportUsesLimiter: $defaultExportUsesLimiter',
                          ),
                          _buildHonestyChip(
                            'v024OfficialGateFlipped: $v024OfficialGateFlipped',
                          ),
                          _buildHonestyChip(
                            'verifiedOnLinuxCpuOnly: $verifiedOnLinuxCpuOnly',
                          ),
                          _buildHonestyChip(_strings.v024I023StillOpen),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      child: FilledButton(
                        key: AudioV024ParityDiagnosticsStrip.runButtonKey,
                        onPressed: _runHarness,
                        style: FilledButton.styleFrom(
                          backgroundColor: _accent,
                          foregroundColor: _onAccent,
                          minimumSize: const Size(
                            EditingBayTokens.minTouch,
                            EditingBayTokens.minTouch,
                          ),
                        ),
                        child: Text(_strings.v024RunButton),
                      ),
                    ),
                  ),
                ),
                if (canCopySummary)
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: EditingBayTokens.minTouch,
                          minHeight: EditingBayTokens.minTouch,
                        ),
                        child: OutlinedButton(
                          key: AudioV024ParityDiagnosticsStrip
                              .copySummaryButtonKey,
                          onPressed: () => _copySummary(report),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _textPrimary,
                            side: BorderSide(color: _borderColor),
                            minimumSize: const Size(
                              EditingBayTokens.minTouch,
                              EditingBayTokens.minTouch,
                            ),
                          ),
                          child: Text(_strings.v024CopySummaryButton),
                        ),
                      ),
                    ),
                  ),
                if (canCopySummary && _copiedSummary)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: AudioV024ParityDiagnosticsStrip.copiedBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _accentPass.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: _accentPass.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        _strings.v024CopiedBadge,
                        style: TextStyle(
                          color: _accentPass,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: AudioV024ParityDiagnosticsStrip.errorBannerKey,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _bgCard,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _accentFail),
                  ),
                  child: Text(
                    AudioFinal3PanelsI18n.of(context).v024LocalDiagnosticsFailed(_error!),
                    style: TextStyle(color: _accentFail, fontSize: 12),
                  ),
                ),
              ),
            ],
            if (report != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: AudioV024ParityDiagnosticsStrip.statusBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (report.allPassed ? _accentPass : _accentFail)
                            .withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        report.allPassed ? _strings.v024AllPassed : _strings.v024HasFailed,
                        style: TextStyle(
                          color: report.allPassed ? _accentPass : _accentFail,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    _strings.v024ReportMeta(report.sampleRate, report.durationSeconds, report.scenarios.length),
                    style: TextStyle(color: _textMuted, fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _buildFilterChip(
                    key: AudioV024ParityDiagnosticsStrip.filterAllKey,
                    label: _strings.filterAllLabel(totalCount),
                    value: _V024ParityFilter.all,
                  ),
                  _buildFilterChip(
                    key: AudioV024ParityDiagnosticsStrip.filterFailedKey,
                    label: _strings.filterFailedLabel(failedCount),
                    value: _V024ParityFilter.failed,
                  ),
                  _buildFilterChip(
                    key: AudioV024ParityDiagnosticsStrip.filterPassedKey,
                    label: _strings.filterPassedLabel(passedCount),
                    value: _V024ParityFilter.passed,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (visibleScenarios.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: AudioV024ParityDiagnosticsStrip.filterEmptyKey,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _bgCard,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Text(
                      _strings.v024FilterEmpty,
                      style: TextStyle(color: _textMuted, fontSize: 12),
                    ),
                  ),
                )
              else
                Column(
                  key: const Key('v024-parity-scenario-list'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final scenario in visibleScenarios)
                      _buildScenarioCard(scenario),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
