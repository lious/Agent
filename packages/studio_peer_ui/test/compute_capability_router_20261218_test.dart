import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';

void main() {
  group('ComputeCapabilityRouter (XD10 pure-Dart capability routing)', () {
    test(
      'deterministically selects peerOffload by hardware priority, lowest activeJobs, then peerId',
      () {
        const peers = [
          ComputePeerCapabilityProfile(
            peerId: 'peer-cpu-idle',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: false,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 2,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'peer-hw-busy',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            activeJobs: 2,
            maxConcurrentJobs: 4,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'peer-hw-b',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            activeJobs: 1,
            maxConcurrentJobs: 4,
          ),
          ComputePeerCapabilityProfile(
            peerId: 'peer-hw-a',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            activeJobs: 1,
            maxConcurrentJobs: 4,
          ),
        ];

        final decision = ComputeCapabilityRouter.routeJob(
          localRole: ComputeSessionRole.coordinator,
          requirement: const ComputeJobRequirement(
            jobId: 'job-1',
            preferHardwareLane: true,
            allowCpuFallback: true,
          ),
          peers: peers,
        );

        expect(decision.executionMode, ComputeExecutionMode.peerOffload);
        expect(decision.selectedPeerId, 'peer-hw-a');
        expect(decision.selectedLane, 'lgplHardware');
        expect(decision.directRtcAvailable, isFalse);
        expect(decision.fallbackCode, isNull);
        expect(decision.fallbackReason, isNull);
      },
    );

    test(
      'falls back to remote lgplCpuFallback when allowed, or localFallback(noEligibleCapability) when disallowed',
      () {
        const cpuOnlyPeers = [
          ComputePeerCapabilityProfile(
            peerId: 'peer-cpu-1',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: false,
            hasLgplCpuLane: true,
            activeJobs: 0,
            maxConcurrentJobs: 2,
          ),
        ];

        final cpuRemote = ComputeCapabilityRouter.routeJob(
          localRole: ComputeSessionRole.coordinator,
          requirement: const ComputeJobRequirement(
            jobId: 'job-cpu-ok',
            preferHardwareLane: true,
            allowCpuFallback: true,
          ),
          peers: cpuOnlyPeers,
        );
        expect(cpuRemote.executionMode, ComputeExecutionMode.peerOffload);
        expect(cpuRemote.selectedPeerId, 'peer-cpu-1');
        expect(cpuRemote.selectedLane, 'lgplCpuFallback');
        expect(cpuRemote.directRtcAvailable, isFalse);

        final strictHwOnly = ComputeCapabilityRouter.routeJob(
          localRole: ComputeSessionRole.coordinator,
          requirement: const ComputeJobRequirement(
            jobId: 'job-hw-strict',
            preferHardwareLane: true,
            allowCpuFallback: false,
          ),
          peers: cpuOnlyPeers,
        );
        expect(strictHwOnly.executionMode, ComputeExecutionMode.localFallback);
        expect(strictHwOnly.selectedPeerId, isNull);
        expect(strictHwOnly.selectedLane, 'localCpu');
        expect(strictHwOnly.directRtcAvailable, isFalse);
        expect(
          strictHwOnly.fallbackCode,
          ComputeFallbackCode.noEligibleCapability,
        );
        expect(strictHwOnly.fallbackReason, isNotEmpty);
      },
    );

    test(
      'rejects GPL-blocked peers honestly with localFallback(lgplPolicyBlocked)',
      () {
        const gplPeers = [
          ComputePeerCapabilityProfile(
            peerId: 'peer-gpl-tainted',
            online: true,
            acceptsRemoteJobs: true,
            hasLgplHardwareLane: true,
            hasLgplCpuLane: true,
            gplBlocked: true,
            activeJobs: 0,
            maxConcurrentJobs: 2,
          ),
        ];

        final decision = ComputeCapabilityRouter.routeJob(
          localRole: ComputeSessionRole.coordinator,
          requirement: const ComputeJobRequirement(jobId: 'job-gpl-check'),
          peers: gplPeers,
        );

        expect(decision.executionMode, ComputeExecutionMode.localFallback);
        expect(decision.selectedPeerId, isNull);
        expect(decision.selectedLane, 'localCpu');
        expect(decision.directRtcAvailable, isFalse);
        expect(decision.fallbackCode, ComputeFallbackCode.lgplPolicyBlocked);
        expect(decision.fallbackReason, contains('LGPL'));
      },
    );

    test(
      'returns localFallback for standalone role and when no online worker has capacity',
      () {
        const healthyPeer = ComputePeerCapabilityProfile(
          peerId: 'peer-ok',
          online: true,
          acceptsRemoteJobs: true,
          hasLgplHardwareLane: true,
          hasLgplCpuLane: true,
          activeJobs: 0,
          maxConcurrentJobs: 2,
        );

        final standalone = ComputeCapabilityRouter.routeJob(
          localRole: ComputeSessionRole.standalone,
          requirement: const ComputeJobRequirement(jobId: 'job-standalone'),
          peers: const [healthyPeer],
        );
        expect(standalone.executionMode, ComputeExecutionMode.localFallback);
        expect(standalone.fallbackCode, ComputeFallbackCode.standaloneRole);
        expect(standalone.directRtcAvailable, isFalse);

        final offlineOrFull = ComputeCapabilityRouter.routeJob(
          localRole: ComputeSessionRole.coordinator,
          requirement: const ComputeJobRequirement(jobId: 'job-no-worker'),
          peers: const [
            ComputePeerCapabilityProfile(
              peerId: 'peer-offline',
              online: false,
              acceptsRemoteJobs: true,
              hasLgplHardwareLane: true,
              hasLgplCpuLane: true,
            ),
            ComputePeerCapabilityProfile(
              peerId: 'peer-saturated',
              online: true,
              acceptsRemoteJobs: true,
              hasLgplHardwareLane: true,
              hasLgplCpuLane: true,
              activeJobs: 1,
              maxConcurrentJobs: 1,
            ),
          ],
        );
        expect(offlineOrFull.executionMode, ComputeExecutionMode.localFallback);
        expect(offlineOrFull.fallbackCode, ComputeFallbackCode.noOnlineWorker);
        expect(offlineOrFull.directRtcAvailable, isFalse);
      },
    );

    test(
      'parses studio.hwCodecCapability.v1 advertisement into ComputePeerCapabilityProfile and enforces directRtcAvailable==false',
      () {
        const ad = <String, Object?>{
          'schema': 'studio.hwCodecCapability.v1',
          'deviceId': 'dev-linux-worker-1',
          'hasAnyRealDeviceVerification': false,
          'directRtcAvailable': false,
          'platforms': [
            <String, Object?>{
              'platform': 'linux',
              'maturity': 'planned',
              'lgplPolicyVerdict': 'lgplCpuFallback',
              'selectedEncoder': 'libopenh264',
              'refusalCode': null,
            },
          ],
        };

        final profile =
            ComputePeerCapabilityProfile.fromCapabilityAdvertisement(
              ad,
              online: true,
              acceptsRemoteJobs: true,
              activeJobs: 0,
              maxConcurrentJobs: 2,
            );

        expect(profile.peerId, 'dev-linux-worker-1');
        expect(profile.hasLgplHardwareLane, isFalse);
        expect(profile.hasLgplCpuLane, isTrue);
        expect(profile.gplBlocked, isFalse);
        expect(profile.realDeviceVerified, isFalse);

        final decision = ComputeCapabilityRouter.routeJob(
          localRole: ComputeSessionRole.coordinator,
          requirement: const ComputeJobRequirement(
            jobId: 'job-from-ad',
            preferHardwareLane: true,
            allowCpuFallback: true,
          ),
          peers: [profile],
        );
        expect(decision.executionMode, ComputeExecutionMode.peerOffload);
        expect(decision.selectedPeerId, 'dev-linux-worker-1');
        expect(decision.selectedLane, 'lgplCpuFallback');
        expect(decision.directRtcAvailable, isFalse);

        // Rejects forged directRtcAvailable=true advertisement.
        final forgedRtcAd = Map<String, Object?>.from(ad)
          ..['directRtcAvailable'] = true;
        expect(
          () => ComputePeerCapabilityProfile.fromCapabilityAdvertisement(
            forgedRtcAd,
            online: true,
            acceptsRemoteJobs: true,
          ),
          throwsFormatException,
        );
      },
    );
  });
}
