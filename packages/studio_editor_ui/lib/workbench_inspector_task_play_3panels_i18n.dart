/// 5-locale (`zh-CN` / `en` / `ja` / `es` / `ar`) copy table for Slice M63:
/// - `inspector_basic_color_mix_controls.dart`
/// - `play_presentation_host.dart`
///
/// Direct `WorkbenchLocaleScope.maybeOf(context)` reader with zero
/// `runtimeType.toString()` (Dart Web `--minify` safe). Defaults to
/// `StudioUiLocale.zhHans` when no `WorkbenchLocaleScope` ancestor exists.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

final class Workbench3PanelsI18n {
  const Workbench3PanelsI18n._(this.locale);

  final StudioUiLocale locale;

  static const Workbench3PanelsI18n zhHans = Workbench3PanelsI18n._(
    StudioUiLocale.zhHans,
  );

  static Workbench3PanelsI18n of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return Workbench3PanelsI18n._(store?.locale ?? StudioUiLocale.zhHans);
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

  // =========================================================================
  // Inspector: Basic Transform / Crop / Opacity Keyframe / ColorBasic / Master
  // =========================================================================

  String get defaultScale100 => _pick(
    zh: '默认 100%',
    en: 'Default 100%',
    ja: '既定 100%',
    es: 'Predeterminado 100%',
    ar: 'الافتراضي 100%',
  );

  String get noCrop => _pick(
    zh: '无裁剪',
    en: 'No Crop',
    ja: 'クロップなし',
    es: 'Sin recorte',
    ar: 'بلا قص',
  );

  String get crop239 => _pick(
    zh: '2.39:1 裁剪',
    en: '2.39:1 Crop',
    ja: '2.39:1 クロップ',
    es: 'Recorte 2.39:1',
    ar: 'قص 2.39:1',
  );

  String get cropped => _pick(
    zh: '已裁剪',
    en: 'Cropped',
    ja: 'クロップ済み',
    es: 'Recortado',
    ar: 'تم القص',
  );

  String get transformTitle => _pick(
    zh: '画面变换（Transform）',
    en: 'Transform',
    ja: 'トランスフォーム',
    es: 'Transformación',
    ar: 'التحويل',
  );

  String get resetCenter => _pick(
    zh: '重置居中',
    en: 'Reset Center',
    ja: '中央にリセット',
    es: 'Restablecer centro',
    ar: 'إعادة التوسيط',
  );

  String get pip50 => _pick(
    zh: '画中画 50%',
    en: 'PiP 50%',
    ja: 'PiP 50%',
    es: 'PiP 50%',
    ar: 'صورة داخل صورة 50%',
  );

  String get scaleLabel => _pick(
    zh: '缩放',
    en: 'Scale',
    ja: 'スケール',
    es: 'Escala',
    ar: 'المقياس',
  );

  String get rotationLabel => _pick(
    zh: '旋转',
    en: 'Rotation',
    ja: '回転',
    es: 'Rotación',
    ar: 'الدوران',
  );

  String get applyTransform => _pick(
    zh: '应用画面变换',
    en: 'Apply Transform',
    ja: 'トランスフォームを適用',
    es: 'Aplicar transformación',
    ar: 'تطبيق التحويل',
  );

  String get cropTitle => _pick(
    zh: '画面裁剪（仅视频画面）',
    en: 'Video Crop (Picture Only)',
    ja: 'クロップ（映像のみ）',
    es: 'Recorte de vídeo',
    ar: 'قص الفيديو (الصورة فقط)',
  );

  String get cinemaWide239 => _pick(
    zh: '电影宽幅 2.39:1',
    en: 'Cinema 2.39:1',
    ja: 'シネマ 2.39:1',
    es: 'Cine 2.39:1',
    ar: 'سينمائي 2.39:1',
  );

  String get leftEdge => _pick(
    zh: '左边',
    en: 'Left',
    ja: '左',
    es: 'Izquierda',
    ar: 'يسار',
  );

  String get rightEdge => _pick(
    zh: '右边',
    en: 'Right',
    ja: '右',
    es: 'Derecha',
    ar: 'يمين',
  );

  String get applyCrop => _pick(
    zh: '应用画面裁剪',
    en: 'Apply Crop',
    ja: 'クロップを適用',
    es: 'Aplicar recorte',
    ar: 'تطبيق القص',
  );

