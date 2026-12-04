#!/usr/bin/env python3
"""Offline release metadata/configuration validation; never print secret values.

The workspace pubspec has no version. The app pubspec supplies the development
version; production builds deliberately override it with --build-name/--build-number.
Cargo crates have their own versions, with canonical/published mirrors kept equal.
"""
import argparse
import os
from pathlib import Path
import plistlib
import re
import tomllib

ROOT = Path(__file__).resolve().parents[2]
VERSION = r'(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)'
REQUIRED = ('MACOS_CERTIFICATE_P12_BASE64', 'MACOS_CERTIFICATE_PASSWORD',
            'MACOS_PROVISIONPROFILE_BASE64', 'SPARKLE_PRIVATE_KEY',
            'SPARKLE_PUBLIC_KEY', 'MACOS_SIGNING_IDENTITY')


def credentials(env):
    notary = ('NOTARY_API_KEY_BASE64', 'NOTARY_KEY_ID', 'NOTARY_ISSUER_ID') if env.get(
        'NOTARY_API_KEY_BASE64', '').strip() else (
        'APPLE_ID', 'APPLE_TEAM_ID', 'APPLE_APP_SPECIFIC_PASSWORD')
    missing = [name for name in REQUIRED + notary if not env.get(name, '').strip()]
    if missing:
        raise ValueError('Configure release secrets/variables: ' + ', '.join(missing))
    if not env['MACOS_SIGNING_IDENTITY'].startswith('Developer ID Application:'):
        raise ValueError('Public releases require a Developer ID Application identity')


def metadata(root, version):
    if not re.fullmatch(VERSION, version):
        raise ValueError('Release version must be major.minor.patch')
    notes = root / 'docs/release' / (version + '.md')
    if not notes.is_file() or not any(line.strip() and not line.lstrip().startswith('#')
                                    for line in notes.read_text().splitlines()):
        raise ValueError(f'Missing non-empty release notes: docs/release/{version}.md')
    app = (root / 'example/pubspec.yaml').read_text()
    match = re.search(r'^version:\s*(' + VERSION + r')\+([0-9]+)\s*$', app, re.M)
    if not match:
        raise ValueError('example/pubspec.yaml needs a valid version and build number')
    info = plistlib.loads((root / 'example/macos/Runner/Info.plist').read_bytes())
    # Explicit Flutter substitutions must remain connected to the release flags.
    for key, variable in [('CFBundleShortVersionString', 'FLUTTER_BUILD_NAME'),
                          ('CFBundleVersion', 'FLUTTER_BUILD_NUMBER')]:
        if info.get(key) != '$(' + variable + ')':
            raise ValueError(f'macOS {key} must use $({variable})')
    project = (root / 'example/macos/Runner.xcodeproj/project.pbxproj').read_text()
    for block in re.findall(r'buildSettings = \{(.*?)\n\s*\};', project, re.S):
        if 'RunnerTests' in block:
            continue  # Independent test bundle, not the released application.
        for key, expected in [('MARKETING_VERSION', match[1]),
                              ('CURRENT_PROJECT_VERSION', match[2]),
                              ('FLUTTER_BUILD_NAME', match[1]),
                              ('FLUTTER_BUILD_NUMBER', match[2])]:
            value = re.search(r'\b' + key + r'\s*=\s*"?([^;"\n]+)"?;', block)
            if value and value[1].strip() not in (expected, '$(inherited)'):
                raise ValueError(f'Xcode {key} conflicts with the app pubspec')
    for crate in ('core', 'completion_core'):
        canonical = tomllib.loads((root / f'native/{crate}/Cargo.toml').read_text())['package']
        mirrored = tomllib.loads((root / f'packages/ianvs_terminal_core/native/{crate}/Cargo.toml').read_text())['package']
        if canonical['version'] != mirrored['version']:
            raise ValueError(f'Cargo {crate} canonical/published versions differ')
    # Check the existing release builder still passes the same effective version
    # and build number to Flutter; do not force independent crate versions to v1.1.N.
    builder = (root / 'tools/release/build_macos_release.sh').read_text()
    for flag in ('--build-name="$RELEASE_VERSION"', '--build-number="$RELEASE_BUILD"'):
        if flag not in builder:
            raise ValueError('Release builder no longer propagates ' + flag)
    return match[1]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--version', required=True)
    parser.add_argument('--credentials', action='store_true')
    args = parser.parse_args()
    source_version = metadata(ROOT, args.version)
    if args.credentials:
        credentials(os.environ)
    print(f'Release preflight passed: app source {source_version}; effective release {args.version}')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, KeyError) as error:
        raise SystemExit(str(error))
