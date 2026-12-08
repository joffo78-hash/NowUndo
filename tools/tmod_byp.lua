-- 9 dec. : un Bypass (dernier touche dans REAPER) ne vole pas la cible de mlfo ; un miroir du Launchpad ne fait pas de modulation.
-- python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open('tools/tmod_byp.lua').read())"
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local LT = { 1, 0, 75 }                     -- piste 1, effet 0 (looper), parametre 75 (In)
local CFG, clock = {}, 10
local TR = { name = "L1" }
reaper = setmetatable({
  time_precise = function() return clock end,
  GetLastTouchedFX = function() return true, LT[1], LT[2], LT[3] end,
  GetTrack = function() return TR end, CountTracks = function() return 1 end, GetTrackGUID = function() return "{T}" end,
  TrackFX_GetFXGUID = function(_, fx) return "{F" .. fx .. "}" end, TrackFX_GetCount = function() return 2 end,
  TrackFX_GetFXName = function(_, fx) return true, fx == 0 and "JS: aNowUndo_V3.6" or "Container" end,
  TrackFX_GetNamedConfigParm = function(_, fx, k) return false, "" end,
  TrackFX_SetNamedConfigParm = function(_, fx, k, v) CFG[fx .. k] = v; if k == "last_touched" then LT = { 1, fx, tonumber(v) } end return true end,
  TrackFX_GetParamFromIdent = function(_, fx, id) if id == ":bypass" then return fx == 0 and 80 or 3 end return -1 end,
  TrackFX_GetParamName = function(_, fx, p) return true, p == 75 and "In (% de la boucle)" or (((fx == 0 and p == 80) or (fx == 1 and p == 3)) and "Bypass" or "x") end,
  GetExtState = function() return "" end, GetProjExtState = function() return 1, "" end,
  GetMasterTrack = function() return TR end,
}, { __index = function() return function() return nil end end })
local M = dofile("NowUndo/Scripts/V3.21/nowundo_mod.lua")
M.poll_touched()
local tr, fx, p = M.last_touched(); ck(fx == 0 and p == 75, "1) In touche : cible = In (param 75) -> " .. tostring(p))
clock = 11; LT = { 1, 1, 3 }                -- Dripsody bascule le container (FX 1) : son Bypass devient le dernier touche
M.poll_touched(); M.restore_touched()
tr, fx, p = M.last_touched(); ck(fx == 0 and p == 75, "2) Bypass du container touche ensuite : la cible reste In -> fx " .. tostring(fx) .. " p " .. tostring(p))
ck(LT[2] == 0 and LT[3] == 75, "   dernier touche de REAPER remis sur In")
clock = 12; LT = { 1, 1, 5 }                -- l'utilisateur touche un VRAI reglage du container
M.poll_touched(); tr, fx, p = M.last_touched(); ck(fx == 1 and p == 5, "3) vrai reglage touche : il devient la cible")
-- miroir : VL.tick ne touche pas a la modulation
local src = io.open("NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua"):read("*a")
local a = src:find("function VL.tick(t)", 1, true)
local body = src:sub(a, src:find("\nend\n", a, true))
ck(body:find("local MOD = (not VL.mirror_mode) and VL.MOD or nil", 1, true) and not body:find("VL.MOD.", 1, true) and body:find("if MOD then VL.mod_tick(t) end", 1, true),
   "4) VL.tick : modulation seulement hors miroir")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
