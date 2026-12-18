import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/sequence_background_rgba_strip.dart';

doc.ProjectDocument _emptyDoc() {
  return doc.ProjectDocument.empty(
    projectId: 'proj-seq-bg-ui-1',
    namespace: Namespace('studio', 'local', 'test'),
    title: 'Batch10 Sequence Bg UI Test',
  );
}

Widget _wrap(Widget child) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 900, child: child),
      ),
    ),
  );
}

void main() {
  group('SequenceBackgroundRgbaStrip (Batch 10 TDD)', () {
    testWidgets(
      'T1: preset swatch and valid custom RGB emit exact reversible SetSequenceBackgroundRgba',
      (tester) async {
        final emitted = <doc.EditOperation>[];
        final project = _emptyDoc();
        final seqId =
            (project.toJson()['sequences'] as List).first['id'] as String;

        await tester.pumpWidget(
          _wrap(
            SequenceBackgroundRgbaStrip(
              document: project,
              onEmitOperation: emitted.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap green-screen preset (#00FF00 -> [0, 1, 0, 1]).
        await tester.tap(
          find.byKey(const Key('seq-bg-preset-chroma-green')),
        );
        await tester.pumpAndSettle();

        expect(emitted, hasLength(1));
        final presetOp = emitted.single as doc.SetSequenceBackgroundRgba;
        expect(presetOp.sequenceId, seqId);
        expect(presetOp.rgba, <num>[0.0, 1.0, 0.0, 1.0]);
        expect(doc.parseOpaqueSequenceBackgroundRgba(presetOp.rgba), isNotNull);

        // Enter custom valid RGB (0.25, 0.5, 0.75) and apply.
        await tester.enterText(
          find.byKey(const Key('seq-bg-input-r')),
          '0.25',
        );
        await tester.enterText(
          find.byKey(const Key('seq-bg-input-g')),
          '0.5',
        );
        await tester.enterText(
          find.byKey(const Key('seq-bg-input-b')),
          '0.75',
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('seq-bg-apply-btn')));
        await tester.pumpAndSettle();

        expect(emitted, hasLength(2));
        final customOp = emitted.last as doc.SetSequenceBackgroundRgba;
        expect(customOp.sequenceId, seqId);
        expect(customOp.rgba, <num>[0.25, 0.5, 0.75, 1.0]);
      },
    );

    testWidgets(
      'T2: out-of-range RGB blocks inline with TIMELINE_BACKGROUND_UNSUPPORTED and has zero alpha slider',
      (tester) async {
        final emitted = <doc.EditOperation>[];
        await tester.pumpWidget(
          _wrap(
            SequenceBackgroundRgbaStrip(
              document: _emptyDoc(),
              onEmitOperation: emitted.add,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(Slider), findsNothing);
        expect(find.textContaining('a = 1.0'), findsWidgets);

        await tester.enterText(
          find.byKey(const Key('seq-bg-input-r')),
          '1.5',
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('TIMELINE_BACKGROUND_UNSUPPORTED'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('seq-bg-apply-btn')));
        await tester.pumpAndSettle();
        expect(emitted, isEmpty);
      },
    );

    testWidgets(
      'T3: enforces >=48x48dp touch targets and zero modal dialogs',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            SequenceBackgroundRgbaStrip(
              document: _emptyDoc(),
              onEmitOperation: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final key in const [
          Key('seq-bg-preset-black'),
          Key('seq-bg-preset-cinema-gray'),
          Key('seq-bg-preset-white'),
          Key('seq-bg-preset-chroma-green'),
          Key('seq-bg-preset-chroma-blue'),
          Key('seq-bg-apply-btn'),
        ]) {
          final size = tester.getSize(find.byKey(key));
          expect(size.width, greaterThanOrEqualTo(48.0), reason: '$key width');
          expect(size.height, greaterThanOrEqualTo(48.0), reason: '$key height');
        }

        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
      },
    );
  });
}
