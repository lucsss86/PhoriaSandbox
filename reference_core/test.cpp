#include "offboard.hpp"
#include "clip_table.hpp"
#include "stock_curves.hpp"
#include <iostream>
#include <cassert>
using namespace offboard;
// A flat ledge fixture: wall at z=1, top y=2, width 4, depth 3.
// Sweeps implement closest face contact for this simple AABB only.
std::optional<Hit> fixture(Vec a,Vec b,float r){Vec lo{-2-r,-10-r,1-r},hi{2+r,2+r,4+r},d=b-a;float entry=0,exit=1;Vec n{};float av[]={a.x,a.y,a.z},dv[]={d.x,d.y,d.z},lv[]={lo.x,lo.y,lo.z},hv[]={hi.x,hi.y,hi.z};for(int k=0;k<3;k++){if(std::abs(dv[k])<1e-7f){if(av[k]<lv[k]||av[k]>hv[k])return {};continue;}float t1=(lv[k]-av[k])/dv[k],t2=(hv[k]-av[k])/dv[k];float sign=-1;if(t1>t2){std::swap(t1,t2);sign=1;}if(t1>entry){entry=t1;n={};if(k==0)n.x=sign;if(k==1)n.y=sign;if(k==2)n.z=sign;}exit=std::min(exit,t2);if(entry>exit)return {};}if(entry<0||entry>1||len(n)<.1f)return {};return Hit{a+d*entry,n};}
int main(){
 AnimationBank bank;assert(bank.load("data/human_poses.f32"));size_t samples=0;for(auto&c:clip_table)for(float frac:{0.f,.25f,.5f,.75f,1.f}){auto p=bank.sample(c.name,frac*(c.frames-1)/c.fps,false);assert(p);for(auto&t:*p){assert(std::isfinite(t.translation.x));assert(std::abs(t.rotation.x*t.rotation.x+t.rotation.y*t.rotation.y+t.rotation.z*t.rotation.z+t.rotation.w*t.rotation.w-1)<.0001f);}++samples;}
 auto stand=bank.sample("NB_STAND_0_CYC",0,false);assert(stand&&(*stand)[1].translation.y>.7f);
 assert(std::abs(stock::normal(1)-6)<1e-6f);assert(std::abs(stock::sprint(1)-10)<1e-6f);assert(std::abs(stock::jump_height-.9f)<1e-6f);
 Core c;Input i; i.direction={0,0,.45f};Output o;for(int t=0;t<180;t++){o=c.step(i);assert(std::isfinite(o.velocity.z));}float walking=len(o.velocity);assert(walking>1&&walking<4);i.direction={0,0,1};for(int t=0;t<180;t++)o=c.step(i);float running=len(o.velocity);assert(std::abs(running-6)<.01f);i.sprint=true;float sprint_peak=0;for(int t=0;t<240;t++){o=c.step(i);sprint_peak=std::max(sprint_peak,len(o.velocity));}assert(sprint_peak>7);i.sprint=false;i.direction={};for(int t=0;t<180;t++)o=c.step(i);assert(len(o.velocity)<.001f&&o.mode==Mode::Stand);
 Core turner;i.direction={1,0,0};for(int t=0;t<180;t++)o=turner.step(i);assert(std::abs(wrap(turner.yaw-pi/2))<.2f);
 Core jumper;i={};i.jump=true;o=jumper.step(i);assert(o.mode==Mode::Air&&o.velocity.y>4);i.jump=false;i.grounded=false;float high=0,y=0;for(int t=0;t<100;t++){o=jumper.step(i);y+=o.velocity.y*dt;high=std::max(high,y);if(y<0){i.grounded=true;break;}}o=jumper.step(i);assert(o.mode==Mode::Land);assert(high>.7f&&high<1.0f);
 auto ledge=find_ledge(fixture,{0,0,.5f},{0,0,1},false);assert(ledge);assert(clear_ledge(fixture,*ledge));
 Core climber;i={};i.grounded=false;i.feet={0,.2f,.55f};i.direction={0,0,1};for(int t=0;t<120&&climber.mode!=Mode::Hang;t++)o=climber.step(i,fixture);assert(climber.mode==Mode::Hang);i.climb=true;o=climber.step(i,fixture);i.climb=false;assert(climber.mode==Mode::Mantle);for(int t=0;t<120&&climber.mode!=Mode::Stand;t++)o=climber.step(i,fixture);assert(climber.mode==Mode::Stand);assert(std::abs(o.root_target.y-2.015f)<.03f);
 Core barrier;i={};i.direction={0,0,1};for(int t=0;t<100;t++)o=barrier.step(i);i.obstacle=true;i.obstacle_normal={0,0,-1};o=barrier.step(i);assert(o.velocity.z<=.0001f);
 Core moving;i={};i.support_velocity={2,0,0};o=moving.step(i);assert(std::abs(o.velocity.x-2)<.001f);
 assert(!find_ledge(fixture,{0,0,.5f},{0,0,-1},false));assert(!find_ledge(fixture,{5,0,.5f},{0,0,1},false));
 Core dropping;i={};i.grounded=false;i.feet={0,.2f,.55f};i.direction={0,0,1};for(int t=0;t<120&&dropping.mode!=Mode::Hang;t++)o=dropping.step(i,fixture);assert(dropping.mode==Mode::Hang);i.release=true;o=dropping.step(i,fixture);assert(dropping.mode==Mode::Air&&!o.attached);
 int ik=0;for(int k=0;k<1000;k++){float x=.01f+k*.00065f;auto a=solve_arm({}, {x,0,0},{0,1,0},.35f,.32f);assert(std::abs(len(a.elbow)-.35f)<.0001f);assert(std::abs(len(a.wrist-a.elbow)-.32f)<.0001f);ik++;}
 std::cout<<"PASS "<<samples<<" stock clip samples; walking "<<walking<<" m/s; run "<<running<<" m/s; sprint peak "<<sprint_peak<<" m/s; jump apex "<<high<<" m; catch/hang/mantle/settle fixture; "<<ik<<" arm IK cases\n";
}
