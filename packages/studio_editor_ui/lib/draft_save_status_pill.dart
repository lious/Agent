import 'package:material_ui/material_ui.dart';

import 'draft_save_scheduler.dart';
import 'workbench_editing_bay_theme.dart';

/// Visual state of the in-page draft save status strip (剪映 / CapCut style:
/// silent autosave status, never a modal "save" dialog).
enum DraftSavePillState { idle, pending, saving, saved, error }

DraftSavePillState draftSavePillStateFor(DraftSaveStatus status) =>
    switch (status) {
      DraftSaveStatus.idle => DraftSavePillState.idle,
      DraftSaveStatus.dirty => DraftSavePillState.pending,
      DraftSaveStatus.saving => DraftSavePillState.saving,
      DraftSaveStatus.saved => DraftSavePillState.saved,
      DraftSaveStatus.error => DraftSavePillState.error,
    };

/// Maps the shell's human-readable save status text onto a pill state.
DraftSavePillState draftSavePillStateForText(String text) {
  if (text.contains('失败') ||
      text.contains('损坏') ||
      text.contains('不可用')) {
    return DraftSavePillState.error;
  }
  if (text.contains('正在保存')) return DraftSavePillState.saving;
  if (text.contains('未保存')) {
    return text == '尚未保存'
        ? DraftSavePillState.idle
        : DraftSavePillState.pending;
  }
  if (text.contains('已保存') || text.contains('已恢复')) {
    return DraftSavePillState.saved;
  }
  return DraftSavePillState.idle;
}

String formatDraftSavedClock(DateTime time) {
  final local = time.toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}

/// In-page, non-modal save status strip.
///
/// Shows 已保存 / 保存中 / 待保存 / 保存失败 plus the last successful save
/// time. The last save time is retained while a later save is pending or in
/// flight so the strip does not flicker between edits.
class DraftSaveStatusPill extends StatelessWidget {
  const DraftSaveStatusPill({
    super.key,
    required this.state,
    this.detail,
    this.lastSavedAt,
    this.onRetry,
  });

  final DraftSavePillState state;

  /// Optional original status text (kept for existing status assertions).
  final String? detail;
  final DateTime? lastSavedAt;

  /// Shown only in the error state; retries the save in place.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (state) {
      DraftSavePillState.idle => (
        '尚未保存',
        Icons.cloud_queue,
        EditingBayTokens.textSecondary,
      ),
      DraftSavePillState.pending => (
        '待保存',
        Icons.schedule,
        EditingBayTokens.statusWarn,
      ),
      DraftSavePillState.saving => (
        '保存中',
        Icons.sync,
        EditingBayTokens.statusInfo,
      ),
      DraftSavePillState.saved => (
        '已保存',
        Icons.cloud_done,
        EditingBayTokens.statusOk,
      ),
      DraftSavePillState.error => (
        '保存失败',
        Icons.error_outline,
        EditingBayTokens.statusError,
      ),
    };
    final saved = lastSavedAt;
    final detailText = detail;
    return Semantics(
      liveRegion: true,
      label: label,
      child: Container(
        key: const Key('draft-save-status-pill'),
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(EditingBayTokens.surface),
          border: Border(
            bottom: BorderSide(color: const Color(EditingBayTokens.hairline)),
          ),
        ),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 2,
          children: [
            Icon(icon, size: 16, color: Color(color)),
            Text(
              label,
              key: const Key('draft-save-status-label'),
              style: TextStyle(
                color: Color(color),
                fontWeight: FontWeight.w600,
              ),
            ),
            if (saved != null)
              Text(
                '上次保存 ${formatDraftSavedClock(saved)}',
                key: const Key('draft-save-last-saved'),
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              ),
            if (detailText != null && detailText.isNotEmpty)
              Text(
                detailText,
                key: const Key('draft-save-status'),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              ),
            if (state == DraftSavePillState.error && onRetry != null)
              TextButton(
                key: const Key('draft-save-retry'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    EditingBayTokens.minTouch,
                    EditingBayTokens.minTouch,
                  ),
                ),
                onPressed: onRetry,
                child: const Text('重试保存'),
              ),
          ],
        ),
      ),
    );
  }
}
