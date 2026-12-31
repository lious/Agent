/// CapCut-aligned panel edit session bar (Desktop in-page banner & Mobile bottom bar).
/// Pure Flutter/Dart Web-safe: uses only package:material_ui and EditingBayTokens,
/// zero dialogs, >= 48x48dp touch targets with explicit Semantics labels.
library;

import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';

class PanelEditSessionBar extends StatelessWidget {
  const PanelEditSessionBar({
    super.key,
    required this.label,
    required this.opCount,
    required this.hasChanges,
    required this.compact,
    required this.onCancel,
    required this.onApply,
    this.pendingTabLabel,
    this.localUndoDepth = 0,
    this.localRedoDepth = 0,
    this.onLocalUndo,
    this.onLocalRedo,
  });

  final String label;
  final int opCount;
  final bool hasChanges;
  final bool compact;
  final String? pendingTabLabel;
  final VoidCallback onCancel;
  final VoidCallback onApply;

  /// Optional panel-local undo/redo depth and callbacks. When both callbacks
  /// are null the bar renders exactly as before (backward compatible).
  final int localUndoDepth;
  final int localRedoDepth;
  final VoidCallback? onLocalUndo;
  final VoidCallback? onLocalRedo;

  static const Key localUndoButtonKey = Key('panel-session-local-undo-btn');
  static const Key localRedoButtonKey = Key('panel-session-local-redo-btn');

  bool get _showsLocalHistory => onLocalUndo != null || onLocalRedo != null;

  /// U11 three-state status badge (pending tab / unapplied changes / live preview).
  static const Key statusBadgeKey = Key('panel-session-u11-status-badge');

  /// Honest verification scope locks (cloud Linux static + serial widget tests only).
  static const List<String> permanentHonestyLocks = <String>[
    'sixPlatformVerified=false',
    'physicalPresentationVerified=false',
    'previewExportConsistent=false',
    'verifiedOnCloudLinuxOnly=true',
  ];

  /// Pure deterministic summary of the current panel session (zero clock, zero I/O).
  String buildDeterministicSummaryText() {
    const zh = _A50PanelSessionI18n._(1);
    final pending = pendingTabLabel != null && pendingTabLabel!.isNotEmpty;
    final lines = <String>[
      'panelEditSession.label=$label',
      'displayLabel=${_displayLabel(zh)}',
      'opCount=$opCount',
      'hasChanges=$hasChanges',
      'pendingTab=${pending ? pendingTabLabel : ''}',
      'status=${_statusText(zh)}',
      'compact=$compact',
      'honestyLocks: ${permanentHonestyLocks.join('; ')}',
    ];
    return lines.join('\n');
  }

  bool get _hasPendingTab =>
      pendingTabLabel != null && pendingTabLabel!.isNotEmpty;

  Color _statusColor(EditingBayPalette palette) => (_hasPendingTab || hasChanges)
      ? Color(palette.statusWarn)
      : Color(palette.statusInfo);

  String _displayLabel(_A50PanelSessionI18n i18n) =>
      i18n.panelDisplayLabel(label);

  String _statusText(_A50PanelSessionI18n i18n) {
    if (pendingTabLabel != null && pendingTabLabel!.isNotEmpty) {
      return i18n.panelStatusPendingTab(pendingTabLabel!);
    }
    final display = _displayLabel(i18n);
    if (hasChanges) {
      return i18n.panelStatusUnapplied(display, opCount);
    }
    return i18n.panelStatusLivePreview(display);
  }

