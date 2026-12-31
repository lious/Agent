import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _hashWrong =
    '9999999999999999999999999999999999999999999999999999999999999999';

final class _LegacyOnlyArchivePort implements WorkbenchArchivePort {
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
    return WorkbenchArchiveUiOutcome(
      ok: true,
      outputPath: destinationPath,
    );
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    return WorkbenchArchiveUiOutcome(
      ok: true,
      outputPath: destinationDirectory,
    );
  }
}

final class _UnusedAwareArchivePort
    implements WorkbenchArchivePort, WorkbenchArchiveUnusedAssetOptionPort {
  int legacyPackCalls = 0;
  int optionPackCalls = 0;
  bool? lastIncludeUnusedAssets;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  }) async {
    legacyPackCalls++;
    return WorkbenchArchiveUiOutcome(
      ok: true,
      outputPath: destinationPath,
    );
  }

  @override
  Future<WorkbenchArchiveUiOutcome> packWithUnusedAssetOption({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
    bool includeUnusedAssets = true,
  }) async {
    optionPackCalls++;
    lastIncludeUnusedAssets = includeUnusedAssets;
    return WorkbenchArchiveUiOutcome(
      ok: true,
      outputPath: destinationPath,
      excludedUnusedAssetCount: includeUnusedAssets ? 0 : 2,
      excludedUnusedAssetBytes: includeUnusedAssets ? 0 : 2048 * 1024,
    );
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    return WorkbenchArchiveUiOutcome(
      ok: true,
      outputPath: destinationDirectory,
    );
  }
}

