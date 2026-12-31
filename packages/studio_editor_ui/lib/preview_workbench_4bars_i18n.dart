import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

/// 5-locale strongly-typed catalog for Slice A50 (4 preview & workbench control
/// bars):
/// - `proxy_prerender_workbench_bar.dart`
/// - `preview_transform_handle_overlay.dart`
/// - `sequence_background_rgba_strip.dart`
/// - `panel_edit_session_bar.dart`
///
/// Directly reads [WorkbenchLocaleScope.maybeOf] and defaults to Simplified
/// Chinese (`StudioUiLocale.zhHans`) when no scope is mounted so legacy tests
/// keep 100% compatibility.
@immutable
class PreviewWorkbench4BarsI18n {
  const PreviewWorkbench4BarsI18n(this.locale);

  final StudioUiLocale locale;

  static PreviewWorkbench4BarsI18n of(BuildContext context) {
    final loc =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return PreviewWorkbench4BarsI18n(loc);
  }

  static PreviewWorkbench4BarsI18n forLocale(StudioUiLocale locale) =>
      PreviewWorkbench4BarsI18n(locale);

  String _pick({
    required String zh,
    required String en,
    required String ja,
    required String es,
    required String ar,
  }) =>
      switch (locale) {
        StudioUiLocale.zhHans => zh,
        StudioUiLocale.en => en,
        StudioUiLocale.ja => ja,
        StudioUiLocale.es => es,
        StudioUiLocale.ar => ar,
      };

  // =========================================================================
  // 1. Proxy / Smart Prerender / Background Idle Scheduler Bar
  // =========================================================================

  String proxySourceShort(bool usingProxy) => usingProxy
      ? _pick(
          zh: '代理',
          en: 'Proxy',
          ja: 'プロキシ',
          es: 'Proxy',
          ar: 'وسيط',
        )
      : _pick(
          zh: '母版',
          en: 'Master',
          ja: 'マスター',
          es: 'Máster',
          ar: 'أصلي',
        );

  String proxyToggleLabel({required bool compact, required bool preferProxy}) {
    if (compact) {
      return proxySourceShort(preferProxy);
    }
    return preferProxy
        ? _pick(
            zh: '优先代理预览',
            en: 'Prefer Proxy Preview',
            ja: 'プロキシ優先プレビュー',
            es: 'Preferir vista previa proxy',
            ar: 'تفضيل معاينة الوسيط',
          )
        : _pick(
            zh: '母版预览',
            en: 'Master Preview',
            ja: 'マスタープレビュー',
            es: 'Vista previa máster',
            ar: 'معاينة الأصل',
          );
  }

  String playbackSourceNotice(bool usingProxy) {
    final src = proxySourceShort(usingProxy);
    return _pick(
      zh: '编辑回放：$src · 导出始终高分母版',
      en: 'Edit playback: $src · Export always uses high-res master',
      ja: '編集再生：$src · 書き出しは常に高解像度マスター',
      es: 'Reproducción: $src · La exportación siempre usa máster',
      ar: 'تشغيل التحرير: $src · التصدير يستخدم الأصل عالي الدقة دائماً',
    );
  }

  String generateHighResProxyButton(bool busy) => busy
      ? _pick(
          zh: '代理生成中…',
          en: 'Generating Proxy…',
          ja: 'プロキシ生成中…',
          es: 'Generando proxy…',
          ar: 'جارٍ إنشاء الوسيط…',
        )
      : _pick(
          zh: '生成高分代理',
          en: 'Generate High-Res Proxy',
          ja: '高解像度プロキシ生成',
          es: 'Generar proxy HD',
          ar: 'إنشاء وسيط عالي الدقة',
        );

  String prerenderEmptyState() => _pick(
        zh: '当前无预渲染区段',
        en: 'No prerender segments',
        ja: 'プリレンダー区間なし',
        es: 'Sin segmentos prerrenderizados',
        ar: 'لا توجد مقاطع تصيير مسبق',
      );

  String prerenderSummaryNote(int valid, int stale) => _pick(
        zh: '智能预渲染：绿 $valid 已缓存 · 红 $stale 脏区',
        en: 'Smart Prerender: Green $valid cached · Red $stale stale',
        ja: 'スマートプリレンダー：緑 $valid キャッシュ済 · 赤 $stale 要更新',
        es: 'Prerrenderizado inteligente: Verde $valid en caché · Rojo $stale pendiente',
        ar: 'التصيير المسبق الذكي: أخضر $valid مخزن · أحمر $stale بحاجة لتحديث',
      );

  String prerenderValidCount(int valid) => _pick(
        zh: '绿 $valid',
        en: 'Green $valid',
        ja: '緑 $valid',
        es: 'Verde $valid',
        ar: 'أخضر $valid',
      );

  String prerenderStaleCount(int stale) => _pick(
        zh: '红 $stale',
        en: 'Red $stale',
        ja: '赤 $stale',
        es: 'Rojo $stale',
        ar: 'أحمر $stale',
      );

  String prerenderRunDirtyButton(bool busy) => busy
      ? _pick(
          zh: '预渲染中…',
          en: 'Prerendering…',
          ja: 'プリレンダー中…',
          es: 'Prerrenderizando…',
          ar: 'جارٍ التصيير المسبق…',
        )
      : _pick(
          zh: '一键预渲染脏区',
          en: 'Prerender Dirty Ranges',
          ja: '要更新区間を一括プリレンダー',
          es: 'Prerrenderizar pendientes',
          ar: 'تصيير المقاطع المتغيرة',
        );

