import 'package:studio_contracts/studio_contracts.dart';

import '../matrix.dart';

Never throwInvalid(String code, String path) {
  throw StudioException(code, path);
}

double requireFinite(Object? value, String path, {required String code}) {
  if (value is! num) {
    throwInvalid(code, path);
  }
  final parsed = value.toDouble();
  if (!parsed.isFinite) {
    throwInvalid(code, path);
  }
  return parsed;
}

double requireFiniteUnit(Object? value, String path, {required String code}) {
  final parsed = requireFinite(value, path, code: code);
  if (parsed < 0.0 || parsed > 1.0) {
    throwInvalid(code, path);
  }
  return parsed;
}

double requireNonNegativeFinite(
  Object? value,
  String path, {
  required String code,
}) {
  final parsed = requireFinite(value, path, code: code);
  if (parsed < 0.0) {
    throwInvalid(code, path);
  }
  return parsed;
}

String requireNonEmptyString(Object? value, String path, {required String code}) {
  if (value is! String || value.isEmpty) {
    throwInvalid(code, path);
  }
  return value;
}

Map<String, dynamic> requireObject(
  Object? value,
  String path, {
  required String code,
}) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throwInvalid(code, path);
}

T requireEnum<T extends Enum>(
  Object? value,
  String path,
  List<T> values, {
  required String code,
}) {
  if (value is! String || value.isEmpty) {
    throwInvalid(code, path);
  }
  for (final item in values) {
    if (item.name == value) return item;
  }
  throwInvalid(code, path);
}

void requireFiniteNumber(double value, String path, {required String code}) {
  if (!value.isFinite) {
    throwInvalid(code, path);
  }
}

void requireUnitRange(double value, String path, {required String code}) {
  requireFiniteNumber(value, path, code: code);
  if (value < 0.0 || value > 1.0) {
    throwInvalid(code, path);
  }
}

void requireNonNegative(double value, String path, {required String code}) {
  requireFiniteNumber(value, path, code: code);
  if (value < 0.0) {
    throwInvalid(code, path);
  }
}

Map<String, double> rgbToJson(Rgb rgb) => {'r': rgb.r, 'g': rgb.g, 'b': rgb.b};

Rgb rgbFromJson(Object? value, String path, {required String code}) {
  final json = requireObject(value, path, code: code);
  return Rgb(
    requireFinite(json['r'], '$path.r', code: code),
    requireFinite(json['g'], '$path.g', code: code),
    requireFinite(json['b'], '$path.b', code: code),
  );
}

bool rgbEquals(Rgb a, Rgb b) => a.r == b.r && a.g == b.g && a.b == b.b;

int rgbHash(Rgb rgb) => Object.hash(rgb.r, rgb.g, rgb.b);

Rgb multiplyMatrix(List<List<double>> matrix, Rgb rgb) {
  return Rgb(
    matrix[0][0] * rgb.r + matrix[0][1] * rgb.g + matrix[0][2] * rgb.b,
    matrix[1][0] * rgb.r + matrix[1][1] * rgb.g + matrix[1][2] * rgb.b,
    matrix[2][0] * rgb.r + matrix[2][1] * rgb.g + matrix[2][2] * rgb.b,
  );
}
