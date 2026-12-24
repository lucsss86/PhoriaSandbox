import ctypes as C,math
L=C.CDLL('./bin/linux/libdelirium_room.so');P=C.c_void_p;I=C.c_int;F=C.c_float;S=C.c_char_p;V=C.POINTER(F)
def fn(n,r,*a):f=getattr(L,n);f.restype=r;f.argtypes=a;return f
def ok(x):assert x>=0,x;return x
ok(fn('nm_unlock_own',I,S)(open('assets/gtaiv/number_profiles/gta1040-expanded.txt','rb').read()));ok(fn('nm_load_task_params',I,S)(b'assets/gtaiv/taskParams.txt'));s=open('assets/homer-gta1040.json','rb').read();ok(fn('nm_init_character',I,S)(s));b=fn('nm_build_from_character',P,S)(s)
read=fn('nm_agent_get_part_transforms',I,P,V,I);step=fn('nm_world_step_agents',I,P,C.POINTER(P),I,F,I);status=fn('nm_agent_hazard_status',I,P,V,I);net=fn('nm_agent_network_status',I,P,V,I);vel=fn('nm_agent_get_com',I,P,V,V)
for mesh in [False,True]:
 for wall_y in [-.7,-.85,-1.0]:
  w=fn('nm_world_create',P)();ok(fn('nm_world_add_floor',I,P,F,F,F,F)(w,0,0,0,60))
  if mesh:ok(fn('nm_world_add_mesh',I,P,V,I,C.POINTER(C.c_uint32),I,C.POINTER(C.c_uint8))(w,(F*12)(-2,wall_y,0,2,wall_y,0,2,wall_y,2.4,-2,wall_y,2.4),4,(C.c_uint32*6)(0,2,1,0,3,2),2,None))
  else:ok(fn('nm_world_set_walls',I,P,V,I)(w,(F*10)(0,wall_y,1.2,0,0,0,1,2,.1,1.2),1))
  a=fn('nm_agent_create',P,P,V,F,F)(b,None,0,1);actors=(P*1)(a)
  ok(fn('nm_agent_task_balance',I,P,P,S,V)(a,w,b'*',None));ok(fn('nm_agent_network_enable',I,P,I)(a,1));ok(fn('nm_agent_hazard_awareness',I,P,I,I)(a,1,1));frames=(F*147)();h=(F*8)();n=(F*12)();v=(F*3)();c=(F*3)()
  for _ in range(120):ok(step(w,actors,1,1/60,1))
  read(a,frames,21);rows=[]
  for j in range(21):rows+=list(frames[j*7:j*7+7])+[0,-2.6,0,0,0,0]
  ok(fn('nm_agent_set_part_states',I,P,V,I)(a,(F*273)(*rows),21));first=None;push=[];closest=[10.,10.];plane=wall_y+(0 if mesh else .1)
  for t in range(80):
   ok(step(w,actors,1,1/60,1));ok(status(a,h,8));ok(net(a,n,12));ok(vel(a,c,v));read(a,frames,21)
   if h[5]>=3 or h[6]>=3:
    if first is None:first=t
    for i,k in enumerate([16,20]):closest[i]=min(closest[i],abs(frames[k*7+1]-plane))
   for i,k in enumerate([16,20]):
    if h[5+i]==4:push.append((t,k,round(abs(frames[k*7+1]-plane),4)))
  print('mesh' if mesh else 'box',wall_y,'activation',first,'palm contact push',push,'nearest hand centre gaps',closest,'final velocity',list(v))
  assert first is not None and first<18,(mesh,wall_y,'no immediate wall brace')
  assert push and min(x[2] for x in push)<.15,(mesh,wall_y,'no real palm push')
  assert max(closest)<.20,(mesh,wall_y,'hands never reached wall')
  fn('nm_agent_destroy',None,P)(a);fn('nm_world_destroy',None,P)(w)
fn('nm_build_destroy',None,P)(b);print('RESULT six native wall contact cases passed')
