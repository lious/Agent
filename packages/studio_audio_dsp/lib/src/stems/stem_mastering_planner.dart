/// Deterministic multi-stem mix, M&E, and master-limiter compiler.
/// Web-safe: no dart:io.
library;

import 'dart:math' as math;

import 'audio_stem_role.dart';
import 'compiled_stem_mix_graph.dart';
import 'stem_channel_rule.dart';
import 'stem_mastering_audit_report.dart';
import 'stem_mix_template.dart';
import 'stem_track_input.dart';
import 'stems_units.dart';

/// Resolved per-track mix state (template rule plus offsets).
final class ResolvedStemChannel {
  ResolvedStemChannel({
    required this.track,
    required this.rule,
    required this.gainDb,
    required this.pan,
  }) {
    requireInRange(
      gainDb,
      'effectiveGainDb',
      stemEffectiveGainDbMin,
      stemEffectiveGainDbMax,
    );
    requireInRange(pan, 'effectivePan', -1.0, 1.0);
  }

  final StemTrackInput track;
  final StemChannelRule rule;
  final double gainDb;
  final double pan;

  String get id => track.id;
  int get inputIndex => track.inputIndex;
  AudioStemRole get role => track.role;
  bool get muted => track.muted;
  bool get isActive => !track.muted;
  double? get highPassHz => rule.highPassHz;
  double? get lowPassHz => rule.lowPassHz;

  static const jsonKeys = <String>[
    'track',
    'rule',
    'gainDb',
    'pan',
  ];

