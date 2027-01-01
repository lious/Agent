/// Slice C51 (2027-01-01): 5-locale (`zhHans`/`en`/`ja`/`es`/`ar`) + Arabic RTL
/// strongly-typed localization table for [CaptionBatchDiagnosticsPanel] and
/// [ProTimelineEditor].
///
/// Web-safe pure Dart/Flutter helper with zero host I/O or reflection.
/// Defaults to Simplified Chinese
/// when [WorkbenchLocaleScope] is absent.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

/// Stable action identifiers for [ProTimelineEditor] clip context menu.
abstract final class ProTimelineClipMenuAction {
  static const String split = 'split';
  static const String duplicate = 'duplicate';
  static const String mute = 'mute';
  static const String liftDelete = 'lift_delete';
  static const String extractDelete = 'extract_delete';
  static const String gainUp3Db = 'gain_up_3db';
  static const String gainDown3Db = 'gain_down_3db';

  static const List<String> all = <String>[
    split,
    duplicate,
    mute,
    liftDelete,
    extractDelete,
    gainUp3Db,
    gainDown3Db,
  ];
}

/// Resolves the active [StudioUiLocale] from [WorkbenchLocaleScope], defaulting
/// to [StudioUiLocale.zhHans] when no scope is mounted.
StudioUiLocale resolveC51Locale(BuildContext context) {
  return WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
}

/// Strongly-typed 5-locale helper for Slice C51 (`CaptionBatchDiagnosticsPanel`
/// and `ProTimelineEditor`).
final class CaptionBatchProTimelineStrings {
  const CaptionBatchProTimelineStrings(this.locale);

  final StudioUiLocale locale;

