import '../color_match/color_match_validate.dart';

export '../color_match/color_match_validate.dart';

/// Finite number strictly greater than zero.
double requirePositiveFinite(
  Object? value,
  String path, {
  required String code,
}) {
  final parsed = requireFinite(value, path, code: code);
  if (parsed <= 0.0) {
    throwInvalid(code, path);
  }
  return parsed;
}

void requirePositive(double value, String path, {required String code}) {
  requireFiniteNumber(value, path, code: code);
  if (value <= 0.0) {
    throwInvalid(code, path);
  }
}

void requireRange(
  double value,
  String path, {
  required String code,
  required double min,
  required double max,
}) {
  requireFiniteNumber(value, path, code: code);
  if (value < min || value > max) {
    throwInvalid(code, path);
  }
}

bool requireBool(Object? value, String path, {required String code}) {
  if (value is! bool) {
    throwInvalid(code, path);
  }
  return value;
}

List<dynamic> requireList(Object? value, String path, {required String code}) {
  if (value is! List) {
    throwInvalid(code, path);
  }
  return value;
}

double clampUnit(double value) => value.clamp(0.0, 1.0);

bool isLegalUnitRgb(double r, double g, double b) =>
    r >= 0.0 && r <= 1.0 && g >= 0.0 && g <= 1.0 && b >= 0.0 && b <= 1.0;
