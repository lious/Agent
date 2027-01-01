import 'dart:convert';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_sdk/explicit_source_caption_crop_preview.dart';
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;
import 'package:studio_interchange/studio_interchange.dart' as exchange;

import 'professional_workbench_controller.dart';
import 'workbench_session.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

import 'closed_items_entry_shell.dart';
import 'nested_compound_editor_i18n.dart';
import 'professional_nle_adapter_i18n.dart';


part 'nested_compound_editor_controller.dart';

final Expando<StudioUiLocale> _a54ActiveLocale = Expando<StudioUiLocale>(
  'a54ActiveLocale',
);
final Expando<A54NleStatusEntry> _a54LastStatus = Expando<A54NleStatusEntry>(
  'a54LastStatus',
);
StudioUiLocale _a54CurrentTopLocale = StudioUiLocale.zhHans;

String _a54(String id, [List<String> args = const <String>[]]) =>
    ProfessionalNleAdapterI18n.format(_a54CurrentTopLocale, id, args);

Map<String, dynamic> _range(int start, int duration) => {
  'start': doc.Q.of(start, 1000000).toJson(),
  'duration': doc.Q.of(duration, 1000000).toJson(),
};
int _us(Object? q) =>
    (_double(doc.Q.fromJson(Map<String, dynamic>.from(q as Map))) * 1e6)
        .round();


Map<String, dynamic> _rangePreservingStored(
  Object? stored,
  int startUs,
  int durationUs, {
  required bool video,
}) {
  if (stored is Map &&
      stored['start'] is Map &&
      stored['duration'] is Map &&
      _us(stored['start']) == startUs &&
      _us(stored['duration']) == durationUs) {
    return {
      'start': Map<String, dynamic>.from(stored['start'] as Map),
      'duration': Map<String, dynamic>.from(stored['duration'] as Map),
    };
  }
  return _range(startUs, durationUs);
}

extension ProfessionalNleAdapter on ProfessionalWorkbenchController {
  StudioUiLocale get activeLocale =>
      _a54ActiveLocale[this] ?? StudioUiLocale.zhHans;

  A54NleStatusEntry? get lastStatusEntry => _a54LastStatus[this];

  String? localizedLastStatus(StudioUiLocale locale) {
    final entry = _a54LastStatus[this];
    if (entry == null) return null;
    return ProfessionalNleAdapterI18n.format(locale, entry.id, entry.args);
  }

  void setActiveLocale(StudioUiLocale locale) {
    _a54ActiveLocale[this] = locale;
    _a54CurrentTopLocale = locale;
    final entry = _a54LastStatus[this];
    if (entry != null) {
      status(ProfessionalNleAdapterI18n.format(locale, entry.id, entry.args));
    }
  }

  String _a54(String id, [List<String> args = const <String>[]]) {
    _a54LastStatus[this] = A54NleStatusEntry(id, args);
    return ProfessionalNleAdapterI18n.format(activeLocale, id, args);
  }
  /// Slice A: open pinned nest via openNested into the timeline area.
  /// Does not mark persistable edit and does not run §9 writeback.
  void enterClosedNestedReadonly({String? nestClipId}) {
    if (isNestedEditorActive) {
      status(_a54('k000'));
      return;
    }
    final project = nleDocument;
    final id = firstNestClipId(
      project,
      preferClipId: nestClipId ?? clip?.id,
    );
    if (id == null) {
      status(_a54('k001'));
      return;
    }
    try {
      session.closedItems.enterNestedReadonly(
        project: project,
        nestClipId: id,
        childLabel: clip?.label ?? _a54('k002'),
      );
      session.bumpClosedItems();
      status(_a54('k003', [(id).toString()]));
    } on StudioException catch (e) {
      status(_a54('k004', [(e.code).toString()]));
    } catch (e) {
      status(_a54('k005'));
    }
  }
  /// Import a real validated document into the visible working timeline.
  void bindNleDocument(doc.ProjectDocument document) =>
      _publish(document, _a54('k006'));
  doc.ProjectDocument get nleDocument {
    final stored = data['nleDocument'];
    final hasStoredDocument = stored is Map;
    final storedProfessionalTrackKinds = data['trackKinds'];
    final raw = hasStoredDocument
        ? Map<String, dynamic>.from(stored)
        : doc.ProjectDocument.empty(
            namespace: Namespace('studio', 'local', 'workbench'),
            projectId: 'professional-workbench',
            title: 'Workbench',
          ).toJson();
    final seq = (raw['sequences'] as List).firstWhere(
      (s) => s['id'] == raw['rootSequenceId'],
    ) as Map;
    final previous = {
      for (final t in seq['tracks'] as List)
        for (final item in t['items'] as List) item['id']: item,
    };
    final assets = raw['assets'] as List, rights = raw['rightsRecords'] as List;
    final storedTrackKinds = {
      for (final t in seq['tracks'] as List)
        if (t is Map && t['id'] is String) t['id'] as String: t['kind'],
    };
    final storedTrackBusIds = {
      for (final t in seq['tracks'] as List)
        if (t is Map && t['id'] is String && t['busId'] is String)
          t['id'] as String: t['busId'] as String,
    };
    final validBusIds = {
      for (final b in (raw['audioBuses'] as List? ?? const []))
        if (b is Map && b['id'] is String) b['id'] as String,
    };
    final defaultMasterBusId = (seq['masterBusId'] as String?) ?? 'bus-master';
    final tracks = <Map<String, dynamic>>[];
    for (var index = 0; index < session.tracks.length; index++) {
      final t = session.tracks[index];
      // Caption tracks are not audio tracks. Rewriting them to video makes
      // ProjectDocument.fromJson fail CAPTION_TRACK_MISMATCH, so neither the
      // monitor nor export can read the project captions.
      final String kind;
      if (hasStoredDocument) {
        final storedKind = storedTrackKinds[t.id];
        kind = storedKind == 'caption'
            ? 'caption'
            : (isAudioTrack(t.id) ? 'audio' : 'video');
      } else {
        final savedKind = storedProfessionalTrackKinds is Map
            ? storedProfessionalTrackKinds[t.id]
            : null;
        if (savedKind == 'caption' ||
            savedKind == 'audio' ||
            savedKind == 'video') {
          kind = savedKind as String;
        } else if (t.id.startsWith('C')) {
          kind = 'caption';
        } else if (t.id.startsWith('A')) {
          kind = 'audio';
        } else {
          kind = 'video';
        }
      }
      final audio = kind == 'audio';
      final items = <Map<String, dynamic>>[];
      for (final c in session.clips.where((c) => c.trackId == t.id)) {
        final old = previous[c.id];
        Map<String, dynamic>? item = old is Map && old['source'] != null
            ? Map<String, dynamic>.from(old)
            : null;
        // AG2: a stored honest placeholder source is dropped once real media
        // bytes are bound, so the clip is rebuilt on the physical asset path.
        if (item != null &&
            item['source'] is Map &&
            item['source']['id'] is String &&
            (item['source']['id'] as String).startsWith('asset-placeholder-') &&
            sourceFor(c) != null) {
          item = null;
        }
        if (item == null) {
          final source = sourceFor(c);
          if (source == null) {
            // AG2: project an honest missing placeholder source so Agent
            // timeline routing can address this unbound workbench clip.
            // No physical bytes are claimed: status stays 'missing',
            // originalBlobHash stays null, and sourceFor(c) stays null.
            final placeholderKey = c.assetId ?? c.id;
            final assetId = 'asset-placeholder-$placeholderKey',
                streamId = '$assetId-${audio ? "audio" : "video"}',
                rightId = 'right-placeholder-$placeholderKey';
            final neededUs = c.sourceInUs + (c.durationUs * c.rate).round();
            Map? asset =
                assets.where((a) => a['id'] == assetId).firstOrNull as Map?;
            if (asset == null) {
              asset = {
                'id': assetId,
                'version': '1',
                'name': c.label,
                'kind': audio ? 'audio' : 'video',
                'originalBlobHash': null,
                'externalLocator': null,
                'contentFingerprint':
                    'sha256:0000000000000000000000000000000000000000000000000000000000000000',
                'proxyRefs': [],
                'rightsId': rightId,
                'status': 'missing',
                'streams': [],
              };
              assets.add(asset);
              if (!rights.any((r) => r['id'] == rightId)) {
                rights.add({
                  'id': rightId,
                  'kind': 'license',
                  'holder': 'unknown',
                  'statement':
                      'Timeline placeholder metadata only; no physical media bytes or commercial rights admitted.',
                  'assetIds': [assetId],
                  'allowedUses': [],
                  'territories': [],
                  'expiresAt': null,
                  'evidenceBlobHash': null,
                  'consentId': null,
                  'providerTermsRef': null,
                  'verified': false,
                });
              }
            }
            final streams = asset['streams'] as List;
            final existingStream =
                streams.where((s) => s['id'] == streamId).firstOrNull as Map?;
            if (existingStream == null) {
              streams.add({
                'id': streamId,
                'type': audio ? 'audio' : 'video',
                'codec': 'unknown',
                'profile': null,
                'timeBase': doc.Q.of(1, audio ? 48000 : 1000000).toJson(),
                'startPTS': '0',
                'duration': doc.Q
                    .of(neededUs > 0 ? neededUs : c.durationUs, 1000000)
                    .toJson(),
                'variableFrameRate': false,
                'rotationDeg': 0,
                'nominalFrameRate': null,
                'width': null,
                'height': null,
                'pixelFormat': null,
                'color': null,
                'sampleRate': audio ? 48000 : null,
                'channels': audio ? 1 : null,
                'channelLayout': audio ? 'unknown' : null,
              });
            } else if (_us(existingStream['duration']) < neededUs) {
              existingStream['duration'] = doc.Q.of(neededUs, 1000000).toJson();
            }
            item = {
              'id': c.id,
              'version': '1',
              'name': c.label,
              'trackId': t.id,
              'source': {
                'kind': 'asset',
                'id': assetId,
                'version': '1',
                'streamId': streamId,
              },
              'effectIds': [],
              'enabled': true,
              'linkGroupId': null,
              'selectionGroupId': null,
              'shotId': null,
              'candidateId': null,
              'provenanceId': null,
              'lockedFields': [],
            };
          } else {
          final assetId = 'asset-${source.assetId}',
              streamId = '$assetId-${audio ? "audio" : "video"}',
              rightId = 'right-${source.assetId}';
          Map? asset =
              assets.where((a) => a['id'] == assetId).firstOrNull as Map?;
          if (asset == null) {
            asset = {
              'id': assetId,
              'version': '1',
              'name': c.label,
              'kind': audio ? 'audio' : 'video',
              'originalBlobHash': null,
              'externalLocator': null,
              'contentFingerprint': 'sha256:${source.sourceHash}',
              'proxyRefs': [],
              'rightsId': rightId,
              'status': 'missing',
              'streams': [],
            };
            assets.add(asset);
            rights.add({
              'id': rightId,
              'kind': 'license',
              'holder': 'unknown',
              'statement': 'Timeline metadata only; media bytes and commercial rights not admitted by this adapter.',
              'assetIds': [assetId],
              'allowedUses': [],
              'territories': [],
              'expiresAt': null,
              'evidenceBlobHash': null,
              'consentId': null,
              'providerTermsRef': null,
              'verified': false,
            });
          }
          final streams = asset['streams'] as List;
          if (!streams.any((s) => s['id'] == streamId)) {
            streams.add({
              'id': streamId,
              'type': audio ? 'audio' : 'video',
              'codec': 'unknown',
              'profile': null,
              'timeBase': doc.Q
                  .of(1, audio ? source.sampleRate : 1000000)
                  .toJson(),
              'startPTS': '0',
              'duration': doc.Q.of(source.durationUs, 1000000).toJson(),
              'variableFrameRate': false,
              'rotationDeg': 0,
              'nominalFrameRate': null,
              'width': null,
              'height': null,
              'pixelFormat': null,
              'color': null,
              'sampleRate': audio ? source.sampleRate : null,
              'channels': audio ? source.channels : null,
              'channelLayout': audio ? 'unknown' : null,
            });
          }
          item = {
            'id': c.id,
            'version': '1',
            'name': c.label,
            'trackId': t.id,
            'source': {
              'kind': 'asset',
              'id': assetId,
              'version': '1',
              'streamId': streamId,
            },
            'effectIds': [],
            'enabled': true,
            'linkGroupId': null,
            'selectionGroupId': null,
            'shotId': null,
            'candidateId': null,
            'provenanceId': null,
            'lockedFields': [],
          };
          }
        }
        final storedItem = old is Map ? old : null;
        item['timelineRange'] = _rangePreservingStored(
          storedItem == null ? null : storedItem['timelineRange'],
          c.startUs,
          c.durationUs,
          video: kind == 'video',
        );
        item['sourceRange'] = _rangePreservingStored(
          storedItem == null ? null : storedItem['sourceRange'],
          c.sourceInUs,
          (c.durationUs * c.rate).round(),
          video: kind == 'video',
        );
        item['timeMap'] = {
          'kind': 'linear',
          'rate': doc.Q.of((c.rate * 1000000).round(), 1000000).toJson(),
        };
        items.add(item);
      }
      items.sort(
        (a, b) =>
            _us(a['timelineRange']['start'])
                .compareTo(_us(b['timelineRange']['start'])),
      );
      final contiguous = <Map<String, dynamic>>[];
      var cursor = doc.Q.of(0);
      for (final item in items) {
        final range = item['timelineRange'] as Map;
        final start = doc.Q.fromJson(
          Map<String, dynamic>.from(range['start'] as Map),
        );
        final duration = doc.Q.fromJson(
          Map<String, dynamic>.from(range['duration'] as Map),
        );
        if (start > cursor) {
          contiguous.add({
            'id': 'pro-gap-${t.id}-${cursor.n}-${cursor.d}',
            'trackId': t.id,
            'timelineRange': {
              'start': cursor.toJson(),
              'duration': (start - cursor).toJson(),
            },
          });
        }
        contiguous.add(item);
        cursor = start + duration;
      }
      tracks.add({
        'id': t.id,
        'sequenceId': seq['id'],
        'name': t.id,
        'kind': kind,
        'order': index,
        'locked': t.locked,
        'muted': t.muted,
        'solo': t.solo,
        'syncLock': t.syncLock,
        'targeted': true,
        'busId': audio
            ? (validBusIds.contains(storedTrackBusIds[t.id])
                ? storedTrackBusIds[t.id]
                : defaultMasterBusId)
            : null,
        'items': contiguous,
      });
    }
    seq['tracks'] = tracks;
    seq['frameRate'] = {
      'n': sequenceFrameRate.numerator,
      'd': sequenceFrameRate.denominator,
    };
    seq['duration'] = doc.Q
        .of(
          session.clips.fold<int>(0, (end, c) => c.endUs > end ? c.endUs : end),
          1000000,
        )
        .toJson();
    return doc.ProjectDocument.fromJson(raw);
  }

  String? _resolveWorkbenchAssetId(
    Map<dynamic, dynamic> item,
    Map<String, dynamic> rawDoc,
  ) {
    final source = item['source'];
    if (source is! Map || source['kind'] != 'asset') return null;
    final rawId = source['id'];
    if (rawId is! String || rawId.isEmpty) return null;
    final mediaIds = {for (final m in session.media) m.id};
    if (mediaIds.contains(rawId)) return rawId;
    if (rawId.startsWith('asset-placeholder-')) {
      final stripped = rawId.substring('asset-placeholder-'.length);
      if (mediaIds.contains(stripped)) return stripped;
      // If stripped matches a clip id that had no assetId, keep null;
      // otherwise it was projected from a clip's assetId (c.assetId ?? c.id).
      final existingClip =
          session.clips.where((c) => c.id == stripped).firstOrNull;
      if (existingClip != null && existingClip.assetId == null) return null;
      final snap = session.clipboard;
      if (snap != null &&
          snap.payload.clipIds.contains(stripped) &&
          !session.clips.any((c) => c.assetId == stripped)) {
        return null;
      }
      return stripped.isNotEmpty ? stripped : null;
    }
    if (rawId.startsWith('asset-')) {
      final stripped = rawId.substring('asset-'.length);
      if (mediaIds.contains(stripped)) return stripped;
      final assets = (rawDoc['assets'] as List? ?? const []).cast<Map>();
      if (assets.any((a) => a['id'] == rawId) && stripped.isNotEmpty) {
        return stripped;
      }
    }
    return null;
  }

  Map<String, dynamic> _deepCopyJsonMap(Map raw) =>
      jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;

