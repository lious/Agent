import 'dart:io';

import 'skill_import_host.dart';

import 'package:flutter/widgets.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/studio_editor_ui.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'linux_ai_action_runner.dart';
import 'linux_gated_download_bridge.dart';
import 'linux_model_pack_transfer_bridge.dart';
import 'linux_hw_codec_probe_delegate.dart';

void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  final root =
      Platform.environment['STUDIO_DEMO_DATA_DIR'] ??
      '${Directory.systemTemp.path}/studio-foundation-demo';
  Directory(root).createSync(recursive: true);
  final workspace = StudioWorkspace.open(
    profile: AppProfile(
      appId: 'studio_demo',
      region: 'local',
      features: {'project.metadata', 'media.local'},
    ),
    mediaLibraryPath: Platform.environment['STUDIO_MEDIA_LIBRARY'],
    mediaRootPath: Platform.environment.containsKey('STUDIO_MEDIA_LIBRARY')
        ? '$root/media'
        : null,
    databasePath: '$root/studio_demo.sqlite',
    tenantId: 'local',
    workspaceId: 'default',
  );
  final modelCatalog = EditorModelCatalogController(
    gatedPort: LinuxGatedDownloadBridge(),
  );
  hydrateReadyOfficialPacks(modelCatalog);
  final aiActionRunner = LinuxEditorAiActionRunner();
  final packRoot = Directory(
    Platform.environment['STUDIO_MODEL_PACK_ROOT'] ??
        defaultStudioModelPackRoot,
  );
  final packTransfer = EditorModelPackTransferController(
    catalog: modelCatalog,
    delegate: LinuxModelPackTransferBridge(packRoot: packRoot),
  );
  runApp(
    const bool.fromEnvironment('STUDIO_SIGNED_IMPORT_PREVIEW')
        ? SkillImportHost(workspace: workspace)
        : FoundationApp(
            workspace: workspace,
            modelCatalog: modelCatalog,
            aiActionRunner: aiActionRunner,
            packTransfer: packTransfer,
            hwCodecProbe: LinuxHwCodecProbeDelegate(),
          ),
  );
  if (args.contains('--smoke-test')) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      stdout.writeln(
        'STUDIO_SMOKE_OK ${workspace.profile.appId} revision=${workspace.current.revision}',
      );
      workspace.close();
      exit(0);
    });
  }
}
