/// In-memory creation-hub drafts with searchable CRUD.
/// This library does not import dart:io and can be used by Linux and Web.
library;

import 'package:flutter/widgets.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/composer_drafts_pairing_desktop_4panels_i18n.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

enum CreationDraftKind {
  video,
  image,
  aiScript,
  marketing,
  display,
  story,
  script,
  template,
}

CreationDraftKind draftKindForScene(StudioFeatureEntry entry) =>
    switch (entry) {
      StudioFeatureEntry.sceneMarketing => CreationDraftKind.marketing,
      StudioFeatureEntry.sceneDisplay => CreationDraftKind.display,
      StudioFeatureEntry.sceneStory => CreationDraftKind.story,
      StudioFeatureEntry.sceneScript => CreationDraftKind.script,
      StudioFeatureEntry.imageEditErase ||
      StudioFeatureEntry.toolErase => CreationDraftKind.image,
      StudioFeatureEntry.aiScriptToFilm => CreationDraftKind.aiScript,
      StudioFeatureEntry.toolTemplates => CreationDraftKind.template,
      _ => CreationDraftKind.video,
    };

String draftKindLabel(
  CreationDraftKind kind, {
  StudioUiLocale locale = StudioUiLocale.zhHans,
}) => ComposerDraftsPairingDesktop4PanelsI18n(
  locale,
).draftKindLabelByName(kind.name);

final class CreationDraft {
  const CreationDraft({
    required this.id,
    required this.title,
    required this.kind,
    required this.updatedAt,
    this.prefabId,
    this.prefabLabel,
    this.project = const {},
  });

  final String id;
  final String title;
  final CreationDraftKind kind;
  final DateTime updatedAt;
  final String? prefabId;
  final String? prefabLabel;
  final Map<String, dynamic> project;

  CreationDraft copyWith({
    String? title,
    CreationDraftKind? kind,
    DateTime? updatedAt,
    String? prefabId,
    String? prefabLabel,
    Map<String, dynamic>? project,
  }) => CreationDraft(
    id: id,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    updatedAt: updatedAt ?? this.updatedAt,
    prefabId: prefabId ?? this.prefabId,
    prefabLabel: prefabLabel ?? this.prefabLabel,
    project: project ?? this.project,
  );
}

enum CreationHubSection { home, drafts, templates, settings }

