import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/caption_sidecar_roundtrip_audit_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

doc.ProjectDocument _docWithCues(List<doc.CaptionCue> cues) {
  final raw =
      jsonDecode(
            jsonEncode(
              doc.ProjectDocument.empty(
                projectId: 'proj-roundtrip-c31-1',
                namespace: Namespace('studio', 'local', 'test'),
                title: 'Slice C31 Roundtrip UI Test',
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
    capTrackId = 'track-cap-c31';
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
  var maxEnd = doc.Q.of(0);
  for (final cue in cues) {
    final end = cue.range.start + cue.range.duration;
    if (end.compareTo(maxEnd) > 0) {
      maxEnd = end;
    }
  }
  seq['duration'] = maxEnd.toJson();
  raw['captions'] = <dynamic>[
    for (final cue in cues) cue.toProjectJson(capTrackId),
  ];
  return doc.ProjectDocument.fromJson(raw);
}

doc.ProjectDocument _mixedExactAndDriftedDoc() {
  return _docWithCues([
    doc.CaptionCue(
      'cue-exact-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(1)),
      'Exact integer timing cue',
      manualFields: const {'text'},
    ),
    doc.CaptionCue(
      'cue-ntsc-drift-2',
      doc.TimeRange(doc.Q.of(60060, 30000), doc.Q.of(30031, 30000)),
      'Non-integer 29.97fps cue 字幕',
      manualFields: const {'text'},
    ),
  ]);
}

doc.ProjectDocument _exactOnlyDoc() {
  return _docWithCues([
    doc.CaptionCue(
      'cue-pure-exact-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(2)),
      'Pure integer second cue',
      manualFields: const {'text'},
    ),
  ]);
}

doc.ProjectDocument _overlappingDoc() {
  return _docWithCues([
    doc.CaptionCue(
      'cue-ov-1',
      doc.TimeRange(doc.Q.of(0), doc.Q.of(3)),
      'First overlapping cue',
    ),
    doc.CaptionCue(
      'cue-ov-2',
      doc.TimeRange(doc.Q.of(2), doc.Q.of(3)),
      'Second overlapping cue',
    ),
  ]);
}

Widget _wrapViewport(Widget child, Size size) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: size.width, child: child),
      ),
    ),
  );
}

bool _hasLiveRegionAncestor(WidgetTester tester, Finder finder) {
  final semanticsWidgets = tester.widgetList<Semantics>(
    find.ancestor(of: finder, matching: find.byType(Semantics)),
  );
  return semanticsWidgets.any((s) => s.properties.liveRegion == true);
}

