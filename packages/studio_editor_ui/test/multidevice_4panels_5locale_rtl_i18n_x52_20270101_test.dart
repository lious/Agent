import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/compute_schedule_status_card.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/timeline_touch_gesture_coordinator.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/touch_trim_preview_overlay.dart';
import 'package:studio_editor_ui/web_responsive_status_banner.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

final RegExp _cjkPattern = RegExp(r'[\u4e00-\u9fff]');

ProjectDocument _makeTouchTrimDoc() {
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final raw = ProjectDocument.empty(
    namespace: Namespace('test', 'local', 'x52'),
    projectId: 'proj-x52',
    title: 'Slice X52 TouchTrim Fixture',
  ).toJson();

  raw['blobs'] = [
    {
      'bytes': '91961',
      'hash': blobHash,
      'mime': 'application/octet-stream',
      'packagePath':
          'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
      'role': 'original',
    },
  ];
  raw['rightsRecords'] = [
    {
      'allowedUses': <Object?>[],
      'assetIds': ['asset-v'],
      'consentId': null,
      'evidenceBlobHash': null,
      'expiresAt': null,
      'holder': 'unknown',
      'id': 'rights-1',
      'kind': 'license',
      'providerTermsRef': null,
      'statement': 'X52 test fixture',
      'territories': <Object?>[],
      'verified': false,
    },
  ];
  raw['assets'] = [
    {
      'contentFingerprint': blobHash,
      'externalLocator': null,
      'id': 'asset-v',
      'kind': 'video',
      'name': 'input.mp4',
      'originalBlobHash': blobHash,
      'proxyRefs': <Object?>[],
      'rightsId': 'rights-1',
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
          'duration': Q.of(10).toJson(),
          'height': 180,
          'id': 'asset-v:stream-0',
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
        {
          'channelLayout': 'stereo',
          'channels': 2,
          'codec': 'aac',
          'color': null,
          'duration': Q.of(10).toJson(),
          'height': null,
          'id': 'asset-v:stream-1',
          'nominalFrameRate': null,
          'pixelFormat': null,
          'profile': 'LC',
          'rotationDeg': 0,
          'sampleRate': 48000,
          'startPTS': '0',
          'timeBase': {'d': 48000, 'n': '1'},
          'type': 'audio',
          'variableFrameRate': false,
          'width': null,
        },
      ],
      'version': '1',
    },
  ];
  Map<String, Object?> makeClip({
    required String id,
    required String trackId,
    required String streamId,
    required Q start,
    required Q duration,
    required Q sourceStart,
    String? linkGroupId,
  }) => {
    'candidateId': null,
    'effectIds': <String>[],
    'enabled': true,
    'id': id,
    'linkGroupId': linkGroupId,
    'lockedFields': <Object?>[],
    'name': id,
    'provenanceId': null,
    'selectionGroupId': null,
    'shotId': null,
    'source': {
      'id': 'asset-v',
      'kind': 'asset',
      'streamId': streamId,
      'version': '1',
    },
    'sourceRange': {
      'duration': duration.toJson(),
      'start': sourceStart.toJson(),
    },
    'timeMap': {'kind': 'linear', 'rate': Q.of(1).toJson()},
    'timelineRange': {
      'duration': duration.toJson(),
      'start': start.toJson(),
    },
    'trackId': trackId,
    'version': '1',
  };

  final seq = (raw['sequences'] as List).first as Map<String, Object?>;
  final seqId = seq['id'] as String;
  seq['version'] = '1';
  seq['duration'] = Q.of(4).toJson();
  seq['frameRate'] = {'d': 1, 'n': 30};
  seq['canvas'] = {
    'height': 180,
    'pixelAspect': Q.of(1).toJson(),
    'width': 320,
  };
  seq['tracks'] = [
    {
      'busId': null,
      'id': 'V1',
      'items': [
        makeClip(
          id: 'clip-a',
          trackId: 'V1',
          streamId: 'asset-v:stream-0',
          start: Q.of(0),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
        makeClip(
          id: 'clip-b',
          trackId: 'V1',
          streamId: 'asset-v:stream-0',
          start: Q.of(2),
          duration: Q.of(2),
          sourceStart: Q.of(2),
        ),
      ],
      'kind': 'video',
      'locked': false,
      'muted': false,
      'name': 'V1',
      'order': 0,
      'sequenceId': seqId,
      'solo': false,
      'syncLock': false,
      'targeted': true,
    },
  ];
  raw['effects'] = <Object?>[];
  raw['linkGroups'] = <Object?>[];
  return ProjectDocument.fromJson(raw);
}

ComputeSessionScheduleSnapshot _sampleComputeSnapshot() {
  return ComputeSessionScheduleSnapshot.fromJobs(
    sessionId: 'sess-x52-01',
    localRole: ComputeSessionRole.coordinator,
    connectedPeerCount: 2,
    availableRemoteWorkerCount: 1,
    jobs: const <ComputeScheduledJobView>[
      ComputeScheduledJobView(
        jobId: 'job-1',
        state: ComputeJobState.running,
      ),
      ComputeScheduledJobView(
        jobId: 'job-2',
        state: ComputeJobState.queued,
      ),
      ComputeScheduledJobView(
        jobId: 'job-3',
        state: ComputeJobState.completed,
      ),
    ],
  );
}

