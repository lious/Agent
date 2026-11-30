import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/selection_drag_display.dart';
import 'package:test/test.dart';

Matcher failsCode(String code) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', code));

void expectClosed(SelectionDragView view) {
  expect(view.longPressRuntimeOpened, isFalse);
  expect(view.pinchZoomRuntimeOpened, isFalse);
  expect(view.pinchZoomIsEdit, isFalse);
  expect(view.setSelectionIsDocumentOperation, isFalse);
  expect(view.setSelectionForgesRevision, isFalse);
  expect(view.pointerMoveWritesDocument, isFalse);
  expect(view.escapeWrites, isFalse);
  expect(view.osClipboardInvented, isFalse);
  expect(view.autoCloseInvented, isFalse);
  expect(view.mobileGestureRuntimeInvented, isFalse);
  expect(view.commandClampAdmissionRequalified, isFalse);
  expect(view.frozenS3SuiteRewritten, isFalse);
  expect(view.widgetTreeInvented, isFalse);
  expect(view.semanticTreeWidgetInvented, isFalse);
  expect(view.foundationAppRewritten, isFalse);
  expect(view.i004AssetAttachOpened, isFalse);
  expect(view.trimPlannerSurfaceAdded, isFalse);
  expect(view.videoMutedSoloOpened, isFalse);
  expect(view.inversePatchKind, 'restoreSnapshot');
  expect(view.documentWrites, 0);
  expect(view.userVersion, 9);
}

void main() {
  const display = SelectionDragDisplay();

  test('long-press is specified multi-select and is not an opened gesture runtime; pinch-zoom is not an edit', () {
    final view = display.present();
    expect(view.clickShiftMultiSelectSpecified, isTrue);
    expect(view.longPressEntersMultiSelect, isTrue);
    expect(view.technique('longPressMultiSelect').presentedAsAvailable, isTrue);
    expect(view.longPressRuntimeOpened, isFalse);
    expect(view.technique('longPressRuntime').presentedAsAvailable, isFalse);
    expect(view.pinchZoomIsEdit, isFalse);
    expect(view.pinchZoomRuntimeOpened, isFalse);
    expect(view.technique('pinchZoomEdit').presentedAsAvailable, isFalse);
    expect(
      display.refuseMobileGestureRuntime,
      failsCode(mobileGestureRuntimeNotOpened),
    );
    expect(display.refusePinchZoomAsEdit, failsCode(pinchZoomIsNotEdit));
    expectClosed(view);
  });

  test('SetSelection is Viewport-only and must not write a document or forge a revision', () {
    final view = display.present();
    expect(view.setSelectionChangesViewportOnly, isTrue);
    expect(view.setSelectionIsDocumentOperation, isFalse);
    expect(view.setSelectionForgesRevision, isFalse);
    expect(view.technique('setSelectionViewport').presentedAsAvailable, isTrue);
    expect(
      view.technique('setSelectionDocumentWrite').presentedAsAvailable,
      isFalse,
    );
    expect(view.documentWrites, 0);
    expect(
      display.refuseSetSelectionDocumentWrite,
      failsCode(selectionViewportOnly),
    );
    expect(display.refuseForgedRevision, failsCode(selectionViewportOnly));
    expectClosed(view);
  });

  test('pointer move is ghost-only; Escape does not write; BeginDrag fixes baseRevision', () {
    final view = display.present();
    expect(view.pointerMoveIsGhostOnly, isTrue);
    expect(view.pointerMoveWritesDocument, isFalse);
    expect(view.commitOnPointerReleaseOnly, isTrue);
    expect(view.escapeWrites, isFalse);
    expect(view.beginDragFixesBaseRevision, isTrue);
    expect(view.technique('pointerMoveGhost').presentedAsAvailable, isTrue);
    expect(
      view.technique('beginDragFixedBaseRevision').presentedAsAvailable,
      isTrue,
    );
    expect(
      view.technique('pointerMoveDocumentWrite').presentedAsAvailable,
      isFalse,
    );
    expect(view.technique('escapeWrite').presentedAsAvailable, isFalse);
    expect(
      display.refusePointerMoveDocumentWrite,
      failsCode(pointerMoveIsGhostOnly),
    );
    expect(display.refuseEscapeWrite, failsCode(escapeDoesNotWrite));
    expectClosed(view);
  });

  test('OS clipboard and auto-close are not invented; InversePatch stays restoreSnapshot', () {
    final view = display.present();
    expect(view.osClipboardInvented, isFalse);
    expect(view.autoCloseInvented, isFalse);
    expect(view.technique('osClipboard').presentedAsAvailable, isFalse);
    expect(view.technique('autoClose').presentedAsAvailable, isFalse);
    expect(view.inversePatchKind, 'restoreSnapshot');
    expect(display.refuseOsClipboard, failsCode(osClipboardNotInvented));
    expect(display.refuseAutoClose, failsCode(autoCloseNotInvented));
    expectClosed(view);
  });

  test(
    'display does not invent a widget tree or requalify CommandClampAdmission',
    () {
      final view = display.present();
      expect(view.widgetTreeInvented, isFalse);
      expect(view.foundationAppRewritten, isFalse);
      expect(view.commandClampAdmissionRequalified, isFalse);
      expect(view.frozenS3SuiteRewritten, isFalse);
      expect(view.i004AssetAttachOpened, isFalse);
      expectClosed(view);
    },
  );
}
