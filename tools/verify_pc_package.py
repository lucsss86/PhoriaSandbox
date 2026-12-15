#!/usr/bin/env python3
"""Run an exported game, not the editor or a mock native runtime."""
from pathlib import Path
import argparse, subprocess, tempfile, os

def verify(executable):
    executable=Path(executable).resolve()
    with tempfile.TemporaryDirectory(prefix='phoria-pc-noavx-') as temp:
        env=os.environ.copy();env['XDG_DATA_HOME']=temp;env['XDG_CONFIG_HOME']=temp
        if os.name=='nt':env['APPDATA']=temp;env['LOCALAPPDATA']=temp
        log=Path(temp)/'startup.log'
        result=subprocess.run([str(executable),'--headless','--audio-driver','Dummy','--verbose','--log-file',str(log),'--quit-after','600'],cwd=executable.parent,env=env,capture_output=True,text=True,timeout=180)
        output=result.stdout+result.stderr+(log.read_text(errors='replace') if log.exists() else '')
        print(output)
        assert result.returncode==0, f'Exported game exited with {result.returncode:#x}'
        assert 'Delirium startup: ready' in output,'Game did not reach native world initialization'
        assert 'SCRIPT ERROR:' not in output,'GDScript failed during startup'
        print('PC BASELINE EXPORTED STARTUP PASS')
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('executable');verify(p.parse_args().executable)
