/// Five-locale message catalog with English fallback, ICU-like
/// placeholders, and a raw-key leakage guard. This is not a marketed
/// language pack and is not an I-055 qualification.
library;

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'format.dart';
import 'locale.dart';

final class MessageCatalog {
  const MessageCatalog({this.format = const LocaleFormat()});

  final LocaleFormat format;

  static const Map<StudioUiLocale, Map<String, String>> tables = {
    StudioUiLocale.en: {
    'badge.honesty': 'code-layer i18n/a11y / I-055 remains planned',
    'panel.title': 'Language and accessibility',
    'panel.subtitle': 'Locale, RTL, contrast, motion, and keyboard shortcuts',
    'locale.en': 'English',
    'locale.zhHans': 'Simplified Chinese',
    'locale.ja': 'Japanese',
    'locale.es': 'Spanish',
    'locale.ar': 'Arabic',
    'rtl.indicatorOn': 'Right-to-left layout is on',
    'rtl.indicatorOff': 'Left-to-right layout is on',
    'rtl.previewToggle': 'Preview RTL chrome',
    'a11y.highContrast': 'High contrast',
    'a11y.reduceMotion': 'Reduce motion',
    'a11y.textScale': 'Text scale {value, number}',
    'transport.play': 'Play',
    'transport.pause': 'Pause',
    'status.playing': 'Playback started',
    'status.paused': 'Playback paused',
    'status.exportStarted': 'Export started',
    'status.exportDone': 'Export finished',
    'status.error': 'Error {code}',
    'edit.undo': 'Undo',
    'edit.redo': 'Redo',
    'edit.split': 'Split',
    'edit.trim': 'Trim',
    'edit.save': 'Save',
    'edit.export': 'Export',
    'shortcut.playPause': 'Play or pause (Space)',
    'shortcut.undo': 'Undo (Ctrl+Z)',
    'shortcut.redo': 'Redo (Ctrl+Shift+Z)',
    'shortcut.focusPanels': 'Move focus to panels (F6)',
    'shortcut.switchLocale': 'Cycle locale (Ctrl+Shift+L)',
    'shortcut.toggleContrast': 'Toggle high contrast (Ctrl+Shift+H)',
    'shortcut.cheatsheet': 'Keyboard shortcuts',
    'timeline.playhead': 'Playhead {position, duration}',
    'announce.localeChanged': 'Language changed to {locale}',
    },
    StudioUiLocale.zhHans: {
    'badge.honesty': '代码层国际化/无障碍 / I-055 仍为 planned',
    'panel.title': '语言与无障碍',
    'panel.subtitle': '语言、RTL、对比度、动效与键盘快捷键',
    'locale.en': '英语',
    'locale.zhHans': '简体中文',
    'locale.ja': '日语',
    'locale.es': '西班牙语',
    'locale.ar': '阿拉伯语',
    'rtl.indicatorOn': '已开启从右到左布局',
    'rtl.indicatorOff': '当前为从左到右布局',
    'rtl.previewToggle': '预览 RTL 界面',
    'a11y.highContrast': '高对比度',
    'a11y.reduceMotion': '减少动效',
    'a11y.textScale': '文字缩放 {value, number}',
    'transport.play': '播放',
    'transport.pause': '暂停',
    'status.playing': '已开始播放',
    'status.paused': '已暂停播放',
    'status.exportStarted': '已开始导出',
    'status.exportDone': '导出已完成',
    'status.error': '错误 {code}',
    'edit.undo': '撤销',
    'edit.redo': '重做',
    'edit.split': '分割',
    'edit.trim': '修剪',
    'edit.save': '保存',
    'edit.export': '导出',
    'shortcut.playPause': '播放或暂停（空格）',
    'shortcut.undo': '撤销（Ctrl+Z）',
    'shortcut.redo': '重做（Ctrl+Shift+Z）',
    'shortcut.focusPanels': '将焦点移到面板（F6）',
    'shortcut.switchLocale': '切换语言（Ctrl+Shift+L）',
    'shortcut.toggleContrast': '切换高对比度（Ctrl+Shift+H）',
    'shortcut.cheatsheet': '键盘快捷键',
    'timeline.playhead': '播放头 {position, duration}',
    'announce.localeChanged': '语言已切换为 {locale}',
    },
    StudioUiLocale.ja: {
    'badge.honesty': 'コード層の国際化/アクセシビリティ / I-055 は planned のままです',
    'panel.title': '言語とアクセシビリティ',
    'panel.subtitle': 'ロケール、RTL、コントラスト、モーション、キーボードショートカット',
    'locale.en': '英語',
    'locale.zhHans': '簡体字中国語',
    'locale.ja': '日本語',
    'locale.es': 'スペイン語',
    'locale.ar': 'アラビア語',
    'rtl.indicatorOn': '右から左のレイアウトがオンです',
    'rtl.indicatorOff': '左から右のレイアウトがオンです',
    'rtl.previewToggle': 'RTL クロムをプレビュー',
    'a11y.highContrast': 'ハイコントラスト',
    'a11y.reduceMotion': '動きを減らす',
    'a11y.textScale': '文字サイズ {value, number}',
    'transport.play': '再生',
    'transport.pause': '一時停止',
    'status.playing': '再生を開始しました',
    'status.paused': '再生を一時停止しました',
    'status.exportStarted': '書き出しを開始しました',
    'status.exportDone': '書き出しが完了しました',
    'status.error': 'エラー {code}',
    'edit.undo': '元に戻す',
    'edit.redo': 'やり直す',
    'edit.split': '分割',
    'edit.trim': 'トリム',
    'edit.save': '保存',
    'edit.export': '書き出し',
    'shortcut.playPause': '再生または一時停止（Space）',
    'shortcut.undo': '元に戻す（Ctrl+Z）',
    'shortcut.redo': 'やり直す（Ctrl+Shift+Z）',
    'shortcut.focusPanels': 'パネルにフォーカスを移動（F6）',
    'shortcut.switchLocale': 'ロケールを切り替え（Ctrl+Shift+L）',
    'shortcut.toggleContrast': 'ハイコントラストを切り替え（Ctrl+Shift+H）',
    'shortcut.cheatsheet': 'キーボードショートカット',
    'timeline.playhead': '再生ヘッド {position, duration}',
    'announce.localeChanged': '言語を {locale} に変更しました',
    },
    StudioUiLocale.es: {
    'badge.honesty': 'i18n/a11y en capa de código / I-055 sigue planned',
    'panel.title': 'Idioma y accesibilidad',
    'panel.subtitle': 'Configuración regional, RTL, contraste, movimiento y atajos',
    'locale.en': 'Inglés',
    'locale.zhHans': 'Chino simplificado',
    'locale.ja': 'Japonés',
    'locale.es': 'Español',
    'locale.ar': 'Árabe',
    'rtl.indicatorOn': 'El diseño de derecha a izquierda está activo',
    'rtl.indicatorOff': 'El diseño de izquierda a derecha está activo',
    'rtl.previewToggle': 'Vista previa de la interfaz RTL',
    'a11y.highContrast': 'Alto contraste',
    'a11y.reduceMotion': 'Reducir movimiento',
    'a11y.textScale': 'Escala de texto {value, number}',
    'transport.play': 'Reproducir',
    'transport.pause': 'Pausar',
    'status.playing': 'Reproducción iniciada',
    'status.paused': 'Reproducción en pausa',
    'status.exportStarted': 'Exportación iniciada',
    'status.exportDone': 'Exportación finalizada',
    'status.error': 'Error {code}',
    'edit.undo': 'Deshacer',
    'edit.redo': 'Rehacer',
    'edit.split': 'Dividir',
    'edit.trim': 'Recortar',
    'edit.save': 'Guardar',
    'edit.export': 'Exportar',
    'shortcut.playPause': 'Reproducir o pausar (Espacio)',
    'shortcut.undo': 'Deshacer (Ctrl+Z)',
    'shortcut.redo': 'Rehacer (Ctrl+Shift+Z)',
    'shortcut.focusPanels': 'Mover el foco a los paneles (F6)',
    'shortcut.switchLocale': 'Cambiar idioma (Ctrl+Shift+L)',
    'shortcut.toggleContrast': 'Alternar alto contraste (Ctrl+Shift+H)',
    'shortcut.cheatsheet': 'Atajos de teclado',
    'timeline.playhead': 'Cabezal {position, duration}',
    'announce.localeChanged': 'Idioma cambiado a {locale}',
    },
    StudioUiLocale.ar: {
    'badge.honesty': 'طبقة شيفرة للتدويل وإمكانية الوصول / I-055 ما تزال planned',
    'panel.title': 'اللغة وإمكانية الوصول',
    'panel.subtitle': 'اللغة والاتجاه والتباين والحركة واختصارات لوحة المفاتيح',
    'locale.en': 'الإنجليزية',
    'locale.zhHans': 'الصينية المبسطة',
    'locale.ja': 'اليابانية',
    'locale.es': 'الإسبانية',
    'locale.ar': 'العربية',
    'rtl.indicatorOn': 'تخطيط من اليمين إلى اليسار مفعّل',
    'rtl.indicatorOff': 'تخطيط من اليسار إلى اليمين مفعّل',
    'rtl.previewToggle': 'معاينة واجهة من اليمين إلى اليسار',
    'a11y.highContrast': 'تباين عالٍ',
    'a11y.reduceMotion': 'تقليل الحركة',
    'a11y.textScale': 'حجم النص {value, number}',
    'transport.play': 'تشغيل',
    'transport.pause': 'إيقاف مؤقت',
    'status.playing': 'بدأ التشغيل',
    'status.paused': 'تم إيقاف التشغيل مؤقتاً',
    'status.exportStarted': 'بدأ التصدير',
    'status.exportDone': 'اكتمل التصدير',
    'status.error': 'خطأ {code}',
    'edit.undo': 'تراجع',
    'edit.redo': 'إعادة',
    'edit.split': 'تقسيم',
    'edit.trim': 'قص',
    'edit.save': 'حفظ',
    'edit.export': 'تصدير',
    'shortcut.playPause': 'تشغيل أو إيقاف مؤقت (مسطرة المسافة)',
    'shortcut.undo': 'تراجع (Ctrl+Z)',
    'shortcut.redo': 'إعادة (Ctrl+Shift+Z)',
    'shortcut.focusPanels': 'نقل التركيز إلى اللوحات (F6)',
    'shortcut.switchLocale': 'تبديل اللغة (Ctrl+Shift+L)',
    'shortcut.toggleContrast': 'تبديل التباين العالي (Ctrl+Shift+H)',
    'shortcut.cheatsheet': 'اختصارات لوحة المفاتيح',
    'timeline.playhead': 'رأس التشغيل {position, duration}',
    'announce.localeChanged': 'تم تغيير اللغة إلى {locale}',
    },
  };

