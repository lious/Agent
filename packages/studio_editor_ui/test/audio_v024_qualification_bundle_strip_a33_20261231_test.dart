import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

V024SliceEvidenceRecord _makeRecord({
  required String sliceId,
  required bool passed,
  String evidenceSha256 = 'a1b2c3d4e5f60718293a4b5c6d7e8f90',
}) {
  return V024SliceEvidenceRecord(
    sliceId: sliceId,
    schema: 'studio.audio.v024${sliceId.toUpperCase()}.v1',
    passed: passed,
    verifiedOnLinuxCpuOnly: true,
    defaultExportUsesLimiter: false,
    v024OfficialGateFlipped: false,
    evidenceSha256: evidenceSha256,
  );
}

List<V024SliceEvidenceRecord> _allPassRecords() => <V024SliceEvidenceRecord>[
      _makeRecord(
        sliceId: 'slice1',
        passed: true,
        evidenceSha256: '1111111111111111aaaaaaaaaaaaaaaa',
      ),
      _makeRecord(
        sliceId: 'slice2',
        passed: true,
        evidenceSha256: '2222222222222222bbbbbbbbbbbbbbbb',
      ),
      _makeRecord(
        sliceId: 'slice3',
        passed: true,
        evidenceSha256: '3333333333333333cccccccccccccccc',
      ),
      _makeRecord(
        sliceId: 'slice4',
        passed: true,
        evidenceSha256: '4444444444444444dddddddddddddddd',
      ),
    ];

List<V024SliceEvidenceRecord> _partialRecords() => <V024SliceEvidenceRecord>[
      _makeRecord(
        sliceId: 'slice1',
        passed: true,
        evidenceSha256: '1111111111111111aaaaaaaaaaaaaaaa',
      ),
      _makeRecord(
        sliceId: 'slice2',
        passed: false,
        evidenceSha256: '2222222222222222bbbbbbbbbbbbbbbb',
      ),
    ];

List<V024SliceEvidenceRecord> _invalidRecords() => <V024SliceEvidenceRecord>[
      _makeRecord(
        sliceId: 'slice1',
        passed: true,
        evidenceSha256: '',
      ),
    ];

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

