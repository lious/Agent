import 'dart:async';
import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

const _secretToken = 'hf_M36_SECRET_TOKEN_NEVER_LEAK_9182';

final class _M36ScriptedGatedPort implements GatedTokenAttemptPort {
  _M36ScriptedGatedPort(this.result);
  final GatedTokenAttemptResult result;

  @override
  Future<GatedTokenAttemptResult> attempt({required String token}) async =>
      result;
}

final class _M36TransferDelegate implements ModelPackTransferDelegate {
  _M36TransferDelegate();

  int availableDiskBytes = 1 << 40;
  final Map<String, int> totals = <String, int>{packWhisperBase: 100};
  final Map<String, int> staged = <String, int>{};
  Completer<void>? gate;

  void release() {
    final current = gate;
    if (current != null && !current.isCompleted) {
      current.complete();
    }
  }

  @override
  Future<int> probeAvailableDiskBytes() async => availableDiskBytes;

  @override
  int stagedBytes(String packId) => staged[packId] ?? 0;

  @override
  int totalBytes(String packId) => totals[packId] ?? 0;

  @override
  Future<void> installOrResume({
    required String packId,
    required void Function(ModelPackTransferProgress progress) onProgress,
    required Future<void> cancelled,
    required Future<void> paused,
  }) async {
    final total = totals[packId] ?? 0;
    var offset = staged[packId] ?? 0;
    var stopped = false;
    cancelled.then((_) => stopped = true);
    paused.then((_) => stopped = true);
    onProgress(
      ModelPackTransferProgress(
        packId: packId,
        phase: ModelPackTransferPhase.downloading,
        downloadedBytes: offset,
        totalBytes: total,
        resumedFromBytes: offset,
      ),
    );
    gate = Completer<void>();
    await gate!.future;
    if (stopped) {
      staged[packId] = offset;
      return;
    }
    offset = total;
    staged[packId] = offset;
    onProgress(
      ModelPackTransferProgress(
        packId: packId,
        phase: ModelPackTransferPhase.downloading,
        downloadedBytes: offset,
        totalBytes: total,
        resumedFromBytes: 0,
      ),
    );
  }

  @override
  Future<void> cancelTransfer(String packId) async {}

  @override
  Future<int> uninstallPack(String packId) async {
    staged.remove(packId);
    return totals[packId] ?? 0;
  }
}

