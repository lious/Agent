/// Increment 4.90 professional dark editing-bay theme and design tokens.
/// This library does not import dart:io and can be used by Linux and Web.
/// It does not rewrite FoundationApp into a four-zone product UI, does
/// not replace the frozen 12D [WorkbenchVisualAuditor] catalog colors,
/// and does not claim I-055, I-061, V-026, real-device, or store-release
/// acceptance.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// Semantic status. Color is never the only channel; [label] must stay visible.
enum EditingBayStatus {
  ok('status.ok', 'OK'),
  warn('status.warn', 'Warning'),
  error('status.error', 'Error'),
  info('status.info', 'Info');

  const EditingBayStatus(this.messageKey, this.label);
  final String messageKey;
  final String label;
}

/// Official 4.72–4.89 workbench editor panels covered by this theme.
enum EditingBayPanelId {
  modelPackManager(
    'model-pack-manager-panel',
    'Model packs and AI capability readiness',
    Icons.inventory_2_outlined,
  ),
  aiExecution(
    'ai-workbench-action-panel',
    'AI workbench actions',
    Icons.auto_awesome_outlined,
  ),
  collabConflict(
    'collab-edit-panel',
    'Cross-device edit proposals',
    Icons.merge_outlined,
  ),
  subscriptionPaywall(
    'subscription-paywall-panel',
    'Subscription and entitlements',
    Icons.payments_outlined,
  ),
  cloudQuota(
    'cloud-jobs-quota-panel',
    'Cloud jobs and budget',
    Icons.cloud_outlined,
  ),
  compliancePreflight(
    'release-compliance-panel',
    'Store release compliance',
    Icons.policy_outlined,
  ),
  audioLoudness(
    'audio-loudness-limiter-panel',
    'Loudness and true-peak limiter',
    Icons.graphic_eq_outlined,
  ),
  localeAccessibility(
    'locale-accessibility-panel',
    'Locale, RTL, and accessibility',
    Icons.language_outlined,
  ),
  hdrColor(
    'hdr-color-capability-panel',
    'HDR / color capability',
    Icons.tonality_outlined,
  ),
  preview3d('preview-3d-panel', 'glTF / 3D preview', Icons.view_in_ar_outlined),
  hwCodec(
    'hw-codec-diagnostics-panel',
    'Hardware codec ports',
    Icons.memory_outlined,
  ),
  qaErase(
    'qa-erase-workbench-panel',
    'QA and erase workbench',
    Icons.healing_outlined,
  );

  const EditingBayPanelId(this.panelKey, this.title, this.icon);
  final String panelKey;
  final String title;
  final IconData icon;
}

/// Professional dark editing-bay tokens. Contrast is WCAG AA 4.5:1 on
/// the documented pairings. These are a new implementable token layer;
/// they do not amend the frozen Increment 2.22 command-workbench catalog
/// (ink on paper).
final class EditingBayTokens {
  const EditingBayTokens._();

  static const canvas = 0xFF12141A;
  static const surface = 0xFF1B1E28;
  static const surfaceRaised = 0xFF242833;
  static const hairline = 0xFF4A5163;
  static const accent = 0xFF8EC0FF;
  static const onAccent = 0xFF0B1220;
  static const textPrimary = 0xFFF4F6FA;
  static const textSecondary = 0xFFC8CEDA;
  static const statusOk = 0xFF8ED9A4;
  static const statusWarn = 0xFFE8C15A;
  static const statusError = 0xFFFF9A94;
  static const statusInfo = 0xFF8EC0FF;
  static const focusRing = 0xFFC5DCFF;
  static const disabled = 0xFF8A909C;

  static const iconSize = 20.0;
  static const iconSizePanel = 22.0;
  static const minTouch = minTouchLogicalPx;
  static const chromeFeedbackMs = 120;
  static const chromeEmphasisMs = 180;
  static const cardRadius = 8.0;

  static int colorFor(EditingBayStatus status) => switch (status) {
    EditingBayStatus.ok => statusOk,
    EditingBayStatus.warn => statusWarn,
    EditingBayStatus.error => statusError,
    EditingBayStatus.info => statusInfo,
  };

  /// 0xRRGGBB pairings used by the 12D auditor and unit tests.
  static const contrastPairs = <(int, int)>[
    (textPrimary, surface),
    (textSecondary, surface),
    (textPrimary, surfaceRaised),
    (textSecondary, surfaceRaised),
    (textPrimary, canvas),
    (accent, surface),
    (onAccent, accent),
    (statusOk, surface),
    (statusWarn, surface),
    (statusError, surface),
    (statusInfo, surface),
    (focusRing, surface),
    (disabled, surface),
  ];

  static bool contrastIsAccessible(int foreground, int background) =>
      WorkbenchVisualAuditor.contrastRatio(foreground, background) + 1e-9 >=
      minTextContrast;

