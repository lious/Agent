/// Slice M66: 5-locale (zh-CN / en / ja / es / ar+RTL) localized strings for:
/// 1. `art_reachability_surfaces.dart`
/// 2. `prefab_shell_wiring.dart`
/// 3. `studio_workbench_inspector.dart`
/// 4. `inspector_section_accordion.dart`
///
/// Pure Flutter/Dart, Web-safe (no `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`,
/// no `package:flutter/material.dart`, no `runtimeType.toString()`).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

/// Resolves the active locale from [WorkbenchLocaleScope], defaulting to
/// [StudioUiLocale.zhHans] when no scope is mounted so legacy callers remain
/// 100% backward-compatible.
StudioUiLocale m66LocaleOf(BuildContext context) {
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

// ---------------------------------------------------------------------------
// 1. prefab_shell_wiring.dart
// ---------------------------------------------------------------------------

/// Default zh-CN prefab lane labels (re-exported by `prefab_shell_wiring.dart`
/// as `shellPrefabLaneLabels` for backward compatibility).
const m66ShellPrefabLaneLabels = <String, String>{
  'all': '全部',
  'lutCube': '滤镜',
  'sticker': '贴纸',
  'captionStyle': '花字',
  'transitionPreset': '转场',
  'playCover': '模板',
  'lookView': '角色外观',
  'playScene': '场景背景',
  'playProp': '道具贴片',
  'appVisual': '应用视觉',
};

// ---------------------------------------------------------------------------
// 2. inspector_section_accordion.dart
// ---------------------------------------------------------------------------

String m66AccordionSearchHint(StudioUiLocale locale) => _pick(
  locale,
  zh: '搜索动效、蒙版、几何、模糊或转场…',
  en: 'Search motion, mask, geometry, blur, or transitions…',
  ja: 'モーション・マスク・変形・ぼかし・トランジションを検索…',
  es: 'Buscar movimiento, máscara, geometría, desenfoque o transiciones…',
  ar: 'ابحث عن الحركة أو القناع أو الهندسة أو التمويه أو الانتقالات…',
);

String m66AccordionClearSearchTooltip(StudioUiLocale locale) => _pick(
  locale,
  zh: '清空检索',
  en: 'Clear search',
  ja: '検索をクリア',
  es: 'Limpiar búsqueda',
  ar: 'مسح البحث',
);

String m66AccordionShowingCount(
  StudioUiLocale locale,
  int visible,
  int total,
) => _pick(
  locale,
  zh: '显示 $visible/$total 组',
  en: 'Showing $visible/$total groups',
  ja: '$visible/$total グループを表示中',
  es: 'Mostrando $visible/$total grupos',
  ar: 'عرض $visible/$total مجموعات',
);

String m66AccordionToggleAll(StudioUiLocale locale, {required bool anyExpanded}) =>
    anyExpanded
        ? _pick(
            locale,
            zh: '全部折叠',
            en: 'Collapse all',
            ja: 'すべて折りたたむ',
            es: 'Contraer todo',
            ar: 'طي الكل',
          )
        : _pick(
            locale,
            zh: '全部展开',
            en: 'Expand all',
            ja: 'すべて展開',
            es: 'Expandir todo',
            ar: 'توسيع الكل',
          );

String m66AccordionEmpty(StudioUiLocale locale) => _pick(
  locale,
  zh: '未找到匹配的检查器分组',
  en: 'No matching inspector groups found',
  ja: '一致するインスペクターグループが見つかりません',
  es: 'No se encontraron grupos del inspector coincidentes',
  ar: 'لم يتم العثور على مجموعات فاحص مطابقة',
);

String m66AccordionClearFilter(StudioUiLocale locale) => _pick(
  locale,
  zh: '清空筛选',
  en: 'Clear filter',
  ja: 'フィルターをクリア',
  es: 'Limpiar filtro',
  ar: 'مسح التصفية',
);

// ---------------------------------------------------------------------------
// 3. studio_workbench_inspector.dart
// ---------------------------------------------------------------------------

String m66SliderName(StudioUiLocale locale, String label) {
  return switch (label) {
    'Scale' => _pick(
      locale,
      zh: '缩放',
      en: 'Scale',
      ja: 'スケール',
      es: 'Escala',
      ar: 'المقياس',
    ),
    'Rotation' => _pick(
      locale,
      zh: '旋转',
      en: 'Rotation',
      ja: '回転',
      es: 'Rotación',
      ar: 'التدوير',
    ),
    'Position X' => _pick(
      locale,
      zh: '水平位置',
      en: 'Position X',
      ja: '水平位置',
      es: 'Posición X',
      ar: 'الموضع الأفقي',
    ),
    'Position Y' => _pick(
      locale,
      zh: '垂直位置',
      en: 'Position Y',
      ja: '垂直位置',
      es: 'Posición Y',
      ar: 'الموضع العمودي',
    ),
    'Opacity' => _pick(
      locale,
      zh: '不透明度',
      en: 'Opacity',
      ja: '不透明度',
      es: 'Opacidad',
      ar: 'الشفافية',
    ),
    'Clip gain' => _pick(
      locale,
      zh: '片段增益',
      en: 'Clip gain',
      ja: 'クリップゲイン',
      es: 'Ganancia del clip',
      ar: 'كسب المقطع',
    ),
    _ => label,
  };
}

String m66SliderDragLabel(
  StudioUiLocale locale, {
  required String rawLabel,
  required bool isKnown,
}) {
  final localized = m66SliderName(locale, rawLabel);
  if (locale == StudioUiLocale.zhHans) {
    return isKnown ? '调整$localized' : '调整 $rawLabel';
  }
  return _pick(
    locale,
    zh: '调整$localized',
    en: 'Adjust $localized',
    ja: '$localizedを調整',
    es: 'Ajustar $localized',
    ar: 'ضبط $localized',
  );
}

String m66SliderDiscreteLabel(
  StudioUiLocale locale, {
  required String rawLabel,
  required bool isKnown,
}) {
  final localized = m66SliderName(locale, rawLabel);
  if (locale == StudioUiLocale.zhHans) {
    return isKnown ? '微调$localized' : '微调 $rawLabel';
  }
  return _pick(
    locale,
    zh: '微调$localized',
    en: 'Nudge $localized',
    ja: '$localizedを微調整',
    es: 'Ajuste fino de $localized',
    ar: 'تعديل دقيق لـ $localized',
  );
}

String m66SliderIdleHint(StudioUiLocale locale, String rawLabel) {
  final localized = m66SliderName(locale, rawLabel);
  return _pick(
    locale,
    zh: '拖动或使用方向键调整$localized',
    en: 'Drag or use arrow keys to adjust $localized',
    ja: 'ドラッグまたは矢印キーで$localizedを調整',
    es: 'Arrastra o usa las flechas para ajustar $localized',
    ar: 'اسحب أو استخدم مفاتيح الأسهم لضبط $localized',
  );
}

String m66SliderCancelled(StudioUiLocale locale, String actionLabel) => _pick(
  locale,
  zh: '已取消$actionLabel',
  en: 'Cancelled $actionLabel',
  ja: '$actionLabelをキャンセルしました',
  es: 'Cancelado: $actionLabel',
  ar: 'تم إلغاء $actionLabel',
);

// ---------------------------------------------------------------------------
// 4. art_reachability_surfaces.dart
// ---------------------------------------------------------------------------

String m66BackHomeTooltip(StudioUiLocale locale) => _pick(
  locale,
  zh: '返回首页',
  en: 'Back to Home',
  ja: 'ホームに戻る',
  es: 'Volver al inicio',
  ar: 'العودة إلى الرئيسية',
);

String m66DefaultSessionTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '默认会话',
  en: 'Default session',
  ja: 'デフォルトセッション',
  es: 'Sesión predeterminada',
  ar: 'الجلسة الافتراضية',
);

