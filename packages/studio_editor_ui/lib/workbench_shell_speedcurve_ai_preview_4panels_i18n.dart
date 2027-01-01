/// Slice M67: 5-locale (zh-CN / en / ja / es / ar+RTL) localized strings for:
/// 1. `studio_desktop_shell_app.dart`
/// 2. `inspector_speed_curve_editor.dart`
/// 3. `ai_workbench_actions.dart`
/// 4. `default_workbench_live_preview.dart`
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
StudioUiLocale m67LocaleOf(BuildContext context) {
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
// 1. studio_desktop_shell_app.dart
// ---------------------------------------------------------------------------

enum M67ShellSaveStatusKind {
  unsaved,
  restored,
  memoryOnly,
  dirty,
  saving,
  saved,
  saveErrorInMemory,
  saveFailedStayOnDraft,
  taskSaveFailedStayOnDraft,
  snapshotCorruptFallback,
  customNotice,
}

String m67ShellSaveStatus(
  StudioUiLocale locale,
  M67ShellSaveStatusKind kind, {
  String? customNotice,
}) {
  return switch (kind) {
    M67ShellSaveStatusKind.unsaved => _pick(
      locale,
      zh: '尚未保存',
      en: 'Not saved yet',
      ja: '未保存',
      es: 'Aún sin guardar',
      ar: 'لم يُحفظ بعد',
    ),
    M67ShellSaveStatusKind.restored => _pick(
      locale,
      zh: '草稿已恢复',
      en: 'Draft restored',
      ja: '下書きを復元しました',
      es: 'Borrador restaurado',
      ar: 'تمت استعادة المسودة',
    ),
    M67ShellSaveStatusKind.memoryOnly => _pick(
      locale,
      zh: '存储不可用；当前仅保存在内存',
      en: 'Storage unavailable; kept in memory only',
      ja: 'ストレージ利用不可・メモリ内のみに保持中',
      es: 'Almacenamiento no disponible; guardado solo en memoria',
      ar: 'التخزين غير متاح؛ محفوظ في الذاكرة فقط',
    ),
    M67ShellSaveStatusKind.dirty => _pick(
      locale,
      zh: '草稿有未保存变更',
      en: 'Draft has unsaved changes',
      ja: '下書きに未保存の変更があります',
      es: 'El borrador tiene cambios sin guardar',
      ar: 'توجد تغييرات غير محفوظة في المسودة',
    ),
    M67ShellSaveStatusKind.saving => _pick(
      locale,
      zh: '正在保存草稿…',
      en: 'Saving draft…',
      ja: '下書きを保存中…',
      es: 'Guardando borrador…',
      ar: 'جارٍ حفظ المسودة…',
    ),
    M67ShellSaveStatusKind.saved => _pick(
      locale,
      zh: '草稿已保存',
      en: 'Draft saved',
      ja: '下書きを保存しました',
      es: 'Borrador guardado',
      ar: 'تم حفظ المسودة',
    ),
    M67ShellSaveStatusKind.saveErrorInMemory => _pick(
      locale,
      zh: '保存失败；编辑仍在内存',
      en: 'Save failed; edits remain in memory',
      ja: '保存に失敗しました・編集内容はメモリに保持されています',
      es: 'Error al guardar; los cambios siguen en memoria',
      ar: 'فشل الحفظ؛ ما زالت التعديلات في الذاكرة',
    ),
    M67ShellSaveStatusKind.saveFailedStayOnDraft => _pick(
      locale,
      zh: '保存失败，已留在当前草稿；请重试后再切换',
      en: 'Save failed; stayed on current draft. Retry before switching.',
      ja: '保存に失敗したため現在の下書きに留まりました。再試行してから切り替えてください。',
      es: 'Error al guardar; permaneces en el borrador actual. Reintenta antes de cambiar.',
      ar: 'فشل الحفظ؛ بقيت المسودة الحالية مفتوحة. أعد المحاولة قبل التبديل.',
    ),
    M67ShellSaveStatusKind.taskSaveFailedStayOnDraft => _pick(
      locale,
      zh: '任务记录保存失败，已留在当前草稿；请重试后再切换',
      en: 'Task log save failed; stayed on current draft. Retry before switching.',
      ja: 'タスク記録の保存に失敗したため現在の下書きに留まりました。再試行してから切り替えてください。',
      es: 'Error al guardar el registro de tareas; permaneces en el borrador actual.',
      ar: 'فشل حفظ سجل المهام؛ بقيت المسودة الحالية مفتوحة. أعد المحاولة قبل التبديل.',
    ),
    M67ShellSaveStatusKind.snapshotCorruptFallback => _pick(
      locale,
      zh: '工程快照损坏；已回退内存工程',
      en: 'Project snapshot corrupted; fell back to in-memory project',
      ja: 'プロジェクトのスナップショットが破損しているためメモリプロジェクトへフォールバックしました',
      es: 'Instantánea del proyecto dañada; se volvió al proyecto en memoria',
      ar: 'لقطة المشروع تالفة؛ تم الرجوع إلى مشروع الذاكرة',
    ),
    M67ShellSaveStatusKind.customNotice => customNotice ?? '',
  };
}

String m67ShellWebPeerDeliveryBlocked(StudioUiLocale locale) => _pick(
  locale,
  zh: '网页跨设备 peer 递送受阻；仍是本机会话，不能显示成已跨设备递送',
  en: 'Web cross-device peer delivery blocked; still a local session, not delivered across devices',
  ja: 'Web クロスデバイス peer 配信がブロックされました。ローカルセッションのままです',
  es: 'Entrega web entre dispositivos bloqueada; sigue siendo una sesión local',
  ar: 'تعذّر تسليم النظير عبر الأجهزة على الويب؛ ما زالت الجلسة محلية فقط',
);

String m67ShellUnpairedLocalSession(StudioUiLocale locale) => _pick(
  locale,
  zh: '未配对；仍是本机会话，不能显示成已跨设备递送',
  en: 'Not paired; still a local session, not delivered across devices',
  ja: '未ペアリング。ローカルセッションのままです',
  es: 'Sin emparejar; sigue siendo una sesión local',
  ar: 'غير مقترن؛ ما زالت الجلسة محلية فقط',
);

String m67ShellDestinationHome(StudioUiLocale locale) => _pick(
  locale,
  zh: '首页',
  en: 'Home',
  ja: 'ホーム',
  es: 'Inicio',
  ar: 'الرئيسية',
);

String m67ShellDestinationSwitchProject(StudioUiLocale locale) => _pick(
  locale,
  zh: '切换工程',
  en: 'Switch project',
  ja: 'プロジェクト切替',
  es: 'Cambiar proyecto',
  ar: 'تبديل المشروع',
);

String m67ShellCollabBindingMissing(StudioUiLocale locale) => _pick(
  locale,
  zh: '未注入工作区/浏览器工程端口绑定；协作不能冒充已接到当前工程',
  en: 'Workspace/browser project port binding not injected; collaboration is not attached to this project',
  ja: 'ワークスペース/ブラウザのプロジェクトポート結合が未注入のため、共同編集は未接続です',
  es: 'Falta el enlace de puerto del proyecto; la colaboración no está conectada',
  ar: 'لم يُحقن ربط منفذ المشروع؛ التعاون غير متصل بالمشروع الحالي',
);

String m67ShellShortcutConflict(
  StudioUiLocale locale,
  String keyLabel,
  String actionsJoined,
) => _pick(
  locale,
  zh: '快捷键冲突：$keyLabel（$actionsJoined），请在快捷键方案中解决',
  en: 'Shortcut conflict: $keyLabel ($actionsJoined). Resolve it in Keymaps.',
  ja: 'ショートカット競合：$keyLabel（$actionsJoined）。キーマップで解決してください',
  es: 'Conflicto de atajo: $keyLabel ($actionsJoined). Resuélvelo en Atajos.',
  ar: 'تعارض اختصار: $keyLabel ($actionsJoined). عالجه في إعدادات الاختصارات.',
);

String m67ShellShortcutUnwired(StudioUiLocale locale, String action) => _pick(
  locale,
  zh: '快捷键 $action 尚未接入执行器',
  en: 'Shortcut $action is not wired to an executor yet',
  ja: 'ショートカット $action はまだ実行器に接続されていません',
  es: 'El atajo $action aún no está conectado a un ejecutor',
  ar: 'الاختصار $action غير مرتبط بمنفّذ بعد',
);

String m67ShellLoadingTitle(StudioUiLocale locale) => _pick(
  locale,
  zh: '正在加载工作台与草稿…',
  en: 'Loading workbench and draft…',
  ja: 'ワークベンチと下書きを読み込み中…',
  es: 'Cargando banco de edición y borrador…',
  ar: 'جارٍ تحميل محطة التحرير والمسودة…',
);

String m67ShellDraftNotPortable(StudioUiLocale locale) => _pick(
  locale,
  zh: '当前草稿不可跨端迁移',
  en: 'Current draft is not portable across devices',
  ja: '現在の下書きはクロスデバイス移行できません',
  es: 'El borrador actual no es portable entre dispositivos',
  ar: 'المسودة الحالية غير قابلة للنقل عبر الأجهزة',
);

String m67ShellUncollectedMedia(StudioUiLocale locale) => _pick(
  locale,
  zh: '有素材未收纳',
  en: 'Uncollected external media present',
  ja: '未収集の外部素材があります',
  es: 'Hay medios externos sin recopilar',
  ar: 'توجد وسائط خارجية غير مجمّعة',
);

// ---------------------------------------------------------------------------
// 2. inspector_speed_curve_editor.dart
// ---------------------------------------------------------------------------

String m67SpeedCurvePresetLabel(StudioUiLocale locale, String presetId) =>
    switch (presetId) {
      'constant' => _pick(
        locale,
        zh: '匀速',
        en: 'Constant',
        ja: '等速',
        es: 'Constante',
        ar: 'سرعة ثابتة',
      ),
      'ease-in-accel' => _pick(
        locale,
        zh: '缓入加速',
        en: 'Ease-in Ramp',
        ja: '緩やか加速',
        es: 'Aceleración suave',
        ar: 'تسارع تدريجي',
      ),
      'climax-slow' => _pick(
        locale,
        zh: '高潮减速',
        en: 'Climax Slow-mo',
        ja: 'クライマックス減速',
        es: 'Cámara lenta clímax',
        ar: 'تباطؤ الذروة',
      ),
      'montage-cut' => _pick(
        locale,
        zh: '蒙太奇快切',
        en: 'Montage',
        ja: 'モンタージュ',
        es: 'Montaje',
        ar: 'مونتاج سريع',
      ),
      'hero-moment' => _pick(
        locale,
        zh: '英雄时刻',
        en: 'Hero',
        ja: 'ヒーロー',
        es: 'Héroe',
        ar: 'لحظة بطولية',
      ),
      'bullet-time' => _pick(
        locale,
        zh: '子弹时间',
        en: 'Bullet',
        ja: 'バレットタイム',
        es: 'Tiempo bala',
        ar: 'زمن الرصاصة',
      ),
      _ => presetId,
    };

// ---------------------------------------------------------------------------
// 3. ai_workbench_actions.dart
// ---------------------------------------------------------------------------

String m67AiStatusIdle(StudioUiLocale locale) => _pick(
  locale,
  zh: '待命 · 本地预检就绪',
  en: 'Idle · Local preflight ready',
  ja: '待機中・ローカル事前チェック準備完了',
  es: 'En espera · Prechequeo local listo',
  ar: 'جاهز · الفحص المحلي المسبق متاح',
);

String m67AiStatusRunning(StudioUiLocale locale) => _pick(
  locale,
  zh: '执行中 · 本地运行',
  en: 'Running · Local execution',
  ja: '実行中・ローカル処理',
  es: 'En curso · Ejecución local',
  ar: 'قيد التنفيذ · تشغيل محلي',
);

String m67AiStatusSucceeded(StudioUiLocale locale) => _pick(
  locale,
  zh: '已完成 · 可选写回',
  en: 'Completed · Optional write-back',
  ja: '完了・任意書き戻し可',
  es: 'Completado · Escritura opcional',
  ar: 'مكتمل · كتابة اختيارية',
);

String m67AiStatusFailed(StudioUiLocale locale, String refusalCode) => _pick(
  locale,
  zh: '已拒绝 · $refusalCode',
  en: 'Refused · $refusalCode',
  ja: '拒否・$refusalCode',
  es: 'Rechazado · $refusalCode',
  ar: 'مرفوض · $refusalCode',
);

String m67AiStatusCanceled(StudioUiLocale locale) => _pick(
  locale,
  zh: '已取消 · 手动剪辑可用',
  en: 'Canceled · Manual editing available',
  ja: 'キャンセル済み・手動編集可',
  es: 'Cancelado · Edición manual disponible',
  ar: 'تم الإلغاء · التحرير اليدوي متاح',
);

String m67AiCopySummaryLabel(StudioUiLocale locale) => _pick(
  locale,
  zh: '复制执行摘要',
  en: 'Copy run summary',
  ja: '実行サマリーをコピー',
  es: 'Copiar resumen',
  ar: 'نسخ ملخص التنفيذ',
);

String m67AiCopiedNotice(StudioUiLocale locale) => _pick(
  locale,
  zh: '已复制确定性执行摘要',
  en: 'Deterministic run summary copied',
  ja: '決定論的実行サマリーをコピーしました',
  es: 'Resumen determinista copiado',
  ar: 'تم نسخ ملخص التنفيذ الحتمي',
);

// ---------------------------------------------------------------------------
// 4. default_workbench_live_preview.dart
// ---------------------------------------------------------------------------

String m67LivePreviewAssetUnavailable(StudioUiLocale locale) => _pick(
  locale,
  zh: '预览资源不可用；未替换为其他效果',
  en: 'Preview asset unavailable; no substitute effect applied',
  ja: 'プレビュー素材を利用できません（代替効果は適用していません）',
  es: 'Recurso de vista previa no disponible; no se aplicó ningún sustituto',
  ar: 'مورد المعاينة غير متاح؛ لم يُستبدل بأي تأثير آخر',
);

String m67LivePreviewLutIntensity(StudioUiLocale locale) => _pick(
  locale,
  zh: '滤镜强度',
  en: 'Filter intensity',
  ja: 'フィルター強度',
  es: 'Intensidad del filtro',
  ar: 'شدة الفلتر',
);

String m67LivePreviewPlayheadKeyframe(
  StudioUiLocale locale,
  String channelName,
) => _pick(
  locale,
  zh: '$channelName · 播放头关键帧',
  en: '$channelName · Playhead keyframe',
  ja: '$channelName・再生位置キーフレーム',
  es: '$channelName · Fotograma clave en cabezal',
  ar: '$channelName · إطار مفتاحي عند مؤشر التشغيل',
);

String m67LivePreviewCurveBoundNote(StudioUiLocale locale) => _pick(
  locale,
  zh: '曲线绑定当前草稿；未添加关键帧时保持静态',
  en: 'Curve bound to current draft; stays static until keyframes are added',
  ja: 'カーブは現在の下書きに紐付け済み。キーフレーム未追加時は静的のままです',
  es: 'Curva vinculada al borrador actual; permanece estática sin fotogramas clave',
  ar: 'المنحنى مرتبط بالمسودة الحالية؛ يبقى ثابتاً حتى إضافة إطارات مفتاحية',
);
