import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart';

import 'workbench_editing_bay_theme.dart';

ButtonStyle _secondaryTouchButtonStyle(BuildContext context) => OutlinedButton.styleFrom(
  foregroundColor: Color(EditingBayPalette.of(context).textPrimary),
  side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
  minimumSize: const Size(EditingBayTokens.minTouch, EditingBayTokens.minTouch),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
  ),
);

/// Read-only metadata inspection, not project admission, resource validation or
/// plugin execution. Deliberately has no SDK, native filesystem, foreign call,
/// link or network port.
/// A rejected candidate never replaces the last validated inspection snapshot.
class ProjectInspectorPanel extends StatefulWidget {
  const ProjectInspectorPanel({super.key, this.loadSelectedBytes});

  final Future<List<int>> Function()? loadSelectedBytes;

  static const maxInputBytes = 1024 * 1024;

  static const List<String> permanentHonestyLocks = <String>[
    'read-only-no-active-project-mutation',
    'blob-bytes-and-provenance-unverified',
    'opaque-extensions-not-executed',
  ];

  @override
  State<ProjectInspectorPanel> createState() => _ProjectInspectorPanelState();
}

class _ProjectInspectorPanelState extends State<ProjectInspectorPanel> {
  final _input = TextEditingController();
  ProjectDocument? _document;
  String? _error;
  bool _loading = false;
  int _epoch = 0;

  void _accept(List<int> bytes) {
    final value = readStrictJson(
      bytes,
      maxBytes: ProjectInspectorPanel.maxInputBytes,
    );
    if (value is! Map<String, dynamic>) {
      throw const FormatException('PROJECT_OBJECT_REQUIRED');
    }
    final document = ProjectDocument.fromJson(value);
    setState(() {
      _document = document;
      _error = null;
    });
  }

  void _report(Object error) {
    if (mounted) setState(() => _error = '$error');
  }

  void _paste() {
    try {
      // Bound before UTF8 allocation too; the byte bound is authoritative.
      if (_input.text.length > ProjectInspectorPanel.maxInputBytes) {
        throw const FormatException('DOCUMENT_LIMIT');
      }
      _accept(utf8.encode(_input.text));
    } catch (error) {
      _report(error);
    }
  }

  void _clearInput() {
    _input.clear();
    if (_error != null) {
      setState(() => _error = null);
    } else {
      setState(() {});
    }
  }

