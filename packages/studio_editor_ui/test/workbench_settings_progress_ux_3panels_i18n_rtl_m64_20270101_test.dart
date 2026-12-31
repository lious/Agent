import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/settings_capability_center.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/workbench_settings_progress_ux_3panels_i18n.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_task_progress_badge.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final DateTime _m64T0 = DateTime.utc(2027, 1, 1, 0, 0, 0);

Widget _wrapM64({
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
  required Widget child,
  Size viewport = const Size(1280, 800),
}) {
  final effectiveTheme = themeController ?? EditingBayThemeController();
  return ListenableBuilder(
    listenable: effectiveTheme,
    builder: (context, _) {
      final body = MediaQuery(
        data: MediaQueryData(size: viewport),
        child: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: SizedBox(width: viewport.width - 24, child: child),
          ),
        ),
      );
      if (localeStore == null) {
        return MaterialApp(
          theme: effectiveTheme.themeData,
          themeAnimationDuration: Duration.zero,
          home: body,
        );
      }
      return WorkbenchLocaleScope(
        store: localeStore,
        child: ListenableBuilder(
          listenable: localeStore,
          builder: (context, _) => MaterialApp(
            theme: effectiveTheme.themeData,
            themeAnimationDuration: Duration.zero,
            home: Directionality(
              textDirection: localeStore.locale == StudioUiLocale.ar
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: body,
            ),
          ),
        ),
      );
    },
  );
}

void _seedM64Tasks(DesktopWorkbenchSession session) {
  session.backgroundSchedulerClock = () => _m64T0;
  session.refreshBackgroundSchedulerStatus();
  session.professional.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: 'm64-job-wave',
      fingerprint: 'fp-m64-wave',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.waveform,
      targetClipId: 'clip-a',
      estimatedBytes: 512,
      createdAt: _m64T0,
    ),
  );
  session.refreshUi();
}

