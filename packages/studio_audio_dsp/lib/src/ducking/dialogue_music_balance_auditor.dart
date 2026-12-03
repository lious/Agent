/// Dialogue / music loudness-balance auditor. Web-safe: no dart:io.
library;

import 'auto_ducking_spec.dart';
import 'ducking_envelope_segment.dart';
import 'ducking_units.dart';
import 'sidechain_ducking_planner.dart';

/// Severity of a single [DialogueMusicBalanceFinding].
enum DialogueMusicBalanceSeverity {
  warn('warn'),
  fail('fail');

  const DialogueMusicBalanceSeverity(this.id);

  final String id;

  static DialogueMusicBalanceSeverity fromId(String id) {
    return DialogueMusicBalanceSeverity.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'severity',
        'unknown balance finding severity',
      ),
    );
  }
}

/// Overall audit grade. Fail outranks warn, which outranks pass.
enum DialogueMusicBalanceStatus {
  pass('pass'),
  warn('warn'),
  fail('fail');

  const DialogueMusicBalanceStatus(this.id);

  final String id;

  static DialogueMusicBalanceStatus fromId(String id) {
    return DialogueMusicBalanceStatus.values.firstWhere(
      (value) => value.id == id,
      orElse: () =>
          throw ArgumentError.value(id, 'status', 'unknown balance status'),
    );
  }
}

/// Structured diagnostic emitted by [DialogueMusicBalanceAuditor].
final class DialogueMusicBalanceFinding {
  DialogueMusicBalanceFinding({
    required this.code,
    required this.severity,
    required this.messageZh,
    required this.messageEn,
  }) {
    requireNonEmpty(code, 'code');
    requireNonEmpty(messageZh, 'messageZh');
    requireNonEmpty(messageEn, 'messageEn');
  }

  static const jsonKeys = <String>[
    'code',
    'severity',
    'messageZh',
    'messageEn',
  ];

  final String code;
  final DialogueMusicBalanceSeverity severity;
  final String messageZh;
  final String messageEn;

