/* Optional stable ABI: keep the library loaded for the lifetime of asynchronous workers. */
static void *skate_lib;
static int (*skate_abi)(void);
static void *(*skate_open)(const char*,const float*,int,const float*,int,const float*,float);
static int (*skate_poll)(void*,float*,int),(*skate_step)(void*,float,int,int,int,int,int,int,int),(*skate_mount)(void*,const float*,float),(*skate_info)(void*,int,char*,int);
static void (*skate_close)(void*);
static i64 (*skate_net_tick)(const void*);
static int skate_load(char *error,size_t cap){
 if(skate_lib)return 1;
 void *lib=dlopen("libdelirium_skate.so",2);
 if(!lib){snprintf(error,cap,"Skate native library not installed. Build skate_native first.");return 0;}
 #define SK_LOAD(n) do{n=(__typeof__(n))dlsym(lib,#n);if(!n){snprintf(error,cap,"Missing Skate ABI: %s",#n);dlclose(lib);return 0;}}while(0)
 SK_LOAD(skate_abi);SK_LOAD(skate_open);SK_LOAD(skate_poll);SK_LOAD(skate_step);SK_LOAD(skate_mount);SK_LOAD(skate_info);SK_LOAD(skate_close);
 #undef SK_LOAD
 if(skate_abi()!=1){snprintf(error,cap,"Incompatible Skate bridge ABI");dlclose(lib);return 0;}
 skate_net_tick=(__typeof__(skate_net_tick))dlsym(lib,"skate_net_tick");
 skate_lib=lib;return 1;
}
