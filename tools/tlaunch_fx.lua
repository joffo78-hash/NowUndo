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
local k, id, sl = "looper", 2, 1
S.fx_present[k][id][sl] = true; S.fx[k][id][sl] = false
S.launch = true; S.armed = {}
ck(VL.toggle_fx(k, id, sl) ~= nil and S.fx[k][id][sl] == false, "Launch : effet NON active")
ck(#S.armed == 1 and VL.fx_cur(k, id, sl) == true, "1 operation armee, valeur retenue = actif")
VL.toggle_fx(k, id, sl); ck(#S.armed == 0 and VL.fx_cur(k, id, sl) == false, "re-appui : l'armement est retire")
VL.set_fx_launch(k, id, sl, true); VL.set_fx_launch(k, id, 2, true) -- slot 2 absent : rien
ck(#S.armed == 1, "slot vide : rien arme")
VL.fire()
for i = 1, 5 do VL.fire_pump(CLOCK + i) end
ck(S.fx[k][id][sl] == true and S.launch == false, "GO : l'effet est actif, Launch quitte")
VL.toggle_fx(k, id, sl); ck(S.fx[k][id][sl] == false, "hors Launch : bascule direct")
S.launch = true; S.armed = {}; VL.set_fx_launch(k, id, sl, true); S.launch = false; S.armed = {}
ck(S.fx[k][id][sl] == false, "annulation : rien applique")
print(fails == 0 and "TOUT OK" or "ECHECS " .. fails)
