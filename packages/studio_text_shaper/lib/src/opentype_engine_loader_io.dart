import 'opentype_engine.dart';

/// Linux / VM default stays the C.5 native .so, so existing callers
/// of [OpenTypeTextShaper] keep their previous engine.
OpenTypeEngine defaultOpenTypeEngine() => OpenTypeNativeEngine.instance();
