/// 5-locale (`zh-CN` / `en` / `ja` / `es` / `ar`) UI string catalog for
/// [InspectorCaptionStyleControls] and [CaptionDeliveryDiagnosticsDock],
/// wired to [WorkbenchLocaleScope].
/// Pure Flutter/Dart, Web-safe, zero burn-in.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

@immutable
final class CaptionInspectorDeliveryStrings {
  const CaptionInspectorDeliveryStrings({
    required this.inspectorTitle,
    required this.copySummaryButton,
    required this.copiedSummaryNotice,
    required this.redlineNote,
    required this.emptyCaptionsNotice,
    required this.badgeNoCaptions,
    required this.badgeTrackLocked,
    required this.badgeDefaultUnwritten,
    required this.badgeDisabledPrefix,
    required this.badgeEnabledPrefix,
    required this.summaryDefault,
    required this.summaryStatusPrefix,
    required this.summaryEnabledWord,
    required this.summaryDisabledWord,
    required this.summaryFontSizeWord,
    required this.summaryFontWord,
    required this.lockedBanner,
    required this.presetsSectionTitle,
    required this.presetCleanWhite,
    required this.presetBlackBox,
    required this.presetYellowOutline,
    required this.presetBoldAccent,
    required this.fontSizeDecButton,
    required this.fontSizeIncButton,
    required this.disableStyleButton,
    required this.enableStyleButton,
    required this.resetDefaultStyleButton,
    required this.outlineAndBgSectionTitle,
    required this.outlineNone,
    required this.outlineThin,
    required this.outlineThick,
    required this.bgOnButton,
    required this.bgOffButton,
    required this.applyAllButton,
    required this.resetAllButton,
    required this.fontRefsSectionTitle,
    required this.defaultFontButton,
    required this.okAppliedPresetPrefix,
    required this.okAppliedPresetSuffix,
    required this.okFontSizeAdjustedPrefix,
    required this.okFontDefaultRestored,
    required this.okFontSwitchedPrefix,
    required this.okStyleEnabled,
    required this.okStyleDisabled,
    required this.okStyleDefaultRestored,
    required this.okOutlineDisabled,
    required this.okOutlineAdjustedPrefix,
    required this.okBgEnabled,
    required this.okBgDisabled,
    required this.skippedLockedPrefix,
    required this.skippedLockedSuffix,
    required this.okApplyAllPrefix,
    required this.okApplyAllSuffix,
    required this.okResetAllPrefix,
    required this.okResetAllSuffix,
    required this.dockTitle,
    required this.dockZeroBurnInSubtitle,
    required this.dockStatusEmpty,
    required this.dockStatusAllReady,
    required this.dockStatusWithImportPrefix,
    required this.dockStatusPartialPrefix,
    required this.dockCountClose,
    required this.copiedJsonNotice,
    required this.hideJsonButton,
    required this.showJsonButton,
    required this.copyJsonButton,
    required this.dockEmptyState,
    required this.filterAllPrefix,
    required this.filterDeliveryPrefix,
    required this.filterAuditPrefix,
    required this.filterImportPrefix,
    required this.filterEmptyState,
  });

  final String inspectorTitle;
  final String copySummaryButton;
  final String copiedSummaryNotice;
  final String redlineNote;
  final String emptyCaptionsNotice;
  final String badgeNoCaptions;
  final String badgeTrackLocked;
  final String badgeDefaultUnwritten;
  final String badgeDisabledPrefix;
  final String badgeEnabledPrefix;
  final String summaryDefault;
  final String summaryStatusPrefix;
  final String summaryEnabledWord;
  final String summaryDisabledWord;
  final String summaryFontSizeWord;
  final String summaryFontWord;
  final String lockedBanner;
  final String presetsSectionTitle;
  final String presetCleanWhite;
  final String presetBlackBox;
  final String presetYellowOutline;
  final String presetBoldAccent;
  final String fontSizeDecButton;
  final String fontSizeIncButton;
  final String disableStyleButton;
  final String enableStyleButton;
  final String resetDefaultStyleButton;
  final String outlineAndBgSectionTitle;
  final String outlineNone;
  final String outlineThin;
  final String outlineThick;
  final String bgOnButton;
  final String bgOffButton;
  final String applyAllButton;
  final String resetAllButton;
  final String fontRefsSectionTitle;
  final String defaultFontButton;
  final String okAppliedPresetPrefix;
  final String okAppliedPresetSuffix;
  final String okFontSizeAdjustedPrefix;
  final String okFontDefaultRestored;
  final String okFontSwitchedPrefix;
  final String okStyleEnabled;
  final String okStyleDisabled;
  final String okStyleDefaultRestored;
  final String okOutlineDisabled;
  final String okOutlineAdjustedPrefix;
  final String okBgEnabled;
  final String okBgDisabled;
  final String skippedLockedPrefix;
  final String skippedLockedSuffix;
  final String okApplyAllPrefix;
  final String okApplyAllSuffix;
  final String okResetAllPrefix;
  final String okResetAllSuffix;

