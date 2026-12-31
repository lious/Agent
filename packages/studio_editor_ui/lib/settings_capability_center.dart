/// Settings and capability center: the six official settings panels in
/// one adaptive container / drawer, plus the P-032 per-platform professional
/// capability negotiation table. This library does not import dart:io.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'professional_workbench_controller.dart';
import 'professional_keymaps.dart';

import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/phase7_model_runtime_settings.dart';
import 'package:studio_editor_ui/workbench_locale.dart';

/// Slice 2: inherit an ancestor language scope, otherwise bind the shared
/// workbench locale store (the creation-home settings overlay sits outside
/// the hub language scope).
Widget _settingsLocaleScope(BuildContext context, WidgetBuilder builder) {
  if (WorkbenchLocaleScope.maybeOf(context) != null) {
    return Builder(builder: builder);
  }
  return WorkbenchLocaleHost(
    store: WorkbenchLocaleStore.shared,
    builder: builder,
  );
}

StudioUiLocale _settingsLocale(BuildContext context) =>
    WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;

String _settingsExternalText(
  BuildContext context,
  String raw, {
  bool failed = false,
}) {
  final key = WorkbenchCatalog.mediaSettingsFixedTextKey(raw);
  if (key != null) return workbenchTr(context, key);
  if (_settingsLocale(context) == StudioUiLocale.zhHans) return raw;
  final generic = workbenchTr(
    context,
    failed ? 'media.externalFailed' : 'media.externalInfo',
  );
  return '$generic \u2068$raw\u2069';
}

const String _hwEncodeOffSuffix = '（硬件编码未启用）';
final RegExp _unverifiedDesktopReason = RegExp(
  r'^与 Linux 共用端口代码，待 (.+) 真机实测（不写成已通过）$',
);

/// Display-only localization of capability reasons. Data stays unchanged.
String _capabilityReasonText(BuildContext context, String reason) {
  if (reason.endsWith(_hwEncodeOffSuffix) &&
      reason.length > _hwEncodeOffSuffix.length) {
    final note = reason.substring(0, reason.length - _hwEncodeOffSuffix.length);
    return workbenchTr(context, 'capability.hwEncodeOffSuffix', {
      'note': _settingsExternalText(context, note),
    });
  }
  final desktop = _unverifiedDesktopReason.firstMatch(reason);
  if (desktop != null) {
    return workbenchTr(context, 'capability.unverifiedDesktop', {
      'os': desktop.group(1)!,
    });
  }
  return _settingsExternalText(context, reason);
}

String _capabilityItemLabel(
  BuildContext context,
  ProfessionalCapabilityItem item,
) {
  final key = 'capability.item.${item.id}';
  if (WorkbenchCatalog.tables[StudioUiLocale.en]!.containsKey(key)) {
    return workbenchTr(context, key);
  }
  return item.label;
}

String _capabilityPlatformLabel(
  BuildContext context,
  PlatformCapabilityRow row,
) {
  final key = switch (row.kind) {
    StudioPlatformUxKind.linuxDesktop => 'capability.platform.linux',
    StudioPlatformUxKind.macOSDesktop => 'capability.platform.macos',
    StudioPlatformUxKind.windowsDesktop => 'capability.platform.windows',
    StudioPlatformUxKind.webDesktop => 'capability.platform.web',
    StudioPlatformUxKind.mobileCompact => 'capability.platform.mobile',
  };
  return workbenchTr(context, key);
}

String _capabilityStatusLabel(
  BuildContext context,
  ProfessionalCapabilityStatus status,
) => workbenchTr(context, 'capability.${status.name}');

/// Honest per-platform status for a professional workbench capability.
enum ProfessionalCapabilityStatus {
  available('可用'),
  degraded('降级'),
  unavailable('不可用'),
  unverified('未验证');

  const ProfessionalCapabilityStatus(this.label);
  final String label;
}

/// One capability entry inside a platform row.
final class ProfessionalCapabilityItem {
  const ProfessionalCapabilityItem({
    required this.id,
    required this.label,
    required this.status,
    required this.reason,
  });

  final String id;
  final String label;
  final ProfessionalCapabilityStatus status;
  final String reason;
}

