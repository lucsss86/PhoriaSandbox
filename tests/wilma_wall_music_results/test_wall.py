import ctypes as C,math
L=C.CDLL('./bin/linux/libdelirium_room.so');P=C.c_void_p;I=C.c_int;F=C.c_float;S=C.c_char_p;V=C.POINTER(F)
def fn(n,r,*a):f=getattr(L,n);f.restype=r;f.argtypes=a;return f
def ok(x):assert x>=0,x;return x
ok(fn('nm_unlock_own',I,S)(open('assets/gtaiv/number_profiles/gta1040-expanded.txt','rb').read()));ok(fn('nm_load_task_params',I,S)(b'assets/gtaiv/taskParams.txt'));s=open('assets/homer-gta1040.json','rb').read();ok(fn('nm_init_character',I,S)(s));b=fn('nm_build_from_character',P,S)(s)
read=fn('nm_agent_get_part_transforms',I,P,V,I);step=fn('nm_world_step_agents',I,P,C.POINTER(P),I,F,I);status=fn('nm_agent_hazard_status',I,P,V,I);net=fn('nm_agent_network_status',I,P,V,I);vel=fn('nm_agent_get_com',I,P,V,V)
for wall_y in [-.7,-.85,-1.0]:
 w=fn('nm_world_create',P)();ok(fn('nm_world_add_floor',I,P,F,F,F,F)(w,0,0,0,60));ok(fn('nm_world_set_walls',I,P,V,I)(w,(F*10)(0,wall_y,1.2,0,0,0,1,2,.1,1.2),1));a=fn('nm_agent_create',P,P,V,F,F)(b,None,0,1);actors=(P*1)(a);ok(fn('nm_agent_task_balance',I,P,P,S,V)(a,w,b'*',None));ok(fn('nm_agent_network_enable',I,P,I)(a,1));ok(fn('nm_agent_hazard_awareness',I,P,I,I)(a,1,1));frames=(F*147)();h=(F*8)();n=(F*12)();v=(F*3)();c=(F*3)()
 for _ in range(120):ok(step(w,actors,1,1/60,1))
 read(a,frames,21);rows=[]
 for j in range(21):rows+=list(frames[j*7:j*7+7])+[0,-2.6,0,0,0,0]
 ok(fn('nm_agent_set_part_states',I,P,V,I)(a,(F*273)(*rows),21));found=[]
 for t in range(55):
  ok(step(w,actors,1,1/60,1));ok(status(a,h,8));ok(net(a,n,12));ok(vel(a,c,v));read(a,frames,21)
  if h[5]>=3 or h[6]>=3:found.append(t);print('wall',wall_y,'t',t,'wall variant',list(h),'arm weights',list(n)[2:4],'vY',round(v[1],3),'handY',round(frames[16*7+1],3),round(frames[20*7+1],3))
 print('wall',wall_y,'instant frames',found,'final COM',list(c),'vel',list(v));fn('nm_agent_destroy',None,P)(a);fn('nm_world_destroy',None,P)(w)
fn('nm_build_destroy',None,P)(b)