  final String dockTitle;
  final String dockZeroBurnInSubtitle;
  final String dockStatusEmpty;
  final String dockStatusAllReady;
  final String dockStatusWithImportPrefix;
  final String dockStatusPartialPrefix;
  final String dockCountClose;
  final String copiedJsonNotice;
  final String hideJsonButton;
  final String showJsonButton;
  final String copyJsonButton;
  final String dockEmptyState;
  final String filterAllPrefix;
  final String filterDeliveryPrefix;
  final String filterAuditPrefix;
  final String filterImportPrefix;
  final String filterEmptyState;

  String presetLabel(String presetId) {
    return switch (presetId) {
      'clean_white' => presetCleanWhite,
      'black_box' => presetBlackBox,
      'yellow_outline' => presetYellowOutline,
      'bold_emphasis' => presetBoldAccent,
      _ => presetId,
    };
  }

  String outlineLabel(int width) {
    return switch (width) {
      0 => outlineNone,
      2 => outlineThin,
      4 => outlineThick,
      _ => '${width}px',
    };
  }

  String badgeDisabled(int fontSize) => '$badgeDisabledPrefix · ${fontSize}px';

  String badgeEnabled(String? presetId, int fontSize) =>
      '$badgeEnabledPrefix · ${presetId ?? 'custom'} · ${fontSize}px';

  String summaryLine({
    required bool enabled,
    required int fontSize,
    required String? fontRef,
  }) {
    final statusWord = enabled ? summaryEnabledWord : summaryDisabledWord;
    final fontPart = fontRef == null ? '' : ' · $summaryFontWord $fontRef';
    return '$summaryStatusPrefix$statusWord · $summaryFontSizeWord ${fontSize}px$fontPart';
  }

  String okAppliedPreset(String presetId) =>
      '$okAppliedPresetPrefix${presetLabel(presetId)}$okAppliedPresetSuffix';

  String okFontSizeAdjusted(int nextSize) =>
      '$okFontSizeAdjustedPrefix${nextSize}px';

  String okFontSwitched(String? fontRefId) => fontRefId == null
      ? okFontDefaultRestored
      : '$okFontSwitchedPrefix$fontRefId';

  String okOutlineAdjusted(int outlineWidth) => outlineWidth <= 0
      ? okOutlineDisabled
      : '$okOutlineAdjustedPrefix${outlineWidth}px';

  String skippedLockedNote(int skipped) =>
      skipped > 0 ? '$skippedLockedPrefix$skipped$skippedLockedSuffix' : '';

  String okApplyAll(int count, int skipped) =>
      '$okApplyAllPrefix$count$okApplyAllSuffix${skippedLockedNote(skipped)}';

  String okResetAll(int count, int skipped) =>
      '$okResetAllPrefix$count$okResetAllSuffix${skippedLockedNote(skipped)}';

  String dockStatusWithImport(int active, int total) =>
      '$dockStatusWithImportPrefix$active/$total$dockCountClose';

  String dockStatusPartial(int active, int total) =>
      '$dockStatusPartialPrefix$active/$total$dockCountClose';

  String filterAll(int active) => '$filterAllPrefix$active/9$dockCountClose';

  String filterDelivery(int active) =>
      '$filterDeliveryPrefix$active/4$dockCountClose';

