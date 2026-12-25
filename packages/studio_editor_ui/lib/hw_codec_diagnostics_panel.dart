/// Increment 4.87 hardware codec port diagnostics panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// This is a code-layer preview of Increment 4.78 ports. It is not an
/// I-016, I-017, I-018, or I-019 real-device qualification, and it
/// never marks commercial LGPL compliance as passed.
/// Surfaces HW_CODEC_GPL_FORBIDDEN when a GPL FFmpeg inventory is
/// probed under the default requireLgplOnly commercial gate.
library;

import 'dart:async';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_hw_codec_ports/studio_hw_codec_ports.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

/// Canned GPL-tainted inventory used when no live host probe is
/// injected (for example widget tests). This is not a claim about the
/// current machine.
const simulatedGplBuildconf = '''
  configuration:
    --prefix=/usr
    --enable-gpl
    --enable-libx264
    --enable-libx265
''';

const simulatedGplEncoders = '''
Encoders:
 V....D libx264              libx264 H.264
 V....D libx265              libx265 H.265
 V....D h264_vaapi           H.264/AVC (VAAPI)
 V....D libopenh264          OpenH264 H.264
 V....D libvpx               libvpx VP8
 V....D libvpx-vp9           libvpx VP9
 V.S... mpeg4                MPEG-4 part 2
''';

const simulatedHwaccels = '''
Hardware acceleration methods:
vaapi
videotoolbox
mediacodec
d3d11va
''';

const simulatedLgplBuildconf = '''
  configuration:
    --prefix=/usr
    --enable-libvpx
    --enable-libopenh264
    --disable-gpl
''';

const simulatedLgplEncoders = '''
Encoders:
 V....D h264_vaapi           H.264/AVC (VAAPI)
 V....D hevc_vaapi           H.265/HEVC (VAAPI)
 V....D h264_videotoolbox    VideoToolbox H.264
 V....D h264_mediacodec      Android MediaCodec H.264
 V....D h264_mf              MediaFoundation H.264
 V....D libopenh264          OpenH264 H.264
 V....D libvpx               libvpx VP8
 V....D libvpx-vp9           libvpx VP9
 V.S... mpeg4                MPEG-4 part 2
''';

final class HwCodecProbeSnapshot {
  const HwCodecProbeSnapshot({
    required this.hostLabel,
    this.hostProbeAvailable = false,
    this.liveHostProbe = false,
    this.executable,
    this.versionLine,
    this.gplEnabled = false,
    this.refusalCode,
    this.vaapiUsableOnThisHost = false,
    this.renderNodePresent = false,
    this.hwaccels = const [],
    this.hardwareEncodersFound = const [],
    this.lgplFallbacksFound = const [],
    this.gplEncodersFound = const [],
    this.gplFlagsFound = const [],
    this.notes = const [],
    this.inventory,
  });

  final String hostLabel;
  final bool hostProbeAvailable;
  final bool liveHostProbe;
  final String? executable;
  final String? versionLine;
  final bool gplEnabled;
  final String? refusalCode;
  final bool vaapiUsableOnThisHost;
  final bool renderNodePresent;
  final List<String> hwaccels;
  final List<String> hardwareEncodersFound;
  final List<String> lgplFallbacksFound;
  final List<String> gplEncodersFound;
  final List<String> gplFlagsFound;
  final List<String> notes;
  final FfmpegBuildInventory? inventory;

  /// Commercial shipping is never marked passed by this panel.
  bool get commercialCompliancePassed => false;
}

abstract class HwCodecHostProbeDelegate {
  Future<HwCodecProbeSnapshot> probe({required bool requireLgplOnly});
}

/// Deterministic in-memory probe. Does not spawn FFmpeg or import dart:io.
final class SimulatedHwCodecProbeDelegate implements HwCodecHostProbeDelegate {
  const SimulatedHwCodecProbeDelegate({this.gplTainted = true});

  final bool gplTainted;

