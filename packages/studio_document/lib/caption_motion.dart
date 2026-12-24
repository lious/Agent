/// Caption motion (enter / exit / loop + word highlight) data layer.
///
/// Web-safe: no `dart:io`. Integer times and integer output attributes.
/// Schema: `studio.captionMotion.v2` keyed by caption cue id (`byCaptionId`).
/// Does not implement burn-in, UI wiring, or product-shell persistence.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'dynamic_captions.dart';

const String kCaptionMotionSchemaV2 = 'studio.captionMotion.v2';
/// Project-level `extensions` key (lowercase to satisfy `schemas/project.schema.json` `^[a-z][a-z0-9_.-]{1,127}$`).
const String kCaptionMotionExtensionKey = 'studio.caption_motion.v2';
const String kCaptionMotionInvalid = 'CAPTION_MOTION_INVALID';
const String kCaptionMotionDurationScaled = 'captionMotionDurationScaled';
const String kCaptionMotionOrphanPrefix = 'captionMotionOrphanCaption:';

const Set<String> kEnterPresets = {
  'none',
  'fadeIn',
  'slideIn',
  'scaleIn',
  'bounceIn',
  'typewriter',
};
const Set<String> kExitPresets = {'none', 'fadeOut', 'slideOut'};
const Set<String> kLoopPresets = {
  'none',
  'sway',
  'blink',
  'breathe',
  'perCharPulse',
};
const Set<String> kDirections = {'left', 'right', 'up', 'down'};
const Set<String> kEasings = {'linear', 'easeIn', 'easeOut', 'easeInOut'};
const Set<String> kWordHighlightModes = {'none', 'karaoke', 'bounce'};

Never _invalid([String path = '']) =>
    throw StudioException(kCaptionMotionInvalid, path);

int _requireInt(Object? value, String path, {int? min, int? max}) {
  if (value is! int) _invalid(path);
  if (min != null && value < min) _invalid(path);
  if (max != null && value > max) _invalid(path);
  return value;
}

String? _optionalString(Object? value, String path) {
  if (value == null) return null;
  if (value is! String) _invalid(path);
  return value;
}

/// Output canvas for pixel offsets. Slide distance uses [captionHeightPx].
final class CaptionCanvas {
  const CaptionCanvas({
    required this.widthPx,
    required this.heightPx,
    this.captionHeightPx = 48,
  }) : assert(widthPx > 0),
       assert(heightPx > 0),
       assert(captionHeightPx > 0);

  final int widthPx;
  final int heightPx;
  final int captionHeightPx;
}

/// Enter animation slot.
final class CaptionMotionEnter {
  CaptionMotionEnter({
    required this.preset,
    required this.durationMs,
    this.direction,
    this.easing = 'easeOut',
  }) {
    if (!kEnterPresets.contains(preset)) _invalid('enter.preset');
    if (durationMs < 0) _invalid('enter.durationMs');
    if (preset == 'slideIn') {
      if (direction == null || !kDirections.contains(direction)) {
        _invalid('enter.direction');
      }
    } else if (direction != null) {
      _invalid('enter.direction');
    }
    if (preset == 'bounceIn') {
      // Bounce uses a fixed overshoot curve; easing is stored but ignored.
      if (!kEasings.contains(easing)) _invalid('enter.easing');
    } else if (!kEasings.contains(easing)) {
      _invalid('enter.easing');
    }
    if (preset == 'none' && durationMs != 0) _invalid('enter.durationMs');
  }

  final String preset;
  final int durationMs;
  final String? direction;
  final String easing;

  int get effectiveDurationMs => preset == 'none' ? 0 : durationMs;

  Map<String, Object?> toJson() => {
        'preset': preset,
        'durationMs': durationMs,
        'direction': direction,
        'easing': easing,
      };

  factory CaptionMotionEnter.fromJson(Map<String, dynamic> json) {
    return CaptionMotionEnter(
      preset: _optionalString(json['preset'], 'enter.preset') ??
          _invalid('enter.preset'),
      durationMs: _requireInt(json['durationMs'], 'enter.durationMs', min: 0),
      direction: _optionalString(json['direction'], 'enter.direction'),
      easing: _optionalString(json['easing'], 'enter.easing') ?? 'easeOut',
    );
  }

  static CaptionMotionEnter none() =>
      CaptionMotionEnter(preset: 'none', durationMs: 0, easing: 'linear');
}

