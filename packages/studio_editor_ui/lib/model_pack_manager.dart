/// Editor workbench catalog, capability preflight, and gated-token UI
/// for official model packs. This library does not import dart:io, does
/// not invent V-017 digests, and does not claim commercial license
/// clearance.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_model_install/studio_model_install_catalog.dart';

import 'model_pack_transfer.dart';

import 'package:studio_editor_ui/workbench_editing_bay_components.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

const officialV017RemainingAcceptanceForEditor =
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。';

/// Official pinned pack ids shown in the editor catalog, in product
/// order. This does not invent a V-017 pack id.
const officialEditorPinnedPackIds = <String>[
  packWhisperBase,
  packDemucsHtdemucs,
  packRealesrganX4plus,
  packKokoro82m,
  packCosyvoice20p5b,
  packMobilesamVitT,
  packSam21HieraTiny,
  packBirefnetGeneral,
  packLamaBig,
  packQwen317b,
  packAcestep15,
  packYue23b,
];

const v017CatalogId = 'v017-stable-audio-open-small';

enum ModelPackUiStatus { notInstalled, installed, ready, gatedUnpinned }

/// One official catalog row. Snapshots never include a Hugging Face token.
final class EditorModelPackEntry {
  const EditorModelPackEntry({
    required this.id,
    required this.title,
    required this.status,
    required this.licenseStatus,
    required this.licenseDisposition,
    this.sizeBytes,
    this.cardUrl,
    this.gated = false,
    this.pinnedDigestsReady = true,
    this.validationTaskId,
    this.grantRef,
  });

  final String id, title, licenseStatus, licenseDisposition;
  final ModelPackUiStatus status;
  final int? sizeBytes;
  final Uri? cardUrl;
  final bool gated, pinnedDigestsReady;
  final String? validationTaskId, grantRef;

  bool get commercialGrantClaimed => grantRef != null;

  String get licenseBanner {
    final grant = commercialGrantClaimed
        ? 'commercial grant recorded'
        : 'no commercial grant recorded';
    return 'licenseStatus=$licenseStatus · $licenseDisposition · $grant';
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'status': status.name,
    'sizeBytes': sizeBytes,
    'licenseStatus': licenseStatus,
    'licenseDisposition': licenseDisposition,
    'cardUrl': cardUrl?.toString(),
    'gated': gated,
    'pinnedDigestsReady': pinnedDigestsReady,
    'validationTaskId': validationTaskId,
    'grantRef': grantRef,
    'commercialGrantClaimed': commercialGrantClaimed,
  };
}

/// A workbench AI capability and the packs it requires.
final class EditorAiCapability {
  const EditorAiCapability({
    required this.id,
    required this.label,
    this.requiredPackIds = const [],
    this.requiresGatedSfx = false,
  });

  final String id, label;
  final List<String> requiredPackIds;
  final bool requiresGatedSfx;
}

const officialEditorAiCapabilities = <EditorAiCapability>[
  EditorAiCapability(
    id: 'asrSubtitles',
    label: 'ASR subtitles',
    requiredPackIds: [packWhisperBase],
  ),
  EditorAiCapability(
    id: 'audioStemSplit',
    label: 'Audio stem split',
    requiredPackIds: [packDemucsHtdemucs],
  ),
  EditorAiCapability(
    id: 'imageSmartMask',
    label: 'Image smart mask',
    requiredPackIds: [packMobilesamVitT],
  ),
  EditorAiCapability(
    id: 'imageCutout',
    label: 'Image cutout',
    requiredPackIds: [packBirefnetGeneral],
  ),
  EditorAiCapability(
    id: 'imageInpaint',
    label: 'Image inpaint',
    requiredPackIds: [packLamaBig],
  ),
  EditorAiCapability(
    id: 'superResolution',
    label: 'Super-resolution',
    requiredPackIds: [packRealesrganX4plus],
  ),
  EditorAiCapability(
    id: 'videoMaskTracking',
    label: 'Video mask tracking',
    requiredPackIds: [packSam21HieraTiny],
  ),
  EditorAiCapability(id: 'tts', label: 'TTS', requiredPackIds: [packKokoro82m]),
  EditorAiCapability(
    id: 'voiceClone',
    label: 'Voice clone',
    requiredPackIds: [packCosyvoice20p5b],
  ),
  EditorAiCapability(
    id: 'localAgent',
    label: 'Local Agent',
    requiredPackIds: [packQwen317b],
  ),
  EditorAiCapability(
    id: 'localMusicGeneration',
    label: 'Local music generation',
    requiredPackIds: [packAcestep15, packYue23b],
  ),
  EditorAiCapability(
    id: 'offlineMultimodalIngest',
    label: 'Offline multimodal ingest',
  ),
  EditorAiCapability(
    id: 'localSfxGated',
    label: 'Local SFX gated',
    requiresGatedSfx: true,
  ),
];