  Future<void> _load() async {
    final epoch = ++_epoch;
    setState(() => _loading = true);
    try {
      final bytes = await widget.loadSelectedBytes!();
      if (mounted && epoch == _epoch) _accept(bytes);
    } catch (error) {
      if (epoch == _epoch) _report(error);
    } finally {
      if (mounted && epoch == _epoch) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _epoch++;
    _input.dispose();
    super.dispose();
  }

  Widget _buildStatusBadge() {
    final String label;
    final Color bg;
    final Color fg;
    if (_loading) {
      label = 'Loading';
      bg = Color(EditingBayPalette.of(context).surfaceRaised);
      fg = Color(EditingBayPalette.of(context).statusInfo);
    } else if (_document != null) {
      label = 'Loaded · rev ${_document!.revision}';
      bg = Color(EditingBayPalette.of(context).surfaceRaised);
      fg = Color(EditingBayPalette.of(context).statusOk);
    } else if (_error != null) {
      label = 'Error';
      bg = Color(EditingBayPalette.of(context).surfaceRaised);
      fg = Color(EditingBayPalette.of(context).statusError);
    } else {
      label = 'Idle';
      bg = Color(EditingBayPalette.of(context).surfaceRaised);
      fg = Color(EditingBayPalette.of(context).textSecondary);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        border: Border.all(color: Color(EditingBayPalette.of(context).hairline)),
      ),
      child: Text(
        label,
        key: const Key('inspect-status-badge'),
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Color(EditingBayPalette.of(context).surface),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
      side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
    ),
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      key: const Key('schema-inspector'),
      tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Inspect project JSON (read-only)',
            style: TextStyle(
              color: Color(EditingBayPalette.of(context).textPrimary),
              fontWeight: FontWeight.w600,
            ),
          ),
          _buildStatusBadge(),
        ],
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Color(EditingBayPalette.of(context).surfaceRaised),
            borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
            border: Border.all(color: Color(EditingBayPalette.of(context).statusInfo)),
          ),
          child: Text(
            'Inspection only: 1 MiB JSON limit. Validates structure and current '
            'Schema semantics, not media bytes, licenses, capabilities or plugin '
            'behavior. Does not import, switch, edit or persist your active project. '
            'References and locators are text only; nothing is opened or uploaded.',
            style: TextStyle(
              color: Color(EditingBayPalette.of(context).textSecondary),
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('inspect-json'),
          controller: _input,
          minLines: 2,
          maxLines: 5,
          maxLength: ProjectInspectorPanel.maxInputBytes,
          decoration: const InputDecoration(
            labelText: 'Paste project metadata JSON',
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton(
              key: const Key('inspect-validate'),
              style: FilledButton.styleFrom(
                backgroundColor: Color(EditingBayPalette.of(context).accent),
                foregroundColor: Color(EditingBayPalette.of(context).onAccent),
                minimumSize: const Size(
                  EditingBayTokens.minTouch,
                  EditingBayTokens.minTouch,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    EditingBayTokens.cardRadius,
                  ),
                ),
              ),
              onPressed: _loading ? null : _paste,
              child: const Text('Validate and inspect pasted JSON'),
            ),
            if (widget.loadSelectedBytes != null)
              OutlinedButton(
                key: const Key('inspect-load'),
                style: _secondaryTouchButtonStyle(context),
                onPressed: _loading ? null : _load,
                child: const Text('Inspect explicitly selected local JSON path'),
              ),
            OutlinedButton(
              key: const Key('inspect-clear-input'),
              style: _secondaryTouchButtonStyle(context),
              onPressed: _loading ? null : _clearInput,
              child: const Text('Clear draft'),
            ),
          ],
        ),
        if (_loading) ...[
          const SizedBox(height: 8),
          LinearProgressIndicator(
            key: Key('inspect-loading'),
            color: Color(EditingBayPalette.of(context).accent),
            backgroundColor: Color(EditingBayPalette.of(context).surfaceRaised),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Color(EditingBayPalette.of(context).surfaceRaised),
              borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
              border: Border.all(
                color: Color(EditingBayPalette.of(context).statusError),
              ),
            ),
            child: Text(
              _error!,
              key: const Key('inspect-error'),
              style: TextStyle(
                color: Color(EditingBayPalette.of(context).statusError),
              ),
            ),
          ),
        ],
        if (_document != null) ...[
          const SizedBox(height: 12),
          ProjectInspectorView(
            key: ValueKey(_document!.hash),
            document: _document!,
          ),
        ],
      ],
    ),
  );
}

/// Paged complete metadata, including opaque extensions/unknown plugin payloads.
/// No implicit URLs, media decoders, writes, or resource availability claims.
class ProjectInspectorView extends StatefulWidget {
  const ProjectInspectorView({super.key, required this.document});

  final ProjectDocument document;

  static String buildDeterministicInspectionSummary(
    ProjectDocument document, {
    required String section,
    required int entryIndex,
    required int entryCount,
    required int pageIndex,
    required int pageCount,
  }) {
    final normalizedEntry = entryCount == 0 ? 0 : entryIndex + 1;
    final normalizedPages = pageCount < 1 ? 1 : pageCount;
    final lines = <String>[
      'STUDIO_PROJECT_INSPECTION_SUMMARY_V1',
      'title=${document.title}',
      'revision=${document.revision}',
      'hash=${document.hash}',
      'section=$section',
      'entry=$normalizedEntry/$entryCount',
      'page=${pageIndex + 1}/$normalizedPages',
      for (final lock in ProjectInspectorPanel.permanentHonestyLocks)
        'honestyLock=$lock',
    ];
    return lines.join('\n');
  }