  static void auditContrast() {
    for (final pair in contrastPairs) {
      if (!contrastIsAccessible(pair.$1, pair.$2)) {
        throw StateError(
          'editing-bay contrast ${pair.$1.toRadixString(16)} on '
          '${pair.$2.toRadixString(16)} is below $minTextContrast:1',
        );
      }
    }
  }

  /// I-055 high-contrast app theme (white surface / black ink) must not
  /// be overwritten by the dark bay theme.
  static bool looksLikeHighContrast(ThemeData theme) {
    // Match the official I-055 themeOr high-contrast scheme only
    // (paper white, ink black, black primary, #7A0000 error). A
    // seeded Material light theme must not be mistaken for it.
    final cs = theme.colorScheme;
    int rgb(Color color) => color.toARGB32() & 0xFFFFFF;
    return cs.brightness == Brightness.light &&
        rgb(cs.surface) == 0xFFFFFF &&
        rgb(cs.onSurface) == 0x000000 &&
        rgb(cs.primary) == 0x000000 &&
        rgb(cs.error) == 0x7A0000;
  }

  static ThemeData themeData({bool highContrast = false}) {
    if (highContrast) return highContrastDarkThemeData();
    return _buildTheme(
      canvas: const Color(canvas),
      surface: const Color(surface),
      raised: const Color(surfaceRaised),
      hairline: const Color(hairline),
      accent: const Color(accent),
      onAccent: const Color(onAccent),
      text: const Color(textPrimary),
      textMuted: const Color(textSecondary),
      error: const Color(statusError),
      onError: const Color(onAccent),
      focus: const Color(focusRing),
      disabled: const Color(disabled),
    );
  }

  static ThemeData highContrastDarkThemeData() {
    const ink = Color(0xFFFFFFFF);
    const paper = Color(0xFF000000);
    const raised = Color(0xFF101010);
    const line = Color(0xFFB0B0B0);
    const accentHc = Color(0xFFB8D6FF);
    const errorHc = Color(0xFFFFB4B0);
    return _buildTheme(
      canvas: paper,
      surface: paper,
      raised: raised,
      hairline: line,
      accent: accentHc,
      onAccent: paper,
      text: ink,
      textMuted: const Color(0xFFE6E6E6),
      error: errorHc,
      onError: paper,
      focus: ink,
      disabled: const Color(0xFFBDBDBD),
    );
  }

  static ThemeData resolveTheme(BuildContext context, ThemeData ambient) {
    if (looksLikeHighContrast(ambient)) return ambient;
    final osHighContrast = MediaQuery.maybeOf(context)?.highContrast ?? false;
    return themeData(highContrast: osHighContrast);
  }

  static ThemeData _buildTheme({
    required Color canvas,
    required Color surface,
    required Color raised,
    required Color hairline,
    required Color accent,
    required Color onAccent,
    required Color text,
    required Color textMuted,
    required Color error,
    required Color onError,
    required Color focus,
    required Color disabled,
  }) {
    Color overlay(Set<WidgetState> states) {
      if (states.contains(WidgetState.disabled)) {
        return disabled.withValues(alpha: 0.12);
      }
      if (states.contains(WidgetState.pressed)) {
        return accent.withValues(alpha: 0.24);
      }
      if (states.contains(WidgetState.focused)) {
        return focus.withValues(alpha: 0.20);
      }
      if (states.contains(WidgetState.hovered)) {
        return accent.withValues(alpha: 0.12);
      }
      return Colors.transparent;
    }

    BorderSide sideFor(Set<WidgetState> states) {
      if (states.contains(WidgetState.focused)) {
        return BorderSide(color: focus, width: 2);
      }
      if (states.contains(WidgetState.disabled)) {
        return BorderSide(color: hairline.withValues(alpha: 0.4));
      }
      return BorderSide(color: hairline);
    }

    final buttonStyle = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size(minTouch, minTouch)),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) {
          return disabled;
        }
        return text;
      }),
      overlayColor: WidgetStateProperty.resolveWith(overlay),
      side: WidgetStateProperty.resolveWith(sideFor),
      visualDensity: VisualDensity.standard,
      animationDuration: const Duration(milliseconds: chromeFeedbackMs),
    );

    return ThemeData(
      useMaterial3: true,
      // Avoid Material 3 InkSparkle shader dependency in desktop/web/test envs.
      splashFactory: NoSplash.splashFactory,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      cardColor: raised,
      dividerColor: hairline,
      focusColor: focus.withValues(alpha: 0.24),
      hoverColor: accent.withValues(alpha: 0.08),
      splashColor: accent.withValues(alpha: 0.16),
      highlightColor: accent.withValues(alpha: 0.10),
      colorScheme: ColorScheme.dark(
        surface: surface,
        onSurface: text,
        primary: accent,
        onPrimary: onAccent,
        secondary: accent,
        onSecondary: onAccent,
        error: error,
        onError: onError,
        outline: hairline,
        surfaceContainerHighest: raised,
      ),
      iconTheme: IconThemeData(color: text, size: iconSize),
      listTileTheme: ListTileThemeData(
        iconColor: textMuted,
        textColor: text,
        tileColor: Colors.transparent,
        minVerticalPadding: 12,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
        subtitleTextStyle: TextStyle(color: textMuted, fontSize: 12),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        backgroundColor: surface,
        collapsedBackgroundColor: surface,
        iconColor: accent,
        collapsedIconColor: textMuted,
        textColor: text,
        collapsedTextColor: text,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: hairline.withValues(alpha: 0.8)),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: hairline.withValues(alpha: 0.6)),
        ),
        childrenPadding: const EdgeInsets.only(bottom: 8),
      ),
      cardTheme: CardThemeData(
        color: raised,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: hairline.withValues(alpha: 0.8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(style: buttonStyle),
      textButtonTheme: TextButtonThemeData(style: buttonStyle),
      filledButtonTheme: FilledButtonThemeData(
        style: buttonStyle.copyWith(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return hairline.withValues(alpha: 0.4);
            }
            return accent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return disabled;
            }
            return onAccent;
          }),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent,
        linearTrackColor: hairline.withValues(alpha: 0.5),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return accent;
          return textMuted;
        }),
      ),
    );
  }
}

