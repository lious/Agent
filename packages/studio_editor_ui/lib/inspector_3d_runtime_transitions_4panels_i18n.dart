/// Slice C49 (2027-01-01): Strongly-typed 5-locale i18n catalog for 4 panels:
/// - Nerf3dgsL1InspectionPanel
/// - Phase7ModelRuntimeSettingsCard
/// - InspectorRemainingTransitionsControls
/// - InspectorIrisWipeTransitionControls
///
/// Web-safe (no dart:io/ffi/isolate/html, no package:flutter/material.dart, no
/// Color(0x...), no DateTime.now/Timer, no runtimeType.toString).
/// Defaults to zhHans when no [WorkbenchLocaleScope] is present.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_locale.dart';

@immutable
class Inspector3dRuntimeTransitions4PanelsI18n {
  const Inspector3dRuntimeTransitions4PanelsI18n._(this.locale);

  final StudioUiLocale locale;

  static Inspector3dRuntimeTransitions4PanelsI18n of(BuildContext context) {
    final loc =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    return Inspector3dRuntimeTransitions4PanelsI18n._(loc);
  }

  static Inspector3dRuntimeTransitions4PanelsI18n forLocale(
    StudioUiLocale locale,
  ) => Inspector3dRuntimeTransitions4PanelsI18n._(locale);

  bool get isZh => locale == StudioUiLocale.zhHans;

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

  // ===========================================================================
  // 1. Nerf3dgsL1InspectionPanel
  // ===========================================================================

  String get nerfTitle => _pick(
    zh: 'NeRF / 3DGS 元数据检视（L1）',
    en: 'NeRF / 3DGS Metadata Inspection (L1)',
    ja: 'NeRF / 3DGS メタデータ検査（L1）',
    es: 'Inspección de metadatos NeRF / 3DGS (L1)',
    ar: 'فحص بيانات NeRF / 3DGS الوصفية (L1)',
  );

  String get nerfScope => _pick(
    zh: '仅读取 PLY 头 / NeRF 清单的声明式元数据（格式、顶点数、高斯属性、包围盒、相机环）。不加载权重、不联网、不渲染。',
    en: 'Reads declarative PLY header / NeRF manifest metadata only (format, vertex count, splat properties, bounds, camera rig). No weight downloads, network calls, or rendering.',
    ja: 'PLY ヘッダー / NeRF マニフェストの宣言的メタデータ（形式・頂点数・ガウス属性・バウンディングボックス・カメラリグ）のみを読み取ります。重みの読み込み・通信・描画は行いません。',
    es: 'Lee solo metadatos declarativos de encabezados PLY / manifiestos NeRF (formato, vértices, atributos gaussianos, límites y cámara). Sin descargar pesos, sin red y sin renderizado.',
    ar: 'يقرأ البيانات الوصفية التصريحية لترويسة PLY أو بيان NeRF فقط (التنسيق، عدد الرؤوس، خصائص الغاوس، الحدود، وحلقة الكاميرا). دون تحميل أوزان أو اتصال شبكي أو تصيير.',
  );

  String nerfRefusalBannerTitle(String code) => _pick(
    zh: 'NeRF/3DGS 运行时未开放 · $code',
    en: 'NeRF/3DGS runtime unavailable · $code',
    ja: 'NeRF/3DGS ランタイム未開放 · $code',
    es: 'Entorno de ejecución NeRF/3DGS no disponible · $code',
    ar: 'بيئة تشغيل NeRF/3DGS غير متاحة · $code',
  );

  String get nerfRefusalBannerSubtitle => _pick(
    zh: 'L2 GPU 高斯溅射光栅 / 神经场推理尚未接入；上方 L0 为 3D 线框 / 受限 glTF 预览，不是 NeRF/3DGS。nerfOr3dgsOpened = false。',
    en: 'L2 GPU Gaussian splat rasterizer / neural field inference is not wired; L0 above is a 3D wireframe / restricted glTF preview, not NeRF/3DGS. nerfOr3dgsOpened = false.',
    ja: 'L2 GPU ガウススプラット描画 / ニューラル場推論は未接続です。上部の L0 は 3D ワイヤーフレーム / 制限付き glTF プレビューであり、NeRF/3DGS ではありません。nerfOr3dgsOpened = false。',
    es: 'El rasterizador GPU L2 de splats gaussianos / inferencia neural no está conectado; L0 arriba es una vista previa 3D wireframe / glTF restringida, no NeRF/3DGS. nerfOr3dgsOpened = false.',
    ar: 'لم يتم توصيل مُصيّر L2 GPU للغاوس أو الاستدلال العصبي بعد؛ L0 أعلاه هو معاينة هيكل ثلاثي الأبعاد / glTF محدودة وليس NeRF/3DGS. nerfOr3dgsOpened = false.',
  );

  String nerfOpenedLine(bool opened) => _pick(
    zh: 'nerfOr3dgsOpened：$opened',
    en: 'nerfOr3dgsOpened: $opened',
    ja: 'nerfOr3dgsOpened：$opened',
    es: 'nerfOr3dgsOpened: $opened',
    ar: 'nerfOr3dgsOpened: $opened',
  );

  String get nerfTierL0 => _pick(
    zh: 'L0：3D 线框 / 受限 glTF 预览',
    en: 'L0: 3D wireframe / restricted glTF preview',
    ja: 'L0：3D ワイヤーフレーム / 制限付き glTF プレビュー',
    es: 'L0: Vista previa 3D wireframe / glTF restringida',
    ar: 'L0: معاينة هيكل ثلاثي الأبعاد / glTF محدودة',
  );

