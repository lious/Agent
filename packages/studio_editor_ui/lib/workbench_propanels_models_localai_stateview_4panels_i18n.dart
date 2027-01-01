/// 5-locale (zh-Hans / en / ja / es / ar) + Arabic RTL i18n module for Slice X55:
/// - professional_workbench_panels.dart
/// - studio_workbench_models.dart
/// - local_ai_background_tasks.dart
/// - workbench_state_view.dart
///
/// Pure Dart / Flutter Web-safe (zero dart:io, dart:ffi, dart:html,
/// package:flutter/material.dart, DateTime.now, Timer, or runtimeType.toString).
library;

import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

/// Structured message codes for workspace layout persistence & CRUD status so
/// callers can evaluate localized copy live at build() time.
enum WorkspaceLayoutMessageCode {
  none,
  corruptConfig,
  schemaIncompatible,
  missingList,
  corruptEntry,
  lastActiveMissing,
  corruptJson,
  storageMemoryOnly,
  storageWebLocalStorage,
  storageNativeFile,
  writeFailed,
  readFailed,
  layoutNotFound,
  switched,
  enterName,
  cannotOverwritePreset,
  duplicateNameConfirm,
  overwritten,
  saved,
  cancelledOverwrite,
  cannotDeletePreset,
  deleted,
  restoredDefault,
}

final class WorkbenchProPanelsI18n {
  const WorkbenchProPanelsI18n(this.locale);

  final StudioUiLocale locale;

  static WorkbenchProPanelsI18n of(BuildContext context) =>
      WorkbenchProPanelsI18n(
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans,
      );

  static const WorkbenchProPanelsI18n zhDefault = WorkbenchProPanelsI18n(
    StudioUiLocale.zhHans,
  );

  // Canonical internal tab keys (match existing ProfessionalWorkbenchController tab IDs).
  static const String tabBasic = '基础';
  static const String tabMotion = '动效';
  static const String tabColor = '调色';
  static const String tabMixer = '混音';
  static const String tabCaptions = '动态字幕';
  static const String tabBrand = '品牌';

  // Canonical default audio sub-bus seed names (preserves existing controller expectations).
  static const String busSeedDialogue = '对白';
  static const String busSeedMusic = '音乐';
  static const String busSeedSfx = '音效';

  // Search keywords for accordion sections (multi-lingual so search works in all 5 locales).
  static const List<String> kwBasicMotion = <String>[
    '动效', '关键帧', '曲线', '定格', '淡入淡出',
    'motion', 'keyframe', 'curve', 'freeze', 'fade',
  ];
  static const List<String> kwMattingMask = <String>[
    '抠像', '蒙版', '矢量', '缩略图', '数据图形',
    'matting', 'mask', 'vector', 'thumbnail', 'graphic',
  ];
  static const List<String> kwSmartAssist = <String>[
    '构图', '切镜', '防抖', '高光', '空镜', '语气词', '社交',
    'reframe', 'scene', 'stabilization', 'broll', 'social',
  ];
  static const List<String> kwGeometry = <String>[
    '几何', '去隔行', '纠偏', '旋转', '透视', '切变',
    'deinterlace', 'deskew', 'rotate', 'keystone', 'perspective', 'shear',
  ];
  static const List<String> kwBlur = <String>[
    '模糊', '方向模糊', '智能模糊', '滤镜',
    'blur', 'directional', 'smart', 'filter',
  ];
  static const List<String> kwTransition = <String>[
    '转场', '推拉', '滑动', '擦除', '闪黑', '光圈',
    'transition', 'push', 'slide', 'wipe', 'dip', 'iris',
  ];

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

  // --- 1. WorkbenchStateView ---
  String stateKindLabel(String kindName) => switch (kindName) {
    'loading' => _pick(
      zh: '加载中',
      en: 'Loading',
      ja: '読み込み中',
      es: 'Cargando',
      ar: 'جارٍ التحميل',
    ),
    'empty' => _pick(
      zh: '暂无内容',
      en: 'Empty',
      ja: 'コンテンツなし',
      es: 'Sin contenido',
      ar: 'لا يوجد محتوى',
    ),
    _ => _pick(
      zh: '错误',
      en: 'Error',
      ja: 'エラー',
      es: 'Error',
      ar: 'خطأ',
    ),
  };

  // --- 2. LocalAiBackgroundKind ---
  String localAiKindTitleByName(String kindName) => switch (kindName) {
    'stemSplit' => _pick(
      zh: 'AI 人声分轨',
      en: 'AI Vocal Stem Split',
      ja: 'AI ボーカル分離',
      es: 'Separación vocal IA',
      ar: 'فصل الصوت بالذكاء الاصطناعي',
    ),
    'inpaint' => _pick(
      zh: 'AI 智能擦除',
      en: 'AI Smart Erase',
      ja: 'AI スマート消去',
      es: 'Borrado inteligente IA',
      ar: 'مسح ذكي بالذكاء الاصطناعي',
    ),
    'superResolution' => _pick(
      zh: 'AI 超分辨率',
      en: 'AI Super Resolution',
      ja: 'AI 超解像',
      es: 'Superresolución IA',
      ar: 'الدقة الفائقة بالذكاء الاصطناعي',
    ),
    'tts' => _pick(
      zh: 'AI 语音合成',
      en: 'AI Speech Synthesis',
      ja: 'AI 音声合成',
      es: 'Síntesis de voz IA',
      ar: 'توليد الصوت بالذكاء الاصطناعي',
    ),
    _ => _pick(
      zh: '本地音乐生成',
      en: 'Local Music Generation',
      ja: 'ローカル音楽生成',
      es: 'Generación musical local',
      ar: 'توليد موسيقى محلي',
    ),
  };

