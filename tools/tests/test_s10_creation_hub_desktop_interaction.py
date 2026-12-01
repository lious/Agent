"""4.91 creation hub, platform UX, and desktop interaction checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / 'docs/implementation/evidence/s10-creation-hub-desktop-interaction-v1'
LICENSE_CORE_SHA = (
    '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683'
)
BASE = 'c52fa6d2c33af778a0abe2a65bec6ea1ed2add7b'
IO_IMPORT = re.compile(r"""import\s+['"]dart:io['"]""")
NEW_LIBS = (
    'packages/studio_editor_ui/lib/desktop_interaction.dart',
    'packages/studio_editor_ui/lib/studio_platform_ux.dart',
    'packages/studio_editor_ui/lib/creation_drafts.dart',
    'packages/studio_editor_ui/lib/workbench_session.dart',
    'packages/studio_editor_ui/lib/shell_panel_host.dart',
    'packages/studio_editor_ui/lib/settings_capability_center.dart',
    'packages/studio_editor_ui/lib/creation_hub.dart',
    'packages/studio_editor_ui/lib/desktop_workbench_shell.dart',
    'packages/studio_editor_ui/lib/studio_desktop_shell_app.dart',
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status['tasks'] if item['id'] == task_id)


def extract(source: str, start: str, end: str) -> str:
    a = source.index(start)
    b = source.index(end, a)
    return source[a:b]


class CreationHubDesktopInteractionGuardrailTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / 'contract.json').read_text())
        cls.status = json.loads(
            (ROOT / 'docs/implementation/task-status.json').read_text()
        )
        cls.xd = json.loads(
            (ROOT / 'docs/implementation/multidevice-status.json').read_text()
        )
        cls.plan = (
            ROOT / 'docs/studio/spec/s1-creation-hub-and-desktop-interaction-v1.md'
        ).read_text()
        cls.adr = (
            ROOT / 'docs/adr/0374-creation-hub-and-desktop-interaction.md'
        ).read_text()
        cls.reviews = (EV / 'reviews.md').read_text()
        cls.hub = (
            ROOT / 'packages/studio_editor_ui/lib/creation_hub.dart'
        ).read_text()
        cls.platform = (
            ROOT / 'packages/studio_editor_ui/lib/studio_platform_ux.dart'
        ).read_text()
        cls.demo = (ROOT / 'apps/studio_demo/lib/main.dart').read_text()
        cls.web = (ROOT / 'apps/studio_web/lib/main.dart').read_text()
        cls.store = (
            ROOT / 'packages/studio_store/lib/studio_store.dart'
        ).read_text()

    def test_contract_and_counts(self):
        self.assertEqual(self.contract['increment'], '4.91')
        self.assertEqual(self.contract['base'], BASE)
        self.assertEqual(self.contract['adr'], '0374')
        self.assertFalse(self.contract['dartIoImportedByNewLibraries'])
        self.assertFalse(self.contract['i055Claimed'])
        self.assertFalse(self.contract['i061Claimed'])
        self.assertFalse(self.contract['i035Claimed'])
        self.assertFalse(self.contract['settingsPanelsTiledOnHub'])
        self.assertEqual(
            self.status['counts'],
            {'complete': 0, 'partial': 62, 'planned': 12, 'blocked': 13},
        )
        self.assertEqual(
            self.xd['counts'],
            {'complete': 0, 'partial': 8, 'planned': 1, 'blocked': 1},
        )
        self.assertEqual(task(self.status, 'I-035')['status'], 'planned')
        self.assertEqual(task(self.status, 'I-055')['status'], 'planned')
        self.assertEqual(task(self.status, 'I-061')['status'], 'planned')
        base_status = json.loads(
            subprocess.check_output(
                ['git', 'show', f'{BASE}:docs/implementation/task-status.json'],
                cwd=ROOT,
            )
        )
        for tid in (
            'I-035',
            'I-045',
            'I-043',
            'I-005',
            'I-016',
            'I-017',
            'I-018',
            'I-019',
            'I-061',
            'V-026',
            'I-059',
            'V-006',
            'I-055',
            'I-025',
            'I-008',
            'V-017',
            'V-025',
            'I-004',
        ):
            self.assertEqual(
                task(self.status, tid)['remainingAcceptance'],
                task(base_status, tid)['remainingAcceptance'],
                tid,
            )
            self.assertEqual(
                task(self.status, tid)['status'],
                task(base_status, tid)['status'],
                tid,
            )

    def test_official_acceptance_license_and_constructors(self):
        for tid in (
            'I-025',
            'I-008',
            'I-055',
            'I-061',
            'I-035',
            'I-045',
        ):
            text = task(self.status, tid)['remainingAcceptance']
            self.assertIn(text, self.adr)
            self.assertIn(text, self.reviews)
        license_core = (
            ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        )
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        versions = [
            int(n) for n in re.findall(r'_db\.userVersion = (\d+)', self.store)
        ]
        self.assertEqual(max(versions), 9)
        base_ui = subprocess.check_output(
            ['git', 'show', f'{BASE}:packages/studio_editor_ui/lib/studio_editor_ui.dart'],
            cwd=ROOT,
            text=True,
        )
        current_ui = (
            ROOT / 'packages/studio_editor_ui/lib/studio_editor_ui.dart'
        ).read_text()
        start = 'class FoundationApp extends StatefulWidget {'
        end = 'class _FoundationAppState'
        self.assertEqual(
            extract(current_ui, start, end),
            extract(base_ui, start, end),
        )
        base_web = subprocess.check_output(
            ['git', 'show', f'{BASE}:apps/studio_web/lib/main.dart'],
            cwd=ROOT,
            text=True,
        )
        start = 'class WebStudioApp extends StatefulWidget {'
        end = 'class _WebStudioState'
        self.assertEqual(extract(self.web, start, end), extract(base_web, start, end))

    def test_web_safe_sources_architecture_and_wiring(self):
        for rel in NEW_LIBS:
            text = (ROOT / rel).read_text()
            self.assertIsNone(IO_IMPORT.search(text), rel)
        self.assertIn('StudioPlatformUxProfile', self.platform)
        self.assertIn('macOSDesktop', self.platform)
        self.assertIn('linuxDesktop', self.platform)
        self.assertIn('webDesktop', self.platform)
        self.assertIn('mobileCompact', self.platform)
        self.assertIn('settingsCenter', self.platform)
        self.assertIn('workbenchDrawer', self.platform)
        self.assertIn('CreationHubScreen', self.hub)
        self.assertIn('code-layer creation hub / desktop shell', self.hub)
        self.assertNotIn('ModelPackManagerPanel', self.hub)
        self.assertNotIn('HwCodecDiagnosticsPanel', self.hub)
        self.assertNotIn('ReleaseCompliancePanel', self.hub)
        self.assertNotIn('SubscriptionPaywallPanel', self.hub)
        self.assertIn('StudioDesktopShellApp', self.demo)
        self.assertIn('StudioDesktopShellApp', self.web)
        self.assertIn('浏览器草稿（IndexedDB）', self.plan)
        self.assertIn('设置与能力', self.plan)
        self.assertIn('StudioPlatformUxProfile', self.plan)
        self.assertIn('CreationHubScreen', self.adr)

    def test_reviews_mention_platforms_and_redlines(self):
        lowered = self.reviews.lower()
        self.assertIn('macos', lowered)
        self.assertIn('linux', lowered)
        self.assertIn('web', lowered)
        self.assertIn('mobile', lowered)
        self.assertIn('i-055', lowered)
        self.assertIn('0/62/12/13', lowered)


if __name__ == '__main__':
    unittest.main()
