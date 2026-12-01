import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'prefab_codes.dart';
import 'prefab_license.dart';

const prefabRegistrySchema = 'studio.prefab.registry.v1';
const prefabPackageName = 'studio_prefab_assets';
const prefabAssetRoot = 'assets/prefab';
const prefabLicenseId = 'CC0-1.0';

/// SHA-256 hex of [bytes]. Web-safe; no dart:io.
String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

final class PrefabAsset {
  PrefabAsset({
    required this.id,
    required this.type,
    required this.path,
    required this.mediaType,
    required this.bytes,
    required this.sha256,
    required this.license,
    required this.rights,
    required this.label,
    Map<String, Object?> meta = const {},
  }) : meta = Map.unmodifiable(meta);

  final String id, type, path, mediaType, sha256, license, label;
  final int bytes;
  final PrefabRights rights;
  final Map<String, Object?> meta;

  factory PrefabAsset.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final type = json['type'];
    final path = json['path'];
    final mediaType = json['mediaType'];
    final sha = json['sha256'];
    final license = json['license'];
    final label = json['label'];
    final size = json['bytes'];
    final rights = json['rights'];
    if (id is! String ||
        id.isEmpty ||
        type is! String ||
        type.isEmpty ||
        path is! String ||
        path.isEmpty ||
        path.startsWith('/') ||
        path.contains('..') ||
        mediaType is! String ||
        sha is! String ||
        !_sha.hasMatch(sha) ||
        license is! String ||
        license.isEmpty ||
        label is! String ||
        size is! int ||
        size < 0 ||
        rights is! Map) {
      throw StudioException(prefabManifestInvalid, '$id');
    }
    if (license != prefabLicenseId) {
      throw StudioException(prefabLicenseInvalid, id);
    }
    return PrefabAsset(
      id: id,
      type: type,
      path: path,
      mediaType: mediaType,
      bytes: size,
      sha256: sha,
      license: license,
      rights: PrefabRights.fromJson(Map<String, Object?>.from(rights)),
      label: label,
      meta: Map<String, Object?>.from(json['meta'] as Map? ?? const {}),
    );
  }

  /// Verify [data] against the registered digest and declared size.
  void verify(Uint8List data) {
    if (data.length != bytes) {
      throw StudioException(prefabHashMismatch, id);
    }
    if (sha256Hex(data) != sha256) {
      throw StudioException(prefabHashMismatch, id);
    }
  }
}

final class PrefabRegistry {
  PrefabRegistry({
    required this.schema,
    required this.increment,
    required this.adr,
    required this.package,
    required this.assetRoot,
    required this.license,
    required this.rights,
    required List<PrefabAsset> assets,
    required this.thirdPartyCapture,
    required this.i036CharacterPackMutated,
    required this.i061Claimed,
    required this.v026Claimed,
    required this.i055Claimed,
    required this.i026Claimed,
    required this.nerfOr3dgsOpened,
    required this.maskWipeOpened,
    required this.assetLumaOpened,
    required this.assetAlphaOpened,
    required this.fontFilesEmbedded,
  }) : assets = List.unmodifiable(assets),
       _byId = {for (final asset in assets) asset.id: asset};

  final String schema, increment, adr, package, assetRoot, license;
  final PrefabRights rights;
  final List<PrefabAsset> assets;
  final bool thirdPartyCapture,
      i036CharacterPackMutated,
      i061Claimed,
      v026Claimed,
      i055Claimed,
      i026Claimed,
      nerfOr3dgsOpened,
      maskWipeOpened,
      assetLumaOpened,
      assetAlphaOpened,
      fontFilesEmbedded;
  final Map<String, PrefabAsset> _byId;

  factory PrefabRegistry.parse(Uint8List bytes) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const StudioException(prefabManifestInvalid, 'json');
    }
    if (decoded is! Map) {
      throw const StudioException(prefabManifestInvalid, 'object');
    }
    return PrefabRegistry.fromJson(Map<String, Object?>.from(decoded));
  }

  factory PrefabRegistry.fromJson(Map<String, Object?> json) {
    if (json['schema'] != prefabRegistrySchema) {
      throw const StudioException(prefabManifestInvalid, 'schema');
    }
    final assetsJson = json['assets'];
    if (assetsJson is! List || assetsJson.isEmpty) {
      throw const StudioException(prefabManifestInvalid, 'assets');
    }
    final assets = <PrefabAsset>[
      for (final item in assetsJson)
        if (item is Map)
          PrefabAsset.fromJson(Map<String, Object?>.from(item))
        else
          throw const StudioException(prefabManifestInvalid, 'asset'),
    ];
    final ids = {for (final asset in assets) asset.id};
    if (ids.length != assets.length) {
      throw const StudioException(prefabManifestInvalid, 'duplicate');
    }
    final rights = json['rights'];
    if (rights is! Map) {
      throw const StudioException(prefabLicenseInvalid, 'rights');
    }
    final registry = PrefabRegistry(
      schema: json['schema']! as String,
      increment: json['increment'] as String? ?? '',
      adr: json['adr'] as String? ?? '',
      package: json['package'] as String? ?? '',
      assetRoot: json['assetRoot'] as String? ?? prefabAssetRoot,
      license: json['license'] as String? ?? '',
      rights: PrefabRights.fromJson(Map<String, Object?>.from(rights)),
      assets: assets,
      thirdPartyCapture: json['thirdPartyCapture'] == true,
      i036CharacterPackMutated: json['i036CharacterPackMutated'] == true,
      i061Claimed: json['i061Claimed'] == true,
      v026Claimed: json['v026Claimed'] == true,
      i055Claimed: json['i055Claimed'] == true,
      i026Claimed: json['i026Claimed'] == true,
      nerfOr3dgsOpened: json['nerfOr3dgsOpened'] == true,
      maskWipeOpened: json['maskWipeOpened'] == true,
      assetLumaOpened: json['assetLumaOpened'] == true,
      assetAlphaOpened: json['assetAlphaOpened'] == true,
      fontFilesEmbedded: json['fontFilesEmbedded'] == true,
    );
    if (registry.license != prefabLicenseId ||
        registry.thirdPartyCapture ||
        registry.package != prefabPackageName ||
        registry.i036CharacterPackMutated ||
        registry.i061Claimed ||
        registry.v026Claimed ||
        registry.i055Claimed ||
        registry.i026Claimed ||
        registry.nerfOr3dgsOpened ||
        registry.maskWipeOpened ||
        registry.assetLumaOpened ||
        registry.assetAlphaOpened ||
        registry.fontFilesEmbedded) {
      throw const StudioException(prefabLicenseInvalid, 'registry');
    }
    return registry;
  }

  PrefabAsset byId(String id) {
    final asset = _byId[id];
    if (asset == null) {
      throw StudioException(prefabAssetNotFound, id);
    }
    return asset;
  }

  Iterable<PrefabAsset> ofType(String type) =>
      assets.where((asset) => asset.type == type);
}

final _sha = RegExp(r'^[0-9a-f]{64}$');
