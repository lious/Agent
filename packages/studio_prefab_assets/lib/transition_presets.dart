import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'prefab_codes.dart';

/// Parameter pack for an already-admitted transition. This does not
/// invent a Transition.kind enum and does not open maskWipe / assetLuma
/// / assetAlpha.
final class TransitionPreset {
  const TransitionPreset({
    required this.id,
    required this.kind,
    required this.label,
    required this.beforeSeconds,
    required this.afterSeconds,
    this.effectType,
    this.pluginVersion,
    this.maskMode,
    this.softness,
    this.invert,
    this.subcategory = '',
    this.tags = const [],
    this.rhythm = '',
  });

  final String id, kind, label;
  final double beforeSeconds, afterSeconds;
  final String? effectType, pluginVersion, maskMode;
  final double? softness;
  final bool? invert;
  final String subcategory, rhythm;
  final List<String> tags;

  factory TransitionPreset.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final kind = json['kind'];
    final label = json['label'];
    final before = json['beforeSeconds'];
    final after = json['afterSeconds'];
    if (id is! String ||
        kind is! String ||
        label is! String ||
        before is! num ||
        after is! num ||
        before <= 0 ||
        after <= 0) {
      throw const StudioException(prefabManifestInvalid, 'transition');
    }
    if (refusedTransitionKinds.contains(kind) ||
        kind == 'maskWipe' ||
        json['maskMode'] == 'assetLuma' ||
        json['maskMode'] == 'assetAlpha') {
      throw StudioException(prefabUnsupportedTechnique, kind);
    }
    if (!admittedTransitionKinds.contains(kind)) {
      throw StudioException(prefabUnsupportedTechnique, kind);
    }
    if (kind == 'incomingLuma') {
      final softness = json['softness'];
      final invert = json['invert'];
      final mode = json['maskMode'];
      if (mode != lumaWipeMaskIncoming ||
          json['effectType'] != lumaWipeEffectType ||
          json['pluginVersion'] != lumaWipePluginVersion ||
          softness is! num ||
          !softness.toDouble().isFinite ||
          softness < lumaWipeSoftnessMin ||
          softness > lumaWipeSoftnessMax ||
          invert is! bool) {
        throw StudioException(prefabManifestInvalid, id);
      }
      return TransitionPreset(
        id: id,
        kind: kind,
        label: label,
        beforeSeconds: before.toDouble(),
        afterSeconds: after.toDouble(),
        effectType: lumaWipeEffectType,
        pluginVersion: lumaWipePluginVersion,
        maskMode: lumaWipeMaskIncoming,
        softness: softness.toDouble(),
        invert: invert,
 
        subcategory: json['subcategory'] as String? ?? '',
        tags: [
          if (json['tags'] is List)
            for (final item in json['tags'] as List)
              if (item is String) item,
        ],
        rhythm: json['rhythm'] as String? ?? '',
      );
    }
    return TransitionPreset(
      id: id,
      kind: kind,
      label: label,
      beforeSeconds: before.toDouble(),
      afterSeconds: after.toDouble(),
        subcategory: json['subcategory'] as String? ?? '',
        tags: [
          if (json['tags'] is List)
            for (final item in json['tags'] as List)
              if (item is String) item,
        ],
        rhythm: json['rhythm'] as String? ?? '',
    );
  }
}

final class TransitionPresetPack {
  TransitionPresetPack({required this.schema, required List<TransitionPreset> presets})
    : presets = List.unmodifiable(presets);

  final String schema;
  final List<TransitionPreset> presets;

  factory TransitionPresetPack.parse(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw const StudioException(prefabManifestInvalid, 'transitions');
    }
    final items = decoded['presets'];
    if (items is! List || items.isEmpty) {
      throw const StudioException(prefabManifestInvalid, 'presets');
    }
    final refused = decoded['refusedKinds'];
    if (refused is List) {
      for (final kind in refusedTransitionKinds) {
        if (!refused.contains(kind)) {
          throw const StudioException(prefabManifestInvalid, 'refusedKinds');
        }
      }
    }
    return TransitionPresetPack(
      schema: decoded['schema'] as String? ?? '',
      presets: [
        for (final item in items)
          TransitionPreset.fromJson(Map<String, Object?>.from(item as Map)),
      ],
    );
  }

  void refuseUnsupported(String kind) {
    throw StudioException(prefabUnsupportedTechnique, kind);
  }
}