  String prerenderSeedDemoButton() => _pick(
        zh: '示例区段',
        en: 'Demo Ranges',
        ja: 'サンプル区間',
        es: 'Rangos demo',
        ar: 'مقاطع تجريبية',
      );

  String bgSchedulerDefaultNote() => _pick(
        zh: '后台空闲调度：待初始化 · 播放中自动暂停 / 空闲自动恢复',
        en: 'Idle Scheduler: uninitialized · Auto-pauses on playback / resumes when idle',
        ja: 'バックグラウンド待機スケジューラ：未初期化 · 再生中自動一時停止 / 待機時自動再開',
        es: 'Planificador inactivo: sin inicializar · Pausa al reproducir / reanuda en reposo',
        ar: 'مجدول الخلفية: غير مهيأ · إيقاف مؤقت أثناء التشغيل / استئناف عند الخمول',
      );

  String bgSchedulerSimToggle(bool playing) => playing
      ? _pick(
          zh: '模拟播放中',
          en: 'Sim Playing',
          ja: '再生シミュレーション中',
          es: 'Simulando reproducción',
          ar: 'محاكاة التشغيل',
        )
      : _pick(
          zh: '模拟空闲',
          en: 'Sim Idle',
          ja: '待機シミュレーション',
          es: 'Simulando reposo',
          ar: 'محاكاة الخمول',
        );

  String bgSchedulerSeedButton() => _pick(
        zh: '示例作业',
        en: 'Demo Jobs',
        ja: 'サンプルジョブ',
        es: 'Tareas demo',
        ar: 'مهام تجريبية',
      );

  String bgSchedulerRefreshButton() => _pick(
        zh: '刷新调度',
        en: 'Refresh Scheduler',
        ja: 'スケジュール更新',
        es: 'Actualizar planificador',
        ar: 'تحديث الجدولة',
      );

  static final RegExp _prerenderTimelineRe =
      RegExp(r'^智能预渲染：绿 (\d+) 已缓存 · 红 (\d+) 脏区（时间线）$');
  static final RegExp _prerenderDoneRe =
      RegExp(r'^智能预渲染完成：绿 (\d+) · 红 (\d+)$');
  static final RegExp _prerenderBusyRe = RegExp(r'^预渲染脏区 (\d+) 段…$');
  static final RegExp _prerenderNotRunRe =
      RegExp(r'^智能预渲染未执行：(.+)（脏区保持 stale）$');
  static final RegExp _proxyBusyRe = RegExp(r'^正在生成高分代理 (\d+x\d+)…$');
  static final RegExp _proxyReadyRe =
      RegExp(r'^高分代理就绪 (\d+x\d+)(（缓存命中）)? · 导出仍用母版$');
  static final RegExp _proxyPlanRe = RegExp(r'^高分代理计划 ([^ ]+) (\d+x\d+)；(.+)$');

