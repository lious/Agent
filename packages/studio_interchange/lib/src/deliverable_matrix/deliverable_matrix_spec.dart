/// Immutable matrix specification, aspect / subtitle dimensions, and
/// built-in delivery-pack presets.
/// Web-safe: this library does not import the dart IO library.
library;

import 'deliverable_matrix_json.dart';
import 'deliverable_matrix_types.dart';
import 'deliverable_matrix_validate.dart';

/// Fractional title-safe / action-safe margins for one aspect family.
final class DeliverableSafeZoneMargins {
  factory DeliverableSafeZoneMargins({
    required double left,
    required double right,
    required double top,
    required double bottom,
  }) {
    return DeliverableSafeZoneMargins._(
      left: requireUnitInterval(left, 'left'),
      right: requireUnitInterval(right, 'right'),
      top: requireUnitInterval(top, 'top'),
      bottom: requireUnitInterval(bottom, 'bottom'),
    );
  }

  const DeliverableSafeZoneMargins._({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
  });

  /// Symmetric margins used by square and 16:9 defaults.
  factory DeliverableSafeZoneMargins.uniform(double inset) =>
      DeliverableSafeZoneMargins(
        left: inset,
        right: inset,
        top: inset,
        bottom: inset,
      );

  final double left;
  final double right;
  final double top;
  final double bottom;

  /// Broadcast title-safe inset (10% on each side).
  static final titleSafe = DeliverableSafeZoneMargins.uniform(0.10);

  /// Square social inset.
  static final squareSocial = DeliverableSafeZoneMargins.uniform(0.08);

  /// Vertical 9:16 HUD-aware inset (heavier top / bottom).
  static final verticalSocial = DeliverableSafeZoneMargins(
    left: 0.08,
    right: 0.08,
    top: 0.14,
    bottom: 0.18,
  );

  /// 4:5 portrait inset.
  static final portraitSocial = DeliverableSafeZoneMargins(
    left: 0.08,
    right: 0.08,
    top: 0.10,
    bottom: 0.14,
  );

  factory DeliverableSafeZoneMargins.fromJson(
    Object? json, {
    String path = 'safeZone',
  }) {
    final map = asJsonMap(json, path);
    return DeliverableSafeZoneMargins(
      left: requireJsonUnitInterval(map['left'], '$path.left'),
      right: requireJsonUnitInterval(map['right'], '$path.right'),
      top: requireJsonUnitInterval(map['top'], '$path.top'),
      bottom: requireJsonUnitInterval(map['bottom'], '$path.bottom'),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() =>
      orderedMap({'bottom': bottom, 'left': left, 'right': right, 'top': top});

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is DeliverableSafeZoneMargins &&
      other.left == left &&
      other.right == right &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, right, top, bottom);
}

/// One output aspect, including default geometry, frame rate, bitrate
/// baseline, and safe-zone requirements.
final class DeliverableAspectSpec {
  factory DeliverableAspectSpec({
    required DeliverableAspectRatio aspectRatio,
    required int width,
    required int height,
    required double frameRate,
    required int videoBitrateKbps,
    required int audioBitrateKbps,
    required DeliverableSafeZoneMargins safeZone,
  }) {
    final w = requireIntArg(width, 'width', min: 2);
    final h = requireIntArg(height, 'height', min: 2);
    return DeliverableAspectSpec._(
      aspectRatio: aspectRatio,
      width: w,
      height: h,
      frameRate: requirePositiveFinite(frameRate, 'frameRate'),
      videoBitrateKbps: requireIntArg(
        videoBitrateKbps,
        'videoBitrateKbps',
        min: 1,
      ),
      audioBitrateKbps: requireIntArg(
        audioBitrateKbps,
        'audioBitrateKbps',
        min: 1,
      ),
      safeZone: safeZone,
    );
  }

  const DeliverableAspectSpec._({
    required this.aspectRatio,
    required this.width,
    required this.height,
    required this.frameRate,
    required this.videoBitrateKbps,
    required this.audioBitrateKbps,
    required this.safeZone,
  });

