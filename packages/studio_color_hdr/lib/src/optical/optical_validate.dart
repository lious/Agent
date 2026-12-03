import '../color_match/color_match_validate.dart';
import '../qualifier/qualifier_validate.dart';

export '../color_match/color_match_validate.dart';
export '../qualifier/qualifier_validate.dart';

/// Inclusive upper bound for a dart2js-safe 31-bit non-negative seed.
/// Eight hex digits (`0x7FFFFFFF`) stay within the 32-bit literal budget.
const int maxSafeSeed = 0x7FFFFFFF;

/// Fold a signed integer onto the unsigned 32-bit range without
/// constructing a 64-bit literal. The mask itself is eight hex digits.
int u32(int value) => value & 0xFFFFFFFF;

/// 32-bit wrapping multiply that never forms an intermediate larger
/// than 33 bits, so dart2js / JS IEEE-754 integers stay exact.
int mul32(int a, int b) {
  final au = u32(a);
  final bu = u32(b);
  final a0 = au & 0xFFFF;
  final a1 = (au >> 16) & 0xFFFF;
  final b0 = bu & 0xFFFF;
  final b1 = (bu >> 16) & 0xFFFF;
  final lo = a0 * b0;
  final mid = a0 * b1 + a1 * b0;
  return u32(lo + ((mid & 0xFFFF) << 16));
}

int requireIntInRange(
  Object? value,
  String path, {
  required String code,
  required int min,
  required int max,
}) {
  int parsed;
  if (value is int) {
    parsed = value;
  } else if (value is num && value.isFinite && value == value.roundToDouble()) {
    parsed = value.toInt();
  } else {
    throwInvalid(code, path);
  }
  if (parsed < min || parsed > max) {
    throwInvalid(code, path);
  }
  return parsed;
}

/// Deterministic 32-bit-safe seed in `0 ..= 0x7FFFFFFF`.
int requireSeed(Object? value, String path, {required String code}) {
  return requireIntInRange(value, path, code: code, min: 0, max: maxSafeSeed);
}

void requireSeedValue(int value, String path, {required String code}) {
  if (value < 0 || value > maxSafeSeed) {
    throwInvalid(code, path);
  }
}

String? optionalNonEmptyString(
  Object? value,
  String path, {
  required String code,
}) {
  if (value == null) return null;
  if (value is! String) {
    throwInvalid(code, path);
  }
  if (value.isEmpty) return null;
  return value;
}

double lerpDouble(double a, double b, double t) => a + (b - a) * t;

double smoothstepUnit(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * (3.0 - 2.0 * x);
}
