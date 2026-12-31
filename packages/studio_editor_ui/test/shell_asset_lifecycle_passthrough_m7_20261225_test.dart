import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final _shaVideo = 'sha256:${'b' * 64}';
final _shaProxy = 'sha256:${'c' * 64}';
final _shaPts = 'sha256:${'d' * 64}';

AppendVideoAssetRequest _buildValidAppendRequest() {
  const assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f777';
  const rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c777';
  final asset = <String, dynamic>{
    'contentFingerprint': _shaVideo,
    'externalLocator': null,
    'id': assetId,
    'kind': 'video',
    'name': 'm7-shell-clip.mp4',
    'originalBlobHash': _shaVideo,
    'proxyRefs': <Object>[],
    'rightsId': rightsId,
    'status': 'ready',
    'streams': [
      {
        'channelLayout': null,
        'channels': null,
        'codec': 'h264',
        'color': {
          'alpha': 'none',
          'bitDepth': 8,
          'matrix': 'bt709',
          'primaries': 'bt709',
          'range': 'limited',
          'transfer': 'bt709',
        },
        'duration': {'d': 1, 'n': '3'},
        'height': 180,
        'id': '$assetId:stream-0',
        'nominalFrameRate': {'d': 1, 'n': 30},
        'pixelFormat': 'yuv420p',
        'profile': null,
        'rotationDeg': 0,
        'sampleRate': null,
        'startPTS': '0',
        'timeBase': {'d': 15360, 'n': '1'},
        'type': 'video',
        'variableFrameRate': false,
        'width': 320,
      },
    ],
    'version': '1',
  };

  final rights = <String, dynamic>{
    'allowedUses': <Object>[],
    'assetIds': [assetId],
    'consentId': null,
    'evidenceBlobHash': null,
    'expiresAt': null,
    'holder': 'unknown',
    'id': rightsId,
    'kind': 'license',
    'providerTermsRef': null,
    'statement': 'No license evidence supplied; allow_with_warning.',
    'territories': <Object>[],
    'verified': false,
  };

  final blob = <String, dynamic>{
    'bytes': '91961',
    'hash': _shaVideo,
    'mime': 'application/octet-stream',
    'packagePath': 'originals/${'b' * 64}',
    'role': 'original',
  };

  return AppendVideoAssetRequest(
    asset: asset,
    blob: blob,
    rights: rights,
    clipId: '01a21091-0dd7-7ab3-881f-1f870ad6c777',
  );
}

List<Map<String, dynamic>> _buildValidProxyResources(
  String assetId,
  String sourceHash,
) => [
  {
    'assetId': assetId,
    'sourceHash': sourceHash,
    'proxy': {
      'blobHash': _shaProxy,
      'pipelineHash': doc.previewProxyPipelineHash,
      'ptsMapBlobHash': _shaPts,
      'width': 128,
      'height': 72,
      'frameRate': {'n': 30, 'd': 1},
      'colorPolicy': doc.previewProxyColorPolicy,
    },
    'blobs': [
      {
        'bytes': '2048',
        'hash': _shaProxy,
        'mime': 'application/octet-stream',
        'packagePath': 'proxies/${'c' * 64}.rgba',
        'role': 'proxy',
      },
      {
        'bytes': '128',
        'hash': _shaPts,
        'mime': 'application/json',
        'packagePath': 'proxies/${'d' * 64}.pts.json',
        'role': 'ptsMap',
      },
    ],
  },
];

Future<void> _openMediaBin(WidgetTester tester) async {
  final compactMediaTab = find.byKey(const Key('workbench-compact-media-tab'));
  if (compactMediaTab.evaluate().isNotEmpty) {
    await tester.tap(compactMediaTab);
    await tester.pumpAndSettle();
  }
  final binTab = find.byKey(const Key('media-bin-tab'));
  if (binTab.evaluate().isNotEmpty) {
    await tester.tap(binTab);
    await tester.pumpAndSettle();
  }
}