  String get opacityKeyframeTitle => _pick(
    zh: '不透明度关键帧（Opacity Keyframe）',
    en: 'Opacity Keyframe',
    ja: '不透明度キーフレーム',
    es: 'Fotograma clave de opacidad',
    ar: 'إطار مفتاحي للشفافية',
  );

  String get framePosition => _pick(
    zh: '帧位置',
    en: 'Frame',
    ja: 'フレーム位置',
    es: 'Fotograma',
    ar: 'موضع الإطار',
  );

  String get opacityLabel => _pick(
    zh: '不透明度',
    en: 'Opacity',
    ja: '不透明度',
    es: 'Opacidad',
    ar: 'الشفافية',
  );

  String get addKeyframe => _pick(
    zh: '打关键帧',
    en: 'Add Keyframe',
    ja: 'キーフレームを追加',
    es: 'Añadir clave',
    ar: 'إضافة إطار مفتاحي',
  );

  String get removeKeyframe => _pick(
    zh: '移除关键帧',
    en: 'Remove Keyframe',
    ja: 'キーフレームを削除',
    es: 'Eliminar clave',
    ar: 'إزالة الإطار المفتاحي',
  );

  String get originalClip => _pick(
    zh: '原片',
    en: 'Original',
    ja: 'オリジナル',
    es: 'Original',
    ar: 'الأصلي',
  );

  String adjustedEv(double exposure) {
    final signed = '${exposure >= 0 ? '+' : ''}${exposure.toStringAsFixed(1)}';
    return _pick(
      zh: '已调 $signed EV',
      en: 'Adjusted $signed EV',
      ja: '調整済み $signed EV',
      es: 'Ajustado $signed EV',
      ar: 'معدل $signed EV',
    );
  }

  String get colorBasicTitle => _pick(
    zh: '基础调色（ColorBasic）',
    en: 'Basic Color',
    ja: '基本カラー調整',
    es: 'Color básico',
    ar: 'الألوان الأساسية',
  );

  String get vividCinema => _pick(
    zh: '鲜明电影',
    en: 'Vivid Cinema',
    ja: 'ビビッドシネマ',
    es: 'Cine vívido',
    ar: 'سينمائي حيوي',
  );

  String get exposureLabel => _pick(
    zh: '曝光',
    en: 'Exposure',
    ja: '露出',
    es: 'Exposición',
    ar: 'التعريض',
  );

  String get contrastLabel => _pick(
    zh: '对比度',
    en: 'Contrast',
    ja: 'コントラスト',
    es: 'Contraste',
    ar: 'التباين',
  );

  String get saturationLabel => _pick(
    zh: '饱和度',
    en: 'Saturation',
    ja: '彩度',
    es: 'Saturación',
    ar: 'التشبع',
  );

  String get applyColorBasic => _pick(
    zh: '应用基础调色',
    en: 'Apply Basic Color',
    ja: '基本カラーを適用',
    es: 'Aplicar color básico',
    ar: 'تطبيق الألوان الأساسية',
  );

  String get muted => _pick(
    zh: '已静音',
    en: 'Muted',
    ja: 'ミュート中',
    es: 'Silenciado',
    ar: 'مكتوم',
  );

  String get masterAudioTitle => _pick(
    zh: '主总线音频（Master Audio）',
    en: 'Master Audio',
    ja: 'マスターオーディオ',
    es: 'Audio maestro',
    ar: 'الصوت الرئيسي',
  );

  String get masterGainLabel => _pick(
    zh: '主增益',
    en: 'Master Gain',
    ja: 'マスターゲイン',
    es: 'Ganancia maestra',
    ar: 'الكسب الرئيسي',
  );

  String get masterMuteLabel => _pick(
    zh: '主总线静音',
    en: 'Mute Master Bus',
    ja: 'マスターバスをミュート',
    es: 'Silenciar bus maestro',
    ar: 'كتم الناقل الرئيسي',
  );

  String get applyMasterAudio => _pick(
    zh: '应用主总线设置',
    en: 'Apply Master Audio',
    ja: 'マスター設定を適用',
    es: 'Aplicar audio maestro',
    ar: 'تطبيق إعدادات الصوت الرئيسي',
  );

  // =========================================================================
  // Play Presentation Host (Crew / Mystery)
  // =========================================================================

  String get crewHostTitle => _pick(
    zh: '剧组呈现页',
    en: 'Crew Presentation Host',
    ja: 'クルー進行ホスト',
    es: 'Anfitrión de rodaje',
    ar: 'مضيف عرض طاقم العمل',
  );