MediaBinEntry _offlineEntry({
  required String id,
  required String name,
  required String hash,
  MediaBinType type = MediaBinType.video,
  int durationUs = 2000000,
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: '/old/root/$name',
    durationUs: durationUs,
    sampleRate: 48000,
    channels: 2,
  ),
  name: name,
  type: type,
  offline: true,
);

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData.dark(),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  group('Group A #3 UI: StreamingArchivePanel & OfflineMediaRelinkPanel', () {
    testWidgets(
      'T4: archive panel switch defaults off (calls legacy pack), calls packWithUnusedAssetOption when on, shows stats, and disables with notice when unsupported',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a3-t4');
        addTearDown(session.dispose);
        final awarePort = _UnusedAwareArchivePort();

        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: awarePort,
              defaultArchivePath: '/tmp/out.zip',
            ),
          ),
        );

        await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
        await tester.pumpAndSettle();

        expect(find.byKey(StreamingArchivePanel.onlyUsedAssetsKey), findsOneWidget);
        expect(find.byKey(StreamingArchivePanel.onlyUsedUnsupportedKey), findsNothing);

        // Default OFF -> legacy pack
        await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
        await tester.pumpAndSettle();
        expect(awarePort.legacyPackCalls, 1);
        expect(awarePort.optionPackCalls, 0);
        expect(find.byKey(StreamingArchivePanel.excludedUnusedKey), findsNothing);
        expect(find.byType(Dialog), findsNothing);

        // Turn ON -> packWithUnusedAssetOption(includeUnusedAssets: false)
        await tester.tap(find.byKey(StreamingArchivePanel.onlyUsedAssetsKey));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(StreamingArchivePanel.packButtonKey));
        await tester.pumpAndSettle();
        expect(awarePort.optionPackCalls, 1);
        expect(awarePort.lastIncludeUnusedAssets, isFalse);
        expect(find.byKey(StreamingArchivePanel.excludedUnusedKey), findsOneWidget);
        expect(find.textContaining('已排除未使用素材 2 个'), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);

        // Deterministic summary includes excluded fields only when > 0
        final summaryWithExcl = StreamingArchivePanel.buildDeterministicSummaryText(
          mode: WorkbenchArchiveUiMode.originals,
          archivePath: '/tmp/out.zip',
          unpackDirectory: '',
          offlineCount: 0,
          phase: 'done',
          outcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/out.zip',
            excludedUnusedAssetCount: 2,
            excludedUnusedAssetBytes: 4096,
          ),
        );
        expect(summaryWithExcl, contains('excludedUnusedAssetCount=2'));
        expect(summaryWithExcl, contains('excludedUnusedAssetBytes=4096'));

        final summaryWithoutExcl = StreamingArchivePanel.buildDeterministicSummaryText(
          mode: WorkbenchArchiveUiMode.originals,
          archivePath: '/tmp/out.zip',
          unpackDirectory: '',
          offlineCount: 0,
          phase: 'done',
          outcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/out.zip',
          ),
        );
        expect(summaryWithoutExcl, isNot(contains('excludedUnusedAssetCount')));

        // Unsupported legacy port -> disabled + inline notice
        final legacyPort = _LegacyOnlyArchivePort();
        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: legacyPort,
              defaultArchivePath: '/tmp/out2.zip',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(StreamingArchivePanel.onlyUsedUnsupportedKey), findsOneWidget);
        expect(find.textContaining('当前归档服务不支持排除未使用素材'), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T5: recursive folder relink previews without mutating project, respects hash check and row uncheck, commits in one undo step, and disables when scanner missing',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a3-t5');
        addTearDown(session.dispose);
        session.putMedia(
          _offlineEntry(id: 'm1', name: 'clip1.mp4', hash: _hashA),
        );
        session.putMedia(
          _offlineEntry(id: 'm2', name: 'clip2.mp4', hash: _hashB),
        );
        session.putMedia(
          _offlineEntry(id: 'm3', name: 'clip3.mp4', hash: _hashA),
        );

        Future<MediaBinEntry> probe(String path) async {
          if (path.endsWith('clip1.mp4')) {
            return _offlineEntry(
              id: 'probe-1',
              name: 'clip1.mp4',
              hash: _hashA,
            ).copyWith(
              offline: false,
              source: MediaCacheSource(
                assetId: 'probe-1',
                sourceHash: _hashA,
                uri: path,
                durationUs: 2000000,
                sampleRate: 48000,
                channels: 2,
              ),
            );
          }
          if (path.endsWith('clip2.mp4')) {
            return _offlineEntry(
              id: 'probe-2',
              name: 'clip2.mp4',
              hash: _hashB,
            ).copyWith(
              offline: false,
              source: MediaCacheSource(
                assetId: 'probe-2',
                sourceHash: _hashB,
                uri: path,
                durationUs: 2000000,
                sampleRate: 48000,
                channels: 2,
              ),
            );
          }
          return _offlineEntry(
            id: 'probe-3',
            name: 'clip3.mp4',
            hash: _hashWrong,
          ).copyWith(
            offline: false,
            source: MediaCacheSource(
              assetId: 'probe-3',
              sourceHash: _hashWrong,
              uri: path,
              durationUs: 2000000,
              sampleRate: 48000,
              channels: 2,
            ),
          );
        }

        // First render without scanner -> button disabled
        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: probe,
            ),
          ),
        );
        final disabledBtn = tester.widget<TextButton>(
          find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
        );
        expect(disabledBtn.onPressed, isNull);

        // Now render with recursive scanner
        bool? lastComputeSha256;
        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: probe,
              recursiveDirectoryScanner: (dir, {required bool computeSha256}) async {
                lastComputeSha256 = computeSha256;
                return [
                  RelinkScanEntry(
                    path: '$dir/sub_a/clip1.mp4',
                    sha256: 'sha256:$_hashA',
                    bytes: 100,
                  ),
                  RelinkScanEntry(
                    path: '$dir/sub_b/clip2.mp4',
                    sha256: 'sha256:$_hashB',
                    bytes: 200,
                  ),
                  RelinkScanEntry(
                    path: '$dir/sub_c/clip3.mp4',
                    sha256: 'sha256:$_hashWrong',
                    bytes: 300,
                  ),
                ];
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveVerifyHashKey),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
          '/Volumes/MediaRoot',
        );
        await tester.tap(find.byKey(OfflineMediaRelinkPanel.confirmButtonKey));
        await tester.pumpAndSettle();

        expect(lastComputeSha256, isTrue);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursivePreviewKey),
          findsOneWidget,
        );
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('m1')),
          findsOneWidget,
        );
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('m2')),
          findsOneWidget,
        );
        // m3 has mismatched hash -> listed as unmatched
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveUnmatchedKeyFor('m3')),
          findsOneWidget,
        );

        // Preview MUST NOT mutate project or undo stack
        expect(session.media.where((e) => e.offline).length, 3);
        final undoBeforeApply = session.undoDepth;

        // Uncheck m2 -> only m1 should be relinked
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveIncludeKeyFor('m2')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveApplyButtonKey),
        );
        await tester.pumpAndSettle();

        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
        expect(session.media.firstWhere((e) => e.id == 'm2').offline, isTrue);
        expect(session.media.firstWhere((e) => e.id == 'm3').offline, isTrue);
        expect(session.undoDepth, undoBeforeApply + 1);

        // Single undo restores m1 to offline
        session.undo();
        expect(session.media.firstWhere((e) => e.id == 'm1').offline, isTrue);

        // Also verify unchecked SHA-256 mode: matches by filename + type and picks lexicographically smallest path
        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              probe: probe,
              recursiveDirectoryScanner: (dir, {required bool computeSha256}) async {
                lastComputeSha256 = computeSha256;
                return [
                  RelinkScanEntry(path: '$dir/z_dir/clip3.mp4'),
                  RelinkScanEntry(path: '$dir/a_dir/clip3.mp4'),
                ];
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveRelinkButtonKey),
        );
        await tester.pumpAndSettle();
        // Uncheck verify SHA-256
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveVerifyHashKey),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(OfflineMediaRelinkPanel.pathFieldKey),
          '/Volumes/MediaRoot',
        );
        await tester.tap(find.byKey(OfflineMediaRelinkPanel.confirmButtonKey));
        await tester.pumpAndSettle();
        expect(lastComputeSha256, isFalse);
        expect(
          find.byKey(OfflineMediaRelinkPanel.recursiveMatchKeyFor('m3')),
          findsOneWidget,
        );
        expect(find.textContaining('a_dir/clip3.mp4'), findsOneWidget);
        expect(find.textContaining('同名多项，按名称匹配'), findsOneWidget);
        await tester.tap(
          find.byKey(OfflineMediaRelinkPanel.recursiveApplyButtonKey),
        );
        await tester.pumpAndSettle();
        expect(session.media.firstWhere((e) => e.id == 'm3').offline, isFalse);
        expect(
          session.media.firstWhere((e) => e.id == 'm3').source.uri,
          '/Volumes/MediaRoot/a_dir/clip3.mp4',
        );
        expect(find.byType(Dialog), findsNothing);
      },
    );

    testWidgets(
      'T6: locate callback fires with mediaId, hidden when null, and UI files stay free of dart:io and redlines',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a3-t6');
        addTearDown(session.dispose);
        session.putMedia(
          _offlineEntry(id: 'm-loc', name: 'loc.mp4', hash: _hashA),
        );

        // Without callback -> locate button not rendered
        await tester.pumpWidget(
          _host(OfflineMediaRelinkPanel(session: session)),
        );
        expect(
          find.byKey(OfflineMediaRelinkPanel.locateButtonKeyFor('m-loc')),
          findsNothing,
        );

        // With callback -> locate button rendered and fires mediaId
        String? locatedId;
        await tester.pumpWidget(
          _host(
            OfflineMediaRelinkPanel(
              session: session,
              onLocateMissingMedia: (id) => locatedId = id,
            ),
          ),
        );
        final locateFinder = find.byKey(
          OfflineMediaRelinkPanel.locateButtonKeyFor('m-loc'),
        );
        expect(locateFinder, findsOneWidget);
        await tester.tap(locateFinder);
        await tester.pumpAndSettle();
        expect(locatedId, 'm-loc');

        // Static redline check on both UI files
        for (final rel in const [
          'lib/streaming_archive_panel.dart',
          'lib/offline_media_relink_panel.dart',
        ]) {
          final src = File(rel).readAsStringSync();
          expect(src, isNot(contains("import 'dart:io'")));
          expect(src, isNot(contains("import 'dart:ffi'")));
          expect(src, isNot(contains("import 'dart:isolate'")));
          expect(src, isNot(contains("import 'dart:html'")));
          expect(src, isNot(contains('package:flutter/material.dart')));
          expect(src, isNot(contains('showDialog(')));
          expect(src, isNot(contains('AlertDialog')));
          expect(src, isNot(contains('Color(0x')));
          expect(src, isNot(contains('DateTime.now')));
          expect(src, isNot(contains('Timer.')));
        }
      },
    );
  });
}
