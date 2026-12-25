import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'workbench_editing_bay_theme.dart';

/// ASS font fallback preset used for bilingual sidecar preflight audits.
enum CaptionBilingualFontPreset {
  /// No fallback policy: cross-script / missing-glyph cues are flagged/blocked.
  strictNone,

  /// Multi-script fallback chain covering Latin, CJK, Arabic/Hebrew, and Emoji.
  crossScriptFallback,

  /// Requested display font unavailable with no fallback chain (triggers block).
  missingRequested,
}

/// CapCut-aligned bilingual subtitle side-by-side editor & SRT/VTT/ASS sidecar
/// roundtrip audit panel (Slice C7, 100% Web-safe, zero burn-in).
class CaptionBilingualExportPanel extends StatefulWidget {
  const CaptionBilingualExportPanel({
    super.key,
    required this.controller,
    this.initialStack = doc.BilingualStack.secondaryBelow,
    this.initialSecondaryLanguage = 'en',
    this.initialSecondaryDirection = doc.CaptionDirection.auto,
    this.initialFontPreset = CaptionBilingualFontPreset.crossScriptFallback,
  });

  final ProfessionalWorkbenchController controller;
  final doc.BilingualStack initialStack;
  final String initialSecondaryLanguage;
  final doc.CaptionDirection initialSecondaryDirection;
  final CaptionBilingualFontPreset initialFontPreset;

  @override
  State<CaptionBilingualExportPanel> createState() =>
      _CaptionBilingualExportPanelState();
}

