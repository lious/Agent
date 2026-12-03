part of 'recovery.dart';

/// Classification assigned to one autosave journal entry.
enum AutosaveEntryClassification { valid, truncated, corrupted }

/// Outcome of a crash-recovery plan.
enum CrashRecoveryOutcome {
  /// A valid recovery point was selected and will be restored after backup.
  restoreFromRecoveryPoint,

  /// No valid journal entry exists; the dirty state is preserved and a new
  /// safe project state must be created (no snapshot is fabricated).
  unrecoverableCreateSafeState,
}

/// Stable identifiers for non-destructive recovery steps.
abstract final class CrashRecoveryStepIds {
  static const preserveDirtyStateToBackupBranch =
      'preserveDirtyStateToBackupBranch';
  static const restoreFromRecoveryPoint = 'restoreFromRecoveryPoint';
  static const verifyRestoredHash = 'verifyRestoredHash';
  static const createNewSafeState = 'createNewSafeState';
}

/// One inspected autosave journal entry, including classification.
final class AutosaveJournalInspection {
  const AutosaveJournalInspection({
    required this.index,
    required this.classification,
    required this.reasonCode,
    this.entryId,
    this.sequence,
    this.savedAtMs,
    this.snapshot,
    this.declaredHash,
    this.message = '',
  });

  final int index;
  final AutosaveEntryClassification classification;
  final String reasonCode;
  final String? entryId;
  final int? sequence;
  final int? savedAtMs;
  final ProjectSnapshotRecord? snapshot;
  final String? declaredHash;
  final String message;

  bool get isValid => classification == AutosaveEntryClassification.valid;

  factory AutosaveJournalInspection.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final classificationName = _asString(
      map['classification'],
      field: 'classification',
    );
    final classification = AutosaveEntryClassification.values.firstWhere(
      (value) => value.name == classificationName,
      orElse: () => throw SnapshotRecoveryException(
        SnapshotRecoveryCodes.invalidStructure,
        path: 'classification',
        message: 'unknown classification "$classificationName"',
      ),
    );
    final snapshotRaw = map['snapshot'];
    return AutosaveJournalInspection(
      index: _asInt(map['index'], field: 'index'),
      classification: classification,
      reasonCode: _asString(map['reasonCode'], field: 'reasonCode'),
      entryId: _asStringOrNull(map['entryId']),
      sequence: map['sequence'] == null
          ? null
          : _asInt(map['sequence'], field: 'sequence'),
      savedAtMs: map['savedAtMs'] == null
          ? null
          : _asInt(map['savedAtMs'], field: 'savedAtMs'),
      snapshot: snapshotRaw is Map
          ? ProjectSnapshotRecord.fromJson(_asStringKeyed(snapshotRaw))
          : null,
      declaredHash: _asStringOrNull(map['declaredHash']),
      message: _asString(map['message'], defaultValue: '', field: 'message'),
    );
  }

  Map<String, Object?> toJson() => {
    'index': index,
    'classification': classification.name,
    'reasonCode': reasonCode,
    'entryId': entryId,
    'sequence': sequence,
    'savedAtMs': savedAtMs,
    if (snapshot != null) 'snapshot': snapshot!.toJson(),
    'declaredHash': declaredHash,
    'message': message,
    'isValid': isValid,
  };
}

/// A single ordered step in a [CrashRecoveryPlan].
final class CrashRecoveryStep {
  const CrashRecoveryStep({
    required this.id,
    required this.index,
    required this.descriptionZh,
    required this.descriptionEn,
    this.details = const {},
  });

  final String id;
  final int index;
  final String descriptionZh;
  final String descriptionEn;
  final Map<String, Object?> details;

