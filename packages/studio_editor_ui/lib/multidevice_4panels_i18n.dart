/// 5-locale + Arabic RTL string catalog for Slice X52:
/// - `compute_schedule_status_card.dart`
/// - `collab_edit_panel.dart`
/// - `web_responsive_status_banner.dart`
/// - `touch_trim_preview_overlay.dart`
///
/// Pure Flutter/Dart, Web `--minify` safe (reads [WorkbenchLocaleScope.maybeOf]
/// directly; pure Flutter UI helper without platform-specific imports,
/// pure material_ui, deterministic with zero wall-clock or timer calls).
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/touch_trim_preview_controller.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

final class Multidevice4PanelsI18n {
  const Multidevice4PanelsI18n._(this.locale);

  final StudioUiLocale locale;

  static Multidevice4PanelsI18n of(BuildContext context) {
    final locale =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return forLocale(locale);
  }

  static Multidevice4PanelsI18n forLocale(StudioUiLocale locale) =>
      switch (locale) {
        StudioUiLocale.zhHans => zhHans,
        StudioUiLocale.en => en,
        StudioUiLocale.ja => ja,
        StudioUiLocale.es => es,
        StudioUiLocale.ar => ar,
      };

  static const Multidevice4PanelsI18n zhHans = Multidevice4PanelsI18n._(
    StudioUiLocale.zhHans,
  );
  static const Multidevice4PanelsI18n en = Multidevice4PanelsI18n._(
    StudioUiLocale.en,
  );
  static const Multidevice4PanelsI18n ja = Multidevice4PanelsI18n._(
    StudioUiLocale.ja,
  );
  static const Multidevice4PanelsI18n es = Multidevice4PanelsI18n._(
    StudioUiLocale.es,
  );
  static const Multidevice4PanelsI18n ar = Multidevice4PanelsI18n._(
    StudioUiLocale.ar,
  );

  // Legacy default zh-CN compatibility constants for headless controllers/summaries.
  static const String zhHansComputeSummaryTitle = 'XD10 跨设备算力调度摘要';
  static const String zhHansSyncPathLocalOnly = '仅本机列表，未接网络同步';
  static const String zhHansSyncPathLedgerOnly =
      '已接本机账本；网络推送/补齐需配对后的 peer 桥';
  static const String zhHansSyncPathPushSubscribed =
      '已接订阅推送（优先）；断线后补齐';
  static const String zhHansSyncPathPushCatchUp = '已接推送/补齐同步路径';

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

  // --- ComputeScheduleStatusCard ---

  String get computeCardTitle => _pick(
    zh: 'XD10 跨设备算力调度（只读）',
    en: 'XD10 Cross-Device Compute Schedule (Read-only)',
    ja: 'XD10 クロスデバイス計算スケジューリング（読み取り専用）',
    es: 'Planificación de cómputo multidispositivo XD10 (solo lectura)',
    ar: 'جدولة الحوسبة عبر الأجهزة XD10 (للقراءة فقط)',
  );

  String computeRoleLabel(ComputeSessionRole role) => switch (role) {
    ComputeSessionRole.coordinator => _pick(
      zh: '协调端 (coordinator)',
      en: 'Coordinator (coordinator)',
      ja: 'コーディネーター (coordinator)',
      es: 'Coordinador (coordinator)',
      ar: 'المنسّق (coordinator)',
    ),
    ComputeSessionRole.worker => _pick(
      zh: '工作端 (worker)',
      en: 'Worker (worker)',
      ja: 'ワーカー (worker)',
      es: 'Trabajador (worker)',
      ar: 'عامل (worker)',
    ),
    ComputeSessionRole.standalone => _pick(
      zh: '单机 (standalone)',
      en: 'Standalone (standalone)',
      ja: 'スタンドアロン (standalone)',
      es: 'Independiente (standalone)',
      ar: 'مستقل (standalone)',
    ),
  };

  String get computeStatusAlert => _pick(
    zh: '调度状态：实时告警',
    en: 'Schedule status: Live alert',
    ja: 'スケジュール状態：リアルタイム警告',
    es: 'Estado de planificación: Alerta en vivo',
    ar: 'حالة الجدولة: تنبيه مباشر',
  );