  // --- 3. StudioWorkbenchModels (WorkspaceLayout) ---
  String layoutMessage(
    WorkspaceLayoutMessageCode code, {
    String arg = '',
  }) => switch (code) {
    WorkspaceLayoutMessageCode.none => '',
    WorkspaceLayoutMessageCode.corruptConfig => _pick(
      zh: '布局配置损坏，已回退默认 Edit 布局',
      en: 'Layout config corrupted; fell back to default Edit layout',
      ja: 'レイアウト設定が破損しているため、デフォルトの Edit に戻しました',
      es: 'Configuración de diseño dañada; se restauró el diseño Edit predeterminado',
      ar: 'إعداد التخطيط تالف؛ تم الرجوع إلى تخطيط Edit الافتراضي',
    ),
    WorkspaceLayoutMessageCode.schemaIncompatible => _pick(
      zh: '布局配置 schema 版本不兼容（期望 $arg），已回退默认 Edit 布局',
      en: 'Incompatible layout schema version (expected $arg); fell back to Edit',
      ja: 'レイアウトのスキーマ版が非互換です（期待値 $arg）。Edit に戻しました',
      es: 'Versión de esquema incompatible (esperado $arg); se restauró Edit',
      ar: 'إصدار مخطط التخطيط غير متوافق (المتوقع $arg)؛ تم الرجوع إلى Edit',
    ),
    WorkspaceLayoutMessageCode.missingList => _pick(
      zh: '布局配置缺少有效列表，已回退默认 Edit 布局',
      en: 'Layout config missing valid list; fell back to default Edit layout',
      ja: '有効なレイアウト一覧がないため、デフォルトの Edit に戻しました',
      es: 'Falta una lista válida de diseños; se restauró Edit',
      ar: 'قائمة التخطيطات الصالحة مفقودة؛ تم الرجوع إلى Edit',
    ),
    WorkspaceLayoutMessageCode.corruptEntry => _pick(
      zh: '布局配置条目损坏，已回退默认 Edit 布局',
      en: 'Layout entry corrupted; fell back to default Edit layout',
      ja: 'レイアウト項目が破損しているため、デフォルトの Edit に戻しました',
      es: 'Entrada de diseño dañada; se restauró Edit',
      ar: 'عنصر التخطيط تالف؛ تم الرجوع إلى Edit',
    ),
    WorkspaceLayoutMessageCode.lastActiveMissing => _pick(
      zh: '上次使用的布局已不存在，已回退默认 Edit 布局',
      en: 'Last active layout no longer exists; fell back to Edit',
      ja: '前回使用したレイアウトが存在しないため、Edit に戻しました',
      es: 'El último diseño activo ya no existe; se restauró Edit',
      ar: 'آخر تخطيط نشط غير موجود؛ تم الرجوع إلى Edit',
    ),
    WorkspaceLayoutMessageCode.corruptJson => _pick(
      zh: '布局配置 JSON 损坏，已回退默认 Edit 布局',
      en: 'Layout JSON corrupted; fell back to default Edit layout',
      ja: 'レイアウト JSON が破損しているため、デフォルトの Edit に戻しました',
      es: 'JSON de diseño dañado; se restauró el diseño Edit predeterminado',
      ar: 'ملف JSON للتخطيط تالف؛ تم الرجوع إلى تخطيط Edit الافتراضي',
    ),
    WorkspaceLayoutMessageCode.storageMemoryOnly => _pick(
      zh: '未配置本机布局存储，重开后不保留',
      en: 'Local layout storage not configured; changes will not persist after restart',
      ja: 'ローカル保存が未設定のため、再起動後は保持されません',
      es: 'Almacenamiento local no configurado; no persistirá tras reiniciar',
      ar: 'التخزين المحلي غير مهيأ؛ لن تُحفظ التغييرات بعد إعادة التشغيل',
    ),
    WorkspaceLayoutMessageCode.storageWebLocalStorage => _pick(
      zh: 'Web 布局保存在浏览器 localStorage（$arg），可能被浏览器清理、不跨设备同步',
      en: 'Web layouts are stored in browser localStorage ($arg); may be cleared and do not sync across devices',
      ja: 'Web レイアウトはブラウザの localStorage（$arg）に保存され、端末間同期は行いません',
      es: 'Los diseños web se guardan en localStorage ($arg); pueden borrarse y no se sincronizan',
      ar: 'تُحفظ تخطيطات الويب في localStorage ($arg)؛ قد تُمسح ولا تتزامن عبر الأجهزة',
    ),
    WorkspaceLayoutMessageCode.storageNativeFile => _pick(
      zh: '本机布局保存在应用配置目录 $arg（不随工程文件保存）',
      en: 'Native layouts are stored in app config $arg (not saved inside project files)',
      ja: 'ローカルレイアウトはアプリ設定 $arg に保存されます（プロジェクト内には保存されません）',
      es: 'Los diseños locales se guardan en la configuración $arg (fuera del proyecto)',
      ar: 'تُحفظ التخطيطات المحلية في إعداد التطبيق $arg (خارج ملف المشروع)',
    ),
    WorkspaceLayoutMessageCode.writeFailed => _pick(
      zh: '写入本机布局配置失败，当前改动仅在本次会话内生效',
      en: 'Failed to write local layout config; changes apply to this session only',
      ja: 'ローカルレイアウトの書き込みに失敗しました。変更はこのセッションのみ有効です',
      es: 'Error al guardar el diseño local; los cambios solo aplican a esta sesión',
      ar: 'فشل حفظ تخطيط الجهاز؛ تسري التغييرات في هذه الجلسة فقط',
    ),
    WorkspaceLayoutMessageCode.readFailed => _pick(
      zh: '读取本机布局配置失败，已回退默认 Edit 布局',
      en: 'Failed to read local layout config; fell back to default Edit layout',
      ja: 'ローカルレイアウトの読み込みに失敗したため、Edit に戻しました',
      es: 'Error al leer el diseño local; se restauró Edit',
      ar: 'فشل قراءة تخطيط الجهاز؛ تم الرجوع إلى Edit',
    ),
    WorkspaceLayoutMessageCode.layoutNotFound => _pick(
      zh: '布局不存在，已回退默认 Edit 布局',
      en: 'Layout not found; fell back to default Edit layout',
      ja: 'レイアウトが見つからないため、Edit に戻しました',
      es: 'Diseño no encontrado; se restauró Edit',
      ar: 'التخطيط غير موجود؛ تم الرجوع إلى Edit',
    ),
    WorkspaceLayoutMessageCode.switched => _pick(
      zh: '已切换布局：$arg',
      en: 'Switched layout: $arg',
      ja: 'レイアウトを切り替えました：$arg',
      es: 'Diseño cambiado: $arg',
      ar: 'تم التبديل إلى التخطيط: $arg',
    ),
    WorkspaceLayoutMessageCode.enterName => _pick(
      zh: '请输入布局名称',
      en: 'Please enter a layout name',
      ja: 'レイアウト名を入力してください',
      es: 'Introduce un nombre de diseño',
      ar: 'يرجى إدخال اسم التخطيط',
    ),
    WorkspaceLayoutMessageCode.cannotOverwritePreset => _pick(
      zh: '不能覆盖内置预设名称「$arg」',
      en: 'Cannot overwrite built-in preset "$arg"',
      ja: '組み込みプリセット「$arg」は上書きできません',
      es: 'No se puede sobrescribir el ajuste preestablecido "$arg"',
      ar: 'لا يمكن استبدال الإعداد المسبق المدمج "$arg"',
    ),
    WorkspaceLayoutMessageCode.duplicateNameConfirm => _pick(
      zh: '已存在同名布局「$arg」，请确认是否覆盖',
      en: 'Layout "$arg" already exists; confirm overwrite',
      ja: '同名のレイアウト「$arg」が既にあります。上書きを確認してください',
      es: 'Ya existe el diseño "$arg"; confirma si deseas sobrescribirlo',
      ar: 'يوجد تخطيط بالاسم "$arg" بالفعل؛ يرجى تأكيد الاستبدال',
    ),
    WorkspaceLayoutMessageCode.overwritten => _pick(
      zh: '已覆盖布局：$arg',
      en: 'Overwrote layout: $arg',
      ja: 'レイアウトを上書きしました：$arg',
      es: 'Diseño sobrescrito: $arg',
      ar: 'تم استبدال التخطيط: $arg',
    ),
    WorkspaceLayoutMessageCode.saved => _pick(
      zh: '已保存布局：$arg',
      en: 'Saved layout: $arg',
      ja: 'レイアウトを保存しました：$arg',
      es: 'Diseño guardado: $arg',
      ar: 'تم حفظ التخطيط: $arg',
    ),
    WorkspaceLayoutMessageCode.cancelledOverwrite => _pick(
      zh: '已取消覆盖',
      en: 'Overwrite cancelled',
      ja: '上書きをキャンセルしました',
      es: 'Sobrescritura cancelada',
      ar: 'تم إلغاء الاستبدال',
    ),
    WorkspaceLayoutMessageCode.cannotDeletePreset => _pick(
      zh: '内置预设不可删除',
      en: 'Built-in presets cannot be deleted',
      ja: '組み込みプリセットは削除できません',
      es: 'Los ajustes preestablecidos no se pueden eliminar',
      ar: 'لا يمكن حذف الإعدادات المسبقة المدمجة',
    ),
    WorkspaceLayoutMessageCode.deleted => _pick(
      zh: '已删除布局：$arg',
      en: 'Deleted layout: $arg',
      ja: 'レイアウトを削除しました：$arg',
      es: 'Diseño eliminado: $arg',
      ar: 'تم حذف التخطيط: $arg',
    ),
    WorkspaceLayoutMessageCode.restoredDefault => _pick(
      zh: '已恢复默认布局（Edit）',
      en: 'Restored default layout (Edit)',
      ja: 'デフォルトレイアウト（Edit）に戻しました',
      es: 'Diseño predeterminado restaurado (Edit)',
      ar: 'تمت استعادة التخطيط الافتراضي (Edit)',
    ),
  };

  // --- 4. ProfessionalWorkbenchPanels ---
  String editModeLabel(String modeName) => switch (modeName) {
    'select' => _pick(zh: '选择', en: 'Select', ja: '選択', es: 'Seleccionar', ar: 'تحديد'),
    'ripple' => _pick(zh: '波纹 Ripple', en: 'Ripple', ja: 'リップル', es: 'Ondulación', ar: 'تموج'),
    'roll' => _pick(zh: '滚动 Roll', en: 'Roll', ja: 'ロール', es: 'Desplazar', ar: 'تمرير'),
    'slip' => _pick(zh: '滑移 Slip', en: 'Slip', ja: 'スリップ', es: 'Deslizar', ar: 'انزلاق'),
    _ => _pick(zh: '滑动 Slide', en: 'Slide', ja: 'スライド', es: 'Mover', ar: 'إزاحة'),
  };

