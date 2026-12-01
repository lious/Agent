"""4.63 official Linux LaMa big runtime / V-011 probe checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-lama-big-linux-runtime-v1'
LIB = ROOT / 'packages/studio_image_editor'
PIN_SHA = 'f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6'
SOURCE_SHA = '786f5936b27fb3dacd2b1ad799e4de968ea697e7'
ARTIFACT_SHA = '05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9'
V011_RA = (
    '可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；'
    '填充审片中位≥3.5/5；所有处理网络调用=0。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = 'f52c0a8f9d5d1f3d2dbb0301c8572d155571ea43'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
)
ARTIFACT = Path(
    '/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip'
)
WRAPPER = Path('/workspace/toolchains/lama-runtime/bin/studio-lama-run')


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class LamaBigLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'probe-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i043 = next(item for item in cls.status['tasks'] if item['id'] == 'I-043')
        cls.v011 = next(item for item in cls.status['tasks'] if item['id'] == 'V-011')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-lama-big-linux-runtime-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0346-s10-lama-big-linux-runtime.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/erase/lama_linux_runtime.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/lama/run_probe.py').read_text()
        cls.runner = (ROOT / 'tools/spikes/lama/studio_lama_run.py').read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v011(self):
        self.assertEqual(self.contract['increment'], '4.63')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['lamaSourceRevision'], SOURCE_SHA)
        self.assertEqual(self.contract['artifactRevision'], ARTIFACT_SHA)
        self.assertEqual(self.contract['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.contract['padModulo'], 8)
        self.assertEqual(self.contract['backend'], 'cpu')
        self.assertFalse(self.contract['weightsOnly'])
        self.assertFalse(self.contract['trustRemoteCodeUsed'])
        self.assertFalse(self.contract['fromPretrainedUsed'])
        self.assertFalse(self.contract['yamlEvalUsed'])
        self.assertFalse(self.contract['omegaConfInterpolationUsedAsArchitectureSource'])
        self.assertTrue(self.contract['loadsInstalledOfficialPack'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertFalse(self.contract['secondDownloaderInvented'])
        self.assertFalse(self.contract['weightsReDownloadedInThisSlice'])
        self.assertFalse(self.contract['bestCkptRenamedToLastCkpt'])
        self.assertFalse(self.contract['refinePredictUsed'])
        self.assertFalse(self.contract['officialOnnxUsedAsRunPath'])
        self.assertEqual(self.contract['conversionRoute'], 'none')
        self.assertFalse(self.contract['cudaClaimed'])
        self.assertFalse(self.contract['coremlClaimed'])
        self.assertFalse(self.contract['unofficialQuantizationUsed'])
        self.assertFalse(self.contract['binaryMaskTreatedAsMatting'])
        self.assertFalse(self.contract['mattingTreatedAsBackgroundFill'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['lamaRuntimeOpened'])
        self.assertFalse(self.contract['proposeSmartMaskWiringOpened'])
        self.assertFalse(self.contract['proposeMattingWiringOpened'])
        self.assertFalse(self.contract['removeAndFillWiringOpened'])
        self.assertFalse(self.contract['i045Started'])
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

    def test_untouched_task_remaining_fields_keep_4_62_text(self):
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
            'ROOT / "docs/implementation/evidence/s10-lama-big-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_medians(self):
        self.assertEqual(self.report['runnerCode'], 'OK')
        self.assertEqual(self.report['lockedRegionPixelChange'], 0)
        self.assertTrue(self.report['lockedRegionMet'])
        self.assertEqual(self.report['unmaskedPixelChange'], 0)
        self.assertTrue(self.report['unmaskedPixelChangeMet'])
        self.assertGreater(self.report['maskedDeltaVsHole'], 0)
        self.assertGreater(self.report['rectMaskedDeltaVsHole'], 0)
        self.assertFalse(self.report['hasNan'])
        self.assertTrue(self.report['validUint8Range'])
        self.assertTrue(self.report['maskedRegionFilled'])
        self.assertEqual(self.report['offlineNetworkRequestCount'], 0)
        self.assertTrue(self.report['offlineNetworkMet'])
        self.assertTrue(self.report['officialUnpadAppliedRect'])
        self.assertTrue(self.report['unpadExactInputDimensions'])
        self.assertEqual(self.report['rectOriginalSize'], [250, 185])
        self.assertEqual(self.report['rectPaddedSize'], [256, 192])
        self.assertEqual(self.report['rectOutputSize'], [250, 185])
        self.assertFalse(self.report['v011RemainingAcceptanceMet'])
        self.assertFalse(self.report['iouMedianInvented'])
        self.assertFalse(self.report['fillReviewMedianInvented'])
        self.assertFalse(self.report['constructedFixtureIsOfficialGold'])
        self.assertEqual(self.report['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.report['sourceRevision'], SOURCE_SHA)
        self.assertFalse(self.report['weightsOnly'])
        self.assertEqual(self.report['missingKeys'], [])
        self.assertEqual(self.report['unexpectedKeys'], [])
        self.assertFalse(self.report['trustRemoteCodeUsed'])
        self.assertFalse(self.report['fromPretrainedUsed'])
        self.assertFalse(self.report['refinePredictUsed'])
        self.assertFalse(self.report['onnxOrCoremlConversionOpened'])
        self.assertFalse(self.report['i045Started'])
        self.assertFalse(self.report['bestCkptRenamedToLastCkpt'])

    def test_runner_uses_official_cpu_flags_and_discloses_weights_only_false(self):
        self.assertIn('weights_only=False', self.runner)
        self.assertIn('FFCResNetGenerator', self.runner)
        self.assertIn('pad_img_to_modulo', self.runner)
        self.assertIn('PAD_MODULO = 8', self.runner)
        self.assertIn('best.ckpt', self.runner)
        self.assertIn('bestCkptRenamedToLastCkpt', self.runner)
        self.assertIn('yaml.safe_load', self.runner)
        self.assertNotIn('yaml.load(', self.runner.replace('yaml.safe_load', ''))
        self.assertNotIn('trust_remote_code=True', self.runner)
        self.assertNotIn('from_pretrained(', self.runner)
        self.assertIn(SOURCE_SHA, self.runtime)
        self.assertIn('officialLamaWeightsOnly = false', self.runtime)
        self.assertIn('MODEL_ABI_UNVERIFIED', self.runtime)
        self.assertIn('MODEL_NOT_INSTALLED', self.plan)
        self.assertIn(V011_RA, self.adr)
        self.assertIn(V011_RA, self.plan)
        self.assertIn('weights_only=False', self.adr)
        self.assertIn('does not rename', self.adr)

    def test_license_core_and_gitignore_and_previous_packs_remain(self):
        self.assertEqual(
            sha256(ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'),
            LICENSE_CORE_SHA,
        )
        ignore = (ROOT / '.gitignore').read_text()
        for pattern in ('*.ckpt', '*.onnx', '*.pt', '*.pth', '*.safetensors'):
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
            'lama-big@1.0.0',
        ):
            self.assertTrue((packs / name / 'current').is_file(), name)
        self.assertEqual(ARTIFACT.stat().st_size, 381428720)
        self.assertEqual(sha256(ARTIFACT), PIN_SHA)
        self.assertTrue(WRAPPER.is_file())
        self.assertEqual(self.contract['missingKeys'], [])
        self.assertEqual(self.contract['unexpectedKeys'], [])
        self.assertTrue(self.contract['loadStateDictStrict'])


if __name__ == '__main__':
    unittest.main()