/// Exit animation slot.
final class CaptionMotionExit {
  CaptionMotionExit({
    required this.preset,
    required this.durationMs,
    this.direction,
    this.easing = 'easeIn',
  }) {
    if (!kExitPresets.contains(preset)) _invalid('exit.preset');
    if (durationMs < 0) _invalid('exit.durationMs');
    if (preset == 'slideOut') {
      if (direction == null || !kDirections.contains(direction)) {
        _invalid('exit.direction');
      }
    } else if (direction != null) {
      _invalid('exit.direction');
    }
    if (!kEasings.contains(easing)) _invalid('exit.easing');
    if (preset == 'none' && durationMs != 0) _invalid('exit.durationMs');
  }

  final String preset;
  final int durationMs;
  final String? direction;
  final String easing;

  int get effectiveDurationMs => preset == 'none' ? 0 : durationMs;

  Map<String, Object?> toJson() => {
        'preset': preset,
        'durationMs': durationMs,
        'direction': direction,
        'easing': easing,
      };

  factory CaptionMotionExit.fromJson(Map<String, dynamic> json) {
    return CaptionMotionExit(
      preset: _optionalString(json['preset'], 'exit.preset') ??
          _invalid('exit.preset'),
      durationMs: _requireInt(json['durationMs'], 'exit.durationMs', min: 0),
      direction: _optionalString(json['direction'], 'exit.direction'),
      easing: _optionalString(json['easing'], 'exit.easing') ?? 'easeIn',
    );
  }

  static CaptionMotionExit none() =>
      CaptionMotionExit(preset: 'none', durationMs: 0, easing: 'linear');
}

/// Loop animation slot (runs only in the hold window).
final class CaptionMotionLoop {
  CaptionMotionLoop({
    required this.preset,
    required this.cycleMs,
    required this.amplitudePermille,
  }) {
    if (!kLoopPresets.contains(preset)) _invalid('loop.preset');
    if (preset == 'none') {
      if (cycleMs != 0) _invalid('loop.cycleMs');
      if (amplitudePermille != 0) _invalid('loop.amplitudePermille');
      return;
    }
    if (cycleMs <= 0) _invalid('loop.cycleMs');
    // Amplitude ranges by preset (design §3.2: range limited per preset).
    switch (preset) {
      case 'sway':
        // Peak rotation in milli-degrees = amplitudePermille * 100 (±6° at 60).
        if (amplitudePermille < 1 || amplitudePermille > 900) {
          _invalid('loop.amplitudePermille');
        }
      case 'blink':
        // Low opacity floor in permille (default 300 in sampler when 300).
        if (amplitudePermille < 0 || amplitudePermille > 900) {
          _invalid('loop.amplitudePermille');
        }
      case 'breathe':
      case 'perCharPulse':
        if (amplitudePermille < 1 || amplitudePermille > 500) {
          _invalid('loop.amplitudePermille');
        }
    }
  }

  final String preset;
  final int cycleMs;
  final int amplitudePermille;

  Map<String, Object?> toJson() => {
        'preset': preset,
        'cycleMs': cycleMs,
        'amplitudePermille': amplitudePermille,
      };

  factory CaptionMotionLoop.fromJson(Map<String, dynamic> json) {
    return CaptionMotionLoop(
      preset: _optionalString(json['preset'], 'loop.preset') ??
          _invalid('loop.preset'),
      cycleMs: _requireInt(json['cycleMs'], 'loop.cycleMs', min: 0),
      amplitudePermille:
          _requireInt(json['amplitudePermille'], 'loop.amplitudePermille', min: 0),
    );
  }

  static CaptionMotionLoop none() =>
      CaptionMotionLoop(preset: 'none', cycleMs: 0, amplitudePermille: 0);
}

/// Word-highlight additive layer (not one of the three CapCut text-animation slots).
final class CaptionWordHighlight {
  CaptionWordHighlight({required this.mode}) {
    if (!kWordHighlightModes.contains(mode)) {
      _invalid('wordHighlight.mode');
    }
  }

  final String mode;

  Map<String, Object?> toJson() => {'mode': mode};

  factory CaptionWordHighlight.fromJson(Map<String, dynamic> json) {
    return CaptionWordHighlight(
      mode: _optionalString(json['mode'], 'wordHighlight.mode') ??
          _invalid('wordHighlight.mode'),
    );
  }

  static CaptionWordHighlight none() => CaptionWordHighlight(mode: 'none');
}

