part of 'publish_metadata.dart';

/// Immutable character / tag limits for one publish platform.
final class PlatformMetadataSpec {
  PlatformMetadataSpec({
    required this.platformId,
    required this.displayName,
    required this.maxTitleChars,
    required this.maxDescriptionChars,
    required this.maxTagCount,
    required this.maxTagChars,
    this.maxTagsTotalChars,
  }) {
    _validateId(platformId, field: 'platformId');
    _validateText(displayName, field: 'displayName');
    if (displayName.trim().isEmpty) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidStructure,
        path: 'displayName',
        message: 'displayName must not be empty',
      );
    }
    _validatePositiveInt(maxTitleChars, field: 'maxTitleChars');
    _validatePositiveInt(maxDescriptionChars, field: 'maxDescriptionChars');
    _validatePositiveInt(maxTagCount, field: 'maxTagCount');
    _validatePositiveInt(maxTagChars, field: 'maxTagChars');
    if (maxTagsTotalChars != null) {
      _validatePositiveInt(maxTagsTotalChars!, field: 'maxTagsTotalChars');
    }
  }

  factory PlatformMetadataSpec.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return PlatformMetadataSpec(
      platformId: _asString(map['platformId'], field: 'platformId'),
      displayName: _asString(map['displayName'], field: 'displayName'),
      maxTitleChars: _asInt(map['maxTitleChars'], field: 'maxTitleChars'),
      maxDescriptionChars: _asInt(
        map['maxDescriptionChars'],
        field: 'maxDescriptionChars',
      ),
      maxTagCount: _asInt(map['maxTagCount'], field: 'maxTagCount'),
      maxTagChars: _asInt(map['maxTagChars'], field: 'maxTagChars'),
      maxTagsTotalChars: _asIntOrNull(
        map['maxTagsTotalChars'],
        field: 'maxTagsTotalChars',
      ),
    );
  }

  /// YouTube long-form video (title 100, description 5000, tags 500 chars).
  static final youtubeLong = PlatformMetadataSpec(
    platformId: PublishPlatformIds.youtubeLong,
    displayName: 'YouTube Long',
    maxTitleChars: 100,
    maxDescriptionChars: 5000,
    maxTagCount: 30,
    maxTagChars: 100,
    maxTagsTotalChars: 500,
  );

  /// TikTok short video (title 90, caption 2200, up to 20 topics).
  static final tiktokShort = PlatformMetadataSpec(
    platformId: PublishPlatformIds.tiktokShort,
    displayName: 'TikTok Short',
    maxTitleChars: 90,
    maxDescriptionChars: 2200,
    maxTagCount: 20,
    maxTagChars: 100,
  );

  /// Instagram Reels (caption 2200, up to 30 topics).
  static final instagramReels = PlatformMetadataSpec(
    platformId: PublishPlatformIds.instagramReels,
    displayName: 'Instagram Reels',
    maxTitleChars: 100,
    maxDescriptionChars: 2200,
    maxTagCount: 30,
    maxTagChars: 100,
  );

  /// Bilibili video (title 80, description 2000, up to 10 tags of 20 chars).
  static final bilibiliVideo = PlatformMetadataSpec(
    platformId: PublishPlatformIds.bilibiliVideo,
    displayName: 'Bilibili Video',
    maxTitleChars: 80,
    maxDescriptionChars: 2000,
    maxTagCount: 10,
    maxTagChars: 20,
  );

  static final List<PlatformMetadataSpec> builtInSpecs = List.unmodifiable([
    youtubeLong,
    tiktokShort,
    instagramReels,
    bilibiliVideo,
  ]);

  static PlatformMetadataSpec? builtInById(String platformId) {
    for (final spec in builtInSpecs) {
      if (spec.platformId == platformId) return spec;
    }
    return null;
  }

  final String platformId, displayName;
  final int maxTitleChars, maxDescriptionChars, maxTagCount, maxTagChars;
  final int? maxTagsTotalChars;

  /// Combined tag character count using comma separators (YouTube rule).
  int tagsTotalChars(List<String> tags) =>
      tags.isEmpty ? 0 : tags.join(',').length;

  Map<String, Object?> toJson() => {
    'displayName': displayName,
    'maxDescriptionChars': maxDescriptionChars,
    'maxTagChars': maxTagChars,
    'maxTagCount': maxTagCount,
    'maxTagsTotalChars': maxTagsTotalChars,
    'maxTitleChars': maxTitleChars,
    'platformId': platformId,
    'schemaVersion': platformMetadataSchemaVersion,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlatformMetadataSpec && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Title, description and tags prepared for one platform (possibly unrendered).
final class PlatformMetadataDraft {
  PlatformMetadataDraft({
    required this.platformId,
    required this.title,
    required this.description,
    List<String> tags = const [],
  }) : tags = List.unmodifiable(tags) {
    _validateId(platformId, field: 'platformId');
    _validateText(title, field: 'title');
    _validateText(description, field: 'description');
    _validateResourceLimit(this.tags.length, _maxTags, field: 'tags');
    for (var i = 0; i < this.tags.length; i++) {
      _validateText(this.tags[i], field: 'tags[$i]');
    }
  }

  factory PlatformMetadataDraft.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return PlatformMetadataDraft(
      platformId: _asString(map['platformId'], field: 'platformId'),
      title: _asString(map['title'], field: 'title'),
      description: _asString(map['description'], field: 'description'),
      tags: _asStringList(map['tags'], 'tags'),
    );
  }

  final String platformId, title, description;
  final List<String> tags;

  Map<String, Object?> toJson() => {
    'description': description,
    'platformId': platformId,
    'tags': tags,
    'title': title,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlatformMetadataDraft && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// A truncation / cleanup suggestion produced by platform validation.
final class PlatformMetadataFixSuggestion {
  PlatformMetadataFixSuggestion({
    required this.action,
    required this.description,
    Map<String, Object?> payload = const {},
  }) : payload = Map.unmodifiable(payload) {
    if (action.trim().isEmpty) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidStructure,
        path: 'action',
        message: 'fix-suggestion action must not be empty',
      );
    }
    _validateText(action, field: 'action');
    _validateText(description, field: 'description');
  }

  factory PlatformMetadataFixSuggestion.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawPayload = map['payload'];
    return PlatformMetadataFixSuggestion(
      action: _asString(map['action'], field: 'action'),
      description: _asString(map['description'], field: 'description'),
      payload: rawPayload == null
          ? const {}
          : Map<String, Object?>.from(_requireMap(rawPayload, 'payload')),
    );
  }

  final String action, description;
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => {
    'action': action,
    'description': description,
    'payload': payload,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlatformMetadataFixSuggestion &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One platform-copy diagnostic with a stable rule code.
final class PlatformMetadataIssue {
  PlatformMetadataIssue({
    required this.ruleCode,
    required this.severity,
    required this.message,
    this.index,
    this.suggestion,
  }) {
    if (ruleCode.trim().isEmpty) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidStructure,
        path: 'ruleCode',
        message: 'ruleCode must not be empty',
      );
    }
    _validateText(ruleCode, field: 'ruleCode');
    _validateText(message, field: 'message');
    if (index != null && index! < 0) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidRange,
        path: 'index',
        message: 'index must be >= 0, got $index',
      );
    }
  }

  factory PlatformMetadataIssue.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawSuggestion = map['suggestion'];
    return PlatformMetadataIssue(
      ruleCode: _asString(map['ruleCode'], field: 'ruleCode'),
      severity: _parseSeverity(map['severity'], field: 'severity'),
      message: _asString(map['message'], field: 'message'),
      index: _asIntOrNull(map['index'], field: 'index'),
      suggestion: rawSuggestion == null
          ? null
          : PlatformMetadataFixSuggestion.fromJson(
              _requireMap(rawSuggestion, 'suggestion'),
            ),
    );
  }

  final String ruleCode;
  final PublishIssueSeverity severity;
  final String message;
  final int? index;
  final PlatformMetadataFixSuggestion? suggestion;

  Map<String, Object?> toJson() => {
    'index': index,
    'message': message,
    'ruleCode': ruleCode,
    'severity': severity.name,
    'suggestion': suggestion?.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlatformMetadataIssue && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable validation / render report for one platform draft.
final class PlatformMetadataValidationResult {
  PlatformMetadataValidationResult({
    required this.spec,
    required this.draft,
    required List<PlatformMetadataIssue> issues,
    required List<PlatformMetadataFixSuggestion> suggestions,
    required List<String> unresolvedPlaceholders,
    required this.isValid,
  }) : issues = List.unmodifiable(issues),
       suggestions = List.unmodifiable(suggestions),
       unresolvedPlaceholders = List.unmodifiable(unresolvedPlaceholders) {
    _validateResourceLimit(this.issues.length, _maxIssues, field: 'issues');
    _validateResourceLimit(
      this.suggestions.length,
      _maxIssues,
      field: 'suggestions',
    );
    for (final name in this.unresolvedPlaceholders) {
      _validateText(name, field: 'unresolvedPlaceholders');
    }
  }

  factory PlatformMetadataValidationResult.fromJson(
    Map<Object?, Object?> json,
  ) {
    final map = _asStringKeyed(json);
    final issues = [
      for (final item in _asMapList(map['issues'], 'issues'))
        PlatformMetadataIssue.fromJson(item),
    ];
    return PlatformMetadataValidationResult(
      spec: PlatformMetadataSpec.fromJson(_requireMap(map['spec'], 'spec')),
      draft: PlatformMetadataDraft.fromJson(_requireMap(map['draft'], 'draft')),
      issues: issues,
      suggestions: [
        for (final item in _asMapList(map['suggestions'], 'suggestions'))
          PlatformMetadataFixSuggestion.fromJson(item),
      ],
      unresolvedPlaceholders: _asStringList(
        map['unresolvedPlaceholders'],
        'unresolvedPlaceholders',
      ),
      isValid: _asBool(
        map['isValid'],
        defaultValue: issues.every(
          (issue) => issue.severity != PublishIssueSeverity.error,
        ),
        field: 'isValid',
      ),
    );
  }

  final PlatformMetadataSpec spec;
  final PlatformMetadataDraft draft;
  final List<PlatformMetadataIssue> issues;
  final List<PlatformMetadataFixSuggestion> suggestions;
  final List<String> unresolvedPlaceholders;
  final bool isValid;

  String get platformId => draft.platformId;
  String get title => draft.title;
  String get description => draft.description;
  List<String> get tags => draft.tags;

  List<PlatformMetadataIssue> get errors => [
    for (final issue in issues)
      if (issue.severity == PublishIssueSeverity.error) issue,
  ];

  List<PlatformMetadataIssue> get warnings => [
    for (final issue in issues)
      if (issue.severity == PublishIssueSeverity.warning) issue,
  ];

  Map<String, Object?> toJson() => {
    'draft': draft.toJson(),
    'isValid': isValid,
    'issues': [for (final issue in issues) issue.toJson()],
    'schemaVersion': platformMetadataSchemaVersion,
    'spec': spec.toJson(),
    'suggestions': [
      for (final suggestion in suggestions) suggestion.toJson(),
    ],
    'unresolvedPlaceholders': unresolvedPlaceholders,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is PlatformMetadataValidationResult &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Built-in platform specs, template rendering and copy validation.
final class PlatformMetadataTemplate {
  const PlatformMetadataTemplate();

  /// Built-in specs in stable declaration order.
  List<PlatformMetadataSpec> get builtInSpecs => PlatformMetadataSpec.builtInSpecs;

  /// Look up a built-in spec by [platformId], or throw.
  PlatformMetadataSpec specById(String platformId) {
    final spec = PlatformMetadataSpec.builtInById(platformId);
    if (spec == null) {
      throw PublishMetadataException(
        PublishMetadataCodes.unknownPlatform,
        path: 'platformId',
        message: 'unknown platform "$platformId"',
      );
    }
    return spec;
  }

  /// Substitute `{{variable}}` placeholders in [template].
  String render(String template, Map<String, String> variables) =>
      renderPublishTemplate(template, variables);

  /// Names of placeholders that remain after rendering [text].
  List<String> unresolvedPlaceholders(String text) =>
      unresolvedPublishPlaceholders(text);

  /// Render title, description and tags, then validate against [platformId].
  PlatformMetadataValidationResult renderAndValidate({
    required String platformId,
    required String titleTemplate,
    required String descriptionTemplate,
    List<String> tagTemplates = const [],
    Map<String, String> variables = const {},
    PlatformMetadataSpec? spec,
  }) {
    final resolved = spec ?? specById(platformId);
    if (resolved.platformId != platformId) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidStructure,
        path: 'platformId',
        message:
            'spec platform "${resolved.platformId}" does not match '
            '"$platformId"',
      );
    }
    final draft = PlatformMetadataDraft(
      platformId: platformId,
      title: render(titleTemplate, variables),
      description: render(descriptionTemplate, variables),
      tags: [for (final tag in tagTemplates) render(tag, variables)],
    );
    return validate(draft, spec: resolved);
  }

  /// Validate a (possibly already rendered) [draft] against its platform spec.
  PlatformMetadataValidationResult validate(
    PlatformMetadataDraft draft, {
    PlatformMetadataSpec? spec,
  }) {
    final resolved = spec ?? specById(draft.platformId);
    if (resolved.platformId != draft.platformId) {
      throw PublishMetadataException(
        PublishMetadataCodes.invalidStructure,
        path: 'platformId',
        message:
            'spec platform "${resolved.platformId}" does not match draft '
            '"${draft.platformId}"',
      );
    }

    final issues = <PlatformMetadataIssue>[];
    final suggestions = <PlatformMetadataFixSuggestion>[];

    final unresolved = _uniquePlaceholders([
      ...unresolvedPublishPlaceholders(draft.title),
      ...unresolvedPublishPlaceholders(draft.description),
      for (final tag in draft.tags) ...unresolvedPublishPlaceholders(tag),
    ]);
    if (unresolved.isNotEmpty) {
      issues.add(
        PlatformMetadataIssue(
          ruleCode: PublishMetadataCodes.unresolvedPlaceholder,
          severity: PublishIssueSeverity.warning,
          message:
              'Unresolved template placeholder(s): '
              '${unresolved.map((name) => '{{$name}}').join(', ')}.',
        ),
      );
    }

    if (draft.title.trim().isEmpty) {
      final suggestion = PlatformMetadataFixSuggestion(
        action: 'setTitle',
        description: 'Provide a non-empty title for ${resolved.displayName}.',
        payload: const {'value': ''},
      );
      suggestions.add(suggestion);
      issues.add(
        PlatformMetadataIssue(
          ruleCode: PublishMetadataCodes.titleEmpty,
          severity: PublishIssueSeverity.error,
          message: 'Title must not be empty.',
          suggestion: suggestion,
        ),
      );
    } else if (draft.title.length > resolved.maxTitleChars) {
      final truncated = _truncateChars(draft.title, resolved.maxTitleChars);
      final suggestion = PlatformMetadataFixSuggestion(
        action: 'truncateTitle',
        description:
            'Truncate the title to ${resolved.maxTitleChars} characters.',
        payload: {'value': truncated},
      );
      suggestions.add(suggestion);
      issues.add(
        PlatformMetadataIssue(
          ruleCode: PublishMetadataCodes.titleTooLong,
          severity: PublishIssueSeverity.error,
          message:
              'Title is ${draft.title.length} characters; '
              '${resolved.displayName} allows at most '
              '${resolved.maxTitleChars}.',
          suggestion: suggestion,
        ),
      );
    }

    if (draft.description.length > resolved.maxDescriptionChars) {
      final truncated = _truncateChars(
        draft.description,
        resolved.maxDescriptionChars,
      );
      final suggestion = PlatformMetadataFixSuggestion(
        action: 'truncateDescription',
        description:
            'Truncate the description to ${resolved.maxDescriptionChars} '
            'characters.',
        payload: {'value': truncated},
      );
      suggestions.add(suggestion);
      issues.add(
        PlatformMetadataIssue(
          ruleCode: PublishMetadataCodes.descriptionTooLong,
          severity: PublishIssueSeverity.error,
          message:
              'Description is ${draft.description.length} characters; '
              '${resolved.displayName} allows at most '
              '${resolved.maxDescriptionChars}.',
          suggestion: suggestion,
        ),
      );
    }

    if (draft.tags.length > resolved.maxTagCount) {
      final kept = List<String>.unmodifiable(
        draft.tags.take(resolved.maxTagCount),
      );
      final suggestion = PlatformMetadataFixSuggestion(
        action: 'dropExtraTags',
        description:
            'Keep the first ${resolved.maxTagCount} tags and drop the rest.',
        payload: {'value': kept},
      );
      suggestions.add(suggestion);
      issues.add(
        PlatformMetadataIssue(
          ruleCode: PublishMetadataCodes.tagCountExceeded,
          severity: PublishIssueSeverity.error,
          message:
              '${draft.tags.length} tags were provided; '
              '${resolved.displayName} allows at most ${resolved.maxTagCount}.',
          suggestion: suggestion,
        ),
      );
    }

    for (var i = 0; i < draft.tags.length; i++) {
      final tag = draft.tags[i];
      if (tag.length > resolved.maxTagChars) {
        final truncated = _truncateChars(tag, resolved.maxTagChars);
        final suggestion = PlatformMetadataFixSuggestion(
          action: 'truncateTag',
          description:
              'Truncate tag ${i + 1} to ${resolved.maxTagChars} characters.',
          payload: {'index': i, 'value': truncated},
        );
        suggestions.add(suggestion);
        issues.add(
          PlatformMetadataIssue(
            ruleCode: PublishMetadataCodes.tagTooLong,
            severity: PublishIssueSeverity.error,
            index: i,
            message:
                'Tag ${i + 1} is ${tag.length} characters; '
                '${resolved.displayName} allows at most '
                '${resolved.maxTagChars} per tag.',
            suggestion: suggestion,
          ),
        );
      }
    }

    final totalLimit = resolved.maxTagsTotalChars;
    if (totalLimit != null) {
      final total = resolved.tagsTotalChars(draft.tags);
      if (total > totalLimit) {
        final trimmed = _trimTagsToTotal(draft.tags, totalLimit);
        final suggestion = PlatformMetadataFixSuggestion(
          action: 'trimTagsTotalChars',
          description:
              'Drop trailing tags (and trim the last kept tag if needed) '
              'so the comma-joined length is at most $totalLimit.',
          payload: {'value': trimmed},
        );
        suggestions.add(suggestion);
        issues.add(
          PlatformMetadataIssue(
            ruleCode: PublishMetadataCodes.tagsTotalCharsExceeded,
            severity: PublishIssueSeverity.error,
            message:
                'Tags total $total characters (comma-separated); '
                '${resolved.displayName} allows at most $totalLimit.',
            suggestion: suggestion,
          ),
        );
      }
    }

    final isValid = issues.every(
      (issue) => issue.severity != PublishIssueSeverity.error,
    );
    return PlatformMetadataValidationResult(
      spec: resolved,
      draft: draft,
      issues: issues,
      suggestions: suggestions,
      unresolvedPlaceholders: unresolved,
      isValid: isValid,
    );
  }
}

List<String> _uniquePlaceholders(List<String> names) {
  final seen = <String>{};
  final result = <String>[];
  for (final name in names) {
    if (seen.add(name)) result.add(name);
  }
  return List.unmodifiable(result);
}

List<String> _trimTagsToTotal(List<String> tags, int maxTotalChars) {
  if (maxTotalChars < 1 || tags.isEmpty) return const [];
  final kept = <String>[];
  var used = 0;
  for (final tag in tags) {
    final extra = kept.isEmpty ? tag.length : tag.length + 1; // leading comma
    if (used + extra <= maxTotalChars) {
      kept.add(tag);
      used += extra;
      continue;
    }
    final remaining = maxTotalChars - used - (kept.isEmpty ? 0 : 1);
    if (remaining > 0) {
      kept.add(_truncateChars(tag, remaining));
    }
    break;
  }
  return List.unmodifiable(kept);
}
