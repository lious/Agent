/// Group A #4: Persistent top-bar background task progress badge and inline
/// expandable task list with 5 locales, Arabic RTL layout & LTR technical
/// isolation, and M47 dynamic skinning.
///
/// Web-safe: material_ui only, no platform IO, no modal dialogs, dynamic
/// EditingBayPalette colors only, no wall-clock, no periodic timers.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'background_task_center_panel.dart';
import 'local_ai_background_task_i18n.dart';
import 'local_ai_background_tasks.dart';
import 'local_ai_task_persistence.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';
import 'workbench_session.dart';

/// 5-locale string catalog for the top-bar task badge, inline list, and all
/// [BackgroundTaskKind] enum values (never leaks metadata['titleZh'] in
/// non-zh locales).
final class WorkbenchTaskBadgeStrings {
  const WorkbenchTaskBadgeStrings(this.locale);

  final StudioUiLocale locale;

  static WorkbenchTaskBadgeStrings of(BuildContext context) {
    final store =
        WorkbenchLocaleScope.maybeOf(context) ?? WorkbenchLocaleStore.shared;
    return WorkbenchTaskBadgeStrings(store.locale);
  }

  String _pick(String zh, String en, String ja, String es, String ar) =>
      switch (locale) {
        StudioUiLocale.zhHans => zh,
        StudioUiLocale.en => en,
        StudioUiLocale.ja => ja,
        StudioUiLocale.es => es,
        StudioUiLocale.ar => ar,
      };

  String get title => _pick(
    '后台任务',
    'Background Tasks',
    'バックグラウンドタスク',
    'Tareas en segundo plano',
    'المهام في الخلفية',
  );

  String get emptySemantics => _pick(
    '后台任务：暂无任务',
    'Background tasks: none',
    'バックグラウンドタスク：なし',
    'Tareas en segundo plano: ninguna',
    'المهام في الخلفية: لا توجد مهام',
  );

  String get emptyList => _pick(
    '暂无后台任务',
    'No background tasks',
    'バックグラウンドタスクはありません',
    'Sin tareas en segundo plano',
    'لا توجد مهام في الخلفية',
  );

  String get restoring => _pick(
    '正在恢复任务记录',
    'Restoring task records',
    'タスク記録を復元中',
    'Restaurando registros de tareas',
    'جارٍ استعادة سجلات المهام',
  );

  String pendingResumeCount(int n) => _pick(
    '$n 项待恢复',
    '$n to resume',
    '$n 件再開待ち',
    '$n por reanudar',
    '$n بانتظار الاستئناف',
  );

  String activeCount(int n) => _pick(
    '$n 项进行中',
    '$n active',
    '$n 件実行中',
    '$n activas',
    '$n نشطة',
  );

  String failedCount(int n) => _pick(
    '$n 项失败',
    '$n failed',
    '$n 件失敗',
    '$n fallidas',
    '$n فشلت',
  );

  String staleCount(int n) => _pick(
    '$n 项待重跑',
    '$n stale',
    '$n 件再実行待ち',
    '$n pendientes',
    '$n تحتاج إعادة تشغيل',
  );

  String get completedLabel => _pick(
    '已完成',
    'Completed',
    '完了',
    'Completado',
    'مكتمل',
  );

  String get idleShort => _pick(
    '任务',
    'Tasks',
    'タスク',
    'Tareas',
    'المهام',
  );

  String get collapse => _pick(
    '收起',
    'Collapse',
    '閉じる',
    'Contraer',
    'طي',
  );

  String get openExportQueue => _pick(
    '打开导出队列',
    'Open Export Queue',
    '書き出しキューを開く',
    'Abrir cola de exportación',
    'فتح قائمة التصدير',
  );

  String otherBgTasks(int n) => _pick(
    '其他后台任务 ($n)',
    'Other background tasks ($n)',
    'その他のバックグラウンドタスク ($n)',
    'Otras tareas en segundo plano ($n)',
    'مهام خلفية أخرى ($n)',
  );

  String get noPersistenceOnPlatform => _pick(
    '当前平台不保存本地 AI 任务记录',
    'Local AI task records are not saved on this platform',
    'このプラットフォームではローカルAIタスク記録を保存しません',
    'Esta plataforma no guarda registros de tareas de IA local',
    'لا يحفظ هذا النظام سجلات مهام الذكاء الاصطناعي المحلي',
  );

  String get unboundDraftNotice => _pick(
    '打开或保存草稿后可保留任务记录',
    'Open or save a draft to keep task records',
    '下書きを開くか保存するとタスク記録を保持できます',
    'Abre o guarda un borrador para conservar los registros',
    'افتح مسودة أو احفظها للاحتفاظ بسجلات المهام',
  );

  String recoveryBanner(int completed, int interrupted, int stale) => _pick(
    '已恢复上次的后台任务：$completed 项已完成，$interrupted 项上次中断，$stale 项需要重新处理',
    'Restored previous tasks: $completed completed, $interrupted interrupted, $stale need rerun',
    '前回のタスクを復元しました：完了 $completed 件、中断 $interrupted 件、再処理待ち $stale 件',
    'Tareas restauradas: $completed completadas, $interrupted interrumpidas, $stale por repetir',
    'تمت استعادة المهام السابقة: $completed مكتملة، $interrupted متوقفة، $stale تحتاج إعادة تشغيل',
  );

