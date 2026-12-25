import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';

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

List<V024SliceEvidenceRecord> _mixedRecords() => <V024SliceEvidenceRecord>[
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
        passed: false,
        evidenceSha256: '3333333333333333cccccccccccccccc',
      ),
    ];

List<V024SliceEvidenceRecord> _allFourPassingRecords() =>
    <V024SliceEvidenceRecord>[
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

Widget _wrapViewport(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: child,
        ),
      ),
    ),
  );
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice A18: AudioV024QualificationBundleStrip polish TDD', () {
    testWidgets(
      'T1: status badge, default all slices, filter chips & inline empty state',
      (WidgetTester tester) async {
        V024QualificationEvidenceBundle? latestBundle;

        await tester.pumpWidget(
          _wrapViewport(
            AudioV024QualificationBundleStrip(
              records: _mixedRecords(),
              onBundleUpdated: (V024QualificationEvidenceBundle b) {
                latestBundle = b;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(latestBundle, isNotNull);
        expect(
          find.byKey(const Key('a18-v024-bundle-status-badge')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('a18-v024-bundle-status-badge')),
            matching: find.text(
              '默认导出未启用 Limiter · 阻断 ${latestBundle!.remainingBlockingGates.length} 项',
            ),
          ),
          findsOneWidget,
        );

        // Default filter = all -> all 4 slices visible.
        expect(find.byKey(const Key('a18-v024-filter-all')), findsOneWidget);
        expect(find.byKey(const Key('a18-v024-filter-passed')), findsOneWidget);
        expect(
          find.byKey(const Key('a18-v024-filter-pending')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('a18-v024-filter-empty')), findsNothing);
        expect(find.text('slice1'), findsOneWidget);
        expect(find.text('slice2'), findsOneWidget);
        expect(find.text('slice3'), findsOneWidget);
        expect(find.text('slice4'), findsOneWidget);
        expect(
          find.byKey(const Key('v024_bundle_honesty_banner')),
          findsOneWidget,
        );

        // Switch to passed -> only slice1 & slice2.
        await _tapVisible(tester, find.byKey(const Key('a18-v024-filter-passed')));
        expect(find.text('slice1'), findsOneWidget);
        expect(find.text('slice2'), findsOneWidget);
        expect(find.text('slice3'), findsNothing);
        expect(find.text('slice4'), findsNothing);
        expect(find.byKey(const Key('a18-v024-filter-empty')), findsNothing);

        // Switch to pending -> only slice3 (FAIL) & slice4 (MISSING).
        await _tapVisible(tester, find.byKey(const Key('a18-v024-filter-pending')));
        expect(find.text('slice1'), findsNothing);
        expect(find.text('slice2'), findsNothing);
        expect(find.text('slice3'), findsOneWidget);
        expect(find.text('slice4'), findsOneWidget);
        expect(find.byKey(const Key('a18-v024-filter-empty')), findsNothing);

        // All 4 passed + pending filter -> inline empty state, honesty banner preserved.
        await tester.pumpWidget(
          _wrapViewport(
            AudioV024QualificationBundleStrip(
              records: _allFourPassingRecords(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('a18-v024-filter-empty')), findsOneWidget);
        expect(
          find.byKey(const Key('v024_bundle_honesty_banner')),
          findsOneWidget,
        );

        // Empty records + passed filter -> inline empty state.
        await tester.pumpWidget(
          _wrapViewport(
            const AudioV024QualificationBundleStrip(
              records: <V024SliceEvidenceRecord>[],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _tapVisible(tester, find.byKey(const Key('a18-v024-filter-passed')));
        expect(find.byKey(const Key('a18-v024-filter-empty')), findsOneWidget);
      },
    );

    testWidgets(
      'T2: deterministic bundle summary, clipboard copy & 3-way auto-reset receipt',
      (WidgetTester tester) async {
        final List<V024SliceEvidenceRecord> initialRecords = _mixedRecords();
        final V024QualificationEvidenceBundle expectedBundle =
            V024QualificationEvidenceBundleEvaluator.evaluate(initialRecords);

        expect(
          AudioV024QualificationBundleStrip.permanentHonestyLocks,
          equals(<String>[
            'canFlipOfficialExportGate == false',
            'defaultExportUsesLimiter == false',
            'v024OfficialGateFlipped == false',
            'verifiedOnLinuxCpuOnly == true',
            'platformReviewAccepted == false',
          ]),
        );

        final String summaryA =
            AudioV024QualificationBundleStrip.buildDeterministicBundleSummary(
          expectedBundle,
        );
        final String summaryB =
            AudioV024QualificationBundleStrip.buildDeterministicBundleSummary(
          expectedBundle,
        );
        expect(summaryA, equals(summaryB));
        expect(summaryA, contains(expectedBundle.bundleSha256));
        expect(summaryA, contains('allFourLinuxCpuSlicesPassed=false'));
        expect(summaryA, contains('slice1=PASS'));
        expect(summaryA, contains('slice2=PASS'));
        expect(summaryA, contains('slice3=FAIL'));
        expect(summaryA, contains('slice4=MISSING'));
        expect(summaryA, contains('remainingBlockingGates='));
        for (final String lock
            in AudioV024QualificationBundleStrip.permanentHonestyLocks) {
          expect(summaryA, contains(lock));
        }
        expect(
          summaryA,
          contains('syncLockUntouched=true; sixPlatformVerified=false'),
        );

        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              final Map<dynamic, dynamic> args =
                  call.arguments as Map<dynamic, dynamic>;
              copiedText = args['text'] as String?;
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
          _wrapViewport(
            AudioV024QualificationBundleStrip(records: initialRecords),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('a18-v024-copy-summary')), findsOneWidget);
        expect(find.byKey(const Key('a18-v024-copied-badge')), findsNothing);

        // Tap copy -> writes exact deterministic summary & shows inline receipt.
        await _tapVisible(tester, find.byKey(const Key('a18-v024-copy-summary')));
        expect(copiedText, equals(summaryA));
        expect(find.byKey(const Key('a18-v024-copied-badge')), findsOneWidget);

        // Auto-reset 1: switch filter.
        await _tapVisible(tester, find.byKey(const Key('a18-v024-filter-passed')));
        expect(find.byKey(const Key('a18-v024-copied-badge')), findsNothing);

        // Tap copy again -> receipt reappears.
        await _tapVisible(tester, find.byKey(const Key('a18-v024-copy-summary')));
        expect(find.byKey(const Key('a18-v024-copied-badge')), findsOneWidget);

        // Auto-reset 2: tap reevaluate button.
        await _tapVisible(tester, find.byKey(const Key('v024_bundle_reevaluate_button')));
        expect(find.byKey(const Key('a18-v024-copied-badge')), findsNothing);

        // Tap copy again -> receipt reappears.
        await _tapVisible(tester, find.byKey(const Key('a18-v024-copy-summary')));
        expect(find.byKey(const Key('a18-v024-copied-badge')), findsOneWidget);

        // Auto-reset 3: parent updates records (didUpdateWidget).
        await tester.pumpWidget(
          _wrapViewport(
            AudioV024QualificationBundleStrip(
              records: _allFourPassingRecords(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('a18-v024-copied-badge')), findsNothing);
      },
    );

    testWidgets(
      'T3: fail-closed invalid input shows error block, Fail-Closed badge, hides copy button & no dialogs',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrapViewport(
            AudioV024QualificationBundleStrip(
              records: <V024SliceEvidenceRecord>[
                _makeRecord(sliceId: 'slice1', passed: true),
                _makeRecord(sliceId: 'slice1', passed: true),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('v024_bundle_error_block')), findsOneWidget);
        expect(
          find.byKey(const Key('a18-v024-bundle-status-badge')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('a18-v024-bundle-status-badge')),
            matching: find.text('Fail-Closed 拦截'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('a18-v024-copy-summary')), findsNothing);
        expect(
          find.byKey(const Key('v024_bundle_honesty_banner')),
          findsOneWidget,
        );
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & >=48x48dp touch targets',
      (WidgetTester tester) async {
        const List<Size> viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final Size viewport in viewports) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            _wrapViewport(
              AudioV024QualificationBundleStrip(records: _mixedRecords()),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          const List<Key> touchKeys = <Key>[
            Key('v024_bundle_reevaluate_button'),
            Key('a18-v024-copy-summary'),
            Key('a18-v024-filter-all'),
            Key('a18-v024-filter-passed'),
            Key('a18-v024-filter-pending'),
          ];
          for (final Key key in touchKeys) {
            final Size size = tester.getSize(find.byKey(key));
            expect(
              size.width,
              greaterThanOrEqualTo(48.0),
              reason: '$key width at $viewport',
            );
            expect(
              size.height,
              greaterThanOrEqualTo(48.0),
              reason: '$key height at $viewport',
            );
          }
        }
      },
    );

    test(
      'T5: static Web-safe & V-024 permanent honesty lock guard',
      () {
        final File sourceFile = File(
          'lib/audio_v024_qualification_bundle_strip.dart',
        );
        expect(sourceFile.existsSync(), isTrue);

        final List<String> codeLines = sourceFile
            .readAsLinesSync()
            .where((String line) => !line.trimLeft().startsWith('//'))
            .toList();
        final String code = codeLines.join('\n');

        const List<String> forbidden = <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'Color(0x',
          'showDialog',
          'AlertDialog',
          'showModalBottomSheet',
          'DateTime.now',
          'Timer.',
        ];
        for (final String token in forbidden) {
          expect(code.contains(token), isFalse, reason: 'Forbidden: $token');
        }

        const List<String> requiredLocks = <String>[
          'canFlipOfficialExportGate == false',
          'defaultExportUsesLimiter == false',
          'v024OfficialGateFlipped == false',
          'verifiedOnLinuxCpuOnly == true',
          'platformReviewAccepted == false',
        ];
        for (final String lock in requiredLocks) {
          expect(code.contains(lock), isTrue, reason: 'Missing lock: $lock');
        }
      },
    );
  });
}
