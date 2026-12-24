/* Win64 loader adapter for the optional libraries; no substitute solver. */
typedef __SIZE_TYPE__ size_t;
extern void *LoadLibraryA(const char *), *GetProcAddress(void *,const char *);
extern int FreeLibrary(void *);
extern int strcmp(const char*,const char*);
void *dlopen(const char *name,int mode){(void)mode;
    if(!strcmp(name,"libdelirium_skate.so"))return LoadLibraryA("delirium_skate.dll");
    if(!strcmp(name,"libph_euphoria_runtime.so"))return LoadLibraryA("ph_euphoria_runtime.dll");
    return LoadLibraryA(name);
}
void *dlsym(void *lib,const char *name){return GetProcAddress(lib,name);}
int dlclose(void *lib){return FreeLibrary(lib)?0:-1;}
char *dlerror(void){return "Optional Windows native module unavailable";}
/* Standard snprintf semantics using the Windows UCRT implementation. */
extern int __stdio_common_vsprintf(unsigned long long,char*,size_t,const char*,void*,__builtin_va_list);
int snprintf(char *out,size_t n,const char *format,...){__builtin_va_list a;__builtin_va_start(a,format);int r=__stdio_common_vsprintf(2,out,n,format,0,a);__builtin_va_end(a);return r;}
int _fltused=0x9875;
