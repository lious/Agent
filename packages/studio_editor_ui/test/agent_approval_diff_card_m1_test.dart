import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

const _digestA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _sigA =
    '1111111111111111111111111111111111111111111111111111111111111111';

ProjectDocument _buildM1Fixture({BigInt? revision}) {
  final rev = (revision ?? BigInt.from(10)).toString();
  const blobHash =
      'sha256:41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28';
  final q0 = Q.of(0).toJson();
  final q1 = Q.of(1).toJson();
  final q4 = Q.of(4).toJson();
  final q8 = Q.of(8).toJson();
  final q12 = Q.of(12).toJson();
  final ns = Namespace('studio', 't1', 'w1');

  return ProjectDocument.fromJson({
    'schemaVersion': '2.0.0',
    'minReaderVersion': '2.0.0',
    'projectId': 'proj-m1-agent-diff',
    'namespace': ns.toJson(),
    'revision': rev,
    'title': 'M1 Agent 审批差异卡片测试工程',
    'rootSequenceId': 'sequence-main',
    'sequences': [
      {
        'id': 'sequence-main',
        'name': '主时间线',
        'version': '1',
        'canvas': {'width': 1080, 'height': 1920, 'pixelAspect': q1},
        'frameRate': {'n': 30, 'd': 1},
        'sampleRate': 48000,
        'workingColor': 'linear-rec709',
        'outputColor': 'rec709',
        'backgroundRGBA': [0, 0, 0, 1],
        'duration': q12,
        'tracks': [
          {
            'id': 'track-video-main',
            'sequenceId': 'sequence-main',
            'name': '主视频轨',
            'kind': 'video',
            'order': 0,
            'locked': false,
            'muted': false,
            'solo': false,
            'syncLock': false,
            'targeted': true,
            'busId': null,
            'items': [
              {
                'id': 'clip-v1',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '开场镜头',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q0, 'duration': q4},
                'sourceRange': {'start': q0, 'duration': q4},
                'timeMap': {'kind': 'linear', 'rate': q1},
                'enabled': true,
                'lockedFields': <Object?>[],
                'linkGroupId': null,
                'selectionGroupId': null,
                'effectIds': <Object?>[],
                'shotId': null,
                'candidateId': null,
                'provenanceId': null,
              },
              {
                'id': 'clip-v2',
                'version': '1',
                'trackId': 'track-video-main',
                'name': '中段镜头',
                'source': {
                  'kind': 'asset',
                  'id': 'asset-v1',
                  'version': '1',
                  'streamId': 'stream-v1',
                },
                'timelineRange': {'start': q4, 'duration': q8},
                'sourceRange': {'start': q4, 'duration': q8},
                'timeMap': {'kind': 'linear', 'rate': q1},
                'enabled': true,
                'lockedFields': <Object?>[],
                'linkGroupId': null,
                'selectionGroupId': null,
                'effectIds': <Object?>[],
                'shotId': null,
                'candidateId': null,
                'provenanceId': null,
              },
            ],
          },
        ],
        'markerIds': <Object?>[],
        'masterBusId': 'bus-master',
      },
    ],
    'audioBuses': [
      {
        'id': 'bus-master',
        'name': 'Master',
        'inputBusIds': <Object?>[],
        'gainDb': 0,
        'pan': 0,
        'effectIds': <Object?>[],
        'muted': false,
        'solo': false,
        'outputBusId': null,
      },
    ],
    'blobs': [
      {
        'bytes': '91961',
        'hash': blobHash,
        'mime': 'application/octet-stream',
        'packagePath':
            'originals/41a2b57a9fe813d8988e93c998aafa7deaf80f18e07a59dfd957a2fcb6664a28',
        'role': 'original',
      },
    ],
    'rightsRecords': [
      {
        'allowedUses': <Object?>[],
        'assetIds': ['asset-v1'],
        'consentId': null,
        'evidenceBlobHash': null,
        'expiresAt': null,
        'holder': 'owner',
        'id': 'rights-1',
        'kind': 'license',
        'providerTermsRef': null,
        'statement': 'Test fixture',
        'territories': <Object?>[],
        'verified': false,
      },
    ],
    'assets': [
      {
        'contentFingerprint': blobHash,
        'externalLocator': null,
        'id': 'asset-v1',
        'kind': 'video',
        'name': 'sample.mp4',
        'originalBlobHash': blobHash,
        'proxyRefs': <Object?>[],
        'rightsId': 'rights-1',
        'status': 'ready',
        'version': '1',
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
            'duration': q12,
            'height': 1920,
            'id': 'stream-v1',
            'nominalFrameRate': {'d': 1, 'n': 30},
            'pixelFormat': 'yuv420p',
            'profile': null,
            'rotationDeg': 0,
            'sampleRate': null,
            'startPTS': '0',
            'timeBase': {'d': 15360, 'n': '1'},
            'type': 'video',
            'variableFrameRate': false,
            'width': 1080,
          },
        ],
      },
    ],
    'effects': <Object?>[],
    'transitions': <Object?>[],
    'captions': <Object?>[],
    'markers': <Object?>[],
    'linkGroups': <Object?>[],
    'selectionGroups': <Object?>[],
    'imageDocuments': <Object?>[],
    'briefs': <Object?>[],
    'scripts': <Object?>[],
    'scenes': <Object?>[],
    'characters': <Object?>[],
    'shots': <Object?>[],
    'generationRecords': <Object?>[],
    'fontRefs': <Object?>[],
    'modelRefs': <Object?>[],
    'retainedSources': <Object?>[],
    'defaultFontRef': null,
    'requiredFeatures': <Object?>[],
    'extensions': <String, Object?>{},
  });
}