final class CapabilityPreflight {
  const CapabilityPreflight({
    required this.capabilityId,
    required this.ready,
    this.refusalCode,
    this.manualEditingAvailable = true,
  });

  final String capabilityId;
  final bool ready;
  final String? refusalCode;
  final bool manualEditingAvailable;

  Map<String, Object?> toJson() => {
    'capabilityId': capabilityId,
    'ready': ready,
    'refusalCode': refusalCode,
    'manualEditingAvailable': manualEditingAvailable,
  };
}

/// Optional transport bound by a host app. The token is an argument only
/// and must not be retained by the port after the attempt returns.
abstract class GatedTokenAttemptPort {
  Future<GatedTokenAttemptResult> attempt({required String token});
}

final class GatedTokenAttemptResult {
  const GatedTokenAttemptResult({
    this.errorCode,
    this.cardUrl,
    this.statusCode,
    this.diagnostics = '',
  });

  final String? errorCode;
  final Uri? cardUrl;
  final int? statusCode;
  final String diagnostics;
}

const officialPackTitles = <String, String>{
  packWhisperBase: 'Whisper Base',
  packDemucsHtdemucs: 'Demucs HTDemucs',
  packRealesrganX4plus: 'RealESRGAN x4plus',
  packKokoro82m: 'Kokoro 82M',
  packCosyvoice20p5b: 'CosyVoice2 0.5B',
  packMobilesamVitT: 'MobileSAM ViT-T',
  packSam21HieraTiny: 'SAM 2.1 Hiera Tiny',
  packBirefnetGeneral: 'BiRefNet General',
  packLamaBig: 'LaMa Big',
  packQwen317b: 'Qwen3 1.7B',
  packAcestep15: 'ACE-Step 1.5',
  packYue23b: 'YuE2 3B',
};

/// Editor business-layer catalog. The raw Hugging Face token is never
/// stored in snapshots, diagnostics, or [toString].
final class EditorModelCatalogController extends ChangeNotifier {
  EditorModelCatalogController({
    Map<String, ModelPackUiStatus>? packStatuses,
    this.gatedPort,
  }) : _statuses = {
         for (final id in officialEditorPinnedPackIds)
           id: packStatuses?[id] ?? ModelPackUiStatus.notInstalled,
       };

  final GatedTokenAttemptPort? gatedPort;
  final Map<String, ModelPackUiStatus> _statuses;
  String? _gatedErrorCode;
  Uri? _gatedCardUrl = officialV017StableAudioOpenSmallRepo.cardUrl;
  String _gatedDiagnostics = '';

  String? get gatedErrorCode => _gatedErrorCode;
  Uri? get gatedCardUrl => _gatedCardUrl;
  String get gatedDiagnostics => _gatedDiagnostics;
  bool get tokenPersisted => false;
  bool get commercialGrantMinted => false;
  bool get manualEditingAvailable => true;

  List<EditorModelPackEntry> get packs => [
    for (final id in officialEditorPinnedPackIds) entryFor(id),
    v017Entry,
  ];

  EditorModelPackEntry get v017Entry {
    final repo = officialV017StableAudioOpenSmallRepo;
    return EditorModelPackEntry(
      id: v017CatalogId,
      title: 'Stable Audio Open Small',
      status: ModelPackUiStatus.gatedUnpinned,
      sizeBytes: null,
      licenseStatus: repo.licenseStatus,
      licenseDisposition: repo.licenseDisposition,
      cardUrl: repo.cardUrl,
      gated: true,
      pinnedDigestsReady: repo.pinnedDigestsReady,
      validationTaskId: repo.validationTaskId,
      grantRef: repo.grantRef,
    );
  }