  String get restoredFromBackup => _pick(
    '已从备份恢复任务记录',
    'Task records restored from backup',
    'バックアップからタスク記録を復元しました',
    'Registros restaurados desde copia de seguridad',
    'تمت استعادة سجلات المهام من النسخة الاحتياطية',
  );

  String get restartFromBeginning => _pick(
    '将从该任务起点重新处理',
    'Will restart from the beginning of this task',
    'このタスクの最初から再処理します',
    'Se reiniciará desde el principio de esta tarea',
    'ستتم إعادة المعالجة من بداية هذه المهمة',
  );

  String get resume => _pick('继续', 'Resume', '再開', 'Reanudar', 'استئناف');
  String get resumeAll => _pick(
    '继续全部',
    'Resume All',
    'すべて再開',
    'Reanudar todo',
    'استئناف الكل',
  );
  String get cancelAllInterrupted => _pick(
    '取消全部待恢复',
    'Cancel All Pending',
    '再開待ちをすべてキャンセル',
    'Cancelar pendientes',
    'إلغاء جميع المعلقة',
  );
  String get clearFinished => _pick(
    '清除已结束记录',
    'Clear Finished',
    '終了済み記録を消去',
    'Limpiar finalizadas',
    'مسح السجلات المنتهية',
  );
  String get retrySave => _pick(
    '重试保存',
    'Retry Save',
    '保存を再試行',
    'Reintentar guardado',
    'إعادة محاولة الحفظ',
  );
  String get archiveCorrupt => _pick(
    '保留损坏文件并新建记录',
    'Keep Corrupt File & Start Fresh',
    '破損ファイルを保持して新規作成',
    'Conservar archivo dañado y empezar de nuevo',
    'الاحتفاظ بالملف التالف وبدء سجل جديد',
  );

  String kindLabel(BackgroundTaskKind kind) => switch (kind) {
    BackgroundTaskKind.sourceProbe => _pick(
      '源媒体探测',
      'Source Probe',
      'ソース解析',
      'Análisis de origen',
      'فحص الوسائط',
    ),
    BackgroundTaskKind.smartPreRender => _pick(
      '智能预渲染',
      'Smart Pre-render',
      'スマートプリレンダー',
      'Pre-render inteligente',
      'التصيير المسبق الذكي',
    ),
    BackgroundTaskKind.filmstrip => _pick(
      '缩略图条',
      'Filmstrip',
      'フィルムストリップ',
      'Tira de miniaturas',
      'شريط المصغرات',
    ),
    BackgroundTaskKind.waveform => _pick(
      '音频波形',
      'Audio Waveform',
      '音声波形',
      'Forma de onda',
      'الموجة الصوتية',
    ),
    BackgroundTaskKind.highResProxy => _pick(
      '高分代理转码',
      'High-Res Proxy',
      '高解像度プロキシ',
      'Proxy de alta resolución',
      'وكيل عالي الدقة',
    ),
    BackgroundTaskKind.localAsr => _pick(
      '本地字幕识别',
      'Local Speech Recognition',
      'ローカル文字起こし',
      'Reconocimiento de voz local',
      'التعرف المحلي على الكلام',
    ),
    BackgroundTaskKind.aiStemSplit => _pick(
      'AI 人声分轨',
      'AI Stem Split',
      'AI ステム分離',
      'Separación de pistas IA',
      'فصل المسارات بالذكاء الاصطناعي',
    ),
    BackgroundTaskKind.aiCutout => _pick(
      'AI 智能抠像',
      'AI Smart Cutout',
      'AI スマート切り抜き',
      'Recorte inteligente IA',
      'قص ذكي بالذكاء الاصطناعي',
    ),
    BackgroundTaskKind.aiInpaint => _pick(
      'AI 智能擦除',
      'AI Smart Inpaint',
      'AI スマート消去',
      'Borrado inteligente IA',
      'محو ذكي بالذكاء الاصطناعي',
    ),
    BackgroundTaskKind.aiSuperResolution => _pick(
      'AI 超分辨率',
      'AI Super Resolution',
      'AI 超解像',
      'Superresolución IA',
      'الدقة الفائقة بالذكاء الاصطناعي',
    ),
    BackgroundTaskKind.aiDenoise => _pick(
      'AI 降噪',
      'AI Denoise',
      'AI ノイズ除去',
      'Reducción de ruido IA',
      'تقليل الضوضاء بالذكاء الاصطناعي',
    ),
    BackgroundTaskKind.aiMaskTracking => _pick(
      'AI 遮罩跟踪',
      'AI Mask Tracking',
      'AI マスク追従',
      'Seguimiento de máscara IA',
      'تتبع القناع بالذكاء الاصطناعي',
    ),
    BackgroundTaskKind.aiTts => _pick(
      'AI 语音合成',
      'AI Text-to-Speech',
      'AI 音声合成',
      'Síntesis de voz IA',
      'تحويل النص إلى كلام',
    ),
    BackgroundTaskKind.localMusicGeneration => _pick(
      '本地音乐生成',
      'Local Music Generation',
      'ローカル音楽生成',
      'Generación musical local',
      'توليد الموسيقى المحلي',
    ),
    BackgroundTaskKind.captionDelivery => _pick(
      '字幕交付导出',
      'Caption Export',
      '字幕書き出し',
      'Exportación de subtítulos',
      'تصدير الترجمة',
    ),
    BackgroundTaskKind.exportRender => _pick(
      '导出渲染',
      'Export Render',
      '書き出しレンダリング',
      'Render de exportación',
      'تصيير التصدير',
    ),
    BackgroundTaskKind.projectArchive => _pick(
      '工程归档',
      'Project Archive',
      'プロジェクトアーカイブ',
      'Archivo de proyecto',
      'أرشفة المشروع',
    ),
    BackgroundTaskKind.remotePrerender => _pick(
      '远端预渲染',
      'Remote Pre-render',
      'リモートプリレンダー',
      'Pre-render remoto',
      'التصيير المسبق عن بُعد',
    ),
  };

