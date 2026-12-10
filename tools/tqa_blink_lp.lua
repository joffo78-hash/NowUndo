-- 10 dec. : Action Quantize : pads qui clignotent tant que l action est en attente. Usage : python3 tools/luarun.py tools/tqa_blink_lp.lua NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/t9dec.lua virtuallaunchpad_main.lua (lupa)
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 0 end, defer = function() end, atexit = function() end,
  ShowConsoleMsg = function() end, file_exists = function() return false end, EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
local S = VL.S
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function tick() CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
local MX = "NowUndo_Macros/"
EXT[MX .. "set"] = "M\t1\t16711680\tREV\trev\t0\t0\t0\nM\t2\t255\tPITCH\tpitch next\t0\t0\t0\nM\t3\t255\tREC\trec\t0\t0\t0\nL\t1\t1\tn\nL\t2\t2\tn\nL\t3\t3\tn\nP\t1\tRushes"
VL.set_page(4); for k = 1, 8 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
VL.select_looper(1)
local d1, d2, d3 = VL.macro_cell_def(1), VL.macro_cell_def(2), VL.macro_cell_def(3)
S.loopers[1].qa = 0; for k = 1, 3 do tick() end
ck(d1.state() ~= "armed" and d2.state() ~= "armed", "rien en attente : pas de clignotement")
S.loopers[1].qa = 1; for k = 1, 3 do tick() end
ck(d1.state() == "armed", "reverse en attente : le pad rev clignote (" .. tostring(d1.state()) .. ")")
ck(d2.state() ~= "armed" and d3.state() ~= "armed", "... mais pas pitch ni rec")
S.loopers[1].qa = 2; for k = 1, 3 do tick() end
ck(d2.state() == "armed" and d1.state() ~= "armed", "pitch en attente : le pad pitch clignote")
S.loopers[1].qa = 0; for k = 1, 3 do tick() end
ck(d2.state() ~= "armed", "action executee : retour normal")
GM[100] = 1; GM[1000 + 2] = 2; GM[1000 + 46] = 96000; GM[127100] = 5
for k = 1, 5 do CLOCK = CLOCK + 0.2; VL.tick(CLOCK) end
ck(S.loopers[1].qa == 5, "le Launchpad lit le masque en attente depuis gmem 127100+i (" .. tostring(S.loopers[1].qa) .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
