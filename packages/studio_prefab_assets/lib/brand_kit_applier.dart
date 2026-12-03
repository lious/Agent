import 'brand_kit.dart';
import 'prefab_codes.dart';
import 'title_card_template.dart';

import 'package:studio_contracts/studio_contracts.dart';

/// Lightweight project configuration that Brand Kit can be applied to.
///
/// This is not the full NLE [ProjectDocument]; it is a web-safe snapshot of
/// the brand-applicable fields plus opaque project-level authorization data
/// that the applier must not wash.
final class BrandProjectSnapshot {
  BrandProjectSnapshot({
    required this.projectId,
    Map<String, Object?> licenseFields = const {},
    Map<String, Object?> brand = const {},
    List<Map<String, Object?>> titleCards = const [],
    Map<String, Object?> extra = const {},
  }) : licenseFields = Map.unmodifiable(
         Map<String, Object?>.from(licenseFields),
       ),
       brand = Map.unmodifiable(Map<String, Object?>.from(brand)),
       titleCards = List.unmodifiable([
         for (final card in titleCards) Map<String, Object?>.unmodifiable(card),
       ]),
       extra = Map.unmodifiable(Map<String, Object?>.from(extra)) {
    if (projectId.trim().isEmpty) {
      throw const StudioException(brandKitInvalid, 'projectId');
    }
  }

  final String projectId;
  final Map<String, Object?> licenseFields;
  final Map<String, Object?> brand;
  final List<Map<String, Object?>> titleCards;
  final Map<String, Object?> extra;

  Map<String, Object?> toJson() => {
    'version': 1,
    'projectId': projectId,
    'licenseFields': Map<String, Object?>.from(licenseFields),
    'brand': Map<String, Object?>.from(brand),
    'titleCards': [
      for (final card in titleCards) Map<String, Object?>.from(card),
    ],
    'extra': Map<String, Object?>.from(extra),
  };

  factory BrandProjectSnapshot.fromJson(Map<String, Object?> json) {
    if (json['version'] != 1) {
      throw const StudioException(brandKitInvalid, 'snapshot.version');
    }
    return BrandProjectSnapshot(
      projectId: json['projectId'] as String,
      licenseFields: _map(json['licenseFields'], 'licenseFields'),
      brand: _map(json['brand'], 'brand'),
      titleCards: [
        for (final item in json['titleCards'] as List? ?? const [])
          if (item is Map)
            Map<String, Object?>.from(item)
          else
            throw const StudioException(brandKitInvalid, 'titleCards'),
      ],
      extra: _map(json['extra'], 'extra'),
    );
  }

  BrandProjectSnapshot copyWith({
    Map<String, Object?>? licenseFields,
    Map<String, Object?>? brand,
    List<Map<String, Object?>>? titleCards,
    Map<String, Object?>? extra,
  }) => BrandProjectSnapshot(
    projectId: projectId,
    licenseFields: licenseFields ?? this.licenseFields,
    brand: brand ?? this.brand,
    titleCards: titleCards ?? this.titleCards,
    extra: extra ?? this.extra,
  );
}

final class ProjectDiffEntry {
  const ProjectDiffEntry({
    required this.path,
    required this.oldValue,
    required this.newValue,
  });
  final String path;
  final Object? oldValue, newValue;
  Map<String, Object?> toJson() => {
    'path': path,
    'oldValue': oldValue,
    'newValue': newValue,
  };
}

final class ProjectDiff {
  ProjectDiff({
    required List<ProjectDiffEntry> changes,
    required this.licenseFieldsPreserved,
    required List<String> preservedLicensePaths,
  }) : changes = List.unmodifiable(changes),
       preservedLicensePaths = List.unmodifiable(preservedLicensePaths);
  final List<ProjectDiffEntry> changes;
  final bool licenseFieldsPreserved;
  final List<String> preservedLicensePaths;
  Map<String, Object?> toJson() => {
    'changes': [for (final c in changes) c.toJson()],
    'licenseFieldsPreserved': licenseFieldsPreserved,
    'preservedLicensePaths': preservedLicensePaths,
  };
}

final class BrandKitApplyResult {
  const BrandKitApplyResult({required this.after, required this.diff});
  final BrandProjectSnapshot after;
  final ProjectDiff diff;
}