  String get nerfTierL1 => _pick(
    zh: 'L1：元数据检视（本面板）',
    en: 'L1: Metadata inspection (this panel)',
    ja: 'L1：メタデータ検査（本パネル）',
    es: 'L1: Inspección de metadatos (este panel)',
    ar: 'L1: فحص البيانات الوصفية (هذه اللوحة)',
  );

  String get nerfTierL2 => _pick(
    zh: 'L2：GPU splat 光栅 · 未开放',
    en: 'L2: GPU splat raster · Unavailable',
    ja: 'L2：GPU スプラット描画 · 未開放',
    es: 'L2: Rasterizado GPU splat · No disponible',
    ar: 'L2: تصيير GPU splat · غير متاح',
  );

  String get nerfPasteLabel => _pick(
    zh: '粘贴 PLY 头 / 3DGS PLY / NeRF 清单（JSON）文本',
    en: 'Paste PLY header / 3DGS PLY / NeRF manifest (JSON) text',
    ja: 'PLY ヘッダー / 3DGS PLY / NeRF マニフェスト（JSON）を貼り付け',
    es: 'Pegar texto de encabezado PLY / 3DGS PLY / manifiesto NeRF (JSON)',
    ar: 'الصق نص ترويسة PLY / 3DGS PLY / بيان NeRF (JSON)',
  );

  String get nerfCameraRigLabel => _pick(
    zh: '可选：旁路相机环 JSON（transforms.json）',
    en: 'Optional: sidecar camera rig JSON (transforms.json)',
    ja: '任意：サイドカーカメラリグ JSON（transforms.json）',
    es: 'Opcional: JSON de cámara auxiliar (transforms.json)',
    ar: 'اختياري: ملف JSON لحلقة الكاميرا الجانبية (transforms.json)',
  );

  String get nerfInspectButton => _pick(
    zh: '检视元数据',
    en: 'Inspect Metadata',
    ja: 'メタデータを検査',
    es: 'Inspeccionar metadatos',
    ar: 'فحص البيانات الوصفية',
  );

  String get nerfPickButton => _pick(
    zh: '从宿主选择器读取',
    en: 'Load from Host Picker',
    ja: 'ホスト選択から読み込む',
    es: 'Cargar desde selector del host',
    ar: 'تحميل من منتقي المضيف',
  );

  String get nerfClearButton => _pick(
    zh: '清空',
    en: 'Clear',
    ja: 'クリア',
    es: 'Limpiar',
    ar: 'مسح',
  );

  String get nerfNoPickerHint => _pick(
    zh: '宿主未注入文件选择器：请在上方粘贴文本（Web 安全回退）。',
    en: 'No host file picker injected: paste text above (Web-safe fallback).',
    ja: 'ホスト側ファイル選択が未注入です：上欄にテキストを貼り付けてください（Web 安全フォールバック）。',
    es: 'No hay selector de archivos del host: pega el texto arriba (respaldo seguro para Web).',
    ar: 'لم يتم حقن منتقي ملفات من المضيف: الصق النص أعلاه (بديل آمن للويب).',
  );

  String get nerfPreviewNeuralAction => _pick(
    zh: '预览神经画面',
    en: 'Preview neural frame',
    ja: 'ニューラル画面プレビュー',
    es: 'Previsualizar escena neural',
    ar: 'معاينة المشهد العصبي',
  );

  String get nerfPreviewNeuralButton => _pick(
    zh: '预览神经画面（不可用）',
    en: 'Preview Neural (Unavailable)',
    ja: 'ニューラルプレビュー（利用不可）',
    es: 'Previsualizar neural (no disponible)',
    ar: 'معاينة عصبية (غير متاحة)',
  );

  String get nerfExportNeuralAction => _pick(
    zh: '导出烧录神经画面',
    en: 'Export neural frame',
    ja: 'ニューラル画面書き出し',
    es: 'Exportar escena neural',
    ar: 'تصدير المشهد العصبي',
  );

  String get nerfExportNeuralButton => _pick(
    zh: '导出烧录（不可用）',
    en: 'Export Neural (Unavailable)',
    ja: '書き出し（利用不可）',
    es: 'Exportar neural (no disponible)',
    ar: 'تصدير عصبي (غير متاح)',
  );

  String get nerfSourceHostPicker => _pick(
    zh: '宿主选择器',
    en: 'Host picker',
    ja: 'ホスト選択',
    es: 'Selector del host',
    ar: 'منتقي المضيف',
  );

  String get nerfSourceInlinePaste => _pick(
    zh: '内联粘贴',
    en: 'Inline paste',
    ja: 'インライン貼り付け',
    es: 'Pegado en línea',
    ar: 'لصق مضمّن',
  );

  String nerfBadgeRuntimeUnavailable() => _pick(
    zh: '运行时未开放',
    en: 'Runtime unavailable',
    ja: 'ランタイム未開放',
    es: 'Entorno no disponible',
    ar: 'التشغيل غير متاح',
  );

  String nerfBadgeRefused() => _pick(
    zh: '检视拒绝',
    en: 'Inspection refused',
    ja: '検査拒否',
    es: 'Inspección rechazada',
    ar: 'رُفض الفحص',
  );

  String nerfBadgeInspected(String kindName) => _pick(
    zh: '已检视 · $kindName',
    en: 'Inspected · $kindName',
    ja: '検査済み · $kindName',
    es: 'Inspeccionado · $kindName',
    ar: 'تم الفحص · $kindName',
  );

  String nerfBadgeReady() => _pick(
    zh: 'L1 就绪',
    en: 'L1 Ready',
    ja: 'L1 準備完了',
    es: 'L1 Listo',
    ar: 'L1 جاهز',
  );

  String nerfRefusedStatus(String code) => _pick(
    zh: '检视被拒绝：$code',
    en: 'Inspection refused: $code',
    ja: '検査が拒否されました：$code',
    es: 'Inspección rechazada: $code',
    ar: 'تم رفض الفحص: $code',
  );

