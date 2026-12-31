/// Slice C2 / C20 (2026-12-25): CapCut-style batch caption list editor,
/// 4-state inline cue filter, I-010 diagnostics strip, and in-memory read-only
/// SRT/VTT/ASS sidecar export preview with deterministic summary copy.
///
/// Web-safe pure Flutter/Dart using material_ui, flutter/services, and
/// EditingBayTokens only: no host file I/O, no modal dialogs, no hardcoded hex
/// colors, and no wall-clock or async timer dependencies.
///
/// Never burns subtitles into MP4 or preview frames (`styleEffectId` stays
/// `null`). Preserves ASR manual-edit protection (`MANUAL_FIELD_LOCKED`) and
/// `CaptionStore` fail-closed admission.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;

/// Supported sidecar export preview modes.
enum CaptionSidecarPreviewMode {
  srt('SRT', doc.CaptionFormat.srt, false),
  vtt('VTT', doc.CaptionFormat.vtt, false),
  assStatic('ASS 静态', doc.CaptionFormat.ass, false),
  assAnimated('ASS 动效', doc.CaptionFormat.ass, true);

  const CaptionSidecarPreviewMode(this.label, this.format, this.includeMotion);

  final String label;
  final doc.CaptionFormat format;
  final bool includeMotion;
}

/// CapCut-aligned inline cue filter modes for [CaptionBatchDiagnosticsPanel].
enum CaptionBatchCueFilter {
  all('全部'),
  manual('已手改'),
  unlocked('未手改'),
  overlaps('重叠');

  const CaptionBatchCueFilter(this.label);

  final String label;
}

/// CapCut-aligned batch caption editor + I-010 diagnostics + sidecar export
/// preview backed directly by `controller.nleDocument`.
class CaptionBatchDiagnosticsPanel extends StatefulWidget {
  const CaptionBatchDiagnosticsPanel({
    super.key,
    required this.controller,
    this.assFontPolicy,
    this.diagnosticCuesOverride,
  });

  static const Key statusBadgeKey = Key('caption-batch-status-badge');
  static const Key emptyCardKey = Key('caption-batch-empty-card');
  static const Key filterAllKey = Key('caption-batch-filter-all');
  static const Key filterManualKey = Key('caption-batch-filter-manual');
  static const Key filterUnlockedKey = Key('caption-batch-filter-unlocked');
  static const Key filterOverlapsKey = Key('caption-batch-filter-overlaps');
  static const Key filterEmptyKey = Key('caption-batch-filter-empty');
  static const Key copyPreviewButtonKey = Key(
    'caption-batch-copy-preview-button',
  );
  static const Key copiedBadgeKey = Key('caption-batch-copied-badge');
  static const Key searchInputKey = Key('caption-batch-search-input');
  static const Key searchClearButtonKey = Key('caption-batch-search-clear');
  static const Key findInputKey = Key('caption-batch-find-input');
  static const Key replaceInputKey = Key('caption-batch-replace-input');
  static const Key caseSensitiveToggleKey = Key(
    'caption-batch-find-case-sensitive',
  );
  static const Key replaceAllButtonKey = Key(
    'caption-batch-replace-all-button',
  );
  static const Key shiftMinus500Key = Key('caption-batch-shift-minus-500');
  static const Key shiftMinus100Key = Key('caption-batch-shift-minus-100');
  static const Key shiftPlus100Key = Key('caption-batch-shift-plus-100');
  static const Key shiftPlus500Key = Key('caption-batch-shift-plus-500');
  static const Key splitCueButtonKey = Key('caption-batch-split-cue-button');
  static const Key mergeNextCueButtonKey = Key(
    'caption-batch-merge-next-cue-button',
  );

  /// Pure batch find & replace planner. Matched cues are updated via
  /// `cue.editText(..., automatic: false)` so `'text'` is automatically added
  /// to `manualFields` and protected against future ASR overwrites.
  static ({
    List<doc.CaptionCue> cues,
    int matchedCues,
    int totalReplacements,
  }) planBatchFindReplace(
    List<doc.CaptionCue> cues, {
    required String query,
    required String replacement,
    bool caseSensitive = false,
  }) {
    if (query.isEmpty) {
      return (cues: cues, matchedCues: 0, totalReplacements: 0);
    }
    final pattern = RegExp(RegExp.escape(query), caseSensitive: caseSensitive);
    var matchedCues = 0;
    var totalReplacements = 0;
    final updated = <doc.CaptionCue>[];
    for (final cue in cues) {
      final matches = pattern.allMatches(cue.text).length;
      if (matches == 0) {
        updated.add(cue);
        continue;
      }
      final nextText = cue.text.replaceAll(pattern, replacement);
      if (nextText == cue.text) {
        updated.add(cue);
        continue;
      }
      matchedCues += 1;
      totalReplacements += matches;
      updated.add(cue.editText(nextText, automatic: false));
    }
    return (
      cues: updated,
      matchedCues: matchedCues,
      totalReplacements: totalReplacements,
    );
  }