  /// Translates known system notes generated by [DesktopWorkbenchSession] while
  /// preserving unknown/custom user notes verbatim.
  String localizeProxyPrerenderNote(String raw) {
    if (locale == StudioUiLocale.zhHans) return raw;
    if (raw == '智能预渲染：当前时间线无预渲染区段（空态）') {
      return _pick(
        zh: raw,
        en: 'Smart Prerender: no prerender segments on timeline (empty)',
        ja: 'スマートプリレンダー：タイムラインに区間がありません（空）',
        es: 'Prerrenderizado inteligente: sin segmentos en la línea de tiempo (vacío)',
        ar: 'التصيير المسبق الذكي: لا توجد مقاطع على الخط الزمني (فارغ)',
      );
    }
    final mTimeline = _prerenderTimelineRe.firstMatch(raw);
    if (mTimeline != null) {
      final v = mTimeline.group(1)!;
      final s = mTimeline.group(2)!;
      return _pick(
        zh: raw,
        en: 'Smart Prerender: Green $v cached · Red $s stale (timeline)',
        ja: 'スマートプリレンダー：緑 $v キャッシュ済 · 赤 $s 要更新（タイムライン）',
        es: 'Prerrenderizado inteligente: Verde $v en caché · Rojo $s pendiente (línea de tiempo)',
        ar: 'التصيير المسبق الذكي: أخضر $v مخزن · أحمر $s بحاجة لتحديث (الخط الزمني)',
      );
    }
    final mDone = _prerenderDoneRe.firstMatch(raw);
    if (mDone != null) {
      final v = mDone.group(1)!;
      final s = mDone.group(2)!;
      return _pick(
        zh: raw,
        en: 'Smart Prerender complete: Green $v · Red $s',
        ja: 'スマートプリレンダー完了：緑 $v · 赤 $s',
        es: 'Prerrenderizado completo: Verde $v · Rojo $s',
        ar: 'اكتمل التصيير المسبق الذكي: أخضر $v · أحمر $s',
      );
    }
    if (raw == '智能预渲染：无脏区，全部可复用') {
      return _pick(
        zh: raw,
        en: 'Smart Prerender: no stale ranges, all reusable',
        ja: 'スマートプリレンダー：要更新区間なし、すべて再利用可能',
        es: 'Prerrenderizado inteligente: sin rangos pendientes, todo reutilizable',
        ar: 'التصيير المسبق الذكي: لا توجد مقاطع متغيرة، الكل قابل لإعادة الاستخدام',
      );
    }
    if (raw == '智能预渲染已取消') {
      return _pick(
        zh: raw,
        en: 'Smart Prerender canceled',
        ja: 'スマートプリレンダーをキャンセルしました',
        es: 'Prerrenderizado inteligente cancelado',
        ar: 'تم إلغاء التصيير المسبق الذكي',
      );
    }
    final mBusy = _prerenderBusyRe.firstMatch(raw);
    if (mBusy != null) {
      final n = mBusy.group(1)!;
      return _pick(
        zh: raw,
        en: 'Prerendering $n dirty range(s)…',
        ja: '要更新区間 $n 件をプリレンダー中…',
        es: 'Prerrenderizando $n rango(s) pendiente(s)…',
        ar: 'جارٍ تصيير $n مقطع(مقاطع) متغيرة…',
      );
    }
    final mNotRun = _prerenderNotRunRe.firstMatch(raw);
    if (mNotRun != null) {
      final reason = _localizePrerenderSkipReason(mNotRun.group(1)!);
      return _pick(
        zh: raw,
        en: 'Smart Prerender skipped: $reason (ranges remain stale)',
        ja: 'スマートプリレンダー未実行：$reason（要更新のまま）',
        es: 'Prerrenderizado omitido: $reason (los rangos siguen pendientes)',
        ar: 'تم تخطي التصيير المسبق: $reason (تبقى المقاطع بحاجة لتحديث)',
      );
    }
    if (raw.startsWith('预渲染失败：')) {
      final detail = raw.substring('预渲染失败：'.length);
      return _pick(
        zh: raw,
        en: 'Prerender failed: $detail',
        ja: 'プリレンダー失敗：$detail',
        es: 'Error de prerrenderizado: $detail',
        ar: 'فشل التصيير المسبق: $detail',
      );
    }
    if (raw == '源短边不大于 720，不生成代理 720P') {
      return _pick(
        zh: raw,
        en: 'Source short edge <= 720; skipping 720P proxy generation',
        ja: 'ソース短辺が 720 以下のため 720P プロキシは生成しません',
        es: 'Lado corto <= 720; se omite proxy 720P',
        ar: 'الضلع الأقصر للمصدر <= 720؛ تم تخطي إنشاء وسيط 720P',
      );
    }
    if (raw == '未配置高分代理源片路径') {
      return _pick(
        zh: raw,
        en: 'High-res proxy source path is not configured',
        ja: '高解像度プロキシのソースパスが未設定です',
        es: 'Ruta de origen del proxy HD no configurada',
        ar: 'لم يتم تكوين مسار مصدر الوسيط عالي الدقة',
      );
    }
    if (raw == '高分代理已取消') {
      return _pick(
        zh: raw,
        en: 'High-res proxy canceled',
        ja: '高解像度プロキシをキャンセルしました',
        es: 'Proxy HD cancelado',
        ar: 'تم إلغاء الوسيط عالي الدقة',
      );
    }
    if (raw.startsWith('高分代理失败：')) {
      final detail = raw.substring('高分代理失败：'.length);
      return _pick(
        zh: raw,
        en: 'High-res proxy failed: $detail',
        ja: '高解像度プロキシ失敗：$detail',
        es: 'Error de proxy HD: $detail',
        ar: 'فشل الوسيط عالي الدقة: $detail',
      );
    }
    final mProxyBusy = _proxyBusyRe.firstMatch(raw);
    if (mProxyBusy != null) {
      final res = mProxyBusy.group(1)!;
      return _pick(
        zh: raw,
        en: 'Generating high-res proxy $res…',
        ja: '高解像度プロキシ $res を生成中…',
        es: 'Generando proxy HD $res…',
        ar: 'جارٍ إنشاء وسيط عالي الدقة $res…',
      );
    }
    final mProxyReady = _proxyReadyRe.firstMatch(raw);
    if (mProxyReady != null) {
      final res = mProxyReady.group(1)!;
      final hit = mProxyReady.group(2) != null;
      final hitLabel = hit
          ? _pick(
              zh: '（缓存命中）',
              en: ' (cache hit)',
              ja: '（キャッシュヒット）',
              es: ' (en caché)',
              ar: ' (من الذاكرة المؤقتة)',
            )
          : '';
      return _pick(
        zh: raw,
        en: 'High-res proxy ready $res$hitLabel · Export still uses master',
        ja: '高解像度プロキシ準備完了 $res$hitLabel · 書き出しはマスターを使用',
        es: 'Proxy HD listo $res$hitLabel · La exportación sigue usando máster',
        ar: 'الوسيط جاهز $res$hitLabel · التصدير لا يزال يستخدم الأصل',
      );
    }
    final mProxyPlan = _proxyPlanRe.firstMatch(raw);
    if (mProxyPlan != null) {
      final tier = mProxyPlan.group(1)!;
      final res = mProxyPlan.group(2)!;
      final tail = mProxyPlan.group(3)!;
      final localizedTail = switch (tail) {
        '当前平台不可用真实转码' => _pick(
            zh: tail,
            en: 'real transcoding unavailable on current platform',
            ja: '現在のプラットフォームでは実トランスコード不可',
            es: 'transcodificación real no disponible en esta plataforma',
            ar: 'التحويل الفعلي غير متاح على المنصة الحالية',
          ),
        '未配置源片' => _pick(
            zh: tail,
            en: 'source media not configured',
            ja: 'ソースメディア未設定',
            es: 'medio de origen no configurado',
            ar: 'لم يتم تكوين الوسائط المصدر',
          ),
        _ => tail,
      };
      return _pick(
        zh: raw,
        en: 'High-res proxy plan $tier $res; $localizedTail',
        ja: '高解像度プロキシ計画 $tier $res；$localizedTail',
        es: 'Plan de proxy HD $tier $res; $localizedTail',
        ar: 'خطة الوسيط عالي الدقة $tier $res؛ $localizedTail',
      );
    }
    return raw;
  }

