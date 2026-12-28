/* Godot 4.4 GDExtension bridge to the unmodified Delirium Android library.
 * ABI subset from Godot 4.4.1 gdextension_interface.h (MIT).
 * Native simulation stays in Delirium; no second ragdoll solver. */
typedef unsigned char u8; typedef unsigned int u32; typedef long long i64; typedef __SIZE_TYPE__ size_t;
extern int snprintf(char*,size_t,const char*,...);
extern void *calloc(size_t,size_t); extern void *malloc(size_t); extern void free(void*); extern int strcmp(const char*,const char*); extern void *memset(void*,int,size_t); extern void *memcpy(void*,const void*,size_t);
#define N ((void*)0)
enum { NIL=0,BOOL=1,INT=2,FLOAT=3,STRING=4,VEC3=9,SNAME=21,PACKED_BYTES=29,PACKED=32 };
typedef union { void *align; unsigned char b[64]; double d; } Opaque;
typedef struct { int error,argument,expected; } Err;
typedef struct { int type; void *name,*class_name; u32 hint; void *hint_string; u32 usage; } Prop;
typedef void (*Call)(void*,void*,const void**,i64,void*,Err*);
typedef struct { void *name,*userdata; Call call; void *ptrcall; u32 flags; u8 has_ret; Prop *ret; int retmeta; u32 argc; Prop *args; int *argmeta; u32 defaults; void **defaultargs; } Method;
typedef struct {u8 is_virtual,is_abstract,is_exposed,is_runtime; const void *icon; void *set,*get,*get_property_list,*free_property_list,*can_revert,*get_revert,*validate,*notification,*to_string,*reference,*unreference; void *(*create)(void*,u8); void (*release)(void*,void*); void *recreate,*get_virtual,*get_virtual_data,*call_virtual_data,*userdata;} Class;
typedef struct {int level; void *userdata; void (*initialize)(void*,int); void (*deinitialize)(void*,int);} Init;
typedef void (*Fn)(void); typedef Fn (*GetProc)(const char*);
typedef void (*Construct)(void*,void*); typedef void (*DefaultConstruct)(void*,const void**); typedef void (*Destroy)(void*);
static Construct (*from_type)(int),(*to_type)(int);
static DefaultConstruct (*get_ctor)(int,int); static Destroy (*get_dtor)(int);
static void (*v_destroy)(void*),(*v_nil)(void*); static int (*v_type)(const void*);
static void (*sname_new)(void*,const char*),(*str_new)(void*,const char*);
static i64 (*str_utf8)(const void*,char*,i64);
static void (*v_call)(void*,const void*,const void**,i64,void*,Err*);
static float *(*packed_index)(void*,i64);
static const float *(*packed_index_const)(const void*,i64);
static void (*reg_class)(void*,const void*,const void*,const Class*),(*reg_method)(void*,const void*,const Method*),(*unreg_class)(void*,const void*);
static void *(*construct_object)(const void*); static void (*set_instance)(void*,const void*,void*);
static void (*object_destroy)(void*);
static void *library; static Opaque class_name,parent_name,empty_name,empty_string,resize_name,size_name;
/* Actual 0.9.3 SDK network; packets use native Z-up coordinates. */
extern int nm_core_version(void),nm_number_schema(void),nm_numbers_are_provisional(void);
#include "hom_compat.h"
extern int nm_agent_psanimate_configure(void*,int,const float*,int),nm_agent_psanimate_pose(void*,const float*,int),nm_agent_psanimate_stop(void*,int),nm_agent_psanimate_joint_count(const void*),nm_agent_psanimate_joint_part(const void*,int),nm_agent_psanimate_weights(void*,const float*,int),nm_agent_psanimate_status(const void*,float*,int);
extern int nm_agent_hazard_awareness(void*,int,int),nm_agent_hazard_status(const void*,float*,int);
extern int nm_animal_count(void),nm_animal_name(int,char*,int),nm_animal_step(void*,const void*,float),nm_animal_frames(const void*,float*,int),nm_animal_set(void*,const char*,const char*),nm_animal_state(const void*,char*,int);
extern int nm_animal_hit(void*,int,const float*,const float*,float);
extern void *nm_animal_create(const void*,int,const float*,float,int);extern void nm_animal_destroy(void*);
extern void *nm_animal_create_upstream(const void*,int,const float*,float);
extern int nm_animal_move(void*,float,float),nm_animal_part_info(const void*,int,float*,int),nm_animal_apply_upstream_task(void*,const char*,char*,int),nm_animal_task_json(void*,const char*,char*,int),nm_upstream_humanoid_task(void*,const void*,const char*,int,char*,int);
typedef struct {int parent_part;float parent_q[4],parent_w[3],child_q[4],child_w[3],neutral_q[4],reaction_q[4],stiffness,damping,max_torque,weight;} AppendageJoint;
typedef struct {float torque[3],weight;int state;} AppendageDrive;
extern int nm_agent_appendage_drives(const void*,const AppendageJoint*,AppendageDrive*,int);
#define ANIMAL_PART_CAP 64
extern int nm_agent_network_enable(void*,int),nm_agent_network_lock(void*,int),nm_agent_network_status(const void*,float*,int),nm_agent_network_hazard(void*,int,const float*,int),nm_agent_network_shield_pose(void*,const float*,int);
/* Delirium SDK exports. */
extern int nm_version(void),nm_unlock_own(const char*),nm_own_character(char*,int),nm_init_character(const char*),nm_last_error(char*,int);
extern void *nm_build_from_character(const char*),*nm_world_create(void),*nm_agent_create(const void*,const float*,float,float);
extern void nm_world_destroy(void*),nm_build_destroy(void*),nm_agent_destroy(void*);
extern int nm_world_add_floor(void*,float,float,float,float),nm_agent_task_balance(void*,void*,const char*,const float*),nm_world_step_agents(void*,void*const*,int,float,int);
extern int nm_agent_part_count(void*),nm_agent_get_part_transforms(void*,float*,int),nm_agent_get_com(void*,float*,float*),nm_agent_has_fallen(void*),nm_agent_is_balancing(void*);
extern int nm_world_set_boxes(void*,const float*,int),nm_agent_raycast(void*,const float*,const float*,float*,float*),nm_agent_apply_impulse(void*,int,const float*,const float*),nm_agent_leash(void*,int,const float*,const float*,float),nm_agent_unleash(void*,int),nm_agent_set_stick(void*,int,float,float,float);
extern int nm_message_count(void),nm_message_name(int,char*,int),nm_message_param_count(int),nm_message_param_name(int,int,char*,int),nm_message_param_doc(int,int,char*,int),nm_msg_send_text(void*,void*,const char*),nm_agent_set_reactions(void*,int);
extern int nm_agent_muscle_rise(void*,void*,int,float),nm_agent_task_relax(void*,float,float),nm_agent_task_brace(void*,void*,const char*),nm_agent_task_catch_fall(void*,const char*),nm_agent_task_high_fall(void*,void*,const char*,int),nm_agent_task_fall_down(void*,void*,float),nm_agent_task_roll_up_relax(void*,void*,float,float,int),nm_agent_jump(void*,int,const float*),nm_agent_task_stop(void*);
extern int nm_agent_is_resting(void*,void*),nm_agent_should_get_up(void*,float),nm_agent_is_dead(void*),nm_agent_get_part_contact(void*,int),nm_agent_get_part_velocity(void*,int,float*,float*),nm_agent_set_incoming_transforms(void*,const float*,int),nm_agent_thrown_at(void*,void*,const float*,const float*,int,int),nm_agent_set_strength(void*,float),nm_world_set_box_spins(void*,const float*,int),nm_world_set_box_kinds(void*,const int*,int),nm_agent_task_flinch(void*,void*,const char*,const float*),nm_agent_task_explosion(void*,void*,const float*,float,float),nm_agent_task_on_fire(void*,void*,float),nm_agent_set_water(void*,void*,float),nm_agent_task_jump_roll(void*,void*),nm_agent_task_pose(void*,void*,float,float),nm_agent_task_sit(void*,void*,const float*,const float*),nm_agent_task_brace_control(void*,void*,const float*,const float*,const float*);
extern int nm_message_param_default(int,int,float*),nm_message_param_used(int,int),nm_agent_get_param_string(const void*,const char*,const char*,char*,int);
extern int nm_agent_get_param(const void*,const char*,const char*,float*),nm_agent_task_shot_force(void*,const void*,const char*,int,const float*,const float*,float,float),nm_agent_task_melee_hit(void*,const void*,const float*,const float*,const float*,int);
extern void nm_set_headshot_kills(int);
extern int nm_set_surface(int,float,float);
extern int nm_world_add_mesh(void*,const float*,int,const u32*,int,const u8*);
extern int nm_agent_task_running(const void*);
extern int nm_agent_tase(void*,const void*,float),nm_agent_task_car_door(void*,const void*,int,const float*),nm_agent_near_miss(void*,const void*,const float*,const float*),nm_agent_set_dive(void*,float),nm_agent_task_script(void*,int);
extern int nm_agent_set_attacker(void*,const float*,int),nm_agent_gun_ready(void*);
extern int nm_agent_follow(void*,const char*,float),nm_agent_task_tackle(void*,void*,void*,int,int),nm_agent_tackle_state(void*);
extern int nm_unlock(const char*),nm_load_task_params(const char*),nm_agent_set_part_states(void*,const float*,int),nm_agent_set_mode(void*,int);
extern int nm_agent_set_dead(void*,int);
extern int nm_agent_set_part_state(void*,int,const float*,const float*,const float*,const float*);
extern int nm_weapons_load_info(const char*),nm_weapon_count(void),nm_weapon_get(int,char*,int,char*,int,float*),nm_agent_sever(void*,const void*,int,const float*,const float*),nm_agent_is_severed(const void*,int);
extern float nm_agent_shoot_weapon(void*,const void*,int,int,const float*,const float*,float);
#include "advisor.h"
#ifdef __EMSCRIPTEN__
extern int nm_agent_network_program(void*,const char*);
extern int nm_agent_network_layers(void*,const float*,int);
extern float nm_agent_network_lane_weight(const void*,int);
extern int nm_agent_grip_mask(const void*);
extern int nm_world_set_box_mass_props(void*,const float*,int);
extern int nm_agent_box_impulses(const void*,const void*,float*,int);
extern int nm_animal_box_impulses(const void*,const void*,float*,int);
#endif
/* Optional DeliriumNetwork authored layer bindings. Keep old SDKs loadable. */
static int (*network_program_api)(void*,const char*);
static int (*network_layers_api)(void*,const float*,int);
static float (*network_lane_api)(const void*,int);
static int (*grip_mask_api)(const void*);
static int network_layers_checked;
static int network_layers_available(void){
 if(!network_layers_checked){
  network_layers_checked=1;
#ifdef __EMSCRIPTEN__
  network_program_api=nm_agent_network_program; network_layers_api=nm_agent_network_layers; network_lane_api=nm_agent_network_lane_weight; grip_mask_api=nm_agent_grip_mask;
#else
#ifdef _WIN32
  void* lib=dlopen("delirium_physics.dll",2);
#else
  void* lib=dlopen("libdelirium_room.so",2);
#endif
  if(lib){network_program_api=(__typeof__(network_program_api))dlsym(lib,"nm_agent_network_program");network_layers_api=(__typeof__(network_layers_api))dlsym(lib,"nm_agent_network_layers");network_lane_api=(__typeof__(network_lane_api))dlsym(lib,"nm_agent_network_lane_weight");grip_mask_api=(__typeof__(grip_mask_api))dlsym(lib,"nm_agent_grip_mask");}
#endif
 }
 return network_layers_api!=N;
}

