import 'dart:io';
import 'dart:typed_data';

/// Demo/dev caption font bytes for S1ProgramCompositor coverage injection.
///
/// Resolution order:
/// 1. `STUDIO_CAPTION_FONT` env path when the file exists
/// 2. repo fixture `packages/studio_text_shaper/test/fixtures/latin_primary.ttf`
/// 3. null — compositor stays without coverage (honest)
///
/// Not product [fontRefs] admission. Do not treat the fixture as a shipped
/// engineering font.
Uint8List? resolveDemoCaptionFontBytes({
  Map<String, String>? environment,
  List<String>? searchRoots,
}) {
  final env = environment ?? Platform.environment;
  final captionFont = env['STUDIO_CAPTION_FONT'];
  if (captionFont != null && captionFont.isNotEmpty) {
    final file = File(captionFont);
    if (file.existsSync()) {
      return file.readAsBytesSync();
    }
  }

  final roots = searchRoots ?? _defaultSearchRoots();
  const relative = 'packages/studio_text_shaper/test/fixtures/latin_primary.ttf';
  for (final root in roots) {
    final candidate = root.isEmpty ? File(relative) : File('$root/$relative');
    if (candidate.existsSync()) {
      return candidate.readAsBytesSync();
    }
  }
  return null;
}

List<String> _defaultSearchRoots() {
  final cwd = Directory.current.path;
  return [
    cwd,
    // When cwd is apps/studio_demo (flutter test / run).
    '$cwd/../..',
    // When cwd is the package lib parent already at repo root.
    '$cwd/../../..',
  ];
}