Future<({AgentHarness harness, MemoryTimelineEditPort port})>
_createM1Harness() async {
  final port = MemoryTimelineEditPort(
    _buildM1Fixture(),
    supportsCompound: true,
  );
  final router = TimelineCapabilityRouter(
    catalog: TimelineCapabilityCatalog.defaults(),
    port: port,
  );
  final packs = ModelPackRegistry(trustedSignatures: {'qwen3-1p7b-q4': _sigA});
  packs.registerCatalog(
    ModelPackManifest(
      packId: 'qwen3-1p7b-q4',
      operatorId: 'fake.echo',
      digestSha256: _digestA,
      signatureSha256: _sigA,
      contextTokens: 4096,
      outputTokens: 512,
    ),
  );
  packs.admit(
    packId: 'qwen3-1p7b-q4',
    providedSignature: _sigA,
    providedDigest: _digestA,
  );
  final runtime = FakeLlmRuntime();
  await runtime.load(requestedPackId: 'qwen3-1p7b-q4', registry: packs);
  final harness = AgentHarness(
    runtime: runtime,
    registry: ToolRegistry.officialDefaults(sideEffectCounts: {}),
    packRegistry: packs,
    timelineRouter: router,
  );
  return (harness: harness, port: port);
}

TimelineEditPlan _buildSplitAndDeletePlan(BigInt expectedRevision) {
  return TimelineEditPlan(
    planId: 'plan-m1-split-delete',
    expectedRevision: expectedRevision,
    mode: TimelinePlanMode.dryRun,
    label: '切分并删去中段前 2 秒',
    steps: [
      TimelinePlanStep(
        stepId: 's1',
        capabilityId: 'timeline.clip.split',
        args: {
          'clipId': 'clip-v2',
          'at': Q.of(6).toJson(),
          'rightClipId': 'clip-v2-right',
        },
      ),
      TimelinePlanStep(
        stepId: 's2',
        capabilityId: 'timeline.clip.delete',
        args: {
          'clipId': 'clip-v2',
        },
      ),
    ],
  );
}

Widget _wrapApp(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(body: child),
  );
}

