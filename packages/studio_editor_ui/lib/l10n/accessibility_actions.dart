import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// DEV I-055 LocaleBundle, semantics, and accessibility actions.
/// This is not a pixel widget API, not VoiceOver/TalkBack, and not a
/// real-device qualification.
const translatedFragmentConcat = 'TRANSLATED_FRAGMENT_CONCAT';
const autoTranslateForbidden = 'AUTO_TRANSLATE_FORBIDDEN';
const dragOnlyAction = 'DRAG_ONLY_ACTION';
const keyActionTruncated = 'KEY_ACTION_TRUNCATED';
const factLocalizationMutation = 'FACT_LOCALIZATION_MUTATION';
const fontGlyphMissing = 'FONT_GLYPH_MISSING';
const unknownMessageKey = 'UNKNOWN_MESSAGE_KEY';

const localeEn = 'en';
const localeZhHans = 'zh-Hans';
const localeArRtlFixture = 'ar';

const firstCopySet = [localeEn, localeZhHans];

enum EditorActionKind {
  split,
  trim,
  save,
  export,
  select,
  jumpIn,
  setIn,
  setOut,
  nudgeFrame,
  nudgeSample,
  toggleTrackLock,
  moveLayerUp,
  moveLayerDown,
  numericTransform,
  trimEdge,
  confirm,
  cancel,
}

enum ActionInput { keyboard, list, pointerDrag }

enum SemanticRole { clip, layer, command, confirm, cancel, field, status }

const keyActions = <EditorActionKind>[
  EditorActionKind.split,
  EditorActionKind.trim,
  EditorActionKind.save,
  EditorActionKind.export,
];

const officialFocusOrder = <String>[
  'select',
  'split',
  'trim',
  'save',
  'export',
  'confirm',
  'cancel',
];

const _catalog = <String, Map<String, String>>{
  localeEn: {
    'action.split': 'Split',
    'action.trim': 'Trim',
    'action.save': 'Save',
    'action.export': 'Export',
    'action.confirm': 'Confirm',
    'action.cancel': 'Cancel',
    'action.select': 'Select',
    'action.jumpIn': 'Jump in',
    'action.setIn': 'Set in {time}',
    'action.setOut': 'Set out {time}',
    'action.nudgeFrame': 'Nudge one frame',
    'action.toggleTrackLock': 'Toggle track lock',
    'action.moveLayerUp': 'Move layer up',
    'action.numericTransform': 'Transform {axis} {value}',
    'action.nudgeSample': 'Nudge one audio sample',
    'action.moveLayerDown': 'Move layer down',
    'action.trimEdge': 'Trim edge',
    'workbench.error': 'Error {code}',
  },
  localeZhHans: {
    'action.split': '分割',
    'action.trim': '修剪',
    'action.save': '保存',
    'action.export': '导出',
    'action.confirm': '确认',
    'action.cancel': '取消',
    'action.select': '选择',
    'action.jumpIn': '跳到入点',
    'action.setIn': '设置入点 {time}',
    'action.setOut': '设置出点 {time}',
    'action.nudgeFrame': '前移或后移一帧',
    'action.toggleTrackLock': '切换轨道锁定',
    'action.moveLayerUp': '上移图层',
    'action.numericTransform': '变换 {axis} {value}',
    'action.nudgeSample': '前移或后移一个音频样本',
    'action.moveLayerDown': '下移图层',
    'action.trimEdge': '修边',
    'workbench.error': '错误 {code}',
  },
  // RTL fixture only. Not a marketed language pack.
  localeArRtlFixture: {
    'action.split': 'تقسيم',
    'action.trim': 'قص',
    'action.save': 'حفظ',
    'action.export': 'تصدير',
    'action.confirm': 'تأكيد',
    'action.cancel': 'إلغاء',
    'action.select': 'تحديد',
    'action.jumpIn': 'الانتقال إلى نقطة الدخول',
    'action.setIn': 'تعيين الدخول {time}',
    'action.setOut': 'تعيين الخروج {time}',
    'action.nudgeFrame': 'تحريك إطار واحد',
    'action.toggleTrackLock': 'قفل المسار',
    'action.moveLayerUp': 'تحريك الطبقة لأعلى',
    'action.numericTransform': 'تحويل {axis} {value}',
    'action.nudgeSample': 'تحريك عينة صوت واحدة',
    'action.moveLayerDown': 'تحريك الطبقة لأسفل',
    'action.trimEdge': 'قص الحافة',
    'workbench.error': 'خطأ {code}',
  },
};

final class LocaleBundle {
  LocaleBundle({this.uiLocale = localeEn, this.captionLocale});

  final String uiLocale;
  final String? captionLocale;
  bool get autoTranslated => false;
  bool get marketedLanguageAdvertised =>
      uiLocale != localeEn && uiLocale != localeZhHans;