  String get stepBackFrame => _pick(zh: '−1帧', en: '−1f', ja: '−1F', es: '−1f', ar: '−1 إطار');
  String get stepForwardFrame => _pick(zh: '+1帧', en: '+1f', ja: '+1F', es: '+1f', ar: '+1 إطار');
  String get edgeIn => _pick(zh: '入点', en: 'In', ja: 'イン点', es: 'Entrada', ar: 'بداية');
  String get edgeOut => _pick(zh: '出点', en: 'Out', ja: 'アウト点', es: 'Salida', ar: 'نهاية');
  String activeEdgeLabel(bool isIn) => _pick(
    zh: '作用边缘：${isIn ? edgeIn : edgeOut}',
    en: 'Active edge: ${isIn ? edgeIn : edgeOut}',
    ja: '対象エッジ：${isIn ? edgeIn : edgeOut}',
    es: 'Borde activo: ${isIn ? edgeIn : edgeOut}',
    ar: 'الحافة النشطة: ${isIn ? edgeIn : edgeOut}',
  );
  String statusEdgeChanged(bool isIn) => _pick(
    zh: '工具栏步进作用边缘：${isIn ? edgeIn : edgeOut}',
    en: 'Toolbar step edge: ${isIn ? edgeIn : edgeOut}',
    ja: 'ステップ対象エッジ：${isIn ? edgeIn : edgeOut}',
    es: 'Borde de paso: ${isIn ? edgeIn : edgeOut}',
    ar: 'حافة خطوة شريط الأدوات: ${isIn ? edgeIn : edgeOut}',
  );
  String get allowAsync => _pick(zh: '允许不同步', en: 'Allow Async', ja: '非同期を許可', es: 'Permitir desincronía', ar: 'السماح بعدم التزامن');
  String get unlinkAv => _pick(zh: '音画分离', en: 'Unlink A/V', ja: '映像/音声分離', es: 'Desvincular A/V', ar: 'فصل الصوت والصورة');
  String get relinkAv => _pick(zh: '音画重连', en: 'Relink A/V', ja: '映像/音声再連結', es: 'Revincular A/V', ar: 'إعادة ربط الصوت والصورة');
  String get jlFrames => _pick(zh: 'J/L 帧数', en: 'J/L Frames', ja: 'J/L フレーム数', es: 'Cuadros J/L', ar: 'إطارات J/L');
  String get createCompound => _pick(zh: '创建复合片段', en: 'Create Compound', ja: '複合クリップ作成', es: 'Crear compuesto', ar: 'إنشاء مقطع مركب');
  String get decomposeCompound => _pick(zh: '分解复合片段', en: 'Decompose Compound', ja: '複合クリップ分解', es: 'Descomponer', ar: 'تفكيك المقطع المركب');
  String get multicamAudioSync => _pick(zh: '多机位音频对齐', en: 'Multicam Audio Sync', ja: 'マルチカム音声同期', es: 'Sincronía multicámara', ar: 'مزامنة صوت متعدد الكاميرات');
  String get unselectedClip => _pick(zh: '未选择', en: 'None', ja: '未選択', es: 'Ninguno', ar: 'لا شيء');
  String clipHeader(String? label) => _pick(
    zh: '片段：${label ?? unselectedClip}',
    en: 'Clip: ${label ?? unselectedClip}',
    ja: 'クリップ：${label ?? unselectedClip}',
    es: 'Clip: ${label ?? unselectedClip}',
    ar: 'المقطع: ${label ?? unselectedClip}',
  );
  String get seqBgUpdated => _pick(zh: '已更新序列背景', en: 'Sequence background updated', ja: 'シーケンス背景を更新しました', es: 'Fondo de secuencia actualizado', ar: 'تم تحديث خلفية التسلسل');
  String get secBasicMotion => _pick(zh: '基础动效与关键帧', en: 'Basic Motion & Keyframes', ja: '基本モーションとキーフレーム', es: 'Movimiento básico y fotogramas clave', ar: 'الحركة الأساسية والإطارات المفتاحية');
  String get secMattingMask => _pick(zh: '抠像、蒙版与图文', en: 'Matting, Masks & Graphics', ja: 'マット・マスク・グラフィック', es: 'Recorte, máscaras y gráficos', ar: 'القص والأقنعة والرسومات');
  String get secSmartAssist => _pick(zh: '智能剪辑与镜头辅助', en: 'Smart Editing & Shot Assist', ja: 'スマート編集とショット補助', es: 'Edición inteligente y asistencia', ar: 'التحرير الذكي ومساعدة اللقطات');
  String get secGeometry => _pick(zh: '几何、旋转与透视', en: 'Geometry, Rotation & Perspective', ja: '幾何・回転・遠近', es: 'Geometría, rotación y perspectiva', ar: 'الهندسة والتدوير والمنظور');
  String get secBlur => _pick(zh: '模糊与画面处理', en: 'Blur & Visual Processing', ja: 'ぼかしと映像処理', es: 'Desenfoque y proceso visual', ar: 'التمويه ومعالجة الصورة');
  String get secTransition => _pick(zh: '转场控制', en: 'Transition Controls', ja: 'トランジション制御', es: 'Controles de transición', ar: 'عناصر التحكم بالانتقال');
  String get secAudioA5Title => _pick(zh: '轨道静音/独奏与音量关键帧（A5）', en: 'Track Mute/Solo & Gain Keyframes (A5)', ja: 'トラックミュート/ソロと音量キーフレーム（A5）', es: 'Silencio/Solo y volumen (A5)', ar: 'كتم/عزل المسار ومفاتيح الصوت (A5)');
  String get secAudioA5Sub => _pick(zh: 'SetAudioTrackState · SetGainKeyframe · 1 步撤销', en: 'SetAudioTrackState · SetGainKeyframe · 1-step Undo', ja: 'SetAudioTrackState · SetGainKeyframe · 1 ステップ元に戻す', es: 'SetAudioTrackState · SetGainKeyframe · Deshacer en 1 paso', ar: 'SetAudioTrackState · SetGainKeyframe · تراجع بخطوة واحدة');
  String get secAudioA6Title => _pick(zh: '淡入淡出包络、主总线与响度诊断（A6）', en: 'Fade Envelopes, Master Bus & Loudness (A6)', ja: 'フェード・マスターバス・ラウドネス診断（A6）', es: 'Fundidos, bus maestro y sonoridad (A6)', ar: 'التلاشي والناقل الرئيسي وقياس الجهارة (A6)');
  String get secAudioA6Sub => _pick(zh: 'CompoundEditOperation · SetMasterAudio · 5 锁常驻', en: 'CompoundEditOperation · SetMasterAudio · 5 Honesty Locks', ja: 'CompoundEditOperation · SetMasterAudio · 5 ロック常駐', es: 'CompoundEditOperation · SetMasterAudio · 5 bloqueos', ar: 'CompoundEditOperation · SetMasterAudio · 5 أقفال ثابتة');
  String get secCapC2Title => _pick(zh: '批量字幕编辑与 I-010 诊断（C2）', en: 'Batch Caption Editing & I-010 Diagnostics (C2)', ja: '一括字幕編集と I-010 診断（C2）', es: 'Edición masiva y diagnóstico I-010 (C2)', ar: 'تحرير الترجمة المجمع وتشخيص I-010 (C2)');
  String get secCapC2Sub => _pick(zh: '重叠检测 · 零烧录 · 手改保护 · SRT/VTT/ASS', en: 'Overlap check · Zero burn-in · Manual lock · SRT/VTT/ASS', ja: '重複検出・焼込み無し・手動保護・SRT/VTT/ASS', es: 'Solapamientos · Sin quemado · Protección manual · SRT/VTT/ASS', ar: 'كشف التداخل · دون حرق · حماية التعديل اليدوي · SRT/VTT/ASS');
  String get secCapC3Title => _pick(zh: '字幕动效预设与外部导入/ASR 合并（C3）', en: 'Caption Motion Presets & Import/ASR Merge (C3)', ja: '字幕モーションと外部取込/ASR 統合（C3）', es: 'Estilos de subtítulos e importación/ASR (C3)', ar: 'قوالب حركة الترجمة والدمج (C3)');
  String get secCapC3Sub => _pick(zh: '动效预设 · SRT/VTT/ASS 导入 · ASR 手改保护 · 零烧录', en: 'Motion presets · SRT/VTT/ASS import · Manual lock · Zero burn-in', ja: 'モーション・SRT/VTT/ASS 取込・手動保護・焼込み無し', es: 'Estilos · Importación SRT/VTT/ASS · Protección ASR · Sin quemado', ar: 'قوالب الحركة · استيراد SRT/VTT/ASS · حماية اليدوي · دون حرق');
  String get secCapC4Title => _pick(zh: '字幕时间线编辑与 ASS 字体回退/交付包（C4）', en: 'Caption Timeline Edit & ASS Fallback/Delivery (C4)', ja: '字幕タイムライン編集と ASS フォントフォールバック（C4）', es: 'Línea de tiempo y entrega ASS (C4)', ar: 'تحرير الخط الزمني وتسليم ASS (C4)');
  String get secCapC4Sub => _pick(zh: '增删拆合 · ±100ms 微调 · 字体回退 · SHA-256 交付门禁', en: 'CRUD/Split/Merge · ±100ms nudge · Font fallback · SHA-256 gate', ja: '追加削除分割統合・±100ms 微調整・フォント代替・SHA-256', es: 'Editar/Dividir · ±100ms · Fuente alternativa · SHA-256', ar: 'تعديل/تقسيم · ضبط ±100ms · بديل الخط · بوابة SHA-256');
  String get secCapC6Title => _pick(zh: '字幕体检与一键修复（C6）', en: 'Caption QA & One-Click Autofix (C6)', ja: '字幕チェックとワンクリック修正（C6）', es: 'Revisión y reparación de subtítulos (C6)', ar: 'فحص الترجمة والإصلاح الفوري (C6)');
  String get secCapC6Sub => _pick(zh: 'Netflix/YouTube/短视频三预设 · 手改锁定保护 · 一步撤销', en: 'Netflix/YouTube/Shorts presets · Manual lock · 1-step Undo', ja: 'Netflix/YouTube/ショート 3 プリセット・手動保護・1 ステップ取消', es: 'Presets Netflix/YouTube/Shorts · Bloqueo manual · 1 paso', ar: 'قوالب Netflix/YouTube/Shorts · حماية اليدوي · تراجع بخطوة');
  String get secCapC7Title => _pick(zh: '双语字幕对照与旁路导出审计（C7）', en: 'Bilingual Caption View & Sidecar Audit (C7)', ja: 'バイリンガル字幕対照とサイドカー監査（C7）', es: 'Subtítulos bilingües y auditoría sidecar (C7)', ar: 'الترجمة ثنائية اللغة وتدقيق التصدير الجانبي (C7)');
  String get secCapC7Sub => _pick(zh: '主副排列 · RTL 安全区 · SRT/VTT/ASS 字体回退审计 · 零烧录', en: 'Primary/Secondary · RTL safe zone · Font fallback audit · Zero burn-in', ja: '主副配置・RTL 安全域・フォント監査・焼込み無し', es: 'Primario/Secundario · Zona segura RTL · Auditoría · Sin quemado', ar: 'أساسي/ثانوي · منطقة أمان RTL · تدقيق الخطوط · دون حرق');

