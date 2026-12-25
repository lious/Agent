import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

MediaBinEntry _entry({
  required String id,
  required String name,
  String? uri,
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: _hashA,
    uri: uri ?? '/sandbox/old/originals/$name',
    durationUs: 2000000,
    sampleRate: 48000,
    channels: 2,
  ),
  name: name,
  type: MediaBinType.video,
);

final class _FakeArchivePort implements WorkbenchArchivePort {
  final calls = <String>[];

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    calls.add('pack:${mode.name}');
    return WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationPath);
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    calls.add('unpack');
    return WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationDirectory);
  }
}

final class _Opened {
  _Opened(this.state, this.port);
  final StudioDesktopShellAppState state;
  final _FakeArchivePort port;
}

/// Opens the full StudioDesktopShellApp workbench at [size] with one offline
/// clip, mirroring the P3 integration fixture.
Future<_Opened> _openWorkbench(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final drafts = CreationDraftsController();
  addTearDown(drafts.dispose);
  final draft = drafts.create(title: 'U10 ${size.width}x${size.height}');
  final port = _FakeArchivePort();
  final key = GlobalKey<StudioDesktopShellAppState>();
  await tester.pumpWidget(
    StudioDesktopShellApp(
      key: key,
      drafts: drafts,
      initialWidth: size.width,
      projectRootForDraft: (id) => '/sandbox/B/projects/$id',
      mediaExists: (uri) async => false,
      mediaProbe: (uri) async => _entry(id: 'cand', name: 'clip.mp4', uri: uri),
      listDirectoryFiles: (dir) async => ['$dir/clip.mp4'],
      archivePort: port,
      saveClock: () => DateTime(2026, 12, 25, 10, 0, 0),
      saveDebounceIdle: const Duration(milliseconds: 100),
      saveDebounceMax: const Duration(milliseconds: 400),
      useBackgroundJsonEncode: false,
    ),
  );
  await tester.pumpAndSettle();
  final state = key.currentState!;
  final base = DesktopWorkbenchSession()
    ..projectRoot = '/sandbox/A/projects/${draft.id}';
  base.putMedia(
    _entry(
      id: 'm1',
      name: 'clip.mp4',
      uri: '/sandbox/A/projects/${draft.id}/originals/$_hashA.mp4',
    ),
  );
  base.insertClip(
    assetId: 'm1',
    label: 'clip',
    durationUs: 1500000,
    trackId: 'V1',
  );
  drafts.saveProject(draft.id, base.toProjectJson());
  base.dispose();
  await state.openWorkbench(drafts.drafts.firstWhere((d) => d.id == draft.id));
  await tester.pumpAndSettle();
  state.session.focusMediaBin();
  await tester.pumpAndSettle();
  return _Opened(state, port);
}

/// Real taps only: no ensureVisible, no jumpTo.
Future<void> _tapCompactMediaAndBinTab(WidgetTester tester) async {
  final compactMediaTab = find.byKey(const Key('workbench-compact-media-tab'));
  if (compactMediaTab.evaluate().isNotEmpty) {
    await tester.tap(compactMediaTab);
    await tester.pumpAndSettle();
  }
  final binTab = find.byKey(const Key('media-bin-tab'));
  expect(binTab, findsOneWidget);
  await tester.tap(binTab);
  await tester.pumpAndSettle();
}