  String get computeStatusComputing => _pick(
    zh: '调度状态：跨端计算中',
    en: 'Schedule status: Cross-device computing',
    ja: 'スケジュール状態：クロスデバイス計算中',
    es: 'Estado de planificación: Cómputo multidispositivo activo',
    ar: 'حالة الجدولة: حوسبة عبر الأجهزة قيد التشغيل',
  );

  String get computeStatusReady => _pick(
    zh: '调度状态：协同就绪',
    en: 'Schedule status: Peer offload ready',
    ja: 'スケジュール状態：協調準備完了',
    es: 'Estado de planificación: Listo para colaboración',
    ar: 'حالة الجدولة: جاهز للتعاون عبر الأجهزة',
  );

  String get computeStatusFallback => _pick(
    zh: '调度状态：本机回退',
    en: 'Schedule status: Local fallback',
    ja: 'スケジュール状態：ローカルフォールバック',
    es: 'Estado de planificación: Respaldo local',
    ar: 'حالة الجدولة: رجوع محلي',
  );

  String get computeStatusStandby => _pick(
    zh: '调度状态：单机待命',
    en: 'Schedule status: Standalone standby',
    ja: 'スケジュール状態：スタンドアロン待機',
    es: 'Estado de planificación: En espera local',
    ar: 'حالة الجدولة: استعداد محلي',
  );

  String computeExecutionModeLabel(bool isOffload) => isOffload
      ? _pick(
          zh: 'peerOffload · 跨设备协同分担',
          en: 'peerOffload · Cross-device offload',
          ja: 'peerOffload · クロスデバイス協調分散',
          es: 'peerOffload · Descarga multidispositivo',
          ar: 'peerOffload · توزيع الحوسبة عبر الأجهزة',
        )
      : _pick(
          zh: 'localFallback · 本机回退执行',
          en: 'localFallback · Local fallback execution',
          ja: 'localFallback · ローカルフォールバック実行',
          es: 'localFallback · Ejecución de respaldo local',
          ar: 'localFallback · تنفيذ محلي احتياطي',
        );

  String get computeSessionLabel => _pick(
    zh: '会话:',
    en: 'Session:',
    ja: 'セッション:',
    es: 'Sesión:',
    ar: 'الجلسة:',
  );

  String computeMetaSummary({
    required ComputeSessionRole role,
    required int connectedPeerCount,
    required int availableRemoteWorkerCount,
  }) => _pick(
    zh:
        '角色: ${computeRoleLabel(role)} · 已连节点: $connectedPeerCount · 可用远端工作节点: $availableRemoteWorkerCount',
    en:
        'Role: ${computeRoleLabel(role)} · Connected peers: $connectedPeerCount · Remote workers ready: $availableRemoteWorkerCount',
    ja:
        '役割: ${computeRoleLabel(role)} · 接続ノード: $connectedPeerCount · 利用可能リモートワーカー: $availableRemoteWorkerCount',
    es:
        'Rol: ${computeRoleLabel(role)} · Nodos conectados: $connectedPeerCount · Trabajadores remotos disponibles: $availableRemoteWorkerCount',
    ar:
        'الدور: ${computeRoleLabel(role)} · العقد المتصلة: $connectedPeerCount · العقد العاملة البعيدة المتاحة: $availableRemoteWorkerCount',
  );

  String computeQueued(int count) => _pick(
    zh: '排队: $count',
    en: 'Queued: $count',
    ja: '待機中: $count',
    es: 'En cola: $count',
    ar: 'في الانتظار: $count',
  );

  String computeRunning(int count) => _pick(
    zh: '运行中: $count',
    en: 'Running: $count',
    ja: '実行中: $count',
    es: 'En ejecución: $count',
    ar: 'قيد التشغيل: $count',
  );

  String computeCompleted(int count) => _pick(
    zh: '已完成: $count',
    en: 'Completed: $count',
    ja: '完了: $count',
    es: 'Completados: $count',
    ar: 'مكتمل: $count',
  );