  doc.VersionAllocator _makeVersionAllocator(doc.ProjectDocument initial) {
    final versions = <String, int>{};
    void record(Object? item) {
      if (item is! Map) return;
      final id = item['id'];
      if (id is! String) return;
      final v = int.tryParse('${item['version']}') ?? 0;
      final prev = versions[id];
      if (prev == null || v > prev) versions[id] = v;
    }

    final raw = initial.toJson();
    for (final seq in (raw['sequences'] as List? ?? const [])) {
      record(seq);
      if (seq is Map) {
        for (final track in (seq['tracks'] as List? ?? const [])) {
          record(track);
          if (track is Map) {
            for (final item in (track['items'] as List? ?? const [])) {
              record(item);
            }
          }
        }
      }
    }
    for (final e in (raw['effects'] as List? ?? const [])) {
      record(e);
    }
    for (final t in (raw['transitions'] as List? ?? const [])) {
      record(t);
    }
    for (final r in (raw['retainedSources'] as List? ?? const [])) {
      record(r);
    }
    return (String entityId) {
      final next = (versions[entityId] ?? 0) + 1;
      versions[entityId] = next;
      return '$next';
    };
  }

  List<WorkbenchClip> _computeStretchedClips(
    List<WorkbenchClip> baseClips,
    List<WorkbenchClip> targets,
    double rate,
  ) {
    var next = List<WorkbenchClip>.of(baseClips);
    final sorted = List<WorkbenchClip>.of(targets)
      ..sort((a, b) => b.startUs.compareTo(a.startUs));
    for (final target in sorted) {
      final duration = (target.durationUs * target.rate / rate).round().clamp(
        1,
        1 << 53,
      );
      final delta = duration - target.durationUs;
      next = [
        for (final c in next)
          c.id == target.id
              ? c.copyWith(rate: rate, durationUs: duration)
              : c.trackId == target.trackId && c.startUs >= target.endUs
              ? c.copyWith(startUs: c.startUs + delta)
              : c,
      ];
    }
    return next;
  }

  Map<String, dynamic> _buildCandidateNleJsonForClips(
    Map<String, dynamic> baseDocDeepCopy,
    List<WorkbenchClip> candidateClips,
  ) {
    final raw = baseDocDeepCopy;
    final seq = (raw['sequences'] as List).firstWhere(
      (s) => s['id'] == raw['rootSequenceId'],
    ) as Map;
    final previous = {
      for (final t in seq['tracks'] as List)
        for (final item in t['items'] as List) item['id']: item,
    };
    final assets = raw['assets'] as List;
    final rights = raw['rightsRecords'] as List;
    final storedTrackKinds = {
      for (final t in seq['tracks'] as List)
        if (t is Map && t['id'] is String) t['id'] as String: t['kind'],
    };
    final storedTrackBusIds = {
      for (final t in seq['tracks'] as List)
        if (t is Map && t['id'] is String && t['busId'] is String)
          t['id'] as String: t['busId'] as String,
    };
    final validBusIds = {
      for (final b in (raw['audioBuses'] as List? ?? const []))
        if (b is Map && b['id'] is String) b['id'] as String,
    };
    final defaultMasterBusId = (seq['masterBusId'] as String?) ?? 'bus-master';
    final tracks = <Map<String, dynamic>>[];
    for (var index = 0; index < session.tracks.length; index++) {
      final t = session.tracks[index];
      final storedKind = storedTrackKinds[t.id];
      final String kind;
      if (storedKind == 'caption' ||
          storedKind == 'audio' ||
          storedKind == 'video') {
        kind = storedKind as String;
      } else if (t.id.startsWith('C')) {
        kind = 'caption';
      } else if (t.id.startsWith('A')) {
        kind = 'audio';
      } else {
        kind = 'video';
      }
      final audio = kind == 'audio';
      final items = <Map<String, dynamic>>[];
      for (final c in candidateClips.where((c) => c.trackId == t.id)) {
        final old = previous[c.id];
        Map<String, dynamic>? item = old is Map && old['source'] != null
            ? _deepCopyJsonMap(old)
            : null;
        if (item != null &&
            item['source'] is Map &&
            item['source']['id'] is String &&
            (item['source']['id'] as String).startsWith('asset-placeholder-') &&
            sourceFor(c) != null) {
          item = null;
        }
        if (item == null) {
          final source = sourceFor(c);
          if (source == null) {
            final placeholderKey = c.assetId ?? c.id;
            final assetId = 'asset-placeholder-$placeholderKey';
            final streamId = '$assetId-${audio ? "audio" : "video"}';
            final rightId = 'right-placeholder-$placeholderKey';
            final neededUs = c.sourceInUs + (c.durationUs * c.rate).round();
            Map? asset =
                assets.where((a) => a['id'] == assetId).firstOrNull as Map?;
            if (asset == null) {
              asset = {
                'id': assetId,
                'version': '1',
                'name': c.label,
                'kind': audio ? 'audio' : 'video',
                'originalBlobHash': null,
                'externalLocator': null,
                'contentFingerprint':
                    'sha256:0000000000000000000000000000000000000000000000000000000000000000',
                'proxyRefs': [],
                'rightsId': rightId,
                'status': 'missing',
                'streams': [],
              };
              assets.add(asset);
              if (!rights.any((r) => r['id'] == rightId)) {
                rights.add({
                  'id': rightId,
                  'kind': 'license',
                  'holder': 'unknown',
                  'statement':
                      'Timeline placeholder metadata only; no physical media bytes or commercial rights admitted.',
                  'assetIds': [assetId],
                  'allowedUses': [],
                  'territories': [],
                  'expiresAt': null,
                  'evidenceBlobHash': null,
                  'consentId': null,
                  'providerTermsRef': null,
                  'verified': false,
                });
              }
            }
            final streams = asset['streams'] as List;
            final existingStream =
                streams.where((s) => s['id'] == streamId).firstOrNull as Map?;
            if (existingStream == null) {
              streams.add({
                'id': streamId,
                'type': audio ? 'audio' : 'video',
                'codec': 'unknown',
                'profile': null,
                'timeBase': doc.Q.of(1, audio ? 48000 : 1000000).toJson(),
                'startPTS': '0',
                'duration': doc.Q
                    .of(neededUs > 0 ? neededUs : c.durationUs, 1000000)
                    .toJson(),
                'variableFrameRate': false,
                'rotationDeg': 0,
                'nominalFrameRate': null,
                'width': null,
                'height': null,
                'pixelFormat': null,
                'color': null,
                'sampleRate': audio ? 48000 : null,
                'channels': audio ? 1 : null,
                'channelLayout': audio ? 'unknown' : null,
              });
            } else if (_us(existingStream['duration']) < neededUs) {
              existingStream['duration'] = doc.Q.of(neededUs, 1000000).toJson();
            }
            item = {
              'id': c.id,
              'version': '1',
              'name': c.label,
              'trackId': t.id,
              'source': {
                'kind': 'asset',
                'id': assetId,
                'version': '1',
                'streamId': streamId,
              },
              'effectIds': [],
              'enabled': true,
              'linkGroupId': null,
              'selectionGroupId': null,
              'shotId': null,
              'candidateId': null,
              'provenanceId': null,
              'lockedFields': [],
            };
          } else {
            final assetId = 'asset-${source.assetId}';
            final streamId = '$assetId-${audio ? "audio" : "video"}';
            final rightId = 'right-${source.assetId}';
            Map? asset =
                assets.where((a) => a['id'] == assetId).firstOrNull as Map?;
            if (asset == null) {
              asset = {
                'id': assetId,
                'version': '1',
                'name': c.label,
                'kind': audio ? 'audio' : 'video',
                'originalBlobHash': null,
                'externalLocator': null,
                'contentFingerprint':
                    'sha256:0000000000000000000000000000000000000000000000000000000000000000',
                'proxyRefs': [],
                'rightsId': rightId,
                'status': 'ready',
                'streams': [],
              };
              assets.add(asset);
              if (!rights.any((r) => r['id'] == rightId)) {
                rights.add({
                  'id': rightId,
                  'kind': 'license',
                  'holder': 'local',
                  'statement': 'local file',
                  'assetIds': [assetId],
                  'allowedUses': [],
                  'territories': [],
                  'expiresAt': null,
                  'evidenceBlobHash': null,
                  'consentId': null,
                  'providerTermsRef': null,
                  'verified': false,
                });
              }
            }
            final streams = asset['streams'] as List;
            if (!streams.any((s) => s['id'] == streamId)) {
              streams.add({
                'id': streamId,
                'type': audio ? 'audio' : 'video',
                'codec': 'unknown',
                'profile': null,
                'timeBase': doc.Q
                    .of(1, audio ? source.sampleRate : 1000000)
                    .toJson(),
                'startPTS': '0',
                'duration': doc.Q.of(source.durationUs, 1000000).toJson(),
                'variableFrameRate': false,
                'rotationDeg': 0,
                'nominalFrameRate': null,
                'width': null,
                'height': null,
                'pixelFormat': null,
                'color': null,
                'sampleRate': audio ? source.sampleRate : null,
                'channels': audio ? source.channels : null,
                'channelLayout': audio ? 'unknown' : null,
              });
            }
            item = {
              'id': c.id,
              'version': '1',
              'name': c.label,
              'trackId': t.id,
              'source': {
                'kind': 'asset',
                'id': assetId,
                'version': '1',
                'streamId': streamId,
              },
              'effectIds': [],
              'enabled': true,
              'linkGroupId': null,
              'selectionGroupId': null,
              'shotId': null,
              'candidateId': null,
              'provenanceId': null,
              'lockedFields': [],
            };
          }
        }
        final storedItem = old is Map ? old : null;
        item['timelineRange'] = _rangePreservingStored(
          storedItem == null ? null : storedItem['timelineRange'],
          c.startUs,
          c.durationUs,
          video: kind == 'video',
        );
        item['sourceRange'] = _rangePreservingStored(
          storedItem == null ? null : storedItem['sourceRange'],
          c.sourceInUs,
          (c.durationUs * c.rate).round(),
          video: kind == 'video',
        );
        item['timeMap'] = {
          'kind': 'linear',
          'rate': doc.Q.of((c.rate * 1000000).round(), 1000000).toJson(),
        };
        items.add(item);
      }
      items.sort(
        (a, b) => _us(a['timelineRange']['start'])
            .compareTo(_us(b['timelineRange']['start'])),
      );
      final contiguous = <Map<String, dynamic>>[];
      var cursor = doc.Q.of(0);
      for (final item in items) {
        final range = item['timelineRange'] as Map;
        final start = doc.Q.fromJson(
          Map<String, dynamic>.from(range['start'] as Map),
        );
        final duration = doc.Q.fromJson(
          Map<String, dynamic>.from(range['duration'] as Map),
        );
        if (start > cursor) {
          contiguous.add({
            'id': 'pro-gap-${t.id}-${cursor.n}-${cursor.d}',
            'trackId': t.id,
            'timelineRange': {
              'start': cursor.toJson(),
              'duration': (start - cursor).toJson(),
            },
          });
        }
        contiguous.add(item);
        cursor = start + duration;
      }
      tracks.add({
        'id': t.id,
        'sequenceId': seq['id'],
        'name': t.id,
        'kind': kind,
        'order': index,
        'locked': t.locked,
        'muted': t.muted,
        'solo': t.solo,
        'syncLock': t.syncLock,
        'targeted': true,
        'busId': audio
            ? (validBusIds.contains(storedTrackBusIds[t.id])
                ? storedTrackBusIds[t.id]
                : defaultMasterBusId)
            : null,
        'items': contiguous,
      });
    }
    seq['tracks'] = tracks;
    seq['frameRate'] = {
      'n': sequenceFrameRate.numerator,
      'd': sequenceFrameRate.denominator,
    };
    seq['duration'] = doc.Q
        .of(
          candidateClips.fold<int>(0, (end, c) => c.endUs > end ? c.endUs : end),
          1000000,
        )
        .toJson();
    return raw;
  }

  /// Read-only preflight for [DesktopWorkbenchSession.rateStretchSelected] on
  /// projects that contain at least one transition. Returns null when safe to
  /// commit via the normal path, or a refusal message when rejected.
  String? preflightConstantRateStretch({
    required List<WorkbenchClip> targets,
    required double rate,
  }) {
    final stored = session.professionalPanelPreview['nleDocument'];
    if (stored is! Map) return null;

    // 1. Confirm current stored document is readable; if legacy doc is already
    // corrupt, preserve existing behavior without introducing a new crash.
    final doc.ProjectDocument currentDoc;
    try {
      final currentJson = _buildCandidateNleJsonForClips(
        _deepCopyJsonMap(stored),
        session.clips,
      );
      currentDoc = doc.ProjectDocument.fromJson(currentJson);
    } catch (_) {
      return null;
    }

    // 2. Build stretched candidate raw JSON strictly on a deep copy.
    final candidateClips = _computeStretchedClips(session.clips, targets, rate);
    final candidateJson = _buildCandidateNleJsonForClips(
      _deepCopyJsonMap(stored),
      candidateClips,
    );

    // 3. Independent full scan of all 10 transition kinds on raw candidate JSON.
    final conflicts = doc.findTransitionConflictsInJson(candidateJson);

    // 4. Full document construction + local admission check on candidate JSON.
    StudioException? validationError;
    try {
      final candidateDoc = doc.ProjectDocument.fromJson(candidateJson);
      doc.requireLocalEditingWritable(candidateDoc);
    } on StudioException catch (e) {
      validationError = e;
    }

    if (conflicts.isEmpty && validationError == null) {
      session.clearPendingRetimeTransitionRemoval();
      return null;
    }

    // 5. Default atomic reject. Only expose explicit remove button when all
    // conflicts are removable AND simulated removal + stretch passes all checks.
    final allRemovable =
        conflicts.isNotEmpty && conflicts.every((c) => c.removable);
    StudioException? simError;
    var simPassed = false;
    final conflictIds = {for (final c in conflicts) c.transitionId};
    if (allRemovable) {
      try {
        final alloc = _makeVersionAllocator(currentDoc);
        final removed = doc.removeTransitionsById(
          currentDoc,
          conflictIds,
          nextVersion: alloc,
          newId: () =>
              'pro-retime-rm-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
        );
        final afterRemoveJson = _buildCandidateNleJsonForClips(
          _deepCopyJsonMap(removed.toJson()),
          candidateClips,
        );
        final afterRemoveDoc = doc.ProjectDocument.fromJson(afterRemoveJson);
        if (doc.findTransitionConflictsInJson(afterRemoveJson).isEmpty) {
          doc.requireLocalEditingWritable(afterRemoveDoc);
          simPassed = true;
        }
      } on StudioException catch (e) {
        simError = e;
      }
    }

    if (allRemovable && simPassed) {
      final codes = <String>{
        for (final c in conflicts) ...c.reasonCodes,
      };
      session.setPendingRetimeTransitionRemoval(
        PendingRetimeTransitionRemoval(
          kind: PendingRetimeKind.constantRate,
          editVersion: session.editVersion,
          targetClipIds: [for (final t in targets) t.id],
          targetRatesBefore: {for (final t in targets) t.id: t.rate},
          conflictTransitionIds: conflictIds,
          requestedRate: rate,
        ),
      );
      return _a54('k007', [codes.join(ProfessionalNleAdapterI18n.listSeparator(activeLocale))]);
    }

    // Non-removable or non-transition error (OFF_FRAME_GRID, OFF_SAMPLE_GRID,
    // KEYFRAME_OUT_OF_RANGE, audioEqualPower, FIELD_LOCKED, etc.)
    session.clearPendingRetimeTransitionRemoval();
    final codes = <String>{
      if (validationError != null) validationError.code,
      if (simError != null) simError.code,
      for (final c in conflicts) ...c.reasonCodes,
    };
    final codeSummary = codes.isEmpty ? 'EDIT_REJECTED' : codes.join('、');
    if (codes.contains('OFF_FRAME_GRID') || codes.contains('OFF_SAMPLE_GRID')) {
      return _a54('k008', [(codeSummary).toString()]);
    }
    return _a54('k009', [(codeSummary).toString()]);
  }

