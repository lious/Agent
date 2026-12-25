import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart' show Namespace;
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/project_inspector.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Map<String, dynamic> _sampleJson({
  String projectId = 'm24-project',
  String title = 'M24 Inspector Snapshot',
  bool bigPayload = false,
}) {
  final doc = ProjectDocument.empty(
    namespace: Namespace('studio', 'local', 'm24'),
    projectId: projectId,
    title: title,
  ).toJson();
  doc['extensions'] = <String, dynamic>{
    'opaque.plugin': <String, dynamic>{
      'note': bigPayload ? List.filled(450, 'm24-chunk-').join() : 'read-only',
    },
  };
  return doc;
}

Widget _host({Future<List<int>> Function()? load, Widget? child}) =>
    MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: child ?? ProjectInspectorPanel(loadSelectedBytes: load),
        ),
      ),
    );

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('Slice M24: ProjectInspectorPanel & ProjectInspectorView dark bay & touch polish', () {
    testWidgets(
      'T1: dark bay surface, status badge transitions, accent primary button, 3 honesty locks & all legacy Keys',
      (tester) async {
        expect(ProjectInspectorPanel.permanentHonestyLocks, const <String>[
          'read-only-no-active-project-mutation',
          'blob-bytes-and-provenance-unverified',
          'opaque-extensions-not-executed',
        ]);

        final validBytes = utf8.encode(jsonEncode(_sampleJson()));
        await tester.pumpWidget(_host(load: () async => validBytes));

        final cardMaterials = tester
            .widgetList<Material>(find.byType(Material))
            .where((m) => m.color == const Color(EditingBayTokens.surface));
        expect(cardMaterials, isNotEmpty);

        expect(
          tester.widget<Text>(find.byKey(const Key('inspect-status-badge'))).data,
          'Idle',
        );

        await _tapKey(tester, 'schema-inspector');
        await tester.enterText(
          find.byKey(const Key('inspect-json')),
          jsonEncode(_sampleJson()),
        );
        await _tapKey(tester, 'inspect-validate');

        expect(
          tester.widget<Text>(find.byKey(const Key('inspect-status-badge'))).data,
          'Loaded · rev 0',
        );

        final validateBtn = tester.widget<FilledButton>(
          find.byKey(const Key('inspect-validate')),
        );
        expect(
          validateBtn.style?.backgroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.accent),
        );
        expect(
          validateBtn.style?.foregroundColor?.resolve(<WidgetState>{}),
          const Color(EditingBayTokens.onAccent),
        );

        for (final key in const <String>[
          'schema-inspector',
          'inspect-json',
          'inspect-validate',
          'inspect-load',
          'inspect-snapshot',
          'inspect-section',
          'inspect-position',
          'inspect-previous',
          'inspect-next',
          'inspect-page-previous',
          'inspect-page-next',
          'inspect-detail',
          'inspect-reference',
          'inspect-find',
          'inspect-matches',
        ]) {
          expect(find.byKey(Key(key)), findsOneWidget, reason: 'missing $key');
        }
        expect(
          tester.widget<DropdownButton<String>>(
            find.byKey(const Key('inspect-section')),
          ),
          isA<DropdownButton<String>>(),
        );
        expect(
          tester.widget<SelectableText>(
            find.byKey(const Key('inspect-detail')),
          ),
          isA<SelectableText>(),
        );

        // Invalid candidate shows inline error without replacing valid snapshot.
        await tester.enterText(
          find.byKey(const Key('inspect-json')),
          '{"broken":true}',
        );
        await _tapKey(tester, 'inspect-validate');
        expect(find.byKey(const Key('inspect-error')), findsOneWidget);
        expect(
          find.textContaining('READ ONLY · M24 Inspector Snapshot'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T2: >=48x48dp touch targets & inline clear-input preserves last validated snapshot',
      (tester) async {
        final validBytes = utf8.encode(jsonEncode(_sampleJson()));
        await tester.pumpWidget(_host(load: () async => validBytes));
        await _tapKey(tester, 'schema-inspector');
        await _tapKey(tester, 'inspect-load');

        for (final key in const <String>[
          'inspect-validate',
          'inspect-load',
          'inspect-clear-input',
          'inspect-previous',
          'inspect-next',
          'inspect-page-previous',
          'inspect-page-next',
          'inspect-copy-summary',
          'inspect-find',
        ]) {
          final size = tester.getSize(find.byKey(Key(key)));
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width < 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height < 48dp',
          );
        }

        // Enter invalid draft -> trigger error -> clear input -> error & text gone, snapshot kept.
        await tester.enterText(
          find.byKey(const Key('inspect-json')),
          'not-json',
        );
        await _tapKey(tester, 'inspect-validate');
        expect(find.byKey(const Key('inspect-error')), findsOneWidget);

        await _tapKey(tester, 'inspect-clear-input');
        expect(find.byKey(const Key('inspect-error')), findsNothing);
        expect(
          tester.widget<TextField>(find.byKey(const Key('inspect-json'))).controller!.text,
          isEmpty,
        );
        expect(
          find.textContaining('READ ONLY · M24 Inspector Snapshot'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic zero-clock summary, clipboard copy & 3-way auto-reset without Timer',
      (tester) async {
        String? copied;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        final doc1 = ProjectDocument.fromJson(_sampleJson(bigPayload: true));
        final doc2 = ProjectDocument.fromJson(
          _sampleJson(projectId: 'm24-project-2', title: 'Second Snapshot'),
        );

        final s1 = ProjectInspectorView.buildDeterministicInspectionSummary(
          doc1,
          section: 'extensions',
          entryIndex: 0,
          entryCount: 1,
          pageIndex: 0,
          pageCount: 2,
        );
        final s2 = ProjectInspectorView.buildDeterministicInspectionSummary(
          doc1,
          section: 'extensions',
          entryIndex: 0,
          entryCount: 1,
          pageIndex: 0,
          pageCount: 2,
        );
        expect(s1, equals(s2));
        expect(s1, contains(doc1.hash));
        expect(s1, contains('section=extensions'));
        for (final lock in ProjectInspectorPanel.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        await tester.pumpWidget(_host(child: ProjectInspectorView(document: doc1)));
        expect(find.byKey(const Key('inspect-copied-badge')), findsNothing);

        // Copy -> receipt appears.
        await _tapKey(tester, 'inspect-copy-summary');
        expect(find.byKey(const Key('inspect-copied-badge')), findsOneWidget);
        expect(copied, isNotNull);
        expect(copied, contains(doc1.hash));

        // Reset path 1: switch section to extensions.
        await _tapKey(tester, 'inspect-section');
        await tester.scrollUntilVisible(
          find.text('extensions'),
          -150,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('extensions').last);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('inspect-copied-badge')), findsNothing);

        // Copy again -> Reset path 2: flip JSON page.
        await _tapKey(tester, 'inspect-copy-summary');
        expect(find.byKey(const Key('inspect-copied-badge')), findsOneWidget);
        await _tapKey(tester, 'inspect-page-next');
        expect(find.byKey(const Key('inspect-copied-badge')), findsNothing);

        // Copy again -> Reset path 3: didUpdateWidget with new document hash.
        await _tapKey(tester, 'inspect-copy-summary');
        expect(find.byKey(const Key('inspect-copied-badge')), findsOneWidget);
        await tester.pumpWidget(_host(child: ProjectInspectorView(document: doc2)));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('inspect-copied-badge')), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow across 240dp narrow, 1280x800, 390x844, 844x390 viewports',
      (tester) async {
        final errors = <FlutterErrorDetails>[];
        final prevOnError = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details);
        addTearDown(() => FlutterError.onError = prevOnError);

        final bytes = utf8.encode(jsonEncode(_sampleJson()));
        for (final size in const <Size>[
          Size(240, 800),
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          await tester.pumpWidget(_host(load: () async => bytes));
          await _tapKey(tester, 'schema-inspector');
          await _tapKey(tester, 'inspect-load');
          await tester.enterText(
            find.byKey(const Key('inspect-reference')),
            'sequence-main',
          );
          await _tapKey(tester, 'inspect-find');
          expect(find.byType(Dialog), findsNothing);
          await tester.pumpWidget(const SizedBox());
        }
        expect(errors, isEmpty);
      },
    );

    test('T5: static Web-safe & UI redline guard on lib/project_inspector.dart', () {
      final source = File('lib/project_inspector.dart').readAsStringSync();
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
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(codeOnly, isNot(contains(forbidden)), reason: 'forbidden: $forbidden');
      }
      for (final lock in ProjectInspectorPanel.permanentHonestyLocks) {
        expect(source, contains(lock));
      }
    });
  });
}