  @override
  State<ProjectInspectorView> createState() => _ProjectInspectorViewState();
}

class _ProjectInspectorViewState extends State<ProjectInspectorView> {
  late Map<String, dynamic> _value;
  late List<String> _sections;
  late String _section;
  int _row = 0, _page = 0;
  String _json = '';
  final _reference = TextEditingController();
  String _matches = '';
  bool _copied = false;
  static const _pageSize = 4096;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void didUpdateWidget(covariant ProjectInspectorView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.document.hash != widget.document.hash) _initialize();
  }

  void _initialize() {
    _value = widget.document.toJson();
    _sections = _value.keys.toList()..sort();
    _section = 'sequences';
    _row = 0;
    _copied = false;
    _reference.clear();
    _matches = '';
    _select();
  }

  int get _length =>
      _value[_section] is List ? (_value[_section] as List).length : 1;

  int get _pageCount {
    final count = (_json.length + _pageSize - 1) ~/ _pageSize;
    return count < 1 ? 1 : count;
  }

  void _select() {
    _page = 0;
    final value = _value[_section];
    _json = const JsonEncoder.withIndent('  ').convert(
      value is List ? (value.isEmpty ? [] : value[_row]) : value,
    );
  }

  Future<void> _copySummary() async {
    final summary = ProjectInspectorView.buildDeterministicInspectionSummary(
      widget.document,
      section: _section,
      entryIndex: _row,
      entryCount: _length,
      pageIndex: _page,
      pageCount: _pageCount,
    );
    await Clipboard.setData(ClipboardData(text: summary));
    if (mounted) {
      setState(() => _copied = true);
    }
  }

  void _find() {
    final target = _reference.text;
    if (target.isEmpty || target.length > 256) {
      setState(() => _matches = 'Enter an exact id/hash (1–256 characters).');
      return;
    }
    final paths = <String>[];
    var total = 0;
    String escape(String s) => s.replaceAll('~', '~0').replaceAll('/', '~1');
    void visit(dynamic value, String path) {
      if (value is Map) {
        if (value['id'] == target || value['hash'] == target) {
          total++;
          if (paths.length < 16) paths.add(path);
        }
        for (final entry in value.entries) {
          visit(entry.value, '$path/${escape(entry.key as String)}');
        }
      } else if (value is List) {
        for (var i = 0; i < value.length; i++) {
          visit(value[i], '$path/$i');
        }
      }
    }

    visit(_value, '');
    setState(
      () => _matches =
          '$total matching metadata objects'
          '${total > 16 ? " (first16 shown)" : ""}: ${paths.join(", ")}',
    );
  }

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final end = (_page + 1) * _pageSize;
    final start = _page * _pageSize;
    // Avoid splitting a UTF16 surrogate pair in rendered chunks.
    var lo = start, hi = end < _json.length ? end : _json.length;
    bool lowSurrogate(int i) =>
        i < _json.length &&
        _json.codeUnitAt(i) >= 0xdc00 &&
        _json.codeUnitAt(i) <= 0xdfff;
    if (lo > 0 && lowSurrogate(lo)) lo--;
    if (hi < _json.length && lowSurrogate(hi)) hi--;
    final totalPages = (_json.length + _pageSize - 1) ~/ _pageSize;
    return Material(
      color: Color(EditingBayPalette.of(context).surfaceRaised),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(EditingBayTokens.cardRadius),
        side: BorderSide(color: Color(EditingBayPalette.of(context).hairline)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'READ ONLY · ${widget.document.title} · revision ${widget.document.revision}',
              key: const Key('inspect-snapshot'),
              style: TextStyle(
                color: Color(EditingBayPalette.of(context).textPrimary),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Metadata hash ${widget.document.hash}. Blob bytes/provenance NOT verified.',
              style: TextStyle(
                color: Color(EditingBayPalette.of(context).textSecondary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButton<String>(
              key: const Key('inspect-section'),
              value: _section,
              isExpanded: true,
              dropdownColor: Color(EditingBayPalette.of(context).surfaceRaised),
              items: [
                for (final key in _sections)
                  DropdownMenuItem(
                    value: key,
                    child: Text(
                      '$key${_value[key] is List ? " (${(_value[key] as List).length})" : ""}',
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).textPrimary),
                      ),
                    ),
                  ),
              ],
              onChanged: (section) => setState(() {
                _section = section!;
                _row = 0;
                _copied = false;
                _select();
              }),
            ),
            const SizedBox(height: 6),
            Text(
              'Entry ${_length == 0 ? 0 : _row + 1}/$_length · exact JSON page ${_page + 1}/$totalPages',
              key: const Key('inspect-position'),
              style: TextStyle(
                color: Color(EditingBayPalette.of(context).textSecondary),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  key: const Key('inspect-previous'),
                  style: _secondaryTouchButtonStyle(context),
                  onPressed: _row > 0
                      ? () => setState(() {
                          _row--;
                          _copied = false;
                          _select();
                        })
                      : null,
                  child: const Text('Previous entry'),
                ),
                OutlinedButton(
                  key: const Key('inspect-next'),
                  style: _secondaryTouchButtonStyle(context),
                  onPressed: _row + 1 < _length
                      ? () => setState(() {
                          _row++;
                          _copied = false;
                          _select();
                        })
                      : null,
                  child: const Text('Next entry'),
                ),
                OutlinedButton(
                  key: const Key('inspect-page-previous'),
                  style: _secondaryTouchButtonStyle(context),
                  onPressed: _page > 0
                      ? () => setState(() {
                          _page--;
                          _copied = false;
                        })
                      : null,
                  child: const Text('Previous JSON page'),
                ),
                OutlinedButton(
                  key: const Key('inspect-page-next'),
                  style: _secondaryTouchButtonStyle(context),
                  onPressed: end < _json.length
                      ? () => setState(() {
                          _page++;
                          _copied = false;
                        })
                      : null,
                  child: const Text('Next JSON page'),
                ),
                OutlinedButton(
                  key: const Key('inspect-copy-summary'),
                  style: _secondaryTouchButtonStyle(context),
                  onPressed: _copySummary,
                  child: const Text('Copy summary'),
                ),
                if (_copied)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Color(EditingBayPalette.of(context).surface),
                      borderRadius: BorderRadius.circular(
                        EditingBayTokens.cardRadius,
                      ),
                      border: Border.all(
                        color: Color(EditingBayPalette.of(context).statusOk),
                      ),
                    ),
                    child: Text(
                      'Summary copied',
                      key: Key('inspect-copied-badge'),
                      style: TextStyle(
                        color: Color(EditingBayPalette.of(context).statusOk),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Color(EditingBayPalette.of(context).canvas),
                borderRadius: BorderRadius.circular(
                  EditingBayTokens.cardRadius,
                ),
                border: Border.all(
                  color: Color(EditingBayPalette.of(context).hairline),
                ),
              ),
              child: SelectableText(
                _json.substring(lo, hi),
                key: const Key('inspect-detail'),
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: Color(EditingBayPalette.of(context).textPrimary),
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('inspect-reference'),
              controller: _reference,
              maxLength: 256,
              decoration: const InputDecoration(
                labelText: 'Find exact metadata id or hash',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('inspect-find'),
              style: _secondaryTouchButtonStyle(context),
              onPressed: _find,
              child: const Text(
                'Find metadata definitions (not resource resolution)',
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _matches,
              key: const Key('inspect-matches'),
              style: TextStyle(
                color: Color(EditingBayPalette.of(context).textSecondary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