  factory CrashRecoveryStep.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return CrashRecoveryStep(
      id: _asString(map['id'], field: 'step.id'),
      index: _asInt(map['index'], field: 'step.index'),
      descriptionZh: _asString(map['descriptionZh'], field: 'descriptionZh'),
      descriptionEn: _asString(map['descriptionEn'], field: 'descriptionEn'),
      details: _asMetadata(map['details'], 'step.details'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'index': index,
    'descriptionZh': descriptionZh,
    'descriptionEn': descriptionEn,
    'details': {for (final entry in details.entries) entry.key: entry.value},
  };
}

/// Non-destructive crash recovery plan with bilingual instructions.
final class CrashRecoveryPlan {
  CrashRecoveryPlan({
    required this.outcome,
    required this.backupBranchId,
    required this.backupSnapshot,
    required this.currentDirtySnapshotId,
    required List<AutosaveJournalInspection> inspections,
    required List<CrashRecoveryStep> steps,
    required this.summaryZh,
    required this.summaryEn,
    this.recoveryEntryId,
    this.recoverySnapshot,
    this.dirtyToRecoveryDiff,
  }) : inspections = List.unmodifiable(inspections),
       steps = List.unmodifiable(steps),
       validCount = inspections
           .where(
             (item) => item.classification == AutosaveEntryClassification.valid,
           )
           .length,
       truncatedCount = inspections
           .where(
             (item) =>
                 item.classification == AutosaveEntryClassification.truncated,
           )
           .length,
       corruptedCount = inspections
           .where(
             (item) =>
                 item.classification == AutosaveEntryClassification.corrupted,
           )
           .length {
    if (steps.isEmpty ||
        steps.first.id !=
            CrashRecoveryStepIds.preserveDirtyStateToBackupBranch) {
      throw const SnapshotRecoveryException(
        SnapshotRecoveryCodes.invalidStructure,
        path: 'steps',
        message: 'recovery plans must start by preserving the dirty state to a backup branch',
      );
    }
  }

  final CrashRecoveryOutcome outcome;
  final String backupBranchId;
  final ProjectSnapshotRecord backupSnapshot;
  final String currentDirtySnapshotId;
  final String? recoveryEntryId;
  final ProjectSnapshotRecord? recoverySnapshot;
  final ProjectSnapshotDiff? dirtyToRecoveryDiff;
  final List<AutosaveJournalInspection> inspections;
  final List<CrashRecoveryStep> steps;
  final String summaryZh;
  final String summaryEn;
  final int validCount;
  final int truncatedCount;
  final int corruptedCount;

  int get skippedDamagedCount => truncatedCount + corruptedCount;
  bool get isRecoverable =>
      outcome == CrashRecoveryOutcome.restoreFromRecoveryPoint;
  bool get requiresNewSafeState =>
      outcome == CrashRecoveryOutcome.unrecoverableCreateSafeState;
  bool get preservesDirtyState => true;

