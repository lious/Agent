import '../optical/optical_validate.dart';

export '../optical/optical_json.dart';
export '../optical/optical_validate.dart';

/// Finite number with `-0.0` folded to `0.0`.
double canonicalizeFinite(double value, String path, {required String code}) {
  requireFiniteNumber(value, path, code: code);
  return value == 0.0 ? 0.0 : value;
}

bool requireBool(Object? value, String path, {required String code}) {
  if (value is! bool) {
    throwInvalid(code, path);
  }
  return value;
}

List<String> requireStringList(
  Object? value,
  String path, {
  required String code,
}) {
  if (value is! List) {
    throwInvalid(code, path);
  }
  final items = <String>[];
  for (var i = 0; i < value.length; i++) {
    items.add(requireNonEmptyString(value[i], '$path[$i]', code: code));
  }
  return items;
}

String _requireString(Object? value, String path, {required String code}) {
  if (value is! String) {
    throwInvalid(code, path);
  }
  return value;
}

/// Required string; empty is allowed (used for bilingual messages).
String requireString(Object? value, String path, {required String code}) =>
    _requireString(value, path, code: code);

bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