/// Per-caption-cue motion specification. Enter, exit, and loop may all be set.
final class CaptionMotionSpec {
  CaptionMotionSpec({
    this.timeBase = 'captionLocalMs',
    CaptionMotionEnter? enter,
    CaptionMotionExit? exit,
    CaptionMotionLoop? loop,
    CaptionWordHighlight? wordHighlight,
  })  : enter = enter ?? CaptionMotionEnter.none(),
        exit = exit ?? CaptionMotionExit.none(),
        loop = loop ?? CaptionMotionLoop.none(),
        wordHighlight = wordHighlight ?? CaptionWordHighlight.none() {
    if (timeBase != 'captionLocalMs') _invalid('timeBase');
  }

  final String timeBase;
  final CaptionMotionEnter enter;
  final CaptionMotionExit exit;
  final CaptionMotionLoop loop;
  final CaptionWordHighlight wordHighlight;

  Map<String, Object?> toJson() => {
        'timeBase': timeBase,
        'enter': enter.toJson(),
        'exit': exit.toJson(),
        'loop': loop.toJson(),
        'wordHighlight': wordHighlight.toJson(),
      };

  factory CaptionMotionSpec.fromJson(Map<String, dynamic> json) {
    final enterRaw = json['enter'];
    final exitRaw = json['exit'];
    final loopRaw = json['loop'];
    final whRaw = json['wordHighlight'];
    if (enterRaw != null && enterRaw is! Map) _invalid('enter');
    if (exitRaw != null && exitRaw is! Map) _invalid('exit');
    if (loopRaw != null && loopRaw is! Map) _invalid('loop');
    if (whRaw != null && whRaw is! Map) _invalid('wordHighlight');
    return CaptionMotionSpec(
      timeBase: _optionalString(json['timeBase'], 'timeBase') ?? 'captionLocalMs',
      enter: enterRaw == null
          ? null
          : CaptionMotionEnter.fromJson(Map<String, dynamic>.from(enterRaw as Map)),
      exit: exitRaw == null
          ? null
          : CaptionMotionExit.fromJson(Map<String, dynamic>.from(exitRaw as Map)),
      loop: loopRaw == null
          ? null
          : CaptionMotionLoop.fromJson(Map<String, dynamic>.from(loopRaw as Map)),
      wordHighlight: whRaw == null
          ? null
          : CaptionWordHighlight.fromJson(
              Map<String, dynamic>.from(whRaw as Map),
            ),
    );
  }

  CaptionMotionSpec copyWith({
    CaptionMotionEnter? enter,
    CaptionMotionExit? exit,
    CaptionMotionLoop? loop,
    CaptionWordHighlight? wordHighlight,
  }) =>
      CaptionMotionSpec(
        timeBase: timeBase,
        enter: enter ?? this.enter,
        exit: exit ?? this.exit,
        loop: loop ?? this.loop,
        wordHighlight: wordHighlight ?? this.wordHighlight,
      );
}

/// Resolved enter/exit durations for one caption cue duration [D] ms.
final class CaptionMotionTiming {
  const CaptionMotionTiming({
    required this.captionDurationMs,
    required this.enterMs,
    required this.exitMs,
    required this.scaled,
  });

  final int captionDurationMs;
  final int enterMs;
  final int exitMs;
  final bool scaled;

  int get holdMs {
    final h = captionDurationMs - enterMs - exitMs;
    return h < 0 ? 0 : h;
  }

  /// Tips for UI; includes [kCaptionMotionDurationScaled] when shortened.
  List<String> get tips =>
      scaled ? const [kCaptionMotionDurationScaled] : const [];
}

/// Apply §3.3 duration rules. Does not clamp invalid specs; call on a valid spec.
CaptionMotionTiming resolveCaptionMotionTiming(
  CaptionMotionSpec spec,
  int captionDurationMs,
) {
  if (captionDurationMs < 0) _invalid('captionDurationMs');
  final enterReq = spec.enter.effectiveDurationMs;
  final exitReq = spec.exit.effectiveDurationMs;
  if (enterReq + exitReq <= captionDurationMs) {
    return CaptionMotionTiming(
      captionDurationMs: captionDurationMs,
      enterMs: enterReq,
      exitMs: exitReq,
      scaled: false,
    );
  }
  final sum = enterReq + exitReq;
  // Integer: Ein = enter * D ~/ (enter + exit); Eout = D - Ein.
  final ein = enterReq * captionDurationMs ~/ sum;
  final eout = captionDurationMs - ein;
  return CaptionMotionTiming(
    captionDurationMs: captionDurationMs,
    enterMs: ein,
    exitMs: eout,
    scaled: true,
  );
}

