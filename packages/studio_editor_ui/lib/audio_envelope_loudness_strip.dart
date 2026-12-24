/// Slice A6: Jianying-aligned inline audio fade envelope, master bus mixer,
/// and read-only loudness diagnostics strip.
///
/// Pure Web-safe widget built strictly with EditingBayTokens and official
/// document operations:
/// - `doc.CompoundEditOperation` wrapping `doc.SetGainKeyframe` /
///   `doc.RemoveGainKeyframe` so every fade-in / fade-out / clear action is a
///   single atomic 1-step Undo/Redo transaction.
/// - `doc.SetMasterAudio` for master bus gain, pan, mute, and solo.
/// - Read-only `EditorLoudnessMeterController` observation with 5 permanent
///   honesty locks (`defaultExportUsesLimiter == false`,
///   `v024OfficialGateFlipped == false`, `i060Claimed == false`,
///   `i023Closed == false`, `physicalPresentationVerified == false`).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class AudioEnvelopeLoudnessStrip extends StatefulWidget {
  const AudioEnvelopeLoudnessStrip({
    super.key,
    required this.controller,
    this.loudnessController,
  });

  final ProfessionalWorkbenchController controller;
  final EditorLoudnessMeterController? loudnessController;

  static const fadeIn500msKey = Key('a6-fade-in-500ms');
  static const fadeIn1000msKey = Key('a6-fade-in-1000ms');
  static const fadeIn2000msKey = Key('a6-fade-in-2000ms');
  static const fadeOut500msKey = Key('a6-fade-out-500ms');
  static const fadeOut1000msKey = Key('a6-fade-out-1000ms');
  static const fadeOut2000msKey = Key('a6-fade-out-2000ms');
  static const clearEnvelopeKey = Key('a6-clear-envelope');

  static const masterGainMinusKey = Key('a6-master-gain-minus');
  static const masterGainResetKey = Key('a6-master-gain-reset');
  static const masterGainPlusKey = Key('a6-master-gain-plus');
  static const masterPanLeftKey = Key('a6-master-pan-left');
  static const masterPanCenterKey = Key('a6-master-pan-center');
  static const masterPanRightKey = Key('a6-master-pan-right');
  static const masterMuteKey = Key('a6-master-mute');
  static const masterSoloKey = Key('a6-master-solo');

  static Key trackChipKey(String trackId) => Key('a6-track-chip-$trackId');

  static const List<String> permanentHonestyLocks = <String>[
    'defaultExportUsesLimiter == false',
    'v024OfficialGateFlipped == false',
    'i060Claimed == false',
    'i023Closed == false',
    'physicalPresentationVerified == false',
  ];

  @override
  State<AudioEnvelopeLoudnessStrip> createState() =>
      _AudioEnvelopeLoudnessStripState();
}

