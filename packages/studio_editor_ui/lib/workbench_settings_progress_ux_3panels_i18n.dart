/// Slice M64: Centralized 5-locale (`zhHans`/`en`/`ja`/`es`/`ar`) & Arabic RTL
/// string catalog for SettingsCapabilityCenter, WorkbenchTaskProgressBadge,
/// and StudioPlatformUxProfile/StudioFeatureEntry.
///
/// Web-safe: `material_ui` only, zero `dart:io`/`dart:ffi`/`dart:isolate`/`dart:html`,
/// Dart Web minify-safe, zero modal dialogs, zero wall-clock or timers.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

import 'workbench_locale.dart';

/// Canonical data-layer zh-CN defaults & matching patterns for
/// `settings_capability_center.dart` (display localization is performed
/// dynamically by `WorkbenchCatalog` / `workbenchTr` per active locale).
abstract final class M64SettingsCapabilityStrings {
  static const String hwEncodeOffSuffix = '（硬件编码未启用）';
  static final RegExp unverifiedDesktopReasonPattern = RegExp(
    r'^与 Linux 共用端口代码，待 (.+) 真机实测（不写成已通过）$',
  );

  static const String statusAvailable = '可用';
  static const String statusDegraded = '降级';
  static const String statusUnavailable = '不可用';
  static const String statusUnverified = '未验证';

  static const String itemFilmstrip = '抽帧';
  static const String itemWaveform = '波形';
  static const String itemProxy = '代理';
  static const String itemPcm = 'PCM 加载';
  static const String itemTranslation = '翻译';
  static const String itemLocalEncode = '本地编码';
  static const String itemInterchange = '文件互通端口';

  static const String platformLinux = '原生桌面·云端 Linux';
  static const String platformMacOs = '原生桌面·macOS';
  static const String platformWindows = '原生桌面·Windows';
  static const String platformMobile = '移动端（iOS / Android）';

  static const String desktopFilmstripConnected = '本机抽帧缓存端口已接入';
  static const String desktopFilmstripFallback = '未注入本地抽帧缓存端口，回退参考帧瓦片（非解码帧）';
  static const String desktopWaveformConnected = '本机波形峰值/PCM 端口已接入';
  static const String desktopWaveformFallback = '未注入本地波形峰值缓存，仅展示注入峰值或空波形';
  static const String desktopProxyReason = '原生桌面支持代理转码计划与代理预览切换';
  static const String desktopPcmConnected = '已接入本地 PCM 解码委托';
  static const String desktopPcmFallback = '未配置本地 PCM 解码委托，峰值缓存不能还原真实 PCM';
  static const String desktopAsrMissing = '缺少 /workspace/models 本地 ASR 模型权重';
  static const String desktopTransMissing = '缺少 /workspace/models 本地翻译模型权重';
  static const String desktopInterchangeConnected = '本机文件保存/打开与文本互通端口可用';
  static const String desktopInterchangeFallback = '文本互通可用；本机文件选择器端口未注入';

  static const String linuxFilmstrip = '云端 Linux 本机 FFmpeg 抽帧缓存可用';
  static const String linuxWaveform = '云端 Linux 本机波形峰值缓存可用';
  static const String linuxProxy = '云端 Linux 本地代理转码与预览切换可用';
  static const String linuxPcm = '云端 Linux 本机 PCM 加载端口可用';
  static const String linuxModelsMissing = '缺少 /workspace/models 时不可用';
  static const String linuxLocalEncode = '本地软件编码可用；硬件编码未启用';
  static const String linuxInterchange = '文本互通与本机文件端口可用';

  static String unverifiedDesktopReason(String osName) =>
      '与 Linux 共用端口代码，待 $osName 真机实测（不写成已通过）';

  static const String webAsrUnavailable = 'Web 浏览器沙箱不支持本地 Whisper/ASR 推理，不可用';
  static const String webTransUnavailable = 'Web 浏览器沙箱不支持本地字幕翻译模型，不可用';
  static const String webEncodeUnavailable = 'Web 端无本地 FFmpeg 进程与本地导出路径，本地编码不可用';
  static const String webFilmstripUnavailable = 'Web 端无本地 FFmpeg 抽帧进程，不可用';
  static const String webWaveformUnavailable = 'Web 端无本地 FFmpeg 波形提取进程，不可用';
  static const String webProxyUnavailable = 'Web 端无本地代理转码进程与磁盘目录，不可用';
  static const String webPcmUnavailable = 'Web 端无本地文件 PCM 解码委托，不可用';
  static const String webInterchangeDegraded = '文本互通与参数编辑可用；本地文件路径直写不可用';

