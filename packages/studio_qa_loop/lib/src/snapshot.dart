/// Deterministic editable timeline / caption / audio / export snapshot.
library;

enum QaIssueKind {
  blackFrame,
  gap,
  captionOverlap,
  captionSafeMargin,
  captionDuration,
  loudnessCeiling,
  missingMedia,
}

enum EraseRegionKind { brush, polygon, smartMask }

final class QaClip {
  const QaClip({
    required this.id,
    required this.startUs,
    required this.durationUs,
    this.mediaMissing = false,
    this.blackFrame = false,
    this.locked = false,
  });

  final String id;
  final int startUs, durationUs;
  final bool mediaMissing, blackFrame, locked;
  int get endUs => startUs + durationUs;

  QaClip copyWith({int? startUs, int? durationUs, bool? mediaMissing, bool? blackFrame}) {
    return QaClip(
      id: id,
      startUs: startUs ?? this.startUs,
      durationUs: durationUs ?? this.durationUs,
      mediaMissing: mediaMissing ?? this.mediaMissing,
      blackFrame: blackFrame ?? this.blackFrame,
      locked: locked,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'startUs': startUs,
    'durationUs': durationUs,
    'mediaMissing': mediaMissing,
    'blackFrame': blackFrame,
    'locked': locked,
  };
}

final class QaCaption {
  const QaCaption({
    required this.id,
    required this.startUs,
    required this.durationUs,
    required this.text,
    this.locked = false,
    this.manual = false,
    this.safeMarginOk = true,
  });

  final String id, text;
  final int startUs, durationUs;
  final bool locked, manual, safeMarginOk;
  int get endUs => startUs + durationUs;
  bool get isProtected => locked || manual;

  QaCaption copyWith({
    int? startUs,
    int? durationUs,
    String? text,
    bool? safeMarginOk,
  }) {
    return QaCaption(
      id: id,
      startUs: startUs ?? this.startUs,
      durationUs: durationUs ?? this.durationUs,
      text: text ?? this.text,
      locked: locked,
      manual: manual,
      safeMarginOk: safeMarginOk ?? this.safeMarginOk,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'startUs': startUs,
    'durationUs': durationUs,
    'text': text,
    'locked': locked,
    'manual': manual,
    'safeMarginOk': safeMarginOk,
  };
}

final class QaAudioBus {
  const QaAudioBus({
    required this.id,
    required this.truePeakDbtpMilli,
    this.locked = false,
  });

  final String id;
  final int truePeakDbtpMilli;
  final bool locked;

  QaAudioBus copyWith({int? truePeakDbtpMilli}) {
    return QaAudioBus(
      id: id,
      truePeakDbtpMilli: truePeakDbtpMilli ?? this.truePeakDbtpMilli,
      locked: locked,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'truePeakDbtpMilli': truePeakDbtpMilli,
    'locked': locked,
  };
}

final class QaTimelineSnapshot {
  const QaTimelineSnapshot({
    this.clips = const [],
    this.captions = const [],
    this.audio = const [],
    this.captionMinDurationUs = 800000,
    this.captionMaxDurationUs = 7000000,
    this.loudnessCeilingMilli = -1000,
  });

  final List<QaClip> clips;
  final List<QaCaption> captions;
  final List<QaAudioBus> audio;
  final int captionMinDurationUs, captionMaxDurationUs, loudnessCeilingMilli;

  QaTimelineSnapshot copyWith({
    List<QaClip>? clips,
    List<QaCaption>? captions,
    List<QaAudioBus>? audio,
  }) {
    return QaTimelineSnapshot(
      clips: clips ?? this.clips,
      captions: captions ?? this.captions,
      audio: audio ?? this.audio,
      captionMinDurationUs: captionMinDurationUs,
      captionMaxDurationUs: captionMaxDurationUs,
      loudnessCeilingMilli: loudnessCeilingMilli,
    );
  }

  Map<String, Object?> toJson() => {
    'clips': [for (final c in clips) c.toJson()],
    'captions': [for (final c in captions) c.toJson()],
    'audio': [for (final a in audio) a.toJson()],
    'captionMinDurationUs': captionMinDurationUs,
    'captionMaxDurationUs': captionMaxDurationUs,
    'loudnessCeilingMilli': loudnessCeilingMilli,
  };
}

final class QaIssue {
  const QaIssue({
    required this.id,
    required this.kind,
    required this.subjectId,
    required this.message,
  });

  final String id, subjectId, message;
  final QaIssueKind kind;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.name,
    'subjectId': subjectId,
    'message': message,
  };
}

final class QaFixProposal {
  const QaFixProposal({
    required this.id,
    required this.issueId,
    required this.kind,
    required this.subjectId,
    required this.summary,
    required this.mutatesLockedCaption,
  });

  final String id, issueId, subjectId, summary;
  final QaIssueKind kind;
  final bool mutatesLockedCaption;
}

final class QaAuditEntry {
  const QaAuditEntry({
    required this.action,
    required this.proposalId,
    required this.before,
    required this.after,
  });

  final String action, proposalId;
  final Map<String, Object?> before, after;
}

final class EraseRegionProposal {
  const EraseRegionProposal({
    required this.id,
    required this.kind,
    required this.tileIds,
  });

  final String id;
  final EraseRegionKind kind;
  final Set<String> tileIds;
}
