/// Lazy constructors for the twelve Increment 4.72–4.89 panels, used by
/// the workbench drawer and the settings / capability center. This
/// library does not import dart:io.
library;

import 'compute_schedule_status_card.dart';
import 'dart:async';

import 'package:studio_editor_ui/workbench_shell_modelpack_dock_host_hub_5panels_i18n.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_voice/voice_consent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_builder.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/caption_delivery_diagnostics_dock.dart';
import 'package:studio_editor_ui/cross_device_dispatch_diagnostics_dock.dart';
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
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:studio_peer_ui/compute_live_bridge_adapter.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart' as peer_compute;
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_editor_ui/subscription_paywall.dart';

/// Owns default in-memory controllers for the official panels.
final class ShellPanelControllers {
  ShellPanelControllers({
    ModelPackTransferDelegate? packTransferDelegate,
    CollabProjectPort? collabPort,
    ProjectCommandPort? projectPort,
    this.nativePeerPanel,
    this.workbenchSession,
    this.pairingIsWeb = false,
    this.computeSchedule,
    peer_compute.ComputeSessionCoordinator? computeCoordinator,
    Listenable? computeScheduleTrigger,
    Stream<Map<String, Object?>>? computeLiveEvents,
    this.hwPortReport,
    this.collabPersisted = false,
    VoiceConsentLedger? voiceConsentLedger,
    String voiceProfileId = 'profile-local-user',
    this.audioDiagnostics,
    this.audioDiagnosticsListenable,
    this.onResetAudioLiveCapture,
    this.captionDeliveryDiagnostics,
    this.captionDeliveryDiagnosticsResolver,
    this.crossDeviceDiagnostics,
    this.crossDeviceLiveBundleListenable,
    this.onResetCrossDeviceLiveTelemetry,
    ComputeSessionTelemetryInputs? computeTelemetry,
    Stream<ComputeSessionTelemetryInputs?>? computeTelemetryEvents,
    this.handoffMediaProbe,
    this.handoffListDirectoryFiles,
    this.handoffArchivePort,
    this.handoffDefaultArchivePath,
    this.handoffDefaultUnpackDirectory,
    this.onHandoffArchiveUnpacked,
    this.handoffAdoptUnpackedArchive,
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
    _computeTelemetry = computeTelemetry;
    _activeLiveScheduleOverride = computeSchedule;
    computeDiagnosticsNotifier = ValueNotifier<ComputeSessionDiagnosticsSnapshot>(
      _projectComputeDiagnosticsOrFallback(
        fallback: ComputeSessionDiagnosticsAdapter.project(
          coordinator: this.computeCoordinator,
        ),
      ),
    );
    crossDeviceDiagnosticsNotifier = ValueNotifier<CrossDeviceDiagnosticsData?>(
      _projectCrossDeviceDiagnosticsOrFallback(
        fallback: crossDeviceDiagnostics,
      ),
    );
    _computeScheduleTrigger = computeScheduleTrigger;
    _computeScheduleTrigger?.addListener(_onComputeScheduleTrigger);
    if (computeLiveEvents != null) {
      _computeLiveSubscription = computeLiveEvents.listen(
        _onComputeLiveEvent,
        onError: _onComputeLiveStreamError,
      );
    }
    if (computeTelemetryEvents != null) {
      _computeTelemetrySubscription = computeTelemetryEvents.listen(
        _onComputeTelemetryEvent,
        onError: _onComputeTelemetryStreamError,
      );
    }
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
  DesktopWorkbenchSession? workbenchSession;
  final MediaProbe? handoffMediaProbe;
  final DirectoryFileLister? handoffListDirectoryFiles;
  final WorkbenchArchivePort? handoffArchivePort;
  final String? handoffDefaultArchivePath;
  final String? handoffDefaultUnpackDirectory;
  final ValueChanged<WorkbenchArchiveUiOutcome>? onHandoffArchiveUnpacked;
  final UnpackedArchiveAdopter? handoffAdoptUnpackedArchive;
  late bool pairingIsWeb;
  ComputeSessionScheduleSnapshot? computeSchedule;
  late final peer_compute.ComputeSessionCoordinator computeCoordinator;
  late final ValueNotifier<ComputeSessionScheduleSnapshot> computeScheduleNotifier;
  late final ValueNotifier<ComputeSessionDiagnosticsSnapshot>
      computeDiagnosticsNotifier;
  late final ValueNotifier<CrossDeviceDiagnosticsData?>
      crossDeviceDiagnosticsNotifier;
  ComputeSessionTelemetryInputs? _computeTelemetry;
  ComputeSessionScheduleSnapshot? _activeLiveScheduleOverride;

  Listenable? _computeScheduleTrigger;
  StreamSubscription<Map<String, Object?>>? _computeLiveSubscription;
  StreamSubscription<ComputeSessionTelemetryInputs?>?
      _computeTelemetrySubscription;
  StudioException? _lastComputeLiveError;
  int _rejectedComputeEventCount = 0;
  final ValueNotifier<ComputeLiveDiagnosticsState>
      computeLiveDiagnosticsNotifier = ValueNotifier(
    const ComputeLiveDiagnosticsState(),
  );
  bool _disposed = false;

  /// Latest fail-closed error rejected from `computeLiveEvents`, or null when
  /// the most recent event succeeded or was cleared.
  StudioException? get lastComputeLiveError => _lastComputeLiveError;

  /// Cumulative count of malformed or policy-violating events isolated from
  /// `computeLiveEvents`.
  int get rejectedComputeEventCount => _rejectedComputeEventCount;

  ComputeSessionDiagnosticsSnapshot _projectComputeDiagnosticsOrFallback({
    required ComputeSessionDiagnosticsSnapshot fallback,
  }) {
    try {
      return ComputeSessionDiagnosticsAdapter.project(
        coordinator: computeCoordinator,
        liveScheduleOverride: _activeLiveScheduleOverride,
        rejectedLiveEventCount: _rejectedComputeEventCount,
        lastLiveErrorCode: _lastComputeLiveError?.code,
        telemetry: _computeTelemetry ?? const ComputeSessionTelemetryInputs(),
      );
    } on ArgumentError catch (error) {
      _lastComputeLiveError = StudioException(
        'COMPUTE_DIAGNOSTICS_PROJECTION_REJECTED',
        error.toString(),
      );
      _rejectedComputeEventCount += 1;
      _activeLiveScheduleOverride = null;
      return fallback;
    }
  }

  CrossDeviceDiagnosticsData? _projectCrossDeviceDiagnosticsOrFallback({
    required CrossDeviceDiagnosticsData? fallback,
  }) {
    if (crossDeviceDiagnostics != null) {
      return crossDeviceDiagnostics;
    }
    try {
      return CrossDeviceDiagnosticsData.fromSessionTelemetry(
        sessionId: computeCoordinator.sessionId,
        localRole: computeCoordinator.localRole,
        peers: computeCoordinator.peers,
        telemetry: _computeTelemetry,
      );
    } on ArgumentError catch (error) {
      _lastComputeLiveError = StudioException(
        'COMPUTE_DIAGNOSTICS_PROJECTION_REJECTED',
        error.toString(),
      );
      _rejectedComputeEventCount += 1;
      return fallback;
    }
  }

  void _recomputeComputeDiagnostics() {
    if (_disposed) return;
    final previous = computeDiagnosticsNotifier.value;
    final previousCrossDevice = crossDeviceDiagnosticsNotifier.value;
    final previousRejected = _rejectedComputeEventCount;
    final next = _projectComputeDiagnosticsOrFallback(fallback: previous);
    computeDiagnosticsNotifier.value = next;
    crossDeviceDiagnosticsNotifier.value =
        _projectCrossDeviceDiagnosticsOrFallback(
          fallback: previousCrossDevice,
        );
    if (_rejectedComputeEventCount != previousRejected) {
      computeLiveDiagnosticsNotifier.value = ComputeLiveDiagnosticsState(
        lastErrorCode: _lastComputeLiveError?.code,
        lastErrorMessage: _lastComputeLiveError?.path,
        rejectedEventCount: _rejectedComputeEventCount,
      );
    }
  }

  void updateComputeTelemetry(ComputeSessionTelemetryInputs? telemetry) {
    if (_disposed) return;
    _computeTelemetry = telemetry;
    _recomputeComputeDiagnostics();
  }

  void _publishComputeLiveDiagnostics() {
    if (_disposed) return;
    computeLiveDiagnosticsNotifier.value = ComputeLiveDiagnosticsState(
      lastErrorCode: _lastComputeLiveError?.code,
      lastErrorMessage: _lastComputeLiveError?.path,
      rejectedEventCount: _rejectedComputeEventCount,
    );
    _recomputeComputeDiagnostics();
  }

  /// Clears the visible live-event error message while retaining the
  /// cumulative [rejectedComputeEventCount].
  void clearComputeLiveError() {
    if (_disposed) return;
    _lastComputeLiveError = null;
    _publishComputeLiveDiagnostics();
  }

  void _onComputeScheduleTrigger() {
    if (_disposed) return;
    refreshComputeSchedule();
  }

  void _onComputeLiveEvent(Map<String, Object?> liveJson) {
    if (_disposed) return;
    try {
      final parsed = computeScheduleSnapshotFromLiveJson(liveJson);
      if (parsed.sessionId != computeCoordinator.sessionId) {
        throw StudioException(
          'COMPUTE_DIAGNOSTICS_PROJECTION_REJECTED',
          'Live event sessionId ${parsed.sessionId} != ${computeCoordinator.sessionId}',
        );
      }
      _lastComputeLiveError = null;
      _activeLiveScheduleOverride = parsed;
      computeScheduleNotifier.value = parsed;
      _publishComputeLiveDiagnostics();
    } on StudioException catch (error) {
      // Fail-closed: preserve last valid snapshot without polluting UI state.
      _lastComputeLiveError = error;
      _rejectedComputeEventCount += 1;
      _publishComputeLiveDiagnostics();
    } catch (error) {
      _lastComputeLiveError = StudioException(
        'COMPUTE_LIVE_SNAPSHOT_INVALID',
        error.toString(),
      );
      _rejectedComputeEventCount += 1;
      _publishComputeLiveDiagnostics();
    }
  }

  void _onComputeLiveStreamError(Object error, StackTrace _) {
    if (_disposed) return;
    _lastComputeLiveError = error is StudioException
        ? error
        : StudioException('COMPUTE_LIVE_STREAM_ERROR', error.toString());
    _rejectedComputeEventCount += 1;
    _publishComputeLiveDiagnostics();
  }

  void _onComputeTelemetryEvent(ComputeSessionTelemetryInputs? telemetry) {
    if (_disposed) return;
    updateComputeTelemetry(telemetry);
  }

  void _onComputeTelemetryStreamError(Object error, StackTrace _) {
    if (_disposed) return;
    _lastComputeLiveError = error is StudioException
        ? error
        : StudioException('COMPUTE_TELEMETRY_STREAM_ERROR', error.toString());
    _rejectedComputeEventCount += 1;
    _publishComputeLiveDiagnostics();
  }

  void refreshComputeSchedule({String? customFallbackReason}) {
    if (_disposed) return;
    _activeLiveScheduleOverride = null;
    computeScheduleNotifier.value = computeCoordinator.toScheduleSnapshot(
      customFallbackReason: customFallbackReason,
    );
    _recomputeComputeDiagnostics();
  }
  HwPortDiagnosticsReport? hwPortReport;
  final AudioDiagnosticsBundleData? audioDiagnostics;
  final ValueListenable<AudioDiagnosticsBundleData?>?
      audioDiagnosticsListenable;
  final VoidCallback? onResetAudioLiveCapture;
  final CaptionDeliveryDiagnosticsData? captionDeliveryDiagnostics;
  final CaptionDeliveryDiagnosticsResolver? captionDeliveryDiagnosticsResolver;

  CaptionDeliveryDiagnosticsData? resolveCaptionDeliveryDiagnostics(
    DesktopWorkbenchSession session,
  ) => captionDeliveryDiagnostics ?? captionDeliveryDiagnosticsResolver?.call(session);
  final CrossDeviceDiagnosticsData? crossDeviceDiagnostics;
  final ValueListenable<CrossDeviceDispatchLiveBundle?>?
      crossDeviceLiveBundleListenable;
  final VoidCallback? onResetCrossDeviceLiveTelemetry;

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
          computeLiveDiagnosticsListenable: computeLiveDiagnosticsNotifier,
          onClearComputeLiveError: clearComputeLiveError,
          onRefreshComputeSchedule: refreshComputeSchedule,
          crossDeviceDiagnostics: crossDeviceDiagnostics,
          crossDeviceDiagnosticsListenable: crossDeviceDiagnosticsNotifier,
          crossDeviceLiveBundleListenable: crossDeviceLiveBundleListenable,
          onResetCrossDeviceLiveTelemetry:
              crossDeviceLiveBundleListenable == null
                  ? null
                  : onResetCrossDeviceLiveTelemetry,
          computeDiagnosticsListenable: computeDiagnosticsNotifier,
          projectHandoffPanel: workbenchSession == null
              ? null
              : _CollapsibleCrossDeviceHandoffMount(
                  session: workbenchSession!,
                  computeSchedule: computeSchedule,
                  computeScheduleListenable: computeScheduleNotifier,
                  computeDiagnosticsListenable: computeDiagnosticsNotifier,
                  onRefreshComputeSchedule: refreshComputeSchedule,
                  mediaProbe: handoffMediaProbe,
                  listDirectoryFiles: handoffListDirectoryFiles,
                  archivePort: handoffArchivePort,
                  defaultArchivePath: handoffDefaultArchivePath,
                  defaultUnpackDirectory: handoffDefaultUnpackDirectory,
                  onArchiveUnpacked: onHandoffArchiveUnpacked,
                  adoptUnpackedArchive: handoffAdoptUnpackedArchive,
                ),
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
    _disposed = true;
    _computeScheduleTrigger?.removeListener(_onComputeScheduleTrigger);
    _computeScheduleTrigger = null;
    final sub = _computeLiveSubscription;
    _computeLiveSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final telemetrySub = _computeTelemetrySubscription;
    _computeTelemetrySubscription = null;
    if (telemetrySub != null) {
      unawaited(telemetrySub.cancel());
    }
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
    computeDiagnosticsNotifier.dispose();
    crossDeviceDiagnosticsNotifier.dispose();
    computeLiveDiagnosticsNotifier.dispose();
  }
}


class _CollapsibleCrossDeviceHandoffMount extends StatefulWidget {
  const _CollapsibleCrossDeviceHandoffMount({
    required this.session,
    this.computeSchedule,
    this.computeScheduleListenable,
    this.computeDiagnosticsListenable,
    this.onRefreshComputeSchedule,
    this.mediaProbe,
    this.listDirectoryFiles,
    this.archivePort,
    this.defaultArchivePath,
    this.defaultUnpackDirectory,
    this.onArchiveUnpacked,
    this.adoptUnpackedArchive,
  });

