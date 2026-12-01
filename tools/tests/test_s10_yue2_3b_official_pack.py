"""4.68 official yue2-3b@1.0.0 pin/install checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-yue2-3b-official-pack-v1'
LIB = ROOT / 'packages/studio_model_install'
CATALOG = '4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0'
REV_3B = '8f24312f187763b9854adeec87e437e2b03bbff1'
REV_VAE = '152733a19ad43aa67e367f9b5503ef8075bb5126'
LICENSE_SHA = (
    '060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0'
)
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
V018_RA = (
    '3份plan可roundtrip无字段丢失；3段生成至少2段审听≥3.5/5；'
    '分轨SR/时码对齐；缺许可默认警告而非商业硬阻。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
BASE = '6892c2bac690555d16ed73b444a32b8ac19d821f'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011', 'V-008', 'I-030', 'I-041', 'V-016',
)
PACK_ROOT = Path(
    '/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0'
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
    (
        '/workspace/studio-model-packs/acestep-1.5@1.0.0/'
        'versions/1.0.0/config.json',
        '74745ff704ea49164c3d2d1c99fc0670f3fc635a869f0aec2d1311e6a52d400a',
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


class Yue23bOfficialPackTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.pin = json.loads((EV / 'official-pin.json').read_text())
        cls.report = json.loads((EV / 'install-report.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.v017 = next(item for item in cls.status['tasks'] if item['id'] == 'V-017')
        cls.v018 = next(item for item in cls.status['tasks'] if item['id'] == 'V-018')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()
        cls.ids = (LIB / 'lib/src/pack_ids.dart').read_text()
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-yue2-3b-official-pack-pin-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0351-s10-yue2-3b-official-pack-pin.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()

    def test_contract_pins_official_yue2_snapshot_and_does_not_claim_v018(self):
        self.assertEqual(self.contract['increment'], '4.68')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(
            self.contract['officialUrl'],
            'https://huggingface.co/m-a-p/YuE2-3B',
        )
        self.assertEqual(
            self.contract['companionOfficialUrl'],
            'https://huggingface.co/m-a-p/YuE2-Vae',
        )
        self.assertEqual(self.contract['filename'], 'YuE2-3B')
        self.assertEqual(self.contract['packId'], 'yue2-3b@1.0.0')
        self.assertEqual(self.contract['sizeBytes'], 7827121998)
        self.assertEqual(self.contract['digestSha256'], CATALOG)
        self.assertEqual(self.contract['fileCount'], 43)
        self.assertEqual(self.contract['sourceRevision'], REV_3B)
        self.assertEqual(self.contract['companionSourceRevision'], REV_VAE)
        self.assertEqual(self.contract['payloadKind'], 'official-snapshot')
        self.assertTrue(self.contract['includesYuE23B'])
        self.assertTrue(self.contract['includesYuE2Vae'])
        self.assertTrue(self.contract['yuE2VaeLegacyNotThisPack'])
        self.assertTrue(self.contract['sheetSage2NotThisPack'])
        self.assertTrue(self.contract['mert2NotThisPack'])
        self.assertTrue(self.contract['installViaSharedModule'])
        self.assertTrue(self.contract['productionVerifyIsUpstreamDigest'])
        self.assertFalse(self.contract['studioPublisherRootInvented'])
        self.assertFalse(self.contract['studioSignatureForged'])
        self.assertEqual(self.contract['licenseStatus'], 'unknown')
        self.assertFalse(self.contract['grantRefMinted'])
        self.assertTrue(self.contract['allowWithWarning'])
        self.assertTrue(self.contract['ccByNc40WeightLicenseRecorded'])
        self.assertTrue(self.contract['apache20CodeLicenseRecorded'])
        self.assertTrue(self.contract['modelLicenseAddendumRecorded'])
        self.assertFalse(self.contract['rnnoisePackIdInvented'])
        self.assertFalse(self.contract['newScunetPackIdInvented'])
        self.assertFalse(self.contract['newCosyVoice3PackIdInvented'])
        self.assertFalse(self.contract['newOpenVoiceV2PackIdInvented'])
        self.assertFalse(self.contract['unofficialMirrorUsed'])
        self.assertTrue(self.contract['v017Gated'])
        self.assertEqual(self.contract['v017AnonymousWeightHttp'], 401)
        self.assertEqual(self.contract['v017ErrorCode'], 'GatedRepo')
        self.assertFalse(self.contract['v017Pinned'])
        self.assertTrue(self.contract['v017RemainsBlocked'])
        self.assertTrue(self.contract['v017RemainingAcceptanceUnchanged'])
        self.assertFalse(self.contract['yue2RuntimeOpened'])
        self.assertFalse(self.contract['v018ProbeOpened'])
        self.assertFalse(self.contract['acestepPackUninstalledInThisSlice'])
        self.assertFalse(self.contract['weightsCommittedToGit'])
        self.assertFalse(self.contract['licenseCoreTouched'])
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertTrue(self.contract['paidCloudAutoPromoteForbidden'])
        self.assertTrue(self.contract['manualEditAllowedWhenModelMissing'])
        self.assertFalse(self.contract['v018Passed'])
        self.assertFalse(self.contract['v018RemainingAcceptanceMet'])
        self.assertFalse(self.contract['listeningMedianInvented'])
        self.assertFalse(self.contract['planRoundtripRateInvented'])
        self.assertFalse(self.contract['stemAlignmentRateInvented'])
        self.assertTrue(self.contract['v018RemainsBlocked'])
        self.assertTrue(self.contract['v018RemainingAcceptanceUnchanged'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.v017['status'], 'blocked')
        self.assertEqual(self.v018['status'], 'blocked')
        self.assertFalse(self.v017['fullTaskComplete'])
        self.assertFalse(self.v018['fullTaskComplete'])
        self.assertEqual(self.v017['remainingAcceptance'], V017_RA)
        self.assertEqual(self.v018['remainingAcceptance'], V018_RA)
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
        prev017 = next(item for item in before['tasks'] if item['id'] == 'V-017')
        prev018 = next(item for item in before['tasks'] if item['id'] == 'V-018')
        self.assertEqual(
            self.v017['remainingAcceptance'], prev017['remainingAcceptance']
        )
        self.assertEqual(
            self.v018['remainingAcceptance'], prev018['remainingAcceptance']
        )
        self.assertTrue(
            self.v017['implementedScope'].startswith(prev017['implementedScope'])
        )
        self.assertTrue(
            self.v018['implementedScope'].startswith(prev018['implementedScope'])
        )
        self.assertTrue(
            self.v017['remainingScope'].startswith(prev017['remainingScope'])
        )
        self.assertTrue(
            self.v018['remainingScope'].startswith(prev018['remainingScope'])
        )
        self.assertNotEqual(
            self.v017['implementedScope'], prev017['implementedScope']
        )
        self.assertNotEqual(
            self.v018['implementedScope'], prev018['implementedScope']
        )

    def test_untouched_task_remaining_fields_keep_4_67_text(self):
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
        self.assertEqual(self.pin['fileCount'], 43)
        self.assertEqual(len(self.pin['files']), 43)
        self.assertEqual(catalog_digest(self.pin['files']), CATALOG)
        self.assertEqual(sum(f['sizeBytes'] for f in self.pin['files']), 7827121998)
        paths = {f['relativePath'] for f in self.pin['files']}
        self.assertIn('YuE2-3B/model.safetensors', paths)
        self.assertIn('YuE2-Vae/model.safetensors', paths)
        self.assertIn('YuE2-3B/LICENSE', paths)
        self.assertIn('YuE2-Vae/LICENSE', paths)
        self.assertIn('YuE2-3B/qwen.tiktoken', paths)
        self.assertFalse(any('YuE2-Vae-legacy' in p for p in paths))
        self.assertFalse(any('SheetSage' in p for p in paths))
        self.assertFalse(any('MERT' in p for p in paths))
        self.assertTrue(any(REV_3B in f['payloadUrl'] for f in self.pin['files']))
        self.assertTrue(any(REV_VAE in f['payloadUrl'] for f in self.pin['files']))
        self.assertEqual(self.pin['license']['status'], 'unknown')
        self.assertIsNone(self.pin['license']['grantRef'])
        self.assertEqual(
            self.pin['license']['warnings'], ['LICENSE_EVIDENCE_MISSING']
        )
        self.assertEqual(self.pin['license']['project']['licenseId'], 'cc-by-nc-4.0')
        self.assertEqual(
            self.pin['license']['project']['termsSha256'], LICENSE_SHA
        )
        self.assertEqual(sha256(EV / 'YuE2-3B.LICENSE'), LICENSE_SHA)
        self.assertIn('packYue23b', self.pins)
        self.assertIn("packYue23b = 'yue2-3b@1.0.0'", self.ids)
        self.assertNotIn("packId: 'rnnoise@1.0.0'", self.pins)
        self.assertNotIn('rnnoise@1.0.0', self.ids)
        self.assertIn('an RNNoise pack id', self.pins)
        self.assertNotIn('rnnoise@', self.pins)

    def test_plan_and_adr_name_official_yue2_gated_v017_and_non_claims(self):
        for text in (self.plan, self.adr, self.reviews):
            self.assertIn(REV_3B, text)
            self.assertIn(REV_VAE, text)
            self.assertIn('yue2-3b@1.0.0', text)
            self.assertIn('m-a-p/YuE2-3B', text)
            self.assertIn('YuE2-Vae', text)
            self.assertIn(CATALOG, text)
            self.assertIn('GatedRepo', text)
            self.assertIn('401', text)
            self.assertIn('stabilityai/stable-audio-open-small', text)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        self.assertIn('v018RemainingAcceptanceMet is false', self.plan)

    def test_install_report_and_independent_rehash(self):
        self.assertEqual(self.report['state'], 'installed')
        self.assertEqual(self.report['fileCount'], 43)
        self.assertEqual(self.report['sizeBytes'], 7827121998)
        self.assertEqual(self.report['digestSha256Measured'], CATALOG)
        self.assertTrue(self.report['digestMatchesPin'])
        self.assertTrue(self.report['allOfficialFilesMatchPin'])
        self.assertEqual(self.report['licenseStatus'], 'unknown')
        self.assertIn('LICENSE_EVIDENCE_MISSING', self.report['warnings'])
        self.assertIsNone(self.report['grantRef'])
        self.assertFalse(self.report['studioSignatureMinted'])
        self.assertFalse(self.report['yue2RuntimeOpened'])
        self.assertFalse(self.report['v018ProbeOpened'])
        self.assertFalse(self.report['v018RemainingAcceptanceMet'])
        self.assertEqual(self.report['v018Status'], 'blocked')
        self.assertTrue(self.report['acestepPackKept'])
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
        self.assertNotIn('Qwen3-1.7B-Q8_0.gguf', tracked)
        self.assertNotIn('YuE2-3B/model.safetensors', tracked)
        self.assertNotIn('YuE2-Vae/model.safetensors', tracked)


if __name__ == '__main__':
    unittest.main()