  String nerfPickerFailedStatus(String code) => _pick(
    zh: '宿主选择器读取失败：$code；工程未改动',
    en: 'Host picker read failed: $code; project unchanged',
    ja: 'ホスト選択の読み込みに失敗：$code（プロジェクト未変更）',
    es: 'Error al leer del selector del host: $code; proyecto sin cambios',
    ar: 'فشل القراءة من منتقي المضيف: $code؛ لم يتغير المشروع',
  );

  String nerfEmptyInputStatus(String code) => _pick(
    zh: '未提供内容：请粘贴 PLY 头 / NeRF 清单文本（$code）',
    en: 'No content provided: paste PLY header / NeRF manifest text ($code)',
    ja: '入力が空です：PLY ヘッダー / NeRF マニフェストを貼り付けてください（$code）',
    es: 'Sin contenido: pega texto de encabezado PLY / manifiesto NeRF ($code)',
    ar: 'لم يتم إدخال محتوى: الصق نص ترويسة PLY أو بيان NeRF ($code)',
  );

  String nerfRuntimeRefusalStatus(String action, String code, String rawMessage) {
    if (isZh) return rawMessage;
    return _pick(
      zh: rawMessage,
      en: '$action refused: $code (L2 GPU neural runtime not enabled; project unchanged)',
      ja: '$action は拒否されました：$code（L2 GPU ニューラルランタイム未開放・プロジェクト未変更）',
      es: '$action rechazado: $code (entorno GPU neural L2 no habilitado; proyecto sin cambios)',
      ar: 'تم رفض $action: $code (بيئة L2 GPU العصبية غير مفعّلة؛ لم يتغير المشروع)',
    );
  }

  String get nerfReportHeading => _pick(
    zh: '检视结果',
    en: 'Inspection Result',
    ja: '検査結果',
    es: 'Resultado de inspección',
    ar: 'نتيجة الفحص',
  );

  String get nerfWarningsHeading => _pick(
    zh: '提示：',
    en: 'Notes:',
    ja: '注意：',
    es: 'Notas:',
    ar: 'ملاحظات:',
  );

  String nerfRowSource(String label) => _pick(
    zh: '来源：$label',
    en: 'Source: $label',
    ja: 'ソース：$label',
    es: 'Origen: $label',
    ar: 'المصدر: $label',
  );

  String nerfRowKind(String zhLabel, String kindName) => _pick(
    zh: '分类：$zhLabel（$kindName）',
    en: 'Kind: $kindName',
    ja: '分類：$kindName',
    es: 'Tipo: $kindName',
    ar: 'النوع: $kindName',
  );

  String nerfRowRefusalCode(String code) => _pick(
    zh: '检视拒绝码：$code',
    en: 'Refusal code: $code',
    ja: '拒否コード：$code',
    es: 'Código de rechazo: $code',
    ar: 'رمز الرفض: $code',
  );

  String nerfRowPlyFormat(String format) => _pick(
    zh: 'PLY 格式：$format',
    en: 'PLY format: $format',
    ja: 'PLY 形式：$format',
    es: 'Formato PLY: $format',
    ar: 'تنسيق PLY: $format',
  );

  String nerfRowVertexCount(int count) => _pick(
    zh: '顶点数 vertexCount：$count',
    en: 'Vertices (vertexCount): $count',
    ja: '頂点数 vertexCount：$count',
    es: 'Vértices (vertexCount): $count',
    ar: 'عدد الرؤوس (vertexCount): $count',
  );

  String nerfRowVertexProps(int len, String joined) => _pick(
    zh: '顶点属性（$len）：$joined',
    en: 'Vertex properties ($len): $joined',
    ja: '頂点属性（$len）：$joined',
    es: 'Propiedades de vértice ($len): $joined',
    ar: 'خصائص الرؤوس ($len): $joined',
  );

  String nerfRowDetectedSplat(String joined) => _pick(
    zh: '检出高斯属性：$joined',
    en: 'Detected splat properties: $joined',
    ja: '検出されたガウス属性：$joined',
    es: 'Propiedades gaussianas detectadas: $joined',
    ar: 'خصائص الغاوس المكتشفة: $joined',
  );

  String nerfRowMissingSplat(String joined) => _pick(
    zh: '缺少高斯属性：$joined',
    en: 'Missing splat properties: $joined',
    ja: '不足しているガウス属性：$joined',
    es: 'Propiedades gaussianas faltantes: $joined',
    ar: 'خصائص الغاوس المفقودة: $joined',
  );

  String nerfRowShRest(int count) => _pick(
    zh: 'SH 高阶系数 f_rest_*：$count',
    en: 'SH higher-order f_rest_*: $count',
    ja: 'SH 高次係数 f_rest_*：$count',
    es: 'Coeficientes SH f_rest_*: $count',
    ar: 'معاملات SH العليا f_rest_*: $count',
  );

  String nerfRowBounds(int sampleCount, String bounds) => _pick(
    zh: '包围盒（$sampleCount 顶点）：$bounds',
    en: 'Bounding box ($sampleCount vertices): $bounds',
    ja: 'バウンディングボックス（$sampleCount 頂点）：$bounds',
    es: 'Caja delimitadora ($sampleCount vértices): $bounds',
    ar: 'صندوق الإحاطة ($sampleCount رأس): $bounds',
  );

  String nerfRowCameraRig(int frameCount, double? angleX) {
    final angleSuffix = angleX == null
        ? ''
        : (isZh
              ? '，camera_angle_x ${angleX.toStringAsFixed(4)}'
              : ', camera_angle_x ${angleX.toStringAsFixed(4)}');
    return _pick(
      zh: '相机环：$frameCount 帧$angleSuffix',
      en: 'Camera rig: $frameCount frames$angleSuffix',
      ja: 'カメラリグ：$frameCount フレーム$angleSuffix',
      es: 'Cámara: $frameCount fotogramas$angleSuffix',
      ar: 'حلقة الكاميرا: $frameCount إطار$angleSuffix',
    );
  }