  static const String mobileFilmstripUnavailable = '桌面本地 FFmpeg 抽帧端口在移动端不可用';
  static const String mobileWaveformUnavailable = '桌面本地 FFmpeg 波形端口在移动端不可用';
  static const String mobileProxyUnavailable = '桌面本地代理转码端口在移动端不可用';
  static const String mobilePcmUnavailable = '桌面本地 PCM 解码端口在移动端不可用';
  static const String mobileAsrUnavailable = '桌面本地 Whisper/ASR 端口在移动端不可用';
  static const String mobileTransUnavailable = '桌面本地翻译模型端口在移动端不可用';
  static const String mobileEncodeUnavailable = '桌面本地 FFmpeg 编码端口在移动端不可用';
  static const String mobileInterchangeUnverified = '触屏手势、读屏与真机文件互通均无真机证据，未验证';

  static String _pick5(
    StudioUiLocale locale,
    String zh,
    String en,
    String ja,
    String es,
    String ar,
  ) => switch (locale) {
    StudioUiLocale.zhHans => zh,
    StudioUiLocale.en => en,
    StudioUiLocale.ja => ja,
    StudioUiLocale.es => es,
    StudioUiLocale.ar => ar,
  };

  static final RegExp _webUnqualifiedRe = RegExp(
    r'^当前浏览器 Web 编码路径未资格化（(.+)）$',
  );
  static final RegExp _webStorageRe = RegExp(
    r'^浏览器持久存储未授予或可能被回收：(.+)$',
  );
  static final RegExp _webCodecsReadyRe = RegExp(
    r'^Web 本地编码：WebCodecs \+ (.+) demux / (.+) mux（非 ffmpeg\.wasm；非原生 FFmpeg；60s 正式矩阵未宣称）$',
  );

