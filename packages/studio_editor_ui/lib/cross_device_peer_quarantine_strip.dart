/// P0 UI Batch 24 + Slice X24: XD10 same-session compute peer quarantine
/// backoff & probation readmission inline workbench strip.
///
/// Pure Flutter/Dart UI shell wired directly to
/// `packages/studio_peer_ui/lib/compute_session_peer_quarantine_planner.dart`.
/// Strictly Web-safe, inline-only (zero popups), fail-closed on invalid inputs,
/// with all interactive targets >= 48x48dp, 5-state liveRegion admission badge,
/// deterministic zero-clock summary copy with timer-free auto-reset, and
/// non-dismissible honesty locks.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_governance_4strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_session_peer_quarantine_planner.dart';

enum _QuarantineFilter { all, eligible, probation, quarantined, manualHold }

final class _ResolvedQuarantineState {
  const _ResolvedQuarantineState.ok(this.report) : errorMessage = null;
  const _ResolvedQuarantineState.error(this.errorMessage) : report = null;

  final ComputeSessionPeerQuarantineReport? report;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

/// Inline dark-workbench strip rendering deterministic XD10 peer quarantine
/// backoff, probation concurrency capping, and manual-hold admission decisions.
class CrossDevicePeerQuarantineStrip extends StatefulWidget {
  const CrossDevicePeerQuarantineStrip({
    super.key,
    required this.watchdogReport,
    required this.peers,
    this.priorHistories = const <ComputePeerQuarantineHistory>[],
    required this.policy,
    this.onReportReady,
    this.onSelectPeer,
  });

  static const Key statusBadgeKey = Key('xd10_peer_quarantine_status_badge');
  static const Key filterEmptyKey = Key('xd10_peer_quarantine_filter_empty');
  static const Key copySummaryKey = Key('xd10_peer_quarantine_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_peer_quarantine_copied_badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  /// Pure static, zero-clock deterministic plain-text quarantine summary.
  static String buildDeterministicQuarantineSummary(
    ComputeSessionPeerQuarantineReport report,
  ) {
    final p = report.policy;
    final lines = <String>[
      'XD10 Peer Quarantine Summary',
      'sessionId=${report.sessionId}',
      'workloadId=${report.workloadId}',
      'nowMs=${report.nowMs}',
      'policy.baseCooldownMs=${p.baseCooldownMs}',
      'policy.maxCooldownMs=${p.maxCooldownMs}',
      'policy.requiredHealthyHeartbeatsForReadmission=${p.requiredHealthyHeartbeatsForReadmission}',
      'policy.maxEvacuationsBeforeManualHold=${p.maxEvacuationsBeforeManualHold}',
      'policy.probationMaxConcurrentJobs=${p.probationMaxConcurrentJobs}',
      'schedulablePeerCount=${report.schedulablePeers.length}',
      'eligiblePeerIds=${report.eligiblePeerIds.join(",")}',
      'probationPeerIds=${report.probationPeerIds.join(",")}',
      'quarantinedPeerIds=${report.quarantinedPeerIds.join(",")}',
      'manualHoldPeerIds=${report.manualHoldPeerIds.join(",")}',
      'quarantineSha256=${report.quarantineSha256}',
      'sourceWatchdogSha256=${report.sourceWatchdogSha256}',
      for (final d in report.decisions)
        'peer=${d.peerId}|state=${d.state.name}|maxJobs=${d.effectiveMaxConcurrentJobs}|evac=${d.consecutiveEvacuations}|healthy=${d.consecutiveHealthyHeartbeats}|untilMs=${d.quarantinedUntilMs ?? "none"}|remCooldownMs=${d.remainingCooldownMs}',
      for (final lock in permanentHonestyLocks) 'honestyLock=$lock',
    ];
    return lines.join('\n');
  }

  final ComputeSessionLeaseWatchdogReport watchdogReport;
  final List<ComputePeerCapabilityProfile> peers;
  final List<ComputePeerQuarantineHistory> priorHistories;
  final ComputePeerQuarantinePolicy policy;

  final ValueChanged<ComputeSessionPeerQuarantineReport>? onReportReady;
  final ValueChanged<String>? onSelectPeer;

  @override
  State<CrossDevicePeerQuarantineStrip> createState() =>
      _CrossDevicePeerQuarantineStripState();
}

class _CrossDevicePeerQuarantineStripState
    extends State<CrossDevicePeerQuarantineStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDeviceGovernance4StripsStrings get _strings =>
      CrossDeviceGovernance4StripsStrings.of(context);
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

