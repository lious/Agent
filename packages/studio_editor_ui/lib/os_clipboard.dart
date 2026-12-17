import 'dart:convert';

import 'package:flutter/services.dart';

/// Pure-Dart (zero `dart:io`) operating-system clipboard abstraction for
/// Linux, macOS, Windows, iOS, Android, and Web.
///
/// Never poll this adapter in the background; reads and writes must only be
/// invoked from explicit user gestures or keyboard shortcuts.
abstract interface class StudioOsClipboardAdapter {
  Future<String?> readPlainText();
  Future<void> writePlainText(String text);
}

/// Default Flutter implementation backed by `package:flutter/services.dart`.
final class FlutterOsClipboardAdapter implements StudioOsClipboardAdapter {
  const FlutterOsClipboardAdapter();

  @override
  Future<String?> readPlainText() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    return data?.text;
  }

  @override
  Future<void> writePlainText(String text) {
    return Clipboard.setData(ClipboardData(text: text));
  }
}

/// Deterministic in-memory adapter for unit/widget tests on Linux and Web.
final class MemoryOsClipboardAdapter implements StudioOsClipboardAdapter {
  MemoryOsClipboardAdapter({
    String? initialText,
    this.readError,
    this.writeError,
  }) : text = initialText;

  String? text;
  Object? readError;
  Object? writeError;
  int readCount = 0;
  int writeCount = 0;

  @override
  Future<String?> readPlainText() async {
    readCount++;
    if (readError != null) {
      throw readError!;
    }
    return text;
  }

  @override
  Future<void> writePlainText(String value) async {
    writeCount++;
    if (writeError != null) {
      throw writeError!;
    }
    text = value;
  }
}

/// Structured OS clipboard envelope for same-project clip packages.
final class StudioOsClipboardEnvelope {
  const StudioOsClipboardEnvelope({
    required this.projectId,
    required this.schemaVersion,
    required this.clipIds,
    required this.payloadHash,
  });

  static const String formatId = 'studio.clip.v1';
  static const int supportedSchemaVersion = 9;

  final String projectId;
  final int schemaVersion;
  final List<String> clipIds;
  final String payloadHash;

  Map<String, Object?> toJson() => {
        'format': formatId,
        'projectId': projectId,
        'schemaVersion': schemaVersion,
        'clipIds': clipIds,
        'payloadHash': payloadHash,
      };

  String encode() => jsonEncode(toJson());

  static StudioOsClipboardEnvelope? tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['format'] != formatId) return null;
      final projectId = decoded['projectId'];
      final schemaVersion = decoded['schemaVersion'];
      final rawClipIds = decoded['clipIds'];
      final payloadHash = decoded['payloadHash'];
      if (projectId is! String || projectId.isEmpty) return null;
      if (schemaVersion is! int || schemaVersion != supportedSchemaVersion) {
        return null;
      }
      if (rawClipIds is! List || rawClipIds.isEmpty) return null;
      final clipIds = <String>[];
      for (final item in rawClipIds) {
        if (item is! String || item.isEmpty) return null;
        clipIds.add(item);
      }
      if (payloadHash is! String || payloadHash.isEmpty) return null;
      return StudioOsClipboardEnvelope(
        projectId: projectId,
        schemaVersion: schemaVersion,
        clipIds: List.unmodifiable(clipIds),
        payloadHash: payloadHash,
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}

/// Outcome of an explicit OS clipboard operation.
final class StudioOsClipboardResult {
  const StudioOsClipboardResult._({
    required this.isOk,
    this.errorCode,
    this.message,
    this.envelope,
    this.plainText,
  });

  const StudioOsClipboardResult.ok({
    StudioOsClipboardEnvelope? envelope,
    String? plainText,
    String? message,
  }) : this._(
          isOk: true,
          envelope: envelope,
          plainText: plainText,
          message: message,
        );

  const StudioOsClipboardResult.refused({
    required String errorCode,
    required String message,
  }) : this._(
          isOk: false,
          errorCode: errorCode,
          message: message,
        );

  final bool isOk;
  final String? errorCode;
  final String? message;
  final StudioOsClipboardEnvelope? envelope;
  final String? plainText;
}

/// Coordinates explicit OS clipboard copy/paste for structured `studio.clip.v1`
/// envelopes and caption-editor plain text without background polling.
final class StudioOsClipboardController {
  const StudioOsClipboardController({
    this.adapter = const FlutterOsClipboardAdapter(),
  });

  final StudioOsClipboardAdapter adapter;

