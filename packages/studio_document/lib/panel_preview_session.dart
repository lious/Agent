import 'package:studio_contracts/studio_contracts.dart';

import 'src/document_internal.dart';
import 'studio_document.dart';

/// Lightweight in-memory preview session for inspector/panel continuous edits.
///
/// Reuses the package-internal deferred batch mechanism from Slice U7 so each
/// [previewStep] executes the operator's full admission and domain checks
/// (e.g. `FIELD_LOCKED`, `MANUAL_FIELD_LOCKED`, audio/caption invariants,
/// parameter bounds) without paying full-document `canonicalize` +
/// `DocumentValidator.validate` on every slider tick.
///
/// - [materialize] validates and canonicalizes once (cached per working state),
///   guaranteeing callers never receive an unvalidated deferred document.
/// - [cancel] discards the working draft and returns the exact immutable
///   baseline [ProjectDocument] from before the panel opened (zero store
///   writes, undo/redo history untouched).
/// - [buildApplyOperation] validates the final preview, checks for external
///   revision drift (`REVISION_CONFLICT`), returns `null` on a net no-op, and
///   otherwise produces a single [CompoundEditOperation] for 1-step Undo/Redo.
final class PanelPreviewSession {
  PanelPreviewSession._(this._base)
    : _working = _base,
      _materialized = _base;

  /// Opens a new preview session anchored at immutable baseline [base].
  ///
  /// Runs [requireLocalEditingWritable] once up front with the exact same
  /// admission error codes as [applyEdit].
  factory PanelPreviewSession.open(ProjectDocument base) {
    final validatedBase = internalDeferredFlag[base] == true
        ? ProjectDocument.fromJson(internalDecodedCache[base] ?? base.toJson())
        : base;
    requireLocalEditingWritable(validatedBase);
    return PanelPreviewSession._(validatedBase);
  }

  final ProjectDocument _base;
  ProjectDocument _working;
  ProjectDocument? _materialized;
  final List<EditOperation> _operations = <EditOperation>[];
  bool _closed = false;

  /// Immutable baseline document captured when the panel session opened.
  ProjectDocument get base => _base;

  /// Revision of [base] at session open.
  BigInt get baseRevision => _base.revision;

  /// Number of flattened preview steps recorded in this session.
  int get stepCount => _operations.length;

  /// Whether at least one preview step has been recorded.
  bool get hasOperations => _operations.isNotEmpty;

  /// Whether this session is still open (not cancelled).
  bool get isOpen => !_closed;

  /// Whether this session has been cancelled/closed.
  bool get isClosed => _closed;

  /// Unmodifiable snapshot of the accumulated preview operations.
  List<EditOperation> get operations =>
      List<EditOperation>.unmodifiable(_operations);

  void _ensureOpen() {
    if (_closed) {
      throw const StudioException('PREVIEW_SESSION_CLOSED');
    }
  }

  void _checkRevision(BigInt? currentRevision) {
    if (currentRevision != null && currentRevision != _base.revision) {
      throw const StudioException('REVISION_CONFLICT');
    }
  }

  /// Applies one preview [operation] on top of the current working draft.
  ///
  /// If [operation] (or any child of a [CompoundEditOperation]) fails, the
  /// session remains atomically at the previous valid preview state and
  /// rethrows the exact [StudioException] code produced by [applyEdit].
  void previewStep(
    EditOperation operation, {
    required VersionAllocator nextVersion,
    required IdAllocator newId,
  }) {
    _ensureOpen();
    if (operation is CompoundEditOperation) {
      if (operation.operations.isEmpty) return;
      final prevWorking = _working;
      final next = runCompoundBatch(() {
        var current = prevWorking;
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
      _working = next;
      _operations.addAll(operation.operations);
      if (!identical(next, prevWorking)) {
        _materialized = null;
      }
      return;
    }

    final prevWorking = _working;
    final next = runCompoundBatch(
      () => applyEdit(
        prevWorking,
        operation,
        nextVersion: nextVersion,
        newId: newId,
      ),
    );
    _working = next;
    _operations.add(operation);
    if (!identical(next, prevWorking)) {
      _materialized = null;
    }
  }

  /// Alias for [previewStep].
  void preview(
    EditOperation operation, {
    required VersionAllocator nextVersion,
    required IdAllocator newId,
  }) => previewStep(operation, nextVersion: nextVersion, newId: newId);

  /// Returns a fully validated and canonicalized [ProjectDocument] for the
  /// current preview state. Cached until the next mutating [previewStep].
  ProjectDocument materialize() {
    _ensureOpen();
    final cached = _materialized;
    if (cached != null) return cached;
    if (identical(_working, _base) || _operations.isEmpty) {
      return _materialized = _base;
    }
    final finalized = internalDeferredFlag[_working] == true
        ? ProjectDocument.fromJson(
            internalDecodedCache[_working] ?? _working.toJson(),
          )
        : _working;
    return _materialized = finalized;
  }

  /// Discards all preview drafts, closes the session, and returns the exact
  /// immutable [base] document from before the panel opened.
  ProjectDocument cancel() {
    _working = _base;
    _operations.clear();
    _materialized = null;
    _closed = true;
    return _base;
  }

  /// Validates the accumulated preview, checks optional [currentRevision]
  /// against [baseRevision] (throwing `REVISION_CONFLICT` on mismatch), and
  /// returns a single [CompoundEditOperation] for 1-step Undo/Redo, or `null`
  /// if the session produced no net semantic change.
  CompoundEditOperation? buildApplyOperation({
    String? label,
    BigInt? currentRevision,
  }) {
    _ensureOpen();
    _checkRevision(currentRevision);
    if (_operations.isEmpty) return null;
    final finalized = materialize();
    if (documentContentHashWithoutClocks(finalized) ==
        documentContentHashWithoutClocks(_base)) {
      return null;
    }
    return CompoundEditOperation(_operations, label: label);
  }

  /// Validates the accumulated preview, checks optional [currentRevision]
  /// against [baseRevision], and returns the flat operation list to submit as
  /// one [CompoundEditOperation] (empty list if net no-op).
  List<EditOperation> applyOperations({BigInt? currentRevision}) {
    final compound = buildApplyOperation(currentRevision: currentRevision);
    if (compound == null) return const <EditOperation>[];
    return compound.operations;
  }
}
