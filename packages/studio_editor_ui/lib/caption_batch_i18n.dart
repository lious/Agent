/// 5-locale (`zh-CN` / `en` / `ja` / `es` / `ar`) UI string catalog for
/// [CaptionBatchDiagnosticsPanel], wired to [WorkbenchLocaleScope].
/// Pure Flutter/Dart, Web-safe, zero burn-in.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

@immutable
final class CaptionBatchStrings {
  const CaptionBatchStrings({
    required this.panelTitle,
    required this.statusNoCues,
    required this.statusOverlapFound,
    required this.statusReady,
    required this.noOverlapBadge,
    required this.zeroBurnInBadge,
    required this.burnInAnomalyBadge,
    required this.styleNoWarningBadge,
    required this.editorTextLabel,
    required this.saveManualButton,
    required this.importSectionTitle,
    required this.importModeReplaceUnlocked,
    required this.importModeAppend,
    required this.importModeStrict,
    required this.importInputLabel,
    required this.importApplyButton,
    required this.styleSectionTitle,
    required this.stylePresetStandard,
    required this.stylePresetHighContrast,
    required this.stylePresetTopNote,
    required this.styleApplySelectedButton,
    required this.styleApplyAllButton,
    required this.styleClearAllButton,
    required this.overlapCountPrefix,
    required this.overlapCountSuffix,
    required this.styleWarningPrefix,
    required this.styleWarningSuffix,
    required this.exportBlockedPrefix,
    required this.fpsExactSuffix,
  });

  final String panelTitle;
  final String statusNoCues;
  final String statusOverlapFound;
  final String statusReady;
  final String noOverlapBadge;
  final String zeroBurnInBadge;
  final String burnInAnomalyBadge;
  final String styleNoWarningBadge;
  final String editorTextLabel;
  final String saveManualButton;
  final String importSectionTitle;
  final String importModeReplaceUnlocked;
  final String importModeAppend;
  final String importModeStrict;
  final String importInputLabel;
  final String importApplyButton;
  final String styleSectionTitle;
  final String stylePresetStandard;
  final String stylePresetHighContrast;
  final String stylePresetTopNote;
  final String styleApplySelectedButton;
  final String styleApplyAllButton;
  final String styleClearAllButton;
  final String overlapCountPrefix;
  final String overlapCountSuffix;
  final String styleWarningPrefix;
  final String styleWarningSuffix;
  final String exportBlockedPrefix;
  final String fpsExactSuffix;

  String overlapCountBadge(int count) =>
      '$overlapCountPrefix$count$overlapCountSuffix';

  String styleWarningBadge(int count) =>
      '$styleWarningPrefix$count$styleWarningSuffix';

  String exportBlockedBadge(String code) => '$exportBlockedPrefix$code';

  String fpsExactBadge(int num, int den) => '$num/$den $fpsExactSuffix';

  static CaptionBatchStrings of(BuildContext context) {
    final locale =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return forLocale(locale);
  }

  static CaptionBatchStrings forLocale(StudioUiLocale locale) {
    return switch (locale) {
      StudioUiLocale.zhHans => _zhHans,
      StudioUiLocale.en => _en,
      StudioUiLocale.ja => _ja,
      StudioUiLocale.es => _es,
      StudioUiLocale.ar => _ar,
    };
  }

  static const CaptionBatchStrings _zhHans = CaptionBatchStrings(
    panelTitle: '字幕批量编辑 · I-010 诊断与旁挂导出预览',
    statusNoCues: '状态：无字幕',
    statusOverlapFound: '状态：发现重叠',
    statusReady: '状态：就绪',
    noOverlapBadge: '无时间重叠',
    zeroBurnInBadge: '独立旁挂 · 零烧录',
    burnInAnomalyBadge: '检测到异常烧录标记',
    styleNoWarningBadge: '样式与字体无告警',
    editorTextLabel: '编辑选中字幕正文（保留 Emoji / RTL / 换行）',
    saveManualButton: '保存手改',
    importSectionTitle: '旁挂字幕安全导入（SRT / WebVTT / ASS · 保护手改 · 零烧录）',
    importModeReplaceUnlocked: '保留手改并替换未手改',
    importModeAppend: '仅追加不重叠',
    importModeStrict: '严格无冲突',
    importInputLabel: '粘贴 SRT / WebVTT / ASS 字幕文本',
    importApplyButton: '导入字幕',
    styleSectionTitle: '字幕样式预设与跨格式兼容审计（仅存旁挂样式 · 零烧录）',
    stylePresetStandard: '标准高清白字黑边',
    stylePresetHighContrast: '醒目黄字高对比',
    stylePresetTopNote: '顶部注释小字',
    styleApplySelectedButton: '应用到当前字幕',
    styleApplyAllButton: '批量应用到全部字幕',
    styleClearAllButton: '清除全部样式',
    overlapCountPrefix: '发现 ',
    overlapCountSuffix: ' 处重叠',
    styleWarningPrefix: '样式/格式告警: ',
    styleWarningSuffix: ' 项',
    exportBlockedPrefix: '导出阻断: ',
    fpsExactSuffix: 'fps · Q精确',
  );

