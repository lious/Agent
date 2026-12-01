import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:studio_contracts/studio_contracts.dart';

import 'caption_style_presets.dart';
import 'look_catalog.dart';
import 'look_example.dart';
import 'lut_cube.dart';
import 'prefab_codes.dart';
import 'prefab_registry.dart';
import 'transition_presets.dart';

/// Flutter `AssetBundle` paths for the packable prefab root.
///
/// Inside this package's own tests the assets are registered as
/// `assets/prefab/...`. From another package or an application they
/// are reached as `packages/studio_prefab_assets/assets/prefab/...`.
/// Both keys are tried. There is no dart:io path.
final class PrefabAssetPaths {
  const PrefabAssetPaths._();

  static const package = prefabPackageName;
  static const root = prefabAssetRoot;
  static const manifest = 'manifest.json';

  static String local(String relative) => '$root/$relative';

  static String packaged(String relative) =>
      'packages/$package/$root/$relative';
}

/// Web/desktop loader that resolves prefab bytes through an [AssetBundle].
final class PrefabAssetLoader {
  PrefabAssetLoader({AssetBundle? bundle}) : bundle = bundle ?? rootBundle;

  final AssetBundle bundle;

  PrefabRegistry? _registry;

  Future<ByteData> loadData(String relative) async {
    Object? last;
    for (final key in [
      PrefabAssetPaths.local(relative),
      PrefabAssetPaths.packaged(relative),
    ]) {
      try {
        return await bundle.load(key);
      } catch (error) {
        last = error;
      }
    }
    throw StudioException(prefabAssetNotFound, '$relative:${last ?? ''}');
  }

  Future<Uint8List> loadBytes(String relative) async {
    final data = await loadData(relative);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  Future<PrefabRegistry> loadRegistry() async {
    if (_registry != null) return _registry!;
    final bytes = await loadBytes(PrefabAssetPaths.manifest);
    final registry = PrefabRegistry.parse(bytes);
    _registry = registry;
    return registry;
  }

  Future<Uint8List> loadVerified(String id) async {
    final registry = await loadRegistry();
    final asset = registry.byId(id);
    final bytes = await loadBytes(asset.path);
    asset.verify(bytes);
    return bytes;
  }

  Future<CubeLut> loadLut(String id) async {
    final bytes = await loadVerified(id);
    return CubeLut.parse(bytes);
  }

  Future<TransitionPresetPack> loadTransitions() async {
    final bytes = await loadVerified('pack.transitions.admitted-v1');
    return TransitionPresetPack.parse(bytes);
  }

  Future<CaptionStylePack> loadCaptionStyles() async {
    final bytes = await loadVerified('pack.captions.starter-v1');
    return CaptionStylePack.parse(bytes);
  }

  Future<LookExample> loadLookExample() async {
    final bytes = await loadVerified('look.example-traveler');
    return LookExample.parse(bytes);
  }

  Future<LookCatalog> loadLookCatalog() async {
    final bytes = await loadVerified('pack.looks.catalog-v1');
    return LookCatalog.parse(bytes);
  }

  /// Verify every registered path against the digest in the manifest.
  Future<int> verifyAll() async {
    final registry = await loadRegistry();
    final seen = <String>{};
    for (final asset in registry.assets) {
      if (!seen.add(asset.path)) {
        // Shared pack files (transition / caption JSON) are verified once.
        continue;
      }
      final bytes = await loadBytes(asset.path);
      asset.verify(bytes);
    }
    return seen.length;
  }
}

/// PNG signature and a conservative SVG sniff used by preview tests.
bool hasPngSignature(Uint8List bytes) =>
    bytes.length >= 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4e &&
    bytes[3] == 0x47 &&
    bytes[4] == 0x0d &&
    bytes[5] == 0x0a &&
    bytes[6] == 0x1a &&
    bytes[7] == 0x0a;

bool hasSvgSignature(Uint8List bytes) {
  final text = String.fromCharCodes(bytes.take(180));
  return text.contains('<svg');
}

/// Minimal IHDR width/height read for a standard PNG.
(int, int) pngSize(Uint8List bytes) {
  if (!hasPngSignature(bytes) || bytes.length < 24) {
    throw const StudioException(prefabManifestInvalid, 'png');
  }
  final width =
      (bytes[16] << 24) | (bytes[17] << 16) | (bytes[18] << 8) | bytes[19];
  final height =
      (bytes[20] << 24) | (bytes[21] << 16) | (bytes[22] << 8) | bytes[23];
  return (width, height);
}
