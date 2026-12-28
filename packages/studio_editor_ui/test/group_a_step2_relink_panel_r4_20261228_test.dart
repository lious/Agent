import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/project_asset_resolver.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';

// Exact SHA-256 digests of the UTF-8 test payloads below.
const _payloadA = 'r4-relink-payload-a';
const _hashA =
    '8e8fc70edf37497346839f97a8a385c32230d68dffedfe6d4b25461a748959a9';

const _payloadB = 'r4-replace-payload-b';
const _hashB =
    '77d2b4ae68f241211c4512d06e9f5cff02d71336c8d89d55108644090b5c2742';

const _payloadC = 'r4-mismatch-payload-c';
const _hashC =
    '7592b2b470808ba205cd4aa4eed67ef5fb2e1d08a237e0a743884da5f2316fc0';

MediaBinEntry _entry({
  required String id,
  required String name,
  required String hash,
  required String uri,
  int durationUs = 4000000,
  MediaBinType type = MediaBinType.video,
  bool offline = true,
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: uri,
    durationUs: durationUs,
    sampleRate: 48000,
    channels: 2,
  ),
  name: name,
  type: type,
  offline: offline,
);

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

Future<void> _submitInlineAction(
  WidgetTester tester, {
  required Key actionButtonKey,
  required String path,
  Future<void>? waitForIo,
}) async {
  await tester.tap(find.byKey(actionButtonKey));
  await tester.pump();
  await tester.enterText(
    find.byKey(const Key('offline-relink-path-field')),
    path,
  );
  await tester.tap(find.byKey(const Key('offline-relink-confirm')));
  await tester.pump();
  if (waitForIo != null) {
    await waitForIo;
  }
  await tester.pumpAndSettle();
}

final class _FakeWebByteStore {
  final Map<String, Uint8List> byDraftAndRel = {};

  void put({
    required String draftId,
    required String relativePath,
    required Uint8List bytes,
  }) {
    byDraftAndRel['$draftId::$relativePath'] = Uint8List.fromList(bytes);
  }

  Uint8List? get(String draftId, String relativePath) =>
      byDraftAndRel['$draftId::$relativePath'];
}

