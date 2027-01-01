import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/agent_multistep_composer.dart';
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

const _sampleStep = AgentMultistepStep(
  uid: 2,
  rawText: 'CustomStep_Alpha',
  action: AgentMultistepAction.delete,
  target: AgentMultistepTarget(
    kind: AgentMultistepTargetKind.splitRef,
    splitStepUid: 1,
    isRight: false,
  ),
);

final _samplePreview = AgentMultistepPreview(
  errorCode: 'FIELD_LOCKED',
  errorMessage: agentMultistepTr(StudioUiLocale.zhHans, 'lockedError'),
  stepResults: [
    AgentMultistepStepResult(
      stepUid: 2,
      status: AgentMultistepStepStatus.error,
      summary: 'CustomStep_Alpha',
      targetLabel: '第 1 步左半段 (clip-v1-L)',
      targetStepIndex: 1,
      targetIsRight: false,
      targetClipId: 'clip-v1-L',
      errorCode: 'FIELD_LOCKED',
      errorMessage: agentMultistepTr(StudioUiLocale.zhHans, 'lockedError'),
    ),
  ],
);

final _sampleDraft = CreationDraft(
  id: 'draft-custom-01',
  title: 'CustomDraft_Beta',
  kind: CreationDraftKind.video,
  updatedAt: DateTime.utc(2027, 1, 1),
);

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
  String? bannerError,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _buildComposerPanel(
        steps: steps,
        preview: preview,
        bannerError: bannerError,
      ),
      const SizedBox(height: 8),
      CreationDraftTechnicalBadge(draft: _sampleDraft),
      const SizedBox(height: 4),
      DesktopShortcutTechnicalBadge(
        spec: officialDesktopShortcutSpecs.first,
      ),
      const SizedBox(height: 12),
      const DevicePairingPanel(isWeb: false),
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
      'T2: 5-locale hot switch updates composer & device pairing status badge with zero CJK in en/es/ar',
      (tester) async {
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
                    steps: const [_sampleStep],
                    preview: _samplePreview,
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
            reason: 'Locked error did not live-switch for $locale: $joined',
          );
          final expectedRef = agentMultistepTr(locale, 'stepRef', {
            'n': 1,
            'side': agentMultistepTr(locale, 'leftPart'),
          });
          expect(
            joined.contains(expectedRef),
            isTrue,
            reason: 'Step ref did not live-switch for $locale: $joined',
          );
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final cjk = texts.where((t) => _cjkPattern.hasMatch(t)).toList();
            expect(
              cjk,
              isEmpty,
              reason: 'Zero CJK leakage allowed in $locale, found: $cjk',
            );
          }
        }
        expect(find.text('状态：单机本地'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while permanent pure-technical LTR guards stay LTR',
      (tester) async {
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
                      steps: const [_sampleStep],
                      preview: _samplePreview,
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
          'side': agentMultistepTr(StudioUiLocale.ar, 'leftPart'),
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
            matching: find.text('(clip-v1-L)'),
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
      'T5: English mode preserves honesty tokens & custom step/draft names verbatim',
      (tester) async {
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);
        const step = AgentMultistepStep(
          uid: 1,
          rawText: 'Custom Prompt Alpha-42',
          action: AgentMultistepAction.addMarker,
          textPayload: 'Custom Prompt Alpha-42',
        );

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: _buildAllPanels(
                    steps: const <AgentMultistepStep>[step, _sampleStep],
                    preview: _samplePreview,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final joined = _collectRenderedTexts(tester).join('\n');
        expect(joined.contains('Custom Prompt Alpha-42'), isTrue);
        expect(joined.contains('directRtc=false'), isTrue);
        final editable = find.byType(TextField);
        if (editable.evaluate().isNotEmpty) {
          await tester.enterText(editable.last, 'Studio-Workstation-Alpha');
          await tester.pump();
          expect(find.text('Studio-Workstation-Alpha'), findsOneWidget);
        }
        expect(joined.contains('CustomStep_Alpha'), isTrue);
        expect(_sampleDraft.title, 'CustomDraft_Beta');
        expect(draftKindLabel(CreationDraftKind.video, locale: StudioUiLocale.en), 'Video');
        expect(draftKindLabel(CreationDraftKind.video, locale: StudioUiLocale.ar), 'فيديو');
        expect(
          officialDesktopShortcutSpecs
              .firstWhere((s) => s.id == DesktopShortcutId.toggleSnapping)
              .localizedLabel(StudioUiLocale.en),
          'Snapping',
        );
        expect(_cjkPattern.hasMatch(joined), isFalse);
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