  final DeliverableAspectRatio aspectRatio;
  final int width;
  final int height;
  final double frameRate;
  final int videoBitrateKbps;
  final int audioBitrateKbps;
  final DeliverableSafeZoneMargins safeZone;

  /// Filename-safe aspect token such as `16x9`.
  String get fileToken => aspectRatio.fileToken;

  /// `WIDTHxHEIGHT` label.
  String get resolutionLabel => '${width}x$height';

  /// Human-readable aspect plus geometry, used in Markdown tables.
  String get displayLabel => '${aspectRatio.displayName} $resolutionLabel';

  int get pixelCount => width * height;

  /// 16:9 1920×1080 social / review baseline.
  static final widescreen1080p = DeliverableAspectSpec(
    aspectRatio: DeliverableAspectRatio.widescreen16x9,
    width: 1920,
    height: 1080,
    frameRate: 30,
    videoBitrateKbps: 8000,
    audioBitrateKbps: 192,
    safeZone: DeliverableSafeZoneMargins.titleSafe,
  );

  /// 16:9 3840×2160 high-resolution baseline.
  static final widescreen4k = DeliverableAspectSpec(
    aspectRatio: DeliverableAspectRatio.widescreen16x9,
    width: 3840,
    height: 2160,
    frameRate: 30,
    videoBitrateKbps: 35000,
    audioBitrateKbps: 320,
    safeZone: DeliverableSafeZoneMargins.titleSafe,
  );

  /// 16:9 1920×1080 broadcast mezzanine (high bitrate, typically MOV).
  static final broadcast1080p = DeliverableAspectSpec(
    aspectRatio: DeliverableAspectRatio.widescreen16x9,
    width: 1920,
    height: 1080,
    frameRate: 30,
    videoBitrateKbps: 50000,
    audioBitrateKbps: 512,
    safeZone: DeliverableSafeZoneMargins.titleSafe,
  );

  /// 9:16 1080×1920 vertical social.
  static final vertical1080x1920 = DeliverableAspectSpec(
    aspectRatio: DeliverableAspectRatio.vertical9x16,
    width: 1080,
    height: 1920,
    frameRate: 30,
    videoBitrateKbps: 10000,
    audioBitrateKbps: 192,
    safeZone: DeliverableSafeZoneMargins.verticalSocial,
  );

  /// 1:1 1080×1080 square social.
  static final square1080 = DeliverableAspectSpec(
    aspectRatio: DeliverableAspectRatio.square1x1,
    width: 1080,
    height: 1080,
    frameRate: 30,
    videoBitrateKbps: 6000,
    audioBitrateKbps: 192,
    safeZone: DeliverableSafeZoneMargins.squareSocial,
  );

  /// 4:5 1080×1350 portrait social.
  static final portrait1080x1350 = DeliverableAspectSpec(
    aspectRatio: DeliverableAspectRatio.portrait4x5,
    width: 1080,
    height: 1350,
    frameRate: 30,
    videoBitrateKbps: 8000,
    audioBitrateKbps: 192,
    safeZone: DeliverableSafeZoneMargins.portraitSocial,
  );

  /// Default geometry and bitrates for [aspectRatio].
  static DeliverableAspectSpec forRatio(DeliverableAspectRatio aspectRatio) {
    switch (aspectRatio) {
      case DeliverableAspectRatio.widescreen16x9:
        return widescreen1080p;
      case DeliverableAspectRatio.vertical9x16:
        return vertical1080x1920;
      case DeliverableAspectRatio.square1x1:
        return square1080;
      case DeliverableAspectRatio.portrait4x5:
        return portrait1080x1350;
    }
  }

