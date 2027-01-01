import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_agent/studio_agent.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/agent_approval_diff_card.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

TimelineEditPlan _samplePlan() => TimelineEditPlan(
  planId: 'plan-m69-01',
  expectedRevision: BigInt.from(10),
  mode: TimelinePlanMode.dryRun,
  label: 'Split Clip Demo',
  steps: [
    TimelinePlanStep(
      stepId: 's1',
      capabilityId: 'timeline.clip.split',
      args: {'clipId': 'clip-v1', 'at': Q.of(4).toJson()},
    ),
  ],
);

TimelinePlanResult _sampleApprovalResult() => TimelinePlanResult(
  ok: true,
  baseRevision: BigInt.from(10),
  predictedRevision: BigInt.from(11),
  steps: const [],
  approvalRequired: true,
  diff: TimelinePlanDiff(
    summary: '',
    affectedTrackIds: const ['track-video-main'],
    affectedRange: TimelineTimeSpan(start: Q.of(2), end: Q.of(6)),
    added: const [],
    removed: const [],
    modified: const [],
    durationBefore: Q.of(12),
    durationAfter: Q.of(12),
    durationDelta: Q.of(0),
    noDocumentChange: false,
  ),
);

List<AgentAppliedHistoryEntry> _sampleHistory() => [
  AgentAppliedHistoryEntry(
    planId: 'plan-m69-hist-1',
    title: 'Trim Opening Shot',
    capabilitySummary: 'timeline.clip.trim',
    affectedEntityCount: 2,
    appliedRevision: BigInt.from(11),
  ),
];

Widget _buildDemoHarness({
  WorkbenchLocaleStore? localeStore,
  EditingBaySkinMode? skinMode,
  bool includeErrorCard = false,
}) {
  Widget body = SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgentTimelinePlanApprovalCard(
          plan: _samplePlan(),
          result: _sampleApprovalResult(),
          onConfirm: () {},
          onReject: () {},
          onReplan: () {},
          onUndo: () {},
        ),
        if (includeErrorCard) ...[
          const SizedBox(height: 12),
          AgentTimelinePlanApprovalCard(
            plan: TimelineEditPlan(
              planId: 'plan-m69-err-01',
              expectedRevision: BigInt.from(10),
              mode: TimelinePlanMode.dryRun,
              label: 'Clipboard Validation Error Demo',
              steps: const [
                TimelinePlanStep(
                  stepId: 'e1',
                  capabilityId: 'timeline.clip.paste',
                  args: {'mode': 'insert'},
                ),
              ],
            ),
            result: TimelinePlanResult(
              ok: false,
              baseRevision: BigInt.from(10),
              predictedRevision: BigInt.from(10),
              steps: const [],
              error: const TimelineRouteError(
                code: 'CLIPBOARD_EMPTY',
                path: 'steps[0]',
                message: 'CLIPBOARD_EMPTY: 会话剪贴板为空或不属于当前工程',
                recoverable: true,
              ),
            ),
            onReplan: () {},
          ),
        ],
        const SizedBox(height: 12),
        AgentAppliedHistoryStrip(
          entries: _sampleHistory(),
          busy: false,
          onUndoLatest: () {},
        ),
      ],
    ),
  );

  final theme = skinMode != null
      ? EditingBayTokens.themeDataFor(skinMode: skinMode)
      : null;
  final content = body;
  if (localeStore != null) {
    return MaterialApp(
      theme: theme,
      home: WorkbenchLocaleHost(
        store: localeStore,
        builder: (_) => Scaffold(body: content),
      ),
    );
  }
  return MaterialApp(theme: theme, home: Scaffold(body: content));
}

