/// 5-locale (zh-CN / en / ja / es / ar) localization helper for Slice C48:
/// - [OfflineMediaRelinkPanel]
/// - [StreamingArchivePanel]
/// - [InspectorFileLutControls] / Push / Slide / Wipe transition controls
///
/// Web-safe: no `dart:io`, no `dart:ffi`, no `DateTime.now`, no modal dialogs.
/// When no [WorkbenchLocaleScope] is present in the widget tree, defaults to
/// [StudioUiLocale.zhHans] to preserve 100% legacy Chinese copy & public Keys.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final class MediaArchiveLut3PanelsStrings {
  const MediaArchiveLut3PanelsStrings(this.locale);

  final StudioUiLocale locale;

  static MediaArchiveLut3PanelsStrings of(BuildContext context) {
    final loc =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return MediaArchiveLut3PanelsStrings(loc);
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

  // ---------------- Inspector File LUT & Push / Slide / Wipe ----------------

  String directionLabel(String dir) => switch (dir) {
    'left' => _pick(zh: '向左', en: 'Left', ja: '左へ', es: 'Izquierda', ar: 'يسار'),
    'right' => _pick(zh: '向右', en: 'Right', ja: '右へ', es: 'Derecha', ar: 'يمين'),
    'up' => _pick(zh: '向上', en: 'Up', ja: '上へ', es: 'Arriba', ar: 'أعلى'),
    'down' => _pick(zh: '向下', en: 'Down', ja: '下へ', es: 'Abajo', ar: 'أسفل'),
    _ => dir,
  };

  String get lutCubeUnavailable => _pick(
    zh: '.cube 内容不可用（为空或无法读取）：S2_LUT_CUBE_UNAVAILABLE；工程未改动',
    en: '.cube content unavailable (empty or unreadable): S2_LUT_CUBE_UNAVAILABLE; project unchanged',
    ja: '.cube 内容が利用不可（空または読取不可）：S2_LUT_CUBE_UNAVAILABLE；プロジェクト未変更',
    es: 'Contenido .cube no disponible (vacío o ilegible): S2_LUT_CUBE_UNAVAILABLE; proyecto sin cambios',
    ar: 'محتوى .cube غير متاح (فارغ أو غير قابل للقراءة): S2_LUT_CUBE_UNAVAILABLE؛ لم يتغير المشروع',
  );

  String get lutCubeMissingInput => _pick(
    zh: '未提供 .cube 文本（宿主未注入文件选择器，请在下方粘贴 .cube 文本）：S2_LUT_CUBE_UNAVAILABLE；工程未改动',
    en: 'No .cube text provided (no host file picker injected; paste .cube text below): S2_LUT_CUBE_UNAVAILABLE; project unchanged',
    ja: '.cube テキスト未入力（ファイル選択器未注入のため下に貼り付けてください）：S2_LUT_CUBE_UNAVAILABLE；プロジェクト未変更',
    es: 'Sin texto .cube (sin selector de archivos del host; pegue el texto .cube abajo): S2_LUT_CUBE_UNAVAILABLE; proyecto sin cambios',
    ar: 'لم يتم توفير نص .cube (لا يوجد منتقي ملفات مضيف؛ الصق نص .cube أدناه): S2_LUT_CUBE_UNAVAILABLE؛ لم يتغير المشروع',
  );

  String get lutBadgeLocked => _pick(zh: '已锁定', en: 'Locked', ja: 'ロック済', es: 'Bloqueado', ar: 'مقفل');
  String get lutBadgeUnset => _pick(zh: '未设置', en: 'Unset', ja: '未設定', es: 'Sin definir', ar: 'غير مضبوط');
  String get lutBadgeLoaded => _pick(zh: '已加载 LUT', en: 'LUT Loaded', ja: 'LUT 読込済', es: 'LUT cargado', ar: 'تم تحميل LUT');
  String get lutTitle => _pick(
    zh: '序列文件 LUT（.cube）',
    en: 'Sequence File LUT (.cube)',
    ja: 'シーケンスファイル LUT（.cube）',
    es: 'LUT de archivo de secuencia (.cube)',
    ar: 'ملف LUT للتسلسل (.cube)',
  );
  String get lutStateUnset => _pick(
    zh: '当前序列：未设置文件 LUT',
    en: 'Sequence: No file LUT set',
    ja: '現在のシーケンス：ファイル LUT 未設定',
    es: 'Secuencia: Sin LUT de archivo',
    ar: 'التسلسل: لم يتم تعيين ملف LUT',
  );
  String lutStateSet(String? sizeLine) => _pick(
    zh: '当前序列：已设置文件 LUT${sizeLine == null ? '' : ' · $sizeLine'}',
    en: 'Sequence: File LUT active${sizeLine == null ? '' : ' · $sizeLine'}',
    ja: '現在のシーケンス：ファイル LUT 設定済${sizeLine == null ? '' : ' · $sizeLine'}',
    es: 'Secuencia: LUT de archivo activo${sizeLine == null ? '' : ' · $sizeLine'}',
    ar: 'التسلسل: ملف LUT نشط${sizeLine == null ? '' : ' · $sizeLine'}',
  );
  String get lutTrackLockedNotice => _pick(
    zh: '视频轨已锁定：写入/清除将被拒绝（FIELD_LOCKED）',
    en: 'Video track locked: write/clear will be rejected (FIELD_LOCKED)',
    ja: 'ビデオトラックロック済：書込/解除は拒否されます（FIELD_LOCKED）',
    es: 'Pista de vídeo bloqueada: escribir/limpiar se rechazará (FIELD_LOCKED)',
    ar: 'مسار الفيديو مقفل: سيتم رفض الكتابة/المسح (FIELD_LOCKED)',
  );
  String get lutPasteLabel => _pick(
    zh: '粘贴 .cube 文本（宿主未注入文件选择器时使用）',
    en: 'Paste .cube text (used when host file picker is unavailable)',
    ja: '.cube テキストを貼付（ファイル選択器未注入時）',
    es: 'Pegar texto .cube (cuando no hay selector del host)',
    ar: 'الصق نص .cube (عندما لا يتوفر منتقي ملفات المضيف)',
  );
  String get lutApplyTextBtn => _pick(zh: '应用 .cube 文本', en: 'Apply .cube Text', ja: '.cube テキスト適用', es: 'Aplicar texto .cube', ar: 'تطبيق نص .cube');
  String get lutPickFileBtn => _pick(zh: '选择 .cube', en: 'Select .cube', ja: '.cube を選択', es: 'Seleccionar .cube', ar: 'اختيار .cube');
  String get lutClearBtn => _pick(zh: '清除', en: 'Clear', ja: 'クリア', es: 'Limpiar', ar: 'مسح');
  String get lutHonestyNote => _pick(
    zh: '基线 SetFileLut 仅接受 cubeText，无独立强度字段；不提供强度滑条。预览与导出仍不一致。',
    en: 'Baseline SetFileLut accepts cubeText only without an intensity field; no intensity slider. Preview and export remain inconsistent.',
    ja: '基準 SetFileLut は cubeText のみ受付で強度項目なし（強度スライダー非提供）。プレビューと書き出しはまだ不一致です。',
    es: 'SetFileLut base solo acepta cubeText sin campo de intensidad; sin deslizador. Vista previa y exportación aún difieren.',
    ar: 'يقبل SetFileLut الأساسي cubeText فقط دون حقل شدة؛ لا يوجد شريط شدة. المعاينة والتصدير لا يزالان غير متطابقين.',
  );

  String get transitionSelectLeftClipError => _pick(
    zh: '请先在时间线选中左侧片段：CLIP_NOT_FOUND；工程未改动',
    en: 'Select the left clip on the timeline first: CLIP_NOT_FOUND; project unchanged',
    ja: 'タイムラインで左側クリップを先に選択してください：CLIP_NOT_FOUND；プロジェクト未変更',
    es: 'Seleccione primero el clip izquierdo en la línea de tiempo: CLIP_NOT_FOUND; proyecto sin cambios',
    ar: 'حدد المقطع الأيسر على المخطط الزمني أولاً: CLIP_NOT_FOUND؛ لم يتغير المشروع',
  );
  String get transitionRangeError => _pick(
    zh: '转场前后帧数须为非负整数，且不能同时为 0：TRANSITION_RANGE；工程未改动',
    en: 'Transition pre/post frames must be non-negative integers and not both 0: TRANSITION_RANGE; project unchanged',
    ja: 'トランジション前後フレーム数は非負整数かつ両方 0 不可：TRANSITION_RANGE；プロジェクト未変更',
    es: 'Los fotogramas antes/después deben ser enteros no negativos y no ambos 0: TRANSITION_RANGE; proyecto sin cambios',
    ar: 'يجب أن تكون إطارات الانتقال قبل/بعد أعداداً صحيحة غير سالبة وليست كليهما 0: TRANSITION_RANGE؛ لم يتغير المشروع',
  );
  String transitionBadge(bool enabled, String dirText) => enabled
      ? _pick(zh: '已启用 · $dirText', en: 'Enabled · $dirText', ja: '有効 · $dirText', es: 'Activo · $dirText', ar: 'مفعّل · $dirText')
      : _pick(zh: '待应用 · $dirText', en: 'Pending · $dirText', ja: '適用待ち · $dirText', es: 'Pendiente · $dirText', ar: 'قيد التطبيق · $dirText');
  String get transitionNoClipSelected => _pick(zh: '未选中片段', en: 'No clip selected', ja: 'クリップ未選択', es: 'Sin clip seleccionado', ar: 'لم يتم تحديد مقطع');
  String transitionCutPair(String leftId, String? rightId) {
    final none = _pick(zh: '无相邻片段', en: 'No adjacent clip', ja: '隣接クリップなし', es: 'Sin clip adyacente', ar: 'لا يوجد مقطع مجاور');
    return _pick(
      zh: '左片段：$leftId → 右片段：${rightId ?? none}',
      en: 'Left: $leftId → Right: ${rightId ?? none}',
      ja: '左：$leftId → 右：${rightId ?? none}',
      es: 'Izq: $leftId → Der: ${rightId ?? none}',
      ar: 'يسار: $leftId → يمين: ${rightId ?? none}',
    );
  }
  String get transitionBeforeLabel => _pick(zh: '切点前（工程帧）', en: 'Pre-cut (frames)', ja: 'カット前（フレーム）', es: 'Antes del corte (fotogramas)', ar: 'قبل القطع (إطارات)');
  String get transitionAfterLabel => _pick(zh: '切点后（工程帧）', en: 'Post-cut (frames)', ja: 'カット後（フレーム）', es: 'Después del corte (fotogramas)', ar: 'بعد القطع (إطارات)');

  String get pushTitle => _pick(
    zh: '推镜转场 studio.fx/pushTransition@1.0.0',
    en: 'Push Transition studio.fx/pushTransition@1.0.0',
    ja: 'プッシュトランジション studio.fx/pushTransition@1.0.0',
    es: 'Transición Push studio.fx/pushTransition@1.0.0',
    ar: 'انتقال الدفع studio.fx/pushTransition@1.0.0',
  );
  String pushState(bool enabled, String dir) => enabled
      ? _pick(zh: '当前切点：推镜 · $dir', en: 'Cut: Push · $dir', ja: '現在カット：プッシュ · $dir', es: 'Corte: Push · $dir', ar: 'القطع: دفع · $dir')
      : _pick(zh: '当前切点：无推镜转场', en: 'Cut: No Push transition', ja: '現在カット：プッシュなし', es: 'Corte: Sin transición Push', ar: 'القطع: لا يوجد انتقال دفع');
  String get pushApplyBtn => _pick(zh: '应用推镜转场', en: 'Apply Push Transition', ja: 'プッシュを適用', es: 'Aplicar Push', ar: 'تطبيق انتقال الدفع');
  String get pushRemoveBtn => _pick(zh: '移除推镜转场', en: 'Remove Push Transition', ja: 'プッシュを削除', es: 'Quitar Push', ar: 'إزالة انتقال الدفع');
  String get pushNote => _pick(
    zh: '选择方向后点「应用」写入；与叠化 / 亮度擦除 / 变速曲线互斥时显示拒绝码。不附加转场音频淡化。',
    en: 'Choose a direction and tap Apply; shows rejection code when mutually exclusive with dissolve / luma wipe / speed curve. No audio crossfade added.',
    ja: '方向を選び適用を押すと書込；ディゾルブ/ルマワイプ/速度カーブと排他時は拒否コードを表示。音声フェードは付与しません。',
    es: 'Elija dirección y pulse Aplicar; muestra código de rechazo si excluye disolución / barrido / curva de velocidad. Sin fundido de audio.',
    ar: 'اختر الاتجاه واضغط تطبيق؛ يعرض رمز الرفض عند التعارض مع الذوبان/المسح/منحنى السرعة. لا يضيف تلاشي صوت.',
  );

  String get slideTitle => _pick(
    zh: '滑入覆盖转场 studio.fx/slideTransition@1.0.0',
    en: 'Slide Transition studio.fx/slideTransition@1.0.0',
    ja: 'スライドトランジション studio.fx/slideTransition@1.0.0',
    es: 'Transición Slide studio.fx/slideTransition@1.0.0',
    ar: 'انتقال الانزلاق studio.fx/slideTransition@1.0.0',
  );
  String slideState(bool enabled, String dir) => enabled
      ? _pick(zh: '当前切点：滑入覆盖 · $dir', en: 'Cut: Slide · $dir', ja: '現在カット：スライド · $dir', es: 'Corte: Slide · $dir', ar: 'القطع: انزلاق · $dir')
      : _pick(zh: '当前切点：无滑入覆盖转场', en: 'Cut: No Slide transition', ja: '現在カット：スライドなし', es: 'Corte: Sin transición Slide', ar: 'القطع: لا يوجد انتقال انزلاق');
  String get slideApplyBtn => _pick(zh: '应用滑入覆盖（Slide）', en: 'Apply Slide Transition', ja: 'スライドを適用', es: 'Aplicar Slide', ar: 'تطبيق الانزلاق');
  String get slideRemoveBtn => _pick(zh: '移除 Slide', en: 'Remove Slide', ja: 'Slide を削除', es: 'Quitar Slide', ar: 'إزالة Slide');
  String get slideNote => _pick(
    zh: '选择方向后点「应用」写入；与推镜 / 叠化 / 亮度擦除 / 变速曲线互斥时显示拒绝码。不附加转场音频淡化。',
    en: 'Choose a direction and tap Apply; shows rejection code when mutually exclusive with push / dissolve / luma wipe / speed curve. No audio crossfade added.',
    ja: '方向を選び適用を押すと書込；プッシュ/ディゾルブ/ルマワイプ/速度カーブと排他時は拒否コードを表示。音声フェードは付与しません。',
    es: 'Elija dirección y pulse Aplicar; muestra código de rechazo si excluye push / disolución / barrido / curva de velocidad. Sin fundido de audio.',
    ar: 'اختر الاتجاه واضغط تطبيق؛ يعرض رمز الرفض عند التعارض مع الدفع/الذوبان/المسح/منحنى السرعة. لا يضيف تلاشي صوت.',
  );

  String get wipeTitle => _pick(
    zh: '硬边擦除转场 studio.fx/wipeTransition@1.0.0',
    en: 'Wipe Transition studio.fx/wipeTransition@1.0.0',
    ja: 'ワイプトランジション studio.fx/wipeTransition@1.0.0',
    es: 'Transición Wipe studio.fx/wipeTransition@1.0.0',
    ar: 'انتقال المسح studio.fx/wipeTransition@1.0.0',
  );
  String wipeState(bool enabled, String dir) => enabled
      ? _pick(zh: '当前切点：硬边擦除 · $dir', en: 'Cut: Wipe · $dir', ja: '現在カット：ワイプ · $dir', es: 'Corte: Wipe · $dir', ar: 'القطع: مسح · $dir')
      : _pick(zh: '当前切点：无硬边擦除转场', en: 'Cut: No Wipe transition', ja: '現在カット：ワイプなし', es: 'Corte: Sin transición Wipe', ar: 'القطع: لا يوجد انتقال مسح');
  String get wipeApplyBtn => _pick(zh: '应用硬边擦除（Wipe）', en: 'Apply Wipe Transition', ja: 'ワイプを適用', es: 'Aplicar Wipe', ar: 'تطبيق المسح');
  String get wipeRemoveBtn => _pick(zh: '移除 Wipe', en: 'Remove Wipe', ja: 'Wipe を削除', es: 'Quitar Wipe', ar: 'إزالة Wipe');
  String get wipeNote => _pick(
    zh: '选择方向后点「应用」写入；与推镜 / 滑入覆盖 / 纯色过渡 / 叠化 / 亮度擦除 / 变速曲线互斥时显示拒绝码。不附加转场音频淡化。',
    en: 'Choose a direction and tap Apply; shows rejection code when mutually exclusive with push / slide / dip / dissolve / luma wipe / speed curve. No audio crossfade added.',
    ja: '方向を選び適用を押すと書込；プッシュ/スライド/単色/ディゾルブ/ルマワイプ/速度カーブと排他時は拒否コードを表示。音声フェードは付与しません。',
    es: 'Elija dirección y pulse Aplicar; muestra código de rechazo si excluye push / slide / color / disolución / barrido / curva de velocidad. Sin fundido de audio.',
    ar: 'اختر الاتجاه واضغط تطبيق؛ يعرض رمز الرفض عند التعارض مع الدفع/الانزلاق/اللون/الذوبان/المسح/منحنى السرعة. لا يضيف تلاشي صوت.',
  );

  // ---------------- StreamingArchivePanel ----------------

  String get archiveTitle => _pick(
    zh: '工程归档 / 解包',
    en: 'Project Archive / Unpack',
    ja: 'プロジェクト書庫 / 展開',
    es: 'Archivar / Desempaquetar proyecto',
    ar: 'أرشفة / فك حزمة المشروع',
  );
  String get archiveUnavailable => _pick(
    zh: '此平台未配置归档服务；不生成演示归档',
    en: 'Archive service not configured on this platform; no demo archive generated',
    ja: 'この環境では書庫サービス未設定；デモ書庫は生成しません',
    es: 'Servicio de archivo no configurado en esta plataforma; sin archivo de demostración',
    ar: 'خدمة الأرشفة غير مهيأة على هذه المنصة؛ لن يتم إنشاء أرشيف تجريبي',
  );
  String get archiveModeOriginals => _pick(zh: '完整原件', en: 'Originals', ja: '原本一式', es: 'Originales', ar: 'الأصول الكاملة');
  String get archiveModeProxies => _pick(zh: '代理', en: 'Proxies', ja: 'プロキシ', es: 'Proxies', ar: 'الوسائط البديلة');
  String get archiveModeLinked => _pick(zh: '仅链接', en: 'Linked Only', ja: 'リンクのみ', es: 'Solo enlaces', ar: 'الروابط فقط');
  String get archiveHintOriginals => _pick(
    zh: '完整原件模式：打包工程与全部本地源素材；存在离线素材时 fail-closed 拒绝打包。',
    en: 'Originals mode: packs project and all local source media; fails closed when offline media exist.',
    ja: '原本モード：プロジェクトと全ローカル原本を梱包；オフライン素材がある場合は fail-closed で拒否します。',
    es: 'Modo originales: empaqueta el proyecto y todos los medios locales; falla cerrado si hay medios sin conexión.',
    ar: 'وضع الأصول: يحزم المشروع وكل الوسائط المحلية؛ يرفض بشكل مغلق عند وجود وسائط غير متصلة.',
  );
  String get archiveHintProxies => _pick(
    zh: '代理模式：打包工程与轻量代理素材，适合移动端或低带宽跨设备接力。',
    en: 'Proxies mode: packs project with lightweight proxy media for mobile or low-bandwidth handoff.',
    ja: 'プロキシモード：軽量プロキシ素材と共に梱包し、モバイルや低帯域引き継ぎに最適です。',
    es: 'Modo proxies: empaqueta el proyecto con medios proxy ligeros para móvil o baja banda.',
    ar: 'وضع الوسائط البديلة: يحزم المشروع مع وسائط بديلة خفيفة للهاتف أو الشبكات المحدودة.',
  );
  String get archiveHintLinked => _pick(
    zh: '仅链接模式：仅打包工程并将外部/离线素材列入缺件清单，不复制源媒体。',
    en: 'Linked-only mode: packs project only and lists external/offline media as missing without copying sources.',
    ja: 'リンクのみモード：プロジェクトのみ梱包し、外部/オフライン素材を欠品一覧へ記録します。',
    es: 'Modo solo enlaces: empaqueta solo el proyecto y lista medios externos/sin conexión sin copiar fuentes.',
    ar: 'وضع الروابط فقط: يحزم المشروع فقط ويدرج الوسائط الخارجية/غير المتصلة في قائمة النواقص دون نسخ المصادر.',
  );
  String archiveStatusUnconfigured(String modeLabel) => _pick(
    zh: '$modeLabel · 未配置',
    en: '$modeLabel · Unconfigured',
    ja: '$modeLabel · 未設定',
    es: '$modeLabel · Sin configurar',
    ar: '$modeLabel · غير مهيأ',
  );
  String archiveStatusOffline(String modeLabel, int count) => _pick(
    zh: '$modeLabel · 离线 $count',
    en: '$modeLabel · Offline $count',
    ja: '$modeLabel · オフライン $count',
    es: '$modeLabel · Sin conexión $count',
    ar: '$modeLabel · غير متصل $count',
  );
  String archiveStatusStandby(String modeLabel) => _pick(
    zh: '$modeLabel · 待命',
    en: '$modeLabel · Ready',
    ja: '$modeLabel · 待機中',
    es: '$modeLabel · Listo',
    ar: '$modeLabel · جاهز',
  );
  String get archivePhaseWaiting => _pick(zh: '等待调度', en: 'Queued', ja: '待機中', es: 'En cola', ar: 'في الانتظار');
  String get archivePhaseUnpacking => _pick(zh: '解包中', en: 'Unpacking', ja: '展開中', es: 'Desempaquetando', ar: 'جارٍ فك الحزمة');
  String get archivePhasePacking => _pick(zh: '打包中', en: 'Packing', ja: '梱包中', es: 'Empaquetando', ar: 'جارٍ التحزيم');
  String get archivePhaseCancelling => _pick(zh: '正在取消', en: 'Cancelling', ja: 'キャンセル中', es: 'Cancelando', ar: 'جارٍ الإلغاء');
  String get archivePhaseUnpackDone => _pick(zh: '解包完成', en: 'Unpack Complete', ja: '展開完了', es: 'Desempaquetado', ar: 'اكتمل فك الحزمة');
  String get archivePhasePackDone => _pick(zh: '归档完成', en: 'Archive Complete', ja: '書庫完了', es: 'Archivado', ar: 'اكتملت الأرشفة');
  String get archivePhaseFailed => _pick(zh: '归档失败', en: 'Archive Failed', ja: '書庫失敗', es: 'Error de archivo', ar: 'فشلت الأرشفة');
  String get archivePhaseCancelled => _pick(zh: '已取消', en: 'Cancelled', ja: 'キャンセル済', es: 'Cancelado', ar: 'تم الإلغاء');
  String get archiveOnlyUsedLabel => _pick(
    zh: '仅打包时间线在用素材（排除素材箱未使用素材）',
    en: 'Pack timeline-used assets only (exclude unused bin assets)',
    ja: 'タイムライン使用中素材のみ梱包（未使用素材を除外）',
    es: 'Empaquetar solo medios usados en la línea de tiempo (excluir no usados)',
    ar: 'تحزيم الوسائط المستخدمة في المخطط الزمني فقط (استبعاد غير المستخدمة)',
  );
  String get archiveOnlyUsedUnsupported => _pick(
    zh: '当前归档服务不支持排除未使用素材',
    en: 'Current archive service does not support excluding unused assets',
    ja: '現在の書庫サービスは未使用素材の除外に非対応です',
    es: 'El servicio actual no admite excluir medios sin usar',
    ar: 'خدمة الأرشفة الحالية لا تدعم استبعاد الوسائط غير المستخدمة',
  );
  String get archivePathFieldLabel => _pick(
    zh: '归档包路径 (.zip)',
    en: 'Archive Path (.zip)',
    ja: '書庫パス (.zip)',
    es: 'Ruta del archivo (.zip)',
    ar: 'مسار الأرشيف (.zip)',
  );
  String get archiveUnpackDirFieldLabel => _pick(
    zh: '解包到目录（新目录）',
    en: 'Unpack Directory (new folder)',
    ja: '展開先フォルダ（新規）',
    es: 'Directorio de destino (nuevo)',
    ar: 'مجلد فك الحزمة (مجلد جديد)',
  );
  String archiveOfflineWarning(int count, String names) => _pick(
    zh: '当前离线素材 $count 个：$names。完整原件模式将拒绝打包；仅链接模式会列入外部引用清单。',
    en: '$count offline asset(s): $names. Originals mode rejects packing; Linked-only mode lists them as external refs.',
    ja: 'オフライン素材 $count 件：$names。原本モードは梱包を拒否し、リンクのみモードは外部参照に記録します。',
    es: '$count medio(s) sin conexión: $names. Modo originales rechaza empaquetar; solo enlaces los lista como externos.',
    ar: '$count وسائط غير متصلة: $names. وضع الأصول يرفض التحزيم؛ وضع الروابط فقط يدرجها كمراجع خارجية.',
  );
  String get archivePackBtn => _pick(zh: '一键归档', en: 'Archive Now', ja: '一括書庫化', es: 'Archivar ahora', ar: 'أرشفة الآن');
  String get archiveUnpackBtn => _pick(zh: '解包归档', en: 'Unpack Archive', ja: '書庫を展開', es: 'Desempaquetar', ar: 'فك الأرشيف');
  String get archiveCopySummaryBtn => _pick(zh: '复制归档摘要', en: 'Copy Archive Summary', ja: '書庫要約をコピー', es: 'Copiar resumen', ar: 'نسخ ملخص الأرشيف');
  String get archiveCancelBtn => _pick(zh: '取消', en: 'Cancel', ja: 'キャンセル', es: 'Cancelar', ar: 'إلغاء');
  String get archiveCopiedBadge => _pick(zh: '已复制归档摘要', en: 'Archive summary copied', ja: '書庫要約をコピー済', es: 'Resumen copiado', ar: 'تم نسخ ملخص الأرشيف');
  String get archiveCancellingProgress => _pick(zh: '正在取消并清理暂存…', en: 'Cancelling and cleaning staging…', ja: 'キャンセルおよび一時ファイル清掃中…', es: 'Cancelando y limpiando temporales…', ar: 'جارٍ الإلغاء وتنظيف الملفات المؤقتة…');
  String get archiveWaitingProgress => _pick(zh: '等待调度…', en: 'Waiting for scheduler…', ja: 'スケジュール待機中…', es: 'Esperando programación…', ar: 'في انتظار الجدولة…');
  String get archiveCancelledNotice => _pick(
    zh: '已取消归档；未生成半成品，暂存文件已清理。',
    en: 'Archive cancelled; no partial artifact created, staging cleaned.',
    ja: '書庫化をキャンセルしました；中間成果物はなく一時ファイルを清掃しました。',
    es: 'Archivo cancelado; sin artefactos parciales, temporales limpiados.',
    ar: 'تم إلغاء الأرشفة؛ لم يُنشأ ملف جزئي وتم تنظيف الملفات المؤقتة.',
  );
  String archiveExcludedUnused(int count, String bytesLabel) => _pick(
    zh: '已排除未使用素材 $count 个 · 节省 $bytesLabel',
    en: 'Excluded $count unused asset(s) · saved $bytesLabel',
    ja: '未使用素材 $count 件を除外 · $bytesLabel 節約',
    es: 'Excluidos $count medios sin usar · ahorrados $bytesLabel',
    ar: 'تم استبعاد $count وسائط غير مستخدمة · توفير $bytesLabel',
  );
  String archiveMissingRefsHeader(int count) => _pick(
    zh: '缺件 / 外部引用清单（$count）',
    en: 'Missing / External Refs ($count)',
    ja: '欠品 / 外部参照一覧（$count）',
    es: 'Faltantes / Referencias externas ($count)',
    ar: 'النواقص / المراجع الخارجية ($count)',
  );

  // ---------------- OfflineMediaRelinkPanel ----------------

  String relinkTitle(int totalOffline) => _pick(
    zh: '离线素材 $totalOffline 个 · 请重新链接或替换',
    en: '$totalOffline Offline Media · Relink or Replace',
    ja: 'オフライン素材 $totalOffline 件 · 再リンクまたは置換',
    es: '$totalOffline medios sin conexión · Reenlazar o reemplazar',
    ar: '$totalOffline وسائط غير متصلة · إعادة ربط أو استبدال',
  );
  String get relinkNoProbeNotice => _pick(
    zh: '此平台未配置媒体文件适配器；不伪造重连',
    en: 'Media file adapter not configured on this platform; relink is not fabricated',
    ja: 'この環境ではメディアファイルアダプタ未設定；再リンクを偽装しません',
    es: 'Adaptador de archivos multimedia no configurado; no se simula reenlazado',
    ar: 'محول ملفات الوسائط غير مهيأ على هذه المنصة؛ لا يتم تزييف إعادة الربط',
  );
  String get relinkFilterEmpty => _pick(zh: '当前分类无离线项', en: 'No offline items in this category', ja: 'この分類にオフライン項目なし', es: 'Sin elementos sin conexión en esta categoría', ar: 'لا توجد عناصر غير متصلة في هذه الفئة');
  String relinkOfflineRow(String name) => _pick(zh: '离线 · $name', en: 'Offline · $name', ja: 'オフライン · $name', es: 'Sin conexión · $name', ar: 'غير متصل · $name');
  String relinkOfflineCaptionRow(String id) => _pick(zh: '离线字幕 · $id', en: 'Offline Caption · $id', ja: 'オフライン字幕 · $id', es: 'Subtítulo sin conexión · $id', ar: 'ترجمة غير متصلة · $id');
  String get relinkActionBtn => _pick(zh: '重新链接', en: 'Relink', ja: '再リンク', es: 'Reenlazar', ar: 'إعادة ربط');
  String get relinkReplaceBtn => _pick(zh: '替换素材', en: 'Replace Media', ja: '素材を置換', es: 'Reemplazar', ar: 'استبدال الوسائط');
  String get relinkLocateBtn => _pick(zh: '在时间线中定位', en: 'Locate on Timeline', ja: 'タイムラインで表示', es: 'Ubicar en línea de tiempo', ar: 'تحديد في المخطط الزمني');
  String get relinkChooseFolderBtn => _pick(zh: '选择文件夹', en: 'Choose Folder', ja: 'フォルダを選択', es: 'Elegir carpeta', ar: 'اختيار مجلد');
  String get relinkVerifyShaLabel => _pick(zh: '校验 SHA-256（推荐）', en: 'Verify SHA-256 (recommended)', ja: 'SHA-256 検証（推奨）', es: 'Verificar SHA-256 (recomendado)', ar: 'التحقق من SHA-256 (موصى به)');
  String get relinkCancelBtn => _pick(zh: '取消', en: 'Cancel', ja: 'キャンセル', es: 'Cancelar', ar: 'إلغاء');
  String get relinkSearchBtn => _pick(zh: '搜索', en: 'Search', ja: '検索', es: 'Buscar', ar: 'بحث');
  String get relinkConfirmBtn => _pick(zh: '确认', en: 'Confirm', ja: '確定', es: 'Confirmar', ar: 'تأكيد');
  String get relinkBatchBtn => _pick(zh: '批量同目录重链', en: 'Batch Relink Folder', ja: '同フォルダ一括再リンク', es: 'Reenlazar carpeta en lote', ar: 'إعادة ربط المجلد دفعة واحدة');
  String relinkFilterAll(int count) => _pick(zh: '全部 ($count)', en: 'All ($count)', ja: 'すべて ($count)', es: 'Todo ($count)', ar: 'الكل ($count)');
  String relinkFilterMedia(int count) => _pick(zh: '音视频 ($count)', en: 'Media ($count)', ja: '映像/音声 ($count)', es: 'Medios ($count)', ar: 'الوسائط ($count)');
  String relinkFilterCaptions(int count) => _pick(zh: '字幕 ($count)', en: 'Captions ($count)', ja: '字幕 ($count)', es: 'Subtítulos ($count)', ar: 'الترجمة ($count)');
  String relinkStatusBadge(int mediaCount, int captionCount, bool hasProbe) {
    final probeLabel = hasProbe
        ? _pick(zh: '可重链', en: 'Relinkable', ja: '再リンク可', es: 'Reenlazable', ar: 'قابل لإعادة الربط')
        : _pick(zh: '缺文件适配器', en: 'No File Adapter', ja: 'アダプタ未設定', es: 'Sin adaptador', ar: 'لا يوجد محول ملفات');
    return _pick(
      zh: '媒体 $mediaCount · 字幕 $captionCount · $probeLabel',
      en: 'Media $mediaCount · Captions $captionCount · $probeLabel',
      ja: '素材 $mediaCount · 字幕 $captionCount · $probeLabel',
      es: 'Medios $mediaCount · Subtítulos $captionCount · $probeLabel',
      ar: 'وسائط $mediaCount · ترجمة $captionCount · $probeLabel',
    );
  }
  String get relinkCopySummaryBtn => _pick(zh: '复制离线清单', en: 'Copy Offline Manifest', ja: 'オフライン一覧をコピー', es: 'Copiar lista sin conexión', ar: 'نسخ قائمة غير المتصل');
  String get relinkCopiedBadge => _pick(zh: '已复制离线清单', en: 'Offline manifest copied', ja: 'オフライン一覧をコピー済', es: 'Lista copiada', ar: 'تم نسخ قائمة غير المتصل');
  String get relinkRecursiveBtn => _pick(zh: '按文件夹递归搜索重连', en: 'Recursive Folder Search', ja: 'フォルダ再帰検索で再接続', es: 'Búsqueda recursiva en carpeta', ar: 'بحث متكرر في المجلد');
  String get relinkRecursiveUnsupported => _pick(
    zh: '当前平台不支持按文件夹递归搜索，可使用单个重新链接',
    en: 'Recursive folder search is unavailable on this platform; use single relink',
    ja: 'この環境はフォルダ再帰検索に非対応です；個別再リンクをご利用ください',
    es: 'La búsqueda recursiva no está disponible en esta plataforma; use reenlazado individual',
    ar: 'البحث المتكرر في المجلد غير متاح على هذه المنصة؛ استخدم إعادة الربط الفردي',
  );
  String relinkRecursivePreviewHeader(String dir) => _pick(
    zh: '递归匹配预览（$dir）',
    en: 'Recursive Match Preview ($dir)',
    ja: '再帰一致プレビュー（$dir）',
    es: 'Vista previa recursiva ($dir)',
    ar: 'معاينة المطابقة المتكررة ($dir)',
  );
  String relinkStillMissingRow(String name, String reason) => _pick(
    zh: '仍缺失 · $name（$reason）',
    en: 'Still missing · $name ($reason)',
    ja: '未検出 · $name（$reason）',
    es: 'Aún falta · $name ($reason)',
    ar: 'لا يزال مفقوداً · $name ($reason)',
  );
  String relinkConfirmCount(int count) => _pick(
    zh: '确认重连 $count 个',
    en: 'Confirm Relink ($count)',
    ja: '$count 件を再接続確定',
    es: 'Confirmar reenlazado ($count)',
    ar: 'تأكيد إعادة الربط ($count)',
  );
  String relinkInlineLabel(String mode, String targetName) => switch (mode) {
    'relink' => _pick(zh: '重新链接 $targetName（本地路径 / URI）', en: 'Relink $targetName (local path / URI)', ja: '$targetName を再リンク（ローカルパス / URI）', es: 'Reenlazar $targetName (ruta local / URI)', ar: 'إعادة ربط $targetName (مسار محلي / URI)'),
    'replace' => _pick(zh: '替换素材 $targetName（本地路径 / URI）', en: 'Replace $targetName (local path / URI)', ja: '$targetName を置換（ローカルパス / URI）', es: 'Reemplazar $targetName (ruta local / URI)', ar: 'استبدال $targetName (مسار محلي / URI)'),
    'batch' => _pick(zh: '批量同目录重链（目录路径）', en: 'Batch relink folder (directory path)', ja: '同フォルダ一括再リンク（フォルダパス）', es: 'Reenlazar carpeta en lote (ruta)', ar: 'إعادة ربط المجلد دفعة واحدة (مسار المجلد)'),
    _ => _pick(zh: '按文件夹递归搜索重连（目录路径）', en: 'Recursive folder search (directory path)', ja: 'フォルダ再帰検索（フォルダパス）', es: 'Búsqueda recursiva en carpeta (ruta)', ar: 'بحث متكرر في المجلد (مسار المجلد)'),
  };

  String get relinkOfflinePrefix => _pick(zh: '离线 · ', en: 'Offline · ', ja: 'オフライン · ', es: 'Sin conexión · ', ar: 'غير متصل · ');
  String get relinkMsgRecursiveCancelled => _pick(zh: '已取消递归搜索，工程未修改', en: 'Recursive search cancelled; project unchanged', ja: '再帰検索をキャンセルしました（プロジェクト未変更）', es: 'Búsqueda recursiva cancelada; proyecto sin cambios', ar: 'تم إلغاء البحث المتكرر؛ لم يتغير المشروع');
  String get relinkMsgFolderPickerFailed => _pick(zh: '无法打开文件夹选择器，请手动输入文件夹路径', en: 'Cannot open folder picker; enter folder path manually', ja: 'フォルダ選択器を開けません；パスを手入力してください', es: 'No se puede abrir el selector de carpetas; escriba la ruta', ar: 'تعذر فتح منتقي المجلدات؛ أدخل مسار المجلد يدوياً');
  String get relinkMsgNotOnTimeline => _pick(zh: '该素材未在当前时间线中使用', en: 'This asset is not used on the current timeline', ja: 'この素材は現在のタイムラインで使用されていません', es: 'Este medio no se usa en la línea de tiempo actual', ar: 'هذا الأصل غير مستخدم في المخطط الزمني الحالي');
  String get relinkMsgLocatedOnTimeline => _pick(zh: '已定位到时间线片段', en: 'Located clip on timeline', ja: 'タイムライン上のクリップへ移動しました', es: 'Clip ubicado en la línea de tiempo', ar: 'تم تحديد المقطع في المخطط الزمني');
  String get relinkErrMismatch => _pick(zh: '重新链接失败：所选文件与原素材不一致（哈希 / 类型 / 时长），素材仍为离线。', en: 'Relink failed: selected file mismatches original (hash / type / duration); asset remains offline.', ja: '再リンク失敗：選択ファイルが原本と不一致（ハッシュ/種別/尺）；オフラインのままです。', es: 'Error al reenlazar: el archivo no coincide (hash / tipo / duración); sigue sin conexión.', ar: 'فشلت إعادة الربط: الملف المحدد لا يطابق الأصل (التجزئة/النوع/المدة)؛ لا يزال غير متصل.');
  String get relinkErrReplaceType => _pick(zh: '替换失败：素材类型不一致，时间线未改动。', en: 'Replace failed: media type mismatch; timeline unchanged.', ja: '置換失敗：素材種別が不一致；タイムライン未変更。', es: 'Error al reemplazar: tipo de medio incompatible; línea de tiempo sin cambios.', ar: 'فشل الاستبدال: عدم تطابق نوع الوسائط؛ لم يتغير المخطط الزمني.');
  String get relinkErrReplaceDuration => _pick(zh: '替换失败：新素材时长不足，会破坏时间线上的片段，时间线未改动。', en: 'Replace failed: new media duration too short for timeline clips; timeline unchanged.', ja: '置換失敗：新素材の尺が不足；タイムライン未変更。', es: 'Error al reemplazar: duración insuficiente; línea de tiempo sin cambios.', ar: 'فشل الاستبدال: مدة الوسائط الجديدة قصيرة جداً؛ لم يتغير المخطط الزمني.');
  String get relinkErrReplaceUnavailable => _pick(zh: '替换失败：所选文件不可用。', en: 'Replace failed: selected file unavailable.', ja: '置換失敗：選択ファイルが利用不可です。', es: 'Error al reemplazar: archivo no disponible.', ar: 'فشل الاستبدال: الملف المحدد غير متاح.');
  String get relinkErrCollectCancelled => _pick(zh: '收纳已取消，素材未登记。', en: 'Media collection cancelled; asset not registered.', ja: '取込をキャンセルしました（未登録）。', es: 'Recolección cancelada; medio no registrado.', ar: 'تم إلغاء الجمع؛ لم يتم تسجيل الأصل.');
  String relinkErrGeneric(String text) => _pick(zh: '操作失败：$text', en: 'Operation failed: $text', ja: '操作失敗：$text', es: 'Operación fallida: $text', ar: 'فشلت العملية: $text');
  String get relinkMsgDraftSwitchedCancel => _pick(zh: '草稿已切换，本次操作已取消', en: 'Draft switched; operation cancelled', ja: '下書きが切り替わったため操作をキャンセルしました', es: 'Borrador cambiado; operación cancelada', ar: 'تم تبديل المسودة؛ أُلغيت العملية');
  String get relinkMsgOpCancelledDiscarded => _pick(zh: '本次操作已取消，结果已丢弃', en: 'Operation cancelled; result discarded', ja: '操作をキャンセルし結果を破棄しました', es: 'Operación cancelada; resultado descartado', ar: 'أُلغيت العملية وتجاهلت النتيجة');
  String relinkMsgRelinked(String name, bool collected) => collected
      ? _pick(zh: '已重新链接 $name（已收纳进工程）', en: 'Relinked $name (collected into project)', ja: '$name を再リンクしました（プロジェクトに取込済）', es: 'Reenlazado $name (recolectado en el proyecto)', ar: 'تمت إعادة ربط $name (تم جمعه في المشروع)')
      : _pick(zh: '已重新链接 $name', en: 'Relinked $name', ja: '$name を再リンクしました', es: 'Reenlazado $name', ar: 'تمت إعادة ربط $name');
  String relinkMsgReplaced(String name, bool collected) => collected
      ? _pick(zh: '已替换 $name（已收纳进工程），时间线片段位置与结构保持不变', en: 'Replaced $name (collected into project); timeline layout preserved', ja: '$name を置換しました（取込済・タイムライン構造維持）', es: 'Reemplazado $name (recolectado); estructura conservada', ar: 'تم استبدال $name (تم جمعه في المشروع) مع الحفاظ على المخطط الزمني')
      : _pick(zh: '已替换 $name，时间线片段位置与结构保持不变', en: 'Replaced $name; timeline layout preserved', ja: '$name を置換しました（タイムライン構造維持）', es: 'Reemplazado $name; estructura conservada', ar: 'تم استبدال $name مع الحفاظ على المخطط الزمني');
  String get relinkMsgNoDirLister => _pick(zh: '此平台未配置目录浏览适配器；无法批量重链', en: 'Directory browser adapter not configured; batch relink unavailable', ja: 'フォルダ一覧アダプタ未設定；一括再リンク不可', es: 'Adaptador de directorios no configurado; sin reenlazado en lote', ar: 'محول استعراض المجلدات غير مهيأ؛ تعذرت إعادة الربط الدفعي');
  String relinkMsgBatchDone(int ok, int rem) => _pick(zh: '批量重链完成：成功 $ok 个，仍离线 $rem 个', en: 'Batch relink done: $ok succeeded, $rem still offline', ja: '一括再リンク完了：成功 $ok 件、未接続 $rem 件', es: 'Reenlazado en lote: $ok ok, $rem aún sin conexión', ar: 'اكتملت إعادة الربط الدفعي: نجح $ok، لا يزال غير متصل $rem');
  String get relinkMsgNoRecursiveScanner => _pick(zh: '此平台未配置递归目录扫描适配器；无法按文件夹递归搜索重连', en: 'Recursive scanner adapter not configured; folder search unavailable', ja: '再帰スキャンアダプタ未設定；フォルダ再帰検索不可', es: 'Escáner recursivo no configurado; búsqueda no disponible', ar: 'محول الفحص المتكرر غير مهيأ؛ البحث في المجلد غير متاح');
  String get relinkMsgRecursiveDraftSwitched => _pick(zh: '草稿已切换，本次递归搜索已取消', en: 'Draft switched; recursive search cancelled', ja: '下書き切替により再帰検索をキャンセルしました', es: 'Borrador cambiado; búsqueda recursiva cancelada', ar: 'تم تبديل المسودة؛ أُلغي البحث المتكرر');
  String get relinkMsgRecursiveProjectChanged => _pick(zh: '工程已变更，本次递归搜索结果已丢弃', en: 'Project changed; recursive search result discarded', ja: 'プロジェクト変更により再帰検索結果を破棄しました', es: 'Proyecto modificado; resultado recursivo descartado', ar: 'تغير المشروع؛ تم تجاهل نتيجة البحث المتكرر');
  String get relinkReasonNotFound => _pick(zh: '未找到同名文件', en: 'No file with matching name found', ja: '同名ファイルが見つかりません', es: 'No se encontró archivo con el mismo nombre', ar: 'لم يُعثر على ملف بنفس الاسم');
  String get relinkReasonShaOk => _pick(zh: 'SHA-256 校验通过', en: 'SHA-256 verified', ja: 'SHA-256 検証合格', es: 'SHA-256 verificado', ar: 'تم التحقق من SHA-256');
  String get relinkReasonProbeOk => _pick(zh: 'Probe 哈希与规格校验通过', en: 'Probe hash & spec verified', ja: 'Probe ハッシュ・仕様検証合格', es: 'Hash y especificaciones Probe verificados', ar: 'تم التحقق من تجزئة ومواصفات Probe');
  String get relinkReasonMultiName => _pick(zh: '同名多项，按名称匹配', en: 'Multiple same-name files; matched by name', ja: '同名複数件・名称一致', es: 'Varios archivos con igual nombre; coincidencia por nombre', ar: 'عدة ملفات بنفس الاسم؛ مطابقة بالاسم');
  String get relinkReasonNameType => _pick(zh: '按名称与类型匹配', en: 'Matched by name & type', ja: '名称と種別で一致', es: 'Coincidencia por nombre y tipo', ar: 'مطابقة بالاسم والنوع');
  String relinkReasonVerifyFailed(bool verifyHash) => verifyHash
      ? _pick(zh: 'SHA-256 或规格校验不匹配', en: 'SHA-256 or spec mismatch', ja: 'SHA-256 または仕様不一致', es: 'Error de SHA-256 o especificaciones', ar: 'عدم تطابق SHA-256 أو المواصفات')
      : _pick(zh: '类型不匹配或文件不可用', en: 'Type mismatch or file unavailable', ja: '種別不一致またはファイル利用不可', es: 'Tipo incompatible o archivo no disponible', ar: 'عدم تطابق النوع أو الملف غير متاح');
  String relinkMsgRecursiveFound(int m, int u) => _pick(zh: '递归搜索完成：匹配 $m 个，仍缺失 $u 个（尚未修改工程，请确认后重连）', en: 'Recursive search done: $m matched, $u missing (project unchanged; confirm to relink)', ja: '再帰検索完了：一致 $m 件、未検出 $u 件（プロジェクト未変更・確定で再接続）', es: 'Búsqueda recursiva: $m coincidencias, $u faltantes (confirme para reenlazar)', ar: 'اكتمل البحث المتكرر: تطابق $m، مفقود $u (أكد لإعادة الربط)');
  String get relinkMsgOpCancelled => _pick(zh: '本次操作已取消', en: 'Operation cancelled', ja: '操作をキャンセルしました', es: 'Operación cancelada', ar: 'تم إلغاء العملية');
  String get relinkMsgPreviewDropped => _pick(zh: '工程已切换或变更，已放弃本次递归重连预览', en: 'Project switched or changed; recursive relink preview discarded', ja: 'プロジェクト切替/変更により再帰再接続プレビューを破棄しました', es: 'Proyecto cambiado; vista previa recursiva descartada', ar: 'تم تبديل/تغيير المشروع؛ تم تجاهل معاينة إعادة الربط');
  String get relinkMsgNoneChecked => _pick(zh: '未勾选任何待重连素材', en: 'No assets selected for relink', ja: '再接続対象の素材が未選択です', es: 'No hay medios seleccionados para reenlazar', ar: 'لم يتم تحديد أي وسائط لإعادة الربط');
  String get relinkMsgConflict => _pick(zh: '所选文件与其他同名离线素材存在重连冲突，请调整勾选或使用单个“重新链接”', en: 'Selected file conflicts with another same-name offline asset; adjust selection or use single Relink', ja: '選択ファイルが他の同名オフライン素材と競合しています；選択を調整するか個別再リンクを使用してください', es: 'Conflicto con otro medio sin conexión del mismo nombre; ajuste la selección o use Reenlazar individual', ar: 'يتعارض الملف المحدد مع أصل غير متصل آخر بنفس الاسم؛ عدّل التحديد أو استخدم إعادة الربط الفردي');
  String get relinkMsgRecursiveCommitCancelled => _pick(zh: '工程已切换或变更，本次递归重连已取消', en: 'Project switched or changed; recursive relink cancelled', ja: 'プロジェクト切替/変更により再帰再接続をキャンセルしました', es: 'Proyecto cambiado; reenlazado recursivo cancelado', ar: 'تم تبديل/تغيير المشروع؛ أُلغيت إعادة الربط المتكررة');
  String relinkMsgRecursiveCommitDone(int ok, int rem) => _pick(zh: '递归重连完成：成功 $ok 个，仍离线 $rem 个', en: 'Recursive relink done: $ok succeeded, $rem still offline', ja: '再帰再接続完了：成功 $ok 件、未接続 $rem 件', es: 'Reenlazado recursivo: $ok ok, $rem aún sin conexión', ar: 'اكتملت إعادة الربط المتكررة: نجح $ok، لا يزال غير متصل $rem');
}