  /// Pure exact-rational batch timing shift planner. Fails closed if any cue's
  /// shifted start would be `< 0`, returning that cue's id in
  /// `outOfBoundsCueId` without truncating or mutating cues.
  static ({List<doc.CaptionCue> cues, String? outOfBoundsCueId})
  planBatchTimingShift(
    List<doc.CaptionCue> cues, {
    required int deltaMs,
  }) {
    if (cues.isEmpty || deltaMs == 0) {
      return (cues: cues, outOfBoundsCueId: null);
    }
    final delta = doc.Q.of(deltaMs, 1000);
    final zero = doc.Q.of(0);
    final shifted = <doc.CaptionCue>[];
    for (final cue in cues) {
      final nextStart = cue.range.start + delta;
      if (nextStart < zero) {
        return (cues: cues, outOfBoundsCueId: cue.id);
      }
      shifted.add(
        doc.CaptionCue(
          cue.id,
          doc.TimeRange(nextStart, cue.range.duration),
          cue.text,
          language: cue.language,
          manualFields: cue.manualFields,
          anchorKind: cue.anchorKind,
          anchorClipId: cue.anchorClipId,
          anchorRange: cue.anchorRange,
        ),
      );
    }
    return (cues: shifted, outOfBoundsCueId: null);
  }

