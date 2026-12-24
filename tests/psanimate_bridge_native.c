/* Exercise the actual bridge adapter with the real Linux SDK, without Godot. */
#include "../bridge/bridge.c"
#include <stdio.h>
#include <assert.h>
int main(void){
 assert(nm_unlock_own(N)>=0);char *ch=character();assert(ch);
 assert(nm_init_character(ch)>=0);void*b=nm_build_from_character(ch);free(ch);assert(b);
 void*w=nm_world_create();assert(w);assert(nm_world_add_floor(w,0,0,0,60)>=0);
 void*a=nm_agent_create(b,N,0,1);assert(a);assert(nm_agent_task_balance(a,w,"*",N)>=0);
 void*list[]={a};float f[147],status[8];
 for(int i=0;i<180;i++)assert(nm_world_step_agents(w,list,1,1.f/60,1)>=0);
 assert(nm_agent_is_balancing(a));assert(nm_agent_get_part_transforms(a,f,21)==21);
 float pose[147];memcpy(pose,f,sizeof(pose));
 /* Turn arm target around native world Z, preserving a valid unit quaternion. */
 for(int j=14;j<=16;j++){float *q=pose+j*7+3;float x=q[0],y=q[1],z=q[2],v=q[3];q[0]=.9800666f*x-.1986693f*y;q[1]=.9800666f*y+.1986693f*x;q[2]=.9800666f*z+.1986693f*v;q[3]=.9800666f*v-.1986693f*z;}
 assert(stable_pose(a,pose,146,.7f,0,0,0)<0);
 float maxweight=0;for(int i=0;i<120;i++){
  assert(stable_pose(a,pose,147,.7f,0,0,0)>=0);
  assert(nm_world_step_agents(w,list,1,1.f/60,1)>=0);
  assert(nm_agent_psanimate_status(a,status,8)==8);if(status[4]>maxweight)maxweight=status[4];
 }
 assert(maxweight>.1f);assert(nm_agent_is_balancing(a));assert(!nm_agent_has_fallen(a));
 assert(stable_pose(a,pose,147,.4f,.12f,0,0)>=0);assert(nm_world_step_agents(w,list,1,1.f/60,1)>=0);
 assert(stable_pose(a,N,0,0,0,0,0)>=0);
 for(int i=0;i<150;i++)assert(nm_world_step_agents(w,list,1,1.f/60,1)>=0);
 assert(nm_agent_psanimate_status(a,status,8)==8);assert(status[0]==0 && status[4]<.001f);
 assert(nm_animal_count()==7);
 printf("PASS: native bridge stable pose, mixed pose, balance, fade release, invalid length and seven animals; peak animation weight %.3f\n",maxweight);
 nm_agent_destroy(a);nm_world_destroy(w);nm_build_destroy(b);return 0;
}