  String get reverseDisabled => _pick(zh: '倒放', en: 'Reverse', ja: '逆再生', es: 'Reversa', ar: 'عكس');
  String get freezeDisabled => _pick(zh: '定格 1 秒', en: 'Freeze 1s', ja: '1 秒フリーズ', es: 'Congelar 1 s', ar: 'تجميد ثانية');
  String get reverseClipTitle => _pick(zh: '倒放（画面与该片段节目音频）', en: 'Reverse (video & clip program audio)', ja: '逆再生（映像とクリップ音声）', es: 'Reversa (video y audio del clip)', ar: 'عكس (الفيديو وصوت المقطع)');
  String get freezeClipTitle => _pick(zh: '定格（画面保持首帧，该片段节目音频静音）', en: 'Freeze (hold first frame, mute clip audio)', ja: 'フリーズ（先頭フレーム保持・音声ミュート）', es: 'Congelar (primer cuadro, silenciar audio)', ar: 'تجميد (تثبيت الإطار الأول وكتم الصوت)');
  String get preservePitchTitle => _pick(zh: '变速保调（该片段节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线）', en: 'Preserve pitch (clip audio: constant rate, segmented timeMap & speedCurve)', ja: 'ピッチ維持（一定速度・分割 timeMap・speedCurve 対応）', es: 'Conservar tono (velocidad constante, timeMap y speedCurve)', ar: 'حفظ طبقة الصوت (سرعة ثابتة و timeMap ومنحنى السرعة)');
  String get shapeMask => _pick(zh: '形状蒙版', en: 'Shape Mask', ja: 'シェイプマスク', es: 'Máscara de forma', ar: 'قناع الشكل');
  String get feather => _pick(zh: '羽化', en: 'Feather', ja: '境界ぼかし', es: 'Calado', ar: 'تدرج الحافة');
  String get maskInvert => _pick(zh: '反转蒙版', en: 'Invert Mask', ja: 'マスク反転', es: 'Invertir máscara', ar: 'عكس القناع');
  String get adjustmentLayer => _pick(zh: '调节图层', en: 'Adjustment Layer', ja: '調整レイヤー', es: 'Capa de ajuste', ar: 'طبقة التعديل');
  String get motionHonestyNote => _pick(
    zh: '12 项视觉动效曲线（透明度、裁切、2D 变换）与形状蒙版已接入节目监视器与桌面离线导出，调节图层（color.exposure 与完整调色栈：三段 LUT/色轮/HSL/曲线）已接入节目监视器与桌面离线导出，视频片段倒放/定格已接入节目监视器与桌面离线导出（画面取样与该片段节目音频：倒放按采样帧倒序，定格静音；链接音频片段需自身开启或保留完整链接组），audio.gainDb 曲线已接入节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线保调已接入该片段节目音频（原生转场含上轨调节图层 Push/Slide/Zoom，以及 Web 导出含非恒等动效/蒙版/调节图层或已启用倒放/定格时显式拒绝）',
    en: '12 visual motion curves, shape masks, adjustment layers (exposure + full LUT/wheels/HSL/curves), clip reverse/freeze, audio.gainDb curves, and WSOLA pitch preservation are wired to desktop monitor & offline export; unsupported Web export paths fail closed explicitly.',
    ja: '12 種のモーション曲線・シェイプマスク・調整レイヤー・逆再生/フリーズ・audio.gainDb・WSOLA ピッチ維持はデスクトップ監看とオフライン書出に接続済みです（未対応の Web 書出は明示拒否）。',
    es: 'Las 12 curvas visuales, máscaras, capas de ajuste, reversa/congelado, audio.gainDb y preservación de tono WSOLA están conectadas al monitor y exportación de escritorio; Web rechaza rutas no soportadas.',
    ar: 'تم ربط 12 منحنى حركة والأقنعة وطبقات التعديل والعكس/التجميد ومنحنى الصوت وحفظ الطبقة بمعاينة وتصدير سطح المكتب؛ وترفض المسارات غير المدعومة على الويب صراحةً.',
  );
  String get legacyReverseNote => _pick(
    zh: '旧文档级倒放/定格开关保持禁用（不开放文档 P2 timeMap）；请使用上方「倒放（画面与该片段节目音频）」「定格（画面保持首帧，该片段节目音频静音）」开关。默认未链接模式下，勾选视频片段不会自动作用于音轨上的独立音频片段：仅当该片段自身有节目音频贡献（如内嵌音频模式或选中音频片段），或工程保留完整链接组且音频端未单独设置时，音频才按采样帧倒序或静音；保调见下方说明。',
    en: 'Legacy document-level reverse/freeze switches stay disabled (P2 timeMap remains closed); use the clip-level switches above. Unlinked video clips do not auto-mutate separate audio clips.',
    ja: '旧ドキュメント単位の逆再生/フリーズは無効のままです。上部のクリップ単位スイッチを使用してください。',
    es: 'Los interruptores heredados de documento siguen desactivados; usa los interruptores de clip anteriores.',
    ar: 'تبقى مفاتيح العكس/التجميد القديمة على مستوى المستند معطلة؛ استخدم مفاتيح المقطع أعلاه.',
  );
  String get wsolaPitchNote => _pick(
    zh: '变速保调使用纯 Dart WSOLA，作用于该片段节目音频：支持恒定速率（速率不为 1）与分段线性 timeMap（逐段 WSOLA + 段边界 5 ms 淡入淡出衔接），速率为 1 或定格时不改变输出；studio.fx/speedCurve 变速曲线按约 40 ms（不短于 20 ms，慢速区间按速率自适应拉长以满足 20 ms WSOLA 源窗下限）的微段量化后逐段 WSOLA，段边界 5 ms 淡入淡出衔接；曲线微段内部相对真实曲线的时间偏差目标不超过 2 ms，慢速或速率变化极快的区间可能略大。片段自身源或目标时长不足 20 ms（或分段 timeMap 含短于 20 ms 的分段）时退化为线性重采样，不保证保调。默认未链接模式下，视频片段的开关不会自动作用于音轨上的独立音频片段。文档级 RateStretch 保调仍拒绝。',
    en: 'Pitch preservation uses pure-Dart WSOLA with 5 ms segment crossfades for constant rate, piecewise timeMap, and quantized speedCurve; clips under 20 ms fall back to linear resampling. Document-level RateStretch remains rejected.',
    ja: 'ピッチ維持は純 Dart WSOLA（5 ms クロスフェード）で処理され、20 ms 未満の区間は線形リサンプルにフォールバックします。ドキュメント級 RateStretch は拒否のままです。',
    es: 'La preservación de tono usa WSOLA en Dart puro con fundidos de 5 ms; segmentos menores de 20 ms usan remuestreo lineal. RateStretch de documento sigue rechazado.',
    ar: 'يستخدم حفظ الطبقة خوارزمية WSOLA النقية مع تداخل 5 مللي ثانية؛ المقاطع دون 20 مللي ثانية تعود لإعادة التشكيل الخطي ويبقى RateStretch مرفوضاً.',
  );
  String get maskHonestyNote => _pick(
    zh: '本页形状蒙版、羽化与反转蒙版已接入节目监视器与桌面导出，但不覆写文档级 nleDocument mask 效果；占位元数据 assets/mask-a.png 仍未渲染遮罩。',
    en: 'Shape mask, feather, and invert on this tab are wired to desktop monitor & export without overwriting document-level mask metadata; placeholder assets/mask-a.png stays unrendered.',
    ja: 'このタブのシェイプマスク・ぼかし・反転は監看とデスクトップ書出に接続済みですが、ドキュメント級 mask やプレースホルダー assets/mask-a.png は未描画のままです。',
    es: 'La máscara, calado e inversión de esta pestaña están conectados sin sobrescribir metadatos de documento; assets/mask-a.png sigue sin renderizar.',
    ar: 'قناع الشكل والتدرج والعكس مرتبطة بمعاينة وتصدير سطح المكتب دون استبدال بيانات المستند؛ ويبقى assets/mask-a.png غير مصير.',
  );
  String get aiMaskUnavailable => _pick(
    zh: 'AI 蒙版不可用：没有授权的本地模型权重。自动跟踪不可用。可继续使用人工关键帧路径。',
    en: 'AI mask unavailable: no licensed local model weights. Auto-tracking unavailable; manual keyframe paths remain available.',
    ja: 'AI マスクは利用不可（認可済みローカル重み無し）。自動追跡不可。手動キーフレーム経路を利用できます。',
    es: 'Máscara IA no disponible: sin pesos locales autorizados. Seguimiento automático no disponible; usa fotogramas clave manuales.',
    ar: 'قناع الذكاء الاصطناعي غير متاح: لا توجد أوزان نموذج محلي مرخصة. استخدم مسارات الإطارات المفتاحية اليدوية.',
  );
  String get colorHonestyNote => _pick(
    zh: '三段 LUT、色轮、HSL 与曲线已接入节目监视器与桌面离线导出（含单轨与多轨原生转场及上层调节图层；Web 导出在含非恒等片段调色时显式拒绝；HDR 实屏与硬编资格仍未验证）',
    en: '3-stage LUT, wheels, HSL, and curves are wired to desktop monitor & offline export; Web export rejects non-identity clip grading; HDR display & HW encoding remain unverified.',
    ja: '3 段 LUT・カラーホイール・HSL・カーブはデスクトップ監看と書出に接続済みです（Web 書出は非恒等調色を拒否、HDR 実機/HW エンコードは未検証）。',
    es: 'LUT de 3 etapas, ruedas, HSL y curvas están conectadas al escritorio; Web rechaza gradación no identidad; HDR y codificación HW sin verificar.',
    ar: 'تم ربط LUT ثلاثي المراحل والعجلات وHSL والمنحنيات بسطح المكتب؛ يرفض الويب التدرج غير المحايد ويبقى HDR غير موثق.',
  );
  String lutStageLabel(String stage) => _pick(zh: '三段 LUT · $stage', en: '3-Stage LUT · $stage', ja: '3 段 LUT · $stage', es: 'LUT 3 etapas · $stage', ar: 'LUT ثلاثي · $stage');
  String get hslHue => _pick(zh: 'HSL 色相偏移', en: 'HSL Hue Shift', ja: 'HSL 色相', es: 'Tono HSL', ar: 'إزاحة صبغة HSL');
  String get hslSat => _pick(zh: 'HSL 饱和度', en: 'HSL Saturation', ja: 'HSL 彩度', es: 'Saturación HSL', ar: 'تشبع HSL');
  String get hslLight => _pick(zh: 'HSL 亮度', en: 'HSL Lightness', ja: 'HSL 明度', es: 'Luminosidad HSL', ar: 'إضاءة HSL');
  String get lumaCurveChoice => _pick(zh: '亮度曲线', en: 'Luma Curve', ja: '輝度カーブ', es: 'Curva de luminancia', ar: 'منحنى السطوع');
  String get customLumaCurve => _pick(zh: '自定义亮度曲线', en: 'Custom Luma Curve', ja: 'カスタム輝度カーブ', es: 'Curva de luminancia personalizada', ar: 'منحنى سطوع مخصص');
  String get redCurve => _pick(zh: '红色曲线', en: 'Red Curve', ja: '赤カーブ', es: 'Curva roja', ar: 'المنحنى الأحمر');
  String get greenCurve => _pick(zh: '绿色曲线', en: 'Green Curve', ja: '緑カーブ', es: 'Curva verde', ar: 'المنحنى الأخضر');
  String get blueCurve => _pick(zh: '蓝色曲线', en: 'Blue Curve', ja: '青カーブ', es: 'Curva azul', ar: 'المنحنى الأزرق');
  String get hdrHonestyNote => _pick(
    zh: 'HDR 仅元数据与 tone-map 明示；HDR 实屏、硬编与交付资格未验证。',
    en: 'HDR is metadata & tone-map declaration only; physical HDR display, HW encode, and delivery remain unverified.',
    ja: 'HDR はメタデータとトーンマップ明示のみ。実機 HDR・HW エンコードは未検証です。',
    es: 'HDR es solo metadatos y tone-map; pantalla HDR y codificación HW no verificadas.',
    ar: 'HDR للبيانات الوصفية وتعيين النغمة فقط؛ الشاشة والترميز غير موثقين.',
  );
  String get sampleRealFrame => _pick(zh: '采样真实抽取帧', en: 'Sample Extracted Frame', ja: '実フレームをサンプル', es: 'Muestrear cuadro real', ar: 'أخذ عينة إطار حقيقي');
  String get videoScopes => _pick(zh: '视频示波器', en: 'Video Scopes', ja: 'ビデオスコープ', es: 'Osciloscopios de video', ar: 'مناظير الفيديو');
  String get noDecodedPixels => _pick(zh: '未提供真实解码像素；不以参考帧伪造示波器', en: 'No decoded pixels provided; scopes are not faked from reference frames', ja: '実デコード画素が無いためスコープを偽装しません', es: 'Sin píxeles decodificados; no se simulan osciloscopios', ar: 'لا توجد بكسلات مفككة؛ لا يتم تزييف المناظير');
  String get scopesStale => _pick(zh: '示波器采样已过期，不是当前播放头帧', en: 'Scope sample is stale and does not match the current playhead frame', ja: 'スコープサンプルは期限切れです（現在の再生ヘッドではありません）', es: 'La muestra del osciloscopio está desactualizada', ar: 'عينة المنظار قديمة ولا تطابق الإطار الحالي');
  String realPixelsNote(int count) => _pick(
    zh: '真实像素 $count · CPU 缩略图采样，非 GPU 帧流',
    en: 'Real pixels $count · CPU thumbnail sample (not GPU frame stream)',
    ja: '実画素 $count · CPU サムネイル採取（GPU ストリームではありません）',
    es: 'Píxeles reales $count · Muestreo CPU (no flujo GPU)',
    ar: 'بكسلات حقيقية $count · عينة معالج (ليست تدفق GPU)',
  );