/* Optional newer SDK ABI. Old installed libraries remain loadable. */
static int (*mass_props_api)(void*,const float*,int);
static int (*agent_impulse_api)(const void*,const void*,float*,int);
static int (*animal_impulse_api)(const void*,const void*,float*,int);
static int mass_api_checked;
static int mass_api(void){
 if(!mass_api_checked){mass_api_checked=1;
#ifdef __EMSCRIPTEN__
 mass_props_api=nm_world_set_box_mass_props; agent_impulse_api=nm_agent_box_impulses; animal_impulse_api=nm_animal_box_impulses;
#else
#ifdef _WIN32
 void* lib=dlopen("delirium_physics.dll",2);
#else
 void* lib=dlopen("libdelirium_room.so",2);
#endif
 if(lib){mass_props_api=(__typeof__(mass_props_api))dlsym(lib,"nm_world_set_box_mass_props");agent_impulse_api=(__typeof__(agent_impulse_api))dlsym(lib,"nm_agent_box_impulses");animal_impulse_api=(__typeof__(animal_impulse_api))dlsym(lib,"nm_animal_box_impulses");}
#endif
 }
 return mass_props_api&&agent_impulse_api&&animal_impulse_api;
}
#include "skate.h"
extern void *nm_build_named(const void*,const char*),*nm_build_random(const void*,int,float,int),*nm_build_sized(const void*,float,float,float,float,float,float,float,float);
extern void *nm_build_fit(const void*,const float*),*nm_rig_create(const void*,int,const int*,const float*,const int*);
extern int nm_build_edit_part(void*,int,float,float,float,float,float);
extern int nm_build_rotate_part(void*,int,float,float,float,float);
extern int nm_build_set_weight(void*,float),nm_build_part_frame(const void*,int,float*,float*),nm_rig_joints(int,const int*,const float*,int*,float*),nm_rig_check(int,const int*,const float*,const int*,char*,int),nm_rig_pose(const void*,const void*,float*);
extern void nm_rig_destroy(void*);
static const int fit_parents[21]={-1,0,1,2,0,4,5,0,7,8,9,10,11,10,13,14,15,10,17,18,19};
extern int nm_build_part_info(const void*,int,float*,float*,float*,int*),nm_agent_learned_walk(void*,const void*,const char*,float);
enum { ACTOR_CAP = 128, ANIMAL_CAP = 16 };
typedef struct {void *world,*build,*agents[ACTOR_CAP],*actor_build[ACTOR_CAP],*hom[ACTOR_CAP],*visual_rig[ACTOR_CAP]; void *animals[ANIMAL_CAP];int auto_hazard[ACTOR_CAP]; int missing; int original_numbers; int animated[ACTOR_CAP]; int hazard_arms[ACTOR_CAP]; int network_enabled[ACTOR_CAP]; int network_weight_count[ACTOR_CAP]; float network_weights[ACTOR_CAP][45]; int flags[ACTOR_CAP]; int tackle_targets[ACTOR_CAP]; float strength[ACTOR_CAP]; float grab_length; char error[1024]; Advisor advisor;void *skate; int frame_cache_enabled,frame_cache_count,frame_cache_ids[ACTOR_CAP]; u8 frame_cache_valid[ACTOR_CAP]; Opaque frame_cache[ACTOR_CAP]; float com_cache[ACTOR_CAP][6];} Runtime;
/* Originally made by R_4d. Cached packets are Godot COW values, never borrowed SDK memory.
 * Every potentially mutating API invalidates them, including immediate pose writes. */
static void clear_frame_cache(Runtime*r){
 for(int i=0;i<r->frame_cache_count;i++){int id=r->frame_cache_ids[i];if(r->frame_cache_valid[id]&1)get_dtor(PACKED)(&r->frame_cache[id]);r->frame_cache_valid[id]=0;}
 r->frame_cache_count=0;
}
static void cancel_target_tackles(Runtime *r,int id){for(int j=0;j<ACTOR_CAP;j++)if(j!=id&&r->agents[j]&&r->tackle_targets[j]==id&&nm_agent_tackle_state(r->agents[j])>0){nm_agent_task_relax(r->agents[j],3.0f,1.0f);r->tackle_targets[j]=-1;}}
static void clear(Runtime *r){clear_frame_cache(r);for(int i=0;i<ANIMAL_CAP;i++){if(r->animals[i])nm_animal_destroy(r->animals[i]);r->animals[i]=N;}if(r->skate&&skate_close){skate_close(r->skate);r->skate=N;}for(int i=0;i<ACTOR_CAP;i++){if(r->visual_rig[i])nm_rig_destroy(r->visual_rig[i]);r->visual_rig[i]=N;if(r->hom[i])nm_hom_destroy(r->hom[i]);r->hom[i]=N;if(r->agents[i])nm_agent_destroy(r->agents[i]);r->agents[i]=N;if(r->actor_build[i])nm_build_destroy(r->actor_build[i]);r->actor_build[i]=N;r->animated[i]=0;r->hazard_arms[i]=0;r->network_enabled[i]=0;r->network_weight_count[i]=0;r->auto_hazard[i]=0;r->tackle_targets[i]=-1;}if(r->world)nm_world_destroy(r->world);if(r->build)nm_build_destroy(r->build);r->world=r->build=N;}
static int checked(Runtime*r,int val){if(val<0){nm_last_error(r->error,sizeof(r->error));}return val;}
static void *agent(Runtime*r,int i){return i>=0&&i<ACTOR_CAP?r->agents[i]:N;}
static void *create(void *u,u8 notify){(void)u;(void)notify;Runtime*r=calloc(1,sizeof(Runtime));if(!r)return N;r->frame_cache_enabled=1;void *o=construct_object(&parent_name);if(!o){free(r);return N;}set_instance(o,&class_name,r);return o;}
static void release(void*u,void*p){(void)u;if(p){Runtime*r=p;advisor_close(&r->advisor);clear(r);free(r);}}
static void out(void *ret,int type,void*p){v_destroy(ret);from_type(type)(ret,p);}
static void oi(void *ret,int n){i64 x=n;out(ret,INT,&x);}
static void of(void *ret,float n){double d=n;out(ret,FLOAT,&d);}
static void ob(void *ret,int n){u8 x=n!=0;out(ret,BOOL,&x);}
static void os(void *ret,const char*s){Opaque t;str_new(&t,s?s:"");out(ret,STRING,&t);get_dtor(STRING)(&t);}
static void ov(void *ret,float*x){out(ret,VEC3,x);}
static int vi(const void *v){i64 n=0;if(v_type(v)==INT)to_type(INT)(&n,(void*)v);return (int)n;}
static float vf(const void *v){double n=0;if(v_type(v)==FLOAT)to_type(FLOAT)(&n,(void*)v);else if(v_type(v)==INT)n=vi(v);return (float)n;}
static int finite(float x){return __builtin_isfinite(x);}
static void vec(const void*v,float*p){float a[3]={0};if(v_type(v)==VEC3)to_type(VEC3)(a,(void*)v);p[0]=a[0];p[1]=-a[2];p[2]=a[1];}
static char *vs(const void*v){if(v_type(v)!=STRING)return N;Opaque t;to_type(STRING)(&t,(void*)v);i64 n=str_utf8(&t,N,0);char*s=N;if(n>=0&&n<4000000){s=calloc((size_t)n+1,1);if(s)str_utf8(&t,s,n);}get_dtor(STRING)(&t);return s;}
static int arrsize(void *v){Opaque ret;Err e={0};v_call(v,&size_name,N,0,&ret,&e);int n=e.error?-1:vi(&ret);v_destroy(&ret);return n;}
static void oa(void *ret,const float*f,int n){Opaque a,v,sz,rv;Err e={0};get_ctor(PACKED,0)(&a,N);from_type(PACKED)(&v,&a);get_dtor(PACKED)(&a);i64 k=n;from_type(INT)(&sz,&k);const void*args[]={&sz};v_call(&v,&resize_name,args,1,&rv,&e);v_destroy(&rv);v_destroy(&sz);if(!e.error&&arrsize(&v)==n){to_type(PACKED)(&a,&v);if(n>0)memcpy(packed_index(&a,0),f,(size_t)n*sizeof(float));out(ret,PACKED,&a);get_dtor(PACKED)(&a);}else{get_ctor(PACKED,0)(&a,N);out(ret,PACKED,&a);get_dtor(PACKED)(&a);}v_destroy(&v);}
static int input_array(const void*v,float*out,int cap){if(v_type(v)!=PACKED)return -1;int n=arrsize((void*)v);if(n<0||n>cap)return -1;Opaque a;to_type(PACKED)(&a,(void*)v);if(n>0){if(packed_index_const)memcpy(out,packed_index_const(&a,0),(size_t)n*sizeof(float));else memcpy(out,packed_index(&a,0),(size_t)n*sizeof(float));}get_dtor(PACKED)(&a);for(int i=0;i<n;i++)if(!finite(out[i]))return -1;return n;}
static int valid3(const float*p){return finite(p[0])&&finite(p[1])&&finite(p[2]);}
static char* character(void){int n=nm_own_character(N,0);if(n<1||n>4000000)return N;char*p=calloc(n,1);if(p)nm_own_character(p,n);return p;}
extern int nm_agent_is_burning(const void*),nm_agent_set_on_fire(void*,int,float);
extern void nm_set_fire_reaction(int);
extern int nm_agent_social_policy(void*,int),nm_agent_social_grip_mask(const void*);
extern int nm_agent_jumping(const void*),nm_agent_support_status(const void*,float*,int);
enum {INIT,VERSION,MISSING,ERROR,CHARACTER,SPAWN,REMOVE,STEP,FRAMES,CENTER,FALLEN,BALANCING,BOXES,RAY,IMPULSE,GRAB,MOVE,RELEASE,WALK,BCOUNT,BNAME,PCOUNT,PNAME,PDOC,MESSAGE,REACTIONS,TASK,RESTING,READY_RISE,DEAD,CONTACT,VELOCITY,POSE_TARGET,RECOVER,HAZARD,STRENGTH,SPINS,KINDS,BLAST,LOOK,ADVISOR_START,ADVISOR_STOP,ADVISOR_NAMES,ADVISOR_FRAMES,ADVISOR_PLACE,ADVISOR_EVAL,ADVISOR_RECOVER,ADVISOR_PROP,ADVISOR_PROP_REMOVE,PARAM_VALUE,SHOT,MELEE,INIT_ASSETS,ANIMATED,ANIM_POSE,ORIGINAL_NUMBERS,LOAD_WEAPONS,WEAPON_COUNT,WEAPON_NAME,WEAPON_SHOT,SEVER,IS_SEVERED,HANDOFF,REACTION_SHOT,TASK_RUNNING,ADV_SPAWN,ADV_SELECT,ADV_REMOVE,ADV_HELD,ADV_TICK,ADV_AUDIT,ADV_OBSERVE,FOLLOW_POSE,GRAB_LENGTH,TACKLE,TACKLE_STATE,PART_MOTION,FOLLOW_MASK,SET_ATTACKER,ADV_MOVE,ADV_EDITOR_VALUES,ADV_EDITOR_SET,ADV_EDITOR_CLEAR,PARAM_DEFAULT,PARAM_USED,PARAM_STRING,ADV_JOINT,ADV_JOINT_SET,ADV_JOINT_CLEAR,BALANCE_PROFILE,GTA_CONTEXT,SPAWN_BODY,BODY_DIMS,LEARNED_WALK,SET_DEAD,GUN_READY,START_FIRE,UPDATE_FIRE,IS_BURNING,FOLLOW_ARMS,REARM_IDLE,HAZARD_ARMS,WALL_REACT,STATIC_MESH,SK_READY,SK_OPEN,SK_POLL,SK_STEP,SK_MOUNT,SK_INFO,SK_CLOSE,PART_POSE,CORE_VERSION,NUMBER_SCHEMA,PROVISIONAL,NET_ENABLE,NET_LOCK,NET_HAZARD,NET_STATUS,NET_SHIELD,HOM_RESET,HOM_STEP,HOM_CLEAR,SK_NET_TICK,AUTO_HAZARD,HAZARD_STATUS,AN_COUNT,AN_NAME,AN_CREATE,AN_REMOVE,AN_FRAMES,AN_STATE,AN_SET,AN_HIT,STABLE_POSE,STABLE_STATUS,STABLE_COMBAT,STABLE_WEIGHTS,STABLE_HOLD,AN_PART_INFO,AN_MOVE,AN_UPSTREAM_TASK,AN_JSON_TASK,UPSTREAM_HUMANOID_TASK,APPENDAGE_DRIVES,STABLE_ANIMATOR,SPAWN_CHARACTER,DYNAMIC_BOX_SUPPORT,BOX_MASS_PROPS,BOX_IMPULSES,SPAWN_FITTED,RIG_POSE,RIG_VALIDATE,SPAWN_BOUND,SOFT_IDLE,BIND_ROT_SUPPORT,WEAK_BRACE_SUPPORT,NATIVE_JUMPING,STATE_CACHE,NET_LAYER_SUPPORT,NET_LAYERS,NET_LANE_WEIGHT,GRIP_MASK,NET_PROGRAM,NET_PROGRAM_SUPPORT,SOCIAL_POLICY,SOCIAL_GRIP_MASK};
static const struct {const char*name;int n;} methods[]={ {"initialize",0},{"sdk_version",0},{"missing_numbers",0},{"last_error",0},{"character_json",0},{"spawn",2},{"remove",1},{"step",0},{"part_frames",1},{"center",1},{"is_fallen",1},{"is_balancing",1},{"set_boxes",1},{"ray_pick",3},{"impulse",4},{"grab",4},{"move_grab",3},{"release",2},{"walk",4},{"behavior_count",0},{"behavior_name",1},{"parameter_count",1},{"parameter_name",2},{"parameter_doc",2},{"message",2},{"reaction_flags",2},{"task",2},{"is_resting",1},{"should_get_up",2},{"is_dead",1},{"contact",2},{"velocity",1},{"pose_target",2},{"recover",2},{"hazard",4},{"muscle_strength",2},{"box_spins",1},{"box_kinds",1},{"blast",4},{"look_at",2},{"advisor_start",1},{"advisor_stop",0},{"advisor_names",0},{"advisor_frames",0},{"advisor_place",1},{"advisor_eval",4},{"advisor_recover",0},{"advisor_prop",1},{"advisor_prop_remove",1},{"parameter_value",3},{"shot",5},{"melee",4},{"initialize_assets",4},{"animated",2},{"animation_pose",2},{"original_numbers",0},{"load_weapons",1},{"weapon_count",0},{"weapon_name",1},{"weapon_shot",6},{"sever",4},{"is_severed",2},{"handoff",2},{"reaction_shot",7},{"task_running",1},{"advisor_spawn",1},{"advisor_select",1},{"advisor_remove_actor",1},{"advisor_held",1},{"advisor_tick",1},{"advisor_audit",0},{"advisor_observe",1},{"follow_pose",3},{"grab_length",1},{"tackle",3},{"tackle_state",1},{"part_motion",1},{"follow_mask",5},{"set_attacker",3},{"advisor_move",1},{"advisor_editor_values",1},{"advisor_editor_set",3},{"advisor_editor_clear",1},{"parameter_default",2},{"parameter_used",2},{"parameter_string",3},{"advisor_joint",1},{"advisor_joint_set",3},{"advisor_joint_clear",1},{"balance_profile",3},{"gta_context",6},{"spawn_body",5},{"body_dimensions",1},{"learned_walk",3},{"set_dead",2},{"gun_ready",1},{"start_fire",2},{"update_fire",3},{"is_burning",1},{"follow_arms",3},{"rearm_idle",3},{"hazard_body",5},{"wall_react",4},{"static_mesh",1},{"skate_ready",0},{"skate_open",5},{"skate_poll",0},{"skate_step",8},{"skate_mount",2},{"skate_info",1},{"skate_close",0},{"part_pose",3},{"core_version",0},{"number_schema",0},{"numbers_provisional",0},{"network_enable",2},{"network_lock",2},{"network_hazard",3},{"network_status",1},{"network_shield_pose",2},{"hom_reset",2},{"hom_step",3},{"hom_clear",1},{"skate_net_tick",0},{"native_hazard",3},{"native_hazard_status",1},{"animal_count",0},{"animal_name",1},{"animal_spawn",4},{"animal_remove",1},{"animal_frames",1},{"animal_state",1},{"animal_set",3},{"animal_hit",5},{"stable_pose",5},{"stable_status",1},{"stable_combat",5},{"stable_weights",1},{"stable_hold",2},{"animal_part_info",2},{"animal_move",2},{"animal_upstream_task",2},{"animal_task_json",2},{"upstream_humanoid_task",3},{"appendage_drives",2},{"stable_animator",3},{"spawn_character",6},{"dynamic_box_support",0},{"box_mass_props",1},{"box_impulses",1},{"spawn_fitted",3},{"rig_pose",1},{"rig_validate",1},{"spawn_bound",7},{"soft_idle",6},{"binding_rotation_support",0},{"weak_brace_support",0},{"native_jumping",1},{"snapshot_cache",1},{"network_layers_support",0},{"network_layers",2},{"network_lane_weight",2},{"grip_mask",1},{"network_program",2},{"network_program_support",0},{"social_policy",2},{"social_grip_mask",1}};
/* Match Playroom's selected hit part and weapon force. The existing 0.9.3
 * ShotTask ABI still derives the normal from -dir; exact normals require SDK rebuild. */