  String nerfRowRuntimeAvailable(bool available) => _pick(
    zh: '运行时可用 runtimeAvailable：$available',
    en: 'Runtime available (runtimeAvailable): $available',
    ja: 'ランタイム利用可能 runtimeAvailable：$available',
    es: 'Entorno disponible (runtimeAvailable): $available',
    ar: 'التشغيل متاح (runtimeAvailable): $available',
  );

  // ===========================================================================
  // 2. Phase7ModelRuntimeSettingsCard
  // ===========================================================================

  String get p7Title => _pick(
    zh: '本地模型与跨端算力路由',
    en: 'Local Model & Cross-Device Compute Routing',
    ja: 'ローカルモデルとクロスデバイス計算ルーティング',
    es: 'Modelo local y enrutamiento de cómputo multidispositivo',
    ar: 'النماذج المحلية وتوجيه الحوسبة عبر الأجهزة',
  );

  String get p7HonestyBadge => _pick(
    zh: '说明：此处展示 7.03/8.03/9.04 决策与调度契约；不下载权重，不声称真机 CoreML/DirectML/NNAPI 或多设备网络传输已验证。',
    en: 'Note: displays 7.03/8.03/9.04 routing and scheduling contracts; no model weights are downloaded and physical CoreML/DirectML/NNAPI or cross-device network transfer is not verified here.',
    ja: '注：ここでは 7.03/8.03/9.04 の判定・スケジュール契約を表示します。重みのダウンロードは行わず、実機の CoreML/DirectML/NNAPI や複数端末ネットワーク転送の検証済みは主張しません。',
    es: 'Nota: muestra contratos de decisión y programación 7.03/8.03/9.04; no descarga pesos ni afirma verificación en CoreML/DirectML/NNAPI real o transferencia de red multidispositivo.',
    ar: 'ملاحظة: يعرض هذا الجزء عقود القرار والجدولة 7.03/8.03/9.04؛ لا يتم تنزيل أوزان النماذج ولا يُدّعى التحقق الفعلي من CoreML/DirectML/NNAPI أو النقل الشبكي بين الأجهزة.',
  );

  String get p7PlatformHeading => _pick(
    zh: '运行平台与同伴模拟',
    en: 'Runtime Platform & Peer Simulation',
    ja: '実行プラットフォームとピア模擬',
    es: 'Plataforma de ejecución y simulación de pares',
    ar: 'منصة التشغيل ومحاكاة الأقران',
  );

  String p7CurrentPlatform(String platformName, String uxKindName) => _pick(
    zh: '当前平台：$platformName（由 UX $uxKindName 映射；真机后端尚未实机验证）',
    en: 'Current platform: $platformName (mapped from UX $uxKindName; physical backend not device-verified)',
    ja: '現在のプラットフォーム：$platformName（UX $uxKindName からマッピング；実機バックエンド未検証）',
    es: 'Plataforma actual: $platformName (mapeada desde UX $uxKindName; backend físico no verificado en dispositivo)',
    ar: 'المنصة الحالية: $platformName (مُحالة من UX $uxKindName؛ لم يتم التحقق من الواجهة الخلفية على جهاز فعلي)',
  );

  String get p7SimulatePeerTitle => _pick(
    zh: '模拟在线桌面同伴（remotePeerOffload）',
    en: 'Simulate online desktop peer (remotePeerOffload)',
    ja: 'オンラインデスクトップピアを模擬（remotePeerOffload）',
    es: 'Simular par de escritorio en línea (remotePeerOffload)',
    ar: 'محاكاة قرين سطح مكتب متصل (remotePeerOffload)',
  );

  String get p7SimulatePeerSubtitle => _pick(
    zh: 'Web 或资源不足时可查看跨端卸载路由；关闭后展示无同伴诚实降级。',
    en: 'Preview cross-device offload routing on Web or constrained devices; disable to inspect honest no-peer fallback.',
    ja: 'Web やリソース不足時のクロスデバイスオフロード経路を確認できます。オフにするとピア不在時の誠実なフォールバックを表示します。',
    es: 'Permite revisar el enrutamiento de descarga en Web o recursos limitados; al desactivarlo muestra la degradación honesta sin par.',
    ar: 'يعرض توجيه التفريغ عبر الأجهزة على الويب أو عند محدودية الموارد؛ إيقافه يعرض التراجع الصريح عند غياب الأقران.',
  );

  String get p7RoutingHeading => _pick(
    zh: '算力路由推荐（ASR / 视觉追踪）',
    en: 'Compute Route Recommendations (ASR / Vision Tracking)',
    ja: '計算ルート推奨（ASR / 視覚トラッキング）',
    es: 'Recomendaciones de ruta de cómputo (ASR / seguimiento visual)',
    ar: 'توصيات توجيه الحوسبة (ASR / التتبع البصري)',
  );

  String get p7AsrRouteLabel => _pick(
    zh: 'ASR 推荐路由',
    en: 'ASR Recommended Route',
    ja: 'ASR 推奨ルート',
    es: 'Ruta recomendada de ASR',
    ar: 'مسار ASR الموصى به',
  );

  String get p7VisionRouteLabel => _pick(
    zh: '视觉追踪推荐路由',
    en: 'Vision Tracking Recommended Route',
    ja: '視覚トラッキング推奨ルート',
    es: 'Ruta recomendada de seguimiento visual',
    ar: 'مسار التتبع البصري الموصى به',
  );

