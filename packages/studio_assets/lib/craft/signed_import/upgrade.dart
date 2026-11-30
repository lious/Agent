/// DEV pinned-upgrade diff of already-installed FilmCraft packs.
/// Not ProjectDocument persistence, not a CommandCoordinator apply,
/// and not a production FTS/RAG path.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'retrieve.dart';
import 'shelf.dart';
import 'strict_json.dart';

final class SkillPinnedRef {
  SkillPinnedRef({
    required this.skillId,
    required this.version,
    required this.contentHash,
  }) {
    requireId(skillId);
    requireId(version);
    requireThat(isHash(contentHash), 'HASH', 'contentHash');
  }

  final String skillId, version, contentHash;
}

final class SkillUpgradeDiff {
  SkillUpgradeDiff({
    required this.pinned,
    required this.candidateSkillId,
    required this.candidateVersion,
    required this.candidateContentHash,
    required this.requiresExplicitRecompile,
  }) : silentTimelineRewrite = false;

  final SkillPinnedRef pinned;
  final String candidateSkillId, candidateVersion, candidateContentHash;
  final bool requiresExplicitRecompile;
  final bool silentTimelineRewrite;
  bool get executionAuthority => false;
  bool get privilegeEnlarged => false;
  int get documentWrites => 0;
  bool get commandCoordinatorInvoked => false;
  final String inverseKind = 'restoreSnapshot';
}

SkillUpgradeDiff upgradeDiffFromIdentities({
  required SkillPinnedRef pinned,
  required String candidateSkillId,
  required String candidateVersion,
  required String candidateContentHash,
}) {
  requireId(candidateSkillId);
  requireId(candidateVersion);
  requireThat(isHash(candidateContentHash), 'HASH', 'contentHash');
  if (candidateSkillId != pinned.skillId) {
    throw StudioException('INVALID_ID', candidateSkillId);
  }
  return SkillUpgradeDiff(
    pinned: pinned,
    candidateSkillId: candidateSkillId,
    candidateVersion: candidateVersion,
    candidateContentHash: candidateContentHash,
    requiresExplicitRecompile:
        candidateContentHash != pinned.contentHash ||
        candidateVersion != pinned.version,
  );
}

/// Identity of an installed candidate after namespace and hash checks.
({String skillId, String version, String contentHash})?
installedUpgradeIdentity(
  SkillShelf shelf,
  String contentHash,
  Map<String, Object?> namespace,
) {
  final record = shelf.findByContentHash(contentHash);
  if (record == null) return null;
  if (namespace['appId'] != record.namespace['appId'] ||
      namespace['tenantId'] != record.namespace['tenantId'] ||
      namespace['workspaceId'] != record.namespace['workspaceId']) {
    importFailure('SCOPE', 'namespace');
  }
  final bytes = shelf.envelopeBytes(record.installId);
  if (bytes == null) importFailure('HASH', 'envelope');
  final film = decodeInstalledFilm(record, bytes);
  if (film == null) importFailure('HASH', 'contentHash');
  return (
    skillId: record.skillId,
    version: record.version,
    contentHash: record.contentHash,
  );
}
