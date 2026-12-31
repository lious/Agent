/// Five-locale typed catalog for the prefab template gallery and media
/// library (prefab_shell_wiring.dart), the filter / transition / caption
/// style preset thumbnail grids (preset_thumbnail_preview_grid.dart) and the
/// mounted cast & scene panel (mounted_cast_panel.dart).
/// Full-App i18n Slice 4. Web-safe pure Dart: no platform imports and no
/// Flutter dependency.
library;

import 'src/locale.dart';

enum CreativeLibraryKey {
  // Prefab template gallery and workbench media library
  prefabTemplates,
  prefabHubDescription,
  prefabHubSearchHint,
  prefabUseTemplate,
  prefabLibrary,
  prefabCurrentLane,
  prefabWorkbenchSearchHint,
  prefabApply,
  prefabAppliedCount,
  prefabLaneAll,
  prefabLaneFilters,
  prefabLaneStickers,
  prefabLaneCaptions,
  prefabLaneTransitions,
  prefabLaneTemplates,
  prefabLaneLooks,
  prefabLaneScenes,
  prefabLaneProps,
  prefabLaneAppVisual,
  prefabLaneLooksShort,
  prefabLaneScenesShort,
  prefabLanePropsShort,

  // Preset thumbnail grids: shared status and empty state
  presetStatusError,
  presetStatusEmpty,
  presetStatusPreviewing,
  presetStatusApplied,
  presetStatusReady,
  presetStatusSemantics,
  presetEmpty,
  presetEmptyDetail,
  presetCannotApply,
  presetCannotApplyDetail,

  // Filter presets
  filterTitle,
  filterHonesty,
  filterHover,
  filterNoClip,
  filterOriginal,
  filterWarmFilm,
  filterCoolCinema,
  filterMonoHigh,
  filterSoftDaylight,
  filterVintageLowkey,

  // Transition presets
  transitionTitle,
  transitionHonesty,
  transitionHover,
  transitionNoClip,
  transitionNotAdmitted,
  transitionDissolve,
  transitionLumaWipe,
  transitionPush,
  transitionSlide,
  transitionWipe,
  transitionDipToColor,
  transitionIrisWipe,
  transitionClockWipe,
  transitionZoom,

  // Caption style presets
  captionTitle,
  captionHonesty,
  captionHover,
  captionKaraoke,
  captionKaraokeSubtitle,
  captionBounce,
  captionBounceSubtitle,
  captionTypewriter,
  captionTypewriterSubtitle,
  captionSampleExample,
  captionSampleCaption,
  captionSamplePreview,

  // Mounted cast & scene panel
  castHonesty,
  castViewSemantics,
  castExpressionSemantics,
  castUnavailable,
  castViewFront,
  castViewBack,
  castViewLeft,
  castViewRight,
  castExpressionNeutral,
  castExpressionSmile,
  castExpressionSurprised,
  castExpressionFocused,
}

/// One interpolated segment returned by [CreativeLibraryCatalog.segments].
/// When [argName] is non-null, [text] is the resolved argument value.
final class CreativeLibrarySegment {
  const CreativeLibrarySegment(this.text, [this.argName]);
  final String text;
  final String? argName;
}

final class CreativeLibraryCatalog {
  const CreativeLibraryCatalog();

  static final RegExp _placeholderPattern = RegExp(r'\{([a-zA-Z0-9_]+)\}');

  /// Unicode isolates for technical or user parameters inside plain strings
  /// such as Tooltip and Semantics labels.
  static const String ltrIsolateStart = '\u2066';
  static const String firstStrongIsolateStart = '\u2068';
  static const String isolateEnd = '\u2069';

  static const Map<StudioUiLocale, Map<CreativeLibraryKey, String>> tables = {
    StudioUiLocale.zhHans: zhHans,
    StudioUiLocale.en: en,
    StudioUiLocale.ja: ja,
    StudioUiLocale.es: es,
    StudioUiLocale.ar: ar,
  };

  /// Exact original zh-CN fixed messages that map to a catalog key.
  static const Map<String, CreativeLibraryKey> fixedTextKeys = {
    '未选中片段，无法写入滤镜预设；工程未改动': CreativeLibraryKey.filterNoClip,
    '未选中片段，无法写入转场；工程未改动': CreativeLibraryKey.transitionNoClip,
    '未准入转场类型；工程未改动': CreativeLibraryKey.transitionNotAdmitted,
  };

  static StudioUiLocale resolveTag(String tag) {
    final normalized = tag.trim().toLowerCase().replaceAll('_', '-');
    if (normalized == 'zh-cn' ||
        normalized == 'zh-hans' ||
        normalized == 'zh') {
      return StudioUiLocale.zhHans;
    }
    if (normalized == 'en' || normalized.startsWith('en-')) {
      return StudioUiLocale.en;
    }
    if (normalized == 'ja' || normalized.startsWith('ja-')) {
      return StudioUiLocale.ja;
    }
    if (normalized == 'es' || normalized.startsWith('es-')) {
      return StudioUiLocale.es;
    }
    if (normalized == 'ar' || normalized.startsWith('ar-')) {
      return StudioUiLocale.ar;
    }
    return StudioUiLocale.zhHans;
  }

  /// Wraps [value] in LTR isolates for Tooltip / Semantics strings.
  static String isolateLtr(String value) =>
      '$ltrIsolateStart$value$isolateEnd';

