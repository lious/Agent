"""4.58 official sam2.1-hiera-tiny@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-sam2.1-hiera-tiny-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
PIN_SHA = '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69'
PIN_URL = (
    'https://dl.fbaipublicfiles.com/segment_anything_2/092824/sam2.1_hiera_tiny.pt'
)
LICENSE_SHA = 'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
V012_RA = (
    '可见标注帧IoU中位目标≥0.75、身份切换=0；'
    '时序补全人评≥3.5/5；切镜不传播、锁mask不改；未过高级补全明确no-go。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
BASE = '04adc0ea7a299117032f5815e9c2b9ecf2374c47'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-043', 'V-011', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
)
ARTIFACT = Path(
    '/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/'
    'versions/1.0.0/sam2.1_hiera_tiny.pt'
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
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class Sam21HieraTinyOfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i044 = next(item for item in cls.status['tasks'] if item['id'] == 'I-044')
        cls.v012 = next(item for item in cls.status['tasks'] if item['id'] == 'V-012')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-sam2.1-hiera-tiny-official-pack-pin-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0341-s10-sam2.1-hiera-tiny-official-pack-pin.md'
        ).read_text()

    def test_contract_pins_official_artifact_and_does_not_claim_v012(self):
        self.assertEqual(self.contract['increment'], '4.58')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['officialUrl'], PIN_URL)
        self.assertEqual(self.contract['filename'], 'sam2.1_hiera_tiny.pt')
        self.assertEqual(self.contract['sizeBytes'], 156008466)
        self.assertEqual(self.contract['digestSha256'], PIN_SHA)
        self.assertEqual(self.contract['fileCount'], 1)
        self.assertEqual(
            self.contract['sourceRevision'],
            'aa9b8722d0585b661ded4b3dff1bd103540554ae',
        )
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
        self.assertFalse(self.contract['sam20CheckpointPinned'])
        self.assertFalse(self.contract['sam3Pinned'])
        self.assertFalse(self.contract['birefnetPinnedInThisSlice'])
        self.assertFalse(self.contract['lamaPinnedInThisSlice'])
        self.assertFalse(self.contract['unofficialQuantizationUsed'])
        self.assertFalse(self.contract['sam2LinuxRuntimeOpened'])
        self.assertFalse(self.contract['videoTrackingOpened'])
        self.assertFalse(self.contract['onnxOrCoremlConversionOpened'])
        self.assertFalse(self.contract['proposeSmartMaskWiringOpened'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertFalse(self.contract['v012Passed'])
        self.assertFalse(self.contract['v012RemainingAcceptanceMet'])
        self.assertFalse(self.contract['iouMedianInvented'])
        self.assertFalse(self.contract['identitySwitchMeasurementInvented'])
        self.assertFalse(self.contract['temporalInpaintReviewMedianInvented'])
        self.assertTrue(self.contract['i044RemainsPartial'])
        self.assertTrue(self.contract['v012RemainsBlocked'])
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
                [
                    'git', '-C', str(ROOT), 'show',
                    f'{BASE}:docs/implementation/task-status.json',
                ],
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

    def test_untouched_task_remaining_fields_keep_4_57_text(self):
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
        self.assertEqual(
            sha256(EV / 'facebookresearch-sam2.LICENSE'),
            LICENSE_SHA,
        )
        self.assertIn(PIN_URL, self.pins)
        self.assertIn(PIN_SHA, self.pins)
        self.assertIn('156008466', self.pins)
        self.assertIn('sam2.1_hiera_tiny.pt', self.pins)
        self.assertIn('torch-pth', self.pins)
        self.assertIn('packSam21HieraTiny', self.pins)
        self.assertNotIn('rnnoise@1.0.0', self.pins)
        self.assertNotIn('072824/sam2_hiera_tiny.pt', self.pins)
        self.assertIn(PIN_URL, self.plan)
        self.assertIn(PIN_SHA, self.adr)
        self.assertIn(V012_RA, self.plan)
        self.assertIn(V012_RA, self.adr)
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['v012RemainingAcceptanceMet'])
        self.assertEqual(self.report['digestSha256Measured'], PIN_SHA)
        self.assertTrue(self.report['digestMatchesPin'])
        self.assertTrue(self.report['allOfficialFilesMatchPin'])
        self.assertEqual(self.report['licenseStatus'], 'unknown')
        self.assertIsNone(self.report['grantRef'])
        self.assertTrue(ARTIFACT.is_file())
        self.assertEqual(ARTIFACT.stat().st_size, 156008466)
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
        self.assertIn('*.pt', gitignore)
        self.assertIn('*.pth', gitignore)


if __name__ == '__main__':
    unittest.main()