  String computeCancelled(int count) => _pick(
    zh: '已取消: $count',
    en: 'Cancelled: $count',
    ja: 'キャンセル済み: $count',
    es: 'Cancelados: $count',
    ar: 'ملغى: $count',
  );

  String computeTotal(int count) => _pick(
    zh: '总计: $count',
    en: 'Total: $count',
    ja: '合計: $count',
    es: 'Total: $count',
    ar: 'الإجمالي: $count',
  );

  String get computeManualRefresh => _pick(
    zh: '手动刷新',
    en: 'Manual refresh',
    ja: '手動更新',
    es: 'Actualizar manualmente',
    ar: 'تحديث يدوي',
  );

  String get computeCopySummary => _pick(
    zh: '复制调度摘要',
    en: 'Copy schedule summary',
    ja: 'スケジュール概要をコピー',
    es: 'Copiar resumen de planificación',
    ar: 'نسخ ملخص الجدولة',
  );

  String get computeCopiedBadge => _pick(
    zh: '已复制摘要',
    en: 'Summary copied',
    ja: '概要をコピーしました',
    es: 'Resumen copiado',
    ar: 'تم نسخ الملخص',
  );

  String computeFallbackReason(String reason) => _pick(
    zh: '回退原因: $reason',
    en: 'Fallback reason: $reason',
    ja: 'フォールバック理由: $reason',
    es: 'Motivo de respaldo: $reason',
    ar: 'سبب الرجوع المحلي: $reason',
  );

  String computeActiveAlert({
    required int rejectedCount,
    required String? errorCode,
    required String? errorMessage,
  }) {
    final suffix = (errorMessage != null && errorMessage.isNotEmpty)
        ? ' · $errorMessage'
        : '';
    return _pick(
      zh:
          '已隔离非法/越权实时事件（累计拦截 $rejectedCount 次，直连 RTC 仍按策略关闭）：$errorCode$suffix',
      en:
          'Isolated invalid/unauthorized live event (blocked $rejectedCount times; direct RTC remains disabled by policy): $errorCode$suffix',
      ja:
          '不正/権限外のリアルタイムイベントを隔離しました（累計 $rejectedCount 回ブロック、直接 RTC はポリシーにより無効のまま）：$errorCode$suffix',
      es:
          'Evento en vivo inválido o no autorizado aislado ($rejectedCount bloqueos acumulados; RTC directo sigue desactivado por política): $errorCode$suffix',
      ar:
          'تم عزل حدث مباشر غير صالح أو غير مصرّح به (إجمالي الحظر $rejectedCount مرة؛ يظل RTC المباشر معطلاً وفق السياسة): $errorCode$suffix',
    );
  }

  String computeIsolatedSummary(int rejectedCount) => _pick(
    zh:
        '累计已隔离非法/越权实时事件 $rejectedCount 次（上次有效调度快照已受保护，直连 RTC 仍按策略关闭）。',
    en:
        'Isolated $rejectedCount invalid/unauthorized live events (last valid schedule snapshot preserved; direct RTC remains disabled by policy).',
    ja:
        '不正/権限外のリアルタイムイベントを累計 $rejectedCount 回隔離しました（直近の有効スナップショットは保護され、直接 RTC はポリシーにより無効のままです）。',
    es:
        'Se aislaron $rejectedCount eventos en vivo inválidos o no autorizados (se conservó la última instantánea válida; RTC directo sigue desactivado por política).',
    ar:
        'تم عزل $rejectedCount حدثاً مباشراً غير صالح أو غير مصرّح به (تم الحفاظ على آخر لقطة جدولة صالحة؛ ويظل RTC المباشر معطلاً وفق السياسة).',
  );

  String get computeClearAlert => _pick(
    zh: '清除提示',
    en: 'Clear notice',
    ja: '通知をクリア',
    es: 'Limpiar aviso',
    ar: 'مسح التنبيه',
  );

