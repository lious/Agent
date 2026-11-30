"""4.61 official Linux BiRefNet general runtime / V-011 probe checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-birefnet-general-linux-runtime-v1'
LIB = ROOT / 'packages/studio_image_editor'
PIN_SHA = '9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154'
SOURCE_SHA = '847fd9c325820b8b1649306d9f5afe0daf937f39'
PACK_SHA = '6a62b7dcfa18a3829087877fb16c8006831e4220'
V011_RA = (
    '可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；'
    '填充审片中位≥3.5/5；所有处理网络调用=0。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '6d12f87e401dad174b14c016da5f7883398186df'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
)
ARTIFACT = Path(
    '/workspace/studio-model-packs/birefnet-general@1.0.0/'
    'versions/1.0.0/model.safetensors'
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class BirefnetGeneralLinuxRuntimeTests(unittest.TestCase):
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
            ROOT / 'docs/studio/spec/s10-birefnet-general-linux-runtime-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0344-s10-birefnet-general-linux-runtime.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/erase/birefnet_linux_runtime.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/birefnet/run_probe.py').read_text()
        cls.runner = (ROOT / 'tools/spikes/birefnet/studio_birefnet_run.py').read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v011(self):
        self.assertEqual(self.contract['increment'], '4.61')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['birefnetSourceRevision'], SOURCE_SHA)
        self.assertEqual(self.contract['packSourceRevision'], PACK_SHA)
        self.assertEqual(self.contract['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.contract['inputSize'], 1024)
        self.assertEqual(self.contract['backend'], 'cpu')
        self.assertTrue(self.contract['weightsOnly'])
        self.assertFalse(self.contract['trustRemoteCodeUsed'])
        self.assertFalse(self.contract['fromPretrainedUsed'])
        self.assertFalse(self.contract['bbPretrained'])
        self.assertTrue(self.contract['loadsInstalledOfficialPack'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertFalse(self.contract['secondDownloaderInvented'])
        self.assertFalse(self.contract['weightsReDownloadedInThisSlice'])
        self.assertFalse(self.contract['refineForegroundUsed'])
        self.assertFalse(self.contract['officialOnnxUsedAsRunPath'])
        self.assertEqual(self.contract['conversionRoute'], 'none')
        self.assertFalse(self.contract['cudaClaimed'])
        self.assertFalse(self.contract['coremlClaimed'])
        self.assertFalse(self.contract['lamaPinnedInThisSlice'])
        self.assertFalse(self.contract['birefnetHrOrLiteOrMattingVariantUsed'])
        self.assertFalse(self.contract['unofficialQuantizationUsed'])
        self.assertFalse(self.contract['binaryMaskTreatedAsMatting'])
        self.assertFalse(self.contract['backgroundFilled'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['birefnetRuntimeOpened'])
        self.assertFalse(self.contract['proposeSmartMaskWiringOpened'])
        self.assertFalse(self.contract['proposeMattingWiringOpened'])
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
        self.assertTrue(
            self.i043['implementedScope'].startswith(prev['implementedScope'])
        )
        self.assertTrue(
            self.i043['remainingScope'].startswith(prev['remainingScope'])
        )
        vprev = next(item for item in before['tasks'] if item['id'] == 'V-011')
        self.assertEqual(
            self.v011['remainingAcceptance'],
            vprev['remainingAcceptance'],
        )

    def test_untouched_task_remaining_fields_keep_4_60_text(self):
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
            'ROOT / "docs/implementation/evidence/s10-birefnet-general-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_medians(self):
        self.assertEqual(self.report['runnerCode'], 'OK')
        self.assertEqual(self.report['lockedRegionPixelChange'], 0)
        self.assertTrue(self.report['lockedRegionMet'])
        self.assertEqual(self.report['offlineNetworkRequestCount'], 0)
        self.assertTrue(self.report['offlineNetworkMet'])
        self.assertTrue(self.report['officialInterpolateBackAppliedNonsquare'])
        self.assertEqual(self.report['nonsquareInputSize'], [1024, 1024])
        self.assertEqual(self.report['nonsquareOriginalSize'], [320, 200])
        self.assertFalse(self.report['v011RemainingAcceptanceMet'])
        self.assertFalse(self.report['iouMedianInvented'])
        self.assertFalse(self.report['fillReviewMedianInvented'])
        self.assertFalse(self.report['constructedFixtureIouIsOfficialMedian'])
        self.assertEqual(self.report['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.report['sourceRevision'], SOURCE_SHA)
        self.assertFalse(self.report['trustRemoteCodeUsed'])
        self.assertFalse(self.report['fromPretrainedUsed'])
        self.assertFalse(self.report['refineForegroundUsed'])
        self.assertFalse(self.report['officialOnnxUsedAsRunPath'])

    def test_runner_uses_official_cpu_flags_and_does_not_use_trust_remote_code(self):
        self.assertIn('load_file', self.runner)
        self.assertIn('check_state_dict', self.runner)
        self.assertIn('bb_pretrained=False', self.runner)
        self.assertIn('align_corners=True', self.runner)
        self.assertNotIn('trust_remote_code=True', self.runner)
        self.assertNotIn('from_pretrained(', self.runner)
        self.assertIn(SOURCE_SHA, self.runtime)
        self.assertIn('MODEL_ABI_UNVERIFIED', self.runtime)
        self.assertIn('MODEL_NOT_INSTALLED', self.plan)
        self.assertIn(V011_RA, self.adr)
        self.assertIn(V011_RA, self.plan)
        self.assertIn('trust_remote_code', self.plan)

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
            'birefnet-general@1.0.0',
        ):
            self.assertTrue((packs / name / 'current').is_file(), name)
        self.assertEqual(ARTIFACT.stat().st_size, 444473596)
        self.assertEqual(sha256(ARTIFACT), PIN_SHA)


if __name__ == '__main__':
    unittest.main()
