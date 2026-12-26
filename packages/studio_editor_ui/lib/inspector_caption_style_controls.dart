/// Slice C1 (2026-12-25): Inspector inline controls for U3 document-level
/// `SetCaptionStyle` / `RemoveCaptionStyle` (`extensions['studio.caption_style.v1']`).
///
/// Web-safe pure Flutter/Dart: no `dart:io`, no `flutter/material.dart`,
/// no `studio_sdk`, no modal dialogs, and no hardcoded `Color(0x...)`.
/// Preserves zero caption burn-in (`styleEffectId` stays `null`) and ASR
/// manual-edit protection.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;
const int _kMinFontSize = 16;
const int _kMaxFontSize = 120;
const int _kFontSizeStep = 2;
const int _kDefaultFontSize = 44;

final class _CaptionStylePreset {
  const _CaptionStylePreset({
    required this.id,
    required this.label,
    required this.parameters,
  });

  final String id;
  final String label;
  final Map<String, Object?> parameters;
}

const List<_CaptionStylePreset> _kCaptionStylePresets = [
  _CaptionStylePreset(
    id: 'clean_white',
    label: '干净白字',
    parameters: {
      'presetId': 'clean_white',
      'fontSize': 44,
      'textColor': '#FFFFFF',
      'outlineColor': '#000000',
      'outlineWidth': 2,
      'backgroundOpacity': 0.0,
      'bold': false,
    },
  ),
  _CaptionStylePreset(
    id: 'black_box',
    label: '黑底白字',
    parameters: {
      'presetId': 'black_box',
      'fontSize': 44,
      'textColor': '#FFFFFF',
      'outlineColor': '#000000',
      'outlineWidth': 1,
      'backgroundColor': '#000000',
      'backgroundOpacity': 0.72,
      'bold': false,
    },
  ),
  _CaptionStylePreset(
    id: 'yellow_outline',
    label: '黑描边黄字',
    parameters: {
      'presetId': 'yellow_outline',
      'fontSize': 48,
      'textColor': '#FFE047',
      'outlineColor': '#000000',
      'outlineWidth': 3,
      'backgroundOpacity': 0.0,
      'bold': true,
    },
  ),
  _CaptionStylePreset(
    id: 'bold_emphasis',
    label: '粗体强调',
    parameters: {
      'presetId': 'bold_emphasis',
      'fontSize': 52,
      'textColor': '#FFFFFF',
      'outlineColor': '#111827',
      'outlineWidth': 3,
      'backgroundColor': '#1E293B',
      'backgroundOpacity': 0.55,
      'bold': true,
    },
  ),
];

/// CapCut-aligned inline caption style panel ("文本 → 样式") backed directly by
/// `controller.nleDocument` and `controller.applyDocumentEditOperation`.
class InspectorCaptionStyleControls extends StatefulWidget {
  const InspectorCaptionStyleControls({
    super.key,
    required this.controller,
    this.onSummaryCopied,
  });

  static const Key statusBadgeKey = Key('inspector-caption-style-status-badge');
  static const Key copySummaryKey = Key('inspector-caption-style-copy-summary');
  static const Key copiedNoticeKey = Key('inspector-caption-style-copied-notice');

  static const List<String> permanentHonestyLocks = <String>[
    'burnInToMp4OrPreview=false',
    'styleEffectIdIsNull=true',
    'asrNeverOverwritesManualEdits=true',
    'arbitraryAssLosslessRoundtrip=false',
    'previewExportConsistent=false',
    'verifiedOnLinuxCpuOnly=true',
  ];

  final ProfessionalWorkbenchController controller;
  final ValueChanged<String>? onSummaryCopied;