Widget _host({
  required EditorModelCatalogController catalog,
  EditorModelPackTransferController? transfer,
  ValueChanged<String>? onSummaryCopied,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: ModelPackManagerPanel(
          controller: catalog,
          transfer: transfer,
          onSummaryCopied: onSummaryCopied,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'T1: preserves legacy Keys and renders 4-state liveRegion statusBadgeKey',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        // State 1: not installed
        final emptyCatalog = EditorModelCatalogController();
        await tester.pumpWidget(_host(catalog: emptyCatalog));
        await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('model-pack-license-banner')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('model-pack-manual-edit-available')),
          findsOneWidget,
        );
        expect(find.byKey(ModelPackManagerPanel.statusBadgeKey), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(ModelPackManagerPanel.statusBadgeKey),
            matching: find.textContaining('未安装'),
          ),
          findsOneWidget,
        );
        final emptyBadgeSemantics = tester.getSemantics(
          find.byKey(ModelPackManagerPanel.statusBadgeKey),
        );
        expect(emptyBadgeSemantics.flagsCollection.isLiveRegion, isTrue);

        // State 2: ready
        final readyCatalog = EditorModelCatalogController(
          packStatuses: <String, ModelPackUiStatus>{
            packWhisperBase: ModelPackUiStatus.ready,
            packDemucsHtdemucs: ModelPackUiStatus.ready,
          },
        );
        await tester.pumpWidget(_host(catalog: readyCatalog));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ModelPackManagerPanel.statusBadgeKey),
            matching: find.textContaining('已就绪 · 2/13'),
          ),
          findsOneWidget,
        );

        // State 3: transferring (busy)
        final delegate = _M36TransferDelegate();
        final transferCatalog = EditorModelCatalogController();
        final transfer = EditorModelPackTransferController(
          catalog: transferCatalog,
          delegate: delegate,
        );
        await tester.pumpWidget(
          _host(catalog: transferCatalog, transfer: transfer),
        );
        await tester.pumpAndSettle();

        final future = transfer.installOrResume(packWhisperBase);
        await tester.pump();
        expect(
          find.descendant(
            of: find.byKey(ModelPackManagerPanel.statusBadgeKey),
            matching: find.textContaining('传输中'),
          ),
          findsOneWidget,
        );
        delegate.release();
        await future;
        await tester.pumpAndSettle();

        // State 4: error (gated error)
        final errCatalog = EditorModelCatalogController(
          gatedPort: _M36ScriptedGatedPort(
            GatedTokenAttemptResult(
              errorCode: gatedAuthUnauthorized,
              cardUrl: officialV017StableAudioOpenSmallRepo.cardUrl,
              statusCode: 401,
              diagnostics: 'Bearer $_secretToken',
            ),
          ),
        );
        await errCatalog.submitGatedToken(_secretToken);
        await tester.pumpWidget(_host(catalog: errCatalog));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(ModelPackManagerPanel.statusBadgeKey),
            matching: find.textContaining('异常 · $gatedAuthUnauthorized'),
          ),
          findsOneWidget,
        );
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'T2: exposes MergeSemantics + Semantics(button, enabled) and liveRegion banners',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final delegate = _M36TransferDelegate();
        final catalog = EditorModelCatalogController(
          gatedPort: _M36ScriptedGatedPort(
            GatedTokenAttemptResult(
              errorCode: gatedAuthUnauthorized,
              cardUrl: officialV017StableAudioOpenSmallRepo.cardUrl,
              statusCode: 401,
              diagnostics: 'unauthorized',
            ),
          ),
        );
        await catalog.submitGatedToken(_secretToken);
        final transfer = EditorModelPackTransferController(
          catalog: catalog,
          delegate: delegate,
        );
        await tester.pumpWidget(_host(catalog: catalog, transfer: transfer));
        await tester.pumpAndSettle();
        if (find.byKey(ModelPackManagerPanel.statusBadgeKey).evaluate().isEmpty) {
          await tester.tap(find.text('Model packs and AI capability readiness'));
          await tester.pumpAndSettle();
        }

        for (final key in <Key>[
          Key('model-pack-install-$packWhisperBase'),
          Key('model-pack-resume-$packWhisperBase'),
          Key('model-pack-pause-$packWhisperBase'),
          Key('model-pack-cancel-$packWhisperBase'),
          Key('model-pack-uninstall-$packWhisperBase'),
          const Key('gated-token-submit'),
          ModelPackManagerPanel.copySummaryKey,
        ]) {
          final node = tester.getSemantics(find.byKey(key));
          expect(
            node.flagsCollection.isButton,
            isTrue,
            reason: '$key should expose Semantics(button: true)',
          );
        }

        expect(
          tester
              .getSemantics(
                find.byKey(Key('model-pack-install-$packWhisperBase')),
              )
              .flagsCollection
              .isEnabled,
          Tristate.isTrue,
        );
        expect(
          tester
              .getSemantics(
                find.byKey(Key('model-pack-pause-$packWhisperBase')),
              )
              .flagsCollection
              .isEnabled,
          Tristate.isFalse,
        );

        for (final liveKey in <Key>[
          const Key('model-pack-license-banner'),
          const Key('model-pack-disk-banner'),
          const Key('gated-error'),
        ]) {
          final liveNode = tester.getSemantics(find.byKey(liveKey));
          expect(
            liveNode.flagsCollection.isLiveRegion,
            isTrue,
            reason: '$liveKey should expose Semantics(liveRegion: true)',
          );
        }
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'T3: zero-clock deterministic summary never leaks token, copies to clipboard & auto-resets without Timer',
    (tester) async {
      final semantics = tester.ensureSemantics();
      String? clipboardText;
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
        final catalog = EditorModelCatalogController(
          packStatuses: <String, ModelPackUiStatus>{
            packWhisperBase: ModelPackUiStatus.ready,
          },
          gatedPort: _M36ScriptedGatedPort(
            GatedTokenAttemptResult(
              errorCode: gatedAuthUnauthorized,
              cardUrl: officialV017StableAudioOpenSmallRepo.cardUrl,
              statusCode: 401,
              diagnostics: 'Bearer $_secretToken',
            ),
          ),
        );
        await catalog.submitGatedToken(_secretToken);

        final s1 = ModelPackManagerPanel.buildDeterministicCatalogSummary(
          catalog,
        );
        final s2 = ModelPackManagerPanel.buildDeterministicCatalogSummary(
          catalog,
        );
        expect(s1, equals(s2));
        expect(s1, contains('packCount=13'));
        expect(s1, contains('readyPackCount=1'));
        expect(s1, contains('gatedErrorCode=$gatedAuthUnauthorized'));
        expect(s1, isNot(contains(_secretToken)));
        for (final lock in ModelPackManagerPanel.permanentHonestyLocks) {
          expect(s1, contains(lock));
        }

        String? callbackSummary;
        await tester.pumpWidget(
          _host(
            catalog: catalog,
            onSummaryCopied: (value) => callbackSummary = value,
          ),
        );
        await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
        await tester.pumpAndSettle();

        expect(find.byKey(ModelPackManagerPanel.copiedNoticeKey), findsNothing);
        await tester.ensureVisible(
          find.byKey(ModelPackManagerPanel.copySummaryKey),
        );
        await tester.tap(find.byKey(ModelPackManagerPanel.copySummaryKey));
        await tester.pumpAndSettle();

        expect(clipboardText, equals(s1));
        expect(callbackSummary, equals(s1));
        expect(
          find.byKey(ModelPackManagerPanel.copiedNoticeKey),
          findsOneWidget,
        );
        expect(
          tester
              .getSemantics(find.byKey(ModelPackManagerPanel.copiedNoticeKey))
              .flagsCollection
              .isLiveRegion,
          isTrue,
        );

        // Route 1: catalog state mutation auto-resets without Timer
        catalog.setPackStatus(packDemucsHtdemucs, ModelPackUiStatus.ready);
        await tester.pumpAndSettle();
        expect(find.byKey(ModelPackManagerPanel.copiedNoticeKey), findsNothing);

        // Copy again, then verify Route 2: didUpdateWidget swaps controller and resets
        await tester.ensureVisible(
          find.byKey(ModelPackManagerPanel.copySummaryKey),
        );
        await tester.tap(find.byKey(ModelPackManagerPanel.copySummaryKey));
        await tester.pumpAndSettle();
        expect(
          find.byKey(ModelPackManagerPanel.copiedNoticeKey),
          findsOneWidget,
        );

        final secondCatalog = EditorModelCatalogController();
        await tester.pumpWidget(_host(catalog: secondCatalog));
        await tester.pumpAndSettle();
        expect(find.byKey(ModelPackManagerPanel.copiedNoticeKey), findsNothing);
      } finally {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'T4: zero RenderFlex overflow, EditingBayTokens dark cards & >=48x48dp touch targets across 3 viewports',
    (tester) async {
      final viewports = <Size>[
        const Size(1280, 800),
        const Size(390, 844),
        const Size(844, 390),
      ];
      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final delegate = _M36TransferDelegate();
        final catalog = EditorModelCatalogController();
        final transfer = EditorModelPackTransferController(
          catalog: catalog,
          delegate: delegate,
        );

        await tester.pumpWidget(_host(catalog: catalog, transfer: transfer));
        await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        for (final key in <Key>[
          Key('model-pack-install-$packWhisperBase'),
          Key('model-pack-resume-$packWhisperBase'),
          Key('model-pack-pause-$packWhisperBase'),
          Key('model-pack-cancel-$packWhisperBase'),
          Key('model-pack-uninstall-$packWhisperBase'),
          const Key('gated-token-submit'),
          ModelPackManagerPanel.copySummaryKey,
        ]) {
          final box = tester.getSize(find.byKey(key));
          expect(
            box.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width < 48dp on $size',
          );
          expect(
            box.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height < 48dp on $size',
          );
        }
      }
    },
  );

  test(
    'T5: static Web-safe, redline & 5 permanentHonestyLocks guard on model_pack_manager.dart',
    () {
      expect(
        ModelPackManagerPanel.permanentHonestyLocks,
        equals(const <String>[
          'tokenNeverStored=true',
          'v017DigestsNotInvented=true',
          'commercialLicenseGranted=false',
          'manualEditingAlwaysAvailable=true',
          'verifiedOnCloudLinuxOnly=true',
        ]),
      );

      final source = File('lib/model_pack_manager.dart').readAsStringSync();
      final codeLines = source
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');

      for (final forbidden in const <String>[
        'package:flutter/material.dart',
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:studio_sdk/studio_sdk.dart',
        'Color(0x',
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer.',
      ]) {
        expect(
          codeLines,
          isNot(contains(forbidden)),
          reason: 'model_pack_manager.dart must not contain $forbidden',
        );
      }
    },
  );
}