  String computeDirectRtcPolicyNotice(String reason) => _pick(
    zh:
        'directRtcAvailable: false · 托管网络策略下直连 RTC 不可用，不提供直连重试或绕过。($reason)',
    en:
        'directRtcAvailable: false · Direct RTC is unavailable under hosted network policy; no direct retry or bypass is provided. ($reason)',
    ja:
        'directRtcAvailable: false · マネージドネットワークポリシーにより直接 RTC は利用できず、直接リトライやバイパスは提供しません。($reason)',
    es:
        'directRtcAvailable: false · RTC directo no está disponible bajo la política de red administrada; no se ofrece reintento directo ni omisión. ($reason)',
    ar:
        'directRtcAvailable: false · اتصال RTC المباشر غير متاح بموجب سياسة الشبكة المُدارة، ولا تتوفر إعادة محاولة مباشرة أو تجاوز. ($reason)',
  );

  // --- CollabEditPanel ---

  String collabStatusConflicts(int count) => _pick(
    zh: '有冲突 $count',
    en: '$count conflict(s)',
    ja: '競合 $count 件',
    es: '$count conflicto(s)',
    ar: '$count تعارض',
  );

  String get collabStatusHoldsLease => _pick(
    zh: '持有写租约',
    en: 'Holds writer lease',
    ja: '書き込みリース保持中',
    es: 'Con concesión de escritura',
    ar: 'يحمل إيجار الكتابة',
  );

  String get collabStatusReadOnly => _pick(
    zh: '只读待租约',
    en: 'Read-only (awaiting lease)',
    ja: '読み取り専用（リース待機）',
    es: 'Solo lectura (sin concesión)',
    ar: 'للقراءة فقط (بانتظار الإيجار)',
  );

  String get collabFilterAll => _pick(
    zh: '全部',
    en: 'All',
    ja: 'すべて',
    es: 'Todo',
    ar: 'الكل',
  );

  String collabFilterConflicts(int count) => _pick(
    zh: '冲突($count)',
    en: 'Conflicts ($count)',
    ja: '競合($count)',
    es: 'Conflictos ($count)',
    ar: 'التعارضات ($count)',
  );

  String get collabFilterSync => _pick(
    zh: '状态与同步',
    en: 'Status & sync',
    ja: '状態と同期',
    es: 'Estado y sincronización',
    ar: 'الحالة والمزامنة',
  );

  String get collabCopySummary => _pick(
    zh: '复制协作摘要',
    en: 'Copy collab summary',
    ja: '共同編集概要をコピー',
    es: 'Copiar resumen colaborativo',
    ar: 'نسخ ملخص التعاون',
  );

  String get collabCopiedBadge => _pick(
    zh: '已复制协作摘要',
    en: 'Collab summary copied',
    ja: '共同編集概要をコピーしました',
    es: 'Resumen colaborativo copiado',
    ar: 'تم نسخ ملخص التعاون',
  );

  String collabPersistedLabel(bool persisted) => persisted
      ? _pick(
          zh: '协作账本已落盘（sidecar）',
          en: 'Collab ledger persisted (sidecar)',
          ja: '共同編集台帳は保存済み（sidecar）',
          es: 'Registro colaborativo guardado (sidecar)',
          ar: 'سجل التعاون محفوظ على القرص (sidecar)',
        )
      : _pick(
          zh: '尚未持久（内存）',
          en: 'Not persisted yet (in-memory)',
          ja: '未永続化（メモリ内）',
          es: 'Aún no persistido (en memoria)',
          ar: 'غير محفوظ بعد (في الذاكرة)',
        );

  String collabPortBindingLabel(bool usingMemoryPort) => usingMemoryPort
      ? _pick(
          zh: '当前绑定空工程夹具；工作区打开后应改绑当前工程',
          en: 'Bound to empty fixture port; rebind to active project when workspace opens',
          ja: '空プロジェクト治具にバインド中；ワークスペース起動後に実プロジェクトへ切替',
          es: 'Vinculado a puerto vacío de prueba; vincular al proyecto activo al abrir el espacio',
          ar: 'مرتبط بمنفذ مشروع فارغ مؤقت؛ أعد الربط بالمشروع النشط عند فتح مساحة العمل',
        )
      : _pick(
          zh: '已绑定当前工程端口',
          en: 'Bound to active project port',
          ja: '現在のプロジェクトポートにバインド済み',
          es: 'Vinculado al puerto del proyecto activo',
          ar: 'مرتبط بمنفذ المشروع النشط',
        );

