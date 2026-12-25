import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/project_asset_lifecycle_controls.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

final _shaVideoA = 'sha256:${'a' * 64}';
final _shaVideoB = 'sha256:${'b' * 64}';
final _shaProxy = 'sha256:${'c' * 64}';
final _shaPts = 'sha256:${'d' * 64}';

DesktopWorkbenchSession _emptySession() {
  final session = DesktopWorkbenchSession();
  for (final clip in List<WorkbenchClip>.of(session.clips)) {
    session.selectClip(clip.id);
    session.deleteSelected();
  }
  return session;
}

AppendVideoAssetRequest _buildAppendRequest({
  required String assetId,
  required String rightsId,
  required String clipId,
  required String sha,
  required String name,
}) {
  final asset = <String, dynamic>{
    'contentFingerprint': sha,
    'externalLocator': null,
    'id': assetId,
    'kind': 'video',
    'name': name,
    'originalBlobHash': sha,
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
    'hash': sha,
    'mime': 'application/octet-stream',
    'packagePath': 'originals/${sha.substring(7)}',
    'role': 'original',
  };

  return AppendVideoAssetRequest(
    asset: asset,
    blob: blob,
    rights: rights,
    clipId: clipId,
  );
}

List<Map<String, dynamic>> _buildProxyResources(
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

Widget _wrapStrip({
  required DesktopWorkbenchSession session,
  AppendVideoAssetCallback? onAppend,
  AttachPreviewProxiesCallback? onAttach,
  double width = 640,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(
          width: width,
          child: ProjectAssetLifecycleStrip(
            session: session,
            onRequestAppendVideoAsset: onAppend,
            onRequestAttachPreviewProxies: onAttach,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: dark EditingBayTokens surface Material, live status badge & empty hint',
    (tester) async {
      final session = _emptySession();
      addTearDown(session.dispose);

      const assetAId = '01a21091-0dd7-7ab3-881f-1f870ad6f111';
      await tester.pumpWidget(
        _wrapStrip(
          session: session,
          onAppend: () async => _buildAppendRequest(
            assetId: assetAId,
            rightsId: '01a21091-0dd7-76d9-a000-6df9aee8c111',
            clipId: '01a21091-0dd7-7ab3-881f-1f870ad6c111',
            sha: _shaVideoA,
            name: 'm26-a.mp4',
          ),
          onAttach: (id, hash) async => _buildProxyResources(id, hash),
        ),
      );
      await tester.pumpAndSettle();

      final stripMaterial = tester.widget<Material>(
        find.byKey(const Key('project-asset-lifecycle-strip')),
      );
      expect(stripMaterial.color, const Color(EditingBayTokens.surface));
      expect(stripMaterial.clipBehavior, Clip.antiAlias);

      expect(find.byKey(const Key('lifecycle-empty-hint')), findsOneWidget);
      final emptyBadge = find.byKey(const Key('lifecycle-status-badge'));
      expect(emptyBadge, findsOneWidget);
      expect(
        find.descendant(of: emptyBadge, matching: find.textContaining('视频素材 0')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('lifecycle-append-video-asset')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lifecycle-empty-hint')), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('lifecycle-status-badge')),
          matching: find.textContaining('视频素材 1 · 代理 0'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('lifecycle-attach-proxies')));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byKey(const Key('lifecycle-status-badge')),
          matching: find.textContaining('视频素材 1 · 代理 1'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T2: zero RenderFlex overflow at 240dp narrow bay and 1280x800 / 390x844 / 844x390',
    (tester) async {
      final session = _emptySession();
      addTearDown(session.dispose);

      final req = _buildAppendRequest(
        assetId: '01a21091-0dd7-7ab3-881f-1f870ad6f222',
        rightsId: '01a21091-0dd7-76d9-a000-6df9aee8c222',
        clipId: '01a21091-0dd7-7ab3-881f-1f870ad6c222',
        sha: _shaVideoA,
        name: 'm26-responsive.mp4',
      );
      final outcome = session.professional.appendVideoAsset(
        asset: req.asset,
        blob: req.blob,
        rights: req.rights,
        clipId: req.clipId,
      );
      expect(outcome.ok, isTrue);

      final sizes = <(Size, double)>[
        (const Size(1280, 800), 240),
        (const Size(1280, 800), 1200),
        (const Size(390, 844), 390),
        (const Size(844, 390), 844),
      ];
      for (final (viewport, panelWidth) in sizes) {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(_wrapStrip(session: session, width: panelWidth));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'T3: all interactive controls & asset chips meet >=48x48dp touch targets & Semantics',
    (tester) async {
      final session = _emptySession();
      addTearDown(session.dispose);

      const assetId = '01a21091-0dd7-7ab3-881f-1f870ad6f333';
      final req = _buildAppendRequest(
        assetId: assetId,
        rightsId: '01a21091-0dd7-76d9-a000-6df9aee8c333',
        clipId: '01a21091-0dd7-7ab3-881f-1f870ad6c333',
        sha: _shaVideoA,
        name: 'm26-touch.mp4',
      );
      final outcome = session.professional.appendVideoAsset(
        asset: req.asset,
        blob: req.blob,
        rights: req.rights,
        clipId: req.clipId,
      );
      expect(outcome.ok, isTrue);

      await tester.pumpWidget(_wrapStrip(session: session, width: 640));
      await tester.pumpAndSettle();

      final keys = <Key>[
        const Key('lifecycle-append-video-asset'),
        const Key('lifecycle-attach-proxies'),
        const Key('lifecycle-discard-proxies'),
        const Key('lifecycle-asset-chip-$assetId'),
      ];
      for (final key in keys) {
        final size = tester.getSize(find.byKey(key));
        expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key width');
        expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key height');
      }

      final semantics = tester.widget<Semantics>(
        find.ancestor(
          of: find.byKey(const Key('lifecycle-asset-chip-$assetId')),
          matching: find.byType(Semantics),
        ).first,
      );
      expect(semantics.properties.button, isTrue);
      expect(semantics.properties.selected, isTrue);
    },
  );

  testWidgets(
    'T4: null callback inline feedback, asset chip switch & proxy discard zero regression',
    (tester) async {
      final session = _emptySession();
      addTearDown(session.dispose);

      await tester.pumpWidget(_wrapStrip(session: session, width: 640));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('lifecycle-append-video-asset')));
      await tester.pumpAndSettle();
      final fbWidget = tester.widget<Text>(
        find.byKey(const Key('lifecycle-inline-feedback')),
      );
      expect(fbWidget.data, contains('宿主注入'));

      const assetA = '01a21091-0dd7-7ab3-881f-1f870ad6f444';
      const assetB = '01a21091-0dd7-7ab3-881f-1f870ad6f555';
      final reqA = _buildAppendRequest(
        assetId: assetA,
        rightsId: '01a21091-0dd7-76d9-a000-6df9aee8c444',
        clipId: '01a21091-0dd7-7ab3-881f-1f870ad6c444',
        sha: _shaVideoA,
        name: 'm26-switch-a.mp4',
      );
      final reqB = _buildAppendRequest(
        assetId: assetB,
        rightsId: '01a21091-0dd7-76d9-a000-6df9aee8c555',
        clipId: '01a21091-0dd7-7ab3-881f-1f870ad6c555',
        sha: _shaVideoB,
        name: 'm26-switch-b.mp4',
      );
      expect(
        session.professional.appendVideoAsset(
          asset: reqA.asset,
          blob: reqA.blob,
          rights: reqA.rights,
          clipId: reqA.clipId,
        ).ok,
        isTrue,
      );
      expect(
        session.professional.appendVideoAsset(
          asset: reqB.asset,
          blob: reqB.blob,
          rights: reqB.rights,
          clipId: reqB.clipId,
        ).ok,
        isTrue,
      );
      expect(
        session.professional.attachPreviewProxies(
          _buildProxyResources(assetB, _shaVideoB),
        ).ok,
        isTrue,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('lifecycle-asset-chip-$assetB')));
      await tester.pumpAndSettle();
      expect(find.text('解绑预览代理 (1)'), findsOneWidget);

      await tester.tap(find.byKey(const Key('lifecycle-discard-proxies')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('lifecycle-status-badge')),
          matching: find.textContaining('视频素材 2 · 代理 0'),
        ),
        findsOneWidget,
      );
    },
  );

  test(
    'T5: static Web-safe & UI redline guard on lib/project_asset_lifecycle_controls.dart',
    () {
      final src = File('lib/project_asset_lifecycle_controls.dart').readAsStringSync();
      for (final forbidden in const [
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(src.contains(forbidden), isFalse, reason: 'forbidden: $forbidden');
      }
      expect(src.contains('EditingBayTokens.surface'), isTrue);
      expect(src.contains('EditingBayTokens.minTouch'), isTrue);
      expect(src.contains('Clip.antiAlias'), isTrue);
    },
  );
}