Future<Finder> _scrollToLifecycleToggle(WidgetTester tester) async {
  await _openMediaBin(tester);
  final toggle = find.byKey(const Key('media-bin-asset-lifecycle-toggle'));
  final listView = find.descendant(
    of: find.byType(MediaBinPanel),
    matching: find.byType(CustomScrollView),
  );
  for (var i = 0; i < 8; i++) {
    if (toggle.evaluate().isNotEmpty) {
      final binRect = tester.getRect(find.byType(MediaBinPanel));
      final toggleRect = tester.getRect(toggle);
      if (toggleRect.top >= binRect.top && toggleRect.bottom <= binRect.bottom - 48) {
        break;
      }
    }
    await tester.drag(listView.first, const Offset(0, -160));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(toggle);
  await tester.pumpAndSettle();
  return toggle;
}

Future<void> _tapInMediaBin(WidgetTester tester, Key key) async {
  final target = find.byKey(key);
  final listView = find.descendant(
    of: find.byType(MediaBinPanel),
    matching: find.byType(CustomScrollView),
  );
  await tester.drag(listView.first, const Offset(0, -240));
  await tester.pumpAndSettle();
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M7: StudioDesktopShellApp -> MediaBinPanel asset lifecycle passthrough', () {
    testWidgets(
      'T1: backward-compatible construction without new callbacks renders MediaBinPanel collapsed with zero modals',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            useBackgroundJsonEncode: false,
          ),
        );
        await tester.pumpAndSettle();
        await _openMediaBin(tester);

        expect(find.byType(MediaBinPanel), findsOneWidget);
        final mediaBin = tester.widget<MediaBinPanel>(find.byType(MediaBinPanel));
        expect(mediaBin.onRequestAppendVideoAsset, isNull);
        expect(mediaBin.onRequestAttachPreviewProxies, isNull);

        final toggle = await _scrollToLifecycleToggle(tester);
        expect(toggle, findsOneWidget);
        expect(
          find.byKey(const Key('project-asset-lifecycle-strip')),
          findsNothing,
        );
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: forwards callbacks end-to-end (AppendVideoAsset -> AttachPreviewProxies -> DiscardPreviewProxies) with Undo/Redo',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        int appendCalls = 0;
        int proxyCalls = 0;
        Future<AppendVideoAssetRequest?> onAppend() async {
          appendCalls++;
          return _buildValidAppendRequest();
        }

        Future<List<Map<String, dynamic>>?> onProxy(
          String assetId,
          String sourceHash,
        ) async {
          proxyCalls++;
          return _buildValidProxyResources(assetId, sourceHash);
        }

        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            useBackgroundJsonEncode: false,
            onRequestAppendVideoAsset: onAppend,
            onRequestAttachPreviewProxies: onProxy,
          ),
        );
        await tester.pumpAndSettle();
        await _openMediaBin(tester);

        final mediaBin = tester.widget<MediaBinPanel>(find.byType(MediaBinPanel));
        expect(mediaBin.onRequestAppendVideoAsset, same(onAppend));
        expect(mediaBin.onRequestAttachPreviewProxies, same(onProxy));

        final toggle = await _scrollToLifecycleToggle(tester);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('project-asset-lifecycle-strip')),
          findsOneWidget,
        );

        final beforeAssets =
            ((session.professional.nleDocument.toJson()['assets'] as List?) ??
                    const [])
                .length;

        await _tapInMediaBin(tester, const Key('lifecycle-append-video-asset'));

        expect(appendCalls, 1);
        final afterAppendAssets =
            ((session.professional.nleDocument.toJson()['assets'] as List?) ??
                    const [])
                .length;
        expect(afterAppendAssets, beforeAssets + 1);
        expect(find.textContaining('m7-shell-clip.mp4'), findsWidgets);

        await _tapInMediaBin(tester, const Key('lifecycle-attach-proxies'));

        expect(proxyCalls, 1);
        const appendedId = '01a21091-0dd7-7ab3-881f-1f870ad6f777';
        final attachedAssets =
            (session.professional.nleDocument.toJson()['assets'] as List)
                .cast<Map>();
        final attachedTarget = attachedAssets.firstWhere(
          (a) => a['id'] == appendedId,
        );
        final attachedProxies =
            (attachedTarget['proxyRefs'] as List?) ?? const [];
        expect(attachedProxies, hasLength(1));

        await _tapInMediaBin(tester, const Key('lifecycle-discard-proxies'));

        final discardedAssets =
            (session.professional.nleDocument.toJson()['assets'] as List)
                .cast<Map>();
        final discardedTarget = discardedAssets.firstWhere(
          (a) => a['id'] == appendedId,
        );
        final discardedProxies =
            (discardedTarget['proxyRefs'] as List?) ?? const [];
        expect(discardedProxies, isEmpty);

        // Undo/Redo roundtrip: undo DiscardPreviewProxies -> proxy restored,
        // then undo AttachPreviewProxies + AppendVideoAsset -> asset count restored.
        expect(session.canUndo, isTrue);
        session.undo();
        await tester.pumpAndSettle();
        final undoneDiscardTarget =
            (session.professional.nleDocument.toJson()['assets'] as List)
                .cast<Map>()
                .firstWhere((a) => a['id'] == appendedId);
        expect((undoneDiscardTarget['proxyRefs'] as List?) ?? const [], hasLength(1));

        expect(session.canRedo, isTrue);
        session.redo();
        await tester.pumpAndSettle();
        final redoneDiscardTarget =
            (session.professional.nleDocument.toJson()['assets'] as List)
                .cast<Map>()
                .firstWhere((a) => a['id'] == appendedId);
        expect((redoneDiscardTarget['proxyRefs'] as List?) ?? const [], isEmpty);

        // Undo all 3 lifecycle commands back to beforeAssets, then redo AppendVideoAsset.
        session.undo();
        session.undo();
        session.undo();
        await tester.pumpAndSettle();
        final undoneAssets =
            ((session.professional.nleDocument.toJson()['assets'] as List?) ??
                    const [])
                .length;
        expect(undoneAssets, beforeAssets);

        expect(session.canRedo, isTrue);
        session.redo();
        await tester.pumpAndSettle();
        final redoneAssets =
            ((session.professional.nleDocument.toJson()['assets'] as List?) ??
                    const [])
                .length;
        expect(redoneAssets, beforeAssets + 1);

        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: null callbacks degrade honestly inline without exceptions or state mutation',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: 1280,
            useBackgroundJsonEncode: false,
          ),
        );
        await tester.pumpAndSettle();
        await _openMediaBin(tester);

        final beforeRev = session.professional.nleDocument.revision;

        final toggle = await _scrollToLifecycleToggle(tester);
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        await _tapInMediaBin(tester, const Key('lifecycle-append-video-asset'));

        expect(session.professional.nleDocument.revision, beforeRev);
        expect(find.byKey(const Key('lifecycle-inline-feedback')), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: responsive viewports (1280x800, 390x844, 1120x760) keep >=48x48dp touch target, zero overflow, zero modals',
      (tester) async {
        for (final size in const [
          Size(1280, 800),
          Size(390, 844),
          Size(1120, 760),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          await tester.pumpWidget(
            StudioDesktopShellApp(
              session: session,
              initialRoute: StudioDesktopRoute.workbench,
              initialWidth: size.width,
              useBackgroundJsonEncode: false,
            ),
          );
          await tester.pumpAndSettle();
          await _openMediaBin(tester);

          final toggle = await _scrollToLifecycleToggle(tester);
          expect(toggle, findsOneWidget, reason: 'toggle visible at $size');
          final rect = tester.getRect(toggle);
          expect(rect.width, greaterThanOrEqualTo(48.0), reason: 'width at $size');
          expect(rect.height, greaterThanOrEqualTo(48.0), reason: 'height at $size');

          await tester.tap(toggle);
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('project-asset-lifecycle-strip')),
            findsOneWidget,
            reason: 'strip expanded at $size',
          );
          expect(find.byType(AlertDialog), findsNothing);
          expect(tester.takeException(), isNull, reason: 'no overflow at $size');

          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pumpAndSettle();
          session.dispose();
        }
        tester.view.reset();
      },
    );

    test('T5: static redline & Web-safe guard on studio_desktop_shell_app.dart', () {
      final src = File('lib/studio_desktop_shell_app.dart').readAsStringSync();
      expect(
        src,
        contains(
          "import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';",
        ),
      );
      expect(
        src,
        contains('final AppendVideoAssetCallback? onRequestAppendVideoAsset;'),
      );
      expect(
        src,
        contains(
          'final AttachPreviewProxiesCallback? onRequestAttachPreviewProxies;',
        ),
      );
      expect(
        src,
        contains(
          'onRequestAppendVideoAsset: widget.onRequestAppendVideoAsset,',
        ),
      );
      expect(
        src,
        contains(
          RegExp(
            r'onRequestAttachPreviewProxies:\s*widget\.onRequestAttachPreviewProxies,',
          ),
        ),
      );

      for (final forbidden in const [
        "import 'dart:io'",
        "import 'dart:ffi'",
        "import 'dart:isolate'",
        "import 'dart:html'",
        "import 'package:flutter/material.dart'",
        "import 'package:studio_sdk/studio_sdk.dart'",
        'showDialog',
        'AlertDialog',
        'showModalBottomSheet',
        'syncLock',
      ]) {
        expect(src, isNot(contains(forbidden)), reason: 'forbidden: $forbidden');
      }
    });
  });
  _unifiedScrollTests();
}