/// One platform row in the P-032 cross-platform capability negotiation table.
final class PlatformCapabilityRow {
  const PlatformCapabilityRow({
    required this.kind,
    required this.platformLabel,
    required this.isCurrentPlatform,
    required this.items,
  });

  final StudioPlatformUxKind kind;
  final String platformLabel;
  final bool isCurrentPlatform;
  final List<ProfessionalCapabilityItem> items;
}

/// Builds the P-032 per-platform capability negotiation rows directly from
/// existing port capability notes without collapsing platforms into one row.
List<PlatformCapabilityRow> buildProfessionalCapabilityNegotiationRows({
  required StudioPlatformUxProfile profile,
  ProfessionalWorkbenchController? professional,
  bool hasWaveformCache = false,
  bool hasInterchangeFiles = false,
}) {
  List<ProfessionalCapabilityItem> linuxItems(bool isCurrent) {
    if (isCurrent && professional != null) {
      final hasFilmstrip = professional.filmstripCache != null;
      final hasPcm = professional.pcmLoader != null;
      final hasAsr = professional.asrTranscriber.supportsLocalInference;
      final hasTrans = professional.captionTranslator.isAvailable;
      final hasEncode = professional.renderExecutor.supportsLocalEncode;
      return [
        ProfessionalCapabilityItem(
          id: 'filmstrip',
          label: '抽帧',
          status: hasFilmstrip
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.degraded,
          reason: hasFilmstrip ? '本机抽帧缓存端口已接入' : '未注入本地抽帧缓存端口，回退参考帧瓦片（非解码帧）',
        ),
        ProfessionalCapabilityItem(
          id: 'waveform',
          label: '波形',
          status: hasWaveformCache || hasPcm
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.degraded,
          reason: hasWaveformCache || hasPcm
              ? '本机波形峰值/PCM 端口已接入'
              : '未注入本地波形峰值缓存，仅展示注入峰值或空波形',
        ),
        const ProfessionalCapabilityItem(
          id: 'proxy',
          label: '代理',
          status: ProfessionalCapabilityStatus.available,
          reason: '原生桌面支持代理转码计划与代理预览切换',
        ),
        ProfessionalCapabilityItem(
          id: 'pcm',
          label: 'PCM 加载',
          status: hasPcm
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.unavailable,
          reason: hasPcm ? '已接入本地 PCM 解码委托' : '未配置本地 PCM 解码委托，峰值缓存不能还原真实 PCM',
        ),
        ProfessionalCapabilityItem(
          id: 'asr',
          label: 'ASR',
          status: hasAsr
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.unavailable,
          reason: hasAsr
              ? professional.asrTranscriber.capabilityNote
              : (professional.asrTranscriber.capabilityNote.isNotEmpty
                    ? professional.asrTranscriber.capabilityNote
                    : '缺少 /workspace/models 本地 ASR 模型权重'),
        ),
        ProfessionalCapabilityItem(
          id: 'translation',
          label: '翻译',
          status: hasTrans
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.unavailable,
          reason: hasTrans
              ? professional.captionTranslator.capabilityNote
              : (professional.captionTranslator.capabilityNote.isNotEmpty
                    ? professional.captionTranslator.capabilityNote
                    : '缺少 /workspace/models 本地翻译模型权重'),
        ),
        ProfessionalCapabilityItem(
          id: 'localEncode',
          label: '本地编码',
          status: hasEncode
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.unavailable,
          reason: hasEncode
              ? '${professional.renderExecutor.capabilityNote}（硬件编码未启用）'
              : professional.renderExecutor.capabilityNote,
        ),
        ProfessionalCapabilityItem(
          id: 'interchange',
          label: '文件互通端口',
          status: hasInterchangeFiles
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.degraded,
          reason: hasInterchangeFiles
              ? '本机文件保存/打开与文本互通端口可用'
              : '文本互通可用；本机文件选择器端口未注入',
        ),
      ];
    }
    return const [
      ProfessionalCapabilityItem(
        id: 'filmstrip',
        label: '抽帧',
        status: ProfessionalCapabilityStatus.available,
        reason: '云端 Linux 本机 FFmpeg 抽帧缓存可用',
      ),
      ProfessionalCapabilityItem(
        id: 'waveform',
        label: '波形',
        status: ProfessionalCapabilityStatus.available,
        reason: '云端 Linux 本机波形峰值缓存可用',
      ),
      ProfessionalCapabilityItem(
        id: 'proxy',
        label: '代理',
        status: ProfessionalCapabilityStatus.available,
        reason: '云端 Linux 本地代理转码与预览切换可用',
      ),
      ProfessionalCapabilityItem(
        id: 'pcm',
        label: 'PCM 加载',
        status: ProfessionalCapabilityStatus.available,
        reason: '云端 Linux 本机 PCM 加载端口可用',
      ),
      ProfessionalCapabilityItem(
        id: 'asr',
        label: 'ASR',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: '缺少 /workspace/models 时不可用',
      ),
      ProfessionalCapabilityItem(
        id: 'translation',
        label: '翻译',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: '缺少 /workspace/models 时不可用',
      ),
      ProfessionalCapabilityItem(
        id: 'localEncode',
        label: '本地编码',
        status: ProfessionalCapabilityStatus.available,
        reason: '本地软件编码可用；硬件编码未启用',
      ),
      ProfessionalCapabilityItem(
        id: 'interchange',
        label: '文件互通端口',
        status: ProfessionalCapabilityStatus.available,
        reason: '文本互通与本机文件端口可用',
      ),
    ];
  }

  List<ProfessionalCapabilityItem> unverifiedDesktopItems(String osName) => [
    for (final spec in const [
      ('filmstrip', '抽帧'),
      ('waveform', '波形'),
      ('proxy', '代理'),
      ('pcm', 'PCM 加载'),
      ('asr', 'ASR'),
      ('translation', '翻译'),
      ('localEncode', '本地编码'),
      ('interchange', '文件互通端口'),
    ])
      ProfessionalCapabilityItem(
        id: spec.$1,
        label: spec.$2,
        status: ProfessionalCapabilityStatus.unverified,
        reason: '与 Linux 共用端口代码，待 $osName 真机实测（不写成已通过）',
      ),
  ];

  List<ProfessionalCapabilityItem> webItems(bool isCurrent) {
    final asrNote =
        (isCurrent &&
            professional != null &&
            professional.asrTranscriber.capabilityNote.isNotEmpty)
        ? professional.asrTranscriber.capabilityNote
        : 'Web 浏览器沙箱不支持本地 Whisper/ASR 推理，不可用';
    final transNote =
        (isCurrent &&
            professional != null &&
            professional.captionTranslator.capabilityNote.isNotEmpty)
        ? professional.captionTranslator.capabilityNote
        : 'Web 浏览器沙箱不支持本地字幕翻译模型，不可用';
    final encodeNote =
        (isCurrent &&
            professional != null &&
            professional.renderExecutor.capabilityNote.isNotEmpty)
        ? professional.renderExecutor.capabilityNote
        : 'Web 端无本地 FFmpeg 进程与本地导出路径，本地编码不可用';
    return [
      const ProfessionalCapabilityItem(
        id: 'filmstrip',
        label: '抽帧',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: 'Web 端无本地 FFmpeg 抽帧进程，不可用',
      ),
      const ProfessionalCapabilityItem(
        id: 'waveform',
        label: '波形',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: 'Web 端无本地 FFmpeg 波形提取进程，不可用',
      ),
      const ProfessionalCapabilityItem(
        id: 'proxy',
        label: '代理',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: 'Web 端无本地代理转码进程与磁盘目录，不可用',
      ),
      const ProfessionalCapabilityItem(
        id: 'pcm',
        label: 'PCM 加载',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: 'Web 端无本地文件 PCM 解码委托，不可用',
      ),
      ProfessionalCapabilityItem(
        id: 'asr',
        label: 'ASR',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: asrNote,
      ),
      ProfessionalCapabilityItem(
        id: 'translation',
        label: '翻译',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: transNote,
      ),
      ProfessionalCapabilityItem(
        id: 'localEncode',
        label: '本地编码',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: encodeNote,
      ),
      const ProfessionalCapabilityItem(
        id: 'interchange',
        label: '文件互通端口',
        status: ProfessionalCapabilityStatus.available,
        reason: '文本互通与参数编辑可用；本地文件路径直写不可用',
      ),
    ];
  }

  const mobileItems = <ProfessionalCapabilityItem>[
    ProfessionalCapabilityItem(
      id: 'filmstrip',
      label: '抽帧',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: '桌面本地 FFmpeg 抽帧端口在移动端不可用',
    ),
    ProfessionalCapabilityItem(
      id: 'waveform',
      label: '波形',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: '桌面本地 FFmpeg 波形端口在移动端不可用',
    ),
    ProfessionalCapabilityItem(
      id: 'proxy',
      label: '代理',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: '桌面本地代理转码端口在移动端不可用',
    ),
    ProfessionalCapabilityItem(
      id: 'pcm',
      label: 'PCM 加载',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: '桌面本地 PCM 解码端口在移动端不可用',
    ),
    ProfessionalCapabilityItem(
      id: 'asr',
      label: 'ASR',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: '桌面本地 Whisper/ASR 端口在移动端不可用',
    ),
    ProfessionalCapabilityItem(
      id: 'translation',
      label: '翻译',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: '桌面本地翻译模型端口在移动端不可用',
    ),
    ProfessionalCapabilityItem(
      id: 'localEncode',
      label: '本地编码',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: '桌面本地 FFmpeg 编码端口在移动端不可用',
    ),
    ProfessionalCapabilityItem(
      id: 'interchange',
      label: '文件互通端口',
      status: ProfessionalCapabilityStatus.unverified,
      reason: '触屏手势、读屏与真机文件互通均无真机证据，未验证',
    ),
  ];

  return [
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.linuxDesktop,
      platformLabel: '原生桌面·云端 Linux',
      isCurrentPlatform: profile.kind == StudioPlatformUxKind.linuxDesktop,
      items: linuxItems(profile.kind == StudioPlatformUxKind.linuxDesktop),
    ),
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.macOSDesktop,
      platformLabel: '原生桌面·macOS',
      isCurrentPlatform: profile.kind == StudioPlatformUxKind.macOSDesktop,
      items: unverifiedDesktopItems('macOS'),
    ),
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.windowsDesktop,
      platformLabel: '原生桌面·Windows',
      isCurrentPlatform: profile.kind == StudioPlatformUxKind.windowsDesktop,
      items: unverifiedDesktopItems('Windows'),
    ),
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.webDesktop,
      platformLabel: 'Web（apps/studio_web）',
      isCurrentPlatform: profile.kind == StudioPlatformUxKind.webDesktop,
      items: webItems(profile.kind == StudioPlatformUxKind.webDesktop),
    ),
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.mobileCompact,
      platformLabel: '移动端（iOS / Android）',
      isCurrentPlatform: profile.kind == StudioPlatformUxKind.mobileCompact,
      items: mobileItems,
    ),
  ];
}