  String get p7CacheHeading => _pick(
    zh: '缓存预算 LRU、下载规划与租约（8.03）',
    en: 'Cache Budget LRU, Download Plan & Lease (8.03)',
    ja: 'キャッシュ予算 LRU・ダウンロード計画・リース（8.03）',
    es: 'Presupuesto de caché LRU, plan de descarga y concesión (8.03)',
    ar: 'ميزانية الذاكرة المؤقتة LRU وخطة التنزيل والتأجير (8.03)',
  );

  String get p7LruPreviewLabel => _pick(
    zh: '磁盘预算 LRU 淘汰预览',
    en: 'Disk Budget LRU Eviction Preview',
    ja: 'ディスク予算 LRU 退避プレビュー',
    es: 'Vista previa de desalojo LRU por presupuesto de disco',
    ar: 'معاينة إخلاء LRU لميزانية القرص',
  );

  String get p7DownloadPlanLabel => _pick(
    zh: '断点校验下载规划（8.03）',
    en: 'Resumable Verified Download Plan (8.03)',
    ja: 'レジューム検証ダウンロード計画（8.03）',
    es: 'Plan de descarga reanudable y verificada (8.03)',
    ar: 'خطة التنزيل القابل للاستئناف والتحقق (8.03)',
  );

  String get p7OffloadLeaseLabel => _pick(
    zh: '同会话跨端卸载租约（8.03）',
    en: 'Same-Session Cross-Device Offload Lease (8.03)',
    ja: '同一セッション クロスデバイスオフロードリース（8.03）',
    es: 'Concesión de descarga multidispositivo en misma sesión (8.03)',
    ar: 'عقد تفريغ عبر الأجهزة ضمن الجلسة نفسها (8.03)',
  );

  String get p7NoPeersSummary => _pick(
    zh: '无在线桌面同伴；本地不可用时将诚实降级（真机网络传输未验证）。',
    en: 'No online desktop peer; falls back honestly when local backend is unavailable (physical network transfer not verified).',
    ja: 'オンラインデスクトップピアなし；ローカル不可時は誠実にフォールバックします（実機ネットワーク転送未検証）。',
    es: 'Sin par de escritorio en línea; degradación honesta si el backend local no está disponible (transferencia de red física no verificada).',
    ar: 'لا يوجد قرين سطح مكتب متصل؛ يتم التراجع بوضوح عند تعذر التشغيل المحلي (النقل الشبكي الفعلي غير متحقق منه).',
  );

  String p7PeersReadySummary(String peersList) => _pick(
    zh: 'peers=$peersList · lease 心跳协议已就绪（真机传输未验证）。',
    en: 'peers=$peersList · lease heartbeat contract ready (physical transport not verified).',
    ja: 'peers=$peersList · lease ハートビート契約準備完了（実機転送未検証）。',
    es: 'peers=$peersList · contrato de latido de concesión listo (transporte físico no verificado).',
    ar: 'peers=$peersList · عقد نبض التأجير جاهز (النقل الفعلي غير متحقق منه).',
  );

  String get p7HandoffHeading => _pick(
    zh: '跨端断点接力状态（9.04）',
    en: 'Cross-Device Checkpoint Handoff Status (9.04)',
    ja: 'クロスデバイス チェックポイント引き継ぎ状態（9.04）',
    es: 'Estado de relevo con punto de control multidispositivo (9.04)',
    ar: 'حالة تسليم نقاط التوقف عبر الأجهزة (9.04)',
  );

  String p7HandoffSimChip(bool enabled) => enabled
      ? _pick(
          zh: '模拟在线同伴：开',
          en: 'Simulate online peer: ON',
          ja: 'オンラインピア模擬：オン',
          es: 'Simular par en línea: SÍ',
          ar: 'محاكاة قرين متصل: مفعّل',
        )
      : _pick(
          zh: '模拟在线同伴：关',
          en: 'Simulate online peer: OFF',
          ja: 'オンラインピア模擬：オフ',
          es: 'Simular par en línea: NO',
          ar: 'محاكاة قرين متصل: متوقف',
        );

  String get p7HandoffRefreshButton => _pick(
    zh: '刷新断点接力状态',
    en: 'Refresh Handoff Status',
    ja: '引き継ぎ状態を更新',
    es: 'Actualizar estado de relevo',
    ar: 'تحديث حالة التسليم',
  );

  String get p7HandoffNotRefreshed => _pick(
    zh: '尚未刷新。无在线同伴时进入 handoffPending / NO_ELIGIBLE_PEER 并保留检查点。',
    en: 'Not refreshed yet. Without an online peer, enters handoffPending / NO_ELIGIBLE_PEER while preserving checkpoints.',
    ja: '未更新です。オンラインピア不在時はチェックポイントを保持したまま handoffPending / NO_ELIGIBLE_PEER に移行します。',
    es: 'Aún sin actualizar. Sin par en línea, entra en handoffPending / NO_ELIGIBLE_PEER conservando los puntos de control.',
    ar: 'لم يتم التحديث بعد. عند غياب قرين متصل يدخل في handoffPending / NO_ELIGIBLE_PEER مع حفظ نقاط التوقف.',
  );

