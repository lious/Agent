/// 5-locale + Arabic RTL string catalog for Slice X53:
/// - `closed_items_entry_shell.dart`
/// - `hw_codec_diagnostics_panel.dart`
/// - `bezier_curve_editor_card.dart`
/// - `inspector_dip_to_color_controls.dart`
///
/// Pure Flutter UI helper reading [WorkbenchLocaleScope.maybeOf] directly,
/// Web `--minify` safe, deterministic, without platform-specific imports.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final class ShellHwcodecBezierDip4PanelsI18n {
  const ShellHwcodecBezierDip4PanelsI18n(this.locale);

  final StudioUiLocale locale;

  static const ShellHwcodecBezierDip4PanelsI18n zhHans =
      ShellHwcodecBezierDip4PanelsI18n(StudioUiLocale.zhHans);

  static const String zhHansDefaultParentLabel = '父时间线';
  static const String zhHansDefaultChildLabel = '子时间线';

  static ShellHwcodecBezierDip4PanelsI18n of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return ShellHwcodecBezierDip4PanelsI18n(
      store?.locale ?? StudioUiLocale.zhHans,
    );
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

  // ===========================================================================
  // 1. closed_items_entry_shell.dart
  // ===========================================================================

  String localizeBreadcrumbLabel(String raw) {
    if (raw == zhHansDefaultParentLabel) {
      return _pick(
        zh: zhHansDefaultParentLabel,
        en: 'Parent Timeline',
        ja: '親タイムライン',
        es: 'Línea de tiempo padre',
        ar: 'الخط الزمني الأصل',
      );
    }
    if (raw == zhHansDefaultChildLabel) {
      return _pick(
        zh: zhHansDefaultChildLabel,
        en: 'Child Timeline',
        ja: '子タイムライン',
        es: 'Línea de tiempo hija',
        ar: 'الخط الزمني الفرعي',
      );
    }
    return raw;
  }

  String get closedCompoundTitle => _pick(
    zh: '复合片段',
    en: 'Compound Clip',
    ja: '複合クリップ',
    es: 'Clip compuesto',
    ar: 'مقطع مركّب',
  );

  String get closedEnterNestedButton => _pick(
    zh: '进入子时间线',
    en: 'Enter Child Timeline',
    ja: '子タイムラインに入る',
    es: 'Entrar a sub-línea de tiempo',
    ar: 'الدخول إلى الخط الزمني الفرعي',
  );

  String get closedCompoundHonesty => _pick(
    zh: '只读打开钉住版本，不是可持久化编辑面',
    en: 'Opens pinned version read-only; not a persistable edit surface',
    ja: '固定バージョンを読み取り専用で開きます（永続編集面ではありません）',
    es: 'Abre la versión fijada en solo lectura; no es una superficie de edición persistente',
    ar: 'يفتح الإصدار المثبّت للقراءة فقط؛ ليس سطح تحرير قابل للحفظ',
  );

  String get closedReadonlyBadge => _pick(
    zh: '只读 · 不可持久化编辑',
    en: 'Read-only · Non-persistable',
    ja: '読み取り専用 · 永続編集不可',
    es: 'Solo lectura · No persistente',
    ar: 'للقراءة فقط · غير قابل للحفظ',
  );

  String closedReadonlySummary(String name, String durationLabel) => _pick(
    zh: '只读摘要 · $name · duration $durationLabel',
    en: 'Read-only summary · $name · duration $durationLabel',
    ja: '読み取り専用概要 · $name · duration $durationLabel',
    es: 'Resumen de solo lectura · $name · duration $durationLabel',
    ar: 'ملخص للقراءة فقط · $name · duration $durationLabel',
  );

  String closedTrackLine(Object? trackName, Object? trackKind) => _pick(
    zh: '轨 $trackName · $trackKind',
    en: 'Track $trackName · $trackKind',
    ja: 'トラック $trackName · $trackKind',
    es: 'Pista $trackName · $trackKind',
    ar: 'المسار $trackName · $trackKind',
  );

  String get closedReadonlyNoWritebackHonesty => _pick(
    zh: '不是可持久化编辑面；写回不在本切片',
    en: 'Not a persistable edit surface; write-back is outside this slice',
    ja: '永続編集面ではありません。書き戻しはこのスライスの対象外です',
    es: 'No es una superficie de edición persistente; la escritura de retorno está fuera de este corte',
    ar: 'ليس سطح تحرير قابل للحفظ؛ إعادة الكتابة خارج هذه الشريحة',
  );

  String get closedSpeedControlsTitle => _pick(
    zh: '变速控件',
    en: 'Speed Controls',
    ja: '速度コントロール',
    es: 'Controles de velocidad',
    ar: 'عناصر التحكم بالسرعة',
  );

  String closedSpeedCurveToggle(bool expanded) => expanded
      ? _pick(
          zh: '收起变速曲线',
          en: 'Collapse Speed Curve',
          ja: '速度カーブを折りたたむ',
          es: 'Contraer curva de velocidad',
          ar: 'طي منحنى السرعة',
        )
      : _pick(
          zh: '变速曲线',
          en: 'Speed Curve',
          ja: '速度カーブ',
          es: 'Curva de velocidad',
          ar: 'منحنى السرعة',
        );

  String closedConstantSpeedWindow(Object minRate, Object maxRate) => _pick(
    zh: '常速窗口 $minRate .. $maxRate',
    en: 'Constant speed window $minRate .. $maxRate',
    ja: '等速ウィンドウ $minRate .. $maxRate',
    es: 'Ventana de velocidad constante $minRate .. $maxRate',
    ar: 'نطاق السرعة الثابتة $minRate .. $maxRate',
  );

  String get closedSpeedReverse => _pick(
    zh: '反向',
    en: 'Reverse',
    ja: '逆再生',
    es: 'Invertir',
    ar: 'عكس',
  );

  String get closedSpeedFreeze => _pick(
    zh: '冻结',
    en: 'Freeze',
    ja: 'フリーズ',
    es: 'Congelar',
    ar: 'تجميد',
  );

  String get closedSpeedSmooth => _pick(
    zh: '平滑',
    en: 'Smooth',
    ja: 'スムーズ',
    es: 'Suavizar',
    ar: 'تنعيم',
  );

  String get closedSpeedHonesty => _pick(
    zh: '曲线点编辑见检查器「变速曲线」；不把反向/冻结/平滑显示成普通正速',
    en: 'Edit curve points in Inspector "Speed Curve"; reverse/freeze/smooth are never shown as plain forward speed',
    ja: 'カーブ点の編集はインスペクタ「速度カーブ」で行います。逆再生/フリーズ/スムーズを通常正速として表示しません',
    es: 'Edite los puntos de curva en el Inspector "Curva de velocidad"; invertir/congelar/suavizar nunca se muestran como velocidad normal',
    ar: 'حرّر نقاط المنحنى في الفاحص "منحنى السرعة"؛ لا يُعرض العكس أو التجميد أو التنعيم كسرعة أمامية عادية',
  );

  String closedCutPointTitle(String cutId) => _pick(
    zh: '页内转场区 · 切点 $cutId',
    en: 'Inline Transition Zone · Cut $cutId',
    ja: 'インライン遷移エリア · カット点 $cutId',
    es: 'Zona de transición en línea · Corte $cutId',
    ar: 'منطقة الانتقال المضمّنة · نقطة القطع $cutId',
  );

  String get closedCutPointCloseTooltip => _pick(
    zh: '关闭页内转场区',
    en: 'Close inline transition zone',
    ja: 'インライン遷移エリアを閉じる',
    es: 'Cerrar zona de transición en línea',
    ar: 'إغلاق منطقة الانتقال المضمّنة',
  );

  String get closedCutPointHonesty => _pick(
    zh: '本切点区不处理转场冲突，不预选「移除该转场」或「边界冻结」；专业工作台变速遇到转场冲突时默认整组拒绝，只有在专业时间线或检查器「变速曲线」中显式选择移除冲突转场才会继续。',
    en: 'This cut zone does not resolve transition conflicts or pre-select "Remove transition" / "Freeze boundary"; speed edits reject conflicts by default unless explicitly resolved in Pro Timeline or Inspector "Speed Curve".',
    ja: 'このカット点エリアは遷移競合を解決せず、「遷移を削除」や「境界フリーズ」を事前選択しません。速度変更が遷移と競合した場合はデフォルトで一括拒否され、プロタイムラインまたはインスペクタ「速度カーブ」で明示的に削除を選択した場合のみ続行します。',
    es: 'Esta zona de corte no resuelve conflictos de transición ni preselecciona "Eliminar transición" o "Congelar borde"; la edición de velocidad rechaza conflictos por defecto salvo resolución explícita en Pro Timeline o Inspector "Curva de velocidad".',
    ar: 'لا تعالج منطقة القطع تعارضات الانتقال ولا تحدد مسبقاً "إزالة الانتقال" أو "تجميد الحدود"؛ تُرفض تعارضات السرعة افتراضياً ما لم تُحل صراحة في الخط الزمني الاحترافي أو فاحص "منحنى السرعة".',
  );

  String get closedMoveModeTitle => _pick(
    zh: '时间线移动模式',
    en: 'Timeline Move Mode',
    ja: 'タイムライン移動モード',
    es: 'Modo de movimiento de línea de tiempo',
    ar: 'وضع تحريك الخط الزمني',
  );

  String get closedMoveModeHonesty => _pick(
    zh: '普通移动仍是 reject / overwrite / insert；不把 auto-close 塞进普通移动',
    en: 'Standard moves remain reject / overwrite / insert; auto-close is never folded into standard move',
    ja: '通常移動は reject / overwrite / insert のままで、auto-close を混在させません',
    es: 'El movimiento normal sigue siendo reject / overwrite / insert; auto-close no se mezcla en el movimiento normal',
    ar: 'تبقى الحركة العادية reject / overwrite / insert؛ لا يُدمج auto-close في الحركة العادية',
  );

  String get closedKeyframesTitle => _pick(
    zh: '关键帧',
    en: 'Keyframes',
    ja: 'キーフレーム',
    es: 'Fotogramas clave',
    ar: 'الإطارات المفتاحية',
  );

  String get closedKeyframesHonesty => _pick(
    zh: '专业时间线「关键帧行」按已登记字段分行，只显示已有关键帧的字段，不定空行；点击关键帧会跳转到对应时间并选中所属片段。旧时间线仍保留 workbench-keyframes-expand；按 opacity / transform2d / gain 上色。',
    en: 'Pro Timeline keyframe rows list only registered fields with existing keyframes (no empty rows); clicking jumps to its time and selects the clip. Legacy timeline keeps workbench-keyframes-expand; colored by opacity / transform2d / gain.',
    ja: 'プロタイムラインのキーフレーム行は登録済みかつキーフレームが存在する項目のみ表示し空行を作りません。クリックで該当時刻へ移動しクリップを選択します。旧タイムラインは workbench-keyframes-expand を維持し、opacity / transform2d / gain で色分けします。',
    es: 'Las filas de fotogramas clave de Pro Timeline muestran solo campos registrados con claves existentes (sin filas vacías); al pulsar salta al tiempo y selecciona el clip. La línea de tiempo clásica conserva workbench-keyframes-expand; coloreado por opacity / transform2d / gain.',
    ar: 'تعرض صفوف الإطارات المفتاحية الحقول المسجلة التي تحتوي على إطارات فقط دون صفوف فارغة؛ النقر ينقل للوقت المحدد ويختار المقطع. يحتفظ الخط الزمني القديم بـ workbench-keyframes-expand مع التلوين حسب opacity / transform2d / gain.',
  );

  // ===========================================================================
  // 2. hw_codec_diagnostics_panel.dart
  // ===========================================================================

  String hwStatusPolicyBlocked(String errorCode) => _pick(
    zh: '策略阻断 · $errorCode',
    en: 'Policy blocked · $errorCode',
    ja: 'ポリシーブロック · $errorCode',
    es: 'Bloqueado por política · $errorCode',
    ar: 'محظور بالسياسة · $errorCode',
  );

  String get hwStatusDevNonCommercial => _pick(
    zh: '开发模式 · 非商用',
    en: 'Dev mode · Non-commercial',
    ja: '開発モード · 非商用',
    es: 'Modo dev · No comercial',
    ar: 'وضع التطوير · غير تجاري',
  );

  String hwStatusSelected(String encoder) => _pick(
    zh: '已选 · $encoder',
    en: 'Selected · $encoder',
    ja: '選択済み · $encoder',
    es: 'Seleccionado · $encoder',
    ar: 'محدد · $encoder',
  );

  String get hwStatusLgplActive => _pick(
    zh: 'LGPL 门禁生效',
    en: 'LGPL gate active',
    ja: 'LGPL ゲート有効',
    es: 'Puerta LGPL activa',
    ar: 'بوابة LGPL نشطة',
  );

  String get hwTargetPlatformSectionTitle => _pick(
    zh: '目标平台契约（仅代码层诊断，不代表真机验收）',
    en: 'Target platform contract (code-level diagnostics only, not real-device verification)',
    ja: '対象プラットフォーム契約（コード層診断のみ、実機検証ではありません）',
    es: 'Contrato de plataforma destino (solo diagnóstico de código, sin verificación en dispositivo real)',
    ar: 'عقد المنصة المستهدفة (تشخيص على مستوى الشيفرة فقط، ليس تحققاً على جهاز فعلي)',
  );

  String get hwTargetEncoderSectionTitle => _pick(
    zh: '目标编码器候选',
    en: 'Target encoder candidates',
    ja: '対象エンコーダ候補',
    es: 'Candidatos de codificador destino',
    ar: 'مرشحو أداة الترميز المستهدفة',
  );

  String get hwCopiedSummaryBadge => _pick(
    zh: '已复制确定性诊断摘要',
    en: 'Deterministic diagnostics summary copied',
    ja: '決定論的診断サマリーをコピーしました',
    es: 'Resumen de diagnóstico determinista copiado',
    ar: 'تم نسخ ملخص التشخيص الحتمي',
  );

  String hwMaturityLabel(String maturityName) => switch (maturityName) {
    'planned' => _pick(
      zh: 'planned（仅契约，未实机验证）',
      en: 'planned (contract only, no physical device verification)',
      ja: 'planned（契約のみ、実機未検証）',
      es: 'planned (solo contrato, sin verificación en dispositivo real)',
      ar: 'planned (عقد فقط، دون تحقق على جهاز فعلي)',
    ),
    'contractVerifiedLinuxOnly' => _pick(
      zh: 'contractVerifiedLinuxOnly（仅 Linux 契约验证）',
      en: 'contractVerifiedLinuxOnly (Linux contract verification only)',
      ja: 'contractVerifiedLinuxOnly（Linux 契約検証のみ）',
      es: 'contractVerifiedLinuxOnly (solo verificación de contrato en Linux)',
      ar: 'contractVerifiedLinuxOnly (تحقق عقد Linux فقط)',
    ),
    _ => _pick(
      zh: 'planned（未实机验收）',
      en: 'planned (not verified on physical device)',
      ja: 'planned（実機未検証）',
      es: 'planned (no verificado en dispositivo real)',
      ar: 'planned (غير متحقق منه على جهاز فعلي)',
    ),
  };

  String get hwPortReportTitle => _pick(
    zh: '四平台硬件编解码端口只读诊断报告',
    en: '4-Platform Hardware Codec Port Read-Only Diagnostics Report',
    ja: '4プラットフォーム ハードウェアコーデックポート読み取り専用診断レポート',
    es: 'Informe de diagnóstico de solo lectura de puertos de códec HW (4 plataformas)',
    ar: 'تقرير تشخيص للقراءة فقط لمنافذ ترميز العتاد لأربع منصات',
  );

  String hwMaturityLine(String maturityName) => _pick(
    zh: '成熟度: ${hwMaturityLabel(maturityName)}',
    en: 'Maturity: ${hwMaturityLabel(maturityName)}',
    ja: '成熟度: ${hwMaturityLabel(maturityName)}',
    es: 'Madurez: ${hwMaturityLabel(maturityName)}',
    ar: 'النضج: ${hwMaturityLabel(maturityName)}',
  );

  // ===========================================================================
  // 3. bezier_curve_editor_card.dart
  // ===========================================================================

  String get bezierValidationError => _pick(
    zh: '数值越界或时间不单调，未提交',
    en: 'Value out of range or non-monotonic time; not committed',
    ja: '値が範囲外または時刻が非単調のため未適用',
    es: 'Valor fuera de rango o tiempo no monótono; no aplicado',
    ar: 'القيمة خارج النطاق أو الوقت غير رتيب؛ لم يُعتمد',
  );

  String bezierCardTitle(String property) => _pick(
    zh: '贝塞尔曲线 · $property',
    en: 'Bezier Curve · $property',
    ja: 'ベジェカーブ · $property',
    es: 'Curva Bézier · $property',
    ar: 'منحنى بيزييه · $property',
  );

  String bezierModeToggleButton(bool speedMode) => speedMode
      ? _pick(
          zh: '显示数值曲线',
          en: 'Show Value Curve',
          ja: '値カーブを表示',
          es: 'Mostrar curva de valor',
          ar: 'عرض منحنى القيمة',
        )
      : _pick(
          zh: '显示速度曲线',
          en: 'Show Speed Curve',
          ja: '速度カーブを表示',
          es: 'Mostrar curva de velocidad',
          ar: 'عرض منحنى السرعة',
        );

  String get bezierUndoTooltip => _pick(
    zh: '撤销曲线编辑',
    en: 'Undo curve edit',
    ja: 'カーブ編集を元に戻す',
    es: 'Deshacer edición de curva',
    ar: 'تراجع عن تعديل المنحنى',
  );

  String get bezierRedoTooltip => _pick(
    zh: '重做曲线编辑',
    en: 'Redo curve edit',
    ja: 'カーブ編集をやり直す',
    es: 'Rehacer edición de curva',
    ar: 'إعادة تعديل المنحنى',
  );

  String bezierCanvasSemanticsLabel(bool speedMode) => speedMode
      ? _pick(
          zh: '速度曲线（单位每秒）',
          en: 'Speed curve (units per second)',
          ja: '速度カーブ（単位/秒）',
          es: 'Curva de velocidad (unidades por segundo)',
          ar: 'منحنى السرعة (وحدة في الثانية)',
        )
      : _pick(
          zh: '数值曲线',
          en: 'Value curve',
          ja: '値カーブ',
          es: 'Curva de valor',
          ar: 'منحنى القيمة',
        );

  String get bezierNodeTimeLabel => _pick(
    zh: '节点时间',
    en: 'Key Time',
    ja: 'キー時刻',
    es: 'Tiempo del nodo',
    ar: 'وقت العقدة',
  );

  String get bezierNodeValueLabel => _pick(
    zh: '节点数值',
    en: 'Key Value',
    ja: 'キー値',
    es: 'Valor del nodo',
    ar: 'قيمة العقدة',
  );

  String get bezierOutHandleX => _pick(
    zh: '出柄 X',
    en: 'Out Handle X',
    ja: '出ハンドル X',
    es: 'Manejador salida X',
    ar: 'مقبض الخروج X',
  );

  String get bezierOutHandleY => _pick(
    zh: '出柄 Y',
    en: 'Out Handle Y',
    ja: '出ハンドル Y',
    es: 'Manejador salida Y',
    ar: 'مقبض الخروج Y',
  );

  String get bezierInHandleX => _pick(
    zh: '入柄 X',
    en: 'In Handle X',
    ja: '入ハンドル X',
    es: 'Manejador entrada X',
    ar: 'مقبض الدخول X',
  );

  String get bezierInHandleY => _pick(
    zh: '入柄 Y',
    en: 'In Handle Y',
    ja: '入ハンドル Y',
    es: 'Manejador entrada Y',
    ar: 'مقبض الدخول Y',
  );

  String get bezierFooterHonesty => _pick(
    zh: '独立曲线编辑器；未替代旧渲染器的 hold/linear 准入。拖拽结束提交一次；支持数值输入及撤销/重做。',
    en: 'Standalone curve editor; does not widen legacy hold/linear renderer admission. Commits once on drag end; supports numeric entry and undo/redo.',
    ja: '独立カーブエディタ。旧レンダラの hold/linear 許可を拡張しません。ドラッグ終了時に 1 回確定し、数値入力と元に戻す/やり直しに対応します。',
    es: 'Editor de curvas independiente; no amplía la admisión hold/linear del renderizador clásico. Confirma una vez al soltar; admite entrada numérica y deshacer/rehacer.',
    ar: 'محرر منحنيات مستقل؛ لا يوسّع قبول hold/linear في العارض القديم. يعتمد التعديل مرة واحدة عند انتهاء السحب ويدعم الإدخال الرقمي والتراجع/الإعادة.',
  );

  // ===========================================================================
  // 4. inspector_dip_to_color_controls.dart
  // ===========================================================================

  String get dipErrClipNotFound => _pick(
    zh: '请先在时间线选中左侧片段：CLIP_NOT_FOUND；工程未改动',
    en: 'Select the left clip on the timeline first: CLIP_NOT_FOUND; project unchanged',
    ja: '先にタイムラインで左側のクリップを選択してください: CLIP_NOT_FOUND（プロジェクト未変更）',
    es: 'Seleccione primero el clip izquierdo en la línea de tiempo: CLIP_NOT_FOUND; proyecto sin cambios',
    ar: 'حدد المقطع الأيسر على الخط الزمني أولاً: CLIP_NOT_FOUND؛ لم يتغير المشروع',
  );

  String get dipErrTransitionRange => _pick(
    zh: '转场前后帧数须为非负整数，且不能同时为 0：TRANSITION_RANGE；工程未改动',
    en: 'Pre/post transition frames must be non-negative integers and not both 0: TRANSITION_RANGE; project unchanged',
    ja: '遷移の前後フレーム数は非負整数かつ両方 0 不可です: TRANSITION_RANGE（プロジェクト未変更）',
    es: 'Los fotogramas previos y posteriores deben ser enteros no negativos y no ambos 0: TRANSITION_RANGE; proyecto sin cambios',
    ar: 'يجب أن تكون إطارات ما قبل/بعد الانتقال أعداداً صحيحة غير سالبة وألا يكون كلاهما 0: TRANSITION_RANGE؛ لم يتغير المشروع',
  );

  String get dipErrInvalidRgb => _pick(
    zh: '纯色过渡 RGB 三通道须为 0..255 整数：UNSUPPORTED_EDIT_TECHNIQUE；工程未改动',
    en: 'Dip to Color RGB channels must be integers in 0..255: UNSUPPORTED_EDIT_TECHNIQUE; project unchanged',
    ja: '単色ディップの RGB 各チャネルは 0..255 の整数である必要があります: UNSUPPORTED_EDIT_TECHNIQUE（プロジェクト未変更）',
    es: 'Los canales RGB de Dip to Color deben ser enteros entre 0 y 255: UNSUPPORTED_EDIT_TECHNIQUE; proyecto sin cambios',
    ar: 'يجب أن تكون قنوات RGB للانتقال اللوني أعداداً صحيحة بين 0 و255: UNSUPPORTED_EDIT_TECHNIQUE؛ لم يتغير المشروع',
  );

  String dipStatusBadge(List<int>? appliedRgb) {
    if (appliedRgb != null) {
      return _pick(
        zh: '已启用 · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        en: 'Active · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        ja: '有効 · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        es: 'Activo · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        ar: 'نشط · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
      );
    }
    return _pick(
      zh: '未添加',
      en: 'Not added',
      ja: '未追加',
      es: 'No añadido',
      ar: 'غير مضاف',
    );
  }

  String get dipPanelTitle => _pick(
    zh: '纯色过渡转场（Dip to Color）studio.fx/dipToColorTransition@1.0.0',
    en: 'Dip to Color Transition · studio.fx/dipToColorTransition@1.0.0',
    ja: '単色ディップ遷移（Dip to Color）studio.fx/dipToColorTransition@1.0.0',
    es: 'Transición Dip to Color · studio.fx/dipToColorTransition@1.0.0',
    ar: 'انتقال التلاشي اللوني (Dip to Color) · studio.fx/dipToColorTransition@1.0.0',
  );

  String dipSelectionSummary(String? leftId, String? rightId) {
    if (leftId == null) {
      return _pick(
        zh: '未选中片段',
        en: 'No clip selected',
        ja: 'クリップ未選択',
        es: 'Ningún clip seleccionado',
        ar: 'لم يُحدد أي مقطع',
      );
    }
    final rightText =
        rightId ??
        _pick(
          zh: '无相邻片段',
          en: 'no adjacent clip',
          ja: '隣接クリップなし',
          es: 'sin clip adyacente',
          ar: 'لا يوجد مقطع مجاور',
        );
    return _pick(
      zh: '左片段：$leftId → 右片段：$rightText',
      en: 'Left clip: $leftId → Right clip: $rightText',
      ja: '左クリップ: $leftId → 右クリップ: $rightText',
      es: 'Clip izquierdo: $leftId → Clip derecho: $rightText',
      ar: 'المقطع الأيسر: $leftId → المقطع الأيمن: $rightText',
    );
  }

  String dipCurrentCutSummary(List<int>? appliedRgb) {
    if (appliedRgb != null) {
      return _pick(
        zh: '当前切点：纯色过渡 · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        en: 'Current cut: Dip to Color · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        ja: '現在のカット点: 単色ディップ · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        es: 'Corte actual: Dip to Color · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
        ar: 'نقطة القطع الحالية: انتقال لوني · RGB(${appliedRgb[0]}, ${appliedRgb[1]}, ${appliedRgb[2]})',
      );
    }
    return _pick(
      zh: '当前切点：无纯色过渡转场',
      en: 'Current cut: no Dip to Color transition',
      ja: '現在のカット点: 単色ディップ遷移なし',
      es: 'Corte actual: sin transición Dip to Color',
      ar: 'نقطة القطع الحالية: لا يوجد انتقال تلاشي لوني',
    );
  }

  String dipBlackPresetLabel(bool isApplied) => _pick(
    zh: '黑场过渡${isApplied ? ' ●' : ''}',
    en: 'Dip to Black${isApplied ? ' ●' : ''}',
    ja: 'ブラックディップ${isApplied ? ' ●' : ''}',
    es: 'Fundido a negro${isApplied ? ' ●' : ''}',
    ar: 'تلاشي إلى الأسود${isApplied ? ' ●' : ''}',
  );

  String dipWhitePresetLabel(bool isApplied) => _pick(
    zh: '白场过渡${isApplied ? ' ●' : ''}',
    en: 'Dip to White${isApplied ? ' ●' : ''}',
    ja: 'ホワイトディップ${isApplied ? ' ●' : ''}',
    es: 'Fundido a blanco${isApplied ? ' ●' : ''}',
    ar: 'تلاشي إلى الأبيض${isApplied ? ' ●' : ''}',
  );

  String get dipBeforeFramesLabel => _pick(
    zh: '切点前（工程帧）',
    en: 'Before cut (project frames)',
    ja: 'カット点前（プロジェクトフレーム）',
    es: 'Antes del corte (fotogramas)',
    ar: 'قبل القطع (إطارات المشروع)',
  );

  String get dipAfterFramesLabel => _pick(
    zh: '切点后（工程帧）',
    en: 'After cut (project frames)',
    ja: 'カット点後（プロジェクトフレーム）',
    es: 'Después del corte (fotogramas)',
    ar: 'بعد القطع (إطارات المشروع)',
  );

  String get dipApplyButton => _pick(
    zh: '应用纯色过渡',
    en: 'Apply Dip to Color',
    ja: '単色ディップを適用',
    es: 'Aplicar Dip to Color',
    ar: 'تطبيق التلاشي اللوني',
  );

  String get dipRemoveButton => _pick(
    zh: '移除 Dip',
    en: 'Remove Dip',
    ja: 'Dip を削除',
    es: 'Eliminar Dip',
    ar: 'إزالة Dip',
  );

  String get dipFooterHonesty => _pick(
    zh: '支持黑场 / 白场预设与内联自定义 RGB（0..255），零弹窗；与其他转场或变速曲线互斥时显示拒绝码。不附加转场音频淡化。',
    en: 'Supports Black / White presets and inline custom RGB (0..255) with zero modals; shows refusal codes when conflicting with other transitions or speed curves. Does not attach audio crossfades.',
    ja: 'ブラック/ホワイトプリセットとインラインカスタム RGB（0..255）に対応（モーダルなし）。他の遷移や速度カーブと競合する場合は拒否コードを表示します。遷移音声フェードは自動付加しません。',
    es: 'Admite preajustes Negro / Blanco y RGB personalizado en línea (0..255) sin ventanas modales; muestra códigos de rechazo si hay conflicto con otras transiciones o curvas de velocidad. No añade fundido de audio.',
    ar: 'يدعم الإعدادات المسبقة للأسود والأبيض وألوان RGB المخصصة المضمّنة (0..255) دون نوافذ منبثقة؛ يعرض رموز الرفض عند التعارض مع انتقالات أخرى أو منحنيات سرعة. لا يضيف تلاشي صوت تلقائي.',
  );

  String formatDipOutcome({
    required bool ok,
    required bool isRemove,
    required String? errorCode,
    required String rawMessage,
  }) {
    if (locale == StudioUiLocale.zhHans) {
      return rawMessage;
    }
    if (ok) {
      return isRemove
          ? _pick(
              zh: rawMessage,
              en: 'Dip to Color transition removed (undoable).',
              ja: '単色ディップ遷移を削除しました（元に戻せます）。',
              es: 'Transición Dip to Color eliminada (se puede deshacer).',
              ar: 'تمت إزالة انتقال التلاشي اللوني (قابل للتراجع).',
            )
          : _pick(
              zh: rawMessage,
              en: 'Dip to Color transition applied (undoable).',
              ja: '単色ディップ遷移を適用しました（元に戻せます）。',
              es: 'Transición Dip to Color aplicada (se puede deshacer).',
              ar: 'تم تطبيق انتقال التلاشي اللوني (قابل للتراجع).',
            );
    }
    final code = errorCode;
    return switch (code) {
      'CLIP_NOT_FOUND' => dipErrClipNotFound,
      'TRANSITION_RANGE' => dipErrTransitionRange,
      'UNSUPPORTED_EDIT_TECHNIQUE' => dipErrInvalidRgb,
      'TRANSITION_NOT_ADJACENT' => _pick(
        zh: rawMessage,
        en: 'No adjacent clip on the same track after selection: TRANSITION_NOT_ADJACENT; project unchanged',
        ja: '選択クリップの後に同一トラック上の隣接クリップがありません: TRANSITION_NOT_ADJACENT（プロジェクト未変更）',
        es: 'No hay clip adyacente en la misma pista tras la selección: TRANSITION_NOT_ADJACENT; proyecto sin cambios',
        ar: 'لا يوجد مقطع مجاور على نفس المسار بعد التحديد: TRANSITION_NOT_ADJACENT؛ لم يتغير المشروع',
      ),
      _ when code != null && code.isNotEmpty => _pick(
        zh: rawMessage,
        en: 'Dip to Color edit refused ($code); project unchanged',
        ja: '単色ディップ編集が拒否されました（$code）。プロジェクト未変更',
        es: 'Edición Dip to Color rechazada ($code); proyecto sin cambios',
        ar: 'تم رفض تعديل التلاشي اللوني ($code)؛ لم يتغير المشروع',
      ),
      _ => rawMessage,
    };
  }
}
