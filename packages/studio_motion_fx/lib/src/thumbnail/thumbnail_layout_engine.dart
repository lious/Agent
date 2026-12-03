/// Rule-of-thirds typography layout engine for platform thumbnail covers.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'thumbnail_composition_plan.dart';
import 'thumbnail_focal_subject.dart';
import 'thumbnail_geometry.dart';
import 'thumbnail_json.dart';
import 'thumbnail_readability.dart';

/// Deterministic typography composer.
///
/// Given a [ThumbnailLayoutRequest], the engine:
///
/// 1. Builds a fixed set of rule-of-thirds candidate slots (left /
///    right / top / bottom third bands, plus four corner badge slots)
///    inside the platform safe area.
/// 2. Scores every candidate with a deterministic cost: exclusion-zone
///    overlap (highest penalty), subject overlap, safe-area overflow,
///    rule-of-thirds affinity, and a fixed tie-break order.
/// 3. Places the headline (+ optional subtitle stack) first, then the
///    badge in the remaining safe area so it avoids the title, the
///    subject, and platform UI chrome (for example the YouTube
///    duration badge).
/// 4. Reports collisions honestly (never invents a zero-collision
///    result) and attaches a WCAG 2.1 readability diagnosis.
///
/// All arithmetic is seedless and side-effect free; identical requests
/// produce byte-identical [ThumbnailCompositionPlan.toCanonicalJson]
/// payloads.
final class ThumbnailLayoutEngine {
  /// Creates a stateless engine.
  const ThumbnailLayoutEngine();

  /// Horizontal padding, as a fraction of the canvas, applied inside
  /// the safe area when anchoring a slot.
  static const padNorm = 0.02;

  /// Vertical gap between headline and subtitle, as a fraction of the
  /// canvas.
  static const subtitleGapNorm = 0.012;

  /// Overlaps at or below this area are treated as non-colliding.
  static const collisionEpsilon = 1e-12;

  /// Composes a typography plan for [request].
  ThumbnailCompositionPlan compose(ThumbnailLayoutRequest request) {
    final preset = request.preset;
    final safe = preset.safeArea;
    final sizes = _resolveSizes(request, safe);
    final subjectCenter = _weightedCenter(request.subjects);
    final obstacles = <_Obstacle>[
      for (final subject in request.subjects)
        _Obstacle(
          id: _subjectId(subject, request.subjects),
          bounds: subject.bounds,
          weight: subject.weight,
          kind: _ObstacleKind.subject,
        ),
      for (final zone in preset.exclusionZones)
        _Obstacle(
          id: zone.id,
          bounds: zone.bounds,
          weight: 1.0,
          kind: _ObstacleKind.exclusion,
        ),
    ];

    final titleCandidates = _titleCandidates(
      safe: safe,
      width: sizes.blockWidth,
      height: sizes.blockHeight,
    );
    final titlePick = _pickBest(
      candidates: titleCandidates,
      obstacles: obstacles,
      subjectCenterX: subjectCenter.x,
      subjectCenterY: subjectCenter.y,
      occupancy: const [],
      preferColumnSlots: true,
      safe: safe,
    );

    final split = _splitBlock(
      block: titlePick.rect,
      sizes: sizes,
      hasSubtitle: request.subtitle != null,
    );
    final headlineRect = split.headline;
    final subtitleRect = split.subtitle;

    ThumbnailPlacedElement? badge;
    if (request.badgeText != null) {
      final occupancy = <ThumbnailNormRect>[
        headlineRect,
        ?subtitleRect,
      ];
      final badgeCandidates = _badgeCandidates(
        safe: safe,
        width: sizes.badgeWidth,
        height: sizes.badgeHeight,
      );
      final badgePick = _pickBest(
        candidates: badgeCandidates,
        obstacles: obstacles,
        subjectCenterX: subjectCenter.x,
        subjectCenterY: subjectCenter.y,
        occupancy: occupancy,
        preferColumnSlots: false,
        safe: safe,
      );
      badge = _place(
        role: ThumbnailElementRole.badge,
        text: request.badgeText!,
        rect: badgePick.rect,
        slot: badgePick.slot,
        canvasWidth: preset.widthPx,
        canvasHeight: preset.heightPx,
      );
    }

    final headline = _place(
      role: ThumbnailElementRole.headline,
      text: request.headline,
      rect: headlineRect,
      slot: titlePick.slot,
      canvasWidth: preset.widthPx,
      canvasHeight: preset.heightPx,
    );
    final subtitle = request.subtitle == null
        ? null
        : _place(
            role: ThumbnailElementRole.subtitle,
            text: request.subtitle!,
            rect: subtitleRect!,
            slot: titlePick.slot,
            canvasWidth: preset.widthPx,
            canvasHeight: preset.heightPx,
          );

    final elements = <ThumbnailPlacedElement>[
      headline,
      ?subtitle,
      ?badge,
    ];
    final collision = ThumbnailCollisionReport.inspect(
      elements: elements,
      subjects: [
        for (final subject in request.subjects)
          (_subjectId(subject, request.subjects), subject.bounds),
      ],
      exclusionZones: [
        for (final zone in preset.exclusionZones) (zone.id, zone.bounds),
      ],
    );
    final readability = ThumbnailReadabilityReport.evaluate(
      foreground: request.foregroundColor,
      background: request.backgroundColor,
    );
    return ThumbnailCompositionPlan(
      presetId: preset.id,
      canvasWidthPx: preset.widthPx,
      canvasHeightPx: preset.heightPx,
      safeArea: safe,
      headline: headline,
      subtitle: subtitle,
      badge: badge,
      collision: collision,
      readability: readability,
    );
  }
}