  /// Wraps [value] in first-strong isolates for user parameters.
  static String isolateUser(String value) =>
      '$firstStrongIsolateStart$value$isolateEnd';

  /// Single-pass interpolation: argument values containing `{name}` are never
  /// re-interpolated. Missing arguments preserve their placeholder verbatim.
  String text(
    StudioUiLocale locale,
    CreativeLibraryKey key, [
    Map<String, Object> args = const {},
  ]) {
    final template = (tables[locale] ?? zhHans)[key] ?? zhHans[key]!;
    if (args.isEmpty) return template;
    final buffer = StringBuffer();
    var cursor = 0;
    for (final match in _placeholderPattern.allMatches(template)) {
      if (match.start > cursor) {
        buffer.write(template.substring(cursor, match.start));
      }
      final name = match.group(1)!;
      if (args.containsKey(name)) {
        buffer.write(args[name]);
      } else {
        buffer.write(match.group(0));
      }
      cursor = match.end;
    }
    if (cursor < template.length) {
      buffer.write(template.substring(cursor));
    }
    return buffer.toString();
  }

  /// Single-pass segmented interpolation for mixed-direction RTL rendering.
  List<CreativeLibrarySegment> segments(
    StudioUiLocale locale,
    CreativeLibraryKey key, [
    Map<String, Object> args = const {},
  ]) {
    final template = (tables[locale] ?? zhHans)[key] ?? zhHans[key]!;
    final result = <CreativeLibrarySegment>[];
    var cursor = 0;
    for (final match in _placeholderPattern.allMatches(template)) {
      if (match.start > cursor) {
        result.add(
          CreativeLibrarySegment(template.substring(cursor, match.start)),
        );
      }
      final name = match.group(1)!;
      if (args.containsKey(name)) {
        result.add(CreativeLibrarySegment('${args[name]}', name));
      } else {
        result.add(CreativeLibrarySegment(match.group(0)!));
      }
      cursor = match.end;
    }
    if (cursor < template.length) {
      result.add(CreativeLibrarySegment(template.substring(cursor)));
    }
    return result;
  }

  static const Map<CreativeLibraryKey, String> zhHans = {
    CreativeLibraryKey.prefabTemplates: '模板玩法',
    CreativeLibraryKey.prefabHubDescription:
        '从原创预制封面一键新建工程，或切换查看滤镜、贴纸、花字与转场。',
    CreativeLibraryKey.prefabHubSearchHint: '搜索玩法模板、标签或分类',
    CreativeLibraryKey.prefabUseTemplate: '使用模板创作',
    CreativeLibraryKey.prefabLibrary: '素材库',
    CreativeLibraryKey.prefabCurrentLane: '当前：{lane}',
    CreativeLibraryKey.prefabWorkbenchSearchHint: '搜索滤镜、贴纸、花字、转场或模板',
    CreativeLibraryKey.prefabApply: '应用到工程',
    CreativeLibraryKey.prefabAppliedCount: '已应用 {count} 项',
    CreativeLibraryKey.prefabLaneAll: '全部',
    CreativeLibraryKey.prefabLaneFilters: '滤镜',
    CreativeLibraryKey.prefabLaneStickers: '贴纸',
    CreativeLibraryKey.prefabLaneCaptions: '花字',
    CreativeLibraryKey.prefabLaneTransitions: '转场',
    CreativeLibraryKey.prefabLaneTemplates: '模板',
    CreativeLibraryKey.prefabLaneLooks: '角色外观',
    CreativeLibraryKey.prefabLaneScenes: '场景背景',
    CreativeLibraryKey.prefabLaneProps: '道具贴片',
    CreativeLibraryKey.prefabLaneAppVisual: '应用视觉',
    CreativeLibraryKey.prefabLaneLooksShort: '角色',
    CreativeLibraryKey.prefabLaneScenesShort: '场景',
    CreativeLibraryKey.prefabLanePropsShort: '道具',
    CreativeLibraryKey.presetStatusError: '异常',
    CreativeLibraryKey.presetStatusEmpty: '空列表',
    CreativeLibraryKey.presetStatusPreviewing: '预览中',
    CreativeLibraryKey.presetStatusApplied: '已应用',
    CreativeLibraryKey.presetStatusReady: '就绪',
    CreativeLibraryKey.presetStatusSemantics: '{title} 状态：{status}',
    CreativeLibraryKey.presetEmpty: '暂无可用预设',
    CreativeLibraryKey.presetEmptyDetail: '当前分类没有可展示的缩略图预设',
    CreativeLibraryKey.presetCannotApply: '无法应用',
    CreativeLibraryKey.presetCannotApplyDetail: '无法应用：{detail}',
    CreativeLibraryKey.filterTitle: '滤镜预设网格',
    CreativeLibraryKey.filterHonesty: '参考色块预览（非解码像素）',
    CreativeLibraryKey.filterHover:
        '分屏预览：{label}（EV {ev} · 对比 {contrast} · 饱和 {saturation}）',
    CreativeLibraryKey.filterNoClip: '未选中片段，无法写入滤镜预设；工程未改动',
    CreativeLibraryKey.filterOriginal: '原片重置',
    CreativeLibraryKey.filterWarmFilm: '暖阳胶片',
    CreativeLibraryKey.filterCoolCinema: '冷冽青橙',
    CreativeLibraryKey.filterMonoHigh: '高对比黑白',
    CreativeLibraryKey.filterSoftDaylight: '柔和日系',
    CreativeLibraryKey.filterVintageLowkey: '复古暗调',
    CreativeLibraryKey.transitionTitle: '转场预设网格（9 种已准入）',
    CreativeLibraryKey.transitionHonesty: '悬停动态预览 · 点击写入相邻切点',
    CreativeLibraryKey.transitionHover: '预览：{label}（进度 {percent}%）',
    CreativeLibraryKey.transitionNoClip: '未选中片段，无法写入转场；工程未改动',
    CreativeLibraryKey.transitionNotAdmitted: '未准入转场类型；工程未改动',
    CreativeLibraryKey.transitionDissolve: '交叉叠化',
    CreativeLibraryKey.transitionLumaWipe: '亮度擦除',
    CreativeLibraryKey.transitionPush: '推拉',
    CreativeLibraryKey.transitionSlide: '滑动',
    CreativeLibraryKey.transitionWipe: '线性擦除',
    CreativeLibraryKey.transitionDipToColor: '闪黑',
    CreativeLibraryKey.transitionIrisWipe: '光圈擦除',
    CreativeLibraryKey.transitionClockWipe: '时钟擦除',
    CreativeLibraryKey.transitionZoom: '缩放',
    CreativeLibraryKey.captionTitle: '动态花字预设网格',
    CreativeLibraryKey.captionHonesty: '仅样式预览，外挂字幕不烧录',
    CreativeLibraryKey.captionHover: '样式预览：{label}（{subtitle}）',
    CreativeLibraryKey.captionKaraoke: '卡拉 OK',
    CreativeLibraryKey.captionKaraokeSubtitle: '逐字高亮',
    CreativeLibraryKey.captionBounce: '弹跳强调',
    CreativeLibraryKey.captionBounceSubtitle: '当前词放大',
    CreativeLibraryKey.captionTypewriter: '打字机',
    CreativeLibraryKey.captionTypewriterSubtitle: '逐字显现',
    CreativeLibraryKey.captionSampleExample: '示例',
    CreativeLibraryKey.captionSampleCaption: '字幕',
    CreativeLibraryKey.captionSamplePreview: '预览',
    CreativeLibraryKey.castHonesty: '原创 2D 占位；非 glTF/NeRF，不宣称 I-061/V-026',
    CreativeLibraryKey.castViewSemantics: '{label} 视角',
    CreativeLibraryKey.castExpressionSemantics: '{label} 表情',
    CreativeLibraryKey.castUnavailable: '预览资源不可用',
    CreativeLibraryKey.castViewFront: 'front',
    CreativeLibraryKey.castViewBack: 'back',
    CreativeLibraryKey.castViewLeft: 'left',
    CreativeLibraryKey.castViewRight: 'right',
    CreativeLibraryKey.castExpressionNeutral: 'neutral',
    CreativeLibraryKey.castExpressionSmile: 'smile',
    CreativeLibraryKey.castExpressionSurprised: 'surprised',
    CreativeLibraryKey.castExpressionFocused: 'focused',
  };