void main() {
  group('Group A Step 2 R4: OfflineMediaRelinkPanel single relink & replace', () {
    testWidgets(
      'Native with projectRoot: validated single relink and single replace collect before registration, and persisted document uses relative paths',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('r4_native_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final projectRoot = '${tempDir.path}/project';
        Directory(projectRoot).createSync(recursive: true);

        final extRelinkFile = File('${tempDir.path}/external_relink.mp4')
          ..writeAsStringSync(_payloadA);
        final extReplaceFile = File('${tempDir.path}/external_replace.mp4')
          ..writeAsStringSync(_payloadB);

        final seenRoots = <String>[];
        Completer<void> ioDone = Completer<void>();
        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-native')
          ..projectRoot = projectRoot
          ..mediaCollector = (
            entry, {
            required String projectRoot,
            bool Function()? isCancelled,
          }) async {
            seenRoots.add(projectRoot);
            Object? caughtError;
            try {
              final result = await tester.runAsync(() async {
                try {
                  return await ProjectSandboxMediaStore(
                    projectRoot: projectRoot,
                  ).importMediaEntry(entry, isCancelled: isCancelled);
                } catch (e) {
                  caughtError = e;
                  return null;
                }
              });
              if (caughtError != null) throw caughtError!;
              return result!;
            } finally {
              if (!ioDone.isCompleted) ioDone.complete();
            }
          };
        addTearDown(session.dispose);

        session.putMedia(
          _entry(
            id: 'm1',
            name: 'intro.mp4',
            hash: _hashA,
            uri: '/missing/old/intro.mp4',
            durationUs: 4000000,
            offline: true,
          ),
        );
        session.putMedia(
          _entry(
            id: 'm2',
            name: 'broll.mp4',
            hash: _hashA,
            uri: '/missing/old/broll.mp4',
            durationUs: 4000000,
            offline: true,
          ),
        );
        session.insertClip(
          label: 'broll',
          assetId: 'm2',
          durationUs: 3000000,
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (path) async {
                if (path == extRelinkFile.path) {
                  return _entry(
                    id: 'cand-1',
                    name: 'intro.mp4',
                    hash: _hashA,
                    uri: path,
                    durationUs: 4000000,
                    offline: false,
                  );
                }
                return _entry(
                  id: 'cand-2',
                  name: 'replacement.mp4',
                  hash: _hashB,
                  uri: path,
                  durationUs: 5000000,
                  offline: false,
                );
              },
            ),
          ),
        );

        // 1. Single relink
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-relink-m1'),
          path: extRelinkFile.path,
          waitForIo: ioDone.future,
        );
        final m1 = session.media.firstWhere((e) => e.id == 'm1');
        expect(m1.offline, isFalse);
        expect(
          File('$projectRoot/originals/$_hashA.mp4').existsSync(),
          isTrue,
        );
        expect(seenRoots, [projectRoot]);

        // 2. Single replace
        ioDone = Completer<void>();
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-replace-m2'),
          path: extReplaceFile.path,
          waitForIo: ioDone.future,
        );
        final m2 = session.media.firstWhere((e) => e.id == 'm2');
        expect(m2.offline, isFalse);
        expect(m2.source.sourceHash, _hashB);
        expect(
          File('$projectRoot/originals/$_hashB.mp4').existsSync(),
          isTrue,
        );
        expect(seenRoots, [projectRoot, projectRoot]);
        expect(session.hasUncollectedExternalMedia, isFalse);

        // Assert relative paths on the saved persisted document, not on runtime uri.
        final saved = session.toProjectJson();
        expect(
          ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved),
          isEmpty,
        );
        final savedMedia = (saved['media'] as List).cast<Map<String, dynamic>>();
        final savedM1 = savedMedia.firstWhere((e) => e['id'] == 'm1');
        final savedM2 = savedMedia.firstWhere((e) => e['id'] == 'm2');
        expect(savedM1['uri'], 'originals/$_hashA.mp4');
        expect(savedM2['uri'], 'originals/$_hashB.mp4');
      },
    );

    testWidgets(
      'Web with webLogicalRelativePaths: single relink and replace pass current draftId to collector and store bytes under current draftId',
      (tester) async {
        final byteStore = _FakeWebByteStore();
        final seenRoots = <String>[];
        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: '  web-draft-42  ')
          ..webLogicalRelativePaths = true
          ..projectRoot = ''
          ..mediaCollector = (
            entry, {
            required String projectRoot,
            bool Function()? isCancelled,
          }) async {
            seenRoots.add(projectRoot);
            final payload = entry.source.sourceHash == _hashA
                ? _payloadA
                : _payloadB;
            byteStore.put(
              draftId: projectRoot,
              relativePath: 'originals/${entry.source.sourceHash}.mp4',
              bytes: Uint8List.fromList(utf8.encode(payload)),
            );
            return entry;
          };
        addTearDown(session.dispose);

        session.putMedia(
          _entry(
            id: 'm1',
            name: 'web_relink.mp4',
            hash: _hashA,
            uri: 'originals/$_hashA.mp4',
            durationUs: 4000000,
            offline: true,
          ),
        );
        session.putMedia(
          _entry(
            id: 'm2',
            name: 'web_replace.mp4',
            hash: _hashA,
            uri: 'originals/$_hashA.mp4',
            durationUs: 4000000,
            offline: true,
          ),
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (path) async => _entry(
                id: 'cand',
                name: path,
                hash: path == 'blob:relink' ? _hashA : _hashB,
                uri: path,
                durationUs: 4000000,
                offline: false,
              ),
            ),
          ),
        );

        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-relink-m1'),
          path: 'blob:relink',
        );
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-replace-m2'),
          path: 'blob:replace',
        );

        expect(seenRoots, ['web-draft-42', 'web-draft-42']);
        expect(
          utf8.decode(
            byteStore.get('web-draft-42', 'originals/$_hashA.mp4')!,
          ),
          _payloadA,
        );
        expect(
          utf8.decode(
            byteStore.get('web-draft-42', 'originals/$_hashB.mp4')!,
          ),
          _payloadB,
        );
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
        expect(session.media.firstWhere((e) => e.id == 'm2').offline, isFalse);
      },
    );

    testWidgets(
      'Identity mismatch relink and offline/type/duration-invalid replace do not collect files and leave registration unchanged',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('r4_reject_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final projectRoot = '${tempDir.path}/project';
        Directory(projectRoot).createSync(recursive: true);

        final badFile = File('${tempDir.path}/bad.mp4')
          ..writeAsStringSync(_payloadC);

        int collectorCalls = 0;
        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-reject')
          ..projectRoot = projectRoot
          ..mediaCollector = (
            entry, {
            required String projectRoot,
            bool Function()? isCancelled,
          }) async {
            collectorCalls++;
            final result = await tester.runAsync(
              () => ProjectSandboxMediaStore(
                projectRoot: projectRoot,
              ).importMediaEntry(entry, isCancelled: isCancelled),
            );
            return result!;
          };
        addTearDown(session.dispose);

        session.putMedia(
          _entry(
            id: 'm1',
            name: 'clip.mp4',
            hash: _hashA,
            uri: '/missing/clip.mp4',
            durationUs: 4000000,
            type: MediaBinType.video,
            offline: true,
          ),
        );
        session.insertClip(
          label: 'clip',
          assetId: 'm1',
          durationUs: 3500000,
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (path) async {
                if (path == 'mismatch') {
                  return _entry(
                    id: 'cand',
                    name: 'bad.mp4',
                    hash: _hashC,
                    uri: badFile.path,
                    durationUs: 4000000,
                    offline: false,
                  );
                }
                if (path == 'offline-cand') {
                  return _entry(
                    id: 'cand',
                    name: 'bad.mp4',
                    hash: _hashC,
                    uri: badFile.path,
                    durationUs: 5000000,
                    offline: true,
                  );
                }
                if (path == 'wrong-type') {
                  return _entry(
                    id: 'cand',
                    name: 'bad.wav',
                    hash: _hashC,
                    uri: badFile.path,
                    durationUs: 5000000,
                    type: MediaBinType.audio,
                    offline: false,
                  );
                }
                // Too short: clip needs 3500000, candidate is 2000000.
                return _entry(
                  id: 'cand',
                  name: 'short.mp4',
                  hash: _hashC,
                  uri: badFile.path,
                  durationUs: 2000000,
                  type: MediaBinType.video,
                  offline: false,
                );
              },
            ),
          ),
        );

        // 1. Identity mismatch relink
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-relink-m1'),
          path: 'mismatch',
        );
        expect(
          find.textContaining('重新链接失败：所选文件与原素材不一致'),
          findsOneWidget,
        );

        // 2. Offline candidate replace
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-replace-m1'),
          path: 'offline-cand',
        );
        expect(find.textContaining('替换失败：所选文件不可用'), findsOneWidget);

        // 3. Type mismatch replace
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-replace-m1'),
          path: 'wrong-type',
        );
        expect(find.textContaining('替换失败：素材类型不一致'), findsOneWidget);

        // 4. Too-short candidate replace
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-replace-m1'),
          path: 'too-short',
        );
        expect(find.textContaining('替换失败：新素材时长不足'), findsOneWidget);

        // Zero collector calls, zero files copied into projectRoot, media unchanged.
        expect(collectorCalls, 0);
        final originalsDir = Directory('$projectRoot/originals');
        expect(
          originalsDir.existsSync() ? originalsDir.listSync() : const [],
          isEmpty,
        );
        final m1 = session.media.firstWhere((e) => e.id == 'm1');
        expect(m1.offline, isTrue);
        expect(m1.source.sourceHash, _hashA);
        expect(m1.source.uri, '/missing/clip.mp4');
      },
    );

    testWidgets(
      'Collector present but no effective project root: direct registration succeeds, collector not called, not shown as collected',
      (tester) async {
        int collectorCalls = 0;
        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-no-root')
          ..projectRoot = '   '
          ..webLogicalRelativePaths = false
          ..mediaCollector = (
            entry, {
            required String projectRoot,
            bool Function()? isCancelled,
          }) async {
            collectorCalls++;
            return entry;
          };
        addTearDown(session.dispose);

        session.putMedia(
          _entry(
            id: 'm1',
            name: 'clip.mp4',
            hash: _hashA,
            uri: '/missing/clip.mp4',
            offline: true,
          ),
        );
        session.putMedia(
          _entry(
            id: 'm2',
            name: 'other.mp4',
            hash: _hashA,
            uri: '/missing/other.mp4',
            offline: true,
          ),
        );
        // Keep one offline item so the panel remains rendered to inspect message.
        session.putMedia(
          _entry(
            id: 'm-keep',
            name: 'keep.mp4',
            hash: _hashC,
            uri: '/missing/keep.mp4',
            offline: true,
          ),
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (path) async => _entry(
                id: 'cand',
                name: 'new.mp4',
                hash: path == '/ext/relink.mp4' ? _hashA : _hashB,
                uri: path,
                offline: false,
              ),
            ),
          ),
        );

        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-relink-m1'),
          path: '/ext/relink.mp4',
        );
        expect(collectorCalls, 0);
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
        expect(
          session.media.firstWhere((e) => e.id == 'm1').source.uri,
          '/ext/relink.mp4',
        );
        final relinkMsg = tester
            .widget<Text>(find.byKey(const Key('offline-relink-message')))
            .data!;
        expect(relinkMsg, contains('已重新链接 clip.mp4'));
        expect(relinkMsg, isNot(contains('已收纳')));

        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-replace-m2'),
          path: '/ext/replace.mp4',
        );
        expect(collectorCalls, 0);
        expect(session.media.firstWhere((e) => e.id == 'm2').offline, isFalse);
        expect(
          session.media.firstWhere((e) => e.id == 'm2').source.uri,
          '/ext/replace.mp4',
        );
        final replaceMsg = tester
            .widget<Text>(find.byKey(const Key('offline-relink-message')))
            .data!;
        expect(replaceMsg, contains('已替换 other.mp4'));
        expect(replaceMsg, isNot(contains('已收纳')));
      },
    );

    testWidgets(
      'No collector: direct registration remains unchanged and does not show collected',
      (tester) async {
        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-no-collector')
          ..projectRoot = '/sandbox/proj';
        addTearDown(session.dispose);

        session.putMedia(
          _entry(
            id: 'm1',
            name: 'solo.mp4',
            hash: _hashA,
            uri: '/missing/solo.mp4',
            offline: true,
          ),
        );
        session.putMedia(
          _entry(
            id: 'm-keep',
            name: 'keep.mp4',
            hash: _hashC,
            uri: '/missing/keep.mp4',
            offline: true,
          ),
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (path) async => _entry(
                id: 'cand',
                name: 'solo.mp4',
                hash: _hashA,
                uri: path,
                offline: false,
              ),
            ),
          ),
        );

        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-relink-m1'),
          path: '/ext/solo.mp4',
        );
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
        expect(
          session.media.firstWhere((e) => e.id == 'm1').source.uri,
          '/ext/solo.mp4',
        );
        final msg = tester
            .widget<Text>(find.byKey(const Key('offline-relink-message')))
            .data!;
        expect(msg, '已重新链接 solo.mp4');
        expect(msg, isNot(contains('已收纳')));
      },
    );

    testWidgets(
      'Collection failure and draft switch during collection leave registration unchanged and restore busy state',
      (tester) async {
        final gate = Completer<void>();
        bool failNext = true;
        bool sawCancelled = false;

        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-1')
          ..projectRoot = '/sandbox/proj'
          ..mediaCollector = (
            entry, {
            required String projectRoot,
            bool Function()? isCancelled,
          }) async {
            if (failNext) {
              throw const MediaCacheException('DISK_FULL');
            }
            await gate.future;
            sawCancelled = isCancelled?.call() == true;
            if (sawCancelled) {
              throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
            }
            return entry;
          };
        addTearDown(session.dispose);

        session.putMedia(
          _entry(
            id: 'm1',
            name: 'fragile.mp4',
            hash: _hashA,
            uri: '/missing/fragile.mp4',
            offline: true,
          ),
        );

        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: (path) async => _entry(
                id: 'cand',
                name: 'fragile.mp4',
                hash: _hashA,
                uri: path,
                offline: false,
              ),
            ),
          ),
        );

        // 1. Collection failure
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-relink-m1'),
          path: '/ext/fragile.mp4',
        );
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isTrue);
        expect(find.textContaining('DISK_FULL'), findsOneWidget);
        // Busy state restored -> confirm button enabled again.
        final confirmBtnAfterFail = tester.widget<FilledButton>(
          find.byKey(const Key('offline-relink-confirm')),
        );
        expect(confirmBtnAfterFail.onPressed, isNotNull);

        // 2. Draft switch during collection
        failNext = false;
        await tester.tap(find.byKey(const Key('offline-relink-confirm')));
        await tester.pump();
        session.bindDraft(draftId: 'd-2');
        // Add an offline item on d-2 so the panel stays mounted/visible for message assertion.
        session.putMedia(
          _entry(
            id: 'm-d2',
            name: 'd2.mp4',
            hash: _hashC,
            uri: '/missing/d2.mp4',
            offline: true,
          ),
        );
        gate.complete();
        await tester.pumpAndSettle();

        expect(sawCancelled, isTrue);
        // m1 from d-1 was NOT registered into d-2.
        expect(session.media.where((e) => e.id == 'm1'), isEmpty);
        expect(find.textContaining('草稿已切换，本次操作已取消'), findsOneWidget);
        final confirmBtnAfterSwitch = tester.widget<FilledButton>(
          find.byKey(const Key('offline-relink-confirm')),
        );
        expect(confirmBtnAfterSwitch.onPressed, isNotNull);
      },
    );
    testWidgets(
      'Trimmed projectRoot, Web empty draftId skip, and native cancellation cleans up temp files without registering',
      (tester) async {
        final tempDir = Directory.systemTemp.createTempSync('r4_edge_');
        addTearDown(() {
          if (tempDir.existsSync()) {
            tempDir.deleteSync(recursive: true);
          }
        });
        final projectRoot = '${tempDir.path}/project';
        Directory(projectRoot).createSync(recursive: true);
        final extFile = File('${tempDir.path}/cancel_me.mp4')
          ..writeAsStringSync(_payloadA);

        // 1. Web with webLogicalRelativePaths=true and whitespace-only draftId skips collector.
        int webCalls = 0;
        final webSession = DesktopWorkbenchSession()
          ..bindDraft(draftId: '   ')
          ..webLogicalRelativePaths = true
          ..projectRoot = ''
          ..mediaCollector = (
            entry, {
            required String projectRoot,
            bool Function()? isCancelled,
          }) async {
            webCalls++;
            return entry;
          };
        addTearDown(webSession.dispose);
        webSession.putMedia(
          _entry(
            id: 'mw1',
            name: 'w.mp4',
            hash: _hashA,
            uri: '/missing/w.mp4',
            offline: true,
          ),
        );
        webSession.putMedia(
          _entry(
            id: 'mw-keep',
            name: 'wk.mp4',
            hash: _hashC,
            uri: '/missing/wk.mp4',
            offline: true,
          ),
        );
        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: webSession,
              probe: (path) async => _entry(
                id: 'cand',
                name: 'w.mp4',
                hash: _hashA,
                uri: path,
                offline: false,
              ),
            ),
          ),
        );
        await _submitInlineAction(
          tester,
          actionButtonKey: const Key('offline-relink-mw1'),
          path: 'blob:w',
        );
        expect(webCalls, 0);
        expect(webSession.media.firstWhere((e) => e.id == 'mw1').offline, isFalse);
        final webMsg = tester
            .widget<Text>(find.byKey(const Key('offline-relink-message')))
            .data!;
        expect(webMsg, isNot(contains('已收纳')));

        // 2. Whitespace-padded projectRoot is trimmed when passed to collector,
        // and native cancellation during importMediaEntry cleans temp files.
        final seenRoots = <String>[];
        final startGate = Completer<void>();
        final ioDone = Completer<void>();
        final nativeSession = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-trim')
          ..projectRoot = '  $projectRoot  '
          ..mediaCollector = (
            entry, {
            required String projectRoot,
            bool Function()? isCancelled,
          }) async {
            seenRoots.add(projectRoot);
            await startGate.future;
            Object? caughtError;
            try {
              final result = await tester.runAsync(() async {
                try {
                  return await ProjectSandboxMediaStore(
                    projectRoot: projectRoot,
                  ).importMediaEntry(entry, isCancelled: isCancelled);
                } catch (e) {
                  caughtError = e;
                  return null;
                }
              });
              if (caughtError != null) throw caughtError!;
              return result!;
            } finally {
              if (!ioDone.isCompleted) ioDone.complete();
            }
          };
        addTearDown(nativeSession.dispose);
        nativeSession.putMedia(
          _entry(
            id: 'mn1',
            name: 'cancel_me.mp4',
            hash: _hashA,
            uri: '/missing/cancel_me.mp4',
            offline: true,
          ),
        );
        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: nativeSession,
              probe: (path) async => _entry(
                id: 'cand',
                name: 'cancel_me.mp4',
                hash: _hashA,
                uri: path,
                offline: false,
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const Key('offline-relink-mn1')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('offline-relink-path-field')),
          extFile.path,
        );
        await tester.tap(find.byKey(const Key('offline-relink-confirm')));
        await tester.pump();
        // Switch draft before importMediaEntry begins copying -> triggers isCancelled.
        nativeSession.bindDraft(draftId: 'd-other');
        startGate.complete();
        await ioDone.future;
        await tester.pumpAndSettle();

        expect(seenRoots, [projectRoot]);
        expect(nativeSession.media.where((e) => e.id == 'mn1'), isEmpty);
        final originalsDir = Directory('$projectRoot/originals');
        expect(
          originalsDir.existsSync() ? originalsDir.listSync() : const [],
          isEmpty,
        );
      },
    );
  });
}
