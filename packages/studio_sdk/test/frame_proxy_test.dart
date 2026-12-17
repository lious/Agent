import 'dart:io';

import 'package:test/test.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/studio_sdk.dart';

import 'multi_move_fixture.dart';

void main() {
  test('rgba128-pts-v1 FrameProxy generation path is removed', () {
    final lib = multiMoveMediaLibraryPath() ??
        Platform.environment['STUDIO_MEDIA_LIBRARY'];
    expect(lib, isNotNull);
    final media = NativeMedia.open(lib!, Namespace('proxy', 'test', 'local'));
    addTearDown(media.close);
    expect(media.capabilities.containsKey('rgba128PtsProxyV1'), isFalse);
    expect(
      () => (media as dynamic).buildPreviewProxyAsync(
        File(Platform.environment['STUDIO_TEST_VIDEO']!),
        File('${Directory.systemTemp.path}/gone.rgba'),
      ),
      throwsA(anything),
    );
  });
}
