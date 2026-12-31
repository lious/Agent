import 'dart:io';
import 'dart:ui' as ui;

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

bool _hasLiveRegionAncestor(WidgetTester tester, Finder finder) {
  final ancestors = find.ancestor(of: finder, matching: find.byType(Semantics));
  for (final element in ancestors.evaluate()) {
    final widget = element.widget as Semantics;
    if (widget.properties.liveRegion == true) {
      return true;
    }
  }
  return false;
}

void main() {
  group('Slice C34: CaptionBilingualSidecarAuditStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material shell & 4 liveRegions',
      (tester) async {
        expect(
          CaptionBilingualSidecarAuditStrip.stripKey,
          const Key('bilingual_caption_audit_strip'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.statusBadgeKey,
          const Key('bilingual_caption_status_badge'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.copiedBadgeKey,
          const Key('bilingual_caption_copied_badge'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.rerunAuditButtonKey,
          const Key('bilingual_caption_rerun_audit_btn'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.copySummaryButtonKey,
          const Key('bilingual_caption_copy_summary_btn'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.filterAllKey,
          const Key('bilingual_caption_filter_all'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.filterBlockingKey,
          const Key('bilingual_caption_filter_blocking'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.filterWarningsKey,
          const Key('bilingual_caption_filter_warnings'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.filterEmptyKey,
          const Key('bilingual_caption_filter_empty'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.separateFeaturesNoteKey,
          const Key('bilingual_caption_separate_features_note'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.formatToggleKey(
            doc.CaptionFormat.srt,
          ),
          const Key('bilingual_caption_format_srt'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.formatToggleKey(
            doc.CaptionFormat.vtt,
          ),
          const Key('bilingual_caption_format_vtt'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.formatToggleKey(
            doc.CaptionFormat.ass,
          ),
          const Key('bilingual_caption_format_ass'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.stackToggleKey(
            doc.BilingualStack.secondaryBelow,
          ),
          const Key('bilingual_caption_stack_secondary_below'),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.stackToggleKey(
            doc.BilingualStack.primaryBelow,
          ),
          const Key('bilingual_caption_stack_primary_below'),
        );

        String? copiedClipboard;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedClipboard = (call.arguments as Map)['text'] as String?;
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

        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: _sampleBilingualTrack(startMs: 0, endMs: 1000),
              initialFormat: doc.CaptionFormat.srt,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final outerMaterials = find.ancestor(
          of: find.byKey(CaptionBilingualSidecarAuditStrip.stripKey),
          matching: find.byType(Material),
        );
        final hasAntiAliasShell = outerMaterials.evaluate().any((el) {
          final mat = el.widget as Material;
          return mat.type == MaterialType.transparency &&
              mat.clipBehavior == Clip.antiAlias;
        });
        expect(hasAntiAliasShell, isTrue);

        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(CaptionBilingualSidecarAuditStrip.statusBadgeKey),
          ),
          isTrue,
        );
        final filterBlockingBtn = find.byKey(
          CaptionBilingualSidecarAuditStrip.filterBlockingKey,
        );
        await tester.ensureVisible(filterBlockingBtn);
        await tester.tap(filterBlockingBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBilingualSidecarAuditStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(CaptionBilingualSidecarAuditStrip.filterEmptyKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(
              CaptionBilingualSidecarAuditStrip.separateFeaturesNoteKey,
            ),
          ),
          isTrue,
        );

        final copyBtn = find.byKey(
          CaptionBilingualSidecarAuditStrip.copySummaryButtonKey,
        );
        await tester.ensureVisible(copyBtn);
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();

        expect(copiedClipboard, isNotNull);
        expect(
          find.byKey(CaptionBilingualSidecarAuditStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(CaptionBilingualSidecarAuditStrip.copiedBadgeKey),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'T2: format/stack toggles, rerun/copy buttons & 3 issue filters expose MergeSemantics + button/enabled/selected & >=48x48dp',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapBay(
              CaptionBilingualSidecarAuditStrip(
                track: _sampleBilingualTrack(),
                initialFormat: doc.CaptionFormat.ass,
                fontPolicy: _latinOnlyPolicy(),
                layoutRequest: _tightLayout(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final allInteractiveKeys = <Key>[
            CaptionBilingualSidecarAuditStrip.formatToggleKey(
              doc.CaptionFormat.srt,
            ),
            CaptionBilingualSidecarAuditStrip.formatToggleKey(
              doc.CaptionFormat.vtt,
            ),
            CaptionBilingualSidecarAuditStrip.formatToggleKey(
              doc.CaptionFormat.ass,
            ),
            CaptionBilingualSidecarAuditStrip.stackToggleKey(
              doc.BilingualStack.secondaryBelow,
            ),
            CaptionBilingualSidecarAuditStrip.stackToggleKey(
              doc.BilingualStack.primaryBelow,
            ),
            CaptionBilingualSidecarAuditStrip.rerunAuditButtonKey,
            CaptionBilingualSidecarAuditStrip.copySummaryButtonKey,
            CaptionBilingualSidecarAuditStrip.filterAllKey,
            CaptionBilingualSidecarAuditStrip.filterBlockingKey,
            CaptionBilingualSidecarAuditStrip.filterWarningsKey,
          ];

          for (final key in allInteractiveKeys) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            expect(
              find.ancestor(
                of: finder,
                matching: find.byType(MergeSemantics),
              ),
              findsWidgets,
            );
            final size = tester.getSize(finder);
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));

            final node = tester.getSemantics(finder);
            final flags = node.flagsCollection;
            expect(flags.isButton, isTrue);
            expect(flags.isEnabled, ui.Tristate.isTrue);
          }

          final assNode = tester.getSemantics(
            find.byKey(
              CaptionBilingualSidecarAuditStrip.formatToggleKey(
                doc.CaptionFormat.ass,
              ),
            ),
          );
          expect(assNode.flagsCollection.isSelected, ui.Tristate.isTrue);

          final srtNode = tester.getSemantics(
            find.byKey(
              CaptionBilingualSidecarAuditStrip.formatToggleKey(
                doc.CaptionFormat.srt,
              ),
            ),
          );
          expect(srtNode.flagsCollection.isSelected, ui.Tristate.isFalse);

          final filterBlockingFinder = find.byKey(
            CaptionBilingualSidecarAuditStrip.filterBlockingKey,
          );
          await tester.ensureVisible(filterBlockingFinder);
          await tester.tap(filterBlockingFinder);
          await tester.pumpAndSettle();

          final blockingNode = tester.getSemantics(filterBlockingFinder);
          expect(blockingNode.flagsCollection.isSelected, ui.Tristate.isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: 7 permanentHonestyLocks, 4 honestyScopeNotes, deterministic summary idempotence, Clipboard + onSummaryCopied & timer-free reset',
      (tester) async {
        expect(
          CaptionBilingualSidecarAuditStrip.permanentHonestyLocks,
          equals(const <String>[
            'captionBurnInEnabled=false',
            'arbitraryAssLosslessRoundtrip=false',
            'asrCanOverwriteManualEdits=false',
            'sourceCaptionCropClosed=true',
            'previewExportConsistent=false',
            'sixPlatformVerified=false',
            'verifiedOnLinuxCpuOnly=true',
          ]),
        );
        expect(
          CaptionBilingualSidecarAuditStrip.honestyScopeNotes.length,
          4,
        );
        expect(
          CaptionBilingualSidecarAuditStrip.separateFeaturesNotice,
          contains('CAPTION_BURN_WEB_EXPORT_UNSUPPORTED'),
        );

        String? clipboardText;
        final callbackTexts = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              clipboardText = (call.arguments as Map)['text'] as String?;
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

        final trackA = _sampleBilingualTrack();
        final trackB = _sampleBilingualTrack(primaryText: '更新后的主轨 🎬');

        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: trackA,
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _fullPolicy(),
              onSummaryCopied: callbackTexts.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final copyFinder = find.byKey(
          CaptionBilingualSidecarAuditStrip.copySummaryButtonKey,
        );
        await tester.ensureVisible(copyFinder);
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();

        expect(clipboardText, isNotNull);
        expect(callbackTexts, hasLength(1));
        expect(callbackTexts.single, equals(clipboardText));
        expect(
          find.byKey(CaptionBilingualSidecarAuditStrip.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(callbackTexts, hasLength(2));
        expect(callbackTexts[0], equals(callbackTexts[1]));
        for (final lock in CaptionBilingualSidecarAuditStrip.permanentHonestyLocks) {
          expect(callbackTexts[0], contains(lock));
        }

        final filterWarningsFinder = find.byKey(
          CaptionBilingualSidecarAuditStrip.filterWarningsKey,
        );
        await tester.ensureVisible(filterWarningsFinder);
        await tester.tap(filterWarningsFinder);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBilingualSidecarAuditStrip.copiedBadgeKey),
          findsNothing,
        );

        await tester.ensureVisible(copyFinder);
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBilingualSidecarAuditStrip.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _wrapBay(
            CaptionBilingualSidecarAuditStrip(
              track: trackB,
              initialFormat: doc.CaptionFormat.ass,
              fontPolicy: _fullPolicy(),
              onSummaryCopied: callbackTexts.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionBilingualSidecarAuditStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp touch targets',
      (tester) async {
        final viewports = <Size>[
          const Size(1280, 800),
          const Size(390, 844),
          const Size(844, 390),
        ];
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = errors.add;
        addTearDown(() {
          FlutterError.onError = prevOnError;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final size in viewports) {
          errors.clear();
          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = size;

          await tester.pumpWidget(
            _wrapBay(
              CaptionBilingualSidecarAuditStrip(
                track: _sampleBilingualTrack(),
                initialFormat: doc.CaptionFormat.ass,
                fontPolicy: _latinOnlyPolicy(),
                layoutRequest: _tightLayout(),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            errors,
            isEmpty,
            reason: 'Unexpected FlutterError at viewport $size',
          );
          expect(find.byType(Dialog), findsNothing);
          expect(
            tester.getSize(
              find.byKey(CaptionBilingualSidecarAuditStrip.rerunAuditButtonKey),
            ).height,
            greaterThanOrEqualTo(48),
          );
          expect(
            tester.getSize(
              find.byKey(CaptionBilingualSidecarAuditStrip.copySummaryButtonKey),
            ).height,
            greaterThanOrEqualTo(48),
          );
        }
      },
    );

    test(
      'T5: static Web-safe, 4-import limit, redline, Clip.antiAlias, MergeSemantics & liveRegion guard',
      () {
        final source = File(
          'lib/caption_bilingual_sidecar_audit_strip.dart',
        ).readAsStringSync();

        final importCount = RegExp(r'^import\s+', multiLine: true)
            .allMatches(source)
            .length;
        expect(importCount, equals(4));

        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
        ]) {
          expect(source, isNot(contains(forbidden)));
        }

        expect(source, contains('Clip.antiAlias'));
        expect(source, contains('MergeSemantics'));
        expect(source, contains('liveRegion: true'));
        expect(source, contains('onSummaryCopied'));
        expect(source, contains('permanentHonestyLocks'));
      },
    );
  });
}
