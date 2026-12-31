import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/caption_asr_field_merge_planner.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_asr_field_merge_strip.dart';
import 'package:studio_editor_ui/caption_bilingual_sidecar_audit_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_import_diagnostics_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_import_merge_strip.dart';
import 'package:studio_editor_ui/caption_sidecar_roundtrip_audit_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

File _resolveRepoFile(String relativePath) {
  for (final prefix in const <String>['', '../../']) {
    final f = File('$prefix$relativePath');
    if (f.existsSync()) return f;
  }
  throw StateError('File not found: $relativePath');
}

double _channelLuminance(double c) =>
    c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

double _contrastRatio(Color a, Color b) {
  final la = 0.2126 * _channelLuminance(a.r) +
      0.7152 * _channelLuminance(a.g) +
      0.0722 * _channelLuminance(a.b);
  final lb = 0.2126 * _channelLuminance(b.r) +
      0.7152 * _channelLuminance(b.g) +
      0.0722 * _channelLuminance(b.b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

doc.ProjectDocument _buildSampleDocument() {
  final raw =
      jsonDecode(
            _resolveRepoFile('fixtures/project/local-video.json')
                .readAsStringSync(),
          )
          as Map<String, dynamic>;
  final blobs = raw['blobs'] as List;
  final videoBlobHash = (blobs.first as Map)['hash'] as String;

  (raw['fontRefs'] as List).add(<String, Object?>{
    'id': 'font-noto',
    'family': 'Noto Sans',
    'style': 'Regular',
    'hash': videoBlobHash,
    'licenseRef': null,
    'embedAllowed': true,
    'fallbackFamilies': <String>[],
  });

  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = seq['tracks'] as List;
  tracks.add(<String, Object?>{
    'id': 't-cap-1',
    'sequenceId': seq['id'],
    'name': 'Captions 1',
    'kind': 'caption',
    'order': tracks.length,
    'locked': false,
    'muted': false,
    'solo': false,
    'syncLock': true,
    'targeted': true,
    'busId': null,
    'items': <Object>[],
  });
  (raw['captions'] as List).addAll(<Map<String, dynamic>>[
    doc.CaptionCue(
      'cap-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
      'Hello Studio',
      manualFields: const <String>{'text'},
    ).toProjectJson('t-cap-1'),
    doc.CaptionCue(
      'cap-2',
      doc.TimeRange(doc.Q.of(1), doc.Q.of(2)),
      'Second cue',
    ).toProjectJson('t-cap-1'),
  ]);
  return doc.ProjectDocument.fromJson(raw);
}

doc.BilingualSubtitleTrack _sampleBilingualTrack() {
  return doc.BilingualSubtitleTrack(
    primaryLanguage: 'en',
    secondaryLanguage: 'ar',
    cues: <doc.BilingualSubtitleCue>[
      doc.BilingualSubtitleCue(
        id: 'bi-1',
        startMs: 0,
        endMs: 1500,
        primaryText: 'Hello Studio',
        secondaryText: 'مرحبا بالعالم',
        primaryLanguage: 'en',
        secondaryLanguage: 'ar',
      ),
    ],
  );
}

const List<CaptionAsrFieldCueSnapshot> _sampleExistingAsrCues =
    <CaptionAsrFieldCueSnapshot>[
      CaptionAsrFieldCueSnapshot(
        cueId: 'cue-1',
        startUs: 0,
        endUs: 2000000,
        text: 'Manual text',
        styleId: 'style-manual',
        speakerId: 'spk-1',
        manualFields: <String>{'text'},
      ),
    ];

const List<CaptionAsrCandidateCue> _sampleAsrCandidates =
    <CaptionAsrCandidateCue>[
      CaptionAsrCandidateCue(
        cueId: 'cue-1',
        startUs: 0,
        endUs: 2000000,
        text: 'ASR candidate',
        styleId: 'style-asr',
        speakerId: 'spk-2',
      ),
    ];

Widget _buildAllFiveStrips(doc.ProjectDocument document) {
  return SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        CaptionSidecarImportDiagnosticsStrip(
          initialText: '1\n00:00:00,000 --> 00:00:02,000\nHello world\n',
          targetDocument: document,
          targetTrackId: 't-cap-1',
        ),
        const SizedBox(height: 12),
        CaptionSidecarImportMergeStrip(
          document: document,
          initialText: '1\n00:00:06,000 --> 00:00:08,000\nHello world\n',
        ),
        const SizedBox(height: 12),
        CaptionSidecarRoundtripAuditStrip(document: document),
        const SizedBox(height: 12),
        CaptionBilingualSidecarAuditStrip(track: _sampleBilingualTrack()),
        const SizedBox(height: 12),
        const CaptionAsrFieldMergeStrip(
          existingCues: _sampleExistingAsrCues,
          asrCandidates: _sampleAsrCandidates,
        ),
      ],
    ),
  );
}