  @override
  Future<HwCodecProbeSnapshot> probe({required bool requireLgplOnly}) async {
    final inventory = const FfmpegBuildProbeParser().parse(
      buildconf: gplTainted ? simulatedGplBuildconf : simulatedLgplBuildconf,
      hwaccels: simulatedHwaccels,
      encoders: gplTainted ? simulatedGplEncoders : simulatedLgplEncoders,
    );
    String? refusal;
    if (requireLgplOnly) {
      try {
        const FfmpegLgplPolicy().assessBinary(inventory);
      } on StudioException catch (error) {
        refusal = error.code;
      }
    }
    return HwCodecProbeSnapshot(
      hostLabel: 'Simulated FFmpeg inventory (no live host probe)',
      hostProbeAvailable: true,
      liveHostProbe: false,
      gplEnabled: inventory.gplEnabled,
      refusalCode: refusal,
      vaapiUsableOnThisHost: false,
      renderNodePresent: false,
      hwaccels: inventory.hwaccels.toList()..sort(),
      hardwareEncodersFound: inventory.hardwareEncodersFound.toList()..sort(),
      lgplFallbacksFound: inventory.lgplFallbacksFound.toList()..sort(),
      gplEncodersFound: inventory.gplEncodersFound.toList()..sort(),
      gplFlagsFound: inventory.gplFlagsFound.toList()..sort(),
      notes: [
        'This is a canned diagnostic inventory, not a live host measurement.',
        if (inventory.gplEnabled) 'Inventory is GPL-configured and is not approved for LGPL-only commercial distribution.',
        'VAAPI render node is not verified in this simulated probe.',
      ],
      inventory: inventory,
    );
  }
}

/// Honest Web / browser probe: hardware bridges cannot be measured here.
final class WebHwCodecProbeDelegate implements HwCodecHostProbeDelegate {
  const WebHwCodecProbeDelegate();

  @override
  Future<HwCodecProbeSnapshot> probe({required bool requireLgplOnly}) async {
    return const HwCodecProbeSnapshot(
      hostLabel: 'Browser / Web: hardware probe unavailable',
      hostProbeAvailable: false,
      liveHostProbe: false,
      notes: [
        'The browser cannot inspect VideoToolbox, MediaCodec, D3D11, or VAAPI.',
        'This is a contract-only diagnostic. I-016–I-019 remain planned.',
      ],
    );
  }
}

final class HwBridgeDiagnostic {
  const HwBridgeDiagnostic({
    required this.platform,
    required this.encoder,
    required this.executionPath,
    required this.liveHandlesAfterClose,
    this.fallbackReason,
    this.statusCode,
  });

  final HwPortPlatform platform;
  final String encoder;
  final HwExecutionPath executionPath;
  final int liveHandlesAfterClose;
  final String? fallbackReason;
  final String? statusCode;
}

final class EditorHwCodecController extends ChangeNotifier {
  EditorHwCodecController({HwCodecHostProbeDelegate? probe})
    : probe = probe ?? const SimulatedHwCodecProbeDelegate();

  final HwCodecHostProbeDelegate probe;

  bool requireLgplOnly = true;
  HwPortPlatform selectedPlatform = HwPortPlatform.linux;
  String requestedEncoder = 'h264_vaapi';
  HwCodecProbeSnapshot? lastProbe;
  HwCodecSelection? lastSelection;
  HwBridgeDiagnostic? lastDiagnostic;
  Object? lastError;
  bool probing = false;

  bool get i016Claimed => false;
  bool get i017Claimed => false;
  bool get i018Claimed => false;
  bool get i019Claimed => false;
  bool get commercialCompliancePassed => false;
  bool get devOnlyMode => !requireLgplOnly;
  String? get lastErrorCode =>
      lastError is StudioException ? (lastError as StudioException).code : null;

  static const officialEncoders = <String>[
    'h264_vaapi',
    'hevc_vaapi',
    'h264_videotoolbox',
    'h264_mediacodec',
    'h264_mf',
    'libopenh264',
    'libvpx',
    'libvpx-vp9',
    'mpeg4',
  ];

