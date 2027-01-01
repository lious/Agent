import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/playback_perf_hud_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_session_i18n.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final RegExp _cjkPattern = RegExp(r'[\u4e00-\u9fff]');

DesktopWorkbenchSession _makeSession() => DesktopWorkbenchSession();

Widget _wrapWithScope({
  required WorkbenchLocaleStore store,
  required Widget child,
  ThemeData? theme,
}) {
  return WorkbenchLocaleScope(
    store: store,
    child: AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final isRtl = store.locale == StudioUiLocale.ar;
        return MaterialApp(
          theme: theme ?? EditingBayTokens.themeData(),
          home: Directionality(
            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: Scaffold(body: SingleChildScrollView(child: child)),
          ),
        );
      },
    ),
  );
}

void main() {
  group('Slice X56: workbench_session.dart 5-Locale + RTL', () {
    testWidgets(
      'T1: default zhHans preserves legacy Chinese copy & playback source badge',
      (tester) async {
        final session = _makeSession();
        expect(session.activeLocale, StudioUiLocale.zhHans);
        expect(
          session.playbackSourceHudLabel,
          '原始母版（代理未就绪，已回退母版）',
        );
        session.copySelectedClipsToClipboard();
        expect(session.editMessage, '未选中可复制的片段');
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        await tester.pumpWidget(
          _wrapWithScope(
            store: store,
            child: PlaybackPerfHudStrip(session: session),
          ),
        );
        expect(
          find.textContaining('原始母版（代理未就绪，已回退母版）'),
          findsAtLeastNWidgets(1),
        );
      },
    );

    testWidgets(
      'T2: 5-locale bidirectional hot switch updates PlaybackPerfHudStrip & session messages with zero CJK in en/es/ar',
      (tester) async {
        final session = _makeSession();
        session.copySelectedClipsToClipboard();
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        await tester.pumpWidget(
          _wrapWithScope(
            store: store,
            child: AnimatedBuilder(
              animation: session,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PlaybackPerfHudStrip(session: session),
                  Text(
                    session.playbackSourceHudLabel,
                    key: const Key('x56_live_source_badge'),
                  ),
                  Text(
                    session.editMessage ?? '',
                    key: const Key('x56_live_edit_message'),
                  ),
                ],
              ),
            ),
          ),
        );

        final expectedSource = <StudioUiLocale, String>{
          StudioUiLocale.zhHans: '原始母版（代理未就绪，已回退母版）',
          StudioUiLocale.en: 'Original master (proxy not ready; fell back to master)',
          StudioUiLocale.ja: 'オリジナルマスター（プロキシ未準備のためマスターにフォールバック）',
          StudioUiLocale.es: 'Máster original (proxy no listo; respaldo al máster)',
          StudioUiLocale.ar: 'النسخة الأصلية (الوكيل غير جاهز؛ تم الرجوع إلى الأصل)',
        };
        final expectedCopyErr = <StudioUiLocale, String>{
          StudioUiLocale.zhHans: '未选中可复制的片段',
          StudioUiLocale.en: 'No selected clips to copy',
          StudioUiLocale.ja: 'コピーできる選択クリップがありません',
          StudioUiLocale.es: 'No hay clips seleccionados para copiar',
          StudioUiLocale.ar: 'لا توجد مقاطع محددة للنسخ',
        };

        for (final locale in const <StudioUiLocale>[
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
          StudioUiLocale.zhHans,
        ]) {
          store.selectLocale(locale);
          session.setActiveLocale(locale);
          await tester.pump();

          expect(session.playbackSourceHudLabel, expectedSource[locale]);
          expect(session.editMessage, expectedCopyErr[locale]);
          expect(
            session.localizedEditMessage(locale),
            expectedCopyErr[locale],
          );
          expect(
            (tester.widget<Text>(
              find.byKey(const Key('x56_live_source_badge')),
            )).data,
            expectedSource[locale],
          );
          expect(
            (tester.widget<Text>(
              find.byKey(const Key('x56_live_edit_message')),
            )).data,
            expectedCopyErr[locale],
          );

          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final allTexts = tester
                .widgetList<Text>(find.byType(Text))
                .map((t) => t.data ?? '')
                .join(' ');
            expect(
              _cjkPattern.hasMatch(allTexts),
              isFalse,
              reason: 'Found CJK in $locale UI: $allTexts',
            );
          }
        }
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while keeping technical codes intact',
      (tester) async {
        final session = _makeSession();
        session.setActiveLocale(StudioUiLocale.ar);
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        await tester.pumpWidget(
          _wrapWithScope(
            store: store,
            child: PlaybackPerfHudStrip(session: session),
          ),
        );
        expect(
          Directionality.of(
            tester.element(find.byType(PlaybackPerfHudStrip)),
          ),
          TextDirection.rtl,
        );
        final arTexts = tester
            .widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? '')
            .join(' ');
        expect(
          _cjkPattern.hasMatch(arTexts),
          isFalse,
          reason: 'Expected zero CJK in ar PlaybackPerfHudStrip, got: $arTexts',
        );

        const codes = <String>[
          'GESTURE_IN_PROGRESS',
          'OS_CLIPBOARD_BUSY',
          'OS_CLIPBOARD_PERMISSION_DENIED',
          'OS_CLIPBOARD_PAYLOAD_INVALID',
          'CROSS_PROJECT_CLIPBOARD_UNSUPPORTED',
          'CLIP_NOT_FOUND',
        ];
        for (final locale in StudioUiLocale.values) {
          for (final code in codes) {
            final msg = WorkbenchSessionI18n.osClipboardError(
              locale,
              code: code,
            );
            expect(msg, contains(code));
          }
          expect(
            WorkbenchSessionI18n.proxySkippedShortEdge720(locale),
            contains('720P'),
          );
          expect(
            WorkbenchSessionI18n.slipApplied(
              locale,
              sourceDeltaUs: 1000,
              skippedLocked: false,
            ),
            contains('1000µs'),
          );
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
      (tester) async {
        final session = _makeSession();
        session.setActiveLocale(StudioUiLocale.ar);
        final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        final themes = <ThemeData>[
          EditingBayTokens.themeDataFor(
            skinMode: EditingBaySkinMode.lightStudio,
          ),
          EditingBayTokens.themeDataFor(
            skinMode: EditingBaySkinMode.highContrastLight,
          ),
        ];
        const sizes = <Size>[
          Size(1280, 720),
          Size(840, 640),
          Size(430, 800),
        ];
        for (final theme in themes) {
          for (final size in sizes) {
            await tester.binding.setSurfaceSize(size);
            await tester.pumpWidget(
              _wrapWithScope(
                store: store,
                theme: theme,
                child: PlaybackPerfHudStrip(session: session),
              ),
            );
            expect(tester.takeException(), isNull);
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    test(
      'T5: custom editMessage passthrough & static zero non-comment CJK guard in lib/workbench_session.dart',
      () {
        final session = _makeSession();
        session.editMessage = 'CustomError_Alpha: ERR_409';
        session.setActiveLocale(StudioUiLocale.en);
        expect(session.editMessage, 'CustomError_Alpha: ERR_409');
        session.setActiveLocale(StudioUiLocale.ar);
        expect(session.editMessage, 'CustomError_Alpha: ERR_409');

        final src = File('lib/workbench_session.dart').readAsStringSync();
        final cjkLines = <String>[];
        final lines = src.split('\n');
        for (var i = 0; i < lines.length; i++) {
          final s = lines[i].trim();
          if (s.startsWith('//') ||
              s.startsWith('///') ||
              s.startsWith('/*') ||
              s.startsWith('*')) {
            continue;
          }
          final code = s.split('//').first;
          if (_cjkPattern.hasMatch(code)) {
            cjkLines.add('L${i + 1}: $s');
          }
        }
        expect(
          cjkLines,
          isEmpty,
          reason:
              'Found ${cjkLines.length} non-comment CJK lines in workbench_session.dart',
        );
      },
    );

    test(
      'T6: Web-safe & commercial redline static guard on workbench_session_i18n.dart & workbench_session.dart',
      () {
        final i18nFile = File('lib/workbench_session_i18n.dart');
        expect(i18nFile.existsSync(), isTrue);
        final i18nSrc = i18nFile.readAsStringSync();
        final sessionSrc = File('lib/workbench_session.dart').readAsStringSync();

        final strictForbidden = <RegExp>[
          RegExp(r"import\s+'dart:(io|ffi|html)'"),
          RegExp(r"import\s+'package:flutter/material\.dart'"),
          RegExp(r"import\s+'package:studio_sdk/studio_sdk\.dart'"),
          RegExp(r'Color\(0x'),
          RegExp(r'DateTime\.now\('),
          RegExp(r'\bTimer\.'),
          RegExp(r'runtimeType\.toString\(\)'),
          RegExp(r'\bshowDialog\b'),
          RegExp(r'\bAlertDialog\b'),
          RegExp(r'showModalBottomSheet\b'),
          RegExp(r'剪映式'),
        ];
        for (final pat in strictForbidden) {
          expect(
            pat.hasMatch(i18nSrc),
            isFalse,
            reason: 'workbench_session_i18n.dart matched ${pat.pattern}',
          );
        }

        final sessionForbidden = <RegExp>[
          RegExp(r"import\s+'dart:(io|ffi|html)'"),
          RegExp(r"import\s+'package:flutter/material\.dart'"),
          RegExp(r"import\s+'package:studio_sdk/studio_sdk\.dart'"),
          RegExp(r'runtimeType\.toString\(\)'),
          RegExp(r'showModalBottomSheet\b'),
          RegExp(r'剪映式'),
        ];
        for (final pat in sessionForbidden) {
          expect(
            pat.hasMatch(sessionSrc),
            isFalse,
            reason: 'workbench_session.dart matched ${pat.pattern}',
          );
        }
      },
    );
  });
}