  String p7HandoffSummary({
    required String statusName,
    required String ownerPeerId,
    required int progressPct,
    required String wireCode,
    required bool pending,
    required String reasonZh,
  }) {
    if (isZh) {
      return '跨端断点接力：status=$statusName · '
          'owner=$ownerPeerId · '
          'progress=$progressPct% · '
          'code=$wireCode · '
          '${pending ? "诚实挂起并保留检查点" : "已分配/可接管"} · $reasonZh';
    }
    final stateLabel = pending
        ? _pick(
            zh: '诚实挂起并保留检查点',
            en: 'honestly pending with checkpoint preserved',
            ja: 'チェックポイント保持で待機中',
            es: 'en espera honesta con punto de control conservado',
            ar: 'معلّق بوضوح مع حفظ نقطة التوقف',
          )
        : _pick(
            zh: '已分配/可接管',
            en: 'assigned / handoff-ready',
            ja: '割り当て済み / 引き継ぎ可能',
            es: 'asignado / listo para relevo',
            ar: 'مُخصّص / جاهز للاستلام',
          );
    final prefix = _pick(
      zh: '跨端断点接力',
      en: 'Cross-device handoff',
      ja: 'クロスデバイス引き継ぎ',
      es: 'Relevo multidispositivo',
      ar: 'التسليم عبر الأجهزة',
    );
    return '$prefix: status=$statusName · owner=$ownerPeerId · '
        'progress=$progressPct% · code=$wireCode · $stateLabel';
  }

  String p7RouteNote(String availabilityName, String reasonZh) {
    if (isZh) return reasonZh;
    return _pick(
      zh: reasonZh,
      en: 'Contract route status: $availabilityName (weights not downloaded; device backend unverified).',
      ja: '契約ルート状態：$availabilityName（重み未取得・実機バックエンド未検証）。',
      es: 'Estado de ruta contractual: $availabilityName (pesos no descargados; backend físico sin verificar).',
      ar: 'حالة مسار العقد: $availabilityName (لم تُنزّل الأوزان؛ لم يُتحقق من الواجهة الفعلية).',
    );
  }

  String p7EvictionNote(bool canProceed, String wireCode, String reasonZh) {
    if (isZh) return reasonZh;
    return _pick(
      zh: reasonZh,
      en: canProceed
          ? 'Budget check passed ($wireCode).'
          : 'Budget check blocked ($wireCode).',
      ja: canProceed
          ? '予算チェック通過（$wireCode）。'
          : '予算チェックで保留（$wireCode）。',
      es: canProceed
          ? 'Verificación de presupuesto aprobada ($wireCode).'
          : 'Verificación de presupuesto bloqueada ($wireCode).',
      ar: canProceed
          ? 'اجتاز فحص الميزانية ($wireCode).'
          : 'توقف عند فحص الميزانية ($wireCode).',
    );
  }

  String p7DownloadNote(bool canProceed, int chunks, String reasonZh) {
    if (isZh) return reasonZh;
    return _pick(
      zh: reasonZh,
      en: canProceed
          ? 'Resumable plan ready ($chunks chunks; no network download executed).'
          : 'Download plan exceeds disk budget ($chunks chunks).',
      ja: canProceed
          ? 'レジューム計画準備完了（$chunks チャンク；実通信なし）。'
          : 'ディスク予算超過のため保留（$chunks チャンク）。',
      es: canProceed
          ? 'Plan reanudable listo ($chunks fragmentos; sin descarga de red).'
          : 'El plan excede el presupuesto de disco ($chunks fragmentos).',
      ar: canProceed
          ? 'خطة الاستئناف جاهزة ($chunks أجزاء؛ دون تنزيل شبكي فعلي).'
          : 'تتجاوز الخطة ميزانية القرص ($chunks أجزاء).',
    );
  }

  // ===========================================================================
  // 3. InspectorRemainingTransitionsControls
  // ===========================================================================

  String get dissolveTitle => _pick(
    zh: '交叉叠化转场（Dissolve）',
    en: 'Cross Dissolve Transition',
    ja: 'クロスディゾルブ（Dissolve）',
    es: 'Transición de disolución (Dissolve)',
    ar: 'انتقال التلاشي المتقاطع (Dissolve)',
  );

  String get lumaWipeTitle => _pick(
    zh: '亮度划像转场（Luma Wipe）',
    en: 'Luma Wipe Transition',
    ja: 'ルマワイプ（Luma Wipe）',
    es: 'Transición de barrido de luminancia (Luma Wipe)',
    ar: 'انتقال مسح الإضاءة (Luma Wipe)',
  );

  String get clockWipeTitle => _pick(
    zh: '时钟划像转场（G10 Clock Wipe）',
    en: 'Clock Wipe Transition (G10)',
    ja: 'クロックワイプ（G10 Clock Wipe）',
    es: 'Transición de barrido de reloj (G10 Clock Wipe)',
    ar: 'انتقال مسح الساعة (G10 Clock Wipe)',
  );

  String get zoomTransitionTitle => _pick(
    zh: '缩放转场（G11 Zoom Transition）',
    en: 'Zoom Transition (G11)',
    ja: 'ズームトランジション（G11 Zoom）',
    es: 'Transición de zoom (G11 Zoom)',
    ar: 'انتقال التكبير والتصغير (G11 Zoom)',
  );

  String get beforeFramesLabel => _pick(
    zh: '前段帧数',
    en: 'Before frames',
    ja: '前半フレーム',
    es: 'Fotogramas previos',
    ar: 'إطارات قبل القطع',
  );

  String get afterFramesLabel => _pick(
    zh: '后段帧数',
    en: 'After frames',
    ja: '後半フレーム',
    es: 'Fotogramas posteriores',
    ar: 'إطارات بعد القطع',
  );

  String softnessLabel(double value) => _pick(
    zh: '柔边 ${value.toStringAsFixed(2)}',
    en: 'Softness ${value.toStringAsFixed(2)}',
    ja: 'ソフトエッジ ${value.toStringAsFixed(2)}',
    es: 'Suavizado ${value.toStringAsFixed(2)}',
    ar: 'نعومة الحافة ${value.toStringAsFixed(2)}',
  );

  String get invertLumaLabel => _pick(
    zh: '反转亮度方向',
    en: 'Invert luma direction',
    ja: '輝度方向を反転',
    es: 'Invertir dirección de luminancia',
    ar: 'عكس اتجاه الإضاءة',
  );

