/// Planning request: program metadata, Brand Kit, speakers and geometry.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'delivery_bumper_color.dart';
import 'delivery_bumper_enums.dart';
import 'delivery_bumper_exceptions.dart';
import 'delivery_bumper_json.dart';
import 'delivery_bumper_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int deliveryBumperMaxDimension = 7680;

/// Minimum accepted frame rate, in frames per second.
const double deliveryBumperMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double deliveryBumperMaxFrameRate = 240.0;

/// Inclusive maximum program duration (12 hours).
const int deliveryBumperMaxProgramDurationMs = 12 * 60 * 60 * 1000;

/// Maximum accepted preview frame index.
const int deliveryBumperMaxPreviewFrameIndex = 1000000;

/// Maximum number of speakers in one request.
const int deliveryBumperMaxSpeakers = 32;

/// Pure-data Brand Kit: colors and a font-family name.
///
/// The planner never reads a font file and never imports `dart:io`;
/// [fontFamily] is forwarded as a family name to `drawtext` / ASS.
/// Web-safe: no `dart:io`.
final class DeliveryBumperBrandKit {
  /// Creates a Brand Kit after validating the font family.
  factory DeliveryBumperBrandKit({
    required DeliveryBumperRgb primary,
    required DeliveryBumperRgb accent,
    required DeliveryBumperRgb background,
    required DeliveryBumperRgb text,
    required String fontFamily,
  }) {
    final family = fontFamily.trim();
    if (family.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'fontFamily must be a non-empty string',
      );
    }
    return DeliveryBumperBrandKit._(
      primary: primary,
      accent: accent,
      background: background,
      text: text,
      fontFamily: family,
    );
  }

  const DeliveryBumperBrandKit._({
    required this.primary,
    required this.accent,
    required this.background,
    required this.text,
    required this.fontFamily,
  });

  /// Default kit used by tests and the E2E runner.
  static const defaults = DeliveryBumperBrandKit._(
    primary: DeliveryBumperRgb.defaultPrimary,
    accent: DeliveryBumperRgb.defaultAccent,
    background: DeliveryBumperRgb.defaultBackground,
    text: DeliveryBumperRgb.defaultText,
    fontFamily: 'DejaVu Sans',
  );

  /// Primary plate / bar color.
  final DeliveryBumperRgb primary;

  /// Accent bar / highlight color.
  final DeliveryBumperRgb accent;

  /// Open / end-card plate color.
  final DeliveryBumperRgb background;

  /// Type color drawn over plates.
  final DeliveryBumperRgb text;

  /// Font family name (not a file path).
  final String fontFamily;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'accent': accent.toJson(),
    'background': background.toJson(),
    'fontFamily': fontFamily,
    'primary': primary.toJson(),
    'text': text.toJson(),
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a Brand Kit from JSON.
  factory DeliveryBumperBrandKit.fromJson(
    Object? json, [
    String name = 'brandKit',
  ]) {
    final object = requireObject(json, name);
    return DeliveryBumperBrandKit(
      primary: DeliveryBumperRgb.fromJson(
        requireField(object, 'primary'),
        '$name.primary',
      ),
      accent: DeliveryBumperRgb.fromJson(
        requireField(object, 'accent'),
        '$name.accent',
      ),
      background: DeliveryBumperRgb.fromJson(
        requireField(object, 'background'),
        '$name.background',
      ),
      text: DeliveryBumperRgb.fromJson(
        requireField(object, 'text'),
        '$name.text',
      ),
      fontFamily: requireNonEmptyString(
        requireField(object, 'fontFamily'),
        '$name.fontFamily',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperBrandKit &&
      other.primary == primary &&
      other.accent == accent &&
      other.background == background &&
      other.text == text &&
      other.fontFamily == fontFamily;

  @override
  int get hashCode => Object.hash(primary, accent, background, text, fontFamily);
}

/// Normalized safe-area insets (fractions of frame width / height).
///
/// Each side is in `[0.0, 0.49]`, `left + right < 1` and
/// `top + bottom < 1`. `-0.0` is folded to `0.0`. Web-safe: no
/// `dart:io`.
final class DeliveryBumperSafeInsets {
  /// Creates insets after applying the documented guard-rails.
  factory DeliveryBumperSafeInsets({
    required double left,
    required double right,
    required double top,
    required double bottom,
  }) {
    const maxSide = 0.49;
    final l = requireRange(left, 'left', 0.0, maxSide);
    final r = requireRange(right, 'right', 0.0, maxSide);
    final t = requireRange(top, 'top', 0.0, maxSide);
    final b = requireRange(bottom, 'bottom', 0.0, maxSide);
    if (l + r >= 1.0) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'left + right must be < 1.0, got ${l + r}',
      );
    }
    if (t + b >= 1.0) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'top + bottom must be < 1.0, got ${t + b}',
      );
    }
    return DeliveryBumperSafeInsets._(left: l, right: r, top: t, bottom: b);
  }

  const DeliveryBumperSafeInsets._({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
  });

  /// 10 % inset on every side (default for tests and E2E).
  static const even10 = DeliveryBumperSafeInsets._(
    left: 0.10,
    right: 0.10,
    top: 0.10,
    bottom: 0.10,
  );

  /// Left inset as a fraction of frame width.
  final double left;

  /// Right inset as a fraction of frame width.
  final double right;

  /// Top inset as a fraction of frame height.
  final double top;

  /// Bottom inset as a fraction of frame height.
  final double bottom;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'bottom': bottom,
    'left': left,
    'right': right,
    'top': top,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores insets from JSON.
  factory DeliveryBumperSafeInsets.fromJson(
    Object? json, [
    String name = 'safeInsets',
  ]) {
    final object = requireObject(json, name);
    return DeliveryBumperSafeInsets(
      left: requireFinite(requireField(object, 'left'), '$name.left'),
      right: requireFinite(requireField(object, 'right'), '$name.right'),
      top: requireFinite(requireField(object, 'top'), '$name.top'),
      bottom: requireFinite(requireField(object, 'bottom'), '$name.bottom'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperSafeInsets &&
      other.left == left &&
      other.right == right &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(left, right, top, bottom);
}

/// A speaker with a name super and an appearance window.
///
/// [appearanceStartMs] is inclusive and [appearanceEndMs] is exclusive.
/// The window must be strictly positive. Web-safe: no `dart:io`.
final class DeliveryBumperSpeaker {
  /// Creates a speaker after applying the documented guard-rails.
  factory DeliveryBumperSpeaker({
    required String speakerId,
    required String speakerName,
    String? speakerTitle,
    required int appearanceStartMs,
    required int appearanceEndMs,
  }) {
    final id = speakerId.trim();
    if (id.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'speakerId must be a non-empty string',
      );
    }
    final name = speakerName.trim();
    if (name.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'speakerName must be a non-empty string',
      );
    }
    final title = speakerTitle?.trim();
    final start = requireNonNegativeInt(appearanceStartMs, 'appearanceStartMs');
    final end = requirePositiveInt(appearanceEndMs, 'appearanceEndMs');
    if (end > deliveryBumperMaxProgramDurationMs) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'appearanceEndMs must be in [1, $deliveryBumperMaxProgramDurationMs], '
        'got $end',
      );
    }
    if (end <= start) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'appearanceEndMs must be > appearanceStartMs, got '
        'start=$start end=$end',
      );
    }
    return DeliveryBumperSpeaker._(
      speakerId: id,
      speakerName: name,
      speakerTitle: (title == null || title.isEmpty) ? null : title,
      appearanceStartMs: start,
      appearanceEndMs: end,
    );
  }

  const DeliveryBumperSpeaker._({
    required this.speakerId,
    required this.speakerName,
    required this.speakerTitle,
    required this.appearanceStartMs,
    required this.appearanceEndMs,
  });

  /// Stable speaker identifier used in segment ids and sort keys.
  final String speakerId;

  /// Display name drawn on the lower third.
  final String speakerName;

  /// Optional role / title drawn under [speakerName].
  final String? speakerTitle;

  /// Inclusive appearance start, in milliseconds.
  final int appearanceStartMs;

  /// Exclusive appearance end, in milliseconds.
  final int appearanceEndMs;

  /// Appearance length in milliseconds.
  int get appearanceDurationMs => appearanceEndMs - appearanceStartMs;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'appearanceEndMs': appearanceEndMs,
    'appearanceStartMs': appearanceStartMs,
    'speakerId': speakerId,
    'speakerName': speakerName,
    'speakerTitle': speakerTitle,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a speaker from JSON.
  factory DeliveryBumperSpeaker.fromJson(
    Object? json, [
    String name = 'speaker',
  ]) {
    final object = requireObject(json, name);
    final rawTitle = optionalField(object, 'speakerTitle');
    return DeliveryBumperSpeaker(
      speakerId: requireNonEmptyString(
        requireField(object, 'speakerId'),
        '$name.speakerId',
      ),
      speakerName: requireNonEmptyString(
        requireField(object, 'speakerName'),
        '$name.speakerName',
      ),
      speakerTitle: rawTitle == null
          ? null
          : requireString(rawTitle, '$name.speakerTitle'),
      appearanceStartMs: requireInt(
        requireField(object, 'appearanceStartMs'),
        '$name.appearanceStartMs',
      ),
      appearanceEndMs: requireInt(
        requireField(object, 'appearanceEndMs'),
        '$name.appearanceEndMs',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperSpeaker &&
      other.speakerId == speakerId &&
      other.speakerName == speakerName &&
      other.speakerTitle == speakerTitle &&
      other.appearanceStartMs == appearanceStartMs &&
      other.appearanceEndMs == appearanceEndMs;

  @override
  int get hashCode => Object.hash(
    speakerId,
    speakerName,
    speakerTitle,
    appearanceStartMs,
    appearanceEndMs,
  );
}

/// Immutable planner input. Web-safe: no `dart:io`.
final class DeliveryBumperRequest {
  /// Creates a request after applying geometry, duration and speaker
  /// guard-rails. [width] and [height] must be even integers in
  /// `[2, 7680]` so the export graph can legally end in `yuv420p`.
  /// Speakers are stored in stable order: `appearanceStartMs`, then
  /// `speakerId`. [programDurationMs] must be at least
  /// `preset.openDurationMs + preset.endDurationMs`.
  factory DeliveryBumperRequest({
    required DeliveryBumperPreset preset,
    required String title,
    required String version,
    required String date,
    String? scene,
    String? take,
    String? production,
    List<DeliveryBumperSpeaker> speakers = const [],
    DeliveryBumperBrandKit brandKit = DeliveryBumperBrandKit.defaults,
    required int width,
    required int height,
    required int programDurationMs,
    DeliveryBumperSafeInsets safeInsets = DeliveryBumperSafeInsets.even10,
    double frameRate = 30.0,
    DeliveryBumperOutputIntent intent = DeliveryBumperOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
    bool includeSafeZoneGuide = true,
  }) {
    final trimmedTitle = title.trim();
    if (trimmedTitle.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'title must be a non-empty string',
      );
    }
    final trimmedVersion = version.trim();
    if (trimmedVersion.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'version must be a non-empty string',
      );
    }
    final trimmedDate = date.trim();
    if (trimmedDate.isEmpty) {
      throw const DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'date must be a non-empty string',
      );
    }
    final evenWidth = _requireEvenDimension(width, 'width');
    final evenHeight = _requireEvenDimension(height, 'height');
    final duration = requireIntRange(
      programDurationMs,
      'programDurationMs',
      1,
      deliveryBumperMaxProgramDurationMs,
    );
    final minDuration = preset.openDurationMs + preset.endDurationMs;
    if (duration < minDuration) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'programDurationMs must be >= openDurationMs + endDurationMs '
        '($minDuration), got $duration',
      );
    }
    if (speakers.length > deliveryBumperMaxSpeakers) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'speakers length must be <= $deliveryBumperMaxSpeakers, '
        'got ${speakers.length}',
      );
    }
    final sorted = List<DeliveryBumperSpeaker>.from(speakers)
      ..sort(_compareSpeakers);
    final seen = <String>{};
    for (final speaker in sorted) {
      if (!seen.add(speaker.speakerId)) {
        throw DeliveryBumperException(
          DeliveryBumperErrorCode.invalidField,
          'duplicate speakerId: ${speaker.speakerId}',
        );
      }
      if (speaker.appearanceEndMs > duration) {
        throw DeliveryBumperException(
          DeliveryBumperErrorCode.invalidField,
          'speaker "${speaker.speakerId}" appearanceEndMs '
          '${speaker.appearanceEndMs} exceeds programDurationMs $duration',
        );
      }
    }
    return DeliveryBumperRequest._(
      preset: preset,
      title: trimmedTitle,
      version: trimmedVersion,
      date: trimmedDate,
      scene: _optionalText(scene),
      take: _optionalText(take),
      production: _optionalText(production),
      speakers: unmodifiableList(sorted),
      brandKit: brandKit,
      width: evenWidth,
      height: evenHeight,
      programDurationMs: duration,
      safeInsets: safeInsets,
      frameRate: requireRange(
        frameRate,
        'frameRate',
        deliveryBumperMinFrameRate,
        deliveryBumperMaxFrameRate,
      ),
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: _requirePreviewFrameIndex(previewFrameIndex),
      includeSafeZoneGuide: includeSafeZoneGuide,
    );
  }

  const DeliveryBumperRequest._({
    required this.preset,
    required this.title,
    required this.version,
    required this.date,
    required this.scene,
    required this.take,
    required this.production,
    required this.speakers,
    required this.brandKit,
    required this.width,
    required this.height,
    required this.programDurationMs,
    required this.safeInsets,
    required this.frameRate,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
    required this.includeSafeZoneGuide,
  });

  /// Timing / slate-style preset.
  final DeliveryBumperPreset preset;

  /// Program title. Required, non-empty.
  final String title;

  /// Version label. Required, non-empty.
  final String version;

  /// Date label (caller-formatted). Required, non-empty.
  final String date;

  /// Optional scene / slug identifier for formal slates.
  final String? scene;

  /// Optional take identifier for formal slates.
  final String? take;

  /// Optional production / house name for formal slates.
  final String? production;

  /// Speakers in stable order (`appearanceStartMs`, then `speakerId`).
  final List<DeliveryBumperSpeaker> speakers;

  /// Brand colors and font family.
  final DeliveryBumperBrandKit brandKit;

  /// Output width in pixels (even, 2–7680).
  final int width;

  /// Output height in pixels (even, 2–7680).
  final int height;

  /// Program duration in milliseconds.
  final int programDurationMs;

  /// Normalized safe-area insets.
  final DeliveryBumperSafeInsets safeInsets;

  /// Output frame rate.
  final double frameRate;

  /// Whether [DeliveryBumperPlan.filterGraph] is the preview or export
  /// graph.
  final DeliveryBumperOutputIntent intent;

  /// When true, the preview graph keeps a single frame with `select`.
  final bool generatePreviewFrame;

  /// Zero-based frame index used by the preview `select` filter.
  final int previewFrameIndex;

  /// When true, the preview graph strokes the safe-area rectangle.
  final bool includeSafeZoneGuide;

  /// Derived frame orientation.
  DeliveryBumperOrientation get orientation =>
      DeliveryBumperOrientation.fromSize(width, height);

  /// FFmpeg `s=WIDTHxHEIGHT` argument.
  String get sizeToken => '${width}x$height';

  /// Exclusive end of the open bumper (always starts at 0).
  int get openEndMs => preset.openDurationMs;

  /// Inclusive start of the end card (aligned to the program tail).
  int get endStartMs => programDurationMs - preset.endDurationMs;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'brandKit': brandKit.toJson(),
    'date': date,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'includeSafeZoneGuide': includeSafeZoneGuide,
    'intent': intent.id,
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'production': production,
    'programDurationMs': programDurationMs,
    'safeInsets': safeInsets.toJson(),
    'scene': scene,
    'speakers': [for (final speaker in speakers) speaker.toJson()],
    'take': take,
    'title': title,
    'version': version,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON. Speaker order in the payload is
  /// re-sorted by the factory.
  factory DeliveryBumperRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final rawSpeakers = requireList(
      requireField(object, 'speakers'),
      '$name.speakers',
    );
    final rawScene = optionalField(object, 'scene');
    final rawTake = optionalField(object, 'take');
    final rawProduction = optionalField(object, 'production');
    return DeliveryBumperRequest(
      preset: DeliveryBumperPreset.fromJson(
        requireField(object, 'preset'),
        '$name.preset',
      ),
      title: requireNonEmptyString(requireField(object, 'title'), '$name.title'),
      version: requireNonEmptyString(
        requireField(object, 'version'),
        '$name.version',
      ),
      date: requireNonEmptyString(requireField(object, 'date'), '$name.date'),
      scene: rawScene == null ? null : requireString(rawScene, '$name.scene'),
      take: rawTake == null ? null : requireString(rawTake, '$name.take'),
      production: rawProduction == null
          ? null
          : requireString(rawProduction, '$name.production'),
      speakers: [
        for (var i = 0; i < rawSpeakers.length; i++)
          DeliveryBumperSpeaker.fromJson(
            rawSpeakers[i],
            '$name.speakers[$i]',
          ),
      ],
      brandKit: DeliveryBumperBrandKit.fromJson(
        requireField(object, 'brandKit'),
        '$name.brandKit',
      ),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      programDurationMs: requireInt(
        requireField(object, 'programDurationMs'),
        '$name.programDurationMs',
      ),
      safeInsets: DeliveryBumperSafeInsets.fromJson(
        requireField(object, 'safeInsets'),
        '$name.safeInsets',
      ),
      frameRate: requireFinite(
        requireField(object, 'frameRate'),
        '$name.frameRate',
      ),
      intent: DeliveryBumperOutputIntent.fromId(
        requireNonEmptyString(requireField(object, 'intent'), '$name.intent'),
      ),
      generatePreviewFrame: requireBool(
        requireField(object, 'generatePreviewFrame'),
        '$name.generatePreviewFrame',
      ),
      previewFrameIndex: requireInt(
        requireField(object, 'previewFrameIndex'),
        '$name.previewFrameIndex',
      ),
      includeSafeZoneGuide: requireBool(
        requireField(object, 'includeSafeZoneGuide'),
        '$name.includeSafeZoneGuide',
      ),
    );
  }

  static int _compareSpeakers(
    DeliveryBumperSpeaker a,
    DeliveryBumperSpeaker b,
  ) {
    final byStart = a.appearanceStartMs.compareTo(b.appearanceStartMs);
    if (byStart != 0) {
      return byStart;
    }
    return a.speakerId.compareTo(b.speakerId);
  }

  static String? _optionalText(String? value) {
    if (value == null) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int _requireEvenDimension(int value, String name) {
    requirePositiveInt(value, name);
    if (value < 2 || value > deliveryBumperMaxDimension) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        '$name must be in [2, $deliveryBumperMaxDimension], got $value',
      );
    }
    if (value.isOdd) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        '$name must be even so the export graph can end in yuv420p, '
        'got $value',
      );
    }
    return value;
  }

  static int _requirePreviewFrameIndex(int value) {
    requireNonNegativeInt(value, 'previewFrameIndex');
    if (value > deliveryBumperMaxPreviewFrameIndex) {
      throw DeliveryBumperException(
        DeliveryBumperErrorCode.invalidField,
        'previewFrameIndex must be in [0, $deliveryBumperMaxPreviewFrameIndex], '
        'got $value',
      );
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is DeliveryBumperRequest &&
      other.preset == preset &&
      other.title == title &&
      other.version == version &&
      other.date == date &&
      other.scene == scene &&
      other.take == take &&
      other.production == production &&
      listEquals(other.speakers, speakers) &&
      other.brandKit == brandKit &&
      other.width == width &&
      other.height == height &&
      other.programDurationMs == programDurationMs &&
      other.safeInsets == safeInsets &&
      other.frameRate == frameRate &&
      other.intent == intent &&
      other.generatePreviewFrame == generatePreviewFrame &&
      other.previewFrameIndex == previewFrameIndex &&
      other.includeSafeZoneGuide == includeSafeZoneGuide;

  @override
  int get hashCode => Object.hash(
    preset,
    title,
    version,
    date,
    scene,
    take,
    production,
    Object.hashAll(speakers),
    brandKit,
    width,
    height,
    programDurationMs,
    safeInsets,
    frameRate,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
    includeSafeZoneGuide,
  );
}
