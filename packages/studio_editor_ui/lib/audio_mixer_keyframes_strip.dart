/// Slice A5: Jianying/CapCut-aligned multi-track audio mixer & I-009 volume
/// keyframes strip.
///
/// Pure Web-safe Flutter widget using only `material_ui` + `EditingBayTokens`.
/// Single source of truth is `ProfessionalWorkbenchController.nleDocument`.
/// Audio mute/solo routes through `SetAudioTrackState`; video/caption track
/// mute/solo is refused inline at admission with `FEATURE_NOT_IMPLEMENTED`
/// (zero mutation, zero dialog). `syncLock` is never enabled and official
/// limiter admission (`defaultExportUsesLimiter == false`) is untouched.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class _MixerTrackRow {
  const _MixerTrackRow({
    required this.id,
    required this.kind,
    required this.name,
    required this.muted,
    required this.solo,
    required this.locked,
  });

  final String id;
  final String kind;
  final String name;
  final bool muted;
  final bool solo;
  final bool locked;
}

class _AudioClipEntry {
  const _AudioClipEntry({
    required this.id,
    required this.trackName,
    required this.label,
    required this.duration,
    required this.staticGainDb,
    required this.keyframes,
  });

  final String id;
  final String trackName;
  final String label;
  final doc.Q duration;
  final double staticGainDb;
  final List<_GainKeyframeEntry> keyframes;
}

class _GainKeyframeEntry {
  const _GainKeyframeEntry({
    required this.localTime,
    required this.valueDb,
    required this.interpolation,
  });

  final doc.Q localTime;
  final double valueDb;
  final String interpolation;
}

/// Standalone multi-track audio mixer & I-009 volume keyframe control strip.
class AudioMixerKeyframesStrip extends StatefulWidget {
  const AudioMixerKeyframesStrip({
    super.key,
    required this.controller,
  });

  final ProfessionalWorkbenchController controller;

  static const Key stripKey = ValueKey<String>('audio-mixer-keyframes-strip');
  static const Key feedbackBannerKey =
      ValueKey<String>('audio-mixer-feedback-banner');
  static const Key addKeyframeKey =
      ValueKey<String>('audio-mixer-kf-add');
  static const Key removeKeyframeKey =
      ValueKey<String>('audio-mixer-kf-remove');
  static const Key timeStepMinusKey =
      ValueKey<String>('audio-mixer-kf-time-minus');
  static const Key timeStepPlusKey =
      ValueKey<String>('audio-mixer-kf-time-plus');
  static const Key gainStepMinusKey =
      ValueKey<String>('audio-mixer-kf-gain-minus');
  static const Key gainStepPlusKey =
      ValueKey<String>('audio-mixer-kf-gain-plus');
  static const Key interpLinearKey =
      ValueKey<String>('audio-mixer-kf-interp-linear');
  static const Key interpHoldKey =
      ValueKey<String>('audio-mixer-kf-interp-hold');

  static Key muteKey(String trackId) =>
      ValueKey<String>('audio-mixer-mute-$trackId');
  static Key soloKey(String trackId) =>
      ValueKey<String>('audio-mixer-solo-$trackId');
  static Key clipChipKey(String clipId) =>
      ValueKey<String>('audio-mixer-clip-$clipId');
  static Key gainPresetKey(int gainDb) =>
      ValueKey<String>('audio-mixer-gain-preset-$gainDb');
  static Key keyframeChipKey(int index) =>
      ValueKey<String>('audio-mixer-kf-chip-$index');

  @override
  State<AudioMixerKeyframesStrip> createState() =>
      _AudioMixerKeyframesStripState();
}

