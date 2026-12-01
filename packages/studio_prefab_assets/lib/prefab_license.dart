import 'package:studio_contracts/studio_contracts.dart';

import 'prefab_codes.dart';

/// Honest commercial / redistribution annotation for a starter asset.
final class PrefabRights {
  const PrefabRights({
    required this.commercial,
    required this.redistributable,
    required this.origin,
    required this.thirdPartyCapture,
  });

  final bool commercial;
  final bool redistributable;
  final String origin;
  final bool thirdPartyCapture;

  factory PrefabRights.fromJson(Map<String, Object?> json) {
    final origin = json['origin'];
    final commercial = json['commercial'];
    final redistributable = json['redistributable'];
    final thirdPartyCapture = json['thirdPartyCapture'];
    if (origin is! String ||
        origin.isEmpty ||
        commercial is! bool ||
        redistributable is! bool ||
        thirdPartyCapture is! bool) {
      throw const StudioException(prefabLicenseInvalid, 'rights');
    }
    if (thirdPartyCapture) {
      throw const StudioException(prefabLicenseInvalid, 'thirdPartyCapture');
    }
    return PrefabRights(
      commercial: commercial,
      redistributable: redistributable,
      origin: origin,
      thirdPartyCapture: thirdPartyCapture,
    );
  }

  Map<String, Object?> toJson() => {
    'commercial': commercial,
    'redistributable': redistributable,
    'origin': origin,
    'thirdPartyCapture': thirdPartyCapture,
  };
}
