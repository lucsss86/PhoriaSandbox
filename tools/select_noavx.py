from pathlib import Path
import shutil
root=Path(__file__).resolve().parent.parent
src=root/'tools/frozen-platform-sdks/PC-NoAVX'
# Run on a separate copy of the project for Windows No-AVX.
shutil.copytree(src/'bin',root/'bin',dirs_exist_ok=True)
shutil.copy2(src/'NATIVE-SDK-LOCK.txt',root/'NATIVE-SDK-LOCK.txt')
print('Original No-AVX SDK selected. Export Windows Desktop x64.')