String m66SessionTitle(StudioUiLocale locale, int index) => _pick(
  locale,
  zh: '会话 $index',
  en: 'Session $index',
  ja: 'セッション $index',
  es: 'Sesión $index',
  ar: 'الجلسة $index',
);

String m66AgentUndoPanelActive(StudioUiLocale locale) => _pick(
  locale,
  zh: '工作台面板会话正在编辑中（PANEL_SESSION_ACTIVE），请先应用或取消面板后再撤销。',
  en: 'A workbench panel session is active (PANEL_SESSION_ACTIVE). Apply or cancel it before undoing.',
  ja: 'ワークベンチのパネル編集中（PANEL_SESSION_ACTIVE）です。適用またはキャンセル後に元に戻してください。',
  es: 'Hay una sesión de panel activa (PANEL_SESSION_ACTIVE). Aplícala o cancélala antes de deshacer.',
  ar: 'توجد جلسة لوحة نشطة (PANEL_SESSION_ACTIVE). طبّقها أو ألغها قبل التراجع.',
);

String m66AgentUndoNothing(StudioUiLocale locale) => _pick(
  locale,
  zh: '当前没有可撤销的历史记录（NOTHING_TO_UNDO）。',
  en: 'There is no history to undo (NOTHING_TO_UNDO).',
  ja: '元に戻せる履歴がありません（NOTHING_TO_UNDO）。',
  es: 'No hay historial para deshacer (NOTHING_TO_UNDO).',
  ar: 'لا يوجد سجل للتراجع عنه (NOTHING_TO_UNDO).',
);

String m66AgentUndoRejected(StudioUiLocale locale, String code) => _pick(
  locale,
  zh: '撤销被拒绝（$code），工程未改动。',
  en: 'Undo rejected ($code); project unchanged.',
  ja: '元に戻す操作が拒否されました（$code）。プロジェクトは変更されていません。',
  es: 'Deshacer rechazado ($code); el proyecto no cambió.',
  ar: 'تم رفض التراجع ($code)؛ لم يتغير المشروع.',
);

String m66AgentUndoIncomplete(StudioUiLocale locale) => _pick(
  locale,
  zh: '撤销未完成，工程未改动。',
  en: 'Undo did not complete; project unchanged.',
  ja: '元に戻す操作を完了できませんでした。プロジェクトは変更されていません。',
  es: 'No se completó deshacer; el proyecto no cambió.',
  ar: 'لم يكتمل التراجع؛ لم يتغير المشروع.',
);

String m66QuickPromptLabel(StudioUiLocale locale, String keyId) =>
    switch (keyId) {
      'caption' => _pick(
        locale,
        zh: '播放头加字幕',
        en: 'Add caption at playhead',
        ja: '再生位置に字幕を追加',
        es: 'Añadir subtítulo en el cabezal',
        ar: 'إضافة ترجمة عند مؤشر التشغيل',
      ),
      'marker' => _pick(
        locale,
        zh: '播放头打点',
        en: 'Add marker at playhead',
        ja: '再生位置にマーカーを追加',
        es: 'Añadir marcador en el cabezal',
        ar: 'إضافة علامة عند مؤشر التشغيل',
      ),
      'split' => _pick(
        locale,
        zh: '播放头切分',
        en: 'Split at playhead',
        ja: '再生位置で分割',
        es: 'Dividir en el cabezal',
        ar: 'تقسيم عند مؤشر التشغيل',
      ),
      'gain' => _pick(
        locale,
        zh: '压低音频增益',
        en: 'Lower audio gain',
        ja: 'オーディオゲインを下げる',
        es: 'Bajar ganancia de audio',
        ar: 'خفض كسب الصوت',
      ),
      'rename' => _pick(
        locale,
        zh: '重命名工程',
        en: 'Rename project',
        ja: 'プロジェクト名を変更',
        es: 'Renombrar proyecto',
        ar: 'إعادة تسمية المشروع',
      ),
      _ => keyId,
    };

String m66QuickPromptText(StudioUiLocale locale, String keyId) =>
    switch (keyId) {
      'caption' => _pick(
        locale,
        zh: '加一条字幕：开场字幕',
        en: 'Add a caption: Opening title',
        ja: '字幕を追加：オープニング字幕',
        es: 'Añadir subtítulo: Título inicial',
        ar: 'أضف ترجمة: عنوان افتتاحي',
      ),
      'marker' => _pick(
        locale,
        zh: '在播放头打点标记：转场点',
        en: 'Add marker at playhead: Transition point',
        ja: '再生位置にマーカーを追加：トランジション地点',
        es: 'Añadir marcador en el cabezal: Punto de transición',
        ar: 'أضف علامة عند مؤشر التشغيل: نقطة الانتقال',
      ),
      'split' => _pick(
        locale,
        zh: '在播放头切分',
        en: 'Split at playhead',
        ja: '再生位置で分割',
        es: 'Dividir en el cabezal',
        ar: 'قسّم عند مؤشر التشغيل',
      ),
      'gain' => _pick(
        locale,
        zh: '降低音频增益',
        en: 'Lower audio gain',
        ja: 'オーディオゲインを下げる',
        es: 'Reducir ganancia de audio',
        ar: 'اخفض كسب الصوت',
      ),
      'rename' => _pick(
        locale,
        zh: '重命名工程：剪辑成片',
        en: 'Rename project: Final Cut',
        ja: 'プロジェクト名を変更：完成編集',
        es: 'Renombrar proyecto: Montaje final',
        ar: 'أعد تسمية المشروع: المونتاج النهائي',
      ),
      _ => keyId,
    };

