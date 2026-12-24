#!/usr/bin/env python3
"""Reject native runtime/bridge ABI mismatches before packaging."""
import argparse
import pathlib
import re
import subprocess
import sys

def output(*args):
    return subprocess.check_output(args, text=True)

def elf_symbols(path, undefined):
    lines = output('nm', '-D', '--undefined-only' if undefined else '--defined-only', str(path)).splitlines()
    return {line.split()[-1].split('@')[0] for line in lines if line.split() and line.split()[-1].startswith('nm_')}

def pe_imports(path):
    data = output('objdump', '-p', str(path))
    block = re.split(r'DLL Name:\s*', data, flags=re.I)
    dll = next((s for s in block[1:] if s.splitlines()[0].strip().lower() == 'delirium_physics.dll'), '')
    return set(re.findall(r'\bnm_[A-Za-z0-9_]+\b', dll))

def pe_exports(path):
    data = output('objdump', '-p', str(path))
    return set(re.findall(r'^\s*\[\s*\d+\].*?\b(nm_\w+)\s*$', data, re.M))

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--root', type=pathlib.Path, default=pathlib.Path(__file__).resolve().parents[1])
    parser.add_argument('--candidate', type=pathlib.Path, help='Root containing candidate bin/ runtimes; bridges always come from --root')
    args = parser.parse_args()
    root, candidate = args.root, args.candidate or args.root
    failed = False
    for platform, bridge, sdk, fmt in [
        ('Android ARM64', 'bin/libdelirium_studio.so', 'bin/libdelirium_room.so', 'elf'),
        ('Linux x86_64', 'bin/linux/libdelirium_studio.so', 'bin/linux/libdelirium_room.so', 'elf'),
        ('Windows x86_64', 'bin/windows/delirium_studio.dll', 'bin/windows/delirium_physics.dll', 'pe'),
    ]:
        try:
            need = elf_symbols(root / bridge, True) if fmt == 'elf' else pe_imports(root / bridge)
            have = elf_symbols(candidate / sdk, False) if fmt == 'elf' else pe_exports(candidate / sdk)
            if not need or not have:
                raise ValueError('Empty native symbol table')
            missing = sorted(need - have)
            print(f'{platform}: {len(need)} required, {len(missing)} missing')
            for symbol in missing:
                print('  MISSING ' + symbol)
            failed |= bool(missing)
        except (OSError, subprocess.CalledProcessError, ValueError) as exc:
            print(f'{platform}: ERROR: {exc}', file=sys.stderr)
            failed = True
    return int(failed)

if __name__ == '__main__':
    sys.exit(main())