  String _localizePrerenderSkipReason(String reason) => switch (reason) {
        '当前平台不可用真实预渲染执行器' => _pick(
            zh: reason,
            en: 'real prerender executor unavailable on current platform',
            ja: '現在のプラットフォームでは実プリレンダー実行器を利用できません',
            es: 'ejecutor de prerrenderizado real no disponible en esta plataforma',
            ar: 'منفّذ التصيير المسبق الفعلي غير متاح على المنصة الحالية',
          ),
        '缺少预渲染源片路径' => _pick(
            zh: reason,
            en: 'missing prerender source media path',
            ja: 'プリレンダー元のソースメディアパスがありません',
            es: 'falta la ruta del medio de origen para prerrenderizar',
            ar: 'مسار وسائط المصدر للتصيير المسبق مفقود',
          ),
        '未配置预渲染输出目录' => _pick(
            zh: reason,
            en: 'prerender output directory is not configured',
            ja: 'プリレンダー出力ディレクトリが未設定です',
            es: 'directorio de salida de prerrenderizado no configurado',
            ar: 'لم يتم تكوين مجلد إخراج التصيير المسبق',
          ),
        _ => reason,
      };

  static final RegExp _bgSchedulerNoteRe = RegExp(
    r'^后台空闲调度：(播放中|空闲) · paused=(true|false) · reason=([^ ]+) · 待跑=(\d+) · 在跑=(\d+) · (.+)$',
  );

  String _localizeThrottleReason(String rawReason) => switch (rawReason) {
        '调度就绪' => _pick(
            zh: rawReason,
            en: 'Scheduler ready',
            ja: 'スケジューラ準備完了',
            es: 'Planificador listo',
            ar: 'المجدول جاهز',
          ),
        '正在播放，后台作业已暂停或降并发' => _pick(
            zh: rawReason,
            en: 'Playback active; background jobs paused or reduced',
            ja: '再生中のためバックグラウンド作業を一時停止または制限中',
            es: 'Reproducción activa; tareas en segundo plano pausadas o reducidas',
            ar: 'التشغيل نشط؛ تم إيقاف المهام الخلفية مؤقتاً أو تقليل التوازي',
          ),
        '尚未达到空闲恢复窗口' => _pick(
            zh: rawReason,
            en: 'Waiting for idle resume window',
            ja: '待機再開ウィンドウを待機中',
            es: 'Esperando ventana de reanudación en reposo',
            ar: 'بانتظار نافذة الاستئناف عند الخمول',
          ),
        '电量低于阈值且未在充电，已自动暂停' => _pick(
            zh: rawReason,
            en: 'Low battery on unplugged device; auto-paused',
            ja: 'バッテリー残量低下（未充電）のため自動一時停止',
            es: 'Batería baja sin cargador; pausado automáticamente',
            ar: 'البطارية منخفضة بدون شحن؛ تم الإيقاف المؤقت تلقائياً',
          ),
        '设备处于严重或临界热状态，已自动暂停' => _pick(
            zh: rawReason,
            en: 'Serious/critical thermal state; auto-paused',
            ja: '高温状態のため自動一時停止',
            es: 'Estado térmico grave/crítico; pausado automáticamente',
            ar: 'حالة حرارية حرجة؛ تم الإيقاف المؤقت تلقائياً',
          ),
        '设备较热，已降低后台并发' => _pick(
            zh: rawReason,
            en: 'Fair thermal state; background concurrency reduced',
            ja: '温度上昇のためバックグラウンド並列度を低減',
            es: 'Temperatura moderada; concurrencia reducida',
            ar: 'حرارة متوسطة؛ تم تقليل توازي الخلفية',
          ),
        '可用磁盘预算不足，已自动暂停' => _pick(
            zh: rawReason,
            en: 'Insufficient disk budget; auto-paused',
            ja: 'ディスク予算不足のため自動一時停止',
            es: 'Presupuesto de disco insuficiente; pausado automáticamente',
            ar: 'مساحة القرص المتاحة غير كافية؛ تم الإيقاف المؤقت تلقائياً',
          ),
        _ => rawReason,
      };