String m66AgentChatTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: 'Agent 对话',
  en: 'Agent Chat',
  ja: 'エージェントチャット',
  es: 'Chat del agente',
  ar: 'محادثة الوكيل',
);

String m66AgentChatHonesty(StudioUiLocale locale) => _pick(
  locale,
  zh: '确认前不写时间线 · 禁止自动写回',
  en: 'No timeline writes before confirmation · Auto write-back disabled',
  ja: '確認前はタイムライン未書き込み・自動反映禁止',
  es: 'Sin escritura en la línea de tiempo antes de confirmar · Sin autoaplicado',
  ar: 'لا كتابة على الخط الزمني قبل التأكيد · تعطيل التطبيق التلقائي',
);

String m66NewSession(StudioUiLocale locale) => _pick(
  locale,
  zh: '新建会话',
  en: 'New session',
  ja: '新しいセッション',
  es: 'Nueva sesión',
  ar: 'جلسة جديدة',
);

String m66ConversationAndProposals(StudioUiLocale locale) => _pick(
  locale,
  zh: '对话与提案',
  en: 'Conversation & Proposals',
  ja: '会話と提案',
  es: 'Conversación y propuestas',
  ar: 'المحادثة والمقترحات',
);

String m66AgentPromptHint(StudioUiLocale locale) => _pick(
  locale,
  zh: '描述想改的剪辑意图…',
  en: 'Describe the edit you want to make…',
  ja: '編集したい内容を入力…',
  es: 'Describe la edición que deseas hacer…',
  ar: 'صف التعديل الذي تريد إجراءه…',
);

String m66PutInCandidate(StudioUiLocale locale) => _pick(
  locale,
  zh: '放入候选',
  en: 'Queue candidate',
  ja: '候補に追加',
  es: 'Poner en candidatos',
  ar: 'إضافة إلى المرشحين',
);

String m66Confirm(StudioUiLocale locale) => _pick(
  locale,
  zh: '确认',
  en: 'Confirm',
  ja: '確認',
  es: 'Confirmar',
  ar: 'تأكيد',
);

String m66Reject(StudioUiLocale locale) => _pick(
  locale,
  zh: '拒绝',
  en: 'Reject',
  ja: '却下',
  es: 'Rechazar',
  ar: 'رفض',
);

String m66NoProposalTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '还没有提案',
  en: 'No proposals yet',
  ja: '提案はまだありません',
  es: 'Aún no hay propuestas',
  ar: 'لا توجد مقترحات بعد',
);

String m66NoProposalBody(StudioUiLocale locale) => _pick(
  locale,
  zh: '输入意图后点「放入候选」。确认前不会写入时间线。',
  en: 'Enter an intent and choose "Queue candidate". Nothing writes to the timeline until confirmed.',
  ja: '意図を入力して「候補に追加」を押してください。確認前はタイムラインに書き込まれません。',
  es: 'Escribe tu intención y pulsa "Poner en candidatos". No se escribe en la línea de tiempo antes de confirmar.',
  ar: 'أدخل المطلوب ثم اختر «إضافة إلى المرشحين». لن يُكتب شيء على الخط الزمني قبل التأكيد.',
);

String m66CandidateProposal(StudioUiLocale locale) => _pick(
  locale,
  zh: '候选提案',
  en: 'Candidate proposal',
  ja: '候補提案',
  es: 'Propuesta candidata',
  ar: 'المقترح المرشح',
);

String m66ProposalStatus(StudioUiLocale locale, {required bool confirmed}) =>
    confirmed
        ? _pick(
            locale,
            zh: '已确认',
            en: 'Confirmed',
            ja: '確認済み',
            es: 'Confirmada',
            ar: 'تم التأكيد',
          )
        : _pick(
            locale,
            zh: '待确认',
            en: 'Pending',
            ja: '確認待ち',
            es: 'Pendiente',
            ar: 'بانتظار التأكيد',
          );

String m66PolicyConflict(StudioUiLocale locale) => _pick(
  locale,
  zh: '检测到时间线版本冲突，请按最新修订重预览后再确认。',
  en: 'Timeline revision conflict detected. Re-preview against the latest revision before confirming.',
  ja: 'タイムラインの版競合を検出しました。最新リビジョンで再プレビューしてから確認してください。',
  es: 'Se detectó un conflicto de revisión en la línea de tiempo. Vuelve a previsualizar antes de confirmar.',
  ar: 'تم اكتشاف تعارض في إصدار الخط الزمني. أعد المعاينة على أحدث مراجعة قبل التأكيد.',
);

String m66PolicyDryRunFailed(StudioUiLocale locale) => _pick(
  locale,
  zh: '预演校验未通过，请查看结构化错误提示。',
  en: 'Dry-run validation failed. Inspect the structured error details.',
  ja: 'ドライラン検証に失敗しました。構造化エラーを確認してください。',
  es: 'La validación en seco falló. Revisa los errores estructurados.',
  ar: 'فشل التحقق التجريبي. راجع تفاصيل الخطأ المنظمة.',
);

String m66PolicyRejected(StudioUiLocale locale) => _pick(
  locale,
  zh: '已拒绝当前提案，未写入时间线。',
  en: 'Current proposal rejected; timeline unchanged.',
  ja: '現在の提案を却下しました。タイムラインは未変更です。',
  es: 'Propuesta rechazada; la línea de tiempo no cambió.',
  ar: 'تم رفض المقترح الحالي؛ لم يتغير الخط الزمني.',
);

String m66PolicyUndone(StudioUiLocale locale) => _pick(
  locale,
  zh: '已一步撤销最近应用的 Agent 变更。',
  en: 'Undid the latest applied Agent change in one step.',
  ja: '直近に適用したエージェント変更を 1 ステップで元に戻しました。',
  es: 'Se deshizo en un paso el último cambio aplicado por el agente.',
  ar: 'تم التراجع عن آخر تغيير مطبّق من الوكيل في خطوة واحدة.',
);

