/// P0 UI Batch 22 + Slice X28: XD10 same-session cross-device compute audit
/// handoff envelope & monotonic-safety comparator inline workbench strip.
///
/// Pure Flutter/Dart UI shell wired directly to
/// `packages/studio_peer_ui/lib/compute_session_audit_handoff_comparator.dart`.
/// Strictly Web-safe, inline-only (zero popups), fail-closed on invalid or
/// tampered envelopes/bundles, with all interactive targets >= 48x48dp,
/// CapCut dark-workbench EditingBayTokens hierarchy, liveRegion status badge,
/// deterministic zero-clock summary copy, and non-dismissible honesty locks.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_final_4strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_session_audit_handoff_comparator.dart';

enum _HandoffChangeFilter { all, progressed, regressed, drift, addedRemoved }

final class _ChangeRowItem {
  const _ChangeRowItem({
    required this.workloadId,
    required this.category,
    required this.categoryLabel,
    required this.color,
  });

  final String workloadId;
  final _HandoffChangeFilter category;
  final String categoryLabel;
  final Color color;
}

final class _ResolvedComparisonState {
  const _ResolvedComparisonState.ok(this.comparison) : errorMessage = null;
  const _ResolvedComparisonState.error(this.errorMessage) : comparison = null;

  final ComputeSessionAuditHandoffComparison? comparison;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

/// Inline dark-workbench strip for comparing a baseline and candidate XD10
/// same-session compute audit bundle or verified JSON envelope pair.
class CrossDeviceAuditHandoffComparatorStrip extends StatefulWidget {
  /// Compares two [ComputeSessionAuditBundle] instances directly via
  /// [ComputeSessionAuditHandoffComparator.compare]. Fails closed into an
  /// inline error card on verification failure or session mismatch.
  const CrossDeviceAuditHandoffComparatorStrip({
    super.key,
    required ComputeSessionAuditBundle this.baseline,
    required ComputeSessionAuditBundle this.candidate,
    this.onComparisonReady,
    this.onSelectWorkload,
  }) : baselineEnvelopeJson = null,
       candidateEnvelopeJson = null,
       expectedBaselineEnvelopeSha256 = null,
       expectedCandidateEnvelopeSha256 = null;

  /// Decodes and verifies a baseline and candidate UTF-8 JSON audit envelope
  /// pair via [ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope]
  /// before passing `decoded.bundle` into `compare`. Fails closed on any
  /// malformed JSON, schema/digest mismatch, forged honesty lock, or cross-session
  /// bundle pair.
  const CrossDeviceAuditHandoffComparatorStrip.fromEnvelopeJsonPair({
    super.key,
    required String this.baselineEnvelopeJson,
    required String this.candidateEnvelopeJson,
    this.expectedBaselineEnvelopeSha256,
    this.expectedCandidateEnvelopeSha256,
    this.onComparisonReady,
    this.onSelectWorkload,
  }) : baseline = null,
       candidate = null;

  static const Key statusBadgeKey = Key('xd10_handoff_comparator_status_badge');
  static const Key filterEmptyKey = Key('xd10_handoff_comparator_filter_empty');
  static const Key copySummaryKey = Key('xd10_handoff_comparator_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_handoff_comparator_copied_badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'verifiedOnCloudLinuxOnly=true',
    'sixPlatformVerified=false',
    'physicalDeviceVerified=false',
    'previewExportConsistent=false',
  ];

