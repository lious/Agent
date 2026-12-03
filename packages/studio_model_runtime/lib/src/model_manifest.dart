/// Versioned model manifest with canonical JSON round-trip.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import 'canonical_json.dart';
import 'enums.dart';
import 'model_variant.dart';
import 'validation.dart';

/// Current catalog schema version written by this package.
const int modelManifestSchemaVersion = 1;

/// A versioned list of [ModelVariantSpec] records.
///
/// Official and external manifests are metadata only and never
/// include model weight bytes.
final class ModelManifest {
  ModelManifest({
    required List<ModelVariantSpec> variants,
    this.schemaVersion = modelManifestSchemaVersion,
    this.generatedAt = '',
    this.notes = '',
    this.includesWeights = false,
  }) : variants = _sortedVariants(variants);

  final int schemaVersion;
  final String generatedAt;
  final String notes;

  /// Always false for this package: weights are never bundled.
  final bool includesWeights;
  final List<ModelVariantSpec> variants;

  ModelVariantSpec? byId(String id) {
    for (final variant in variants) {
      if (variant.id == id) return variant;
    }
    return null;
  }

  List<ModelVariantSpec> byTask(ModelTaskKind taskKind) {
    return [
      for (final variant in variants)
        if (variant.taskKind == taskKind) variant,
    ];
  }

  /// Structured validation. An empty list means the manifest is accepted.
  List<ManifestValidationIssue> validate() {
    final issues = <ManifestValidationIssue>[];
    if (schemaVersion <= 0) {
      issues.add(
        const ManifestValidationIssue(
          code: 'INVALID_SCHEMA_VERSION',
          path: '/schemaVersion',
          messageZh: 'schemaVersion 必须为正整数。',
          messageEn: 'schemaVersion must be a positive integer.',
        ),
      );
    }
    if (includesWeights) {
      issues.add(
        const ManifestValidationIssue(
          code: 'WEIGHTS_FORBIDDEN',
          path: '/includesWeights',
          messageZh: '本清单契约禁止附带模型权重。',
          messageEn: 'This manifest contract forbids bundled model weights.',
        ),
      );
    }
    final seen = <String, int>{};
    for (var i = 0; i < variants.length; i++) {
      final variant = variants[i];
      issues.addAll(variant.validate(pathPrefix: '/variants/$i'));
      if (variant.id.trim().isEmpty) continue;
      final previous = seen[variant.id];
      if (previous != null) {
        issues.add(
          ManifestValidationIssue(
            code: 'DUPLICATE_MODEL_ID',
            path: '/variants/$i/id',
            messageZh:
                '模型 ID「${variant.id}」重复（先前出现在 /variants/$previous/id）。',
            messageEn:
                'Duplicate model id "${variant.id}" (earlier at /variants/$previous/id).',
          ),
        );
      } else {
        seen[variant.id] = i;
      }
    }
    return issues;
  }

  /// Throws [ManifestValidationException] when [validate] is not empty.
  void validateOrThrow() {
    final issues = validate();
    if (issues.isNotEmpty) {
      throw ManifestValidationException(issues);
    }
  }

  bool get isValid => validate().isEmpty;

  Map<String, Object?> toJson() => {
        'generatedAt': generatedAt,
        'includesWeights': includesWeights,
        'notes': notes,
        'schemaVersion': schemaVersion,
        'variants': [for (final variant in variants) variant.toJson()],
      };

  /// Deterministic pretty JSON with lexicographically sorted keys.
  String toCanonicalJson() => canonicalJson(toJson());

  factory ModelManifest.fromJson(Map<String, Object?> json) {
    final rawVariants = json['variants'];
    if (rawVariants is! List) {
      throw const FormatException('Field "variants" must be a list.');
    }
    final variants = <ModelVariantSpec>[];
    for (final item in rawVariants) {
      if (item is! Map) {
        throw const FormatException('Each variant must be a JSON object.');
      }
      variants.add(
        ModelVariantSpec.fromJson(Map<String, Object?>.from(item)),
      );
    }
    final schema = json['schemaVersion'];
    return ModelManifest(
      variants: variants,
      schemaVersion: schema is int
          ? schema
          : schema is num
          ? schema.toInt()
          : modelManifestSchemaVersion,
      generatedAt: json['generatedAt'] is String
          ? json['generatedAt'] as String
          : '',
      notes: json['notes'] is String ? json['notes'] as String : '',
      includesWeights: json['includesWeights'] == true,
    );
  }

  /// Parse a JSON document into a manifest without throwing on
  /// semantic validation failures. Structural JSON errors still throw
  /// [FormatException].
  factory ModelManifest.parse(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('Manifest JSON must be an object.');
    }
    return ModelManifest.fromJson(Map<String, Object?>.from(decoded));
  }

  /// Parse and reject an invalid manifest with a structured exception.
  factory ModelManifest.parseStrict(String source) {
    final manifest = ModelManifest.parse(source);
    manifest.validateOrThrow();
    return manifest;
  }

  @override
  bool operator ==(Object other) =>
      other is ModelManifest &&
      other.schemaVersion == schemaVersion &&
      other.generatedAt == generatedAt &&
      other.notes == notes &&
      other.includesWeights == includesWeights &&
      _variantEquals(other.variants, variants);

  @override
  int get hashCode => Object.hash(
        schemaVersion,
        generatedAt,
        notes,
        includesWeights,
        Object.hashAll(variants),
      );
}

List<ModelVariantSpec> _sortedVariants(List<ModelVariantSpec> raw) {
  final copy = [...raw]..sort((a, b) => a.id.compareTo(b.id));
  return List<ModelVariantSpec>.unmodifiable(copy);
}

bool _variantEquals(List<ModelVariantSpec> a, List<ModelVariantSpec> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
