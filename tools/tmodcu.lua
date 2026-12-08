-- 9 dec. : Modulation dans le Custom + knob 16 de la page 10. Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open(\"../../../tools/tmodcu.lua\").read())"
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local EXT, GM, PEXT = {}, {}, {}
local CFG = { ["param.3.mod.baseline"] = "0.4", ["param.3.lfo.strength"] = "0.3", ["param.3.lfo.speed"] = "0.5", ["param.3.lfo.temposync"] = "0", ["param.3.lfo.shape"] = "0" }
local PV = 0.55
local TR = {}
reaper = setmetatable({ GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  GetProjExtState = function(_, s, k) return 1, PEXT[s .. "/" .. k] or "" end, SetProjExtState = function(_, s, k, v) PEXT[s .. "/" .. k] = v end,
  time_precise = function() return 10 end, gmem_read = function(i) return GM[i] or 0 end, gmem_write = function(i, v) GM[i] = v end,
  CountTracks = function() return 1 end, GetTrack = function() return TR end, GetTrackGUID = function() return "{TG}" end,
  TrackFX_GetFXGUID = function() return "{FG}" end, TrackFX_GetCount = function() return 1 end, ValidatePtr2 = function() return true end,
  TrackFX_GetNamedConfigParm = function(_, _, k) if CFG[k] then return true, CFG[k] end if k == "fx_type" then return true, "VST" end return false, "" end,
  TrackFX_SetNamedConfigParm = function(_, _, k, v) CFG[k] = tostring(v); return true end,
  TrackFX_GetFXName = function() return true, "VST: Synth" end,
  TrackFX_GetParamName = function() return true, "Cutoff" end,
  TrackFX_GetFormattedParamValue = function() return true, string.format("%.0f Hz", PV * 10000) end,
  TrackFX_GetParamNormalized = function() return PV end, TrackFX_GetParamEx = function() return PV, 0, 1 end,
  GetTrackName = function() return true, "IN1" end },
  { __index = function() return function() return 0 end end })
local src = io.open("twisterinoutreset.lua"):read("*a")
local a = src:find("CU_KNOBS = {", 1, true)
local b = src:find("-- 8 dec. : page 11 EDITION", a, true)
VL_SEC = "nowundo_vl"
clamp = function(v, x, y) return math.max(x, math.min(y, v)) end
read_fb = function(s, o) return GM[1000 + (s - 1) * 600 + o] or 0 end
gbase = function(s, p) return 1000 + (s - 1) * 600 + (p - 1) * 200 end
active_part = function() return 1 end
sel_looper = function() return 2 end
looper_alive = function() return true end
page_targets = function() return { 2 } end
tw_mode_io = {}
local chunk = src:sub(a, b - 1):gsub("\nlocal CU = ", "\nCU = ")
assert(load(chunk, "@./twisterinoutreset.lua"))()
ck(CU.MOD ~= nil, "module de modulation charge " .. tostring(CU.MOD_ERR))
PEXT["Dripsody_Mod/list"] = "TGFG_3\t{TG}\t{FG}\t0\t3\tlfo\t\tIN1 Cutoff"
local L = CU.MOD.load(); ck(#L == 1, "1 modulation au registre")
CU.P10 = CU.p10_build()
local pc = CU.P10["3,3"]
ck(pc ~= nil, "page 10 : knob 16 present")
local d = pc.disp(); ck(d == "5500 Hz" and pc.label == "Cutoff", "knob 16 : " .. pc.label .. " = " .. d)
ck(math.abs(pc.get() - 0.4) < 1e-6, "knob 16 : anneau = base 0.4")
pc.set(nil, 0.7); ck(CFG["param.3.mod.baseline"] == "0.7", "knob 16 tourne : base = " .. tostring(CFG["param.3.mod.baseline"]))
-- page Custom
EXT["NowUndo_MIDILearn/custom"] = "k0=mod_depth;b0=mod_sync_t;k1=mod_param;b2=mod_next;k3=speed"
EXT["nowundo_vl/tw_cu_sub"] = "1"
local C = CU.cells()
ck(C["0,0"] and C["0,0"].label == "Profondeur", "Custom knob 1 = Profondeur (" .. tostring(C["0,0"] and C["0,0"].label) .. ")")
C["0,0"].set(nil, 0.8); ck(CFG["param.3.lfo.strength"] == "0.8", "Custom Profondeur -> " .. tostring(CFG["param.3.lfo.strength"]))
C["0,0"].push(); ck(CFG["param.3.lfo.temposync"] == "1", "Custom push Sync (bascule) -> tempo")
C["0,1"].disp(); ck(C["0,1"].label == "Cutoff", "Custom knob 2 = parametre module (" .. tostring(C["0,1"].label) .. ")")
ck(C["0,2"] and C["0,2"].disp() == "push" and C["0,2"].label == "suivante", "Custom push seul : Modulation suivante")
ck(C["0,3"] and C["0,3"].label == "Speed", "knob normal intact")
EXT["NowUndo_VLcmd/q"] = ""; CU.mod_btn("mod_page"); ck(EXT["NowUndo_VLcmd/q"]:match("^twpage_10t\t") ~= nil, "push page Modulation -> twpage_10t")
CU.mod_btn("mod_stopall"); ck(#CU.MOD.load() == 0, "tout arreter vide le registre")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