String m66PolicyNoProposal(StudioUiLocale locale) => _pick(
  locale,
  zh: '确认后可带到剪辑台精修。本页不自动应用。',
  en: 'After confirming, carry it to the editing bay for refinement. This page never auto-applies.',
  ja: '確認後、編集ワークベンチへ持ち込んで仕上げられます。本ページは自動適用しません。',
  es: 'Tras confirmar, llévalo al banco de edición para pulirlo. Esta página no aplica cambios automáticamente.',
  ar: 'بعد التأكيد يمكنك نقله إلى محطة التحرير للضبط الدقيق. هذه الصفحة لا تطبق التغييرات تلقائياً.',
);

String m66PolicyProposalReady(StudioUiLocale locale, {required bool confirmed}) =>
    confirmed
        ? _pick(
            locale,
            zh: '已确认，可带到剪辑台。',
            en: 'Confirmed and ready for the editing bay.',
            ja: '確認済み。編集ワークベンチへ持ち込めます。',
            es: 'Confirmada y lista para el banco de edición.',
            ar: 'تم التأكيد وجاهز للنقل إلى محطة التحرير.',
          )
        : _pick(
            locale,
            zh: '请先确认或拒绝提案。',
            en: 'Please confirm or reject the proposal first.',
            ja: '先に提案を確認または却下してください。',
            es: 'Confirma o rechaza primero la propuesta.',
            ar: 'يرجى تأكيد المقترح أو رفضه أولاً.',
          );

String m66BriefCandidates(StudioUiLocale locale) => _pick(
  locale,
  zh: 'Brief / 候选',
  en: 'Brief / Candidates',
  ja: 'ブリーフ / 候補',
  es: 'Brief / Candidatos',
  ar: 'الملخص / المرشحون',
);

String m66BringToWorkbench(StudioUiLocale locale) => _pick(
  locale,
  zh: '带到剪辑台',
  en: 'Open in Workbench',
  ja: '編集ワークベンチへ',
  es: 'Llevar al editor',
  ar: 'فتح في محطة التحرير',
);

List<String> m66SceneWorkflowSteps(StudioUiLocale locale) => [
  _pick(locale, zh: '槽位', en: 'Slots', ja: 'スロット', es: 'Espacios', ar: 'الخانة'),
  _pick(locale, zh: '预检', en: 'Preflight', ja: 'プリフライト', es: 'Revisión', ar: 'الفحص المسبق'),
  _pick(locale, zh: '镜头表', en: 'Shot list', ja: 'ショット表', es: 'Lista de planos', ar: 'قائمة اللقطات'),
  _pick(locale, zh: '批准', en: 'Approve', ja: '承認', es: 'Aprobar', ar: 'الاعتماد'),
  _pick(locale, zh: '生成 / QA', en: 'Generate / QA', ja: '生成 / QA', es: 'Generar / QA', ar: 'التوليد / الجودة'),
  _pick(locale, zh: '交付', en: 'Deliver', ja: '納品', es: 'Entrega', ar: 'التسليم'),
];

String m66SceneWorkflowTitle(StudioUiLocale locale, String entryTitle) => _pick(
  locale,
  zh: '$entryTitle · 场景工作流',
  en: '$entryTitle · Scene Workflow',
  ja: '$entryTitle・シーンワークフロー',
  es: '$entryTitle · Flujo de escena',
  ar: '$entryTitle · سير عمل المشهد',
);

String m66SceneWorkflowHonesty(StudioUiLocale locale) => _pick(
  locale,
  zh: '未确认镜头不可付费 · 交付在本页完成',
  en: 'No billing before shots are confirmed · Delivery stays on this page',
  ja: 'ショット未確認のまま課金不可・納品は本ページで完結',
  es: 'Sin cobro antes de confirmar planos · La entrega ocurre en esta página',
  ar: 'لا رسوم قبل تأكيد اللقطات · يتم التسليم داخل هذه الصفحة',
);

String m66SceneDraftSummary(
  StudioUiLocale locale,
  String title,
  String kindLabel,
) => _pick(
  locale,
  zh: '草稿：$title（$kindLabel）',
  en: 'Draft: $title ($kindLabel)',
  ja: '下書き：$title（$kindLabel）',
  es: 'Borrador: $title ($kindLabel)',
  ar: 'المسودة: $title ($kindLabel)',
);

String m66SceneCurrentStep(StudioUiLocale locale, String stepLabel) => _pick(
  locale,
  zh: '当前步骤：$stepLabel',
  en: 'Current step: $stepLabel',
  ja: '現在のステップ：$stepLabel',
  es: 'Paso actual: $stepLabel',
  ar: 'الخطوة الحالية: $stepLabel',
);

String m66SceneFillSlotsTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '填写槽位',
  en: 'Fill slots',
  ja: 'スロットを入力',
  es: 'Completar espacios',
  ar: 'املأ الخانات',
);

String m66SceneFillSlotsBody(StudioUiLocale locale) => _pick(
  locale,
  zh: '用途、素材和脚本槽位在本页完成。不会打开空剪辑台。',
  en: 'Complete purpose, media, and script slots on this page without opening an empty workbench.',
  ja: '用途・素材・スクリプトのスロットを本ページで入力します。空の編集画面は開きません。',
  es: 'Completa propósito, medios y guion aquí sin abrir un editor vacío.',
  ar: 'أكمل خانات الغرض والوسائط والنص هنا دون فتح محطة تحرير فارغة.',
);

String m66SceneShotStatus(StudioUiLocale locale, {required bool confirmed}) =>
    confirmed
        ? _pick(
            locale,
            zh: '镜头表已确认。',
            en: 'Shot list confirmed.',
            ja: 'ショット表を確認しました。',
            es: 'Lista de planos confirmada.',
            ar: 'تم تأكيد قائمة اللقطات.',
          )
        : _pick(
            locale,
            zh: '请确认镜头表后再进入批准与生成。',
            en: 'Confirm the shot list before proceeding to approval and generation.',
            ja: '承認と生成に進む前にショット表を確認してください。',
            es: 'Confirma la lista de planos antes de pasar a aprobación y generación.',
            ar: 'أكد قائمة اللقطات قبل الانتقال إلى الاعتماد والتوليد.',
          );

