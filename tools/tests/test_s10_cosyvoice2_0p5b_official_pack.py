"""4.54 official cosyvoice2-0.5b@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-cosyvoice2-0.5b-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
CATALOG_SHA = 'd82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5'
PIN_URL = 'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B'
LICENSE_SHA = 'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
V015_RA = (
    '可懂度/主观相似度中位目标≥3.5/5；未授权/已撤销输入执行=0；'
    '撤销后新生成与缓存命中=0；不得日志泄embedding。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
BASE = '81a8ad49e488b3c003834fa81e2a0a7ced24acd2'
PACK_ROOT = Path(
    '/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0'
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def catalog_digest(files):
    lines = ''.join(
        f"{item['relativePath']} {item['sizeBytes']} {item['digestSha256']}\n"
        for item in sorted(files, key=lambda item: item['relativePath'])
    )
    return hashlib.sha256(lines.encode('utf-8')).hexdigest()


class Cosyvoice20p5bOfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.i050 = next(item for item in cls.status['tasks'] if item['id'] == 'I-050')
        cls.v015 = next(item for item in cls.status['tasks'] if item['id'] == 'V-015')
        cls.i049 = next(item for item in cls.status['tasks'] if item['id'] == 'I-049')
        cls.v014 = next(item for item in cls.status['tasks'] if item['id'] == 'V-014')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.i010 = next(item for item in cls.status['tasks'] if item['id'] == 'I-010')
        cls.v009 = next(item for item in cls.status['tasks'] if item['id'] == 'V-009')
        cls.i046 = next(item for item in cls.status['tasks'] if item['id'] == 'I-046')
        cls.v010 = next(item for item in cls.status['tasks'] if item['id'] == 'V-010')
        cls.i047 = next(item for item in cls.status['tasks'] if item['id'] == 'I-047')
        cls.v013 = next(item for item in cls.status['tasks'] if item['id'] == 'V-013')
        cls.i048 = next(item for item in cls.status['tasks'] if item['id'] == 'I-048')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-cosyvoice2-0.5b-official-pack-pin-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0337-s10-cosyvoice2-0.5b-official-pack-pin.md'
        ).read_text()

    def test_contract_pins_official_snapshot_and_does_not_claim_v015(self):
        self.assertEqual(self.contract['increment'], '4.54')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['officialUrl'], PIN_URL)
        self.assertEqual(self.contract['filename'], 'CosyVoice2-0.5B')
        self.assertEqual(self.contract['sizeBytes'], 4856505002)
        self.assertEqual(self.contract['digestSha256'], CATALOG_SHA)
        self.assertEqual(
            self.contract['sourceRevision'],
            'eec1ae6c79877dbd9379285cf8789c9e0879293d',
        )
        self.assertEqual(self.contract['fileCount'], 19)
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
        self.assertFalse(self.contract['newCosyVoice3PackIdInvented'])
        self.assertFalse(self.contract['newOpenVoiceV2PackIdInvented'])
        self.assertFalse(self.contract['ttsfrdIncluded'])
        self.assertFalse(self.contract['v019Used'])
        self.assertFalse(self.contract['unofficialQuantizationUsed'])
        self.assertFalse(self.contract['whisperPackUninstalledInThisSlice'])
        self.assertFalse(self.contract['demucsPackUninstalledInThisSlice'])
        self.assertFalse(self.contract['realesrganPackUninstalledInThisSlice'])
        self.assertFalse(self.contract['kokoroPackUninstalledInThisSlice'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertFalse(self.contract['cloneRuntimeOpened'])
        self.assertFalse(self.contract['fakeTtsOrCloneEngineInvented'])
        self.assertFalse(self.contract['v015Passed'])
        self.assertFalse(self.contract['v015RemainingAcceptanceMet'])
        self.assertFalse(self.contract['intelligibilityMedianInvented'])
        self.assertFalse(self.contract['similarityMedianInvented'])
        self.assertFalse(self.contract['officialChineseGoldInvented'])
        self.assertFalse(self.contract['ttsClaimedAsSinging'])
        self.assertTrue(self.contract['i050RemainsPartial'])
        self.assertTrue(self.contract['v015RemainsBlocked'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.i050['status'], 'partial')
        self.assertFalse(self.i050['fullTaskComplete'])
        self.assertEqual(self.i050['remainingAcceptance'], '')
        self.assertEqual(self.v015['status'], 'blocked')
        self.assertFalse(self.v015['fullTaskComplete'])
        self.assertEqual(self.v015['remainingAcceptance'], V015_RA)
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))
        self.assertFalse(self.contract['i049RemainingFieldsTouched'])
        self.assertFalse(self.contract['v014RemainingFieldsTouched'])
        self.assertFalse(self.contract['i010RemainingFieldsTouched'])
        self.assertFalse(self.contract['v009RemainingFieldsTouched'])
        self.assertFalse(self.contract['i046RemainingFieldsTouched'])
        self.assertFalse(self.contract['v010RemainingFieldsTouched'])
        self.assertFalse(self.contract['i047RemainingFieldsTouched'])
        self.assertFalse(self.contract['v013RemainingFieldsTouched'])
        self.assertFalse(self.contract['i048RemainingFieldsTouched'])

    def test_untouched_task_remaining_fields_keep_4_53_text(self):
        import subprocess
        raw = subprocess.check_output(
            [
                'git', '-C', str(ROOT), 'show',
                f'{BASE}:docs/implementation/task-status.json',
            ],
            text=True,
        )
        before = json.loads(raw)
        before_map = {item['id']: item for item in before['tasks']}
        for task_id, current in (
            ('I-010', self.i010),
            ('V-009', self.v009),
            ('I-046', self.i046),
            ('V-010', self.v010),
            ('I-047', self.i047),
            ('V-013', self.v013),
            ('I-048', self.i048),
            ('I-049', self.i049),
            ('V-014', self.v014),
        ):
            prev = before_map[task_id]
            for field in (
                'remainingAcceptance',
                'remainingScope',
                'implementedScope',
            ):
                self.assertEqual(
                    current[field],
                    prev[field],
                    f'{task_id}.{field} was rewritten',
                )

    def test_pin_and_license_evidence_match_recorded_files(self):
        self.assertEqual(self.pin['payloadUrl'], PIN_URL)
        self.assertEqual(self.pin['digestSha256'], CATALOG_SHA)
        self.assertEqual(self.pin['fileCount'], 19)
        self.assertEqual(len(self.pin['files']), 19)
        self.assertEqual(catalog_digest(self.pin['files']), CATALOG_SHA)
        self.assertEqual(self.pin['license']['status'], 'unknown')
        self.assertIsNone(self.pin['license']['grantRef'])
        self.assertEqual(self.pin['license']['project']['termsSha256'], LICENSE_SHA)
        self.assertEqual(sha256(EV / 'FunAudioLLM-CosyVoice.LICENSE'), LICENSE_SHA)
        self.assertIn(PIN_URL, self.pins)
        self.assertIn(CATALOG_SHA, self.pins)
        self.assertIn('4856505002', self.pins)
        self.assertIn('official-snapshot', self.pins)
        self.assertIn('packCosyvoice20p5b', self.pins)
        self.assertIn('eec1ae6c79877dbd9379285cf8789c9e0879293d', self.pins)
        self.assertNotIn('rnnoise@1.0.0', self.pins)
        self.assertTrue(self.pin['sourceRevision']['ttsfrdNotIncluded'])
        self.assertIn(PIN_URL, self.plan)
        self.assertIn(CATALOG_SHA, self.adr)
        self.assertIn(V015_RA, self.plan)
        self.assertIn(V015_RA, self.adr)
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['v015RemainingAcceptanceMet'])
        self.assertEqual(self.report['digestSha256Measured'], CATALOG_SHA)
        self.assertTrue(self.report['digestMatchesPin'])
        self.assertEqual(self.report['licenseStatus'], 'unknown')
        self.assertIsNone(self.report['grantRef'])
        self.assertTrue(self.report['allOfficialFilesMatchPin'])
        artifact = Path(self.report['artifactPath'])
        self.assertTrue(artifact.is_dir())
        self.assertEqual(artifact, PACK_ROOT)
        total = 0
        for item in self.pin['files']:
            path = artifact / item['relativePath']
            self.assertTrue(path.is_file(), item['relativePath'])
            self.assertEqual(path.stat().st_size, item['sizeBytes'])
            self.assertEqual(sha256(path), item['digestSha256'])
            total += item['sizeBytes']
            self.assertFalse(str(item['relativePath']).find('ttsfrd') >= 0)
        self.assertEqual(total, 4856505002)
        whisper = Path(
            '/workspace/studio-model-packs/whisper-base@1.0.0/'
            'versions/1.0.0/ggml-base.bin'
        )
        self.assertTrue(whisper.is_file())
        self.assertEqual(
            sha256(whisper),
            '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe',
        )
        demucs = Path(
            '/workspace/studio-model-packs/demucs-htdemucs@1.0.0/'
            'versions/1.0.0/955717e8-8726e21a.th'
        )
        self.assertTrue(demucs.is_file())
        self.assertEqual(
            sha256(demucs),
            '8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4',
        )
        realesrgan = Path(
            '/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/'
            'versions/1.0.0/RealESRGAN_x4plus.pth'
        )
        self.assertTrue(realesrgan.is_file())
        self.assertEqual(
            sha256(realesrgan),
            '4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1',
        )
        kokoro = Path(
            '/workspace/studio-model-packs/kokoro-82m@1.0.0/'
            'versions/1.0.0/kokoro-v1_0.pth'
        )
        self.assertTrue(kokoro.is_file())
        self.assertEqual(
            sha256(kokoro),
            '496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4',
        )
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertTrue(license_core.is_file())
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        gitignore = (ROOT / '.gitignore').read_text()
        self.assertIn('*.pth', gitignore)
        self.assertIn('*.onnx', gitignore)
        self.assertIn('*.safetensors', gitignore)


if __name__ == '__main__':
    unittest.main()