  /// Pure CapCut-style cue split planner.
  ///
  /// Uses [playhead] when it lies strictly inside the selected cue's
  /// `[start, end)` range; otherwise falls back to the exact rational midpoint.
  /// Multi-line text splits at the line boundary; single-line text stays intact
  /// on both halves so Emoji and RTL grapheme clusters are never corrupted.
  /// Marks both halves with `'timing'` and `'text'` in `manualFields` to
  /// prevent future ASR overwrites.
  static ({
    List<doc.CaptionCue> cues,
    String? rightCueId,
    doc.Q? splitAt,
    String? errorMessage,
  }) planSplitSelectedCue(
    List<doc.CaptionCue> cues, {
    required String targetId,
    required doc.Q playhead,
  }) {
    final idx = cues.indexWhere((c) => c.id == targetId);
    if (idx < 0) {
      return (
        cues: cues,
        rightCueId: null,
        splitAt: null,
        errorMessage: '未找到待拆分字幕条目（$targetId）',
      );
    }
    final cue = cues[idx];
    final zero = doc.Q.of(0);
    if (cue.range.duration <= zero) {
      return (
        cues: cues,
        rightCueId: null,
        splitAt: null,
        errorMessage: '字幕时长不足，无法拆分',
      );
    }
    final usePlayhead =
        playhead > cue.range.start && playhead < cue.range.end;
    final at = usePlayhead
        ? playhead
        : cue.range.start + (cue.range.duration * doc.Q.of(1, 2));
    if (at <= cue.range.start || at >= cue.range.end) {
      return (
        cues: cues,
        rightCueId: null,
        splitAt: null,
        errorMessage: '拆分点不在字幕有效时间范围内',
      );
    }
    final existingIds = <String>{for (final c in cues) c.id};
    var suffix = 2;
    var rightId = '$targetId-p$suffix';
    while (existingIds.contains(rightId)) {
      suffix += 1;
      rightId = '$targetId-p$suffix';
    }
    final lines = cue.text.split('\n');
    final String leftText;
    final String rightText;
    if (lines.length >= 2) {
      final splitLine = lines.length ~/ 2;
      leftText = lines.sublist(0, splitLine).join('\n');
      rightText = lines.sublist(splitLine).join('\n');
    } else {
      final clusters = cue.text.characters.toList(growable: false);
      if (clusters.length <= 1) {
        return (
          cues: cues,
          rightCueId: null,
          splitAt: null,
          errorMessage: '当前字幕仅含 1 个字素，无法继续拆分',
        );
      }
      final ratio = (at - cue.range.start) / cue.range.duration;
      final rawIdx =
          ((ratio.n * BigInt.from(clusters.length) +
                  (ratio.d ~/ BigInt.two)) ~/
              ratio.d)
              .toInt();
      final targetIdx = rawIdx.clamp(1, clusters.length - 1);
      final spaceCandidates = <int>[
        for (var i = 1; i < clusters.length - 1; i++)
          if (clusters[i].trim().isEmpty &&
              clusters.sublist(0, i).join().trim().isNotEmpty &&
              clusters.sublist(i + 1).join().trim().isNotEmpty)
            i,
      ];
      if (spaceCandidates.isNotEmpty) {
        var bestSpace = spaceCandidates.first;
        var bestDist = (bestSpace - targetIdx).abs();
        for (final idxCandidate in spaceCandidates.skip(1)) {
          final dist = (idxCandidate - targetIdx).abs();
          if (dist < bestDist) {
            bestSpace = idxCandidate;
            bestDist = dist;
          }
        }
        leftText = clusters.sublist(0, bestSpace).join().trimRight();
        rightText = clusters.sublist(bestSpace + 1).join().trimLeft();
      } else {
        leftText = clusters.sublist(0, targetIdx).join();
        rightText = clusters.sublist(targetIdx).join();
      }
    }
    final parts = cue.split(at, rightId);
    final leftPart = parts[0];
    final rightPart = parts[1];
    final leftCue = doc.CaptionCue(
      leftPart.id,
      leftPart.range,
      leftText,
      language: leftPart.language,
      manualFields: {...leftPart.manualFields, 'timing', 'text'},
      anchorKind: leftPart.anchorKind,
      anchorClipId: leftPart.anchorClipId,
      anchorRange: leftPart.anchorRange,
    );
    final rightCue = doc.CaptionCue(
      rightPart.id,
      rightPart.range,
      rightText,
      language: rightPart.language,
      manualFields: {...rightPart.manualFields, 'timing', 'text'},
      anchorKind: rightPart.anchorKind,
      anchorClipId: rightPart.anchorClipId,
      anchorRange: rightPart.anchorRange,
    );
    final updated = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      leftCue,
      rightCue,
      ...cues.sublist(idx + 1),
    ];
    return (
      cues: updated,
      rightCueId: rightId,
      splitAt: at,
      errorMessage: null,
    );
  }

  /// Pure CapCut-style adjacent cue merge planner.
  ///
  /// Merges [targetId] with the immediately following cue in the caption list,
  /// preserving exact rational bounds, concatenating text with `'\n'`, and
  /// unioning `manualFields` with `'text'` and `'timing'` for ASR protection.
  /// Fails closed when [targetId] is missing or already the last cue.
  static ({
    List<doc.CaptionCue> cues,
    String? mergedNextCueId,
    String? errorMessage,
  }) planMergeWithNextCue(
    List<doc.CaptionCue> cues, {
    required String targetId,
  }) {
    final idx = cues.indexWhere((c) => c.id == targetId);
    if (idx < 0) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: '未找到待合并字幕条目（$targetId）',
      );
    }
    if (idx + 1 >= cues.length) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: '当前字幕已是最后一条，无可合并的下一条字幕',
      );
    }
    final first = cues[idx];
    final second = cues[idx + 1];
    final start = first.range.start <= second.range.start
        ? first.range.start
        : second.range.start;
    final end = first.range.end >= second.range.end
        ? first.range.end
        : second.range.end;
    final duration = end - start;
    if (duration <= doc.Q.of(0)) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: '合并后字幕时长无效',
      );
    }
    final mergedText = _joinMergedCaptionText(first.text, second.text);
    if (mergedText.length > 4096) {
      return (
        cues: cues,
        mergedNextCueId: null,
        errorMessage: '合并后字幕超过 4096 字符上限，已拦截合并',
      );
    }
    var mergedAnchorKind = 'absolute';
    String? mergedAnchorClipId;
    doc.TimeRange? mergedAnchorRange;
    if (first.anchorKind == second.anchorKind &&
        (first.anchorKind == 'clipLocal' || first.anchorKind == 'source') &&
        first.anchorClipId != null &&
        first.anchorClipId == second.anchorClipId &&
        first.anchorRange != null &&
        second.anchorRange != null) {
      final aStart = first.anchorRange!.start <= second.anchorRange!.start
          ? first.anchorRange!.start
          : second.anchorRange!.start;
      final aEnd = first.anchorRange!.end >= second.anchorRange!.end
          ? first.anchorRange!.end
          : second.anchorRange!.end;
      final aDuration = aEnd - aStart;
      if (aDuration > doc.Q.of(0)) {
        mergedAnchorKind = first.anchorKind;
        mergedAnchorClipId = first.anchorClipId;
        mergedAnchorRange = doc.TimeRange(aStart, aDuration);
      }
    }
    final mergedCue = doc.CaptionCue(
      first.id,
      doc.TimeRange(start, duration),
      mergedText,
      language: first.language,
      manualFields: {
        ...first.manualFields,
        ...second.manualFields,
        'text',
        'timing',
      },
      anchorKind: mergedAnchorKind,
      anchorClipId: mergedAnchorClipId,
      anchorRange: mergedAnchorRange,
    );
    final updated = <doc.CaptionCue>[
      ...cues.sublist(0, idx),
      mergedCue,
      ...cues.sublist(idx + 2),
    ];
    return (
      cues: updated,
      mergedNextCueId: second.id,
      errorMessage: null,
    );
  }

  static bool _isCjkOrIdeograph(int rune) {
    return (rune >= 0x3400 && rune <= 0x4DBF) ||
        (rune >= 0x4E00 && rune <= 0x9FFF) ||
        (rune >= 0xF900 && rune <= 0xFAFF) ||
        (rune >= 0x3040 && rune <= 0x30FF) ||
        (rune >= 0xAC00 && rune <= 0xD7AF);
  }

  static String _joinMergedCaptionText(String left, String right) {
    if (left.isEmpty) return right;
    if (right.isEmpty) return left;
    if (left.contains('\n') || right.contains('\n')) {
      return '$left\n$right';
    }
    if (_isCjkOrIdeograph(left.runes.last) &&
        _isCjkOrIdeograph(right.runes.first)) {
      return '$left$right';
    }
    if (left.endsWith(' ') || right.startsWith(' ')) {
      return '$left$right';
    }
    return '$left $right';
  }

  /// Permanent anti-whitewash honesty locks included in every deterministic
  /// sidecar export preview summary.
  static const List<String> permanentHonestyLocks = <String>[
    'sidecarOnlyNoBurnIn=true',
    'asrManualEditProtected=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'sixPlatformHardwareVerified=false',
    'verifiedOnLinuxOnly=true',
  ];

  /// Pure, deterministic, zero-clock sidecar preview summary text.
  static String buildDeterministicPreviewSummaryText({
    required CaptionSidecarPreviewMode mode,
    required int cueCount,
    required int overlapCount,
    required int fpsNum,
    required int fpsDen,
    required List<String> warningLines,
    required String previewText,
  }) {
    final buf = StringBuffer()
      ..writeln('schema=studio.captionBatchSidecarPreview.v1')
      ..writeln('mode=${mode.name}')
      ..writeln('modeLabel=${mode.label}')
      ..writeln('cueCount=$cueCount')
      ..writeln('overlapCount=$overlapCount')
      ..writeln('fps=$fpsNum/$fpsDen')
      ..writeln('warningCount=${warningLines.length}');
    for (var i = 0; i < warningLines.length; i++) {
      buf.writeln('warning[$i]=${warningLines[i]}');
    }
    for (final lock in permanentHonestyLocks) {
      buf.writeln('honestyLock=$lock');
    }
    buf
      ..writeln('--- SIDECAR PREVIEW ---')
      ..write(previewText);
    return buf.toString();
  }

  final ProfessionalWorkbenchController controller;
  final doc.AssFontLayoutPolicy? assFontPolicy;

  /// Optional non-destructive cue list override for overlap diagnostics badge
  /// rendering without weakening [doc.CaptionStore]'s fail-closed admission.
  final List<doc.CaptionCue>? diagnosticCuesOverride;

  @override
  State<CaptionBatchDiagnosticsPanel> createState() =>
      _CaptionBatchDiagnosticsPanelState();
}