  /// Pure static, zero-clock deterministic summary of the current document
  /// caption style state for diagnostics and clipboard export.
  static String buildDeterministicStyleSummary(
    Map<String, dynamic> projectJson, {
    String? activeCaptionId,
  }) {
    final captions = (projectJson['captions'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
    final sequences = projectJson['sequences'] as List? ?? const [];
    final tracks = sequences.isNotEmpty && sequences.first is Map
        ? ((sequences.first as Map)['tracks'] as List? ?? const [])
              .whereType<Map>()
              .toList(growable: false)
        : const <Map>[];
    final lockedTrackIds = <String>{
      for (final t in tracks)
        if (t['kind'] == 'caption' &&
            t['locked'] == true &&
            t['id'] is String)
          t['id'] as String,
    };

    String? resolvedId = activeCaptionId;
    if (resolvedId == null || !captions.any((c) => c['id'] == resolvedId)) {
      resolvedId = captions.isNotEmpty ? captions.first['id'] as String? : null;
    }
    final activeCaption = resolvedId == null
        ? null
        : captions.firstWhere((c) => c['id'] == resolvedId);
    final activeTrackId = activeCaption?['trackId'] as String?;
    final trackLocked =
        activeTrackId != null && lockedTrackIds.contains(activeTrackId);

    final currentStyle = resolvedId == null
        ? null
        : doc.readProjectCaptionStyle(projectJson, resolvedId);
    final styleEnabled = currentStyle?['enabled'] == true;
    final styleParams = currentStyle?['parameters'] is Map
        ? Map<String, dynamic>.from(currentStyle!['parameters'] as Map)
        : const <String, dynamic>{};

    final styleState = resolvedId == null
        ? 'empty'
        : currentStyle == null
            ? 'default'
            : (styleEnabled ? 'enabled' : 'disabled');
    final presetId = styleParams['presetId'] as String? ?? 'none';
    final fontSize = styleParams['fontSize'] is num
        ? (styleParams['fontSize'] as num).round()
        : _kDefaultFontSize;
    final outlineWidth = styleParams['outlineWidth'] is num
        ? (styleParams['outlineWidth'] as num).round()
        : 2;
    final bgOpacity = styleParams['backgroundOpacity'] is num
        ? (styleParams['backgroundOpacity'] as num).toDouble()
        : 0.0;
    final fontRef = styleParams['fontRef'] as String? ?? 'default';

    var unlockedCount = 0;
    var styledUnlockedCount = 0;
    for (final cap in captions) {
      final id = cap['id'];
      if (id is! String) continue;
      final tid = cap['trackId'] as String?;
      if (tid != null && lockedTrackIds.contains(tid)) continue;
      unlockedCount++;
      if (doc.readProjectCaptionStyle(projectJson, id) != null) {
        styledUnlockedCount++;
      }
    }

    final lines = <String>[
      'studio.caption.style.summary.v1',
      'activeCaptionId=${resolvedId ?? 'none'}',
      'trackLocked=$trackLocked',
      'styleState=$styleState',
      'presetId=$presetId',
      'fontSize=${fontSize}px',
      'outlineWidth=${outlineWidth}px',
      'backgroundOpacity=${bgOpacity.toStringAsFixed(2)}',
      'fontRef=$fontRef',
      'captionCount=${captions.length}',
      'unlockedCaptionCount=$unlockedCount',
      'styledUnlockedCount=$styledUnlockedCount',
      ...permanentHonestyLocks,
    ];
    return lines.join('\n');
  }

  @override
  State<InspectorCaptionStyleControls> createState() =>
      _InspectorCaptionStyleControlsState();
}

class _InspectorCaptionStyleControlsState
    extends State<InspectorCaptionStyleControls> {
  String? _selectedCaptionId;
  InspectorEditOutcome? _lastOutcome;
  bool _copiedNoticeVisible = false;

  @override
  void didUpdateWidget(covariant InspectorCaptionStyleControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _selectedCaptionId = null;
      _lastOutcome = null;
      _copiedNoticeVisible = false;
    }
  }

  Future<void> _copySummary(
    Map<String, dynamic> projectJson,
    String activeId,
  ) async {
    final summary = InspectorCaptionStyleControls.buildDeterministicStyleSummary(
      projectJson,
      activeCaptionId: activeId,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    widget.onSummaryCopied?.call(summary);
    if (mounted) {
      setState(() => _copiedNoticeVisible = true);
    }
  }

  Widget _semanticButton({
    required Key key,
    required Widget child,
    required ButtonStyle style,
    required VoidCallback? onPressed,
    bool selected = false,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: onPressed != null,
        child: OutlinedButton(
          key: key,
          style: style,
          onPressed: onPressed,
          child: child,
        ),
      ),
    );
  }

  ButtonStyle get _buttonStyle => OutlinedButton.styleFrom(
    minimumSize: const Size(_kMinTouch, _kMinTouch),
    foregroundColor: const Color(EditingBayTokens.textPrimary),
    side: const BorderSide(color: Color(EditingBayTokens.hairline)),
  );

  ButtonStyle get _selectedButtonStyle => OutlinedButton.styleFrom(
    minimumSize: const Size(_kMinTouch, _kMinTouch),
    backgroundColor: const Color(EditingBayTokens.accent),
    foregroundColor: const Color(EditingBayTokens.onAccent),
    side: const BorderSide(color: Color(EditingBayTokens.accent)),
  );

  void _commit(
    doc.EditOperation op, {
    required String okMessage,
  }) {
    final outcome = widget.controller.applyDocumentEditOperation(
      op,
      okMessage: okMessage,
      idPrefix: 'pro-cap-style',
    );
    setState(() {
      _lastOutcome = outcome;
      _copiedNoticeVisible = false;
    });
  }

  void _applyPreset(
    String captionId,
    _CaptionStylePreset preset,
    Map<String, dynamic>? currentStyle,
  ) {
    final nextParams = Map<String, Object?>.from(preset.parameters);
    final existingParams = currentStyle?['parameters'];
    if (existingParams is Map && existingParams['fontRef'] is String) {
      nextParams['fontRef'] = existingParams['fontRef'];
    }
    _commit(
      doc.SetCaptionStyle(
        captionId: captionId,
        parameters: nextParams,
        enabled: true,
      ),
      okMessage: '已应用字幕样式「${preset.label}」',
    );
  }

  void _stepFontSize(
    String captionId,
    int delta,
    Map<String, dynamic>? currentStyle,
  ) {
    final existingParams = currentStyle?['parameters'] is Map
        ? Map<String, Object?>.from(currentStyle!['parameters'] as Map)
        : Map<String, Object?>.from(_kCaptionStylePresets.first.parameters);
    final rawSize = existingParams['fontSize'];
    final currentSize = rawSize is num ? rawSize.round() : _kDefaultFontSize;
    final nextSize = (currentSize + delta).clamp(_kMinFontSize, _kMaxFontSize);
    existingParams['fontSize'] = nextSize;
    final enabled = currentStyle?['enabled'] is bool
        ? currentStyle!['enabled'] as bool
        : true;
    _commit(
      doc.SetCaptionStyle(
        captionId: captionId,
        parameters: existingParams,
        enabled: enabled,
      ),
      okMessage: '已调整字幕字号至 ${nextSize}px',
    );
  }

  void _selectFontRef(
    String captionId,
    String? fontRefId,
    Map<String, dynamic>? currentStyle,
  ) {
    final existingParams = currentStyle?['parameters'] is Map
        ? Map<String, Object?>.from(currentStyle!['parameters'] as Map)
        : Map<String, Object?>.from(_kCaptionStylePresets.first.parameters);
    if (fontRefId == null) {
      existingParams.remove('fontRef');
    } else {
      existingParams['fontRef'] = fontRefId;
    }
    final enabled = currentStyle?['enabled'] is bool
        ? currentStyle!['enabled'] as bool
        : true;
    _commit(
      doc.SetCaptionStyle(
        captionId: captionId,
        parameters: existingParams,
        enabled: enabled,
      ),
      okMessage: fontRefId == null ? '已恢复字幕默认字体' : '已切换字幕字体 $fontRefId',
    );
  }

  void _toggleEnabled(
    String captionId,
    Map<String, dynamic>? currentStyle,
  ) {
    final existingParams = currentStyle?['parameters'] is Map
        ? Map<String, Object?>.from(currentStyle!['parameters'] as Map)
        : Map<String, Object?>.from(_kCaptionStylePresets.first.parameters);
    final currentEnabled = currentStyle?['enabled'] is bool
        ? currentStyle!['enabled'] as bool
        : false;
    final nextEnabled = !currentEnabled;
    _commit(
      doc.SetCaptionStyle(
        captionId: captionId,
        parameters: existingParams,
        enabled: nextEnabled,
      ),
      okMessage: nextEnabled ? '已启用字幕样式' : '已停用字幕样式',
    );
  }

  void _removeStyle(String captionId) {
    _commit(
      doc.RemoveCaptionStyle(captionId: captionId),
      okMessage: '已恢复字幕默认样式',
    );
  }

  void _setOutlineWidth(
    String captionId,
    int outlineWidth,
    Map<String, dynamic>? currentStyle,
  ) {
    final existingParams = currentStyle?['parameters'] is Map
        ? Map<String, Object?>.from(currentStyle!['parameters'] as Map)
        : Map<String, Object?>.from(_kCaptionStylePresets.first.parameters);
    existingParams['outlineWidth'] = outlineWidth;
    if (outlineWidth > 0 && existingParams['outlineColor'] is! String) {
      existingParams['outlineColor'] = '#000000';
    }
    final enabled = currentStyle?['enabled'] is bool
        ? currentStyle!['enabled'] as bool
        : true;
    _commit(
      doc.SetCaptionStyle(
        captionId: captionId,
        parameters: existingParams,
        enabled: enabled,
      ),
      okMessage: outlineWidth == 0
          ? '已关闭字幕描边'
          : '已调整字幕描边宽度至 ${outlineWidth}px',
    );
  }

  void _toggleBackground(
    String captionId,
    Map<String, dynamic>? currentStyle,
  ) {
    final existingParams = currentStyle?['parameters'] is Map
        ? Map<String, Object?>.from(currentStyle!['parameters'] as Map)
        : Map<String, Object?>.from(_kCaptionStylePresets.first.parameters);
    final currentOpacity = existingParams['backgroundOpacity'] is num
        ? (existingParams['backgroundOpacity'] as num).toDouble()
        : 0.0;
    final enableBg = currentOpacity <= 0.0;
    existingParams['backgroundOpacity'] = enableBg ? 0.72 : 0.0;
    if (enableBg && existingParams['backgroundColor'] is! String) {
      existingParams['backgroundColor'] = '#000000';
    }
    final enabled = currentStyle?['enabled'] is bool
        ? currentStyle!['enabled'] as bool
        : true;
    _commit(
      doc.SetCaptionStyle(
        captionId: captionId,
        parameters: existingParams,
        enabled: enabled,
      ),
      okMessage: enableBg ? '已开启字幕半透明底色' : '已关闭字幕底色',
    );
  }

  void _applyStyleToAll(
    List<Map<String, dynamic>> captions,
    Set<String> lockedTrackIds,
    Map<String, dynamic>? currentStyle,
  ) {
    final unlockedIds = <String>[];
    var skippedLocked = 0;
    for (final cap in captions) {
      final id = cap['id'];
      if (id is! String) continue;
      final trackId = cap['trackId'] as String?;
      if (trackId != null && lockedTrackIds.contains(trackId)) {
        skippedLocked++;
      } else {
        unlockedIds.add(id);
      }
    }
    if (unlockedIds.isEmpty) return;
    final baseParams = currentStyle?['parameters'] is Map
        ? Map<String, Object?>.from(currentStyle!['parameters'] as Map)
        : Map<String, Object?>.from(_kCaptionStylePresets.first.parameters);
    final enabled = currentStyle?['enabled'] is bool
        ? currentStyle!['enabled'] as bool
        : true;
    final ops = <doc.EditOperation>[
      for (final id in unlockedIds)
        doc.SetCaptionStyle(
          captionId: id,
          parameters: Map<String, Object?>.from(baseParams),
          enabled: enabled,
        ),
    ];
    final skippedNote =
        skippedLocked > 0 ? '（跳过 $skippedLocked 条锁定轨字幕）' : '';
    _commit(
      doc.CompoundEditOperation(ops),
      okMessage: '已应用样式到 ${unlockedIds.length} 条字幕$skippedNote',
    );
  }

  void _removeStyleFromAll(
    List<Map<String, dynamic>> captions,
    Set<String> lockedTrackIds,
    Map<String, dynamic> projectJson,
  ) {
    final targetIds = <String>[];
    var skippedLocked = 0;
    for (final cap in captions) {
      final id = cap['id'];
      if (id is! String) continue;
      final trackId = cap['trackId'] as String?;
      if (trackId != null && lockedTrackIds.contains(trackId)) {
        skippedLocked++;
        continue;
      }
      if (doc.readProjectCaptionStyle(projectJson, id) != null) {
        targetIds.add(id);
      }
    }
    if (targetIds.isEmpty) return;
    final ops = <doc.EditOperation>[
      for (final id in targetIds) doc.RemoveCaptionStyle(captionId: id),
    ];
    final skippedNote =
        skippedLocked > 0 ? '（跳过 $skippedLocked 条锁定轨字幕）' : '';
    _commit(
      doc.CompoundEditOperation(ops),
      okMessage: '已重置 ${targetIds.length} 条字幕为默认样式$skippedNote',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller.session,
      builder: (context, _) {
        final projectJson = widget.controller.nleDocument.toJson();
        final captions = (projectJson['captions'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
        final fontRefs = (projectJson['fontRefs'] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
        final sequences = projectJson['sequences'] as List? ?? const [];
        final tracks = sequences.isNotEmpty && sequences.first is Map
            ? ((sequences.first as Map)['tracks'] as List? ?? const [])
                  .whereType<Map>()
                  .toList(growable: false)
            : const <Map>[];

        String? activeId = _selectedCaptionId;
        if (activeId == null || !captions.any((c) => c['id'] == activeId)) {
          activeId = captions.isNotEmpty ? captions.first['id'] as String? : null;
        }
        final activeCaption = activeId == null
            ? null
            : captions.firstWhere((c) => c['id'] == activeId);
        final activeTrackId = activeCaption?['trackId'] as String?;
        final isTrackLocked =
            activeTrackId != null &&
            tracks.any(
              (t) =>
                  t['id'] == activeTrackId &&
                  t['kind'] == 'caption' &&
                  t['locked'] == true,
            );

        final currentStyle = activeId == null
            ? null
            : doc.readProjectCaptionStyle(projectJson, activeId);
        final styleEnabled = currentStyle?['enabled'] == true;
        final styleParams = currentStyle?['parameters'] is Map
            ? Map<String, dynamic>.from(currentStyle!['parameters'] as Map)
            : const <String, dynamic>{};
        final activePresetId = styleParams['presetId'] as String?;
        final activeFontRef = styleParams['fontRef'] as String?;
        final activeFontSize = styleParams['fontSize'] is num
            ? (styleParams['fontSize'] as num).round()
            : _kDefaultFontSize;
        final activeOutlineWidth = styleParams['outlineWidth'] is num
            ? (styleParams['outlineWidth'] as num).round()
            : 2;
        final hasBackground = (styleParams['backgroundOpacity'] is num
                ? (styleParams['backgroundOpacity'] as num).toDouble()
                : 0.0) >
            0.0;
        final lockedCaptionTrackIds = <String>{
          for (final t in tracks)
            if (t['kind'] == 'caption' &&
                t['locked'] == true &&
                t['id'] is String)
              t['id'] as String,
        };
        var unlockedCaptionCount = 0;
        var styledUnlockedCount = 0;
        for (final cap in captions) {
          final id = cap['id'];
          if (id is! String) continue;
          final tid = cap['trackId'] as String?;
          if (tid != null && lockedCaptionTrackIds.contains(tid)) continue;
          unlockedCaptionCount++;
          if (doc.readProjectCaptionStyle(projectJson, id) != null) {
            styledUnlockedCount++;
          }
        }

        final last = _lastOutcome;
        final isEmpty = captions.isEmpty || activeId == null;
        final (String badgeText, int badgeColor) = isEmpty
            ? ('无文档字幕', EditingBayTokens.textSecondary)
            : isTrackLocked
                ? ('字幕轨已锁定（FIELD_LOCKED）', EditingBayTokens.statusWarn)
                : currentStyle == null
                    ? ('默认样式 · 未写入', EditingBayTokens.textSecondary)
                    : !styleEnabled
                        ? (
                            '样式已停用 · ${activeFontSize}px',
                            EditingBayTokens.statusWarn,
                          )
                        : (
                            '样式已启用 · ${activePresetId ?? 'custom'} · ${activeFontSize}px',
                            EditingBayTokens.statusOk,
                          );

        return Container(
          key: const Key('inspector-caption-style-section'),
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(EditingBayTokens.surface),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: const Color(EditingBayTokens.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  const Text(
                    '文档字幕样式（文本 → 样式）',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Color(EditingBayTokens.textPrimary),
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    container: true,
                    child: Container(
                      key: InspectorCaptionStyleControls.statusBadgeKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(EditingBayTokens.surfaceRaised),
                        borderRadius: BorderRadius.circular(
                          EditingBayTokens.cardRadius,
                        ),
                        border: Border.all(color: Color(badgeColor)),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(badgeColor),
                        ),
                      ),
                    ),
                  ),
                  if (!isEmpty)
                    _semanticButton(
                      key: InspectorCaptionStyleControls.copySummaryKey,
                      style: _buttonStyle,
                      onPressed: () => _copySummary(projectJson, activeId!),
                      child: const Text('复制样式摘要'),
                    ),
                ],
              ),
              if (_copiedNoticeVisible) ...[
                const SizedBox(height: 6),
                Semantics(
                  liveRegion: true,
                  child: const Text(
                    '已复制确定性字幕样式摘要',
                    key: InspectorCaptionStyleControls.copiedNoticeKey,
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(EditingBayTokens.statusOk),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              const Text(
                '仅写入独立字幕样式元数据（studio.caption_style.v1），不烧录进 MP4 或预览帧；手改字幕受保护不被 ASR 覆盖。',
                key: Key('inspector-caption-style-redline-note'),
                style: TextStyle(
                  fontSize: 12,
                  color: Color(EditingBayTokens.textSecondary),
                ),
              ),
              const SizedBox(height: 8),
              if (isEmpty)
                const Text(
                  '当前工程暂无文档字幕，请先添加或导入字幕后再设置样式。',
                  key: Key('inspector-caption-style-empty'),
                  style: TextStyle(
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                )
              else ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final cap in captions)
                      _semanticButton(
                        key: Key('inspector-caption-style-select-${cap['id']}'),
                        selected: cap['id'] == activeId,
                        style: cap['id'] == activeId
                            ? _selectedButtonStyle
                            : _buttonStyle,
                        onPressed: () {
                          setState(() {
                            _selectedCaptionId = cap['id'] as String?;
                            _lastOutcome = null;
                            _copiedNoticeVisible = false;
                          });
                        },
                        child: Text(
                          '${cap['id']}: ${_truncate('${cap['text'] ?? ''}')}',
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  currentStyle == null
                      ? '样式状态：默认样式（未写入 studio.caption_style.v1）'
                      : '样式状态：${styleEnabled ? '已启用' : '已停用'} · 字号 ${activeFontSize}px'
                            '${activeFontRef == null ? '' : ' · 字体 $activeFontRef'}',
                  key: const Key('inspector-caption-style-summary'),
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
                  ),
                ),
                if (isTrackLocked) ...[
                  const SizedBox(height: 6),
                  Semantics(
                    liveRegion: true,
                    child: const Text(
                      '字幕轨已锁定：样式修改将被内联拒绝（FIELD_LOCKED），工程未改动',
                      key: Key('inspector-caption-style-locked-banner'),
                      style: TextStyle(
                        color: Color(EditingBayTokens.statusWarn),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                const Text(
                  '样式预设（单步提交，可撤销）',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in _kCaptionStylePresets)
                      _semanticButton(
                        key: Key('inspector-caption-style-preset-${preset.id}'),
                        selected: activePresetId == preset.id && styleEnabled,
                        style: activePresetId == preset.id && styleEnabled
                            ? _selectedButtonStyle
                            : _buttonStyle,
                        onPressed: () =>
                            _applyPreset(activeId!, preset, currentStyle),
                        child: Text(preset.label),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _semanticButton(
                      key: const Key('inspector-caption-style-fontsize-dec'),
                      style: _buttonStyle,
                      onPressed: () => _stepFontSize(
                        activeId!,
                        -_kFontSizeStep,
                        currentStyle,
                      ),
                      child: const Text('字号 −'),
                    ),
                    Text(
                      '${activeFontSize}px',
                      key: const Key('inspector-caption-style-fontsize-value'),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                      ),
                    ),
                    _semanticButton(
                      key: const Key('inspector-caption-style-fontsize-inc'),
                      style: _buttonStyle,
                      onPressed: () => _stepFontSize(
                        activeId!,
                        _kFontSizeStep,
                        currentStyle,
                      ),
                      child: const Text('字号 +'),
                    ),
                    _semanticButton(
                      key: const Key('inspector-caption-style-toggle-enabled'),
                      selected: styleEnabled,
                      style: styleEnabled ? _selectedButtonStyle : _buttonStyle,
                      onPressed: () => _toggleEnabled(activeId!, currentStyle),
                      child: Text(styleEnabled ? '停用样式' : '启用样式'),
                    ),
                    _semanticButton(
                      key: const Key('inspector-caption-style-remove'),
                      style: _buttonStyle,
                      onPressed: () => _removeStyle(activeId!),
                      child: const Text('恢复默认样式'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '描边与底色',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(EditingBayTokens.textSecondary),
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final entry in const [
                      (0, '无描边'),
                      (2, '细描边'),
                      (4, '粗描边'),
                    ])
                      _semanticButton(
                        key: Key('inspector-caption-style-outline-${entry.$1}'),
                        selected:
                            activeOutlineWidth == entry.$1 && styleEnabled,
                        style: activeOutlineWidth == entry.$1 && styleEnabled
                            ? _selectedButtonStyle
                            : _buttonStyle,
                        onPressed: () => _setOutlineWidth(
                          activeId!,
                          entry.$1,
                          currentStyle,
                        ),
                        child: Text(entry.$2),
                      ),
                    _semanticButton(
                      key: const Key('inspector-caption-style-bg-toggle'),
                      selected: hasBackground && styleEnabled,
                      style: hasBackground && styleEnabled
                          ? _selectedButtonStyle
                          : _buttonStyle,
                      onPressed: () =>
                          _toggleBackground(activeId!, currentStyle),
                      child: Text(hasBackground ? '底色：开' : '底色：关'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _semanticButton(
                      key: const Key('inspector-caption-style-apply-all'),
                      style: _buttonStyle,
                      onPressed: unlockedCaptionCount > 0
                          ? () => _applyStyleToAll(
                                captions,
                                lockedCaptionTrackIds,
                                currentStyle,
                              )
                          : null,
                      child: const Text('应用到全部字幕'),
                    ),
                    _semanticButton(
                      key: const Key('inspector-caption-style-remove-all'),
                      style: _buttonStyle,
                      onPressed: styledUnlockedCount > 0
                          ? () => _removeStyleFromAll(
                                captions,
                                lockedCaptionTrackIds,
                                projectJson,
                              )
                          : null,
                      child: const Text('重置全部样式'),
                    ),
                  ],
                ),
                if (fontRefs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    '已注册文档字体（fontRefs）',
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(EditingBayTokens.textSecondary),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _semanticButton(
                        key: const Key('inspector-caption-style-font-default'),
                        selected: activeFontRef == null,
                        style: activeFontRef == null
                            ? _selectedButtonStyle
                            : _buttonStyle,
                        onPressed: () =>
                            _selectFontRef(activeId!, null, currentStyle),
                        child: const Text('默认字体'),
                      ),
                      for (final ref in fontRefs)
                        if (ref['id'] is String)
                          _semanticButton(
                            key: Key(
                              'inspector-caption-style-font-${ref['id']}',
                            ),
                            selected: activeFontRef == ref['id'],
                            style: activeFontRef == ref['id']
                                ? _selectedButtonStyle
                                : _buttonStyle,
                            onPressed: () => _selectFontRef(
                              activeId!,
                              ref['id'] as String,
                              currentStyle,
                            ),
                            child: Text(
                              '${ref['family'] ?? ref['name'] ?? ref['id']}',
                            ),
                          ),
                    ],
                  ),
                ],
              ],
              if (last != null) ...[
                const SizedBox(height: 8),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    last.message,
                    key: const Key('inspector-caption-style-outcome'),
                    style: TextStyle(
                      color: Color(
                        last.ok
                            ? EditingBayTokens.statusOk
                            : EditingBayTokens.statusError,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  static String _truncate(String value) {
    final cleaned = value.replaceAll('\n', ' ').trim();
    if (cleaned.length <= 14) return cleaned;
    return '${cleaned.substring(0, 14)}…';
  }
}