  // Mixer
  String get sourcePcmHeader => _pick(zh: '源 PCM 通道试听求值（非完整时间线离线混音，尚未连接设备输出）', en: 'Source PCM channel evaluation (not full timeline mix; audio device output not connected)', ja: 'ソース PCM 評価（タイムライン全体ミックス・機器出力未接続）', es: 'Evaluación de canal PCM fuente (sin salida de dispositivo)', ar: 'تقييم قناة PCM المصدر (غير متصل بإخراج الجهاز)');
  String get readSelectedPcm => _pick(zh: '读取所选片段真实 PCM', en: 'Read Selected Clip PCM', ja: '選択クリップの実 PCM を読込', es: 'Leer PCM del clip seleccionado', ar: 'قراءة PCM للمقطع المحدد');
  String trackFaderOrPan(String trackId, bool isGain) => _pick(
    zh: '$trackId ${isGain ? '推子 dB' : '声像'}',
    en: '$trackId ${isGain ? 'Fader dB' : 'Pan'}',
    ja: '$trackId ${isGain ? 'フェーダー dB' : 'パン'}',
    es: '$trackId ${isGain ? 'Fader dB' : 'Paneo'}',
    ar: '$trackId ${isGain ? 'منزلق dB' : 'توازن'}',
  );
  String trackRouteBus(String trackId) => _pick(zh: '$trackId 路由总线：', en: '$trackId route bus:', ja: '$trackId ルーティングバス：', es: 'Bus de ruta $trackId:', ar: 'ناقل توجيه $trackId:');
  String get busRoutingHeader => _pick(zh: '总线路由（多级子总线 → 主总线）', en: 'Bus Routing (Sub-buses → Master)', ja: 'バスルーティング（サブバス → マスター）', es: 'Enrutamiento de buses (Sub-buses → Maestro)', ar: 'توجيه النواقل (فرعية → رئيسي)');
  String get addDialogueBus => _pick(zh: '+ 对白总线', en: '+ Dialogue Bus', ja: '+ セリフバス', es: '+ Bus de diálogo', ar: '+ ناقل الحوار');
  String get addMusicBus => _pick(zh: '+ 音乐总线', en: '+ Music Bus', ja: '+ 音楽バス', es: '+ Bus de música', ar: '+ ناقل الموسيقى');
  String get addSfxBus => _pick(zh: '+ 音效总线', en: '+ SFX Bus', ja: '+ 効果音バス', es: '+ Bus de efectos', ar: '+ ناقل المؤثرات');
  String get addSubBus => _pick(zh: '+ 子总线', en: '+ Sub-Bus', ja: '+ サブバス', es: '+ Sub-bus', ar: '+ ناقل فرعي');
  String busHeader(String busName, String busId, bool isMaster) => isMaster
      ? _pick(zh: '$busName（主总线）', en: '$busName (Master)', ja: '$busName（マスター）', es: '$busName (Maestro)', ar: '$busName (رئيسي)')
      : '$busName ($busId)';
  String get deleteSubBus => _pick(zh: '删除子总线', en: 'Delete Sub-Bus', ja: 'サブバスを削除', es: 'Eliminar sub-bus', ar: 'حذف الناقل الفرعي');
  String busFader(String busName) => _pick(zh: '$busName 推子 dB', en: '$busName Fader dB', ja: '$busName フェーダー dB', es: 'Fader dB $busName', ar: 'منزلق dB $busName');
  String busPan(String busName) => _pick(zh: '$busName 声像', en: '$busName Pan', ja: '$busName パン', es: 'Paneo $busName', ar: 'توازن $busName');
  String get muteLabel => _pick(zh: '静音', en: 'Mute', ja: 'ミュート', es: 'Silenciar', ar: 'كتم');
  String get soloLabel => _pick(zh: '独奏', en: 'Solo', ja: 'ソロ', es: 'Solo', ar: 'عزل');
  String get autoDucking => _pick(zh: '自动闪避（双路 PCM）', en: 'Auto Ducking (Dual PCM)', ja: '自動ダッキング（2 系統 PCM）', es: 'Atenuación automática (PCM dual)', ar: 'خفض تلقائي (PCM مزدوج)');
  String get noPcmGenerated => _pick(zh: '未生成 PCM，未伪造混音', en: 'No PCM generated; mix is not faked', ja: 'PCM 未生成のためミックスを偽装しません', es: 'Sin PCM generado; no se simula la mezcla', ar: 'لم يُولد PCM؛ لم يتم تزييف المزج');
  String dspEvaluated(int frames, int channels) => _pick(
    zh: 'DSP 已求值：$frames 帧 $channels 声道，尚未连接播放设备',
    en: 'DSP evaluated: $frames frames, $channels ch (audio output device not connected)',
    ja: 'DSP 評価済み：$frames フレーム $channels ch（再生機器未接続）',
    es: 'DSP evaluado: $frames cuadros, $channels canales (sin dispositivo de salida)',
    ar: 'تم تقييم DSP: $frames إطار، $channels قناة (جهاز الإخراج غير متصل)',
  );
  String mixConstraint(Object e) => _pick(zh: '混音约束：$e', en: 'Mix constraint: $e', ja: 'ミックス制約：$e', es: 'Restricción de mezcla: $e', ar: 'قيد المزج: $e');
  String get previewCpuMix => _pick(zh: '试听：CPU 混音求值', en: 'Preview: CPU Mix Evaluation', ja: '試聴：CPU ミックス評価', es: 'Vista previa: Evaluación CPU', ar: 'معاينة: تقييم مزج المعالج');
  String get mixerHonestyNote => _pick(
    zh: '试听：单片段通道求值（不进入节目）。节目混音配置（推子、声像、动态处理、总线路由、两遍 LUFS 与 audio.gainDb 曲线已接入桌面监视器与桌面离线导出；混音页离线求值按钮仍仅做页内分析，不连接设备播放）。',
    en: 'Preview evaluates a single clip channel only. Program mix settings (fader, pan, dynamics, bus routing, two-pass LUFS, gainDb curves) are wired to desktop monitor & export; page eval buttons do not play to audio devices.',
    ja: '試聴は単一クリップ評価のみです。番組ミックス設定はデスクトップ監看・書出に接続済みですが、ページ内評価ボタンは機器再生しません。',
    es: 'La vista previa evalúa un solo clip; la mezcla de programa está conectada a escritorio y exportación, pero los botones locales no reproducen en hardware.',
    ar: 'تقيم المعاينة قناة مقطع واحد فقط؛ إعدادات المزج مرتبطة بسطح المكتب والتصدير دون تشغيل مباشر على الجهاز.',
  );
  String timelineMixFailed(Object e) => _pick(zh: '时间线离线混音失败：$e', en: 'Timeline offline mix failed: $e', ja: 'タイムラインオフラインミックス失敗：$e', es: 'Error en mezcla offline: $e', ar: 'فشل المزج غير المتصل للخط الزمني: $e');
  String get evalTimelineMix => _pick(zh: '时间线离线混音求值', en: 'Evaluate Timeline Offline Mix', ja: 'タイムラインオフラインミックス評価', es: 'Evaluar mezcla offline', ar: 'تقييم المزج غير المتصل');
  String volAutoNone(String trackId) => _pick(zh: '$trackId 音量自动化：无文档增益关键帧', en: '$trackId volume automation: no document gain keyframes', ja: '$trackId 音量オートメーション：ゲインキーフレーム無し', es: 'Automatización $trackId: sin fotogramas de ganancia', ar: 'أتمتة صوت $trackId: لا توجد إطارات كسب');
  String volAutoRows(String trackId, String joined) => _pick(zh: '$trackId 音量自动化：$joined', en: '$trackId volume automation: $joined', ja: '$trackId 音量オートメーション：$joined', es: 'Automatización $trackId: $joined', ar: 'أتمتة صوت $trackId: $joined');
  String eqParamLabel(String key) => switch (key) {
    'eqLowFreq' => _pick(zh: 'EQ 低频 Hz', en: 'EQ Low Hz', ja: 'EQ 低域 Hz', es: 'EQ Graves Hz', ar: 'EQ منخفض Hz'),
    'eqLowGain' => _pick(zh: 'EQ 低频 dB', en: 'EQ Low dB', ja: 'EQ 低域 dB', es: 'EQ Graves dB', ar: 'EQ منخفض dB'),
    'eqLowQ' => _pick(zh: 'EQ 低频 Q', en: 'EQ Low Q', ja: 'EQ 低域 Q', es: 'EQ Graves Q', ar: 'EQ منخفض Q'),
    'eqMidFreq' => _pick(zh: 'EQ 中频 Hz', en: 'EQ Mid Hz', ja: 'EQ 中域 Hz', es: 'EQ Medios Hz', ar: 'EQ متوسط Hz'),
    'eqMidGain' => _pick(zh: 'EQ 中频 dB', en: 'EQ Mid dB', ja: 'EQ 中域 dB', es: 'EQ Medios dB', ar: 'EQ متوسط dB'),
    'eqMidQ' => _pick(zh: 'EQ 中频 Q', en: 'EQ Mid Q', ja: 'EQ 中域 Q', es: 'EQ Medios Q', ar: 'EQ متوسط Q'),
    'eqHighFreq' => _pick(zh: 'EQ 高频 Hz', en: 'EQ High Hz', ja: 'EQ 高域 Hz', es: 'EQ Agudos Hz', ar: 'EQ مرتفع Hz'),
    'eqHighGain' => _pick(zh: 'EQ 高频 dB', en: 'EQ High dB', ja: 'EQ 高域 dB', es: 'EQ Agudos dB', ar: 'EQ مرتفع dB'),
    'eqHighQ' => _pick(zh: 'EQ 高频 Q', en: 'EQ High Q', ja: 'EQ 高域 Q', es: 'EQ Agudos Q', ar: 'EQ مرتفع Q'),
    'compThreshold' => _pick(zh: '压缩阈值 dB', en: 'Comp Threshold dB', ja: 'コンプ閾値 dB', es: 'Umbral comp. dB', ar: 'عتبة الضغط dB'),
    'compRatio' => _pick(zh: '压缩比率', en: 'Comp Ratio', ja: 'コンプ比率', es: 'Relación comp.', ar: 'نسبة الضغط'),
    'compAttack' => _pick(zh: '压缩启动 ms', en: 'Comp Attack ms', ja: 'アタック ms', es: 'Ataque comp. ms', ar: 'هجوم الضغط ms'),
    'compRelease' => _pick(zh: '压缩释放 ms', en: 'Comp Release ms', ja: 'リリース ms', es: 'Liberación comp. ms', ar: 'تحرير الضغط ms'),
    _ => _pick(zh: '门限阈值 dB', en: 'Gate Threshold dB', ja: 'ゲート閾値 dB', es: 'Umbral puerta dB', ar: 'عتبة البوابة dB'),
  };
  String get denoiseUnavailable => _pick(zh: '音频降噪不可用：当前没有可用的降噪后端，未显示已处理。', en: 'Audio denoise unavailable: no denoise backend installed; nothing marked processed.', ja: '音声ノイズ除去は利用不可（バックエンド未導入）。', es: 'Reducción de ruido no disponible: sin backend instalado.', ar: 'إزالة الضوضاء غير متاحة: لا يوجد محرك متوفر.');
  String get beatDetectBtn => _pick(zh: '节拍检测 → 页内候选', en: 'Beat Detect → Candidates', ja: 'ビート検出 → 候補一覧', es: 'Detectar ritmo → Candidatos', ar: 'كشف الإيقاع ← المرشحون');
  String get noPcmNoBeats => _pick(zh: '未生成 PCM，未创建任何节拍候选', en: 'No PCM generated; no beat candidates created', ja: 'PCM 未生成のためビート候補は作成されませんでした', es: 'Sin PCM; no se crearon candidatos de ritmo', ar: 'لم يُولد PCM؛ لم تُنشأ مرشحات إيقاع');
  String beatCandidate(Object timeUs, Object conf) => _pick(zh: '候选 $timeUsµs · 置信度 $conf', en: 'Candidate $timeUsµs · conf $conf', ja: '候補 $timeUsµs · 信頼度 $conf', es: 'Candidato $timeUsµs · conf $conf', ar: 'مرشح $timeUsµs · ثقة $conf');
  String get deleteCandidate => _pick(zh: '删除候选', en: 'Remove', ja: '候補削除', es: 'Eliminar', ar: 'حذف');
  String get confirmWriteBeats => _pick(zh: '确认写入节拍标记', en: 'Confirm Write Beat Markers', ja: 'ビートマーカーを確定書込', es: 'Confirmar marcadores de ritmo', ar: 'تأكيد كتابة علامات الإيقاع');
  String get twoPassLufsTitle => _pick(zh: '混音页两遍 LUFS（默认关闭）', en: 'Two-Pass LUFS (Off by Default)', ja: '2 パス LUFS（既定オフ）', es: 'LUFS en dos pasadas (desactivado)', ar: 'قياس LUFS بمرحلتين (مغلق افتراضياً)');
  String get analyzeTwoPassLufs => _pick(zh: '分析离线混音两遍 LUFS', en: 'Analyze Two-Pass LUFS', ja: '2 パス LUFS を解析', es: 'Analizar LUFS en dos pasadas', ar: 'تحليل LUFS بمرحلتين');
  String get cancelTwoPassLufs => _pick(zh: '取消两遍 LUFS 分析', en: 'Cancel Two-Pass LUFS', ja: '2 パス LUFS 解析を中止', es: 'Cancelar análisis LUFS', ar: 'إلغاء تحليل LUFS');
  String get twoPassLufsNote => _pick(
    zh: '两遍 LUFS 配置已接入桌面监视器与桌面离线导出（默认关闭，保留手工增益）；页内分析按钮不连接设备播放，不宣称 V-024/I-060 或响度资格验收完成。',
    en: 'Two-pass LUFS is wired to desktop monitor & offline export (off by default); page analysis does not play to hardware and does not claim V-024/I-060 sign-off.',
    ja: '2 パス LUFS はデスクトップ監看・書出に接続済み（既定オフ）。V-024/I-060 完了は主張しません。',
    es: 'LUFS en dos pasadas está conectado a escritorio y exportación (desactivado por defecto); no afirma certificación V-024/I-060.',
    ar: 'تم ربط LUFS بمرحلتين بسطح المكتب والتصدير (مغلق افتراضياً) دون ادعاء اعتماد V-024/I-060.',
  );
  String get twoPassLufsStale => _pick(zh: '上次两遍 LUFS 分析结果已过期，请重新分析', en: 'Previous two-pass LUFS result is stale; please re-analyze', ja: '前回の 2 パス LUFS 解析結果は期限切れです。再解析してください', es: 'El resultado LUFS anterior está desactualizado; vuelve a analizar', ar: 'نتيجة LUFS السابقة قديمة؛ يرجى إعادة التحليل');