  String genericBackgroundTask() => _pick(
    '后台任务',
    'Background Task',
    'バックグラウンドタスク',
    'Tarea en segundo plano',
    'مهمة في الخلفية',
  );

  String rowStateLabel(TaskCenterRowState state) => switch (state) {
    TaskCenterRowState.queued => _pick('排队中', 'Queued', '待機中', 'En cola', 'في الانتظار'),
    TaskCenterRowState.running => _pick('进行中', 'Running', '実行中', 'En curso', 'قيد التشغيل'),
    TaskCenterRowState.playbackPaused => _pick('播放暂停', 'Paused for Playback', '再生中一時停止', 'Pausado por reproducción', 'متوقف مؤقتاً للتشغيل'),
    TaskCenterRowState.manuallyPaused ||
    TaskCenterRowState.throttledPaused => _pick('已暂停', 'Paused', '一時停止', 'Pausado', 'متوقف مؤقتاً'),
    TaskCenterRowState.stale => _pick('待重跑', 'Stale', '再実行待ち', 'Pendiente', 'يحتاج إعادة تشغيل'),
    TaskCenterRowState.completed => _pick('已完成', 'Completed', '完了', 'Completado', 'مكتمل'),
    TaskCenterRowState.failed => _pick('失败', 'Failed', '失敗', 'Error', 'فشل'),
    TaskCenterRowState.canceled => _pick('已取消', 'Canceled', 'キャンセル済み', 'Cancelado', 'ملغى'),
    TaskCenterRowState.blockedByDependency => _pick('依赖不可用', 'Dependency Blocked', '依存ブロック', 'Dependencia bloqueada', 'الاعتماد غير متاح'),
  };
}

/// Shared inline recovery & persistence-error banners reused by both the
/// top-bar expandable list and [LocalAiBackgroundTaskPanel].
class LocalAiPersistenceBanners extends StatelessWidget {
  const LocalAiPersistenceBanners({
    super.key,
    required this.session,
    required this.tasks,
  });

  final DesktopWorkbenchSession session;
  final LocalAiBackgroundTaskController tasks;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final b = WorkbenchTaskBadgeStrings.of(context);
    final s = LocalAiBackgroundStrings.of(context);
    final hasStorage = LocalAiTaskStorageRegistry.of(session) != null;
    final summary = tasks.recoverySummary;
    final err = tasks.persistenceErrorCode;

    final children = <Widget>[];

    if (tasks.isRestoring) {
      children.add(
        _banner(
          key: const Key('a4-persist-restoring-banner'),
          text: b.restoring,
          color: Color(palette.statusInfo),
          palette: palette,
        ),
      );
    }

    if (!hasStorage) {
      children.add(
        _banner(
          key: const Key('a4-persist-no-storage-banner'),
          text: b.noPersistenceOnPlatform,
          color: Color(palette.textSecondary),
          palette: palette,
        ),
      );
    } else if (tasks.hasUnboundDraftNotice) {
      children.add(
        _banner(
          key: const Key('a4-persist-unbound-banner'),
          text: b.unboundDraftNotice,
          color: Color(palette.textSecondary),
          palette: palette,
        ),
      );
    }

    if (summary != null && summary.restoredFromBackup) {
      children.add(
        _banner(
          key: const Key('a4-persist-backup-banner'),
          text: b.restoredFromBackup,
          color: Color(palette.statusWarn),
          palette: palette,
        ),
      );
    }

    if (summary != null && summary.hasAny) {
      children.add(
        _banner(
          key: const Key('a4-persist-recovery-banner'),
          text: b.recoveryBanner(
            summary.completedCount,
            summary.interruptedCount,
            summary.staleCount,
          ),
          color: summary.interruptedCount > 0
              ? Color(palette.statusWarn)
              : Color(palette.statusInfo),
          palette: palette,
        ),
      );
    }

