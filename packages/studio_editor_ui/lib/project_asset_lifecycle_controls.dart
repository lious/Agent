/// Inline project/asset lifecycle controls wiring AppendVideoAsset,
/// AttachPreviewProxies, and DiscardPreviewProxies with zero modals,
/// EditingBayTokens dark hierarchy, and >=48x48dp touch targets.
/// Pure Flutter/Dart and 100% Web-safe.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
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
  static const Key stripKey = Key('project-asset-lifecycle-strip');
  static const Key statusBadgeKey = Key('lifecycle-status-badge');
  static const Key appendVideoAssetKey = Key('lifecycle-append-video-asset');
  static const Key attachProxiesKey = Key('lifecycle-attach-proxies');
  static const Key discardProxiesKey = Key('lifecycle-discard-proxies');
  static const Key emptyHintKey = Key('lifecycle-empty-hint');
  static const Key inlineFeedbackKey = Key('lifecycle-inline-feedback');

  static Key assetChipKey(String id) => Key('lifecycle-asset-chip-$id');

  static const Map<String, bool> permanentHonestyLocks = <String, bool>{
    'localDiskBytesReadByUi': false,
    'paidRemoteTranscodeEnabled': false,
    'directRtcAvailable': false,
    'verifiedOnCloudLinuxOnly': true,
    'sixPlatformVerified': false,
    'previewExportConsistent': false,
  };

  static String buildDeterministicLifecycleSummary(
    int assetCount,
    int proxiedCount,
    bool busy,
  ) {
    return 'AssetLifecycleSummary | '
        'assets=$assetCount | '
        'proxies=$proxiedCount | '
        'busy=$busy | '
        'localDiskBytesReadByUi=${permanentHonestyLocks['localDiskBytesReadByUi']} | '
        'verifiedOnCloudLinuxOnly=${permanentHonestyLocks['verifiedOnCloudLinuxOnly']} | '
        'sixPlatformVerified=${permanentHonestyLocks['sixPlatformVerified']} | '
        'previewExportConsistent=${permanentHonestyLocks['previewExportConsistent']}';
  }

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
    const surface = Color(EditingBayTokens.surface);
    const surfaceRaised = Color(EditingBayTokens.surfaceRaised);
    const hairline = Color(EditingBayTokens.hairline);
    const accent = Color(EditingBayTokens.accent);
    const onAccent = Color(EditingBayTokens.onAccent);
    const textPrimary = Color(EditingBayTokens.textPrimary);
    const textSecondary = Color(EditingBayTokens.textSecondary);
    const statusOk = Color(EditingBayTokens.statusOk);
    const statusError = Color(EditingBayTokens.statusError);
    const disabled = Color(EditingBayTokens.disabled);
    final radius = BorderRadius.circular(EditingBayTokens.cardRadius);
    const minTouchSize = Size(
      EditingBayTokens.minTouch,
      EditingBayTokens.minTouch,
    );

    return AnimatedBuilder(
      animation: widget.session,
      builder: (context, _) {
        final assets = _videoAssets();
        final selected = _resolveSelected(assets);
        final selectedId = selected?['id'] as String?;
        final proxyCount = selected == null
            ? 0
            : (selected['proxyRefs'] as List? ?? const []).length;
        var totalProxyCount = 0;
        for (final asset in assets) {
          totalProxyCount += (asset['proxyRefs'] as List? ?? const []).length;
        }
        final hasProxies = totalProxyCount > 0;
        final badgeLabel = assets.isEmpty
            ? '视频素材 0'
            : '视频素材 ${assets.length} · 代理 $totalProxyCount';

        return Material(
          key: ProjectAssetLifecycleStrip.stripKey,
          color: surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: const BorderSide(color: hairline),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    const Text(
                      '视频素材与预览代理',
                      style: TextStyle(
                        color: textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        key: ProjectAssetLifecycleStrip.statusBadgeKey,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceRaised,
                          borderRadius: radius,
                          border: Border.all(
                            color: hasProxies ? statusOk : hairline,
                          ),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            color: hasProxies ? statusOk : textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: !_busy,
                        child: FilledButton.icon(
                          key: ProjectAssetLifecycleStrip.appendVideoAssetKey,
                          onPressed: _busy ? null : _handleAppendVideoAsset,
                          style: FilledButton.styleFrom(
                            minimumSize: minTouchSize,
                            backgroundColor: accent,
                            foregroundColor: onAccent,
                            disabledBackgroundColor: surfaceRaised,
                            disabledForegroundColor: disabled,
                            shape: RoundedRectangleBorder(borderRadius: radius),
                          ),
                          icon: const Icon(
                            Icons.video_call_outlined,
                            size: EditingBayTokens.iconSize,
                          ),
                          label: const Text('登记视频素材'),
                        ),
                      ),
                    ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: !_busy && selected != null,
                        child: OutlinedButton.icon(
                          key: ProjectAssetLifecycleStrip.attachProxiesKey,
                          onPressed: (_busy || selected == null)
                              ? null
                              : () => _handleAttachProxies(selected),
                          style: OutlinedButton.styleFrom(
                            minimumSize: minTouchSize,
                            foregroundColor: textPrimary,
                            disabledForegroundColor: disabled,
                            side: BorderSide(
                              color: (_busy || selected == null)
                                  ? disabled
                                  : hairline,
                            ),
                            shape: RoundedRectangleBorder(borderRadius: radius),
                          ),
                          icon: const Icon(
                            Icons.link,
                            size: EditingBayTokens.iconSize,
                          ),
                          label: const Text('挂接预览代理'),
                        ),
                      ),
                    ),
                    MergeSemantics(
                      child: Semantics(
                        button: true,
                        enabled: !_busy && selected != null && proxyCount > 0,
                        child: OutlinedButton.icon(
                          key: ProjectAssetLifecycleStrip.discardProxiesKey,
                          onPressed:
                              (_busy || selected == null || proxyCount == 0)
                              ? null
                              : () => _handleDiscardProxies(selected),
                          style: OutlinedButton.styleFrom(
                            minimumSize: minTouchSize,
                            foregroundColor: textPrimary,
                            disabledForegroundColor: disabled,
                            side: BorderSide(
                              color:
                                  (_busy || selected == null || proxyCount == 0)
                                  ? disabled
                                  : hairline,
                            ),
                            shape: RoundedRectangleBorder(borderRadius: radius),
                          ),
                          icon: const Icon(
                            Icons.link_off,
                            size: EditingBayTokens.iconSize,
                          ),
                          label: Text(
                            proxyCount > 0
                                ? '解绑预览代理 ($proxyCount)'
                                : '解绑预览代理',
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (assets.isEmpty)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      key: ProjectAssetLifecycleStrip.emptyHintKey,
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: surfaceRaised,
                        borderRadius: radius,
                        border: Border.all(color: hairline),
                      ),
                      child: const Text(
                        '尚未登记视频素材，点击上方「登记视频素材」接入宿主素材元数据后再挂接预览代理。',
                        style: TextStyle(color: textSecondary, fontSize: 12),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final asset in assets)
                        Builder(
                          builder: (context) {
                            final id = asset['id'] as String? ?? '';
                            final count =
                                (asset['proxyRefs'] as List? ?? const [])
                                    .length;
                            final isSelected = id == selectedId;
                            return MergeSemantics(
                              child: Semantics(
                                button: true,
                                enabled: true,
                                selected: isSelected,
                                child: OutlinedButton(
                                  key: ProjectAssetLifecycleStrip.assetChipKey(
                                    id,
                                  ),
                                onPressed: () => setState(() {
                                  _selectedAssetId = id;
                                }),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: minTouchSize,
                                  backgroundColor: isSelected
                                      ? accent
                                      : surfaceRaised,
                                  foregroundColor: isSelected
                                      ? onAccent
                                      : textPrimary,
                                  side: BorderSide(
                                    color: isSelected ? accent : hairline,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: radius,
                                  ),
                                ),
                                  child: Text(
                                    count > 0 ? '$id · 代理×$count' : '$id · 仅母版',
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                if (_feedback != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Material(
                      color: surfaceRaised,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: radius,
                        side: BorderSide(
                          color: _feedbackIsError ? statusError : statusOk,
                        ),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Text(
                            _feedback!,
                            key: ProjectAssetLifecycleStrip.inlineFeedbackKey,
                            style: TextStyle(
                              color: _feedbackIsError
                                  ? statusError
                                  : textPrimary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