  late _ResolvedQuarantineState _resolved;
  _QuarantineFilter _filter = _QuarantineFilter.all;
  bool _showDigests = false;
  bool _summaryCopied = false;

  @override
  void initState() {
    super.initState();
    _evaluateAndNotify();
  }

  @override
  void didUpdateWidget(covariant CrossDevicePeerQuarantineStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.watchdogReport != widget.watchdogReport ||
        oldWidget.peers != widget.peers ||
        oldWidget.priorHistories != widget.priorHistories ||
        oldWidget.policy != widget.policy) {
      _summaryCopied = false;
      _evaluateAndNotify();
    }
  }

  void _evaluateAndNotify() {
    _resolved = _evaluate();
    final report = _resolved.report;
    if (report != null && widget.onReportReady != null) {
      widget.onReportReady!(report);
    }
  }

  _ResolvedQuarantineState _evaluate() {
    try {
      final report = ComputeSessionPeerQuarantinePlanner.evaluate(
        watchdogReport: widget.watchdogReport,
        peers: widget.peers,
        priorHistories: widget.priorHistories,
        policy: widget.policy,
      );
      return _ResolvedQuarantineState.ok(report);
    } on ArgumentError catch (e) {
      return _ResolvedQuarantineState.error(
        '${e.message ?? e}',
      );
    }
  }

  (String, Color) _resolveStatusBadge(ComputeSessionPeerQuarantineReport? r) {
    if (r == null) {
      return (_strings.statusBlockedShort, _red);
    }
    if (r.manualHoldPeerIds.isNotEmpty) {
      return (_strings.quarantineStatusManualHold, _red);
    }
    if (r.quarantinedPeerIds.isNotEmpty) {
      return (_strings.quarantineStatusQuarantined, _amber);
    }
    if (r.probationPeerIds.isNotEmpty) {
      return (_strings.quarantineStatusProbation, _sky);
    }
    return (_strings.quarantineStatusAllEligible, _green);
  }

  Future<void> _copySummary(ComputeSessionPeerQuarantineReport r) async {
    final text = CrossDevicePeerQuarantineStrip.buildDeterministicQuarantineSummary(
      r,
    );
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _summaryCopied = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_resolved.hasError) {
      return _buildErrorCard('${_strings.quarantineErrorPrefix}${_resolved.errorMessage!}');
    }
    final report = _resolved.report!;
    final filteredDecisions = _applyFilter(report.decisions);