class _Sizes {
  const _Sizes({
    required this.headlineWidth,
    required this.headlineHeight,
    required this.subtitleWidth,
    required this.subtitleHeight,
    required this.badgeWidth,
    required this.badgeHeight,
    required this.gap,
    required this.blockWidth,
    required this.blockHeight,
  });

  final double headlineWidth;
  final double headlineHeight;
  final double subtitleWidth;
  final double subtitleHeight;
  final double badgeWidth;
  final double badgeHeight;
  final double gap;
  final double blockWidth;
  final double blockHeight;
}

class _Split {
  const _Split({required this.headline, this.subtitle});
  final ThumbnailNormRect headline;
  final ThumbnailNormRect? subtitle;
}

_Split _splitBlock({
  required ThumbnailNormRect block,
  required _Sizes sizes,
  required bool hasSubtitle,
}) {
  if (!hasSubtitle) {
    return _Split(
      headline: ThumbnailNormRect.placed(
        left: block.left,
        top: block.top,
        width: sizes.headlineWidth < block.width
            ? sizes.headlineWidth
            : block.width,
        height: sizes.headlineHeight < block.height
            ? sizes.headlineHeight
            : block.height,
        bounds: block,
      ),
    );
  }
  var gap = sizes.gap;
  var headlineHeight = sizes.headlineHeight;
  var subtitleHeight = sizes.subtitleHeight;
  final needed = headlineHeight + gap + subtitleHeight;
  if (needed > block.height) {
    if (block.height <= 0.0) {
      headlineHeight = 0.0;
      subtitleHeight = 0.0;
      gap = 0.0;
    } else {
      gap = gap < block.height * 0.1 ? gap : block.height * 0.1;
      final remain = block.height - gap;
      final total = sizes.headlineHeight + sizes.subtitleHeight;
      if (total <= 0.0) {
        headlineHeight = remain;
        subtitleHeight = 0.0;
      } else {
        headlineHeight = remain * (sizes.headlineHeight / total);
        subtitleHeight = remain - headlineHeight;
      }
    }
  }
  final headline = ThumbnailNormRect.placed(
    left: block.left,
    top: block.top,
    width: sizes.headlineWidth < block.width ? sizes.headlineWidth : block.width,
    height: headlineHeight,
    bounds: block,
  );
  final subtitleTop = canonicalDouble(headline.bottom + gap, 'top');
  final subtitle = ThumbnailNormRect.placed(
    left: block.left,
    top: subtitleTop,
    width: sizes.subtitleWidth < block.width
        ? sizes.subtitleWidth
        : block.width,
    height: subtitleHeight,
    bounds: block,
  );
  return _Split(headline: headline, subtitle: subtitle);
}