EditorCollabEditController _sampleCollabController() {
  final doc = ProjectDocument.empty(
    namespace: Namespace('studio', 'local', 'x52'),
    projectId: 'x52-collab-proj',
    title: 'X52 Collab',
  );
  final port = MemoryProjectCommandPort(doc);
  return EditorCollabEditController(
    port: ProjectCommandCollabPort(port),
    deviceId: 'dev-x52-01',
    deviceLabel: 'Linux Bay',
  );
}

TouchTrimPreviewController _sampleTouchTrimController() {
  final doc = _makeTouchTrimDoc();
  final controller = TouchTrimPreviewController(
    gestureCoordinator: TimelineTouchGestureCoordinator(),
  );
  controller.beginTrimPreview(
    document: doc,
    mode: TouchTrimMode.slip,
    clipId: 'clip-b',
  );
  controller.updateTrimDelta(Q.of(1, 2));
  return controller;
}

Widget _buildAll4Panels({
  required EditorCollabEditController collabController,
  required TouchTrimPreviewController touchTrimController,
  double bannerWidth = 1280,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WebResponsiveStatusBanner(
        profile: StudioPlatformUxProfile.forKind(StudioPlatformUxKind.webDesktop),
        viewportWidth: bannerWidth,
      ),
      const SizedBox(height: 8),
      ComputeScheduleStatusCard(
        snapshot: _sampleComputeSnapshot(),
        onManualRefresh: () {},
      ),
      const SizedBox(height: 8),
      CollabEditPanel(
        controller: collabController,
        persisted: false,
        usingMemoryPort: true,
      ),
      const SizedBox(height: 8),
      TouchTrimPreviewOverlay(
        controller: touchTrimController,
      ),
    ],
  );
}

List<String> _collectRenderedTexts(WidgetTester tester) {
  final texts = <String>[];
  for (final widget in tester.widgetList<Text>(find.byType(Text))) {
    final data = widget.data;
    if (data != null && data.isNotEmpty) {
      texts.add(data);
    }
  }
  return texts;
}

