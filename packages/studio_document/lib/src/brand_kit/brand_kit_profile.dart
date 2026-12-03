part of 'brand_kit.dart';

/// Brand color palette with WCAG 2.1 contrast helpers.
final class BrandColorPalette {
  BrandColorPalette({
    required String primary,
    required String secondary,
    required String accent,
    required String background,
    required String text,
    List<String> additionalAllowedColors = const [],
    this.minContrastRatio = brandKitDefaultMinContrastRatio,
  }) : primary = normalizeBrandHex(primary, field: 'primary'),
       secondary = normalizeBrandHex(secondary, field: 'secondary'),
       accent = normalizeBrandHex(accent, field: 'accent'),
       background = normalizeBrandHex(background, field: 'background'),
       text = normalizeBrandHex(text, field: 'text'),
       additionalAllowedColors = _normalizeExtraColors(
         additionalAllowedColors,
       ) {
    if (!minContrastRatio.isFinite || minContrastRatio <= 1) {
      throw BrandKitException(
        BrandKitCodes.invalidContrast,
        path: 'minContrastRatio',
        message:
            'minContrastRatio must be a finite number > 1, got $minContrastRatio',
      );
    }
    if (this.additionalAllowedColors.length > _maxPaletteExtras) {
      throw BrandKitException(
        BrandKitCodes.invalidPalette,
        path: 'additionalAllowedColors',
        message: 'at most $_maxPaletteExtras additional colors are allowed',
      );
    }
  }

