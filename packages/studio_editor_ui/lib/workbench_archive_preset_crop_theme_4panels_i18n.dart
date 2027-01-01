/// Slice M65: 5-locale (`zhHans`/`en`/`ja`/`es`/`ar` + Arabic RTL) copy tables
/// for StreamingArchivePanel, PresetThumbnailPreviewGrid,
/// CaptionSourceRangeCropPanel, and WorkbenchThemeSwitcherPanel.
///
/// Pure Flutter / Web-safe helper module;
/// reads `WorkbenchLocaleScope.maybeOf(context)` directly with 100% legacy
/// `zhHans` fallback when no scope is mounted.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';

String _m65Pick(
  StudioUiLocale locale, {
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

StudioUiLocale m65LocaleOf(BuildContext context) =>
    WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;

/// 5-locale copy table and backward-compatible `zhHans` const labels for
/// `preset_thumbnail_preview_grid.dart`.
abstract final class M65PresetGridStrings {
  // Const zhHans defaults for public const preset lists (100% backward compat).
  static const String filterNeutralZh = '原片重置';
  static const String filterWarmFilmZh = '暖阳胶片';
  static const String filterCoolTealZh = '冷冽青橙';
  static const String filterNoirBwZh = '高对比黑白';
  static const String filterSoftPastelZh = '柔和日系';
  static const String filterVintageDarkZh = '复古暗调';

  static const String transitionDissolveZh = '交叉叠化';
  static const String transitionLumaWipeZh = '亮度擦除';
  static const String transitionPushZh = '推拉';
  static const String transitionSlideZh = '滑动';
  static const String transitionWipeZh = '线性擦除';
  static const String transitionDipToColorZh = '闪黑';
  static const String transitionIrisWipeZh = '光圈擦除';
  static const String transitionClockWipeZh = '时钟擦除';
  static const String transitionZoomZh = '缩放';

  static const String captionKaraokeZh = '卡拉 OK';
  static const String captionKaraokeSubZh = '逐字高亮';
  static const String captionBounceZh = '弹跳强调';
  static const String captionBounceSubZh = '当前词放大';
  static const String captionTypewriterZh = '打字机';
  static const String captionTypewriterSubZh = '逐字显现';

  static const String unsupportedTransitionZh = '未准入转场类型；工程未改动';

  static String filterNoSelectionError(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '未选中片段，无法写入滤镜预设；工程未改动',
    en: 'No clip selected; cannot apply filter preset (project unchanged).',
    ja: 'クリップ未選択のためフィルタープリセットを適用できません（プロジェクト未変更）。',
    es: 'Ningún clip seleccionado; no se puede aplicar el filtro (proyecto sin cambios).',
    ar: 'لم يتم تحديد أي مقطع؛ تعذر تطبيق الفلتر (المشروع دون تغيير).',
  );

  static String transitionNoSelectionError(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '未选中片段，无法写入转场；工程未改动',
    en: 'No clip selected; cannot apply transition (project unchanged).',
    ja: 'クリップ未選択のためトランジションを適用できません（プロジェクト未変更）。',
    es: 'Ningún clip seleccionado; no se puede aplicar la transición (proyecto sin cambios).',
    ar: 'لم يتم تحديد أي مقطع؛ تعذر تطبيق الانتقال (المشروع دون تغيير).',
  );

  static String unsupportedTransitionError(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: unsupportedTransitionZh,
    en: 'Unsupported transition type; project unchanged.',
    ja: '未対応のトランジション種別です（プロジェクト未変更）。',
    es: 'Tipo de transición no admitido; proyecto sin cambios.',
    ar: 'نوع انتقال غير مدعوم؛ المشروع دون تغيير.',
  );

  static String filterHoverZh({
    required String label,
    required String ev,
    required String contrast,
    required String saturation,
  }) => '分屏预览：$label（EV $ev · 对比 $contrast · 饱和 $saturation）';

  static String transitionHoverZh({
    required String label,
    required int percent,
  }) => '预览：$label（进度 $percent%）';

  static String captionHoverZh({
    required String label,
    required String subtitle,
  }) => '样式预览：$label（$subtitle）';
}

/// 5-locale copy table for `CaptionSourceRangeCropPanel`.
abstract final class M65CaptionCropStrings {
  static String panelTitle(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '显式源字幕区间裁切',
    en: 'Explicit Source Caption Range Crop',
    ja: '明示的ソース字幕区間クロップ',
    es: 'Recorte explícito de rango de subtítulos de origen',
    ar: 'قص نطاق ترجمة المصدر الصريح',
  );

  static String emptyCaptions(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '当前工程暂无时间线字幕。',
    en: 'No timeline captions in the current project.',
    ja: '現在のプロジェクトにタイムライン字幕がありません。',
    es: 'No hay subtítulos en la línea de tiempo del proyecto actual.',
    ar: 'لا توجد ترجمات على الخط الزمني في المشروع الحالي.',
  );

  static String openCropButton(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '打开源区间裁切',
    en: 'Open Source Range Crop',
    ja: 'ソース区間クロップを開く',
    es: 'Abrir recorte de rango de origen',
    ar: 'فتح قص نطاق المصدر',
  );

  static String nonSourceHint(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '仅源锚定（source）字幕支持显式源区间裁切；非显式时间线编辑仍整组拒绝 ANCHOR_OUT_OF_RANGE',
    en: 'Only source-anchored captions support explicit source-range crop; non-explicit timeline edits still fail closed with ANCHOR_OUT_OF_RANGE.',
    ja: 'ソース固定（source）字幕のみ明示的ソース区間クロップに対応；非明示タイムライン編集は引き続き ANCHOR_OUT_OF_RANGE で拒否されます。',
    es: 'Solo los subtítulos anclados al origen (source) admiten recorte explícito; las ediciones no explícitas siguen rechazando con ANCHOR_OUT_OF_RANGE.',
    ar: 'فقط الترجمات المثبتة بالمصدر (source) تدعم القص الصريح؛ وتُرفض التحريرات غير الصريحة برمز ANCHOR_OUT_OF_RANGE.',
  );

  static String dialogTitle(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '源区间裁切确认',
    en: 'Confirm Source Range Crop',
    ja: 'ソース区間クロップの確認',
    es: 'Confirmar recorte de rango de origen',
    ar: 'تأكيد قص نطاق المصدر',
  );

  static String startMsLabel(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '拟去掉源区间起点（相对宿主源起点，ms）',
    en: 'Remove range start (relative to host source start, ms)',
    ja: '除去するソース区間開始位置（ホストソース基準・ms）',
    es: 'Inicio del rango a quitar (relativo al origen del host, ms)',
    ar: 'بداية النطاق المراد إزالته (نسبةً إلى بداية المصدر، مللي ثانية)',
  );

  static String durationMsLabel(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '拟去掉源区间时长（ms）',
    en: 'Remove range duration (ms)',
    ja: '除去するソース区間長さ（ms）',
    es: 'Duración del rango a quitar (ms)',
    ar: 'مدة النطاق المراد إزالته (مللي ثانية)',
  );

  static String parseError(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '请输入合法的非负起始毫秒与时长毫秒。',
    en: 'Enter a valid non-negative start and duration in milliseconds.',
    ja: '有効な 0 以上の開始ミリ秒と長さミリ秒を入力してください。',
    es: 'Introduce un inicio y una duración válidos no negativos en milisegundos.',
    ar: 'أدخل وقت بداية ومدة صالحين غير سالبين بالمللي ثانية.',
  );

  static String nonPositiveDurationRefusal(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '拟去掉的源区间时长必须大于 0（INVALID_TIME_RANGE）。',
    en: 'Remove range duration must be greater than 0 (INVALID_TIME_RANGE).',
    ja: '除去するソース区間長さは 0 より大きい必要があります（INVALID_TIME_RANGE）。',
    es: 'La duración del rango a quitar debe ser mayor que 0 (INVALID_TIME_RANGE).',
    ar: 'يجب أن تكون مدة النطاق المراد إزالته أكبر من 0 (INVALID_TIME_RANGE).',
  );

  static String captionIdLine(StudioUiLocale locale, String id) => _m65Pick(
    locale,
    zh: '字幕编号：$id',
    en: 'Caption ID: $id',
    ja: '字幕 ID：$id',
    es: 'ID de subtítulo: $id',
    ar: 'معرّف الترجمة: $id',
  );

  static String originalTextLine(StudioUiLocale locale, String text) => _m65Pick(
    locale,
    zh: '原文：$text',
    en: 'Original text: $text',
    ja: '原文：$text',
    es: 'Texto original: $text',
    ar: 'النص الأصلي: $text',
  );

  static String beforeSourceRangeLine(StudioUiLocale locale, String range) =>
      _m65Pick(
        locale,
        zh: '裁切前源区间：$range',
        en: 'Source range before crop: $range',
        ja: 'クロップ前ソース区間：$range',
        es: 'Rango de origen antes del recorte: $range',
        ar: 'نطاق المصدر قبل القص: $range',
      );

  static String beforeTimelineRangeLine(StudioUiLocale locale, String range) =>
      _m65Pick(
        locale,
        zh: '裁切前时间线区间：$range',
        en: 'Timeline range before crop: $range',
        ja: 'クロップ前タイムライン区間：$range',
        es: 'Rango de línea de tiempo antes del recorte: $range',
        ar: 'نطاق الخط الزمني قبل القص: $range',
      );

  static String removeSourceRangeLine(StudioUiLocale locale, String range) =>
      _m65Pick(
        locale,
        zh: '拟去掉源区间：$range',
        en: 'Source range to remove: $range',
        ja: '除去予定ソース区間：$range',
        es: 'Rango de origen a quitar: $range',
        ar: 'نطاق المصدر المراد إزالته: $range',
      );

  static String defaultRefusal(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '无法执行源区间裁切。',
    en: 'Cannot perform source range crop.',
    ja: 'ソース区間クロップを実行できません。',
    es: 'No se puede realizar el recorte del rango de origen.',
    ar: 'تعذر تنفيذ قص نطاق المصدر.',
  );

  static String croppedEmptyLabel(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '裁切后：整条字幕裁空删除（撤销可恢复）',
    en: 'After crop: entire caption removed (undoable).',
    ja: 'クロップ後：字幕全体を削除（元に戻すで復元可能）',
    es: 'Tras el recorte: subtítulo eliminado por completo (reversible con deshacer).',
    ar: 'بعد القص: حذف الترجمة بالكامل (قابل للتراجع).',
  );

  static String keptPieceLine(
    StudioUiLocale locale, {
    required String captionId,
    required String sourceRange,
    required String timelineRange,
  }) => _m65Pick(
    locale,
    zh: '保留段 $captionId：源区间 $sourceRange · 时间线 $timelineRange',
    en: 'Kept piece $captionId: source $sourceRange · timeline $timelineRange',
    ja: '残存区間 $captionId：ソース $sourceRange · タイムライン $timelineRange',
    es: 'Segmento conservado $captionId: origen $sourceRange · línea de tiempo $timelineRange',
    ar: 'الجزء المحتفظ به $captionId: المصدر $sourceRange · الخط الزمني $timelineRange',
  );

  static String cancelButton(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '取消',
    en: 'Cancel',
    ja: 'キャンセル',
    es: 'Cancelar',
    ar: 'إلغاء',
  );

  static String confirmCropButton(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '确认裁切',
    en: 'Confirm Crop',
    ja: 'クロップを確定',
    es: 'Confirmar recorte',
    ar: 'تأكيد القص',
  );

  static String statusOutcome(
    StudioUiLocale locale, {
    required bool ok,
    required String rawMessage,
  }) {
    if (locale == StudioUiLocale.zhHans) return rawMessage;
    return ok
        ? _m65Pick(
            locale,
            zh: rawMessage,
            en: 'Source caption range crop applied.',
            ja: 'ソース字幕区間のクロップを適用しました。',
            es: 'Recorte de rango de subtítulos de origen aplicado.',
            ar: 'تم تطبيق قص نطاق ترجمة المصدر.',
          )
        : _m65Pick(
            locale,
            zh: rawMessage,
            en: 'Source caption range crop refused; project unchanged.',
            ja: 'ソース字幕区間のクロップが拒否されました（プロジェクト未変更）。',
            es: 'Recorte de rango de subtítulos rechazado; proyecto sin cambios.',
            ar: 'تم رفض قص نطاق ترجمة المصدر؛ المشروع دون تغيير.',
          );
  }
}

/// 5-locale copy table for `WorkbenchThemeSwitcherPanel` and
/// `WorkbenchThemeQuickBar`.
abstract final class M65ThemeSwitcherStrings {
  static String skinModeName(StudioUiLocale locale, EditingBaySkinMode mode) {
    if (locale == StudioUiLocale.zhHans) return mode.displayName;
    return switch (mode) {
      EditingBaySkinMode.darkPro => _m65Pick(
        locale,
        zh: mode.displayName,
        en: 'Dark Pro',
        ja: 'ダークプロ',
        es: 'Oscuro Pro',
        ar: 'داكن احترافي',
      ),
      EditingBaySkinMode.lightStudio => _m65Pick(
        locale,
        zh: mode.displayName,
        en: 'Light Studio',
        ja: 'ライトスタジオ',
        es: 'Estudio Claro',
        ar: 'استوديو فاتح',
      ),
      EditingBaySkinMode.highContrastDark => _m65Pick(
        locale,
        zh: mode.displayName,
        en: 'High Contrast Dark',
        ja: 'ハイコントラスト（暗）',
        es: 'Alto contraste oscuro',
        ar: 'تباين عالٍ داكن',
      ),
      EditingBaySkinMode.highContrastLight => _m65Pick(
        locale,
        zh: mode.displayName,
        en: 'High Contrast Light',
        ja: 'ハイコントラスト（明）',
        es: 'Alto contraste claro',
        ar: 'تباين عالٍ فاتح',
      ),
    };
  }

  static String accentPresetName(
    StudioUiLocale locale,
    EditingBayAccentPreset preset,
  ) {
    if (locale == StudioUiLocale.zhHans) return preset.displayName;
    return switch (preset) {
      EditingBayAccentPreset.iceBlue => _m65Pick(
        locale,
        zh: preset.displayName,
        en: 'Ice Blue',
        ja: 'アイスブルー',
        es: 'Azul hielo',
        ar: 'أزرق جليدي',
      ),
      EditingBayAccentPreset.emerald => _m65Pick(
        locale,
        zh: preset.displayName,
        en: 'Emerald',
        ja: 'エメラルド',
        es: 'Esmeralda',
        ar: 'زمردي',
      ),
      EditingBayAccentPreset.amber => _m65Pick(
        locale,
        zh: preset.displayName,
        en: 'Amber',
        ja: 'アンバー',
        es: 'Ámbar',
        ar: 'كهرماني',
      ),
      EditingBayAccentPreset.coral => _m65Pick(
        locale,
        zh: preset.displayName,
        en: 'Coral',
        ja: 'コーラル',
        es: 'Coral',
        ar: 'مرجاني',
      ),
    };
  }

  static String panelTitle(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '外观与多皮肤主题',
    en: 'Appearance & Multi-Skin Theme',
    ja: '外観とマルチスキンテーマ',
    es: 'Apariencia y temas multi-piel',
    ar: 'المظهر والسمات المتعددة',
  );

  static String resetDefaults(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '恢复默认',
    en: 'Reset Defaults',
    ja: '初期値に戻す',
    es: 'Restablecer valores',
    ar: 'استعادة الافتراضي',
  );

  static String activeStatus(
    StudioUiLocale locale, {
    required EditingBaySkinMode skin,
    required EditingBayAccentPreset accent,
  }) {
    final skinLabel = skinModeName(locale, skin);
    final accentLabel = accentPresetName(locale, accent);
    return _m65Pick(
      locale,
      zh: '当前皮肤：$skinLabel · 强调色：$accentLabel',
      en: 'Skin: $skinLabel · Accent: $accentLabel',
      ja: '現在のスキン：$skinLabel · アクセント：$accentLabel',
      es: 'Tema: $skinLabel · Acento: $accentLabel',
      ar: 'السمة: $skinLabel · اللون المميز: $accentLabel',
    );
  }

  static String skinSectionLabel(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '界面皮肤',
    en: 'Interface Skin',
    ja: 'インターフェーススキン',
    es: 'Tema de interfaz',
    ar: 'سمة الواجهة',
  );

  static String accentSectionLabel(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '强调色预设',
    en: 'Accent Preset',
    ja: 'アクセントプリセット',
    es: 'Preajuste de acento',
    ar: 'اللون المميز',
  );

  static String previewLabel(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '状态预览：',
    en: 'Status preview:',
    ja: 'ステータスプレビュー：',
    es: 'Vista previa de estado:',
    ar: 'معاينة الحالة:',
  );

  static String honestyNotice(StudioUiLocale locale) => _m65Pick(
    locale,
    zh: '说明：当前为单进程内存态主题切换与 JSON 编解码能力，暂未接入磁盘跨重启落盘、跨端云同步或系统主题原生监听。',
    en: 'Note: In-process memory theme switching & JSON codec only; disk persistence across restarts, cloud sync, and native OS theme listeners are not yet wired.',
    ja: '注記：現在は単一プロセス内のメモリ状態切替と JSON 変換のみ対応しており、再起動を跨ぐ保存・クラウド同期・OS テーマ自動追従は未接続です。',
    es: 'Nota: Cambio de tema en memoria de un solo proceso y códec JSON; aún no incluye persistencia en disco, sincronización en la nube ni detección nativa del sistema.',
    ar: 'ملاحظة: تبديل السمات حالياً في ذاكرة العملية الواحدة مع ترميز JSON فقط؛ ولم يتم بعد ربط الحفظ عبر إعادة التشغيل أو المزامنة السحابية أو مراقبة سمة النظام.',
  );

  static String cycleSkinSemantics(
    StudioUiLocale locale,
    EditingBaySkinMode skin,
  ) {
    final skinLabel = skinModeName(locale, skin);
    return _m65Pick(
      locale,
      zh: '切换界面皮肤：$skinLabel',
      en: 'Cycle interface skin: $skinLabel',
      ja: 'インターフェーススキンを切替：$skinLabel',
      es: 'Cambiar tema de interfaz: $skinLabel',
      ar: 'تبديل سمة الواجهة: $skinLabel',
    );
  }

  static String toggleMoreSemantics(StudioUiLocale locale, bool expanded) =>
      expanded
      ? _m65Pick(
          locale,
          zh: '收起外观设置',
          en: 'Collapse appearance settings',
          ja: '外観設定を閉じる',
          es: 'Contraer ajustes de apariencia',
          ar: 'طي إعدادات المظهر',
        )
      : _m65Pick(
          locale,
          zh: '更多外观设置',
          en: 'More appearance settings',
          ja: '外観設定をさらに表示',
          es: 'Más ajustes de apariencia',
          ar: 'المزيد من إعدادات المظهر',
        );

  static String toggleMoreLabel(StudioUiLocale locale, bool expanded) =>
      expanded
      ? _m65Pick(
          locale,
          zh: '收起外观',
          en: 'Hide Theme',
          ja: '外観を閉じる',
          es: 'Ocultar tema',
          ar: 'إخفاء المظهر',
        )
      : _m65Pick(
          locale,
          zh: '更多外观',
          en: 'More Themes',
          ja: '外観設定',
          es: 'Más temas',
          ar: 'سمات إضافية',
        );
}
