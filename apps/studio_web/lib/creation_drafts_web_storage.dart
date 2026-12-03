import 'package:studio_editor_ui/creation_drafts_storage.dart';

/// Injectable synchronous browser key-value boundary; no platform IO imports.
final class WebCreationDraftsStorage implements CreationDraftsStorage {
  WebCreationDraftsStorage({
    required this.getItem,
    required this.setItem,
    this.key = 'studio.creation-drafts.v1',
  });
  final String? Function(String key) getItem;
  final void Function(String key, String value) setItem;
  final String key;
  @override
  Future<String?> read() async => getItem(key);
  @override
  Future<void> write(String json) async => setItem(key, json);
}