  /// Explicitly removes recorded conflicting transitions and applies the
  /// pending constant-rate stretch or speed-curve edit via [_publish] (1 undo step).
  InspectorEditOutcome applyPendingRetimeRemovingConflictingTransitions() {
    final pending = session.pendingRetimeTransitionRemoval;
    if (pending == null) {
      final msg = _a54('k010');
      status(msg);
      return InspectorEditOutcome.refused('NOT_FOUND', msg);
    }

    final clipMap = {for (final c in session.clips) c.id: c};
    final stale = session.editVersion != pending.editVersion ||
        pending.targetClipIds.any((id) {
          final c = clipMap[id];
          return c == null || c.rate != pending.targetRatesBefore[id];
        });
    if (stale) {
      session.clearPendingRetimeTransitionRemoval(notify: true);
      final msg = _a54('k011');
      status(msg);
      return InspectorEditOutcome.refused('STALE_REQUEST', msg);
    }

    try {
      final stored = session.professionalPanelPreview['nleDocument'];
      if (stored is! Map) {
        throw const StudioException('NOT_FOUND');
      }
      final beforeJson = _buildCandidateNleJsonForClips(
        _deepCopyJsonMap(stored),
        session.clips,
      );
      final before = doc.ProjectDocument.fromJson(beforeJson);
      final alloc = _makeVersionAllocator(before);
      String nextId() =>
          'pro-retime-apply-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}';

      final withoutTransitions = doc.removeTransitionsById(
        before,
        pending.conflictTransitionIds,
        nextVersion: alloc,
        newId: nextId,
      );

      final removedCount = pending.conflictTransitionIds.length;
      if (pending.kind == PendingRetimeKind.constantRate) {
        final targetClips = [
          for (final id in pending.targetClipIds) clipMap[id]!,
        ];
        final finalClips = _computeStretchedClips(
          session.clips,
          targetClips,
          pending.requestedRate!,
        );
        final finalJson = _buildCandidateNleJsonForClips(
          _deepCopyJsonMap(withoutTransitions.toJson()),
          finalClips,
        );
        final finalDoc = doc.ProjectDocument.fromJson(finalJson);
        if (doc.findTransitionConflicts(finalDoc).isNotEmpty) {
          throw StudioException('TRANSITION_CONFLICT');
        }
        doc.requireLocalEditingWritable(finalDoc);
        session.clearPendingRetimeTransitionRemoval();
        final okMsg = _a54('k012', [(removedCount).toString()]);
        _publish(
          finalDoc,
          okMsg,
          operation: 'RetimeRemoveTransitions',
          overrideClips: finalClips,
          baselineDocument: before,
        );
        return InspectorEditOutcome.ok(okMsg);
      } else {
        final finalDoc = doc.applyEdit(
          withoutTransitions,
          doc.SetSpeedCurve(
            pending.speedCurveClipId!,
            pending.speedCurvePoints!,
          ),
          nextVersion: alloc,
          newId: nextId,
        );
        final verified = doc.ProjectDocument.fromJson(finalDoc.toJson());
        if (doc.findTransitionConflicts(verified).isNotEmpty) {
          throw StudioException('TRANSITION_CONFLICT');
        }
        doc.requireLocalEditingWritable(verified);
        session.clearPendingRetimeTransitionRemoval();
        final okMsg = _a54('k013', [(removedCount).toString()]);
        _publish(
          verified,
          okMsg,
          operation: 'SetSpeedCurveRemoveTransitions',
          baselineDocument: before,
        );
        return InspectorEditOutcome.ok(okMsg);
      }
    } on StudioException catch (e) {
      session.clearPendingRetimeTransitionRemoval();
      final detail = e.path.isEmpty ? e.code : '${e.code} (${e.path})';
      final msg = _a54('k014', [(detail).toString()]);
      status(msg);
      return InspectorEditOutcome.refused(e.code, msg, e.path);
    } catch (e) {
      session.clearPendingRetimeTransitionRemoval();
      final msg = _a54('k014', [(e).toString()]);
      status(msg);
      return InspectorEditOutcome.refused('EDIT_FAILED', msg);
    }
  }

  void _publish(
    doc.ProjectDocument document,
    String message, {
    String? operation,
    Map<String, ({double gainDb, bool muted, String? assetId})>?
    newClipOverrides,
    List<WorkbenchClip>? overrideClips,
    doc.ProjectDocument? baselineDocument,
  }) {
    final raw = document.toJson(),
        seq = (raw['sequences'] as List).firstWhere(
          (s) => s['id'] == raw['rootSequenceId'],
        ) as Map;
    final fr = seq['frameRate'];
    if (fr is Map) {
      final n = fr['n'];
      final d = fr['d'];
      if (n is int && d is int && n > 0 && d > 0) {
        sequenceFrameRate = exchange.FrameRate(numerator: n, denominator: d);
      }
    }
    final old = {for (final c in session.clips) c.id: c};
    final oldTracks = {for (final t in session.tracks) t.id: t};
    final clips = <WorkbenchClip>[];
    for (final t in seq['tracks'] as List) {
      for (final item in t['items'] as List) {
        final previous = old[item['id']];
        if (item['source'] == null && previous == null) continue;
        clips.add(
          WorkbenchClip(
            id: item['id'] as String,
            trackId: t['id'] as String,
            label: item['name'] as String? ?? previous?.label ?? _a54('k015'),
            startUs: _us(item['timelineRange']['start']),
            durationUs: _us(item['timelineRange']['duration']),
            sourceInUs: item['sourceRange'] == null
                ? 0
                : _us(item['sourceRange']['start']),
            rate: item['timeMap'] == null
                ? 1
                : _double(
                    doc.Q.fromJson(
                      Map<String, dynamic>.from(item['timeMap']['rate'] as Map),
                    ),
                  ),
            assetId: previous?.assetId ??
                newClipOverrides?[item['id']]?.assetId ??
                _resolveWorkbenchAssetId(item, raw),
            selected: previous?.selected ?? item['source'] != null,
            // Session-only audio state (rows 243/244) is not in project clip
            // JSON. Keep it for a clip id that already exists in the session;
            // for PasteClips (Step 4B) restore copy-time or split-parent values
            // in the same undo step via newClipOverrides.
            muted: previous?.muted ??
                newClipOverrides?[item['id']]?.muted ??
                false,
            gainDb: previous?.gainDb ??
                newClipOverrides?[item['id']]?.gainDb ??
                0,
          ),
        );
      }
    }
    session.commitProfessional(
      {
        ...data,
        'nleDocument': raw,
        'trackKinds': {
          for (final track in seq['tracks'] as List) track['id']: track['kind'],
        },
        'lastNleOp': ?operation,
      },
      clips: overrideClips ?? clips,
      tracks: [
        for (final t in seq['tracks'] as List)
          WorkbenchTrack(
            id: t['id'] as String,
            // Track muted/solo/locked/syncLock come from the NLE track, which
            // nleDocument builds from the current session track state.
            locked: t['locked'] as bool,
            muted: t['muted'] as bool,
            solo: t['solo'] as bool,
            syncLock: t['syncLock'] as bool? ?? true,
            // Session-only track visible/gainDb are not stored in the NLE
            // track; keep them for a track id that still exists.
            visible: oldTracks[t['id']]?.visible ?? true,
            gainDb: oldTracks[t['id']]?.gainDb ?? 0,
          ),
      ],
      message: message,
      baselineNleDocument:
          data['nleDocument'] == null ? baselineDocument?.toJson() : null,
    );
  }

  /// Product write entry for sequence file LUT (inline cubeText into effects).
  /// Does not use lutCube prefab / setLutPreset session preview path.
  void applySequenceFileLut(String cubeText) {
    try {
      final before = nleDocument;
      final allocations = <String, String>{};
      String nextVersion(String id) => allocations.putIfAbsent(id, () {
        final effects = before.toJson()['effects'] as List? ?? const [];
        final seq = (before.toJson()['sequences'] as List).first as Map;
        if (id == seq['id']) {
          final cur = int.tryParse('${seq['version']}') ?? 0;
          return '${cur + 1}';
        }
        final match = effects.where((e) => (e as Map)['id'] == id).toList();
        final cur = match.isEmpty
            ? 0
            : (int.tryParse('${match.first['version']}') ?? 0);
        return '${cur + 1}';
      });
      final after = doc.applyEdit(
        before,
        doc.SetFileLut(cubeText),
        nextVersion: nextVersion,
        newId: () =>
            'pro-filelut-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
      );
      _publish(after, _a54('k016'), operation: 'SetFileLut');
    } catch (e) {
      status(_a54('k017', [(e).toString()]));
    }
  }

  void removeSequenceFileLut([String? effectId]) {
    try {
      final before = nleDocument;
      final allocations = <String, String>{};
      String nextVersion(String id) => allocations.putIfAbsent(id, () {
        final seq = (before.toJson()['sequences'] as List).first as Map;
        if (id == seq['id']) {
          final cur = int.tryParse('${seq['version']}') ?? 0;
          return '${cur + 1}';
        }
        return '1';
      });
      final after = doc.applyEdit(
        before,
        doc.RemoveFileLut(effectId),
        nextVersion: nextVersion,
        newId: () =>
            'pro-filelut-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
      );
      _publish(after, _a54('k018'), operation: 'RemoveFileLut');
    } catch (e) {
      status(_a54('k017', [(e).toString()]));
    }
  }

  /// Resolve track kind from stored NLE trackKinds, falling back to id prefix.
  String trackKindFor(String trackId) {
    final kinds = session.professionalPanelPreview['trackKinds'];
    if (kinds is Map && kinds[trackId] is String) {
      return kinds[trackId] as String;
    }
    if (isAudioTrack(trackId)) return 'audio';
    if (trackId.startsWith('C')) return 'caption';
    return 'video';
  }

  bool isCaptionTrack(String trackId) => trackKindFor(trackId) == 'caption';

  bool isVisualTrack(String trackId) {
    final kind = trackKindFor(trackId);
    return kind == 'video' || kind == 'caption';
  }

  /// Product write for timeline track-header Mute / Solo.
  ///
  /// - video / caption → [doc.SetVisualTrackMuteSolo]
  /// - audio → [doc.SetAudioTrackState]
  /// Locked tracks surface FIELD_LOCKED without mutating the document.
  /// Does not touch syncLock.
  void setTrackMuteSolo(
    String trackId, {
    bool? muted,
    bool? solo,
  }) {
    if (muted == null && solo == null) return;
    final current = session.tracks.where((t) => t.id == trackId).toList();
    if (current.isEmpty) {
      status('TRACK_NOT_FOUND');
      return;
    }
    final track = current.single;
    if (track.locked) {
      status('FIELD_LOCKED');
      return;
    }
    final nextMuted = muted ?? track.muted;
    final nextSolo = solo ?? track.solo;
    if (nextMuted == track.muted && nextSolo == track.solo) return;

    final kind = trackKindFor(trackId);
    try {
      final before = nleDocument;
      final allocations = <String, String>{};
      String nextVersion(String id) => allocations.putIfAbsent(id, () {
        final seq = (before.toJson()['sequences'] as List).first as Map;
        if (id == seq['id']) {
          final cur = int.tryParse('${seq['version']}') ?? 0;
          return '${cur + 1}';
        }
        return '1';
      });
      final doc.EditOperation op;
      if (kind == 'audio') {
        op = doc.SetAudioTrackState(
          trackId,
          muted: nextMuted,
          solo: nextSolo,
        );
      } else if (kind == 'video' || kind == 'caption') {
        op = doc.SetVisualTrackMuteSolo(
          trackId,
          muted: nextMuted,
          solo: nextSolo,
        );
      } else {
        status('VISUAL_TRACK_REQUIRED');
        return;
      }
      final after = doc.applyEdit(
        before,
        op,
        nextVersion: nextVersion,
        newId: () =>
            'pro-ms-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
      );
      _publish(
        after,
        kind == 'audio'
            ? _a54('k019')
            : _a54('k020'),
        operation: ProfessionalNleAdapterI18n.operationName(op),
      );
    } on StudioException catch (e) {
      status(e.code);
    } catch (e) {
      status(_a54('k021', [(e).toString()]));
    }
  }

  /// Product write for timeline track-header Sync Lock (ADR 0128).
  ///
  /// Locked tracks remain allowed to toggle syncLock.
  void setTrackSyncLock(String trackId, {required bool syncLock}) {
    final current = session.tracks.where((t) => t.id == trackId).toList();
    if (current.isEmpty) {
      status('TRACK_NOT_FOUND');
      return;
    }
    final track = current.single;
    if (track.syncLock == syncLock) return;

    try {
      final before = nleDocument;
      final allocations = <String, String>{};
      String nextVersion(String id) => allocations.putIfAbsent(id, () {
        final seqs = before.toJson()['sequences'] as List? ?? const [];
        for (final s in seqs) {
          if (s is Map && s['id'] == id) {
            final cur = int.tryParse('${s['version']}') ?? 0;
            return '${cur + 1}';
          }
        }
        return '1';
      });
      final after = doc.applyEdit(
        before,
        doc.SetTrackState(trackId, syncLock: syncLock),
        nextVersion: nextVersion,
        newId: () =>
            'pro-sl-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
      );
      _publish(
        after,
        syncLock ? _a54('k022') : _a54('k023'),
        operation: 'SetTrackState',
        baselineDocument: before,
      );
    } on StudioException catch (e) {
      status(e.code);
    } catch (e) {
      status(_a54('k024', [(e).toString()]));
    }
  }

  void setAllowDesyncForTrim(bool value) {
    if (allowDesyncForTrim == value) return;
    allowDesyncForTrim = value;
    status(
      value
          ? _a54('k025')
          : _a54('k026'),
    );
  }

  void resetTransientSyncEditOptions() {
    allowDesyncForTrim = false;
  }

  void applyNle(nle.NleOp operation) {
    try {
      final before = nleDocument,
          result = const nle.NleEngine().apply(
            before,
            operation,
            newId: () =>
                'pro-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
          );
      // Verify the exact core inverse before publishing a visible edit.
      final restored = const nle.NleEngine()
          .apply(result.document, result.inverse)
          .document;
      if (restored.canonicalJson != before.canonicalJson) {
        throw StateError('NLE inverse mismatch');
      }
      _publish(
        result.document,
        _a54('k027', [ProfessionalNleAdapterI18n.operationName(operation)]),
        operation: ProfessionalNleAdapterI18n.operationName(operation),
        baselineDocument: before,
      );
    } on StudioException catch (e) {
      if (e.code == nle.syncLockViolation || e.code == 'SYNC_LOCKED') {
        status(
          _a54('k028', [(e.code).toString()]),
        );
      } else if (e.code == nle.trackLocked || e.code == 'FIELD_LOCKED') {
        status(_a54('k029', [(e.code).toString()]));
      } else {
        status(_a54('k030', [(e).toString()]));
      }
    } catch (e) {
      status(_a54('k030', [(e).toString()]));
    }
  }

  doc.Q sequenceFrameDelta(int direction) {
    final fps = sequenceFrameRate;
    return doc.Q.of(direction * fps.denominator, fps.numerator);
  }

  String get toolbarTrimEdge => selectedTrimEdge ?? 'out';

  void stepProfessional(int direction) {
    final c = session.selected.firstOrNull;
    if (c == null) {
      status(_a54('k031'));
      return;
    }
    final row = session.clips.where((v) => v.trackId == c.trackId).toList()
      ..sort((a, b) => a.startUs.compareTo(b.startUs));
    final i = row.indexWhere((v) => v.id == c.id),
        delta = sequenceFrameDelta(direction);
    switch (mode) {
      case ProfessionalEditMode.select:
        status(_a54('k032'));
      case ProfessionalEditMode.ripple:
        applyNle(
          nle.RippleTrimOp(
            clipId: c.id,
            edge: toolbarTrimEdge,
            delta: delta,
            includeLinks: !allowDesyncForTrim,
          ),
        );
      case ProfessionalEditMode.slip:
        applyNle(
          nle.SlipClipOp(
            clipId: c.id,
            sourceDelta: delta,
            includeLinks: !allowDesyncForTrim,
          ),
        );
      case ProfessionalEditMode.roll:
        if (i + 1 < row.length) {
          applyNle(
            nle.RollEditOp(
              leftId: c.id,
              rightId: row[i + 1].id,
              delta: delta,
              includeLinks: !allowDesyncForTrim,
            ),
          );
        } else {
          status(_a54('k033'));
        }
      case ProfessionalEditMode.slide:
        if (i > 0 && i + 1 < row.length) {
          applyNle(
            nle.SlideClipOp(
              leftId: row[i - 1].id,
              clipId: c.id,
              rightId: row[i + 1].id,
              delta: delta,
              includeLinks: !allowDesyncForTrim,
            ),
          );
        } else {
          status(_a54('k034'));
        }
    }
  }

  void detach() => clip == null
      ? status(_a54('k035'))
      : applyNle(nle.DetachAudioOp(clipId: clip!.id));
  void linkOrCut({bool cut = false, bool out = false}) {
    final v = session.selected
            .where((c) => !isAudioTrack(c.trackId))
            .firstOrNull,
        a = session.selected.where((c) => isAudioTrack(c.trackId)).firstOrNull;
    if (v == null || a == null) {
      status(_a54('k036'));
      return;
    }
    applyNle(
      cut
          ? nle.SplitEditJLCutOp(
              videoClipId: v.id,
              audioClipId: a.id,
              edge: out ? 'out' : 'in',
              delta: sequenceFrameDelta(
                jlCutFrames ?? (out ? 1 : -1),
              ),
            )
          : nle.RelinkAudioOp(
              videoClipId: v.id,
              audioClipId: a.id,
              newGroupId: 'link-${_allocation++}',
            ),
    );
  }


  bool _jlPairSelected(String clipId) {
    final v = session.selected.where((c) => !isAudioTrack(c.trackId)).firstOrNull;
    final a = session.selected.where((c) => isAudioTrack(c.trackId)).firstOrNull;
    return v != null && a != null && (clipId == v.id || clipId == a.id);
  }