/// Pure, deterministic Brand Kit + title-card applier with structured diffs.
final class BrandKitApplier {
  const BrandKitApplier();

  /// Apply [kit] and [template] to [project]. Refuses a missing font policy.
  BrandKitApplyResult apply({
    required BrandKit kit,
    required TitleCardTemplate template,
    required BrandProjectSnapshot project,
    Map<String, Object?> parameterValues = const {},
  }) {
    kit.requireValid();
    if (template.adobeMogrtBinaryCompatible) {
      throw const StudioException(
        titleCardTemplateInvalid,
        'adobeMogrtBinaryCompatible',
      );
    }
    final bindings = _bind(template, kit, parameterValues);
    final nextBrand = <String, Object?>{
      'kitId': kit.id,
      'kitName': kit.name,
      'palette': kit.palette.toJson(),
      'fontPolicy': kit.fontPolicy!.toJson(),
      'watermark': kit.watermark.toJson(),
      'intro': kit.intro.toJson(),
      'outro': kit.outro.toJson(),
      'kitRights': kit.rights.toJson(),
    };
    final card = <String, Object?>{
      'templateId': template.id,
      'templateName': template.name,
      'schema': template.schema,
      'adobeMogrtBinaryCompatible': false,
      'bindings': bindings,
      'inAnimation': bindings['inAnimation'],
      'outAnimation': bindings['outAnimation'],
      'alignment': bindings['alignment'],
      'durationSeconds': bindings['duration'],
      'rights': template.rights.toJson(),
    };
    final after = BrandProjectSnapshot(
      projectId: project.projectId,
      licenseFields: Map<String, Object?>.from(project.licenseFields),
      brand: nextBrand,
      titleCards: [card],
      extra: Map<String, Object?>.from(project.extra),
    );
    final diff = _diff(project, after);
    if (!diff.licenseFieldsPreserved) {
      throw const StudioException(brandKitLicenseInvalid, 'licenseFields');
    }
    return BrandKitApplyResult(after: after, diff: diff);
  }

  /// Inverse of [apply] using the structured diff. Pure; no hidden side effects.
  BrandProjectSnapshot rollback(BrandProjectSnapshot after, ProjectDiff diff) {
    if (!diff.licenseFieldsPreserved) {
      throw const StudioException(brandKitLicenseInvalid, 'rollback');
    }
    var licenseFields = Map<String, Object?>.from(after.licenseFields);
    var brand = Map<String, Object?>.from(after.brand);
    var extra = Map<String, Object?>.from(after.extra);
    List<Map<String, Object?>> titleCards = [
      for (final card in after.titleCards) Map<String, Object?>.from(card),
    ];
    for (final change in diff.changes.reversed) {
      if (change.path == 'titleCards') {
        titleCards = _asCardList(change.oldValue);
        continue;
      }
      final parts = change.path.split('.');
      if (parts.first == 'brand') {
        _write(
          brand,
          parts.sublist(1),
          change.oldValue,
          removeIfRootMissing: true,
        );
      } else if (parts.first == 'extra') {
        _write(
          extra,
          parts.sublist(1),
          change.oldValue,
          removeIfRootMissing: true,
        );
      } else if (parts.first == 'licenseFields') {
        throw const StudioException(
          brandKitLicenseInvalid,
          'rollback.licenseFields',
        );
      }
    }
    return BrandProjectSnapshot(
      projectId: after.projectId,
      licenseFields: licenseFields,
      brand: brand,
      titleCards: titleCards,
      extra: extra,
    );
  }

