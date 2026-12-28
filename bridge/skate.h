/* Optional stable ABI: keep the library loaded for the lifetime of asynchronous workers. */
static void *skate_lib;
static int (*ptr_skate_abi)(void);
static void *(*ptr_skate_open)(const char*,const float*,int,const float*,int,const float*,float);
static int (*ptr_skate_poll)(void*,float*,int),(*ptr_skate_step)(void*,float,int,int,int,int,int,int,int),(*ptr_skate_mount)(void*,const float*,float),(*ptr_skate_info)(void*,int,char*,int);
static void (*ptr_skate_close)(void*);
static i64 (*ptr_skate_net_tick)(const void*);
#ifdef __EMSCRIPTEN__
extern int web_skate_abi(void) __asm__("skate_abi");
extern void *web_skate_open(const char*,const float*,int,const float*,int,const float*,float) __asm__("skate_open");
extern int web_skate_poll(void*,float*,int) __asm__("skate_poll");
extern int web_skate_step(void*,float,int,int,int,int,int,int,int) __asm__("skate_step");
extern int web_skate_mount(void*,const float*,float) __asm__("skate_mount");
extern int web_skate_info(void*,int,char*,int) __asm__("skate_info");
extern void web_skate_close(void*) __asm__("skate_close");
extern i64 web_skate_net_tick(const void*) __asm__("skate_net_tick");
#endif
static int skate_load(char *error,size_t cap){
 if(skate_lib)return 1;
#ifdef __EMSCRIPTEN__
 ptr_skate_abi=web_skate_abi;ptr_skate_open=web_skate_open;ptr_skate_poll=web_skate_poll;ptr_skate_step=web_skate_step;ptr_skate_mount=web_skate_mount;ptr_skate_info=web_skate_info;ptr_skate_close=web_skate_close;ptr_skate_net_tick=web_skate_net_tick;
 if(ptr_skate_abi()!=1){snprintf(error,cap,"Incompatible Skate bridge ABI");return 0;}
 skate_lib=(void*)1;return 1;
#else
 void *lib=dlopen("libdelirium_skate.so",2);
 if(!lib){snprintf(error,cap,"Skate native library not installed. Build skate_native first.");return 0;}
 #define SK_LOAD(n) do{n=(__typeof__(n))dlsym(lib,#n + 4);if(!n){snprintf(error,cap,"Missing Skate ABI: %s",#n);dlclose(lib);return 0;}}while(0)
 SK_LOAD(ptr_skate_abi);SK_LOAD(ptr_skate_open);SK_LOAD(ptr_skate_poll);SK_LOAD(ptr_skate_step);SK_LOAD(ptr_skate_mount);SK_LOAD(ptr_skate_info);SK_LOAD(ptr_skate_close);
 #undef SK_LOAD
 if(ptr_skate_abi()!=1){snprintf(error,cap,"Incompatible Skate bridge ABI");dlclose(lib);return 0;}
 ptr_skate_net_tick=(__typeof__(ptr_skate_net_tick))dlsym(lib,"skate_net_tick");
 skate_lib=lib;return 1;
#endif
}

#define skate_abi ptr_skate_abi
#define skate_open ptr_skate_open
#define skate_poll ptr_skate_poll
#define skate_step ptr_skate_step
#define skate_mount ptr_skate_mount
#define skate_info ptr_skate_info
#define skate_close ptr_skate_close
#define skate_net_tick ptr_skate_net_tick
