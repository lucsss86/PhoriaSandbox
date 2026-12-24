#!/usr/bin/env python3
"""Actual Linux 0.9.3 SDK relax and directional dive test with the Arena rig. No Godot runtime or autonomous get-up is exercised."""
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
    results={}
    for kind in ('relax','dive_x','dive_y'):
        if kind!='relax':
            fn('nm_agent_destroy',None,P)(A);A=create(B,None,0,1);actors[0]=A
            ok(fn('nm_agent_task_balance',I,P,P,S,V)(A,W,b'*',None));ok(net(A,1))
        tick(180);start=list(frames[:3]);ok(lock(A,1));ok(fn('nm_agent_task_stop',I,P)(A))
        if kind=='relax':
            for msg in (b'stopAllBehaviours',b'bodyBalance start=false',b'stayUpright start=false'):fn('nm_msg_send_text',I,P,P,S)(A,W,msg)
            code=fn('nm_agent_task_relax',I,P,F,F)(A,.2,1.0)
        else:code=fn('nm_agent_jump',I,P,I,V)(A,1,(F*3)(1 if kind=='dive_x' else 0,1 if kind=='dive_y' else 0,0))
        ok(code);positions=[]
        for _ in range(72):tick();positions.append(list(frames[:3]))
        best=max(p[0 if kind=='dive_x' else 1]-start[0 if kind=='dive_x' else 1] for p in positions)
        results[kind]={'return':code,'start':start,'end':positions[-1],'max_forward_displacement':best,'min_pelvis_height':min(p[2] for p in positions),'max_pelvis_height':max(p[2] for p in positions),'dead':fn('nm_agent_is_dead',I,P)(A),'fallen':fallen(A)}
        assert results[kind]['dead']==0
        if kind=='relax':assert results[kind]['min_pelvis_height']<.60,results[kind]
        else:assert best>.15,(kind,results[kind])
    print(json.dumps(results,indent=2))
finally:
    fn('nm_agent_destroy',None,P)(A);fn('nm_world_destroy',None,P)(W);fn('nm_build_destroy',None,P)(B)
