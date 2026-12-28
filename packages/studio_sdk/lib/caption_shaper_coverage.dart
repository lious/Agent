import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';

import 'caption_shaper_coverage_pure.dart';

export 'caption_shaper_coverage_pure.dart';

/// Product font admission: load engineering [fontRefs] bytes via BlobStore
/// resolve(hash). Returns null when fontRefs is empty or no hash resolves —
/// callers must keep that gap (do not invent fonts or treat demo fixtures as
/// product admission).
Future<CaptionCoverageForCaption?> coverageForCaptionFromProjectFontRefs({
  required Map<String, dynamic> projectJson,
  required Future<File> Function(String hash) resolveBlob,
}) async {
  final rawRefs = projectJson['fontRefs'];
  if (rawRefs is! List || rawRefs.isEmpty) return null;

  final fonts = FontRegistry();
  final registeredIds = <String>{};
  for (final raw in rawRefs) {
    if (raw is! Map) continue;
    final id = raw['id'];
    final hash = raw['hash'];
    if (id is! String || id.isEmpty || hash is! String || hash.isEmpty) {
      continue;
    }
    try {
      final file = await resolveBlob(hash);
      final bytes = Uint8List.fromList(await file.readAsBytes());
      fonts.register(
        FontRecord(
          fontRef: id,
          bytes: bytes,
          fontHash: hash,
          licensedForFallback: raw['embedAllowed'] == true,
        ),
      );
      registeredIds.add(id);
    } on StudioException {
      // Missing or mismatched blob — skip this font, do not invent bytes.
      continue;
    }
  }
  if (registeredIds.isEmpty) return null;

  final defaultRef = projectJson['defaultFontRef'];
  final styleRef = (defaultRef is String && registeredIds.contains(defaultRef))
      ? defaultRef
      : registeredIds.first;
  final styleHash = () {
    for (final raw in rawRefs) {
      if (raw is Map && raw['id'] == styleRef && raw['hash'] is String) {
        return raw['hash'] as String;
      }
    }
    return null;
  }();

  return coverageForCaptionFromSharedTextShaper(
    shaper: SharedTextShaper(fonts),
    fontRegistry: fonts,
    fontRef: styleRef,
    fontHash: styleHash,
  );
}
