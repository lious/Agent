import 'package:studio_contracts/studio_contracts.dart';

import 'play_lan_protocol.dart';

/// Delivers play envelopes through a real peer request sender.
/// Still not a physical two-device claim; same-process dual endpoints OK.
final class PeerPlayLanTransport {
  PeerPlayLanTransport({
    required this.local,
    required Future<Map<String, Object?>> Function(Map<String, Object?> body)
        send,
  }) : _send = send;

  final PlayLanEndpoint local;
  final Future<Map<String, Object?>> Function(Map<String, Object?> body) _send;

  Future<bool> deliver(PlayLanEnvelope envelope) async {
    final response = await _send({
      'operation': 'play.deliver',
      'envelope': envelope.toJson(),
    });
    final accepted = response['accepted'] == true;
    if (accepted) {
      // Local bookkeeping for delivered ack path stays with caller.
    }
    return accepted;
  }

  Future<PlayLanEnvelope> requestSnapshot({
    required PlayLanEndpoint responderView,
    required int sentAtMs,
  }) async {
    final request = local.compose(
      kind: PlayLanMessageKind.snapshotRequest,
      payload: const {'what': 'view'},
      sentAtMs: sentAtMs,
    );
    final response = await _send({
      'operation': 'play.deliver',
      'envelope': request.toJson(),
      'expect': 'snapshot',
    });
    final raw = response['envelope'];
    if (raw is! Map) throw const StudioException(playLanUnexpectedKind);
    return PlayLanEnvelope.parse(Map<String, Object?>.from(raw));
  }
}

/// Host-side applicator for `play.deliver` peer operations.
final class PeerPlayDeliveryHost {
  PeerPlayDeliveryHost(this.endpoint);

  final PlayLanEndpoint endpoint;

  Map<String, Object?> handle(Map<String, Object?> body) {
    final raw = body['envelope'];
    if (raw is! Map) throw const StudioException(playLanUnexpectedKind);
    final envelope = PlayLanEnvelope.parse(Map<String, Object?>.from(raw));
    if (body['expect'] == 'snapshot' &&
        envelope.kind == PlayLanMessageKind.snapshotRequest) {
      final reply = endpoint.replyToSnapshotRequest(
        envelope,
        sentAtMs: (body['replyAtMs'] as int?) ?? envelope.sentAtMs + 1,
      );
      return {'accepted': true, 'envelope': reply.toJson()};
    }
    final accepted = endpoint.receive(envelope);
    return {'accepted': accepted};
  }
}
