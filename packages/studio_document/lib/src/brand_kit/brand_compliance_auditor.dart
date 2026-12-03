part of 'brand_kit.dart';

/// Severity / overall verdict assigned to a compliance finding or report.
enum BrandComplianceVerdict { pass, warn, fail }

/// One observed foreground / background pair in a project snapshot.
final class BrandContrastPair {
  BrandContrastPair({
    required String foreground,
    required String background,
    this.id,
  }) : foreground = normalizeBrandHex(foreground, field: 'foreground'),
       background = normalizeBrandHex(background, field: 'background') {
    if (id != null) {
      _validateId(id!, field: 'id');
    }
  }

  factory BrandContrastPair.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return BrandContrastPair(
      foreground: _asString(map['foreground'], field: 'foreground'),
      background: _asString(map['background'], field: 'background'),
      id: _emptyToNull(_asStringOrNull(map['id'])),
    );
  }

  final String foreground, background;
  final String? id;

  Map<String, Object?> toJson() => {
    'background': background,
    'foreground': foreground,
    'id': id,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandContrastPair && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Current watermark placement observed in a project.
final class BrandWatermarkUsage {
  BrandWatermarkUsage({
    this.anchor,
    this.opacity,
    this.widthFraction,
    this.heightFraction,
    this.x,
    this.y,
    this.rect,
  }) {
    if (opacity != null && !opacity!.isFinite) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'opacity',
        message: 'opacity must be finite',
      );
    }
    if (widthFraction != null && !widthFraction!.isFinite) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'widthFraction',
        message: 'widthFraction must be finite',
      );
    }
    if (heightFraction != null && !heightFraction!.isFinite) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'heightFraction',
        message: 'heightFraction must be finite',
      );
    }
    if (x != null && !x!.isFinite) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'x',
        message: 'x must be finite',
      );
    }
    if (y != null && !y!.isFinite) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'y',
        message: 'y must be finite',
      );
    }
  }

  factory BrandWatermarkUsage.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawAnchor = _asStringOrNull(map['anchor']);
    final rawRect = map['rect'];
    return BrandWatermarkUsage(
      anchor: rawAnchor == null
          ? null
          : _parseAnchor(rawAnchor, field: 'anchor'),
      opacity: _asDoubleOrNull(map['opacity'], field: 'opacity'),
      widthFraction: _asDoubleOrNull(
        map['widthFraction'],
        field: 'widthFraction',
      ),
      heightFraction: _asDoubleOrNull(
        map['heightFraction'],
        field: 'heightFraction',
      ),
      x: _asDoubleOrNull(map['x'], field: 'x'),
      y: _asDoubleOrNull(map['y'], field: 'y'),
      rect: rawRect == null
          ? null
          : BrandNormalizedRect.fromJson(
              _requireMap(rawRect, 'rect'),
              field: 'rect',
            ),
    );
  }

  final BrandWatermarkAnchor? anchor;
  final double? opacity, widthFraction, heightFraction, x, y;
  final BrandNormalizedRect? rect;

  bool get isPresent =>
      anchor != null ||
      opacity != null ||
      widthFraction != null ||
      heightFraction != null ||
      x != null ||
      y != null ||
      rect != null;

  /// Best-effort resolved rectangle used by the auditor.
  BrandNormalizedRect? resolvedRect(BrandWatermarkSpec spec) {
    if (rect != null) return rect;
    final width = widthFraction ?? spec.recommendedWidthFraction;
    final height = heightFraction ?? width;
    if (x != null && y != null) {
      return BrandNormalizedRect(x: x!, y: y!, width: width, height: height);
    }
    if (anchor != null) {
      return placeWatermarkRect(
        anchor: anchor!,
        width: width,
        height: height,
        insets: spec.safeInsets,
      );
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'anchor': anchor?.name,
    'heightFraction': heightFraction,
    'opacity': opacity,
    'rect': rect?.toJson(),
    'widthFraction': widthFraction,
    'x': x,
    'y': y,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandWatermarkUsage && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Snapshot of the colors, fonts, watermark and bumpers a project currently uses.
final class BrandUsageSnapshot {
  BrandUsageSnapshot({
    List<String> usedColors = const [],
    List<BrandContrastPair> contrastPairs = const [],
    List<String> usedFonts = const [],
    this.watermark,
    this.introDurationMs,
    this.outroDurationMs,
  }) : usedColors = _normalizeUsedColors(usedColors),
       contrastPairs = List.unmodifiable(contrastPairs),
       usedFonts = _normalizeUsedFonts(usedFonts) {
    if (this.usedColors.length > _maxUsageColors) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'usedColors',
        message: 'at most $_maxUsageColors used colors are allowed',
      );
    }
    if (this.contrastPairs.length > _maxContrastPairs) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'contrastPairs',
        message: 'at most $_maxContrastPairs contrast pairs are allowed',
      );
    }
    if (this.usedFonts.length > _maxUsageFonts) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'usedFonts',
        message: 'at most $_maxUsageFonts used fonts are allowed',
      );
    }
    if (introDurationMs != null) {
      _validateNonNegativeInt(introDurationMs!, field: 'introDurationMs');
    }
    if (outroDurationMs != null) {
      _validateNonNegativeInt(outroDurationMs!, field: 'outroDurationMs');
    }
  }

  factory BrandUsageSnapshot.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawWatermark = map['watermark'];
    return BrandUsageSnapshot(
      usedColors: _asStringList(map['usedColors'], 'usedColors'),
      contrastPairs: [
        for (final item in _asMapList(map['contrastPairs'], 'contrastPairs'))
          BrandContrastPair.fromJson(item),
      ],
      usedFonts: _asStringList(map['usedFonts'], 'usedFonts'),
      watermark: rawWatermark == null
          ? null
          : BrandWatermarkUsage.fromJson(
              _requireMap(rawWatermark, 'watermark'),
            ),
      introDurationMs: _asIntOrNull(
        map['introDurationMs'],
        field: 'introDurationMs',
      ),
      outroDurationMs: _asIntOrNull(
        map['outroDurationMs'],
        field: 'outroDurationMs',
      ),
    );
  }

  final List<String> usedColors;
  final List<BrandContrastPair> contrastPairs;
  final List<String> usedFonts;
  final BrandWatermarkUsage? watermark;
  final int? introDurationMs, outroDurationMs;

  Map<String, Object?> toJson() => {
    'contrastPairs': [for (final pair in contrastPairs) pair.toJson()],
    'introDurationMs': introDurationMs,
    'outroDurationMs': outroDurationMs,
    'usedColors': usedColors,
    'usedFonts': usedFonts,
    'watermark': watermark?.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandUsageSnapshot && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<String> _normalizeUsedColors(List<String> colors) {
  final seen = <String>{};
  final result = <String>[];
  for (var i = 0; i < colors.length; i++) {
    final hex = normalizeBrandHex(colors[i], field: 'usedColors[$i]');
    if (seen.add(hex)) result.add(hex);
  }
  return List.unmodifiable(result);
}

List<String> _normalizeUsedFonts(List<String> fonts) {
  final seen = <String>{};
  final result = <String>[];
  for (var i = 0; i < fonts.length; i++) {
    final family = fonts[i].trim();
    if (family.isEmpty) {
      throw BrandKitException(
        BrandKitCodes.invalidUsage,
        path: 'usedFonts[$i]',
        message: 'font family must not be empty',
      );
    }
    _validateText(family, field: 'usedFonts[$i]');
    if (seen.add(_normalizeFontKey(family))) result.add(family);
  }
  return List.unmodifiable(result);
}

/// Deterministic auto-fix payload attached to a finding.
final class BrandAutoFixSuggestion {
  BrandAutoFixSuggestion({
    required this.action,
    required this.description,
    Map<String, Object?> payload = const {},
  }) : payload = Map.unmodifiable(payload) {
    if (action.trim().isEmpty) {
      throw BrandKitException(
        BrandKitCodes.invalidStructure,
        path: 'action',
        message: 'auto-fix action must not be empty',
      );
    }
    _validateText(action, field: 'action');
    _validateText(description, field: 'description');
  }

  factory BrandAutoFixSuggestion.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawPayload = map['payload'];
    return BrandAutoFixSuggestion(
      action: _asString(map['action'], field: 'action'),
      description: _asString(map['description'], field: 'description'),
      payload: rawPayload == null
          ? const {}
          : Map<String, Object?>.from(_requireMap(rawPayload, 'payload')),
    );
  }

  final String action, description;
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => {
    'action': action,
    'description': description,
    'payload': payload,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandAutoFixSuggestion && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One graded diagnostic produced by [BrandComplianceAuditor].
final class BrandComplianceFinding {
  BrandComplianceFinding({
    required this.ruleCode,
    required this.verdict,
    required this.message,
    this.subject,
    this.suggestion,
  }) {
    if (ruleCode.trim().isEmpty) {
      throw BrandKitException(
        BrandKitCodes.invalidStructure,
        path: 'ruleCode',
        message: 'ruleCode must not be empty',
      );
    }
    _validateText(ruleCode, field: 'ruleCode');
    _validateText(message, field: 'message');
    if (subject != null) _validateText(subject!, field: 'subject');
  }

  factory BrandComplianceFinding.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawSuggestion = map['suggestion'];
    return BrandComplianceFinding(
      ruleCode: _asString(map['ruleCode'], field: 'ruleCode'),
      verdict: _parseVerdict(map['verdict'], field: 'verdict'),
      message: _asString(map['message'], field: 'message'),
      subject: _emptyToNull(_asStringOrNull(map['subject'])),
      suggestion: rawSuggestion == null
          ? null
          : BrandAutoFixSuggestion.fromJson(
              _requireMap(rawSuggestion, 'suggestion'),
            ),
    );
  }

  final String ruleCode;
  final BrandComplianceVerdict verdict;
  final String message;
  final String? subject;
  final BrandAutoFixSuggestion? suggestion;

  Map<String, Object?> toJson() => {
    'message': message,
    'ruleCode': ruleCode,
    'subject': subject,
    'suggestion': suggestion?.toJson(),
    'verdict': verdict.name,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandComplianceFinding && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

BrandComplianceVerdict _parseVerdict(Object? value, {required String field}) {
  final name = _asString(value, field: field);
  for (final verdict in BrandComplianceVerdict.values) {
    if (verdict.name == name) return verdict;
  }
  throw BrandKitException(
    BrandKitCodes.invalidStructure,
    path: field,
    message: 'unknown verdict "$name"',
  );
}

/// Immutable counts rolled up from a [BrandComplianceReport].
final class BrandComplianceStats {
  const BrandComplianceStats({
    required this.findingCount,
    required this.passCount,
    required this.warnCount,
    required this.failCount,
    required this.colorDeviationCount,
    required this.contrastFailureCount,
    required this.unauthorizedFontCount,
    required this.watermarkIssueCount,
    required this.bumperIssueCount,
  });

  factory BrandComplianceStats.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return BrandComplianceStats(
      findingCount: _asInt(map['findingCount'], field: 'findingCount'),
      passCount: _asInt(map['passCount'], field: 'passCount'),
      warnCount: _asInt(map['warnCount'], field: 'warnCount'),
      failCount: _asInt(map['failCount'], field: 'failCount'),
      colorDeviationCount: _asInt(
        map['colorDeviationCount'],
        field: 'colorDeviationCount',
      ),
      contrastFailureCount: _asInt(
        map['contrastFailureCount'],
        field: 'contrastFailureCount',
      ),
      unauthorizedFontCount: _asInt(
        map['unauthorizedFontCount'],
        field: 'unauthorizedFontCount',
      ),
      watermarkIssueCount: _asInt(
        map['watermarkIssueCount'],
        field: 'watermarkIssueCount',
      ),
      bumperIssueCount: _asInt(
        map['bumperIssueCount'],
        field: 'bumperIssueCount',
      ),
    );
  }

  final int findingCount,
      passCount,
      warnCount,
      failCount,
      colorDeviationCount,
      contrastFailureCount,
      unauthorizedFontCount,
      watermarkIssueCount,
      bumperIssueCount;

  Map<String, Object?> toJson() => {
    'bumperIssueCount': bumperIssueCount,
    'colorDeviationCount': colorDeviationCount,
    'contrastFailureCount': contrastFailureCount,
    'failCount': failCount,
    'findingCount': findingCount,
    'passCount': passCount,
    'unauthorizedFontCount': unauthorizedFontCount,
    'warnCount': warnCount,
    'watermarkIssueCount': watermarkIssueCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandComplianceStats && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable, JSON-canonical compliance report.
final class BrandComplianceReport {
  BrandComplianceReport({
    required this.profileId,
    required this.profileHash,
    required this.usageHash,
    required this.verdict,
    required List<BrandComplianceFinding> findings,
    required this.stats,
  }) : findings = List.unmodifiable(findings);

  factory BrandComplianceReport.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return BrandComplianceReport(
      profileId: _asString(map['profileId'], field: 'profileId'),
      profileHash: _asString(map['profileHash'], field: 'profileHash'),
      usageHash: _asString(map['usageHash'], field: 'usageHash'),
      verdict: _parseVerdict(map['verdict'], field: 'verdict'),
      findings: [
        for (final item in _asMapList(map['findings'], 'findings'))
          BrandComplianceFinding.fromJson(item),
      ],
      stats: BrandComplianceStats.fromJson(_requireMap(map['stats'], 'stats')),
    );
  }

  final String profileId, profileHash, usageHash;
  final BrandComplianceVerdict verdict;
  final List<BrandComplianceFinding> findings;
  final BrandComplianceStats stats;

  List<BrandComplianceFinding> get failures => [
    for (final finding in findings)
      if (finding.verdict == BrandComplianceVerdict.fail) finding,
  ];

  List<BrandComplianceFinding> get warnings => [
    for (final finding in findings)
      if (finding.verdict == BrandComplianceVerdict.warn) finding,
  ];

  Map<String, Object?> toJson() => {
    'findings': [for (final finding in findings) finding.toJson()],
    'profileHash': profileHash,
    'profileId': profileId,
    'schemaVersion': brandKitSchemaVersion,
    'stats': stats.toJson(),
    'usageHash': usageHash,
    'verdict': verdict.name,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is BrandComplianceReport && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Deterministic auditor that grades a [BrandUsageSnapshot] against a profile.
final class BrandComplianceAuditor {
  const BrandComplianceAuditor();

  BrandComplianceReport audit({
    required BrandKitProfile profile,
    required BrandUsageSnapshot usage,
  }) {
    final findings = <BrandComplianceFinding>[
      ..._auditColors(profile, usage),
      ..._auditContrast(profile, usage),
      ..._auditFonts(profile, usage),
      ..._auditWatermark(profile, usage),
      ..._auditBumpers(profile, usage),
    ];

    var passCount = 0;
    var warnCount = 0;
    var failCount = 0;
    var colorDeviationCount = 0;
    var contrastFailureCount = 0;
    var unauthorizedFontCount = 0;
    var watermarkIssueCount = 0;
    var bumperIssueCount = 0;
    for (final finding in findings) {
      switch (finding.verdict) {
        case BrandComplianceVerdict.pass:
          passCount++;
        case BrandComplianceVerdict.warn:
          warnCount++;
        case BrandComplianceVerdict.fail:
          failCount++;
      }
      switch (finding.ruleCode) {
        case BrandKitCodes.colorDeviation:
          colorDeviationCount++;
        case BrandKitCodes.contrastInsufficient:
          contrastFailureCount++;
        case BrandKitCodes.fontUnauthorized:
          unauthorizedFontCount++;
        case BrandKitCodes.watermarkOutOfSafeArea:
        case BrandKitCodes.watermarkSizeOutOfRange:
        case BrandKitCodes.watermarkOpacityExceeded:
        case BrandKitCodes.watermarkAnchorUnauthorized:
          watermarkIssueCount++;
        case BrandKitCodes.introDurationExceeded:
        case BrandKitCodes.outroDurationExceeded:
        case BrandKitCodes.introDurationBelowMin:
        case BrandKitCodes.outroDurationBelowMin:
          bumperIssueCount++;
      }
    }

    final verdict = failCount > 0
        ? BrandComplianceVerdict.fail
        : warnCount > 0
        ? BrandComplianceVerdict.warn
        : BrandComplianceVerdict.pass;

    return BrandComplianceReport(
      profileId: profile.id,
      profileHash: profile.canonicalHash,
      usageHash: usage.canonicalHash,
      verdict: verdict,
      findings: findings,
      stats: BrandComplianceStats(
        findingCount: findings.length,
        passCount: passCount,
        warnCount: warnCount,
        failCount: failCount,
        colorDeviationCount: colorDeviationCount,
        contrastFailureCount: contrastFailureCount,
        unauthorizedFontCount: unauthorizedFontCount,
        watermarkIssueCount: watermarkIssueCount,
        bumperIssueCount: bumperIssueCount,
      ),
    );
  }

  List<BrandComplianceFinding> _auditColors(
    BrandKitProfile profile,
    BrandUsageSnapshot usage,
  ) {
    if (usage.usedColors.isEmpty) {
      return const [];
    }
    final findings = <BrandComplianceFinding>[];
    for (final hex in usage.usedColors) {
      if (profile.palette.containsHex(hex)) continue;
      final nearest = profile.palette.nearestAllowed(hex);
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.colorDeviation,
          verdict: BrandComplianceVerdict.fail,
          subject: hex,
          message: 'Color $hex is not in the brand palette.',
          suggestion: BrandAutoFixSuggestion(
            action: 'replaceColor',
            description:
                'Replace $hex with the nearest brand color ${nearest.hex}.',
            payload: {
              'from': hex,
              'to': nearest.hex,
              'distance': nearest.euclideanDistance(BrandRgb.parse(hex)),
            },
          ),
        ),
      );
    }
    if (findings.isEmpty) {
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.colorPaletteOk,
          verdict: BrandComplianceVerdict.pass,
          message: 'All used colors are within the brand palette.',
        ),
      );
    }
    return findings;
  }

  List<BrandComplianceFinding> _auditContrast(
    BrandKitProfile profile,
    BrandUsageSnapshot usage,
  ) {
    if (usage.contrastPairs.isEmpty) {
      return const [];
    }
    final findings = <BrandComplianceFinding>[];
    final suggested = _preferredHighContrastPair(profile);
    for (var i = 0; i < usage.contrastPairs.length; i++) {
      final pair = usage.contrastPairs[i];
      final ratio = profile.palette.contrastRatio(
        pair.foreground,
        pair.background,
      );
      if (ratio + 1e-12 >= profile.palette.minContrastRatio) continue;
      final subject = pair.id ?? '${pair.foreground}/${pair.background}';
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.contrastInsufficient,
          verdict: BrandComplianceVerdict.fail,
          subject: subject,
          message:
              'Contrast ratio ${ratio.toStringAsFixed(3)}:1 for '
              '${pair.foreground} on ${pair.background} is below '
              '${profile.palette.minContrastRatio}:1.',
          suggestion: BrandAutoFixSuggestion(
            action: 'replaceContrastPair',
            description:
                'Replace with brand pair ${suggested.foreground} on '
                '${suggested.background} '
                '(${suggested.ratio.toStringAsFixed(3)}:1).',
            payload: {
              'fromForeground': pair.foreground,
              'fromBackground': pair.background,
              'toForeground': suggested.foreground,
              'toBackground': suggested.background,
              'fromRatio': ratio,
              'toRatio': suggested.ratio,
              'minimum': profile.palette.minContrastRatio,
            },
          ),
        ),
      );
    }
    if (findings.isEmpty) {
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.contrastOk,
          verdict: BrandComplianceVerdict.pass,
          message:
              'All contrast pairs meet the ${profile.palette.minContrastRatio}:1 minimum.',
        ),
      );
    }
    return findings;
  }

  ({String foreground, String background, double ratio})
  _preferredHighContrastPair(BrandKitProfile profile) {
    final pairs = profile.palette.highContrastPairs();
    if (pairs.isNotEmpty) return pairs.first;
    return (
      foreground: profile.palette.text,
      background: profile.palette.background,
      ratio: profile.palette.textOnBackgroundContrast,
    );
  }

  List<BrandComplianceFinding> _auditFonts(
    BrandKitProfile profile,
    BrandUsageSnapshot usage,
  ) {
    if (usage.usedFonts.isEmpty) {
      return const [];
    }
    final findings = <BrandComplianceFinding>[];
    for (final family in usage.usedFonts) {
      if (profile.typography.isAllowedFamily(family)) continue;
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.fontUnauthorized,
          verdict: BrandComplianceVerdict.fail,
          subject: family,
          message: 'Font "$family" is not in the authorized family list.',
          suggestion: BrandAutoFixSuggestion(
            action: 'replaceFont',
            description:
                'Replace "$family" with primary family '
                '"${profile.typography.primaryFontFamily}".',
            payload: {
              'from': family,
              'to': profile.typography.primaryFontFamily,
            },
          ),
        ),
      );
    }
    if (findings.isEmpty) {
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.fontOk,
          verdict: BrandComplianceVerdict.pass,
          message: 'All used fonts are in the authorized family list.',
        ),
      );
    }
    return findings;
  }

  List<BrandComplianceFinding> _auditWatermark(
    BrandKitProfile profile,
    BrandUsageSnapshot usage,
  ) {
    final observed = usage.watermark;
    if (observed == null || !observed.isPresent) {
      return const [];
    }
    final spec = profile.watermark;
    final findings = <BrandComplianceFinding>[];

    if (observed.anchor != null && !spec.isAllowedAnchor(observed.anchor!)) {
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.watermarkAnchorUnauthorized,
          verdict: BrandComplianceVerdict.fail,
          subject: observed.anchor!.name,
          message:
              'Watermark anchor ${observed.anchor!.name} is not in the '
              'allowed set.',
          suggestion: BrandAutoFixSuggestion(
            action: 'replaceWatermarkAnchor',
            description:
                'Move the watermark to the default allowed anchor '
                '${spec.defaultAnchor.name}.',
            payload: {
              'from': observed.anchor!.name,
              'to': spec.defaultAnchor.name,
            },
          ),
        ),
      );
    }

    final width = observed.widthFraction ?? observed.rect?.width;
    if (width != null &&
        (width + 1e-12 < spec.minWidthFraction ||
            width - 1e-12 > spec.maxWidthFraction)) {
      final clamped = width
          .clamp(spec.minWidthFraction, spec.maxWidthFraction)
          .toDouble();
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.watermarkSizeOutOfRange,
          verdict: BrandComplianceVerdict.fail,
          subject: width.toString(),
          message:
              'Watermark width fraction $width is outside '
              '${spec.minWidthFraction}..${spec.maxWidthFraction}.',
          suggestion: BrandAutoFixSuggestion(
            action: 'clampWatermarkSize',
            description: 'Clamp watermark width to $clamped.',
            payload: {
              'from': width,
              'to': clamped,
              'minWidthFraction': spec.minWidthFraction,
              'maxWidthFraction': spec.maxWidthFraction,
            },
          ),
        ),
      );
    }

    if (observed.opacity != null &&
        observed.opacity! - 1e-12 > spec.maxOpacity) {
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.watermarkOpacityExceeded,
          verdict: BrandComplianceVerdict.fail,
          subject: observed.opacity.toString(),
          message:
              'Watermark opacity ${observed.opacity} exceeds the maximum '
              '${spec.maxOpacity}.',
          suggestion: BrandAutoFixSuggestion(
            action: 'clampWatermarkOpacity',
            description:
                'Clamp opacity to the maximum ${spec.maxOpacity} '
                '(default ${spec.defaultOpacity}).',
            payload: {
              'from': observed.opacity,
              'to': spec.maxOpacity,
              'defaultOpacity': spec.defaultOpacity,
            },
          ),
        ),
      );
    }

    final resolved = observed.resolvedRect(spec);
    if (resolved != null && !spec.safeInsets.containsRect(resolved)) {
      final clamped = clampRectToSafeArea(
        resolved,
        spec.safeInsets,
        minWidth: spec.minWidthFraction,
        maxWidth: spec.maxWidthFraction,
      );
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.watermarkOutOfSafeArea,
          verdict: BrandComplianceVerdict.fail,
          subject:
              '${resolved.x},${resolved.y},${resolved.width},${resolved.height}',
          message:
              'Watermark rect is outside the safe area '
              '[${spec.safeInsets.left}, ${spec.safeInsets.top}, '
              '${spec.safeInsets.right}, ${spec.safeInsets.bottom}].',
          suggestion: BrandAutoFixSuggestion(
            action: 'clampWatermarkRect',
            description: 'Clamp the watermark rectangle into the safe area.',
            payload: {'from': resolved.toJson(), 'to': clamped.toJson()},
          ),
        ),
      );
    }

    if (findings.isEmpty) {
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.watermarkOk,
          verdict: BrandComplianceVerdict.pass,
          message:
              'Watermark placement, size and opacity are within brand limits.',
        ),
      );
    }
    return findings;
  }

  List<BrandComplianceFinding> _auditBumpers(
    BrandKitProfile profile,
    BrandUsageSnapshot usage,
  ) {
    if (usage.introDurationMs == null && usage.outroDurationMs == null) {
      return const [];
    }
    final findings = <BrandComplianceFinding>[];
    final bumper = profile.bumper;
    void check({
      required int? actual,
      required int max,
      required int? min,
      required int? recommended,
      required String label,
      required String exceededCode,
      required String belowCode,
    }) {
      if (actual == null) return;
      if (actual > max) {
        findings.add(
          BrandComplianceFinding(
            ruleCode: exceededCode,
            verdict: BrandComplianceVerdict.fail,
            subject: actual.toString(),
            message:
                '$label duration ${actual}ms exceeds the maximum ${max}ms.',
            suggestion: BrandAutoFixSuggestion(
              action: 'trim$label',
              description: 'Trim the $label to ${max}ms.',
              payload: {
                'fromMs': actual,
                'toMs': max,
                'recommendedMs': recommended,
              },
            ),
          ),
        );
        return;
      }
      if (min != null && actual < min) {
        final target = recommended ?? min;
        findings.add(
          BrandComplianceFinding(
            ruleCode: belowCode,
            verdict: BrandComplianceVerdict.warn,
            subject: actual.toString(),
            message:
                '$label duration ${actual}ms is below the minimum ${min}ms.',
            suggestion: BrandAutoFixSuggestion(
              action: 'extend$label',
              description: 'Extend the $label to ${target}ms.',
              payload: {
                'fromMs': actual,
                'toMs': target,
                'minMs': min,
                'maxMs': max,
              },
            ),
          ),
        );
      }
    }

    check(
      actual: usage.introDurationMs,
      max: bumper.maxIntroDurationMs,
      min: bumper.minIntroDurationMs,
      recommended: bumper.recommendedIntroDurationMs,
      label: 'Intro',
      exceededCode: BrandKitCodes.introDurationExceeded,
      belowCode: BrandKitCodes.introDurationBelowMin,
    );
    check(
      actual: usage.outroDurationMs,
      max: bumper.maxOutroDurationMs,
      min: bumper.minOutroDurationMs,
      recommended: bumper.recommendedOutroDurationMs,
      label: 'Outro',
      exceededCode: BrandKitCodes.outroDurationExceeded,
      belowCode: BrandKitCodes.outroDurationBelowMin,
    );

    if (findings.isEmpty) {
      findings.add(
        BrandComplianceFinding(
          ruleCode: BrandKitCodes.bumperOk,
          verdict: BrandComplianceVerdict.pass,
          message: 'Intro and outro durations are within brand limits.',
        ),
      );
    }
    return findings;
  }
}