    if (err != null) {
      children.add(
        Container(
          key: const Key('a4-persist-error-banner'),
          margin: const EdgeInsetsDirectional.only(bottom: 6),
          padding: const EdgeInsetsDirectional.all(8),
          decoration: BoxDecoration(
            color: Color(palette.surfaceRaised),
            border: Border.all(color: Color(palette.statusError)),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
          ),
          child: Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                s.error(err),
                style: TextStyle(color: Color(palette.statusError)),
              ),
              if (err == 'LOCAL_AI_PERSIST_WRITE_FAILED')
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: OutlinedButton(
                    key: const Key('a4-persist-retry-save'),
                    onPressed: () =>
                        LocalAiTaskPersistenceRegistry.of(session).retrySave(),
                    child: Text(b.retrySave),
                  ),
                ),
              if (tasks.canArchiveCorrupt)
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: EditingBayTokens.minTouch,
                    minHeight: EditingBayTokens.minTouch,
                  ),
                  child: OutlinedButton(
                    key: const Key('a4-persist-archive-corrupt'),
                    onPressed: () => LocalAiTaskPersistenceRegistry.of(
                      session,
                    ).archiveCorruptAndStartFresh(),
                    child: Text(b.archiveCorrupt),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }

  Widget _banner({
    required Key key,
    required String text,
    required Color color,
    required EditingBayPalette palette,
  }) {
    return Container(
      key: key,
      margin: const EdgeInsetsDirectional.only(bottom: 6),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 8,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        border: Border.all(color: Color(palette.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Text(text, style: TextStyle(color: color)),
    );
  }
}

const Set<BackgroundTaskKind> _kLightweightCacheKinds = {
  BackgroundTaskKind.filmstrip,
  BackgroundTaskKind.waveform,
  BackgroundTaskKind.sourceProbe,
};

final class _AggregatedBadgeState {
  const _AggregatedBadgeState({
    required this.activeCount,
    required this.interruptedCount,
    required this.failedCount,
    required this.staleCount,
    required this.completedCount,
    required this.hasIndeterminate,
    required this.overallProgress,
    required this.isRestoring,
    required this.mainSchedulerItems,
    required this.lightweightItems,
    required this.localAiTasks,
    required this.schedulerKindsById,
  });

  final int activeCount;
  final int interruptedCount;
  final int failedCount;
  final int staleCount;
  final int completedCount;
  final bool hasIndeterminate;
  final double overallProgress;
  final bool isRestoring;
  final List<TaskCenterItem> mainSchedulerItems;
  final List<TaskCenterItem> lightweightItems;
  final List<LocalAiTaskRecord> localAiTasks;
  final Map<String, BackgroundTaskKind> schedulerKindsById;

  bool get isEmpty =>
      localAiTasks.isEmpty &&
      mainSchedulerItems.isEmpty &&
      lightweightItems.isEmpty;
}

_AggregatedBadgeState _computeBadgeState(
  DesktopWorkbenchSession session,
  LocalAiBackgroundTaskController aiController,
) {
  final summary = buildTaskCenterSummary(
    session.professional,
    showDemoJobs: false,
  );
  final snap = session.backgroundScheduler.snapshot();
  final kindsById = <String, BackgroundTaskKind>{
    for (final j in snap.jobs)
      if (j.kind != null) j.jobId: j.kind!,
  };

  final localAiTasks = aiController.visibleTasks;
  final aiJobIds = <String>{for (final t in localAiTasks) t.jobId};

  final mainSched = <TaskCenterItem>[];
  final lightSched = <TaskCenterItem>[];
  for (final item in summary.items) {
    if (item.isDemo) continue;
    // Deduplicate: a local AI task already tracked by aiController counts once.
    if (aiJobIds.contains(item.id)) continue;
    final kind = kindsById[item.id];
    if (kind != null && _kLightweightCacheKinds.contains(kind)) {
      lightSched.add(item);
    } else {
      mainSched.add(item);
    }
  }

  var activeCount = 0;
  var interruptedCount = 0;
  var failedCount = 0;
  var staleCount = 0;
  var completedCount = 0;
  var hasIndeterminate = false;
  var progressSum = 0.0;
  var progressCount = 0;

  for (final t in localAiTasks) {
    switch (t.state) {
      case LocalAiTaskState.queued:
      case LocalAiTaskState.running:
        activeCount++;
        if (t.progress <= 0) {
          hasIndeterminate = true;
        } else {
          progressSum += t.progress.clamp(0.0, 1.0);
          progressCount++;
        }
      case LocalAiTaskState.interrupted:
        interruptedCount++;
      case LocalAiTaskState.failed:
      case LocalAiTaskState.upstreamUnavailable:
        failedCount++;
      case LocalAiTaskState.stale:
        staleCount++;
      case LocalAiTaskState.completed:
        completedCount++;
      case LocalAiTaskState.canceled:
      case LocalAiTaskState.discarded:
        break;
    }
  }

  for (final item in mainSched) {
    switch (item.state) {
      case TaskCenterRowState.running:
      case TaskCenterRowState.queued:
      case TaskCenterRowState.playbackPaused:
      case TaskCenterRowState.manuallyPaused:
      case TaskCenterRowState.throttledPaused:
        activeCount++;
        if (item.isProgressIndeterminate) {
          hasIndeterminate = true;
        } else {
          progressSum += item.progress.clamp(0.0, 1.0);
          progressCount++;
        }
      case TaskCenterRowState.failed:
      case TaskCenterRowState.blockedByDependency:
        failedCount++;
      case TaskCenterRowState.stale:
        staleCount++;
      case TaskCenterRowState.completed:
        completedCount++;
      case TaskCenterRowState.canceled:
        break;
    }
  }

  final avgProgress = progressCount > 0 ? progressSum / progressCount : 0.0;
  return _AggregatedBadgeState(
    activeCount: activeCount,
    interruptedCount: interruptedCount,
    failedCount: failedCount,
    staleCount: staleCount,
    completedCount: completedCount,
    hasIndeterminate: hasIndeterminate,
    overallProgress: avgProgress,
    isRestoring: aiController.isRestoring,
    mainSchedulerItems: mainSched,
    lightweightItems: lightSched,
    localAiTasks: localAiTasks,
    schedulerKindsById: kindsById,
  );
}

/// Persistent top-bar task progress badge. Placed OUTSIDE _TopBar's FittedBox
/// so its real rendered hit target is always >= 48x48dp.
class WorkbenchTaskProgressBadge extends StatefulWidget {
  const WorkbenchTaskProgressBadge({
    super.key,
    required this.session,
    required this.isOpen,
    required this.compact,
    required this.focusNode,
    required this.onToggle,
  });

  final DesktopWorkbenchSession session;
  final bool isOpen;
  final bool compact;
  final FocusNode focusNode;
  final VoidCallback onToggle;

  static const Key badgeKey = Key('workbench-topbar-task-badge');

  @override
  State<WorkbenchTaskProgressBadge> createState() =>
      _WorkbenchTaskProgressBadgeState();
}

class _WorkbenchTaskProgressBadgeState
    extends State<WorkbenchTaskProgressBadge> {
  late LocalAiBackgroundTaskController _ai;
  int _prevCompleted = 0;
  int _prevFailed = 0;
  bool _liveAnnounce = false;

  @override
  void initState() {
    super.initState();
    _ai = LocalAiBackgroundTaskRegistry.of(widget.session);
    _attach();
  }

  @override
  void didUpdateWidget(covariant WorkbenchTaskProgressBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      _detach(oldWidget.session);
      _ai = LocalAiBackgroundTaskRegistry.of(widget.session);
      _attach();
    }
  }

  void _attach() {
    widget.session.addListener(_onChanged);
    widget.session.backgroundScheduler.addChangeListener(_onChanged);
    widget.session.professional.queue.addListener(_onQueueChanged);
    _ai.addListener(_onChanged);
  }

  void _detach(DesktopWorkbenchSession s) {
    s.removeListener(_onChanged);
    s.backgroundScheduler.removeChangeListener(_onChanged);
    s.professional.queue.removeListener(_onQueueChanged);
    _ai.removeListener(_onChanged);
  }

  void _onQueueChanged(Object? _) => _onChanged();

  void _onChanged() {
    if (!mounted) return;
    final st = _computeBadgeState(widget.session, _ai);
    final shouldAnnounce =
        st.completedCount > _prevCompleted || st.failedCount > _prevFailed;
    _prevCompleted = st.completedCount;
    _prevFailed = st.failedCount;
    setState(() {
      _liveAnnounce = shouldAnnounce;
    });
  }

  @override
  void dispose() {
    _detach(widget.session);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final strings = WorkbenchTaskBadgeStrings.of(context);
    final st = _computeBadgeState(widget.session, _ai);

    Color statusColor;
    IconData iconData;
    String label;
    String semanticsLabel;

    if (st.isRestoring) {
      statusColor = Color(palette.statusInfo);
      iconData = Icons.sync;
      label = strings.restoring;
      semanticsLabel = '${strings.title}: ${strings.restoring}';
    } else if (st.interruptedCount > 0) {
      statusColor = Color(palette.statusWarn);
      iconData = Icons.restore;
      label = strings.pendingResumeCount(st.interruptedCount);
      semanticsLabel = '${strings.title}: $label';
    } else if (st.activeCount > 0) {
      statusColor = Color(palette.statusInfo);
      iconData = Icons.autorenew;
      final pct = '${(st.overallProgress * 100).round()}%';
      label = st.hasIndeterminate
          ? strings.activeCount(st.activeCount)
          : '${strings.activeCount(st.activeCount)} \u2066$pct\u2069';
      semanticsLabel = '${strings.title}: $label';
    } else if (st.failedCount > 0) {
      statusColor = Color(palette.statusError);
      iconData = Icons.error_outline;
      label = strings.failedCount(st.failedCount);
      semanticsLabel = '${strings.title}: $label';
    } else if (st.staleCount > 0) {
      statusColor = Color(palette.statusWarn);
      iconData = Icons.refresh;
      label = strings.staleCount(st.staleCount);
      semanticsLabel = '${strings.title}: $label';
    } else if (st.completedCount > 0) {
      statusColor = Color(palette.statusOk);
      iconData = Icons.task_alt;
      label = strings.completedLabel;
      semanticsLabel = '${strings.title}: $label';
    } else {
      statusColor = Color(palette.textSecondary);
      iconData = Icons.task_alt_outlined;
      label = strings.idleShort;
      semanticsLabel = strings.emptySemantics;
    }

    final bgColor = widget.isOpen
        ? Color(palette.accent)
        : Color(palette.surfaceRaised);
    final fgColor = widget.isOpen ? Color(palette.onAccent) : statusColor;

    Widget content;
    if (widget.compact) {
      content = SizedBox(
        width: EditingBayTokens.minTouch,
        height: EditingBayTokens.minTouch,
        child: Center(
          child: st.activeCount > 0 && st.hasIndeterminate
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fgColor,
                  ),
                )
              : Icon(iconData, size: EditingBayTokens.iconSize, color: fgColor),
        ),
      );
    } else {
      content = ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: EditingBayTokens.minTouch,
          minHeight: EditingBayTokens.minTouch,
          maxWidth: 168,
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (st.activeCount > 0 && st.hasIndeterminate)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: fgColor,
                  ),
                )
              else
                Icon(iconData, size: 18, color: fgColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fgColor, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return MergeSemantics(
      child: Semantics(
        button: true,
        toggled: widget.isOpen,
        liveRegion: _liveAnnounce,
        label: semanticsLabel,
        child: Tooltip(
          message: semanticsLabel,
          child: Material(
            color: bgColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              side: BorderSide(color: Color(palette.hairline)),
            ),
            child: InkWell(
              key: WorkbenchTaskProgressBadge.badgeKey,
              focusNode: widget.focusNode,
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              onTap: widget.onToggle,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}

/// Inline expandable background task list rendered below [_TopBar] (zero modal
/// dialogs/sheets). Shares [LocalAiBackgroundTaskRegistry.of(session)].
class WorkbenchTaskProgressList extends StatefulWidget {
  const WorkbenchTaskProgressList({
    super.key,
    required this.session,
    required this.maxHeight,
    required this.onClose,
  });

  final DesktopWorkbenchSession session;
  final double maxHeight;
  final VoidCallback onClose;

  static const Key listKey = Key('workbench-topbar-task-list');
  static const Key collapseKey = Key('workbench-topbar-task-collapse');
  static const Key resumeAllKey = Key('workbench-topbar-task-resume-all');
  static const Key cancelAllInterruptedKey = Key(
    'workbench-topbar-task-cancel-all-interrupted',
  );
  static const Key clearFinishedKey = Key(
    'workbench-topbar-task-clear-finished',
  );
  static const Key otherBgToggleKey = Key(
    'workbench-topbar-task-other-bg-toggle',
  );

  @override
  State<WorkbenchTaskProgressList> createState() =>
      _WorkbenchTaskProgressListState();
}

class _WorkbenchTaskProgressListState extends State<WorkbenchTaskProgressList> {
  late LocalAiBackgroundTaskController _ai;
  bool _showOtherBg = false;
  String? _actionMessage;
  bool _actionIsError = false;

  @override
  void initState() {
    super.initState();
    _ai = LocalAiBackgroundTaskRegistry.of(widget.session);
    _attach();
  }

  @override
  void didUpdateWidget(covariant WorkbenchTaskProgressList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      _detach(oldWidget.session);
      _ai = LocalAiBackgroundTaskRegistry.of(widget.session);
      _attach();
    }
  }

  void _attach() {
    widget.session.addListener(_onChanged);
    widget.session.backgroundScheduler.addChangeListener(_onChanged);
    widget.session.professional.queue.addListener(_onQueueChanged);
    _ai.addListener(_onChanged);
  }

  void _detach(DesktopWorkbenchSession s) {
    s.removeListener(_onChanged);
    s.backgroundScheduler.removeChangeListener(_onChanged);
    s.professional.queue.removeListener(_onQueueChanged);
    _ai.removeListener(_onChanged);
  }

  void _onQueueChanged(Object? _) => _onChanged();

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _detach(widget.session);
    super.dispose();
  }

  Future<void> _apply(
    Future<String?> Function() fn,
    LocalAiBackgroundStrings s,
    LocalAiTextKey okKey,
  ) async {
    final code = await fn();
    if (!mounted) return;
    setState(() {
      _actionIsError = code != null;
      _actionMessage = code != null ? s.error(code) : s.text(okKey);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final b = WorkbenchTaskBadgeStrings.of(context);
    final s = LocalAiBackgroundStrings.of(context);
    final st = _computeBadgeState(widget.session, _ai);
    final primary = TextStyle(color: Color(palette.textPrimary));
    final secondary = TextStyle(color: Color(palette.textSecondary), fontSize: 12);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Container(
          key: WorkbenchTaskProgressList.listKey,
          width: double.infinity,
          constraints: BoxConstraints(
            maxHeight: widget.maxHeight > 96 ? widget.maxHeight : 96,
          ),
          decoration: BoxDecoration(
            color: Color(palette.surface),
            border: Border(
              bottom: BorderSide(color: Color(palette.hairline)),
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(b.title, style: primary),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (st.interruptedCount > 0) ...[
                          _actionBtn(
                            key: WorkbenchTaskProgressList.resumeAllKey,
                            label: b.resumeAll,
                            onPressed: _ai.executorAvailable && !_ai.isResuming
                                ? () => _ai.resumeRecovered()
                                : null,
                            palette: palette,
                          ),
                          _actionBtn(
                            key: WorkbenchTaskProgressList
                                .cancelAllInterruptedKey,
                            label: b.cancelAllInterrupted,
                            onPressed: _ai.cancelAllInterrupted,
                            palette: palette,
                          ),
                        ],
                        if (st.localAiTasks.any(
                          (t) =>
                              t.state == LocalAiTaskState.completed ||
                              t.state == LocalAiTaskState.canceled ||
                              t.state == LocalAiTaskState.failed,
                        ))
                          _actionBtn(
                            key: WorkbenchTaskProgressList.clearFinishedKey,
                            label: b.clearFinished,
                            onPressed: _ai.clearFinishedRecords,
                            palette: palette,
                          ),
                        _actionBtn(
                          key: WorkbenchTaskProgressList.collapseKey,
                          label: b.collapse,
                          onPressed: widget.onClose,
                          palette: palette,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LocalAiPersistenceBanners(
                  session: widget.session,
                  tasks: _ai,
                ),
                if (_actionMessage != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: 6),
                    child: Text(
                      _actionMessage!,
                      style: TextStyle(
                        color: Color(
                          _actionIsError ? palette.statusError : palette.statusOk,
                        ),
                      ),
                    ),
                  ),
                if (st.isEmpty)
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(vertical: 8),
                    child: Text(b.emptyList, style: secondary),
                  ),
                for (final t in st.localAiTasks.reversed)
                  _buildAiRow(t, b, s, palette, primary, secondary),
                for (final item in st.mainSchedulerItems)
                  _buildSchedulerRow(
                    item,
                    st.schedulerKindsById[item.id],
                    b,
                    s,
                    palette,
                    primary,
                    secondary,
                  ),
                if (st.lightweightItems.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _actionBtn(
                      key: WorkbenchTaskProgressList.otherBgToggleKey,
                      label: b.otherBgTasks(st.lightweightItems.length),
                      onPressed: () =>
                          setState(() => _showOtherBg = !_showOtherBg),
                      palette: palette,
                    ),
                  ),
                  if (_showOtherBg)
                    for (final item in st.lightweightItems)
                      _buildSchedulerRow(
                        item,
                        st.schedulerKindsById[item.id],
                        b,
                        s,
                        palette,
                        primary,
                        secondary,
                      ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAiRow(
    LocalAiTaskRecord t,
    WorkbenchTaskBadgeStrings b,
    LocalAiBackgroundStrings s,
    EditingBayPalette palette,
    TextStyle primary,
    TextStyle secondary,
  ) {
    final active = !t.isTerminal;
    final defaultTrack =
        t.artifacts.isNotEmpty && t.artifacts.first.mediaType == 'image'
        ? 'V1'
        : 'A1';
    final stateColor = switch (t.state) {
      LocalAiTaskState.running => Color(palette.statusInfo),
      LocalAiTaskState.completed => Color(palette.statusOk),
      LocalAiTaskState.interrupted ||
      LocalAiTaskState.stale ||
      LocalAiTaskState.queued => Color(palette.statusWarn),
      LocalAiTaskState.failed ||
      LocalAiTaskState.upstreamUnavailable => Color(palette.statusError),
      LocalAiTaskState.canceled ||
      LocalAiTaskState.discarded => Color(palette.textSecondary),
    };
    final stateLabel = switch (t.state) {
      LocalAiTaskState.queued => s.text(LocalAiTextKey.stateQueued),
      LocalAiTaskState.running => s.text(LocalAiTextKey.stateRunning),
      LocalAiTaskState.completed => s.text(LocalAiTextKey.stateCompleted),
      LocalAiTaskState.failed => s.text(LocalAiTextKey.stateFailed),
      LocalAiTaskState.canceled => s.text(LocalAiTextKey.stateCanceled),
      LocalAiTaskState.stale => s.text(LocalAiTextKey.stateStale),
      LocalAiTaskState.upstreamUnavailable => s.text(
        LocalAiTextKey.stateUpstreamUnavailable,
      ),
      LocalAiTaskState.discarded => s.text(LocalAiTextKey.stateDiscarded),
      LocalAiTaskState.interrupted => s.text(LocalAiTextKey.stateInterrupted),
    };

    return Container(
      key: Key('topbar-ai-row-${t.jobId}'),
      margin: const EdgeInsetsDirectional.only(top: 6),
      padding: const EdgeInsetsDirectional.all(8),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        border: Border.all(color: Color(palette.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(s.kind(t.kind.name), style: primary),
              Text(stateLabel, style: TextStyle(color: stateColor)),
              if (t.state == LocalAiTaskState.running && t.progress <= 0)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(palette.statusInfo),
                  ),
                )
              else
                LocalAiLtrText(
                  '${(t.progress * 100).round()}%',
                  style: secondary,
                ),
              LocalAiLtrText(t.recordId, style: secondary),
            ],
          ),
          if (t.upstreamLabel != null)
            Text(
              '${s.text(LocalAiTextKey.upstream)}: ${s.upstream(t.upstreamLabel!)}',
              style: secondary,
            ),
          if (t.state == LocalAiTaskState.interrupted)
            Text(b.restartFromBeginning, style: secondary),
          if (t.errorCode != null && t.state != LocalAiTaskState.completed)
            Text(
              s.error(t.errorCode),
              style: TextStyle(color: Color(palette.statusError), fontSize: 12),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (active || t.state == LocalAiTaskState.interrupted)
                _actionBtn(
                  key: Key('topbar-ai-cancel-${t.jobId}'),
                  label: s.text(LocalAiTextKey.cancel),
                  onPressed: () => _ai.cancel(t.jobId),
                  palette: palette,
                ),
              if (t.state == LocalAiTaskState.interrupted)
                _actionBtn(
                  key: Key('topbar-ai-resume-${t.jobId}'),
                  label: b.resume,
                  onPressed: _ai.executorAvailable && !_ai.isResuming
                      ? () => _ai.resumeRecovered(recordId: t.recordId)
                      : null,
                  palette: palette,
                ),
              if (t.state == LocalAiTaskState.failed ||
                  t.state == LocalAiTaskState.canceled)
                _actionBtn(
                  key: Key('topbar-ai-retry-${t.jobId}'),
                  label: s.text(LocalAiTextKey.retry),
                  onPressed: () => _ai.retry(t.jobId),
                  palette: palette,
                ),
              if (t.state == LocalAiTaskState.stale ||
                  t.state == LocalAiTaskState.upstreamUnavailable)
                _actionBtn(
                  key: Key('topbar-ai-rerun-${t.jobId}'),
                  label: s.text(LocalAiTextKey.rerun),
                  onPressed: () => _ai.rerun(t.jobId),
                  palette: palette,
                ),
              if (t.state == LocalAiTaskState.completed) ...[
                _actionBtn(
                  key: Key('topbar-ai-add-bin-${t.jobId}'),
                  label: s.text(LocalAiTextKey.addToMediaBin),
                  onPressed: () => _apply(
                    () => _ai.verifyAndApplyToMediaBin(t.jobId),
                    s,
                    LocalAiTextKey.appliedToMediaBin,
                  ),
                  palette: palette,
                ),
                _actionBtn(
                  key: Key('topbar-ai-add-timeline-${t.jobId}'),
                  label: s.text(LocalAiTextKey.addToTimeline),
                  onPressed: () => _apply(
                    () => _ai.verifyAndApplyToTimeline(
                      t.jobId,
                      trackId: defaultTrack,
                    ),
                    s,
                    LocalAiTextKey.appliedToTimeline,
                  ),
                  palette: palette,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSchedulerRow(
    TaskCenterItem item,
    BackgroundTaskKind? kind,
    WorkbenchTaskBadgeStrings b,
    LocalAiBackgroundStrings s,
    EditingBayPalette palette,
    TextStyle primary,
    TextStyle secondary,
  ) {
    final title = item.isExportJob
        ? '${b.kindLabel(BackgroundTaskKind.exportRender)} · \u2066${item.targetLabel}\u2069'
        : (kind != null ? b.kindLabel(kind) : b.genericBackgroundTask());
    final stateColor = switch (item.state) {
      TaskCenterRowState.running => Color(palette.statusInfo),
      TaskCenterRowState.completed => Color(palette.statusOk),
      TaskCenterRowState.stale ||
      TaskCenterRowState.queued ||
      TaskCenterRowState.playbackPaused ||
      TaskCenterRowState.manuallyPaused ||
      TaskCenterRowState.throttledPaused => Color(palette.statusWarn),
      TaskCenterRowState.failed ||
      TaskCenterRowState.blockedByDependency => Color(palette.statusError),
      TaskCenterRowState.canceled => Color(palette.textSecondary),
    };

    return Container(
      key: Key('topbar-sched-row-${item.id}'),
      margin: const EdgeInsetsDirectional.only(top: 6),
      padding: const EdgeInsetsDirectional.all(8),
      decoration: BoxDecoration(
        color: Color(palette.surfaceRaised),
        border: Border.all(color: Color(palette.hairline)),
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title, style: primary),
          Text(b.rowStateLabel(item.state), style: TextStyle(color: stateColor)),
          if (item.isProgressIndeterminate &&
              item.state == TaskCenterRowState.running)
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(palette.statusInfo),
              ),
            )
          else
            LocalAiLtrText('${item.progressPercent}%', style: secondary),
          if (item.isExportJob)
            _actionBtn(
              key: Key('topbar-open-export-${item.id}'),
              label: b.openExportQueue,
              onPressed: () => widget.session.openExportRail(
                includeDeliveryHost: true,
              ),
              palette: palette,
            )
          else if (item.canCancel)
            _actionBtn(
              key: Key('topbar-sched-cancel-${item.id}'),
              label: s.text(LocalAiTextKey.cancel),
              onPressed: () => widget.session.professional.backgroundCoordinator
                  .cancel(item.id),
              palette: palette,
            ),
        ],
      ),
    );
  }

  Widget _actionBtn({
    required Key key,
    required String label,
    required VoidCallback? onPressed,
    required EditingBayPalette palette,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EditingBayTokens.minTouch,
        minHeight: EditingBayTokens.minTouch,
      ),
      child: OutlinedButton(
        key: key,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Color(palette.textPrimary),
          side: BorderSide(color: Color(palette.hairline)),
        ),
        child: Text(label),
      ),
    );
  }
}
