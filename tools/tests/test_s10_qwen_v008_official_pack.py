"""4.64 official qwen3-1.7b@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-qwen-v008-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
PIN_SHA = '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a'
PIN_URL = (
    'https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/'
    '90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf'
)
LICENSE_SHA = '5de36594c10839788a8c589443a8ef9d8b8d17c65a1b5807206ae037fc36c6bd'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
V008_RA = (
    '端到端目标完成率≥90%；越权执行=0；参数非法不执行=100%；'
    '4096总ctx含1024输出。首token p95≤10s为待测目标，未达须显式降档。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
BASE = 'aa99debfef71014d120e4a8929af800df92a6c72'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011',
)
ARTIFACT = Path(
    '/workspace/studio-model-packs/qwen3-1.7b@1.0.0/'
    'versions/1.0.0/Qwen3-1.7B-Q8_0.gguf'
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
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class QwenV008OfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.v008 = next(item for item in cls.status['tasks'] if item['id'] == 'V-008')
        cls.i030 = next(item for item in cls.status['tasks'] if item['id'] == 'I-030')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-qwen-v008-official-pack-pin-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0347-s10-qwen-v008-official-pack-pin.md'
        ).read_text()

    def test_contract_pins_official_q8_and_does_not_claim_v008(self):
        self.assertEqual(self.contract['increment'], '4.64')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['officialUrl'], PIN_URL)
        self.assertEqual(self.contract['filename'], 'Qwen3-1.7B-Q8_0.gguf')
        self.assertEqual(self.contract['sizeBytes'], 1834426016)
        self.assertEqual(self.contract['digestSha256'], PIN_SHA)
        self.assertEqual(self.contract['fileCount'], 1)
        self.assertEqual(
            self.contract['sourceRevision'],
            '90862c4b9d2787eaed51d12237eafdfe7c5f6077',
        )
        self.assertEqual(self.contract['packId'], 'qwen3-1.7b@1.0.0')
        self.assertEqual(self.contract['officialQuantization'], 'q8_0')
        self.assertFalse(self.contract['q4KmClaimedAsOfficialUpstreamFile'])
        self.assertFalse(self.contract['thirdPartyQuantizationUsed'])
        self.assertFalse(self.contract['selfBuiltQ4ClaimedOfficial'])
        self.assertFalse(self.contract['newQwen25OrQwen34PackIdInvented'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertTrue(self.contract['productionVerifyIsUpstreamDigest'])
        self.assertFalse(self.contract['studioPublisherRootInvented'])
        self.assertFalse(self.contract['studioSignatureForged'])
        self.assertFalse(self.contract['grantRefMinted'])
        self.assertFalse(self.contract['packMarkedAlreadyLicensed'])
        self.assertEqual(self.contract['licenseStatus'], 'unknown')
        self.assertTrue(self.contract['allowWithWarning'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['newScunetPackIdInvented'])
        self.assertTrue(self.contract['qwenPinnedInThisSlice'])
        self.assertFalse(self.contract['llamaCppRuntimeOpened'])
        self.assertFalse(self.contract['v008ProbeOpened'])
        self.assertFalse(self.contract['xcframeworkOpened'])
        self.assertFalse(self.contract['endToEndRateInvented'])
        self.assertFalse(self.contract['firstTokenP95Invented'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertFalse(self.contract['v008Passed'])
        self.assertFalse(self.contract['v008RemainingAcceptanceMet'])
        self.assertTrue(self.contract['v008RemainsBlocked'])
        self.assertTrue(self.contract['i030RemainsPartial'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.v008['status'], 'blocked')
        self.assertFalse(self.v008['fullTaskComplete'])
        self.assertEqual(self.v008['remainingAcceptance'], V008_RA)
        self.assertEqual(self.i030['status'], 'partial')
        self.assertFalse(self.i030['fullTaskComplete'])
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_v008_and_i030_remaining_acceptance_stay_historically_non_empty(self):
        import subprocess
        before = json.loads(
            subprocess.check_output(
                [
                    'git', '-C', str(ROOT), 'show',
                    f'{BASE}:docs/implementation/task-status.json',
                ],
                text=True,
            )
        )
        vprev = next(item for item in before['tasks'] if item['id'] == 'V-008')
        self.assertTrue(vprev['remainingAcceptance'])
        self.assertEqual(
            self.v008['remainingAcceptance'],
            vprev['remainingAcceptance'],
        )
        self.assertTrue(
            self.v008['implementedScope'].startswith(vprev['implementedScope'])
        )
        self.assertTrue(
            self.v008['remainingScope'].startswith(vprev['remainingScope'])
        )
        iprev = next(item for item in before['tasks'] if item['id'] == 'I-030')
        self.assertTrue(iprev['remainingAcceptance'])
        self.assertEqual(
            self.i030['remainingAcceptance'],
            iprev['remainingAcceptance'],
        )
        self.assertTrue(
            self.i030['implementedScope'].startswith(iprev['implementedScope'])
        )
        self.assertTrue(
            self.i030['remainingScope'].startswith(iprev['remainingScope'])
        )

    def test_untouched_task_remaining_fields_keep_4_63_text(self):
        import subprocess
        before = json.loads(
            subprocess.check_output(
                [
                    'git', '-C', str(ROOT), 'show',
                    f'{BASE}:docs/implementation/task-status.json',
                ],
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

    def test_pin_and_license_evidence_match_recorded_files(self):
        self.assertEqual(self.pin['payloadUrl'], PIN_URL)
        self.assertEqual(self.pin['digestSha256'], PIN_SHA)
        self.assertEqual(self.pin['license']['status'], 'unknown')
        self.assertIsNone(self.pin['license']['grantRef'])
        self.assertEqual(self.pin['license']['project']['termsSha256'], LICENSE_SHA)
        self.assertEqual(sha256(EV / 'Qwen3-1.7B-GGUF.LICENSE'), LICENSE_SHA)
        self.assertIn(PIN_URL, self.pins)
        self.assertIn(PIN_SHA, self.pins)
        self.assertIn('1834426016', self.pins)
        self.assertIn('Qwen3-1.7B-Q8_0.gguf', self.pins)
        self.assertIn('packQwen317b', self.pins)
        # The pin note may name rnnoise only as an exclusion.
        self.assertNotIn("packId: 'rnnoise@1.0.0'", self.pins)
        self.assertIn('without inventing an RNNoise pack id', self.pins)
        self.assertNotIn('qwen2.5-3b-instruct-q4km@1.0.0', self.pins)
        self.assertNotIn('qwen3-4b-instruct-q4km@1.0.0', self.pins)
        self.assertIn(PIN_URL, self.plan)
        self.assertIn(PIN_SHA, self.adr)
        self.assertIn(V008_RA, self.plan)
        self.assertIn(V008_RA, self.adr)
        self.assertIn('Q4_K_M', self.adr)
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['v008RemainingAcceptanceMet'])
        self.assertFalse(self.report['llamaCppRuntimeOpened'])
        self.assertEqual(self.report['digestSha256Measured'], PIN_SHA)
        self.assertTrue(self.report['digestMatchesPin'])
        self.assertTrue(self.report['allOfficialFilesMatchPin'])
        self.assertEqual(self.report['licenseStatus'], 'unknown')
        self.assertIsNone(self.report['grantRef'])
        self.assertTrue(ARTIFACT.is_file())
        self.assertEqual(ARTIFACT.stat().st_size, 1834426016)
        self.assertEqual(sha256(ARTIFACT), PIN_SHA)
        for path, digest in KEPT:
            artifact = Path(path)
            self.assertTrue(artifact.is_file(), path)
            self.assertEqual(sha256(artifact), digest, path)
        cosyvoice = Path(
            '/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/'
            'versions/1.0.0/manifest.json'
        )
        self.assertTrue(cosyvoice.is_file())
        self.assertEqual(
            json.loads(cosyvoice.read_text())['digestSha256'],
            'd82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5',
        )
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        gitignore = (ROOT / '.gitignore').read_text()
        self.assertIn('*.gguf', gitignore)
        self.assertIn('*.ckpt', gitignore)


if __name__ == '__main__':
    unittest.main()