  String get collabTruncatedTitle => _pick(
    zh: '截断历史的快照',
    en: 'Truncated history snapshot',
    ja: '履歴切り詰めスナップショット',
    es: 'Instantánea de historial truncado',
    ar: 'لقطة سجل مقتطع',
  );

  String collabTruncatedBody(bool hasSnapshot) => hasSnapshot
      ? _pick(
          zh: '这是截断前的协作状态，不是已应用的编辑。',
          en: 'This is the pre-truncation collab state, not an applied edit.',
          ja: 'これは切り詰め前の共同編集状態であり、適用済みの編集ではありません。',
          es: 'Este es el estado colaborativo previo al truncado, no una edición aplicada.',
          ar: 'هذه حالة التعاون قبل الاقتطاع وليست تعديلاً مطبّقاً.',
        )
      : _pick(
          zh: '正文尚未取回。这不是已应用的编辑。',
          en: 'Payload not fetched yet. This is not an applied edit.',
          ja: '本文はまだ取得されていません。適用済みの編集ではありません。',
          es: 'El contenido aún no se ha recuperado. No es una edición aplicada.',
          ar: 'لم يتم جلب المحتوى بعد. هذا ليس تعديلاً مطبّقاً.',
        );

  String get collabSyncPathTitle => _pick(
    zh: '同步路径',
    en: 'Sync path',
    ja: '同期パス',
    es: 'Ruta de sincronización',
    ar: 'مسار المزامنة',
  );

  String localizeSyncPathLabel(String raw) {
    if (locale == StudioUiLocale.zhHans) return raw;
    if (raw == zhHansSyncPathLocalOnly) {
      return _pick(
        zh: zhHansSyncPathLocalOnly,
        en: 'Local list only; network sync not connected',
        ja: 'ローカル一覧のみ（ネットワーク同期未接続）',
        es: 'Solo lista local; sincronización de red sin conectar',
        ar: 'قائمة محلية فقط؛ مزامنة الشبكة غير متصلة',
      );
    }
    if (raw == zhHansSyncPathLedgerOnly) {
      return _pick(
        zh: zhHansSyncPathLedgerOnly,
        en: 'Local ledger connected; push/catch-up requires paired peer bridge',
        ja: 'ローカル台帳接続済み；プッシュ/補完にはペアリング済み peer ブリッジが必要',
        es: 'Registro local conectado; envío/actualización requiere puente peer emparejado',
        ar: 'السجل المحلي متصل؛ يتطلب الدفع/الاستدراك جسراً مقترناً بين الأجهزة',
      );
    }
    if (raw == zhHansSyncPathPushSubscribed) {
      return _pick(
        zh: zhHansSyncPathPushSubscribed,
        en: 'Subscribed push connected (primary); catch-up on reconnect',
        ja: '購読プッシュ接続済み（優先）；切断後に補完',
        es: 'Push suscrito conectado (principal); recuperación al reconectar',
        ar: 'دفع الاشتراك متصل (أساسي)؛ استدراك بعد إعادة الاتصال',
      );
    }
    if (raw == zhHansSyncPathPushCatchUp) {
      return _pick(
        zh: zhHansSyncPathPushCatchUp,
        en: 'Push/catch-up sync path connected',
        ja: 'プッシュ/補完同期パス接続済み',
        es: 'Ruta de sincronización push/recuperación conectada',
        ar: 'مسار مزامنة الدفع/الاستدراك متصل',
      );
    }
    return raw;
  }

  String get collabSubmitLocalTitle => _pick(
    zh: '提交本机提案',
    en: 'Submit local proposal',
    ja: 'ローカル提案を送信',
    es: 'Enviar propuesta local',
    ar: 'إرسال مقترح محلي',
  );

  String get collabSubmitButton => _pick(
    zh: '提交',
    en: 'Submit',
    ja: '送信',
    es: 'Enviar',
    ar: 'إرسال',
  );

