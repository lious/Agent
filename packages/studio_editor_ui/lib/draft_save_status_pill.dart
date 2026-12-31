import 'package:material_ui/material_ui.dart';

import 'draft_save_scheduler.dart';
import 'inspector_status_panels_i18n.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_task_pipeline_chrome_4panels_i18n.dart';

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
  return A51DraftSavePillStrings.stateForText(text);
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
            Directionality(
              key: const Key('a51_draft_save_pill_technical_ltr'),
              textDirection: TextDirection.ltr,
              child: Text(
                state.name,
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 10,
                ),
              ),
            ),
            if (saved != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                key: const Key('draft-save-last-saved'),
                children: [
                  Text(
                    '${i18n.draftLastSavedPrefix()} ',
                    style: TextStyle(
                      color: Color(palette.textSecondary),
                      fontSize: 12,
                    ),
                  ),
                  Directionality(
                    key: const Key('a45-draft-pill-technical-ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      formatDraftSavedClock(saved),
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            if (detailText != null && detailText.isNotEmpty)
              Text(
                A51DraftSavePillStrings.localizeDetailOrNotice(
                  resolveA51Locale(context),
                  detailText,
                ),
                key: const Key('draft-save-status'),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(palette.textSecondary),
                  fontSize: 12,
                ),
              ),
            if (notice != null && notice.isNotEmpty)
              Text(
                A51DraftSavePillStrings.localizeDetailOrNotice(
                  resolveA51Locale(context),
                  notice,
                ),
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
