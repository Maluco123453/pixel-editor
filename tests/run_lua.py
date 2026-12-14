import ctypes, sys, os
lib = ctypes.CDLL("liblua5.4.so.0")
lib.luaL_newstate.restype = ctypes.c_void_p
lib.luaL_openlibs.argtypes = [ctypes.c_void_p]
lib.luaL_loadfilex.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_char_p]
lib.lua_pcallk.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p]
lib.lua_tolstring.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p]
lib.lua_tolstring.restype = ctypes.c_char_p
L = lib.luaL_newstate(); lib.luaL_openlibs(L)
path = sys.argv[1].encode()
rc = lib.luaL_loadfilex(L, path, None)
if rc == 0:
    rc = lib.lua_pcallk(L, 0, 0, 0, None, None)
if rc != 0:
    print("LUA ERROR:", lib.lua_tolstring(L, -1, None).decode()); sys.stdout.flush(); sys.exit(1)
sys.stdout.flush()