bool _hasLiveRegion(WidgetTester tester, Finder target) {
  final ancestors = find.ancestor(of: target, matching: find.byType(Semantics));
  for (final element in ancestors.evaluate()) {
    final widget = element.widget as Semantics;
    if (widget.properties.liveRegion == true) {
      return true;
    }
  }
  final self = target.evaluate().first.widget;
  if (self is Semantics && self.properties.liveRegion == true) {
    return true;
  }
  return false;
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice A33: AudioV024QualificationBundleStrip CapCut dark a11y polish', () {
    testWidgets(
      'T1: static public Keys, legacy Keys, anti-aliased Material shell & 5 liveRegions',
      (tester) async {
        expect(
          AudioV024QualificationBundleStrip.stripKey,
          const Key('v024_bundle_strip_root'),
        );
        expect(
          AudioV024QualificationBundleStrip.statusBadgeKey,
          const Key('a18-v024-bundle-status-badge'),
        );
        expect(
          AudioV024QualificationBundleStrip.copiedBadgeKey,
          const Key('a18-v024-copied-badge'),
        );
        expect(
          AudioV024QualificationBundleStrip.reevaluateButtonKey,
          const Key('v024_bundle_reevaluate_button'),
        );
        expect(
          AudioV024QualificationBundleStrip.copySummaryButtonKey,
          const Key('a18-v024-copy-summary'),
        );
        expect(
          AudioV024QualificationBundleStrip.honestyBannerKey,
          const Key('v024_bundle_honesty_banner'),
        );
        expect(
          AudioV024QualificationBundleStrip.errorBlockKey,
          const Key('v024_bundle_error_block'),
        );
        expect(
          AudioV024QualificationBundleStrip.filterAllKey,
          const Key('a18-v024-filter-all'),
        );
        expect(
          AudioV024QualificationBundleStrip.filterPassedKey,
          const Key('a18-v024-filter-passed'),
        );
        expect(
          AudioV024QualificationBundleStrip.filterPendingKey,
          const Key('a18-v024-filter-pending'),
        );
        expect(
          AudioV024QualificationBundleStrip.filterEmptyKey,
          const Key('a18-v024-filter-empty'),
        );

        await tester.pumpWidget(
          _wrap(AudioV024QualificationBundleStrip(records: _allPassRecords())),
        );
        await tester.pumpAndSettle();

        expect(
          find.ancestor(
            of: find.byKey(AudioV024QualificationBundleStrip.stripKey),
            matching: find.byWidgetPredicate(
              (w) => w is Material && w.clipBehavior == Clip.antiAlias,
            ),
          ),
          findsWidgets,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024QualificationBundleStrip.statusBadgeKey),
          ),
          isTrue,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024QualificationBundleStrip.honestyBannerKey),
          ),
          isTrue,
        );

        await _tapVisible(tester, 
          find.byKey(AudioV024QualificationBundleStrip.filterPendingKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioV024QualificationBundleStrip.filterEmptyKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024QualificationBundleStrip.filterEmptyKey),
          ),
          isTrue,
        );

        await tester.pumpWidget(
          _wrap(AudioV024QualificationBundleStrip(records: _invalidRecords())),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioV024QualificationBundleStrip.errorBlockKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024QualificationBundleStrip.errorBlockKey),
          ),
          isTrue,
        );
      },
    );

    testWidgets(
      'T2: reevaluate/copy buttons & 3 filter chips expose MergeSemantics + button/enabled/selected',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(AudioV024QualificationBundleStrip(records: _partialRecords())),
          );
          await tester.pumpAndSettle();

          for (final key in [
            AudioV024QualificationBundleStrip.reevaluateButtonKey,
            AudioV024QualificationBundleStrip.copySummaryButtonKey,
            AudioV024QualificationBundleStrip.filterAllKey,
            AudioV024QualificationBundleStrip.filterPassedKey,
            AudioV024QualificationBundleStrip.filterPendingKey,
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget);
            expect(
              find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
              findsWidgets,
            );
            final node = tester.getSemantics(finder);
            expect(node.flagsCollection.isButton, isTrue);
            expect(node.flagsCollection.isEnabled, Tristate.isTrue);
          }

          expect(
            tester
                .getSemantics(
                  find.byKey(AudioV024QualificationBundleStrip.filterAllKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isTrue,
          );
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioV024QualificationBundleStrip.filterPassedKey),
                )
                .flagsCollection
                .isSelected,
            Tristate.isFalse,
          );

          await _tapVisible(tester, 
            find.byKey(AudioV024QualificationBundleStrip.filterPassedKey),
          );
          await tester.pumpAndSettle();
          expect(
            tester
                .getSemantics(
                  find.byKey(AudioV024QualificationBundleStrip.filterPassedKey),
                )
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
      'T3: zero-clock summary, 5 permanentHonestyLocks, Clipboard + onSummaryCopied & timer-free reset',
      (tester) async {
        String? copiedClipboard;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedClipboard = args['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        var callbackCount = 0;
        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: _partialRecords(),
              onSummaryCopied: () => callbackCount++,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(AudioV024QualificationBundleStrip.permanentHonestyLocks.length, 5);
        await _tapVisible(tester, 
          find.byKey(AudioV024QualificationBundleStrip.copySummaryButtonKey),
        );
        await tester.pumpAndSettle();

        expect(callbackCount, 1);
        expect(copiedClipboard, isNotNull);
        for (final lock
            in AudioV024QualificationBundleStrip.permanentHonestyLocks) {
          expect(copiedClipboard, contains(lock));
        }
        expect(
          find.byKey(AudioV024QualificationBundleStrip.copiedBadgeKey),
          findsOneWidget,
        );
        expect(
          _hasLiveRegion(
            tester,
            find.byKey(AudioV024QualificationBundleStrip.copiedBadgeKey),
          ),
          isTrue,
        );

        await _tapVisible(tester, 
          find.byKey(AudioV024QualificationBundleStrip.filterPendingKey),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(AudioV024QualificationBundleStrip.copiedBadgeKey),
          findsNothing,
        );
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow, zero dialogs & >=48x48dp touch',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        for (final size in viewports) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrap(AudioV024QualificationBundleStrip(records: _partialRecords())),
          );
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(Dialog), findsNothing);

          for (final key in [
            AudioV024QualificationBundleStrip.reevaluateButtonKey,
            AudioV024QualificationBundleStrip.copySummaryButtonKey,
            AudioV024QualificationBundleStrip.filterAllKey,
            AudioV024QualificationBundleStrip.filterPassedKey,
            AudioV024QualificationBundleStrip.filterPendingKey,
          ]) {
            final box = tester.getSize(find.byKey(key));
            expect(box.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(box.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
      },
    );

    test('T5: static Web-safe, redline, Clip.antiAlias, MergeSemantics & 5 honesty locks guard', () {
      final src = File('lib/audio_v024_qualification_bundle_strip.dart')
          .readAsStringSync();
      for (final forbidden in [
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
        expect(src, isNot(contains(forbidden)));
      }
      expect(src, contains('Clip.antiAlias'));
      expect(src, contains('MergeSemantics'));
      expect(src, contains('liveRegion: true'));
      expect(src, contains('permanentHonestyLocks'));
      expect(src, contains('defaultExportUsesLimiter == false'));
      expect(src, contains('v024OfficialGateFlipped == false'));
    });
  });
}
