/// DEV s10 model-pack install: staging download, sliced resume,
/// manifest+sha256 verify → installed, and MODEL_NOT_INSTALLED gates.
/// This is not a real inference runtime and does not download
/// production model weights.
library;

export 'src/codes.dart';
export 'src/installer.dart';
export 'src/manifest.dart';
export 'src/store.dart';
export 'src/transport.dart';
