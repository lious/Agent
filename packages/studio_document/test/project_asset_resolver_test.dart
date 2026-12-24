import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

void main() {
  const resolver = ProjectAssetResolver();

  group('ProjectAssetResolver.normalizeRelative', () {
    test('accepts valid relative POSIX paths', () {
      expect(
        resolver.normalizeRelative('originals/abc123.mp4'),
        'originals/abc123.mp4',
      );
      expect(
        resolver.normalizeRelative('proxies/abc123-half.mkv'),
        'proxies/abc123-half.mkv',
      );
      expect(
        resolver.normalizeRelative('captions/main.srt'),
        'captions/main.srt',
      );
      expect(
        resolver.normalizeRelative('fonts/DejaVuSans.ttf'),
        'fonts/DejaVuSans.ttf',
      );
      expect(
        resolver.normalizeRelative(
          'assets/lut/warm.cube',
          requireAllowedDirectory: true,
        ),
        'assets/lut/warm.cube',
      );
    });

    test('rejects parent directory traversal with ASSET_PATH_TRAVERSAL', () {
      for (final bad in const ['../x', 'originals/../x', 'a/b/../../c', '..']) {
        expect(
          () => resolver.normalizeRelative(bad),
          throwsA(
            isA<ProjectAssetPathException>().having(
              (e) => e.code,
              'code',
              ProjectAssetPathErrorCode.traversal,
            ),
          ),
          reason: 'Expected traversal error for "$bad"',
        );
      }
    });

    test('rejects absolute paths, drive letters, UNC and file:// with ASSET_PATH_ABSOLUTE', () {
      for (final bad in const [
        '/abs/media.mp4',
        r'C:\Projects\demo\master.mp4',
        'C:/Projects/demo/master.mp4',
        r'\\srv\share\media.mp4',
        'file:///tmp/media.mp4',
      ]) {
        expect(
          () => resolver.normalizeRelative(bad),
          throwsA(
            isA<ProjectAssetPathException>().having(
              (e) => e.code,
              'code',
              ProjectAssetPathErrorCode.absolute,
            ),
          ),
          reason: 'Expected absolute error for "$bad"',
        );
      }
    });

    test('rejects backslashes, empty segments, NUL, dot segments and unknown dirs with ASSET_PATH_INVALID', () {
      for (final bad in const [
        '',
        '   ',
        r'originals\clip.mp4',
        'originals//clip.mp4',
        'originals/clip.mp4/',
        './originals/clip.mp4',
        'originals/./clip.mp4',
        'originals/clip\u0000.mp4',
      ]) {
        expect(
          () => resolver.normalizeRelative(bad),
          throwsA(
            isA<ProjectAssetPathException>().having(
              (e) => e.code,
              'code',
              ProjectAssetPathErrorCode.invalid,
            ),
          ),
          reason: 'Expected invalid error for "$bad"',
        );
      }
      expect(
        () => resolver.normalizeRelative(
          'unknown_dir/clip.mp4',
          requireAllowedDirectory: true,
        ),
        throwsA(
          isA<ProjectAssetPathException>().having(
            (e) => e.code,
            'code',
            ProjectAssetPathErrorCode.invalid,
          ),
        ),
      );
    });
  });

  group('ProjectAssetResolver.toRelative and resolve', () {
    test('converts paths under POSIX and Windows projectRoot to relative POSIX paths', () {
      expect(
        resolver.toRelative(
          '/var/sandbox/A/projects/d1/originals/clip.mp4',
          projectRoot: '/var/sandbox/A/projects/d1',
        ),
        'originals/clip.mp4',
      );
      expect(
        resolver.toRelative(
          'file:///var/sandbox/A/projects/d1/captions/main.srt',
          projectRoot: '/var/sandbox/A/projects/d1/',
        ),
        'captions/main.srt',
      );
      expect(
        resolver.toRelative(
          r'C:\Users\demo\projects\d1\fonts\DejaVuSans.ttf',
          projectRoot: r'C:\Users\demo\projects\d1',
        ),
        'fonts/DejaVuSans.ttf',
      );
      expect(
        resolver.toRelative(
          'proxies/abc-half.mkv',
          projectRoot: '/var/sandbox/A/projects/d1',
        ),
        'proxies/abc-half.mkv',
      );
    });

    test('rejects paths outside projectRoot', () {
      expect(
        () => resolver.toRelative(
          '/var/other/originals/clip.mp4',
          projectRoot: '/var/sandbox/A/projects/d1',
        ),
        throwsA(
          isA<ProjectAssetPathException>().having(
            (e) => e.code,
            'code',
            ProjectAssetPathErrorCode.absolute,
          ),
        ),
      );
    });

    test('resolves relative POSIX paths against current projectRoot', () {
      expect(
        resolver.resolve(
          'originals/clip.mp4',
          projectRoot: '/var/sandbox/B/projects/d1',
        ),
        '/var/sandbox/B/projects/d1/originals/clip.mp4',
      );
      expect(
        resolver.resolve(
          'originals/clip.mp4',
          projectRoot: '/var/sandbox/B/projects/d1/',
        ),
        '/var/sandbox/B/projects/d1/originals/clip.mp4',
      );
    });
  });

  group('ProjectAssetResolver.classifyLegacy and tryExtractLegacyRelative', () {
    test('classifies legacy path kinds accurately', () {
      expect(
        resolver.classifyLegacy('originals/a.mp4'),
        LegacyAssetPathKind.relative,
      );
      expect(
        resolver.classifyLegacy('/tmp/a.mp4'),
        LegacyAssetPathKind.posixAbsolute,
      );
      expect(
        resolver.classifyLegacy(r'C:\demo\a.mp4'),
        LegacyAssetPathKind.windowsDrive,
      );
      expect(
        resolver.classifyLegacy(r'\\server\share\a.mp4'),
        LegacyAssetPathKind.windowsUnc,
      );
      expect(
        resolver.classifyLegacy('file:///tmp/a.mp4'),
        LegacyAssetPathKind.fileUri,
      );
    });

    test('extracts relative path from previousProjectRoot', () {
      expect(
        resolver.tryExtractLegacyRelative(
          '/old/container/uuid-1/projects/d1/originals/clip.mp4',
          previousProjectRoot: '/old/container/uuid-1/projects/d1',
        ),
        'originals/clip.mp4',
      );
      expect(
        resolver.tryExtractLegacyRelative(
          '/unrelated/path/clip.mp4',
          previousProjectRoot: '/old/container/uuid-1/projects/d1',
        ),
        isNull,
      );
    });
  });

  group('ProjectAssetResolver.scanProjectJsonForAbsolutePaths', () {
    test('passes clean relative project JSON and flags any absolute/traversal URI', () {
      final clean = <String, dynamic>{
        'media': [
          {
            'id': 'm1',
            'uri': 'originals/abc.mp4',
            'proxies': [
              {'uri': 'proxies/abc-half.mkv'},
            ],
          },
        ],
        'captionSidecars': [
          {'id': 'cap1', 'uri': 'captions/main.srt'},
        ],
        'fontRefUris': {'font-main': 'fonts/DejaVuSans.ttf'},
      };
      expect(
        ProjectAssetResolver.scanProjectJsonForAbsolutePaths(clean),
        isEmpty,
      );

      final dirty = <String, dynamic>{
        'media': [
          {
            'id': 'm1',
            'uri': '/abs/originals/abc.mp4',
            'proxies': [
              {'uri': r'C:\cache\proxies\abc-half.mkv'},
            ],
          },
        ],
        'captionSidecars': [
          {'id': 'cap1', 'uri': '../escape.srt'},
        ],
        'fontRefUris': {'font-main': 'file:///usr/share/fonts/DejaVuSans.ttf'},
      };
      final violations = ProjectAssetResolver.scanProjectJsonForAbsolutePaths(
        dirty,
      );
      expect(violations, hasLength(4));
    });
  });
}
