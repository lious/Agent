import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/project_asset_resolver.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_store/streaming_project_archive.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _hashP =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

const _keys = <String>['asrMediaPath', 'visionMediaPath', 'mattingMediaPath'];

MediaBinEntry _media(
  String id, {
  required String uri,
  String hash = _hashA,
  List<ProxyArtifact> proxies = const [],
}) => MediaBinEntry(
  name: '$id.mp4',
  type: MediaBinType.video,
  proxies: proxies,
  source: MediaCacheSource(
    assetId: id,
    uri: uri,
    sourceHash: hash,
    durationUs: 4000000,
    sampleRate: 48000,
    channels: 2,
  ),
);

Map<String, dynamic> _clone(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

void _setClipPaths(DesktopWorkbenchSession s, Map<String, Object?> paths) {
  final prof = s.professionalData;
  final clips = prof['clips'] is Map
      ? Map<String, dynamic>.from(prof['clips'] as Map)
      : <String, dynamic>{};
  final clip = clips['clip-v1'] is Map
      ? Map<String, dynamic>.from(clips['clip-v1'] as Map)
      : <String, dynamic>{};
  clip.addAll(paths);
  clips['clip-v1'] = clip;
  prof['clips'] = clips;
  s.commitProfessional(prof);
}

Map<String, dynamic> _clip(Map<String, dynamic> json) =>
    Map<String, dynamic>.from(
      ((json['professional'] as Map)['clips'] as Map)['clip-v1'] as Map,
    );

void main() {
  group('T1 serialization relative + archive gate', () {
    test('local AI paths under projectRoot serialize as originals/... and live state stays absolute', () {
      const root = '/sandbox/projects/d1';
      final s = DesktopWorkbenchSession()..projectRoot = root;
      addTearDown(s.dispose);
      s.putMedia(_media('mA', uri: '$root/originals/a.mp4'));
      _setClipPaths(s, {
        'asrMediaPath': '$root/originals/a.mp4',
        'visionMediaPath': '$root/originals/a.mp4',
        'mattingMediaPath': '$root/proxies/p.mkv',
      });

      final saved = s.toProjectJson();
      final clip = _clip(saved);
      expect(clip['asrMediaPath'], 'originals/a.mp4');
      expect(clip['visionMediaPath'], 'originals/a.mp4');
      expect(clip['mattingMediaPath'], 'proxies/p.mkv');
      expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved), isEmpty);

      final live = _clip({'professional': s.professionalData});
      expect(live['asrMediaPath'], '$root/originals/a.mp4');
      expect(live['visionMediaPath'], '$root/originals/a.mp4');
      expect(live['mattingMediaPath'], '$root/proxies/p.mkv');

      final committed = s.toCommittedProjectJson();
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(committed),
        isEmpty,
      );
    });

    test('external uncollected media match rewrites to its portable relative path; unknown external path is stripped', () {
      const root = '/sandbox/projects/d1';
      final s = DesktopWorkbenchSession()..projectRoot = root;
      addTearDown(s.dispose);
      s.putMedia(_media('mA', uri: '$root/originals/a.mp4'));
      s.putMedia(_media('mExt', uri: '/external/drive/raw.mp4', hash: _hashB));
      s.putMedia(
        _media(
          'mP',
          uri: '$root/originals/p.mp4',
          hash: _hashP,
          proxies: [
            const ProxyArtifact(
              uri: '/external/drive/p-half.mkv',
              sourceHash: _hashP,
              hash: _hashB,
              mode: ProxyMode.half,
              width: 640,
              height: 360,
            ),
          ],
        ),
      );

      _setClipPaths(s, {'asrMediaPath': '/external/drive/raw.mp4'});
      var clip = _clip(s.toProjectJson());
      expect(clip['asrMediaPath'], 'originals/$_hashB.mp4');

      _setClipPaths(s, {'visionMediaPath': '/external/drive/p-half.mkv'});
      clip = _clip(s.toProjectJson());
      expect(clip['visionMediaPath'], 'proxies/$_hashP-half.mkv');

      _setClipPaths(s, {
        'asrMediaPath': '/external/outside/secret.mp4',
        'visionMediaPath': r'C:\Users\x\secret.mp4',
        'mattingMediaPath': 'file:///elsewhere/secret.mp4',
      });
      final saved = s.toProjectJson();
      clip = _clip(saved);
      for (final k in _keys) {
        expect(clip.containsKey(k), isFalse, reason: k);
      }
      expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved), isEmpty);
      final live = _clip({'professional': s.professionalData});
      expect(live['asrMediaPath'], '/external/outside/secret.mp4');
      expect(live['mattingMediaPath'], 'file:///elsewhere/secret.mp4');
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(
          s.toCommittedProjectJson(),
        ),
        isEmpty,
      );
    });

    test('top-level professional keys are portable too', () {
      const root = '/sandbox/projects/d1';
      final s = DesktopWorkbenchSession()..projectRoot = root;
      addTearDown(s.dispose);
      final prof = s.professionalData;
      prof['asrMediaPath'] = '$root/originals/a.mp4';
      prof['visionMediaPath'] = '/external/outside/secret.mp4';
      s.commitProfessional(prof);
      final saved = s.toProjectJson()['professional'] as Map;
      expect(saved['asrMediaPath'], 'originals/a.mp4');
      expect(saved.containsKey('visionMediaPath'), isFalse);
      expect(s.professionalData['visionMediaPath'], '/external/outside/secret.mp4');
    });

    test('packWorkbenchBundle succeeds with local AI paths', () async {
      final tmp = Directory.systemTemp.createTempSync('ga3-pack-');
      addTearDown(() => tmp.deleteSync(recursive: true));
      final root = '${tmp.path}/projects/d1';
      Directory('$root/originals').createSync(recursive: true);
      File('$root/originals/a.mp4').writeAsBytesSync(List<int>.filled(2048, 7));

      final s = DesktopWorkbenchSession()..projectRoot = root;
      addTearDown(s.dispose);
      s.putMedia(_media('mA', uri: '$root/originals/a.mp4'));
      _setClipPaths(s, {
        'asrMediaPath': '$root/originals/a.mp4',
        'visionMediaPath': '$root/originals/a.mp4',
        'mattingMediaPath': '$root/originals/a.mp4',
      });
      final dest = File('${tmp.path}/out.studio.zip');
      final packed = await StreamingProjectArchive().packWorkbenchBundle(
        projectJson: s.toProjectJson(),
        projectRoot: root,
        destination: dest,
        runtimeSourcePaths: s.runtimeSourcePathsForArchive(),
      );
      expect(packed, isNotNull);
      expect(dest.existsSync(), isTrue);
    });
  });

  group('T2 cross-sandbox restore & legacy migration', () {
    const oldRoot = '/old-container/projects/d1';
    const newRoot = '/new-container/projects/d1';

    Map<String, dynamic> legacyDraft({
      required List<Map<String, dynamic>> media,
      required Map<String, Object?> clipPaths,
    }) {
      final base = DesktopWorkbenchSession().toProjectJson();
      base['media'] = media;
      final prof = Map<String, dynamic>.from(base['professional'] as Map? ?? {});
      final clips = prof['clips'] is Map
          ? Map<String, dynamic>.from(prof['clips'] as Map)
          : <String, dynamic>{};
      final clip = clips['clip-v1'] is Map
          ? Map<String, dynamic>.from(clips['clip-v1'] as Map)
          : <String, dynamic>{};
      clip.addAll(clipPaths);
      clips['clip-v1'] = clip;
      prof['clips'] = clips;
      base['professional'] = prof;
      return _clone(base);
    }

    test('relative originals/a.mp4 resolves under new root', () {
      const root = '/sandbox/projects/d1';
      final src = DesktopWorkbenchSession()..projectRoot = root;
      addTearDown(src.dispose);
      src.putMedia(_media('mA', uri: '$root/originals/a.mp4'));
      _setClipPaths(src, {
        'asrMediaPath': '$root/originals/a.mp4',
        'visionMediaPath': '$root/originals/a.mp4',
        'mattingMediaPath': '$root/originals/a.mp4',
      });
      final saved = _clone(src.toProjectJson());

      final dst = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(dst.dispose);
      expect(dst.restoreProjectJson(saved), isTrue);
      final clip = _clip({'professional': dst.professionalData});
      for (final k in _keys) {
        expect(clip[k], '$newRoot/originals/a.mp4', reason: k);
      }
    });

    test('legacy absolute draft with previousProjectRoot relocates all 3 keys', () {
      final draft = legacyDraft(
        media: [_media('mA', uri: '$oldRoot/originals/a.mp4').toJson()],
        clipPaths: {
          'asrMediaPath': '$oldRoot/originals/a.mp4',
          'visionMediaPath': '$oldRoot/originals/a.mp4',
          'mattingMediaPath': '$oldRoot/originals/a.mp4',
        },
      );
      final dst = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(dst.dispose);
      expect(
        dst.restoreProjectJson(draft, previousProjectRoot: oldRoot),
        isTrue,
      );
      final report = dst.lastMigrationReport!;
      expect(report.hadLegacyAbsolutePaths, isTrue);
      expect(report.migratedCount, greaterThanOrEqualTo(3));
      final clip = _clip({'professional': dst.professionalData});
      for (final k in _keys) {
        expect(clip[k], '$newRoot/originals/a.mp4', reason: k);
      }
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(dst.toProjectJson()),
        isEmpty,
      );
    });

    test('no previousProjectRoot, with findByHash, multi-media relocates asrMediaPath to b.mp4', () {
      final draft = legacyDraft(
        media: [
          _media('mA', uri: '$oldRoot/originals/a.mp4', hash: _hashA).toJson(),
          _media('mB', uri: '$oldRoot/originals/b.mp4', hash: _hashB).toJson(),
        ],
        clipPaths: {
          'asrMediaPath': '$oldRoot/originals/b.mp4',
          'visionMediaPath': '$oldRoot/originals/a.mp4',
          'mattingMediaPath': '$oldRoot/proxies/b-half.mkv',
        },
      );
      final dst = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(dst.dispose);
      expect(
        dst.restoreProjectJson(
          draft,
          findByHash: (hash, dir) {
            if (dir != 'originals') return null;
            if (hash == _hashA) return 'originals/a.mp4';
            if (hash == _hashB) return 'originals/b.mp4';
            return null;
          },
        ),
        isTrue,
      );
      final report = dst.lastMigrationReport!;
      expect(report.hadLegacyAbsolutePaths, isTrue);
      expect(report.migratedCount, greaterThanOrEqualTo(3));
      final clip = _clip({'professional': dst.professionalData});
      expect(clip['asrMediaPath'], '$newRoot/originals/b.mp4');
      expect(clip['visionMediaPath'], '$newRoot/originals/a.mp4');
      expect(clip['mattingMediaPath'], '$newRoot/proxies/b-half.mkv');
    });

    test('production desktop equivalent: neither previousProjectRoot nor findByHash', () {
      final draft = legacyDraft(
        media: [
          _media('mA', uri: '$oldRoot/originals/a.mp4', hash: _hashA).toJson(),
          _media('mB', uri: '$oldRoot/originals/b.mp4', hash: _hashB).toJson(),
        ],
        clipPaths: {
          'asrMediaPath': '/tmp/originals/old-container/projects/d1/originals/b.mp4',
          'visionMediaPath': '$oldRoot/originals/a.mp4',
          'mattingMediaPath': r'C:\old\projects\d1\proxies\b-half.mkv',
        },
      );
      final dst = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(dst.dispose);
      expect(dst.restoreProjectJson(draft), isTrue);
      // Media stays offline with its old absolute path (not relocated).
      expect(dst.media.every((e) => e.offline), isTrue);
      final report = dst.lastMigrationReport!;
      expect(report.hadLegacyAbsolutePaths, isTrue);
      expect(report.migratedCount, greaterThanOrEqualTo(3));
      final clip = _clip({'professional': dst.professionalData});
      expect(clip['asrMediaPath'], '$newRoot/originals/b.mp4');
      expect(clip['visionMediaPath'], '$newRoot/originals/a.mp4');
      expect(clip['mattingMediaPath'], '$newRoot/proxies/b-half.mkv');
      for (final k in _keys) {
        expect(clip[k] as String, isNot(contains('old-container')), reason: k);
      }
    });

    test('unmigratable foreign absolute path is removed', () {
      final draft = legacyDraft(
        media: [_media('mA', uri: '$oldRoot/originals/a.mp4').toJson()],
        clipPaths: {
          'asrMediaPath': '/other-machine/Downloads/x.mp4',
          'visionMediaPath': '$oldRoot/originals/a.mp4',
        },
      );
      final dst = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(dst.dispose);
      expect(dst.restoreProjectJson(draft), isTrue);
      final clip = _clip({'professional': dst.professionalData});
      expect(clip.containsKey('asrMediaPath'), isFalse);
      expect(clip['visionMediaPath'], '$newRoot/originals/a.mp4');
      expect(dst.lastMigrationReport!.hadLegacyAbsolutePaths, isTrue);
    });

    test('dirty relative paths are stripped on restore', () {
      final draft = legacyDraft(
        media: [_media('mA', uri: 'originals/a.mp4').toJson()],
        clipPaths: {
          'asrMediaPath': '../escape.mp4',
          'visionMediaPath': r'originals\a.mp4',
          'mattingMediaPath': 'originals/a.mp4',
        },
      );
      final dst = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(dst.dispose);
      expect(dst.restoreProjectJson(draft), isTrue);
      final clip = _clip({'professional': dst.professionalData});
      expect(clip.containsKey('asrMediaPath'), isFalse);
      expect(clip.containsKey('visionMediaPath'), isFalse);
      expect(clip['mattingMediaPath'], '$newRoot/originals/a.mp4');
    });

    test('legacy proxy remap uses relocated proxy uri', () {
      final entry = _media(
        'mA',
        uri: '$oldRoot/originals/a.mp4',
        proxies: [
          const ProxyArtifact(
            uri: '$oldRoot/proxies/a-half.mkv',
            sourceHash: _hashA,
            hash: _hashB,
            mode: ProxyMode.half,
            width: 640,
            height: 360,
          ),
        ],
      );
      final draft = legacyDraft(
        media: [entry.toJson()],
        clipPaths: {'mattingMediaPath': '$oldRoot/proxies/a-half.mkv'},
      );
      final dst = DesktopWorkbenchSession()..projectRoot = newRoot;
      addTearDown(dst.dispose);
      expect(
        dst.restoreProjectJson(draft, previousProjectRoot: oldRoot),
        isTrue,
      );
      final clip = _clip({'professional': dst.professionalData});
      expect(clip['mattingMediaPath'], '$newRoot/proxies/a-half.mkv');
    });
  });

  group('T3 no projectRoot backward compatibility', () {
    test('projectRoot null keeps AI paths as-is', () {
      final s = DesktopWorkbenchSession()..projectRoot = null;
      addTearDown(s.dispose);
      _setClipPaths(s, {
        'asrMediaPath': '/media/a.mp4',
        'visionMediaPath': '/media/a.mp4',
        'mattingMediaPath': '/media/a.mp4',
      });
      final clip = _clip(s.toProjectJson());
      for (final k in _keys) {
        expect(clip[k], '/media/a.mp4', reason: k);
      }
    });
  });

  group('T4 web logical relative paths', () {
    test('normalizes relative paths and strips absolute ones without projectRoot', () {
      final s = DesktopWorkbenchSession()..webLogicalRelativePaths = true;
      addTearDown(s.dispose);
      _setClipPaths(s, {
        'asrMediaPath': 'originals/a.mp4',
        'visionMediaPath': '/sandbox/projects/d1/originals/a.mp4',
        'mattingMediaPath': 'originals/../x.mp4',
      });
      final saved = s.toProjectJson();
      final clip = _clip(saved);
      expect(clip['asrMediaPath'], 'originals/a.mp4');
      expect(clip.containsKey('visionMediaPath'), isFalse);
      expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved), isEmpty);
    });
  });
}
