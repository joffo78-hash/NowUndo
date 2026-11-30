-- 30 nov. (soir) : une piste par instrument : taps NU_MidiTap poses / numerotes par le Launchpad, instru n = gmem 130996.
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
-- pistes 25 (arpegiateur + synthe), 26 (synthe), 27 (sans instrument), 28 (synthe avec un tap deja pose), 41 (synthe hors plage)
FXL = { [25] = { "JS: BlueARP", "VST3i: OB-Xd" }, [26] = { "VSTi: PG-8X" }, [27] = { "VST: ReaEQ" }, [28] = { "JS: Dripsody MIDI Tap", "VSTi: DX7" }, [41] = { "VSTi: Dexed" } }
INSTF = { [25] = 1, [26] = 0, [28] = 1, [41] = 0 }   -- index de l'instrument dans la chaine
PAR = {}
TR[41] = { idx = 41, I_RECARM = 0, I_RECMON = 0 }
reaper.GetTrackName = function(t) return true, "piste " .. t.idx end
reaper.TrackFX_GetCount = function(t) return FXL[t.idx] and #FXL[t.idx] or 0 end
reaper.TrackFX_GetFXName = function(t, fx) local l = FXL[t.idx]; return true, l and l[fx + 1] or "" end
reaper.TrackFX_GetInstrument = function(t) local l = FXL[t.idx]; if not l then return -1 end
  for i, nm in ipairs(l) do if nm:find("VSTi") or nm:find("VST3i") then return i - 1 end end return -1 end
reaper.TrackFX_AddByName = function(t, nm, rec, inst)
  if nm ~= "JS:NU_MidiTap.jsfx" then return -1 end
  local pos = -1000 - inst; table.insert(FXL[t.idx], pos + 1, "JS: Dripsody MIDI Tap (notes...)"); return pos end
reaper.TrackFX_GetParam = function(t, fx, p) return PAR[t.idx .. ":" .. fx] or 0 end
reaper.TrackFX_SetParam = function(t, fx, p, v) PAR[t.idx .. ":" .. fx] = v; return true end
local fails, n = 0, 0
local function ok(nm, c, d) n = n + 1; if not c then fails = fails + 1 end; print(c and "OK  " or "FAIL", nm, d or "") end
local function q(s) EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. s .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; VL.ext_cmd_poll(); CLOCK = CLOCK + 0.1 end
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK)
ok("tap pose AVANT l'instrument, apres l'arpegiateur (piste 25)", FXL[25][2]:find("MIDI Tap") and FXL[25][3] == "VST3i: OB-Xd", table.concat(FXL[25], " | "))
ok("tap pose en tete (piste 26)", FXL[26][1]:find("MIDI Tap") ~= nil, table.concat(FXL[26], " | "))
ok("piste sans instrument : rien", #FXL[27] == 1)
ok("tap deja la : pas de double (piste 28)", #FXL[28] == 2)
ok("hors plage (41) : rien", #FXL[41] == 1)
ok("numeros 1, 2, 3 dans l'ordre des pistes", PAR["25:1"] == 1 and PAR["26:0"] == 2 and PAR["28:0"] == 3, tostring(PAR["25:1"]) .. "," .. tostring(PAR["26:0"]) .. "," .. tostring(PAR["28:0"]))
ok("pistes d'instruments armees en monitoring", TR[25].I_RECARM == 1 and TR[26].I_RECMON == 1 and TR[28].I_RECARM == 1 and TR[27].I_RECARM == 0)
q("instru_2"); ok("instru 2 -> gmem 130996 = 2", GM[130996] == 2)
q("instru_next"); ok("next -> 3", GM[130996] == 3)
q("instru_next"); ok("next depuis le dernier -> 1", GM[130996] == 1)
q("instru_prev"); ok("prev depuis 1 -> 3", GM[130996] == 3)
q("instru_9"); ok("instru 9 (3 instruments) : rien ne change", GM[130996] == 3)
ok("piste d'entree toujours armee", TR[2].I_RECARM == 1)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
