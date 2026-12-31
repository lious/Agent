/// Pure-Flutter read-only I-023 PulseAudio underrun lifecycle-phase diagnostic
/// strip.
///
/// Directly imports the pure-Dart [I023PulseUnderrunPhaseClassifier] without
/// pulling in native runtime barrels, keeps a non-dismissible honesty banner
/// pinned at the top, provides zero write toggles or switches, and fails closed
/// on forged telemetry samples.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_final_3panels_i18n.dart';
import 'package:studio_editor_ui/audio_i023_strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
// Intentional direct pure-Dart subpath import to keep Web-safety without pulling native runtime barrels.
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

enum _PhaseFilter {
  all,
  issues,
  clean,
}

class AudioI023UnderrunPhaseStrip extends StatefulWidget {
  const AudioI023UnderrunPhaseStrip({
    super.key,
    required this.samples,
    this.maxRecoveryWindowMs = 250,
    this.onSummaryCopied,
  });

  final List<I023PulsePhaseSample> samples;
  final int maxRecoveryWindowMs;
  final VoidCallback? onSummaryCopied;

  static const Key stripKey = Key('audio_i023_underrun_phase_strip');
  static const Key honestyBannerKey =
      ValueKey<String>('i023_phase_honesty_banner');
  static const Key reevaluateButtonKey =
      ValueKey<String>('i023_phase_reevaluate_button');
  static const Key errorCardKey =
      ValueKey<String>('i023_phase_rejection_banner');
  static const Key copySummaryButtonKey = Key('a21-i023-phase-copy-summary');
  static const Key copiedBadgeKey = Key('a21-i023-phase-copied-badge');
  static const Key statusBadgeKey = Key('a21-i023-phase-status-badge');
  static const Key filterAllKey = Key('a21-i023-phase-filter-all');
  static const Key filterIssuesKey = Key('a21-i023-phase-filter-issues');
  static const Key filterCleanKey = Key('a21-i023-phase-filter-clean');
  static const Key filterEmptyKey = Key('a21-i023-phase-filter-empty');

  /// Permanent non-negotiable honesty invariants locked on every summary.
  static const List<String> permanentHonestyLocks = <String>[
    'clockSource=pulse-service-noninterpolated',
    'physicalPresentationVerified=false',
    'i023Closed=false',
    'verifiedOnLinuxNullSinkOnly=true',
    'singleRunPassIsSufficient=false',
  ];

  /// Pure deterministic zero-timestamp plain-text phase diagnostic summary.
  static String buildDeterministicPhaseSummary(
    I023PulseUnderrunPhaseReport report,
  ) {
    final StringBuffer buffer = StringBuffer()
      ..writeln('I-023 PulseAudio Underrun Phase Diagnostic Summary')
      ..writeln('passed=${report.passed}')
      ..writeln('totalSamples=${report.totalSamples}')
      ..writeln('totalNewUnderruns=${report.totalNewUnderruns}')
      ..writeln('maxRecoveryWindowMs=${report.maxRecoveryWindowMs}')
      ..writeln('unrecoveredStallDetected=${report.unrecoveredStallDetected}');
    for (final phase in I023PulseLifecyclePhase.values) {
      final I023PulsePhaseBucket bucket = report.bucketFor(phase);
      buffer.writeln(
        'phase.${phase.name}: '
        'samples=${bucket.sampleCount}, '
        'underrunEvents=${bucket.underrunEvents}, '
        'unrecoveredStalls=${bucket.unrecoveredStalls}, '
        'maxRecoveryMs=${bucket.maxRecoveryMs}',
      );
    }
    buffer.writeln('pumpPolicy=pulse-event-poll-max2000us');
    for (final lock in permanentHonestyLocks) {
      buffer.writeln(lock);
    }
    return buffer.toString().trimRight();
  }

  @override
  State<AudioI023UnderrunPhaseStrip> createState() =>
      _AudioI023UnderrunPhaseStripState();
}

