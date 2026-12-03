import 'dart:io';

import 'package:studio_editor_ui/creation_drafts_storage.dart';

/// Desktop-only delegate. Editor UI never imports this library.
final class FileCreationDraftsStorage implements CreationDraftsStorage {
  FileCreationDraftsStorage(this.path);
  final String path;
  @override
  Future<String?> read() async {
    final file = File(path);
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String json) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    final pending = File('$path.pending');
    await pending.writeAsString(json, flush: true);
    await pending.rename(path);
  }
}
