import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:studio_demo/creation_drafts_file_storage.dart';

import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_drafts_storage.dart';

void main() {
  test('desktop delegate persists across instances/restart', () async {
    final dir = await Directory.systemTemp.createTemp('studio-drafts-test-');
    try {
      final drafts = CreationDraftsController(seed: []);
      drafts.create(title: '本地恢复');
      final json = CreationDraftsCodec.encode(drafts.drafts);
      await FileCreationDraftsStorage('${dir.path}/data/drafts.json')
          .write(json);
      final restart = FileCreationDraftsStorage('${dir.path}/data/drafts.json');
      final loaded = CreationDraftsCodec.decode(await restart.read());
      expect(loaded.drafts.single.title, '本地恢复');
      expect(CreationDraftsCodec.encode(loaded.drafts), json);
      drafts.dispose();
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
