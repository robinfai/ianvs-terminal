"""Offline release guardrails: missing notes, drift and both credential modes."""
from pathlib import Path
import shutil
import tempfile
import unittest

import preflight


class PreflightTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for path in ('example/pubspec.yaml', 'example/macos/Runner/Info.plist',
                     'example/macos/Runner.xcodeproj/project.pbxproj',
                     'tools/release/build_macos_release.sh',
                     'native/core/Cargo.toml', 'native/completion_core/Cargo.toml',
                     'packages/ianvs_terminal_core/native/core/Cargo.toml',
                     'packages/ianvs_terminal_core/native/completion_core/Cargo.toml'):
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(preflight.ROOT / path, target)
        self.notes = self.root / 'docs/release/0.1.1.md'
        self.notes.parent.mkdir(parents=True)
        self.notes.write_text('# Trail 0.1.1\n\nRelease changes.\n')
        self.env = dict.fromkeys(preflight.REQUIRED, 'fixture')
        self.env.update(MACOS_SIGNING_IDENTITY='Developer ID Application: Fixture',
                        APPLE_ID='fixture', APPLE_TEAM_ID='fixture',
                        APPLE_APP_SPECIFIC_PASSWORD='fixture')

    def test_existing_flutter_release_override_and_test_bundle_versions(self):
        self.assertEqual(preflight.metadata(self.root, '0.1.1'), '0.1.0')

    def test_missing_empty_and_heading_only_notes_fail(self):
        for content in ('', ' \n', '# Only a title\n'):
            self.notes.write_text(content)
            with self.assertRaises(ValueError):
                preflight.metadata(self.root, '0.1.1')
        self.notes.unlink()
        with self.assertRaises(ValueError):
            preflight.metadata(self.root, '0.1.1')

    def test_mismatched_cargo_mirror_fails(self):
        path = self.root / 'native/core/Cargo.toml'
        path.write_text(path.read_text().replace('version = "0.1.0"', 'version = "0.2.0"', 1))
        with self.assertRaisesRegex(ValueError, 'Cargo core'):
            preflight.metadata(self.root, '0.1.1')

    def test_hardcoded_plist_version_fails(self):
        path = self.root / 'example/macos/Runner/Info.plist'
        path.write_text(path.read_text().replace('$(FLUTTER_BUILD_NAME)', '9.9.9'))
        with self.assertRaisesRegex(ValueError, 'CFBundleShortVersionString'):
            preflight.metadata(self.root, '0.1.1')

    def test_xcode_app_override_fails(self):
        path = self.root / 'example/macos/Runner.xcodeproj/project.pbxproj'
        path.write_text(path.read_text() + '\nbuildSettings = {\nMARKETING_VERSION = 9.9.9;\n};')
        with self.assertRaisesRegex(ValueError, 'Xcode MARKETING_VERSION'):
            preflight.metadata(self.root, '0.1.1')

    def test_invalid_target_cannot_escape_notes_directory(self):
        for version in ('../0.1.1', 'v0.1.1', '01.1.1', '1.2'):
            with self.assertRaises(ValueError):
                preflight.metadata(self.root, version)

    def test_both_authentication_modes_and_empty_secret_rejection(self):
        preflight.credentials(self.env)
        api = dict(self.env, NOTARY_API_KEY_BASE64='fixture', NOTARY_KEY_ID='fixture', NOTARY_ISSUER_ID='fixture')
        for key in ('APPLE_ID', 'APPLE_TEAM_ID', 'APPLE_APP_SPECIFIC_PASSWORD'):
            api.pop(key)
        preflight.credentials(api)
        for env in (self.env, api):
            for key in env:
                with self.subTest(key=key), self.assertRaises(ValueError):
                    preflight.credentials(dict(env, **{key: ' '}))

    def test_development_signing_identity_fails(self):
        with self.assertRaises(ValueError):
            preflight.credentials(dict(self.env, MACOS_SIGNING_IDENTITY='Apple Development: Fixture'))


if __name__ == '__main__':
    unittest.main()