  Map<String, Object?> toJson() => {
    'schemaVersion': projectSnapshotSchemaVersion,
    'outcome': outcome.name,
    'isRecoverable': isRecoverable,
    'requiresNewSafeState': requiresNewSafeState,
    'preservesDirtyState': preservesDirtyState,
    'backupBranchId': backupBranchId,
    'backupSnapshot': backupSnapshot.toJson(),
    'currentDirtySnapshotId': currentDirtySnapshotId,
    'recoveryEntryId': recoveryEntryId,
    if (recoverySnapshot != null)
      'recoverySnapshot': recoverySnapshot!.toJson(),
    if (dirtyToRecoveryDiff != null)
      'dirtyToRecoveryDiff': dirtyToRecoveryDiff!.toJson(),
    'inspections': [for (final item in inspections) item.toJson()],
    'steps': [for (final step in steps) step.toJson()],
    'summaryZh': summaryZh,
    'summaryEn': summaryEn,
    'validCount': validCount,
    'truncatedCount': truncatedCount,
    'corruptedCount': corruptedCount,
    'skippedDamagedCount': skippedDamagedCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  factory CrashRecoveryPlan.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final outcomeName = _asString(map['outcome'], field: 'outcome');
    final outcome = CrashRecoveryOutcome.values.firstWhere(
      (value) => value.name == outcomeName,
      orElse: () => throw SnapshotRecoveryException(
        SnapshotRecoveryCodes.invalidStructure,
        path: 'outcome',
        message: 'unknown outcome "$outcomeName"',
      ),
    );
    final recoveryRaw = map['recoverySnapshot'];
    final diffRaw = map['dirtyToRecoveryDiff'];
    return CrashRecoveryPlan(
      outcome: outcome,
      backupBranchId: _asString(map['backupBranchId'], field: 'backupBranchId'),
      backupSnapshot: ProjectSnapshotRecord.fromJson(
        _requireMap(map['backupSnapshot'], 'backupSnapshot'),
      ),
      currentDirtySnapshotId: _asString(
        map['currentDirtySnapshotId'],
        field: 'currentDirtySnapshotId',
      ),
      recoveryEntryId: _asStringOrNull(map['recoveryEntryId']),
      recoverySnapshot: recoveryRaw is Map
          ? ProjectSnapshotRecord.fromJson(_asStringKeyed(recoveryRaw))
          : null,
      dirtyToRecoveryDiff: diffRaw is Map
          ? ProjectSnapshotDiff.fromJson(_asStringKeyed(diffRaw))
          : null,
      inspections: [
        for (final item in _asMapList(map['inspections'], 'inspections'))
          AutosaveJournalInspection.fromJson(item),
      ],
      steps: [
        for (final item in _asMapList(map['steps'], 'steps'))
          CrashRecoveryStep.fromJson(item),
      ],
      summaryZh: _asString(map['summaryZh'], field: 'summaryZh'),
      summaryEn: _asString(map['summaryEn'], field: 'summaryEn'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CrashRecoveryPlan && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Inspects an autosave journal and plans a non-destructive recovery.
final class CrashRecoveryPlanner {
  const CrashRecoveryPlanner({
    this.diffEngine = const ProjectSnapshotDiffEngine(),
  });

  final ProjectSnapshotDiffEngine diffEngine;

  /// Classifies [journal] entries (structured maps, records, or raw JSON
  /// strings) and builds a recovery plan that always preserves
  /// [currentDirtyState] on an independent backup branch first.
  CrashRecoveryPlan plan({
    required Iterable<Object> journal,
    required ProjectSnapshotRecord currentDirtyState,
    String? backupBranchId,
  }) {
    final inspections = inspect(journal);
    final valid = [
      for (final item in inspections)
        if (item.isValid) item,
    ];
    valid.sort(_compareRecoveryPoints);

    final resolvedBackupBranchId =
        backupBranchId ??
        'backup:${currentDirtyState.projectId}:${currentDirtyState.snapshotId}';
    _validateId(resolvedBackupBranchId, field: 'backupBranchId');

    final backupSnapshot = currentDirtyState.copyWith(
      snapshotId: _backupSnapshotId(currentDirtyState.snapshotId),
      label: 'dirty-backup',
      parentSnapshotId: currentDirtyState.snapshotId,
    );

    if (valid.isEmpty) {
      return _unrecoverablePlan(
        inspections: inspections,
        currentDirtyState: currentDirtyState,
        backupBranchId: resolvedBackupBranchId,
        backupSnapshot: backupSnapshot,
      );
    }

    final recovery = valid.last;
    final recoverySnapshot = recovery.snapshot!;
    final diff = diffEngine.diff(recoverySnapshot, currentDirtyState);
    final attachedDiff = diff.hasChanges ? diff : null;

    final steps = <CrashRecoveryStep>[
      CrashRecoveryStep(
        id: CrashRecoveryStepIds.preserveDirtyStateToBackupBranch,
        index: 1,
        descriptionZh:
            '先将当前未保存的脏状态（快照 ${currentDirtyState.snapshotId}）完整保留到独立备份分支 $resolvedBackupBranchId，绝不覆盖或丢弃崩溃前的编辑。',
        descriptionEn:
            'First preserve the current unsaved dirty state (snapshot ${currentDirtyState.snapshotId}) on the independent backup branch $resolvedBackupBranchId. The pre-crash edits are never overwritten or discarded.',
        details: {
          'backupBranchId': resolvedBackupBranchId,
          'backupSnapshotId': backupSnapshot.snapshotId,
          'dirtySnapshotId': currentDirtyState.snapshotId,
          'dirtyContentHash': currentDirtyState.contentHash,
        },
      ),
      CrashRecoveryStep(
        id: CrashRecoveryStepIds.restoreFromRecoveryPoint,
        index: 2,
        descriptionZh:
            '从最近有效恢复点 ${recoverySnapshot.snapshotId}（条目 ${recovery.entryId}，序号 ${recovery.sequence}）恢复工程。',
        descriptionEn:
            'Restore the project from the latest valid recovery point ${recoverySnapshot.snapshotId} (entry ${recovery.entryId}, sequence ${recovery.sequence}).',
        details: {
          'recoveryEntryId': recovery.entryId,
          'recoverySnapshotId': recoverySnapshot.snapshotId,
          'recoverySequence': recovery.sequence,
          'recoverySavedAtMs': recovery.savedAtMs,
          'recoveryContentHash': recoverySnapshot.contentHash,
        },
      ),
      CrashRecoveryStep(
        id: CrashRecoveryStepIds.verifyRestoredHash,
        index: 3,
        descriptionZh:
            '校验恢复后工程的 contentHash 与恢复点 ${recoverySnapshot.contentHash} 一致。',
        descriptionEn:
            'Verify that the restored project contentHash matches the recovery point ${recoverySnapshot.contentHash}.',
        details: {
          'expectedContentHash': recoverySnapshot.contentHash,
          'expectedCanonicalHash': recoverySnapshot.canonicalHash,
        },
      ),
    ];

    final skipped = _skippedDamaged(inspections);
    final summaryZh =
        '已选择恢复点 ${recoverySnapshot.snapshotId}（条目 ${recovery.entryId}，序号 ${recovery.sequence}）。'
        '已跳过 $skipped 条损坏或截断的自动保存记录。'
        '当前未保存状态将先保留到备份分支 $resolvedBackupBranchId。';
    final summaryEn =
        'Selected recovery point ${recoverySnapshot.snapshotId} (entry ${recovery.entryId}, sequence ${recovery.sequence}). '
        'Skipped $skipped corrupted or truncated autosave records. '
        'The current unsaved state will first be preserved on backup branch $resolvedBackupBranchId.';

    return CrashRecoveryPlan(
      outcome: CrashRecoveryOutcome.restoreFromRecoveryPoint,
      backupBranchId: resolvedBackupBranchId,
      backupSnapshot: backupSnapshot,
      currentDirtySnapshotId: currentDirtyState.snapshotId,
      recoveryEntryId: recovery.entryId,
      recoverySnapshot: recoverySnapshot,
      dirtyToRecoveryDiff: attachedDiff,
      inspections: inspections,
      steps: steps,
      summaryZh: summaryZh,
      summaryEn: summaryEn,
    );
  }

  /// Classifies every journal item without building a recovery plan.
  List<AutosaveJournalInspection> inspect(Iterable<Object> journal) {
    final inspections = <AutosaveJournalInspection>[];
    var index = 0;
    for (final item in journal) {
      inspections.add(_inspectOne(index, item));
      index += 1;
    }
    return List.unmodifiable(inspections);
  }

  AutosaveJournalInspection _inspectOne(int index, Object item) {
    if (item is AutosaveJournalInspection) {
      return AutosaveJournalInspection(
        index: index,
        classification: item.classification,
        reasonCode: item.reasonCode,
        entryId: item.entryId,
        sequence: item.sequence,
        savedAtMs: item.savedAtMs,
        snapshot: item.snapshot,
        declaredHash: item.declaredHash,
        message: item.message,
      );
    }
    if (item is String) {
      return _inspectRawJson(index, item);
    }
    if (item is Map) {
      return _inspectMap(index, _asStringKeyed(item));
    }
    return AutosaveJournalInspection(
      index: index,
      classification: AutosaveEntryClassification.corrupted,
      reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
      message: 'unsupported journal entry type ${item.runtimeType}',
    );
  }

  AutosaveJournalInspection _inspectRawJson(int index, String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.truncated,
        reasonCode: SnapshotRecoveryCodes.journalTruncatedJson,
        message: 'empty journal payload',
      );
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map) {
        return _inspectMap(index, _asStringKeyed(decoded));
      }
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
        message: 'journal JSON must be an object',
      );
    } on FormatException catch (error) {
      final looksTruncated = _looksTruncated(trimmed, error);
      return AutosaveJournalInspection(
        index: index,
        classification: looksTruncated
            ? AutosaveEntryClassification.truncated
            : AutosaveEntryClassification.corrupted,
        reasonCode: looksTruncated
            ? SnapshotRecoveryCodes.journalTruncatedJson
            : SnapshotRecoveryCodes.journalCorruptedStructure,
        message: error.message,
      );
    }
  }

