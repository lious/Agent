import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_bundle_export_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _buildDoc({bool overlapping = false}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-caption-c14',
                namespace: Namespace('studio', 'local', 'test'),
                title: 'Slice C14 多格式字幕边车打包测试工程',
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
    capTrackId = 'track-cap-c14';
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
  final cues = overlapping
      ? <doc.CaptionCue>[
          doc.CaptionCue(
            'c1',
            doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
            'Hello 你好 مرحبا 😊',
          ),
          doc.CaptionCue(
            'c2',
            doc.TimeRange(doc.Q.of(2), doc.Q.of(3)),
            'Overlap cue',
          ),
        ]
      : <doc.CaptionCue>[
          doc.CaptionCue(
            'c1',
            doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
            'Hello 你好 مرحبا 😊',
          ),
          doc.CaptionCue(
            'c2',
            doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
            'Second cue line',
          ),
        ];
  raw['captions'] = [for (final cue in cues) cue.toProjectJson(capTrackId)];
  return doc.ProjectDocument.fromJson(raw);
}

doc.AssFontLayoutPolicy _fallbackPolicy() {
  return doc.AssFontLayoutPolicy(
    requestedFontFamily: 'BrandSansPro',
    availableFontFamilies: const <String>{'NotoSansMulti'},
    fallbackFontFamilies: const <String>['NotoSansMulti'],
    scriptCoverage: const <String, Set<String>>{
      'NotoSansMulti': <String>{'Latn', 'Han', 'Arab', 'Zsye'},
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

void main() {
  String? lastClipboardText;

  setUp(() {
    lastClipboardText = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<dynamic, dynamic>?;
        lastClipboardText = args?['text'] as String?;
        return null;
      }
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': lastClipboardText};
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets(
    'T1: status badge tracks ready/partial/empty states and per-format copy is fail-closed',
    (WidgetTester tester) async {
      // Partial ready: fontPolicy == null blocks ASS only, SRT & WebVTT ready.
      await tester.pumpWidget(
        _wrapViewport(
          CaptionSidecarBundleExportStrip(
            document: _buildDoc(),
            fontPolicy: null,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badgeFinder = find.byKey(
        const ValueKey<String>('caption_bundle_status_badge'),
      );
      expect(badgeFinder, findsOneWidget);
      expect(
        find.descendant(of: badgeFinder, matching: find.text('部分就绪 2/3')),
        findsOneWidget,
      );

      // Blocked ASS copy button must be strictly disabled (onPressed == null).
      final assCopyFinder = find.byKey(
        const ValueKey<String>('caption_bundle_copy_entry_ass'),
      );
      expect(assCopyFinder, findsOneWidget);
      final assButton = tester.widget<OutlinedButton>(
        find.descendant(of: assCopyFinder, matching: find.byType(OutlinedButton)),
      );
      expect(assButton.onPressed, isNull);

      // Ready SRT copy button >=48x48dp copies exact sidecar text and shows receipt.
      final srtCopyFinder = find.byKey(
        const ValueKey<String>('caption_bundle_copy_entry_srt'),
      );
      expect(srtCopyFinder, findsOneWidget);
      final srtSize = tester.getSize(srtCopyFinder);
      expect(srtSize.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      expect(srtSize.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));

      await tester.tap(srtCopyFinder);
      await tester.pumpAndSettle();

      expect(lastClipboardText, isNotNull);
      expect(lastClipboardText, contains('Hello 你好 مرحبا 😊'));
      expect(
        find.byKey(const ValueKey<String>('caption_bundle_copied_badge')),
        findsOneWidget,
      );
      expect(find.byType(AlertDialog), findsNothing);

      // Unselect all 3 formats -> status badge shows 未选格式 & receipt resets.
      for (final fmt in const ['srt', 'vtt', 'ass']) {
        await tester.tap(find.byKey(ValueKey<String>('caption_bundle_chip_$fmt')));
        await tester.pumpAndSettle();
      }
      expect(
        find.descendant(of: badgeFinder, matching: find.text('未选格式')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('caption_bundle_copied_badge')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'T2: format chips and action buttons honor >=48x48dp touch targets and full-ready badge',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrapViewport(
          CaptionSidecarBundleExportStrip(
            document: _buildDoc(),
            fontPolicy: _fallbackPolicy(),
            onExportBundle: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      final badgeFinder = find.byKey(
        const ValueKey<String>('caption_bundle_status_badge'),
      );
      expect(
        find.descendant(of: badgeFinder, matching: find.text('全就绪 3/3')),
        findsOneWidget,
      );

      for (final keyName in const <String>[
        'caption_bundle_chip_srt',
        'caption_bundle_chip_vtt',
        'caption_bundle_chip_ass',
        'caption_bundle_preview_button',
        'caption_bundle_export_button',
        'caption_bundle_copy_summary',
      ]) {
        final f = find.byKey(ValueKey<String>(keyName));
        expect(f, findsOneWidget, reason: 'Missing $keyName');
        final s = tester.getSize(f);
        expect(s.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
        expect(s.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
      }

      // All-blocked overlap case -> 全部阻断 0/3.
      await tester.pumpWidget(
        _wrapViewport(
          CaptionSidecarBundleExportStrip(
            document: _buildDoc(overlapping: true),
            fontPolicy: _fallbackPolicy(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: badgeFinder, matching: find.text('全部阻断 0/3')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'T3: deterministic bundle summary copy contains honesty locks and auto-resets receipt',
    (WidgetTester tester) async {
      final document = _buildDoc();
      final policy = _fallbackPolicy();
      final bundle = doc.exportCaptionSidecarBundle(
        document,
        const <doc.CaptionFormat>{
          doc.CaptionFormat.srt,
          doc.CaptionFormat.vtt,
          doc.CaptionFormat.ass,
        },
        fontPolicy: policy,
      );

      final summary1 = CaptionSidecarBundleExportStrip
          .buildDeterministicBundleSummaryText(bundle);
      final summary2 = CaptionSidecarBundleExportStrip
          .buildDeterministicBundleSummaryText(bundle);
      expect(summary1, equals(summary2));
      expect(summary1, contains('schema=studio.captionSidecarBundle.v1'));
      expect(summary1, contains('allReady=true'));
      expect(summary1, contains('assResolved=NotoSansMulti'));
      expect(summary1, contains('sidecarOnly=true'));
      expect(summary1, contains('burnedIntoMp4=false'));
      expect(summary1, contains('burnedIntoPreview=false'));
      expect(summary1, contains('arbitraryAssLosslessClaimed=false'));
      expect(summary1, contains('previewExportConsistent=false'));
      expect(summary1, contains('silentOverwriteManualEdits=false'));

      await tester.pumpWidget(
        _wrapViewport(
          CaptionSidecarBundleExportStrip(
            document: document,
            fontPolicy: policy,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('caption_bundle_copy_summary')),
      );
      await tester.pumpAndSettle();
      expect(lastClipboardText, equals(summary1));
      expect(
        find.byKey(const ValueKey<String>('caption_bundle_copied_badge')),
        findsOneWidget,
      );

      // Tapping preview recompute auto-resets receipt badge.
      await tester.tap(
        find.byKey(const ValueKey<String>('caption_bundle_preview_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('caption_bundle_copied_badge')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'T4: three viewports (1280x800, 390x844, 844x390) zero overflow and permanent non-burn banner',
    (WidgetTester tester) async {
      for (final size in const <Size>[
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          _wrapViewport(
            CaptionSidecarBundleExportStrip(
              document: _buildDoc(),
              fontPolicy: _fallbackPolicy(),
              onExportBundle: (_) {},
            ),
            width: size.width,
            height: size.height,
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.textContaining('仅导出独立字幕边车文件，绝不烧录字幕进 MP4 或预览帧。'),
          findsOneWidget,
        );
        expect(find.byType(AlertDialog), findsNothing);
      }
    },
  );

  test('T5: static Web-safe and UI redline guard on caption_sidecar_bundle_export_strip.dart', () {
    final source = File('lib/caption_sidecar_bundle_export_strip.dart').readAsStringSync();
    final codeOnly = source
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');

    for (final forbidden in const <String>[
      'dart:io',
      'dart:ffi',
      'dart:isolate',
      'dart:html',
      'package:flutter/material.dart',
      'Color(0x',
      'showDialog(',
      'AlertDialog',
      'showModalBottomSheet',
      'Timer.',
      'DateTime.now',
      'CaptionStore',
    ]) {
      expect(codeOnly.contains(forbidden), isFalse, reason: 'Forbidden token: $forbidden');
    }
    expect(source, contains('buildDeterministicBundleSummaryText'));
    expect(source, contains('sidecarOnly=true'));
    expect(source, contains('burnedIntoMp4=false'));
    expect(source, contains('burnedIntoPreview=false'));
    expect(source, contains('arbitraryAssLosslessClaimed=false'));
    expect(source, contains('previewExportConsistent=false'));
    expect(source, contains('silentOverwriteManualEdits=false'));
  });
}
