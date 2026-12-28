import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/project_asset_resolver.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/creation_drafts_storage.dart';
import 'package:studio_editor_ui/draft_save_scheduler.dart';
import 'package:studio_editor_ui/draft_save_status_pill.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

MediaBinEntry _videoEntry({
  required String id,
  required String uri,
  required String hash,
  String name = 'clip.mp4',
  bool offline = false,
}) => MediaBinEntry(
  name: name,
  type: MediaBinType.video,
  offline: offline,
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: uri,
    durationUs: 3000000,
  ),
);

final class _FakeDraftsStorage implements CreationDraftsStorage {
  String? raw;
  int writeCalls = 0;
  bool failWrites = false;
  Completer<void>? writeGate;

  @override
  Future<String?> read() async => raw;

  @override
  Future<void> write(String json) async {
    writeCalls++;
    if (writeGate != null) {
      await writeGate!.future;
    }
    if (failWrites) {
      throw StateError('DISK_FULL');
    }
    raw = json;
  }
}

final class _FakeRecoveryStore implements AutosaveRecoveryStorePort {
  final Map<String, List<WorkbenchAutosaveRecord>> byDraft = {};
  bool unavailable = false;
  String? unavailableReason;
  int saveCalls = 0;

  @override
  Future<void> saveRecords({
    required String draftId,
    String? projectRoot,
    required List<WorkbenchAutosaveRecord> records,
  }) async {
    saveCalls++;
    if (unavailable) throw StateError('RECOVERY_STORE_UNAVAILABLE');
    byDraft[draftId] = List<WorkbenchAutosaveRecord>.from(records);
  }

  @override
  Future<AutosaveRecoveryLoadResult> loadRecords({
    required String draftId,
    String? projectRoot,
  }) async {
    if (unavailable) {
      return AutosaveRecoveryLoadResult(
        records: const [],
        unavailable: true,
        unavailableReason: unavailableReason ?? '浏览器站点数据已清理',
      );
    }
    return AutosaveRecoveryLoadResult(
      records: List<WorkbenchAutosaveRecord>.from(byDraft[draftId] ?? const []),
    );
  }
}

final class _FakeWebMediaByteStore implements WebMediaByteStoragePort {
  final Map<String, Uint8List> _store = {};
  bool quotaExceeded = false;
  int _blobSeq = 0;

  String _k(String draftId, String relativePath) => '$draftId::$relativePath';

  @override
  Future<void> putAssetBytes({
    required String draftId,
    required String relativePath,
    required String contentHash,
    required Uint8List bytes,
  }) async {
    if (quotaExceeded) {
      throw const WebMediaStorageQuotaException('QuotaExceededError');
    }
    _store[_k(draftId, relativePath)] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> getAssetBytes({
    required String draftId,
    required String relativePath,
    String? contentHash,
  }) async {
    if (quotaExceeded) {
      throw const WebMediaStorageQuotaException('QuotaExceededError');
    }
    return _store[_k(draftId, relativePath)];
  }

  @override
  Future<void> deleteDraftAssets(String draftId) async {
    _store.removeWhere((k, _) => k.startsWith('$draftId::'));
  }

  @override
  String createRuntimeBlobUrl(Uint8List bytes, {String? mimeType}) {
    return 'blob:https://studio.local/obj-${++_blobSeq}';
  }
}

final class _RecordingArchivePort implements WorkbenchArchivePort {
  Map<String, dynamic>? lastProjectJson;
  Map<String, String>? lastRuntimeSourcePaths;
  int packCalls = 0;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  }) async {
    packCalls++;
    lastProjectJson = projectJson;
    lastRuntimeSourcePaths = Map<String, String>.from(runtimeSourcePaths);
    return WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationPath);
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async => const WorkbenchArchiveUiOutcome(ok: true);
}