_Sizes _resolveSizes(ThumbnailLayoutRequest request, ThumbnailNormRect safe) {
  double fit(double value, double max) {
    final clamped = value < max ? value : max;
    return clamped < 0.0 ? 0.0 : canonicalDouble(clamped, 'size');
  }

  final headlineWidth = fit(
    request.headlineWidthNorm ??
        clampRange(safe.width * 0.55, 'headlineWidth', 0.28, 0.72),
    safe.width,
  );
  final headlineHeight = fit(
    request.headlineHeightNorm ??
        clampRange(safe.height * 0.16, 'headlineHeight', 0.08, 0.18),
    safe.height,
  );
  final hasSubtitle = request.subtitle != null;
  final rawSubtitleWidth = hasSubtitle
      ? (request.subtitleWidthNorm ??
            canonicalDouble(headlineWidth * 0.90, 'subtitleWidth'))
      : 0.0;
  final rawSubtitleHeight = hasSubtitle
      ? (request.subtitleHeightNorm ??
            canonicalDouble(headlineHeight * 0.50, 'subtitleHeight'))
      : 0.0;
  var gap = hasSubtitle ? ThumbnailLayoutEngine.subtitleGapNorm : 0.0;
  var subtitleWidth = fit(rawSubtitleWidth, safe.width);
  var subtitleHeight = fit(rawSubtitleHeight, safe.height);
  var blockHeight = headlineHeight + (hasSubtitle ? gap + subtitleHeight : 0.0);
  if (blockHeight > safe.height) {
    final available = safe.height - headlineHeight;
    if (available <= 0.0) {
      gap = 0.0;
      subtitleHeight = 0.0;
      subtitleWidth = 0.0;
      blockHeight = headlineHeight;
    } else {
      gap = math.min(gap, available * 0.25);
      subtitleHeight = fit(available - gap, safe.height);
      blockHeight = headlineHeight + gap + subtitleHeight;
    }
  }
  final blockWidth = fit(
    headlineWidth > subtitleWidth ? headlineWidth : subtitleWidth,
    safe.width,
  );
  final badgeWidth = fit(
    request.badgeWidthNorm ?? math.min(0.20, safe.width * 0.28),
    safe.width,
  );
  final badgeHeight = fit(
    request.badgeHeightNorm ?? math.min(0.10, safe.height * 0.14),
    safe.height,
  );
  return _Sizes(
    headlineWidth: headlineWidth,
    headlineHeight: headlineHeight,
    subtitleWidth: subtitleWidth,
    subtitleHeight: subtitleHeight,
    badgeWidth: badgeWidth,
    badgeHeight: badgeHeight,
    gap: gap,
    blockWidth: blockWidth,
    blockHeight: canonicalDouble(blockHeight, 'blockHeight'),
  );
}

class _Point {
  const _Point(this.x, this.y);
  final double x;
  final double y;
}

_Point _weightedCenter(List<ThumbnailFocalSubject> subjects) {
  var sumX = 0.0;
  var sumY = 0.0;
  var weight = 0.0;
  for (final subject in subjects) {
    sumX += subject.focalPointX * subject.weight;
    sumY += subject.focalPointY * subject.weight;
    weight += subject.weight;
  }
  if (weight <= 0.0) {
    return const _Point(0.5, 0.5);
  }
  return _Point(
    canonicalDouble(sumX / weight, 'centerX'),
    canonicalDouble(sumY / weight, 'centerY'),
  );
}

String _subjectId(
  ThumbnailFocalSubject subject,
  List<ThumbnailFocalSubject> all,
) {
  if (subject.label != null) {
    return subject.label!;
  }
  if (all.length == 1) {
    return 'subject';
  }
  return 'subject:${all.indexOf(subject)}';
}