  Future<void> refreshProbe() async {
    probing = true;
    lastError = null;
    notifyListeners();
    try {
      lastProbe = await probe.probe(requireLgplOnly: requireLgplOnly);
      lastSelection = null;
      if (lastProbe?.refusalCode != null && requireLgplOnly) {
        lastError = StudioException(lastProbe!.refusalCode!, 'probe');
      }
    } catch (error) {
      lastError = error;
    } finally {
      probing = false;
      notifyListeners();
    }
  }

  void setRequireLgplOnly(bool value) {
    requireLgplOnly = value;
    lastError = null;
    lastSelection = null;
    notifyListeners();
    unawaited(refreshProbe());
  }

  void selectPlatform(HwPortPlatform platform) {
    selectedPlatform = platform;
    requestedEncoder = switch (platform) {
      HwPortPlatform.apple => 'h264_videotoolbox',
      HwPortPlatform.android => 'h264_mediacodec',
      HwPortPlatform.windows => 'h264_mf',
      HwPortPlatform.linux => 'h264_vaapi',
    };
    lastSelection = null;
    lastDiagnostic = null;
    lastError = null;
    notifyListeners();
  }

  void selectRequestedEncoder(String encoder) {
    requestedEncoder = encoder;
    lastSelection = null;
    lastError = null;
    notifyListeners();
  }

