"""4.79 XD-008 collaborative edit wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-xd008-collab-edit-v1'
PKG = ROOT / 'packages/studio_collab_edit'
V017_RA = (
    '4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；'
    '无网络、无OOM；无法完整导出则保持实验。'
)
V025_RA = (
    '已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；'
    '同hash同参数付费解析≤1；删除后命中=0。'
)
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = '68e9eea5a4622e067b3c20a164377798f3db31dc'
XD008_REMAINING = 'Workers cannot directly edit project; no LWW/CRDT claim'
IO_IMPORT = re.compile(r'''import\s+['"]dart:io['"]''')
SAFE_LIBS = tuple((PKG / 'lib').rglob('*.dart'))
FROZEN = (
    'tools/tests/test_s10_hf_gated_download_channel.py',
    'tools/tests/test_s10_editor_ui_model_catalog_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_action_runner_wiring.py',
    'tools/tests/test_s10_editor_desktop_full_runtime_gated_wiring.py',
    'tools/tests/test_s10_editor_ui_ai_project_writeback_undo.py',
    'tools/tests/test_s10_editor_ui_model_pack_transfer_progress_uninstall.py',
    'tools/tests/test_s10_web_linux_build_walkthrough.py',
    'tools/tests/test_s10_ffmpeg_lgpl_hw_codec_ports.py',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


class Xd008CollabEditGuardrailTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.xd = json.loads(
            (ROOT / 'docs/implementation/multidevice-status.json').read_text()
        )
        cls.plan = (ROOT / 'docs/studio/spec/s10-xd008-collab-edit-v1.md').read_text()
        cls.adr = (
            ROOT / 'docs/adr/0362-xd008-collab-edit-proposal-conflict.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.roadmap = (EV / 'roadmap-increments-4.80.md').read_text()
        cls.barrel = (PKG / 'lib/studio_collab_edit.dart').read_text()
        cls.store = (ROOT / 'packages/studio_store/lib/studio_store.dart').read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.79')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0362')
        self.assertFalse(self.contract['dartIoImportedByWebSafeBarrel'])
        self.assertFalse(self.contract['xd008MarkedCompleteOrPartial'])
        self.assertFalse(self.contract['lwwOrCrdtClaimed'])
        self.assertFalse(self.contract['editProposalsTableAdded'])
        self.assertEqual(self.contract['sqliteUserVersion'], 9)
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        xd008 = next(t for t in self.xd['tasks'] if t['id'] == 'XD-008')
        self.assertEqual(xd008['status'], 'planned')
        self.assertEqual(xd008['verifiedScopeOrRemaining'], XD008_REMAINING)
        self.assertFalse(xd008['fullTaskComplete'])

    def test_official_acceptance_and_license_untouched(self):
        blob = json.dumps(self.status, ensure_ascii=False)
        self.assertIn(V017_RA, blob)
        self.assertIn(V025_RA, blob)
        self.assertIn(V017_RA, self.adr)
        self.assertIn(V025_RA, self.adr)
        license_core = (
            ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        )
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        versions = [int(n) for n in re.findall(r'_db\.userVersion = (\d+)', self.store)]
        self.assertEqual(max(versions), 9)
        self.assertNotIn('userVersion = 10', self.store)
        self.assertNotIn('edit_proposals', self.store)

    def test_web_safe_core_and_protocol_binding(self):
        self.assertTrue(SAFE_LIBS)
        for path in SAFE_LIBS:
            text = path.read_text()
            self.assertIsNone(
                IO_IMPORT.search(text),
                f'{path} must not import dart:io',
            )
        session = (PKG / 'lib/src/collab_session.dart').read_text()
        resolution = (PKG / 'lib/src/conflict_resolution.dart').read_text()
        for name in (
            'acceptLocal',
            'acceptRemote',
            'manualMerge',
            'rebaseProposal',
        ):
            self.assertIn(name, resolution)
            self.assertIn(name, session)
        codes = (PKG / 'lib/src/codes.dart').read_text()
        self.assertIn('WORKER_DIRECT_EDIT_FORBIDDEN', codes)
        self.assertIn('workerDirectEditForbidden', session)
        self.assertIn('proposal_noop_duplicate', session)
        self.assertIn('single-writer', self.plan.lower())
        self.assertIn('LWW', self.adr)
        self.assertIn('CRDT', self.adr)
        self.assertIn('4.80', self.roadmap)
        self.assertIn('Subscription', self.roadmap)
        panel = (
            ROOT / 'packages/studio_editor_ui/lib/collab_edit_panel.dart'
        ).read_text()
        self.assertIsNone(IO_IMPORT.search(panel))
        self.assertIn('CollabEditPanel', panel)
        foundation = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        self.assertIn('CollabEditPanel(controller: _collab)', foundation)
        web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        self.assertIn('CollabEditPanel(controller: _collab!)', web)

    def test_frozen_guardrails_and_base(self):
        for rel in FROZEN:
            current = sha256(ROOT / rel)
            official = subprocess.check_output(
                ['git', 'show', f'{BASE}:{rel}'],
                cwd=ROOT,
            )
            digest = hashlib.sha256(official).hexdigest()
            self.assertEqual(current, digest, rel)
        lowered = self.reviews.lower()
        self.assertIn('architecture', lowered)
        self.assertIn('idempotency', lowered)
        self.assertIn('redline', lowered)


if __name__ == '__main__':
    unittest.main()
