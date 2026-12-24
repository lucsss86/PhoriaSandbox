#!/usr/bin/env python3
"""Re-read the 98 previously locally matched offsets from the exact supplied 1.0.4.0 PE.
Does not claim a verified semantic map or replace unresolved slots.
Usage: python tools/verify_gta1040_numbers.py /path/to/GTAIV.exe
"""
from pathlib import Path
import hashlib, json, struct, sys, math
root=Path(__file__).resolve().parents[1]
p=root/'assets/gtaiv/number_profiles';audit=json.loads((p/'gta1040_verified_reads.json').read_text());exe=Path(sys.argv[1]).read_bytes()
assert len(exe)==audit['source_size'] and hashlib.sha256(exe).hexdigest()==audit['source_sha256'], 'Different executable: do not reuse these offsets.'
lib=(root/'bin/libdelirium_room.so').read_bytes();start=lib.index(b'DKM1'+struct.pack('<Q',17425752));tab=lib[start:start+44+1096*13]
for row in audit['slots']:
 i=row['slot'];r=tab[44+i*13:57+i*13];kind=r[0]&127;assert kind==row['kind'];fmt={1:'<I',2:'<f',3:'<d'}[kind]
 for offset in row['offsets'].split(';'):
  v=struct.unpack_from(fmt,exe,int(offset,16))[0];v=-v if r[0]&128 and kind!=1 else v
  assert math.isfinite(v) and struct.pack(fmt,v)==struct.pack(fmt,row['value']), f'Slot {i}: mismatch'
print(f"{len(audit['slots'])} locally matched values re-read from exact executable. {audit['unresolved']} external slots unmapped. Full compatibility is not established.")