  String filterAudit(int active) =>
      '$filterAuditPrefix$active/2$dockCountClose';

  String filterImport(int active) =>
      '$filterImportPrefix$active/3$dockCountClose';

  static CaptionInspectorDeliveryStrings of(BuildContext context) {
    final locale =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return forLocale(locale);
  }

  static CaptionInspectorDeliveryStrings forLocale(StudioUiLocale locale) {
    return switch (locale) {
      StudioUiLocale.zhHans => _zhHans,
      StudioUiLocale.en => _en,
      StudioUiLocale.ja => _ja,
      StudioUiLocale.es => _es,
      StudioUiLocale.ar => _ar,
    };
  }

  static const _zhHans = CaptionInspectorDeliveryStrings(
    inspectorTitle: '文档字幕样式（文本 → 样式）',
    copySummaryButton: '复制样式摘要',
    copiedSummaryNotice: '已复制确定性字幕样式摘要',
    redlineNote: '仅写入独立字幕样式元数据（studio.caption_style.v1），不烧录进 MP4 或预览帧；手改字幕受保护不被 ASR 覆盖。',
    emptyCaptionsNotice: '当前工程暂无文档字幕，请先添加或导入字幕后再设置样式。',
    badgeNoCaptions: '无文档字幕',
    badgeTrackLocked: '字幕轨已锁定（FIELD_LOCKED）',
    badgeDefaultUnwritten: '默认样式 · 未写入',
    badgeDisabledPrefix: '样式已停用',
    badgeEnabledPrefix: '样式已启用',
    summaryDefault: '样式状态：默认样式（未写入 studio.caption_style.v1）',
    summaryStatusPrefix: '样式状态：',
    summaryEnabledWord: '已启用',
    summaryDisabledWord: '已停用',
    summaryFontSizeWord: '字号',
    summaryFontWord: '字体',
    lockedBanner: '字幕轨已锁定：样式修改将被内联拒绝（FIELD_LOCKED），工程未改动',
    presetsSectionTitle: '样式预设（单步提交，可撤销）',
    presetCleanWhite: '干净白字',
    presetBlackBox: '黑底白字',
    presetYellowOutline: '黑描边黄字',
    presetBoldAccent: '粗体强调',
    fontSizeDecButton: '字号 −',
    fontSizeIncButton: '字号 +',
    disableStyleButton: '停用样式',
    enableStyleButton: '启用样式',
    resetDefaultStyleButton: '恢复默认样式',
    outlineAndBgSectionTitle: '描边与底色',
    outlineNone: '无描边',
    outlineThin: '细描边',
    outlineThick: '粗描边',
    bgOnButton: '底色：开',
    bgOffButton: '底色：关',
    applyAllButton: '应用到全部字幕',
    resetAllButton: '重置全部样式',
    fontRefsSectionTitle: '已注册文档字体（fontRefs）',
    defaultFontButton: '默认字体',
    okAppliedPresetPrefix: '已应用字幕样式「',
    okAppliedPresetSuffix: '」',
    okFontSizeAdjustedPrefix: '已调整字幕字号至 ',
    okFontDefaultRestored: '已恢复字幕默认字体',
    okFontSwitchedPrefix: '已切换字幕字体 ',
    okStyleEnabled: '已启用字幕样式',
    okStyleDisabled: '已停用字幕样式',
    okStyleDefaultRestored: '已恢复字幕默认样式',
    okOutlineDisabled: '已关闭字幕描边',
    okOutlineAdjustedPrefix: '已调整字幕描边宽度至 ',
    okBgEnabled: '已开启字幕半透明底色',
    okBgDisabled: '已关闭字幕底色',
    skippedLockedPrefix: '（跳过 ',
    skippedLockedSuffix: ' 条锁定轨字幕）',
    okApplyAllPrefix: '已应用样式到 ',
    okApplyAllSuffix: ' 条字幕',
    okResetAllPrefix: '已重置 ',
    okResetAllSuffix: ' 条字幕为默认样式',
    dockTitle: '外挂字幕交付与审计（9 项）',
    dockZeroBurnInSubtitle: '外挂字幕零烧录（不烧录进 MP4/预览）· 仅限云端 Linux 本机验证',
    dockStatusEmpty: '状态：暂无证据',
    dockStatusAllReady: '状态：9/9 全就绪',
    dockStatusWithImportPrefix: '状态：含导入/ASR（',
    dockStatusPartialPrefix: '状态：部分就绪（',
    dockCountClose: '）',
    copiedJsonNotice: '已复制 JSON 摘要',
    hideJsonButton: '收起 JSON 摘要',
    showJsonButton: '查看 JSON 摘要',
    copyJsonButton: '复制 JSON 摘要',
    dockEmptyState: '当前会话尚未生成外挂字幕交付或导入审计产物；外挂字幕零烧录，不伪造通过样例。',
    filterAllPrefix: '全部（',
    filterDeliveryPrefix: '导出与交付（',
    filterAuditPrefix: '往返与双语（',
    filterImportPrefix: '导入与 ASR（',
    filterEmptyState: '当前筛选分区暂无真实外挂字幕产物；严守诚实边界，不伪造通过样例。',
  );