void main() {
  group('Group A Step 2 (T13–T18): Portability, Autosave, Recovery, Web & Archive', () {
    test('T13/T14: relative path roundtrip, uncollected external media privacy, and collectExternalMedia', () async {
      final session = DesktopWorkbenchSession()..projectRoot = '/sandbox/device-a/proj1';
      final extEntry = _videoEntry(
        id: 'm-ext',
        uri: '/external/drive/raw_clip.mp4',
        hash: 'a' * 64,
      );
      session.putMedia(extEntry);

      expect(session.hasUncollectedExternalMedia, isTrue);
      final saved = session.toProjectJson();
      // No absolute path written to portable project JSON.
      expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved), isEmpty);
      expect(jsonEncode(saved), isNot(contains('/external/drive')));
      // Machine-private runtime source map still knows how to locate external file for archive.
      final runtimeMap = session.runtimeSourcePathsForArchive();
      expect(runtimeMap.values, contains('/external/drive/raw_clip.mp4'));

      // Collect external media into projectRoot in one undo step.
      final report = await session.collectExternalMedia((
        entry, {
        required String projectRoot,
        bool Function()? isCancelled,
      }) async {
        return entry.copyWith(
          source: MediaCacheSource(
            assetId: entry.source.assetId,
            sourceHash: entry.source.sourceHash,
            uri: '$projectRoot/originals/${entry.source.sourceHash}.mp4',
            durationUs: entry.source.durationUs,
          ),
          offline: false,
        );
      });
      expect(report.collectedIds, ['m-ext']);
      expect(session.hasUncollectedExternalMedia, isFalse);

      // Move projectRoot to a new device path and reload.
      final savedCollected = session.toProjectJson();
      expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(savedCollected), isEmpty);
      final moved = DesktopWorkbenchSession()..projectRoot = '/sandbox/device-b/proj1';
      expect(moved.restoreProjectJson(savedCollected), isTrue);
      expect(moved.media.first.source.uri, '/sandbox/device-b/proj1/originals/${'a' * 64}.mp4');
      expect(moved.media.first.offline, isFalse);
    });

    test('T14: unrecoverable external asset reference fails clearly on save', () {
      final session = DesktopWorkbenchSession()..projectRoot = '/sandbox/proj';
      // MediaCacheSource rejects non-SHA256 hashes at construction.
      expect(
        () => _videoEntry(id: 'm-bad', uri: '/external/nohash.mp4', hash: ''),
        throwsA(isA<MediaCacheException>()),
      );
      // Caption sidecar with traversal id cannot produce a portable fallback path.
      session.putCaptionSidecar(
        const WorkbenchCaptionSidecar(
          id: '../escape',
          uri: '/external/sub.srt',
          format: 'srt',
          hash: '',
        ),
      );
      expect(() => session.toProjectJson(), throwsA(isA<ProjectAssetPathException>()));
    });

    test('T14: batchRelinkOfflineMedia collects via mediaCollector and records ONE undo step', () async {
      final session = DesktopWorkbenchSession()..projectRoot = '/sandbox/proj';
      session.putMedia(_videoEntry(id: 'm1', uri: '/old/a.mp4', hash: '1' * 64, name: 'a.mp4', offline: true));
      session.putMedia(_videoEntry(id: 'm2', uri: '/old/b.mp4', hash: '2' * 64, name: 'b.mp4', offline: true));
      final undoBefore = session.undoDepth;
      var collectCalls = 0;
      session.mediaCollector = (entry, {required String projectRoot, bool Function()? isCancelled}) async {
        collectCalls++;
        return entry.copyWith(
          source: MediaCacheSource(
            assetId: entry.source.assetId,
            sourceHash: entry.source.sourceHash,
            uri: '$projectRoot/originals/${entry.source.sourceHash}.mp4',
            durationUs: entry.source.durationUs,
          ),
          offline: false,
        );
      };

      final report = await session.batchRelinkOfflineMedia(
        candidatePaths: ['/newdir/a.mp4', '/newdir/b.mp4'],
        probe: (p) async => _videoEntry(
          id: 'probe',
          uri: p,
          hash: p.endsWith('a.mp4') ? '1' * 64 : '2' * 64,
          name: p.split('/').last,
        ),
      );
      expect(report.relinkedIds, ['m1', 'm2']);
      expect(collectCalls, 2);
      expect(session.undoDepth, undoBefore + 1);
      expect(session.media.every((e) => e.source.uri.startsWith('/sandbox/proj/originals/')), isTrue);
    });

    test('T15: Web logical relative paths + byte storage restore and quota-exceeded offline', () async {
      final webStore = _FakeWebMediaByteStore();
      final session = DesktopWorkbenchSession()..webLogicalRelativePaths = true;
      final hash = 'c' * 64;
      session.putMedia(_videoEntry(id: 'm-web', uri: 'blob:https://studio.local/temp-1', hash: hash));
      final saved = session.toProjectJson();
      expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved), isEmpty);
      final savedUri = ((saved['media'] as List).first as Map)['uri'] as String;
      expect(savedUri, startsWith('originals/'));

      await webStore.putAssetBytes(
        draftId: 'web-draft-1',
        relativePath: savedUri,
        contentHash: hash,
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      );

      // Reload with bytes present -> restored to runtime blob URL and online.
      final reloaded = DesktopWorkbenchSession()..webLogicalRelativePaths = true;
      expect(reloaded.restoreProjectJson(saved), isTrue);
      final okReport = await reloaded.restoreWebMediaBytes(webStore, draftId: 'web-draft-1');
      expect(okReport.restoredCount, 1);
      expect(reloaded.media.first.offline, isFalse);
      expect(reloaded.media.first.source.uri, startsWith('blob:'));

      // Reload when storage quota exceeded / cleared -> marked offline with notice.
      webStore.quotaExceeded = true;
      final reloaded2 = DesktopWorkbenchSession()..webLogicalRelativePaths = true;
      expect(reloaded2.restoreProjectJson(saved), isTrue);
      final failReport = await reloaded2.restoreWebMediaBytes(webStore, draftId: 'web-draft-1');
      expect(failReport.offlineIds, ['m-web']);
      expect(failReport.quotaExceeded, isTrue);
      expect(reloaded2.media.first.offline, isTrue);
    });

    test('T16: DraftSaveScheduler preserves dirty flag when uncommitted snapshot returns null', () async {
      var uncommitted = true;
      var writes = 0;
      final scheduler = DraftSaveScheduler(
        idle: const Duration(milliseconds: 20),
        maximum: const Duration(milliseconds: 60),
        snapshotDocument: () => uncommitted
            ? null
            : const DraftSaveSnapshot(fingerprint: 'fp-1', payload: {'ok': true}),
        encodePayload: (p) async => jsonEncode(p),
        writeEncoded: (_) async => writes++, 
      );
      addTearDown(scheduler.dispose);

      scheduler.markChanged();
      await scheduler.flush();
      expect(writes, 0);
      expect(scheduler.isDirty, isTrue);

      uncommitted = false;
      await scheduler.flush();
      expect(writes, 1);
      expect(scheduler.isDirty, isFalse);
    });

    testWidgets('T16: Panel preview autosave writes pre-panel committed snapshot only', (tester) async {
      final storage = _FakeDraftsStorage();
      final recovery = _FakeRecoveryStore();
      late DesktopWorkbenchSession boundSession;
      await tester.pumpWidget(
        StudioDesktopShellApp(
          storage: storage,
          recoveryStore: recovery,
          projectRootForDraft: (id) => '/sandbox/$id',
          saveDebounceIdle: const Duration(milliseconds: 30),
          saveDebounceMax: const Duration(milliseconds: 80),
          onWorkbenchSessionBound: (s) => boundSession = s,
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));
      await state.openWorkbench(state.drafts.drafts.first);
      await tester.pumpAndSettle();

      // Make a committed edit BEFORE opening panel (not yet flushed).
      boundSession.setInPoint(500000);
      // Open panel and make an unapplied preview edit.
      boundSession.beginPanelSession(label: '调色');
      boundSession.setOutPoint(9000000);

      // Flush autosave while panel preview is open (simulating timer or background lifecycle).
      await state.flushSave();
      await tester.pump();

      expect(storage.raw, isNotNull);
      final decoded = jsonDecode(storage.raw!) as Map<String, dynamic>;
      final savedProj = (decoded['drafts'] as List).first['project'] as Map<String, dynamic>;
      // Committed pre-panel edit IS saved; unapplied panel preview is NOT saved!
      expect(savedProj['inPointUs'], 500000);
      expect(savedProj['outPointUs'], isNull);

      // Cancel panel -> disk still has committed state.
      boundSession.cancelPanelSession();
      await state.flushSave();
      expect(boundSession.outPointUs, isNull);
    });

    testWidgets('T17: Save failure and storage unavailable never report saved; draft switch stays on current draft on write error', (tester) async {
      // Part A: storage == null stays memoryOnly, never saved.
      await tester.pumpWidget(const StudioDesktopShellApp());
      await tester.pumpAndSettle();
      final memState = tester.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));
      await memState.openWorkbench(memState.drafts.drafts.first);
      await tester.pumpAndSettle();
      memState.session.setInPoint(123456);
      await memState.flushSave();
      await tester.pump();
      expect(memState.savePillState, DraftSavePillState.memoryOnly);
      expect(memState.session.autosaveRecords, isEmpty);

      // Part B: storage write failure prevents draft switch and records zero recovery records.
      final storage = _FakeDraftsStorage()..failWrites = true;
      final recovery = _FakeRecoveryStore();
      await tester.pumpWidget(
        StudioDesktopShellApp(
          storage: storage,
          recoveryStore: recovery,
          projectRootForDraft: (id) => '/sandbox/$id',
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));
      final d1 = state.drafts.drafts.first;
      final d2 = state.drafts.create(title: 'Second Draft');
      await state.openWorkbench(d1);
      await tester.pumpAndSettle();
      state.session.setInPoint(777000);

      // Attempt to switch to d2 while writes fail -> must stay on d1!
      await state.openWorkbench(d2);
      await tester.pump();
      expect(state.session.boundDraftId, d1.id);
      expect(state.savePillState, DraftSavePillState.error);
      expect(state.session.autosaveRecords, isEmpty);
      expect(recovery.saveCalls, 0);

      // Once storage recovers, switch succeeds and recovery record is persisted.
      storage.failWrites = false;
      await state.openWorkbench(d2);
      await tester.pumpAndSettle();
      expect(state.session.boundDraftId, d2.id);
      expect(recovery.byDraft[d1.id]?.length, 1);
    });

    testWidgets('T17 (Web): Recovery store unavailable shows honest notice', (tester) async {
      final storage = _FakeDraftsStorage();
      final recovery = _FakeRecoveryStore()..unavailable = true;
      await tester.pumpWidget(
        StudioDesktopShellApp(
          pairingIsWeb: true,
          storage: storage,
          recoveryStore: recovery,
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));
      await state.openWorkbench(state.drafts.drafts.first);
      await tester.pumpAndSettle();

      state.session.professional.runCrashRecoveryPlan();
      expect(state.session.autosaveRecoveryUnavailable, isTrue);
      expect(state.session.professional.snapshotRecoveryNote, contains('恢复记录不可用'));
    });

    testWidgets('T18: StreamingArchivePanel blocks packing while panel has unapplied edits and passes runtimeSourcePaths when clean', (tester) async {
      final session = DesktopWorkbenchSession()..projectRoot = '/sandbox/proj';
      session.putMedia(_videoEntry(id: 'm1', uri: '/external/raw.mp4', hash: 'd' * 64));
      final port = _RecordingArchivePort();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: StreamingArchivePanel(
              session: session,
              port: port,
              defaultArchivePath: '/tmp/out.zip',
            ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      if (find.byKey(StreamingArchivePanel.packButtonKey).evaluate().isEmpty) {
        await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
        await tester.pumpAndSettle();
      }
      // Open panel session with unapplied edit -> archive must refuse and show in-page prompt.
      session.beginPanelSession(label: '调色');
      session.setInPoint(100000);
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pumpAndSettle();
      expect(port.packCalls, 0);
      expect(find.textContaining('请先应用或取消'), findsOneWidget);

      // Cancel panel -> archive succeeds and passes runtimeSourcePaths separately.
      session.cancelPanelSession();
      await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
      await tester.pumpAndSettle();
      expect(port.packCalls, 1);
      expect(port.lastRuntimeSourcePaths?.values, contains('/external/raw.mp4'));
      expect(jsonEncode(port.lastProjectJson), isNot(contains('/external/raw.mp4')));
    });

    test('T14/T17: snapshot serialization failure emits DraftSaveStatus.error and keeps dirty flag', () async {
      var shouldFail = true;
      final statuses = <DraftSaveStatus>[];
      final scheduler = DraftSaveScheduler(
        snapshotDocument: () {
          if (shouldFail) {
            throw const ProjectAssetPathException(
              ProjectAssetPathErrorCode.invalid,
              'UNRECOVERABLE_EXTERNAL_ASSET',
            );
          }
          return const DraftSaveSnapshot(fingerprint: 'ok', payload: {'v': 1});
        },
        encodePayload: (p) async => jsonEncode(p),
        writeEncoded: (_) async {},
        onStatusChanged: (s, _) => statuses.add(s),
      );
      addTearDown(scheduler.dispose);

      scheduler.markChanged();
      await scheduler.flush();
      expect(scheduler.lastStatus, DraftSaveStatus.error);
      expect(scheduler.lastFlushFailed, isTrue);
      expect(scheduler.isDirty, isTrue);
      expect(scheduler.writeCount, 0);

      // Once fixed, subsequent flush succeeds.
      shouldFail = false;
      await scheduler.flush();
      expect(scheduler.lastStatus, DraftSaveStatus.saved);
      expect(scheduler.writeCount, 1);
    });

    test('T15: batchRelinkOfflineMedia invokes collector on Web logical relative paths without projectRoot', () async {
      final session = DesktopWorkbenchSession()
        ..boundDraftId = 'web-draft-1'
        ..webLogicalRelativePaths = true
        ..projectRoot = null;
      final hash = 'e' * 64;
      session.putMedia(
        _videoEntry(id: 'm-web', uri: 'originals/$hash.mp4', hash: hash, offline: true),
      );
      String? collectedDraftId;
      session.mediaCollector = (entry, {required String projectRoot, bool Function()? isCancelled}) async {
        collectedDraftId = projectRoot;
        return entry;
      };
      final report = await session.batchRelinkOfflineMedia(
        candidatePaths: const ['blob:https://app.local/clip.mp4'],
        probe: (p) async => _videoEntry(id: 'probe-web', uri: p, hash: hash),
      );
      expect(report.relinkedIds, ['m-web']);
      expect(collectedDraftId, 'web-draft-1');
    });
  });
}
