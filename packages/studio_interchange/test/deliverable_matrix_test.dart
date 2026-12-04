import 'dart:convert';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

void main() {
  const planner = DeliverableMatrixPlanner();

  group('DeliverableMatrixSpec builtins', () {
    test('exposes three packs with distinct dimensions and byId lookup', () {
      expect(DeliverableMatrixSpec.builtInPresets, [
        DeliverableMatrixSpec.globalSocialPack,
        DeliverableMatrixSpec.clientReviewPlusClean,
        DeliverableMatrixSpec.broadcastMultilangPack,
      ]);
      expect(
        DeliverableMatrixSpec.byId('global_social_pack'),
        DeliverableMatrixSpec.globalSocialPack,
      );
      expect(
        DeliverableMatrixSpec.byId('client_review_plus_clean'),
        DeliverableMatrixSpec.clientReviewPlusClean,
      );
      expect(
        DeliverableMatrixSpec.byId('broadcast_multilang_pack'),
        DeliverableMatrixSpec.broadcastMultilangPack,
      );

      final social = DeliverableMatrixSpec.globalSocialPack;
      expect(social.presetId, 'global_social_pack');
      expect(social.displayName, 'Global Social Pack');
      expect(social.ext, DeliverableOutputExtension.mp4);
      expect(social.audioMixes, [DeliverableAudioMix.fullMix]);
      expect(social.watermarkModes, [DeliverableWatermarkMode.none]);
      expect(social.namingTemplate, kDefaultDeliverableNamingTemplate);
      expect(social.aspects.map((aspect) => aspect.aspectRatio), [
        DeliverableAspectRatio.widescreen16x9,
        DeliverableAspectRatio.vertical9x16,
        DeliverableAspectRatio.square1x1,
        DeliverableAspectRatio.portrait4x5,
      ]);
      expect(social.aspects[0].resolutionLabel, '1920x1080');
      expect(social.aspects[1].resolutionLabel, '1080x1920');
      expect(social.aspects[2].resolutionLabel, '1080x1080');
      expect(social.aspects[3].resolutionLabel, '1080x1350');
      expect(social.subtitleVariants, [
        DeliverableSubtitleVariant.burnedIn('en-US'),
        DeliverableSubtitleVariant.burnedIn('ja-JP'),
        DeliverableSubtitleVariant.burnedIn('zh-CN'),
      ]);
      expect(social.availableLocales, ['en-US', 'ja-JP', 'zh-CN']);
      expect(social.hasSafeZoneVerified, isFalse);

      final review = DeliverableMatrixSpec.clientReviewPlusClean;
      expect(review.presetId, 'client_review_plus_clean');
      expect(review.aspects, [DeliverableAspectSpec.widescreen1080p]);
      expect(review.subtitleVariants, [
        DeliverableSubtitleVariant.softSidecar('en-US'),
        DeliverableSubtitleVariant.cleanFeed(),
      ]);
      expect(review.watermarkModes, [
        DeliverableWatermarkMode.none,
        DeliverableWatermarkMode.review,
      ]);
      expect(review.filterRules, [
        DeliverableFilterRule.excludeCleanFeedWithWatermark,
        DeliverableFilterRule.excludeNonCleanWithoutWatermark,
      ]);
      expect(review.ext, DeliverableOutputExtension.mp4);
      expect(review.hasSafeZoneVerified, isTrue);
      expect(review.namingTemplate, contains('{watermark}'));

      final broadcast = DeliverableMatrixSpec.broadcastMultilangPack;
      expect(broadcast.presetId, 'broadcast_multilang_pack');
      expect(broadcast.ext, DeliverableOutputExtension.mov);
      expect(broadcast.aspects.single.videoBitrateKbps, 50000);
      expect(broadcast.aspects.single.audioBitrateKbps, 512);
      expect(broadcast.audioMixes, [
        DeliverableAudioMix.fullMix,
        DeliverableAudioMix.meOnly,
      ]);
      expect(broadcast.subtitleVariants, [
        DeliverableSubtitleVariant.softSidecar('en-US'),
        DeliverableSubtitleVariant.softSidecar('ja-JP'),
        DeliverableSubtitleVariant.softSidecar('zh-CN'),
        DeliverableSubtitleVariant.cleanFeed(),
      ]);
      expect(broadcast.watermarkModes, [DeliverableWatermarkMode.none]);
      expect(broadcast.filterRules, [
        DeliverableFilterRule.excludeMeOnlyWithSubtitles,
      ]);
      expect(broadcast.hasSafeZoneVerified, isTrue);
    });

    test('byId rejects unknown or blank identifiers', () {
      expect(
        () => DeliverableMatrixSpec.byId('imf_cpl_pack'),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DeliverableMatrixSpec.byId('  '),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('byId can override delivery context without changing dimensions', () {
      final overridden = DeliverableMatrixSpec.byId(
        'global_social_pack',
        projectName: 'spring_campaign',
        deliveryDate: '2026-12-04',
        durationSeconds: 90,
        hasSafeZoneVerified: true,
      );
      expect(overridden.projectName, 'spring_campaign');
      expect(overridden.deliveryDate, '2026-12-04');
      expect(overridden.durationSeconds, 90);
      expect(overridden.hasSafeZoneVerified, isTrue);
      expect(
        overridden.aspects,
        DeliverableMatrixSpec.globalSocialPack.aspects,
      );
      expect(
        overridden.subtitleVariants,
        DeliverableMatrixSpec.globalSocialPack.subtitleVariants,
      );
      expect(overridden.presetId, 'global_social_pack');
    });

    test('custom specs enforce parameter guards and fold -0.0', () {
      expect(
        () => _customSpec(displayName: '  '),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customSpec(aspects: const []),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customSpec(subtitleVariants: const []),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customSpec(audioMixes: const []),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customSpec(watermarkModes: const []),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customSpec(durationSeconds: 0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customSpec(durationSeconds: double.nan),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => _customSpec(durationSeconds: double.infinity),
        throwsA(isA<ArgumentError>()),
      );
      expect(() => _customSpec(sourceWidth: 1), throwsA(isA<ArgumentError>()));
      expect(() => _customSpec(sourceFps: 0), throwsA(isA<ArgumentError>()));
      expect(
        () => _customSpec(namingTemplate: '  '),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DeliverableSubtitleVariant(
          locale: 'en-US',
          mode: DeliverableSubtitleMode.cleanFeed,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DeliverableSubtitleVariant(
          locale: 'none',
          mode: DeliverableSubtitleMode.burnedIn,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(() => _customSpec(sourceFps: -0.0), throwsA(isA<ArgumentError>()));
    });

    test('folds -0.0 frame rates on aspect specs and rejects NaN margins', () {
      final aspect = DeliverableAspectSpec(
        aspectRatio: DeliverableAspectRatio.widescreen16x9,
        width: 1920,
        height: 1080,
        frameRate: 24,
        videoBitrateKbps: 8000,
        audioBitrateKbps: 192,
        safeZone: DeliverableSafeZoneMargins(
          left: -0.0,
          right: 0.1,
          top: 0.1,
          bottom: 0.1,
        ),
      );
      expect(aspect.safeZone.left, 0.0);
      expect(aspect.safeZone.left.isNegative, isFalse);
      expect(
        () => DeliverableSafeZoneMargins(
          left: double.nan,
          right: 0.1,
          top: 0.1,
          bottom: 0.1,
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => DeliverableAspectSpec(
          aspectRatio: DeliverableAspectRatio.widescreen16x9,
          width: 1920,
          height: 1080,
          frameRate: double.infinity,
          videoBitrateKbps: 8000,
          audioBitrateKbps: 192,
          safeZone: DeliverableSafeZoneMargins.titleSafe,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('Canonical JSON', () {
    test('built-in specs and nested models round-trip with sorted keys', () {
      for (final preset in DeliverableMatrixSpec.builtInPresets) {
        _expectCanonicalRoundTrip(
          preset.toCanonicalJsonString(),
          DeliverableMatrixSpec.fromJson,
          (value) => value.toCanonicalJsonString(),
        );
        expect(DeliverableMatrixSpec.fromJson(preset.toJson()), preset);
        _expectLexicographicKeys(jsonDecode(preset.toCanonicalJsonString()));
      }

      final aspect = DeliverableAspectSpec.widescreen1080p;
      _expectCanonicalRoundTrip(
        aspect.toCanonicalJsonString(),
        DeliverableAspectSpec.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
      final subtitle = DeliverableSubtitleVariant.burnedIn('en-US');
      _expectCanonicalRoundTrip(
        subtitle.toCanonicalJsonString(),
        DeliverableSubtitleVariant.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
      final margins = DeliverableSafeZoneMargins.verticalSocial;
      _expectCanonicalRoundTrip(
        margins.toCanonicalJsonString(),
        DeliverableSafeZoneMargins.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
    });

    test('plan JSON and issues reject NaN / Infinity and fold -0.0', () {
      final plan = planner.plan(_singleVariantSpec());
      _expectCanonicalRoundTrip(
        plan.toCanonicalJsonString(),
        DeliverableMatrixPlan.fromJson,
        (value) => value.toCanonicalJsonString(),
      );
      expect(DeliverableMatrixPlan.fromJson(plan.toJson()), plan);
      _expectLexicographicKeys(jsonDecode(plan.toCanonicalJsonString()));

      expect(plan.variants, hasLength(1));
      _expectCanonicalRoundTrip(
        plan.variants.single.toCanonicalJsonString(),
        DeliverableVariantItem.fromJson,
        (value) => value.toCanonicalJsonString(),
      );

      final nanJson = Map<String, Object?>.from(plan.toCanonicalJson());
      nanJson['totalEstimatedSizeMb'] = double.nan;
      expect(
        () => DeliverableMatrixPlan.fromJson(nanJson),
        throwsA(isA<FormatException>()),
      );
      final infJson = Map<String, Object?>.from(plan.toCanonicalJson());
      infJson['totalEstimatedSizeMb'] = double.infinity;
      expect(
        () => DeliverableMatrixPlan.fromJson(infJson),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Cartesian expansion and filters', () {
    test('global social pack expands to 12 unique social variants', () {
      final plan = planner.plan(
        DeliverableMatrixSpec.globalSocialPack.copyWith(
          hasSafeZoneVerified: true,
        ),
      );
      expect(plan.totalVariants, 12);
      expect(plan.variants, hasLength(12));
      expect(
        plan.variants.every(
          (item) => item.audioMix == DeliverableAudioMix.fullMix,
        ),
        isTrue,
      );
      expect(
        plan.variants.every(
          (item) => item.watermark == DeliverableWatermarkMode.none,
        ),
        isTrue,
      );
      expect({for (final item in plan.variants) item.fileName}, hasLength(12));
      expect(
        plan.variants.map((item) => item.fileName),
        everyElement(endsWith('.mp4')),
      );
    });

    test(
      'client review pack keeps watermarked review plus unwatermarked clean',
      () {
        final plan = planner.plan(DeliverableMatrixSpec.clientReviewPlusClean);
        expect(plan.totalVariants, 2);
        expect(plan.canDispatchBatch, isTrue);
        expect(
          plan.issues.map((issue) => issue.code),
          contains(DeliverableMatrixIssueCode.filteredCombinations),
        );
        final filtered = plan.issues.firstWhere(
          (issue) =>
              issue.code == DeliverableMatrixIssueCode.filteredCombinations,
        );
        expect(filtered.severity, DeliverableMatrixIssueSeverity.info);
        expect(filtered.message, contains('2 combination'));

        expect(plan.variants[0].watermark, DeliverableWatermarkMode.review);
        expect(
          plan.variants[0].subtitle.mode,
          DeliverableSubtitleMode.softSidecar,
        );
        expect(plan.variants[0].fileName, contains('review'));
        expect(plan.variants[1].watermark, DeliverableWatermarkMode.none);
        expect(
          plan.variants[1].subtitle.mode,
          DeliverableSubtitleMode.cleanFeed,
        );
        expect(plan.variants[1].fileName, contains('clean_feed'));
      },
    );

    test('broadcast pack expands M&E only on the clean feed', () {
      final plan = planner.plan(DeliverableMatrixSpec.broadcastMultilangPack);
      expect(plan.totalVariants, 5);
      expect(plan.canDispatchBatch, isTrue);
      expect(
        plan.variants.map((item) => item.fileName),
        everyElement(endsWith('.mov')),
      );
      final meOnly = plan.variants.where(
        (item) => item.audioMix == DeliverableAudioMix.meOnly,
      );
      expect(meOnly, hasLength(1));
      expect(meOnly.single.subtitle.mode, DeliverableSubtitleMode.cleanFeed);
      expect(
        plan.variants
            .where((item) => item.audioMix == DeliverableAudioMix.fullMix)
            .length,
        4,
      );
    });

    test('unfiltered cartesian product keeps clean_feed with a watermark', () {
      final spec = _customSpec(
        subtitleVariants: [DeliverableSubtitleVariant.cleanFeed()],
        watermarkModes: const [
          DeliverableWatermarkMode.none,
          DeliverableWatermarkMode.review,
        ],
        filterRules: const [],
        namingTemplate:
            '{project}_{aspect}_{locale}_{mix}_{watermark}_{date}.{ext}',
      );
      final plan = planner.plan(spec);
      expect(plan.totalVariants, 2);
      expect(plan.canDispatchBatch, isFalse);
      expect(
        plan.issues.map((issue) => issue.code),
        contains(DeliverableMatrixIssueCode.cleanFeedWithWatermark),
      );
      expect(plan.variants.where((item) => item.isBlocked).length, 1);
    });
  });

  group('Filename collisions and illegal paths', () {
    test(
      'omitting {locale} or {aspect} flags a blocker and blocks dispatch',
      () {
        final missingLocale = planner.plan(
          _customSpec(
            subtitleVariants: [
              DeliverableSubtitleVariant.burnedIn('en-US'),
              DeliverableSubtitleVariant.burnedIn('zh-CN'),
            ],
            namingTemplate: '{project}_{aspect}_{mix}_{date}.{ext}',
          ),
        );
        expect(missingLocale.canDispatchBatch, isFalse);
        expect(missingLocale.blockedVariants, 2);
        expect(
          missingLocale.issues.map((issue) => issue.code),
          contains(DeliverableMatrixIssueCode.filenameCollision),
        );
        expect(
          missingLocale.issues
              .where(
                (issue) =>
                    issue.severity == DeliverableMatrixIssueSeverity.blocker,
              )
              .length,
          greaterThanOrEqualTo(1),
        );

        final missingAspect = planner.plan(
          _customSpec(
            aspects: [
              DeliverableAspectSpec.widescreen1080p,
              DeliverableAspectSpec.vertical1080x1920,
            ],
            namingTemplate: '{project}_{locale}_{mix}_{date}.{ext}',
            hasSafeZoneVerified: true,
          ),
        );
        expect(missingAspect.canDispatchBatch, isFalse);
        expect(
          missingAspect.issues.map((issue) => issue.code),
          contains(DeliverableMatrixIssueCode.filenameCollision),
        );
      },
    );

    test('case-insensitive collisions are also flagged', () {
      final plan = planner.plan(
        _customSpec(
          subtitleVariants: [
            DeliverableSubtitleVariant.burnedIn('en-US'),
            DeliverableSubtitleVariant.burnedIn('zh-CN'),
          ],
          namingTemplate: 'Master.{ext}',
        ),
      );
      final collision = plan.issues.singleWhere(
        (issue) => issue.code == DeliverableMatrixIssueCode.filenameCollision,
      );
      expect(collision.relatedFileNames, ['Master.mp4']);
      expect(collision.relatedVariantKeys, hasLength(2));
      expect(plan.canDispatchBatch, isFalse);
    });

    test(
      'illegal characters in the project name or template trigger blockers',
      () {
        for (final illegal in ['foo/bar', 'foo:bar', 'foo?bar', 'foo..bar']) {
          final plan = planner.plan(_customSpec(projectName: illegal));
          expect(plan.canDispatchBatch, isFalse, reason: illegal);
          expect(
            plan.issues.map((issue) => issue.code),
            anyOf(
              contains(DeliverableMatrixIssueCode.illegalPathCharacter),
              contains(DeliverableMatrixIssueCode.reservedDeviceName),
            ),
          );
        }

        final reserved = planner.plan(_customSpec(projectName: 'CON'));
        expect(reserved.canDispatchBatch, isFalse);
        expect(
          reserved.issues.map((issue) => issue.code),
          contains(DeliverableMatrixIssueCode.reservedDeviceName),
        );

        final dateSlash = planner.plan(_customSpec(deliveryDate: '2026/12/04'));
        expect(dateSlash.canDispatchBatch, isFalse);
        expect(
          dateSlash.issues.map((issue) => issue.code),
          contains(DeliverableMatrixIssueCode.illegalPathCharacter),
        );
      },
    );
  });

  group('Safe zone and required metadata', () {
    test('16:9 source to 9:16 without verification emits a warning', () {
      final unverified = planner.plan(
        _customSpec(
          aspects: [DeliverableAspectSpec.vertical1080x1920],
          subtitleVariants: [DeliverableSubtitleVariant.softSidecar('en-US')],
          hasSafeZoneVerified: false,
        ),
      );
      expect(unverified.canDispatchBatch, isTrue);
      expect(unverified.warningCount, greaterThanOrEqualTo(1));
      expect(
        unverified.issues.map((issue) => issue.code),
        contains(DeliverableMatrixIssueCode.safeZoneUnverified),
      );

      final verified = planner.plan(
        _customSpec(
          aspects: [DeliverableAspectSpec.vertical1080x1920],
          subtitleVariants: [DeliverableSubtitleVariant.softSidecar('en-US')],
          hasSafeZoneVerified: true,
        ),
      );
      expect(
        verified.issues.map((issue) => issue.code),
        isNot(contains(DeliverableMatrixIssueCode.safeZoneUnverified)),
      );
    });

    test('burned-in captions on 9:16 emit a HUD warning', () {
      final plan = planner.plan(
        _customSpec(
          aspects: [DeliverableAspectSpec.vertical1080x1920],
          subtitleVariants: [DeliverableSubtitleVariant.burnedIn('en-US')],
          hasSafeZoneVerified: true,
        ),
      );
      expect(
        plan.issues.map((issue) => issue.code),
        contains(DeliverableMatrixIssueCode.burnedSubtitleVerticalHud),
      );
      expect(plan.canDispatchBatch, isTrue);
    });

    test(
      'missing project name, empty date, and unknown locales block dispatch',
      () {
        final missing = planner.plan(
          _customSpec(projectName: '', deliveryDate: ''),
        );
        expect(missing.canDispatchBatch, isFalse);
        expect(
          missing.issues.map((issue) => issue.code),
          containsAll([
            DeliverableMatrixIssueCode.missingProjectName,
            DeliverableMatrixIssueCode.missingDeliveryDate,
          ]),
        );
        expect(missing.variants.every((item) => item.isBlocked), isTrue);

        final unknownLocale = planner.plan(
          _customSpec(
            subtitleVariants: [
              DeliverableSubtitleVariant.burnedIn('en-US'),
              DeliverableSubtitleVariant.burnedIn('fr-FR'),
            ],
            availableLocales: const ['en-US'],
          ),
        );
        expect(unknownLocale.canDispatchBatch, isFalse);
        expect(
          unknownLocale.issues.map((issue) => issue.code),
          contains(DeliverableMatrixIssueCode.unknownLocale),
        );
        final french = unknownLocale.variants.singleWhere(
          (item) => item.subtitle.locale == 'fr-FR',
        );
        expect(french.isBlocked, isTrue);
        final english = unknownLocale.variants.singleWhere(
          (item) => item.subtitle.locale == 'en-US',
        );
        expect(english.isBlocked, isFalse);
        expect(unknownLocale.readyVariants, 1);
        expect(unknownLocale.blockedVariants, 1);
      },
    );
  });

  group('Estimates, priority, and shuffle invariance', () {
    test('size and render time are deterministic for a 60s 1080p master', () {
      final plan = planner.plan(_singleVariantSpec());
      expect(plan.totalVariants, 1);
      expect(plan.canDispatchBatch, isTrue);
      final item = plan.variants.single;
      expect(item.videoBitrateKbps, 8000);
      expect(item.audioBitrateKbps, 192);
      expect(item.estimatedSizeMb, 59.6484375);
      expect(item.estimatedRenderSeconds, 60.0);
      expect(plan.totalEstimatedSizeMb, 59.6484375);
      expect(plan.totalEstimatedRenderSeconds, 60.0);
      expect(item.priorityRank, 1);
      expect(item.fileName, 'sample_project_16x9_none_full_mix_2026-01-01.mp4');

      final burned = planner.plan(
        _customSpec(
          subtitleVariants: [DeliverableSubtitleVariant.burnedIn('en-US')],
          hasSafeZoneVerified: true,
        ),
      );
      expect(burned.variants.single.estimatedRenderSeconds, 72.0);

      final watermarked = planner.plan(
        _customSpec(
          subtitleVariants: [DeliverableSubtitleVariant.cleanFeed()],
          watermarkModes: const [DeliverableWatermarkMode.review],
          filterRules: const [],
          hasSafeZoneVerified: true,
        ),
      );
      expect(
        watermarked.variants.single.estimatedRenderSeconds,
        closeTo(64.8, 0.0000001),
      );
    });

    test('queue priority ranks review, then clean master, then languages', () {
      final plan = planner.plan(DeliverableMatrixSpec.clientReviewPlusClean);
      expect(plan.variants[0].priorityRank, 1);
      expect(plan.variants[0].watermark, DeliverableWatermarkMode.review);
      expect(
        plan.variants[0].queuePriority,
        lessThan(plan.variants[1].queuePriority),
      );
      expect(plan.variants[1].subtitle.mode, DeliverableSubtitleMode.cleanFeed);

      final broadcast = planner.plan(
        DeliverableMatrixSpec.broadcastMultilangPack,
      );
      expect(
        broadcast.variants.first.subtitle.mode,
        DeliverableSubtitleMode.cleanFeed,
      );
      expect(broadcast.variants.first.audioMix, DeliverableAudioMix.fullMix);
      expect(broadcast.variants[1].audioMix, DeliverableAudioMix.meOnly);
      expect(
        broadcast.variants.skip(2).map((item) => item.subtitle.locale).toList(),
        ['en-US', 'ja-JP', 'zh-CN'],
      );

      final social = planner.plan(
        DeliverableMatrixSpec.globalSocialPack.copyWith(
          hasSafeZoneVerified: true,
        ),
      );
      expect(
        social.variants.first.aspect.aspectRatio,
        DeliverableAspectRatio.widescreen16x9,
      );
      expect(
        social.variants.last.aspect.aspectRatio,
        DeliverableAspectRatio.portrait4x5,
      );
      final ranks = [for (final item in social.variants) item.priorityRank];
      expect(ranks, [for (var i = 1; i <= 12; i++) i]);
    });

    test('shuffled dimension lists yield byte-identical JSON and Markdown', () {
      final aspects = [
        DeliverableAspectSpec.portrait1080x1350,
        DeliverableAspectSpec.widescreen1080p,
        DeliverableAspectSpec.square1080,
        DeliverableAspectSpec.vertical1080x1920,
      ];
      final subtitles = [
        DeliverableSubtitleVariant.burnedIn('zh-CN'),
        DeliverableSubtitleVariant.burnedIn('en-US'),
        DeliverableSubtitleVariant.burnedIn('ja-JP'),
      ];
      final canonical = planner.plan(
        DeliverableMatrixSpec.globalSocialPack.copyWith(
          hasSafeZoneVerified: true,
        ),
      );
      final shuffled = planner.plan(
        DeliverableMatrixSpec(
          presetId: 'global_social_pack',
          displayName: 'Global Social Pack',
          aspects: aspects,
          subtitleVariants: subtitles,
          audioMixes: const [DeliverableAudioMix.fullMix],
          watermarkModes: const [DeliverableWatermarkMode.none],
          namingTemplate: kDefaultDeliverableNamingTemplate,
          ext: DeliverableOutputExtension.mp4,
          projectName: kCatalogProjectName,
          deliveryDate: kCatalogDeliveryDate,
          durationSeconds: kCatalogDurationSeconds,
          versionTag: kCatalogVersionTag,
          hasSafeZoneVerified: true,
          availableLocales: const ['zh-CN', 'en-US', 'ja-JP'],
        ),
      );
      expect(
        shuffled.toCanonicalJsonString(),
        canonical.toCanonicalJsonString(),
      );
      expect(shuffled.toMarkdown(), canonical.toMarkdown());
      expect(shuffled, canonical);
    });
  });

  group('Markdown export', () {
    test(
      'emits a deterministic checklist table with overview and diagnostics',
      () {
        final plan = planner.plan(_singleVariantSpec());
        final markdown = plan.toMarkdown();
        expect(markdown, startsWith('# Deliverable Matrix Plan\n'));
        expect(markdown, contains('## Overview'));
        expect(markdown, contains('- Dispatch: **READY**'));
        expect(markdown, contains('## Deliverables'));
        expect(
          markdown,
          contains(
            '| Rank | Priority | File name | Aspect | Language / Subtitle | '
            'Audio | Watermark | Est. size (MB) | Est. render (s) | Status |',
          ),
        );
        expect(
          markdown,
          contains(
            '| 1 | 10 | sample_project_16x9_none_full_mix_2026-01-01.mp4 | '
            '16:9 Widescreen 1920x1080 | none / Clean feed | Full mix | '
            'No watermark | 59.6484375 | 60.0 | READY |',
          ),
        );
        expect(markdown, contains('## Diagnostics'));
        expect(markdown, contains('No issues detected.'));
        expect(markdown, endsWith('No issues detected.\n'));
        expect(plan.toMarkdown(), markdown);

        final blocked = planner.plan(
          _customSpec(projectName: '', deliveryDate: ''),
        );
        final blockedMd = blocked.toMarkdown();
        expect(blockedMd, contains('- Dispatch: **BLOCKED**'));
        expect(blockedMd, contains('### 1. [BLOCKER]'));
        expect(blockedMd, contains('MISSING_PROJECT_NAME'));
        expect(blockedMd, contains('MISSING_DELIVERY_DATE'));
        expect(blocked.toMarkdown(), blockedMd);
      },
    );
  });
}

DeliverableMatrixSpec _singleVariantSpec() {
  return _customSpec(
    subtitleVariants: [DeliverableSubtitleVariant.cleanFeed()],
    hasSafeZoneVerified: true,
  );
}

DeliverableMatrixSpec _customSpec({
  String displayName = 'Custom Pack',
  List<DeliverableAspectSpec>? aspects,
  List<DeliverableSubtitleVariant>? subtitleVariants,
  List<DeliverableAudioMix> audioMixes = const [DeliverableAudioMix.fullMix],
  List<DeliverableWatermarkMode> watermarkModes = const [
    DeliverableWatermarkMode.none,
  ],
  List<DeliverableFilterRule> filterRules = const [],
  String? namingTemplate,
  DeliverableOutputExtension ext = DeliverableOutputExtension.mp4,
  String projectName = kCatalogProjectName,
  String deliveryDate = kCatalogDeliveryDate,
  double durationSeconds = kCatalogDurationSeconds,
  int sourceWidth = kCatalogSourceWidth,
  int sourceHeight = kCatalogSourceHeight,
  double sourceFps = kCatalogSourceFps,
  String? versionTag = kCatalogVersionTag,
  bool hasSafeZoneVerified = true,
  List<String>? availableLocales,
}) {
  return DeliverableMatrixSpec(
    displayName: displayName,
    aspects: aspects ?? [DeliverableAspectSpec.widescreen1080p],
    subtitleVariants:
        subtitleVariants ?? [DeliverableSubtitleVariant.cleanFeed()],
    audioMixes: audioMixes,
    watermarkModes: watermarkModes,
    filterRules: filterRules,
    namingTemplate: namingTemplate,
    ext: ext,
    projectName: projectName,
    deliveryDate: deliveryDate,
    durationSeconds: durationSeconds,
    sourceWidth: sourceWidth,
    sourceHeight: sourceHeight,
    sourceFps: sourceFps,
    versionTag: versionTag,
    hasSafeZoneVerified: hasSafeZoneVerified,
    availableLocales: availableLocales,
  );
}

void _expectCanonicalRoundTrip<T>(
  String encoded,
  T Function(Object? json) fromJson,
  String Function(T value) toString,
) {
  final once = fromJson(jsonDecode(encoded));
  expect(toString(once), encoded);
  final twice = fromJson(jsonDecode(toString(once)));
  expect(toString(twice), encoded);
}

void _expectLexicographicKeys(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((key) => '$key').toList();
    final sorted = [...keys]..sort();
    expect(keys, sorted);
    for (final entry in value.values) {
      _expectLexicographicKeys(entry);
    }
  } else if (value is List) {
    for (final item in value) {
      _expectLexicographicKeys(item);
    }
  }
}
