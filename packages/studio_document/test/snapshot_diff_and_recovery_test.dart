import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

ProjectSnapshotRecord snapshot({
  String snapshotId = 'snap-base',
  String projectId = 'proj-main',
  int revision = 1,
  int createdAtMs = 1_700_000_000_000,
  String label = 'baseline',
  String? parentSnapshotId,
  List<SnapshotClip>? clips,
  List<SnapshotCaption>? captions,
  List<SnapshotMarker>? markers,
  List<SnapshotTrack>? tracks,
  Map<String, Object?> metadata = const {},
}) => ProjectSnapshotRecord(
  snapshotId: snapshotId,
  projectId: projectId,
  revision: revision,
  createdAtMs: createdAtMs,
  label: label,
  parentSnapshotId: parentSnapshotId,
  clips:
      clips ??
      [
        SnapshotClip(
          id: 'clip-a',
          trackId: 'track-v',
          startMs: 0,
          durationMs: 1000,
          name: 'A',
          sourceId: 'src-a',
        ),
        SnapshotClip(
          id: 'clip-b',
          trackId: 'track-v',
          startMs: 1000,
          durationMs: 2000,
          name: 'B',
        ),
      ],
  captions:
      captions ??
      [
        SnapshotCaption(
          id: 'cap-a',
          startMs: 0,
          endMs: 800,
          text: 'Hello',
          trackId: 'track-c',
          language: 'en',
        ),
      ],
  markers:
      markers ??
      [SnapshotMarker(id: 'mk-a', timeMs: 400, name: 'Beat', color: '#ff0')],
  tracks:
      tracks ??
      [
        SnapshotTrack(id: 'track-v', name: 'Video', type: 'video', index: 0),
        SnapshotTrack(
          id: 'track-c',
          name: 'Captions',
          type: 'caption',
          index: 1,
        ),
      ],
  metadata: metadata.isEmpty ? const {'title': 'Demo', 'fps': 30} : metadata,
);

Map<String, Object?> journalEntry({
  required String entryId,
  required int sequence,
  required int savedAtMs,
  required ProjectSnapshotRecord record,
  String? hashValue,
  String hashField = 'contentHash',
}) => encodeAutosaveJournalEntry(
  entryId: entryId,
  sequence: sequence,
  savedAtMs: savedAtMs,
  snapshot: record,
  hashField: hashField,
  hashValue: hashValue,
);

Matcher throwsCode(String code) => throwsA(
  isA<SnapshotRecoveryException>().having((error) => error.code, 'code', code),
);

void expectCanonicalRoundtrip<T>(
  T original,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) hashOf,
  Map<String, Object?> Function(T value) toJson,
) {
  final restored = fromJson(toJson(original));
  expect(hashOf(restored), hashOf(original));
  expect(canonicalize(toJson(restored)), canonicalize(toJson(original)));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
}