void main() {
  group('Slice M1: Agent Approval Diff & Structured Error Inline Card', () {
    testWidgets(
      '1. preview -> approve -> apply -> 1-step undo E2E via AgentConversationPage',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final env = await _createM1Harness();
        final preApplyHash = documentContentHashWithoutClocks(env.port.current);
        final plan = _buildSplitAndDeletePlan(env.port.revision);
        await env.harness.previewTimelinePlan(plan);
        expect(env.harness.pendingTimelinePreviews.containsKey(plan.planId), isTrue);

        TimelinePlanResult? appliedCallbackResult;
        var openedWorkbench = false;

        await tester.pumpWidget(
          _wrapApp(
            AgentConversationPage(
              harness: env.harness,
              onBack: () {},
              onOpenWorkbench: () => openedWorkbench = true,
              onPlanApplied: (res) => appliedCallbackResult = res,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Dry-run diff card is rendered inline with summary, tracks, range, approval badge.
        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.byKey(const Key('agent-diff-summary')), findsOneWidget);
        expect(find.byKey(const Key('agent-diff-tracks')), findsOneWidget);
        expect(find.textContaining('track-video-main'), findsWidgets);
        expect(find.byKey(const Key('agent-diff-range')), findsOneWidget);
        expect(find.textContaining('需确认审批'), findsOneWidget);
        expect(find.byType(AlertDialog), findsNothing);

        // Before confirm, timeline revision has not changed.
        expect(env.port.revision, BigInt.from(10));

        // Confirm & Apply.
        await tester.tap(find.byKey(const Key('agent-diff-confirm')));
        await tester.pumpAndSettle();

        expect(appliedCallbackResult, isNotNull);
        expect(appliedCallbackResult!.ok, isTrue);
        expect(env.port.revision, BigInt.from(11));
        expect(env.harness.pendingTimelinePreviews, isEmpty);
        expect(find.textContaining('已应用'), findsWidgets);
        expect(find.byKey(const Key('agent-diff-undo')), findsOneWidget);

        // Workbench CTA is now enabled.
        await tester.tap(find.byKey(const Key('shell-agent-to-workbench')));
        await tester.pumpAndSettle();
        expect(openedWorkbench, isTrue);

        // 1-step Undo rolls back the atomic compound commit.
        await tester.tap(find.byKey(const Key('agent-diff-undo')));
        await tester.pumpAndSettle();
        expect(env.port.revision, BigInt.from(12));
        expect(
          documentContentHashWithoutClocks(env.port.current),
          preApplyHash,
        );
      },
    );

    testWidgets(
      '2. reject clears pending preview with zero timeline mutation',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final env = await _createM1Harness();
        final plan = _buildSplitAndDeletePlan(env.port.revision);
        await env.harness.previewTimelinePlan(plan);

        await tester.pumpWidget(
          _wrapApp(
            AgentConversationPage(
              harness: env.harness,
              onBack: () {},
              onOpenWorkbench: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        await tester.tap(find.byKey(const Key('agent-diff-reject')));
        await tester.pumpAndSettle();

        expect(env.port.revision, BigInt.from(10));
        expect(env.harness.pendingTimelinePreviews, isEmpty);
        expect(find.textContaining('已拒绝'), findsWidgets);
        final toWb = tester.widget<FilledButton>(
          find.byKey(const Key('shell-agent-to-workbench')),
        );
        expect(toWb.onPressed, isNull);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      '3. concurrent manual edit triggers inline REVISION_CONFLICT banner and supports re-preview',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final env = await _createM1Harness();
        final plan = _buildSplitAndDeletePlan(env.port.revision);
        await env.harness.previewTimelinePlan(plan);

        await tester.pumpWidget(
          _wrapApp(
            AgentConversationPage(
              harness: env.harness,
              planBuilder: (_, rev) => _buildSplitAndDeletePlan(rev),
              onBack: () {},
              onOpenWorkbench: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Simulate concurrent manual user edit advancing revision 10 -> 11.
        await env.port.commit(
          const RenameProject('用户手动重命名'),
          expectedRevision: BigInt.from(10),
        );
        expect(env.port.revision, BigInt.from(11));

        // Attempt to confirm stale plan.
        await tester.tap(find.byKey(const Key('agent-diff-confirm')));
        await tester.pumpAndSettle();

        // Inline structured error & REVISION_CONFLICT banner shown (zero dialogs).
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byKey(const Key('agent-structured-error')), findsOneWidget);
        expect(find.byKey(const Key('agent-error-code')), findsOneWidget);
        expect(find.textContaining(revisionConflict), findsWidgets);
        expect(
          find.byKey(const Key('agent-revision-conflict-banner')),
          findsOneWidget,
        );
        expect(find.textContaining('r11'), findsWidgets);
        expect(env.port.current.title, '用户手动重命名');

        // Inline Re-preview refreshes against r11 and clears error.
        expect(find.byKey(const Key('agent-diff-replan')), findsOneWidget);
        await tester.tap(find.byKey(const Key('agent-diff-replan')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-structured-error')), findsNothing);
        expect(find.textContaining('r11'), findsWidgets);
        expect(find.byKey(const Key('agent-diff-confirm')), findsOneWidget);
      },
    );

    testWidgets(
      '4. structured dryRun error (CAPABILITY_UNKNOWN) renders code/path/hint and disables confirm',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final env = await _createM1Harness();
        final badPlan = TimelineEditPlan(
          planId: 'plan-m1-bad',
          expectedRevision: env.port.revision,
          mode: TimelinePlanMode.dryRun,
          label: '未知能力测试',
          steps: const [
            TimelinePlanStep(
              stepId: 's1',
              capabilityId: 'timeline.clip.nonexistent',
              args: {},
            ),
          ],
        );

        await tester.pumpWidget(
          _wrapApp(
            AgentConversationPage(
              harness: env.harness,
              initialPlan: badPlan,
              onBack: () {},
              onOpenWorkbench: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-structured-error')), findsOneWidget);
        expect(find.textContaining(capabilityUnknown), findsWidgets);
        expect(find.textContaining('steps/s1/capabilityId'), findsOneWidget);
        final confirmBtn = tester.widget<FilledButton>(
          find.byKey(const Key('agent-diff-confirm')),
        );
        expect(confirmBtn.onPressed, isNull);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      '5. responsive zero overflow & >=48dp touch targets on 1280x800, 390x844, 844x390',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        try {

        final sizes = <(Size, bool)>[
          (const Size(1280, 800), false),
          (const Size(390, 844), true),
          (const Size(844, 390), true),
        ];

        for (final (size, compact) in sizes) {
          errors.clear();
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final env = await _createM1Harness();
          final plan = _buildSplitAndDeletePlan(env.port.revision);
          await env.harness.previewTimelinePlan(plan);

          await tester.pumpWidget(
            _wrapApp(
              AgentConversationPage(
                harness: env.harness,
                compact: compact,
                onBack: () {},
                onOpenWorkbench: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            errors,
            isEmpty,
            reason: 'Expected zero overflow/layout errors at $size',
          );
          expect(find.byType(AlertDialog), findsNothing);

          for (final key in const [
            Key('agent-diff-confirm'),
            Key('agent-diff-reject'),
            Key('shell-agent-to-workbench'),
          ]) {
            final finder = find.byKey(key, skipOffstage: false);
            await tester.ensureVisible(finder);
            await tester.pumpAndSettle();
            final box = tester.getSize(finder);
            expect(
              box.height,
              greaterThanOrEqualTo(EditingBayTokens.minTouch),
              reason: '$key height must be >= 48dp at $size',
            );
          }
        }
        } finally {
          FlutterError.onError = prevOnError;
          tester.view.resetPhysicalSize();
        }
      },
    );

    test('6. static UI redline & Web-safe guard on M1 files', () {
      final strictNewFile = RegExp(
        r'dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/material\.dart|package:studio_sdk/studio_sdk\.dart|Color\(0x|showDialog|AlertDialog|SimpleDialog|showModalBottomSheet|DateTime\.now|Timer\.',
      );
      final webSafeAndUiRedlines = RegExp(
        r'dart:io|dart:ffi|dart:isolate|dart:html|package:flutter/material\.dart|package:studio_sdk/studio_sdk\.dart|Color\(0x|showDialog|AlertDialog|SimpleDialog|showModalBottomSheet',
      );
      String stripComments(String rel) => File(rel)
          .readAsLinesSync()
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      final newCardMatch = strictNewFile.firstMatch(
        stripComments('lib/agent_approval_diff_card.dart'),
      );
      expect(
        newCardMatch,
        isNull,
        reason: 'Forbidden token "${newCardMatch?.group(0)}" in agent_approval_diff_card.dart',
      );
      final surfaceMatch = webSafeAndUiRedlines.firstMatch(
        stripComments('lib/art_reachability_surfaces.dart'),
      );
      expect(
        surfaceMatch,
        isNull,
        reason: 'Forbidden token "${surfaceMatch?.group(0)}" in art_reachability_surfaces.dart',
      );
      // Verify formatRationalTimecode deterministic formatting.
      expect(formatRationalTimecode(Q.of(0)), '00:00.00');
      expect(formatRationalTimecode(Q.of(5, 2)), '00:02.50');
      expect(formatRationalTimecode(Q.of(65)), '01:05.00');
    });

    testWidgets(
      '7. product entry StudioDesktopRoute.agent wires live workbench harness: intent -> diff card -> approve -> 1-step undo',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final drafts = CreationDraftsController();
        addTearDown(drafts.dispose);
        DesktopWorkbenchSession? boundSession;

        await tester.pumpWidget(
          StudioDesktopShellApp(
            drafts: drafts,
            onWorkbenchSessionBound: (s) => boundSession = s,
          ),
        );
        await tester.pumpAndSettle();
        expect(boundSession, isNotNull);

        final initialDoc = boundSession!.professional.nleDocument;
        final initialHash = documentContentHashWithoutClocks(initialDoc);
        final initialRev = initialDoc.revision;

        // Navigate from Creation Hub into product Agent route.
        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('shell-agent-surface')), findsOneWidget);

        // Enter natural-language intent -> dryRun diff card appears inline.
        await tester.enterText(find.byKey(const Key('agent-input')), '加一条字幕：开场欢迎');
        await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.byKey(const Key('agent-proposal-card')), findsNothing);
        expect(find.byKey(const Key('agent-structured-error')), findsNothing);
        expect(boundSession!.professional.nleDocument.revision, initialRev);

        // Approve & Apply writes to live workbench nleDocument.
        await tester.tap(find.byKey(const Key('agent-diff-confirm')));
        await tester.pumpAndSettle();

        expect(boundSession!.canUndo, isTrue);
        expect(find.byKey(const Key('agent-diff-undo')), findsOneWidget);
        expect(
          (boundSession!.professional.nleDocument.toJson()['captions'] as List)
              .any((c) => (c as Map)['text'].toString().contains('开场欢迎')),
          isTrue,
        );
        expect(find.byKey(const Key('agent-diff-undo')), findsOneWidget);

        // 1-step Undo rolls back the live workbench document cleanly.
        await tester.tap(find.byKey(const Key('agent-diff-undo')));
        await tester.pumpAndSettle();
        expect(
          documentContentHashWithoutClocks(
            boundSession!.professional.nleDocument,
          ),
          initialHash,
        );
      },
    );

    testWidgets(
      '8. product entry unrecognized intent routes to structured CAPABILITY_UNKNOWN error (no silent plain-text fallback)',
      (tester) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final drafts = CreationDraftsController();
        addTearDown(drafts.dispose);

        await tester.pumpWidget(StudioDesktopShellApp(drafts: drafts));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('creation-hub-agent')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('agent-input')),
          '帮我生成一段3D电影大片',
        );
        await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-diff-card')), findsOneWidget);
        expect(find.byKey(const Key('agent-proposal-card')), findsNothing);
        expect(find.byKey(const Key('agent-structured-error')), findsOneWidget);
        expect(find.textContaining(capabilityUnknown), findsWidgets);
        final confirmBtn = tester.widget<FilledButton>(
          find.byKey(const Key('agent-diff-confirm')),
        );
        expect(confirmBtn.onPressed, isNull);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      '9. legacy AgentConversationPage caller without harness stays backwards-compatible',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        var opened = false;
        await tester.pumpWidget(
          _wrapApp(
            AgentConversationPage(
              onBack: () {},
              onOpenWorkbench: () => opened = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(find.byKey(const Key('agent-input')), '手工文本提案');
        await tester.tap(find.byKey(const Key('shell-agent-stage-demo')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('agent-proposal-card')), findsOneWidget);
        expect(find.byKey(const Key('agent-diff-card')), findsNothing);

        await tester.tap(find.byKey(const Key('shell-agent-confirm')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('shell-agent-to-workbench')));
        await tester.pumpAndSettle();
        expect(opened, isTrue);
      },
    );
  });
}