  static final _placeholder = RegExp(
    r'\{([A-Za-z_][A-Za-z0-9_]*)(?:,\s*(number|duration))?\}',
  );

  Set<String> get englishKeys => tables[StudioUiLocale.en]!.keys.toSet();

  /// True when every locale has exactly the English key set.
  bool get hasKeyParity {
    final expected = englishKeys;
    return StudioUiLocale.values.every(
      (locale) => tables[locale]!.keys.toSet().containsAll(expected) &&
          tables[locale]!.keys.toSet().difference(expected).isEmpty,
    );
  }

  String message(
    String key, {
    StudioUiLocale locale = StudioUiLocale.en,
    Map<String, Object> args = const {},
  }) {
    final table = tables[locale] ?? const {};
    final english = tables[StudioUiLocale.en]!;
    final template = table[key] ?? english[key];
    if (template == null) {
      throw StudioException(messageKeyMissing, key);
    }
    final rendered = _substitute(template, args, locale);
    if (rendered == key || rendered.startsWith('$key ')) {
      throw StudioException(rawKeyLeakage, key);
    }
    return rendered;
  }

  String _substitute(
    String template,
    Map<String, Object> args,
    StudioUiLocale locale,
  ) {
    return template.replaceAllMapped(_placeholder, (match) {
      final name = match[1]!;
      final style = match[2];
      if (!args.containsKey(name)) {
        throw StudioException(messageArgumentMissing, name);
      }
      final value = args[name]!;
      if (style == 'number') {
        final number = value is num ? value : num.parse('$value');
        final fraction = number is int ? 0 : 1;
        return format.formatNumber(number, locale, fractionDigits: fraction);
      }
      if (style == 'duration') {
        final millis = value is int ? value : int.parse('$value');
        return format.formatDuration(millis, locale);
      }
      return '$value';
    });
  }
}