String m66SceneDeliveryBody(StudioUiLocale locale) => _pick(
  locale,
  zh: '交付区：使用已有导出预设与渲染队列。本页壳不新开导出协议。',
  en: 'Delivery: uses existing export presets and render queue. No new export protocol is opened.',
  ja: '納品エリア：既存の書き出しプリセットとレンダーキューを使用します。新規プロトコルは開きません。',
  es: 'Entrega: usa los ajustes de exportación y la cola existentes sin abrir nuevos protocolos.',
  ar: 'التسليم: يستخدم إعدادات التصدير وقائمة التصيير الحالية دون فتح بروتوكول جديد.',
);

String m66SceneNextReady(StudioUiLocale locale, {required bool confirmed}) =>
    confirmed
        ? _pick(
            locale,
            zh: '可继续生成 / QA。',
            en: 'Ready to continue to Generate / QA.',
            ja: '生成 / QA へ進めます。',
            es: 'Listo para continuar con Generar / QA.',
            ar: 'جاهز للمتابعة إلى التوليد / الجودة.',
          )
        : _pick(
            locale,
            zh: '请先确认镜头。',
            en: 'Confirm shots first.',
            ja: '先にショットを確認してください。',
            es: 'Confirma los planos primero.',
            ar: 'أكد اللقطات أولاً.',
          );

String m66ConfirmAllShots(StudioUiLocale locale) => _pick(
  locale,
  zh: '确认全部镜头',
  en: 'Confirm all shots',
  ja: '全ショットを確認',
  es: 'Confirmar todos los planos',
  ar: 'تأكيد جميع اللقطات',
);

String m66NextStep(StudioUiLocale locale) => _pick(
  locale,
  zh: '下一步',
  en: 'Next',
  ja: '次へ',
  es: 'Siguiente',
  ar: 'التالي',
);

String m66OpenWorkbenchRefine(StudioUiLocale locale) => _pick(
  locale,
  zh: '打开剪辑台精修',
  en: 'Open workbench to refine',
  ja: '編集ワークベンチで仕上げる',
  es: 'Abrir editor para pulir',
  ar: 'افتح محطة التحرير للضبط الدقيق',
);

String m66SidebarTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '侧栏',
  en: 'Sidebar',
  ja: 'サイドバー',
  es: 'Barra lateral',
  ar: 'الشريط الجانبي',
);

String m66ShotConfirmedSummary(
  StudioUiLocale locale, {
  required bool confirmed,
}) => _pick(
  locale,
  zh: '镜头确认：${confirmed ? '是' : '否'}',
  en: 'Shots confirmed: ${confirmed ? 'Yes' : 'No'}',
  ja: 'ショット確認：${confirmed ? 'はい' : 'いいえ'}',
  es: 'Planos confirmados: ${confirmed ? 'Sí' : 'No'}',
  ar: 'تأكيد اللقطات: ${confirmed ? 'نعم' : 'لا'}',
);

String m66PaidCtaDisabledNote(StudioUiLocale locale) => _pick(
  locale,
  zh: '付费 CTA 在未确认前保持禁用（本页壳）。',
  en: 'Paid CTA stays disabled until confirmed (shell surface).',
  ja: '課金 CTA は未確認の間は無効のままです（シェル表示）。',
  es: 'El CTA de pago permanece desactivado hasta confirmar (vista de carcasa).',
  ar: 'يبقى زر الدفع معطّلاً حتى التأكيد (واجهة الغلاف).',
);

// PlayModePage
String m66PlayRoleName(StudioUiLocale locale, bool isA) => isA
    ? _pick(locale, zh: '角色 A', en: 'Role A', ja: '役 A', es: 'Rol A', ar: 'الدور A')
    : _pick(locale, zh: '角色 B', en: 'Role B', ja: '役 B', es: 'Rol B', ar: 'الدور B');

String m66PlayMotive(StudioUiLocale locale, bool isA) => isA
    ? _pick(locale, zh: '找出真相', en: 'Uncover the truth', ja: '真相を突き止める', es: 'Descubrir la verdad', ar: 'كشف الحقيقة')
    : _pick(locale, zh: '隐瞒行踪', en: 'Hide whereabouts', ja: '行方を隠す', es: 'Ocultar paradero', ar: 'إخفاء المسار');

String m66PlayRelationship(StudioUiLocale locale, bool isA) => isA
    ? _pick(locale, zh: '与 B 对立', en: 'Opposed to B', ja: 'B と対立', es: 'Opuesto a B', ar: 'مناهض لـ B')
    : _pick(locale, zh: '与 A 对立', en: 'Opposed to A', ja: 'A と対立', es: 'Opuesto a A', ar: 'مناهض لـ A');

String m66PlayAccent(StudioUiLocale locale, bool isA) => isA
    ? _pick(locale, zh: '标准', en: 'Neutral', ja: '標準', es: 'Estándar', ar: 'قياسي')
    : _pick(locale, zh: '轻口音', en: 'Light accent', ja: '軽い訛り', es: 'Acento ligero', ar: 'لكنة خفيفة');

String m66PlayAction(StudioUiLocale locale, bool isA) => isA
    ? _pick(locale, zh: '搜查现场', en: 'Search the scene', ja: '現場を調査', es: 'Inspeccionar la escena', ar: 'تفتيش الموقع')
    : _pick(locale, zh: '转移视线', en: 'Divert attention', ja: '視線を逸らす', es: 'Desviar la atención', ar: 'تشتيت الانتباه');

String m66PlayEmotionArc(StudioUiLocale locale, bool isA) => isA
    ? _pick(locale, zh: '冷静 → 动摇', en: 'Calm → Shaken', ja: '冷静 → 動揺', es: 'Calma → Duda', ar: 'هدوء ← ارتباك')
    : _pick(locale, zh: '防备 → 崩溃', en: 'Guarded → Breakdown', ja: '警戒 → 崩壊', es: 'Defensivo → Colapso', ar: 'حذر ← انهيار');

String m66PlaySidesOnly(StudioUiLocale locale) => _pick(
  locale,
  zh: '仅本牌台词',
  en: 'Role lines only',
  ja: '自ロールの台詞のみ',
  es: 'Solo líneas de este rol',
  ar: 'حوار هذا الدور فقط',
);

