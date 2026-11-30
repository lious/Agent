import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';

final class TransportSlice {
  const TransportSlice({
    required this.bytes,
    required this.start,
    required this.totalLength,
    required this.rangeSatisfied,
  });

  final List<int> bytes;
  final int start, totalLength;
  final bool rangeSatisfied;
}

/// Byte source for a model pack payload. Tests may use an in-memory
/// fixture; this is not a production CDN client and does not fetch
/// real model weights.
abstract class ModelPackTransport {
  Future<TransportSlice> fetch(
    Uri url, {
    required int start,
    required int endInclusive,
  });
}

/// In-memory fixture transport with optional interruption after N chunks.
final class MemoryModelPackTransport implements ModelPackTransport {
  MemoryModelPackTransport(List<int> payload, {this.failAfterChunks})
    : payload = List.unmodifiable(payload);

  final List<int> payload;
  final int? failAfterChunks;
  int chunksServed = 0;

  @override
  Future<TransportSlice> fetch(
    Uri url, {
    required int start,
    required int endInclusive,
  }) async {
    if (failAfterChunks != null && chunksServed >= failAfterChunks!) {
      throw const StudioException(modelPackTransferInterrupted, 'range');
    }
    if (start < 0 || start >= payload.length || endInclusive < start) {
      throw const StudioException('INVALID_ID', 'range');
    }
    final end = endInclusive >= payload.length
        ? payload.length - 1
        : endInclusive;
    chunksServed += 1;
    return TransportSlice(
      bytes: payload.sublist(start, end + 1),
      start: start,
      totalLength: payload.length,
      rangeSatisfied: start > 0 || end + 1 < payload.length,
    );
  }
}

/// Fixture transport that serves several pack URLs from one shared module.
final class RoutedModelPackTransport implements ModelPackTransport {
  RoutedModelPackTransport(
    Map<Uri, List<int>> payloads, {
    this.failAfterChunks = const {},
  }) : payloads = Map<Uri, List<int>>.unmodifiable({
         for (final entry in payloads.entries)
           entry.key: List<int>.unmodifiable(entry.value),
       });

  final Map<Uri, List<int>> payloads;
  final Map<Uri, int> failAfterChunks;
  final Map<Uri, int> chunksServed = {};

  @override
  Future<TransportSlice> fetch(
    Uri url, {
    required int start,
    required int endInclusive,
  }) async {
    final payload = payloads[url];
    if (payload == null) {
      throw const StudioException('INVALID_ID', 'url');
    }
    final served = chunksServed[url] ?? 0;
    final limit = failAfterChunks[url];
    if (limit != null && served >= limit) {
      throw const StudioException(modelPackTransferInterrupted, 'range');
    }
    if (start < 0 || start >= payload.length || endInclusive < start) {
      throw const StudioException('INVALID_ID', 'range');
    }
    final end = endInclusive >= payload.length
        ? payload.length - 1
        : endInclusive;
    chunksServed[url] = served + 1;
    return TransportSlice(
      bytes: payload.sublist(start, end + 1),
      start: start,
      totalLength: payload.length,
      rangeSatisfied: start > 0 || end + 1 < payload.length,
    );
  }
}
