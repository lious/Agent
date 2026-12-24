/// Inline Agent timeline plan approval diff & structured error card (Slice M1).
///
/// Aligns with CapCut/剪映 inline editing-bay aesthetics:
/// - Exclusively uses [EditingBayTokens] (zero hardcoded colors).
/// - All interactive controls meet >= 48x48dp touch targets.
/// - Zero modal dialogs; all previews, approval
///   diffs, structured errors, and `REVISION_CONFLICT` recovery stay inline.
/// - Pure Flutter/Dart Web-safe (`package:material_ui/material_ui.dart` only).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_document/studio_document.dart';

import 'workbench_editing_bay_theme.dart';

/// Deterministic `MM:SS.cc` formatter for non-negative rational seconds [Q].
String formatRationalTimecode(Q value) {
  final absNum = value.n.abs();
  final den = value.d;
  final totalCentiseconds =
      ((absNum * BigInt.from(100) + (den ~/ BigInt.two)) ~/ den).toInt();
  final minutes = totalCentiseconds ~/ 6000;
  final seconds = (totalCentiseconds % 6000) ~/ 100;
  final centis = totalCentiseconds % 100;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  final cc = centis.toString().padLeft(2, '0');
  return '$mm:$ss.$cc';
}

/// Signed duration delta formatter (`+MM:SS.cc`, `-MM:SS.cc`, or `00:00.00`).
String formatRationalDelta(Q delta) {
  if (delta.n == BigInt.zero) return '00:00.00';
  final sign = delta.n.isNegative ? '-' : '+';
  return '$sign${formatRationalTimecode(delta)}';
}

/// Inline card displaying an Agent [TimelineEditPlan] dry-run diff, approval
/// status, structured errors (including `REVISION_CONFLICT`), and inline
/// confirm / reject / re-preview / 1-step undo actions.
class AgentTimelinePlanApprovalCard extends StatelessWidget {
  const AgentTimelinePlanApprovalCard({
    super.key,
    required this.plan,
    required this.result,
    this.isBusy = false,
    this.isApplied = false,
    this.isRejected = false,
    this.isUndone = false,
    this.onConfirm,
    this.onReject,
    this.onReplan,
    this.onUndo,
  });

  final TimelineEditPlan plan;
  final TimelinePlanResult result;
  final bool isBusy;
  final bool isApplied;
  final bool isRejected;
  final bool isUndone;
  final VoidCallback? onConfirm;
  final VoidCallback? onReject;
  final VoidCallback? onReplan;
  final VoidCallback? onUndo;

  static const int _maxInlineEntities = 6;