enum _ObstacleKind { subject, exclusion }

class _Obstacle {
  const _Obstacle({
    required this.id,
    required this.bounds,
    required this.weight,
    required this.kind,
  });

  final String id;
  final ThumbnailNormRect bounds;
  final double weight;
  final _ObstacleKind kind;
}

class _Candidate {
  const _Candidate({
    required this.slot,
    required this.rect,
    required this.slotRank,
    required this.variantRank,
  });

  final String slot;
  final ThumbnailNormRect rect;
  final int slotRank;
  final int variantRank;
}

const _powerPoints = <_Point>[
  _Point(1 / 3, 1 / 3),
  _Point(2 / 3, 1 / 3),
  _Point(1 / 3, 2 / 3),
  _Point(2 / 3, 2 / 3),
];

List<_Candidate> _titleCandidates({
  required ThumbnailNormRect safe,
  required double width,
  required double height,
}) {
  final boxW = width < safe.width ? width : safe.width;
  final boxH = height < safe.height ? height : safe.height;
  final padX = _usablePad(safe.width, boxW);
  final padY = _usablePad(safe.height, boxH);
  final leftX = safe.left + padX;
  final rightX = safe.right - boxW - padX;
  final topY = safe.top + padY;
  final bottomY = safe.bottom - boxH - padY;
  final centerX = canonicalDouble(safe.centerX - boxW / 2.0, 'left');
  final centerY = canonicalDouble(safe.centerY - boxH / 2.0, 'top');
  final thirdX = canonicalDouble((1.0 / 3.0) - boxW / 2.0, 'left');
  final twoThirdX = canonicalDouble((2.0 / 3.0) - boxW / 2.0, 'left');
  final thirdY = canonicalDouble((1.0 / 3.0) - boxH / 2.0, 'top');
  final twoThirdY = canonicalDouble((2.0 / 3.0) - boxH / 2.0, 'top');

  final raw = <_Candidate>[
    ..._columnVariants(
      slot: 'left_third',
      slotRank: 0,
      x: leftX,
      ys: [centerY, thirdY, twoThirdY, topY, bottomY],
      width: boxW,
      height: boxH,
      safe: safe,
    ),
    ..._columnVariants(
      slot: 'right_third',
      slotRank: 1,
      x: rightX,
      ys: [centerY, thirdY, twoThirdY, topY, bottomY],
      width: boxW,
      height: boxH,
      safe: safe,
    ),
    ..._rowVariants(
      slot: 'top_third',
      slotRank: 2,
      y: topY,
      xs: [centerX, thirdX, twoThirdX, leftX, rightX],
      width: boxW,
      height: boxH,
      safe: safe,
    ),
    ..._rowVariants(
      slot: 'bottom_third',
      slotRank: 3,
      y: bottomY,
      xs: [centerX, thirdX, twoThirdX, leftX, rightX],
      width: boxW,
      height: boxH,
      safe: safe,
    ),
  ];
  return _dedup(raw);
}

List<_Candidate> _badgeCandidates({
  required ThumbnailNormRect safe,
  required double width,
  required double height,
}) {
  final boxW = width < safe.width ? width : safe.width;
  final boxH = height < safe.height ? height : safe.height;
  final padX = _usablePad(safe.width, boxW);
  final padY = _usablePad(safe.height, boxH);
  final leftX = safe.left + padX;
  final rightX = safe.right - boxW - padX;
  final topY = safe.top + padY;
  final bottomY = safe.bottom - boxH - padY;
  final raw = <_Candidate>[
    _anchored(
      slot: 'top_left',
      slotRank: 0,
      variantRank: 0,
      left: leftX,
      top: topY,
      width: boxW,
      height: boxH,
      safe: safe,
    ),
    _anchored(
      slot: 'top_right',
      slotRank: 1,
      variantRank: 0,
      left: rightX,
      top: topY,
      width: boxW,
      height: boxH,
      safe: safe,
    ),
    _anchored(
      slot: 'bottom_left',
      slotRank: 2,
      variantRank: 0,
      left: leftX,
      top: bottomY,
      width: boxW,
      height: boxH,
      safe: safe,
    ),
    _anchored(
      slot: 'bottom_right',
      slotRank: 3,
      variantRank: 0,
      left: rightX,
      top: bottomY,
      width: boxW,
      height: boxH,
      safe: safe,
    ),
  ];
  return _dedup(raw);
}