class _AudioI023UnderrunPhaseStripState
    extends State<AudioI023UnderrunPhaseStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  AudioI023StripsStrings get _strings => AudioI023StripsStrings.of(context);
  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _borderColor => Color(_palette.hairline);
  Color get _accentColor => Color(_palette.accent);
  Color get _onAccentColor => Color(_palette.onAccent);
  Color get _accentReady => Color(_palette.statusOk);
  Color get _accentWarn => Color(_palette.statusWarn);
  Color get _accentBlocked => Color(_palette.statusError);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textMuted => Color(_palette.textSecondary);

  I023PulseUnderrunPhaseReport? _report;
  String? _rejectionKind;
  String? _rejectionMessage;
  _PhaseFilter _filter = _PhaseFilter.all;
  bool _copied = false;

  @override
  void initState() {
    super.initState();
    _evaluateSamples();
  }

  @override
  void didUpdateWidget(covariant AudioI023UnderrunPhaseStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.samples != widget.samples ||
        oldWidget.maxRecoveryWindowMs != widget.maxRecoveryWindowMs) {
      _evaluateSamples();
    }
  }

  void _evaluateSamples() {
    try {
      final report = I023PulseUnderrunPhaseClassifier.evaluate(
        widget.samples,
        maxRecoveryWindowMs: widget.maxRecoveryWindowMs,
      );
      setState(() {
        _report = report;
        _rejectionKind = null;
    _rejectionMessage = null;
        _copied = false;
      });
    } on ArgumentError catch (e) {
      setState(() {
        _report = null;
        _rejectionKind = 'validation';
      _rejectionMessage = '${e.message ?? e.toString()}';
        _copied = false;
      });
    } on StateError catch (e) {
      setState(() {
        _report = null;
        _rejectionKind = 'state';
      _rejectionMessage = e.message;
        _copied = false;
      });
    }
  }

  void _selectFilter(_PhaseFilter next) {
    setState(() {
      _filter = next;
      _copied = false;
    });
  }

  Future<void> _copySummary() async {
    final report = _report;
    if (report == null) {
      return;
    }
    final summary =
        AudioI023UnderrunPhaseStrip.buildDeterministicPhaseSummary(report);
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) {
      return;
    }
    setState(() {
      _copied = true;
    });
    widget.onSummaryCopied?.call();
  }

  bool _bucketHasIssue(I023PulsePhaseBucket bucket) {
    return bucket.unrecoveredStalls > 0 || bucket.underrunEvents > 0;
  }

  String _phaseLabel(I023PulseLifecyclePhase phase) =>
      _strings.phaseLabel(phase);

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final rejection = _rejectionMessage == null
        ? null
        : _rejectionKind == 'state'
            ? AudioFinal3PanelsI18n.of(context)
                .i023SampleStateRejected(_rejectionMessage!)
            : AudioFinal3PanelsI18n.of(context)
                .i023SampleValidationRejected(_rejectionMessage!);

    final List<I023PulsePhaseBucket> allBuckets = report == null
        ? const <I023PulsePhaseBucket>[]
        : <I023PulsePhaseBucket>[
            for (final phase in I023PulseLifecyclePhase.values)
              report.bucketFor(phase),
          ];
    final int issueCount =
        allBuckets.where(_bucketHasIssue).length;
    final int cleanCount = allBuckets.length - issueCount;

    final List<I023PulsePhaseBucket> visibleBuckets = switch (_filter) {
      _PhaseFilter.all => allBuckets,
      _PhaseFilter.issues => allBuckets.where(_bucketHasIssue).toList(),
      _PhaseFilter.clean =>
        allBuckets.where((b) => !_bucketHasIssue(b)).toList(),
    };

    return Material(
      color: _bgSurface,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: Container(
        key: AudioI023UnderrunPhaseStrip.stripKey,
        decoration: BoxDecoration(
          color: _bgSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _borderColor),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  _strings.phaseTitle,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Directionality(
                  key: const Key('a49_i023_phase_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Text(
                    'pa_mainloop_prepare/poll/dispatch',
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
                key: AudioI023UnderrunPhaseStrip.honestyBannerKey,
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _bgCard,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _accentWarn.withValues(alpha: 0.7)),
                ),
                child: Directionality(
                  key: const Key('a44-phase-technical-ltr'),
                  textDirection: TextDirection.ltr,
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: <Widget>[
                      Text(
                        'clockSource: pulse-service-noninterpolated',
                        style: TextStyle(color: _textPrimary, fontSize: 12),
                      ),
                      Text(
                        'physicalPresentationVerified: false',
                        style: TextStyle(color: _accentWarn, fontSize: 12),
                      ),
                      Text(
                        'i023Closed: false',
                        style: TextStyle(color: _accentWarn, fontSize: 12),
                      ),
                      Text(
                        'verifiedOnLinuxNullSinkOnly: true',
                        style: TextStyle(color: _textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                MergeSemantics(
                  child: Semantics(
                    button: true,
                    enabled: true,
                    child: SizedBox(
                      key: AudioI023UnderrunPhaseStrip.reevaluateButtonKey,
                      height: EditingBayTokens.minTouch,
                      child: ElevatedButton(
                        onPressed: _evaluateSamples,
                        style: ElevatedButton.styleFrom(
                          minimumSize:
                              const Size(152, EditingBayTokens.minTouch),
                          backgroundColor: _accentColor,
                          foregroundColor: _onAccentColor,
                        ),
                        child: Text(_strings.phaseReevaluateBtn),
                      ),
                    ),
                  ),
                ),
                if (report != null)
                  MergeSemantics(
                    child: Semantics(
                      button: true,
                      enabled: true,
                      child: SizedBox(
                        key: AudioI023UnderrunPhaseStrip.copySummaryButtonKey,
                        height: EditingBayTokens.minTouch,
                        child: OutlinedButton(
                          onPressed: _copySummary,
                          style: OutlinedButton.styleFrom(
                            minimumSize:
                                const Size(128, EditingBayTokens.minTouch),
                            foregroundColor: _textPrimary,
                            side: BorderSide(color: _borderColor),
                          ),
                          child: Text(_strings.phaseCopyBtn),
                        ),
                      ),
                    ),
                  ),
                if (report != null && _copied)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: AudioI023UnderrunPhaseStrip.copiedBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _accentReady.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: _accentReady),
                      ),
                      child: Text(
                        _strings.phaseCopiedNotice,
                        style: TextStyle(
                          color: _accentReady,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (report != null)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: AudioI023UnderrunPhaseStrip.statusBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: (report.passed ? _accentReady : _accentBlocked)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: report.passed ? _accentReady : _accentBlocked,
                        ),
                      ),
                      child: Text(
                        report.passed
                            ? _strings.phaseStatusBadge(true, report.totalSamples, report.totalNewUnderruns)
                            : _strings.phaseStatusBadge(false, report.totalSamples, report.totalNewUnderruns),
                        style: TextStyle(
                          color: report.passed ? _accentReady : _accentBlocked,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (rejection != null) ...<Widget>[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Container(
                  key: AudioI023UnderrunPhaseStrip.errorCardKey,
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _bgCard,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _accentBlocked),
                  ),
                  child: Text(
                    rejection,
                    style: TextStyle(color: _accentBlocked, fontSize: 12),
                  ),
                ),
              ),
            ],
            if (report != null) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _buildFilterChip(
                    chipKey: AudioI023UnderrunPhaseStrip.filterAllKey,
                    label: _strings.phaseFilterAll(allBuckets.length),
                    target: _PhaseFilter.all,
                  ),
                  _buildFilterChip(
                    chipKey: AudioI023UnderrunPhaseStrip.filterIssuesKey,
                    label: _strings.phaseFilterIssues(issueCount),
                    target: _PhaseFilter.issues,
                  ),
                  _buildFilterChip(
                    chipKey: AudioI023UnderrunPhaseStrip.filterCleanKey,
                    label: _strings.phaseFilterClean(cleanCount),
                    target: _PhaseFilter.clean,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (visibleBuckets.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    key: AudioI023UnderrunPhaseStrip.filterEmptyKey,
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _bgCard,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _borderColor),
                    ),
                    child: Text(
                      _strings.phaseFilterEmpty,
                      style: TextStyle(color: _textMuted, fontSize: 12),
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    for (final bucket in visibleBuckets)
                      _buildBucketCard(bucket),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required Key chipKey,
    required String label,
    required _PhaseFilter target,
  }) {
    final bool selected = _filter == target;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        selected: selected,
        child: InkWell(
          key: chipKey,
          onTap: () => _selectFilter(target),
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EditingBayTokens.minTouch,
              minHeight: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _accentColor : _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? _accentColor : _borderColor,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _onAccentColor : _textPrimary,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBucketCard(I023PulsePhaseBucket bucket) {
    final hasIssue = _bucketHasIssue(bucket);
    final accent = bucket.unrecoveredStalls > 0
        ? _accentBlocked
        : (hasIssue ? _accentWarn : _accentReady);

    return Container(
      key: ValueKey<String>('i023_phase_bucket_${bucket.phase.name}'),
      width: 176,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            _phaseLabel(bucket.phase),
            style: TextStyle(
              color: _textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _strings.phaseSampleCount(bucket.sampleCount),
            style: TextStyle(color: _textMuted, fontSize: 12),
          ),
          Text(
            'Underrun：${bucket.underrunEvents}',
            style: TextStyle(color: accent, fontSize: 12),
          ),
          Text(
            _strings.phaseMaxRecovery(bucket.maxRecoveryMs),
            style: TextStyle(color: _textMuted, fontSize: 12),
          ),
          Text(
            _strings.phaseUnrecoveredStalls(bucket.unrecoveredStalls),
            style: TextStyle(
              color: bucket.unrecoveredStalls > 0
                  ? _accentBlocked
                  : _textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
