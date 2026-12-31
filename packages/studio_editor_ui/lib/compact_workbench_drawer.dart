// P1-4 UI Batch 31 (2026-12-19) & Slice X1 (2026-12-25):
// CapCut-aligned mobile bottom category toolbar, portrait/landscape adaptation,
// and inline non-modal inspector drawer.
// Pure Flutter/Dart, EditingBayTokens, >= 48x48dp touch targets, zero popups.
import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';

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
  edit('edit', '剪辑', Icons.content_cut),
  audio('audio', '音频', Icons.graphic_eq),
  text('text', '文字', Icons.subtitles),
  sticker('sticker', '贴纸', Icons.auto_awesome_mosaic),
  effects('effects', '特效', Icons.auto_fix_high),
  transitions('transitions', '转场', Icons.compare);

  const CompactBottomCategory(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;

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
    return Material(
      color: const Color(EditingBayTokens.surfaceRaised),
      child: Container(
        key: const Key('compact-workbench-bottom-bar'),
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(EditingBayTokens.hairline)),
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
                  child: const ColoredBox(
                    color: Color(EditingBayTokens.hairline),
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
    final fg = active
        ? const Color(EditingBayTokens.accent)
        : const Color(EditingBayTokens.textPrimary);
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

class CompactInspectorDrawer extends StatelessWidget {
  const CompactInspectorDrawer({
    super.key,
    required this.maxHeight,
    required this.onClose,
    required this.child,
    this.title,
    this.landscapeCompact = false,
    this.bottomInset = 0.0,
  });

  final double maxHeight;
  final VoidCallback onClose;
  final Widget child;
  final String? title;
  final bool landscapeCompact;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final availableHeight = (maxHeight - bottomInset).clamp(0.0, maxHeight);
    final drawerHeight = landscapeCompact
        ? (maxHeight * 0.62).clamp(160.0, 260.0)
        : (maxHeight * 0.52).clamp(200.0, 440.0);
    final safeHeight = drawerHeight > availableHeight
        ? availableHeight
        : drawerHeight;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottomInset,
      height: safeHeight,
      child: Material(
        key: const Key('compact-inspector-drawer'),
        color: const Color(EditingBayTokens.surface),
        elevation: 6,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(EditingBayTokens.cardRadius),
          ),
          side: BorderSide(color: Color(EditingBayTokens.hairline)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: const Color(EditingBayTokens.surfaceRaised),
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    const SizedBox(width: 12),
                    Container(
                      width: 28,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.hairline),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        title ?? workbenchTr(context, 'wb.inspector'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(EditingBayTokens.textPrimary),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: IconButton(
                        key: const Key('compact-inspector-drawer-close'),
                        tooltip: workbenchTr(context, 'compact.closeInspector'),
                        onPressed: onClose,
                        icon: const Icon(
                          Icons.close,
                          size: EditingBayTokens.iconSize,
                          color: Color(EditingBayTokens.textSecondary),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: Color(EditingBayTokens.hairline),
            ),
            Expanded(child: child),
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
