/// Versioned, deterministic, Web-safe draft persistence boundary.
library;

import 'dart:convert';

import 'creation_drafts.dart';

abstract interface class CreationDraftsStorage {
  Future<String?> read();
  Future<void> write(String json);
}

final class InMemoryDraftsStorage implements CreationDraftsStorage {
  InMemoryDraftsStorage([this.value]);
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String json) async {
    value = json;
  }
}

final class DraftsLoadResult {
  const DraftsLoadResult(this.drafts, {this.warning});
  final List<CreationDraft> drafts;
  final String? warning;
}

abstract final class CreationDraftsCodec {
  static String encode(List<CreationDraft> drafts) => jsonEncode({
    'schema': 1,
    'drafts': [
      for (final d in drafts)
        {
          'id': d.id,
          'title': d.title,
          'kind': d.kind.name,
          'updatedAt': d.updatedAt.toUtc().toIso8601String(),
          'prefabId': d.prefabId,
          'prefabLabel': d.prefabLabel,
          'project': d.project,
        },
    ],
  });

  static DraftsLoadResult decode(String? source) {
    if (source == null) return const DraftsLoadResult([]);
    try {
      final root = jsonDecode(source) as Map<String, dynamic>;
      if (root['schema'] != 1) throw const FormatException('Unknown schema');
      final drafts = <CreationDraft>[];
      final ids = <String>{};
      for (final row in root['drafts'] as List) {
        final d = row as Map<String, dynamic>;
        final id = d['id'] as String;
        if (id.isEmpty || !ids.add(id)) {
          throw const FormatException('Duplicate id');
        }
        drafts.add(
          CreationDraft(
            id: id,
            title: d['title'] as String,
            kind: CreationDraftKind.values.byName(d['kind'] as String),
            updatedAt: DateTime.parse(d['updatedAt'] as String),
            prefabId: d['prefabId'] as String?,
            prefabLabel: d['prefabLabel'] as String?,
            project: Map<String, dynamic>.from(d['project'] as Map? ?? {}),
          ),
        );
      }
      return DraftsLoadResult(drafts);
    } catch (_) {
      return const DraftsLoadResult([], warning: '草稿数据损坏或版本不受支持；未覆盖原存储。');
    }
  }
}
