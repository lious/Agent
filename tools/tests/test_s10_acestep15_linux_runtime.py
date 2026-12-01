"""4.67 official Linux ACE-Step 1.5 runtime / V-016 probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-acestep15-linux-runtime-v1'
LIB = ROOT / 'packages/studio_generation'
CATALOG_SHA = (
    '9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a'
)
SOURCE_SHA = 'ca1e85fe9430179831e6bc6be790c332190a3866'
LICENSE_SHA = '910a4dd82aa663925451d0b161a32d21d92ac297'
V016_RA = (
    '8段中≥6段审听≥3.5/5；NaN/损坏输出=0；'
    '仅BPM合适样本目标误差≤5%，未达标为软建议；花费不超批准上限。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '1ba27d534e823689d1e2f3407c0fc1ce5bec0111'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011', 'I-030', 'V-008', 'I-041',
)
PACK = Path(
    '/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0'
)
WRAPPER = Path('/workspace/toolchains/acestep-runtime/bin/studio-acestep-run')


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class Acestep15LinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.report = json.loads((EV / 'probe-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i041 = next(item for item in cls.status['tasks'] if item['id'] == 'I-041')
        cls.v016 = next(item for item in cls.status['tasks'] if item['id'] == 'V-016')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-acestep15-linux-runtime-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0350-s10-acestep15-linux-runtime.md'
        ).read_text()
        cls.runtime = (LIB / 'lib/music/acestep_linux_runtime.dart').read_text()
        cls.probe = (ROOT / 'tools/spikes/ace/run_probe.py').read_text()
        cls.runner = (ROOT / 'tools/spikes/ace/studio_acestep_run.py').read_text()
        cls.gitignore = (ROOT / '.gitignore').read_text()
        cls.reviews = (EV / 'reviews.md').read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v016(self):
        self.assertEqual(self.contract['increment'], '4.67')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['acestepSourceRevision'], SOURCE_SHA)
        self.assertEqual(self.contract['acestepLicenseCommitRecorded'], LICENSE_SHA)
        self.assertEqual(self.contract['acestepLicense'], 'MIT')
        self.assertEqual(self.contract['packDigestSha256'], CATALOG_SHA)
        self.assertEqual(self.contract['packSizeBytes'], 10092102593)
        self.assertEqual(self.contract['ditName'], 'acestep-v15-turbo')
        self.assertEqual(self.contract['lmName'], 'acestep-5Hz-lm-1.7B')
        self.assertEqual(self.contract['backend'], 'cpu')
        self.assertFalse(self.contract['cudaUsed'])
        self.assertFalse(self.contract['trustRemoteCodeUsed'])
        self.assertTrue(self.contract['sourceModulesFromPinnedTree'])
        self.assertEqual(self.contract['dtype'], 'bfloat16')
        self.assertEqual(self.contract['officialCpuDefaultDtype'], 'float32')
        self.assertEqual(self.contract['inferenceSteps'], 8)
        self.assertTrue(self.contract['loadsInstalledOfficialPack'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertFalse(self.contract['secondDownloaderInvented'])
        self.assertFalse(self.contract['weightsReDownloadedInThisSlice'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['wavCommittedToGit'])
        self.assertFalse(self.contract['binariesCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertTrue(self.contract['acestepRuntimeOpened'])
        self.assertTrue(self.contract['v016ProbeOpened'])
        self.assertFalse(self.contract['musicProviderWiringOpened'])
        self.assertFalse(self.contract['frozenI041TestsRewritten'])
        self.assertFalse(self.contract['v016Passed'])
        self.assertFalse(self.contract['v016RemainingAcceptanceMet'])
        self.assertFalse(self.contract['listeningMedianInvented'])
        self.assertFalse(self.contract['officialPromotionalSpeedClaimedAsSla'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['scunetPackIdInvented'])
        self.assertFalse(self.contract['cosyvoice3PackIdInvented'])
        self.assertFalse(self.contract['openvoiceV2PackIdInvented'])
        self.assertTrue(self.contract['i041RemainsPartial'])
        self.assertTrue(self.contract['v016RemainsBlocked'])
        self.assertTrue(self.contract['i041RemainingAcceptanceUnchanged'])
        self.assertTrue(self.contract['v016RemainingAcceptanceUnchanged'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.i041['status'], 'partial')
        self.assertFalse(self.i041['fullTaskComplete'])
        self.assertEqual(self.v016['status'], 'blocked')
        self.assertFalse(self.v016['fullTaskComplete'])
        self.assertEqual(self.v016['remainingAcceptance'], V016_RA)
        self.assertIn(
            'evidence/s10-acestep15-linux-runtime-v1/',
            self.v016['evidence'],
        )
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
        prev_i = next(item for item in before['tasks'] if item['id'] == 'I-041')
        prev_v = next(item for item in before['tasks'] if item['id'] == 'V-016')
        self.assertEqual(self.i041['remainingAcceptance'], prev_i['remainingAcceptance'])
        self.assertEqual(self.v016['remainingAcceptance'], prev_v['remainingAcceptance'])
        self.assertEqual(self.i041['implementedScope'], prev_i['implementedScope'])
        self.assertEqual(self.i041['remainingScope'], prev_i['remainingScope'])
        self.assertTrue(self.v016['implementedScope'].startswith(prev_v['implementedScope']))
        self.assertTrue(self.v016['remainingScope'].startswith(prev_v['remainingScope']))
        self.assertNotEqual(self.v016['implementedScope'], prev_v['implementedScope'])
        self.assertNotEqual(self.v016['remainingScope'], prev_v['remainingScope'])

    def test_untouched_task_remaining_fields_keep_4_66_text(self):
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
        self.assertIn('tools/spikes/ace/run_probe.py', self.plan)
        self.assertNotIn(
            'ROOT / "docs/implementation/evidence/s10-acestep15-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn('evidence.write_text', self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_passes(self):
        self.assertEqual(self.report['taskId'], 'V-016')
        self.assertEqual(self.report['packId'], 'acestep-1.5@1.0.0')
        self.assertEqual(self.report['backend'], 'cpu')
        self.assertFalse(self.report['cudaUsed'])
        self.assertTrue(self.report['lmPlannerRanOnCpu'])
        self.assertTrue(self.report['turboDitRanOnCpu'])
        self.assertTrue(self.report['vaeDecodeRanOnCpu'])
        self.assertTrue(self.report['qwen3EmbeddingRanOnCpu'])
        self.assertEqual(self.report['sampleRate'], 48000)
        self.assertEqual(self.report['channels'], 2)
        self.assertEqual(self.report['durationSeconds'], 10.0)
        self.assertGreater(self.report['rms'], 1e-6)
        self.assertTrue(self.report['nonSilent'])
        self.assertFalse(self.report['hasNan'])
        self.assertFalse(self.report['hasInf'])
        self.assertEqual(self.report['corruptOutputCount'], 0)
        self.assertEqual(self.report['networkRequestCount'], 0)
        self.assertEqual(self.report['paidApiSpendUsd'], 0)
        self.assertEqual(self.report['inferenceSteps'], 8)
        self.assertGreater(self.report['wallSeconds'], 0)
        self.assertGreater(self.report['rssKb'], 0)
        self.assertTrue(self.report['bpmSoftTargetOnly'])
        self.assertFalse(self.report['v016RemainingAcceptanceMet'])
        self.assertFalse(self.report['listeningMedianInvented'])
        self.assertFalse(self.report['officialPromotionalSpeedClaimedAsSla'])
        self.assertFalse(self.report['trustRemoteCodeUsed'])
        self.assertFalse(self.report['inTreeEvidenceWritten'])
        self.assertEqual(self.report['sourceRevision'], SOURCE_SHA)
        self.assertEqual(self.report['officialSnapshotCatalogDigest'], CATALOG_SHA)
        self.assertEqual(self.report['v016RemainingAcceptance'], V016_RA)

    def test_plan_and_runtime_name_the_official_engine_and_non_claims(self):
        for text in (self.plan, self.adr, self.runtime, self.runner, self.reviews):
            self.assertIn(SOURCE_SHA, text)
            self.assertIn('acestep-v15-turbo', text)
            self.assertIn('acestep-5Hz-lm-1.7B', text)
            self.assertIn(CATALOG_SHA, text)
        self.assertIn('AceStepLinuxRuntime', self.runtime)
        self.assertIn('MODEL_NOT_INSTALLED', self.runtime)
        self.assertIn('MODEL_ABI_UNVERIFIED', self.runtime)
        self.assertIn(
            '/workspace/toolchains/acestep-runtime/bin/studio-acestep-run',
            self.runtime,
        )
        self.assertIn('v016RemainingAcceptanceMet is false', self.plan)
        self.assertIn('910a4dd82aa663925451d0b161a32d21d92ac297', self.adr)
        self.assertIn('*.safetensors', self.gitignore)
        self.assertIn('*.pt', self.gitignore)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)

    def test_installed_pack_and_wrapper_and_license_core_untouched(self):
        self.assertTrue(PACK.is_dir())
        manifest = json.loads((PACK / 'manifest.json').read_text())
        self.assertEqual(manifest['digestSha256'], CATALOG_SHA)
        self.assertEqual(manifest['sizeBytes'], 10092102593)
        total = 0
        for item in manifest['files']:
            path = PACK / item['relativePath']
            self.assertTrue(path.is_file(), item['relativePath'])
            size = path.stat().st_size
            self.assertEqual(size, item['sizeBytes'], item['relativePath'])
            total += size
        self.assertEqual(total, 10092102593)
        self.assertTrue(WRAPPER.is_file())
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        acestep_license = (EV / 'ACE-Step-1.5.LICENSE').read_text()
        self.assertIn('MIT License', acestep_license)
        tracked = subprocess.check_output(
            ['git', 'ls-files'],
            cwd=ROOT,
            text=True,
        )
        self.assertNotIn('.safetensors', tracked)
        self.assertNotIn('.pt\n', tracked)
        self.assertNotIn('probe.wav', tracked)
        self.assertNotIn('acestep-runtime/lib', tracked)
        self.assertNotIn('acestep-src/', tracked)

    def test_no_invented_pack_ids_in_this_runtime_slice(self):
        self.assertNotIn('rnnoise@1.0.0', self.runtime)
        self.assertNotIn('scunet@', self.runtime.lower())
        self.assertNotIn('cosyvoice3', self.runtime.lower())
        self.assertNotIn('openvoicev2', self.runtime.lower())
        self.assertNotIn('MODEL_MISSING_BLOCKS_MANUAL_EDIT is required', self.runtime)


if __name__ == '__main__':
    unittest.main()