/// P-032 cross-platform professional capability negotiation table widget.
class ProfessionalCapabilityNegotiationTable extends StatelessWidget {
  const ProfessionalCapabilityNegotiationTable({
    super.key,
    required this.profile,
    this.professional,
    this.hasWaveformCache = false,
    this.hasInterchangeFiles = false,
  });

  final StudioPlatformUxProfile profile;
  final ProfessionalWorkbenchController? professional;
  final bool hasWaveformCache;
  final bool hasInterchangeFiles;

  Color _statusColor(
    EditingBayPalette palette,
    ProfessionalCapabilityStatus status,
  ) => Color(switch (status) {
    ProfessionalCapabilityStatus.available => palette.statusOk,
    ProfessionalCapabilityStatus.degraded => palette.statusWarn,
    ProfessionalCapabilityStatus.unavailable => palette.statusError,
    ProfessionalCapabilityStatus.unverified => palette.disabled,
  });

  @override
  Widget build(BuildContext context) =>
      _settingsLocaleScope(context, _buildScoped);

  Widget _buildScoped(BuildContext context) {
    final theme = Theme.of(context);
    final palette = EditingBayPalette.of(context);
    final rows = buildProfessionalCapabilityNegotiationRows(
      profile: profile,
      professional: professional,
      hasWaveformCache: hasWaveformCache,
      hasInterchangeFiles: hasInterchangeFiles,
    );
    return Card(
      key: const Key('pro-capability-negotiation-table'),
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              workbenchTr(context, 'settings.capabilityTable'),
              style: theme.textTheme.titleMedium?.copyWith(
                color: Color(palette.textPrimary),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              workbenchTr(context, 'settings.capabilityIntro'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: Color(palette.textSecondary),
              ),
            ),
            const SizedBox(height: 10),
            for (final row in rows)
              Container(
                key: Key('capability-platform-row-${row.kind.name}'),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: row.isCurrentPlatform
                        ? Color(palette.accent)
                        : Color(palette.hairline),
                    width: row.isCurrentPlatform ? 2 : 1,
                  ),
                  color: row.isCurrentPlatform
                      ? Color(palette.accent).withValues(alpha: 0.12)
                      : Color(palette.surface),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _capabilityPlatformLabel(context, row),
                          textDirection: TextDirection.ltr,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Color(palette.textPrimary),
                          ),
                        ),
                        if (row.isCurrentPlatform)
                          Container(
                            key: Key(
                              'capability-platform-current-${row.kind.name}',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Color(palette.accent),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              workbenchTr(context, 'settings.currentPlatform'),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Color(palette.onAccent),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    for (final item in row.items)
                      Padding(
                        key: Key('capability-item-${row.kind.name}-${item.id}'),
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: LayoutBuilder(
                          builder: (context, constraints) => Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: constraints.maxWidth < 400
                                    ? constraints.maxWidth * 0.26
                                    : 84,
                                child: Text(
                                  _capabilityItemLabel(context, item),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: Color(palette.textPrimary),
                                  ),
                                ),
                              ),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth < 400
                                      ? constraints.maxWidth * 0.36
                                      : double.infinity,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  margin: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _statusColor(
                                      palette,
                                      item.status,
                                    ).withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                      color: _statusColor(palette, item.status),
                                    ),
                                  ),
                                  child: Text(
                                    _capabilityStatusLabel(
                                      context,
                                      item.status,
                                    ),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: _statusColor(palette, item.status),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  _capabilityReasonText(context, item.reason),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Color(palette.textSecondary),
                                  ),
                                ),
                              ),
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