  factory BrandColorPalette.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return BrandColorPalette(
      primary: _asString(map['primary'], field: 'primary'),
      secondary: _asString(map['secondary'], field: 'secondary'),
      accent: _asString(map['accent'], field: 'accent'),
      background: _asString(map['background'], field: 'background'),
      text: _asString(map['text'], field: 'text'),
      additionalAllowedColors: _asStringList(
        map['additionalAllowedColors'],
        'additionalAllowedColors',
      ),
      minContrastRatio: _asDouble(
        map['minContrastRatio'],
        defaultValue: brandKitDefaultMinContrastRatio,
        field: 'minContrastRatio',
      ),
    );
  }

  final String primary, secondary, accent, background, text;
  final List<String> additionalAllowedColors;
  final double minContrastRatio;

  BrandRgb get primaryRgb => BrandRgb.parse(primary);
  BrandRgb get secondaryRgb => BrandRgb.parse(secondary);
  BrandRgb get accentRgb => BrandRgb.parse(accent);
  BrandRgb get backgroundRgb => BrandRgb.parse(background);
  BrandRgb get textRgb => BrandRgb.parse(text);

  /// Role swatches first (primary…text), then extras in declaration order,
  /// de-duplicated by normalized hex.
  List<String> get allowedColors {
    final seen = <String>{};
    final colors = <String>[];
    void add(String hex) {
      if (seen.add(hex)) colors.add(hex);
    }

    add(primary);
    add(secondary);
    add(accent);
    add(background);
    add(text);
    for (final hex in additionalAllowedColors) {
      add(hex);
    }
    return List.unmodifiable(colors);
  }

  List<BrandRgb> get allowedRgbs => [
    for (final hex in allowedColors) BrandRgb.parse(hex),
  ];

  bool containsHex(String hex) {
    final normalized = normalizeBrandHex(hex, field: 'hex');
    return allowedColors.contains(normalized);
  }

  /// WCAG 2.1 contrast ratio of two (possibly un-normalized) hex colors.
  double contrastRatio(String hexA, String hexB) =>
      BrandContrast.contrastRatio(hexA, hexB);

  /// Contrast of the brand [text] color over [background].
  double get textOnBackgroundContrast => contrastRatio(text, background);

  bool get textMeetsMinContrast =>
      textOnBackgroundContrast + 1e-12 >= minContrastRatio;

  /// Closest palette swatch by Euclidean RGB distance; ties break by hex.
  BrandRgb nearestAllowed(String hex, {String field = 'hex'}) {
    final needle = BrandRgb.parse(hex, field: field);
    final candidates = allowedRgbs;
    BrandRgb best = candidates.first;
    var bestDistance = needle.euclideanDistance(best);
    for (var i = 1; i < candidates.length; i++) {
      final candidate = candidates[i];
      final distance = needle.euclideanDistance(candidate);
      if (distance < bestDistance ||
          (distance == bestDistance && candidate.hex.compareTo(best.hex) < 0)) {
        best = candidate;
        bestDistance = distance;
      }
    }
    return best;
  }

  /// Brand color pairs whose contrast is at least [minContrastRatio],
  /// preferring `text` on `background` first.
  List<({String foreground, String background, double ratio})>
  highContrastPairs() {
    final colors = allowedColors;
    final pairs = <({String foreground, String background, double ratio})>[];
    void consider(String fg, String bg) {
      if (fg == bg) return;
      final ratio = contrastRatio(fg, bg);
      if (ratio + 1e-12 >= minContrastRatio) {
        pairs.add((foreground: fg, background: bg, ratio: ratio));
      }
    }

    consider(text, background);
    for (final bg in colors) {
      for (final fg in colors) {
        if (fg == text && bg == background) continue;
        consider(fg, bg);
      }
    }
    return List.unmodifiable(pairs);
  }

  Map<String, Object?> toJson() => {
    'accent': accent,
    'additionalAllowedColors': additionalAllowedColors,
    'background': background,
    'minContrastRatio': minContrastRatio,
    'primary': primary,
    'secondary': secondary,
    'text': text,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandColorPalette && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<String> _normalizeExtraColors(List<String> colors) {
  final seen = <String>{};
  final result = <String>[];
  for (var i = 0; i < colors.length; i++) {
    final hex = normalizeBrandHex(
      colors[i],
      field: 'additionalAllowedColors[$i]',
    );
    if (seen.add(hex)) result.add(hex);
  }
  return List.unmodifiable(result);
}

/// Authorized font families and a strictly increasing size scale.
final class BrandTypographySpec {
  BrandTypographySpec({
    required this.primaryFontFamily,
    List<String> allowedFontFamilies = const [],
    List<String> fallbackFontFamilies = const [],
    required this.titleSizePx,
    required this.subtitleSizePx,
    required this.captionSizePx,
  }) : allowedFontFamilies = _normalizeFamilies(
         allowedFontFamilies,
         field: 'allowedFontFamilies',
       ),
       fallbackFontFamilies = _normalizeFamilies(
         fallbackFontFamilies,
         field: 'fallbackFontFamilies',
       ) {
    final primary = primaryFontFamily.trim();
    if (primary.isEmpty) {
      throw BrandKitException(
        BrandKitCodes.invalidTypography,
        path: 'primaryFontFamily',
        message: 'primaryFontFamily must not be empty',
      );
    }
    _validateText(primary, field: 'primaryFontFamily');
    for (var i = 0; i < this.allowedFontFamilies.length; i++) {
      _validateText(
        this.allowedFontFamilies[i],
        field: 'allowedFontFamilies[$i]',
      );
    }
    for (var i = 0; i < this.fallbackFontFamilies.length; i++) {
      _validateText(
        this.fallbackFontFamilies[i],
        field: 'fallbackFontFamilies[$i]',
      );
    }
    if (this.allowedFontFamilies.length > _maxFontFamilies ||
        this.fallbackFontFamilies.length > _maxFontFamilies) {
      throw BrandKitException(
        BrandKitCodes.invalidTypography,
        path: 'allowedFontFamilies',
        message: 'at most $_maxFontFamilies font families are allowed',
      );
    }
    _validateFinitePositive(titleSizePx, field: 'titleSizePx');
    _validateFinitePositive(subtitleSizePx, field: 'subtitleSizePx');
    _validateFinitePositive(captionSizePx, field: 'captionSizePx');
    if (!(captionSizePx < subtitleSizePx && subtitleSizePx < titleSizePx)) {
      throw BrandKitException(
        BrandKitCodes.invalidTypography,
        path: 'titleSizePx',
        message:
            'font sizes must be strictly increasing: '
            'captionSizePx < subtitleSizePx < titleSizePx',
      );
    }
  }

  factory BrandTypographySpec.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return BrandTypographySpec(
      primaryFontFamily: _asString(
        map['primaryFontFamily'],
        field: 'primaryFontFamily',
      ),
      allowedFontFamilies: _asStringList(
        map['allowedFontFamilies'],
        'allowedFontFamilies',
      ),
      fallbackFontFamilies: _asStringList(
        map['fallbackFontFamilies'],
        'fallbackFontFamilies',
      ),
      titleSizePx: _asDouble(map['titleSizePx'], field: 'titleSizePx'),
      subtitleSizePx: _asDouble(map['subtitleSizePx'], field: 'subtitleSizePx'),
      captionSizePx: _asDouble(map['captionSizePx'], field: 'captionSizePx'),
    );
  }

  final String primaryFontFamily;
  final List<String> allowedFontFamilies;
  final List<String> fallbackFontFamilies;
  final double titleSizePx, subtitleSizePx, captionSizePx;

  /// Case-insensitive allow-list covering primary, allowed and fallbacks.
  Set<String> get effectiveAllowedKeys {
    final keys = <String>{_normalizeFontKey(primaryFontFamily)};
    for (final family in allowedFontFamilies) {
      keys.add(_normalizeFontKey(family));
    }
    for (final family in fallbackFontFamilies) {
      keys.add(_normalizeFontKey(family));
    }
    return Set.unmodifiable(keys);
  }

  bool isAllowedFamily(String family) =>
      effectiveAllowedKeys.contains(_normalizeFontKey(family));

  Map<String, Object?> toJson() => {
    'allowedFontFamilies': allowedFontFamilies,
    'captionSizePx': captionSizePx,
    'fallbackFontFamilies': fallbackFontFamilies,
    'primaryFontFamily': primaryFontFamily,
    'subtitleSizePx': subtitleSizePx,
    'titleSizePx': titleSizePx,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandTypographySpec && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<String> _normalizeFamilies(
  List<String> families, {
  required String field,
}) {
  final seen = <String>{};
  final result = <String>[];
  for (var i = 0; i < families.length; i++) {
    final family = families[i].trim();
    if (family.isEmpty) {
      throw BrandKitException(
        BrandKitCodes.invalidTypography,
        path: '$field[$i]',
        message: 'font family must not be empty',
      );
    }
    final key = _normalizeFontKey(family);
    if (seen.add(key)) result.add(family);
  }
  return List.unmodifiable(result);
}

/// Logo / watermark placement, size and opacity contract.
final class BrandWatermarkSpec {
  BrandWatermarkSpec({
    required List<BrandWatermarkAnchor> allowedAnchors,
    required this.minWidthFraction,
    required this.maxWidthFraction,
    required this.maxOpacity,
    required this.defaultOpacity,
    required this.safeInsets,
    BrandWatermarkAnchor? defaultAnchor,
  }) : allowedAnchors = List.unmodifiable(allowedAnchors),
       defaultAnchor = _resolveDefaultAnchor(allowedAnchors, defaultAnchor) {
    final seen = <BrandWatermarkAnchor>{};
    for (final anchor in allowedAnchors) {
      if (!seen.add(anchor)) {
        throw BrandKitException(
          BrandKitCodes.invalidWatermark,
          path: 'allowedAnchors',
          message: 'duplicate watermark anchor ${anchor.name}',
        );
      }
    }
    if (!allowedAnchors.contains(this.defaultAnchor)) {
      throw BrandKitException(
        BrandKitCodes.invalidWatermark,
        path: 'defaultAnchor',
        message: 'defaultAnchor must be one of allowedAnchors',
      );
    }
    if (!minWidthFraction.isFinite ||
        !maxWidthFraction.isFinite ||
        minWidthFraction <= 0 ||
        maxWidthFraction > 1 ||
        minWidthFraction > maxWidthFraction) {
      throw BrandKitException(
        BrandKitCodes.invalidWatermark,
        path: 'minWidthFraction',
        message:
            'width fractions must satisfy 0 < minWidthFraction <= '
            'maxWidthFraction <= 1',
      );
    }
    if (!maxOpacity.isFinite || maxOpacity <= 0 || maxOpacity > 1) {
      throw BrandKitException(
        BrandKitCodes.invalidWatermark,
        path: 'maxOpacity',
        message: 'maxOpacity must be in (0, 1], got $maxOpacity',
      );
    }
    if (!defaultOpacity.isFinite ||
        defaultOpacity <= 0 ||
        defaultOpacity > maxOpacity) {
      throw BrandKitException(
        BrandKitCodes.invalidWatermark,
        path: 'defaultOpacity',
        message:
            'defaultOpacity must be in (0, maxOpacity], got $defaultOpacity',
      );
    }
  }

  factory BrandWatermarkSpec.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawAnchors = _asStringList(map['allowedAnchors'], 'allowedAnchors');
    if (rawAnchors.isEmpty) {
      throw BrandKitException(
        BrandKitCodes.invalidWatermark,
        path: 'allowedAnchors',
        message: 'at least one watermark anchor is required',
      );
    }
    final defaultName = _asStringOrNull(map['defaultAnchor']);
    return BrandWatermarkSpec(
      allowedAnchors: [
        for (var i = 0; i < rawAnchors.length; i++)
          _parseAnchor(rawAnchors[i], field: 'allowedAnchors[$i]'),
      ],
      minWidthFraction: _asDouble(
        map['minWidthFraction'],
        field: 'minWidthFraction',
      ),
      maxWidthFraction: _asDouble(
        map['maxWidthFraction'],
        field: 'maxWidthFraction',
      ),
      maxOpacity: _asDouble(map['maxOpacity'], field: 'maxOpacity'),
      defaultOpacity: _asDouble(map['defaultOpacity'], field: 'defaultOpacity'),
      safeInsets: BrandSafeInsets.fromJson(
        _requireMap(map['safeInsets'], 'safeInsets'),
        field: 'safeInsets',
      ),
      defaultAnchor: defaultName == null
          ? null
          : _parseAnchor(defaultName, field: 'defaultAnchor'),
    );
  }

  final List<BrandWatermarkAnchor> allowedAnchors;
  final BrandWatermarkAnchor defaultAnchor;
  final double minWidthFraction, maxWidthFraction;
  final double maxOpacity, defaultOpacity;
  final BrandSafeInsets safeInsets;

  bool isAllowedAnchor(BrandWatermarkAnchor anchor) =>
      allowedAnchors.contains(anchor);

  double get recommendedWidthFraction =>
      (minWidthFraction + maxWidthFraction) / 2;

  Map<String, Object?> toJson() => {
    'allowedAnchors': [for (final anchor in allowedAnchors) anchor.name],
    'defaultAnchor': defaultAnchor.name,
    'defaultOpacity': defaultOpacity,
    'maxOpacity': maxOpacity,
    'maxWidthFraction': maxWidthFraction,
    'minWidthFraction': minWidthFraction,
    'safeInsets': safeInsets.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandWatermarkSpec && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

BrandWatermarkAnchor _resolveDefaultAnchor(
  List<BrandWatermarkAnchor> allowed,
  BrandWatermarkAnchor? specified,
) {
  if (allowed.isEmpty) {
    throw BrandKitException(
      BrandKitCodes.invalidWatermark,
      path: 'allowedAnchors',
      message: 'at least one watermark anchor is required',
    );
  }
  return specified ?? allowed.first;
}

/// Intro / outro bumper duration caps and title / action safe areas.
final class BrandBumperSpec {
  BrandBumperSpec({
    required this.maxIntroDurationMs,
    required this.maxOutroDurationMs,
    this.minIntroDurationMs,
    this.minOutroDurationMs,
    this.recommendedIntroDurationMs,
    this.recommendedOutroDurationMs,
    required this.titleSafe,
    required this.actionSafe,
  }) {
    _validateNonNegativeInt(maxIntroDurationMs, field: 'maxIntroDurationMs');
    _validateNonNegativeInt(maxOutroDurationMs, field: 'maxOutroDurationMs');
    if (maxIntroDurationMs <= 0 || maxOutroDurationMs <= 0) {
      throw BrandKitException(
        BrandKitCodes.invalidBumper,
        path: 'maxIntroDurationMs',
        message: 'max intro/outro durations must be > 0',
      );
    }
    _checkBound(
      value: minIntroDurationMs,
      max: maxIntroDurationMs,
      field: 'minIntroDurationMs',
    );
    _checkBound(
      value: minOutroDurationMs,
      max: maxOutroDurationMs,
      field: 'minOutroDurationMs',
    );
    _checkBound(
      value: recommendedIntroDurationMs,
      max: maxIntroDurationMs,
      min: minIntroDurationMs,
      field: 'recommendedIntroDurationMs',
    );
    _checkBound(
      value: recommendedOutroDurationMs,
      max: maxOutroDurationMs,
      min: minOutroDurationMs,
      field: 'recommendedOutroDurationMs',
    );
  }

  factory BrandBumperSpec.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return BrandBumperSpec(
      maxIntroDurationMs: _asInt(
        map['maxIntroDurationMs'],
        field: 'maxIntroDurationMs',
      ),
      maxOutroDurationMs: _asInt(
        map['maxOutroDurationMs'],
        field: 'maxOutroDurationMs',
      ),
      minIntroDurationMs: _asIntOrNull(
        map['minIntroDurationMs'],
        field: 'minIntroDurationMs',
      ),
      minOutroDurationMs: _asIntOrNull(
        map['minOutroDurationMs'],
        field: 'minOutroDurationMs',
      ),
      recommendedIntroDurationMs: _asIntOrNull(
        map['recommendedIntroDurationMs'],
        field: 'recommendedIntroDurationMs',
      ),
      recommendedOutroDurationMs: _asIntOrNull(
        map['recommendedOutroDurationMs'],
        field: 'recommendedOutroDurationMs',
      ),
      titleSafe: BrandSafeInsets.fromJson(
        _requireMap(map['titleSafe'], 'titleSafe'),
        field: 'titleSafe',
      ),
      actionSafe: BrandSafeInsets.fromJson(
        _requireMap(map['actionSafe'], 'actionSafe'),
        field: 'actionSafe',
      ),
    );
  }

  final int maxIntroDurationMs, maxOutroDurationMs;
  final int? minIntroDurationMs, minOutroDurationMs;
  final int? recommendedIntroDurationMs, recommendedOutroDurationMs;
  final BrandSafeInsets titleSafe, actionSafe;

  static void _checkBound({
    required int? value,
    required int max,
    int? min,
    required String field,
  }) {
    if (value == null) return;
    if (value < 0 || value > max || (min != null && value < min)) {
      throw BrandKitException(
        BrandKitCodes.invalidBumper,
        path: field,
        message: '$field must satisfy 0 <= min <= recommended <= max',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'actionSafe': actionSafe.toJson(),
    'maxIntroDurationMs': maxIntroDurationMs,
    'maxOutroDurationMs': maxOutroDurationMs,
    'minIntroDurationMs': minIntroDurationMs,
    'minOutroDurationMs': minOutroDurationMs,
    'recommendedIntroDurationMs': recommendedIntroDurationMs,
    'recommendedOutroDurationMs': recommendedOutroDurationMs,
    'titleSafe': titleSafe.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandBumperSpec && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable brand-kit profile with two built-in presets.
final class BrandKitProfile {
  BrandKitProfile({
    required this.id,
    required this.displayName,
    this.description = '',
    required this.palette,
    required this.typography,
    required this.watermark,
    required this.bumper,
  }) {
    _validateId(id, field: 'id');
    _validateText(displayName, field: 'displayName');
    if (displayName.trim().isEmpty) {
      throw BrandKitException(
        BrandKitCodes.invalidId,
        path: 'displayName',
        message: 'displayName must not be empty',
      );
    }
    _validateText(description, field: 'description');
    if (!palette.textMeetsMinContrast) {
      throw BrandKitException(
        BrandKitCodes.selfCheckFailed,
        path: 'palette',
        message:
            'text-on-background contrast '
            '${palette.textOnBackgroundContrast} is below '
            '${palette.minContrastRatio}',
      );
    }
  }

  factory BrandKitProfile.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return BrandKitProfile(
      id: _asString(map['id'], field: 'id'),
      displayName: _asString(map['displayName'], field: 'displayName'),
      description: _asString(
        map['description'],
        defaultValue: '',
        field: 'description',
      ),
      palette: BrandColorPalette.fromJson(
        _requireMap(map['palette'], 'palette'),
      ),
      typography: BrandTypographySpec.fromJson(
        _requireMap(map['typography'], 'typography'),
      ),
      watermark: BrandWatermarkSpec.fromJson(
        _requireMap(map['watermark'], 'watermark'),
      ),
      bumper: BrandBumperSpec.fromJson(_requireMap(map['bumper'], 'bumper')),
    );
  }

  /// Clean dark kit for creator / social cuts.
  static final creatorCleanDark = BrandKitProfile(
    id: 'creator_clean_dark',
    displayName: 'Creator Clean Dark',
    description:
        'High-contrast dark kit for social and tutorial cuts, with a '
        'cool blue accent and Inter typography.',
    palette: BrandColorPalette(
      primary: '#4DA3FF',
      secondary: '#94A3B8',
      accent: '#22D3EE',
      background: '#0B1220',
      text: '#F8FAFC',
      additionalAllowedColors: const ['#334155', '#E2E8F0'],
    ),
    typography: BrandTypographySpec(
      primaryFontFamily: 'Inter',
      allowedFontFamilies: const ['Inter', 'Noto Sans', 'Source Sans 3'],
      fallbackFontFamilies: const ['Noto Sans', 'Source Sans 3'],
      titleSizePx: 36,
      subtitleSizePx: 22,
      captionSizePx: 14,
    ),
    watermark: BrandWatermarkSpec(
      allowedAnchors: const [
        BrandWatermarkAnchor.bottomRight,
        BrandWatermarkAnchor.topRight,
        BrandWatermarkAnchor.bottomLeft,
      ],
      defaultAnchor: BrandWatermarkAnchor.bottomRight,
      minWidthFraction: 0.06,
      maxWidthFraction: 0.22,
      maxOpacity: 0.4,
      defaultOpacity: 0.25,
      safeInsets: BrandSafeInsets.uniform(0.05),
    ),
    bumper: BrandBumperSpec(
      maxIntroDurationMs: 5000,
      maxOutroDurationMs: 5000,
      minIntroDurationMs: 800,
      minOutroDurationMs: 800,
      recommendedIntroDurationMs: 2500,
      recommendedOutroDurationMs: 2500,
      titleSafe: BrandSafeInsets.uniform(0.10),
      actionSafe: BrandSafeInsets.uniform(0.05),
    ),
  );

  /// Warm light kit for editorial / documentary cuts.
  static final editorialWarmLight = BrandKitProfile(
    id: 'editorial_warm_light',
    displayName: 'Editorial Warm Light',
    description:
        'Warm paper-toned editorial kit with serif typography and a '
        'restrained rust accent.',
    palette: BrandColorPalette(
      primary: '#9A3412',
      secondary: '#B45309',
      accent: '#C2410C',
      background: '#FFF7ED',
      text: '#1C1917',
      additionalAllowedColors: const ['#FDE68A', '#44403C'],
    ),
    typography: BrandTypographySpec(
      primaryFontFamily: 'Source Serif 4',
      allowedFontFamilies: const [
        'Source Serif 4',
        'Merriweather',
        'Georgia',
        'Noto Serif',
      ],
      fallbackFontFamilies: const ['Merriweather', 'Georgia'],
      titleSizePx: 34,
      subtitleSizePx: 20,
      captionSizePx: 13,
    ),
    watermark: BrandWatermarkSpec(
      allowedAnchors: const [
        BrandWatermarkAnchor.bottomLeft,
        BrandWatermarkAnchor.topLeft,
        BrandWatermarkAnchor.bottomRight,
      ],
      defaultAnchor: BrandWatermarkAnchor.bottomLeft,
      minWidthFraction: 0.06,
      maxWidthFraction: 0.22,
      maxOpacity: 0.4,
      defaultOpacity: 0.22,
      safeInsets: BrandSafeInsets.uniform(0.05),
    ),
    bumper: BrandBumperSpec(
      maxIntroDurationMs: 8000,
      maxOutroDurationMs: 8000,
      minIntroDurationMs: 1000,
      minOutroDurationMs: 1000,
      recommendedIntroDurationMs: 4000,
      recommendedOutroDurationMs: 4000,
      titleSafe: BrandSafeInsets.uniform(0.10),
      actionSafe: BrandSafeInsets.uniform(0.05),
    ),
  );

  static final List<BrandKitProfile> builtInPresets = List.unmodifiable([
    creatorCleanDark,
    editorialWarmLight,
  ]);

  static BrandKitProfile? builtInById(String id) {
    for (final preset in builtInPresets) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  final String id, displayName, description;
  final BrandColorPalette palette;
  final BrandTypographySpec typography;
  final BrandWatermarkSpec watermark;
  final BrandBumperSpec bumper;

  /// Audit [usage] against this profile.
  BrandComplianceReport audit(BrandUsageSnapshot usage) =>
      const BrandComplianceAuditor().audit(profile: this, usage: usage);

  Map<String, Object?> toJson() => {
    'bumper': bumper.toJson(),
    'description': description,
    'displayName': displayName,
    'id': id,
    'palette': palette.toJson(),
    'schemaVersion': brandKitSchemaVersion,
    'typography': typography.toJson(),
    'watermark': watermark.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandKitProfile && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