  /// Translates known system scheduler notes while preserving custom notes.
  String localizeBackgroundSchedulerNote(String raw) {
    if (locale == StudioUiLocale.zhHans) return raw;
    final m = _bgSchedulerNoteRe.firstMatch(raw);
    if (m == null) return raw;
    final modeZh = m.group(1)!;
    final paused = m.group(2)!;
    final reasonCode = m.group(3)!;
    final pending = m.group(4)!;
    final running = m.group(5)!;
    final msgZh = m.group(6)!;
    final mode = modeZh == '播放中'
        ? _pick(zh: '播放中', en: 'Playing', ja: '再生中', es: 'Reproduciendo', ar: 'قيد التشغيل')
        : _pick(zh: '空闲', en: 'Idle', ja: '待機', es: 'Inactivo', ar: 'خامل');
    final msg = _localizeThrottleReason(msgZh);
    return _pick(
      zh: raw,
      en: 'Idle Scheduler: $mode · paused=$paused · reason=$reasonCode · pending=$pending · running=$running · $msg',
      ja: '待機スケジューラ：$mode · paused=$paused · reason=$reasonCode · 待機=$pending · 実行中=$running · $msg',
      es: 'Planificador inactivo: $mode · paused=$paused · reason=$reasonCode · pendientes=$pending · activas=$running · $msg',
      ar: 'مجدول الخلفية: $mode · paused=$paused · reason=$reasonCode · قيد الانتظار=$pending · قيد التشغيل=$running · $msg',
    );
  }

  // =========================================================================
  // 2. Preview Transform Handle Overlay
  // =========================================================================

  String snapAngleBadge(String deg) => _pick(
        zh: '已吸附 $deg°',
        en: 'Snapped $deg°',
        ja: '$deg° にスナップ',
        es: 'Ajustado $deg°',
        ar: 'محاذاة $deg°',
      );

  String snapCenterBadge({required bool x, required bool y}) {
    if (x && y) {
      return _pick(
        zh: '已居中 XY',
        en: 'Centered XY',
        ja: '中央揃え XY',
        es: 'Centrado XY',
        ar: 'توسيط XY',
      );
    }
    if (x) {
      return _pick(
        zh: '已居中 X',
        en: 'Centered X',
        ja: '中央揃え X',
        es: 'Centrado X',
        ar: 'توسيط X',
      );
    }
    return _pick(
      zh: '已居中 Y',
      en: 'Centered Y',
      ja: '中央揃え Y',
      es: 'Centrado Y',
      ar: 'توسيط Y',
    );
  }

  String transformHudReadout({
    required double tx,
    required double ty,
    required double scaleX,
    required double scaleY,
    required double rotationDeg,
  }) {
    final scalePart =
        '${(scaleX * 100).round()}%${(scaleX - scaleY).abs() > 0.005 ? '×${(scaleY * 100).round()}%' : ''}';
    final rotPart = '${rotationDeg.round()}°';
    final xStr = tx.toStringAsFixed(2);
    final yStr = ty.toStringAsFixed(2);
    return _pick(
      zh: 'X $xStr  Y $yStr  缩放 $scalePart  旋转 $rotPart',
      en: 'X $xStr  Y $yStr  Scale $scalePart  Rotate $rotPart',
      ja: 'X $xStr  Y $yStr  拡大率 $scalePart  回転 $rotPart',
      es: 'X $xStr  Y $yStr  Escala $scalePart  Rotación $rotPart',
      ar: 'X $xStr  Y $yStr  الحجم $scalePart  الدوران $rotPart',
    );
  }

  String transformResetButton() => _pick(
        zh: '复位',
        en: 'Reset',
        ja: 'リセット',
        es: 'Restablecer',
        ar: 'إعادة ضبط',
      );

  String transformSnapButton() => _pick(
        zh: '磁吸',
        en: 'Snap',
        ja: 'スナップ',
        es: 'Ajuste',
        ar: 'التقاط',
      );

  String transformSnapTooltip(bool enabled) => enabled
      ? _pick(
          zh: '磁吸已开启',
          en: 'Snap enabled',
          ja: 'スナップ有効',
          es: 'Ajuste activado',
          ar: 'الالتقاط مفعّل',
        )
      : _pick(
          zh: '磁吸已关闭',
          en: 'Snap disabled',
          ja: 'スナップ無効',
          es: 'Ajuste desactivado',
          ar: 'الالتقاط معطّل',
        );

  String transformRotate90Tooltip() => _pick(
        zh: '顺时针旋转 90°',
        en: 'Rotate 90° clockwise',
        ja: '時計回りに 90° 回転',
        es: 'Rotar 90° en sentido horario',
        ar: 'تدوير 90° باتجاه عقارب الساعة',
      );

  String transformAspectButton(bool locked) => locked
      ? _pick(
          zh: '等比',
          en: 'Uniform',
          ja: '比率固定',
          es: 'Proporcional',
          ar: 'متناسب',
        )
      : _pick(
          zh: '自由',
          en: 'Free',
          ja: '自由',
          es: 'Libre',
          ar: 'حر',
        );

  String transformAspectTooltip(bool locked) => locked
      ? _pick(
          zh: '等比缩放已锁定',
          en: 'Aspect ratio locked',
          ja: '縦横比ロック中',
          es: 'Relación de aspecto bloqueada',
          ar: 'نسبة العرض إلى الارتفاع مقفلة',
        )
      : _pick(
          zh: '自由缩放',
          en: 'Free scale',
          ja: '自由スケーリング',
          es: 'Escalado libre',
          ar: 'تحجيم حر',
        );

