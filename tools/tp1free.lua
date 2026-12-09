-- 9 dec. (soir) : PAGE 1 PERSONNALISABLE : pads perso (rush existant / rush ecrit), mode, allumage, long / double, retrait, restauration.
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
local function mtx() return EXT["NowUndo_Scn/mtx"] or "" end
local function mcr() return EXT["NowUndo_Scn/mcr"] or "" end
EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes"; EXT[MX .. "rev"] = "1"
VL.set_page(1); VL.select_looper(1)
for k = 1, 8 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
local sent = {}
local ob = VL.backend.send
VL.backend.send = function(i, a, v) sent[#sent + 1] = i .. ":" .. a; return ob(i, a, v) end

EXT["NowUndo_Macros/set"] = "M\t7\t255\tMONRUSH\tl2 rec\t0\t0\t0\nL\t9\t7\tt\nP\t1\tLaunchpad 1"; EXT["NowUndo_Macros/rev"] = "11"
VL.popt_set(9, "long", "l1 rev")
CLOCK = CLOCK + 5; for k = 1, 4 do VL.tick(CLOCK) end
ck(VL.p1o.lay["2,1"] == 9, "pad pilote par la page Launchpad 1 (case 9)")
VL.p1o_swap("2,1", "8,3")
local e = VL.p1o.by["8,3"]
ck(e and e.k == "m" and e.v == "7" and e.mode == "t", "rush de la page Launchpad 1 echange avec un pad d'usine : arrive en 8,3 avec son mode")
ck(VL.p1o.by["2,1"] and VL.p1o.by["2,1"].k == "f" and VL.p1o.by["2,1"].v == "8,3", "le pad d'usine 8,3 est maintenant en 2,1")
ck(VL.p1o_lay()["2,1"] == nil, "la case a quitte la page Launchpad 1")
ck((VL.popt_get(2000 + 7 * 8 + 3) or {}).long == "l1 rev", "appui long suit le rush")
CLOCK = CLOCK + 1; VL.tick(CLOCK)
ck(VL.pad_label(1, 8, 3) == "MONRUSH", "libelle du rush en 8,3 : " .. tostring(VL.pad_label(1, 8, 3)))
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
