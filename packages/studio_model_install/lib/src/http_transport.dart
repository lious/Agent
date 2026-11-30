import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'transport.dart';

final _contentRange = RegExp(
  r'^bytes\s+(\d+)-(\d+)/(\d+|\*)$',
  caseSensitive: false,
);

/// HTTP Range transport for official pack payloads. Follows redirects
/// while preserving the Range header. This is not a production CDN
/// publisher and does not invent a second downloader.
final class HttpRangeModelPackTransport implements ModelPackTransport {
  HttpRangeModelPackTransport({
    HttpClient? client,
    this.maxRedirects = 8,
    this.timeout = const Duration(minutes: 5),
  }) : _owned = client == null,
       client = client ?? HttpClient() {
    if (maxRedirects <= 0) {
      throw const StudioException('INVALID_ID', 'maxRedirects');
    }
  }

  final HttpClient client;
  final bool _owned;
  final int maxRedirects;
  final Duration timeout;

  void close() {
    if (_owned) client.close(force: false);
  }

  @override
  Future<TransportSlice> fetch(
    Uri url, {
    required int start,
    required int endInclusive,
  }) async {
    if (start < 0 || endInclusive < start) {
      throw const StudioException('INVALID_ID', 'range');
    }
    var current = url;
    HttpClientResponse? response;
    for (var hop = 0; hop <= maxRedirects; hop++) {
      final request = await client.getUrl(current);
      request.followRedirects = false;
      request.headers.set(
        HttpHeaders.rangeHeader,
        'bytes=$start-$endInclusive',
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/octet-stream');
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'studio-model-install/0.1',
      );
      try {
        response = await request.close().timeout(timeout);
      } on TimeoutException {
        throw const StudioException(modelPackTransferInterrupted, 'timeout');
      }
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        await response.drain();
        if (location == null || location.isEmpty) {
          throw const StudioException(modelPackTransferInterrupted, 'redirect');
        }
        current = current.resolve(location);
        continue;
      }
      break;
    }
    final body = response;
    if (body == null) {
      throw const StudioException(modelPackTransferInterrupted, 'empty');
    }
    try {
      return await _sliceFromResponse(
        body,
        start: start,
        endInclusive: endInclusive,
      );
    } on StudioException {
      try {
        await body.drain();
      } catch (_) {
        // The body stream may already have been listened to, for
        // example after a read timeout.
      }
      rethrow;
    }
  }

  Future<TransportSlice> _sliceFromResponse(
    HttpClientResponse response, {
    required int start,
    required int endInclusive,
  }) async {
    final wanted = endInclusive - start + 1;
    if (response.statusCode == 206) {
      final header = response.headers.value(HttpHeaders.contentRangeHeader);
      if (header == null) {
        throw const StudioException(
          modelPackTransferInterrupted,
          'content-range',
        );
      }
      final match = _contentRange.firstMatch(header.trim());
      if (match == null) {
        throw const StudioException(
          modelPackTransferInterrupted,
          'content-range',
        );
      }
      final rangeStart = int.parse(match.group(1)!);
      final rangeEnd = int.parse(match.group(2)!);
      final total = match.group(3) == '*'
          ? response.contentLength
          : int.parse(match.group(3)!);
      if (rangeStart != start) {
        throw const StudioException(modelPackTransferInterrupted, 'range');
      }
      final bytes = await _readExactly(response, rangeEnd - rangeStart + 1);
      return TransportSlice(
        bytes: bytes,
        start: rangeStart,
        totalLength: total > 0 ? total : start + bytes.length,
        rangeSatisfied: true,
      );
    }
    if (response.statusCode == 200 && start == 0) {
      final total = response.contentLength;
      final bytes = await _readExactly(
        response,
        wanted,
        allowShorter: total > 0 && total < wanted,
      );
      return TransportSlice(
        bytes: bytes,
        start: 0,
        totalLength: total > 0 ? total : bytes.length,
        rangeSatisfied: total > bytes.length,
      );
    }
    throw StudioException(
      modelPackTransferInterrupted,
      'http-${response.statusCode}',
    );
  }

  Future<List<int>> _readExactly(
    HttpClientResponse response,
    int length, {
    bool allowShorter = false,
  }) async {
    final builder = BytesBuilder(copy: false);
    try {
      await for (final chunk in response.timeout(timeout)) {
        final remaining = length - builder.length;
        if (remaining <= 0) break;
        if (chunk.length <= remaining) {
          builder.add(chunk);
        } else {
          builder.add(chunk.sublist(0, remaining));
          break;
        }
      }
    } on TimeoutException {
      throw const StudioException(modelPackTransferInterrupted, 'timeout');
    }
    if (!allowShorter && builder.length != length) {
      throw const StudioException(modelPackTransferInterrupted, 'short');
    }
    return builder.takeBytes();
  }
}
