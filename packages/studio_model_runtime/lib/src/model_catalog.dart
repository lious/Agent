/// Lookup, parse, and merge helpers around [ModelManifest].
/// Web-safe: this library does not import the dart IO library.
library;

import 'enums.dart';
import 'model_manifest.dart';
import 'model_variant.dart';
import 'official_catalog.dart';
import 'validation.dart';

/// Result of parsing or merging an external manifest JSON document.
final class ModelCatalogParseResult {
  const ModelCatalogParseResult({
    required this.issues,
    this.manifest,
  });

  final ModelManifest? manifest;
  final List<ManifestValidationIssue> issues;

  bool get isValid => manifest != null && issues.isEmpty;
}

/// In-memory catalog of official and/or merged variant metadata.
final class ModelCatalog {
  ModelCatalog(this.manifest) {
    manifest.validateOrThrow();
  }

  /// Built-in official metadata catalog (no weight bytes).
  factory ModelCatalog.official() => ModelCatalog(officialModelManifest);

  final ModelManifest manifest;

  List<ModelVariantSpec> get variants => manifest.variants;

  ModelVariantSpec? byId(String id) => manifest.byId(id);

  List<ModelVariantSpec> byTask(ModelTaskKind taskKind) => [
        for (final variant in variants)
          if (variant.taskKind == taskKind) variant,
      ];

  List<ModelVariantSpec> forPlatform(
    StudioPlatform platform, {
    ModelTaskKind? taskKind,
  }) =>
      [
        for (final variant in variants)
          if (variant.supportsPlatform(platform) &&
              (taskKind == null || variant.taskKind == taskKind))
            variant,
      ];

  /// Parse an external JSON manifest and return structured issues
  /// when the document is semantically invalid.
  static ModelCatalogParseResult parseExternal(String source) {
    final manifest = ModelManifest.parse(source);
    final issues = manifest.validate();
    return ModelCatalogParseResult(
      manifest: manifest,
      issues: issues,
    );
  }

  /// Merge a valid external manifest into this catalog.
  ///
  /// New ids are added. Identical records (same id and same fields)
  /// are accepted as no-ops. Conflicting ids are rejected. Invalid
  /// external documents are rejected in full and this catalog is
  /// left unchanged.
  ModelCatalogParseResult mergeFromJson(String source) {
    final parsed = parseExternal(source);
    if (!parsed.isValid) {
      return parsed;
    }
    final incoming = parsed.manifest!;
    if (incoming.schemaVersion != manifest.schemaVersion) {
      return ModelCatalogParseResult(
        issues: [
          ManifestValidationIssue(
            code: 'SCHEMA_VERSION_MISMATCH',
            path: '/schemaVersion',
            messageZh:
                '外部清单 schemaVersion ${incoming.schemaVersion} 与目录 '
                '${manifest.schemaVersion} 不一致。',
            messageEn:
                'External schemaVersion ${incoming.schemaVersion} does not '
                'match catalog ${manifest.schemaVersion}.',
          ),
        ],
      );
    }
    final merged = [...variants];
    final issues = <ManifestValidationIssue>[];
    for (var i = 0; i < incoming.variants.length; i++) {
      final variant = incoming.variants[i];
      final existing = byId(variant.id);
      if (existing == null) {
        merged.add(variant);
        continue;
      }
      if (existing != variant) {
        issues.add(
          ManifestValidationIssue(
            code: 'CONFLICTING_MODEL_ID',
            path: '/variants/$i/id',
            messageZh:
                '模型 ID「${variant.id}」与目录中的现有记录冲突，拒绝覆盖。',
            messageEn:
                'Model id "${variant.id}" conflicts with an existing catalog '
                'record and will not be overwritten.',
          ),
        );
      }
    }
    if (issues.isNotEmpty) {
      return ModelCatalogParseResult(issues: issues);
    }
    final next = ModelManifest(
      variants: merged,
      schemaVersion: manifest.schemaVersion,
      generatedAt: manifest.generatedAt,
      notes: manifest.notes,
      includesWeights: false,
    );
    next.validateOrThrow();
    return ModelCatalogParseResult(manifest: next, issues: const []);
  }
}