class _AudioMixerKeyframesStripState extends State<AudioMixerKeyframesStrip> {
  String? _selectedClipId;
  doc.Q _keyframeTime = doc.Q.of(0);
  double _keyframeGainDb = 0.0;
  String _interpolation = 'linear';
  String? _feedbackMessage;
  bool _feedbackIsError = false;

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant AudioMixerKeyframesStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onControllerChanged);
      widget.controller.session.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  List<_MixerTrackRow> _readTracks(doc.ProjectDocument document) {
    final json = document.toJson();
    final sequences = json['sequences'] as List?;
    if (sequences == null || sequences.isEmpty) return const [];
    final rawTracks = (sequences.first as Map)['tracks'] as List? ?? const [];
    return [
      for (final item in rawTracks)
        if (item is Map)
          _MixerTrackRow(
            id: item['id'] as String? ?? '',
            kind: item['kind'] as String? ?? 'unknown',
            name: item['name'] as String? ?? (item['id'] as String? ?? ''),
            muted: item['muted'] == true,
            solo: item['solo'] == true,
            locked: item['locked'] == true,
          ),
    ];
  }

  List<_AudioClipEntry> _readAudioClips(doc.ProjectDocument document) {
    final json = document.toJson();
    final sequences = json['sequences'] as List?;
    if (sequences == null || sequences.isEmpty) return const [];
    final rawTracks = (sequences.first as Map)['tracks'] as List? ?? const [];
    final effects = (json['effects'] as List? ?? const []).whereType<Map>();

    final clips = <_AudioClipEntry>[];
    for (final track in rawTracks.whereType<Map>()) {
      if (track['kind'] != 'audio') continue;
      final trackName = track['name'] as String? ?? '音频轨';
      final items = track['items'] as List? ?? const [];
      for (final clip in items.whereType<Map>()) {
        if (clip['source'] == null) continue;
        final clipId = clip['id'] as String? ?? '';
        final timelineRange = clip['timelineRange'] as Map?;
        final durationJson = timelineRange?['duration'] as Map?;
        final duration =
            durationJson != null ? doc.Q.fromJson(Map<String, dynamic>.from(durationJson)) : doc.Q.of(0);

        double staticGainDb = 0.0;
        final keyframes = <_GainKeyframeEntry>[];
        for (final eff in effects) {
          final owner = eff['owner'] as Map?;
          if (eff['type'] == 'gain' &&
              owner != null &&
              owner['kind'] == 'clip' &&
              owner['id'] == clipId) {
            final params = eff['parameters'] as Map?;
            staticGainDb = (params?['gainDb'] as num?)?.toDouble() ?? 0.0;
            final rawKfs = eff['keyframes'] as List? ?? const [];
            for (final kf in rawKfs.whereType<Map>()) {
              final lt = kf['localTime'] as Map?;
              if (lt == null) continue;
              keyframes.add(
                _GainKeyframeEntry(
                  localTime: doc.Q.fromJson(Map<String, dynamic>.from(lt)),
                  valueDb: (kf['value'] as num?)?.toDouble() ?? 0.0,
                  interpolation: kf['interpolation'] as String? ?? 'linear',
                ),
              );
            }
            break;
          }
        }
        keyframes.sort((a, b) => a.localTime.compareTo(b.localTime));

        clips.add(
          _AudioClipEntry(
            id: clipId,
            trackName: trackName,
            label: clip['name'] as String? ??
                (clipId.length > 8 ? clipId.substring(0, 8) : clipId),
            duration: duration,
            staticGainDb: staticGainDb,
            keyframes: keyframes,
          ),
        );
      }
    }
    return clips;
  }

  void _setFeedback(String message, {required bool isError}) {
    setState(() {
      _feedbackMessage = message;
      _feedbackIsError = isError;
    });
  }

  void _toggleTrackMuteSolo(
    _MixerTrackRow track, {
    required bool toggleMute,
  }) {
    if (track.kind != 'audio') {
      _setFeedback(
        'FEATURE_NOT_IMPLEMENTED：视频/字幕轨静音与独奏未开放（仅音频轨支持 SetAudioTrackState）',
        isError: true,
      );
      return;
    }

    final nextMuted = toggleMute ? !track.muted : track.muted;
    final nextSolo = toggleMute ? track.solo : !track.solo;
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetAudioTrackState(
        track.id,
        muted: nextMuted,
        solo: nextSolo,
      ),
      okMessage:
          '已更新 ${track.name}：静音=${nextMuted ? "开" : "关"}，独奏=${nextSolo ? "开" : "关"}',
      idPrefix: 'a5-track-ms',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  void _applyStaticGain(String clipId, double gainDb) {
    final clamped = gainDb.clamp(-96.0, 12.0);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetClipGain(clipId, clamped),
      okMessage: '已设置片段增益 ${clamped.toStringAsFixed(1)} dB',
      idPrefix: 'a5-clip-gain',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  doc.Q _clampedQuantizedTime(doc.Q candidate, doc.Q maxDuration) {
    var clamped = candidate;
    if (clamped < doc.Q.of(0)) {
      clamped = doc.Q.of(0);
    } else if (clamped > maxDuration) {
      clamped = maxDuration;
    }
    return doc.quantizeAudioSample(clamped);
  }

  void _stepTime(int halfSecondDelta, doc.Q maxDuration) {
    final step = doc.Q(BigInt.from(halfSecondDelta), BigInt.from(2));
    setState(() {
      _keyframeTime = _clampedQuantizedTime(_keyframeTime + step, maxDuration);
    });
  }

  void _stepGain(double deltaDb) {
    setState(() {
      _keyframeGainDb = (_keyframeGainDb + deltaDb).clamp(-96.0, 12.0);
    });
  }

  void _addOrUpdateKeyframe(_AudioClipEntry clip) {
    final quantized = _clampedQuantizedTime(_keyframeTime, clip.duration);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetGainKeyframe(
        clip.id,
        quantized,
        _keyframeGainDb,
        interpolation: _interpolation,
      ),
      okMessage:
          '已写入音量关键帧 @ ${_formatQSeconds(quantized)} (${_keyframeGainDb.toStringAsFixed(1)} dB, $_interpolation)',
      idPrefix: 'a5-kf-set',
    );
    setState(() {
      _keyframeTime = quantized;
      _feedbackMessage = outcome.message;
      _feedbackIsError = !outcome.ok;
    });
  }

  void _removeKeyframe(_AudioClipEntry clip) {
    final quantized = _clampedQuantizedTime(_keyframeTime, clip.duration);
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.RemoveGainKeyframe(clip.id, quantized),
      okMessage: '已删除音量关键帧 @ ${_formatQSeconds(quantized)}',
      idPrefix: 'a5-kf-del',
    );
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  String _formatQSeconds(doc.Q q) {
    final seconds = q.n.toDouble() / q.d.toDouble();
    return '${seconds.toStringAsFixed(2)}s';
  }

  String _kindLabel(String kind) => switch (kind) {
        'audio' => '音频轨',
        'video' => '视频轨',
        'caption' => '字幕轨',
        _ => kind,
      };

  Widget _touchButton({
    required Key key,
    required String label,
    required VoidCallback onPressed,
    required Color background,
    required Color foreground,
    Color? borderColor,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(
            EditingBayTokens.minTouch,
            EditingBayTokens.minTouch,
          ),
          backgroundColor: background,
          foregroundColor: foreground,
          side: BorderSide(
            color: borderColor ?? const Color(EditingBayTokens.hairline),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        child: Text(label),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final document = widget.controller.nleDocument;
    final tracks = _readTracks(document);
    final audioClips = _readAudioClips(document);

    _AudioClipEntry? selectedClip;
    if (audioClips.isNotEmpty) {
      selectedClip = audioClips.firstWhere(
        (c) => c.id == _selectedClipId,
        orElse: () => audioClips.first,
      );
    }

    return Container(
      key: AudioMixerKeyframesStrip.stripKey,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '多轨混音与音量关键帧',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            '音频轨走 SetAudioTrackState / I-009 关键帧（1 步撤销）；视频/字幕轨静音独奏诚实拒绝；syncLock 关闭、导出默认不启用限幅器。',
            style: TextStyle(
              color: Color(EditingBayTokens.textSecondary),
              fontSize: 12,
            ),
          ),
          if (_feedbackMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              key: AudioMixerKeyframesStrip.feedbackBannerKey,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                _feedbackMessage!,
                style: TextStyle(
                  color: Color(
                    _feedbackIsError
                        ? EditingBayTokens.statusError
                        : EditingBayTokens.statusOk,
                  ),
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            '轨道混音（M 静音 / S 独奏）',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          for (final track in tracks) ...[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius:
                    BorderRadius.circular(EditingBayTokens.cardRadius),
                border:
                    Border.all(color: const Color(EditingBayTokens.hairline)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${track.name} · ${_kindLabel(track.kind)}',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (track.locked)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: const Color(EditingBayTokens.statusWarn),
                        ),
                      ),
                      child: const Text(
                        '已锁定',
                        style: TextStyle(
                          color: Color(EditingBayTokens.statusWarn),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  _touchButton(
                    key: AudioMixerKeyframesStrip.muteKey(track.id),
                    label: track.muted ? 'M 静音中' : 'M 静音',
                    onPressed: () =>
                        _toggleTrackMuteSolo(track, toggleMute: true),
                    background: track.muted
                        ? const Color(EditingBayTokens.statusWarn)
                        : const Color(EditingBayTokens.surface),
                    foreground: track.muted
                        ? const Color(EditingBayTokens.onAccent)
                        : const Color(EditingBayTokens.textPrimary),
                    borderColor: track.muted
                        ? const Color(EditingBayTokens.statusWarn)
                        : const Color(EditingBayTokens.hairline),
                  ),
                  _touchButton(
                    key: AudioMixerKeyframesStrip.soloKey(track.id),
                    label: track.solo ? 'S 独奏中' : 'S 独奏',
                    onPressed: () =>
                        _toggleTrackMuteSolo(track, toggleMute: false),
                    background: track.solo
                        ? const Color(EditingBayTokens.accent)
                        : const Color(EditingBayTokens.surface),
                    foreground: track.solo
                        ? const Color(EditingBayTokens.onAccent)
                        : const Color(EditingBayTokens.textPrimary),
                    borderColor: track.solo
                        ? const Color(EditingBayTokens.accent)
                        : const Color(EditingBayTokens.hairline),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          const Text(
            '音频片段增益与 I-009 音量关键帧',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          if (selectedClip == null)
            const Text(
              '当前时间线暂无音频片段，请先添加音频素材。',
              style: TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 12,
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final clip in audioClips)
                  _touchButton(
                    key: AudioMixerKeyframesStrip.clipChipKey(clip.id),
                    label: '${clip.trackName} · ${clip.label}',
                    onPressed: () {
                      setState(() {
                        _selectedClipId = clip.id;
                        _keyframeTime = _clampedQuantizedTime(
                          _keyframeTime,
                          clip.duration,
                        );
                      });
                    },
                    background: clip.id == selectedClip.id
                        ? const Color(EditingBayTokens.accent)
                        : const Color(EditingBayTokens.surfaceRaised),
                    foreground: clip.id == selectedClip.id
                        ? const Color(EditingBayTokens.onAccent)
                        : const Color(EditingBayTokens.textPrimary),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '静态片段增益：${selectedClip.staticGainDb.toStringAsFixed(1)} dB（时长 ${_formatQSeconds(selectedClip.duration)}）',
              style: const TextStyle(
                color: Color(EditingBayTokens.textSecondary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in const [-6, 0, 3])
                  _touchButton(
                    key: AudioMixerKeyframesStrip.gainPresetKey(preset),
                    label: '${preset >= 0 ? '+' : ''}$preset dB',
                    onPressed: () =>
                        _applyStaticGain(selectedClip!.id, preset.toDouble()),
                    background: const Color(EditingBayTokens.surfaceRaised),
                    foreground: const Color(EditingBayTokens.textPrimary),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              '关键帧编辑：时间 ${_formatQSeconds(_keyframeTime)} · 增益 ${_keyframeGainDb.toStringAsFixed(1)} dB · 插值 $_interpolation',
              style: const TextStyle(
                color: Color(EditingBayTokens.textPrimary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _touchButton(
                  key: AudioMixerKeyframesStrip.timeStepMinusKey,
                  label: '时间 -0.5s',
                  onPressed: () => _stepTime(-1, selectedClip!.duration),
                  background: const Color(EditingBayTokens.surfaceRaised),
                  foreground: const Color(EditingBayTokens.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.timeStepPlusKey,
                  label: '时间 +0.5s',
                  onPressed: () => _stepTime(1, selectedClip!.duration),
                  background: const Color(EditingBayTokens.surfaceRaised),
                  foreground: const Color(EditingBayTokens.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.gainStepMinusKey,
                  label: '音量 -3 dB',
                  onPressed: () => _stepGain(-3.0),
                  background: const Color(EditingBayTokens.surfaceRaised),
                  foreground: const Color(EditingBayTokens.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.gainStepPlusKey,
                  label: '音量 +3 dB',
                  onPressed: () => _stepGain(3.0),
                  background: const Color(EditingBayTokens.surfaceRaised),
                  foreground: const Color(EditingBayTokens.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.interpLinearKey,
                  label: '线性 linear',
                  onPressed: () => setState(() => _interpolation = 'linear'),
                  background: _interpolation == 'linear'
                      ? const Color(EditingBayTokens.accent)
                      : const Color(EditingBayTokens.surfaceRaised),
                  foreground: _interpolation == 'linear'
                      ? const Color(EditingBayTokens.onAccent)
                      : const Color(EditingBayTokens.textPrimary),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.interpHoldKey,
                  label: '保持 hold',
                  onPressed: () => setState(() => _interpolation = 'hold'),
                  background: _interpolation == 'hold'
                      ? const Color(EditingBayTokens.accent)
                      : const Color(EditingBayTokens.surfaceRaised),
                  foreground: _interpolation == 'hold'
                      ? const Color(EditingBayTokens.onAccent)
                      : const Color(EditingBayTokens.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _touchButton(
                  key: AudioMixerKeyframesStrip.addKeyframeKey,
                  label: '◆ 添加/更新关键帧',
                  onPressed: () => _addOrUpdateKeyframe(selectedClip!),
                  background: const Color(EditingBayTokens.accent),
                  foreground: const Color(EditingBayTokens.onAccent),
                  borderColor: const Color(EditingBayTokens.accent),
                ),
                _touchButton(
                  key: AudioMixerKeyframesStrip.removeKeyframeKey,
                  label: '移除当前关键帧',
                  onPressed: () => _removeKeyframe(selectedClip!),
                  background: const Color(EditingBayTokens.surfaceRaised),
                  foreground: const Color(EditingBayTokens.textPrimary),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (selectedClip.keyframes.isEmpty)
              const Text(
                '当前片段暂无音量关键帧。',
                style: TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < selectedClip.keyframes.length; i++)
                    Builder(
                      builder: (context) {
                        final kf = selectedClip!.keyframes[i];
                        final isSelected = kf.localTime == _keyframeTime;
                        return _touchButton(
                          key: AudioMixerKeyframesStrip.keyframeChipKey(i),
                          label:
                              '◆ ${_formatQSeconds(kf.localTime)} · ${kf.valueDb.toStringAsFixed(1)} dB (${kf.interpolation})',
                          onPressed: () {
                            setState(() {
                              _keyframeTime = kf.localTime;
                              _keyframeGainDb = kf.valueDb;
                              _interpolation = kf.interpolation;
                            });
                          },
                          background: isSelected
                              ? const Color(EditingBayTokens.accent)
                              : const Color(EditingBayTokens.surfaceRaised),
                          foreground: isSelected
                              ? const Color(EditingBayTokens.onAccent)
                              : const Color(EditingBayTokens.textPrimary),
                        );
                      },
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