MediaBinEntry _scrollEntry(
  String id,
  String name, {
  MediaBinType type = MediaBinType.video,
  bool offline = false,
  List<String> tags = const [],
}) => MediaBinEntry(
  name: name,
  type: type,
  offline: offline,
  tags: tags,
  source: MediaCacheSource(
    assetId: id,
    uri: 'file:///clips/$id.mp4',
    sourceHash: 'a' * 64,
    durationUs: 2000000,
  ),
);

final Finder _scrollBin = find.byType(MediaBinPanel);
const Key _cacheToggle = Key('media-cache-toggle');
final Finder _tagField = find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.labelText == '标签（逗号分隔）',
);

ScrollPosition _binScrollPosition(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: _scrollBin,
            matching: find.byType(Scrollable, skipOffstage: false),
            skipOffstage: false,
          )
          .first,
    )
    .position;

Finder _allBin(Finder f) =>
    find.descendant(of: _scrollBin, matching: f, skipOffstage: false);

bool _binTargetVisible(WidgetTester tester, Finder target) {
  if (target.evaluate().length != 1) return false;
  final viewport = tester.getRect(_scrollBin);
  final rect = tester.getRect(target);
  return rect.top >= viewport.top - 0.5 &&
      rect.bottom <= viewport.bottom + 0.5 &&
      rect.left >= viewport.left - 0.5 &&
      rect.right <= viewport.right + 0.5 &&
      target.hitTestable().evaluate().length == 1;
}

