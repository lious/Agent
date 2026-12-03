import 'dart:convert';
import 'dart:math' as math;

import 'package:studio_contracts/studio_contracts.dart';

import 'prefab_codes.dart';
import 'prefab_registry.dart';

/// Host-declared font strategy. No font file is embedded or fetched.
final class FontPolicy {
  FontPolicy({
    required this.familyName,
    required this.license,
    List<String> fallbackFamilies = const [],
    this.source = 'host-provided',
    this.fontFileEmbedded = false,
  }) : fallbackFamilies = List.unmodifiable(fallbackFamilies) {
    if (fontFileEmbedded) {
      throw const StudioException(
        brandKitInvalid,
        'fontPolicy.fontFileEmbedded',
      );
    }
  }

  final String familyName, license, source;
  final List<String> fallbackFamilies;
  final bool fontFileEmbedded;

  bool get isComplete =>
      familyName.trim().isNotEmpty &&
      license.trim().isNotEmpty &&
      !fontFileEmbedded;

  Map<String, Object?> toJson() => {
    'familyName': familyName,
    'license': license,
    'fallbackFamilies': fallbackFamilies,
    'source': source,
    'fontFileEmbedded': fontFileEmbedded,
  };

  factory FontPolicy.fromJson(Map<String, Object?> json) {
    final family = json['familyName'];
    final license = json['license'];
    final source = json['source'];
    final embedded = json['fontFileEmbedded'];
    final fallbacks = json['fallbackFamilies'];
    if (family is! String ||
        license is! String ||
        (source != null && source is! String) ||
        (embedded != null && embedded is! bool) ||
        (fallbacks != null && fallbacks is! List)) {
      throw const StudioException(brandKitInvalid, 'fontPolicy');
    }
    return FontPolicy(
      familyName: family,
      license: license,
      source: source is String ? source : 'host-provided',
      fontFileEmbedded: embedded == true,
      fallbackFamilies: [
        for (final item in fallbacks as List? ?? const [])
          if (item is String)
            item
          else
            throw const StudioException(brandKitInvalid, 'fallbackFamilies'),
      ],
    );
  }
}

/// sRGB swatch used for brand palettes and AA contrast helpers.
final class BrandSwatch {
  BrandSwatch({required this.role, required this.hex})
    : _color = _Srgb.fromHex(hex) {
    if (role.trim().isEmpty) {
      throw const StudioException(brandKitInvalid, 'swatch.role');
    }
  }
  final String role, hex;
  final _Srgb _color;
  Map<String, Object?> toJson() => {'role': role, 'hex': _color.toHex()};
  factory BrandSwatch.fromJson(Map<String, Object?> json) {
    final role = json['role'];
    final hex = json['hex'];
    if (role is! String || hex is! String) {
      throw const StudioException(brandKitInvalid, 'swatch');
    }
    return BrandSwatch(role: role, hex: hex);
  }
}

final class BrandPalette {
  BrandPalette({
    required this.primary,
    required this.secondary,
    required this.accent,
  }) {
    if (primary.role != 'primary' ||
        secondary.role != 'secondary' ||
        accent.role != 'accent') {
      throw const StudioException(brandKitInvalid, 'palette.roles');
    }
  }
  final BrandSwatch primary, secondary, accent;

  /// WCAG AA helper for a foreground swatch over a background swatch.
  BrandContrastCheck contrast(BrandSwatch foreground, BrandSwatch background) =>
      BrandContrastCheck.evaluate(foreground, background);

  Map<String, Object?> toJson() => {
    'primary': primary.toJson(),
    'secondary': secondary.toJson(),
    'accent': accent.toJson(),
  };
  factory BrandPalette.fromJson(Map<String, Object?> json) => BrandPalette(
    primary: BrandSwatch.fromJson(_object(json['primary'], 'palette.primary')),
    secondary: BrandSwatch.fromJson(
      _object(json['secondary'], 'palette.secondary'),
    ),
    accent: BrandSwatch.fromJson(_object(json['accent'], 'palette.accent')),
  );
}

