part of 'edit_algebra.dart';

/// Strip revision and entity version clocks for content-only equality checks.
dynamic _stripDocumentClocks(dynamic node) {
  if (node is Map) {
    return {
      for (final e in node.entries)
        if (e.key != 'version' && e.key != 'revision')
          e.key: _stripDocumentClocks(e.value),
    };
  }
  if (node is List) {
    return [for (final e in node) _stripDocumentClocks(e)];
  }
  return node;
}

bool _equalsWithoutClocks(dynamic a, dynamic b) {
  if (identical(a, b)) return true;
  if (a is Map && b is Map) {
    var countA = 0;
    for (final entry in a.entries) {
      final k = entry.key;
      if (k == 'version' || k == 'revision') continue;
      countA++;
      if (!b.containsKey(k) || !_equalsWithoutClocks(entry.value, b[k])) {
        return false;
      }
    }
    var countB = 0;
    for (final k in b.keys) {
      if (k == 'version' || k == 'revision') continue;
      countB++;
    }
    return countA == countB;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_equalsWithoutClocks(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

/// Canonical content hash of [document] ignoring revision and entity version clocks.
String documentContentHashWithoutClocks(ProjectDocument document) =>
    contentHash(
      _stripDocumentClocks(internalDecodedCache[document] ?? document.toJson()),
    );

List<EditOperation> _flattenCompoundOperations(List<EditOperation> ops) {
  final out = <EditOperation>[];
  void walk(List<EditOperation> list) {
    for (final op in list) {
      if (op is CompoundEditOperation) {
        walk(op.operations);
      } else {
        out.add(op);
      }
    }
  }

  walk(ops);
  return List<EditOperation>.unmodifiable(out);
}

/// Atomic multi-step edit operation. All child [operations] apply sequentially
/// in memory; if any child fails, the entire compound operation fails without
/// partial mutation and propagates the failing error code.
///
/// Nested [CompoundEditOperation] instances are flattened at construction time
/// so persisted compoundEdit payloads always carry a flat step list.
final class CompoundEditOperation extends EditOperation {
  CompoundEditOperation(List<EditOperation> operations, {String? label})
    : operations = _flattenCompoundOperations(operations),
      label = label ?? '';

  final List<EditOperation> operations;
  final String label;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'compoundEdit',
    'transactionVersion': 1,
    'label': label,
    'steps': [for (final op in operations) op.toJson()],
  };
}

ProjectDocument _applyCompoundEdit(
  ProjectDocument before,
  CompoundEditOperation operation,
  VersionAllocator nextVersion,
  IdAllocator newId,
) {
  if (operation.operations.isEmpty) return before;
  var current = before;
  final raw = runCompoundBatch(() {
    for (final step in operation.operations) {
      current = applyEdit(
        current,
        step,
        nextVersion: nextVersion,
        newId: newId,
      );
    }
    return current;
  });
  if (identical(raw, before)) return before;
  final finalized = internalDeferredFlag[raw] == true
      ? ProjectDocument.fromJson(internalDecodedCache[raw] ?? raw.toJson())
      : raw;
  if (_equalsWithoutClocks(
    internalDecodedCache[finalized] ?? finalized.toJson(),
    internalDecodedCache[before] ?? before.toJson(),
  )) {
    return before;
  }
  return finalized;
}
