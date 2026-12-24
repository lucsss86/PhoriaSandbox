"""Build a .phoriaaddon from a directory containing a manifest.json."""
import argparse, json, pathlib, zipfile
p=argparse.ArgumentParser()
p.add_argument("folder",type=pathlib.Path)
p.add_argument("output",type=pathlib.Path)
a=p.parse_args()
root=a.folder.resolve();out=a.output.resolve()
if out.is_relative_to(root):p.error("Output must be outside the input folder")
manifest=json.loads((root/"manifest.json").read_text())
if manifest.get("format")!="phoriaaddon" or manifest.get("version")!=1:
    p.error("Expected a version 1 phoriaaddon manifest")
files=[f for f in root.rglob("*") if f.is_file()]
if any(f.is_symlink() or not f.resolve().is_relative_to(root) for f in files):
    p.error("Symlinks are not allowed")
with zipfile.ZipFile(out,"w",zipfile.ZIP_DEFLATED,compresslevel=6) as z:
    for f in sorted(files):
        z.write(f,f.relative_to(root).as_posix())
print(out)