final class BrandContrastCheck {
  const BrandContrastCheck({
    required this.foregroundHex,
    required this.backgroundHex,
    required this.ratio,
    required this.minimum,
    required this.passesAa,
    this.standard = 'WCAG 2.1 AA',
  });
  final String foregroundHex, backgroundHex, standard;
  final double ratio, minimum;
  final bool passesAa;

  static BrandContrastCheck evaluate(
    BrandSwatch foreground,
    BrandSwatch background, {
    double minimum = 4.5,
  }) {
    final ratio = _Srgb.contrast(foreground._color, background._color);
    return BrandContrastCheck(
      foregroundHex: foreground._color.toHex(),
      backgroundHex: background._color.toHex(),
      ratio: ratio,
      minimum: minimum,
      passesAa: ratio + 1e-12 >= minimum,
    );
  }

  Map<String, Object?> toJson() => {
    'foregroundHex': foregroundHex,
    'backgroundHex': backgroundHex,
    'ratio': ratio,
    'minimum': minimum,
    'passesAa': passesAa,
    'standard': standard,
  };
}

/// Nine-grid plus safe-zone watermark anchors. No bitmap is embedded here.
enum WatermarkAnchor {
  topLeft,
  topCenter,
  topRight,
  centerLeft,
  center,
  centerRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
  safeTopLeft,
  safeTopRight,
  safeBottomLeft,
  safeBottomRight,
}

final class LogoWatermark {
  LogoWatermark({
    required this.anchor,
    required this.opacity,
    this.inset = 0.04,
    this.assetRef,
  }) {
    if (!opacity.isFinite || opacity < 0 || opacity > 1) {
      throw const StudioException(brandKitInvalid, 'watermark.opacity');
    }
    if (!inset.isFinite || inset < 0 || inset >= 0.5) {
      throw const StudioException(brandKitInvalid, 'watermark.inset');
    }
  }

  /// Clamp a finite opacity into [0, 1] before constructing a valid watermark.
  factory LogoWatermark.clamped({
    required WatermarkAnchor anchor,
    required double opacity,
    double inset = 0.04,
    String? assetRef,
  }) {
    if (!opacity.isFinite) {
      throw const StudioException(brandKitInvalid, 'watermark.opacity');
    }
    return LogoWatermark(
      anchor: anchor,
      opacity: opacity.clamp(0.0, 1.0).toDouble(),
      inset: inset,
      assetRef: assetRef,
    );
  }

  final WatermarkAnchor anchor;
  final double opacity, inset;
  final String? assetRef;

  Map<String, Object?> toJson() => {
    'anchor': anchor.name,
    'opacity': opacity,
    'inset': inset,
    'assetRef': assetRef,
  };
  factory LogoWatermark.fromJson(Map<String, Object?> json) => LogoWatermark(
    anchor: WatermarkAnchor.values.byName(json['anchor'] as String),
    opacity: (json['opacity'] as num).toDouble(),
    inset: (json['inset'] as num?)?.toDouble() ?? 0.04,
    assetRef: json['assetRef'] as String?,
  );
}

/// Intro / outro slot contract. Points at a template id; does not fetch media.
final class TimelineSlotSpec {
  TimelineSlotSpec({
    required this.id,
    required this.durationSeconds,
    this.templateId,
    this.required = false,
  }) {
    if (id.trim().isEmpty) {
      throw const StudioException(brandKitInvalid, 'slot.id');
    }
    if (!durationSeconds.isFinite || durationSeconds <= 0) {
      throw const StudioException(brandKitInvalid, 'slot.durationSeconds');
    }
  }
  final String id;
  final double durationSeconds;
  final String? templateId;
  final bool required;
  Map<String, Object?> toJson() => {
    'id': id,
    'durationSeconds': durationSeconds,
    'templateId': templateId,
    'required': required,
  };
  factory TimelineSlotSpec.fromJson(Map<String, Object?> json) =>
      TimelineSlotSpec(
        id: json['id'] as String,
        durationSeconds: (json['durationSeconds'] as num).toDouble(),
        templateId: json['templateId'] as String?,
        required: json['required'] == true,
      );
}

/// Authorization metadata. Field names are stable and must never be washed.
final class BrandKitRights {
  BrandKitRights({
    required this.license,
    required this.commercialRights,
    required this.thirdPartyCapture,
    required this.origin,
    this.notes,
  }) {
    if (license.trim().isEmpty || origin.trim().isEmpty) {
      throw const StudioException(brandKitLicenseInvalid, 'rights');
    }
  }
  final String license, origin;
  final bool commercialRights, thirdPartyCapture;
  final String? notes;

