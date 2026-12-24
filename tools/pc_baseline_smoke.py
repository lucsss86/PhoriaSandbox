#!/usr/bin/env python3
"""Load the real physics/Skate DLLs and step native actors (also runs under a non-AVX QEMU CPU)."""
import argparse, ctypes as C, json, math, time
from pathlib import Path
P,F,I=C.c_void_p,C.c_float,C.c_int
V=C.POINTER(F)
def run(physics,skate,assets=None):
    lib=C.CDLL(str(Path(physics).resolve()))
    def fn(name,result,args):
        f=getattr(lib,name);f.restype=result;f.argtypes=args;return f
    error=fn('nm_last_error',I,[P,I])
    def ok(code):
        if code<0:
            b=C.create_string_buffer(4096);error(b,4096);raise AssertionError(b.value.decode())
        return code
    # This function executed unconditional AVX at startup in the old PC DLLs.
    ok(fn('nm_set_surface',I,[I,F,F])(0,1.65,.04))
    assert fn('nm_core_version',I,[])()==903
    ok(fn('nm_unlock_own',I,[C.c_char_p])(None))
    own=fn('nm_own_character',I,[P,I]);n=own(None,0);assert n>0
    text=C.create_string_buffer(n);ok(own(text,n))
    ok(fn('nm_init_character',I,[C.c_char_p])(text.value))
    build=fn('nm_build_from_character',P,[C.c_char_p])(text.value);assert build
    world=fn('nm_world_create',P,[])();assert world
    ok(fn('nm_world_add_floor',I,[P,F,F,F,F])(world,0,0,0,60))
    spawn=fn('nm_agent_create',P,[P,V,F,F]);agents=[]
    for x in [0,2]:
        actor=spawn(build,(F*3)(x,0,0),0,1);assert actor;agents.append(actor)
        ok(fn('nm_agent_task_balance',I,[P,P,C.c_char_p,V])(actor,world,b'*',None))
    step=fn('nm_world_step_agents',I,[P,C.POINTER(P),I,F,I]);frames=(F*147)()
    read=fn('nm_agent_get_part_transforms',I,[P,V,I])
    try:
        for frame in range(240):
            ok(step(world,(P*2)(*agents),2,1/60,2))
            for actor in agents:
                assert read(actor,frames,21)==21
                assert all(math.isfinite(f) for f in frames)
                assert max(abs(f) for j,f in enumerate(frames) if j%7<3)<100
        # Current editor ABI must remain present in this compatibility build.
        for symbol in ['nm_build_edit_part','nm_build_rotate_part','nm_world_set_box_mass_props','nm_agent_box_impulses','nm_animal_box_impulses']:
            assert getattr(lib,symbol)
        skate_lib=C.CDLL(str(Path(skate).resolve()));abi=skate_lib.skate_abi;abi.restype=I
        assert abi()==1
        if assets:
            def sk(name,result,args):
                f=getattr(skate_lib,name);f.restype=result;f.argtypes=args;return f
            tri=(F*18)(-20,0,-20,-20,0,20,20,0,20,-20,0,-20,20,0,20,20,0,-20)
            handle=sk('skate_open',P,[C.c_char_p,V,I,V,I,V,F])(str(Path(assets).resolve()).encode(),tri,2,None,0,(F*3)(0,1,0),0)
            assert handle
            packet=(F*206)();poll=sk('skate_poll',I,[P,V,I]);advance=sk('skate_step',I,[P,F,I,I,I,I,I,I,I])
            def ready():
                deadline=time.monotonic()+180
                while time.monotonic()<deadline:
                    result=poll(handle,packet,206)
                    if result==206:
                        assert all(math.isfinite(v) for v in packet);return
                    assert result>=0,'Skate initialization or stepping failed'
                    time.sleep(.005)
                raise AssertionError('Skate timed out')
            try:
                ready()
                for _ in range(120):
                    assert advance(handle,1/60,4096,0,0,0,0,0,0)>0
                    ready()
            finally:sk('skate_close',None,[P])(handle)
        print(json.dumps({'pass':True,'physics':903,'steps':240,'actors':2,'skate_abi':1,'skate_steps':120 if assets else 0,'pelvis':list(frames[:3])}))
    finally:
        for actor in agents:fn('nm_agent_destroy',None,[P])(actor)
        fn('nm_world_destroy',None,[P])(world);fn('nm_build_destroy',None,[P])(build)
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('physics');p.add_argument('skate');p.add_argument('--assets');a=p.parse_args();run(a.physics,a.skate,a.assets)