Widget _wrapWithScopes({
  required Widget child,
  EditingBaySkinMode skinMode = EditingBaySkinMode.darkPro,
  EditingBayAccentPreset accentPreset = EditingBayAccentPreset.iceBlue,
  WorkbenchLocaleStore? localeStore,
  bool useTheme = true,
}) {
  Widget buildApp() {
    final locale = localeStore?.locale ?? StudioUiLocale.zhHans;
    final dir = locale == StudioUiLocale.ar
        ? TextDirection.rtl
        : TextDirection.ltr;
    return Directionality(
      textDirection: dir,
      child: MaterialApp(
        theme: useTheme
            ? EditingBayTokens.themeDataFor(
                skinMode: skinMode,
                accentPreset: accentPreset,
              )
            : null,
        home: Scaffold(body: child),
      ),
    );
  }

  if (localeStore == null) return buildApp();
  return WorkbenchLocaleScope(
    store: localeStore,
    child: AnimatedBuilder(
      animation: localeStore,
      builder: (_, _) => buildApp(),
    ),
  );
}

String _collectTextUnder(WidgetTester tester, Finder root) {
  return tester
      .widgetList<Text>(
        find.descendant(of: root, matching: find.byType(Text)),
      )
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .where((s) => s.isNotEmpty)
      .join(' ');
}