  String clockDirectionLabel(String dir) => dir == 'clockwise'
      ? _pick(
          zh: '顺时针',
          en: 'Clockwise',
          ja: '時計回り',
          es: 'Sentido horario',
          ar: 'باتجاه عقارب الساعة',
        )
      : _pick(
          zh: '逆时针',
          en: 'Counter-clockwise',
          ja: '反時計回り',
          es: 'Sentido antihorario',
          ar: 'عكس عقارب الساعة',
        );

  String zoomModeLabel(String mode) => mode == 'zoomIn'
      ? _pick(
          zh: '拉近放大',
          en: 'Zoom in',
          ja: 'ズームイン',
          es: 'Acercar',
          ar: 'تكبير',
        )
      : _pick(
          zh: '拉远缩小',
          en: 'Zoom out',
          ja: 'ズームアウト',
          es: 'Alejar',
          ar: 'تصغير',
        );

  String transitionStatusBadge(bool active, String activeDetail) => active
      ? _pick(
          zh: '已启用 · $activeDetail',
          en: 'Active · $activeDetail',
          ja: '有効 · $activeDetail',
          es: 'Activo · $activeDetail',
          ar: 'مفعّل · $activeDetail',
        )
      : _pick(
          zh: '未添加',
          en: 'Not added',
          ja: '未追加',
          es: 'Sin añadir',
          ar: 'غير مضاف',
        );

  String transitionApplyButton(bool hasExisting) => hasExisting
      ? _pick(
          zh: '更新转场',
          en: 'Update Transition',
          ja: 'トランジション更新',
          es: 'Actualizar transición',
          ar: 'تحديث الانتقال',
        )
      : _pick(
          zh: '应用转场',
          en: 'Apply Transition',
          ja: 'トランジション適用',
          es: 'Aplicar transición',
          ar: 'تطبيق الانتقال',
        );

  String get transitionRemoveButton => _pick(
    zh: '移除',
    en: 'Remove',
    ja: '削除',
    es: 'Quitar',
    ar: 'إزالة',
  );

  // ===========================================================================
  // 4. InspectorIrisWipeTransitionControls
  // ===========================================================================

  String get irisTitle => _pick(
    zh: '圆形虹膜擦除（Iris Wipe）studio.fx/irisWipeTransition@1.0.0',
    en: 'Circular Iris Wipe (studio.fx/irisWipeTransition@1.0.0)',
    ja: '円形アイリスワイプ（studio.fx/irisWipeTransition@1.0.0）',
    es: 'Barrido iris circular (studio.fx/irisWipeTransition@1.0.0)',
    ar: 'مسح القزحية الدائري (studio.fx/irisWipeTransition@1.0.0)',
  );

  String irisModeLabel(String mode) => mode == 'close'
      ? _pick(
          zh: '中心收合（close）',
          en: 'Close inward (close)',
          ja: '中央へ閉じる（close）',
          es: 'Cerrar al centro (close)',
          ar: 'إغلاق نحو المركز (close)',
        )
      : _pick(
          zh: '中心展开（open）',
          en: 'Open outward (open)',
          ja: '中央から開く（open）',
          es: 'Abrir desde el centro (open)',
          ar: 'فتح من المركز (open)',
        );

  String irisModeShortLabel(String mode) => mode == 'close'
      ? _pick(
          zh: '中心收合',
          en: 'Close',
          ja: '閉じる',
          es: 'Cerrar',
          ar: 'إغلاق',
        )
      : _pick(
          zh: '中心展开',
          en: 'Open',
          ja: '開く',
          es: 'Abrir',
          ar: 'فتح',
        );

  String get irisNoClipSelected => _pick(
    zh: '未选中片段',
    en: 'No clip selected',
    ja: 'クリップ未選択',
    es: 'Ningún clip seleccionado',
    ar: 'لم يتم تحديد أي مقطع',
  );

  String irisClipPair(String leftId, String? rightId) {
    final right = rightId ??
        _pick(
          zh: '无相邻片段',
          en: 'No adjacent clip',
          ja: '隣接クリップなし',
          es: 'Sin clip adyacente',
          ar: 'لا يوجد مقطع مجاور',
        );
    return _pick(
      zh: '左片段：$leftId → 右片段：$right',
      en: 'Left clip: $leftId -> Right clip: $right',
      ja: '左クリップ：$leftId → 右クリップ：$right',
      es: 'Clip izquierdo: $leftId -> Clip derecho: $right',
      ar: 'المقطع الأيسر: $leftId -> المقطع الأيمن: $right',
    );
  }

  String irisCurrentState(String? appliedMode) => appliedMode != null
      ? _pick(
          zh: '当前切点：圆形虹膜擦除 · ${irisModeLabel(appliedMode)}',
          en: 'Current cut: Iris Wipe · ${irisModeLabel(appliedMode)}',
          ja: '現在のカット点：アイリスワイプ · ${irisModeLabel(appliedMode)}',
          es: 'Corte actual: Barrido iris · ${irisModeLabel(appliedMode)}',
          ar: 'القطع الحالي: مسح القزحية · ${irisModeLabel(appliedMode)}',
        )
      : _pick(
          zh: '当前切点：无圆形虹膜擦除转场',
          en: 'Current cut: No Iris Wipe transition',
          ja: '現在のカット点：アイリスワイプなし',
          es: 'Corte actual: Sin transición de barrido iris',
          ar: 'القطع الحالي: لا يوجد انتقال مسح قزحية',
        );

  String irisDirectionPreview(String mode) => _pick(
    zh: '方向示意：${irisModeLabel(mode)}',
    en: 'Direction preview: ${irisModeLabel(mode)}',
    ja: '方向プレビュー：${irisModeLabel(mode)}',
    es: 'Vista previa de dirección: ${irisModeLabel(mode)}',
    ar: 'معاينة الاتجاه: ${irisModeLabel(mode)}',
  );