  final DesktopWorkbenchSession session;
  final ComputeSessionScheduleSnapshot? computeSchedule;
  final ValueListenable<ComputeSessionScheduleSnapshot?>?
      computeScheduleListenable;
  final ValueListenable<ComputeSessionDiagnosticsSnapshot?>?
      computeDiagnosticsListenable;
  final VoidCallback? onRefreshComputeSchedule;
  final MediaProbe? mediaProbe;
  final DirectoryFileLister? listDirectoryFiles;
  final WorkbenchArchivePort? archivePort;
  final String? defaultArchivePath;
  final String? defaultUnpackDirectory;
  final ValueChanged<WorkbenchArchiveUiOutcome>? onArchiveUnpacked;
  final UnpackedArchiveAdopter? adoptUnpackedArchive;

  @override
  State<_CollapsibleCrossDeviceHandoffMount> createState() =>
      _CollapsibleCrossDeviceHandoffMountState();
}

class _CollapsibleCrossDeviceHandoffMountState
    extends State<_CollapsibleCrossDeviceHandoffMount> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Color(palette.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            label: m68ShellPanelHostX2Title(m68LocaleOf(context)),
            child: InkWell(
              key: const Key('m4-mount-x2-toggle'),
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _expanded = !_expanded),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: EditingBayTokens.minTouch,
                  minHeight: EditingBayTokens.minTouch,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          m68ShellPanelHostX2Title(m68LocaleOf(context)),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(palette.textPrimary),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Directionality(
                          key: const Key('m68_shell_panel_host_technical_ltr'),
                          textDirection: TextDirection.ltr,
                          child: Text(
                            _expanded ? 'HOST:X2 · OPEN' : 'HOST:X2 · FOLD',
                            style: TextStyle(
                              fontSize: 10,
                              fontFamily: 'monospace',
                              color: Color(palette.textSecondary),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      Icon(
                        _expanded ? Icons.expand_less : Icons.expand_more,
                        size: 18,
                        color: Color(palette.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_expanded)
            Padding(
              key: const Key('m4-mount-x2-body'),
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: _buildLiveHandoffPanel(),
            ),
        ],
      ),
    );
  }

  Widget _buildLiveHandoffPanel() {
    final scheduleListenable = widget.computeScheduleListenable;
    final diagnosticsListenable = widget.computeDiagnosticsListenable;

    Widget buildWithSchedule(ComputeSessionScheduleSnapshot? liveSchedule) {
      final effectiveSchedule = liveSchedule ?? widget.computeSchedule;
      if (diagnosticsListenable == null) {
        return CrossDeviceProjectHandoffPanel(
          session: widget.session,
          computeSchedule: effectiveSchedule,
          onRefreshComputeSchedule: widget.onRefreshComputeSchedule,
          mediaProbe: widget.mediaProbe,
          listDirectoryFiles: widget.listDirectoryFiles,
          archivePort: widget.archivePort,
          defaultArchivePath: widget.defaultArchivePath,
          defaultUnpackDirectory: widget.defaultUnpackDirectory,
          onUnpacked: widget.onArchiveUnpacked,
          adoptUnpackedArchive: widget.adoptUnpackedArchive,
        );
      }
      return ValueListenableBuilder<ComputeSessionDiagnosticsSnapshot?>(
        valueListenable: diagnosticsListenable,
        builder: (context, liveDiagnostics, _) {
          return CrossDeviceProjectHandoffPanel(
            session: widget.session,
            computeSchedule: effectiveSchedule,
            computeDiagnostics: liveDiagnostics,
            onRefreshComputeSchedule: widget.onRefreshComputeSchedule,
            mediaProbe: widget.mediaProbe,
            listDirectoryFiles: widget.listDirectoryFiles,
            archivePort: widget.archivePort,
            defaultArchivePath: widget.defaultArchivePath,
            defaultUnpackDirectory: widget.defaultUnpackDirectory,
            onUnpacked: widget.onArchiveUnpacked,
            adoptUnpackedArchive: widget.adoptUnpackedArchive,
          );
        },
      );
    }

    if (scheduleListenable == null) {
      return buildWithSchedule(widget.computeSchedule);
    }
    return ValueListenableBuilder<ComputeSessionScheduleSnapshot?>(
      valueListenable: scheduleListenable,
      builder: (context, liveSchedule, _) => buildWithSchedule(liveSchedule),
    );
  }
}