class SettingsCapabilityCenter extends StatefulWidget {
  const SettingsCapabilityCenter({
    super.key,
    required this.profile,
    required this.controllers,
    required this.onClose,
    this.professional,
    this.hasWaveformCache = false,
    this.hasInterchangeFiles = false,
    this.selected,
    this.onSelect,
  });

  final ProfessionalWorkbenchController? professional;
  final bool hasWaveformCache;
  final bool hasInterchangeFiles;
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
  bool _showCapabilities = false;
  bool _languagePickerOpen = false;
  final FocusNode _languageToggleFocus = FocusNode(
    debugLabel: 'settings-language-toggle',
  );

  @override
  void dispose() {
    _languageToggleFocus.dispose();
    super.dispose();
  }

  Widget _buildNavList(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      children: [
        ListTile(
          key: const Key('pro-capability-negotiation'),
          minTileHeight: EditingBayTokens.minTouch,
          selected:
              _showCapabilities || (!_showKeymaps && widget.selected == null),
          title: Text(workbenchTr(context, 'settings.capabilityTable')),
          onTap: () => setState(() {
            _showKeymaps = false;
            _showCapabilities = true;
          }),
        ),
        if (widget.professional != null)
          ListTile(
            key: const Key('pro-keymap-settings'),
            minTileHeight: EditingBayTokens.minTouch,
            selected: _showKeymaps,
            title: Text(workbenchTr(context, 'settings.keymaps')),
            onTap: () => setState(() {
              _showKeymaps = true;
              _showCapabilities = false;
            }),
          ),
        for (final entry in settingsCenterEntries)
          ListTile(
            key: Key('settings-entry-${entry.name}'),
            minTileHeight: EditingBayTokens.minTouch,
            selected:
                !_showKeymaps && !_showCapabilities && widget.selected == entry,
            title: Text(workbenchFeatureTitle(context, entry)),
            onTap: () {
              if (_showKeymaps || _showCapabilities) {
                setState(() {
                  _showKeymaps = false;
                  _showCapabilities = false;
                });
              }
              widget.onSelect?.call(entry);
            },
          ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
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
          else if (_showCapabilities || widget.selected == null)
            ProfessionalCapabilityNegotiationTable(
              profile: widget.profile,
              professional: widget.professional,
              hasWaveformCache: widget.hasWaveformCache,
              hasInterchangeFiles: widget.hasInterchangeFiles,
            )
          else
            widget.controllers.buildPanel(widget.selected!),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      _settingsLocaleScope(context, _buildScoped);

  Widget _buildScoped(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    final shortViewport = MediaQuery.sizeOf(context).height < 600;
    return Material(
      color: Color(palette.surface),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              key: const Key('settings-capability-center'),
              title: Text(
                workbenchTr(context, 'common.settingsCapabilities'),
                style: TextStyle(color: Color(palette.textPrimary)),
              ),
              subtitle: Text(
                _settingsExternalText(
                  context,
                  widget.profile.draftStorageLabel,
                ),
                style: TextStyle(color: Color(palette.textSecondary)),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CallbackShortcuts(
                    bindings: <ShortcutActivator, VoidCallback>{
                      if (_languagePickerOpen)
                        const SingleActivator(LogicalKeyboardKey.escape): () {
                          setState(() => _languagePickerOpen = false);
                          _languageToggleFocus.requestFocus();
                        },
                    },
                    child: IconButton(
                      key: const Key('settings-language-toggle'),
                      focusNode: _languageToggleFocus,
                      constraints: const BoxConstraints(
                        minWidth: EditingBayTokens.minTouch,
                        minHeight: EditingBayTokens.minTouch,
                      ),
                      tooltip: workbenchTr(context, 'language.label'),
                      isSelected: _languagePickerOpen,
                      onPressed: () => setState(
                        () => _languagePickerOpen = !_languagePickerOpen,
                      ),
                      icon: const Icon(Icons.language),
                    ),
                  ),
                  IconButton(
                    key: const Key('settings-close'),
                    constraints: const BoxConstraints(
                      minWidth: EditingBayTokens.minTouch,
                      minHeight: EditingBayTokens.minTouch,
                    ),
                    tooltip: workbenchTr(context, 'common.close'),
                    onPressed: widget.onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            if (_languagePickerOpen)
              WorkbenchLanguagePickerBar(
                store: store,
                maxHeight: shortViewport ? 96 : 144,
                returnFocusNode: _languageToggleFocus,
                onClose: () {
                  if (mounted) setState(() => _languagePickerOpen = false);
                },
              ),
            if (widget.profile.showWebBrowserDraftBanner)
              ListTile(
                key: const Key('settings-web-boundary'),
                leading: const Icon(Icons.info_outline),
                title: Text(workbenchTr(context, 'settings.webBoundary')),
                subtitle: Text(
                  workbenchTr(context, 'settings.webBoundaryNote'),
                ),
              ),
            if (widget.profile.showLocalDraftDirectory)
              ListTile(
                key: const Key('settings-local-drafts'),
                leading: const Icon(Icons.folder_outlined),
                title: Text(workbenchTr(context, 'settings.localDrafts')),
                subtitle: Text(
                  _settingsExternalText(
                    context,
                    widget.profile.draftStorageLabel,
                  ),
                  textDirection: TextDirection.ltr,
                ),
              ),
            if (widget.profile.showLocalModelAndHardwareCapabilities)
              ListTile(
                key: const Key('settings-local-capabilities'),
                leading: const Icon(Icons.memory_outlined),
                title: Text(workbenchTr(context, 'settings.localModels')),
                subtitle: Text(
                  workbenchTr(context, 'settings.localModelsNote'),
                ),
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
                          child: _buildNavList(context),
                        ),
                        const Divider(height: 1),
                        Expanded(child: _buildBody(context)),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      SizedBox(width: 240, child: _buildNavList(context)),
                      const VerticalDivider(width: 1),
                      Expanded(child: _buildBody(context)),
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
  bool hasWaveformCache = false,
  bool hasInterchangeFiles = false,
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
                  hasWaveformCache: hasWaveformCache,
                  hasInterchangeFiles: hasInterchangeFiles,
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
