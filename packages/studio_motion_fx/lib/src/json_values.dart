// Strict, finite numeric parsing shared by the versioned contracts.
double number(Object? value) {
  if (value is! num || !value.isFinite) {
    throw const FormatException('Expected finite number');
  }
  return value.toDouble();
}

void finite(double value, String name) {
  if (!value.isFinite) throw ArgumentError.value(value, name, 'must be finite');
}

Map<String, dynamic> object(Object? value) =>
    Map<String, dynamic>.from(value as Map);

void version(Map<String, dynamic> json) {
  if (json['version'] != 1) throw const FormatException('Unsupported version');
}
