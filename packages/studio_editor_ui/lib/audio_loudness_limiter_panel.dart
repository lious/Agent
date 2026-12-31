/// Increment 4.83 loudness meter and limiter panel.
/// This library has no platform file-system I/O dependency and is Web-safe.
/// This is a code-layer DSP preview. It is not a V-024 or I-060
/// qualification and is not enabled on the default export path.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/audio_diagnostics_dock_i18n.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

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

class AudioLoudnessLimiterPanel extends StatefulWidget {
  const AudioLoudnessLimiterPanel({
    super.key,
    required this.controller,
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('audio-loudness-limiter-status-badge');
  static const Key copySummaryKey = Key('audio-loudness-limiter-copy-summary');
  static const Key copiedNoticeKey = Key(
    'audio-loudness-limiter-copied-notice',
  );
  static const List<String> permanentHonestyLocks = <String>[
    'defaultExportUsesLimiter=false',
    'v024OfficialGateFlipped=false',
    'verifiedOnLinuxCpuOnly=true',
    'platformReviewAccepted=false',
  ];

  final EditorLoudnessMeterController controller;
  final ValueChanged<String>? onSummaryCopied;

  static String buildDeterministicLoudnessSummary(
    EditorLoudnessMeterController controller,
  ) {
    final reading = controller.lastReading;
    final report = controller.lastReport;
    final lines = <String>[
      'studio.audio.loudness.summary.v1',
      'fixtureId=${controller.fixtureId}',
      'preset=${controller.preset.id} (${controller.preset.targetLufs.toStringAsFixed(1)} LUFS)',
      'ceilingDbTp=${controller.ceilingDbTp.toStringAsFixed(1)}',
      if (reading != null)
        'reading=I:${reading.display(reading.integratedLufs)} '
            'S:${reading.display(reading.shortTermLufs)} '
            'M:${reading.display(reading.momentaryLufs)} '
            'TP:${reading.display(reading.truePeakDbTp, unit: 'dBTP')} '
            'GR:${controller.maxGainReductionDb.toStringAsFixed(1)} dB'
      else
        'reading=unmeasured',
      if (report != null)
        'report=mode=${report.twoPass ? 'two-pass' : 'single-pass'} '
            'target=${report.targetLufs.toStringAsFixed(1)} '
            'gain=${report.appliedNormalizerGainDb.toStringAsFixed(1)} '
            'manual=${report.manualGainDb.toStringAsFixed(1)} '
            'targetReached=${report.targetReached}'
      else
        'report=none',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  @override
  State<AudioLoudnessLimiterPanel> createState() =>
      _AudioLoudnessLimiterPanelState();
}

class _AudioLoudnessLimiterPanelState extends State<AudioLoudnessLimiterPanel> {
  bool _copiedNoticeVisible = false;
  EditingBayPalette _palette = EditingBayPalette.resolve(
    skinMode: EditingBaySkinMode.darkPro,
    accentPreset: EditingBayAccentPreset.iceBlue,
  );
  AudioDiagnosticsDockStrings _strings =
      AudioDiagnosticsDockStrings.forLocale(StudioUiLocale.zhHans);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AudioLoudnessLimiterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _copiedNoticeVisible = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (_copiedNoticeVisible && mounted) {
      setState(() {
        _copiedNoticeVisible = false;
      });
    }
  }

  Future<void> _copySummary() async {
    final summary = AudioLoudnessLimiterPanel.buildDeterministicLoudnessSummary(
      widget.controller,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    widget.onSummaryCopied?.call(summary);
    if (!mounted) return;
    setState(() {
      _copiedNoticeVisible = true;
    });
  }

  ButtonStyle _panelButtonStyle({required bool active}) {
    return OutlinedButton.styleFrom(
      minimumSize: const Size(
        EditingBayTokens.minTouch,
        EditingBayTokens.minTouch,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      backgroundColor: Color(
        active ? _palette.accent : _palette.surfaceRaised,
      ),
      foregroundColor: Color(
        active ? _palette.onAccent : _palette.textPrimary,
      ),
      side: BorderSide(
        color: Color(
          active ? _palette.accent : _palette.hairline,
        ),
      ),
    );
  }

  Widget _framedSection({required Widget child}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color(_palette.surfaceRaised),
          border: Border.all(color: Color(_palette.hairline)),
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        ),
        child: child,
      ),
    );
  }

  Widget _semanticActionButton({
    required Key key,
    required bool active,
    required VoidCallback? onPressed,
    required String label,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: active,
        enabled: onPressed != null,
        child: OutlinedButton(
          key: key,
          style: _panelButtonStyle(active: active),
          onPressed: onPressed,
          child: Text(label),
        ),
      ),
    );
  }

  (String, int) _statusDescriptor(EditorLoudnessMeterController controller) {
    if (controller.lastError != null) {
      return (_strings.loudnessStatusError, _palette.statusError);
    }
    if (controller.lastReading == null) {
      return (_strings.loudnessStatusUnmeasured, _palette.textSecondary);
    }
    final report = controller.lastReport;
    if (report == null) {
      return (_strings.loudnessStatusMeasured, _palette.statusInfo);
    }
    return (
      report.twoPass ? _strings.loudnessStatusTwoPass : _strings.loudnessStatusSinglePass,
      _palette.statusWarn,
    );
  }

  @override
  Widget build(BuildContext context) {
    _palette = EditingBayPalette.of(context);
    _strings = AudioDiagnosticsDockStrings.of(context);
    final controller = widget.controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final reading = controller.lastReading;
        final report = controller.lastReport;
        final (statusLabel, statusColorHex) = _statusDescriptor(controller);
        final canCopySummary =
            controller.lastError == null && controller.lastReading != null;
        return EditingBayTheme.wrap(
          panel: EditingBayPanelId.audioLoudness,
          child: ExpansionTile(
            leading: editingBayPanelLeading(EditingBayPanelId.audioLoudness),
            key: const Key('audio-loudness-limiter-panel'),
            onExpansionChanged: (_) {
              if (_copiedNoticeVisible) {
                setState(() {
                  _copiedNoticeVisible = false;
                });
              }
            },
            title: const Text('Loudness and true-peak limiter'),
            subtitle: Text(
              reading == null
                  ? 'No measurement yet · ${controller.preset.label}'
                  : '${reading.display(reading.integratedLufs)} · ${controller.preset.label}',
            ),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: DecoratedBox(
                        key: AudioLoudnessLimiterPanel.statusBadgeKey,
                        decoration: BoxDecoration(
                          color: Color(_palette.surfaceRaised),
                          border: Border.all(color: Color(statusColorHex)),
                          borderRadius: BorderRadius.circular(
                            EditingBayTokens.cardRadius,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              color: Color(statusColorHex),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (canCopySummary)
                      _semanticActionButton(
                        key: AudioLoudnessLimiterPanel.copySummaryKey,
                        active: false,
                        onPressed: _copySummary,
                        label: _strings.loudnessCopySummary,
                      ),
                    if (_copiedNoticeVisible && canCopySummary)
                      Semantics(
                        liveRegion: true,
                        child: DecoratedBox(
                          key: AudioLoudnessLimiterPanel.copiedNoticeKey,
                          decoration: BoxDecoration(
                            color: Color(_palette.surfaceRaised),
                            border: Border.all(
                              color: Color(_palette.statusOk),
                            ),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Text(
                              _strings.loudnessCopiedNotice,
                              style: TextStyle(
                                color: Color(_palette.statusOk),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              EditingBayHonestyFrame(
                child: ListTile(
                  key: const Key('loudness-dsp-badge'),
                  title: const Text(
                    'code-layer DSP / V-024 and I-060 remain planned',
                  ),
                  subtitle: const Text(
                    'This preview uses the same DSP node as export would. The limiter is not on the default export path and is not a V-024 or I-060 pass.',
                  ),
                ),
              ),
              Directionality(
                key: const Key('a43-loudness-technical-ltr'),
                textDirection: TextDirection.ltr,
                child: _framedSection(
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in LoudnessPreset.catalog)
                      _semanticActionButton(
                        key: Key('loudness-preset-${preset.id}'),
                        active: controller.preset.id == preset.id,
                        onPressed: () => controller.selectPreset(preset),
                        label: '${preset.targetLufs.toStringAsFixed(0)} LUFS',
                      ),
                    _semanticActionButton(
                      key: const Key('loudness-preset-undo'),
                      active: false,
                      onPressed: controller.canUndoPreset
                          ? controller.undoPreset
                          : null,
                      label: 'Undo preset',
                    ),
                    _semanticActionButton(
                      key: const Key('loudness-preset-redo'),
                      active: false,
                      onPressed: controller.canRedoPreset
                          ? controller.redoPreset
                          : null,
                      label: 'Redo preset',
                    ),
                    for (final ceiling in const [-0.5, -1.0, -2.0])
                      _semanticActionButton(
                        key: Key('loudness-ceiling-$ceiling'),
                        active: (controller.ceilingDbTp - ceiling).abs() < 1e-6,
                        onPressed: () => controller.setCeiling(ceiling),
                        label: '${ceiling.toStringAsFixed(1)} dBTP',
                      ),
                  ],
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
                    _semanticActionButton(
                      key: const Key('loudness-measure'),
                      active: false,
                      onPressed: () {
                        try {
                          controller.measure();
                        } catch (_) {}
                      },
                      label: 'Measure',
                    ),
                    _semanticActionButton(
                      key: const Key('loudness-normalize'),
                      active: false,
                      onPressed: () {
                        try {
                          controller.normalize();
                        } catch (_) {}
                      },
                      label: 'Normalize (two-pass)',
                    ),
                    _semanticActionButton(
                      key: const Key('loudness-preview-single'),
                      active: false,
                      onPressed: () {
                        try {
                          controller.normalize(twoPass: false);
                        } catch (_) {}
                      },
                      label: 'Preview (single-pass)',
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
