/// 5-locale (zhHans/en/ja/es/ar) + Arabic RTL string tables for Slice A51:
/// Background Task Pipeline, Background Task Center, Draft Save Status Pill,
/// and Compact Workbench Drawer.
///
/// Web-safe: zero `dart:io`, zero `flutter/material.dart`, zero dialogs,
/// zero hardcoded colors, zero `DateTime.now`, zero `Timer.`, zero
/// `runtimeType.toString()`.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'draft_save_status_pill.dart';
import 'workbench_locale.dart';

/// Resolves the active [StudioUiLocale] from [WorkbenchLocaleScope], defaulting
/// to [StudioUiLocale.zhHans] when no scope is mounted.
StudioUiLocale resolveA51Locale(BuildContext context) {
  return WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
}

/// 5-locale strings for [BackgroundTaskPipelinePanel].
final class A51TaskPipelineStrings {
  const A51TaskPipelineStrings(this.locale);

  final StudioUiLocale locale;

  static A51TaskPipelineStrings of(BuildContext context) {
    return A51TaskPipelineStrings(resolveA51Locale(context));
  }

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) => switch (locale) {
    StudioUiLocale.en => en,
    StudioUiLocale.ja => ja,
    StudioUiLocale.es => es,
    StudioUiLocale.ar => ar,
    StudioUiLocale.zhHans => zh,
  };

  String get panelTitle => _pick(
    zh: '后台任务中心与队列管线',
    en: 'Background Task Pipeline',
    ja: 'バックグラウンドタスクキュー',
    es: 'Cola de tareas en segundo plano',
    ar: 'مركز مهام الخلفية وصف الانتظار',
  );

  String get resumeQueue => _pick(zh: '恢复队列', en: 'Resume Queue', ja: 'キューを再開', es: 'Reanudar cola', ar: 'استئناف الصف');
  String get pauseQueue => _pick(zh: '暂停队列', en: 'Pause Queue', ja: 'キューを一時停止', es: 'Pausar cola', ar: 'إيقاف الصف مؤقتاً');
  String get resumeQueueTooltip => _pick(zh: '恢复全部后台任务队列', en: 'Resume all background task queues', ja: 'すべてのバックグラウンドタスクキューを再開', es: 'Reanudar todas las colas en segundo plano', ar: 'استئناف جميع صفوف مهام الخلفية');
  String get pauseQueueTooltip => _pick(zh: '暂停全部后台任务队列', en: 'Pause all background task queues', ja: 'すべてのバックグラウンドタスクキューを一時停止', es: 'Pausar todas las colas en segundo plano', ar: 'إيقاف جميع صفوف مهام الخلفية مؤقتاً');
  String get clearCompleted => _pick(zh: '清理已完成', en: 'Clear Completed', ja: '完了済みをクリア', es: 'Limpiar completadas', ar: 'مسح المكتملة');
  String get clearCompletedTooltip => _pick(zh: '清理已完成或已取消的任务记录', en: 'Clear completed or canceled task records', ja: '完了またはキャンセル済みのタスク履歴を削除', es: 'Limpiar registros de tareas completadas o canceladas', ar: 'مسح سجلات المهام المكتملة أو الملغاة');
  String get collapse => _pick(zh: '收起', en: 'Collapse', ja: '折りたたむ', es: 'Contraer', ar: 'طي');
  String get collapseTooltip => _pick(zh: '收起后台任务中心', en: 'Collapse background task center', ja: 'バックグラウンドタスクセンターを折りたたむ', es: 'Contraer centro de tareas', ar: 'طي مركز مهام الخلفية');
  String runningCount(int n) => _pick(zh: '进行中 $n', en: 'Running $n', ja: '実行中 $n', es: 'En curso $n', ar: 'قيد التشغيل $n');
  String queuedCount(int n) => _pick(zh: '排队 $n', en: 'Queued $n', ja: '待機中 $n', es: 'En cola $n', ar: 'في الانتظار $n');
  String get playbackPaused => _pick(zh: '播放中已自动让路暂停', en: 'Auto-paused for playback priority', ja: '再生優先のため自動一時停止中', es: 'En pausa automática por reproducción', ar: 'تم الإيقاف تلقائياً لأولوية التشغيل');
  String get manualPaused => _pick(zh: '已手动暂停', en: 'Paused Manually', ja: '手動一時停止中', es: 'En pausa manual', ar: 'متوقف يدوياً');
  String staleCount(int n) => _pick(zh: '待重算 $n', en: 'Needs Recompute $n', ja: '再計算待ち $n', es: 'Por recalcular $n', ar: 'بحاجة لإعادة حساب $n');
  String failedCount(int n) => _pick(zh: '失败 $n', en: 'Failed $n', ja: '失敗 $n', es: 'Fallidas $n', ar: 'فشل $n');
  String get zeroBurnInGuard => _pick(zh: '零烧录守卫：字幕改动不失效视频缓存', en: 'Zero burn-in guard: caption edits do not invalidate video cache', ja: '焼き込み禁止ガード：字幕変更で映像キャッシュは無効化されません', es: 'Sin incrustación: editar subtítulos no invalida la caché de vídeo', ar: 'حماية عدم الحرق: تعديل الترجمة لا يبطل ذاكرة الفيديو');

  String filterLabel(TaskCenterFilter filter) => switch (filter) {
    TaskCenterFilter.all => _pick(zh: '全部', en: 'All', ja: 'すべて', es: 'Todo', ar: 'الكل'),
    TaskCenterFilter.running => _pick(zh: '进行中', en: 'Running', ja: '実行中', es: 'En curso', ar: 'قيد التشغيل'),
    TaskCenterFilter.queued => _pick(zh: '排队中', en: 'Queued', ja: '待機中', es: 'En cola', ar: 'في الانتظار'),
    TaskCenterFilter.paused => _pick(zh: '已暂停', en: 'Paused', ja: '一時停止', es: 'En pausa', ar: 'متوقف'),
    TaskCenterFilter.stale => _pick(zh: '已失效', en: 'Stale', ja: '失効', es: 'Obsoletas', ar: 'قديمة'),
    TaskCenterFilter.failed => _pick(zh: '失败', en: 'Failed', ja: '失敗', es: 'Fallidas', ar: 'فاشلة'),
    TaskCenterFilter.finished => _pick(zh: '已完成', en: 'Completed', ja: '完了', es: 'Completadas', ar: 'مكتملة'),
  };

  String filterTooltip(String label) => _pick(zh: '筛选：$label', en: 'Filter: $label', ja: 'フィルター：$label', es: 'Filtrar: $label', ar: 'تصفية: $label');
  String get emptyState => _pick(zh: '当前筛选下暂无后台任务。所有重任务均在后台排队执行，不阻塞当前剪辑。', en: 'No background tasks match this filter. Heavy jobs run queued in the background without blocking editing.', ja: 'この条件に一致するタスクはありません。重い処理は編集を妨げずバックグラウンドで順次実行されます。', es: 'No hay tareas en segundo plano para este filtro. Los trabajos pesados se ejecutan sin bloquear la edición.', ar: 'لا توجد مهام خلفية لهذا المرشح. تعمل المهام الثقيلة في الخلفية دون إعاقة التحرير.');
  String attemptLabel(int attempt) => _pick(zh: '第 $attempt 次尝试', en: 'Attempt $attempt', ja: '試行 $attempt 回目', es: 'Intento $attempt', ar: 'المحاولة $attempt');
  String topoLabel(int indexPlusOne, String upstream) => _pick(zh: '拓扑序 #$indexPlusOne · 上游：$upstream', en: 'Topo #$indexPlusOne · Upstream: $upstream', ja: 'トポ順 #$indexPlusOne · 上流：$upstream', es: 'Orden #$indexPlusOne · Origen: $upstream', ar: 'الترتيب #$indexPlusOne · المصدر: $upstream');
  String dependsOnLabel(String chain) => _pick(zh: '依赖顺序：$chain', en: 'Dependencies: $chain', ja: '依存順：$chain', es: 'Dependencias: $chain', ar: 'الاعتماديات: $chain');
  String writeLocksLabel(String locks) => _pick(zh: '互斥写锁：$locks', en: 'Mutex Write Locks: $locks', ja: '排他書込ロック：$locks', es: 'Bloqueos de escritura: $locks', ar: 'أقفال الكتابة الحصرية: $locks');
  String resourcesLabel(String res) => _pick(zh: '资源槽：$res', en: 'Resource Slots: $res', ja: 'リソース枠：$res', es: 'Ranuras de recurso: $res', ar: 'موارد التنفيذ: $res');

  String resourceSlot(TaskResourceSlot slot) => switch (slot) {
    TaskResourceSlot.playbackExclusive => _pick(zh: '播放独占', en: 'Playback Exclusive', ja: '再生占有', es: 'Exclusivo de reproducción', ar: 'حصري للتشغيل'),
    TaskResourceSlot.cpuDecodeEncode => _pick(zh: 'CPU编解码', en: 'CPU Codec', ja: 'CPU コーデック', es: 'Códec CPU', ar: 'ترميز المعالج'),
    TaskResourceSlot.gpuOrNeural => _pick(zh: 'GPU/推理', en: 'GPU/Neural', ja: 'GPU/推論', es: 'GPU/Inferencia', ar: 'الرسوميات/الاستدلال'),
    TaskResourceSlot.diskIo => _pick(zh: '磁盘IO', en: 'Disk I/O', ja: 'ディスク I/O', es: 'E/S de disco', ar: 'إدخال وإخراج القرص'),
    TaskResourceSlot.exportExclusive => _pick(zh: '导出独占', en: 'Export Exclusive', ja: '書き出し占有', es: 'Exclusivo de exportación', ar: 'حصري للتصدير'),
  };

  String waitReasonLabel(String reason) => _pick(zh: '排队原因：$reason', en: 'Wait Reason: $reason', ja: '待機理由：$reason', es: 'Motivo de espera: $reason', ar: 'سبب الانتظار: $reason');
  String staleNotice(String? detail) => _pick(zh: '前序参数已变动，结果已失效：${detail ?? '需重新计算以保持一致'}', en: 'Upstream parameters changed; result stale: ${detail ?? 'recompute required for consistency'}', ja: '上流パラメーターが変更され結果が失効しました：${detail ?? '整合性のため再計算が必要です'}', es: 'Los parámetros previos cambiaron; resultado obsoleto: ${detail ?? 'se requiere recalcular'}', ar: 'تغيرت المعاملات السابقة وأصبحت النتيجة قديمة: ${detail ?? 'يلزم إعادة الحساب للاتساق'}');
  String get recomputeNow => _pick(zh: '一键重算', en: 'Recompute', ja: '再計算', es: 'Recalcular', ar: 'إعادة الحساب');
  String recomputeTooltip(String title) => _pick(zh: '重新计算已失效任务 $title', en: 'Recompute stale task $title', ja: '失効タスク $title を再計算', es: 'Recalcular tarea obsoleta $title', ar: 'إعادة حساب المهمة القديمة $title');
  String get requeueExport => _pick(zh: '重排导出', en: 'Requeue Export', ja: '書き出し再登録', es: 'Reencolar exportación', ar: 'إعادة جدولة التصدير');
  String requeueExportTooltip(String target) => _pick(zh: '重新入队过期导出任务 $target', en: 'Requeue stale export task $target', ja: '期限切れ書き出しタスク $target を再登録', es: 'Reencolar exportación obsoleta $target', ar: 'إعادة جدولة مهمة التصدير القديمة $target');
  String get retry => _pick(zh: '重试', en: 'Retry', ja: '再試行', es: 'Reintentar', ar: 'إعادة المحاولة');
  String retryTooltip(String title) => _pick(zh: '重试失败任务 $title', en: 'Retry failed task $title', ja: '失敗したタスク $title を再試行', es: 'Reintentar tarea fallida $title', ar: 'إعادة محاولة المهمة الفاشلة $title');
  String get cancel => _pick(zh: '取消', en: 'Cancel', ja: 'キャンセル', es: 'Cancelar', ar: 'إلغاء');
  String cancelTooltip(String title) => _pick(zh: '取消任务 $title', en: 'Cancel task $title', ja: 'タスク $title をキャンセル', es: 'Cancelar tarea $title', ar: 'إلغاء المهمة $title');

  String pillSummary(TaskCenterSummary summary) {
    if (locale == StudioUiLocale.zhHans) return A51TaskCenterStrings.formatTaskBarPillSummary(summary);
    return _pick(
      zh: A51TaskCenterStrings.formatTaskBarPillSummary(summary),
      en: '${summary.runningCount} running · ${summary.queuedCount} queued · ${summary.overallProgressPercent}%',
      ja: '実行中 ${summary.runningCount} · 待機 ${summary.queuedCount} · ${summary.overallProgressPercent}%',
      es: '${summary.runningCount} en curso · ${summary.queuedCount} en cola · ${summary.overallProgressPercent}%',
      ar: '${summary.runningCount} قيد التشغيل · ${summary.queuedCount} بالانتظار · ${summary.overallProgressPercent}%',
    );
  }

  String? _localizeSystemKindZh(String kindZh) => switch (kindZh) {
    '源媒体探测' => _pick(zh: kindZh, en: 'Source Media Probe', ja: 'ソースメディア解析', es: 'Análisis de medio fuente', ar: 'فحص الوسائط المصدر'),
    '智能预渲染' => _pick(zh: kindZh, en: 'Smart Prerender', ja: 'スマートプリレンダー', es: 'Prerrenderizado inteligente', ar: 'التصيير المسبق الذكي'),
    '代理预渲染' => _pick(zh: kindZh, en: 'Proxy Prerender', ja: 'プロキシプリレンダー', es: 'Prerrenderizado de proxy', ar: 'التصيير المسبق للوسائط البديلة'),
    '缩略图条' => _pick(zh: kindZh, en: 'Filmstrip Thumbnails', ja: 'サムネイルストリップ', es: 'Tira de miniaturas', ar: 'شريط المصغرات'),
    '音频波形' => _pick(zh: kindZh, en: 'Audio Waveform', ja: '音声波形', es: 'Forma de onda de audio', ar: 'الموجة الصوتية'),
    '高分代理转码' => _pick(zh: kindZh, en: 'High-Res Proxy', ja: '高解像度プロキシ', es: 'Proxy de alta resolución', ar: 'وسائط بديلة عالية الدقة'),
    '本地字幕识别' => _pick(zh: kindZh, en: 'Local Speech-to-Text', ja: 'ローカル音声字幕化', es: 'Reconocimiento de subtítulos local', ar: 'التعرف المحلي على الترجمة'),
    'AI 人声分轨' => _pick(zh: kindZh, en: 'AI Vocal Separation', ja: 'AIボーカル分離', es: 'Separación vocal IA', ar: 'فصل الصوت بالذكاء الاصطناعي'),
    'AI 智能抠像' => _pick(zh: kindZh, en: 'AI Smart Matting', ja: 'AIスマート切り抜き', es: 'Recorte inteligente IA', ar: 'عزل ذكي بالذكاء الاصطناعي'),
    'AI 智能擦除' => _pick(zh: kindZh, en: 'AI Object Removal', ja: 'AIスマート消去', es: 'Eliminación inteligente IA', ar: 'مسح ذكي بالذكاء الاصطناعي'),
    'AI 超分辨率' => _pick(zh: kindZh, en: 'AI Super Resolution', ja: 'AI超解像', es: 'Superresolución IA', ar: 'دقة فائقة بالذكاء الاصطناعي'),
    'AI 降噪' => _pick(zh: kindZh, en: 'AI Denoise', ja: 'AIノイズ除去', es: 'Reducción de ruido IA', ar: 'إزالة الضوضاء بالذكاء الاصطناعي'),
    'AI 遮罩跟踪' => _pick(zh: kindZh, en: 'AI Mask Tracking', ja: 'AIマスクトラッキング', es: 'Seguimiento de máscara IA', ar: 'تتبع القناع بالذكاء الاصطناعي'),
    'AI 语音合成' => _pick(zh: kindZh, en: 'AI Voice Synthesis', ja: 'AI音声合成', es: 'Síntesis de voz IA', ar: 'توليد الصوت بالذكاء الاصطناعي'),
    '本地音乐生成' => _pick(zh: kindZh, en: 'Local Music Generation', ja: 'ローカル音楽生成', es: 'Generación musical local', ar: 'توليد الموسيقى محلياً'),
    '字幕交付导出' => _pick(zh: kindZh, en: 'Caption Export', ja: '字幕書き出し', es: 'Exportación de subtítulos', ar: 'تصدير الترجمة'),
    '导出渲染' => _pick(zh: kindZh, en: 'Export Render', ja: '書き出しレンダリング', es: 'Renderizado de exportación', ar: 'تصيير التصدير'),
    '工程归档' => _pick(zh: kindZh, en: 'Project Archive', ja: 'プロジェクトアーカイブ', es: 'Archivo de proyecto', ar: 'أرشفة المشروع'),
    '远端预渲染' => _pick(zh: kindZh, en: 'Remote Prerender', ja: 'リモートプリレンダー', es: 'Prerrenderizado remoto', ar: 'التصيير المسبق عن بُعد'),
    '后台任务' => _pick(zh: kindZh, en: 'Background Task', ja: 'バックグラウンドタスク', es: 'Tarea en segundo plano', ar: 'مهمة خلفية'),
    _ => null,
  };

  String rowStateLabel(TaskCenterRowState state) => switch (state) {
    TaskCenterRowState.queued => _pick(zh: '排队中', en: 'Queued', ja: '待機中', es: 'En cola', ar: 'في الانتظار'),
    TaskCenterRowState.running => _pick(zh: '进行中', en: 'Running', ja: '実行中', es: 'En curso', ar: 'قيد التشغيل'),
    TaskCenterRowState.playbackPaused => _pick(zh: '播放暂停', en: 'Paused for Playback', ja: '再生優先停止', es: 'Pausa por reproducción', ar: 'متوقف للتشغيل'),
    TaskCenterRowState.manuallyPaused => _pick(zh: '已暂停', en: 'Paused', ja: '一時停止', es: 'En pausa', ar: 'متوقف'),
    TaskCenterRowState.throttledPaused => _pick(zh: '已暂停', en: 'Throttled', ja: '抑制停止', es: 'Limitado', ar: 'متوقف مؤقتاً'),
    TaskCenterRowState.stale => _pick(zh: '已失效', en: 'Stale', ja: '失効', es: 'Obsoleta', ar: 'قديمة'),
    TaskCenterRowState.completed => _pick(zh: '已完成', en: 'Completed', ja: '完了', es: 'Completada', ar: 'مكتملة'),
    TaskCenterRowState.failed => _pick(zh: '失败', en: 'Failed', ja: '失敗', es: 'Fallida', ar: 'فاشلة'),
    TaskCenterRowState.canceled => _pick(zh: '已取消', en: 'Canceled', ja: 'キャンセル済み', es: 'Cancelada', ar: 'ملغاة'),
    TaskCenterRowState.blockedByDependency => _pick(zh: '依赖失败', en: 'Blocked by Dependency', ja: '依存タスク失敗', es: 'Bloqueada por dependencia', ar: 'متوقفة بسبب الاعتماد'),
  };

  /// Preserves user-supplied custom task titles verbatim; translates only
  /// exact system-generated kind prefixes while keeping any ` · <target>` suffix.
  String taskTitle(TaskCenterItem item, BackgroundMediaJob? job) {
    final raw = item.titleZh;
    if (locale == StudioUiLocale.zhHans) return raw;
    // Explicit user/custom title in metadata is always preserved verbatim.
    final customMetaTitle = job?.metadata['titleZh'];
    if (customMetaTitle != null && customMetaTitle.isNotEmpty) {
      return raw;
    }
    final exactKind = _localizeSystemKindZh(raw);
    if (exactKind != null) return exactKind;
    const sep = ' · ';
    final sepIdx = raw.indexOf(sep);
    if (sepIdx > 0) {
      final prefix = raw.substring(0, sepIdx);
      final localizedPrefix = _localizeSystemKindZh(prefix);
      if (localizedPrefix != null) {
        final suffix = raw.substring(sepIdx + sep.length);
        return '$localizedPrefix$sep$suffix';
      }
    }
    return raw;
  }

  String? localizeOptionalReason(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return localizeDynamicText(raw, fallbackKind: 'reason');
  }

  String _localizeSlotLabel(String rawSlot) => switch (rawSlot) {
    'CPU 编解码' => _pick(
      zh: rawSlot,
      en: 'CPU Decode/Encode',
      ja: 'CPU デコード/エンコード',
      es: 'Decodificación/codificación CPU',
      ar: 'فك/تشفير المعالج CPU',
    ),
    'GPU / 神经网络' => _pick(
      zh: rawSlot,
      en: 'GPU / Neural',
      ja: 'GPU / ニューラル',
      es: 'GPU / Neuronal',
      ar: 'معالج الرسوميات / الشبكة العصبية',
    ),
    '磁盘读写' => _pick(
      zh: rawSlot,
      en: 'Disk I/O',
      ja: 'ディスク I/O',
      es: 'E/S de disco',
      ar: 'قراءة/كتابة القرص',
    ),
    '播放独占' => _pick(
      zh: rawSlot,
      en: 'Playback Exclusive',
      ja: '再生専有',
      es: 'Exclusivo de reproducción',
      ar: 'حصري للتشغيل',
    ),
    _ => rawSlot,
  };

  String _localizeDepRef(String rawRef) {
    final openIdx = rawRef.indexOf('（');
    final closeIdx = rawRef.endsWith('）') ? rawRef.length - 1 : -1;
    if (openIdx > 0 && closeIdx > openIdx) {
      final kindPart = rawRef.substring(0, openIdx);
      final idPart = rawRef.substring(openIdx + 1, closeIdx);
      final locKind = _localizeSystemKindZh(kindPart) ?? kindPart;
      return '$locKind ($idPart)';
    }
    return _localizeSystemKindZh(rawRef) ?? rawRef;
  }

  /// Translates only known system-generated reasons/prefixes; preserves
  /// user-facing or unknown error details verbatim instead of overwriting them.
  String localizeDynamicText(String raw, {required String fallbackKind}) {
    if (locale == StudioUiLocale.zhHans || raw.isEmpty) return raw;
    const closureSuffix = '；请返回原功能重新触发';
    if (raw.endsWith(closureSuffix)) {
      final base = raw.substring(0, raw.length - closureSuffix.length);
      final locBase = localizeDynamicText(base, fallbackKind: fallbackKind);
      return _pick(
        zh: raw,
        en: '$locBase; return to the source panel to re-trigger',
        ja: '$locBase（元の機能から再実行してください）',
        es: '$locBase; vuelve al panel original para relanzar',
        ar: '$locBase؛ عُد إلى اللوحة الأصلية لإعادة التشغيل',
      );
    }
    switch (raw) {
      case '音频增益曲线已调整':
        return _pick(
          zh: raw,
          en: 'Audio gain curve changed',
          ja: '音声ゲインカーブが変更されました',
          es: 'Curva de ganancia de audio modificada',
          ar: 'تغير منحنى كسب الصوت',
        );
      case '工程已改，需重新入队（不会静默重导）':
        return _pick(
          zh: raw,
          en: 'Project changed; re-queue required (no silent re-export)',
          ja: 'プロジェクトが変更されました。再キューが必要です（自動再書き出ししません）',
          es: 'Proyecto modificado; requiere reencolar (sin reexportación silenciosa)',
          ar: 'تم تعديل المشروع؛ يلزم إعادة الإدراج في الصف (دون تصدير صامت)',
        );
      case '智能缓存命中':
        return _pick(
          zh: raw,
          en: 'Smart cache hit',
          ja: 'スマートキャッシュヒット',
          es: 'Acierto de caché inteligente',
          ar: 'إصابة الذاكرة المؤقتة الذكية',
        );
      case '上游已变动，需一键重跑':
        return _pick(
          zh: raw,
          en: 'Upstream changed; rerun available',
          ja: '上流が変更されました。再実行できます',
          es: 'El origen cambió; se puede reejecutar',
          ar: 'تغير المصدر السابق؛ يمكن إعادة التشغيل',
        );
      case '上游已变动，请返回原功能重新触发':
        return _pick(
          zh: raw,
          en: 'Upstream changed; trigger again from source panel',
          ja: '上流が変更されました。元の機能から再実行してください',
          es: 'El origen cambió; vuelve a lanzarlo desde su función',
          ar: 'تغير المصدر السابق؛ أعد التشغيل من الأداة الأصلية',
        );
      case '前置依赖失败，已阻断':
        return _pick(
          zh: raw,
          en: 'Blocked by failed dependency',
          ja: '前提タスクの失敗によりブロック中',
          es: 'Bloqueada por dependencia fallida',
          ar: 'محظورة بسبب فشل مهمة سابقة',
        );
      case '已手动暂停后台任务':
        return _pick(
          zh: raw,
          en: 'Background tasks manually paused',
          ja: 'バックグラウンドタスクを手動停止中',
          es: 'Tareas en segundo plano pausadas manualmente',
          ar: 'تم إيقاف مهام الخلفية يدوياً',
        );
      case '失败退避中，等待自动重试':
        return _pick(
          zh: raw,
          en: 'Retry backoff; waiting to retry automatically',
          ja: '失敗バックオフ中・自動再試行待機',
          es: 'En espera tras fallo; reintento automático',
          ar: 'في فترة انتظار بعد الفشل؛ بانتظار إعادة المحاولة تلقائياً',
        );
      case '导出降级暂停：用户导出进行中':
        return _pick(
          zh: raw,
          en: 'Throttled: user export in progress',
          ja: '書き出し優先のため一時停止中',
          es: 'Pausada por exportación de usuario en curso',
          ar: 'متوقفة مؤقتاً: تصدير المستخدم قيد التنفيذ',
        );
      case '播放中已暂停后台任务':
      case '正在播放，后台作业已暂停或降并发':
        return _pick(
          zh: raw,
          en: 'Playback active; background work paused or throttled',
          ja: '再生中のためバックグラウンド処理を一時停止または並列制限中',
          es: 'Reproducción activa; tareas en segundo plano pausadas o limitadas',
          ar: 'التشغيل نشط؛ تم إيقاف مهام الخلفية أو تقليل التوازي',
        );
      case '调度就绪':
        return _pick(
          zh: raw,
          en: 'Scheduler ready',
          ja: 'スケジューラ準備完了',
          es: 'Planificador listo',
          ar: 'المجدول جاهز',
        );
      case '尚未达到空闲恢复窗口':
        return _pick(
          zh: raw,
          en: 'Waiting for idle resume window',
          ja: 'アイドル再開ウィンドウ待機中',
          es: 'Esperando ventana de reanudación inactiva',
          ar: 'بانتظار نافذة الاستئناف عند الخمول',
        );
      case '电量低于阈值且未在充电，已自动暂停':
        return _pick(
          zh: raw,
          en: 'Low battery while unplugged; automatically paused',
          ja: 'バッテリー残量低下（未充電）のため自動一時停止',
          es: 'Batería baja sin cargador; pausado automáticamente',
          ar: 'البطارية منخفضة دون شحن؛ تم الإيقاف تلقائياً',
        );
      case '设备处于严重或临界热状态，已自动暂停':
        return _pick(
          zh: raw,
          en: 'Device thermal state critical; automatically paused',
          ja: '端末の高温状態のため自動一時停止',
          es: 'Estado térmico crítico; pausado automáticamente',
          ar: 'حرارة الجهاز حرجة؛ تم الإيقاف تلقائياً',
        );
      case '设备较热，已降低后台并发':
        return _pick(
          zh: raw,
          en: 'Device warm; background concurrency reduced',
          ja: '端末温度上昇のためバックグラウンド並列数を低減中',
          es: 'Dispositivo caliente; concurrencia en segundo plano reducida',
          ar: 'الجهاز دافئ؛ تم تقليل توازي مهام الخلفية',
        );
      case '可用磁盘预算不足，已自动暂停':
        return _pick(
          zh: raw,
          en: 'Insufficient disk budget; automatically paused',
          ja: 'ディスク容量予算不足のため自動一時停止',
          es: 'Espacio en disco insuficiente; pausado automáticamente',
          ar: 'مساحة القرص المتاحة غير كافية؛ تم الإيقاف تلقائياً',
        );
    }
    if (raw.startsWith('已失效（') && raw.endsWith('），可一键重跑')) {
      final inner = raw.substring('已失效（'.length, raw.length - '），可一键重跑'.length);
      final locInner = localizeDynamicText(inner, fallbackKind: 'stale');
      return _pick(
        zh: raw,
        en: 'Stale ($locInner); click to recompute',
        ja: '失効（$locInner）・ワンクリックで再計算',
        es: 'Obsoleta ($locInner); recalcular con un clic',
        ar: 'قديمة ($locInner)؛ أعد الحساب بنقرة',
      );
    }
    if (raw.startsWith('已失效（') && raw.endsWith('），请返回原功能重新触发')) {
      final inner = raw.substring('已失效（'.length, raw.length - '），请返回原功能重新触发'.length);
      final locInner = localizeDynamicText(inner, fallbackKind: 'stale');
      return _pick(
        zh: raw,
        en: 'Stale ($locInner); re-trigger from source panel',
        ja: '失効（$locInner）・元の機能から再実行してください',
        es: 'Obsoleta ($locInner); relanzar desde el panel original',
        ar: 'قديمة ($locInner)؛ أعد التشغيل من اللوحة الأصلية',
      );
    }
    if (raw.startsWith('导出失败：')) {
      final detail = raw.substring('导出失败：'.length);
      return _pick(
        zh: raw,
        en: 'Export failed: $detail',
        ja: '書き出し失敗: $detail',
        es: 'Error de exportación: $detail',
        ar: 'فشل التصدير: $detail',
      );
    }
    if (raw.startsWith('失败：')) {
      final detail = raw.substring('失败：'.length);
      return _pick(
        zh: raw,
        en: 'Failed: $detail',
        ja: '失敗: $detail',
        es: 'Error: $detail',
        ar: 'فشل: $detail',
      );
    }
    if (raw.startsWith('等待依赖失败：')) {
      final detail = _localizeDepRef(raw.substring('等待依赖失败：'.length));
      return _pick(
        zh: raw,
        en: 'Blocked by failed dependency: $detail',
        ja: '依存タスク失敗でブロック: $detail',
        es: 'Bloqueada por dependencia fallida: $detail',
        ar: 'محظورة بسبب فشل المهمة السابقة: $detail',
      );
    }
    if (raw.startsWith('等待前置任务：')) {
      final detail = _localizeDepRef(raw.substring('等待前置任务：'.length));
      return _pick(
        zh: raw,
        en: 'Waiting for dependency: $detail',
        ja: '依存タスク待機中: $detail',
        es: 'Esperando dependencia: $detail',
        ar: 'بانتظار المهمة السابقة: $detail',
      );
    }
    if (raw.startsWith('等待资源互斥：')) {
      final detail = _localizeSlotLabel(raw.substring('等待资源互斥：'.length));
      return _pick(
        zh: raw,
        en: 'Waiting for exclusive resource: $detail',
        ja: '排他リソース待機中: $detail',
        es: 'Esperando recurso exclusivo: $detail',
        ar: 'بانتظار المورد الحصري: $detail',
      );
    }
    if (raw.startsWith('等待片段写锁：')) {
      final detail = raw.substring('等待片段写锁：'.length);
      return _pick(
        zh: raw,
        en: 'Waiting for clip write lock: $detail',
        ja: 'クリップ書込ロック待機中: $detail',
        es: 'Esperando bloqueo de escritura: $detail',
        ar: 'بانتظار قفل كتابة المقطع: $detail',
      );
    }
    if (raw.startsWith('执行器不可用：')) {
      final detail = raw.substring('执行器不可用：'.length);
      return _pick(
        zh: raw,
        en: 'Runner unavailable: $detail',
        ja: '実行エンジン利用不可: $detail',
        es: 'Ejecutor no disponible: $detail',
        ar: 'المشغّل غير متاح: $detail',
      );
    }
    // Preserve any unknown custom reason or user-supplied text verbatim.
    return raw;
  }
}