  static const Map<CreativeLibraryKey, String> en = {
    CreativeLibraryKey.prefabTemplates: 'Template playground',
    CreativeLibraryKey.prefabHubDescription:
        'Create a project from an original prefab cover in one tap, or switch to browse filters, stickers, caption styles and transitions.',
    CreativeLibraryKey.prefabHubSearchHint:
        'Search template playgrounds, tags or categories',
    CreativeLibraryKey.prefabUseTemplate: 'Create with template',
    CreativeLibraryKey.prefabLibrary: 'Asset library',
    CreativeLibraryKey.prefabCurrentLane: 'Current: {lane}',
    CreativeLibraryKey.prefabWorkbenchSearchHint:
        'Search filters, stickers, caption styles, transitions or templates',
    CreativeLibraryKey.prefabApply: 'Apply to project',
    CreativeLibraryKey.prefabAppliedCount: 'Applied: {count}',
    CreativeLibraryKey.prefabLaneAll: 'All',
    CreativeLibraryKey.prefabLaneFilters: 'Filters',
    CreativeLibraryKey.prefabLaneStickers: 'Stickers',
    CreativeLibraryKey.prefabLaneCaptions: 'Caption styles',
    CreativeLibraryKey.prefabLaneTransitions: 'Transitions',
    CreativeLibraryKey.prefabLaneTemplates: 'Templates',
    CreativeLibraryKey.prefabLaneLooks: 'Character looks',
    CreativeLibraryKey.prefabLaneScenes: 'Scene backgrounds',
    CreativeLibraryKey.prefabLaneProps: 'Prop stickers',
    CreativeLibraryKey.prefabLaneAppVisual: 'App visuals',
    CreativeLibraryKey.prefabLaneLooksShort: 'Characters',
    CreativeLibraryKey.prefabLaneScenesShort: 'Scenes',
    CreativeLibraryKey.prefabLanePropsShort: 'Props',
    CreativeLibraryKey.presetStatusError: 'Error',
    CreativeLibraryKey.presetStatusEmpty: 'Empty',
    CreativeLibraryKey.presetStatusPreviewing: 'Previewing',
    CreativeLibraryKey.presetStatusApplied: 'Applied',
    CreativeLibraryKey.presetStatusReady: 'Ready',
    CreativeLibraryKey.presetStatusSemantics: '{title} status: {status}',
    CreativeLibraryKey.presetEmpty: 'No presets available',
    CreativeLibraryKey.presetEmptyDetail:
        'This category has no thumbnail presets to show',
    CreativeLibraryKey.presetCannotApply: 'Cannot apply',
    CreativeLibraryKey.presetCannotApplyDetail: 'Cannot apply: {detail}',
    CreativeLibraryKey.filterTitle: 'Filter preset grid',
    CreativeLibraryKey.filterHonesty:
        'Reference swatch preview (not decoded pixels)',
    CreativeLibraryKey.filterHover:
        'Split preview: {label} (EV {ev} · Contrast {contrast} · Saturation {saturation})',
    CreativeLibraryKey.filterNoClip:
        'No clip selected; cannot write the filter preset. The project is unchanged',
    CreativeLibraryKey.filterOriginal: 'Original reset',
    CreativeLibraryKey.filterWarmFilm: 'Warm film',
    CreativeLibraryKey.filterCoolCinema: 'Cool teal & orange',
    CreativeLibraryKey.filterMonoHigh: 'High-contrast mono',
    CreativeLibraryKey.filterSoftDaylight: 'Soft daylight',
    CreativeLibraryKey.filterVintageLowkey: 'Vintage low-key',
    CreativeLibraryKey.transitionTitle:
        'Transition preset grid (9 admitted types)',
    CreativeLibraryKey.transitionHonesty:
        'Hover for animated preview · Click to write the adjacent cut',
    CreativeLibraryKey.transitionHover: 'Preview: {label} (progress {percent}%)',
    CreativeLibraryKey.transitionNoClip:
        'No clip selected; cannot write the transition. The project is unchanged',
    CreativeLibraryKey.transitionNotAdmitted:
        'Transition type not admitted. The project is unchanged',
    CreativeLibraryKey.transitionDissolve: 'Cross dissolve',
    CreativeLibraryKey.transitionLumaWipe: 'Luma wipe',
    CreativeLibraryKey.transitionPush: 'Push',
    CreativeLibraryKey.transitionSlide: 'Slide',
    CreativeLibraryKey.transitionWipe: 'Linear wipe',
    CreativeLibraryKey.transitionDipToColor: 'Dip to black',
    CreativeLibraryKey.transitionIrisWipe: 'Iris wipe',
    CreativeLibraryKey.transitionClockWipe: 'Clock wipe',
    CreativeLibraryKey.transitionZoom: 'Zoom',
    CreativeLibraryKey.captionTitle: 'Animated caption style grid',
    CreativeLibraryKey.captionHonesty:
        'Style preview only; sidecar captions are not burned in',
    CreativeLibraryKey.captionHover: 'Style preview: {label} ({subtitle})',
    CreativeLibraryKey.captionKaraoke: 'Karaoke',
    CreativeLibraryKey.captionKaraokeSubtitle: 'Highlight word by word',
    CreativeLibraryKey.captionBounce: 'Bounce emphasis',
    CreativeLibraryKey.captionBounceSubtitle: 'Enlarge the current word',
    CreativeLibraryKey.captionTypewriter: 'Typewriter',
    CreativeLibraryKey.captionTypewriterSubtitle: 'Reveal character by character',
    CreativeLibraryKey.captionSampleExample: 'Sample',
    CreativeLibraryKey.captionSampleCaption: 'Caption',
    CreativeLibraryKey.captionSamplePreview: 'Preview',
    CreativeLibraryKey.castHonesty:
        'Original 2D placeholder; not glTF/NeRF, does not claim I-061/V-026',
    CreativeLibraryKey.castViewSemantics: '{label} view',
    CreativeLibraryKey.castExpressionSemantics: '{label} expression',
    CreativeLibraryKey.castUnavailable: 'Preview resource unavailable',
    CreativeLibraryKey.castViewFront: 'Front',
    CreativeLibraryKey.castViewBack: 'Back',
    CreativeLibraryKey.castViewLeft: 'Left',
    CreativeLibraryKey.castViewRight: 'Right',
    CreativeLibraryKey.castExpressionNeutral: 'Neutral',
    CreativeLibraryKey.castExpressionSmile: 'Smile',
    CreativeLibraryKey.castExpressionSurprised: 'Surprised',
    CreativeLibraryKey.castExpressionFocused: 'Focused',
  };

