import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_execution_4strips_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_workload_chunk_assembler.dart';

/// Filter mode for inline chunk inspection in [CrossDeviceChunkAssemblyStrip].
enum ChunkAssemblyFilter { all, completed, failed, pending }

/// Pure Flutter/Dart inline strip for XD10 same-session cross-device chunk
/// artifact assembly and retry requirement collection.
///
/// - Permanently displays `directRtcAvailable=false` and
///   `verifiedOnLinuxOnly=true` with zero direct-RTC toggle or bypass.
/// - Zero modal overlays; all filter chips and action buttons are `>= 48x48dp`.
class CrossDeviceChunkAssemblyStrip extends StatefulWidget {
  const CrossDeviceChunkAssemblyStrip({
    super.key,
    required this.assembler,
    this.onCollectRetryRequirements,
  }) : assemblerBuilder = null;

  const CrossDeviceChunkAssemblyStrip.fromBuilder({
    super.key,
    required this.assemblerBuilder,
    this.onCollectRetryRequirements,
  }) : assembler = null;

  static const Key honestyBannerKey = Key('xd10_chunk_assembly_honesty_banner');
  static const Key failClosedBlockKey = Key('xd10_chunk_assembly_fail_closed');
  static const Key filterAllKey = Key('xd10_chunk_assembly_filter_all');
  static const Key filterCompletedKey = Key('xd10_chunk_assembly_filter_completed');
  static const Key filterFailedKey = Key('xd10_chunk_assembly_filter_failed');
  static const Key filterPendingKey = Key('xd10_chunk_assembly_filter_pending');
  static const Key collectRetryButtonKey = Key('xd10_chunk_assembly_collect_retry');
  static const Key statusBadgeKey = Key('xd10_chunk_assembly_status_badge');
  static const Key filterEmptyKey = Key('xd10_chunk_assembly_filter_empty');
  static const Key copySummaryKey = Key('xd10_chunk_assembly_copy_summary');
  static const Key copiedBadgeKey = Key('xd10_chunk_assembly_copied_badge');

  static const List<String> permanentHonestyLocks = <String>[
    'directRtcAvailable=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
    'physicalDeviceVerified=false',
  ];

  static String buildDeterministicAssemblySummary(
    ComputeWorkloadAssemblyReport report,
  ) {
    final buffer = StringBuffer()
      ..writeln('schema=${ComputeWorkloadAssemblyReport.schemaId}')
      ..writeln('sessionId=${report.sessionId}')
      ..writeln('workloadId=${report.workloadId}')
      ..writeln('kind=${report.kind.name}')
      ..writeln('assemblyReady=${report.assemblyReady}')
      ..writeln('completedDurationUs=${report.completedDurationUs}')
      ..writeln('totalDurationUs=${report.totalDurationUs}')
      ..writeln('completedChunkCount=${report.completedChunkCount}')
      ..writeln('failedChunkCount=${report.failedChunkCount}')
      ..writeln('pendingChunkCount=${report.pendingChunkCount}')
      ..writeln('totalChunkCount=${report.totalChunkCount}')
      ..writeln(
        'blockingReasons=${report.blockingReasons.isEmpty ? 'none' : report.blockingReasons.join('|')}',
      );
    for (final chunk in report.chunks) {
      final source = chunk.executedViaLocalFallback
          ? 'localFallback'
          : (chunk.producedByPeerId ?? 'unassigned');
      final detail = switch (chunk.state) {
        ComputeChunkAssemblyState.completed =>
          'digest=${chunk.artifactDigest ?? '-'}',
        ComputeChunkAssemblyState.failed =>
          'error=${chunk.failureReason ?? '-'}',
        ComputeChunkAssemblyState.pending => 'waiting',
      };
      buffer.writeln(
        'chunk#${chunk.chunkIndex}: state=${chunk.state.name} '
        'jobId=${chunk.jobId} range=[${chunk.startUs},${chunk.endUs}) '
        'source=$source attemptCount=${chunk.attemptCount} $detail',
      );
    }
    for (final lock in permanentHonestyLocks) {
      buffer.writeln('honestyLock=$lock');
    }
    return buffer.toString().trimRight();
  }

