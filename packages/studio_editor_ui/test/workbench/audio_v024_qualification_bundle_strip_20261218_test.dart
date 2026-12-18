import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/audio_v024_qualification_bundle_strip.dart';

V024SliceEvidenceRecord _makeRecord({
  required String sliceId,
  required bool passed,
  bool defaultExportUsesLimiter = false,
  bool v024OfficialGateFlipped = false,
  String evidenceSha256 = 'a1b2c3d4e5f60718293a4b5c6d7e8f90',
}) {
  return V024SliceEvidenceRecord(
    sliceId: sliceId,
    schema: 'studio.audio.v024${sliceId.toUpperCase()}.v1',
    passed: passed,
    verifiedOnLinuxCpuOnly: true,
    defaultExportUsesLimiter: defaultExportUsesLimiter,
    v024OfficialGateFlipped: v024OfficialGateFlipped,
    evidenceSha256: evidenceSha256,
  );
}

List<V024SliceEvidenceRecord> _allFourPassingRecords() => <V024SliceEvidenceRecord>[
      _makeRecord(sliceId: 'slice1', passed: true, evidenceSha256: '1111111111111111'),
      _makeRecord(sliceId: 'slice2', passed: true, evidenceSha256: '2222222222222222'),
      _makeRecord(sliceId: 'slice3', passed: true, evidenceSha256: '3333333333333333'),
      _makeRecord(sliceId: 'slice4', passed: true, evidenceSha256: '4444444444444444'),
    ];

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 960, child: child),
      ),
    ),
  );
}

void main() {
  group('AudioV024QualificationBundleStrip (P0 UI Batch 12 TDD)', () {
    testWidgets(
      'T1: renders all-4-passed bundle summary, bundleSha256, 4 external blocking gates, and missing-slice blockers',
      (WidgetTester tester) async {
        V024QualificationEvidenceBundle? latestBundle;

        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: _allFourPassingRecords(),
              onBundleUpdated: (V024QualificationEvidenceBundle b) {
                latestBundle = b;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(latestBundle, isNotNull);
        expect(latestBundle!.allFourLinuxCpuSlicesPassed, isTrue);
        expect(latestBundle!.canFlipOfficialExportGate, isFalse);
        expect(latestBundle!.defaultExportUsesLimiter, isFalse);
        expect(latestBundle!.v024OfficialGateFlipped, isFalse);
        expect(latestBundle!.verifiedOnLinuxCpuOnly, isTrue);
        expect(latestBundle!.platformReviewAccepted, isFalse);

        expect(
          find.byKey(const Key('v024_bundle_honesty_banner')),
          findsOneWidget,
        );
        expect(find.textContaining('studio.audio.v024QualificationBundle.v1'), findsOneWidget);
        expect(find.textContaining('OFFICIAL_GATE_FLIP_UNAUTHORIZED'), findsOneWidget);
        expect(find.textContaining('PHYSICAL_DEVICE_LISTENING_PENDING'), findsOneWidget);
        expect(find.textContaining('PLATFORM_REVIEW_PENDING'), findsOneWidget);
        expect(find.textContaining('SIX_PLATFORM_PARITY_PENDING'), findsOneWidget);
        expect(find.textContaining(latestBundle!.bundleSha256.substring(0, 12)), findsOneWidget);

        // Re-evaluate button triggers fresh evaluation callback.
        await tester.tap(find.byKey(const Key('v024_bundle_reevaluate_button')));
        await tester.pumpAndSettle();
        expect(latestBundle, isNotNull);

        // Missing slice4 surfaces SLICE_MISSING:slice4 and marks allFourLinuxCpuSlicesPassed false.
        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: _allFourPassingRecords().sublist(0, 3),
              onBundleUpdated: (V024QualificationEvidenceBundle b) {
                latestBundle = b;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(latestBundle!.allFourLinuxCpuSlicesPassed, isFalse);
        expect(find.textContaining('SLICE_MISSING:slice4'), findsOneWidget);
      },
    );

    testWidgets(
      'T2: fail-closed inline error block catches unknown/duplicate sliceId and forged limiter flags',
      (WidgetTester tester) async {
        String? capturedError;

        // Unknown sliceId
        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: <V024SliceEvidenceRecord>[
                _makeRecord(sliceId: 'slice99', passed: true),
              ],
              onEvaluationError: (String err) => capturedError = err,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedError, isNotNull);
        expect(find.byKey(const Key('v024_bundle_error_block')), findsOneWidget);
        expect(find.textContaining('unknown V-024 sliceId'), findsOneWidget);

        // Duplicate sliceId
        capturedError = null;
        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: <V024SliceEvidenceRecord>[
                _makeRecord(sliceId: 'slice1', passed: true),
                _makeRecord(sliceId: 'slice1', passed: true),
              ],
              onEvaluationError: (String err) => capturedError = err,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedError, isNotNull);
        expect(find.byKey(const Key('v024_bundle_error_block')), findsOneWidget);
        expect(find.textContaining('duplicate V-024 sliceId'), findsOneWidget);

        // Forged defaultExportUsesLimiter: true
        capturedError = null;
        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: <V024SliceEvidenceRecord>[
                _makeRecord(
                  sliceId: 'slice1',
                  passed: true,
                  defaultExportUsesLimiter: true,
                ),
              ],
              onEvaluationError: (String err) => capturedError = err,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedError, isNotNull);
        expect(find.byKey(const Key('v024_bundle_error_block')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('v024_bundle_error_block')),
            matching: find.textContaining('defaultExportUsesLimiter'),
          ),
          findsOneWidget,
        );

        // Forged v024OfficialGateFlipped: true
        capturedError = null;
        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: <V024SliceEvidenceRecord>[
                _makeRecord(
                  sliceId: 'slice2',
                  passed: true,
                  v024OfficialGateFlipped: true,
                ),
              ],
              onEvaluationError: (String err) => capturedError = err,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(capturedError, isNotNull);
        expect(find.byKey(const Key('v024_bundle_error_block')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('v024_bundle_error_block')),
            matching: find.textContaining('v024OfficialGateFlipped'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: permanent 5-item honesty banner, read-only (zero Switch/Checkbox/Slider), >=48x48dp touch targets, and zero modal dialogs',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          _wrap(
            AudioV024QualificationBundleStrip(
              records: _allFourPassingRecords(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('v024_bundle_honesty_banner')), findsOneWidget);
        expect(find.textContaining('canFlipOfficialExportGate: false'), findsOneWidget);
        expect(find.textContaining('defaultExportUsesLimiter: false'), findsOneWidget);
        expect(find.textContaining('v024OfficialGateFlipped: false'), findsOneWidget);
        expect(find.textContaining('verifiedOnLinuxCpuOnly: true'), findsOneWidget);
        expect(find.textContaining('platformReviewAccepted: false'), findsOneWidget);

        expect(find.byType(Switch), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(find.byType(Slider), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        final Size btnSize = tester.getSize(
          find.byKey(const Key('v024_bundle_reevaluate_button')),
        );
        expect(btnSize.width, greaterThanOrEqualTo(48.0));
        expect(btnSize.height, greaterThanOrEqualTo(48.0));
      },
    );
  });
}