  /// Writes a same-project `studio.clip.v1` envelope to the OS clipboard.
  Future<StudioOsClipboardResult> copyClips({
    required String projectId,
    required List<String> clipIds,
    required String payloadHash,
    required bool gestureActive,
  }) async {
    if (gestureActive) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'GESTURE_IN_PROGRESS',
        message: 'Cannot access OS clipboard while a timeline gesture is active.',
      );
    }
    if (projectId.isEmpty || clipIds.isEmpty || payloadHash.isEmpty) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PAYLOAD_INVALID',
        message: 'Cannot copy an empty or invalid clip selection to OS clipboard.',
      );
    }
    final envelope = StudioOsClipboardEnvelope(
      projectId: projectId,
      schemaVersion: StudioOsClipboardEnvelope.supportedSchemaVersion,
      clipIds: List.unmodifiable(clipIds),
      payloadHash: payloadHash,
    );
    try {
      await adapter.writePlainText(envelope.encode());
      return StudioOsClipboardResult.ok(
        envelope: envelope,
        message: 'Copied ${clipIds.length} clip(s) to OS clipboard.',
      );
    } on PlatformException catch (e) {
      return StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PERMISSION_DENIED',
        message: e.message ?? 'OS clipboard write permission denied.',
      );
    }
  }

  /// Reads and validates a `studio.clip.v1` envelope from the OS clipboard.
  ///
  /// - Refuses `GESTURE_IN_PROGRESS` while any gesture is active.
  /// - Refuses `OS_CLIPBOARD_PERMISSION_DENIED` on platform permission errors.
  /// - Refuses `OS_CLIPBOARD_PAYLOAD_INVALID` on corrupt JSON, wrong format,
  ///   wrong schemaVersion, or mismatched `payloadHash`.
  /// - Refuses `CROSS_PROJECT_CLIPBOARD_UNSUPPORTED` when `projectId` differs.
  /// - Refuses `CLIP_NOT_FOUND` cleanly when original `clipIds` were deleted
  ///   in the same project, instead of throwing an uncaught exception.
  Future<StudioOsClipboardResult> readClipsForPaste({
    required String currentProjectId,
    required Set<String> existingClipIds,
    required String? expectedPayloadHash,
    required bool gestureActive,
  }) async {
    if (gestureActive) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'GESTURE_IN_PROGRESS',
        message: 'Cannot access OS clipboard while a timeline gesture is active.',
      );
    }
    final String? raw;
    try {
      raw = await adapter.readPlainText();
    } on PlatformException catch (e) {
      return StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PERMISSION_DENIED',
        message: e.message ?? 'OS clipboard read permission denied.',
      );
    }
    if (raw == null || raw.trim().isEmpty) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PAYLOAD_INVALID',
        message: 'OS clipboard does not contain a studio.clip.v1 payload.',
      );
    }
    final envelope = StudioOsClipboardEnvelope.tryDecode(raw);
    if (envelope == null) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PAYLOAD_INVALID',
        message: 'OS clipboard payload is corrupt or not a valid studio.clip.v1 package.',
      );
    }
    if (envelope.projectId != currentProjectId) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'CROSS_PROJECT_CLIPBOARD_UNSUPPORTED',
        message: 'Cross-project clip paste from OS clipboard is not supported.',
      );
    }
    final missingClipIds = [
      for (final id in envelope.clipIds)
        if (!existingClipIds.contains(id)) id,
    ];
    if (missingClipIds.isNotEmpty) {
      return StudioOsClipboardResult.refused(
        errorCode: 'CLIP_NOT_FOUND',
        message:
            'Source clip(s) no longer exist in this project: ${missingClipIds.join(', ')}.',
      );
    }
    if (expectedPayloadHash == null ||
        expectedPayloadHash != envelope.payloadHash) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PAYLOAD_INVALID',
        message: 'OS clipboard payloadHash does not match the session clip package.',
      );
    }
    return StudioOsClipboardResult.ok(
      envelope: envelope,
      message: 'Validated ${envelope.clipIds.length} clip(s) from OS clipboard.',
    );
  }

  /// Writes plain UTF-8 caption text verbatim (preserving newlines, emoji, RTL).
  Future<StudioOsClipboardResult> copyCaptionPlainText({
    required String text,
    required bool gestureActive,
  }) async {
    if (gestureActive) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'GESTURE_IN_PROGRESS',
        message: 'Cannot access OS clipboard while a timeline gesture is active.',
      );
    }
    try {
      await adapter.writePlainText(text);
      return StudioOsClipboardResult.ok(plainText: text);
    } on PlatformException catch (e) {
      return StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PERMISSION_DENIED',
        message: e.message ?? 'OS clipboard write permission denied.',
      );
    }
  }

  /// Reads plain UTF-8 caption text verbatim when the caption editor is focused
  /// and the target caption track is unlocked.
  Future<StudioOsClipboardResult> pasteCaptionPlainText({
    required bool captionEditingFocused,
    required bool captionTrackLocked,
    required bool gestureActive,
  }) async {
    if (gestureActive) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'GESTURE_IN_PROGRESS',
        message: 'Cannot access OS clipboard while a timeline gesture is active.',
      );
    }
    if (!captionEditingFocused) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'CAPTION_EDIT_NOT_FOCUSED',
        message: 'Focus a caption text field before pasting plain text.',
      );
    }
    if (captionTrackLocked) {
      return const StudioOsClipboardResult.refused(
        errorCode: 'FIELD_LOCKED',
        message: 'Target caption track is locked.',
      );
    }
    try {
      final text = await adapter.readPlainText();
      return StudioOsClipboardResult.ok(plainText: text ?? '');
    } on PlatformException catch (e) {
      return StudioOsClipboardResult.refused(
        errorCode: 'OS_CLIPBOARD_PERMISSION_DENIED',
        message: e.message ?? 'OS clipboard read permission denied.',
      );
    }
  }
}