  String collabRemoteInboxTitle(int count) => _pick(
    zh: '待接收远端提案: $count',
    en: 'Pending remote proposals: $count',
    ja: '受信待ちリモート提案: $count',
    es: 'Propuestas remotas pendientes: $count',
    ar: 'المقترحات البعيدة المعلّقة: $count',
  );

  String get collabReceiveButton => _pick(
    zh: '接收',
    en: 'Receive',
    ja: '受信',
    es: 'Recibir',
    ar: 'استلام',
  );

  String get collabNoConflictsHint => _pick(
    zh: '当前无待解决冲突，可切换「全部」或「状态与同步」查看会话状态。',
    en: 'No pending conflicts. Switch to "All" or "Status & sync" to inspect session state.',
    ja: '未解決の競合はありません。「すべて」または「状態と同期」でセッション状態を確認できます。',
    es: 'No hay conflictos pendientes. Cambia a "Todo" o "Estado y sincronización" para ver la sesión.',
    ar: 'لا توجد تعارضات معلّقة حالياً. انتقل إلى "الكل" أو "الحالة والمزامنة" لعرض حالة الجلسة.',
  );

  // --- WebResponsiveStatusBanner ---

  String webPlatformLabel(StudioPlatformUxProfile profile) {
    if (locale == StudioUiLocale.zhHans) return profile.platformDisplayLabel;
    return switch (profile.kind) {
      StudioPlatformUxKind.webDesktop => _pick(
        zh: 'Web 桌面',
        en: 'Web Desktop',
        ja: 'Web デスクトップ',
        es: 'Web Escritorio',
        ar: 'ويب سطح المكتب',
      ),
      StudioPlatformUxKind.mobileCompact => _pick(
        zh: '移动触控',
        en: 'Mobile Touch',
        ja: 'モバイルタッチ',
        es: 'Móvil táctil',
        ar: 'لمس الجوال',
      ),
      StudioPlatformUxKind.macOSDesktop => 'macOS',
      StudioPlatformUxKind.windowsDesktop => 'Windows',
      StudioPlatformUxKind.linuxDesktop => 'Linux',
    };
  }

  String webDraftStorageText(StudioPlatformUxProfile profile) {
    if (locale == StudioUiLocale.zhHans) {
      return '存储：${profile.draftStorageLabel}';
    }
    final isBrowser = profile.showWebBrowserDraftBanner;
    return isBrowser
        ? _pick(
            zh: '存储：${profile.draftStorageLabel}',
            en: 'Storage: Browser drafts (IndexedDB)',
            ja: '保存先：ブラウザ下書き（IndexedDB）',
            es: 'Almacenamiento: Borradores del navegador (IndexedDB)',
            ar: 'التخزين: مسودات المتصفح (IndexedDB)',
          )
        : _pick(
            zh: '存储：${profile.draftStorageLabel}',
            en: 'Storage: Local draft directory',
            ja: '保存先：ローカル下書きディレクトリ',
            es: 'Almacenamiento: Directorio local de borradores',
            ar: 'التخزين: مجلد المسودات المحلي',
          );
  }

  String webBreakpointName(WorkbenchLayoutWidth layout) => switch (layout) {
    WorkbenchLayoutWidth.wide => _pick(
      zh: '宽屏视口',
      en: 'Wide viewport',
      ja: 'ワイドビューポート',
      es: 'Ventana ancha',
      ar: 'عرض عريض',
    ),
    WorkbenchLayoutWidth.medium => _pick(
      zh: '中等视口',
      en: 'Medium viewport',
      ja: '中幅ビューポート',
      es: 'Ventana media',
      ar: 'عرض متوسط',
    ),
    WorkbenchLayoutWidth.narrow => _pick(
      zh: '窄屏视口',
      en: 'Narrow viewport',
      ja: '狭幅ビューポート',
      es: 'Ventana estrecha',
      ar: 'عرض ضيق',
    ),
    WorkbenchLayoutWidth.compact => _pick(
      zh: '紧凑视口',
      en: 'Compact viewport',
      ja: 'コンパクトビューポート',
      es: 'Ventana compacta',
      ar: 'عرض مضغوط',
    ),
  };