  /// Edge drag commit. [side] is left/right/move. [deltaUs] is the dragged
  /// edge movement in timeline microseconds. Returns true when this method
  /// handled the commit, so the caller must not also call editClip.
  bool commitProfessionalEdgeDrag({
    required String clipId,
    required String side,
    required int deltaUs,
  }) {
    if (side == 'move') return false;
    final edge = side == 'left' ? 'in' : 'out';
    selectedTrimEdge = edge;
    if (mode == ProfessionalEditMode.select && _jlPairSelected(clipId)) {
      final v = session.selected.where((c) => !isAudioTrack(c.trackId)).firstOrNull!;
      final a = session.selected.where((c) => isAudioTrack(c.trackId)).firstOrNull!;
      if (deltaUs == 0) return true;
      applyNle(
        nle.SplitEditJLCutOp(
          videoClipId: v.id,
          audioClipId: a.id,
          edge: edge,
          delta: doc.Q.of(deltaUs, 1000000),
          target: isAudioTrack(
            session.clips.firstWhere((c) => c.id == clipId).trackId,
          )
              ? 'audio'
              : 'video',
        ),
      );
      return true;
    }
    if (mode == ProfessionalEditMode.select) return false;
    if (deltaUs == 0) return true;
    final c = session.clips.where((v) => v.id == clipId).firstOrNull;
    if (c == null) return true;
    final row = session.clips.where((v) => v.trackId == c.trackId).toList()
      ..sort((a, b) => a.startUs.compareTo(b.startUs));
    final i = row.indexWhere((v) => v.id == c.id);
    final delta = doc.Q.of(deltaUs, 1000000);
    switch (mode) {
      case ProfessionalEditMode.select:
        return false;
      case ProfessionalEditMode.ripple:
        applyNle(
          nle.RippleTrimOp(
            clipId: c.id,
            edge: edge,
            delta: delta,
            includeLinks: !allowDesyncForTrim,
          ),
        );
      case ProfessionalEditMode.slip:
        applyNle(
          nle.SlipClipOp(
            clipId: c.id,
            sourceDelta: delta,
            includeLinks: !allowDesyncForTrim,
          ),
        );
      case ProfessionalEditMode.roll:
        if (edge == 'out' && i + 1 < row.length) {
          applyNle(nle.RollEditOp(
              leftId: c.id,
              rightId: row[i + 1].id,
              delta: delta,
              includeLinks: !allowDesyncForTrim,
            ));
        } else if (edge == 'in' && i > 0) {
          applyNle(nle.RollEditOp(
              leftId: row[i - 1].id,
              rightId: c.id,
              delta: delta,
              includeLinks: !allowDesyncForTrim,
            ));
        } else {
          status(_a54('k037'));
        }
      case ProfessionalEditMode.slide:
        if (i > 0 && i + 1 < row.length) {
          applyNle(
            nle.SlideClipOp(
              leftId: row[i - 1].id,
              clipId: c.id,
              rightId: row[i + 1].id,
              delta: delta,
              includeLinks: !allowDesyncForTrim,
            ),
          );
        } else {
          status(_a54('k034'));
        }
    }
    return true;
  }

  Map<String, dynamic>? _sequenceJson(String id) {
    final raw = nleDocument.toJson();
    for (final s in raw['sequences'] as List) {
      if (s is Map && s['id'] == id) return Map<String, dynamic>.from(s);
    }
    return null;
  }

  ({String nestClipId, String childId, String version, String parentId})?
  _nestRef(String nestClipId) {
    final raw = nleDocument.toJson();
    for (final sequence in raw['sequences'] as List) {
      for (final track in (sequence as Map)['tracks'] as List) {
        for (final item in (track as Map)['items'] as List) {
          if (item is! Map || item['id'] != nestClipId) continue;
          final source = item['source'];
          if (source is Map && source['kind'] == 'sequence') {
            return (
              nestClipId: nestClipId,
              childId: source['id'] as String,
              version: '${source['version']}',
              parentId: sequence['id'] as String,
            );
          }
        }
      }
    }
    return null;
  }

  String? _findNestClipId({String? prefer}) {
    if (prefer != null && _nestRef(prefer) != null) return prefer;
    final selected = clip?.id;
    if (selected != null && _nestRef(selected) != null) return selected;
    final raw = nleDocument.toJson();
    for (final sequence in raw['sequences'] as List) {
      for (final track in (sequence as Map)['tracks'] as List) {
        for (final item in (track as Map)['items'] as List) {
          if (item is Map && item['source'] is Map && item['source']['kind'] == 'sequence') {
            return item['id'] as String;
          }
        }
      }
    }
    return null;
  }

  bool _nestGraphHasCycle() {
    final raw = nleDocument.toJson();
    final edges = <String, List<doc.NestEdge>>{};
    for (final sequence in raw['sequences'] as List) {
      final id = sequence['id'] as String;
      edges[id] = [
        for (final track in sequence['tracks'] as List)
          for (final item in track['items'] as List)
            if (item['source'] is Map && item['source']['kind'] == 'sequence')
              doc.NestEdge(
                clipId: item['id'] as String,
                childSequenceId: item['source']['id'] as String,
                version: '${item['source']['version']}',
              ),
      ];
    }
    try {
      doc.NestResolver(edges).validate(root: raw['rootSequenceId'] as String);
      return false;
    } catch (_) {
      return true;
    }
  }

  void enterNestedEditable({String? nestClipId}) {
    if (isNestedEditorActive) {
      status(_a54('k000'));
      return;
    }
    final id = _findNestClipId(prefer: nestClipId ?? clip?.id);
    if (id == null) {
      status(_a54('k038'));
      return;
    }
    final ref = _nestRef(id)!;
    final rootId = nleDocument.toJson()['rootSequenceId'] as String;
    final onStack = nestedEntryStack.any((f) => f.sequenceId == ref.childId);
    if (ref.childId == rootId || onStack || _nestGraphHasCycle()) {
      status(_a54('k039'));
      return;
    }
    final child = _sequenceJson(ref.childId);
    if (child == null) {
      status(_a54('k040'));
      return;
    }
    if (nestedEntryStack.isNotEmpty && nestedChildWorkingCopy != null) {
      nestedEntryStack.last.workingCopy =
          jsonDecode(jsonEncode(nestedChildWorkingCopy)) as Map<String, dynamic>;
      nestedEntryStack.last.originalDuration = nestedChildOriginalDuration;
    }
    final workingCopy =
        jsonDecode(jsonEncode(child)) as Map<String, dynamic>;
    final origDur = '${child['duration']}';
    nestedEntryStack.add(
      NestedEntryFrame(
        sequenceId: ref.childId,
        nestClipId: ref.nestClipId,
        pinnedVersion: ref.version,
        parentSequenceId: ref.parentId,
        enteredAtRevision: BigInt.from(session.projectRevision),
        workingCopy: workingCopy,
        originalDuration: origDur,
      ),
    );
    nestedChildWorkingCopy = workingCopy;
    nestedChildOriginalDuration = origDur;
    status(_a54('k041', [(ref.childId).toString()]));
  }

  void setNestedLengthPolicy(String? policy) {
    if (nestedEntryStack.isEmpty) return;
    nestedEntryStack.last.defaultLengthPolicy = policy;
    status(_a54('k043', [policy ?? _a54('k042')]));
  }


  List<Map<String, String>> nestedChildClipRows() {
    final copy = nestedChildWorkingCopy;
    if (copy == null) return const [];
    final rows = <Map<String, String>>[];
    for (final track in copy['tracks'] as List? ?? const []) {
      for (final item in (track as Map)['items'] as List? ?? const []) {
        if (item is! Map || item['source'] == null) continue;
        rows.add({
          'id': '${item['id']}',
          'name': '${item['name'] ?? item['id']}',
          'durationUs': '${_us(item['timelineRange']['duration'])}',
        });
      }
    }
    return rows;
  }

  void trimNestedChildClip(String clipId, int deltaFrames) {
    final copy = nestedChildWorkingCopy;
    if (copy == null || nestedEntryStack.isEmpty) {
      status(_a54('k044'));
      return;
    }
    final fps = sequenceFrameRate;
    final delta = doc.Q.of(deltaFrames * fps.denominator, fps.numerator);
    Map? target;
    for (final track in copy['tracks'] as List? ?? const []) {
      for (final item in (track as Map)['items'] as List? ?? const []) {
        if (item is Map && item['id'] == clipId && item['source'] != null) {
          target = item;
        }
      }
    }
    if (target == null) {
      status(_a54('k045'));
      return;
    }
    final duration = doc.Q.fromJson(
      Map<String, dynamic>.from(target['timelineRange']['duration'] as Map),
    );
    final next = duration + delta;
    if (next <= doc.Q.of(0)) {
      status(_a54('k046'));
      return;
    }
    if ('${next.toJson()}' == '${duration.toJson()}') return;
    final previewDoc = session.professionalPanelPreview['nleDocument'];
    final projectJson =
        previewDoc is Map && previewDoc.containsKey('effects')
            ? Map<String, dynamic>.from(previewDoc)
            : nleDocument.toJson();
    if (doc.speedCurveMapForClip(projectJson, target) != null) {
      status(
        _a54('k047'),
      );
      return;
    }
    final tm = target['timeMap'];
    var rate = doc.Q.of(1);
    if (tm is Map) {
      if (tm['kind'] != 'linear') {
        status(
          _a54('k048'),
        );
        return;
      }
      final rateRaw = tm['rate'];
      if (rateRaw is Map) {
        rate = doc.Q.fromJson(Map<String, dynamic>.from(rateRaw));
        if (rate <= doc.Q.of(0)) {
          status(_a54('k049'));
          return;
        }
      }
    }
    final frame = nestedEntryStack.last;
    frame.localUndo.add(
      jsonDecode(jsonEncode(copy)) as Map<String, dynamic>,
    );
    frame.localRedo.clear();
    target['timelineRange']['duration'] = next.toJson();
    if (target['sourceRange'] is Map) {
      target['sourceRange']['duration'] = (next * rate).toJson();
    }
    var covered = doc.Q.of(0);
    for (final track in copy['tracks'] as List? ?? const []) {
      for (final item in (track as Map)['items'] as List? ?? const []) {
        if (item is! Map || item['timelineRange'] == null) continue;
        final end = doc.Q.fromJson(
              Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
            ) +
            doc.Q.fromJson(
              Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
            );
        if (end > covered) covered = end;
      }
    }
    copy['duration'] = covered.toJson();
    frame.workingCopy = copy;
    status(_a54('k050', [(clipId).toString()]));
  }

  void editNestedChildDurationUs(int durationUs) {
    final copy = nestedChildWorkingCopy;
    if (copy == null || nestedEntryStack.isEmpty) {
      status(_a54('k044'));
      return;
    }
    if (durationUs <= 0) {
      status(_a54('k051'));
      return;
    }
    final nextDurJson = doc.Q.of(durationUs, 1000000).toJson();
    if ('${copy['duration']}' == '$nextDurJson') return;
    final frame = nestedEntryStack.last;
    frame.localUndo.add(
      jsonDecode(jsonEncode(copy)) as Map<String, dynamic>,
    );
    frame.localRedo.clear();
    copy['duration'] = nextDurJson;
    frame.workingCopy = copy;
    status(_a54('k052'));
  }

  bool get canNestedLocalUndo =>
      nestedEntryStack.isNotEmpty && nestedEntryStack.last.localUndo.isNotEmpty;

  bool get canNestedLocalRedo =>
      nestedEntryStack.isNotEmpty && nestedEntryStack.last.localRedo.isNotEmpty;

  bool undoNestedLocal() {
    if (!canNestedLocalUndo || nestedChildWorkingCopy == null) return false;
    final frame = nestedEntryStack.last;
    frame.localRedo.add(
      jsonDecode(jsonEncode(nestedChildWorkingCopy)) as Map<String, dynamic>,
    );
    final prev = frame.localUndo.removeLast();
    nestedChildWorkingCopy = prev;
    frame.workingCopy = prev;
    status(_a54('k053'));
    return true;
  }

  bool redoNestedLocal() {
    if (!canNestedLocalRedo || nestedChildWorkingCopy == null) return false;
    final frame = nestedEntryStack.last;
    frame.localUndo.add(
      jsonDecode(jsonEncode(nestedChildWorkingCopy)) as Map<String, dynamic>,
    );
    final next = frame.localRedo.removeLast();
    nestedChildWorkingCopy = next;
    frame.workingCopy = next;
    status(_a54('k054'));
    return true;
  }

  void discardNestedExit() {
    if (nestedEntryStack.isEmpty) {
      status(_a54('k055'));
      return;
    }
    nestedEntryStack.removeLast();
    if (nestedEntryStack.isEmpty) {
      nestedChildWorkingCopy = null;
      nestedChildOriginalDuration = null;
    } else {
      final parent = nestedEntryStack.last;
      nestedChildWorkingCopy = parent.workingCopy ??
          _sequenceJson(parent.sequenceId);
      nestedChildOriginalDuration = parent.originalDuration ??
          (nestedChildWorkingCopy == null
              ? null
              : '${nestedChildWorkingCopy!['duration']}');
    }
    status(_a54('k056'));
  }


  doc.ProjectDocument? _extendWithoutShiftingLaterClips({
    required doc.ProjectDocument before,
    required doc.ProjectDocument rippled,
    required String nestClipId,
  }) {
    final beforeJson = before.toJson();
    final afterJson = jsonDecode(jsonEncode(rippled.toJson())) as Map<String, dynamic>;
    final beforeStarts = <String, Map<String, dynamic>>{};
    for (final sequence in beforeJson['sequences'] as List) {
      for (final track in (sequence as Map)['tracks'] as List) {
        for (final item in (track as Map)['items'] as List) {
          if (item is Map && item['source'] != null && item['id'] is String) {
            beforeStarts[item['id'] as String] = Map<String, dynamic>.from(
              item['timelineRange'] as Map,
            );
          }
        }
      }
    }
    String? hostSequenceId;
    doc.Q? nestEnd;
    for (final sequence in beforeJson['sequences'] as List) {
      for (final track in (sequence as Map)['tracks'] as List) {
        for (final item in (track as Map)['items'] as List) {
          if (item is Map && item['id'] == nestClipId) {
            hostSequenceId = sequence['id'] as String?;
            final range = Map<String, dynamic>.from(item['timelineRange'] as Map);
            nestEnd =
                doc.Q.fromJson(Map<String, dynamic>.from(range['start'] as Map)) +
                doc.Q.fromJson(Map<String, dynamic>.from(range['duration'] as Map));
          }
        }
      }
    }
    if (hostSequenceId == null || nestEnd == null) return null;
    try {
      for (final sequence in afterJson['sequences'] as List) {
        if (sequence is! Map || sequence['id'] != hostSequenceId) continue;
        for (final track in (sequence)['tracks'] as List) {
          final items = (track as Map)['items'] as List;
          for (final item in items) {
            if (item is! Map || item['source'] == null) continue;
            final id = item['id'];
            if (id == nestClipId || id is! String) continue;
            final original = beforeStarts[id];
            if (original == null) continue;
            final originalStart = doc.Q.fromJson(
              Map<String, dynamic>.from(original['start'] as Map),
            );
            if (originalStart < nestEnd) continue;
            item['timelineRange'] = {
              'start': Map<String, dynamic>.from(original['start'] as Map),
              'duration': Map<String, dynamic>.from(
                (item['timelineRange'] as Map)['duration'] as Map,
              ),
            };
          }
        }
      }
      for (final sequence in afterJson['sequences'] as List) {
        if (sequence is! Map || sequence['id'] != hostSequenceId) continue;
        for (final track in sequence['tracks'] as List) {
          _rebuildGapsInTrack(
            sequence as Map<String, dynamic>,
            track as Map<String, dynamic>,
          );
        }
      }
      return doc.ProjectDocument.fromJson(afterJson);
    } catch (_) {
      return null;
    }
  }

