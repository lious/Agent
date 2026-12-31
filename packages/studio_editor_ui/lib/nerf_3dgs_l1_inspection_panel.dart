/// I-061 L1 (2026-12-17): inline NeRF / 3DGS metadata inspection panel for the
/// 3D preview tool surface. Web-safe: no dart:io. Input is pasted inline or
/// supplied by an optional host-injected picker; this library never opens
/// files, never fetches, never downloads weights, and never renders.
///
/// L0 (existing glTF / software wireframe preview in [Preview3DPanel]) stays
/// separate and is labelled as wireframe only. L2 GPU splat rasterization is
/// deferred, so every render / playback / export request is refused with
/// NERF_3DGS_RUNTIME_NOT_AVAILABLE and nerfOr3dgsOpened stays false.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_preview_3d/studio_preview_3d.dart';

import 'inspector_3d_runtime_transitions_4panels_i18n.dart';
import 'workbench_editing_bay_components.dart';
import 'workbench_editing_bay_theme.dart';

/// Host-injected picker returning PLY header / manifest text
/// (null = user cancelled).
typedef Nerf3dgsHeaderTextPicker = Future<String?> Function();

const _touch = Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch);

/// Inline L1 inspection panel.
class Nerf3dgsL1InspectionPanel extends StatefulWidget {
  const Nerf3dgsL1InspectionPanel({
    super.key,
    this.headerTextPicker,
    this.inspector = const Nerf3dgsAssetInspector(),
  });

  /// Optional host picker. When null, the inline paste field is used.
  final Nerf3dgsHeaderTextPicker? headerTextPicker;
  final Nerf3dgsAssetInspector inspector;

  @override
  State<Nerf3dgsL1InspectionPanel> createState() =>
      _Nerf3dgsL1InspectionPanelState();
}

class _Nerf3dgsL1InspectionPanelState extends State<Nerf3dgsL1InspectionPanel> {
  final _paste = TextEditingController();
  final _cameraRig = TextEditingController();
  Nerf3dgsInspectionReport? _report;
  String Function(Inspector3dRuntimeTransitions4PanelsI18n)? _statusResolver;
  bool _statusIsRuntimeUnavailable = false;

  @override
  void dispose() {
    _paste.dispose();
    _cameraRig.dispose();
    super.dispose();
  }

  void _inspectText(String text, String label) {
    final rig = _cameraRig.text.trim().isEmpty ? null : _cameraRig.text;
    final report = widget.inspector.inspectText(
      text,
      cameraRigJson: rig,
      sourceLabel: label,
    );
    final refusalCode = report.inspectionRefusalCode;
    setState(() {
      _report = report;
      _statusIsRuntimeUnavailable = false;
      _statusResolver = refusalCode == null
          ? null
          : (i) => i.nerfRefusedStatus(refusalCode);
    });
  }

