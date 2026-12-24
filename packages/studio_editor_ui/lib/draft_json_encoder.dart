/// Web-safe conditional off-UI-isolate draft JSON encoder.
library;

export 'draft_json_encoder_stub.dart'
    if (dart.library.isolate) 'draft_json_encoder_io.dart';
