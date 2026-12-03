/// Shared dB / linear helpers for the Phase 5E mixer graph.
/// Web-safe: no dart:io.
library;

import 'dart:math' as math;

const defaultLinearFloor = 1e-12;

double dbToLinear(double db) {
  if (!db.isFinite) return 0.0;
  final linear = math.pow(10, db / 20).toDouble();
  return linear.isFinite ? linear : 0.0;
}

double linearToDb(double linear, {double floor = defaultLinearFloor}) {
  final magnitude = linear.abs();
  final safe = magnitude < floor ? floor : magnitude;
  final db = 20 * math.log(safe) / math.ln10;
  return db.isFinite ? db : linearToDb(floor, floor: floor);
}

double clampDouble(double value, double min, double max) {
  if (value < min) return min;
  if (value > max) return max;
  return value;
}

double finiteOrZero(double value) => value.isFinite ? value : 0.0;

/// One-pole coefficient for a time constant in seconds.
double smoothingCoeff(double seconds, int sampleRate) {
  final samples = math.max(1.0, seconds * sampleRate);
  return math.exp(-1.0 / samples);
}