void main() {
  group('ProjectSnapshotRecord', () {
    test('constructs a hashed record and sorts entities by id', () {
      final record = snapshot(
        clips: [
          SnapshotClip(
            id: 'clip-b',
            trackId: 'track-v',
            startMs: 10,
            durationMs: 10,
          ),
          SnapshotClip(
            id: 'clip-a',
            trackId: 'track-v',
            startMs: 0,
            durationMs: 10,
          ),
        ],
      );
      expect(record.clips.map((item) => item.id), ['clip-a', 'clip-b']);
      expect(record.version, record.revision);
      expect(record.contentHash, startsWith('sha256:'));
      expect(record.canonicalHash, startsWith('sha256:'));
      expect(record.contentHash, isNot(record.canonicalHash));
      record.verify(storedContentHash: record.contentHash);
    });

    test('canonical JSON roundtrip and hash are key-order independent', () {
      final record = snapshot(parentSnapshotId: 'snap-prev');
      expectCanonicalRoundtrip(
        record,
        ProjectSnapshotRecord.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
      expect(
        ProjectSnapshotRecord.fromJson(
          jsonDecode(record.canonicalJson) as Map<String, dynamic>,
        ).canonicalHash,
        record.canonicalHash,
      );
    });

    test('accepts version as an alias of revision', () {
      final json = snapshot(revision: 4).toJson()..remove('revision');
      json['version'] = 4;
      final restored = ProjectSnapshotRecord.fromJson(json);
      expect(restored.revision, 4);
      expect(restored.contentHash, snapshot(revision: 4).contentHash);
    });

    test('verify rejects a tampered contentHash', () {
      final record = snapshot();
      final tampered = record.toJson();
      tampered['contentHash'] = 'sha256:0000000000000000000000000000000000000000000000000000000000000000';
      expect(
        () => ProjectSnapshotRecord.fromJson(tampered),
        throwsCode(SnapshotRecoveryCodes.hashMismatch),
      );
    });

    test('rejects illegal identity and ranges', () {
      expect(
        () => snapshot(snapshotId: ''),
        throwsCode(SnapshotRecoveryCodes.invalidId),
      );
      expect(
        () => snapshot(revision: -1),
        throwsCode(SnapshotRecoveryCodes.invalidRevision),
      );
      expect(
        () => snapshot(createdAtMs: -5),
        throwsCode(SnapshotRecoveryCodes.invalidTimestamp),
      );
      expect(
        () => SnapshotClip(
          id: 'clip-x',
          trackId: 'track-v',
          startMs: -1,
          durationMs: 10,
        ),
        throwsCode(SnapshotRecoveryCodes.invalidRange),
      );
      expect(
        () => SnapshotCaption(id: 'cap-x', startMs: 20, endMs: 10, text: 'x'),
        throwsCode(SnapshotRecoveryCodes.invalidRange),
      );
    });

    test('rejects duplicate entity ids inside a domain', () {
      expect(
        () => snapshot(
          clips: [
            SnapshotClip(
              id: 'clip-a',
              trackId: 'track-v',
              startMs: 0,
              durationMs: 10,
            ),
            SnapshotClip(
              id: 'clip-a',
              trackId: 'track-v',
              startMs: 10,
              durationMs: 10,
            ),
          ],
        ),
        throwsCode(SnapshotRecoveryCodes.duplicateId),
      );
    });
  });

  group('ProjectSnapshotDiffEngine', () {
    const engine = ProjectSnapshotDiffEngine();

    test('identical snapshots produce a zero-diff report', () {
      final base = snapshot();
      final target = snapshot();
      final diff = engine.diff(base, target);
      expect(diff.isIdentical, isTrue);
      expect(diff.hasChanges, isFalse);
      expect(diff.affectedIds, isEmpty);
      expect(diff.stats.totalChanges, 0);
      expect(diff.stats.added, 0);
      expect(diff.stats.removed, 0);
      expect(diff.stats.modified, 0);
      for (final domain in SnapshotDiffDomains.all) {
        expect(diff.domain(domain).hasChanges, isFalse);
        expect(diff.stats.byDomain[domain], {
          'added': 0,
          'removed': 0,
          'modified': 0,
        });
      }
    });

    test('detects add, remove and modify across all five domains', () {
      final base = snapshot();
      final target = snapshot(
        snapshotId: 'snap-target',
        revision: 2,
        clips: [
          SnapshotClip(
            id: 'clip-b',
            trackId: 'track-v',
            startMs: 1200,
            durationMs: 2000,
            name: 'B-edited',
          ),
          SnapshotClip(
            id: 'clip-c',
            trackId: 'track-v',
            startMs: 4000,
            durationMs: 500,
            name: 'C',
          ),
        ],
        captions: [
          SnapshotCaption(
            id: 'cap-a',
            startMs: 0,
            endMs: 800,
            text: 'Hello world',
            trackId: 'track-c',
            language: 'en',
            userEdited: true,
          ),
        ],
        markers: [
          SnapshotMarker(id: 'mk-b', timeMs: 900, name: 'New', color: '#0f0'),
        ],
        tracks: [
          SnapshotTrack(id: 'track-v', name: 'Video', type: 'video', index: 0),
          SnapshotTrack(
            id: 'track-a',
            name: 'Audio',
            type: 'audio',
            index: 2,
            muted: true,
          ),
        ],
        metadata: const {'title': 'Demo 2', 'fps': 30, 'author': 'editor'},
      );

      final diff = engine.diff(base, target);
      expect(diff.isIdentical, isFalse);
      expect(diff.hasChanges, isTrue);
      expect(diff.baseSnapshotId, 'snap-base');
      expect(diff.targetSnapshotId, 'snap-target');

      expect(diff.clips.removed.map((item) => item.id), ['clip-a']);
      expect(diff.clips.added.map((item) => item.id), ['clip-c']);
      expect(diff.clips.modified, hasLength(1));
      expect(diff.clips.modified.single.id, 'clip-b');
      expect(
        diff.clips.modified.single.changedFields,
        containsAll(['startMs', 'name']),
      );
      expect(
        diff.clips.modified.single.fieldChanges
            .firstWhere((change) => change.field == 'startMs')
            .before,
        1000,
      );
      expect(
        diff.clips.modified.single.fieldChanges
            .firstWhere((change) => change.field == 'startMs')
            .after,
        1200,
      );

      expect(
        diff.captions.modified.single.changedFields,
        containsAll(['text', 'userEdited']),
      );
      expect(diff.markers.removed.map((item) => item.id), ['mk-a']);
      expect(diff.markers.added.map((item) => item.id), ['mk-b']);
      expect(diff.tracks.removed.map((item) => item.id), ['track-c']);
      expect(diff.tracks.added.map((item) => item.id), ['track-a']);

      expect(diff.metadata.added.map((item) => item.id), ['author']);
      expect(diff.metadata.modified.single.id, 'title');
      expect(diff.metadata.modified.single.changedFields, ['value']);
      expect(diff.metadata.modified.single.fieldChanges.single.before, 'Demo');
      expect(diff.metadata.modified.single.fieldChanges.single.after, 'Demo 2');
      expect(diff.metadata.removed, isEmpty);

      expect(diff.affectedIds, [
        'author',
        'cap-a',
        'clip-a',
        'clip-b',
        'clip-c',
        'mk-a',
        'mk-b',
        'title',
        'track-a',
        'track-c',
      ]);
      expect(diff.stats.added, 4); // clip-c, mk-b, track-a, author
      expect(diff.stats.removed, 3); // clip-a, mk-a, track-c
      expect(diff.stats.modified, 3); // clip-b, cap-a, title
      expect(diff.stats.byDomain[SnapshotDiffDomains.clips], {
        'added': 1,
        'removed': 1,
        'modified': 1,
      });
    });

    test('lists added, removed and modified ids in deterministic order', () {
      final base = snapshot(
        clips: [
          SnapshotClip(id: 'clip-c', trackId: 't', startMs: 0, durationMs: 1),
          SnapshotClip(id: 'clip-a', trackId: 't', startMs: 0, durationMs: 1),
          SnapshotClip(id: 'clip-m', trackId: 't', startMs: 0, durationMs: 1),
        ],
        captions: const [],
        markers: const [],
        tracks: const [],
        metadata: const {},
      );
      final target = snapshot(
        snapshotId: 'snap-2',
        clips: [
          SnapshotClip(id: 'clip-z', trackId: 't', startMs: 0, durationMs: 1),
          SnapshotClip(id: 'clip-b', trackId: 't', startMs: 0, durationMs: 1),
          SnapshotClip(id: 'clip-m', trackId: 't', startMs: 5, durationMs: 1),
        ],
        captions: const [],
        markers: const [],
        tracks: const [],
        metadata: const {},
      );
      final diff = engine.diff(base, target);
      expect(diff.clips.added.map((item) => item.id), ['clip-b', 'clip-z']);
      expect(diff.clips.removed.map((item) => item.id), ['clip-a', 'clip-c']);
      expect(diff.clips.modified.map((item) => item.id), ['clip-m']);
      expect(diff.clips.affectedIds, [
        'clip-a',
        'clip-b',
        'clip-c',
        'clip-m',
        'clip-z',
      ]);
    });

    test('diff report canonical JSON roundtrip keeps the hash stable', () {
      final diff = engine.diff(
        snapshot(),
        snapshot(
          snapshotId: 'snap-2',
          clips: [
            SnapshotClip(
              id: 'clip-a',
              trackId: 'track-v',
              startMs: 0,
              durationMs: 1500,
              name: 'A',
              sourceId: 'src-a',
            ),
          ],
        ),
      );
      expect(diff.hasChanges, isTrue);
      expectCanonicalRoundtrip(
        diff,
        ProjectSnapshotDiff.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('CrashRecoveryPlanner', () {
    const planner = CrashRecoveryPlanner();

    test(
      'classifies mixed journal entries and selects the latest valid point',
      () {
        final older = snapshot(
          snapshotId: 'snap-1',
          revision: 1,
          createdAtMs: 100,
        );
        final newer = snapshot(
          snapshotId: 'snap-3',
          revision: 3,
          createdAtMs: 300,
        );
        final newestSameSeq = snapshot(
          snapshotId: 'snap-4',
          revision: 4,
          createdAtMs: 400,
        );
        final dirty = snapshot(
          snapshotId: 'snap-dirty',
          revision: 9,
          createdAtMs: 900,
          clips: [
            SnapshotClip(
              id: 'clip-dirty',
              trackId: 'track-v',
              startMs: 0,
              durationMs: 100,
              name: 'unsaved',
            ),
          ],
        );

        final validOlder = journalEntry(
          entryId: 'e1',
          sequence: 1,
          savedAtMs: 100,
          record: older,
        );
        final validMid = journalEntry(
          entryId: 'e3',
          sequence: 3,
          savedAtMs: 300,
          record: newer,
        );
        final validLatest = journalEntry(
          entryId: 'e3b',
          sequence: 3,
          savedAtMs: 350,
          record: newestSameSeq,
        );

        final truncatedJson = '{"entryId":"e2","sequence":2,"snapshot":{';
        final hashTampered = journalEntry(
          entryId: 'e4',
          sequence: 4,
          savedAtMs: 400,
          record: newer,
          hashValue: 'sha256:ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff',
        );
        final missingSnapshot = {
          'entryId': 'e0',
          'sequence': 0,
          'savedAtMs': 50,
        };
        final negativeSequence = journalEntry(
          entryId: 'e-bad-seq',
          sequence: 0,
          savedAtMs: 10,
          record: older,
        )..['sequence'] = -8;
        final illegalTimestamp = journalEntry(
          entryId: 'e-bad-time',
          sequence: 8,
          savedAtMs: 10,
          record: older,
        )..['savedAtMs'] = -1;
        final malformedJson = '{"entryId":"e-x", sequence: true}';

        final plan = planner.plan(
          journal: [
            validMid,
            truncatedJson,
            validOlder,
            hashTampered,
            missingSnapshot,
            negativeSequence,
            illegalTimestamp,
            malformedJson,
            jsonEncode(validLatest),
          ],
          currentDirtyState: dirty,
        );

        expect(plan.inspections.map((item) => item.classification), [
          AutosaveEntryClassification.valid,
          AutosaveEntryClassification.truncated,
          AutosaveEntryClassification.valid,
          AutosaveEntryClassification.corrupted,
          AutosaveEntryClassification.truncated,
          AutosaveEntryClassification.corrupted,
          AutosaveEntryClassification.corrupted,
          AutosaveEntryClassification.corrupted,
          AutosaveEntryClassification.valid,
        ]);
        expect(
          plan.inspections[1].reasonCode,
          SnapshotRecoveryCodes.journalTruncatedJson,
        );
        expect(
          plan.inspections[3].reasonCode,
          SnapshotRecoveryCodes.journalCorruptedHash,
        );
        expect(
          plan.inspections[4].reasonCode,
          SnapshotRecoveryCodes.journalTruncatedPayload,
        );
        expect(
          plan.inspections[5].reasonCode,
          SnapshotRecoveryCodes.journalCorruptedSequence,
        );
        expect(
          plan.inspections[6].reasonCode,
          SnapshotRecoveryCodes.journalCorruptedTimestamp,
        );
        expect(plan.validCount, 3);
        expect(plan.truncatedCount, 2);
        expect(plan.corruptedCount, 4);
        expect(plan.skippedDamagedCount, 6);

        expect(plan.isRecoverable, isTrue);
        expect(plan.requiresNewSafeState, isFalse);
        expect(plan.outcome, CrashRecoveryOutcome.restoreFromRecoveryPoint);
        expect(plan.recoveryEntryId, 'e3b');
        expect(plan.recoverySnapshot!.snapshotId, 'snap-4');
        expect(
          plan.recoverySnapshot!.canonicalHash,
          newestSameSeq.canonicalHash,
        );
      },
    );

    test('preserves dirty state on a backup branch before restoring', () {
      final recovery = snapshot(snapshotId: 'snap-ok', revision: 2);
      final dirty = snapshot(
        snapshotId: 'snap-dirty',
        revision: 3,
        label: 'unsaved',
        metadata: const {'title': 'Dirty', 'fps': 24},
      );
      final plan = planner.plan(
        journal: [
          journalEntry(
            entryId: 'e-ok',
            sequence: 2,
            savedAtMs: 200,
            record: recovery,
          ),
        ],
        currentDirtyState: dirty,
      );

      expect(plan.preservesDirtyState, isTrue);
      expect(plan.backupBranchId, 'backup:proj-main:snap-dirty');
      expect(plan.backupSnapshot.snapshotId, 'backup-snap:snap-dirty');
      expect(plan.backupSnapshot.parentSnapshotId, 'snap-dirty');
      expect(plan.backupSnapshot.clips, dirty.clips);
      expect(plan.backupSnapshot.captions, dirty.captions);
      expect(plan.backupSnapshot.markers, dirty.markers);
      expect(plan.backupSnapshot.tracks, dirty.tracks);
      expect(plan.backupSnapshot.metadata, dirty.metadata);
      expect(plan.currentDirtySnapshotId, 'snap-dirty');
      expect(
        plan.backupSnapshot.contentHash,
        isNot(dirty.contentHash),
        reason: 'backup identity differs, but entity payload is preserved',
      );

      expect(plan.steps.map((step) => step.id), [
        CrashRecoveryStepIds.preserveDirtyStateToBackupBranch,
        CrashRecoveryStepIds.restoreFromRecoveryPoint,
        CrashRecoveryStepIds.verifyRestoredHash,
      ]);
      expect(plan.steps.first.index, 1);
      expect(plan.steps[1].details['recoverySnapshotId'], 'snap-ok');
      expect(
        plan.steps[2].details['expectedContentHash'],
        recovery.contentHash,
      );
      expect(plan.dirtyToRecoveryDiff, isNotNull);
      expect(plan.dirtyToRecoveryDiff!.hasChanges, isTrue);
      expect(plan.dirtyToRecoveryDiff!.baseSnapshotId, 'snap-ok');
      expect(plan.dirtyToRecoveryDiff!.targetSnapshotId, 'snap-dirty');
    });

    test('returns a safe unrecoverable plan when no valid point exists', () {
      final dirty = snapshot(snapshotId: 'snap-dirty', revision: 7);
      final plan = planner.plan(
        journal: [
          '{"entryId":"e1","sequence":1,"savedAtMs":1,"snapshot":',
          {'entryId': 'e2', 'sequence': 2, 'savedAtMs': 2},
          journalEntry(
            entryId: 'e3',
            sequence: 3,
            savedAtMs: 3,
            record: snapshot(snapshotId: 'snap-3'),
            hashValue: 'sha256:abadhashabadhashabadhashabadhashabadhashabadhashabadhashabadhash',
          ),
        ],
        currentDirtyState: dirty,
      );

      expect(plan.isRecoverable, isFalse);
      expect(plan.requiresNewSafeState, isTrue);
      expect(plan.outcome, CrashRecoveryOutcome.unrecoverableCreateSafeState);
      expect(plan.recoverySnapshot, isNull);
      expect(plan.dirtyToRecoveryDiff, isNull);
      expect(plan.validCount, 0);
      expect(plan.skippedDamagedCount, 3);
      expect(plan.backupBranchId, 'backup:proj-main:snap-dirty');
      expect(plan.backupSnapshot.metadata, dirty.metadata);
      expect(plan.steps.map((step) => step.id), [
        CrashRecoveryStepIds.preserveDirtyStateToBackupBranch,
        CrashRecoveryStepIds.createNewSafeState,
      ]);
      expect(plan.summaryZh, contains('未找到有效的自动保存恢复点'));
      expect(plan.summaryZh, contains('3'));
      expect(plan.summaryZh, contains(plan.backupBranchId));
      expect(plan.summaryZh, contains('不会伪造快照'));
      expect(plan.summaryEn, contains('No valid autosave recovery point'));
      expect(plan.summaryEn, contains('3'));
      expect(plan.summaryEn, contains(plan.backupBranchId));
      expect(plan.summaryEn, contains('no snapshot will be fabricated'));
    });

    test('bilingual summaries mention the recovery point, skipped count and backup branch', () {
      final recovery = snapshot(snapshotId: 'snap-ok', revision: 5);
      final dirty = snapshot(snapshotId: 'snap-dirty', revision: 6);
      final plan = planner.plan(
        journal: [
          '{"sequence":1',
          journalEntry(
            entryId: 'e-ok',
            sequence: 5,
            savedAtMs: 500,
            record: recovery,
          ),
          {'entryId': 'e-miss', 'sequence': 6, 'savedAtMs': 600},
        ],
        currentDirtyState: dirty,
      );

      expect(plan.summaryZh, isNotEmpty);
      expect(plan.summaryEn, isNotEmpty);
      expect(plan.summaryZh, contains('snap-ok'));
      expect(plan.summaryZh, contains('e-ok'));
      expect(plan.summaryZh, contains('5'));
      expect(plan.summaryZh, contains('2'));
      expect(plan.summaryZh, contains(plan.backupBranchId));
      expect(plan.summaryEn, contains('snap-ok'));
      expect(plan.summaryEn, contains('e-ok'));
      expect(plan.summaryEn, contains('sequence 5'));
      expect(plan.summaryEn, contains('Skipped 2'));
      expect(plan.summaryEn, contains(plan.backupBranchId));
      for (final step in plan.steps) {
        expect(step.descriptionZh, isNotEmpty);
        expect(step.descriptionEn, isNotEmpty);
      }
    });

    test(
      'CrashRecoveryPlan canonical JSON roundtrip keeps the hash stable',
      () {
        final recovery = snapshot(snapshotId: 'snap-ok', revision: 2);
        final dirty = snapshot(
          snapshotId: 'snap-dirty',
          revision: 3,
          metadata: const {'title': 'Dirty'},
        );
        final plan = planner.plan(
          journal: [
            '{"entryId":"trunc"',
            journalEntry(
              entryId: 'e-ok',
              sequence: 2,
              savedAtMs: 200,
              record: recovery,
            ),
          ],
          currentDirtyState: dirty,
        );
        expect(plan.canonicalHash, startsWith('sha256:'));
        expectCanonicalRoundtrip(
          plan,
          CrashRecoveryPlan.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
      },
    );

    test('does not attach a diff when dirty state matches the recovery point content', () {
      final recovery = snapshot(snapshotId: 'snap-ok', revision: 2);
      final dirty = snapshot(snapshotId: 'snap-ok', revision: 2);
      final plan = planner.plan(
        journal: [
          journalEntry(
            entryId: 'e-ok',
            sequence: 2,
            savedAtMs: 200,
            record: recovery,
          ),
        ],
        currentDirtyState: dirty,
      );
      expect(plan.dirtyToRecoveryDiff, isNull);
      expect(plan.isRecoverable, isTrue);
    });

    test('inspects structured maps and raw JSON with the same classification rules', () {
      final record = snapshot(snapshotId: 'snap-1', revision: 1);
      final encoded = journalEntry(
        entryId: 'e1',
        sequence: 1,
        savedAtMs: 100,
        record: record,
      );
      final inspections = planner.inspect([encoded, jsonEncode(encoded)]);
      expect(inspections, hasLength(2));
      expect(inspections.every((item) => item.isValid), isTrue);
      expect(inspections[0].snapshot!.canonicalHash, record.canonicalHash);
      expect(inspections[1].snapshot!.canonicalHash, record.canonicalHash);
    });
  });
}
