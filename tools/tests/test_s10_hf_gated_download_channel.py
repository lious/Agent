"""4.71 client Hugging Face gated download channel checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-hf-gated-download-channel-v1'
LIB = ROOT / 'packages/studio_model_install'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '2848a8cd83af7c43bb620e9cf67953e48c4fd471'
CARD = 'https://huggingface.co/stabilityai/stable-audio-open-small'
UNTOUCHED = (
    'I-010', 'V-009', 'I-046', 'V-010', 'I-047', 'V-013', 'I-048',
    'I-049', 'V-014', 'I-050', 'V-015', 'I-044', 'V-012', 'I-033',
    'I-005', 'I-012', 'I-001', 'I-003', 'I-025', 'I-037',
    'I-043', 'V-011', 'V-008', 'I-030', 'I-041', 'V-016',
    'V-018', 'V-025', 'I-028', 'I-036',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class HfGatedDownloadChannelTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.v017 = next(item for item in cls.status['tasks'] if item['id'] == 'V-017')
        cls.v018 = next(item for item in cls.status['tasks'] if item['id'] == 'V-018')
        cls.v025 = next(item for item in cls.status['tasks'] if item['id'] == 'V-025')
        cls.i033 = next(item for item in cls.status['tasks'] if item['id'] == 'I-033')
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-hf-gated-download-channel-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0354-s10-hf-gated-download-channel.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.channel = (LIB / 'lib/src/gated_download.dart').read_text()
        cls.codes = (LIB / 'lib/src/codes.dart').read_text()
        cls.pins = (LIB / 'lib/src/official_pins.dart').read_text()

    def test_contract_and_v017_stay_honestly_blocked(self):
        self.assertEqual(self.contract['increment'], '4.71')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0354')
        self.assertEqual(self.contract['cardUrl'], CARD)
        self.assertFalse(self.contract['pinnedDigestsReady'])
        self.assertFalse(self.contract['officialPinAdded'])
        self.assertFalse(self.contract['unofficialMirrorUsed'])
        self.assertFalse(self.contract['tokenPersisted'])
        self.assertFalse(self.contract['grantMinted'])
        self.assertFalse(self.contract['v017Passed'])
        self.assertTrue(self.contract['v017RemainsBlocked'])
        self.assertTrue(self.contract['v017RemainingAcceptanceUnchanged'])
        self.assertEqual(self.contract['v017RemainingAcceptance'], V017_RA)
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertFalse(self.contract['frozenTestsRewritten'])
        self.assertFalse(self.contract['weightsCommitted'])
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.v017['status'], 'blocked')
        self.assertFalse(self.v017['fullTaskComplete'])
        self.assertEqual(self.v017['remainingAcceptance'], V017_RA)
        self.assertEqual(self.v018['status'], 'blocked')
        self.assertEqual(self.v025['status'], 'planned')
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
        prev = next(item for item in before['tasks'] if item['id'] == 'V-017')
        self.assertEqual(self.v017['remainingAcceptance'], prev['remainingAcceptance'])
        self.assertTrue(
            self.v017['implementedScope'].startswith(prev['implementedScope'])
        )
        self.assertTrue(
            self.v017['remainingScope'].startswith(prev['remainingScope'])
        )
        self.assertNotEqual(
            self.v017['implementedScope'], prev['implementedScope']
        )
        self.assertIn(
            'evidence/s10-hf-gated-download-channel-v1/',
            self.v017['evidence'],
        )

    def test_untouched_task_remaining_fields_keep_4_70_text(self):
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

    def test_plan_adr_channel_and_reviews_name_official_path(self):
        for text in (self.plan, self.adr, self.reviews, self.channel):
            self.assertIn(CARD, text)
            self.assertIn(V017_RA, text)
            self.assertIn('GatedDownloadAuthChannel', text)
        self.assertIn('followRedirects = false', self.channel)
        self.assertIn('GATED_TOKEN_REQUIRED', self.codes)
        self.assertIn('GATED_AUTH_HOST_DISALLOWED', self.codes)
        self.assertIn('GATED_AUTH_UNAUTHORIZED', self.codes)
        self.assertIn('GATED_LICENSE_NOT_ACCEPTED', self.codes)
        self.assertIn('pinnedDigestsReady = false', self.channel)
        self.assertIn('officialV017StableAudioOpenSmallRepo', self.pins)
        self.assertNotIn('officialStudioPackPins[', self.channel)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)


if __name__ == '__main__':
    unittest.main()