Finder _binVerticalScrollable() => find
    .descendant(
      of: find.byKey(const Key('media-bin-panel')),
      matching: find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .first;

bool _insideView(WidgetTester tester, Offset p) {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  return p.dx >= 0 && p.dy >= 0 && p.dx <= size.width && p.dy <= size.height;
}

void _expectNoLayoutException(WidgetTester tester) {
  final ex = tester.takeException();
  expect(ex, isNull, reason: 'Unexpected exception: $ex');
}

void main() {
  group('Slice U10: P3 844x390 landscape media tab reachability', () {
    testWidgets(
      'T1: 844x390 media-bin-tab is hittable by a real tap after opening the compact media tab',
      (tester) async {
        await _openWorkbench(tester, const Size(844, 390));
        final compactMediaTab = find.byKey(
          const Key('workbench-compact-media-tab'),
        );
        expect(compactMediaTab, findsOneWidget);
        await tester.tap(compactMediaTab);
        await tester.pumpAndSettle();

        final binTab = find.byKey(const Key('media-bin-tab'));
        expect(binTab, findsOneWidget);
        expect(
          binTab.hitTestable(),
          findsOneWidget,
          reason: 'media-bin-tab center must be hittable without ensureVisible',
        );
        await tester.tap(binTab);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('media-bin-panel')).hitTestable(),
          findsOneWidget,
        );
        _expectNoLayoutException(tester);
      },
    );

    testWidgets(
      'T2: 844x390 media bin panel stays onstage with >=48dp offline actions',
      (tester) async {
        await _openWorkbench(tester, const Size(844, 390));
        await _tapCompactMediaAndBinTab(tester);

        final panel = find.byKey(const Key('media-bin-panel'));
        expect(panel, findsOneWidget);
        expect(tester.getRect(panel).height, greaterThan(0));
        expect(find.byKey(const Key('offline-relink-panel')), findsOneWidget);
        for (final k in ['offline-relink-m1', 'offline-replace-m1']) {
          final s = tester.getSize(find.byKey(Key(k)));
          expect(s.height, greaterThanOrEqualTo(48), reason: k);
        }
        // M8 T2 compatibility: the compact scroll wrapper stays mounted, and
        // the rail search header does not eat the reclaimed media viewport.
        expect(
          find.byKey(const Key('workbench-left-media-compact-scroll')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('workbench-rail-search')), findsNothing);
        _expectNoLayoutException(tester);
      },
    );

    testWidgets(
      'T3: 844x390 dragging the media bin list inside the viewport reveals the streaming archive panel',
      (tester) async {
        await _openWorkbench(tester, const Size(844, 390));
        await _tapCompactMediaAndBinTab(tester);

        final scrollable = _binVerticalScrollable();
        expect(scrollable, findsOneWidget);
        final start = tester.getCenter(scrollable);
        expect(
          _insideView(tester, start),
          isTrue,
          reason: 'drag start $start must be inside 844x390',
        );
        expect(
          scrollable.hitTestable(),
          findsOneWidget,
          reason: 'media bin list must be hittable inside the viewport',
        );
        final toggle = find.byKey(const Key('streaming-archive-toggle'));
        for (var i = 0; i < 30 && toggle.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(scrollable, const Offset(0, -60));
          await tester.pumpAndSettle();
        }
        expect(find.byKey(const Key('streaming-archive-panel')), findsOneWidget);
        expect(toggle.hitTestable(), findsOneWidget);
        _expectNoLayoutException(tester);
      },
    );

    testWidgets(
      'T4: 844x390 expands the archive panel and packs; returning to preview restores the preview',
      (tester) async {
        final opened = await _openWorkbench(tester, const Size(844, 390));
        await _tapCompactMediaAndBinTab(tester);

        final scrollable = _binVerticalScrollable();
        final toggle = find.byKey(const Key('streaming-archive-toggle'));
        for (var i = 0; i < 30 && toggle.hitTestable().evaluate().isEmpty; i++) {
          await tester.drag(scrollable, const Offset(0, -60));
          await tester.pumpAndSettle();
        }
        expect(toggle.hitTestable(), findsOneWidget);
        await tester.tap(toggle);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('streaming-archive-pack')),
          60,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        final pack = find.byKey(const Key('streaming-archive-pack'));
        expect(pack.hitTestable(), findsOneWidget);
        await tester.tap(pack);
        await tester.pumpAndSettle();
        expect(opened.port.calls, ['pack:originals']);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        _expectNoLayoutException(tester);

        // Jianying-style: the preview tab brings back the preview stage.
        await tester.tap(find.byKey(const Key('workbench-compact-preview-tab')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('workbench-preview')), findsOneWidget);
        _expectNoLayoutException(tester);
      },
    );

    testWidgets(
      'T5: 1280x800 and 390x844 keep the rail search header and have no overflow',
      (tester) async {
        for (final size in const [Size(1280, 800), Size(390, 844)]) {
          await _openWorkbench(tester, size);
          final compactMediaTab = find.byKey(
            const Key('workbench-compact-media-tab'),
          );
          if (compactMediaTab.evaluate().isNotEmpty) {
            await tester.tap(compactMediaTab);
            await tester.pumpAndSettle();
          }
          expect(
            find.byKey(const Key('workbench-rail-search')),
            findsOneWidget,
            reason: '$size keeps the media rail search header',
          );
          _expectNoLayoutException(tester);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
        }
      },
    );

    test('T6: static guard on desktop_workbench_shell.dart', () {
      final src = File('lib/desktop_workbench_shell.dart').readAsStringSync();
      expect(src.contains("package:flutter/material.dart"), isFalse);
      expect(src.contains("import 'dart:io'"), isFalse);
      expect(src.contains("import 'dart:ffi'"), isFalse);
      expect(src.contains("import 'dart:html'"), isFalse);
      expect(src.contains('package:material_ui/material_ui.dart'), isTrue);
      expect(src.contains('Color(0x'), isFalse);
      expect(src.contains('EditingBayTokens'), isTrue);
      expect(src.contains('AlertDialog('), isFalse);
      expect(src.contains("Key('workbench-left-media-compact-scroll')"), isTrue);
    });
  });
}
