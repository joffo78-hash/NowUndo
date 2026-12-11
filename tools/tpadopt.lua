-- 9 dec. (soir) : options par pad de rush (page 4) : allumage par regle (led), appui long, double appui.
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
-- une macro posee sur les cases 1 (normal) et 2 (gate) de la page de rushes a
EXT[MX .. "set"] = "M\t1\t16711680\tREC\trec\t0\t0\t0\nM\t2\t255\tGATE\trev\t0\t0\t1\nL\t1\t1\tn\nL\t2\t2\tg\nP\t1\tRushes"
EXT[MX .. "rev"] = "1"
VL.set_page(4); for k = 1, 8 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
local function cell_state(r, c) return VL.cell_state and VL.cell_state(r, c) end
ck(VL.macro_at(1) ~= nil, "macro posee sur la case 1")
-- 1) allumage par regle
VL.popt_set(1, "led", "rec")
S.loopers[1].rec = false; VL.select_looper(1)
local d = VL.macro_cell_def(1)
ck(d.state() == "idle", "led=rec, looper sans REC : pad eteint (" .. tostring(d.state()) .. ")")
S.loopers[1].rec = true
ck(d.state() == "on", "led=rec, looper en REC : pad allume (" .. tostring(d.state()) .. ")")
VL.popt_set(1, "led", "recdub"); VL.rec_dub = false
ck(d.state() == "idle", "led=recdub : eteint (mode off)")
VL.rec_dub = true; ck(d.state() == "on", "led=recdub : allume (mode on)")
VL.popt_set(1, "led", ""); ck(d.state() == "on", "sans regle : comportement d'avant (allume)")
-- 2) persistance : relecture depuis l'ExtState
VL.popt_set(1, "led", "auto"); VL.popt_set(1, "long", "rec off, overdub"); VL.popt_set(1, "double", "clear")
VL.popt.raw = nil; VL.popt.by = {}
local o = VL.popt_get(1)
ck(o and o.led == "auto" and o.long == "rec off, overdub" and o.double == "clear", "options relues depuis l'ExtState persistant")
-- 3) appui long : le pad lance son rush a l'appui PUIS le rush long apres 1 s
EXT["NowUndo_Scn/mcr"] = ""; EXT["NowUndo_Scn/mtx"] = ""
VL.on_pad_pressed(1, 1, CLOCK); VL.tick(CLOCK)
ck((EXT["NowUndo_Scn/mcr"] or "") ~= "", "appui : le rush du pad part tout de suite")
ck(mtx() == "", "appui : rien de long encore")
for k = 1, 40 do CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
ck(mtx():find("rec off, overdub", 1, true) ~= nil, "maintien 1 s : le rush long part (" .. mtx():gsub("\t.*", "") .. ")")
VL.on_pad_released(1, 1, CLOCK); VL.tick(CLOCK)
-- 4) double appui : le rush double part au 2e appui
EXT["NowUndo_Scn/mtx"] = ""; CLOCK = CLOCK + 1
VL.on_pad_pressed(1, 1, CLOCK); CLOCK = CLOCK + 0.05; VL.tick(CLOCK); VL.on_pad_released(1, 1, CLOCK); CLOCK = CLOCK + 0.1; VL.tick(CLOCK)
VL.on_pad_pressed(1, 1, CLOCK); VL.tick(CLOCK); VL.on_pad_released(1, 1, CLOCK); VL.tick(CLOCK)
ck(mtx():find("clear", 1, true) ~= nil, "double appui : le rush double part (" .. mtx():gsub("\t.*", "") .. ")")
-- 5) pad GATE : jamais de long / double meme configures, et le relachement passe toujours
VL.popt_set(2, "long", "clear"); VL.popt_set(2, "double", "clear")
EXT["NowUndo_Scn/mcr"] = ""; EXT["NowUndo_Scn/mtx"] = ""
VL.on_pad_pressed(1, 2, CLOCK); VL.tick(CLOCK)
for k = 1, 50 do CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
VL.on_pad_released(1, 2, CLOCK); VL.tick(CLOCK)
ck(mtx() == "", "GATE tenu 1,6 s : pas de long")
ck((EXT["NowUndo_Scn/mcr"] or ""):find("\toff\t", 1, true) ~= nil, "GATE : le relachement part bien (OFF)")
-- 6) un pad SANS option : aucun long / double (appui tenu = rien de plus)
EXT["NowUndo_Scn/mtx"] = ""; VL.popt_set(1, "long", ""); VL.popt_set(1, "double", "")
VL.on_pad_pressed(1, 1, CLOCK); for k = 1, 50 do CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end; VL.on_pad_released(1, 1, CLOCK); VL.tick(CLOCK)
ck(mtx() == "", "pad sans option : rien de plus a 1 s")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