  static CaptionBatchProTimelineStrings of(BuildContext context) {
    return CaptionBatchProTimelineStrings(resolveC51Locale(context));
  }

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) {
    return switch (locale) {
      StudioUiLocale.zhHans => zh,
      StudioUiLocale.en => en,
      StudioUiLocale.ja => ja,
      StudioUiLocale.es => es,
      StudioUiLocale.ar => ar,
    };
  }

  // ── CaptionSidecarPreviewMode & CaptionBatchCueFilter ──────────────────────

  String previewModeLabel(String modeKey) {
    return switch (modeKey) {
      'srt' => 'SRT',
      'vtt' => 'VTT',
      'assStatic' => _pick(
        zh: 'ASS 静态',
        en: 'ASS Static',
        ja: 'ASS 静的',
        es: 'ASS estático',
        ar: 'ASS ثابت',
      ),
      'assAnimated' => _pick(
        zh: 'ASS 动效',
        en: 'ASS Motion',
        ja: 'ASS モーション',
        es: 'ASS animado',
        ar: 'ASS متحرك',
      ),
      _ => modeKey,
    };
  }

  String cueFilterLabel(String filterKey) {
    return switch (filterKey) {
      'all' => _pick(zh: '全部', en: 'All', ja: 'すべて', es: 'Todos', ar: 'الكل'),
      'manual' => _pick(
        zh: '已手改',
        en: 'Manual',
        ja: '手動編集済み',
        es: 'Editados',
        ar: 'معدّل يدوياً',
      ),
      'unlocked' => _pick(
        zh: '未手改',
        en: 'Unlocked',
        ja: '未編集',
        es: 'Sin bloquear',
        ar: 'غير مقفل',
      ),
      'overlaps' => _pick(
        zh: '重叠',
        en: 'Overlaps',
        ja: '重複',
        es: 'Solapados',
        ar: 'متداخل',
      ),
      _ => filterKey,
    };
  }

  // ── Pure caption edit planner messages ─────────────────────────────────────

  String get defaultNewCueText => _pick(
    zh: '新字幕',
    en: 'New caption',
    ja: '新しい字幕',
    es: 'Nuevo subtítulo',
    ar: 'ترجمة جديدة',
  );

  String get simulatedAsrText => _pick(
    zh: 'ASR 自动识别文本',
    en: 'ASR auto-recognized text',
    ja: 'ASR 自動認識テキスト',
    es: 'Texto reconocido por ASR',
    ar: 'نص تلقائي من ASR',
  );

  String splitTargetNotFound(String targetId) => _pick(
    zh: '未找到待拆分字幕条目（$targetId）',
    en: 'Caption cue to split not found ($targetId)',
    ja: '分割対象の字幕が見つかりません（$targetId）',
    es: 'No se encontró el subtítulo para dividir ($targetId)',
    ar: 'لم يتم العثور على الترجمة للتقسيم ($targetId)',
  );

  String get splitDurationTooShort => _pick(
    zh: '字幕时长不足，无法拆分',
    en: 'Caption duration is too short to split',
    ja: '字幕の長さが短すぎて分割できません',
    es: 'La duración del subtítulo es demasiado corta para dividir',
    ar: 'مدة الترجمة قصيرة جداً للتقسيم',
  );

  String get splitPointOutOfRange => _pick(
    zh: '拆分点不在字幕有效时间范围内',
    en: 'Split point is outside the caption time range',
    ja: '分割点が字幕の有効時間範囲外です',
    es: 'El punto de división está fuera del rango del subtítulo',
    ar: 'نقطة التقسيم خارج النطاق الزمني للترجمة',
  );

  String get splitSingleGrapheme => _pick(
    zh: '当前字幕仅含 1 个字素，无法继续拆分',
    en: 'Caption contains only 1 grapheme and cannot be split further',
    ja: '現在の字幕は 1 文字のみのため分割できません',
    es: 'El subtítulo solo tiene 1 carácter y no puede dividirse',
    ar: 'تحتوي الترجمة على حرف واحد فقط ولا يمكن تقسيمها',
  );

  String mergeTargetNotFound(String targetId) => _pick(
    zh: '未找到待合并字幕条目（$targetId）',
    en: 'Caption cue to merge not found ($targetId)',
    ja: '結合対象の字幕が見つかりません（$targetId）',
    es: 'No se encontró el subtítulo para combinar ($targetId)',
    ar: 'لم يتم العثور على الترجمة للدمج ($targetId)',
  );

  String get mergeLastCue => _pick(
    zh: '当前字幕已是最后一条，无可合并的下一条字幕',
    en: 'Selected caption is the last cue; no next cue to merge',
    ja: '最後の字幕のため、結合できる次の字幕がありません',
    es: 'Es el último subtítulo; no hay siguiente para combinar',
    ar: 'هذه هي الترجمة الأخيرة ولا توجد ترجمة تالية للدمج',
  );

  String get mergeInvalidDuration => _pick(
    zh: '合并后字幕时长无效',
    en: 'Merged caption duration is invalid',
    ja: '結合後の字幕時間が無効です',
    es: 'La duración del subtítulo combinado no es válida',
    ar: 'مدة الترجمة المدمجة غير صالحة',
  );

  String get mergeExceedsMaxLength => _pick(
    zh: '合并后字幕超过 4096 字符上限，已拦截合并',
    en: 'Merged caption exceeds the 4096-character limit; merge blocked',
    ja: '結合後の字幕が 4096 文字上限を超えるため中断しました',
    es: 'El subtítulo combinado supera el límite de 4096 caracteres; combinación bloqueada',
    ar: 'تتجاوز الترجمة المدمجة حد 4096 حرفاً؛ تم منع الدمج',
  );

  String insertPlayheadInsideExisting(String existingId) => _pick(
    zh: '播放头位于已有字幕（$existingId）区间内，请先移动播放头或使用拆分',
    en: 'Playhead is inside existing caption ($existingId); move playhead or use Split',
    ja: '再生ヘッドが既存字幕（$existingId）内にあります。移動するか分割を使用してください',
    es: 'El cabezal está dentro del subtítulo ($existingId); muévelo o usa Dividir',
    ar: 'مؤشر التشغيل داخل ترجمة موجودة ($existingId)؛ حرّك المؤشر أو استخدم التقسيم',
  );

  String get insertNoAvailableGap => _pick(
    zh: '播放头位置无可用时间间隙，无法新增字幕',
    en: 'No available time gap at the playhead to insert a caption',
    ja: '再生ヘッド位置に空き時間がないため字幕を追加できません',
    es: 'No hay espacio temporal disponible en el cabezal para añadir subtítulo',
    ar: 'لا توجد فجوة زمنية متاحة عند مؤشر التشغيل لإضافة ترجمة',
  );

  String deleteTargetNotFound(String targetId) => _pick(
    zh: '未找到待删除字幕条目（$targetId）',
    en: 'Caption cue to delete not found ($targetId)',
    ja: '削除対象の字幕が見つかりません（$targetId）',
    es: 'No se encontró el subtítulo para eliminar ($targetId)',
    ar: 'لم يتم العثور على الترجمة للحذف ($targetId)',
  );

  String overlapSameStartBlocked(String currentId, String nextId) => _pick(
    zh: '无法自动消除重叠：条目 $currentId 与 $nextId 起点相同，请先手动调整时码',
    en: 'Cannot auto-fix overlap: cues $currentId and $nextId share the same start time; adjust timecodes manually',
    ja: '重複を自動解消できません：$currentId と $nextId の開始時刻が同じです。手動で調整してください',
    es: 'No se puede corregir el solapamiento automáticamente: $currentId y $nextId tienen el mismo inicio',
    ar: 'تعذر إصلاح التداخل تلقائياً: للعنصرين $currentId و $nextId نفس وقت البداية',
  );

  // ── CaptionBatchDiagnosticsPanel status messages ───────────────────────────

  String savedManualEdit(String targetId) => _pick(
    zh: '已保存字幕手改（$targetId）',
    en: 'Saved manual caption edit ($targetId)',
    ja: '字幕の手動編集を保存しました（$targetId）',
    es: 'Edición manual guardada ($targetId)',
    ar: 'تم حفظ التعديل اليدوي للترجمة ($targetId)',
  );

  String asrUpdatedUnlocked(String targetId) => _pick(
    zh: 'ASR 自动重跑已更新未手改条目（$targetId）',
    en: 'ASR rerun updated unlocked cue ($targetId)',
    ja: 'ASR 再実行で未編集の字幕を更新しました（$targetId）',
    es: 'La re-ejecución de ASR actualizó el subtítulo sin bloquear ($targetId)',
    ar: 'تم تحديث الترجمة غير المقفلة بإعادة تشغيل ASR ($targetId)',
  );

  String asrProtectedManual(String code) => _pick(
    zh: '$code: 已保护手改字幕，拒绝 ASR 覆盖',
    en: '$code: Protected manual edit; ASR overwrite rejected',
    ja: '$code: 手動編集を保護し、ASR 上書きを拒否しました',
    es: '$code: Edición manual protegida; sobrescritura de ASR rechazada',
    ar: '$code: تمت حماية التعديل اليدوي ورُفض الاستبدال بواسطة ASR',
  );

  String get undoneOneStep => _pick(
    zh: '已撤销一步',
    en: 'Undid one step',
    ja: '1 ステップ元に戻しました',
    es: 'Se deshizo un paso',
    ar: 'تم التراجع خطوة واحدة',
  );

  String get redoneOneStep => _pick(
    zh: '已重做一步',
    en: 'Redid one step',
    ja: '1 ステップやり直しました',
    es: 'Se rehizo un paso',
    ar: 'تمت الإعادة خطوة واحدة',
  );

  String get enterFindKeyword => _pick(
    zh: '请输入要查找的字幕关键词',
    en: 'Enter a caption keyword to find',
    ja: '検索する字幕キーワードを入力してください',
    es: 'Introduce una palabra clave de subtítulo para buscar',
    ar: 'أدخل كلمة مفتاحية للبحث في الترجمة',
  );

  String findNoMatch(String query) => _pick(
    zh: '未找到匹配的字幕内容：「$query」',
    en: 'No matching captions found: "$query"',
    ja: '一致する字幕が見つかりません：「$query」',
    es: 'No se encontraron subtítulos coincidentes: "$query"',
    ar: 'لم يتم العثور على ترجمات مطابقة: "$query"',
  );

  String batchReplaced(int matchedCues, int totalReplacements) => _pick(
    zh: '已批量替换 $matchedCues 条字幕（共 $totalReplacements 处命中，已自动保护手改防 ASR 覆盖）',
    en: 'Replaced $matchedCues captions ($totalReplacements hits; manual edits protected from ASR)',
    ja: '$matchedCues 件の字幕を一括置換しました（計 $totalReplacements 箇所、手動編集を自動保護）',
    es: 'Se reemplazaron $matchedCues subtítulos ($totalReplacements coincidencias; ediciones manuales protegidas)',
    ar: 'تم استبدال $matchedCues ترجمات ($totalReplacements تطابقات؛ مع حماية التعديلات اليدوية)',
  );

  String get shiftNoCues => _pick(
    zh: '当前无字幕条目可偏移时码',
    en: 'No captions available to shift timecodes',
    ja: 'タイムコードをシフトできる字幕がありません',
    es: 'No hay subtítulos para desplazar códigos de tiempo',
    ar: 'لا توجد ترجمات لإزاحة التوقيت',
  );

  String shiftOutOfBounds(String cueId) => _pick(
    zh: '时码偏移已拦截：条目 $cueId 偏移后起点将小于 00:00.000',
    en: 'Timecode shift blocked: cue $cueId would start before 00:00.000',
    ja: 'タイムコードシフトを中断：字幕 $cueId の開始時刻が 00:00.000 未満になります',
    es: 'Desplazamiento bloqueado: el subtítulo $cueId comenzaría antes de 00:00.000',
    ar: 'تم منع إزاحة التوقيت: سيبدأ العنصر $cueId قبل 00:00.000',
  );

  String shiftedTrack(int count, String sign, int deltaMs) => _pick(
    zh: '已整轨偏移 $count 条字幕时码（$sign${deltaMs}ms）',
    en: 'Shifted $count caption timecodes ($sign${deltaMs}ms)',
    ja: 'トラック全体の $count 件の字幕タイムコードをシフトしました（$sign${deltaMs}ms）',
    es: 'Se desplazaron $count subtítulos ($sign${deltaMs}ms)',
    ar: 'تمت إزاحة توقيت $count ترجمات ($sign${deltaMs}ms)',
  );

  String get selectCueToSplit => _pick(
    zh: '请先选中要拆分的字幕条目',
    en: 'Select a caption cue to split first',
    ja: '分割する字幕を先に選択してください',
    es: 'Selecciona primero un subtítulo para dividir',
    ar: 'حدد ترجمة للتقسيم أولاً',
  );

  String get cannotSplitCurrent => _pick(
    zh: '无法拆分当前字幕',
    en: 'Unable to split the selected caption',
    ja: '選択中の字幕を分割できません',
    es: 'No se puede dividir el subtítulo actual',
    ar: 'تعذر تقسيم الترجمة المحددة',
  );

  String splitSucceeded(String targetId, String rightId, String splitAt) => _pick(
    zh: '已拆分字幕 $targetId → $targetId + $rightId（$splitAt，已保护手改）',
    en: 'Split caption $targetId -> $targetId + $rightId ($splitAt; manual edit protected)',
    ja: '字幕を分割しました $targetId → $targetId + $rightId（$splitAt、手動編集保護）',
    es: 'Subtítulo dividido $targetId -> $targetId + $rightId ($splitAt; edición manual protegida)',
    ar: 'تم تقسيم الترجمة $targetId -> $targetId + $rightId ($splitAt؛ التعديل اليدوي محمي)',
  );

  String get selectCueToMerge => _pick(
    zh: '请先选中要合并的字幕条目',
    en: 'Select a caption cue to merge first',
    ja: '結合する字幕を先に選択してください',
    es: 'Selecciona primero un subtítulo para combinar',
    ar: 'حدد ترجمة للدمج أولاً',
  );

  String get cannotMergeNext => _pick(
    zh: '无法合并下一条字幕',
    en: 'Unable to merge with the next caption',
    ja: '次の字幕と結合できません',
    es: 'No se puede combinar con el siguiente subtítulo',
    ar: 'تعذر الدمج مع الترجمة التالية',
  );

  String mergeSucceeded(String targetId, String mergedNextId) => _pick(
    zh: '已合并字幕 $targetId + $mergedNextId（已保护手改）',
    en: 'Merged captions $targetId + $mergedNextId (manual edit protected)',
    ja: '字幕を結合しました $targetId + $mergedNextId（手動編集保護）',
    es: 'Subtítulos combinados $targetId + $mergedNextId (edición manual protegida)',
    ar: 'تم دمج الترجمتين $targetId + $mergedNextId (التعديل اليدوي محمي)',
  );

  String get cannotInsertAtPlayhead => _pick(
    zh: '无法在当前播放头新增字幕',
    en: 'Unable to insert a caption at the current playhead',
    ja: '現在の再生ヘッド位置に字幕を追加できません',
    es: 'No se puede insertar un subtítulo en el cabezal actual',
    ar: 'تعذر إدراج ترجمة عند مؤشر التشغيل الحالي',
  );

  String insertSucceeded(String startAt, String insertedId) => _pick(
    zh: '已在 $startAt 新增字幕 $insertedId（已保护手改）',
    en: 'Inserted caption $insertedId at $startAt (manual edit protected)',
    ja: '$startAt に字幕 $insertedId を追加しました（手動編集保護）',
    es: 'Subtítulo $insertedId añadido en $startAt (edición manual protegida)',
    ar: 'تم إدراج الترجمة $insertedId عند $startAt (التعديل اليدوي محمي)',
  );

  String get selectCueToDelete => _pick(
    zh: '请先选中要删除的字幕条目',
    en: 'Select a caption cue to delete first',
    ja: '削除する字幕を先に選択してください',
    es: 'Selecciona primero un subtítulo para eliminar',
    ar: 'حدد ترجمة للحذف أولاً',
  );

  String deleteSucceeded(String targetId) => _pick(
    zh: '已删除字幕条目 $targetId',
    en: 'Deleted caption cue $targetId',
    ja: '字幕 $targetId を削除しました',
    es: 'Subtítulo eliminado: $targetId',
    ar: 'تم حذف الترجمة $targetId',
  );

  String get noOverlapsToFix => _pick(
    zh: '当前字幕无时间重叠，无需修复',
    en: 'No caption time overlaps to fix',
    ja: '時間の重複はないため修復は不要です',
    es: 'No hay solapamientos de subtítulos para corregir',
    ar: 'لا توجد تداخلات زمنية في الترجمة للإصلاح',
  );

  String fixedOverlaps(int count) => _pick(
    zh: '已自动消除 $count 处字幕时间重叠（已保护手改）',
    en: 'Auto-fixed $count caption time overlaps (manual edits protected)',
    ja: '$count 箇所の字幕重複を自動解消しました（手動編集保護）',
    es: 'Se corrigieron automáticamente $count solapamientos (ediciones manuales protegidas)',
    ar: 'تم إصلاح $count تداخلات زمنية تلقائياً (التعديلات اليدوية محمية)',
  );

  // ── Sidecar import messages ────────────────────────────────────────────────

  String get importNoValidCues => _pick(
    zh: '未找到有效字幕，请检查所选格式和粘贴的内容',
    en: 'No valid captions found; check the selected format and pasted text',
    ja: '有効な字幕が見つかりません。形式と貼り付け内容を確認してください',
    es: 'No se encontraron subtítulos válidos; revisa el formato y el texto pegado',
    ar: 'لم يتم العثور على ترجمات صالحة؛ تحقق من التنسيق والنص الملصق',
  );

  String get importTrackLocked => _pick(
    zh: '字幕轨已锁定，请先解锁字幕轨后再导入',
    en: 'Caption track is locked; unlock it before importing',
    ja: '字幕トラックがロックされています。ロック解除後にインポートしてください',
    es: 'La pista de subtítulos está bloqueada; desbloquéala antes de importar',
    ar: 'مسار الترجمة مقفل؛ قم بإلغاء القفل قبل الاستيراد',
  );

  String get importStrictManualOverlap => _pick(
    zh: '严格模式下有导入字幕与已手改字幕时间重叠，未执行导入',
    en: 'Strict mode blocked import: incoming cues overlap manually edited captions',
    ja: '厳格モードで手動編集済み字幕と重複するためインポートを中止しました',
    es: 'El modo estricto bloqueó la importación por solapamiento con subtítulos editados manualmente',
    ar: 'منع الوضع الصارم الاستيراد بسبب تداخل مع ترجمات معدّلة يدوياً',
  );

  String get importOverlapBlocked => _pick(
    zh: '导入字幕与现有字幕时间重叠，未执行导入',
    en: 'Import blocked: incoming captions overlap existing captions',
    ja: '既存字幕と時間が重複するためインポートを実行しませんでした',
    es: 'Importación bloqueada: los subtítulos entrantes se solapan con los existentes',
    ar: 'تم منع الاستيراد بسبب تداخل مع الترجمات الحالية',
  );

  String get importLimitExceeded => _pick(
    zh: '导入内容超出长度或条数限制，请分批导入',
    en: 'Import exceeds size or cue count limits; import in smaller batches',
    ja: 'インポート内容が長さまたは件数の上限を超えています。分割してインポートしてください',
    es: 'El contenido supera el límite de longitud o cantidad; importa en lotes',
    ar: 'يتجاوز الاستيراد حد الطول أو العدد؛ يرجى الاستيراد على دفعات',
  );

  String get importPasteFirst => _pick(
    zh: '请先粘贴 SRT、WebVTT 或 ASS 字幕内容',
    en: 'Paste SRT, WebVTT, or ASS caption content first',
    ja: 'まず SRT、WebVTT、または ASS 字幕を貼り付けてください',
    es: 'Pega primero contenido de subtítulos SRT, WebVTT o ASS',
    ar: 'الصق محتوى ترجمة SRT أو WebVTT أو ASS أولاً',
  );

  String get importAllProtectedOverlap => _pick(
    zh: '所有待导入字幕均与现有受保护字幕时间重叠，未执行导入',
    en: 'All incoming captions overlap protected captions; nothing imported',
    ja: 'すべてのインポート候補が保護済み字幕と重複するため実行しませんでした',
    es: 'Todos los subtítulos entrantes se solapan con subtítulos protegidos; no se importó nada',
    ar: 'تتداخل جميع الترجمات الواردة مع ترجمات محمية؛ لم يتم الاستيراد',
  );

  String get importBlankBody => _pick(
    zh: '导入内容包含空白字幕条，请补充正文后再导入',
    en: 'Import contains blank caption cues; add text before importing',
    ja: '空の字幕が含まれています。テキストを入力してからインポートしてください',
    es: 'La importación contiene subtítulos vacíos; añade texto antes de importar',
    ar: 'يحتوي الاستيراد على ترجمات فارغة؛ أضف نصاً قبل الاستيراد',
  );

  String get importExceedsProjectDuration => _pick(
    zh: '导入字幕的结束时间超出当前工程时长，未执行导入，请调整字幕时间或延长工程时长',
    en: 'Imported caption end time exceeds project duration; adjust timing or extend sequence',
    ja: '字幕の終了時刻がプロジェクト長を超えています。時刻を調整するかシーケンスを延長してください',
    es: 'El tiempo final supera la duración del proyecto; ajusta los tiempos o amplía la secuencia',
    ar: 'يتجاوز وقت انتهاء الترجمة مدة المشروع؛ عدّل التوقيت أو مدّد التسلسل',
  );

  String importSummary({
    required int importedCount,
    required int preservedManualCount,
    required int droppedUnlockedCount,
    required int skippedCount,
    required List<String> warningDescriptions,
  }) {
    final sep = _pick(zh: '，', en: ', ', ja: '、', es: ', ', ar: '، ');
    final parts = <String>[
      _pick(
        zh: '保留手改 $preservedManualCount 条',
        en: 'kept $preservedManualCount manual',
        ja: '手動保護 $preservedManualCount 件',
        es: '$preservedManualCount manuales conservados',
        ar: 'تم الاحتفاظ بـ $preservedManualCount يدوياً',
      ),
      if (droppedUnlockedCount > 0)
        _pick(
          zh: '替换未手改 $droppedUnlockedCount 条',
          en: 'replaced $droppedUnlockedCount unlocked',
          ja: '未編集置換 $droppedUnlockedCount 件',
          es: '$droppedUnlockedCount sin bloquear reemplazados',
          ar: 'استبدال $droppedUnlockedCount غير مقفلة',
        ),
      if (skippedCount > 0)
        _pick(
          zh: '跳过冲突 $skippedCount 条',
          en: 'skipped $skippedCount conflicts',
          ja: '競合スキップ $skippedCount 件',
          es: '$skippedCount conflictos omitidos',
          ar: 'تخطي $skippedCount تعارضات',
        ),
    ];
    final base = _pick(
      zh: '已导入 $importedCount 条字幕（${parts.join(sep)}）',
      en: 'Imported $importedCount captions (${parts.join(sep)})',
      ja: '$importedCount 件の字幕をインポートしました（${parts.join(sep)}）',
      es: 'Se importaron $importedCount subtítulos (${parts.join(sep)})',
      ar: 'تم استيراد $importedCount ترجمات (${parts.join(sep)})',
    );
    if (warningDescriptions.isEmpty) return base;
    final warnSep = _pick(zh: '；', en: '; ', ja: '；', es: '; ', ar: '؛ ');
    final warnPrefix = _pick(
      zh: '；样式提示：',
      en: '; Style warnings: ',
      ja: '；スタイル注意：',
      es: '; Avisos de estilo: ',
      ar: '؛ تنبيهات النمط: ',
    );
    return '$base$warnPrefix${warningDescriptions.join(warnSep)}';
  }

  String importFailed(String message) => _pick(
    zh: '字幕导入失败：$message',
    en: 'Caption import failed: $message',
    ja: '字幕のインポートに失敗しました：$message',
    es: 'Error al importar subtítulos: $message',
    ar: 'فشل استيراد الترجمة: $message',
  );

  // ── Style preset & audit messages ──────────────────────────────────────────

  String stylePresetFullLabel(String presetId) {
    return switch (presetId) {
      'high_contrast' => _pick(
        zh: '醒目黄字高对比',
        en: 'High-Contrast Yellow',
        ja: '高コントラスト黄文字',
        es: 'Amarillo alto contraste',
        ar: 'أصفر عالي التباين',
      ),
      'top_note' => _pick(
        zh: '顶部注释小字',
        en: 'Top Small Note',
        ja: '上部注釈（小）',
        es: 'Nota superior pequeña',
        ar: 'ملاحظة علوية صغيرة',
      ),
      _ => _pick(
        zh: '标准高清白字黑边',
        en: 'Standard HD White + Black Outline',
        ja: '標準 HD 白文字＋黒縁',
        es: 'HD estándar blanco con borde negro',
        ar: 'قياسي HD أبيض بحواف سوداء',
      ),
    };
  }

  String stylePresetShortLabel(Object? presetId) {
    return switch (presetId) {
      'high_contrast' => _pick(
        zh: '高对比',
        en: 'High Contrast',
        ja: '高コントラスト',
        es: 'Alto contraste',
        ar: 'تباين عالٍ',
      ),
      'top_note' => _pick(
        zh: '顶部注释',
        en: 'Top Note',
        ja: '上部注釈',
        es: 'Nota superior',
        ar: 'ملاحظة علوية',
      ),
      'standard' => _pick(
        zh: '标准',
        en: 'Standard',
        ja: '標準',
        es: 'Estándar',
        ar: 'قياسي',
      ),
      _ => _pick(
        zh: '自定义',
        en: 'Custom',
        ja: 'カスタム',
        es: 'Personalizado',
        ar: 'مخصص',
      ),
    };
  }

  String get styleTrackLocked => _pick(
    zh: '字幕轨已锁定，请先解锁字幕轨后再修改样式',
    en: 'Caption track is locked; unlock it before editing styles',
    ja: '字幕トラックがロックされています。ロック解除後にスタイルを編集してください',
    es: 'La pista de subtítulos está bloqueada; desbloquéala antes de cambiar estilos',
    ar: 'مسار الترجمة مقفل؛ قم بإلغاء القفل قبل تعديل النمط',
  );

  String styleUpdateIncomplete(String message) => _pick(
    zh: '样式更新未完成：$message',
    en: 'Style update failed: $message',
    ja: 'スタイル更新が完了しませんでした：$message',
    es: 'Actualización de estilo incompleta: $message',
    ar: 'لم يكتمل تحديث النمط: $message',
  );

  String get styleNoTargetCue => _pick(
    zh: '当前没有可应用样式的字幕',
    en: 'No caption selected to apply style',
    ja: 'スタイルを適用できる字幕がありません',
    es: 'No hay ningún subtítulo para aplicar estilo',
    ar: 'لا توجد ترجمة محددة لتطبيق النمط',
  );

  String styleAlreadyAppliedSingle(String presetId) {
    final label = stylePresetFullLabel(presetId);
    return _pick(
      zh: '当前字幕已是样式「$label」，无需重复应用',
      en: 'Selected caption already uses "$label"',
      ja: '選択中の字幕はすでに「$label」です',
      es: 'El subtítulo actual ya tiene el estilo "$label"',
      ar: 'الترجمة المحددة تستخدم بالفعل النمط "$label"',
    );
  }

  String styleAppliedSingle(String presetId) {
    final label = stylePresetFullLabel(presetId);
    return _pick(
      zh: '已将样式「$label」应用到当前字幕',
      en: 'Applied style "$label" to selected caption',
      ja: 'スタイル「$label」を選択中の字幕に適用しました',
      es: 'Estilo "$label" aplicado al subtítulo actual',
      ar: 'تم تطبيق النمط "$label" على الترجمة المحددة',
    );
  }

  String get styleNoCuesForBatch => _pick(
    zh: '当前工程没有字幕，无法批量应用样式',
    en: 'No captions in project to batch-apply style',
    ja: 'プロジェクトに字幕がないため一括適用できません',
    es: 'No hay subtítulos en el proyecto para aplicar estilo en lote',
    ar: 'لا توجد ترجمات في المشروع لتطبيق النمط جماعياً',
  );

  String styleAlreadyAppliedAll(String presetId) {
    final label = stylePresetFullLabel(presetId);
    return _pick(
      zh: '全部字幕均已是样式「$label」，无需重复应用',
      en: 'All captions already use "$label"',
      ja: 'すべての字幕がすでに「$label」です',
      es: 'Todos los subtítulos ya tienen el estilo "$label"',
      ar: 'تستخدم جميع الترجمات بالفعل النمط "$label"',
    );
  }

  String styleAppliedAll(String presetId, int count) {
    final label = stylePresetFullLabel(presetId);
    return _pick(
      zh: '已将样式「$label」批量应用到 $count 条字幕',
      en: 'Applied style "$label" to $count captions',
      ja: 'スタイル「$label」を $count 件の字幕に一括適用しました',
      es: 'Estilo "$label" aplicado en lote a $count subtítulos',
      ar: 'تم تطبيق النمط "$label" على $count ترجمات',
    );
  }

  String get styleNoneToClear => _pick(
    zh: '当前字幕均未设置样式，无需清除',
    en: 'No captions have custom styles to clear',
    ja: 'スタイル設定済みの字幕がないためクリア不要です',
    es: 'Ningún subtítulo tiene estilo configurado para borrar',
    ar: 'لا توجد أنماط مخصصة على الترجمات لمسحها',
  );

  String styleClearedAll(int count) => _pick(
    zh: '已清除 $count 条字幕的样式设置',
    en: 'Cleared styles from $count captions',
    ja: '$count 件の字幕スタイルをクリアしました',
    es: 'Se borraron los estilos de $count subtítulos',
    ar: 'تم مسح الأنماط من $count ترجمات',
  );

  String styleAuditHeader(String presetId) {
    final label = stylePresetFullLabel(presetId);
    return _pick(
      zh: '当前预设「$label」跨格式兼容审计（只读，不宣称任意 ASS 无损往返）：',
      en: 'Cross-format subset audit for "$label" (read-only; no arbitrary ASS lossless roundtrip claimed):',
      ja: 'プリセット「$label」形式別互換監査（読み取り専用・任意 ASS 無劣化往復は保証外）：',
      es: 'Auditoría de compatibilidad para "$label" (solo lectura; sin ida y vuelta ASS sin pérdida):',
      ar: 'تدقيق التوافق عبر التنسيقات للنمط "$label" (للقراءة فقط، لا يدّعي حفظ ASS بلا فقدان):',
    );
  }

  String styleAuditBlocked(int count) => _pick(
    zh: '需补齐字体策略（阻断 $count 项）',
    en: 'Font policy required ($count blocking)',
    ja: 'フォント方針が必要（ブロック $count 件）',
    es: 'Requiere política de fuentes ($count bloqueos)',
    ar: 'تتطلب سياسة خط ($count عوائق)',
  );

  String styleAuditDropped(int count) => _pick(
    zh: '丢弃 $count 项样式能力',
    en: 'Drops $count style capabilities',
    ja: '$count 項目のスタイル機能を破棄',
    es: 'Descarta $count capacidades de estilo',
    ar: 'يسقط $count قدرات نمط',
  );

  String styleAuditDegraded(int count) => _pick(
    zh: '降级 $count 项能力',
    en: 'Degrades $count capabilities',
    ja: '$count 項目を縮小互換',
    es: 'Degrada $count capacidades',
    ar: 'يخفض $count قدرات',
  );

  String styleAuditPreserved(int count) => _pick(
    zh: '可按子集导出（保留 $count 项）',
    en: 'Subset export ready (preserves $count)',
    ja: 'サブセット出力可能（$count 項目保持）',
    es: 'Listo para subconjunto ($count conservadas)',
    ar: 'جاهز للتصدير الجزئي (يحفظ $count)',
  );

  String styleAuditFallbackNote(String fontFamily) => _pick(
    zh: '，已启用字体回退 $fontFamily',
    en: ', font fallback active: $fontFamily',
    ja: '、フォントフォールバック有効：$fontFamily',
    es: ', fuente de respaldo activa: $fontFamily',
    ar: '، الخط الاحتياطي نشط: $fontFamily',
  );

  String styleAuditLine(String fmtName, String status, String fallbackNote) {
    final colon = _pick(zh: '：', en: ': ', ja: '：', es: ': ', ar: ': ');
    return '• $fmtName$colon$status$fallbackNote';
  }

  // ── CaptionBatchDiagnosticsPanel UI labels ─────────────────────────────────

  String get emptyCaptionsNotice => _pick(
    zh: '当前工程暂无字幕条目。',
    en: 'No caption cues in the current project.',
    ja: '現在のプロジェクトに字幕はありません。',
    es: 'No hay subtítulos en el proyecto actual.',
    ar: 'لا توجد ترجمات في المشروع الحالي.',
  );

  String get insertAtPlayheadButton => _pick(
    zh: '在播放头新增',
    en: 'Add at Playhead',
    ja: '再生ヘッドに追加',
    es: 'Añadir en cabezal',
    ar: 'إضافة عند المؤشر',
  );

  String searchKeywordLabel(int filtered, int total) => _pick(
    zh: '搜索关键词（$filtered/$total）',
    en: 'Search keyword ($filtered/$total)',
    ja: 'キーワード検索（$filtered/$total）',
    es: 'Buscar palabra clave ($filtered/$total)',
    ar: 'بحث بالكلمة المفتاحية ($filtered/$total)',
  );

  String get clearSearchButton => _pick(
    zh: '清空搜索',
    en: 'Clear Search',
    ja: '検索をクリア',
    es: 'Limpiar búsqueda',
    ar: 'مسح البحث',
  );

  String emptyFilterNotice(String filterLabel, String query) {
    if (query.isEmpty) {
      return _pick(
        zh: '当前筛选「$filterLabel」暂无匹配字幕，可切回「全部」查看。',
        en: 'No captions match filter "$filterLabel". Switch back to "All".',
        ja: 'フィルター「$filterLabel」に一致する字幕はありません。「すべて」に戻してください。',
        es: 'No hay subtítulos para el filtro "$filterLabel". Vuelve a "Todos".',
        ar: 'لا توجد ترجمات تطابق عامل التصفية "$filterLabel". ارجع إلى "الكل".',
      );
    }
    return _pick(
      zh: '当前筛选「$filterLabel」+ 关键词「$query」暂无匹配字幕。',
      en: 'No captions match filter "$filterLabel" + "$query".',
      ja: 'フィルター「$filterLabel」＋キーワード「$query」に一致する字幕はありません。',
      es: 'No hay subtítulos para "$filterLabel" + "$query".',
      ar: 'لا توجد ترجمات تطابق "$filterLabel" + "$query".',
    );
  }

  String manualFieldsBadge(String fields) => _pick(
    zh: '已手改: $fields',
    en: 'Manual: $fields',
    ja: '手動: $fields',
    es: 'Manual: $fields',
    ar: 'يدوي: $fields',
  );

  String styleBadge(String shortLabel) => _pick(
    zh: '样式: $shortLabel',
    en: 'Style: $shortLabel',
    ja: 'スタイル: $shortLabel',
    es: 'Estilo: $shortLabel',
    ar: 'النمط: $shortLabel',
  );

  String get simulateAsrButton => _pick(
    zh: '模拟 ASR 重跑',
    en: 'Simulate ASR Rerun',
    ja: 'ASR 再実行をシミュレート',
    es: 'Simular ASR',
    ar: 'محاكاة إعادة ASR',
  );

  String get undoButton => _pick(
    zh: '撤销',
    en: 'Undo',
    ja: '元に戻す',
    es: 'Deshacer',
    ar: 'تراجع',
  );

  String get redoButton => _pick(
    zh: '重做',
    en: 'Redo',
    ja: 'やり直し',
    es: 'Rehacer',
    ar: 'إعادة',
  );

  String get sidecarPreviewHeader => _pick(
    zh: '旁挂字幕导出只读预览（纯内存 · 零烧录）',
    en: 'Sidecar Caption Export Read-Only Preview (In-Memory · Zero Burn-In)',
    ja: 'サイドカー字幕出力プレビュー（メモリ内・焼き込みなし）',
    es: 'Vista previa de exportación sidecar (en memoria · sin quemado)',
    ar: 'معاينة تصدير الترجمة الجانبية (في الذاكرة · بلا دمج)',
  );

  String get copySidecarSummaryButton => _pick(
    zh: '复制旁挂摘要',
    en: 'Copy Sidecar Summary',
    ja: 'サイドカー要約をコピー',
    es: 'Copiar resumen sidecar',
    ar: 'نسخ ملخص التصدير',
  );

  String get copiedSidecarSummaryBadge => _pick(
    zh: '已复制旁挂导出摘要',
    en: 'Sidecar summary copied',
    ja: 'サイドカー出力要約をコピー済み',
    es: 'Resumen sidecar copiado',
    ar: 'تم نسخ ملخص التصدير الجانبي',
  );

  String exportPreviewBlocked(String modeLabel, String errorCode) => _pick(
    zh: '无法导出 $modeLabel：$errorCode（需显式配置 AssFontLayoutPolicy）',
    en: 'Cannot export $modeLabel: $errorCode (explicit AssFontLayoutPolicy required)',
    ja: '$modeLabel を出力できません：$errorCode（AssFontLayoutPolicy の明示設定が必要）',
    es: 'No se puede exportar $modeLabel: $errorCode (requiere AssFontLayoutPolicy)',
    ar: 'تعذر تصدير $modeLabel: $errorCode (يتطلب AssFontLayoutPolicy صريحاً)',
  );

  String get batchToolsHeader => _pick(
    zh: '批量查找替换 · 整轨时码偏移（单步可逆 · 自动防 ASR 覆盖）',
    en: 'Batch Find & Replace · Track Timecode Shift (Single-Step Undo · ASR Protected)',
    ja: '一括検索置換・トラック一括シフト（1 ステップ取消・ASR 保護）',
    es: 'Buscar/reemplazar en lote · Desplazamiento de pista (deshacer en 1 paso)',
    ar: 'بحث واستبدال جماعي · إزاحة توقيت المسار (تراجع بخطوة واحدة)',
  );

  String get findInputLabel => _pick(
    zh: '查找内容',
    en: 'Find',
    ja: '検索文字列',
    es: 'Buscar',
    ar: 'بحث عن',
  );

  String get replaceInputLabel => _pick(
    zh: '替换为',
    en: 'Replace with',
    ja: '置換後',
    es: 'Reemplazar con',
    ar: 'استبدال بـ',
  );

  String caseSensitiveToggle(bool enabled) => enabled
      ? _pick(
          zh: '区分大小写：开',
          en: 'Case Sensitive: On',
          ja: '大文字小文字区別：オン',
          es: 'Mayús/minús: Sí',
          ar: 'حساس لحالة الأحرف: تشغيل',
        )
      : _pick(
          zh: '区分大小写：关',
          en: 'Case Sensitive: Off',
          ja: '大文字小文字区別：オフ',
          es: 'Mayús/minús: No',
          ar: 'حساس لحالة الأحرف: إيقاف',
        );

  String get replaceAllButton => _pick(
    zh: '全部替换',
    en: 'Replace All',
    ja: 'すべて置換',
    es: 'Reemplazar todo',
    ar: 'استبدال الكل',
  );

  String get trackShiftSectionLabel => _pick(
    zh: '整轨时码偏移：',
    en: 'Track Timecode Shift:',
    ja: 'トラック一括シフト：',
    es: 'Desplazamiento de pista:',
    ar: 'إزاحة توقيت المسار:',
  );

  String get splitMergeSectionLabel => _pick(
    zh: '字幕拆分与合并：',
    en: 'Split & Merge:',
    ja: '字幕の分割と結合：',
    es: 'Dividir y combinar:',
    ar: 'التقسيم والدمج:',
  );

  String get splitCurrentButton => _pick(
    zh: '拆分当前字幕',
    en: 'Split Current',
    ja: '現在の字幕を分割',
    es: 'Dividir actual',
    ar: 'تقسيم الحالية',
  );

  String get mergeNextButton => _pick(
    zh: '合并下一条',
    en: 'Merge Next',
    ja: '次の字幕と結合',
    es: 'Combinar siguiente',
    ar: 'دمج مع التالية',
  );

  String get crudOverlapSectionLabel => _pick(
    zh: '字幕条目与重叠修复：',
    en: 'Cue Actions & Overlap Fix:',
    ja: '字幕操作と重複修復：',
    es: 'Acciones y corrección de solapamientos:',
    ar: 'إجراءات الترجمة وإصلاح التداخل:',
  );

  String get deleteCurrentButton => _pick(
    zh: '删除当前',
    en: 'Delete Current',
    ja: '現在を削除',
    es: 'Eliminar actual',
    ar: 'حذف الحالية',
  );

  String get fixOverlapsButton => _pick(
    zh: '消除重叠',
    en: 'Fix Overlaps',
    ja: '重複を解消',
    es: 'Corregir solapamientos',
    ar: 'إصلاح التداخل',
  );

  String get sidecarImportHeader => _pick(
    zh: '旁挂字幕导入与安全合并（SRT / VTT / ASS · 自动保护手改）',
    en: 'Sidecar Caption Import & Safe Merge (SRT / VTT / ASS · Manual Edits Protected)',
    ja: 'サイドカー字幕インポートと安全マージ（SRT / VTT / ASS・手動保護）',
    es: 'Importación y fusión segura de sidecar (SRT / VTT / ASS · protege ediciones)',
    ar: 'استيراد ودمج آمن للترجمة الجانبية (SRT / VTT / ASS · حماية التعديلات اليدوية)',
  );

  // ── ProTimelineEditor labels ───────────────────────────────────────────────

  String get proSplit => _pick(
    zh: '分割',
    en: 'Split',
    ja: '分割',
    es: 'Dividir',
    ar: 'تقسيم',
  );

  String get proLiftDelete => _pick(
    zh: '提升删除',
    en: 'Lift Delete',
    ja: 'リフト削除',
    es: 'Eliminar con hueco',
    ar: 'حذف مع ترك فجوة',
  );

  String get proExtractDelete => _pick(
    zh: '提取删除',
    en: 'Extract Delete',
    ja: 'リップル削除',
    es: 'Eliminar con rizo',
    ar: 'حذف مع إغلاق الفجوة',
  );

  String get proDuplicateClip => _pick(
    zh: '复制片段',
    en: 'Duplicate Clip',
    ja: 'クリップ複製',
    es: 'Duplicar clip',
    ar: 'تكرار المقطع',
  );

  String get proCopy => _pick(
    zh: '复制',
    en: 'Copy',
    ja: 'コピー',
    es: 'Copiar',
    ar: 'نسخ',
  );

  String get proPaste => _pick(
    zh: '粘贴',
    en: 'Paste',
    ja: '貼り付け',
    es: 'Pegar',
    ar: 'لصق',
  );

  String get proRemoveConflictingTransitionsRetime => _pick(
    zh: '移除冲突转场并变速',
    en: 'Remove Conflicting Transitions & Retime',
    ja: '競合トランジションを削除して変速',
    es: 'Quitar transiciones en conflicto y cambiar velocidad',
    ar: 'إزالة الانتقالات المتعارضة وتغيير السرعة',
  );

  String proSnappingLabel(bool on) => _pick(
    zh: '磁吸 ${on ? "ON" : "OFF"}',
    en: 'Snap ${on ? "ON" : "OFF"}',
    ja: 'スナップ ${on ? "ON" : "OFF"}',
    es: 'Ajuste ${on ? "ON" : "OFF"}',
    ar: 'المحاذاة ${on ? "ON" : "OFF"}',
  );

  String proAutoCloseMoveLabel(bool enabled) => enabled
      ? _pick(
          zh: '磁吸闭合：开',
          en: 'Auto-Close Gaps: On',
          ja: 'ギャップ自動詰め：オン',
          es: 'Cierre automático: Sí',
          ar: 'إغلاق الفجوات تلقائياً: تشغيل',
        )
      : _pick(
          zh: '磁吸闭合：关',
          en: 'Auto-Close Gaps: Off',
          ja: 'ギャップ自動詰め：オフ',
          es: 'Cierre automático: No',
          ar: 'إغلاق الفجوات تلقائياً: إيقاف',
        );

  String get proMarkerM => _pick(
    zh: '标记 M',
    en: 'Marker M',
    ja: 'マーカー M',
    es: 'Marcador M',
    ar: 'علامة M',
  );

  String proKeyframesRowToggle(bool expanded) => expanded
      ? _pick(
          zh: '关键帧行 开',
          en: 'Keyframes On',
          ja: 'キーフレーム行 オン',
          es: 'Fotogramas Sí',
          ar: 'الإطارات المفتاحية: تشغيل',
        )
      : _pick(
          zh: '关键帧行 关',
          en: 'Keyframes Off',
          ja: 'キーフレーム行 オフ',
          es: 'Fotogramas No',
          ar: 'الإطارات المفتاحية: إيقاف',
        );

  String proAddTrack(String kind) => _pick(
    zh: '+$kind 轨',
    en: '+$kind Track',
    ja: '+$kind トラック',
    es: '+Pista $kind',
    ar: '+مسار $kind',
  );

  String get proEmptyKeyframesHint => _pick(
    zh: '当前工程暂无已登记字段的关键帧；可在检视器动效、裁剪、调色或混音面板添加',
    en: 'No registered keyframes in this project; add them in Motion, Crop, Color, or Audio panels',
    ja: '登録済みフィールドのキーフレームはありません。モーション・クロップ・カラー・ミキサーから追加できます',
    es: 'No hay fotogramas clave registrados; añádelos en Movimiento, Recorte, Color o Mezclador',
    ar: 'لا توجد إطارات مفتاحية مسجلة؛ يمكنك إضافتها من لوحات الحركة أو القص أو الألوان أو الصوت',
  );

  String get proSyncLockTooltip => _pick(
    zh: '同步锁',
    en: 'Sync Lock',
    ja: '同期ロック',
    es: 'Bloqueo de sincronización',
    ar: 'قفل المزامنة',
  );

  String get proCutPoint => _pick(
    zh: '切点',
    en: 'Cut',
    ja: 'カット点',
    es: 'Corte',
    ar: 'قطع',
  );

  String proKeyframeTooltip({
    required String rowLabel,
    required String timeSeconds,
    required String valueSummary,
    required String interpolation,
    required String shapeName,
  }) => _pick(
    zh: '$rowLabel · ${timeSeconds}s · 值 $valueSummary · $interpolation · $shapeName',
    en: '$rowLabel · ${timeSeconds}s · Value $valueSummary · $interpolation · $shapeName',
    ja: '$rowLabel · ${timeSeconds}s · 値 $valueSummary · $interpolation · $shapeName',
    es: '$rowLabel · ${timeSeconds}s · Valor $valueSummary · $interpolation · $shapeName',
    ar: '$rowLabel · ${timeSeconds}s · القيمة $valueSummary · $interpolation · $shapeName',
  );

  String proKeyframeSemantics({
    required String rowLabel,
    required String timeSeconds,
    required String valueSummary,
    required String shapeName,
  }) => _pick(
    zh: '$rowLabel，$timeSeconds 秒，值 $valueSummary，形状 $shapeName',
    en: '$rowLabel, $timeSeconds seconds, value $valueSummary, shape $shapeName',
    ja: '$rowLabel、$timeSeconds 秒、値 $valueSummary、形状 $shapeName',
    es: '$rowLabel, $timeSeconds segundos, valor $valueSummary, forma $shapeName',
    ar: '$rowLabel، $timeSeconds ثانية، القيمة $valueSummary، الشكل $shapeName',
  );

  String get proNoPcmWaveform => _pick(
    zh: '未生成 PCM 波形',
    en: 'No PCM waveform',
    ja: 'PCM 波形未生成',
    es: 'Sin forma de onda PCM',
    ar: 'لم يتم توليد موجة PCM',
  );

  String get proClipMutedSuffix => _pick(
    zh: ' 静音',
    en: ' Muted',
    ja: ' ミュート',
    es: ' Silenciado',
    ar: ' مكتوم',
  );

  String proWaveformProgress(int percent) => _pick(
    zh: '波形 $percent%',
    en: 'Waveform $percent%',
    ja: '波形 $percent%',
    es: 'Onda $percent%',
    ar: 'الموجة $percent%',
  );

  String get proDecodedFrames => _pick(
    zh: '真实抽取帧',
    en: 'Decoded frames',
    ja: '実デコードフレーム',
    es: 'Fotogramas decodificados',
    ar: 'إطارات مفكوكة الترميز',
  );

  String get proReferenceTiles => _pick(
    zh: '参考帧瓦片（非解码帧）',
    en: 'Reference tiles (non-decoded)',
    ja: '参照タイル（非デコード）',
    es: 'Mosaicos de referencia (no decodificados)',
    ar: 'بلاطات مرجعية (غير مفكوكة)',
  );

  String get proOfflineBadge => _pick(
    zh: '离线',
    en: 'Offline',
    ja: 'オフライン',
    es: 'Sin conexión',
    ar: 'غير متصل',
  );

  String proClipMenuLabel(String actionId) {
    return switch (actionId) {
      ProTimelineClipMenuAction.split => proSplit,
      ProTimelineClipMenuAction.duplicate => proCopy,
      ProTimelineClipMenuAction.mute => _pick(
        zh: '静音',
        en: 'Mute',
        ja: 'ミュート',
        es: 'Silenciar',
        ar: 'كتم الصوت',
      ),
      ProTimelineClipMenuAction.liftDelete => proLiftDelete,
      ProTimelineClipMenuAction.extractDelete => proExtractDelete,
      ProTimelineClipMenuAction.gainUp3Db => _pick(
        zh: '增益 +3 dB',
        en: 'Gain +3 dB',
        ja: 'ゲイン +3 dB',
        es: 'Ganancia +3 dB',
        ar: 'الكسب +3 dB',
      ),
      ProTimelineClipMenuAction.gainDown3Db => _pick(
        zh: '增益 -3 dB',
        en: 'Gain -3 dB',
        ja: 'ゲイン -3 dB',
        es: 'Ganancia -3 dB',
        ar: 'الكسب -3 dB',
      ),
      _ => actionId,
    };
  }
}
