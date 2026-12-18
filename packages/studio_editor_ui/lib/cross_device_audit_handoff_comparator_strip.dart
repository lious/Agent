/// P0 UI Batch 22: XD10 same-session cross-device compute audit handoff
/// envelope & monotonic-safety comparator inline workbench strip.
///
/// Pure Flutter/Dart UI shell wired directly to
/// `packages/studio_peer_ui/lib/compute_session_audit_handoff_comparator.dart`.
/// Strictly Web-safe, inline-only (zero popups), fail-closed on invalid or
/// tampered envelopes/bundles, with all interactive targets >= 48x48dp and 3
/// non-dismissible honesty lock badges.
library;

import 'package:material_ui/material_ui.dart';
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
  static const Color _bgSurface = Color(EditingBayTokens.canvas);
  static const Color _bgCard = Color(EditingBayTokens.surface);
  static const Color _border = Color(EditingBayTokens.hairline);
  static const Color _textPrimary = Color(EditingBayTokens.textPrimary);
  static const Color _textSecondary = Color(EditingBayTokens.textSecondary);
  static const Color _green = Color(EditingBayTokens.statusOk);
  static const Color _amber = Color(EditingBayTokens.statusWarn);
  static const Color _red = Color(EditingBayTokens.statusError);
  static const Color _sky = Color(EditingBayTokens.accent);

  late _ResolvedComparisonState _resolved;
  _HandoffChangeFilter _filter = _HandoffChangeFilter.all;
  bool _showDigests = false;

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
      return _ResolvedComparisonState.error('审计交接对比参数或会话校验失败：${e.message ?? e}');
    } on FormatException catch (e) {
      return _ResolvedComparisonState.error('审计信封解析或完整性校验失败：${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_resolved.hasError) {
      return _buildErrorCard(_resolved.errorMessage!);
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
        borderRadius: BorderRadius.circular(12),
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border),
              ),
              child: Text(
                comparison.identical
                    ? '基线与候选审计包完全一致，无工作负载变更。'
                    : '当前筛选分类下暂无变更记录。',
                style: const TextStyle(color: _textSecondary, fontSize: 13),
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

  Widget _buildErrorCard(String message) {
    return Container(
      key: const Key('xd10_handoff_comparator_error_card'),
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
              _buildPill('审计交接校验阻断', _red),
              const Text(
                'Fail-Closed 保护已触发',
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
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _border),
            ),
            child: Text(
              message,
              style: const TextStyle(color: _textPrimary, fontSize: 13),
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
    final safeLabel = c.isMonotonicSafe ? '单调安全' : '存在回退或漂移';
    final statusTransition =
        '${_statusLabel(c.baselineStatus)} → ${_statusLabel(c.candidateStatus)}';

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        const Text(
          '同会话审计交接对比',
          style: TextStyle(
            color: _textPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        _buildPill('会话 ${c.sessionId}', _sky),
        _buildPill(safeLabel, safeColor),
        _buildPill(
          c.identical ? '完全一致' : '有变更',
          c.identical ? _textSecondary : _sky,
        ),
        _buildPill(statusTransition, _amber),
      ],
    );
  }

  Widget _buildDeltaKpiRow(ComputeSessionAuditHandoffComparison c) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        _buildKpiTile(
          'Δ就绪负载',
          _signed(c.deltaReadyWorkloadCount),
          accent: c.deltaReadyWorkloadCount >= 0 ? _green : _red,
        ),
        _buildKpiTile(
          'Δ阻断负载',
          _signed(c.deltaBlockedWorkloadCount),
          accent: c.deltaBlockedWorkloadCount <= 0 ? _green : _red,
        ),
        _buildKpiTile(
          'Δ远端分片',
          _signed(c.deltaRemoteCompletedChunks),
          accent: _sky,
        ),
        _buildKpiTile(
          'Δ本地回退分片',
          _signed(c.deltaLocalFallbackCompletedChunks),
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
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(color: _textSecondary, fontSize: 11),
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
        InkWell(
          key: const Key('xd10_handoff_hash_toggle'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _showDigests = !_showDigests),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _bgCard,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _border),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    _showDigests ? '收起对比与双包 SHA-256 摘要' : '展开对比与双包 SHA-256 摘要',
                    style: const TextStyle(
                      color: _textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'CMP $shortCmp…',
                    style: const TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                ],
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
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _buildHashLine('对比封签 comparisonSha256', c.comparisonSha256),
                _buildHashLine('基线包 baselineBundleSha256', c.baselineBundleSha256),
                _buildHashLine(
                  '候选包 candidateBundleSha256',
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
            style: const TextStyle(color: _textSecondary, fontSize: 11),
          ),
          const SizedBox(height: 2),
          Text(
            digest,
            style: const TextStyle(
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
          label: '全部变更 ($totalChanges)',
          target: _HandoffChangeFilter.all,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_progressed'),
          label: '推进 (${c.progressedWorkloadIds.length})',
          target: _HandoffChangeFilter.progressed,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_regressed'),
          label: '回退 (${c.regressedWorkloadIds.length})',
          target: _HandoffChangeFilter.regressed,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_drift'),
          label: '清单漂移 (${c.manifestDigestDriftWorkloadIds.length})',
          target: _HandoffChangeFilter.drift,
        ),
        _buildFilterChip(
          key: const Key('xd10_handoff_filter_added_removed'),
          label: '增删 ($addedRemovedCount)',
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
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _filter = target),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? _sky.withValues(alpha: 0.18) : _bgCard,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? _sky : _border),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? _sky : _textPrimary,
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChangeRow(_ChangeRowItem item) {
    return InkWell(
      key: Key('xd10_handoff_workload_${item.workloadId}'),
      borderRadius: BorderRadius.circular(8),
      onTap: () => widget.onSelectWorkload?.call(item.workloadId),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: _bgCard,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _border),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                item.workloadId,
                style: const TextStyle(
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
    );
  }

  List<_ChangeRowItem> _buildChangeRows(ComputeSessionAuditHandoffComparison c) {
    return <_ChangeRowItem>[
      for (final id in c.regressedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.regressed,
          categoryLabel: '状态回退',
          color: _red,
        ),
      for (final id in c.manifestDigestDriftWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.drift,
          categoryLabel: '清单哈希漂移',
          color: _red,
        ),
      for (final id in c.removedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.addedRemoved,
          categoryLabel: '已移除',
          color: _amber,
        ),
      for (final id in c.progressedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.progressed,
          categoryLabel: '正向推进',
          color: _green,
        ),
      for (final id in c.addedWorkloadIds)
        _ChangeRowItem(
          workloadId: id,
          category: _HandoffChangeFilter.addedRemoved,
          categoryLabel: '新增负载',
          color: _sky,
        ),
    ];
  }

  Widget _buildHonestyFooter() {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        _buildPill('直接 RTC 不可用（托管网络策略）', _amber),
        _buildPill('仅限云端 Linux 本机验证', _textSecondary),
        _buildPill('未完成六端真机验收', _textSecondary),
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

  static String _signed(int v) => v > 0 ? '+$v' : '$v';

  static String _statusLabel(ComputeSessionAuditStatus s) {
    return switch (s) {
      ComputeSessionAuditStatus.allReadyToCommit => '全部可提交',
      ComputeSessionAuditStatus.inProgressOrRetryable => '进行中/可重试',
      ComputeSessionAuditStatus.blockedRequiresIntervention => '已阻断需介入',
    };
  }
}
