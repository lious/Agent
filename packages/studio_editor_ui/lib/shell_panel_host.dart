/// Lazy constructors for the twelve Increment 4.72–4.89 panels, used by
/// the workbench drawer and the settings / capability center. This
/// library does not import dart:io.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_voice/voice_consent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/cloud_jobs_quota_panel.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_editor_ui/hdr_color_capability_panel.dart';
import 'package:studio_editor_ui/hw_codec_diagnostics_panel.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
import 'package:studio_editor_ui/preview_3d_panel.dart';
import 'package:studio_editor_ui/qa_erase_workbench_panel.dart';
import 'package:studio_editor_ui/release_compliance_panel.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;
import 'package:studio_editor_ui/subscription_paywall.dart';

/// Owns default in-memory controllers for the official panels.
final class ShellPanelControllers {
  ShellPanelControllers({
    ModelPackTransferDelegate? packTransferDelegate,
    CollabProjectPort? collabPort,
    ProjectCommandPort? projectPort,
    Widget? nativePeerPanel,
    bool pairingIsWeb = false,
    this.computeSchedule,
    peer_compute.ComputeSessionCoordinator? computeCoordinator,
    this.hwPortReport,
    this.collabPersisted = false,
    VoiceConsentLedger? voiceConsentLedger,
    String voiceProfileId = 'profile-local-user',
  }) {
    catalog = EditorModelCatalogController();
    aiActions = EditorAiActionController(
      catalog: catalog,
      voiceConsentLedger: voiceConsentLedger,
      voiceProfileId: voiceProfileId,
    );
    final CollabProjectPort resolvedPort;
    if (collabPort != null) {
      resolvedPort = collabPort;
      usesMemoryCollabPort = false;
    } else if (projectPort != null) {
      resolvedPort = ProjectCommandCollabPort(projectPort);
      usesMemoryCollabPort = false;
    } else {
      final port = MemoryProjectCommandPort(
        ProjectDocument.empty(
          namespace: Namespace('studio', 'local', 'creation-hub'),
          projectId: 'creation-hub',
          title: 'Untitled',
        ),
      );
      resolvedPort = ProjectCommandCollabPort(port);
      usesMemoryCollabPort = true;
    }
    collab = EditorCollabEditController(
      port: resolvedPort,
      deviceId: 'desktop-shell',
      deviceLabel: 'Desktop shell',
    );
    this.nativePeerPanel = nativePeerPanel;
    this.pairingIsWeb = pairingIsWeb;
    subscription = EditorSubscriptionController();
    cloud = EditorCloudGatewayController(billing: subscription.service);
    compliance = EditorComplianceController();
    loudness = EditorLoudnessMeterController();
    localeA11y = EditorLocaleA11yController();
    hdrColor = EditorHdrColorController();
    preview3d = EditorPreview3DController();
    hwCodec = EditorHwCodecController();
    qaLoop = EditorQaLoopController();
    eraseSession = EditorEraseSessionController();
    packTransfer = EditorModelPackTransferController(
      catalog: catalog,
      delegate: packTransferDelegate ??
          const WebModelPackTransferUnavailableDelegate(),
    );
    this.computeCoordinator = computeCoordinator ??
        peer_compute.ComputeSessionCoordinator(
          sessionId: 'local-standalone',
          localRole: ComputeSessionRole.standalone,
        );
    computeScheduleNotifier = ValueNotifier<ComputeSessionScheduleSnapshot>(
      computeSchedule ?? this.computeCoordinator.toScheduleSnapshot(),
    );
  }