double _usablePad(double span, double size) {
  final remaining = span - size;
  if (remaining <= 0.0) {
    return 0.0;
  }
  final pad = ThumbnailLayoutEngine.padNorm;
  if (pad * 2.0 > remaining) {
    return canonicalDouble(remaining / 2.0, 'pad');
  }
  return pad;
}

List<_Candidate> _columnVariants({
  required String slot,
  required int slotRank,
  required double x,
  required List<double> ys,
  required double width,
  required double height,
  required ThumbnailNormRect safe,
}) {
  final out = <_Candidate>[];
  for (var i = 0; i < ys.length; i++) {
    out.add(
      _anchored(
        slot: slot,
        slotRank: slotRank,
        variantRank: i,
        left: x,
        top: ys[i],
        width: width,
        height: height,
        safe: safe,
      ),
    );
  }
  return out;
}

List<_Candidate> _rowVariants({
  required String slot,
  required int slotRank,
  required double y,
  required List<double> xs,
  required double width,
  required double height,
  required ThumbnailNormRect safe,
}) {
  final out = <_Candidate>[];
  for (var i = 0; i < xs.length; i++) {
    out.add(
      _anchored(
        slot: slot,
        slotRank: slotRank,
        variantRank: i,
        left: xs[i],
        top: y,
        width: width,
        height: height,
        safe: safe,
      ),
    );
  }
  return out;
}

_Candidate _anchored({
  required String slot,
  required int slotRank,
  required int variantRank,
  required double left,
  required double top,
  required double width,
  required double height,
  required ThumbnailNormRect safe,
}) {
  final rect = ThumbnailNormRect.placed(
    left: left,
    top: top,
    width: width,
    height: height,
    bounds: safe,
  );
  return _Candidate(
    slot: slot,
    rect: rect,
    slotRank: slotRank,
    variantRank: variantRank,
  );
}

List<_Candidate> _dedup(List<_Candidate> input) {
  final out = <_Candidate>[];
  for (final candidate in input) {
    var duplicate = false;
    for (final existing in out) {
      if (existing.slot == candidate.slot &&
          (existing.rect.left - candidate.rect.left).abs() < 1e-12 &&
          (existing.rect.top - candidate.rect.top).abs() < 1e-12 &&
          (existing.rect.width - candidate.rect.width).abs() < 1e-12 &&
          (existing.rect.height - candidate.rect.height).abs() < 1e-12) {
        duplicate = true;
        break;
      }
    }
    if (!duplicate) {
      out.add(candidate);
    }
  }
  return out;
}

class _Scored {
  const _Scored(this.candidate, this.cost);
  final _Candidate candidate;
  final _Cost cost;
}

class _Cost implements Comparable<_Cost> {
  const _Cost({
    required this.exclusionOverlap,
    required this.subjectOverlap,
    required this.elementOverlap,
    required this.overflow,
    required this.slotAffinity,
    required this.thirdsDistance,
    required this.slotRank,
    required this.variantRank,
    required this.left,
    required this.top,
  });

  final double exclusionOverlap;
  final double subjectOverlap;
  final double elementOverlap;
  final double overflow;
  final double slotAffinity;
  final double thirdsDistance;
  final int slotRank;
  final int variantRank;
  final double left;
  final double top;

