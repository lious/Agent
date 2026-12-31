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
import 'package:studio_editor_ui/workbench_settings_progress_ux_3panels_i18n.dart';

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
  final locale = _settingsLocale(context);
  final backendNote = M64SettingsCapabilityStrings.localizeBackendCapabilityNote(
    locale,
    raw,
  );
  if (backendNote != null) return backendNote;
  if (locale == StudioUiLocale.zhHans) return raw;
  final generic = workbenchTr(
    context,
    failed ? 'media.externalFailed' : 'media.externalInfo',
  );
  return '$generic \u2068$raw\u2069';
}

const String _hwEncodeOffSuffix = M64SettingsCapabilityStrings.hwEncodeOffSuffix;
final RegExp _unverifiedDesktopReason = M64SettingsCapabilityStrings.unverifiedDesktopReasonPattern;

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
  available(M64SettingsCapabilityStrings.statusAvailable),
  degraded(M64SettingsCapabilityStrings.statusDegraded),
  unavailable(M64SettingsCapabilityStrings.statusUnavailable),
  unverified(M64SettingsCapabilityStrings.statusUnverified);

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
          label: M64SettingsCapabilityStrings.itemFilmstrip,
          status: hasFilmstrip
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.degraded,
          reason: hasFilmstrip ? M64SettingsCapabilityStrings.desktopFilmstripConnected : M64SettingsCapabilityStrings.desktopFilmstripFallback,
        ),
        ProfessionalCapabilityItem(
          id: 'waveform',
          label: M64SettingsCapabilityStrings.itemWaveform,
          status: hasWaveformCache || hasPcm
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.degraded,
          reason: hasWaveformCache || hasPcm
              ? M64SettingsCapabilityStrings.desktopWaveformConnected
              : M64SettingsCapabilityStrings.desktopWaveformFallback,
        ),
        const ProfessionalCapabilityItem(
          id: 'proxy',
          label: M64SettingsCapabilityStrings.itemProxy,
          status: ProfessionalCapabilityStatus.available,
          reason: M64SettingsCapabilityStrings.desktopProxyReason,
        ),
        ProfessionalCapabilityItem(
          id: 'pcm',
          label: M64SettingsCapabilityStrings.itemPcm,
          status: hasPcm
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.unavailable,
          reason: hasPcm ? M64SettingsCapabilityStrings.desktopPcmConnected : M64SettingsCapabilityStrings.desktopPcmFallback,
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
                    : M64SettingsCapabilityStrings.desktopAsrMissing),
        ),
        ProfessionalCapabilityItem(
          id: 'translation',
          label: M64SettingsCapabilityStrings.itemTranslation,
          status: hasTrans
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.unavailable,
          reason: hasTrans
              ? professional.captionTranslator.capabilityNote
              : (professional.captionTranslator.capabilityNote.isNotEmpty
                    ? professional.captionTranslator.capabilityNote
                    : M64SettingsCapabilityStrings.desktopTransMissing),
        ),
        ProfessionalCapabilityItem(
          id: 'localEncode',
          label: M64SettingsCapabilityStrings.itemLocalEncode,
          status: hasEncode
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.unavailable,
          reason: hasEncode
              ? '${professional.renderExecutor.capabilityNote}${M64SettingsCapabilityStrings.hwEncodeOffSuffix}'
              : professional.renderExecutor.capabilityNote,
        ),
        ProfessionalCapabilityItem(
          id: 'interchange',
          label: M64SettingsCapabilityStrings.itemInterchange,
          status: hasInterchangeFiles
              ? ProfessionalCapabilityStatus.available
              : ProfessionalCapabilityStatus.degraded,
          reason: hasInterchangeFiles
              ? M64SettingsCapabilityStrings.desktopInterchangeConnected
              : M64SettingsCapabilityStrings.desktopInterchangeFallback,
        ),
      ];
    }
    return const [
      ProfessionalCapabilityItem(
        id: 'filmstrip',
        label: M64SettingsCapabilityStrings.itemFilmstrip,
        status: ProfessionalCapabilityStatus.available,
        reason: M64SettingsCapabilityStrings.linuxFilmstrip,
      ),
      ProfessionalCapabilityItem(
        id: 'waveform',
        label: M64SettingsCapabilityStrings.itemWaveform,
        status: ProfessionalCapabilityStatus.available,
        reason: M64SettingsCapabilityStrings.linuxWaveform,
      ),
      ProfessionalCapabilityItem(
        id: 'proxy',
        label: M64SettingsCapabilityStrings.itemProxy,
        status: ProfessionalCapabilityStatus.available,
        reason: M64SettingsCapabilityStrings.linuxProxy,
      ),
      ProfessionalCapabilityItem(
        id: 'pcm',
        label: M64SettingsCapabilityStrings.itemPcm,
        status: ProfessionalCapabilityStatus.available,
        reason: M64SettingsCapabilityStrings.linuxPcm,
      ),
      ProfessionalCapabilityItem(
        id: 'asr',
        label: 'ASR',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: M64SettingsCapabilityStrings.linuxModelsMissing,
      ),
      ProfessionalCapabilityItem(
        id: 'translation',
        label: M64SettingsCapabilityStrings.itemTranslation,
        status: ProfessionalCapabilityStatus.unavailable,
        reason: M64SettingsCapabilityStrings.linuxModelsMissing,
      ),
      ProfessionalCapabilityItem(
        id: 'localEncode',
        label: M64SettingsCapabilityStrings.itemLocalEncode,
        status: ProfessionalCapabilityStatus.available,
        reason: M64SettingsCapabilityStrings.linuxLocalEncode,
      ),
      ProfessionalCapabilityItem(
        id: 'interchange',
        label: M64SettingsCapabilityStrings.itemInterchange,
        status: ProfessionalCapabilityStatus.available,
        reason: M64SettingsCapabilityStrings.linuxInterchange,
      ),
    ];
  }

  List<ProfessionalCapabilityItem> unverifiedDesktopItems(String osName) => [
    for (final spec in const [
      ('filmstrip', M64SettingsCapabilityStrings.itemFilmstrip),
      ('waveform', M64SettingsCapabilityStrings.itemWaveform),
      ('proxy', M64SettingsCapabilityStrings.itemProxy),
      ('pcm', M64SettingsCapabilityStrings.itemPcm),
      ('asr', 'ASR'),
      ('translation', M64SettingsCapabilityStrings.itemTranslation),
      ('localEncode', M64SettingsCapabilityStrings.itemLocalEncode),
      ('interchange', M64SettingsCapabilityStrings.itemInterchange),
    ])
      ProfessionalCapabilityItem(
        id: spec.$1,
        label: spec.$2,
        status: ProfessionalCapabilityStatus.unverified,
        reason: M64SettingsCapabilityStrings.unverifiedDesktopReason(osName),
      ),
  ];

  List<ProfessionalCapabilityItem> webItems(bool isCurrent) {
    final asrNote =
        (isCurrent &&
            professional != null &&
            professional.asrTranscriber.capabilityNote.isNotEmpty)
        ? professional.asrTranscriber.capabilityNote
        : M64SettingsCapabilityStrings.webAsrUnavailable;
    final transNote =
        (isCurrent &&
            professional != null &&
            professional.captionTranslator.capabilityNote.isNotEmpty)
        ? professional.captionTranslator.capabilityNote
        : M64SettingsCapabilityStrings.webTransUnavailable;
    final encodeNote =
        (isCurrent &&
            professional != null &&
            professional.renderExecutor.capabilityNote.isNotEmpty)
        ? professional.renderExecutor.capabilityNote
        : M64SettingsCapabilityStrings.webEncodeUnavailable;
    return [
      const ProfessionalCapabilityItem(
        id: 'filmstrip',
        label: M64SettingsCapabilityStrings.itemFilmstrip,
        status: ProfessionalCapabilityStatus.unavailable,
        reason: M64SettingsCapabilityStrings.webFilmstripUnavailable,
      ),
      const ProfessionalCapabilityItem(
        id: 'waveform',
        label: M64SettingsCapabilityStrings.itemWaveform,
        status: ProfessionalCapabilityStatus.unavailable,
        reason: M64SettingsCapabilityStrings.webWaveformUnavailable,
      ),
      const ProfessionalCapabilityItem(
        id: 'proxy',
        label: M64SettingsCapabilityStrings.itemProxy,
        status: ProfessionalCapabilityStatus.unavailable,
        reason: M64SettingsCapabilityStrings.webProxyUnavailable,
      ),
      const ProfessionalCapabilityItem(
        id: 'pcm',
        label: M64SettingsCapabilityStrings.itemPcm,
        status: ProfessionalCapabilityStatus.unavailable,
        reason: M64SettingsCapabilityStrings.webPcmUnavailable,
      ),
      ProfessionalCapabilityItem(
        id: 'asr',
        label: 'ASR',
        status: ProfessionalCapabilityStatus.unavailable,
        reason: asrNote,
      ),
      ProfessionalCapabilityItem(
        id: 'translation',
        label: M64SettingsCapabilityStrings.itemTranslation,
        status: ProfessionalCapabilityStatus.unavailable,
        reason: transNote,
      ),
      ProfessionalCapabilityItem(
        id: 'localEncode',
        label: M64SettingsCapabilityStrings.itemLocalEncode,
        status: ProfessionalCapabilityStatus.unavailable,
        reason: encodeNote,
      ),
      const ProfessionalCapabilityItem(
        id: 'interchange',
        label: M64SettingsCapabilityStrings.itemInterchange,
        status: ProfessionalCapabilityStatus.available,
        reason: M64SettingsCapabilityStrings.webInterchangeDegraded,
      ),
    ];
  }

  const mobileItems = <ProfessionalCapabilityItem>[
    ProfessionalCapabilityItem(
      id: 'filmstrip',
      label: M64SettingsCapabilityStrings.itemFilmstrip,
      status: ProfessionalCapabilityStatus.unavailable,
      reason: M64SettingsCapabilityStrings.mobileFilmstripUnavailable,
    ),
    ProfessionalCapabilityItem(
      id: 'waveform',
      label: M64SettingsCapabilityStrings.itemWaveform,
      status: ProfessionalCapabilityStatus.unavailable,
      reason: M64SettingsCapabilityStrings.mobileWaveformUnavailable,
    ),
    ProfessionalCapabilityItem(
      id: 'proxy',
      label: M64SettingsCapabilityStrings.itemProxy,
      status: ProfessionalCapabilityStatus.unavailable,
      reason: M64SettingsCapabilityStrings.mobileProxyUnavailable,
    ),
    ProfessionalCapabilityItem(
      id: 'pcm',
      label: M64SettingsCapabilityStrings.itemPcm,
      status: ProfessionalCapabilityStatus.unavailable,
      reason: M64SettingsCapabilityStrings.mobilePcmUnavailable,
    ),
    ProfessionalCapabilityItem(
      id: 'asr',
      label: 'ASR',
      status: ProfessionalCapabilityStatus.unavailable,
      reason: M64SettingsCapabilityStrings.mobileAsrUnavailable,
    ),
    ProfessionalCapabilityItem(
      id: 'translation',
      label: M64SettingsCapabilityStrings.itemTranslation,
      status: ProfessionalCapabilityStatus.unavailable,
      reason: M64SettingsCapabilityStrings.mobileTransUnavailable,
    ),
    ProfessionalCapabilityItem(
      id: 'localEncode',
      label: M64SettingsCapabilityStrings.itemLocalEncode,
      status: ProfessionalCapabilityStatus.unavailable,
      reason: M64SettingsCapabilityStrings.mobileEncodeUnavailable,
    ),
    ProfessionalCapabilityItem(
      id: 'interchange',
      label: M64SettingsCapabilityStrings.itemInterchange,
      status: ProfessionalCapabilityStatus.unverified,
      reason: M64SettingsCapabilityStrings.mobileInterchangeUnverified,
    ),
  ];

  return [
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.linuxDesktop,
      platformLabel: M64SettingsCapabilityStrings.platformLinux,
      isCurrentPlatform: profile.kind == StudioPlatformUxKind.linuxDesktop,
      items: linuxItems(profile.kind == StudioPlatformUxKind.linuxDesktop),
    ),
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.macOSDesktop,
      platformLabel: M64SettingsCapabilityStrings.platformMacOs,
      isCurrentPlatform: profile.kind == StudioPlatformUxKind.macOSDesktop,
      items: unverifiedDesktopItems('macOS'),
    ),
    PlatformCapabilityRow(
      kind: StudioPlatformUxKind.windowsDesktop,
      platformLabel: M64SettingsCapabilityStrings.platformWindows,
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
      platformLabel: M64SettingsCapabilityStrings.platformMobile,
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: Color(palette.textPrimary),
                          ),
                        ),
                        Directionality(
                          key: row.isCurrentPlatform
                              ? const Key('m64_settings_capability_technical_ltr')
                              : Key('m64_settings_capability_technical_ltr_${row.kind.name}'),
                          textDirection: TextDirection.ltr,
                          child: Text(
                            row.kind.name,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Color(palette.textSecondary),
                            ),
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