  /// Translates the 4 injected desktop/Web backend `capabilityNote` strings
  /// (`FfmpegRenderExecutor`, `LocalWhisperAsrTranscriber`,
  /// `LocalProcessCaptionTranslator`, and all `WebRenderExecutor` branches)
  /// across all 5 locales while preserving dynamic library IDs verbatim.
  static String? localizeBackendCapabilityNote(
    StudioUiLocale locale,
    String raw,
  ) {
    if (locale == StudioUiLocale.zhHans) return raw;
    if (raw ==
        '桌面本地 FFmpeg 真实编码（H.264/ProRes/WebM/纯音频）+ TimelineFiltergraphPlan（xfade/变速/LUT/增益淡化）；取消 kill 进程；失败清理半成品并保留 stderr；缓存命中需输出文件真实存在且非空。') {
      return _pick5(
        locale,
        raw,
        'Desktop local FFmpeg encoding (H.264/ProRes/WebM/audio-only) + TimelineFiltergraphPlan (xfade/speed/LUT/gain fade); cancel kills process; failures clean partial files & keep stderr; cache hit requires non-empty output file.',
        'デスクトップローカル FFmpeg エンコード（H.264/ProRes/WebM/音声のみ）+ TimelineFiltergraphPlan；キャンセル時はプロセス終了、失敗時は途中ファイルを削除し stderr を保持。',
        'Codificación local FFmpeg de escritorio (H.264/ProRes/WebM/solo audio) + TimelineFiltergraphPlan; cancelar detiene el proceso y los fallos limpian archivos parciales conservando stderr.',
        'ترميز FFmpeg المحلي لسطح المكتب (H.264/ProRes/WebM/صوت فقط) + TimelineFiltergraphPlan؛ الإلغاء يوقف العملية والأخطاء تنظف الملفات الجزئية مع حفظ stderr.',
      );
    }
    if (raw ==
        '桌面端本地 faster-whisper（tiny.en）词级识别；权重在仓库外 /workspace/models/whisper') {
      return _pick5(
        locale,
        raw,
        'Desktop local faster-whisper (tiny.en) word-level ASR; weights stored outside repo at /workspace/models/whisper.',
        'デスクトップローカル faster-whisper（tiny.en）単語レベル音声認識；重みはリポジトリ外 /workspace/models/whisper に配置。',
        'Reconocimiento local faster-whisper (tiny.en) por palabra en escritorio; pesos fuera del repositorio en /workspace/models/whisper.',
        'التعرف المحلي faster-whisper (tiny.en) على مستوى الكلمة لسطح المكتب؛ الأوزان خارج المستودع في /workspace/models/whisper.',
      );
    }
    if (raw ==
        '桌面端本地 Argos Translate（CTranslate2）；模型在仓库外 /workspace/models/translate') {
      return _pick5(
        locale,
        raw,
        'Desktop local Argos Translate (CTranslate2); models stored outside repo at /workspace/models/translate.',
        'デスクトップローカル Argos Translate（CTranslate2）；モデルはリポジトリ外 /workspace/models/translate に配置。',
        'Argos Translate local (CTranslate2) en escritorio; modelos fuera del repositorio en /workspace/models/translate.',
        'ترجمة Argos Translate المحلية (CTranslate2) لسطح المكتب؛ النماذج خارج المستودع في /workspace/models/translate.',
      );
    }
    if (raw ==
        'WebCodecs API 未检测到；本地编码不可用（非 ffmpeg.wasm / 非原生 FFmpeg）') {
      return _pick5(
        locale,
        raw,
        'WebCodecs API not detected; local encoding unavailable (not ffmpeg.wasm or native FFmpeg).',
        'WebCodecs API 未検出のためローカルエンコード利用不可（ffmpeg.wasm / ネイティブ FFmpeg ではありません）。',
        'API WebCodecs no detectada; codificación local no disponible (no es ffmpeg.wasm ni FFmpeg nativo).',
        'لم يتم اكتشاف واجهة WebCodecs؛ الترميز المحلي غير متاح (ليس ffmpeg.wasm ولا FFmpeg أصلياً).',
      );
    }
    if (raw == 'Web 本地编码能力未就绪') {
      return _pick5(
        locale,
        raw,
        'Web local encoding capability is not ready.',
        'Web ローカルエンコード機能は準備できていません。',
        'La capacidad de codificación local en Web no está lista.',
        'قدرة الترميز المحلي على الويب غير جاهزة.',
      );
    }
    final unq = _webUnqualifiedRe.firstMatch(raw);
    if (unq != null) {
      return _pick5(
        locale,
        raw,
        'Web encoding path is not qualified on this browser (unverified browser feature).',
        '現在のブラウザでは Web エンコード経路が未検証のため利用できません。',
        'La ruta de codificación Web no está calificada en este navegador (función sin verificar).',
        'مسار ترميز الويب غير مؤهل على هذا المتصفح (ميزة غير موثقة).',
      );
    }
    final stor = _webStorageRe.firstMatch(raw);
    if (stor != null) {
      return _pick5(
        locale,
        raw,
        'Browser durable storage is not granted or may be evicted.',
        'ブラウザの永続ストレージが未許可または回収される可能性があります。',
        'El almacenamiento persistente del navegador no está concedido o puede ser eliminado.',
        'لم يتم منح التخزين الدائم للمتصفح أو قد يتم إخلاؤه.',
      );
    }
    final ready = _webCodecsReadyRe.firstMatch(raw);
    if (ready != null) {
      final demux = ready.group(1)!;
      final mux = ready.group(2)!;
      return _pick5(
        locale,
        raw,
        'Web local encoding: WebCodecs + $demux demux / $mux mux (not ffmpeg.wasm; not native FFmpeg; 60s formal matrix not claimed).',
        'Web ローカルエンコード：WebCodecs + $demux demux / $mux mux（ffmpeg.wasm・ネイティブ FFmpeg ではなく、60秒正式マトリクス未保証）。',
        'Codificación local Web: WebCodecs + $demux demux / $mux mux (no es ffmpeg.wasm ni FFmpeg nativo; matriz formal de 60 s no declarada).',
        'ترميز الويب المحلي: WebCodecs + $demux demux / $mux mux (ليس ffmpeg.wasm ولا FFmpeg أصلياً؛ لم تُعتمد مصفوفة 60 ثانية الرسمية).',
      );
    }
    return null;
  }
}

final class WorkbenchTaskBadgeStrings {
  const WorkbenchTaskBadgeStrings(this.locale);

  final StudioUiLocale locale;

