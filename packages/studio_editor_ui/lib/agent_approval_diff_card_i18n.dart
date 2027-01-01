/// Slice M69: 5-locale (zh-CN / en / ja / es / ar+RTL) localized UI strings for
/// `AgentTimelinePlanApprovalCard` and `AgentAppliedHistoryStrip`.
///
/// Pure Flutter/Dart, Web-safe, zero hardcoded chrome colors.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

StudioUiLocale m69LocaleOf(BuildContext context) {
  return WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
}

String _pick(
  StudioUiLocale locale, {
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

String m69CapabilityStateLabel(StudioUiLocale locale, String stateName) {
  return switch (stateName) {
    'conversationWired' => _pick(
      locale,
      zh: '已接对话',
      en: 'Chat wired',
      ja: '会話連携済み',
      es: 'Conectado al chat',
      ar: 'مربوط بالمحادثة',
    ),
    'catalogOnly' => _pick(
      locale,
      zh: '仅目录注册',
      en: 'Catalog only',
      ja: 'カタログ登録のみ',
      es: 'Solo en catálogo',
      ar: 'في الدليل فقط',
    ),
    'exempt' => _pick(
      locale,
      zh: '豁免',
      en: 'Exempt',
      ja: '対象外',
      es: 'Exento',
      ar: 'معفى',
    ),
    _ => _pick(
      locale,
      zh: '关闭',
      en: 'Closed',
      ja: '無効',
      es: 'Cerrado',
      ar: 'مغلق',
    ),
  };
}

String m69AudioRightsAttestationCopy(StudioUiLocale locale) => _pick(
  locale,
  zh: '我确认有权在本工程中编辑并导出该音频',
  en: 'I confirm I have rights to edit and export this audio in this project',
  ja: '本プロジェクトでこの音声を編集・書き出す権利があることを確認します',
  es: 'Confirmo que tengo derechos para editar y exportar este audio en este proyecto',
  ar: 'أؤكد أنني أملك حقوق تحرير وتصدير هذا الصوت في هذا المشروع',
);

String m69StepsCount(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: '$count 步',
  en: '$count steps',
  ja: '$count ステップ',
  es: '$count pasos',
  ar: '$count خطوات',
);

String m69PasteOverwrite(StudioUiLocale locale) => _pick(
  locale,
  zh: '覆盖粘贴 (overwrite)',
  en: 'Overwrite paste (overwrite)',
  ja: '上書き貼り付け (overwrite)',
  es: 'Pegar sobrescribiendo (overwrite)',
  ar: 'لصق بالاستبدال (overwrite)',
);

String m69PasteInsert(StudioUiLocale locale) => _pick(
  locale,
  zh: '插入粘贴 (insert)',
  en: 'Insert paste (insert)',
  ja: '挿入貼り付け (insert)',
  es: 'Pegar insertando (insert)',
  ar: 'لصق بالإدراج (insert)',
);

String m69StatusUndone(StudioUiLocale locale) => _pick(
  locale,
  zh: '已撤销',
  en: 'Undone',
  ja: '取り消し済み',
  es: 'Deshecho',
  ar: 'تم التراجع',
);

String m69StatusApplied(StudioUiLocale locale) => _pick(
  locale,
  zh: '已应用',
  en: 'Applied',
  ja: '適用済み',
  es: 'Aplicado',
  ar: 'تم التطبيق',
);

String m69StatusRejected(StudioUiLocale locale) => _pick(
  locale,
  zh: '已拒绝',
  en: 'Rejected',
  ja: '却下済み',
  es: 'Rechazado',
  ar: 'مرفوض',
);

String m69StatusRevisionConflict(StudioUiLocale locale) => _pick(
  locale,
  zh: '版本冲突',
  en: 'Revision conflict',
  ja: 'リビジョン競合',
  es: 'Conflicto de revisión',
  ar: 'تعارض المراجعة',
);

String m69StatusValidationFailed(StudioUiLocale locale) => _pick(
  locale,
  zh: '校验失败',
  en: 'Validation failed',
  ja: '検証失敗',
  es: 'Error de validación',
  ar: 'فشل التحقق',
);

String m69StatusReadOnlyQuery(StudioUiLocale locale) => _pick(
  locale,
  zh: '只读查询',
  en: 'Read-only query',
  ja: '読み取り専用照会',
  es: 'Consulta de solo lectura',
  ar: 'استعلام للقراءة فقط',
);

String m69StatusNeedsApproval(StudioUiLocale locale) => _pick(
  locale,
  zh: '需确认审批',
  en: 'Approval required',
  ja: '承認が必要',
  es: 'Requiere aprobación',
  ar: 'يتطلب الموافقة',
);

String m69StatusDryRunPassed(StudioUiLocale locale) => _pick(
  locale,
  zh: '预演通过',
  en: 'Dry run passed',
  ja: 'プレビュー通過',
  es: 'Simulación aprobada',
  ar: 'نجح التشغيل التجريبي',
);

String m69ApproveAndApply(StudioUiLocale locale) => _pick(
  locale,
  zh: '批准并应用到时间线',
  en: 'Approve and apply to timeline',
  ja: '承認してタイムラインに適用',
  es: 'Aprobar y aplicar a la línea de tiempo',
  ar: 'الموافقة والتطبيق على الخط الزمني',
);

String m69ApplyToTimeline(StudioUiLocale locale) => _pick(
  locale,
  zh: '应用到时间线',
  en: 'Apply to timeline',
  ja: 'タイムラインに適用',
  es: 'Aplicar a la línea de tiempo',
  ar: 'تطبيق على الخط الزمني',
);

String m69RejectProposal(StudioUiLocale locale) => _pick(
  locale,
  zh: '拒绝提案',
  en: 'Reject proposal',
  ja: '提案を却下',
  es: 'Rechazar propuesta',
  ar: 'رفض المقترح',
);

String m69ReplanLatest(StudioUiLocale locale) => _pick(
  locale,
  zh: '按最新修订重预览',
  en: 'Re-preview on latest revision',
  ja: '最新リビジョンで再プレビュー',
  es: 'Volver a previsualizar en última revisión',
  ar: 'إعادة المعاينة على أحدث مراجعة',
);

String m69OneStepUndo(StudioUiLocale locale) => _pick(
  locale,
  zh: '一步撤销',
  en: 'Undo step',
  ja: '1 ステップ戻す',
  es: 'Deshacer paso',
  ar: 'تراجع خطوة واحدة',
);

String m69TrackTail(StudioUiLocale locale) => _pick(
  locale,
  zh: '轨尾',
  en: 'Track end',
  ja: 'トラック末尾',
  es: 'Final de pista',
  ar: 'نهاية المسار',
);

String m69AudioAppendSummary(
  StudioUiLocale locale, {
  required String assetName,
  required String targetTrackId,
  required String appendStartText,
  required String durationText,
}) => _pick(
  locale,
  zh: '独立音频追加摘要：$assetName · 目标轨 $targetTrackId · 轨尾入点 $appendStartText · 时长 $durationText',
  en: 'Audio append summary: $assetName · track $targetTrackId · in $appendStartText · duration $durationText',
  ja: '音声追加サマリー：$assetName · 対象トラック $targetTrackId · 開始 $appendStartText · 長さ $durationText',
  es: 'Resumen de audio: $assetName · pista $targetTrackId · entrada $appendStartText · duración $durationText',
  ar: 'ملخص إلحاق الصوت: $assetName · المسار $targetTrackId · البداية $appendStartText · المدة $durationText',
);

String m69AudioBlobMeta(
  StudioUiLocale locale, {
  required String mime,
  required String bytes,
}) => _pick(
  locale,
  zh: 'Blob: $mime · $bytes B · 版权: userAttestation (verified: false)',
  en: 'Blob: $mime · $bytes B · Rights: userAttestation (verified: false)',
  ja: 'Blob: $mime · $bytes B · 権利: userAttestation (verified: false)',
  es: 'Blob: $mime · $bytes B · Derechos: userAttestation (verified: false)',
  ar: 'Blob: $mime · $bytes B · الحقوق: userAttestation (verified: false)',
);

String m69CapabilityCatalogHeader(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: '时间线能力目录（共 $count 项）',
  en: 'Timeline capability catalog ($count total)',
  ja: 'タイムライン機能カタログ（全 $count 件）',
  es: 'Catálogo de capacidades de línea de tiempo ($count en total)',
  ar: 'دليل قدرات الخط الزمني (إجمالي $count)',
);

String m69MoreItemsSuffix(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: ' …等 $count 项',
  en: ' …and $count total',
  ja: ' …ほか計 $count 件',
  es: ' …y $count en total',
  ar: ' …وإجمالي $count عنصر',
);

String m69ClipDetailsTitle(
  StudioUiLocale locale,
  String clipId,
  String name,
) => _pick(
  locale,
  zh: '片段详情：$clipId（$name）',
  en: 'Clip details: $clipId ($name)',
  ja: 'クリップ詳細：$clipId（$name）',
  es: 'Detalles del clip: $clipId ($name)',
  ar: 'تفاصيل المقطع: $clipId ($name)',
);

String m69ClipTrackLine(
  StudioUiLocale locale, {
  required String trackId,
  required String trackKind,
  required String startStr,
  required String durStr,
}) => _pick(
  locale,
  zh: '轨道：$trackId（$trackKind） · 起点 $startStr · 时长 $durStr',
  en: 'Track: $trackId ($trackKind) · start $startStr · duration $durStr',
  ja: 'トラック：$trackId（$trackKind） · 開始 $startStr · 長さ $durStr',
  es: 'Pista: $trackId ($trackKind) · inicio $startStr · duración $durStr',
  ar: 'المسار: $trackId ($trackKind) · البداية $startStr · المدة $durStr',
);

String m69NotProvided(StudioUiLocale locale) => _pick(
  locale,
  zh: '未提供',
  en: 'Not provided',
  ja: '未指定',
  es: 'No proporcionado',
  ar: 'غير متوفر',
);

String m69TimelineOverviewHeader(StudioUiLocale locale, String rev) => _pick(
  locale,
  zh: '时间线全貌（r$rev）',
  en: 'Timeline overview (r$rev)',
  ja: 'タイムライン概要（r$rev）',
  es: 'Resumen de línea de tiempo (r$rev)',
  ar: 'نظرة عامة على الخط الزمني (r$rev)',
);

String m69TimelineOverviewStats(
  StudioUiLocale locale, {
  required int trackCount,
  required Object clipCount,
  required String playheadStr,
  required int selectedCount,
}) => _pick(
  locale,
  zh: '轨道 $trackCount 条 · 片段 $clipCount 个 · 播放头 $playheadStr · 选中 $selectedCount 个',
  en: '$trackCount tracks · $clipCount clips · playhead $playheadStr · $selectedCount selected',
  ja: 'トラック $trackCount · クリップ $clipCount · 再生ヘッド $playheadStr · 選択 $selectedCount',
  es: '$trackCount pistas · $clipCount clips · cabezal $playheadStr · $selectedCount seleccionados',
  ar: '$trackCount مسارات · $clipCount مقاطع · مؤشر التشغيل $playheadStr · $selectedCount محدد',
);

String m69DiffAddedTag(StudioUiLocale locale) => _pick(
  locale,
  zh: '+新增',
  en: '+Added',
  ja: '+追加',
  es: '+Añadido',
  ar: '+مضاف',
);

String m69DiffModifiedTag(StudioUiLocale locale) => _pick(
  locale,
  zh: '~修改',
  en: '~Modified',
  ja: '~変更',
  es: '~Modificado',
  ar: '~معدل',
);

String m69DiffRemovedTag(StudioUiLocale locale) => _pick(
  locale,
  zh: '-移除',
  en: '-Removed',
  ja: '-削除',
  es: '-Eliminado',
  ar: '-محذوف',
);

String m69NoDocumentChangeSummary(StudioUiLocale locale) => _pick(
  locale,
  zh: '本次预演无时间线文档变更',
  en: 'No timeline document changes in this dry run',
  ja: 'このプレビューではタイムラインの変更はありません',
  es: 'Sin cambios en el documento de línea de tiempo en esta simulación',
  ar: 'لا توجد تغييرات في مستند الخط الزمني في هذا التشغيل التجريبي',
);

String m69DryRunCompleteSummary(StudioUiLocale locale) => _pick(
  locale,
  zh: '时间线变更预演完成',
  en: 'Timeline change dry run complete',
  ja: 'タイムライン変更プレビュー完了',
  es: 'Simulación de cambios de línea de tiempo completada',
  ar: 'اكتمل التشغيل التجريبي لتغييرات الخط الزمني',
);

String m69AffectedTracksLabel(StudioUiLocale locale) => _pick(
  locale,
  zh: '受影响轨道：',
  en: 'Affected tracks:',
  ja: '対象トラック：',
  es: 'Pistas afectadas:',
  ar: 'المسارات المتأثرة:',
);

String m69NoTrackChanges(StudioUiLocale locale) => _pick(
  locale,
  zh: '无轨道变动',
  en: 'No track changes',
  ja: 'トラック変更なし',
  es: 'Sin cambios de pista',
  ar: 'لا تغييرات في المسارات',
);

String m69TimeRangeLine(StudioUiLocale locale, String start, String end) =>
    _pick(
      locale,
      zh: '时间范围：$start – $end',
      en: 'Time range: $start – $end',
      ja: '時間範囲：$start – $end',
      es: 'Rango de tiempo: $start – $end',
      ar: 'النطاق الزمني: $start – $end',
    );

String m69TimeRangeNone(StudioUiLocale locale) => _pick(
  locale,
  zh: '时间范围：无局部区间',
  en: 'Time range: no local span',
  ja: '時間範囲：局所区間なし',
  es: 'Rango de tiempo: sin tramo local',
  ar: 'النطاق الزمني: لا يوجد نطاق محلي',
);

String m69TotalDurationLine(
  StudioUiLocale locale,
  String before,
  String after,
  String delta,
) => _pick(
  locale,
  zh: '总时长：$before → $after ($delta)',
  en: 'Total duration: $before → $after ($delta)',
  ja: '合計時間：$before → $after ($delta)',
  es: 'Duración total: $before → $after ($delta)',
  ar: 'المدة الإجمالية: $before → $after ($delta)',
);

String m69AddedCountPill(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: '新增 $count',
  en: 'Added $count',
  ja: '追加 $count',
  es: 'Añadidos $count',
  ar: 'مضاف $count',
);

String m69ModifiedCountPill(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: '修改 $count',
  en: 'Modified $count',
  ja: '変更 $count',
  es: 'Modificados $count',
  ar: 'معدل $count',
);

String m69RemovedCountPill(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: '移除 $count',
  en: 'Removed $count',
  ja: '削除 $count',
  es: 'Eliminados $count',
  ar: 'محذوف $count',
);

String m69OverflowEntitiesNote(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: '其余 $count 项实体变更已折叠',
  en: '$count additional entity changes collapsed',
  ja: 'ほか $count 件のエンティティ変更を折りたたみ',
  es: '$count cambios adicionales de entidad contraídos',
  ar: 'تم طي $count تغييرات إضافية للكيانات',
);

String m69RevisionConflictBanner(StudioUiLocale locale, Object? currentRev) {
  final revText = currentRev != null
      ? 'r$currentRev'
      : _pick(
          locale,
          zh: '已更新',
          en: 'updated',
          ja: '更新済み',
          es: 'actualizada',
          ar: 'محدثة',
        );
  return _pick(
    locale,
    zh: '时间线在预演后已被手动修改（当前最新修订：$revText），为保护你的编辑已中止写入。请按最新修订重新预演后再确认。',
    en: 'The timeline was edited manually after dry run (latest revision: $revText). Write aborted to protect your edits. Please re-preview on the latest revision before confirming.',
    ja: 'プレビュー後にタイムラインが手動編集されました（最新リビジョン：$revText）。編集保護のため書き込みを中止しました。最新リビジョンで再プレビューしてから確定してください。',
    es: 'La línea de tiempo se editó manualmente tras la simulación (última revisión: $revText). Escritura cancelada para proteger tus ediciones. Vuelve a previsualizar en la última revisión antes de confirmar.',
    ar: 'تم تعديل الخط الزمني يدويًا بعد التشغيل التجريبي (أحدث مراجعة: $revText). تم إيقاف الكتابة لحماية تعديلاتك. يرجى إعادة المعاينة على أحدث مراجعة قبل التأكيد.',
  );
}

String m69StepPill(StudioUiLocale locale, String stepId) => _pick(
  locale,
  zh: '步骤 $stepId',
  en: 'Step $stepId',
  ja: 'ステップ $stepId',
  es: 'Paso $stepId',
  ar: 'الخطوة $stepId',
);

String m69LatestRevPill(StudioUiLocale locale, Object? rev) => _pick(
  locale,
  zh: '最新 r$rev',
  en: 'Latest r$rev',
  ja: '最新 r$rev',
  es: 'Última r$rev',
  ar: 'الأحدث r$rev',
);

String m69RecoverablePill(StudioUiLocale locale, bool recoverable) => recoverable
    ? _pick(
        locale,
        zh: '可恢复',
        en: 'Recoverable',
        ja: '回復可能',
        es: 'Recuperable',
        ar: 'قابل للاسترداد',
      )
    : _pick(
        locale,
        zh: '不可自动恢复',
        en: 'Manual fix required',
        ja: '自動回復不可',
        es: 'No recuperable automáticamente',
        ar: 'غير قابل للاسترداد تلقائيًا',
      );

String m69HintLine(StudioUiLocale locale, String hint) => _pick(
  locale,
  zh: '建议：$hint',
  en: 'Hint: $hint',
  ja: 'ヒント：$hint',
  es: 'Sugerencia: $hint',
  ar: 'تلميح: $hint',
);

String m69AppliedHistoryHeader(StudioUiLocale locale, int count) => _pick(
  locale,
  zh: '已应用操作记录（最近 $count 条）',
  en: 'Applied edit history (latest $count)',
  ja: '適用済み操作履歴（直近 $count 件）',
  es: 'Historial de cambios aplicados (últimos $count)',
  ar: 'سجل التعديلات المطبقة (أحدث $count)',
);

String m69UndoThisStep(StudioUiLocale locale) => _pick(
  locale,
  zh: '一键撤销此步',
  en: 'Undo this step',
  ja: 'この操作を元に戻す',
  es: 'Deshacer este paso',
  ar: 'تراجع عن هذه الخطوة',
);

String m69HistoryEntrySubtitle(
  StudioUiLocale locale, {
  required String capabilitySummary,
  required int affectedCount,
  required BigInt appliedRevision,
}) => _pick(
  locale,
  zh: '$capabilitySummary · 影响 $affectedCount 项 · rev $appliedRevision',
  en: '$capabilitySummary · $affectedCount affected · rev $appliedRevision',
  ja: '$capabilitySummary · 影響 $affectedCount 件 · rev $appliedRevision',
  es: '$capabilitySummary · $affectedCount afectados · rev $appliedRevision',
  ar: '$capabilitySummary · تأثر $affectedCount عنصر · rev $appliedRevision',
);

/// 29 approval-validation error messages keyed by their legacy `CODE: zh-CN`
/// string so callers keep 100% backward-compatible return values while the
/// approval card and history strip hot-switch them across all 5 locales while
/// preserving every technical error code prefix verbatim.
const Map<String, ({String en, String ja, String es, String ar})>
_kM69ApprovalErrorTable = {
  'WORKBENCH_PORT_REQUIRED: 外部端口不支持会话剪贴板粘贴': (
    en: 'WORKBENCH_PORT_REQUIRED: External port does not support session clipboard paste',
    ja: 'WORKBENCH_PORT_REQUIRED: 外部ポートはセッションクリップボード貼り付け非対応です',
    es: 'WORKBENCH_PORT_REQUIRED: El puerto externo no admite pegar desde el portapapeles de sesión',
    ar: 'WORKBENCH_PORT_REQUIRED: المنفذ الخارجي لا يدعم اللصق من حافظة الجلسة',
  ),
  'CLIPBOARD_EMPTY: 会话剪贴板为空或不属于当前工程': (
    en: 'CLIPBOARD_EMPTY: Session clipboard is empty or belongs to another project',
    ja: 'CLIPBOARD_EMPTY: セッションクリップボードが空、または現在のプロジェクトに属していません',
    es: 'CLIPBOARD_EMPTY: El portapapeles de sesión está vacío o pertenece a otro proyecto',
    ar: 'CLIPBOARD_EMPTY: حافظة الجلسة فارغة أو لا تنتمي إلى المشروع الحالي',
  ),
  'CLIPBOARD_DRIFT: 审批前剪贴板内容、序号或所属工程已变化，请重新预览': (
    en: 'CLIPBOARD_DRIFT: Clipboard content, sequence, or project changed before approval; please re-preview',
    ja: 'CLIPBOARD_DRIFT: 承認前にクリップボード内容・連番・対象プロジェクトが変化しました。再プレビューしてください',
    es: 'CLIPBOARD_DRIFT: El contenido, secuencia o proyecto del portapapeles cambió antes de aprobar; vuelve a previsualizar',
    ar: 'CLIPBOARD_DRIFT: تغيّر محتوى الحافظة أو تسلسلها أو مشروعها قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'CLIPBOARD_DRIFT: 粘贴载荷与当前会话剪贴板不一致': (
    en: 'CLIPBOARD_DRIFT: Paste payload does not match current session clipboard',
    ja: 'CLIPBOARD_DRIFT: 貼り付けペイロードが現在のセッションクリップボードと一致しません',
    es: 'CLIPBOARD_DRIFT: La carga de pegado no coincide con el portapapeles de sesión actual',
    ar: 'CLIPBOARD_DRIFT: حمولة اللصق لا تطابق حافظة الجلسة الحالية',
  ),
  'WORKBENCH_PORT_REQUIRED: 外部端口不支持嵌套写回': (
    en: 'WORKBENCH_PORT_REQUIRED: External port does not support nested writeback',
    ja: 'WORKBENCH_PORT_REQUIRED: 外部ポートはネスト書き戻し非対応です',
    es: 'WORKBENCH_PORT_REQUIRED: El puerto externo no admite escritura anidada',
    ar: 'WORKBENCH_PORT_REQUIRED: المنفذ الخارجي لا يدعم الكتابة الراجعة المتداخلة',
  ),
  'NOT_IN_NESTED_SEQUENCE: 当前未进入嵌套子序列': (
    en: 'NOT_IN_NESTED_SEQUENCE: Not currently inside a nested subsequence',
    ja: 'NOT_IN_NESTED_SEQUENCE: 現在ネストされたサブシーケンスに入っていません',
    es: 'NOT_IN_NESTED_SEQUENCE: Actualmente no estás dentro de una subsecuencia anidada',
    ar: 'NOT_IN_NESTED_SEQUENCE: لست حاليًا داخل تسلسل فرعي متداخل',
  ),
  'NESTED_STATE_DRIFT: 缺少嵌套写回预览绑定快照，请重新预览': (
    en: 'NESTED_STATE_DRIFT: Missing nested writeback preview snapshot; please re-preview',
    ja: 'NESTED_STATE_DRIFT: ネスト書き戻しプレビューのスナップショットがありません。再プレビューしてください',
    es: 'NESTED_STATE_DRIFT: Falta la instantánea de vista previa de escritura anidada; vuelve a previsualizar',
    ar: 'NESTED_STATE_DRIFT: لقطة معاينة الكتابة الراجعة المتداخلة مفقودة؛ يرجى إعادة المعاينة',
  ),
  'NESTED_STATE_DRIFT: 审批前嵌套子序列状态或工作副本已变化，请重新预览': (
    en: 'NESTED_STATE_DRIFT: Nested subsequence state or working copy changed before approval; please re-preview',
    ja: 'NESTED_STATE_DRIFT: 承認前にネストサブシーケンス状態または作業コピーが変化しました。再プレビューしてください',
    es: 'NESTED_STATE_DRIFT: El estado o la copia de trabajo de la subsecuencia anidada cambió antes de aprobar; vuelve a previsualizar',
    ar: 'NESTED_STATE_DRIFT: تغيّرت حالة التسلسل الفرعي المتداخل أو نسخته العاملة قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'NESTED_STATE_DRIFT: 审批前嵌套子序列时长变化状态已改变，请重新预览': (
    en: 'NESTED_STATE_DRIFT: Nested subsequence duration-change state changed before approval; please re-preview',
    ja: 'NESTED_STATE_DRIFT: 承認前にネストサブシーケンスの長さ変更状態が変化しました。再プレビューしてください',
    es: 'NESTED_STATE_DRIFT: El estado de cambio de duración de la subsecuencia anidada cambió antes de aprobar; vuelve a previsualizar',
    ar: 'NESTED_STATE_DRIFT: تغيّرت حالة تغيير مدة التسلسل الفرعي المتداخل قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'NESTED_STATE_DRIFT: 审批前嵌套时长策略已变化，请重新预览': (
    en: 'NESTED_STATE_DRIFT: Nested duration policy changed before approval; please re-preview',
    ja: 'NESTED_STATE_DRIFT: 承認前にネスト長さポリシーが変化しました。再プレビューしてください',
    es: 'NESTED_STATE_DRIFT: La política de duración anidada cambió antes de aprobar; vuelve a previsualizar',
    ar: 'NESTED_STATE_DRIFT: تغيّرت سياسة المدة المتداخلة قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'NESTED_STATE_DRIFT: 审批前嵌套各层时长策略已变化，请重新预览': (
    en: 'NESTED_STATE_DRIFT: Nested layer duration policies changed before approval; please re-preview',
    ja: 'NESTED_STATE_DRIFT: 承認前にネスト各層の長さポリシーが変化しました。再プレビューしてください',
    es: 'NESTED_STATE_DRIFT: Las políticas de duración de las capas anidadas cambiaron antes de aprobar; vuelve a previsualizar',
    ar: 'NESTED_STATE_DRIFT: تغيّرت سياسات مدة الطبقات المتداخلة قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'NESTED_STATE_DRIFT: 审批前嵌套路径或 pinnedVersion 已变化，请重新预览': (
    en: 'NESTED_STATE_DRIFT: Nested path or pinnedVersion changed before approval; please re-preview',
    ja: 'NESTED_STATE_DRIFT: 承認前にネストパスまたは pinnedVersion が変化しました。再プレビューしてください',
    es: 'NESTED_STATE_DRIFT: La ruta anidada o pinnedVersion cambió antes de aprobar; vuelve a previsualizar',
    ar: 'NESTED_STATE_DRIFT: تغيّر المسار المتداخل أو pinnedVersion قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'WORKBENCH_PORT_REQUIRED: 外部端口不支持追加素材箱音频资产': (
    en: 'WORKBENCH_PORT_REQUIRED: External port does not support appending media-bin audio assets',
    ja: 'WORKBENCH_PORT_REQUIRED: 外部ポートはメディアビン音声アセット追加非対応です',
    es: 'WORKBENCH_PORT_REQUIRED: El puerto externo no admite agregar activos de audio de la biblioteca',
    ar: 'WORKBENCH_PORT_REQUIRED: المنفذ الخارجي لا يدعم إلحاق أصول الصوت من مكتبة الوسائط',
  ),
  'PANEL_SESSION_ACTIVE: 工作台面板会话正在编辑中，请先应用或取消面板': (
    en: 'PANEL_SESSION_ACTIVE: A workbench panel edit session is active; apply or cancel it first',
    ja: 'PANEL_SESSION_ACTIVE: ワークベンチのパネル編集セッションが進行中です。先に適用またはキャンセルしてください',
    es: 'PANEL_SESSION_ACTIVE: Hay una sesión de edición de panel activa; aplícala o cancélala primero',
    ar: 'PANEL_SESSION_ACTIVE: توجد جلسة تحرير لوحة نشطة؛ يرجى تطبيقها أو إلغاؤها أولاً',
  ),
  'NESTED_SEQUENCE_ACTIVE: 当前处于嵌套子序列编辑中，不能追加音频资产': (
    en: 'NESTED_SEQUENCE_ACTIVE: Cannot append audio assets while editing a nested subsequence',
    ja: 'NESTED_SEQUENCE_ACTIVE: ネストサブシーケンス編集中は音声アセットを追加できません',
    es: 'NESTED_SEQUENCE_ACTIVE: No se pueden agregar activos de audio mientras editas una subsecuencia anidada',
    ar: 'NESTED_SEQUENCE_ACTIVE: لا يمكن إلحاق أصول صوتية أثناء تحرير تسلسل فرعي متداخل',
  ),
  'AUDIO_APPROVAL_DRIFT: 缺少追加音频预览绑定快照，请重新预览': (
    en: 'AUDIO_APPROVAL_DRIFT: Missing audio append preview snapshot; please re-preview',
    ja: 'AUDIO_APPROVAL_DRIFT: 音声追加プレビューのバインドスナップショットがありません。再プレビューしてください',
    es: 'AUDIO_APPROVAL_DRIFT: Falta la instantánea de vista previa para agregar audio; vuelve a previsualizar',
    ar: 'AUDIO_APPROVAL_DRIFT: لقطة معاينة إلحاق الصوت مفقودة؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_RIGHTS_UNATTESTED: 请先在页内勾选确认有权在本工程中编辑并导出该音频': (
    en: 'AUDIO_RIGHTS_UNATTESTED: Please check the inline box to confirm rights to edit and export this audio',
    ja: 'AUDIO_RIGHTS_UNATTESTED: 本プロジェクトで音声を編集・書き出す権利があることをチェックボックスで確認してください',
    es: 'AUDIO_RIGHTS_UNATTESTED: Marca primero la casilla para confirmar los derechos de edición y exportación de este audio',
    ar: 'AUDIO_RIGHTS_UNATTESTED: يرجى تحديد خانة التأكيد أولاً لإثبات حقوق تحرير وتصدير هذا الصوت',
  ),
  'AUDIO_APPROVAL_DRIFT: 审批前草稿、工程代次或修订号已变化，请重新预览': (
    en: 'AUDIO_APPROVAL_DRIFT: Draft, project generation, or revision changed before approval; please re-preview',
    ja: 'AUDIO_APPROVAL_DRIFT: 承認前に下書き・世代・リビジョンが変化しました。再プレビューしてください',
    es: 'AUDIO_APPROVAL_DRIFT: El borrador, la generación o la revisión del proyecto cambió antes de aprobar; vuelve a previsualizar',
    ar: 'AUDIO_APPROVAL_DRIFT: تغيّرت المسودة أو جيل المشروع أو المراجعة قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_APPROVAL_DRIFT: 审批前素材箱条目已不存在，请重新预览': (
    en: 'AUDIO_APPROVAL_DRIFT: Media-bin item no longer exists before approval; please re-preview',
    ja: 'AUDIO_APPROVAL_DRIFT: 承認前にメディアビン項目が存在しなくなりました。再プレビューしてください',
    es: 'AUDIO_APPROVAL_DRIFT: El elemento de la biblioteca ya no existe antes de aprobar; vuelve a previsualizar',
    ar: 'AUDIO_APPROVAL_DRIFT: لم يعد عنصر مكتبة الوسائط موجودًا قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_APPROVAL_DRIFT: 审批前素材状态或哈希已变化，请重新预览': (
    en: 'AUDIO_APPROVAL_DRIFT: Media item state or hash changed before approval; please re-preview',
    ja: 'AUDIO_APPROVAL_DRIFT: 承認前に素材状態またはハッシュが変化しました。再プレビューしてください',
    es: 'AUDIO_APPROVAL_DRIFT: El estado o hash del elemento multimedia cambió antes de aprobar; vuelve a previsualizar',
    ar: 'AUDIO_APPROVAL_DRIFT: تغيّرت حالة الوسائط أو بصمتها قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_BYTES_UNAVAILABLE: 应用前音频字节为空，请重新预览': (
    en: 'AUDIO_BYTES_UNAVAILABLE: Audio bytes are empty before apply; please re-preview',
    ja: 'AUDIO_BYTES_UNAVAILABLE: 適用前の音声バイトが空です。再プレビューしてください',
    es: 'AUDIO_BYTES_UNAVAILABLE: Los bytes de audio están vacíos antes de aplicar; vuelve a previsualizar',
    ar: 'AUDIO_BYTES_UNAVAILABLE: بايتات الصوت فارغة قبل التطبيق؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_BYTES_HASH_MISMATCH: 应用前重算字节哈希或长度与预览不一致，请重新预览': (
    en: 'AUDIO_BYTES_HASH_MISMATCH: Recomputed byte hash or length mismatches preview; please re-preview',
    ja: 'AUDIO_BYTES_HASH_MISMATCH: 適用前に再計算したハッシュまたは長さがプレビューと一致しません。再プレビューしてください',
    es: 'AUDIO_BYTES_HASH_MISMATCH: El hash o la longitud recalculada no coincide con la vista previa; vuelve a previsualizar',
    ar: 'AUDIO_BYTES_HASH_MISMATCH: بصمة البايتات أو طولها المعاد حسابها لا يطابق المعاينة؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_MIME_UNRECOGNIZED: 应用前音频文件签名与预览不一致，请重新预览': (
    en: 'AUDIO_MIME_UNRECOGNIZED: Audio file signature mismatches preview before apply; please re-preview',
    ja: 'AUDIO_MIME_UNRECOGNIZED: 適用前の音声ファイル署名がプレビューと一致しません。再プレビューしてください',
    es: 'AUDIO_MIME_UNRECOGNIZED: La firma del archivo de audio no coincide con la vista previa; vuelve a previsualizar',
    ar: 'AUDIO_MIME_UNRECOGNIZED: توقيع ملف الصوت لا يطابق المعاينة قبل التطبيق؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_APPROVAL_DRIFT: 审批前目标音轨已变化，请重新预览': (
    en: 'AUDIO_APPROVAL_DRIFT: Target audio track changed before approval; please re-preview',
    ja: 'AUDIO_APPROVAL_DRIFT: 承認前に対象音声トラックが変化しました。再プレビューしてください',
    es: 'AUDIO_APPROVAL_DRIFT: La pista de audio de destino cambió antes de aprobar; vuelve a previsualizar',
    ar: 'AUDIO_APPROVAL_DRIFT: تغيّر مسار الصوت المستهدف قبل الموافقة؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_APPROVAL_DRIFT: 音频 blob 载荷与预览绑定不一致，请重新预览': (
    en: 'AUDIO_APPROVAL_DRIFT: Audio blob payload mismatches preview binding; please re-preview',
    ja: 'AUDIO_APPROVAL_DRIFT: 音声 blob ペイロードがプレビューバインドと一致しません。再プレビューしてください',
    es: 'AUDIO_APPROVAL_DRIFT: La carga blob de audio no coincide con el enlace de vista previa; vuelve a previsualizar',
    ar: 'AUDIO_APPROVAL_DRIFT: حمولة blob الصوتية لا تطابق ربط المعاينة؛ يرجى إعادة المعاينة',
  ),
  'AUDIO_RIGHTS_UNATTESTED: 版权记录必须为用户确认且 verified=false': (
    en: 'AUDIO_RIGHTS_UNATTESTED: Rights record must be user-attested with verified=false',
    ja: 'AUDIO_RIGHTS_UNATTESTED: 権利記録はユーザー確認済みかつ verified=false である必要があります',
    es: 'AUDIO_RIGHTS_UNATTESTED: El registro de derechos debe estar confirmado por el usuario con verified=false',
    ar: 'AUDIO_RIGHTS_UNATTESTED: يجب أن يكون سجل الحقوق مؤكدًا من المستخدم مع verified=false',
  ),
  'AUDIO_RIGHTS_UNATTESTED: 请先确认编辑与导出授权后再应用': (
    en: 'AUDIO_RIGHTS_UNATTESTED: Please confirm edit and export authorization before applying',
    ja: 'AUDIO_RIGHTS_UNATTESTED: 適用前に編集および書き出し権限を確認してください',
    es: 'AUDIO_RIGHTS_UNATTESTED: Confirma primero la autorización de edición y exportación antes de aplicar',
    ar: 'AUDIO_RIGHTS_UNATTESTED: يرجى تأكيد تفويض التحرير والتصدير قبل التطبيق',
  ),
  'AUDIO_BYTES_UNAVAILABLE: 应用前无法重新读取音频真实字节，请重新预览': (
    en: 'AUDIO_BYTES_UNAVAILABLE: Unable to re-read actual audio bytes before apply; please re-preview',
    ja: 'AUDIO_BYTES_UNAVAILABLE: 適用前に実音声バイトを再読み込みできませんでした。再プレビューしてください',
    es: 'AUDIO_BYTES_UNAVAILABLE: No se pudieron volver a leer los bytes de audio antes de aplicar; vuelve a previsualizar',
    ar: 'AUDIO_BYTES_UNAVAILABLE: تعذر إعادة قراءة بايتات الصوت الفعلية قبل التطبيق؛ يرجى إعادة المعاينة',
  ),
};

const List<String> _kM69ApprovalErrorKeys = [
  'WORKBENCH_PORT_REQUIRED: 外部端口不支持会话剪贴板粘贴',
  'CLIPBOARD_EMPTY: 会话剪贴板为空或不属于当前工程',
  'CLIPBOARD_DRIFT: 审批前剪贴板内容、序号或所属工程已变化，请重新预览',
  'CLIPBOARD_DRIFT: 粘贴载荷与当前会话剪贴板不一致',
  'WORKBENCH_PORT_REQUIRED: 外部端口不支持嵌套写回',
  'NOT_IN_NESTED_SEQUENCE: 当前未进入嵌套子序列',
  'NESTED_STATE_DRIFT: 缺少嵌套写回预览绑定快照，请重新预览',
  'NESTED_STATE_DRIFT: 审批前嵌套子序列状态或工作副本已变化，请重新预览',
  'NESTED_STATE_DRIFT: 审批前嵌套子序列时长变化状态已改变，请重新预览',
  'NESTED_STATE_DRIFT: 审批前嵌套时长策略已变化，请重新预览',
  'NESTED_STATE_DRIFT: 审批前嵌套各层时长策略已变化，请重新预览',
  'NESTED_STATE_DRIFT: 审批前嵌套路径或 pinnedVersion 已变化，请重新预览',
  'WORKBENCH_PORT_REQUIRED: 外部端口不支持追加素材箱音频资产',
  'PANEL_SESSION_ACTIVE: 工作台面板会话正在编辑中，请先应用或取消面板',
  'NESTED_SEQUENCE_ACTIVE: 当前处于嵌套子序列编辑中，不能追加音频资产',
  'AUDIO_APPROVAL_DRIFT: 缺少追加音频预览绑定快照，请重新预览',
  'AUDIO_RIGHTS_UNATTESTED: 请先在页内勾选确认有权在本工程中编辑并导出该音频',
  'AUDIO_APPROVAL_DRIFT: 审批前草稿、工程代次或修订号已变化，请重新预览',
  'AUDIO_APPROVAL_DRIFT: 审批前素材箱条目已不存在，请重新预览',
  'AUDIO_APPROVAL_DRIFT: 审批前素材状态或哈希已变化，请重新预览',
  'AUDIO_BYTES_UNAVAILABLE: 应用前音频字节为空，请重新预览',
  'AUDIO_BYTES_HASH_MISMATCH: 应用前重算字节哈希或长度与预览不一致，请重新预览',
  'AUDIO_MIME_UNRECOGNIZED: 应用前音频文件签名与预览不一致，请重新预览',
  'AUDIO_APPROVAL_DRIFT: 审批前目标音轨已变化，请重新预览',
  'AUDIO_APPROVAL_DRIFT: 音频 blob 载荷与预览绑定不一致，请重新预览',
  'AUDIO_RIGHTS_UNATTESTED: 版权记录必须为用户确认且 verified=false',
  'AUDIO_RIGHTS_UNATTESTED: 请先确认编辑与导出授权后再应用',
  'AUDIO_BYTES_UNAVAILABLE: 应用前无法重新读取音频真实字节，请重新预览',
];

String m69ApprovalErrorByIndex(int index) => _kM69ApprovalErrorKeys[index];

String m69LocalizeApprovalErrorMessage(StudioUiLocale locale, String raw) {
  if (locale == StudioUiLocale.zhHans) return raw;
  final entry = _kM69ApprovalErrorTable[raw];
  if (entry == null) return raw;
  return switch (locale) {
    StudioUiLocale.zhHans => raw,
    StudioUiLocale.en => entry.en,
    StudioUiLocale.ja => entry.ja,
    StudioUiLocale.es => entry.es,
    StudioUiLocale.ar => entry.ar,
  };
}
