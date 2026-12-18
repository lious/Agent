/// Inline project/asset lifecycle controls wiring AppendVideoAsset,
/// AttachPreviewProxies, and DiscardPreviewProxies with zero modals and
/// >=48x48dp touch targets. Pure Flutter/Dart; zero dart:io or dart:ffi.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Host-supplied metadata bundle for appending a validated video asset into
/// `nleDocument` via `AppendVideoAsset`.
final class AppendVideoAssetRequest {
  const AppendVideoAssetRequest({
    required this.asset,
    required this.blob,
    required this.rights,
    required this.clipId,
    this.matchEmptySequence = false,
  });

  final Map<String, dynamic> asset;
  final Map<String, dynamic> blob;
  final Map<String, dynamic> rights;
  final String clipId;
  final bool matchEmptySequence;
}

typedef AppendVideoAssetCallback = Future<AppendVideoAssetRequest?> Function();
typedef AttachPreviewProxiesCallback =
    Future<List<Map<String, dynamic>>?> Function(
      String assetId,
      String sourceHash,
    );

/// Compact inline action strip for registering video assets and managing
/// current-head preview proxy bindings directly inside the workbench.
class ProjectAssetLifecycleStrip extends StatefulWidget {
  const ProjectAssetLifecycleStrip({
    super.key,
    required this.session,
    this.onRequestAppendVideoAsset,
    this.onRequestAttachPreviewProxies,
  });

  final DesktopWorkbenchSession session;
  final AppendVideoAssetCallback? onRequestAppendVideoAsset;
  final AttachPreviewProxiesCallback? onRequestAttachPreviewProxies;

  @override
  State<ProjectAssetLifecycleStrip> createState() =>
      _ProjectAssetLifecycleStripState();
}

class _ProjectAssetLifecycleStripState
    extends State<ProjectAssetLifecycleStrip> {
  String? _selectedAssetId;
  String? _feedback;
  bool _feedbackIsError = false;
  bool _busy = false;

  List<Map<String, dynamic>> _videoAssets() {
    final rawAssets =
        widget.session.professional.nleDocument.toJson()['assets'] as List? ??
        const [];
    return [
      for (final item in rawAssets)
        if (item is Map && item['kind'] == 'video')
          Map<String, dynamic>.from(item),
    ];
  }

  Map<String, dynamic>? _resolveSelected(List<Map<String, dynamic>> assets) {
    if (assets.isEmpty) return null;
    for (final a in assets) {
      if (a['id'] == _selectedAssetId) return a;
    }
    return assets.first;
  }

  void _setFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _feedback = message;
      _feedbackIsError = isError;
    });
  }

  Future<void> _handleAppendVideoAsset() async {
    if (_busy) return;
    final picker = widget.onRequestAppendVideoAsset;
    if (picker == null) {
      _setFeedback(
        '请由宿主注入视频素材元数据回调以执行登记（UI 层不直接访问本地文件系统）',
        isError: false,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final req = await picker();
      if (req == null) return;
      final outcome = widget.session.professional.appendVideoAsset(
        asset: req.asset,
        blob: req.blob,
        rights: req.rights,
        clipId: req.clipId,
        matchEmptySequence: req.matchEmptySequence,
      );
      if (outcome.ok) {
        _selectedAssetId = req.asset['id'] as String?;
      }
      _setFeedback(outcome.message, isError: !outcome.ok);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleAttachProxies(Map<String, dynamic> asset) async {
    if (_busy) return;
    final assetId = asset['id'] as String? ?? '';
    final sourceHash = asset['originalBlobHash'] as String? ?? '';
    final builder = widget.onRequestAttachPreviewProxies;
    if (builder == null) {
      _setFeedback(
        '请由宿主注入已校验的 CAS 代理元数据回调以挂接预览代理（UI 层不直接访问本地文件系统）',
        isError: false,
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final resources = await builder(assetId, sourceHash);
      if (resources == null || resources.isEmpty) return;
      final outcome = widget.session.professional.attachPreviewProxies(
        resources,
      );
      _setFeedback(outcome.message, isError: !outcome.ok);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _handleDiscardProxies(Map<String, dynamic> asset) {
    if (_busy) return;
    final assetId = asset['id'] as String? ?? '';
    final outcome = widget.session.professional.discardPreviewProxies(assetId);
    _setFeedback(outcome.message, isError: !outcome.ok);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.session,
      builder: (context, _) {
        final assets = _videoAssets();
        final selected = _resolveSelected(assets);
        final selectedId = selected?['id'] as String?;
        final proxyCount = selected == null
            ? 0
            : (selected['proxyRefs'] as List? ?? const []).length;
        final scheme = Theme.of(context).colorScheme;

        return Container(
          key: const Key('project-asset-lifecycle-strip'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            border: Border(
              bottom: BorderSide(color: scheme.outlineVariant),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    height: 48,
                    child: FilledButton.tonalIcon(
                      key: const Key('lifecycle-append-video-asset'),
                      onPressed: _busy ? null : _handleAppendVideoAsset,
                      icon: const Icon(Icons.video_call_outlined, size: 18),
                      label: const Text('登记视频素材'),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const Key('lifecycle-attach-proxies'),
                      onPressed: (_busy || selected == null)
                          ? null
                          : () => _handleAttachProxies(selected),
                      icon: const Icon(Icons.link, size: 18),
                      label: const Text('挂接预览代理'),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      key: const Key('lifecycle-discard-proxies'),
                      onPressed: (_busy || selected == null || proxyCount == 0)
                          ? null
                          : () => _handleDiscardProxies(selected),
                      icon: const Icon(Icons.link_off, size: 18),
                      label: Text(
                        proxyCount > 0 ? '解绑预览代理 ($proxyCount)' : '解绑预览代理',
                      ),
                    ),
                  ),
                ],
              ),
              if (assets.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final asset in assets)
                      Builder(
                        builder: (context) {
                          final id = asset['id'] as String? ?? '';
                          final count =
                              (asset['proxyRefs'] as List? ?? const []).length;
                          return ChoiceChip(
                            key: Key('lifecycle-asset-chip-$id'),
                            selected: id == selectedId,
                            label: Text(
                              count > 0 ? '$id · 代理×$count' : '$id · 仅母版',
                            ),
                            onSelected: (_) => setState(() {
                              _selectedAssetId = id;
                            }),
                          );
                        },
                      ),
                  ],
                ),
              ],
              if (_feedback != null) ...[
                const SizedBox(height: 6),
                Text(
                  _feedback!,
                  key: const Key('lifecycle-inline-feedback'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _feedbackIsError
                        ? scheme.error
                        : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