  bool _looksTruncated(String raw, FormatException error) {
    final message = error.message.toLowerCase();
    if (message.contains('unexpected end') ||
        message.contains('unterminated') ||
        message.contains('end of input')) {
      return true;
    }
    final startsObject = raw.startsWith('{');
    final startsArray = raw.startsWith('[');
    if (startsObject && !raw.endsWith('}')) return true;
    if (startsArray && !raw.endsWith(']')) return true;
    return false;
  }

  AutosaveJournalInspection _inspectMap(int index, Map<String, Object?> map) {
    final entryId = _asStringOrNull(map['entryId']);
    final declaredHash = _asStringOrNull(
      map['entryHash'] ??
          map['contentHash'] ??
          map['snapshotHash'] ??
          map['canonicalHash'],
    );

    int? sequence;
    if (map.containsKey('sequence') && map['sequence'] != null) {
      try {
        sequence = _asInt(map['sequence'], field: 'sequence');
      } on SnapshotRecoveryException catch (error) {
        return AutosaveJournalInspection(
          index: index,
          classification: AutosaveEntryClassification.corrupted,
          reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
          entryId: entryId,
          declaredHash: declaredHash,
          message: error.message,
        );
      } on FormatException catch (error) {
        return AutosaveJournalInspection(
          index: index,
          classification: AutosaveEntryClassification.corrupted,
          reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
          entryId: entryId,
          declaredHash: declaredHash,
          message: error.message,
        );
      }
    }

    int? savedAtMs;
    if (map.containsKey('savedAtMs') && map['savedAtMs'] != null) {
      try {
        savedAtMs = _asInt(map['savedAtMs'], field: 'savedAtMs');
      } on SnapshotRecoveryException catch (error) {
        return AutosaveJournalInspection(
          index: index,
          classification: AutosaveEntryClassification.corrupted,
          reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
          entryId: entryId,
          sequence: sequence,
          declaredHash: declaredHash,
          message: error.message,
        );
      } on FormatException catch (error) {
        return AutosaveJournalInspection(
          index: index,
          classification: AutosaveEntryClassification.corrupted,
          reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
          entryId: entryId,
          sequence: sequence,
          declaredHash: declaredHash,
          message: error.message,
        );
      }
    }

    if (sequence != null && sequence < 0) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedSequence,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        declaredHash: declaredHash,
        message: 'sequence must be >= 0',
      );
    }
    if (savedAtMs != null && savedAtMs < 0) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedTimestamp,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        declaredHash: declaredHash,
        message: 'savedAtMs must be >= 0',
      );
    }

    final snapshotRaw = map['snapshot'];
    if (snapshotRaw == null) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.truncated,
        reasonCode: SnapshotRecoveryCodes.journalTruncatedPayload,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        declaredHash: declaredHash,
        message: 'missing snapshot payload',
      );
    }
    if (snapshotRaw is! Map) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        declaredHash: declaredHash,
        message: 'snapshot must be an object',
      );
    }

    final ProjectSnapshotRecord snapshot;
    try {
      snapshot = ProjectSnapshotRecord.fromJson(_asStringKeyed(snapshotRaw));
    } on SnapshotRecoveryException catch (error) {
      final classification = error.code == SnapshotRecoveryCodes.hashMismatch
          ? AutosaveEntryClassification.corrupted
          : AutosaveEntryClassification.corrupted;
      final reason = error.code == SnapshotRecoveryCodes.hashMismatch
          ? SnapshotRecoveryCodes.journalCorruptedHash
          : SnapshotRecoveryCodes.journalCorruptedSnapshot;
      return AutosaveJournalInspection(
        index: index,
        classification: classification,
        reasonCode: reason,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        declaredHash: declaredHash,
        message: error.toString(),
      );
    } on FormatException catch (error) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedSnapshot,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        declaredHash: declaredHash,
        message: error.message,
      );
    }

    if (entryId == null ||
        entryId.isEmpty ||
        sequence == null ||
        savedAtMs == null) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        snapshot: snapshot,
        declaredHash: declaredHash,
        message: 'missing required journal fields',
      );
    }
    try {
      _validateId(entryId, field: 'entryId');
    } on SnapshotRecoveryException catch (error) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedStructure,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        snapshot: snapshot,
        declaredHash: declaredHash,
        message: error.message,
      );
    }

    if (declaredHash != null &&
        declaredHash.isNotEmpty &&
        declaredHash != snapshot.contentHash &&
        declaredHash != snapshot.canonicalHash &&
        declaredHash != _entryHash(entryId, sequence, savedAtMs, snapshot)) {
      return AutosaveJournalInspection(
        index: index,
        classification: AutosaveEntryClassification.corrupted,
        reasonCode: SnapshotRecoveryCodes.journalCorruptedHash,
        entryId: entryId,
        sequence: sequence,
        savedAtMs: savedAtMs,
        snapshot: snapshot,
        declaredHash: declaredHash,
        message: 'journal hash does not match snapshot or entry payload',
      );
    }

    return AutosaveJournalInspection(
      index: index,
      classification: AutosaveEntryClassification.valid,
      reasonCode: 'JOURNAL_VALID',
      entryId: entryId,
      sequence: sequence,
      savedAtMs: savedAtMs,
      snapshot: snapshot,
      declaredHash:
          declaredHash ?? _entryHash(entryId, sequence, savedAtMs, snapshot),
    );
  }

  CrashRecoveryPlan _unrecoverablePlan({
    required List<AutosaveJournalInspection> inspections,
    required ProjectSnapshotRecord currentDirtyState,
    required String backupBranchId,
    required ProjectSnapshotRecord backupSnapshot,
  }) {
    final skipped = _skippedDamaged(inspections);
    final steps = <CrashRecoveryStep>[
      CrashRecoveryStep(
        id: CrashRecoveryStepIds.preserveDirtyStateToBackupBranch,
        index: 1,
        descriptionZh:
            '先将当前未保存的脏状态（快照 ${currentDirtyState.snapshotId}）完整保留到独立备份分支 $backupBranchId，绝不覆盖或丢弃崩溃前的编辑。',
        descriptionEn:
            'First preserve the current unsaved dirty state (snapshot ${currentDirtyState.snapshotId}) on the independent backup branch $backupBranchId. The pre-crash edits are never overwritten or discarded.',
        details: {
          'backupBranchId': backupBranchId,
          'backupSnapshotId': backupSnapshot.snapshotId,
          'dirtySnapshotId': currentDirtyState.snapshotId,
          'dirtyContentHash': currentDirtyState.contentHash,
        },
      ),
      CrashRecoveryStep(
        id: CrashRecoveryStepIds.createNewSafeState,
        index: 2,
        descriptionZh:
            '自动保存日志中没有任何有效恢复点（已跳过 $skipped 条损坏或截断记录）。不要伪造快照；需要新建安全工程状态。',
        descriptionEn:
            'The autosave journal contains no valid recovery point ($skipped corrupted or truncated records were skipped). Do not fabricate a snapshot; a new safe project state must be created.',
        details: {
          'reasonCode': SnapshotRecoveryCodes.noValidRecoveryPoint,
          'skippedDamagedCount': skipped,
        },
      ),
    ];
    final summaryZh =
        '未找到有效的自动保存恢复点（跳过 $skipped 条损坏或截断记录）。'
        '当前脏状态已保留到备份分支 $backupBranchId，需要新建安全工程状态，不会伪造快照。';
    final summaryEn =
        'No valid autosave recovery point was found (skipped $skipped corrupted or truncated records). '
        'The current dirty state has been preserved on backup branch $backupBranchId. '
        'A new safe project state must be created; no snapshot will be fabricated.';
    return CrashRecoveryPlan(
      outcome: CrashRecoveryOutcome.unrecoverableCreateSafeState,
      backupBranchId: backupBranchId,
      backupSnapshot: backupSnapshot,
      currentDirtySnapshotId: currentDirtyState.snapshotId,
      inspections: inspections,
      steps: steps,
      summaryZh: summaryZh,
      summaryEn: summaryEn,
    );
  }

  int _skippedDamaged(List<AutosaveJournalInspection> inspections) =>
      inspections
          .where(
            (item) => item.classification != AutosaveEntryClassification.valid,
          )
          .length;

  int _compareRecoveryPoints(
    AutosaveJournalInspection a,
    AutosaveJournalInspection b,
  ) {
    final bySequence = (a.sequence ?? -1).compareTo(b.sequence ?? -1);
    if (bySequence != 0) return bySequence;
    final byTime = (a.savedAtMs ?? -1).compareTo(b.savedAtMs ?? -1);
    if (byTime != 0) return byTime;
    return (a.entryId ?? '').compareTo(b.entryId ?? '');
  }

  String _backupSnapshotId(String dirtySnapshotId) {
    const prefix = 'backup-snap:';
    final candidate = '$prefix$dirtySnapshotId';
    if (_idPattern.hasMatch(candidate)) return candidate;
    return 'backup-snap.$dirtySnapshotId';
  }

  String _entryHash(
    String entryId,
    int sequence,
    int savedAtMs,
    ProjectSnapshotRecord snapshot,
  ) => _hash({
    'entryId': entryId,
    'sequence': sequence,
    'savedAtMs': savedAtMs,
    'snapshot': snapshot.toJson(),
  });
}

/// Helper for tests and callers that want a canonical journal map.
Map<String, Object?> encodeAutosaveJournalEntry({
  required String entryId,
  required int sequence,
  required int savedAtMs,
  required ProjectSnapshotRecord snapshot,
  String? hashField,
  String? hashValue,
}) {
  final hash = hashValue ?? snapshot.contentHash;
  final field = hashField ?? 'contentHash';
  return {
    'entryId': entryId,
    'sequence': sequence,
    'savedAtMs': savedAtMs,
    'snapshot': snapshot.toJson(),
    field: hash,
  };
}