  String get mysteryHostTitle => _pick(
    zh: '剧本杀呈现页',
    en: 'Mystery Presentation Host',
    ja: 'マーダーミステリーホスト',
    es: 'Anfitrión de misterio',
    ar: 'مضيف عرض الغموض',
  );

  String get statusMountedLocal => _pick(
    zh: '本机会话已挂载；视觉呈现由美术设计页负责',
    en: 'Local session mounted; visual presentation is handled by the art view',
    ja: 'ローカルセッション接続済み。視覚演出はアート画面が担当します',
    es: 'Sesión local montada; la vista visual depende del diseño artístico',
    ar: 'تم تحميل الجلسة المحلية؛ يتولى العرض الفني الجانب المرئي',
  );

  String get statusSidecarWritten => _pick(
    zh: '会话已写入独立 sidecar 账本',
    en: 'Session written to independent sidecar ledger',
    ja: '独立 sidecar 台帳へセッションを保存しました',
    es: 'Sesión guardada en el registro sidecar independiente',
    ar: 'تمت كتابة الجلسة في سجل sidecar المستقل',
  );

  String get statusNoSidecar => _pick(
    zh: '当前环境未提供玩法 sidecar；尚未持久（内存会话）',
    en: 'Play sidecar unavailable here; session stays in memory only',
    ja: 'この環境では sidecar 未提供のためメモリ内セッションのままです',
    es: 'Sin sidecar disponible en este entorno; sesión solo en memoria',
    ar: 'سجل sidecar غير متوفر هنا؛ الجلسة في الذاكرة فقط',
  );

  String get statusRestoredSidecar => _pick(
    zh: '已从 sidecar 恢复玩法会话账本',
    en: 'Restored play session ledger from sidecar',
    ja: 'sidecar からセッション台帳を復元しました',
    es: 'Registro de sesión restaurado desde sidecar',
    ar: 'تمت استعادة سجل الجلسة من sidecar',
  );

  String statusRestoreFailed(String error) => _pick(
    zh: '账本恢复失败，回退内存会话：$error',
    en: 'Ledger restore failed, falling back to in-memory session: $error',
    ja: '台帳の復元に失敗したためメモリ内セッションへフォールバック：$error',
    es: 'Error al restaurar el registro; vuelta a sesión en memoria: $error',
    ar: 'فشل استعادة السجل؛ الرجوع إلى جلسة الذاكرة: $error',
  );

  String get statusPeerBlocked => _pick(
    zh: '未配对或网页跨设备受阻；仍是本机会话，不能显示成已跨设备递送',
    en: 'Unpaired or web peer delivery blocked; remains local-only',
    ja: '未ペアリングまたは Web 制限によりローカルセッションのままです',
    es: 'Sin emparejar o bloqueado en web; sigue siendo sesión local',
    ar: 'غير مقترن أو محظور عبر الويب؛ تبقى الجلسة محلية فقط',
  );

  String get statusPeerAccepted => _pick(
    zh: '玩法事件已经 peer POST 递送并由主持方校验',
    en: 'Play event delivered via peer POST and verified by host',
    ja: 'イベントを peer POST で配信しホスト側で検証しました',
    es: 'Evento enviado por peer POST y verificado por el anfitrión',
    ar: 'تم تسليم الحدث عبر peer POST والتحقق منه من المضيف',
  );

  String get statusPeerRejected => _pick(
    zh: 'peer 递送未接受；仍保留本机账本',
    en: 'Peer delivery not accepted; local ledger preserved',
    ja: 'peer 配信が拒否されました。ローカル台帳を保持します',
    es: 'Entrega peer rechazada; se conserva el registro local',
    ar: 'لم يُقبل تسليم peer؛ تم الاحتفاظ بالسجل المحلي',
  );

  String statusEnvelopeReceived(int seq) => _pick(
    zh: '已接收 peer 推送的玩法信封 seq=$seq',
    en: 'Received peer play envelope seq=$seq',
    ja: 'peer からのエンベロープ seq=$seq を受信しました',
    es: 'Sobre peer recibido seq=$seq',
    ar: 'تم استلام مغلف peer رقم seq=$seq',
  );

  String statusEnvelopeRejected(String error) => _pick(
    zh: '玩法推送信封被过滤或拒绝：$error',
    en: 'Play push envelope filtered or rejected: $error',
    ja: 'プッシュエンベロープが拒否されました：$error',
    es: 'Sobre entrante filtrado o rechazado: $error',
    ar: 'تمت تصفية أو رفض المغلف الوارد: $error',
  );

