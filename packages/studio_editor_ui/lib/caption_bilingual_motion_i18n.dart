/// 5-locale (zh-CN / en / ja / es / ar) display-layer catalog for
/// [CaptionBilingualExportPanel] and [CaptionMotionImportPanel] (Slice C44).
///
/// Web-safe pure Dart + Flutter BuildContext lookup reusing
/// [WorkbenchLocaleScope.maybeOf]. Default `zh-CN` preserves existing copy
/// (with the single documented exception removing the legacy label on the
/// motion preset section heading).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

/// Strongly-typed 5-locale strings for bilingual export & motion/import panels.
final class CaptionBilingualMotionStrings {
  const CaptionBilingualMotionStrings._(this.locale);

  final StudioUiLocale locale;

  static CaptionBilingualMotionStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return CaptionBilingualMotionStrings._(
      store?.locale ?? StudioUiLocale.zhHans,
    );
  }

  static CaptionBilingualMotionStrings forLocale(StudioUiLocale locale) =>
      CaptionBilingualMotionStrings._(locale);

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) => switch (locale) {
    StudioUiLocale.zhHans => zh,
    StudioUiLocale.en => en,
    StudioUiLocale.ja => ja,
    StudioUiLocale.es => es,
    StudioUiLocale.ar => ar,
  };

  // --- Shared ---
  String get copiedBadge => _pick(
    zh: '已复制',
    en: 'Copied',
    ja: 'コピー済み',
    es: 'Copiado',
    ar: 'تم النسخ',
  );

  // --- CaptionBilingualExportPanel ---
  String get bilingualTitle => _pick(
    zh: '双语字幕对照与旁路导出审计（SRT / VTT / ASS）',
    en: 'Bilingual Subtitle Comparison & Sidecar Export Audit (SRT / VTT / ASS)',
    ja: 'バイリンガル字幕対照・サイドカー書き出し監査（SRT / VTT / ASS）',
    es: 'Comparación de subtítulos bilingües y auditoría sidecar (SRT / VTT / ASS)',
    ar: 'مقارنة الترجمة ثنائية اللغة وتدقيق التصدير الجانبي (SRT / VTT / ASS)',
  );

  String get bilingualStatusEmpty => _pick(
    zh: '状态：无字幕',
    en: 'Status: No Captions',
    ja: '状態：字幕なし',
    es: 'Estado: Sin subtítulos',
    ar: 'الحالة: لا توجد ترجمات',
  );

  String get bilingualStatusError => _pick(
    zh: '状态：审计异常',
    en: 'Status: Audit Error',
    ja: '状態：監査エラー',
    es: 'Estado: Error de auditoría',
    ar: 'الحالة: خطأ في التدقيق',
  );

  String get bilingualStatusWarn => _pick(
    zh: '状态：存在警告',
    en: 'Status: Warnings',
    ja: '状態：警告あり',
    es: 'Estado: Con advertencias',
    ar: 'الحالة: توجد تحذيرات',
  );

  String get bilingualStatusReady => _pick(
    zh: '状态：侧车就绪',
    en: 'Status: Sidecar Ready',
    ja: '状態：サイドカー準備完了',
    es: 'Estado: Sidecar listo',
    ar: 'الحالة: الملف الجانبي جاهز',
  );

  String get copyAuditSummaryButton => _pick(
    zh: '复制审计摘要',
    en: 'Copy Audit Summary',
    ja: '監査サマリーをコピー',
    es: 'Copiar resumen de auditoría',
    ar: 'نسخ ملخص التدقيق',
  );

  String get copiedBilingualSummarySemantic => _pick(
    zh: '已复制双语审计摘要',
    en: 'Copied bilingual audit summary',
    ja: 'バイリンガル監査サマリーをコピーしました',
    es: 'Resumen de auditoría bilingüe copiado',
    ar: 'تم نسخ ملخص التدقيق ثنائي اللغة',
  );

  String bilingualSummaryLine({
    required String stackName,
    required String secondaryLanguage,
    required String secondaryDirectionName,
    required int cueCount,
  }) => _pick(
    zh: '主副排列: $stackName · 副语言: $secondaryLanguage · 副方向: $secondaryDirectionName · 字幕条数: $cueCount',
    en: 'Stack: $stackName · Secondary: $secondaryLanguage · Direction: $secondaryDirectionName · Cues: $cueCount',
    ja: '配置: $stackName · 副言語: $secondaryLanguage · 副方向: $secondaryDirectionName · 字幕数: $cueCount',
    es: 'Orden: $stackName · Secundario: $secondaryLanguage · Dirección: $secondaryDirectionName · Subtítulos: $cueCount',
    ar: 'الترتيب: $stackName · اللغة الثانوية: $secondaryLanguage · الاتجاه: $secondaryDirectionName · العدد: $cueCount',
  );

  String get stackSecondaryBelow => _pick(
    zh: '主上副下',
    en: 'Primary Top',
    ja: '主上・副下',
    es: 'Principal arriba',
    ar: 'الأساسية أعلى',
  );

  String get stackPrimaryBelow => _pick(
    zh: '副上主下',
    en: 'Secondary Top',
    ja: '副上・主下',
    es: 'Secundaria arriba',
    ar: 'الثانوية أعلى',
  );

  String secondaryLangChip(String code) => _pick(
    zh: '副语 $code',
    en: '2nd $code',
    ja: '副語 $code',
    es: '2.º $code',
    ar: 'ثانوي $code',
  );

  String directionChip(String code) => _pick(
    zh: '方向 $code',
    en: 'Dir $code',
    ja: '方向 $code',
    es: 'Dir $code',
    ar: 'الاتجاه $code',
  );

  String get assFontStrictNone => _pick(
    zh: 'ASS 无回退',
    en: 'ASS No Fallback',
    ja: 'ASS フォールバックなし',
    es: 'ASS sin respaldo',
    ar: 'ASS بلا بديل',
  );

  String get assFontCrossScript => _pick(
    zh: 'ASS 跨脚本回退',
    en: 'ASS Cross-Script Fallback',
    ja: 'ASS 多スクリプトフォールバック',
    es: 'ASS respaldo multiescritura',
    ar: 'ASS بديل متعدد الخطوط',
  );

  String get assFontMissingRequested => _pick(
    zh: 'ASS 缺主字体',
    en: 'ASS Missing Primary Font',
    ja: 'ASS 主フォント欠落',
    es: 'ASS sin fuente principal',
    ar: 'ASS خط أساسي مفقود',
  );

  String get bilingualEmptyHint => _pick(
    zh: '当前时间线暂无字幕，添加字幕后可进行双语对照编辑与 SRT/VTT/ASS 旁路审计。',
    en: 'No captions on the timeline yet. Add captions for bilingual editing and SRT/VTT/ASS sidecar auditing.',
    ja: 'タイムラインに字幕がありません。字幕を追加するとバイリンガル編集と SRT/VTT/ASS サイドカー監査が利用できます。',
    es: 'No hay subtítulos en la línea de tiempo. Agrega subtítulos para edición bilingüe y auditoría SRT/VTT/ASS.',
    ar: 'لا توجد ترجمات على الخط الزمني بعد. أضف ترجمات للتحرير ثنائي اللغة وتدقيق SRT/VTT/ASS.',
  );

  String safeAreaLayoutLine({
    required String primaryPx,
    required String secondaryPx,
    required String scale,
    required bool compressed,
    required bool clamped,
    required bool overlaps,
  }) => _pick(
    zh: '安全区排版 (1920x1080): 主字号 ${primaryPx}px · 副字号 ${secondaryPx}px · 缩放 ${scale}x · 压缩=$compressed · 钳位=$clamped · 重叠=$overlaps',
    en: 'Safe-Area Layout (1920x1080): Primary ${primaryPx}px · Secondary ${secondaryPx}px · Scale ${scale}x · compressed=$compressed · clamped=$clamped · overlaps=$overlaps',
    ja: 'セーフエリア配置 (1920x1080): 主サイズ ${primaryPx}px · 副サイズ ${secondaryPx}px · 倍率 ${scale}x · 圧縮=$compressed · クランプ=$clamped · 重複=$overlaps',
    es: 'Diseño área segura (1920x1080): Principal ${primaryPx}px · Secundario ${secondaryPx}px · Escala ${scale}x · compresión=$compressed · límite=$clamped · solape=$overlaps',
    ar: 'تخطيط المنطقة الآمنة (1920x1080): الأساسي ${primaryPx}px · الثانوي ${secondaryPx}px · المقياس ${scale}x · ضغط=$compressed · تقييد=$clamped · تداخل=$overlaps',
  );

  String formatAuditLine({
    required String tag,
    required bool ready,
    required int blockingCount,
    required int roundtrippedCueCount,
    required int cueCount,
    required List<String> combinedScripts,
    required bool isAss,
    required String? resolvedAssFontFamily,
    required bool fallbackFontUsed,
    required List<String> missingScripts,
    required int warnCount,
  }) {
    final status = ready
        ? _pick(zh: '就绪', en: 'Ready', ja: '準備完了', es: 'Listo', ar: 'جاهز')
        : _pick(
            zh: '拦截($blockingCount)',
            en: 'Blocked($blockingCount)',
            ja: 'ブロック($blockingCount)',
            es: 'Bloqueado($blockingCount)',
            ar: 'محجوب($blockingCount)',
          );
    final scripts = combinedScripts.isEmpty
        ? _pick(zh: '无', en: 'none', ja: 'なし', es: 'ninguno', ar: 'لا يوجد')
        : combinedScripts.join('/');
    final fontName =
        resolvedAssFontFamily ??
        _pick(zh: '未解析', en: 'unresolved', ja: '未解決', es: 'sin resolver', ar: 'غير محلول');
    final fallbackTag = fallbackFontUsed
        ? _pick(zh: '(回退)', en: '(fallback)', ja: '(フォールバック)', es: '(respaldo)', ar: '(بديل)')
        : '';
    final fontPart = isAss
        ? _pick(
            zh: ' · 字体:$fontName$fallbackTag',
            en: ' · Font:$fontName$fallbackTag',
            ja: ' · フォント:$fontName$fallbackTag',
            es: ' · Fuente:$fontName$fallbackTag',
            ar: ' · الخط:$fontName$fallbackTag',
          )
        : '';
    final missingPart = missingScripts.isEmpty
        ? ''
        : _pick(
            zh: ' · 缺字形:${missingScripts.join("/")}',
            en: ' · MissingGlyphs:${missingScripts.join("/")}',
            ja: ' · 欠落グリフ:${missingScripts.join("/")}',
            es: ' · Glifos faltantes:${missingScripts.join("/")}',
            ar: ' · رموز مفقودة:${missingScripts.join("/")}',
          );
    return _pick(
      zh: '$tag [$status] · 条数 $roundtrippedCueCount/$cueCount · 脚本 $scripts$fontPart$missingPart · 警告 $warnCount',
      en: '$tag [$status] · Cues $roundtrippedCueCount/$cueCount · Scripts $scripts$fontPart$missingPart · Warnings $warnCount',
      ja: '$tag [$status] · 件数 $roundtrippedCueCount/$cueCount · スクリプト $scripts$fontPart$missingPart · 警告 $warnCount',
      es: '$tag [$status] · Subtítulos $roundtrippedCueCount/$cueCount · Escrituras $scripts$fontPart$missingPart · Advertencias $warnCount',
      ar: '$tag [$status] · العدد $roundtrippedCueCount/$cueCount · الخطوط $scripts$fontPart$missingPart · تحذيرات $warnCount',
    );
  }

  String manualLockSuffix(String fieldsCsv) => _pick(
    zh: ' · 手改锁定($fieldsCsv)',
    en: ' · Manual Lock($fieldsCsv)',
    ja: ' · 手動ロック($fieldsCsv)',
    es: ' · Bloqueo manual($fieldsCsv)',
    ar: ' · قفل يدوي($fieldsCsv)',
  );

  String primaryCueLine(String flattenedText) => _pick(
    zh: '主字幕: $flattenedText',
    en: 'Primary: $flattenedText',
    ja: '主字幕: $flattenedText',
    es: 'Principal: $flattenedText',
    ar: 'الأساسية: $flattenedText',
  );

  String get secondaryDraftInputLabel => _pick(
    zh: '副字幕（双语对照草稿，仅旁路审计）',
    en: 'Secondary caption (bilingual draft, sidecar audit only)',
    ja: '副字幕（バイリンガル下書き・サイドカー監査のみ）',
    es: 'Subtítulo secundario (borrador bilingüe, solo auditoría sidecar)',
    ar: 'الترجمة الثانوية (مسودة ثنائية اللغة، للتدقيق الجانبي فقط)',
  );

  String get bilingualHonestyLocksLine => _pick(
    zh: '诚实锁: previewExportConsistent: false · styleEffectId: null（零烧录，仅旁路导出审计） · arbitraryAssLosslessRoundtrip: false · 仅云端 Linux Widget 口径',
    en: 'Honesty Locks: previewExportConsistent: false · styleEffectId: null (zero burn-in, sidecar audit only) · arbitraryAssLosslessRoundtrip: false · cloud Linux widget scope only',
    ja: '誠実ロック: previewExportConsistent: false · styleEffectId: null（焼き込みなし・サイドカー監査のみ） · arbitraryAssLosslessRoundtrip: false · クラウド Linux Widget 範囲のみ',
    es: 'Bloqueos de honestidad: previewExportConsistent: false · styleEffectId: null (sin quemado, solo auditoría sidecar) · arbitraryAssLosslessRoundtrip: false · solo alcance widget Linux en la nube',
    ar: 'أقفال الصدق: previewExportConsistent: false · styleEffectId: null (دون حرق، تدقيق جانبي فقط) · arbitraryAssLosslessRoundtrip: false · نطاق Linux السحابي فقط',
  );

  // --- CaptionMotionImportPanel ---
  String get motionTitle => _pick(
    zh: '字幕动效与外挂导入 / ASR 安全合并',
    en: 'Caption Motion & Sidecar Import / ASR-Safe Merge',
    ja: '字幕モーション・外部読み込み / ASR 安全マージ',
    es: 'Animación de subtítulos e importación sidecar / Fusión segura ASR',
    ar: 'حركة الترجمة واستيراد الملفات الجانبية / دمج ASR الآمن',
  );

  String get motionStatusError => _pick(
    zh: '状态：操作异常',
    en: 'Status: Operation Error',
    ja: '状態：操作エラー',
    es: 'Estado: Error de operación',
    ar: 'الحالة: خطأ في العملية',
  );

  String get motionStatusEmpty => _pick(
    zh: '状态：无字幕',
    en: 'Status: No Captions',
    ja: '状態：字幕なし',
    es: 'Estado: Sin subtítulos',
    ar: 'الحالة: لا توجد ترجمات',
  );

  String get motionStatusApplied => _pick(
    zh: '状态：已设动效',
    en: 'Status: Motion Applied',
    ja: '状態：モーション設定済み',
    es: 'Estado: Animación aplicada',
    ar: 'الحالة: تم تطبيق الحركة',
  );

  String get motionStatusPending => _pick(
    zh: '状态：待设动效',
    en: 'Status: Motion Pending',
    ja: '状態：モーション未設定',
    es: 'Estado: Animación pendiente',
    ar: 'الحالة: بانتظار الحركة',
  );

  String get copyMotionSummaryButton => _pick(
    zh: '复制动效/导入摘要',
    en: 'Copy Motion/Import Summary',
    ja: 'モーション/読み込みサマリーをコピー',
    es: 'Copiar resumen de animación/importación',
    ar: 'نسخ ملخص الحركة/الاستيراد',
  );

  String get copiedMotionSummarySemantic => _pick(
    zh: '已复制字幕动效与导入摘要',
    en: 'Copied caption motion and import summary',
    ja: '字幕モーション・読み込みサマリーをコピーしました',
    es: 'Resumen de animación e importación de subtítulos copiado',
    ar: 'تم نسخ ملخص حركة واستيراد الترجمة',
  );

  // Sole documented default zh-CN copy exception (removes legacy label).
  String get motionSectionHeading => _pick(
    zh: '1. 字幕动效预设（入场 / 出场 / 循环 / 卡拉OK）',
    en: '1. Caption Motion Presets (Enter / Exit / Loop / Karaoke)',
    ja: '1. 字幕モーションプリセット（入場 / 退場 / ループ / カラオケ）',
    es: '1. Preajustes de animación de subtítulos (Entrada / Salida / Bucle / Karaoke)',
    ar: '1. قوالب حركة الترجمة (دخول / خروج / تكرار / كاريوكي)',
  );

  String get motionEmptyHint => _pick(
    zh: '当前文档暂无字幕条目，可在下方导入外挂字幕。',
    en: 'No captions in the current document yet. Import a sidecar subtitle below.',
    ja: '現在のドキュメントに字幕がありません。下から外部字幕を読み込めます。',
    es: 'No hay subtítulos en el documento actual. Importa un subtítulo sidecar abajo.',
    ar: 'لا توجد ترجمات في المستند الحالي بعد. يمكنك استيراد ملف ترجمة جانبي أدناه.',
  );

  String cueChipManualSuffix() => _pick(
    zh: '（手改锁定）',
    en: ' (Manual Lock)',
    ja: '（手動ロック）',
    es: ' (Bloqueo manual)',
    ar: ' (قفل يدوي)',
  );

  String get motionSummaryNone => _pick(
    zh: '当前动效：无（静态外挂）',
    en: 'Current Motion: None (static sidecar)',
    ja: '現在のモーション：なし（静的サイドカー）',
    es: 'Animación actual: Ninguna (sidecar estático)',
    ar: 'الحركة الحالية: لا شيء (ملف جانبي ثابت)',
  );

  String motionSummaryActive({
    required String enter,
    required String exit,
    required String loop,
    required String highlight,
  }) => _pick(
    zh: '当前动效：入场=$enter · 出场=$exit · 循环=$loop · 高亮=$highlight',
    en: 'Current Motion: enter=$enter · exit=$exit · loop=$loop · highlight=$highlight',
    ja: '現在のモーション：入場=$enter · 退場=$exit · ループ=$loop · ハイライト=$highlight',
    es: 'Animación actual: entrada=$enter · salida=$exit · bucle=$loop · resaltado=$highlight',
    ar: 'الحركة الحالية: دخول=$enter · خروج=$exit · تكرار=$loop · تمييز=$highlight',
  );

  String presetLabel(String presetId) => switch (presetId) {
    'fade_in' => _pick(
      zh: '渐显入场',
      en: 'Fade In',
      ja: 'フェードイン',
      es: 'Aparición gradual',
      ar: 'تلاشي للداخل',
    ),
    'slide_up' => _pick(
      zh: '上滑入场',
      en: 'Slide Up',
      ja: '上スライド入場',
      es: 'Deslizar hacia arriba',
      ar: 'انزلاق للأعلى',
    ),
    'fade_out' => _pick(
      zh: '渐隐出场',
      en: 'Fade Out',
      ja: 'フェードアウト',
      es: 'Desvanecimiento',
      ar: 'تلاشي للخارج',
    ),
    'karaoke' => _pick(
      zh: '卡拉OK高亮',
      en: 'Karaoke Highlight',
      ja: 'カラオケ強調',
      es: 'Resaltado Karaoke',
      ar: 'تمييز كاريوكي',
    ),
    'clear' => _pick(
      zh: '清除动效',
      en: 'Clear Motion',
      ja: 'モーション解除',
      es: 'Borrar animación',
      ar: 'مسح الحركة',
    ),
    _ => presetId,
  };

  String get formatDegradationNotice => _pick(
    zh: '格式降级提示：SRT/VTT 导出会触发 CAPTION_MOTION_DROPPED_FOR_FORMAT，仅动效 ASS 外挂保留且绝不烧录进 MP4/预览',
    en: 'Format Degradation: SRT/VTT export emits CAPTION_MOTION_DROPPED_FOR_FORMAT; motion is preserved only in ASS sidecar and never burned into MP4/preview',
    ja: '形式ダウングレード注意：SRT/VTT 書き出しは CAPTION_MOTION_DROPPED_FOR_FORMAT を返します。モーションは ASS サイドカーのみ保持し MP4/プレビューには焼き込みません',
    es: 'Degradación de formato: exportar SRT/VTT emite CAPTION_MOTION_DROPPED_FOR_FORMAT; la animación solo se conserva en ASS sidecar y nunca se quema en MP4/vista previa',
    ar: 'تنبيه خفض التنسيق: تصدير SRT/VTT يطلق CAPTION_MOTION_DROPPED_FOR_FORMAT؛ تُحفظ الحركة في ملف ASS الجانبي فقط ولا تُحرق أبداً في MP4 أو المعاينة',
  );

  String motionClearedStatus(String cueId) => _pick(
    zh: '已清除字幕 $cueId 动效',
    en: 'Cleared motion for caption $cueId',
    ja: '字幕 $cueId のモーションを解除しました',
    es: 'Animación eliminada para el subtítulo $cueId',
    ar: 'تم مسح الحركة للترجمة $cueId',
  );

  String motionAppliedStatus(String cueId, String presetId) {
    final label = presetLabel(presetId);
    return _pick(
      zh: '已应用「$label」至 $cueId',
      en: 'Applied "$label" to $cueId',
      ja: '「$label」を $cueId に適用しました',
      es: 'Se aplicó "$label" a $cueId',
      ar: 'تم تطبيق "$label" على $cueId',
    );
  }

  String motionRejectedStatus(String detail) => _pick(
    zh: '动效写入被拒绝：$detail',
    en: 'Motion write rejected: $detail',
    ja: 'モーション書き込みが拒否されました：$detail',
    es: 'Escritura de animación rechazada: $detail',
    ar: 'تم رفض كتابة الحركة: $detail',
  );

  String get importSectionHeading => _pick(
    zh: '2. 外部 SRT / VTT / ASS 导入与 ASR 安全合并',
    en: '2. External SRT / VTT / ASS Import & ASR-Safe Merge',
    ja: '2. 外部 SRT / VTT / ASS 読み込み・ASR 安全マージ',
    es: '2. Importación externa SRT / VTT / ASS y fusión segura ASR',
    ar: '2. استيراد SRT / VTT / ASS الخارجي ودمج ASR الآمن',
  );

  String get mergeModeReplaceUnlocked => _pick(
    zh: '替换未手改',
    en: 'Replace Unlocked',
    ja: '未手動編集を置換',
    es: 'Reemplazar sin bloqueo',
    ar: 'استبدال غير المعدل يدوياً',
  );

  String get mergeModeAppend => _pick(
    zh: '仅追加无重叠',
    en: 'Append Non-Overlapping',
    ja: '非重複のみ追加',
    es: 'Añadir sin solapar',
    ar: 'إلحاق غير المتداخل فقط',
  );

  String get mergeModeStrict => _pick(
    zh: '严格零重叠',
    en: 'Strict Zero-Overlap',
    ja: '厳格な重複ゼロ',
    es: 'Cero solapamiento estricto',
    ar: 'عدم تداخل صارم',
  );

  String get importFieldHint => _pick(
    zh: '在此粘贴 SRT / WebVTT / ASS 外挂字幕文本（播放头步进不会清空未提交草稿）',
    en: 'Paste SRT / WebVTT / ASS sidecar subtitle text here (playhead stepping preserves unsaved drafts)',
    ja: 'ここに SRT / WebVTT / ASS 外部字幕テキストを貼り付け（再生ヘッド移動でも未保存下書きを保持）',
    es: 'Pega aquí el texto sidecar SRT / WebVTT / ASS (mover el cabezal conserva el borrador)',
    ar: 'الصق نص الترجمة الجانبية SRT / WebVTT / ASS هنا (تحريك مؤشر التشغيل يحفظ المسودة)',
  );

  String previewImportableBadge(int count) => _pick(
    zh: '可导入 $count 条',
    en: 'Importable: $count',
    ja: '読み込み可能 $count 件',
    es: 'Importables: $count',
    ar: 'قابل للاستيراد: $count',
  );

  String previewProtectedBadge(int count) => _pick(
    zh: '保护手改 $count 条',
    en: 'Manual Protected: $count',
    ja: '手動保護 $count 件',
    es: 'Manuales protegidos: $count',
    ar: 'محمي يدوياً: $count',
  );

  String previewSkippedBadge(int count) => _pick(
    zh: '跳过冲突 $count 条',
    en: 'Conflicts Skipped: $count',
    ja: '競合スキップ $count 件',
    es: 'Conflictos omitidos: $count',
    ar: 'تعارضات متخطاة: $count',
  );

  String get badgeHasRtl => _pick(
    zh: '含 RTL',
    en: 'Contains RTL',
    ja: 'RTL を含む',
    es: 'Contiene RTL',
    ar: 'يحتوي على RTL',
  );

  String get badgeHasEmoji => _pick(
    zh: '含 Emoji',
    en: 'Contains Emoji',
    ja: '絵文字を含む',
    es: 'Contiene Emoji',
    ar: 'يحتوي على رموز تعبيرية',
  );

  String get badgeHasMultiline => _pick(
    zh: '含多行',
    en: 'Multiline',
    ja: '複数行を含む',
    es: 'Multilínea',
    ar: 'متعدد الأسطر',
  );

  String previewBlockingBadge(String code) => _pick(
    zh: '阻塞：$code',
    en: 'Blocked: $code',
    ja: 'ブロック：$code',
    es: 'Bloqueado: $code',
    ar: 'محجوب: $code',
  );

  String get applyManualImportButton => _pick(
    zh: '手动导入合并',
    en: 'Manual Import Merge',
    ja: '手動読み込みマージ',
    es: 'Importación manual',
    ar: 'دمج استيراد يدوي',
  );

  String get applyAsrSafeMergeButton => _pick(
    zh: 'ASR 安全合并',
    en: 'ASR-Safe Merge',
    ja: 'ASR 安全マージ',
    es: 'Fusión segura ASR',
    ar: 'دمج ASR آمن',
  );

  String get importEmptyError => _pick(
    zh: '请先粘贴 SRT / VTT / ASS 外挂字幕内容',
    en: 'Paste SRT / VTT / ASS sidecar subtitle content first',
    ja: '先に SRT / VTT / ASS 外部字幕の内容を貼り付けてください',
    es: 'Pega primero el contenido sidecar SRT / VTT / ASS',
    ar: 'يرجى لصق محتوى الترجمة الجانبية SRT / VTT / ASS أولاً',
  );

  String importMergeRefused(String codes) => _pick(
    zh: '导入合并被拒绝：$codes',
    en: 'Import merge rejected: $codes',
    ja: '読み込みマージが拒否されました：$codes',
    es: 'Fusión de importación rechazada: $codes',
    ar: 'تم رفض دمج الاستيراد: $codes',
  );

  String importWriteRefused(String detail) => _pick(
    zh: '字幕写入被拒绝：$detail',
    en: 'Caption write rejected: $detail',
    ja: '字幕書き込みが拒否されました：$detail',
    es: 'Escritura de subtítulos rechazada: $detail',
    ar: 'تم رفض كتابة الترجمة: $detail',
  );

  String importCompletedStatus({
    required bool automatic,
    required int imported,
    required int preserved,
    required int skipped,
  }) {
    final modeLabel = automatic
        ? _pick(
            zh: 'ASR 自动安全合并',
            en: 'ASR automatic safe merge',
            ja: 'ASR 自動安全マージ',
            es: 'Fusión segura automática ASR',
            ar: 'دمج ASR التلقائي الآمن',
          )
        : applyManualImportButton;
    return _pick(
      zh: '$modeLabel完成：新增 $imported 条，保留手改 $preserved 条，跳过冲突 $skipped 条',
      en: '$modeLabel complete: added $imported, preserved $preserved manual, skipped $skipped conflicts',
      ja: '$modeLabel完了：追加 $imported 件、手動保持 $preserved 件、競合スキップ $skipped 件',
      es: '$modeLabel completada: añadidas $imported, preservadas $preserved manuales, omitidos $skipped conflictos',
      ar: 'اكتمل $modeLabel: أضيف $imported، حُفظ $preserved يدوياً، تخطى $skipped تعارضاً',
    );
  }
}
