import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

typedef X56LocalizedText = String Function(StudioUiLocale locale);

abstract final class WorkbenchSessionI18n {
  static const String defaultStorageQuotaMessageZh =
      '浏览器存储配额不足，请清理空间后重新选择文件';
  static const String offlineScanWithCaptionsTitleZh = '检测离线素材与字幕';
  static const String offlineScanTitleZh = '检测离线素材';
  static const String webMediaRestoreTitleZh = '恢复 Web 工程素材';

  static String _pick(
    StudioUiLocale locale, {
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) {
    switch (locale) {
      case StudioUiLocale.zhHans:
        return zh;
      case StudioUiLocale.en:
        return en;
      case StudioUiLocale.ja:
        return ja;
      case StudioUiLocale.es:
        return es;
      case StudioUiLocale.ar:
        return ar;
    }
  }

  static String autosaveDefaultLabel(StudioUiLocale locale) => _pick(
    locale,
    zh: '自动保存',
    en: 'Autosave',
    ja: '自動保存',
    es: 'Autoguardado',
    ar: 'حفظ تلقائي',
  );

  static String autosaveIndexedLabel(StudioUiLocale locale, int seq) => _pick(
    locale,
    zh: '自动保存 #$seq',
    en: 'Autosave #$seq',
    ja: '自動保存 #$seq',
    es: 'Autoguardado #$seq',
    ar: 'حفظ تلقائي #$seq',
  );

  static String webMediaRestoreNotice(
    StudioUiLocale locale, {
    required bool quotaExceeded,
  }) => quotaExceeded
      ? _pick(
          locale,
          zh: '浏览器存储配额不足，部分素材已标为离线，请重新选择文件。',
          en: 'Browser storage quota exceeded; some media was marked offline. Please reselect files.',
          ja: 'ブラウザの保存容量が不足しているため一部素材をオフラインにしました。ファイルを再選択してください。',
          es: 'Cuota de almacenamiento del navegador excedida; parte del material se marcó sin conexión. Vuelve a seleccionar los archivos.',
          ar: 'تم تجاوز حصة تخزين المتصفح؛ تم وضع بعض الوسائط في وضع غير متصل. يرجى إعادة تحديد الملفات.',
        )
      : _pick(
          locale,
          zh: '浏览器站点数据中未找到部分素材，已标为离线，请重新选择文件。',
          en: 'Some media was not found in browser site data and was marked offline. Please reselect files.',
          ja: 'ブラウザのサイトデータに一部素材が見つからずオフラインにしました。ファイルを再選択してください。',
          es: 'No se encontró parte del material en los datos del sitio del navegador y se marcó sin conexión. Vuelve a seleccionar los archivos.',
          ar: 'لم يتم العثور على بعض الوسائط في بيانات موقع المتصفح وتم وضعها في وضع غير متصل. يرجى إعادة تحديد الملفات.',
        );

  static String backgroundSchedulerSummary(
    StudioUiLocale locale, {
    required bool effectivePlaying,
    required bool isPaused,
    required String primaryReasonWireName,
    required int pendingCount,
    required int runningCount,
    required String decisionMessage,
  }) {
    final mode = effectivePlaying
        ? _pick(
            locale,
            zh: '播放中',
            en: 'Playing',
            ja: '再生中',
            es: 'Reproduciendo',
            ar: 'قيد التشغيل',
          )
        : _pick(
            locale,
            zh: '空闲',
            en: 'Idle',
            ja: '待機',
            es: 'Inactivo',
            ar: 'خامل',
          );
    return _pick(
      locale,
      zh: '后台空闲调度：$mode · paused=$isPaused · reason=$primaryReasonWireName · 待跑=$pendingCount · 在跑=$runningCount · $decisionMessage',
      en: 'Background idle scheduler: $mode · paused=$isPaused · reason=$primaryReasonWireName · pending=$pendingCount · running=$runningCount · $decisionMessage',
      ja: 'バックグラウンド待機スケジューラ：$mode · paused=$isPaused · reason=$primaryReasonWireName · 待機=$pendingCount · 実行中=$runningCount · $decisionMessage',
      es: 'Planificador inactivo en segundo plano: $mode · paused=$isPaused · reason=$primaryReasonWireName · pendientes=$pendingCount · en curso=$runningCount · $decisionMessage',
      ar: 'مجدول الخلفية الخامل: $mode · paused=$isPaused · reason=$primaryReasonWireName · قيد الانتظار=$pendingCount · قيد التشغيل=$runningCount · $decisionMessage',
    );
  }

  static String prerenderEmpty(StudioUiLocale locale) => _pick(
    locale,
    zh: '智能预渲染：当前时间线无预渲染区段（空态）',
    en: 'Smart pre-render: no pre-render segments on timeline (empty)',
    ja: 'スマートプリレンダー：現在のタイムラインにプリレンダー区間がありません（空）',
    es: 'Pre-renderizado inteligente: sin segmentos en la línea de tiempo (vacío)',
    ar: 'التصيير المسبق الذكي: لا توجد مقاطع للتصيير المسبق على الخط الزمني (فارغ)',
  );

  static String prerenderTimelineCounts(
    StudioUiLocale locale, {
    required int validCount,
    required int staleCount,
  }) => _pick(
    locale,
    zh: '智能预渲染：绿 $validCount 已缓存 · 红 $staleCount 脏区（时间线）',
    en: 'Smart pre-render: green $validCount cached · red $staleCount stale (timeline)',
    ja: 'スマートプリレンダー：緑 $validCount キャッシュ済 · 赤 $staleCount 要更新（タイムライン）',
    es: 'Pre-renderizado inteligente: verde $validCount en caché · rojo $staleCount pendientes (línea de tiempo)',
    ar: 'التصيير المسبق الذكي: أخضر $validCount مخزن مؤقتًا · أحمر $staleCount غير محدّث (الخط الزمني)',
  );

  static String proxySkippedShortEdge720(StudioUiLocale locale) => _pick(
    locale,
    zh: '源短边不大于 720，不生成代理 720P',
    en: 'Source short edge <= 720; skipping 720P proxy generation',
    ja: 'ソース短辺が 720 以下のため 720P プロキシは生成しません',
    es: 'Lado corto de origen <= 720; no se genera proxy 720P',
    ar: 'الضلع القصير للمصدر <= 720؛ تخطي إنشاء وكيل 720P',
  );

  static String proxyPlanBlocked(
    StudioUiLocale locale, {
    required String tierName,
    required int width,
    required int height,
    required bool transcoderUnavailable,
  }) {
    final reason = transcoderUnavailable
        ? _pick(
            locale,
            zh: '当前平台不可用真实转码',
            en: 'Real transcoding unavailable on this platform',
            ja: 'このプラットフォームでは実トランスコードを利用できません',
            es: 'Transcodificación real no disponible en esta plataforma',
            ar: 'التحويل الحقيقي غير متاح على هذه المنصة',
          )
        : _pick(
            locale,
            zh: '未配置源片',
            en: 'Source media not configured',
            ja: 'ソースメディア未設定',
            es: 'Medio de origen no configurado',
            ar: 'لم يتم تكوين وسائط المصدر',
          );
    return _pick(
      locale,
      zh: '高分代理计划 $tierName ${width}x$height；$reason',
      en: 'High-res proxy plan $tierName ${width}x$height; $reason',
      ja: '高解像度プロキシ計画 $tierName ${width}x$height；$reason',
      es: 'Plan de proxy de alta resolución $tierName ${width}x$height; $reason',
      ar: 'خطة الوكيل عالي الدقة $tierName ${width}x$height؛ $reason',
    );
  }

  static String proxyMissingSourcePath(StudioUiLocale locale) => _pick(
    locale,
    zh: '未配置高分代理源片路径',
    en: 'High-res proxy source media path is not configured',
    ja: '高解像度プロキシのソースパスが未設定です',
    es: 'No se configuró la ruta del medio fuente para proxy',
    ar: 'لم يتم تكوين مسار وسائط المصدر للوكيل عالي الدقة',
  );

  static String proxyGenerating(
    StudioUiLocale locale, {
    required int width,
    required int height,
  }) => _pick(
    locale,
    zh: '正在生成高分代理 ${width}x$height…',
    en: 'Generating high-res proxy ${width}x$height...',
    ja: '高解像度プロキシ ${width}x$height を生成中…',
    es: 'Generando proxy de alta resolución ${width}x$height...',
    ar: 'جارٍ إنشاء وكيل عالي الدقة ${width}x$height...',
  );

  static String proxyCanceled(StudioUiLocale locale) => _pick(
    locale,
    zh: '高分代理已取消',
    en: 'High-res proxy canceled',
    ja: '高解像度プロキシをキャンセルしました',
    es: 'Proxy de alta resolución cancelado',
    ar: 'تم إلغاء الوكيل عالي الدقة',
  );

  static String proxyReady(
    StudioUiLocale locale, {
    required int width,
    required int height,
    required bool cacheHit,
  }) {
    final hit = cacheHit
        ? _pick(
            locale,
            zh: '（缓存命中）',
            en: ' (cache hit)',
            ja: '（キャッシュヒット）',
            es: ' (acierto de caché)',
            ar: ' (إصابة ذاكرة مؤقتة)',
          )
        : '';
    return _pick(
      locale,
      zh: '高分代理就绪 ${width}x$height$hit · 导出仍用母版',
      en: 'High-res proxy ready ${width}x$height$hit · export still uses master',
      ja: '高解像度プロキシ準備完了 ${width}x$height$hit · 書き出しはマスターを使用',
      es: 'Proxy de alta resolución listo ${width}x$height$hit · la exportación sigue usando el máster',
      ar: 'الوكيل عالي الدقة جاهز ${width}x$height$hit · التصدير لا يزال يستخدم النسخة الأصلية',
    );
  }

  static String proxyFailed(StudioUiLocale locale, String error) => _pick(
    locale,
    zh: '高分代理失败：$error',
    en: 'High-res proxy failed: $error',
    ja: '高解像度プロキシ失敗：$error',
    es: 'Error en el proxy de alta resolución: $error',
    ar: 'فشل الوكيل عالي الدقة: $error',
  );

  static String prerenderAllReusable(StudioUiLocale locale) => _pick(
    locale,
    zh: '智能预渲染：无脏区，全部可复用',
    en: 'Smart pre-render: no stale segments, all reusable',
    ja: 'スマートプリレンダー：要更新区間なし、すべて再利用可能',
    es: 'Pre-renderizado inteligente: sin segmentos pendientes, todo reutilizable',
    ar: 'التصيير المسبق الذكي: لا توجد مقاطع غير محدّثة، الكل قابل لإعادة الاستخدام',
  );

  static String prerenderUnavailableReason(
    StudioUiLocale locale, {
    required bool executorUnavailable,
    required bool missingSourcePath,
  }) => executorUnavailable
      ? _pick(
          locale,
          zh: '当前平台不可用真实预渲染执行器',
          en: 'Real pre-render executor unavailable on this platform',
          ja: 'このプラットフォームでは実プリレンダー実行器を利用できません',
          es: 'Ejecutor real de pre-renderizado no disponible en esta plataforma',
          ar: 'منفّذ التصيير المسبق الحقيقي غير متاح على هذه المنصة',
        )
      : missingSourcePath
      ? _pick(
          locale,
          zh: '缺少预渲染源片路径',
          en: 'Missing pre-render source media path',
          ja: 'プリレンダーのソースパスが不足しています',
          es: 'Falta la ruta del medio fuente para pre-renderizado',
          ar: 'مسار وسائط مصدر التصيير المسبق مفقود',
        )
      : _pick(
          locale,
          zh: '未配置预渲染输出目录',
          en: 'Pre-render output directory not configured',
          ja: 'プリレンダー出力ディレクトリが未設定です',
          es: 'Directorio de salida de pre-renderizado no configurado',
          ar: 'لم يتم تكوين مجلد إخراج التصيير المسبق',
        );

  static String prerenderNotRun(
    StudioUiLocale locale, {
    required bool executorUnavailable,
    required bool missingSourcePath,
  }) {
    final reason = executorUnavailable
        ? _pick(
            locale,
            zh: '当前平台不可用真实预渲染执行器',
            en: 'Real pre-render executor unavailable on this platform',
            ja: 'このプラットフォームでは実プリレンダー実行器を利用できません',
            es: 'Ejecutor real de pre-renderizado no disponible en esta plataforma',
            ar: 'منفّذ التصيير المسبق الحقيقي غير متاح على هذه المنصة',
          )
        : missingSourcePath
        ? _pick(
            locale,
            zh: '缺少预渲染源片路径',
            en: 'Missing pre-render source media path',
            ja: 'プリレンダーのソースパスが不足しています',
            es: 'Falta la ruta del medio fuente para pre-renderizado',
            ar: 'مسار وسائط مصدر التصيير المسبق مفقود',
          )
        : _pick(
            locale,
            zh: '未配置预渲染输出目录',
            en: 'Pre-render output directory not configured',
            ja: 'プリレンダー出力ディレクトリが未設定です',
            es: 'Directorio de salida de pre-renderizado no configurado',
            ar: 'لم يتم تكوين مجلد إخراج التصيير المسبق',
          );
    return _pick(
      locale,
      zh: '智能预渲染未执行：$reason（脏区保持 stale）',
      en: 'Smart pre-render not run: $reason (segments stay stale)',
      ja: 'スマートプリレンダー未実行：$reason（区間は stale のまま）',
      es: 'Pre-renderizado inteligente no ejecutado: $reason (segmentos en estado stale)',
      ar: 'لم يتم تشغيل التصيير المسبق الذكي: $reason (تبقى المقاطع stale)',
    );
  }

  static String prerenderRunning(StudioUiLocale locale, int count) => _pick(
    locale,
    zh: '预渲染脏区 $count 段…',
    en: 'Pre-rendering $count stale segment(s)...',
    ja: '要更新区間 $count セグメントをプリレンダー中…',
    es: 'Pre-renderizando $count segmento(s) pendiente(s)...',
    ar: 'جارٍ التصيير المسبق لـ $count مقطع(مقاطع) غير محدّث...',
  );

  static String prerenderDone(
    StudioUiLocale locale, {
    required int validCount,
    required int staleCount,
  }) => _pick(
    locale,
    zh: '智能预渲染完成：绿 $validCount · 红 $staleCount',
    en: 'Smart pre-render complete: green $validCount · red $staleCount',
    ja: 'スマートプリレンダー完了：緑 $validCount · 赤 $staleCount',
    es: 'Pre-renderizado inteligente completado: verde $validCount · rojo $staleCount',
    ar: 'اكتمل التصيير المسبق الذكي: أخضر $validCount · أحمر $staleCount',
  );

  static String prerenderCanceled(StudioUiLocale locale) => _pick(
    locale,
    zh: '智能预渲染已取消',
    en: 'Smart pre-render canceled',
    ja: 'スマートプリレンダーをキャンセルしました',
    es: 'Pre-renderizado inteligente cancelado',
    ar: 'تم إلغاء التصيير المسبق الذكي',
  );

  static String prerenderFailed(StudioUiLocale locale, String error) => _pick(
    locale,
    zh: '预渲染失败：$error',
    en: 'Pre-render failed: $error',
    ja: 'プリレンダー失敗：$error',
    es: 'Error de pre-renderizado: $error',
    ar: 'فشل التصيير المسبق: $error',
  );

  static String noSelectedClipsToCopy(StudioUiLocale locale) => _pick(
    locale,
    zh: '未选中可复制的片段',
    en: 'No selected clips to copy',
    ja: 'コピーできる選択クリップがありません',
    es: 'No hay clips seleccionados para copiar',
    ar: 'لا توجد مقاطع محددة للنسخ',
  );

  static String copyFailedSourceNotInSession(StudioUiLocale locale) => _pick(
    locale,
    zh: '复制失败：源片段不在当前会话中',
    en: 'Copy failed: source clip is not in the current session',
    ja: 'コピー失敗：ソースクリップが現在のセッションにありません',
    es: 'Error al copiar: el clip de origen no está en la sesión actual',
    ar: 'فشل النسخ: المقطع المصدر غير موجود في الجلسة الحالية',
  );

  static String copiedToSessionClipboard(StudioUiLocale locale, int count) =>
      _pick(
        locale,
        zh: '已复制 $count 个片段到会话剪贴板',
        en: 'Copied $count clip(s) to session clipboard',
        ja: '$count 件のクリップをセッションクリップボードにコピーしました',
        es: 'Se copiaron $count clip(s) al portapapeles de sesión',
        ar: 'تم نسخ $count مقطع(مقاطع) إلى حافظة الجلسة',
      );

  static String copyRejected(StudioUiLocale locale, String code) => _pick(
    locale,
    zh: '复制被拒绝：$code',
    en: 'Copy rejected: $code',
    ja: 'コピーが拒否されました：$code',
    es: 'Copia rechazada: $code',
    ar: 'تم رفض النسخ: $code',
  );

  static String copyFailed(StudioUiLocale locale, String error) => _pick(
    locale,
    zh: '复制失败：$error',
    en: 'Copy failed: $error',
    ja: 'コピー失敗：$error',
    es: 'Error al copiar: $error',
    ar: 'فشل النسخ: $error',
  );

  static String sessionClipboardEmpty(StudioUiLocale locale) => _pick(
    locale,
    zh: '会话剪贴板为空或不属于当前工程',
    en: 'Session clipboard is empty or belongs to another project',
    ja: 'セッションクリップボードが空か、別のプロジェクトのものです',
    es: 'El portapapeles de sesión está vacío o pertenece a otro proyecto',
    ar: 'حافظة الجلسة فارغة أو تنتمي إلى مشروع آخر',
  );

  static String pastedClipboardClips(StudioUiLocale locale) => _pick(
    locale,
    zh: '已粘贴剪贴板片段',
    en: 'Pasted clipboard clips',
    ja: 'クリップボードのクリップを貼り付けました',
    es: 'Clips del portapapeles pegados',
    ar: 'تم لصق مقاطع الحافظة',
  );

  static String osClipboardError(
    StudioUiLocale locale, {
    required String? code,
    String? fallback,
  }) {
    switch (code) {
      case 'GESTURE_IN_PROGRESS':
        return _pick(
          locale,
          zh: '时间线手势进行中，无法读写系统剪贴板（GESTURE_IN_PROGRESS）',
          en: 'Timeline gesture in progress; cannot access system clipboard (GESTURE_IN_PROGRESS)',
          ja: 'タイムライン操作中のためシステムクリップボードにアクセスできません（GESTURE_IN_PROGRESS）',
          es: 'Gesto de línea de tiempo en curso; no se puede acceder al portapapeles del sistema (GESTURE_IN_PROGRESS)',
          ar: 'إيماءة الخط الزمني قيد التنفيذ؛ يتعذر الوصول إلى حافظة النظام (GESTURE_IN_PROGRESS)',
        );
      case 'OS_CLIPBOARD_BUSY':
        return _pick(
          locale,
          zh: '系统剪贴板操作进行中，请稍后重试（OS_CLIPBOARD_BUSY）',
          en: 'System clipboard is busy; please try again shortly (OS_CLIPBOARD_BUSY)',
          ja: 'システムクリップボードが使用中です。しばらくして再試行してください（OS_CLIPBOARD_BUSY）',
          es: 'Portapapeles del sistema ocupado; inténtalo de nuevo en breve (OS_CLIPBOARD_BUSY)',
          ar: 'حافظة النظام مشغولة؛ يرجى المحاولة مرة أخرى قريبًا (OS_CLIPBOARD_BUSY)',
        );
      case 'OS_CLIPBOARD_PERMISSION_DENIED':
        return _pick(
          locale,
          zh: '系统剪贴板读取被拒绝（OS_CLIPBOARD_PERMISSION_DENIED）',
          en: 'System clipboard read permission denied (OS_CLIPBOARD_PERMISSION_DENIED)',
          ja: 'システムクリップボードの読み取り権限が拒否されました（OS_CLIPBOARD_PERMISSION_DENIED）',
          es: 'Permiso denegado para leer el portapapeles del sistema (OS_CLIPBOARD_PERMISSION_DENIED)',
          ar: 'تم رفض إذن قراءة حافظة النظام (OS_CLIPBOARD_PERMISSION_DENIED)',
        );
      case 'OS_CLIPBOARD_PAYLOAD_INVALID':
        return _pick(
          locale,
          zh: '系统剪贴板内容无效或与当前会话不匹配（OS_CLIPBOARD_PAYLOAD_INVALID）',
          en: 'System clipboard payload is invalid or does not match this session (OS_CLIPBOARD_PAYLOAD_INVALID)',
          ja: 'システムクリップボードの内容が無効または現在のセッションと一致しません（OS_CLIPBOARD_PAYLOAD_INVALID）',
          es: 'El contenido del portapapeles del sistema no es válido o no coincide con esta sesión (OS_CLIPBOARD_PAYLOAD_INVALID)',
          ar: 'محتوى حافظة النظام غير صالح أو لا يطابق هذه الجلسة (OS_CLIPBOARD_PAYLOAD_INVALID)',
        );
      case 'CROSS_PROJECT_CLIPBOARD_UNSUPPORTED':
        return _pick(
          locale,
          zh: '不支持跨工程粘贴系统剪贴板片段（CROSS_PROJECT_CLIPBOARD_UNSUPPORTED）',
          en: 'Cross-project paste from system clipboard is unsupported (CROSS_PROJECT_CLIPBOARD_UNSUPPORTED)',
          ja: 'プロジェクトをまたぐシステムクリップボード貼り付けは未対応です（CROSS_PROJECT_CLIPBOARD_UNSUPPORTED）',
          es: 'No se admite pegar entre proyectos desde el portapapeles del sistema (CROSS_PROJECT_CLIPBOARD_UNSUPPORTED)',
          ar: 'اللصق عبر المشاريع من حافظة النظام غير مدعوم (CROSS_PROJECT_CLIPBOARD_UNSUPPORTED)',
        );
      case 'CLIP_NOT_FOUND':
        return _pick(
          locale,
          zh: '系统剪贴板引用的源片段已不存在（CLIP_NOT_FOUND）',
          en: 'Source clip referenced by system clipboard no longer exists (CLIP_NOT_FOUND)',
          ja: 'システムクリップボードが参照するソースクリップは存在しません（CLIP_NOT_FOUND）',
          es: 'El clip de origen referenciado por el portapapeles del sistema ya no existe (CLIP_NOT_FOUND)',
          ar: 'المقطع المصدر المشار إليه في حافظة النظام لم يعد موجودًا (CLIP_NOT_FOUND)',
        );
      default:
        return fallback ??
            _pick(
              locale,
              zh: '系统剪贴板操作失败（${code ?? 'UNKNOWN'}）',
              en: 'System clipboard operation failed (${code ?? 'UNKNOWN'})',
              ja: 'システムクリップボード操作に失敗しました（${code ?? 'UNKNOWN'}）',
              es: 'Error en la operación del portapapeles del sistema (${code ?? 'UNKNOWN'})',
              ar: 'فشلت عملية حافظة النظام (${code ?? 'UNKNOWN'})',
            );
    }
  }

  static String osClipboardWriteBlockedGesture(StudioUiLocale locale) => _pick(
    locale,
    zh: '时间线手势进行中，无法写入系统剪贴板（GESTURE_IN_PROGRESS）',
    en: 'Timeline gesture in progress; cannot write to system clipboard (GESTURE_IN_PROGRESS)',
    ja: 'タイムライン操作中のためシステムクリップボードに書き込めません（GESTURE_IN_PROGRESS）',
    es: 'Gesto de línea de tiempo en curso; no se puede escribir en el portapapeles del sistema (GESTURE_IN_PROGRESS)',
    ar: 'إيماءة الخط الزمني قيد التنفيذ؛ يتعذر الكتابة إلى حافظة النظام (GESTURE_IN_PROGRESS)',
  );

  static String copiedToSessionAndOsClipboard(
    StudioUiLocale locale,
    int count,
  ) => _pick(
    locale,
    zh: '已复制 $count 个片段到会话与系统剪贴板',
    en: 'Copied $count clip(s) to session and system clipboard',
    ja: '$count 件のクリップをセッションとシステムクリップボードにコピーしました',
    es: 'Se copiaron $count clip(s) al portapapeles de sesión y del sistema',
    ar: 'تم نسخ $count مقطع(مقاطع) إلى حافظة الجلسة وحافظة النظام',
  );

  static String copiedSessionOsWriteDenied(
    StudioUiLocale locale,
    String? errorCode,
  ) => _pick(
    locale,
    zh: '已复制到会话剪贴板，但系统剪贴板写入被拒绝（$errorCode）',
    en: 'Copied to session clipboard, but system clipboard write was denied ($errorCode)',
    ja: 'セッションクリップボードにコピーしましたが、システムクリップボード書き込みが拒否されました（$errorCode）',
    es: 'Copiado al portapapeles de sesión, pero se denegó la escritura en el portapapeles del sistema ($errorCode)',
    ar: 'تم النسخ إلى حافظة الجلسة، لكن تم رفض الكتابة في حافظة النظام ($errorCode)',
  );

  static String playbackBudgetNoSamples(
    StudioUiLocale locale,
    int lookaheadCount,
  ) => _pick(
    locale,
    zh: '暂无真实合成样本 · 前瞻=$lookaheadCount',
    en: 'No real composite samples yet · lookahead=$lookaheadCount',
    ja: '実合成サンプルなし · 先読み=$lookaheadCount',
    es: 'Aún sin muestras reales de composición · prelectura=$lookaheadCount',
    ar: 'لا توجد عينات تركيب حقيقية بعد · استباق=$lookaheadCount',
  );

  static String playbackBudgetSummary(
    StudioUiLocale locale, {
    required String qualityWireName,
    required int droppedStreak,
    required int droppedDeliveryTotal,
    required double lastMs,
    required int sampleCount,
    required bool shouldSkip,
    required int lookaheadCount,
  }) {
    final skip = shouldSkip
        ? _pick(
            locale,
            zh: '建议跳帧',
            en: 'skip recommended',
            ja: 'フレームスキップ推奨',
            es: 'se recomienda omitir fotogramas',
            ar: 'يُوصى بتخطي الإطارات',
          )
        : _pick(
            locale,
            zh: '无需跳帧',
            en: 'no skip needed',
            ja: 'スキップ不要',
            es: 'sin omisión necesaria',
            ar: 'لا حاجة للتخطي',
          );
    return _pick(
      locale,
      zh: '画质=$qualityWireName · 掉帧连击=$droppedStreak · 累计跳过交付帧=$droppedDeliveryTotal · 最近合成=${lastMs.toStringAsFixed(1)}ms · 真实样本=$sampleCount · $skip · 前瞻=$lookaheadCount',
      en: 'quality=$qualityWireName · dropStreak=$droppedStreak · skippedDelivery=$droppedDeliveryTotal · lastComposite=${lastMs.toStringAsFixed(1)}ms · samples=$sampleCount · $skip · lookahead=$lookaheadCount',
      ja: '画質=$qualityWireName · 連続ドロップ=$droppedStreak · 累計スキップ=$droppedDeliveryTotal · 直近合成=${lastMs.toStringAsFixed(1)}ms · 実サンプル=$sampleCount · $skip · 先読み=$lookaheadCount',
      es: 'calidad=$qualityWireName · rachaCaídas=$droppedStreak · omitidos=$droppedDeliveryTotal · últimaComp=${lastMs.toStringAsFixed(1)}ms · muestras=$sampleCount · $skip · prelectura=$lookaheadCount',
      ar: 'الجودة=$qualityWireName · تتابع الإسقاط=$droppedStreak · الإطارات المتخطاة=$droppedDeliveryTotal · آخر تركيب=${lastMs.toStringAsFixed(1)}ms · العينات=$sampleCount · $skip · استباق=$lookaheadCount',
    );
  }

  static String playbackSourceProxy(StudioUiLocale locale) => _pick(
    locale,
    zh: '代理预览（仅降低清晰度，效果与成片一致）',
    en: 'Proxy preview (lower resolution only; effects match export)',
    ja: 'プロキシプレビュー（解像度のみ低下、効果は書き出しと一致）',
    es: 'Vista previa proxy (solo menor resolución; los efectos coinciden con la exportación)',
    ar: 'معاينة الوكيل (دقة أقل فقط؛ التأثيرات تطابق التصدير)',
  );

  static String playbackSourceMasterFallback(StudioUiLocale locale) => _pick(
    locale,
    zh: '原始母版（代理未就绪，已回退母版）',
    en: 'Original master (proxy not ready; fell back to master)',
    ja: 'オリジナルマスター（プロキシ未準備のためマスターにフォールバック）',
    es: 'Máster original (proxy no listo; respaldo al máster)',
    ar: 'النسخة الأصلية (الوكيل غير جاهز؛ تم الرجوع إلى الأصل)',
  );

  static String playbackSourceMaster(StudioUiLocale locale) => _pick(
    locale,
    zh: '原始母版',
    en: 'Original master',
    ja: 'オリジナルマスター',
    es: 'Máster original',
    ar: 'النسخة الأصلية',
  );

  static String shuttleAudioMutedReverse(StudioUiLocale locale) => _pick(
    locale,
    zh: '仅画面倒放，节目声音已暂停，回到 1x 恢复声音',
    en: 'Video-only reverse shuttle; program audio muted until returning to 1x',
    ja: '映像のみ逆再生中。番組音声は一時停止（1x で復帰）',
    es: 'Rebobinado solo de video; audio del programa silenciado hasta volver a 1x',
    ar: 'إرجاع فيديو فقط؛ تم كتم صوت البرنامج حتى العودة إلى 1x',
  );

  static String shuttleAudioMutedForward(StudioUiLocale locale) => _pick(
    locale,
    zh: '仅画面快进，节目声音已暂停，回到 1x 恢复声音',
    en: 'Video-only fast-forward shuttle; program audio muted until returning to 1x',
    ja: '映像のみ早送り中。番組音声は一時停止（1x で復帰）',
    es: 'Avance rápido solo de video; audio del programa silenciado hasta volver a 1x',
    ar: 'تقديم سريع للفيديو فقط؛ تم كتم صوت البرنامج حتى العودة إلى 1x',
  );

  static String shuttlePaused(StudioUiLocale locale) => _pick(
    locale,
    zh: '暂停',
    en: 'Paused',
    ja: '一時停止',
    es: 'En pausa',
    ar: 'متوقف مؤقتًا',
  );

  static String historyCounts(
    StudioUiLocale locale, {
    required int clips,
    required int tracks,
  }) => _pick(
    locale,
    zh: '$clips 片段 / $tracks 轨道',
    en: '$clips clip(s) / $tracks track(s)',
    ja: '$clips クリップ / $tracks トラック',
    es: '$clips clip(s) / $tracks pista(s)',
    ar: '$clips مقطع / $tracks مسار',
  );

  static String undoStepLabel(
    StudioUiLocale locale, {
    required int index,
    required String counts,
  }) => _pick(
    locale,
    zh: '撤销步 #$index（$counts）',
    en: 'Undo step #$index ($counts)',
    ja: '元に戻す #$index（$counts）',
    es: 'Paso de deshacer #$index ($counts)',
    ar: 'خطوة التراجع #$index ($counts)',
  );

  static String currentHistoryState(StudioUiLocale locale) => _pick(
    locale,
    zh: '当前状态',
    en: 'Current state',
    ja: '現在の状態',
    es: 'Estado actual',
    ar: 'الحالة الحالية',
  );

  static String redoNamedStepLabel(
    StudioUiLocale locale, {
    required String action,
    required String counts,
  }) => _pick(
    locale,
    zh: '重做：$action（$counts）',
    en: 'Redo: $action ($counts)',
    ja: 'やり直し：$action（$counts）',
    es: 'Rehacer: $action ($counts)',
    ar: 'إعادة: $action ($counts)',
  );

  static String redoStepLabel(
    StudioUiLocale locale, {
    required int stepNumber,
    required String counts,
  }) => _pick(
    locale,
    zh: '重做步 #$stepNumber（$counts）',
    en: 'Redo step #$stepNumber ($counts)',
    ja: 'やり直し #$stepNumber（$counts）',
    es: 'Paso de rehacer #$stepNumber ($counts)',
    ar: 'خطوة الإعادة #$stepNumber ($counts)',
  );

  static String panelLocalUndo(StudioUiLocale locale, int remaining) => _pick(
    locale,
    zh: '已撤销面板内修改（剩余 $remaining 步）',
    en: 'Undid panel edit ($remaining step(s) left)',
    ja: 'パネル内の変更を元に戻しました（残り $remaining ステップ）',
    es: 'Edición del panel deshecha (quedan $remaining paso(s))',
    ar: 'تم التراجع عن تعديل اللوحة (المتبقي $remaining خطوة)',
  );

  static String panelLocalRedo(StudioUiLocale locale, int remaining) => _pick(
    locale,
    zh: '已重做面板内修改（剩余 $remaining 步）',
    en: 'Redid panel edit ($remaining step(s) left)',
    ja: 'パネル内の変更をやり直しました（残り $remaining ステップ）',
    es: 'Edición del panel rehecha (quedan $remaining paso(s))',
    ar: 'تمت إعادة تعديل اللوحة (المتبقي $remaining خطوة)',
  );

  static String panelApplyActionLabel(
    StudioUiLocale locale,
    String panelLabel,
  ) => panelLabel.isEmpty
      ? _pick(
          locale,
          zh: '面板编辑应用',
          en: 'Apply panel edits',
          ja: 'パネル編集を適用',
          es: 'Aplicar ediciones del panel',
          ar: 'تطبيق تعديلات اللوحة',
        )
      : _pick(
          locale,
          zh: '$panelLabel面板应用',
          en: 'Apply $panelLabel panel',
          ja: '$panelLabelパネルを適用',
          es: 'Aplicar panel $panelLabel',
          ar: 'تطبيق لوحة $panelLabel',
        );

  static String markerJumpBlockedGesture(StudioUiLocale locale) => _pick(
    locale,
    zh: '时间线手势进行中，无法跳转标记（GESTURE_IN_PROGRESS）',
    en: 'Timeline gesture in progress; cannot jump to marker (GESTURE_IN_PROGRESS)',
    ja: 'タイムライン操作中のためマーカーへ移動できません（GESTURE_IN_PROGRESS）',
    es: 'Gesto de línea de tiempo en curso; no se puede saltar al marcador (GESTURE_IN_PROGRESS)',
    ar: 'إيماءة الخط الزمني قيد التنفيذ؛ يتعذر الانتقال إلى العلامة (GESTURE_IN_PROGRESS)',
  );

  static String markerNone(
    StudioUiLocale locale, {
    required bool forward,
    required bool timelineEmpty,
  }) {
    if (timelineEmpty) {
      return forward
          ? _pick(
              locale,
              zh: '没有下一个标记：当前时间线没有标记',
              en: 'No next marker: timeline has no markers',
              ja: '次のマーカーがありません：現在のタイムラインにマーカーはありません',
              es: 'No hay marcador siguiente: la línea de tiempo no tiene marcadores',
              ar: 'لا توجد علامة تالية: الخط الزمني لا يحتوي على علامات',
            )
          : _pick(
              locale,
              zh: '没有上一个标记：当前时间线没有标记',
              en: 'No previous marker: timeline has no markers',
              ja: '前のマーカーがありません：現在のタイムラインにマーカーはありません',
              es: 'No hay marcador anterior: la línea de tiempo no tiene marcadores',
              ar: 'لا توجد علامة سابقة: الخط الزمني لا يحتوي على علامات',
            );
    }
    return forward
        ? _pick(
            locale,
            zh: '没有下一个标记',
            en: 'No next marker',
            ja: '次のマーカーがありません',
            es: 'No hay marcador siguiente',
            ar: 'لا توجد علامة تالية',
          )
        : _pick(
            locale,
            zh: '没有上一个标记',
            en: 'No previous marker',
            ja: '前のマーカーがありません',
            es: 'No hay marcador anterior',
            ar: 'لا توجد علامة سابقة',
          );
  }

  static String markerOutOfRange(StudioUiLocale locale) => _pick(
    locale,
    zh: '标记位于当前时间线范围之外，未跳转',
    en: 'Marker is outside current timeline range; jump skipped',
    ja: 'マーカーが現在のタイムライン範囲外のため移動しませんでした',
    es: 'El marcador está fuera del rango actual de la línea de tiempo; no se saltó',
    ar: 'العلامة خارج نطاق الخط الزمني الحالي؛ لم يتم الانتقال',
  );

  static String markerJumped(StudioUiLocale locale, {required bool forward}) =>
      forward
      ? _pick(
          locale,
          zh: '已跳转到下一个标记',
          en: 'Jumped to next marker',
          ja: '次のマーカーに移動しました',
          es: 'Saltado al siguiente marcador',
          ar: 'تم الانتقال إلى العلامة التالية',
        )
      : _pick(
          locale,
          zh: '已跳转到上一个标记',
          en: 'Jumped to previous marker',
          ja: '前のマーカーに移動しました',
          es: 'Saltado al marcador anterior',
          ar: 'تم الانتقال إلى العلامة السابقة',
        );

  static String trackLockedClipRejected(StudioUiLocale locale) => _pick(
    locale,
    zh: '轨道已锁定：拒绝编辑锁定片段',
    en: 'Track is locked: editing locked clip rejected',
    ja: 'トラックがロックされています：ロック中クリップの編集を拒否しました',
    es: 'Pista bloqueada: se rechazó la edición del clip bloqueado',
    ar: 'المسار مقفل: تم رفض تعديل المقطع المقفل',
  );

  static String trackLockedEditRejected(StudioUiLocale locale) => _pick(
    locale,
    zh: '轨道已锁定：拒绝编辑',
    en: 'Track is locked: edit rejected',
    ja: 'トラックがロックされています：編集を拒否しました',
    es: 'Pista bloqueada: edición rechazada',
    ar: 'المسار مقفل: تم رفض التعديل',
  );

  static String boundaryOrOverlapRejected(StudioUiLocale locale) => _pick(
    locale,
    zh: '边界或重叠限制：拒绝编辑',
    en: 'Boundary or overlap constraint: edit rejected',
    ja: '境界または重複制限：編集を拒否しました',
    es: 'Restricción de límite o superposición: edición rechazada',
    ar: 'قيد الحدود أو التداخل: تم رفض التعديل',
  );

  static String duplicateClipLabel(StudioUiLocale locale, String label) =>
      _pick(
        locale,
        zh: '$label 副本',
        en: '$label Copy',
        ja: '$label コピー',
        es: '$label Copia',
        ar: '$label نسخة',
      );

  static String slipRejectedTrackLocked(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑移拒绝：选中片段所在轨道已锁定',
    en: 'Slip rejected: selected clip track is locked',
    ja: 'スリップ拒否：選択クリップのトラックがロックされています',
    es: 'Slip rechazado: la pista del clip seleccionado está bloqueada',
    ar: 'تم رفض Slip: مسار المقطع المحدد مقفل',
  );

  static String slipRejectedOutOfRange(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑移拒绝：无可用选中片段或源入点越界',
    en: 'Slip rejected: no eligible selected clip or source in-point out of range',
    ja: 'スリップ拒否：有効な選択クリップがないかソースイン点が範囲外です',
    es: 'Slip rechazado: no hay clip seleccionado válido o el punto de entrada está fuera de rango',
    ar: 'تم رفض Slip: لا يوجد مقطع محدد صالح أو نقطة بداية المصدر خارج النطاق',
  );

  static String slipRejectedMissingPartner(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑移拒绝：链接伙伴缺失',
    en: 'Slip rejected: linked partner clip is missing',
    ja: 'スリップ拒否：リンク相手クリップが見つかりません',
    es: 'Slip rechazado: falta el clip vinculado',
    ar: 'تم رفض Slip: المقطع المرتبط مفقود',
  );

  static String slipRejectedPartnerLocked(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑移拒绝：链接伙伴所在轨道已锁定',
    en: 'Slip rejected: linked partner track is locked',
    ja: 'スリップ拒否：リンク相手のトラックがロックされています',
    es: 'Slip rechazado: la pista del clip vinculado está bloqueada',
    ar: 'تم رفض Slip: مسار المقطع المرتبط مقفل',
  );

  static String slipRejectedPartnerOutOfRange(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑移拒绝：链接伙伴源入点越界',
    en: 'Slip rejected: linked partner source in-point out of range',
    ja: 'スリップ拒否：リンク相手のソースイン点が範囲外です',
    es: 'Slip rechazado: punto de entrada del clip vinculado fuera de rango',
    ar: 'تم رفض Slip: نقطة بداية مصدر المقطع المرتبط خارج النطاق',
  );

  static String slipApplied(
    StudioUiLocale locale, {
    required int sourceDeltaUs,
    required bool skippedLocked,
  }) {
    final suffix = skippedLocked
        ? _pick(
            locale,
            zh: '（已跳过锁定轨道上的片段）',
            en: ' (skipped clip(s) on locked track)',
            ja: '（ロックされたトラック上のクリップをスキップ）',
            es: ' (se omitieron clips en pistas bloqueadas)',
            ar: ' (تم تخطي المقاطع على المسارات المقفلة)',
          )
        : '';
    return _pick(
      locale,
      zh: '滑移 Slip：源窗口偏移 $sourceDeltaUsµs（时间线位置不变）$suffix',
      en: 'Slip: source window offset $sourceDeltaUsµs (timeline position unchanged)$suffix',
      ja: 'スリップ Slip：ソース窓オフセット $sourceDeltaUsµs（タイムライン位置は不変）$suffix',
      es: 'Slip: desplazamiento de ventana origen $sourceDeltaUsµs (posición en línea de tiempo sin cambios)$suffix',
      ar: 'Slip: إزاحة نافذة المصدر $sourceDeltaUsµs (موضع الخط الزمني دون تغيير)$suffix',
    );
  }

  static String slideRejectedTrackLocked(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：选中片段所在轨道已锁定',
    en: 'Slide rejected: selected clip track is locked',
    ja: 'スライド拒否：選択クリップのトラックがロックされています',
    es: 'Slide rechazado: la pista del clip seleccionado está bloqueada',
    ar: 'تم رفض Slide: مسار المقطع المحدد مقفل',
  );

  static String slideRejectedSingleClip(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：请单选一个未锁定片段',
    en: 'Slide rejected: please select a single unlocked clip',
    ja: 'スライド拒否：ロックされていないクリップを 1 つ選択してください',
    es: 'Slide rechazado: selecciona un único clip desbloqueado',
    ar: 'تم رفض Slide: يرجى تحديد مقطع واحد غير مقفل',
  );

  static String slideRejectedNeedNeighbors(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：需要左右相邻片段',
    en: 'Slide rejected: requires both left and right neighbor clips',
    ja: 'スライド拒否：左右の隣接クリップが必要です',
    es: 'Slide rechazado: se requieren clips adyacentes izquierdo y derecho',
    ar: 'تم رفض Slide: يتطلب مقاطع مجاورة على اليسار واليمين',
  );

  static String slideRejectedContiguousNeighbors(StudioUiLocale locale) =>
      _pick(
        locale,
        zh: '滑动拒绝：左右片段必须与选中片段紧邻',
        en: 'Slide rejected: left and right clips must be contiguous with the selected clip',
        ja: 'スライド拒否：左右のクリップは選択クリップと隙間なく隣接している必要があります',
        es: 'Slide rechazado: los clips izquierdo y derecho deben ser contiguos al clip seleccionado',
        ar: 'تم رفض Slide: يجب أن تكون المقاطع اليسرى واليمنى متلاصقة مع المقطع المحدد',
      );

  static String slideRejectedRightShort(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：右侧片段不足以让出时间',
    en: 'Slide rejected: right clip does not have enough duration to yield',
    ja: 'スライド拒否：右側クリップの長さが不足しています',
    es: 'Slide rechazado: el clip derecho no tiene suficiente duración',
    ar: 'تم رفض Slide: مدة المقطع الأيمن غير كافية',
  );

  static String slideRejectedLeftShort(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：左侧片段不足以让出时间',
    en: 'Slide rejected: left clip does not have enough duration to yield',
    ja: 'スライド拒否：左側クリップの長さが不足しています',
    es: 'Slide rechazado: el clip izquierdo no tiene suficiente duración',
    ar: 'تم رفض Slide: مدة المقطع الأيسر غير كافية',
  );

  static String slideRejectedRightInPoint(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：右侧片段源入点不足',
    en: 'Slide rejected: right clip source in-point headroom is insufficient',
    ja: 'スライド拒否：右側クリップのソースイン点余白が不足しています',
    es: 'Slide rechazado: margen de entrada de origen insuficiente en el clip derecho',
    ar: 'تم رفض Slide: هامش نقطة بداية المصدر للمقطع الأيمن غير كافٍ',
  );

  static String slideRejectedMissingPartner(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：链接伙伴缺失',
    en: 'Slide rejected: linked partner clip is missing',
    ja: 'スライド拒否：リンク相手クリップが見つかりません',
    es: 'Slide rechazado: falta el clip vinculado',
    ar: 'تم رفض Slide: المقطع المرتبط مفقود',
  );

  static String slideRejectedPartnerNeighbors(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：链接伙伴左右片段必须与其紧邻',
    en: 'Slide rejected: linked partner neighbors must be contiguous',
    ja: 'スライド拒否：リンク相手の左右クリップが隙間なく隣接している必要があります',
    es: 'Slide rechazado: los clips vecinos del clip vinculado deben ser contiguos',
    ar: 'تم رفض Slide: يجب أن تكون المقاطع المجاورة للمقطع المرتبط متلاصقة',
  );

  static String slideRejectedPartnerLocked(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：链接伙伴所在轨道已锁定',
    en: 'Slide rejected: linked partner track is locked',
    ja: 'スライド拒否：リンク相手のトラックがロックされています',
    es: 'Slide rechazado: la pista del clip vinculado está bloqueada',
    ar: 'تم رفض Slide: مسار المقطع المرتبط مقفل',
  );

  static String slideRejectedPartnerRightShort(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：链接伙伴右侧片段不足以让出时间',
    en: 'Slide rejected: linked partner right neighbor has insufficient duration',
    ja: 'スライド拒否：リンク相手の右側クリップ長が不足しています',
    es: 'Slide rechazado: el clip derecho del vínculo no tiene suficiente duración',
    ar: 'تم رفض Slide: مدة المقطع الأيمن المجاور للمقطع المرتبط غير كافية',
  );

  static String slideRejectedPartnerLeftShort(StudioUiLocale locale) => _pick(
    locale,
    zh: '滑动拒绝：链接伙伴左侧片段不足以让出时间',
    en: 'Slide rejected: linked partner left neighbor has insufficient duration',
    ja: 'スライド拒否：リンク相手の左側クリップ長が不足しています',
    es: 'Slide rechazado: el clip izquierdo del vínculo no tiene suficiente duración',
    ar: 'تم رفض Slide: مدة المقطع الأيسر المجاور للمقطع المرتبط غير كافية',
  );

  static String slideRejectedPartnerRightInPoint(StudioUiLocale locale) =>
      _pick(
        locale,
        zh: '滑动拒绝：链接伙伴右侧源入点不足',
        en: 'Slide rejected: linked partner right neighbor source in-point headroom is insufficient',
        ja: 'スライド拒否：リンク相手の右側ソースイン点余白が不足しています',
        es: 'Slide rechazado: margen de entrada insuficiente en el vecino derecho del vínculo',
        ar: 'تم رفض Slide: هامش نقطة بداية المصدر للمقطع الأيمن للمرتبط غير كافٍ',
      );

  static String slideApplied(
    StudioUiLocale locale, {
    required int timelineDeltaUs,
    required bool skippedLocked,
  }) {
    final suffix = skippedLocked
        ? _pick(
            locale,
            zh: '（已跳过锁定轨道上的片段）',
            en: ' (skipped clip(s) on locked track)',
            ja: '（ロックされたトラック上のクリップをスキップ）',
            es: ' (se omitieron clips en pistas bloqueadas)',
            ar: ' (تم تخطي المقاطع على المسارات المقفلة)',
          )
        : '';
    return _pick(
      locale,
      zh: '滑动 Slide：中段时间线偏移 $timelineDeltaUsµs（源窗口不变）$suffix',
      en: 'Slide: middle clip timeline offset $timelineDeltaUsµs (source window unchanged)$suffix',
      ja: 'スライド Slide：中央クリップのタイムラインオフセット $timelineDeltaUsµs（ソース窓は不変）$suffix',
      es: 'Slide: desplazamiento temporal del clip central $timelineDeltaUsµs (ventana de origen sin cambios)$suffix',
      ar: 'Slide: إزاحة الخط الزمني للمقطع الأوسط $timelineDeltaUsµs (نافذة المصدر دون تغيير)$suffix',
    );
  }

  static String newMediaDefaultLabel(StudioUiLocale locale) => _pick(
    locale,
    zh: '新素材',
    en: 'New Media',
    ja: '新規メディア',
    es: 'Nuevo medio',
    ar: 'وسائط جديدة',
  );

  static String destinationExchange(StudioUiLocale locale) => _pick(
    locale,
    zh: '交换',
    en: 'Interchange',
    ja: '交換',
    es: 'Intercambio',
    ar: 'التبادل',
  );

  static String destinationReview(StudioUiLocale locale) => _pick(
    locale,
    zh: '审片',
    en: 'Review',
    ja: 'レビュー',
    es: 'Revisión',
    ar: 'المراجعة',
  );

  static String destinationExport(StudioUiLocale locale) => _pick(
    locale,
    zh: '导出',
    en: 'Export',
    ja: '書き出し',
    es: 'Exportar',
    ar: 'التصدير',
  );

  static String destinationDeliveryCheck(StudioUiLocale locale) => _pick(
    locale,
    zh: '交付检查',
    en: 'Delivery Check',
    ja: '納品チェック',
    es: 'Control de entrega',
    ar: 'فحص التسليم',
  );

  static String destinationSettings(StudioUiLocale locale) => _pick(
    locale,
    zh: '设置',
    en: 'Settings',
    ja: '設定',
    es: 'Configuración',
    ar: 'الإعدادات',
  );
}
