/// Five-locale strings for the local AI background task panel.
/// Web-safe: no dart:io. Reads WorkbenchLocaleScope; defaults to zh-CN.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

enum LocalAiTextKey {
  title,
  subtitle,
  kindStemSplit,
  kindInpaint,
  kindSuperResolution,
  kindTts,
  kindMusicGeneration,
  maskPathLabel,
  ttsTextLabel,
  musicEngineLabel,
  engineAceStep,
  engineYue2,
  musicStyleLabel,
  musicLyricsLabel,
  submit,
  taskListTitle,
  emptyTasks,
  stateQueued,
  stateRunning,
  stateCompleted,
  stateFailed,
  stateCanceled,
  stateStale,
  stateUpstreamUnavailable,
  stateDiscarded,
  stateInterrupted,
  resume,
  cancel,
  retry,
  rerun,
  addToMediaBin,
  addToTimeline,
  targetClip,
  noTargetClip,
  upstream,
  upstreamDenoise,
  upstreamInpaint,
  upstreamVisualEffects,
  upstreamSourceAudio,
  upstreamSourceVisual,
  jobId,
  progress,
  artifacts,
  roleVocals,
  roleDrums,
  roleBass,
  roleOther,
  roleImage,
  roleSpeech,
  roleMusic,
  unavailable,
  appliedToMediaBin,
  appliedToTimeline,
  errorInputRequired,
  errorMaskRequired,
  errorTextRequired,
  errorClipNotFound,
  errorTrackLocked,
  errorPanelSessionActive,
  errorTaskNotReady,
  errorTrackNotFound,
  errorRuntimeUnavailable,
  errorUpstreamUnavailable,
  errorFailed,
  errorStemEmpty,
  errorProbeFailed,
  errorCanceled,
  errorArtifactMissing,
  errorArtifactMismatch,
  errorInterrupted,
  errorPersistWriteFailed,
  errorPersistCorrupt,
  errorPersistNewerVersion,
  errorPersistLimit,
  errorProjectRestoreFailed,
  errorGeneric,
}

