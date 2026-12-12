#!/usr/bin/env python3
"""Verify actual upstream implementations before spending time cross-compiling."""
from pathlib import Path
import re, sys
source=Path(sys.argv[1])
bridge=Path("bridge/bridge.c").read_text()
# All externally declared nm_ functions are used by the C bridge.
decls=re.findall(r"^extern[^;]+;",bridge,re.M)
need=set(re.findall(r"\b(nm_\w+)\s*\(", "\n".join(decls)))
rust="\n".join(p.read_text() for p in (source/"crates/delirium-sdk/src").rglob("*.rs"))
have=set(re.findall(r"\bfn\s+(nm_\w+)\s*\(",rust))
missing=need-have
if missing: raise SystemExit("SDK declarations missing: "+str(sorted(missing)))
for name in ("nm_build_edit_part","nm_build_rotate_part","nm_world_set_box_mass_props","nm_agent_box_impulses","nm_animal_box_impulses"):
    if name not in have: raise SystemExit("Required SDK feature missing: "+name)
skate=(source/"crates/skate-host/src/physics/bridge.rs").read_text()
for name in ("Controls","Pose","Session"):
    if not re.search(r"pub struct "+name+r"\b",skate): raise SystemExit("Missing Skate "+name)
for name in ("new","activate","tick","pose","period"):
    if not re.search(r"pub fn "+name+r"\b",skate): raise SystemExit("Missing Skate method "+name)
print("SDK and Skate source preflight passed:",len(need),"native declarations")
