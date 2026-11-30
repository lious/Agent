"""4.59 official Linux SAM 2.1 Hiera Tiny runtime / V-012 probe checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-sam2.1-hiera-tiny-linux-runtime-v1'
LIB = ROOT / 'packages/studio_video_tools'
PIN_SHA = '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69'
SOURCE_SHA = '2b90b9f5ceec907a1c18123530e92e794ad901a4'
PACK_SHA = 'aa9b8722d0585b661ded4b3dff1bd103540554ae'
V012_RA = (
    '可见标注帧IoU中位目标≥0.75、身份切换=0；'
    '时序补全人评≥3.5/5；切镜不传播、锁mask不改；未过高级补全明确no-go。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '3d2036a5e60ba1849e1ac36184e181c364e514f3'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-043', 'V-011', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class Sam21HieraTinyLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'v012-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i044 = next(item for item in cls.status['tasks'] if item['id'] == 'I-044')
        cls.v012 = next(item for item in cls.status['tasks'] if item['id'] == 'V-012')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-sam2.1-hiera-tiny-linux-runtime-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0342-s10-sam2.1-hiera-tiny-linux-runtime.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/tracking/sam21_linux_runtime.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/sam2/run_probe.py').read_text()
        cls.runner = (ROOT / 'tools/spikes/sam2/studio_sam21_run.py').read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v012(self):
        self.assertEqual(self.contract['increment'], '4.59')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['sam2SourceRevision'], SOURCE_SHA)
        self.assertEqual(self.contract['packSourceRevision'], PACK_SHA)
        self.assertEqual(self.contract['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.contract['modelType'], 'sam2.1_hiera_tiny')
        self.assertEqual(self.contract['modelCfg'], 'configs/sam2.1/sam2.1_hiera_t.yaml')
        self.assertEqual(self.contract['imageSize'], 1024)
        self.assertEqual(self.contract['backend'], 'cpu')
        self.assertTrue(self.contract['weightsOnly'])
        self.assertFalse(self.contract['officialLoadUsedTorchLoadWithoutWeightsOnly'])
        self.assertTrue(self.contract['loadsInstalledOfficialPack'])
        self.assertFalse(self.contract['weightsReDownloadedInThisSlice'])
        self.assertFalse(self.contract['officialOnnxUsedAsRunPath'])
        self.assertFalse(self.contract['cudaClaimed'])
        self.assertFalse(self.contract['coremlClaimed'])
        self.assertFalse(self.contract['sam20CheckpointUsed'])
        self.assertFalse(self.contract['sam3Used'])
        self.assertFalse(self.contract['fromPretrainedUsed'])
        self.assertFalse(self.contract['birefnetPinnedInThisSlice'])
        self.assertFalse(self.contract['lamaPinnedInThisSlice'])
        self.assertFalse(self.contract['bboxTreatedAsStableRepair'])
        self.assertFalse(self.contract['temporalInpaintOpened'])
        self.assertFalse(self.contract['maskTrackServicePropagateMemoryRewritten'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['sam2LinuxRuntimeOpened'])
        self.assertFalse(self.contract['v012Passed'])
        self.assertFalse(self.contract['v012RemainingAcceptanceMet'])
        self.assertFalse(self.contract['iouMedianInvented'])
        self.assertFalse(self.contract['identitySwitchFieldMeasurementInvented'])
        self.assertFalse(self.contract['temporalInpaintReviewMedianInvented'])
        self.assertTrue(self.contract['i044RemainsPartial'])
        self.assertTrue(self.contract['v012RemainsBlocked'])
        self.assertTrue(self.contract['i044RemainingAcceptanceUnchanged'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.i044['status'], 'partial')
        self.assertFalse(self.i044['fullTaskComplete'])
        self.assertEqual(self.v012['status'], 'blocked')
        self.assertFalse(self.v012['fullTaskComplete'])
        self.assertEqual(self.v012['remainingAcceptance'], V012_RA)
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_i044_remaining_acceptance_stays_historically_non_empty(self):
        import subprocess
        before = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
                text=True,
            )
        )
        prev = next(item for item in before['tasks'] if item['id'] == 'I-044')
        self.assertTrue(prev['remainingAcceptance'])
        self.assertEqual(
            self.i044['remainingAcceptance'],
            prev['remainingAcceptance'],
        )
        self.assertTrue(self.i044['implementedScope'].startswith(prev['implementedScope']))
        self.assertTrue(self.i044['remainingScope'].startswith(prev['remainingScope']))
        vprev = next(item for item in before['tasks'] if item['id'] == 'V-012')
        self.assertEqual(
            self.v012['remainingAcceptance'],
            vprev['remainingAcceptance'],
        )

    def test_untouched_task_remaining_fields_keep_4_58_text(self):
        import subprocess
        before = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
                text=True,
            )
        )
        before_by = {item['id']: item for item in before['tasks']}
        after_by = {item['id']: item for item in self.status['tasks']}
        fields = (
            'remainingAcceptance',
            'remainingScope',
            'implementedScope',
            'status',
            'evidence',
            'blockers',
        )
        for task_id in UNTOUCHED:
            for field in fields:
                self.assertEqual(
                    after_by[task_id].get(field),
                    before_by[task_id].get(field),
                    f'{task_id}.{field} changed',
                )

    def test_probe_writes_only_the_report_path(self):
        self.assertIn('--report', self.probe)
        self.assertIn('Does not also write in-tree evidence', self.probe)
        self.assertNotIn(
            'ROOT / "docs/implementation/evidence/s10-sam2.1-hiera-tiny-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_medians(self):
        self.assertEqual(self.report['runnerCode'], 'OK')
        self.assertTrue(self.report['cutClearedMemory'])
        self.assertFalse(self.report['identityInheritedAcrossCut'])
        self.assertEqual(self.report['postCutObjectIds'], [])
        self.assertTrue(self.report['cutDoesNotPropagateIdentityMet'])
        self.assertEqual(self.report['lockedRegionPixelChange'], 0)
        self.assertTrue(self.report['lockedRegionMet'])
        self.assertEqual(self.report['offlineNetworkRequestCount'], 0)
        self.assertTrue(self.report['offlineNetworkMet'])
        self.assertFalse(self.report['v012RemainingAcceptanceMet'])
        self.assertFalse(self.report['v012Passed'])
        self.assertFalse(self.report['iouMedianInvented'])
        self.assertFalse(self.report['identitySwitchFieldMeasurementInvented'])
        self.assertFalse(self.report['temporalInpaintReviewMedianInvented'])
        self.assertFalse(self.report['constructedFixtureIouIsOfficialMedian'])
        self.assertEqual(self.report['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.report['sourceRevision'], SOURCE_SHA)
        self.assertTrue(self.report['weightsOnly'])
        self.assertFalse(self.report['cudaUsed'])
        self.assertFalse(self.report['sam20CheckpointUsed'])
        self.assertTrue(self.report['fillHolesPostprocessSkipped'])

    def test_runner_uses_official_cpu_flags_and_video_predictor(self):
        self.assertIn('weights_only=True', self.runner)
        self.assertIn('build_sam2_video_predictor', self.runner)
        self.assertIn('propagate_in_video', self.runner)
        self.assertIn('reset_state', self.runner)
        self.assertIn('configs/sam2.1/sam2.1_hiera_t.yaml', self.runner)
        self.assertNotIn('from_pretrained(', self.runner)
        self.assertNotIn('build_sam2_video_predictor_hf', self.runner)
        self.assertIn(SOURCE_SHA, self.runtime)
        self.assertIn('MODEL_ABI_UNVERIFIED', self.runtime)
        self.assertIn('MODEL_NOT_INSTALLED', self.plan)
        self.assertIn(V012_RA, self.adr)
        self.assertIn(V012_RA, self.plan)
        self.assertIn('sam2_hiera_tiny.pt', self.plan)
        self.assertIn('072824', self.adr)

    def test_license_core_and_gitignore_and_previous_packs_remain(self):
        self.assertEqual(
            sha256(ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'),
            LICENSE_CORE_SHA,
        )
        ignore = (ROOT / '.gitignore').read_text()
        for pattern in ('*.onnx', '*.pt', '*.pth', '*.safetensors'):
            self.assertIn(pattern, ignore)
        packs = Path('/workspace/studio-model-packs')
        for name in (
            'whisper-base@1.0.0',
            'demucs-htdemucs@1.0.0',
            'realesrgan-x4plus@1.0.0',
            'kokoro-82m@1.0.0',
            'cosyvoice2-0.5b@1.0.0',
            'mobilesam-vit-t@1.0.0',
            'sam2.1-hiera-tiny@1.0.0',
        ):
            self.assertTrue((packs / name / 'current').is_file(), name)
        artifact = packs / 'sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt'
        self.assertEqual(artifact.stat().st_size, 156008466)
        self.assertEqual(sha256(artifact), PIN_SHA)


if __name__ == '__main__':
    unittest.main()