const Map<LocalAiTextKey, List<String>> _table = {
  // order: zh-CN, en, ja, es, ar
  LocalAiTextKey.title: ['本地 AI 后台处理', 'Local AI background processing', 'ローカル AI バックグラウンド処理', 'Procesamiento local de IA en segundo plano', 'معالجة الذكاء الاصطناعي المحلية في الخلفية'],
  LocalAiTextKey.subtitle: ['提交后可继续剪辑，完成后由你决定是否添加结果', 'Keep editing after submitting, then choose whether to add the result', '送信後も編集を続けられ、完了後に結果を追加するか選べます', 'Sigue editando tras enviar y luego decide si añadir el resultado', 'واصل التحرير بعد الإرسال ثم اختر ما إذا كنت ستضيف النتيجة'],
  LocalAiTextKey.upstreamDenoise: ['语音降噪', 'Voice denoise', '音声ノイズ除去', 'Reducción de ruido de voz', 'إزالة ضوضاء الصوت'],
  LocalAiTextKey.upstreamInpaint: ['智能擦除', 'Smart erase', 'スマート消去', 'Borrado inteligente', 'المسح الذكي'],
  LocalAiTextKey.upstreamVisualEffects: ['画面效果', 'Visual effects', '映像エフェクト', 'Efectos visuales', 'تأثيرات الصورة'],
  LocalAiTextKey.upstreamSourceAudio: ['源音频', 'Source audio', '元の音声', 'Audio de origen', 'الصوت المصدر'],
  LocalAiTextKey.upstreamSourceVisual: ['源画面', 'Source picture', '元の映像', 'Imagen de origen', 'الصورة المصدر'],
  LocalAiTextKey.kindStemSplit: ['人声分轨', 'Vocal stem split', 'ボーカル分離', 'Separación de pistas vocales', 'فصل المسارات الصوتية'],
  LocalAiTextKey.kindInpaint: ['智能擦除', 'Smart erase', 'スマート消去', 'Borrado inteligente', 'المسح الذكي'],
  LocalAiTextKey.kindSuperResolution: ['超分辨率', 'Super resolution', '超解像', 'Súper resolución', 'الدقة الفائقة'],
  LocalAiTextKey.kindTts: ['语音合成', 'Text to speech', '音声合成', 'Texto a voz', 'تحويل النص إلى كلام'],
  LocalAiTextKey.kindMusicGeneration: ['本地音乐生成', 'Local music generation', 'ローカル音楽生成', 'Generación local de música', 'توليد الموسيقى محليًا'],
  LocalAiTextKey.maskPathLabel: ['擦除区域蒙版路径', 'Erase mask path', '消去マスクのパス', 'Ruta de la máscara de borrado', 'مسار قناع المسح'],
  LocalAiTextKey.ttsTextLabel: ['要朗读的文本', 'Text to read aloud', '読み上げるテキスト', 'Texto para leer en voz alta', 'النص المراد قراءته'],
  LocalAiTextKey.musicEngineLabel: ['音乐引擎', 'Music engine', '音楽エンジン', 'Motor de música', 'محرك الموسيقى'],
  LocalAiTextKey.engineAceStep: ['ACE-Step', 'ACE-Step', 'ACE-Step', 'ACE-Step', 'ACE-Step'],
  LocalAiTextKey.engineYue2: ['YuE2', 'YuE2', 'YuE2', 'YuE2', 'YuE2'],
  LocalAiTextKey.musicStyleLabel: ['风格描述', 'Style description', 'スタイルの説明', 'Descripción del estilo', 'وصف النمط'],
  LocalAiTextKey.musicLyricsLabel: ['歌词', 'Lyrics', '歌詞', 'Letra', 'كلمات الأغنية'],
  LocalAiTextKey.submit: ['后台处理', 'Process in background', 'バックグラウンドで処理', 'Procesar en segundo plano', 'المعالجة في الخلفية'],
  LocalAiTextKey.taskListTitle: ['本地 AI 任务', 'Local AI tasks', 'ローカル AI タスク', 'Tareas locales de IA', 'مهام الذكاء الاصطناعي المحلية'],
  LocalAiTextKey.emptyTasks: ['还没有本地 AI 任务', 'No local AI tasks yet', 'ローカル AI タスクはまだありません', 'Aún no hay tareas locales de IA', 'لا توجد مهام ذكاء اصطناعي محلية بعد'],
  LocalAiTextKey.stateQueued: ['正在排队', 'Queued', '待機中', 'En cola', 'في قائمة الانتظار'],
  LocalAiTextKey.stateRunning: ['处理中', 'Processing', '処理中', 'Procesando', 'قيد المعالجة'],
  LocalAiTextKey.stateCompleted: ['已完成，待添加', 'Done, ready to add', '完了、追加待ち', 'Completado, listo para añadir', 'اكتمل، جاهز للإضافة'],
  LocalAiTextKey.stateFailed: ['处理失败', 'Failed', '処理に失敗しました', 'Error de procesamiento', 'فشلت المعالجة'],
  LocalAiTextKey.stateCanceled: ['已取消', 'Canceled', 'キャンセル済み', 'Cancelado', 'أُلغي'],
  LocalAiTextKey.stateStale: ['上游已变化，待重跑', 'Upstream changed, needs rerun', '上流が変更されました。再実行が必要です', 'El origen cambió, hay que volver a procesar', 'تغيّر المصدر، يلزم إعادة التشغيل'],
  LocalAiTextKey.stateUpstreamUnavailable: ['上游产物不可用', 'Upstream result unavailable', '上流の結果を利用できません', 'Resultado previo no disponible', 'نتيجة المصدر غير متاحة'],
  LocalAiTextKey.stateInterrupted: ['上次中断，待恢复', 'Interrupted (pending resume)', '前回中断（再開待ち）', 'Interrumpida (pendiente)', 'متوقفة (بانتظار الاستئناف)'],
  LocalAiTextKey.resume: ['继续', 'Resume', '再開', 'Reanudar', 'استئناف'],
  LocalAiTextKey.errorArtifactMissing: ['产物文件已缺失，请重新处理', 'Artifact file missing; please rerun', '出力ファイルが見つかりません。再実行してください', 'Falta el archivo de resultado; vuelve a ejecutar', 'ملف النتيجة مفقود؛ يرجى إعادة التشغيل'],
  LocalAiTextKey.errorArtifactMismatch: ['产物文件已变化，校验不通过', 'Artifact file changed; checksum mismatch', '出力ファイルが変更されました（ハッシュ不一致）', 'El archivo de resultado cambió; suma de verificación inválida', 'تغير ملف النتيجة؛ عدم تطابق التجزئة'],
  LocalAiTextKey.errorInterrupted: ['上次关闭时中断，点击继续将从起点重新处理', 'Interrupted on last close; click Resume to restart', '前回終了時に中断しました。再開すると最初から再処理します', 'Interrumpida al cerrar; pulsa Reanudar para reiniciar', 'توقفت عند الإغلاق السابق؛ اضغط استئناف لإعادة البدء'],
  LocalAiTextKey.errorPersistWriteFailed: ['任务记录保存失败，请重试保存', 'Failed to save task records; retry save', 'タスク記録の保存に失敗しました。再試行してください', 'Error al guardar los registros de tareas; reintenta', 'فشل حفظ سجلات المهام؛ أعد المحاولة'],
  LocalAiTextKey.errorPersistCorrupt: ['任务记录文件已损坏，原文件已保留', 'Task record file is corrupt; original preserved', 'タスク記録ファイルが破損しています（元ファイルを保持）', 'El archivo de registros está dañado; se conserva el original', 'ملف سجلات المهام تالف؛ تم الاحتفاظ بالأصل'],
  LocalAiTextKey.errorPersistNewerVersion: ['任务记录来自较新版本，已只读保留原文件', 'Task records are from a newer version; kept read-only', 'タスク記録は新しいバージョンのため読み取り専用で保持しています', 'Los registros son de una versión más nueva; solo lectura', 'سجلات المهام من إصدار أحدث؛ تم الاحتفاظ بها للقراءة فقط'],
  LocalAiTextKey.errorPersistLimit: ['任务记录已达上限，请先清除已结束记录', 'Task record limit reached; clear finished records first', 'タスク記録の上限に達しました。終了済み記録を消去してください', 'Límite de registros alcanzado; limpia las tareas finalizadas', 'تم بلوغ حد سجلات المهام؛ امسح السجلات المنتهية أولاً'],
  LocalAiTextKey.errorProjectRestoreFailed: ['工程未能恢复，任务记录已保留', 'Project failed to restore; task records preserved', 'プロジェクトを復元できませんでした（タスク記録は保持）', 'No se pudo restaurar el proyecto; registros conservados', 'تعذرت استعادة المشروع؛ تم الاحتفاظ بسجلات المهام'],
  LocalAiTextKey.stateDiscarded: ['结果已丢弃', 'Result discarded', '結果は破棄されました', 'Resultado descartado', 'تم تجاهل النتيجة'],
  LocalAiTextKey.cancel: ['取消', 'Cancel', 'キャンセル', 'Cancelar', 'إلغاء'],
  LocalAiTextKey.retry: ['重试', 'Retry', '再試行', 'Reintentar', 'إعادة المحاولة'],
  LocalAiTextKey.rerun: ['重新处理', 'Process again', '再処理', 'Procesar de nuevo', 'إعادة المعالجة'],
  LocalAiTextKey.addToMediaBin: ['添加到素材库', 'Add to media library', 'メディアライブラリに追加', 'Añadir a la biblioteca', 'إضافة إلى مكتبة الوسائط'],
  LocalAiTextKey.addToTimeline: ['添加到时间线', 'Add to timeline', 'タイムラインに追加', 'Añadir a la línea de tiempo', 'إضافة إلى المخطط الزمني'],
  LocalAiTextKey.targetClip: ['目标片段', 'Target clip', '対象クリップ', 'Clip de destino', 'المقطع المستهدف'],
  LocalAiTextKey.noTargetClip: ['未选择片段', 'No clip selected', 'クリップが選択されていません', 'Ningún clip seleccionado', 'لم يتم تحديد مقطع'],
  LocalAiTextKey.upstream: ['上游', 'Upstream', '上流', 'Origen previo', 'المصدر السابق'],
  LocalAiTextKey.jobId: ['任务编号', 'Task ID', 'タスク ID', 'ID de tarea', 'معرّف المهمة'],
  LocalAiTextKey.progress: ['进度', 'Progress', '進捗', 'Progreso', 'التقدم'],
  LocalAiTextKey.artifacts: ['生成结果', 'Results', '生成結果', 'Resultados', 'النتائج'],
  LocalAiTextKey.roleVocals: ['人声', 'Vocals', 'ボーカル', 'Voces', 'الغناء'],
  LocalAiTextKey.roleDrums: ['鼓', 'Drums', 'ドラム', 'Batería', 'الطبول'],
  LocalAiTextKey.roleBass: ['贝斯', 'Bass', 'ベース', 'Bajo', 'الجهير'],
  LocalAiTextKey.roleOther: ['其他伴奏', 'Other accompaniment', 'その他の伴奏', 'Otro acompañamiento', 'مصاحبة أخرى'],
  LocalAiTextKey.roleImage: ['图片', 'Image', '画像', 'Imagen', 'صورة'],
  LocalAiTextKey.roleSpeech: ['语音', 'Speech', '音声', 'Voz', 'كلام'],
  LocalAiTextKey.roleMusic: ['音乐', 'Music', '音楽', 'Música', 'موسيقى'],
  LocalAiTextKey.unavailable: ['当前平台不可用本地 AI 处理', 'Local AI processing is unavailable on this platform', 'このプラットフォームではローカル AI 処理を利用できません', 'El procesamiento local de IA no está disponible en esta plataforma', 'معالجة الذكاء الاصطناعي المحلية غير متاحة على هذه المنصة'],
  LocalAiTextKey.appliedToMediaBin: ['已添加到素材库', 'Added to media library', 'メディアライブラリに追加しました', 'Añadido a la biblioteca', 'تمت الإضافة إلى مكتبة الوسائط'],
  LocalAiTextKey.appliedToTimeline: ['已添加到时间线', 'Added to timeline', 'タイムラインに追加しました', 'Añadido a la línea de tiempo', 'تمت الإضافة إلى المخطط الزمني'],
  LocalAiTextKey.errorInputRequired: ['找不到可用的输入素材', 'No usable input media found', '利用できる入力メディアが見つかりません', 'No se encontró un medio de entrada utilizable', 'لم يتم العثور على وسائط إدخال صالحة'],
  LocalAiTextKey.errorMaskRequired: ['请先选择擦除区域蒙版', 'Choose an erase mask first', '先に消去マスクを選択してください', 'Elige primero una máscara de borrado', 'اختر قناع المسح أولاً'],
  LocalAiTextKey.errorTextRequired: ['请输入要朗读的文本', 'Enter the text to read aloud', '読み上げるテキストを入力してください', 'Introduce el texto para leer en voz alta', 'أدخل النص المراد قراءته'],
  LocalAiTextKey.errorClipNotFound: ['目标片段不存在', 'Target clip does not exist', '対象クリップが存在しません', 'El clip de destino no existe', 'المقطع المستهدف غير موجود'],
  LocalAiTextKey.errorTrackLocked: ['目标轨道已锁定，无法添加', 'Target track is locked, cannot add', '対象トラックがロックされているため追加できません', 'La pista de destino está bloqueada, no se puede añadir', 'المسار المستهدف مقفل، لا يمكن الإضافة'],
  LocalAiTextKey.errorPanelSessionActive: ['请先应用或取消当前面板调整', 'Apply or cancel the current panel adjustment first', '先に現在のパネル調整を適用またはキャンセルしてください', 'Primero aplica o cancela el ajuste actual del panel', 'طبّق أو ألغِ تعديل اللوحة الحالي أولاً'],
  LocalAiTextKey.errorTaskNotReady: ['结果尚未完成或已失效，无法添加', 'Result is not ready or no longer valid, cannot add', '結果が未完了または無効なため追加できません', 'El resultado no está listo o ya no es válido, no se puede añadir', 'النتيجة غير جاهزة أو لم تعد صالحة، لا يمكن الإضافة'],
  LocalAiTextKey.errorTrackNotFound: ['目标轨道不存在', 'Target track does not exist', '対象トラックが存在しません', 'La pista de destino no existe', 'المسار المستهدف غير موجود'],
  LocalAiTextKey.errorRuntimeUnavailable: ['当前平台不可用本地 AI 处理', 'Local AI processing is unavailable on this platform', 'このプラットフォームではローカル AI 処理を利用できません', 'El procesamiento local de IA no está disponible en esta plataforma', 'معالجة الذكاء الاصطناعي المحلية غير متاحة على هذه المنصة'],
  LocalAiTextKey.errorUpstreamUnavailable: ['上游产物不可用，未使用原始素材代替', 'Upstream result unavailable; original media was not used instead', '上流の結果を利用できないため、元のメディアで代用していません', 'Resultado previo no disponible; no se usó el medio original en su lugar', 'نتيجة المصدر غير متاحة؛ لم يتم استخدام الوسائط الأصلية بدلاً منها'],
  LocalAiTextKey.errorFailed: ['本地处理失败，可重试', 'Local processing failed, you can retry', 'ローカル処理に失敗しました。再試行できます', 'El procesamiento local falló, puedes reintentar', 'فشلت المعالجة المحلية، يمكنك إعادة المحاولة'],
  LocalAiTextKey.errorStemEmpty: ['没有生成任何分轨', 'No stems were produced', '分離されたトラックがありません', 'No se generó ninguna pista', 'لم يتم إنتاج أي مسارات'],
  LocalAiTextKey.errorProbeFailed: ['无法读取生成结果的信息', 'Could not read the generated result details', '生成結果の情報を読み取れませんでした', 'No se pudieron leer los detalles del resultado', 'تعذرت قراءة تفاصيل النتيجة'],
  LocalAiTextKey.errorCanceled: ['任务已取消', 'Task canceled', 'タスクはキャンセルされました', 'Tarea cancelada', 'تم إلغاء المهمة'],
  LocalAiTextKey.errorGeneric: ['操作未完成', 'Action not completed', '操作は完了しませんでした', 'La acción no se completó', 'لم يكتمل الإجراء'],
};

