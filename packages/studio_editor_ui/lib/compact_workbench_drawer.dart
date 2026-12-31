// P1-4 UI Batch 31 (2026-12-19) & Slice X1 (2026-12-25):
// CapCut-aligned mobile bottom category toolbar, portrait/landscape adaptation,
// and inline non-modal inspector drawer.
// Pure Flutter/Dart, EditingBayTokens, >= 48x48dp touch targets, zero popups.
import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';
import 'workbench_task_pipeline_chrome_4panels_i18n.dart';
import 'workbench_theme_switcher_panel.dart';

/// CapCut-aligned mobile bottom toolbar categories.
String compactBottomCategoryLabel(
  BuildContext context,
  CompactBottomCategory category,
) {
  return switch (category) {
    CompactBottomCategory.edit => workbenchTr(context, 'compact.edit'),
    CompactBottomCategory.audio => workbenchTr(context, 'compact.audio'),
    CompactBottomCategory.text => workbenchTr(context, 'compact.text'),
    CompactBottomCategory.sticker => workbenchTr(context, 'compact.sticker'),
    CompactBottomCategory.effects => workbenchTr(context, 'compact.effects'),
    CompactBottomCategory.transitions => workbenchTr(
      context,
      'compact.transitions',
    ),
  };
}

enum CompactBottomCategory {
  edit('edit', Icons.content_cut),
  audio('audio', Icons.graphic_eq),
  text('text', Icons.subtitles),
  sticker('sticker', Icons.auto_awesome_mosaic),
  effects('effects', Icons.auto_fix_high),
  transitions('transitions', Icons.compare);

  const CompactBottomCategory(this.id, this.icon);

  final String id;
  final IconData icon;

  String get label => A51CompactDrawerStrings.categoryLabelZh(id);

  String get keyName => 'compact-bottom-cat-$id';
}

class CompactWorkbenchBottomBar extends StatelessWidget {
  const CompactWorkbenchBottomBar({
    super.key,
    required this.inspectorOpen,
    required this.onToggleInspector,
    required this.onOpenExport,
    required this.onOpenSettings,
    this.selectedCategory,
    this.onSelectCategory,
    this.landscapeCompact = false,
  });

