import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_bilingual_sidecar_audit_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.BilingualSubtitleTrack _sampleBilingualTrack({
  int startMs = 33,
  int endMs = 1267,
  String primaryText = '你好 Studio 🎬',
}) {
  return doc.BilingualSubtitleTrack(
    primaryLanguage: 'zh-Hans',
    secondaryLanguage: 'ar',
    cues: [
      doc.BilingualSubtitleCue(
        id: 'bi-1',
        startMs: startMs,
        endMs: endMs,
        primaryText: primaryText,
        secondaryText: 'مرحبا بالعالم',
        primaryLanguage: 'zh-Hans',
        secondaryLanguage: 'ar',
      ),
    ],
  );
}

doc.AssFontLayoutPolicy _fullPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'MissingBrand',
    fallbackFontFamilies: ['NotoFull'],
    availableFontFamilies: {'NotoFull'},
    scriptCoverage: {
      'NotoFull': {'Han', 'Arab', 'Latn', 'Zsye'},
    },
  );
}

doc.AssFontLayoutPolicy _latinOnlyPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'LatinOnly',
    fallbackFontFamilies: [],
    availableFontFamilies: {'LatinOnly'},
    scriptCoverage: {
      'LatinOnly': {'Latn'},
    },
  );
}

doc.BilingualLayoutRequest _tightLayout() {
  return const doc.BilingualLayoutRequest(
    playResX: 1280,
    playResY: 720,
    safeAreaInsets: [0.05, 0.40, 0.05, 0.40],
    primaryFontSize: 96,
    secondaryToPrimaryRatio: 0.8,
    lineHeight: 1.2,
    gapPx: 16,
    minGapPx: 4,
    primaryLineCount: 2,
    secondaryLineCount: 2,
    stack: doc.BilingualStack.secondaryBelow,
  );
}

Widget _wrapBay(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}


void _expectSeparateFeatures(WidgetTester tester) {
  expect(
    CaptionBilingualSidecarAuditStrip.honestyScopeNotes,
    equals(const <String>[
      'captionBurnInEnabled.scope=thisSidecarStrip',
      'sourceCaptionCropClosed.scope=thisSidecarStrip',
      'separateSourceCaptionCrop=professionalSmartCaptionsExplicitConfirmation;nonExplicitSourceCaptionPaths=ANCHOR_OUT_OF_RANGE',
      'separateCaptionBurnIn=exportOptInDefaultOffDesktopWhenWiredWebUnsupported;webCaptionBurnIn=CAPTION_BURN_WEB_EXPORT_UNSUPPORTED',
    ]),
  );
  expect(find.text('仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。'), findsOneWidget);
  final note = find.byKey(const Key('bilingual_caption_separate_features_note'));
  expect(note, findsOneWidget);
  final text = tester.widget<Text>(note);
  expect(text.data, CaptionBilingualSidecarAuditStrip.separateFeaturesNotice);
  expect(text.data, contains('动态字幕'));
  expect(text.data, contains('ANCHOR_OUT_OF_RANGE'));
  expect(text.data, contains('CAPTION_BURN_WEB_EXPORT_UNSUPPORTED'));
  expect(text.maxLines, isNull);
  expect(
    text.style,
    const TextStyle(
      color: Color(EditingBayTokens.textSecondary),
      fontSize: 12,
    ),
  );
}

