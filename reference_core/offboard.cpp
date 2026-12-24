#include "offboard.hpp"
#include "stock_curves.hpp"
#include "clip_table.hpp"
#include <fstream>
#include <cstring>
namespace offboard {
using namespace stock;
static constexpr Vec up{0,1,0};
bool clear_ledge(const Sweep& q,const Ledge& l){if(!q)return false;Vec right=cross(up,l.forward);for(Vec off:{Vec{},right*.25f,right*(-.25f),l.forward*.25f,l.forward*(-.25f)}){Vec p=l.landing+off;auto g=q(p+up*.15f,p-up*.15f,0);if(!g||std::abs(g->point.y-l.landing.y)>.06f||g->normal.y<.95f)return false;if(q(p+up*.35f,p+up*1.55f,.28f))return false;}return !q(l.anchor+up*.65f-l.forward*.32f,l.landing+up*.65f,.22f);}
std::optional<Ledge> find_ledge(const Sweep& q,Vec feet,Vec facing,bool air){if(!q)return {};facing=unit(horizontal(facing));if(len(facing)<.1f)return {};Vec chest=feet+up*1.15f;auto wall=q(chest,chest+facing*(air?2.6f:.95f),0);if(!wall||std::abs(wall->normal.y)>.2f||dot(wall->normal,facing)>-.65f)return {};Vec f=unit(horizontal(wall->normal)*-1),right=cross(up,f),probe=wall->point+f*.12f;auto top=q({probe.x,feet.y+2.75f,probe.z},{probe.x,feet.y+(air?1.25f:1.9f),probe.z},0);if(!top||top->normal.y<.95f)return {};Ledge l; l.forward=f;l.anchor={wall->point.x,top->point.y+.025f,wall->point.z};l.anchor=l.anchor+f*.055f;l.landing=Vec{wall->point.x,top->point.y+.015f,wall->point.z}+f*.62f;for(int i=0;i<2;i++){Vec p=wall->point+f*.08f+right*(i==0?.30f:-.30f);auto h=q({p.x,top->point.y+.15f,p.z},{p.x,top->point.y-.15f,p.z},0);if(!h||std::abs(h->point.y-top->point.y)>.06f||h->normal.y<.95f)return {};l.palms[i]=h->point+h->normal*.005f;l.normals[i]=h->normal;}if(!clear_ledge(q,l))return {};Vec outside=l.anchor-f*.32f;if(q(outside-up*1.25f,outside+up*.55f,.20f))return {};return l;}
ArmIK solve_arm(Vec shoulder,Vec target,Vec pole,float upper_length,float fore_length){
 if(upper_length<=0||fore_length<=0)return {shoulder,shoulder,false};
 Vec d=target-shoulder;float distance=len(d),lo=std::abs(upper_length-fore_length)+1e-5f,hi=upper_length+fore_length-1e-5f;Vec axis=unit(d,{0,0,1});float l=clamp(distance,lo,hi);Vec side=unit(reject(pole-shoulder,axis));if(len(side)<.1f)side=unit(cross(axis,std::abs(axis.y)<.9f?up:Vec{1,0,0}));float x=(upper_length*upper_length-fore_length*fore_length+l*l)/(2*l);float y=std::sqrt(std::max(0.f,upper_length*upper_length-x*x));return {shoulder+axis*x+side*y,shoulder+axis*l,distance<=hi&&distance>=lo};
}
static float cycle_speed(const char*n){for(auto&c:clip_table)if(std::string(c.name)==n)return len(horizontal(c.travel))*c.fps/std::max(1u,c.frames-1);return 1;}
static Mode locomotion(float speed){static const float w=cycle_speed("NB_WALK_FWD_CYC"),r=cycle_speed("NB_RUN_FWD_CYC"),s=cycle_speed("NB_SPRINT_FWD_CYC");return speed<=.01f?Mode::Stand:speed<=(w+r)*.5f?Mode::Walk:speed<=(r+s)*.5f?Mode::Run:Mode::Sprint;}
static std::string locomotion_clip(Mode m,const Input&i,float slope){if(m==Mode::Stand)return i.thin?"NB_STAND_0_THIN_CYC":"NB_STAND_0_CYC";std::string s=m==Mode::Walk?"NB_WALK_FWD":m==Mode::Run?"NB_RUN_FWD":"NB_SPRINT_FWD";if(i.thin&&m!=Mode::Sprint)return s+"_THIN_CYC";if(std::abs(slope)<7.5f)return s+"_CYC";if(i.stairs){if(slope<0)return s+"_STAIRDN30_CYC";return s+(m==Mode::Run&&slope<22.5f?"_STAIRUP15_CYC":"_STAIRUP30_CYC");}return s+(slope<0?"_RAMPDN":"_RAMPUP")+(std::abs(slope)>30&&m!=Mode::Sprint?"45_CYC":"15_CYC");}
Output Core::step(const Input&i,const Sweep&q){
 Output o;float previous_phase=phase;clock+=dt;cooldown=std::max(0.f,cooldown-dt);Vec f{std::sin(yaw),0,std::cos(yaw)},right=cross(up,f),normal=unit(i.ground_normal,up);Vec raw=horizontal(i.direction);float mag=std::min(1.f,len(raw));Vec dir=unit(raw,f);float a=wrap(angle(f,dir));float normangle=1-std::abs(a)/pi;
 bool jump_edge=i.jump&&!was_jump,climb_edge=i.climb&&!was_climb;was_jump=i.jump;was_climb=i.climb;
 // Parkour adapter owns root target only in attached phases. No board state.
 if(ledge&&(mode==Mode::Catch||mode==Mode::Hang||mode==Mode::Mantle||mode==Mode::Settle)){
  auto l=*ledge; if(i.release||!clear_ledge(q,l)){ledge.reset();mode=Mode::Air;air_v=0;cooldown=.3f;}
  else{climb_time+=dt;Vec hang=l.anchor-l.forward*.32f-up*1.60f;o.attached=true;o.hand_targets=l.palms;o.hand_weight=1;o.reach=1;o.yaw=std::atan2(l.forward.x,l.forward.z);yaw=o.yaw;o.velocity={};
   if(mode==Mode::Catch){float duration=std::min(.5f,.22f+len(catch_start-hang)*.18f);o.root_target=mix(catch_start,hang,smooth(climb_time/duration));if(climb_time>=duration){mode=Mode::Hang;climb_time=0;}}
   else if(mode==Mode::Hang){o.root_target=hang;if(climb_edge||jump_edge){mode=Mode::Mantle;climb_time=0;mantle_start=hang;}}
   else if(mode==Mode::Mantle){ // custom target curve, not a recovered authored clip
    float t=clamp(climb_time/1.05f,0,1);Vec raised=l.anchor-l.forward*.32f+up*.015f;o.root_target=t<.55f?mix(mantle_start,raised,smooth(t/.55f)):mix(raised,l.landing,smooth((t-.55f)/.45f));o.hand_weight=1-smooth((t-.50f)/.05f);if(t>=1){mode=Mode::Settle;climb_time=0;}}
   else{o.root_target=l.landing;o.hand_weight=0;if(climb_time>=.25f){mode=Mode::Stand;ledge.reset();cooldown=.3f;}}
   o.mode=mode;o.clip="";o.animation_time=climb_time;return o;}}
 // Source-derived ground input magnitude and steering curves.
 float magnitude=stick_move(normangle)*mag,steering=stick_turn(normangle)*mag*(a>=0?1:-1);
 grace=i.sprint?.3f:grace-dt;bool sprint=(grace>0||i.sprint)&&!i.edge;sprint_time=clamp(sprint_time+(sprint?dt:-dt),0,sprint_cap);float blend=sprint?sprint_blend(sprint_time):0;float desired=std::fma(1-blend,stock::normal(magnitude),blend*stock::sprint(magnitude));
 // Source slide velocity kernel.
 Vec down=up*(-1),downhill=reject(down,normal);float factor=slide_slope(clamp(-downhill.y,0,1))*slide_speed(dot(velocity,unit(downhill)*-1));Vec accel=limit(downhill*(9.8f*factor),5);if(!i.slope_mode){slide=slide*.95f+accel*.05f;if(dot(accel,accel)<.010000001f)slide=slide*.9f;}bool sliding=dot(slide,slide)>.010000001f;
 if(i.obstacle&&desired>0){Vec opposite=i.obstacle_normal*-1;float d=wrap(angle(opposite,dir)),face=wrap(angle(opposite,f));centered=(centered?55.f:25.f)*rad>std::abs(d);if(std::abs(face)<pi*.5f){float correction=centered?face*(-2/pi)*.5f:(-face*(2/pi)+(d<=0?-1:1))*.5f;correction=clamp(correction,-1,1);steering=steering*correction<0?correction:(std::abs(correction)>std::abs(steering)?correction:steering);if(centered)desired=0;}}
 else{centered=false;if(sliding){float sl=wrap(angle(reject(slide,normal),reject(f,normal),normal));float sign=sl>=0?1:-1;desired*=1-std::abs(steering);if(steering*sign>0)steering*=clamp((45*rad-sl*sign)/(45*rad),0,1);steering=clamp(steering-slide_steering(sign*sl/pi)*sign,-1,1);if(std::abs(sl)<pi/2)desired+=len(slide);}else if(i.edge&&desired>0){Vec t=dot(i.edge_tangent,dir)>=0?i.edge_tangent:i.edge_tangent*-1;Vec delta=i.edge_point+t*.5f-i.feet;if(dot(unit(horizontal(dir)),unit(horizontal(delta)))>.9f)steering=clamp(dot(unit(delta,f),right)*.5f,-1,1);}}
 Vec projected=unit(reject(f,normal),f);float slope=std::asin(clamp(projected.y,-1,1))/rad;
 if(mode!=Mode::Air&&!i.grounded){mode=Mode::Air;air_v=velocity.y;}
 if(mode!=Mode::Air&&jump_edge&&i.grounded){Vec planar=reject(velocity,normal);planar=planar+f*std::max(0.f,-dot(planar,f)); // remove backwards component
  if(dot(planar,planar)<1){planar=limit(planar+raw,1);}
  Vec impulse=planar*jump_scalar+normal*std::max(0.f,normal.y*std::sqrt(jump_height*19.6f));
  float requested=stock::turn(speed)*steering*rad;float jump_angle=clamp(clamp(requested,turn-1.7453293f,turn+1.7453293f)*.4f,-.2617994f,.2617994f);
  impulse=impulse*std::cos(jump_angle)+cross(normal,impulse)*std::sin(jump_angle)+normal*(dot(normal,impulse)*(1-std::cos(jump_angle)));velocity=impulse;air_v=impulse.y;mode=Mode::Air;climb_time=0;}
 if(mode==Mode::Air){if(i.grounded&&!jump_edge&&air_v<=0){mode=Mode::Land;climb_time=0;velocity.y=0;}else{air_v-=9.8f*dt;velocity.y=air_v;climb_time+=dt;}}
 if(mode!=Mode::Air){float target=i.slope_mode?stock::slope_mode(std::abs(slope)):slope_scalar(slope)*desired;
  if(!i.slope_mode&&desired>.5f&&target<speed){float gravity=velocity.y>0?-9.8f*dt*std::max(0.f,projected.y):0;target=speed+std::min(std::max(target-speed,-2.f)*dt,gravity);}
  Vec t=projected*target;float error=stock::turn(speed)*steering*rad-turn;float delta=turn_delta(speed)*rad;turn+=clamp(error,-delta,delta);velocity=velocity+limit(t-velocity,i.slope_mode?.5f:.2f);if(i.obstacle){Vec n=unit(i.obstacle_normal*-1);float p=dot(velocity,n);if(p>0)velocity=velocity-n*p;}speed=len(velocity);yaw=wrap(yaw+turn*dt);if(mode==Mode::Land){climb_time+=dt;if(climb_time>.25f)mode=locomotion(speed);}else mode=locomotion(speed);
 }
 // Source approach envelope and collision checks. Approximate hand reach gate until rig IK is connected.
 if(cooldown<=0&&q&&mag>.2f&&(mode==Mode::Air||i.grounded)){
  auto found=find_ledge(q,i.feet,dir,true);if(found){Vec sep=found->anchor-i.feet;float dist=len(horizontal(sep));bool valid=sep.y>.35f&&sep.y<2.75f&&dist<2.7f&&dot(sep,found->forward)>0&&dot(dir,found->forward)>.65f&&dot(velocity,found->forward)>=-.3f;float goal=valid?smooth((2.6f-dist)/1.8f)*(mode==Mode::Air?1:.45f):0;reach+=(goal-reach)*(1-std::exp(-dt/.10f));o.hand_targets=found->palms;o.hand_weight=reach*.75f;if(mode==Mode::Air&&valid&&reach>=.95f&&dist<.8f&&sep.y<2.0f){ledge=found;catch_start=i.feet;mode=Mode::Catch;climb_time=0;}}
  else reach*=std::exp(-dt/.10f);
 }else reach*=std::exp(-dt/.10f);
 o.mode=mode;o.yaw=yaw;o.reach=reach;o.root_target=i.feet;o.velocity=velocity+(mode==Mode::Air?Vec{}:i.support_velocity);
 if(mode==Mode::Air||mode==Mode::Catch){o.clip=i.obstacle?"JNB_STAND_0_TO_BIG_GRND_0":len(horizontal(velocity))>=3?"JNB_RUN_FWD_0_TO_BIG_FWD_25":"JNB_STAND_0_TO_BIG_FWD_0";o.animation_time=climb_time;}
 else if(mode==Mode::Land){o.clip=len(horizontal(velocity))>1?"NB_LAND_BIG_FWD_25_INTO_RUN_FWD":"NB_LAND_BIG_GRND_0_INTO_STAND";o.animation_time=climb_time;}
 else{o.clip=locomotion_clip(mode,i,slope);float dur=1,travel=0;for(auto&c:clip_table)if(o.clip==c.name){dur=(c.frames-1)/c.fps;travel=len(horizontal(c.travel));break;}if(mode==Mode::Stand){phase=0;o.animation_time=clock;}else{phase+=travel>.001f?speed/travel*dt:dt;phase-=std::floor(phase);o.animation_time=phase*dur;}}
 // Start/stop transition selector. Source clip names, independently authored timing policy.
 if(mode==Mode::Air||mode==Mode::Catch||mode==Mode::Land){transition.clear();previous_loco=Mode::Stand;}
 else {
  if(previous_loco!=mode){
   if(previous_loco==Mode::Stand&&mode!=Mode::Stand){std::string gait=mode==Mode::Walk?"WALK":mode==Mode::Run?"RUN":"SPRINT";transition="NB_STAND_0_INTO_"+gait+"_FWD";}
   else if(mode==Mode::Stand){std::string gait=previous_loco==Mode::Walk?"WALK":previous_loco==Mode::Run?"RUN":"SPRINT";int quarter=(int(std::round(previous_phase*4))%4)*25;transition="NB_"+gait+"_FWD_"+std::to_string(quarter)+"_INTO_STAND_0";}
   else if(!transition.empty()&&mode!=Mode::Stand&&previous_loco!=Mode::Stand){transition.clear();}
   transition_time=0;previous_loco=mode;
  }
  if(!transition.empty()){const ClipInfo* info=nullptr;for(auto&c:clip_table)if(transition==c.name){info=&c;break;}if(info&&transition_time<(info->frames-1)/info->fps){o.clip=transition;o.animation_time=transition_time;transition_time+=dt;}else transition.clear();}
 }
 o.phase=phase;return o;
}
static Quat qnorm(Quat q){float n=std::sqrt(q.x*q.x+q.y*q.y+q.z*q.z+q.w*q.w);if(n<1e-8f)return {};return{q.x/n,q.y/n,q.z/n,q.w/n};}
static Quat qmul(Quat a,Quat b){return{a.w*b.x+a.x*b.w+a.y*b.z-a.z*b.y,a.w*b.y-a.x*b.z+a.y*b.w+a.z*b.x,a.w*b.z+a.x*b.y-a.y*b.x+a.z*b.w,a.w*b.w-a.x*b.x-a.y*b.y-a.z*b.z};}
static Vec rotate(Quat q,Vec v){Vec u{q.x,q.y,q.z};return v+cross(u,cross(u,v)+v*q.w)*2;}
static Quat qmix(Quat a,Quat b,float t){if(a.x*b.x+a.y*b.y+a.z*b.z+a.w*b.w<=0)b={-b.x,-b.y,-b.z,-b.w};return qnorm({a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t,a.z+(b.z-a.z)*t,a.w+(b.w-a.w)*t});}
static Transform frame(const float*p){return{{p[0],p[1],p[2]},qnorm({p[3],p[4],p[5],p[6]}),{p[7],p[8],p[9]}};}
const ClipInfo* AnimationBank::info(const std::string&name)const{for(auto&c:clip_table)if(name==c.name)return &c;return nullptr;}
bool AnimationBank::load(const std::string&path){std::ifstream f(path,std::ios::binary|std::ios::ate);if(!f)return false;auto bytes=f.tellg();if(bytes<=0||bytes%4!=0)return false;data.resize(size_t(bytes)/4);f.seekg(0);if(!f.read(reinterpret_cast<char*>(data.data()),bytes)){data.clear();return false;}for(auto&c:clip_table)if(c.offset/4+size_t(c.frames)*250>data.size()){data.clear();return false;}auto r=info("RIG_TPOSE");if(!r){data.clear();return false;}for(size_t j=0;j<25;j++)rest[j]=frame(data.data()+r->offset/4+j*10);return true;}
std::optional<Pose> AnimationBank::sample(const std::string&name,float seconds,bool loop)const{auto c=info(name);if(!c||data.empty()||!std::isfinite(seconds)||seconds<0)return {};float end=float(c->frames-1);float pos=seconds*c->fps;if(loop&&end>0)pos=std::fmod(pos,end);else pos=std::min(pos,end);unsigned a=unsigned(pos),b=std::min(a+1,c->frames-1);float t=float(unsigned((pos-a)*65535))/65535;Pose p;for(size_t j=0;j<25;j++){auto A=frame(data.data()+c->offset/4+a*250+j*10),B=frame(data.data()+c->offset/4+b*250+j*10);Transform m{mix(A.scale,B.scale,t),qmix(A.rotation,B.rotation,t),mix(A.translation,B.translation,t)};if(name!="RIG_TPOSE"&&j>0&&name.rfind("G_BODYTWEAK_NB_",0)!=0){auto r=rest[j];m.translation=rotate(r.rotation,m.translation)+r.translation;m.rotation=qnorm(qmul(r.rotation,m.rotation));m.scale={m.scale.x*r.scale.x,m.scale.y*r.scale.y,m.scale.z*r.scale.z};}p[j]=m;}return p;}
}