  /// Pure static, zero-clock deterministic comparison summary for clipboard copy.
  static String buildDeterministicComparisonSummary(
    ComputeSessionAuditHandoffComparison c,
  ) {
    final addedRemovedCount =
        c.addedWorkloadIds.length + c.removedWorkloadIds.length;
    final lines = <String>[
      'XD10 Same-Session Audit Handoff Comparison',
      'sessionId=${c.sessionId}',
      'monotonicSafe=${c.isMonotonicSafe} identical=${c.identical}',
      'statusTransition=${c.baselineStatus.name}->${c.candidateStatus.name}',
      'deltaReady=${_signed(c.deltaReadyWorkloadCount)} '
          'deltaBlocked=${_signed(c.deltaBlockedWorkloadCount)} '
          'deltaRemote=${_signed(c.deltaRemoteCompletedChunks)} '
          'deltaLocalFallback=${_signed(c.deltaLocalFallbackCompletedChunks)}',
      'changes progressed=${c.progressedWorkloadIds.length} '
          'regressed=${c.regressedWorkloadIds.length} '
          'drift=${c.manifestDigestDriftWorkloadIds.length} '
          'addedRemoved=$addedRemovedCount',
      'comparisonSha256=${c.comparisonSha256}',
      'baselineBundleSha256=${c.baselineBundleSha256}',
      'candidateBundleSha256=${c.candidateBundleSha256}',
      'honestyLocks=${permanentHonestyLocks.join(", ")}',
    ];
    return lines.join('\n');
  }

  static String _signed(int v) => v > 0 ? '+$v' : '$v';

  final ComputeSessionAuditBundle? baseline;
  final ComputeSessionAuditBundle? candidate;
  final String? baselineEnvelopeJson;
  final String? candidateEnvelopeJson;
  final String? expectedBaselineEnvelopeSha256;
  final String? expectedCandidateEnvelopeSha256;

  final ValueChanged<ComputeSessionAuditHandoffComparison>? onComparisonReady;
  final ValueChanged<String>? onSelectWorkload;

  @override
  State<CrossDeviceAuditHandoffComparatorStrip> createState() =>
      _CrossDeviceAuditHandoffComparatorStripState();
}

class _CrossDeviceAuditHandoffComparatorStripState
    extends State<CrossDeviceAuditHandoffComparatorStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDeviceFinal4StripsStrings get _strings =>
      CrossDeviceFinal4StripsStrings.of(context);
  Color get _bgSurface => Color(_palette.canvas);
  Color get _bgCard => Color(_palette.surface);
  Color get _bgRaised => Color(_palette.surfaceRaised);
  Color get _border => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _green => Color(_palette.statusOk);
  Color get _amber => Color(_palette.statusWarn);
  Color get _red => Color(_palette.statusError);
  Color get _sky => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  static const double _radius = EditingBayTokens.cardRadius;