  final ComputeWorkloadChunkAssembler? assembler;
  final ComputeWorkloadChunkAssembler Function()? assemblerBuilder;
  final ValueChanged<List<ComputeJobRequirement>>? onCollectRetryRequirements;

  @override
  State<CrossDeviceChunkAssemblyStrip> createState() =>
      _CrossDeviceChunkAssemblyStripState();
}

class _CrossDeviceChunkAssemblyStripState
    extends State<CrossDeviceChunkAssemblyStrip> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  CrossDeviceExecution4StripsStrings get _strings =>
      CrossDeviceExecution4StripsStrings.of(context);
  Color get _surfaceBg => Color(_palette.canvas);
  Color get _cardBg => Color(_palette.surface);
  Color get _surfaceRaised => Color(_palette.surfaceRaised);
  Color get _borderColor => Color(_palette.hairline);
  Color get _textPrimary => Color(_palette.textPrimary);
  Color get _textSecondary => Color(_palette.textSecondary);
  Color get _accent => Color(_palette.accent);
  Color get _onAccent => Color(_palette.onAccent);
  Color get _accentAmber => Color(_palette.statusWarn);
  Color get _accentGreen => Color(_palette.statusOk);
  Color get _accentRed => Color(_palette.statusError);
  Color get _accentBlue => Color(_palette.statusInfo);

  ChunkAssemblyFilter _filter = ChunkAssemblyFilter.all;
  bool _copied = false;

  @override
  void didUpdateWidget(covariant CrossDeviceChunkAssemblyStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_copied &&
        (oldWidget.assembler != widget.assembler ||
            oldWidget.assemblerBuilder != widget.assemblerBuilder ||
            oldWidget.onCollectRetryRequirements !=
                widget.onCollectRetryRequirements)) {
      _copied = false;
    }
  }

  void _copySummary(ComputeWorkloadAssemblyReport report) {
    final text =
        CrossDeviceChunkAssemblyStrip.buildDeterministicAssemblySummary(report);
    Clipboard.setData(ClipboardData(text: text));
    setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    ComputeWorkloadChunkAssembler? assembler;
    ComputeWorkloadAssemblyReport? report;
    String? failClosedError;

    try {
      assembler = widget.assembler ?? widget.assemblerBuilder?.call();
      if (assembler == null) {
        throw StateError('assembler instance is required');
      }
      report = assembler.buildReport();
      if (report.totalChunkCount != report.chunks.length) {
        throw StateError(
          'chunk count mismatch: totalChunkCount=${report.totalChunkCount} '
          'vs chunks.length=${report.chunks.length}',
        );
      }
    } on ArgumentError catch (e) {
      failClosedError = e.toString();
    } on StateError catch (e) {
      failClosedError = e.toString();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surfaceBg,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _buildHonestyBanner(report),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                _strings.assemblyTitle,
                style: TextStyle(
                  color: _textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              _buildStatusBadge(
                report: report,
                hasFailClosedError: failClosedError != null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (failClosedError != null)
            _buildFailClosedCard(failClosedError)
          else if (assembler != null && report != null)
            _buildReportBody(assembler, report),
        ],
      ),
    );
  }

  Widget _buildStatusBadge({
    required ComputeWorkloadAssemblyReport? report,
    required bool hasFailClosedError,
  }) {
    final String label;
    final Color color;
    if (hasFailClosedError || report == null) {
      label = _strings.assemblyBadgeBlocked;
      color = _accentRed;
    } else if (report.assemblyReady) {
      label = _strings.assemblyBadgeReady;
      color = _accentGreen;
    } else if (report.failedChunkCount > 0) {
      label = _strings.assemblyBadgeHasFailed;
      color = _accentRed;
    } else {
      label = _strings.assemblyBadgeInProgress;
      color = _accentAmber;
    }

    return Container(
      key: CrossDeviceChunkAssemblyStrip.statusBadgeKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: color.withValues(alpha: 0.65)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildHonestyBanner(ComputeWorkloadAssemblyReport? report) {
    final directRtc = report?.directRtcAvailable ?? false;
    final linuxOnly = report?.verifiedOnLinuxOnly ?? true;
    return Container(
      key: CrossDeviceChunkAssemblyStrip.honestyBannerKey,
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _accentAmber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _accentAmber.withValues(alpha: 0.55)),
      ),
      child: Directionality(
        key: const Key('x49_assembly_technical_ltr'),
        textDirection: TextDirection.ltr,
        child: Text(
          '${_strings.assemblyHonestyPrefix}'
          'directRtcAvailable=$directRtc · '
          'verifiedOnLinuxOnly=$linuxOnly · '
          'schema=${ComputeWorkloadAssemblyReport.schemaId}',
          style: TextStyle(
            color: _accentAmber,
            fontSize: 12,
            height: 1.4,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildFailClosedCard(String errorText) {
    return Container(
      key: CrossDeviceChunkAssemblyStrip.failClosedBlockKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _accentRed.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: _accentRed.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            _strings.assemblyFailClosedTitle,
            style: TextStyle(
              color: _accentRed,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            errorText,
            style: TextStyle(color: _textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildReportBody(
    ComputeWorkloadChunkAssembler assembler,
    ComputeWorkloadAssemblyReport report,
  ) {
    final visibleChunks = report.chunks.where((chunk) {
      return switch (_filter) {
        ChunkAssemblyFilter.all => true,
        ChunkAssemblyFilter.completed =>
          chunk.state == ComputeChunkAssemblyState.completed,
        ChunkAssemblyFilter.failed =>
          chunk.state == ComputeChunkAssemblyState.failed,
        ChunkAssemblyFilter.pending =>
          chunk.state == ComputeChunkAssemblyState.pending,
      };
    }).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${_strings.assemblySessionLabel} ${report.sessionId} · ${_strings.assemblyWorkloadLabel} ${report.workloadId} (${report.kind.name}) · '
                'assemblyReady=${report.assemblyReady}',
                style: TextStyle(
                  color: report.assemblyReady ? _accentGreen : _accentAmber,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _strings.formatAssemblyProgress(
                  completedDurationUs: report.completedDurationUs,
                  totalDurationUs: report.totalDurationUs,
                  completedCount: report.completedChunkCount,
                  failedCount: report.failedChunkCount,
                  pendingCount: report.pendingChunkCount,
                  totalCount: report.totalChunkCount,
                ),
                style: TextStyle(color: _textPrimary, fontSize: 12),
              ),
              if (report.blockingReasons.isNotEmpty) ...<Widget>[
                const SizedBox(height: 6),
                Text(
                  '${_strings.assemblyBlockingReasonsPrefix}${report.blockingReasons.join(' | ')}',
                  style: TextStyle(color: _accentRed, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterAllKey,
              label: '${_strings.assemblyFilterAll} (${report.totalChunkCount})',
              mode: ChunkAssemblyFilter.all,
            ),
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterCompletedKey,
              label: '${_strings.assemblyFilterCompleted} (${report.completedChunkCount})',
              mode: ChunkAssemblyFilter.completed,
            ),
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterFailedKey,
              label: '${_strings.assemblyFilterFailed} (${report.failedChunkCount})',
              mode: ChunkAssemblyFilter.failed,
            ),
            _buildFilterButton(
              key: CrossDeviceChunkAssemblyStrip.filterPendingKey,
              label: '${_strings.assemblyFilterPending} (${report.pendingChunkCount})',
              mode: ChunkAssemblyFilter.pending,
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: ElevatedButton.icon(
                key: CrossDeviceChunkAssemblyStrip.collectRetryButtonKey,
                onPressed: widget.onCollectRetryRequirements == null
                    ? null
                    : () {
                        if (_copied) {
                          setState(() => _copied = false);
                        }
                        widget.onCollectRetryRequirements!(
                          assembler.collectRetryRequirements(),
                        );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: _onAccent,
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(EditingBayTokens.cardRadius),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                icon: const Icon(Icons.playlist_add_check, size: 18),
                label: Text(_strings.assemblyCollectRetryButton),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: EditingBayTokens.minTouch,
                minHeight: EditingBayTokens.minTouch,
              ),
              child: OutlinedButton.icon(
                key: CrossDeviceChunkAssemblyStrip.copySummaryKey,
                onPressed: () => _copySummary(report),
                style: OutlinedButton.styleFrom(
                  backgroundColor: _surfaceRaised,
                  foregroundColor: _textPrimary,
                  side: BorderSide(color: _accentBlue),
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(EditingBayTokens.cardRadius),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                icon: const Icon(Icons.copy, size: 16),
                label: Text(_strings.assemblyCopySummary, style: const TextStyle(fontSize: 12)),
              ),
            ),
            if (_copied)
              Container(
                key: CrossDeviceChunkAssemblyStrip.copiedBadgeKey,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _accentGreen.withValues(alpha: 0.14),
                  borderRadius:
                      BorderRadius.circular(EditingBayTokens.cardRadius),
                  border:
                      Border.all(color: _accentGreen.withValues(alpha: 0.65)),
                ),
                child: Text(
                  _strings.assemblyCopiedSummary,
                  style: TextStyle(
                    color: _accentGreen,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _cardBg,
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: _borderColor),
          ),
          child: visibleChunks.isEmpty
              ? Container(
                  key: CrossDeviceChunkAssemblyStrip.filterEmptyKey,
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _surfaceRaised,
                    borderRadius:
                        BorderRadius.circular(EditingBayTokens.cardRadius),
                    border: Border.all(color: _borderColor),
                  ),
                  child: Text(
                    _strings.assemblyFilterEmpty,
                    style: TextStyle(color: _textSecondary, fontSize: 12),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final chunk in visibleChunks) _buildChunkRow(chunk),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildFilterButton({
    required Key key,
    required String label,
    required ChunkAssemblyFilter mode,
  }) {
    final selected = _filter == mode;
    return Semantics(
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
        ),
        child: OutlinedButton(
          key: key,
          onPressed: () => setState(() {
            _filter = mode;
            _copied = false;
          }),
          style: OutlinedButton.styleFrom(
            backgroundColor: selected ? _accent : _cardBg,
            foregroundColor: selected ? _onAccent : _textPrimary,
            side: BorderSide(color: selected ? _accent : _borderColor),
            minimumSize: const Size(
              EditingBayTokens.minTouch,
              EditingBayTokens.minTouch,
            ),
            shape: RoundedRectangleBorder(
              borderRadius:
                  BorderRadius.circular(EditingBayTokens.cardRadius),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          ),
          child: Text(label, style: TextStyle(fontSize: 12)),
        ),
      ),
    );
  }

  Widget _buildChunkRow(ComputeChunkArtifactRecord chunk) {
    final stateColor = switch (chunk.state) {
      ComputeChunkAssemblyState.completed => _accentGreen,
      ComputeChunkAssemblyState.failed => _accentRed,
      ComputeChunkAssemblyState.pending => _accentAmber,
    };
    final source = chunk.executedViaLocalFallback
        ? 'localFallback'
        : (chunk.producedByPeerId ?? 'unassigned');
    final detail = switch (chunk.state) {
      ComputeChunkAssemblyState.completed => 'digest=${chunk.artifactDigest ?? '-'}',
      ComputeChunkAssemblyState.failed => 'error=${chunk.failureReason ?? '-'}',
      ComputeChunkAssemblyState.pending => 'waiting',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            '#${chunk.chunkIndex} ${chunk.state.name}',
            style: TextStyle(
              color: stateColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '${chunk.jobId} [${chunk.startUs}, ${chunk.endUs}) us · '
            'src=$source · attempts=${chunk.attemptCount} · $detail',
            style: TextStyle(color: _textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