Future<void> _dragBin(
  WidgetTester tester,
  double contentDelta, {
  bool mouseWheel = false,
}) async {
  final root = find.byKey(MediaBinPanel.panelKey);
  final rect = tester.getRect(root);
  final start = Offset(rect.left + 3, rect.center.dy);
  if (mouseWheel) {
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: start,
        scrollDelta: Offset(0, contentDelta),
        kind: PointerDeviceKind.mouse,
      ),
    );
  } else {
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(Offset(0, contentDelta < 0 ? 24 : -24));
    await tester.pump();
    await gesture.moveBy(Offset(0, -contentDelta));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
  }
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _revealInBin(
  WidgetTester tester,
  Finder target, {
  bool mouseWheel = false,
}) async {
  for (var i = 0; i < 100; i++) {
    if (_binTargetVisible(tester, target)) return;
    final position = _binScrollPosition(tester);
    final viewport = tester.getRect(_scrollBin);
    var delta = 100.0;
    Element? hidden;
    if (target.evaluate().isEmpty && target is MatchFinder) {
      void visit(Element element) {
        if (hidden == null && target.matches(element)) {
          hidden = element;
        }
        element.visitChildren(visit);
      }
      tester.element(_scrollBin).visitChildren(visit);
    }
    if (target.evaluate().isNotEmpty) {
      final rect = tester.getRect(target);
      if (rect.height > 0) {
        delta = rect.center.dy - viewport.center.dy;
      }
    }
    final hiddenBox = hidden?.renderObject;
    if (hiddenBox is RenderBox && hiddenBox.hasSize) {
      final center = hiddenBox.localToGlobal(hiddenBox.size.center(Offset.zero));
      delta = center.dy - viewport.center.dy;
    }
    final step = viewport.height * 0.6;
    delta = delta.clamp(-step, step).toDouble();
    if (delta.abs() < 1) break;
    final before = position.pixels;
    await _dragBin(tester, delta, mouseWheel: mouseWheel);
    if ((position.pixels - before).abs() < 0.1) break;
  }
  expect(
    _binTargetVisible(tester, target),
    isTrue,
    reason: _binRevealReason(tester, target),
  );
}

