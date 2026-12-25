/// Increment 4.83 loudness meter and limiter panel.
/// This library does not import dart:io and can be used by Linux and Web.
/// This is a code-layer DSP preview. It is not a V-024 or I-060
/// qualification and is not enabled on the default export path.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

final class EditorLoudnessMeterController extends ChangeNotifier {
  EditorLoudnessMeterController({LoudnessNormalizer? normalizer})
    : normalizer = normalizer ?? LoudnessNormalizer();

  final LoudnessNormalizer normalizer;
  String fixtureId = 'calibration-20';
  double ceilingDbTp = -1.0;
  LoudnessReading? lastReading;
  NormalizationReport? lastReport;
  Object? lastError;

  LoudnessPreset get preset => normalizer.presets.current;
  bool get canUndoPreset => normalizer.presets.canUndo;
  bool get canRedoPreset => normalizer.presets.canRedo;
  bool get v024Claimed => normalizer.v024Claimed;
  bool get i060Claimed => normalizer.i060Claimed;
  bool get defaultExportUsesLimiter => normalizer.defaultExportUsesLimiter;
  double get maxGainReductionDb => lastReport?.maxGainReductionDb ?? 0;

  AudioBuffer _fixture() {
    switch (fixtureId) {
      case 'silence':
        return GoldenSignals.silence(seconds: 0.5);
      case 'speech':
        return GoldenSignals.speechLikeBurst(seconds: 3.5);
      case 'hot':
        return GoldenSignals.hotMultiTone(seconds: 1.0);
      default:
        return GoldenSignals.calibrationSine20dB(seconds: 3.5);
    }
  }

  void selectPreset(LoudnessPreset preset) {
    lastError = null;
    normalizer.presets.setPreset(preset);
    notifyListeners();
  }

  void undoPreset() {
    normalizer.presets.undo();
    notifyListeners();
  }

  void redoPreset() {
    normalizer.presets.redo();
    notifyListeners();
  }

  void setCeiling(double value) {
    ceilingDbTp = value;
    notifyListeners();
  }

  void selectFixture(String id) {
    fixtureId = id;
    notifyListeners();
  }

  LoudnessReading measure() {
    lastError = null;
    lastReport = null;
    lastReading = normalizer.meter.analyze(_fixture());
    notifyListeners();
    return lastReading!;
  }

  NormalizationReport normalize({bool twoPass = true}) {
    lastError = null;
    try {
      final input = _fixture();
      final result = twoPass
          ? normalizer.normalizeTwoPass(
              input,
              targetLufs: preset.targetLufs,
              ceilingDbTp: ceilingDbTp,
            )
          : normalizer.normalizeSinglePass(
              input,
              targetLufs: preset.targetLufs,
              ceilingDbTp: ceilingDbTp,
            );
      lastReport = result.$2;
      lastReading = result.$2.output;
      notifyListeners();
      return lastReport!;
    } catch (error) {
      lastError = error;
      notifyListeners();
      rethrow;
    }
  }
}

class AudioLoudnessLimiterPanel extends StatelessWidget {
  const AudioLoudnessLimiterPanel({super.key, required this.controller});

  final EditorLoudnessMeterController controller;

  ButtonStyle _panelButtonStyle({required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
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
    );
  }