/// Document fragment for `professional.captionMotion`.
final class CaptionMotionDocument {
  CaptionMotionDocument({
    this.schema = kCaptionMotionSchemaV2,
    Map<String, CaptionMotionSpec>? byCaptionId,
  }) : byCaptionId = Map.unmodifiable(byCaptionId ?? const {}) {
    if (schema != kCaptionMotionSchemaV2) _invalid('schema');
    for (final id in this.byCaptionId.keys) {
      requireId(id);
    }
  }

  final String schema;
  final Map<String, CaptionMotionSpec> byCaptionId;

  Map<String, Object?> toJson() => {
        'schema': schema,
        'byCaptionId': {
          for (final e in byCaptionId.entries) e.key: e.value.toJson(),
        },
      };

  factory CaptionMotionDocument.fromJson(Map<String, dynamic> json) {
    final schema =
        _optionalString(json['schema'], 'schema') ?? kCaptionMotionSchemaV2;
    if (schema != kCaptionMotionSchemaV2) _invalid('schema');
    if (json.containsKey('byClipId')) _invalid('byClipId');
    if (json.containsKey('burnIn')) _invalid('burnIn');
    final raw = json['byCaptionId'];
    if (raw == null) {
      return CaptionMotionDocument(schema: schema);
    }
    if (raw is! Map) _invalid('byCaptionId');
    final out = <String, CaptionMotionSpec>{};
    for (final entry in raw.entries) {
      final key = entry.key;
      if (key is! String) _invalid('byCaptionId');
      requireId(key);
      final value = entry.value;
      if (value is! Map) _invalid('byCaptionId.$key');
      out[key] = CaptionMotionSpec.fromJson(Map<String, dynamic>.from(value));
    }
    return CaptionMotionDocument(schema: schema, byCaptionId: out);
  }

  CaptionMotionDocument upsert(String captionId, CaptionMotionSpec spec) {
    requireId(captionId);
    return CaptionMotionDocument(
      schema: schema,
      byCaptionId: {...byCaptionId, captionId: spec},
    );
  }

  CaptionMotionDocument remove(String captionId) {
    if (!byCaptionId.containsKey(captionId)) return this;
    final next = Map<String, CaptionMotionSpec>.from(byCaptionId)
      ..remove(captionId);
    return CaptionMotionDocument(schema: schema, byCaptionId: next);
  }
}

/// Read `professional.captionMotion` from a professional map; missing → empty.
CaptionMotionDocument readCaptionMotion(Map<String, dynamic>? professional) {
  if (professional == null) return CaptionMotionDocument();
  final raw = professional['captionMotion'];
  if (raw == null) return CaptionMotionDocument();
  if (raw is! Map) _invalid('captionMotion');
  return CaptionMotionDocument.fromJson(Map<String, dynamic>.from(raw));
}

/// Write [doc] under `professional.captionMotion` without mutating [professional].
Map<String, dynamic> writeCaptionMotion(
  Map<String, dynamic> professional,
  CaptionMotionDocument doc,
) {
  final next = Map<String, dynamic>.from(professional);
  next['captionMotion'] = doc.toJson();
  return next;
}

/// Returns true when [docJson]['extensions'] is empty or contains only a valid
/// [kCaptionMotionSchemaV2] document (pure integer parameters, zero external
/// blob/resource edges). Throws [StudioException] with [kCaptionMotionInvalid]
/// if the [kCaptionMotionSchemaV2] payload is malformed.
const String _kAdmittedCaptionStyleExtensionKey = 'studio.caption_style.v1';

bool hasOnlyAdmittedCaptionMotionExtension(Map<String, dynamic> docJson) {
  final ext = docJson['extensions'];
  if (ext is! Map || ext.isEmpty) return true;
  for (final key in ext.keys) {
    if (key == kCaptionMotionExtensionKey) {
      final raw = ext[key];
      if (raw is! Map) _invalid(kCaptionMotionSchemaV2);
      CaptionMotionDocument.fromJson(Map<String, dynamic>.from(raw));
    } else if (key == _kAdmittedCaptionStyleExtensionKey) {
      final raw = ext[key];
      if (raw is! Map ||
          raw['schema'] != _kAdmittedCaptionStyleExtensionKey ||
          raw['byCaptionId'] is! Map) {
        return false;
      }
      final byId = raw['byCaptionId'] as Map;
      for (final entry in byId.values) {
        if (entry is! Map ||
            entry['enabled'] is! bool ||
            entry['parameters'] is! Map) {
          return false;
        }
      }
    } else {
      return false;
    }
  }
  return true;
}

