#!/usr/bin/env python3
"""SolarGram-iOS CI helpers: build log filtering, sideload config patching, and IPA verification."""
import argparse
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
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


def _extract_signing_identity(certs_dir: Path, p12_path: Path, password: str = '') -> str:
    public_cer = certs_dir / 'Public.cer'
    if public_cer.is_file():
        subject = subprocess.check_output(
            ['openssl', 'x509', '-inform', 'DER', '-in', str(public_cer), '-noout', '-subject', '-nameopt', 'oneline,-esc_msb'],
            text=True,
        ).strip()
        if 'CN = ' in subject:
            return subject.split('CN = ')[-1].split(',')[0].strip()

    for extra_flags in (['-legacy'], []):
        proc = subprocess.run(
            ['openssl', 'pkcs12', '-in', str(p12_path), '-passin', f'pass:{password}', '-nokeys', *extra_flags],
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        if proc.returncode != 0 or not proc.stdout:
            continue
        subject = subprocess.check_output(
            ['openssl', 'x509', '-noout', '-subject', '-nameopt', 'oneline,-esc_msb'],
            input=proc.stdout,
            text=True,
        ).strip()
        if 'CN = ' in subject:
            return subject.split('CN = ')[-1].split(',')[0].strip()

    raise SystemExit(f'Could not extract CN signing identity from {certs_dir}')


def refresh_codesigning(
    source_dir: Path,
    output_dir: Path,
    creation_iso: str = '2026-01-01T00:00:00Z',
    expiration_iso: str = '2030-10-20T00:00:00Z',
    ttl_days: int = 1750,
) -> None:
    if not source_dir.is_dir():
        raise SystemExit(f'Source codesigning directory does not exist: {source_dir}')
    p12_path = source_dir / 'certs' / 'SelfSigned.p12'
    if not p12_path.is_file():
        raise SystemExit(f'Missing SelfSigned.p12 in {p12_path}')

    if output_dir.exists():
        shutil.rmtree(output_dir)
    shutil.copytree(source_dir, output_dir)

    profiles_dir = output_dir / 'profiles'
    profiles = sorted(profiles_dir.glob('*.mobileprovision'))
    if not profiles:
        raise SystemExit(f'No .mobileprovision files found in {profiles_dir}')

    signing_identity = _extract_signing_identity(source_dir / 'certs', p12_path)
    keychain_name = 'solargram-refresh-profiles.keychain'
    keychain_pass = 'temp-solar-profiles'

    existing_raw = subprocess.check_output(
        ['security', 'list-keychains', '-d', 'user'],
        text=True,
    )
    existing_keychains = [
        line.strip().strip('"')
        for line in existing_raw.splitlines()
        if line.strip() and keychain_name not in line
    ]

    subprocess.run(['security', 'delete-keychain', keychain_name], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.check_call(['security', 'create-keychain', '-p', keychain_pass, keychain_name])
    try:
        subprocess.check_call(['security', 'list-keychains', '-d', 'user', '-s', keychain_name, *existing_keychains])
        subprocess.check_call(['security', 'set-keychain-settings', keychain_name])
        subprocess.check_call(['security', 'unlock-keychain', '-p', keychain_pass, keychain_name])
        subprocess.check_call([
            'security', 'import', str(p12_path),
            '-k', keychain_name, '-P', '',
            '-T', '/usr/bin/codesign', '-T', '/usr/bin/security',
        ])
        subprocess.check_call([
            'security', 'set-key-partition-list',
            '-S', 'apple-tool:,apple:', '-k', keychain_pass, keychain_name,
        ])

        for profile in profiles:
            decoded_xml = subprocess.check_output(['security', 'cms', '-D', '-i', str(profile)])
            with tempfile.NamedTemporaryFile(suffix='.plist', delete=False) as tf:
                tmp_plist = Path(tf.name)
                tf.write(decoded_xml)
            try:
                subprocess.check_call(['plutil', '-replace', 'CreationDate', '-date', creation_iso, str(tmp_plist)])
                subprocess.check_call(['plutil', '-replace', 'ExpirationDate', '-date', expiration_iso, str(tmp_plist)])
                subprocess.check_call(['plutil', '-replace', 'TimeToLive', '-integer', str(ttl_days), str(tmp_plist)])
                subprocess.run(['plutil', '-remove', 'DER-Encoded-Profile', str(tmp_plist)], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.check_call([
                    'security', 'cms', '-S',
                    '-k', keychain_name, '-N', signing_identity,
                    '-i', str(tmp_plist), '-o', str(profile),
                ])
            finally:
                tmp_plist.unlink(missing_ok=True)

            verified_xml = subprocess.check_output(['security', 'cms', '-D', '-i', str(profile)])
            verified = plistlib.loads(verified_xml)
            exp = verified.get('ExpirationDate')
            if exp is None or exp.year < 2030:
                raise SystemExit(f'Failed to update ExpirationDate on {profile.name}: {exp}')

        print(f'Refreshed {len(profiles)} provisioning profiles under {profiles_dir} (ExpirationDate={expiration_iso})')
    finally:
        if existing_keychains:
            subprocess.run(['security', 'list-keychains', '-d', 'user', '-s', *existing_keychains], check=False)
        subprocess.run(['security', 'delete-keychain', keychain_name], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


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

    p_ref = sub.add_parser('refresh-codesigning')
    p_ref.add_argument('--source', type=Path, required=True)
    p_ref.add_argument('--output', type=Path, required=True)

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
    if args.command == 'refresh-codesigning':
        refresh_codesigning(args.source, args.output)
        return 0
    return 1


if __name__ == '__main__':
    sys.exit(main())