String _binRevealReason(WidgetTester tester, Finder target) {
  final targetRect = target.evaluate().isEmpty
      ? 'absent'
      : tester.getRect(target).toString();
  final panelRect = tester.getRect(_scrollBin);
  return 'Must reach $target by scrolling; panel=$panelRect; target=$targetRect';
}

Future<void> _realTapInBin(
  WidgetTester tester,
  Finder target, {
  bool mouseWheel = false,
  bool checkTouch = false,
}) async {
  await _revealInBin(tester, target, mouseWheel: mouseWheel);
  if (checkTouch) {
    final size = tester.getSize(target);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

bool _binFieldFocused(WidgetTester tester, Key key) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(key, skipOffstage: false),
        matching: find.byType(EditableText, skipOffstage: false),
        skipOffstage: false,
      ),
    )
    .focusNode
    .hasFocus;

String _binFieldText(WidgetTester tester, Finder field) => tester
    .widget<EditableText>(
      find.descendant(
        of: field,
        matching: find.byType(EditableText, skipOffstage: false),
        skipOffstage: false,
      ),
    )
    .controller
    .text;

class _ResizableBin {
  final height = ValueNotifier<double>(238);
}

Future<void> _mountUnifiedBin(
  WidgetTester tester,
  DesktopWorkbenchSession session,
  _ResizableBin layout, {
  Size window = const Size(1280, 800),
  Future<MediaBinEntry> Function(String)? probe,
}) async {
  tester.view.physicalSize = window;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: ValueListenableBuilder<double>(
            valueListenable: layout.height,
            builder: (context, height, _) => SizedBox(
              width: window.width,
              height: height,
              child: MediaBinPanel(
                session: session,
                probe: probe ?? ((uri) async => _scrollEntry('imported', uri)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _closeUnifiedBin(
  WidgetTester tester,
  DesktopWorkbenchSession session,
  _ResizableBin layout,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  session.dispose();
  layout.height.dispose();
}

void _unifiedScrollTests() {
  group('MediaBinPanel unified scrolling', () {
    const windows = [
      Size(1280, 800),
      Size(390, 844),
      Size(1120, 760),
      Size(1920, 1080),
    ];
    for (final window in windows) {
      testWidgets('shell $window exposes assets and cache without overflow', (
        tester,
      ) async {
        tester.view.physicalSize = window;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.putMedia(_scrollEntry('shell-video', 'Shell video'));
        await tester.pumpWidget(
          StudioDesktopShellApp(
            session: session,
            initialRoute: StudioDesktopRoute.workbench,
            initialWidth: window.width,
            useBackgroundJsonEncode: false,
          ),
        );
        await tester.pumpAndSettle();
        await _openMediaBin(tester);
        expect(tester.takeException(), isNull);

        final mouse = window.width > 1000;
        final lifecycle = find.byKey(MediaBinPanel.assetLifecycleToggleKey);
        await _realTapInBin(
          tester,
          lifecycle,
          mouseWheel: mouse,
          checkTouch: true,
        );
        expect(
          find.byKey(
            const Key('project-asset-lifecycle-strip'),
            skipOffstage: false,
          ),
          findsOneWidget,
        );
        final insert = find.descendant(
          of: find.byKey(MediaBinPanel.mediaEntryKey('shell-video')),
          matching: find.text('插入时间线'),
        );
        final beforeClips = session.clips.length;
        await _revealInBin(tester, insert, mouseWheel: mouse);
        final insertButton = find.ancestor(
          of: insert,
          matching: find.byType(TextButton),
        );
        expect(tester.getSize(insertButton).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(insertButton).width, greaterThanOrEqualTo(48));
        await tester.tap(insert);
        await tester.pumpAndSettle();
        expect(session.clips.length, beforeClips + 1);

        await _realTapInBin(
          tester,
          find.byKey(_cacheToggle),
          mouseWheel: mouse,
        );
        expect(find.text('媒体缓存 ▾', skipOffstage: false), findsOneWidget);
        await _revealInBin(
          tester,
          find.byKey(MediaBinPanel.importButtonKey),
          mouseWheel: mouse,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(AlertDialog), findsNothing);
        final unified = find.descendant(
          of: _scrollBin,
          matching: find.byType(CustomScrollView),
        );
        expect(unified, findsOneWidget);
        expect(tester.getSize(unified), tester.getSize(_scrollBin));
        expect(
          tester.widget<CustomScrollView>(unified).key,
          MediaBinPanel.panelKey,
        );
        expect(
          tester.widget<CustomScrollView>(unified).scrollDirection,
          Axis.vertical,
        );

        session.undo();
        await tester.pumpAndSettle();
        expect(session.clips.length, beforeClips);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      });
    }

    testWidgets(
      'search, tags, filters, focus and expanded panels survive scrolling and resizing',
      (tester) async {
        final session = DesktopWorkbenchSession();
        session.putMedia(
          _scrollEntry('match', 'Alpha match', tags: ['travel']),
        );
        session.putMedia(_scrollEntry('online', 'Alpha online'));
        session.putMedia(
          _scrollEntry(
            'audio',
            'Alpha audio',
            type: MediaBinType.audio,
            tags: ['travel'],
          ),
        );
        session.putMedia(
          _scrollEntry(
            'offline',
            'Alpha offline',
            offline: true,
            tags: ['travel'],
          ),
        );
        for (var i = 0; i < 4; i++) {
          session.putMedia(
            _scrollEntry('extra$i', 'Alpha extra $i', tags: ['travel']),
          );
        }
        final layout = _ResizableBin();
        await _mountUnifiedBin(tester, session, layout);
        final binState = tester.state(_scrollBin);
        expect(_binScrollPosition(tester).pixels, 0);

        final search = find.byKey(MediaBinPanel.searchFieldKey);
        await _revealInBin(tester, search);
        await tester.enterText(search, 'Alpha');
        await tester.pumpAndSettle();
        await _revealInBin(tester, _tagField);
        await tester.enterText(_tagField, 'travel');
        await tester.pumpAndSettle();

        await _realTapInBin(tester, find.byType(DropdownButton<MediaBinType>));
        await tester.tap(find.text('video').last);
        await tester.pumpAndSettle();
        await _realTapInBin(
          tester,
          find.byType(DropdownButton<MediaBinStatus>),
        );
        await tester.tap(find.text('online').last);
        await tester.pumpAndSettle();

        expect(
          find.byKey(MediaBinPanel.mediaEntryKey('match'), skipOffstage: false),
          findsOneWidget,
        );
        for (final id in ['online', 'audio', 'offline']) {
          expect(
            find.byKey(MediaBinPanel.mediaEntryKey(id), skipOffstage: false),
            findsNothing,
          );
        }

        await _realTapInBin(
          tester,
          find.byKey(MediaBinPanel.assetLifecycleToggleKey),
          checkTouch: true,
        );
        await _realTapInBin(tester, find.byKey(_cacheToggle));
        final offlineBefore = tester.state(
          _allBin(find.byType(OfflineMediaRelinkPanel, skipOffstage: false)),
        );
        final archiveBefore = tester.state(
          _allBin(find.byType(StreamingArchivePanel, skipOffstage: false)),
        );

        // Leave a redo entry so scrolling must preserve both history stacks.
        session.insertClip(assetId: 'match', label: 'Alpha match');
        session.insertClip(assetId: 'match', label: 'Alpha second');
        session.undo();
        await tester.pumpAndSettle();

        await _realTapInBin(tester, search);
        expect(_binFieldFocused(tester, MediaBinPanel.searchFieldKey), isTrue);
        final searchState = tester.state(search);

        String snapshot() => jsonEncode({
          'document': session.professional.nleDocument.toJson(),
          'clips': [for (final c in session.clips) c.id],
          'media': [for (final m in session.media) m.toJson()],
          'undo': session.undoDepth,
          'redo': session.redoDepth,
        });
        final before = snapshot();

        await _revealInBin(tester, find.byKey(_cacheToggle));
        expect(
          tester
              .getRect(
                find.byKey(MediaBinPanel.searchFieldKey, skipOffstage: false),
              )
              .bottom,
          lessThan(tester.getRect(_scrollBin).top),
        );
        expect(_binFieldFocused(tester, MediaBinPanel.searchFieldKey), isTrue);

        for (final height in [760.0, 209.2, 269.6, 439.6, 238.0]) {
          layout.height.value = height;
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(tester.state(_scrollBin), same(binState));
          expect(
            _binFieldFocused(tester, MediaBinPanel.searchFieldKey),
            isTrue,
          );
        }

        await _revealInBin(tester, search, mouseWheel: true);
        expect(tester.state(search), same(searchState));
        expect(_binFieldText(tester, search), 'Alpha');
        expect(_binFieldText(tester, _tagField), 'travel');
        expect(_binFieldFocused(tester, MediaBinPanel.searchFieldKey), isTrue);
        expect(
          tester
              .widget<DropdownButton<MediaBinType>>(
                find.byType(DropdownButton<MediaBinType>),
              )
              .value,
          MediaBinType.video,
        );
        expect(
          tester
              .widget<DropdownButton<MediaBinStatus>>(
                find.byType(DropdownButton<MediaBinStatus>),
              )
              .value,
          MediaBinStatus.online,
        );
        expect(
          _allBin(
            find.byKey(
              const Key('project-asset-lifecycle-strip'),
              skipOffstage: false,
            ),
          ),
          findsOneWidget,
        );
        expect(find.text('媒体缓存 ▾', skipOffstage: false), findsOneWidget);
        expect(
          tester.state(
            _allBin(find.byType(OfflineMediaRelinkPanel, skipOffstage: false)),
          ),
          same(offlineBefore),
        );
        expect(
          tester.state(
            _allBin(find.byType(StreamingArchivePanel, skipOffstage: false)),
          ),
          same(archiveBefore),
        );
        expect(
          find.byKey(
            MediaBinPanel.mediaEntryKey('online'),
            skipOffstage: false,
          ),
          findsNothing,
        );
        expect(snapshot(), before);

        // An ordinary rebuild in the middle of the panel keeps the scroll offset.
        await _revealInBin(
          tester,
          find.byKey(MediaBinPanel.assetLifecycleToggleKey),
        );
        final offset = _binScrollPosition(tester).pixels;
        session.insertClip(assetId: 'match', label: 'Notify rebuild');
        await tester.pumpAndSettle();
        expect(_binScrollPosition(tester).pixels, closeTo(offset, 0.01));
        session.undo();
        await tester.pumpAndSettle();

        final material = tester.widget<Material>(
          find
              .descendant(of: _scrollBin, matching: find.byType(Material))
              .first,
        );
        expect(material.clipBehavior, Clip.antiAlias);
        expect(material.color, const Color(EditingBayTokens.canvas));
        expect(
          find.descendant(
            of: _scrollBin,
            matching: find.byType(CustomScrollView),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(MediaBinPanel.panelKey),
            matching: find.byType(ListView),
          ),
          findsNothing,
        );
        await _closeUnifiedBin(tester, session, layout);
      },
    );

    testWidgets(
      'inline path, processing and error states remain accessible at low height',
      (tester) async {
        final session = DesktopWorkbenchSession();
        session.putMedia(_scrollEntry('v1', 'Available asset'));
        final layout = _ResizableBin()..height.value = 209.2;
        final pending = Completer<MediaBinEntry>();
        var probes = 0;
        await _mountUnifiedBin(
          tester,
          session,
          layout,
          window: const Size(390, 844),
          probe: (uri) {
            probes++;
            return pending.future;
          },
        );

        final importButton = find.byKey(MediaBinPanel.importButtonKey);
        await _realTapInBin(tester, importButton, checkTouch: true);
        final card = find.byKey(MediaBinPanel.pathInlineCardKey);
        expect(card, findsOneWidget);
        expect(_binTargetVisible(tester, card), isTrue);

        await tester.enterText(
          find.byKey(MediaBinPanel.pathFieldKey),
          '/tmp/cancel.mp4',
        );
        await _realTapInBin(tester, find.byKey(_cacheToggle));
        await _revealInBin(tester, find.byKey(MediaBinPanel.pathFieldKey));
        expect(
          _binFieldText(tester, find.byKey(MediaBinPanel.pathFieldKey)),
          '/tmp/cancel.mp4',
        );
        await _realTapInBin(tester, find.text('取消'));
        expect(card, findsNothing);
        expect(probes, 0);

        await _realTapInBin(tester, importButton);
        expect(_binTargetVisible(tester, card), isTrue);
        await tester.enterText(
          find.byKey(MediaBinPanel.pathFieldKey),
          '/tmp/fail.mp4',
        );
        await _realTapInBin(tester, find.byKey(MediaBinPanel.pathConfirmKey));
        expect(
          find.text('处理中 / generating', skipOffstage: false),
          findsOneWidget,
        );
        await _revealInBin(tester, find.text('处理中 / generating'));
        await _realTapInBin(
          tester,
          find.byKey(MediaBinPanel.assetLifecycleToggleKey),
        );
        await _revealInBin(tester, find.byKey(_cacheToggle));

        pending.completeError(StateError('scroll-test import failure'));
        await tester.pumpAndSettle();
        expect(
          find.text('处理中 / generating', skipOffstage: false),
          findsNothing,
        );
        await _revealInBin(tester, find.byKey(MediaBinPanel.messageKey));
        expect(
          find.textContaining('scroll-test import failure'),
          findsOneWidget,
        );
        await _revealInBin(
          tester,
          find.byKey(MediaBinPanel.mediaEntryKey('v1')),
        );
        expect(find.text('媒体缓存 ▾', skipOffstage: false), findsOneWidget);
        await _revealInBin(tester, find.byKey(_cacheToggle));
        await _revealInBin(tester, importButton);
        expect(tester.widget<TextButton>(importButton).onPressed, isNotNull);
        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.takeException(), isNull);
        await _closeUnifiedBin(tester, session, layout);
      },
    );

    testWidgets(
      'tall panel starts at top and needs no scrolling when all content fits',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final layout = _ResizableBin()..height.value = 1800;
        await _mountUnifiedBin(
          tester,
          session,
          layout,
          window: const Size(1920, 1800),
        );
        expect(_binScrollPosition(tester).pixels, 0);
        expect(_binScrollPosition(tester).maxScrollExtent, 0);
        final top = tester
            .getTopLeft(find.byKey(MediaBinPanel.statusBadgeKey))
            .dy;
        final lifecycle = tester
            .getTopLeft(find.byKey(MediaBinPanel.assetLifecycleToggleKey))
            .dy;
        final cache = tester.getTopLeft(find.byKey(_cacheToggle)).dy;
        expect(top, lessThan(lifecycle));
        expect(lifecycle, lessThan(cache));
        final unified = find.descendant(
          of: _scrollBin,
          matching: find.byType(CustomScrollView),
        );
        expect(unified, findsOneWidget);
        expect(tester.widget<CustomScrollView>(unified).slivers.length, 3);
        expect(
          tester.widget<CustomScrollView>(unified).slivers,
          everyElement(isA<SliverToBoxAdapter>()),
        );
        expect(tester.takeException(), isNull);
        await _closeUnifiedBin(tester, session, layout);
      },
    );
  });
}
