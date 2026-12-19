import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

void main() {
  group('UI Batch 41: Timeline EditingBayTokens unification', () {
    test(
      'T1: pro_timeline_editor, pointer_timeline, and snap_controls have zero hardcoded Color(0x...) literals',
      () {
        const targets = <String>[
          'lib/pro_timeline_editor.dart',
          'lib/pointer_timeline.dart',
          'lib/snap_controls.dart',
        ];
        final hexColorPattern = RegExp(r'Color\(0x[0-9a-fA-F]+\)');
        final findings = <String>[];
        for (final relPath in targets) {
          final file = File(relPath);
          expect(file.existsSync(), isTrue, reason: 'Missing $relPath');
          final lines = file.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            if (hexColorPattern.hasMatch(lines[i])) {
              findings.add('$relPath:${i + 1}: ${lines[i].trim()}');
            }
          }
        }
        expect(
          findings,
          isEmpty,
          reason:
              'Found hardcoded Color(0x...) in timeline files:\n${findings.join('\n')}',
        );
      },
    );

    testWidgets(
      'T2: FilmstripPainter and AudioWaveformPainter render cleanly across 390x844 and 1280x800 with EditingBayTokens',
      (tester) async {
        final peaks = AudioWaveformPeaks(<double>[
          0.1,
          0.45,
          0.85,
          0.99,
          0.3,
          0.98,
        ]);

        for (final size in const <Size>[Size(390, 844), Size(1280, 800)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData.dark(),
              home: Scaffold(
                backgroundColor: const Color(EditingBayTokens.canvas),
                body: Column(
                  children: <Widget>[
                    SizedBox(
                      width: size.width,
                      height: 48,
                      child: CustomPaint(
                        painter: FilmstripPainter(
                          durationSeconds: 10,
                          pixelsPerSecond: 40,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: size.width,
                      height: 48,
                      child: CustomPaint(
                        painter: AudioWaveformPainter(
                          peaks: peaks,
                          muted: false,
                          gainDb: 0,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: size.width,
                      height: 48,
                      child: CustomPaint(
                        painter: AudioWaveformPainter(
                          peaks: peaks,
                          muted: true,
                          gainDb: -6,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        // Verify referenced EditingBayTokens contrast invariants remain intact.
        expect(
          EditingBayTokens.contrastIsAccessible(
            EditingBayTokens.textPrimary,
            EditingBayTokens.surfaceRaised,
          ),
          isTrue,
        );
        expect(
          EditingBayTokens.contrastIsAccessible(
            EditingBayTokens.statusOk,
            EditingBayTokens.surface,
          ),
          isTrue,
        );
        expect(
          EditingBayTokens.contrastIsAccessible(
            EditingBayTokens.statusWarn,
            EditingBayTokens.surface,
          ),
          isTrue,
        );
        expect(
          EditingBayTokens.contrastIsAccessible(
            EditingBayTokens.statusError,
            EditingBayTokens.surface,
          ),
          isTrue,
        );
      },
    );
  });
}
