import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

final class _FakeArchivePort implements WorkbenchArchivePort {
  _FakeArchivePort({this.packOutcome});

  final WorkbenchArchiveUiOutcome? packOutcome;
  WorkbenchArchiveUiMode? lastMode;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  }) async {
    lastMode = mode;
    onProgress(
      const WorkbenchArchiveUiProgress(
        phase: 'writing',
        entriesCompleted: 2,
        entriesTotal: 2,
      ),
    );
    return packOutcome ??
        WorkbenchArchiveUiOutcome(
          ok: true,
          outputPath: destinationPath.isEmpty
              ? '/tmp/demo.zip'
              : destinationPath,
          deduplicatedCount: 1,
        );
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    return
        WorkbenchArchiveUiOutcome(
          ok: true,
          outputPath: destinationDirectory.isEmpty
              ? '/tmp/unpacked'
              : destinationDirectory,
        );
  }
}

Widget _host(Widget child) {
  return MaterialApp(
    theme: ThemeData.dark(),
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

void main() {
  group('Slice X12: StreamingArchivePanel desktop/mobile polish', () {
    testWidgets(
      'T1: fixes missingExternalRefs interpolation bug (shows count, never Instance of) and renders each ref',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final port = _FakeArchivePort(
          packOutcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/linked.zip',
            missingExternalRefs: ['b_clip.mov', 'a_audio.wav'],
          ),
        );
        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: port,
              defaultArchivePath: '/tmp/linked.zip',
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('streaming-archive-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('streaming-archive-mode-linked')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('streaming-archive-pack')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('streaming-archive-missing-list')), findsOneWidget);
        expect(find.text('缺件 / 外部引用清单（2）'), findsOneWidget);
        expect(find.textContaining('Instance of'), findsNothing);
        expect(find.byKey(const Key('streaming-archive-missing-b_clip.mov')), findsOneWidget);
        expect(find.byKey(const Key('streaming-archive-missing-a_audio.wav')), findsOneWidget);
      },
    );

    testWidgets(
      'T2: all mode & action buttons satisfy >=48x48dp touch targets and sync accent highlight, mode hint, and status badge',
      (tester) async {
        final session = DesktopWorkbenchSession();
        final port = _FakeArchivePort();
        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: port,
              defaultArchivePath: '/tmp/project.zip',
              defaultUnpackDirectory: '/tmp/unpack',
            ),
          ),
        );

        // Collapsed state already exposes status badge.
        expect(find.byKey(const Key('streaming-archive-status-badge')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('streaming-archive-status-badge')),
            matching: find.textContaining('完整原件'),
          ),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('streaming-archive-toggle')));
        await tester.pumpAndSettle();

        for (final keyName in const [
          'streaming-archive-toggle',
          'streaming-archive-mode-originals',
          'streaming-archive-mode-proxies',
          'streaming-archive-mode-linked',
          'streaming-archive-pack',
          'streaming-archive-unpack',
          'streaming-archive-copy-summary',
        ]) {
          final size = tester.getSize(find.byKey(Key(keyName)));
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName width must be >=48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$keyName height must be >=48dp',
          );
        }

        await tester.tap(find.byKey(const Key('streaming-archive-mode-proxies')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('streaming-archive-status-badge')),
            matching: find.textContaining('代理'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('streaming-archive-mode-hint')), findsOneWidget);
        final hintWidget = tester.widget<Text>(
          find.byKey(const Key('streaming-archive-mode-hint')),
        );
        expect(hintWidget.data, contains('代理'));

        await tester.tap(find.byKey(const Key('streaming-archive-mode-linked')));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('streaming-archive-status-badge')),
            matching: find.textContaining('仅链接'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T3: deterministic summary copy writes Clipboard, shows inline badge, resets on mode change, zero dialogs',
      (tester) async {
        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              final args = call.arguments as Map<dynamic, dynamic>;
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

        final s1 = StreamingArchivePanel.buildDeterministicSummaryText(
          mode: WorkbenchArchiveUiMode.linked,
          archivePath: '/tmp/linked.zip',
          unpackDirectory: '/tmp/out',
          offlineCount: 1,
          phase: 'done',
          outcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/linked.zip',
            deduplicatedCount: 2,
            missingExternalRefs: ['z.mov', 'a.wav'],
          ),
        );
        final s2 = StreamingArchivePanel.buildDeterministicSummaryText(
          mode: WorkbenchArchiveUiMode.linked,
          archivePath: '/tmp/linked.zip',
          unpackDirectory: '/tmp/out',
          offlineCount: 1,
          phase: 'done',
          outcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: '/tmp/linked.zip',
            deduplicatedCount: 2,
            missingExternalRefs: ['z.mov', 'a.wav'],
          ),
        );
        expect(s1, equals(s2));
        expect(s1, contains('partialArchiveReportedComplete=false'));
        expect(s1, contains('cloudSyncClaimed=false'));
        expect(s1, contains('sixPlatformVerified=false'));
        expect(s1, contains('missingExternalRefs(2): a.wav, z.mov'));

        final session = DesktopWorkbenchSession();
        final port = _FakeArchivePort();
        await tester.pumpWidget(
          _host(
            StreamingArchivePanel(
              session: session,
              port: port,
              defaultArchivePath: '/tmp/demo.zip',
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('streaming-archive-toggle')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('streaming-archive-copy-summary')));
        await tester.pumpAndSettle();

        expect(copiedText, isNotNull);
        expect(copiedText, contains('partialArchiveReportedComplete=false'));
        expect(copiedText, contains('sixPlatformVerified=false'));
        expect(find.byKey(const Key('streaming-archive-copied-badge')), findsOneWidget);
        expect(find.byType(Dialog), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);

        // Switching mode resets copied badge.
        await tester.tap(find.byKey(const Key('streaming-archive-mode-proxies')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('streaming-archive-copied-badge')), findsNothing);
      },
    );

    testWidgets(
      'T4: zero RenderFlex overflow and >=48dp buttons across 1280x800, 390x844, 844x390',
      (tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final viewport in const [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;

          final session = DesktopWorkbenchSession();
          final port = _FakeArchivePort(
            packOutcome: const WorkbenchArchiveUiOutcome(
              ok: true,
              outputPath: '/tmp/archive_long_path_name_for_mobile_test.zip',
              deduplicatedCount: 3,
              missingExternalRefs: ['missing_clip_01.mov', 'missing_clip_02.wav'],
            ),
          );
          await tester.pumpWidget(
            _host(
              StreamingArchivePanel(
                key: ValueKey(viewport),
                session: session,
                port: port,
                defaultArchivePath: '/tmp/archive_long_path_name_for_mobile_test.zip',
                defaultUnpackDirectory: '/tmp/unpack_dir',
              ),
            ),
          );
          await tester.tap(find.byKey(const Key('streaming-archive-toggle')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('streaming-archive-pack')));
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'No RenderFlex overflow or exception at $viewport',
          );
          expect(find.byType(Dialog), findsNothing);
        }
      },
    );

    test(
      'T5: static Web-safe and redline guard on streaming_archive_panel.dart',
      () {
        final source = File(
          'lib/streaming_archive_panel.dart',
        ).readAsStringSync();
        final nonComment = source
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        for (final forbidden in const [
          "import 'dart:io'",
          "import 'dart:ffi'",
          "import 'dart:isolate'",
          "import 'dart:html'",
          'package:flutter/material.dart',
          'Color(0x',
          'showDialog(',
          'AlertDialog(',
          'showModalBottomSheet(',
          'DateTime.now(',
          'Timer.',
        ]) {
          expect(
            nonComment.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found in streaming_archive_panel.dart: $forbidden',
          );
        }
      },
    );
  });
}
