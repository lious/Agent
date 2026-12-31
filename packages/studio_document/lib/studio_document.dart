export 'project_asset_resolver.dart';
export 'timeline_snap.dart';
export 'effect_registry.dart';
export 'definition_fingerprint.dart';
export 'resource_closure.dart';
export 'preview_proxy.dart';
export 'timeline_graph.dart';

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'time.dart';
import 'src/document_internal.dart';
import 'validator.dart';
export 'time.dart';
export 'retime.dart';
export 'keyframe_proposal.dart';
export 'nest.dart';
export 'open_nested.dart';
export 'caption.dart';
export 'caption_delivery_frame.dart';
export 'caption_motion.dart';
export 'caption_motion_ass.dart';
export 'caption_sidecar_diagnostics.dart';
export 'caption_sidecar_preflight.dart';
export 'caption_sidecar_import_diagnostics.dart';
export 'caption_sidecar_import_merge.dart';
export 'caption_sidecar_bundle.dart';
export 'caption_overlap_conflict_audit.dart';
export 'caption_style_subset_audit.dart';
export 'caption_fps_quantization_audit.dart';
export 'caption_export_readiness_gate.dart';
export 'caption_sidecar_delivery_manifest.dart';
export 'caption_sidecar_delivery_package.dart';
export 'caption_sidecar_delivery_envelope.dart';
export 'caption_sidecar_delivery_diff.dart';
export 'caption_sidecar_delivery_release_gate.dart';
export 'caption_asr_field_merge_planner.dart';
export 'caption_sidecar_roundtrip_audit.dart';
export 'caption_bilingual_sidecar_audit.dart';
export 'caption_program_frame_draw.dart';
export 'caption_s1_compose.dart';
export 'explicit_source_caption_crop.dart';
export 'dynamic_captions.dart';
export 'bilingual_subtitles.dart';
export 'dynamic_caption_formats.dart';
export 'text_based_edit.dart';
export 'src/caption_post_processor.dart';
export 'src/caption_translator.dart';
export 'src/caption_qa_engine.dart';
export 'src/caption_asr_reapply.dart';
export 'src/compound_clip.dart';
export 'src/recovery/recovery.dart';
export 'src/review/review.dart';
export 'src/localization/localization.dart';
export 'src/brand_kit/brand_kit.dart';
export 'src/asset_catalog/asset_catalog.dart';
export 'src/publish_metadata/publish_metadata.dart';
export 'src/proxy_cache/proxy_cache.dart';
export 'src/timeline_health/timeline_health.dart';
export 'src/review_comments/review_comments.dart';
export 'src/chapter_suggest/chapter_suggest.dart';
export 'marker.dart';
export 'marker_sidecar.dart';
export 'audio_bus.dart';
export 'audio_mix_recipe.dart';
export 'image_asset_export.dart';
export 'program_audio_contributions.dart';
export 'product_shell_program_audio.dart';
export 'clip_gain.dart';
export 'program_compositor_contract.dart';
export 'program_frame_pixels.dart';
export 's1_program_compositor.dart';
export 's2_program_effects.dart';
export 's2_file_lut.dart';
export 's5_program_scope.dart';
export 's5_video_track_stack.dart';
export 's5_multitrack_admission.dart';
export 's5_upper_dissolve_layer.dart';
export 's5_upper_wipe_layer.dart';
export 's5_upper_push_layer.dart';
export 's5_upper_slide_layer.dart';
export 's5_upper_dip_to_color_layer.dart';
export 's5_upper_iris_wipe_layer.dart';
export 's5_upper_clock_wipe_layer.dart';
export 's5_upper_luma_wipe_layer.dart';
export 's5_upper_zoom_layer.dart';
export 'visual_track_visibility.dart';
export 'delivery_frame_compare.dart';
export 's1_offline_program_frame_export.dart';
export 'export_timeline_clone.dart';
export 'validator.dart';
export 'strict_json.dart';
export 'edit_algebra.dart';
export 'panel_preview_session.dart';
export 'field_invert.dart';
export 'local_admission.dart';
export 'restore_version.dart';
export 'luma_wipe.dart';
export 'push_transition.dart';
export 'slide_transition.dart';
export 'wipe_transition.dart';
export 'dip_to_color_transition.dart';
export 'iris_wipe_transition.dart';
export 'clock_wipe_transition.dart';
export 'zoom_transition.dart';
export 'transition_conflicts.dart';
export 'audio_equal_power_transition.dart';
export 'speed_curve.dart';
export 's5_clip_mask.dart';
export 's5_clip_mask_effects.dart';
export 's5_clip_mask_transform.dart';
export 's5_clip_mask_keyframes.dart';
export 's5_clip_mask_transform_effects.dart';
export 's5_still_image_alpha.dart';
export 's5_still_alpha_effects.dart';
export 's5_still_alpha_mask_effects.dart';
export 's5_still_alpha_mask_transform.dart';
export 's5_still_alpha_mask_transform_effects.dart';
export 'effect_availability_display.dart';
export 'speed_mapping_display.dart';
export 'track_edit_availability_display.dart';
export 'selection_drag_display.dart';
export 'trim_planner.dart';
export 'nest_render_projection.dart';

