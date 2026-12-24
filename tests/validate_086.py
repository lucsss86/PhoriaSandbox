from pathlib import Path
import hashlib,re,subprocess,zipfile,math
p=Path(__file__).resolve().parents[1]
a=(p/'scripts/delirium_awareness.gd').read_text();c=(p/'bridge/bridge.c').read_text();s=(p/'scripts/studio.gd').read_text();b=(p/'scripts/homer_brain.gd').read_text()
protect=a[a.index('func _protect_arms'):a.index('func _gaze_tick')]
assert 'runtime.hazard_arms(id,out,weight)' in protect
for forbidden in ('"braceForImpact start=true','"upperBodyFlinch start=true','"stopAllBehaviours"','"bodyBalance start=false"','setStiffness','runtime.task('):assert forbidden not in protect
scheduler=a[a.index('var threat:Dictionary={}\n\t\tif scan:'):]
assert 's["brace"]=0.7' in scheduler and 'braceForImpact' not in scheduler and 'runtime.balance_profile' not in scheduler
assert 'brace' not in a[a.index('func busy'):a.index('func supported')]
assert 'contact_gain=0.60' in protect and 'reach*(0.66 if contact else 0.86)' in protect
case=c[c.index(' case HAZARD_ARMS:'):c.index(' case FOLLOW_ARMS:')]
assert 'nm_agent_follow(a,"ua",weight)' in case and 'nm_agent_follow(a,"ua",0)' in case
assert all(x not in case for x in ['"ub"','"lb"','"un"','nm_agent_task','nm_agent_set_strength','nm_msg_send_text'])
assert 'r->hazard_arms[id]=0' in c[c.index(' case FOLLOW_ARMS:'):c.index(' case FOLLOW_MASK:')]
assert 'r->hazard_arms[id]=0' in c[c.index(' case FOLLOW_MASK:'):]
assert 'headLook start=false' in a and 'bodyBalance useHeadLook="+str(balance_look)' in a
assert 'attention_duration:=1.05' in a and 'not displaced:continue' in a
assert 'gaze_restore_pending' in a and 'prop_gaze' in b
assert 'var extra_flags := 447' in s and 'var hazard_dodge := false' in s
assert 'restore_delay:=3.0' in a
# Numeric model of the new blend envelope (not a Godot runtime test).
dt=1/60;w=0.;left=.7
for i in range(120):
 left=.7
 desired=.58
 w+=(desired-w)*(1-math.exp(-dt/.18))
assert .57<w<.59
for i in range(100):
 left=max(0,left-dt)
 x=min(1,left/.26); desired=.58*x*x*(3-2*x)
 w+=(desired-w)*(1-math.exp(-dt/.18))
 if left==0:w*=math.exp(-dt/.26)
assert w<.025
# Check source delimiters and runtime registry.
methods=set(re.findall(r'\{"([a-z_]+)",\d+\}',c));used=set()
for f in (p/'scripts').glob('*.gd'):
 t=f.read_text();used.update(re.findall(r'\bruntime\.([a-z_]+)\(',t));fn=re.findall(r'^func (\w+)\(',t,re.M);assert len(fn)==len(set(fn)),f
 if f.name not in ['homer_brain.gd','studio.gd','delirium_awareness.gd']:continue
 stack=[];quote=None;escape=False;comment=False
 for i,ch in enumerate(t):
  if comment:
   if ch=='\n':comment=False
   continue
  if quote:
   if escape:escape=False
   elif ch=='\\':escape=True
   elif ch==quote:quote=None
   continue
  if ch=='#':comment=True
  elif ch in "\"'":quote=ch
  elif ch in '([{':stack.append(ch)
  elif ch in ')]}':assert stack and stack.pop()=='([{'[')]}'.index(ch)],(f.name,i)
 assert not stack and quote is None,f.name
assert not used-methods,used-methods
with zipfile.ZipFile(p.parent/'Delirium-085.zip') as z:
 for n in ['bin/libdelirium_room.so','bin/libph_euphoria_runtime.so','scripts/drawn_ui.gd','scripts/mobile_controls.gd','scripts/player_sandbox.gd']:
  assert hashlib.sha256(z.read(n)).digest()==hashlib.sha256((p/n).read_bytes()).digest(),n
print('PASS: isolated arm mask, unchanged native balance/task ownership, sustained hazard window, contact compliance and finite attention; numeric blend model')
print('PASS: source delimiters, bridge method registry, original solver binaries, GUI and player controls preserved')
def symbols(path,und):
 out=subprocess.check_output(['readelf','--dyn-syms','--wide',str(path)],text=True)
 return {l.split()[-1].split('@')[0] for l in out.splitlines() if len(l.split())>=8 and ('UND' in l.split())==und and l.split()[-1].startswith('nm_')}
imports=symbols(p/'bin/libdelirium_studio.so',True);exports=symbols(p/'bin/libdelirium_room.so',False);assert imports and not imports-exports,imports-exports
print(f'PASS: {len(imports)} native SDK imports resolved')
print('NOT TESTED: Godot parser/startup or live Android gaze, collision response and physical balance')