  Map<String, Object?> toJson() => {
    'code': code,
    'severity': severity.id,
    'messageZh': messageZh,
    'messageEn': messageEn,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueMusicBalanceFinding fromJson(Map<String, Object?> json) {
    return DialogueMusicBalanceFinding(
      code: requireJsonStringArg(json, 'code'),
      severity: DialogueMusicBalanceSeverity.fromId(
        requireJsonStringArg(json, 'severity'),
      ),
      messageZh: requireJsonStringArg(json, 'messageZh'),
      messageEn: requireJsonStringArg(json, 'messageEn'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueMusicBalanceFinding &&
        other.code == code &&
        other.severity == severity &&
        other.messageZh == messageZh &&
        other.messageEn == messageEn;
  }

  @override
  int get hashCode => Object.hash(code, severity, messageZh, messageEn);
}

/// Deterministic dialogue-vs-music balance report.
final class DialogueMusicBalanceReport {
  DialogueMusicBalanceReport({
    required this.dialogueActiveLoudnessDb,
    required this.musicUnduckedLoudnessDb,
    required this.musicDuckedLoudnessDb,
    required this.snrUnduckedDb,
    required this.snrDuckedDb,
    required this.duckingHeadroomDb,
    required this.musicDurationSec,
    required this.maxContinuousDuckSec,
    required this.maxContinuousDuckRatio,
    required this.totalDuckedSec,
    required this.totalDuckedRatio,
    required this.maxSlopeDbPerSec,
    required this.status,
    required this.findings,
  }) {
    requireFinite(dialogueActiveLoudnessDb, 'dialogueActiveLoudnessDb');
    requireFinite(musicUnduckedLoudnessDb, 'musicUnduckedLoudnessDb');
    requireFinite(musicDuckedLoudnessDb, 'musicDuckedLoudnessDb');
    requireFinite(snrUnduckedDb, 'snrUnduckedDb');
    requireFinite(snrDuckedDb, 'snrDuckedDb');
    requireFinite(duckingHeadroomDb, 'duckingHeadroomDb');
    requireFinite(musicDurationSec, 'musicDurationSec');
    requireFinite(maxContinuousDuckSec, 'maxContinuousDuckSec');
    requireFinite(maxContinuousDuckRatio, 'maxContinuousDuckRatio');
    requireFinite(totalDuckedSec, 'totalDuckedSec');
    requireFinite(totalDuckedRatio, 'totalDuckedRatio');
    requireFinite(maxSlopeDbPerSec, 'maxSlopeDbPerSec');
  }

  static const schemaVersion = '1';
  static const kind = 'dialogue-music-balance-audit';

  static const jsonKeys = <String>[
    'schemaVersion',
    'kind',
    'dialogueActiveLoudnessDb',
    'musicUnduckedLoudnessDb',
    'musicDuckedLoudnessDb',
    'snrUnduckedDb',
    'snrDuckedDb',
    'duckingHeadroomDb',
    'musicDurationSec',
    'maxContinuousDuckSec',
    'maxContinuousDuckRatio',
    'totalDuckedSec',
    'totalDuckedRatio',
    'maxSlopeDbPerSec',
    'status',
    'findings',
  ];

  final double dialogueActiveLoudnessDb;
  final double musicUnduckedLoudnessDb;
  final double musicDuckedLoudnessDb;

  /// Dialogue loudness minus unducked music loudness, in dB.
  final double snrUnduckedDb;

  /// Dialogue loudness minus ducked music loudness, in dB.
  final double snrDuckedDb;

  /// How far the music was lowered: unducked minus ducked, in dB.
  final double duckingHeadroomDb;
  final double musicDurationSec;
  final double maxContinuousDuckSec;
  final double maxContinuousDuckRatio;
  final double totalDuckedSec;
  final double totalDuckedRatio;
  final double maxSlopeDbPerSec;
  final DialogueMusicBalanceStatus status;
  final List<DialogueMusicBalanceFinding> findings;

  Map<String, Object?> toJson() => {
    'schemaVersion': schemaVersion,
    'kind': kind,
    'dialogueActiveLoudnessDb': dialogueActiveLoudnessDb,
    'musicUnduckedLoudnessDb': musicUnduckedLoudnessDb,
    'musicDuckedLoudnessDb': musicDuckedLoudnessDb,
    'snrUnduckedDb': snrUnduckedDb,
    'snrDuckedDb': snrDuckedDb,
    'duckingHeadroomDb': duckingHeadroomDb,
    'musicDurationSec': musicDurationSec,
    'maxContinuousDuckSec': maxContinuousDuckSec,
    'maxContinuousDuckRatio': maxContinuousDuckRatio,
    'totalDuckedSec': totalDuckedSec,
    'totalDuckedRatio': totalDuckedRatio,
    'maxSlopeDbPerSec': maxSlopeDbPerSec,
    'status': status.id,
    'findings': [for (final finding in findings) finding.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DialogueMusicBalanceReport fromJson(Map<String, Object?> json) {
    final schema = requireJsonStringArg(json, 'schemaVersion');
    if (schema != schemaVersion) {
      throw ArgumentError.value(schema, 'schemaVersion', 'unsupported schema');
    }
    final kindValue = requireJsonStringArg(json, 'kind');
    if (kindValue != kind) {
      throw ArgumentError.value(kindValue, 'kind', 'unsupported report kind');
    }
    return DialogueMusicBalanceReport(
      dialogueActiveLoudnessDb: requireJsonFiniteArg(
        json,
        'dialogueActiveLoudnessDb',
      ),
      musicUnduckedLoudnessDb: requireJsonFiniteArg(
        json,
        'musicUnduckedLoudnessDb',
      ),
      musicDuckedLoudnessDb: requireJsonFiniteArg(
        json,
        'musicDuckedLoudnessDb',
      ),
      snrUnduckedDb: requireJsonFiniteArg(json, 'snrUnduckedDb'),
      snrDuckedDb: requireJsonFiniteArg(json, 'snrDuckedDb'),
      duckingHeadroomDb: requireJsonFiniteArg(json, 'duckingHeadroomDb'),
      musicDurationSec: requireJsonFiniteArg(json, 'musicDurationSec'),
      maxContinuousDuckSec: requireJsonFiniteArg(json, 'maxContinuousDuckSec'),
      maxContinuousDuckRatio: requireJsonFiniteArg(
        json,
        'maxContinuousDuckRatio',
      ),
      totalDuckedSec: requireJsonFiniteArg(json, 'totalDuckedSec'),
      totalDuckedRatio: requireJsonFiniteArg(json, 'totalDuckedRatio'),
      maxSlopeDbPerSec: requireJsonFiniteArg(json, 'maxSlopeDbPerSec'),
      status: DialogueMusicBalanceStatus.fromId(
        requireJsonStringArg(json, 'status'),
      ),
      findings: [
        for (final item in requireJsonListArg(json, 'findings'))
          DialogueMusicBalanceFinding.fromJson(
            _asObjectMap(item, 'findings[]'),
          ),
      ],
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DialogueMusicBalanceReport &&
        other.dialogueActiveLoudnessDb == dialogueActiveLoudnessDb &&
        other.musicUnduckedLoudnessDb == musicUnduckedLoudnessDb &&
        other.musicDuckedLoudnessDb == musicDuckedLoudnessDb &&
        other.snrUnduckedDb == snrUnduckedDb &&
        other.snrDuckedDb == snrDuckedDb &&
        other.duckingHeadroomDb == duckingHeadroomDb &&
        other.musicDurationSec == musicDurationSec &&
        other.maxContinuousDuckSec == maxContinuousDuckSec &&
        other.maxContinuousDuckRatio == maxContinuousDuckRatio &&
        other.totalDuckedSec == totalDuckedSec &&
        other.totalDuckedRatio == totalDuckedRatio &&
        other.maxSlopeDbPerSec == maxSlopeDbPerSec &&
        other.status == status &&
        _findingsEqual(other.findings, findings);
  }

  @override
  int get hashCode => Object.hash(
    dialogueActiveLoudnessDb,
    musicUnduckedLoudnessDb,
    musicDuckedLoudnessDb,
    snrUnduckedDb,
    snrDuckedDb,
    duckingHeadroomDb,
    musicDurationSec,
    maxContinuousDuckSec,
    maxContinuousDuckRatio,
    totalDuckedSec,
    totalDuckedRatio,
    maxSlopeDbPerSec,
    status,
    Object.hashAll(findings),
  );
}

/// Audits dialogue-vs-music loudness, ducking headroom, continuous
/// duck length, and envelope smoothness. Deterministic and web-safe.
final class DialogueMusicBalanceAuditor {
  const DialogueMusicBalanceAuditor();

  /// Ducked-SNR below this (dB) is a failure.
  static const snrDuckedFailDb = 3.0;

  /// Ducked-SNR below this (dB) is a warning.
  static const snrDuckedWarnDb = 8.0;

  /// Continuous-duck / duration ratio at or above this fails.
  static const longDuckFailRatio = 0.95;

  /// Continuous-duck / duration ratio at or above this warns.
  static const longDuckWarnRatio = 0.80;

  /// Achieved headroom below this fraction of the planned duck warns.
  static const plannedHeadroomWarnFraction = 0.4;

  /// Adjacent-segment time gap / overlap tolerance, in seconds.
  static const timeContinuityTolSec = 1e-6;

  /// Adjacent-segment gain jump tolerance, in dB. Jumps larger than
  /// this are reported as a failure (a click / step discontinuity).
  static const gainContinuityTolDb = 0.05;

  /// Segments whose gain stays at or above this (dB) count as idle
  /// for continuous-duck accounting. −0.25 dB is a rounding floor,
  /// not an audible duck.
  static const duckedGainCeilingDb = -0.25;

  /// Audit loudness readings plus a planned envelope.
  ///
  /// When [plan] is supplied its envelope and duration are used and
  /// [spec] defaults to the plan's spec. Otherwise [envelope] and
  /// [musicDurationSec] are required.
  DialogueMusicBalanceReport audit({
    required double dialogueActiveLoudnessDb,
    required double musicUnduckedLoudnessDb,
    required double musicDuckedLoudnessDb,
    SidechainDuckingPlan? plan,
    List<DuckingEnvelopeSegment>? envelope,
    double? musicDurationSec,
    AutoDuckingSpec? spec,
  }) {
    requireFinite(dialogueActiveLoudnessDb, 'dialogueActiveLoudnessDb');
    requireFinite(musicUnduckedLoudnessDb, 'musicUnduckedLoudnessDb');
    requireFinite(musicDuckedLoudnessDb, 'musicDuckedLoudnessDb');

    final resolvedEnvelope = plan?.envelope ?? envelope;
    if (resolvedEnvelope == null || resolvedEnvelope.isEmpty) {
      throw ArgumentError.value(
        resolvedEnvelope,
        'envelope',
        'an envelope or plan is required',
      );
    }
    final resolvedDuration =
        plan?.musicDurationSec ??
        musicDurationSec ??
        resolvedEnvelope.last.endSec;
    requireFinite(resolvedDuration, 'musicDurationSec');
    if (resolvedDuration <= 0) {
      throw ArgumentError.value(
        resolvedDuration,
        'musicDurationSec',
        'must be > 0',
      );
    }
    final resolvedSpec = spec ?? plan?.spec;

    final snrUnducked = dialogueActiveLoudnessDb - musicUnduckedLoudnessDb;
    final snrDucked = dialogueActiveLoudnessDb - musicDuckedLoudnessDb;
    final headroom = musicUnduckedLoudnessDb - musicDuckedLoudnessDb;

    final findings = <DialogueMusicBalanceFinding>[];
    _auditEnvelopeSmoothness(resolvedEnvelope, resolvedDuration, findings);
    _auditSnr(snrDucked, findings);
    _auditHeadroom(headroom, resolvedSpec, findings);

    final duckSpan = _measureDuckSpans(resolvedEnvelope, resolvedDuration);
    _auditLongDuck(duckSpan.maxContinuousSec, duckSpan.maxRatio, findings);

    return DialogueMusicBalanceReport(
      dialogueActiveLoudnessDb: dialogueActiveLoudnessDb,
      musicUnduckedLoudnessDb: musicUnduckedLoudnessDb,
      musicDuckedLoudnessDb: musicDuckedLoudnessDb,
      snrUnduckedDb: snrUnducked,
      snrDuckedDb: snrDucked,
      duckingHeadroomDb: headroom,
      musicDurationSec: resolvedDuration,
      maxContinuousDuckSec: duckSpan.maxContinuousSec,
      maxContinuousDuckRatio: duckSpan.maxRatio,
      totalDuckedSec: duckSpan.totalSec,
      totalDuckedRatio: duckSpan.totalRatio,
      maxSlopeDbPerSec: duckSpan.maxSlopeDbPerSec,
      status: _statusOf(findings),
      findings: List<DialogueMusicBalanceFinding>.unmodifiable(findings),
    );
  }
}

void _auditSnr(double snrDucked, List<DialogueMusicBalanceFinding> findings) {
  if (snrDucked < DialogueMusicBalanceAuditor.snrDuckedFailDb) {
    findings.add(
      DialogueMusicBalanceFinding(
        code: 'snr_too_low',
        severity: DialogueMusicBalanceSeverity.fail,
        messageZh:
            '闪避后对白相对音乐的响度差为 ${formatFilterNumber(snrDucked)} dB，低于失败线 ${formatFilterNumber(DialogueMusicBalanceAuditor.snrDuckedFailDb)} dB。',
        messageEn:
            'Ducked dialogue-to-music SNR is ${formatFilterNumber(snrDucked)} dB, below the fail floor of ${formatFilterNumber(DialogueMusicBalanceAuditor.snrDuckedFailDb)} dB.',
      ),
    );
  } else if (snrDucked < DialogueMusicBalanceAuditor.snrDuckedWarnDb) {
    findings.add(
      DialogueMusicBalanceFinding(
        code: 'snr_marginal',
        severity: DialogueMusicBalanceSeverity.warn,
        messageZh:
            '闪避后对白相对音乐的响度差为 ${formatFilterNumber(snrDucked)} dB，低于建议值 ${formatFilterNumber(DialogueMusicBalanceAuditor.snrDuckedWarnDb)} dB。',
        messageEn:
            'Ducked dialogue-to-music SNR is ${formatFilterNumber(snrDucked)} dB, below the recommended ${formatFilterNumber(DialogueMusicBalanceAuditor.snrDuckedWarnDb)} dB.',
      ),
    );
  }
}

void _auditHeadroom(
  double headroom,
  AutoDuckingSpec? spec,
  List<DialogueMusicBalanceFinding> findings,
) {
  if (spec == null) return;
  final needed =
      spec.duckAmountDb *
      DialogueMusicBalanceAuditor.plannedHeadroomWarnFraction;
  if (headroom < needed) {
    findings.add(
      DialogueMusicBalanceFinding(
        code: 'insufficient_ducking_headroom',
        severity: DialogueMusicBalanceSeverity.warn,
        messageZh:
            '实测压低深度为 ${formatFilterNumber(headroom)} dB，低于计划压低 ${formatFilterNumber(spec.duckAmountDb)} dB 的 40%。',
        messageEn:
            'Measured ducking headroom is ${formatFilterNumber(headroom)} dB, below 40% of the planned ${formatFilterNumber(spec.duckAmountDb)} dB duck.',
      ),
    );
  }
}

void _auditLongDuck(
  double maxContinuousSec,
  double maxRatio,
  List<DialogueMusicBalanceFinding> findings,
) {
  if (maxRatio >= DialogueMusicBalanceAuditor.longDuckFailRatio) {
    findings.add(
      DialogueMusicBalanceFinding(
        code: 'long_continuous_duck',
        severity: DialogueMusicBalanceSeverity.fail,
        messageZh:
            '最长连续压低 ${formatFilterNumber(maxContinuousSec)} s，占总时长的 ${formatFilterNumber(maxRatio)}，达到失败线。',
        messageEn:
            'Longest continuous duck is ${formatFilterNumber(maxContinuousSec)} s (${formatFilterNumber(maxRatio)} of the bed), at or above the fail ratio.',
      ),
    );
  } else if (maxRatio >= DialogueMusicBalanceAuditor.longDuckWarnRatio) {
    findings.add(
      DialogueMusicBalanceFinding(
        code: 'long_continuous_duck',
        severity: DialogueMusicBalanceSeverity.warn,
        messageZh:
            '最长连续压低 ${formatFilterNumber(maxContinuousSec)} s，占总时长的 ${formatFilterNumber(maxRatio)}，偏长。',
        messageEn:
            'Longest continuous duck is ${formatFilterNumber(maxContinuousSec)} s (${formatFilterNumber(maxRatio)} of the bed), which is long.',
      ),
    );
  }
}

void _auditEnvelopeSmoothness(
  List<DuckingEnvelopeSegment> envelope,
  double musicDurationSec,
  List<DialogueMusicBalanceFinding> findings,
) {
  final first = envelope.first;
  if (first.startSec > DialogueMusicBalanceAuditor.timeContinuityTolSec) {
    findings.add(
      DialogueMusicBalanceFinding(
        code: 'envelope_time_gap',
        severity: DialogueMusicBalanceSeverity.fail,
        messageZh: '包络未从 0 秒开始（起点为 ${formatFilterNumber(first.startSec)} s）。',
        messageEn:
            'Envelope does not start at 0 s (starts at ${formatFilterNumber(first.startSec)} s).',
      ),
    );
  }
  final last = envelope.last;
  if ((last.endSec - musicDurationSec).abs() >
      DialogueMusicBalanceAuditor.timeContinuityTolSec) {
    findings.add(
      DialogueMusicBalanceFinding(
        code: 'envelope_time_gap',
        severity: DialogueMusicBalanceSeverity.fail,
        messageZh:
            '包络终点 ${formatFilterNumber(last.endSec)} s 与音乐时长 ${formatFilterNumber(musicDurationSec)} s 不一致。',
        messageEn:
            'Envelope ends at ${formatFilterNumber(last.endSec)} s, not the music duration ${formatFilterNumber(musicDurationSec)} s.',
      ),
    );
  }
  for (var i = 1; i < envelope.length; i++) {
    final prev = envelope[i - 1];
    final next = envelope[i];
    if ((next.startSec - prev.endSec).abs() >
        DialogueMusicBalanceAuditor.timeContinuityTolSec) {
      findings.add(
        DialogueMusicBalanceFinding(
          code: 'envelope_time_gap',
          severity: DialogueMusicBalanceSeverity.fail,
          messageZh:
              '包络在 ${formatFilterNumber(prev.endSec)} s 与 ${formatFilterNumber(next.startSec)} s 之间不连续。',
          messageEn:
              'Envelope has a time gap between ${formatFilterNumber(prev.endSec)} s and ${formatFilterNumber(next.startSec)} s.',
        ),
      );
    }
    if ((next.startGainDb - prev.endGainDb).abs() >
        DialogueMusicBalanceAuditor.gainContinuityTolDb) {
      findings.add(
        DialogueMusicBalanceFinding(
          code: 'envelope_gain_jump',
          severity: DialogueMusicBalanceSeverity.fail,
          messageZh:
              '包络在 ${formatFilterNumber(next.startSec)} s 出现 ${formatFilterNumber((next.startGainDb - prev.endGainDb).abs())} dB 的增益跳变。',
          messageEn:
              'Envelope has a ${formatFilterNumber((next.startGainDb - prev.endGainDb).abs())} dB gain jump at ${formatFilterNumber(next.startSec)} s.',
        ),
      );
    }
  }
}

class _DuckSpan {
  const _DuckSpan({
    required this.maxContinuousSec,
    required this.maxRatio,
    required this.totalSec,
    required this.totalRatio,
    required this.maxSlopeDbPerSec,
  });

  final double maxContinuousSec;
  final double maxRatio;
  final double totalSec;
  final double totalRatio;
  final double maxSlopeDbPerSec;
}

_DuckSpan _measureDuckSpans(
  List<DuckingEnvelopeSegment> envelope,
  double musicDurationSec,
) {
  var maxContinuous = 0.0;
  var total = 0.0;
  var run = 0.0;
  var maxSlope = 0.0;

  bool isDucked(DuckingEnvelopeSegment segment) {
    if (segment.phase == DuckingEnvelopePhase.idle) return false;
    return segment.startGainDb <
            DialogueMusicBalanceAuditor.duckedGainCeilingDb ||
        segment.endGainDb < DialogueMusicBalanceAuditor.duckedGainCeilingDb;
  }

  for (final segment in envelope) {
    if (segment.slopeDbPerSec > maxSlope) {
      maxSlope = segment.slopeDbPerSec;
    }
    if (isDucked(segment)) {
      run += segment.durationSec;
      total += segment.durationSec;
      if (run > maxContinuous) maxContinuous = run;
    } else {
      run = 0.0;
    }
  }

  final duration = musicDurationSec <= 0 ? 1.0 : musicDurationSec;
  return _DuckSpan(
    maxContinuousSec: maxContinuous,
    maxRatio: maxContinuous / duration,
    totalSec: total,
    totalRatio: total / duration,
    maxSlopeDbPerSec: maxSlope,
  );
}

DialogueMusicBalanceStatus _statusOf(
  List<DialogueMusicBalanceFinding> findings,
) {
  var status = DialogueMusicBalanceStatus.pass;
  for (final finding in findings) {
    if (finding.severity == DialogueMusicBalanceSeverity.fail) {
      return DialogueMusicBalanceStatus.fail;
    }
    if (finding.severity == DialogueMusicBalanceSeverity.warn) {
      status = DialogueMusicBalanceStatus.warn;
    }
  }
  return status;
}

Map<String, Object?> _asObjectMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be an object');
}

bool _findingsEqual(
  List<DialogueMusicBalanceFinding> a,
  List<DialogueMusicBalanceFinding> b,
) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