String contentHash(Object? value) =>
    'sha256:${sha256.convert(canonicalizeUtf8(value))}';

/// Validated immutable JSON value. Callers receive detached copies, never live state.
/// Validation is not full media/resource/capability admission (see ADR-0001).
final class ProjectDocument {
  ProjectDocument._(String canonical, Map<String, dynamic> decoded)
    : _canonical = canonical,
      _decoded = decoded {
    internalDecodedCache[this] = decoded;
  }

  ProjectDocument._withCachedFields(
    this._canonical,
    Map<String, dynamic> decoded,
    this._projectId,
    this._title,
    this._revision,
    this._namespace,
    this._hash,
  ) : _decoded = decoded {
    internalDecodedCache[this] = decoded;
  }

  ProjectDocument._deferred(Map<String, dynamic> decoded)
    : _canonical = null,
      _decoded = decoded {
    internalDecodedCache[this] = decoded;
    internalDeferredFlag[this] = true;
  }

  factory ProjectDocument.fromJson(Map<String, dynamic> value) {
    if (isInCompoundBatch) {
      if (consumeBatchOwnedMap(value)) {
        return ProjectDocument._deferred(value);
      }
      return ProjectDocument._deferred(deepCopyJsonMap(value));
    }
    var count = 0;
    void bounded(dynamic x, int depth) {
      if (depth > 64 || ++count > 1000000) {
        throw const StudioException('DOCUMENT_LIMIT');
      }
      if (x is Map) {
        for (final v in x.values) {
          bounded(v, depth + 1);
        }
      }
      if (x is List) {
        for (final v in x) {
          bounded(v, depth + 1);
        }
      }
    }

    bounded(value, 0);
    final canonical = canonicalize(value);
    const maxDocumentBytes = 32 * 1024 * 1024;
    if (canonical.length > maxDocumentBytes ||
        (canonical.length > maxDocumentBytes ~/ 3 &&
            utf8.encode(canonical).length > maxDocumentBytes)) {
      throw const StudioException('DOCUMENT_LIMIT');
    }
    final copy = jsonDecode(canonical) as Map<String, dynamic>;
    final issues = DocumentValidator().validate(copy);
    if (issues.isNotEmpty) {
      throw StudioException(issues.first.code, issues.first.path);
    }
    return ProjectDocument._(canonical, copy);
  }
  factory ProjectDocument.empty({
    required Namespace namespace,
    required String projectId,
    required String title,
  }) {
    requireId(projectId);
    final q0 = Q.of(0).toJson(), q1 = Q.of(1).toJson();
    return ProjectDocument.fromJson({
      'schemaVersion': '2.0.0',
      'minReaderVersion': '2.0.0',
      'projectId': projectId,
      'namespace': namespace.toJson(),
      'revision': '0',
      'title': title,
      'rootSequenceId': 'sequence-main',
      'sequences': [
        {
          'id': 'sequence-main',
          'name': 'Main',
          'version': '0',
          'canvas': {'width': 720, 'height': 1280, 'pixelAspect': q1},
          'frameRate': {'n': 30000, 'd': 1001},
          'sampleRate': 48000,
          'workingColor': 'linear-rec709',
          'outputColor': 'rec709',
          'backgroundRGBA': [0, 0, 0, 1],
          'duration': q0,
          'tracks': [],
          'markerIds': [],
          'masterBusId': 'bus-master',
        },
      ],
      'audioBuses': [
        {
          'id': 'bus-master',
          'name': 'Master',
          'inputBusIds': [],
          'gainDb': 0,
          'pan': 0,
          'effectIds': [],
          'muted': false,
          'solo': false,
          'outputBusId': null,
        },
      ],
      for (final name in [
        'assets',
        'blobs',
        'effects',
        'transitions',
        'captions',
        'markers',
        'rightsRecords',
        'linkGroups',
        'selectionGroups',
        'imageDocuments',
        'briefs',
        'scripts',
        'scenes',
        'characters',
        'shots',
        'generationRecords',
        'fontRefs',
        'modelRefs',
        'retainedSources',
      ])
        name: [],
      'defaultFontRef': null,
      'requiredFeatures': [],
      'extensions': {},
    });
  }

