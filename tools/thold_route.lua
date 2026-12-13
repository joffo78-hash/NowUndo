-- 10 dec. (45) : looper tenu + appui sur une entree = routage. Usage : python3 tools/luarun.py tools/thold_route.lua NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua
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
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function tick() CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
local MX = "NowUndo_Macros/"
EXT[MX .. "set"] = "M\t1\t255\tL3\tl3\t0\t0\t0\nM\t2\t255\tL5\tl5\t0\t0\t0\nM\t3\t255\tENT2\tin2\t0\t0\t0\nL\t1\t1\nL\t2\t2\nL\t3\t3\nP\t1\tRushes"; EXT[MX .. "rev"] = "1"
S.top_in = false
VL.set_page(4); VL.set_layer("rp1")
for k = 1, 5 do tick() end
local function r(a, b) return S.routing.in_l[a][b] end
local was2, was3 = r(2, 1), r(3, 1)
-- 1. tenir L1 (pad l3 de la page = looper 3) puis appuyer sur in2 (case 1,3)
VL.on_pad_pressed(1, 1, CLOCK); tick()          -- pad l3 tenu
VL.on_pad_pressed(1, 3, CLOCK + 0.1); tick()   -- in2
VL.on_pad_released(1, 3, CLOCK + 0.15); tick()
ck(r(2, 3) == true, "l3 tenu + in2 : IN2 -> L3 affecte")
VL.on_pad_pressed(1, 3, CLOCK + 0.3); tick(); VL.on_pad_released(1, 3, CLOCK + 0.35); tick()
ck(r(2, 3) == false, "2e appui : desaffecte (bascule comme la page 2)")
VL.on_pad_released(1, 1, CLOCK + 0.5); tick()
ck(S.group_of[3] == nil or S.group_of[3] == 0, "pas de groupe cree")
-- 2. rien de tenu : in2 = selection d'entree, aucun routage
local b = r(2, 3)
VL.on_pad_pressed(1, 3, CLOCK + 1); tick(); VL.on_pad_released(1, 3, CLOCK + 1.05); tick()
ck(r(2, 3) == b and VL.sel_kind == "in", "rien tenu : in2 selectionne, routage inchange")
print(fails == 0 and "TOUT OK" or ("ECHECS " .. fails))