class _AudioEnvelopeLoudnessStripState
    extends State<AudioEnvelopeLoudnessStrip> {
  String? _selectedTrackId;
  String? _feedbackText;
  bool _feedbackIsError = false;

  @override
  void didUpdateWidget(covariant AudioEnvelopeLoudnessStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _selectedTrackId = null;
      _feedbackText = null;
      _feedbackIsError = false;
    }
  }

  void _setFeedback(String message, {bool isError = false}) {
    setState(() {
      _feedbackText = message;
      _feedbackIsError = isError;
    });
  }

  List<Map<String, dynamic>> _tracks(doc.ProjectDocument document) {
    final sequences = document.toJson()['sequences'] as List;
    if (sequences.isEmpty) return const [];
    final tracks = (sequences.first as Map)['tracks'] as List;
    return tracks.map((t) => Map<String, dynamic>.from(t as Map)).toList();
  }

  Map<String, dynamic>? _resolveSelectedTrack(
    List<Map<String, dynamic>> tracks,
  ) {
    if (tracks.isEmpty) return null;
    if (_selectedTrackId != null) {
      for (final t in tracks) {
        if (t['id'] == _selectedTrackId) return t;
      }
    }
    for (final t in tracks) {
      if (t['kind'] == 'audio') return t;
    }
    return tracks.first;
  }

  Map<String, dynamic>? _firstClipOfTrack(Map<String, dynamic> track) {
    final items = (track['items'] as List?) ?? const [];
    for (final item in items) {
      if (item is Map && item['id'] is String) {
        return Map<String, dynamic>.from(item);
      }
    }
    return null;
  }

  doc.Q _qInt(int n, [int d = 1]) => doc.Q(BigInt.from(n), BigInt.from(d));

  doc.Q _parseQ(Map<String, dynamic>? raw, {doc.Q? fallback}) {
    final fb = fallback ?? _qInt(0);
    if (raw == null) return fb;
    final nRaw = raw['n'];
    final dRaw = raw['d'];
    final n = nRaw is BigInt
        ? nRaw
        : BigInt.tryParse(nRaw?.toString() ?? '') ?? BigInt.zero;
    final d = dRaw is BigInt
        ? dRaw
        : BigInt.tryParse(dRaw?.toString() ?? '') ?? BigInt.one;
    if (d == BigInt.zero) return fb;
    return doc.Q(n, d);
  }

  List<Map<String, dynamic>> _gainKeyframes(
    doc.ProjectDocument document,
    String clipId,
  ) {
    final effects = (document.toJson()['effects'] as List).cast<Map>();
    for (final e in effects) {
      final owner = e['owner'] as Map?;
      if (e['type'] == 'gain' &&
          owner != null &&
          owner['kind'] == 'clip' &&
          owner['id'] == clipId) {
        final kfs = (e['keyframes'] as List?) ?? const [];
        return kfs.map((k) => Map<String, dynamic>.from(k as Map)).toList();
      }
    }
    return const [];
  }

  Map<String, dynamic>? _masterBus(doc.ProjectDocument document) {
    final json = document.toJson();
    final sequences = json['sequences'] as List;
    if (sequences.isEmpty) return null;
    final masterId = (sequences.first as Map)['masterBusId'] as String?;
    if (masterId == null) return null;
    final buses = (json['audioBuses'] as List).cast<Map>();
    for (final b in buses) {
      if (b['id'] == masterId) {
        return Map<String, dynamic>.from(b);
      }
    }
    return null;
  }

  bool _applyAtomicOperation(
    doc.EditOperation operation, {
    required String okMessage,
    required String idPrefix,
  }) {
    final outcome = widget.controller.applyDocumentEditOperation(
      operation,
      okMessage: okMessage,
      idPrefix: idPrefix,
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
    return outcome.ok;
  }

  void _applyFadePreset({
    required doc.ProjectDocument document,
    required Map<String, dynamic> track,
    required bool isFadeIn,
    required int durationMs,
  }) {
    final kind = track['kind'] as String? ?? '';
    if (kind != 'audio') {
      _setFeedback(
        'FEATURE_NOT_IMPLEMENTED：非音频轨（$kind）不支持淡入淡出包络，未写入文档',
        isError: true,
      );
      return;
    }
    if (track['locked'] == true) {
      _setFeedback(
        'FIELD_LOCKED：音频轨已锁定，拒绝写入淡入淡出关键帧',
        isError: true,
      );
      return;
    }
    final clip = _firstClipOfTrack(track);
    if (clip == null) {
      _setFeedback('当前音频轨无片段，无法写入淡入淡出关键帧', isError: true);
      return;
    }
    final clipId = clip['id'] as String;
    final range = (clip['timelineRange'] as Map?)?.cast<String, dynamic>();
    final localStart = _qInt(0);
    final duration = _parseQ(
      (range?['duration'] as Map?)?.cast<String, dynamic>(),
      fallback: _qInt(3),
    );
    final requested = _qInt(durationMs, 1000);
    final clamped = requested < duration ? requested : duration;

    final doc.Q t0;
    final doc.Q t1;
    final double v0;
    final double v1;
    if (isFadeIn) {
      t0 = doc.quantizeAudioSample(localStart);
      t1 = doc.quantizeAudioSample(clamped);
      v0 = -60.0;
      v1 = 0.0;
    } else {
      final fadeStart = duration - clamped;
      t0 = doc.quantizeAudioSample(fadeStart > localStart ? fadeStart : localStart);
      t1 = doc.quantizeAudioSample(duration);
      v0 = 0.0;
      v1 = -60.0;
    }

    final ops = <doc.EditOperation>[
      doc.SetGainKeyframe(clipId, t0, v0, interpolation: 'linear'),
      if (t1 != t0)
        doc.SetGainKeyframe(clipId, t1, v1, interpolation: 'linear'),
    ];
    final label = isFadeIn
        ? '音频淡入 ${(durationMs / 1000).toStringAsFixed(1)}s'
        : '音频淡出 ${(durationMs / 1000).toStringAsFixed(1)}s';
    _applyAtomicOperation(
      doc.CompoundEditOperation(ops, label: label),
      okMessage: '已应用$label（1 步可撤销）',
      idPrefix: isFadeIn ? 'a6-fade-in' : 'a6-fade-out',
    );
  }

  void _clearBoundaryKeyframes({
    required doc.ProjectDocument document,
    required Map<String, dynamic> track,
  }) {
    final kind = track['kind'] as String? ?? '';
    if (kind != 'audio') {
      _setFeedback(
        'FEATURE_NOT_IMPLEMENTED：非音频轨（$kind）不支持音量包络清除，未写入文档',
        isError: true,
      );
      return;
    }
    if (track['locked'] == true) {
      _setFeedback(
        'FIELD_LOCKED：音频轨已锁定，拒绝清除音量关键帧',
        isError: true,
      );
      return;
    }
    final clip = _firstClipOfTrack(track);
    if (clip == null) {
      _setFeedback('当前音频轨无片段，无需清除', isError: false);
      return;
    }
    final clipId = clip['id'] as String;
    final keyframes = _gainKeyframes(document, clipId);
    if (keyframes.isEmpty) {
      _setFeedback('当前片段无音量包络关键帧', isError: false);
      return;
    }
    final ops = <doc.EditOperation>[
      for (final kf in keyframes)
        doc.RemoveGainKeyframe(
          clipId,
          _parseQ(((kf['localTime'] ?? kf['time']) as Map?)?.cast<String, dynamic>()),
        ),
    ];
    _applyAtomicOperation(
      doc.CompoundEditOperation(ops, label: '清除边界音量关键帧'),
      okMessage: '已清除 ${ops.length} 个音量包络关键帧（1 步可撤销）',
      idPrefix: 'a6-clear-env',
    );
  }

  void _updateMasterBus(
    doc.ProjectDocument document, {
    double? gainDb,
    double? pan,
    bool? muted,
    bool? solo,
    required String okMessage,
  }) {
    final bus = _masterBus(document);
    if (bus == null) {
      _setFeedback('AUDIO_MASTER_INVALID：未找到主总线', isError: true);
      return;
    }
    final nextGain = (gainDb ?? (bus['gainDb'] as num).toDouble())
        .clamp(-96.0, 12.0);
    final nextPan = (pan ?? (bus['pan'] as num).toDouble()).clamp(-1.0, 1.0);
    final nextMuted = muted ?? (bus['muted'] as bool);
    final nextSolo = solo ?? (bus['solo'] as bool);
    _applyAtomicOperation(
      doc.SetMasterAudio(
        gainDb: nextGain,
        pan: nextPan,
        muted: nextMuted,
        solo: nextSolo,
      ),
      okMessage: okMessage,
      idPrefix: 'a6-master',
    );
  }

  Widget _touchButton({
    required Key key,
    required String label,
    required VoidCallback onPressed,
    bool active = false,
    bool danger = false,
  }) {
    final bg = active
        ? const Color(EditingBayTokens.accent)
        : danger
            ? const Color(EditingBayTokens.statusError)
            : const Color(EditingBayTokens.surfaceRaised);
    final fg = (active || danger)
        ? const Color(EditingBayTokens.onAccent)
        : const Color(EditingBayTokens.textPrimary);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      child: TextButton(
        key: key,
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          minimumSize: const Size(
            EditingBayTokens.minTouch,
            EditingBayTokens.minTouch,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            side: const BorderSide(color: Color(EditingBayTokens.hairline)),
          ),
        ),
        child: Text(label, softWrap: false),
      ),
    );
  }

  Widget _badge(String text, {required int colorToken}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(colorToken)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: Color(colorToken),
        ),
      ),
    );
  }

  Widget _buildLoudnessCard() {
    final lc = widget.loudnessController;
    final reading = lc?.lastReading;
    final report = lc?.lastReport;
    final summary = reading == null
        ? '只读响度诊断：尚未执行本地 DSP 测量（默认导出不启用 limiter）'
        : '只读响度诊断：Integrated ${reading.integratedLufs?.toStringAsFixed(1) ?? '--'} LUFS · '
            'True Peak ${reading.truePeakDbTp?.toStringAsFixed(1) ?? '--'} dBTP · '
            'GR ${(report?.maxGainReductionDb ?? 0.0).toStringAsFixed(1)} dB';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '只读响度诊断与诚实锁（云端 Linux 本机口径，非真机/导出门禁）',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(EditingBayTokens.textPrimary),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            summary,
            style: const TextStyle(
              fontSize: 12,
              color: Color(EditingBayTokens.textSecondary),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final lock in AudioEnvelopeLoudnessStrip.permanentHonestyLocks)
                _badge(lock, colorToken: EditingBayTokens.statusWarn),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenables = <Listenable>[
      widget.controller.session,
      if (widget.loudnessController != null) widget.loudnessController!,
    ];

    return ListenableBuilder(
      listenable: Listenable.merge(listenables),
      builder: (context, _) {
        final document = widget.controller.nleDocument;
        final tracks = _tracks(document);
        final selectedTrack = _resolveSelectedTrack(tracks);
        final selectedClip =
            selectedTrack == null ? null : _firstClipOfTrack(selectedTrack);
        final keyframeCount = selectedClip == null
            ? 0
            : _gainKeyframes(document, selectedClip['id'] as String).length;
        final masterBus = _masterBus(document);
        final masterGainDb =
            masterBus == null ? 0.0 : (masterBus['gainDb'] as num).toDouble();
        final masterPan =
            masterBus == null ? 0.0 : (masterBus['pan'] as num).toDouble();
        final masterMuted =
            masterBus == null ? false : (masterBus['muted'] as bool);
        final masterSolo =
            masterBus == null ? false : (masterBus['solo'] as bool);

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(EditingBayTokens.surface),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: const Color(EditingBayTokens.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '音频淡入淡出包络 · 主总线混音 · 只读响度诊断（Slice A6）',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayTokens.textPrimary),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final track in tracks)
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.trackChipKey(
                        track['id'] as String,
                      ),
                      label:
                          '${track['name']} (${track['kind']}${track['locked'] == true ? '·已锁' : ''})',
                      active: selectedTrack != null &&
                          selectedTrack['id'] == track['id'],
                      onPressed: () {
                        setState(() {
                          _selectedTrackId = track['id'] as String;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                selectedTrack == null
                    ? '当前无可用轨道'
                    : '包络目标：${selectedTrack['name']} · 音量关键帧数：$keyframeCount · syncLock=${selectedTrack['syncLock']}（只读不改写）',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
              const SizedBox(height: 8),
              if (selectedTrack != null)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeIn500msKey,
                      label: '淡入 0.5s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        track: selectedTrack,
                        isFadeIn: true,
                        durationMs: 500,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeIn1000msKey,
                      label: '淡入 1.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        track: selectedTrack,
                        isFadeIn: true,
                        durationMs: 1000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeIn2000msKey,
                      label: '淡入 2.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        track: selectedTrack,
                        isFadeIn: true,
                        durationMs: 2000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeOut500msKey,
                      label: '淡出 0.5s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        track: selectedTrack,
                        isFadeIn: false,
                        durationMs: 500,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeOut1000msKey,
                      label: '淡出 1.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        track: selectedTrack,
                        isFadeIn: false,
                        durationMs: 1000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.fadeOut2000msKey,
                      label: '淡出 2.0s',
                      onPressed: () => _applyFadePreset(
                        document: document,
                        track: selectedTrack,
                        isFadeIn: false,
                        durationMs: 2000,
                      ),
                    ),
                    _touchButton(
                      key: AudioEnvelopeLoudnessStrip.clearEnvelopeKey,
                      label: '清除边界关键帧',
                      danger: keyframeCount > 0,
                      onPressed: () => _clearBoundaryKeyframes(
                        document: document,
                        track: selectedTrack,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                '主总线 Master Bus：${masterGainDb.toStringAsFixed(1)} dB · '
                '声像 ${masterPan.toStringAsFixed(1)} · '
                '${masterMuted ? '已静音' : '正常'}${masterSolo ? ' · 独奏' : ''}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(EditingBayTokens.textPrimary),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterGainMinusKey,
                    label: '主总线 -3 dB',
                    onPressed: () => _updateMasterBus(
                      document,
                      gainDb: masterGainDb - 3.0,
                      okMessage: '主总线增益已调至 ${(masterGainDb - 3.0).clamp(-96.0, 12.0).toStringAsFixed(1)} dB',
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterGainResetKey,
                    label: '主总线 0 dB',
                    active: masterGainDb == 0.0,
                    onPressed: () => _updateMasterBus(
                      document,
                      gainDb: 0.0,
                      okMessage: '主总线增益已归零 0.0 dB',
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterGainPlusKey,
                    label: '主总线 +3 dB',
                    onPressed: () => _updateMasterBus(
                      document,
                      gainDb: masterGainDb + 3.0,
                      okMessage: '主总线增益已调至 ${(masterGainDb + 3.0).clamp(-96.0, 12.0).toStringAsFixed(1)} dB',
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterPanLeftKey,
                    label: '声像 L',
                    active: masterPan < 0,
                    onPressed: () => _updateMasterBus(
                      document,
                      pan: -0.5,
                      okMessage: '主总线声像已设为 L (-0.5)',
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterPanCenterKey,
                    label: '声像 C',
                    active: masterPan == 0.0,
                    onPressed: () => _updateMasterBus(
                      document,
                      pan: 0.0,
                      okMessage: '主总线声像已居中 C (0.0)',
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterPanRightKey,
                    label: '声像 R',
                    active: masterPan > 0,
                    onPressed: () => _updateMasterBus(
                      document,
                      pan: 0.5,
                      okMessage: '主总线声像已设为 R (+0.5)',
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterMuteKey,
                    label: masterMuted ? '取消静音 M' : '主总线静音 M',
                    active: masterMuted,
                    onPressed: () => _updateMasterBus(
                      document,
                      muted: !masterMuted,
                      okMessage: !masterMuted ? '主总线已静音' : '主总线已取消静音',
                    ),
                  ),
                  _touchButton(
                    key: AudioEnvelopeLoudnessStrip.masterSoloKey,
                    label: masterSolo ? '取消独奏 S' : '主总线独奏 S',
                    active: masterSolo,
                    onPressed: () => _updateMasterBus(
                      document,
                      solo: !masterSolo,
                      okMessage: !masterSolo ? '主总线已独奏' : '主总线已取消独奏',
                    ),
                  ),
                ],
              ),
              if (_feedbackText != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surfaceRaised),
                    borderRadius:
                        BorderRadius.circular(EditingBayTokens.cardRadius),
                    border: Border.all(
                      color: Color(
                        _feedbackIsError
                            ? EditingBayTokens.statusError
                            : EditingBayTokens.statusOk,
                      ),
                    ),
                  ),
                  child: Text(
                    _feedbackText!,
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(
                        _feedbackIsError
                            ? EditingBayTokens.statusError
                            : EditingBayTokens.statusOk,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _buildLoudnessCard(),
            ],
          ),
        );
      },
    );
  }
}
