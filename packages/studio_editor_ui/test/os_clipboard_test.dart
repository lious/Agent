import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/os_clipboard.dart';

void main() {
  group('StudioOsClipboardController — structured clip envelope (studio.clip.v1)', () {
    test('same-project roundtrip writes and validates envelope with no background polling', () async {
      final adapter = MemoryOsClipboardAdapter();
      final controller = StudioOsClipboardController(adapter: adapter);

      expect(adapter.readCount, 0);
      expect(adapter.writeCount, 0);

      final copyResult = await controller.copyClips(
        projectId: 'proj-1',
        clipIds: const ['clip-a', 'clip-b'],
        payloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(copyResult.isOk, isTrue);
      expect(adapter.writeCount, 1);
      expect(adapter.readCount, 0);

      final raw = jsonDecode(adapter.text!) as Map<String, dynamic>;
      expect(raw['format'], StudioOsClipboardEnvelope.formatId);
      expect(raw['projectId'], 'proj-1');
      expect(raw['schemaVersion'], StudioOsClipboardEnvelope.supportedSchemaVersion);
      expect(raw['clipIds'], ['clip-a', 'clip-b']);
      expect(raw['payloadHash'], 'sha256:abc123');

      final pasteResult = await controller.readClipsForPaste(
        currentProjectId: 'proj-1',
        existingClipIds: const {'clip-a', 'clip-b', 'clip-c'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(pasteResult.isOk, isTrue);
      expect(pasteResult.envelope!.clipIds, ['clip-a', 'clip-b']);
      expect(pasteResult.envelope!.payloadHash, 'sha256:abc123');
      expect(adapter.readCount, 1);
    });

    test('same-project paste honestly refuses when original clipIds were deleted without uncaught exception', () async {
      final adapter = MemoryOsClipboardAdapter();
      final controller = StudioOsClipboardController(adapter: adapter);

      await controller.copyClips(
        projectId: 'proj-1',
        clipIds: const ['clip-a', 'clip-deleted'],
        payloadHash: 'sha256:abc123',
        gestureActive: false,
      );

      final pasteResult = await controller.readClipsForPaste(
        currentProjectId: 'proj-1',
        existingClipIds: const {'clip-a'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(pasteResult.isOk, isFalse);
      expect(pasteResult.errorCode, 'CLIP_NOT_FOUND');
      expect(pasteResult.message, contains('clip-deleted'));
    });

    test('cross-project paste refuses CROSS_PROJECT_CLIPBOARD_UNSUPPORTED', () async {
      final adapter = MemoryOsClipboardAdapter();
      final controller = StudioOsClipboardController(adapter: adapter);

      await controller.copyClips(
        projectId: 'proj-1',
        clipIds: const ['clip-a'],
        payloadHash: 'sha256:abc123',
        gestureActive: false,
      );

      final pasteResult = await controller.readClipsForPaste(
        currentProjectId: 'proj-2',
        existingClipIds: const {'clip-a'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(pasteResult.isOk, isFalse);
      expect(pasteResult.errorCode, 'CROSS_PROJECT_CLIPBOARD_UNSUPPORTED');
    });

    test('corrupt JSON, wrong schemaVersion, or hash mismatch refuses OS_CLIPBOARD_PAYLOAD_INVALID', () async {
      final adapter = MemoryOsClipboardAdapter(initialText: '{not-valid-json');
      final controller = StudioOsClipboardController(adapter: adapter);

      final corrupt = await controller.readClipsForPaste(
        currentProjectId: 'proj-1',
        existingClipIds: const {'clip-a'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(corrupt.isOk, isFalse);
      expect(corrupt.errorCode, 'OS_CLIPBOARD_PAYLOAD_INVALID');

      adapter.text = jsonEncode({
        'format': 'studio.clip.v1',
        'projectId': 'proj-1',
        'schemaVersion': 10,
        'clipIds': ['clip-a'],
        'payloadHash': 'sha256:abc123',
      });
      final badSchema = await controller.readClipsForPaste(
        currentProjectId: 'proj-1',
        existingClipIds: const {'clip-a'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(badSchema.isOk, isFalse);
      expect(badSchema.errorCode, 'OS_CLIPBOARD_PAYLOAD_INVALID');

      adapter.text = jsonEncode({
        'format': 'studio.clip.v1',
        'projectId': 'proj-1',
        'schemaVersion': 9,
        'clipIds': ['clip-a'],
        'payloadHash': 'sha256:tampered',
      });
      final badHash = await controller.readClipsForPaste(
        currentProjectId: 'proj-1',
        existingClipIds: const {'clip-a'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(badHash.isOk, isFalse);
      expect(badHash.errorCode, 'OS_CLIPBOARD_PAYLOAD_INVALID');
    });

    test('permission denied refuses OS_CLIPBOARD_PERMISSION_DENIED on both read and write', () async {
      final adapter = MemoryOsClipboardAdapter(
        readError: PlatformException(code: 'NotAllowedError', message: 'denied'),
        writeError: PlatformException(code: 'NotAllowedError', message: 'denied'),
      );
      final controller = StudioOsClipboardController(adapter: adapter);

      final writeRes = await controller.copyClips(
        projectId: 'proj-1',
        clipIds: const ['clip-a'],
        payloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(writeRes.isOk, isFalse);
      expect(writeRes.errorCode, 'OS_CLIPBOARD_PERMISSION_DENIED');

      final readRes = await controller.readClipsForPaste(
        currentProjectId: 'proj-1',
        existingClipIds: const {'clip-a'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: false,
      );
      expect(readRes.isOk, isFalse);
      expect(readRes.errorCode, 'OS_CLIPBOARD_PERMISSION_DENIED');
    });

    test('active gesture blocks OS clipboard with GESTURE_IN_PROGRESS without touching adapter', () async {
      final adapter = MemoryOsClipboardAdapter();
      final controller = StudioOsClipboardController(adapter: adapter);

      final copyRes = await controller.copyClips(
        projectId: 'proj-1',
        clipIds: const ['clip-a'],
        payloadHash: 'sha256:abc123',
        gestureActive: true,
      );
      expect(copyRes.isOk, isFalse);
      expect(copyRes.errorCode, 'GESTURE_IN_PROGRESS');
      expect(adapter.writeCount, 0);

      final pasteRes = await controller.readClipsForPaste(
        currentProjectId: 'proj-1',
        existingClipIds: const {'clip-a'},
        expectedPayloadHash: 'sha256:abc123',
        gestureActive: true,
      );
      expect(pasteRes.isOk, isFalse);
      expect(pasteRes.errorCode, 'GESTURE_IN_PROGRESS');
      expect(adapter.readCount, 0);
    });
  });

  group('StudioOsClipboardController — caption plain-text context', () {
    test('preserves UTF-8 newlines, emoji/ZWJ, and RTL text verbatim', () async {
      final adapter = MemoryOsClipboardAdapter();
      final controller = StudioOsClipboardController(adapter: adapter);
      const sample = 'Line 1 🎬👨‍👩‍👧‍👦\nمرحبا بالعالم\r\nשלום עולם\u200F';

      final writeRes = await controller.copyCaptionPlainText(
        text: sample,
        gestureActive: false,
      );
      expect(writeRes.isOk, isTrue);

      final readRes = await controller.pasteCaptionPlainText(
        captionEditingFocused: true,
        captionTrackLocked: false,
        gestureActive: false,
      );
      expect(readRes.isOk, isTrue);
      expect(readRes.plainText, sample);
    });

    test('locked caption track refuses FIELD_LOCKED without reading OS clipboard', () async {
      final adapter = MemoryOsClipboardAdapter(initialText: 'Hello');
      final controller = StudioOsClipboardController(adapter: adapter);

      final readRes = await controller.pasteCaptionPlainText(
        captionEditingFocused: true,
        captionTrackLocked: true,
        gestureActive: false,
      );
      expect(readRes.isOk, isFalse);
      expect(readRes.errorCode, 'FIELD_LOCKED');
      expect(adapter.readCount, 0);
    });

    test('unfocused caption editor refuses CAPTION_EDIT_NOT_FOCUSED without reading OS clipboard', () async {
      final adapter = MemoryOsClipboardAdapter(initialText: 'Hello');
      final controller = StudioOsClipboardController(adapter: adapter);

      final readRes = await controller.pasteCaptionPlainText(
        captionEditingFocused: false,
        captionTrackLocked: false,
        gestureActive: false,
      );
      expect(readRes.isOk, isFalse);
      expect(readRes.errorCode, 'CAPTION_EDIT_NOT_FOCUSED');
      expect(adapter.readCount, 0);
    });
  });
}