/// Read `extensions['studio.captionMotion.v2']` from a project document JSON.
CaptionMotionDocument readProjectCaptionMotion(Map<String, dynamic> docJson) {
  final ext = docJson['extensions'];
  if (ext is! Map) return CaptionMotionDocument();
  final raw = ext[kCaptionMotionExtensionKey];
  if (raw == null) return CaptionMotionDocument();
  if (raw is! Map) _invalid(kCaptionMotionSchemaV2);
  return CaptionMotionDocument.fromJson(Map<String, dynamic>.from(raw));
}

/// Write [doc] into `extensions['studio.captionMotion.v2']` on a shallow copy
/// of [docJson]. Removes the key when [doc.byCaptionId] is empty.
Map<String, dynamic> writeProjectCaptionMotion(
  Map<String, dynamic> docJson,
  CaptionMotionDocument doc,
) {
  final next = Map<String, dynamic>.from(docJson);
  final ext = Map<String, dynamic>.from(
    (docJson['extensions'] as Map?) ?? const {},
  );
  if (doc.byCaptionId.isEmpty) {
    ext.remove(kCaptionMotionExtensionKey);
  } else {
    ext[kCaptionMotionExtensionKey] = doc.toJson();
  }
  next['extensions'] = ext;
  return next;
}

/// Read-only mapping from legacy workbench `captionStyle` (§3.5). Does not write back.
CaptionMotionSpec mapLegacyCaptionStyle(
  String captionStyle, {
  required int captionDurationMs,
}) {
  if (captionDurationMs < 0) _invalid('captionDurationMs');
  switch (captionStyle) {
    case 'karaoke':
      return CaptionMotionSpec(
        wordHighlight: CaptionWordHighlight(mode: 'karaoke'),
      );
    case 'bounce':
      return CaptionMotionSpec(
        wordHighlight: CaptionWordHighlight(mode: 'bounce'),
      );
    case 'typewriter':
      return CaptionMotionSpec(
        enter: CaptionMotionEnter(
          preset: 'typewriter',
          durationMs: captionDurationMs,
          easing: 'linear',
        ),
      );
    default:
      _invalid('captionStyle');
  }
}

/// After a caption-cue split: left keeps [leftId]; right inherits a copy at [rightId].
CaptionMotionDocument inheritMotionOnCaptionSplit(
  CaptionMotionDocument doc, {
  required String leftId,
  required String rightId,
}) {
  requireId(leftId);
  requireId(rightId);
  final left = doc.byCaptionId[leftId];
  if (left == null) return doc;
  // Deep-enough copy via JSON roundtrip of the spec.
  final inherited = CaptionMotionSpec.fromJson(
    Map<String, dynamic>.from(left.toJson()),
  );
  return doc.upsert(rightId, inherited);
}

/// Pure data undo for the split inheritance: drop `byCaptionId[rightId]`.
/// Does not touch product-shell undo; call from a future combined edit.
CaptionMotionDocument undoMotionInheritanceOnCaptionSplit(
  CaptionMotionDocument doc, {
  required String rightId,
}) {
  requireId(rightId);
  return doc.remove(rightId);
}

/// Orphan diagnostics: motion keys with no matching caption cue id.
/// Does not auto-delete.
List<String> diagnoseCaptionMotionOrphans(
  CaptionMotionDocument doc,
  Iterable<String> existingCaptionIds,
) {
  final existing = existingCaptionIds.toSet();
  final out = <String>[];
  for (final id in doc.byCaptionId.keys) {
    if (!existing.contains(id)) {
      out.add('$kCaptionMotionOrphanPrefix$id');
    }
  }
  out.sort();
  return List.unmodifiable(out);
}

/// Per-unit (glyph/word) sample attributes.
final class CaptionMotionUnitFrame {
  const CaptionMotionUnitFrame({
    required this.visible,
    required this.opacityPermille,
    required this.scalePermille,
    required this.colorRole,
  });

  final bool visible;
  final int opacityPermille;
  final int scalePermille;

  /// `normal` / `highlight` / `read` / `unread`.
  final String colorRole;

  Map<String, Object?> toJson() => {
        'visible': visible,
        'opacityPermille': opacityPermille,
        'scalePermille': scalePermille,
        'colorRole': colorRole,
      };
}

/// Integer sample result for one local time.
final class CaptionMotionFrame {
  const CaptionMotionFrame({
    required this.opacityPermille,
    required this.scalePermilleX,
    required this.scalePermilleY,
    required this.offsetXPx,
    required this.offsetYPx,
    required this.rotationMilliDeg,
    required this.units,
    required this.timing,
    required this.window,
  });