  String statusPeerRegistered(String deviceId) => _pick(
    zh: '已将配对设备 $deviceId 登记为玩法设备',
    en: 'Registered paired device $deviceId for play delivery',
    ja: 'ペア済み端末 $deviceId をプレイ端末として登録しました',
    es: 'Dispositivo emparejado $deviceId registrado para juego',
    ar: 'تم تسجيل الجهاز المقترن $deviceId كجهاز للعرض',
  );

  String get peerStatusLocalOnly => _pick(
    zh: '本机会话；未接跨设备 peer 递送',
    en: 'Local session; cross-device peer delivery not connected',
    ja: 'ローカルセッション。クロスデバイス peer 配信は未接続',
    es: 'Sesión local; entrega peer entre dispositivos desconectada',
    ar: 'جلسة محلية؛ تسليم peer بين الأجهزة غير متصل',
  );

  String get peerStatusConnected => _pick(
    zh: '已接配对后的 peer 递送（play.deliver）；机密范围仅当配对 deviceId 已登记为玩法设备时推送，否则只推 public',
    en: 'Paired peer delivery (play.deliver) active; private scopes push only after deviceId registration, otherwise public only',
    ja: 'ペア済み peer 配信（play.deliver）接続中。機密範囲は端末登録後のみ配信、未登録時は public のみ',
    es: 'Entrega peer emparejada (play.deliver) activa; los ámbitos privados solo se envían tras registrar el deviceId',
    ar: 'تسليم peer المقترن (play.deliver) متصل؛ تُدفع النطاقات الخاصة فقط بعد تسجيل deviceId',
  );

  String get badgePeerPersisted => _pick(
    zh: '已接 peer · 已落盘',
    en: 'Peer Connected · Persisted',
    ja: 'peer接続・保存済み',
    es: 'Peer conectado · Guardado',
    ar: 'peer متصل · محفوظ',
  );

  String get badgePeerMemory => _pick(
    zh: '已接 peer · 未落盘',
    en: 'Peer Connected · Memory',
    ja: 'peer接続・メモリのみ',
    es: 'Peer conectado · Memoria',
    ar: 'peer متصل · الذاكرة',
  );

  String get badgeLocalPersisted => _pick(
    zh: '本机已落盘',
    en: 'Local Persisted',
    ja: 'ローカル保存済み',
    es: 'Guardado local',
    ar: 'محفوظ محلياً',
  );

  String get badgeLocalMemory => _pick(
    zh: '仅本机内存',
    en: 'Local Memory Only',
    ja: 'ローカルメモリのみ',
    es: 'Solo memoria local',
    ar: 'ذاكرة محلية فقط',
  );

  String get backTooltip => _pick(
    zh: '返回',
    en: 'Back',
    ja: '戻る',
    es: 'Volver',
    ar: 'رجوع',
  );

  String get copyHostSummary => _pick(
    zh: '复制宿主摘要',
    en: 'Copy Host Summary',
    ja: 'ホスト要約をコピー',
    es: 'Copiar resumen del anfitrión',
    ar: 'نسخ ملخص المضيف',
  );

  String get copiedHostSummary => _pick(
    zh: '已复制宿主摘要',
    en: 'Host summary copied',
    ja: 'ホスト要約をコピーしました',
    es: 'Resumen del anfitrión copiado',
    ar: 'تم نسخ ملخص المضيف',
  );

  String get filterAll => _pick(
    zh: '全部',
    en: 'All',
    ja: 'すべて',
    es: 'Todo',
    ar: 'الكل',
  );

  String get filterLedger => _pick(
    zh: '落盘账本',
    en: 'Ledger',
    ja: '保存台帳',
    es: 'Registro',
    ar: 'السجل',
  );

  String get filterPeer => _pick(
    zh: '跨端递送与登记',
    en: 'Peer Delivery & Registration',
    ja: 'クロスデバイス配信と登録',
    es: 'Entrega y registro peer',
    ar: 'تسليم وتسجيل peer',
  );

  String get ledgerPersisted => _pick(
    zh: '会话已落盘（sidecar）',
    en: 'Session Persisted (sidecar)',
    ja: 'セッション保存済み（sidecar）',
    es: 'Sesión guardada (sidecar)',
    ar: 'الجلسة محفوظة (sidecar)',
  );