  factory DeliverableAspectSpec.fromJson(
    Object? json, {
    String path = 'aspect',
  }) {
    final map = asJsonMap(json, path);
    return DeliverableAspectSpec(
      aspectRatio: DeliverableAspectRatio.fromJson(
        map['aspectRatio'],
        path: '$path.aspectRatio',
      ),
      width: requireJsonInt(map['width'], '$path.width', min: 2),
      height: requireJsonInt(map['height'], '$path.height', min: 2),
      frameRate: requireJsonPositiveFinite(map['frameRate'], '$path.frameRate'),
      videoBitrateKbps: requireJsonInt(
        map['videoBitrateKbps'],
        '$path.videoBitrateKbps',
        min: 1,
      ),
      audioBitrateKbps: requireJsonInt(
        map['audioBitrateKbps'],
        '$path.audioBitrateKbps',
        min: 1,
      ),
      safeZone: DeliverableSafeZoneMargins.fromJson(
        map['safeZone'],
        path: '$path.safeZone',
      ),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'aspectRatio': aspectRatio.id,
    'audioBitrateKbps': audioBitrateKbps,
    'frameRate': frameRate,
    'height': height,
    'safeZone': safeZone.toCanonicalJson(),
    'videoBitrateKbps': videoBitrateKbps,
    'width': width,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  /// Sort by canonical ratio order, then geometry and bitrates.
  static int compareCanonical(
    DeliverableAspectSpec a,
    DeliverableAspectSpec b,
  ) {
    final ratio = a.aspectRatio.index.compareTo(b.aspectRatio.index);
    if (ratio != 0) {
      return ratio;
    }
    final width = a.width.compareTo(b.width);
    if (width != 0) {
      return width;
    }
    final height = a.height.compareTo(b.height);
    if (height != 0) {
      return height;
    }
    final fps = a.frameRate.compareTo(b.frameRate);
    if (fps != 0) {
      return fps;
    }
    final video = a.videoBitrateKbps.compareTo(b.videoBitrateKbps);
    if (video != 0) {
      return video;
    }
    return a.audioBitrateKbps.compareTo(b.audioBitrateKbps);
  }

  @override
  bool operator ==(Object other) =>
      other is DeliverableAspectSpec &&
      other.aspectRatio == aspectRatio &&
      other.width == width &&
      other.height == height &&
      other.frameRate == frameRate &&
      other.videoBitrateKbps == videoBitrateKbps &&
      other.audioBitrateKbps == audioBitrateKbps &&
      other.safeZone == safeZone;

  @override
  int get hashCode => Object.hash(
    aspectRatio,
    width,
    height,
    frameRate,
    videoBitrateKbps,
    audioBitrateKbps,
    safeZone,
  );
}

/// One language plus subtitle-carry mode.
final class DeliverableSubtitleVariant {
  factory DeliverableSubtitleVariant({
    required String locale,
    required DeliverableSubtitleMode mode,
  }) {
    final normalizedLocale = requireNonEmptyString(locale, 'locale');
    if (mode.isCleanFeed) {
      if (normalizedLocale != 'none') {
        throw ArgumentError.value(
          locale,
          'locale',
          'clean_feed variants must use locale "none"',
        );
      }
      return const DeliverableSubtitleVariant._(
        locale: 'none',
        mode: DeliverableSubtitleMode.cleanFeed,
      );
    }
    if (normalizedLocale == 'none') {
      throw ArgumentError.value(
        locale,
        'locale',
        'locale "none" is reserved for clean_feed variants',
      );
    }
    return DeliverableSubtitleVariant._(locale: normalizedLocale, mode: mode);
  }

  const DeliverableSubtitleVariant._({
    required this.locale,
    required this.mode,
  });

  /// BCP-47-like locale (`en-US`, `zh-CN`, `ja-JP`) or `none` for clean feed.
  final String locale;

  final DeliverableSubtitleMode mode;

  /// `en-US / soft sidecar` style label.
  String get displayLabel => '$locale / ${mode.displayName}';

  factory DeliverableSubtitleVariant.burnedIn(String locale) =>
      DeliverableSubtitleVariant(
        locale: locale,
        mode: DeliverableSubtitleMode.burnedIn,
      );

  factory DeliverableSubtitleVariant.softSidecar(String locale) =>
      DeliverableSubtitleVariant(
        locale: locale,
        mode: DeliverableSubtitleMode.softSidecar,
      );

  factory DeliverableSubtitleVariant.cleanFeed() =>
      const DeliverableSubtitleVariant._(
        locale: 'none',
        mode: DeliverableSubtitleMode.cleanFeed,
      );

  factory DeliverableSubtitleVariant.fromJson(
    Object? json, {
    String path = 'subtitleVariant',
  }) {
    final map = asJsonMap(json, path);
    return DeliverableSubtitleVariant(
      locale: requireJsonString(map['locale'], '$path.locale'),
      mode: DeliverableSubtitleMode.fromJson(map['mode'], path: '$path.mode'),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() =>
      orderedMap({'locale': locale, 'mode': mode.id});

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  static int compareCanonical(
    DeliverableSubtitleVariant a,
    DeliverableSubtitleVariant b,
  ) {
    final mode = a.mode.index.compareTo(b.mode.index);
    if (mode != 0) {
      return mode;
    }
    return a.locale.compareTo(b.locale);
  }

  @override
  bool operator ==(Object other) =>
      other is DeliverableSubtitleVariant &&
      other.locale == locale &&
      other.mode == mode;

  @override
  int get hashCode => Object.hash(locale, mode);
}

/// Batch-delivery matrix: aspect, language / subtitle, audio-mix, and
/// watermark dimensions plus naming, filters, and delivery context.
final class DeliverableMatrixSpec {
  factory DeliverableMatrixSpec({
    String? presetId,
    required String displayName,
    required List<DeliverableAspectSpec> aspects,
    required List<DeliverableSubtitleVariant> subtitleVariants,
    required List<DeliverableAudioMix> audioMixes,
    required List<DeliverableWatermarkMode> watermarkModes,
    List<DeliverableFilterRule>? filterRules,
    String? namingTemplate,
    DeliverableOutputExtension ext = DeliverableOutputExtension.mp4,
    String projectName = '',
    String deliveryDate = '',
    required double durationSeconds,
    int sourceWidth = kCatalogSourceWidth,
    int sourceHeight = kCatalogSourceHeight,
    double sourceFps = kCatalogSourceFps,
    String? clientName,
    String? versionTag,
    bool hasSafeZoneVerified = false,
    List<String>? availableLocales,
  }) {
    final id = canonicalizeOptionalString(presetId);
    final name = requireNonEmptyString(displayName, 'displayName');
    final template = requireNonEmptyString(
      namingTemplate ?? kDefaultDeliverableNamingTemplate,
      'namingTemplate',
    );
    final orderedAspects = _requireNonEmptySorted(
      aspects,
      'aspects',
      DeliverableAspectSpec.compareCanonical,
    );
    final orderedSubtitles = _requireNonEmptySorted(
      subtitleVariants,
      'subtitleVariants',
      DeliverableSubtitleVariant.compareCanonical,
    );
    final orderedMixes = _requireNonEmptySortedEnum(audioMixes, 'audioMixes');
    final orderedWatermarks = _requireNonEmptySortedEnum(
      watermarkModes,
      'watermarkModes',
    );
    final orderedFilters = [...?filterRules]
      ..sort((a, b) => a.id.compareTo(b.id));
    final locales = availableLocales == null
        ? null
        : _canonicalizeLocales(availableLocales);
    return DeliverableMatrixSpec._(
      presetId: id,
      displayName: name,
      aspects: List.unmodifiable(orderedAspects),
      subtitleVariants: List.unmodifiable(orderedSubtitles),
      audioMixes: List.unmodifiable(orderedMixes),
      watermarkModes: List.unmodifiable(orderedWatermarks),
      filterRules: List.unmodifiable(orderedFilters),
      namingTemplate: template,
      ext: ext,
      projectName: canonicalizeAllowEmptyString(projectName),
      deliveryDate: canonicalizeAllowEmptyString(deliveryDate),
      durationSeconds: requirePositiveFinite(
        durationSeconds,
        'durationSeconds',
      ),
      sourceWidth: requireIntArg(sourceWidth, 'sourceWidth', min: 2),
      sourceHeight: requireIntArg(sourceHeight, 'sourceHeight', min: 2),
      sourceFps: requirePositiveFinite(sourceFps, 'sourceFps'),
      clientName: canonicalizeOptionalString(clientName),
      versionTag: canonicalizeOptionalString(versionTag),
      hasSafeZoneVerified: hasSafeZoneVerified,
      availableLocales: locales,
    );
  }

  const DeliverableMatrixSpec._({
    required this.presetId,
    required this.displayName,
    required this.aspects,
    required this.subtitleVariants,
    required this.audioMixes,
    required this.watermarkModes,
    required this.filterRules,
    required this.namingTemplate,
    required this.ext,
    required this.projectName,
    required this.deliveryDate,
    required this.durationSeconds,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.sourceFps,
    required this.clientName,
    required this.versionTag,
    required this.hasSafeZoneVerified,
    required this.availableLocales,
  });

  /// Built-in preset id, or `null` for a custom spec.
  final String? presetId;
  final String displayName;
  final List<DeliverableAspectSpec> aspects;
  final List<DeliverableSubtitleVariant> subtitleVariants;
  final List<DeliverableAudioMix> audioMixes;
  final List<DeliverableWatermarkMode> watermarkModes;
  final List<DeliverableFilterRule> filterRules;
  final String namingTemplate;
  final DeliverableOutputExtension ext;
  final String projectName;
  final String deliveryDate;
  final double durationSeconds;
  final int sourceWidth;
  final int sourceHeight;
  final double sourceFps;
  final String? clientName;
  final String? versionTag;
  final bool hasSafeZoneVerified;

  /// Optional inventory of locales that actually exist on the timeline.
  /// `null` skips the inventory check; an empty list rejects every
  /// language-bearing variant.
  final List<String>? availableLocales;

  /// Multi-aspect, multi-language social pack (MP4, full mix, no watermark).
  static final globalSocialPack = _catalogGlobalSocialPack();

  /// 16:9 client-review watermark plus an unwatermarked clean master.
  static final clientReviewPlusClean = _catalogClientReviewPlusClean();

  /// 16:9 broadcast pack: multilingual soft subs, clean feed, and M&E.
  static final broadcastMultilangPack = _catalogBroadcastMultilangPack();

  /// All built-in presets, in a stable declaration order.
  static final List<DeliverableMatrixSpec> builtInPresets = List.unmodifiable([
    globalSocialPack,
    clientReviewPlusClean,
    broadcastMultilangPack,
  ]);

  /// Look up a built-in preset by id, optionally overriding delivery context.
  static DeliverableMatrixSpec byId(
    String presetId, {
    String? projectName,
    String? deliveryDate,
    double? durationSeconds,
    int? sourceWidth,
    int? sourceHeight,
    double? sourceFps,
    String? clientName,
    String? versionTag,
    bool? hasSafeZoneVerified,
    List<String>? availableLocales,
  }) {
    final id = requireNonEmptyString(presetId, 'presetId');
    DeliverableMatrixSpec? found;
    for (final preset in builtInPresets) {
      if (preset.presetId == id) {
        found = preset;
        break;
      }
    }
    if (found == null) {
      throw ArgumentError.value(
        presetId,
        'presetId',
        'unknown built-in deliverable matrix preset',
      );
    }
    if (projectName == null &&
        deliveryDate == null &&
        durationSeconds == null &&
        sourceWidth == null &&
        sourceHeight == null &&
        sourceFps == null &&
        clientName == null &&
        versionTag == null &&
        hasSafeZoneVerified == null &&
        availableLocales == null) {
      return found;
    }
    return found.copyWith(
      projectName: projectName,
      deliveryDate: deliveryDate,
      durationSeconds: durationSeconds,
      sourceWidth: sourceWidth,
      sourceHeight: sourceHeight,
      sourceFps: sourceFps,
      clientName: clientName,
      versionTag: versionTag,
      hasSafeZoneVerified: hasSafeZoneVerified,
      availableLocales: availableLocales,
    );
  }

  /// Return a copy with the provided delivery-context fields replaced.
  /// Passing [availableLocales] as `null` keeps the current inventory;
  /// use [clearAvailableLocales] to drop the inventory check.
  DeliverableMatrixSpec copyWith({
    String? displayName,
    List<DeliverableAspectSpec>? aspects,
    List<DeliverableSubtitleVariant>? subtitleVariants,
    List<DeliverableAudioMix>? audioMixes,
    List<DeliverableWatermarkMode>? watermarkModes,
    List<DeliverableFilterRule>? filterRules,
    String? namingTemplate,
    DeliverableOutputExtension? ext,
    String? projectName,
    String? deliveryDate,
    double? durationSeconds,
    int? sourceWidth,
    int? sourceHeight,
    double? sourceFps,
    String? clientName,
    String? versionTag,
    bool? hasSafeZoneVerified,
    List<String>? availableLocales,
    bool clearAvailableLocales = false,
    bool clearClientName = false,
    bool clearVersionTag = false,
  }) {
    return DeliverableMatrixSpec(
      presetId: presetId,
      displayName: displayName ?? this.displayName,
      aspects: aspects ?? this.aspects,
      subtitleVariants: subtitleVariants ?? this.subtitleVariants,
      audioMixes: audioMixes ?? this.audioMixes,
      watermarkModes: watermarkModes ?? this.watermarkModes,
      filterRules: filterRules ?? this.filterRules,
      namingTemplate: namingTemplate ?? this.namingTemplate,
      ext: ext ?? this.ext,
      projectName: projectName ?? this.projectName,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      sourceWidth: sourceWidth ?? this.sourceWidth,
      sourceHeight: sourceHeight ?? this.sourceHeight,
      sourceFps: sourceFps ?? this.sourceFps,
      clientName: clearClientName ? null : (clientName ?? this.clientName),
      versionTag: clearVersionTag ? null : (versionTag ?? this.versionTag),
      hasSafeZoneVerified: hasSafeZoneVerified ?? this.hasSafeZoneVerified,
      availableLocales: clearAvailableLocales
          ? null
          : (availableLocales ?? this.availableLocales),
    );
  }

  factory DeliverableMatrixSpec.fromJson(Object? json, {String path = 'spec'}) {
    final map = asJsonMap(json, path);
    return DeliverableMatrixSpec(
      presetId: requireJsonOptionalString(map['presetId'], '$path.presetId'),
      displayName: requireJsonString(map['displayName'], '$path.displayName'),
      aspects: [
        for (final item in requireJsonList(map['aspects'], '$path.aspects'))
          DeliverableAspectSpec.fromJson(item, path: '$path.aspects[]'),
      ],
      subtitleVariants: [
        for (final item in requireJsonList(
          map['subtitleVariants'],
          '$path.subtitleVariants',
        ))
          DeliverableSubtitleVariant.fromJson(
            item,
            path: '$path.subtitleVariants[]',
          ),
      ],
      audioMixes: [
        for (final item in requireJsonList(
          map['audioMixes'],
          '$path.audioMixes',
        ))
          DeliverableAudioMix.fromJson(item, path: '$path.audioMixes[]'),
      ],
      watermarkModes: [
        for (final item in requireJsonList(
          map['watermarkModes'],
          '$path.watermarkModes',
        ))
          DeliverableWatermarkMode.fromJson(
            item,
            path: '$path.watermarkModes[]',
          ),
      ],
      filterRules: [
        for (final item in requireJsonList(
          map['filterRules'],
          '$path.filterRules',
        ))
          DeliverableFilterRule.fromJson(item, path: '$path.filterRules[]'),
      ],
      namingTemplate: requireJsonString(
        map['namingTemplate'],
        '$path.namingTemplate',
      ),
      ext: DeliverableOutputExtension.fromJson(map['ext'], path: '$path.ext'),
      projectName: requireJsonStringAllowEmpty(
        map['projectName'],
        '$path.projectName',
      ),
      deliveryDate: requireJsonStringAllowEmpty(
        map['deliveryDate'],
        '$path.deliveryDate',
      ),
      durationSeconds: requireJsonPositiveFinite(
        map['durationSeconds'],
        '$path.durationSeconds',
      ),
      sourceWidth: requireJsonInt(
        map['sourceWidth'],
        '$path.sourceWidth',
        min: 2,
      ),
      sourceHeight: requireJsonInt(
        map['sourceHeight'],
        '$path.sourceHeight',
        min: 2,
      ),
      sourceFps: requireJsonPositiveFinite(map['sourceFps'], '$path.sourceFps'),
      clientName: requireJsonOptionalString(
        map['clientName'],
        '$path.clientName',
      ),
      versionTag: requireJsonOptionalString(
        map['versionTag'],
        '$path.versionTag',
      ),
      hasSafeZoneVerified: requireJsonBool(
        map['hasSafeZoneVerified'],
        '$path.hasSafeZoneVerified',
      ),
      availableLocales: _localesFromJson(
        map['availableLocales'],
        '$path.availableLocales',
      ),
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'aspects': [for (final aspect in aspects) aspect.toCanonicalJson()],
    'audioMixes': [for (final mix in audioMixes) mix.id],
    'availableLocales': availableLocales,
    'clientName': clientName,
    'deliveryDate': deliveryDate,
    'displayName': displayName,
    'durationSeconds': durationSeconds,
    'ext': ext.id,
    'filterRules': [for (final rule in filterRules) rule.id],
    'hasSafeZoneVerified': hasSafeZoneVerified,
    'namingTemplate': namingTemplate,
    'presetId': presetId,
    'projectName': projectName,
    'sourceFps': sourceFps,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'subtitleVariants': [
      for (final variant in subtitleVariants) variant.toCanonicalJson(),
    ],
    'versionTag': versionTag,
    'watermarkModes': [for (final mode in watermarkModes) mode.id],
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is DeliverableMatrixSpec &&
      other.presetId == presetId &&
      other.displayName == displayName &&
      listEquals(other.aspects, aspects) &&
      listEquals(other.subtitleVariants, subtitleVariants) &&
      listEquals(other.audioMixes, audioMixes) &&
      listEquals(other.watermarkModes, watermarkModes) &&
      listEquals(other.filterRules, filterRules) &&
      other.namingTemplate == namingTemplate &&
      other.ext == ext &&
      other.projectName == projectName &&
      other.deliveryDate == deliveryDate &&
      other.durationSeconds == durationSeconds &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.sourceFps == sourceFps &&
      other.clientName == clientName &&
      other.versionTag == versionTag &&
      other.hasSafeZoneVerified == hasSafeZoneVerified &&
      optionalListEquals(other.availableLocales, availableLocales);

  @override
  int get hashCode => Object.hash(
    presetId,
    displayName,
    Object.hashAll(aspects),
    Object.hashAll(subtitleVariants),
    Object.hashAll(audioMixes),
    Object.hashAll(watermarkModes),
    Object.hashAll(filterRules),
    namingTemplate,
    ext,
    Object.hash(
      projectName,
      deliveryDate,
      durationSeconds,
      sourceWidth,
      sourceHeight,
      sourceFps,
      clientName,
      versionTag,
      hasSafeZoneVerified,
      availableLocales == null ? null : Object.hashAll(availableLocales!),
    ),
  );
}

DeliverableMatrixSpec _catalogGlobalSocialPack() {
  return DeliverableMatrixSpec(
    presetId: 'global_social_pack',
    displayName: 'Global Social Pack',
    aspects: [
      DeliverableAspectSpec.widescreen1080p,
      DeliverableAspectSpec.vertical1080x1920,
      DeliverableAspectSpec.square1080,
      DeliverableAspectSpec.portrait1080x1350,
    ],
    subtitleVariants: [
      DeliverableSubtitleVariant.burnedIn('en-US'),
      DeliverableSubtitleVariant.burnedIn('zh-CN'),
      DeliverableSubtitleVariant.burnedIn('ja-JP'),
    ],
    audioMixes: const [DeliverableAudioMix.fullMix],
    watermarkModes: const [DeliverableWatermarkMode.none],
    filterRules: const [],
    namingTemplate: kDefaultDeliverableNamingTemplate,
    ext: DeliverableOutputExtension.mp4,
    projectName: kCatalogProjectName,
    deliveryDate: kCatalogDeliveryDate,
    durationSeconds: kCatalogDurationSeconds,
    sourceWidth: kCatalogSourceWidth,
    sourceHeight: kCatalogSourceHeight,
    sourceFps: kCatalogSourceFps,
    versionTag: kCatalogVersionTag,
    hasSafeZoneVerified: false,
    availableLocales: const ['en-US', 'ja-JP', 'zh-CN'],
  );
}

DeliverableMatrixSpec _catalogClientReviewPlusClean() {
  return DeliverableMatrixSpec(
    presetId: 'client_review_plus_clean',
    displayName: 'Client Review + Clean',
    aspects: [DeliverableAspectSpec.widescreen1080p],
    subtitleVariants: [
      DeliverableSubtitleVariant.softSidecar('en-US'),
      DeliverableSubtitleVariant.cleanFeed(),
    ],
    audioMixes: const [DeliverableAudioMix.fullMix],
    watermarkModes: const [
      DeliverableWatermarkMode.none,
      DeliverableWatermarkMode.review,
    ],
    filterRules: const [
      DeliverableFilterRule.excludeCleanFeedWithWatermark,
      DeliverableFilterRule.excludeNonCleanWithoutWatermark,
    ],
    namingTemplate:
        '{project}_{aspect}_{locale}_{subtitle}_{mix}_{watermark}_{date}.{ext}',
    ext: DeliverableOutputExtension.mp4,
    projectName: kCatalogProjectName,
    deliveryDate: kCatalogDeliveryDate,
    durationSeconds: kCatalogDurationSeconds,
    sourceWidth: kCatalogSourceWidth,
    sourceHeight: kCatalogSourceHeight,
    sourceFps: kCatalogSourceFps,
    versionTag: kCatalogVersionTag,
    hasSafeZoneVerified: true,
    availableLocales: const ['en-US'],
  );
}

DeliverableMatrixSpec _catalogBroadcastMultilangPack() {
  return DeliverableMatrixSpec(
    presetId: 'broadcast_multilang_pack',
    displayName: 'Broadcast Multilang Pack',
    aspects: [DeliverableAspectSpec.broadcast1080p],
    subtitleVariants: [
      DeliverableSubtitleVariant.softSidecar('en-US'),
      DeliverableSubtitleVariant.softSidecar('zh-CN'),
      DeliverableSubtitleVariant.softSidecar('ja-JP'),
      DeliverableSubtitleVariant.cleanFeed(),
    ],
    audioMixes: const [DeliverableAudioMix.fullMix, DeliverableAudioMix.meOnly],
    watermarkModes: const [DeliverableWatermarkMode.none],
    filterRules: const [DeliverableFilterRule.excludeMeOnlyWithSubtitles],
    namingTemplate: '{project}_{aspect}_{locale}_{subtitle}_{mix}_{date}.{ext}',
    ext: DeliverableOutputExtension.mov,
    projectName: kCatalogProjectName,
    deliveryDate: kCatalogDeliveryDate,
    durationSeconds: kCatalogDurationSeconds,
    sourceWidth: kCatalogSourceWidth,
    sourceHeight: kCatalogSourceHeight,
    sourceFps: kCatalogSourceFps,
    versionTag: kCatalogVersionTag,
    hasSafeZoneVerified: true,
    availableLocales: const ['en-US', 'ja-JP', 'zh-CN'],
  );
}

List<T> _requireNonEmptySorted<T>(
  List<T> values,
  String name,
  int Function(T a, T b) compare,
) {
  if (values.isEmpty) {
    throw ArgumentError.value(values, name, 'must not be empty');
  }
  final copy = [...values]..sort(compare);
  return copy;
}

List<T> _requireNonEmptySortedEnum<T extends Enum>(
  List<T> values,
  String name,
) {
  if (values.isEmpty) {
    throw ArgumentError.value(values, name, 'must not be empty');
  }
  final unique = <T>{...values};
  final ordered = unique.toList()..sort((a, b) => a.index.compareTo(b.index));
  return ordered;
}

List<String> _canonicalizeLocales(List<String> locales) {
  final unique = <String>{};
  for (final locale in locales) {
    unique.add(requireNonEmptyString(locale, 'availableLocales'));
  }
  final ordered = unique.toList()..sort();
  return List.unmodifiable(ordered);
}

List<String>? _localesFromJson(Object? value, String path) {
  if (value == null) {
    return null;
  }
  return [
    for (final item in requireJsonList(value, path))
      requireJsonString(item, '$path[]'),
  ];
}
