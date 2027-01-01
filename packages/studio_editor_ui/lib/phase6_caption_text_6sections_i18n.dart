/// 5-locale (zh-CN / en / ja / es / ar) & RTL catalog for the 6 caption/text
/// sections in `phase6_workbench_panels.dart` (Slice C52).
/// Web-safe 5-locale catalog using dynamic theme tokens only.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

import 'workbench_locale.dart';

/// 5-locale strings for the 6 caption/text sections of `phase6_workbench_panels.dart`.
class Phase6CaptionText6SectionsI18n {
  const Phase6CaptionText6SectionsI18n(this.locale);

  final StudioUiLocale locale;

  static Phase6CaptionText6SectionsI18n of(BuildContext context) {
    final store = WorkbenchLocaleScope.maybeOf(context);
    return Phase6CaptionText6SectionsI18n(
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

  // --- Section 1: phase6SilenceAndTextWidgets ---
  String get p6RoughCutTitle => _pick(
    zh: 'Phase 6 · 智能粗剪 / 字级文本剪辑',
    en: 'Phase 6 · Smart Rough Cut / Word-Level Text Edit',
    ja: 'Phase 6 · スマート粗編集 / 単語レベルテキスト編集',
    es: 'Phase 6 · Corte inteligente / Edición por palabra',
    ar: 'Phase 6 · القص الذكي / التحرير النصي على مستوى الكلمة',
  );

  String get p6SilenceEnergyDesc => _pick(
    zh: '气口/静音检测基于音频能量 RMS/dBFS，明确非 ASR。',
    en: 'Breath/silence detection uses audio energy RMS/dBFS, explicitly not ASR.',
    ja: 'ブレス／無音検出は音声エネルギー RMS/dBFS に基づき、ASR ではありません。',
    es: 'La detección de silencios usa energía RMS/dBFS, explícitamente no ASR.',
    ar: 'يعتمد كشف الصمت على طاقة الصوت RMS/dBFS وليس ASR صراحةً.',
  );

  String get p6SilenceDetectBtn => _pick(
    zh: '检测气口/静音候选',
    en: 'Detect Silence Candidates',
    ja: '無音候補を検出',
    es: 'Detectar silencios',
    ar: 'كشف مقاطع الصمت',
  );

  String get p6SilenceApplyBtn => _pick(
    zh: '一键可撤销波纹删除',
    en: 'Undoable Ripple Delete',
    ja: '元に戻せるリップル削除',
    es: 'Borrado ripple deshacible',
    ar: 'حذف تموجي قابل للتراجع',
  );

  String get p6WhisperAsrBtn => _pick(
    zh: '本地 Whisper 识别词级字幕',
    en: 'Local Whisper Word Timestamps',
    ja: 'ローカル Whisper 単語字幕認識',
    es: 'Whisper local por palabra',
    ar: 'تعرف Whisper المحلي على الكلمات',
  );

  String p6CandidateCount(int count) => _pick(
    zh: '候选数：$count',
    en: 'Candidates: $count',
    ja: '候補数：$count',
    es: 'Candidatos: $count',
    ar: 'عدد المرشحين: $count',
  );

  String get p6WordDeleteDesc => _pick(
    zh: '字级删字即删画面；无字级时间戳时诚实降级，绝不伪造 ASR。',
    en: 'Deleting words cuts video; degrades honestly without word timestamps and never fabricates ASR.',
    ja: '単語削除で映像もカット。単語タイムスタンプが無い場合は正直に縮小し、ASR を偽造しません。',
    es: 'Borrar palabras corta el video; degrada honestamente sin marcas de tiempo y nunca inventa ASR.',
    ar: 'حذف الكلمات يقص الفيديو؛ ويتراجع بصدق عند غياب الطوابع الزمنية دون تلفيق ASR.',
  );

  String get p6WordDeleteBtn => _pick(
    zh: '删词并 ripple',
    en: 'Delete Words & Ripple',
    ja: '単語削除とリップル',
    es: 'Borrar palabras y ripple',
    ar: 'حذف الكلمات مع التموج',
  );

  // --- Section 2: phase8CaptionAiWidgets ---
  String get p8CaptionAiTitle => _pick(
    zh: 'Phase 8 · AI 智能断句与双语对齐',
    en: 'Phase 8 · AI Line Break & Bilingual Alignment',
    ja: 'Phase 8 · AI 改行分割とバイリンガル整列',
    es: 'Phase 8 · Segmentación IA y alineación bilingüe',
    ar: 'Phase 8 · تقسيم الجمل بالذكاء الاصطناعي والمحاذاة ثنائية اللغة',
  );

  String get p8CaptionAiDesc => _pick(
    zh: '后处理 Whisper 词级时间戳；不伪造 ASR，手改字幕受保护跳过。',
    en: 'Post-processes Whisper word timestamps; never fabricates ASR and protects manual edits.',
    ja: 'Whisper 単語タイムスタンプを後処理。ASR は偽造せず手修正字幕を保護してスキップします。',
    es: 'Posprocesa marcas de Whisper; nunca inventa ASR y protege los subtítulos editados a mano.',
    ar: 'يعالج طوابع Whisper الزمنية دون تلفيق ASR مع حماية الترجمات المعدلة يدويًا.',
  );

  String get p8CaptionAiRunBtn => _pick(
    zh: '一键智能断句 / 专词表 / 保护预览',
    en: 'Smart Break / Glossary / Protected Preview',
    ja: 'スマート分割／用語集／保護プレビュー',
    es: 'Segmentación / Glosario / Vista protegida',
    ar: 'تقسيم ذكي / مسرد / معاينة محمية',
  );

  // --- Section 3: phase9CaptionTranslateWidgets ---
  String get p9CaptionTranslateTitle => _pick(
    zh: 'Phase 9 · 本地离线字幕翻译',
    en: 'Phase 9 · Local Offline Subtitle Translation',
    ja: 'Phase 9 · ローカルオフライン字幕翻訳',
    es: 'Phase 9 · Traducción local sin conexión',
    ar: 'Phase 9 · ترجمة الترجمات محليًا دون اتصال',
  );

  String get p9CaptionTranslateDesc => _pick(
    zh: '读取当前片段主字幕翻译，结果页内确认后写入副字幕（可撤销）；不可用时保留手工副字幕。',
    en: 'Translates primary captions and writes secondary captions after inline confirmation (undoable); preserves manual secondary captions if unavailable.',
    ja: '主字幕を翻訳し、確認後に副字幕へ書き込みます（元に戻せます）。利用不可時は手動副字幕を保持します。',
    es: 'Traduce subtítulos principales y escribe los secundarios tras confirmación (deshacible); conserva los manuales si no está disponible.',
    ar: 'يترجم الترجمة الأساسية ويكتب الثانوية بعد التأكيد (قابل للتراجع)، مع الحفاظ على الترجمة اليدوية عند عدم التوفر.',
  );

  String get p9CaptionTranslateAvailableBtn => _pick(
    zh: '翻译当前主字幕（待确认写入副字幕）',
    en: 'Translate Primary Caption (Confirm Before Write)',
    ja: '主字幕を翻訳（確認後に副字幕へ書き込み）',
    es: 'Traducir subtítulo principal (confirmar antes de guardar)',
    ar: 'ترجمة النص الأساسي (التأكيد قبل الكتابة)',
  );

  String get p9CaptionTranslateUnavailableBtn => _pick(
    zh: '翻译当前主字幕（当前平台不可用）',
    en: 'Translate Primary Caption (Unavailable on This Platform)',
    ja: '主字幕を翻訳（このプラットフォームでは利用不可）',
    es: 'Traducir subtítulo principal (no disponible aquí)',
    ar: 'ترجمة النص الأساسي (غير متاح على هذه المنصة)',
  );

  String p9PendingCandidate(String? text) => _pick(
    zh: '待确认译文候选：$text',
    en: 'Pending translation candidate: $text',
    ja: '確認待ち翻訳候補：$text',
    es: 'Candidato de traducción pendiente: $text',
    ar: 'مرشح الترجمة بانتظار التأكيد: $text',
  );

  String get p9ConfirmWriteBtn => _pick(
    zh: '确认写入副字幕',
    en: 'Confirm Secondary Write',
    ja: '副字幕へ書き込み確定',
    es: 'Confirmar escritura secundaria',
    ar: 'تأكيد الكتابة للترجمة الثانوية',
  );

  String get p9DismissCandidateBtn => _pick(
    zh: '放弃候选',
    en: 'Dismiss Candidate',
    ja: '候補を破棄',
    es: 'Descartar candidato',
    ar: 'تجاهل المرشح',
  );

  // --- Section 4: phase11CaptionQaWidgets ---
  String get p11CaptionQaTitle => _pick(
    zh: 'Phase 11 · 字幕行业合规质检与非破坏性自动修复',
    en: 'Phase 11 · Caption QA Compliance & Non-Destructive Auto-Fix',
    ja: 'Phase 11 · 字幕コンプライアンス検査と非破壊自動修正',
    es: 'Phase 11 · Control de calidad y autocorrección no destructiva',
    ar: 'Phase 11 · فحص جودة الترجمة والإصلاح التلقائي غير المدمر',
  );

  String get p11CaptionQaDesc => _pick(
    zh: 'CaptionQaEngine + CaptionAutoFixer：Netflix / YouTube / 短视频竖屏规范，跳过已手改 userEdited 段落。',
    en: 'CaptionQaEngine + CaptionAutoFixer: Netflix / YouTube / vertical short-video rules; skips userEdited cues.',
    ja: 'CaptionQaEngine + CaptionAutoFixer：Netflix / YouTube / 縦動画基準。手修正済み userEdited 段落はスキップ。',
    es: 'CaptionQaEngine + CaptionAutoFixer: normas Netflix / YouTube / video vertical; omite cues userEdited.',
    ar: 'CaptionQaEngine + CaptionAutoFixer: معايير Netflix / YouTube / الفيديو العمودي مع تخطي المقاطع المعدلة يدويًا.',
  );

  String get p11CaptionQaInspectBtn => _pick(
    zh: '运行字幕质检',
    en: 'Run Caption QA',
    ja: '字幕検査を実行',
    es: 'Ejecutar control QA',
    ar: 'تشغيل فحص الجودة',
  );

  String get p11CaptionQaAutofixBtn => _pick(
    zh: '一键非破坏性修复',
    en: 'Non-Destructive Auto-Fix',
    ja: '非破壊自動修正',
    es: 'Autocorrección no destructiva',
    ar: 'إصلاح تلقائي غير مدمر',
  );

  // --- Section 5: phase14KineticTitleWidgets ---
  String get p14KineticTitleTitle => _pick(
    zh: 'Phase 14 · 动态标题与 3D 字幕',
    en: 'Phase 14 · Kinetic Titles & 3D Captions',
    ja: 'Phase 14 · キネティックタイトルと 3D 字幕',
    es: 'Phase 14 · Títulos dinámicos y subtítulos 3D',
    ar: 'Phase 14 · العناوين الحركية والترجمات ثلاثية الأبعاد',
  );

  String get p14KineticTitleDesc => _pick(
    zh: 'KineticTitleTemplate + KineticTitleEvaluator + TitleSafeAreaSpec：六套内置模板，glyph / word 交错，16:9 / 9:16 / 1:1 安全区钳制，按播放头进度实时读出变换摘要。动画规划器，非 GPU 字幕渲染器。',
    en: 'KineticTitleTemplate + KineticTitleEvaluator + TitleSafeAreaSpec: 6 built-in presets, glyph/word stagger, 16:9 / 9:16 / 1:1 safe-area clamping, live playhead transform summary. Animation planner, not a GPU subtitle renderer.',
    ja: 'KineticTitleTemplate + KineticTitleEvaluator + TitleSafeAreaSpec：6 種の内蔵テンプレート、glyph/word スタッガー、16:9 / 9:16 / 1:1 セーフエリア制限。GPU 字幕レンダラーではなくアニメーション計画器です。',
    es: 'KineticTitleTemplate + KineticTitleEvaluator + TitleSafeAreaSpec: 6 plantillas integradas, escalonado glyph/word, área segura 16:9 / 9:16 / 1:1. Planificador de animación, no renderizador GPU.',
    ar: 'KineticTitleTemplate + KineticTitleEvaluator + TitleSafeAreaSpec: 6 قوالب مدمجة وتدرج الحروف والكلمات ومنطقة الأمان 16:9 / 9:16 / 1:1. مخطط حركة وليس محرك تصيير GPU.',
  );

  String kineticTemplateLabel(motion.KineticTitleTemplate template) {
    if (locale == StudioUiLocale.zhHans) {
      return template.displayNameZh;
    }
    if (locale == StudioUiLocale.en) {
      return template.displayNameEn;
    }
    return switch (template.kind) {
      motion.KineticTitleTemplateKind.lowerThirdBroadcast => _pick(
        zh: template.displayNameZh,
        en: template.displayNameEn,
        ja: '放送用ローワーサード',
        es: 'Tercios inferiores de emisión',
        ar: 'شريط سفلي للبث',
      ),
      motion.KineticTitleTemplateKind.kineticPopIn => _pick(
        zh: template.displayNameZh,
        en: template.displayNameEn,
        ja: 'キネティックポップイン',
        es: 'Aparición dinámica',
        ar: 'ظهور حركي سريع',
      ),
      motion.KineticTitleTemplateKind.flipReveal3d => _pick(
        zh: template.displayNameZh,
        en: template.displayNameEn,
        ja: '3D フリップ出現',
        es: 'Revelado 3D giratorio',
        ar: 'إظهار ثلاثي الأبعاد بالقلب',
      ),
      motion.KineticTitleTemplateKind.typewriterMinimal => _pick(
        zh: template.displayNameZh,
        en: template.displayNameEn,
        ja: 'ミニマルタイプライター',
        es: 'Máquina de escribir minimalista',
        ar: 'آلة كاتبة بسيطة',
      ),
      motion.KineticTitleTemplateKind.neonGlitchSlam => _pick(
        zh: template.displayNameZh,
        en: template.displayNameEn,
        ja: 'ネオングリッチスラム',
        es: 'Impacto glitch neón',
        ar: 'ضربة نيون متقطعة',
      ),
      motion.KineticTitleTemplateKind.cinematicFadeTrack => _pick(
        zh: template.displayNameZh,
        en: template.displayNameEn,
        ja: 'シネマティックフェード字間',
        es: 'Fundido cinematográfico expandido',
        ar: 'تلاشي سينمائي مع تباعد الحروف',
      ),
    };
  }

  String get p14EvaluateBtn => _pick(
    zh: '求值标题动画',
    en: 'Evaluate Title Animation',
    ja: 'タイトルアニメーションを評価',
    es: 'Evaluar animación de título',
    ar: 'تقييم حركة العنوان',
  );

  String p14TransformPrefix(String summary) => _pick(
    zh: '变换：$summary',
    en: 'Transform: $summary',
    ja: '変換：$summary',
    es: 'Transformación: $summary',
    ar: 'التحويل: $summary',
  );

  // --- Section 6: phase15MultilocaleSubtitleWidgets ---
  String get p15SubtitleTitle => _pick(
    zh: 'Phase 15 · 多语言字幕本地化',
    en: 'Phase 15 · Multi-Locale Subtitle Localization',
    ja: 'Phase 15 · 多言語字幕ローカライズ',
    es: 'Phase 15 · Localización de subtítulos multilingüe',
    ar: 'Phase 15 · توطين الترجمات متعددة اللغات',
  );

  String p15LocaleChipLabel(String code) => switch (code) {
    'en-US' => _pick(
      zh: '英语 en-US',
      en: 'English en-US',
      ja: '英語 en-US',
      es: 'Inglés en-US',
      ar: 'الإنجليزية en-US',
    ),
    'zh-Hans' => _pick(
      zh: '简体中文 zh-Hans',
      en: 'Simplified Chinese zh-Hans',
      ja: '簡体字中国語 zh-Hans',
      es: 'Chino simplificado zh-Hans',
      ar: 'الصينية المبسطة zh-Hans',
    ),
    'ar-SA' => _pick(
      zh: '阿拉伯语 ar-SA',
      en: 'Arabic ar-SA',
      ja: 'アラビア語 ar-SA',
      es: 'Árabe ar-SA',
      ar: 'العربية ar-SA',
    ),
    _ => code,
  };

  String get p15SeedBtn => _pick(
    zh: '载入示例轨道',
    en: 'Load Sample Track',
    ja: 'サンプルトラックを読込',
    es: 'Cargar pista de ejemplo',
    ar: 'تحميل مسار نموذجي',
  );

  String get p15GlossaryBtn => _pick(
    zh: '检查术语表',
    en: 'Check Glossary',
    ja: '用語集をチェック',
    es: 'Comprobar glosario',
    ar: 'فحص المسرد',
  );

  String get p15AuditBtn => _pick(
    zh: '时序合规审计',
    en: 'Timing Compliance Audit',
    ja: 'タイミング準拠監査',
    es: 'Auditoría de tiempos',
    ar: 'تدقيق امتثال التوقيت',
  );

  String get p15ExportSrtBtn => _pick(
    zh: '导出 SRT',
    en: 'Export SRT',
    ja: 'SRT を書き出し',
    es: 'Exportar SRT',
    ar: 'تصدير SRT',
  );

  String get p15ExportVttBtn => _pick(
    zh: '导出 WebVTT',
    en: 'Export WebVTT',
    ja: 'WebVTT を書き出し',
    es: 'Exportar WebVTT',
    ar: 'تصدير WebVTT',
  );

  String get p15ExportAssBtn => _pick(
    zh: '导出 ASS',
    en: 'Export ASS',
    ja: 'ASS を書き出し',
    es: 'Exportar ASS',
    ar: 'تصدير ASS',
  );
}
