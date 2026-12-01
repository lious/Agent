/// Increment 4.85 HDR color capability, tone-map confirmation, and
/// numerical EETF contracts. Web-safe: this library does not import
/// dart:io. It does not claim I-059 or V-006, does not qualify
/// appearance without a verified HDR display, and does not rewrite
/// the official Increment 3.84 ColorEffectsPack / HdrExportProfile
/// or Increment 2.69 ColorPipelineAdmission sources.
library;

export 'src/codes.dart';
export 'src/color_space.dart';
export 'src/display.dart';
export 'src/hlg.dart';
export 'src/matrix.dart';
export 'src/pipeline.dart';
export 'src/pq.dart';
export 'src/tonemap.dart';