  String webBreakpointRangeToken(WorkbenchLayoutWidth layout) =>
      switch (layout) {
        WorkbenchLayoutWidth.wide => '>=1280',
        WorkbenchLayoutWidth.medium => '960-1279',
        WorkbenchLayoutWidth.narrow => '720-959',
        WorkbenchLayoutWidth.compact => '<720',
      };

  String webToggleDetails(bool expanded) => expanded
      ? _pick(
          zh: '收起说明',
          en: 'Hide details',
          ja: '説明を閉じる',
          es: 'Ocultar detalles',
          ar: 'إخفاء التفاصيل',
        )
      : _pick(
          zh: '展开说明',
          en: 'Show details',
          ja: '説明を展開',
          es: 'Mostrar detalles',
          ar: 'عرض التفاصيل',
        );

  List<String> get webHonestyChips => <String>[
    _pick(
      zh: '直接 RTC 不可用（托管网络策略）',
      en: 'Direct RTC unavailable (hosted network policy)',
      ja: '直接 RTC 利用不可（マネージドネットワークポリシー）',
      es: 'RTC directo no disponible (política de red administrada)',
      ar: 'اتصال RTC المباشر غير متاح (سياسة الشبكة المُدارة)',
    ),
    _pick(
      zh: '仅限云端 Linux 本机验证',
      en: 'Cloud Linux local verification only',
      ja: 'クラウド Linux ローカル検証のみ',
      es: 'Solo verificación local en Linux en la nube',
      ar: 'التحقق المحلي على لينكس السحابي فقط',
    ),
    _pick(
      zh: '未完成六端真机验收',
      en: 'Six-platform physical device verification not completed',
      ja: '6 プラットフォーム実機検証未完了',
      es: 'Verificación en dispositivos físicos de 6 plataformas pendiente',
      ar: 'لم يكتمل التحقق على الأجهزة الفعلية للمنصات الست',
    ),
    _pick(
      zh: 'Web 端仅使用浏览器 IndexedDB 草稿，不含本机目录与硬件编解码',
      en: 'Web uses browser IndexedDB drafts only; no local directory or hardware codecs',
      ja: 'Web 版はブラウザ IndexedDB 下書きのみ使用（ローカルディレクトリ・ハードウェアコーデック非対応）',
      es: 'La versión Web solo usa borradores IndexedDB del navegador; sin directorio local ni códecs de hardware',
      ar: 'تستخدم نسخة الويب مسودات IndexedDB في المتصفح فقط دون مجلد محلي أو ترميز عتادي',
    ),
  ];

  // --- TouchTrimPreviewOverlay ---

  String touchTrimModeLabel(TouchTrimMode mode) => switch (mode) {
    TouchTrimMode.slip => _pick(
      zh: 'Slip 滑移',
      en: 'Slip',
      ja: 'Slip スリップ',
      es: 'Slip (deslizar contenido)',
      ar: 'Slip (إزاحة المحتوى)',
    ),
    TouchTrimMode.roll => _pick(
      zh: 'Roll 滚动',
      en: 'Roll',
      ja: 'Roll ロール',
      es: 'Roll (rodar corte)',
      ar: 'Roll (تدوير القطع)',
    ),
    TouchTrimMode.slide => _pick(
      zh: 'Slide 滑动',
      en: 'Slide',
      ja: 'Slide スライド',
      es: 'Slide (deslizar clip)',
      ar: 'Slide (سحب المقطع)',
    ),
  };

