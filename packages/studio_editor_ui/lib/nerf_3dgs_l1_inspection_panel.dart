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
import 'package:studio_preview_3d/studio_preview_3d.dart';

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
  String? _status;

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
    setState(() {
      _report = report;
      _status = report.inspectionRefusalCode == null
          ? null
          : '检视被拒绝：${report.inspectionRefusalCode}';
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
        _status = '宿主选择器读取失败：$nerf3dgsUnrecognizedAsset；工程未改动';
      });
      return;
    }
    if (text == null || !mounted) return; // cancelled
    _paste.text = text;
    _inspectText(text, '宿主选择器');
  }

  void _inspectPasted() {
    final text = _paste.text;
    if (text.trim().isEmpty) {
      setState(() {
        _report = null;
        _status = '未提供内容：请粘贴 PLY 头 / NeRF 清单文本（$nerf3dgsEmptyInput）';
      });
      return;
    }
    _inspectText(text, '内联粘贴');
  }

  void _refuse(String action) {
    final refusal =
        (_report ??
                const Nerf3dgsInspectionReport(
                  kind: Nerf3dgsAssetKind.unknown,
                  inspected: false,
                  sourceLabel: 'none',
                ))
            .requestRuntime(action);
    setState(() => _status = refusal.message);
  }

  void _clear() {
    setState(() {
      _paste.clear();
      _cameraRig.clear();
      _report = null;
      _status = null;
    });
  }

  (String, int) _statusBadgeSpec() {
    final status = _status;
    final report = _report;
    if (status != null && status.contains(nerf3dgsRuntimeNotAvailable)) {
      return ('运行时未开放', EditingBayTokens.statusWarn);
    }
    if ((report?.inspectionRefusalCode != null) || status != null) {
      return ('检视拒绝', EditingBayTokens.statusError);
    }
    if (report != null) {
      return ('已检视 · ${report.kind.name}', EditingBayTokens.statusOk);
    }
    return ('L1 就绪', EditingBayTokens.statusInfo);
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
    required Widget child,
    int borderToken = EditingBayTokens.hairline,
  }) {
    return Material(
      color: const Color(EditingBayTokens.surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(borderToken)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    final (badgeLabel, badgeToken) = _statusBadgeSpec();
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    final secondaryButtonStyle = OutlinedButton.styleFrom(
      minimumSize: _touch,
      backgroundColor: const Color(EditingBayTokens.surface),
      foregroundColor: const Color(EditingBayTokens.textPrimary),
      side: const BorderSide(color: Color(EditingBayTokens.hairline)),
    );
    final refusedActionStyle = OutlinedButton.styleFrom(
      minimumSize: _touch,
      foregroundColor: const Color(EditingBayTokens.disabled),
      side: const BorderSide(color: Color(EditingBayTokens.hairline)),
    );
    final statusIsRuntimeUnavailable =
        _status != null && _status!.contains(nerf3dgsRuntimeNotAvailable);

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Material(
        key: const Key('nerf3dgs-l1-panel'),
        color: const Color(EditingBayTokens.surface),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: Color(EditingBayTokens.hairline)),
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
                  const Text(
                    'NeRF / 3DGS 元数据检视（L1）',
                    key: Key('nerf3dgs-l1-title'),
                    style: TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  Material(
                    key: const Key('nerf3dgs-l1-status-badge'),
                    color: const Color(EditingBayTokens.surfaceRaised),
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
              const Text(
                '仅读取 PLY 头 / NeRF 清单的声明式元数据（格式、顶点数、高斯属性、包围盒、相机环）。'
                '不加载权重、不联网、不渲染。',
                key: Key('nerf3dgs-l1-scope'),
                style: TextStyle(color: Color(EditingBayTokens.textSecondary)),
              ),
              const SizedBox(height: 10),
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('nerf3dgs-l1-refusal-banner'),
                  leading: const Icon(
                    Icons.block,
                    color: Color(EditingBayTokens.statusWarn),
                  ),
                  title: const Text(
                    'NeRF/3DGS 运行时未开放 · $nerf3dgsRuntimeNotAvailable',
                    style: TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                    ),
                  ),
                  subtitle: const Text(
                    'L2 GPU 高斯溅射光栅 / 神经场推理尚未接入；上方 L0 为 3D 线框 / 受限 glTF 预览，'
                    '不是 NeRF/3DGS。nerfOr3dgsOpened = false。',
                    style: TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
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
                    label: 'L0：3D 线框 / 受限 glTF 预览',
                    backgroundToken: EditingBayTokens.surfaceRaised,
                    foregroundToken: EditingBayTokens.textSecondary,
                    borderToken: EditingBayTokens.hairline,
                  ),
                  _buildTierBadge(
                    key: const Key('nerf3dgs-l1-chip-l1'),
                    label: 'L1：元数据检视（本面板）',
                    backgroundToken: EditingBayTokens.accent,
                    foregroundToken: EditingBayTokens.onAccent,
                    borderToken: EditingBayTokens.accent,
                  ),
                  _buildTierBadge(
                    key: const Key('nerf3dgs-l1-chip-l2'),
                    label: 'L2：GPU splat 光栅 · 未开放',
                    backgroundToken: EditingBayTokens.surfaceRaised,
                    foregroundToken: EditingBayTokens.statusWarn,
                    borderToken: EditingBayTokens.statusWarn,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _buildSectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: const Key('nerf3dgs-l1-paste'),
                      controller: _paste,
                      minLines: 4,
                      maxLines: 10,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: '粘贴 PLY 头 / 3DGS PLY / NeRF 清单（JSON）文本',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('nerf3dgs-l1-camera-rig'),
                      controller: _cameraRig,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        labelText: '可选：旁路相机环 JSON（transforms.json）',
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
                            backgroundColor: const Color(
                              EditingBayTokens.accent,
                            ),
                            foregroundColor: const Color(
                              EditingBayTokens.onAccent,
                            ),
                          ),
                          onPressed: _inspectPasted,
                          icon: const Icon(Icons.fact_check_outlined),
                          label: const Text('检视元数据'),
                        ),
                        if (widget.headerTextPicker != null)
                          OutlinedButton.icon(
                            key: const Key('nerf3dgs-l1-pick'),
                            style: secondaryButtonStyle,
                            onPressed: _pick,
                            icon: const Icon(Icons.folder_open),
                            label: const Text('从宿主选择器读取'),
                          ),
                        OutlinedButton(
                          key: const Key('nerf3dgs-l1-clear'),
                          style: secondaryButtonStyle,
                          onPressed: _clear,
                          child: const Text('清空'),
                        ),
                      ],
                    ),
                    if (widget.headerTextPicker == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          '宿主未注入文件选择器：请在上方粘贴文本（Web 安全回退）。',
                          key: Key('nerf3dgs-l1-no-picker-hint'),
                          style: TextStyle(
                            color: Color(EditingBayTokens.textSecondary),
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
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const Key('nerf3dgs-l1-preview-neural'),
                      style: refusedActionStyle,
                      onPressed: () => _refuse('预览神经画面'),
                      icon: const Icon(Icons.visibility_off_outlined),
                      label: const Text('预览神经画面（不可用）'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('nerf3dgs-l1-export-neural'),
                      style: refusedActionStyle,
                      onPressed: () => _refuse('导出烧录神经画面'),
                      icon: const Icon(Icons.file_download_off_outlined),
                      label: const Text('导出烧录（不可用）'),
                    ),
                  ],
                ),
              ),
              if (_status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _buildSectionCard(
                    borderToken: statusIsRuntimeUnavailable
                        ? EditingBayTokens.statusWarn
                        : EditingBayTokens.statusError,
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _status!,
                        key: const Key('nerf3dgs-l1-status'),
                        style: TextStyle(
                          color: Color(
                            statusIsRuntimeUnavailable
                                ? EditingBayTokens.statusWarn
                                : EditingBayTokens.statusError,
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
    final r = report;
    final rows = <String>[
      '来源：${r.sourceLabel}',
      '分类：${r.kindLabel}（${r.kind.name}）',
      if (r.inspectionRefusalCode != null) '检视拒绝码：${r.inspectionRefusalCode}',
      if (r.plyFormatLabel != null) 'PLY 格式：${r.plyFormatLabel}',
      if (r.vertexCount != null) '顶点数 vertexCount：${r.vertexCount}',
      if (r.vertexProperties.isNotEmpty)
        '顶点属性（${r.vertexProperties.length}）：${r.vertexProperties.join(', ')}',
      if (r.kind == Nerf3dgsAssetKind.gaussianSplatPly)
        '检出高斯属性：${r.detectedSplatProperties.join(', ')}',
      if (r.kind == Nerf3dgsAssetKind.gaussianSplatPly &&
          r.missingSplatProperties.isNotEmpty)
        '缺少高斯属性：${r.missingSplatProperties.join(', ')}',
      if (r.sphericalHarmonicsRestCount > 0)
        'SH 高阶系数 f_rest_*：${r.sphericalHarmonicsRestCount}',
      if (r.boundingBox != null)
        '包围盒（${r.boundingBoxVertexSampleCount} 顶点）：${r.boundingBox}',
      if (r.cameraRig != null)
        '相机环：${r.cameraRig!.frameCount} 帧'
            '${r.cameraRig!.cameraAngleX == null ? '' : '，camera_angle_x ${r.cameraRig!.cameraAngleX!.toStringAsFixed(4)}'}',
      '运行时可用 runtimeAvailable：${r.runtimeAvailable}',
      'nerfOr3dgsOpened：${r.nerfOr3dgsOpened}',
    ];
    final borderToken = r.inspectionRefusalCode == null
        ? EditingBayTokens.hairline
        : EditingBayTokens.statusError;
    return Material(
      color: const Color(EditingBayTokens.surfaceRaised),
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
            const Text(
              '检视结果',
              style: TextStyle(
                color: Color(EditingBayTokens.textPrimary),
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
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
              ),
            if (r.warnings.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Material(
                  color: const Color(EditingBayTokens.surface),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    side: const BorderSide(
                      color: Color(EditingBayTokens.statusWarn),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      key: const Key('nerf3dgs-l1-report-warnings'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          '提示：',
                          style: TextStyle(
                            color: Color(EditingBayTokens.statusWarn),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        for (final w in r.warnings)
                          Text(
                            '· $w',
                            style: const TextStyle(
                              color: Color(EditingBayTokens.textSecondary),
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