static float playroom_weapon_hit(void*a,void*w,int weapon,int part,const float*p,const float*q,float hp,float override){
 char set[128]="*";float stats[7]={0};
 if(weapon<0||nm_weapon_get(weapon,N,0,set,sizeof(set),stats)<0)return -1.0f;
 float force=override>0?override:stats[0];if(!finite(force)||force<=0)return -1.0f;
 float len2=q[0]*q[0]+q[1]*q[1]+q[2]*q[2];if(!finite(len2)||len2<0.000001f)return -1.0f;float len=len2>1?len2:1;for(int i=0;i<12;i++)len=0.5f*(len+len2/len);
 float impulse[3]={q[0]*force/len,q[1]*force/len,q[2]*force/len};
 float left=hp-stats[1];if(left<0)left=0;
 if(nm_agent_apply_impulse(a,part,p,impulse)<0)return -1.0f;
 if(nm_agent_task_shot_force(a,w,set,part,p,q,left,force)<0)return -1.0f;
 return left;
}
/* Voluntary animation only. Native hazard/landing/medical layers keep their own API.
 * Adaptive PS reserves balance-critical legs and spine. Existing explicit lower
 * choreography (kick/crouch) retains its original native relative motor channel.
 * No kinematic transform writes or replacement physics agent. */
static int stable_pose(void*a,const float*f,int count,float upper,float lower,float gaze,int arms_only){
 if(!a||!finite(upper)||!finite(lower)||!finite(gaze)||upper<0||upper>1||lower<0||lower>1||gaze<0||gaze>1)return -1;
 if(upper==0&&lower==0&&gaze==0){nm_agent_psanimate_stop(a,0);nm_agent_follow(a,"lb",0);nm_agent_set_incoming_transforms(a,N,0);return 0;}
 if(count!=147||nm_agent_part_count(a)!=21)return -1;
 for(int j=0;j<count;j++)if(!finite(f[j]))return -1;
 int n=nm_agent_psanimate_joint_count(a);if(n<=0||n>128)return -1;
 float w[128]={0};for(int j=0;j<n;j++){int part=nm_agent_psanimate_joint_part(a,j);if(part>=13&&part<=20)w[j]=upper;else if(!arms_only&&part>=7&&part<=10)w[j]=upper;else if(!arms_only&&(part==11||part==12))w[j]=gaze>upper?gaze:upper;}
 float cfg[8]={1,12,1,0.12f,0.18f,4,0.25f,1};
 int rc=nm_agent_psanimate_configure(a,0,cfg,8);if(rc<0)return rc;
 rc=nm_agent_psanimate_weights(a,w,n);if(rc<0)return rc;
 rc=nm_agent_psanimate_pose(a,f,21);if(rc<0)return rc;
 nm_agent_follow(a,"ua",0);nm_agent_follow(a,"ub",0);nm_agent_follow(a,"un",0);
 if(lower>0){rc=nm_agent_set_incoming_transforms(a,f,21);if(rc<0)return rc;}else nm_agent_set_incoming_transforms(a,N,0);
 return nm_agent_follow(a,"lb",lower);
}
extern int nm_agent_psanimate_effective_weights(const void*,float*,int),nm_agent_psanimate_override_reactions(void*,int);
/* Explicit per-part masks; Developer mode shares selected balance muscles but
 * never enables native reaction override. The game must only request this while
 * supported. No legacy lower-body follow channel is active. */
static int stable_combat(void*a,const float*f,int count,const float*parts,int pc,int mode,float share){
 if(!a||count!=147||pc!=21||mode<0||mode>2||!finite(share)||share<0||share>1||nm_agent_part_count(a)!=21)return -1;
 for(int j=0;j<count;j++)if(!finite(f[j]))return -1;
 for(int j=0;j<pc;j++)if(!finite(parts[j])||parts[j]<0||parts[j]>1)return -1;
 int n=nm_agent_psanimate_joint_count(a);if(n<=0||n>128)return -1;
 float w[128]={0};for(int j=0;j<n;j++){int part=nm_agent_psanimate_joint_part(a,j);if(part>0&&part<21)w[j]=parts[part];}
 float cfg[8]={1,12,1,0.075f,0.15f,7,0.25f,share};
 int rc=nm_agent_psanimate_configure(a,mode,cfg,8);if(rc<0)return rc;
 rc=nm_agent_psanimate_override_reactions(a,0);if(rc<0)return rc;
 rc=nm_agent_psanimate_weights(a,w,n);if(rc<0)return rc;
 rc=nm_agent_psanimate_pose(a,f,21);if(rc<0)return rc;
 nm_agent_follow(a,"ua",0);nm_agent_follow(a,"ub",0);nm_agent_follow(a,"un",0);nm_agent_follow(a,"lb",0);
 nm_agent_set_incoming_transforms(a,N,0);return rc;
}
/* Player-selected physical pose. */
static int stable_hold(void*a,const float*f,int count){
 if(!a)return -1;
 if(count==0){nm_agent_psanimate_stop(a,1);nm_agent_psanimate_override_reactions(a,0);return 0;}
 if(count!=147||nm_agent_part_count(a)!=21)return -1;
 for(int j=0;j<count;j++)if(!finite(f[j]))return -1;
 int n=nm_agent_psanimate_joint_count(a);if(n<=0||n>128)return -1;
 float w[128];for(int j=0;j<n;j++)w[j]=1;
 float cfg[8]={1,24,1.1f,0.045f,0.1f,12,0.25f,0};
 int rc=nm_agent_psanimate_configure(a,2,cfg,8);if(rc<0)return rc;
 rc=nm_agent_psanimate_override_reactions(a,1);if(rc<0)return rc;
 rc=nm_agent_psanimate_weights(a,w,n);if(rc<0)return rc;
 rc=nm_agent_psanimate_pose(a,f,21);if(rc<0)return rc;
 nm_agent_follow(a,"ua",0);nm_agent_follow(a,"ub",0);nm_agent_follow(a,"un",0);nm_agent_follow(a,"lb",0);
 nm_agent_set_incoming_transforms(a,N,0);return rc;
}
/* Timeline-only muscle layer. Explicit selected joints own their outgoing
 * drives even in free physics; the solver still owns all transforms/contacts. */