  Map<String, Object?> toJson() => {
    'license': license,
    'commercialRights': commercialRights,
    'thirdPartyCapture': thirdPartyCapture,
    'origin': origin,
    'notes': notes,
  };
  factory BrandKitRights.fromJson(Map<String, Object?> json) {
    final license = json['license'];
    final commercial = json['commercialRights'];
    final capture = json['thirdPartyCapture'];
    final origin = json['origin'];
    if (license is! String ||
        commercial is! bool ||
        capture is! bool ||
        origin is! String) {
      throw const StudioException(brandKitLicenseInvalid, 'rights');
    }
    return BrandKitRights(
      license: license,
      commercialRights: commercial,
      thirdPartyCapture: capture,
      origin: origin,
      notes: json['notes'] as String?,
    );
  }
}

enum BrandKitIssueCode { fontPolicyMissing, invalid, licenseInvalid }

final class BrandKitIssue {
  const BrandKitIssue(this.code, this.path, [this.message = '']);
  final BrandKitIssueCode code;
  final String path, message;
  String get errorCode => switch (code) {
    BrandKitIssueCode.fontPolicyMissing => brandKitFontPolicyMissing,
    BrandKitIssueCode.invalid => brandKitInvalid,
    BrandKitIssueCode.licenseInvalid => brandKitLicenseInvalid,
  };
}

final class BrandKitValidation {
  const BrandKitValidation(this.issues);
  final List<BrandKitIssue> issues;
  bool get isOk => issues.isEmpty;
  BrandKitIssue? get fontPolicyIssue =>
      issues.cast<BrandKitIssue?>().firstWhere(
        (issue) => issue?.code == BrandKitIssueCode.fontPolicyMissing,
        orElse: () => null,
      );
}

/// Brand identity contract: palette, font policy, watermark, intro/outro, rights.
final class BrandKit {
  BrandKit({
    required this.id,
    required this.name,
    required this.palette,
    required this.watermark,
    required this.intro,
    required this.outro,
    required this.rights,
    this.fontPolicy,
  }) {
    if (id.trim().isEmpty || name.trim().isEmpty) {
      throw const StudioException(brandKitInvalid, 'identity');
    }
    if (intro.id != 'intro' || outro.id != 'outro') {
      throw const StudioException(brandKitInvalid, 'slots');
    }
  }

  final String id, name;
  final BrandPalette palette;
  final FontPolicy? fontPolicy;
  final LogoWatermark watermark;
  final TimelineSlotSpec intro, outro;
  final BrandKitRights rights;

  BrandKitValidation validate() {
    final issues = <BrandKitIssue>[];
    if (fontPolicy == null || !fontPolicy!.isComplete) {
      issues.add(
        const BrandKitIssue(
          BrandKitIssueCode.fontPolicyMissing,
          'fontPolicy',
          'A complete font family and license declaration is required',
        ),
      );
    }
    if (rights.license.trim().isEmpty) {
      issues.add(
        const BrandKitIssue(BrandKitIssueCode.licenseInvalid, 'rights.license'),
      );
    }
    return BrandKitValidation(issues);
  }

  /// Deterministic refusal used by validate / sign / apply / burn-in gates.
  void requireValid() {
    final result = validate();
    if (result.isOk) return;
    final font = result.fontPolicyIssue;
    if (font != null) {
      throw StudioException(brandKitFontPolicyMissing, font.path);
    }
    final first = result.issues.first;
    throw StudioException(first.errorCode, first.path);
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'id': id,
    'name': name,
    'palette': palette.toJson(),
    'fontPolicy': fontPolicy?.toJson(),
    'watermark': watermark.toJson(),
    'intro': intro.toJson(),
    'outro': outro.toJson(),
    'rights': rights.toJson(),
  };

