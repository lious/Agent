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

  String nerfRowSource(String label) {
    final resolved = switch (label) {
      'inline_paste' => nerfSourceInlinePaste,
      'host_picker' => nerfSourceHostPicker,
      _ => label,
    };
    return _pick(
      zh: '来源：$resolved',
      en: 'Source: $resolved',
      ja: 'ソース：$resolved',
      es: 'Origen: $resolved',
      ar: 'المصدر: $resolved',
    );
  }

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

  String localizeNerfWarning(String warning) {
    if (isZh) return warning;
    if (warning == '输入为空') {
      return _pick(
        zh: warning,
        en: 'Input is empty.',
        ja: '入力が空です。',
        es: 'La entrada está vacía.',
        ar: 'الإدخال فارغ.',
      );
    }
    if (warning == '既不是 PLY（缺少 ply 魔数）也不是 JSON 清单') {
      return _pick(
        zh: warning,
        en: 'Neither a PLY file (missing ply magic) nor a JSON manifest.',
        ja: 'PLY（ply マジック欠落）でも JSON マニフェストでもありません。',
        es: 'No es ni un archivo PLY (falta la cabecera ply) ni un manifiesto JSON.',
        ar: 'ليس ملف PLY (ترويسة ply مفقودة) ولا بيان JSON.',
      );
    }
    if (warning == 'PLY 首行必须为 ply') {
      return _pick(
        zh: warning,
        en: 'First PLY line must be ply.',
        ja: 'PLY の先頭行は ply である必要があります。',
        es: 'La primera línea del PLY debe ser ply.',
        ar: 'يجب أن يكون السطر الأول في PLY هو ply.',
      );
    }
    if (warning == 'PLY 头被截断：未找到 end_header') {
      return _pick(
        zh: warning,
        en: 'PLY header is truncated: end_header not found.',
        ja: 'PLY ヘッダが途中で切れています：end_header が見つかりません。',
        es: 'La cabecera PLY está truncada: no se encontró end_header.',
        ar: 'ترويسة PLY مبتورة: لم يتم العثور على end_header.',
      );
    }
    const plyMalformedPrefix = 'PLY 头格式错误：';
    if (warning.startsWith(plyMalformedPrefix)) {
      final rawDetail = warning.substring(plyMalformedPrefix.length);
      final detail = _localizePlyMalformedDetail(rawDetail);
      return _pick(
        zh: warning,
        en: 'Malformed PLY header: $detail',
        ja: 'PLY ヘッダ形式エラー：$detail',
        es: 'Cabecera PLY mal formada: $detail',
        ar: 'تنسيق ترويسة PLY غير صالح: $detail',
      );
    }
    final vertexBoundMatch = RegExp(
      r'^vertexCount (\d+) 超过检视上界 (\d+)$',
    ).firstMatch(warning);
    if (vertexBoundMatch != null) {
      final count = vertexBoundMatch.group(1)!;
      final max = vertexBoundMatch.group(2)!;
      return _pick(
        zh: warning,
        en: 'vertexCount $count exceeds inspection upper bound $max.',
        ja: 'vertexCount $count は検視上限 $max を超えています。',
        es: 'vertexCount $count supera el límite superior de inspección $max.',
        ar: 'يتجاوز vertexCount ($count) الحد الأعلى للفحص ($max).',
      );
    }
    const missingPropsPrefix = '3DGS 属性不完整，缺少：';
    if (warning.startsWith(missingPropsPrefix)) {
      final missing = warning.substring(missingPropsPrefix.length);
      return _pick(
        zh: warning,
        en: 'Incomplete 3DGS properties, missing: $missing',
        ja: '3DGS 属性が不完全です。不足：$missing',
        es: 'Propiedades 3DGS incompletas, faltan: $missing',
        ar: 'خصائص 3DGS غير مكتملة، المفقود: $missing',
      );
    }
    if (warning == '缺少 x/y/z 位置属性') {
      return _pick(
        zh: warning,
        en: 'Missing x/y/z position properties.',
        ja: 'x/y/z 位置属性がありません。',
        es: 'Faltan las propiedades de posición x/y/z.',
        ar: 'خصائص الموضع x/y/z مفقودة.',
      );
    }
    final partialPropsMatch = RegExp(
      r'^仅含部分 3DGS 属性（(.+)），按普通 PLY 处理，不视为 3DGS$',
    ).firstMatch(warning);
    if (partialPropsMatch != null) {
      final detected = partialPropsMatch.group(1)!;
      return _pick(
        zh: warning,
        en: 'Contains only partial 3DGS properties ($detected); treated as plain PLY, not 3DGS.',
        ja: '一部の 3DGS 属性のみ（$detected）のため通常 PLY として扱い、3DGS とみなしません。',
        es: 'Solo contiene propiedades 3DGS parciales ($detected); se trata como PLY plano, no 3DGS.',
        ar: 'يحتوي على خصائص 3DGS جزئية فقط ($detected)؛ يُعامل كـ PLY عادي وليس 3DGS.',
      );
    }
    if (warning == '二进制 PLY：仅检视头部，不解码顶点数据，包围盒不可用') {
      return _pick(
        zh: warning,
        en: 'Binary PLY: header inspected only; vertex payload not decoded, bounding box unavailable.',
        ja: 'バイナリ PLY：ヘッダのみ検視し頂点データは復号しないため、バウンディングボックスは利用不可です。',
        es: 'PLY binario: solo se inspecciona la cabecera; no se decodifican vértices y no hay caja delimitadora.',
        ar: 'ملف PLY ثنائي: فحص الترويسة فقط دون فك ترميز الرؤوس، ولا يتوفر صندوق الإحاطة.',
      );
    }
    if (warning == '旁路相机环 JSON 无法解析或未声明 frames，已忽略') {
      return _pick(
        zh: warning,
        en: 'Sidecar camera-rig JSON could not be parsed or declares no frames; ignored.',
        ja: 'サイドカーカメラリグ JSON を解析できないか frames が未宣言のため無視しました。',
        es: 'El JSON del rig de cámara auxiliar no se pudo analizar o no declara frames; ignorado.',
        ar: 'تعذر تحليل JSON حلقة الكاميرا الجانبية أو لم يُعلن عن frames؛ تم التجاهل.',
      );
    }
    final asciiProblemMatch = RegExp(
      r'^ASCII 顶点数据(列数不足|坐标无效)，包围盒仅基于已读取的 (\d+) 个顶点$',
    ).firstMatch(warning);
    if (asciiProblemMatch != null) {
      final isCols = asciiProblemMatch.group(1) == '列数不足';
      final sampled = asciiProblemMatch.group(2)!;
      return isCols
          ? _pick(
              zh: warning,
              en: 'ASCII vertex data has too few columns; bounding box is based on $sampled read vertices.',
              ja: 'ASCII 頂点データの列数が不足しています。バウンディングボックスは読込済みの $sampled 頂点のみに基づきます。',
              es: 'Los datos de vértices ASCII tienen columnas insuficientes; la caja se basa en $sampled vértices leídos.',
              ar: 'أعمدة بيانات رؤوس ASCII غير كافية؛ يستند صندوق الإحاطة إلى $sampled رأساً مقروءاً فقط.',
            )
          : _pick(
              zh: warning,
              en: 'ASCII vertex data has invalid coordinates; bounding box is based on $sampled read vertices.',
              ja: 'ASCII 頂点データに無効な座標があります。バウンディングボックスは読込済みの $sampled 頂点のみに基づきます。',
              es: 'Los datos de vértices ASCII tienen coordenadas no válidas; la caja se basa en $sampled vértices leídos.',
              ar: 'تحتوي بيانات رؤوس ASCII على إحداثيات غير صالحة؛ يستند صندوق الإحاطة إلى $sampled رأساً مقروءاً فقط.',
            );
    }
    final asciiShortMatch = RegExp(
      r'^ASCII 顶点数据少于头部声明的 (\d+) 个（实际 (\d+)）$',
    ).firstMatch(warning);
    if (asciiShortMatch != null) {
      final count = asciiShortMatch.group(1)!;
      final sampled = asciiShortMatch.group(2)!;
      return _pick(
        zh: warning,
        en: 'ASCII vertex data has fewer vertices than declared in header ($count declared, $sampled found).',
        ja: 'ASCII 頂点データがヘッダ宣言数 $count より少ないです（実際 $sampled）。',
        es: 'Los datos de vértices ASCII tienen menos vértices que los declarados ($count declarados, $sampled reales).',
        ar: 'بيانات رؤوس ASCII أقل من العدد المعلن في الترويسة ($count معلن، $sampled فعلي).',
      );
    }
    if (warning == 'JSON 清单无法解析（可能被截断）') {
      return _pick(
        zh: warning,
        en: 'JSON manifest could not be parsed (possibly truncated).',
        ja: 'JSON マニフェストを解析できません（途中で切れている可能性があります）。',
        es: 'No se pudo analizar el manifiesto JSON (posiblemente truncado).',
        ar: 'تعذر تحليل بيان JSON (قد يكون مبتوراً).',
      );
    }
    if (warning == 'JSON 清单不是对象') {
      return _pick(
        zh: warning,
        en: 'JSON manifest root is not an object.',
        ja: 'JSON マニフェストのルートがオブジェクトではありません。',
        es: 'La raíz del manifiesto JSON no es un objeto.',
        ar: 'جذر بيان JSON ليس كائناً.',
      );
    }
    if (warning == 'JSON 未声明 NeRF 相机帧 / camera_angle_x') {
      return _pick(
        zh: warning,
        en: 'JSON declares no NeRF camera frames / camera_angle_x.',
        ja: 'JSON に NeRF カメラフレーム / camera_angle_x の宣言がありません。',
        es: 'El JSON no declara fotogramas de cámara NeRF ni camera_angle_x.',
        ar: 'لا يعلن JSON عن إطارات كاميرا NeRF أو camera_angle_x.',
      );
    }
    if (warning == 'NeRF 清单仅做元数据检视：不加载权重、不读取图像帧、不执行神经场推理') {
      return _pick(
        zh: warning,
        en: 'NeRF manifest is metadata inspection only: no weights loaded, no image frames read, no neural inference run.',
        ja: 'NeRF マニフェストはメタデータ検視のみ：重み読込・画像フレーム読取・ニューラル推論は実行しません。',
        es: 'El manifiesto NeRF es solo inspección de metadatos: sin cargar pesos, sin leer fotogramas ni inferencia neuronal.',
        ar: 'بيان NeRF لفحص البيانات الوصفية فقط: لا تحميل للأوزان ولا قراءة لإطارات الصور ولا استدلال عصبي.',
      );
    }
    return warning;
  }

  String formatTransitionRefusal({
    required String? code,
    required String rawMessage,
  }) {
    if (isZh &&
        rawMessage.isNotEmpty &&
        RegExp(r'[\u4E00-\u9FFF]').hasMatch(rawMessage)) {
      return rawMessage;
    }
    final tag = code ?? 'REFUSED';
    switch (tag) {
      case 'TRANSITION_NOT_ADJACENT':
        return _pick(
          zh: '所选片段之后没有同轨相邻片段：TRANSITION_NOT_ADJACENT；工程未改动',
          en: 'No adjacent clip on the same track after the selected clip: TRANSITION_NOT_ADJACENT; project unchanged.',
          ja: '選択クリップの直後に同一トラックの隣接クリップがありません：TRANSITION_NOT_ADJACENT；プロジェクト未変更。',
          es: 'No hay un clip adyacente en la misma pista tras el clip seleccionado: TRANSITION_NOT_ADJACENT; proyecto sin cambios.',
          ar: 'لا يوجد مقطع مجاور على نفس المسار بعد المقطع المحدد: TRANSITION_NOT_ADJACENT؛ لم يتغير المشروع.',
        );
      case 'TRANSITION_RANGE':
        return irisRefusedBadRange;
      case 'CLIP_NOT_FOUND':
        return irisRefusedNoClip;
      case 'FIELD_LOCKED':
      case 'TRACK_LOCKED':
        return _pick(
          zh: '轨道或片段转场字段已锁定：$tag；工程未改动',
          en: 'Track or clip transition field is locked: $tag; project unchanged.',
          ja: 'トラックまたはクリップのトランジション項目がロックされています：$tag；プロジェクト未変更。',
          es: 'El campo de transición de la pista o del clip está bloqueado: $tag; proyecto sin cambios.',
          ar: 'حقل انتقال المسار أو المقطع مقفل: $tag؛ لم يتغير المشروع.',
        );
      case 'HANDLE_UNAVAILABLE':
      case 'TRANSITION_HANDLE_MISSING':
        return _pick(
          zh: '源素材余量不足，无法覆盖所选转场时长：$tag；工程未改动',
          en: 'Insufficient source handle media to cover the selected transition duration: $tag; project unchanged.',
          ja: 'ソース素材のハンドル余白が不足し、選択したトランジション長を覆えません：$tag；プロジェクト未変更。',
          es: 'Margen de medio insuficiente para cubrir la duración de transición seleccionada: $tag; proyecto sin cambios.',
          ar: 'هامش الوسائط المصدرية غير كافٍ لتغطية مدة الانتقال المحددة: $tag؛ لم يتغير المشروع.',
        );
      case 'NOT_FOUND':
        return _pick(
          zh: '所选片段上没有可移除的转场：NOT_FOUND；工程未改动',
          en: 'No matching transition found on the selected clip to remove: NOT_FOUND; project unchanged.',
          ja: '選択クリップ上に削除可能な該当トランジションがありません：NOT_FOUND；プロジェクト未変更。',
          es: 'No hay ninguna transición coincidente para eliminar en el clip seleccionado: NOT_FOUND; proyecto sin cambios.',
          ar: 'لا يوجد انتقال مطابق لإزالته على المقطع المحدد: NOT_FOUND؛ لم يتغير المشروع.',
        );
      case 'UNSUPPORTED_EDIT_TECHNIQUE':
      case 'TRANSITION_PROFILE_UNSUPPORTED':
        return _pick(
          zh: '当前片段不支持该转场（可能与变速曲线或其他转场冲突）：$tag；工程未改动',
          en: 'This transition is not supported on the selected clip (may conflict with speed curve or another transition): $tag; project unchanged.',
          ja: '選択クリップではこのトランジションは非対応です（速度カーブや他トランジションとの競合を含む）：$tag；プロジェクト未変更。',
          es: 'Esta transición no es compatible con el clip seleccionado (puede entrar en conflicto con curva de velocidad u otra transición): $tag; proyecto sin cambios.',
          ar: 'هذا الانتقال غير مدعوم للمقطع المحدد (قد يتعارض مع منحنى السرعة أو انتقال آخر): $tag؛ لم يتغير المشروع.',
        );
      default:
        return _pick(
          zh: '转场操作被拒绝：$tag；工程未改动',
          en: 'Transition refused: $tag; project unchanged',
          ja: 'トランジション拒否：$tag（プロジェクト未変更）',
          es: 'Transición rechazada: $tag; proyecto sin cambios',
          ar: 'تم رفض الانتقال: $tag؛ لم يتغير المشروع',
        );
    }
  }

  String formatIrisOutcome({
    required bool ok,
    required String? code,
    required String rawMessage,
    bool isRemove = false,
    String? mode,
    int? beforeFrames,
    int? afterFrames,
  }) {
    if (ok) {
      if (isRemove) {
        return _pick(
          zh: '已移除圆形虹膜擦除转场，可撤销',
          en: 'Iris Wipe transition removed (undoable).',
          ja: 'アイリスワイプトランジションを削除しました（元に戻せます）。',
          es: 'Transición de barrido iris eliminada (reversible).',
          ar: 'تمت إزالة انتقال مسح القزحية (قابل للتراجع).',
        );
      }
      final modeLabel = mode == null ? '' : irisModeShortLabel(mode);
      if (mode != null && beforeFrames != null && afterFrames != null) {
        return _pick(
          zh: '已应用圆形虹膜擦除（$modeLabel，前 ${beforeFrames}f / 后 ${afterFrames}f），可撤销',
          en: 'Iris Wipe applied ($modeLabel, before ${beforeFrames}f / after ${afterFrames}f, undoable).',
          ja: 'アイリスワイプを適用しました（$modeLabel、前 ${beforeFrames}f / 後 ${afterFrames}f、元に戻せます）。',
          es: 'Barrido iris aplicado ($modeLabel, antes ${beforeFrames}f / después ${afterFrames}f, reversible).',
          ar: 'تم تطبيق مسح القزحية ($modeLabel، قبل ${beforeFrames}f / بعد ${afterFrames}f، قابل للتراجع).',
        );
      }
      return _pick(
        zh: '已应用圆形虹膜擦除转场，可撤销',
        en: 'Iris Wipe transition applied (undoable).',
        ja: 'アイリスワイプトランジションを適用しました（元に戻せます）。',
        es: 'Transición de barrido iris aplicada (reversible).',
        ar: 'تم تطبيق انتقال مسح القزحية (قابل للتراجع).',
      );
    }
    return formatTransitionRefusal(code: code, rawMessage: rawMessage);
  }

  String _localizePlyMalformedDetail(String detail) {
    if (detail == 'format 行不完整') {
      return _pick(
        zh: detail,
        en: 'incomplete format line',
        ja: 'format 行が不完全です',
        es: 'línea format incompleta',
        ar: 'سطر format غير مكتمل',
      );
    }
    const unknownFmt = '未知 PLY format：';
    if (detail.startsWith(unknownFmt)) {
      final fmt = detail.substring(unknownFmt.length);
      return _pick(
        zh: detail,
        en: 'unknown PLY format: $fmt',
        ja: '不明な PLY format：$fmt',
        es: 'formato PLY desconocido: $fmt',
        ar: 'تنسيق PLY غير معروف: $fmt',
      );
    }
    if (detail == 'element 行不完整') {
      return _pick(
        zh: detail,
        en: 'incomplete element line',
        ja: 'element 行が不完全です',
        es: 'línea element incompleta',
        ar: 'سطر element غير مكتمل',
      );
    }
    final invalidCount = RegExp(
      r'^element (.+) 计数无效：(.+)$',
    ).firstMatch(detail);
    if (invalidCount != null) {
      final el = invalidCount.group(1)!;
      final raw = invalidCount.group(2)!;
      return _pick(
        zh: detail,
        en: 'invalid element $el count: $raw',
        ja: 'element $el のカウントが無効です：$raw',
        es: 'recuento no válido para element $el: $raw',
        ar: 'عدد element $el غير صالح: $raw',
      );
    }
    if (detail == '重复的 element vertex') {
      return _pick(
        zh: detail,
        en: 'duplicate element vertex',
        ja: 'element vertex が重複しています',
        es: 'element vertex duplicado',
        ar: 'عنصر element vertex مكرر',
      );
    }
    if (detail == 'property 行不完整') {
      return _pick(
        zh: detail,
        en: 'incomplete property line',
        ja: 'property 行が不完全です',
        es: 'línea property incompleta',
        ar: 'سطر property غير مكتمل',
      );
    }
    if (detail == 'property 出现在任何 element 之前') {
      return _pick(
        zh: detail,
        en: 'property appears before any element',
        ja: 'property がどの element より前に出現しています',
        es: 'property aparece antes de cualquier element',
        ar: 'يظهر property قبل أي element',
      );
    }
    const unknownHeader = '无法识别的头行：';
    if (detail.startsWith(unknownHeader)) {
      final token = detail.substring(unknownHeader.length);
      return _pick(
        zh: detail,
        en: 'unrecognized header line: $token',
        ja: '認識できないヘッダ行：$token',
        es: 'línea de cabecera no reconocida: $token',
        ar: 'سطر ترويسة غير معروف: $token',
      );
    }
    if (detail == '缺少 format 行') {
      return _pick(
        zh: detail,
        en: 'missing format line',
        ja: 'format 行がありません',
        es: 'falta la línea format',
        ar: 'سطر format مفقود',
      );
    }
    if (detail == '缺少 element vertex') {
      return _pick(
        zh: detail,
        en: 'missing element vertex',
        ja: 'element vertex がありません',
        es: 'falta element vertex',
        ar: 'عنصر element vertex مفقود',
      );
    }
    return detail;
  }
}
