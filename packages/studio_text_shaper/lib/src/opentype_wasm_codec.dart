import 'package:studio_contracts/studio_contracts.dart';

import 'opentype_engine_api.dart';

/// Decode the JSON object produced by the wasm bridge / Node host.
NativeShapeResult decodeWasmShapeJson(Map<String, dynamic> raw) {
  final status = raw['status'] as int? ?? 1;
  final code = (raw['errorCode'] as String?) ?? '';
  if (status != 0) {
    throw StudioException(
      code.isEmpty ? 'ENGINE_BACKEND_UNAVAILABLE' : code,
      'wasm',
    );
  }
  double from266(int value) => value / 64.0;
  final glyphs = <NativeShapedGlyph>[
    for (final item in (raw['glyphs'] as List? ?? const []))
      NativeShapedGlyph(
        glyphId: item['glyphId'] as int,
        cluster: item['cluster'] as int,
        codePoint: item['codePoint'] as int,
        xAdvance: from266(item['xAdvance266'] as int),
        yAdvance: from266(item['yAdvance266'] as int),
        xOffset: from266(item['xOffset266'] as int),
        yOffset: from266(item['yOffset266'] as int),
        fontIndex: item['fontIndex'] as int,
        bidiLevel: item['bidiLevel'] as int,
        fromFallback: item['fromFallback'] as bool? ?? false,
        uncovered: item['uncovered'] as bool? ?? false,
      ),
  ];
  return NativeShapeResult(
    engineId: raw['engineId'] as String? ?? '',
    freetypeVersion: raw['freetypeVersion'] as String? ?? '',
    harfbuzzVersion: raw['harfbuzzVersion'] as String? ?? '',
    fribidiVersion: raw['fribidiVersion'] as String? ?? '',
    scriptTag: raw['scriptTag'] as String? ?? 'auto',
    languageTag: raw['languageTag'] as String? ?? 'auto',
    direction: raw['direction'] as String? ?? 'ltr',
    gsubExecuted: raw['gsubExecuted'] as bool? ?? false,
    gposExecuted: raw['gposExecuted'] as bool? ?? false,
    ligatureApplied: raw['ligatureApplied'] as bool? ?? false,
    bidiReordered: raw['bidiReordered'] as bool? ?? false,
    paragraphRtl: raw['paragraphRtl'] as bool? ?? false,
    colorColr: raw['colorColr'] as bool? ?? false,
    colorSbix: raw['colorSbix'] as bool? ?? false,
    colorCbdt: raw['colorCbdt'] as bool? ?? false,
    colorSvg: raw['colorSvg'] as bool? ?? false,
    unitsPerEm: raw['unitsPerEm'] as int? ?? 0,
    ascentFUnit: raw['ascentFUnit'] as int? ?? 0,
    descentFUnit: raw['descentFUnit'] as int? ?? 0,
    glyphs: glyphs,
  );
}