  static const _en = CaptionInspectorDeliveryStrings(
    inspectorTitle: 'Document Caption Style (Text -> Style)',
    copySummaryButton: 'Copy Style Summary',
    copiedSummaryNotice: 'Deterministic caption style summary copied',
    redlineNote: 'Writes sidecar metadata only (studio.caption_style.v1), never burned into MP4 or preview frames; manual edits stay protected from ASR.',
    emptyCaptionsNotice: 'No document captions yet. Add or import captions before styling.',
    badgeNoCaptions: 'No Captions',
    badgeTrackLocked: 'Track Locked (FIELD_LOCKED)',
    badgeDefaultUnwritten: 'Default Style · Unwritten',
    badgeDisabledPrefix: 'Style Off',
    badgeEnabledPrefix: 'Style On',
    summaryDefault: 'Style: Default (not written to studio.caption_style.v1)',
    summaryStatusPrefix: 'Style: ',
    summaryEnabledWord: 'Enabled',
    summaryDisabledWord: 'Disabled',
    summaryFontSizeWord: 'Size',
    summaryFontWord: 'Font',
    lockedBanner: 'Caption track locked: style edits are rejected inline (FIELD_LOCKED), project unchanged',
    presetsSectionTitle: 'Style Presets (Single-Step Undoable)',
    presetCleanWhite: 'Clean White',
    presetBlackBox: 'Black Box',
    presetYellowOutline: 'Yellow Outline',
    presetBoldAccent: 'Bold Accent',
    fontSizeDecButton: 'Size -',
    fontSizeIncButton: 'Size +',
    disableStyleButton: 'Disable Style',
    enableStyleButton: 'Enable Style',
    resetDefaultStyleButton: 'Reset Default',
    outlineAndBgSectionTitle: 'Outline & Background',
    outlineNone: 'No Outline',
    outlineThin: 'Thin Outline',
    outlineThick: 'Thick Outline',
    bgOnButton: 'Background: On',
    bgOffButton: 'Background: Off',
    applyAllButton: 'Apply to All',
    resetAllButton: 'Reset All Styles',
    fontRefsSectionTitle: 'Registered Document Fonts (fontRefs)',
    defaultFontButton: 'Default Font',
    okAppliedPresetPrefix: 'Applied caption style "',
    okAppliedPresetSuffix: '"',
    okFontSizeAdjustedPrefix: 'Adjusted caption font size to ',
    okFontDefaultRestored: 'Restored default caption font',
    okFontSwitchedPrefix: 'Switched caption font to ',
    okStyleEnabled: 'Enabled caption style',
    okStyleDisabled: 'Disabled caption style',
    okStyleDefaultRestored: 'Restored default caption style',
    okOutlineDisabled: 'Disabled caption outline',
    okOutlineAdjustedPrefix: 'Adjusted caption outline width to ',
    okBgEnabled: 'Enabled semi-transparent caption background',
    okBgDisabled: 'Disabled caption background',
    skippedLockedPrefix: ' (skipped ',
    skippedLockedSuffix: ' locked-track cues)',
    okApplyAllPrefix: 'Applied style to ',
    okApplyAllSuffix: ' captions',
    okResetAllPrefix: 'Reset ',
    okResetAllSuffix: ' captions to default style',
    dockTitle: 'Sidecar Caption Delivery & Audit (9 Strips)',
    dockZeroBurnInSubtitle: 'Zero burn-in (never burned into MP4/preview) · Cloud Linux verification only',
    dockStatusEmpty: 'Status: No Evidence',
    dockStatusAllReady: 'Status: 9/9 Ready',
    dockStatusWithImportPrefix: 'Status: With Import/ASR (',
    dockStatusPartialPrefix: 'Status: Partial (',
    dockCountClose: ')',
    copiedJsonNotice: 'JSON summary copied',
    hideJsonButton: 'Hide JSON Summary',
    showJsonButton: 'View JSON Summary',
    copyJsonButton: 'Copy JSON Summary',
    dockEmptyState: 'No sidecar caption delivery or import audit artifacts yet in this session; zero burn-in, no synthetic pass samples.',
    filterAllPrefix: 'All (',
    filterDeliveryPrefix: 'Export & Delivery (',
    filterAuditPrefix: 'Roundtrip & Bilingual (',
    filterImportPrefix: 'Import & ASR (',
    filterEmptyState: 'No real sidecar caption artifacts in this filter partition; no synthetic samples fabricated.',
  );

