import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_bundle_export_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _buildDoc({bool secondCueEdited = false}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-caption-c29',
                namespace: Namespace('studio', 'local', 'test'),
                title: 'Slice C29 多格式字幕边车打包测试工程',
              ).toJson(),
            ),
          )
          as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'track-cap-c29';
    tracks.add(<String, dynamic>{
      'id': capTrackId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'Captions',
      'locked': false,
      'syncLock': false,
      'targeted': false,
      'busId': null,
      'muted': false,
      'solo': false,
      'order': tracks.length,
      'items': <dynamic>[],
    });
  }
  seq['duration'] = doc.Q.of(5).toJson();
  final cues = <doc.CaptionCue>[
    doc.CaptionCue(
      'c1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      'Hello 你好 مرحبا 😊',
    ),
    doc.CaptionCue(
      'c2',
      doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
      secondCueEdited ? 'Updated second cue' : 'Second cue line',
    ),
  ];
  raw['captions'] = [for (final cue in cues) cue.toProjectJson(capTrackId)];
  return doc.ProjectDocument.fromJson(raw);
}

doc.AssFontLayoutPolicy _readyFallbackPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'BrandSansPro',
    availableFontFamilies: const <String>{'NotoSansMulti'},
    fallbackFontFamilies: const <String>['NotoSansMulti'],
    scriptCoverage: const <String, Set<String>>{
      'NotoSansMulti': <String>{'Latn', 'Han', 'Arab', 'Zsye'},
    },
  );
}

doc.AssFontLayoutPolicy _blockingAssPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'LatinOnlyPro',
    availableFontFamilies: const <String>{'LatinOnlyPro'},
    fallbackFontFamilies: const <String>[],
    scriptCoverage: const <String, Set<String>>{
      'LatinOnlyPro': <String>{'Latn'},
    },
  );
}

Widget _wrapViewport(Widget child, {double width = 1280, double height = 800}) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    home: Scaffold(
      body: SizedBox(
        width: width,
        height: height,
        child: SingleChildScrollView(child: child),
      ),
    ),
  );
}

bool _hasLiveRegionAncestorOrSelf(WidgetTester tester, Finder finder) {
  final semanticsWidgets = tester.widgetList<Semantics>(
    find.ancestor(of: finder, matching: find.byType(Semantics)),
  );
  if (semanticsWidgets.any((s) => s.properties.liveRegion == true)) {
    return true;
  }
  final descSemantics = tester.widgetList<Semantics>(
    find.descendant(of: finder, matching: find.byType(Semantics)),
  );
  return descSemantics.any((s) => s.properties.liveRegion == true);
}

