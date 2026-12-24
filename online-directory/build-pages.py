from pathlib import Path
import sys,zipfile
base=Path(__file__).resolve().parent
w=(base/'workshop.mjs').read_text().replace('export async function workshop','async function workshop')
r=(base/'worker.mjs').read_text().replace('import {workshop} from "./workshop.mjs";','const workshop = (()=>{\n'+w+'\nreturn workshop;\n})();')
with zipfile.ZipFile(sys.argv[1],'w',zipfile.ZIP_DEFLATED) as archive:
    archive.writestr('_worker.js',r)
