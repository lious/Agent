/// 5-locale (zh-CN / en / ja / es / ar) strings for the final 5 active caption
/// diagnostic strips (Slice C47):
/// - `CaptionSidecarImportDiagnosticsStrip`
/// - `CaptionSidecarImportMergeStrip`
/// - `CaptionSidecarRoundtripAuditStrip`
/// - `CaptionBilingualSidecarAuditStrip`
/// - `CaptionAsrFieldMergeStrip`
///
/// Defaults to `StudioUiLocale.zhHans` when no `WorkbenchLocaleScope` is
/// present so all legacy Chinese copy and Keys stay 100% backward-compatible.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

export 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

class CaptionImportRoundtripAsrStripsStrings {
  const CaptionImportRoundtripAsrStripsStrings(this.locale);

  final StudioUiLocale locale;

  static CaptionImportRoundtripAsrStripsStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return CaptionImportRoundtripAsrStripsStrings(
      store?.locale ?? StudioUiLocale.zhHans,
    );
  }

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
  String get noneWord => _pick(
    zh: '无',
    en: 'None',
    ja: 'なし',
    es: 'Ninguno',
    ar: 'لا يوجد',
  );

  String get yesWord => _pick(
    zh: '是',
    en: 'Yes',
    ja: 'はい',
    es: 'Sí',
    ar: 'نعم',
  );

  String get noWord => _pick(
    zh: '否',
    en: 'No',
    ja: 'いいえ',
    es: 'No',
    ar: 'لا',
  );

  String get separateFeaturesNotice => _pick(
    zh: '本条带不执行字幕烧录或源字幕区间裁切。'
        '专业工作台「动态字幕」可对源锚定字幕经确认后裁切；'
        '非显式路径仍拒绝源锚定字幕的区间编辑（ANCHOR_OUT_OF_RANGE）。'
        '导出栏可单独开启字幕烧录（默认关闭，仅桌面端已接通时可选，'
        'Web 导出不支持并拒绝：CAPTION_BURN_WEB_EXPORT_UNSUPPORTED）。',
    en: 'This strip never burns subtitles or crops source captions. '
        'Confirmed source-anchored caption cropping is handled in Dynamic Captions; '
        'implicit edits still reject ANCHOR_OUT_OF_RANGE. '
        'Subtitle burn-in is separate in Export (off by default, desktop-only when wired; '
        'Web export rejects CAPTION_BURN_WEB_EXPORT_UNSUPPORTED).',
    ja: 'このストリップは字幕焼込みやソース字幕トリムを行いません。'
        '確認済みソース固定字幕トリムはダイナミック字幕で処理され、暗黙編集は ANCHOR_OUT_OF_RANGE を返します。'
        '字幕焼込みは書き出し欄で別途設定（既定オフ、デスクトップ対応時のみ選択可、Web は CAPTION_BURN_WEB_EXPORT_UNSUPPORTED）。',
    es: 'Esta franja no quema subtítulos ni recorta subtítulos fuente. '
        'El recorte confirmado se gestiona en Subtítulos Dinámicos; '
        'las ediciones implícitas rechazan ANCHOR_OUT_OF_RANGE. '
        'El quemado es independiente en Exportar (desactivado por defecto, solo escritorio; '
        'Web rechaza CAPTION_BURN_WEB_EXPORT_UNSUPPORTED).',
    ar: 'لا يقوم هذا الشريط بحرق الترجمة أو قص الترجمة المصدرية. '
        'القص المؤكد يتم في الترجمة الديناميكية؛ التعديلات الضمنية ترفض ANCHOR_OUT_OF_RANGE. '
        'خيار الحرق منفصل في التصدير (معطل افتراضياً لسطح المكتب فقط؛ الويب يرفض CAPTION_BURN_WEB_EXPORT_UNSUPPORTED).',
  );

  // --- 1. CaptionSidecarImportDiagnosticsStrip ---
  String get importDiagEmptyError => _pick(
    zh: '请先粘贴或传入 SRT / WebVTT / ASS 字幕边车文本。',
    en: 'Paste or provide SRT / WebVTT / ASS sidecar caption text first.',
    ja: '先に SRT / WebVTT / ASS サイドカー字幕テキストを貼り付けてください。',
    es: 'Pega o proporciona primero el texto lateral SRT / WebVTT / ASS.',
    ar: 'الرجاء لصق أو إدخال نص ترجمة جانبية SRT / WebVTT / ASS أولاً.',
  );

  String importDiagRejected(String code, String path) => _pick(
    zh: '预检拒绝 ($code)：${path.isNotEmpty ? path : '字幕格式或结构未通过校验'}',
    en: 'Preflight rejected ($code): ${path.isNotEmpty ? path : 'caption format or structure failed validation'}',
    ja: 'プリフライト拒否 ($code): ${path.isNotEmpty ? path : '字幕形式または構造の検証に失敗'}',
    es: 'Preverificación rechazada ($code): ${path.isNotEmpty ? path : 'el formato o estructura falló la validación'}',
    ar: 'تم رفض الفحص المسبق ($code): ${path.isNotEmpty ? path : 'فشل التحقق من صيغة أو بنية الترجمة'}',
  );

  String importDiagFailed(Object e) => _pick(
    zh: '预检失败：$e',
    en: 'Preflight failed: $e',
    ja: 'プリフライト失敗: $e',
    es: 'Error de preverificación: $e',
    ar: 'فشل الفحص المسبق: $e',
  );

  String importDiagStatusReady(int count) => _pick(
    zh: '可安全预检通过 · $count 条',
    en: 'Safe preflight passed · $count cues',
    ja: '安全プリフライト通過 · $count 件',
    es: 'Preverificación segura · $count líneas',
    ar: 'اجتاز الفحص الآمن · $count سطر',
  );

  String get importDiagStatusBlocked => _pick(
    zh: '存在阻塞冲突 · 已拦截合入',
    en: 'Blocking conflicts · merge blocked',
    ja: 'ブロック競合あり · 統合を阻止',
    es: 'Conflictos bloqueantes · fusión detenida',
    ar: 'تعارضات مانعة · تم إيقاف الدمج',
  );

  String get importDiagStatusFailed => _pick(
    zh: '预检未通过',
    en: 'Preflight failed',
    ja: 'プリフライト不合格',
    es: 'Preverificación fallida',
    ar: 'فشل الفحص المسبق',
  );

  String get importDiagStatusIdle => _pick(
    zh: '待预检',
    en: 'Pending preflight',
    ja: 'プリフライト待ち',
    es: 'Pendiente',
    ar: 'بانتظار الفحص',
  );

  String get importDiagTitle => _pick(
    zh: '字幕边车导入预检（纯边车，绝不烧录）',
    en: 'Caption Sidecar Import Preflight (Sidecar-Only, Never Burned In)',
    ja: '字幕サイドカー読込プリフライト（サイドカー専用・焼込みなし）',
    es: 'Preverificación de importación lateral (solo sidecar, sin quemado)',
    ar: 'فحص استيراد الترجمة الجانبية (جانبية فقط دون حرق)',
  );

  String get importDiagCopiedBadge => _pick(
    zh: '已复制预检摘要',
    en: 'Preflight summary copied',
    ja: 'プリフライト要約をコピー済み',
    es: 'Resumen copiado',
    ar: 'تم نسخ ملخص الفحص',
  );

  String get importDiagFieldLabel => _pick(
    zh: '字幕边车文本（SRT / WebVTT / ASS）',
    en: 'Caption sidecar text (SRT / WebVTT / ASS)',
    ja: '字幕サイドカーテキスト（SRT / WebVTT / ASS）',
    es: 'Texto lateral de subtítulos (SRT / WebVTT / ASS)',
    ar: 'نص الترجمة الجانبية (SRT / WebVTT / ASS)',
  );

  String get importDiagFieldHint => _pick(
    zh: '粘贴边车文本后点击「立即预检」查看重叠、手改保护与样式告警',
    en: 'Paste sidecar text and click "Inspect Now" to check overlaps, manual protection & style warnings',
    ja: 'サイドカーテキストを貼り付け「今すぐ検査」で重複・手動保護・スタイル警告を確認',
    es: 'Pega el texto lateral y pulsa "Inspeccionar" para revisar solapes, protección manual y avisos',
    ar: 'الصق النص الجانبي واضغط «فحص الآن» لمراجعة التداخل وحماية التعديلات اليدوية والتنبيهات',
  );

  String get importDiagInspectBtn => _pick(
    zh: '立即预检',
    en: 'Inspect Now',
    ja: '今すぐ検査',
    es: 'Inspeccionar',
    ar: 'فحص الآن',
  );

  String get importDiagApplyBtn => _pick(
    zh: '确认合入（宿主执行）',
    en: 'Confirm Merge (Host)',
    ja: '統合を確定（ホスト実行）',
    es: 'Confirmar fusión (Host)',
    ar: 'تأكيد الدمج (المضيف)',
  );

  String get importDiagClearBtn => _pick(
    zh: '清空',
    en: 'Clear',
    ja: 'クリア',
    es: 'Limpiar',
    ar: 'مسح',
  );

  String get importDiagCopyBtn => _pick(
    zh: '复制预检摘要',
    en: 'Copy Preflight Summary',
    ja: 'プリフライト要約をコピー',
    es: 'Copiar resumen',
    ar: 'نسخ ملخص الفحص',
  );

  String importDiagFormatChip(String fmt) => _pick(
    zh: '格式: $fmt',
    en: 'Format: $fmt',
    ja: '形式: $fmt',
    es: 'Formato: $fmt',
    ar: 'الصيغة: $fmt',
  );

  String importDiagCountChip(int count) => _pick(
    zh: '条目: $count',
    en: 'Cues: $count',
    ja: '件数: $count',
    es: 'Líneas: $count',
    ar: 'الأسطر: $count',
  );

  String get importDiagMultilineChip => _pick(
    zh: '多行',
    en: 'Multiline',
    ja: '複数行',
    es: 'Multilínea',
    ar: 'متعدد الأسطر',
  );

  String get importDiagNonIntegerChip => _pick(
    zh: '非整数时码',
    en: 'Non-integer TC',
    ja: '非整数タイムコード',
    es: 'TC no entero',
    ar: 'توقيت غير صحيح',
  );

  String importDiagScriptChip(String script) => _pick(
    zh: '脚本: $script',
    en: 'Script: $script',
    ja: '文字種: $script',
    es: 'Escritura: $script',
    ar: 'الخط: $script',
  );

  String importDiagOverlapBanner(int count) => _pick(
    zh: '导入边车内部存在 $count 处精确有理数时间重叠（CAPTION_OVERLAP），已按 fail-closed 拦截。',
    en: 'Imported sidecar has $count exact rational time overlaps (CAPTION_OVERLAP); blocked fail-closed.',
    ja: '読込サイドカー内に $count 件の有理時間重複（CAPTION_OVERLAP）があり fail-closed で阻止されました。',
    es: 'El archivo lateral tiene $count solapes de tiempo racionales (CAPTION_OVERLAP); bloqueado fail-closed.',
    ar: 'يحتوي الملف الجانبي على $count تداخلات زمنية دقيقة (CAPTION_OVERLAP)؛ تم المنع بشكل آمن.',
  );

  String importDiagManualConflictsHeader(int count) => _pick(
    zh: '手改/锁定字幕轨冲突（$count 处，绝不静默覆盖）：',
    en: 'Manual-edit / locked-track conflicts ($count, never silently overwritten):',
    ja: '手動編集・ロック字幕トラック競合（$count 件、無断上書き禁止）：',
    es: 'Conflictos manuales / pista bloqueada ($count, nunca sobrescritos):',
    ar: 'تعارضات التعديل اليدوي/المسار المقفل ($count، لن يتم الكتابة فوقها بصمت):',
  );

  String importDiagManualConflictItem({
    required int indexOneBased,
    required String existingCueId,
    required bool trackLocked,
    required List<String> manualFields,
  }) => _pick(
    zh: '• 导入 #$indexOneBased 与现有 $existingCueId 冲突'
        '${trackLocked ? '（锁定字幕轨）' : ''}'
        '${manualFields.isNotEmpty ? '（手改字段: ${manualFields.join(', ')}）' : ''}',
    en: '• Import #$indexOneBased conflicts with $existingCueId'
        '${trackLocked ? ' (locked track)' : ''}'
        '${manualFields.isNotEmpty ? ' (manual fields: ${manualFields.join(', ')})' : ''}',
    ja: '• 読込 #$indexOneBased が既存 $existingCueId と競合'
        '${trackLocked ? '（ロック済みトラック）' : ''}'
        '${manualFields.isNotEmpty ? '（手動フィールド: ${manualFields.join(', ')}）' : ''}',
    es: '• Importación #$indexOneBased entra en conflicto con $existingCueId'
        '${trackLocked ? ' (pista bloqueada)' : ''}'
        '${manualFields.isNotEmpty ? ' (campos manuales: ${manualFields.join(', ')})' : ''}',
    ar: '• السطر المستورد #$indexOneBased يتعارض مع $existingCueId'
        '${trackLocked ? ' (مسار مقفل)' : ''}'
        '${manualFields.isNotEmpty ? ' (حقول يدوية: ${manualFields.join(', ')})' : ''}',
  );

  String importDiagWarningsHeader(int count) => _pick(
    zh: '样式/子集降级告警（$count 条）：',
    en: 'Style / subset downgrade warnings ($count):',
    ja: 'スタイル・サブセット縮退警告（$count 件）：',
    es: 'Avisos de degradación de estilo/subconjunto ($count):',
    ar: 'تنبيهات تبسيط النمط/المجموعة ($count):',
  );

  String get importDiagReadOnlyNotice => _pick(
    zh: '当前以只读预检模式运行（宿主未注入合入回调）；不修改工程且绝不烧录字幕。',
    en: 'Running in read-only preflight mode (no host merge callback); project untouched and captions never burned in.',
    ja: '読み取り専用プリフライトモードで動作中（ホスト統合コールバック未注入）。工程は変更せず焼込みも行いません。',
    es: 'En modo de preverificación de solo lectura (sin callback del host); proyecto sin cambios y sin quemado.',
    ar: 'يعمل بوضع الفحص للقراءة فقط (دون دمج بالمضيف)؛ المشروع غير معدل ولا يتم حرق الترجمة.',
  );

  // --- 2. CaptionSidecarImportMergeStrip ---
  String get mergeModeReplaceUnlocked => _pick(
    zh: '保留手改并替换未锁定',
    en: 'Preserve Manual & Replace Unlocked',
    ja: '手動保護・未ロック置換',
    es: 'Conservar manuales y reemplazar',
    ar: 'حفظ اليدوي واستبدال غير المقفل',
  );

  String get mergeModeAppendNonOverlapping => _pick(
    zh: '仅追加无重叠',
    en: 'Append Non-Overlapping Only',
    ja: '重複なしのみ追加',
    es: 'Solo añadir sin solapes',
    ar: 'إلحاق غير المتداخل فقط',
  );

  String get mergeModeStrictNonOverlapping => _pick(
    zh: '严格无重叠',
    en: 'Strict Non-Overlapping',
    ja: '厳格な重複禁止',
    es: 'Estricto sin solapes',
    ar: 'عدم تداخل صارم',
  );

  String get mergeStatusNone => _pick(
    zh: '状态：未生成预案',
    en: 'Status: No plan yet',
    ja: '状態：プラン未生成',
    es: 'Estado: Sin plan',
    ar: 'الحالة: لم يتم إنشاء خطة',
  );

  String get mergeStatusReady => _pick(
    zh: '状态：预案就绪',
    en: 'Status: Plan ready',
    ja: '状態：プラン準備完了',
    es: 'Estado: Plan listo',
    ar: 'الحالة: الخطة جاهزة',
  );

  String get mergeStatusBlocked => _pick(
    zh: '状态：预案已阻断',
    en: 'Status: Plan blocked',
    ja: '状態：プラン阻止',
    es: 'Estado: Plan bloqueado',
    ar: 'الحالة: الخطة محجوبة',
  );

  String get mergeTitle => _pick(
    zh: '字幕边车安全合并导入（行内预案）',
    en: 'Caption Sidecar Safe Merge Import (Inline Plan)',
    ja: '字幕サイドカー安全統合読込（インラインプラン）',
    es: 'Importación segura de subtítulos laterales (Plan en línea)',
    ar: 'دمج واستيراد آمن للترجمة الجانبية (خطة مضمنة)',
  );

  String get mergeHonestyBanner => _pick(
    zh: '字幕边车仅写入文档字幕轨，绝不烧录进 MP4 或预览帧；手改字段与锁定字幕轨受 fail-closed 保护。',
    en: 'Sidecar captions write to caption tracks only and are never burned into MP4 or preview frames; manual edits and locked tracks are fail-closed protected.',
    ja: 'サイドカー字幕は字幕トラックのみに書き込まれ MP4 やプレビューへ焼き込みません。手動編集とロックトラックは fail-closed で保護されます。',
    es: 'Los subtítulos laterales solo se escriben en pistas de subtítulos y nunca se queman en MP4 ni vista previa; ediciones manuales protegidas fail-closed.',
    ar: 'تُكتب الترجمة الجانبية في مسار الترجمة فقط ولا تُحرق في MP4 أو المعاينة؛ التعديلات اليدوية والمسارات المقفلة محمية بأمان.',
  );

  String get mergeInputHint => _pick(
    zh: '粘贴 SRT / WebVTT / ASS 边车内容…',
    en: 'Paste SRT / WebVTT / ASS sidecar content...',
    ja: 'SRT / WebVTT / ASS サイドカー内容を貼り付け...',
    es: 'Pega contenido lateral SRT / WebVTT / ASS...',
    ar: 'الصق محتوى الترجمة الجانبية SRT / WebVTT / ASS...',
  );

  String get mergeRunBtn => _pick(
    zh: '生成合并预案',
    en: 'Build Merge Plan',
    ja: '統合プランを生成',
    es: 'Generar plan de fusión',
    ar: 'إنشاء خطة الدمج',
  );

  String get mergeApplyBtn => _pick(
    zh: '确认合并至工程',
    en: 'Confirm Merge to Project',
    ja: '工程へ統合を確定',
    es: 'Confirmar fusión al proyecto',
    ar: 'تأكيد الدمج في المشروع',
  );

  String get mergeClearBtn => _pick(
    zh: '清空输入',
    en: 'Clear Input',
    ja: '入力をクリア',
    es: 'Limpiar entrada',
    ar: 'مسح الإدخال',
  );

  String get mergeCopyBtn => _pick(
    zh: '复制预案摘要',
    en: 'Copy Plan Summary',
    ja: 'プラン要約をコピー',
    es: 'Copiar resumen del plan',
    ar: 'نسخ ملخص الخطة',
  );

  String get mergeCopiedBadge => _pick(
    zh: '已复制合并预案摘要',
    en: 'Merge plan summary copied',
    ja: '統合プラン要約をコピー済み',
    es: 'Resumen del plan copiado',
    ar: 'تم نسخ ملخص خطة الدمج',
  );

  String get mergePlanSafe => _pick(
    zh: '可安全合并',
    en: 'Safe to merge',
    ja: '安全に統合可能',
    es: 'Seguro para fusionar',
    ar: 'آمن للدمج',
  );

  String get mergePlanBlocked => _pick(
    zh: '已阻断 fail-closed',
    en: 'Blocked fail-closed',
    ja: '阻止済み fail-closed',
    es: 'Bloqueado fail-closed',
    ar: 'محجوب بأمان (fail-closed)',
  );

  String mergeCountImported(int n) => _pick(
    zh: '新增 $n',
    en: 'Added $n',
    ja: '追加 $n',
    es: 'Añadidas $n',
    ar: 'مضافة $n',
  );

  String mergeCountPreserved(int n) => _pick(
    zh: '保留手改 $n',
    en: 'Manual Kept $n',
    ja: '手動保護 $n',
    es: 'Manuales $n',
    ar: 'يدوية محفوظة $n',
  );

  String mergeCountSkipped(int n) => _pick(
    zh: '跳过冲突 $n',
    en: 'Skipped $n',
    ja: '競合スキップ $n',
    es: 'Omitidas $n',
    ar: 'متجاوزة $n',
  );

  String mergeCountDropped(int n) => _pick(
    zh: '替换未锁定 $n',
    en: 'Replaced Unlocked $n',
    ja: '未ロック置換 $n',
    es: 'Reemplazadas $n',
    ar: 'مستبدلة $n',
  );

  String get mergeReadOnlyNotice => _pick(
    zh: '当前为只读预案模式（未接入宿主写回回调），已禁用「确认合并至工程」。',
    en: 'Read-only plan mode (no host write callback); "Confirm Merge to Project" is disabled.',
    ja: '読み取り専用プランモード（ホスト書戻し未接続）のため「工程へ統合を確定」は無効です。',
    es: 'Modo de plan de solo lectura (sin callback del host); "Confirmar fusión" desactivado.',
    ar: 'وضع خطة للقراءة فقط (دون حفظ للمضيف)؛ تم تعطيل «تأكيد الدمج في المشروع».',
  );

  String filterAllIssues(int n) => _pick(
    zh: '全部问题 ($n)',
    en: 'All Issues ($n)',
    ja: 'すべての問題 ($n)',
    es: 'Todos ($n)',
    ar: 'كل المشكلات ($n)',
  );

  String filterBlockingOnly(int n) => _pick(
    zh: '仅阻断 ($n)',
    en: 'Blocking ($n)',
    ja: 'ブロックのみ ($n)',
    es: 'Bloqueantes ($n)',
    ar: 'مانعة فقط ($n)',
  );

  String filterWarningsOnly(int n) => _pick(
    zh: '仅告警 ($n)',
    en: 'Warnings ($n)',
    ja: '警告のみ ($n)',
    es: 'Avisos ($n)',
    ar: 'تنبيهات فقط ($n)',
  );

  String get mergeFilterEmpty => _pick(
    zh: '当前筛选条件下无匹配阻断或合并告警。',
    en: 'No matching blocking issues or merge warnings under current filter.',
    ja: '現在のフィルター条件に一致するブロックや警告はありません。',
    es: 'No hay bloqueos ni avisos que coincidan con el filtro actual.',
    ar: 'لا توجد مشكلات مانعة أو تنبيهات مطابقة للتصفية الحالية.',
  );

  String get mergeWarningsTitle => _pick(
    zh: '合并告警',
    en: 'Merge Warnings',
    ja: '統合警告',
    es: 'Avisos de fusión',
    ar: 'تنبيهات الدمج',
  );

  String get mergeBlockingTitle => _pick(
    zh: '阻断原因（fail-closed）',
    en: 'Blocking Reasons (fail-closed)',
    ja: 'ブロック理由（fail-closed）',
    es: 'Motivos de bloqueo (fail-closed)',
    ar: 'أسباب المنع (fail-closed)',
  );

  // --- 3. CaptionSidecarRoundtripAuditStrip ---
  String get roundtripStatusBlocked => _pick(
    zh: '已阻断（不可导出）',
    en: 'Blocked (Not Exportable)',
    ja: 'ブロック済み（書き出し不可）',
    es: 'Bloqueado (No exportable)',
    ar: 'محجوب (غير قابل للتصدير)',
  );

  String get roundtripStatusExact => _pick(
    zh: '可导出（精确无损）',
    en: 'Exportable (Exact Match)',
    ja: '書き出し可能（完全一致）',
    es: 'Exportable (Exacto)',
    ar: 'قابل للتصدير (مطابق تماماً)',
  );

  String get roundtripStatusLossy => _pick(
    zh: '可导出（非无损）',
    en: 'Exportable (Non-Lossless)',
    ja: '書き出し可能（非可逆）',
    es: 'Exportable (Con pérdida)',
    ar: 'قابل للتصدير (غير تام)',
  );

  String get roundtripTitle => _pick(
    zh: '字幕边车往返保真度审计',
    en: 'Caption Sidecar Roundtrip Fidelity Audit',
    ja: '字幕サイドカー往復忠実度監査',
    es: 'Auditoría de fidelidad ida y vuelta de subtítulos',
    ar: 'تدقيق دقة الذهاب والإياب للترجمة الجانبية',
  );

  String get roundtripCopiedBadge => _pick(
    zh: '已复制往返审计摘要',
    en: 'Roundtrip audit summary copied',
    ja: '往復監査要約をコピー済み',
    es: 'Resumen de auditoría copiado',
    ar: 'تم نسخ ملخص تدقيق الذهاب والإياب',
  );

  String get roundtripRerunBtn => _pick(
    zh: '重新审计往返保真度',
    en: 'Rerun Roundtrip Audit',
    ja: '往復監査を再実行',
    es: 'Reejecutar auditoría',
    ar: 'إعادة تدقيق الذهاب والإياب',
  );

  String get roundtripCopyBtn => _pick(
    zh: '复制审计摘要',
    en: 'Copy Audit Summary',
    ja: '監査要約をコピー',
    es: 'Copiar resumen',
    ar: 'نسخ ملخص التدقيق',
  );

  String roundtripCueCount(int src, int rt) => _pick(
    zh: '条目：源 $src / 往返 $rt',
    en: 'Cues: Source $src / Roundtrip $rt',
    ja: '件数：元 $src / 往復 $rt',
    es: 'Líneas: Origen $src / Ida y vuelta $rt',
    ar: 'الأسطر: المصدر $src / بعد الإياب $rt',
  );

  String roundtripTextMatch(bool exact) => _pick(
    zh: '文本一致：${exact ? yesWord : noWord}',
    en: 'Text Match: ${exact ? yesWord : noWord}',
    ja: 'テキスト一致：${exact ? yesWord : noWord}',
    es: 'Texto igual: ${exact ? yesWord : noWord}',
    ar: 'تطابق النص: ${exact ? yesWord : noWord}',
  );

  String roundtripTimingMatch(bool exact) => _pick(
    zh: '时间码一致：${exact ? yesWord : noWord}',
    en: 'Timing Match: ${exact ? yesWord : noWord}',
    ja: 'タイムコード一致：${exact ? yesWord : noWord}',
    es: 'Tiempos iguales: ${exact ? yesWord : noWord}',
    ar: 'تطابق التوقيت: ${exact ? yesWord : noWord}',
  );

  String roundtripMaxDrift(String startMs, String endMs) => _pick(
    zh: '最大漂移：起 ${startMs}ms / 止 ${endMs}ms',
    en: 'Max Drift: Start ${startMs}ms / End ${endMs}ms',
    ja: '最大ドリフト：開始 ${startMs}ms / 終了 ${endMs}ms',
    es: 'Deriva máx.: Inicio ${startMs}ms / Fin ${endMs}ms',
    ar: 'أقصى انحراف: بداية ${startMs}ms / نهاية ${endMs}ms',
  );

  String get roundtripBlockingTitle => _pick(
    zh: '阻断项（fail-closed）',
    en: 'Blocking Issues (fail-closed)',
    ja: 'ブロック項目（fail-closed）',
    es: 'Bloqueos (fail-closed)',
    ar: 'العوائق (fail-closed)',
  );

  String roundtripDriftSectionTitle(int quantizedCount) => _pick(
    zh: '逐条往返漂移明细（量化受影响：$quantizedCount 条）',
    en: 'Per-Cue Roundtrip Drift (Quantized: $quantizedCount)',
    ja: '字幕別の往復ドリフト明細（量子化影響：$quantizedCount 件）',
    es: 'Deriva por subtítulo (Cuantizados: $quantizedCount)',
    ar: 'تفاصيل الانحراف لكل سطر (المتأثرة بالتكميم: $quantizedCount)',
  );

  String filterAllCount(int n) => _pick(
    zh: '全部 ($n)',
    en: 'All ($n)',
    ja: 'すべて ($n)',
    es: 'Todos ($n)',
    ar: 'الكل ($n)',
  );

  String roundtripFilterDrifted(int n) => _pick(
    zh: '仅漂移/差异 ($n)',
    en: 'Drifted / Diff ($n)',
    ja: 'ドリフト/差異のみ ($n)',
    es: 'Con deriva ($n)',
    ar: 'منحرف/مختلف فقط ($n)',
  );

  String roundtripFilterExact(int n) => _pick(
    zh: '精确无损 ($n)',
    en: 'Exact ($n)',
    ja: '完全一致 ($n)',
    es: 'Exactos ($n)',
    ar: 'مطابق تماماً ($n)',
  );

  String get roundtripFilterEmpty => _pick(
    zh: '当前筛选条件下无匹配字幕条目。',
    en: 'No matching caption cues under current filter.',
    ja: '現在のフィルター条件に一致する字幕はありません。',
    es: 'No hay subtítulos que coincidan con el filtro actual.',
    ar: 'لا توجد أسطر ترجمة مطابقة للتصفية الحالية.',
  );

  String roundtripCueRowHeader({
    required String cueId,
    required bool textExact,
    required bool timingExact,
  }) => _pick(
    zh: '$cueId · 文本${textExact ? '一致' : '差异'} · 时间${timingExact ? '一致' : '量化漂移'}',
    en: '$cueId · Text ${textExact ? 'Exact' : 'Diff'} · Timing ${timingExact ? 'Exact' : 'Quantized Drift'}',
    ja: '$cueId · テキスト${textExact ? '一致' : '差異'} · 時間${timingExact ? '一致' : '量子化ドリフト'}',
    es: '$cueId · Texto ${textExact ? 'Exacto' : 'Dif.'} · Tiempo ${timingExact ? 'Exacto' : 'Deriva'}',
    ar: '$cueId · النص ${textExact ? 'مطابق' : 'مختلف'} · التوقيت ${timingExact ? 'مطابق' : 'انحراف تكميم'}',
  );

  String roundtripCueRowDrift(String startMs, String endMs) => _pick(
    zh: '起 ${startMs}ms / 止 ${endMs}ms',
    en: 'Start ${startMs}ms / End ${endMs}ms',
    ja: '開始 ${startMs}ms / 終了 ${endMs}ms',
    es: 'Inicio ${startMs}ms / Fin ${endMs}ms',
    ar: 'بداية ${startMs}ms / نهاية ${endMs}ms',
  );

  String roundtripWarningsHeader(int exportCount, int importCount) => _pick(
    zh: '边车告警（导出 $exportCount / 导入 $importCount）',
    en: 'Sidecar Warnings (Export $exportCount / Import $importCount)',
    ja: 'サイドカー警告（書き出し $exportCount / 読込 $importCount）',
    es: 'Avisos laterales (Exportar $exportCount / Importar $importCount)',
    ar: 'تنبيهات جانبية (تصدير $exportCount / استيراد $importCount)',
  );

  String get roundtripHonestyNotice => _pick(
    zh: '仅审计独立字幕边车往返，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。',
    en: 'Audits standalone sidecar roundtrip only; never burns captions into MP4 or preview frames, and never claims arbitrary ASS lossless roundtrip.',
    ja: '独立サイドカー往復のみを監査します。MP4 やプレビューへの焼込みや任意 ASS 可逆往復は主張しません。',
    es: 'Solo audita ida y vuelta lateral; nunca quema subtítulos en MP4 ni vista previa ni afirma ASS sin pérdida arbitrario.',
    ar: 'يدقق ذهاب وإياب الترجمة الجانبية فقط؛ لا يحرق الترجمة في MP4 أو المعاينة ولا يدعي حفظ ASS بلا فقدان.',
  );

  // --- 4. CaptionBilingualSidecarAuditStrip ---
  String get bilingualStackSecondaryBelow => _pick(
    zh: '主上副下',
    en: 'Primary Over Secondary',
    ja: '主上・副下',
    es: 'Principal arriba',
    ar: 'الأساسي أعلى والثانوي أسفل',
  );

  String get bilingualStackPrimaryBelow => _pick(
    zh: '副上主下',
    en: 'Secondary Over Primary',
    ja: '副上・主下',
    es: 'Secundario arriba',
    ar: 'الثانوي أعلى والأساسي أسفل',
  );

  String get bilingualStatusExact => _pick(
    zh: '可导出（无损）',
    en: 'Exportable (Exact)',
    ja: '書き出し可能（完全一致）',
    es: 'Exportable (Exacto)',
    ar: 'قابل للتصدير (دقيق)',
  );

  String get bilingualStatusLossy => _pick(
    zh: '可导出（有损/降级）',
    en: 'Exportable (Lossy / Downgraded)',
    ja: '書き出し可能（非可逆/縮退）',
    es: 'Exportable (Con degradación)',
    ar: 'قابل للتصدير (مبسّط)',
  );

  String get bilingualTitle => _pick(
    zh: '双语字幕边车预检与字形/安全区/往返审计',
    en: 'Bilingual Caption Sidecar Preflight & Glyph / Safe-Area / Roundtrip Audit',
    ja: 'バイリンガル字幕サイドカー・グリフ/安全領域/往復監査',
    es: 'Preverificación bilingüe y auditoría de glifos / área segura / ida y vuelta',
    ar: 'فحص الترجمة الجانبية ثنائية اللغة وتدقيق الخط والمنطقة الآمنة والإياب',
  );

  String get bilingualCopiedBadge => _pick(
    zh: '已复制双语审计摘要',
    en: 'Bilingual audit summary copied',
    ja: 'バイリンガル監査要約をコピー済み',
    es: 'Resumen bilingüe copiado',
    ar: 'تم نسخ ملخص التدقيق ثنائي اللغة',
  );

  String get bilingualRerunBtn => _pick(
    zh: '重新审计双语边车',
    en: 'Rerun Bilingual Audit',
    ja: 'バイリンガル監査を再実行',
    es: 'Reejecutar auditoría bilingüe',
    ar: 'إعادة التدقيق ثنائي اللغة',
  );

  String get bilingualCopyBtn => _pick(
    zh: '复制双语审计摘要',
    en: 'Copy Bilingual Summary',
    ja: 'バイリンガル要約をコピー',
    es: 'Copiar resumen bilingüe',
    ar: 'نسخ ملخص ثنائي اللغة',
  );

  String get bilingualBadgeRtl => _pick(
    zh: '含 RTL 双向脚本',
    en: 'Contains RTL Script',
    ja: 'RTL 双方向文字あり',
    es: 'Incluye escritura RTL',
    ar: 'يتضمن نص RTL',
  );

  String get bilingualBadgeEmoji => _pick(
    zh: '含 Emoji 字形',
    en: 'Contains Emoji Glyphs',
    ja: 'Emoji グリフあり',
    es: 'Incluye glifos Emoji',
    ar: 'يتضمن رموز Emoji',
  );

  String get bilingualBadgeFallback => _pick(
    zh: 'ASS 字体已回退',
    en: 'ASS Font Fallback Used',
    ja: 'ASS フォントフォールバック適用',
    es: 'Fuente ASS con respaldo',
    ar: 'تم استخدام خط ASS بديل',
  );

  String get bilingualMetricRoundtripCount => _pick(
    zh: '往返条数',
    en: 'Roundtrip Cues',
    ja: '往復件数',
    es: 'Líneas ida/vuelta',
    ar: 'أسطر الإياب',
  );

  String get bilingualMetricPrimaryScripts => _pick(
    zh: '主轨脚本',
    en: 'Primary Scripts',
    ja: '主トラック文字種',
    es: 'Escritura principal',
    ar: 'خطوط المسار الأساسي',
  );

  String get bilingualMetricSecondaryScripts => _pick(
    zh: '副轨脚本',
    en: 'Secondary Scripts',
    ja: '副トラック文字種',
    es: 'Escritura secundaria',
    ar: 'خطوط المسار الثانوي',
  );

  String get bilingualMetricCombinedScripts => _pick(
    zh: '合并脚本',
    en: 'Combined Scripts',
    ja: '統合文字種',
    es: 'Escrituras combinadas',
    ar: 'الخطوط المدمجة',
  );

  String get bilingualMetricMissingScripts => _pick(
    zh: '缺失脚本',
    en: 'Missing Scripts',
    ja: '不足文字種',
    es: 'Escrituras faltantes',
    ar: 'الخطوط المفقودة',
  );

  String get bilingualMetricAssFont => _pick(
    zh: 'ASS 选用字体',
    en: 'Resolved ASS Font',
    ja: 'ASS 採用フォント',
    es: 'Fuente ASS resuelta',
    ar: 'خط ASS المختار',
  );

  String get bilingualMetricAssFontNa => _pick(
    zh: '未解析/不适用',
    en: 'Unresolved / N/A',
    ja: '未解決/該当なし',
    es: 'No resuelta / N/D',
    ar: 'غير محدد/غير منطبق',
  );

  String get bilingualMetricSafeArea => _pick(
    zh: '安全区布局',
    en: 'Safe-Area Layout',
    ja: '安全領域レイアウト',
    es: 'Área segura',
    ar: 'تخطيط المنطقة الآمنة',
  );

  String get bilingualSafeAreaUnchecked => _pick(
    zh: '未校验',
    en: 'Unchecked',
    ja: '未検証',
    es: 'Sin verificar',
    ar: 'غير مفحوص',
  );

  String bilingualSafeAreaValue(bool compressed, bool clamped) => _pick(
    zh: '压缩:$compressed / 下限钳制:$clamped',
    en: 'Compressed:$compressed / Clamped:$clamped',
    ja: '圧縮:$compressed / 下限クランプ:$clamped',
    es: 'Comprimido:$compressed / Limitado:$clamped',
    ar: 'مضغوط:$compressed / مقيد:$clamped',
  );

  String get bilingualMetricMatch => _pick(
    zh: '文本/时码匹配',
    en: 'Text / Timing Match',
    ja: 'テキスト/時間一致',
    es: 'Coincidencia texto/tiempo',
    ar: 'تطابق النص/التوقيت',
  );

  String bilingualMatchValue(bool textExact, bool timingExact) => _pick(
    zh: '文本:$textExact / 时码:$timingExact',
    en: 'Text:$textExact / Timing:$timingExact',
    ja: 'テキスト:$textExact / 時間:$timingExact',
    es: 'Texto:$textExact / Tiempo:$timingExact',
    ar: 'النص:$textExact / التوقيت:$timingExact',
  );

  String get bilingualMetricMaxDrift => _pick(
    zh: '最大起止漂移',
    en: 'Max Start/End Drift',
    ja: '最大開始/終了ドリフト',
    es: 'Deriva máx. inicio/fin',
    ar: 'أقصى انحراف بداية/نهاية',
  );

  String bilingualDriftValue(String startMs, String endMs) => _pick(
    zh: '起 ${startMs}ms · 止 ${endMs}ms',
    en: 'Start ${startMs}ms · End ${endMs}ms',
    ja: '開始 ${startMs}ms · 終了 ${endMs}ms',
    es: 'Inicio ${startMs}ms · Fin ${endMs}ms',
    ar: 'بداية ${startMs}ms · نهاية ${endMs}ms',
  );

  String get bilingualMetricQuantized => _pick(
    zh: '量化受影响条',
    en: 'Quantized Cues',
    ja: '量子化影響件数',
    es: 'Líneas cuantizadas',
    ar: 'الأسطر المتأثرة بالتكميم',
  );

  String get bilingualEmptyBlocking => _pick(
    zh: '当前筛选下无 Fail-Closed 阻断项。',
    en: 'No fail-closed blocking issues under current filter.',
    ja: '現在のフィルターに Fail-Closed ブロック項目はありません。',
    es: 'No hay bloqueos fail-closed con el filtro actual.',
    ar: 'لا توجد عوائق مانعة ضمن التصفية الحالية.',
  );

  String get bilingualEmptyWarnings => _pick(
    zh: '当前筛选下无导出/导入告警。',
    en: 'No export/import warnings under current filter.',
    ja: '現在のフィルターに書き出し/読込警告はありません。',
    es: 'No hay avisos de exportación/importación con el filtro actual.',
    ar: 'لا توجد تنبيهات تصدير/استيراد ضمن التصفية الحالية.',
  );

  String get bilingualEmptyAll => _pick(
    zh: '当前双语边车审计无阻断或告警项。',
    en: 'No blocking issues or warnings in current bilingual sidecar audit.',
    ja: '現在のバイリンガルサイドカー監査にブロックや警告はありません。',
    es: 'Sin bloqueos ni avisos en la auditoría bilingüe actual.',
    ar: 'لا توجد عوائق أو تنبيهات في تدقيق الترجمة ثنائية اللغة.',
  );

  String get bilingualBlockingTitle => _pick(
    zh: 'Fail-Closed 阻断项',
    en: 'Fail-Closed Blocking Issues',
    ja: 'Fail-Closed ブロック項目',
    es: 'Bloqueos Fail-Closed',
    ar: 'العوائق المانعة (Fail-Closed)',
  );

  String bilingualWarningsTitle(int exportCount, int importCount) => _pick(
    zh: '导出/导入告警（导出 $exportCount · 导入 $importCount）',
    en: 'Export / Import Warnings (Export $exportCount · Import $importCount)',
    ja: '書き出し/読込警告（書き出し $exportCount · 読込 $importCount）',
    es: 'Avisos exportar/importar (Exportar $exportCount · Importar $importCount)',
    ar: 'تنبيهات التصدير/الاستيراد (تصدير $exportCount · استيراد $importCount)',
  );

  String get bilingualHonestyNotice => _pick(
    zh: '仅审计双语独立字幕边车，绝不烧录字幕进 MP4 或预览帧，也不宣称任意 ASS 无损往返。',
    en: 'Audits standalone bilingual sidecars only; never burns captions into MP4 or preview frames, and never claims arbitrary ASS lossless roundtrip.',
    ja: 'バイリンガル独立サイドカーのみを監査します。MP4 やプレビュー焼込みや任意 ASS 可逆往復は主張しません。',
    es: 'Solo audita archivos laterales bilingües; nunca quema subtítulos en MP4 ni vista previa ni afirma ASS sin pérdida.',
    ar: 'يدقق الترجمة الجانبية ثنائية اللغة فقط؛ لا يحرق الترجمة في MP4 أو المعاينة ولا يدعي حفظ ASS بلا فقدان.',
  );

  // --- 5. CaptionAsrFieldMergeStrip ---
  String get asrStatusValidationFailed => _pick(
    zh: '校验失败（Fail-Closed）',
    en: 'Validation Failed (Fail-Closed)',
    ja: '検証失敗（Fail-Closed）',
    es: 'Error de validación (Fail-Closed)',
    ar: 'فشل التحقق (Fail-Closed)',
  );

  String get asrStatusBlocked => _pick(
    zh: '存在阻断（未放行）',
    en: 'Blocked (Not Admitted)',
    ja: 'ブロックあり（未承認）',
    es: 'Bloqueado (No admitido)',
    ar: 'محجوب (غير مقبول)',
  );

  String get asrStatusReadyProtectedBlocked => _pick(
    zh: '就绪（手改受保护 · 已拦截覆盖）',
    en: 'Ready (Manual Protected · Overrides Blocked)',
    ja: '準備完了（手動保護・上書き阻止済み）',
    es: 'Listo (Manual protegido · Sobrescrituras bloqueadas)',
    ar: 'جاهز (التعديل اليدوي محمي · تم منع الكتابة فوقه)',
  );

  String get asrStatusReadyProtected => _pick(
    zh: '就绪（手改受保护）',
    en: 'Ready (Manual Protected)',
    ja: '準備完了（手動保護）',
    es: 'Listo (Manual protegido)',
    ar: 'جاهز (التعديل اليدوي محمي)',
  );

  String get asrStatusReadyEmpty => _pick(
    zh: '就绪（空载无字幕）',
    en: 'Ready (Empty Track)',
    ja: '準備完了（字幕なし）',
    es: 'Listo (Sin subtítulos)',
    ar: 'جاهز (مسار فارغ)',
  );

  String get asrErrorTitle => _pick(
    zh: '字幕 ASR 字段级手改保护 · 输入校验失败（Fail-Closed）',
    en: 'Caption ASR Manual-Edit Protection · Input Validation Failed (Fail-Closed)',
    ja: '字幕 ASR 手動編集保護 · 入力検証失敗（Fail-Closed）',
    es: 'Protección manual ASR · Error de validación de entrada (Fail-Closed)',
    ar: 'حماية التعديل اليدوي من ASR · فشل التحقق من الإدخال (Fail-Closed)',
  );

  String get asrUnknownValidationError => _pick(
    zh: '未知校验错误',
    en: 'Unknown validation error',
    ja: '不明な検証エラー',
    es: 'Error de validación desconocido',
    ar: 'خطأ تحقق غير معروف',
  );

  String get asrTitle => _pick(
    zh: '字幕 ASR 重跑手改保护（studio.captionAsrFieldMergePlan.v1）',
    en: 'Caption ASR Rerun Manual-Edit Protection (studio.captionAsrFieldMergePlan.v1)',
    ja: '字幕 ASR 再実行・手動編集保護（studio.captionAsrFieldMergePlan.v1）',
    es: 'Protección de ediciones manuales al reejecutar ASR (studio.captionAsrFieldMergePlan.v1)',
    ar: 'حماية التعديلات اليدوية عند إعادة تشغيل ASR (studio.captionAsrFieldMergePlan.v1)',
  );

  String asrMetricProtected(int n) => _pick(
    zh: '受保护手改字段：$n',
    en: 'Protected Manual Fields: $n',
    ja: '保護済み手動フィールド：$n',
    es: 'Campos manuales protegidos: $n',
    ar: 'حقول يدوية محمية: $n',
  );

  String asrMetricApplied(int n) => _pick(
    zh: '应用 ASR 字段：$n',
    en: 'Applied ASR Fields: $n',
    ja: '適用 ASR フィールド：$n',
    es: 'Campos ASR aplicados: $n',
    ar: 'حقول ASR المطبقة: $n',
  );

  String asrMetricBlockedOverride(int n) => _pick(
    zh: '拦截覆盖：$n',
    en: 'Blocked Overrides: $n',
    ja: '上書き阻止：$n',
    es: 'Sobrescrituras bloqueadas: $n',
    ar: 'الكتابة الممنوعة: $n',
  );

  String asrMetricOverlapPairs(int n) => _pick(
    zh: '重叠冲突对：$n',
    en: 'Overlap Pairs: $n',
    ja: '重複競合ペア：$n',
    es: 'Pares con solape: $n',
    ar: 'أزواج التداخل: $n',
  );

  String asrHonestyNeverOverwrite(bool v) => _pick(
    zh: 'ASR 绝不覆盖手改 ($v)',
    en: 'ASR Never Overwrites Manual ($v)',
    ja: 'ASR は手動編集を上書きしない ($v)',
    es: 'ASR nunca sobrescribe manuales ($v)',
    ar: 'ASR لا يكتب فوق اليدوي ($v)',
  );

  String asrHonestyNeverBurnIn(bool v) => _pick(
    zh: '绝不烧录字幕 ($v)',
    en: 'Never Burns In Captions ($v)',
    ja: '字幕焼込みなし ($v)',
    es: 'Nunca quema subtítulos ($v)',
    ar: 'لا يحرق الترجمة أبداً ($v)',
  );

  String asrHonestyAssLossless(bool v) => _pick(
    zh: '不宣称任意 ASS 无损 ($v)',
    en: 'No Arbitrary ASS Lossless Claim ($v)',
    ja: '任意 ASS 可逆を主張しない ($v)',
    es: 'Sin promesa de ASS sin pérdida ($v)',
    ar: 'لا يدعي حفظ ASS بلا فقدان ($v)',
  );

  String asrHonestyLinuxOnly(bool v) => _pick(
    zh: '仅云端 Linux 验证 ($v)',
    en: 'Cloud Linux Verified Only ($v)',
    ja: 'クラウド Linux 検証のみ ($v)',
    es: 'Solo verificado en Linux ($v)',
    ar: 'تم التحقق على Linux السحابي فقط ($v)',
  );

  String get asrPolicyAllowRemove => _pick(
    zh: '策略：允许移除缺失的未保护 ASR 句（手改句仍严格拦截删除）',
    en: 'Policy: Allow removing missing unprotected ASR cues (manual cues still strictly protected)',
    ja: '方針：欠落した未保護 ASR 句の削除を許可（手動句は厳格保護）',
    es: 'Política: Permitir quitar líneas ASR sin protección ausentes (manuales protegidas)',
    ar: 'السياسة: السماح بإزالة أسطر ASR غير المحمية المفقودة (الأسطر اليدوية محمية بالكامل)',
  );

  String get asrPolicyKeepMissing => _pick(
    zh: '策略：保留缺失的未保护 ASR 句（点此切换为允许移除）',
    en: 'Policy: Keep missing unprotected ASR cues (tap to allow removal)',
    ja: '方針：欠落した未保護 ASR 句を保持（タップで削除許可に切替）',
    es: 'Política: Conservar líneas ASR sin protección ausentes (toca para permitir quitar)',
    ar: 'السياسة: الاحتفاظ بأسطر ASR غير المحمية المفقودة (اضغط للسماح بالإزالة)',
  );

  String get asrCopyBtn => _pick(
    zh: '复制合并摘要',
    en: 'Copy Merge Summary',
    ja: '統合要約をコピー',
    es: 'Copiar resumen',
    ar: 'نسخ ملخص الدمج',
  );

  String get asrCopiedBadge => _pick(
    zh: '已复制确定性合并摘要',
    en: 'Deterministic merge summary copied',
    ja: '決定論的統合要約をコピー済み',
    es: 'Resumen determinista copiado',
    ar: 'تم نسخ ملخص الدمج الحتمي',
  );

  String asrFilterProtected(int n) => _pick(
    zh: '手改保护/拦截 ($n)',
    en: 'Manual Protected / Blocked ($n)',
    ja: '手動保護/阻止 ($n)',
    es: 'Protegidas / Bloqueadas ($n)',
    ar: 'يدوية محمية/محجوبة ($n)',
  );

  String asrFilterApplied(int n) => _pick(
    zh: '仅 ASR 更新 ($n)',
    en: 'ASR Updates Only ($n)',
    ja: 'ASR 更新のみ ($n)',
    es: 'Solo actualizaciones ASR ($n)',
    ar: 'تحديثات ASR فقط ($n)',
  );

  String asrBlockedDeleteBanner(String ids) => _pick(
    zh: '拦截手改删除：$ids',
    en: 'Blocked manual delete: $ids',
    ja: '手動削除を阻止：$ids',
    es: 'Eliminación manual bloqueada: $ids',
    ar: 'تم منع حذف التعديل اليدوي: $ids',
  );

  String asrBlockingBanner(String issues) => _pick(
    zh: '阻断项：$issues',
    en: 'Blocking: $issues',
    ja: 'ブロック項目：$issues',
    es: 'Bloqueos: $issues',
    ar: 'العوائق: $issues',
  );

  String get asrFilterEmpty => _pick(
    zh: '当前筛选条件下无匹配字幕决策',
    en: 'No matching caption decisions under current filter',
    ja: '現在のフィルターに一致する字幕判定はありません',
    es: 'No hay decisiones de subtítulos que coincidan con el filtro',
    ar: 'لا توجد قرارات ترجمة مطابقة للتصفية الحالية',
  );

  String asrDecisionDetail({
    required List<String> preserved,
    required List<String> applied,
    required List<String> blocked,
  }) => _pick(
    zh: '保留手改: ${preserved.isEmpty ? noneWord : preserved.join(', ')} · '
        '应用 ASR: ${applied.isEmpty ? noneWord : applied.join(', ')} · '
        '拦截覆盖: ${blocked.isEmpty ? noneWord : blocked.join(', ')}',
    en: 'Manual Kept: ${preserved.isEmpty ? noneWord : preserved.join(', ')} · '
        'ASR Applied: ${applied.isEmpty ? noneWord : applied.join(', ')} · '
        'Overrides Blocked: ${blocked.isEmpty ? noneWord : blocked.join(', ')}',
    ja: '手動保護: ${preserved.isEmpty ? noneWord : preserved.join(', ')} · '
        'ASR 適用: ${applied.isEmpty ? noneWord : applied.join(', ')} · '
        '上書き阻止: ${blocked.isEmpty ? noneWord : blocked.join(', ')}',
    es: 'Manuales: ${preserved.isEmpty ? noneWord : preserved.join(', ')} · '
        'ASR aplicado: ${applied.isEmpty ? noneWord : applied.join(', ')} · '
        'Bloqueadas: ${blocked.isEmpty ? noneWord : blocked.join(', ')}',
    ar: 'يدوي محفوظ: ${preserved.isEmpty ? noneWord : preserved.join(', ')} · '
        'ASR مطبق: ${applied.isEmpty ? noneWord : applied.join(', ')} · '
        'كتابة ممنوعة: ${blocked.isEmpty ? noneWord : blocked.join(', ')}',
  );
}
