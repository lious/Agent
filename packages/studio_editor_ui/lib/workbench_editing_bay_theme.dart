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
    return themeDataFor(
      skinMode: EditingBaySkinMode.darkPro,
      accentPreset: EditingBayAccentPreset.iceBlue,
    );
  }

  static ThemeData highContrastDarkThemeData() {
    return themeDataFor(
      skinMode: EditingBaySkinMode.highContrastDark,
      accentPreset: EditingBayAccentPreset.iceBlue,
    );
  }

  static ThemeData themeDataFor({
    required EditingBaySkinMode skinMode,
    EditingBayAccentPreset accentPreset = EditingBayAccentPreset.iceBlue,
  }) {
    final palette = EditingBayPalette.resolve(
      skinMode: skinMode,
      accentPreset: accentPreset,
    );
    return _buildTheme(
      palette: palette,
      brightness: palette.brightness,
      canvas: palette.canvasColor,
      surface: palette.surfaceColor,
      raised: palette.surfaceRaisedColor,
      hairline: palette.hairlineColor,
      accent: palette.accentColor,
      onAccent: palette.onAccentColor,
      text: palette.textPrimaryColor,
      textMuted: palette.textSecondaryColor,
      error: Color(palette.statusError),
      onError: palette.onAccentColor,
      focus: palette.focusRingColor,
      disabled: palette.disabledColor,
    );
  }

  static ThemeData resolveTheme(BuildContext context, ThemeData ambient) {
    if (looksLikeHighContrast(ambient)) return ambient;
    if (ambient.extension<EditingBayPalette>() != null) return ambient;
    final osHighContrast = MediaQuery.maybeOf(context)?.highContrast ?? false;
    return themeData(highContrast: osHighContrast);
  }

  static ThemeData _buildTheme({
    required EditingBayPalette palette,
    required Brightness brightness,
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
      brightness: brightness,
      extensions: <ThemeExtension<dynamic>>[palette],
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      cardColor: raised,
      dividerColor: hairline,
      focusColor: focus.withValues(alpha: 0.24),
      hoverColor: accent.withValues(alpha: 0.08),
      splashColor: accent.withValues(alpha: 0.16),
      highlightColor: accent.withValues(alpha: 0.10),
      colorScheme: brightness == Brightness.dark
          ? ColorScheme.dark(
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
            )
          : ColorScheme.light(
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


/// Dynamic multi-skin mode supported by [EditingBayPalette] and
/// [EditingBayThemeController].
enum EditingBaySkinMode {
  darkPro('dark_pro', '深色专业版', Brightness.dark),
  lightStudio('light_studio', '浅色工作室版', Brightness.light),
  highContrastDark('high_contrast_dark', '高对比深色', Brightness.dark),
  highContrastLight('high_contrast_light', '高对比浅色', Brightness.light);

  const EditingBaySkinMode(this.id, this.displayName, this.brightness);
  final String id;
  final String displayName;
  final Brightness brightness;

  static EditingBaySkinMode? tryParse(Object? raw) {
    if (raw is! String) return null;
    for (final mode in values) {
      if (mode.id == raw) return mode;
    }
    return null;
  }
}

/// Curated original accent presets verified for WCAG AA/AAA across all 4 skins.
enum EditingBayAccentPreset {
  iceBlue('ice_blue', '冰川蓝'),
  emerald('emerald', '翡翠绿'),
  amber('amber', '琥珀金'),
  coral('coral', '珊瑚红');

  const EditingBayAccentPreset(this.id, this.displayName);
  final String id;
  final String displayName;

  static EditingBayAccentPreset? tryParse(Object? raw) {
    if (raw is! String) return null;
    for (final preset in values) {
      if (preset.id == raw) return preset;
    }
    return null;
  }
}

/// Dynamic editing-bay token layer exposed as a [ThemeExtension].
/// Compatible with [EditingBayTokens] while enabling runtime skin & accent switching.
@immutable
class EditingBayPalette extends ThemeExtension<EditingBayPalette> {
  const EditingBayPalette({
    required this.skinMode,
    required this.accentPreset,
    required this.brightness,
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.hairline,
    required this.accent,
    required this.onAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.statusOk,
    required this.statusWarn,
    required this.statusError,
    required this.statusInfo,
    required this.focusRing,
    required this.disabled,
  });

  final EditingBaySkinMode skinMode;
  final EditingBayAccentPreset accentPreset;
  final Brightness brightness;
  final int canvas;
  final int surface;
  final int surfaceRaised;
  final int hairline;
  final int accent;
  final int onAccent;
  final int textPrimary;
  final int textSecondary;
  final int statusOk;
  final int statusWarn;
  final int statusError;
  final int statusInfo;
  final int focusRing;
  final int disabled;

  Color get canvasColor => Color(canvas);
  Color get surfaceColor => Color(surface);
  Color get surfaceRaisedColor => Color(surfaceRaised);
  Color get hairlineColor => Color(hairline);
  Color get accentColor => Color(accent);
  Color get onAccentColor => Color(onAccent);
  Color get textPrimaryColor => Color(textPrimary);
  Color get textSecondaryColor => Color(textSecondary);
  Color get focusRingColor => Color(focusRing);
  Color get disabledColor => Color(disabled);

  int colorFor(EditingBayStatus status) => switch (status) {
    EditingBayStatus.ok => statusOk,
    EditingBayStatus.warn => statusWarn,
    EditingBayStatus.error => statusError,
    EditingBayStatus.info => statusInfo,
  };

  List<(int, int)> get contrastPairs => <(int, int)>[
    (textPrimary, surface),
    (textSecondary, surface),
    (textPrimary, surfaceRaised),
    (textSecondary, surfaceRaised),
    (textPrimary, canvas),
    (accent, surface),
    (accent, surfaceRaised),
    (onAccent, accent),
    (statusOk, surface),
    (statusWarn, surface),
    (statusError, surface),
    (statusInfo, surface),
    (focusRing, surface),
    (disabled, surface),
  ];

  void auditContrast() {
    for (final pair in contrastPairs) {
      if (!EditingBayTokens.contrastIsAccessible(pair.$1, pair.$2)) {
        throw StateError(
          'editing-bay palette (${skinMode.id}/${accentPreset.id}) contrast '
          '${pair.$1.toRadixString(16)} on ${pair.$2.toRadixString(16)} '
          'is below $minTextContrast:1',
        );
      }
    }
  }

  static EditingBayPalette of(BuildContext context) {
    return Theme.of(context).extension<EditingBayPalette>() ??
        resolve(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
  }

  static EditingBayPalette resolve({
    required EditingBaySkinMode skinMode,
    required EditingBayAccentPreset accentPreset,
  }) {
    final (accentHex, onAccentHex) = _accentPair(skinMode, accentPreset);
    return switch (skinMode) {
      EditingBaySkinMode.darkPro => EditingBayPalette(
        skinMode: skinMode,
        accentPreset: accentPreset,
        brightness: Brightness.dark,
        canvas: EditingBayTokens.canvas,
        surface: EditingBayTokens.surface,
        surfaceRaised: EditingBayTokens.surfaceRaised,
        hairline: EditingBayTokens.hairline,
        accent: accentHex,
        onAccent: onAccentHex,
        textPrimary: EditingBayTokens.textPrimary,
        textSecondary: EditingBayTokens.textSecondary,
        statusOk: EditingBayTokens.statusOk,
        statusWarn: EditingBayTokens.statusWarn,
        statusError: EditingBayTokens.statusError,
        statusInfo: EditingBayTokens.statusInfo,
        focusRing: EditingBayTokens.focusRing,
        disabled: EditingBayTokens.disabled,
      ),
      EditingBaySkinMode.lightStudio => EditingBayPalette(
        skinMode: skinMode,
        accentPreset: accentPreset,
        brightness: Brightness.light,
        canvas: 0xFFF4F6FA,
        surface: 0xFFFFFFFF,
        surfaceRaised: 0xFFEBEEF5,
        hairline: 0xFFB8C0D0,
        accent: accentHex,
        onAccent: onAccentHex,
        textPrimary: 0xFF12151E,
        textSecondary: 0xFF444C5E,
        statusOk: 0xFF146C3E,
        statusWarn: 0xFF8A5300,
        statusError: 0xFFB3261E,
        statusInfo: 0xFF0B57D0,
        focusRing: 0xFF0B57D0,
        disabled: 0xFF5C6475,
      ),
      EditingBaySkinMode.highContrastDark => EditingBayPalette(
        skinMode: skinMode,
        accentPreset: accentPreset,
        brightness: Brightness.dark,
        canvas: 0xFF000000,
        surface: 0xFF000000,
        surfaceRaised: 0xFF101010,
        hairline: 0xFFB0B0B0,
        accent: accentHex,
        onAccent: onAccentHex,
        textPrimary: 0xFFFFFFFF,
        textSecondary: 0xFFE6E6E6,
        statusOk: 0xFF9BF2B8,
        statusWarn: 0xFFFFE082,
        statusError: 0xFFFFB4B0,
        statusInfo: 0xFFB8D6FF,
        focusRing: 0xFFFFFFFF,
        disabled: 0xFFBDBDBD,
      ),
      EditingBaySkinMode.highContrastLight => EditingBayPalette(
        skinMode: skinMode,
        accentPreset: accentPreset,
        brightness: Brightness.light,
        canvas: 0xFFFFFFFF,
        surface: 0xFFFFFFFF,
        surfaceRaised: 0xFFF0F0F0,
        hairline: 0xFF4A4A4A,
        accent: accentHex,
        onAccent: onAccentHex,
        textPrimary: 0xFF000000,
        textSecondary: 0xFF1F1F1F,
        statusOk: 0xFF00522D,
        statusWarn: 0xFF6B3D00,
        statusError: 0xFF7A0000,
        statusInfo: 0xFF003B99,
        focusRing: 0xFF000000,
        disabled: 0xFF4A4A4A,
      ),
    };
  }

  static (int, int) _accentPair(
    EditingBaySkinMode skin,
    EditingBayAccentPreset preset,
  ) => switch ((skin, preset)) {
    (EditingBaySkinMode.darkPro, EditingBayAccentPreset.iceBlue) => (
      0xFF8EC0FF,
      0xFF0B1220,
    ),
    (EditingBaySkinMode.darkPro, EditingBayAccentPreset.emerald) => (
      0xFF6CE0A6,
      0xFF071C12,
    ),
    (EditingBaySkinMode.darkPro, EditingBayAccentPreset.amber) => (
      0xFFF2C15A,
      0xFF1F1400,
    ),
    (EditingBaySkinMode.darkPro, EditingBayAccentPreset.coral) => (
      0xFFFF9A8B,
      0xFF240906,
    ),
    (EditingBaySkinMode.lightStudio, EditingBayAccentPreset.iceBlue) => (
      0xFF0B57D0,
      0xFFFFFFFF,
    ),
    (EditingBaySkinMode.lightStudio, EditingBayAccentPreset.emerald) => (
      0xFF0D6E43,
      0xFFFFFFFF,
    ),
    (EditingBaySkinMode.lightStudio, EditingBayAccentPreset.amber) => (
      0xFF8A5300,
      0xFFFFFFFF,
    ),
    (EditingBaySkinMode.lightStudio, EditingBayAccentPreset.coral) => (
      0xFFB3261E,
      0xFFFFFFFF,
    ),
    (EditingBaySkinMode.highContrastDark, EditingBayAccentPreset.iceBlue) => (
      0xFFB8D6FF,
      0xFF000000,
    ),
    (EditingBaySkinMode.highContrastDark, EditingBayAccentPreset.emerald) => (
      0xFF9BF2C4,
      0xFF000000,
    ),
    (EditingBaySkinMode.highContrastDark, EditingBayAccentPreset.amber) => (
      0xFFFFD982,
      0xFF000000,
    ),
    (EditingBaySkinMode.highContrastDark, EditingBayAccentPreset.coral) => (
      0xFFFFB8AE,
      0xFF000000,
    ),
    (EditingBaySkinMode.highContrastLight, EditingBayAccentPreset.iceBlue) => (
      0xFF003B99,
      0xFFFFFFFF,
    ),
    (EditingBaySkinMode.highContrastLight, EditingBayAccentPreset.emerald) => (
      0xFF00522D,
      0xFFFFFFFF,
    ),
    (EditingBaySkinMode.highContrastLight, EditingBayAccentPreset.amber) => (
      0xFF6B3D00,
      0xFFFFFFFF,
    ),
    (EditingBaySkinMode.highContrastLight, EditingBayAccentPreset.coral) => (
      0xFF7A0000,
      0xFFFFFFFF,
    ),
  };

  @override
  EditingBayPalette copyWith({
    EditingBaySkinMode? skinMode,
    EditingBayAccentPreset? accentPreset,
    Brightness? brightness,
    int? canvas,
    int? surface,
    int? surfaceRaised,
    int? hairline,
    int? accent,
    int? onAccent,
    int? textPrimary,
    int? textSecondary,
    int? statusOk,
    int? statusWarn,
    int? statusError,
    int? statusInfo,
    int? focusRing,
    int? disabled,
  }) {
    return EditingBayPalette(
      skinMode: skinMode ?? this.skinMode,
      accentPreset: accentPreset ?? this.accentPreset,
      brightness: brightness ?? this.brightness,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      hairline: hairline ?? this.hairline,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      statusOk: statusOk ?? this.statusOk,
      statusWarn: statusWarn ?? this.statusWarn,
      statusError: statusError ?? this.statusError,
      statusInfo: statusInfo ?? this.statusInfo,
      focusRing: focusRing ?? this.focusRing,
      disabled: disabled ?? this.disabled,
    );
  }

  static int _lerpArgb(int a, int b, double t) {
    final c = Color.lerp(Color(a), Color(b), t);
    return (c ?? Color(a)).toARGB32();
  }

  @override
  EditingBayPalette lerp(ThemeExtension<EditingBayPalette>? other, double t) {
    if (other is! EditingBayPalette) return this;
    if (t <= 0.0) return this;
    if (t >= 1.0) return other;
    return EditingBayPalette(
      skinMode: t < 0.5 ? skinMode : other.skinMode,
      accentPreset: t < 0.5 ? accentPreset : other.accentPreset,
      brightness: t < 0.5 ? brightness : other.brightness,
      canvas: _lerpArgb(canvas, other.canvas, t),
      surface: _lerpArgb(surface, other.surface, t),
      surfaceRaised: _lerpArgb(surfaceRaised, other.surfaceRaised, t),
      hairline: _lerpArgb(hairline, other.hairline, t),
      accent: _lerpArgb(accent, other.accent, t),
      onAccent: _lerpArgb(onAccent, other.onAccent, t),
      textPrimary: _lerpArgb(textPrimary, other.textPrimary, t),
      textSecondary: _lerpArgb(textSecondary, other.textSecondary, t),
      statusOk: _lerpArgb(statusOk, other.statusOk, t),
      statusWarn: _lerpArgb(statusWarn, other.statusWarn, t),
      statusError: _lerpArgb(statusError, other.statusError, t),
      statusInfo: _lerpArgb(statusInfo, other.statusInfo, t),
      focusRing: _lerpArgb(focusRing, other.focusRing, t),
      disabled: _lerpArgb(disabled, other.disabled, t),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EditingBayPalette &&
        other.skinMode == skinMode &&
        other.accentPreset == accentPreset &&
        other.brightness == brightness &&
        other.canvas == canvas &&
        other.surface == surface &&
        other.surfaceRaised == surfaceRaised &&
        other.hairline == hairline &&
        other.accent == accent &&
        other.onAccent == onAccent &&
        other.textPrimary == textPrimary &&
        other.textSecondary == textSecondary &&
        other.statusOk == statusOk &&
        other.statusWarn == statusWarn &&
        other.statusError == statusError &&
        other.statusInfo == statusInfo &&
        other.focusRing == focusRing &&
        other.disabled == disabled;
  }

  @override
  int get hashCode => Object.hash(
    skinMode,
    accentPreset,
    brightness,
    canvas,
    surface,
    surfaceRaised,
    hairline,
    accent,
    onAccent,
    textPrimary,
    textSecondary,
    statusOk,
    statusWarn,
    statusError,
    statusInfo,
    focusRing,
    disabled,
  );
}

/// Deterministic JSON-serializable preferences for [EditingBayThemeController].
/// Corrupted or unknown JSON inputs fail closed to defaults without throwing.
@immutable
class EditingBayThemePreferences {
  const EditingBayThemePreferences({
    this.skinMode = EditingBaySkinMode.darkPro,
    this.accentPreset = EditingBayAccentPreset.iceBlue,
  });

  static const int schemaVersion = 1;

  final EditingBaySkinMode skinMode;
  final EditingBayAccentPreset accentPreset;

  bool get isDefault =>
      skinMode == EditingBaySkinMode.darkPro &&
      accentPreset == EditingBayAccentPreset.iceBlue;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'skinMode': skinMode.id,
    'accentPreset': accentPreset.id,
  };

  factory EditingBayThemePreferences.fromJson(Map<String, Object?> json) {
    final version = json['schemaVersion'];
    if (version != schemaVersion) {
      return const EditingBayThemePreferences();
    }
    final parsedSkin =
        EditingBaySkinMode.tryParse(json['skinMode']) ??
        EditingBaySkinMode.darkPro;
    final parsedAccent =
        EditingBayAccentPreset.tryParse(json['accentPreset']) ??
        EditingBayAccentPreset.iceBlue;
    return EditingBayThemePreferences(
      skinMode: parsedSkin,
      accentPreset: parsedAccent,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is EditingBayThemePreferences &&
        other.skinMode == skinMode &&
        other.accentPreset == accentPreset;
  }

  @override
  int get hashCode => Object.hash(skinMode, accentPreset);
}

/// Single-process in-memory theme controller with deterministic JSON codec.
class EditingBayThemeController extends ChangeNotifier {
  EditingBayThemeController({
    EditingBayThemePreferences initial = const EditingBayThemePreferences(),
  }) : _preferences = initial;

  EditingBayThemePreferences _preferences;

  EditingBayThemePreferences get preferences => _preferences;
  EditingBaySkinMode get skinMode => _preferences.skinMode;
  EditingBayAccentPreset get accentPreset => _preferences.accentPreset;
  bool get isDefault => _preferences.isDefault;

  EditingBayPalette get palette => EditingBayPalette.resolve(
    skinMode: _preferences.skinMode,
    accentPreset: _preferences.accentPreset,
  );

  ThemeData get themeData => EditingBayTokens.themeDataFor(
    skinMode: _preferences.skinMode,
    accentPreset: _preferences.accentPreset,
  );

  void setSkinMode(EditingBaySkinMode mode) {
    if (_preferences.skinMode == mode) return;
    _preferences = EditingBayThemePreferences(
      skinMode: mode,
      accentPreset: _preferences.accentPreset,
    );
    notifyListeners();
  }

  void setAccentPreset(EditingBayAccentPreset preset) {
    if (_preferences.accentPreset == preset) return;
    _preferences = EditingBayThemePreferences(
      skinMode: _preferences.skinMode,
      accentPreset: preset,
    );
    notifyListeners();
  }

  void resetToDefaults() {
    if (_preferences.isDefault) return;
    _preferences = const EditingBayThemePreferences();
    notifyListeners();
  }

  void restoreFromJson(Map<String, Object?> json) {
    final restored = EditingBayThemePreferences.fromJson(json);
    if (restored == _preferences) return;
    _preferences = restored;
    notifyListeners();
  }

  Map<String, Object?> toJson() => _preferences.toJson();

  String buildDeterministicSummary() =>
      'theme.v${EditingBayThemePreferences.schemaVersion}'
      '|skin=${_preferences.skinMode.id}'
      '|accent=${_preferences.accentPreset.id}'
      '|brightness=${_preferences.skinMode.brightness.name}';
}
