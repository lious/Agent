/// Settings and capability center: the six official settings panels in
/// one adaptive container / drawer. This library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';

import 'professional_workbench_controller.dart';
import 'professional_keymaps.dart';

import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/phase7_model_runtime_settings.dart';

class SettingsCapabilityCenter extends StatefulWidget {
  const SettingsCapabilityCenter({
    super.key,
    required this.profile,
    required this.controllers,
    required this.onClose,
    this.professional,
    this.selected,
    this.onSelect,
  });

  final ProfessionalWorkbenchController? professional;
  final StudioPlatformUxProfile profile;
  final ShellPanelControllers controllers;
  final StudioFeatureEntry? selected;
  final ValueChanged<StudioFeatureEntry>? onSelect;
  final VoidCallback onClose;

  @override
  State<SettingsCapabilityCenter> createState() =>
      _SettingsCapabilityCenterState();
}

class _SettingsCapabilityCenterState extends State<SettingsCapabilityCenter> {
  bool _showKeymaps = false;

  Widget _buildNavList() {
    return ListView(
      shrinkWrap: true,
      children: [
        if (widget.professional != null)
          ListTile(
            key: const Key('pro-keymap-settings'),
            minTileHeight: EditingBayTokens.minTouch,
            selected: _showKeymaps,
            title: const Text('快捷键方案'),
            onTap: () => setState(() => _showKeymaps = true),
          ),
        for (final entry in settingsCenterEntries)
          ListTile(
            key: Key('settings-entry-${entry.name}'),
            minTileHeight: EditingBayTokens.minTouch,
            selected: !_showKeymaps && widget.selected == entry,
            title: Text(featureEntryTitle(entry)),
            onTap: () {
              if (_showKeymaps) {
                setState(() => _showKeymaps = false);
              }
              widget.onSelect?.call(entry);
            },
          ),
      ],
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      key: const Key('settings-panel-body'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Phase7ModelRuntimeSettingsCard(profile: widget.profile),
          if (_showKeymaps && widget.professional != null)
            ProfessionalKeymapsInlinePanel(
              controller: widget.professional!,
              platform: widget.profile.interactionPlatform,
            )
          else if (widget.selected == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('选择一项能力设置')),
            )
          else
            widget.controllers.buildPanel(widget.selected!),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              key: const Key('settings-capability-center'),
              title: const Text('设置与能力'),
              subtitle: Text(widget.profile.draftStorageLabel),
              trailing: IconButton(
                key: const Key('settings-close'),
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                tooltip: 'Close',
                onPressed: widget.onClose,
                icon: const Icon(Icons.close),
              ),
            ),
            if (widget.profile.showWebBrowserDraftBanner)
              const ListTile(
                key: Key('settings-web-boundary'),
                leading: Icon(Icons.info_outline),
                title: Text('Web 边界'),
                subtitle: Text('本地模型权重下载与本机硬件直通仅在桌面端可用，已收入本设置中心，不在创作首页展示无效按钮。'),
              ),
            if (widget.profile.showLocalDraftDirectory)
              ListTile(
                key: const Key('settings-local-drafts'),
                leading: const Icon(Icons.folder_outlined),
                title: const Text('本地草稿目录'),
                subtitle: Text(widget.profile.draftStorageLabel),
              ),
            if (widget.profile.showLocalModelAndHardwareCapabilities)
              const ListTile(
                key: Key('settings-local-capabilities'),
                leading: Icon(Icons.memory_outlined),
                title: Text('本机模型与硬件能力'),
                subtitle: Text('模型包管理与硬件编解码实探可在下方完整打开。'),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 600) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 168),
                          child: _buildNavList(),
                        ),
                        const Divider(height: 1),
                        Expanded(child: _buildBody()),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      SizedBox(width: 240, child: _buildNavList()),
                      const VerticalDivider(width: 1),
                      Expanded(child: _buildBody()),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showSettingsCapabilityCenter({
  required BuildContext context,
  required StudioPlatformUxProfile profile,
  required ShellPanelControllers controllers,
  ProfessionalWorkbenchController? professional,
  StudioFeatureEntry? initial,
  ValueChanged<StudioFeatureEntry>? onSelect,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      StudioFeatureEntry? current = initial;
      final size = MediaQuery.sizeOf(context);
      return EditingBayTheme(
        child: Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: SizedBox(
            width: (size.width - 32).clamp(280.0, 960.0),
            height: (size.height - 48).clamp(320.0, 640.0),
            child: StatefulBuilder(
              builder: (context, setState) {
                return SettingsCapabilityCenter(
                  profile: profile,
                  controllers: controllers,
                  professional: professional,
                  selected: current,
                  onSelect: (entry) {
                    setState(() => current = entry);
                    onSelect?.call(entry);
                  },
                  onClose: () => Navigator.of(context).pop(),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}