  Map<String, Object?> toJson() => {
    'track': track.toJson(),
    'rule': rule.toJson(),
    'gainDb': gainDb,
    'pan': pan,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static ResolvedStemChannel fromJson(Map<String, Object?> json) {
    return ResolvedStemChannel(
      track: StemTrackInput.fromJson(requireJsonMapArg(json, 'track')),
      rule: StemChannelRule.fromJson(requireJsonMapArg(json, 'rule')),
      gainDb: requireJsonFiniteArg(json, 'gainDb'),
      pan: requireJsonFiniteArg(json, 'pan'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ResolvedStemChannel &&
        other.track == track &&
        other.rule == rule &&
        other.gainDb == gainDb &&
        other.pan == pan;
  }

  @override
  int get hashCode => Object.hash(track, rule, gainDb, pan);
}

/// Full Master graph, M&E graph, and headroom audit for one session.
final class StemMasteringPlan {
  StemMasteringPlan({
    required this.template,
    required List<StemTrackInput> tracks,
    required List<ResolvedStemChannel> resolved,
    required this.fullMaster,
    required this.musicAndEffects,
    required this.audit,
  }) : tracks = List<StemTrackInput>.unmodifiable(tracks),
       resolved = List<ResolvedStemChannel>.unmodifiable(resolved);

  static const schemaVersion = '1';
  static const kind = 'stem-mastering-plan';

  static const jsonKeys = <String>[
    'schemaVersion',
    'kind',
    'template',
    'tracks',
    'resolved',
    'fullMaster',
    'musicAndEffects',
    'audit',
  ];

  final StemMixTemplate template;
  final List<StemTrackInput> tracks;
  final List<ResolvedStemChannel> resolved;
  final CompiledStemMixGraph fullMaster;
  final CompiledStemMixGraph musicAndEffects;
  final StemMasteringAuditReport audit;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': kind,
    'template': template.toJson(),
    'tracks': [for (final track in tracks) track.toJson()],
    'resolved': [for (final channel in resolved) channel.toJson()],
    'fullMaster': fullMaster.toJson(),
    'musicAndEffects': musicAndEffects.toJson(),
    'audit': audit.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static StemMasteringPlan fromJson(Map<String, Object?> json) {
    final schema = requireJsonStringArg(json, 'schemaVersion');
    if (schema != schemaVersion) {
      throw ArgumentError.value(schema, 'schemaVersion', 'unsupported schema');
    }
    final kindValue = requireJsonStringArg(json, 'kind');
    if (kindValue != kind) {
      throw ArgumentError.value(kindValue, 'kind', 'unsupported plan kind');
    }
    return StemMasteringPlan(
      template: StemMixTemplate.fromJson(requireJsonMapArg(json, 'template')),
      tracks: [
        for (final item in requireJsonListArg(json, 'tracks'))
          StemTrackInput.fromJson(asObjectMap(item, 'tracks[]')),
      ],
      resolved: [
        for (final item in requireJsonListArg(json, 'resolved'))
          ResolvedStemChannel.fromJson(asObjectMap(item, 'resolved[]')),
      ],
      fullMaster: CompiledStemMixGraph.fromJson(
        requireJsonMapArg(json, 'fullMaster'),
      ),
      musicAndEffects: CompiledStemMixGraph.fromJson(
        requireJsonMapArg(json, 'musicAndEffects'),
      ),
      audit: StemMasteringAuditReport.fromJson(
        requireJsonMapArg(json, 'audit'),
      ),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StemMasteringPlan &&
        other.template == template &&
        other.fullMaster == fullMaster &&
        other.musicAndEffects == musicAndEffects &&
        other.audit == audit &&
        listEquals(other.tracks, tracks) &&
        listEquals(other.resolved, resolved);
  }

  @override
  int get hashCode => Object.hash(
    template,
    Object.hashAll(tracks),
    Object.hashAll(resolved),
    fullMaster,
    musicAndEffects,
    audit,
  );
}

/// Compiles Full Master, Music & Effects, and per-stem FFmpeg 7.1.5
/// graphs and a deterministic headroom audit. Validation lives on the
/// input constructors plus [_resolve]; this planner never mutates its
/// inputs and never imports dart:io.
final class StemMasteringPlanner {
  const StemMasteringPlanner();

  /// Resolve [tracks] against [template], compile both mix graphs, and
  /// audit the Full Master bus.
  StemMasteringPlan plan({
    required StemMixTemplate template,
    required List<StemTrackInput> tracks,
  }) {
    final resolved = _resolve(template, tracks);
    return StemMasteringPlan(
      template: template,
      tracks: tracks,
      resolved: resolved,
      fullMaster: _compile(
        kind: CompiledStemMixKind.fullMaster,
        template: template,
        resolved: resolved,
        selected: [for (final channel in resolved) if (channel.isActive) channel],
      ),
      musicAndEffects: compileMusicAndEffects(
        template: template,
        tracks: tracks,
      ),
      audit: audit(template: template, tracks: tracks),
    );
  }

  /// Convenience: look a catalogued template up by its stable id.
  StemMasteringPlan planPreset({
    required String templateId,
    required List<StemTrackInput> tracks,
  }) {
    return plan(template: StemMixTemplate.fromId(templateId), tracks: tracks);
  }

  CompiledStemMixGraph compileFullMaster({
    required StemMixTemplate template,
    required List<StemTrackInput> tracks,
  }) {
    final resolved = _resolve(template, tracks);
    return _compile(
      kind: CompiledStemMixKind.fullMaster,
      template: template,
      resolved: resolved,
      selected: [for (final channel in resolved) if (channel.isActive) channel],
    );
  }

  /// Music & Effects international print: every non-muted, non-dialogue
  /// stem, with the same template gains / filters / pan and the same
  /// master `alimiter` ceiling. When nothing remains, [isEmpty] is true
  /// and the graph is a silent duration-matched bus from the first
  /// input (see [CompiledStemMixGraph]).
  CompiledStemMixGraph compileMusicAndEffects({
    required StemMixTemplate template,
    required List<StemTrackInput> tracks,
  }) {
    final resolved = _resolve(template, tracks);
    return _compile(
      kind: CompiledStemMixKind.musicAndEffects,
      template: template,
      resolved: resolved,
      selected: [
        for (final channel in resolved)
          if (channel.isActive && channel.role.includedInMusicAndEffects)
            channel,
      ],
    );
  }

  /// Export one role (every active track of that role, mixed if needed)
  /// or a single track by [trackId], with that stem's filters / pan /
  /// gain and the master limiter guard. Exactly one of [role] or
  /// [trackId] must be set. A muted or missing selection yields an
  /// empty silent graph rather than throwing.
  CompiledStemMixGraph compileStemExport({
    required StemMixTemplate template,
    required List<StemTrackInput> tracks,
    AudioStemRole? role,
    String? trackId,
  }) {
    if ((role == null) == (trackId == null)) {
      throw ArgumentError(
        'compileStemExport requires exactly one of role or trackId',
      );
    }
    final resolved = _resolve(template, tracks);
    final selected = <ResolvedStemChannel>[
      for (final channel in resolved)
        if (channel.isActive &&
            ((role != null && channel.role == role) ||
                (trackId != null && channel.id == trackId)))
          channel,
    ];
    return _compile(
      kind: CompiledStemMixKind.stemExport,
      template: template,
      resolved: resolved,
      selected: selected,
    );
  }

  StemMasteringAuditReport audit({
    required StemMixTemplate template,
    required List<StemTrackInput> tracks,
  }) {
    final resolved = _resolve(template, tracks);
    return _audit(template, resolved);
  }

  List<ResolvedStemChannel> _resolve(
    StemMixTemplate template,
    List<StemTrackInput> tracks,
  ) {
    if (tracks.isEmpty) {
      throw ArgumentError.value(tracks, 'tracks', 'must not be empty');
    }
    final seenIds = <String>{};
    final seenIndexes = <int>{};
    final resolved = <ResolvedStemChannel>[];
    for (final track in tracks) {
      if (!seenIds.add(track.id)) {
        throw ArgumentError.value(track.id, 'tracks', 'duplicate track id');
      }
      if (!seenIndexes.add(track.inputIndex)) {
        throw ArgumentError.value(
          track.inputIndex,
          'tracks',
          'duplicate inputIndex',
        );
      }
      final rule = template.ruleFor(track.role);
      resolved.add(
        ResolvedStemChannel(
          track: track,
          rule: rule,
          gainDb: rule.gainDb + track.gainOffsetDb,
          pan: rule.pan + track.panOffset,
        ),
      );
    }
    return resolved;
  }

  CompiledStemMixGraph _compile({
    required CompiledStemMixKind kind,
    required StemMixTemplate template,
    required List<ResolvedStemChannel> resolved,
    required List<ResolvedStemChannel> selected,
  }) {
    final limiter = compileMasterLimiterFragment(
      template.masterTruePeakCeilingDbTp,
    );
    final masterGain = compileVolumeDbFragment(
      template.masterGainDb,
      'masterGainDb',
    );
    final tail = masterGain == null ? limiter : '$masterGain,$limiter';
    final outputPad = kind.outputPad;
    if (selected.isEmpty) {
      return CompiledStemMixGraph(
        kind: kind,
        filterGraph: '[${_fallbackInputIndex(resolved)}:a]volume=0,$tail[$outputPad]',
        outputPad: outputPad,
        isEmpty: true,
        includedTrackIds: const [],
        includedRoles: const [],
      );
    }
    if (selected.length == 1) {
      final channel = selected.single;
      final chain = _stemFilters(channel);
      final body = chain.isEmpty ? tail : '${chain.join(',')},$tail';
      return CompiledStemMixGraph(
        kind: kind,
        filterGraph: '[${channel.inputIndex}:a]$body[$outputPad]',
        outputPad: outputPad,
        isEmpty: false,
        includedTrackIds: [channel.id],
        includedRoles: [channel.role],
      );
    }
    final parts = <String>[];
    for (var i = 0; i < selected.length; i++) {
      final channel = selected[i];
      final chain = _stemFilters(channel);
      final body = chain.isEmpty ? 'anull' : chain.join(',');
      parts.add('[${channel.inputIndex}:a]$body[t$i]');
    }
    final mixInputs = [for (var i = 0; i < selected.length; i++) '[t$i]'].join();
    parts.add(
      '$mixInputs'
      'amix=inputs=${selected.length}:duration=longest:normalize=0,'
      '$tail[$outputPad]',
    );
    return CompiledStemMixGraph(
      kind: kind,
      filterGraph: parts.join(';'),
      outputPad: outputPad,
      isEmpty: false,
      includedTrackIds: [for (final channel in selected) channel.id],
      includedRoles: [for (final channel in selected) channel.role],
    );
  }

  List<String> _stemFilters(ResolvedStemChannel channel) {
    final high = channel.highPassHz;
    final low = channel.lowPassHz;
    final pan = compileStemPanFilter(channel.pan);
    final volume = compileVolumeDbFragment(channel.gainDb, 'effectiveGainDb');
    return [
      if (high != null) 'highpass=f=${formatFilterNumber(high)}',
      if (low != null) 'lowpass=f=${formatFilterNumber(low)}',
      ?pan,
      ?volume,
    ];
  }

  int _fallbackInputIndex(List<ResolvedStemChannel> resolved) {
    var index = resolved.first.inputIndex;
    for (final channel in resolved) {
      if (channel.inputIndex < index) index = channel.inputIndex;
    }
    return index;
  }

  StemMasteringAuditReport _audit(
    StemMixTemplate template,
    List<ResolvedStemChannel> resolved,
  ) {
    final active = [
      for (final channel in resolved)
        if (channel.isActive) channel,
    ];
    final findings = <StemMasteringFinding>[];
    var assumed = false;
    final contributions = <StemPeakContribution>[];
    for (final channel in active) {
      final rawPeak = channel.track.nominalPeakDb;
      final rawRms = channel.track.nominalRmsDb;
      final assumedPeak = rawPeak == null;
      if (assumedPeak) assumed = true;
      final nominalPeak = rawPeak ?? 0.0;
      final nominalRms = rawRms ?? (nominalPeak - 3.0);
      contributions.add(
        StemPeakContribution(
          trackId: channel.id,
          role: channel.role,
          effectiveGainDb: channel.gainDb,
          effectivePan: channel.pan,
          nominalPeakDb: nominalPeak,
          estimatedPeakDb: nominalPeak + channel.gainDb,
          nominalRmsDb: nominalRms,
          estimatedRmsDb: nominalRms + channel.gainDb,
          assumedNominalPeak: assumedPeak,
        ),
      );
    }

    late final double mixPeakDb;
    late final double mixRmsDb;
    if (contributions.isEmpty) {
      // Silent bus: treat as −inf-like floor so headroom is comfortable.
      mixPeakDb = stemNominalLevelDbMin + template.masterGainDb;
      mixRmsDb = stemNominalLevelDbMin + template.masterGainDb;
    } else {
      var peakLinear = 0.0;
      var rmsPower = 0.0;
      for (final contribution in contributions) {
        peakLinear += dbToLinearAmplitude(
          contribution.estimatedPeakDb,
          'estimatedPeakDb',
        );
        final rmsLinear = dbToLinearAmplitude(
          contribution.estimatedRmsDb,
          'estimatedRmsDb',
        );
        rmsPower += rmsLinear * rmsLinear;
      }
      mixPeakDb =
          linearAmplitudeToDb(peakLinear, 'estimatedMixPeakLinear') +
          template.masterGainDb;
      mixRmsDb =
          linearAmplitudeToDb(
            _sqrtOrThrow(rmsPower, 'estimatedMixRmsPower'),
            'estimatedMixRmsLinear',
          ) +
          template.masterGainDb;
    }

    final ceiling = template.masterTruePeakCeilingDbTp;
    final headroom = ceiling - mixPeakDb;
    final reduction = headroom < 0 ? -headroom : 0.0;
    final risk = _clippingRisk(reduction, headroom);
    final dialogueClarity = _dialogueClarityDb(contributions);

    if (active.isEmpty) {
      findings.add(
        StemMasteringFinding(
          code: 'no_active_stems',
          severity: StemMasteringFindingSeverity.fail,
          messageZh: '没有可混音的激活分轨（全部静音或列表为空）。',
          messageEn: 'No active stems remain to mix (all muted or empty).',
        ),
      );
    }
    if (assumed) {
      findings.add(
        StemMasteringFinding(
          code: 'nominal_peaks_assumed',
          severity: StemMasteringFindingSeverity.warn,
          messageZh: '部分激活分轨未提供标称峰值，审计按 0 dBFS 满幅度估计。',
          messageEn:
              'One or more active stems omitted a nominal peak; the audit assumes 0 dBFS.',
        ),
      );
    }
    switch (risk) {
      case StemClippingRisk.high:
        findings.add(
          StemMasteringFinding(
            code: 'clipping_risk_high',
            severity: StemMasteringFindingSeverity.fail,
            messageZh:
                '预估汇流峰值 ${formatFilterNumber(mixPeakDb)} dBFS，限幅器需压低 ${formatFilterNumber(reduction)} dB，削波风险高。',
            messageEn:
                'Estimated mix peak ${formatFilterNumber(mixPeakDb)} dBFS requires ${formatFilterNumber(reduction)} dB of limiting (high clipping risk).',
          ),
        );
      case StemClippingRisk.moderate:
        findings.add(
          StemMasteringFinding(
            code: 'clipping_risk_moderate',
            severity: StemMasteringFindingSeverity.warn,
            messageZh:
                '预估汇流峰值 ${formatFilterNumber(mixPeakDb)} dBFS，相对天花板余量 ${formatFilterNumber(headroom)} dB，需留意限幅。',
            messageEn:
                'Estimated mix peak ${formatFilterNumber(mixPeakDb)} dBFS leaves ${formatFilterNumber(headroom)} dB of headroom (moderate limiter activity).',
          ),
        );
      case StemClippingRisk.low:
        break;
    }
    if (dialogueClarity != null && dialogueClarity < 0) {
      findings.add(
        StemMasteringFinding(
          code: 'dialogue_buried',
          severity: StemMasteringFindingSeverity.fail,
          messageZh:
              '对白相对音乐的峰值余量为 ${formatFilterNumber(dialogueClarity)} dB，人声可能被音乐掩盖。',
          messageEn:
              'Dialogue-to-music peak margin is ${formatFilterNumber(dialogueClarity)} dB; dialogue may be buried.',
        ),
      );
    } else if (dialogueClarity != null &&
        dialogueClarity < StemMasteringAuditReport.dialogueClarityWarnDb) {
      findings.add(
        StemMasteringFinding(
          code: 'dialogue_clarity_low',
          severity: StemMasteringFindingSeverity.warn,
          messageZh:
              '对白相对音乐的峰值余量仅 ${formatFilterNumber(dialogueClarity)} dB，清晰度偏紧。',
          messageEn:
              'Dialogue-to-music peak margin is only ${formatFilterNumber(dialogueClarity)} dB.',
        ),
      );
    }

    var status = StemMasteringStatus.pass;
    for (final finding in findings) {
      if (finding.severity == StemMasteringFindingSeverity.fail) {
        status = StemMasteringStatus.fail;
        break;
      }
      status = StemMasteringStatus.warn;
    }

    return StemMasteringAuditReport(
      estimatedMixPeakDb: mixPeakDb,
      estimatedMixRmsDb: mixRmsDb,
      masterTruePeakCeilingDbTp: ceiling,
      masterGainDb: template.masterGainDb,
      headroomDb: headroom,
      estimatedLimiterReductionDb: reduction,
      clippingRisk: risk,
      dialogueClarityDb: dialogueClarity,
      activeStemCount: active.length,
      assumedNominalPeaks: assumed,
      contributions: contributions,
      status: status,
      findings: findings,
    );
  }

  StemClippingRisk _clippingRisk(double reductionDb, double headroomDb) {
    if (reductionDb >= StemMasteringAuditReport.highRiskReductionDb) {
      return StemClippingRisk.high;
    }
    if (reductionDb > 0 ||
        headroomDb < StemMasteringAuditReport.comfortableHeadroomDb) {
      return StemClippingRisk.moderate;
    }
    return StemClippingRisk.low;
  }

  double? _dialogueClarityDb(List<StemPeakContribution> contributions) {
    double? dialoguePeak;
    double? musicPeak;
    for (final contribution in contributions) {
      if (contribution.role == AudioStemRole.dialogue) {
        dialoguePeak = _maxOr(dialoguePeak, contribution.estimatedPeakDb);
      } else if (contribution.role == AudioStemRole.music) {
        musicPeak = _maxOr(musicPeak, contribution.estimatedPeakDb);
      }
    }
    if (dialoguePeak == null || musicPeak == null) return null;
    return dialoguePeak - musicPeak;
  }

  double _maxOr(double? current, double next) {
    if (current == null || next > current) return next;
    return current;
  }

  double _sqrtOrThrow(double power, String name) {
    requireFinite(power, name);
    if (power < 0) {
      throw ArgumentError.value(power, name, 'must be non-negative');
    }
    if (power == 0) {
      return dbToLinearAmplitude(stemNominalLevelDbMin, name);
    }
    return math.sqrt(power);
  }
}
