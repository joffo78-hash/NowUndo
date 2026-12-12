-- 12 dec. (96) : page 12 ENTREE du Twister. Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open('../../../tools/ttw_in.lua').read())"
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local EXT, PEXT, TRV = {}, {}, { D_VOL = 1, D_PAN = 0, B_MAINSEND = 1 }
local WET = { 0.5, 1, 1, 0.25 }
local ENAB = { true, true, true, true }
local GM = { [129901] = 0 }
local TOUCH = { false }
local PARAM = { 0.3, 0.6, 0.9, 0.1, 0.2 }
reaper = {
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end,
  SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  GetProjExtState = function(_, s, k) local v = PEXT[s .. k]; return v and 1 or 0, v or "" end,
  SetProjExtState = function(_, s, k, v) PEXT[s .. k] = v end,
  GetTrack = function() return TRV end,
  GetMediaTrackInfo_Value = function(t, k) return t[k] end,
  SetMediaTrackInfo_Value = function(t, k, v) t[k] = v end,
  TrackFX_GetParamFromIdent = function() return 3 end,
  TrackFX_GetParam = function(_, fx) return WET[fx - 100] end,
  TrackFX_SetParam = function(_, fx, _, v) WET[fx - 100] = v end,
  TrackFX_GetEnabled = function(_, fx) return ENAB[fx - 100] end,
  TrackFX_SetEnabled = function(_, fx, v) ENAB[fx - 100] = v end,
  TrackFX_GetNumParams = function() return 5 end,
  TrackFX_GetParamNormalized = function(_, _, p) return PARAM[p + 1] end,
  TrackFX_SetParamNormalized = function(_, _, p, v) PARAM[p + 1] = v end,
  TrackFX_GetFormattedParamValue = function(_, _, p) return true, "v" .. p end,
  TrackFX_GetParamName = function(_, _, p) return true, "Param" .. (p + 1) end,
  GetLastTouchedFX = function() return TOUCH[1], 2, TOUCH[2], TOUCH[3] end,
  gmem_read = function(a) return GM[a] or 0 end,
  time_precise = function() return 100 end,
}
local src = io.open("twisterinoutreset.lua"):read("*a")
local a = src:find("function CU.in_sel()", 1, true)
local b = select(2, src:find("CU.P12 = CU.p12_build()", a, true))
VL_SEC = "nowundo_vl"; FX_NB_SOURCES, FX_NB_SLOTS, FX_INPUT_FIRST_TRACK = 8, 4, 2
clamp = function(v, x, y) return math.max(x, math.min(y, v)) end
fx_struct = function() local st = { tr = TRV, slots = {} }
  for i = 1, 4 do st.slots[i] = { cidx = 100 + i, child = { fx = 200 + i }, inactive = not ENAB[i] } end return st end
CU = {}
assert(load(src:sub(a, b), "=tw12"))()
local P = CU.P12
EXT["nowundo_vl/sel_in"] = "1"
P["0,0"].set(nil, 60 / 72); ck(math.abs(TRV.D_VOL - 1) < 1e-6, "gain : 0 dB au 60/72")
ck(P["0,0"].disp() == "+0.0 dB" and math.abs(P["0,0"].get() - 60 / 72) < 1e-6, "gain : affichage + lecture")
P["0,0"].set(nil, 0); ck(TRV.D_VOL == 0, "gain : tout en bas = silence"); P["0,0"].push(); ck(math.abs(TRV.D_VOL - 1) < 1e-6, "push gain = 0 dB")
P["0,1"].set(nil, 1); ck(TRV.D_PAN == 1 and P["0,1"].disp() == "R100", "pan a droite")
P["0,1"].set(nil, 0.51); ck(TRV.D_PAN == 0 and P["0,1"].disp() == "C", "pan : aimant au centre"); P["0,1"].set(nil, 0); P["0,1"].push(); ck(TRV.D_PAN == 0, "push pan = centre")
ck(math.abs(P["1,0"].get() - 0.5) < 1e-9 and P["1,3"].disp() == "25%", "dry/wet individuels lus")
P["1,1"].set(nil, 0.2); ck(WET[2] == 0.2 and WET[1] == 0.5, "knob effet 2 : seulement son dry/wet")
P["0,3"].set(nil, 0.7); ck(WET[1] == 0.7 and WET[4] == 0.7, "dry/wet global : les 4")
P["0,3"].push(); ck(WET[1] == 0 and WET[3] == 0 and P["0,3"].disp() == "0%", "push dry/wet global = 0")
P["1,2"].push(); ck(ENAB[3] == false and P["1,2"].disp():find("off"), "push effet (Launchpad absent) = on / off direct")
EXT["nowundo_vl/heartbeat"] = "99"
P["1,1"].push(); ck(EXT["NowUndo_VLcmd/q"]:find("fxin_1_2_tog", 1, true), "push effet (Launchpad present) = commande fxin")
P["2,0"].push(); P["2,1"].push(); P["2,3"].push()
local q = EXT["NowUndo_VLcmd/q"]
ck(q:find("inmute_1_tog", 1, true) and q:find("inmode_1_tog", 1, true) and q:find("inst_1\t", 1, true), "mute / mode / instrument = commandes")
GM[129901] = 1; ck(P["2,1"].disp() == "MIDI", "mode MIDI lu"); TRV.B_MAINSEND = 0; ck(P["2,0"].disp() == "MUTE", "mute lu")
-- reglages touches
ck(P["3,0"].disp() == "-", "aucun reglage touche : -")
TOUCH = { true, 7, 1 }; CU.p12_touch_tick(); ck(P["3,0"].disp() == "v1" and P["3,0"].label == "Param2", "1er reglage touche -> knob 1")
CU.p12_touch_tick(); ck(#CU.p12_load(1) == 1, "le meme reglage n'est pas ajoute 2 fois")
for p = 2, 5 do TOUCH = { true, 7, p }; CU.p12_touch_tick() end
local L = CU.p12_load(1); ck(#L == 4 and L[1][2] == 2 and L[4][2] == 5, "4 max : le plus ancien sort")
TOUCH = { true, 101, 0 }; CU.p12_touch_tick(); ck(#CU.p12_load(1) == 4 and L[4][2] == 5, "un effet des 4 slots n'est pas pris")
P["3,1"].set(nil, 0.77); ck(math.abs(PARAM[4] - 0.77) < 1e-9, "knob 2 touche -> reglage")
ck(PEXT["NowUndo_TwIn" .. "p1"] ~= nil, "memorise avec le projet")
print(fails == 0 and "TOUT OK" or ("ECHECS : " .. fails))
