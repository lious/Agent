/// Increment 4.85 HDR color capability and tone-map confirmation panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// This is a code-layer numerical HDR preview. It is not an I-059 or
/// V-006 qualification and does not claim appearance measurement.
library;

import 'package:material_ui/material_ui.dart';

import 'inspector_status_panels_i18n.dart';
import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorHdrColorController extends ChangeNotifier {
  EditorHdrColorController({HdrColorPipeline? pipeline})
    : pipeline = pipeline ?? HdrColorPipeline();

  final HdrColorPipeline pipeline;
  ToneMapOperator operator = ToneMapOperator.bt2390Eetf;
  double targetSdrPeakNits = 100;
  bool confirmed = false;
  ToneMapReceipt? lastReceipt;
  Object? lastError;

  bool get i059Claimed => pipeline.i059Claimed;
  bool get v006Claimed => pipeline.v006Claimed;
  bool get appearanceQualified => pipeline.appearanceQualified;
  bool get hdrDisplayVerifiedOnHost => pipeline.hdrDisplayVerifiedOnHost;
  String get hostLabel => pipeline.display.hostLabel;
  String get sourceLabel => pipeline.source.label;

  ToneMapRequest get request => ToneMapRequest(
    operator: operator,
    targetSdrPeakNits: targetSdrPeakNits,
    confirmed: confirmed,
  );

  void selectOperator(ToneMapOperator value) {
    operator = value;
    lastReceipt = null;
    lastError = null;
    notifyListeners();
  }

  void setTargetPeak(double nits) {
    targetSdrPeakNits = nits;
    lastReceipt = null;
    lastError = null;
    notifyListeners();
  }

  void setConfirmed(bool value) {
    confirmed = value;
    lastError = null;
    notifyListeners();
  }

  void previewToSdr() {
    lastError = null;
    try {
      lastReceipt = pipeline.previewToSdr(request);
    } catch (error) {
      lastError = error;
      lastReceipt = null;
    }
    notifyListeners();
  }

  void exportSdr() {
    lastError = null;
    try {
      lastReceipt = pipeline.exportSdr(request);
    } catch (error) {
      lastError = error;
      lastReceipt = null;
    }
    notifyListeners();
  }

  String? get lastErrorCode =>
      lastError is StudioException ? (lastError as StudioException).code : null;
}

class HdrColorCapabilityPanel extends StatelessWidget {
  const HdrColorCapabilityPanel({super.key, required this.controller});

  final EditorHdrColorController controller;

  static ButtonStyle _panelActionStyle(
    EditingBayPalette palette, {
    required bool active,
  }) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      backgroundColor: Color(
        active ? palette.accent : palette.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? palette.onAccent : palette.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? palette.accent : palette.hairline,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  static Widget _framedSection({
    required EditingBayPalette palette,
    required Widget child,
    int? borderToken,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: Color(palette.surfaceRaised),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Color(borderToken ?? palette.hairline)),
          borderRadius: BorderRadius.circular(10),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
    );
  }