void main() {
  group('Slice C31: CaptionSidecarRoundtripAuditStrip CapCut dark a11y & 6 honesty locks', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material shell & Semantics(liveRegion: true)',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapViewport(
              CaptionSidecarRoundtripAuditStrip(
                document: _mixedExactAndDriftedDoc(),
                initialFormat: doc.CaptionFormat.srt,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            CaptionSidecarRoundtripAuditStrip.statusBadgeKey,
            const Key('roundtrip-status-badge'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.copiedBadgeKey,
            const Key('roundtrip-copied-badge'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.rerunButtonKey,
            const Key('roundtrip-rerun-btn'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.copySummaryButtonKey,
            const Key('roundtrip-copy-summary-btn'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.filterAllKey,
            const Key('roundtrip-filter-all'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.filterDriftedKey,
            const Key('roundtrip-filter-drifted'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.filterExactKey,
            const Key('roundtrip-filter-exact'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.filterEmptyKey,
            const Key('roundtrip-filter-empty'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.formatChipKey(doc.CaptionFormat.srt),
            const Key('roundtrip-format-chip-srt'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.formatChipKey(doc.CaptionFormat.vtt),
            const Key('roundtrip-format-chip-vtt'),
          );
          expect(
            CaptionSidecarRoundtripAuditStrip.formatChipKey(doc.CaptionFormat.ass),
            const Key('roundtrip-format-chip-ass'),
          );

          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.statusBadgeKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.honestyNoticeKey),
            findsOneWidget,
          );
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.cueDiffItemKey('cue-exact-1')),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarRoundtripAuditStrip.statusBadgeKey),
            ),
            isTrue,
          );

          final outerMaterials = tester.widgetList<Material>(
            find.descendant(
              of: find.byType(CaptionSidecarRoundtripAuditStrip),
              matching: find.byType(Material),
            ),
          );
          expect(
            outerMaterials.any((m) => m.clipBehavior == Clip.antiAlias),
            isTrue,
          );

          // Check filterEmptyKey liveRegion on exact-only doc filtered to drifted
          await tester.pumpWidget(
            _wrapViewport(
              CaptionSidecarRoundtripAuditStrip(
                document: _exactOnlyDoc(),
                initialFormat: doc.CaptionFormat.srt,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(CaptionSidecarRoundtripAuditStrip.filterDriftedKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.filterEmptyKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarRoundtripAuditStrip.filterEmptyKey),
            ),
            isTrue,
          );

          // Check blockingIssuesKey liveRegion on overlapping doc
          await tester.pumpWidget(
            _wrapViewport(
              CaptionSidecarRoundtripAuditStrip(
                document: _overlappingDoc(),
                initialFormat: doc.CaptionFormat.srt,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.blockingIssuesKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarRoundtripAuditStrip.blockingIssuesKey),
            ),
            isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T2: format chips, filter chips & action buttons expose MergeSemantics + button/enabled/selected & >=48x48dp',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrapViewport(
              CaptionSidecarRoundtripAuditStrip(
                document: _mixedExactAndDriftedDoc(),
                initialFormat: doc.CaptionFormat.srt,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();

          final controlKeys = <Key>[
            CaptionSidecarRoundtripAuditStrip.formatChipKey(doc.CaptionFormat.srt),
            CaptionSidecarRoundtripAuditStrip.formatChipKey(doc.CaptionFormat.vtt),
            CaptionSidecarRoundtripAuditStrip.formatChipKey(doc.CaptionFormat.ass),
            CaptionSidecarRoundtripAuditStrip.rerunButtonKey,
            CaptionSidecarRoundtripAuditStrip.copySummaryButtonKey,
            CaptionSidecarRoundtripAuditStrip.filterAllKey,
            CaptionSidecarRoundtripAuditStrip.filterDriftedKey,
            CaptionSidecarRoundtripAuditStrip.filterExactKey,
          ];

          for (final key in controlKeys) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            final size = tester.getSize(finder);
            expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(
              find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
              findsAtLeastNWidgets(1),
            );
            final node = tester.getSemantics(finder);
            final data = node.getSemanticsData();
            expect(data.flagsCollection.isButton, isTrue);
            expect(data.flagsCollection.isEnabled, isNot(Tristate.isFalse));
          }

          // SRT selected initially, ASS not selected
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarRoundtripAuditStrip.formatChipKey(
                      doc.CaptionFormat.srt,
                    ),
                  ),
                )
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          await tester.tap(
            find.byKey(
              CaptionSidecarRoundtripAuditStrip.formatChipKey(
                doc.CaptionFormat.ass,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(
                    CaptionSidecarRoundtripAuditStrip.formatChipKey(
                      doc.CaptionFormat.ass,
                    ),
                  ),
                )
                .getSemanticsData()
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T3: 6 permanentHonestyLocks, zero-clock summary, onSummaryCopied & timer-free multi-route auto-reset',
      (tester) async {
        final handle = tester.ensureSemantics();
        String? clipboardText;
        String? callbackSummary;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
              clipboardText = args['text'] as String?;
            }
            return null;
          },
        );
        try {
          expect(
            CaptionSidecarRoundtripAuditStrip.permanentHonestyLocks,
            const <String, bool>{
              'burnedIntoMp4OrPreview': false,
              'claimsArbitraryAssLosslessRoundtrip': false,
              'hasAnyRealDeviceVerification': false,
              'sixPlatformVerified': false,
              'previewExportConsistent': false,
              'i023Closed': false,
            },
          );

          await tester.pumpWidget(
            _wrapViewport(
              CaptionSidecarRoundtripAuditStrip(
                document: _mixedExactAndDriftedDoc(),
                initialFormat: doc.CaptionFormat.srt,
                onSummaryCopied: (s) => callbackSummary = s,
              ),
              const Size(1280, 800),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(
            find.byKey(CaptionSidecarRoundtripAuditStrip.copySummaryButtonKey),
          );
          await tester.pumpAndSettle();

          expect(clipboardText, isNotNull);
          expect(callbackSummary, equals(clipboardText));
          for (final entry
              in CaptionSidecarRoundtripAuditStrip.permanentHonestyLocks.entries) {
            expect(clipboardText, contains('${entry.key}=${entry.value}'));
          }
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.copiedBadgeKey),
            findsOneWidget,
          );
          expect(
            _hasLiveRegionAncestor(
              tester,
              find.byKey(CaptionSidecarRoundtripAuditStrip.copiedBadgeKey),
            ),
            isTrue,
          );

          // Auto-reset on filter switch without Timer
          await tester.tap(
            find.byKey(CaptionSidecarRoundtripAuditStrip.filterDriftedKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.copiedBadgeKey),
            findsNothing,
          );

          // Copy again, auto-reset on rerun
          await tester.tap(
            find.byKey(CaptionSidecarRoundtripAuditStrip.copySummaryButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.copiedBadgeKey),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(CaptionSidecarRoundtripAuditStrip.rerunButtonKey),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(CaptionSidecarRoundtripAuditStrip.copiedBadgeKey),
            findsNothing,
          );
        } finally {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
          handle.dispose();
        }
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow & zero modal dialogs across 390x844, 768x1024 and 1280x800',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevHandler = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        try {
          for (final size in const <Size>[
            Size(390, 844),
            Size(768, 1024),
            Size(1280, 800),
          ]) {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1.0;
            await tester.pumpWidget(
              _wrapViewport(
                CaptionSidecarRoundtripAuditStrip(
                  document: _mixedExactAndDriftedDoc(),
                  initialFormat: doc.CaptionFormat.ass,
                ),
                size,
              ),
            );
            await tester.pumpAndSettle();
            expect(find.byType(AlertDialog), findsNothing);
            expect(find.byType(SimpleDialog), findsNothing);
          }
          expect(errors, isEmpty);
        } finally {
          FlutterError.onError = prevHandler;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        }
      },
    );

    test(
      'T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics & 6 permanentHonestyLocks guard',
      () {
        final source = File(
          'lib/caption_sidecar_roundtrip_audit_strip.dart',
        ).readAsStringSync();
        expect(source, isNot(contains('dart:io')));
        expect(source, isNot(contains('dart:ffi')));
        expect(source, isNot(contains('dart:isolate')));
        expect(source, isNot(contains('dart:html')));
        expect(source, isNot(contains('package:flutter/material.dart')));
        expect(source, isNot(contains('package:studio_sdk/studio_sdk.dart')));
        expect(source, isNot(contains('Color(0x')));
        expect(source, isNot(contains('DateTime.now')));
        expect(source, isNot(contains('Timer.')));
        expect(source, isNot(contains('showDialog')));
        expect(source, isNot(contains('AlertDialog')));
        expect(source, isNot(contains('showModalBottomSheet')));
        expect(source, contains('Clip.antiAlias'));
        expect(source, contains('MergeSemantics'));
        expect(source, contains('liveRegion: true'));
        expect(source, contains('permanentHonestyLocks'));
      },
    );
  });
}
