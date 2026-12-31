import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_import_merge_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _buildProject({
  String projectId = 'proj-caption-c35',
  bool lockedTrack = false,
}) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: projectId,
                namespace: Namespace('studio', 'local', 'test'),
                title: 'C35 字幕合并测试工程',
              ).toJson(),
            ),
          )
          as Map<String, dynamic>;
  final seq = (raw['sequences'] as List).first as Map<String, dynamic>;
  final tracks = (seq['tracks'] as List).cast<Map<String, dynamic>>();
  String? capTrackId;
  for (final t in tracks) {
    if (t['kind'] == 'caption') {
      t['locked'] = lockedTrack;
      capTrackId = t['id'] as String;
      break;
    }
  }
  if (capTrackId == null) {
    capTrackId = 'track-cap-c35';
    tracks.add(<String, dynamic>{
      'id': capTrackId,
      'sequenceId': seq['id'],
      'kind': 'caption',
      'name': 'Captions',
      'locked': lockedTrack,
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
  raw['captions'] = <dynamic>[
    doc.CaptionCue(
      'cue-manual-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      '用户手改字幕',
      manualFields: const {'text'},
    ).toProjectJson(capTrackId),
    doc.CaptionCue(
      'cue-auto-1',
      doc.TimeRange(doc.Q.of(3), doc.Q.of(2)),
      '旧未锁定字幕',
    ).toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

const _sampleCleanSrt = '''1
00:00:06,000 --> 00:00:08,000
安全新增字幕
''';

const _sampleSrtWithManualOverlapAndNewCue = '''1
00:00:00,500 --> 00:00:01,500
冲突导入条目

2
00:00:06,000 --> 00:00:08,000
新增无重叠字幕
''';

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
  group('Slice C35: CaptionSidecarImportMergeStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material shell & 5 liveRegions',
      (tester) async {
        expect(
          CaptionSidecarImportMergeStrip.stripKey,
          const Key('caption-sidecar-import-merge-strip'),
        );
        expect(
          CaptionSidecarImportMergeStrip.statusBadgeKey,
          const Key('caption-merge-status-badge'),
        );
        expect(
          CaptionSidecarImportMergeStrip.separateFeaturesNoteKey,
          const Key('caption-merge-separate-features-note'),
        );
        expect(
          CaptionSidecarImportMergeStrip.sourceInputKey,
          const Key('caption-merge-source-input'),
        );
        expect(
          CaptionSidecarImportMergeStrip.runButtonKey,
          const Key('caption-merge-run-button'),
        );
        expect(
          CaptionSidecarImportMergeStrip.applyButtonKey,
          const Key('caption-merge-apply-button'),
        );
        expect(
          CaptionSidecarImportMergeStrip.clearButtonKey,
          const Key('caption-merge-clear-button'),
        );
        expect(
          CaptionSidecarImportMergeStrip.copySummaryButtonKey,
          const Key('caption-merge-copy-summary-button'),
        );
        expect(
          CaptionSidecarImportMergeStrip.copiedBadgeKey,
          const Key('caption-merge-copied-badge'),
        );
        expect(
          CaptionSidecarImportMergeStrip.planCardKey,
          const Key('caption-merge-plan-card'),
        );
        expect(
          CaptionSidecarImportMergeStrip.countImportedKey,
          const Key('caption-merge-count-imported'),
        );
        expect(
          CaptionSidecarImportMergeStrip.countPreservedKey,
          const Key('caption-merge-count-preserved'),
        );
        expect(
          CaptionSidecarImportMergeStrip.countSkippedKey,
          const Key('caption-merge-count-skipped'),
        );
        expect(
          CaptionSidecarImportMergeStrip.countDroppedKey,
          const Key('caption-merge-count-dropped'),
        );
        expect(
          CaptionSidecarImportMergeStrip.filterAllKey,
          const Key('caption-merge-filter-all'),
        );
        expect(
          CaptionSidecarImportMergeStrip.filterBlockingKey,
          const Key('caption-merge-filter-blocking'),
        );
        expect(
          CaptionSidecarImportMergeStrip.filterWarningsKey,
          const Key('caption-merge-filter-warnings'),
        );
        expect(
          CaptionSidecarImportMergeStrip.filterEmptyKey,
          const Key('caption-merge-filter-empty'),
        );
        expect(
          CaptionSidecarImportMergeStrip.blockingListKey,
          const Key('caption-merge-blocking-list'),
        );
        expect(
          CaptionSidecarImportMergeStrip.formatToggleKey(doc.CaptionFormat.srt),
          const Key('caption-merge-format-srt'),
        );
        expect(
          CaptionSidecarImportMergeStrip.formatToggleKey(doc.CaptionFormat.vtt),
          const Key('caption-merge-format-vtt'),
        );
        expect(
          CaptionSidecarImportMergeStrip.formatToggleKey(doc.CaptionFormat.ass),
          const Key('caption-merge-format-ass'),
        );
        expect(
          CaptionSidecarImportMergeStrip.modeToggleKey(
            doc.CaptionSidecarImportMergeMode.replaceUnlocked,
          ),
          const Key('caption-merge-mode-replaceUnlocked'),
        );
        expect(
          CaptionSidecarImportMergeStrip.modeToggleKey(
            doc.CaptionSidecarImportMergeMode.appendNonOverlapping,
          ),
          const Key('caption-merge-mode-appendNonOverlapping'),
        );
        expect(
          CaptionSidecarImportMergeStrip.modeToggleKey(
            doc.CaptionSidecarImportMergeMode.strictNonOverlapping,
          ),
          const Key('caption-merge-mode-strictNonOverlapping'),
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
            CaptionSidecarImportMergeStrip(
              document: _buildProject(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Outer Material shell uses Clip.antiAlias.
        final outerMaterials = find.ancestor(
          of: find.byKey(CaptionSidecarImportMergeStrip.stripKey),
          matching: find.byType(Material),
        );
        final hasAntiAliasShell = outerMaterials.evaluate().any((el) {
          final mat = el.widget as Material;
          return mat.type == MaterialType.transparency &&
              mat.clipBehavior == Clip.antiAlias;
        });
        expect(hasAntiAliasShell, isTrue);

        // liveRegion on statusBadgeKey & separateFeaturesNoteKey.
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(CaptionSidecarImportMergeStrip.statusBadgeKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(CaptionSidecarImportMergeStrip.separateFeaturesNoteKey),
          ),
          isTrue,
        );

        // Tap run with empty input to show _emptyHint & verify liveRegion.
        final runBtn = find.byKey(CaptionSidecarImportMergeStrip.runButtonKey);
        await tester.ensureVisible(runBtn);
        await tester.tap(runBtn);
        await tester.pumpAndSettle();
        final emptyHintFinder = find.text(
          '请先粘贴或传入 SRT / WebVTT / ASS 字幕边车文本。',
        );
        expect(emptyHintFinder, findsOneWidget);
        expect(_hasLiveRegionAncestor(tester, emptyHintFinder), isTrue);

        // Enter clean SRT, run plan, verify filterEmptyKey & copiedBadgeKey liveRegions.
        await tester.enterText(
          find.byKey(CaptionSidecarImportMergeStrip.sourceInputKey),
          _sampleCleanSrt,
        );
        await tester.tap(runBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(CaptionSidecarImportMergeStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(CaptionSidecarImportMergeStrip.filterEmptyKey),
          ),
          isTrue,
        );

        final copyBtn = find.byKey(
          CaptionSidecarImportMergeStrip.copySummaryButtonKey,
        );
        await tester.ensureVisible(copyBtn);
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();

        expect(copiedClipboard, isNotNull);
        expect(
          find.byKey(CaptionSidecarImportMergeStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegionAncestor(
            tester,
            find.byKey(CaptionSidecarImportMergeStrip.copiedBadgeKey),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'T2: format/mode toggles, action buttons (incl. disabled/enabled apply) & 3 issue filters expose MergeSemantics + button/enabled/selected & >=48x48dp',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapBay(
              CaptionSidecarImportMergeStrip(
                document: _buildProject(),
                initialText: _sampleSrtWithManualOverlapAndNewCue,
              ),
            ),
          );
          await tester.pumpAndSettle();

          final enabledKeys = <Key>[
            CaptionSidecarImportMergeStrip.formatToggleKey(
              doc.CaptionFormat.srt,
            ),
            CaptionSidecarImportMergeStrip.formatToggleKey(
              doc.CaptionFormat.vtt,
            ),
            CaptionSidecarImportMergeStrip.formatToggleKey(
              doc.CaptionFormat.ass,
            ),
            CaptionSidecarImportMergeStrip.modeToggleKey(
              doc.CaptionSidecarImportMergeMode.replaceUnlocked,
            ),
            CaptionSidecarImportMergeStrip.modeToggleKey(
              doc.CaptionSidecarImportMergeMode.appendNonOverlapping,
            ),
            CaptionSidecarImportMergeStrip.modeToggleKey(
              doc.CaptionSidecarImportMergeMode.strictNonOverlapping,
            ),
            CaptionSidecarImportMergeStrip.runButtonKey,
            CaptionSidecarImportMergeStrip.clearButtonKey,
            CaptionSidecarImportMergeStrip.copySummaryButtonKey,
            CaptionSidecarImportMergeStrip.filterAllKey,
            CaptionSidecarImportMergeStrip.filterBlockingKey,
            CaptionSidecarImportMergeStrip.filterWarningsKey,
          ];

          for (final key in enabledKeys) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            expect(
              find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
              findsWidgets,
            );
            final size = tester.getSize(finder);
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));
            final flags = tester.getSemantics(finder).flagsCollection;
            expect(flags.isButton, isTrue);
            expect(flags.isEnabled, ui.Tristate.isTrue);
          }

          // Apply button is disabled when onApplyMergePlan is null.
          final applyFinder = find.byKey(
            CaptionSidecarImportMergeStrip.applyButtonKey,
          );
          expect(
            find.ancestor(
              of: applyFinder,
              matching: find.byType(MergeSemantics),
            ),
            findsWidgets,
          );
          final disabledApplyFlags =
              tester.getSemantics(applyFinder).flagsCollection;
          expect(disabledApplyFlags.isButton, isTrue);
          expect(disabledApplyFlags.isEnabled, ui.Tristate.isFalse);

          // Selected states on SRT and filterAll.
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarImportMergeStrip.formatToggleKey(
                      doc.CaptionFormat.srt,
                    ),
                  ),
                )
                .flagsCollection
                .isSelected,
            ui.Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarImportMergeStrip.formatToggleKey(
                      doc.CaptionFormat.ass,
                    ),
                  ),
                )
                .flagsCollection
                .isSelected,
            ui.Tristate.isFalse,
          );

          // Pump again with onApplyMergePlan wired -> apply button becomes enabled.
          await tester.pumpWidget(
            _wrapBay(
              CaptionSidecarImportMergeStrip(
                document: _buildProject(),
                initialText: _sampleCleanSrt,
                onApplyMergePlan: (_) {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final enabledApplyFlags =
              tester.getSemantics(applyFinder).flagsCollection;
          expect(enabledApplyFlags.isButton, isTrue);
          expect(enabledApplyFlags.isEnabled, ui.Tristate.isTrue);
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: 7 permanentHonestyLocks, 4 honestyScopeNotes, deterministic summary idempotence, Clipboard + onSummaryCopied & timer-free reset',
      (tester) async {
        expect(
          CaptionSidecarImportMergeStrip.permanentHonestyLocks,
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
        expect(CaptionSidecarImportMergeStrip.honestyScopeNotes.length, 4);
        expect(
          CaptionSidecarImportMergeStrip.separateFeaturesNotice,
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

        await tester.pumpWidget(
          _wrapBay(
            CaptionSidecarImportMergeStrip(
              document: _buildProject(projectId: 'proj-c35-a'),
              initialText: _sampleCleanSrt,
              onSummaryCopied: callbackTexts.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final copyFinder = find.byKey(
          CaptionSidecarImportMergeStrip.copySummaryButtonKey,
        );
        await tester.ensureVisible(copyFinder);
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();

        expect(clipboardText, isNotNull);
        expect(callbackTexts, hasLength(1));
        expect(callbackTexts.single, equals(clipboardText));
        expect(
          find.byKey(CaptionSidecarImportMergeStrip.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(callbackTexts, hasLength(2));
        expect(callbackTexts[0], equals(callbackTexts[1]));
        for (final lock in CaptionSidecarImportMergeStrip.permanentHonestyLocks) {
          expect(callbackTexts[0], contains(lock));
        }

        // Reset via filter toggle.
        final filterWarningsFinder = find.byKey(
          CaptionSidecarImportMergeStrip.filterWarningsKey,
        );
        await tester.ensureVisible(filterWarningsFinder);
        await tester.tap(filterWarningsFinder);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionSidecarImportMergeStrip.copiedBadgeKey),
          findsNothing,
        );

        // Copy again, then reset via didUpdateWidget (document changed).
        await tester.ensureVisible(copyFinder);
        await tester.tap(copyFinder);
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionSidecarImportMergeStrip.copiedBadgeKey),
          findsOneWidget,
        );

        await tester.pumpWidget(
          _wrapBay(
            CaptionSidecarImportMergeStrip(
              document: _buildProject(projectId: 'proj-c35-b'),
              initialText: _sampleCleanSrt,
              onSummaryCopied: callbackTexts.add,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(CaptionSidecarImportMergeStrip.copiedBadgeKey),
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
              CaptionSidecarImportMergeStrip(
                document: _buildProject(),
                initialText: _sampleSrtWithManualOverlapAndNewCue,
                onApplyMergePlan: (_) {},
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
            tester
                .getSize(find.byKey(CaptionSidecarImportMergeStrip.runButtonKey))
                .height,
            greaterThanOrEqualTo(48),
          );
          expect(
            tester
                .getSize(
                  find.byKey(CaptionSidecarImportMergeStrip.applyButtonKey),
                )
                .height,
            greaterThanOrEqualTo(48),
          );
          expect(
            tester
                .getSize(
                  find.byKey(CaptionSidecarImportMergeStrip.copySummaryButtonKey),
                )
                .height,
            greaterThanOrEqualTo(48),
          );
        }
      },
    );

    test(
      'T5: static Web-safe, 4-import limit, redline, Clip.antiAlias, MergeSemantics & liveRegion guard',
      () {
        final source = File(
          'lib/caption_sidecar_import_merge_strip.dart',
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
