/// Process-level shared locale store, scope, RTL host, and LTR media wrapper
/// for Creation Hub and Main Workbench. Web-safe.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'locale_accessibility_panel.dart';
import 'studio_platform_ux.dart';

class _SyncedControllerRecord {
  _SyncedControllerRecord(this.locale, this.forceRtlPreview);
  StudioUiLocale locale;
  bool forceRtlPreview;
}

final class WorkbenchLocaleStore extends ChangeNotifier {
  WorkbenchLocaleStore({StudioUiLocale initial = StudioUiLocale.zhHans})
    : _initial = initial,
      _locale = initial;

  static final WorkbenchLocaleStore shared = WorkbenchLocaleStore();
  static const WorkbenchCatalog _catalog = WorkbenchCatalog();
  static const DirectionPolicy _directionPolicy = DirectionPolicy();

  final StudioUiLocale _initial;
  StudioUiLocale _locale;
  bool _forceRtlPreview = false;
  bool _syncing = false;

  final Map<EditorLocaleA11yController, int> _refCounts =
      <EditorLocaleA11yController, int>{};
  final Map<EditorLocaleA11yController, VoidCallback> _listeners =
      <EditorLocaleA11yController, VoidCallback>{};
  final Expando<_SyncedControllerRecord> _syncedRecords =
      Expando<_SyncedControllerRecord>('workbenchLocaleSyncedRecord');

  StudioUiLocale get locale => _locale;
  bool get forceRtlPreview => _forceRtlPreview;

  TextDirection get chromeDirection =>
      _directionPolicy.chromeDirection(
            locale: _locale,
            forceRtlPreview: _forceRtlPreview,
          ) ==
          StudioTextDirection.rtl
      ? TextDirection.rtl
      : TextDirection.ltr;

  String t(String key, [Map<String, Object> args = const {}]) =>
      _catalog.message(key, locale: _locale, args: args);

  void selectLocale(StudioUiLocale next) {
    final changed = _locale != next || _forceRtlPreview;
    _locale = next;
    _forceRtlPreview = false;
    _pushToAttachedControllers();
    if (changed) {
      notifyListeners();
    }
  }

  void attach(EditorLocaleA11yController controller) {
    final existingCount = _refCounts[controller] ?? 0;
    _refCounts[controller] = existingCount + 1;
    if (existingCount > 0) {
      return;
    }

    final record = _syncedRecords[controller];
    var changed = false;
    if (record == null) {
      final hasLocaleHistory =
          controller.coordinator.announcer.history.any(
            (entry) => entry.kind == 'locale',
          ) ||
          controller.coordinator.forceRtlPreview;
      if (hasLocaleHistory) {
        final nextLocale = controller.locale;
        final nextRtl = controller.coordinator.forceRtlPreview;
        if (_locale != nextLocale || _forceRtlPreview != nextRtl) {
          _locale = nextLocale;
          _forceRtlPreview = nextRtl;
          changed = true;
        }
            _syncedRecords[controller] = _SyncedControllerRecord(_locale, _forceRtlPreview);
        _pushToAttachedControllers(except: controller);
      } else {
        _syncedRecords[controller] = _SyncedControllerRecord(_locale, _forceRtlPreview);
        _writeToController(controller, _locale, _forceRtlPreview);
      }
    } else {
      final controllerChangedWhileDetached =
          controller.locale != record.locale ||
          controller.coordinator.forceRtlPreview != record.forceRtlPreview;
      if (controllerChangedWhileDetached) {
        final nextLocale = controller.locale;
        final nextRtl = controller.coordinator.forceRtlPreview;
        if (_locale != nextLocale || _forceRtlPreview != nextRtl) {
          _locale = nextLocale;
          _forceRtlPreview = nextRtl;
          changed = true;
        }
            record
          ..locale = _locale
          ..forceRtlPreview = _forceRtlPreview;
        _pushToAttachedControllers(except: controller);
      } else {
        _writeToController(controller, _locale, _forceRtlPreview);
      }
    }

    void listener() => _onControllerChanged(controller);
    _listeners[controller] = listener;
    controller.addListener(listener);

    if (changed) {
      notifyListeners();
    }
  }

  void detach(EditorLocaleA11yController controller) {
    final existingCount = _refCounts[controller];
    if (existingCount == null) return;
    if (existingCount > 1) {
      _refCounts[controller] = existingCount - 1;
      return;
    }
    _refCounts.remove(controller);
    final listener = _listeners.remove(controller);
    if (listener != null) {
      controller.removeListener(listener);
    }
  }

  void _onControllerChanged(EditorLocaleA11yController controller) {
    if (_syncing) return;
    final record = _syncedRecords[controller];
    final nextLocale = controller.locale;
    final nextRtl = controller.coordinator.forceRtlPreview;
    if (record != null &&
        record.locale == nextLocale &&
        record.forceRtlPreview == nextRtl) {
      return;
    }
    final changed = _locale != nextLocale || _forceRtlPreview != nextRtl;
    _locale = nextLocale;
    _forceRtlPreview = nextRtl;
    if (record != null) {
      record
        ..locale = nextLocale
        ..forceRtlPreview = nextRtl;
    } else {
      _syncedRecords[controller] = _SyncedControllerRecord(nextLocale, nextRtl);
    }
    _pushToAttachedControllers(except: controller);
    if (changed) {
      notifyListeners();
    }
  }

  void _pushToAttachedControllers({EditorLocaleA11yController? except}) {
    for (final controller in List<EditorLocaleA11yController>.of(_refCounts.keys)) {
      if (identical(controller, except)) continue;
      _writeToController(controller, _locale, _forceRtlPreview);
    }
  }