int _indexOf(StudioUiLocale locale) => switch (locale) {
  StudioUiLocale.zhHans => 0,
  StudioUiLocale.en => 1,
  StudioUiLocale.ja => 2,
  StudioUiLocale.es => 3,
  StudioUiLocale.ar => 4,
};

final class LocalAiBackgroundStrings {
  const LocalAiBackgroundStrings(this.locale);
  final StudioUiLocale locale;

  static LocalAiBackgroundStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return LocalAiBackgroundStrings(store?.locale ?? StudioUiLocale.zhHans);
  }

  bool get isRtl => locale == StudioUiLocale.ar;

  String text(LocalAiTextKey key) => _table[key]![_indexOf(locale)];

  /// True when every key has a non-empty string in every locale.
  static bool get isComplete => LocalAiTextKey.values.every(
    (k) => _table[k] != null && _table[k]!.length == 5 && _table[k]!.every((s) => s.trim().isNotEmpty),
  );

  String kind(String kindName) => switch (kindName) {
    'stemSplit' => text(LocalAiTextKey.kindStemSplit),
    'inpaint' => text(LocalAiTextKey.kindInpaint),
    'superResolution' => text(LocalAiTextKey.kindSuperResolution),
    'tts' => text(LocalAiTextKey.kindTts),
    _ => text(LocalAiTextKey.kindMusicGeneration),
  };

  String upstream(String code) => switch (code) {
    'denoise' => text(LocalAiTextKey.upstreamDenoise),
    'inpaint' => text(LocalAiTextKey.upstreamInpaint),
    'visualEffects' => text(LocalAiTextKey.upstreamVisualEffects),
    'sourceAudio' => text(LocalAiTextKey.upstreamSourceAudio),
    'sourceVisual' => text(LocalAiTextKey.upstreamSourceVisual),
    _ => code,
  };

  String role(String role) => switch (role) {
    'vocals' => text(LocalAiTextKey.roleVocals),
    'drums' => text(LocalAiTextKey.roleDrums),
    'bass' => text(LocalAiTextKey.roleBass),
    'other' => text(LocalAiTextKey.roleOther),
    'image' => text(LocalAiTextKey.roleImage),
    'speech' => text(LocalAiTextKey.roleSpeech),
    'music' => text(LocalAiTextKey.roleMusic),
    _ => role,
  };

  String error(String? code) => switch (code) {
    null => '',
    'AI_ACTION_INPUT_REQUIRED' || 'LOCAL_AI_INPUT_REQUIRED' => text(LocalAiTextKey.errorInputRequired),
    'LOCAL_AI_MASK_REQUIRED' => text(LocalAiTextKey.errorMaskRequired),
    'LOCAL_AI_TEXT_REQUIRED' => text(LocalAiTextKey.errorTextRequired),
    'LOCAL_AI_CLIP_NOT_FOUND' => text(LocalAiTextKey.errorClipNotFound),
    'LOCAL_AI_TRACK_LOCKED' => text(LocalAiTextKey.errorTrackLocked),
    'LOCAL_AI_PANEL_SESSION_ACTIVE' => text(LocalAiTextKey.errorPanelSessionActive),
    'LOCAL_AI_TASK_NOT_READY' => text(LocalAiTextKey.errorTaskNotReady),
    'LOCAL_AI_TRACK_NOT_FOUND' => text(LocalAiTextKey.errorTrackNotFound),
    'LOCAL_RUNTIME_UNAVAILABLE' => text(LocalAiTextKey.errorRuntimeUnavailable),
    'LOCAL_AI_UPSTREAM_UNAVAILABLE' => text(LocalAiTextKey.errorUpstreamUnavailable),
    'STEM_OUTPUT_EMPTY' => text(LocalAiTextKey.errorStemEmpty),
    'ARTIFACT_PROBE_FAILED' => text(LocalAiTextKey.errorProbeFailed),
    'LOCAL_AI_CANCELED' => text(LocalAiTextKey.errorCanceled),
    'LOCAL_AI_ARTIFACT_MISSING' => text(LocalAiTextKey.errorArtifactMissing),
    'LOCAL_AI_ARTIFACT_MISMATCH' => text(LocalAiTextKey.errorArtifactMismatch),
    'LOCAL_AI_INTERRUPTED' => text(LocalAiTextKey.errorInterrupted),
    'LOCAL_AI_PERSIST_WRITE_FAILED' => text(LocalAiTextKey.errorPersistWriteFailed),
    'LOCAL_AI_PERSIST_CORRUPT' => text(LocalAiTextKey.errorPersistCorrupt),
    'LOCAL_AI_PERSIST_NEWER_VERSION' => text(LocalAiTextKey.errorPersistNewerVersion),
    'LOCAL_AI_PERSIST_LIMIT' => text(LocalAiTextKey.errorPersistLimit),
    'LOCAL_AI_PROJECT_RESTORE_FAILED' => text(LocalAiTextKey.errorProjectRestoreFailed),
    'AI_ACTION_FAILED' || 'LOCAL_AI_FAILED' => text(LocalAiTextKey.errorFailed),
    _ => text(LocalAiTextKey.errorFailed),
  };
}

/// Keeps technical values (paths, hashes, ids, percentages) left-to-right.
class LocalAiLtrText extends StatelessWidget {
  const LocalAiLtrText(this.value, {super.key, this.style});
  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text(value, style: style, overflow: TextOverflow.ellipsis),
    );
  }
}