void main() {
  group(
    'Slice M69: AgentTimelinePlanApprovalCard & AgentAppliedHistoryStrip 5-Locale + RTL',
    () {
      testWidgets(
        'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          await tester.pumpWidget(_buildDemoHarness());
          await tester.pump();

          expect(find.byKey(const Key('agent-diff-confirm')), findsOneWidget);
          expect(find.byKey(const Key('agent-diff-reject')), findsOneWidget);
          expect(find.byKey(const Key('agent-applied-history-strip')), findsOneWidget);
          expect(find.text('需确认审批'), findsOneWidget);
          expect(find.text('批准并应用到时间线'), findsOneWidget);
          expect(find.text('拒绝提案'), findsOneWidget);
          expect(find.text('一键撤销此步'), findsOneWidget);
        },
      );

      testWidgets(
        'T2: 5-locale bidirectional hot switch updates ApprovalCard & HistoryStrip with zero CJK in en/es/ar',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
          addTearDown(store.dispose);

          await tester.pumpWidget(_buildDemoHarness(localeStore: store, includeErrorCard: true));
          await tester.pump();
          expect(find.text('批准并应用到时间线'), findsOneWidget);
          expect(find.text('一键撤销此步'), findsOneWidget);
          expect(find.text('CLIPBOARD_EMPTY: 会话剪贴板为空或不属于当前工程'), findsOneWidget);

          for (final locale in const [
            StudioUiLocale.en,
            StudioUiLocale.ja,
            StudioUiLocale.es,
            StudioUiLocale.ar,
          ]) {
            store.selectLocale(locale);
            await tester.pump();

            expect(find.text('Split Clip Demo'), findsOneWidget);
            expect(find.text('Trim Opening Shot'), findsOneWidget);
            expect(find.text('批准并应用到时间线'), findsNothing);
            expect(find.text('一键撤销此步'), findsNothing);
            expect(find.textContaining('CLIPBOARD_EMPTY:'), findsOneWidget);
            expect(find.text('CLIPBOARD_EMPTY: 会话剪贴板为空或不属于当前工程'), findsNothing);

            if (locale == StudioUiLocale.en ||
                locale == StudioUiLocale.es ||
                locale == StudioUiLocale.ar) {
              final allTexts = tester
                  .widgetList<Text>(find.byType(Text))
                  .map((t) => t.data ?? '')
                  .join(' ');
              expect(
                RegExp(r'[\u4e00-\u9fff]').hasMatch(allTexts),
                isFalse,
                reason: 'Residual CJK in $locale: $allTexts',
              );
            }
          }

          store.selectLocale(StudioUiLocale.zhHans);
          await tester.pump();
          expect(find.text('批准并应用到时间线'), findsOneWidget);
          expect(find.text('一键撤销此步'), findsOneWidget);
        },
      );

      testWidgets(
        'T3: Arabic RTL flips outer directionality while both permanent pure-technical LTR guards stay LTR',
        (tester) async {
          tester.view.physicalSize = const Size(1280, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);

          final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
          addTearDown(store.dispose);

          await tester.pumpWidget(_buildDemoHarness(localeStore: store));
          await tester.pump();

          expect(
            Directionality.of(
              tester.element(find.byKey(const Key('agent-diff-confirm'))),
            ),
            TextDirection.rtl,
          );
          expect(
            Directionality.of(
              tester.element(find.byKey(const Key('agent-applied-history-strip'))),
            ),
            TextDirection.rtl,
          );

          const guards = <String, String>{
            'm69_agent_approval_card_technical_ltr': 'plan-m69-01',
            'm69_agent_applied_history_technical_ltr': 'REV:11',
          };
          for (final entry in guards.entries) {
            final finder = find.byKey(Key(entry.key));
            expect(finder, findsWidgets, reason: 'Missing LTR guard ${entry.key}');
            final dir = tester.widget<Directionality>(finder.first);
            expect(dir.textDirection, TextDirection.ltr);
            final textFinder = find.descendant(
              of: finder.first,
              matching: find.byType(Text),
            );
            expect(textFinder, findsWidgets);
            final text = tester.widget<Text>(textFinder.first).data ?? '';
            expect(text.trim(), isNotEmpty);
            expect(text.contains(entry.value), isTrue, reason: 'got: $text');
            expect(RegExp(r'[\u4e00-\u9fff]').hasMatch(text), isFalse);
          }
        },
      );

      testWidgets(
        'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
        (tester) async {
          final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
          addTearDown(store.dispose);

          for (final preset in const [
            EditingBaySkinMode.lightStudio,
            EditingBaySkinMode.highContrastLight,
          ]) {
            for (final sz in const [
              Size(1280, 800),
              Size(390, 844),
              Size(844, 390),
            ]) {
              tester.view.physicalSize = sz;
              tester.view.devicePixelRatio = 1.0;
              await tester.pumpWidget(
                _buildDemoHarness(localeStore: store, skinMode: preset),
              );
              await tester.pump();
              expect(tester.takeException(), isNull);
            }
          }
          tester.view.resetPhysicalSize();
        },
      );

      test(
        'T5: zero non-comment hardcoded Chinese remains in AgentTimelinePlanApprovalCard & AgentAppliedHistoryStrip UI sections',
        () {
          final lines = File('lib/agent_approval_diff_card.dart').readAsLinesSync();
          final cjk = RegExp(r'[\u4e00-\u9fff]');
          final residual = <String>[];
          void scanRange(int startLine, int endLine) {
            for (var i = startLine - 1; i < endLine && i < lines.length; i++) {
              final s = lines[i].trim();
              if (s.startsWith('//') ||
                  s.startsWith('///') ||
                  s.startsWith('*') ||
                  s.startsWith('/*')) {
                continue;
              }
              if (cjk.hasMatch(s.split('//').first)) {
                residual.add('L${i + 1}: $s');
              }
            }
          }

          // Approval validation error return paths (29 errors)
          scanRange(350, 595);
          // AgentTimelinePlanApprovalCard + _AgentTimelinePlanApprovalCardState
          scanRange(810, 1690);
          // AgentAppliedHistoryEntry + AgentAppliedHistoryStrip
          scanRange(5570, 5770);

          expect(residual, isEmpty, reason: 'Residual CJK:\n${residual.join('\n')}');
        },
      );

      test(
        'T6: Web-safe, commercial redlines & zero runtimeType.toString across M69 files',
        () {
          final i18nFile = File('lib/agent_approval_diff_card_i18n.dart');
          expect(i18nFile.existsSync(), isTrue);
          final i18nSrc = i18nFile.readAsStringSync();
          for (final forbidden in const [
            'dart:io',
            'dart:ffi',
            'dart:isolate',
            'dart:html',
            'package:flutter/material.dart',
            'package:studio_sdk/studio_sdk.dart',
            'showDialog',
            'AlertDialog',
            'SimpleDialog',
            'showModalBottomSheet',
            'DateTime.now',
            'Timer.',
            'runtimeType.toString()',
            'Color(0x',
            '剪映式',
          ]) {
            expect(i18nSrc.contains(forbidden), isFalse, reason: forbidden);
          }
        },
      );
    },
  );
}
