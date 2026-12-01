import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/model_pack_transfer.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

final class ScriptedTransferDelegate implements ModelPackTransferDelegate {
  ScriptedTransferDelegate({
    this.availableDiskBytes = 1 << 40,
    this.chunkBytes = 25,
    this.failUninstall = false,
  });

  int availableDiskBytes;
  int chunkBytes;
  bool failUninstall;
  final totals = <String, int>{packWhisperBase: 100};
  final staged = <String, int>{};
  final installed = <String, int>{};
  int installCalls = 0;
  int uninstallCalls = 0;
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
    installCalls += 1;
    final total = totals[packId] ?? 0;
    var offset = staged[packId] ?? 0;
    final resumedFrom = offset;
    var stopped = false;
    cancelled.then((_) => stopped = true);
    paused.then((_) => stopped = true);
    void emit() {
      onProgress(
        ModelPackTransferProgress(
          packId: packId,
          phase: ModelPackTransferPhase.downloading,
          downloadedBytes: offset,
          totalBytes: total,
          resumedFromBytes: resumedFrom,
        ),
      );
    }

    emit();
    while (offset < total) {
      gate = Completer<void>();
      await gate!.future;
      if (stopped) {
        staged[packId] = offset;
        return;
      }
      offset = offset + chunkBytes > total ? total : offset + chunkBytes;
      staged[packId] = offset;
      emit();
    }
    installed[packId] = total;
  }

  @override
  Future<void> cancelTransfer(String packId) async {}

  @override
  Future<int> uninstallPack(String packId) async {
    uninstallCalls += 1;
    if (failUninstall) {
      throw const StudioException(modelPackBusy, 'uninstall');
    }
    final reclaimed = installed.remove(packId) ?? totals[packId] ?? 0;
    staged.remove(packId);
    availableDiskBytes += reclaimed;
    return reclaimed;
  }
}

Widget _host({
  required EditorModelCatalogController catalog,
  required EditorModelPackTransferController transfer,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: ModelPackManagerPanel(
          controller: catalog,
          transfer: transfer,
        ),
      ),
    ),
  );
}