  final int opacityPermille;
  final int scalePermilleX;
  final int scalePermilleY;
  final int offsetXPx;
  final int offsetYPx;
  final int rotationMilliDeg;
  final List<CaptionMotionUnitFrame> units;
  final CaptionMotionTiming timing;

  /// `enter` / `hold` / `exit` / `before` / `after`.
  final String window;

  Map<String, Object?> toJson() => {
        'opacityPermille': opacityPermille,
        'scalePermilleX': scalePermilleX,
        'scalePermilleY': scalePermilleY,
        'offsetXPx': offsetXPx,
        'offsetYPx': offsetYPx,
        'rotationMilliDeg': rotationMilliDeg,
        'units': [for (final u in units) u.toJson()],
        'window': window,
        'timing': {
          'enterMs': timing.enterMs,
          'exitMs': timing.exitMs,
          'holdMs': timing.holdMs,
          'scaled': timing.scaled,
        },
      };
}

/// Deterministic integer sampler (§3.4).
final class CaptionMotionSampler {
  const CaptionMotionSampler();

  CaptionMotionFrame sample({
    required CaptionMotionSpec spec,
    required WordTimedCaption caption,
    required int localTimeUs,
    required int captionDurationUs,
    required CaptionCanvas canvas,
  }) {
    if (captionDurationUs < 0) _invalid('captionDurationUs');
    final dMs = captionDurationUs ~/ 1000;
    final timing = resolveCaptionMotionTiming(spec, dMs);
    final tMs = localTimeUs <= 0 ? 0 : localTimeUs ~/ 1000;
    final ein = timing.enterMs;
    final eout = timing.exitMs;
    final holdStart = ein;
    final exitStart = dMs - eout;

    var opacity = 1000;
    var scaleX = 1000;
    var scaleY = 1000;
    var ox = 0;
    var oy = 0;
    var rot = 0;
    var window = 'hold';

    if (tMs < 0 || (dMs > 0 && tMs > dMs) || (dMs == 0 && tMs > 0)) {
      window = tMs < 0 ? 'before' : 'after';
      opacity = 0;
    } else if (ein > 0 && tMs < ein) {
      window = 'enter';
      final p = _progressPermille(tMs, ein);
      final e = _applyEasing(p, spec.enter.preset == 'bounceIn' ? 'bounce' : spec.enter.easing);
      _applyEnter(
        spec.enter.preset,
        e,
        canvas,
        spec.enter.direction,
        (o, sx, sy, x, y) {
          opacity = o;
          scaleX = sx;
          scaleY = sy;
          ox = x;
          oy = y;
        },
      );
    } else if (eout > 0 && tMs > exitStart) {
      // Exit window (D - Eout, D] — at exactly exitStart still hold.
      window = 'exit';
      final elapsed = tMs - exitStart;
      final p = _progressPermille(elapsed, eout);
      final e = _applyEasing(p, spec.exit.easing);
      _applyExit(
        spec.exit.preset,
        e,
        canvas,
        spec.exit.direction,
        (o, sx, sy, x, y) {
          opacity = o;
          scaleX = sx;
          scaleY = sy;
          ox = x;
          oy = y;
        },
      );
    } else {
      window = 'hold';
      if (spec.loop.preset != 'none' && timing.holdMs > 0 && spec.loop.cycleMs > 0) {
        final phase = (tMs - holdStart) % spec.loop.cycleMs;
        _applyLoop(
          spec.loop,
          phase,
          (o, sx, sy, r) {
            opacity = o;
            scaleX = sx;
            scaleY = sy;
            rot = r;
          },
        );
      }
    }

    final units = _buildUnits(
      spec: spec,
      caption: caption,
      localTimeMs: tMs,
      timing: timing,
      loopPhaseMs: (window == 'hold' &&
              spec.loop.preset != 'none' &&
              timing.holdMs > 0 &&
              spec.loop.cycleMs > 0)
          ? (tMs - holdStart) % spec.loop.cycleMs
          : 0,
      enterProgress: (window == 'enter' && ein > 0)
          ? _applyEasing(
              _progressPermille(tMs, ein),
              spec.enter.preset == 'bounceIn' ? 'bounce' : spec.enter.easing,
            )
          : (window == 'before'
              ? 0
              : (window == 'enter' ? 0 : 1000)),
      wholeOpacity: opacity,
      wholeScale: scaleX,
    );

    return CaptionMotionFrame(
      opacityPermille: opacity,
      scalePermilleX: scaleX,
      scalePermilleY: scaleY,
      offsetXPx: ox,
      offsetYPx: oy,
      rotationMilliDeg: rot,
      units: units,
      timing: timing,
      window: window,
    );
  }

