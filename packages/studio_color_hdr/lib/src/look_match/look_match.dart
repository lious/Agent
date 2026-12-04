/// Deterministic shot-level grade-recipe transfer and look-match
/// planner (hero-shot recipe migration, skin-tone protection,
/// single-step clamps, canonical JSON and a Markdown comparison
/// table). Complementary to Increment 17.02 batch exposure / white
/// balance sync: this module transfers the full grade recipe
/// (contrast, saturation, highlights / shadows, lift-gamma-gain and
/// an optional LUT reference). Web-safe: no `dart:io`.
library;

export 'grade_recipe.dart';
export 'look_match_codes.dart';
export 'look_match_plan.dart';
export 'look_match_planner.dart';
export 'look_match_stats.dart';