/// 5-locale helpers for [BackgroundTaskCenterPanel].
final class A51TaskCenterStrings {
  const A51TaskCenterStrings._();

  static const String exportRenderTitlePrefixZh = '导出渲染 · ';

  static String formatTaskBarPillSummary(
    TaskCenterSummary summary, {
    StudioUiLocale locale = StudioUiLocale.zhHans,
  }) {
    String pick({
      required String zh,
      required String en,
      required String ja,
      required String es,
      required String ar,
    }) => switch (locale) {
      StudioUiLocale.en => en,
      StudioUiLocale.ja => ja,
      StudioUiLocale.es => es,
      StudioUiLocale.ar => ar,
      StudioUiLocale.zhHans => zh,
    };

    final parts = <String>[
      pick(
        zh: '任务中心',
        en: 'Task Center',
        ja: 'タスクセンター',
        es: 'Centro de tareas',
        ar: 'مركز المهام',
      ),
    ];
    if (summary.runningCount > 0) {
      final n = summary.runningCount;
      parts.add(
        pick(
          zh: '运行$n',
          en: 'Running $n',
          ja: '実行$n',
          es: 'En curso $n',
          ar: 'قيد التشغيل $n',
        ),
      );
    }
    if (summary.queuedCount > 0) {
      final n = summary.queuedCount;
      parts.add(
        pick(
          zh: '待$n',
          en: 'Queued $n',
          ja: '待機$n',
          es: 'En cola $n',
          ar: 'في الانتظار $n',
        ),
      );
    }
    if (summary.isPlaybackPaused) {
      parts.add(
        pick(
          zh: '播放暂停',
          en: 'Playback Paused',
          ja: '再生一時停止',
          es: 'Pausa por reproducción',
          ar: 'متوقف للتشغيل',
        ),
      );
    } else if (summary.isManuallyPaused) {
      parts.add(
        pick(
          zh: '已暂停',
          en: 'Paused',
          ja: '一時停止',
          es: 'En pausa',
          ar: 'متوقف مؤقتاً',
        ),
      );
    }
    if (summary.staleExportCount > 0) {
      final n = summary.staleExportCount;
      parts.add(
        pick(
          zh: '需重排$n',
          en: 'Stale $n',
          ja: '再計算$n',
          es: 'Por recalcular $n',
          ar: 'إعادة حساب $n',
        ),
      );
    }
    if (summary.failedCount > 0) {
      final n = summary.failedCount;
      parts.add(
        pick(
          zh: '失败$n',
          en: 'Failed $n',
          ja: '失敗$n',
          es: 'Fallidas $n',
          ar: 'فشل $n',
        ),
      );
    }
    if (summary.runningCount > 0 || summary.queuedCount > 0) {
      parts.add('${summary.overallProgressPercent}%');
    } else if (summary.totalCount > 0) {
      final n = summary.totalCount;
      parts.add(
        pick(
          zh: '$n项',
          en: '$n items',
          ja: '$n件',
          es: '$n elem.',
          ar: '$n عناصر',
        ),
      );
    }
    return parts.join('·');
  }
}

