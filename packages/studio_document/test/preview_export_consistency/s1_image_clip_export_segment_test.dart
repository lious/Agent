import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// Task 7 S1: export segment admission for image Asset clips (streamId=null).
/// Does not claim product preview/export consistency.
void main() {
  test(
    'admitImageAssetExportSource accepts kind=image with null streamId',
    () {
      admitImageAssetExportSource(
        {'kind': 'image', 'streams': []},
        {'id': 'asset-1', 'streamId': null},
      );
    },
  );

  test(
    'admitImageAssetExportSource refuses a non-null streamId with '
    'SOURCE_STREAM_MISMATCH',
    () {
      expect(
        () => admitImageAssetExportSource(
          {'kind': 'image', 'streams': []},
          {'id': 'asset-1', 'streamId': 'stream-0'},
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'SOURCE_STREAM_MISMATCH',
          ),
        ),
      );
    },
  );

  test('exportAssetIsStillImage is true only for kind=image', () {
    expect(exportAssetIsStillImage({'kind': 'image'}), isTrue);
    expect(exportAssetIsStillImage({'kind': 'video'}), isFalse);
    expect(exportAssetIsStillImage({'kind': 'audio'}), isFalse);
  });
}
