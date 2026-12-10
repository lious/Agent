/// Conditional offline S1 program-frame encode.
///
/// VM/desktop (`dart.library.io`): ffmpeg + File encode path.
/// Web: honest [StudioException] `S1_OFFLINE_ENCODE_REQUIRES_IO` — never pull
/// `dart:io` into the studio_document public barrel for browsers.
library;

export 'src/s1_offline_program_frame_export_stub.dart'
    if (dart.library.io) 'src/s1_offline_program_frame_export_io.dart';