  void _rebuildGapsInTrack(Map<String, dynamic> sequence, Map<String, dynamic> track) {
    final kept = <Map<String, dynamic>>[];
    for (final item in track['items'] as List) {
      if (item is Map && item['source'] != null) {
        kept.add(Map<String, dynamic>.from(item));
      }
    }
    kept.sort((a, b) {
      final as = doc.Q.fromJson(Map<String, dynamic>.from(a['timelineRange']['start'] as Map));
      final bs = doc.Q.fromJson(Map<String, dynamic>.from(b['timelineRange']['start'] as Map));
      return as.compareTo(bs);
    });
    final rebuilt = <Map<String, dynamic>>[];
    var cursor = doc.Q.of(0);
    var gapIndex = 0;
    for (final item in kept) {
      final start = doc.Q.fromJson(
        Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
      );
      final duration = doc.Q.fromJson(
        Map<String, dynamic>.from(item['timelineRange']['duration'] as Map),
      );
      if (start < cursor) {
        throw StateError('extend overlap');
      }
      if (start > cursor) {
        rebuilt.add({
          'id': 'pro-extend-gap-${track['id']}-${gapIndex++}',
          'trackId': track['id'],
          'timelineRange': {
            'start': cursor.toJson(),
            'duration': (start - cursor).toJson(),
          },
        });
      }
      rebuilt.add(item);
      cursor = start + duration;
    }
    final seqDuration = doc.Q.fromJson(
      Map<String, dynamic>.from(sequence['duration'] as Map),
    );
    if (cursor > seqDuration) {
      sequence['duration'] = cursor.toJson();
    } else if (cursor < seqDuration) {
      rebuilt.add({
        'id': 'pro-extend-gap-${track['id']}-${gapIndex++}',
        'trackId': track['id'],
        'timelineRange': {
          'start': cursor.toJson(),
          'duration': (seqDuration - cursor).toJson(),
        },
      });
    }
    track['items'] = rebuilt;
  }

  void _popNestedEntryStackAfterWriteback() {
    nestedEntryStack.removeLast();
    if (nestedEntryStack.isEmpty) {
      nestedChildWorkingCopy = null;
      nestedChildOriginalDuration = null;
    } else {
      final parent = nestedEntryStack.last;
      nestedChildWorkingCopy =
          parent.workingCopy ?? _sequenceJson(parent.sequenceId);
      nestedChildOriginalDuration =
          parent.originalDuration ??
          (nestedChildWorkingCopy == null
              ? null
              : '${nestedChildWorkingCopy!['duration']}');
    }
  }

  /// Shared nested writeback evaluator used by both the UI button
  /// [commitNestedExit] and Agent `timeline.nest.commitWriteback` (Step 4C).
  /// When [dryRun] is true, never publishes and never mutates [nestedEntryStack]
  /// or [nestedChildWorkingCopy].
  NestedWritebackOutcome evaluateNestedWriteback({
    required bool dryRun,
    List<String>? rippleTrackIds,
  }) {
    if (nestedEntryStack.isEmpty || nestedChildWorkingCopy == null) {
      return NestedWritebackOutcome(
        ok: false,
        code: 'NOT_IN_NESTED_SEQUENCE',
        message: _a54('k057'),
      );
    }
    for (final f in nestedEntryStack) {
      final live = _nestRef(f.nestClipId);
      if (live == null || live.version != f.pinnedVersion) {
        return NestedWritebackOutcome(
          ok: false,
          code: 'PINNED_VERSION_STALE',
          message: _a54('k058'),
        );
      }
    }
    final frame = nestedEntryStack.last;
    final changed =
        '${nestedChildWorkingCopy!['duration']}' != nestedChildOriginalDuration;
    final policyName = frame.defaultLengthPolicy;
    if (changed && policyName == null) {
      return NestedWritebackOutcome(
        ok: false,
        code: 'NEST_LENGTH_POLICY_REQUIRED',
        message: _a54('k059'),
      );
    }
    final mapped = switch (policyName) {
      'clamp' => 'trim',
      'extend' => 'ripple',
      'ripple' => 'ripple',
      _ => null,
    };
    final before = nleDocument;
    try {
      var after = doc.applyEdit(
        before,
        doc.CommitNestedWriteback(
          entryPath: [
            for (final f in nestedEntryStack)
              doc.NestPathStep(
                nestClipId: f.nestClipId,
                pinnedVersion: f.pinnedVersion,
              ),
          ],
          editedChildSequence: nestedChildWorkingCopy!,
          layerPolicies: [
            for (final f in nestedEntryStack)
              doc.NestLayerPolicy(
                nestClipId: f.nestClipId,
                lengthPolicy: changed ? mapped : null,
              ),
          ],
          rippleTrackIds: rippleTrackIds ?? const [],
        ),
        nextVersion: _makeVersionAllocator(before),
        newId: () =>
            'pro-nest-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
      );
      final usedExtend = changed && policyName == 'extend';
      if (usedExtend) {
        final adjusted = _extendWithoutShiftingLaterClips(
          before: before,
          rippled: after,
          nestClipId: frame.nestClipId,
        );
        if (adjusted == null) {
          return NestedWritebackOutcome(
            ok: false,
            code: 'NEST_EXTEND_OVERLAP',
            message: _a54('k060'),
          );
        }
        after = adjusted;
      }
      if (!dryRun) {
        _publish(
          after,
          _a54('k061'),
          operation: 'CommitNestedWriteback',
        );
        _popNestedEntryStackAfterWriteback();
      }
      return NestedWritebackOutcome(
        ok: true,
        message: _a54('k061'),
        afterDocument: after,
        usedAdapterExtend: usedExtend,
      );
    } on StudioException catch (e) {
      if (changed &&
          policyName == 'extend' &&
          e.code != 'NEST_CYCLE' &&
          e.code != 'NEST_CYCLE_DETECTED' &&
          e.code != 'PINNED_VERSION_STALE' &&
          e.code != 'FIELD_LOCKED' &&
          e.code != doc.nestSpeedCurveLengthChangeUnsupported &&
          e.code != 'OFF_FRAME_GRID' &&
          e.code != 'OFF_SAMPLE_GRID') {
        final manual = _manualExtendWriteback(
          nestClipId: frame.nestClipId,
          child: nestedChildWorkingCopy!,
        );
        if (manual != null) {
          if (!dryRun) {
            _publish(
              manual,
              _a54('k062'),
              operation: 'CommitNestedWriteback',
            );
            _popNestedEntryStackAfterWriteback();
          }
          return NestedWritebackOutcome(
            ok: true,
            message:
                _a54('k062'),
            afterDocument: manual,
            usedAdapterExtend: true,
          );
        }
        return NestedWritebackOutcome(
          ok: false,
          code: 'NEST_EXTEND_OVERLAP',
          message: _a54('k063'),
        );
      }
      return NestedWritebackOutcome(
        ok: false,
        code: e.code,
        message: _a54('k064', [(e.code).toString()]),
      );
    } catch (e) {
      if (changed && policyName == 'extend') {
        final manual = _manualExtendWriteback(
          nestClipId: frame.nestClipId,
          child: nestedChildWorkingCopy!,
        );
        if (manual != null) {
          if (!dryRun) {
            _publish(
              manual,
              _a54('k062'),
              operation: 'CommitNestedWriteback',
            );
            _popNestedEntryStackAfterWriteback();
          }
          return NestedWritebackOutcome(
            ok: true,
            message:
                _a54('k062'),
            afterDocument: manual,
            usedAdapterExtend: true,
          );
        }
        return NestedWritebackOutcome(
          ok: false,
          code: 'NEST_EXTEND_OVERLAP',
          message: _a54('k063'),
        );
      }
      return NestedWritebackOutcome(
        ok: false,
        code: 'NEST_WRITEBACK_FAILED',
        message: _a54('k064', [(e).toString()]),
      );
    }
  }

  void commitNestedExit() {
    final res = evaluateNestedWriteback(dryRun: false);
    if (!res.ok) {
      status(res.message);
    }
  }

  doc.ProjectDocument? _manualExtendWriteback({
    required String nestClipId,
    required Map<String, dynamic> child,
  }) {
    try {
      final json = jsonDecode(jsonEncode(nleDocument.toJson())) as Map<String, dynamic>;
      final childId = child['id'];
      final sequences = json['sequences'] as List;
      var replaced = false;
      for (var i = 0; i < sequences.length; i++) {
        if (sequences[i] is Map && sequences[i]['id'] == childId) {
          sequences[i] = jsonDecode(jsonEncode(child));
          replaced = true;
        }
      }
      if (!replaced) return null;
      final childDuration = doc.Q.fromJson(
        Map<String, dynamic>.from(child['duration'] as Map),
      );
      var updatedNest = false;
      for (final sequence in sequences) {
        for (final track in (sequence as Map)['tracks'] as List) {
          final items = (track as Map)['items'] as List;
          for (final item in items) {
            if (item is! Map || item['id'] != nestClipId) continue;
            if (doc.speedCurveMapForClip(json, item) != null) return null;
            final tm = item['timeMap'];
            if (tm is! Map || tm['kind'] != 'linear') return null;
            final rateRaw = tm['rate'];
            if (rateRaw is! Map) return null;
            final rate = doc.Q.fromJson(Map<String, dynamic>.from(rateRaw));
            if (rate <= doc.Q.of(0)) return null;
            final nextTimeline = childDuration / rate;
            final itemStart = doc.Q.fromJson(
              Map<String, dynamic>.from(item['timelineRange']['start'] as Map),
            );
            final itemNewEnd = itemStart + nextTimeline;
            for (final other in items) {
              if (other is! Map ||
                  other['id'] == nestClipId ||
                  other['source'] == null) {
                continue;
              }
              final otherStart = doc.Q.fromJson(
                Map<String, dynamic>.from(
                  other['timelineRange']['start'] as Map,
                ),
              );
              final otherEnd = otherStart +
                  doc.Q.fromJson(
                    Map<String, dynamic>.from(
                      other['timelineRange']['duration'] as Map,
                    ),
                  );
              if (itemStart < otherEnd && otherStart < itemNewEnd) {
                return null;
              }
            }
            item['timelineRange']['duration'] = nextTimeline.toJson();
            item['sourceRange'] = {
              'start': doc.Q.of(0).toJson(),
              'duration': childDuration.toJson(),
            };
            item['timeMap'] = {
              'kind': 'linear',
              'rate': rate.toJson(),
            };
            updatedNest = true;
          }
        }
      }
      if (!updatedNest) return null;
      for (final sequence in sequences) {
        for (final track in (sequence as Map)['tracks'] as List) {
          _rebuildGapsInTrack(
            sequence as Map<String, dynamic>,
            track as Map<String, dynamic>,
          );
        }
      }
      final candidate = doc.ProjectDocument.fromJson(json);
      doc.requireLocalEditingWritable(candidate);
      return candidate;
    } catch (_) {
      return null;
    }
  }

  void compound() {
    final ids = session.selected.map((c) => c.id).toList();
    if (ids.isEmpty) {
      status(_a54('k065'));
      return;
    }
    applyNle(
      nle.CreateCompoundClipOp(
        clipIds: ids,
        newSequenceId: 'compound-${_allocation++}',
      ),
    );
  }

  /// Group B I-007 Step 6: decompose the selected single compound clip (or
  /// canonical linked A/V compound pair) in-place on the root sequence.
  void decomposeSelectedCompound() {
    if (nestedEntryStack.isNotEmpty || session.closedItems.nested != null) {
      status(_a54('k066'));
      return;
    }
    final ids = session.selected.map((c) => c.id).toList();
    if (ids.isEmpty) {
      status(_a54('k067'));
      return;
    }
    if (ids.length > 2) {
      status(_a54('k068'));
      return;
    }
    final raw = nleDocument.toJson();
    final rootSeq = (raw['sequences'] as List).firstWhere(
      (s) => (s as Map)['id'] == raw['rootSequenceId'],
    ) as Map;
    ({Map track, Map clip})? findInRoot(String id) {
      for (final track in rootSeq['tracks'] as List) {
        for (final item in (track as Map)['items'] as List) {
          if ((item as Map)['id'] == id && item['source'] != null) {
            return (track: track, clip: item);
          }
        }
      }
      return null;
    }

    final first = findInRoot(ids.first);
    if (first == null ||
        first.clip['source'] is! Map ||
        (first.clip['source'] as Map)['kind'] != 'sequence') {
      status(_a54('k069'));
      return;
    }
    if (ids.length == 2) {
      final second = findInRoot(ids[1]);
      final src1 = first.clip['source'] as Map;
      final src2 = second?.clip['source'];
      final gid = first.clip['linkGroupId'];
      final groups = raw['linkGroups'] as List;
      Map? linkGroup;
      if (gid != null) {
        for (final g in groups) {
          if ((g as Map)['id'] == gid) {
            linkGroup = g;
            break;
          }
        }
      }
      final kinds = second == null
          ? const <Object?>{}
          : {first.track['kind'], second.track['kind']};
      final members = linkGroup == null
          ? const <String>{}
          : {
              for (final m in linkGroup['members'] as List)
                (m as Map)['clipId'] as String,
            };
      final isPairedCompound =
          second != null &&
          src2 is Map &&
          src2['kind'] == 'sequence' &&
          src2['id'] == src1['id'] &&
          src2['version'] == src1['version'] &&
          gid != null &&
          second.clip['linkGroupId'] == gid &&
          kinds.length == 2 &&
          kinds.contains('video') &&
          kinds.contains('audio') &&
          members.length == 2 &&
          members.contains(ids[0]) &&
          members.contains(ids[1]);
      if (!isPairedCompound) {
        status(_a54('k068'));
        return;
      }
    }
    applyNle(
      nle.DecomposeCompoundClipOp(
        clipId: ids.first,
        onlySelected: true,
      ),
    );
  }

  /// Group B explicit auto-close move (professional timeline, toggle ON).
  /// Moves [clipId] (with AV links) so its start lands on the quantized
  /// [targetStartUs], then closes the vacated source gap. Never falls back to
  /// editClip; refusals leave the project and undo history untouched.
  bool commitProfessionalAutoCloseMove(String clipId, int targetStartUs) {
    final before = nleDocument;
    try {
      final raw = before.toJson();
      final seq = (raw['sequences'] as List).firstWhere(
        (x) => x['id'] == raw['rootSequenceId'],
      ) as Map;
      Map? clip;
      Map? track;
      for (final t in seq['tracks'] as List) {
        for (final c in (t as Map)['items'] as List) {
          if ((c as Map)['id'] == clipId && c['source'] != null) {
            clip = c;
            track = t;
          }
        }
      }
      if (clip == null || track == null) {
        throw const StudioException('CLIP_NOT_FOUND');
      }
      final docStart = doc.Q.fromJson(clip['timelineRange']['start']);
      final requested = doc.Q.of(targetStartUs, 1000000);
      final doc.Q targetQ;
      if (track['kind'] == 'audio') {
        targetQ = doc.Q(
          doc.sampleIndex(requested, 48000, doc.Rounding.tiesToEven),
          BigInt.from(48000),
        );
      } else {
        final fr = seq['frameRate'] as Map;
        final fps = doc.FrameRate(fr['n'] as int, fr['d'] as int);
        targetQ = fps.quantize(requested, doc.Rounding.tiesToEven);
      }
      final delta = targetQ - docStart;
      if (delta == doc.Q.of(0)) return true;
      final after = doc.applyEdit(
        before,
        doc.MoveClips(
          [clipId],
          delta,
          mode: 'reject',
          includeLinks: true,
          closeSourceGap: true,
        ),
        nextVersion: _makeVersionAllocator(before),
        newId: () =>
            'gap-auto-close-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
      );
      _publish(
        after,
        _a54('k070'),
        operation: 'MoveClips:autoClose',
        baselineDocument: before,
      );
      return true;
    } on StudioException catch (e) {
      status(_a54('k071', [(e.code).toString()]));
      return false;
    }
  }

}

String _speedCurveRefusalText(String code) => switch (code) {
  'FIELD_LOCKED' => _a54('k072'),
  'CLIP_NOT_FOUND' => _a54('k073'),
  'NOT_FOUND' => _a54('k074'),
  'UNSUPPORTED_EDIT_TECHNIQUE' =>
    _a54('k075'),
  'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE' =>
    _a54('k076'),
  _ => _a54('k077'),
};

