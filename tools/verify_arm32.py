#!/usr/bin/env python3
"""Fail closed on non-ARMv7 libraries and missing core native symbols."""
import pathlib, struct, subprocess, sys, zipfile
required = {"libdelirium_studio.so", "libdelirium_room.so", "libdelirium_skate.so"}
def elf32_arm(data, label):
    if len(data) < 20 or data[:4] != b"\x7fELF" or data[4:6] != b"\x01\x01" or struct.unpack_from("<H", data, 18)[0] != 40:
        raise SystemExit(f"Not little-endian ELF32 ARM: {label}")
def symbols(file, flag):
    out = subprocess.check_output(["llvm-nm", "-D", flag, str(file)], text=True)
    return {s.split()[-1].split("@")[0] for s in out.splitlines() if s.split()}
def check_bin():
    p=pathlib.Path("bin")
    files=list(p.rglob("*.so"))
    if {x.name for x in files} != required or len(files) != len(required):
        raise SystemExit("Unexpected or missing native libraries: "+str(files))
    if list(p.rglob("*.dll")): raise SystemExit("Desktop DLL found")
    for f in files: elf32_arm(f.read_bytes(), str(f))
    need={s for s in symbols(p/"libdelirium_studio.so","--undefined-only") if s.startswith("nm_")}
    have=symbols(p/"libdelirium_room.so","--defined-only")
    if not need or need-have: raise SystemExit("Missing SDK symbols: "+str(sorted(need-have)))
    if not {"skate_abi","skate_open","skate_step","skate_poll","skate_close","skate_mount","skate_info"} <= symbols(p/"libdelirium_skate.so","--defined-only"):
        raise SystemExit("Missing Skate ABI")
    print(f"ARMv7 native libraries verified; {len(need)} SDK symbols resolved")
def check_apk(path):
    with zipfile.ZipFile(path) as z:
        libs=[n for n in z.namelist() if n.startswith("lib/") and n.endswith(".so")]
        if {n.split("/")[1] for n in libs} != {"armeabi-v7a"}: raise SystemExit("Unexpected APK ABI: "+str(libs))
        names={n.rsplit("/",1)[-1] for n in libs}
        if not (required | {"libgodot_android.so"}) <= names: raise SystemExit("Missing required APK library")
        for n in z.namelist():
            if n.endswith(".so"):
                if not n.startswith("lib/armeabi-v7a/"): raise SystemExit("Native library outside ARMv7 directory: "+n)
                elf32_arm(z.read(n),n)
        print("APK verified: only armeabi-v7a native ELF libraries", sorted(names))
if __name__=="__main__":
    check_bin()
    if len(sys.argv)>1: check_apk(sys.argv[1])