  static const CaptionBatchStrings _en = CaptionBatchStrings(
    panelTitle: 'Caption Batch Editor · I-010 Diagnostics & Sidecar Export',
    statusNoCues: 'Status: No captions',
    statusOverlapFound: 'Status: Overlaps found',
    statusReady: 'Status: Ready',
    noOverlapBadge: 'No timing overlaps',
    zeroBurnInBadge: 'Sidecar only · Zero burn-in',
    burnInAnomalyBadge: 'Unexpected burn-in flag detected',
    styleNoWarningBadge: 'No style/font warnings',
    editorTextLabel: 'Edit selected caption text (preserves Emoji / RTL / line breaks)',
    saveManualButton: 'Save manual edit',
    importSectionTitle: 'Safe Sidecar Import (SRT / WebVTT / ASS · Manual-safe · Zero burn-in)',
    importModeReplaceUnlocked: 'Keep manual & replace unlocked',
    importModeAppend: 'Append non-overlapping only',
    importModeStrict: 'Strict no-overlap',
    importInputLabel: 'Paste SRT / WebVTT / ASS subtitle text',
    importApplyButton: 'Import captions',
    styleSectionTitle: 'Caption Style Presets & Cross-Format Subset Audit (Sidecar only · Zero burn-in)',
    stylePresetStandard: 'Standard HD White',
    stylePresetHighContrast: 'High Contrast Yellow',
    stylePresetTopNote: 'Top Note Compact',
    styleApplySelectedButton: 'Apply to selected',
    styleApplyAllButton: 'Apply to all cues',
    styleClearAllButton: 'Clear all styles',
    overlapCountPrefix: '',
    overlapCountSuffix: ' overlaps found',
    styleWarningPrefix: 'Style/format warnings: ',
    styleWarningSuffix: '',
    exportBlockedPrefix: 'Export blocked: ',
    fpsExactSuffix: 'fps · Exact Q',
  );

  static const CaptionBatchStrings _ja = CaptionBatchStrings(
    panelTitle: '字幕一括編集 · I-010 診断とサイドカー書き出しプレビュー',
    statusNoCues: '状態：字幕なし',
    statusOverlapFound: '状態：重複あり',
    statusReady: '状態：準備完了',
    noOverlapBadge: '時間重複なし',
    zeroBurnInBadge: 'サイドカー専用 · 焼き込みなし',
    burnInAnomalyBadge: '異常な焼き込みフラグを検出',
    styleNoWarningBadge: 'スタイル・フォント警告なし',
    editorTextLabel: '選択中の字幕本文を編集（絵文字 / RTL / 改行を保持）',
    saveManualButton: '手動編集を保存',
    importSectionTitle: 'サイドカー字幕の安全インポート（SRT / WebVTT / ASS · 手動保護 · 焼き込みなし）',
    importModeReplaceUnlocked: '手動を保護し未ロックを置換',
    importModeAppend: '重複しない字幕のみ追加',
    importModeStrict: '重複を厳格に禁止',
    importInputLabel: 'SRT / WebVTT / ASS 字幕テキストを貼り付け',
    importApplyButton: '字幕をインポート',
    styleSectionTitle: '字幕スタイルプリセットと形式互換監査（サイドカー専用 · 焼き込みなし）',
    stylePresetStandard: '標準 HD 白文字黒縁',
    stylePresetHighContrast: '高コントラスト黄文字',
    stylePresetTopNote: '上部注釈コンパクト',
    styleApplySelectedButton: '選択字幕に適用',
    styleApplyAllButton: '全字幕に一括適用',
    styleClearAllButton: '全スタイルをクリア',
    overlapCountPrefix: '重複 ',
    overlapCountSuffix: ' 件',
    styleWarningPrefix: 'スタイル/形式警告: ',
    styleWarningSuffix: ' 件',
    exportBlockedPrefix: '書き出しブロック: ',
    fpsExactSuffix: 'fps · 正確な有理数 Q',
  );