extension ProfessionalInspectorSliceCAdapter on ProfessionalWorkbenchController {
  InspectorEditOutcome _runSpeedCurveEdit(
    doc.EditOperation op,
    String okMessage, {
    bool handleTransitionConflict = false,
  }) {
    final before = nleDocument;
    try {
      final after = doc.applyEdit(
        before,
        op,
        nextVersion: _makeVersionAllocator(before),
        newId: () =>
            'pro-speedcurve-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
      );
      if (after.canonicalJson == before.canonicalJson) {
        session.clearPendingRetimeTransitionRemoval();
        status(_a54('k078', [(okMessage).toString()]));
        return InspectorEditOutcome.ok(_a54('k078', [(okMessage).toString()]));
      }
      session.clearPendingRetimeTransitionRemoval();
      _publish(after, _a54('k079', [(okMessage).toString()]), operation: ProfessionalNleAdapterI18n.operationName(op));
      return InspectorEditOutcome.ok(_a54('k079', [(okMessage).toString()]));
    } on StudioException catch (e) {
      if (handleTransitionConflict &&
          e.code == 'UNSUPPORTED_EDIT_TECHNIQUE' &&
          op is doc.SetSpeedCurve) {
        var pointsValid = true;
        try {
          doc.SpeedCurveMap.fromPoints(op.points);
        } on StudioException {
          pointsValid = false;
        }
        if (pointsValid) {
          final rawBefore = before.toJson();
          final participatingIds = <String>{};
          var allRemovable = true;
          for (final t in (rawBefore['transitions'] as List? ?? const [])) {
            if (t is! Map) continue;
            if (t['leftClipId'] == op.clipId || t['rightClipId'] == op.clipId) {
              final id = t['id'];
              if (id is String) participatingIds.add(id);
              if (t['kind'] != 'dissolve') allRemovable = false;
            }
          }
          for (final ef in (rawBefore['effects'] as List? ?? const [])) {
            if (ef is! Map) continue;
            if (!doc.allEffectTransitionTypes.contains(ef['type'])) continue;
            final p = ef['parameters'];
            if (p is! Map) continue;
            if (p['leftClipId'] == op.clipId || p['rightClipId'] == op.clipId) {
              final id = ef['id'];
              if (id is String) participatingIds.add(id);
            }
          }
          if (participatingIds.isNotEmpty) {
            StudioException? simError;
            var simPassed = false;
            if (allRemovable) {
              try {
                final beforeCopy = doc.ProjectDocument.fromJson(
                  _deepCopyJsonMap(rawBefore),
                );
                final alloc = _makeVersionAllocator(beforeCopy);
                String nextId() =>
                    'pro-speedcurve-sim-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}';
                final removed = doc.removeTransitionsById(
                  beforeCopy,
                  participatingIds,
                  nextVersion: alloc,
                  newId: nextId,
                );
                final afterSim = doc.applyEdit(
                  removed,
                  op,
                  nextVersion: alloc,
                  newId: nextId,
                );
                final verified = doc.ProjectDocument.fromJson(afterSim.toJson());
                if (doc.findTransitionConflicts(verified).isEmpty) {
                  doc.requireLocalEditingWritable(verified);
                  simPassed = true;
                }
              } on StudioException catch (se) {
                simError = se;
              }
            }
            if (allRemovable && simPassed) {
              final targetClip = session.clips
                  .where((c) => c.id == op.clipId)
                  .firstOrNull;
              session.setPendingRetimeTransitionRemoval(
                PendingRetimeTransitionRemoval(
                  kind: PendingRetimeKind.speedCurve,
                  editVersion: session.editVersion,
                  targetClipIds: [op.clipId],
                  targetRatesBefore: {op.clipId: targetClip?.rate ?? 1.0},
                  conflictTransitionIds: participatingIds,
                  speedCurveClipId: op.clipId,
                  speedCurvePoints: op.points,
                ),
              );
              final message = _a54('k080');
              status(message);
              return InspectorEditOutcome.refused(e.code, message, e.path);
            }
            session.clearPendingRetimeTransitionRemoval();
            final reasonCode = simError?.code ?? 'TRANSITION_PROFILE_UNSUPPORTED';
            final message =
                _a54('k081', [(reasonCode).toString()]);
            status(message);
            return InspectorEditOutcome.refused(reasonCode, message, e.path);
          }
        }
      }
      session.clearPendingRetimeTransitionRemoval();
      final detail = e.path.isEmpty ? e.code : '${e.code} (${e.path})';
      final message = _a54('k082', [(_speedCurveRefusalText(e.code)).toString(), (detail).toString()]);
      status(message);
      return InspectorEditOutcome.refused(e.code, message, e.path);
    } catch (e) {
      session.clearPendingRetimeTransitionRemoval();
      final message = _a54('k083', [(e).toString()]);
      status(message);
      return InspectorEditOutcome.refused('EDIT_FAILED', message);
    }
  }