void main() {
  test('disk-space preflight refuses with official code and 0 bytes transferred',
      () async {
    final catalog = EditorModelCatalogController();
    final delegate = ScriptedTransferDelegate(availableDiskBytes: 10);
    final transfer = EditorModelPackTransferController(
      catalog: catalog,
      delegate: delegate,
    );
    await transfer.installOrResume(packWhisperBase);
    final progress = transfer.progressFor(packWhisperBase);
    expect(progress.phase, ModelPackTransferPhase.failed);
    expect(progress.errorCode, modelPackDiskInsufficient);
    expect(progress.errorCode, 'MODEL_PACK_DISK_INSUFFICIENT');
    expect(progress.downloadedBytes, 0);
    expect(progress.requiredDiskBytes, officialStudioPackPins[packWhisperBase]!.sizeBytes);
    expect(progress.requiredDiskBytes, greaterThan(10));
    expect(progress.availableDiskBytes, 10);
    expect(delegate.installCalls, 0);
    expect(transfer.transferInvocationCount, 0);
    expect(catalog.entryFor(packWhisperBase).status, ModelPackUiStatus.notInstalled);
    expect(transfer.manualEditingAvailable, isTrue);
    transfer.dispose();
  });

  testWidgets(
    'install streams progress, pause/cancel stay resumable, resume reaches ready',
    (tester) async {
      final catalog = EditorModelCatalogController();
      final delegate = ScriptedTransferDelegate();
      final transfer = EditorModelPackTransferController(
        catalog: catalog,
        delegate: delegate,
      );
      await tester.pumpWidget(_host(catalog: catalog, transfer: transfer));
      await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(Key('model-pack-install-$packWhisperBase')),
      );
      expect(find.byKey(Key('model-pack-install-$packWhisperBase')), findsOneWidget);
      expect(find.byKey(Key('model-pack-pause-$packWhisperBase')), findsOneWidget);

      final installing = transfer.installOrResume(packWhisperBase);
      await tester.pump();
      await tester.pump();
      var waited = 0;
      while ((delegate.gate == null || delegate.gate!.isCompleted) && waited < 20) {
        await tester.pump();
        waited += 1;
      }
      expect(delegate.installCalls, 1);
      expect(find.byKey(Key('model-pack-progress-$packWhisperBase')), findsOneWidget);
      expect(
        find.byKey(Key('model-pack-transfer-status-$packWhisperBase')),
        findsOneWidget,
      );
      delegate.release();
      await tester.pump();
      await tester.pump();
      expect(transfer.progressFor(packWhisperBase).downloadedBytes, 25);
      expect(transfer.progressFor(packWhisperBase).resumedFromBytes, 0);

      await tester.tap(find.byKey(Key('model-pack-pause-$packWhisperBase')));
      await tester.pump();
      delegate.release();
      await installing;
      await tester.pump();
      expect(transfer.progressFor(packWhisperBase).phase, ModelPackTransferPhase.paused);
      expect(transfer.progressFor(packWhisperBase).downloadedBytes, 25);
      expect(catalog.entryFor(packWhisperBase).status, isNot(ModelPackUiStatus.ready));

      await tester.ensureVisible(
        find.byKey(Key('model-pack-resume-$packWhisperBase')),
      );
      final resuming = transfer.installOrResume(packWhisperBase);
      await tester.pump();
      await tester.pump();
      expect(transfer.progressFor(packWhisperBase).resumedFromBytes, 25);
      var guard = 0;
      while (catalog.entryFor(packWhisperBase).status != ModelPackUiStatus.ready &&
          guard < 8) {
        delegate.release();
        await tester.pump();
        guard += 1;
      }
      await resuming;
      await tester.pump();
      expect(catalog.entryFor(packWhisperBase).status, ModelPackUiStatus.ready);
      expect(transfer.progressFor(packWhisperBase).phase, ModelPackTransferPhase.idle);
      expect(transfer.progressFor(packWhisperBase).downloadedBytes, greaterThanOrEqualTo(100));
      expect(transfer.manualEditingAvailable, isTrue);
      transfer.dispose();
    },
  );

  testWidgets(
    'uninstall ready pack reclaims bytes and leaves manual editing unblocked',
    (tester) async {
      final catalog = EditorModelCatalogController(
        packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
      );
      final delegate = ScriptedTransferDelegate()
        ..installed[packWhisperBase] = 100
        ..availableDiskBytes = 50;
      final transfer = EditorModelPackTransferController(
        catalog: catalog,
        delegate: delegate,
      );
      await tester.pumpWidget(_host(catalog: catalog, transfer: transfer));
      await tester.tap(find.byKey(const Key('model-pack-manager-panel')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(Key('model-pack-uninstall-$packWhisperBase')),
      );
      await tester.tap(find.byKey(Key('model-pack-uninstall-$packWhisperBase')));
      await tester.pump();
      await tester.pump();
      expect(catalog.entryFor(packWhisperBase).status, ModelPackUiStatus.notInstalled);
      expect(transfer.lastReclaimedBytes, 100);
      expect(transfer.lastAvailableDiskBytes, 150);
      expect(find.byKey(const Key('model-pack-disk-banner')), findsOneWidget);
      expect(
        find.byKey(const Key('model-pack-transfer-manual-edit')),
        findsOneWidget,
      );
      expect(transfer.manualEditingAvailable, isTrue);
      expect(catalog.manualEditingAvailable, isTrue);
      transfer.dispose();
    },
  );

  test('failed uninstall keeps the previous ready state', () async {
    final catalog = EditorModelCatalogController(
      packStatuses: {packWhisperBase: ModelPackUiStatus.ready},
    );
    final delegate = ScriptedTransferDelegate(failUninstall: true)
      ..installed[packWhisperBase] = 100;
    final transfer = EditorModelPackTransferController(
      catalog: catalog,
      delegate: delegate,
    );
    await transfer.uninstall(packWhisperBase);
    expect(catalog.entryFor(packWhisperBase).status, ModelPackUiStatus.ready);
    expect(transfer.progressFor(packWhisperBase).phase, ModelPackTransferPhase.failed);
    expect(transfer.manualEditingAvailable, isTrue);
    transfer.dispose();
  });

  test('V-017 ungated install refuses without a transfer', () async {
    final catalog = EditorModelCatalogController();
    final delegate = ScriptedTransferDelegate();
    final transfer = EditorModelPackTransferController(
      catalog: catalog,
      delegate: delegate,
    );
    await transfer.installOrResume(v017CatalogId);
    expect(transfer.lastErrorCode, gatedTokenRequired);
    expect(delegate.installCalls, 0);
    expect(transfer.progressFor(v017CatalogId).downloadedBytes, 0);
    expect(catalog.v017Entry.status, ModelPackUiStatus.gatedUnpinned);
    transfer.dispose();
  });

  test('web unavailable delegate surfaces LOCAL_RUNTIME_UNAVAILABLE', () async {
    final catalog = EditorModelCatalogController();
    final transfer = EditorModelPackTransferController(
      catalog: catalog,
      delegate: const WebModelPackTransferUnavailableDelegate(),
    );
    await transfer.installOrResume(packWhisperBase);
    expect(transfer.lastErrorCode, localRuntimeUnavailable);
    expect(transfer.lastErrorCode, 'LOCAL_RUNTIME_UNAVAILABLE');
    expect(transfer.transferInvocationCount, 0);
    expect(transfer.progressFor(packWhisperBase).downloadedBytes, 0);
    expect(catalog.entryFor(packWhisperBase).status, ModelPackUiStatus.notInstalled);
    expect(transfer.manualEditingAvailable, isTrue);
    transfer.dispose();
  });
}
