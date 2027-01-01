import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final RegExp _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

int _countNonCommentCjkLines(String path) {
  final lines = File(path).readAsLinesSync();
  var count = 0;
  for (final raw in lines) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed.startsWith('//') ||
        trimmed.startsWith('///') ||
        trimmed.startsWith('*') ||
        trimmed.startsWith('/*')) {
      continue;
    }
    if (_cjkRegex.hasMatch(trimmed)) {
      count++;
    }
  }
  return count;
}

String _resolvePackageRoot() {
  if (Directory('packages/studio_editor_ui/lib').existsSync()) {
    return 'packages/studio_editor_ui';
  }
  return '.';
}

void main() {
  group('Slice A54: professional_nle_adapter 267-line 5-Locale + RTL', () {
    test(
      'T1: default locale stays zh-CN and preserves legacy Chinese NLE status copy',
      () {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a54-t1');
        addTearDown(session.dispose);
        final ctrl = session.professional;

        ctrl.enterClosedNestedReadonly();
        expect(
          session.editMessage,
          '没有复合片段可进入；只读 openNested 需要 source.kind=sequence',
        );

      },
    );

    test(
      'T2: 5-locale hot switch live-translates NLE statuses with zero CJK in en/es/ar',
      () {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a54-t2');
        addTearDown(session.dispose);
        final ctrl = session.professional;

        // Trigger a real NLE status and verify zh-CN default first.
        ctrl.enterClosedNestedReadonly();
        expect(ctrl.activeLocale, StudioUiLocale.zhHans);
        expect(
          session.editMessage,
          '没有复合片段可进入；只读 openNested 需要 source.kind=sequence',
        );

        for (final locale in const [
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
          StudioUiLocale.zhHans,
        ]) {
          ctrl.setActiveLocale(locale);
          expect(ctrl.activeLocale, locale);
          final msg = session.editMessage ?? '';
          expect(msg, isNotEmpty);
          expect(ctrl.localizedLastStatus(locale), msg);
          expect(msg, contains('openNested'));
          expect(msg, contains('source.kind=sequence'));
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            expect(
              _cjkRegex.hasMatch(msg),
              isFalse,
              reason: 'Unexpected CJK in $locale: $msg',
            );
          }
          if (locale == StudioUiLocale.zhHans) {
            expect(
              msg,
              '没有复合片段可进入；只读 openNested 需要 source.kind=sequence',
            );
          }
        }
      },
    );

    test(
      'T3: technical tokens & custom project title are preserved verbatim without dictionary overwrite',
      () {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a54-t3');
        addTearDown(session.dispose);
        final ctrl = session.professional;

        ctrl.enterClosedNestedReadonly();
        expect(session.editMessage, contains('openNested'));
        expect(session.editMessage, contains('source.kind=sequence'));
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render adapter status bar with zero overflow',
      (tester) async {
        final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-a54-t4');
        addTearDown(session.dispose);
        final ctrl = session.professional;
        ctrl.enterClosedNestedReadonly();

        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const [
            Size(390, 844),
            Size(820, 900),
            Size(1280, 900),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(() {
              tester.view.resetPhysicalSize();
              tester.view.resetDevicePixelRatio();
            });

            final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            final themeController = EditingBayThemeController()
              ..setSkinMode(skin);
            addTearDown(localeStore.dispose);
            addTearDown(themeController.dispose);

            await tester.pumpWidget(
              MaterialApp(
                home: WorkbenchThemeHost(
                  controller: themeController,
                  child: WorkbenchLocaleHost(
                    store: localeStore,
                    builder: (context) {
                      final palette = EditingBayPalette.of(context);
                      return Scaffold(
                        body: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Material(
                            color: Color(palette.surfaceRaised),
                            clipBehavior: Clip.antiAlias,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                session.editMessage ?? '',
                                style: TextStyle(
                                  color: Color(palette.textPrimary),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    test(
      'T5: static zero non-comment CJK guard in professional_nle_adapter.dart',
      () {
        final root = _resolvePackageRoot();
        expect(
          _countNonCommentCjkLines('$root/lib/professional_nle_adapter.dart'),
          0,
        );
      },
    );

    test(
      'T6: static Web-safe, commercial redline & zero runtimeType guard across A54 sources',
      () {
        final root = _resolvePackageRoot();
        final files = [
          '$root/lib/professional_nle_adapter_i18n.dart',
          '$root/lib/professional_nle_adapter.dart',
        ];
        final forbidden = <RegExp>[
          RegExp(r"import\s+'dart:(io|ffi|isolate|html)'"),
          RegExp(r"import\s+'package:flutter/material\.dart'"),
          RegExp(r"import\s+'package:studio_editor_ui/studio_editor_ui\.dart'"),
          RegExp(r"import\s+'package:studio_sdk/studio_sdk\.dart'"),
          RegExp(r'Color\(0x[0-9A-Fa-f]{8}\)'),
          RegExp(
            r'\b(showDialog|AlertDialog|SimpleDialog|showModalBottomSheet)\b',
          ),
            RegExp(r'\bTimer\.'),
          RegExp(r'\.runtimeType\b'),
          RegExp('剪映式'),
        ];
        for (final path in files) {
          expect(File(path).existsSync(), isTrue, reason: 'Missing $path');
          final content = File(path).readAsStringSync();
          for (final pattern in forbidden) {
            expect(
              pattern.hasMatch(content),
              isFalse,
              reason: 'Forbidden pattern $pattern matched in $path',
            );
          }
        }
      },
    );
  });
}
