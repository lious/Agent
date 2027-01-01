import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/agent_multistep_composer.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final RegExp _cjkPattern = RegExp(r'[\u4e00-\u9fff]');

List<String> _collectRenderedTexts(WidgetTester tester) {
  final texts = <String>[];
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final data = w.data;
    if (data != null && data.trim().isNotEmpty) {
      texts.add(data);
    }
  }
  return texts;
}

final _sampleDraft = CreationDraft(
  id: 'draft-custom-01',
  title: 'CustomDraft_Beta',
  kind: CreationDraftKind.video,
  updatedAt: DateTime.utc(2027, 1, 1),
);

Future<
  ({
    List<AgentMultistepStep> steps,
    AgentMultistepPreview deletePreview,
    AgentMultistepPreview lockedPreview,
    String rightClipId,
  })
>
_compileRealPreviews() async {
  final session = DesktopWorkbenchSession();
  final port = WorkbenchTimelineEditPort(session);
  final harness = createWorkbenchAgentHarness(port: port);
  final doc = port.current;
  final seq = (doc.toJson()['sequences'] as List).first as Map;
  final firstTrack = (seq['tracks'] as List).first as Map;
  final firstTrackId = firstTrack['id'] as String;
  final firstClip = (firstTrack['items'] as List).first as Map;
  final firstClipId = firstClip['id'] as String;
  final range = firstClip['timelineRange'] as Map;
  final startQ = Q.fromJson(range['start'] as Map<String, Object?>);
  final midPlayhead = startQ + Q.of(1);
  final step1 = parseAgentMultistepStep(
    uid: 1,
    rawText: '在播放头分割',
    precedingSteps: const <AgentMultistepStep>[],
  );
  final step2 = parseAgentMultistepStep(
    uid: 2,
    rawText: '删除第1步右半段',
    precedingSteps: <AgentMultistepStep>[step1],
  );
  final steps = <AgentMultistepStep>[step1, step2];

  final baseCtx = AgentMultistepContext(
    document: doc,
    revision: doc.revision,
    playhead: midPlayhead,
    selectedClipIds: <String>[firstClipId],
    draftId: 'x54-draft',
    projectGeneration: 1,
    sessionLockedTrackIds: const <String>{},
    hasActivePanelSession: false,
    nestedActive: false,
  );
  final deletePreview = await compileAgentMultistepPreview(
    harness: harness,
    context: baseCtx,
    steps: steps,
    draftSeq: 1,
    previewSeq: 1,
    locale: StudioUiLocale.zhHans,
  );
  final lockedCtx = AgentMultistepContext(
    document: doc,
    revision: doc.revision,
    playhead: midPlayhead,
    selectedClipIds: <String>[firstClipId],
    draftId: 'x54-draft',
    projectGeneration: 1,
    sessionLockedTrackIds: <String>{firstTrackId},
    hasActivePanelSession: false,
    nestedActive: false,
  );
  final lockedPreview = await compileAgentMultistepPreview(
    harness: harness,
    context: lockedCtx,
    steps: <AgentMultistepStep>[step1],
    draftSeq: 2,
    previewSeq: 2,
    locale: StudioUiLocale.zhHans,
  );
  final rightClipId = deletePreview.stepResults[1].targetClipId!;
  return (
    steps: steps,
    deletePreview: deletePreview,
    lockedPreview: lockedPreview,
    rightClipId: rightClipId,
  );
}

Widget _buildComposerPanel({
  List<AgentMultistepStep> steps = const <AgentMultistepStep>[],
  AgentMultistepPreview? preview,
  String? bannerError,
}) {
  return AgentMultistepComposerPanel(
    steps: steps,
    preview: preview,
    isBusy: false,
    isApplied: false,
    isUndone: false,
    canConfirm: false,
    canUndo: false,
    canRedo: false,
    canRestoreRemoved: false,
    needsRepreview: false,
    bannerError: bannerError,
    pendingReplacePrompt: null,
    onAddSteps: (_) {},
    onEditStep: (_, _) {},
    onMoveStep: (_, _) {},
    onRemoveStep: (_) {},
    onRestoreRemoved: () {},
    onConfirm: () {},
    onDiscard: () {},
    onRepreview: () {},
    onUndo: () {},
    onRedo: () {},
    onReplaceConfirm: () {},
    onReplaceKeep: () {},
  );
}

