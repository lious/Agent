import 'dart:io';
import 'dart:typed_data';

import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/caption_shaper_coverage.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

Uint8List _latinFixture() {
  for (final path in [
    'packages/studio_text_shaper/test/fixtures/latin_primary.ttf',
    '../studio_text_shaper/test/fixtures/latin_primary.ttf',
  ]) {
    final f = File(path);
    if (f.existsSync()) return f.readAsBytesSync();
  }
  throw StateError('latin_primary.ttf fixture missing');
}

CaptionMotionFrame _holdMotion() => const CaptionMotionFrame(
      window: 'hold',
      opacityPermille: 1000,
      scalePermilleX: 1000,
      scalePermilleY: 1000,
      offsetXPx: 0,
      offsetYPx: 0,
      rotationMilliDeg: 0,
      units: [],
      timing: CaptionMotionTiming(
        captionDurationMs: 1000,
        enterMs: 0,
        exitMs: 0,
        scaled: false,
      ),
    );

void main() {
  test(
    'coverageForCaptionFromProjectFontRefs registers bytes resolved by hash',
    () async {
      final fontBytes = _latinFixture();
      final hash = rawBytesHash(fontBytes);
      final tmp = Directory.systemTemp.createTempSync('font-refs-admit-');
      addTearDown(() {
        try {
          tmp.deleteSync(recursive: true);
        } catch (_) {}
      });
      final fontFile = File('${tmp.path}/latin.ttf')
        ..writeAsBytesSync(fontBytes);

      final projectJson = <String, dynamic>{
        'defaultFontRef': 'font-product',
        'fontRefs': [
          {
            'id': 'font-product',
            'family': 'Latin Primary',
            'style': 'Regular',
            'hash': hash,
            'licenseRef': null,
            'embedAllowed': true,
            'fallbackFamilies': <String>[],
          },
        ],
      };

      final coverage = await coverageForCaptionFromProjectFontRefs(
        projectJson: projectJson,
        resolveBlob: (h) async {
          expect(h, hash);
          return fontFile;
        },
      );
      expect(
        coverage,
        isNotNull,
        reason: 'product fontRefs with resolvable hash must admit bytes',
      );

      final canvas = CaptionCanvas(widthPx: 320, heightPx: 180);
      final glyph = coverage!(
        captionId: 'c1',
        text: 'Hi',
        canvas: canvas,
        motion: _holdMotion(),
      );
      expect(glyph, isNotNull);
      expect(glyph!.coverage.any((v) => v > 0), isTrue);
    },
  );

  test(
    'coverageForCaptionFromProjectFontRefs returns null when blob missing',
    () async {
      final projectJson = <String, dynamic>{
        'defaultFontRef': 'font-missing',
        'fontRefs': [
          {
            'id': 'font-missing',
            'family': 'Missing',
            'style': 'Regular',
            'hash':
                'sha256:0000000000000000000000000000000000000000000000000000000000000001',
            'licenseRef': null,
            'embedAllowed': true,
            'fallbackFamilies': <String>[],
          },
        ],
      };
      final coverage = await coverageForCaptionFromProjectFontRefs(
        projectJson: projectJson,
        resolveBlob: (h) async {
          throw const StudioException('MISSING_MEDIA');
        },
      );
      expect(
        coverage,
        isNull,
        reason: 'unreadable fontRefs hash must keep the gap, not invent fonts',
      );
    },
  );

  test(
    'coverageForCaptionFromProjectFontRefs returns null when fontRefs empty',
    () async {
      final coverage = await coverageForCaptionFromProjectFontRefs(
        projectJson: {'fontRefs': <dynamic>[], 'defaultFontRef': null},
        resolveBlob: (h) async => throw StateError('must not resolve'),
      );
      expect(coverage, isNull);
    },
  );

  test(
    'StudioWorkspace.resolveBlob returns file for putVerifiedBlob hash',
    () async {
      final root = Directory.systemTemp.createTempSync('ws-resolve-blob-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final mediaLib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
      final libPath = (mediaLib != null && File(mediaLib).existsSync())
          ? mediaLib
          : '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
      if (!File(libPath).existsSync()) {
        fail('native libstudio_media.so required for StudioWorkspace media');
      }

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'font-refs',
        mediaLibraryPath: libPath,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);

      final fontBytes = _latinFixture();
      final hash = rawBytesHash(fontBytes);
      await w.putVerifiedBlob(hash, fontBytes);
      final file = await w.resolveBlob(hash);
      expect(file.existsSync(), isTrue);
      expect(rawBytesHash(file.readAsBytesSync()), hash);
    },
  );

  test(
    'studio_demo main prefers product fontRefs admission helper',
    () {
      final candidates = [
        File('apps/studio_demo/lib/main.dart'),
        File('../../apps/studio_demo/lib/main.dart'),
      ];
      final mainFile = candidates.firstWhere(
        (f) => f.existsSync(),
        orElse: () => candidates.first,
      );
      expect(mainFile.existsSync(), isTrue);
      final src = mainFile.readAsStringSync();
      expect(
        src.contains('coverageForCaptionFromProjectFontRefs'),
        isTrue,
        reason: 'product shell must try fontRefs→BlobStore admission',
      );
      expect(src.contains('resolveDemoCaptionFontBytes'), isTrue);
    },
  );
}