  /// Enabled clip-owned studio.fx/speedCurve@1.0.0 effect for [clipId], if any.
  Map<String, dynamic>? speedCurveEffectForClip(String clipId) {
    for (final e in doc.speedCurveEffects(nleDocument.toJson())) {
      if (e['enabled'] == false) continue;
      final owner = e['owner'];
      if (owner is Map && owner['kind'] == 'clip' && owner['id'] == clipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  /// Timeline duration of [clipId] in the root sequence, or null if missing.
  doc.Q? clipTimelineDuration(String clipId) {
    final seq = nleDocument.toJson()['sequences'][0] as Map;
    for (final t in seq['tracks'] as List) {
      for (final c in (t as Map)['items'] as List) {
        if ((c as Map)['id'] != clipId) continue;
        return doc.Q.fromJson(
          Map<String, dynamic>.from(c['timelineRange']['duration'] as Map),
        );
      }
    }
    return null;
  }

  /// True when the track owning [clipId] is locked (SetSpeedCurve refuses).
  bool speedCurveTrackLocked(String clipId) {
    final seq = nleDocument.toJson()['sequences'][0] as Map;
    for (final t in seq['tracks'] as List) {
      final track = t as Map;
      for (final c in track['items'] as List) {
        if ((c as Map)['id'] == clipId) return track['locked'] == true;
      }
    }
    return false;
  }

  InspectorEditOutcome applyInspectorSpeedCurve(
    String clipId,
    List<doc.SpeedCurvePoint> points,
  ) =>
      _runSpeedCurveEdit(
        doc.SetSpeedCurve(clipId, points),
        _a54('k084'),
        handleTransitionConflict: true,
      );

  InspectorEditOutcome removeInspectorSpeedCurve(String clipId) {
    final existing = speedCurveEffectForClip(clipId);
    if (existing == null) {
      final message = _a54('k082', [_speedCurveRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runSpeedCurveEdit(
      doc.RemoveSpeedCurve(existing['id'] as String),
      _a54('k085'),
    );
  }
}

int _allocation = 0;

double _double(doc.Q q) => q.n.toDouble() / q.d.toDouble();

// ---------------------------------------------------------------------------
// Workbench UI Slice B (2026-12-17): inspector File LUT + push transition.
// Thin UI adapter over the existing SetFileLut / RemoveFileLut and
// SetPushTransition / RemovePushTransition edit algebra. No new algebra.
// ---------------------------------------------------------------------------

/// Structured outcome of a Slice B inspector write. [code] is null on success.
/// Result of [ProfessionalNleAdapter.evaluateNestedWriteback] (Step 4C).
final class NestedWritebackOutcome {
  const NestedWritebackOutcome({
    required this.ok,
    this.code,
    required this.message,
    this.afterDocument,
    this.usedAdapterExtend = false,
  });

  final bool ok;
  final String? code;
  final String message;
  final doc.ProjectDocument? afterDocument;
  final bool usedAdapterExtend;
}

final class InspectorEditOutcome {
  const InspectorEditOutcome.ok(this.message) : code = null, path = '';
  const InspectorEditOutcome.refused(this.code, this.message, [this.path = '']);
  final String? code;
  final String path;
  final String message;
  bool get ok => code == null;
}

String _lutRefusalText(String code) => switch (code) {
  'S2_LUT_CUBE_INVALID' => _a54('k086'),
  'S2_LUT_CUBE_UNAVAILABLE' => _a54('k087'),
  'FIELD_LOCKED' => _a54('k088'),
  'NOT_FOUND' => _a54('k089'),
  _ => _a54('k090'),
};

String _pushRefusalText(String code) => switch (code) {
  'FIELD_LOCKED' => _a54('k091'),
  'UNSUPPORTED_EDIT_TECHNIQUE' =>
    _a54('k092'),
  'HANDLE_UNAVAILABLE' => _a54('k093'),
  'TRANSITION_NOT_ADJACENT' => _a54('k094'),
  'CLIP_NOT_FOUND' => _a54('k073'),
  'NOT_FOUND' => _a54('k095'),
  'TRANSITION_RANGE' => _a54('k096'),
  _ => _a54('k097'),
};

String _slideRefusalText(String code) => switch (code) {
  'FIELD_LOCKED' || 'TRACK_LOCKED' => _a54('k091'),
  'UNSUPPORTED_EDIT_TECHNIQUE' =>
    _a54('k098'),
  'HANDLE_UNAVAILABLE' => _a54('k093'),
  'TRANSITION_NOT_ADJACENT' => _a54('k094'),
  'CLIP_NOT_FOUND' => _a54('k073'),
  'NOT_FOUND' => _a54('k099'),
  'TRANSITION_RANGE' => _a54('k096'),
  _ => _a54('k100'),
};

String _wipeRefusalText(String code) => switch (code) {
  'FIELD_LOCKED' || 'TRACK_LOCKED' => _a54('k091'),
  'UNSUPPORTED_EDIT_TECHNIQUE' =>
    _a54('k101'),
  'HANDLE_UNAVAILABLE' => _a54('k093'),
  'TRANSITION_NOT_ADJACENT' => _a54('k094'),
  'CLIP_NOT_FOUND' => _a54('k073'),
  'NOT_FOUND' => _a54('k102'),
  'TRANSITION_RANGE' => _a54('k096'),
  _ => _a54('k103'),
};

String _dipToColorRefusalText(String code) => switch (code) {
  'FIELD_LOCKED' || 'TRACK_LOCKED' => _a54('k091'),
  'UNSUPPORTED_EDIT_TECHNIQUE' =>
    _a54('k104'),
  'HANDLE_UNAVAILABLE' => _a54('k093'),
  'TRANSITION_NOT_ADJACENT' => _a54('k094'),
  'CLIP_NOT_FOUND' => _a54('k073'),
  'NOT_FOUND' => _a54('k105'),
  'TRANSITION_RANGE' => _a54('k096'),
  _ => _a54('k106'),
};

String _irisWipeRefusalText(String code) => switch (code) {
  'FIELD_LOCKED' || 'TRACK_LOCKED' => _a54('k091'),
  'UNSUPPORTED_EDIT_TECHNIQUE' =>
    _a54('k107'),
  'HANDLE_UNAVAILABLE' || 'TRANSITION_HANDLE_MISSING' =>
    _a54('k093'),
  'TRANSITION_NOT_ADJACENT' => _a54('k094'),
  'CLIP_NOT_FOUND' => _a54('k073'),
  'NOT_FOUND' => _a54('k108'),
  'TRANSITION_RANGE' => _a54('k096'),
  _ => _a54('k109'),
};

String _dissolveRefusalText(String code) => switch (code) {
  'FIELD_LOCKED' || 'TRACK_LOCKED' => _a54('k091'),
  'TRANSITION_PROFILE_UNSUPPORTED' || 'UNSUPPORTED_EDIT_TECHNIQUE' =>
    _a54('k110'),
  'TRANSITION_HANDLE_MISSING' || 'HANDLE_UNAVAILABLE' =>
    _a54('k093'),
  'TRANSITION_NOT_ADJACENT' => _a54('k094'),
  'CLIP_NOT_FOUND' => _a54('k073'),
  'NOT_FOUND' => _a54('k111'),
  'TRANSITION_RANGE' => _a54('k096'),
  _ => _a54('k112'),
};

extension ProfessionalInspectorSliceBAdapter on ProfessionalWorkbenchController {
  String _nextVersionFor(doc.ProjectDocument before, String id) {
    final json = before.toJson();
    for (final s in json['sequences'] as List? ?? const []) {
      if ((s as Map)['id'] == id) {
        return '${(int.tryParse('${s['version']}') ?? 0) + 1}';
      }
    }
    for (final c in json['captions'] as List? ?? const []) {
      if ((c as Map)['id'] == id) {
        return '${(int.tryParse('${c['version']}') ?? 0) + 1}';
      }
    }
    for (final e in json['effects'] as List? ?? const []) {
      if ((e as Map)['id'] == id) {
        return '${(int.tryParse('${e['version']}') ?? 0) + 1}';
      }
    }
    final seq = (json['sequences'] as List).first as Map;
    for (final t in seq['tracks'] as List? ?? const []) {
      for (final item in (t as Map)['items'] as List? ?? const []) {
        if ((item as Map)['id'] == id) {
          return '${(int.tryParse('${item['version']}') ?? 0) + 1}';
        }
      }
    }
    return '1';
  }

  InspectorEditOutcome applyDocumentEditOperation(
    doc.EditOperation op, {
    String? okMessage,
    String idPrefix = 'pro-p0c',
  }) => _runInspectorEdit(
    op,
    okMessage ?? _a54('k113'),
    (code) => _a54('k114', [(code).toString()]),
    idPrefix,
  );

  List<doc.PasteClips> _collectPasteOps(doc.EditOperation op) {
    if (op is doc.PasteClips) return [op];
    if (op is doc.CompoundEditOperation) {
      return [
        for (final child in op.operations) ..._collectPasteOps(child),
      ];
    }
    return const [];
  }

  Map<String, ({String trackId, Map<String, dynamic> clip})> _indexSourceClips(
    doc.ProjectDocument document,
  ) {
    final raw = document.toJson();
    final seq = (raw['sequences'] as List).firstWhere(
      (s) => s['id'] == raw['rootSequenceId'],
    ) as Map;
    final out = <String, ({String trackId, Map<String, dynamic> clip})>{};
    for (final t in seq['tracks'] as List) {
      final trackId = (t as Map)['id'] as String;
      for (final item in t['items'] as List) {
        final m = Map<String, dynamic>.from(item as Map);
        if (m['source'] == null) continue;
        final id = m['id'] as String?;
        if (id != null) {
          out[id] = (trackId: trackId, clip: m);
        }
      }
    }
    return out;
  }

  doc.Q _clipQ(Map<String, dynamic> clip, String rangeKey, String fieldKey) {
    final r = clip[rangeKey] as Map;
    return doc.Q.fromJson(Map<String, dynamic>.from(r[fieldKey] as Map));
  }

  doc.Q _clipRate(Map<String, dynamic> clip) {
    final tm = clip['timeMap'] as Map;
    return doc.Q.fromJson(Map<String, dynamic>.from(tm['rate'] as Map));
  }

  void _resolveSinglePasteOverrides({
    required doc.ProjectDocument stepBefore,
    required doc.ProjectDocument stepAfter,
    required doc.PasteClips pasteOp,
    required List<String> stepAllocatedIds,
    required WorkbenchSessionClipboard clipSnap,
    required Map<String, ({double gainDb, bool muted, String? assetId})>
    liveAudio,
    required Map<String, ({double gainDb, bool muted, String? assetId})>
    overrides,
  }) {
    final beforeClips = _indexSourceClips(stepBefore);
    final afterClips = _indexSourceClips(stepAfter);
    final delta = pasteOp.at - pasteOp.payload.origin;

    // 1. Rebuild newClipId -> sourceClipId in exact DOC/clipboard.dart:671-684 order.
    final remapped = <String, String>{};
    var cursor = 0;
    String remap(String oldId) => remapped.putIfAbsent(oldId, () {
      if (cursor >= stepAllocatedIds.length) {
        throw const StudioException('PASTE_MAPPING_FAILED', 'allocatedIds');
      }
      return stepAllocatedIds[cursor++];
    });
    for (final c in pasteOp.payload.clips) {
      remap(c['id'] as String);
      for (final e in c['effectIds'] as List) {
        remap(e as String);
      }
      if (c['linkGroupId'] != null) {
        remap(c['linkGroupId'] as String);
      }
      if (c['selectionGroupId'] != null) {
        remap(c['selectionGroupId'] as String);
      }
    }

    final pastedNewIds = <String>{};
    doc.Q? earliestIncomingStart;
    for (final srcClip in pasteOp.payload.clips) {
      final srcId = srcClip['id'] as String;
      final newId = remapped[srcId];
      if (newId == null || !pastedNewIds.add(newId)) {
        throw const StudioException('PASTE_MAPPING_FAILED', 'clipId');
      }
      if (beforeClips.containsKey(newId)) {
        throw const StudioException('PASTE_MAPPING_FAILED', 'duplicateId');
      }
      final placed = afterClips[newId];
      if (placed == null) {
        throw const StudioException('PASTE_MAPPING_FAILED', 'missingClip');
      }
      final expectedTrack =
          pasteOp.targetTrackMap[srcClip['trackId'] as String] ??
          (srcClip['trackId'] as String);
      final expectedStart = _clipQ(srcClip, 'timelineRange', 'start') + delta;
      final expectedDur = _clipQ(srcClip, 'timelineRange', 'duration');
      final actualStart = _clipQ(placed.clip, 'timelineRange', 'start');
      final actualDur = _clipQ(placed.clip, 'timelineRange', 'duration');
      if (placed.trackId != expectedTrack ||
          actualStart != expectedStart ||
          actualDur != expectedDur ||
          jsonEncode(placed.clip['source']) != jsonEncode(srcClip['source'])) {
        throw const StudioException('PASTE_MAPPING_FAILED', 'clipVerify');
      }
      if (earliestIncomingStart == null ||
          expectedStart < earliestIncomingStart) {
        earliestIncomingStart = expectedStart;
      }
      final srcAudio = clipSnap.clipAudioBySourceId[srcId];
      if (srcAudio == null) {
        throw const StudioException('CLIPBOARD_STALE', 'clipAudioBySourceId');
      }
      final entry = (
        gainDb: srcAudio.gainDb,
        muted: srcAudio.muted,
        assetId: null,
      );
      overrides[newId] = entry;
      liveAudio[newId] = entry;
    }

    // 2. Inherit gainDb / muted / assetId for overwrite / insert split remainders.
    if (pasteOp.mode == 'overwrite' || pasteOp.mode == 'insert') {
      final remainderIds = [
        for (final id in afterClips.keys)
          if (!beforeClips.containsKey(id) && !pastedNewIds.contains(id)) id,
      ];
      for (final remId in remainderIds) {
        final remEntry = afterClips[remId]!;
        final remStart = _clipQ(remEntry.clip, 'timelineRange', 'start');
        final remDur = _clipQ(remEntry.clip, 'timelineRange', 'duration');
        final remEnd = remStart + remDur;
        final remSrcStart = _clipQ(remEntry.clip, 'sourceRange', 'start');
        final remRate = _clipRate(remEntry.clip);
        final remSourceJson = jsonEncode(remEntry.clip['source']);

        final matches = <String>[];
        for (final b in beforeClips.entries) {
          if (b.value.trackId != remEntry.trackId) continue;
          if (jsonEncode(b.value.clip['source']) != remSourceJson) continue;
          final parentRate = _clipRate(b.value.clip);
          if (parentRate != remRate) continue;
          final parentStart = _clipQ(b.value.clip, 'timelineRange', 'start');
          final parentDur = _clipQ(b.value.clip, 'timelineRange', 'duration');
          final parentEnd = parentStart + parentDur;
          final parentSrcStart = _clipQ(b.value.clip, 'sourceRange', 'start');

          if (pasteOp.mode == 'overwrite') {
            if (parentStart <= remStart && remEnd <= parentEnd) {
              final offset = remStart - parentStart;
              final expectedSrcStart = parentSrcStart + (parentRate * offset);
              if (expectedSrcStart == remSrcStart) {
                matches.add(b.key);
              }
            }
          } else {
            // insert mode: parent strictly straddles earliestIncomingStart
            final cutAt = earliestIncomingStart ?? pasteOp.at;
            if (parentStart < cutAt && cutAt < parentEnd && remStart >= cutAt) {
              final offset = cutAt - parentStart;
              final expectedSrcStart = parentSrcStart + (parentRate * offset);
              if (expectedSrcStart == remSrcStart) {
                matches.add(b.key);
              }
            }
          }
        }
        if (matches.length != 1) {
          throw const StudioException(
            'PASTE_REMAINDER_MAPPING_FAILED',
            'remainder',
          );
        }
        final parentId = matches.single;
        final parentAudio = liveAudio[parentId];
        if (parentAudio != null) {
          overrides[remId] = parentAudio;
          liveAudio[remId] = parentAudio;
        }
      }
    }
  }

  InspectorEditOutcome _runInspectorEdit(
    doc.EditOperation op,
    String okMessage,
    String Function(String) refusalText,
    String idPrefix,
  ) {
    final before = nleDocument;
    try {
      final pasteOps = _collectPasteOps(op);
      if (pasteOps.isEmpty) {
        final after = doc.applyEdit(
          before,
          op,
          nextVersion: (id) => _nextVersionFor(before, id),
          newId: () =>
              '$idPrefix-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}',
        );
        if (after.canonicalJson == before.canonicalJson) {
          status(_a54('k078', [(okMessage).toString()]));
          return InspectorEditOutcome.ok(_a54('k078', [(okMessage).toString()]));
        }
        _publish(
          after,
          _a54('k079', [(okMessage).toString()]),
          operation: ProfessionalNleAdapterI18n.operationName(op),
          baselineDocument: before,
        );
        return InspectorEditOutcome.ok(_a54('k079', [(okMessage).toString()]));
      }

      // Step 4B: PasteClips (single or inside CompoundEditOperation)
      final clipSnap = session.clipboard;
      if (clipSnap == null || clipSnap.draftId != session.boundDraftId) {
        throw const StudioException('CLIPBOARD_EMPTY', 'clipboard');
      }
      final snapPayloadJson = jsonEncode(clipSnap.payload.toJson());
      for (final pasteOp in pasteOps) {
        if (pasteOp.payload.hash != clipSnap.payload.hash ||
            jsonEncode(pasteOp.payload.toJson()) != snapPayloadJson) {
          throw const StudioException('CLIPBOARD_STALE', 'payload');
        }
        for (final srcId in pasteOp.payload.clipIds) {
          if (!clipSnap.clipAudioBySourceId.containsKey(srcId)) {
            throw const StudioException('CLIPBOARD_STALE', 'clipAudioBySourceId');
          }
        }
      }

      final allocatedIds = <String>[];
      final after = doc.applyEdit(
        before,
        op,
        nextVersion: (id) => _nextVersionFor(before, id),
        newId: () {
          final id =
              '$idPrefix-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}';
          allocatedIds.add(id);
          return id;
        },
      );
      if (after.canonicalJson == before.canonicalJson) {
        status(_a54('k078', [(okMessage).toString()]));
        return InspectorEditOutcome.ok(_a54('k078', [(okMessage).toString()]));
      }

      final liveAudio = <String, ({double gainDb, bool muted, String? assetId})>{
        for (final c in session.clips)
          c.id: (gainDb: c.gainDb, muted: c.muted, assetId: c.assetId),
      };
      final overrides =
          <String, ({double gainDb, bool muted, String? assetId})>{};

      if (op is doc.PasteClips) {
        _resolveSinglePasteOverrides(
          stepBefore: before,
          stepAfter: after,
          pasteOp: op,
          stepAllocatedIds: allocatedIds,
          clipSnap: clipSnap,
          liveAudio: liveAudio,
          overrides: overrides,
        );
      } else if (op is doc.CompoundEditOperation) {
        var replayDoc = before;
        var replayCursor = 0;
        for (final child in op.operations) {
          final startIdx = replayCursor;
          final childBefore = replayDoc;
          replayDoc = doc.applyEdit(
            childBefore,
            child,
            nextVersion: (id) => _nextVersionFor(childBefore, id),
            newId: () {
              if (replayCursor >= allocatedIds.length) {
                throw const StudioException(
                  'PASTE_REPLAY_MISMATCH',
                  'allocatedIds',
                );
              }
              return allocatedIds[replayCursor++];
            },
          );
          if (child is doc.PasteClips) {
            _resolveSinglePasteOverrides(
              stepBefore: childBefore,
              stepAfter: replayDoc,
              pasteOp: child,
              stepAllocatedIds: allocatedIds.sublist(startIdx, replayCursor),
              clipSnap: clipSnap,
              liveAudio: liveAudio,
              overrides: overrides,
            );
          }
        }
        if (replayDoc.canonicalJson != after.canonicalJson) {
          throw const StudioException('PASTE_REPLAY_MISMATCH', 'document');
        }
      }

      _publish(
        after,
        _a54('k079', [(okMessage).toString()]),
        operation: ProfessionalNleAdapterI18n.operationName(op),
        newClipOverrides: overrides,
        baselineDocument: before,
      );
      return InspectorEditOutcome.ok(_a54('k079', [(okMessage).toString()]));
    } on StudioException catch (e) {
      final detail = e.path.isEmpty ? e.code : '${e.code} (${e.path})';
      final message = _a54('k082', [(refusalText(e.code)).toString(), (detail).toString()]);
      status(message);
      return InspectorEditOutcome.refused(e.code, message, e.path);
    } catch (e) {
      final message = _a54('k115', [(e).toString()]);
      status(message);
      return InspectorEditOutcome.refused('EDIT_FAILED', message);
    }
  }

  /// Sequence file LUT effect currently written in nleDocument, if any.
  Map<String, dynamic>? get sequenceFileLutEffect {
    final json = nleDocument.toJson();
    final seqId = (json['sequences'] as List).first['id'];
    for (final e in json['effects'] as List? ?? const []) {
      final m = e as Map;
      if (m['enabled'] == false) continue;
      final type = m['type'];
      if (type is! String || !doc.isS2FileLutEffectType(type)) continue;
      final owner = m['owner'];
      if (owner is Map && owner['kind'] == 'sequence' && owner['id'] == seqId) {
        return Map<String, dynamic>.from(m);
      }
    }
    return null;
  }

  /// True when any first-sequence video track is locked (SetFileLut refuses).
  bool get sequenceFileLutLocked {
    final seq = nleDocument.toJson()['sequences'][0] as Map;
    return (seq['tracks'] as List).any(
      (t) => (t as Map)['kind'] == 'video' && t['locked'] == true,
    );
  }

  InspectorEditOutcome applyInspectorSequenceFileLut(String cubeText) =>
      _runInspectorEdit(
        doc.SetFileLut(cubeText),
        _a54('k116'),
        _lutRefusalText,
        'pro-filelut',
      );

  InspectorEditOutcome removeInspectorSequenceFileLut() => _runInspectorEdit(
    const doc.RemoveFileLut(),
    _a54('k117'),
    _lutRefusalText,
    'pro-filelut',
  );

  /// Push transition effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? pushTransitionForLeftClip(String leftClipId) {
    for (final e in doc.pushTransitionEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  /// Right neighbour: same track, source clip starting exactly at left end.
  String? pushRightNeighbourId(String leftClipId) {
    final json = nleDocument.toJson();
    final seq = json['sequences'][0] as Map;
    for (final t in seq['tracks'] as List) {
      final items = (t as Map)['items'] as List;
      final left = items.where((c) => (c as Map)['id'] == leftClipId).toList();
      if (left.isEmpty) continue;
      final l = left.single as Map;
      final cut =
          doc.Q.fromJson(Map<String, dynamic>.from(l['timelineRange']['start'])) +
          doc.Q.fromJson(
            Map<String, dynamic>.from(l['timelineRange']['duration']),
          );
      final right = items
          .where(
            (c) =>
                (c as Map)['source'] != null &&
                doc.Q.fromJson(
                      Map<String, dynamic>.from(c['timelineRange']['start']),
                    ) ==
                    cut,
          )
          .toList();
      return right.length == 1 ? (right.single as Map)['id'] as String : null;
    }
    return null;
  }

  doc.FrameRate get sequenceFrameRateQ {
    final fr = (nleDocument.toJson()['sequences'][0] as Map)['frameRate'];
    return doc.FrameRate(fr['n'] as int, fr['d'] as int);
  }

  InspectorEditOutcome applyInspectorPushTransition(
    String leftClipId, {
    required String direction,
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message = _a54('k082', [_pushRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetPushTransition(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        direction: direction,
      ),
      _a54('k119', [(direction).toString()]),
      _pushRefusalText,
      'pro-push',
    );
  }

  InspectorEditOutcome removeInspectorPushTransition(String leftClipId) {
    final existing = pushTransitionForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_pushRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemovePushTransition(existing['id'] as String),
      _a54('k120'),
      _pushRefusalText,
      'pro-push',
    );
  }

  /// Slide transition effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? slideTransitionForLeftClip(String leftClipId) {
    for (final e in doc.slideTransitionEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorSlideTransition(
    String leftClipId, {
    String direction = doc.slideTransitionDefaultDirection,
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message = _a54('k082', [_slideRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetSlideTransition(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        direction: direction,
      ),
      _a54('k121', [(direction).toString()]),
      _slideRefusalText,
      'pro-slide',
    );
  }

  InspectorEditOutcome removeInspectorSlideTransition(String leftClipId) {
    final existing = slideTransitionForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_slideRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveSlideTransition(existing['id'] as String),
      _a54('k122'),
      _slideRefusalText,
      'pro-slide',
    );
  }

  /// Wipe transition effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? wipeTransitionForLeftClip(String leftClipId) {
    for (final e in doc.wipeTransitionEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorWipeTransition(
    String leftClipId, {
    String direction = doc.wipeTransitionDefaultDirection,
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message = _a54('k082', [_wipeRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetWipeTransition(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        direction: direction,
      ),
      _a54('k123', [(direction).toString()]),
      _wipeRefusalText,
      'pro-wipe',
    );
  }

  InspectorEditOutcome removeInspectorWipeTransition(String leftClipId) {
    final existing = wipeTransitionForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_wipeRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveWipeTransition(existing['id'] as String),
      _a54('k124'),
      _wipeRefusalText,
      'pro-wipe',
    );
  }

  /// Dip-to-color transition effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? dipToColorTransitionForLeftClip(String leftClipId) {
    for (final e in doc.dipToColorTransitionEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorDipToColorTransition(
    String leftClipId, {
    List<int> colorRgb = doc.dipToColorDefaultRgb,
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final List<int> validatedRgb;
    try {
      validatedRgb = doc.requireValidDipToColorRgb(colorRgb);
    } on StudioException catch (e) {
      final message = _a54('k082', [(_dipToColorRefusalText(e.code)).toString(), (e.code).toString()]);
      status(message);
      return InspectorEditOutcome.refused(e.code, message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message = _a54('k082', [_dipToColorRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetDipToColorTransition(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        colorRgb: validatedRgb,
      ),
      _a54('k125', [validatedRgb.join(', ')]),
      _dipToColorRefusalText,
      'pro-dip',
    );
  }

  InspectorEditOutcome removeInspectorDipToColorTransition(String leftClipId) {
    final existing = dipToColorTransitionForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_dipToColorRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveDipToColorTransition(existing['id'] as String),
      _a54('k126'),
      _dipToColorRefusalText,
      'pro-dip',
    );
  }

  /// Iris wipe transition effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? irisWipeTransitionForLeftClip(String leftClipId) {
    for (final e in doc.irisWipeTransitionEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorIrisWipeTransition(
    String leftClipId, {
    String mode = doc.irisWipeTransitionDefaultMode,
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final String validatedMode;
    try {
      validatedMode = doc.requireValidIrisWipeMode(mode);
    } on StudioException catch (e) {
      final message = _a54('k082', [(_irisWipeRefusalText(e.code)).toString(), (e.code).toString()]);
      status(message);
      return InspectorEditOutcome.refused(e.code, message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message = _a54('k082', [_irisWipeRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetIrisWipeTransition(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        mode: validatedMode,
      ),
      _a54('k127', [(validatedMode).toString()]),
      _irisWipeRefusalText,
      'pro-iris',
    );
  }

  InspectorEditOutcome removeInspectorIrisWipeTransition(String leftClipId) {
    final existing = irisWipeTransitionForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_irisWipeRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveIrisWipeTransition(existing['id'] as String),
      _a54('k128'),
      _irisWipeRefusalText,
      'pro-iris',
    );
  }

  /// Dissolve transition on the cut after [leftClipId], if any.
  Map<String, dynamic>? dissolveForLeftClip(String leftClipId) {
    final list = nleDocument.toJson()['transitions'] as List? ?? const [];
    for (final raw in list) {
      final t = raw as Map;
      if (t['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(t);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorDissolve(
    String leftClipId, {
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message =
          _a54('k082', [_irisWipeRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetDissolve(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
      ),
      _a54('k129'),
      _dissolveRefusalText,
      'pro-dissolve',
    );
  }

  InspectorEditOutcome removeInspectorDissolve(String leftClipId) {
    final existing = dissolveForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_dissolveRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveDissolve(existing['id'] as String),
      _a54('k130'),
      _dissolveRefusalText,
      'pro-dissolve',
    );
  }

  /// Luma wipe effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? lumaWipeForLeftClip(String leftClipId) {
    for (final e in doc.lumaWipeEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorLumaWipe(
    String leftClipId, {
    required int beforeFrames,
    required int afterFrames,
    double softness = 0.25,
    bool invert = false,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message =
          _a54('k082', [_irisWipeRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetLumaWipe(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        softness: softness,
        invert: invert,
      ),
      _a54('k131'),
      _irisWipeRefusalText,
      'pro-luma',
    );
  }

  InspectorEditOutcome removeInspectorLumaWipe(String leftClipId) {
    final existing = lumaWipeForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_irisWipeRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveLumaWipe(existing['id'] as String),
      _a54('k132'),
      _irisWipeRefusalText,
      'pro-luma',
    );
  }

  /// Clock wipe transition effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? clockWipeTransitionForLeftClip(String leftClipId) {
    for (final e in doc.clockWipeTransitionEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorClockWipeTransition(
    String leftClipId, {
    String direction = doc.clockWipeTransitionDefaultDirection,
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final String validatedDirection;
    try {
      validatedDirection = doc.requireValidClockWipeDirection(direction);
    } on StudioException catch (e) {
      final message = _a54('k082', [(_irisWipeRefusalText(e.code)).toString(), (e.code).toString()]);
      status(message);
      return InspectorEditOutcome.refused(e.code, message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message =
          _a54('k082', [_irisWipeRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetClockWipeTransition(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        direction: validatedDirection,
      ),
      _a54('k133', [(validatedDirection).toString()]),
      _irisWipeRefusalText,
      'pro-clock',
    );
  }

  InspectorEditOutcome removeInspectorClockWipeTransition(String leftClipId) {
    final existing = clockWipeTransitionForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_irisWipeRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveClockWipeTransition(existing['id'] as String),
      _a54('k134'),
      _irisWipeRefusalText,
      'pro-clock',
    );
  }

  /// Zoom transition effect on the cut after [leftClipId], if any.
  Map<String, dynamic>? zoomTransitionForLeftClip(String leftClipId) {
    for (final e in doc.zoomTransitionEffects(nleDocument.toJson())) {
      if ((e['parameters'] as Map)['leftClipId'] == leftClipId) {
        return Map<String, dynamic>.from(e);
      }
    }
    return null;
  }

  InspectorEditOutcome applyInspectorZoomTransition(
    String leftClipId, {
    String mode = doc.zoomTransitionDefaultMode,
    required int beforeFrames,
    required int afterFrames,
  }) {
    if (beforeFrames < 0 ||
        afterFrames < 0 ||
        beforeFrames + afterFrames <= 0) {
      final message = _a54('k118');
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_RANGE', message);
    }
    final String validatedMode;
    try {
      validatedMode = doc.requireValidZoomMode(mode);
    } on StudioException catch (e) {
      final message = _a54('k082', [(_irisWipeRefusalText(e.code)).toString(), (e.code).toString()]);
      status(message);
      return InspectorEditOutcome.refused(e.code, message);
    }
    final right = pushRightNeighbourId(leftClipId);
    if (right == null) {
      final message =
          _a54('k082', [_irisWipeRefusalText('TRANSITION_NOT_ADJACENT'), 'TRANSITION_NOT_ADJACENT']);
      status(message);
      return InspectorEditOutcome.refused('TRANSITION_NOT_ADJACENT', message);
    }
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetZoomTransition(
        leftClipId,
        right,
        fps.frameTime(BigInt.from(beforeFrames)),
        fps.frameTime(BigInt.from(afterFrames)),
        mode: validatedMode,
      ),
      _a54('k135', [(validatedMode).toString()]),
      _irisWipeRefusalText,
      'pro-zoom',
    );
  }

  InspectorEditOutcome removeInspectorZoomTransition(String leftClipId) {
    final existing = zoomTransitionForLeftClip(leftClipId);
    if (existing == null) {
      final message = _a54('k082', [_irisWipeRefusalText('NOT_FOUND'), 'NOT_FOUND']);
      status(message);
      return InspectorEditOutcome.refused('NOT_FOUND', message);
    }
    return _runInspectorEdit(
      doc.RemoveZoomTransition(existing['id'] as String),
      _a54('k136'),
      _irisWipeRefusalText,
      'pro-zoom',
    );
  }

  String _touchTrimRefusalText(String code) => switch (code) {
    'SPEED_CURVE_EDIT_REQUIRES_CONSTANT_RATE' => _a54('k137'),
    'TRACK_LOCKED' => _a54('k138'),
    'FIELD_LOCKED' => _a54('k139'),
    'NOT_ADJACENT' => _a54('k140'),
    _ => _a54('k141'),
  };

  /// Commit a single validated touch-trim [EditOperation] (SlipClip / RollCut /
  /// SlideClip) into nleDocument with undo support and honest refusal codes.
  InspectorEditOutcome applyTouchTrimOperation(doc.EditOperation op) {
    final label = switch (op) {
      doc.SlipClip() => _a54('k142'),
      doc.RollCut() => _a54('k143'),
      doc.SlideClip() => _a54('k144'),
      _ => _a54('k145'),
    };
    return _runInspectorEdit(
      op,
      label,
      _touchTrimRefusalText,
      'pro-trim',
    );
  }

  String _basicColorMixRefusalText(String code) => switch (code) {
    'FIELD_LOCKED' => _a54('k146'),
    'CLIP_NOT_FOUND' => _a54('k147'),
    'CROP_RANGE' => _a54('k148'),
    'COLOR_BASIC_RANGE' => _a54('k149'),
    'TRANSFORM_SCALE_RANGE' || 'TRANSFORM_ANCHOR_RANGE' || 'TRANSFORM_CPU_PROFILE_RANGE' =>
      _a54('k150'),
    'KEYFRAME_NOT_FOUND' => _a54('k151'),
    'KEYFRAME_NOT_ON_FRAME' => _a54('k152'),
    _ => _a54('k153'),
  };

  InspectorEditOutcome applyInspectorClipTransform(
    String clipId, {
    required double translateX,
    required double translateY,
    required double scaleX,
    required double scaleY,
    required double rotationDeg,
  }) {
    try {
      final op = doc.SetClipTransform(clipId, {
        'translateX': translateX,
        'translateY': translateY,
        'scaleX': scaleX,
        'scaleY': scaleY,
        'rotationDeg': rotationDeg,
        'anchorX': 0.5,
        'anchorY': 0.5,
      });
      return _runInspectorEdit(
        op,
        _a54('k154'),
        _basicColorMixRefusalText,
        'pro-tf',
      );
    } on StudioException catch (e) {
      final msg = _a54('k082', [(_basicColorMixRefusalText(e.code)).toString(), (e.code).toString()]);
      status(msg);
      return InspectorEditOutcome.refused(e.code, msg);
    }
  }

  /// Picture crop only (SetClipCrop); never exposes closed ExplicitSourceCaptionCrop.
  InspectorEditOutcome applyInspectorClipCrop(
    String clipId, {
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) {
    try {
      final op = doc.SetClipCrop(clipId, {
        'left': left,
        'top': top,
        'right': right,
        'bottom': bottom,
      });
      return _runInspectorEdit(
        op,
        _a54('k155'),
        _basicColorMixRefusalText,
        'pro-crop',
      );
    } on StudioException catch (e) {
      final msg = _a54('k082', [(_basicColorMixRefusalText(e.code)).toString(), (e.code).toString()]);
      status(msg);
      return InspectorEditOutcome.refused(e.code, msg);
    }
  }

  InspectorEditOutcome applyInspectorOpacityKeyframe(
    String clipId, {
    required int frameIndex,
    required double opacity,
  }) {
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.SetOpacityKeyframe(
        clipId,
        fps.frameTime(BigInt.from(frameIndex)),
        opacity,
      ),
      _a54('k156', [(frameIndex).toString()]),
      _basicColorMixRefusalText,
      'pro-opkf',
    );
  }

  InspectorEditOutcome removeInspectorOpacityKeyframe(
    String clipId, {
    required int frameIndex,
  }) {
    final fps = sequenceFrameRateQ;
    return _runInspectorEdit(
      doc.RemoveOpacityKeyframe(
        clipId,
        fps.frameTime(BigInt.from(frameIndex)),
      ),
      _a54('k157', [(frameIndex).toString()]),
      _basicColorMixRefusalText,
      'pro-opkf',
    );
  }

  InspectorEditOutcome applyInspectorClipColorBasic(
    String clipId, {
    required double exposureStops,
    required double contrast,
    required double saturation,
  }) {
    try {
      final op = doc.SetClipColorBasic(clipId, {
        'exposureStops': exposureStops,
        'contrast': contrast,
        'saturation': saturation,
      });
      return _runInspectorEdit(
        op,
        _a54('k158'),
        _basicColorMixRefusalText,
        'pro-color',
      );
    } on StudioException catch (e) {
      final msg = _a54('k082', [(_basicColorMixRefusalText(e.code)).toString(), (e.code).toString()]);
      status(msg);
      return InspectorEditOutcome.refused(e.code, msg);
    }
  }

  InspectorEditOutcome applyInspectorMasterAudio({
    required double gainDb,
    double pan = 0.0,
    required bool muted,
    bool solo = false,
  }) => _runInspectorEdit(
    doc.SetMasterAudio(
      gainDb: gainDb,
      pan: pan,
      muted: muted,
      solo: solo,
    ),
    _a54('k159'),
    _basicColorMixRefusalText,
    'pro-master',
  );

  String _projectLifecycleRefusalText(String code) => switch (code) {
    'FIELD_LOCKED' => _a54('k160'),
    'REF_NOT_FOUND' => _a54('k161'),
    'PROXY_ADOPTION_CONFLICT' => _a54('k162'),
    'SCHEMA_INVALID' => _a54('k163'),
    _ => _a54('k164'),
  };

  /// Commit `RenameProject` into `nleDocument` with undo/redo support.
  InspectorEditOutcome renameProject(String title) {
    final normalized = title.trim();
    if (normalized.isEmpty) {
      final message = _a54('k165');
      status(message);
      return InspectorEditOutcome.refused('INVALID_TITLE', message);
    }
    return _runInspectorEdit(
      doc.RenameProject(normalized),
      _a54('k166', [(normalized).toString()]),
      _projectLifecycleRefusalText,
      'pro-rename',
    );
  }

  /// Commit `AppendVideoAsset` into `nleDocument` with undo/redo support.
  InspectorEditOutcome appendVideoAsset({
    required Map<String, dynamic> asset,
    required Map<String, dynamic> blob,
    required Map<String, dynamic> rights,
    required String clipId,
    bool matchEmptySequence = false,
  }) {
    return _runInspectorEdit(
      doc.AppendVideoAsset(
        asset: asset,
        blob: blob,
        rights: rights,
        clipId: clipId,
        matchEmptySequence: matchEmptySequence,
      ),
      _a54('k167'),
      _projectLifecycleRefusalText,
      'pro-asset',
    );
  }

  /// Commit `AttachPreviewProxies` into `nleDocument` with undo/redo support.
  InspectorEditOutcome attachPreviewProxies(
    List<Map<String, dynamic>> resources,
  ) {
    return _runInspectorEdit(
      doc.AttachPreviewProxies(resources),
      _a54('k168'),
      _projectLifecycleRefusalText,
      'pro-proxy-attach',
    );
  }

  /// Commit `DiscardPreviewProxies` into `nleDocument` with undo/redo support.
  InspectorEditOutcome discardPreviewProxies(String assetId) {
    return _runInspectorEdit(
      doc.DiscardPreviewProxies(assetId),
      _a54('k169'),
      _projectLifecycleRefusalText,
      'pro-proxy-discard',
    );
  }

  static String _explicitSourceCropCodelessMessage(
    doc.ExplicitSourceCaptionCropRefusal refusal,
  ) => switch (refusal) {
    doc.ExplicitSourceCaptionCropRefusal.notConfirmed =>
      _a54('k170'),
    doc.ExplicitSourceCaptionCropRefusal.notSourceAnchored =>
      _a54('k171'),
    doc.ExplicitSourceCaptionCropRefusal.noSourceIntersection =>
      _a54('k172'),
  };

  static String _explicitSourceCropCodedMessage(String code) => switch (code) {
    'REF_NOT_FOUND' => _a54('k173'),
    'TIME_MAP_MISMATCH' =>
      _a54('k174'),
    doc.speedCurveEditRequiresConstantRate =>
      _a54('k175'),
    'INVALID_TIME_RANGE' => _a54('k176'),
    'FIELD_LOCKED' => _a54('k177'),
    'DUPLICATE_ID' => _a54('k178'),
    _ => _a54('k179', [(code).toString()]),
  };


  /// Crop preview/execution must see a stored non-linear host timeMap.
  /// [nleDocument] still rewrites timeMap to linear for every other edit,
  /// because [_publish] reads `timeMap.rate`, which piecewise maps do not have.
  doc.ProjectDocument _documentForExplicitSourceCaptionCrop() {
    final current = nleDocument;
    final stored = data['nleDocument'];
    if (stored is! Map) return current;
    final storedMaps = <Object?, Map>{};
    final storedSeqs = stored['sequences'];
    if (storedSeqs is! List) return current;
    for (final seq in storedSeqs) {
      if (seq is! Map) continue;
      final tracks = seq['tracks'];
      if (tracks is! List) continue;
      for (final track in tracks) {
        if (track is! Map) continue;
        final items = track['items'];
        if (items is! List) continue;
        for (final item in items) {
          if (item is! Map) continue;
          final tm = item['timeMap'];
          if (tm is Map && tm['kind'] != 'linear') {
            storedMaps[item['id']] = Map<String, dynamic>.from(tm);
          }
        }
      }
    }
    if (storedMaps.isEmpty) return current;
    final json = current.toJson();
    final seqs = json['sequences'];
    if (seqs is List) {
      for (final seq in seqs) {
        if (seq is! Map) continue;
        final tracks = seq['tracks'];
        if (tracks is! List) continue;
        for (final track in tracks) {
          if (track is! Map) continue;
          final items = track['items'];
          if (items is! List) continue;
          for (final item in items) {
            if (item is! Map) continue;
            final storedMap = storedMaps[item['id']];
            if (storedMap != null) {
              item['timeMap'] = Map<String, dynamic>.from(storedMap);
            }
          }
        }
      }
    }
    return doc.ProjectDocument.fromJson(json);
  }

  /// Read-only confirmation preview for explicit source-anchored caption crop.
  /// Never mutates [nleDocument] or undo history.
  ExplicitSourceCaptionCropPreview previewExplicitSourceCaptionCrop({
    required String captionId,
    required doc.Q removeStart,
    required doc.Q removeDuration,
  }) => buildExplicitSourceCaptionCropPreview(
    _documentForExplicitSourceCaptionCrop(),
    captionId: captionId,
    removeStart: removeStart,
    removeDuration: removeDuration,
  );

  /// Explicit source-interval crop for one source-anchored caption.
  ///
  /// Does not route through [_runInspectorEdit], so codeless refusals
  /// (`notConfirmed`, `notSourceAnchored`, `noSourceIntersection`) return
  /// `ok: false` with `errorCode: null` instead of being misreported as no-op ok.
  ({
    bool ok,
    String message,
    String? errorCode,
    doc.ExplicitSourceCaptionCropRefusal? refusal,
    doc.ExplicitSourceCaptionCropShape? shape,
    String? rightCaptionId,
  })
  explicitSourceCaptionCrop({
    required String captionId,
    required doc.Q removeStart,
    required doc.Q removeDuration,
    required bool confirmed,
    String idPrefix = 'pro-src-crop',
    String Function()? newId,
  }) {
    final before = _documentForExplicitSourceCaptionCrop();
    final allocateId =
        newId ??
        () =>
            '$idPrefix-${DateTime.now().microsecondsSinceEpoch}-${_allocation++}';
    try {
      final result = doc.applyExplicitSourceCaptionCrop(
        before,
        captionId: captionId,
        removeStart: removeStart,
        removeDuration: removeDuration,
        confirmed: confirmed,
        newId: allocateId,
      );
      if (!result.applied) {
        final refusal = result.refusal!;
        final msg = _explicitSourceCropCodelessMessage(refusal);
        status(msg);
        return (
          ok: false,
          message: msg,
          errorCode: null,
          refusal: refusal,
          shape: null,
          rightCaptionId: null,
        );
      }

      final rightId = result.rightCaptionId;
      // Mirror edit_algebra.dart:2639-2655 version allocation directly on
      // result.document so documents carrying studio.caption_words.v1 also
      // succeed without hitting local_admission's extension allowlist.
      final afterJson = result.document.toJson();
      final prevCaptions = <Object?, Map>{
        for (final c in before.toJson()['captions'] as List)
          (c as Map)['id']: c,
      };
      for (final c in (afterJson['captions'] as List).cast<Map>()) {
        final prev = prevCaptions[c['id']];
        final left = prev == null
            ? null
            : (Map<String, dynamic>.from(prev)..remove('version'));
        final right = Map<String, dynamic>.from(c)..remove('version');
        if (left == null || doc.contentHash(left) != doc.contentHash(right)) {
          c['version'] = _nextVersionFor(before, c['id'] as String);
        }
      }
      for (final seq in (afterJson['sequences'] as List).cast<Map>()) {
        seq['version'] = _nextVersionFor(before, seq['id'] as String);
      }
      final after = doc.ProjectDocument.fromJson(afterJson);

      final okMsg = switch (result.shape) {
        doc.ExplicitSourceCaptionCropShape.trimmedStart =>
          _a54('k180'),
        doc.ExplicitSourceCaptionCropShape.trimmedEnd =>
          _a54('k181'),
        doc.ExplicitSourceCaptionCropShape.split =>
          _a54('k182', [(rightId).toString()]),
        doc.ExplicitSourceCaptionCropShape.croppedEmpty =>
          _a54('k183'),
        null => _a54('k184'),
      };

      _publish(
        after,
        okMsg,
        operation: 'ExplicitSourceCaptionCrop',
        baselineDocument: before,
      );
      syncExportCaptionsHaveMotion();

      return (
        ok: true,
        message: okMsg,
        errorCode: null,
        refusal: null,
        shape: result.shape,
        rightCaptionId: rightId,
      );
    } on StudioException catch (e) {
      final msg = _explicitSourceCropCodedMessage(e.code);
      status(msg);
      return (
        ok: false,
        message: msg,
        errorCode: e.code,
        refusal: null,
        shape: null,
        rightCaptionId: null,
      );
    }
  }
}
