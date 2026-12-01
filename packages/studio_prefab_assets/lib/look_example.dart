import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'prefab_codes.dart';

/// Packable starter three-view example. Aligned with s8e roles, clearly
/// marked as an original placeholder. Not I-061, not V-026, not a
/// CharacterPack mutation, and not an exact 3D reconstruction.
final class LookExampleView {
  const LookExampleView({
    required this.role,
    required this.svgPath,
    required this.pngPath,
    required this.blobHash,
    required this.source,
  });

  final String role, svgPath, pngPath, blobHash, source;
}

final class LookExample {
  LookExample({
    required this.lookId,
    required this.label,
    required this.wardrobe,
    required this.stateDescription,
    required Map<String, LookExampleView> roles,
  }) : roles = Map.unmodifiable(roles);

  final String lookId, label, wardrobe, stateDescription;
  final Map<String, LookExampleView> roles;

  bool get placeholder => true;
  bool get i061Claimed => false;
  bool get v026Claimed => false;
  bool get exact3dReconstructionClaimed => false;
  bool get nerfOr3dgsOpened => false;
  bool get characterPackMutated => false;

  bool get threeViewComplete =>
      officialThreeViewRoles.every(roles.containsKey);

  factory LookExample.parse(Uint8List bytes) {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw const StudioException(prefabManifestInvalid, 'look');
    }
    if (decoded['placeholder'] != true ||
        decoded['i061Claimed'] == true ||
        decoded['v026Claimed'] == true ||
        decoded['exact3dReconstructionClaimed'] == true ||
        decoded['nerfOr3dgsOpened'] == true ||
        decoded['characterPackMutated'] == true) {
      throw const StudioException(prefabLicenseInvalid, 'look');
    }
    final roleMap = decoded['roles'];
    if (roleMap is! Map) {
      throw const StudioException(prefabManifestInvalid, 'roles');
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
        throw StudioException(prefabManifestInvalid, 'blobHash');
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
    return LookExample(
      lookId: decoded['lookId'] as String,
      label: decoded['label'] as String,
      wardrobe: decoded['wardrobe'] as String? ?? '',
      stateDescription: decoded['stateDescription'] as String? ?? '',
      roles: roles,
    );
  }
}
