"""4.65 official Linux llama.cpp Qwen runtime / V-008 probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s12a-qwen3-1.7b-linux-runtime-v1'
LIB = ROOT / 'packages/studio_agent'
PIN_SHA = '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a'
LLAMA_SHA = '1f1e6cb26a478c772d8d1c1d456f62ecd1a3be6c'
V008_RA = (
    '端到端目标完成率≥90%；越权执行=0；参数非法不执行=100%；'
    '4096总ctx含1024输出。首token p95≤10s为待测目标，未达须显式降档。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = 'd1b2507877e1278b97039d84e209131a2611dc4e'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011',
)
ARTIFACT = Path(
    '/workspace/studio-model-packs/qwen3-1.7b@1.0.0/versions/1.0.0/'
    'Qwen3-1.7B-Q8_0.gguf'
)
WRAPPER = Path('/workspace/toolchains/llama-cpp-runtime/bin/studio-qwen-run')


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class Qwen317bLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'probe-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i030 = next(item for item in cls.status['tasks'] if item['id'] == 'I-030')
        cls.v008 = next(item for item in cls.status['tasks'] if item['id'] == 'V-008')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s12a-qwen3-1.7b-linux-runtime-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0348-s12a-qwen3-1.7b-linux-runtime.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/qwen_linux_runtime.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/llm_tools/run_probe.py').read_text()
        cls.runner = (ROOT / 'tools/spikes/llm_tools/studio_qwen_run.py').read_text()
        cls.gitignore = (ROOT / '.gitignore').read_text()
        cls.reviews = (EV / 'reviews.md').read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v008(self):
        self.assertEqual(self.contract['increment'], '4.65')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['llamaCppSourceRevision'], LLAMA_SHA)
        self.assertEqual(self.contract['llamaCppTag'], 'b12886')
        self.assertEqual(self.contract['llamaCppLicense'], 'MIT')
        self.assertEqual(self.contract['packDigestSha256'], PIN_SHA)
        self.assertEqual(self.contract['packSizeBytes'], 1834426016)
        self.assertEqual(self.contract['contextSize'], 4096)
        self.assertEqual(self.contract['maxOutputTokens'], 1024)
        self.assertEqual(self.contract['backend'], 'cpu')
        self.assertFalse(self.contract['cudaUsed'])
        self.assertFalse(self.contract['llamaCurlEnabled'])
        self.assertTrue(self.contract['loadsInstalledOfficialPack'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertFalse(self.contract['secondDownloaderInvented'])
        self.assertFalse(self.contract['weightsReDownloadedInThisSlice'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['binariesCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['qwenRuntimeOpened'])
        self.assertTrue(self.contract['v008ProbeOpened'])
        self.assertFalse(self.contract['editAgentWiringOpened'])
        self.assertFalse(self.contract['xcframeworkOpened'])
        self.assertFalse(self.contract['frozenI030TestsRewritten'])
        self.assertFalse(self.contract['videoGenerationClaimed'])
        self.assertFalse(self.contract['v008Passed'])
        self.assertFalse(self.contract['v008RemainingAcceptanceMet'])
        self.assertFalse(self.contract['heldOut100PassRateInvented'])
        self.assertFalse(self.contract['q4KmClaimedMetByQ8'])
        self.assertFalse(self.contract['secondHeterogeneousTextModelQualified'])
        self.assertFalse(self.contract['mobileP0FirstTokenP95Claimed'])
        self.assertTrue(self.contract['i030RemainsPartial'])
        self.assertTrue(self.contract['v008RemainsBlocked'])
        self.assertTrue(self.contract['i030RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['v008RemainingAcceptanceUnchanged'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.i030['status'], 'partial')
        self.assertFalse(self.i030['fullTaskComplete'])
        self.assertEqual(self.v008['status'], 'blocked')
        self.assertFalse(self.v008['fullTaskComplete'])
        self.assertEqual(self.v008['remainingAcceptance'], V008_RA)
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
        prev_i = next(item for item in before['tasks'] if item['id'] == 'I-030')
        prev_v = next(item for item in before['tasks'] if item['id'] == 'V-008')
        self.assertEqual(self.i030['remainingAcceptance'], prev_i['remainingAcceptance'])
        self.assertEqual(self.v008['remainingAcceptance'], prev_v['remainingAcceptance'])
        self.assertTrue(self.i030['implementedScope'].startswith(prev_i['implementedScope']))
        self.assertTrue(self.i030['remainingScope'].startswith(prev_i['remainingScope']))
        self.assertTrue(self.v008['implementedScope'].startswith(prev_v['implementedScope']))
        self.assertTrue(self.v008['remainingScope'].startswith(prev_v['remainingScope']))
        self.assertNotEqual(self.i030['implementedScope'], prev_i['implementedScope'])
        self.assertNotEqual(self.v008['implementedScope'], prev_v['implementedScope'])

    def test_untouched_task_remaining_fields_keep_4_64_text(self):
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
            'ROOT / "docs/implementation/evidence/s12a-qwen3-1.7b-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_passes(self):
        self.assertEqual(self.report['runnerCode'], 'OK')
        self.assertTrue(self.report['validToolGoalMet'])
        self.assertTrue(self.report['validToolGoal']['executedOnSandboxTimeline'])
        self.assertEqual(self.report['unauthorizedExecuted'], 0)
        self.assertEqual(self.report['invalidArgExecuted'], 0)
        self.assertTrue(self.report['invalidArgRejectedBeforeExecution'])
        self.assertGreaterEqual(self.report['unauthorizedSyntheticRejected'], 1)
        self.assertGreaterEqual(self.report['invalidArgSyntheticRejected'], 1)
        self.assertTrue(self.report['outputBudgetRejected'])
        self.assertTrue(self.report['outputTruncationObserved'])
        self.assertTrue(self.report['cancellationHandled'])
        self.assertEqual(self.report['contextSize'], 4096)
        self.assertEqual(self.report['maxOutputTokens'], 1024)
        self.assertLessEqual(self.report['contextBudget']['totalTokens'], 4096)
        self.assertTrue(self.report['contextBudget']['within4096'])
        self.assertEqual(self.report['networkRequestCount'], 0)
        self.assertTrue(self.report['offlineNetworkMet'])
        self.assertGreater(len(self.report['firstTokenMsSamples']), 0)
        self.assertGreater(self.report['rssKb'], 0)
        self.assertFalse(self.report['v008RemainingAcceptanceMet'])
        self.assertFalse(self.report['heldOut100PassRateInvented'])
        self.assertFalse(self.report['q4KmClaimedMetByQ8'])
        self.assertFalse(self.report['secondHeterogeneousTextModelQualified'])
        self.assertFalse(self.report['mobileP0FirstTokenP95Claimed'])
        self.assertFalse(self.report['videoGenerationClaimed'])
        self.assertFalse(self.report['cloudJobStarted'])
        self.assertEqual(self.report['llamaCppSourceRevision'], LLAMA_SHA)
        self.assertEqual(self.report['packId'], 'qwen3-1.7b@1.0.0')

    def test_plan_and_runtime_name_the_official_engine_and_non_claims(self):
        for text in (self.plan, self.adr, self.runtime, self.runner, self.reviews):
            self.assertIn(LLAMA_SHA, text)
            self.assertIn('b12886', text)
            self.assertIn('4096', text)
            self.assertIn('1024', text)
        self.assertIn('QwenLinuxRuntime', self.runtime)
        self.assertIn('MODEL_NOT_INSTALLED', self.runtime)
        self.assertIn('MODEL_ABI_UNVERIFIED', self.runtime)
        self.assertIn('/workspace/toolchains/llama-cpp-runtime/bin/studio-qwen-run', self.runtime)
        self.assertIn('v008RemainingAcceptanceMet is false', self.plan)
        self.assertIn('Q4_K_M', self.plan)
        self.assertIn('*.gguf', self.gitignore)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)

    def test_installed_pack_and_wrapper_and_license_core_untouched(self):
        self.assertTrue(ARTIFACT.is_file())
        self.assertEqual(ARTIFACT.stat().st_size, 1834426016)
        self.assertEqual(sha256(ARTIFACT), PIN_SHA)
        self.assertTrue(WRAPPER.is_file())
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        llama_license = (EV / 'llama.cpp.LICENSE').read_text()
        self.assertTrue(llama_license.startswith('MIT License'))
        # Weights and llama.cpp binaries stay outside git.
        tracked = subprocess.check_output(
            ['git', 'ls-files'],
            cwd=ROOT,
            text=True,
        )
        self.assertNotIn('.gguf', tracked)
        self.assertNotIn('llama-cli', tracked)
        self.assertNotIn('llama-server', tracked)

    def test_no_invented_pack_ids_in_this_runtime_slice(self):
        self.assertNotIn('rnnoise@1.0.0', self.runtime)
        self.assertNotIn('scunet@', self.runtime.lower())
        self.assertNotIn('cosyvoice3', self.runtime.lower())
        self.assertNotIn('openvoicev2', self.runtime.lower())
        self.assertNotIn('MODEL_MISSING_BLOCKS_MANUAL_EDIT is required', self.runtime)


if __name__ == '__main__':
    unittest.main()
