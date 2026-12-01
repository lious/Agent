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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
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
              ListTile(
                key: const Key('hdr-source-label'),
                title: Text('Source: ${controller.sourceLabel}'),
                subtitle: Text(
                  '10-bit, MaxCLL ${controller.pipeline.source.mastering.maxCllNits.toStringAsFixed(0)} nits, '
                  'MaxFALL ${controller.pipeline.source.mastering.maxFallNits.toStringAsFixed(0)} nits',
                ),
              ),
              ListTile(
                key: const Key('hdr-host-capability'),
                title: Text('Host display: ${controller.hostLabel}'),
                subtitle: const Text(
                  'Wide-gamut and 10-bit pipeline are unverified. V-006=advanced-color is unmet.',
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final operator in ToneMapOperator.values)
                    OutlinedButton(
                      key: Key('hdr-operator-${operator.name}'),
                      onPressed: () => controller.selectOperator(operator),
                      child: Text(switch (operator) {
                        ToneMapOperator.reinhard => 'Reinhard',
                        ToneMapOperator.hable => 'Hable',
                        ToneMapOperator.bt2390Eetf => 'BT.2390 EETF',
                      }),
                    ),
                  OutlinedButton(
                    key: const Key('hdr-target-100'),
                    onPressed: () => controller.setTargetPeak(100),
                    child: const Text('Target 100 nits'),
                  ),
                  OutlinedButton(
                    key: const Key('hdr-target-203'),
                    onPressed: () => controller.setTargetPeak(203),
                    child: const Text('Target 203 nits'),
                  ),
                ],
              ),
              SwitchListTile(
                key: const Key('hdr-tonemap-confirm'),
                title: const Text(
                  'I confirm this HDR-to-SDR tone-map operator and target peak',
                ),
                value: controller.confirmed,
                onChanged: controller.setConfirmed,
              ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: const Key('hdr-preview-sdr'),
                    onPressed: controller.previewToSdr,
                    child: const Text('Preview tone-map to SDR'),
                  ),
                  OutlinedButton(
                    key: const Key('hdr-export-sdr'),
                    onPressed: controller.exportSdr,
                    child: const Text('Export tone-map to SDR'),
                  ),
                ],
              ),
              if (controller.lastErrorCode != null)
                ListTile(
                  key: const Key('hdr-tonemap-error'),
                  title: Text(controller.lastErrorCode!),
                ),
              if (controller.lastReceipt != null)
                ListTile(
                  key: const Key('hdr-eetf-readout'),
                  title: const Text('Numerical EETF preview'),
                  subtitle: Text(_curveText(controller.lastReceipt!)),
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
