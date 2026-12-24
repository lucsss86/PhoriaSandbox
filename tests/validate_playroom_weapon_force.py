"""Native test: direct use of the compiled bridge's hit helper on four fresh agents.
Usage: python tests/validate_playroom_weapon_force.py (Linux + clang).
No claim of full Playroom parity or Godot gameplay verification.
"""
import ctypes as C, json, math, subprocess, tempfile
from pathlib import Path
root=Path(__file__).resolve().parents[1]
P=C.c_void_p; I=C.c_int; F=C.c_float; S=C.c_char_p; V=C.POINTER(F)
with tempfile.TemporaryDirectory() as tmp:
    src=Path(tmp)/'test.c'; out=Path(tmp)/'test.so'
    src.write_text('#include "'+str(root/'bridge/bridge.c')+'"\n__attribute__((visibility("default"))) float test_hit(void*a,void*w,int weapon,int part,const float*p,const float*q,float hp){return playroom_weapon_hit(a,w,weapon,part,p,q,hp,0);}\n')
    subprocess.run(['clang','-fPIC','-O2','-shared',str(src),'-L'+str(root/'bin/linux'),'-Wl,-rpath,'+str(root/'bin/linux'),'-l:libdelirium_room.so','-ldl','-o',str(out)],check=True)
    L=C.CDLL(str(root/'bin/linux/libdelirium_room.so')); H=C.CDLL(str(out))
    def fn(n,r,*args,lib=L):
        f=getattr(lib,n);f.restype=r;f.argtypes=args;return f
    assert fn('nm_unlock_own',I,S)(None)>=0
    assert fn('nm_load_task_params',I,S)(str(root/'assets/gtaiv/taskParams.txt').encode())>=0
    assert fn('nm_weapons_load_info',I,S)(str(root/'assets/gtaiv/WeaponInfo.xml').encode())>=0
    c=(root/'assets/homer-gta1040.json').read_bytes();assert fn('nm_init_character',I,S)(c)>=0
    B=fn('nm_build_from_character',P,S)(c);assert B
    get=fn('nm_agent_get_part_transforms',I,P,V,I);step=fn('nm_world_step_agents',I,P,C.POINTER(P),I,F,I)
    vel=fn('nm_agent_get_part_velocity',I,P,I,V,V)
    hit=fn('test_hit',F,P,P,I,I,V,V,F,lib=H)
    stats=(F*7)();name=C.create_string_buffer(128);group=C.create_string_buffer(128)
    assert fn('nm_weapon_get',I,I,P,I,P,I,V)(0,name,128,group,128,stats)>=0
    results=[]
    for direction in [(1,0,0),(-1,0,0),(0,1,0),(0,-1,0)]:
        W=fn('nm_world_create',P)();assert fn('nm_world_add_floor',I,P,F,F,F,F)(W,0,0,0,60)>=0
        A=fn('nm_agent_create',P,P,V,F,F)(B,None,0,1);assert A
        actors=(P*1)(A);frames=(F*147)();part=10;before=(F*3)();after=(F*3)();ang=(F*3)()
        assert fn('nm_agent_task_balance',I,P,P,S,V)(A,W,b'*',None)>=0
        for _ in range(90):assert step(W,actors,1,1/60,1)>=0
        assert get(A,frames,21)==21;assert vel(A,part,before,ang)>=0
        hp=hit(A,W,0,part,(F*3)(*frames[part*7:part*7+3]),(F*3)(*direction),200)
        assert abs(hp-max(0,200-stats[1]))<0.01,(hp,stats[1])
        assert step(W,actors,1,1/60,1)>=0
        assert vel(A,part,after,ang)>=0
        dot=sum((after[i]-before[i])*direction[i] for i in range(3))
        assert dot>0,(direction,dot)
        for _ in range(60):
            assert step(W,actors,1,1/60,1)>=0;assert get(A,frames,21)==21 and all(math.isfinite(x) for x in frames)
        results.append({'native_direction':direction,'first_step_velocity_projection':dot,'health_after':hp,'finite_60_frames':True})
        fn('nm_agent_destroy',None,P)(A);fn('nm_world_destroy',None,P)(W)
    fn('nm_build_destroy',None,P)(B)
    print(json.dumps({'weapon':name.value.decode(),'force':stats[0],'damage':stats[1],'results':results},indent=2))
