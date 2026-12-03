/// Error codes and refused-technique names for the starter prefab pack.
library;

const prefabAssetNotFound = 'PREFAB_ASSET_NOT_FOUND';
const prefabHashMismatch = 'PREFAB_HASH_MISMATCH';
const prefabLutInvalid = 'PREFAB_LUT_INVALID';
const prefabManifestInvalid = 'PREFAB_MANIFEST_INVALID';
const prefabUnsupportedTechnique = 'PREFAB_UNSUPPORTED_TECHNIQUE';
const prefabSafeAreaViolation = 'PREFAB_SAFE_AREA_VIOLATION';
const prefabLicenseInvalid = 'PREFAB_LICENSE_INVALID';

const brandKitFontPolicyMissing = 'BRAND_KIT_FONT_POLICY_MISSING';
const brandKitInvalid = 'BRAND_KIT_INVALID';
const brandKitLicenseInvalid = 'BRAND_KIT_LICENSE_INVALID';
const titleCardTemplateInvalid = 'TITLE_CARD_TEMPLATE_INVALID';

const admittedTransitionKinds = ['dissolve', 'incomingLuma'];
const refusedTransitionKinds = ['maskWipe', 'assetLuma', 'assetAlpha'];

const lumaWipeEffectType = 'studio.fx/lumaWipe';
const lumaWipePluginVersion = '1.0.0';
const lumaWipeMaskIncoming = 'incomingLuma';
const lumaWipeSoftnessMin = 0.001;
const lumaWipeSoftnessMax = 0.5;

const officialThreeViewRoles = ['front', 'left', 'right'];
const lookReferenceRoles = [
  'front',
  'left',
  'right',
  'back',
  'threeQuarter',
  'fullBody',
  'expression',
  'wardrobeDetail',
];
