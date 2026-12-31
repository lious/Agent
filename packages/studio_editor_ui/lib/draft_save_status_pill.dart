import 'package:material_ui/material_ui.dart';

import 'draft_save_scheduler.dart';
import 'inspector_status_panels_i18n.dart';
import 'workbench_editing_bay_theme.dart';

/// Visual state of the in-page draft save status strip (CapCut style:
/// silent autosave status, never a modal "save" dialog).
enum DraftSavePillState { idle, pending, saving, saved, memoryOnly, error }

DraftSavePillState draftSavePillStateFor(DraftSaveStatus status) =>
    switch (status) {
      DraftSaveStatus.idle => DraftSavePillState.idle,
      DraftSaveStatus.dirty => DraftSavePillState.pending,
      DraftSaveStatus.saving => DraftSavePillState.saving,
      DraftSaveStatus.saved => DraftSavePillState.saved,
      DraftSaveStatus.memoryOnly => DraftSavePillState.memoryOnly,
      DraftSaveStatus.error => DraftSavePillState.error,
    };

/// Maps the shell's human-readable save status text onto a pill state.
DraftSavePillState draftSavePillStateForText(String text) {
  if (text.contains('仅保存在内存')) {
    return DraftSavePillState.memoryOnly;
  }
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
class DraftSaveStatusPill extends StatelessWidget {
  const DraftSaveStatusPill({
    super.key,
    required this.state,
    this.detail,
    this.lastSavedAt,
    this.portabilityNotice,
    this.onRetry,
  });

  final DraftSavePillState state;

  /// Optional original status text (kept for existing status assertions).
  final String? detail;
  final DateTime? lastSavedAt;

  /// Optional inline portability / uncollected-media notice.
  final String? portabilityNotice;

  /// Shown only in the error state; retries the save in place.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = InspectorStatusPanelsI18n.of(context);
    final (label, icon, color) = switch (state) {
      DraftSavePillState.idle => (
        i18n.draftPillIdle(),
        Icons.cloud_queue,
        palette.textSecondary,
      ),
      DraftSavePillState.pending => (
        i18n.draftPillPending(),
        Icons.schedule,
        palette.statusWarn,
      ),
      DraftSavePillState.saving => (
        i18n.draftPillSaving(),
        Icons.sync,
        palette.statusInfo,
      ),
      DraftSavePillState.saved => (
        i18n.draftPillSaved(),
        Icons.cloud_done,
        palette.statusOk,
      ),
      DraftSavePillState.memoryOnly => (
        i18n.draftPillMemoryOnly(),
        Icons.memory_outlined,
        palette.statusWarn,
      ),
      DraftSavePillState.error => (
        i18n.draftPillError(),
        Icons.error_outline,
        palette.statusError,
      ),
    };
    final saved = lastSavedAt;
    final detailText = detail;
    final notice = portabilityNotice;
    return Semantics(
      liveRegion: true,
      label: label,
      child: Container(
        key: const Key('draft-save-status-pill'),
        constraints: const BoxConstraints(minHeight: 32),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Color(palette.surface),
          border: Border(
            bottom: BorderSide(color: Color(palette.hairline)),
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
              Directionality(
                key: const Key('a45-draft-pill-technical-ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  '${i18n.draftLastSavedPrefix()} ${formatDraftSavedClock(saved)}',
                  key: const Key('draft-save-last-saved'),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ),
            if (detailText != null && detailText.isNotEmpty)
              Text(
                detailText,
                key: const Key('draft-save-status'),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              ),
            if (notice != null && notice.isNotEmpty)
              Text(
                notice,
                key: const Key('draft-save-portability-notice'),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(palette.statusWarn),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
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
                child: Text(i18n.draftRetrySave()),
              ),
          ],
        ),
      ),
    );
  }
}
