import 'package:studio_contracts/studio_contracts.dart';

import 'brand_kit.dart';
import 'prefab_codes.dart';
import 'prefab_registry.dart';

const titleCardSchema = 'studio.titleCard.v1';

enum TitleCardParameterType {
  text,
  colorSlot,
  fontPolicy,
  duration,
  animation,
  alignment,
}

enum TitleCardAnimationMode { fade, slideUp, typeOn, hold }

enum TitleCardAlignment {
  left,
  center,
  right,
  safeLowerThird,
  safeCenter,
  safeEndSlate,
}

/// One editable slot on a MOGRT-style (JSON) title card. Not an Adobe parameter.
final class TitleCardParameter {
  TitleCardParameter({
    required this.id,
    required this.type,
    this.label = '',
    this.paletteRole,
    this.defaultValue,
    this.required = false,
  }) {
    if (id.trim().isEmpty) {
      throw const StudioException(titleCardTemplateInvalid, 'parameter.id');
    }
    if (type == TitleCardParameterType.colorSlot &&
        paletteRole != 'primary' &&
        paletteRole != 'secondary' &&
        paletteRole != 'accent') {
      throw const StudioException(
        titleCardTemplateInvalid,
        'parameter.paletteRole',
      );
    }
  }

  final String id, label;
  final TitleCardParameterType type;
  final String? paletteRole;
  final Object? defaultValue;
  final bool required;

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'label': label,
    'paletteRole': paletteRole,
    'defaultValue': defaultValue,
    'required': required,
  };

  factory TitleCardParameter.fromJson(Map<String, Object?> json) =>
      TitleCardParameter(
        id: json['id'] as String,
        type: TitleCardParameterType.values.byName(json['type'] as String),
        label: json['label'] as String? ?? '',
        paletteRole: json['paletteRole'] as String?,
        defaultValue: json['defaultValue'],
        required: json['required'] == true,
      );
}

/// Parameterized title-card template in MOGRT-style JSON.
///
/// [adobeMogrtBinaryCompatible] is an honest field and is always false:
/// this is a Studio JSON contract, not Adobe .mogrt binary compatibility.
final class TitleCardTemplate {
  TitleCardTemplate({
    required this.id,
    required this.name,
    required List<TitleCardParameter> parameters,
    required this.defaultDurationSeconds,
    required this.inAnimation,
    required this.outAnimation,
    required this.alignment,
    required this.rights,
    this.adobeMogrtBinaryCompatible = false,
    this.schema = titleCardSchema,
  }) : parameters = List.unmodifiable(parameters) {
    if (id.trim().isEmpty || name.trim().isEmpty) {
      throw const StudioException(titleCardTemplateInvalid, 'identity');
    }
    if (schema != titleCardSchema) {
      throw const StudioException(titleCardTemplateInvalid, 'schema');
    }
    if (adobeMogrtBinaryCompatible) {
      throw const StudioException(
        titleCardTemplateInvalid,
        'adobeMogrtBinaryCompatible',
      );
    }
    if (!defaultDurationSeconds.isFinite || defaultDurationSeconds <= 0) {
      throw const StudioException(
        titleCardTemplateInvalid,
        'defaultDurationSeconds',
      );
    }
    final ids = {for (final p in parameters) p.id};
    if (ids.length != parameters.length) {
      throw const StudioException(
        titleCardTemplateInvalid,
        'parameters.duplicate',
      );
    }
  }

  final String id, name, schema;
  final List<TitleCardParameter> parameters;
  final double defaultDurationSeconds;
  final TitleCardAnimationMode inAnimation, outAnimation;
  final TitleCardAlignment alignment;
  final BrandKitRights rights;
  final bool adobeMogrtBinaryCompatible;

  TitleCardParameter parameter(String id) {
    return parameters.firstWhere(
      (p) => p.id == id,
      orElse: () => throw StudioException(titleCardTemplateInvalid, id),
    );
  }

  Map<String, Object?> toJson() => {
    'version': 1,
    'schema': schema,
    'id': id,
    'name': name,
    'adobeMogrtBinaryCompatible': adobeMogrtBinaryCompatible,
    'parameters': [for (final p in parameters) p.toJson()],
    'defaultDurationSeconds': defaultDurationSeconds,
    'inAnimation': inAnimation.name,
    'outAnimation': outAnimation.name,
    'alignment': alignment.name,
    'rights': rights.toJson(),
  };

