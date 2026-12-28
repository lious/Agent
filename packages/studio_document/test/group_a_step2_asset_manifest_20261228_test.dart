import 'package:studio_document/project_asset_resolver.dart';
import 'package:test/test.dart';

void main() {
  group('Group A Step 2 (T13/T14): Unified asset field manifest & scanner', () {
    test('visitKnownAssetFields visits all 6 known resource fields and rewrites them', () {
      final project = <String, dynamic>{
        'media': [
          {
            'id': 'm1',
            'name': '/not/a/resource/clip_name',
            'uri': '/abs/orig.mp4',
            'source': {'uri': '/abs/nested.mp4'},
            'proxies': [
              {'uri': '/abs/proxy.mkv'},
            ],
          },
        ],
        'captionSidecars': [
          {'id': 'c1', 'uri': '/abs/sub.srt', 'text': '/usr/local/not_a_path'},
        ],
        'fontRefUris': {
          'noto': '/abs/NotoSans.ttf',
        },
        'clips': [
          {'id': 'clip-1', 'label': '/Users/alice/My Video Name'},
        ],
        'professional': {
          'nleDocument': {
            'blobs': [
              {'id': 'b1', 'packagePath': '/abs/blob.bin'},
            ],
          },
        },
      };

      final visited = <String, ProjectAssetFieldKind>{};
      ProjectAssetResolver.visitKnownAssetFields(project, (entry) {
        visited[entry.fieldPath] = entry.kind;
        entry.writeValue('originals/rewritten_${visited.length}.bin');
      });

      expect(visited, {
        'media[0].uri': ProjectAssetFieldKind.mediaOriginal,
        'media[0].source.uri': ProjectAssetFieldKind.mediaNestedSource,
        'media[0].proxies[0].uri': ProjectAssetFieldKind.mediaProxy,
        'captionSidecars[0].uri': ProjectAssetFieldKind.captionSidecar,
        'fontRefUris.noto': ProjectAssetFieldKind.fontRef,
        'professional.nleDocument.blobs[0].packagePath':
            ProjectAssetFieldKind.professionalBlobPackagePath,
      });

      expect((project['media'] as List).first['name'], '/not/a/resource/clip_name');
      expect((project['clips'] as List).first['label'], '/Users/alice/My Video Name');
      expect(
        (project['captionSidecars'] as List).first['text'],
        '/usr/local/not_a_path',
      );
      expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(project), isEmpty);
    });

    test('scanner reports suspected absolute paths inside professional without flagging plain text', () {
      final project = <String, dynamic>{
        'media': [
          {'id': 'm1', 'uri': 'originals/a.mp4', 'source': {'uri': 'originals/a.mp4'}},
        ],
        'clips': [
          {'id': 'clip-1', 'label': '/Users/alice/Scene 1'},
        ],
        'professional': {
          'nleDocument': {
            'blobs': [
              {'id': 'b1', 'packagePath': 'assets/blob1.bin'},
            ],
          },
          'customPlugin': {
            'externalLutPath': '/Users/alice/luts/custom.cube',
            'label': '/Users/alice/should-ignore-label',
            'cubeText': '# /Users/alice/comment in cube',
          },
        },
      };

      final violations = ProjectAssetResolver.scanProjectJsonForAbsolutePaths(project);
      expect(violations.length, 1);
      expect(violations.first.fieldPath, 'professional.customPlugin.externalLutPath');
      expect(violations.first.code, ProjectAssetPathErrorCode.suspectAbsolute);
    });
  });
}