void main() {
  group('CaptionBilingualSidecarAuditStrip (Slice C18 TDD)', () {
    testWidgets(
      'T1: preserves 7 legacy Keys, renders status badge, accent/onAccent primary & selected chips with Semantics(selected), 7 honesty locks & read-only invariant',
      (tester) async {
        expect(
          CaptionBilingualSidecarAuditStrip.permanentHonestyLocks,
          equals(<String>[
            'captionBurnInEnabled=false',
            'arbitraryAssLosslessRoundtrip=false',
            'asrCanOverwriteManualEdits=false',
            'sourceCaptionCropClosed=true',
            'previewExportConsistent=false',
            'sixPlatformVerified=false',
            'verifiedOnLinuxCpuOnly=true',
          ]),
        );

        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _fullPolicy(),
              layoutRequest: _tightLayout(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        const legacyKeys = <Key>[
          Key('bilingual_caption_audit_strip'),
          Key('bilingual_caption_format_srt'),
          Key('bilingual_caption_format_vtt'),
          Key('bilingual_caption_format_ass'),
          Key('bilingual_caption_stack_secondary_below'),
          Key('bilingual_caption_stack_primary_below'),
          Key('bilingual_caption_rerun_audit_btn'),
        ];
        for (final key in legacyKeys) {
          expect(find.byKey(key), findsOneWidget);
        }
        expect(
          find.byKey(const Key('bilingual_caption_status_badge')),
          findsOneWidget,
        );

        // Primary rerun button uses accent/onAccent high-contrast tokens.
        final rerunBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('bilingual_caption_rerun_audit_btn')),
        );
        expect(
          rerunBtn.style?.backgroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          rerunBtn.style?.foregroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.onAccent),
        );

        // Selected format & stack buttons declare Semantics(button: true, selected: true).
        final assSemanticsWidget = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(const Key('bilingual_caption_format_ass')),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(assSemanticsWidget.properties.button, isTrue);
        expect(assSemanticsWidget.properties.selected, isTrue);
        final srtSemanticsWidget = tester.widget<Semantics>(
          find
              .ancestor(
                of: find.byKey(const Key('bilingual_caption_format_srt')),
                matching: find.byType(Semantics),
              )
              .first,
        );
        expect(srtSemanticsWidget.properties.button, isTrue);
        expect(srtSemanticsWidget.properties.selected, isFalse);

        // Strictly read-only & permanent honesty footer intact.
        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        expect(
          find.textContaining('仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返'),
          findsOneWidget,
        );
        _expectSeparateFeatures(tester);
      },
    );

    testWidgets(
      'T2: 3-state issue filter chips (all/blocking/warnings) with live counts & inline empty state',
      (tester) async {
        // Case A: ready ASS report with warnings and zero blocking issues.
        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _fullPolicy(),
              layoutRequest: _tightLayout(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('bilingual_caption_filter_all')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bilingual_caption_filter_blocking')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bilingual_caption_filter_warnings')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('bilingual_caption_filter_empty')),
          findsNothing,
        );
        expect(find.textContaining('仅阻断 (0)'), findsOneWidget);

        // Switching to blocking-only when blockingIssues is empty shows inline empty state.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_filter_blocking')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_filter_empty')),
          findsOneWidget,
        );

        // Switching back to all restores warnings view and hides empty state.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_filter_all')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_filter_empty')),
          findsNothing,
        );

        // Case B: blocked ASS report (latinOnlyPolicy) has blocking issues; switching to blocking shows Fail-Closed section.
        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _latinOnlyPolicy(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('bilingual_caption_filter_blocking')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_filter_empty')),
          findsNothing,
        );
        expect(find.textContaining('Fail-Closed 阻断项'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, one-tap clipboard copy & 5-way auto-reset without Timer',
      (tester) async {
        final clipboardHistory = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardHistory.add(args['text'] as String);
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        doc.BilingualCaptionSidecarAuditReport? latest;
        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(),
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _fullPolicy(),
              layoutRequest: _tightLayout(),
              onReportUpdated: (r) => latest = r,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(latest, isNotNull);

        final s1 = CaptionBilingualSidecarAuditStrip
            .buildDeterministicBilingualAuditSummaryText(latest!);
        final s2 = CaptionBilingualSidecarAuditStrip
            .buildDeterministicBilingualAuditSummaryText(latest!);
        expect(s1, equals(s2));
        expect(s1, contains('format=ass'));
        expect(s1, contains('resolvedAssFontFamily=NotoFull'));
        for (final lock
            in CaptionBilingualSidecarAuditStrip.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }
        _expectSeparateFeatures(tester);
        final summaryLines = s1.split('\n');
        expect(
          summaryLines.first,
          'schema=studio.bilingualCaptionSidecarAuditSummary.v1',
        );
        expect(
          summaryLines.sublist(summaryLines.length - 11),
          equals(<String>[
            ...CaptionBilingualSidecarAuditStrip.permanentHonestyLocks,
            ...CaptionBilingualSidecarAuditStrip.honestyScopeNotes,
          ]),
        );

        // Tap copy -> receipt appears & clipboard matches exact deterministic summary.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(clipboardHistory.last, equals(s1));
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsOneWidget,
        );

        // Reset path 1: switching format resets copied badge.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_format_vtt')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsNothing,
        );

        // Reset path 2: switching stack resets copied badge.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('bilingual_caption_stack_primary_below')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsNothing,
        );

        // Reset path 3: tapping rerun audit resets copied badge.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('bilingual_caption_rerun_audit_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsNothing,
        );

        // Reset path 4: switching issue filter resets copied badge.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const Key('bilingual_caption_filter_warnings')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsNothing,
        );

        // Reset path 5: didUpdateWidget with new track resets copied badge.
        await tester.tap(
          find.byKey(const Key('bilingual_caption_copy_summary_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsOneWidget,
        );
        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(primaryText: '更新后的主轨字幕 🎬'),
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _fullPolicy(),
              layoutRequest: _tightLayout(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('bilingual_caption_copied_badge')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 1280x800, 390x844, 844x390 and >=48x48dp touch targets on all 10 interactive controls',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        const allControlKeys = <Key>[
          Key('bilingual_caption_format_srt'),
          Key('bilingual_caption_format_vtt'),
          Key('bilingual_caption_format_ass'),
          Key('bilingual_caption_stack_secondary_below'),
          Key('bilingual_caption_stack_primary_below'),
          Key('bilingual_caption_rerun_audit_btn'),
          Key('bilingual_caption_copy_summary_btn'),
          Key('bilingual_caption_filter_all'),
          Key('bilingual_caption_filter_blocking'),
          Key('bilingual_caption_filter_warnings'),
        ];

        final overflowErrors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) {
          if (details.exceptionAsString().contains('RenderFlex overflowed')) {
            overflowErrors.add(details);
          } else {
            prevOnError?.call(details);
          }
        };
        addTearDown(() {
          FlutterError.onError = prevOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            _wrapBay(
              CaptionBilingualSidecarAuditStrip(
                track: _sampleBilingualTrack(),
                initialFormat: doc.CaptionFormat.ass,
                fontPolicy: _fullPolicy(),
                layoutRequest: _tightLayout(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final key in allControlKeys) {
            final rect = tester.getSize(find.byKey(key));
            expect(
              rect.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width at $size must be >= 48dp',
            );
            expect(
              rect.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height at $size must be >= 48dp',
            );
          }
        }
        expect(overflowErrors, isEmpty);
      },
    );

    test(
      'T5: static Web-safe & UI redline guard on lib/caption_bilingual_sidecar_audit_strip.dart',
      () {
        final file = File('lib/caption_bilingual_sidecar_audit_strip.dart');
        expect(file.existsSync(), isTrue);
        final codeOnly = file
            .readAsLinesSync()
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        const forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'studio_editor_ui.dart',
          'studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
          'CaptionStore',
        ];
        for (final token in forbidden) {
          expect(
            codeOnly.contains(token),
            isFalse,
            reason: 'Forbidden token found in code: $token',
          );
        }
        for (final lock
            in CaptionBilingualSidecarAuditStrip.permanentHonestyLocks) {
          expect(codeOnly.contains(lock), isTrue);
        }
      },
    );

    test(
      'T5: honesty strips alignment files remain Web-safe without barrel imports',
      () {
        const files = <String>[
          'closed_items_entry_shell.dart',
          'caption_bilingual_sidecar_audit_strip.dart',
          'caption_sidecar_import_merge_strip.dart',
          'audio_mixer_keyframes_strip.dart',
        ];
        var forbidden = 0;
        for (final name in files) {
          final candidates = <File>[
            File('lib/$name'),
            File('packages/studio_editor_ui/lib/$name'),
          ];
          final file = candidates.firstWhere((f) => f.existsSync());
          final lines = file.readAsLinesSync();
          var explanatoryComments = 0;
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            if (line.contains('dart:io')) {
              expect(name, 'closed_items_entry_shell.dart', reason: line);
              expect(i, 4, reason: line);
              expect(line, '/// Web-safe: no dart:io.');
              explanatoryComments++;
            }
            for (final barrel in const <String>[
              'package:studio_editor_ui/studio_editor_ui.dart',
              'package:studio_sdk/studio_sdk.dart',
            ]) {
              if (line.contains(barrel)) forbidden++;
              expect(line.contains(barrel), isFalse, reason: name);
            }
          }
          expect(
            explanatoryComments,
            name == 'closed_items_entry_shell.dart' ? 1 : 0,
          );
        }
        expect(forbidden, 0);
      },
    );
  });
}