  static const Map<CreativeLibraryKey, String> ja = {
    CreativeLibraryKey.prefabTemplates: 'テンプレート',
    CreativeLibraryKey.prefabHubDescription:
        'オリジナルのプリセットカバーからワンタップでプロジェクトを新規作成するか、切り替えてフィルター、ステッカー、字幕スタイル、トランジションを表示します。',
    CreativeLibraryKey.prefabHubSearchHint: 'テンプレート、タグ、カテゴリを検索',
    CreativeLibraryKey.prefabUseTemplate: 'テンプレートで作成',
    CreativeLibraryKey.prefabLibrary: '素材ライブラリ',
    CreativeLibraryKey.prefabCurrentLane: '現在：{lane}',
    CreativeLibraryKey.prefabWorkbenchSearchHint:
        'フィルター、ステッカー、字幕スタイル、トランジション、テンプレートを検索',
    CreativeLibraryKey.prefabApply: 'プロジェクトに適用',
    CreativeLibraryKey.prefabAppliedCount: '適用済み: {count}',
    CreativeLibraryKey.prefabLaneAll: 'すべて',
    CreativeLibraryKey.prefabLaneFilters: 'フィルター',
    CreativeLibraryKey.prefabLaneStickers: 'ステッカー',
    CreativeLibraryKey.prefabLaneCaptions: '字幕スタイル',
    CreativeLibraryKey.prefabLaneTransitions: 'トランジション',
    CreativeLibraryKey.prefabLaneTemplates: 'テンプレート',
    CreativeLibraryKey.prefabLaneLooks: 'キャラクター外観',
    CreativeLibraryKey.prefabLaneScenes: 'シーン背景',
    CreativeLibraryKey.prefabLaneProps: '小道具ステッカー',
    CreativeLibraryKey.prefabLaneAppVisual: 'アプリビジュアル',
    CreativeLibraryKey.prefabLaneLooksShort: 'キャラクター',
    CreativeLibraryKey.prefabLaneScenesShort: 'シーン',
    CreativeLibraryKey.prefabLanePropsShort: '小道具',
    CreativeLibraryKey.presetStatusError: 'エラー',
    CreativeLibraryKey.presetStatusEmpty: '空のリスト',
    CreativeLibraryKey.presetStatusPreviewing: 'プレビュー中',
    CreativeLibraryKey.presetStatusApplied: '適用済み',
    CreativeLibraryKey.presetStatusReady: '準備完了',
    CreativeLibraryKey.presetStatusSemantics: '{title} の状態：{status}',
    CreativeLibraryKey.presetEmpty: '利用可能なプリセットはありません',
    CreativeLibraryKey.presetEmptyDetail: 'このカテゴリには表示できるサムネイルプリセットがありません',
    CreativeLibraryKey.presetCannotApply: '適用できません',
    CreativeLibraryKey.presetCannotApplyDetail: '適用できません：{detail}',
    CreativeLibraryKey.filterTitle: 'フィルタープリセットグリッド',
    CreativeLibraryKey.filterHonesty: '参照カラースウォッチのプレビュー（デコード画素ではありません）',
    CreativeLibraryKey.filterHover:
        '分割プレビュー：{label}（EV {ev} · コントラスト {contrast} · 彩度 {saturation}）',
    CreativeLibraryKey.filterNoClip:
        'クリップが選択されていないため、フィルタープリセットを書き込めません。プロジェクトは変更されていません',
    CreativeLibraryKey.filterOriginal: 'オリジナルに戻す',
    CreativeLibraryKey.filterWarmFilm: 'ウォームフィルム',
    CreativeLibraryKey.filterCoolCinema: 'クールシネマ',
    CreativeLibraryKey.filterMonoHigh: 'ハイコントラスト白黒',
    CreativeLibraryKey.filterSoftDaylight: 'ソフトデイライト',
    CreativeLibraryKey.filterVintageLowkey: 'ヴィンテージローキー',
    CreativeLibraryKey.transitionTitle: 'トランジションプリセットグリッド（承認済み 9 種類）',
    CreativeLibraryKey.transitionHonesty: 'ホバーで動的プレビュー · クリックで隣接カットに書き込み',
    CreativeLibraryKey.transitionHover: 'プレビュー：{label}（進行 {percent}%）',
    CreativeLibraryKey.transitionNoClip:
        'クリップが選択されていないため、トランジションを書き込めません。プロジェクトは変更されていません',
    CreativeLibraryKey.transitionNotAdmitted:
        '承認されていないトランジション種類です。プロジェクトは変更されていません',
    CreativeLibraryKey.transitionDissolve: 'クロスディゾルブ',
    CreativeLibraryKey.transitionLumaWipe: 'ルミナンスワイプ',
    CreativeLibraryKey.transitionPush: 'プッシュ',
    CreativeLibraryKey.transitionSlide: 'スライド',
    CreativeLibraryKey.transitionWipe: 'リニアワイプ',
    CreativeLibraryKey.transitionDipToColor: 'ブラックアウト',
    CreativeLibraryKey.transitionIrisWipe: 'アイリスワイプ',
    CreativeLibraryKey.transitionClockWipe: 'クロックワイプ',
    CreativeLibraryKey.transitionZoom: 'ズーム',
    CreativeLibraryKey.captionTitle: 'アニメーション字幕スタイルグリッド',
    CreativeLibraryKey.captionHonesty: 'スタイルのプレビューのみ。サイドカー字幕は焼き込みません',
    CreativeLibraryKey.captionHover: 'スタイルプレビュー：{label}（{subtitle}）',
    CreativeLibraryKey.captionKaraoke: 'カラオケ',
    CreativeLibraryKey.captionKaraokeSubtitle: '文字ごとにハイライト',
    CreativeLibraryKey.captionBounce: 'バウンス強調',
    CreativeLibraryKey.captionBounceSubtitle: '現在の単語を拡大',
    CreativeLibraryKey.captionTypewriter: 'タイプライター',
    CreativeLibraryKey.captionTypewriterSubtitle: '文字ごとに表示',
    CreativeLibraryKey.captionSampleExample: 'サンプル',
    CreativeLibraryKey.captionSampleCaption: '字幕',
    CreativeLibraryKey.captionSamplePreview: 'プレビュー',
    CreativeLibraryKey.castHonesty:
        'オリジナル 2D プレースホルダー。glTF/NeRF ではなく、I-061/V-026 を主張しません',
    CreativeLibraryKey.castViewSemantics: '{label} の視点',
    CreativeLibraryKey.castExpressionSemantics: '{label} の表情',
    CreativeLibraryKey.castUnavailable: 'プレビュー素材を利用できません',
    CreativeLibraryKey.castViewFront: '正面',
    CreativeLibraryKey.castViewBack: '背面',
    CreativeLibraryKey.castViewLeft: '左',
    CreativeLibraryKey.castViewRight: '右',
    CreativeLibraryKey.castExpressionNeutral: 'ニュートラル',
    CreativeLibraryKey.castExpressionSmile: '笑顔',
    CreativeLibraryKey.castExpressionSurprised: '驚き',
    CreativeLibraryKey.castExpressionFocused: '集中',
  };

