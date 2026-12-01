import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'look_example.dart';
import 'prefab_codes.dart';

const lookCatalogSchema = 'studio.prefab.look-catalog.v1';
const lookExpressionRoles = ['neutral', 'smile', 'surprised', 'focused'];

final class LookOutfit {
  const LookOutfit({
    required this.id,
    required this.label,
    required this.colors,
  });

  final String id, label;
  final Map<String, String> colors;

  factory LookOutfit.fromJson(Map<String, Object?> json) {
    final colors = json['colors'];
    if (json['id'] is! String || json['label'] is! String || colors is! Map) {
      throw const StudioException(prefabManifestInvalid, 'outfit');
    }
    return LookOutfit(
      id: json['id']! as String,
      label: json['label']! as String,
      colors: {
        for (final entry in colors.entries)
          if (entry.key is String && entry.value is String)
            entry.key as String: entry.value as String,
      },
    );
  }
}

final class LookExpressionView {
  const LookExpressionView({
    required this.expression,
    required this.svgPath,
    required this.pngPath,
  });

  final String expression, svgPath, pngPath;
}

final class CatalogLook {
  CatalogLook({
    required this.lookId,
    required this.slug,
    required this.label,
    required this.wardrobe,
    required this.stateDescription,
    required List<String> personality,
    required List<String> playTypes,
    required List<LookOutfit> outfits,
    required this.manifestPath,
    required Map<String, LookExampleView> roles,
    required Map<String, LookExpressionView> expressions,
  }) : personality = List.unmodifiable(personality),
       playTypes = List.unmodifiable(playTypes),
       outfits = List.unmodifiable(outfits),
       roles = Map.unmodifiable(roles),
       expressions = Map.unmodifiable(expressions);

  final String lookId, slug, label, wardrobe, stateDescription, manifestPath;
  final List<String> personality, playTypes;
  final List<LookOutfit> outfits;
  final Map<String, LookExampleView> roles;
  final Map<String, LookExpressionView> expressions;

  bool get placeholder => true;
  bool get i061Claimed => false;
  bool get v026Claimed => false;
  bool get exact3dReconstructionClaimed => false;
  bool get nerfOr3dgsOpened => false;
  bool get characterPackMutated => false;

  bool get threeViewComplete => officialThreeViewRoles.every(roles.containsKey);
}

final class LookCatalog {
  LookCatalog({required this.honesty, required List<CatalogLook> looks})
    : looks = List.unmodifiable(looks),
      _byId = {for (final look in looks) look.lookId: look},
      _bySlug = {for (final look in looks) look.slug: look};

  final String honesty;
  final List<CatalogLook> looks;
  final Map<String, CatalogLook> _byId;
  final Map<String, CatalogLook> _bySlug;

  bool get placeholder => true;
  bool get i061Claimed => false;
  bool get v026Claimed => false;
  bool get exact3dReconstructionClaimed => false;
  bool get nerfOr3dgsOpened => false;
  bool get characterPackMutated => false;

  CatalogLook byId(String lookId) {
    final look = _byId[lookId];
    if (look == null) {
      throw StudioException(prefabAssetNotFound, lookId);
    }
    return look;
  }

  CatalogLook bySlug(String slug) {
    final look = _bySlug[slug];
    if (look == null) {
      throw StudioException(prefabAssetNotFound, slug);
    }
    return look;
  }

  factory LookCatalog.parse(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw const StudioException(prefabManifestInvalid, 'catalog');
    }
    if (decoded['schema'] != lookCatalogSchema ||
        decoded['placeholder'] != true ||
        decoded['i061Claimed'] == true ||
        decoded['v026Claimed'] == true ||
        decoded['exact3dReconstructionClaimed'] == true ||
        decoded['nerfOr3dgsOpened'] == true ||
        decoded['characterPackMutated'] == true) {
      throw const StudioException(prefabLicenseInvalid, 'catalog');
    }
    final list = decoded['looks'];
    if (list is! List || list.isEmpty) {
      throw const StudioException(prefabManifestInvalid, 'looks');
    }
    final looks = <CatalogLook>[
      for (final item in list)
        if (item is Map)
          _parseLook(Map<String, Object?>.from(item))
        else
          throw const StudioException(prefabManifestInvalid, 'look'),
    ];
    return LookCatalog(
      honesty: decoded['honesty'] as String? ?? 'original 2D starter three-view placeholders; not a captured likeness, not glTF, not NeRF/3DGS; I-061 and V-026 remain unclaimed',
      looks: looks,
    );
  }
}

CatalogLook _parseLook(Map<String, Object?> json) {
  if (json['placeholder'] != true ||
      json['i061Claimed'] == true ||
      json['v026Claimed'] == true ||
      json['exact3dReconstructionClaimed'] == true ||
      json['nerfOr3dgsOpened'] == true) {
    throw const StudioException(prefabLicenseInvalid, 'look');
  }
  final roleMap = json['roles'];
  final expressionMap = json['expressions'];
  final personality = json['personality'];
  final playTypes = json['playTypes'];
  final outfits = json['outfits'];
  if (roleMap is! Map ||
      expressionMap is! Map ||
      personality is! List ||
      playTypes is! List ||
      outfits is! List ||
      json['lookId'] is! String ||
      json['slug'] is! String ||
      json['label'] is! String) {
    throw const StudioException(prefabManifestInvalid, 'look-fields');
  }
  final roles = <String, LookExampleView>{};
  for (final entry in roleMap.entries) {
    final role = entry.key as String;
    if (!lookReferenceRoles.contains(role)) {
      throw StudioException(prefabManifestInvalid, role);
    }
    final value = Map<String, Object?>.from(entry.value as Map);
    final hash = value['blobHash'];
    if (hash is! String || !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(hash)) {
      throw const StudioException(prefabManifestInvalid, 'blobHash');
    }
    roles[role] = LookExampleView(
      role: role,
      svgPath: value['svg'] as String,
      pngPath: value['png'] as String,
      blobHash: hash,
      source: value['source'] as String? ?? 'originalProcedural',
    );
  }
  for (final role in officialThreeViewRoles) {
    if (!roles.containsKey(role)) {
      throw StudioException(prefabAssetNotFound, role);
    }
  }
  final expressions = <String, LookExpressionView>{};
  for (final entry in expressionMap.entries) {
    final emotion = entry.key as String;
    if (!lookExpressionRoles.contains(emotion)) {
      throw StudioException(prefabManifestInvalid, emotion);
    }
    final value = Map<String, Object?>.from(entry.value as Map);
    expressions[emotion] = LookExpressionView(
      expression: emotion,
      svgPath: value['svg'] as String,
      pngPath: value['png'] as String,
    );
  }
  for (final emotion in lookExpressionRoles) {
    if (!expressions.containsKey(emotion)) {
      throw StudioException(prefabAssetNotFound, emotion);
    }
  }
  return CatalogLook(
    lookId: json['lookId']! as String,
    slug: json['slug']! as String,
    label: json['label']! as String,
    wardrobe: json['wardrobe'] as String? ?? '',
    stateDescription: json['stateDescription'] as String? ?? '',
    personality: [
      for (final item in personality)
        if (item is String) item,
    ],
    playTypes: [
      for (final item in playTypes)
        if (item is String) item,
    ],
    outfits: [
      for (final item in outfits)
        if (item is Map) LookOutfit.fromJson(Map<String, Object?>.from(item)),
    ],
    manifestPath: json['manifestPath'] as String? ?? '',
    roles: roles,
    expressions: expressions,
  );
}
