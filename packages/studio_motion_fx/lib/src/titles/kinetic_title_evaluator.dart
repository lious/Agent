/// Deterministic kinetic title evaluator and immutable frame snapshots.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'kinetic_title_template.dart';
import 'title_exceptions.dart';
import 'title_json.dart';
import 'title_phase.dart';
import 'title_safe_area.dart';
import 'title_text_splitter.dart';
import 'title_transform_3d.dart';

/// Per-unit evaluated state at a single timestamp.
final class KineticTitleUnitState {
  /// Creates an immutable unit snapshot.
  factory KineticTitleUnitState({
    required int index,
    required String text,
    required bool isWhitespace,
    required TitlePlaybackPhase phase,
    required double localProgress,
    required double enterProgress,
    required double exitProgress,
    required bool visible,
    required TitleTransform3D transform,
    required double layoutX,
    required double layoutY,
    required double boxWidth,
    required double boxHeight,
    required double unclampedPositionX,
    required double unclampedPositionY,
    required double clampedPositionX,
    required double clampedPositionY,
    required bool wasClampedToSafeArea,
  }) {
    if (index < 0) {
      throw ArgumentError.value(index, 'index', 'must be >= 0');
    }
    return KineticTitleUnitState._(
      index: index,
      text: text,
      isWhitespace: isWhitespace,
      phase: phase,
      localProgress: _clamp01(canonicalDouble(localProgress, 'localProgress')),
      enterProgress: _clamp01(canonicalDouble(enterProgress, 'enterProgress')),
      exitProgress: _clamp01(canonicalDouble(exitProgress, 'exitProgress')),
      visible: visible,
      transform: transform,
      layoutX: canonicalDouble(layoutX, 'layoutX'),
      layoutY: canonicalDouble(layoutY, 'layoutY'),
      boxWidth: _nonNegative(boxWidth, 'boxWidth'),
      boxHeight: _nonNegative(boxHeight, 'boxHeight'),
      unclampedPositionX: canonicalDouble(
        unclampedPositionX,
        'unclampedPositionX',
      ),
      unclampedPositionY: canonicalDouble(
        unclampedPositionY,
        'unclampedPositionY',
      ),
      clampedPositionX: canonicalDouble(clampedPositionX, 'clampedPositionX'),
      clampedPositionY: canonicalDouble(clampedPositionY, 'clampedPositionY'),
      wasClampedToSafeArea: wasClampedToSafeArea,
    );
  }

  const KineticTitleUnitState._({
    required this.index,
    required this.text,
    required this.isWhitespace,
    required this.phase,
    required this.localProgress,
    required this.enterProgress,
    required this.exitProgress,
    required this.visible,
    required this.transform,
    required this.layoutX,
    required this.layoutY,
    required this.boxWidth,
    required this.boxHeight,
    required this.unclampedPositionX,
    required this.unclampedPositionY,
    required this.clampedPositionX,
    required this.clampedPositionY,
    required this.wasClampedToSafeArea,
  });

  /// Zero-based unit index.
  final int index;

  /// Unit text (one rune or one word block).
  final String text;

  /// Whether this unit is a glyph-mode whitespace placeholder.
  final bool isWhitespace;

  /// Unit-local playback phase after stagger is applied.
  final TitlePlaybackPhase phase;

  /// Progress inside the current [phase], in `[0, 1]`.
  final double localProgress;

  /// Enter-window progress in `[0, 1]`. Stays at `1` after enter.
  final double enterProgress;

  /// Exit-window progress in `[0, 1]`. Stays at `0` before exit.
  final double exitProgress;

  /// Whether the unit should be drawn (opacity is greater than zero
  /// and the unit is inside its visible lifetime).
  final bool visible;

  /// Local animation transform (layout-relative, before safe-area
  /// clamping of the canvas position).
  final TitleTransform3D transform;

  /// Rest layout X (unit-canvas, before animation and clamping).
  final double layoutX;

  /// Rest layout Y.
  final double layoutY;

  /// Axis-aligned box width used for safe-area clamping.
  final double boxWidth;

  /// Axis-aligned box height used for safe-area clamping.
  final double boxHeight;

  /// Canvas X after layout + animation, before safe-area clamping.
  final double unclampedPositionX;

  /// Canvas Y after layout + animation, before safe-area clamping.
  final double unclampedPositionY;

  /// Canvas X after safe-area clamping.
  final double clampedPositionX;

  /// Canvas Y after safe-area clamping.
  final double clampedPositionY;

