#!/usr/bin/env python3
"""SolarGram-iOS CI helpers: build log filtering, sideload config patching, and IPA verification."""
import argparse
import json
import os
import plistlib
import re
import subprocess
import sys
import time
import zipfile
from pathlib import Path

_QUIET_DIAGNOSTIC = re.compile(r'^\S+:\d+:\d+: (warning|note|remark): ')
_PROGRESS = re.compile(r'^\[[\d,]+ / [\d,]+\] ')


def filter_build_output(lines, write, log_file=None, interval=30.0):
    quiet = False
    last_progress = None
    for line in lines:
        if log_file is not None:
            log_file.write(line)
        if _QUIET_DIAGNOSTIC.match(line):
            quiet = True
            continue
        if quiet and (line[:1] in (' ', '\t', '|') or not line.strip()):
            continue
        quiet = False
        if _PROGRESS.match(line):
            now = time.monotonic()
            if last_progress is not None and now - last_progress < interval:
                continue
            last_progress = now
        write(line)


def prepare_config(template_path: Path, output_path: Path) -> None:
    api_id = os.environ.get('TELEGRAM_API_ID', '').strip()
    api_hash = os.environ.get('TELEGRAM_API_HASH', '').strip()
    if not api_id or not api_hash:
        raise SystemExit(
            'Missing required GitHub Secrets: TELEGRAM_API_ID and TELEGRAM_API_HASH. '
            'Create an app at https://my.telegram.org/apps and add both repository secrets.'
        )
    if not re.fullmatch(r'[1-9][0-9]{0,9}', api_id) or int(api_id) > 2147483647:
        raise SystemExit('TELEGRAM_API_ID must be a positive 32-bit integer.')
    if not re.fullmatch(r'[0-9a-fA-F]{32}', api_hash):
        raise SystemExit('TELEGRAM_API_HASH must be a 32-char hexadecimal string.')

    cfg = json.loads(template_path.read_text(encoding='utf-8'))
    # Keep bundle_id/team_id synced with build-system/fake-codesigning profiles.
    cfg['bundle_id'] = 'ph.telegra.Telegraph'
    cfg['team_id'] = 'C67CF9S4VU'
    cfg['enable_siri'] = False
    cfg['enable_icloud'] = False
    cfg['api_id'] = api_id
    cfg['api_hash'] = api_hash

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(cfg, indent='\t') + '\n', encoding='utf-8')
    try:
        output_path.chmod(0o600)
    except OSError:
        pass
    print(
        f"Configured SolarGram CI: bundle_id={cfg['bundle_id']}, "
        f"team_id={cfg['team_id']}, siri={cfg['enable_siri']}, icloud={cfg['enable_icloud']}"
    )


def run_filtered_command(cmd, log_path: Path) -> int:
    print('+ ' + ' '.join(cmd), flush=True)
    log_path.parent.mkdir(parents=True, exist_ok=True)
    with log_path.open('w', encoding='utf-8', errors='replace') as lf:
        proc = subprocess.Popen(
            cmd,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
            errors='replace',
        )
        assert proc.stdout is not None
        filter_build_output(proc.stdout, lambda s: print(s, end='', flush=True), log_file=lf)
        return proc.wait()


def verify_ipa(ipa_path: Path, expected_bundle_id: str) -> dict:
    if not ipa_path.is_file():
        raise SystemExit(f'IPA not found: {ipa_path}')
    with zipfile.ZipFile(ipa_path) as zf:
        corrupt = zf.testzip()
        if corrupt:
            raise SystemExit(f'Corrupt archive member in IPA: {corrupt}')
        names = zf.namelist()
        plists = [n for n in names if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist', n)]
        if len(plists) != 1:
            raise SystemExit(f'Expected 1 main Info.plist in IPA, found {len(plists)}')
        app_root = plists[0].rsplit('/', 1)[0]
        info = plistlib.loads(zf.read(plists[0]))
        if info.get('CFBundleIdentifier') != expected_bundle_id:
            raise SystemExit(
                f"Unexpected CFBundleIdentifier={info.get('CFBundleIdentifier')} "
                f"(expected {expected_bundle_id})"
            )
        if 'iPhoneOS' not in info.get('CFBundleSupportedPlatforms', []):
            raise SystemExit('IPA is not built for iPhoneOS device architecture')
        executable = f"{app_root}/{info['CFBundleExecutable']}"
        if executable not in names or zf.getinfo(executable).file_size == 0:
            raise SystemExit(f'Missing or empty main executable: {executable}')
        has_prov = any(n.startswith(f'{app_root}/embedded.mobileprovision') for n in names)
        has_sig = any(n.startswith(f'{app_root}/_CodeSignature/') for n in names)
        return {
            'bundle_id': info.get('CFBundleIdentifier'),
            'display_name': info.get('CFBundleDisplayName'),
            'short_version': info.get('CFBundleShortVersionString'),
            'bundle_version': info.get('CFBundleVersion'),
            'size_bytes': ipa_path.stat().st_size,
            'has_mobileprovision': has_prov,
            'has_codesignature': has_sig,
        }


def main() -> int:
    parser = argparse.ArgumentParser(description='SolarGram-iOS CI build helper')
    sub = parser.add_subparsers(dest='command', required=True)

    p_cfg = sub.add_parser('prepare-config')
    p_cfg.add_argument('--template', type=Path, required=True)
    p_cfg.add_argument('--output', type=Path, required=True)

    p_run = sub.add_parser('run-filtered')
    p_run.add_argument('--log', type=Path, required=True)
    p_run.add_argument('cmd', nargs=argparse.REMAINDER)

    p_ver = sub.add_parser('verify-ipa')
    p_ver.add_argument('--ipa', type=Path, required=True)
    p_ver.add_argument('--bundle-id', type=str, default='ph.telegra.Telegraph')

    args = parser.parse_args()
    if args.command == 'prepare-config':
        prepare_config(args.template, args.output)
        return 0
    if args.command == 'run-filtered':
        cmd = args.cmd
        if cmd and cmd[0] == '--':
            cmd = cmd[1:]
        if not cmd:
            raise SystemExit('No command passed to run-filtered')
        return run_filtered_command(cmd, args.log)
    if args.command == 'verify-ipa':
        meta = verify_ipa(args.ipa, args.bundle_id)
        print('Verified IPA:', json.dumps(meta, indent=2))
        return 0
    return 1


if __name__ == '__main__':
    sys.exit(main())