  factory TitleCardTemplate.fromJson(Map<String, Object?> json) {
    if (json['version'] != 1) {
      throw const StudioException(titleCardTemplateInvalid, 'version');
    }
    final rights = json['rights'];
    final parameters = json['parameters'];
    if (rights is! Map || parameters is! List) {
      throw const StudioException(titleCardTemplateInvalid, 'shape');
    }
    return TitleCardTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      schema: json['schema'] as String? ?? titleCardSchema,
      adobeMogrtBinaryCompatible: json['adobeMogrtBinaryCompatible'] == true,
      parameters: [
        for (final item in parameters)
          if (item is Map)
            TitleCardParameter.fromJson(Map<String, Object?>.from(item))
          else
            throw const StudioException(titleCardTemplateInvalid, 'parameter'),
      ],
      defaultDurationSeconds: (json['defaultDurationSeconds'] as num)
          .toDouble(),
      inAnimation: TitleCardAnimationMode.values.byName(
        json['inAnimation'] as String,
      ),
      outAnimation: TitleCardAnimationMode.values.byName(
        json['outAnimation'] as String,
      ),
      alignment: TitleCardAlignment.values.byName(json['alignment'] as String),
      rights: BrandKitRights.fromJson(Map<String, Object?>.from(rights)),
    );
  }
}

final _originalRights = BrandKitRights(
  license: prefabLicenseId,
  commercialRights: true,
  thirdPartyCapture: false,
  origin: 'original-procedural',
  notes: 'Original Studio title-card template. Not an Adobe MOGRT binary.',
);

List<TitleCardParameter> _sharedParameters({
  required String title,
  required String subtitle,
  required String colorRole,
  required TitleCardAnimationMode inAnimation,
  required TitleCardAnimationMode outAnimation,
  required TitleCardAlignment alignment,
  required double duration,
}) => [
  TitleCardParameter(
    id: 'title',
    type: TitleCardParameterType.text,
    label: 'Title',
    defaultValue: title,
    required: true,
  ),
  TitleCardParameter(
    id: 'subtitle',
    type: TitleCardParameterType.text,
    label: 'Subtitle',
    defaultValue: subtitle,
  ),
  TitleCardParameter(
    id: 'fill',
    type: TitleCardParameterType.colorSlot,
    label: 'Fill',
    paletteRole: colorRole,
  ),
  TitleCardParameter(
    id: 'font',
    type: TitleCardParameterType.fontPolicy,
    label: 'Font policy',
    required: true,
  ),
  TitleCardParameter(
    id: 'duration',
    type: TitleCardParameterType.duration,
    label: 'Duration (s)',
    defaultValue: duration,
  ),
  TitleCardParameter(
    id: 'inAnimation',
    type: TitleCardParameterType.animation,
    label: 'In animation',
    defaultValue: inAnimation.name,
  ),
  TitleCardParameter(
    id: 'outAnimation',
    type: TitleCardParameterType.animation,
    label: 'Out animation',
    defaultValue: outAnimation.name,
  ),
  TitleCardParameter(
    id: 'alignment',
    type: TitleCardParameterType.alignment,
    label: 'Safe-zone alignment',
    defaultValue: alignment.name,
  ),
];

/// Original built-in title cards. Not derived from any commercial template pack.
final class BuiltInTitleCardTemplates {
  static final lowerThird = TitleCardTemplate(
    id: 'title.lower-third',
    name: 'Lower Third',
    defaultDurationSeconds: 4,
    inAnimation: TitleCardAnimationMode.slideUp,
    outAnimation: TitleCardAnimationMode.fade,
    alignment: TitleCardAlignment.safeLowerThird,
    rights: _originalRights,
    parameters: _sharedParameters(
      title: 'Name',
      subtitle: 'Role',
      colorRole: 'accent',
      inAnimation: TitleCardAnimationMode.slideUp,
      outAnimation: TitleCardAnimationMode.fade,
      alignment: TitleCardAlignment.safeLowerThird,
      duration: 4,
    ),
  );

  static final centerCard = TitleCardTemplate(
    id: 'title.center-card',
    name: 'Center Title Card',
    defaultDurationSeconds: 3,
    inAnimation: TitleCardAnimationMode.fade,
    outAnimation: TitleCardAnimationMode.fade,
    alignment: TitleCardAlignment.safeCenter,
    rights: _originalRights,
    parameters: _sharedParameters(
      title: 'Title',
      subtitle: 'Episode',
      colorRole: 'primary',
      inAnimation: TitleCardAnimationMode.fade,
      outAnimation: TitleCardAnimationMode.fade,
      alignment: TitleCardAlignment.safeCenter,
      duration: 3,
    ),
  );

  static final endSlate = TitleCardTemplate(
    id: 'title.end-slate',
    name: 'End Slate',
    defaultDurationSeconds: 5,
    inAnimation: TitleCardAnimationMode.typeOn,
    outAnimation: TitleCardAnimationMode.hold,
    alignment: TitleCardAlignment.safeEndSlate,
    rights: _originalRights,
    parameters: _sharedParameters(
      title: 'Thanks for watching',
      subtitle: 'Next time',
      colorRole: 'secondary',
      inAnimation: TitleCardAnimationMode.typeOn,
      outAnimation: TitleCardAnimationMode.hold,
      alignment: TitleCardAlignment.safeEndSlate,
      duration: 5,
    ),
  );

  static final List<TitleCardTemplate> all = List.unmodifiable([
    lowerThird,
    centerCard,
    endSlate,
  ]);
}
