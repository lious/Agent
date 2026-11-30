import 'package:studio_contracts/studio_contracts.dart';

import 'opentype_engine_api.dart';

/// Fallback when neither dart:io nor js_interop is available.
OpenTypeEngine defaultOpenTypeEngine() {
  throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'engine');
}
