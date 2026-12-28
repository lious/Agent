import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/os_clipboard.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

MediaBinEntry _makeVideoMedia(String assetId, String name, int durationUs) =>
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: assetId,
        sourceHash: 'a' * 64,
        uri: '/tmp/$name',
        durationUs: durationUs,
      ),
      name: name,
      type: MediaBinType.video,
    );

void _seedClips(DesktopWorkbenchSession session, List<WorkbenchClip> clips) {
  session.commitProfessional(
    const {},
    clips: clips,
    tracks: session.tracks,
    message: 'seed',
  );
}

final class _PendingOsClipboardAdapter implements StudioOsClipboardAdapter {
  Completer<String?>? readCompleter;
  Completer<void>? writeCompleter;
  String? lastWritten;
  int readCount = 0;
  int writeCount = 0;

  @override
  Future<String?> readPlainText() {
    readCount++;
    final completer = readCompleter;
    if (completer != null) {
      return completer.future;
    }
    return Future<String?>.value(lastWritten);
  }

  @override
  Future<void> writePlainText(String text) {
    writeCount++;
    lastWritten = text;
    final completer = writeCompleter;
    if (completer != null) {
      return completer.future;
    }
    return Future<void>.value();
  }
}

void main() {
  group('Group B OS clipboard workbench wiring (R3)', () {
    testWidgets(
      'T1: same-project OS clipboard round-trip, 1-step undo/redo, audio metadata, and >=48dp buttons',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final memoryAdapter = MemoryOsClipboardAdapter();
        final session = DesktopWorkbenchSession(
          osClipboardAdapter: memoryAdapter,
        );
        session.bindDraft(draftId: 'draft-b-t1');
        final media = _makeVideoMedia('media-b-t1', 'clip-t1.mp4', 4000000);
        _seedClips(session, [
          WorkbenchClip(
            id: 'clip-t1-a',
            trackId: 'V1',
            label: '镜头 A',
            startUs: 0,
            durationUs: 4000000,
            sourceInUs: 0,
            rate: 1,
            assetId: media.id,
            gainDb: -7.5,
            muted: true,
          ),
        ]);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 1200,
                height: 400,
                child: ProTimelineEditor(session: session),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final copyFinder = find.byKey(const Key('pro-timeline-copy'));
        final pasteFinder = find.byKey(const Key('pro-timeline-paste'));
        expect(copyFinder, findsOneWidget);
        expect(pasteFinder, findsOneWidget);
        expect(tester.getSize(copyFinder).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(copyFinder).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(pasteFinder).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(pasteFinder).height, greaterThanOrEqualTo(48));

        // Paste button must stay enabled even when hasClipboard is false.
        expect(session.hasClipboard, isFalse);
        final pasteButton = tester.widget<TextButton>(pasteFinder);
        expect(pasteButton.onPressed, isNotNull);

        session.selectClip('clip-t1-a');
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();

        expect(memoryAdapter.writeCount, 1);
        expect(session.osClipboardErrorCode, isNull);
        final envelope = StudioOsClipboardEnvelope.tryDecode(
          memoryAdapter.text ?? '',
        );
        expect(envelope, isNotNull);
        expect(envelope!.projectId, session.professional.nleDocument.projectId);
        expect(envelope.clipIds, ['clip-t1-a']);
        expect(envelope.payloadHash, session.clipboard!.payload.hash);

        final idsBeforePaste = {for (final c in session.clips) c.id};
        session.scrubTo(10000000);
        await tester.tap(pasteFinder);
        await tester.pumpAndSettle();

        expect(memoryAdapter.readCount, 1);
        expect(session.osClipboardErrorCode, isNull);
        final pasted = session.clips.singleWhere(
          (c) => !idsBeforePaste.contains(c.id),
        );
        expect(pasted.assetId, media.id);
        expect(pasted.gainDb, -7.5);
        expect(pasted.muted, isTrue);

        session.undo();
        expect(session.clips.any((c) => c.id == pasted.id), isFalse);
        expect(session.clips.length, idsBeforePaste.length);

        session.redo();
        final redone = session.clips.singleWhere((c) => c.id == pasted.id);
        expect(redone.assetId, media.id);
        expect(redone.gainDb, -7.5);
        expect(redone.muted, isTrue);
      },
    );

    test('T2: cross-project OS clipboard envelope is refused without mutating document or undo', () async {
      final memoryAdapter = MemoryOsClipboardAdapter();
      final session = DesktopWorkbenchSession(
        osClipboardAdapter: memoryAdapter,
      );
      session.bindDraft(draftId: 'draft-b-t2');
      final otherEnvelope = StudioOsClipboardEnvelope(
        projectId: 'other-project-id',
        schemaVersion: StudioOsClipboardEnvelope.supportedSchemaVersion,
        clipIds: const ['clip-v1'],
        payloadHash: 'hash-other',
      );
      memoryAdapter.text = otherEnvelope.encode();

      final revBefore = session.professional.nleDocument.revision;
      final countBefore = session.clips.length;
      final canUndoBefore = session.canUndo;

      final ok = await session.pasteClipsFromOsClipboard();
      expect(ok, isFalse);
      expect(session.osClipboardErrorCode, 'CROSS_PROJECT_CLIPBOARD_UNSUPPORTED');
      expect(session.editMessage, contains('CROSS_PROJECT_CLIPBOARD_UNSUPPORTED'));
      expect(session.professional.nleDocument.revision, revBefore);
      expect(session.clips.length, countBefore);
      expect(session.canUndo, canUndoBefore);
    });

    test('T3: empty, corrupt, missing-field, and stale-after-clear payloads are refused with OS_CLIPBOARD_PAYLOAD_INVALID', () async {
      final memoryAdapter = MemoryOsClipboardAdapter();
      final session = DesktopWorkbenchSession(
        osClipboardAdapter: memoryAdapter,
      );
      session.bindDraft(draftId: 'draft-b-t3');

      final revBefore = session.professional.nleDocument.revision;
      final countBefore = session.clips.length;

      for (final raw in <String?>[
        '',
        'not-json-at-all',
        '{"format":"studio.clip.v1","projectId":"p1"}',
      ]) {
        memoryAdapter.text = raw;
        final ok = await session.pasteClipsFromOsClipboard();
        expect(ok, isFalse);
        expect(session.osClipboardErrorCode, 'OS_CLIPBOARD_PAYLOAD_INVALID');
        expect(session.editMessage, contains('OS_CLIPBOARD_PAYLOAD_INVALID'));
        expect(session.professional.nleDocument.revision, revBefore);
        expect(session.clips.length, countBefore);
      }

      // Copy, then clearClipboard() (close/reopen) while OS clipboard keeps old envelope
      session.selectClip(session.clips.first.id);
      expect(await session.copySelectedClipsToOsClipboard(), isTrue);
      expect(memoryAdapter.text, isNotNull);

      session.clearClipboard();
      expect(session.clipboard, isNull);

      final okAfterClear = await session.pasteClipsFromOsClipboard();
      expect(okAfterClear, isFalse);
      expect(session.osClipboardErrorCode, 'OS_CLIPBOARD_PAYLOAD_INVALID');
      expect(session.editMessage, contains('OS_CLIPBOARD_PAYLOAD_INVALID'));
      expect(session.professional.nleDocument.revision, revBefore);
      expect(session.clips.length, countBefore);
    });

    test('T4: deleted source clip is refused with CLIP_NOT_FOUND without mutating document', () async {
      final memoryAdapter = MemoryOsClipboardAdapter();
      final session = DesktopWorkbenchSession(
        osClipboardAdapter: memoryAdapter,
      );
      session.bindDraft(draftId: 'draft-b-t4');

      final targetId = session.clips.first.id;
      session.selectClip(targetId);
      expect(await session.copySelectedClipsToOsClipboard(), isTrue);

      // Remove source clip from project
      session.selectClip(targetId);
      session.deleteSelected();
      expect(session.clips.any((c) => c.id == targetId), isFalse);

      final revBefore = session.professional.nleDocument.revision;
      final countBefore = session.clips.length;

      final ok = await session.pasteClipsFromOsClipboard();
      expect(ok, isFalse);
      expect(session.osClipboardErrorCode, 'CLIP_NOT_FOUND');
      expect(session.editMessage, contains('CLIP_NOT_FOUND'));
      expect(session.professional.nleDocument.revision, revBefore);
      expect(session.clips.length, countBefore);
    });

    test('T5: permission denied on write and read is reported honestly', () async {
      final memoryAdapter = MemoryOsClipboardAdapter(
        writeError: PlatformException(code: 'denied', message: 'write denied'),
      );
      final session = DesktopWorkbenchSession(
        osClipboardAdapter: memoryAdapter,
      );
      session.bindDraft(draftId: 'draft-b-t5');

      session.selectClip(session.clips.first.id);
      final copyOk = await session.copySelectedClipsToOsClipboard();
      expect(copyOk, isFalse);
      expect(session.osClipboardErrorCode, 'OS_CLIPBOARD_PERMISSION_DENIED');
      expect(session.clipboard, isNotNull);
      expect(session.editMessage, contains('OS_CLIPBOARD_PERMISSION_DENIED'));

      memoryAdapter.writeError = null;
      memoryAdapter.readError = PlatformException(
        code: 'denied',
        message: 'read denied',
      );
      final revBefore = session.professional.nleDocument.revision;
      final countBefore = session.clips.length;

      final pasteOk = await session.pasteClipsFromOsClipboard();
      expect(pasteOk, isFalse);
      expect(session.osClipboardErrorCode, 'OS_CLIPBOARD_PERMISSION_DENIED');
      expect(session.editMessage, contains('OS_CLIPBOARD_PERMISSION_DENIED'));
      expect(session.professional.nleDocument.revision, revBefore);
      expect(session.clips.length, countBefore);
    });

    test('T6: gestureActive blocks copy/paste before OS I/O, and gesture starting mid-read aborts paste', () async {
      final memoryAdapter = MemoryOsClipboardAdapter();
      final session = DesktopWorkbenchSession(
        osClipboardAdapter: memoryAdapter,
      );
      session.bindDraft(draftId: 'draft-b-t6');
      session.selectClip(session.clips.first.id);

      expect(
        await session.copySelectedClipsToOsClipboard(gestureActive: true),
        isFalse,
      );
      expect(session.osClipboardErrorCode, 'GESTURE_IN_PROGRESS');
      expect(memoryAdapter.writeCount, 0);
      expect(memoryAdapter.readCount, 0);

      expect(
        await session.pasteClipsFromOsClipboard(gestureActive: true),
        isFalse,
      );
      expect(session.osClipboardErrorCode, 'GESTURE_IN_PROGRESS');
      expect(memoryAdapter.writeCount, 0);
      expect(memoryAdapter.readCount, 0);

      // Copy cleanly first so OS envelope is valid
      expect(await session.copySelectedClipsToOsClipboard(), isTrue);
      final validRaw = memoryAdapter.text!;

      final pending = _PendingOsClipboardAdapter();
      pending.readCompleter = Completer<String?>();
      session.osClipboardAdapter = pending;

      var gestureNow = false;
      final revBefore = session.professional.nleDocument.revision;
      final countBefore = session.clips.length;
      session.scrubTo(10000000);

      final pasteFuture = session.pasteClipsFromOsClipboard(
        isGestureActive: () => gestureNow,
      );
      expect(session.isOsClipboardBusy, isTrue);

      gestureNow = true;
      pending.readCompleter!.complete(validRaw);
      final ok = await pasteFuture;

      expect(ok, isFalse);
      expect(session.isOsClipboardBusy, isFalse);
      expect(session.osClipboardErrorCode, 'GESTURE_IN_PROGRESS');
      expect(session.professional.nleDocument.revision, revBefore);
      expect(session.clips.length, countBefore);
    });

    test('T7: async race on draft switch and clearClipboard during pending readPlainText', () async {
      final pending = _PendingOsClipboardAdapter();
      final session = DesktopWorkbenchSession(osClipboardAdapter: pending);
      session.bindDraft(draftId: 'draft-b-t7-a');
      session.selectClip(session.clips.first.id);
      expect(await session.copySelectedClipsToOsClipboard(), isTrue);
      final validRaw = pending.lastWritten!;

      // Case A: switch boundDraftId while readPlainText is pending
      pending.readCompleter = Completer<String?>();
      final pasteSwitchFuture = session.pasteClipsFromOsClipboard();
      expect(session.isOsClipboardBusy, isTrue);

      session.bindDraft(draftId: 'draft-b-t7-b');
      final newDraftRev = session.professional.nleDocument.revision;
      final newDraftCount = session.clips.length;
      expect(session.osClipboardStatus, isNull);
      expect(session.osClipboardErrorCode, isNull);

      pending.readCompleter!.complete(validRaw);
      expect(await pasteSwitchFuture, isFalse);
      expect(session.isOsClipboardBusy, isFalse);
      expect(session.professional.nleDocument.revision, newDraftRev);
      expect(session.clips.length, newDraftCount);
      expect(session.osClipboardStatus, isNull);
      expect(session.osClipboardErrorCode, isNull);
      expect(session.editMessage, isNull);

      // Case B: clearClipboard while readPlainText is pending
      session.selectClip(session.clips.first.id);
      pending.readCompleter = null;
      expect(await session.copySelectedClipsToOsClipboard(), isTrue);
      final validRawB = pending.lastWritten!;

      pending.readCompleter = Completer<String?>();
      final pasteClearFuture = session.pasteClipsFromOsClipboard();
      session.clearClipboard();
      session.editMessage = 'cleared-sentinel';

      pending.readCompleter!.complete(validRawB);
      expect(await pasteClearFuture, isFalse);
      expect(session.isOsClipboardBusy, isFalse);
      expect(session.osClipboardStatus, isNull);
      expect(session.osClipboardErrorCode, isNull);
      expect(session.editMessage, 'cleared-sentinel');
    });

    test('T7b (session): copy pending + clearClipboard suppresses both success and permission-error writeback', () async {
      for (final shouldFail in [false, true]) {
        final pending = _PendingOsClipboardAdapter();
        final session = DesktopWorkbenchSession(osClipboardAdapter: pending);
        session.bindDraft(draftId: 'draft-b-t7b-copy-$shouldFail');
        session.selectClip(session.clips.first.id);

        pending.writeCompleter = Completer<void>();
        final draftBefore = session.boundDraftId;
        final copyFuture = session.copySelectedClipsToOsClipboard();
        expect(session.isOsClipboardBusy, isTrue);

        // Simulate close project: clearClipboard() without changing boundDraftId
        session.clearClipboard();
        session.editMessage = 'after-close';
        expect(session.boundDraftId, draftBefore);

        if (shouldFail) {
          pending.writeCompleter!.completeError(
            PlatformException(code: 'denied', message: 'write denied'),
          );
        } else {
          pending.writeCompleter!.complete();
        }

        expect(await copyFuture, isFalse);
        expect(session.isOsClipboardBusy, isFalse);
        expect(session.clipboard, isNull);
        expect(session.osClipboardStatus, isNull);
        expect(session.osClipboardErrorCode, isNull);
        expect(session.editMessage, 'after-close');
      }
    });

    testWidgets(
      'T7b (shell): copy pending across close and reopen same draft suppresses success and permission-error writeback without restoring clipboard',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        for (final shouldFail in [false, true]) {
          final pending = _PendingOsClipboardAdapter();
          final appKey = GlobalKey<StudioDesktopShellAppState>();
          await tester.pumpWidget(
            StudioDesktopShellApp(
              key: appKey,
              osClipboardAdapter: pending,
            ),
          );
          await tester.pumpAndSettle();

          final state = appKey.currentState!;
          final draft = state.drafts.create(kind: CreationDraftKind.video);
          await state.openWorkbench(draft);
          await tester.pumpAndSettle();

          final draftIdBefore = state.session.boundDraftId;
          state.session.selectClip(state.session.clips.first.id);

          pending.writeCompleter = Completer<void>();
          final copyFuture = state.session.copySelectedClipsToOsClipboard();
          expect(state.session.isOsClipboardBusy, isTrue);

          // Close project via openHub (calls clearClipboard) and reopen same draft
          state.openHub();
          await tester.pumpAndSettle();
          await state.openWorkbench(draft);
          await tester.pumpAndSettle();

          expect(state.session.boundDraftId, draftIdBefore);
          expect(state.session.clipboard, isNull);
          final msgBeforeComplete = state.session.editMessage;

          if (shouldFail) {
            pending.writeCompleter!.completeError(
              PlatformException(code: 'denied', message: 'write denied'),
            );
          } else {
            pending.writeCompleter!.complete();
          }

          expect(await copyFuture, isFalse);
          expect(state.session.isOsClipboardBusy, isFalse);
          expect(state.session.clipboard, isNull);
          expect(state.session.osClipboardStatus, isNull);
          expect(state.session.osClipboardErrorCode, isNull);
          expect(state.session.editMessage, msgBeforeComplete);
        }
      },
    );

    test('T7b (paste): pending readPlainText with non-empty and empty session clipboard suppresses writeback on clearClipboard, and empty without clear writes honest refusal', () async {
      // 1. Non-empty startSnap + clearClipboard while boundDraftId & projectGeneration unchanged
      {
        final pending = _PendingOsClipboardAdapter();
        final session = DesktopWorkbenchSession(osClipboardAdapter: pending);
        session.bindDraft(draftId: 'draft-b-t7b-paste-nonempty');
        session.selectClip(session.clips.first.id);
        expect(await session.copySelectedClipsToOsClipboard(), isTrue);
        final validRaw = pending.lastWritten!;

        final draftBefore = session.boundDraftId;
        final genBefore = session.projectGeneration;
        pending.readCompleter = Completer<String?>();
        final pasteFuture = session.pasteClipsFromOsClipboard();
        expect(session.isOsClipboardBusy, isTrue);

        session.clearClipboard();
        session.editMessage = 'closed-nonempty';
        expect(session.boundDraftId, draftBefore);
        expect(session.projectGeneration, genBefore);

        pending.readCompleter!.complete(validRaw);
        expect(await pasteFuture, isFalse);
        expect(session.isOsClipboardBusy, isFalse);
        expect(session.osClipboardStatus, isNull);
        expect(session.osClipboardErrorCode, isNull);
        expect(session.editMessage, 'closed-nonempty');
      }

      // 2. Empty startSnap + clearClipboard while boundDraftId & projectGeneration unchanged
      for (final shouldFail in [false, true]) {
        final pending = _PendingOsClipboardAdapter();
        final session = DesktopWorkbenchSession(osClipboardAdapter: pending);
        session.bindDraft(draftId: 'draft-b-t7b-paste-empty-$shouldFail');
        expect(session.clipboard, isNull);

        final draftBefore = session.boundDraftId;
        final genBefore = session.projectGeneration;
        final epochBefore = session.clipboardClearEpoch;
        pending.readCompleter = Completer<String?>();
        final pasteFuture = session.pasteClipsFromOsClipboard();
        expect(session.isOsClipboardBusy, isTrue);

        session.clearClipboard();
        session.editMessage = 'closed-empty';
        expect(session.boundDraftId, draftBefore);
        expect(session.projectGeneration, genBefore);
        expect(session.clipboardClearEpoch, epochBefore + 1);

        if (shouldFail) {
          pending.readCompleter!.completeError(
            PlatformException(code: 'denied', message: 'read denied'),
          );
        } else {
          pending.readCompleter!.complete('');
        }

        expect(await pasteFuture, isFalse);
        expect(session.isOsClipboardBusy, isFalse);
        expect(session.osClipboardStatus, isNull);
        expect(session.osClipboardErrorCode, isNull);
        expect(session.editMessage, 'closed-empty');
      }

      // 3. Empty startSnap + NO clear during await -> honest refusal written
      {
        final pending = _PendingOsClipboardAdapter();
        final session = DesktopWorkbenchSession(osClipboardAdapter: pending);
        session.bindDraft(draftId: 'draft-b-t7b-paste-empty-honest');
        expect(session.clipboard, isNull);

        pending.readCompleter = Completer<String?>();
        final pasteFuture = session.pasteClipsFromOsClipboard();
        pending.readCompleter!.complete('');

        expect(await pasteFuture, isFalse);
        expect(session.isOsClipboardBusy, isFalse);
        expect(session.osClipboardErrorCode, 'OS_CLIPBOARD_PAYLOAD_INVALID');
        expect(session.osClipboardStatus, isNotNull);
        expect(session.editMessage, contains('OS_CLIPBOARD_PAYLOAD_INVALID'));
      }
    });

    testWidgets('T8: no background polling when mounting shell, opening workbench, selecting clips, and pumping frames', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final memoryAdapter = MemoryOsClipboardAdapter();
      final appKey = GlobalKey<StudioDesktopShellAppState>();
      await tester.pumpWidget(
        StudioDesktopShellApp(
          key: appKey,
          osClipboardAdapter: memoryAdapter,
        ),
      );
      await tester.pumpAndSettle();

      final state = appKey.currentState!;
      final draft = state.drafts.create(kind: CreationDraftKind.video);
      await state.openWorkbench(draft);
      await tester.pumpAndSettle();

      state.session.selectClip(state.session.clips.first.id);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      expect(memoryAdapter.readCount, 0);
      expect(memoryAdapter.writeCount, 0);
    });

    test('T9: existing sync copySelectedClipsToClipboard and pasteClipboardAtPlayhead keep T10 semantics with zero OS clipboard I/O', () {
      final memoryAdapter = MemoryOsClipboardAdapter();
      final session = DesktopWorkbenchSession(
        osClipboardAdapter: memoryAdapter,
      );
      session.bindDraft(draftId: 'draft-b-t9');
      final targetId = session.clips.first.id;
      session.selectClip(targetId);

      expect(session.copySelectedClipsToClipboard(), isTrue);
      expect(session.hasClipboard, isTrue);

      session.scrubTo(10000000);
      final countBefore = session.clips.length;
      expect(session.pasteClipboardAtPlayhead(mode: 'reject'), isTrue);
      expect(session.clips.length, countBefore + 1);

      expect(memoryAdapter.readCount, 0);
      expect(memoryAdapter.writeCount, 0);
    });
  });
}