  String get ledgerMemoryOnly => _pick(
    zh: '尚未持久（内存会话）',
    en: 'Not Persisted (Memory Session)',
    ja: '未保存（メモリセッション）',
    es: 'Sin persistir (sesión en memoria)',
    ar: 'غير محفوظة (جلسة في الذاكرة)',
  );

  String get ledgerAttachedNote => _pick(
    zh: '不抬升工程库 user_version；账本已接到 PlaySessionLedger',
    en: 'Project DB user_version unchanged; ledger attached to PlaySessionLedger',
    ja: 'プロジェクト DB の user_version は維持され、PlaySessionLedger に接続済みです',
    es: 'Sin subir user_version de la base; registro conectado a PlaySessionLedger',
    ar: 'لا يرفع user_version لقاعدة المشروع؛ السجل متصل بـ PlaySessionLedger',
  );

  String get ledgerUnattachedNote => _pick(
    zh: '未注入 sidecar 读写；不能显示成已经保存',
    en: 'Sidecar I/O not injected; cannot report as persisted',
    ja: 'sidecar 読み書き未注入のため保存済みとは表示できません',
    es: 'Lectura/escritura sidecar no inyectada; no puede marcarse como guardado',
    ar: 'لم يتم حقن قراءة/كتابة sidecar؛ لا يمكن عرضه كمحفوظ',
  );

  String get writeLedger => _pick(
    zh: '写入账本',
    en: 'Write Ledger',
    ja: '台帳に書き込む',
    es: 'Guardar registro',
    ar: 'كتابة السجل',
  );

  String get peerDeliverySection => _pick(
    zh: 'peer 递送',
    en: 'Peer Delivery',
    ja: 'peer 配信',
    es: 'Entrega peer',
    ar: 'تسليم peer',
  );

  String get deliverViaPeer => _pick(
    zh: '经 peer 递送事件',
    en: 'Deliver Event via Peer',
    ja: 'peer 経由でイベント配信',
    es: 'Enviar evento por peer',
    ar: 'تسليم الحدث عبر peer',
  );

  String get localNotes => _pick(
    zh: '本机说明',
    en: 'Local Notes',
    ja: 'ローカル説明',
    es: 'Notas locales',
    ar: 'ملاحظات محلية',
  );

  String get registerPeerTitle => _pick(
    zh: '将已配对设备登记为玩法设备',
    en: 'Register Paired Device for Play',
    ja: 'ペア済み端末をプレイ端末として登録',
    es: 'Registrar dispositivo emparejado',
    ar: 'تسجيل الجهاز المقترن للعرض',
  );

  String get registerButton => _pick(
    zh: '登记',
    en: 'Register',
    ja: '登録',
    es: 'Registrar',
    ar: 'تسجيل',
  );

  String get registerReadyHint => _pick(
    zh: '登记后才按玩法设备推送机密范围；配对本身不会自动登记',
    en: 'Private scopes push only after registration; pairing alone does not auto-register',
    ja: '機密範囲は登録後のみ配信されます。ペアリングだけでは自動登録されません',
    es: 'Los ámbitos privados se envían solo tras el registro; emparejar no registra automáticamente',
    ar: 'تُدفع النطاقات الخاصة فقط بعد التسجيل؛ الاقتران وحده لا يسجل تلقائياً',
  );

  String get registerDisabledHint => _pick(
    zh: '未登记时机密玩法不推送；需要已配对 deviceId 与可选人物',
    en: 'Private play data is withheld until registered; requires paired deviceId and optional role',
    ja: '未登録時は機密データを配信しません。ペア済み deviceId と任意ロールが必要です',
    es: 'Los datos privados no se envían sin registro; requiere deviceId emparejado y rol opcional',
    ar: 'لا تُدفع البيانات الخاصة قبل التسجيل؛ يتطلب deviceId مقترن ودور اختياري',
  );

  String get visualOwnershipFooter => _pick(
    zh: '角色牌 / 场景标记等视觉由美术设计落地；此处仅会话宿主逻辑挂钩',
    en: 'Role cards and scene markers are rendered by the art view; this host provides session wiring only',
    ja: '役職カードやシーン標識の視覚表現はアート側が担当し、ここはセッション配線のみ提供します',
    es: 'Las tarjetas de rol y marcadores visuales corresponden al diseño; este anfitrión solo conecta la sesión',
    ar: 'بطاقات الأدوار وعلامات المشاهد من اختصاص التصميم الفني؛ هذا المضيف يربط منطق الجلسة فقط',
  );
}