  static const Map<CreativeLibraryKey, String> es = {
    CreativeLibraryKey.prefabTemplates: 'Plantillas',
    CreativeLibraryKey.prefabHubDescription:
        'Crea un proyecto con un toque desde una portada prefabricada original, o cambia para ver filtros, pegatinas, estilos de subtítulos y transiciones.',
    CreativeLibraryKey.prefabHubSearchHint:
        'Buscar plantillas, etiquetas o categorías',
    CreativeLibraryKey.prefabUseTemplate: 'Crear con plantilla',
    CreativeLibraryKey.prefabLibrary: 'Biblioteca de recursos',
    CreativeLibraryKey.prefabCurrentLane: 'Actual: {lane}',
    CreativeLibraryKey.prefabWorkbenchSearchHint:
        'Buscar filtros, pegatinas, estilos de subtítulos, transiciones o plantillas',
    CreativeLibraryKey.prefabApply: 'Aplicar al proyecto',
    CreativeLibraryKey.prefabAppliedCount: 'Aplicados: {count}',
    CreativeLibraryKey.prefabLaneAll: 'Todo',
    CreativeLibraryKey.prefabLaneFilters: 'Filtros',
    CreativeLibraryKey.prefabLaneStickers: 'Pegatinas',
    CreativeLibraryKey.prefabLaneCaptions: 'Estilos de subtítulos',
    CreativeLibraryKey.prefabLaneTransitions: 'Transiciones',
    CreativeLibraryKey.prefabLaneTemplates: 'Plantillas',
    CreativeLibraryKey.prefabLaneLooks: 'Aspectos de personajes',
    CreativeLibraryKey.prefabLaneScenes: 'Fondos de escena',
    CreativeLibraryKey.prefabLaneProps: 'Pegatinas de utilería',
    CreativeLibraryKey.prefabLaneAppVisual: 'Visuales de la aplicación',
    CreativeLibraryKey.prefabLaneLooksShort: 'Personajes',
    CreativeLibraryKey.prefabLaneScenesShort: 'Escenas',
    CreativeLibraryKey.prefabLanePropsShort: 'Utilería',
    CreativeLibraryKey.presetStatusError: 'Error',
    CreativeLibraryKey.presetStatusEmpty: 'Lista vacía',
    CreativeLibraryKey.presetStatusPreviewing: 'En vista previa',
    CreativeLibraryKey.presetStatusApplied: 'Aplicado',
    CreativeLibraryKey.presetStatusReady: 'Listo',
    CreativeLibraryKey.presetStatusSemantics: 'Estado de {title}: {status}',
    CreativeLibraryKey.presetEmpty: 'No hay ajustes preestablecidos disponibles',
    CreativeLibraryKey.presetEmptyDetail:
        'Esta categoría no tiene miniaturas de ajustes preestablecidos para mostrar',
    CreativeLibraryKey.presetCannotApply: 'No se puede aplicar',
    CreativeLibraryKey.presetCannotApplyDetail: 'No se puede aplicar: {detail}',
    CreativeLibraryKey.filterTitle: 'Cuadrícula de ajustes de filtro',
    CreativeLibraryKey.filterHonesty:
        'Vista previa con muestras de referencia (no son píxeles decodificados)',
    CreativeLibraryKey.filterHover:
        'Vista previa dividida: {label} (EV {ev} · Contraste {contrast} · Saturación {saturation})',
    CreativeLibraryKey.filterNoClip:
        'No hay ningún clip seleccionado; no se puede escribir el ajuste de filtro. El proyecto no se modificó',
    CreativeLibraryKey.filterOriginal: 'Restablecer original',
    CreativeLibraryKey.filterWarmFilm: 'Película cálida',
    CreativeLibraryKey.filterCoolCinema: 'Cine frío',
    CreativeLibraryKey.filterMonoHigh: 'Monocromo de alto contraste',
    CreativeLibraryKey.filterSoftDaylight: 'Luz diurna suave',
    CreativeLibraryKey.filterVintageLowkey: 'Vintage en clave baja',
    CreativeLibraryKey.transitionTitle:
        'Cuadrícula de transiciones (9 tipos admitidos)',
    CreativeLibraryKey.transitionHonesty:
        'Vista previa animada al pasar el cursor · Clic para escribir el corte adyacente',
    CreativeLibraryKey.transitionHover:
        'Vista previa: {label} (progreso {percent}%)',
    CreativeLibraryKey.transitionNoClip:
        'No hay ningún clip seleccionado; no se puede escribir la transición. El proyecto no se modificó',
    CreativeLibraryKey.transitionNotAdmitted:
        'Tipo de transición no admitido. El proyecto no se modificó',
    CreativeLibraryKey.transitionDissolve: 'Fundido cruzado',
    CreativeLibraryKey.transitionLumaWipe: 'Barrido de luminancia',
    CreativeLibraryKey.transitionPush: 'Empuje',
    CreativeLibraryKey.transitionSlide: 'Deslizamiento',
    CreativeLibraryKey.transitionWipe: 'Barrido lineal',
    CreativeLibraryKey.transitionDipToColor: 'Fundido a negro',
    CreativeLibraryKey.transitionIrisWipe: 'Barrido de iris',
    CreativeLibraryKey.transitionClockWipe: 'Barrido de reloj',
    CreativeLibraryKey.transitionZoom: 'Zoom',
    CreativeLibraryKey.captionTitle:
        'Cuadrícula de estilos de subtítulos animados',
    CreativeLibraryKey.captionHonesty:
        'Solo vista previa del estilo; los subtítulos externos no se incrustan',
    CreativeLibraryKey.captionHover:
        'Vista previa del estilo: {label} ({subtitle})',
    CreativeLibraryKey.captionKaraoke: 'Karaoke',
    CreativeLibraryKey.captionKaraokeSubtitle: 'Resaltar palabra por palabra',
    CreativeLibraryKey.captionBounce: 'Énfasis con rebote',
    CreativeLibraryKey.captionBounceSubtitle: 'Ampliar la palabra actual',
    CreativeLibraryKey.captionTypewriter: 'Máquina de escribir',
    CreativeLibraryKey.captionTypewriterSubtitle: 'Aparecer carácter por carácter',
    CreativeLibraryKey.captionSampleExample: 'Ejemplo',
    CreativeLibraryKey.captionSampleCaption: 'Subtítulo',
    CreativeLibraryKey.captionSamplePreview: 'Vista previa',
    CreativeLibraryKey.castHonesty:
        'Marcador 2D original; no es glTF/NeRF y no declara I-061/V-026',
    CreativeLibraryKey.castViewSemantics: 'Vista de {label}',
    CreativeLibraryKey.castExpressionSemantics: 'Expresión de {label}',
    CreativeLibraryKey.castUnavailable: 'Recurso de vista previa no disponible',
    CreativeLibraryKey.castViewFront: 'Frente',
    CreativeLibraryKey.castViewBack: 'Espalda',
    CreativeLibraryKey.castViewLeft: 'Izquierda',
    CreativeLibraryKey.castViewRight: 'Derecha',
    CreativeLibraryKey.castExpressionNeutral: 'Neutral',
    CreativeLibraryKey.castExpressionSmile: 'Sonrisa',
    CreativeLibraryKey.castExpressionSurprised: 'Sorpresa',
    CreativeLibraryKey.castExpressionFocused: 'Concentrado',
  };