  late _ResolvedComparisonState _resolved;
  _HandoffChangeFilter _filter = _HandoffChangeFilter.all;
  bool _showDigests = false;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _resolveAndNotify();
  }

  @override
  void didUpdateWidget(
    covariant CrossDeviceAuditHandoffComparatorStrip oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.baseline != widget.baseline ||
        oldWidget.candidate != widget.candidate ||
        oldWidget.baselineEnvelopeJson != widget.baselineEnvelopeJson ||
        oldWidget.candidateEnvelopeJson != widget.candidateEnvelopeJson ||
        oldWidget.expectedBaselineEnvelopeSha256 !=
            widget.expectedBaselineEnvelopeSha256 ||
        oldWidget.expectedCandidateEnvelopeSha256 !=
            widget.expectedCandidateEnvelopeSha256) {
      _copiedSummary = false;
      _resolveAndNotify();
    }
  }

  void _resolveAndNotify() {
    _resolved = _resolve();
    final comparison = _resolved.comparison;
    if (comparison != null && widget.onComparisonReady != null) {
      widget.onComparisonReady!(comparison);
    }
  }

  _ResolvedComparisonState _resolve() {
    try {
      final ComputeSessionAuditBundle baseBundle;
      final ComputeSessionAuditBundle candBundle;

      if (widget.baselineEnvelopeJson != null &&
          widget.candidateEnvelopeJson != null) {
        final decodedBase =
            ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
              widget.baselineEnvelopeJson!,
              expectedEnvelopeSha256: widget.expectedBaselineEnvelopeSha256,
            );
        final decodedCand =
            ComputeSessionAuditHandoffComparator.decodeAndVerifyEnvelope(
              widget.candidateEnvelopeJson!,
              expectedEnvelopeSha256: widget.expectedCandidateEnvelopeSha256,
            );
        baseBundle = decodedBase.bundle;
        candBundle = decodedCand.bundle;
      } else if (widget.baseline != null && widget.candidate != null) {
        baseBundle = widget.baseline!;
        candBundle = widget.candidate!;
      } else {
        throw ArgumentError('baseline and candidate inputs are required');
      }

      final comparison = ComputeSessionAuditHandoffComparator.compare(
        baseline: baseBundle,
        candidate: candBundle,
      );
      return _ResolvedComparisonState.ok(comparison);
    } on ArgumentError catch (e) {
      return _ResolvedComparisonState.error('arg::${e.message ?? e}');
    } on FormatException catch (e) {
      return _ResolvedComparisonState.error('env::${e.message}');
    }
  }

  Future<void> _copySummary(ComputeSessionAuditHandoffComparison c) async {
    final text =
        CrossDeviceAuditHandoffComparatorStrip.buildDeterministicComparisonSummary(
          c,
        );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copiedSummary = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_resolved.hasError) {
      final raw = _resolved.errorMessage!;
      final String msg;
      if (raw.startsWith('arg::')) {
        msg = '${_strings.cmpArgErrorPrefix}${raw.substring(5)}';
      } else if (raw.startsWith('env::')) {
        msg = '${_strings.cmpEnvelopeErrorPrefix}${raw.substring(5)}';
      } else {
        msg = raw;
      }
      return _buildErrorCard(msg);
    }
    final comparison = _resolved.comparison!;
    final allRows = _buildChangeRows(comparison);
    final filteredRows = _filter == _HandoffChangeFilter.all
        ? allRows
        : allRows
              .where((r) => r.category == _filter)
              .toList(growable: false);

    return Container(
      key: const Key('xd10_handoff_comparator_strip'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(comparison),
          const SizedBox(height: 12),
          _buildDeltaKpiRow(comparison),
          const SizedBox(height: 12),
          _buildDigestSection(comparison),
          const SizedBox(height: 12),
          _buildFilterRow(comparison, allRows.length),
          const SizedBox(height: 10),
          if (filteredRows.isEmpty)
            Container(
              key: CrossDeviceAuditHandoffComparatorStrip.filterEmptyKey,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: _bgRaised,
                borderRadius: BorderRadius.circular(_radius),
                border: Border.all(color: _border),
              ),
              child: Text(
                comparison.identical
                    ? _strings.cmpIdenticalEmpty
                    : _strings.cmpFilterEmpty,
                style: TextStyle(color: _textSecondary, fontSize: 13),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < filteredRows.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  _buildChangeRow(filteredRows[i]),
                ],
              ],
            ),
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String label, Color color) {
    return Semantics(
      key: CrossDeviceAuditHandoffComparatorStrip.statusBadgeKey,
      liveRegion: true,
      child: _buildPill(label, color),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      key: const Key('xd10_handoff_comparator_error_card'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: _red.withValues(alpha: 0.7)),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _buildStatusBadge(_strings.cmpStatusBlocked, _red),
              _buildPill(_strings.cmpBlockedPill, _red),
              Text(
                _strings.failClosedTriggered,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgRaised,
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(color: _border),
            ),
            child: Text(
              message,
              style: TextStyle(color: _textPrimary, fontSize: 13),
            ),
          ),
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildHeader(ComputeSessionAuditHandoffComparison c) {
    final safeColor = c.isMonotonicSafe ? _green : _red;
    final safeLabel = c.isMonotonicSafe ? _strings.cmpSafeMonotonic : _strings.cmpSafeRegressed;
    final statusTransition =
        '${_statusLabel(c.baselineStatus)} → ${_statusLabel(c.candidateStatus)}';

    final String statusText;
    final Color statusColor;
    if (!c.isMonotonicSafe) {
      statusText = _strings.cmpStatusRegressed;
      statusColor = _red;
    } else if (c.identical) {
      statusText = _strings.cmpStatusIdentical;
      statusColor = _textSecondary;
    } else {
      statusText = _strings.cmpStatusProgressed;
      statusColor = _green;
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          _strings.cmpTitle,
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        _buildStatusBadge(statusText, statusColor),
        Directionality(
          key: const Key('x51_comparator_technical_ltr'),
          textDirection: TextDirection.ltr,
          child: _buildPill(c.sessionId, _sky),
        ),
        _buildPill(safeLabel, safeColor),
        _buildPill(
          c.identical ? _strings.cmpBadgeIdentical : _strings.cmpBadgeChanged,
          c.identical ? _textSecondary : _sky,
        ),
        _buildPill(statusTransition, _amber),
        MergeSemantics(
          child: Semantics(
            button: true,
            selected: _copiedSummary,
            child: InkWell(
              key: CrossDeviceAuditHandoffComparatorStrip.copySummaryKey,
              borderRadius: BorderRadius.circular(_radius),
              onTap: () => _copySummary(c),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: EditingBayTokens.minTouch,
                  minWidth: EditingBayTokens.minTouch,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _copiedSummary ? _sky : _bgRaised,
                    borderRadius: BorderRadius.circular(_radius),
                    border: Border.all(
                      color: _copiedSummary ? _sky : _border,
                    ),
                  ),
                  child: Text(
                    _strings.cmpCopySummary,
                    style: TextStyle(
                      color: _copiedSummary ? _onAccent : _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_copiedSummary)
          Semantics(
            key: CrossDeviceAuditHandoffComparatorStrip.copiedBadgeKey,
            liveRegion: true,
            child: _buildPill(_strings.cmpCopiedSummary, _green),
          ),
      ],
    );
  }

  Widget _buildDeltaKpiRow(ComputeSessionAuditHandoffComparison c) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildKpiTile(
          _strings.cmpDeltaReady,
          CrossDeviceAuditHandoffComparatorStrip._signed(
            c.deltaReadyWorkloadCount,
          ),
          accent: c.deltaReadyWorkloadCount >= 0 ? _green : _red,
        ),
        _buildKpiTile(
          _strings.cmpDeltaBlocked,
          CrossDeviceAuditHandoffComparatorStrip._signed(
            c.deltaBlockedWorkloadCount,
          ),
          accent: c.deltaBlockedWorkloadCount <= 0 ? _green : _red,
        ),
        _buildKpiTile(
          _strings.cmpDeltaRemote,
          CrossDeviceAuditHandoffComparatorStrip._signed(
            c.deltaRemoteCompletedChunks,
          ),
          accent: _sky,
        ),
        _buildKpiTile(
          _strings.cmpDeltaLocal,
          CrossDeviceAuditHandoffComparatorStrip._signed(
            c.deltaLocalFallbackCompletedChunks,
          ),
          accent: _amber,
        ),
      ],
    );
  }

  Widget _buildKpiTile(String label, String value, {required Color accent}) {
    return Container(
      constraints: const BoxConstraints(minWidth: 118),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(_radius),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: accent,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDigestSection(ComputeSessionAuditHandoffComparison c) {
    final shortCmp = c.comparisonSha256.length >= 12
        ? c.comparisonSha256.substring(0, 12)
        : c.comparisonSha256;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MergeSemantics(
          child: Semantics(
            button: true,
            selected: _showDigests,
            child: InkWell(
              key: const Key('xd10_handoff_hash_toggle'),
              borderRadius: BorderRadius.circular(_radius),
              onTap: () => setState(() {
                _showDigests = !_showDigests;
                _copiedSummary = false;
              }),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: EditingBayTokens.minTouch,
                  minWidth: EditingBayTokens.minTouch,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: _showDigests ? _bgRaised : _bgCard,
                    borderRadius: BorderRadius.circular(_radius),
                    border: Border.all(
                      color: _showDigests ? _sky : _border,
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        _showDigests
                            ? _strings.cmpCollapseSha
                            : _strings.cmpExpandSha,
                        style: TextStyle(
                          color: _textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'CMP $shortCmp…',
                        style: TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_showDigests) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgRaised,
              borderRadius: BorderRadius.circular(_radius),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildHashLine(_strings.cmpHashSeal, c.comparisonSha256),
                _buildHashLine(_strings.cmpHashBaseline, c.baselineBundleSha256),
                _buildHashLine(
                  _strings.cmpHashCandidate,
                  c.candidateBundleSha256,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHashLine(String label, String digest) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            digest,
            style: TextStyle(
              color: _textPrimary,
              fontSize: 12,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterRow(
    ComputeSessionAuditHandoffComparison c,
    int totalChanges,
  ) {
    final addedRemovedCount =
        c.addedWorkloadIds.length + c.removedWorkloadIds.length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_all'),
          label: '${_strings.cmpFilterAll} ($totalChanges)',
          target: _HandoffChangeFilter.all,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_progressed'),
          label: '${_strings.cmpFilterProgressed} (${c.progressedWorkloadIds.length})',
          target: _HandoffChangeFilter.progressed,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_regressed'),
          label: '${_strings.cmpFilterRegressed} (${c.regressedWorkloadIds.length})',
          target: _HandoffChangeFilter.regressed,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_drift'),
          label: '${_strings.cmpFilterDrift} (${c.manifestDigestDriftWorkloadIds.length})',
          target: _HandoffChangeFilter.drift,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_added_removed'),
          label: '${_strings.cmpFilterAddedRemoved} ($addedRemovedCount)',
          target: _HandoffChangeFilter.addedRemoved,
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _HandoffChangeFilter target,
  }) {
    final selected = _filter == target;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(_radius),
          onTap: () => setState(() {
            _filter = target;
            _copiedSummary = false;
          }),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: EditingBayTokens.minTouch,
              minWidth: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? _sky : _bgRaised,
                borderRadius: BorderRadius.circular(_radius),
                border: Border.all(color: selected ? _sky : _border),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _onAccent : _textPrimary,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChangeRow(_ChangeRowItem item) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          key: Key('xd10_handoff_workload_${item.workloadId}'),
          borderRadius: BorderRadius.circular(_radius),
          onTap: () {
            if (_copiedSummary) {
              setState(() => _copiedSummary = false);
            }
            widget.onSelectWorkload?.call(item.workloadId);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: EditingBayTokens.minTouch,
              minWidth: EditingBayTokens.minTouch,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(_radius),
                border: Border.all(color: _border),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    item.workloadId,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  _buildPill(item.categoryLabel, item.color),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<_ChangeRowItem> _buildChangeRows(ComputeSessionAuditHandoffComparison c) {
    return <_ChangeRowItem>[
      for (final id in c.regressedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.regressed,
          categoryLabel: _strings.cmpCatRegressed,
          color: _red,
        ),
      for (final id in c.manifestDigestDriftWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.drift,
          categoryLabel: _strings.cmpCatDrift,
          color: _red,
        ),
      for (final id in c.removedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.addedRemoved,
          categoryLabel: _strings.cmpCatRemoved,
          color: _amber,
        ),
      for (final id in c.progressedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.progressed,
          categoryLabel: _strings.cmpCatProgressed,
          color: _green,
        ),
      for (final id in c.addedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.addedRemoved,
          categoryLabel: _strings.cmpCatAdded,
          color: _sky,
        ),
    ];
  }

  Widget _buildHonestyFooter() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        _buildPill(_strings.honestyDirectRtcUnavailable, _amber),
        _buildPill(_strings.honestyLinuxOnlyLocal, _textSecondary),
        _buildPill(_strings.honestySixPlatformUnverified, _textSecondary),
      ],
    );
  }

  Widget _buildPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  String _statusLabel(ComputeSessionAuditStatus s) {
    return switch (s) {
      ComputeSessionAuditStatus.allReadyToCommit => _strings.cmpAuditReady,
      ComputeSessionAuditStatus.inProgressOrRetryable => _strings.cmpAuditInProgress,
      ComputeSessionAuditStatus.blockedRequiresIntervention => _strings.cmpAuditBlocked,
    };
  }
}
