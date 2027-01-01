/// Main-workbench UI for PEC ②-c2-a nested compound editing.
/// Web-safe: package:material_ui/material_ui.dart only, dynamic EditingBayPalette,
/// 5-locale WorkbenchLocaleScope + RTL chrome / LTR time & technical IDs.
library;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'closed_items_entry_shell.dart';
import 'nested_compound_editor_i18n.dart';
import 'nested_inner_timeline_view.dart';
import 'professional_nle_adapter.dart';
import 'studio_platform_ux.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';
import 'workbench_session.dart';
import 'workbench_visual_language.dart';

/// Inline root timeline bar shown only when a single root compound clip is selected.
class NestedRootEntryBar extends StatelessWidget {
  const NestedRootEntryBar({
    super.key,
    required this.session,
    required this.profile,
  });

  final DesktopWorkbenchSession session;
  final StudioPlatformUxProfile profile;

  @override
  Widget build(BuildContext context) {
    final selected = session.selected.toList(growable: false);
    if (selected.length != 1) return const SizedBox.shrink();
    final clip = selected.first;
    if (!session.professional.isRootCompoundClip(clip.id)) {
      return const SizedBox.shrink();
    }
    final palette = EditingBayPalette.of(context);
    final dir = NestedCompoundEditorI18n.chromeDirectionOf(context);
    final enabled = session.professional.isRootCompoundClipEnabled(clip.id);
    final minTouch = profile.kind == StudioPlatformUxKind.mobileCompact
        ? minTouchLogicalPx
        : 36.0;

    final screen = MediaQuery.sizeOf(context);
    final compactLandscape =
        profile.kind == StudioPlatformUxKind.mobileCompact &&
        screen.width > screen.height &&
        screen.height < 500;
    return Directionality(
      textDirection: dir,
      child: Material(
        key: const Key('nested-root-entry-bar'),
        color: palette.surfaceRaisedColor,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: compactLandscape ? 0 : 4),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.hairlineColor)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: minTouch,
                    minHeight: minTouch,
                  ),
                  child: FilledButton.icon(
                    key: const Key('nested-root-enter'),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accentColor,
                      foregroundColor: palette.onAccentColor,
                      minimumSize: Size(minTouch, minTouch),
                    ),
                    onPressed: () =>
                        session.professional.enterNestedEditor(clip.id),
                    icon: const Icon(Icons.layers_outlined, size: 16),
                    label: Text(
                      NestedCompoundEditorI18n.tr(
                        context,
                        NestedCompoundEditorTextKey.enterCompound,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: minTouch,
                    minHeight: minTouch,
                  ),
                  child: OutlinedButton.icon(
                    key: const Key('nested-root-toggle'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: enabled
                          ? palette.textPrimaryColor
                          : palette.disabledColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: Size(minTouch, minTouch),
                    ),
                    onPressed: () => session.professional
                        .setRootCompoundClipEnabled(clip.id, !enabled),
                    icon: Icon(
                      enabled ? Icons.visibility : Icons.visibility_off,
                      size: 16,
                    ),
                    label: Text(
                      NestedCompoundEditorI18n.tr(
                        context,
                        enabled
                            ? NestedCompoundEditorTextKey.disable
                            : NestedCompoundEditorTextKey.enable,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  NestedCompoundEditorI18n.tr(
                    context,
                    enabled
                        ? NestedCompoundEditorTextKey.enabledStatus
                        : NestedCompoundEditorTextKey.disabledStatus,
                  ),
                  style: TextStyle(
                    color: enabled
                        ? palette.textSecondaryColor
                        : Color(palette.statusWarn),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline notice replacing root [ProfessionalInspector] while inside a compound clip.
class NestedInspectorRedirectNotice extends StatelessWidget {
  const NestedInspectorRedirectNotice({
    super.key,
    required this.session,
    required this.profile,
  });

  final DesktopWorkbenchSession session;
  final StudioPlatformUxProfile profile;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final dir = NestedCompoundEditorI18n.chromeDirectionOf(context);
    final minTouch = profile.kind == StudioPlatformUxKind.mobileCompact
        ? minTouchLogicalPx
        : 40.0;
    return Directionality(
      textDirection: dir,
      child: Material(
        key: const Key('nested-inspector-redirect'),
        color: palette.surfaceColor,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                NestedCompoundEditorI18n.tr(
                  context,
                  NestedCompoundEditorTextKey.inspectorRedirectNotice,
                ),
                style: TextStyle(color: palette.textPrimaryColor, fontSize: 13),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: minTouch,
                  minHeight: minTouch,
                ),
                child: FilledButton(
                  key: const Key('nested-inspector-return-main'),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    foregroundColor: palette.onAccentColor,
                    minimumSize: Size(minTouch, minTouch),
                  ),
                  onPressed: () =>
                      session.professional.returnNestedEditorTo(0),
                  child: Text(
                    NestedCompoundEditorI18n.tr(
                      context,
                      NestedCompoundEditorTextKey.returnToMainTimeline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full in-place nested compound timeline editor mounted in [_TimelineDock].
class NestedCompoundEditorView extends StatefulWidget {
  const NestedCompoundEditorView({
    super.key,
    required this.session,
    required this.profile,
  });

  final DesktopWorkbenchSession session;
  final StudioPlatformUxProfile profile;

  @override
  State<NestedCompoundEditorView> createState() =>
      _NestedCompoundEditorViewState();
}

class _NestedCompoundEditorViewState extends State<NestedCompoundEditorView> {
  final NestedInnerTimelineLink _innerTimelineLink = NestedInnerTimelineLink();
  final TextEditingController _timeController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  String? _nameBoundClipId;
  String? _nameOriginal;

  // Passive double-tap state for inner compound clip rows.
  String? _lastTapClipId;
  Duration? _lastTapTime;
  Offset? _lastTapPos;
  PointerDeviceKind? _lastTapKind;
  final Map<int, Offset> _activeRowDownPos = <int, Offset>{};

  DesktopWorkbenchSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _session.professional.nestedEditorState.cancelActiveRename = _cancelRename;
  }

  @override
  void didUpdateWidget(covariant NestedCompoundEditorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _session.professional.nestedEditorState.cancelActiveRename = _cancelRename;
  }

  @override
  void dispose() {
    if (_session.professional.nestedEditorState.cancelActiveRename ==
        _cancelRename) {
      _session.professional.nestedEditorState.cancelActiveRename = null;
    }
    _timeController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  bool _cancelRename() {
    if (_nameBoundClipId == null) return false;
    final orig = _nameOriginal ?? '';
    if (_nameController.text == orig) return false;
    setState(() {
      _nameController.text = orig;
    });
    _session.professional.clearNestedEditorFeedback();
    return true;
  }

  void _syncNameController(NestedEditorClipRow? selectedRow) {
    if (selectedRow == null) {
      if (_nameBoundClipId != null) {
        _nameBoundClipId = null;
        _nameOriginal = null;
        _nameController.clear();
      }
      return;
    }
    if (_nameBoundClipId != selectedRow.id || _nameOriginal != selectedRow.name) {
      final hadUncommittedDraft =
          _nameBoundClipId == selectedRow.id &&
          _nameOriginal != null &&
          _nameController.text != _nameOriginal;
      _nameBoundClipId = selectedRow.id;
      _nameOriginal = selectedRow.name;
      if (!hadUncommittedDraft) {
        _nameController.text = selectedRow.name;
      }
    }
  }

  void _handleRowPointerDown(PointerDownEvent e) {
    _activeRowDownPos[e.pointer] = e.position;
  }

  void _handleRowPointerCancel(PointerCancelEvent e) {
    _activeRowDownPos.remove(e.pointer);
    _lastTapClipId = null;
  }

  void _handleRowPointerUp(PointerUpEvent e, NestedEditorClipRow row) {
    final down = _activeRowDownPos.remove(e.pointer);
    if (!row.isCompound || down == null) return;
    if ((e.position - down).distance > kTouchSlop) {
      _lastTapClipId = null;
      return;
    }
    final prevId = _lastTapClipId;
    final prevTime = _lastTapTime;
    final prevPos = _lastTapPos;
    final prevKind = _lastTapKind;
    if (prevId == row.id &&
        prevTime != null &&
        prevPos != null &&
        prevKind == e.kind &&
        (e.timeStamp - prevTime) <= kDoubleTapTimeout &&
        (e.position - prevPos).distance <= kDoubleTapSlop) {
      _lastTapClipId = null;
      _lastTapTime = null;
      _lastTapPos = null;
      _lastTapKind = null;
      _session.professional.enterNestedEditor(row.id);
      return;
    }
    _lastTapClipId = row.id;
    _lastTapTime = e.timeStamp;
    _lastTapPos = e.position;
    _lastTapKind = e.kind;
  }

  @override
  Widget build(BuildContext context) {
    final pro = _session.professional;
    final st = pro.nestedEditorState;
    if (!st.isActive) return const SizedBox.shrink();

    final palette = EditingBayPalette.of(context);
    final dir = NestedCompoundEditorI18n.chromeDirectionOf(context);
    final platform = ClosedItemsPlatformX.fromProfile(widget.profile);
    final minTouch = widget.profile.kind == StudioPlatformUxKind.mobileCompact
        ? minTouchLogicalPx
        : 36.0;

    final rootLabel = NestedCompoundEditorI18n.tr(
      context,
      NestedCompoundEditorTextKey.mainTimeline,
    );
    final fallbackCompound = NestedCompoundEditorI18n.tr(
      context,
      NestedCompoundEditorTextKey.compoundClip,
    );
    final stepLabels = pro.nestedEditorBreadcrumbLabels(fallbackCompound);
    final crumbLabels = <String>[rootLabel, ...stepLabels];

    final rows = pro.nestedEditorCurrentClipRows();
    final selectedRow = st.selectedClipId == null
        ? null
        : rows.where((r) => r.id == st.selectedClipId).firstOrNull;
    _syncNameController(selectedRow);

    final win = pro.nestedEditorVisibleWindow;
    final rootQ = doc.Q.of(_session.playheadUs, 1000000);
    final localQ = pro.nestedEditorLocalTimeForRoot(rootQ) ?? doc.Q.of(0);
    final inRange = pro.isNestedEditorPlayheadInRange;
    final containerEnabled = pro.isNestedEditorCurrentContainerEnabled;
    final anyAncestorDisabled = pro.isNestedEditorAnyAncestorDisabled;
    final isShared = pro.isNestedEditorSharedInstance;
    final lastStep = st.path.last;

    final breadcrumbs = NestedEditorBreadcrumbs(
      labels: crumbLabels,
      currentIndex: crumbLabels.length - 1,
      backTooltip: NestedCompoundEditorI18n.tr(
        context,
        NestedCompoundEditorTextKey.backToParent,
      ),
      chromeDirection: dir,
      minTouchTarget: minTouch,
      onSelectDepth: pro.returnNestedEditorTo,
      onBack: () => pro.returnNestedEditorTo(st.path.length - 1),
      trailingActions: [
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: minTouch, minHeight: minTouch),
          child: TextButton.icon(
            key: const Key('nested-editor-undo'),
            style: TextButton.styleFrom(
              foregroundColor: _session.canUndoActiveScope
                  ? palette.textPrimaryColor
                  : palette.disabledColor,
              minimumSize: Size(minTouch, minTouch),
            ),
            onPressed: _session.canUndoActiveScope
                ? _session.undoActiveScope
                : null,
            icon: const Icon(Icons.undo, size: 16),
            label: Text(
              NestedCompoundEditorI18n.tr(
                context,
                NestedCompoundEditorTextKey.undo,
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: minTouch, minHeight: minTouch),
          child: TextButton.icon(
            key: const Key('nested-editor-redo'),
            style: TextButton.styleFrom(
              foregroundColor: _session.canRedoActiveScope
                  ? palette.textPrimaryColor
                  : palette.disabledColor,
              minimumSize: Size(minTouch, minTouch),
            ),
            onPressed: _session.canRedoActiveScope
                ? _session.redoActiveScope
                : null,
            icon: const Icon(Icons.redo, size: 16),
            label: Text(
              NestedCompoundEditorI18n.tr(
                context,
                NestedCompoundEditorTextKey.redo,
              ),
            ),
          ),
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: minTouch, minHeight: minTouch),
          child: OutlinedButton.icon(
            key: const Key('nested-editor-current-toggle'),
            style: OutlinedButton.styleFrom(
              foregroundColor: containerEnabled
                  ? palette.textPrimaryColor
                  : palette.disabledColor,
              side: BorderSide(color: palette.hairlineColor),
              minimumSize: Size(minTouch, minTouch),
            ),
            onPressed: () =>
                pro.setNestedEditorCurrentContainerEnabled(!containerEnabled),
            icon: Icon(
              containerEnabled ? Icons.visibility : Icons.visibility_off,
              size: 16,
            ),
            label: Text(
              NestedCompoundEditorI18n.tr(
                context,
                containerEnabled
                    ? NestedCompoundEditorTextKey.disable
                    : NestedCompoundEditorTextKey.enable,
              ),
            ),
          ),
        ),
      ],
    );

    final surface = NestedTimelineBreadcrumbSurface(
      editable: breadcrumbs,
      platform: platform,
      onReturn: () => pro.returnNestedEditorTo(st.path.length - 1),
      child: Directionality(
        textDirection: dir,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // Always-mounted pure technical LTR identifier guard.
            Row(
              children: [
                WorkbenchLtrMedia(
                  child: Text(
                    '${lastStep.childSequenceId}@${lastStep.pinnedVersion}',
                    key: const Key('nested-editor-technical-ltr'),
                    style: TextStyle(
                      color: palette.textSecondaryColor,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    NestedCompoundEditorI18n.tr(
                      context,
                      NestedCompoundEditorTextKey.localTime,
                      {'time': formatNestedSeconds(localQ)},
                    ),
                    style: TextStyle(
                      color: palette.textPrimaryColor,
                      fontSize: 12,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    NestedCompoundEditorI18n.tr(
                      context,
                      NestedCompoundEditorTextKey.mainTime,
                      {'time': formatNestedSeconds(rootQ)},
                    ),
                    style: TextStyle(
                      color: palette.textSecondaryColor,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            if (anyAncestorDisabled)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  NestedCompoundEditorI18n.tr(
                    context,
                    NestedCompoundEditorTextKey.disabledAncestorNotice,
                  ),
                  style: TextStyle(
                    color: Color(palette.statusWarn),
                    fontSize: 12,
                  ),
                ),
              ),
            if (isShared)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  NestedCompoundEditorI18n.tr(
                    context,
                    NestedCompoundEditorTextKey.sharedInstanceNotice,
                  ),
                  style: TextStyle(
                    color: palette.textSecondaryColor,
                    fontSize: 12,
                  ),
                ),
              ),
            if (!inRange)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      NestedCompoundEditorI18n.tr(
                        context,
                        NestedCompoundEditorTextKey.playheadOutOfRange,
                      ),
                      key: const Key('nested-editor-out-of-range'),
                      style: TextStyle(
                        color: Color(palette.statusWarn),
                        fontSize: 12,
                      ),
                    ),
                    TextButton(
                      key: const Key('nested-editor-jump-start'),
                      style: TextButton.styleFrom(
                        foregroundColor: palette.accentColor,
                        minimumSize: Size(minTouch, minTouch),
                      ),
                      onPressed: pro.jumpNestedEditorToStart,
                      child: Text(
                        NestedCompoundEditorI18n.tr(
                          context,
                          NestedCompoundEditorTextKey.jumpToCompoundStart,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (st.noticeKey != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  NestedCompoundEditorI18n.tr(context, st.noticeKey!),
                  key: const Key('nested-editor-notice'),
                  style: TextStyle(
                    color: Color(palette.statusWarn),
                    fontSize: 12,
                  ),
                ),
              ),
            if (st.errorKey != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Semantics(
                  hint: st.errorCode,
                  child: Text(
                    NestedCompoundEditorI18n.tr(context, st.errorKey!),
                    key: const Key('nested-editor-error'),
                    style: TextStyle(
                      color: Color(palette.statusError),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            if (win != null) ...[
              const SizedBox(height: 6),
              WorkbenchLtrMedia(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: palette.accentColor,
                        inactiveTrackColor: palette.hairlineColor,
                        thumbColor: palette.accentColor,
                      ),
                      child: Slider(
                        key: const Key('nested-editor-time-slider'),
                        min: win.localStartUs.toDouble(),
                        max: win.localMaxSliderUs > win.localStartUs
                            ? win.localMaxSliderUs.toDouble()
                            : (win.localStartUs + 1).toDouble(),
                        value: _qToNearestUsClamped(
                          localQ,
                          win.localStartUs,
                          win.localMaxSliderUs,
                        ).toDouble(),
                        onChanged: (v) {
                          pro.seekNestedEditor(doc.Q.of(v.round(), 1000000));
                        },
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: 110,
                          child: TextField(
                            key: const Key('nested-editor-time-input'),
                            controller: _timeController,
                            style: TextStyle(
                              color: palette.textPrimaryColor,
                              fontSize: 12,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: '0.000',
                              hintStyle: TextStyle(
                                color: palette.textSecondaryColor,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: palette.hairlineColor,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: palette.focusRingColor,
                                ),
                              ),
                            ),
                            onSubmitted: pro.seekNestedEditorFromInput,
                          ),
                        ),
                        FilledButton(
                          key: const Key('nested-editor-time-apply'),
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accentColor,
                            foregroundColor: palette.onAccentColor,
                            minimumSize: Size(minTouch, minTouch),
                          ),
                          onPressed: () =>
                              pro.seekNestedEditorFromInput(_timeController.text),
                          child: Text(
                            NestedCompoundEditorI18n.tr(
                              context,
                              NestedCompoundEditorTextKey.apply,
                            ),
                          ),
                        ),
                        OutlinedButton(
                          key: const Key('nested-editor-frame-prev'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.textPrimaryColor,
                            side: BorderSide(color: palette.hairlineColor),
                            minimumSize: Size(minTouch, minTouch),
                          ),
                          onPressed: () => pro.stepNestedEditorFrame(-1),
                          child: Text(
                            NestedCompoundEditorI18n.tr(
                              context,
                              NestedCompoundEditorTextKey.prevFrame,
                            ),
                          ),
                        ),
                        OutlinedButton(
                          key: const Key('nested-editor-frame-next'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: palette.textPrimaryColor,
                            side: BorderSide(color: palette.hairlineColor),
                            minimumSize: Size(minTouch, minTouch),
                          ),
                          onPressed: () => pro.stepNestedEditorFrame(1),
                          child: Text(
                            NestedCompoundEditorI18n.tr(
                              context,
                              NestedCompoundEditorTextKey.nextFrame,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            NestedInnerTimeline(
              key: const ValueKey('nested-inner-timeline-host'),
              session: _session,
              touch: widget.profile.kind == StudioPlatformUxKind.mobileCompact,
              preciseLink: _innerTimelineLink,
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  NestedCompoundEditorI18n.tr(
                    context,
                    NestedCompoundEditorTextKey.emptySequence,
                  ),
                  style: TextStyle(color: palette.textSecondaryColor),
                ),
              )
            else
              for (final row in rows)
                _buildClipRow(
                  context,
                  row: row,
                  selected: row.id == st.selectedClipId,
                  palette: palette,
                  minTouch: minTouch,
                ),
            const SizedBox(height: 4),
            NestedInnerPrecisePanel(
              key: const ValueKey('nested-inner-precise-host'),
              link: _innerTimelineLink,
            ),
            if (selectedRow != null) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('nested-editor-inspector'),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: palette.surfaceRaisedColor,
                  border: Border.all(color: palette.hairlineColor),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 200,
                      child: TextField(
                        key: const Key('nested-editor-name-input'),
                        controller: _nameController,
                        style: TextStyle(
                          color: palette.textPrimaryColor,
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: NestedCompoundEditorI18n.tr(
                            context,
                            NestedCompoundEditorTextKey.nameLabel,
                          ),
                          labelStyle: TextStyle(
                            color: palette.textSecondaryColor,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderSide: BorderSide(color: palette.hairlineColor),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderSide: BorderSide(
                              color: palette.focusRingColor,
                            ),
                          ),
                        ),
                        onSubmitted: (v) =>
                            pro.renameNestedEditorClip(selectedRow.id, v),
                      ),
                    ),
                    FilledButton(
                      key: const Key('nested-editor-name-apply'),
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accentColor,
                        foregroundColor: palette.onAccentColor,
                        minimumSize: Size(minTouch, minTouch),
                      ),
                      onPressed: () => pro.renameNestedEditorClip(
                        selectedRow.id,
                        _nameController.text,
                      ),
                      child: Text(
                        NestedCompoundEditorI18n.tr(
                          context,
                          NestedCompoundEditorTextKey.apply,
                        ),
                      ),
                    ),
                    OutlinedButton(
                      key: const Key('nested-editor-name-cancel'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.textPrimaryColor,
                        side: BorderSide(color: palette.hairlineColor),
                        minimumSize: Size(minTouch, minTouch),
                      ),
                      onPressed: _cancelRename,
                      child: Text(
                        NestedCompoundEditorI18n.tr(
                          context,
                          NestedCompoundEditorTextKey.cancel,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          ),
        ),
      ),
    );
    // The existing mobile landscape dock can be shorter than the breadcrumb
    // bar. Keep the dock's own allocation, but let the whole editor scroll.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.hasBoundedHeight && constraints.maxHeight < 180) {
          final screenHeight = MediaQuery.sizeOf(context).height;
          final editorHeight = screenHeight > 320 ? screenHeight : 320.0;
          return SingleChildScrollView(
            key: const Key('nested-editor-compact-scroll'),
            primary: false,
            child: SizedBox(height: editorHeight, child: surface),
          );
        }
        return surface;
      },
    );
  }

  int _qToNearestUsClamped(doc.Q q, int minUs, int maxUs) {
    final v = ((q.n * BigInt.from(1000000)) ~/ q.d).toInt();
    if (v < minUs) return minUs;
    if (v > maxUs) return maxUs;
    return v;
  }

  Widget _buildClipRow(
    BuildContext context, {
    required NestedEditorClipRow row,
    required bool selected,
    required EditingBayPalette palette,
    required double minTouch,
  }) {
    final pro = _session.professional;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Focus(
        onKeyEvent: (_, event) {
          if (event is KeyDownEvent &&
              event.logicalKey == LogicalKeyboardKey.enter &&
              row.isCompound) {
            pro.enterNestedEditor(row.id);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? palette.surfaceRaisedColor
                : palette.canvasColor,
            border: Border.all(
              color: selected
                  ? palette.accentColor
                  : palette.hairlineColor,
            ),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              Expanded(
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: _handleRowPointerDown,
                  onPointerUp: (e) => _handleRowPointerUp(e, row),
                  onPointerCancel: _handleRowPointerCancel,
                  child: InkWell(
                    key: Key('nested-editor-clip-${row.id}'),
                    onTap: () => pro.selectNestedEditorClip(row.id),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: row.enabled
                                ? palette.textPrimaryColor
                                : palette.disabledColor,
                            fontWeight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            WorkbenchLtrMedia(
                              child: Text(
                                '${row.trackName} · ${formatNestedSeconds(row.start)}–${formatNestedSeconds(row.start + row.duration)}',
                                style: TextStyle(
                                  color: palette.textSecondaryColor,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            if (!row.enabled)
                              Text(
                                NestedCompoundEditorI18n.tr(
                                  context,
                                  NestedCompoundEditorTextKey.disabledStatus,
                                ),
                                style: TextStyle(
                                  color: Color(palette.statusWarn),
                                  fontSize: 11,
                                ),
                              ),
                            if (row.isAdjustmentLayer)
                              Text(
                                NestedCompoundEditorI18n.tr(
                                  context,
                                  NestedCompoundEditorTextKey.adjustmentLayer,
                                ),
                                style: TextStyle(
                                  color: palette.accentColor,
                                  fontSize: 11,
                                ),
                              ),
                            if (row.outsideParentWindow)
                              Text(
                                NestedCompoundEditorI18n.tr(
                                  context,
                                  NestedCompoundEditorTextKey.outOfParentRange,
                                ),
                                style: TextStyle(
                                  color: palette.textSecondaryColor,
                                  fontSize: 11,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
                  if (row.isCompound)
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: minTouch,
                        minHeight: minTouch,
                      ),
                      child: TextButton(
                        key: Key('nested-editor-enter-${row.id}'),
                        style: TextButton.styleFrom(
                          foregroundColor: palette.accentColor,
                          minimumSize: Size(minTouch, minTouch),
                        ),
                        onPressed: () => pro.enterNestedEditor(row.id),
                        child: Text(
                          NestedCompoundEditorI18n.tr(
                            context,
                            NestedCompoundEditorTextKey.enterCompound,
                          ),
                        ),
                      ),
                    ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: minTouch,
                      minHeight: minTouch,
                    ),
                    child: IconButton(
                      key: Key('nested-editor-toggle-${row.id}'),
                      tooltip: NestedCompoundEditorI18n.tr(
                        context,
                        row.enabled
                            ? NestedCompoundEditorTextKey.disable
                            : NestedCompoundEditorTextKey.enable,
                      ),
                      constraints: BoxConstraints(
                        minWidth: minTouch,
                        minHeight: minTouch,
                      ),
                      icon: Icon(
                        row.enabled ? Icons.visibility : Icons.visibility_off,
                        color: row.enabled
                            ? palette.textPrimaryColor
                            : palette.disabledColor,
                        size: 18,
                      ),
                      onPressed: () =>
                          pro.setNestedEditorClipEnabled(row.id, !row.enabled),
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }
}