  Widget _framedSection({required Widget child}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(EditingBayTokens.surfaceRaised),
          border: Border.all(color: const Color(EditingBayTokens.hairline)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final reading = controller.lastReading;
        final report = controller.lastReport;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.audioLoudness,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.audioLoudness),
            key: const Key('audio-loudness-limiter-panel'),
            title: const Text('Loudness and true-peak limiter'),
            subtitle: Text(
              reading == null
                  ? 'No measurement yet · ${controller.preset.label}'
                  : '${reading.display(reading.integratedLufs)} · ${controller.preset.label}',
            ),
            children: [
              EditingBayHonestyFrame(
                child: ListTile(
                  key: Key('loudness-dsp-badge'),
                  title: Text(
                    'code-layer DSP / V-024 and I-060 remain planned',
                  ),
                  subtitle: Text(
                    'This preview uses the same DSP node as export would. The limiter is not on the default export path and is not a V-024 or I-060 pass.',
                  ),
                ),
              ),
              _framedSection(
                child: ListTile(
                  key: const Key('loudness-meter-readout'),
                  title: Text(
                    reading == null
                        ? 'Integrated / Short-term / Momentary: —'
                        : 'I ${reading.display(reading.integratedLufs)} · '
                              'S ${reading.display(reading.shortTermLufs)} · '
                              'M ${reading.display(reading.momentaryLufs)}',
                  ),
                  subtitle: Text(
                    reading == null
                        ? 'True-peak: — · Gain reduction: —'
                        : 'True-peak ${reading.display(reading.truePeakDbTp, unit: 'dBTP')} · '
                              'GR ${controller.maxGainReductionDb.toStringAsFixed(1)} dB · '
                              'ceiling ${controller.ceilingDbTp.toStringAsFixed(1)} dBTP',
                  ),
                ),
              ),
              if (report != null)
                _framedSection(
                  child: ListTile(
                    key: const Key('loudness-normalize-report'),
                    title: Text(
                      report.twoPass
                          ? 'Two-pass normalizer'
                          : 'Single-pass preview',
                    ),
                    subtitle: Text(
                      'target ${report.targetLufs.toStringAsFixed(1)} LUFS · '
                      'gain ${report.appliedNormalizerGainDb.toStringAsFixed(1)} dB · '
                      'manual ${report.manualGainDb.toStringAsFixed(1)} dB · '
                      'reached=${report.targetReached}',
                    ),
                  ),
                ),
              if (controller.lastError != null)
                _framedSection(
                  child: ListTile(
                    key: const Key('loudness-last-error'),
                    title: Text('${controller.lastError}'),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in LoudnessPreset.catalog)
                      OutlinedButton(
                        key: Key('loudness-preset-${preset.id}'),
                        style: _panelButtonStyle(
                          active: controller.preset.id == preset.id,
                        ),
                        onPressed: () => controller.selectPreset(preset),
                        child: Text(
                          '${preset.targetLufs.toStringAsFixed(0)} LUFS',
                        ),
                      ),
                    OutlinedButton(
                      key: const Key('loudness-preset-undo'),
                      style: _panelButtonStyle(active: false),
                      onPressed: controller.canUndoPreset
                          ? controller.undoPreset
                          : null,
                      child: const Text('Undo preset'),
                    ),
                    OutlinedButton(
                      key: const Key('loudness-preset-redo'),
                      style: _panelButtonStyle(active: false),
                      onPressed: controller.canRedoPreset
                          ? controller.redoPreset
                          : null,
                      child: const Text('Redo preset'),
                    ),
                    for (final ceiling in const [-0.5, -1.0, -2.0])
                      OutlinedButton(
                        key: Key('loudness-ceiling-$ceiling'),
                        style: _panelButtonStyle(
                          active: (controller.ceilingDbTp - ceiling).abs() < 1e-6,
                        ),
                        onPressed: () => controller.setCeiling(ceiling),
                        child: Text('${ceiling.toStringAsFixed(1)} dBTP'),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      key: const Key('loudness-measure'),
                      style: _panelButtonStyle(active: false),
                      onPressed: () {
                        try {
                          controller.measure();
                        } catch (_) {}
                      },
                      child: const Text('Measure'),
                    ),
                    OutlinedButton(
                      key: const Key('loudness-normalize'),
                      style: _panelButtonStyle(active: false),
                      onPressed: () {
                        try {
                          controller.normalize();
                        } catch (_) {}
                      },
                      child: const Text('Normalize (two-pass)'),
                    ),
                    OutlinedButton(
                      key: const Key('loudness-preview-single'),
                      style: _panelButtonStyle(active: false),
                      onPressed: () {
                        try {
                          controller.normalize(twoPass: false);
                        } catch (_) {}
                      },
                      child: const Text('Preview (single-pass)'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
