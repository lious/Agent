import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

/// One retained caption segment shown on the explicit source-crop confirmation
/// preview before anything is written to the project document.
final class ExplicitSourceCaptionCropPiece {
  const ExplicitSourceCaptionCropPiece({
    required this.captionId,
    required this.sourceRange,
    required this.timelineRange,
  });

  final String captionId;
  final TimeRange sourceRange;
  final TimeRange timelineRange;
}

/// Read-only confirmation summary for [ExplicitSourceCaptionCrop].
///
/// Mirrors closed-items plan §4.1: lists cue id, original text, pre-crop source
/// and timeline ranges, removed source range, post-crop retained source and
/// timeline ranges, and explicit split warning (or honest refusal reason).
final class ExplicitSourceCaptionCropPreview {
  const ExplicitSourceCaptionCropPreview({
    required this.captionId,
    required this.text,
    required this.beforeSourceRange,
    required this.beforeTimelineRange,
    required this.removeSourceRange,
    required this.canApply,
    this.shape,
    this.afterPieces = const [],
    this.splitWarning,
    this.refusal,
    this.refusalCode,
    this.refusalMessage,
  });

  final String captionId;
  final String text;
  final TimeRange? beforeSourceRange;
  final TimeRange? beforeTimelineRange;
  final TimeRange removeSourceRange;
  final bool canApply;
  final ExplicitSourceCaptionCropShape? shape;
  final List<ExplicitSourceCaptionCropPiece> afterPieces;
  final String? splitWarning;

  /// Codeless refusal from [applyExplicitSourceCaptionCrop] (`notSourceAnchored`
  /// or `noSourceIntersection`). Never invents a rejection code.
  final ExplicitSourceCaptionCropRefusal? refusal;

  /// Existing [StudioException.code] when a coded refusal applies.
  final String? refusalCode;
  final String? refusalMessage;
}

const String _kPreviewRightSplitId = 'preview-right-split-00000001';

TimeRange _readRange(Map raw) =>
    TimeRange(Q.fromJson(raw['start']), Q.fromJson(raw['duration']));

String _codelessRefusalMessage(ExplicitSourceCaptionCropRefusal refusal) {
  switch (refusal) {
    case ExplicitSourceCaptionCropRefusal.notConfirmed:
      return '未显式确认，不执行源区间裁切。';
    case ExplicitSourceCaptionCropRefusal.notSourceAnchored:
      return '该字幕不是源锚定（source）字幕，不能执行源区间裁切。';
    case ExplicitSourceCaptionCropRefusal.noSourceIntersection:
      return '拟去掉的源区间与该字幕的源窗口没有交集，文档不会改变。';
  }
}

String _codedRefusalMessage(String code) {
  switch (code) {
    case 'REF_NOT_FOUND':
      return '找不到目标字幕或宿主片段（REF_NOT_FOUND）。';
    case 'TIME_MAP_MISMATCH':
      return '宿主片段时间映射不是线性正速率，拒绝源区间裁切（TIME_MAP_MISMATCH）。';
    case speedCurveEditRequiresConstantRate:
      return '宿主片段挂有变速曲线（studio.fx/speedCurve），拒绝源区间裁切（SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE）。';
    case 'INVALID_TIME_RANGE':
      return '拟去掉的源区间时长必须大于 0（INVALID_TIME_RANGE）。';
    case 'FIELD_LOCKED':
      return '字幕所在字幕轨已锁定，无法执行源区间裁切（FIELD_LOCKED）。';
    default:
      return '无法执行源区间裁切（$code）。';
  }
}

/// Computes the read-only confirmation summary for an explicit source-caption
/// crop without mutating [document] or writing command history.
ExplicitSourceCaptionCropPreview buildExplicitSourceCaptionCropPreview(
  ProjectDocument document, {
  required String captionId,
  required Q removeStart,
  required Q removeDuration,
}) {
  final removeRange = TimeRange(removeStart, removeDuration);
  final rawCaptions = (document.toJson()['captions'] as List).cast<Map>();
  Map? cue;
  for (final c in rawCaptions) {
    if (c['id'] == captionId) {
      cue = c;
      break;
    }
  }
  if (cue == null) {
    return ExplicitSourceCaptionCropPreview(
      captionId: captionId,
      text: '',
      beforeSourceRange: null,
      beforeTimelineRange: null,
      removeSourceRange: removeRange,
      canApply: false,
      refusalCode: 'REF_NOT_FOUND',
      refusalMessage: _codedRefusalMessage('REF_NOT_FOUND'),
    );
  }

  final text = '${cue['text'] ?? ''}';
  final beforeTimeline = _readRange(cue['timelineRange'] as Map);
  final anchor = cue['anchor'] as Map;
  final beforeSource =
      anchor['kind'] == 'source' ? _readRange(anchor['range'] as Map) : null;

  try {
    final res = applyExplicitSourceCaptionCrop(
      document,
      captionId: captionId,
      removeStart: removeStart,
      removeDuration: removeDuration,
      confirmed: true,
      newId: () => _kPreviewRightSplitId,
    );
    if (!res.applied) {
      final refusal = res.refusal!;
      return ExplicitSourceCaptionCropPreview(
        captionId: captionId,
        text: text,
        beforeSourceRange: beforeSource,
        beforeTimelineRange: beforeTimeline,
        removeSourceRange: removeRange,
        canApply: false,
        refusal: refusal,
        refusalMessage: _codelessRefusalMessage(refusal),
      );
    }

    final afterCaptions =
        (res.document.toJson()['captions'] as List).cast<Map>();
    final pieces = <ExplicitSourceCaptionCropPiece>[];
    for (final c in afterCaptions) {
      final id = '${c['id']}';
      if (id == captionId || id == _kPreviewRightSplitId) {
        final a = c['anchor'] as Map;
        pieces.add(
          ExplicitSourceCaptionCropPiece(
            captionId: id == _kPreviewRightSplitId ? '<new-id>' : id,
            sourceRange: _readRange(a['range'] as Map),
            timelineRange: _readRange(c['timelineRange'] as Map),
          ),
        );
      }
    }
    final isSplit = res.shape == ExplicitSourceCaptionCropShape.split;
    return ExplicitSourceCaptionCropPreview(
      captionId: captionId,
      text: text,
      beforeSourceRange: beforeSource,
      beforeTimelineRange: beforeTimeline,
      removeSourceRange: removeRange,
      canApply: true,
      shape: res.shape,
      afterPieces: List.unmodifiable(pieces),
      splitWarning:
          isSplit ? '拆成左右两段，两段都保留原文，同一句在时间线上出现两次。' : null,
    );
  } on StudioException catch (e) {
    return ExplicitSourceCaptionCropPreview(
      captionId: captionId,
      text: text,
      beforeSourceRange: beforeSource,
      beforeTimelineRange: beforeTimeline,
      removeSourceRange: removeRange,
      canApply: false,
      refusalCode: e.code,
      refusalMessage: _codedRefusalMessage(e.code),
    );
  }
}