  /// Translates structured clip-transform refusal outcomes from
  /// `professional_nle_adapter.dart` at build time while preserving error
  /// codes (e.g. `FIELD_LOCKED`) and any unknown custom error messages.
  String localizeTransformRefusal({
    required String? code,
    required String rawMessage,
  }) {
    if (locale == StudioUiLocale.zhHans) {
      return rawMessage;
    }
    final normalizedCode = code?.trim() ?? '';
    if (normalizedCode.isEmpty) {
      return rawMessage;
    }
    final reason = switch (normalizedCode) {
      'FIELD_LOCKED' => _pick(
          zh: '目标轨道或字段已锁定，无法写入',
          en: 'Target track or field is locked and cannot be edited',
          ja: '対象トラックまたはフィールドがロックされており書き込めません',
          es: 'La pista o el campo objetivo está bloqueado y no se puede editar',
          ar: 'المسار أو الحقل المستهدف مقفل ولا يمكن التعديل عليه',
        ),
      'CLIP_NOT_FOUND' => _pick(
          zh: '未找到目标片段',
          en: 'Target clip not found',
          ja: '対象クリップが見つかりません',
          es: 'No se encontró el clip objetivo',
          ar: 'لم يتم العثور على المقطع المستهدف',
        ),
      'TRANSFORM_SCALE_RANGE' ||
      'TRANSFORM_ANCHOR_RANGE' ||
      'TRANSFORM_CPU_PROFILE_RANGE' =>
        _pick(
          zh: '画面变换参数超出允许范围',
          en: 'Transform parameters are out of allowed range',
          ja: '変形パラメーターが許容範囲外です',
          es: 'Los parámetros de transformación están fuera del rango permitido',
          ar: 'معاملات التحويل خارج النطاق المسموح به',
        ),
      'KEYFRAME_NOT_FOUND' => _pick(
          zh: '当前时间点不存在可移除的不透明度关键帧',
          en: 'No removable keyframe exists at the current time',
          ja: '現在の時刻に削除可能なキーフレームがありません',
          es: 'No existe ningún fotograma clave eliminable en el tiempo actual',
          ar: 'لا يوجد إطار مفتاحي قابل للإزالة في الوقت الحالي',
        ),
      'KEYFRAME_NOT_ON_FRAME' => _pick(
          zh: '关键帧时间未对齐序列帧率',
          en: 'Keyframe time is not aligned to the sequence frame rate',
          ja: 'キーフレーム時刻がシーケンスのフレームレートに揃っていません',
          es: 'El tiempo del fotograma clave no está alineado con la tasa de fotogramas',
          ar: 'وقت الإطار المفتاحي غير متوافق مع معدل إطارات التسلسل',
        ),
      _ => _pick(
          zh: '当前编辑被工程规则拒绝',
          en: 'Edit refused by project rules',
          ja: 'プロジェクトルールにより編集が拒否されました',
          es: 'Edición rechazada por las reglas del proyecto',
          ar: 'تم رفض التعديل بموجب قواعد المشروع',
        ),
    };
    return _pick(
      zh: '$reason：$normalizedCode；工程未改动',
      en: '$reason: $normalizedCode; project unchanged',
      ja: '$reason：$normalizedCode；プロジェクト未変更',
      es: '$reason: $normalizedCode; proyecto sin cambios',
      ar: '$reason: $normalizedCode؛ لم يتغير المشروع',
    );
  }

  // =========================================================================
  // 3. Sequence Background RGBA Strip
  // =========================================================================

  String bgPresetLabel(String keyId) => switch (keyId) {
        'black' => _pick(
            zh: '纯黑 #000000',
            en: 'Pure Black #000000',
            ja: '純黒 #000000',
            es: 'Negro puro #000000',
            ar: 'أسود نقي #000000',
          ),
        'cinema-gray' => _pick(
            zh: '影院深灰 #12151C',
            en: 'Cinema Dark Gray #12151C',
            ja: 'シネマダークグレー #12151C',
            es: 'Gris cine #12151C',
            ar: 'رمادي سينمائي داكن #12151C',
          ),
        'white' => _pick(
            zh: '纯白 #FFFFFF',
            en: 'Pure White #FFFFFF',
            ja: '純白 #FFFFFF',
            es: 'Blanco puro #FFFFFF',
            ar: 'أبيض نقي #FFFFFF',
          ),
        'chroma-green' => _pick(
            zh: '绿幕 #00FF00',
            en: 'Chroma Green #00FF00',
            ja: 'グリーンバック #00FF00',
            es: 'Croma verde #00FF00',
            ar: 'شاشة خضراء #00FF00',
          ),
        'chroma-blue' => _pick(
            zh: '蓝幕 #0000FF',
            en: 'Chroma Blue #0000FF',
            ja: 'ブルーバック #0000FF',
            es: 'Croma azul #0000FF',
            ar: 'شاشة زرقاء #0000FF',
          ),
        _ => keyId,
      };

  String bgStripTitle(String sequenceId) => _pick(
        zh: '序列画布不透明背景色（$sequenceId）',
        en: 'Opaque Sequence Canvas Background ($sequenceId)',
        ja: 'シーケンス不透明背景色（$sequenceId）',
        es: 'Fondo opaco del lienzo de secuencia ($sequenceId)',
        ar: 'لون خلفية لوحة التسلسل المعتم ($sequenceId)',
      );

