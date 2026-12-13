import sys, lupa.lua54 as L
l = L.LuaRuntime()
l.globals().arg_path = sys.argv[2]
l.execute(open(sys.argv[1]).read())