  EditorModelPackEntry entryFor(String packId) {
    if (packId == v017CatalogId) return v017Entry;
    final pin = officialStudioPackPins[packId];
    if (pin == null) {
      throw ArgumentError.value(packId, 'packId');
    }
    return EditorModelPackEntry(
      id: packId,
      title: officialPackTitles[packId] ?? packId,
      status: _statuses[packId] ?? ModelPackUiStatus.notInstalled,
      sizeBytes: pin.sizeBytes,
      licenseStatus: pin.licenseEvidence.status,
      licenseDisposition:
          assessModelPackLicense(pin.licenseEvidence).status == 'allowed'
          ? 'allowed'
          : 'allow_with_warning',
      grantRef: pin.licenseEvidence.grantRef,
      pinnedDigestsReady: true,
    );
  }

  void setPackStatus(String packId, ModelPackUiStatus status) {
    if (!officialEditorPinnedPackIds.contains(packId)) {
      throw ArgumentError.value(packId, 'packId');
    }
    if (status == ModelPackUiStatus.gatedUnpinned) {
      throw ArgumentError.value(status, 'status');
    }
    _statuses[packId] = status;
    notifyListeners();
  }

  CapabilityPreflight preflight(String capabilityId) {
    final capability = officialEditorAiCapabilities
        .where((item) => item.id == capabilityId)
        .firstOrNull;
    if (capability == null) {
      throw ArgumentError.value(capabilityId, 'capabilityId');
    }
    String? refusal;
    if (capability.requiresGatedSfx) {
      refusal = gatedTokenRequired;
    } else {
      for (final packId in capability.requiredPackIds) {
        final status = _statuses[packId] ?? ModelPackUiStatus.notInstalled;
        if (status == ModelPackUiStatus.notInstalled) {
          refusal = modelNotInstalled;
          break;
        }
        if (status == ModelPackUiStatus.installed) {
          refusal = modelPackNotReady;
          break;
        }
      }
    }
    return CapabilityPreflight(
      capabilityId: capabilityId,
      ready: refusal == null,
      refusalCode: refusal,
      manualEditingAvailable: true,
    );
  }

  /// Accepts a user-supplied token for one attempt. The raw token is
  /// forgotten before this method returns and is never written into
  /// state, snapshots, or diagnostics.
  Future<void> submitGatedToken(String token) async {
    final trimmed = token.trim();
    _gatedCardUrl = officialV017StableAudioOpenSmallRepo.cardUrl;
    if (trimmed.isEmpty) {
      _gatedErrorCode = gatedTokenRequired;
      _gatedDiagnostics =
          'A Hugging Face token is required. Token was not stored.';
      notifyListeners();
      return;
    }
    try {
      final port = gatedPort;
      if (port == null) {
        _gatedErrorCode = gatedTokenRequired;
        _gatedDiagnostics =
            'Gated download transport is not bound on this profile. '
            'The token was not persisted or sent.';
        return;
      }
      final result = await port.attempt(token: trimmed);
      _gatedErrorCode = result.errorCode;
      _gatedCardUrl = result.cardUrl ?? _gatedCardUrl;
      _gatedDiagnostics = redactToken(result.diagnostics, trimmed);
    } finally {
      _assertNoToken(trimmed);
      notifyListeners();
    }
  }

  Map<String, Object?> snapshot() => {
    'packs': [for (final pack in packs) pack.toJson()],
    'gatedErrorCode': _gatedErrorCode,
    'gatedCardUrl': _gatedCardUrl?.toString(),
    'gatedDiagnostics': _gatedDiagnostics,
    'manualEditingAvailable': manualEditingAvailable,
    'tokenPersisted': false,
    'commercialGrantMinted': commercialGrantMinted,
    'v017PinnedDigestsReady': v017Entry.pinnedDigestsReady,
  };

  @override
  String toString() =>
      'EditorModelCatalogController(packs=${packs.length}, '
      'gatedErrorCode=$_gatedErrorCode, tokenPersisted=false)';

  void _assertNoToken(String token) {
    final haystacks = [toString(), snapshot().toString(), _gatedDiagnostics];
    for (final text in haystacks) {
      if (token.isNotEmpty && text.contains(token)) {
        _gatedDiagnostics = redactToken(_gatedDiagnostics, token);
        throw StateError('token leaked into catalog state');
      }
    }
  }
}