static int stable_animator(void*a,const float*f,int count,const float*parts,int pc){
 if(!a)return -1;
 if(count==0&&pc==0){nm_agent_psanimate_stop(a,1);nm_agent_psanimate_override_reactions(a,0);return 0;}
 if(count!=147||pc!=21||nm_agent_part_count(a)!=21)return -1;
 for(int j=0;j<count;j++)if(!finite(f[j]))return -1;
 for(int j=0;j<pc;j++)if(!finite(parts[j])||parts[j]<0||parts[j]>1)return -1;
 int n=nm_agent_psanimate_joint_count(a);if(n<=0||n>128)return -1;
 float w[128]={0};for(int j=0;j<n;j++){int part=nm_agent_psanimate_joint_part(a,j);if(part>0&&part<21&&!nm_agent_is_severed(a,part))w[j]=parts[part];}
 float cfg[8]={1,24,1.1f,0.045f,0.1f,12,0.25f,0};
 int rc=nm_agent_psanimate_configure(a,2,cfg,8);if(rc<0)return rc;
 rc=nm_agent_psanimate_override_reactions(a,1);if(rc<0)return rc;
 rc=nm_agent_psanimate_weights(a,w,n);if(rc<0)return rc;
 rc=nm_agent_psanimate_pose(a,f,21);if(rc<0)return rc;
 nm_agent_follow(a,"ua",0);nm_agent_follow(a,"ub",0);nm_agent_follow(a,"un",0);nm_agent_follow(a,"lb",0);
 nm_agent_set_incoming_transforms(a,N,0);return rc;
}
/* Conservative read-only allowlist: unknown/new methods invalidate by default. */
static int packet_read_only(int m){switch(m){
 case VERSION:case MISSING:case ERROR:case CHARACTER:case FRAMES:case CENTER:
 case FALLEN:case BALANCING:case RAY:case BCOUNT:case BNAME:case PCOUNT:case PNAME:case PDOC:
 case RESTING:case READY_RISE:case DEAD:case CONTACT:case VELOCITY:case PARAM_VALUE:
 case ORIGINAL_NUMBERS:case WEAPON_COUNT:case WEAPON_NAME:case IS_SEVERED:case TASK_RUNNING:
 case TACKLE_STATE:case PART_MOTION:case PARAM_DEFAULT:case PARAM_USED:case PARAM_STRING:
 case BODY_DIMS:case GUN_READY:case IS_BURNING:case SK_READY:case SK_INFO:case SK_NET_TICK:
 case CORE_VERSION:case NUMBER_SCHEMA:case PROVISIONAL:case NET_STATUS:case HAZARD_STATUS:
 case AN_COUNT:case AN_NAME:case AN_FRAMES:case AN_STATE:case STABLE_STATUS:case AN_PART_INFO:
 case DYNAMIC_BOX_SUPPORT:case RIG_POSE:case RIG_VALIDATE:case BIND_ROT_SUPPORT:case WEAK_BRACE_SUPPORT:case NATIVE_JUMPING:case NET_PROGRAM_SUPPORT:case NET_LAYER_SUPPORT:case NET_LANE_WEIGHT:case GRIP_MASK:case SOCIAL_POLICY:case SOCIAL_GRIP_MASK:return 1;
 default:return 0;
}}
static void call(void*ud,void*instance,const void**args,i64 count,void*ret,Err*e){
 int m=(int)(size_t)ud;Runtime*r=instance;e->error=0;e->argument=0;e->expected=0;
 if(!r){e->error=5;return;} if(count!=methods[m].n){e->error=count<methods[m].n?4:3;e->expected=methods[m].n;return;}
 if(!packet_read_only(m))clear_frame_cache(r);
 int id=count?vi(args[0]):-1;void*a=agent(r,id);int k=count>1?vi(args[1]):-1;float p[3]={0},q[3]={0},n[3]={0};int res=-1;char buf[4096]={0};char*s;
 switch(m){
 case AUTO_HAZARD:if(a){int mode=(int)vi(args[2]);if(mode<0||mode>2)break;int want=k?1+mode:0;if(r->auto_hazard[id]==want){res=0;break;}res=nm_agent_hazard_awareness(a,want!=0,want?want-1:0);if(res>=0){r->auto_hazard[id]=want;if(want)r->network_enabled[id]=1;}}break;
 case HAZARD_STATUS:{float f[8];int n=a?nm_agent_hazard_status(a,f,8):0;oa(ret,f,n==8?8:0);return;}
 case AN_COUNT:oi(ret,nm_animal_count());return;
 case AN_NAME:if(nm_animal_name(id,buf,sizeof(buf))<0)buf[0]=0;os(ret,buf);return;
 case AN_CREATE:{int ix=id;vec(args[1],p);float yaw=vf(args[2]);int mode=vi(args[3]);for(id=0;id<ANIMAL_CAP&&r->animals[id];id++){}if(r->world&&id<ANIMAL_CAP&&valid3(p)&&finite(yaw)){r->animals[id]=mode==2?nm_animal_create_upstream(r->world,ix,p,yaw):nm_animal_create(r->world,ix,p,yaw,mode);if(r->animals[id]){oi(ret,id);return;}}oi(ret,-1);return;}
 case AN_REMOVE:if(id>=0&&id<ANIMAL_CAP&&r->animals[id]){nm_animal_destroy(r->animals[id]);r->animals[id]=N;}oi(ret,0);return;
 case AN_FRAMES:{float f[ANIMAL_PART_CAP*7];int n=(id>=0&&id<ANIMAL_CAP&&r->animals[id])?nm_animal_frames(r->animals[id],f,ANIMAL_PART_CAP*7):0;oa(ret,f,n>0&&n<=ANIMAL_PART_CAP*7&&n%7==0?n:0);return;}
 case AN_PART_INFO:{float f[4];int n=(id>=0&&id<ANIMAL_CAP&&r->animals[id])?nm_animal_part_info(r->animals[id],k,f,4):0;oa(ret,f,n==4?4:0);return;}
 case AN_MOVE:if(id>=0&&id<ANIMAL_CAP&&r->animals[id]){vec(args[1],p);if(valid3(p))res=nm_animal_move(r->animals[id],p[0],p[1]);}break;
 case AN_UPSTREAM_TASK:case AN_JSON_TASK:if(id>=0&&id<ANIMAL_CAP&&r->animals[id]){char*t=vs(args[1]);if(t){res=m==AN_UPSTREAM_TASK?nm_animal_apply_upstream_task(r->animals[id],t,buf,sizeof(buf)):nm_animal_task_json(r->animals[id],t,buf,sizeof(buf));free(t);}}if(res<0)nm_last_error(buf,sizeof(buf));os(ret,buf);return;
 case UPSTREAM_HUMANOID_TASK:{char*t=vs(args[1]);int apply=vi(args[2]);if(t){res=nm_upstream_humanoid_task(a,r->world,t,apply,buf,sizeof(buf));free(t);}if(res<0)nm_last_error(buf,sizeof(buf));else if(res>(int)sizeof(buf)){os(ret,"Task report exceeds bridge capacity; use the native API for the full report");return;}os(ret,buf);return;}
 case APPENDAGE_DRIVES:{float in[64*27],outf[64*5];AppendageJoint joints[64];AppendageDrive drives[64];int n=input_array(args[1],in,64*27);if(!a||n<0||n%27){oa(ret,outf,0);return;}int c=n/27;for(int j=0;j<c;j++){float *x=in+j*27;int valid=1;for(int z=0;z<27;z++)if(!finite(x[z]))valid=0;if(!valid||x[0]<-1||x[0]>20||x[0]!=(float)(int)x[0]){oa(ret,outf,0);return;}joints[j].parent_part=(int)x[0];memcpy(joints[j].parent_q,x+1,26*sizeof(float));}int got=nm_agent_appendage_drives(a,joints,drives,c);if(got!=c){oa(ret,outf,0);return;}for(int j=0;j<c;j++){memcpy(outf+j*5,drives[j].torque,3*sizeof(float));outf[j*5+3]=drives[j].weight;outf[j*5+4]=(float)drives[j].state;}oa(ret,outf,c*5);return;}
 case AN_STATE:if(id>=0&&id<ANIMAL_CAP&&r->animals[id])nm_animal_state(r->animals[id],buf,sizeof(buf));os(ret,buf);return;
 case AN_HIT:if(id>=0&&id<ANIMAL_CAP&&r->animals[id]){vec(args[2],p);vec(args[3],q);float d=vf(args[4]);if(k>=0&&k<ANIMAL_PART_CAP&&valid3(p)&&valid3(q)&&finite(d)&&d>=0)res=nm_animal_hit(r->animals[id],k,p,q,d);}break;
 case AN_SET:if(id>=0&&id<ANIMAL_CAP&&r->animals[id]){char*key=vs(args[1]),*val=vs(args[2]);if(key&&val)res=nm_animal_set(r->animals[id],key,val);free(key);free(val);}break;

 case HOM_RESET:{float f[500];int c=input_array(args[1],f,500);if(a&&c==500){if(r->hom[id])nm_hom_destroy(r->hom[id]);r->hom[id]=nm_hom_create(f,c);res=r->hom[id]?0:-1;}break;}
 case HOM_STEP:{float f[21],out[50];int c=input_array(args[1],f,21);int nout=a&&r->hom[id]&&c==21?nm_hom_step(r->hom[id],f,c,vf(args[2]),out,50):0;oa(ret,out,nout==50?50:0);return;}
 case HOM_CLEAR:if(a&&r->hom[id]){nm_hom_destroy(r->hom[id]);r->hom[id]=N;}res=0;break;
 case CORE_VERSION:oi(ret,nm_core_version());return;
 case NUMBER_SCHEMA:oi(ret,nm_number_schema());return;
 case PROVISIONAL:ob(ret,nm_numbers_are_provisional());return;
 case NET_ENABLE:if(a){if(r->network_enabled[id]==(k!=0)){res=0;break;}res=nm_agent_network_enable(a,k!=0);if(res>=0){r->network_enabled[id]=k!=0;if(k)nm_agent_set_reactions(a,r->flags[id]&~(64|128));else nm_agent_set_reactions(a,r->flags[id]);}}break;
 case NET_LOCK:if(a){if(k)nm_agent_psanimate_stop(a,1);res=nm_agent_network_lock(a,k!=0);}break;
 case NET_PROGRAM_SUPPORT:network_layers_available();ob(ret,network_program_api!=N);return;
 case NET_PROGRAM:network_layers_available();if(a&&network_program_api&&(s=vs(args[1]))){res=network_program_api(a,s);free(s);}break;
 case NET_LAYER_SUPPORT:ob(ret,network_layers_available());return;
 case NET_LAYERS:{float f[45];int c=input_array(args[1],f,45);if(a&&(c==0||c==35||c==45)&&network_layers_available()){res=network_layers_api(a,c?f:N,c);if(res==0){r->network_weight_count[id]=c;if(c)memcpy(r->network_weights[id],f,c*sizeof(float));}}break;}
 case NET_LANE_WEIGHT:network_layers_available();of(ret,a&&network_lane_api?network_lane_api(a,k):-1.0f);return;
 case SOCIAL_POLICY:if(a)res=nm_agent_social_policy(a,k);break;
 case SOCIAL_GRIP_MASK:oi(ret,a?nm_agent_social_grip_mask(a):-1);return;
 case GRIP_MASK:network_layers_available();oi(ret,a&&grip_mask_api?grip_mask_api(a):-1);return;
 case NET_STATUS:{float f[12];int c=a?nm_agent_network_status(a,f,12):0;oa(ret,f,c==12?12:0);return;}
 case NET_HAZARD:{float f[14];int c=input_array(args[2],f,14);if(a&&(c==0||c==14))res=nm_agent_network_hazard(a,k,c?f:N,c);break;}
 case NET_SHIELD:{float f[147];int c=input_array(args[1],f,147);if(a&&(c==0||c==147))res=nm_agent_network_shield_pose(a,c?f:N,c/7);break;}
 case SK_NET_TICK:{i64 tick=r->skate&&skate_net_tick?skate_net_tick(r->skate):-1;out(ret,INT,&tick);return;}
 case SK_READY:ob(ret,skate_load(r->error,sizeof(r->error)));return;
 case SK_OPEN:{
  r->error[0]=0;
  if(!skate_load(r->error,sizeof(r->error))){ob(ret,0);return;}
  char*root=vs(args[0]);float at[3]={0};float yaw=vf(args[4]);
  int nt=v_type(args[1])==PACKED?arrsize((void*)args[1]):-1;
  int nr=v_type(args[2])==PACKED?arrsize((void*)args[2]):-1;
  float *tri=N,*rails=N;int ok=0;
  if(r->skate){skate_close(r->skate);r->skate=N;}
  if(!root||!root[0])snprintf(r->error,sizeof(r->error),"Missing Skate asset root");
  else if(nt<=0||nt%9||nt>180000||nr<0||nr%6||nr>60000)
   snprintf(r->error,sizeof(r->error),"Skate geometry invalid or exceeds SDK limit: %d triangle floats, %d rail floats",nt,nr);
  else if(v_type(args[3])!=VEC3||!finite(yaw))snprintf(r->error,sizeof(r->error),"Invalid Skate spawn transform");
  else{
   to_type(VEC3)(at,(void*)args[3]);
   if(!valid3(at))snprintf(r->error,sizeof(r->error),"Invalid Skate spawn position");
   else{
    tri=malloc((size_t)nt*sizeof(float));rails=nr?malloc((size_t)nr*sizeof(float)):N;
    if(!tri||(nr&&!rails))snprintf(r->error,sizeof(r->error),"Out of memory allocating Skate collision geometry");
    else if(input_array(args[1],tri,nt)!=nt||input_array(args[2],rails,nr)!=nr)
     snprintf(r->error,sizeof(r->error),"Non-finite or invalid Skate collision geometry");
    else{
     r->skate=skate_open(root,tri,nt/9,rails,nr/6,at,yaw);ok=r->skate!=N;
     if(!ok)snprintf(r->error,sizeof(r->error),"Native Skate session refused %d triangles / %d rails",nt/9,nr/6);
    }
   }
  }
  free(tri);free(rails);free(root);ob(ret,ok);return;
 }
 case SK_POLL:{float f[206];int c=r->skate?skate_poll(r->skate,f,206):-1;if(c<0&&r->skate){skate_info(r->skate,2,r->error,sizeof(r->error));}if(c<0){float fail[1]={-1};oa(ret,fail,1);}else oa(ret,f,c==206?c:0);return;}
 case SK_STEP:oi(ret,r->skate?skate_step(r->skate,vf(args[0]),vi(args[1]),vi(args[2]),vi(args[3]),vi(args[4]),vi(args[5]),vi(args[6]),vi(args[7])):-1);return;
 case SK_MOUNT:{float at[3]={0};if(v_type(args[0])==VEC3)to_type(VEC3)(at,(void*)args[0]);oi(ret,r->skate&&valid3(at)?skate_mount(r->skate,at,vf(args[1])):-1);return;}
 case SK_INFO:if(r->skate)skate_info(r->skate,id,buf,sizeof(buf));os(ret,buf);return;
 case SK_CLOSE:if(r->skate){skate_close(r->skate);r->skate=N;}oi(ret,0);return;
 case INIT: clear(r);nm_set_headshot_kills(0);nm_set_surface(0,1.65f,0.04f);r->error[0]=0;r->missing=nm_unlock_own(N);s=character();if(r->missing<0||!s){free(s);ob(ret,0);return;}res=nm_init_character(s);if(res>=0)r->build=nm_build_from_character(s);free(s);if(!r->build){checked(r,-1);ob(ret,0);return;}r->world=nm_world_create();ob(ret,r->world&&checked(r,nm_world_add_floor(r->world,0,0,0,60))>=0);return;
 case INIT_ASSETS:{clear(r);nm_set_headshot_kills(0);nm_set_surface(0,1.65f,0.04f);r->error[0]=0;char *def=vs(args[0]),*tp=vs(args[1]),*exe=vs(args[2]),*numbers=vs(args[3]);r->original_numbers=exe&&exe[0]&&nm_unlock(exe)==0;free(exe);r->missing=nm_unlock_own(numbers&&numbers[0]?numbers:N);free(numbers);if(r->missing<0||!def){free(def);free(tp);ob(ret,0);return;}if(tp&&tp[0]&&checked(r,nm_load_task_params(tp))<0){free(def);free(tp);ob(ret,0);return;}free(tp);res=nm_init_character(def);if(res>=0)r->build=nm_build_from_character(def);free(def);if(!r->build){checked(r,-1);ob(ret,0);return;}r->world=nm_world_create();ob(ret,r->world&&checked(r,nm_world_add_floor(r->world,0,0,0,60))>=0);return;}
 case ORIGINAL_NUMBERS:ob(ret,r->original_numbers);return;
 case ANIMATED:if(a){if(k)nm_agent_psanimate_stop(a,1);else if(r->animated[id]){nm_agent_psanimate_stop(a,1);nm_agent_set_incoming_transforms(a,N,0);nm_agent_follow(a,"ua",0);nm_agent_follow(a,"ub",0);nm_agent_follow(a,"un",0);nm_agent_follow(a,"lb",0);nm_agent_set_mode(a,0);}r->animated[id]=k!=0;res=0;}break;
 case ANIM_POSE:{float f[128*13];int c=input_array(args[1],f,128*13);if(a&&c==nm_agent_part_count(a)*13)res=nm_agent_set_part_states(a,f,c/13);break;}
 case PART_POSE:{float f[128*13],mask[128];int c=input_array(args[1],f,128*13),n=input_array(args[2],mask,128);if(a&&c==nm_agent_part_count(a)*13&&n==c/13){res=0;for(int j=0;j<n;j++)if(mask[j]>0.5f&&!nm_agent_is_severed(a,j)){float *v=f+j*13;int rc=nm_agent_set_part_state(a,j,v,v+3,v+7,v+10);if(rc<0){res=rc;break;}}}break;}
 case HANDOFF:{float f[128*13];int c=input_array(args[1],f,128*13);if(a&&r->world&&c==nm_agent_part_count(a)*13){int valid=1;for(int j=0;j<c;j++)if(!finite(f[j]))valid=0;if(!valid)break;
  /* Release animation on the same physical actor: retain cuts, joints, rig,
     network, momentum and native contact ownership instead of rebuilding. */
  nm_agent_psanimate_stop(a,1);nm_agent_set_incoming_transforms(a,N,0);
  nm_agent_follow(a,"ua",0);nm_agent_follow(a,"ub",0);nm_agent_follow(a,"un",0);nm_agent_follow(a,"lb",0);
  res=nm_agent_set_part_states(a,f,c/13);if(res>=0){nm_agent_set_mode(a,0);r->animated[id]=0;}
 }break;}
 case WEAK_BRACE_SUPPORT:ob(ret,1);return;
 case NATIVE_JUMPING:ob(ret,a&&nm_agent_jumping(a)>0);return;
 case LOAD_WEAPONS:s=vs(args[0]);res=s?nm_weapons_load_info(s):-1;free(s);break;
 case WEAPON_COUNT:oi(ret,nm_weapon_count());return;
 case WEAPON_NAME:nm_weapon_get(id,buf,sizeof(buf),N,0,N);os(ret,buf);return;
 case WEAPON_SHOT:if(a&&r->world){int part=vi(args[2]);vec(args[3],p);vec(args[4],q);float h=vf(args[5]);if(part>=0&&part<nm_agent_part_count(a)&&valid3(p)&&valid3(q)&&h>=0&&h<=200){of(ret,playroom_weapon_hit(a,r->world,k,part,p,q,h,0.0f));return;}}of(ret,-1);return;
 case REACTION_SHOT:{/* Genuine native ShotTask, with adjustable impulse strength only. Keep next_hit and all native wound/balance messages. */
    int part=vi(args[2]);vec(args[3],p);vec(args[4],q);float health=vf(args[5]),force=vf(args[6]);
    if(!a||!r->world||part<0||part>=nm_agent_part_count(a)||!valid3(p)||!valid3(q)||!finite(health)||health<0||health>200||!finite(force)||force<=0||force>1000){of(ret,-1);return;}
    if(k>=0){of(ret,playroom_weapon_hit(a,r->world,k,part,p,q,health,force));return;}
    res=nm_agent_task_shot_force(a,r->world,"*",part,p,q,health,force);
    of(ret,checked(r,res)<0?-1.0f:health);return;}
 case TASK_RUNNING:ob(ret,a&&nm_agent_task_running(a)>0);return;
 case SEVER:if(a&&r->world&&k>0&&k<nm_agent_part_count(a)){vec(args[2],p);vec(args[3],q);if(valid3(p)&&valid3(q))res=nm_agent_sever(a,r->world,k,p,q);}break;
 case IS_SEVERED:ob(ret,a&&nm_agent_is_severed(a,k)>0);return;
 case VERSION:oi(ret,nm_version());return;case MISSING:oi(ret,r->missing);return;case ERROR:os(ret,r->error);return;
 case CHARACTER:s=character();os(ret,s);free(s);return;
 case RIG_VALIDATE:{float rest[63];int map[21];for(int j=0;j<21;j++)map[j]=j;if(input_array(args[0],rest,63)!=63){os(ret,"Invalid joint data");return;}int n=nm_rig_check(21,fit_parents,rest,map,buf,sizeof(buf));if(n<0)nm_last_error(buf,sizeof(buf));os(ret,buf);return;}
 case RIG_POSE:{float f[87];int n=a&&r->visual_rig[id]?nm_rig_pose(r->visual_rig[id],a,f):-1;if(n!=0){oa(ret,f,0);return;}for(int j=0;j<87;j++)if(!finite(f[j])){oa(ret,f,0);return;}oa(ret,f,87);return;}
 case BIND_ROT_SUPPORT:ob(ret,1);return;
 case SPAWN_BOUND:{
  if(!r->world||!r->build)break;
  vec(args[0],p);s=vs(args[1]);float sliders[8],rest[63],joints[63],edits[189],mass=vf(args[5]);int map[21];
  int count=input_array(args[3],sliders,8),nr=input_array(args[4],rest,63),ne=input_array(args[6],edits,189);
  if(!s||!valid3(p)||!finite(mass)||mass<30||mass>300||(nr!=0&&nr!=63)||(ne!=105&&ne!=189)){free(s);break;}
  for(id=0;id<ACTOR_CAP&&r->agents[id];id++){}if(id==ACTOR_CAP){free(s);break;}
  void*base=N;
  if(nr==63){for(int j=0;j<21;j++)map[j]=j;if(nm_rig_joints(21,fit_parents,rest,map,joints)>=0)base=nm_build_fit(r->build,joints);}
  else base=nm_build_named(r->build,"Average");
  if(!base){free(s);break;}
  void*b=base;
  if(strcmp(s,"Average")){
   if(!strcmp(s,"Random"))b=nm_build_random(base,vi(args[2]),0.22f,1);
   else if(!strcmp(s,"Custom")&&count==8)b=nm_build_sized(base,sliders[0],sliders[1],sliders[2],sliders[3],sliders[4],sliders[5],sliders[6],sliders[7]);
   else b=nm_build_named(base,s);
   nm_build_destroy(base);
  }else if((nr==63||mass!=77.0f)&&nm_build_set_weight(b,mass)<0){nm_build_destroy(b);free(s);break;}
  free(s);if(!b)break;
  int ok=1,stride=ne==189?9:5;for(int j=0;j<21;j++){float*e=edits+j*stride;if(nm_build_edit_part(b,j,e[0],e[1],e[2],e[3],e[4])<0||(stride==9&&nm_build_rotate_part(b,j,e[5],e[6],e[7],e[8])<0)){ok=0;break;}}
  if(!ok){nm_build_destroy(b);break;}
  a=nm_agent_create(b,p,0.0f,1.0f+id);if(!a){nm_build_destroy(b);break;}
  if(nm_agent_task_balance(a,r->world,"*",N)<0){nm_agent_destroy(a);nm_build_destroy(b);break;}
  r->actor_build[id]=b;r->agents[id]=a;r->hazard_arms[id]=0;r->auto_hazard[id]=0;r->flags[id]=0;r->strength[id]=1;r->animated[id]=0;r->tackle_targets[id]=-1;r->network_enabled[id]=nm_agent_network_enable(a,1)>=0;oi(ret,id);return;
 }
 case SPAWN_FITTED:{
  if(!r->world||!r->build)break;vec(args[0],p);float rest[63],joints[63],mass=vf(args[2]);int map[21];
  if(!valid3(p)||!finite(mass)||mass<30||mass>300||input_array(args[1],rest,63)!=63)break;
  for(int j=0;j<21;j++){map[j]=j;if(fit_parents[j]>=0){float d=0;for(int k=0;k<3;k++){float x=rest[j*3+k]-rest[fit_parents[j]*3+k];d+=x*x;}if(d<0.000001f)break;}if(j==20)res=0;}
  if(res<0)break;res=-1;
  if(nm_rig_joints(21,fit_parents,rest,map,joints)<0)break;
  for(id=0;id<ACTOR_CAP&&r->agents[id];id++){}if(id==ACTOR_CAP)break;
  void*b=nm_build_fit(r->build,joints);if(!b)break;
  if(nm_build_set_weight(b,mass)<0){nm_build_destroy(b);break;}
  a=nm_agent_create(b,p,0.0f,1.0f+id);if(!a){nm_build_destroy(b);break;}
  float frames[147],bp[3],bq[4],bind[147];
  if(nm_agent_get_part_transforms(a,frames,21)!=21||nm_build_part_frame(b,0,bp,bq)<0){nm_agent_destroy(a);nm_build_destroy(b);break;}
  for(int j=0;j<21;j++){for(int k=0;k<3;k++)bind[j*7+k]=rest[j*3+k]+frames[k]-bp[k];bind[j*7+3]=0.70710678118f;bind[j*7+4]=0;bind[j*7+5]=0;bind[j*7+6]=0.70710678118f;}
  void*vr=nm_rig_create(a,21,fit_parents,bind,map);
  if(!vr||nm_agent_task_balance(a,r->world,"*",N)<0){if(vr)nm_rig_destroy(vr);nm_agent_destroy(a);nm_build_destroy(b);break;}
  r->visual_rig[id]=vr;r->actor_build[id]=b;r->agents[id]=a;r->hazard_arms[id]=0;r->auto_hazard[id]=0;r->flags[id]=0;r->strength[id]=1;r->animated[id]=0;r->tackle_targets[id]=-1;r->network_enabled[id]=nm_agent_network_enable(a,1)>=0;oi(ret,id);return;
 }
 case SPAWN_CHARACTER:{if(!r->world||!r->build)break;vec(args[0],p);float yaw=vf(args[1]);char*def=vs(args[2]);s=vs(args[3]);if(!def||!s||!valid3(p)||!finite(yaw)){free(def);free(s);break;}for(id=0;id<ACTOR_CAP&&r->agents[id];id++){}if(id==ACTOR_CAP){free(def);free(s);break;}void*base=nm_build_from_character(def);free(def);if(!base){free(s);break;}void*b=base;float f[8];int c=input_array(args[5],f,8);if(strcmp(s,"Average")){if(!strcmp(s,"Random"))b=nm_build_random(base,vi(args[4]),0.22f,1);else if(!strcmp(s,"Custom")&&c==8){int ok=1;for(int j=0;j<8;j++)if(!finite(f[j])||f[j]<0)ok=0;b=ok?nm_build_sized(base,f[0],f[1],f[2],f[3],f[4],f[5],f[6],f[7]):N;}else b=nm_build_named(base,s);nm_build_destroy(base);}free(s);if(!b)break;a=nm_agent_create(b,p,yaw,1.0f+id);if(!a){nm_build_destroy(b);break;}if(nm_agent_task_balance(a,r->world,"*",N)<0){nm_agent_destroy(a);nm_build_destroy(b);break;}r->actor_build[id]=b;r->agents[id]=a;r->hazard_arms[id]=0;r->auto_hazard[id]=0;r->flags[id]=0;r->strength[id]=1;r->animated[id]=0;r->tackle_targets[id]=-1;r->network_enabled[id]=nm_agent_network_enable(a,1)>=0;oi(ret,id);return;}
 case SPAWN_BODY:{if(!r->world||!r->build)break;vec(args[0],p);float yaw=vf(args[1]);s=vs(args[2]);if(!s||!valid3(p)||!finite(yaw)){free(s);break;}for(id=0;id<ACTOR_CAP&&r->agents[id];id++){}if(id==ACTOR_CAP){free(s);break;}void *b=N;float f[8];int c=input_array(args[4],f,8);if(!strcmp(s,"Random"))b=nm_build_random(r->build,vi(args[3]),0.22f,1);else if(!strcmp(s,"Custom")&&c==8){int ok=1;for(int j=0;j<8;j++)if(!finite(f[j])||f[j]<0)ok=0;if(ok)b=nm_build_sized(r->build,f[0],f[1],f[2],f[3],f[4],f[5],f[6],f[7]);}else b=nm_build_named(r->build,s);free(s);if(!b)break;a=nm_agent_create(b,p,yaw,1.0f+id);if(!a){nm_build_destroy(b);break;}if(nm_agent_task_balance(a,r->world,"*",N)<0){nm_agent_destroy(a);nm_build_destroy(b);break;}r->actor_build[id]=b;r->agents[id]=a;r->hazard_arms[id]=0;r->auto_hazard[id]=0;r->flags[id]=0;r->strength[id]=1;r->animated[id]=0;r->tackle_targets[id]=-1;r->network_enabled[id]=nm_agent_network_enable(a,1)>=0;oi(ret,id);return;}
 case BODY_DIMS:{float f[21*3];void*b=a?(r->actor_build[id]?r->actor_build[id]:r->build):N;int c=0;if(b)for(int j=0;j<21;j++){if(nm_build_part_info(b,j,f+j*3,f+j*3+1,f+j*3+2,N)<0)break;c+=3;}oa(ret,f,c);return;}
 case LEARNED_WALK:if(a&&r->world){s=vs(args[1]);float cycle=vf(args[2]);if(s&&finite(cycle)&&cycle>0)res=nm_agent_learned_walk(a,r->world,s[0]?s:N,cycle);free(s);}break;
 case SPAWN:if(!r->world||!r->build)break;vec(args[0],p);if(!valid3(p)||!finite(vf(args[1])))break;for(id=0;id<ACTOR_CAP&&r->agents[id];id++) {}if(id==ACTOR_CAP)break;a=nm_agent_create(r->build,p,vf(args[1]),1.0f+id);if(!a)break;r->agents[id]=a;r->hazard_arms[id]=0;r->auto_hazard[id]=0;r->flags[id]=0;r->strength[id]=1.0f;r->tackle_targets[id]=-1;if(nm_agent_task_balance(a,r->world,"*",N)<0){nm_agent_destroy(a);r->agents[id]=N;break;}r->network_enabled[id]=nm_agent_network_enable(a,1)>=0;oi(ret,id);return;
 case REMOVE:if(a){if(r->visual_rig[id])nm_rig_destroy(r->visual_rig[id]);r->visual_rig[id]=N;if(r->hom[id])nm_hom_destroy(r->hom[id]);r->hom[id]=N;cancel_target_tackles(r,id);nm_agent_destroy(a);r->tackle_targets[id]=-1;r->agents[id]=N;r->animated[id]=0;r->hazard_arms[id]=0;r->network_enabled[id]=0;r->network_weight_count[id]=0;r->auto_hazard[id]=0;if(r->actor_build[id])nm_build_destroy(r->actor_build[id]);r->actor_build[id]=N;}return;
 case STEP:{void*list[ACTOR_CAP];int c=0;for(int j=0;j<ACTOR_CAP;j++)if(r->agents[j]&&!r->animated[j])list[c++]=r->agents[j];res=!r->world?-1:c?nm_world_step_agents(r->world,list,c,1.0f/60.0f,c>=3?2:1):0;if(res>=0)for(int i=0;i<ANIMAL_CAP;i++)if(r->animals[i]){int rc=nm_animal_step(r->animals[i],r->world,1.0f/60.0f);if(rc<0){res=rc;break;}}break;}
 case STATE_CACHE:r->frame_cache_enabled=id!=0;oi(ret,0);return;
 case FRAMES:{if(a&&r->frame_cache_enabled&&(r->frame_cache_valid[id]&1)){out(ret,PACKED,&r->frame_cache[id]);return;}
 float f[128*7];int c=a?nm_agent_part_count(a):0;if(c<=0||c>128||nm_agent_get_part_transforms(a,f,c)!=c)c=0;for(int j=0;j<c*7;j++)if(!finite(f[j])){c=0;break;}oa(ret,f,c*7);
 if(a&&c>0&&r->frame_cache_enabled){to_type(PACKED)(&r->frame_cache[id],ret);if(!r->frame_cache_valid[id])r->frame_cache_ids[r->frame_cache_count++]=id;r->frame_cache_valid[id]|=1;}return;}
 case CENTER:case VELOCITY:
 if(a){
  if(r->frame_cache_enabled&&(r->frame_cache_valid[id]&2)){memcpy(p,r->com_cache[id],3*sizeof(float));memcpy(q,r->com_cache[id]+3,3*sizeof(float));}
  else {nm_agent_get_com(a,p,q);if(r->frame_cache_enabled){memcpy(r->com_cache[id],p,3*sizeof(float));memcpy(r->com_cache[id]+3,q,3*sizeof(float));if(!r->frame_cache_valid[id])r->frame_cache_ids[r->frame_cache_count++]=id;r->frame_cache_valid[id]|=2;}}
 }
 {float *x=m==CENTER?p:q;float v[]={x[0],x[2],-x[1]};ov(ret,v);}return;
 case FALLEN:ob(ret,a&&nm_agent_has_fallen(a)>0);return;case BALANCING:ob(ret,a&&nm_agent_is_balancing(a)>0);return;
 case STATIC_MESH:{float f[512*36*3];u32 ix[512*36];int c=input_array(args[0],f,512*36*3);if(c<0||c%9)break;int occupied=0;for(int j=0;j<ACTOR_CAP;j++)if(r->agents[j])occupied=1;for(int i=0;i<ANIMAL_CAP;i++)if(r->animals[i])occupied=1;if(occupied)break;void*w=nm_world_create();if(!w)break;res=nm_world_add_floor(w,0,0,0,60);for(int j=0;j<c/3;j++)ix[j]=(u32)j;if(res>=0&&c)res=nm_world_add_mesh(w,f,c/3,ix,c/9,N);if(res>=0){if(r->world)nm_world_destroy(r->world);r->world=w;}else nm_world_destroy(w);break;}
 case DYNAMIC_BOX_SUPPORT:ob(ret,mass_api());return;
 case BOX_MASS_PROPS:{float f[64*7];int c=input_array(args[0],f,64*7);if(r->world&&mass_api()&&c>=0&&c%7==0)res=mass_props_api(r->world,f,c/7);break;}
 case BOX_IMPULSES:{float sum[64*6]={0},f[64*6];int c=id;if(!r->world||!mass_api()||c<0||c>64){oa(ret,sum,0);return;}for(int j=0;j<ACTOR_CAP;j++)if(r->agents[j]&&!r->animated[j]&&agent_impulse_api(r->agents[j],r->world,f,c)==c){for(int i=0;i<c*6;i++)if(finite(f[i]))sum[i]+=f[i];}for(int j=0;j<ANIMAL_CAP;j++)if(r->animals[j]&&animal_impulse_api(r->animals[j],r->world,f,c)==c){for(int i=0;i<c*6;i++)if(finite(f[i]))sum[i]+=f[i];}oa(ret,sum,c*6);return;}
 case BOXES:{float data[13*64];int c=input_array(args[0],data,13*64);if(r->world&&c>=0&&c%13==0)res=nm_world_set_boxes(r->world,data,c/13);break;}
 case RAY:{float f[4];vec(args[1],p);vec(args[2],q);int part=a&&valid3(p)&&valid3(q)?nm_agent_raycast(a,p,q,n,N):-1;f[0]=part;f[1]=n[0];f[2]=n[2];f[3]=-n[1];oa(ret,f,part>=0?4:0);return;}
 case IMPULSE:if(a){vec(args[2],p);vec(args[3],q);if(valid3(p)&&valid3(q)&&k>=0&&k<nm_agent_part_count(a))res=nm_agent_apply_impulse(a,k,p,q);}break;
 case GRAB:if(a){vec(args[2],p);vec(args[3],q);if(valid3(p)&&valid3(q))res=nm_agent_leash(a,k,p,q,r->grab_length>0?r->grab_length:0.045f);}break;
 case MOVE:if(a){vec(args[2],p);if(valid3(p))res=nm_agent_leash(a,k,N,p,r->grab_length>0?r->grab_length:0.045f);}break;
 case RELEASE:if(a)res=nm_agent_unleash(a,k);break;
 case WALK:if(a){float x=vf(args[1]),y=vf(args[2]),yaw=vf(args[3]);if(finite(x)&&finite(y)&&finite(yaw))res=nm_agent_set_stick(a,x*x+y*y>0.01f,x,y,yaw);}break;
 case BCOUNT:oi(ret,nm_message_count());return;
 case BNAME:nm_message_name(id,buf,sizeof(buf));os(ret,buf);return;
 case PCOUNT:oi(ret,nm_message_param_count(id));return;
 case PNAME:nm_message_param_name(id,k,buf,sizeof(buf));os(ret,buf);return;
 case PDOC:nm_message_param_doc(id,k,buf,sizeof(buf));os(ret,buf);return;
 case MESSAGE:if(a&&r->world&&(s=vs(args[1]))){res=nm_msg_send_text(a,r->world,s);free(s);}break;
 case REACTIONS:if(a){r->flags[id]=k&511;res=nm_agent_set_reactions(a,r->flags[id] & (r->network_enabled[id]?~(64|128):511));}break;
 case RESTING:ob(ret,a&&r->world&&nm_agent_is_resting(a,r->world)>0);return;
 case READY_RISE:ob(ret,a&&nm_agent_should_get_up(a,vf(args[1]))>0);return;
 case SET_DEAD:if(a)res=nm_agent_set_dead(a,k!=0);break;
 case START_FIRE:if(a&&r->world){float h=vf(args[1]);if(finite(h)&&h>=0&&h<=200){nm_set_fire_reaction(1);res=nm_agent_task_on_fire(a,r->world,h);}}break;
 case UPDATE_FIRE:if(a){float h=vf(args[2]);if(finite(h)&&h>=0&&h<=200)res=nm_agent_set_on_fire(a,k!=0,h);}break;
 case IS_BURNING:ob(ret,a&&nm_agent_is_burning(a)>0);return;
 case GUN_READY:oi(ret,a?nm_agent_gun_ready(a):0);return;
 case DEAD:ob(ret,a&&nm_agent_is_dead(a)>0);return;
 case CONTACT:ob(ret,a&&k>=0&&k<nm_agent_part_count(a)&&nm_agent_get_part_contact(a,k)>0);return;

 case POSE_TARGET:{float f[128*7];int c=input_array(args[1],f,128*7);if(a&&c>=0&&c%7==0&&(c==0||c/7==nm_agent_part_count(a)))res=nm_agent_set_incoming_transforms(a,c?f:N,c/7);break;}
 case RECOVER:if(a&&r->world){float h=vf(args[1]);if(h==0.0f)res=nm_agent_muscle_rise(a,r->world,0,0.0f);else if(h>=0.1f&&h<=2.0f)res=nm_agent_muscle_rise(a,r->world,1,h);}break;
 case HAZARD:if(a&&r->world){vec(args[1],p);vec(args[2],q);if(valid3(p)&&valid3(q))res=nm_agent_thrown_at(a,r->world,p,q,1,vi(args[3])!=0);}break;
 case STRENGTH:if(a){r->strength[id]=vf(args[1]);res=nm_agent_set_strength(a,r->strength[id]);}break;
 case SPINS:{float f[64*3];int c=input_array(args[0],f,64*3);if(r->world&&c>=0&&c%3==0)res=nm_world_set_box_spins(r->world,f,c/3);break;}
 case KINDS:{float f[64];int v[64];int c=input_array(args[0],f,64);if(r->world&&c>=0){for(int j=0;j<c;j++)v[j]=(int)f[j];res=nm_world_set_box_kinds(r->world,v,c);}break;}
 case BLAST:if(a&&r->world){vec(args[1],p);if(valid3(p))res=nm_agent_task_explosion(a,r->world,p,vf(args[2]),vf(args[3]));}break;
 case LOOK:if(a&&r->world){vec(args[1],p);float v[3]={0};res=nm_agent_thrown_at(a,r->world,p,v,1,0);}break;
 case ADVISOR_START:s=vs(args[0]);res=s?advisor_start_diagnostic(&r->advisor,s,r->error,sizeof(r->error)):0;free(s);ob(ret,res);return;
 case ADVISOR_STOP:advisor_close(&r->advisor);return;
 case ADVISOR_NAMES:advisor_names(&r->advisor,buf,sizeof(buf));os(ret,buf);return;
 case ADVISOR_FRAMES:{float f[128*8];int c=advisor_frames(&r->advisor,f);oa(ret,f,c*8);return;}
 case ADVISOR_PLACE:{float f[128*13];int c=input_array(args[0],f,128*13);res=c>0&&c%13==0?advisor_place(&r->advisor,f,c/13):0;break;}
 case ADVISOR_EVAL:{float h[3],v[3],f[16]={0};/* advisor uses Y-up, convert back from vec() */vec(args[0],p);vec(args[1],q);h[0]=p[0];h[1]=p[2];h[2]=-p[1];v[0]=q[0];v[1]=q[2];v[2]=-q[1];int c=advisor_eval(&r->advisor,h,v,vi(args[2]),vi(args[3]),f);oa(ret,f,c);return;}
 case ADV_SPAWN:vec(args[0],p);oi(ret,r->advisor.scene&&valid3(p)?r->advisor.spawn(r->advisor.scene,(AdvV){p[0],p[2],-p[1]}):-1);return;
 case ADV_SELECT:ob(ret,r->advisor.scene&&r->advisor.select(r->advisor.scene,id));return;
 case ADV_REMOVE:ob(ret,r->advisor.scene&&r->advisor.remove_actor(r->advisor.scene,id));return;
 case ADV_HELD:if(r->advisor.scene)r->advisor.held(r->advisor.scene,id!=0);return;
 case ADV_TICK:if(r->advisor.scene){int ticks=id<1?1:id>12?12:id;res=1;for(int j=0;j<ticks;j++)if(!r->advisor.step(r->advisor.scene,1.0f/120.0f)){res=0;break;}}ob(ret,res>0);return;
 case ADV_AUDIT:{float f[16]={0};int ok=r->advisor.scene&&r->advisor.audit(r->advisor.scene,f);if(ok)f[7]=(float)((unsigned)f[7]|r->advisor.safety(r->advisor.scene));oa(ret,f,ok?16:0);return;}
 case ADV_MOVE:vec(args[0],p);if(r->advisor.scene&&valid3(p))res=r->advisor.move(r->advisor.scene,p[0],p[2],-p[1]);break;
 case ADV_JOINT:{float f[10]={0};int ok=r->advisor.scene&&r->advisor.joint&&id>=0&&id<128&&r->advisor.joint(r->advisor.scene,id,f);oa(ret,f,ok?10:0);return;}
 case ADV_JOINT_SET:{float f[10],v=vf(args[2]);ob(ret,r->advisor.scene&&r->advisor.joint&&r->advisor.joint_set&&id>=0&&id<128&&k>=0&&k<10&&finite(v)&&r->advisor.joint(r->advisor.scene,id,f)&&r->advisor.joint_set(r->advisor.scene,id,k,v));return;}
 case ADV_JOINT_CLEAR:{float f[10];ob(ret,r->advisor.scene&&r->advisor.joint&&r->advisor.joint_clear&&id>=0&&id<128&&r->advisor.joint(r->advisor.scene,id,f)&&r->advisor.joint_clear(r->advisor.scene,id));return;}
 case ADV_EDITOR_VALUES:{float f[512]={0};int c=r->advisor.scene&&r->advisor.editor_values&&id>=2&&id<=59?r->advisor.editor_values(r->advisor.scene,id,f,512):0;oa(ret,f,c>0&&c<=512?c:0);return;}
 case ADV_EDITOR_SET:{float f[512],value=vf(args[2]);int c=r->advisor.scene&&r->advisor.editor_values&&r->advisor.editor_set&&id>=2&&id<=59?r->advisor.editor_values(r->advisor.scene,id,f,512):0;ob(ret,c>0&&c<=512&&k>=0&&k<c&&finite(value)&&r->advisor.editor_set(r->advisor.scene,id,k,value));return;}
 case ADV_EDITOR_CLEAR:ob(ret,r->advisor.scene&&r->advisor.editor_clear&&id>=2&&id<=59&&r->advisor.editor_clear(r->advisor.scene,id));return;
 case ADV_OBSERVE:vec(args[0],p);if(r->advisor.scene&&valid3(p))res=r->advisor.observe(r->advisor.scene,(AdvV){p[0],p[2],-p[1]},0.35f);break;
 case REARM_IDLE:{float f[128*13];int c=input_array(args[1],f,128*13);float yaw=vf(args[2]);if(a&&r->build&&r->world&&finite(yaw)&&c==nm_agent_part_count(a)*13){int intact=1;for(int j=1;j<c/13;j++)if(nm_agent_is_severed(a,j))intact=0;if(intact&&!nm_agent_is_dead(a)){void*b=nm_agent_create(r->actor_build[id]?r->actor_build[id]:r->build,N,yaw,1.0f+id);if(b){res=nm_agent_set_part_states(b,f,c/13);if(res>=0){nm_agent_set_reactions(b,r->flags[id] & (r->network_enabled[id]?~(64|128):511));if(r->network_enabled[id])nm_agent_network_enable(b,1);if(r->network_weight_count[id]&&network_layers_available())network_layers_api(b,r->network_weights[id],r->network_weight_count[id]);if(r->strength[id]>0)nm_agent_set_strength(b,r->strength[id]);res=nm_agent_task_balance(b,r->world,"*",N);}if(res>=0){cancel_target_tackles(r,id);nm_agent_destroy(a);r->agents[id]=b;r->animated[id]=0;r->auto_hazard[id]=0;r->hazard_arms[id]=0;r->tackle_targets[id]=-1;}else nm_agent_destroy(b);}}}break;}
 case FOLLOW_POSE:{if(a&&r->hazard_arms[id]){nm_agent_follow(a,"ul",0);nm_agent_follow(a,"ur",0);nm_agent_follow(a,"us",0);r->hazard_arms[id]=0;}float f[128*7];int c=input_array(args[1],f,128*7);float weight=vf(args[2]);if(a&&weight>=0&&weight<=1){nm_agent_follow(a,"ua",0);if(weight==0){nm_agent_follow(a,"ub",0);nm_agent_follow(a,"lb",0);nm_agent_set_incoming_transforms(a,N,0);res=0;}else if(c==nm_agent_part_count(a)*7){res=nm_agent_set_incoming_transforms(a,f,c/7);if(res>=0)res=nm_agent_follow(a,"ub",weight);}}break;}
 case GRAB_LENGTH:{float v=vf(args[0]);if(v>=0.015f&&v<=2.0f){r->grab_length=v;res=0;}break;}
 case TACKLE:if(a&&r->world&&agent(r,k)&&id!=k){res=nm_agent_task_tackle(a,r->world,agent(r,k),0,vi(args[2]));if(res>=0)r->tackle_targets[id]=k;}break;
 case PART_MOTION:{float f[128*6];int c=a?nm_agent_part_count(a):0;if(c<0||c>128)c=0;for(int j=0;j<c;j++){if(nm_agent_get_part_velocity(a,j,f+j*6,f+j*6+3)<0)memset(f+j*6,0,6*sizeof(float));}oa(ret,f,c*6);return;}
 case WALL_REACT:{/* Extended native wall protection: SDK's physical justbrace contact, not BraceForImpact. */
  if(!a||!r->world)break;
  int hands=vi(args[2]);float gain=vf(args[3]);
  if(hands==0){res=nm_msg_send_text(a,r->world,"grab start=false");break;}
  float f[9];int c=input_array(args[1],f,9);if(c!=9||hands<1||hands>3||!finite(gain)||gain<0||gain>1)break;
  /* Input points and normals are world-space SDK coordinates. Repeated updates retain the same active native Grab controller. */
  snprintf(buf,sizeof(buf),"grab start=true justbrace=true linegrab=false surfaceGrab=false instanceIndex=-1 useLeft=%s useRight=%s dontLetGo=false pos1=%.5f,%.5f,%.5f pos2=%.5f,%.5f,%.5f normalR=%.5f,%.5f,%.5f normalL=%.5f,%.5f,%.5f armStiffness=%.3f bodyStiffness=%.3f reachDistance=0.56 grabDist=0.68 grabHoldMaxTimer=0.8 pullUpStrengthLeft=0 pullUpStrengthRight=0",hands&1?"true":"false",hands&2?"true":"false",(double)f[0],(double)f[1],(double)f[2],(double)f[3],(double)f[4],(double)f[5],(double)f[6],(double)f[7],(double)f[8],(double)f[6],(double)f[7],(double)f[8],(double)(5.0f+4.0f*gain),(double)(4.0f+2.0f*gain));
  res=nm_msg_send_text(a,r->world,buf);break;
 }
 case HAZARD_ARMS:{/* Coordinated protection: independent arm and spine masks, never legs or head. */
  float l=vf(args[2]),rgt=vf(args[3]),sp=vf(args[4]);if(a&&finite(l)&&finite(rgt)&&finite(sp)&&l>=0&&l<=1&&rgt>=0&&rgt<=1&&sp>=0&&sp<=1){
   if(l==0&&rgt==0&&sp==0){if(r->hazard_arms[id]){nm_agent_follow(a,"ul",0);nm_agent_follow(a,"ur",0);nm_agent_follow(a,"us",0);r->hazard_arms[id]=0;}res=0;}
   else {float f[128*7];int c=input_array(args[1],f,128*7);if(c==nm_agent_part_count(a)*7){int valid=1;for(int j=0;j<c;j++)if(!finite(f[j]))valid=0;if(valid){res=nm_agent_set_incoming_transforms(a,f,c/7);if(res>=0){int x=nm_agent_follow(a,"ul",l),y=nm_agent_follow(a,"ur",rgt),z=nm_agent_follow(a,"us",sp);r->hazard_arms[id]=1;res=x<0?x:y<0?y:z;}}}}
  }break;}
 case SOFT_IDLE:{
  float f[147];int count=input_array(args[1],f,147);
  float upper=vf(args[2]),legs=vf(args[3]),tone=vf(args[4]),damping=vf(args[5]);
  if(!a)break;
  if(count==0){res=nm_agent_psanimate_stop(a,0);break;}
  if(count!=147||r->animated[id]||r->hazard_arms[id]||nm_agent_is_dead(a)||!nm_agent_is_balancing(a)||nm_agent_has_fallen(a))break;
  if(!finite(upper)||!finite(legs)||!finite(tone)||!finite(damping)||upper<0||upper>1||legs<0||legs>0.25f||tone<0||tone>1||damping<0.4f||damping>1.3f)break;
  int n=nm_agent_psanimate_joint_count(a);if(n<=0||n>128)break;
  float weights[128]={0};for(int j=0;j<n;j++){int part=nm_agent_psanimate_joint_part(a,j);if(part>=1&&part<=6)weights[j]=legs*4;else if(part>=7&&part<=20)weights[j]=upper;}
  float cfg[8]={1,3.5f+tone*8.5f,damping,0.23f,0.16f,3.2f,0.18f,1};
  res=nm_agent_psanimate_configure(a,3,cfg,8);if(res<0)break;
  res=nm_agent_psanimate_override_reactions(a,0);if(res<0)break;
  res=nm_agent_psanimate_weights(a,weights,n);if(res<0)break;
  res=nm_agent_psanimate_pose(a,f,21);if(res<0)break;
  nm_agent_follow(a,"ua",0);nm_agent_follow(a,"ub",0);nm_agent_follow(a,"un",0);nm_agent_follow(a,"lb",0);nm_agent_set_incoming_transforms(a,N,0);break;
 }
 case STABLE_POSE:{float f[147];int c=input_array(args[1],f,147);if(a&&!r->animated[id]&&!r->hazard_arms[id])res=stable_pose(a,f,c,vf(args[2]),vf(args[3]),vf(args[4]),0);break;}
 case STABLE_HOLD:{float f[147];int c=input_array(args[1],f,147);if(a&&(c==0||(!r->animated[id]&&!r->hazard_arms[id])))res=stable_hold(a,f,c);break;}
 case STABLE_COMBAT:{float f[147],w[21];int c=input_array(args[1],f,147),n=input_array(args[2],w,21);if(a&&!r->animated[id]&&!r->hazard_arms[id]&&nm_agent_is_balancing(a))res=stable_combat(a,f,c,w,n,vi(args[3]),vf(args[4]));break;}
 case STABLE_ANIMATOR:{float f[147],w[21];int c=input_array(args[1],f,147),n=input_array(args[2],w,21);if(a&&((c==0&&n==0)||(!r->animated[id]&&!r->hazard_arms[id]&&!nm_agent_is_dead(a))))res=stable_animator(a,f,c,w,n);break;}
 case STABLE_WEIGHTS:{float w[128]={0},parts[21]={0};int n=a?nm_agent_psanimate_joint_count(a):0;if(n<=0||n>128||nm_agent_psanimate_effective_weights(a,w,n)!=n){oa(ret,parts,0);return;}for(int j=0;j<n;j++){int part=nm_agent_psanimate_joint_part(a,j);if(part>0&&part<21)parts[part]=w[j];}oa(ret,parts,21);return;}
 case STABLE_STATUS:{float f[8];int n=a?nm_agent_psanimate_status(a,f,8):0;oa(ret,f,n==8?8:0);return;}
 case FOLLOW_ARMS:{float f[147];int c=input_array(args[1],f,147);if(a&&!r->animated[id]&&!r->hazard_arms[id])res=stable_pose(a,f,c,vf(args[2]),0,0,1);break;}
 case FOLLOW_MASK:{if(a)nm_agent_psanimate_stop(a,0);if(a&&r->hazard_arms[id]){nm_agent_follow(a,"ul",0);nm_agent_follow(a,"ur",0);nm_agent_follow(a,"us",0);r->hazard_arms[id]=0;}float f[128*7];int c=input_array(args[1],f,128*7);float u=vf(args[2]),l=vf(args[3]),g=vf(args[4]);if(a&&u>=0&&u<=1&&l>=0&&l<=1&&g>=0&&g<=1){nm_agent_follow(a,"ua",0);if(u==0&&l==0&&g==0){nm_agent_follow(a,"ub",0);nm_agent_follow(a,"lb",0);nm_agent_follow(a,"un",0);nm_agent_set_incoming_transforms(a,N,0);res=0;}else if(c==nm_agent_part_count(a)*7){res=nm_agent_set_incoming_transforms(a,f,c/7);if(res>=0){int ru=nm_agent_follow(a,"ub",u),rl=nm_agent_follow(a,"lb",l),rg=nm_agent_follow(a,"un",g);res=ru<0?ru:rl<0?rl:rg;}}}break;}
 case SET_ATTACKER:{float f[12];int c=input_array(args[1],f,12);if(a&&(c==0||c==12))res=nm_agent_set_attacker(a,c?f:N,vi(args[2]));break;}
 case TACKLE_STATE:oi(ret,a?nm_agent_tackle_state(a):0);return;
 case ADVISOR_RECOVER:res=advisor_recover(&r->advisor);break;
 case ADVISOR_PROP:{float f[15];int c=input_array(args[0],f,15);res=c==15?advisor_prop(&r->advisor,f):0;break;}
 case ADVISOR_PROP_REMOVE:res=advisor_prop_remove(&r->advisor,id);break;
 case PARAM_DEFAULT:{float f[4]={0};int c=nm_message_param_default(id,k,f);oa(ret,f,c>0&&c<=4?c:0);return;}
 case PARAM_USED:oi(ret,nm_message_param_used(id,k));return;
 case PARAM_STRING:{char*m=vs(args[1]),*key=vs(args[2]);int c=a&&m&&key?nm_agent_get_param_string(a,m,key,buf,sizeof(buf)):-1;free(m);free(key);os(ret,c>=0?buf:"");return;}
 case PARAM_VALUE:{float f[4]={0};char*m=vs(args[1]);char*key=vs(args[2]);int c=a&&m&&key?nm_agent_get_param(a,m,key,f):0;free(m);free(key);oa(ret,f,c>0&&c<=4?c:0);return;}
 case SHOT:if(a&&r->world&&k>=0&&k<nm_agent_part_count(a)){vec(args[2],p);vec(args[3],q);float f=vf(args[4]);if(valid3(p)&&valid3(q)&&f>0&&f<=1000)res=nm_agent_task_shot_force(a,r->world,"*",k,p,q,100.0f,f);}break;
 case MELEE:if(a&&r->world){vec(args[1],p);vec(args[2],q);vec(args[3],n);if(valid3(p)&&valid3(q)&&valid3(n))res=nm_agent_task_melee_hit(a,r->world,p,q,n,0);}break;
 case BALANCE_PROFILE:if(a&&r->world){vec(args[1],p);if(valid3(p)){nm_agent_muscle_rise(a,r->world,0,0);res=nm_agent_task_balance(a,r->world,"*",vi(args[2])?p:N);}}break;
 case GTA_CONTEXT:if(a&&r->world&&(s=vs(args[1]))){void*w=r->world;vec(args[2],p);vec(args[3],q);int ix=vi(args[4]);float val=vf(args[5]);if(valid3(p)&&valid3(q)&&finite(val)){
    if(!strcmp(s,"flinch standard"))res=nm_agent_task_flinch(a,w,"*",p);
    else if(!strcmp(s,"flinch melee"))res=nm_agent_task_flinch(a,w,"MELEE",p);
    else if(!strcmp(s,"flinch passive"))res=nm_agent_task_flinch(a,w,"MELEE_PASIVE",p);
    else if(!strcmp(s,"balance targeted"))res=nm_agent_task_balance(a,w,"*",p);
    else if(!strcmp(s,"balance aggressive"))res=nm_agent_task_balance(a,w,"AGGRESSIVE",p);
    else if(!strcmp(s,"balance weak"))res=nm_agent_task_balance(a,w,"WEAK",p);
    else if(!strcmp(s,"balance melee"))res=nm_agent_task_balance(a,w,"MELEE",p);
    else if(!strcmp(s,"tase")&&val>=0&&val<=15)res=nm_agent_tase(a,w,val);
    else if(!strcmp(s,"car door")&&ix>=0&&ix<64)res=nm_agent_task_car_door(a,w,ix,p);
    else if(!strcmp(s,"near miss")){nm_agent_set_dive(a,0);res=nm_agent_near_miss(a,w,p,q);}
    else if(!strcmp(s,"dive")){float support[8]={0};if(!nm_agent_is_balancing(a)&&nm_agent_support_status(a,support,8)>=8&&support[0]>0.5f)nm_msg_send_text(a,w,"bodyBalance start=true");res=nm_agent_jump(a,1,q);}
    else if(!strcmp(s,"sit"))res=nm_agent_task_sit(a,w,q,p);
    else if(!strcmp(s,"script")&&val>0&&val<=10)res=nm_agent_task_script(a,(int)(val*1000));
 }free(s);}break;
 case TASK:if(a&&r->world&&(s=vs(args[1]))){void*w=r->world;if(!strcmp(s,"balance")){nm_agent_muscle_rise(a,w,0,0);res=nm_msg_send_text(a,w,"bodyBalance start=true");}else if(!strcmp(s,"restore balance")){if(!nm_agent_is_dead(a)){nm_agent_task_stop(a);res=nm_agent_task_balance(a,w,"*",N);}}else if(!strcmp(s,"relax"))res=nm_agent_task_relax(a,0.2f,1);else if(!strcmp(s,"brace"))res=nm_agent_task_brace(a,w,"*");else if(!strcmp(s,"brace weak"))res=nm_agent_task_brace(a,w,"WEAK");else if(!strcmp(s,"catch"))res=nm_agent_task_catch_fall(a,"*");else if(!strcmp(s,"highfall")||!strcmp(s,"freefall"))res=nm_agent_task_high_fall(a,w,"*",0);else if(!strcmp(s,"highfall weak"))res=nm_agent_task_high_fall(a,w,"WEAK",0);else if(!strcmp(s,"fall"))res=nm_agent_task_fall_down(a,w,-1);else if(!strcmp(s,"roll"))res=nm_agent_task_roll_up_relax(a,w,5,1,800);else if(!strcmp(s,"rise"))res=nm_agent_muscle_rise(a,w,1,0.5f);else if(!strcmp(s,"jump")){float d[]={0,1,0};res=nm_agent_jump(a,0,d);}else if(!strcmp(s,"stop"))res=nm_agent_task_stop(a);else if(!strcmp(s,"fire"))res=nm_agent_task_on_fire(a,w,1.0f);else if(!strcmp(s,"jump roll"))res=nm_agent_task_jump_roll(a,w);else if(!strcmp(s,"pose"))res=nm_agent_task_pose(a,w,0.6f,1.2f);else if(!strcmp(s,"swim"))res=nm_agent_set_water(a,w,0.85f);else if(!strcmp(s,"dry"))res=nm_agent_set_water(a,w,__builtin_nanf(""));free(s);}break;
 }
 oi(ret,checked(r,res));
}
static void init(void*u,int level){(void)u;if(level!=2)return;sname_new(&class_name,"DeliriumRuntime");sname_new(&parent_name,"RefCounted");sname_new(&empty_name,"");str_new(&empty_string,"");sname_new(&resize_name,"resize");sname_new(&size_name,"size");Class c={0};c.is_exposed=1;c.create=create;c.release=release;reg_class(library,&class_name,&parent_name,&c);for(int i=0;i<(int)(sizeof(methods)/sizeof(methods[0]));i++){Opaque name;sname_new(&name,methods[i].name);Prop ret={NIL,&empty_name,&empty_name,0,&empty_string,131078};Method m={0};m.name=&name;m.userdata=(void*)(size_t)i;m.call=call;m.flags=17;m.has_ret=1;m.ret=&ret;reg_method(library,&class_name,&m);get_dtor(SNAME)(&name);}}
static void deinit(void*u,int level){(void)u;if(level!=2)return;unreg_class(library,&class_name);get_dtor(SNAME)(&class_name);get_dtor(SNAME)(&parent_name);get_dtor(SNAME)(&empty_name);get_dtor(SNAME)(&resize_name);get_dtor(SNAME)(&size_name);get_dtor(STRING)(&empty_string);}
#define GET(dst,name) do{dst=(__typeof__(dst))get(name);if(!dst)return 0;}while(0)
__attribute__((visibility("default"))) u8 delirium_studio_init(GetProc get,void*lib,Init*i){library=lib;GET(from_type,"get_variant_from_type_constructor");GET(to_type,"get_variant_to_type_constructor");GET(get_ctor,"variant_get_ptr_constructor");GET(get_dtor,"variant_get_ptr_destructor");GET(v_destroy,"variant_destroy");GET(v_nil,"variant_new_nil");GET(v_type,"variant_get_type");GET(sname_new,"string_name_new_with_utf8_chars");GET(str_new,"string_new_with_utf8_chars");GET(str_utf8,"string_to_utf8_chars");GET(v_call,"variant_call");GET(packed_index,"packed_float32_array_operator_index");packed_index_const=(__typeof__(packed_index_const))get("packed_float32_array_operator_index_const");GET(reg_class,"classdb_register_extension_class4");GET(reg_method,"classdb_register_extension_class_method");GET(unreg_class,"classdb_unregister_extension_class");GET(construct_object,"classdb_construct_object");GET(set_instance,"object_set_instance");GET(object_destroy,"object_destroy");i->level=2;i->userdata=N;i->initialize=init;i->deinitialize=deinit;return 1;}