  // Captions & Export
  String get capWordHeader => _pick(zh: '手工文字 / 均分字级时间戳；支持逐字起止数值修订与人工修订保护', en: 'Manual text / even word timing; supports per-word edits with manual-edit protection', ja: '手動テキスト/均等ワード時刻；手動編集保護付き', es: 'Texto manual / tiempos por palabra con protección manual', ar: 'نص يدوي / توقيت متساوٍ للكلمات مع حماية التعديل اليدوي');
  String capTimestampSourceWord(int manualCount, int durMs) => _pick(
    zh: '时间戳来源：词级时间戳${manualCount > 0 ? "（含 $manualCount 个人工修订词条）" : ""} · 区间 0–${durMs}ms',
    en: 'Timing source: word-level${manualCount > 0 ? " ($manualCount manual)" : ""} · range 0–${durMs}ms',
    ja: '時刻ソース：ワード単位${manualCount > 0 ? "（手動 $manualCount 件）" : ""} · 0–${durMs}ms',
    es: 'Fuente de tiempo: por palabra${manualCount > 0 ? " ($manualCount manuales)" : ""} · 0–${durMs}ms',
    ar: 'مصدر التوقيت: حسب الكلمة${manualCount > 0 ? " ($manualCount يدوي)" : ""} · 0–${durMs}ms',
  );
  String capTimestampSourceEven(int durMs) => _pick(
    zh: '时间戳来源：均分（按片段时长均分字级时间戳）· 区间 0–${durMs}ms',
    en: 'Timing source: even distribution · range 0–${durMs}ms',
    ja: '時刻ソース：均等配分 · 0–${durMs}ms',
    es: 'Fuente de tiempo: distribución uniforme · 0–${durMs}ms',
    ar: 'مصدر التوقيت: توزيع متساوٍ · 0–${durMs}ms',
  );
  String get primaryCapLabel => _pick(zh: '主字幕文本', en: 'Primary Caption Text', ja: '主字幕テキスト', es: 'Texto principal', ar: 'نص الترجمة الأساسي');
  String pendingAsrPrimary(Object text) => _pick(zh: '识别到新的主字幕文字：$text', en: 'New ASR primary text detected: $text', ja: '新しい ASR 主字幕を検出：$text', es: 'Nuevo texto ASR detectado: $text', ar: 'تم اكتشاف نص ASR جديد: $text');
  String get overwritePrimaryCap => _pick(zh: '覆盖主字幕文字', en: 'Overwrite Primary Text', ja: '主字幕を上書き', es: 'Sobrescribir texto principal', ar: 'استبدال النص الأساسي');
  String get secondaryCapLabel => _pick(zh: '副字幕文本（双语）', en: 'Secondary Caption Text (Bilingual)', ja: '副字幕テキスト（バイリンガル）', es: 'Texto secundario (bilingüe)', ar: 'نص الترجمة الثانوي');
  String get primaryLangLabel => _pick(zh: '主字幕语言代码（如 zh）', en: 'Primary Lang Code (e.g. en)', ja: '主言語コード（例：ja）', es: 'Código de idioma primario (ej. es)', ar: 'رمز اللغة الأساسية (مثل ar)');
  String get secondaryLangLabel => _pick(zh: '副字幕语言代码（如 en）', en: 'Secondary Lang Code (e.g. en)', ja: '副言語コード（例：en）', es: 'Código de idioma secundario (ej. en)', ar: 'رمز اللغة الثانوية (مثل en)');
  String get dynamicCaptionStyle => _pick(zh: '动态花字', en: 'Dynamic Caption Style', ja: 'ダイナミック字幕', es: 'Estilo dinámico', ar: 'نمط ترجمة ديناميكي');
  String get syncCaptionBtn => _pick(zh: '同步动态文字与词级时间到时间线字幕', en: 'Sync Dynamic Text & Word Timing to Timeline', ja: 'ダイナミック字幕とワード時刻をタイムラインへ同期', es: 'Sincronizar texto y tiempos con la línea de tiempo', ar: 'مزامنة النص وتوقيت الكلمات مع الخط الزمني');
  String get capStyleSynced => _pick(zh: '样式来源：已同步时间线字幕扩展（CaptionMotionSampler 同源求值）', en: 'Style source: synced timeline caption extension (CaptionMotionSampler)', ja: 'スタイル元：タイムライン字幕拡張と同期済み', es: 'Origen de estilo: extensión sincronizada', ar: 'مصدر النمط: امتداد ترجمة متزامن');
  String get capStyleClipOnly => _pick(zh: '样式来源：片段配置（尚未写入时间线，未与监视器或导出一致）', en: 'Style source: clip config only (not synced to timeline/monitor/export)', ja: 'スタイル元：クリップ設定のみ（未同期）', es: 'Origen de estilo: solo clip (sin sincronizar)', ar: 'مصدر النمط: إعداد المقطع فقط (غير متزامن)');
  String get capSyncStatusRead => _pick(zh: '同步状态：已读取关联时间线字幕的 studio.caption_motion.v2 / studio.caption_style.v1 / studio.caption_words.v1。', en: 'Sync status: loaded linked timeline caption extensions.', ja: '同期状態：関連タイムライン字幕拡張を読込済み。', es: 'Estado: extensiones de subtítulos cargadas.', ar: 'حالة المزامنة: تمت قراءة امتدادات الترجمة.');
  String capSyncStatusPrefabs(String prefabs) => _pick(zh: '同步状态：已读取关联时间线字幕扩展；工程花字预设：$prefabs。', en: 'Sync status: loaded caption extensions; presets: $prefabs.', ja: '同期状態：字幕拡張読込済み；プリセット：$prefabs。', es: 'Estado: extensiones cargadas; estilos: $prefabs.', ar: 'حالة المزامنة: تمت القراءة؛ القوالب: $prefabs.');
  String get capNotSyncedHint => _pick(zh: '未同步提示：当前尚未写入时间线字幕扩展，页内预览仅供参考，不代表与监视器或导出一致。', en: 'Not synced: page preview is reference only and does not match monitor/export yet.', ja: '未同期：ページ内プレビューは参考用です。', es: 'Sin sincronizar: la vista previa es solo de referencia.', ar: 'غير متزامن: المعاينة للمرجع فقط.');
  String get capBurnDesktopNote => _pick(zh: '烧录边界：桌面端已接入合成器字幕烧录（含样式与动效，与节目监视器共用求值）；Web 端开启烧录时诚实拒绝。', en: 'Burn-in boundary: desktop compositor wired; Web burn-in fails closed honestly.', ja: '焼込み境界：デスクトップ接続済み；Web 焼込みは明示拒否。', es: 'Límite de quemado: escritorio conectado; Web rechaza honestamente.', ar: 'حد الحرق: سطح المكتب متصل؛ الويب يرفض بصدق.');
  String get capBurnUnwiredNote => _pick(zh: '烧录边界：字幕烧录尚未接通（captionBurnExecutionWired=false），动态字幕页预览不代表导出烧录一致。', en: 'Burn-in boundary: captionBurnExecutionWired=false; preview does not claim burn-in parity.', ja: '焼込み境界：未接続（captionBurnExecutionWired=false）。', es: 'Límite de quemado: captionBurnExecutionWired=false.', ar: 'حد الحرق: غير متصل (captionBurnExecutionWired=false).');
  String capWordState(Object? idx) => _pick(zh: '字级状态：$idx', en: 'Word state: $idx', ja: 'ワード状態：$idx', es: 'Estado de palabra: $idx', ar: 'حالة الكلمة: $idx');
  String formatPreviewBtn(String fmt) => _pick(zh: '$fmt 预览', en: '$fmt Preview', ja: '$fmt プレビュー', es: 'Vista previa $fmt', ar: 'معاينة $fmt');
  String formatExportPreviewTitle(String fmt) => _pick(zh: '$fmt 导出预览', en: '$fmt Export Preview', ja: '$fmt 書出プレビュー', es: 'Vista previa exportación $fmt', ar: 'معاينة تصدير $fmt');
  String get closePreviewTooltip => _pick(zh: '关闭预览', en: 'Close Preview', ja: 'プレビューを閉じる', es: 'Cerrar vista previa', ar: 'إغلاق المعاينة');
  String exportCacheResult(String key, bool cacheHit, String path) => _pick(
    zh: '$key: ${cacheHit ? "缓存命中" : "新编码"} → $path',
    en: '$key: ${cacheHit ? "Cache hit" : "Fresh encode"} → $path',
    ja: '$key: ${cacheHit ? "キャッシュ一致" : "新規エンコード"} → $path',
    es: '$key: ${cacheHit ? "Caché" : "Codificación nueva"} → $path',
    ar: '$key: ${cacheHit ? "إصابة ذاكرة" : "ترميز جديد"} → $path',
  );
  String get renderQueueTitle => _pick(zh: '渲染队列', en: 'Render Queue', ja: 'レンダーキュー', es: 'Cola de render', ar: 'قائمة التصيير');
  String get exportCloneBadge => _pick(zh: '当前标明：导出克隆（不是编辑工程的监视器）', en: 'Export clone (not the live edit monitor)', ja: '書出用クローン（編集プロジェクトの監看ではありません）', es: 'Clon de exportación (no es el monitor de edición)', ar: 'نسخة تصدير (ليست شاشة التحرير)');
  String get exportSnapshotNote => _pick(zh: '进行中的这一次成片用的是任务开始时固定的那一版；之后的单独编辑留给之后的导出', en: 'Active export uses the snapshot frozen when the job started; later edits apply to future exports.', ja: '実行中の書出は開始時のスナップショットを使用します。', es: 'La exportación activa usa la instantánea inicial.', ar: 'يستخدم التصدير النشط اللقطة المثبتة عند بدء المهمة.');
  String enqueuePreset(String id) => _pick(zh: '入队 $id', en: 'Enqueue $id', ja: 'キュー追加 $id', es: 'Encolar $id', ar: 'إضافة للقائمة $id');
  String get runQueue => _pick(zh: '执行队列', en: 'Run Queue', ja: 'キュー実行', es: 'Ejecutar cola', ar: 'تشغيل القائمة');
  String jobProgressLine(String name, String status, int pct, bool hit) => _pick(
    zh: '$name · $status · 进度 $pct% · ${hit ? '缓存命中' : '需真实编码'}',
    en: '$name · $status · $pct% · ${hit ? 'Cache hit' : 'Real encode'}',
    ja: '$name · $status · $pct% · ${hit ? 'キャッシュ一致' : '実エンコード'}',
    es: '$name · $status · $pct% · ${hit ? 'Caché' : 'Codificación real'}',
    ar: '$name · $status · $pct% · ${hit ? 'ذاكرة مؤقتة' : 'ترميز حقيقي'}',
  );
  String outputPathLine(String path) => _pick(zh: '输出：$path', en: 'Output: $path', ja: '出力：$path', es: 'Salida: $path', ar: 'المخرج: $path');
  String errorLine(Object? msg) => _pick(zh: '错误：$msg', en: 'Error: $msg', ja: 'エラー：$msg', es: 'Error: $msg', ar: 'خطأ: $msg');
  String get btnStart => _pick(zh: '开始', en: 'Start', ja: '開始', es: 'Iniciar', ar: 'بدء');
  String get btnPause => _pick(zh: '暂停', en: 'Pause', ja: '一時停止', es: 'Pausar', ar: 'إيقاف مؤقت');
  String get btnResume => _pick(zh: '恢复', en: 'Resume', ja: '再開', es: 'Reanudar', ar: 'استئناف');
  String get btnCancel => _pick(zh: '取消', en: 'Cancel', ja: 'キャンセル', es: 'Cancelar', ar: 'إلغاء');
  String get btnRetry => _pick(zh: '重试', en: 'Retry', ja: '再試行', es: 'Reintentar', ar: 'إعادة المحاولة');
  String get btnClose => _pick(zh: '关闭', en: 'Close', ja: '閉じる', es: 'Cerrar', ar: 'إغلاق');
  String queueConstraint(Object e) => _pick(zh: '队列约束：$e', en: 'Queue constraint: $e', ja: 'キュー制約：$e', es: 'Restricción de cola: $e', ar: 'قيد القائمة: $e');
  String get srtSubsetNote => _pick(
    zh: 'SRT 支持子集：起止时间轴、主/副双语纯文本分段。\n格式损失项：丢失字级高亮/卡拉OK时间戳、动态花字（karaoke/bounce/typewriter）、字体/颜色/描边与排版位置。',
    en: 'SRT subset: start/end cues & bilingual plain text.\nLoss: word-level karaoke timing, motion styles, fonts, colors, outlines, and layout.',
    ja: 'SRT サブセット：開始/終了時刻とプレーンテキスト。\n損失：ワード単位時刻・モーション・フォント・色・配置。',
    es: 'Subconjunto SRT: tiempos y texto plano.\nPérdida: karaoke por palabra, estilos, fuentes, colores y posición.',
    ar: 'مجموعة SRT: التوقيت والنص العادي فقط.\nالفقد: توقيت الكلمات والأنماط والخطوط والألوان.',
  );
  String get vttSubsetNote => _pick(
    zh: 'VTT 支持子集：WebVTT 时间轴、主/副双语文本与基础 cue 注释。\n格式损失项：丢失字级卡拉OK动效（bounce/typewriter）、自定义字体嵌入与完整 ASS 排版样式。',
    en: 'VTT subset: WebVTT cues, bilingual text & basic comments.\nLoss: bounce/typewriter motion, custom font embedding, full ASS styling.',
    ja: 'VTT サブセット：WebVTT 時刻・テキスト・基本注釈。\n損失：動的モーション・カスタムフォント埋込・完全 ASS スタイル。',
    es: 'Subconjunto VTT: WebVTT y texto bilingüe.\nPérdida: animaciones, fuentes incrustadas y estilo ASS completo.',
    ar: 'مجموعة VTT: توقيت WebVTT والنص.\nالفقد: الحركات والخطوط المضمنة وأنماط ASS الكاملة.',
  );
  String get assSubsetNote => _pick(
    zh: 'ASS 支持子集：主/副双语样式段、\\kf 字级卡拉OK时间标签与显式字体布局策略。\n格式损失项：丢失非卡拉OK动态花字（bounce/typewriter 动画曲线）；无显式字体准入策略时拒绝导出，不保证任意 ASS 无损往返。',
    en: 'ASS subset: bilingual style sections, \\kf word karaoke tags & explicit font policy.\nLoss: non-karaoke motion curves; export rejected without font policy; arbitrary lossless ASS round-trip not guaranteed.',
    ja: 'ASS サブセット：主副スタイル・\\kf タグ・明示フォント方針。\n損失：非カラオケ曲線；方針未指定時は書出拒否、任意 ASS 無損失往復は保証しません。',
    es: 'Subconjunto ASS: estilos bilingües, etiquetas \\kf y política de fuentes.\nPérdida: curvas no karaoke; sin política se rechaza; sin ida y vuelta sin pérdidas garantizada.',
    ar: 'مجموعة ASS: أنماط ثنائية ووسوم \\kf وسياسة خطوط صريحة.\nالفقد: منحنيات غير الكاريوكي؛ يرفض دون سياسة خط.',
  );
  String exportConstraintNote(Object e) => _pick(
    zh: '导出约束：$e；ASS 需注入实际字体准入策略，未伪造字体可用性。',
    en: 'Export constraint: $e; ASS requires an explicit font policy without faking font availability.',
    ja: '書出制約：$e；ASS には明示フォント方針が必要です。',
    es: 'Restricción de exportación: $e; ASS requiere política explícita de fuentes.',
    ar: 'قيد التصدير: $e؛ يتطلب ASS سياسة خط صريحة.',
  );

