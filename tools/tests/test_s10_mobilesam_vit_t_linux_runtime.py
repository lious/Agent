"""4.57 official Linux MobileSAM vit_t runtime / V-011 probe checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-mobilesam-vit-t-linux-runtime-v1'
LIB = ROOT / 'packages/studio_image_editor'
PIN_SHA = '6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f'
SOURCE_SHA = 'f706ad9c4eb7f219c00d9050e46328518ffb65d2'
PACK_SHA = 'a509aac54fdd7af59f843135f2f7cee307283c88'
V011_RA = (
    '可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；'
    '填充审片中位≥3.5/5；所有处理网络调用=0。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '6766b5c3b20eb500d2c6289237235d78cd77bda5'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class MobilesamVitTLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'v011-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i043 = next(item for item in cls.status['tasks'] if item['id'] == 'I-043')
        cls.v011 = next(item for item in cls.status['tasks'] if item['id'] == 'V-011')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-mobilesam-vit-t-linux-runtime-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0340-s10-mobilesam-vit-t-linux-runtime.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/erase/mobilesam_linux_runtime.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/mobilesam/run_probe.py').read_text()
        cls.runner = (ROOT / 'tools/spikes/mobilesam/studio_mobilesam_run.py').read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v011(self):
        self.assertEqual(self.contract['increment'], '4.57')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['mobilesamSourceRevision'], SOURCE_SHA)
        self.assertEqual(self.contract['packSourceRevision'], PACK_SHA)
        self.assertEqual(self.contract['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.contract['modelType'], 'vit_t')
        self.assertEqual(self.contract['encoderImgSize'], 1024)
        self.assertEqual(self.contract['backend'], 'cpu')
        self.assertTrue(self.contract['weightsOnly'])
        self.assertTrue(self.contract['loadsInstalledOfficialPack'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertFalse(self.contract['secondDownloaderInvented'])
        self.assertFalse(self.contract['weightsReDownloadedInThisSlice'])
        self.assertFalse(self.contract['imageEncoderExported'])
        self.assertFalse(self.contract['officialOnnxExportsImageEncoder'])
        self.assertFalse(self.contract['officialOnnxUsedAsRunPath'])
        self.assertFalse(self.contract['cudaClaimed'])
        self.assertFalse(self.contract['coremlClaimed'])
        self.assertFalse(self.contract['sam2PinnedInThisSlice'])
        self.assertFalse(self.contract['birefnetPinnedInThisSlice'])
        self.assertFalse(self.contract['lamaPinnedInThisSlice'])
        self.assertFalse(self.contract['readmeTimingsExtrapolatedToMobile'])
        self.assertFalse(self.contract['binaryMaskTreatedAsMatting'])
        self.assertFalse(self.contract['backgroundFilled'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['mobilesamRuntimeOpened'])
        self.assertFalse(self.contract['v011Passed'])
        self.assertFalse(self.contract['v011RemainingAcceptanceMet'])
        self.assertFalse(self.contract['iouMedianInvented'])
        self.assertFalse(self.contract['fillReviewMedianInvented'])
        self.assertTrue(self.contract['i043RemainsPartial'])
        self.assertTrue(self.contract['v011RemainsBlocked'])
        self.assertTrue(self.contract['i043RemainingAcceptanceUnchanged'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.i043['status'], 'partial')
        self.assertFalse(self.i043['fullTaskComplete'])
        self.assertEqual(self.v011['status'], 'blocked')
        self.assertFalse(self.v011['fullTaskComplete'])
        self.assertEqual(self.v011['remainingAcceptance'], V011_RA)
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_i043_remaining_acceptance_stays_historically_non_empty(self):
        import subprocess
        before = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
                text=True,
            )
        )
        prev = next(item for item in before['tasks'] if item['id'] == 'I-043')
        self.assertTrue(prev['remainingAcceptance'])
        self.assertEqual(
            self.i043['remainingAcceptance'],
            prev['remainingAcceptance'],
        )

    def test_untouched_task_remaining_fields_keep_4_56_text(self):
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
            'ROOT / "docs/implementation/evidence/s10-mobilesam-vit-t-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_medians(self):
        self.assertEqual(self.report['runnerCode'], 'OK')
        self.assertEqual(self.report['lockedRegionPixelChange'], 0)
        self.assertTrue(self.report['lockedRegionMet'])
        self.assertEqual(self.report['offlineNetworkRequestCount'], 0)
        self.assertTrue(self.report['offlineNetworkMet'])
        self.assertTrue(self.report['paddingInverseAppliedNonsquare'])
        self.assertEqual(self.report['nonsquareInputSize'], [640, 1024])
        self.assertEqual(self.report['nonsquareOriginalSize'], [200, 320])
        self.assertTrue(self.report['nonsquareWasPadded'])
        self.assertFalse(self.report['v011RemainingAcceptanceMet'])
        self.assertFalse(self.report['iouMedianInvented'])
        self.assertFalse(self.report['fillReviewMedianInvented'])
        self.assertFalse(self.report['constructedFixtureIouIsOfficialMedian'])
        self.assertEqual(self.report['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.report['sourceRevision'], SOURCE_SHA)
        self.assertFalse(self.report['imageEncoderExported'])
        self.assertFalse(self.report['officialOnnxUsedAsRunPath'])

    def test_runner_uses_official_cpu_flags_and_complete_encoder_decoder(self):
        self.assertIn('weights_only=WEIGHTS_ONLY', self.runner)
        self.assertIn('build_sam_vit_t', self.runner)
        self.assertIn('SamPredictor', self.runner)
        self.assertIn(SOURCE_SHA, self.runtime)
        self.assertIn('MODEL_ABI_UNVERIFIED', self.runtime)
        self.assertIn('MODEL_NOT_INSTALLED', self.plan)
        self.assertIn(V011_RA, self.adr)
        self.assertIn('the image encoder cannot be treated as', self.plan.lower())
        self.assertIn('already exported', self.plan.lower())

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
        ):
            self.assertTrue((packs / name / 'current').is_file(), name)
        artifact = packs / 'mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt'
        self.assertEqual(artifact.stat().st_size, 40728226)
        self.assertEqual(sha256(artifact), PIN_SHA)


if __name__ == '__main__':
    unittest.main()