  static const Map<CreativeLibraryKey, String> ar = {
    CreativeLibraryKey.prefabTemplates: 'النماذج',
    CreativeLibraryKey.prefabHubDescription:
        'أنشئ مشروعًا بنقرة واحدة من غلاف جاهز أصلي، أو بدّل لعرض المرشحات والملصقات وأنماط الترجمة والانتقالات.',
    CreativeLibraryKey.prefabHubSearchHint: 'ابحث في النماذج أو الوسوم أو الفئات',
    CreativeLibraryKey.prefabUseTemplate: 'إنشاء باستخدام النموذج',
    CreativeLibraryKey.prefabLibrary: 'مكتبة الأصول',
    CreativeLibraryKey.prefabCurrentLane: 'الحالي: {lane}',
    CreativeLibraryKey.prefabWorkbenchSearchHint:
        'ابحث في المرشحات أو الملصقات أو أنماط الترجمة أو الانتقالات أو النماذج',
    CreativeLibraryKey.prefabApply: 'تطبيق على المشروع',
    CreativeLibraryKey.prefabAppliedCount: 'المطبّق: {count}',
    CreativeLibraryKey.prefabLaneAll: 'الكل',
    CreativeLibraryKey.prefabLaneFilters: 'المرشحات',
    CreativeLibraryKey.prefabLaneStickers: 'الملصقات',
    CreativeLibraryKey.prefabLaneCaptions: 'أنماط الترجمة',
    CreativeLibraryKey.prefabLaneTransitions: 'الانتقالات',
    CreativeLibraryKey.prefabLaneTemplates: 'النماذج',
    CreativeLibraryKey.prefabLaneLooks: 'مظاهر الشخصيات',
    CreativeLibraryKey.prefabLaneScenes: 'خلفيات المشاهد',
    CreativeLibraryKey.prefabLaneProps: 'ملصقات الأدوات',
    CreativeLibraryKey.prefabLaneAppVisual: 'مرئيات التطبيق',
    CreativeLibraryKey.prefabLaneLooksShort: 'الشخصيات',
    CreativeLibraryKey.prefabLaneScenesShort: 'المشاهد',
    CreativeLibraryKey.prefabLanePropsShort: 'الأدوات',
    CreativeLibraryKey.presetStatusError: 'خطأ',
    CreativeLibraryKey.presetStatusEmpty: 'قائمة فارغة',
    CreativeLibraryKey.presetStatusPreviewing: 'قيد المعاينة',
    CreativeLibraryKey.presetStatusApplied: 'مطبّق',
    CreativeLibraryKey.presetStatusReady: 'جاهز',
    CreativeLibraryKey.presetStatusSemantics: 'حالة {title}: {status}',
    CreativeLibraryKey.presetEmpty: 'لا توجد إعدادات مسبقة متاحة',
    CreativeLibraryKey.presetEmptyDetail:
        'لا تحتوي هذه الفئة على صور مصغرة للإعدادات المسبقة لعرضها',
    CreativeLibraryKey.presetCannotApply: 'تعذر التطبيق',
    CreativeLibraryKey.presetCannotApplyDetail: 'تعذر التطبيق: {detail}',
    CreativeLibraryKey.filterTitle: 'شبكة إعدادات المرشح المسبقة',
    CreativeLibraryKey.filterHonesty:
        'معاينة بعينات ألوان مرجعية (وليست وحدات بكسل مفكوكة)',
    CreativeLibraryKey.filterHover:
        'معاينة مقسمة: {label} (EV {ev} · التباين {contrast} · التشبع {saturation})',
    CreativeLibraryKey.filterNoClip:
        'لم يتم تحديد مقطع، لذا لا يمكن كتابة إعداد المرشح المسبق؛ لم يتغير المشروع',
    CreativeLibraryKey.filterOriginal: 'إعادة الأصل',
    CreativeLibraryKey.filterWarmFilm: 'فيلم دافئ',
    CreativeLibraryKey.filterCoolCinema: 'سينما باردة',
    CreativeLibraryKey.filterMonoHigh: 'أبيض وأسود عالي التباين',
    CreativeLibraryKey.filterSoftDaylight: 'ضوء نهار ناعم',
    CreativeLibraryKey.filterVintageLowkey: 'عتيق منخفض الإضاءة',
    CreativeLibraryKey.transitionTitle: 'شبكة الانتقالات المسبقة (9 أنواع معتمدة)',
    CreativeLibraryKey.transitionHonesty:
        'معاينة متحركة عند التمرير · انقر للكتابة على القطع المجاور',
    CreativeLibraryKey.transitionHover: 'معاينة: {label} (التقدم {percent}%)',
    CreativeLibraryKey.transitionNoClip:
        'لم يتم تحديد مقطع، لذا لا يمكن كتابة الانتقال؛ لم يتغير المشروع',
    CreativeLibraryKey.transitionNotAdmitted:
        'نوع الانتقال غير معتمد؛ لم يتغير المشروع',
    CreativeLibraryKey.transitionDissolve: 'ذوبان متقاطع',
    CreativeLibraryKey.transitionLumaWipe: 'مسح الإضاءة',
    CreativeLibraryKey.transitionPush: 'دفع',
    CreativeLibraryKey.transitionSlide: 'انزلاق',
    CreativeLibraryKey.transitionWipe: 'مسح خطي',
    CreativeLibraryKey.transitionDipToColor: 'تلاشٍ إلى الأسود',
    CreativeLibraryKey.transitionIrisWipe: 'مسح القزحية',
    CreativeLibraryKey.transitionClockWipe: 'مسح الساعة',
    CreativeLibraryKey.transitionZoom: 'تكبير',
    CreativeLibraryKey.captionTitle: 'شبكة أنماط الترجمة المتحركة',
    CreativeLibraryKey.captionHonesty:
        'معاينة النمط فقط؛ لا يتم دمج الترجمة الجانبية',
    CreativeLibraryKey.captionHover: 'معاينة النمط: {label} ({subtitle})',
    CreativeLibraryKey.captionKaraoke: 'كاريوكي',
    CreativeLibraryKey.captionKaraokeSubtitle: 'تمييز كلمة بكلمة',
    CreativeLibraryKey.captionBounce: 'تأكيد بالارتداد',
    CreativeLibraryKey.captionBounceSubtitle: 'تكبير الكلمة الحالية',
    CreativeLibraryKey.captionTypewriter: 'آلة كاتبة',
    CreativeLibraryKey.captionTypewriterSubtitle: 'ظهور حرفًا بحرف',
    CreativeLibraryKey.captionSampleExample: 'مثال',
    CreativeLibraryKey.captionSampleCaption: 'ترجمة',
    CreativeLibraryKey.captionSamplePreview: 'معاينة',
    CreativeLibraryKey.castHonesty:
        'عنصر نائب ثنائي الأبعاد أصلي؛ ليس glTF/NeRF ولا يدّعي I-061/V-026',
    CreativeLibraryKey.castViewSemantics: 'زاوية عرض {label}',
    CreativeLibraryKey.castExpressionSemantics: 'تعبير {label}',
    CreativeLibraryKey.castUnavailable: 'مورد المعاينة غير متاح',
    CreativeLibraryKey.castViewFront: 'أمام',
    CreativeLibraryKey.castViewBack: 'خلف',
    CreativeLibraryKey.castViewLeft: 'يسار',
    CreativeLibraryKey.castViewRight: 'يمين',
    CreativeLibraryKey.castExpressionNeutral: 'محايد',
    CreativeLibraryKey.castExpressionSmile: 'ابتسامة',
    CreativeLibraryKey.castExpressionSurprised: 'متفاجئ',
    CreativeLibraryKey.castExpressionFocused: 'مركّز',
  };
}