  static int _progressPermille(int elapsed, int duration) {
    if (duration <= 0) return 1000;
    if (elapsed <= 0) return 0;
    if (elapsed >= duration) return 1000;
    return elapsed * 1000 ~/ duration;
  }

  /// Integer easing. Input/output in 0..1000.
  static int _applyEasing(int p, String easing) {
    final x = p.clamp(0, 1000);
    switch (easing) {
      case 'linear':
        return x;
      case 'easeIn':
        return x * x ~/ 1000;
      case 'easeOut':
        final inv = 1000 - x;
        return 1000 - (inv * inv ~/ 1000);
      case 'easeInOut':
        if (x < 500) {
          return (2 * x * x) ~/ 1000;
        }
        final y = 1000 - x;
        return 1000 - ((2 * y * y) ~/ 1000);
      case 'bounce':
        // Piecewise overshoot progress for bounceIn scale curve driver.
        return x;
      default:
        return x;
    }
  }

  static void _applyEnter(
    String preset,
    int e,
    CaptionCanvas canvas,
    String? direction,
    void Function(int o, int sx, int sy, int x, int y) out,
  ) {
    switch (preset) {
      case 'none':
        out(1000, 1000, 1000, 0, 0);
      case 'fadeIn':
        out(e, 1000, 1000, 0, 0);
      case 'slideIn':
        final dist = canvas.captionHeightPx;
        final remain = 1000 - e;
        final (dx, dy) = _slideDelta(direction!, dist, remain, enter: true);
        out(e, 1000, 1000, dx, dy);
      case 'scaleIn':
        // scale 600 → 1000
        final s = 600 + (400 * e ~/ 1000);
        out(e, s, s, 0, 0);
      case 'bounceIn':
        // scale 300 → 1100 → 1000 over e in 0..1000
        final s = _bounceScale(e);
        out(e, s, s, 0, 0);
      case 'typewriter':
        // Whole-caption opacity stays 1000; units gate visibility.
        out(1000, 1000, 1000, 0, 0);
      default:
        out(1000, 1000, 1000, 0, 0);
    }
  }

  static void _applyExit(
    String preset,
    int e,
    CaptionCanvas canvas,
    String? direction,
    void Function(int o, int sx, int sy, int x, int y) out,
  ) {
    switch (preset) {
      case 'none':
        out(1000, 1000, 1000, 0, 0);
      case 'fadeOut':
        out(1000 - e, 1000, 1000, 0, 0);
      case 'slideOut':
        final dist = canvas.captionHeightPx;
        final (dx, dy) = _slideDelta(direction!, dist, e, enter: false);
        out(1000 - e, 1000, 1000, dx, dy);
      default:
        out(1000, 1000, 1000, 0, 0);
    }
  }

  /// Slide offset. [amount] is 0..1000 progress away from rest.
  static (int, int) _slideDelta(
    String direction,
    int dist,
    int amount, {
    required bool enter,
  }) {
    final mag = dist * amount ~/ 1000;
    switch (direction) {
      case 'left':
        // Enter from left → positive offset that shrinks; exit to left → negative.
        return enter ? (-mag, 0) : (-mag, 0);
      case 'right':
        return enter ? (mag, 0) : (mag, 0);
      case 'up':
        return enter ? (0, -mag) : (0, -mag);
      case 'down':
        return enter ? (0, mag) : (0, mag);
      default:
        return (0, 0);
    }
  }

  static int _bounceScale(int e) {
    // 0..700: 300 → 1100; 700..1000: 1100 → 1000
    if (e <= 700) {
      return 300 + (800 * e ~/ 700);
    }
    final t = e - 700;
    return 1100 - (100 * t ~/ 300);
  }

  static void _applyLoop(
    CaptionMotionLoop loop,
    int phaseMs,
    void Function(int o, int sx, int sy, int rot) out,
  ) {
    final cycle = loop.cycleMs;
    final amp = loop.amplitudePermille;
    // Integer sine: sinPermille in -1000..1000 from phase.
    final sinP = _sinPermille(phaseMs, cycle);
    switch (loop.preset) {
      case 'sway':
        // Peak milli-deg = amp * 100.
        final peak = amp * 100;
        out(1000, 1000, 1000, peak * sinP ~/ 1000);
      case 'blink':
        // Triangle/square-ish: half cycle high, half low.
        final low = amp == 0 ? 300 : amp;
        final half = cycle ~/ 2;
        final o = phaseMs < half ? 1000 : low;
        out(o, 1000, 1000, 0);
      case 'breathe':
        // scale 1000 ↔ 1000+amp; use abs(sin)-like 0..1 wave.
        final wave = (sinP < 0 ? -sinP : sinP); // 0..1000
        final s = 1000 + (amp * wave ~/ 1000);
        out(1000, s, s, 0);
      case 'perCharPulse':
        // Whole scale rests; units pulse.
        out(1000, 1000, 1000, 0);
      default:
        out(1000, 1000, 1000, 0);
    }
  }

