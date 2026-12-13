-- 9 dec. : mode mside cote Launchpad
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
-- 9 dec. : mode mside cote Launchpad (VL.mod_cmd) avec un module de modulation simule
local calls = {}
local cur = { key = "A|1|0", val = 0.5 }
VL.MOD = { load = function() return { 1 } end, touch_probe = function() return cur.key, cur.val end,
  side_pick = function(src, tk, own, base) calls[#calls + 1] = "pick:" .. src .. ":" .. tostring(base.key) .. ":" .. cur.key; if cur.key == base.key then return nil, "rien" end return { id = "E1", name = "x" } end,
  describe = function() return "d" end, readback = function() return "rb" end, side_last = function() return nil, "x" end }
VL.select_looper(3)
VL.mod_cmd("mod_sidemode_tog")
ck(VL._sm and VL._sm.src == "l3" and EXT["nowundo_vl/mside_armed"] == "l3", "arme : source = looper selectionne (l3)")
VL.select_looper(5); cur.key = "B|2|4"
VL.mod_cmd("mod_sidemode_tog")
ck(VL._sm == nil and EXT["nowundo_vl/mside_armed"] == "", "2e appui : sorti")
ck(calls[1] == "pick:l3:A|1|0:B|2|4", "validation avec la source gardee a l'armement (" .. tostring(calls[1]) .. ")")
ck(EXT["nowundo_vl/mod_sel"] == "E1", "modulation posee retenue comme selection")
ck(EXT["nowundo_vl/fighter_page"] == "10", "la page Modulation du Twister s ouvre (" .. tostring(EXT["nowundo_vl/fighter_page"]) .. ")")
VL.mod_cmd("mod_sidemode_off")
ck(#calls == 1, "off sans arme : rien")
VL.mod_cmd("mod_sidemode_on"); VL.mod_cmd("mod_sidemode_on")
ck(VL._sm ~= nil, "on x2 : toujours une seule armee")
VL.mod_cmd("mod_sidemode_off"); ck(VL._sm == nil, "off : sort")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