/// 5-locale text-to-state classifier and system detail/notice translator
/// for [DraftSaveStatusPill].
final class A51DraftSavePillStrings {
  const A51DraftSavePillStrings._();

  /// Preserves the exact original zh-CN classification semantics without broad
  /// English substring matching (so filenames like `error.mp4` never trigger
  /// false error states).
  static DraftSavePillState stateForText(String text) {
    if (text.contains('仅保存在内存')) {
      return DraftSavePillState.memoryOnly;
    }
    if (text.contains('失败') ||
        text.contains('损坏') ||
        text.contains('不可用')) {
      return DraftSavePillState.error;
    }
    if (text.contains('正在保存')) return DraftSavePillState.saving;
    if (text.contains('未保存')) {
      return text == '尚未保存'
          ? DraftSavePillState.idle
          : DraftSavePillState.pending;
    }
    if (text.contains('已保存') || text.contains('已恢复')) {
      return DraftSavePillState.saved;
    }
    return DraftSavePillState.idle;
  }

  /// Translates known desktop shell system draft details and portability
  /// notices across all 5 locales while preserving unknown custom text verbatim.
  static String localizeDetailOrNotice(StudioUiLocale locale, String raw) {
    if (locale == StudioUiLocale.zhHans) return raw;
    String pick({
      required String en,
      required String ja,
      required String es,
      required String ar,
    }) => switch (locale) {
      StudioUiLocale.en => en,
      StudioUiLocale.ja => ja,
      StudioUiLocale.es => es,
      StudioUiLocale.ar => ar,
      StudioUiLocale.zhHans => raw,
    };
    return switch (raw) {
      '尚未保存' => pick(
        en: 'Not saved yet',
        ja: '未保存',
        es: 'Aún sin guardar',
        ar: 'لم يُحفظ بعد',
      ),
      '草稿已恢复' => pick(
        en: 'Draft restored',
        ja: '下書きを復元しました',
        es: 'Borrador restaurado',
        ar: 'تمت استعادة المسودة',
      ),
      '正在保存草稿…' => pick(
        en: 'Saving draft…',
        ja: '下書きを保存中…',
        es: 'Guardando borrador…',
        ar: 'جارٍ حفظ المسودة…',
      ),
      '草稿已保存' => pick(
        en: 'Draft saved',
        ja: '下書きを保存しました',
        es: 'Borrador guardado',
        ar: 'تم حفظ المسودة',
      ),
      '有未保存的更改' => pick(
        en: 'Unsaved changes',
        ja: '未保存の変更があります',
        es: 'Cambios sin guardar',
        ar: 'تغييرات غير محفوظة',
      ),
      '存储不可用；当前仅保存在内存' => pick(
        en: 'Storage unavailable; kept in memory only',
        ja: 'ストレージ利用不可・メモリ内のみ保持',
        es: 'Almacenamiento no disponible; guardado solo en memoria',
        ar: 'التخزين غير متاح؛ محفوظ في الذاكرة فقط',
      ),
      '保存失败；编辑仍在内存' => pick(
        en: 'Save failed; edits remain in memory',
        ja: '保存に失敗しました（編集内容はメモリ内に保持）',
        es: 'Error al guardar; los cambios siguen en memoria',
        ar: 'فشل الحفظ؛ لا تزال التعديلات في الذاكرة',
      ),
      '保存失败，已留在当前草稿；请重试后再切换' => pick(
        en: 'Save failed; stayed on current draft. Retry before switching.',
        ja: '保存に失敗したため現在の下書きに留まりました。再試行してから切り替えてください。',
        es: 'Error al guardar; se mantuvo el borrador actual. Reintenta antes de cambiar.',
        ar: 'فشل الحفظ؛ تم البقاء في المسودة الحالية. أعد المحاولة قبل التبديل.',
      ),
      '任务记录保存失败，已留在当前草稿；请重试后再切换' => pick(
        en: 'Failed to save task records; stayed on current draft. Retry before switching.',
        ja: 'タスク履歴の保存に失敗しました。再試行してから切り替えてください。',
        es: 'Error al guardar los registros de tareas; se mantuvo el borrador actual. Reintenta antes de cambiar.',
        ar: 'فشل حفظ سجلات المهام؛ تم البقاء في المسودة الحالية. أعد المحاولة قبل التبديل.',
      ),
      '当前草稿不可跨端迁移' => pick(
        en: 'Current draft is not portable across devices',
        ja: '現在の下書きはクロスデバイス移行できません',
        es: 'El borrador actual no se puede migrar entre dispositivos',
        ar: 'المسودة الحالية غير قابلة للنقل عبر الأجهزة',
      ),
      _ => raw,
    };
  }
}

/// 5-locale strings for [CompactWorkbenchBottomBar] and [CompactInspectorDrawer].
final class A51CompactDrawerStrings {
  const A51CompactDrawerStrings(this.locale);

  final StudioUiLocale locale;

  static A51CompactDrawerStrings of(BuildContext context) {
    return A51CompactDrawerStrings(resolveA51Locale(context));
  }

  static String categoryLabelZh(String id) => switch (id) {
    'edit' => '剪辑',
    'audio' => '音频',
    'text' => '文字',
    'sticker' => '贴纸',
    'effects' => '特效',
    'transitions' => '转场',
    _ => id,
  };

  String get themeToggleTooltip => switch (locale) {
    StudioUiLocale.en => 'Appearance & Theme',
    StudioUiLocale.ja => '外観テーマ',
    StudioUiLocale.es => 'Tema y apariencia',
    StudioUiLocale.ar => 'المظهر والسمات',
    StudioUiLocale.zhHans => '外观主题',
  };
}
