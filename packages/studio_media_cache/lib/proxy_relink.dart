library;

import 'studio_media_cache.dart';

enum ProxyMode { original, half, quarter }

enum ProxyStatus { none, generating, ready, failed }

enum MediaBinType { video, audio, image, prefab }

enum MediaBinStatus { online, offline, proxy }

final class ProxyArtifact {
  const ProxyArtifact({
    required this.uri,
    required this.sourceHash,
    required this.hash,
    required this.mode,
    required this.width,
    required this.height,
  });
  final String uri, sourceHash, hash;
  final ProxyMode mode;
  final int width, height;
  Map<String, dynamic> toJson() => {
    'uri': uri,
    'sourceHash': sourceHash,
    'hash': hash,
    'mode': mode.name,
    'width': width,
    'height': height,
  };
  factory ProxyArtifact.fromJson(Map<String, dynamic> d) => ProxyArtifact(
    uri: d['uri'] as String,
    sourceHash: d['sourceHash'] as String,
    hash: d['hash'] as String,
    mode: ProxyMode.values.byName(d['mode'] as String),
    width: d['width'] as int,
    height: d['height'] as int,
  );
}

final class MediaBinEntry {
  MediaBinEntry({
    required this.source,
    required this.name,
    required this.type,
    this.offline = false,
    List<String> tags = const [],
    List<ProxyArtifact> proxies = const [],
    this.proxyOverride,
  }) : tags = List.unmodifiable(tags),
       proxies = List.unmodifiable(proxies);
  final MediaCacheSource source;
  final String name;
  final MediaBinType type;
  final bool offline;
  final List<String> tags;
  final List<ProxyArtifact> proxies;
  final ProxyMode? proxyOverride;
  String get id => source.assetId;
  MediaBinEntry copyWith({
    MediaCacheSource? source,
    bool? offline,
    List<ProxyArtifact>? proxies,
    ProxyMode? proxyOverride,
    bool clearProxyOverride = false,
  }) => MediaBinEntry(
    source: source ?? this.source,
    name: name,
    type: type,
    offline: offline ?? this.offline,
    tags: tags,
    proxies: proxies ?? this.proxies,
    proxyOverride: clearProxyOverride
        ? null
        : proxyOverride ?? this.proxyOverride,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'type': type.name,
    'uri': source.uri,
    'hash': source.sourceHash,
    'durationUs': source.durationUs,
    'sampleRate': source.sampleRate,
    'channels': source.channels,
    'offline': offline,
    'tags': tags,
    'proxyOverride': proxyOverride?.name,
    'proxies': [for (final p in proxies) p.toJson()],
  };
  factory MediaBinEntry.fromJson(Map<String, dynamic> d) => MediaBinEntry(
    source: MediaCacheSource(
      assetId: d['id'] as String,
      sourceHash: d['hash'] as String,
      uri: d['uri'] as String,
      durationUs: d['durationUs'] as int,
      sampleRate: d['sampleRate'] as int,
      channels: d['channels'] as int,
    ),
    name: d['name'] as String,
    type: MediaBinType.values.byName(d['type'] as String),
    offline: d['offline'] as bool,
    tags: List<String>.from(d['tags'] as List),
    proxies: [
      for (final p in d['proxies'] as List)
        ProxyArtifact.fromJson(Map<String, dynamic>.from(p as Map)),
    ],
    proxyOverride: d['proxyOverride'] == null
        ? null
        : ProxyMode.values.byName(d['proxyOverride'] as String),
  );
}

abstract interface class ProxyGeneratorPort {
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode);
}

typedef MediaProbe = Future<MediaBinEntry> Function(String uri);

