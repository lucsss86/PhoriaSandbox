# Linux graphical test helper only, not needed for game runtime.
import ctypes as c, sys
x=c.CDLL('libX11.so.6'); t=c.CDLL('libXtst.so.6')
x.XOpenDisplay.restype=c.c_void_p
x.XStringToKeysym.argtypes=[c.c_char_p];x.XStringToKeysym.restype=c.c_ulong
x.XKeysymToKeycode.argtypes=[c.c_void_p,c.c_ulong];x.XKeysymToKeycode.restype=c.c_uint
x.XSetInputFocus.argtypes=[c.c_void_p,c.c_ulong,c.c_int,c.c_ulong]
x.XSync.argtypes=[c.c_void_p,c.c_int];x.XCloseDisplay.argtypes=[c.c_void_p]
t.XTestFakeKeyEvent.argtypes=[c.c_void_p,c.c_uint,c.c_int,c.c_ulong]
d=x.XOpenDisplay(None)
assert d
x.XSetInputFocus(d,int(sys.argv[1]),1,0)
key=x.XKeysymToKeycode(d,x.XStringToKeysym(sys.argv[2].encode()))
assert key
t.XTestFakeKeyEvent(d,key,int(sys.argv[3]),0);x.XSync(d,0);x.XCloseDisplay(d)
