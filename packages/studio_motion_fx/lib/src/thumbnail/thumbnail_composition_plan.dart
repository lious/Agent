/// Immutable thumbnail composition plan, placed elements, and collisions.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'thumbnail_exceptions.dart';
import 'thumbnail_geometry.dart';
import 'thumbnail_json.dart';
import 'thumbnail_readability.dart';

/// Role of a placed typography element on the cover.
enum ThumbnailElementRole {
  /// Main title.
  headline,

  /// Optional secondary line stacked with the headline.
  subtitle,

  /// Optional corner badge / kicker.
  badge,
}

/// Stable wire id for [role].
String thumbnailElementRoleId(ThumbnailElementRole role) => role.name;

/// Parses a [ThumbnailElementRole] wire id.
ThumbnailElementRole parseThumbnailElementRole(String id) {
  switch (id) {
    case 'headline':
      return ThumbnailElementRole.headline;
    case 'subtitle':
      return ThumbnailElementRole.subtitle;
    case 'badge':
      return ThumbnailElementRole.badge;
    default:
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'Unknown typography role: $id',
      );
  }
}

/// Kind of geometric collision recorded in a [ThumbnailCollisionReport].
enum ThumbnailCollisionKind {
  /// A typography box overlaps a subject focus rectangle.
  subject,

  /// A typography box overlaps a platform UI exclusion zone.
  exclusionZone,

  /// Two typography boxes overlap each other.
  elementOverlap,
}

/// Stable wire id for [kind].
String thumbnailCollisionKindId(ThumbnailCollisionKind kind) {
  switch (kind) {
    case ThumbnailCollisionKind.subject:
      return 'subject';
    case ThumbnailCollisionKind.exclusionZone:
      return 'exclusion_zone';
    case ThumbnailCollisionKind.elementOverlap:
      return 'element_overlap';
  }
}

/// Parses a [ThumbnailCollisionKind] wire id.
ThumbnailCollisionKind parseThumbnailCollisionKind(String id) {
  switch (id) {
    case 'subject':
      return ThumbnailCollisionKind.subject;
    case 'exclusion_zone':
      return ThumbnailCollisionKind.exclusionZone;
    case 'element_overlap':
      return ThumbnailCollisionKind.elementOverlap;
    default:
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'Unknown collision kind: $id',
      );
  }
}