    return Container(
      key: const Key('xd10_peer_quarantine_strip'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _border),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeader(report),
          const SizedBox(height: 12),
          _buildKpiRow(report),
          const SizedBox(height: 12),
          _buildDigestSection(report),
          const SizedBox(height: 12),
          _buildFilterRow(report),
          const SizedBox(height: 10),
          if (filteredDecisions.isEmpty)
            Container(
              key: CrossDevicePeerQuarantineStrip.filterEmptyKey,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: _bgRaised,
                borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
                border: Border.all(color: _border),
              ),
              child: Text(
                _strings.quarantineFilterEmpty,
                style: TextStyle(color: _textSecondary, fontSize: 13),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < filteredDecisions.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  _buildDecisionCard(filteredDecisions[i]),
                ],
              ],
            ),
          const SizedBox(height: 12),
          _buildHonestyFooter(),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(ComputeSessionPeerQuarantineReport? r) {
    final (label, color) = _resolveStatusBadge(r);
    return Semantics(
      liveRegion: true,
      label: '${_strings.quarantineSemanticsPrefix}$label',
      child: Container(
        key: CrossDevicePeerQuarantineStrip.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: color),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      key: const Key('xd10_peer_quarantine_error_card'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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
              _buildStatusBadge(null),
              _buildPill(_strings.quarantineBlockedPill, _red),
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
              color: _bgCard,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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

  Widget _buildHeader(ComputeSessionPeerQuarantineReport r) {
    final p = r.policy;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          _strings.quarantineTitle,
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        _buildStatusBadge(r),
        Directionality(
          key: const Key('x50_quarantine_technical_ltr'),
          textDirection: TextDirection.ltr,
          child: _buildPill('${_strings.sessionLabel} ${r.sessionId}', _sky),
        ),
        _buildPill('${_strings.workloadLabel} ${r.workloadId}', _textSecondary),
        _buildPill('${_strings.clockLabel} ${r.nowMs}ms', _textSecondary),
        _buildPill(
          '${_strings.quarantineBackoffPrefix}${p.baseCooldownMs}–${p.maxCooldownMs}ms · ${_strings.quarantineProbationConcPrefix}${p.probationMaxConcurrentJobs} · ${_strings.quarantineHoldThresholdPrefix}${p.maxEvacuationsBeforeManualHold}',
          _amber,
        ),
        Semantics(
          button: true,
          label: _strings.quarantineCopySemantics,
          child: InkWell(
            key: CrossDevicePeerQuarantineStrip.copySummaryKey,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            onTap: () => _copySummary(r),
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
                  color: _bgRaised,
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(color: _sky),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _strings.quarantineCopySummary,
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_summaryCopied)
          Container(
            key: CrossDevicePeerQuarantineStrip.copiedBadgeKey,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: _green.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _green),
            ),
            child: Text(
              _strings.quarantineCopiedSummary,
              style: TextStyle(
                color: _green,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildKpiRow(ComputeSessionPeerQuarantineReport r) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildKpiTile(
          _strings.quarantineKpiSchedulable,
          '${r.schedulablePeers.length}${_strings.quarantineKpiNormalPrefix}${r.eligiblePeerIds.length}${_strings.quarantineKpiNormalSuffix}',
          _green,
        ),
        _buildKpiTile(_strings.quarantineKpiProbation, '${r.probationPeerIds.length}', _sky),
        _buildKpiTile(
          _strings.quarantineStatusQuarantined,
          '${r.quarantinedPeerIds.length}',
          r.quarantinedPeerIds.isEmpty ? _green : _amber,
        ),
        _buildKpiTile(
          _strings.quarantineKpiManualHold,
          '${r.manualHoldPeerIds.length}',
          r.manualHoldPeerIds.isEmpty ? _green : _red,
        ),
      ],
    );
  }

  Widget _buildKpiTile(String label, String value, Color accent) {
    return Container(
      constraints: const BoxConstraints(minWidth: 118),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _bgCard,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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

  Widget _buildDigestSection(ComputeSessionPeerQuarantineReport r) {
    final shortQ = r.quarantineSha256.length >= 12
        ? r.quarantineSha256.substring(0, 12)
        : r.quarantineSha256;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          button: true,
          toggled: _showDigests,
          label: _showDigests
              ? _strings.quarantineCollapseSha
              : _strings.quarantineExpandSha,
          child: InkWell(
            key: const Key('xd10_peer_quarantine_hash_toggle'),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            onTap: () => setState(() {
              _showDigests = !_showDigests;
              _summaryCopied = false;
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
                  color: _bgCard,
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(color: _border),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      _showDigests
                          ? _strings.quarantineCollapseSha
                          : _strings.quarantineExpandSha,
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Q $shortQ…',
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
        if (_showDigests) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildHashLine(_strings.quarantineHashReportLabel, r.quarantineSha256),
                _buildHashLine(
                  _strings.quarantineHashWatchdogLabel,
                  r.sourceWatchdogSha256,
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

  Widget _buildFilterRow(ComputeSessionPeerQuarantineReport r) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildFilterChip(
          key: const Key('xd10_peer_quarantine_filter_all'),
          label: '${_strings.allLabel} (${r.decisions.length})',
          target: _QuarantineFilter.all,
        ),
        _buildFilterChip(
          key: const Key('xd10_peer_quarantine_filter_eligible'),
          label: '${_strings.quarantineFilterEligible} (${r.eligiblePeerIds.length})',
          target: _QuarantineFilter.eligible,
        ),
        _buildFilterChip(
          key: const Key('xd10_peer_quarantine_filter_probation'),
          label: '${_strings.quarantineKpiProbation} (${r.probationPeerIds.length})',
          target: _QuarantineFilter.probation,
        ),
        _buildFilterChip(
          key: const Key('xd10_peer_quarantine_filter_quarantined'),
          label: '${_strings.quarantineFilterQuarantined} (${r.quarantinedPeerIds.length})',
          target: _QuarantineFilter.quarantined,
        ),
        _buildFilterChip(
          key: const Key('xd10_peer_quarantine_filter_manual_hold'),
          label: '${_strings.quarantineKpiManualHold} (${r.manualHoldPeerIds.length})',
          target: _QuarantineFilter.manualHold,
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _QuarantineFilter target,
  }) {
    final selected = _filter == target;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        onTap: () => setState(() {
          _filter = target;
          _summaryCopied = false;
        }),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: EditingBayTokens.minTouch,
            minWidth: EditingBayTokens.minTouch,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? _sky : _bgRaised,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: selected ? _sky : _border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? _onAccent : _textPrimary,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<ComputePeerAdmissionDecision> _applyFilter(
    List<ComputePeerAdmissionDecision> decisions,
  ) {
    return switch (_filter) {
      _QuarantineFilter.all => decisions,
      _QuarantineFilter.eligible =>
        decisions
            .where((d) => d.state == ComputePeerAdmissionState.eligible)
            .toList(growable: false),
      _QuarantineFilter.probation =>
        decisions
            .where((d) => d.state == ComputePeerAdmissionState.probation)
            .toList(growable: false),
      _QuarantineFilter.quarantined =>
        decisions
            .where((d) => d.state == ComputePeerAdmissionState.quarantined)
            .toList(growable: false),
      _QuarantineFilter.manualHold =>
        decisions
            .where((d) => d.state == ComputePeerAdmissionState.manualHold)
            .toList(growable: false),
    };
  }

  Widget _buildDecisionCard(ComputePeerAdmissionDecision d) {
    final (stateLabel, stateColor) = switch (d.state) {
      ComputePeerAdmissionState.eligible => (_strings.quarantineStateEligible, _green),
      ComputePeerAdmissionState.probation => (_strings.quarantineKpiProbation, _sky),
      ComputePeerAdmissionState.quarantined => (_strings.quarantineStatusQuarantined, _amber),
      ComputePeerAdmissionState.manualHold => (_strings.quarantineKpiManualHold, _red),
    };
    final untilLabel = d.quarantinedUntilMs == null
        ? _strings.quarantineCooldownNone
        : '${_strings.quarantineCooldownPrefix}${d.quarantinedUntilMs}ms${_strings.quarantineRemainingPrefix}${d.remainingCooldownMs}${_strings.quarantineRemainingSuffix}';

    return Semantics(
      button: true,
      label: '${_strings.quarantineNodePrefix}${d.peerId} $stateLabel',
      child: InkWell(
        key: Key('xd10_peer_quarantine_peer_${d.peerId}'),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        onTap: () => widget.onSelectPeer?.call(d.peerId),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: EditingBayTokens.minTouch,
            minWidth: EditingBayTokens.minTouch,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: _bgCard,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _border),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text(
                  d.peerId,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _buildPill(stateLabel, stateColor),
                _buildPill('${_strings.quarantineEffectiveConcPrefix}${d.effectiveMaxConcurrentJobs}', _sky),
                Text(
                  '${_strings.quarantineConsecEvacPrefix}${d.consecutiveEvacuations} · ${_strings.quarantineConsecHealthyPrefix}${d.consecutiveHealthyHeartbeats}',
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                ),
                Text(
                  untilLabel,
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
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
}
