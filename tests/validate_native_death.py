#!/usr/bin/env python3
"""Actual Linux SDK test using the Arena character, numbers and GTA IV task profile.
No Godot simulation mock. The assisted recovery scenario sets the fallen body's
part transforms to represent external pickup, not an autonomous get-up.
"""
from pathlib import Path
import ctypes as C, json, math, sys, hashlib, subprocess
root=Path(__file__).resolve().parents[1]
p=root/'bin/linux/libdelirium_room.so'
L=C.CDLL(str(p)); P=C.c_void_p; I=C.c_int; F=C.c_float; S=C.c_char_p; V=C.POINTER(F)
def fn(name,rt,*args):
    f=getattr(L,name); f.restype=rt; f.argtypes=args; return f
err=fn('nm_last_error',I,P,I)
def ok(rc):
    if rc<0:
        buf=C.create_string_buffer(4096);err(buf,4096);raise AssertionError(buf.value.decode())
    return rc
assert fn('nm_core_version',I)()==903
assert fn('nm_number_schema',I)()==1107
profile=next((x for x in sys.argv[1:] if not x.startswith('--')),'gta1040-expanded')
path=root/'assets/gtaiv/number_profiles'/f'{profile}.txt'
missing=ok(fn('nm_unlock_own',I,S)(None if profile=='embedded' else path.read_bytes()))
assert fn('nm_numbers_are_provisional',I)()==1
char=(root/'assets/homer-gta1040.json').read_bytes()
assert char==(root/'native093/arena-data/character.json').read_bytes()
assert (root/'assets/gtaiv/number_profiles/gta1040-expanded.txt').read_bytes()==(root/'native093/arena-data/numbers-1096.txt').read_bytes()
ok(fn('nm_load_task_params',I,S)(str(root/'assets/gtaiv/taskParams.txt').encode()))
ok(fn('nm_init_character',I,S)(char))
B=fn('nm_build_from_character',P,S)(char);W=fn('nm_world_create',P)();assert B and W
ok(fn('nm_world_add_floor',I,P,F,F,F,F)(W,0,0,0,60))
create=fn('nm_agent_create',P,P,V,F,F)
A=create(B,None,0,1);assert A
step=fn('nm_world_step_agents',I,P,C.POINTER(P),I,F,I);actors=(P*1)(A)
read=fn('nm_agent_get_part_transforms',I,P,V,I);frames=(F*147)()
status=fn('nm_agent_network_status',I,P,V,I);state=(F*12)()
net=fn('nm_agent_network_enable',I,P,I);lock=fn('nm_agent_network_lock',I,P,I);hazard=fn('nm_agent_network_hazard',I,P,I,V,I)
fallen=fn('nm_agent_has_fallen',I,P);balance=fn('nm_agent_is_balancing',I,P);impulse=fn('nm_agent_apply_impulse',I,P,I,V,V)
assert fn('nm_agent_part_count',I,P)(A)==21
ok(fn('nm_agent_task_balance',I,P,P,S,V)(A,W,b'*',None));ok(net(A,1))
def tick(n=1):
    for _ in range(n):
        ok(step(W,actors,1,1/60,1));assert read(A,frames,21)==21;assert status(A,state,12)==12
        assert all(math.isfinite(x) for x in frames) and all(math.isfinite(x) for x in state)
        assert max(abs(x) for j,x in enumerate(frames) if j%7<3)<100
try:
    tick(180)
    initial=list(frames)
    assert balance(A)==1 and initial[2]>.65
    # Start a real native shot task, then exercise the same forced cleanup as finalize_death.
    ok(fn('nm_agent_task_shot_force',I,P,P,S,I,V,V,F,F)(A,W,b'*',9,(F*3)(*frames[63:66]),(F*3)(0,-1,0),100,1))
    tick(1)
    ok(lock(A,1));ok(fn('nm_agent_task_stop',I,P)(A))
    msg=fn('nm_msg_send_text',I,P,P,S)
    messages={s:msg(A,W,s.encode()) for s in ['stopAllBehaviours','bodyBalance start=false','stayUpright start=false']}
    ok(fn('nm_agent_task_relax',I,P,F,F)(A,.2,1.0));ok(fn('nm_agent_set_dead',I,P,I)(A,1))
    trace=[]
    for _ in range(240):
        tick();trace.append(float(frames[2]))
    dead=fn('nm_agent_is_dead',I,P)(A)
    print(json.dumps({'dead':dead,'balancing':balance(A),'pelvis_before':initial[2],'pelvis_after':frames[2],'minimum_pelvis':min(trace),'messages':messages,'frames':240},indent=2))
    assert dead==1 and balance(A)==0 and frames[2]<.55
finally:
    fn('nm_agent_destroy',None,P)(A);fn('nm_world_destroy',None,P)(W);fn('nm_build_destroy',None,P)(B)