  String touchTrimRefusalHint(String code) => switch (code) {
    'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE' => _pick(
      zh: '变速曲线片段需恒定速率方可修剪',
      en: 'Speed-curve clips require a constant rate before trimming',
      ja: '速度カーブクリップは一定速度でないとトリムできません',
      es: 'Los clips con curva de velocidad requieren tasa constante para recortar',
      ar: 'تتطلب مقاطع منحنى السرعة معدلاً ثابتاً قبل القص',
    ),
    'GESTURE_IN_PROGRESS' => _pick(
      zh: '当前有其他触控手势进行中，已取消/阻止修剪',
      en: 'Another touch gesture is in progress; trim cancelled/blocked',
      ja: '別のタッチジェスチャーが進行中のためトリムを中止しました',
      es: 'Hay otro gesto táctil en curso; recorte cancelado o bloqueado',
      ar: 'هناك إيماءة لمس أخرى قيد التنفيذ؛ تم إلغاء أو منع القص',
    ),
    'TRACK_LOCKED' => _pick(
      zh: '目标轨道已锁定，无法修剪',
      en: 'Target track is locked and cannot be trimmed',
      ja: '対象トラックがロックされているためトリムできません',
      es: 'La pista de destino está bloqueada y no se puede recortar',
      ar: 'المسار المستهدف مقفل ولا يمكن قصّه',
    ),
    'FIELD_LOCKED' => _pick(
      zh: '目标字段已锁定，无法修剪',
      en: 'Target field is locked and cannot be trimmed',
      ja: '対象フィールドがロックされているためトリムできません',
      es: 'El campo de destino está bloqueado y no se puede recortar',
      ar: 'الحقل المستهدف مقفل ولا يمكن قصّه',
    ),
    'NOT_ADJACENT' => _pick(
      zh: '相邻片段未紧邻，无法执行该修剪',
      en: 'Adjacent clips are not contiguous for this trim',
      ja: '隣接クリップが連続していないためこのトリムを実行できません',
      es: 'Los clips adyacentes no son contiguos para este recorte',
      ar: 'المقاطع المجاورة غير متلاصقة لتنفيذ هذا القص',
    ),
    'INVALID_TRIM_TARGET' => _pick(
      zh: '修剪目标参数不完整',
      en: 'Trim target parameters are incomplete',
      ja: 'トリム対象パラメータが不完全です',
      es: 'Los parámetros del objetivo de recorte están incompletos',
      ar: 'معاملات هدف القص غير مكتملة',
    ),
    _ => _pick(
      zh: '当前修剪操作被拒绝',
      en: 'Trim operation was refused',
      ja: '現在のトリム操作は拒否されました',
      es: 'La operación de recorte fue rechazada',
      ar: 'تم رفض عملية القص الحالية',
    ),
  };

  String touchTrimStatusText({
    required bool isPreviewing,
    required bool isLegal,
  }) => isPreviewing
      ? (isLegal
            ? _pick(
                zh: '预览合法',
                en: 'Preview valid',
                ja: 'プレビュー有効',
                es: 'Vista previa válida',
                ar: 'معاينة صالحة',
              )
            : _pick(
                zh: '预览受阻',
                en: 'Preview blocked',
                ja: 'プレビュー不可',
                es: 'Vista previa bloqueada',
                ar: 'معاينة محظورة',
              ))
      : _pick(
          zh: '操作已拒',
          en: 'Action refused',
          ja: '操作拒否',
          es: 'Acción rechazada',
          ar: 'تم رفض الإجراء',
        );

  String touchTrimLegalFlag(bool isLegal) => isLegal
      ? _pick(zh: '合法', en: 'Valid', ja: '有効', es: 'Válido', ar: 'صالح')
      : _pick(zh: '受阻', en: 'Blocked', ja: '不可', es: 'Bloqueado', ar: 'محظور');

  String get touchTrimDeltaPrefix => _pick(
    zh: '位移',
    en: 'Delta',
    ja: '移動量',
    es: 'Desplazamiento',
    ar: 'الإزاحة',
  );

  String touchTrimOutOfSync(String badge) => _pick(
    zh: '失步 $badge',
    en: 'Out of sync $badge',
    ja: '同期ずれ $badge',
    es: 'Desfase $badge',
    ar: 'خارج التزامن $badge',
  );

  String get touchTrimApply => _pick(
    zh: '应用修剪',
    en: 'Apply trim',
    ja: 'トリムを適用',
    es: 'Aplicar recorte',
    ar: 'تطبيق القص',
  );

  String touchTrimDismiss(bool isPreviewing) => isPreviewing
      ? _pick(zh: '取消', en: 'Cancel', ja: 'キャンセル', es: 'Cancelar', ar: 'إلغاء')
      : _pick(zh: '关闭', en: 'Close', ja: '閉じる', es: 'Cerrar', ar: 'إغلاق');
}