  Widget _actionButton({
    required Key buttonKey,
    required String text,
    required String semanticLabel,
    required Color foreground,
    required Color background,
    required Color borderColor,
    required VoidCallback onPressed,
  }) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: true,
        label: semanticLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(color: borderColor),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: buttonKey,
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Center(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _localHistoryButton({
    required EditingBayPalette palette,
    required Key buttonKey,
    required String text,
    required String semanticLabel,
    required bool enabled,
    required VoidCallback? onPressed,
  }) {
    final foreground = enabled
        ? Color(palette.textPrimary)
        : Color(palette.disabled);
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: semanticLabel,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EditingBayTokens.minTouch,
            minHeight: EditingBayTokens.minTouch,
          ),
          child: Material(
            color: Color(palette.surface),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(
                color: Color(palette.hairline),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: buttonKey,
              onTap: enabled ? onPressed : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Center(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: foreground,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _localHistoryButtons(
    EditingBayPalette palette,
    _A50PanelSessionI18n i18n,
  ) {
    if (!_showsLocalHistory) return const <Widget>[];
    final display = _displayLabel(i18n);
    return <Widget>[
      _localHistoryButton(
        palette: palette,
        buttonKey: localUndoButtonKey,
        text: i18n.panelUndoButton(),
        semanticLabel: i18n.panelUndoSemantics(display, localUndoDepth),
        enabled: onLocalUndo != null && localUndoDepth > 0,
        onPressed: onLocalUndo,
      ),
      _localHistoryButton(
        palette: palette,
        buttonKey: localRedoButtonKey,
        text: i18n.panelRedoButton(),
        semanticLabel: i18n.panelRedoSemantics(display, localRedoDepth),
        enabled: onLocalRedo != null && localRedoDepth > 0,
        onPressed: onLocalRedo,
      ),
    ];
  }

  Widget _statusBadge({
    required _A50PanelSessionI18n i18n,
    required TextAlign textAlign,
    required int maxLines,
    required Color color,
    required FontWeight fontWeight,
  }) {
    return Semantics(
      key: statusBadgeKey,
      liveRegion: true,
      child: Text(
        _statusText(i18n),
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: fontWeight, color: color),
      ),
    );
  }

  Widget _technicalLtrGuard(EditingBayPalette palette) {
    return Directionality(
      key: const Key('a50_panel_session_technical_ltr'),
      textDirection: TextDirection.ltr,
      child: Text(
        'apply / cancel / undo',
        style: TextStyle(
          fontSize: 10,
          color: Color(palette.textSecondary),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final i18n = _A50PanelSessionI18n.of(context);
    final display = _displayLabel(i18n);
    final cancelBtn = _actionButton(
      buttonKey: const Key('panel-session-cancel-btn'),
      text: i18n.panelCancelButton(),
      semanticLabel: i18n.panelCancelSemantics(display),
      foreground: Color(palette.textPrimary),
      background: Color(palette.surface),
      borderColor: Color(palette.hairline),
      onPressed: onCancel,
    );
    final applyBtn = _actionButton(
      buttonKey: const Key('panel-session-apply-btn'),
      text: i18n.panelApplyButton(),
      semanticLabel: i18n.panelApplySemantics(display),
      foreground: Color(palette.onAccent),
      background: Color(palette.accent),
      borderColor: Color(palette.accent),
      onPressed: onApply,
    );

    if (compact) {
      return Material(
        key: const Key('panel-session-mobile-bar'),
        color: Color(palette.surfaceRaised),
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Color(palette.hairline)),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: _showsLocalHistory
              ? Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    cancelBtn,
                    ..._localHistoryButtons(palette, i18n),
                    _statusBadge(
                      i18n: i18n,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      color: Color(palette.textSecondary),
                      fontWeight: FontWeight.w400,
                    ),
                    _technicalLtrGuard(palette),
                    applyBtn,
                  ],
                )
              : Row(
                  children: [
                    cancelBtn,
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _statusBadge(
                            i18n: i18n,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            color: Color(palette.textSecondary),
                            fontWeight: FontWeight.w400,
                          ),
                          _technicalLtrGuard(palette),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    applyBtn,
                  ],
                ),
        ),
      );
    }

    final statusColor = _statusColor(palette);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: const Key('panel-session-desktop-banner'),
        color: Color(palette.surfaceRaised),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          side: BorderSide(color: statusColor.withValues(alpha: 0.65)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _statusBadge(
                      i18n: i18n,
                      textAlign: TextAlign.start,
                      maxLines: 2,
                      color: Color(palette.textPrimary),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _technicalLtrGuard(palette),
                ],
              ),
              const SizedBox(height: 8),
              if (_showsLocalHistory)
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ..._localHistoryButtons(palette, i18n),
                    cancelBtn,
                    applyBtn,
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [cancelBtn, const SizedBox(width: 8), applyBtn],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Import-locked inline 5-locale catalog for [PanelEditSessionBar] (preserves
/// frozen U11 T5 two-import guard while structurally reading
/// `WorkbenchLocaleScope` minify-safe, Web-safe).
@immutable
final class _A50PanelSessionI18n {
  const _A50PanelSessionI18n._(this._idx);

  final int _idx;

  static _A50PanelSessionI18n of(BuildContext context) {
    int? resolved;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      if (element is InheritedElement && widget is InheritedNotifier) {
        final dynamic notifier = widget.notifier;
        if (notifier != null) {
          try {
            final dynamic locale = notifier.locale;
            final dynamic dir = notifier.chromeDirection;
            final dynamic rtlPreview = notifier.forceRtlPreview;
            final dynamic selectFn = notifier.selectLocale;
            final dynamic translateFn = notifier.t;
            if (locale is Enum &&
                locale.index >= 0 &&
                locale.index <= 4 &&
                dir is TextDirection &&
                rtlPreview is bool &&
                selectFn is Function &&
                translateFn is Function) {
              context.dependOnInheritedElement(element);
              resolved = locale.index;
              return false;
            }
          } catch (_) {
            // Not a WorkbenchLocaleStore InheritedNotifier; keep walking ancestors.
          }
        }
      }
      return true;
    });
    return _A50PanelSessionI18n._(resolved ?? 1);
  }

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) => switch (_idx) {
    0 => en,
    2 => ja,
    3 => es,
    4 => ar,
    _ => zh,
  };

  String _localizeKnownPanelName(String label) {
    if (_idx == 1) return label;
    return switch (label) {
      '滤镜' => _pick(zh: label, en: 'Filter', ja: 'フィルター', es: 'Filtro', ar: 'الفلتر'),
      '调色' => _pick(zh: label, en: 'Color', ja: 'カラー', es: 'Color', ar: 'الألوان'),
      '音频' => _pick(zh: label, en: 'Audio', ja: 'オーディオ', es: 'Audio', ar: 'الصوت'),
      '变速' => _pick(zh: label, en: 'Speed', ja: '速度', es: 'Velocidad', ar: 'السرعة'),
      '转场' => _pick(zh: label, en: 'Transition', ja: 'トランジション', es: 'Transición', ar: 'الانتقال'),
      '蒙版' => _pick(zh: label, en: 'Mask', ja: 'マスク', es: 'Máscara', ar: 'القناع'),
      '字幕' => _pick(zh: label, en: 'Captions', ja: '字幕', es: 'Subtítulos', ar: 'الترجمة'),
      '动画' => _pick(zh: label, en: 'Animation', ja: 'アニメーション', es: 'Animación', ar: 'الحركة'),
      '特效' => _pick(zh: label, en: 'Effects', ja: 'エフェクト', es: 'Efectos', ar: 'المؤثرات'),
      '关键帧' => _pick(zh: label, en: 'Keyframes', ja: 'キーフレーム', es: 'Fotogramas clave', ar: 'الإطارات المفتاحية'),
      '基础' => _pick(zh: label, en: 'Basic', ja: '基本', es: 'Básico', ar: 'أساسي'),
      '抠像' => _pick(zh: label, en: 'Cutout', ja: '切り抜き', es: 'Recorte', ar: 'العزل'),
      '贴纸' => _pick(zh: label, en: 'Stickers', ja: 'ステッカー', es: 'Stickers', ar: 'الملصقات'),
      _ => label,
    };
  }

  String panelDisplayLabel(String label) {
    if (label.isEmpty) {
      return _pick(
        zh: '面板编辑',
        en: 'Panel Edit',
        ja: 'パネル編集',
        es: 'Edición de panel',
        ar: 'تحرير اللوحة',
      );
    }
    final name = _localizeKnownPanelName(label);
    return _pick(
      zh: '$label面板',
      en: '$name Panel',
      ja: '$nameパネル',
      es: 'Panel de $name',
      ar: 'لوحة $name',
    );
  }

  String panelStatusPendingTab(String pendingTabLabel) => _pick(
    zh: '切换至「$pendingTabLabel」前请先应用或取消当前修改',
    en: 'Apply or cancel current changes before switching to "$pendingTabLabel"',
    ja: '「$pendingTabLabel」に切り替える前に現在の変更を適用またはキャンセルしてください',
    es: 'Aplica o cancela los cambios actuales antes de cambiar a "$pendingTabLabel"',
    ar: 'قم بتطبيق أو إلغاء التغييرات الحالية قبل التبديل إلى "$pendingTabLabel"',
  );

  String panelStatusUnapplied(String displayLabel, int opCount) => _pick(
    zh: '$displayLabel · 未应用修改（$opCount 项预览）',
    en: '$displayLabel · Unapplied changes ($opCount previewed)',
    ja: '$displayLabel · 未適用の変更（$opCount 件プレビュー）',
    es: '$displayLabel · Cambios sin aplicar ($opCount en vista previa)',
    ar: '$displayLabel · تغييرات غير مطبقة ($opCount للمعاينة)',
  );

  String panelStatusLivePreview(String displayLabel) => _pick(
    zh: '$displayLabel · 实时预览中',
    en: '$displayLabel · Live preview',
    ja: '$displayLabel · リアルタイムプレビュー中',
    es: '$displayLabel · Vista previa en vivo',
    ar: '$displayLabel · معاينة مباشرة',
  );

  String panelUndoButton() => _pick(
    zh: '↶ 撤回',
    en: '↶ Undo',
    ja: '↶ 元に戻す',
    es: '↶ Deshacer',
    ar: '↶ تراجع',
  );

  String panelUndoSemantics(String displayLabel, int depth) => _pick(
    zh: '撤回$displayLabel内上一步修改（剩余 $depth 步）',
    en: 'Undo last change in $displayLabel ($depth remaining)',
    ja: '$displayLabelの直前の変更を元に戻す（残り $depth 回）',
    es: 'Deshacer último cambio en $displayLabel ($depth restantes)',
    ar: 'تراجع عن آخر تعديل في $displayLabel (متبقي $depth)',
  );

  String panelRedoButton() => _pick(
    zh: '↷ 重做',
    en: '↷ Redo',
    ja: '↷ やり直し',
    es: '↷ Rehacer',
    ar: '↷ إعادة',
  );

  String panelRedoSemantics(String displayLabel, int depth) => _pick(
    zh: '重做$displayLabel内上一步修改（剩余 $depth 步）',
    en: 'Redo last change in $displayLabel ($depth remaining)',
    ja: '$displayLabelの直前の変更をやり直す（残り $depth 回）',
    es: 'Rehacer último cambio en $displayLabel ($depth restantes)',
    ar: 'إعادة آخر تعديل في $displayLabel (متبقي $depth)',
  );

  String panelCancelButton() => _pick(
    zh: '✕ 取消',
    en: '✕ Cancel',
    ja: '✕ キャンセル',
    es: '✕ Cancelar',
    ar: '✕ إلغاء',
  );

  String panelCancelSemantics(String displayLabel) => _pick(
    zh: '取消$displayLabel修改',
    en: 'Cancel $displayLabel changes',
    ja: '$displayLabelの変更をキャンセル',
    es: 'Cancelar cambios de $displayLabel',
    ar: 'إلغاء تغييرات $displayLabel',
  );

  String panelApplyButton() => _pick(
    zh: '✓ 应用',
    en: '✓ Apply',
    ja: '✓ 適用',
    es: '✓ Aplicar',
    ar: '✓ تطبيق',
  );

  String panelApplySemantics(String displayLabel) => _pick(
    zh: '应用$displayLabel修改',
    en: 'Apply $displayLabel changes',
    ja: '$displayLabelの変更を適用',
    es: 'Aplicar cambios de $displayLabel',
    ar: 'تطبيق تغييرات $displayLabel',
  );
}