  void _writeToController(
    EditorLocaleA11yController controller,
    StudioUiLocale targetLocale,
    bool targetForceRtl,
  ) {
    final record = _syncedRecords[controller];
    if (record != null) {
      record
        ..locale = targetLocale
        ..forceRtlPreview = targetForceRtl;
    } else {
      _syncedRecords[controller] = _SyncedControllerRecord(
        targetLocale,
        targetForceRtl,
      );
    }
    if (controller.locale == targetLocale &&
        controller.coordinator.forceRtlPreview == targetForceRtl) {
      return;
    }
    _syncing = true;
    try {
      if (controller.locale != targetLocale) {
        controller.selectLocale(targetLocale);
      }
      if (controller.coordinator.forceRtlPreview != targetForceRtl) {
        controller.setForceRtlPreview(targetForceRtl);
      }
    } finally {
      _syncing = false;
    }
  }

  @visibleForTesting
  void resetForTest() {
    for (final entry in List<MapEntry<EditorLocaleA11yController, VoidCallback>>.of(
      _listeners.entries,
    )) {
      entry.key.removeListener(entry.value);
    }
    _listeners.clear();
    _refCounts.clear();
    _locale = _initial;
    _forceRtlPreview = false;
    _syncing = false;
    notifyListeners();
  }
}

class WorkbenchLocaleScope extends InheritedNotifier<WorkbenchLocaleStore> {
  const WorkbenchLocaleScope({
    super.key,
    required WorkbenchLocaleStore store,
    required super.child,
  }) : super(notifier: store);

  static WorkbenchLocaleStore? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<WorkbenchLocaleScope>()
        ?.notifier;
  }
}

class WorkbenchLocaleHost extends StatelessWidget {
  const WorkbenchLocaleHost({
    super.key,
    required this.store,
    required this.builder,
  });

  final WorkbenchLocaleStore store;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return WorkbenchLocaleScope(
      store: store,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          return Directionality(
            textDirection: store.chromeDirection,
            child: Builder(builder: builder),
          );
        },
      ),
    );
  }
}

class WorkbenchLtrMedia extends StatelessWidget {
  const WorkbenchLtrMedia({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final direction =
        const DirectionPolicy().timelineTimeAxis == StudioTextDirection.ltr
        ? TextDirection.ltr
        : TextDirection.rtl;
    return Directionality(textDirection: direction, child: child);
  }
}

String workbenchTr(
  BuildContext context,
  String key, [
  Map<String, Object> args = const {},
]) {
  final store = WorkbenchLocaleScope.maybeOf(context);
  if (store != null) {
    return store.t(key, args);
  }
  return const WorkbenchCatalog().message(
    key,
    locale: StudioUiLocale.zhHans,
    args: args,
  );
}

String workbenchFeatureTitle(BuildContext context, StudioFeatureEntry entry) {
  final key = 'entry.${entry.name}';
  if (WorkbenchCatalog.tables[StudioUiLocale.en]!.containsKey(key)) {
    return workbenchTr(context, key);
  }
  return featureEntryTitle(entry);
}

String workbenchInspectorTabLabel(BuildContext context, String tab) {
  return switch (tab) {
    '基础' => workbenchTr(context, 'tab.basic'),
    '动效' => workbenchTr(context, 'tab.motion'),
    '调色' => workbenchTr(context, 'tab.color'),
    '混音' => workbenchTr(context, 'tab.audioMix'),
    '动态字幕' => workbenchTr(context, 'tab.captions'),
    '品牌' => workbenchTr(context, 'tab.brand'),
    _ => tab,
  };
}

/// Autonym labels displayed in the inline language picker regardless of
/// currently active locale.
const List<(StudioUiLocale, String)> kWorkbenchLocaleAutonyms = [
  (StudioUiLocale.en, 'English'),
  (StudioUiLocale.zhHans, '简体中文'),
  (StudioUiLocale.ja, '日本語'),
  (StudioUiLocale.es, 'Español'),
  (StudioUiLocale.ar, 'العربية'),
];

class WorkbenchLanguagePickerBar extends StatelessWidget {
  const WorkbenchLanguagePickerBar({
    super.key,
    required this.store,
    required this.onClose,
    required this.maxHeight,
    this.returnFocusNode,
  });

  final WorkbenchLocaleStore store;
  final VoidCallback onClose;
  final double maxHeight;
  final FocusNode? returnFocusNode;

  void _handleClose() {
    onClose();
    returnFocusNode?.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = store.locale;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _handleClose,
      },
      child: Focus(
        autofocus: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Container(
            key: const Key('workbench-language-picker'),
            width: double.infinity,
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              border: Border(
                top: BorderSide(color: colors.outlineVariant),
                bottom: BorderSide(color: colors.outlineVariant),
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          workbenchTr(context, 'language.label'),
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        child: IconButton(
                          key: const Key('workbench-language-close'),
                          tooltip: workbenchTr(context, 'common.close'),
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: _handleClose,
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final (locale, autonym) in kWorkbenchLocaleAutonyms)
                        Semantics(
                          button: true,
                          selected: active == locale,
                          label: autonym,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            child: ChoiceChip(
                              key: Key('workbench-language-option-${locale.bcp47}'),
                              selected: active == locale,
                              showCheckmark: false,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              label: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                child: Text(autonym),
                              ),
                              onSelected: (_) {
                                if (active != locale || store.forceRtlPreview) {
                                  store.selectLocale(locale);
                                }
                                _handleClose();
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    workbenchTr(context, 'language.sessionNote'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
