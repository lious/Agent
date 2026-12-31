import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

MediaBinEntry _sampleEntry({
  required String id,
  required String name,
  bool offline = false,
  MediaBinType type = MediaBinType.video,
  List<String> tags = const [],
}) {
  return MediaBinEntry(
    name: name,
    type: type,
    tags: tags,
    source: MediaCacheSource(
      assetId: id,
      uri: 'file:///clips/$id.mp4',
      sourceHash: 'a' * 64,
      durationUs: 5000000,
    ),
    offline: offline,
  );
}

final _shaVideo = 'sha256:${'b' * 64}';
final _shaProxy = 'sha256:${'c' * 64}';
final _shaPts = 'sha256:${'d' * 64}';

AppendVideoAssetRequest _buildValidAppendRequest() {
  const assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f888';
  const rightsId = '01a21091-0dd7-76d9-a000-6df9aee8c888';
  final asset = <String, dynamic>{
    'contentFingerprint': _shaVideo,
    'externalLocator': null,
    'id': assetId,
    'kind': 'video',
    'name': 'slice2-lifecycle-clip.mp4',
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
    clipId: '01a21091-0dd7-7ab3-881f-1f870ad6c888',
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

final class _FakeQuota implements MediaCacheQuotaPort {
  bool manual = false;
  int clearCalls = 0;
  final List<Completer<void>> pending = [];
  MediaCacheUsage current = const MediaCacheUsage(
    framesBytes: 100,
    peaksBytes: 20,
    proxiesBytes: 30,
    quotaBytes: 256 * 1024 * 1024,
    pinnedCount: 1,
  );

  @override
  int get quotaBytes => current.quotaBytes;
  @override
  Future<MediaCacheUsage> usage() async => current;
  @override
  Future<void> setQuotaBytes(int bytes) async {}
  @override
  void setProjectSourceHashes(Iterable<String> values) {}

  @override
  Future<MediaCacheCleanupResult> enforceQuota() => _clean(false);
  @override
  Future<MediaCacheCleanupResult> clearUnpinned() {
    clearCalls++;
    return _clean(true);
  }

  Future<MediaCacheCleanupResult> _clean(bool clear) async {
    if (manual) {
      final gate = Completer<void>();
      pending.add(gate);
      await gate.future;
    }
    return MediaCacheCleanupResult(
      usage: current,
      removedBytes: 100,
      message: clear ? '已清空非 pin 缓存，保留被 pin 的缓存' : 'LRU 清理完成',
    );
  }

  void release() {
    for (final gate in pending) {
      if (!gate.isCompleted) gate.complete();
    }
    pending.clear();
  }
}

final class _FakeGenerator implements ProxyGeneratorPort {
  int calls = 0;
  @override
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode) async {
    calls++;
    return ProxyArtifact(
      sourceHash: entry.source.sourceHash,
      mode: mode,
      uri: 'file:///proxies/${entry.id}.mkv',
      hash: 'proxy-hash-1',
      width: 640,
      height: 360,
    );
  }
}

Future<void> _pumpApp(
  WidgetTester tester, {
  required Size size,
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
  StudioDesktopRoute route = StudioDesktopRoute.hub,
  CreationDraftsController? drafts,
  DesktopWorkbenchSession? session,
  MediaProbe? probe,
  ProxyGeneratorPort? generator,
  AppendVideoAssetCallback? append,
  AttachPreviewProxiesCallback? attach,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: kind,
      initialRoute: route,
      initialWidth: size.width,
      drafts: drafts,
      session: session,
      mediaProbe: probe,
      proxyGenerator: generator,
      onRequestAppendVideoAsset: append,
      onRequestAttachPreviewProxies: attach,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

CreationDraftsController _seededDrafts() => CreationDraftsController(
  seed: [
    CreationDraft(
      id: 'draft-demo-1',
      title: '产品开箱预告',
      kind: CreationDraftKind.marketing,
      updatedAt: DateTime(2026, 12, 31, 10),
    ),
  ],
  clock: () => DateTime(2026, 12, 31, 12),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  expect(finder, findsWidgets);
  await tester.ensureVisible(finder.first);
  await tester.pump();
  await tester.tap(finder.first, warnIfMissed: false);
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String keyName) =>
    _tap(tester, find.byKey(Key(keyName)));

Future<void> _chooseLocale(
  WidgetTester tester,
  String toggleKey,
  String bcp47,
) async {
  await _tapKey(tester, toggleKey);
  await _tapKey(tester, 'workbench-language-option-$bcp47');
  expect(find.byType(Dialog), findsNothing);
  expect(find.byType(AlertDialog), findsNothing);
}

Future<void> _openMediaBin(WidgetTester tester) async {
  final compact = find.byKey(const Key('workbench-compact-media-tab'));
  if (compact.evaluate().isNotEmpty) {
    await tester.tap(compact);
    await tester.pumpAndSettle();
  }
  final bin = find.byKey(const Key('media-bin-tab'));
  expect(bin, findsOneWidget);
  await tester.tap(bin);
  await tester.pumpAndSettle();
}

Future<void> _openDraftFromHub(WidgetTester tester) async {
  await _tapKey(tester, 'creation-hub-nav-drafts');
  await _tapKey(tester, 'creation-hub-draft-menu-draft-demo-1');
  await _tapKey(tester, 'draft-menu-open');
  expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
}

Future<void> _selectDropdown(
  WidgetTester tester,
  Finder dropdown,
  String optionText,
) async {
  await _tap(tester, dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(optionText).last, warnIfMissed: false);
  await tester.pumpAndSettle();
}

TextDirection _directionOf(WidgetTester tester, Finder finder) =>
    Directionality.of(tester.element(finder.first));

Directory _repoRoot() {
  var dir = Directory.current.absolute;
  for (var i = 0; i < 8; i++) {
    if (Directory('${dir.path}/.git').existsSync() ||
        File('${dir.path}/.git').existsSync()) {
      return dir;
    }
    dir = dir.parent;
  }
  throw StateError('no repo root');
}

void main() {
  setUp(WorkbenchLocaleStore.shared.resetForTest);
  tearDown(WorkbenchLocaleStore.shared.resetForTest);

  testWidgets(
    'T1: hub switches English, hub settings overlay follows, then workbench keeps Japanese',
    (tester) async {
      final drafts = _seededDrafts();
      final session = DesktopWorkbenchSession();
      addTearDown(drafts.dispose);
      addTearDown(session.dispose);
      await _pumpApp(
        tester,
        size: const Size(1440, 900),
        drafts: drafts,
        session: session,
      );

      await _chooseLocale(tester, 'creation-hub-language-toggle', 'en');
      expect(
        find.descendant(
          of: find.byKey(MediaProxyToolbar.openButtonKey),
          matching: find.text('Media bin'),
        ),
        findsOneWidget,
      );

      await _tapKey(tester, 'creation-hub-nav-settings');
      expect(
        find.byKey(const Key('settings-capability-center')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('settings-capability-center')),
          matching: find.text('Settings and capabilities'),
        ),
        findsOneWidget,
      );
      for (final entry in settingsCenterEntries) {
        expect(find.byKey(Key('settings-entry-${entry.name}')), findsOneWidget);
      }
      expect(find.text('Device pairing'), findsOneWidget);
      expect(find.text('Release compliance check'), findsOneWidget);

      await _chooseLocale(tester, 'settings-language-toggle', 'ja');
      expect(
        find.descendant(
          of: find.byKey(const Key('settings-capability-center')),
          matching: find.text('設定と機能'),
        ),
        findsOneWidget,
      );
      expect(find.text('デバイスのペアリング'), findsOneWidget);
      await _tapKey(tester, 'settings-close');

      await _openDraftFromHub(tester);
      await _openMediaBin(tester);
      expect(find.text('メディアを読み込む'), findsWidgets);
      expect(find.text('メディアを検索'), findsWidgets);

      await _tapKey(tester, 'workbench-settings');
      expect(
        find.descendant(
          of: find.byKey(const Key('settings-capability-center')),
          matching: find.text('設定と機能'),
        ),
        findsOneWidget,
      );
      expect(find.text('モデルパック管理'), findsOneWidget);
    },
  );

  testWidgets(
    'T2: import path card survives Spanish switch, import and insert undo',
    (tester) async {
      final drafts = _seededDrafts();
      final session = DesktopWorkbenchSession();
      addTearDown(drafts.dispose);
      addTearDown(session.dispose);
      await _pumpApp(
        tester,
        size: const Size(1440, 900),
        route: StudioDesktopRoute.workbench,
        drafts: drafts,
        session: session,
        probe: (uri) async => _sampleEntry(id: 'v2', name: 'v2.mp4'),
      );
      await _openMediaBin(tester);
      await _tapKey(tester, 'media-bin-import');
      await tester.enterText(
        find.byKey(MediaBinPanel.pathFieldKey),
        'file:///clips/v2.mp4',
      );
      await tester.pump();
      final undoBefore = session.undoDepth;
      await _chooseLocale(tester, 'workbench-language-toggle', 'es');
      expect(find.byKey(MediaBinPanel.pathInlineCardKey), findsOneWidget);
      expect(find.text('Importar medios'), findsWidgets);
      final pathEditable = tester.widget<EditableText>(
        find.descendant(
          of: find.byKey(MediaBinPanel.pathFieldKey),
          matching: find.byType(EditableText),
        ),
      );
      expect(pathEditable.controller.text, 'file:///clips/v2.mp4');
      expect(session.undoDepth, undoBefore);

      await _tapKey(tester, 'media-path-confirm');
      await tester.pumpAndSettle();
      expect(session.media.any((e) => e.name == 'v2.mp4'), isTrue);

      final clipsBefore = session.clips.length;
      await _tap(
        tester,
        find.descendant(
          of: find.byKey(MediaBinPanel.mediaEntryKey('v2')),
          matching: find.text('Insertar en la línea de tiempo'),
        ),
      );
      await tester.pumpAndSettle();
      expect(session.clips.length, clipsBefore + 1);
      final inserted = session.clips.last;
      expect(inserted.label, 'v2.mp4');
      expect(inserted.trackId, 'V1');
      await _tapKey(tester, 'workbench-undo');
      await tester.pumpAndSettle();
      expect(session.clips.length, clipsBefore);
    },
  );

  testWidgets('T3: search, tags and filters survive Japanese switch', (
    tester,
  ) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.putMedia(_sampleEntry(id: 'zh1', name: '中文素材', tags: ['人物']));
    session.putMedia(_sampleEntry(id: 'ar1', name: 'مقطع عربي', tags: ['人物']));
    session.putMedia(
      _sampleEntry(id: 'off1', name: '离线素材', offline: true, tags: ['人物']),
    );
    session.putMedia(
      _sampleEntry(
        id: 'aud1',
        name: '音频素材',
        type: MediaBinType.audio,
        tags: ['人物'],
      ),
    );
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = WorkbenchLocaleStore.shared;
    await tester.pumpWidget(
      MaterialApp(
        theme: EditingBayTokens.themeData(),
        home: Scaffold(
          body: WorkbenchLocaleHost(
            store: store,
            builder: (context) => MediaBinPanel(session: session),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(MediaBinPanel.searchFieldKey), '素材');
    await tester.pump();
    final tagField = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == '标签（逗号分隔）',
    );
    await tester.enterText(tagField, '人物');
    await tester.pump();
    await _selectDropdown(
      tester,
      find.byType(DropdownButton<MediaBinType>),
      '视频',
    );
    await _selectDropdown(
      tester,
      find.byType(DropdownButton<MediaBinStatus>),
      '离线',
    );
    expect(find.byKey(MediaBinPanel.mediaEntryKey('off1')), findsOneWidget);
    expect(find.byKey(MediaBinPanel.mediaEntryKey('zh1')), findsNothing);

    store.selectLocale(StudioUiLocale.ja);
    await tester.pumpAndSettle();
    expect(find.byKey(MediaBinPanel.mediaEntryKey('off1')), findsOneWidget);
    expect(find.byKey(MediaBinPanel.mediaEntryKey('zh1')), findsNothing);
    expect(find.byKey(MediaBinPanel.mediaEntryKey('aud1')), findsNothing);
    final search = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(MediaBinPanel.searchFieldKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(search.controller.text, '素材');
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
      MediaBinStatus.offline,
    );
    expect(find.text('動画'), findsWidgets);
    expect(find.text('オフライン'), findsWidgets);
    expect(find.text('メディアを検索'), findsOneWidget);
  });

  testWidgets(
    'T4: global half proxy, generate proxy, relink card in Arabic keeps name, cancel',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.putMedia(_sampleEntry(id: 'v1', name: 'A-Roll'));
      session.putMedia(
        _sampleEntry(id: 'off1', name: '离线素材 {name}', offline: true),
      );
      final generator = _FakeGenerator();
      await tester.binding.setSurfaceSize(const Size(1440, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkbenchLocaleStore.shared;
      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: WorkbenchLocaleHost(
              store: store,
              builder: (context) => Column(
                children: [
                  MediaProxyToolbar(session: session, onOpen: () {}),
                  Expanded(
                    child: MediaBinPanel(
                      session: session,
                      generator: generator,
                      probe: (uri) async =>
                          _sampleEntry(id: 'off1', name: '离线素材 {name}'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      store.selectLocale(StudioUiLocale.en);
      await tester.pumpAndSettle();

      await _selectDropdown(
        tester,
        find.byKey(MediaProxyToolbar.globalProxyModeKey),
        '1/2 proxy',
      );
      expect(session.proxyMode, ProxyMode.half);
      await _tap(
        tester,
        find.descendant(
          of: find.byKey(MediaBinPanel.mediaEntryKey('v1')),
          matching: find.text('Generate proxy'),
        ),
      );
      await tester.pumpAndSettle();
      expect(generator.calls, 1);

      await _tap(
        tester,
        find.descendant(
          of: find.byKey(MediaBinPanel.mediaEntryKey('off1')),
          matching: find.text('Relink'),
        ),
      );
      await tester.enterText(
        find.byKey(MediaBinPanel.pathFieldKey),
        '/media/new.mp4',
      );
      await tester.pump();
      store.selectLocale(StudioUiLocale.ar);
      await tester.pumpAndSettle();
      expect(find.textContaining('إعادة الربط'), findsWidgets);
      expect(find.textContaining('离线素材 {name}'), findsWidgets);
      expect(
        _directionOf(tester, find.byKey(MediaBinPanel.pathFieldKey)),
        TextDirection.ltr,
      );
      final before = session.media.map((e) => '${e.id}:${e.offline}').toList();
      await _tap(tester, find.text('إلغاء'));
      await tester.pumpAndSettle();
      expect(find.byKey(MediaBinPanel.pathInlineCardKey), findsNothing);
      expect(session.media.map((e) => '${e.id}:${e.offline}').toList(), before);
    },
  );

  testWidgets(
    'T5: cache cleanup in flight and lifecycle feedback follow language',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final quota = _FakeQuota()..manual = true;
      var appendCalls = 0;
      var attachCalls = 0;
      await tester.binding.setSurfaceSize(const Size(1440, 1600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkbenchLocaleStore.shared;
      Widget panel({bool withHost = true}) => MaterialApp(
        theme: EditingBayTokens.themeData(),
        home: Scaffold(
          body: WorkbenchLocaleHost(
            store: store,
            builder: (context) => MediaBinPanel(
              session: session,
              mediaCacheQuota: quota,
              onRequestAppendVideoAsset: withHost
                  ? () async {
                      appendCalls++;
                      return _buildValidAppendRequest();
                    }
                  : null,
              onRequestAttachPreviewProxies: withHost
                  ? (assetId, hash) async {
                      attachCalls++;
                      return _buildValidProxyResources(assetId, hash);
                    }
                  : null,
            ),
          ),
        ),
      );
      await tester.pumpWidget(panel());
      await tester.pumpAndSettle();

      await _tapKey(tester, 'media-cache-toggle');
      await tester.pumpAndSettle();
      await _tapKey(tester, 'media-cache-clear');
      await tester.pump();
      expect(find.text('清空非 pin 缓存中…'), findsOneWidget);
      store.selectLocale(StudioUiLocale.en);
      await tester.pumpAndSettle();
      expect(find.text('Clearing unpinned cache…'), findsOneWidget);
      quota.release();
      await tester.pumpAndSettle();
      expect(
        find.text('Cleared unpinned cache; pinned cache kept'),
        findsOneWidget,
      );
      expect(quota.clearCalls, 1);

      await _tapKey(tester, 'media-bin-asset-lifecycle-toggle');
      await tester.pumpAndSettle();
      expect(find.text('Video assets and preview proxies'), findsOneWidget);
      await _tapKey(tester, 'lifecycle-append-video-asset');
      await tester.pumpAndSettle();
      expect(appendCalls, 1);
      expect(
        find.text(
          'Registered the video asset and appended it to the timeline (undoable)',
        ),
        findsOneWidget,
      );
      await _tapKey(tester, 'lifecycle-attach-proxies');
      await tester.pumpAndSettle();
      expect(attachCalls, 1);
      store.selectLocale(StudioUiLocale.ja);
      await tester.pumpAndSettle();
      expect(find.text('プレビュー用プロキシのインデックスを関連付けました（元に戻せます）'), findsOneWidget);
      expect(appendCalls, 1);
      expect(attachCalls, 1);
      await _tapKey(tester, 'lifecycle-discard-proxies');
      await tester.pumpAndSettle();
      expect(find.text('現在のプレビュー用プロキシ参照の関連付けを解除しました（元に戻せます）'), findsOneWidget);

      store.selectLocale(StudioUiLocale.es);
      await tester.pumpWidget(panel(withHost: false));
      await tester.pumpAndSettle();
      if (find
          .byKey(ProjectAssetLifecycleStrip.appendVideoAssetKey)
          .evaluate()
          .isEmpty) {
        await _tapKey(tester, 'media-bin-asset-lifecycle-toggle');
        await tester.pumpAndSettle();
      }
      await _tapKey(tester, 'lifecycle-append-video-asset');
      await tester.pumpAndSettle();
      expect(find.textContaining('El host debe proporcionar'), findsOneWidget);
    },
  );

  testWidgets(
    'T6: settings capability table, keymaps, locale panel sync and platform statuses',
    (tester) async {
      final drafts = _seededDrafts();
      final session = DesktopWorkbenchSession();
      addTearDown(drafts.dispose);
      addTearDown(session.dispose);
      await _pumpApp(
        tester,
        size: const Size(1440, 900),
        route: StudioDesktopRoute.workbench,
        drafts: drafts,
        session: session,
      );
      await _tapKey(tester, 'workbench-settings');
      await _chooseLocale(tester, 'settings-language-toggle', 'en');
      await _tapKey(tester, 'pro-capability-negotiation');
      expect(
        find.text('Cross-platform professional capability table'),
        findsWidgets,
      );
      expect(find.text('Unverified'), findsWidgets);
      expect(find.text('Unavailable'), findsWidgets);

      await _tapKey(tester, 'pro-keymap-settings');
      await tester.pump();
      await _tapKey(tester, 'settings-entry-localeA11y');
      await tester.pumpAndSettle();
      if (find.byKey(const Key('i055-locale-ar')).evaluate().isEmpty) {
        await _tapKey(tester, 'locale-accessibility-panel');
        await tester.pumpAndSettle();
      }
      await _tap(tester, find.byKey(const Key('i055-locale-ar')));
      await tester.pumpAndSettle();
      expect(WorkbenchLocaleStore.shared.locale, StudioUiLocale.ar);
      expect(find.text('الإعدادات والميزات'), findsOneWidget);
      expect(find.text('مخططات الاختصارات'), findsWidgets);

      await _tapKey(tester, 'settings-language-toggle');
      expect(
        find.byKey(const Key('workbench-language-picker')),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workbench-language-picker')), findsNothing);

      await _chooseLocale(tester, 'settings-language-toggle', 'es');
      await _tapKey(tester, 'pro-capability-negotiation');
      expect(find.text('Sin verificar'), findsWidgets);
      expect(find.text('No disponible'), findsWidgets);
      expect(
        find.byKey(const Key('capability-platform-row-macOSDesktop')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T7: Arabic RTL across desktop, iOS and Android viewports with LTR guards',
    (tester) async {
      const cases = <(Size, StudioPlatformUxKind)>[
        (Size(1440, 900), StudioPlatformUxKind.linuxDesktop),
        (Size(320, 740), StudioPlatformUxKind.mobileCompact),
        (Size(390, 844), StudioPlatformUxKind.mobileCompact),
        (Size(844, 390), StudioPlatformUxKind.mobileCompact),
      ];
      for (final (size, kind) in cases) {
        final drafts = _seededDrafts();
        final session = DesktopWorkbenchSession();
        addTearDown(drafts.dispose);
        addTearDown(session.dispose);
        session.putMedia(_sampleEntry(id: 'v1', name: 'A-Roll'));
        session.putMedia(
          _sampleEntry(id: 'a1', name: 'voice.wav', type: MediaBinType.audio),
        );
        await _pumpApp(
          tester,
          size: size,
          kind: kind,
          route: StudioDesktopRoute.workbench,
          drafts: drafts,
          session: session,
          probe: (uri) async => _sampleEntry(id: 'v1', name: 'A-Roll'),
        );
        WorkbenchLocaleStore.shared.selectLocale(StudioUiLocale.ar);
        await tester.pumpAndSettle();
        await _openMediaBin(tester);
        expect(tester.takeException(), isNull, reason: 'overflow at $size');
        expect(find.text('استيراد الوسائط'), findsWidgets);
        await _tapKey(tester, 'media-bin-import');
        expect(find.byKey(MediaBinPanel.pathFieldKey), findsOneWidget);
        expect(
          _directionOf(tester, find.byKey(MediaBinPanel.pathFieldKey)),
          TextDirection.ltr,
        );
        await _tap(tester, find.text('إلغاء'));
        await _tap(
          tester,
          find.descendant(
            of: find.byKey(MediaBinPanel.mediaEntryKey('a1')),
            matching: find.text('إدراج في المخطط الزمني'),
          ),
        );
        await tester.pumpAndSettle();
        expect(session.clips.any((c) => c.trackId == 'A1'), isTrue);
        final timeline = find.byType(ProTimelineEditor);
        if (timeline.evaluate().isNotEmpty) {
          expect(_directionOf(tester, timeline), TextDirection.ltr);
        }

        if (find.byKey(const Key('workbench-settings')).evaluate().isEmpty &&
            find
                .byKey(const Key('workbench-compact-preview-tab'))
                .evaluate()
                .isNotEmpty) {
          await tester.tap(
            find.byKey(const Key('workbench-compact-preview-tab')),
          );
          await tester.pumpAndSettle();
        }
        const settingsKey = 'workbench-settings';
        expect(find.byKey(Key(settingsKey)), findsOneWidget);
        await _tapKey(tester, settingsKey);
        expect(
          tester.takeException(),
          isNull,
          reason: 'settings overflow at $size',
        );
        final toggle = find.byKey(const Key('settings-language-toggle'));
        expect(toggle, findsOneWidget);
        final toggleSize = tester.getSize(toggle);
        expect(toggleSize.width, greaterThanOrEqualTo(48));
        expect(toggleSize.height, greaterThanOrEqualTo(48));
        if (size.width >= 600) {
          final nav = tester.getCenter(
            find.byKey(const Key('pro-capability-negotiation')),
          );
          final body = tester.getCenter(
            find.byKey(const Key('settings-panel-body')),
          );
          expect(nav.dx, greaterThan(body.dx), reason: 'nav on right at $size');
        }
        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('settings-capability-center'))),
          ),
          TextDirection.rtl,
        );
        await _tapKey(tester, 'settings-close');
      }
    },
  );

  testWidgets(
    'T8: dynamic EditingBay palette skins with Spanish, catalog parity and redlines',
    (tester) async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.putMedia(_sampleEntry(id: 'v1', name: 'A-Roll'));
      await tester.binding.setSurfaceSize(const Size(1440, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final store = WorkbenchLocaleStore.shared;
      store.selectLocale(StudioUiLocale.es);

      const skins = <(EditingBaySkinMode, EditingBayAccentPreset)>[
        (EditingBaySkinMode.darkPro, EditingBayAccentPreset.iceBlue),
        (EditingBaySkinMode.lightStudio, EditingBayAccentPreset.emerald),
        (EditingBaySkinMode.highContrastDark, EditingBayAccentPreset.amber),
        (EditingBaySkinMode.highContrastLight, EditingBayAccentPreset.coral),
      ];
      for (final (skin, accent) in skins) {
        final palette = EditingBayPalette.resolve(
          skinMode: skin,
          accentPreset: accent,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeDataFor(
              skinMode: skin,
              accentPreset: accent,
            ),
            home: Scaffold(
              body: WorkbenchLocaleHost(
                store: store,
                builder: (context) => Column(
                  children: [
                    MediaProxyToolbar(session: session, onOpen: () {}),
                    Expanded(
                      child: MediaBinPanel(
                        session: session,
                        onRequestAppendVideoAsset: () async => null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final toolbar = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(MediaProxyToolbar),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(toolbar.color, Color(palette.surface), reason: '$skin');
        expect(find.text('Importar medios'), findsWidgets);
        if (find
            .byKey(ProjectAssetLifecycleStrip.stripKey)
            .evaluate()
            .isEmpty) {
          await _tapKey(tester, 'media-bin-asset-lifecycle-toggle');
        }
        await tester.pumpAndSettle();
        final strip = tester.widget<Material>(
          find.byKey(ProjectAssetLifecycleStrip.stripKey),
        );
        expect(strip.color, Color(palette.surface), reason: 'strip $skin');
        expect(store.locale, StudioUiLocale.es);
      }

      for (final skin in EditingBaySkinMode.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeDataFor(skinMode: skin),
            home: Scaffold(
              body: SettingsCapabilityCenter(
                profile: StudioPlatformUxProfile.forKind(
                  StudioPlatformUxKind.linuxDesktop,
                ),
                controllers: ShellPanelControllers(),
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final palette = EditingBayPalette.resolve(
          skinMode: skin,
          accentPreset: EditingBayAccentPreset.iceBlue,
        );
        final material = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(SettingsCapabilityCenter),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(
          material.color,
          Color(palette.surface),
          reason: 'settings $skin',
        );
        expect(find.text('Ajustes y funciones'), findsOneWidget);
      }

      final en = WorkbenchCatalog.tables[StudioUiLocale.en]!;
      for (final locale in StudioUiLocale.values) {
        final table = WorkbenchCatalog.tables[locale]!;
        expect(table.keys.toSet(), en.keys.toSet(), reason: '$locale keys');
        for (final key in en.keys) {
          expect(table[key]!.trim(), isNotEmpty, reason: '$locale $key');
        }
      }
      for (final key in [
        'media.import',
        'media.search',
        'media.generateProxy',
        'mediaAssets.register',
        'entry.devicePairing',
        'capability.unverified',
      ]) {
        expect(en.containsKey(key), isTrue, reason: key);
      }
      expect(
        const WorkbenchCatalog().message(
          'media.import',
          locale: StudioUiLocale.ja,
        ),
        'メディアを読み込む',
      );
      expect(
        const WorkbenchCatalog().message(
          'capability.unverified',
          locale: StudioUiLocale.ar,
        ),
        'غير مُتحقق منه',
      );

      final root = _repoRoot();
      for (final rel in [
        'packages/studio_editor_ui/lib/media_bin_panel.dart',
        'packages/studio_editor_ui/lib/project_asset_lifecycle_controls.dart',
        'packages/studio_editor_ui/lib/settings_capability_center.dart',
      ]) {
        final source = File('${root.path}/$rel').readAsStringSync();
        expect(source, contains('EditingBayPalette.of(context)'), reason: rel);
        expect(
          source,
          isNot(contains('package:flutter/material.dart')),
          reason: rel,
        );
        expect(source, isNot(contains("import 'dart:io'")), reason: rel);
        expect(source, isNot(contains('dart:ffi')), reason: rel);
        expect(source, isNot(contains('dart:isolate')), reason: rel);
        expect(source, isNot(contains('dart:html')), reason: rel);
        expect(source, isNot(contains('DateTime.now')), reason: rel);
        expect(source, isNot(contains('Timer.')), reason: rel);
        expect(source, isNot(contains('Color(0x')), reason: rel);
        expect(source, isNot(contains('Color(EditingBayTokens.')), reason: rel);
      }
      final settings = File(
        '${root.path}/packages/studio_editor_ui/lib/settings_capability_center.dart',
      ).readAsStringSync();
      expect(settings, contains('settings-language-toggle'));
    },
  );
}
