import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart' show ProxyMode;

/// Strongly typed 5-locale + Arabic RTL strings for Slice A52:
/// - `media_bin_panel.dart`
/// - `program_compositor_monitor.dart`
/// - `professional_keymaps.dart`
///
enum A52ProgramMonitorStatusKind {
  waiting('WAIT'),
  noNativeCompositor('NO_NATIVE'),
  audioEvalFailed('AUDIO_ERR'),
  rejected('REJECTED'),
  failed('FAILED');

  const A52ProgramMonitorStatusKind(this.code);
  final String code;
}

enum A52KeymapEditErrorKind {
  selectKey,
  reservedKey,
  unselectableCapturedKey,
  raw,
}

class A52KeymapEditError {
  const A52KeymapEditError._(this.kind, {this.token = ''});

  const A52KeymapEditError.selectKey()
      : this._(A52KeymapEditErrorKind.selectKey);

  const A52KeymapEditError.reservedKey(String keyLabel)
      : this._(A52KeymapEditErrorKind.reservedKey, token: keyLabel);

  const A52KeymapEditError.unselectableCapturedKey(String keyName)
      : this._(A52KeymapEditErrorKind.unselectableCapturedKey, token: keyName);

  const A52KeymapEditError.raw(String message)
      : this._(A52KeymapEditErrorKind.raw, token: message);

  final A52KeymapEditErrorKind kind;
  final String token;
}

enum A52KeymapImportErrorKind {
  cannotParseJson,
  reservedKeyForAction,
  raw,
}

class A52KeymapImportError {
  const A52KeymapImportError._(
    this.kind, {
    this.actionId = '',
    this.token = '',
  });

  const A52KeymapImportError.cannotParseJson()
      : this._(A52KeymapImportErrorKind.cannotParseJson);

  const A52KeymapImportError.reservedKeyForAction(
    String actionId,
    String keyLabel,
  ) : this._(
          A52KeymapImportErrorKind.reservedKeyForAction,
          actionId: actionId,
          token: keyLabel,
        );

  const A52KeymapImportError.raw(String message)
      : this._(A52KeymapImportErrorKind.raw, token: message);

  final A52KeymapImportErrorKind kind;
  final String actionId;
  final String token;
}

