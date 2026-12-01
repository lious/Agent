"""4.72 editor model catalog / gated-token wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-editor-ui-model-catalog-gated-wiring-v1'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
I033_FUND = '真实资金对账仍未打开'
I033_GRANT = '不代表许可grant'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '4d6e90706ee9e45b6ab4f1bdef03c69c57d98405'
IO_IMPORT = re.compile(r'''import\s+['"]dart:io['"]''')
SAFE = (
    ROOT / 'packages/studio_editor_ui/lib/model_pack_manager.dart',
    ROOT / 'packages/studio_model_install/lib/studio_model_install_catalog.dart',
    ROOT / 'packages/studio_model_install/lib/src/gated_types.dart',
    ROOT / 'packages/studio_model_install/lib/src/official_pins.dart',
    ROOT / 'packages/studio_model_install/lib/src/pack_ids.dart',
    ROOT / 'packages/studio_model_install/lib/src/codes.dart',
)
UNTOUCHED_SAMPLE = (
    'V-017', 'V-018', 'V-025', 'I-028', 'I-036', 'I-037', 'I-033',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class EditorUiModelCatalogWiringTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.plan = (
            ROOT / 'docs/studio/spec/s10-editor-ui-model-catalog-gated-wiring-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0355-s10-editor-ui-model-catalog-gated-wiring.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.panel = (
            ROOT / 'packages/studio_editor_ui/lib/model_pack_manager.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.72')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0355')
        self.assertFalse(self.contract['pinnedDigestsReady'])
        self.assertFalse(self.contract['tokenPersisted'])
        self.assertFalse(self.contract['grantMinted'])
        self.assertFalse(self.contract['dartIoImportedByPanel'])
        self.assertFalse(self.contract['v017Passed'])
        self.assertTrue(self.contract['v017RemainsBlocked'])
        self.assertEqual(self.contract['v017RemainingAcceptance'], V017_RA)
        self.assertEqual(self.contract['userVersion'], 9)
        self.assertEqual(self.status['counts'], {
            'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13,
        })
        self.assertEqual(self.status['fullTasksCompleted'], 0)
        v017 = next(t for t in self.status['tasks'] if t['id'] == 'V-017')
        self.assertEqual(v017['status'], 'blocked')
        self.assertEqual(v017['remainingAcceptance'], V017_RA)
        i033 = next(t for t in self.status['tasks'] if t['id'] == 'I-033')
        self.assertIn(I033_FUND, json.dumps(i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(i033, ensure_ascii=False))

    def test_untouched_task_fields_keep_4_71_text(self):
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
            'remainingAcceptance', 'remainingScope', 'implementedScope',
            'status', 'evidence', 'blockers',
        )
        for task_id in UNTOUCHED_SAMPLE:
            for field in fields:
                self.assertEqual(
                    after_by[task_id].get(field),
                    before_by[task_id].get(field),
                    f'{task_id}.{field} changed',
                )

    def test_web_safe_sources_and_docs(self):
        for path in SAFE:
            self.assertIsNone(
                IO_IMPORT.search(path.read_text()),
                f'{path} imports dart:io',
            )
        for text in (self.plan, self.adr, self.reviews, self.panel):
            self.assertIn('EditorModelCatalogController', text)
            self.assertIn('ModelPackManagerPanel', text)
            self.assertIn(V017_RA, text)
        self.assertIn('obscureText: true', self.panel)
        self.assertIn('GATED_TOKEN_REQUIRED', self.plan)
        self.assertIn('## Review 1 — plan binding', self.reviews)
        self.assertIn('## Review 2 — acceptance gates', self.reviews)
        self.assertIn('## Review 3 — non-claims', self.reviews)
        license_core = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)


if __name__ == '__main__':
    unittest.main()
