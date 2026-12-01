"""4.66 official acestep-1.5@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-acestep15-v016-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
CATALOG = '9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a'
REV = '19671f406d603126926c1b7e2adc169acbcade22'
LICENSE_SHA = (
    '05a6bce42a62636d2cfb24139cc008b6b899754e244175814bb5dd2f4a485357'
)
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
V016_RA = (
    '8段中≥6段审听≥3.5/5；NaN/损坏输出=0；'
    '仅BPM合适样本目标误差≤5%，未达标为软建议；花费不超批准上限。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
BASE = '9a9e6ebc48b73bcd330a2ec2a3e6a64df591b361'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011', 'V-008', 'I-030', 'V-017', 'V-018', 'I-041',
)
PACK_ROOT = Path(
    '/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0'
)
KEPT = (
    (
        '/workspace/studio-model-packs/whisper-base@1.0.0/'
        'versions/1.0.0/ggml-base.bin',
        '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe',
    ),
    (
        '/workspace/studio-model-packs/demucs-htdemucs@1.0.0/'
        'versions/1.0.0/955717e8-8726e21a.th',
        '8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4',
    ),
    (
        '/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/'
        'versions/1.0.0/RealESRGAN_x4plus.pth',
        '4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1',
    ),
    (
        '/workspace/studio-model-packs/kokoro-82m@1.0.0/'
        'versions/1.0.0/kokoro-v1_0.pth',
        '496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4',
    ),
    (
        '/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/'
        'versions/1.0.0/mobile_sam.pt',
        '6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f',
    ),
    (
        '/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/'
        'versions/1.0.0/sam2.1_hiera_tiny.pt',
        '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69',
    ),
    (
        '/workspace/studio-model-packs/birefnet-general@1.0.0/'
        'versions/1.0.0/model.safetensors',
        '9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154',
    ),
    (
        '/workspace/studio-model-packs/lama-big@1.0.0/'
        'versions/1.0.0/big-lama.zip',
        'f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6',
    ),
    (
        '/workspace/studio-model-packs/qwen3-1.7b@1.0.0/'
        'versions/1.0.0/Qwen3-1.7B-Q8_0.gguf',
        '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a',
    ),
)
COSY_DIR = Path(
    '/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0'
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def catalog_digest(files):
    items = sorted(files, key=lambda item: item['relativePath'])
    catalog = ''.join(
        f"{item['relativePath']} {item['sizeBytes']} {item['digestSha256']}\n"
        for item in items
    )
    return hashlib.sha256(catalog.encode()).hexdigest()


class Acestep15OfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.v016 = next(item for item in cls.status['tasks'] if item['id'] == 'V-016')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.ids = (LIB / 'lib/src/pack_ids.dart').read_text()
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-acestep15-v016-official-pack-pin-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0349-s10-acestep15-v016-official-pack-pin.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()

    def test_contract_pins_official_main_snapshot_and_does_not_claim_v016(self):
        self.assertEqual(self.contract['increment'], '4.66')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(
            self.contract['officialUrl'],
            'https://huggingface.co/ACE-Step/Ace-Step1.5',
        )
        self.assertEqual(self.contract['filename'], 'Ace-Step1.5')
        self.assertEqual(self.contract['packId'], 'acestep-1.5@1.0.0')
        self.assertEqual(self.contract['sizeBytes'], 10092102593)
        self.assertEqual(self.contract['digestSha256'], CATALOG)
        self.assertEqual(self.contract['fileCount'], 28)
        self.assertEqual(self.contract['sourceRevision'], REV)
        self.assertEqual(self.contract['payloadKind'], 'official-snapshot')
        self.assertTrue(self.contract['includesTurboDit'])
        self.assertTrue(self.contract['includesLm17B'])
        self.assertTrue(self.contract['baseSftXlNotThisPack'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertTrue(self.contract['productionVerifyIsUpstreamDigest'])
        self.assertFalse(self.contract['studioPublisherRootInvented'])
        self.assertFalse(self.contract['studioSignatureForged'])
        self.assertEqual(self.contract['licenseStatus'], 'unknown')
        self.assertFalse(self.contract['grantRefMinted'])
        self.assertTrue(self.contract['allowWithWarning'])
        self.assertTrue(self.contract['mitProjectEvidenceRecorded'])
        self.assertTrue(self.contract['weightsSnapshotLicenseFileMissing'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['newScunetPackIdInvented'])
        self.assertFalse(self.contract['newCosyVoice3PackIdInvented'])
        self.assertFalse(self.contract['newOpenVoiceV2PackIdInvented'])
        self.assertFalse(self.contract['aceRuntimeOpened'])
        self.assertFalse(self.contract['v016ProbeOpened'])
        self.assertFalse(self.contract['officialPromotionalSpeedTakenAsSla'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertFalse(self.contract['v016Passed'])
        self.assertFalse(self.contract['v016RemainingAcceptanceMet'])
        self.assertFalse(self.contract['listeningMedianInvented'])
        self.assertFalse(self.contract['bpmErrorRateInvented'])
        self.assertTrue(self.contract['v016RemainsBlocked'])
        self.assertTrue(self.contract['v016RemainingAcceptanceUnchanged'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.v016['status'], 'blocked')
        self.assertFalse(self.v016['fullTaskComplete'])
        self.assertEqual(self.v016['remainingAcceptance'], V016_RA)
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
        prev = next(item for item in before['tasks'] if item['id'] == 'V-016')
        self.assertEqual(self.v016['remainingAcceptance'], prev['remainingAcceptance'])
        self.assertTrue(
            self.v016['implementedScope'].startswith(prev['implementedScope'])
        )
        self.assertTrue(
            self.v016['remainingScope'].startswith(prev['remainingScope'])
        )
        self.assertNotEqual(
            self.v016['implementedScope'], prev['implementedScope']
        )

    def test_untouched_task_remaining_fields_keep_4_65_text(self):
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

    def test_pin_catalog_and_license_evidence_match_recorded_files(self):
        self.assertEqual(self.pin['digestSha256'], CATALOG)
        self.assertEqual(self.pin['fileCount'], 28)
        self.assertEqual(len(self.pin['files']), 28)
        self.assertEqual(catalog_digest(self.pin['files']), CATALOG)
        self.assertEqual(sum(f['sizeBytes'] for f in self.pin['files']), 10092102593)
        paths = {f['relativePath'] for f in self.pin['files']}
        self.assertIn('acestep-v15-turbo/model.safetensors', paths)
        self.assertIn('acestep-5Hz-lm-1.7B/model.safetensors', paths)
        self.assertIn('vae/diffusion_pytorch_model.safetensors', paths)
        self.assertIn('Qwen3-Embedding-0.6B/model.safetensors', paths)
        self.assertTrue(all(REV in f['payloadUrl'] for f in self.pin['files']))
        self.assertFalse(any('xl-' in f['relativePath'] for f in self.pin['files']))
        self.assertEqual(self.pin['license']['status'], 'unknown')
        self.assertIsNone(self.pin['license']['grantRef'])
        self.assertEqual(
            self.pin['license']['warnings'], ['LICENSE_EVIDENCE_MISSING']
        )
        self.assertEqual(self.pin['license']['project']['licenseId'], 'mit')
        self.assertEqual(
            self.pin['license']['project']['termsSha256'], LICENSE_SHA
        )
        self.assertEqual(sha256(EV / 'ACE-Step-1.5.LICENSE'), LICENSE_SHA)
        self.assertIn('packAcestep15', self.pins)
        self.assertIn("packAcestep15 = 'acestep-1.5@1.0.0'", self.ids)
        self.assertNotIn("packId: 'rnnoise@1.0.0'", self.pins)
        self.assertNotIn('rnnoise@1.0.0', self.ids)
        self.assertIn('an RNNoise pack id', self.pins)

    def test_plan_and_adr_name_official_turbo_lm_and_non_claims(self):
        for text in (self.plan, self.adr, self.reviews):
            self.assertIn(REV, text)
            self.assertIn('acestep-1.5@1.0.0', text)
            self.assertIn('acestep-v15-turbo', text)
            self.assertIn('acestep-5Hz-lm-1.7B', text)
            self.assertIn(CATALOG, text)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        self.assertIn('v016RemainingAcceptanceMet is false', self.plan)

    def test_install_report_and_independent_rehash(self):
        self.assertEqual(self.report['state'], 'installed')
        self.assertEqual(self.report['fileCount'], 28)
        self.assertEqual(self.report['sizeBytes'], 10092102593)
        self.assertEqual(self.report['digestSha256Measured'], CATALOG)
        self.assertTrue(self.report['digestMatchesPin'])
        self.assertTrue(self.report['allOfficialFilesMatchPin'])
        self.assertEqual(self.report['licenseStatus'], 'unknown')
        self.assertIn('LICENSE_EVIDENCE_MISSING', self.report['warnings'])
        self.assertIsNone(self.report['grantRef'])
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['aceRuntimeOpened'])
        self.assertFalse(self.report['v016ProbeOpened'])
        self.assertFalse(self.report['v016RemainingAcceptanceMet'])
        self.assertEqual(self.report['v016Status'], 'blocked')
        self.assertTrue(PACK_ROOT.is_dir())
        measured = []
        for item in self.pin['files']:
            path = PACK_ROOT / item['relativePath']
            self.assertTrue(path.is_file(), item['relativePath'])
            self.assertEqual(path.stat().st_size, item['sizeBytes'], item['relativePath'])
            digest = sha256(path)
            self.assertEqual(digest, item['digestSha256'], item['relativePath'])
            measured.append({
                'relativePath': item['relativePath'],
                'sizeBytes': item['sizeBytes'],
                'digestSha256': digest,
            })
        self.assertEqual(catalog_digest(measured), CATALOG)

    def test_earlier_packs_kept_and_license_core_untouched(self):
        for path, digest in KEPT:
            artifact = Path(path)
            self.assertTrue(artifact.is_file(), path)
            self.assertEqual(sha256(artifact), digest, path)
        self.assertTrue(COSY_DIR.is_dir())
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        tracked = subprocess.check_output(['git', 'ls-files'], cwd=ROOT, text=True)
        self.assertNotIn('.safetensors', tracked)
        self.assertNotIn('silence_latent.pt', tracked)
        self.assertNotIn('Qwen3-1.7B-Q8_0.gguf', tracked)


if __name__ == '__main__':
    unittest.main()
