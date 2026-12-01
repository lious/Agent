/// s10 model-pack install, update, pointer lifecycle, official pack
/// pins, and memory-budget admission. DEV trusted signatures are not a
/// production publisher root. Official packs verify a pinned upstream
/// digest plus recorded license evidence. This is not a real inference
/// runtime.
library;

export 'src/codes.dart';
export 'src/filesystem_store.dart';
export 'src/gated_types.dart';
export 'src/gated_download.dart';
export 'src/http_transport.dart';
export 'src/installer.dart';
export 'src/license.dart';
export 'src/lifecycle.dart';
export 'src/manifest.dart';
export 'src/memory.dart';
export 'src/official_install.dart';
export 'src/official_pins.dart';
export 'src/pack_ids.dart';
export 'src/synthetic_packs.dart';
export 'src/store.dart';
export 'src/transport.dart';
