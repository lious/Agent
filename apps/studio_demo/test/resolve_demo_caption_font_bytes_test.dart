import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_demo/demo_caption_font.dart';

void main() {
  test('resolveDemoCaptionFontBytes prefers STUDIO_CAPTION_FONT when file exists',
      () {
    final tmp = Directory.systemTemp.createTempSync('demo-caption-font-');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });
    final font = File('${tmp.path}/custom.ttf');
    font.writeAsBytesSync(Uint8List.fromList([0, 1, 2, 3, 4]));
    final bytes = resolveDemoCaptionFontBytes(
      environment: {'STUDIO_CAPTION_FONT': font.path},
      searchRoots: const [],
    );
    expect(bytes, isNotNull);
    expect(bytes, equals(Uint8List.fromList([0, 1, 2, 3, 4])));
  });

  test('resolveDemoCaptionFontBytes falls back to latin_primary fixture', () {
    final repoRoot = Directory.current.path.endsWith('apps/studio_demo')
        ? Directory.current.parent.parent.path
        : Directory.current.path;
    final fixture = File(
      '$repoRoot/packages/studio_text_shaper/test/fixtures/latin_primary.ttf',
    );
    expect(fixture.existsSync(), isTrue, reason: 'repo fixture must exist');
    final bytes = resolveDemoCaptionFontBytes(
      environment: const {},
      searchRoots: [repoRoot],
    );
    expect(bytes, isNotNull);
    expect(bytes!.length, fixture.lengthSync());
  });

  test('resolveDemoCaptionFontBytes returns null when nothing available', () {
    final bytes = resolveDemoCaptionFontBytes(
      environment: const {'STUDIO_CAPTION_FONT': '/no/such/font.ttf'},
      searchRoots: const ['/tmp/definitely-missing-studio-root'],
    );
    expect(bytes, isNull);
  });

  test('studio_demo main calls resolveDemoCaptionFontBytes', () {
    // Resolve from repo root or apps/studio_demo (flutter test cwd varies).
    final candidates = [
      File('apps/studio_demo/lib/main.dart'),
      File('lib/main.dart'),
    ];
    final mainFile = candidates.firstWhere(
      (f) => f.existsSync(),
      orElse: () => File('apps/studio_demo/lib/main.dart'),
    );
    expect(mainFile.existsSync(), isTrue,
        reason: 'expected apps/studio_demo/lib/main.dart from repo root');
    final src = mainFile.readAsStringSync();
    expect(src.contains('resolveDemoCaptionFontBytes()'), isTrue);
    expect(
      src.contains("import 'demo_caption_font.dart'") ||
          src.contains('package:studio_demo/demo_caption_font.dart'),
      isTrue,
    );
  });
}