  String message(
    String messageKey, {
    Map<String, String> args = const {},
    String? locale,
    bool concatTranslatedFragments = false,
    bool autoTranslate = false,
  }) {
    if (concatTranslatedFragments) {
      throw const StudioException(translatedFragmentConcat, 'messageKey');
    }
    if (autoTranslate) {
      throw const StudioException(autoTranslateForbidden, 'messageKey');
    }
    final loc = locale ?? uiLocale;
    final table = _catalog[loc];
    if (table == null || !table.containsKey(messageKey)) {
      throw StudioException(unknownMessageKey, messageKey);
    }
    var text = table[messageKey]!;
    for (final entry in args.entries) {
      text = text.replaceAll('{${entry.key}}', entry.value);
    }
    if (text.contains(RegExp(r'\{[A-Za-z]+\}'))) {
      throw StudioException('PARAMETER_RANGE', messageKey);
    }
    return text;
  }

  /// Formats a display label. The source Q time / fact must stay unchanged.
  String formatInstant({required int sourceMicros, required String locale}) {
    if (sourceMicros < 0) {
      throw const StudioException('PARAMETER_RANGE', 'sourceMicros');
    }
    // Display-only. Callers must keep [sourceMicros] as the fact.
    return message(
      'action.setIn',
      args: {'time': sourceMicros.toString()},
      locale: locale,
    );
  }

  void assertFactUnchanged({
    required int originalMicros,
    required int localizedAsFact,
  }) {
    if (originalMicros != localizedAsFact) {
      throw const StudioException(factLocalizationMutation, 'sourceMicros');
    }
  }

  bool get captionLocaleIsUiLocale =>
      captionLocale != null && captionLocale == uiLocale;
}

final class FontResolution {
  FontResolution({
    required this.script,
    required this.face,
    required this.usedFallback,
  });

  final String script, face;
  final bool usedFallback;
}

final class FontResolver {
  FontResolver({
    this.availableScripts = const {'Latn', 'Hans', 'Arab', 'Zyyy'},
  });

  final Set<String> availableScripts;

  String scriptFor(String sample) {
    if (sample.contains(RegExp(r'[\u0600-\u06FF]'))) return 'Arab';
    if (sample.contains(RegExp(r'[\u4E00-\u9FFF]'))) return 'Hans';
    if (sample.contains(RegExp(r'[\uAC00-\uD7AF]'))) return 'Hang';
    if (sample.contains(RegExp(r'[\u{1F300}-\u{1FAFF}]', unicode: true))) {
      return 'Zsym';
    }
    return 'Latn';
  }

  FontResolution resolve(String sample) {
    final script = scriptFor(sample);
    if (availableScripts.contains(script) ||
        (script == 'Zsym' && availableScripts.contains('Zyyy'))) {
      return FontResolution(
        script: script,
        face: 'primary:$script',
        usedFallback: false,
      );
    }
    if (availableScripts.contains('Latn') && script != 'Latn') {
      return FontResolution(
        script: script,
        face: 'fallback:Latn',
        usedFallback: true,
      );
    }
    throw StudioException(fontGlyphMissing, script);
  }
}

final class SemanticNode {
  SemanticNode({
    required this.id,
    required this.role,
    required this.labelKey,
    this.valueText = '',
    this.enabled = true,
    this.actions = const [],
    this.track = 0,
    this.order = 0,
    this.ptsMicros = 0,
    this.errorCode,
    this.errorMessageKey,
    this.colorOnlyError = false,
  }) {
    requireId(id);
  }

  final String id, labelKey, valueText;
  final SemanticRole role;
  final bool enabled;
  final List<EditorActionKind> actions;
  final int track, order, ptsMicros;
  final String? errorCode, errorMessageKey;
  final bool colorOnlyError;

  bool get hasErrorText =>
      (errorCode != null && errorCode!.isNotEmpty) ||
      (errorMessageKey != null && errorMessageKey!.isNotEmpty) ||
      valueText.isNotEmpty;
}

final class TimelineListAlternative {
  TimelineListAlternative(List<SemanticNode> clips)
    : clips = List.unmodifiable(
        [...clips]..sort((a, b) {
          final track = a.track.compareTo(b.track);
          if (track != 0) return track;
          final order = a.order.compareTo(b.order);
          if (order != 0) return order;
          return a.ptsMicros.compareTo(b.ptsMicros);
        }),
      );

  final List<SemanticNode> clips;
}

final class AccessibilityActionMap {
  AccessibilityActionMap({
    Set<EditorActionKind>? keyboard,
    Set<EditorActionKind>? list,
    Set<EditorActionKind>? pointerDrag,
  }) : keyboard = Set.unmodifiable(keyboard ?? keyActions.toSet()),
       list = Set.unmodifiable(list ?? keyActions.toSet()),
       pointerDrag = Set.unmodifiable(pointerDrag ?? const {});

