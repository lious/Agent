/// Increment 4.85 HDR color capability and tone-map confirmation panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// This is a code-layer numerical HDR preview. It is not an I-059 or
/// V-006 qualification and does not claim appearance measurement.
library;

import 'package:material_ui/material_ui.dart';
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

  static ButtonStyle _panelActionStyle({required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      backgroundColor: Color(
        active ? EditingBayTokens.accent : EditingBayTokens.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? EditingBayTokens.onAccent : EditingBayTokens.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? EditingBayTokens.accent : EditingBayTokens.hairline,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
  }

  static Widget _framedSection({
    required Widget child,
    int borderToken = EditingBayTokens.hairline,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        color: const Color(EditingBayTokens.surfaceRaised),
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Color(borderToken)),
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
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isTarget100 = (controller.targetSdrPeakNits - 100).abs() < 0.5;
        final isTarget203 = (controller.targetSdrPeakNits - 203).abs() < 0.5;
        final summaryStatusToken = controller.confirmed
            ? EditingBayTokens.statusOk
            : EditingBayTokens.statusWarn;
        final summaryLabel =
            '${_operatorLabel(controller.operator)} · '
            '${controller.targetSdrPeakNits.toStringAsFixed(0)} nits · '
            '${controller.confirmed ? 'Confirmed' : 'Unconfirmed'}';

        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.hdrColor,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.hdrColor),
            key: const Key('hdr-color-capability-panel'),
            title: const Text('HDR / color capability'),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('i059-honesty-badge'),
                  title: const Text(
                    'code-layer numerical HDR / I-059 remains planned',
                  ),
                  subtitle: const Text(
                    'Numerical only. No HDR display is verified on this host, and appearance is not qualified.',
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: DecoratedBox(
                    key: const Key('hdr-active-summary-badge'),
                    decoration: BoxDecoration(
                      color: const Color(EditingBayTokens.surfaceRaised),
                      border: Border.all(color: Color(summaryStatusToken)),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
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
              _framedSection(
                child: ListTile(
                  key: const Key('hdr-source-label'),
                  title: Text('Source: ${controller.sourceLabel}'),
                  subtitle: Text(
                    '10-bit, MaxCLL ${controller.pipeline.source.mastering.maxCllNits.toStringAsFixed(0)} nits, '
                    'MaxFALL ${controller.pipeline.source.mastering.maxFallNits.toStringAsFixed(0)} nits',
                  ),
                ),
              ),
              _framedSection(
                child: ListTile(
                  key: const Key('hdr-host-capability'),
                  title: Text('Host display: ${controller.hostLabel}'),
                  subtitle: const Text(
                    'Wide-gamut and 10-bit pipeline are unverified. V-006=advanced-color is unmet.',
                  ),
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
                          active: controller.operator == operator,
                        ),
                        onPressed: () => controller.selectOperator(operator),
                        child: Text(_operatorLabel(operator)),
                      ),
                    OutlinedButton(
                      key: const Key('hdr-target-100'),
                      style: _panelActionStyle(active: isTarget100),
                      onPressed: () => controller.setTargetPeak(100),
                      child: const Text('Target 100 nits'),
                    ),
                    OutlinedButton(
                      key: const Key('hdr-target-203'),
                      style: _panelActionStyle(active: isTarget203),
                      onPressed: () => controller.setTargetPeak(203),
                      child: const Text('Target 203 nits'),
                    ),
                  ],
                ),
              ),
              _framedSection(
                borderToken: summaryStatusToken,
                child: SwitchListTile(
                  key: const Key('hdr-tonemap-confirm'),
                  title: const Text(
                    'I confirm this HDR-to-SDR tone-map operator and target peak',
                  ),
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
                      style: _panelActionStyle(active: controller.confirmed),
                      onPressed: controller.previewToSdr,
                      child: const Text('Preview tone-map to SDR'),
                    ),
                    OutlinedButton(
                      key: const Key('hdr-export-sdr'),
                      style: _panelActionStyle(active: false),
                      onPressed: controller.exportSdr,
                      child: const Text('Export tone-map to SDR'),
                    ),
                  ],
                ),
              ),
              if (controller.lastErrorCode != null)
                _framedSection(
                  borderToken: EditingBayTokens.statusError,
                  child: ListTile(
                    key: const Key('hdr-tonemap-error'),
                    title: Text(
                      controller.lastErrorCode!,
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusError),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              if (controller.lastReceipt != null)
                _framedSection(
                  borderToken: EditingBayTokens.statusOk,
                  child: ListTile(
                    key: const Key('hdr-eetf-readout'),
                    title: const Text(
                      'Numerical EETF preview',
                      style: TextStyle(
                        color: Color(EditingBayTokens.statusOk),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(_curveText(controller.lastReceipt!)),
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
