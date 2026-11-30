-- 30 nov. : rush "instru n" (Launchpad : commande instru_n / instru_next / instru_prev ; piste 25, slot n de son container, les autres bypasses).
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tinstr.lua').read())"
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
local TR = {}
for i = 1, 30 do TR[i] = { idx = i, I_RECARM = 0, I_RECMON = 0 } end
TR[2].I_RECARM = 1
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/tmp" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function() end, atexit = function() end, ShowConsoleMsg = function() end, file_exists = function() return false end,
  EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
reaper.CountTracks = function() return #TR end
reaper.GetTrack = function(_, i) return TR[i + 1] end
reaper.GetMediaTrackInfo_Value = function(t, k) return t[k] or 0 end
reaper.SetMediaTrackInfo_Value = function(t, k, v) t[k] = v end
-- piste 25 : effet 0 = EQ, effet 1 = container de 4 instruments (adresse du slot i = 0x2000000 + i*3 + 2)
ENA = { [0x2000000 + 1 * 3 + 2] = true }
reaper.TrackFX_GetCount = function(t) return t.idx == 25 and 2 or 0 end
reaper.TrackFX_GetNamedConfigParm = function(t, c, k) if t.idx == 25 and c == 1 and k == "container_count" then return true, "4" end return false, "" end
reaper.TrackFX_GetEnabled = function(t, a) return ENA[a] == true end
reaper.TrackFX_SetEnabled = function(t, a, v) ENA[a] = v end
local function act() local r = {} for i = 1, 4 do if ENA[0x2000000 + i * 3 + 2] then r[#r + 1] = i end end return table.concat(r, ",") end
local fails, n = 0, 0
local function ok(nm, c, d) n = n + 1; if not c then fails = fails + 1 end; print(c and "OK  " or "FAIL", nm, d or "") end
local function q(s) EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. s .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; VL.ext_cmd_poll(); CLOCK = CLOCK + 0.1 end
q("instru_3"); ok("instru 3 : slot 3 seul", act() == "3", act())
ok("container actif, piste 25 armee en monitoring", ENA[1] == true and TR[25].I_RECARM == 1 and TR[25].I_RECMON == 1)
q("instru_next"); ok("next -> 4", act() == "4", act())
q("instru_next"); ok("next depuis le dernier -> 1", act() == "1", act())
q("instru_prev"); ok("prev depuis 1 -> 4", act() == "4", act())
q("instru_9"); ok("instru 9 (4 slots) : rien ne change", act() == "4", act())
ok("piste d'entree toujours armee", TR[2].I_RECARM == 1)
q("instru_multi"); ok("instru multi : tous actifs, canal 4", act() == "1,2,3,4" and GM[130996] == 4, act() .. " ch " .. tostring(GM[130996]))
q("instru_2"); ok("multi, instru 2 : tous actifs, canal 2", act() == "1,2,3,4" and GM[130996] == 2, tostring(GM[130996]))
q("instru_next"); ok("multi, next -> canal 3", GM[130996] == 3, tostring(GM[130996]))
q("instru_solo"); ok("instru solo : slot 3 seul, canal libre", act() == "3" and GM[130996] == 0, act() .. " ch " .. tostring(GM[130996]))
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
