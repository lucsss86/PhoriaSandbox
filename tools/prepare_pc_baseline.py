#!/usr/bin/env python3
"""Prepare the pinned SDK workspace for the baseline PC build, without touching gameplay."""
from pathlib import Path
import argparse, json, shutil
ROOT = Path(__file__).resolve().parents[1]
CONFIG = json.loads((ROOT / 'native_pc_baseline.json').read_text())
def prepare(sdk):
    sdk = Path(sdk).resolve()
    source = sdk / 'crates/delirium-sdk/src/lib.rs'
    text = source.read_text()
    for symbol in ('nm_build_edit_part', 'nm_build_rotate_part', 'nm_world_set_box_mass_props', 'nm_agent_box_impulses'):
        if symbol not in text:
            raise RuntimeError('SDK source is missing current game ABI: ' + symbol)
    # Cargo target rustflags previously forced x86-64-v3 even on older PCs.
    # All dependency crates must be rebuilt with the same baseline target.
    settings = sdk / '.cargo/config.toml'
    settings.parent.mkdir(exist_ok=True)
    settings.write_text('''# Portable PC target: SSE2 baseline, no mandatory AVX/AVX2/FMA/BMI.
[target.x86_64-pc-windows-msvc]
rustflags = ["-C", "target-cpu=x86-64"]
[target.x86_64-unknown-linux-gnu]
rustflags = ["-C", "target-cpu=x86-64"]
''')
    dest = sdk / 'crates/godot-skate'
    dest.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / 'skate_native/Cargo.toml', dest / 'Cargo.toml')
    (dest / 'src').mkdir(exist_ok=True)
    shutil.copy2(ROOT / 'skate_native/src/lib.rs', dest / 'src/lib.rs')
    shutil.copy2(sdk / 'crates/delirium-room/src/skate_rails.rs', dest / 'src/skate_rails.rs')
    manifest = sdk / 'Cargo.toml'
    text = manifest.read_text()
    member = '"crates/godot-skate"'
    if member not in text:
        at = text.index('[', text.index('members ='))
        text = text[:at + 1] + member + ', ' + text[at + 1:]
        manifest.write_text(text)
    print('Prepared physics + Skate for', CONFIG['cpu'])
if __name__ == '__main__':
    p = argparse.ArgumentParser();p.add_argument('sdk');prepare(p.parse_args().sdk)