  static const _ja = CaptionInspectorDeliveryStrings(
    inspectorTitle: 'ドキュメント字幕スタイル（テキスト → スタイル）',
    copySummaryButton: 'スタイル概要をコピー',
    copiedSummaryNotice: '確定的な字幕スタイル概要をコピーしました',
    redlineNote: '独立メタデータ（studio.caption_style.v1）のみ保存し、MP4 やプレビューへ焼き込みません。手編集字幕は ASR 上書きから保護されます。',
    emptyCaptionsNotice: 'ドキュメント字幕がありません。先に字幕を追加または取り込んでください。',
    badgeNoCaptions: '字幕なし',
    badgeTrackLocked: '字幕トラック固定（FIELD_LOCKED）',
    badgeDefaultUnwritten: '既定スタイル · 未保存',
    badgeDisabledPrefix: 'スタイル無効',
    badgeEnabledPrefix: 'スタイル有効',
    summaryDefault: 'スタイル状態：既定（studio.caption_style.v1 未保存）',
    summaryStatusPrefix: 'スタイル状態：',
    summaryEnabledWord: '有効',
    summaryDisabledWord: '無効',
    summaryFontSizeWord: 'サイズ',
    summaryFontWord: 'フォント',
    lockedBanner: '字幕トラックがロック中：変更はインライン拒否（FIELD_LOCKED）され、プロジェクトは未変更です',
    presetsSectionTitle: 'スタイルプリセット（1 ステップで取り消し可）',
    presetCleanWhite: 'クリーン白字',
    presetBlackBox: '黒背景白字',
    presetYellowOutline: '黒縁黄字',
    presetBoldAccent: '太字強調',
    fontSizeDecButton: 'サイズ −',
    fontSizeIncButton: 'サイズ +',
    disableStyleButton: 'スタイル無効化',
    enableStyleButton: 'スタイル有効化',
    resetDefaultStyleButton: '既定に戻す',
    outlineAndBgSectionTitle: '縁取りと背景',
    outlineNone: '縁取りなし',
    outlineThin: '細い縁取り',
    outlineThick: '太い縁取り',
    bgOnButton: '背景：オン',
    bgOffButton: '背景：オフ',
    applyAllButton: '全字幕に適用',
    resetAllButton: '全スタイル初期化',
    fontRefsSectionTitle: '登録済みフォント（fontRefs）',
    defaultFontButton: '既定フォント',
    okAppliedPresetPrefix: '字幕スタイル「',
    okAppliedPresetSuffix: '」を適用しました',
    okFontSizeAdjustedPrefix: '字幕サイズを変更：',
    okFontDefaultRestored: '既定フォントに戻しました',
    okFontSwitchedPrefix: '字幕フォントを変更：',
    okStyleEnabled: '字幕スタイルを有効化しました',
    okStyleDisabled: '字幕スタイルを無効化しました',
    okStyleDefaultRestored: '既定の字幕スタイルに戻しました',
    okOutlineDisabled: '字幕の縁取りをオフにしました',
    okOutlineAdjustedPrefix: '縁取り幅を変更：',
    okBgEnabled: '半透明の字幕背景をオンにしました',
    okBgDisabled: '字幕背景をオフにしました',
    skippedLockedPrefix: '（ロック中 ',
    skippedLockedSuffix: ' 件をスキップ）',
    okApplyAllPrefix: '全 ',
    okApplyAllSuffix: ' 件に適用しました',
    okResetAllPrefix: '全 ',
    okResetAllSuffix: ' 件を既定に戻しました',
    dockTitle: 'サイドカー字幕配信・監査（9 項目）',
    dockZeroBurnInSubtitle: '焼き込みゼロ（MP4/プレビュー非焼込）· クラウド Linux 検証限定',
    dockStatusEmpty: '状態：証跡なし',
    dockStatusAllReady: '状態：9/9 準備完了',
    dockStatusWithImportPrefix: '状態：取込/ASR 含む（',
    dockStatusPartialPrefix: '状態：一部準備完了（',
    dockCountClose: '）',
    copiedJsonNotice: 'JSON 概要をコピーしました',
    hideJsonButton: 'JSON 概要を閉じる',
    showJsonButton: 'JSON 概要を表示',
    copyJsonButton: 'JSON 概要をコピー',
    dockEmptyState: 'このセッションではまだサイドカー字幕の配信・取込監査成果物がありません。焼き込みゼロ・ダミー生成なし。',
    filterAllPrefix: 'すべて（',
    filterDeliveryPrefix: '出力・配信（',
    filterAuditPrefix: '往復・二言語（',
    filterImportPrefix: '取込・ASR（',
    filterEmptyState: '現在のフィルタ区分に実データがありません。ダミー結果は生成しません。',
  );