  String? _canonical;
  Map<String, dynamic>? _decoded;
  String? _projectId;
  String? _title;
  BigInt? _revision;
  Namespace? _namespace;
  String? _hash;

  Map<String, dynamic> get _root =>
      _decoded ??= jsonDecode(_canonical!) as Map<String, dynamic>;

  String get canonicalJson => _canonical ??= canonicalize(_root);

  Map<String, dynamic> toJson() => deepCopyJsonMap(_root);

  String get projectId => _projectId ??= _root['projectId'] as String;
  String get title => _title ??= _root['title'] as String;
  BigInt get revision =>
      _revision ??= BigInt.parse(_root['revision'] as String);
  Namespace get namespace {
    final cached = _namespace;
    if (cached != null) return cached;
    final n = _root['namespace'] as Map;
    return _namespace = Namespace(
      n['appId'] as String,
      n['tenantId'] as String,
      n['workspaceId'] as String,
    );
  }

  String get hash =>
      _hash ??= 'sha256:${sha256.convert(utf8.encode(canonicalJson))}';

  /// U8d: read-only structural comparison of `sequences` that is exactly
  /// equivalent to `contentHash(toJson()['sequences']) ==
  /// contentHash(other.toJson()['sequences'])`, without `toJson()` copies or
  /// canonical hashing. Never exposes the internal decoded tree.
  bool hasSameSequencesAs(ProjectDocument other) =>
      jsonValuesDeepEqual(_root['sequences'], other._root['sequences']);

  /// U8d: read-only `rootSequenceId` (equal to `toJson()['rootSequenceId']`).
  String get rootSequenceId => _root['rootSequenceId'] as String;

  /// U8d: read-only duration of `sequences[0]` (equal to
  /// `Q.fromJson(toJson()['sequences'][0]['duration'])`).
  Q get rootSequenceDuration => Q.fromJson(
    Map<String, dynamic>.from(
      (_root['sequences'] as List).first['duration'] as Map,
    ),
  );

  ProjectDocument withTitle(String title, BigInt revision) {
    if (revision.isNegative || revision > maxI64) {
      throw const StudioException('REVISION_OVERFLOW');
    }
    final canonical = _canonical;
    if (canonical != null &&
        internalDeferredFlag[this] != true &&
        !isInCompoundBatch &&
        title == this.title) {
      final oldRev = this.revision.toString();
      final newRev = revision.toString();
      if (oldRev == newRev) {
        final next = ProjectDocument._withCachedFields(
          canonical,
          Map<String, dynamic>.of(_root),
          _projectId,
          _title,
          revision,
          _namespace,
          _hash,
        );
        if (internalLocalWritableVerified[this] == true) {
          internalLocalWritableVerified[next] = true;
        }
        return next;
      }
      final nextCanonical = replaceTopLevelAsciiStringField(
        canonical,
        'revision',
        oldRev,
        newRev,
      );
      if (nextCanonical != null) {
        const maxDocumentBytes = 32 * 1024 * 1024;
        if (nextCanonical.length > maxDocumentBytes ||
            (nextCanonical.length > maxDocumentBytes ~/ 3 &&
                utf8.encode(nextCanonical).length > maxDocumentBytes)) {
          throw const StudioException('DOCUMENT_LIMIT');
        }
        final nextRoot = Map<String, dynamic>.of(_root)..['revision'] = newRev;
        final next = ProjectDocument._withCachedFields(
          nextCanonical,
          nextRoot,
          _projectId,
          _title,
          revision,
          _namespace,
          null,
        );
        if (internalLocalWritableVerified[this] == true) {
          internalLocalWritableVerified[next] = true;
        }
        return next;
      }
    }
    return ProjectDocument.fromJson(
      toJson()
        ..['title'] = title
        ..['revision'] = revision.toString(),
    );
  }

  /// Narrow write admission: only the empty project format produced by this release.
  /// This prevents incomplete media semantics from being mistaken for safe editing.
  void requireFoundationWritable() {
    final actual = toJson()..['revision'] = '0';
    final baseline = ProjectDocument.empty(
      namespace: namespace,
      projectId: projectId,
      title: title,
    ).toJson();
    if (canonicalize(actual) != canonicalize(baseline)) {
      throw const StudioException('FEATURE_NOT_IMPLEMENTED');
    }
  }
}

String rawBytesHash(List<int> bytes) => 'sha256:${sha256.convert(bytes)}';
