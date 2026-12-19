// P1-4 UI Batch 31 (2026-12-19):
// Compact/mobile bottom toolbar and inline non-modal inspector drawer.
// Pure Flutter/Dart, EditingBayTokens, >= 48x48dp touch targets, zero popups.
import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';

class CompactWorkbenchBottomBar extends StatelessWidget {
  const CompactWorkbenchBottomBar({
    super.key,
    required this.inspectorOpen,
    required this.onToggleInspector,
    required this.onOpenExport,
    required this.onOpenSettings,
  });

  final bool inspectorOpen;
  final VoidCallback onToggleInspector;
  final VoidCallback onOpenExport;
  final VoidCallback onOpenSettings;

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
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _BottomAction(
              buttonKey: const Key('compact-bottom-inspector-drawer-btn'),
              icon: Icons.tune,
              label: '检查器',
              active: inspectorOpen,
              onPressed: onToggleInspector,
            ),
            _BottomAction(
              buttonKey: const Key('compact-bottom-export-btn'),
              icon: Icons.ios_share,
              label: '导出',
              active: false,
              onPressed: onOpenExport,
            ),
            _BottomAction(
              buttonKey: const Key('compact-bottom-settings-btn'),
              icon: Icons.settings,
              label: '设置',
              active: false,
              onPressed: onOpenSettings,
            ),
          ],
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
    required this.onPressed,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fg = active
        ? const Color(EditingBayTokens.accent)
        : const Color(EditingBayTokens.textPrimary);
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
  });

  final double maxHeight;
  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final drawerHeight = (maxHeight * 0.52).clamp(200.0, 440.0);
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: drawerHeight,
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
                    const Expanded(
                      child: Text(
                        '检查器',
                        style: TextStyle(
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
                        tooltip: '收起检查器',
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
  });

  final bool compactLayout;
  final double maxHeight;
  final VoidCallback onOpenExport;
  final VoidCallback onOpenSettings;
  final WidgetBuilder drawerBuilder;
  final Widget Function(BuildContext context, Widget? bottomBar) builder;

  @override
  State<CompactWorkbenchDrawerHost> createState() =>
      _CompactWorkbenchDrawerHostState();
}

class _CompactWorkbenchDrawerHostState
    extends State<CompactWorkbenchDrawerHost> {
  bool _drawerOpen = false;

  void _toggleDrawer() => setState(() => _drawerOpen = !_drawerOpen);
  void _closeDrawer() {
    if (_drawerOpen) setState(() => _drawerOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    final bottomBar = widget.compactLayout
        ? CompactWorkbenchBottomBar(
            inspectorOpen: _drawerOpen,
            onToggleInspector: _toggleDrawer,
            onOpenExport: () {
              _closeDrawer();
              widget.onOpenExport();
            },
            onOpenSettings: () {
              _closeDrawer();
              widget.onOpenSettings();
            },
          )
        : null;

    return Stack(
      children: [
        widget.builder(context, bottomBar),
        if (widget.compactLayout && _drawerOpen)
          CompactInspectorDrawer(
            maxHeight: widget.maxHeight,
            onClose: _closeDrawer,
            child: widget.drawerBuilder(context),
          ),
      ],
    );
  }
}