  // Word timing editor & panel session bar
  String wordTimingHeader(int durMs) => _pick(
    zh: '逐字起止时间数值编辑（毫秒，范围 0–${durMs}ms；提交或失焦合成一步撤销）',
    en: 'Per-word start/end timing (ms, 0–${durMs}ms; commit/blur merges into 1 Undo step)',
    ja: 'ワード単位の開始/終了時刻（0–${durMs}ms；確定で 1 ステップ元に戻す）',
    es: 'Edición de tiempos por palabra (0–${durMs}ms; 1 paso al deshacer)',
    ar: 'تحرير توقيت الكلمات (0–${durMs}ms؛ تراجع بخطوة واحدة)',
  );
  String get asrWordConflictPrompt => _pick(
    zh: '存在人工修订词条，新识别文本无法对齐，请选择是否覆盖词级时间（不修改主字幕文字）：',
    en: 'Manual word edits exist and new ASR text cannot align; overwrite word timing? (Primary text unchanged):',
    ja: '手動編集ワードがあり新 ASR と整列できません。ワード時刻を上書きしますか（主字幕は変更しません）：',
    es: 'Hay ediciones manuales y ASR no se alinea; ¿sobrescribir tiempos por palabra?',
    ar: 'توجد تعديلات يدوية ولا يمكن محاذاة ASR؛ هل تستبدل توقيت الكلمات؟',
  );
  String get btnOverwrite => _pick(zh: '覆盖', en: 'Overwrite', ja: '上書き', es: 'Sobrescribir', ar: 'استبدال');
  String get btnKeepWordTiming => _pick(zh: '保留原词级时间', en: 'Keep Existing Timing', ja: '元の時刻を保持', es: 'Conservar tiempos', ar: 'الاحتفاظ بالتوقيت');
  String get noWordEntriesHint => _pick(zh: '暂无字级词条，请先输入主字幕文本或运行本地 Whisper 识别。', en: 'No word entries yet; enter primary caption text or run local Whisper ASR.', ja: 'ワード項目がありません。主字幕を入力するかローカル Whisper を実行してください。', es: 'Sin palabras aún; escribe texto o ejecuta Whisper local.', ar: 'لا توجد كلمات بعد؛ أدخل النص أو شغّل Whisper المحلي.');
  String get manualEditedBadge => _pick(zh: '人工修订', en: 'Manual', ja: '手動編集', es: 'Manual', ar: 'يدوي');
  String get startMsLabel => _pick(zh: '起(ms)', en: 'Start (ms)', ja: '開始(ms)', es: 'Inicio (ms)', ar: 'بداية (ms)');
  String get endMsLabel => _pick(zh: '止(ms)', en: 'End (ms)', ja: '終了(ms)', es: 'Fin (ms)', ar: 'نهاية (ms)');
  String get panelEditBtn => _pick(zh: '面板编辑', en: 'Panel Edit', ja: 'パネル編集', es: 'Editar panel', ar: 'تحرير اللوحة');
  String get panelEditSem => _pick(zh: '开始面板编辑：修改后可 ✕ 取消 或 ✓ 应用', en: 'Start panel edit: Cancel or Apply after changes', ja: 'パネル編集を開始：変更後にキャンセルまたは適用', es: 'Iniciar edición de panel: Cancelar o Aplicar', ar: 'بدء تحرير اللوحة: إلغاء أو تطبيق');
  String panelDisplayLabel(String label) => label.isEmpty
      ? panelEditBtn
      : _pick(zh: '$label面板', en: '$label Panel', ja: '$labelパネル', es: 'Panel $label', ar: 'لوحة $label');
  String pendingLeavePrompt(String target) => _pick(zh: '离开至「$target」前请先应用或取消当前修改', en: 'Apply or cancel current edits before leaving to "$target"', ja: '「$target」へ離れる前に変更を適用または取消してください', es: 'Aplica o cancela los cambios antes de ir a "$target"', ar: 'طبّق التعديلات أو ألغها قبل الانتقال إلى "$target"');
  String pendingSwitchPrompt(String target) => _pick(zh: '切换至「$target」前请先应用或取消当前修改', en: 'Apply or cancel current edits before switching to "$target"', ja: '「$target」へ切替える前に変更を適用または取消してください', es: 'Aplica o cancela los cambios antes de cambiar a "$target"', ar: 'طبّق التعديلات أو ألغها قبل التبديل إلى "$target"');
  String unappliedPreviewStatus(String displayLabel, int count) => _pick(zh: '$displayLabel · 未应用修改（$count 项预览）', en: '$displayLabel · Unapplied ($count preview ops)', ja: '$displayLabel · 未適用（$count 件プレビュー）', es: '$displayLabel · Sin aplicar ($count vistas previas)', ar: '$displayLabel · غير مطبق ($count معاينات)');
  String livePreviewStatus(String displayLabel) => _pick(zh: '$displayLabel · 实时预览中', en: '$displayLabel · Live preview', ja: '$displayLabel · ライブプレビュー中', es: '$displayLabel · Vista previa en vivo', ar: '$displayLabel · معاينة مباشرة');
  String cancelEditBtn(bool isPendingLeave) => isPendingLeave
      ? _pick(zh: '取消并离开', en: 'Cancel & Leave', ja: '取消して離れる', es: 'Cancelar y salir', ar: 'إلغاء ومغادرة')
      : _pick(zh: '✕ 取消', en: '✕ Cancel', ja: '✕ キャンセル', es: '✕ Cancelar', ar: '✕ إلغاء');
  String cancelEditSem(bool isPendingLeave, String displayLabel) => isPendingLeave
      ? _pick(zh: '取消并离开$displayLabel', en: 'Cancel and leave $displayLabel', ja: '$displayLabelを取消して離れる', es: 'Cancelar y salir de $displayLabel', ar: 'إلغاء ومغادرة $displayLabel')
      : _pick(zh: '取消$displayLabel修改', en: 'Cancel $displayLabel edits', ja: '$displayLabelの変更を取消', es: 'Cancelar cambios de $displayLabel', ar: 'إلغاء تعديلات $displayLabel');
  String applyEditBtn(bool isPendingLeave) => isPendingLeave
      ? _pick(zh: '应用并离开', en: 'Apply & Leave', ja: '適用して離れる', es: 'Aplicar y salir', ar: 'تطبيق ومغادرة')
      : _pick(zh: '✓ 应用', en: '✓ Apply', ja: '✓ 適用', es: '✓ Aplicar', ar: '✓ تطبيق');
  String applyEditSem(bool isPendingLeave, String displayLabel) => isPendingLeave
      ? _pick(zh: '应用并离开$displayLabel', en: 'Apply and leave $displayLabel', ja: '$displayLabelを適用して離れる', es: 'Aplicar y salir de $displayLabel', ar: 'تطبيق ومغادرة $displayLabel')
      : _pick(zh: '应用$displayLabel修改', en: 'Apply $displayLabel edits', ja: '$displayLabelの変更を適用', es: 'Aplicar cambios de $displayLabel', ar: 'تطبيق تعديلات $displayLabel');

