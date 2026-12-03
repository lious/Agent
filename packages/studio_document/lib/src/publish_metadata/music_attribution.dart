part of 'publish_metadata.dart';

/// One audio / BGM cue used in a cut, with license and time-range metadata.
final class MusicTrackAttribution {
  MusicTrackAttribution({
    required this.trackId,
    required this.title,
    required this.artist,
    required this.licenseType,
    required this.licenseId,
    required this.startMs,
    required this.endMs,
    this.sourceUrl,
  }) {
    _validateId(trackId, field: 'trackId');
    _validateText(title, field: 'title');
    _validateText(artist, field: 'artist');
    _validateText(licenseId, field: 'licenseId');
    if (sourceUrl != null) {
      _validateText(sourceUrl!, field: 'sourceUrl', maxChars: _maxUrlChars);
    }
    if (startMs < 0 || startMs >= endMs) {
      throw PublishMetadataException(
        PublishMetadataCodes.musicInvalidRange,
        path: 'startMs',
        message:
            'expected 0 <= startMs < endMs, got startMs=$startMs, '
            'endMs=$endMs',
      );
    }
  }

  factory MusicTrackAttribution.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return MusicTrackAttribution(
      trackId: _asString(map['trackId'], field: 'trackId'),
      title: _asString(map['title'], field: 'title'),
      artist: _asString(map['artist'], field: 'artist'),
      licenseType: _parseLicenseType(map['licenseType'], field: 'licenseType'),
      licenseId: _asString(map['licenseId'], field: 'licenseId'),
      sourceUrl: _emptyToNull(_asStringOrNull(map['sourceUrl'])),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asInt(map['endMs'], field: 'endMs'),
    );
  }

  final String trackId, title, artist, licenseId;
  final MusicLicenseType licenseType;
  final String? sourceUrl;
  final int startMs, endMs;

  /// Duration of this cue in milliseconds.
  int get durationMs => endMs - startMs;

  /// True when [endMs] (and [startMs]) sit inside [totalDurationMs].
  bool fitsWithin(int? totalDurationMs) {
    if (totalDurationMs == null) return true;
    return startMs < totalDurationMs && endMs <= totalDurationMs;
  }

  Map<String, Object?> toJson() => {
    'artist': artist,
    'endMs': endMs,
    'licenseId': licenseId,
    'licenseType': licenseType.name,
    'sourceUrl': sourceUrl,
    'startMs': startMs,
    'title': title,
    'trackId': trackId,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is MusicTrackAttribution && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable, deterministically ordered music-credit manifest.
final class MusicAttributionManifest {
  MusicAttributionManifest({
    required this.id,
    required List<MusicTrackAttribution> tracks,
    this.totalDurationMs,
  }) : tracks = List.unmodifiable(tracks) {
    _validateId(id, field: 'id');
    _validateResourceLimit(this.tracks.length, _maxTracks, field: 'tracks');
    if (totalDurationMs != null) {
      _validateNonNegativeInt(totalDurationMs!, field: 'totalDurationMs');
    }
    final seen = <String>{};
    for (var i = 0; i < this.tracks.length; i++) {
      final track = this.tracks[i];
      if (!seen.add(track.trackId)) {
        throw PublishMetadataException(
          PublishMetadataCodes.invalidId,
          path: 'tracks[$i].trackId',
          message: 'duplicate track id "${track.trackId}"',
        );
      }
      if (track.title.trim().isEmpty) {
        throw PublishMetadataException(
          PublishMetadataCodes.musicEmptyTitle,
          path: 'tracks[$i].title',
          message: 'track title must not be empty',
        );
      }
      if (track.artist.trim().isEmpty) {
        throw PublishMetadataException(
          PublishMetadataCodes.musicEmptyArtist,
          path: 'tracks[$i].artist',
          message: 'track artist must not be empty',
        );
      }
      if (track.licenseId.trim().isEmpty) {
        throw PublishMetadataException(
          PublishMetadataCodes.musicEmptyLicenseId,
          path: 'tracks[$i].licenseId',
          message: 'license id must not be empty',
        );
      }
      if (!track.fitsWithin(totalDurationMs)) {
        throw PublishMetadataException(
          PublishMetadataCodes.musicExceedsDuration,
          path: 'tracks[$i]',
          message:
              'track "${track.trackId}" (${track.startMs}-${track.endMs} ms) '
              'exceeds total duration $totalDurationMs ms',
        );
      }
    }
  }

  factory MusicAttributionManifest.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return MusicAttributionManifest(
      id: _asString(map['id'], field: 'id'),
      tracks: [
        for (final item in _asMapList(map['tracks'], 'tracks'))
          MusicTrackAttribution.fromJson(item),
      ],
      totalDurationMs: _asIntOrNull(
        map['totalDurationMs'],
        field: 'totalDurationMs',
      ),
    );
  }

  final String id;
  final List<MusicTrackAttribution> tracks;
  final int? totalDurationMs;

  /// Tracks sorted by start, end, title, then track id (stable credit order).
  List<MusicTrackAttribution> get sortedTracks {
    final copy = [...tracks];
    copy.sort(_compareTracks);
    return List.unmodifiable(copy);
  }

  /// Deterministic credit block, one line per track in [sortedTracks] order.
  ///
  /// CC-BY rows always include an explicit `Attribution: <artist>` clause.
  String get creditBlock {
    final ordered = sortedTracks;
    if (ordered.isEmpty) return '';
    final useHours = usesHourTimestampFormat(
      totalDurationMs: totalDurationMs,
      timestampsMs: [
        for (final track in ordered) ...[track.startMs, track.endMs],
      ],
    );
    return [
      for (final track in ordered) _formatCreditLine(track, useHours: useHours),
    ].join('\n');
  }

  Map<String, Object?> toJson() => {
    'creditBlock': creditBlock,
    'id': id,
    'schemaVersion': musicAttributionSchemaVersion,
    'totalDurationMs': totalDurationMs,
    'tracks': [for (final track in tracks) track.toJson()],
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is MusicAttributionManifest && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int _compareTracks(MusicTrackAttribution a, MusicTrackAttribution b) {
  final start = a.startMs.compareTo(b.startMs);
  if (start != 0) return start;
  final end = a.endMs.compareTo(b.endMs);
  if (end != 0) return end;
  final title = a.title.compareTo(b.title);
  if (title != 0) return title;
  return a.trackId.compareTo(b.trackId);
}

String _formatCreditLine(
  MusicTrackAttribution track, {
  required bool useHours,
}) {
  final range = formatPublishTimestampRange(
    track.startMs,
    track.endMs,
    useHours: useHours,
  );
  final license = track.licenseType.displayName;
  final buffer = StringBuffer(
    '[$range] "${track.title}" by ${track.artist}. '
    'License: $license (${track.licenseId}).',
  );
  if (track.licenseType == MusicLicenseType.ccBy) {
    buffer.write(' Attribution: ${track.artist}.');
  }
  if (track.sourceUrl != null && track.sourceUrl!.trim().isNotEmpty) {
    buffer.write(' Source: ${track.sourceUrl}.');
  }
  return buffer.toString();
}

/// Combined publish package: chapters, rendered platform copy and music credits.
final class CreatorPublishBundle {
  CreatorPublishBundle({
    required this.id,
    this.title,
    this.author,
    this.chapters,
    this.platformMetadata,
    required this.music,
  }) {
    _validateId(id, field: 'id');
    if (title != null) _validateText(title!, field: 'title');
    if (author != null) _validateText(author!, field: 'author');
  }

  factory CreatorPublishBundle.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawChapters = map['chapters'];
    final rawPlatform = map['platformMetadata'];
    return CreatorPublishBundle(
      id: _asString(map['id'], field: 'id'),
      title: _emptyToNull(_asStringOrNull(map['title'])),
      author: _emptyToNull(_asStringOrNull(map['author'])),
      chapters: rawChapters == null
          ? null
          : ChapterTimestampBuildResult.fromJson(
              _requireMap(rawChapters, 'chapters'),
            ),
      platformMetadata: rawPlatform == null
          ? null
          : PlatformMetadataValidationResult.fromJson(
              _requireMap(rawPlatform, 'platformMetadata'),
            ),
      music: MusicAttributionManifest.fromJson(
        _requireMap(map['music'], 'music'),
      ),
    );
  }

  final String id;
  final String? title;
  final String? author;
  final ChapterTimestampBuildResult? chapters;
  final PlatformMetadataValidationResult? platformMetadata;
  final MusicAttributionManifest music;

  /// Chapter block from [chapters], or an empty string when omitted.
  String get chapterBlock => chapters?.chapterBlock ?? '';

  /// Deterministic music credit block from [music].
  String get creditBlock => music.creditBlock;

  Map<String, Object?> toJson() => {
    'author': author,
    'chapters': chapters?.toJson(),
    'id': id,
    'music': music.toJson(),
    'platformMetadata': platformMetadata?.toJson(),
    'schemaVersion': creatorPublishBundleSchemaVersion,
    'title': title,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is CreatorPublishBundle && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