  @override
  Widget build(BuildContext context) {
    final err = result.error;
    final isConflict = err?.code == revisionConflict;
    final diff = result.diff;

    final Color borderColor;
    if (isApplied && !isUndone) {
      borderColor = const Color(EditingBayTokens.statusOk);
    } else if (isConflict) {
      borderColor = const Color(EditingBayTokens.statusWarn);
    } else if (err != null) {
      borderColor = const Color(EditingBayTokens.statusError);
    } else if (result.approvalRequired && !isRejected) {
      borderColor = const Color(EditingBayTokens.accent);
    } else {
      borderColor = const Color(EditingBayTokens.hairline);
    }

    final (String statusLabel, Color statusColor) = _resolveStatusBadge(
      isConflict: isConflict,
      hasError: err != null,
    );

    final canConfirm =
        !isBusy && !isApplied && !isRejected && result.ok && onConfirm != null;
    final canReject = !isBusy && !isApplied && !isRejected && onReject != null;

    return Container(
      key: const Key('agent-diff-card'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                (plan.label != null && plan.label!.isNotEmpty) ? plan.label! : plan.planId,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Color(EditingBayTokens.textPrimary),
                ),
              ),
              _pill(statusLabel, statusColor),
              _pill(
                result.noDocumentChange
                    ? 'r${result.baseRevision}'
                    : 'r${result.baseRevision} → r${result.predictedRevision}',
                const Color(EditingBayTokens.statusInfo),
              ),
              _pill(
                '${plan.steps.length} 步',
                const Color(EditingBayTokens.textSecondary),
              ),
            ],
          ),
          if (diff != null) ...[
            const SizedBox(height: 10),
            _buildDiffSection(diff),
          ],
          if (err != null) ...[
            const SizedBox(height: 10),
            _buildErrorSection(err, isConflict: isConflict),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const Key('agent-diff-confirm'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: canConfirm ? onConfirm : null,
                icon: Icon(
                  isApplied ? Icons.check_circle : Icons.check_rounded,
                  size: 18,
                ),
                label: Text(
                  isApplied
                      ? (isUndone ? '已撤销' : '已应用')
                      : (result.approvalRequired ? '批准并应用到时间线' : '应用到时间线'),
                ),
              ),
              OutlinedButton.icon(
                key: const Key('agent-diff-reject'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: canReject ? onReject : null,
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(isRejected ? '已拒绝' : '拒绝提案'),
              ),
              if ((isConflict || (err != null && err.recoverable)) &&
                  onReplan != null)
                OutlinedButton.icon(
                  key: const Key('agent-diff-replan'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: isBusy ? null : onReplan,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('按最新修订重预览'),
                ),
              if (isApplied && !isUndone && onUndo != null)
                OutlinedButton.icon(
                  key: const Key('agent-diff-undo'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      EditingBayTokens.minTouch,
                      EditingBayTokens.minTouch,
                    ),
                  ),
                  onPressed: isBusy ? null : onUndo,
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('一步撤销'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  (String, Color) _resolveStatusBadge({
    required bool isConflict,
    required bool hasError,
  }) {
    if (isUndone) {
      return ('已撤销', const Color(EditingBayTokens.statusInfo));
    }
    if (isApplied) {
      return ('已应用', const Color(EditingBayTokens.statusOk));
    }
    if (isRejected) {
      return ('已拒绝', const Color(EditingBayTokens.textSecondary));
    }
    if (isConflict) {
      return ('版本冲突', const Color(EditingBayTokens.statusWarn));
    }
    if (hasError) {
      return ('校验失败', const Color(EditingBayTokens.statusError));
    }
    if (result.approvalRequired) {
      return ('需确认审批', const Color(EditingBayTokens.statusWarn));
    }
    return ('预演通过', const Color(EditingBayTokens.statusOk));
  }

  Widget _buildDiffSection(TimelinePlanDiff diff) {
    final entities = <(String, Color, TimelineEntityDiff)>[
      for (final e in diff.added)
        ('+新增', const Color(EditingBayTokens.statusOk), e),
      for (final e in diff.modified)
        ('~修改', const Color(EditingBayTokens.statusInfo), e),
      for (final e in diff.removed)
        ('-移除', const Color(EditingBayTokens.statusWarn), e),
    ];
    final shownEntities = entities.take(_maxInlineEntities).toList();
    final overflowCount = entities.length - shownEntities.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            diff.summary.isNotEmpty
                ? diff.summary
                : (diff.noDocumentChange ? '本次预演无时间线文档变更' : '时间线变更预演完成'),
            key: const Key('agent-diff-summary'),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(EditingBayTokens.textPrimary),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            key: const Key('agent-diff-tracks'),
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                '受影响轨道：',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
              if (diff.affectedTrackIds.isEmpty)
                _pill('无轨道变动', const Color(EditingBayTokens.textSecondary))
              else
                for (final tid in diff.affectedTrackIds)
                  _pill(tid, const Color(EditingBayTokens.accent)),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            key: const Key('agent-diff-range'),
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                diff.affectedRange != null
                    ? '时间范围：${formatRationalTimecode(diff.affectedRange!.start)} – ${formatRationalTimecode(diff.affectedRange!.end)}'
                    : '时间范围：无局部区间',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
              Text(
                '总时长：${formatRationalTimecode(diff.durationBefore)} → ${formatRationalTimecode(diff.durationAfter)} (${formatRationalDelta(diff.durationDelta)})',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
            ],
          ),
          if (shownEntities.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _pill('新增 ${diff.added.length}', const Color(EditingBayTokens.statusOk)),
                _pill('修改 ${diff.modified.length}', const Color(EditingBayTokens.statusInfo)),
                _pill('移除 ${diff.removed.length}', const Color(EditingBayTokens.statusWarn)),
              ],
            ),
            const SizedBox(height: 6),
            for (final (tag, color, entity) in shownEntities)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$tag ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${entity.entityType} ${entity.entityId}${entity.trackId != null ? ' · ${entity.trackId}' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(EditingBayTokens.textPrimary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (overflowCount > 0)
              Text(
                '其余 $overflowCount 项实体变更已折叠',
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorSection(
    TimelineRouteError err, {
    required bool isConflict,
  }) {
    final accent = isConflict
        ? const Color(EditingBayTokens.statusWarn)
        : const Color(EditingBayTokens.statusError);
    return Container(
      key: const Key('agent-structured-error'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isConflict) ...[
            Container(
              key: const Key('agent-revision-conflict-banner'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surface),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: const Color(EditingBayTokens.statusWarn),
                ),
              ),
              child: Text(
                '时间线在预演后已被手动修改（当前最新修订：${err.currentRevision != null ? 'r${err.currentRevision}' : '已更新'}），为保护你的编辑已中止写入。请按最新修订重新预演后再确认。',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayTokens.statusWarn),
                ),
              ),
            ),
          ],
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                key: const Key('agent-error-code'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surface),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: accent),
                ),
                child: Text(
                  err.code,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              if (err.stepId != null && err.stepId!.isNotEmpty)
                _pill('步骤 ${err.stepId}', const Color(EditingBayTokens.textSecondary)),
              if (err.path.isNotEmpty)
                _pill(err.path, const Color(EditingBayTokens.statusInfo)),
              if (err.currentRevision != null)
                _pill('最新 r${err.currentRevision}', const Color(EditingBayTokens.statusWarn)),
              _pill(
                err.recoverable ? '可恢复' : '不可自动恢复',
                err.recoverable
                    ? const Color(EditingBayTokens.statusWarn)
                    : const Color(EditingBayTokens.statusError),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            err.message,
            style: const TextStyle(
              fontSize: 13,
              color: Color(EditingBayTokens.textPrimary),
            ),
          ),
          if (err.hint != null && err.hint!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '建议：${err.hint}',
              style: const TextStyle(
                fontSize: 12,
                color: Color(EditingBayTokens.textSecondary),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