String m66PlayMarkerTitle(StudioUiLocale locale, bool isOpening) => isOpening
    ? _pick(locale, zh: '开场', en: 'Opening', ja: 'オープニング', es: 'Apertura', ar: 'الافتتاح')
    : _pick(locale, zh: '公开线索', en: 'Public clue', ja: '公開手がかり', es: 'Pista pública', ar: 'دليل علني');

String m66PlayMarkerBody(StudioUiLocale locale, bool isOpening) => isOpening
    ? _pick(locale, zh: '公共通告', en: 'Public call sheet', ja: '共通アナウンス', es: 'Aviso público', ar: 'إشعار عام')
    : _pick(locale, zh: '大厅发现的纸条', en: 'Note found in the lobby', ja: 'ロビーで見つかったメモ', es: 'Nota hallada en el vestíbulo', ar: 'ملاحظة عُثر عليها في الردهة');

String m66PlayPlayerCardTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '玩家本牌',
  en: 'Player Card',
  ja: 'プレイヤーカード',
  es: 'Tarjeta de jugador',
  ar: 'بطاقة اللاعب',
);

List<String> m66PlayMysteryTabs(StudioUiLocale locale) => [
  _pick(locale, zh: '玩家', en: 'Player', ja: 'プレイヤー', es: 'Jugador', ar: 'اللاعب'),
  _pick(locale, zh: '主持', en: 'Host', ja: '進行役', es: 'Anfitrión', ar: 'المضيف'),
  _pick(locale, zh: '公开屏', en: 'Public Screen', ja: '公開画面', es: 'Pantalla pública', ar: 'الشاشة العامة'),
];

String m66PlayHonesty(StudioUiLocale locale) => _pick(
  locale,
  zh: '页内呈现 · 不改 LAN / 信任域 / schema v10 · 加入角色 ≠ 肖像或声线授权',
  en: 'In-page view · No LAN / trust-domain / schema v10 changes · Joining a role ≠ portrait or voice consent',
  ja: 'ページ内表示・LAN / 信頼領域 / schema v10 未変更・役参加 ≠ 肖像・声線許諾',
  es: 'Vista integrada · Sin cambios en LAN / confianza / schema v10 · Unirse ≠ permiso de imagen o voz',
  ar: 'عرض داخل الصفحة · دون تعديل LAN أو مجال الثقة أو schema v10 · الانضمام للدور لا يعني تفويض الصورة أو الصوت',
);

String m66PlayModeSummary(StudioUiLocale locale, {required bool isCrew}) =>
    isCrew
        ? _pick(
            locale,
            zh: '剧组：角色牌 / 通告与场景标记 / 脚本版本只读',
            en: 'Crew: role cards / call sheet & scene markers / read-only script version',
            ja: '撮影クルー：役カード / 通達とシーンマーカー / スクリプト版（読み取り専用）',
            es: 'Equipo: tarjetas de rol / avisos y marcadores / guion de solo lectura',
            ar: 'طاقم التصوير: بطاقات الأدوار / الإشعارات وعلامات المشهد / نسخة النص للقراءة فقط',
          )
        : _pick(
            locale,
            zh: '剧本杀：玩家 / 主持 / 公开屏。不可见内容标为不可见。',
            en: 'Murder mystery: Player / Host / Public Screen. Hidden items are marked unavailable.',
            ja: 'マーダーミステリー：プレイヤー / 進行役 / 公開画面。非公開内容は非表示と明記。',
            es: 'Misterio: Jugador / Anfitrión / Pantalla pública. Lo oculto figura como no visible.',
            ar: 'لعبة التحقيق: اللاعب / المضيف / الشاشة العامة. العناصر المخفية موسومة كغير مرئية.',
          );

String m66RoleCardsHeading(StudioUiLocale locale) => _pick(
  locale,
  zh: '角色牌',
  en: 'Role Cards',
  ja: '役カード',
  es: 'Tarjetas de rol',
  ar: 'بطاقات الأدوار',
);

String m66AudienceLabel(StudioUiLocale locale, String audienceName) => _pick(
  locale,
  zh: '观众：$audienceName',
  en: 'Audience: $audienceName',
  ja: '対象：$audienceName',
  es: 'Audiencia: $audienceName',
  ar: 'الجمهور: $audienceName',
);

String m66ConsentSummary(
  StudioUiLocale locale, {
  required bool portrait,
  required bool voice,
}) => _pick(
  locale,
  zh: '肖像授权：${portrait ? '已授' : '未授'} · 声线授权：${voice ? '已授' : '未授'}',
  en: 'Portrait consent: ${portrait ? 'Granted' : 'Not granted'} · Voice consent: ${voice ? 'Granted' : 'Not granted'}',
  ja: '肖像許諾：${portrait ? '許諾済' : '未許諾'}・声線許諾：${voice ? '許諾済' : '未許諾'}',
  es: 'Permiso de imagen: ${portrait ? 'Concedido' : 'Sin conceder'} · Permiso de voz: ${voice ? 'Concedido' : 'Sin conceder'}',
  ar: 'تفويض الصورة: ${portrait ? 'ممنوح' : 'غير ممنوح'} · تفويض الصوت: ${voice ? 'ممنوح' : 'غير ممنوح'}',
);

String m66CallSheetHeading(StudioUiLocale locale) => _pick(
  locale,
  zh: '通告与场景标记',
  en: 'Call Sheet & Scene Markers',
  ja: '通達とシーンマーカー',
  es: 'Avisos y marcadores de escena',
  ar: 'الإشعارات وعلامات المشهد',
);

String m66VisibilityLabel(StudioUiLocale locale, {required bool isPublic}) =>
    isPublic
        ? _pick(locale, zh: '公开', en: 'Public', ja: '公開', es: 'Público', ar: 'عام')
        : _pick(locale, zh: '不可见', en: 'Hidden', ja: '非公開', es: 'Oculto', ar: 'مخفي');

String m66ScriptVersionHeading(StudioUiLocale locale) => _pick(
  locale,
  zh: '脚本版本',
  en: 'Script Version',
  ja: 'スクリプト版',
  es: 'Versión del guion',
  ar: 'إصدار النص',
);

String m66DirectorSeesFullScript(StudioUiLocale locale, bool seesFull) => _pick(
  locale,
  zh: '导演/GM 可见全本：$seesFull',
  en: 'Director/GM sees full script: $seesFull',
  ja: '監督/GM 全文閲覧：$seesFull',
  es: 'Director/GM ve el guion completo: $seesFull',
  ar: 'يرى المخرج/المضيف النص الكامل: $seesFull',
);