  static const _es = CaptionInspectorDeliveryStrings(
    inspectorTitle: 'Estilo de subtítulos del documento (Texto -> Estilo)',
    copySummaryButton: 'Copiar resumen',
    copiedSummaryNotice: 'Resumen determinista de estilo copiado',
    redlineNote: 'Solo escribe metadatos externos (studio.caption_style.v1), sin quemado en MP4 ni vista previa; las ediciones manuales quedan protegidas frente a ASR.',
    emptyCaptionsNotice: 'Aún no hay subtítulos en el documento. Agrega o importa subtítulos primero.',
    badgeNoCaptions: 'Sin subtítulos',
    badgeTrackLocked: 'Pista bloqueada (FIELD_LOCKED)',
    badgeDefaultUnwritten: 'Predeterminado · Sin escribir',
    badgeDisabledPrefix: 'Estilo desactivado',
    badgeEnabledPrefix: 'Estilo activo',
    summaryDefault: 'Estado: Predeterminado (sin escribir en studio.caption_style.v1)',
    summaryStatusPrefix: 'Estado: ',
    summaryEnabledWord: 'Activo',
    summaryDisabledWord: 'Desactivado',
    summaryFontSizeWord: 'Tamaño',
    summaryFontWord: 'Fuente',
    lockedBanner: 'Pista de subtítulos bloqueada: cambios rechazados en línea (FIELD_LOCKED), proyecto intacto',
    presetsSectionTitle: 'Preajustes de estilo (1 paso deshacible)',
    presetCleanWhite: 'Blanco limpio',
    presetBlackBox: 'Caja negra',
    presetYellowOutline: 'Borde amarillo',
    presetBoldAccent: 'Negrita destacada',
    fontSizeDecButton: 'Tamaño -',
    fontSizeIncButton: 'Tamaño +',
    disableStyleButton: 'Desactivar estilo',
    enableStyleButton: 'Activar estilo',
    resetDefaultStyleButton: 'Restablecer',
    outlineAndBgSectionTitle: 'Contorno y fondo',
    outlineNone: 'Sin contorno',
    outlineThin: 'Contorno fino',
    outlineThick: 'Contorno grueso',
    bgOnButton: 'Fondo: Sí',
    bgOffButton: 'Fondo: No',
    applyAllButton: 'Aplicar a todos',
    resetAllButton: 'Restablecer todos',
    fontRefsSectionTitle: 'Fuentes registradas (fontRefs)',
    defaultFontButton: 'Fuente predeterminada',
    okAppliedPresetPrefix: 'Estilo aplicado "',
    okAppliedPresetSuffix: '"',
    okFontSizeAdjustedPrefix: 'Tamaño de fuente ajustado a ',
    okFontDefaultRestored: 'Fuente predeterminada restaurada',
    okFontSwitchedPrefix: 'Fuente cambiada a ',
    okStyleEnabled: 'Estilo de subtítulos activado',
    okStyleDisabled: 'Estilo de subtítulos desactivado',
    okStyleDefaultRestored: 'Estilo predeterminado restaurado',
    okOutlineDisabled: 'Contorno desactivado',
    okOutlineAdjustedPrefix: 'Ancho de contorno ajustado a ',
    okBgEnabled: 'Fondo semitransparente activado',
    okBgDisabled: 'Fondo desactivado',
    skippedLockedPrefix: ' (omitidos ',
    skippedLockedSuffix: ' en pista bloqueada)',
    okApplyAllPrefix: 'Estilo aplicado a ',
    okApplyAllSuffix: ' subtítulos',
    okResetAllPrefix: 'Restablecidos ',
    okResetAllSuffix: ' subtítulos al valor predeterminado',
    dockTitle: 'Entrega y auditoría de subtítulos externos (9)',
    dockZeroBurnInSubtitle: 'Cero quemado (nunca en MP4/vista previa) · Solo verificación Linux en la nube',
    dockStatusEmpty: 'Estado: Sin evidencia',
    dockStatusAllReady: 'Estado: 9/9 listos',
    dockStatusWithImportPrefix: 'Estado: Con importación/ASR (',
    dockStatusPartialPrefix: 'Estado: Parcial (',
    dockCountClose: ')',
    copiedJsonNotice: 'Resumen JSON copiado',
    hideJsonButton: 'Ocultar resumen JSON',
    showJsonButton: 'Ver resumen JSON',
    copyJsonButton: 'Copiar resumen JSON',
    dockEmptyState: 'Aún no hay artefactos de entrega o auditoría en esta sesión; cero quemado y sin muestras falsas.',
    filterAllPrefix: 'Todo (',
    filterDeliveryPrefix: 'Exportación y entrega (',
    filterAuditPrefix: 'Ida/vuelta y bilingüe (',
    filterImportPrefix: 'Importación y ASR (',
    filterEmptyState: 'Sin artefactos reales en esta partición; no se fabrican muestras de aprobación.',
  );

