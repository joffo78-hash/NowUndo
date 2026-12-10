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

local function send(n) EXT["NowUndo_VLcmd/q"] = string.format("%s\t%.3f\n", n, CLOCK); for i = 1, 6 do tick() end end
local fired = 0
local ofire = VL.fire
VL.fire = function(...) fired = fired + 1; return ofire(...) end
ck(not S.launch, "depart : Launch OFF")
send("lnch_go"); ck(S.launch == true and fired == 0, "lnch_go hors Launch -> entre en Launch (comme le pad)")
send("lnch_go"); ck(not S.launch and fired == 1, "lnch_go en Launch -> GO (execute, quitte Launch)")
send("lnch_on"); ck(S.launch == true, "lnch_on -> Launch ON")
send("lnch_on"); ck(S.launch == true and fired == 1, "lnch_on (deja ON) -> reste ON, rien execute")
send("lnch_fire"); ck(not S.launch and fired == 2, "lnch_fire en Launch -> GO")
send("lnch_fire"); ck(not S.launch and fired == 2, "lnch_fire hors Launch -> rien")
send("lnch_on"); send("lnch_off"); ck(not S.launch and fired == 2, "lnch_off -> annule sans executer")
ck(EXT["nowundo_vl/launch"] == "" or EXT["nowundo_vl/launch"] == nil, "ExtState launch vide hors Launch")
send("lnch_on"); ck(EXT["nowundo_vl/launch"] == "1" or not VL._lp_owner, "ExtState launch = 1 en Launch (si proprietaire)")
send("lnch_off")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
