import 'package:studio_text_shaper/studio_text_shaper_web.dart';

/// dart2js compile check for the C.6 Web library. This driver only
/// proves the ffi-free barrel compiles for the web compiler. It does
/// not load fonts, does not instantiate the wasm module, and is not a
/// headed-browser admission.
void main() {
  final host = OpenTypeWasmEngineWeb.instance();
  // Touch a few contract types so the compiler keeps them.
  const style = TextStyleParams(
    fontSizePx: 24,
    fillRGBA: [1, 1, 1, 1],
    strokePx: 0,
    shadow: TextShadow(offsetX: 0, offsetY: 0, blurPx: 0, rgba: [0, 0, 0, 1]),
    lineHeight: 1.2,
    letterSpacing: 0,
    alignment: TextAlignment.left,
    layoutRect: [0, 0, 100, 40],
  );
  print('web-contract');
  print(host.isHostInstalled);
  print(style.fontSizePx);
  print(OpenTypeWasmEngineWeb);
}