  static WorkbenchTaskBadgeStrings of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return WorkbenchTaskBadgeStrings(store?.locale ?? StudioUiLocale.zhHans);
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

/// 5-locale (`zhHans`/`en`/`ja`/`es`/`ar`) catalog for `studio_platform_ux.dart`.
final class M64PlatformUxI18n {
  const M64PlatformUxI18n(this.locale);

  final StudioUiLocale locale;

  static const M64PlatformUxI18n zhHans = M64PlatformUxI18n(StudioUiLocale.zhHans);

  static M64PlatformUxI18n of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return M64PlatformUxI18n(store?.locale ?? StudioUiLocale.zhHans);
  }

  String _pick(String zh, String en, String ja, String es, String ar) =>
      switch (locale) {
        StudioUiLocale.zhHans => zh,
        StudioUiLocale.en => en,
        StudioUiLocale.ja => ja,
        StudioUiLocale.es => es,
        StudioUiLocale.ar => ar,
      };

  String platformLabelByName(String kindName, {required bool isWebHost}) =>
      switch (kindName) {
        'macOSDesktop' => _pick('macOS 桌面', 'macOS Desktop', 'macOS デスクトップ', 'Escritorio macOS', 'سطح مكتب macOS'),
        'windowsDesktop' => _pick('Windows 桌面', 'Windows Desktop', 'Windows デスクトップ', 'Escritorio Windows', 'سطح مكتب Windows'),
        'linuxDesktop' => _pick('Linux 桌面', 'Linux Desktop', 'Linux デスクトップ', 'Escritorio Linux', 'سطح مكتب Linux'),
        'webDesktop' => _pick('Web 桌面', 'Web Desktop', 'Web デスクトップ', 'Web de escritorio', 'ويب لسطح المكتب'),
        _ => isWebHost
            ? _pick('Web 紧凑视口', 'Web Compact Viewport', 'Web コンパクト表示', 'Vista compacta Web', 'عرض ويب مضغوط')
            : _pick('移动端紧凑视口', 'Mobile Compact Viewport', 'モバイルコンパクト表示', 'Vista compacta móvil', 'عرض الجوال المضغوط'),
      };

  String draftStorageLocalDirectory() => _pick(
    '本地草稿目录',
    'Local Drafts Directory',
    'ローカル下書きフォルダ',
    'Directorio local de borradores',
    'مجلد المسودات المحلي',
  );

  String draftStorageBrowserIndexedDb() => _pick(
    '浏览器草稿（IndexedDB）',
    'Browser Drafts (IndexedDB)',
    'ブラウザ下書き (IndexedDB)',
    'Borradores del navegador (IndexedDB)',
    'مسودات المتصفح (IndexedDB)',
  );

  String draftStorageDeviceLocal() => _pick(
    '本机草稿',
    'Device Drafts',
    '端末内下書き',
    'Borradores del dispositivo',
    'مسودات الجهاز',
  );