String _pick(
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

class A52MediaBinStrings {
  const A52MediaBinStrings(this.locale);
  final StudioUiLocale locale;

  String proxyLabel(ProxyMode mode) => switch (mode) {
    ProxyMode.original => _pick(
      locale,
      zh: '原片',
      en: 'Original',
      ja: 'オリジナル',
      es: 'Original',
      ar: 'الأصل',
    ),
    ProxyMode.half => _pick(
      locale,
      zh: '1/2 代理',
      en: '1/2 Proxy',
      ja: '1/2 プロキシ',
      es: 'Proxy 1/2',
      ar: 'وكيل 1/2',
    ),
    ProxyMode.quarter => _pick(
      locale,
      zh: '1/4 代理',
      en: '1/4 Proxy',
      ja: '1/4 プロキシ',
      es: 'Proxy 1/4',
      ar: 'وكيل 1/4',
    ),
  };

  String cacheCleanupTitle({required bool clearUnpinned}) => clearUnpinned
      ? _pick(
          locale,
          zh: '清空非 pin 媒体缓存',
          en: 'Clear unpinned media cache',
          ja: 'ピン留め以外のメディアキャッシュを消去',
          es: 'Limpiar caché multimedia no fijada',
          ar: 'مسح ذاكرة الوسائط غير المثبّتة',
        )
      : _pick(
          locale,
          zh: '按配额清理 LRU 媒体缓存',
          en: 'Prune LRU media cache by quota',
          ja: 'クォータに従い LRU メディアキャッシュを整理',
          es: 'Purgar caché multimedia LRU según cuota',
          ar: 'تقليم ذاكرة الوسائط LRU حسب الحصة',
        );

  String get collectExternalMediaTitle => _pick(
    locale,
    zh: '收纳工程素材',
    en: 'Collect project media',
    ja: 'プロジェクト素材を収集',
    es: 'Recopilar medios del proyecto',
    ar: 'تجميع وسائط المشروع',
  );
}

class A52ProgramMonitorStrings {
  const A52ProgramMonitorStrings(this.locale);
  final StudioUiLocale locale;

  String statusText(A52ProgramMonitorStatusKind? kind, {String? detail}) {
    final effective = kind ?? A52ProgramMonitorStatusKind.waiting;
    final raw = detail ?? '';
    return switch (effective) {
      A52ProgramMonitorStatusKind.waiting => _pick(
        locale,
        zh: '等待节目帧…',
        en: 'Waiting for program frame...',
        ja: 'プログラムフレームを待機中…',
        es: 'Esperando fotograma de programa...',
        ar: 'بانتظار إطار البرنامج...',
      ),
      A52ProgramMonitorStatusKind.noNativeCompositor => _pick(
        locale,
        zh: '节目合成器未接 native CPU 合成（真实媒体）。不以色块冒充节目帧。',
        en: 'Program compositor is not wired to native CPU composition (real media). Color blocks will not impersonate program frames.',
        ja: 'プログラムコンポジターは native CPU 合成（実メディア）に未接続です。色ブロックでプログラムフレームを偽装しません。',
        es: 'El compositor de programa no está conectado a composición CPU nativa (medios reales). No se simularán fotogramas con bloques de color.',
        ar: 'مركّب البرنامج غير متصل بتركيب CPU الأصلي (وسائط حقيقية). لن تُستخدم كتل لونية بدلاً من إطارات البرنامج.',
      ),
      A52ProgramMonitorStatusKind.audioEvalFailed => _pick(
        locale,
        zh: '节目帧已合成；节目声音求值失败：$raw',
        en: 'Program frame composed; program audio evaluation failed: $raw',
        ja: 'プログラムフレームは合成済みですが、プログラム音声の評価に失敗しました：$raw',
        es: 'Fotograma de programa compuesto; falló la evaluación de audio del programa: $raw',
        ar: 'تم تركيب إطار البرنامج؛ فشل تقييم صوت البرنامج: $raw',
      ),
      A52ProgramMonitorStatusKind.rejected => _pick(
        locale,
        zh: '节目合成拒绝：$raw（诚实失败，不是节目帧）',
        en: 'Program composition refused: $raw (honest failure, not a program frame)',
        ja: 'プログラム合成を拒否しました：$raw（誠実な失敗、プログラムフレームではありません）',
        es: 'Composición de programa rechazada: $raw (fallo honesto, no es un fotograma de programa)',
        ar: 'تم رفض تركيب البرنامج: $raw (فشل صريح وليس إطار برنامج)',
      ),
      A52ProgramMonitorStatusKind.failed => _pick(
        locale,
        zh: '节目合成失败：$raw',
        en: 'Program composition failed: $raw',
        ja: 'プログラム合成に失敗しました：$raw',
        es: 'Falló la composición de programa: $raw',
        ar: 'فشل تركيب البرنامج: $raw',
      ),
    };
  }
}

class A52KeymapsStrings {
  const A52KeymapsStrings(this.locale);
  final StudioUiLocale locale;

  static const List<String> builtInPresetIds = <String>[
    'defaultStudio',
    'jianyingStyle',
    'premiereStyle',
    'resolveStyle',
  ];

  String presetName(String presetId) => switch (presetId) {
    'defaultStudio' => _pick(
      locale,
      zh: 'Studio 默认',
      en: 'Studio Default',
      ja: 'Studio デフォルト',
      es: 'Predeterminado de Studio',
      ar: 'افتراضي Studio',
    ),
    'jianyingStyle' => _pick(
      locale,
      zh: '剪映风格',
      en: 'CapCut Style',
      ja: 'CapCut スタイル',
      es: 'Estilo CapCut',
      ar: 'نمط CapCut',
    ),
    'premiereStyle' => 'Premiere',
    'resolveStyle' => 'DaVinci Resolve',
    _ => presetId,
  };

  String reservedKeyReason(String label) => _pick(
    locale,
    zh: '$label 为系统/浏览器保留键，无法绑定',
    en: '$label is reserved by the OS/browser and cannot be bound',
    ja: '$label は OS / ブラウザ予約キーのため割り当てできません',
    es: '$label está reservada por el sistema/navegador y no se puede asignar',
    ar: 'المفتاح $label محجوز للنظام/المتصفح ولا يمكن تعيينه',
  );

  String get selectKeyError => _pick(
    locale,
    zh: '请选择键名',
    en: 'Please select a key name',
    ja: 'キー名を選択してください',
    es: 'Selecciona un nombre de tecla',
    ar: 'يرجى اختيار اسم مفتاح',
  );

  String keyUpdated(String actionId) => _pick(
    locale,
    zh: '快捷键已修改：$actionId',
    en: 'Shortcut updated: $actionId',
    ja: 'ショートカットを変更しました：$actionId',
    es: 'Atajo actualizado: $actionId',
    ar: 'تم تحديث الاختصار: $actionId',
  );

  String keyCleared(String actionId) => _pick(
    locale,
    zh: '快捷键已清除：$actionId',
    en: 'Shortcut cleared: $actionId',
    ja: 'ショートカットを解除しました：$actionId',
    es: 'Atajo borrado: $actionId',
    ar: 'تم مسح الاختصار: $actionId',
  );

  String keyRestored(String actionId) => _pick(
    locale,
    zh: '快捷键已恢复默认：$actionId',
    en: 'Shortcut restored to default: $actionId',
    ja: 'ショートカットを既定に戻しました：$actionId',
    es: 'Atajo restaurado al valor predeterminado: $actionId',
    ar: 'تمت استعادة الاختصار الافتراضي: $actionId',
  );

  String get allRestored => _pick(
    locale,
    zh: '快捷键已恢复全部默认',
    en: 'All shortcuts restored to defaults',
    ja: 'すべてのショートカットを既定に戻しました',
    es: 'Todos los atajos restaurados a valores predeterminados',
    ar: 'تمت استعادة جميع الاختصارات الافتراضية',
  );

  String presetSelected(String presetDisplayName) => _pick(
    locale,
    zh: '快捷键方案：$presetDisplayName',
    en: 'Keymap preset: $presetDisplayName',
    ja: 'キーマッププリセット：$presetDisplayName',
    es: 'Esquema de atajos: $presetDisplayName',
    ar: 'مجموعة الاختصارات: $presetDisplayName',
  );

  String get cannotParseJson => _pick(
    locale,
    zh: '无法解析快捷键 JSON',
    en: 'Unable to parse keymap JSON',
    ja: 'キーマップ JSON を解析できません',
    es: 'No se pudo analizar el JSON del esquema de atajos',
    ar: 'تعذّر تحليل JSON للاختصارات',
  );

  String presetImported(String name) => _pick(
    locale,
    zh: '快捷键方案已导入：$name',
    en: 'Keymap preset imported: $name',
    ja: 'キーマッププリセットをインポートしました：$name',
    es: 'Esquema de atajos importado: $name',
    ar: 'تم استيراد مجموعة الاختصارات: $name',
  );

  String importCompletedWithWarnings(List<String> warnings) => _pick(
    locale,
    zh: '快捷键导入完成，有提示：${warnings.join('；')}',
    en: 'Keymap imported with notices: ${warnings.join('; ')}',
    ja: 'キーマップをインポートしました（注意あり）：${warnings.join('；')}',
    es: 'Esquema importado con avisos: ${warnings.join('; ')}',
    ar: 'تم استيراد الاختصارات مع تنبيهات: ${warnings.join('؛ ')}',
  );

  String unselectableCapturedKey(String keyName) => _pick(
    locale,
    zh: '该按键不能在表单中选择：$keyName',
    en: 'This key cannot be selected in the form: $keyName',
    ja: 'このキーはフォームで選択できません：$keyName',
    es: 'Esta tecla no se puede seleccionar en el formulario: $keyName',
    ar: 'لا يمكن اختيار هذا المفتاح في النموذج: $keyName',
  );

  String formatEditError(A52KeymapEditError error) => switch (error.kind) {
    A52KeymapEditErrorKind.selectKey => selectKeyError,
    A52KeymapEditErrorKind.reservedKey => reservedKeyReason(error.token),
    A52KeymapEditErrorKind.unselectableCapturedKey =>
      unselectableCapturedKey(error.token),
    A52KeymapEditErrorKind.raw => error.token,
  };

  String formatImportError(A52KeymapImportError error) => switch (error.kind) {
    A52KeymapImportErrorKind.cannotParseJson => cannotParseJson,
    A52KeymapImportErrorKind.reservedKeyForAction => _pick(
      locale,
      zh: '${error.actionId}：${reservedKeyReason(error.token)}',
      en: '${error.actionId}: ${reservedKeyReason(error.token)}',
      ja: '${error.actionId}：${reservedKeyReason(error.token)}',
      es: '${error.actionId}: ${reservedKeyReason(error.token)}',
      ar: '${error.actionId}: ${reservedKeyReason(error.token)}',
    ),
    A52KeymapImportErrorKind.raw => error.token,
  };

  String get primaryModifierLabel => _pick(
    locale,
    zh: 'Primary（⌘/Ctrl）',
    en: 'Primary (⌘/Ctrl)',
    ja: 'Primary（⌘/Ctrl）',
    es: 'Primary (⌘/Ctrl)',
    ar: 'Primary (⌘/Ctrl)',
  );

  String get pressShortcutPrompt => _pick(
    locale,
    zh: '请按下快捷键…',
    en: 'Press a shortcut...',
    ja: 'ショートカットを押してください…',
    es: 'Pulsa un atajo...',
    ar: 'اضغط على اختصار...',
  );

  String get captureKey => _pick(
    locale,
    zh: '按键录入',
    en: 'Record Key',
    ja: 'キー入力',
    es: 'Grabar tecla',
    ar: 'تسجيل مفتاح',
  );

  String get apply => _pick(
    locale,
    zh: '应用',
    en: 'Apply',
    ja: '適用',
    es: 'Aplicar',
    ar: 'تطبيق',
  );

  String get clearBinding => _pick(
    locale,
    zh: '清除绑定',
    en: 'Clear Binding',
    ja: '割り当て解除',
    es: 'Borrar asignación',
    ar: 'مسح التعيين',
  );

  String get cancel => _pick(
    locale,
    zh: '取消',
    en: 'Cancel',
    ja: 'キャンセル',
    es: 'Cancelar',
    ar: 'إلغاء',
  );

  String conflictOccupiedBy(String owners) => _pick(
    locale,
    zh: '快捷键冲突：已被 $owners 占用',
    en: 'Shortcut conflict: already used by $owners',
    ja: 'ショートカット競合：$owners に使用されています',
    es: 'Conflicto de atajo: ya lo usa $owners',
    ar: 'تعارض اختصار: مستخدم بالفعل بواسطة $owners',
  );

  String get replaceClearOriginal => _pick(
    locale,
    zh: '替换（清除原动作绑定）',
    en: 'Replace (clear original binding)',
    ja: '置換（元の割り当てを解除）',
    es: 'Reemplazar (borrar asignación original)',
    ar: 'استبدال (مسح التعيين الأصلي)',
  );

  String get keymapPresetsTitle => _pick(
    locale,
    zh: '快捷键方案',
    en: 'Keymap Presets',
    ja: 'キーマッププリセット',
    es: 'Esquemas de atajos',
    ar: 'مجموعات الاختصارات',
  );

  String get customPreset => _pick(
    locale,
    zh: '自定义',
    en: 'Custom',
    ja: 'カスタム',
    es: 'Personalizado',
    ar: 'مخصّص',
  );

  String conflictCheck(int count) => _pick(
    locale,
    zh: '冲突检测：$count',
    en: 'Conflicts: $count',
    ja: '競合検出：$count',
    es: 'Conflictos: $count',
    ar: 'تعارضات: $count',
  );

  String get ignoredInvalidOverrides => _pick(
    locale,
    zh: '已忽略无效自定义绑定',
    en: 'Ignored invalid custom overrides',
    ja: '無効なカスタム割り当てを無視しました',
    es: 'Se ignoraron asignaciones personalizadas no válidas',
    ar: 'تم تجاهل التخصيصات غير الصالحة',
  );

  String get unconnectedActionHint => _pick(
    locale,
    zh: '未接通动作会明确提示，不冒充已执行；输入框保持防误触。原有未覆盖快捷键保留。',
    en: 'Unwired actions report clearly instead of pretending to run; text fields guard against misfires. Unoverridden shortcuts remain intact.',
    ja: '未接続アクションは実行済みと偽らず明示し、入力欄では誤爆を防止します。未上書きの既存ショートカットは保持されます。',
    es: 'Las acciones sin conectar se informan con claridad sin simular ejecución; los campos de texto evitan pulsaciones accidentales. Se conservan los atajos no sobrescritos.',
    ar: 'تُبلّغ الإجراءات غير المتصلة بوضوح دون ادّعاء التنفيذ؛ وتحمي حقول الإدخال من الضغط العرضي مع الإبقاء على الاختصارات غير المستبدلة.',
  );

  String get webBrowserInterceptHint => _pick(
    locale,
    zh: '浏览器可能优先拦截 Ctrl/⌘+W/T/N/L 等标签页快捷键。',
    en: 'Browsers may intercept tab shortcuts such as Ctrl/⌘+W/T/N/L first.',
    ja: 'ブラウザが Ctrl/⌘+W/T/N/L などのタブ操作を優先して横取りする場合があります。',
    es: 'El navegador puede interceptar primero atajos de pestaña como Ctrl/⌘+W/T/N/L.',
    ar: 'قد يعترض المتصفح أولاً اختصارات التبويبات مثل Ctrl/⌘+W/T/N/L.',
  );

  String get resetAllDefaults => _pick(
    locale,
    zh: '恢复全部默认',
    en: 'Reset All to Defaults',
    ja: 'すべて既定に戻す',
    es: 'Restablecer todos los predeterminados',
    ar: 'استعادة كل الافتراضيات',
  );

  String get unbound => _pick(
    locale,
    zh: '未绑定',
    en: 'Unbound',
    ja: '未割り当て',
    es: 'Sin asignar',
    ar: 'غير معيّن',
  );

  String get executorUnconnected => _pick(
    locale,
    zh: '未接入执行器',
    en: 'Executor not connected',
    ja: '実行器未接続',
    es: 'Ejecutor no conectado',
    ar: 'المنفّذ غير متصل',
  );

  String get edit => _pick(
    locale,
    zh: '修改',
    en: 'Edit',
    ja: '変更',
    es: 'Editar',
    ar: 'تعديل',
  );

  String get restoreDefault => _pick(
    locale,
    zh: '恢复默认',
    en: 'Restore Default',
    ja: '既定に戻す',
    es: 'Restaurar predeterminado',
    ar: 'استعادة الافتراضي',
  );

  String get exportJson => _pick(
    locale,
    zh: '导出 JSON',
    en: 'Export JSON',
    ja: 'JSON をエクスポート',
    es: 'Exportar JSON',
    ar: 'تصدير JSON',
  );

  String get copyJson => _pick(
    locale,
    zh: '复制 JSON',
    en: 'Copy JSON',
    ja: 'JSON をコピー',
    es: 'Copiar JSON',
    ar: 'نسخ JSON',
  );

  String get importJsonLabel => _pick(
    locale,
    zh: '导入 JSON',
    en: 'Import JSON',
    ja: 'JSON をインポート',
    es: 'Importar JSON',
    ar: 'استيراد JSON',
  );

  String get validateAndImport => _pick(
    locale,
    zh: '校验并导入',
    en: 'Validate & Import',
    ja: '検証してインポート',
    es: 'Validar e importar',
    ar: 'تحقّق واستيراد',
  );

  String get close => _pick(
    locale,
    zh: '关闭',
    en: 'Close',
    ja: '閉じる',
    es: 'Cerrar',
    ar: 'إغلاق',
  );
}
