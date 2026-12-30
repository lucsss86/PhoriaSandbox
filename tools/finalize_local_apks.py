#!/usr/bin/env python3
"""Set native API 26 minimum on non-Gradle Godot APK exports, then align/sign.

Example:
  python tools/finalize_local_apks.py --sdk "$ANDROID_HOME" \
    --keystore /path/to/debug.keystore --build-tools 36.0.0 output.apk
The password comes from GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD (default: android).
"""
import argparse
import copy
import os
from pathlib import Path
import re
import struct
import subprocess
import zipfile


def manifest_api26(data):
    data = bytearray(data)
    off, patched, strings = 8, 0, []
    while off < len(data):
        typ, header, size = struct.unpack_from('<HHI', data, off)
        if size < header or size == 0 or off + size > len(data):
            raise ValueError('Invalid Android binary XML chunk')
        if typ == 1:
            count, _, flags, start = struct.unpack_from('<4I', data, off + 8)
            for i in range(count):
                pos = off + start + struct.unpack_from('<I', data, off + header + i * 4)[0]
                if flags & 256:
                    def length(pos):
                        value = data[pos]
                        return (((value & 127) << 8) | data[pos + 1], pos + 2) if value & 128 else (value, pos + 1)
                    _, pos = length(pos)
                    count_bytes, pos = length(pos)
                    strings.append(bytes(data[pos:pos + count_bytes]).decode('utf-8'))
                else:
                    count_chars = struct.unpack_from('<H', data, pos)[0]
                    pos += 2
                    strings.append(bytes(data[pos:pos + count_chars * 2]).decode('utf-16le'))
        elif typ == 258:
            start, stride, count = struct.unpack_from('<HHH', data, off + 24)
            for i in range(count):
                pos = off + 16 + start + i * stride
                name = struct.unpack_from('<I', data, pos + 4)[0]
                if strings[name] == 'minSdkVersion':
                    if data[pos + 15] != 16:
                        raise ValueError('Expected integer minSdkVersion')
                    struct.pack_into('<I', data, pos + 16, 26)
                    patched += 1
        off += size
    if patched != 1:
        raise ValueError('Expected exactly one minSdkVersion attribute')
    return data


def finalize(apk, sdk, version, keystore):
    tools = sdk / 'build-tools' / version
    unsigned, aligned = apk.with_suffix('.unsigned'), apk.with_suffix('.aligned')
    with zipfile.ZipFile(apk) as source, zipfile.ZipFile(unsigned, 'w') as dest:
        manifest = manifest_api26(source.read('AndroidManifest.xml'))
        for entry in source.infolist():
            # Retain non-signature META-INF resources needed by Java libraries.
            if re.fullmatch(r'META-INF/(?:MANIFEST\.MF|[^/]+\.(?:SF|RSA|DSA|EC))', entry.filename, re.I):
                continue
            # Discard stale ZIP alignment metadata from the old archive; zipalign
            # will recreate the offsets after the native libraries are replaced.
            clean = copy.copy(entry)
            clean.extra = b''
            if entry.filename.startswith('lib/') and entry.filename.endswith('.so'):
                clean.compress_type = zipfile.ZIP_STORED
            dest.writestr(clean, manifest if entry.filename == 'AndroidManifest.xml' else source.read(entry.filename))
    subprocess.run([str(tools / 'zipalign'), '-f', '-P', '16', '4', str(unsigned), str(aligned)], check=True)
    env = dict(os.environ)
    env.setdefault('GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD', 'android')
    subprocess.run([str(tools / 'apksigner'), 'sign', '--ks', str(keystore), '--ks-pass',
                    'env:GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD', '--ks-key-alias',
                    env.get('GODOT_ANDROID_KEYSTORE_DEBUG_USER', 'androiddebugkey'),
                    '--out', str(apk), str(aligned)], check=True, env=env)
    subprocess.run([str(tools / 'apksigner'), 'verify', '--verbose', '--print-certs', str(apk)], check=True)
    with zipfile.ZipFile(apk) as result:
        names = result.namelist()
        if len(names) != len(set(names)) or result.testzip() is not None:
            raise ValueError('Duplicate or corrupt APK entries')
        if any(n.startswith('lib/') and n.endswith('.so') and result.getinfo(n).compress_type != zipfile.ZIP_STORED for n in names):
            raise ValueError('Native libraries must be stored for direct loading')
    subprocess.run([str(tools / 'aapt'), 'dump', 'badging', str(apk)], check=True)
    subprocess.run([str(tools / 'zipalign'), '-c', '-P', '16', '4', str(apk)], check=True)
    unsigned.unlink()
    aligned.unlink()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--sdk', required=True, type=Path)
    parser.add_argument('--keystore', required=True, type=Path)
    parser.add_argument('--build-tools', default='36.0.0')
    parser.add_argument('apks', type=Path, nargs='+')
    args = parser.parse_args()
    for apk in args.apks:
        finalize(apk, args.sdk, args.build_tools, args.keystore)