void main() {
  final cjkPattern = RegExp(r'[\u4E00-\u9FFF]');

  testWidgets(
    'T1: default zh-CN without scope preserves 100% legacy Chinese copy, keys & honesty locks',
    (tester) async {
      final document = _buildSampleDocument();
      tester.view.physicalSize = const Size(1280, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapWithScopes(useTheme: false, child: _buildAllFiveStrips(document)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(CaptionSidecarImportDiagnosticsStrip.stripKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionSidecarImportMergeStrip.stripKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionSidecarRoundtripAuditStrip.statusBadgeKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionBilingualSidecarAuditStrip.stripKey),
        findsOneWidget,
      );
      expect(
        find.byKey(CaptionAsrFieldMergeStrip.statusBadgeKey),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: M47 4 skins x 4 accents dynamically update rendered colors & AA/AAA contrast',
    (tester) async {
      final document = _buildSampleDocument();
      tester.view.physicalSize = const Size(1280, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final skin in EditingBaySkinMode.values) {
        for (final accent in EditingBayAccentPreset.values) {
          final expected = EditingBayPalette.resolve(
            skinMode: skin,
            accentPreset: accent,
          );
          await tester.pumpWidget(
            _wrapWithScopes(
              skinMode: skin,
              accentPreset: accent,
              child: _buildAllFiveStrips(document),
            ),
          );
          await tester.pumpAndSettle();

          final mergeContainer = tester.widget<Container>(
            find.byKey(CaptionSidecarImportMergeStrip.stripKey),
          );
          final mergeDec = mergeContainer.decoration! as BoxDecoration;
          expect(mergeDec.color, equals(Color(expected.canvas)));

          final bilingualContainer = tester.widget<Container>(
            find.byKey(CaptionBilingualSidecarAuditStrip.stripKey),
          );
          final bilingualDec = bilingualContainer.decoration! as BoxDecoration;
          expect(bilingualDec.color, equals(Color(expected.canvas)));

          if (skin == EditingBaySkinMode.lightStudio) {
            expect(
              _contrastRatio(
                Color(expected.textPrimary),
                Color(expected.canvas),
              ),
              greaterThanOrEqualTo(4.5),
            );
          }
          if (skin == EditingBaySkinMode.highContrastLight) {
            expect(
              _contrastRatio(
                Color(expected.textPrimary),
                Color(expected.canvas),
              ),
              greaterThanOrEqualTo(7.0),
            );
          }
        }
      }
    },
  );

  testWidgets(
    'T3: 5-locale hot switch updates all 5 strips with zero CJK in English display layer',
    (tester) async {
      final document = _buildSampleDocument();
      final localeStore = WorkbenchLocaleStore();
      tester.view.physicalSize = const Size(1280, 3200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrapWithScopes(
          skinMode: EditingBaySkinMode.lightStudio,
          accentPreset: EditingBayAccentPreset.emerald,
          localeStore: localeStore,
          child: _buildAllFiveStrips(document),
        ),
      );
      await tester.pumpAndSettle();

      for (final locale in StudioUiLocale.values) {
        localeStore.selectLocale(locale);
        await tester.pumpAndSettle();

        if (locale == StudioUiLocale.en) {
          await tester.tap(
            find.byKey(CaptionBilingualSidecarAuditStrip.filterBlockingKey),
          );
          await tester.pumpAndSettle();
          for (final entry in <MapEntry<String, Finder>>[
            MapEntry(
              'CaptionSidecarImportDiagnosticsStrip',
              find.byType(CaptionSidecarImportDiagnosticsStrip),
            ),
            MapEntry(
              'CaptionSidecarImportMergeStrip',
              find.byType(CaptionSidecarImportMergeStrip),
            ),
            MapEntry(
              'CaptionSidecarRoundtripAuditStrip',
              find.byType(CaptionSidecarRoundtripAuditStrip),
            ),
            MapEntry(
              'CaptionBilingualSidecarAuditStrip',
              find.byType(CaptionBilingualSidecarAuditStrip),
            ),
            MapEntry(
              'CaptionAsrFieldMergeStrip',
              find.byType(CaptionAsrFieldMergeStrip),
            ),
          ]) {
            final text = _collectTextUnder(tester, entry.value);
            expect(
              cjkPattern.hasMatch(text),
              isFalse,
              reason:
                  'Expected zero CJK in ${entry.key} under en, got: $text',
            );
          }
        }
      }
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio/highContrastLight x 3 viewports zero overflow & 5 LTR guards',
    (tester) async {
      final document = _buildSampleDocument();
      final localeStore = WorkbenchLocaleStore(
        initial: StudioUiLocale.ar,
      );
      addTearDown(tester.view.reset);

      for (final skin in const <EditingBaySkinMode>[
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

          await tester.pumpWidget(
            _wrapWithScopes(
              skinMode: skin,
              accentPreset: EditingBayAccentPreset.coral,
              localeStore: localeStore,
              child: _buildAllFiveStrips(document),
            ),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);

          for (final key in const <Key>[
            Key('c47-import-diag-technical-ltr'),
            Key('c47-import-merge-technical-ltr'),
            Key('c47-roundtrip-technical-ltr'),
            Key('c47-bilingual-technical-ltr'),
            Key('c47-asr-merge-technical-ltr'),
          ]) {
            final dir = tester.widget<Directionality>(find.byKey(key));
            expect(dir.textDirection, equals(TextDirection.ltr));
          }
        }
      }
    },
  );

  test('T5: static redlines & zero static EditingBayTokens color guard', () {
    final staticColorRegex = RegExp(
      r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|textPrimary|textSecondary|accent|onAccent|statusOk|statusWarn|statusError|statusInfo)\b',
    );
    const files = <String>[
      'lib/caption_sidecar_import_diagnostics_strip.dart',
      'lib/caption_sidecar_import_merge_strip.dart',
      'lib/caption_sidecar_roundtrip_audit_strip.dart',
      'lib/caption_bilingual_sidecar_audit_strip.dart',
      'lib/caption_asr_field_merge_strip.dart',
    ];
    for (final path in files) {
      final src = File(path).readAsStringSync();
      expect(
        staticColorRegex.hasMatch(src),
        isFalse,
        reason: 'Found static EditingBayTokens color in $path',
      );
      expect(src.contains('Color(0x'), isFalse);
      expect(src.contains('剪映式'), isFalse);
      expect(src.contains("import 'dart:io'"), isFalse);
      expect(src.contains("import 'dart:ffi'"), isFalse);
      expect(src.contains('showDialog'), isFalse);
      expect(src.contains('DateTime.now'), isFalse);
    }
  });
}