  @override
  int compareTo(_Cost other) {
    final terms = <int>[
      exclusionOverlap.compareTo(other.exclusionOverlap),
      subjectOverlap.compareTo(other.subjectOverlap),
      elementOverlap.compareTo(other.elementOverlap),
      overflow.compareTo(other.overflow),
      slotAffinity.compareTo(other.slotAffinity),
      thirdsDistance.compareTo(other.thirdsDistance),
      slotRank.compareTo(other.slotRank),
      variantRank.compareTo(other.variantRank),
      left.compareTo(other.left),
      top.compareTo(other.top),
    ];
    for (final term in terms) {
      if (term != 0) {
        return term;
      }
    }
    return 0;
  }
}

_Candidate _pickBest({
  required List<_Candidate> candidates,
  required List<_Obstacle> obstacles,
  required double subjectCenterX,
  required double subjectCenterY,
  required List<ThumbnailNormRect> occupancy,
  required bool preferColumnSlots,
  required ThumbnailNormRect safe,
}) {
  final expanded = _withNudges(candidates, obstacles, occupancy, safe);
  _Scored? best;
  for (final candidate in expanded) {
    final cost = _score(
      candidate: candidate,
      obstacles: obstacles,
      occupancy: occupancy,
      subjectCenterX: subjectCenterX,
      subjectCenterY: subjectCenterY,
      preferColumnSlots: preferColumnSlots,
      safe: safe,
    );
    if (best == null || cost.compareTo(best.cost) < 0) {
      best = _Scored(candidate, cost);
    }
  }
  return best!.candidate;
}

List<_Candidate> _withNudges(
  List<_Candidate> candidates,
  List<_Obstacle> obstacles,
  List<ThumbnailNormRect> occupancy,
  ThumbnailNormRect safe,
) {
  final out = List<_Candidate>.from(candidates);
  var variantBase = 100;
  for (final candidate in candidates) {
    for (final obstacle in obstacles) {
      if (candidate.rect.intersectionArea(obstacle.bounds) <=
          ThumbnailLayoutEngine.collisionEpsilon) {
        continue;
      }
      out.addAll(_nudge(candidate, obstacle.bounds, variantBase, safe));
      variantBase += 4;
    }
    for (final occupied in occupancy) {
      if (candidate.rect.intersectionArea(occupied) <=
          ThumbnailLayoutEngine.collisionEpsilon) {
        continue;
      }
      out.addAll(_nudge(candidate, occupied, variantBase, safe));
      variantBase += 4;
    }
  }
  return _dedup(out);
}

List<_Candidate> _nudge(
  _Candidate candidate,
  ThumbnailNormRect obstacle,
  int variantBase,
  ThumbnailNormRect safe,
) {
  final rect = candidate.rect;
  final options = <({double left, double top, int rank})>[
    (left: obstacle.left - rect.width, top: rect.top, rank: 0),
    (left: obstacle.right, top: rect.top, rank: 1),
    (left: rect.left, top: obstacle.top - rect.height, rank: 2),
    (left: rect.left, top: obstacle.bottom, rank: 3),
  ];
  final out = <_Candidate>[];
  for (final option in options) {
    final placed = ThumbnailNormRect.placed(
      left: option.left,
      top: option.top,
      width: rect.width,
      height: rect.height,
      bounds: safe,
    );
    if (placed.width <= 0.0 || placed.height <= 0.0) {
      continue;
    }
    out.add(
      _Candidate(
        slot: candidate.slot,
        rect: placed,
        slotRank: candidate.slotRank,
        variantRank: variantBase + option.rank,
      ),
    );
  }
  return out;
}

