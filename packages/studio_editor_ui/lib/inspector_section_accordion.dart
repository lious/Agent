// P1-3 UI Batch 30 (2026-12-19):
// Collapsible, searchable section accordion for ProfessionalInspector tabs.
// Pure Flutter/Dart, EditingBayTokens, >= 48x48dp touch targets, zero popups.
import 'package:material_ui/material_ui.dart';

import 'workbench_art_inspector_4panels_i18n.dart';
import 'workbench_editing_bay_theme.dart';

class InspectorSectionGroup {
  const InspectorSectionGroup({
    required this.id,
    required this.title,
    required this.keywords,
    required this.children,
  });

  final String id;
  final String title;
  final List<String> keywords;
  final List<Widget> children;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (title.toLowerCase().contains(q) || id.toLowerCase().contains(q)) {
      return true;
    }
    return keywords.any((k) => k.toLowerCase().contains(q));
  }
}

class InspectorSectionAccordion extends StatefulWidget {
  const InspectorSectionAccordion({
    super.key,
    required this.groups,
    this.searchHint,
  });

  final List<InspectorSectionGroup> groups;
  final String? searchHint;

  @override
  State<InspectorSectionAccordion> createState() =>
      _InspectorSectionAccordionState();
}

class _InspectorSectionAccordionState extends State<InspectorSectionAccordion> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _collapsedIds = <String>{};
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final palette = EditingBayPalette.of(context);
    final locale = m66LocaleOf(context);
    final visible = [
      for (final g in widget.groups)
        if (g.matches(_query)) g,
    ];
    final anyExpanded = visible.any((g) => !_collapsedIds.contains(g.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: TextField(
                  key: const Key('inspector-motion-search'),
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  style: TextStyle(
                    color: Color(palette.textPrimary),
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    hintText: widget.searchHint ?? m66AccordionSearchHint(locale),
                    hintStyle: TextStyle(
                      color: Color(palette.textSecondary),
                      fontSize: 12,
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      size: EditingBayTokens.iconSize,
                      color: Color(palette.textSecondary),
                    ),
                    filled: true,
                    fillColor: Color(palette.surfaceRaised),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      borderSide: BorderSide(
                        color: Color(palette.hairline),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      borderSide: BorderSide(
                        color: Color(palette.hairline),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (_query.isNotEmpty) ...[
              const SizedBox(width: 4),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  key: const Key('inspector-motion-search-clear'),
                  tooltip: m66AccordionClearSearchTooltip(locale),
                  onPressed: _clearSearch,
                  icon: Icon(
                    Icons.clear,
                    size: EditingBayTokens.iconSize,
                    color: Color(palette.accent),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      m66AccordionShowingCount(
                        locale,
                        visible.length,
                        widget.groups.length,
                      ),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Directionality(
                    key: const Key('m66_inspector_accordion_technical_ltr'),
                    textDirection: TextDirection.ltr,
                    child: Text(
                      '${visible.length}/${widget.groups.length}',
                      style: TextStyle(
                        color: Color(palette.textSecondary),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: TextButton(
                key: const Key('inspector-groups-toggle-all'),
                onPressed: visible.isEmpty
                    ? null
                    : () => setState(() {
                          if (anyExpanded) {
                            for (final g in visible) {
                              _collapsedIds.add(g.id);
                            }
                          } else {
                            for (final g in visible) {
                              _collapsedIds.remove(g.id);
                            }
                          }
                        }),
                style: TextButton.styleFrom(
                  foregroundColor: Color(palette.accent),
                  minimumSize: const Size(48, 48),
                ),
                child: Text(m66AccordionToggleAll(locale, anyExpanded: anyExpanded)),
              ),
            ),
          ],
        ),
        if (visible.isEmpty)
          Container(
            key: const Key('inspector-motion-search-empty'),
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Color(palette.surface),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(
                color: Color(palette.hairline),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m66AccordionEmpty(locale),
                  style: TextStyle(
                    color: Color(palette.textSecondary),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  child: TextButton(
                    onPressed: _clearSearch,
                    style: TextButton.styleFrom(
                      foregroundColor: Color(palette.accent),
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(m66AccordionClearFilter(locale)),
                  ),
                ),
              ],
            ),
          )
        else
          for (final group in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Color(palette.surface),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                  side: BorderSide(
                    color: Color(palette.hairline),
                  ),
                ),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    color: Color(palette.surfaceRaised),
                    borderRadius: BorderRadius.circular(
                      EditingBayTokens.cardRadius,
                    ),
                    child: InkWell(
                      key: Key('inspector-group-${group.id}'),
                      onTap: () => setState(() {
                        if (!_collapsedIds.remove(group.id)) {
                          _collapsedIds.add(group.id);
                        }
                      }),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Row(
                            children: [
                              Icon(
                                _collapsedIds.contains(group.id)
                                    ? Icons.chevron_right
                                    : Icons.expand_more,
                                size: EditingBayTokens.iconSize,
                                color: Color(palette.accent),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  group.title,
                                  style: TextStyle(
                                    color: Color(palette.textPrimary),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!_collapsedIds.contains(group.id))
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        key: Key('inspector-group-body-${group.id}'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: group.children,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