  late final EditorModelCatalogController catalog;
  late final EditorAiActionController aiActions;
  late EditorCollabEditController collab;
  late final EditorSubscriptionController subscription;
  late final EditorCloudGatewayController cloud;
  late final EditorComplianceController compliance;
  late final EditorLoudnessMeterController loudness;
  late final EditorLocaleA11yController localeA11y;
  late final EditorHdrColorController hdrColor;
  late final EditorPreview3DController preview3d;
  late final EditorHwCodecController hwCodec;
  late final EditorQaLoopController qaLoop;
  late final EditorEraseSessionController eraseSession;
  late final EditorModelPackTransferController packTransfer;
  late bool usesMemoryCollabPort;
  bool collabPersisted;
  Widget? nativePeerPanel;
  late bool pairingIsWeb;
  ComputeSessionScheduleSnapshot? computeSchedule;
  late final peer_compute.ComputeSessionCoordinator computeCoordinator;
  late final ValueNotifier<ComputeSessionScheduleSnapshot> computeScheduleNotifier;

  void refreshComputeSchedule({String? customFallbackReason}) {
    computeScheduleNotifier.value = computeCoordinator.toScheduleSnapshot(
      customFallbackReason: customFallbackReason,
    );
  }
  HwPortDiagnosticsReport? hwPortReport;

  /// Rebind collab to the current workspace project port.
  void rebindCollab(
    CollabProjectPort port, {
    String deviceId = 'desktop-shell',
    bool persisted = false,
  }) {
    collab.dispose();
    collab = EditorCollabEditController(
      port: port,
      deviceId: deviceId,
      deviceLabel: 'Desktop shell',
    );
    usesMemoryCollabPort = false;
    collabPersisted = persisted;
  }

  Widget buildPanel(StudioFeatureEntry entry) {
    switch (entry) {
      case StudioFeatureEntry.aiExecution:
        return AiWorkbenchActionPanel(controller: aiActions);
      case StudioFeatureEntry.audioLoudness:
        return AudioLoudnessLimiterPanel(controller: loudness);
      case StudioFeatureEntry.hdrColor:
        return HdrColorCapabilityPanel(controller: hdrColor);
      case StudioFeatureEntry.preview3d:
        return Preview3DPanel(controller: preview3d);
      case StudioFeatureEntry.qaErase:
        return QaAndEraseWorkbenchPanel(qa: qaLoop, erase: eraseSession);
      case StudioFeatureEntry.collabConflict:
        return CollabEditPanel(
          controller: collab,
          persisted: collabPersisted,
          usingMemoryPort: usesMemoryCollabPort,
        );
      case StudioFeatureEntry.devicePairing:
        return DevicePairingPanel(
          nativePeerPanel: nativePeerPanel,
          isWeb: pairingIsWeb,
          computeSchedule: computeSchedule,
          computeScheduleListenable: computeScheduleNotifier,
          computeCoordinator: computeCoordinator,
        );
      case StudioFeatureEntry.modelPacks:
        return ModelPackManagerPanel(
          controller: catalog,
          transfer: packTransfer,
        );
      case StudioFeatureEntry.hwCodec:
        return HwCodecDiagnosticsPanel(
          controller: hwCodec,
          portReport: hwPortReport,
        );
      case StudioFeatureEntry.subscription:
        return SubscriptionPaywallPanel(controller: subscription);
      case StudioFeatureEntry.cloudQuota:
        return CloudJobsQuotaPanel(controller: cloud);
      case StudioFeatureEntry.localeA11y:
        return LocaleAccessibilityPanel(controller: localeA11y);
      case StudioFeatureEntry.releaseCompliance:
        return ReleaseCompliancePanel(controller: compliance);
      default:
        return const SizedBox.shrink();
    }
  }

  void dispose() {
    catalog.dispose();
    aiActions.dispose();
    collab.dispose();
    subscription.dispose();
    cloud.dispose();
    compliance.dispose();
    loudness.dispose();
    localeA11y.dispose();
    hdrColor.dispose();
    preview3d.dispose();
    hwCodec.dispose();
    qaLoop.dispose();
    eraseSession.dispose();
    packTransfer.dispose();
    computeScheduleNotifier.dispose();
  }
}