class _CaptionBilingualExportPanelState
    extends State<CaptionBilingualExportPanel> {
  late doc.BilingualStack _stack;
  late String _secondaryLanguage;
  late doc.CaptionDirection _secondaryDirection;
  late CaptionBilingualFontPreset _fontPreset;

  final Map<String, TextEditingController> _secondaryControllers =
      <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    _stack = widget.initialStack;
    _secondaryLanguage = widget.initialSecondaryLanguage;
    _secondaryDirection = widget.initialSecondaryDirection;
    _fontPreset = widget.initialFontPreset;
    widget.controller.session.addListener(_onSessionChanged);
    _syncControllersWithDocument();
  }

  @override
  void didUpdateWidget(covariant CaptionBilingualExportPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.session.removeListener(_onSessionChanged);
      widget.controller.session.addListener(_onSessionChanged);
      _syncControllersWithDocument();
    }
  }

  @override
  void dispose() {
    widget.controller.session.removeListener(_onSessionChanged);
    for (final c in _secondaryControllers.values) {
      c.dispose();
    }
    _secondaryControllers.clear();
    super.dispose();
  }

  void _onSessionChanged() {
    if (!mounted) return;
    _syncControllersWithDocument();
    setState(() {});
  }

  List<doc.CaptionCue> _readSortedCues() {
    final raw =
        (widget.controller.nleDocument.toJson()['captions'] as List?) ??
        const <dynamic>[];
    final cues = <doc.CaptionCue>[
      for (final item in raw)
        doc.CaptionCue.fromProjectJson(item as Map<String, dynamic>),
    ];
    cues.sort((a, b) {
      final cmp = a.range.start.compareTo(b.range.start);
      return cmp != 0 ? cmp : a.id.compareTo(b.id);
    });
    return cues;
  }

  void _syncControllersWithDocument() {
    final cues = _readSortedCues();
    final activeIds = <String>{for (final c in cues) c.id};
    final staleIds = _secondaryControllers.keys
        .where((id) => !activeIds.contains(id))
        .toList();
    for (final id in staleIds) {
      _secondaryControllers.remove(id)?.dispose();
    }
    for (final cue in cues) {
      _secondaryControllers.putIfAbsent(
        cue.id,
        () => TextEditingController(text: _defaultSecondarySeed(cue)),
      );
    }
  }

  String _defaultSecondarySeed(doc.CaptionCue cue) {
    return 'EN: ${cue.id}';
  }

  int _toMs(doc.Q q) => ((q.n * BigInt.from(1000)) ~/ q.d).toInt();

  String _formatTimeMs(int ms) {
    final clamped = ms < 0 ? 0 : ms;
    final totalSec = clamped ~/ 1000;
    final remMs = clamped % 1000;
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '${mins.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}.'
        '${remMs.toString().padLeft(3, '0')}';
  }

  doc.AssFontLayoutPolicy? _buildFontPolicy() {
    switch (_fontPreset) {
      case CaptionBilingualFontPreset.strictNone:
        return null;
      case CaptionBilingualFontPreset.crossScriptFallback:
        return doc.AssFontLayoutPolicy(
          requestedFontFamily: 'Inter',
          availableFontFamilies: const <String>{
            'Noto Sans',
            'Noto Sans CJK SC',
            'Noto Sans Arabic',
            'Noto Color Emoji',
          },
          fallbackFontFamilies: const <String>[
            'Noto Sans',
            'Noto Sans CJK SC',
            'Noto Sans Arabic',
            'Noto Color Emoji',
          ],
          scriptCoverage: const <String, Set<String>>{
            'Noto Sans': <String>{
              'Latn',
              'Han',
              'Hira',
              'Kana',
              'Hang',
              'Arab',
              'Hebr',
              'Zsye',
            },
            'Noto Sans CJK SC': <String>{'Han', 'Hira', 'Kana', 'Hang'},
            'Noto Sans Arabic': <String>{'Arab', 'Hebr'},
            'Noto Color Emoji': <String>{'Zsye'},
          },
        );
      case CaptionBilingualFontPreset.missingRequested:
        return doc.AssFontLayoutPolicy(
          requestedFontFamily: 'MissingDisplayFont',
          availableFontFamilies: const <String>{'UnrelatedFont'},
          fallbackFontFamilies: const <String>[],
          scriptCoverage: const <String, Set<String>>{
            'UnrelatedFont': <String>{'Latn'},
          },
        );
    }
  }

  doc.BilingualLayoutRequest _buildLayoutRequest(List<doc.CaptionCue> cues) {
    var maxPrimaryLines = 1;
    var maxSecondaryLines = 1;
    for (final cue in cues) {
      final pLines = cue.text.split('\n').length;
      if (pLines > maxPrimaryLines) maxPrimaryLines = pLines;
      final secText = _secondaryControllers[cue.id]?.text ?? '';
      final sLines = secText.split('\n').length;
      if (sLines > maxSecondaryLines) maxSecondaryLines = sLines;
    }
    return doc.BilingualLayoutRequest(
      playResX: 1920,
      playResY: 1080,
      safeAreaInsets: const <double>[0.05, 0.05, 0.05, 0.05],
      primaryFontSize: 48,
      secondaryToPrimaryRatio: 0.8,
      primaryLineCount: maxPrimaryLines,
      secondaryLineCount: maxSecondaryLines,
      stack: _stack,
    );
  }

  _BilingualAuditBundle _computeAudit(List<doc.CaptionCue> cues) {
    if (cues.isEmpty) {
      return const _BilingualAuditBundle.empty();
    }
    final primaryLang = cues.first.language.trim().isEmpty
        ? 'zh'
        : cues.first.language.trim();
    try {
      final biCues = <doc.BilingualSubtitleCue>[];
      for (final cue in cues) {
        final secText = _secondaryControllers[cue.id]?.text ?? '';
        biCues.add(
          doc.BilingualSubtitleCue(
            id: cue.id,
            startMs: _toMs(cue.range.start),
            endMs: _toMs(cue.range.end),
            primaryText: cue.text,
            secondaryText: secText,
            primaryLanguage: cue.language.trim().isEmpty
                ? primaryLang
                : cue.language.trim(),
            secondaryLanguage: _secondaryLanguage,
            primaryDirection: doc.CaptionDirection.auto,
            secondaryDirection: _secondaryDirection,
          ),
        );
      }
      final track = doc.BilingualSubtitleTrack(
        primaryLanguage: primaryLang,
        secondaryLanguage: _secondaryLanguage,
        cues: biCues,
        primaryDirection: doc.CaptionDirection.auto,
        secondaryDirection: _secondaryDirection,
      );
      final layoutReq = _buildLayoutRequest(cues);
      final layoutResult = const doc.BilingualSafeAreaLayout().layout(layoutReq);
      final fontPolicy = _buildFontPolicy();
      final reports = <doc.CaptionFormat, doc.BilingualCaptionSidecarAuditReport>{
        for (final fmt in const <doc.CaptionFormat>[
          doc.CaptionFormat.srt,
          doc.CaptionFormat.vtt,
          doc.CaptionFormat.ass,
        ])
          fmt: doc.auditBilingualCaptionSidecar(
            track,
            fmt,
            stack: _stack,
            fontPolicy: fontPolicy,
            layoutRequest: layoutReq,
          ),
      };
      return _BilingualAuditBundle(
        primaryLanguage: primaryLang,
        track: track,
        layoutResult: layoutResult,
        reports: reports,
      );
    } catch (e) {
      return _BilingualAuditBundle.error(
        code: 'BILINGUAL_AUDIT_FAILED',
        message: e.toString(),
        primaryLanguage: primaryLang,
      );
    }
  }

  Widget _buildToggleChip({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onPressed,
  }) {
    final bg = selected
        ? const Color(EditingBayTokens.accent)
        : const Color(EditingBayTokens.surfaceRaised);
    final fg = selected
        ? const Color(EditingBayTokens.onAccent)
        : const Color(EditingBayTokens.textPrimary);
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          side: BorderSide(
            color: selected
                ? const Color(EditingBayTokens.accent)
                : const Color(EditingBayTokens.hairline),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        child: Text(label),
      ),
    );
  }

  String _formatAuditLine(
    String tag,
    doc.BilingualCaptionSidecarAuditReport report,
  ) {
    final status = report.ready ? '就绪' : '拦截(${report.blockingIssues.length})';
    final scripts = report.combinedScripts.isEmpty
        ? '无'
        : report.combinedScripts.join('/');
    final fontPart = report.format == doc.CaptionFormat.ass
        ? ' · 字体:${report.resolvedAssFontFamily ?? "未解析"}'
              '${report.fallbackFontUsed ? "(回退)" : ""}'
        : '';
    final missingPart = report.missingScripts.isEmpty
        ? ''
        : ' · 缺字形:${report.missingScripts.join("/")}';
    final warnCount =
        report.exportWarnings.length + report.importWarnings.length;
    return '$tag [$status] · 条数 ${report.roundtrippedCueCount}/${report.cueCount}'
        ' · 脚本 $scripts$fontPart$missingPart · 警告 $warnCount';
  }

  @override
  Widget build(BuildContext context) {
    final cues = _readSortedCues();
    final bundle = _computeAudit(cues);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(EditingBayTokens.surface),
        border: Border.all(color: const Color(EditingBayTokens.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '双语字幕对照与旁路导出审计（SRT / VTT / ASS）',
            style: TextStyle(
              color: Color(EditingBayTokens.textPrimary),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '主副排列: ${_stack.name} · 副语言: $_secondaryLanguage · '
            '副方向: ${_secondaryDirection.name} · 字幕条数: ${cues.length}',
            key: const Key('c7-summary'),
            style: const TextStyle(
              color: Color(EditingBayTokens.textSecondary),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _buildToggleChip(
                key: const Key('c7-stack-secondaryBelow'),
                label: '主上副下',
                selected: _stack == doc.BilingualStack.secondaryBelow,
                onPressed: () => setState(
                  () => _stack = doc.BilingualStack.secondaryBelow,
                ),
              ),
              _buildToggleChip(
                key: const Key('c7-stack-primaryBelow'),
                label: '副上主下',
                selected: _stack == doc.BilingualStack.primaryBelow,
                onPressed: () =>
                    setState(() => _stack = doc.BilingualStack.primaryBelow),
              ),
              _buildToggleChip(
                key: const Key('c7-lang-en'),
                label: '副语 EN',
                selected: _secondaryLanguage == 'en',
                onPressed: () => setState(() => _secondaryLanguage = 'en'),
              ),
              _buildToggleChip(
                key: const Key('c7-lang-zh'),
                label: '副语 ZH',
                selected: _secondaryLanguage == 'zh',
                onPressed: () => setState(() => _secondaryLanguage = 'zh'),
              ),
              _buildToggleChip(
                key: const Key('c7-lang-ar'),
                label: '副语 AR',
                selected: _secondaryLanguage == 'ar',
                onPressed: () => setState(() => _secondaryLanguage = 'ar'),
              ),
              _buildToggleChip(
                key: const Key('c7-dir-auto'),
                label: '方向 Auto',
                selected: _secondaryDirection == doc.CaptionDirection.auto,
                onPressed: () => setState(
                  () => _secondaryDirection = doc.CaptionDirection.auto,
                ),
              ),
              _buildToggleChip(
                key: const Key('c7-dir-ltr'),
                label: '方向 LTR',
                selected: _secondaryDirection == doc.CaptionDirection.ltr,
                onPressed: () => setState(
                  () => _secondaryDirection = doc.CaptionDirection.ltr,
                ),
              ),
              _buildToggleChip(
                key: const Key('c7-dir-rtl'),
                label: '方向 RTL',
                selected: _secondaryDirection == doc.CaptionDirection.rtl,
                onPressed: () => setState(
                  () => _secondaryDirection = doc.CaptionDirection.rtl,
                ),
              ),
              _buildToggleChip(
                key: const Key('c7-font-strictNone'),
                label: 'ASS 无回退',
                selected: _fontPreset == CaptionBilingualFontPreset.strictNone,
                onPressed: () => setState(
                  () => _fontPreset = CaptionBilingualFontPreset.strictNone,
                ),
              ),
              _buildToggleChip(
                key: const Key('c7-font-crossScriptFallback'),
                label: 'ASS 跨脚本回退',
                selected:
                    _fontPreset ==
                    CaptionBilingualFontPreset.crossScriptFallback,
                onPressed: () => setState(
                  () => _fontPreset =
                      CaptionBilingualFontPreset.crossScriptFallback,
                ),
              ),
              _buildToggleChip(
                key: const Key('c7-font-missingRequested'),
                label: 'ASS 缺主字体',
                selected:
                    _fontPreset == CaptionBilingualFontPreset.missingRequested,
                onPressed: () => setState(
                  () =>
                      _fontPreset = CaptionBilingualFontPreset.missingRequested,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (cues.isEmpty)
            Container(
              key: const Key('c7-empty-state'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(EditingBayTokens.surfaceRaised),
                border: Border.all(
                  color: const Color(EditingBayTokens.hairline),
                ),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
              ),
              child: const Text(
                '当前时间线暂无字幕，添加字幕后可进行双语对照编辑与 SRT/VTT/ASS 旁路审计。',
                style: TextStyle(
                  color: Color(EditingBayTokens.textSecondary),
                  fontSize: 12,
                ),
              ),
            )
          else ...[
            if (bundle.errorCode != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surfaceRaised),
                  border: Border.all(
                    color: const Color(EditingBayTokens.statusError),
                  ),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Text(
                  '${bundle.errorCode}: ${bundle.errorMessage ?? ""}',
                  key: const Key('c7-error-banner'),
                  style: const TextStyle(
                    color: Color(EditingBayTokens.statusError),
                    fontSize: 12,
                  ),
                ),
              ),
            if (bundle.layoutResult != null) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surfaceRaised),
                  border: Border.all(
                    color: const Color(EditingBayTokens.hairline),
                  ),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Text(
                  '安全区排版 (1920x1080): '
                  '主字号 ${bundle.layoutResult!.primaryFontSize.toStringAsFixed(1)}px · '
                  '副字号 ${bundle.layoutResult!.secondaryFontSize.toStringAsFixed(1)}px · '
                  '缩放 ${bundle.layoutResult!.scale.toStringAsFixed(2)}x · '
                  '压缩=${bundle.layoutResult!.compressed} · '
                  '钳位=${bundle.layoutResult!.clamped} · '
                  '重叠=${bundle.layoutResult!.overlaps}',
                  key: const Key('c7-layout-summary'),
                  style: const TextStyle(
                    color: Color(EditingBayTokens.textPrimary),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
            if (bundle.reports != null) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surfaceRaised),
                  border: Border.all(
                    color: const Color(EditingBayTokens.hairline),
                  ),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatAuditLine(
                        'SRT',
                        bundle.reports![doc.CaptionFormat.srt]!,
                      ),
                      key: const Key('c7-audit-srt'),
                      style: TextStyle(
                        color: bundle.reports![doc.CaptionFormat.srt]!.ready
                            ? const Color(EditingBayTokens.statusOk)
                            : const Color(EditingBayTokens.statusWarn),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatAuditLine(
                        'VTT',
                        bundle.reports![doc.CaptionFormat.vtt]!,
                      ),
                      key: const Key('c7-audit-vtt'),
                      style: TextStyle(
                        color: bundle.reports![doc.CaptionFormat.vtt]!.ready
                            ? const Color(EditingBayTokens.statusOk)
                            : const Color(EditingBayTokens.statusWarn),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatAuditLine(
                        'ASS',
                        bundle.reports![doc.CaptionFormat.ass]!,
                      ),
                      key: const Key('c7-audit-ass'),
                      style: TextStyle(
                        color: bundle.reports![doc.CaptionFormat.ass]!.ready
                            ? const Color(EditingBayTokens.statusOk)
                            : const Color(EditingBayTokens.statusWarn),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            for (final cue in cues) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(EditingBayTokens.surfaceRaised),
                  border: Border.all(
                    color: const Color(EditingBayTokens.hairline),
                  ),
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${cue.id} · ${_formatTimeMs(_toMs(cue.range.start))} -> '
                      '${_formatTimeMs(_toMs(cue.range.end))}'
                      '${cue.manualFields.isNotEmpty ? " · 手改锁定(${cue.manualFields.join(",")})" : ""}',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textSecondary),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '主字幕: ${cue.text.replaceAll("\n", " / ")}',
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      key: Key('c7-secondary-input-${cue.id}'),
                      controller: _secondaryControllers[cue.id],
                      onChanged: (_) => setState(() {}),
                      style: const TextStyle(
                        color: Color(EditingBayTokens.textPrimary),
                        fontSize: 12,
                      ),
                      decoration: const InputDecoration(
                        isDense: true,
                        labelText: '副字幕（双语对照草稿，仅旁路审计）',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 8),
          const Text(
            '诚实锁: previewExportConsistent: false · styleEffectId: null（零烧录，仅旁路导出审计）'
            ' · arbitraryAssLosslessRoundtrip: false · 仅云端 Linux Widget 口径',
            key: Key('c7-honesty-locks'),
            style: TextStyle(
              color: Color(EditingBayTokens.textSecondary),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

final class _BilingualAuditBundle {
  const _BilingualAuditBundle({
    required this.primaryLanguage,
    this.track,
    this.layoutResult,
    this.reports,
  }) : errorCode = null,
       errorMessage = null;

  const _BilingualAuditBundle.empty()
    : primaryLanguage = 'zh',
      track = null,
      layoutResult = null,
      reports = null,
      errorCode = null,
      errorMessage = null;

  const _BilingualAuditBundle.error({
    required String code,
    required String message,
    required this.primaryLanguage,
  }) : track = null,
       layoutResult = null,
       reports = null,
       errorCode = code,
       errorMessage = message;

  final String primaryLanguage;
  final doc.BilingualSubtitleTrack? track;
  final doc.BilingualLayoutResult? layoutResult;
  final Map<doc.CaptionFormat, doc.BilingualCaptionSidecarAuditReport>? reports;
  final String? errorCode;
  final String? errorMessage;
}
