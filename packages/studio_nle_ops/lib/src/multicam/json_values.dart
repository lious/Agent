// Strict, finite numeric parsing shared by the multicam contracts.
double number(Object? value) {
  if (value is! num || !value.isFinite) {
    throw const FormatException('Expected finite number');
  }
  return value.toDouble();
}

int integer(Object? value) => number(value).round();

int? optionalInt(Object? value) {
  if (value == null) return null;
  return integer(value);
}

double? optionalDouble(Object? value) {
  if (value == null) return null;
  return number(value);
}

void finite(double value, String name) {
  if (!value.isFinite) throw ArgumentError.value(value, name, 'must be finite');
}

Map<String, dynamic> object(Object? value) =>
    Map<String, dynamic>.from(value as Map);

bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

String requiredString(Object? value) {
  if (value is! String) {
    throw const FormatException('Expected string');
  }
  return value;
}

String? optionalString(Object? value) => value as String?;