void main() {
  group('Slice X52: 4 Multi-Device/Platform Panels 5-Locale & Arabic RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final collab = _sampleCollabController();
        addTearDown(collab.dispose);
        final trim = _sampleTouchTrimController();
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: _buildAll4Panels(
                  collabController: collab,
                  touchTrimController: trim,
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(ComputeScheduleStatusCard.cardKey), findsOneWidget);
        expect(
          find.byKey(const Key('web-responsive-status-banner')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('collab-edit-panel')), findsOneWidget);
        expect(
          find.byKey(const Key('touch-trim-preview-overlay')),
          findsOneWidget,
        );

        expect(find.text('XD10 跨设备算力调度（只读）'), findsOneWidget);
        expect(find.text('展开说明'), findsOneWidget);
        expect(find.text('只读待租约'), findsOneWidget);
        expect(find.text('应用修剪'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 4 panels explicitly with zero CJK in en/es/ar',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);
        final collab = _sampleCollabController();
        addTearDown(collab.dispose);
        final trim = _sampleTouchTrimController();

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: AnimatedBuilder(
              animation: localeStore,
              builder: (context, _) {
                return MaterialApp(
                  theme: EditingBayTokens.themeData(),
                  home: Directionality(
                    textDirection: localeStore.chromeDirection,
                    child: Scaffold(
                      body: SingleChildScrollView(
                        child: _buildAll4Panels(
                          collabController: collab,
                          touchTrimController: trim,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('web-responsive-banner-toggle')));
        await tester.pump();
        await tester.tap(find.text('Cross-device edit proposals'));
        await tester.pumpAndSettle();
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async => null,
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });
        await tester.ensureVisible(find.byKey(const Key('collab-copy-summary')));
        await tester.tap(find.byKey(const Key('collab-copy-summary')));
        await tester.pumpAndSettle();
        expect(find.text('已复制协作摘要'), findsOneWidget);

        expect(find.text('XD10 跨设备算力调度（只读）'), findsOneWidget);

        for (final locale in <StudioUiLocale>[
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pump();

          final rendered = _collectRenderedTexts(tester);
          expect(
            rendered.contains('XD10 跨设备算力调度（只读）'),
            isFalse,
            reason: 'ComputeScheduleStatusCard title must localize for $locale',
          );
          expect(
            rendered.contains('收起说明'),
            isFalse,
            reason: 'WebResponsiveStatusBanner toggle must localize for $locale',
          );
          expect(
            rendered.contains('复制协作摘要'),
            isFalse,
            reason: 'CollabEditPanel copy button must localize for $locale',
          );
          expect(
            rendered.contains('应用修剪'),
            isFalse,
            reason: 'TouchTrimPreviewOverlay apply button must localize for $locale',
          );

          if (locale == StudioUiLocale.en) {
            expect(find.text('Collab summary copied'), findsOneWidget);
          }

          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final cjkLeaks = rendered
                .where((t) => _cjkPattern.hasMatch(t))
                .toList();
            expect(
              cjkLeaks,
              isEmpty,
              reason: 'Zero CJK leakage allowed in $locale, found: $cjkLeaks',
            );
          }
        }
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 4 permanent technical LTR guards isolate pure tokens',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);
        final collab = _sampleCollabController();
        addTearDown(collab.dispose);
        final trim = _sampleTouchTrimController();

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: _buildAll4Panels(
                      collabController: collab,
                      touchTrimController: trim,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          Directionality.of(
            tester.element(find.byKey(ComputeScheduleStatusCard.cardKey)),
          ),
          TextDirection.rtl,
        );

        final expectedGuards = <Key, String>{
          const Key('x52_compute_schedule_technical_ltr'): 'sess-x52-01',
          const Key('x52_collab_edit_technical_ltr'): 'dev-x52-01 · rev:0',
          const Key('x52_web_banner_technical_ltr'): '>=1280',
          const Key('x52_touch_trim_technical_ltr'): '+0.50s',
        };

        for (final entry in expectedGuards.entries) {
          final guardFinder = find.byKey(entry.key);
          expect(
            guardFinder,
            findsOneWidget,
            reason: 'Missing permanent LTR guard ${entry.key}',
          );
          final dir = tester.widget<Directionality>(guardFinder);
          expect(dir.textDirection, TextDirection.ltr);
          final textFinder = find.descendant(
            of: guardFinder,
            matching: find.byType(Text),
          );
          expect(textFinder, findsOneWidget);
          final text = tester.widget<Text>(textFinder).data;
          expect(
            text,
            entry.value,
            reason: 'LTR guard ${entry.key} must contain pure technical token only',
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        final skins = <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];

        for (final skin in skins) {

          for (final vp in viewports) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final collab = _sampleCollabController();
            addTearDown(collab.dispose);
            final trim = _sampleTouchTrimController();
            await tester.pumpWidget(
              WorkbenchLocaleScope(
                store: localeStore,
                child: MaterialApp(
                  theme: EditingBayTokens.themeDataFor(
                    skinMode: skin,
                    accentPreset: EditingBayAccentPreset.iceBlue,
                  ),
                  home: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Scaffold(
                      body: SingleChildScrollView(
                        child: _buildAll4Panels(
                          collabController: collab,
                          touchTrimController: trim,
                          bannerWidth: vp.width,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();

            expect(tester.takeException(), isNull);
            expect(find.byType(Dialog), findsNothing);
          }
        }
      },
    );

    testWidgets(
      'T5: English mode preserves directRtcAvailable=false, Linux-only & six-platform honesty boundaries without CJK',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);
        final collab = _sampleCollabController();
        addTearDown(collab.dispose);
        final trim = _sampleTouchTrimController();

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: _buildAll4Panels(
                    collabController: collab,
                    touchTrimController: trim,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.byKey(const Key('web-responsive-banner-toggle')));
        await tester.pump();

        final allText = _collectRenderedTexts(tester).join('\n');
        expect(allText, contains('directRtcAvailable: false'));
        expect(allText.toLowerCase(), contains('linux'));
        expect(allText.toLowerCase(), contains('indexeddb'));
        expect(_cjkPattern.hasMatch(allText), isFalse);
      },
    );

    test(
      'T6: static Web-safe, commercial redline & zero non-comment CJK guard across all 4 X52 panels',
      () {
        final targetPanels = <String>[
          'lib/compute_schedule_status_card.dart',
          'lib/collab_edit_panel.dart',
          'lib/web_responsive_status_banner.dart',
          'lib/touch_trim_preview_overlay.dart',
        ];
        final forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'runtimeType.toString',
          '剪映式',
        ];

        for (final rel in targetPanels) {
          final file = File(rel);
          expect(file.existsSync(), isTrue, reason: 'Missing $rel');
          final source = file.readAsStringSync();
          final codeLines = <String>[];
          final cjkLines = <String>[];
          final lines = source.split('\n');
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trim();
            if (trimmed.startsWith('//') ||
                trimmed.startsWith('/*') ||
                trimmed.startsWith('*')) {
              continue;
            }
            final codeOnly = trimmed.split('//').first;
            codeLines.add(codeOnly);
            if (_cjkPattern.hasMatch(codeOnly)) {
              cjkLines.add('L${i + 1}: $codeOnly');
            }
          }
          final codeJoined = codeLines.join('\n');
          for (final token in forbidden) {
            expect(
              codeJoined.contains(token),
              isFalse,
              reason: '$rel must not contain forbidden token "$token"',
            );
          }
          expect(
            cjkLines,
            isEmpty,
            reason: '$rel still has hardcoded CJK lines:\n${cjkLines.join('\n')}',
          );
        }

        final i18nFile = File('lib/multidevice_4panels_i18n.dart');
        expect(i18nFile.existsSync(), isTrue);
        final i18nSource = i18nFile.readAsStringSync();
        for (final token in forbidden) {
          expect(
            i18nSource.contains(token),
            isFalse,
            reason: 'lib/multidevice_4panels_i18n.dart must not contain "$token"',
          );
        }
      },
    );
  });
}