  static String _operatorLabel(ToneMapOperator operator) => switch (operator) {
    ToneMapOperator.reinhard => 'Reinhard',
    ToneMapOperator.hable => 'Hable',
    ToneMapOperator.bt2390Eetf => 'BT.2390 EETF',
  };

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = InspectorStatusPanelsI18n.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isTarget100 = (controller.targetSdrPeakNits - 100).abs() < 0.5;
        final isTarget203 = (controller.targetSdrPeakNits - 203).abs() < 0.5;
        final summaryStatusToken = controller.confirmed
            ? palette.statusOk
            : palette.statusWarn;
        final summaryLabel =
            '${_operatorLabel(controller.operator)} · '
            '${controller.targetSdrPeakNits.toStringAsFixed(0)} nits · '
            '${i18n.hdrConfirmState(controller.confirmed)}';

        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.hdrColor,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.hdrColor),
            key: const Key('hdr-color-capability-panel'),
            title: Text(i18n.hdrTitle()),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('i059-honesty-badge'),
                  title: Text(i18n.hdrHonestyTitle()),
                  subtitle: Text(i18n.hdrHonestySubtitle()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    key: const Key('hdr-active-summary-badge'),
                    decoration: BoxDecoration(
                      color: Color(palette.surfaceRaised),
                      border: Border.all(color: Color(summaryStatusToken)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Directionality(
                        key: const Key('a45-hdr-technical-ltr'),
                        textDirection: TextDirection.ltr,
                        child: Text(
                          summaryLabel,
                          style: TextStyle(
                            color: Color(summaryStatusToken),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _framedSection(
                palette: palette,
                child: ListTile(
                  key: const Key('hdr-source-label'),
                  title: Text('${i18n.hdrSourcePrefix()}${controller.sourceLabel}'),
                  subtitle: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '10-bit, MaxCLL ${controller.pipeline.source.mastering.maxCllNits.toStringAsFixed(0)} nits, '
                      'MaxFALL ${controller.pipeline.source.mastering.maxFallNits.toStringAsFixed(0)} nits',
                    ),
                  ),
                ),
              ),
              _framedSection(
                palette: palette,
                child: ListTile(
                  key: const Key('hdr-host-capability'),
                  title: Text('${i18n.hdrHostPrefix()}${controller.hostLabel}'),
                  subtitle: Text(i18n.hdrHostSubtitle()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final operator in ToneMapOperator.values)
                      OutlinedButton(
                        key: Key('hdr-operator-${operator.name}'),
                        style: _panelActionStyle(
                          palette,
                          active: controller.operator == operator,
                        ),
                        onPressed: () => controller.selectOperator(operator),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(_operatorLabel(operator)),
                        ),
                      ),
                    OutlinedButton(
                      key: const Key('hdr-target-100'),
                      style: _panelActionStyle(palette, active: isTarget100),
                      onPressed: () => controller.setTargetPeak(100),
                      child: Text(i18n.hdrTargetNits(100)),
                    ),
                    OutlinedButton(
                      key: const Key('hdr-target-203'),
                      style: _panelActionStyle(palette, active: isTarget203),
                      onPressed: () => controller.setTargetPeak(203),
                      child: Text(i18n.hdrTargetNits(203)),
                    ),
                  ],
                ),
              ),
              _framedSection(
                palette: palette,
                borderToken: summaryStatusToken,
                child: SwitchListTile(
                  key: const Key('hdr-tonemap-confirm'),
                  title: Text(i18n.hdrConfirmSwitch()),
                  value: controller.confirmed,
                  onChanged: controller.setConfirmed,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      key: const Key('hdr-preview-sdr'),
                      style: _panelActionStyle(
                        palette,
                        active: controller.confirmed,
                      ),
                      onPressed: controller.previewToSdr,
                      child: Text(i18n.hdrPreviewSdr()),
                    ),
                    OutlinedButton(
                      key: const Key('hdr-export-sdr'),
                      style: _panelActionStyle(palette, active: false),
                      onPressed: controller.exportSdr,
                      child: Text(i18n.hdrExportSdr()),
                    ),
                  ],
                ),
              ),
              if (controller.lastErrorCode != null)
                _framedSection(
                  palette: palette,
                  borderToken: palette.statusError,
                  child: ListTile(
                    key: const Key('hdr-tonemap-error'),
                    title: Text(
                      controller.lastErrorCode!,
                      style: TextStyle(
                        color: Color(palette.statusError),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              if (controller.lastReceipt != null)
                _framedSection(
                  palette: palette,
                  borderToken: palette.statusOk,
                  child: ListTile(
                    key: const Key('hdr-eetf-readout'),
                    title: Text(
                      i18n.hdrEetfPreviewTitle(),
                      style: TextStyle(
                        color: Color(palette.statusOk),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(_curveText(controller.lastReceipt!)),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  static String _curveText(ToneMapReceipt receipt) {
    final points = receipt.curve
        .map(
          (sample) =>
              '${sample.inputNits.toStringAsFixed(0)}→${sample.outputNits.toStringAsFixed(2)} nits',
        )
        .join(', ');
    return '${receipt.operator.name} @ ${receipt.targetSdrPeakNits.toStringAsFixed(0)} nits: $points';
  }
}
