import 'package:material_ui/material_ui.dart';

/// Dark-bay colors compatible with the already-planned 12D workbench
/// visual language and the Increment 4.90/4.91 editing-bay tokens.
/// This is not a second token API, does not overwrite an I-055
/// high-contrast paper/ink theme, and does not copy any third-party
/// editor's assets, icons, fonts, names, or brand marks. The card
/// hierarchy borrows only a generic professional NLE information
/// structure: high-contrast dark bay, clear toolbar / card / detail
/// layers, and restrained 120 ms chrome feedback.
final class PrefabBayColors {
  const PrefabBayColors._();

  static const canvas = Color(0xFF12141A);
  static const surface = Color(0xFF1B1E28);
  static const surfaceRaised = Color(0xFF242833);
  static const hairline = Color(0xFF4A5163);
  static const accent = Color(0xFF8EC0FF);
  static const onAccent = Color(0xFF0B1220);
  static const textPrimary = Color(0xFFF4F6FA);
  static const textSecondary = Color(0xFFC8CEDA);
  static const statusOk = Color(0xFF8ED9A4);
  static const statusWarn = Color(0xFFE8C15A);

  static bool looksLikeHighContrast(ThemeData theme) =>
      theme.colorScheme.surface == const Color(0xFFFFFFFF) &&
      theme.colorScheme.onSurface == const Color(0xFF000000);

  /// 12D: chrome motion is zero when reduced motion is on. This never
  /// strips authored program motion; the browser has no autoplay or
  /// flicker preview.
  static Duration chromeDuration(BuildContext context) {
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Duration(milliseconds: reduced ? 0 : 120);
  }
}