  Future<void> _pick() async {
    final picker = widget.headerTextPicker;
    if (picker == null) return;
    String? text;
    try {
      text = await picker();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _statusIsRuntimeUnavailable = false;
        _statusResolver = (i) =>
            i.nerfPickerFailedStatus(nerf3dgsUnrecognizedAsset);
      });
      return;
    }
    if (text == null || !mounted) return; // cancelled
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
    _paste.text = text;
    _inspectText(text, i18n.nerfSourceHostPicker);
  }

  void _inspectPasted() {
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
    final text = _paste.text;
    if (text.trim().isEmpty) {
      setState(() {
        _report = null;
        _statusIsRuntimeUnavailable = false;
        _statusResolver = (i) => i.nerfEmptyInputStatus(nerf3dgsEmptyInput);
      });
      return;
    }
    _inspectText(text, i18n.nerfSourceInlinePaste);
  }

  void _refuse(bool isPreview) {
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
    final actionZh = isPreview
        ? Inspector3dRuntimeTransitions4PanelsI18n.forLocale(
            StudioUiLocale.zhHans,
          ).nerfPreviewNeuralAction
        : Inspector3dRuntimeTransitions4PanelsI18n.forLocale(
            StudioUiLocale.zhHans,
          ).nerfExportNeuralAction;
    final refusal =
        (_report ??
                const Nerf3dgsInspectionReport(
                  kind: Nerf3dgsAssetKind.unknown,
                  inspected: false,
                  sourceLabel: 'none',
                ))
            .requestRuntime(actionZh);
    const code = nerf3dgsRuntimeNotAvailable;
    final rawMessage = refusal.message;
    setState(() {
      _statusIsRuntimeUnavailable = rawMessage.contains(
        nerf3dgsRuntimeNotAvailable,
      );
      _statusResolver = (i) => i.nerfRuntimeRefusalStatus(
        isPreview ? i.nerfPreviewNeuralAction : i.nerfExportNeuralAction,
        code,
        rawMessage,
      );
    });
    // ignore: unused_local_variable
    final _ = i18n;
  }

  void _clear() {
    setState(() {
      _paste.clear();
      _cameraRig.clear();
      _report = null;
      _statusResolver = null;
      _statusIsRuntimeUnavailable = false;
    });
  }

  (String, int) _statusBadgeSpec(
    EditingBayPalette palette,
    Inspector3dRuntimeTransitions4PanelsI18n i18n,
  ) {
    final hasStatus = _statusResolver != null;
    final report = _report;
    if (hasStatus && _statusIsRuntimeUnavailable) {
      return (i18n.nerfBadgeRuntimeUnavailable(), palette.statusWarn);
    }
    if ((report?.inspectionRefusalCode != null) || hasStatus) {
      return (i18n.nerfBadgeRefused(), palette.statusError);
    }
    if (report != null) {
      return (i18n.nerfBadgeInspected(report.kind.name), palette.statusOk);
    }
    return (i18n.nerfBadgeReady(), palette.accent);
  }

  Widget _buildTierBadge({
    required Key key,
    required String label,
    required int backgroundToken,
    required int foregroundToken,
    required int borderToken,
  }) {
    return Material(
      key: key,
      color: Color(backgroundToken),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(borderToken)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          label,
          style: TextStyle(
            color: Color(foregroundToken),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required EditingBayPalette palette,
    required Widget child,
    int? borderToken,
  }) {
    return Material(
      color: Color(palette.surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(borderToken ?? palette.hairline)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
    final report = _report;
    final (badgeLabel, badgeToken) = _statusBadgeSpec(palette, i18n);
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    final secondaryButtonStyle = OutlinedButton.styleFrom(
      minimumSize: _touch,
      backgroundColor: Color(palette.surface),
      foregroundColor: Color(palette.textPrimary),
      side: BorderSide(color: Color(palette.hairline)),
    );
    final refusedActionStyle = OutlinedButton.styleFrom(
      minimumSize: _touch,
      foregroundColor: Color(palette.disabled),
      side: BorderSide(color: Color(palette.hairline)),
    );
    final statusText = _statusResolver?.call(i18n);
    final statusIsRuntimeUnavailable =
        statusText != null && _statusIsRuntimeUnavailable;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Material(
        key: const Key('nerf3dgs-l1-panel'),
        color: Color(palette.surface),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: Color(palette.hairline)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(
                    i18n.nerfTitle,
                    key: const Key('nerf3dgs-l1-title'),
                    style: TextStyle(
                      color: Color(palette.textPrimary),
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  Directionality(
                    key: const Key('c49-nerf-3dgs-technical-ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      'PLY / NeRF · L1',
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Material(
                    key: const Key('nerf3dgs-l1-status-badge'),
                    color: Color(palette.surfaceRaised),
                    shape: RoundedRectangleBorder(
                      borderRadius: radius,
                      side: BorderSide(color: Color(badgeToken)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        badgeLabel,
                        style: TextStyle(
                          color: Color(badgeToken),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                i18n.nerfScope,
                key: const Key('nerf3dgs-l1-scope'),
                style: TextStyle(color: Color(palette.textSecondary)),
              ),
              const SizedBox(height: 10),
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('nerf3dgs-l1-refusal-banner'),
                  leading: Icon(
                    Icons.block,
                    color: Color(palette.statusWarn),
                  ),
                  title: Text(
                    i18n.nerfRefusalBannerTitle(nerf3dgsRuntimeNotAvailable),
                    style: TextStyle(
                      color: Color(palette.textPrimary),
                    ),
                  ),
                  subtitle: Text(
                    i18n.nerfRefusalBannerSubtitle,
                    style: TextStyle(
                      color: Color(palette.textSecondary),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _buildTierBadge(
                    key: const Key('nerf3dgs-l1-chip-l0'),
                    label: i18n.nerfTierL0,
                    backgroundToken: palette.surfaceRaised,
                    foregroundToken: palette.textSecondary,
                    borderToken: palette.hairline,
                  ),
                  _buildTierBadge(
                    key: const Key('nerf3dgs-l1-chip-l1'),
                    label: i18n.nerfTierL1,
                    backgroundToken: palette.accent,
                    foregroundToken: palette.onAccent,
                    borderToken: palette.accent,
                  ),
                  _buildTierBadge(
                    key: const Key('nerf3dgs-l1-chip-l2'),
                    label: i18n.nerfTierL2,
                    backgroundToken: palette.surfaceRaised,
                    foregroundToken: palette.statusWarn,
                    borderToken: palette.statusWarn,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildSectionCard(
      palette: palette,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('nerf3dgs-l1-paste'),
                      controller: _paste,
                      minLines: 4,
                      maxLines: 10,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: i18n.nerfPasteLabel,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('nerf3dgs-l1-camera-rig'),
                      controller: _cameraRig,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        labelText: i18n.nerfCameraRigLabel,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const Key('nerf3dgs-l1-inspect'),
                          style: FilledButton.styleFrom(
                            minimumSize: _touch,
                            backgroundColor: Color(
                              palette.accent,
                            ),
                            foregroundColor: Color(
                              palette.onAccent,
                            ),
                          ),
                          onPressed: _inspectPasted,
                          icon: const Icon(Icons.fact_check_outlined),
                          label: Text(i18n.nerfInspectButton),
                        ),
                        if (widget.headerTextPicker != null)
                          OutlinedButton.icon(
                            key: const Key('nerf3dgs-l1-pick'),
                            style: secondaryButtonStyle,
                            onPressed: _pick,
                            icon: const Icon(Icons.folder_open),
                            label: Text(i18n.nerfPickButton),
                          ),
                        OutlinedButton(
                          key: const Key('nerf3dgs-l1-clear'),
                          style: secondaryButtonStyle,
                          onPressed: _clear,
                          child: Text(i18n.nerfClearButton),
                        ),
                      ],
                    ),
                    if (widget.headerTextPicker == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          i18n.nerfNoPickerHint,
                          key: const Key('nerf3dgs-l1-no-picker-hint'),
                          style: TextStyle(
                            color: Color(palette.textSecondary),
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (report != null) ...[
                const SizedBox(height: 10),
                _ReportView(report: report),
              ],
              const SizedBox(height: 10),
              _buildSectionCard(
      palette: palette,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('nerf3dgs-l1-preview-neural'),
                      style: refusedActionStyle,
                      onPressed: () => _refuse(true),
                      icon: const Icon(Icons.visibility_off_outlined),
                      label: Text(i18n.nerfPreviewNeuralButton),
                    ),
                    OutlinedButton.icon(
                      key: const Key('nerf3dgs-l1-export-neural'),
                      style: refusedActionStyle,
                      onPressed: () => _refuse(false),
                      icon: const Icon(Icons.file_download_off_outlined),
                      label: Text(i18n.nerfExportNeuralButton),
                    ),
                  ],
                ),
              ),
              if (statusText != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _buildSectionCard(
      palette: palette,
                    borderToken: statusIsRuntimeUnavailable
                        ? palette.statusWarn
                        : palette.statusError,
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        statusText,
                        key: const Key('nerf3dgs-l1-status'),
                        style: TextStyle(
                          color: Color(
                            statusIsRuntimeUnavailable
                                ? palette.statusWarn
                                : palette.statusError,
                          ),
                        ),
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

class _ReportView extends StatelessWidget {
  const _ReportView({required this.report});

  final Nerf3dgsInspectionReport report;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = Inspector3dRuntimeTransitions4PanelsI18n.of(context);
    final r = report;
    final rows = <String>[
      i18n.nerfRowSource(r.sourceLabel),
      i18n.nerfRowKind(r.kindLabel, r.kind.name),
      if (r.inspectionRefusalCode != null)
        i18n.nerfRowRefusalCode(r.inspectionRefusalCode!),
      if (r.plyFormatLabel != null) i18n.nerfRowPlyFormat(r.plyFormatLabel!),
      if (r.vertexCount != null) i18n.nerfRowVertexCount(r.vertexCount!),
      if (r.vertexProperties.isNotEmpty)
        i18n.nerfRowVertexProps(
          r.vertexProperties.length,
          r.vertexProperties.join(', '),
        ),
      if (r.kind == Nerf3dgsAssetKind.gaussianSplatPly)
        i18n.nerfRowDetectedSplat(r.detectedSplatProperties.join(', ')),
      if (r.kind == Nerf3dgsAssetKind.gaussianSplatPly &&
          r.missingSplatProperties.isNotEmpty)
        i18n.nerfRowMissingSplat(r.missingSplatProperties.join(', ')),
      if (r.sphericalHarmonicsRestCount > 0)
        i18n.nerfRowShRest(r.sphericalHarmonicsRestCount),
      if (r.boundingBox != null)
        i18n.nerfRowBounds(
          r.boundingBoxVertexSampleCount,
          '${r.boundingBox}',
        ),
      if (r.cameraRig != null)
        i18n.nerfRowCameraRig(
          r.cameraRig!.frameCount,
          r.cameraRig!.cameraAngleX,
        ),
      i18n.nerfRowRuntimeAvailable(r.runtimeAvailable),
      i18n.nerfOpenedLine(r.nerfOr3dgsOpened),
    ];
    final borderToken = r.inspectionRefusalCode == null
        ? palette.hairline
        : palette.statusError;
    return Material(
      color: Color(palette.surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(borderToken)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          key: const Key('nerf3dgs-l1-report'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              i18n.nerfReportHeading,
              style: TextStyle(
                color: Color(palette.textPrimary),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < rows.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  rows[i],
                  key: Key('nerf3dgs-l1-report-row-$i'),
                  style: TextStyle(
                    color: Color(palette.textPrimary),
                  ),
                ),
              ),
            if (r.warnings.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Material(
                  color: Color(palette.surface),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    side: BorderSide(
                      color: Color(palette.statusWarn),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      key: const Key('nerf3dgs-l1-report-warnings'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          i18n.nerfWarningsHeading,
                          style: TextStyle(
                            color: Color(palette.statusWarn),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        for (final w in r.warnings)
                          Text(
                            '· $w',
                            style: TextStyle(
                              color: Color(palette.textSecondary),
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
    );
  }
}