void main() {
  const targetFiles = <String>[
    'lib/settings_capability_center.dart',
    'lib/workbench_task_progress_badge.dart',
    'lib/studio_platform_ux.dart',
  ];

  final cjkPattern = RegExp(r'[\u4e00-\u9fff]');

  group('Slice M64: Settings Capability, Task Progress Badge & Platform UX 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final badgeFocus = FocusNode();
        addTearDown(badgeFocus.dispose);
        final profile = StudioPlatformUxProfile.resolve(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
        );

        await tester.pumpWidget(
          _wrapM64(
            themeController: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StudioPlatformUxSummaryStrip(profile: profile),
                const SizedBox(height: 8),
                WorkbenchTaskProgressBadge(
                  session: session,
                  isOpen: false,
                  compact: false,
                  focusNode: badgeFocus,
                  onToggle: () {},
                ),
                const SizedBox(height: 8),
                ProfessionalCapabilityNegotiationTable(
                  profile: profile,
                  professional: session.professional,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pro-capability-negotiation-table')), findsOneWidget);
        expect(find.byKey(const Key('m64_platform_ux_summary_strip')), findsOneWidget);
        expect(find.textContaining('原生桌面·云端 Linux'), findsAtLeastNWidgets(1));
        expect(find.textContaining('抽帧'), findsAtLeastNWidgets(1));
        expect(find.text('Linux 桌面'), findsOneWidget);
        expect(find.text('本地草稿目录'), findsOneWidget);
        expect(profile.platformDisplayLabel, 'Linux 桌面');
        expect(profile.draftStorageLabel, '本地草稿目录');
        expect(featureEntryTitle(StudioFeatureEntry.toolCaptions), '智能字幕');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 3 panels & non-empty tasks with zero CJK in en/es/ar',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        _seedM64Tasks(session);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final badgeFocus = FocusNode();
        addTearDown(badgeFocus.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);
        final profile = StudioPlatformUxProfile.resolve(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
        );

        await tester.pumpWidget(
          _wrapM64(
            localeStore: localeStore,
            themeController: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StudioPlatformUxSummaryStrip(profile: profile),
                const SizedBox(height: 8),
                WorkbenchTaskProgressBadge(
                  session: session,
                  isOpen: true,
                  compact: false,
                  focusNode: badgeFocus,
                  onToggle: () {},
                ),
                const SizedBox(height: 8),
                WorkbenchTaskProgressList(
                  session: session,
                  maxHeight: 360,
                  onClose: () {},
                ),
                const SizedBox(height: 8),
                ProfessionalCapabilityNegotiationTable(
                  profile: profile,
                  professional: session.professional,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final expectedPlatform = <StudioUiLocale, String>{
          StudioUiLocale.zhHans: 'Linux 桌面',
          StudioUiLocale.en: 'Linux Desktop',
          StudioUiLocale.ja: 'Linux デスクトップ',
          StudioUiLocale.es: 'Escritorio Linux',
          StudioUiLocale.ar: 'سطح مكتب Linux',
        };

        for (final locale in StudioUiLocale.values) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();

          expect(
            find.text(expectedPlatform[locale]!),
            findsOneWidget,
            reason: 'Platform UX label did not update for $locale',
          );
          expect(
            localizedFeatureEntryTitle(StudioFeatureEntry.toolCaptions, locale).isNotEmpty,
            isTrue,
          );

          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final leaked = tester
                .widgetList<Text>(find.byType(Text))
                .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
                .where((s) => cjkPattern.hasMatch(s))
                .toList();
            expect(
              leaked,
              isEmpty,
              reason: 'CJK leaked in $locale: $leaked',
            );
          }
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 3 permanent pure-technical LTR guards stay LTR',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        _seedM64Tasks(session);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final badgeFocus = FocusNode();
        addTearDown(badgeFocus.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);
        final profile = StudioPlatformUxProfile.resolve(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
        );

        await tester.pumpWidget(
          _wrapM64(
            localeStore: localeStore,
            themeController: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StudioPlatformUxSummaryStrip(profile: profile),
                const SizedBox(height: 8),
                WorkbenchTaskProgressBadge(
                  session: session,
                  isOpen: false,
                  compact: false,
                  focusNode: badgeFocus,
                  onToggle: () {},
                ),
                const SizedBox(height: 8),
                ProfessionalCapabilityNegotiationTable(
                  profile: profile,
                  professional: session.professional,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('pro-capability-negotiation-table'))),
          ),
          TextDirection.rtl,
        );

        for (final key in const [
          Key('m64_settings_capability_technical_ltr'),
          Key('m64_task_progress_technical_ltr'),
          Key('m64_platform_ux_technical_ltr'),
        ]) {
          expect(find.byKey(key), findsAtLeastNWidgets(1), reason: 'Missing LTR guard $key');
          final dirWidget = tester.widget<Directionality>(find.byKey(key).first);
          expect(dirWidget.textDirection, TextDirection.ltr);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        _seedM64Tasks(session);
        final badgeFocus = FocusNode();
        addTearDown(badgeFocus.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);
        final profile = StudioPlatformUxProfile.resolve(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
        );

        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          final theme = EditingBayThemeController(
            initial: EditingBayThemePreferences(skinMode: skin),
          );
          addTearDown(theme.dispose);
          for (final size in const [
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            await tester.binding.setSurfaceSize(size);
            await tester.pumpWidget(
              _wrapM64(
                localeStore: localeStore,
                themeController: theme,
                viewport: size,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StudioPlatformUxSummaryStrip(profile: profile),
                    const SizedBox(height: 8),
                    WorkbenchTaskProgressBadge(
                      session: session,
                      isOpen: false,
                      compact: false,
                      focusNode: badgeFocus,
                      onToggle: () {},
                    ),
                    const SizedBox(height: 8),
                    ProfessionalCapabilityNegotiationTable(
                      profile: profile,
                      professional: session.professional,
                    ),
                  ],
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Overflow for $skin @ $size');
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test(
      'T5: zero non-comment hardcoded Chinese remains in the 3 target source files',
      () {
        for (final rel in targetFiles) {
          final lines = File(rel).readAsLinesSync();
          final hits = <String>[];
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trimLeft();
            if (trimmed.startsWith('//') ||
                trimmed.startsWith('*') ||
                trimmed.startsWith('/*')) {
              continue;
            }
            if (cjkPattern.hasMatch(lines[i])) {
              hits.add('$rel:${i + 1}: ${trimmed.substring(0, trimmed.length > 60 ? 60 : trimmed.length)}');
            }
          }
          expect(hits, isEmpty, reason: 'Remaining CJK in $rel: ${hits.take(5).toList()}');
        }
      },
    );

    test(
      'T6: Web-safe, commercial redlines & zero runtimeType.toString across all 4 M64 source files',
      () {
        final banned = <RegExp>[
          RegExp(r'package:flutter/material\.dart'),
          RegExp(r"import\s+'dart:(io|ffi|isolate|html)'"),
          RegExp(r'package:studio_sdk/studio_sdk\.dart'),
          RegExp(r'runtimeType\.toString'),
          RegExp(r'剪映式'),
        ];
        final allFiles = <String>[
          'lib/workbench_settings_progress_ux_3panels_i18n.dart',
          ...targetFiles,
        ];
        for (final rel in allFiles) {
          final src = File(rel).readAsStringSync();
          for (final pat in banned) {
            expect(
              pat.hasMatch(src),
              isFalse,
              reason: '$rel matched banned pattern ${pat.pattern}',
            );
          }
        }
        // Zero modal dialogs in new catalog, badge, or platform UX files.
        final modalRe = RegExp(r'showDialog|AlertDialog|SimpleDialog|showModalBottomSheet');
        for (final rel in const [
          'lib/workbench_settings_progress_ux_3panels_i18n.dart',
          'lib/workbench_task_progress_badge.dart',
          'lib/studio_platform_ux.dart',
        ]) {
          expect(modalRe.hasMatch(File(rel).readAsStringSync()), isFalse, reason: 'Modal in $rel');
        }
      },
    );

    testWidgets(
      'T7: SettingsCapabilityCenter renders cleanly & all 4 backend capabilityNotes translate cleanly with zero CJK in en/es/ar',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);
        final profile = StudioPlatformUxProfile.resolve(
          kindOverride: StudioPlatformUxKind.linuxDesktop,
        );

        await tester.pumpWidget(
          _wrapM64(
            localeStore: localeStore,
            themeController: theme,
            child: SizedBox(
              height: 680,
              child: SettingsCapabilityCenter(
                profile: profile,
                controllers: ShellPanelControllers(),
                professional: session.professional,
                selected: null,
                onSelect: (_) {},
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pro-capability-negotiation-table')), findsOneWidget);
        expect(find.byKey(const Key('m64_settings_capability_technical_ltr')), findsAtLeastNWidgets(1));

        // Verify all 4 backend capabilityNotes (incl. WebRenderExecutor branches) translate with zero CJK in en/es/ar.
        const backendNotes = <String>[
          '桌面本地 FFmpeg 真实编码（H.264/ProRes/WebM/纯音频）+ TimelineFiltergraphPlan（xfade/变速/LUT/增益淡化）；取消 kill 进程；失败清理半成品并保留 stderr；缓存命中需输出文件真实存在且非空。',
          '桌面端本地 faster-whisper（tiny.en）词级识别；权重在仓库外 /workspace/models/whisper',
          '桌面端本地 Argos Translate（CTranslate2）；模型在仓库外 /workspace/models/translate',
          'WebCodecs API 未检测到；本地编码不可用（非 ffmpeg.wasm / 非原生 FFmpeg）',
          'Web 本地编码能力未就绪',
          '当前浏览器 Web 编码路径未资格化（safari_unverified）',
          '浏览器持久存储未授予或可能被回收：eviction_hint',
          'Web 本地编码：WebCodecs + mp4box demux / mp4muxer mux（非 ffmpeg.wasm；非原生 FFmpeg；60s 正式矩阵未宣称）',
        ];
        for (final locale in const [
          StudioUiLocale.en,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          for (final raw in backendNotes) {
            final translated = M64SettingsCapabilityStrings.localizeBackendCapabilityNote(
              locale,
              raw,
            );
            expect(translated, isNotNull, reason: 'Missing translation for $raw in $locale');
            expect(cjkPattern.hasMatch(translated!), isFalse, reason: 'CJK leaked in $locale: $translated');
          }
        }
        expect(tester.takeException(), isNull);
      },
    );
  });
}
