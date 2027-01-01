/// 5-locale + Arabic RTL string catalog and NLP pattern table for Slice X54:
/// - `agent_multistep_composer.dart`
/// - `creation_drafts.dart`
/// - `device_pairing_panel.dart`
/// - `desktop_interaction.dart`
///
/// Web-safe (no dart:io/ffi/html), zero `runtimeType.toString()`, zero `Color(0x`.
library;

import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

enum X54PairingOverviewStatus {
  alert,
  online,
  webReadonly,
  hostMounted,
  standalone,
}

final class ComposerDraftsPairingDesktop4PanelsI18n {
  const ComposerDraftsPairingDesktop4PanelsI18n(this.locale);

  final StudioUiLocale locale;

  static const ComposerDraftsPairingDesktop4PanelsI18n zhHans =
      ComposerDraftsPairingDesktop4PanelsI18n(StudioUiLocale.zhHans);

  static ComposerDraftsPairingDesktop4PanelsI18n of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return ComposerDraftsPairingDesktop4PanelsI18n(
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

  // -------------------------------------------------------------------------
  // 1. DevicePairingPanel overview status (all 5 locales)
  // -------------------------------------------------------------------------
  String pairingOverviewStatus(X54PairingOverviewStatus status) =>
      switch (status) {
        X54PairingOverviewStatus.alert => _pick(
          zh: '状态：实时告警',
          en: 'Status: Live Alert',
          ja: '状態：リアルタイム警告',
          es: 'Estado: Alerta en vivo',
          ar: 'الحالة: تنبيه مباشر',
        ),
        X54PairingOverviewStatus.online => _pick(
          zh: '状态：协同在线',
          en: 'Status: Peers Online',
          ja: '状態：協働オンライン',
          es: 'Estado: Pares en línea',
          ar: 'الحالة: الأجهزة متصلة',
        ),
        X54PairingOverviewStatus.webReadonly => _pick(
          zh: '状态：Web受限只读',
          en: 'Status: Web Read-only',
          ja: '状態：Web 制限読み取り専用',
          es: 'Estado: Web solo lectura',
          ar: 'الحالة: ويب للقراءة فقط',
        ),
        X54PairingOverviewStatus.hostMounted => _pick(
          zh: '状态：宿主已挂载',
          en: 'Status: Host Mounted',
          ja: '状態：ホスト接続済み',
          es: 'Estado: Anfitrión montado',
          ar: 'الحالة: المضيف متصل',
        ),
        X54PairingOverviewStatus.standalone => _pick(
          zh: '状态：单机本地',
          en: 'Status: Local Standalone',
          ja: '状態：ローカル単体',
          es: 'Estado: Local independiente',
          ar: 'الحالة: محلي مستقل',
        ),
      };

  // -------------------------------------------------------------------------
  // 2. CreationDrafts labels & titles (all 5 locales)
  // -------------------------------------------------------------------------
  String draftKindLabelByName(String kindName) => switch (kindName) {
    'video' => _pick(zh: '视频', en: 'Video', ja: '動画', es: 'Video', ar: 'فيديو'),
    'image' => _pick(zh: '图像', en: 'Image', ja: '画像', es: 'Imagen', ar: 'صورة'),
    'aiScript' => _pick(zh: '脚本成片', en: 'Script to Film', ja: '脚本動画', es: 'Guion a video', ar: 'نص إلى فيديو'),
    'marketing' => _pick(zh: '营销', en: 'Marketing', ja: 'マーケ', es: 'Marketing', ar: 'تسويق'),
    'display' => _pick(zh: '展示', en: 'Showcase', ja: '展示', es: 'Muestra', ar: 'عرض'),
    'story' => _pick(zh: '故事', en: 'Story', ja: 'ストーリー', es: 'Historia', ar: 'قصة'),
    'script' => _pick(zh: '脚本', en: 'Script', ja: '脚本', es: 'Guion', ar: 'سيناريو'),
    _ => _pick(zh: '模板', en: 'Template', ja: 'テンプレート', es: 'Plantilla', ar: 'قالب'),
  };

  String draftDefaultTitleByName(String kindName) => switch (kindName) {
    'video' => _pick(zh: '未命名视频', en: 'Untitled Video', ja: '無題の動画', es: 'Video sin título', ar: 'فيديو بلا عنوان'),
    'image' => _pick(zh: '未命名图像', en: 'Untitled Image', ja: '無題の画像', es: 'Imagen sin título', ar: 'صورة بلا عنوان'),
    'aiScript' => _pick(zh: '未命名脚本成片', en: 'Untitled Script Film', ja: '無題の脚本動画', es: 'Video de guion sin título', ar: 'فيديو سيناريو بلا عنوان'),
    'marketing' => _pick(zh: '营销推广工程', en: 'Marketing Project', ja: 'マーケ案件', es: 'Proyecto de marketing', ar: 'مشروع تسويق'),
    'display' => _pick(zh: '产品展示工程', en: 'Showcase Project', ja: '製品展示案件', es: 'Proyecto de muestra', ar: 'مشروع عرض'),
    'story' => _pick(zh: '故事短片工程', en: 'Story Short Project', ja: 'ショートストーリー案件', es: 'Proyecto de historia', ar: 'مشروع قصة قصيرة'),
    'script' => _pick(zh: '脚本创作工程', en: 'Script Project', ja: '脚本制作案件', es: 'Proyecto de guion', ar: 'مشروع سيناريو'),
    _ => _pick(zh: '模板工程', en: 'Template Project', ja: 'テンプレート案件', es: 'Proyecto de plantilla', ar: 'مشروع قالب'),
  };

  String draftSeedTitle1() => _pick(
    zh: '产品开箱预告',
    en: 'Product Unboxing Teaser',
    ja: '製品開封ティザー',
    es: 'Avance de unboxing',
    ar: 'إعلان فتح صندوق المنتج',
  );

  String draftSeedTitle2() => _pick(
    zh: '周末短片草稿',
    en: 'Weekend Short Draft',
    ja: '週末ショート下書き',
    es: 'Borrador de corto',
    ar: 'مسودة فيلم عطلة نهاية الأسبوع',
  );

  String draftDuplicateTitle(String originalTitle) => _pick(
    zh: '$originalTitle 副本',
    en: '$originalTitle Copy',
    ja: '$originalTitle コピー',
    es: '$originalTitle Copia',
    ar: 'نسخة $originalTitle',
  );

  // -------------------------------------------------------------------------
  // 3. DesktopInteraction shortcut labels (all 5 locales + const zh defaults)
  // -------------------------------------------------------------------------
  static const String zhShortcutToggleSnapping = '磁吸';
  static const String zhShortcutToggleMarker = '标记播放头';
  static const String zhShortcutTrimInToHead = '入点裁切到播放头';
  static const String zhShortcutTrimOutToHead = '出点裁切到播放头';
  static const String zhShortcutSplitAll = '分割所有未锁定轨道';
  static const String zhShortcutCopySelection = '复制选中片段';
  static const String zhShortcutPasteAtPlayhead = '在播放头粘贴片段';
  static const String zhShortcutPrevMarker = '上一个标记';
  static const String zhShortcutNextMarker = '下一个标记';

  String desktopShortcutLabelByName(String idName, String fallback) =>
      switch (idName) {
        'toggleSnapping' => _pick(zh: zhShortcutToggleSnapping, en: 'Snapping', ja: 'スナップ', es: 'Ajuste magnético', ar: 'الالتقاط المغناطيسي'),
        'toggleMarker' => _pick(zh: zhShortcutToggleMarker, en: 'Mark at Playhead', ja: '再生ヘッドにマーカー', es: 'Marcar en cabezal', ar: 'علامة عند رأس التشغيل'),
        'trimInToHead' => _pick(zh: zhShortcutTrimInToHead, en: 'Trim In to Playhead', ja: 'イン点を再生ヘッドへ', es: 'Recortar entrada al cabezal', ar: 'قص البداية إلى رأس التشغيل'),
        'trimOutToHead' => _pick(zh: zhShortcutTrimOutToHead, en: 'Trim Out to Playhead', ja: 'アウト点を再生ヘッドへ', es: 'Recortar salida al cabezal', ar: 'قص النهاية إلى رأس التشغيل'),
        'splitAll' => _pick(zh: zhShortcutSplitAll, en: 'Split All Unlocked Tracks', ja: '未ロック全トラックを分割', es: 'Dividir pistas desbloqueadas', ar: 'تقسيم جميع المسارات غير المقفلة'),
        'copySelection' => _pick(zh: zhShortcutCopySelection, en: 'Copy Selected Clip', ja: '選択クリップをコピー', es: 'Copiar clip seleccionado', ar: 'نسخ المقطع المحدد'),
        'pasteAtPlayhead' => _pick(zh: zhShortcutPasteAtPlayhead, en: 'Paste Clip at Playhead', ja: '再生ヘッドに貼り付け', es: 'Pegar clip en cabezal', ar: 'لصق المقطع عند رأس التشغيل'),
        'prevMarker' => _pick(zh: zhShortcutPrevMarker, en: 'Previous Marker', ja: '前のマーカー', es: 'Marcador anterior', ar: 'العلامة السابقة'),
        'nextMarker' => _pick(zh: zhShortcutNextMarker, en: 'Next Marker', ja: '次のマーカー', es: 'Marcador siguiente', ar: 'العلامة التالية'),
        _ => fallback,
      };
}

// ---------------------------------------------------------------------------
// 4. AgentMultistepComposer 5-locale UI catalog & NLP patterns
// ---------------------------------------------------------------------------

const Map<StudioUiLocale, Map<String, String>> agentMultistepStrings = {
  StudioUiLocale.zhHans: {
    'title': '组合剪辑',
    'toggle': '组合剪辑',
    'stepsRatio': '{n}/8 步',
    'planLabel': '组合剪辑（{n} 步）',
    'addHint': '输入 1 步或多步（用分号或换行分隔）…',
    'addBtn': '添加步骤',
    'confirm': '应用到时间线',
    'confirmDelete': '批准删除并应用全部（将删除 {n} 个片段）',
    'discard': '放弃组合',
    'repreview': '按最新时间线重新预览',
    'undo': '撤销整个组合',
    'redo': '重做整个组合',
    'restore': '恢复刚移除的步骤',
    'edit': '编辑',
    'save': '保存',
    'cancel': '取消',
    'moveUp': '上移',
    'moveDown': '下移',
    'remove': '移除',
    'details': '详情',
    'statusOk': '预览通过',
    'statusNoChange': '无变化',
    'statusError': '错误',
    'statusUnchecked': '因前步错误未检查',
    'emptyState': '当前没有步骤，请在下方添加 1–8 步剪辑指令。',
    'limitExceeded': '一次最多组合 8 步，已保留原有步骤。',
    'noTimelineChange': '时间线没有变化',
    'lockedError': '轨道或片段已锁定，请回剪辑台自行解锁后重新预览。',
    'manualEditGuard': '时间线已有其他更改，请到剪辑台的历史记录中撤销或重做。',
    'noCompound': '当前工程暂不支持一次应用多个步骤。',
    'panelActive': '工作台面板会话正在编辑中，请先应用或取消面板。',
    'nestedActive': '当前处于嵌套子序列编辑中，请退出嵌套编辑后再试。',
    'projectChanged': '工程或草稿已切换，旧组合已失效。',
    'revisionConflict': '时间线版本已更新，请按最新时间线重新预览。',
    'splitDepUnavailable': '依赖的分割步骤不可用。',
    'appliedBadge': '已应用（1 步撤销）',
    'undoneBadge': '已撤销整组',
    'replaceBanner': '当前已有未应用的组合草稿，是否用新复合句替换？',
    'replaceBtn': '替换当前组合',
    'keepBtn': '保留当前组合',
    'leftPart': '左半段',
    'rightPart': '右半段',
    'stepRef': '第 {n} 步 · {side}',
    'opSplit': '分割',
    'opDelete': '删除',
    'opOpacity': '不透明度',
    'opScale': '缩放',
    'opRotate': '旋转',
    'opResetTransform': '重置变换',
    'opAudioGain': '音频音量',
    'opDissolve': '叠化转场',
    'opCaption': '新增字幕',
    'opMarker': '新增标记',
    'opInvalid': '无法识别',
    'diffSummary': '总体差异：+{a} / ~{m} / -{r}',
    'sampleSplit': '在播放头分割',
    'sampleGain': '将音频音量设为 -6 dB',
    'sampleDissolve': '添加叠化转场',
    'sampleCaption': '加一条字幕：开场字幕',
  },
  StudioUiLocale.en: {
    'title': 'Combined edit',
    'toggle': 'Combined edit',
    'stepsRatio': '{n}/8 steps',
    'planLabel': 'Combined edit ({n} steps)',
    'addHint': 'Enter one or more steps separated by semicolons…',
    'addBtn': 'Add step',
    'confirm': 'Apply to timeline',
    'confirmDelete': 'Approve delete & apply all ({n} clips)',
    'discard': 'Discard',
    'repreview': 'Re-preview on latest timeline',
    'undo': 'Undo combined edit',
    'redo': 'Redo combined edit',
    'restore': 'Restore removed step',
    'edit': 'Edit',
    'save': 'Save',
    'cancel': 'Cancel',
    'moveUp': 'Move up',
    'moveDown': 'Move down',
    'remove': 'Remove',
    'details': 'Details',
    'statusOk': 'Preview OK',
    'statusNoChange': 'No change',
    'statusError': 'Error',
    'statusUnchecked': 'Unchecked',
    'emptyState': 'No steps yet. Add 1–8 timeline steps below.',
    'limitExceeded': 'Up to 8 steps per combined edit; existing steps kept.',
    'noTimelineChange': 'No timeline changes',
    'lockedError': 'Track or clip is locked. Unlock in the workbench and re-preview.',
    'manualEditGuard': 'Timeline changed after apply. Use workbench history to undo or redo.',
    'noCompound': 'This project does not support atomic multi-step edits.',
    'panelActive': 'A workbench panel session is active. Apply or cancel it first.',
    'nestedActive': 'Exit nested sequence editing before applying to root timeline.',
    'projectChanged': 'Project or draft switched; previous combined edit expired.',
    'revisionConflict': 'Timeline revision changed; re-preview on latest timeline.',
    'splitDepUnavailable': 'Referenced split step is unavailable.',
    'appliedBadge': 'Applied (1 undo step)',
    'undoneBadge': 'Combined edit undone',
    'replaceBanner': 'Replace the unapplied combined edit with the new prompt?',
    'replaceBtn': 'Replace current',
    'keepBtn': 'Keep current',
    'leftPart': 'left part',
    'rightPart': 'right part',
    'stepRef': 'Step {n} · {side}',
    'opSplit': 'Split',
    'opDelete': 'Delete',
    'opOpacity': 'Opacity',
    'opScale': 'Scale',
    'opRotate': 'Rotate',
    'opResetTransform': 'Reset transform',
    'opAudioGain': 'Audio gain',
    'opDissolve': 'Dissolve',
    'opCaption': 'Add caption',
    'opMarker': 'Add marker',
    'opInvalid': 'Unrecognized',
    'diffSummary': 'Overall diff: +{a} / ~{m} / -{r}',
    'sampleSplit': 'split at playhead',
    'sampleGain': 'set audio gain to -6 dB',
    'sampleDissolve': 'add dissolve 0.5s',
    'sampleCaption': 'add caption: Opening title',
  },
  StudioUiLocale.ja: {
    'title': '組み合わせ編集',
    'toggle': '組み合わせ編集',
    'stepsRatio': '{n}/8 ステップ',
    'planLabel': '組み合わせ編集（{n} ステップ）',
    'addHint': 'セミコロンまたは改行で手順を入力…',
    'addBtn': 'ステップ追加',
    'confirm': 'タイムラインに適用',
    'confirmDelete': '削除を承認してすべて適用（{n} クリップ）',
    'discard': '破棄',
    'repreview': '最新タイムラインで再プレビュー',
    'undo': '組み合わせ編集を元に戻す',
    'redo': '組み合わせ編集をやり直す',
    'restore': '削除したステップを復元',
    'edit': '編集',
    'save': '保存',
    'cancel': 'キャンセル',
    'moveUp': '上へ',
    'moveDown': '下へ',
    'remove': '削除',
    'details': '詳細',
    'statusOk': 'プレビューOK',
    'statusNoChange': '変更なし',
    'statusError': 'エラー',
    'statusUnchecked': '未確認',
    'emptyState': 'ステップがありません。下で1〜8件追加してください。',
    'limitExceeded': '最大 8 ステップまでです。既存のステップを保持しました。',
    'noTimelineChange': 'タイムラインに変更はありません',
    'lockedError': 'トラックまたはクリップがロックされています。解除後に再プレビューしてください。',
    'manualEditGuard': '適用後に他の変更がありました。編集履歴から元に戻してください。',
    'noCompound': 'このプロジェクトは複数ステップの一括適用に対応していません。',
    'panelActive': 'パネル編集中です。先に適用またはキャンセルしてください。',
    'nestedActive': 'ネスト編集を終了してからルートタイムラインに適用してください。',
    'projectChanged': 'プロジェクトが切り替わり、下書きは無効になりました。',
    'revisionConflict': 'タイムラインが更新されました。最新状態で再プレビューしてください。',
    'splitDepUnavailable': '参照先の分割ステップが利用できません。',
    'appliedBadge': '適用済み（1回の取り消し）',
    'undoneBadge': '元に戻しました',
    'replaceBanner': '未適用の組み合わせ編集を新しい指示で置き換えますか？',
    'replaceBtn': '置き換える',
    'keepBtn': '現在のまま保持',
    'leftPart': '左半分',
    'rightPart': '右半分',
    'stepRef': '手順 {n} · {side}',
    'opSplit': '分割',
    'opDelete': '削除',
    'opOpacity': '不透明度',
    'opScale': '拡大縮小',
    'opRotate': '回転',
    'opResetTransform': '変形リセット',
    'opAudioGain': '音声ゲイン',
    'opDissolve': 'ディゾルブ',
    'opCaption': '字幕追加',
    'opMarker': 'マーカー追加',
    'opInvalid': '未対応',
    'diffSummary': '差分：+{a} / ~{m} / -{r}',
    'sampleSplit': '再生ヘッドで分割',
    'sampleGain': '音声を -6 dB に設定',
    'sampleDissolve': 'ディゾルブを追加 0.5秒',
    'sampleCaption': '字幕を追加：オープニング',
  },
  StudioUiLocale.es: {
    'title': 'Edición combinada',
    'toggle': 'Edición combinada',
    'stepsRatio': '{n}/8 pasos',
    'planLabel': 'Edición combinada ({n} pasos)',
    'addHint': 'Introduce uno o más pasos separados por punto y coma…',
    'addBtn': 'Añadir paso',
    'confirm': 'Aplicar a la línea de tiempo',
    'confirmDelete': 'Aprobar eliminación y aplicar ({n} clips)',
    'discard': 'Descartar',
    'repreview': 'Volver a previsualizar',
    'undo': 'Deshacer edición combinada',
    'redo': 'Rehacer edición combinada',
    'restore': 'Restaurar paso eliminado',
    'edit': 'Editar',
    'save': 'Guardar',
    'cancel': 'Cancelar',
    'moveUp': 'Subir',
    'moveDown': 'Bajar',
    'remove': 'Quitar',
    'details': 'Detalles',
    'statusOk': 'Vista previa OK',
    'statusNoChange': 'Sin cambios',
    'statusError': 'Error',
    'statusUnchecked': 'Sin comprobar',
    'emptyState': 'No hay pasos. Añade de 1 a 8 pasos abajo.',
    'limitExceeded': 'Máximo 8 pasos por edición combinada; se mantienen los actuales.',
    'noTimelineChange': 'Sin cambios en la línea de tiempo',
    'lockedError': 'La pista o el clip está bloqueado. Desbloquéalo y vuelve a previsualizar.',
    'manualEditGuard': 'Hubo cambios posteriores. Usa el historial del editor para deshacer.',
    'noCompound': 'Este proyecto no admite aplicar varios pasos a la vez.',
    'panelActive': 'Hay una sesión de panel activa. Aplícala o cancélala primero.',
    'nestedActive': 'Sal de la secuencia anidada antes de aplicar en la raíz.',
    'projectChanged': 'El proyecto cambió; el borrador anterior caducó.',
    'revisionConflict': 'La línea de tiempo cambió; vuelve a previsualizar.',
    'splitDepUnavailable': 'El paso de división referido no está disponible.',
    'appliedBadge': 'Aplicado (1 paso de deshacer)',
    'undoneBadge': 'Edición combinada deshecha',
    'replaceBanner': '¿Reemplazar la edición combinada pendiente con el nuevo comando?',
    'replaceBtn': 'Reemplazar',
    'keepBtn': 'Conservar actual',
    'leftPart': 'parte izquierda',
    'rightPart': 'parte derecha',
    'stepRef': 'Paso {n} · {side}',
    'opSplit': 'Dividir',
    'opDelete': 'Eliminar',
    'opOpacity': 'Opacidad',
    'opScale': 'Escala',
    'opRotate': 'Rotar',
    'opResetTransform': 'Restablecer transformación',
    'opAudioGain': 'Audio',
    'opDissolve': 'Disolvencia',
    'opCaption': 'Añadir subtítulo',
    'opMarker': 'Añadir marcador',
    'opInvalid': 'No reconocido',
    'diffSummary': 'Resumen: +{a} / ~{m} / -{r}',
    'sampleSplit': 'dividir en el cursor',
    'sampleGain': 'ajustar audio a -6 dB',
    'sampleDissolve': 'añadir disolvencia 0.5s',
    'sampleCaption': 'añadir subtítulo: Inicio',
  },
  StudioUiLocale.ar: {
    'title': 'تحرير مركب',
    'toggle': 'تحرير مركب',
    'stepsRatio': '{n}/8 خطوات',
    'planLabel': 'تحرير مركب ({n} خطوات)',
    'addHint': 'أدخل خطوة أو أكثر مفصولة بفاصلة منقوطة…',
    'addBtn': 'إضافة خطوة',
    'confirm': 'تطبيق على المخطط الزمني',
    'confirmDelete': 'تأكيد الحذف وتطبيق الكل ({n} مقاطع)',
    'discard': 'تجاهل',
    'repreview': 'إعادة المعاينة على أحدث نسخة',
    'undo': 'تراجع عن التحرير المركب',
    'redo': 'إعادة التحرير المركب',
    'restore': 'استعادة الخطوة المحذوفة',
    'edit': 'تعديل',
    'save': 'حفظ',
    'cancel': 'إلغاء',
    'moveUp': 'أعلى',
    'moveDown': 'أسفل',
    'remove': 'إزالة',
    'details': 'تفاصيل',
    'statusOk': 'المعاينة جاهزة',
    'statusNoChange': 'لا تغيير',
    'statusError': 'خطأ',
    'statusUnchecked': 'لم يُفحص',
    'emptyState': 'لا توجد خطوات بعد. أضف من 1 إلى 8 خطوات أدناه.',
    'limitExceeded': 'الحد الأقصى 8 خطوات للتحرير المركب؛ تم الاحتفاظ بالخطوات الحالية.',
    'noTimelineChange': 'لا توجد تغييرات في المخطط الزمني',
    'lockedError': 'المسار أو المقطع مقفل. افتح القفل في ساحة التحرير ثم أعد المعاينة.',
    'manualEditGuard': 'تم تعديل المخطط الزمني لاحقًا. استخدم سجل المحرر للتراجع.',
    'noCompound': 'المشروع الحالي لا يدعم تطبيق عدة خطوات دفعة واحدة.',
    'panelActive': 'توجد جلسة لوحة نشطة. طبّقها أو ألغها أولًا.',
    'nestedActive': 'اخرج من تحرير التسلسل المتداخل أولًا.',
    'projectChanged': 'تم تبديل المشروع؛ انتهت صلاحية المسودة السابقة.',
    'revisionConflict': 'تغيّرت نسخة المخطط الزمني؛ أعد المعاينة.',
    'splitDepUnavailable': 'خطوة التقسيم المشار إليها غير متاحة.',
    'appliedBadge': 'تم التطبيق (خطوة تراجع واحدة)',
    'undoneBadge': 'تم التراجع عن المجموعة',
    'replaceBanner': 'هل تريد استبدال المسودة المركبة الحالية بالأمر الجديد؟',
    'replaceBtn': 'استبدال الحالي',
    'keepBtn': 'الاحتفاظ بالحالي',
    'leftPart': 'الجزء الأيسر',
    'rightPart': 'الجزء الأيمن',
    'stepRef': 'خطوة {n} · {side}',
    'opSplit': 'تقسيم',
    'opDelete': 'حذف',
    'opOpacity': 'الشفافية',
    'opScale': 'الحجم',
    'opRotate': 'تدوير',
    'opResetTransform': 'إعادة ضبط التحويل',
    'opAudioGain': 'مستوى الصوت',
    'opDissolve': 'تداخل',
    'opCaption': 'إضافة ترجمة',
    'opMarker': 'إضافة علامة',
    'opInvalid': 'غير معروف',
    'diffSummary': 'الفروق: +{a} / ~{m} / -{r}',
    'sampleSplit': 'قسّم عند رأس التشغيل',
    'sampleGain': 'اضبط الصوت على -6 dB',
    'sampleDissolve': 'أضف تداخلًا 0.5s',
    'sampleCaption': 'أضف ترجمة：مقدمة',
  },
};

abstract final class AgentMultistepNlpPatterns {
  static final RegExp compoundSplitAndDeleteZh = RegExp(
    r'^(?:在\s*(播放头|[\d٠-٩]+(?:[\.٫][\d٠-٩]+)?\s*(?:秒|s))\s*)?(?:切开|分割)并删(?:除)?右半段(?:\s*\[([^\]]+)\])?$',
  );
  static const String zhPrefixFirst = '先';
  static const String zhPlayhead = '播放头';
  static const String zhSplitAtPlayheadPrefix = '在播放头分割';
  static const String zhSplitAtPrefix = '在 ';
  static const String zhSplitWord = '分割';
  static const String zhDeleteRightHalf = '删除右半段';
  static const String zhCaptionWord = '字幕';
  static const String zhMarkerWord = '标记';
  static const String zhDotMarkerWord = '打点';
  static final RegExp connectorRe = RegExp(
    r'(?:然后|接着|随后|その後|\bthen\b|\bluego\b|(?<!\S)ثم(?!\S))',
    caseSensitive: false,
  );
  static final RegExp negationRe = RegExp(
    r"(?:不要|别|不删除|不修改|取消|\bdon't\b|\bdo not\b|\bnever\b|しないで|no\s+eliminar|لا\s+تحذف)",
    caseSensitive: false,
  );
  static final RegExp stepRefZhRe = RegExp(
    r'^第\s*([\d٠-٩]+)\s*步\s*(左半段|右半段)$',
  );
  static const String zhLeftHalf = '左半段';
  static const String zhRightHalf = '右半段';
  static const String jaLeftHalf = '左半分';
  static const String jaRightHalf = '右半分';
  static const String zhCurrentClip = '当前片段';
  static const String jaCurrentClip = '現在のクリップ';
  static const String targetPattern =
      r'(?:\[[^\]]+\]|第\s*[\d٠-٩]+\s*步\s*(?:左半段|右半段)|step\s*\d+\.(?:left|right)|左半段|右半段|当前片段|left\s+part|right\s+part|current\s+clip|左半分|右半分|現在のクリップ|parte\s+izquierda|parte\s+derecha|clip\s+actual|الجزء\s+الأيسر|الجزء\s+الأيمن|المقطع\s+الحالي)';
  static final RegExp addCaptionRe = RegExp(
    r'^(?:加一条字幕|添加字幕|add\s+(?:a\s+)?caption|字幕を追加|añadir\s+subtítulo|أضف\s+ترجمة)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );
  static final RegExp addMarkerRe = RegExp(
    r'^(?:(?:在播放头)?打点标记|添加标记|add\s+(?:a\s+)?marker|マーカーを追加|añadir\s+marcador|أضف\s+علامة)\s*[:：]\s*(.+)$',
    caseSensitive: false,
  );
  static final RegExp splitZhRe = RegExp(
    '^在\\s*(播放头|[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:秒|s)?\\s*(?:分割|切分)(?:\\s*($targetPattern))?\$',
  );
  static final RegExp splitJaRe = RegExp(
    '^(再生ヘッド|[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:秒|s)?で分割(?:\\s*($targetPattern))?\$',
  );
  static const String jaPlayhead = '再生ヘッド';
  static final RegExp deleteZhRe = RegExp(
    '^删(?:除)?\\s*($targetPattern)(?:并保留空隙)?\$',
  );
  static const String zhKeepGap = '保留空隙';
  static final RegExp deleteJaRe = RegExp('^($targetPattern)を削除\$');
  static final RegExp opacityZhRe = RegExp(
    '^将\\s*($targetPattern)?\\s*不透明度设为\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$',
  );
  static final RegExp opacityJaRe = RegExp(
    '^($targetPattern)の不透明度を\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%に設定\$',
  );
  static final RegExp scaleZhRe = RegExp(
    '^将\\s*($targetPattern)?\\s*缩放(?:为|设为)\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%\$',
  );
  static final RegExp scaleJaRe = RegExp(
    '^($targetPattern)を\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*%に拡大縮小\$',
  );
  static final RegExp rotateZhRe = RegExp(
    '^将\\s*($targetPattern)?\\s*旋转\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:度|°|deg)\$',
    caseSensitive: false,
  );
  static final RegExp rotateJaRe = RegExp(
    '^($targetPattern)を\\s*(-?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*(?:度|°)回転\$',
  );
  static final RegExp resetTransformZhRe = RegExp(
    '^重置\\s*($targetPattern)?\\s*变换\$',
  );
  static final RegExp resetTransformJaRe = RegExp(
    '^($targetPattern)の変形をリセット\$',
  );
  static const String zhLowerAudioGain = '降低音频增益';
  static final RegExp audioGainZhRe = RegExp(
    '^将(?:音频(?:音量|增益)|音量)(?:\\s*(\\[[^\\]]+\\]))?设为\\s*([+-]?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*dB\$',
    caseSensitive: false,
  );
  static final RegExp audioGainJaRe = RegExp(
    '^音声(?:\\s*(\\[[^\\]]+\\]))?を\\s*([+-]?[\\d٠-٩]+(?:[\\.٫][\\d٠-٩]+)?)\\s*dB\\s*に設定\$',
    caseSensitive: false,
  );
  static final RegExp dissolveZhRe = RegExp(
    r'^添加叠化转场(?:\s*([\d٠-٩]+(?:[\.٫][\d٠-٩]+)?)\s*(?:秒|s))?$',
    caseSensitive: false,
  );
  static final RegExp dissolveJaRe = RegExp(
    r'^ディゾルブを追加(?:\s*([\d٠-٩]+(?:[\.٫][\d٠-٩]+)?)\s*(?:秒|s))?$',
    caseSensitive: false,
  );
}