  final Set<EditorActionKind> keyboard, list, pointerDrag;
  final List<EditorActionKind> invoked = [];

  void invoke(EditorActionKind action, {required ActionInput input}) {
    final allowed = switch (input) {
      ActionInput.keyboard => keyboard,
      ActionInput.list => list,
      ActionInput.pointerDrag => pointerDrag,
    };
    if (keyActions.contains(action) &&
        (!keyboard.contains(action) || !list.contains(action))) {
      throw StudioException(dragOnlyAction, action.name);
    }
    if (!allowed.contains(action)) {
      if (input == ActionInput.pointerDrag && keyActions.contains(action)) {
        throw StudioException(dragOnlyAction, action.name);
      }
      throw StudioException('UNSUPPORTED_EDIT_TECHNIQUE', action.name);
    }
    invoked.add(action);
  }

  bool keyboardReachable(EditorActionKind action) => keyboard.contains(action);
}

final class KeyboardFocusSession {
  KeyboardFocusSession({required this.originId, List<String>? order})
    : order = List.unmodifiable(order ?? officialFocusOrder) {
    requireId(originId);
    if (!this.order.contains(originId)) {
      throw StudioException('INVALID_ID', originId);
    }
    currentId = originId;
  }

  final String originId;
  final List<String> order;
  late String currentId;
  bool didStealFocus = false;

  void tab({bool reverse = false}) {
    final i = order.indexOf(currentId);
    final next = reverse
        ? (i - 1 + order.length) % order.length
        : (i + 1) % order.length;
    currentId = order[next];
  }

  void complete() => currentId = originId;

  void cancel() => currentId = originId;

  void lateAiResult({required bool stealFocus}) {
    if (stealFocus) {
      didStealFocus = true;
      throw const StudioException(lateResultStoleFocus, 'lateAi');
    }
  }
}

final class ActionAuditRow {
  ActionAuditRow({
    required this.locale,
    required this.action,
    required this.label,
    required this.truncated,
    required this.keyboardReachable,
    required this.rtl,
    required this.fitsAt200,
  });

  final String locale, label;
  final EditorActionKind action;
  final bool truncated, keyboardReachable, rtl, fitsAt200;
}

final class AccessibilityAuditTable {
  AccessibilityAuditTable(this.rows);

  final List<ActionAuditRow> rows;
  bool get realDeviceScreenReaderClaimed => false;
  bool get marketedLanguageQualityClaimed => false;
  bool get osAssistiveDeviceClaimed => false;
}

final class AccessibilityAuditor {
  const AccessibilityAuditor();

  static const actionSlotWidth = 160.0;

  /// Fixture typographic width: CJK and Arabic letters count as 14px,
  /// Latin as 8px, at 100% scale. This is not a real text shaper.
  static double labelWidth(String label, {double typeScale = 1}) {
    var width = 0.0;
    for (final rune in label.runes) {
      final cjkOrRtl =
          (rune >= 0x4E00 && rune <= 0x9FFF) ||
          (rune >= 0x0600 && rune <= 0x06FF) ||
          (rune >= 0xAC00 && rune <= 0xD7AF);
      width += cjkOrRtl ? 14.0 : 8.0;
    }
    return width * typeScale;
  }

  AccessibilityAuditTable audit({
    required LocaleBundle bundle,
    required AccessibilityActionMap actions,
    required List<String> locales,
    double typeScale = maxTypeScale,
    double slotWidth = actionSlotWidth,
    double actionSurfaceWidth = 320,
  }) {
    const visual = WorkbenchVisualAuditor();
    visual.audit(
      officialCommandWorkbenchChrome(reducedMotion: true),
      reducedMotion: true,
      typeScale: typeScale,
      actionSurfaceWidth: actionSurfaceWidth,
    );
    final rows = <ActionAuditRow>[];
    for (final locale in locales) {
      final rtl = locale == localeArRtlFixture;
      for (final action in keyActions) {
        final label = bundle.message('action.${action.name}', locale: locale);
        final truncated = labelWidth(label, typeScale: typeScale) > slotWidth;
        if (truncated) {
          throw StudioException(keyActionTruncated, '$locale:${action.name}');
        }
        if (!actions.keyboardReachable(action)) {
          throw StudioException(dragOnlyAction, action.name);
        }
        rows.add(
          ActionAuditRow(
            locale: locale,
            action: action,
            label: label,
            truncated: false,
            keyboardReachable: true,
            rtl: rtl,
            fitsAt200: typeScale >= maxTypeScale,
          ),
        );
      }
    }
    return AccessibilityAuditTable(rows);
  }
}