class _CaptionBatchDiagnosticsPanelState
    extends State<CaptionBatchDiagnosticsPanel> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _findController = TextEditingController();
  final TextEditingController _replaceController = TextEditingController();
  String _searchQuery = '';
  bool _caseSensitive = false;
  String? _selectedCueId;
  String? _lastSyncedCueText;
  CaptionSidecarPreviewMode _previewMode = CaptionSidecarPreviewMode.srt;
  CaptionBatchCueFilter _cueFilter = CaptionBatchCueFilter.all;
  bool _copiedSummary = false;
  String? _statusMessage;
  bool _statusIsError = false;

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onControllerChanged);
    _syncSelectionFromDocument();
  }

  @override
  void didUpdateWidget(covariant CaptionBatchDiagnosticsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onControllerChanged);
      widget.controller.session.addListener(_onControllerChanged);
      _syncSelectionFromDocument();
    }
    if (oldWidget.controller != widget.controller ||
        oldWidget.assFontPolicy != widget.assFontPolicy ||
        oldWidget.diagnosticCuesOverride != widget.diagnosticCuesOverride) {
      _copiedSummary = false;
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onControllerChanged);
    _textController.dispose();
    _searchController.dispose();
    _findController.dispose();
    _replaceController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
    });
  }

  List<doc.CaptionCue> _readCues(Map<String, dynamic> docJson) {
    final rawList = (docJson['captions'] as List?) ?? const <Object?>[];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(doc.CaptionCue.fromProjectJson)
        .toList(growable: false);
  }

  void _syncSelectionFromDocument() {
    final cues = _readCues(widget.controller.nleDocument.toJson());
    if (cues.isEmpty) {
      _selectedCueId = null;
      _lastSyncedCueText = null;
      _textController.text = '';
      return;
    }
    final existing = cues.where((c) => c.id == _selectedCueId).toList();
    final target = existing.isNotEmpty ? existing.first : cues.first;
    final selectionChanged = target.id != _selectedCueId;
    final savedTextChanged = target.text != _lastSyncedCueText;
    _selectedCueId = target.id;
    _lastSyncedCueText = target.text;
    if (selectionChanged || savedTextChanged) {
      _textController.text = target.text;
    }
  }

  void _selectCue(doc.CaptionCue cue) {
    setState(() {
      _selectedCueId = cue.id;
      _lastSyncedCueText = cue.text;
      _textController.text = cue.text;
      _copiedSummary = false;
      _statusMessage = null;
      _statusIsError = false;
    });
  }

  void _selectFilter(CaptionBatchCueFilter filter) {
    setState(() {
      _cueFilter = filter;
      _copiedSummary = false;
    });
  }

  void _selectPreviewMode(CaptionSidecarPreviewMode mode) {
    setState(() {
      _previewMode = mode;
      _copiedSummary = false;
    });
  }

  void _copyDeterministicSummary(String summaryText) {
    Clipboard.setData(ClipboardData(text: summaryText));
    setState(() {
      _copiedSummary = true;
    });
  }

  void _saveManualEdit(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) return;
    final nextText = _textController.text;
    final updated = <doc.CaptionCue>[
      for (final cue in cues)
        if (cue.id == targetId)
          cue.editText(nextText, automatic: false)
        else
          cue,
    ];
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(updated), automatic: false),
      okMessage: '已保存字幕手改（$targetId）',
      idPrefix: 'caption_batch_manual',
    );
    setState(() {
      _copiedSummary = false;
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _simulateAsrRerun(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) return;
    final proposed = <doc.CaptionCue>[
      for (final cue in cues)
        if (cue.id == targetId)
          doc.CaptionCue(
            cue.id,
            cue.range,
            'ASR 自动识别文本',
            language: cue.language,
            manualFields: cue.manualFields,
            anchorKind: cue.anchorKind,
            anchorClipId: cue.anchorClipId,
            anchorRange: cue.anchorRange,
          )
        else
          cue,
    ];
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(proposed), automatic: true),
      okMessage: 'ASR 自动重跑已更新未手改条目（$targetId）',
      idPrefix: 'caption_batch_asr',
    );
    setState(() {
      _copiedSummary = false;
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: 已保护手改字幕，拒绝 ASR 覆盖';
      _statusIsError = !outcome.ok;
    });
  }

  void _undo() {
    widget.controller.session.undo();
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusMessage = '已撤销一步';
      _statusIsError = false;
    });
  }

  void _redo() {
    widget.controller.session.redo();
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusMessage = '已重做一步';
      _statusIsError = false;
    });
  }

  void _applyBatchFindReplace(List<doc.CaptionCue> cues) {
    final query = _findController.text;
    if (query.isEmpty) {
      setState(() {
        _copiedSummary = false;
        _statusMessage = '请输入要查找的字幕关键词';
        _statusIsError = true;
      });
      return;
    }
    final plan = CaptionBatchDiagnosticsPanel.planBatchFindReplace(
      cues,
      query: query,
      replacement: _replaceController.text,
      caseSensitive: _caseSensitive,
    );
    if (plan.matchedCues == 0) {
      setState(() {
        _copiedSummary = false;
        _statusMessage = '未找到匹配的字幕内容：「$query」';
        _statusIsError = true;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage:
          '已批量替换 ${plan.matchedCues} 条字幕（共 ${plan.totalReplacements} 处命中，已自动保护手改防 ASR 覆盖）',
      idPrefix: 'caption_batch_replace',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applyBatchTimingShift(List<doc.CaptionCue> cues, int deltaMs) {
    if (cues.isEmpty) {
      setState(() {
        _copiedSummary = false;
        _statusMessage = '当前无字幕条目可偏移时码';
        _statusIsError = true;
      });
      return;
    }
    final plan = CaptionBatchDiagnosticsPanel.planBatchTimingShift(
      cues,
      deltaMs: deltaMs,
    );
    if (plan.outOfBoundsCueId != null) {
      setState(() {
        _copiedSummary = false;
        _statusMessage =
            '时码偏移已拦截：条目 ${plan.outOfBoundsCueId} 偏移后起点将小于 00:00.000';
        _statusIsError = true;
      });
      return;
    }
    final sign = deltaMs > 0 ? '+' : '';
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: '已整轨偏移 ${cues.length} 条字幕时码（$sign${deltaMs}ms）',
      idPrefix: 'caption_batch_shift',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applySplitSelectedCue(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) {
      setState(() {
        _copiedSummary = false;
        _statusMessage = '请先选中要拆分的字幕条目';
        _statusIsError = true;
      });
      return;
    }
    final playhead = doc.Q.of(widget.controller.session.playheadUs, 1000000);
    final plan = CaptionBatchDiagnosticsPanel.planSplitSelectedCue(
      cues,
      targetId: targetId,
      playhead: playhead,
    );
    if (plan.errorMessage != null || plan.rightCueId == null) {
      setState(() {
        _copiedSummary = false;
        _statusMessage = plan.errorMessage ?? '无法拆分当前字幕';
        _statusIsError = true;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage:
          '已拆分字幕 $targetId → $targetId + ${plan.rightCueId}（${_formatRationalTime(plan.splitAt!)}，已保护手改）',
      idPrefix: 'caption_batch_split',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  void _applyMergeWithNextCue(List<doc.CaptionCue> cues) {
    final targetId = _selectedCueId;
    if (targetId == null) {
      setState(() {
        _copiedSummary = false;
        _statusMessage = '请先选中要合并的字幕条目';
        _statusIsError = true;
      });
      return;
    }
    final plan = CaptionBatchDiagnosticsPanel.planMergeWithNextCue(
      cues,
      targetId: targetId,
    );
    if (plan.errorMessage != null || plan.mergedNextCueId == null) {
      setState(() {
        _copiedSummary = false;
        _statusMessage = plan.errorMessage ?? '无法合并下一条字幕';
        _statusIsError = true;
      });
      return;
    }
    final outcome = widget.controller.applyDocumentEditOperation(
      doc.SetCaptions(doc.CaptionStore(plan.cues), automatic: false),
      okMessage: '已合并字幕 $targetId + ${plan.mergedNextCueId}（已保护手改）',
      idPrefix: 'caption_batch_merge',
    );
    setState(() {
      _copiedSummary = false;
      _syncSelectionFromDocument();
      _statusMessage = outcome.ok
          ? outcome.message
          : '${outcome.code}: ${outcome.message}';
      _statusIsError = !outcome.ok;
    });
  }

  ({int num, int den}) _readSequenceFrameRate(Map<String, dynamic> docJson) {
    final sequences = (docJson['sequences'] as List?) ?? const <Object?>[];
    if (sequences.isEmpty || sequences.first is! Map) {
      return (num: 30, den: 1);
    }
    final seq = sequences.first as Map;
    final fr = seq['frameRate'];
    if (fr is Map) {
      final n = fr['n'] ?? fr['num'];
      final d = fr['d'] ?? fr['den'];
      final nInt = n is int ? n : int.tryParse('$n') ?? 30;
      final dInt = d is int ? d : int.tryParse('$d') ?? 1;
      if (nInt > 0 && dInt > 0) {
        return (num: nInt, den: dInt);
      }
    }
    return (num: 30, den: 1);
  }

  bool _allStylesZeroBurnIn(Map<String, dynamic> docJson) {
    final cues = _readCues(docJson);
    for (final cue in cues) {
      final style = doc.readProjectCaptionStyle(docJson, cue.id);
      if (style != null && style['styleEffectId'] != null) {
        return false;
      }
    }
    return true;
  }

  ({doc.CaptionExport? export, String? errorCode}) _computeSidecarPreview(
    doc.ProjectDocument document,
  ) {
    try {
      final result = doc.exportCaptionSidecar(
        document,
        _previewMode.format,
        fontPolicy: widget.assFontPolicy,
        includeMotion: _previewMode.includeMotion,
      );
      return (export: result, errorCode: null);
    } on StudioException catch (e) {
      return (export: null, errorCode: e.code);
    }
  }

  String _formatRationalTime(doc.Q q) {
    final totalMs = ((q.n * BigInt.from(1000)) ~/ q.d).toInt();
    final safeMs = totalMs < 0 ? 0 : totalMs;
    final minutes = safeMs ~/ 60000;
    final seconds = (safeMs % 60000) ~/ 1000;
    final ms = safeMs % 1000;
    final mStr = minutes.toString().padLeft(2, '0');
    final sStr = seconds.toString().padLeft(2, '0');
    final msStr = ms.toString().padLeft(3, '0');
    return '$mStr:$sStr.$msStr';
  }

  Key _filterKeyFor(CaptionBatchCueFilter filter) {
    return switch (filter) {
      CaptionBatchCueFilter.all => CaptionBatchDiagnosticsPanel.filterAllKey,
      CaptionBatchCueFilter.manual =>
        CaptionBatchDiagnosticsPanel.filterManualKey,
      CaptionBatchCueFilter.unlocked =>
        CaptionBatchDiagnosticsPanel.filterUnlockedKey,
      CaptionBatchCueFilter.overlaps =>
        CaptionBatchDiagnosticsPanel.filterOverlapsKey,
    };
  }

  Widget _buildDiagBadge({
    required Key key,
    required String label,
    required int colorHex,
  }) {
    final color = Color(colorHex);
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surfaceRaised),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    bool primary = false,
    bool? selected,
  }) {
    final button = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: _kMinTouch,
        minHeight: _kMinTouch,
      ),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(_kMinTouch, _kMinTouch),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          ),
          backgroundColor: primary
              ? const Color(EditingBayTokens.accent)
              : const Color(EditingBayTokens.surfaceRaised),
          foregroundColor: primary
              ? const Color(EditingBayTokens.onAccent)
              : const Color(EditingBayTokens.textPrimary),
          side: BorderSide(
            color: primary
                ? const Color(EditingBayTokens.accent)
                : const Color(EditingBayTokens.hairline),
          ),
        ),
        child: Text(label),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: onPressed != null,
        selected: selected,
        child: button,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final document = widget.controller.nleDocument;
    final docJson = document.toJson();
    final cues = _readCues(docJson);
    final overlaps = doc.diagnoseCaptionOverlaps(
      widget.diagnosticCuesOverride ?? cues,
    );
    final overlappingCueIds = <String>{
      for (final o in overlaps) ...[o.firstCueId, o.secondCueId],
    };
    final fps = _readSequenceFrameRate(docJson);
    final zeroBurnIn = _allStylesZeroBurnIn(docJson);
    final preview = _computeSidecarPreview(document);
    final warningLines = preview.export == null
        ? const <String>[]
        : doc.describeCaptionSidecarWarnings(preview.export!.warnings);

    final statusBadgeLabel = cues.isEmpty
        ? '状态：无字幕'
        : (overlaps.isNotEmpty ? '状态：发现重叠' : '状态：就绪');
    final statusBadgeColor = cues.isEmpty
        ? EditingBayTokens.textSecondary
        : (overlaps.isNotEmpty
              ? EditingBayTokens.statusWarn
              : EditingBayTokens.statusOk);

    final manualCount = cues.where((c) => c.manualFields.isNotEmpty).length;
    final unlockedCount = cues.length - manualCount;
    final overlapCueCount = cues
        .where((c) => overlappingCueIds.contains(c.id))
        .length;

    final chipFilteredCues = switch (_cueFilter) {
      CaptionBatchCueFilter.all => cues,
      CaptionBatchCueFilter.manual => cues
          .where((c) => c.manualFields.isNotEmpty)
          .toList(growable: false),
      CaptionBatchCueFilter.unlocked => cues
          .where((c) => c.manualFields.isEmpty)
          .toList(growable: false),
      CaptionBatchCueFilter.overlaps => cues
          .where((c) => overlappingCueIds.contains(c.id))
          .toList(growable: false),
    };
    final normalizedSearch = _searchQuery.trim().toLowerCase();
    final filteredCues = normalizedSearch.isEmpty
        ? chipFilteredCues
        : chipFilteredCues
              .where((c) => c.text.toLowerCase().contains(normalizedSearch))
              .toList(growable: false);

    final styleDiagColor = preview.errorCode != null
        ? EditingBayTokens.statusError
        : (warningLines.isNotEmpty
              ? EditingBayTokens.statusWarn
              : EditingBayTokens.statusOk);
    final styleDiagLabel = preview.errorCode != null
        ? '导出阻断: ${preview.errorCode}'
        : (warningLines.isNotEmpty
              ? '样式/格式告警: ${warningLines.length} 项'
              : '样式与字体无告警');

    final previewText = preview.export?.text ?? '';
    final canCopyPreview = preview.errorCode == null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              const Text(
                '字幕批量编辑 · I-010 诊断与旁挂导出预览',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              _buildDiagBadge(
                key: CaptionBatchDiagnosticsPanel.statusBadgeKey,
                label: statusBadgeLabel,
                colorHex: statusBadgeColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Section 2: I-010 Diagnostics Strip
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildDiagBadge(
                key: const Key('caption-diag-overlap'),
                label: overlaps.isEmpty
                    ? '无时间重叠'
                    : '发现 ${overlaps.length} 处重叠',
                colorHex: overlaps.isEmpty
                    ? EditingBayTokens.statusOk
                    : EditingBayTokens.statusWarn,
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-fps'),
                label: '${fps.num}/${fps.den} fps · Q精确',
                colorHex: EditingBayTokens.statusInfo,
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-style'),
                label: styleDiagLabel,
                colorHex: styleDiagColor,
              ),
              _buildDiagBadge(
                key: const Key('caption-diag-burnin'),
                label: zeroBurnIn ? '独立旁挂 · 零烧录' : '检测到异常烧录标记',
                colorHex: zeroBurnIn
                    ? EditingBayTokens.statusOk
                    : EditingBayTokens.statusError,
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Section 1: CapCut Batch Caption List + 4-state inline filter
          if (cues.isEmpty)
            Container(
              key: CaptionBatchDiagnosticsPanel.emptyCardKey,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
              ),
              child: const Text(
                '当前工程暂无字幕条目。',
                style: TextStyle(color: Color(EditingBayTokens.textSecondary)),
              ),
            )
          else ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final filter in CaptionBatchCueFilter.values)
                  _buildActionButton(
                    key: _filterKeyFor(filter),
                    label: switch (filter) {
                      CaptionBatchCueFilter.all =>
                        '${filter.label} (${cues.length})',
                      CaptionBatchCueFilter.manual =>
                        '${filter.label} ($manualCount)',
                      CaptionBatchCueFilter.unlocked =>
                        '${filter.label} ($unlockedCount)',
                      CaptionBatchCueFilter.overlaps =>
                        '${filter.label} ($overlapCueCount)',
                    },
                    primary: _cueFilter == filter,
                    selected: _cueFilter == filter,
                    onPressed: () => _selectFilter(filter),
                  ),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 160,
                    maxWidth: 260,
                  ),
                  child: TextField(
                    key: CaptionBatchDiagnosticsPanel.searchInputKey,
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                        _copiedSummary = false;
                      });
                    },
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textPrimary),
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      isDense: true,
                      labelText:
                          '搜索关键词（${filteredCues.length}/${cues.length}）',
                      labelStyle: const TextStyle(
                        color: Color(EditingBayTokens.textSecondary),
                        fontSize: 12,
                      ),
                      filled: true,
                      fillColor: const Color(EditingBayTokens.surfaceRaised),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_searchQuery.isNotEmpty)
                  _buildActionButton(
                    key: CaptionBatchDiagnosticsPanel.searchClearButtonKey,
                    label: '清空搜索',
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                        _copiedSummary = false;
                      });
                    },
                  ),
              ],
            ),

            const SizedBox(height: 8),
            const SizedBox(height: 8),
            if (filteredCues.isEmpty)
              Semantics(
                liveRegion: true,
                child: Container(
                  key: CaptionBatchDiagnosticsPanel.filterEmptyKey,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(EditingBayTokens.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    border: Border.all(
                      color: const Color(EditingBayTokens.hairline),
                    ),
                  ),
                  child: Text(
                    normalizedSearch.isEmpty
                        ? '当前筛选「${_cueFilter.label}」暂无匹配字幕，可切回「全部」查看。'
                        : '当前筛选「${_cueFilter.label}」+ 关键词「${_searchQuery.trim()}」暂无匹配字幕。',
                    style: const TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                      fontSize: 12,
                    ),
                  ),
                ),
              )
            else
              for (final cue in filteredCues)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Semantics(
                    button: true,
                    selected: cue.id == _selectedCueId,
                    child: InkWell(
                      key: Key('caption-batch-row-${cue.id}'),
                      onTap: () => _selectCue(cue),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: _kMinTouch,
                          minHeight: _kMinTouch,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(EditingBayTokens.surfaceRaised),
                            borderRadius: BorderRadius.circular(
                              EditingBayTokens.cardRadius,
                            ),
                            border: Border.all(
                              color: cue.id == _selectedCueId
                                  ? const Color(EditingBayTokens.accent)
                                  : const Color(EditingBayTokens.hairline),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${cue.id} · ${_formatRationalTime(cue.range.start)} – ${_formatRationalTime(cue.range.end)}',
                                    style: const TextStyle(
                                      color: Color(
                                        EditingBayTokens.textSecondary,
                                      ),
                                      fontSize: 12,
                                    ),
                                  ),
                                  if (cue.manualFields.isNotEmpty)
                                    Text(
                                      '已手改: ${(cue.manualFields.toList()..sort()).join(',')}',
                                      style: const TextStyle(
                                        color: Color(
                                          EditingBayTokens.statusInfo,
                                        ),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                cue.text,
                                style: const TextStyle(
                                  color: Color(EditingBayTokens.textPrimary),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('caption-batch-text-field'),
              controller: _textController,
              maxLines: 3,
              minLines: 2,
              style: const TextStyle(
                color: Color(EditingBayTokens.textPrimary),
              ),
              decoration: const InputDecoration(
                labelText: '编辑选中字幕正文（保留 Emoji / RTL / 换行）',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildActionButton(
                  key: const Key('caption-batch-save-manual'),
                  label: '保存手改',
                  primary: true,
                  onPressed: () => _saveManualEdit(cues),
                ),
                _buildActionButton(
                  key: const Key('caption-batch-asr-rerun'),
                  label: '模拟 ASR 重跑',
                  onPressed: () => _simulateAsrRerun(cues),
                ),
                _buildActionButton(
                  key: const Key('caption-batch-undo'),
                  label: '撤销',
                  onPressed: widget.controller.session.canUndo ? _undo : null,
                ),
                _buildActionButton(
                  key: const Key('caption-batch-redo'),
                  label: '重做',
                  onPressed: widget.controller.session.canRedo ? _redo : null,
                ),
              ],
            ),
          ],
          if (_statusMessage != null) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Container(
              key: const Key('caption-batch-status-banner'),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: Color(
                    _statusIsError
                        ? EditingBayTokens.statusError
                        : EditingBayTokens.statusOk,
                  ),
                ),
              ),
              child: Text(
                _statusMessage!,
                style: TextStyle(
                  color: Color(
                    _statusIsError
                        ? EditingBayTokens.statusError
                        : EditingBayTokens.statusOk,
                  ),
                  fontSize: 12,
                ),
              ),
            ),
            ),
          ],
          const SizedBox(height: 12),
          // Section 3: SRT / VTT / ASS Sidecar Export Preview
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              const Text(
                '旁挂字幕导出只读预览（纯内存 · 零烧录）',
                style: TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (canCopyPreview)
                _buildActionButton(
                  key: CaptionBatchDiagnosticsPanel.copyPreviewButtonKey,
                  label: '复制旁挂摘要',
                  onPressed: () => _copyDeterministicSummary(
                    CaptionBatchDiagnosticsPanel
                        .buildDeterministicPreviewSummaryText(
                      mode: _previewMode,
                      cueCount: cues.length,
                      overlapCount: overlaps.length,
                      fpsNum: fps.num,
                      fpsDen: fps.den,
                      warningLines: warningLines,
                      previewText: previewText,
                    ),
                  ),
                ),
            ],
          ),
          if (canCopyPreview && _copiedSummary) ...[
            const SizedBox(height: 8),
            _buildDiagBadge(
              key: CaptionBatchDiagnosticsPanel.copiedBadgeKey,
              label: '已复制旁挂导出摘要',
              colorHex: EditingBayTokens.statusOk,
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in CaptionSidecarPreviewMode.values)
                _buildActionButton(
                  key: Key(switch (mode) {
                    CaptionSidecarPreviewMode.srt => 'caption-export-chip-srt',
                    CaptionSidecarPreviewMode.vtt => 'caption-export-chip-vtt',
                    CaptionSidecarPreviewMode.assStatic =>
                      'caption-export-chip-ass-static',
                    CaptionSidecarPreviewMode.assAnimated =>
                      'caption-export-chip-ass-animated',
                  }),
                  label: mode.label,
                  primary: _previewMode == mode,
                  selected: _previewMode == mode,
                  onPressed: () => _selectPreviewMode(mode),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (preview.errorCode != null)
            Container(
              key: const Key('caption-batch-export-error'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: const Color(EditingBayTokens.statusError),
                ),
              ),
              child: Text(
                '无法导出 ${_previewMode.label}：${preview.errorCode}（需显式配置 AssFontLayoutPolicy）',
                style: const TextStyle(
                  color: Color(EditingBayTokens.statusError),
                  fontSize: 12,
                ),
              ),
            )
          else ...[
            if (warningLines.isNotEmpty)
              Container(
                key: const Key('caption-batch-export-warnings'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surfaceRaised),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusWarn),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final line in warningLines)
                      Text(
                        '• $line',
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusWarn),
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
            Container(
              key: const Key('caption-batch-export-preview'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
              ),
              child: Text(
                previewText,
                style: const TextStyle(
                  color: Color(EditingBayTokens.textPrimary),
                  fontSize: 12,
                ),
              ),
            ),
          ],
          if (cues.isNotEmpty) ...[
            const SizedBox(height: 10),
            // Slice C36: Inline batch find & replace + whole-track timing shift
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '批量查找替换 · 整轨时码偏移（单步可逆 · 自动防 ASR 覆盖）',
                    style: TextStyle(
                      color: Color(EditingBayTokens.textSecondary),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 140,
                          maxWidth: 220,
                        ),
                        child: TextField(
                          key: CaptionBatchDiagnosticsPanel.findInputKey,
                          controller: _findController,
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: '查找内容',
                            labelStyle: const TextStyle(
                              color: Color(EditingBayTokens.textSecondary),
                              fontSize: 12,
                            ),
                            filled: true,
                            fillColor: const Color(EditingBayTokens.surface),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                            ),
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 140,
                          maxWidth: 220,
                        ),
                        child: TextField(
                          key: CaptionBatchDiagnosticsPanel.replaceInputKey,
                          controller: _replaceController,
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                            fontSize: 13,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            labelText: '替换为',
                            labelStyle: const TextStyle(
                              color: Color(EditingBayTokens.textSecondary),
                              fontSize: 12,
                            ),
                            filled: true,
                            fillColor: const Color(EditingBayTokens.surface),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                EditingBayTokens.cardRadius,
                              ),
                            ),
                          ),
                        ),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.caseSensitiveToggleKey,
                        label: _caseSensitive ? '区分大小写：开' : '区分大小写：关',
                        primary: _caseSensitive,
                        selected: _caseSensitive,
                        onPressed: () {
                          setState(() {
                            _caseSensitive = !_caseSensitive;
                            _copiedSummary = false;
                          });
                        },
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.replaceAllButtonKey,
                        label: '全部替换',
                        primary: true,
                        onPressed: () => _applyBatchFindReplace(cues),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        '整轨时码偏移：',
                        style: TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                          fontSize: 12,
                        ),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftMinus500Key,
                        label: '-500ms',
                        onPressed: () => _applyBatchTimingShift(cues, -500),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftMinus100Key,
                        label: '-100ms',
                        onPressed: () => _applyBatchTimingShift(cues, -100),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftPlus100Key,
                        label: '+100ms',
                        onPressed: () => _applyBatchTimingShift(cues, 100),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.shiftPlus500Key,
                        label: '+500ms',
                        onPressed: () => _applyBatchTimingShift(cues, 500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(
                        '字幕拆分与合并：',
                        style: TextStyle(
                          color: Color(EditingBayTokens.textSecondary),
                          fontSize: 12,
                        ),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.splitCueButtonKey,
                        label: '拆分当前字幕',
                        onPressed: () => _applySplitSelectedCue(cues),
                      ),
                      _buildActionButton(
                        key: CaptionBatchDiagnosticsPanel.mergeNextCueButtonKey,
                        label: '合并下一条',
                        onPressed: () => _applyMergeWithNextCue(cues),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