const _touch = Size(48, 48);

/// Workbench panel listing official packs, capability preflight, and a
/// gated Hugging Face token field (`obscureText: true`).
class ModelPackManagerPanel extends StatefulWidget {
  const ModelPackManagerPanel({super.key, this.controller, this.transfer});

  final EditorModelCatalogController? controller;
  final EditorModelPackTransferController? transfer;

  @override
  State<ModelPackManagerPanel> createState() => _ModelPackManagerPanelState();
}

class _ModelPackManagerPanelState extends State<ModelPackManagerPanel> {
  late final EditorModelCatalogController _controller;
  late final bool _owned;
  final _token = TextEditingController();

  @override
  void initState() {
    super.initState();
    _owned = widget.controller == null;
    _controller = widget.controller ?? EditorModelCatalogController();
    _controller.addListener(_onChange);
    widget.transfer?.addListener(_onChange);
  }

  @override
  void didUpdateWidget(covariant ModelPackManagerPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.transfer != widget.transfer) {
      oldWidget.transfer?.removeListener(_onChange);
      widget.transfer?.addListener(_onChange);
    }
  }

  void _onChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.transfer?.removeListener(_onChange);
    _controller.removeListener(_onChange);
    if (_owned) _controller.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _token.text;
    _token.clear();
    await _controller.submitGatedToken(value);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _controller;
    final error = catalog.gatedErrorCode;
    return EditingBayTheme.wrap(
      panel: EditingBayPanelId.modelPackManager,
      child: ExpansionTile(
        leading: editingBayPanelLeading(EditingBayPanelId.modelPackManager),
        key: const Key('model-pack-manager-panel'),
        title: const Text('Model packs and AI capability readiness'),
        children: [
          EditingBayHonestyFrame(
            child: const Text(
              'Official local packs and the gated V-017 repository. '
              'Missing packs refuse AI features with an explicit code. '
              'Manual editing stays available. Commercial license clearance '
              'is not claimed. V-017 file digests are not invented.',
            ),
          ),
          const SizedBox(height: 8),
          EditingBayHonestyFrame(
            child: Text(
              'License warning: official packs and V-017 stay '
              'unknown / allow_with_warning unless a Studio commercial grant '
              'is recorded. No grant is minted here.',
              key: const Key('model-pack-license-banner'),
            ),
          ),
          Text(
            'Manual editing available: ${catalog.manualEditingAvailable}',
            key: const Key('model-pack-manual-edit-available'),
          ),
          const SizedBox(height: 8),
          ..._diskBanner(widget.transfer),
          for (final pack in catalog.packs) _packRow(pack, widget.transfer),
          const SizedBox(height: 8),
          const Text('Capability preflight'),
          for (final capability in officialEditorAiCapabilities)
            Builder(
              builder: (context) {
                final result = catalog.preflight(capability.id);
                return ListTile(
                  key: Key('model-pack-capability-${capability.id}'),
                  title: Text(capability.label),
                  subtitle: Text(
                    result.ready
                        ? 'ready · manual editing available'
                        : '${result.refusalCode} · manual editing available',
                    key: Key(
                      'model-pack-capability-preflight-${capability.id}',
                    ),
                  ),
                  minVerticalPadding: 12,
                );
              },
            ),
          const SizedBox(height: 8),
          const Text('V-017 gated Hugging Face token'),
          Text(
            'Official card: ${officialV017StableAudioOpenSmallRepo.cardUrl}',
            key: const Key('gated-card-url'),
          ),
          TextField(
            key: const Key('gated-token-field'),
            controller: _token,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Hugging Face token (not stored)',
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('gated-token-submit'),
            style: OutlinedButton.styleFrom(minimumSize: _touch),
            onPressed: _submit,
            child: const Text('Submit token for gated preflight'),
          ),
          if (error != null)
            Text(
              '$error'
              '${catalog.gatedCardUrl == null ? '' : ' · card=${catalog.gatedCardUrl}'}'
              '${catalog.gatedDiagnostics.isEmpty ? '' : ' · ${catalog.gatedDiagnostics}'}',
              key: const Key('gated-error'),
            ),
        ],
      ),
    );
  }

  List<Widget> _diskBanner(EditorModelPackTransferController? transfer) {
    if (transfer == null) return const [];
    final available = transfer.lastAvailableDiskBytes;
    final reclaimed = transfer.lastReclaimedBytes;
    return [
      Text(
        'Disk space: '
        '${available == null ? 'not probed' : '$available bytes available'}'
        '${reclaimed == null ? '' : ' · reclaimed $reclaimed bytes'}'
        '${transfer.lastErrorCode == null ? '' : ' · ${transfer.lastErrorCode}'}',
        key: const Key('model-pack-disk-banner'),
      ),
      Text(
        'Transfer manual editing available: ${transfer.manualEditingAvailable}',
        key: const Key('model-pack-transfer-manual-edit'),
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _packRow(
    EditorModelPackEntry pack,
    EditorModelPackTransferController? transfer,
  ) {
    final progress = transfer?.progressFor(pack.id);
    final phase = progress?.phase ?? ModelPackTransferPhase.idle;
    final active =
        phase == ModelPackTransferPhase.downloading ||
        phase == ModelPackTransferPhase.checkingDisk ||
        phase == ModelPackTransferPhase.verifying;
    final paused = phase == ModelPackTransferPhase.paused;
    final installed =
        pack.status == ModelPackUiStatus.ready ||
        pack.status == ModelPackUiStatus.installed;
    return Column(
      key: Key('model-pack-row-${pack.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Text(pack.title),
          subtitle: Text(
            '${pack.id} · ${pack.status.name}'
            '${pack.sizeBytes == null ? '' : ' · ${pack.sizeBytes} bytes'}'
            '${pack.gated ? ' · gated · pinnedDigestsReady=${pack.pinnedDigestsReady}' : ''}'
            '\n${pack.licenseBanner}',
          ),
          isThreeLine: true,
        ),
        if (transfer != null)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                key: Key('model-pack-install-${pack.id}'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: pack.gated || installed || transfer.isBusy
                    ? null
                    : () => transfer.installOrResume(pack.id),
                child: Text(paused ? 'Resume' : 'Install'),
              ),
              OutlinedButton(
                key: Key('model-pack-resume-${pack.id}'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: pack.gated || !paused || transfer.isBusy
                    ? null
                    : () => transfer.installOrResume(pack.id),
                child: const Text('Resume'),
              ),
              OutlinedButton(
                key: Key('model-pack-pause-${pack.id}'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: active ? transfer.pause : null,
                child: const Text('Pause'),
              ),
              OutlinedButton(
                key: Key('model-pack-cancel-${pack.id}'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: active ? transfer.cancel : null,
                child: const Text('Cancel'),
              ),
              OutlinedButton(
                key: Key('model-pack-uninstall-${pack.id}'),
                style: OutlinedButton.styleFrom(minimumSize: _touch),
                onPressed: pack.gated || !installed || transfer.isBusy
                    ? null
                    : () => transfer.uninstall(pack.id),
                child: const Text('Uninstall'),
              ),
            ],
          ),
        if (progress != null &&
            (active ||
                paused ||
                phase == ModelPackTransferPhase.failed ||
                progress.downloadedBytes > 0 ||
                progress.errorCode != null)) ...[
          const SizedBox(height: 4),
          LinearProgressIndicator(
            key: Key('model-pack-progress-${pack.id}'),
            value: progress.fraction,
            minHeight: 8,
          ),
          Text(
            'Transfer: ${phase.name}'
            ' · ${progress.downloadedBytes}/${progress.totalBytes}'
            ' · resumedFrom ${progress.resumedFromBytes}'
            '${progress.requiredDiskBytes == null ? '' : ' · need ${progress.requiredDiskBytes}'}'
            '${progress.availableDiskBytes == null ? '' : ' · have ${progress.availableDiskBytes}'}'
            '${progress.reclaimedBytes == null ? '' : ' · reclaimed ${progress.reclaimedBytes}'}'
            '${progress.errorCode == null ? '' : ' · ${progress.errorCode}'}'
            '${progress.message.isEmpty ? '' : ' · ${progress.message}'}',
            key: Key('model-pack-transfer-status-${pack.id}'),
          ),
        ],
      ],
    );
  }
}