  void applyPolicySelection() {
    lastError = null;
    lastSelection = null;
    final inventory = lastProbe?.inventory;
    if (inventory == null) {
      lastError = const StudioException(hwCodecNotAvailable, 'inventory');
      notifyListeners();
      return;
    }
    try {
      lastSelection = FfmpegLgplPolicy(requireLgplOnly: requireLgplOnly).select(
        inventory: inventory,
        requestedEncoder: requestedEncoder,
        vaapiRenderNodePresent: lastProbe?.renderNodePresent ?? false,
      );
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  void inspectSelectedBridge() {
    lastError = null;
    lastDiagnostic = null;
    try {
      lastDiagnostic = _inspect(selectedPlatform);
    } catch (error) {
      lastError = error;
    }
    notifyListeners();
  }

  HwBridgeDiagnostic _inspect(HwPortPlatform platform) {
    final inventory = lastProbe?.inventory;
    final policy = FfmpegLgplPolicy(requireLgplOnly: requireLgplOnly);
    final HwCodecPort port = switch (platform) {
      HwPortPlatform.apple => AppleVideoToolboxBridge(
        runtime: AppleRuntime.macos,
      ),
      HwPortPlatform.android => AndroidMediaCodecBridge(),
      HwPortPlatform.windows => WindowsD3d11MfBridge(),
      HwPortPlatform.linux => LinuxVaapiPipeWireBridge(
        renderNodePresent: lastProbe?.renderNodePresent ?? false,
        policy: policy,
        inventory: inventory,
      ),
    };
    final id = port.openSession();
    try {
      if (port is LinuxVaapiPipeWireBridge) {
        port.encodeFrame(id);
      }
    } finally {
      port.close(id);
    }
    final selection = port is LinuxVaapiPipeWireBridge
        ? port.lastSelection
        : _contractSelection(platform);
    return HwBridgeDiagnostic(
      platform: platform,
      encoder: selection?.encoder ?? requestedEncoder,
      executionPath: selection?.executionPath ?? HwExecutionPath.cpuFallback,
      liveHandlesAfterClose: port.ledger.liveCount,
      fallbackReason: selection?.fallbackReason,
    );
  }

  HwCodecSelection _contractSelection(HwPortPlatform platform) {
    final encoder = switch (platform) {
      HwPortPlatform.apple => 'h264_videotoolbox',
      HwPortPlatform.android => 'h264_mediacodec',
      HwPortPlatform.windows => 'h264_mf',
      HwPortPlatform.linux => requestedEncoder,
    };
    return HwCodecSelection(
      encoder: encoder,
      executionPath: HwExecutionPath.cpuFallback,
      fallbackReason: 'Host is not this platform; contract diagnostic only, not a real-device probe.',
    );
  }

  /// Builds a read-only 4-platform [HwPortDiagnosticsReport] without mutating
  /// any bridge session or handle ledger. Never claims real-device verification.
  HwPortDiagnosticsReport buildPortDiagnosticsReport() {
    final inventory = lastProbe?.inventory;
    final policy = FfmpegLgplPolicy(requireLgplOnly: requireLgplOnly);
    final renderNodePresent = lastProbe?.renderNodePresent ?? false;
    final bridges = <HwCodecPort>[
      AppleVideoToolboxBridge(runtime: AppleRuntime.macos),
      AndroidMediaCodecBridge(),
      WindowsD3d11MfBridge(),
      LinuxVaapiPipeWireBridge(
        renderNodePresent: renderNodePresent,
        policy: policy,
        inventory: inventory,
      ),
    ];
    return HwPortDiagnosticsReport.fromBridges(
      bridges: bridges,
      inventory: inventory,
      policy: policy,
      vaapiRenderNodePresent: renderNodePresent,
    );
  }
}

class HwCodecDiagnosticsPanel extends StatefulWidget {
  const HwCodecDiagnosticsPanel({
    super.key,
    required this.controller,
    this.portReport,
  });

  final EditorHwCodecController controller;
  final HwPortDiagnosticsReport? portReport;

  static const List<String> permanentHonestyLocks = <String>[
    'i016ToI019PlannedOnly=true',
    'commercialCompliancePassed=false',
    'hasAnyRealDeviceVerification=false',
    'sixPlatformVerified=false',
    'previewExportConsistent=false',
    'i023Closed=false',
  ];

  /// Pure deterministic diagnostics summary with zero wall-clock timestamps
  /// and six non-negotiable honesty locks.
  static String buildDeterministicDiagnosticsSummary({
    required EditorHwCodecController controller,
    required HwPortDiagnosticsReport report,
  }) {
    final probe = controller.lastProbe;
    final selection = controller.lastSelection;
    final diagnostic = controller.lastDiagnostic;
    final lines = <String>[
      'studio.hwCodecDiagnostics.v1',
      'requireLgplOnly=${controller.requireLgplOnly}',
      'devOnlyMode=${controller.devOnlyMode}',
      'selectedPlatform=${controller.selectedPlatform.name}',
      'requestedEncoder=${controller.requestedEncoder}',
      'hostLabel=${probe?.hostLabel ?? "unprobed"}',
      'gplEnabled=${probe?.gplEnabled ?? false}',
      'vaapiUsableOnThisHost=${probe?.vaapiUsableOnThisHost ?? false}',
      'lastErrorCode=${controller.lastErrorCode ?? "none"}',
      'lastSelection=${selection != null ? "${selection.encoder}:${selection.executionPath.name}" : "none"}',
      'lastBridgeDiagnostic=${diagnostic != null ? "${diagnostic.platform.name}:${diagnostic.encoder}:${diagnostic.executionPath.name}:leaks=${diagnostic.liveHandlesAfterClose}" : "none"}',
      'totalActiveHandles=${report.totalActiveHandles}',
      'totalDoubleReleaseAttempts=${report.totalDoubleReleaseAttempts}',
    ];
    for (final platform in HwPortPlatform.values) {
      HwPortPlatformStatus? match;
      for (final status in report.platforms) {
        if (status.platform == platform) {
          match = status;
          break;
        }
      }
      if (match != null) {
        lines.add(
          'platform.${platform.name}=verdict:${match.lgplPolicyVerdict.name}'
          '|maturity:${match.maturity.name}'
          '|encoder:${match.selectedEncoder ?? "none"}'
          '|refusal:${match.refusalCode ?? "none"}'
          '|activeHandles:${match.activeHandles}',
        );
      }
    }
    lines.add('honestyLocks=${permanentHonestyLocks.join(";")}');
    return lines.join('\n');
  }

  @override
  State<HwCodecDiagnosticsPanel> createState() =>
      _HwCodecDiagnosticsPanelState();
}

class _HwCodecDiagnosticsPanelState extends State<HwCodecDiagnosticsPanel> {
  bool _copiedSummary = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleControllerChanged);
    // Defer probe so notifyListeners does not setState during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.controller.lastProbe == null && !widget.controller.probing) {
        unawaited(widget.controller.refreshProbe());
      }
    });
  }

  @override
  void didUpdateWidget(covariant HwCodecDiagnosticsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      if (_copiedSummary) {
        _copiedSummary = false;
      }
    } else if (oldWidget.portReport != widget.portReport && _copiedSummary) {
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    super.dispose();
  }

  void _handleControllerChanged() {
    if (_copiedSummary && mounted) {
      setState(() {
        _copiedSummary = false;
      });
    }
  }

  Future<void> _copyDiagnosticsSummary(HwPortDiagnosticsReport report) async {
    final summary =
        HwCodecDiagnosticsPanel.buildDeterministicDiagnosticsSummary(
          controller: widget.controller,
          report: report,
        );
    await Clipboard.setData(ClipboardData(text: summary));
    if (!mounted) return;
    setState(() {
      _copiedSummary = true;
    });
  }

  ({String label, Color tone}) _statusBadgeMeta(
    EditorHwCodecController controller,
  ) {
    if (controller.lastErrorCode != null) {
      return (
        label: '策略阻断 · ${controller.lastErrorCode!}',
        tone: const Color(EditingBayTokens.statusError),
      );
    }
    if (controller.devOnlyMode) {
      return (
        label: '开发模式 · 非商用',
        tone: const Color(EditingBayTokens.statusWarn),
      );
    }
    if (controller.lastSelection != null) {
      return (
        label: '已选 · ${controller.lastSelection!.encoder}',
        tone: const Color(EditingBayTokens.statusOk),
      );
    }
    return (
      label: 'LGPL 门禁生效',
      tone: const Color(EditingBayTokens.statusInfo),
    );
  }

  Widget _sectionCard({
    required Widget child,
    Color? backgroundColor,
    Color? borderColor,
    EdgeInsetsGeometry margin = const EdgeInsets.symmetric(
      horizontal: 12,
      vertical: 6,
    ),
  }) {
    return Padding(
      padding: margin,
      child: Material(
        color: backgroundColor ?? const Color(EditingBayTokens.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(
            color: borderColor ?? const Color(EditingBayTokens.hairline),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  Widget _semanticPill({
    Key? key,
    required String label,
    required Color tone,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: tone.withValues(alpha: 0.72)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: tone,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final probe = controller.lastProbe;
        final diagnostic = controller.lastDiagnostic;
        final report =
            widget.portReport ?? controller.buildPortDiagnosticsReport();
        final badge = _statusBadgeMeta(controller);
        final cardShape = RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        );
        const touchSize = Size(
          EditingBayTokens.minTouch,
          EditingBayTokens.minTouch,
        );

        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.hwCodec,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.hwCodec),
            key: const Key('hw-codec-diagnostics-panel'),
            title: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Hardware codec ports',
                  style: TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                _semanticPill(
                  key: const Key('hw-codec-status-badge'),
                  label: badge.label,
                  tone: badge.tone,
                ),
              ],
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                child: EditingBayHonestyFrame(
                  child: const ListTile(
                    key: Key('hw-codec-honesty-badge'),
                    title: Text(
                      'code-layer HW codec ports / I-016..I-019 remain planned',
                    ),
                    subtitle: Text(
                      'Contract diagnostics only. This panel never marks I-016–I-019 or commercial LGPL compliance as passed.',
                    ),
                  ),
                ),
              ),
              _sectionCard(
                child: SwitchListTile(
                  key: const Key('hw-codec-lgpl-gate'),
                  activeThumbColor: const Color(EditingBayTokens.accent),
                  title: const Text(
                    'Require LGPL-only (commercial distribution gate)',
                    style: TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                    ),
                  ),
                  value: controller.requireLgplOnly,
                  onChanged: controller.setRequireLgplOnly,
                ),
              ),
              if (controller.devOnlyMode)
                _sectionCard(
                  backgroundColor: const Color(
                    EditingBayTokens.statusWarn,
                  ).withValues(alpha: 0.12),
                  borderColor: const Color(EditingBayTokens.statusWarn),
                  child: const ListTile(
                    key: Key('hw-codec-dev-only-banner'),
                    title: Text(
                      'dev-only / non-commercial',
                      style: TextStyle(
                        color: Color(EditingBayTokens.statusWarn),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'The LGPL commercial gate is off for this session. This is a development warning only and is not a commercial compliance pass.',
                      style: TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                      ),
                    ),
                  ),
                ),
              _sectionCard(
                child: ListTile(
                  key: const Key('hw-codec-probe-host'),
                  title: Text(
                    probe?.hostLabel ?? 'Host probe not yet run',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    [
                      if (probe?.versionLine != null) probe!.versionLine!,
                      if (probe?.gplEnabled == true) 'GPL-configured FFmpeg',
                      if (probe != null)
                        'VAAPI usable on this host: ${probe.vaapiUsableOnThisHost}',
                      if (probe != null)
                        'commercialCompliancePassed: ${probe.commercialCompliancePassed}',
                    ].join(' · '),
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                    ),
                  ),
                ),
              ),
              if (controller.lastErrorCode != null)
                _sectionCard(
                  backgroundColor: const Color(
                    EditingBayTokens.statusError,
                  ).withValues(alpha: 0.12),
                  borderColor: const Color(EditingBayTokens.statusError),
                  child: ListTile(
                    key: const Key('hw-codec-policy-error'),
                    title: Text(
                      controller.lastErrorCode!,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusError),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              _sectionCard(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '目标平台契约（仅代码层诊断，不代表真机验收）',
                        style: TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final platform in HwPortPlatform.values)
                            OutlinedButton(
                              key: Key('hw-codec-platform-${platform.name}'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: touchSize,
                                  shape: cardShape,
                                  backgroundColor:
                                      controller.selectedPlatform == platform
                                      ? const Color(
                                          EditingBayTokens.accent,
                                        ).withValues(alpha: 0.18)
                                      : const Color(
                                          EditingBayTokens.surfaceRaised,
                                        ),
                                  foregroundColor:
                                      controller.selectedPlatform == platform
                                      ? const Color(EditingBayTokens.accent)
                                      : const Color(
                                          EditingBayTokens.textPrimary,
                                        ),
                                  side: BorderSide(
                                    color:
                                        controller.selectedPlatform == platform
                                        ? const Color(EditingBayTokens.accent)
                                        : const Color(
                                            EditingBayTokens.hairline,
                                          ),
                                  ),
                                ),
                                onPressed: () =>
                                    controller.selectPlatform(platform),
                                child: Semantics(
                                  selected:
                                      controller.selectedPlatform == platform,
                                  child: Text(switch (platform) {
                                    HwPortPlatform.apple => 'Apple (I-016)',
                                    HwPortPlatform.android => 'Android (I-017)',
                                    HwPortPlatform.windows => 'Windows (I-018)',
                                    HwPortPlatform.linux => 'Linux (I-019)',
                                  }),
                                ),
                              ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '目标编码器候选',
                        style: TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final encoder
                              in EditorHwCodecController.officialEncoders)
                            OutlinedButton(
                              key: Key('hw-codec-encoder-$encoder'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: touchSize,
                                  shape: cardShape,
                                  backgroundColor:
                                      controller.requestedEncoder == encoder
                                      ? const Color(
                                          EditingBayTokens.accent,
                                        ).withValues(alpha: 0.18)
                                      : const Color(
                                          EditingBayTokens.surfaceRaised,
                                        ),
                                  foregroundColor:
                                      controller.requestedEncoder == encoder
                                      ? const Color(EditingBayTokens.accent)
                                      : const Color(
                                          EditingBayTokens.textPrimary,
                                        ),
                                  side: BorderSide(
                                    color:
                                        controller.requestedEncoder == encoder
                                        ? const Color(EditingBayTokens.accent)
                                        : const Color(
                                            EditingBayTokens.hairline,
                                          ),
                                  ),
                                ),
                                onPressed: () =>
                                    controller.selectRequestedEncoder(encoder),
                                child: Semantics(
                                  selected:
                                      controller.requestedEncoder == encoder,
                                  child: Text(encoder),
                                ),
                              ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          FilledButton(
                            key: const Key('hw-codec-apply-policy'),
                            style: FilledButton.styleFrom(
                              minimumSize: touchSize,
                              shape: cardShape,
                              backgroundColor: const Color(
                                EditingBayTokens.accent,
                              ),
                              foregroundColor: const Color(
                                EditingBayTokens.onAccent,
                              ),
                            ),
                            onPressed: controller.applyPolicySelection,
                            child: const Text('Apply LGPL policy'),
                          ),
                          OutlinedButton(
                            key: const Key('hw-codec-inspect-bridge'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: touchSize,
                              shape: cardShape,
                              backgroundColor: const Color(
                                EditingBayTokens.surfaceRaised,
                              ),
                              foregroundColor: const Color(
                                EditingBayTokens.textPrimary,
                              ),
                              side: const BorderSide(
                                color: Color(EditingBayTokens.hairline),
                              ),
                            ),
                            onPressed: controller.inspectSelectedBridge,
                            child: const Text('Inspect bridge'),
                          ),
                          OutlinedButton(
                            key: const Key('hw-codec-copy-summary'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: touchSize,
                              shape: cardShape,
                              backgroundColor: const Color(
                                EditingBayTokens.surfaceRaised,
                              ),
                              foregroundColor: const Color(
                                EditingBayTokens.textPrimary,
                              ),
                              side: const BorderSide(
                                color: Color(EditingBayTokens.hairline),
                              ),
                            ),
                            onPressed: () => _copyDiagnosticsSummary(report),
                            child: const Text('Copy diagnostics'),
                          ),
                          if (_copiedSummary)
                            _semanticPill(
                              key: const Key('hw-codec-copied-badge'),
                              label: '已复制确定性诊断摘要',
                              tone: const Color(EditingBayTokens.statusOk),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _HwPortDiagnosticsReportCard(report: report),
              if (controller.lastSelection != null)
                _sectionCard(
                  backgroundColor: const Color(EditingBayTokens.surfaceRaised),
                  borderColor: const Color(EditingBayTokens.statusOk),
                  child: ListTile(
                    key: const Key('hw-codec-selection'),
                    title: Text(
                      'Selected ${controller.lastSelection!.encoder} (${controller.lastSelection!.executionPath.name})',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      controller.lastSelection!.fallbackReason ??
                          'hardware path',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textSecondary),
                      ),
                    ),
                  ),
                ),
              if (diagnostic != null)
                _sectionCard(
                  backgroundColor: const Color(EditingBayTokens.surfaceRaised),
                  borderColor: const Color(EditingBayTokens.statusInfo),
                  child: ListTile(
                    key: const Key('hw-codec-bridge-diagnostic'),
                    title: Text(
                      '${diagnostic.platform.name}: ${diagnostic.encoder} / ${diagnostic.executionPath.name}',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (diagnostic.fallbackReason != null)
                          diagnostic.fallbackReason!,
                        'ledger leaks ${diagnostic.liveHandlesAfterClose}',
                      ].join(' · '),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textSecondary),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _HwPortDiagnosticsReportCard extends StatelessWidget {
  const _HwPortDiagnosticsReportCard({required this.report});

  final HwPortDiagnosticsReport report;

  String _platformTitle(HwPortPlatform platform) => switch (platform) {
    HwPortPlatform.apple => 'Apple · VideoToolbox (I-016)',
    HwPortPlatform.android => 'Android · MediaCodec (I-017)',
    HwPortPlatform.windows => 'Windows · D3D11/MF (I-018)',
    HwPortPlatform.linux => 'Linux · VAAPI/PipeWire (I-019)',
  };

  String _maturityLabel(HwPortMaturity maturity) => switch (maturity) {
    HwPortMaturity.planned => 'planned（仅契约，未实机验证）',
    HwPortMaturity.contractVerifiedLinuxOnly =>
      'contractVerifiedLinuxOnly（仅 Linux 契约验证）',
    // Never claim real-device verification from this UI layer.
    HwPortMaturity.realDeviceVerified => 'planned（未实机验收）',
  };

  String _verdictLabel(HwLgplPolicyVerdict verdict) => switch (verdict) {
    HwLgplPolicyVerdict.lgplHardware => 'lgplHardware',
    HwLgplPolicyVerdict.lgplCpuFallback => 'lgplCpuFallback',
    HwLgplPolicyVerdict.gplForbidden => 'gplForbidden',
    HwLgplPolicyVerdict.codecNotAvailable => 'codecNotAvailable',
    HwLgplPolicyVerdict.notProbed => 'notProbed',
  };

  Color _verdictTone(HwLgplPolicyVerdict verdict) => switch (verdict) {
    HwLgplPolicyVerdict.lgplHardware => const Color(EditingBayTokens.statusOk),
    HwLgplPolicyVerdict.lgplCpuFallback => const Color(
      EditingBayTokens.statusInfo,
    ),
    HwLgplPolicyVerdict.gplForbidden => const Color(
      EditingBayTokens.statusError,
    ),
    HwLgplPolicyVerdict.codecNotAvailable ||
    HwLgplPolicyVerdict.notProbed => const Color(EditingBayTokens.statusWarn),
  };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Material(
        key: const Key('hw-codec-port-report-card'),
        color: const Color(EditingBayTokens.surface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: const BorderSide(color: Color(EditingBayTokens.hairline)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '四平台硬件编解码端口只读诊断报告',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              KeyedSubtree(
                key: const Key('hw-codec-port-report-summary'),
                child: Text(
                  'hasAnyRealDeviceVerification: false · '
                  'activeHandles: ${report.totalActiveHandles} · '
                  'doubleReleaseAttempts: ${report.totalDoubleReleaseAttempts}',
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              for (final status in report.platforms)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    key: Key('hw-codec-port-row-${status.platform.name}'),
                    color: const Color(EditingBayTokens.surfaceRaised),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      side: const BorderSide(
                        color: Color(EditingBayTokens.hairline),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                _platformTitle(status.platform),
                                style: const TextStyle(
                                  color: Color(EditingBayTokens.textPrimary),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Container(
                                key: Key(
                                  'hw-codec-port-verdict-${status.platform.name}',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: _verdictTone(
                                    status.lgplPolicyVerdict,
                                  ).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(
                                    EditingBayTokens.cardRadius,
                                  ),
                                  border: Border.all(
                                    color: _verdictTone(
                                      status.lgplPolicyVerdict,
                                    ).withValues(alpha: 0.72),
                                  ),
                                ),
                                child: Text(
                                  _verdictLabel(status.lgplPolicyVerdict),
                                  style: TextStyle(
                                    color: _verdictTone(
                                      status.lgplPolicyVerdict,
                                    ),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          KeyedSubtree(
                            key: Key(
                              'hw-codec-port-maturity-${status.platform.name}',
                            ),
                            child: Text(
                              '成熟度: ${_maturityLabel(status.maturity)}',
                              style: const TextStyle(
                                color: Color(EditingBayTokens.textPrimary),
                                fontSize: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              if (status.selectedEncoder != null)
                                'encoder: ${status.selectedEncoder}',
                              if (status.refusalCode != null)
                                'refusal: ${status.refusalCode}',
                              'activeHandles: ${status.activeHandles}',
                              if (status.doubleReleaseAttempts > 0)
                                'doubleReleaseAttempts: ${status.doubleReleaseAttempts}',
                              if (status.fallbackReason != null)
                                status.fallbackReason!,
                            ].join(' · '),
                            style: const TextStyle(
                              color: Color(EditingBayTokens.textSecondary),
                              fontSize: 12,
                            ),
                          ),
                        ],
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