Widget _buildAllPanels({
  List<AgentMultistepStep> steps = const <AgentMultistepStep>[],
  AgentMultistepPreview? preview,
  List<AgentMultistepStep>? secondarySteps,
  AgentMultistepPreview? secondaryPreview,
  String? bannerError,
  CreationDraft? draft,
  Widget? nativePeerPanel,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _buildComposerPanel(
        steps: steps,
        preview: preview,
        bannerError: bannerError,
      ),
      if (secondarySteps != null && secondaryPreview != null) ...[
        const SizedBox(height: 8),
        _buildComposerPanel(
          steps: secondarySteps,
          preview: secondaryPreview,
        ),
      ],
      const SizedBox(height: 8),
      CreationDraftTechnicalBadge(draft: draft ?? _sampleDraft),
      const SizedBox(height: 4),
      DesktopShortcutTechnicalBadge(
        spec: officialDesktopShortcutSpecs.first,
      ),
      const SizedBox(height: 12),
      DevicePairingPanel(
        isWeb: false,
        nativePeerPanel: nativePeerPanel,
      ),
    ],
  );
}

void main() {
  group('Slice X54: Composer / Drafts / Pairing / Desktop 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: SingleChildScrollView(
                child: _buildAllPanels(),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(DevicePairingPanel.statusBadgeKey), findsOneWidget);
        expect(find.text('状态：单机本地'), findsOneWidget);
        expect(find.textContaining('组合剪辑'), findsOneWidget);
        expect(draftKindLabel(CreationDraftKind.video), '视频');
        expect(
          officialDesktopShortcutSpecs
              .firstWhere((s) => s.id == DesktopShortcutId.toggleSnapping)
              .label,
          '磁吸',
        );
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates real compiled composer error/stepRef & pairing status with zero CJK in en/es/ar',
      (tester) async {
        final compiled = await _compileRealPreviews();
        expect(compiled.deletePreview.errorCode, isNull);
        expect(compiled.deletePreview.stepResults[1].targetStepIndex, 1);
        expect(compiled.deletePreview.stepResults[1].targetIsRight, isTrue);
        expect(compiled.lockedPreview.errorCode, 'FIELD_LOCKED');

        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: _buildAllPanels(
                    steps: compiled.steps,
                    preview: compiled.deletePreview,
                    secondarySteps: <AgentMultistepStep>[compiled.steps.first],
                    secondaryPreview: compiled.lockedPreview,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('状态：单机本地'), findsOneWidget);

        for (final locale in const <StudioUiLocale>[
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
          StudioUiLocale.zhHans,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pump();
          final texts = _collectRenderedTexts(tester);
          final joined = texts.join(' | ');
          expect(
            joined.contains(agentMultistepTr(locale, 'lockedError')),
            isTrue,
            reason: 'Real compiled FIELD_LOCKED did not live-switch for $locale: $joined',
          );
          final expectedRef = agentMultistepTr(locale, 'stepRef', {
            'n': 1,
            'side': agentMultistepTr(locale, 'rightPart'),
          });
          expect(
            joined.contains(expectedRef),
            isTrue,
            reason: 'Real compiled delete-branch stepRef did not live-switch for $locale: $joined',
          );
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            // Exclude user-entered Chinese rawText inputs when checking translated chrome.
            final chromeTexts = texts.where(
              (t) => t != '在播放头分割' && t != '删除第1步右半段',
            );
            final cjk = chromeTexts.where((t) => _cjkPattern.hasMatch(t)).toList();
            expect(
              cjk,
              isEmpty,
              reason: 'Zero CJK leakage allowed in $locale chrome, found: $cjk',
            );
          }
        }
        expect(find.text('状态：单机本地'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while all 4 permanent pure-technical LTR guards stay LTR',
      (tester) async {
        final compiled = await _compileRealPreviews();
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Directionality(
                textDirection: localeStore.chromeDirection,
                child: Scaffold(
                  body: SingleChildScrollView(
                    child: _buildAllPanels(
                      steps: compiled.steps,
                      preview: compiled.deletePreview,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        for (final guardKey in const <Key>[
          Key('x54_agent_composer_technical_ltr'),
          Key('x54_creation_drafts_technical_ltr'),
          Key('x54_device_pairing_technical_ltr'),
          Key('x54_desktop_interaction_technical_ltr'),
        ]) {
          final finder = find.byKey(guardKey);
          expect(finder, findsOneWidget, reason: 'Missing LTR guard $guardKey');
          final dir = tester.widget<Directionality>(finder);
          expect(dir.textDirection, TextDirection.ltr);
        }
        final arRef = agentMultistepTr(StudioUiLocale.ar, 'stepRef', {
          'n': 1,
          'side': agentMultistepTr(StudioUiLocale.ar, 'rightPart'),
        });
        expect(find.text(arRef), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(WorkbenchLtrMedia),
            matching: find.text(arRef),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(WorkbenchLtrMedia),
            matching: find.text('(${compiled.rightClipId})'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        for (final mode in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              WorkbenchLocaleScope(
                store: localeStore,
                child: MaterialApp(
                  theme: EditingBayTokens.themeDataFor(skinMode: mode),
                  home: Directionality(
                    textDirection: TextDirection.rtl,
                    child: Scaffold(
                      body: SingleChildScrollView(
                        child: _buildAllPanels(),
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
      'T5: English mode preserves honesty tokens & custom device/step/draft names verbatim',
      (tester) async {
        final draftsController = CreationDraftsController(
          seed: const <CreationDraft>[],
        );
        addTearDown(draftsController.dispose);
        final createdDraft = draftsController.create(
          title: 'CustomDraft_Beta',
          kind: CreationDraftKind.video,
        );

        const customStep = AgentMultistepStep(
          uid: 99,
          rawText: 'CustomStep_Alpha',
          action: AgentMultistepAction.split,
        );

        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: _buildAllPanels(
                    steps: const <AgentMultistepStep>[customStep],
                    draft: createdDraft,
                    nativePeerPanel: const Text('Studio-Workstation-Alpha'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final joined = _collectRenderedTexts(tester).join(' | ');
        expect(joined.contains('directRtc=false'), isTrue);
        expect(find.text('Studio-Workstation-Alpha'), findsOneWidget);
        expect(find.text('CustomStep_Alpha'), findsOneWidget);
        expect(draftsController.drafts.single.title, 'CustomDraft_Beta');
        expect(find.text('${createdDraft.id} · video'), findsOneWidget);
        expect(
          draftKindLabel(CreationDraftKind.video, locale: StudioUiLocale.en),
          'Video',
        );
        expect(
          draftKindLabel(CreationDraftKind.video, locale: StudioUiLocale.ar),
          'فيديو',
        );
        expect(
          officialDesktopShortcutSpecs
              .firstWhere((s) => s.id == DesktopShortcutId.toggleSnapping)
              .localizedLabel(StudioUiLocale.en),
          'Snapping',
        );
      },
    );

    testWidgets(
      'T6: static Web-safe, commercial redline & zero non-comment CJK guard across all 4 X54 target files',
      (tester) async {
        const targetFiles = <String>[
          'lib/agent_multistep_composer.dart',
          'lib/creation_drafts.dart',
          'lib/device_pairing_panel.dart',
          'lib/desktop_interaction.dart',
        ];
        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:html',
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'runtimeType.toString',
          '剪映式',
        ];
        for (final rel in targetFiles) {
          final file = File(rel);
          expect(file.existsSync(), isTrue, reason: 'Missing $rel');
          final lines = file.readAsLinesSync();
          final codeLines = <String>[];
          final cjkLines = <String>[];
          for (var i = 0; i < lines.length; i++) {
            final t = lines[i].trim();
            if (t.startsWith('//') || t.startsWith('*') || t.startsWith('/*')) {
              continue;
            }
            codeLines.add(lines[i]);
            if (_cjkPattern.hasMatch(lines[i])) {
              cjkLines.add('${i + 1}: $t');
            }
          }
          for (final token in forbidden) {
            expect(
              codeLines.any((line) => line.contains(token)),
              isFalse,
              reason: '$rel non-comment code must not contain "$token"',
            );
          }
          expect(
            cjkLines,
            isEmpty,
            reason:
                '$rel still has non-comment CJK lines: ${cjkLines.take(5).toList()}',
          );
        }
      },
    );
  });
}