final class ProxyMediaManager {
  ProxyMediaManager({this.generator});
  final ProxyGeneratorPort? generator;
  ProxyMode globalMode = ProxyMode.original;
  final _states = <String, ProxyStatus>{};
  final _pending = <String, Future<ProxyArtifact>>{};
  ProxyStatus status(MediaBinEntry entry, ProxyMode mode) =>
      _states['${entry.source.sourceHash}:${mode.name}'] ??
      (entry.proxies.any(
            (p) => p.mode == mode && p.sourceHash == entry.source.sourceHash,
          )
          ? ProxyStatus.ready
          : ProxyStatus.none);
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode) {
    if (mode == ProxyMode.original ||
        entry.type != MediaBinType.video ||
        entry.offline ||
        generator == null) {
      return Future.error(const MediaCacheException('PROXY_UNAVAILABLE'));
    }
    final key = '${entry.source.sourceHash}:${mode.name}';
    return _pending.putIfAbsent(key, () async {
      _states[key] = ProxyStatus.generating;
      try {
        final artifact = await generator!.generate(entry, mode);
        if (artifact.sourceHash != entry.source.sourceHash ||
            artifact.mode != mode) {
          throw const MediaCacheException('PROXY_SOURCE_MISMATCH');
        }
        _states[key] = ProxyStatus.ready;
        return artifact;
      } catch (_) {
        _states[key] = ProxyStatus.failed;
        rethrow;
      } finally {
        _pending.remove(key);
      }
    });
  }

  MediaCacheSource playbackSource(MediaBinEntry entry) {
    final mode = entry.proxyOverride ?? globalMode;
    if (mode == ProxyMode.original) {
      if (entry.offline) throw const MediaCacheException('MEDIA_OFFLINE');
      return entry.source;
    }
    final matching = entry.proxies.where(
      (p) => p.mode == mode && p.sourceHash == entry.source.sourceHash,
    );
    if (matching.isEmpty) throw const MediaCacheException('PROXY_NOT_READY');
    final p = matching.first;
    return MediaCacheSource(
      assetId: entry.id,
      sourceHash: p.hash,
      uri: p.uri,
      durationUs: entry.source.durationUs,
      sampleRate: entry.source.sampleRate,
      channels: entry.source.channels,
    );
  }
}

final class OfflineRelinkService {
  const OfflineRelinkService();
  Future<List<MediaBinEntry>> detect(
    List<MediaBinEntry> entries,
    Future<bool> Function(String) exists,
  ) async => [
    for (final e in entries) e.copyWith(offline: !await exists(e.source.uri)),
  ];
  List<MediaBinEntry> candidates(
    MediaBinEntry entry,
    List<MediaBinEntry> files,
  ) {
    final result = files
        .where(
          (f) =>
              f.source.sourceHash == entry.source.sourceHash ||
              (f.name == entry.name &&
                  f.source.durationUs == entry.source.durationUs),
        )
        .toList();
    result.sort(
      (a, b) => (b.source.sourceHash == entry.source.sourceHash ? 1 : 0)
          .compareTo(a.source.sourceHash == entry.source.sourceHash ? 1 : 0),
    );
    return result;
  }

  MediaBinEntry relink(MediaBinEntry entry, MediaBinEntry candidate) {
    if (candidate.offline ||
        candidate.source.sourceHash != entry.source.sourceHash ||
        candidate.type != entry.type ||
        candidate.source.durationUs != entry.source.durationUs) {
      throw const MediaCacheException('RELINK_IDENTITY_MISMATCH');
    }
    return entry.copyWith(
      offline: false,
      source: MediaCacheSource(
        assetId: entry.id,
        sourceHash: entry.source.sourceHash,
        uri: candidate.source.uri,
        durationUs: entry.source.durationUs,
        sampleRate: entry.source.sampleRate,
        channels: entry.source.channels,
      ),
    );
  }
}

final class MediaBinController {
  MediaBinType? type;
  MediaBinStatus? status;
  String query = '';
  Set<String> tags = {};
  List<MediaBinEntry> filter(Iterable<MediaBinEntry> entries) => entries
      .where(
        (e) =>
            (type == null || type == e.type) &&
            (status == null ||
                (status == MediaBinStatus.offline
                    ? e.offline
                    : status == MediaBinStatus.online
                    ? !e.offline
                    : e.proxies.isNotEmpty)) &&
            '${e.name} ${e.tags.join(' ')}'.toLowerCase().contains(
              query.toLowerCase(),
            ) &&
            tags.every(e.tags.contains),
      )
      .toList();
}
