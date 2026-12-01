/// Increment 4.81 cloud capability, quote, outbox, and cost-guard layer.
/// Web-safe: this library does not import dart:io. It does not call a
/// paid API, does not connect a live provider, and does not claim
/// V-019 or V-021. Official `requestCloudAsr` remains `TOOL_NOT_ALLOWED`
/// in the ASR job and is not rewritten here. A missing local pack is
/// never silently promoted to a paid cloud job.
library;

export 'src/capabilities.dart';
export 'src/codes.dart';
export 'src/credits.dart';
export 'src/fake_provider.dart';
export 'src/outbox.dart';
export 'src/quote.dart';
