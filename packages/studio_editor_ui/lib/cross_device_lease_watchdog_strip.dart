/// P0 UI Batch 23 + Slice X23: XD10 same-session compute lease watchdog &
/// heartbeat evacuation inline workbench strip.
///
/// Pure Flutter/Dart UI shell wired directly to
/// `packages/studio_peer_ui/lib/compute_session_lease_watchdog.dart`.
/// Strictly Web-safe, inline-only (zero popups), fail-closed on invalid inputs,
/// with all interactive targets >= 48x48dp, 4-state live status badge,
/// deterministic zero-clock summary copy, and permanent honesty lock badges.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_governance_4strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_lease_watchdog.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';
import 'package:studio_peer_ui/compute_workload_partition_planner.dart';

enum _WatchdogFilter { all, evacuate, stale, expired, healthy }

final class _ResolvedWatchdogState {
  const _ResolvedWatchdogState.ok(this.report) : errorMessage = null;
  const _ResolvedWatchdogState.error(this.errorMessage) : report = null;

  final ComputeSessionLeaseWatchdogReport? report;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

/// Inline dark-workbench strip rendering deterministic XD10 peer heartbeat &
/// chunk lease watchdog verdicts alongside the resulting peer-drain plan.
class CrossDeviceLeaseWatchdogStrip extends StatefulWidget {
  const CrossDeviceLeaseWatchdogStrip({
    super.key,
    required this.partitionPlan,
    required this.assemblyReport,
    required this.peers,
    required this.heartbeats,
    required this.activeLeases,
    required this.nowMs,
    required this.heartbeatTimeoutMs,
    required this.chunkLeaseTtlMs,
    this.localRoleOverride,
    this.onReportReady,
    this.onSelectPeer,
  });

  static const Key statusBadgeKey = Key('xd10_lease_watchdog_status_badge');
  static const Key filterEmptyKey = Key('xd10_lease_watchdog_filter_empty');
  static const Key copySummaryKey = Key('xd10_lease_watchdog_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_lease_watchdog_copied_badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  /// Pure static zero-clock deterministic summary for clipboard diagnostics.
  static String buildDeterministicWatchdogSummary(
    ComputeSessionLeaseWatchdogReport report,
  ) {
    final buffer = StringBuffer()
      ..writeln('XD10 Lease Watchdog Summary')
      ..writeln('sessionId=${report.sessionId}')
      ..writeln('workloadId=${report.workloadId}')
      ..writeln('nowMs=${report.nowMs}')
      ..writeln('heartbeatTimeoutMs=${report.heartbeatTimeoutMs}')
      ..writeln('chunkLeaseTtlMs=${report.chunkLeaseTtlMs}')
      ..writeln('peerCount=${report.peerVerdicts.length}')
      ..writeln('evacuatedPeerIds=${report.evacuatedPeerIds.join(",")}')
      ..writeln('expiredLeaseJobIds=${report.expiredLeaseJobIds.join(",")}')
      ..writeln(
        'reassignedToHealthyPeerCount=${report.drainPlan.reassignedToHealthyPeerCount}',
      )
      ..writeln(
        'evacuatedToLocalFallbackCount=${report.drainPlan.evacuatedToLocalFallbackCount}',
      )
      ..writeln('watchdogSha256=${report.watchdogSha256}')
      ..writeln('drainPlanSha256=${report.drainPlan.planSha256}');

    for (final v in report.peerVerdicts) {
      buffer.writeln(
        'peer=${v.peerId}|health=${v.health.name}|shouldEvacuate=${v.shouldEvacuate}|heartbeatAgeMs=${v.heartbeatAgeMs ?? "none"}|expiredJobCount=${v.expiredJobIds.length}',
      );
    }
    for (final lock in permanentHonestyLocks) {
      buffer.writeln('honestyLock=$lock');
    }
    return buffer.toString().trimRight();
  }

  final ComputeWorkloadPartitionPlan partitionPlan;
  final ComputeWorkloadAssemblyReport assemblyReport;
  final List<ComputePeerCapabilityProfile> peers;
  final List<ComputePeerHeartbeatSample> heartbeats;
  final List<ComputeChunkLeaseSample> activeLeases;
  final int nowMs;
  final int heartbeatTimeoutMs;
  final int chunkLeaseTtlMs;
  final ComputeSessionRole? localRoleOverride;

  final ValueChanged<ComputeSessionLeaseWatchdogReport>? onReportReady;
  final ValueChanged<String>? onSelectPeer;

  @override
  State<CrossDeviceLeaseWatchdogStrip> createState() =>
      _CrossDeviceLeaseWatchdogStripState();
}

class _CrossDeviceLeaseWatchdogStripState
    extends State<CrossDeviceLeaseWatchdogStrip> {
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

  late ComputeSessionRole _effectiveRole;
  late _ResolvedWatchdogState _resolved;
  _WatchdogFilter _filter = _WatchdogFilter.all;
  bool _showDigests = false;
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    _effectiveRole = widget.localRoleOverride ?? widget.partitionPlan.localRole;
    _evaluateAndNotify();
  }