  final bool inspectorOpen;
  final VoidCallback onToggleInspector;
  final VoidCallback onOpenExport;
  final VoidCallback onOpenSettings;
  final CompactBottomCategory? selectedCategory;
  final ValueChanged<CompactBottomCategory>? onSelectCategory;
  final bool landscapeCompact;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return Material(
      color: palette.surfaceRaisedColor,
      child: Container(
        key: const Key('compact-workbench-bottom-bar'),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: palette.hairlineColor),
          ),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: 6,
          vertical: landscapeCompact ? 1 : 2,
        ),
        child: SingleChildScrollView(
          key: const Key('compact-bottom-category-scroll'),
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final category in CompactBottomCategory.values)
                _BottomAction(
                  buttonKey: Key(category.keyName),
                  icon: category.icon,
                  label: compactBottomCategoryLabel(context, category),
                  active: inspectorOpen && selectedCategory == category,
                  stacked: !landscapeCompact,
                  onPressed: () {
                    final handler = onSelectCategory;
                    if (handler != null) {
                      handler(category);
                    } else {
                      onToggleInspector();
                    }
                  },
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SizedBox(
                  width: 1,
                  height: landscapeCompact ? 24 : 30,
                  child: ColoredBox(
                    color: palette.hairlineColor,
                  ),
                ),
              ),
              _BottomAction(
                buttonKey: const Key('compact-bottom-inspector-drawer-btn'),
                icon: Icons.tune,
                label: workbenchTr(context, 'wb.inspector'),
                active: inspectorOpen && selectedCategory == null,
                stacked: !landscapeCompact,
                onPressed: onToggleInspector,
              ),
              _BottomAction(
                buttonKey: const Key('compact-bottom-export-btn'),
                icon: Icons.ios_share,
                label: workbenchTr(context, 'edit.export'),
                active: false,
                stacked: !landscapeCompact,
                onPressed: onOpenExport,
              ),
              _BottomAction(
                buttonKey: const Key('compact-bottom-settings-btn'),
                icon: Icons.settings,
                label: workbenchTr(context, 'common.settings'),
                active: false,
                stacked: !landscapeCompact,
                onPressed: onOpenSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.stacked,
    required this.onPressed,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final bool stacked;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final fg = active ? palette.accentColor : palette.textPrimaryColor;
    if (stacked) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 54, minHeight: 50),
        child: TextButton(
          key: buttonKey,
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: fg,
            minimumSize: const Size(54, 50),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: EditingBayTokens.iconSize, color: fg),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 11,
                  fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      child: TextButton.icon(
        key: buttonKey,
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: fg,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        icon: Icon(icon, size: EditingBayTokens.iconSize, color: fg),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: fg,
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class CompactInspectorDrawer extends StatefulWidget {
  const CompactInspectorDrawer({
    super.key,
    required this.maxHeight,
    required this.onClose,
    required this.child,
    this.title,
    this.landscapeCompact = false,
    this.bottomInset = 0.0,
  });

  static const Key themeToggleKey = Key('compact-drawer-theme-toggle');

  final double maxHeight;
  final VoidCallback onClose;
  final Widget child;
  final String? title;
  final bool landscapeCompact;
  final double bottomInset;

  @override
  State<CompactInspectorDrawer> createState() => _CompactInspectorDrawerState();
}

class _CompactInspectorDrawerState extends State<CompactInspectorDrawer> {
  bool _themeBarOpen = false;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final availableHeight =
        (widget.maxHeight - widget.bottomInset).clamp(0.0, widget.maxHeight);
    final drawerHeight = widget.landscapeCompact
        ? (widget.maxHeight * 0.62).clamp(160.0, 260.0)
        : (widget.maxHeight * 0.52).clamp(200.0, 440.0);
    final safeHeight = drawerHeight > availableHeight
        ? availableHeight
        : drawerHeight;
    return Positioned(
      left: 0,
      right: 0,
      bottom: widget.bottomInset,
      height: safeHeight,
      child: Material(
        key: const Key('compact-inspector-drawer'),
        color: palette.surfaceColor,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(EditingBayTokens.cardRadius),
          ),
          side: BorderSide(color: palette.hairlineColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: palette.surfaceRaisedColor,
              child: SizedBox(
                height: EditingBayTokens.minTouch,
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Container(
                      width: 28,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.hairlineColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.title ?? workbenchTr(context, 'wb.inspector'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimaryColor,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Directionality(
                      key: const Key('a51_compact_drawer_technical_ltr'),
                      textDirection: TextDirection.ltr,
                      child: Text(
                        '${widget.maxHeight.round()}dp',
                        style: TextStyle(
                          color: palette.textSecondaryColor,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        selected: _themeBarOpen,
                        enabled: true,
                        label: A51CompactDrawerStrings.of(
                          context,
                        ).themeToggleTooltip,
                        child: SizedBox(
                          width: EditingBayTokens.minTouch,
                          height: EditingBayTokens.minTouch,
                          child: IconButton(
                            key: CompactInspectorDrawer.themeToggleKey,
                            tooltip: A51CompactDrawerStrings.of(
                              context,
                            ).themeToggleTooltip,
                            onPressed: () =>
                                setState(() => _themeBarOpen = !_themeBarOpen),
                            icon: Icon(
                              Icons.palette_outlined,
                              size: EditingBayTokens.iconSize,
                              color: _themeBarOpen
                                  ? palette.accentColor
                                  : palette.textSecondaryColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: EditingBayTokens.minTouch,
                      height: EditingBayTokens.minTouch,
                      child: IconButton(
                        key: const Key('compact-inspector-drawer-close'),
                        tooltip: workbenchTr(context, 'compact.closeInspector'),
                        onPressed: widget.onClose,
                        icon: Icon(
                          Icons.close,
                          size: EditingBayTokens.iconSize,
                          color: palette.textSecondaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Divider(
              height: 1,
              thickness: 1,
              color: palette.hairlineColor,
            ),
            if (_themeBarOpen)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (safeHeight * 0.45).clamp(72.0, 220.0),
                ),
                child: const SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(10, 6, 10, 6),
                  child: WorkbenchThemeQuickBar(),
                ),
              ),
            Expanded(child: widget.child),
          ],
        ),
      ),
    );
  }
}

class CompactWorkbenchDrawerHost extends StatefulWidget {
  const CompactWorkbenchDrawerHost({
    super.key,
    required this.compactLayout,
    required this.maxHeight,
    required this.onOpenExport,
    required this.onOpenSettings,
    required this.drawerBuilder,
    required this.builder,
    this.maxWidth,
    this.onSelectCategory,
    this.onDrawerOpened,
    this.onRequestLeaveDrawer,
  });

  final bool compactLayout;
  final double maxHeight;
  final double? maxWidth;
  final VoidCallback onOpenExport;
  final VoidCallback onOpenSettings;
  final ValueChanged<CompactBottomCategory>? onSelectCategory;
  final VoidCallback? onDrawerOpened;
  final bool Function(String destinationLabel, VoidCallback onLeave)?
      onRequestLeaveDrawer;
  final WidgetBuilder drawerBuilder;
  final Widget Function(BuildContext context, Widget? bottomBar) builder;

  @override
  State<CompactWorkbenchDrawerHost> createState() =>
      _CompactWorkbenchDrawerHostState();
}

class _CompactWorkbenchDrawerHostState
    extends State<CompactWorkbenchDrawerHost> {
  bool _drawerOpen = false;
  CompactBottomCategory? _selectedCategory;

  void _requestLeaveAndThen(String destinationLabel, [VoidCallback? after]) {
    void proceed() {
      _closeDrawer();
      after?.call();
    }
    final guard = widget.onRequestLeaveDrawer;
    if (guard != null) {
      guard(destinationLabel, proceed);
    } else {
      proceed();
    }
  }

  void _toggleDrawer() {
    if (_drawerOpen) {
      _requestLeaveAndThen(workbenchTr(context, 'compact.closeInspector'));
      return;
    }
    setState(() {
      _drawerOpen = true;
    });
    widget.onDrawerOpened?.call();
  }

  void _closeDrawer() {
    if (_drawerOpen || _selectedCategory != null) {
      setState(() {
        _drawerOpen = false;
        _selectedCategory = null;
      });
    }
  }

  void _handleSelectCategory(CompactBottomCategory category) {
    if (_drawerOpen && _selectedCategory == category) {
      _requestLeaveAndThen(workbenchTr(context, 'compact.closeInspector'));
      return;
    }
    setState(() {
      _selectedCategory = category;
      _drawerOpen = true;
    });
    widget.onSelectCategory?.call(category);
  }

  @override
  Widget build(BuildContext context) {
    final effectiveWidth =
        widget.maxWidth ?? MediaQuery.maybeSizeOf(context)?.width ?? 0.0;
    final landscapeCompact =
        effectiveWidth > widget.maxHeight && widget.maxHeight <= 480.0;
    final drawerTitle = _selectedCategory != null
        ? workbenchTr(context, 'compact.inspectorCategory', {
            'category': compactBottomCategoryLabel(context, _selectedCategory!),
          })
        : workbenchTr(context, 'wb.inspector');

    final bottomBar = widget.compactLayout
        ? CompactWorkbenchBottomBar(
            inspectorOpen: _drawerOpen,
            selectedCategory: _selectedCategory,
            landscapeCompact: landscapeCompact,
            onSelectCategory: _handleSelectCategory,
            onToggleInspector: _toggleDrawer,
            onOpenExport: () {
              if (_drawerOpen) {
                _requestLeaveAndThen(workbenchTr(context, 'edit.export'), widget.onOpenExport);
              } else {
                widget.onOpenExport();
              }
            },
            onOpenSettings: () {
              if (_drawerOpen) {
                _requestLeaveAndThen(workbenchTr(context, 'common.settings'), widget.onOpenSettings);
              } else {
                widget.onOpenSettings();
              }
            },
          )
        : null;

    // Slice U5: the inspector inside the drawer cancels an active panel
    // edit session on system back (PopScope) and notifies this host so the
    // drawer dismisses back to the pre-panel state.
    return NotificationListener<CompactPanelSessionBackNotification>(
      onNotification: (_) {
        _closeDrawer();
        return true;
      },
      child: Stack(
        children: [
        widget.builder(context, bottomBar),
        if (widget.compactLayout && _drawerOpen)
          CompactInspectorDrawer(
            maxHeight: widget.maxHeight,
            title: drawerTitle,
            landscapeCompact: landscapeCompact,
            bottomInset: landscapeCompact ? 51.0 : 55.0,
            onClose: () => _requestLeaveAndThen(workbenchTr(context, 'compact.closeInspector')),
            child: widget.drawerBuilder(context),
          ),
        ],
      ),
    );
  }
}

/// Slice U5 (2026-12-25): notification sent by the inspector when a mobile
/// system back / gesture cancels an active panel edit session, so an enclosing
/// [CompactWorkbenchDrawerHost] can dismiss its inline drawer.
class CompactPanelSessionBackNotification extends Notification {
  const CompactPanelSessionBackNotification();
}