  // Document mask & LUT & Curve editor
  String get maskUpdated => _pick(zh: '已更新片段蒙版', en: 'Clip mask updated', ja: 'クリップマスクを更新しました', es: 'Máscara del clip actualizada', ar: 'تم تحديث قناع المقطع');
  String get maskAdded => _pick(zh: '已添加片段蒙版', en: 'Clip mask added', ja: 'クリップマスクを追加しました', es: 'Máscara del clip añadida', ar: 'تمت إضافة قناع المقطع');
  String get maskRemoved => _pick(zh: '已移除片段蒙版', en: 'Clip mask removed', ja: 'クリップマスクを削除しました', es: 'Máscara del clip eliminada', ar: 'تمت إزالة قناع المقطع');
  String get docMaskPlaceholderNote => _pick(zh: '文档级 mask 效果为未来节目渲染与 PEC 的权威结构。占位元数据，未渲染遮罩。', en: 'Document-level mask effect is authoritative metadata for future rendering/PEC; placeholder only, not rendered.', ja: 'ドキュメント級 mask は将来の描画/PEC 向けメタデータです（未描画）。', es: 'El efecto mask de documento es solo metadato marcador; no se renderiza.', ar: 'تأثير القناع على مستوى المستند بيانات وصفية فقط ولم يُصيّر بعد.');
  String docMaskStatus(bool hasMask) => hasMask
      ? _pick(zh: '片段蒙版 · 已添加', en: 'Clip Mask · Added', ja: 'クリップマスク · 追加済み', es: 'Máscara · Añadida', ar: 'قناع المقطع · مضاف')
      : _pick(zh: '片段蒙版 · 未添加', en: 'Clip Mask · None', ja: 'クリップマスク · 未追加', es: 'Máscara · Sin añadir', ar: 'قناع المقطع · غير مضاف');
  String get btnAddMask => _pick(zh: '添加蒙版', en: 'Add Mask', ja: 'マスク追加', es: 'Añadir máscara', ar: 'إضافة قناع');
  String maskInvertToggle(bool inv) => inv
      ? _pick(zh: '反转：开', en: 'Invert: On', ja: '反転：オン', es: 'Invertir: Sí', ar: 'العكس: مفعل')
      : _pick(zh: '反转：关', en: 'Invert: Off', ja: '反転：オフ', es: 'Invertir: No', ar: 'العكس: متوقف');
  String maskEnabledToggle(bool en_) => en_
      ? _pick(zh: '蒙版：启用', en: 'Mask: Enabled', ja: 'マスク：有効', es: 'Máscara: Activa', ar: 'القناع: مفعل')
      : _pick(zh: '蒙版：停用', en: 'Mask: Disabled', ja: 'マスク：無効', es: 'Máscara: Inactiva', ar: 'القناع: معطل');
  String get btnRemoveMask => _pick(zh: '移除蒙版', en: 'Remove Mask', ja: 'マスク削除', es: 'Quitar máscara', ar: 'إزالة القناع');
  String get clampedLabel => _pick(zh: '已夹取', en: 'Clamped', ja: 'クランプ済み', es: 'Limitado', ar: 'مقيد');
  String get pickCubeFile => _pick(zh: '选择 .cube 文件', en: 'Choose .cube File', ja: '.cube ファイルを選択', es: 'Elegir archivo .cube', ar: 'اختيار ملف .cube');
  String get noFilePickerPasteCube => _pick(zh: '此平台未配置文件选择器，请在下方粘贴 .cube 文本', en: 'File picker not configured on this platform; paste .cube text below', ja: 'ファイル選択未設定のため、下に .cube テキストを貼り付けてください', es: 'Sin selector de archivos; pega el texto .cube abajo', ar: 'منتقي الملفات غير مهيأ؛ الصق نص .cube أدناه');
  String get pasteCubeLabel => _pick(zh: '粘贴 .cube 文本', en: 'Paste .cube text', ja: '.cube テキストを貼付', es: 'Pegar texto .cube', ar: 'لصق نص .cube');
  String get applyPastedCube => _pick(zh: '应用粘贴的 .cube', en: 'Apply Pasted .cube', ja: '貼付した .cube を適用', es: 'Aplicar .cube pegado', ar: 'تطبيق .cube الملصق');
  String importedCube(String stage, String name) => _pick(zh: '已导入 $stage：$name', en: 'Imported $stage: $name', ja: '取込済み $stage：$name', es: 'Importado $stage: $name', ar: 'تم استيراد $stage: $name');
  String stageBypass(String stage) => _pick(zh: '$stage 旁路', en: '$stage Bypass', ja: '$stage バイパス', es: 'Omitir $stage', ar: 'تجاوز $stage');
  String stageStrength(String stage, String val) => _pick(zh: '$stage 强度 $val', en: '$stage Strength $val', ja: '$stage 強度 $val', es: 'Intensidad $stage $val', ar: 'قوة $stage $val');
  String get btnApplyValues => _pick(zh: '应用数值', en: 'Apply Values', ja: '数値を適用', es: 'Aplicar valores', ar: 'تطبيق القيم');
  String get btnAddPoint => _pick(zh: '添加点', en: 'Add Point', ja: '点を追加', es: 'Añadir punto', ar: 'إضافة نقطة');
  String get btnRemovePoint => _pick(zh: '删除点', en: 'Delete Point', ja: '点を削除', es: 'Eliminar punto', ar: 'حذف نقطة');
}
