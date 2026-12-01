"""4.62 official lama-big@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-lama-big-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
PIN_SHA = 'f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6'
PIN_URL = (
    'https://huggingface.co/smartywu/big-lama/resolve/05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9/big-lama.zip'
)
LICENSE_SHA = '4ceeeac5a802e86c413c22b16cce8e9a22027b0250c97e6f8ac97c14cf0542c0'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BEST_CKPT_SHA = 'fccb7adffd53ec0974ee5503c3731c2c2f1e7e07856fd9228cdcc0b46fd5d423'
CONFIG_SHA = '4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7'
V011_RA = (
    '可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；'
    '填充审片中位≥3.5/5；所有处理网络调用=0。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
BASE = '048f574bf58e014be66c96c99ed674e11dd830c3'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
)
ARTIFACT = Path(
    '/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip'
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
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class LamaBigOfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i043 = next(item for item in cls.status['tasks'] if item['id'] == 'I-043')
        cls.v011 = next(item for item in cls.status['tasks'] if item['id'] == 'V-011')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-lama-big-official-pack-pin-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0345-s10-lama-big-official-pack-pin.md'
        ).read_text()

    def test_contract_pins_official_artifact_and_does_not_claim_v011(self):
        self.assertEqual(self.contract['increment'], '4.62')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['officialUrl'], PIN_URL)
        self.assertEqual(self.contract['filename'], 'big-lama.zip')
        self.assertEqual(self.contract['sizeBytes'], 381428720)
        self.assertEqual(self.contract['digestSha256'], PIN_SHA)
        self.assertEqual(self.contract['fileCount'], 1)
        self.assertEqual(
            self.contract['sourceRevision'],
            '786f5936b27fb3dacd2b1ad799e4de968ea697e7',
        )
        self.assertFalse(self.contract['bestCkptRenamedToLastCkpt'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertTrue(self.contract['productionVerifyIsUpstreamDigest'])
        self.assertFalse(self.contract['innerCheckpointUnpickledInThisSlice'])
        self.assertFalse(self.contract['studioPublisherRootInvented'])
        self.assertFalse(self.contract['studioSignatureForged'])
        self.assertFalse(self.contract['grantRefMinted'])
        self.assertFalse(self.contract['packMarkedAlreadyLicensed'])
        self.assertEqual(self.contract['licenseStatus'], 'unknown')
        self.assertTrue(self.contract['allowWithWarning'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['newScunetPackIdInvented'])
        self.assertTrue(self.contract['lamaPinnedInThisSlice'])
        self.assertFalse(self.contract['lamaCleanerOrCoremlamaPinned'])
        self.assertFalse(self.contract['unofficialQuantizationUsed'])
        self.assertFalse(self.contract['lamaLinuxRuntimeOpened'])
        self.assertFalse(self.contract['onnxOrCoremlConversionOpened'])
        self.assertFalse(self.contract['proposeSmartMaskWiringOpened'])
        self.assertFalse(self.contract['i045Started'])
        self.assertFalse(self.contract['binaryMaskTreatedAsMatting'])
        self.assertFalse(self.contract['mattingTreatedAsBackgroundFill'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertFalse(self.contract['v011Passed'])
        self.assertFalse(self.contract['v011RemainingAcceptanceMet'])
        self.assertFalse(self.contract['iouMedianInvented'])
        self.assertFalse(self.contract['fillReviewMedianInvented'])
        self.assertTrue(self.contract['i043RemainsPartial'])
        self.assertTrue(self.contract['v011RemainsBlocked'])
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
                [
                    'git', '-C', str(ROOT), 'show',
                    f'{BASE}:docs/implementation/task-status.json',
                ],
                text=True,
            )
        )
        prev = next(item for item in before['tasks'] if item['id'] == 'I-043')
        self.assertTrue(prev['remainingAcceptance'])
        self.assertEqual(
            self.i043['remainingAcceptance'],
            prev['remainingAcceptance'],
        )
        self.assertTrue(self.i043['implementedScope'].startswith(prev['implementedScope']))
        self.assertTrue(self.i043['remainingScope'].startswith(prev['remainingScope']))
        vprev = next(item for item in before['tasks'] if item['id'] == 'V-011')
        self.assertEqual(
            self.v011['remainingAcceptance'],
            vprev['remainingAcceptance'],
        )

    def test_untouched_task_remaining_fields_keep_4_61_text(self):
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
        self.assertEqual(sha256(EV / 'advimman-lama.LICENSE'), LICENSE_SHA)
        self.assertIn(PIN_URL, self.pins)
        self.assertIn(PIN_SHA, self.pins)
        self.assertIn('381428720', self.pins)
        self.assertIn('big-lama.zip', self.pins)
        self.assertIn('packLamaBig', self.pins)
        self.assertNotIn('rnnoise@1.0.0', self.pins)
        # Official payload URL is not lama-cleaner or CoreMLaMa. The pin
        # comment may name those only as exclusions.
        self.assertNotIn('lama-cleaner', self.pin['payloadUrl'])
        self.assertNotIn('CoreMLaMa', self.pin['payloadUrl'])
        self.assertIn('not lama-cleaner', self.pins)
        self.assertIn('not big-lama-regular', self.pins)
        self.assertNotIn('lama-cleaner@', self.pins)
        self.assertNotIn('coremlama@', self.pins.lower())
        self.assertIn(PIN_URL, self.plan)
        self.assertIn(PIN_SHA, self.adr)
        self.assertIn(V011_RA, self.plan)
        self.assertIn(V011_RA, self.adr)
        self.assertIn('does not rename', self.adr)
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['v011RemainingAcceptanceMet'])
        self.assertEqual(self.report['digestSha256Measured'], PIN_SHA)
        self.assertTrue(self.report['digestMatchesPin'])
        self.assertTrue(self.report['allOfficialFilesMatchPin'])
        self.assertEqual(self.report['licenseStatus'], 'unknown')
        self.assertIsNone(self.report['grantRef'])
        self.assertTrue(ARTIFACT.is_file())
        self.assertEqual(ARTIFACT.stat().st_size, 381428720)
        self.assertEqual(sha256(ARTIFACT), PIN_SHA)
        with zipfile.ZipFile(ARTIFACT) as archive:
            names = set(archive.namelist())
            self.assertIn('big-lama/models/best.ckpt', names)
            self.assertIn('big-lama/config.yaml', names)
            self.assertNotIn('big-lama/last.ckpt', names)
            self.assertNotIn('big-lama/models/last.ckpt', names)
            self.assertEqual(
                hashlib.sha256(archive.read('big-lama/models/best.ckpt')).hexdigest(),
                BEST_CKPT_SHA,
            )
            self.assertEqual(
                hashlib.sha256(archive.read('big-lama/config.yaml')).hexdigest(),
                CONFIG_SHA,
            )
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
        self.assertIn('*.ckpt', gitignore)
        self.assertIn('*.pt', gitignore)
        self.assertIn('*.pth', gitignore)


if __name__ == '__main__':
    unittest.main()
