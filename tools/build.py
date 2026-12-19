#!/usr/bin/env python3
"""Build deterministic archives from an explicit runtime inventory, outside git."""
import argparse
import hashlib
import json
import re
from pathlib import Path
import zipfile
from api_reference import check_freshness

ROOT = Path(__file__).resolve().parents[1]
TOP = ('info.json', 'data.lua', 'data-final-fixes.lua', 'control.lua', 'settings.lua', 'README.md', 'LICENSE', 'changelog.txt')
DIRS = ('scripts', 'prototypes', 'locale', 'vendor', 'assets', 'examples')
TEST_DIRS = ('docs', 'tests')
CONTRACT_FILES = (
    'openspec/specs/computer-runtime/spec.md',
    'openspec/specs/console-shell/spec.md',
    'openspec/specs/device-configurator/spec.md',
    'openspec/specs/device-lifecycle/spec.md',
    'openspec/specs/device-visual-identity/spec.md',
    'openspec/specs/kv-database/spec.md',
    'openspec/specs/logic-handler/spec.md',
    'openspec/specs/lua-api-documentation/spec.md',
    'openspec/specs/lua-api-workflow/spec.md',
    'openspec/specs/monitor-display/spec.md',
    'openspec/specs/monitor-graphics/spec.md',
    'openspec/specs/peripheral-network/spec.md',
    'openspec/specs/program-editor/spec.md',
    'openspec/specs/recipe-searcher/spec.md',
    'openspec/specs/factoriopedia-interface/spec.md',
    'openspec/specs/production-statistics/spec.md',
    'openspec/specs/dashboard-interface/spec.md',
    'openspec/specs/program-source/spec.md',
    'openspec/specs/peripheral-inspection/spec.md',
    'openspec/specs/radar-modem/spec.md',
    'openspec/specs/runtime-recovery/spec.md',
    'openspec/specs/speaker-peripheral/spec.md',
)
# The two canonical contracts arrive together at promotion. Never package a partial pair.
DRONE_CONTRACTS = ('openspec/specs/drone-fleet/spec.md', 'openspec/specs/drone-work/spec.md')
if not (ROOT / 'openspec/changes/add-programmable-drones').is_dir() or any((ROOT / name).exists() for name in DRONE_CONTRACTS):
    CONTRACT_FILES += DRONE_CONTRACTS

def build(destination, include_tests=False):
    check_freshness(ROOT)
    info = json.loads((ROOT / 'info.json').read_text())
    prefix = f"{info['name']}_{info['version']}"
    destination = Path(destination).resolve()
    if destination.is_relative_to(ROOT):
        raise ValueError('build output must be outside the checkout')
    destination.mkdir(parents=True, exist_ok=True)
    path = destination / f'{prefix}.zip'
    vendor = ROOT / 'vendor/phobos'
    manifest = json.loads((vendor / 'manifest.json').read_text())
    expected = set()
    for record in manifest['files']:
        installed = ROOT / record['installed_path']
        expected.add(installed)
        if hashlib.sha256(installed.read_bytes()).hexdigest() != record['installed_sha256']:
            raise ValueError(f'stale parser import: {installed}')
    if set(vendor.glob('*.lua')) != {p for p in expected if p.suffix == '.lua'}:
        raise ValueError('unlisted parser module/backend')
    art = json.loads((ROOT / 'assets/manifest.json').read_text())
    for group in ('inputs', 'outputs', 'authored_inputs', 'notices', 'generated_metadata'):
        for record in art[group]:
            source = ROOT / record['path']
            if hashlib.sha256(source.read_bytes()).hexdigest() != record['sha256']:
                raise ValueError(f'stale asset or notice: {source}')
    # Fonts derive from the glyph atlas through tools/terminal_font.py; a changed input is stale.
    for record in art.get('fonts', []):
        for source in [record, *record['inputs']]:
            if hashlib.sha256((ROOT / source['path']).read_bytes()).hexdigest() != source['sha256']:
                raise ValueError(f"stale terminal font input: {source['path']}; run tools/terminal_font.py")
    outputs = {ROOT / r['path'] for r in art['outputs'] + art.get('fonts', [])}
    actual = {p for folder in ('sprites', 'icons', 'glyphs') for p in (ROOT / 'assets' / folder).glob('*.png')}
    actual |= set((ROOT / 'assets/fonts').glob('*'))
    if outputs != actual:
        raise ValueError('unlisted or missing derived artwork')
    for name in TOP:
        if not (ROOT / name).is_file():
            raise ValueError(f'missing required package file: {name}')
    files = [ROOT / name for name in TOP]
    files += [ROOT / 'api/README.md', *sorted((ROOT / 'api').rglob('*.d.lua'))]
    dirs = DIRS + TEST_DIRS if include_tests else DIRS
    for name in dirs:
        directory = ROOT / name
        if directory.exists():
            files += [p for p in directory.rglob('*') if p.is_file() and '__pycache__' not in p.parts and p.suffix not in ('.py', '.pyc')]

    # Test archives also carry authoritative OpenSpec contracts for verification harnesses.
    if include_tests:
        files += [ROOT / name for name in CONTRACT_FILES]
    for p in files:
        if p.suffix.lower() in ('.exe', '.bat', '.ps1', '.sh', '.py'):
            raise ValueError(f'Mod Portal forbids executable payloads: {p}')
        if p.is_symlink():
            raise ValueError(f'symlink in package: {p}')
    payload = {p.relative_to(ROOT).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest() for p in files}
    if len(payload) != len(files):
        raise ValueError('duplicate package inventory')
    limit_source = (ROOT / 'scripts/runtime/limits.lua').read_text()
    manifest = {'format_version': 1, 'mod': info['name'], 'version': info['version'],
        'engine': '2.1.23', 'stage': 'alpha-candidate', 'include_tests': bool(include_tests),
        'client_verified': False, 'limits_status': 'provisional; work units are not real-time latency guarantees',
        'common_limits': {k: int(v) for k, v in re.findall(r'(\w+)\s*=\s*(\d+)', limit_source)},
        'payload_sha256': dict(sorted(payload.items()))}
    with zipfile.ZipFile(path, 'w', compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for p in sorted(files, key=lambda p: str(p.relative_to(ROOT))):
            entry = zipfile.ZipInfo(f'{prefix}/{p.relative_to(ROOT).as_posix()}', (1980, 1, 1, 0, 0, 0))
            entry.compress_type = zipfile.ZIP_DEFLATED
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, p.read_bytes())
        entry = zipfile.ZipInfo(f'{prefix}/package-manifest.json', (1980, 1, 1, 0, 0, 0))
        entry.compress_type = zipfile.ZIP_DEFLATED
        entry.external_attr = 0o100644 << 16
        archive.writestr(entry, json.dumps(manifest, sort_keys=True, indent=2).encode()+b'\n')
    result = {'path': str(path), 'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
              'files': len(files)+1, 'include_tests': bool(include_tests)}
    print(json.dumps(result))
    return path

if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('--output', type=Path, required=True)
    ap.add_argument('--include-tests', action='store_true', help='Include tests/, docs/, and openspec/specs/ for packaged verification harnesses')
    args = ap.parse_args()
    build(args.output, include_tests=args.include_tests)