void main() {
  group('Slice C29: CaptionSidecarBundleExportStrip CapCut polish', () {
    testWidgets(
      'T1: statusBadgeKey & emptyFormatHintKey expose liveRegion across all 4 states',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();

        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // 1. All ready (3/3)
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarBundleExportStrip(
              document: _buildDoc(),
              fontPolicy: _readyFallbackPolicy(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final badgeFinder = find.byKey(
          const ValueKey<String>('caption_bundle_status_badge'),
        );
        expect(badgeFinder, findsOneWidget);
        expect(find.text('全就绪 3/3'), findsOneWidget);
        expect(
          _hasLiveRegionAncestorOrSelf(tester, badgeFinder),
          isTrue,
          reason: 'statusBadgeKey must expose Semantics(liveRegion: true)',
        );

        // 2. Partial ready (2/3) when ASS font lacks CJK/Arabic/Emoji
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarBundleExportStrip(
              document: _buildDoc(),
              fontPolicy: _blockingAssPolicy(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('部分就绪 2/3'), findsOneWidget);
        expect(_hasLiveRegionAncestorOrSelf(tester, badgeFinder), isTrue);

        // 3. All blocked (0/1) when only ASS selected under blocking policy
        await tester.tap(
          find.byKey(const ValueKey<String>('caption_bundle_chip_srt')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('caption_bundle_chip_vtt')),
        );
        await tester.pumpAndSettle();
        expect(find.text('全部阻断 0/1'), findsOneWidget);
        expect(_hasLiveRegionAncestorOrSelf(tester, badgeFinder), isTrue);

        // 4. Empty format selection
        await tester.tap(
          find.byKey(const ValueKey<String>('caption_bundle_chip_ass')),
        );
        await tester.pumpAndSettle();
        expect(find.text('未选格式'), findsOneWidget);
        final emptyHintFinder = find.byKey(
          const ValueKey<String>('caption_bundle_empty_format_hint'),
        );
        expect(emptyHintFinder, findsOneWidget);
        expect(
          _hasLiveRegionAncestorOrSelf(tester, emptyHintFinder),
          isTrue,
          reason: 'emptyFormatHintKey must expose Semantics(liveRegion: true)',
        );
        handle.dispose();
      },
    );

    testWidgets(
      'T2: all format chips, top actions & entry copy buttons expose MergeSemantics, button/selected/enabled & >=48x48dp across 3 viewports',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();

        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _wrapViewport(
              CaptionSidecarBundleExportStrip(
                document: _buildDoc(),
                fontPolicy: _readyFallbackPolicy(),
                onExportBundle: (_) {},
              ),
              width: size.width,
              height: size.height,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final keysToCheck = <String>[
            'caption_bundle_chip_srt',
            'caption_bundle_chip_vtt',
            'caption_bundle_chip_ass',
            'caption_bundle_preview_button',
            'caption_bundle_export_button',
            'caption_bundle_copy_summary',
            'caption_bundle_copy_entry_srt',
            'caption_bundle_copy_entry_vtt',
            'caption_bundle_copy_entry_ass',
          ];
          for (final k in keysToCheck) {
            final finder = find.byKey(ValueKey<String>(k));
            expect(finder, findsOneWidget, reason: 'Missing key $k');
            final rect = tester.getSize(finder);
            expect(
              rect.width >= EditingBayTokens.minTouch &&
                  rect.height >= EditingBayTokens.minTouch,
              isTrue,
              reason: '$k touch target $rect must be >= 48x48dp on $size',
            );
            final mergeCount = tester
                .widgetList<MergeSemantics>(
                  find.ancestor(
                    of: finder,
                    matching: find.byType(MergeSemantics),
                  ),
                )
                .length;
            expect(
              mergeCount,
              greaterThanOrEqualTo(1),
              reason: '$k must be wrapped in MergeSemantics',
            );
          }

          // Verify selected flag on format chip before/after toggle
          final srtChipFinder = find.byKey(
            const ValueKey<String>('caption_bundle_chip_srt'),
          );
          final semWidgets = tester.widgetList<Semantics>(
            find.ancestor(of: srtChipFinder, matching: find.byType(Semantics)),
          );
          expect(
            semWidgets.any(
              (s) =>
                  s.properties.button == true &&
                  s.properties.selected == true &&
                  s.properties.enabled == true,
            ),
            isTrue,
            reason: 'Selected SRT chip must expose button/selected/enabled',
          );
        }

        await tester.binding.setSurfaceSize(null);
        handle.dispose();
      },
    );

    testWidgets(
      'T3: copiedBadgeKey liveRegion, clipboard copy & 4-route timer-free reset',
      (WidgetTester tester) async {
        final handle = tester.ensureSemantics();

        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? lastClipboard;
        String? syncedSummary;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
              if (call.method == 'Clipboard.setData') {
                final args = call.arguments as Map<dynamic, dynamic>;
                lastClipboard = args['text'] as String?;
              }
              return null;
            });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarBundleExportStrip(
              document: _buildDoc(),
              fontPolicy: _readyFallbackPolicy(),
              onExportBundle: (_) {},
              onSummaryCopied: (text) => syncedSummary = text,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final copyFinder = find.byKey(
          const ValueKey<String>('caption_bundle_copy_summary'),
        );
        final copiedFinder = find.byKey(
          const ValueKey<String>('caption_bundle_copied_badge'),
        );

        // Copy -> shows liveRegion copiedBadgeKey
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(syncedSummary, isNotNull);
        expect(syncedSummary, contains('sidecarOnly=true'));
        expect(lastClipboard, equals(syncedSummary));
        expect(copiedFinder, findsOneWidget);
        expect(
          _hasLiveRegionAncestorOrSelf(tester, copiedFinder),
          isTrue,
          reason: 'copiedBadgeKey must expose Semantics(liveRegion: true)',
        );

        // Route 1: format chip toggle resets copiedBadgeKey without Timer
        await tester.tap(
          find.byKey(const ValueKey<String>('caption_bundle_chip_vtt')),
        );
        await tester.pumpAndSettle();
        expect(copiedFinder, findsNothing);

        // Re-copy -> Route 2: preview button resets copiedBadgeKey
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedFinder, findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('caption_bundle_preview_button')),
        );
        await tester.pumpAndSettle();
        expect(copiedFinder, findsNothing);

        // Re-copy -> Route 3: export button resets copiedBadgeKey
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedFinder, findsOneWidget);
        await tester.tap(
          find.byKey(const ValueKey<String>('caption_bundle_export_button')),
        );
        await tester.pumpAndSettle();
        expect(copiedFinder, findsNothing);

        // Re-copy -> Route 4: didUpdateWidget resets copiedBadgeKey
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(copiedFinder, findsOneWidget);
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarBundleExportStrip(
              document: _buildDoc(secondCueEdited: true),
              fontPolicy: _readyFallbackPolicy(),
              onExportBundle: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(copiedFinder, findsNothing);
        handle.dispose();
      },
    );

    testWidgets(
      'T4: per-format blocking isolation, onExportBundle callback & read-only ASS font audit with zero dialogs',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        doc.CaptionSidecarBundleResult? exported;
        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarBundleExportStrip(
              document: _buildDoc(),
              fontPolicy: _blockingAssPolicy(),
              onExportBundle: (b) => exported = b,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ASS 字体回退覆盖审计'), findsOneWidget);
        expect(find.text('部分就绪 2/3'), findsOneWidget);

        await tester.tap(
          find.byKey(const ValueKey<String>('caption_bundle_export_button')),
        );
        await tester.pumpAndSettle();

        expect(exported, isNotNull);
        expect(exported!.entries[doc.CaptionFormat.srt]?.export, isNotNull);
        expect(exported!.entries[doc.CaptionFormat.vtt]?.export, isNotNull);
        expect(exported!.blockingFormats, contains(doc.CaptionFormat.ass));
        expect(find.byType(Dialog), findsNothing);
      },
    );

    test(
      'T5: static Web-safe, redline, Clip.antiAlias, onSummaryCopied & 6 permanentHonestyLocks guard',
      () {
        final file = File('lib/caption_sidecar_bundle_export_strip.dart');
        expect(file.existsSync(), isTrue);
        final raw = file.readAsStringSync();
        final codeOnly = raw
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        // Web-safe & redline checks
        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_editor_ui/studio_editor_ui.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ]) {
          expect(
            codeOnly.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found in code: $forbidden',
          );
        }

        // Slice C29 public API & polish requirements
        expect(codeOnly, contains('permanentHonestyLocks'));
        expect(codeOnly, contains('onSummaryCopied'));
        expect(codeOnly, contains('statusBadgeKey'));
        expect(codeOnly, contains('copiedBadgeKey'));
        expect(codeOnly, contains('emptyFormatHintKey'));
        expect(codeOnly, contains('Clip.antiAlias'));
        expect(codeOnly, contains('liveRegion: true'));
        expect(codeOnly, contains('MergeSemantics'));

        for (final lock in const <String>[
          'sidecarOnly=true',
          'burnedIntoMp4=false',
          'burnedIntoPreview=false',
          'arbitraryAssLosslessClaimed=false',
          'previewExportConsistent=false',
          'silentOverwriteManualEdits=false',
        ]) {
          expect(codeOnly, contains(lock));
        }
      },
    );
  });
}