String m66ScriptBindingReadOnly(StudioUiLocale locale) => _pick(
  locale,
  zh: '绑定：script-demo（只读）',
  en: 'Bound: script-demo (read-only)',
  ja: '紐付け：script-demo（読み取り専用）',
  es: 'Vinculado: script-demo (solo lectura)',
  ar: 'مرتبط: script-demo (للقراءة فقط)',
);

String m66NoEditCommands(StudioUiLocale locale) => _pick(
  locale,
  zh: '不发送剪辑命令。',
  en: 'Does not send editing commands.',
  ja: '編集コマンドは送信しません。',
  es: 'No envía comandos de edición.',
  ar: 'لا يرسل أوامر تحرير.',
);

String m66HostHeading(StudioUiLocale locale) => _pick(
  locale,
  zh: '主持人',
  en: 'Host / GM',
  ja: '進行役 / GM',
  es: 'Anfitrión / GM',
  ar: 'المضيف / GM',
);

String m66GmSeesTruth(StudioUiLocale locale, bool seesTruth) => _pick(
  locale,
  zh: 'GM 可见真相：$seesTruth',
  en: 'GM sees truth: $seesTruth',
  ja: 'GM 真相閲覧：$seesTruth',
  es: 'GM ve la verdad: $seesTruth',
  ar: 'يرى GM الحقيقة: $seesTruth',
);

String m66CardTruthNote(StudioUiLocale locale, {required bool showsTruth}) =>
    showsTruth
        ? _pick(locale, zh: '含真相注记', en: 'Includes truth notes', ja: '真相メモ付き', es: 'Incluye notas de la verdad', ar: 'يتضمن ملاحظات الحقيقة')
        : _pick(locale, zh: '本牌', en: 'Role card', ja: 'ロールカード', es: 'Tarjeta de rol', ar: 'بطاقة الدور');

String m66PublicScreenHeading(StudioUiLocale locale) => _pick(
  locale,
  zh: '公开屏',
  en: 'Public Screen',
  ja: '公開画面',
  es: 'Pantalla pública',
  ar: 'الشاشة العامة',
);

String m66PublicScreenFlag(StudioUiLocale locale, bool isPublicScreen) => _pick(
  locale,
  zh: '公开屏：$isPublicScreen',
  en: 'Public screen: $isPublicScreen',
  ja: '公開画面：$isPublicScreen',
  es: 'Pantalla pública: $isPublicScreen',
  ar: 'الشاشة العامة: $isPublicScreen',
);

String m66TruthLabel(StudioUiLocale locale) => _pick(
  locale,
  zh: '真相',
  en: 'Truth',
  ja: '真相',
  es: 'Verdad',
  ar: 'الحقيقة',
);

// CharactersPage
String m66LookName(StudioUiLocale locale, String id) => switch (id) {
  'look-anchor' => _pick(locale, zh: '安可', en: 'Anchor', ja: 'アンカー', es: 'Anchor', ar: 'أنكور'),
  'look-blaze' => _pick(locale, zh: '布莱兹', en: 'Blaze', ja: 'ブレイズ', es: 'Blaze', ar: 'بليز'),
  'look-cove' => _pick(locale, zh: '寇芙', en: 'Cove', ja: 'コーヴ', es: 'Cove', ar: 'كوف'),
  _ => id,
};

String m66CharactersTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '人物',
  en: 'Characters',
  ja: 'キャラクター',
  es: 'Personajes',
  ar: 'الشخصيات',
);

String m66CharactersHonesty(StudioUiLocale locale) => _pick(
  locale,
  zh: '预制角色巷 · 完整人物库由 I-036 工程提供 · 本页不接内核',
  en: 'Prefab character lane · Full library provided by I-036 · Shell only',
  ja: 'プリセットキャラレーン・完全ライブラリは I-036 提供・シェル表示のみ',
  es: 'Carril de personajes prefabricados · Biblioteca completa en I-036 · Solo carcasa',
  ar: 'مسار الشخصيات الجاهزة · المكتبة الكاملة عبر I-036 · واجهة غلاف فقط',
);

String m66PrefabCharacterLane(StudioUiLocale locale) => _pick(
  locale,
  zh: '预制角色巷',
  en: 'Prefab Character Lane',
  ja: 'プリセットキャラレーン',
  es: 'Carril de personajes',
  ar: 'مسار الشخصيات الجاهزة',
);

String m66LookPreviewHint(StudioUiLocale locale, {required bool selected}) =>
    selected
        ? _pick(locale, zh: '当前预览', en: 'Previewing', ja: 'プレビュー中', es: 'En vista previa', ar: 'قيد المعاينة')
        : _pick(locale, zh: '点击预览三视图', en: 'Tap for turnaround', ja: 'タップして三面図を表示', es: 'Toca para ver vistas', ar: 'اضغط لمعاينة الزوايا');

String m66VoiceSectionHeading(StudioUiLocale locale) => _pick(
  locale,
  zh: '声线',
  en: 'Voice',
  ja: '声線',
  es: 'Voz',
  ar: 'الصوت',
);

String m66VoiceCloneTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '声线克隆',
  en: 'Voice Cloning',
  ja: '声線クローン',
  es: 'Clonación de voz',
  ar: 'استنساخ الصوت',
);

String m66TurnaroundHeading(StudioUiLocale locale) => _pick(
  locale,
  zh: '三视图与表情预览',
  en: 'Turnaround & Expression Preview',
  ja: '三面図と表情プレビュー',
  es: 'Vistas y expresiones',
  ar: 'معاينة الزوايا والتعبيرات',
);

// VoiceClonePage
enum M66VoiceStatusKind {
  consentRevoked,
  consentRecorded,
  sampleRecorded,
  sampleEmpty,
  executed,
  honestlyRefused,
  rawRefusal,
}

String m66VoiceCloneHonesty(StudioUiLocale locale) => _pick(
  locale,
  zh: '不下载模型权重 · 不调用付费 API · 不把 TTS 当唱歌 · 不接 I-036',
  en: 'No model weight downloads · No paid APIs · No TTS-as-singing · Not wired to I-036',
  ja: 'モデル重み未ダウンロード・有料 API 不使用・TTS 歌唱禁止・I-036 未接続',
  es: 'Sin descarga de pesos · Sin APIs de pago · Sin TTS como canto · Sin I-036',
  ar: 'دون تنزيل أوزان النماذج · دون واجهات مدفوعة · دون غناء TTS · غير مرتبط بـ I-036',
);