  /// Whether the final position was moved to stay inside the safe area.
  final bool wasClampedToSafeArea;

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'boxHeight': boxHeight,
    'boxWidth': boxWidth,
    'clampedPositionX': clampedPositionX,
    'clampedPositionY': clampedPositionY,
    'enterProgress': enterProgress,
    'exitProgress': exitProgress,
    'index': index,
    'isWhitespace': isWhitespace,
    'layoutX': layoutX,
    'layoutY': layoutY,
    'localProgress': localProgress,
    'phase': phase.name,
    'text': text,
    'transform': transform.toJson(),
    'unclampedPositionX': unclampedPositionX,
    'unclampedPositionY': unclampedPositionY,
    'visible': visible,
    'wasClampedToSafeArea': wasClampedToSafeArea,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a unit-state object.
  factory KineticTitleUnitState.fromJson(Object? json) {
    final map = requireObject(json, 'unit');
    return KineticTitleUnitState(
      index: requireInt(requireField(map, 'index'), 'index'),
      text: requireString(requireField(map, 'text'), 'text'),
      isWhitespace: requireBool(
        requireField(map, 'isWhitespace'),
        'isWhitespace',
      ),
      phase: titlePlaybackPhaseFromId(
        requireString(requireField(map, 'phase'), 'phase'),
      ),
      localProgress: requireFinite(
        requireField(map, 'localProgress'),
        'localProgress',
      ),
      enterProgress: requireFinite(
        requireField(map, 'enterProgress'),
        'enterProgress',
      ),
      exitProgress: requireFinite(
        requireField(map, 'exitProgress'),
        'exitProgress',
      ),
      visible: requireBool(requireField(map, 'visible'), 'visible'),
      transform: TitleTransform3D.fromJson(requireField(map, 'transform')),
      layoutX: requireFinite(requireField(map, 'layoutX'), 'layoutX'),
      layoutY: requireFinite(requireField(map, 'layoutY'), 'layoutY'),
      boxWidth: requireFinite(requireField(map, 'boxWidth'), 'boxWidth'),
      boxHeight: requireFinite(requireField(map, 'boxHeight'), 'boxHeight'),
      unclampedPositionX: requireFinite(
        requireField(map, 'unclampedPositionX'),
        'unclampedPositionX',
      ),
      unclampedPositionY: requireFinite(
        requireField(map, 'unclampedPositionY'),
        'unclampedPositionY',
      ),
      clampedPositionX: requireFinite(
        requireField(map, 'clampedPositionX'),
        'clampedPositionX',
      ),
      clampedPositionY: requireFinite(
        requireField(map, 'clampedPositionY'),
        'clampedPositionY',
      ),
      wasClampedToSafeArea: requireBool(
        requireField(map, 'wasClampedToSafeArea'),
        'wasClampedToSafeArea',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KineticTitleUnitState &&
      other.index == index &&
      other.text == text &&
      other.isWhitespace == isWhitespace &&
      other.phase == phase &&
      other.localProgress == localProgress &&
      other.enterProgress == enterProgress &&
      other.exitProgress == exitProgress &&
      other.visible == visible &&
      other.transform == transform &&
      other.layoutX == layoutX &&
      other.layoutY == layoutY &&
      other.boxWidth == boxWidth &&
      other.boxHeight == boxHeight &&
      other.unclampedPositionX == unclampedPositionX &&
      other.unclampedPositionY == unclampedPositionY &&
      other.clampedPositionX == clampedPositionX &&
      other.clampedPositionY == clampedPositionY &&
      other.wasClampedToSafeArea == wasClampedToSafeArea;

  @override
  int get hashCode => Object.hash(
    index,
    text,
    isWhitespace,
    phase,
    localProgress,
    enterProgress,
    exitProgress,
    visible,
    transform,
    layoutX,
    layoutY,
    boxWidth,
    boxHeight,
    unclampedPositionX,
    unclampedPositionY,
    Object.hash(clampedPositionX, clampedPositionY, wasClampedToSafeArea),
  );
}

/// Immutable evaluated frame of a kinetic title at a single timestamp.
final class KineticTitleFrameState {
  /// Creates an immutable frame snapshot.
  factory KineticTitleFrameState({
    required String templateId,
    required KineticTitleTemplateKind templateKind,
    required String text,
    required TitlePlaybackPhase phase,
    required int timeUs,
    required int totalDurationUs,
    required double globalProgress,
    required TitleStaggerUnit staggerUnit,
    required TitleAspectRatioPreset aspectRatio,
    required TitleSafeAreaSpec safeArea,
    required double anchorX,
    required double anchorY,
    required double unclampedAnchorX,
    required double unclampedAnchorY,
    required double clampedAnchorX,
    required double clampedAnchorY,
    required bool wasAnchorClampedToSafeArea,
    required List<KineticTitleUnitState> units,
  }) {
    return KineticTitleFrameState._(
      templateId: templateId,
      templateKind: templateKind,
      text: text,
      phase: phase,
      timeUs: timeUs,
      totalDurationUs: totalDurationUs,
      globalProgress: _clamp01(
        canonicalDouble(globalProgress, 'globalProgress'),
      ),
      staggerUnit: staggerUnit,
      aspectRatio: aspectRatio,
      safeArea: safeArea,
      anchorX: canonicalDouble(anchorX, 'anchorX'),
      anchorY: canonicalDouble(anchorY, 'anchorY'),
      unclampedAnchorX: canonicalDouble(unclampedAnchorX, 'unclampedAnchorX'),
      unclampedAnchorY: canonicalDouble(unclampedAnchorY, 'unclampedAnchorY'),
      clampedAnchorX: canonicalDouble(clampedAnchorX, 'clampedAnchorX'),
      clampedAnchorY: canonicalDouble(clampedAnchorY, 'clampedAnchorY'),
      wasAnchorClampedToSafeArea: wasAnchorClampedToSafeArea,
      units: unmodifiableList(units),
    );
  }

  const KineticTitleFrameState._({
    required this.templateId,
    required this.templateKind,
    required this.text,
    required this.phase,
    required this.timeUs,
    required this.totalDurationUs,
    required this.globalProgress,
    required this.staggerUnit,
    required this.aspectRatio,
    required this.safeArea,
    required this.anchorX,
    required this.anchorY,
    required this.unclampedAnchorX,
    required this.unclampedAnchorY,
    required this.clampedAnchorX,
    required this.clampedAnchorY,
    required this.wasAnchorClampedToSafeArea,
    required this.units,
  });

  /// Template wire id.
  final String templateId;

  /// Template kind.
  final KineticTitleTemplateKind templateKind;

  /// Source text that was evaluated.
  final String text;

  /// Title-level playback phase (not staggered).
  final TitlePlaybackPhase phase;

  /// Evaluation timestamp, in microseconds (may be negative).
  final int timeUs;

  /// Template total duration, in microseconds.
  final int totalDurationUs;

  /// Title-level 0–1 progress over [totalDurationUs].
  final double globalProgress;

  /// Stagger granularity actually used for this evaluation.
  final TitleStaggerUnit staggerUnit;

  /// Aspect-ratio preset used for safe-area clamping.
  final TitleAspectRatioPreset aspectRatio;

  /// Safe-area rectangle applied to every unit and to the title anchor.
  final TitleSafeAreaSpec safeArea;

  /// Logical anchor X requested for this evaluation (before clamp).
  final double anchorX;

  /// Logical anchor Y requested for this evaluation (before clamp).
  final double anchorY;

  /// Title anchor X before safe-area clamping.
  final double unclampedAnchorX;

  /// Title anchor Y before safe-area clamping.
  final double unclampedAnchorY;

  /// Title anchor X after safe-area clamping.
  final double clampedAnchorX;

  /// Title anchor Y after safe-area clamping.
  final double clampedAnchorY;

  /// Whether the title-level anchor was moved to stay inside the
  /// safe area.
  final bool wasAnchorClampedToSafeArea;

  /// Per-unit snapshots, in index order.
  final List<KineticTitleUnitState> units;

  /// Whether any unit (or the title anchor) was clamped to the safe area.
  bool get wasClampedToSafeArea =>
      wasAnchorClampedToSafeArea ||
      units.any((unit) => unit.wasClampedToSafeArea);

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'anchorX': anchorX,
    'anchorY': anchorY,
    'aspectRatio': titleAspectRatioId(aspectRatio),
    'clampedAnchorX': clampedAnchorX,
    'clampedAnchorY': clampedAnchorY,
    'globalProgress': globalProgress,
    'phase': phase.name,
    'safeArea': safeArea.toJson(),
    'staggerUnit': staggerUnit.name,
    'templateId': templateId,
    'templateKind': kineticTitleTemplateId(templateKind),
    'text': text,
    'timeUs': timeUs,
    'totalDurationUs': totalDurationUs,
    'unclampedAnchorX': unclampedAnchorX,
    'unclampedAnchorY': unclampedAnchorY,
    'units': [for (final unit in units) unit.toJson()],
    'version': 1,
    'wasAnchorClampedToSafeArea': wasAnchorClampedToSafeArea,
    'wasClampedToSafeArea': wasClampedToSafeArea,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a frame-state object.
  factory KineticTitleFrameState.fromJson(Object? json) {
    final map = requireObject(json, 'frame');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'Unsupported frame version: $version',
      );
    }
    final units = [
      for (final item in requireList(requireField(map, 'units'), 'units'))
        KineticTitleUnitState.fromJson(item),
    ];
    return KineticTitleFrameState(
      templateId: requireString(requireField(map, 'templateId'), 'templateId'),
      templateKind: kineticTitleTemplateKindFromId(
        requireString(requireField(map, 'templateKind'), 'templateKind'),
      ),
      text: requireString(requireField(map, 'text'), 'text'),
      phase: titlePlaybackPhaseFromId(
        requireString(requireField(map, 'phase'), 'phase'),
      ),
      timeUs: requireInt(requireField(map, 'timeUs'), 'timeUs'),
      totalDurationUs: requireInt(
        requireField(map, 'totalDurationUs'),
        'totalDurationUs',
      ),
      globalProgress: requireFinite(
        requireField(map, 'globalProgress'),
        'globalProgress',
      ),
      staggerUnit: titleStaggerUnitFromId(
        requireString(requireField(map, 'staggerUnit'), 'staggerUnit'),
      ),
      aspectRatio: titleAspectRatioFromId(
        requireString(requireField(map, 'aspectRatio'), 'aspectRatio'),
      ),
      safeArea: TitleSafeAreaSpec.fromJson(requireField(map, 'safeArea')),
      anchorX: requireFinite(requireField(map, 'anchorX'), 'anchorX'),
      anchorY: requireFinite(requireField(map, 'anchorY'), 'anchorY'),
      unclampedAnchorX: requireFinite(
        requireField(map, 'unclampedAnchorX'),
        'unclampedAnchorX',
      ),
      unclampedAnchorY: requireFinite(
        requireField(map, 'unclampedAnchorY'),
        'unclampedAnchorY',
      ),
      clampedAnchorX: requireFinite(
        requireField(map, 'clampedAnchorX'),
        'clampedAnchorX',
      ),
      clampedAnchorY: requireFinite(
        requireField(map, 'clampedAnchorY'),
        'clampedAnchorY',
      ),
      wasAnchorClampedToSafeArea: requireBool(
        requireField(map, 'wasAnchorClampedToSafeArea'),
        'wasAnchorClampedToSafeArea',
      ),
      units: units,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KineticTitleFrameState &&
      other.templateId == templateId &&
      other.templateKind == templateKind &&
      other.text == text &&
      other.phase == phase &&
      other.timeUs == timeUs &&
      other.totalDurationUs == totalDurationUs &&
      other.globalProgress == globalProgress &&
      other.staggerUnit == staggerUnit &&
      other.aspectRatio == aspectRatio &&
      other.safeArea == safeArea &&
      other.anchorX == anchorX &&
      other.anchorY == anchorY &&
      other.unclampedAnchorX == unclampedAnchorX &&
      other.unclampedAnchorY == unclampedAnchorY &&
      other.clampedAnchorX == clampedAnchorX &&
      other.clampedAnchorY == clampedAnchorY &&
      other.wasAnchorClampedToSafeArea == wasAnchorClampedToSafeArea &&
      listEquals(other.units, units);

  @override
  int get hashCode => Object.hash(
    templateId,
    templateKind,
    text,
    phase,
    timeUs,
    totalDurationUs,
    globalProgress,
    staggerUnit,
    aspectRatio,
    safeArea,
    anchorX,
    anchorY,
    unclampedAnchorX,
    unclampedAnchorY,
    clampedAnchorX,
    clampedAnchorY,
    wasAnchorClampedToSafeArea,
    Object.hashAll(units),
  );
}

/// Deterministic evaluator for [KineticTitleTemplate] animations.
final class KineticTitleEvaluator {
  /// Stateless evaluator. Safe to reuse across evaluations.
  const KineticTitleEvaluator({
    this.textSplitter = const KineticTitleTextSplitter(),
  });

  /// Default width reserved for a single rune when the caller does not
  /// provide a box size. Documented unit-canvas fraction.
  static const defaultWidthPerRune = 0.03;

  /// Default unit box height, as a unit-canvas fraction.
  static const defaultUnitHeight = 0.06;

  /// Default gap between adjacent unit boxes, as a unit-canvas fraction.
  static const defaultUnitGap = 0.008;

  /// Tokenizer used to split the source text.
  final KineticTitleTextSplitter textSplitter;

  /// Evaluates [template] for [text] at [timeUs].
  ///
  /// [staggerUnit] overrides the template default when provided.
  /// [aspectRatio] selects the documented 16:9 / 9:16 / 1:1 safe area.
  /// [anchorX] / [anchorY] override the template's default canvas
  /// anchor (still clamped into the safe area, including [titleBoxWidth]
  /// × [titleBoxHeight] when those are positive).
  ///
  /// Per-unit boxes default to [defaultWidthPerRune] times the unit's
  /// rune count and [defaultUnitHeight], and may be overridden with
  /// [unitWidthPerRune] / [unitHeight].
  KineticTitleFrameState evaluate({
    required KineticTitleTemplate template,
    required String text,
    required int timeUs,
    TitleStaggerUnit? staggerUnit,
    TitleAspectRatioPreset? aspectRatio,
    double? anchorX,
    double? anchorY,
    double? unitWidthPerRune,
    double? unitHeight,
    double unitGap = defaultUnitGap,
    double titleBoxWidth = 0.0,
    double titleBoxHeight = 0.0,
  }) {
    final unitKind = staggerUnit ?? template.staggerUnit;
    final aspect = aspectRatio ?? template.preferredAspectRatio;
    final safeArea = TitleSafeAreaSpec.forAspectRatio(aspect);
    final rawAnchorX = canonicalDouble(anchorX ?? template.anchorX, 'anchorX');
    final rawAnchorY = canonicalDouble(anchorY ?? template.anchorY, 'anchorY');
    final widthPerRune = _positiveOrDefault(
      unitWidthPerRune,
      'unitWidthPerRune',
      defaultWidthPerRune,
    );
    final boxHeight = _positiveOrDefault(
      unitHeight,
      'unitHeight',
      defaultUnitHeight,
    );
    final gap = _nonNegative(unitGap, 'unitGap');

    final tokens = textSplitter.tokenize(text, unitKind);
    final layout = _layoutUnits(
      tokens: tokens,
      anchorX: rawAnchorX,
      anchorY: rawAnchorY,
      widthPerRune: widthPerRune,
      boxHeight: boxHeight,
      gap: gap,
    );

    final timing = _UnitTiming.derive(
      durations: template.durations,
      unitCount: tokens.length,
      requestedStepUs: template.staggerStepUs,
      requestedActiveUs: template.unitActiveDurationUs,
    );

    final units = <KineticTitleUnitState>[];
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      final laidOut = layout[i];
      final clock = timing.clockFor(i, timeUs);
      final tracking = _trackingScale(template.kind, clock);
      final transform = _evaluateTransform(
        kind: template.kind,
        index: i,
        clock: clock,
      );
      final trackingOffsetX = (laidOut.x - rawAnchorX) * (tracking - 1.0);
      final unclampedX = laidOut.x + transform.translateX + trackingOffsetX;
      final unclampedY = laidOut.y + transform.translateY;
      final clamp = safeArea.clampBox(
        x: unclampedX,
        y: unclampedY,
        boxWidth: laidOut.width,
        boxHeight: laidOut.height,
      );
      final bakedTransform = transform.copyWith(
        translateX: transform.translateX + trackingOffsetX,
      );
      units.add(
        KineticTitleUnitState(
          index: token.index,
          text: token.text,
          isWhitespace: token.isWhitespace,
          phase: clock.phase,
          localProgress: clock.localProgress,
          enterProgress: clock.enterProgress,
          exitProgress: clock.exitProgress,
          visible: clock.visible && bakedTransform.opacity > 0.0,
          transform: bakedTransform,
          layoutX: laidOut.x,
          layoutY: laidOut.y,
          boxWidth: laidOut.width,
          boxHeight: laidOut.height,
          unclampedPositionX: unclampedX,
          unclampedPositionY: unclampedY,
          clampedPositionX: clamp.clampedX,
          clampedPositionY: clamp.clampedY,
          wasClampedToSafeArea: clamp.wasClampedToSafeArea,
        ),
      );
    }

    final titleClamp = safeArea.clampBox(
      x: rawAnchorX,
      y: rawAnchorY,
      boxWidth: titleBoxWidth,
      boxHeight: titleBoxHeight,
    );

    return KineticTitleFrameState(
      templateId: template.id,
      templateKind: template.kind,
      text: text,
      phase: template.durations.phaseAt(timeUs),
      timeUs: timeUs,
      totalDurationUs: template.totalDurationUs,
      globalProgress: template.durations.globalProgress(timeUs),
      staggerUnit: unitKind,
      aspectRatio: aspect,
      safeArea: safeArea,
      anchorX: rawAnchorX,
      anchorY: rawAnchorY,
      unclampedAnchorX: titleClamp.unclampedX,
      unclampedAnchorY: titleClamp.unclampedY,
      clampedAnchorX: titleClamp.clampedX,
      clampedAnchorY: titleClamp.clampedY,
      wasAnchorClampedToSafeArea: titleClamp.wasClampedToSafeArea,
      units: units,
    );
  }

  List<_LaidOutUnit> _layoutUnits({
    required List<KineticTitleToken> tokens,
    required double anchorX,
    required double anchorY,
    required double widthPerRune,
    required double boxHeight,
    required double gap,
  }) {
    if (tokens.isEmpty) {
      return const [];
    }
    final widths = [
      for (final token in tokens)
        widthPerRune * (token.runeCount == 0 ? 1 : token.runeCount),
    ];
    var total = 0.0;
    for (final width in widths) {
      total += width;
    }
    if (tokens.length > 1) {
      total += gap * (tokens.length - 1);
    }
    var cursor = anchorX - total / 2.0;
    final result = <_LaidOutUnit>[];
    for (var i = 0; i < tokens.length; i++) {
      final width = widths[i];
      final center = cursor + width / 2.0;
      result.add(
        _LaidOutUnit(x: center, y: anchorY, width: width, height: boxHeight),
      );
      cursor += width + gap;
    }
    return result;
  }

  double _trackingScale(KineticTitleTemplateKind kind, _UnitClock clock) {
    if (kind != KineticTitleTemplateKind.cinematicFadeTrack) {
      return 1.0;
    }
    switch (clock.phase) {
      case TitlePlaybackPhase.beforeEnter:
        return 0.55;
      case TitlePlaybackPhase.entering:
        return _lerp(0.55, 1.0, _easeOutCubic(clock.enterProgress));
      case TitlePlaybackPhase.holding:
        return 1.0;
      case TitlePlaybackPhase.exiting:
        return _lerp(1.0, 1.25, _easeInCubic(clock.exitProgress));
      case TitlePlaybackPhase.afterExit:
        return 1.25;
    }
  }

  TitleTransform3D _evaluateTransform({
    required KineticTitleTemplateKind kind,
    required int index,
    required _UnitClock clock,
  }) {
    switch (kind) {
      case KineticTitleTemplateKind.lowerThirdBroadcast:
        return _lowerThird(clock);
      case KineticTitleTemplateKind.kineticPopIn:
        return _popIn(clock);
      case KineticTitleTemplateKind.flipReveal3d:
        return _flipReveal(clock);
      case KineticTitleTemplateKind.typewriterMinimal:
        return _typewriter(clock);
      case KineticTitleTemplateKind.neonGlitchSlam:
        return _neonGlitch(clock, index);
      case KineticTitleTemplateKind.cinematicFadeTrack:
        return _cinematicFade(clock);
    }
  }

  TitleTransform3D _lowerThird(_UnitClock clock) {
    const slide = 0.14;
    const enterBlur = 8.0;
    switch (clock.phase) {
      case TitlePlaybackPhase.beforeEnter:
        return TitleTransform3D(
          translateY: slide,
          opacity: 0.0,
          blurRadius: enterBlur,
        );
      case TitlePlaybackPhase.entering:
        final t = _easeOutCubic(clock.enterProgress);
        return TitleTransform3D(
          translateY: _lerp(slide, 0.0, t),
          opacity: t,
          blurRadius: _lerp(enterBlur, 0.0, t),
        );
      case TitlePlaybackPhase.holding:
        return TitleTransform3D.identity;
      case TitlePlaybackPhase.exiting:
        final t = _easeInCubic(clock.exitProgress);
        return TitleTransform3D(
          translateY: _lerp(0.0, slide, t),
          opacity: _lerp(1.0, 0.0, t),
        );
      case TitlePlaybackPhase.afterExit:
        return TitleTransform3D(translateY: slide, opacity: 0.0);
    }
  }

  TitleTransform3D _popIn(_UnitClock clock) {
    const startScale = 0.15;
    const startZ = 0.35;
    switch (clock.phase) {
      case TitlePlaybackPhase.beforeEnter:
        return TitleTransform3D.uniform(
          scale: startScale,
          translateZ: startZ,
          opacity: 0.0,
        );
      case TitlePlaybackPhase.entering:
        final t = clock.enterProgress;
        final scale = _lerp(startScale, 1.0, _easeOutBack(t));
        return TitleTransform3D.uniform(
          scale: scale,
          translateZ: _lerp(startZ, 0.0, _easeOutCubic(t)),
          opacity: _clamp01(t / 0.25),
        );
      case TitlePlaybackPhase.holding:
        return TitleTransform3D.identity;
      case TitlePlaybackPhase.exiting:
        final t = _easeInCubic(clock.exitProgress);
        return TitleTransform3D.uniform(
          scale: _lerp(1.0, 0.6, t),
          opacity: _lerp(1.0, 0.0, t),
        );
      case TitlePlaybackPhase.afterExit:
        return TitleTransform3D.uniform(scale: 0.6, opacity: 0.0);
    }
  }

  TitleTransform3D _flipReveal(_UnitClock clock) {
    const startRotate = 90.0;
    const startDepth = 400.0;
    const restDepth = TitleTransform3D.defaultPerspectiveDepth;
    switch (clock.phase) {
      case TitlePlaybackPhase.beforeEnter:
        return TitleTransform3D(
          rotateYDeg: startRotate,
          perspectiveDepth: startDepth,
          opacity: 0.0,
        );
      case TitlePlaybackPhase.entering:
        final t = _easeOutCubic(clock.enterProgress);
        return TitleTransform3D(
          rotateYDeg: _lerp(startRotate, 0.0, t),
          rotateXDeg: _lerp(18.0, 0.0, t),
          perspectiveDepth: _lerp(startDepth, restDepth, t),
          opacity: _clamp01(clock.enterProgress / 0.35),
        );
      case TitlePlaybackPhase.holding:
        return TitleTransform3D.identity;
      case TitlePlaybackPhase.exiting:
        final t = _easeInCubic(clock.exitProgress);
        return TitleTransform3D(
          rotateYDeg: _lerp(0.0, -startRotate, t),
          rotateXDeg: _lerp(0.0, -18.0, t),
          perspectiveDepth: _lerp(restDepth, startDepth, t),
          opacity: _lerp(1.0, 0.0, t),
        );
      case TitlePlaybackPhase.afterExit:
        return TitleTransform3D(
          rotateYDeg: -startRotate,
          rotateXDeg: -18.0,
          perspectiveDepth: startDepth,
          opacity: 0.0,
        );
    }
  }

  TitleTransform3D _typewriter(_UnitClock clock) {
    // Stepped reveal: fully hidden until the unit's enter window,
    // then instantly opaque. No blur at any phase. Exit is a clean
    // linear fade shared by the unit's exit window.
    switch (clock.phase) {
      case TitlePlaybackPhase.beforeEnter:
        return TitleTransform3D(opacity: 0.0);
      case TitlePlaybackPhase.entering:
      case TitlePlaybackPhase.holding:
        return TitleTransform3D.identity;
      case TitlePlaybackPhase.exiting:
        return TitleTransform3D(opacity: 1.0 - clock.exitProgress);
      case TitlePlaybackPhase.afterExit:
        return TitleTransform3D(opacity: 0.0);
    }
  }

  TitleTransform3D _neonGlitch(_UnitClock clock, int index) {
    const startScale = 3.2;
    final env = switch (clock.phase) {
      TitlePlaybackPhase.beforeEnter => 0.0,
      TitlePlaybackPhase.entering => _easeOutCubic(clock.enterProgress),
      TitlePlaybackPhase.holding => 0.22,
      TitlePlaybackPhase.exiting => 1.0 - clock.exitProgress,
      TitlePlaybackPhase.afterExit => 0.0,
    };
    final jitter = _deterministicJitter(index, clock, env);
    switch (clock.phase) {
      case TitlePlaybackPhase.beforeEnter:
        return TitleTransform3D.uniform(scale: startScale, opacity: 0.0);
      case TitlePlaybackPhase.entering:
        final t = _easeOutCubic(clock.enterProgress);
        return TitleTransform3D(
          scaleX: _lerp(startScale, 1.0, t),
          scaleY: _lerp(startScale, 1.0, t),
          translateX: jitter.dx,
          rotateZDeg: jitter.rotateZ,
          opacity: _clamp01(clock.enterProgress / 0.2),
        );
      case TitlePlaybackPhase.holding:
        return TitleTransform3D(
          translateX: jitter.dx,
          rotateZDeg: jitter.rotateZ,
        );
      case TitlePlaybackPhase.exiting:
        // Fast flash-out: two deterministic intensity dips then drop.
        final flash = _flashOpacity(clock.exitProgress);
        return TitleTransform3D(
          translateX: jitter.dx,
          rotateZDeg: jitter.rotateZ,
          scaleX: _lerp(1.0, 1.35, clock.exitProgress),
          scaleY: _lerp(1.0, 1.35, clock.exitProgress),
          opacity: flash,
        );
      case TitlePlaybackPhase.afterExit:
        return TitleTransform3D(opacity: 0.0, scaleX: 1.35, scaleY: 1.35);
    }
  }

  TitleTransform3D _cinematicFade(_UnitClock clock) {
    const enterBlur = 12.0;
    const exitBlur = 8.0;
    switch (clock.phase) {
      case TitlePlaybackPhase.beforeEnter:
        return TitleTransform3D(opacity: 0.0, blurRadius: enterBlur);
      case TitlePlaybackPhase.entering:
        final t = _smoothstep(clock.enterProgress);
        return TitleTransform3D(
          opacity: t,
          blurRadius: _lerp(enterBlur, 0.0, _easeOutCubic(clock.enterProgress)),
        );
      case TitlePlaybackPhase.holding:
        return TitleTransform3D.identity;
      case TitlePlaybackPhase.exiting:
        final t = _easeInCubic(clock.exitProgress);
        return TitleTransform3D(
          opacity: 1.0 - t,
          blurRadius: _lerp(0.0, exitBlur, t),
        );
      case TitlePlaybackPhase.afterExit:
        return TitleTransform3D(opacity: 0.0, blurRadius: exitBlur);
    }
  }

  ({double dx, double rotateZ}) _deterministicJitter(
    int index,
    _UnitClock clock,
    double envelope,
  ) {
    // Pure sinusoidal displacement of the evaluation clock and the
    // unit index. No unseeded (or even seeded) PRNG is used.
    final progress = clock.enterProgress + clock.exitProgress;
    final phaseA = index * 12.9898 + progress * 18.435 + clock.timeUs * 1e-6;
    final phaseB = index * 7.233 + progress * 11.17 + clock.timeUs * 7e-7;
    return (
      dx: math.sin(phaseA) * 0.018 * envelope,
      rotateZ: math.sin(phaseB) * 7.5 * envelope,
    );
  }

  double _flashOpacity(double exitProgress) {
    // Two brief dips then a hard drop near the end of the exit window.
    if (exitProgress >= 0.85) {
      return 0.0;
    }
    final pulse = math.sin(exitProgress * math.pi * 6.0).abs();
    return _clamp01(1.0 - exitProgress * 0.35 - pulse * 0.25);
  }
}

final class _LaidOutUnit {
  const _LaidOutUnit({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;
}

final class _UnitTiming {
  const _UnitTiming({
    required this.durations,
    required this.enterActiveUs,
    required this.enterStepUs,
    required this.exitActiveUs,
    required this.exitStepUs,
  });

  final TitlePhaseDurations durations;
  final int enterActiveUs;
  final int enterStepUs;
  final int exitActiveUs;
  final int exitStepUs;

  factory _UnitTiming.derive({
    required TitlePhaseDurations durations,
    required int unitCount,
    required int requestedStepUs,
    required int requestedActiveUs,
  }) {
    final enter = _fitWindow(
      windowUs: durations.enterDurationUs,
      unitCount: unitCount,
      requestedStepUs: requestedStepUs,
      requestedActiveUs: requestedActiveUs,
    );
    final exit = _fitWindow(
      windowUs: durations.exitDurationUs,
      unitCount: unitCount,
      requestedStepUs: requestedStepUs,
      requestedActiveUs: requestedActiveUs,
    );
    return _UnitTiming(
      durations: durations,
      enterActiveUs: enter.activeUs,
      enterStepUs: enter.stepUs,
      exitActiveUs: exit.activeUs,
      exitStepUs: exit.stepUs,
    );
  }

  static ({int activeUs, int stepUs}) _fitWindow({
    required int windowUs,
    required int unitCount,
    required int requestedStepUs,
    required int requestedActiveUs,
  }) {
    if (windowUs <= 0 || unitCount <= 0) {
      return (activeUs: 0, stepUs: 0);
    }
    final active = requestedActiveUs < windowUs ? requestedActiveUs : windowUs;
    if (unitCount <= 1) {
      return (activeUs: active, stepUs: 0);
    }
    final reserve = windowUs - active;
    if (reserve <= 0) {
      return (activeUs: active, stepUs: 0);
    }
    final maxStep = reserve ~/ (unitCount - 1);
    final step = requestedStepUs < maxStep ? requestedStepUs : maxStep;
    return (activeUs: active, stepUs: step);
  }

  _UnitClock clockFor(int index, int timeUs) {
    final enterStart = index * enterStepUs;
    final enterEnd = enterStart + enterActiveUs;
    final exitStart = durations.exitStartUs + index * exitStepUs;
    final exitEnd = exitStart + exitActiveUs;

    TitlePlaybackPhase phase;
    double localProgress;
    double enterProgress;
    double exitProgress;

    if (timeUs < enterStart) {
      phase = TitlePlaybackPhase.beforeEnter;
      localProgress = 0.0;
      enterProgress = 0.0;
      exitProgress = 0.0;
    } else if (enterActiveUs > 0 && timeUs < enterEnd) {
      phase = TitlePlaybackPhase.entering;
      enterProgress = (timeUs - enterStart) / enterActiveUs;
      localProgress = enterProgress;
      exitProgress = 0.0;
    } else if (timeUs < exitStart || exitActiveUs <= 0 && timeUs < exitEnd) {
      // Holding (or a zero-length exit that has not yet been passed).
      if (timeUs >= durations.totalDurationUs && exitActiveUs <= 0) {
        phase = TitlePlaybackPhase.afterExit;
        localProgress = 1.0;
        enterProgress = 1.0;
        exitProgress = 1.0;
      } else {
        phase = TitlePlaybackPhase.holding;
        localProgress = 1.0;
        enterProgress = 1.0;
        exitProgress = 0.0;
      }
    } else if (exitActiveUs > 0 && timeUs < exitEnd) {
      phase = TitlePlaybackPhase.exiting;
      enterProgress = 1.0;
      exitProgress = (timeUs - exitStart) / exitActiveUs;
      localProgress = exitProgress;
    } else {
      phase = TitlePlaybackPhase.afterExit;
      localProgress = 1.0;
      enterProgress = 1.0;
      exitProgress = 1.0;
    }

    final visible =
        phase != TitlePlaybackPhase.beforeEnter &&
        phase != TitlePlaybackPhase.afterExit;
    return _UnitClock(
      timeUs: timeUs,
      phase: phase,
      localProgress: _clamp01(localProgress),
      enterProgress: _clamp01(enterProgress),
      exitProgress: _clamp01(exitProgress),
      visible: visible,
    );
  }
}

final class _UnitClock {
  const _UnitClock({
    required this.timeUs,
    required this.phase,
    required this.localProgress,
    required this.enterProgress,
    required this.exitProgress,
    required this.visible,
  });

  final int timeUs;
  final TitlePlaybackPhase phase;
  final double localProgress;
  final double enterProgress;
  final double exitProgress;
  final bool visible;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

double _clamp01(double value) {
  if (value < 0.0) {
    return 0.0;
  }
  if (value > 1.0) {
    return 1.0;
  }
  return value == 0.0 ? 0.0 : value;
}

double _nonNegative(double value, String name) {
  final finite = canonicalDouble(value, name);
  if (finite < 0.0) {
    throw KineticTitleException(
      KineticTitleErrorCode.invalidField,
      '$name must be >= 0',
    );
  }
  return finite;
}

double _positiveOrDefault(double? value, String name, double fallback) {
  if (value == null) {
    return fallback;
  }
  final finite = canonicalDouble(value, name);
  if (finite <= 0.0) {
    throw KineticTitleException(
      KineticTitleErrorCode.invalidField,
      '$name must be > 0',
    );
  }
  return finite;
}

double _easeOutCubic(double t) {
  final u = 1.0 - _clamp01(t);
  return 1.0 - u * u * u;
}

double _easeInCubic(double t) {
  final u = _clamp01(t);
  return u * u * u;
}

double _smoothstep(double t) {
  final u = _clamp01(t);
  return u * u * (3.0 - 2.0 * u);
}

/// Standard ease-out-back; overshoots above 1.0 before settling at 1.0.
double _easeOutBack(double t, {double overshoot = 1.70158}) {
  final u = _clamp01(t) - 1.0;
  final c = overshoot;
  return 1.0 + u * u * ((c + 1.0) * u + c);
}