  static const _ar = CaptionInspectorDeliveryStrings(
    inspectorTitle: 'نمط ترجمة المستند (النص ← النمط)',
    copySummaryButton: 'نسخ ملخص النمط',
    copiedSummaryNotice: 'تم نسخ ملخص نمط الترجمة الحتمي',
    redlineNote: 'يكتب بيانات نمط جانبية فقط (studio.caption_style.v1) دون حرق في MP4 أو المعاينة؛ التعديلات اليدوية محمية من ASR.',
    emptyCaptionsNotice: 'لا توجد ترجمات في المستند بعد. أضف أو استورد ترجمات أولاً.',
    badgeNoCaptions: 'لا توجد ترجمات',
    badgeTrackLocked: 'المسار مقفل (FIELD_LOCKED)',
    badgeDefaultUnwritten: 'النمط الافتراضي · غير مكتوب',
    badgeDisabledPrefix: 'النمط متوقف',
    badgeEnabledPrefix: 'النمط مفعّل',
    summaryDefault: 'حالة النمط: افتراضي (غير مكتوب في studio.caption_style.v1)',
    summaryStatusPrefix: 'حالة النمط: ',
    summaryEnabledWord: 'مفعّل',
    summaryDisabledWord: 'متوقف',
    summaryFontSizeWord: 'الحجم',
    summaryFontWord: 'الخط',
    lockedBanner: 'مسار الترجمة مقفل: تُرفض التعديلات مضمّنًا (FIELD_LOCKED) دون تغيير المشروع',
    presetsSectionTitle: 'أنماط جاهزة (خطوة واحدة قابلة للتراجع)',
    presetCleanWhite: 'أبيض نقي',
    presetBlackBox: 'خلفية سوداء',
    presetYellowOutline: 'أصفر بحد أسود',
    presetBoldAccent: 'عريض مميز',
    fontSizeDecButton: 'الحجم −',
    fontSizeIncButton: 'الحجم +',
    disableStyleButton: 'إيقاف النمط',
    enableStyleButton: 'تفعيل النمط',
    resetDefaultStyleButton: 'استعادة الافتراضي',
    outlineAndBgSectionTitle: 'الحدود والخلفية',
    outlineNone: 'بدون حد',
    outlineThin: 'حد رفيع',
    outlineThick: 'حد سميك',
    bgOnButton: 'الخلفية: تشغيل',
    bgOffButton: 'الخلفية: إيقاف',
    applyAllButton: 'تطبيق على الكل',
    resetAllButton: 'إعادة تعيين الكل',
    fontRefsSectionTitle: 'خطوط المستند المسجّلة (fontRefs)',
    defaultFontButton: 'الخط الافتراضي',
    okAppliedPresetPrefix: 'تم تطبيق النمط «',
    okAppliedPresetSuffix: '»',
    okFontSizeAdjustedPrefix: 'تم تعديل حجم الخط إلى ',
    okFontDefaultRestored: 'تمت استعادة الخط الافتراضي',
    okFontSwitchedPrefix: 'تم تبديل الخط إلى ',
    okStyleEnabled: 'تم تفعيل نمط الترجمة',
    okStyleDisabled: 'تم إيقاف نمط الترجمة',
    okStyleDefaultRestored: 'تمت استعادة نمط الترجمة الافتراضي',
    okOutlineDisabled: 'تم إيقاف حد الترجمة',
    okOutlineAdjustedPrefix: 'تم تعديل عرض الحد إلى ',
    okBgEnabled: 'تم تفعيل خلفية الترجمة شبه الشفافة',
    okBgDisabled: 'تم إيقاف خلفية الترجمة',
    skippedLockedPrefix: ' (تم تخطي ',
    skippedLockedSuffix: ' في المسار المقفل)',
    okApplyAllPrefix: 'تم تطبيق النمط على ',
    okApplyAllSuffix: ' ترجمة',
    okResetAllPrefix: 'تمت إعادة تعيين ',
    okResetAllSuffix: ' ترجمة للافتراضي',
    dockTitle: 'تسليم وتدقيق الترجمة الجانبية (9 بنود)',
    dockZeroBurnInSubtitle: 'دون حرق نهائيًا (لا حرق في MP4/المعاينة) · تحقق Linux السحابي فقط',
    dockStatusEmpty: 'الحالة: لا توجد أدلة',
    dockStatusAllReady: 'الحالة: 9/9 جاهز',
    dockStatusWithImportPrefix: 'الحالة: مع استيراد/ASR (',
    dockStatusPartialPrefix: 'الحالة: جاهز جزئيًا (',
    dockCountClose: ')',
    copiedJsonNotice: 'تم نسخ ملخص JSON',
    hideJsonButton: 'إخفاء ملخص JSON',
    showJsonButton: 'عرض ملخص JSON',
    copyJsonButton: 'نسخ ملخص JSON',
    dockEmptyState: 'لا توجد مخرجات تسليم أو تدقيق للترجمة الجانبية في هذه الجلسة بعد؛ دون حرق ودون عينات مصطنعة.',
    filterAllPrefix: 'الكل (',
    filterDeliveryPrefix: 'التصدير والتسليم (',
    filterAuditPrefix: 'الذهاب والإياب وثنائي اللغة (',
    filterImportPrefix: 'الاستيراد وASR (',
    filterEmptyState: 'لا توجد مخرجات حقيقية في هذا القسم؛ لا يتم تلفيق عينات نجاح.',
  );
}
