#!/usr/bin/env python3
"""Actual Linux SDK test for contact-triggered recovery and adaptive protection using Arena data.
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
    idle_params={}
    for key,want in {"bodyStiffness":9.0,"damping":0.7,"elbow":1.75,"shoulder":1.0,"headLookAlwaysTimeout":10.0,"bodyTurnTimeout":1.0}.items():
        value=(F*3)();ok(fn("nm_agent_get_param",I,P,S,S,V)(A,b"bodyBalance",key.encode(),value))
        assert abs(value[0]-want)<1e-5,(key,value[0],want)
        idle_params[key]=value[0]
    tick(180); upright=list(frames);assert upright[2]>.65 and upright[86]>1.35 and balance(A)==1,(upright[2],upright[86],balance(A))
    initial={'pelvis':upright[:3],'head':upright[84:87],'state':state[0],'supported':state[1]}
    target=[(frames[14*7+j]+frames[18*7+j])/2 for j in range(3)];target[1]+=.32
    packet=(F*14)(*target,0,-1,0,0,0,0,10,100,0,1,0)
    maximum=0.;hands=[list(frames[16*7:16*7+3]),list(frames[20*7:20*7+3])]
    for _ in range(120):
        ok(hazard(A,7,packet,14));tick();maximum=max(maximum,state[2],state[3])
    delta=max(math.dist(hands[0],frames[16*7:16*7+3]),math.dist(hands[1],frames[20*7:20*7+3]))
    assert maximum>.05 and delta>.03 and frames[2]>.6,(maximum,delta,frames[2])
    sustained=max(state[2],state[3]);assert sustained>.03,sustained
    ok(hazard(A,0,None,0));tick();release_first=max(state[2],state[3]);assert release_first>0
    tick(90);release_end=max(state[2],state[3]);assert release_end<.02,release_end
    ok(lock(A,1));tick();assert state[10]==1 and state[2]==0 and state[3]==0
    tick(20);ok(lock(A,0));tick();assert state[2]==0 and state[3]==0
    ok(hazard(A,0,None,0));ok(net(A,0))
    # Independent recovery scenario: CI uses a fresh fixture for this test.
    if "--combined" not in sys.argv:
        fn("nm_agent_destroy",None,P)(A);A=create(B,None,0,2);assert A;actors[0]=A
        ok(fn("nm_agent_task_balance",I,P,P,S,V)(A,W,b"*",None));tick(180);upright=list(frames)
    # Real physical knockdown, then external pickup of the SAME body.
    ok(impulse(A,12,(F*3)(*frames[84:87]),(F*3)(180,0,0)))
    for i in range(480):
        tick()
        if fallen(A):break
    assert fallen(A)==1, 'knockdown failed'
    ok(net(A,1));rows=[]
    for j in range(21):rows+=upright[j*7:j*7+7]+[0.0]*6
    ok(fn('nm_agent_set_part_states',I,P,V,I)(A,(F*len(rows))(*rows),21))
    # The new SDK must recover without any explicit restart, after it sees real support.
    # Stop the earlier task only for this test variant; the new network chooses NMBalance.
    if '--explicit' in sys.argv:
        ok(fn('nm_agent_task_stop',I,P)(A));ok(fn('nm_agent_task_balance',I,P,P,S,V)(A,W,b'*',None))
    first_catch=None;first_support=None
    for k in range(180):
        tick()
        if state[1]>.5 and first_support is None:first_support=k+1
        if not fallen(A) and balance(A) and first_catch is None:first_catch=k+1
    print('CONTACT: first supported sample',first_support,'first native catch',first_catch,file=sys.stderr)
    recovered=fallen(A)==0 and balance(A)==1 and frames[2]>.65
    if not recovered:
        print(json.dumps({'profile':profile,'combined':'--combined' in sys.argv,'task_file_loaded':True,'idle':initial,'idle_params':idle_params,'placement_max':maximum,'hand_movement_m':delta,'external_preemption':True,'stale_expiry':True,'same_body_pickup_recovery':False,'final_pelvis':list(frames[:3]),'fallen':fallen(A),'balancing':balance(A)},indent=2))
        raise SystemExit(1)
    assert first_catch is not None and first_catch<=12 and (first_support is None or first_catch<=first_support), (first_catch,first_support)
    restored={'pelvis':list(frames[:3]),'fallen':fallen(A),'balancing':balance(A)}
    ok(hazard(A,7,packet,14))
    ok(fn('nm_agent_task_shot_force',I,P,P,S,I,V,V,F,F)(A,W,b'*',9,(F*3)(*frames[63:66]),(F*3)(0,-1,0),100,1));tick();assert state[10]==1 and state[2]==0 and state[3]==0
    print(json.dumps({'profile':profile,'unresolved_slots':missing,'task_file_loaded':True,'idle':initial,'idle_params':idle_params,'placement_max':maximum,'hand_movement_m':delta,'external_preemption':True,'stale_expiry':True,'same_body_pickup_recovery':restored,'first_catch_frame':first_catch,'first_support_frame':first_support,'shield_sustained':sustained,'shield_first_release':release_first,'shield_release_after_90_frames':release_end,'knockdown_frames':i+1,'native_shot_preemption':True},indent=2))
finally:
    fn('nm_agent_destroy',None,P)(A);fn('nm_world_destroy',None,P)(W);fn('nm_build_destroy',None,P)(B)