  Map<String, Object?> _bind(
    TitleCardTemplate template,
    BrandKit kit,
    Map<String, Object?> values,
  ) {
    final bound = <String, Object?>{};
    for (final parameter in template.parameters) {
      final supplied = values[parameter.id];
      Object? value = supplied ?? parameter.defaultValue;
      switch (parameter.type) {
        case TitleCardParameterType.fontPolicy:
          value = kit.fontPolicy!.toJson();
        case TitleCardParameterType.colorSlot:
          final role = parameter.paletteRole!;
          final swatch = switch (role) {
            'primary' => kit.palette.primary,
            'secondary' => kit.palette.secondary,
            _ => kit.palette.accent,
          };
          value = swatch.toJson();
        case TitleCardParameterType.duration:
          value =
              (value as num?)?.toDouble() ?? template.defaultDurationSeconds;
        case TitleCardParameterType.animation:
          value ??= parameter.id == 'outAnimation'
              ? template.outAnimation.name
              : template.inAnimation.name;
        case TitleCardParameterType.alignment:
          value ??= template.alignment.name;
        case TitleCardParameterType.text:
          if (parameter.required &&
              (value is! String || value.trim().isEmpty)) {
            throw StudioException(titleCardTemplateInvalid, parameter.id);
          }
          value ??= '';
      }
      bound[parameter.id] = value;
    }
    return bound;
  }

  ProjectDiff _diff(BrandProjectSnapshot before, BrandProjectSnapshot after) {
    final changes = <ProjectDiffEntry>[];
    _mapDiff(changes, 'brand', before.brand, after.brand);
    if (!_deepEquals(before.titleCards, after.titleCards)) {
      changes.add(
        ProjectDiffEntry(
          path: 'titleCards',
          oldValue: [
            for (final card in before.titleCards)
              Map<String, Object?>.from(card),
          ],
          newValue: [
            for (final card in after.titleCards)
              Map<String, Object?>.from(card),
          ],
        ),
      );
    }
    _mapDiff(changes, 'extra', before.extra, after.extra);
    final preserved = _deepEquals(before.licenseFields, after.licenseFields);
    return ProjectDiff(
      changes: changes,
      licenseFieldsPreserved: preserved,
      preservedLicensePaths: [
        for (final key in before.licenseFields.keys) 'licenseFields.$key',
      ],
    );
  }

  void _mapDiff(
    List<ProjectDiffEntry> changes,
    String prefix,
    Map<String, Object?> before,
    Map<String, Object?> after,
  ) {
    final keys = {...before.keys, ...after.keys};
    for (final key in keys) {
      final path = '$prefix.$key';
      final a = before[key], b = after[key];
      if (_deepEquals(a, b)) continue;
      if (a is Map && b is Map) {
        _mapDiff(
          changes,
          path,
          Map<String, Object?>.from(a),
          Map<String, Object?>.from(b),
        );
      } else {
        changes.add(ProjectDiffEntry(path: path, oldValue: a, newValue: b));
      }
    }
  }
}

/// ASS / burn-in gate: a missing font policy is a deterministic refusal.
final class BrandCaptionBurnInGate {
  const BrandCaptionBurnInGate();
  void requireFontPolicy(BrandKit kit) => kit.requireValid();
}

bool _deepEquals(Object? a, Object? b) {
  if (identical(a, b) || a == b) return true;
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_deepEquals(a[key], b[key])) return false;
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_deepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return false;
}

void _write(
  Map<String, Object?> target,
  List<String> parts,
  Object? value, {
  required bool removeIfRootMissing,
}) {
  if (parts.isEmpty) return;
  if (parts.length == 1) {
    if (value == null &&
        removeIfRootMissing &&
        !target.containsKey(parts.single)) {
      target.remove(parts.single);
    } else if (value == null && !target.containsKey(parts.single)) {
      target.remove(parts.single);
    } else {
      if (value == null) {
        target.remove(parts.single);
      } else {
        target[parts.single] = value;
      }
    }
    return;
  }
  final child = target[parts.first];
  if (child is Map) {
    final next = Map<String, Object?>.from(child);
    _write(
      next,
      parts.sublist(1),
      value,
      removeIfRootMissing: removeIfRootMissing,
    );
    target[parts.first] = next;
  }
}

List<Map<String, Object?>> _asCardList(Object? value) {
  if (value == null) return const [];
  if (value is! List) {
    throw const StudioException(brandKitInvalid, 'titleCards');
  }
  return [
    for (final item in value)
      if (item is Map)
        Map<String, Object?>.from(item)
      else
        throw const StudioException(brandKitInvalid, 'titleCards'),
  ];
}

Map<String, Object?> _map(Object? value, String path) {
  if (value == null) return const {};
  if (value is Map) return Map<String, Object?>.from(value);
  throw StudioException(brandKitInvalid, path);
}