  static const CaptionBatchStrings _es = CaptionBatchStrings(
    panelTitle: 'Edición por lotes de subtítulos · Diagnóstico I-010 y vista previa',
    statusNoCues: 'Estado: Sin subtítulos',
    statusOverlapFound: 'Estado: Solapamientos detectados',
    statusReady: 'Estado: Listo',
    noOverlapBadge: 'Sin solapamientos',
    zeroBurnInBadge: 'Solo archivo adjunto · Sin quemado',
    burnInAnomalyBadge: 'Marca de quemado inesperada',
    styleNoWarningBadge: 'Sin avisos de estilo ni fuente',
    editorTextLabel: 'Editar texto seleccionado (conserva Emoji / RTL / saltos de línea)',
    saveManualButton: 'Guardar edición manual',
    importSectionTitle: 'Importación segura (SRT / WebVTT / ASS · Protege edición manual · Sin quemado)',
    importModeReplaceUnlocked: 'Conservar manuales y reemplazar libres',
    importModeAppend: 'Solo añadir sin solapamiento',
    importModeStrict: 'Prohibir solapamientos',
    importInputLabel: 'Pegar texto SRT / WebVTT / ASS',
    importApplyButton: 'Importar subtítulos',
    styleSectionTitle: 'Preajustes de estilo y auditoría de formatos (Solo adjunto · Sin quemado)',
    stylePresetStandard: 'Estándar HD blanco',
    stylePresetHighContrast: 'Alto contraste amarillo',
    stylePresetTopNote: 'Nota superior compacta',
    styleApplySelectedButton: 'Aplicar al seleccionado',
    styleApplyAllButton: 'Aplicar a todos',
    styleClearAllButton: 'Borrar todos los estilos',
    overlapCountPrefix: '',
    overlapCountSuffix: ' solapamientos',
    styleWarningPrefix: 'Avisos de estilo/formato: ',
    styleWarningSuffix: '',
    exportBlockedPrefix: 'Exportación bloqueada: ',
    fpsExactSuffix: 'fps · Q exacto',
  );

  static const CaptionBatchStrings _ar = CaptionBatchStrings(
    panelTitle: 'تحرير الترجمة بالجملة · تشخيص I-010 ومعاينة التصدير الجانبي',
    statusNoCues: 'الحالة: لا توجد ترجمات',
    statusOverlapFound: 'الحالة: تم اكتشاف تداخل',
    statusReady: 'الحالة: جاهز',
    noOverlapBadge: 'لا يوجد تداخل زمني',
    zeroBurnInBadge: 'ملف جانبي فقط · دون حرق',
    burnInAnomalyBadge: 'تم اكتشاف علامة حرق غير متوقعة',
    styleNoWarningBadge: 'لا توجد تحذيرات للنمط أو الخط',
    editorTextLabel: 'تحرير نص الترجمة المحددة (يحفظ الرموز التعبيرية / RTL / الأسطر)',
    saveManualButton: 'حفظ التعديل اليدوي',
    importSectionTitle: 'استيراد آمن للترجمة الجانبية (SRT / WebVTT / ASS · حماية اليدوي · دون حرق)',
    importModeReplaceUnlocked: 'الاحتفاظ باليدوي واستبدال غير المؤمّن',
    importModeAppend: 'إضافة غير المتداخل فقط',
    importModeStrict: 'منع التداخل بصرامة',
    importInputLabel: 'الصق نص ترجمة SRT / WebVTT / ASS',
    importApplyButton: 'استيراد الترجمات',
    styleSectionTitle: 'إعدادات نمط الترجمة وتدقيق توافق الصيغ (جانبي فقط · دون حرق)',
    stylePresetStandard: 'قياسي HD أبيض',
    stylePresetHighContrast: 'تباين عالٍ أصفر',
    stylePresetTopNote: 'ملاحظة علوية مدمجة',
    styleApplySelectedButton: 'تطبيق على المحدد',
    styleApplyAllButton: 'تطبيق على الكل',
    styleClearAllButton: 'مسح جميع الأنماط',
    overlapCountPrefix: 'تداخلات: ',
    overlapCountSuffix: '',
    styleWarningPrefix: 'تحذيرات النمط/الصيغة: ',
    styleWarningSuffix: '',
    exportBlockedPrefix: 'تم حظر التصدير: ',
    fpsExactSuffix: 'fps · دقة Q',
  );
}