  String bgCurrentReadout(String r, String g, String b) => _pick(
        zh: '当前：[$r, $g, $b, 1.0] · 固定 a = 1.0',
        en: 'Current: [$r, $g, $b, 1.0] · Fixed a = 1.0',
        ja: '現在：[$r, $g, $b, 1.0] · 固定 a = 1.0',
        es: 'Actual: [$r, $g, $b, 1.0] · Fijo a = 1.0',
        ar: 'الحالي: [$r, $g, $b, 1.0] · ثابت a = 1.0',
      );

  String bgApplyButton() => _pick(
        zh: '应用背景色',
        en: 'Apply Background',
        ja: '背景色を適用',
        es: 'Aplicar fondo',
        ar: 'تطبيق الخلفية',
      );

  String bgValidationOutOfRange() => _pick(
        zh: 'TIMELINE_BACKGROUND_UNSUPPORTED：RGB 必须为 0.0–1.0 有限数值，且 Alpha 固定为 a = 1.0（不支持透明序列背景）。',
        en: 'TIMELINE_BACKGROUND_UNSUPPORTED: RGB must be finite numbers in 0.0–1.0 with fixed Alpha a = 1.0 (transparent sequence backgrounds are not supported).',
        ja: 'TIMELINE_BACKGROUND_UNSUPPORTED：RGB は 0.0–1.0 の有限値、Alpha は固定 a = 1.0 である必要があります（透過背景非対応）。',
        es: 'TIMELINE_BACKGROUND_UNSUPPORTED: RGB debe ser un valor finito en 0.0–1.0 con Alfa fijo a = 1.0 (no se admiten fondos transparentes).',
        ar: 'TIMELINE_BACKGROUND_UNSUPPORTED: يجب أن تكون قيم RGB محدودة ضمن 0.0–1.0 مع ثبات ألفا a = 1.0 (الخلفيات الشفافة غير مدعومة).',
      );

  String bgValidationOpaqueOnly() => _pick(
        zh: 'TIMELINE_BACKGROUND_UNSUPPORTED：仅允许不透明 RGB（0.0–1.0）与固定 a = 1.0。',
        en: 'TIMELINE_BACKGROUND_UNSUPPORTED: only opaque RGB (0.0–1.0) with fixed a = 1.0 is allowed.',
        ja: 'TIMELINE_BACKGROUND_UNSUPPORTED：不透明 RGB（0.0–1.0）と固定 a = 1.0 のみ許可されます。',
        es: 'TIMELINE_BACKGROUND_UNSUPPORTED: solo se permite RGB opaco (0.0–1.0) con a = 1.0 fijo.',
        ar: 'TIMELINE_BACKGROUND_UNSUPPORTED: يُسمح فقط بقيم RGB المعتمة (0.0–1.0) مع a = 1.0 ثابت.',
      );

  String bgFooterHonesty() => _pick(
        zh: '固定不透明通道 a = 1.0，变更走 SetSequenceBackgroundRgba 可逆命令栈（支持撤销/重做），绝不放行透明背景。',
        en: 'Fixed opaque alpha a = 1.0; edits run through reversible SetSequenceBackgroundRgba commands (Undo/Redo supported) and never admit transparent backgrounds.',
        ja: '不透明チャンネル a = 1.0 固定。変更は可逆な SetSequenceBackgroundRgba コマンド履歴（元に戻す/やり直し対応）を経由し、透過背景は許可しません。',
        es: 'Canal opaco fijo a = 1.0; los cambios usan comandos reversibles SetSequenceBackgroundRgba (Deshacer/Rehacer) y nunca admiten fondo transparente.',
        ar: 'قناة ألفا معتمة ثابتة a = 1.0؛ تمر التعديلات عبر أوامر SetSequenceBackgroundRgba القابلة للتراجع/الإعادة ولا تسمح أبداً بخلفية شفافة.',
      );

  // =========================================================================
  // 4. Panel Edit Session Bar
  // =========================================================================

  String _localizeKnownPanelName(String label) {
    if (locale == StudioUiLocale.zhHans) return label;
    return switch (label) {
      '滤镜' => _pick(zh: label, en: 'Filter', ja: 'フィルター', es: 'Filtro', ar: 'الفلتر'),
      '调色' => _pick(zh: label, en: 'Color', ja: 'カラー', es: 'Color', ar: 'الألوان'),
      '音频' => _pick(zh: label, en: 'Audio', ja: 'オーディオ', es: 'Audio', ar: 'الصوت'),
      '变速' => _pick(zh: label, en: 'Speed', ja: '速度', es: 'Velocidad', ar: 'السرعة'),
      '转场' => _pick(zh: label, en: 'Transition', ja: 'トランジション', es: 'Transición', ar: 'الانتقال'),
      '蒙版' => _pick(zh: label, en: 'Mask', ja: 'マスク', es: 'Máscara', ar: 'القناع'),
      '字幕' => _pick(zh: label, en: 'Captions', ja: '字幕', es: 'Subtítulos', ar: 'الترجمة'),
      '动画' => _pick(zh: label, en: 'Animation', ja: 'アニメーション', es: 'Animación', ar: 'الحركة'),
      '特效' => _pick(zh: label, en: 'Effects', ja: 'エフェクト', es: 'Efectos', ar: 'المؤثرات'),
      '关键帧' => _pick(zh: label, en: 'Keyframes', ja: 'キーフレーム', es: 'Fotogramas clave', ar: 'الإطارات المفتاحية'),
      '基础' => _pick(zh: label, en: 'Basic', ja: '基本', es: 'Básico', ar: 'أساسي'),
      '抠像' => _pick(zh: label, en: 'Cutout', ja: '切り抜き', es: 'Recorte', ar: 'العزل'),
      '贴纸' => _pick(zh: label, en: 'Stickers', ja: 'ステッカー', es: 'Stickers', ar: 'الملصقات'),
      _ => label,
    };
  }

