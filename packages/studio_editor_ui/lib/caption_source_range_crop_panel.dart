/// Group B (2026-12-29): Explicit source-anchored caption interval crop panel
/// for the professional smart-captions surface (`ProfessionalInspector(tab: '动态字幕')`).
///
/// Pure Flutter / Web-safe: zero `dart:io`, never imports `studio_editor_ui.dart`
/// or `studio_sdk.dart` barrels. Only imports the Web-safe read-only preview
/// `package:studio_sdk/explicit_source_caption_crop_preview.dart`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_sdk/explicit_source_caption_crop_preview.dart';

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

const double _kMinTouch = EditingBayTokens.minTouch;
const String _kNonSourceHint =
    '仅源锚定（source）字幕支持显式源区间裁切；非显式时间线编辑仍整组拒绝 ANCHOR_OUT_OF_RANGE';
const String _kParseErrorText = '请输入合法的非负起始毫秒与时长毫秒。';
const String _kNonPositiveDurationRefusal =
    '拟去掉的源区间时长必须大于 0（INVALID_TIME_RANGE）。';

final class _CaptionEntry {
  const _CaptionEntry({
    required this.id,
    required this.text,
    required this.timelineRange,
    required this.anchorKind,
    required this.sourceRange,
  });

  final String id;
  final String text;
  final doc.TimeRange timelineRange;
  final String anchorKind;
  final doc.TimeRange? sourceRange;
}

String _formatCropRange(doc.TimeRange r) =>
    '${r.start} → ${r.end} (duration ${r.duration})';

doc.TimeRange _readRange(Map raw) =>
    doc.TimeRange(doc.Q.fromJson(raw['start']), doc.Q.fromJson(raw['duration']));

int _qToFloorMs(doc.Q q) => ((q.n * BigInt.from(1000)) ~/ q.d).toInt();

int _qToHalfDurationMs(doc.Q q) =>
    ((q.n * BigInt.from(1000)) ~/ (q.d * BigInt.two))
        .toInt()
        .clamp(1, 1000000000);

/// Explicit source-anchored caption interval crop panel mounted on the
/// professional smart-captions surface.
class CaptionSourceRangeCropPanel extends StatefulWidget {
  const CaptionSourceRangeCropPanel({super.key, required this.controller});

  final ProfessionalWorkbenchController controller;

  @override
  State<CaptionSourceRangeCropPanel> createState() =>
      _CaptionSourceRangeCropPanelState();
}