/// Applies the dark editing-bay [ThemeData] unless an I-055 high-contrast
/// theme is already in force.
class EditingBayTheme extends StatelessWidget {
  const EditingBayTheme({super.key, required this.child, this.panelId});

  final Widget child;
  final EditingBayPanelId? panelId;

  static Widget wrap({
    required Widget child,
    EditingBayPanelId? panel,
    Key? key,
  }) => EditingBayTheme(key: key, panelId: panel, child: child);

  @override
  Widget build(BuildContext context) {
    final ambient = Theme.of(context);
    final data = EditingBayTokens.resolveTheme(context, ambient);
    return Theme(
      data: data,
      child: IconTheme(data: data.iconTheme, child: child),
    );
  }
}

/// Declared 12D chrome for the dark editing-bay token layer and the 12
/// Increment 4.72–4.89 panels. This does not replace
/// [officialCommandWorkbenchChrome].
List<ChromeSurface> officialEditingBayChrome({required bool reducedMotion}) {
  const text = EditingBayTokens.textPrimary & 0xFFFFFF;
  const surface = EditingBayTokens.surface & 0xFFFFFF;
  const error = EditingBayTokens.statusError & 0xFFFFFF;
  return [
    for (final panel in EditingBayPanelId.values)
      ChromeSurface(
        id: panel.panelKey,
        role: ChromeRole.command,
        zone: 'timelineCanvas',
        messageKey: 'editingBay.panel.${panel.name}',
        minWidth: minTouchLogicalPx,
        minHeight: minTouchLogicalPx,
        foreground: text,
        background: surface,
      ),
    const ChromeSurface(
      id: 'editing-bay-error',
      role: ChromeRole.error,
      zone: 'timelineCanvas',
      errorCode: 'STUDIO_EXCEPTION_CODE',
      messageKey: 'editingBay.error',
      foreground: error,
      background: surface,
      colorOnly: false,
    ),
    const ChromeSurface(
      id: 'editing-bay-confirm',
      role: ChromeRole.confirm,
      zone: 'exportArchive',
      messageKey: 'workbench.confirm',
      minWidth: minTouchLogicalPx,
      minHeight: minTouchLogicalPx,
      foreground: text,
      background: surface,
      labelWidthAt100: 72,
    ),
    const ChromeSurface(
      id: 'editing-bay-cancel',
      role: ChromeRole.cancel,
      zone: 'exportArchive',
      messageKey: 'workbench.cancel',
      minWidth: minTouchLogicalPx,
      minHeight: minTouchLogicalPx,
      foreground: text,
      background: surface,
      labelWidthAt100: 56,
    ),
    ChromeSurface(
      id: 'editing-bay-preview',
      role: ChromeRole.preview,
      zone: 'timelineCanvas',
      messageKey: 'editingBay.preview',
      autoplay: !reducedMotion,
      flickerPreview: !reducedMotion,
    ),
    const ChromeSurface(
      id: 'editing-bay-progress',
      role: ChromeRole.progress,
      zone: 'sessionSidebar',
      messageKey: 'workbench.progressPhase',
      announcePerToken: false,
    ),
    const ChromeSurface(
      id: 'editing-bay-program-motion',
      role: ChromeRole.programMotion,
      zone: 'timelineCanvas',
      messageKey: 'workbench.programMotion',
      programMotion: true,
    ),
  ];
}

void auditOfficialEditingBayChrome({required bool reducedMotion}) {
  EditingBayTokens.auditContrast();
  WorkbenchVisualAuditor().audit(
    officialEditingBayChrome(reducedMotion: reducedMotion),
    reducedMotion: reducedMotion,
    typeScale: maxTypeScale,
  );
}
