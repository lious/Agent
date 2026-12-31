import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/offline_media_relink_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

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
    'name': 'm6-lifecycle-clip.mp4',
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

void main() {
  testWidgets(
    'T1: MediaBinPanel mounts ProjectAssetLifecycleStrip collapsed by default with backwards compatibility',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(body: MediaBinPanel(session: session)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(OfflineMediaRelinkPanel, skipOffstage: false),
        findsOneWidget,
      );
      expect(find.byType(StreamingArchivePanel), findsOneWidget);

      final toggle = find.byKey(const Key('media-bin-asset-lifecycle-toggle'));
      expect(toggle, findsOneWidget);
      expect(find.byKey(const Key('project-asset-lifecycle-strip')), findsNothing);

      final toggleSize = tester.getSize(toggle);
      expect(toggleSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(toggleSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('project-asset-lifecycle-strip')),
        findsOneWidget,
      );
      expect(find.byType(Dialog), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('project-asset-lifecycle-strip')), findsNothing);
    },
  );

  testWidgets(
    'T2: MediaBinPanel inline lifecycle strip executes AppendVideoAsset, AttachPreviewProxies, and DiscardPreviewProxies',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      final request = _buildValidAppendRequest();
      final appendedId = request.asset['id'] as String;

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: MediaBinPanel(
              session: session,
              onRequestAppendVideoAsset: () async => request,
              onRequestAttachPreviewProxies: (assetId, sourceHash) async =>
                  _buildValidProxyResources(assetId, sourceHash),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('media-bin-asset-lifecycle-toggle')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('lifecycle-append-video-asset')),
      );
      await tester.tap(find.byKey(const Key('lifecycle-append-video-asset')));
      await tester.pumpAndSettle();

      List<Map<String, dynamic>> videoAssets() {
        final raw =
            session.professional.nleDocument.toJson()['assets'] as List? ??
            const [];
        return [
          for (final item in raw)
            if (item is Map && item['kind'] == 'video')
              Map<String, dynamic>.from(item),
        ];
      }

      expect(videoAssets().any((a) => a['id'] == appendedId), isTrue);
      expect(find.byKey(const Key('lifecycle-inline-feedback')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('lifecycle-attach-proxies')),
      );
      await tester.tap(find.byKey(const Key('lifecycle-attach-proxies')));
      await tester.pumpAndSettle();

      final attached = videoAssets().firstWhere((a) => a['id'] == appendedId);
      expect((attached['proxyRefs'] as List).length, 1);

      await tester.ensureVisible(
        find.byKey(const Key('lifecycle-discard-proxies')),
      );
      await tester.tap(find.byKey(const Key('lifecycle-discard-proxies')));
      await tester.pumpAndSettle();

      final discarded = videoAssets().firstWhere((a) => a['id'] == appendedId);
      expect((discarded['proxyRefs'] as List), isEmpty);
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets(
    'T3: Null lifecycle callbacks degrade honestly inline without touching filesystem or mutating state',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      final beforeCount =
          (session.professional.nleDocument.toJson()['assets'] as List? ??
                  const [])
              .length;

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(body: MediaBinPanel(session: session)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('media-bin-asset-lifecycle-toggle')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('lifecycle-append-video-asset')),
      );
      await tester.tap(find.byKey(const Key('lifecycle-append-video-asset')));
      await tester.pumpAndSettle();

      final feedback = tester.widget<Text>(
        find.byKey(const Key('lifecycle-inline-feedback')),
      );
      expect(feedback.data, contains('不直接访问本地文件系统'));

      final afterCount =
          (session.professional.nleDocument.toJson()['assets'] as List? ??
                  const [])
              .length;
      expect(afterCount, beforeCount);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: Responsive 1280x800, 390x844, and 844x390 viewports expand cleanly with >=48dp toggle and zero overflow',
    (tester) async {
      const viewports = [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ];

      for (final size in viewports) {
        await tester.binding.setSurfaceSize(size);
        final session = DesktopWorkbenchSession();

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: MediaBinPanel(key: ValueKey('media-bin-$size'), session: session),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final toggle = find.byKey(const Key('media-bin-asset-lifecycle-toggle'));
        await tester.scrollUntilVisible(
          toggle,
          120,
          scrollable: find
              .descendant(
                of: find.descendant(
                  of: find.byType(MediaBinPanel),
                  matching: find.byType(CustomScrollView),
                ),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(toggle, findsOneWidget);
        final toggleSize = tester.getSize(toggle);
        expect(
          toggleSize.width,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: 'toggle width at $size',
        );
        expect(
          toggleSize.height,
          greaterThanOrEqualTo(EditingBayTokens.minTouch),
          reason: 'toggle height at $size',
        );

        await tester.ensureVisible(toggle);
        await tester.pumpAndSettle();
        await tester.tap(toggle);
        await tester.pumpAndSettle();

        final strip = find.byKey(const Key('project-asset-lifecycle-strip'));
        await tester.scrollUntilVisible(
          strip,
          120,
          scrollable: find
              .descendant(
                of: find.descendant(
                  of: find.byType(MediaBinPanel),
                  matching: find.byType(CustomScrollView),
                ),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        expect(
          strip,
          findsOneWidget,
          reason: 'expanded lifecycle strip at $size',
        );
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull, reason: 'zero overflow at $size');

        session.dispose();
      }
      await tester.binding.setSurfaceSize(null);
    },
  );

  test(
    'T5: Static Web-safe, EditingBayTokens, zero-modal, and zero-syncLock redline guard on media_bin_panel.dart',
    () {
      final source = File('lib/media_bin_panel.dart').readAsStringSync();
      const forbidden = [
        "import 'dart:io'",
        'import "dart:io"',
        "import 'dart:ffi'",
        'import "dart:ffi"',
        "import 'dart:isolate'",
        'import "dart:isolate"',
        "import 'dart:html'",
        'import "dart:html"',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'Color(0x',
        'DateTime.now',
        'Timer.',
        'syncLock',
      ];
      for (final token in forbidden) {
        expect(
          source.contains(token),
          isFalse,
          reason: 'Forbidden token found in lib/media_bin_panel.dart: $token',
        );
      }
      expect(source, contains('ProjectAssetLifecycleStrip'));
      expect(source, contains('EditingBayTokens'));
      expect(source, contains('onRequestAppendVideoAsset'));
      expect(source, contains('onRequestAttachPreviewProxies'));
    },
  );
}
