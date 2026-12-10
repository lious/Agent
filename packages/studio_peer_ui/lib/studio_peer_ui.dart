import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:studio_peer_io/studio_peer_io.dart';
import 'package:studio_peer_io/peer_sync_channel.dart';
import 'package:studio_peer_io/peer_guide_connect.dart';
import 'package:studio_peer_io/collab_peer_sync_ops.dart';
import 'package:studio_peer_io/collab_peer_sync_bridge.dart';
import 'package:studio_peer_io/peer_invite.dart';
import 'package:studio_peer_io/peer_discovery.dart';
import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_peer_io/compute_session.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' show rawBytesHash;
import 'package:uuid/uuid.dart';

import 'native_identity.dart';
import 'peer_invite_fields.dart';
export 'native_identity.dart';
export 'peer_invite_fields.dart';


/// Live subscribe frames carry the sync-log seq at the top level.
/// A jump of more than one means a sequence gap (or a visibility skip).
/// Either way the collab catch-up path is safe to run once.
bool collabLiveSubscribeSequenceGap({
  required int? lastConfirmedSyncSeq,
  required int frameSeq,
}) {
  // No previous live seq means the local watermark is still the start (0).
  // A first live frame past seq 1 is a gap: earlier logged events were not pushed.
  final last = lastConfirmedSyncSeq ?? 0;
  return frameSeq > last + 1;
}

/// Explicit human pairing UI. No listener, key generation or metadata transfer
/// occurs on startup. Public offer/invitation never contains private PEM.
class PeerPanel extends StatefulWidget {
  const PeerPanel({
    super.key,
    required this.storageScope,
    required this.lockPath,
    required this.createSession,
    required this.listRecovery,
    required this.recoverSession,
    this.collabLedger,
    this.onCollabSyncReady,
    this.onCollabSyncCleared,
    this.onCollabPushProposal,
    this.discovery,
    this.onPlaySendReady,
    this.onPlaySendCleared,
    this.onPairedPeerDeviceId,
    this.playDeliverHandler,
    this.onPlayEnvelope,
    this.resolvePlayScopes,
    this.onCatchUpRequested,
    this.onConfirmedSyncSeq,
  });
  final String storageScope, lockPath;
  final ComputeSessionCoordinator Function(String id) createSession;
  final List<Map<String, dynamic>> Function(String ownerFingerprint)
  listRecovery;
  final ComputeSessionCoordinator Function(
    String sessionId,
    String planHash,
    String ownerFingerprint,
  )
  recoverSession;
  /// Current open-draft collab ledger (from shell bridge). Null until a draft opens.
  final CollabLedger? Function()? collabLedger;
  final void Function(CollabPeerSyncHooks hooks)? onCollabSyncReady;
  final VoidCallback? onCollabSyncCleared;
  /// Foreground subscribe delivers fetched proposals here.
  final void Function(EditProposal proposal)? onCollabPushProposal;
  /// Defaults to [UnavailablePeerDiscovery] (honest: system mDNS not claimed).
  final PeerDiscovery? discovery;
  final void Function(
    Future<Map<String, Object?>> Function(Map<String, Object?> body) send,
  )? onPlaySendReady;
  final VoidCallback? onPlaySendCleared;
  /// Offer deviceId of the hosted/joined peer when pairing is live.
  final void Function(String? deviceId)? onPairedPeerDeviceId;
  /// Optional host-side play.deliver applicator from the open play page.
  final Future<Map<String, dynamic>?> Function(
    String fingerprint,
    Map<String, dynamic> body,
  )? Function()? playDeliverHandler;
  final void Function(Map<String, Object?> envelope)? onPlayEnvelope;

  /// Optional: map paired peer (fingerprint, offer deviceId) → play scopes
  /// when that device is already registered on the open play session.
  /// Null result means unmapped; confidential play stays unpushed.
  final Set<String>? Function(String fingerprint, String peerDeviceId)?
      resolvePlayScopes;
  /// Called when the subscribe stream ends so the app can catch up gaps
  /// without treating play events as edit proposals.
  final Future<void> Function()? onCatchUpRequested;
  /// Top-level sync-log seq on a subscribe frame (not play envelope seq).
  final void Function(int seq)? onConfirmedSyncSeq;
  @override
  State<PeerPanel> createState() => _PeerPanelState();
}

class _PeerPanelState extends State<PeerPanel> {
  final _address = TextEditingController(text: '127.0.0.1'),
      _paste = TextEditingController(),
      _confirm = TextEditingController(),
      _public = TextEditingController(),
      _node = TextEditingController(text: 'digest-0');
  final _sourceFile = TextEditingController(),
      _recovery = TextEditingController();
  bool _recoveryConsent = false;
  List<int>? _frozenBlob;
  String? _preparedPath;
  bool _blobConsent = false;
  NativeIdentity? _identity;
  ComputeSessionCoordinator? _session;
  bool _consent = false, _lan = false, _busy = false;
  String _status =
      'No peer endpoint enabled. Linux identity provisioning only; no relay/cloud fallback.';
  final _passcodeIndex = PeerPasscodeIndex();
  String _issuedPasscode = '';
  String _joinPasscode = '';
  String _qrPreview = '';
  bool _qrFits = false;
  bool _hostAddressKnown = false;
  String _guideFingerprint = '';
  String? _observedHostCertPem;
  PeerTlsClient? _syncClient;
  CollabPeerSyncOps? _syncOps;
  String? _hostedPeerDeviceId;
  String? _hostedPeerFingerprint;
  PeerSyncStreamReader? _subscribeReader;
  bool _pushPumpRunning = false;
  int? _lastSubscribeSyncSeq;
  bool _fingerprintConfirmedLocally = false;
  late final PeerDiscovery _discovery;
  String _discoveryStatus = '系统发现未探测';
  final List<PeerDiscoveryRecord> _discoveryRecords = [];
  StreamSubscription<PeerDiscoveryRecord>? _discoverySub;
  @override
  void initState() {
    super.initState();
    _discovery = widget.discovery ?? UnavailablePeerDiscovery();
    unawaited(_startDiscoveryBrowse());
  }