  String irisDurationPreview(int? before, int? after, bool validRange) {
    if (validRange && before != null && after != null) {
      final total = before + after;
      return _pick(
        zh: '前 ${before}f + 后 ${after}f = 共 ${total}f',
        en: 'Before ${before}f + After ${after}f = ${total}f total',
        ja: '前 ${before}f + 後 ${after}f = 計 ${total}f',
        es: 'Antes ${before}f + Después ${after}f = ${total}f total',
        ar: 'قبل ${before}f + بعد ${after}f = الإجمالي ${total}f',
      );
    }
    return _pick(
      zh: '前后帧数须为非负整数且不能同时为 0',
      en: 'Before and after frames must be non-negative integers and not both 0',
      ja: '前後フレーム数は 0 以上の整数で、両方同時に 0 にはできません',
      es: 'Los fotogramas previos y posteriores deben ser enteros no negativos y no ambos 0',
      ar: 'يجب أن تكون إطارات قبل وبعد أعداداً صحيحة غير سالبة وألا يكونا صفراً معاً',
    );
  }

  String get irisBeforeFieldLabel => _pick(
    zh: '切点前（工程帧）',
    en: 'Before cut (project frames)',
    ja: 'カット前（プロジェクトフレーム）',
    es: 'Antes del corte (fotogramas)',
    ar: 'قبل القطع (إطارات المشروع)',
  );

  String get irisAfterFieldLabel => _pick(
    zh: '切点后（工程帧）',
    en: 'After cut (project frames)',
    ja: 'カット後（プロジェクトフレーム）',
    es: 'Después del corte (fotogramas)',
    ar: 'بعد القطع (إطارات المشروع)',
  );

  String get irisApplyButton => _pick(
    zh: '应用虹膜擦除',
    en: 'Apply Iris Wipe',
    ja: 'アイリスワイプを適用',
    es: 'Aplicar barrido iris',
    ar: 'تطبيق مسح القزحية',
  );

  String get irisRemoveButton => _pick(
    zh: '移除 Iris',
    en: 'Remove Iris',
    ja: 'Iris を削除',
    es: 'Quitar Iris',
    ar: 'إزالة Iris',
  );

  String get irisFootnote => _pick(
    zh: '支持中心展开（open）/ 中心收合（close）两态切换，零弹窗；与其他转场或变速曲线互斥时显示拒绝码。不附加转场音频淡化。',
    en: 'Supports open / close modes inline with zero dialogs; displays refusal codes when conflicting with another transition or speed curve. Does not add transition audio fades.',
    ja: '中央から開く（open）/ 閉じる（close）の 2 状態をダイアログなしで切り替え可能。他トランジションや速度カーブと競合時は拒否コードを表示します。音声フェードは自動付与しません。',
    es: 'Admite los modos open / close en línea sin diálogos; muestra códigos de rechazo si hay conflicto con otra transición o curva de velocidad. No añade fundidos de audio.',
    ar: 'يدعم وضعَي الفتح (open) والإغلاق (close) بشكل مضمّن دون نوافذ منبثقة؛ يعرض رموز الرفض عند التعارض مع انتقال آخر أو منحنى سرعة. لا يضيف تلاشي صوت تلقائياً.',
  );

  String get irisRefusedNoClip => _pick(
    zh: '请先在时间线选中左侧片段：CLIP_NOT_FOUND；工程未改动',
    en: 'Select a left clip on the timeline first: CLIP_NOT_FOUND; project unchanged',
    ja: '先にタイムラインで左クリップを選択してください：CLIP_NOT_FOUND（プロジェクト未変更）',
    es: 'Selecciona primero el clip izquierdo en la línea de tiempo: CLIP_NOT_FOUND; proyecto sin cambios',
    ar: 'اختر المقطع الأيسر على الجدول الزمني أولاً: CLIP_NOT_FOUND؛ لم يتغير المشروع',
  );

  String get irisRefusedBadRange => _pick(
    zh: '转场前后帧数须为非负整数，且不能同时为 0：TRANSITION_RANGE；工程未改动',
    en: 'Before/after frames must be non-negative integers and not both 0: TRANSITION_RANGE; project unchanged',
    ja: '前後フレーム数は非負整数かつ同時 0 不可：TRANSITION_RANGE（プロジェクト未変更）',
    es: 'Los fotogramas previos/posteriores deben ser enteros no negativos y no ambos 0: TRANSITION_RANGE; proyecto sin cambios',
    ar: 'يجب أن تكون إطارات قبل/بعد أعداداً صحيحة غير سالبة وألا يكونا صفراً معاً: TRANSITION_RANGE؛ لم يتغير المشروع',
  );

  String formatIrisOutcome({
    required bool ok,
    required String? code,
    required String rawMessage,
  }) {
    if (isZh) return rawMessage;
    if (ok) {
      return _pick(
        zh: rawMessage,
        en: 'Iris Wipe transition updated.',
        ja: 'アイリスワイプを更新しました。',
        es: 'Transición de barrido iris actualizada.',
        ar: 'تم تحديث انتقال مسح القزحية.',
      );
    }
    if (code == 'CLIP_NOT_FOUND') return irisRefusedNoClip;
    if (code == 'TRANSITION_RANGE') return irisRefusedBadRange;
    final tag = code ?? 'REFUSED';
    return _pick(
      zh: rawMessage,
      en: 'Transition refused: $tag; project unchanged',
      ja: 'トランジション拒否：$tag（プロジェクト未変更）',
      es: 'Transición rechazada: $tag; proyecto sin cambios',
      ar: 'تم رفض الانتقال: $tag؛ لم يتغير المشروع',
    );
  }
}