  @override
  void didUpdateWidget(covariant CrossDeviceLeaseWatchdogStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    final roleChanged = oldWidget.localRoleOverride != widget.localRoleOverride;
    if (roleChanged) {
      _effectiveRole =
          widget.localRoleOverride ?? widget.partitionPlan.localRole;
    }
    if (roleChanged ||
        oldWidget.partitionPlan != widget.partitionPlan ||
        oldWidget.assemblyReport != widget.assemblyReport ||
        oldWidget.peers != widget.peers ||
        oldWidget.heartbeats != widget.heartbeats ||
        oldWidget.activeLeases != widget.activeLeases ||
        oldWidget.nowMs != widget.nowMs ||
        oldWidget.heartbeatTimeoutMs != widget.heartbeatTimeoutMs ||
        oldWidget.chunkLeaseTtlMs != widget.chunkLeaseTtlMs) {
      _copiedSummary = false;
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

  _ResolvedWatchdogState _evaluate() {
    try {
      final report = ComputeSessionLeaseWatchdog.evaluate(
        partitionPlan: widget.partitionPlan,
        assemblyReport: widget.assemblyReport,
        peers: widget.peers,
        heartbeats: widget.heartbeats,
        activeLeases: widget.activeLeases,
        nowMs: widget.nowMs,
        heartbeatTimeoutMs: widget.heartbeatTimeoutMs,
        chunkLeaseTtlMs: widget.chunkLeaseTtlMs,
        localRoleOverride: _effectiveRole,
      );
      return _ResolvedWatchdogState.ok(report);
    } on ArgumentError catch (e) {
      return _ResolvedWatchdogState.error(
        '${e.message ?? e}',
      );
    }
  }

  void _toggleRole() {
    setState(() {
      _copiedSummary = false;
      _effectiveRole = _effectiveRole == ComputeSessionRole.coordinator
          ? ComputeSessionRole.worker
          : ComputeSessionRole.coordinator;
      _evaluateAndNotify();
    });
  }

  Future<void> _copySummary(ComputeSessionLeaseWatchdogReport report) async {
    final text =
        CrossDeviceLeaseWatchdogStrip.buildDeterministicWatchdogSummary(report);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) {
      return;
    }
    setState(() {
      _copiedSummary = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_resolved.hasError) {
      return _buildErrorCard('${_strings.watchdogErrorPrefix}${_resolved.errorMessage!}');
    }
    final report = _resolved.report!;
    final filteredVerdicts = _applyFilter(report.peerVerdicts);

    return Container(
      key: const Key('xd10_lease_watchdog_strip'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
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
          if (filteredVerdicts.isEmpty)
            Container(
              key: CrossDeviceLeaseWatchdogStrip.filterEmptyKey,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: _bgRaised,
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _border),
              ),
              child: Text(
                _strings.watchdogFilterEmpty,
                style: TextStyle(color: _textSecondary, fontSize: 13),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < filteredVerdicts.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  _buildVerdictCard(filteredVerdicts[i]),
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
      liveRegion: true,
      child: Container(
        key: CrossDeviceLeaseWatchdogStrip.statusBadgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          border: Border.all(color: color),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      key: const Key('xd10_lease_watchdog_error_card'),
      decoration: BoxDecoration(
        color: _bgSurface,
        borderRadius: BorderRadius.circular(12),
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
              _buildStatusBadge(_strings.statusBlockedShort, _red),
              _buildPill(_strings.watchdogBlockedPill, _red),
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

  Widget _buildHeader(ComputeSessionLeaseWatchdogReport r) {
    final roleLabel = _effectiveRole == ComputeSessionRole.coordinator
        ? _strings.watchdogRoleCoordinator
        : _strings.watchdogRoleWorker;
    final hasStalePeer = r.peerVerdicts.any(
      (v) =>
          v.health == ComputePeerLeaseHealth.staleHeartbeat ||
          v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
    );
    final (statusLabel, statusColor) = hasStalePeer
        ? (_strings.watchdogStatusEvacAlert, _red)
        : (r.expiredLeaseJobIds.isNotEmpty || r.evacuatedPeerIds.isNotEmpty)
        ? (_strings.watchdogStatusLeaseWarn, _amber)
        : (_strings.watchdogStatusAllHealthy, _green);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          _strings.watchdogTitle,
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        _buildStatusBadge(statusLabel, statusColor),
        Directionality(
          key: const Key('x50_watchdog_technical_ltr'),
          textDirection: TextDirection.ltr,
          child: _buildPill('${_strings.sessionLabel} ${r.sessionId}', _sky),
        ),
        _buildPill('${_strings.workloadLabel} ${r.workloadId}', _textSecondary),
        _buildPill(
          '${_strings.clockLabel} ${r.nowMs}ms · ${_strings.watchdogHeartbeatLimitPrefix}${r.heartbeatTimeoutMs}ms · ${_strings.watchdogLeaseLimitPrefix}${r.chunkLeaseTtlMs}ms',
          _amber,
        ),
        Semantics(
          button: true,
          child: InkWell(
            key: const Key('xd10_lease_watchdog_role_toggle'),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            onTap: _toggleRole,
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
                  color: _sky,
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(color: _sky),
                ),
                child: Text(
                  '${_strings.watchdogCurrentRolePrefix}$roleLabel${_strings.watchdogTapToSwitchSuffix}',
                  softWrap: true,
                  style: TextStyle(
                    color: _onAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
        Semantics(
          button: true,
          child: InkWell(
            key: CrossDeviceLeaseWatchdogStrip.copySummaryKey,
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
                  border: Border.all(color: _border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _strings.watchdogCopySummary,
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
        if (_copiedSummary)
          Semantics(
            liveRegion: true,
            child: Container(
              key: CrossDeviceLeaseWatchdogStrip.copiedBadgeKey,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(color: _green),
              ),
              child: Text(
                _strings.watchdogCopiedSummary,
                style: TextStyle(
                  color: _green,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildKpiRow(ComputeSessionLeaseWatchdogReport r) {
    final healthyCount = r.peerVerdicts
        .where((v) => v.health == ComputePeerLeaseHealth.healthy)
        .length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildKpiTile(_strings.watchdogKpiHealthyPeers, '$healthyCount / ${r.peerVerdicts.length}', _green),
        _buildKpiTile(
          _strings.watchdogKpiEvacPeers,
          '${r.evacuatedPeerIds.length}',
          r.evacuatedPeerIds.isEmpty ? _green : _red,
        ),
        _buildKpiTile(
          _strings.watchdogKpiExpiredChunks,
          '${r.expiredLeaseJobIds.length}',
          r.expiredLeaseJobIds.isEmpty ? _green : _amber,
        ),
        _buildKpiTile(
          _strings.watchdogKpiReassignedFallback,
          '${r.drainPlan.reassignedToHealthyPeerCount} / ${r.drainPlan.evacuatedToLocalFallbackCount}',
          _sky,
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

  Widget _buildDigestSection(ComputeSessionLeaseWatchdogReport r) {
    final shortWd = r.watchdogSha256.length >= 12
        ? r.watchdogSha256.substring(0, 12)
        : r.watchdogSha256;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          button: true,
          child: InkWell(
            key: const Key('xd10_lease_watchdog_hash_toggle'),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            onTap: () => setState(() {
              _copiedSummary = false;
              _showDigests = !_showDigests;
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
                          ? _strings.watchdogCollapseSha
                          : _strings.watchdogExpandSha,
                      style: TextStyle(
                        color: _textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'WD $shortWd…',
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
              color: _bgRaised,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildHashLine(_strings.watchdogHashSealLabel, r.watchdogSha256),
                _buildHashLine(
                  _strings.watchdogHashDrainLabel,
                  r.drainPlan.planSha256,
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

  Widget _buildFilterRow(ComputeSessionLeaseWatchdogReport r) {
    final all = r.peerVerdicts;
    final evacCount = all.where((v) => v.shouldEvacuate).length;
    final staleCount = all
        .where(
          (v) =>
              v.health == ComputePeerLeaseHealth.staleHeartbeat ||
              v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
        )
        .length;
    final expiredCount = all
        .where(
          (v) =>
              v.health == ComputePeerLeaseHealth.leaseExpired ||
              v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
        )
        .length;
    final healthyCount = all
        .where((v) => v.health == ComputePeerLeaseHealth.healthy)
        .length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_all'),
          label: '${_strings.allLabel} (${all.length})',
          target: _WatchdogFilter.all,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_evacuate'),
          label: '${_strings.watchdogFilterEvac} ($evacCount)',
          target: _WatchdogFilter.evacuate,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_stale'),
          label: '${_strings.watchdogFilterStale} ($staleCount)',
          target: _WatchdogFilter.stale,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_expired'),
          label: '${_strings.watchdogFilterExpired} ($expiredCount)',
          target: _WatchdogFilter.expired,
        ),
        _buildFilterChip(
          key: const Key('xd10_lease_watchdog_filter_healthy'),
          label: '${_strings.watchdogFilterHealthy} ($healthyCount)',
          target: _WatchdogFilter.healthy,
        ),
      ],
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required _WatchdogFilter target,
  }) {
    final selected = _filter == target;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        onTap: () => setState(() {
          _copiedSummary = false;
          _filter = target;
        }),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: EditingBayTokens.minTouch,
            minWidth: EditingBayTokens.minTouch,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? _sky : _bgCard,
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

  List<ComputePeerWatchdogVerdict> _applyFilter(
    List<ComputePeerWatchdogVerdict> verdicts,
  ) {
    return switch (_filter) {
      _WatchdogFilter.all => verdicts,
      _WatchdogFilter.evacuate =>
        verdicts.where((v) => v.shouldEvacuate).toList(growable: false),
      _WatchdogFilter.stale =>
        verdicts
            .where(
              (v) =>
                  v.health == ComputePeerLeaseHealth.staleHeartbeat ||
                  v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
            )
            .toList(growable: false),
      _WatchdogFilter.expired =>
        verdicts
            .where(
              (v) =>
                  v.health == ComputePeerLeaseHealth.leaseExpired ||
                  v.health == ComputePeerLeaseHealth.staleAndLeaseExpired,
            )
            .toList(growable: false),
      _WatchdogFilter.healthy =>
        verdicts
            .where((v) => v.health == ComputePeerLeaseHealth.healthy)
            .toList(growable: false),
    };
  }

  Widget _buildVerdictCard(ComputePeerWatchdogVerdict v) {
    final (healthLabel, healthColor) = switch (v.health) {
      ComputePeerLeaseHealth.healthy => (_strings.watchdogHealthHealthy, _green),
      ComputePeerLeaseHealth.staleHeartbeat => (_strings.watchdogHealthStale, _red),
      ComputePeerLeaseHealth.leaseExpired => (_strings.watchdogHealthExpired, _amber),
      ComputePeerLeaseHealth.staleAndLeaseExpired => (_strings.watchdogHealthStaleAndExpired, _red),
    };
    final ageLabel = v.heartbeatAgeMs == null
        ? _strings.watchdogNoHeartbeatSample
        : '${_strings.watchdogHeartbeatAgePrefix}${v.heartbeatAgeMs}ms';

    return Semantics(
      button: true,
      child: InkWell(
        key: Key('xd10_lease_watchdog_peer_${v.peerId}'),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        onTap: () => widget.onSelectPeer?.call(v.peerId),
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
                  v.peerId,
                  style: TextStyle(
                    color: _textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _buildPill(healthLabel, healthColor),
                if (v.shouldEvacuate) _buildPill(_strings.watchdogTriggerEvacPill, _red),
                Text(
                  ageLabel,
                  style: TextStyle(color: _textSecondary, fontSize: 12),
                ),
                if (v.expiredJobIds.isNotEmpty)
                  _buildPill('${_strings.watchdogExpiredChunksPillPrefix}${v.expiredJobIds.length}', _amber),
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
}