  factory BrandKit.fromJson(Map<String, Object?> json) {
    if (json['version'] != 1) {
      throw const StudioException(brandKitInvalid, 'version');
    }
    final font = json['fontPolicy'];
    return BrandKit(
      id: json['id'] as String,
      name: json['name'] as String,
      palette: BrandPalette.fromJson(_object(json['palette'], 'palette')),
      fontPolicy: font == null
          ? null
          : FontPolicy.fromJson(_object(font, 'fontPolicy')),
      watermark: LogoWatermark.fromJson(
        _object(json['watermark'], 'watermark'),
      ),
      intro: TimelineSlotSpec.fromJson(_object(json['intro'], 'intro')),
      outro: TimelineSlotSpec.fromJson(_object(json['outro'], 'outro')),
      rights: BrandKitRights.fromJson(_object(json['rights'], 'rights')),
    );
  }
}

/// Canonical SHA-256 of a valid kit. Missing font policy is a hard refusal.
final class BrandKitSignature {
  static String sign(BrandKit kit) {
    kit.requireValid();
    return sha256Hex(utf8.encode(canonicalJson(kit.toJson())));
  }
}

/// Recursively sort map keys for a deterministic signature payload.
String canonicalJson(Object? value) {
  Object? normalize(Object? node) {
    if (node is Map) {
      final keys = node.keys.map((k) => k.toString()).toList()..sort();
      return {for (final key in keys) key: normalize(node[key])};
    }
    if (node is List) return [for (final item in node) normalize(item)];
    return node;
  }

  return jsonEncode(normalize(value));
}

/// Original starter kit. CC0 colors and a host-provided font declaration only.
final class BuiltInBrandKits {
  static final starter = BrandKit(
    id: 'brand.studio-starter',
    name: 'Studio Starter',
    palette: BrandPalette(
      primary: BrandSwatch(role: 'primary', hex: '#0E1116'),
      secondary: BrandSwatch(role: 'secondary', hex: '#F4F1EA'),
      accent: BrandSwatch(role: 'accent', hex: '#E8A23A'),
    ),
    fontPolicy: FontPolicy(
      familyName: 'Source Sans 3',
      license: 'SIL Open Font License 1.1 (host-provided; no file embedded)',
      fallbackFamilies: const ['Noto Sans', 'sans-serif'],
    ),
    watermark: LogoWatermark(
      anchor: WatermarkAnchor.safeBottomRight,
      opacity: 0.72,
    ),
    intro: TimelineSlotSpec(
      id: 'intro',
      durationSeconds: 2.0,
      templateId: 'title.center-card',
    ),
    outro: TimelineSlotSpec(
      id: 'outro',
      durationSeconds: 3.0,
      templateId: 'title.end-slate',
    ),
    rights: BrandKitRights(
      license: prefabLicenseId,
      commercialRights: true,
      thirdPartyCapture: false,
      origin: 'original-procedural',
      notes: 'Original starter identity. No third-party brand assets or font files.',
    ),
  );
}

class _Srgb {
  const _Srgb(this.r, this.g, this.b);
  final int r, g, b;
  factory _Srgb.fromHex(String hex) {
    final cleaned = hex.trim().replaceFirst('#', '').replaceFirst('0x', '');
    if (cleaned.length != 6 || !RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(cleaned)) {
      throw const StudioException(brandKitInvalid, 'swatch.hex');
    }
    final value = int.parse(cleaned, radix: 16);
    return _Srgb((value >> 16) & 0xff, (value >> 8) & 0xff, value & 0xff);
  }
  String toHex() =>
      '#${r.toRadixString(16).padLeft(2, '0')}${g.toRadixString(16).padLeft(2, '0')}${b.toRadixString(16).padLeft(2, '0')}';
  static double contrast(_Srgb a, _Srgb b) {
    final l1 = _luminance(a), l2 = _luminance(b);
    final hi = l1 > l2 ? l1 : l2, lo = l1 > l2 ? l2 : l1;
    return (hi + 0.05) / (lo + 0.05);
  }

  static double _luminance(_Srgb color) {
    double lin(int channel) {
      final v = channel / 255.0;
      return v <= 0.04045
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * lin(color.r) +
        0.7152 * lin(color.g) +
        0.0722 * lin(color.b);
  }
}

Map<String, Object?> _object(Object? value, String path) {
  if (value is Map) return Map<String, Object?>.from(value);
  throw StudioException(brandKitInvalid, path);
}
