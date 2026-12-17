import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

File _webMain() => File('lib/main.dart');
File _webStore() => File('lib/export_media_snapshot_web.dart');

void main() {
  test('studio_web wires required media+font snapshots at workbench bind', () {
    final src = _webMain().readAsStringSync();
    expect(src.contains('requireExportMediaSnapshot = true'), isTrue);
    expect(src.contains('requireExportFontSnapshot = true'), isTrue);
    expect(src.contains('exportMediaSnapshotCopier'), isTrue);
    expect(src.contains('exportFontSnapshotCopier'), isTrue);
    expect(src.contains('webExportByteSnapshotStore'), isTrue);
    expect(src.contains('export_media_snapshot_web.dart'), isTrue);
    expect(src.contains('mediaProbe: webMediaProbe'), isTrue);
    expect(src.contains('web_media_probe.dart'), isTrue);
  });

  test('web media probe registers fetched bytes before returning MediaBinEntry', () {
    final probe = File('lib/web_media_probe.dart').readAsStringSync();
    expect(probe.contains('registerMediaBytes'), isTrue);
    expect(probe.contains('webExportByteSnapshotStore'), isTrue);
    expect(probe.contains('fetch'), isTrue);
  });

  test('web snapshot store copies registered bytes into new blob handles', () {
    final storeSrc = _webStore().readAsStringSync();
    expect(storeSrc.contains('createObjectURL'), isTrue);
    expect(storeSrc.contains('snapshotMedia'), isTrue);
    expect(storeSrc.contains('snapshotFonts'), isTrue);
    expect(storeSrc.contains('WEB_EXPORT_MEDIA_BYTES_MISSING'), isTrue);
    expect(storeSrc.contains('WEB_EXPORT_FONT_BYTES_MISSING'), isTrue);
    // Must stay web-safe: no dart:io in the snapshot helper.
    expect(storeSrc.contains("import 'dart:io'"), isFalse);
  });

  test('web registers media-bin URIs that bypass mediaProbe (seeded/restored)', () {
    final mainSrc = _webMain().readAsStringSync();
    final probe = File('lib/web_media_probe.dart').readAsStringSync();
    final storeSrc = _webStore().readAsStringSync();
    expect(storeSrc.contains('hasMediaBytes'), isTrue);
    expect(probe.contains('registerWebExportMediaUris'), isTrue);
    expect(mainSrc.contains('registerWebExportMediaUris'), isTrue);
    expect(mainSrc.contains('originalMediaBinUriByAssetId'), isTrue);
  });
}