  Future<void> _startDiscoveryBrowse() async {
    try {
      await _discoverySub?.cancel();
      _discoveryRecords.clear();
      _discoverySub = _discovery.browse().listen(
        (record) {
          if (!mounted) return;
          setState(() {
            _discoveryRecords.removeWhere(
              (r) => r.serviceName == record.serviceName,
            );
            _discoveryRecords.add(record);
            _discoveryStatus = '发现列表（点选后仍须完整指纹确认；不含口令）';
          });
        },
        onError: (Object e) {
          if (!mounted) return;
          setState(() {
            _discoveryStatus =
                '系统发现不可用（未接真实 Bonjour/mDNS）；不会假装发现到设备';
            _discoveryRecords.clear();
          });
        },
      );
      // Probe once: unavailable stream errors immediately.
      setState(() {
        if (_discovery is UnavailablePeerDiscovery) {
          _discoveryStatus =
              '系统发现不可用（未接真实 Bonjour/mDNS）；不会假装发现到设备';
        } else {
          _discoveryStatus = '正在浏览显式开启监听的协调端…';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _discoveryStatus =
            '系统发现不可用（未接真实 Bonjour/mDNS）；不会假装发现到设备';
      });
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(
          () => _status = e is StudioException ? e.code : 'PEER_ACTION_FAILED',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Map<String, dynamic> _parse() {
    if (_paste.text.length > 32768) {
      throw const StudioException('PEER_INPUT_LIMIT');
    }
    final value = jsonDecode(_paste.text) as Map<String, dynamic>;
    if (value['schemaVersion'] != '1.0.0') {
      throw const StudioException('PEER_PROTOCOL_VERSION');
    }
    final fingerprint = publicCertificateFingerprint(
      value['certificatePem'] as String,
    );
    if (_confirm.text.trim() != fingerprint) {
      throw const StudioException('PAIRING_CONFIRMATION_MISMATCH');
    }
    if (value['runtimePin'] != nativeMetadataRuntimePin) {
      throw const StudioException('PEER_RUNTIME_NOT_QUALIFIED');
    }
    return value;
  }

  Future<void> _load() async {
    final identity = await NativeIdentity.open(
      storageScope: widget.storageScope,
      lockPath: widget.lockPath,
      bindAddress: _address.text.trim(),
    );
    if (mounted) {
      setState(() {
        _identity = identity;
        _public.text = jsonEncode({
          ...identity.publicOffer(),
          'runtimePin': nativeMetadataRuntimePin,
        });
        _status = 'Identity loaded from OS secure storage. Independently compare full fingerprints on both devices.';
      });
    }
  }

  Future<void> _host() async {
    if (!_consent || _identity == null) {
      throw const StudioException('PEER_EXPLICIT_CONSENT_REQUIRED');
    }
    if (_session?.isListening ?? false) {
      throw const StudioException('SESSION_ALREADY_LISTENING');
    }
    final peer = _parse(),
        fingerprint = publicCertificateFingerprint(
          peer['certificatePem'] as String,
        ),
        address = InternetAddress(_identity!.bindAddress);
    if (!address.isLoopback && !_lan) {
      throw const StudioException('PEER_LAN_NOT_ENABLED');
    }
    final session =
        _session ?? widget.createSession('session-${const Uuid().v4()}');
    session.enableRecovery(_identity!.fingerprint);
    _session = session;
    try {
      // User explicitly grants the selected fixed node, not all project files.
      final nodes = {_node.text.trim()};
      session.grant(
        fingerprint: fingerprint,
        deviceId: peer['deviceId'] as String,
        nodes: nodes,
        allowedBlobs: _blobConsent && peer['blobOffer'] is Map
            ? {
                (peer['blobOffer'] as Map)['hash'] as String:
                    (peer['blobOffer'] as Map)['size'] as int,
              }
            : const {},
      );
      final peerFp = fingerprint;
      _hostedPeerFingerprint = peerFp;
      _hostedPeerDeviceId = peer['deviceId'] as String;
      widget.onPairedPeerDeviceId?.call(_hostedPeerDeviceId);
      final port = await session.listen(
        _identity!.context(
          trustedCertificates: [peer['certificatePem'] as String],
        ),
        address,
        allowLan: _lan,
        authorizeSubscribe: (fp, body) async {
          final ops = _syncOps;
          if (ops == null) {
            // Ledger may bind later; authorize paired fingerprint only.
            return fp == peerFp && widget.collabLedger?.call() != null;
          }
          return ops.authorizeSubscribe(fp, body);
        },
        handleSyncOperation: (fp, body) async {
          final ledger = widget.collabLedger?.call();
          if (ledger == null) return null;
          final hostFp = _identity!.fingerprint;
          final ops = _syncOps ??
              CollabPeerSyncOps(
                ledger: ledger,
                passcodes: _passcodeIndex,
                authorizedFingerprints: {peerFp},
                localHostFingerprint: hostFp,
                syncHub: session.peerServer?.syncHub,
              );
          _syncOps = ops;
          ops.ledger = ledger;
          ops.authorizedFingerprints = {peerFp};
          ops.localHostFingerprint = hostFp;
          ops.syncHub = session.peerServer?.syncHub;
          ops.passcodes = _passcodeIndex;
          ops.playDeliver = widget.playDeliverHandler?.call();
          _applyPlayScopes(ops);
          return ops.handle(fp, body);
        },
      );
      if (!mounted) {
        await session.close();
        return;
      }
      final endpoint = Uri(
        scheme: 'https',
        host: address.address,
        port: port,
        path: '/studio/peer/v1',
      ).toString();
      final inviteJson = session.invitation(
        endpoint: endpoint,
        certificatePem: _identity!.certificatePem,
        nodes: nodes,
      );
      final publicInvite = PublicPeerInvite(
        schemaVersion: '1.0.0',
        certificatePem: _identity!.certificatePem,
        endpoint: endpoint,
        fingerprint: _identity!.fingerprint,
        sessionId: session.id,
        planHash: inviteJson['planHash'] as String? ?? session.plan.hash,
        nodeIds: nodes.toList(),
        expiresAtMs: DateTime.now().millisecondsSinceEpoch + 600000,
      );
      final passcode = _passcodeIndex.issue(
        invite: publicInvite,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
      final ledger = widget.collabLedger?.call();
      CollabPeerSyncOps? ops;
      // peerFp is the invited peer from the public offer (known at host listen).
      // session.peerFingerprint may still be null until claim; still wire ops so
      // the host can apply local play.deliver and push to authorized peers.
      if (ledger != null) {
        ops = CollabPeerSyncOps(
          ledger: ledger,
          passcodes: _passcodeIndex,
          authorizedFingerprints: {peerFp},
          localHostFingerprint: _identity!.fingerprint,
          syncHub: session.peerServer?.syncHub,
          playDeliver: widget.playDeliverHandler?.call(),
        );
        _syncOps = ops;
      }
      if (ops != null) {
        ops.syncHub = session.peerServer?.syncHub;
        ops.playDeliver = widget.playDeliverHandler?.call();
        _applyPlayScopes(ops);
      }
      _wireHostSync(session, ops);
      try {
        await _discovery.advertise(
          PeerDiscoveryRecord(
            serviceName: 'studio-${_identity!.fingerprint.substring(0, 8)}',
            host: address.address,
            port: port,
            fingerprintPrefix: _identity!.fingerprint.substring(0, 12),
            protocolVersion: '1.0.0',
          ),
        );
      } catch (_) {
        // Unavailable discovery: keep UI honest; listening still works.
      }

      widget.onPlaySendReady?.call((body) async {
        final ops = _syncOps;
        final fp = _identity!.fingerprint;
        if (ops != null) {
          ops.playDeliver = widget.playDeliverHandler?.call();
          _applyPlayScopes(ops);
          final result = await ops.handle(fp, Map<String, dynamic>.from(body));
          if (result == null) {
            throw const StudioException('PLAY_DELIVERY_NOT_ATTACHED');
          }
          return Map<String, Object?>.from(result);
        }
        final deliver = widget.playDeliverHandler?.call();
        if (deliver == null) {
          throw const StudioException('PLAY_DELIVERY_NOT_ATTACHED');
        }
        final result = await deliver(fp, Map<String, dynamic>.from(body));
        if (result == null) {
          throw const StudioException('PLAY_DELIVERY_NOT_ATTACHED');
        }
        return Map<String, Object?>.from(result);
      });
      setState(() {
        _public.text = jsonEncode(inviteJson);
        _issuedPasscode = passcode;
        _qrPreview = jsonEncode(publicInvite.toJson());
        _qrFits = publicInvite.fitsSingleQr();
        // Host listening is not "joiner already found a host address".
        _status =
            'Session ${session.id}: encrypted direct listener; grant expires in 10min. ${session.statuses}';
      });
    } catch (_) {
      await session.close();
      _session = null;
      rethrow;
    }
  }

  Future<void> _work() async {
    if (!_consent || _identity == null) {
      throw const StudioException('PEER_EXPLICIT_CONSENT_REQUIRED');
    }
    final invite = _parse();
    if (invite['granteeFingerprint'] != _identity!.fingerprint) {
      throw const StudioException('PEER_NOT_AUTHORIZED');
    }
    final client = PeerTlsClient(
      context: _identity!.context(
        trustedCertificates: [invite['certificatePem'] as String],
      ),
      endpoint: Uri.parse(invite['endpoint'] as String),
      serverFingerprint: _confirm.text.trim(),
    );
    try {
      final receipt = await runPeerDigest(
        client,
        invite,
        _node.text.trim(),
        operationId: 'ui-${const Uuid().v4()}',
      );
      if (mounted) {
        setState(
          () => _status =
              'Candidate persisted: ${receipt['resultHash']}. No project edit or paid operation. Collab subscribe is a separate action.',
        );
      }
    } finally {
      client.close();
    }
  }

  Future<void> _prepareBlob() async {
    if (_identity == null) throw const StudioException('IDENTITY_REQUIRED');
    final file = File(_sourceFile.text.trim());
    if (await file.length() > 16 * 1024 * 1024) {
      throw const StudioException('PEER_BLOB_QUOTA');
    }
    final builder = BytesBuilder(copy: false);
    await for (final part in file.openRead(0, 16 * 1024 * 1024 + 1)) {
      builder.add(part);
    }
    final bytes = builder.takeBytes();
    if (bytes.length > 16 * 1024 * 1024) {
      throw const StudioException('PEER_BLOB_QUOTA');
    }
    if (!mounted) return;
    _frozenBlob = bytes.asUnmodifiableView();
    _preparedPath = file.path;
    setState(() {
      _public.text = jsonEncode({
        ..._identity!.publicOffer(),
        'runtimePin': nativeMetadataRuntimePin,
        'blobOffer': {
          'hash': rawBytesHash(bytes).substring(7),
          'size': bytes.length,
        },
      });
      _status =
          'Frozen selected blob ${rawBytesHash(bytes)} (${bytes.length} bytes). Only public hash/size offered; nothing sent.';
    });
  }

  Future<void> _uploadBlob() async {
    if (!_consent ||
        _identity == null ||
        _frozenBlob == null ||
        _preparedPath != _sourceFile.text.trim()) {
      throw const StudioException('PEER_BLOB_EXPLICIT_SOURCE_REQUIRED');
    }
    final invite = _parse();
    if (invite['granteeFingerprint'] != _identity!.fingerprint) {
      throw const StudioException('PEER_NOT_AUTHORIZED');
    }
    final client = PeerTlsClient(
      context: _identity!.context(
        trustedCertificates: [invite['certificatePem'] as String],
      ),
      endpoint: Uri.parse(invite['endpoint'] as String),
      serverFingerprint: _confirm.text.trim(),
    );
    try {
      final receipt = await uploadPeerBlob(
        client,
        invite,
        _node.text.trim(),
        _frozenBlob!,
        operationId: 'blob-${const Uuid().v4()}',
      );
      if (mounted) {
        setState(
          () => _status =
              'Verified peer inbox committed ${receipt['blobHash']}; not automatically attached to a project.',
        );
      }
    } finally {
      client.close();
    }
  }


  void _applyPlayScopes(CollabPeerSyncOps ops) {
    final fp = _hostedPeerFingerprint;
    final deviceId = _hostedPeerDeviceId;
    final resolve = widget.resolvePlayScopes;
    if (fp == null || deviceId == null || resolve == null) {
      ops.playScopesByFingerprint = {};
      return;
    }
    final scopes = resolve(fp, deviceId);
    ops.playScopesByFingerprint =
        scopes == null ? {} : {fp: scopes};
  }

  Future<List<Map<String, Object?>>> _collectCatchUpPages(
    int since,
    Future<Map<String, dynamic>> Function(int cursor) load,
  ) async {
    final all = <Map<String, Object?>>[];
    var cursor = since;
    for (var i = 0; i < 64; i++) {
      final page = await load(cursor);
      final events = page['events'];
      if (events is List) {
        for (final e in events) {
          if (e is Map) all.add(Map<String, Object?>.from(e));
        }
      }
      // Oversized truncated history is a page-level snapshotRef, not an event.
      final snapRef = page['snapshotRef'];
      if (snapRef is Map) {
        all.add(Map<String, Object?>.from(snapRef));
      }
      if (page['complete'] != false) break;
      final next = page['nextSinceSeq'];
      final nextSeq = next is int ? next : int.tryParse('$next');
      if (nextSeq == null || nextSeq <= cursor) break;
      cursor = nextSeq;
    }
    return all;
  }

  String? _peerFingerprintOf(ComputeSessionCoordinator session) =>
      session.peerFingerprint;

  void _wireHostSync(
    ComputeSessionCoordinator session,
    CollabPeerSyncOps? ops,
  ) {
    final ready = widget.onCollabSyncReady;
    if (ready == null) return;
    ready(
      CollabPeerSyncHooks(
        pushSubscribed: false,
        submit: (proposal) async {
          final book = widget.collabLedger?.call();
          final server = session.peerServer;
          if (book == null || server == null) return;
          book.upsertProposal(
            proposal: proposal,
            lifecycle: ProposalLifecycle.pending,
          );
          final event = book.noteProposalAvailable(proposal.proposalId);
          await book.flushIfNeeded(force: true);
          await server.syncHub.publish(
            {
              'type': 'sync.event',
              'seq': event.seq,
              'kind': 'proposalAvailable',
              'refs': {'proposalId': proposal.proposalId},
            },
            allow: (sub) => session.peerFingerprint == sub.fingerprint,
          );
        },
        catchUp: (since) async {
          final book = widget.collabLedger?.call();
          if (book == null) return const <Map<String, Object?>>[];
          return _collectCatchUpPages(
            since,
            (cursor) async {
              final page = book.syncLog.catchUp(
                sinceSeq: cursor,
                visibleToRequester: (_) => true,
              );
              return page.toJson();
            },
          );
        },
        fetchById: (id) async {
          final book = widget.collabLedger?.call();
          final body = book?.proposalBodyById(id);
          if (body == null) return null;
          try {
            return EditProposal.fromJson(Map<String, dynamic>.from(body));
          } catch (_) {
            return null;
          }
        },
        fetchPlayById: (id) async {
          final book = widget.collabLedger?.call();
          return book?.playEnvelopeById(id);
        },
      ),
    );
  }

  void _wireJoinerSync(PeerTlsClient client, {required bool pushSubscribed}) {
    _syncClient = client;
    widget.onPlaySendReady?.call(client.send);
    final ready = widget.onCollabSyncReady;
    if (ready == null) return;
    ready(
      CollabPeerSyncHooks(
        pushSubscribed: pushSubscribed,
        submit: (proposal) async {
          await client.send({
            'operation': 'proposal.push',
            'proposal': proposal.toJson(),
          });
        },
        catchUp: (since) async {
          // Follow every page so a later page is not dropped by a one-shot read.
          return _collectCatchUpPages(
            since,
            (cursor) => client.send({
              'operation': 'sync.catchUp',
              'sinceSeq': cursor,
            }),
          );
        },
        fetchById: (id) async {
          final value = await client.send({
            'operation': 'proposal.get',
            'proposalId': id,
          });
          final proposal = value['proposal'];
          if (proposal is! Map) return null;
          try {
            return EditProposal.fromJson(Map<String, dynamic>.from(proposal));
          } catch (_) {
            return null;
          }
        },
        fetchPlayById: (id) async {
          final value = await client.send({
            'operation': 'play.get',
            'playEventId': id,
          });
          final env = value['envelope'];
          if (env is! Map) return null;
          return Map<String, Object?>.from(env);
        },
      ),
    );
  }

  /// Pair + subscribe after fingerprint confirm and ledger bind.
  /// Not tied to running an invited compute task.
  Future<void> _startCollabSubscribe() async {
    if (_identity == null) {
      throw const StudioException('IDENTITY_REQUIRED');
    }
    if (widget.collabLedger?.call() == null) {
      throw const StudioException('COLLAB_LEDGER_REQUIRED');
    }
    final invite = _parse();
    if (invite['granteeFingerprint'] != _identity!.fingerprint) {
      throw const StudioException('PEER_NOT_AUTHORIZED');
    }
    await _stopPushPump();
    _syncClient?.close();
    final client = PeerTlsClient(
      context: _identity!.context(
        trustedCertificates: [invite['certificatePem'] as String],
      ),
      endpoint: Uri.parse(invite['endpoint'] as String),
      serverFingerprint: _confirm.text.trim(),
    );
    _wireJoinerSync(client, pushSubscribed: true);
    final reader = await client.subscribe({
      'operation': 'subscribe',
      'grantId': invite['sessionId'] ?? 'collab',
      'permissionEpoch': int.tryParse('${invite['epoch'] ?? 1}') ?? 1,
    });
    _subscribeReader = reader;
    _pushPumpRunning = true;
    setState(() {
      _hostAddressKnown = true;
      _fingerprintConfirmedLocally = true;
      _status =
          'Collab subscribe confirmed; catch-up requested for events logged before this subscription (proposals stay pending until 接收).';
    });
    // Subscribe confirmation does not replay earlier log entries. One catch-up.
    try {
      await widget.onCatchUpRequested?.call();
    } catch (_) {}
    unawaited(_pumpSubscribe(client, reader));
  }


  void _noteSubscribeSyncSeq(Object? syncSeq) {
    if (syncSeq is! int) return;
    final last = _lastSubscribeSyncSeq;
    if (last == null || syncSeq > last) {
      _lastSubscribeSyncSeq = syncSeq;
    }
    widget.onConfirmedSyncSeq?.call(syncSeq);
  }

  Future<void> _pumpSubscribe(
    PeerTlsClient client,
    PeerSyncStreamReader reader,
  ) async {
    try {
      while (_pushPumpRunning && identical(_subscribeReader, reader)) {
        final frame = await reader.readJsonLine(
          timeout: const Duration(seconds: 35),
        );
        if (frame['type'] == 'sync.keepalive') continue;
        if (frame['type'] != 'sync.event') continue;
        final syncSeq = frame['seq'];
        if (syncSeq is int) {
          final last = _lastSubscribeSyncSeq;
          if (collabLiveSubscribeSequenceGap(
            lastConfirmedSyncSeq: last,
            frameSeq: syncSeq,
          )) {
            // Sequence gap on the live stream: fill via catch-up, not proposals.
            try {
              await widget.onCatchUpRequested?.call();
            } catch (_) {}
          }
        }
        if (frame['kind'] == 'play.envelope') {
          final env = frame['envelope'];
          if (env is Map) {
            widget.onPlayEnvelope?.call(Map<String, Object?>.from(env));
          }
          _noteSubscribeSyncSeq(syncSeq);
          continue;
        }
        final refs = frame['refs'];
        if (refs is! Map) continue;
        final playEventId = refs['playEventId'];
        if ((frame['kind'] == 'play.event' ||
                frame['kind'] == 'play.snapshot.hint' ||
                frame['kind'] == 'playEvent' ||
                frame['kind'] == 'playSnapshotHint') &&
            playEventId is String) {
          try {
            final value = await client.send({
              'operation': 'play.get',
              'playEventId': playEventId,
            });
            final env = value['envelope'];
            if (env is Map) {
              widget.onPlayEnvelope?.call(Map<String, Object?>.from(env));
            }
          } on StudioException catch (error) {
            if (error.code != 'PLAY_SCOPE_DENIED') rethrow;
          }
          _noteSubscribeSyncSeq(syncSeq);
          continue;
        }
        final id = refs['proposalId'];
        if (id is! String) continue;
        final value = await client.send({
          'operation': 'proposal.get',
          'proposalId': id,
        });
        final raw = value['proposal'];
        if (raw is! Map) continue;
        try {
          final proposal =
              EditProposal.fromJson(Map<String, dynamic>.from(raw));
          widget.onCollabPushProposal?.call(proposal);
          _noteSubscribeSyncSeq(syncSeq);
        } catch (_) {
          // Unsupported intent bodies are skipped; panel only submits renameTitle.
        }
      }
    } catch (_) {
      if (!_pushPumpRunning) return;
      // Refill gaps after the subscribe stream ends. Do not apply proposals.
      try {
        await widget.onCatchUpRequested?.call();
      } catch (_) {}
      if (mounted) {
        setState(
          () => _status =
              'Subscribe ended; catch-up requested to fill gaps (proposals stay pending until 接收).',
        );
      }
    } finally {
      _pushPumpRunning = false;
    }
  }

  Future<void> _stopPushPump() async {
    _pushPumpRunning = false;
    final reader = _subscribeReader;
    _subscribeReader = null;
    try {
      await reader?.cancel();
    } catch (_) {}
  }

  Future<void> _lookupPasscode() async {
    if (_identity == null) {
      throw const StudioException('IDENTITY_REQUIRED');
    }
    if (!_hostAddressKnown) {
      throw const StudioException('PEER_PASSCODE_NEEDS_ADDRESS');
    }
    // Joining UI must not send passcode lookup before local confirmation
    // against a known guide/invite fingerprint (never "any 64-char string").
    if (!peerFingerprintConfirmed(
      typed: _confirm.text,
      expected: _guideFingerprint,
    )) {
      throw const StudioException('PEER_PASSCODE_NEEDS_CERT_CONFIRM');
    }
    _fingerprintConfirmedLocally = true;
    final expected = _guideFingerprint;
    // Resolve host endpoint: prefer pasted invite, else address + guide port.
    late final Uri endpoint;
    late final String serverFp;
    final pasted = _paste.text.trim();
    if (pasted.startsWith('{')) {
      final map = jsonDecode(pasted) as Map<String, dynamic>;
      endpoint = Uri.parse(map['endpoint'] as String);
      serverFp = publicCertificateFingerprint(map['certificatePem'] as String);
      if (_confirm.text.trim() != serverFp) {
        throw const StudioException('PAIRING_CONFIRMATION_MISMATCH');
      }
    } else {
      var port = 0;
      if (pasted.contains(':')) {
        port = int.parse(pasted.split(':').last);
      } else {
        throw const StudioException('PEER_ENDPOINT_INVALID');
      }
      endpoint = Uri(
        scheme: 'https',
        host: _address.text.trim(),
        port: port,
        path: '/studio/peer/v1',
      );
      serverFp = expected;
    }
    final hostPem = pasted.startsWith('{')
        ? (jsonDecode(pasted) as Map)['certificatePem'] as String
        : _observedHostCertPem;
    if (hostPem == null) {
      throw const StudioException('GUIDE_CONNECT_NO_CERT');
    }
    final client = PeerTlsClient(
      context: _identity!.context(trustedCertificates: [hostPem]),
      endpoint: endpoint,
      serverFingerprint: serverFp,
    );
    try {
      // Flags are set true only after this UI gated confirmation. The server
      // still cannot independently verify the human check — only mTLS + flags.
      final value = await client.send({
        'operation': 'passcode.lookup',
        'passcode': _joinPasscode.trim(),
        'hostAddressAlreadyKnown': true,
        'peerCertificateConfirmed': true,
      });
      final invite = value['invite'];
      if (invite is! Map) {
        throw const StudioException('PEER_SCHEMA');
      }
      setState(() {
        _paste.text = jsonEncode(invite);
        _status =
            'Passcode returned public invite only. Re-confirm full fingerprint before authorizing; no auto-grant.';
        _consent = false;
      });
    } finally {
      client.close();
    }
  }

  void _applyPastedInviteEndpoint() {
    final pasted = _paste.text.trim();
    if (!pasted.startsWith('{')) {
      throw const StudioException('PEER_SCHEMA');
    }
    final map = jsonDecode(pasted) as Map<String, dynamic>;
    final endpoint = map['endpoint'];
    if (endpoint is! String || endpoint.isEmpty) {
      throw const StudioException('PEER_ENDPOINT_INVALID');
    }
    final uri = Uri.parse(endpoint);
    setState(() {
      if (uri.host.isNotEmpty) {
        _address.text = uri.host;
      }
      _hostAddressKnown = true;
      _fingerprintConfirmedLocally = false;
      if (map['fingerprint'] is String) {
        _guideFingerprint = map['fingerprint'] as String;
      }
      _status =
          '已从粘贴公开邀请取得主持方地址；请独立确认完整指纹后再口令/授权（邀请不含私钥）。';
    });
  }

  Future<void> _guideConnect() async {
    if (_identity == null) {
      throw const StudioException('IDENTITY_REQUIRED');
    }
    final host = _address.text.trim();
    // Port may be typed into paste field as "host:port" or use peer-bind + separate.
    // Prefer address field host and parse port from public invite endpoint if pasted.
    var port = 0;
    final endpointRaw = _paste.text.trim();
    if (endpointRaw.startsWith('{')) {
      final map = jsonDecode(endpointRaw) as Map<String, dynamic>;
      final uri = Uri.parse(map['endpoint'] as String);
      port = uri.port;
    } else if (endpointRaw.contains(':')) {
      port = int.parse(endpointRaw.split(':').last);
    } else {
      throw const StudioException('PEER_ENDPOINT_INVALID');
    }
    final session = await PeerGuideConnector.observe(
      host: host,
      port: port,
      clientContext: _identity!.context(),
    );
    setState(() {
      _guideFingerprint = session.observedFingerprint ?? '';
      _observedHostCertPem = session.observedCertificatePem;
      _hostAddressKnown = true;
      _fingerprintConfirmedLocally = false;
      _status =
          'Guide-connect observed fingerprint $_guideFingerprint. Confirm full SHA256 before any passcode/invite/task.';
    });
  }

  @override
  void dispose() {
    unawaited(_discoverySub?.cancel() ?? Future<void>.value());
    unawaited(_discovery.close());
    unawaited(_stopPushPump());
    unawaited(
      _session?.close().catchError((Object _) {}) ?? Future<void>.value(),
    );
    _syncClient?.close();
    for (final c in [
      _address,
      _paste,
      _confirm,
      _public,
      _node,
      _sourceFile,
      _recovery,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: const Text('Trusted peer session · Linux preview'),
    children: [
      Text(_status, key: const Key('peer-status')),
      TextField(
        key: const Key('peer-bind'),
        controller: _address,
        decoration: const InputDecoration(
          labelText: 'Identity/listener IP (immutable until explicit identity rotation)',
        ),
      ),
      FilledButton(
        key: const Key('peer-identity'),
        onPressed: _busy ? null : () => unawaited(_run(_load)),
        child: const Text('Create/load OS-stored device identity'),
      ),
      if (_identity != null)
        SelectableText(
          'Local certificate SHA256: ${_identity!.fingerprint}',
          key: const Key('peer-fingerprint'),
        ),
      if (_identity != null)
        PeerInviteLogicFields(
          key: const Key('peer-invite-logic-fields'),
          fingerprint: _guideFingerprint.isNotEmpty
              ? _guideFingerprint
              : _identity!.fingerprint,
          passcode: _issuedPasscode.isNotEmpty ? _issuedPasscode : _joinPasscode,
          qrFitsSingle: _qrFits,
          hostAddressKnown: _hostAddressKnown,
          qrPayloadPreview: _qrPreview,
          publicInvitePayload: _qrPreview,
          fingerprintConfirmed: _fingerprintConfirmedLocally,
          onPasscodeChanged: (v) => setState(() => _joinPasscode = v),
          onLookupPasscode: () => unawaited(_run(_lookupPasscode)),
        ),

      ListTile(
        key: const Key('peer-discovery-status'),
        title: const Text('附近协调端发现'),
        subtitle: Text(_discoveryStatus),
      ),
      if (_discoveryRecords.isEmpty)
        const ListTile(
          key: Key('peer-discovery-empty'),
          dense: true,
          title: Text('发现列表为空（不会伪装设备）'),
        )
      else
        for (final record in _discoveryRecords)
          ListTile(
            key: Key('peer-discovery-item-${record.serviceName}'),
            title: Text(record.serviceName),
            subtitle: Text(
              '${record.host}:${record.port} · fp前缀 ${record.fingerprintPrefix} · 点选后仍须完整指纹确认',
            ),
            onTap: () {
              setState(() {
                _address.text = record.host;
                _paste.text = '${record.host}:${record.port}';
                _hostAddressKnown = true;
                _fingerprintConfirmedLocally = false;
                _status =
                    '已从发现列表选中 ${record.serviceName}；口令不在发现记录中。请独立确认完整指纹后再继续。';
              });
            },
          ),
      OutlinedButton(
        key: const Key('peer-apply-pasted-invite'),
        onPressed: _busy
            ? null
            : () => _run(() async {
                  _applyPastedInviteEndpoint();
                }),
        child: const Text('应用粘贴的公开邀请（取得主持方地址）'),
      ),
      OutlinedButton(
        key: const Key('peer-guide-connect'),
        onPressed: _busy ? null : () => unawaited(_run(_guideConnect)),
        child: const Text('引导连接（只读证书，确认前不发业务数据）'),
      ),
      OutlinedButton(
        key: const Key('peer-collab-subscribe'),
        onPressed: _busy ? null : () => unawaited(_run(_startCollabSubscribe)),
        child: const Text('配对后订阅协作推送（非受邀计算）'),
      ),
      TextField(
        key: const Key('peer-public'),
        controller: _public,
        readOnly: true,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(
          labelText:
              'PUBLIC identity offer / scoped invitation (copy manually)',
        ),
      ),
      TextField(
        key: const Key('peer-paste'),
        controller: _paste,
        minLines: 2,
        maxLines: 4,
        decoration: const InputDecoration(
          labelText: 'Paste other device PUBLIC offer or invitation',
        ),
      ),
      TextField(
        key: const Key('peer-confirm'),
        controller: _confirm,
        onChanged: (v) {
          setState(() {
            // Require an independently known expected fingerprint (guide /
            // invite). Typing any 64-char string alone is not confirmation.
            _fingerprintConfirmedLocally = peerFingerprintConfirmed(
              typed: v,
              expected: _guideFingerprint,
            );
          });
        },
        decoration: const InputDecoration(
          labelText: 'Independently confirmed full remote certificate SHA256 (never autofilled)',
        ),
      ),
      TextField(
        key: const Key('peer-node'),
        controller: _node,
        decoration: const InputDecoration(
          labelText:
              'Exact node grant: digest-0 project metadata / digest-1 captions',
        ),
      ),
      CheckboxListTile(
        key: const Key('peer-consent'),
        value: _consent,
        onChanged: (v) => setState(() => _consent = v ?? false),
        title: const Text(
          'I verified the peer/runtime and permit this exact metadata CPU task (≤64KiB; no model/cloud/paid service). Blob receive requires separate consent.',
        ),
      ),
      CheckboxListTile(
        value: _lan,
        onChanged: (v) => setState(() => _lan = v ?? false),
        title: const Text(
          'Explicitly enable selected LAN IP (no NAT/relay guarantee)',
        ),
      ),
      CheckboxListTile(
        key: const Key('peer-blob-consent'),
        value: _blobConsent,
        onChanged: (v) => setState(() => _blobConsent = v ?? false),
        title: const Text(
          'Separately accept exact incoming blob hash/size in pasted offer (≤16MiB). Inbox only, not automatic project import.',
        ),
      ),
      TextField(
        key: const Key('peer-file'),
        controller: _sourceFile,
        decoration: const InputDecoration(
          labelText: 'Explicit local source file to freeze/offer (path never transmitted)',
        ),
      ),
      OutlinedButton(
        key: const Key('peer-blob-prepare'),
        onPressed: _busy ? null : () => unawaited(_run(_prepareBlob)),
        child: const Text('Freeze selected file + offer public hash/size'),
      ),
      OutlinedButton(
        key: const Key('peer-blob-upload'),
        onPressed: _busy ? null : () => unawaited(_run(_uploadBlob)),
        child: const Text('Send/resume exact granted blob to paired device'),
      ),
      FilledButton(
        key: const Key('peer-host'),
        onPressed: _busy ? null : () => unawaited(_run(_host)),
        child: const Text('Approve peer + start scoped session'),
      ),
      FilledButton(
        key: const Key('peer-work'),
        onPressed: _busy ? null : () => unawaited(_run(_work)),
        child: const Text('Run invited task on this device'),
      ),
      OutlinedButton(
        key: const Key('peer-local'),
        onPressed: _busy
            ? null
            : () => unawaited(
                _run(() async {
                  final session = _session;
                  if (session == null) {
                    throw const StudioException('SESSION_NOT_STARTED');
                  }
                  final node = _node.text.trim() == 'digest-0'
                      ? 'digest-1'
                      : 'digest-0';
                  final hash = await session.runLocalNode(node);
                  if (mounted) {
                    setState(
                      () => _status =
                          'Local $node candidate $hash; ${session.statuses}',
                    );
                  }
                }),
              ),
        child: const Text('Run other node locally in the SAME session'),
      ),
      OutlinedButton(
        key: const Key('peer-refresh'),
        onPressed: () => setState(
          () => _status = 'Persisted receipts: ${_session?.statuses}',
        ),
        child: const Text('Refresh session receipts'),
      ),
      OutlinedButton(
        key: const Key('peer-list-recovery'),
        onPressed: _busy
            ? null
            : () => unawaited(
                _run(() async {
                  if (_identity == null) {
                    throw const StudioException('IDENTITY_REQUIRED');
                  }
                  final entries = widget.listRecovery(_identity!.fingerprint);
                  setState(() {
                    _recovery.text = entries.isEmpty
                        ? ''
                        : jsonEncode(entries.first);
                    _status =
                        'Owner-bound persisted sessions (choose explicitly): ${jsonEncode(entries)}';
                  });
                }),
              ),
        child: const Text('List saved SAME-session recovery choices'),
      ),
      TextField(
        key: const Key('peer-recovery-choice'),
        controller: _recovery,
        decoration: const InputDecoration(
          labelText: 'Chosen sessionId/planHash JSON (no automatic restore)',
        ),
      ),
      CheckboxListTile(
        key: const Key('peer-recovery-consent'),
        value: _recoveryConsent,
        onChanged: (v) => setState(() => _recoveryConsent = v ?? false),
        title: const Text(
          'Explicitly recover this session and REVOKE every previous peer grant; no automatic permission renewal',
        ),
      ),
      OutlinedButton(
        key: const Key('peer-recover'),
        onPressed: _busy
            ? null
            : () => unawaited(
                _run(() async {
                  if (!_recoveryConsent || _identity == null) {
                    throw const StudioException(
                      'RECOVERY_EXPLICIT_CONSENT_REQUIRED',
                    );
                  }
                  if (_session != null) {
                    throw const StudioException(
                      'SESSION_CLOSE_BEFORE_RECOVERY',
                    );
                  }
                  if (_recovery.text.length > 4096) {
                    throw const StudioException('PEER_INPUT_LIMIT');
                  }
                  final choice =
                      jsonDecode(_recovery.text) as Map<String, dynamic>;
                  if (choice.length != 2) {
                    throw const StudioException('RECOVERY_CHOICE_INVALID');
                  }
                  final recovered = widget.recoverSession(
                    choice['sessionId'] as String,
                    choice['planHash'] as String,
                    _identity!.fingerprint,
                  );
                  setState(() {
                    _session = recovered;
                    _recoveryConsent = false;
                    _consent = false;
                    _blobConsent = false;
                    _status =
                        'Recovered SAME session ${recovered.id}, old grants revoked. No listener or peer authorization restored. ${recovered.statuses}';
                  });
                }),
              ),
        child: const Text('Recover chosen SAME session (no peer renewal)'),
      ),
      OutlinedButton(
        key: const Key('peer-revoke'),
        onPressed: _busy
            ? null
            : () => unawaited(
                _run(() async {
                  final previous = _session;
                  _session = null;
                  _syncOps = null;
                  await _stopPushPump();
                  _syncClient?.close();
                  _syncClient = null;
                  widget.onCollabSyncCleared?.call();
                  widget.onPlaySendCleared?.call();
      widget.onPairedPeerDeviceId?.call(null);
                  await previous?.close();
                  if (mounted) {
                    setState(
                      () => _status = 'Grant revoked; listener closed. Old results are fenced.',
                    );
                  }
                }),
              ),
        child: const Text('Revoke peer and stop listener'),
      ),
    ],
  );
}