_Cost _score({
  required _Candidate candidate,
  required List<_Obstacle> obstacles,
  required List<ThumbnailNormRect> occupancy,
  required double subjectCenterX,
  required double subjectCenterY,
  required bool preferColumnSlots,
  required ThumbnailNormRect safe,
}) {
  var exclusion = 0.0;
  var subject = 0.0;
  for (final obstacle in obstacles) {
    final area = candidate.rect.intersectionArea(obstacle.bounds);
    if (area <= ThumbnailLayoutEngine.collisionEpsilon) {
      continue;
    }
    switch (obstacle.kind) {
      case _ObstacleKind.exclusion:
        exclusion += area;
      case _ObstacleKind.subject:
        subject += area * obstacle.weight;
    }
  }
  var element = 0.0;
  for (final occupied in occupancy) {
    final area = candidate.rect.intersectionArea(occupied);
    if (area > ThumbnailLayoutEngine.collisionEpsilon) {
      element += area;
    }
  }
  return _Cost(
    exclusionOverlap: canonicalDouble(exclusion, 'exclusionOverlap'),
    subjectOverlap: canonicalDouble(subject, 'subjectOverlap'),
    elementOverlap: canonicalDouble(element, 'elementOverlap'),
    overflow: _overflowArea(candidate.rect, safe),
    slotAffinity: _slotAffinity(
      slot: candidate.slot,
      subjectCenterX: subjectCenterX,
      subjectCenterY: subjectCenterY,
      preferColumnSlots: preferColumnSlots,
    ),
    thirdsDistance: _thirdsDistance(candidate.rect),
    slotRank: candidate.slotRank,
    variantRank: candidate.variantRank,
    left: candidate.rect.left,
    top: candidate.rect.top,
  );
}

double _overflowArea(ThumbnailNormRect rect, ThumbnailNormRect safe) {
  final inside = rect.intersectionArea(safe);
  final overflow = rect.area - inside;
  if (overflow <= ThumbnailLayoutEngine.collisionEpsilon) {
    return 0.0;
  }
  return canonicalDouble(overflow, 'overflow');
}

double _slotAffinity({
  required String slot,
  required double subjectCenterX,
  required double subjectCenterY,
  required bool preferColumnSlots,
}) {
  final dx = subjectCenterX - 0.5;
  final dy = subjectCenterY - 0.5;
  final preferHorizontal =
      preferColumnSlots ? dx.abs() >= dy.abs() * 0.85 : dx.abs() >= dy.abs();
  final preferLeft = dx >= 0.0;
  final preferTop = dy >= 0.0;
  if (!preferColumnSlots) {
    // Badges: prefer the far corners, away from the subject.
    return switch (slot) {
      'top_left' => (preferLeft ? 0.0 : 2.0) + (preferTop ? 0.0 : 0.5),
      'top_right' => (preferLeft ? 2.0 : 0.0) + (preferTop ? 0.0 : 0.5),
      'bottom_left' => (preferLeft ? 0.0 : 2.0) + (preferTop ? 0.5 : 0.0),
      'bottom_right' => (preferLeft ? 2.0 : 0.0) + (preferTop ? 0.5 : 0.0),
      _ => 4.0,
    };
  }
  if (preferHorizontal) {
    return switch (slot) {
      'left_third' => preferLeft ? 0.0 : 3.0,
      'right_third' => preferLeft ? 3.0 : 0.0,
      'top_third' => preferTop ? 1.5 : 2.0,
      'bottom_third' => preferTop ? 2.0 : 1.5,
      _ => 4.0,
    };
  }
  return switch (slot) {
    'top_third' => preferTop ? 0.0 : 3.0,
    'bottom_third' => preferTop ? 3.0 : 0.0,
    'left_third' => preferLeft ? 1.5 : 2.0,
    'right_third' => preferLeft ? 2.0 : 1.5,
    _ => 4.0,
  };
}

double _thirdsDistance(ThumbnailNormRect rect) {
  final cx = rect.centerX;
  final cy = rect.centerY;
  var best = double.infinity;
  for (final point in _powerPoints) {
    final dx = cx - point.x;
    final dy = cy - point.y;
    final distance = math.sqrt(dx * dx + dy * dy);
    if (distance < best) {
      best = distance;
    }
  }
  return canonicalDouble(best, 'thirdsDistance');
}

ThumbnailPlacedElement _place({
  required ThumbnailElementRole role,
  required String text,
  required ThumbnailNormRect rect,
  required String slot,
  required int canvasWidth,
  required int canvasHeight,
}) {
  return ThumbnailPlacedElement(
    role: role,
    text: text,
    normRect: rect,
    pixelRect: rect.toPixelRect(canvasWidth, canvasHeight),
    ruleOfThirdsSlot: slot,
  );
}
