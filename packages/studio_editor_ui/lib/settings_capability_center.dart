/// Settings and capability center: the six official settings panels in
/// one modal / drawer. This library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';

import 'professional_workbench_controller.dart';
import 'professional_keymaps.dart';

import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/phase7_model_runtime_settings.dart';

class SettingsCapabilityCenter extends StatelessWidget {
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
              subtitle: Text(profile.draftStorageLabel),
              trailing: IconButton(
                key: const Key('settings-close'),
                tooltip: 'Close',
                onPressed: onClose,
                icon: const Icon(Icons.close),
              ),
            ),
            if (profile.showWebBrowserDraftBanner)
              const ListTile(
                key: Key('settings-web-boundary'),
                leading: Icon(Icons.info_outline),
                title: Text('Web 边界'),
                subtitle: Text('本地模型权重下载与本机硬件直通仅在桌面端可用，已收入本设置中心，不在创作首页展示无效按钮。'),
              ),
            if (profile.showLocalDraftDirectory)
              ListTile(
                key: const Key('settings-local-drafts'),
                leading: const Icon(Icons.folder_outlined),
                title: const Text('本地草稿目录'),
                subtitle: Text(profile.draftStorageLabel),
              ),
            if (profile.showLocalModelAndHardwareCapabilities)
              const ListTile(
                key: Key('settings-local-capabilities'),
                leading: Icon(Icons.memory_outlined),
                title: Text('本机模型与硬件能力'),
                subtitle: Text('模型包管理与硬件编解码实探可在下方完整打开。'),
              ),
            Expanded(
              child: Row(
                children: [
                  SizedBox(
                    width: 260,
                    child: ListView(
                      children: [
                        if (professional != null)
                          ListTile(
                            key: const Key('pro-keymap-settings'),
                            title: const Text('快捷键方案'),
                            onTap: () => showProfessionalKeymaps(
                              context,
                              professional!,
                              profile.interactionPlatform,
                            ),
                          ),
                        for (final entry in settingsCenterEntries)
                          ListTile(
                            key: Key('settings-entry-${entry.name}'),
                            selected: selected == entry,
                            title: Text(featureEntryTitle(entry)),
                            onTap: () => onSelect?.call(entry),
                          ),
                      ],
                    ),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: SingleChildScrollView(
                      key: const Key('settings-panel-body'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Phase7ModelRuntimeSettingsCard(profile: profile),
                          if (selected == null)
                            const Padding(
                              padding: EdgeInsets.all(24),
                              child: Center(child: Text('选择一项能力设置')),
                            )
                          else
                            controllers.buildPanel(selected!),
                        ],
                      ),
                    ),
                  ),
                ],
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
  StudioFeatureEntry? initial,
  ValueChanged<StudioFeatureEntry>? onSelect,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      StudioFeatureEntry? current = initial;
      return EditingBayTheme(
        child: Dialog(
          insetPadding: const EdgeInsets.all(24),
          child: SizedBox(
            width: 960,
            height: 640,
            child: StatefulBuilder(
              builder: (context, setState) {
                return SettingsCapabilityCenter(
                  profile: profile,
                  controllers: controllers,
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