  String panelDisplayLabel(String label) {
    if (label.isEmpty) {
      return _pick(
        zh: '面板编辑',
        en: 'Panel Edit',
        ja: 'パネル編集',
        es: 'Edición de panel',
        ar: 'تحرير اللوحة',
      );
    }
    final name = _localizeKnownPanelName(label);
    return _pick(
      zh: '$label面板',
      en: '$name Panel',
      ja: '$nameパネル',
      es: 'Panel de $name',
      ar: 'لوحة $name',
    );
  }

  String panelStatusPendingTab(String pendingTabLabel) => _pick(
        zh: '切换至「$pendingTabLabel」前请先应用或取消当前修改',
        en: 'Apply or cancel current changes before switching to "$pendingTabLabel"',
        ja: '「$pendingTabLabel」に切り替える前に現在の変更を適用またはキャンセルしてください',
        es: 'Aplica o cancela los cambios actuales antes de cambiar a "$pendingTabLabel"',
        ar: 'قم بتطبيق أو إلغاء التغييرات الحالية قبل التبديل إلى "$pendingTabLabel"',
      );

  String panelStatusUnapplied(String displayLabel, int opCount) => _pick(
        zh: '$displayLabel · 未应用修改（$opCount 项预览）',
        en: '$displayLabel · Unapplied changes ($opCount previewed)',
        ja: '$displayLabel · 未適用の変更（$opCount 件プレビュー）',
        es: '$displayLabel · Cambios sin aplicar ($opCount en vista previa)',
        ar: '$displayLabel · تغييرات غير مطبقة ($opCount للمعاينة)',
      );

  String panelStatusLivePreview(String displayLabel) => _pick(
        zh: '$displayLabel · 实时预览中',
        en: '$displayLabel · Live preview',
        ja: '$displayLabel · リアルタイムプレビュー中',
        es: '$displayLabel · Vista previa en vivo',
        ar: '$displayLabel · معاينة مباشرة',
      );

  String panelUndoButton() => _pick(
        zh: '↶ 撤回',
        en: '↶ Undo',
        ja: '↶ 元に戻す',
        es: '↶ Deshacer',
        ar: '↶ تراجع',
      );

  String panelUndoSemantics(String displayLabel, int depth) => _pick(
        zh: '撤回$displayLabel内上一步修改（剩余 $depth 步）',
        en: 'Undo last change in $displayLabel ($depth remaining)',
        ja: '$displayLabelの直前の変更を元に戻す（残り $depth 回）',
        es: 'Deshacer último cambio en $displayLabel ($depth restantes)',
        ar: 'تراجع عن آخر تعديل في $displayLabel (متبقي $depth)',
      );

  String panelRedoButton() => _pick(
        zh: '↷ 重做',
        en: '↷ Redo',
        ja: '↷ やり直し',
        es: '↷ Rehacer',
        ar: '↷ إعادة',
      );

  String panelRedoSemantics(String displayLabel, int depth) => _pick(
        zh: '重做$displayLabel内上一步修改（剩余 $depth 步）',
        en: 'Redo last change in $displayLabel ($depth remaining)',
        ja: '$displayLabelの直前の変更をやり直す（残り $depth 回）',
        es: 'Rehacer último cambio en $displayLabel ($depth restantes)',
        ar: 'إعادة آخر تعديل في $displayLabel (متبقي $depth)',
      );

  String panelCancelButton() => _pick(
        zh: '✕ 取消',
        en: '✕ Cancel',
        ja: '✕ キャンセル',
        es: '✕ Cancelar',
        ar: '✕ إلغاء',
      );

  String panelCancelSemantics(String displayLabel) => _pick(
        zh: '取消$displayLabel修改',
        en: 'Cancel $displayLabel changes',
        ja: '$displayLabelの変更をキャンセル',
        es: 'Cancelar cambios de $displayLabel',
        ar: 'إلغاء تغييرات $displayLabel',
      );

  String panelApplyButton() => _pick(
        zh: '✓ 应用',
        en: '✓ Apply',
        ja: '✓ 適用',
        es: '✓ Aplicar',
        ar: '✓ تطبيق',
      );

  String panelApplySemantics(String displayLabel) => _pick(
        zh: '应用$displayLabel修改',
        en: 'Apply $displayLabel changes',
        ja: '$displayLabelの変更を適用',
        es: 'Aplicar cambios de $displayLabel',
        ar: 'تطبيق تغييرات $displayLabel',
      );
}