  /// Deterministic sine via 5-piece polynomial on a triangle wave.
  /// Returns -1000..1000.
  static int _sinPermille(int phaseMs, int cycleMs) {
    if (cycleMs <= 0) return 0;
    final p = ((phaseMs % cycleMs) + cycleMs) % cycleMs;
    // Map to 0..3600 (tenth-degrees), then to -1000..1000 approx of sin.
    final deg10 = p * 3600 ~/ cycleMs; // 0..3599
    // Fold to 0..900 (first quadrant magnitude), then sign.
    int sign = 1;
    int d = deg10;
    if (d >= 1800) {
      sign = -1;
      d -= 1800;
    }
    if (d > 900) {
      d = 1800 - d;
    }
    // sin approx: for u=d/900 in 0..1, sin(pi/2*u) ≈ u*(1.0 - 0.1*u*(1-u)*4-ish)
    // Use: 1000 * sin ≈ (d * (1800 - d)) ~/ 810 with correction → classic Bhaskara:
    // sin(x°) ≈ 4x(180-x)/(40500 - x(180-x)) for 0..180, here d is 0..90 in deg*10.
    // d is 0..900 representing 0..90°. Bhaskara uses degrees 0..180.
    final x2 = d ~/ 10; // 0..90
    final num_ = 4 * x2 * (180 - x2);
    final den = 40500 - x2 * (180 - x2);
    if (den == 0) return 0;
    final mag = (num_ * 1000) ~/ den; // 0..1000
    return sign * mag;
  }

  static List<CaptionMotionUnitFrame> _buildUnits({
    required CaptionMotionSpec spec,
    required WordTimedCaption caption,
    required int localTimeMs,
    required CaptionMotionTiming timing,
    required int loopPhaseMs,
    required int enterProgress,
    required int wholeOpacity,
    required int wholeScale,
  }) {
    final units = <CaptionMotionUnitFrame>[];
    final words = caption.words;
    final useWords = words.isNotEmpty;
    final n = useWords ? words.length : caption.text.runes.length;
    if (n == 0) return const [];

    for (var i = 0; i < n; i++) {
      var visible = true;
      var opacity = wholeOpacity;
      var scale = wholeScale;
      var role = 'normal';

      if (spec.enter.preset == 'typewriter' && timing.enterMs > 0) {
        // Glyph/word k appears at Ein * k / N.
        final appearAt = timing.enterMs * i ~/ n;
        if (localTimeMs < appearAt) {
          visible = false;
          opacity = 0;
        }
      }

      if (useWords) {
        final w = words[i];
        // Word times on WordTimedCaption are absolute ms; sample uses caption-local.
        final absPlayhead = caption.startMs + localTimeMs;
        final mode = spec.wordHighlight.mode;
        if (mode == 'karaoke' || mode == 'bounce') {
          if (absPlayhead < w.startMs) {
            role = 'unread';
          } else if (w.contains(absPlayhead)) {
            role = 'highlight';
            if (mode == 'bounce') {
              scale = 1200;
            }
          } else {
            role = 'read';
          }
        }
      }

      if (spec.loop.preset == 'perCharPulse' &&
          timing.holdMs > 0 &&
          spec.loop.cycleMs > 0) {
        // Phase offset per unit.
        final cycle = spec.loop.cycleMs;
        final phase = (loopPhaseMs + (cycle * i ~/ n)) % cycle;
        final sinP = _sinPermille(phase, cycle);
        final wave = sinP < 0 ? -sinP : sinP;
        scale = 1000 + (spec.loop.amplitudePermille * wave ~/ 1000);
      }

      // Gate by enter progress for non-typewriter: units inherit whole visibility.
      if (enterProgress == 0 &&
          spec.enter.preset != 'none' &&
          spec.enter.preset != 'typewriter' &&
          localTimeMs < timing.enterMs) {
        // still visible with whole opacity from enter
      }

      units.add(
        CaptionMotionUnitFrame(
          visible: visible,
          opacityPermille: opacity,
          scalePermille: scale,
          colorRole: role,
        ),
      );
    }
    return List.unmodifiable(units);
  }
}