/// One placed typography box (headline, subtitle, or badge).
final class ThumbnailPlacedElement {
  /// Creates a placed element. [text] must be non-empty.
  factory ThumbnailPlacedElement({
    required ThumbnailElementRole role,
    required String text,
    required ThumbnailNormRect normRect,
    required ThumbnailPixelRect pixelRect,
    required String ruleOfThirdsSlot,
  }) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'placed element text must be a non-empty string',
      );
    }
    final slot = ruleOfThirdsSlot.trim();
    if (slot.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'ruleOfThirdsSlot must be a non-empty string',
      );
    }
    return ThumbnailPlacedElement._(
      role: role,
      text: trimmed,
      normRect: normRect,
      pixelRect: pixelRect,
      ruleOfThirdsSlot: slot,
    );
  }

  const ThumbnailPlacedElement._({
    required this.role,
    required this.text,
    required this.normRect,
    required this.pixelRect,
    required this.ruleOfThirdsSlot,
  });

  /// Typography role.
  final ThumbnailElementRole role;

  /// Copy rendered in this box.
  final String text;

  /// Normalized rectangle, in the unit frame.
  final ThumbnailNormRect normRect;

  /// Pixel rectangle, strictly proportional to [normRect] and the
  /// canvas size recorded on the parent plan.
  final ThumbnailPixelRect pixelRect;

  /// Rule-of-thirds slot that produced this box, for example
  /// `left_third` or `top_left`.
  final String ruleOfThirdsSlot;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'normRect': normRect.toJson(),
    'pixelRect': pixelRect.toJson(),
    'role': thumbnailElementRoleId(role),
    'ruleOfThirdsSlot': ruleOfThirdsSlot,
    'text': text,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versionless placed element.
  factory ThumbnailPlacedElement.fromJson(Object? json) {
    final map = requireObject(json, 'placedElement');
    return ThumbnailPlacedElement(
      role: parseThumbnailElementRole(
        requireString(requireField(map, 'role'), 'role'),
      ),
      text: requireString(requireField(map, 'text'), 'text'),
      normRect: ThumbnailNormRect.fromJson(requireField(map, 'normRect')),
      pixelRect: ThumbnailPixelRect.fromJson(requireField(map, 'pixelRect')),
      ruleOfThirdsSlot: requireString(
        requireField(map, 'ruleOfThirdsSlot'),
        'ruleOfThirdsSlot',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailPlacedElement &&
      other.role == role &&
      other.text == text &&
      other.normRect == normRect &&
      other.pixelRect == pixelRect &&
      other.ruleOfThirdsSlot == ruleOfThirdsSlot;

  @override
  int get hashCode =>
      Object.hash(role, text, normRect, pixelRect, ruleOfThirdsSlot);
}

/// One recorded overlap between two layout entities.
final class ThumbnailCollisionDetail {
  /// Creates a detail. Identifiers must be non-empty and [overlapArea]
  /// must be strictly positive.
  factory ThumbnailCollisionDetail({
    required ThumbnailCollisionKind kind,
    required String aId,
    required String bId,
    required double overlapArea,
  }) {
    final a = aId.trim();
    final b = bId.trim();
    if (a.isEmpty || b.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'collision identifiers must be non-empty',
      );
    }
    final area = canonicalDouble(overlapArea, 'overlapArea');
    if (area <= 0.0) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'overlapArea must be strictly positive',
      );
    }
    return ThumbnailCollisionDetail._(
      kind: kind,
      aId: a,
      bId: b,
      overlapArea: area,
    );
  }

  const ThumbnailCollisionDetail._({
    required this.kind,
    required this.aId,
    required this.bId,
    required this.overlapArea,
  });

  /// Collision category.
  final ThumbnailCollisionKind kind;

  /// First entity id (typically a typography role).
  final String aId;

  /// Second entity id (subject label, exclusion zone id, or role).
  final String bId;

  /// Intersection area in the unit frame. Always `> 0`.
  final double overlapArea;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'aId': aId,
    'bId': bId,
    'kind': thumbnailCollisionKindId(kind),
    'overlapArea': overlapArea,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versionless collision detail.
  factory ThumbnailCollisionDetail.fromJson(Object? json) {
    final map = requireObject(json, 'collisionDetail');
    return ThumbnailCollisionDetail(
      kind: parseThumbnailCollisionKind(
        requireString(requireField(map, 'kind'), 'kind'),
      ),
      aId: requireString(requireField(map, 'aId'), 'aId'),
      bId: requireString(requireField(map, 'bId'), 'bId'),
      overlapArea: requireFinite(requireField(map, 'overlapArea'), 'overlapArea'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailCollisionDetail &&
      other.kind == kind &&
      other.aId == aId &&
      other.bId == bId &&
      other.overlapArea == overlapArea;

  @override
  int get hashCode => Object.hash(kind, aId, bId, overlapArea);
}

/// Collision summary for a finished composition.
final class ThumbnailCollisionReport {
  /// Creates a report. Flags must agree with [details]; when
  /// [isCollisionFree] is true, [details] must be empty.
  factory ThumbnailCollisionReport({
    required bool hasSubjectCollision,
    required bool hasExclusionZoneCollision,
    required bool hasElementOverlap,
    required bool isCollisionFree,
    required List<ThumbnailCollisionDetail> details,
  }) {
    final sorted = unmodifiableList(
      List<ThumbnailCollisionDetail>.from(details)
        ..sort((a, b) {
          final kind = thumbnailCollisionKindId(
            a.kind,
          ).compareTo(thumbnailCollisionKindId(b.kind));
          if (kind != 0) {
            return kind;
          }
          final aCmp = a.aId.compareTo(b.aId);
          if (aCmp != 0) {
            return aCmp;
          }
          return a.bId.compareTo(b.bId);
        }),
    );
    var subject = false;
    var exclusion = false;
    var element = false;
    for (final detail in sorted) {
      switch (detail.kind) {
        case ThumbnailCollisionKind.subject:
          subject = true;
        case ThumbnailCollisionKind.exclusionZone:
          exclusion = true;
        case ThumbnailCollisionKind.elementOverlap:
          element = true;
      }
    }
    final free = !subject && !exclusion && !element;
    if (hasSubjectCollision != subject ||
        hasExclusionZoneCollision != exclusion ||
        hasElementOverlap != element ||
        isCollisionFree != free) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'collision flags do not agree with details',
      );
    }
    return ThumbnailCollisionReport._(
      hasSubjectCollision: subject,
      hasExclusionZoneCollision: exclusion,
      hasElementOverlap: element,
      isCollisionFree: free,
      details: sorted,
    );
  }

  /// Builds a report by inspecting typography against subjects,
  /// exclusion zones, and each other. Overlaps ≤ `1e-12` are ignored.
  factory ThumbnailCollisionReport.inspect({
    required List<ThumbnailPlacedElement> elements,
    required List<(String id, ThumbnailNormRect bounds)> subjects,
    required List<(String id, ThumbnailNormRect bounds)> exclusionZones,
  }) {
    const epsilon = 1e-12;
    final details = <ThumbnailCollisionDetail>[];
    for (final element in elements) {
      for (final subject in subjects) {
        final area = element.normRect.intersectionArea(subject.$2);
        if (area > epsilon) {
          details.add(
            ThumbnailCollisionDetail(
              kind: ThumbnailCollisionKind.subject,
              aId: thumbnailElementRoleId(element.role),
              bId: subject.$1,
              overlapArea: area,
            ),
          );
        }
      }
      for (final zone in exclusionZones) {
        final area = element.normRect.intersectionArea(zone.$2);
        if (area > epsilon) {
          details.add(
            ThumbnailCollisionDetail(
              kind: ThumbnailCollisionKind.exclusionZone,
              aId: thumbnailElementRoleId(element.role),
              bId: zone.$1,
              overlapArea: area,
            ),
          );
        }
      }
    }
    for (var i = 0; i < elements.length; i++) {
      for (var j = i + 1; j < elements.length; j++) {
        final area = elements[i].normRect.intersectionArea(
          elements[j].normRect,
        );
        if (area > epsilon) {
          details.add(
            ThumbnailCollisionDetail(
              kind: ThumbnailCollisionKind.elementOverlap,
              aId: thumbnailElementRoleId(elements[i].role),
              bId: thumbnailElementRoleId(elements[j].role),
              overlapArea: area,
            ),
          );
        }
      }
    }
    var subject = false;
    var exclusion = false;
    var element = false;
    for (final detail in details) {
      switch (detail.kind) {
        case ThumbnailCollisionKind.subject:
          subject = true;
        case ThumbnailCollisionKind.exclusionZone:
          exclusion = true;
        case ThumbnailCollisionKind.elementOverlap:
          element = true;
      }
    }
    return ThumbnailCollisionReport(
      hasSubjectCollision: subject,
      hasExclusionZoneCollision: exclusion,
      hasElementOverlap: element,
      isCollisionFree: !subject && !exclusion && !element,
      details: details,
    );
  }

  const ThumbnailCollisionReport._({
    required this.hasSubjectCollision,
    required this.hasExclusionZoneCollision,
    required this.hasElementOverlap,
    required this.isCollisionFree,
    required this.details,
  });

  /// `true` when any typography box overlaps a subject.
  final bool hasSubjectCollision;

  /// `true` when any typography box overlaps a platform UI exclusion.
  final bool hasExclusionZoneCollision;

  /// `true` when typography boxes overlap each other.
  final bool hasElementOverlap;

  /// `true` when no collisions of any kind were recorded.
  final bool isCollisionFree;

  /// Deterministically sorted collision details. Empty when
  /// [isCollisionFree] is true.
  final List<ThumbnailCollisionDetail> details;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'details': [for (final detail in details) detail.toJson()],
    'hasElementOverlap': hasElementOverlap,
    'hasExclusionZoneCollision': hasExclusionZoneCollision,
    'hasSubjectCollision': hasSubjectCollision,
    'isCollisionFree': isCollisionFree,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versionless collision report.
  factory ThumbnailCollisionReport.fromJson(Object? json) {
    final map = requireObject(json, 'collision');
    return ThumbnailCollisionReport(
      hasSubjectCollision: requireBool(
        requireField(map, 'hasSubjectCollision'),
        'hasSubjectCollision',
      ),
      hasExclusionZoneCollision: requireBool(
        requireField(map, 'hasExclusionZoneCollision'),
        'hasExclusionZoneCollision',
      ),
      hasElementOverlap: requireBool(
        requireField(map, 'hasElementOverlap'),
        'hasElementOverlap',
      ),
      isCollisionFree: requireBool(
        requireField(map, 'isCollisionFree'),
        'isCollisionFree',
      ),
      details: [
        for (final item in requireList(requireField(map, 'details'), 'details'))
          ThumbnailCollisionDetail.fromJson(item),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailCollisionReport &&
      other.hasSubjectCollision == hasSubjectCollision &&
      other.hasExclusionZoneCollision == hasExclusionZoneCollision &&
      other.hasElementOverlap == hasElementOverlap &&
      other.isCollisionFree == isCollisionFree &&
      listEquals(other.details, details);

  @override
  int get hashCode => Object.hash(
    hasSubjectCollision,
    hasExclusionZoneCollision,
    hasElementOverlap,
    isCollisionFree,
    Object.hashAll(details),
  );
}

/// Complete immutable typography plan for one platform cover.
final class ThumbnailCompositionPlan {
  /// Creates a plan. Pixel rectangles must correspond to [normRect]
  /// under the recorded canvas size.
  factory ThumbnailCompositionPlan({
    required String presetId,
    required int canvasWidthPx,
    required int canvasHeightPx,
    required ThumbnailNormRect safeArea,
    required ThumbnailPlacedElement headline,
    ThumbnailPlacedElement? subtitle,
    ThumbnailPlacedElement? badge,
    required ThumbnailCollisionReport collision,
    required ThumbnailReadabilityReport readability,
  }) {
    final id = presetId.trim();
    if (id.isEmpty) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'presetId must be a non-empty string',
      );
    }
    if (canvasWidthPx <= 0 || canvasHeightPx <= 0) {
      throw ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'canvas size must be positive, got ${canvasWidthPx}x$canvasHeightPx',
      );
    }
    if (headline.role != ThumbnailElementRole.headline) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'headline element must use the headline role',
      );
    }
    if (subtitle != null && subtitle.role != ThumbnailElementRole.subtitle) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'subtitle element must use the subtitle role',
      );
    }
    if (badge != null && badge.role != ThumbnailElementRole.badge) {
      throw const ThumbnailComposerException(
        ThumbnailComposerErrorCode.invalidField,
        'badge element must use the badge role',
      );
    }
    _assertPixelCorrespondence(headline, canvasWidthPx, canvasHeightPx);
    if (subtitle != null) {
      _assertPixelCorrespondence(subtitle, canvasWidthPx, canvasHeightPx);
    }
    if (badge != null) {
      _assertPixelCorrespondence(badge, canvasWidthPx, canvasHeightPx);
    }
    return ThumbnailCompositionPlan._(
      presetId: id,
      canvasWidthPx: canvasWidthPx,
      canvasHeightPx: canvasHeightPx,
      safeArea: safeArea,
      headline: headline,
      subtitle: subtitle,
      badge: badge,
      collision: collision,
      readability: readability,
    );
  }

  const ThumbnailCompositionPlan._({
    required this.presetId,
    required this.canvasWidthPx,
    required this.canvasHeightPx,
    required this.safeArea,
    required this.headline,
    required this.subtitle,
    required this.badge,
    required this.collision,
    required this.readability,
  });

  /// Stable platform preset id, for example `youtube_16x9`.
  final String presetId;

  /// Canvas width, in pixels.
  final int canvasWidthPx;

  /// Canvas height, in pixels.
  final int canvasHeightPx;

  /// Typography safe area copied from the preset.
  final ThumbnailNormRect safeArea;

  /// Placed main title.
  final ThumbnailPlacedElement headline;

  /// Placed subtitle, if requested.
  final ThumbnailPlacedElement? subtitle;

  /// Placed badge, if requested.
  final ThumbnailPlacedElement? badge;

  /// Collision detection summary.
  final ThumbnailCollisionReport collision;

  /// WCAG contrast diagnosis and enhancement recommendation.
  final ThumbnailReadabilityReport readability;

  /// All placed typography elements in role order (headline, subtitle,
  /// badge).
  List<ThumbnailPlacedElement> get elements => [
    headline,
    ?subtitle,
    ?badge,
  ];

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'badge': badge?.toJson(),
    'canvasHeightPx': canvasHeightPx,
    'canvasWidthPx': canvasWidthPx,
    'collision': collision.toJson(),
    'headline': headline.toJson(),
    'presetId': presetId,
    'readability': readability.toJson(),
    'safeArea': safeArea.toJson(),
    'subtitle': subtitle?.toJson(),
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned composition plan. Re-encoding the result with
  /// [toCanonicalJson] is byte-identical to the source when the source
  /// itself was produced by [toCanonicalJson].
  factory ThumbnailCompositionPlan.fromJson(Object? json) {
    final map = requireObject(json, 'compositionPlan');
    requireVersion(map);
    final subtitleRaw = optionalField(map, 'subtitle');
    final badgeRaw = optionalField(map, 'badge');
    return ThumbnailCompositionPlan(
      presetId: requireString(requireField(map, 'presetId'), 'presetId'),
      canvasWidthPx: requireInt(
        requireField(map, 'canvasWidthPx'),
        'canvasWidthPx',
      ),
      canvasHeightPx: requireInt(
        requireField(map, 'canvasHeightPx'),
        'canvasHeightPx',
      ),
      safeArea: ThumbnailNormRect.fromJson(requireField(map, 'safeArea')),
      headline: ThumbnailPlacedElement.fromJson(requireField(map, 'headline')),
      subtitle: subtitleRaw == null
          ? null
          : ThumbnailPlacedElement.fromJson(subtitleRaw),
      badge: badgeRaw == null
          ? null
          : ThumbnailPlacedElement.fromJson(badgeRaw),
      collision: ThumbnailCollisionReport.fromJson(
        requireField(map, 'collision'),
      ),
      readability: ThumbnailReadabilityReport.fromJson(
        requireField(map, 'readability'),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ThumbnailCompositionPlan &&
      other.presetId == presetId &&
      other.canvasWidthPx == canvasWidthPx &&
      other.canvasHeightPx == canvasHeightPx &&
      other.safeArea == safeArea &&
      other.headline == headline &&
      other.subtitle == subtitle &&
      other.badge == badge &&
      other.collision == collision &&
      other.readability == readability;

  @override
  int get hashCode => Object.hash(
    presetId,
    canvasWidthPx,
    canvasHeightPx,
    safeArea,
    headline,
    subtitle,
    badge,
    collision,
    readability,
  );

  @override
  String toString() =>
      'ThumbnailCompositionPlan($presetId, ${canvasWidthPx}x$canvasHeightPx)';
}

void _assertPixelCorrespondence(
  ThumbnailPlacedElement element,
  int canvasWidthPx,
  int canvasHeightPx,
) {
  final expected = element.normRect.toPixelRect(canvasWidthPx, canvasHeightPx);
  if (expected != element.pixelRect) {
    throw const ThumbnailComposerException(
      ThumbnailComposerErrorCode.invalidField,
      'pixelRect does not correspond to normRect at the canvas size',
    );
  }
}