/// Real in-memory draft CRUD used by the creation hub and workbench title.
final class CreationDraftsController extends ChangeNotifier {
  CreationDraftsController({
    List<CreationDraft>? seed,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _drafts = List.of(
      seed ??
          [
            CreationDraft(
              id: 'draft-demo-1',
              title: ComposerDraftsPairingDesktop4PanelsI18n.zhHans.draftSeedTitle1(),
              kind: CreationDraftKind.marketing,
              updatedAt: _clock().subtract(const Duration(hours: 2)),
            ),
            CreationDraft(
              id: 'draft-demo-2',
              title: ComposerDraftsPairingDesktop4PanelsI18n.zhHans.draftSeedTitle2(),
              kind: CreationDraftKind.story,
              updatedAt: _clock().subtract(const Duration(days: 1)),
            ),
          ],
    );
  }

  final DateTime Function() _clock;
  late List<CreationDraft> _drafts;
  String query = '';
  CreationDraftKind? kindFilter;
  String? openDraftId;
  CreationHubSection section = CreationHubSection.home;
  int _seq = 100;
  bool scenesExpanded = true;

  List<CreationDraft> get drafts => List.unmodifiable(_drafts);

  List<CreationDraft> get visible {
    final q = query.trim().toLowerCase();
    final list = _drafts.where((d) {
      if (kindFilter != null && d.kind != kindFilter) return false;
      if (q.isEmpty) return true;
      return d.title.toLowerCase().contains(q) ||
          d.id.toLowerCase().contains(q) ||
          draftKindLabel(d.kind).contains(query.trim());
    }).toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  CreationDraft? get openDraft {
    final id = openDraftId;
    if (id == null) return null;
    for (final draft in _drafts) {
      if (draft.id == id) return draft;
    }
    return null;
  }

  void restore(List<CreationDraft> values) {
    _drafts = List.of(values);
    _seq = 100;
    for (final d in values) {
      final n = int.tryParse(d.id.replaceFirst('draft-', '')) ?? 0;
      if (n > _seq) _seq = n;
    }
    openDraftId = null;
    notifyListeners();
  }

  void saveProject(String id, Map<String, dynamic> project) {
    _replace(id, (d) => d.copyWith(project: project, updatedAt: _clock()));
  }

  void setSection(CreationHubSection value) {
    if (section == value) return;
    section = value;
    notifyListeners();
  }

  void setQuery(String value) {
    query = value;
    notifyListeners();
  }

  void setKindFilter(CreationDraftKind? value) {
    kindFilter = value;
    notifyListeners();
  }

  void toggleScenesExpanded() {
    scenesExpanded = !scenesExpanded;
    notifyListeners();
  }

  CreationDraft create({
    CreationDraftKind kind = CreationDraftKind.video,
    String? title,
    bool open = true,
    String? prefabId,
    String? prefabLabel,
  }) {
    _seq += 1;
    final draft = CreationDraft(
      id: 'draft-$_seq',
      title: title ?? _defaultTitle(kind),
      kind: kind,
      updatedAt: _clock(),
      prefabId: prefabId,
      prefabLabel: prefabLabel,
    );
    _drafts.add(draft);
    if (open) openDraftId = draft.id;
    notifyListeners();
    return draft;
  }

  void open(String id) {
    final exists = _drafts.any((d) => d.id == id);
    if (!exists) return;
    openDraftId = id;
    touch(id);
  }

  void close() {
    openDraftId = null;
    notifyListeners();
  }

  void rename(String id, String title) {
    final next = title.trim();
    if (next.isEmpty) return;
    _replace(id, (d) => d.copyWith(title: next, updatedAt: _clock()));
  }

  CreationDraft? duplicate(String id, {StudioUiLocale locale = StudioUiLocale.zhHans}) {
    final source = _drafts.cast<CreationDraft?>().firstWhere(
      (d) => d!.id == id,
      orElse: () => null,
    );
    if (source == null) return null;
    _seq += 1;
    final copy = CreationDraft(
      id: 'draft-$_seq',
      title: ComposerDraftsPairingDesktop4PanelsI18n(locale).draftDuplicateTitle(source.title),
      kind: source.kind,
      updatedAt: _clock(),
      prefabId: source.prefabId,
      prefabLabel: source.prefabLabel,
      project: source.project,
    );
    _drafts.add(copy);
    notifyListeners();
    return copy;
  }

  void delete(String id) {
    _drafts.removeWhere((d) => d.id == id);
    if (openDraftId == id) openDraftId = null;
    notifyListeners();
  }

  void touch(String id) {
    _replace(id, (d) => d.copyWith(updatedAt: _clock()));
  }

  String _defaultTitle(
    CreationDraftKind kind, {
    StudioUiLocale locale = StudioUiLocale.zhHans,
  }) => ComposerDraftsPairingDesktop4PanelsI18n(
    locale,
  ).draftDefaultTitleByName(kind.name);

  void _replace(String id, CreationDraft Function(CreationDraft) map) {
    final index = _drafts.indexWhere((d) => d.id == id);
    if (index < 0) return;
    _drafts[index] = map(_drafts[index]);
    notifyListeners();
  }
}

/// Pure-technical LTR metadata badge for a creation draft (ID + kind token).
/// Keeps technical tokens LTR under Arabic RTL without wrapping localized copy.
class CreationDraftTechnicalBadge extends StatelessWidget {
  const CreationDraftTechnicalBadge({
    required this.draft,
    super.key,
  });

  final CreationDraft draft;

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    return Directionality(
      key: const Key('x54_creation_drafts_technical_ltr'),
      textDirection: TextDirection.ltr,
      child: Text(
        '${draft.id} · ${draft.kind.name}',
        style: TextStyle(
          color: Color(palette.textSecondary),
          fontSize: 11,
        ),
      ),
    );
  }
}