String m66VoiceConsentTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '我同意用于本人声线克隆',
  en: 'I consent to cloning my own voice',
  ja: '本人の声線クローン利用に同意します',
  es: 'Consiento clonar mi propia voz',
  ar: 'أوافق على استنساخ صوتي الشخصي',
);

String m66VoiceConsentSubtitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '未同意时采集与生成不可用；同意与撤销不依赖本地运行时',
  en: 'Capture and generation stay disabled without consent; grant and revoke work offline.',
  ja: '未同意時は収録と生成を利用不可。同意と撤回はローカル実行環境に依存しません。',
  es: 'Captura y generación permanecen desactivadas sin permiso; otorgar y revocar no requieren motor local.',
  ar: 'يبقى الالتقاط والتوليد معطلين دون موافقة؛ الموافقة والإلغاء لا يعتمدان على وقت التشغيل المحلي.',
);

String m66VoiceCaptureButton(StudioUiLocale locale) => _pick(
  locale,
  zh: '采集或上传',
  en: 'Capture or upload',
  ja: '収録またはアップロード',
  es: 'Capturar o subir',
  ar: 'التقاط أو رفع',
);

String m66VoiceGenerateButton(StudioUiLocale locale) => _pick(
  locale,
  zh: '生成',
  en: 'Generate',
  ja: '生成',
  es: 'Generar',
  ar: 'توليد',
);

String m66VoiceRevokeButton(StudioUiLocale locale) => _pick(
  locale,
  zh: '撤销',
  en: 'Revoke',
  ja: '撤回',
  es: 'Revocar',
  ar: 'إلغاء الموافقة',
);

String m66VoiceStatusText(
  StudioUiLocale locale,
  M66VoiceStatusKind kind, {
  int executionCount = 0,
  String? rawRefusal,
}) {
  return switch (kind) {
    M66VoiceStatusKind.consentRevoked => _pick(
      locale,
      zh: '已撤销同意',
      en: 'Consent revoked',
      ja: '同意を撤回しました',
      es: 'Consentimiento revocado',
      ar: 'تم إلغاء الموافقة',
    ),
    M66VoiceStatusKind.consentRecorded => _pick(
      locale,
      zh: '已记录同意',
      en: 'Consent recorded',
      ja: '同意を記録しました',
      es: 'Consentimiento registrado',
      ar: 'تم تسجيل الموافقة',
    ),
    M66VoiceStatusKind.sampleRecorded => _pick(
      locale,
      zh: '已记录样本（不下载权重、不上传付费服务）',
      en: 'Sample recorded (no weights downloaded, no paid upload)',
      ja: 'サンプルを記録しました（重み未取得・有料送信なし）',
      es: 'Muestra registrada (sin descarga de pesos ni carga a servicios de pago)',
      ar: 'تم تسجيل العينة (دون تنزيل أوزان أو رفع لخدمة مدفوعة)',
    ),
    M66VoiceStatusKind.sampleEmpty => _pick(
      locale,
      zh: '样本为空，未记录',
      en: 'Sample is empty; not recorded',
      ja: 'サンプルが空のため未記録です',
      es: 'La muestra está vacía; no registrada',
      ar: 'العينة فارغة ولم تُسجّل',
    ),
    M66VoiceStatusKind.executed => _pick(
      locale,
      zh: '已执行本地声线克隆（第 $executionCount 次，无结果缓存）',
      en: 'Local voice clone executed (run #$executionCount, no output cached)',
      ja: 'ローカル声線クローンを実行（$executionCount 回目・結果キャッシュなし）',
      es: 'Clonación local ejecutada (vez #$executionCount, sin caché de salida)',
      ar: 'تم تنفيذ استنساخ الصوت المحلي (المرة #$executionCount، دون تخزين مؤقت للنتيجة)',
    ),
    M66VoiceStatusKind.honestlyRefused => _pick(
      locale,
      zh: '已诚实拒绝',
      en: 'Refused cleanly',
      ja: '誠実に拒否しました',
      es: 'Rechazado explícitamente',
      ar: 'تم الرفض بوضوح',
    ),
    M66VoiceStatusKind.rawRefusal => rawRefusal ?? '',
  };
}

String m66VoiceV015Disclaimer(StudioUiLocale locale) => _pick(
  locale,
  zh: 'V-015 未通过，无结果缓存，非商业声线模型输出。',
  en: 'V-015 not passed; no output cached; not a commercial voice model output.',
  ja: 'V-015 未通過・結果キャッシュなし・商用声線モデル出力ではありません。',
  es: 'V-015 no aprobado; sin caché de salida; no es salida de modelo comercial.',
  ar: 'لم يجتز V-015؛ لا يوجد تخزين مؤقت للنتيجة؛ ليس مخرج نموذج صوتي تجاري.',
);

// Preview3dToolPage
String m66Preview3dTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '3D 预览',
  en: '3D Preview',
  ja: '3D プレビュー',
  es: 'Vista previa 3D',
  ar: 'معاينة ثلاثية الأبعاد',
);

String m66Preview3dHonesty(StudioUiLocale locale) => _pick(
  locale,
  zh: '受限 glTF / 线框工具面 · NeRF/3DGS 另拆立项 · I-061 仍为 planned',
  en: 'Limited glTF / wireframe surface · NeRF/3DGS tracked separately · I-061 remains planned',
  ja: '限定 glTF / ワイヤーフレーム表示・NeRF/3DGS は別案件・I-061 は planned のまま',
  es: 'Superficie glTF / malla limitada · NeRF/3DGS separado · I-061 sigue en planned',
  ar: 'واجهة glTF / شبكة سلكية محدودة · NeRF/3DGS في مسار مستقل · I-061 ما زال planned',
);

String m66Preview3dL0Label(StudioUiLocale locale) => _pick(
  locale,
  zh: 'L0 · 3D 线框 / 受限 glTF 预览（不是 NeRF/3DGS）',
  en: 'L0 · 3D wireframe / limited glTF preview (not NeRF/3DGS)',
  ja: 'L0・3D ワイヤーフレーム / 限定 glTF プレビュー（NeRF/3DGS ではありません）',
  es: 'L0 · Vista previa 3D en malla / glTF limitado (no es NeRF/3DGS)',
  ar: 'L0 · معاينة شبكة ثلاثية الأبعاد / glTF محدود (ليست NeRF/3DGS)',
);
