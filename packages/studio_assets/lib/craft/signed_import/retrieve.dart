/// DEV shelf retrieve. Not a production FTS/RAG path and not a model tool.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'shelf.dart';
import 'strict_json.dart';

const retrieveSummaryBudgetBytes = 1200;

final class SkillRetrieveQuery {
  SkillRetrieveQuery({this.text = '', List<String> tags = const []})
    : tags = List.unmodifiable(tags) {
    requireThat(text.length <= 256 && tags.length <= 8, 'LIMIT', 'query');
    requireThat(tags.every((t) => t.length <= 128), 'LIMIT', 'queryTag');
  }

  final String text;
  final List<String> tags;
  bool get isEmpty => text.isEmpty && tags.isEmpty;
}

final class SkillKnowledgeHit {
  SkillKnowledgeHit({
    required this.skillId,
    required this.version,
    required this.contentHash,
    required this.title,
    required this.tags,
    required this.narrativeUses,
    required this.counterExamples,
    required this.requiredTools,
    this.identityOnly = false,
  });

  final String skillId, version, contentHash, title;
  final List<String> tags, narrativeUses, counterExamples, requiredTools;
  final bool identityOnly;
  bool get executionAuthority => false;
  bool get privilegeEnlarged => false;
  int get documentWrites => 0;

  Map<String, Object?> toSummary() => identityOnly
      ? {'skillId': skillId, 'version': version, 'contentHash': contentHash}
      : {
          'skillId': skillId,
          'version': version,
          'contentHash': contentHash,
          'title': title,
          'tags': tags,
          'narrativeUses': narrativeUses,
          'counterExamples': counterExamples,
        };
}

int retrieveScore(SkillRetrieveQuery query, SkillKnowledgeHit hit) {
  if (query.tags.isNotEmpty && !query.tags.every(hit.tags.contains)) {
    return -1;
  }
  var score = 0;
  for (final tag in query.tags) {
    if (hit.tags.contains(tag)) score += 2;
  }
  if (query.text.isNotEmpty) {
    var found = false;
    if (hit.title.contains(query.text)) {
      score += 1;
      found = true;
    }
    if (hit.skillId.contains(query.text) ||
        hit.tags.any((t) => t.contains(query.text)) ||
        hit.narrativeUses.any((t) => t.contains(query.text)) ||
        hit.counterExamples.any((t) => t.contains(query.text))) {
      score += 1;
      found = true;
    }
    if (!found) return -1;
  }
  return score;
}

int compareHits(
  SkillKnowledgeHit a,
  SkillKnowledgeHit b,
  int scoreA,
  int scoreB,
) {
  final byScore = scoreB.compareTo(scoreA);
  if (byScore != 0) return byScore;
  final byId = a.skillId.compareTo(b.skillId);
  if (byId != 0) return byId;
  final byVersion = a.version.compareTo(b.version);
  if (byVersion != 0) return byVersion;
  return a.contentHash.compareTo(b.contentHash);
}

List<SkillKnowledgeHit> boundRetrieveHits(
  List<(int, SkillKnowledgeHit)> ranked,
) {
  ranked = [...ranked]..sort((a, b) => compareHits(a.$2, b.$2, a.$1, b.$1));
  final chosen = <SkillKnowledgeHit>[];
  for (final entry in ranked.take(3)) {
    final next = [...chosen, entry.$2];
    final encoded = utf8.encode(
      jsonEncode([for (final h in next) h.toSummary()]),
    );
    if (encoded.length <= retrieveSummaryBudgetBytes) {
      chosen.add(entry.$2);
      continue;
    }
    if (chosen.isEmpty) {
      final identity = SkillKnowledgeHit(
        skillId: entry.$2.skillId,
        version: entry.$2.version,
        contentHash: entry.$2.contentHash,
        title: entry.$2.title,
        tags: entry.$2.tags,
        narrativeUses: entry.$2.narrativeUses,
        counterExamples: entry.$2.counterExamples,
        requiredTools: entry.$2.requiredTools,
        identityOnly: true,
      );
      final only = utf8.encode(jsonEncode([identity.toSummary()]));
      if (only.length <= retrieveSummaryBudgetBytes) chosen.add(identity);
    }
    break;
  }
  return List.unmodifiable(chosen);
}

List<String> _strings(Object? raw, int maxItems, int maxLen) {
  final list = array(raw, maxItems);
  requireThat(list.every((e) => e is String && (e).length <= maxLen), 'SCHEMA');
  return [for (final e in list) e as String];
}

/// Re-reads already-installed envelope bytes. Hash/parse failure returns null.
Map<String, dynamic>? decodeInstalledFilm(
  SkillShelfRecord record,
  Uint8List bytes,
) {
  try {
    requireThat(digest(bytes) == record.envelopeSha256, 'HASH', 'envelope');
    final envelope = object(strictJson(bytes, 4194304));
    final body = strictBase64(envelope['payload'], 2097152);
    final payload = object(strictJson(body, 2097152));
    Uint8List? filmBytes;
    for (final v in array(payload['files'], 3, 3)) {
      final f = object(v);
      if (f['path'] != 'film-skill.json') continue;
      final data = strictBase64(f['data'], 1048576);
      requireThat(digest(data) == f['sha256'], 'HASH', 'film');
      filmBytes = data;
    }
    requireThat(filmBytes != null, 'SCHEMA', 'film');
    requireThat(
      digest(filmBytes!) == record.contentHash,
      'HASH',
      'contentHash',
    );
    final film = object(strictJson(filmBytes, 1048576));
    requireThat(
      film['id'] == record.skillId && film['version'] == record.version,
      'SCHEMA',
      'identity',
    );
    return film;
  } on StudioException {
    return null;
  }
}

SkillKnowledgeHit? decodeInstalledKnowledge(
  SkillShelfRecord record,
  Uint8List bytes,
) {
  final film = decodeInstalledFilm(record, bytes);
  if (film == null) return null;
  try {
    requireThat(film['title'] is String, 'SCHEMA', 'identity');
    return SkillKnowledgeHit(
      skillId: film['id'] as String,
      version: film['version'] as String,
      contentHash: record.contentHash,
      title: film['title'] as String,
      tags: _strings(film['tags'], 128, 128),
      narrativeUses: _strings(film['narrativeUses'], 64, 2048),
      counterExamples: _strings(film['counterExamples'], 64, 2048),
      requiredTools: _strings(film['requiredTools'], 16, 128),
    );
  } on StudioException {
    return null;
  }
}