class _CaptionSourceRangeCropPanelState
    extends State<CaptionSourceRangeCropPanel> {
  String? _selectedCaptionId;
  String? _lastStatusMessage;
  bool _lastStatusError = false;

  @override
  void initState() {
    super.initState();
    widget.controller.session.addListener(_onSessionChanged);
  }

  @override
  void didUpdateWidget(covariant CaptionSourceRangeCropPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller.session != widget.controller.session) {
      oldWidget.controller.session.removeListener(_onSessionChanged);
      widget.controller.session.addListener(_onSessionChanged);
      _pruneStaleSelection();
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    _pruneStaleSelection();
    setState(() {});
  }

  List<_CaptionEntry> _readCaptions() {
    final rawCaptions =
        (widget.controller.nleDocument.toJson()['captions'] as List? ?? const [])
            .whereType<Map>();
    final entries = <_CaptionEntry>[];
    for (final c in rawCaptions) {
      final id = c['id'];
      final tlRaw = c['timelineRange'];
      final anchor = c['anchor'];
      if (id is! String || tlRaw is! Map || anchor is! Map) continue;
      final kind = '${anchor['kind'] ?? 'unknown'}';
      final srcRaw = kind == 'source' && anchor['range'] is Map
          ? anchor['range'] as Map
          : null;
      entries.add(
        _CaptionEntry(
          id: id,
          text: '${c['text'] ?? ''}',
          timelineRange: _readRange(tlRaw),
          anchorKind: kind,
          sourceRange: srcRaw == null ? null : _readRange(srcRaw),
        ),
      );
    }
    entries.sort((a, b) {
      final cmp = a.timelineRange.start.compareTo(b.timelineRange.start);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });
    return entries;
  }

  void _pruneStaleSelection() {
    if (_selectedCaptionId == null) return;
    final entries = _readCaptions();
    if (!entries.any((e) => e.id == _selectedCaptionId)) {
      _selectedCaptionId = null;
    }
  }

  Future<void> _openCropDialog(BuildContext hostContext, _CaptionEntry entry) async {
    final anchorRange = entry.sourceRange;
    final defaultStartMs = anchorRange == null ? 0 : _qToFloorMs(anchorRange.start);
    final defaultDurMs =
        anchorRange == null ? 500 : _qToHalfDurationMs(anchorRange.duration);
    var startText = '$defaultStartMs';
    var durText = '$defaultDurMs';

    final confirmed = await showDialog<(doc.Q, doc.Q)>(
      context: hostContext,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final startMs = int.tryParse(startText.trim());
          final durMs = int.tryParse(durText.trim());
          ExplicitSourceCaptionCropPreview? preview;
          String? parseError;
          String? nonPositiveDurRefusal;

          if (startMs == null || startMs < 0 || durMs == null) {
            parseError = _kParseErrorText;
          } else if (durMs <= 0) {
            // Do not call buildExplicitSourceCaptionCropPreview when duration <= 0:
            // TimeRange throws INVALID_RANGE before the crop contract's
            // INVALID_TIME_RANGE check. Surface an honest refusal and disable confirm.
            nonPositiveDurRefusal = _kNonPositiveDurationRefusal;
          } else {
            preview = widget.controller.previewExplicitSourceCaptionCrop(
              captionId: entry.id,
              removeStart: doc.Q.of(startMs, 1000),
              removeDuration: doc.Q.of(durMs, 1000),
            );
          }

          final canConfirm = preview != null && preview.canApply;

          return AlertDialog(
            key: const Key('pro-caption-source-crop-dialog'),
            title: const Text('源区间裁切确认'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    key: const Key('pro-caption-crop-remove-start-ms'),
                    initialValue: startText,
                    decoration: const InputDecoration(
                      labelText: '拟去掉源区间起点（相对宿主源起点，ms）',
                    ),
                    onChanged: (v) => setDialogState(() => startText = v),
                  ),
                  TextFormField(
                    key: const Key('pro-caption-crop-remove-duration-ms'),
                    initialValue: durText,
                    decoration: const InputDecoration(
                      labelText: '拟去掉源区间时长（ms）',
                    ),
                    onChanged: (v) => setDialogState(() => durText = v),
                  ),
                  const SizedBox(height: 12),
                  if (parseError != null)
                    Text(
                      parseError,
                      key: const Key('pro-caption-crop-preview-error'),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusError),
                      ),
                    ),
                  if (nonPositiveDurRefusal != null)
                    Text(
                      nonPositiveDurRefusal,
                      key: const Key('pro-caption-crop-preview-refusal'),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.statusError),
                      ),
                    ),
                  if (preview != null) ...[
                    Text('字幕编号：${preview.captionId}'),
                    Text('原文：${preview.text}'),
                    if (preview.beforeSourceRange != null)
                      Text(
                        '裁切前源区间：${_formatCropRange(preview.beforeSourceRange!)}',
                      ),
                    if (preview.beforeTimelineRange != null)
                      Text(
                        '裁切前时间线区间：${_formatCropRange(preview.beforeTimelineRange!)}',
                      ),
                    Text(
                      '拟去掉源区间：${_formatCropRange(preview.removeSourceRange)}',
                    ),
                    const SizedBox(height: 8),
                    if (!preview.canApply)
                      Text(
                        preview.refusalMessage ?? '无法执行源区间裁切。',
                        key: const Key('pro-caption-crop-preview-refusal'),
                        style: const TextStyle(
                          color: Color(EditingBayTokens.statusError),
                        ),
                      )
                    else if (preview.shape ==
                        doc.ExplicitSourceCaptionCropShape.croppedEmpty)
                      const Text(
                        '裁切后：整条字幕裁空删除（撤销可恢复）',
                        key: Key('pro-caption-crop-preview-after'),
                      )
                    else ...[
                      if (preview.splitWarning != null)
                        Text(
                          preview.splitWarning!,
                          key: const Key('pro-caption-crop-preview-split-warning'),
                          style: const TextStyle(
                            color: Color(EditingBayTokens.statusWarn),
                          ),
                        ),
                      Column(
                        key: const Key('pro-caption-crop-preview-after'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final piece in preview.afterPieces)
                            Text(
                              '保留段 ${piece.captionId}：源区间 ${_formatCropRange(piece.sourceRange)} · 时间线 ${_formatCropRange(piece.timelineRange)}',
                            ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
            actions: [
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: _kMinTouch,
                  minHeight: _kMinTouch,
                ),
                child: TextButton(
                  key: const Key('pro-caption-crop-cancel'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(_kMinTouch, _kMinTouch),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('取消'),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: _kMinTouch,
                  minHeight: _kMinTouch,
                ),
                child: FilledButton(
                  key: const Key('pro-caption-crop-confirm'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(_kMinTouch, _kMinTouch),
                  ),
                  onPressed: canConfirm
                      ? () => Navigator.of(dialogContext).pop((
                          doc.Q.of(startMs!, 1000),
                          doc.Q.of(durMs!, 1000),
                        ))
                      : null,
                  child: const Text('确认裁切'),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == null || !mounted) return;
    final outcome = widget.controller.explicitSourceCaptionCrop(
      captionId: entry.id,
      removeStart: confirmed.$1,
      removeDuration: confirmed.$2,
      confirmed: true,
    );
    if (!mounted) return;
    setState(() {
      _lastStatusMessage = outcome.message;
      _lastStatusError = !outcome.ok;
      _pruneStaleSelection();
    });
  }

  @override
  Widget build(BuildContext context) {
    final entries = _readCaptions();
    _CaptionEntry? selected;
    if (_selectedCaptionId != null) {
      for (final e in entries) {
        if (e.id == _selectedCaptionId) {
          selected = e;
          break;
        }
      }
    }
    final canOpenCrop = selected != null && selected.anchorKind == 'source';

    return Container(
      key: const Key('pro-caption-source-crop-panel'),
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '显式源字幕区间裁切',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(EditingBayTokens.textPrimary),
            ),
          ),
          const SizedBox(height: 6),
          if (entries.isEmpty)
            const Text(
              '当前工程暂无时间线字幕。',
              style: TextStyle(color: Color(EditingBayTokens.textSecondary)),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final entry in entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: _kMinTouch,
                        minHeight: _kMinTouch,
                      ),
                      child: OutlinedButton(
                        key: Key('pro-caption-source-crop-item-${entry.id}'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(_kMinTouch, _kMinTouch),
                          alignment: Alignment.centerLeft,
                          backgroundColor: selected?.id == entry.id
                              ? const Color(EditingBayTokens.surfaceRaised)
                              : null,
                          side: BorderSide(
                            color: selected?.id == entry.id
                                ? const Color(EditingBayTokens.accent)
                                : const Color(EditingBayTokens.hairline),
                          ),
                        ),
                        onPressed: () => setState(() {
                          _selectedCaptionId = entry.id;
                        }),
                        child: Text(
                          '[${entry.anchorKind}] ${entry.id} · ${entry.text} (${entry.timelineRange.start} → ${entry.timelineRange.end})',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(EditingBayTokens.textPrimary),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: _kMinTouch,
              minHeight: _kMinTouch,
            ),
            child: FilledButton(
              key: const Key('pro-caption-source-crop-open'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(_kMinTouch, _kMinTouch),
              ),
              onPressed: canOpenCrop
                  ? () => _openCropDialog(context, selected!)
                  : null,
              child: const Text('打开源区间裁切'),
            ),
          ),
          if (!canOpenCrop) ...[
            const SizedBox(height: 6),
            const Text(
              _kNonSourceHint,
              key: Key('pro-caption-source-crop-hint'),
              style: TextStyle(color: Color(EditingBayTokens.textSecondary)),
            ),
          ],
          if (_lastStatusMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              _lastStatusMessage!,
              key: const Key('pro-caption-source-crop-status'),
              style: TextStyle(
                color: Color(
                  _lastStatusError
                      ? EditingBayTokens.statusError
                      : EditingBayTokens.statusOk,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
