"""4.69 official Linux YuE2 runtime / V-018 probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-yue2-3b-linux-runtime-v1'
LIB = ROOT / 'packages/studio_generation'
CATALOG_SHA = (
    '4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0'
)
SOURCE_SHA = '1116bea76032bee5668e5f097294d082fa0b84f0'
V018_RA = (
    '3份plan可roundtrip无字段丢失；3段生成至少2段审听≥3.5/5；'
    '分轨SR/时码对齐；缺许可默认警告而非商业硬阻。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '004b63aaf646477c14740ab3a813164deaf11cab'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011', 'V-008', 'I-030', 'I-041', 'V-016',
    'V-017',
)
PACK = Path(
    '/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0'
)
WRAPPER = Path('/workspace/toolchains/yue2-runtime/bin/studio-yue2-run')
SOURCE = Path('/workspace/toolchains/yue2-src')


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class Yue23bLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'probe-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.v017 = next(item for item in cls.status['tasks'] if item['id'] == 'V-017')
        cls.v018 = next(item for item in cls.status['tasks'] if item['id'] == 'V-018')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-yue2-3b-linux-runtime-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0352-s10-yue2-3b-linux-runtime.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/music/yue2_linux_runtime.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/yue2/run_probe.py').read_text()
        cls.runner = (ROOT / 'tools/spikes/yue2/studio_yue2_run.py').read_text()
        cls.gitignore = (ROOT / '.gitignore').read_text()
        cls.reviews = (EV / 'reviews.md').read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v018(self):
        self.assertEqual(self.contract['increment'], '4.69')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['yue2SourceRevision'], SOURCE_SHA)
        self.assertEqual(self.contract['yue2InferVersion'], '0.1.6')
        self.assertEqual(
            self.contract['yue2Repo'],
            'https://github.com/multimodal-art-projection/YuE',
        )
        self.assertEqual(self.contract['packDigestSha256'], CATALOG_SHA)
        self.assertEqual(self.contract['packSizeBytes'], 7827121998)
        self.assertEqual(self.contract['dartClass'], 'Yue2LinuxRuntime')
        self.assertEqual(self.contract['backend'], 'cpu')
        self.assertFalse(self.contract['cudaUsed'])
        self.assertEqual(self.contract['officialModelDtype'], 'bfloat16')
        self.assertEqual(self.contract['officialVaeDtype'], 'float32')
        self.assertTrue(self.contract['dtypeIsOfficialPreset'])
        self.assertEqual(self.contract['odeSteps'], 32)
        self.assertEqual(self.contract['sampleRate'], 48000)
        self.assertFalse(self.contract['trustRemoteCodeUsed'])
        self.assertTrue(self.contract['sourceModulesFromPinnedTree'])
        self.assertEqual(self.contract['planRoundtripCount'], 3)
        self.assertEqual(self.contract['planRoundtripFieldLoss'], 0)
        self.assertFalse(
            self.contract['vocalInstrumentalAudioStemsOfficiallySupported']
        )
        self.assertFalse(self.contract['dualTrackDecodeOfficiallySupported'])
        self.assertFalse(self.contract['coverGenericInterfaceInvented'])
        self.assertEqual(self.contract['licenseStatus'], 'unknown')
        self.assertFalse(self.contract['grantRefMinted'])
        self.assertTrue(self.contract['allowWithWarning'])
        self.assertFalse(self.contract['commercialHardBlock'])
        self.assertEqual(self.contract['networkRequestCount'], 0)
        self.assertEqual(self.contract['paidApiSpendUsd'], 0)
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['newScunetPackIdInvented'])
        self.assertFalse(self.contract['newCosyVoice3PackIdInvented'])
        self.assertFalse(self.contract['newOpenVoiceV2PackIdInvented'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['wavCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertFalse(self.contract['v018Passed'])
        self.assertFalse(self.contract['v018RemainingAcceptanceMet'])
        self.assertFalse(self.contract['listeningMedianInvented'])
        self.assertTrue(self.contract['v018RemainsBlocked'])
        self.assertTrue(self.contract['v018RemainingAcceptanceUnchanged'])
        self.assertFalse(self.contract['frozenTestsRewritten'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.v018['status'], 'blocked')
        self.assertFalse(self.v018['fullTaskComplete'])
        self.assertEqual(self.v018['remainingAcceptance'], V018_RA)
        self.assertEqual(self.v017['status'], 'blocked')
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_remaining_acceptance_stays_historically_unchanged(self):
        before = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
                text=True,
            )
        )
        prev = next(item for item in before['tasks'] if item['id'] == 'V-018')
        self.assertEqual(self.v018['remainingAcceptance'], prev['remainingAcceptance'])
        self.assertTrue(
            self.v018['implementedScope'].startswith(prev['implementedScope'])
        )
        self.assertTrue(
            self.v018['remainingScope'].startswith(prev['remainingScope'])
        )
        self.assertNotEqual(
            self.v018['implementedScope'], prev['implementedScope']
        )

    def test_untouched_task_remaining_fields_keep_4_68_text(self):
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
        self.assertIn('tools/spikes/yue2/run_probe.py', self.plan)
        self.assertNotIn(
            'ROOT / "docs/implementation/evidence/s10-yue2-3b-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_passes(self):
        self.assertEqual(self.report['taskId'], 'V-018')
        self.assertEqual(self.report['packId'], 'yue2-3b@1.0.0')
        self.assertEqual(self.report['backend'], 'cpu')
        self.assertFalse(self.report['cudaUsed'])
        self.assertTrue(self.report['yue23bRanOnCpu'])
        self.assertTrue(self.report['yue2VaeRanOnCpu'])
        self.assertTrue(self.report['planRanOnCpu'])
        self.assertTrue(self.report['generateSemanticRanOnCpu'])
        self.assertTrue(self.report['synthesizeRanOnCpu'])
        self.assertTrue(self.report['decodeRanOnCpu'])
        self.assertEqual(self.report['sampleRate'], 48000)
        self.assertEqual(self.report['channels'], 2)
        self.assertAlmostEqual(self.report['durationSeconds'], 2.998666666666667)
        self.assertGreater(self.report['rms'], 1e-6)
        self.assertTrue(self.report['nonSilent'])
        self.assertFalse(self.report['hasNan'])
        self.assertFalse(self.report['hasInf'])
        self.assertEqual(self.report['corruptOutputCount'], 0)
        self.assertEqual(self.report['networkRequestCount'], 0)
        self.assertEqual(self.report['paidApiSpendUsd'], 0)
        self.assertEqual(self.report['planRoundtripCount'], 3)
        self.assertEqual(self.report['planRoundtripFieldLoss'], 0)
        self.assertEqual(self.report['odeSteps'], 32)
        self.assertEqual(self.report['dtype'], 'bfloat16')
        self.assertTrue(self.report['dtypeIsOfficialPreset'])
        self.assertTrue(self.report['stemSampleRateAligned'])
        self.assertTrue(self.report['stemTimecodeAligned'])
        self.assertFalse(
            self.report['vocalInstrumentalAudioStemsOfficiallySupported']
        )
        self.assertFalse(self.report['dualTrackDecodeOfficiallySupported'])
        self.assertTrue(self.report['allowWithWarning'])
        self.assertFalse(self.report['commercialHardBlock'])
        self.assertIsNone(self.report['grantRef'])
        self.assertIn('LICENSE_EVIDENCE_MISSING', self.report['warnings'])
        self.assertFalse(self.report['listeningMedianInvented'])
        self.assertFalse(self.report['v018RemainingAcceptanceMet'])
        self.assertFalse(self.report['coverGenericInterfaceInvented'])
        self.assertFalse(self.report['trustRemoteCodeUsed'])
        self.assertGreater(self.report['wallSeconds'], 0)
        self.assertGreater(self.report['rssKb'], 0)
        self.assertEqual(self.report['v018RemainingAcceptance'], V018_RA)
        self.assertFalse(self.report['inTreeEvidenceWritten'])

    def test_plan_adr_runtime_and_reviews_name_official_path(self):
        for text in (self.plan, self.adr, self.reviews, self.runtime):
            self.assertIn(SOURCE_SHA, text)
            self.assertIn('yue2-3b@1.0.0', text)
            self.assertIn(CATALOG_SHA, text)
        self.assertIn('Yue2LinuxRuntime', self.runtime)
        self.assertIn('MODEL_NOT_INSTALLED', self.runtime)
        self.assertIn('MODEL_ABI_UNVERIFIED', self.runtime)
        self.assertIn('allow_with_warning', self.runtime)
        self.assertIn('studio-yue2-run', self.runtime)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        self.assertIn('v018RemainingAcceptanceMet is false', self.plan)
        self.assertIn('HF_HUB_OFFLINE', self.runner)
        self.assertIn('TRANSFORMERS_OFFLINE', self.runner)

    def test_installed_pack_and_wrapper_and_license_core_untouched(self):
        self.assertTrue(PACK.is_dir())
        self.assertTrue((PACK / 'YuE2-3B/model.safetensors').is_file())
        self.assertTrue((PACK / 'YuE2-Vae/model.safetensors').is_file())
        self.assertTrue(WRAPPER.is_file())
        self.assertTrue((SOURCE / 'src/yue2/pipeline.py').is_file())
        have = subprocess.check_output(
            ['git', '-C', str(SOURCE), 'rev-parse', 'HEAD'], text=True
        ).strip()
        self.assertEqual(have, SOURCE_SHA)
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        self.assertIn('*.safetensors', self.gitignore)
        self.assertIn('*.pt', self.gitignore)
        tracked = subprocess.check_output(['git', 'ls-files'], cwd=ROOT, text=True)
        self.assertNotIn('.safetensors', tracked)
        self.assertNotIn('probe.wav', tracked)
        self.assertNotIn('YuE2-3B/model.safetensors', tracked)
        self.assertNotIn('Qwen3-1.7B-Q8_0.gguf', tracked)


if __name__ == '__main__':
    unittest.main()
