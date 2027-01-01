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