  String featureEntryTitleByName(String entryName) => switch (entryName) {
    'newVideoProject' => _pick('开始创作（视频剪辑）', 'Start Creating (Video Editor)', '動画編集を開始', 'Empezar a crear (Edición de vídeo)', 'بدء الإنشاء (تحرير الفيديو)'),
    'imageEditErase' => _pick('图像编辑与擦除', 'Image Edit & Erase', '画像編集と消去', 'Edición y borrado de imagen', 'تحرير الصور والمسح'),
    'aiScriptToFilm' => _pick('AI 脚本成片', 'AI Script to Film', 'AI スクリプト動画生成', 'Guion a vídeo con IA', 'تحويل النص إلى فيلم بالذكاء الاصطناعي'),
    'sceneMarketing' => _pick('营销推广', 'Marketing', 'マーケティング', 'Marketing', 'التسويق'),
    'sceneDisplay' => _pick('产品展示', 'Product Showcase', '製品紹介', 'Muestra de producto', 'عرض المنتجات'),
    'sceneStory' => _pick('故事短片', 'Story Short', 'ストーリー短編', 'Corto narrativo', 'قصة قصيرة'),
    'sceneScript' => _pick('脚本创作', 'Scriptwriting', 'スクリプト作成', 'Redacción de guion', 'كتابة السيناريو'),
    'toolCaptions' => _pick('智能字幕', 'Smart Captions', 'スマート字幕', 'Subtítulos inteligentes', 'ترجمة ذكية'),
    'toolAudio' => _pick('音频分离与响度', 'Audio Stem & Loudness', '音声分離とラウドネス', 'Separación y sonoridad de audio', 'فصل الصوت والجهارة'),
    'toolErase' => _pick('抠图与局部擦除', 'Matting & Local Erase', '切り抜き・部分消去', 'Recorte y borrado local', 'العزل والمسح الموضعي'),
    'toolHdr' => _pick('画质 / HDR 色彩', 'Quality / HDR Color', '画質・HDR カラー', 'Calidad / Color HDR', 'الجودة / ألوان HDR'),
    'toolTemplates' => _pick('模板玩法', 'Template Play', 'テンプレートプレイ', 'Plantillas interactivas', 'قوالب تفاعلية'),
    'toolPreview3d' => _pick('3D 预览', '3D Preview', '3D プレビュー', 'Vista previa 3D', 'معاينة ثلاثية الأبعاد'),
    'toolCharacters' => _pick('人物', 'Characters', 'キャラクター', 'Personajes', 'الشخصيات'),
    'drafts' => _pick('我的草稿箱', 'My Drafts', '下書き一覧', 'Mis borradores', 'مسوداتي'),
    'agentConversation' => _pick('Agent 对话', 'Agent Chat', 'Agent チャット', 'Chat con Agent', 'محادثة الوكيل'),
    'castCrew' => _pick('剧组', 'Crew', 'クルー', 'Equipo', 'طاقم العمل'),
    'murderMystery' => _pick('剧本杀', 'Mystery Script', 'マーダーミステリー', 'Misterio interactivo', 'لغز تفاعلي'),
    'aiExecution' => _pick('AI 执行工作台', 'AI Execution Workbench', 'AI 実行ワークベンチ', 'Mesa de ejecución IA', 'مساحة تنفيذ الذكاء الاصطناعي'),
    'audioLoudness' => _pick('音频响度与限幅', 'Audio Loudness & Limiter', '音声ラウドネスとリミッター', 'Sonoridad y limitador de audio', 'جهارة الصوت والمحدد'),
    'hdrColor' => _pick('HDR 色彩', 'HDR Color', 'HDR カラー', 'Color HDR', 'ألوان HDR'),
    'preview3d' => _pick('3D 预览', '3D Preview', '3D プレビュー', 'Vista previa 3D', 'معاينة ثلاثية الأبعاد'),
    'qaErase' => _pick('QA 与局部擦除', 'QA & Local Erase', 'QA・部分消去', 'QA y borrado local', 'فحص الجودة والمسح الموضعي'),
    'collabConflict' => _pick('跨端协作冲突', 'Cross-Device Collab Conflicts', 'クロスデバイス競合解決', 'Conflictos de colaboración', 'تعارضات التعاون متعدد الأجهزة'),
    'modelPacks' => _pick('模型包管理', 'Model Packs', 'モデルパック管理', 'Paquetes de modelos', 'حزم النماذج'),
    'hwCodec' => _pick('硬件编解码诊断', 'Hardware Codec Diagnostics', 'ハードウェアコーデック診断', 'Diagnóstico de códec de hardware', 'تشخيص ترميز العتاد'),
    'subscription' => _pick('订阅与付费墙', 'Subscription & Plans', 'サブスクリプション', 'Suscripción y planes', 'الاشتراك والخطط'),
    'cloudQuota' => _pick('云端额度与任务队列', 'Cloud Quota & Task Queue', 'クラウド枠とタスクキュー', 'Cuota en la nube y cola de tareas', 'حصة السحابة وصف المهام'),
    'localeA11y' => _pick('多语言 / RTL / 无障碍', 'Language / RTL / Accessibility', '多言語・RTL・アクセシビリティ', 'Idioma / RTL / Accesibilidad', 'اللغة / RTL / إمكانية الوصول'),
    'releaseCompliance' => _pick('发布合规预检', 'Release Compliance Check', 'リリース準拠チェック', 'Revisión de cumplimiento', 'فحص امتثال الإصدار'),
    'devicePairing' => _pick('设备配对', 'Device Pairing', 'デバイスペアリング', 'Emparejamiento de dispositivos', 'إقران الأجهزة'),
    'crewPlay' => _pick('剧组', 'Crew', 'クルー', 'Equipo', 'طاقم العمل'),
    'mysteryPlay' => _pick('剧本杀', 'Mystery Script', 'マーダーミステリー', 'Misterio interactivo', 'لغز تفاعلي'),
    _ => entryName,
  };
}
