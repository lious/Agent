/// Display-only I-005 / s3 selection and drag presentation.
/// Long-press enters multi-select, pinch-zoom does not edit,
/// SetSelection only changes Viewport, pointer move is ghost-only,
/// and Escape does not write.
///
/// Not a mobile gesture runtime, not an OS clipboard, not
/// auto-close, not a Flutter widget-tree rewrite, and not a
/// re-qualification of Increment 3.02 CommandClampAdmission.
library;

import 'package:studio_contracts/studio_contracts.dart';

const mobileGestureRuntimeNotOpened = 'MOBILE_GESTURE_RUNTIME_NOT_OPENED';
const pinchZoomIsNotEdit = 'PINCH_ZOOM_IS_NOT_EDIT';
const selectionViewportOnly = 'SELECTION_VIEWPORT_ONLY';
const pointerMoveIsGhostOnly = 'POINTER_MOVE_IS_GHOST_ONLY';
const escapeDoesNotWrite = 'ESCAPE_DOES_NOT_WRITE';
const osClipboardNotInvented = 'OS_CLIPBOARD_NOT_INVENTED';
const autoCloseNotInvented = 'AUTO_CLOSE_NOT_INVENTED';

enum SelectionDragAvailability { admitted, refused }

final class SelectionDragTechniqueView {
  const SelectionDragTechniqueView({
    required this.id,
    required this.availability,
    this.reasonCode,
  });

  final String id;
  final SelectionDragAvailability availability;
  final String? reasonCode;
  bool get presentedAsAvailable =>
      availability == SelectionDragAvailability.admitted;
}

final class SelectionDragView {
  SelectionDragView({required List<SelectionDragTechniqueView> techniques})
    : techniques = List.unmodifiable(techniques);

  final List<SelectionDragTechniqueView> techniques;

  bool get clickShiftMultiSelectSpecified => true;
  bool get longPressEntersMultiSelect => true;
  bool get longPressRuntimeOpened => false;
  bool get pinchZoomIsEdit => false;
  bool get pinchZoomRuntimeOpened => false;
  bool get setSelectionChangesViewportOnly => true;
  bool get setSelectionIsDocumentOperation => false;
  bool get setSelectionForgesRevision => false;
  bool get beginDragFixesBaseRevision => true;
  bool get pointerMoveIsGhostOnly => true;
  bool get pointerMoveWritesDocument => false;
  bool get commitOnPointerReleaseOnly => true;
  bool get escapeWrites => false;
  bool get osClipboardInvented => false;
  bool get autoCloseInvented => false;
  bool get commandClampAdmissionRequalified => false;
  bool get frozenS3SuiteRewritten => false;
  bool get mobileGestureRuntimeInvented => false;
  bool get widgetTreeInvented => false;
  bool get semanticTreeWidgetInvented => false;
  bool get foundationAppRewritten => false;
  bool get i004AssetAttachOpened => false;
  bool get imageDocumentOperatorsInvented => false;
  bool get trimPlannerSurfaceAdded => false;
  bool get videoMutedSoloOpened => false;
  bool get lumaWipeRuntimeOpened => false;
  bool get i059Opened => false;
  bool get i060Opened => false;
  String get inversePatchKind => 'restoreSnapshot';
  int get documentWrites => 0;
  int get userVersion => 9;

  SelectionDragTechniqueView technique(String id) =>
      techniques.firstWhere((t) => t.id == id);
}

final class SelectionDragDisplay {
  const SelectionDragDisplay();

  SelectionDragView present() {
    return SelectionDragView(
      techniques: const [
        SelectionDragTechniqueView(
          id: 'clickShiftMultiSelect',
          availability: SelectionDragAvailability.admitted,
        ),
        SelectionDragTechniqueView(
          id: 'longPressMultiSelect',
          availability: SelectionDragAvailability.admitted,
        ),
        SelectionDragTechniqueView(
          id: 'longPressRuntime',
          availability: SelectionDragAvailability.refused,
          reasonCode: mobileGestureRuntimeNotOpened,
        ),
        SelectionDragTechniqueView(
          id: 'pinchZoomEdit',
          availability: SelectionDragAvailability.refused,
          reasonCode: pinchZoomIsNotEdit,
        ),
        SelectionDragTechniqueView(
          id: 'setSelectionViewport',
          availability: SelectionDragAvailability.admitted,
        ),
        SelectionDragTechniqueView(
          id: 'setSelectionDocumentWrite',
          availability: SelectionDragAvailability.refused,
          reasonCode: selectionViewportOnly,
        ),
        SelectionDragTechniqueView(
          id: 'beginDragFixedBaseRevision',
          availability: SelectionDragAvailability.admitted,
        ),
        SelectionDragTechniqueView(
          id: 'pointerMoveGhost',
          availability: SelectionDragAvailability.admitted,
        ),
        SelectionDragTechniqueView(
          id: 'pointerMoveDocumentWrite',
          availability: SelectionDragAvailability.refused,
          reasonCode: pointerMoveIsGhostOnly,
        ),
        SelectionDragTechniqueView(
          id: 'escapeWrite',
          availability: SelectionDragAvailability.refused,
          reasonCode: escapeDoesNotWrite,
        ),
        SelectionDragTechniqueView(
          id: 'osClipboard',
          availability: SelectionDragAvailability.refused,
          reasonCode: osClipboardNotInvented,
        ),
        SelectionDragTechniqueView(
          id: 'autoClose',
          availability: SelectionDragAvailability.refused,
          reasonCode: autoCloseNotInvented,
        ),
      ],
    );
  }

  Never refuseMobileGestureRuntime() {
    throw const StudioException(mobileGestureRuntimeNotOpened);
  }

  Never refusePinchZoomAsEdit() {
    throw const StudioException(pinchZoomIsNotEdit);
  }

  Never refuseSetSelectionDocumentWrite() {
    throw const StudioException(selectionViewportOnly, 'document');
  }

  Never refuseForgedRevision() {
    throw const StudioException(selectionViewportOnly, 'revision');
  }

  Never refusePointerMoveDocumentWrite() {
    throw const StudioException(pointerMoveIsGhostOnly);
  }

  Never refuseEscapeWrite() {
    throw const StudioException(escapeDoesNotWrite);
  }

  Never refuseOsClipboard() {
    throw const StudioException(osClipboardNotInvented);
  }

  Never refuseAutoClose() {
    throw const StudioException(autoCloseNotInvented);
  }
}
