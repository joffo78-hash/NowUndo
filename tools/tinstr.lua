-- 30 nov. (soir) : instruments dans les entrees 2-9 : taps poses / numerotes, mode AUDIO / MIDI (canaux 5/6), claviers.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tinstr.lua').read())"
VL_TEST = true; VL_TEST_INSTR = true
EXT = {}; GM = {}; CLOCK = 100; PEXT = {}
local TR = {}
for i = 1, 24 do TR[i] = { idx = i, I_RECARM = 0, I_RECMON = 0, I_NCHAN = 2, sends = {}, ext = {} } end
TR[2].I_RECARM = 1
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  GetProjExtState = function(_, a, k) return 1, PEXT[a .. "/" .. k] or "" end, SetProjExtState = function(_, a, k, v) PEXT[a .. "/" .. k] = v end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/tmp" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function() end, atexit = function() end, ShowConsoleMsg = function() end, file_exists = function() return false end,
  EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
reaper.EnumProjects = function() return "P1" end
reaper.CountTracks = function() return #TR end
reaper.GetTrack = function(_, i) return TR[i + 1] end
reaper.GetMediaTrackInfo_Value = function(t, k) return t[k] or 0 end
reaper.SetMediaTrackInfo_Value = function(t, k, v) t[k] = v end
reaper.GetSetMediaTrackInfo_String = function(t, k, v, set) if set then t.ext[k] = v return true, v end return t.ext[k] ~= nil, t.ext[k] or "" end
reaper.InsertTrackAtIndex = function(i) table.insert(TR, i + 1, { idx = 100 + #TR, I_RECARM = 0, I_RECMON = 0, I_NCHAN = 2, sends = {}, ext = {} }) end
reaper.DeleteTrack = function(t) for i, x in ipairs(TR) do if x == t then table.remove(TR, i) end end end
reaper.GetTrackNumSends = function(t) return #t.sends end
reaper.CreateTrackSend = function(s, d) s.sends[#s.sends + 1] = { P_DESTTRACK = d, I_DSTCHAN = 0, I_SRCCHAN = 0, I_MIDIFLAGS = 0 }; return #s.sends - 1 end
reaper.GetTrackSendInfo_Value = function(t, c, i, k) return t.sends[i + 1][k] end
reaper.SetTrackSendInfo_Value = function(t, c, i, k, v) t.sends[i + 1][k] = v end
DEV = { [0] = "Launchpad Mini", [1] = "Arturia KeyStep", [2] = "M-Audio Oxygen" }
reaper.GetNumMIDIInputs = function() return 3 end
reaper.GetMIDIInputName = function(d) return DEV[d] ~= nil, DEV[d] or "" end
-- entrees : IN1 (piste 2) arpegiateur + synthe, IN2 (3) synthe, IN3 (4) sans instrument, IN4 (5) synthe avec tap deja pose
FXL = { [2] = { "JS: BlueARP", "VST3i: OB-Xd" }, [3] = { "VSTi: PG-8X" }, [4] = { "VST: ReaEQ" }, [5] = { "JS: Dripsody MIDI Tap", "VSTi: DX7" } }
PAR = {}
local function fxl(t) FXL[t.idx] = FXL[t.idx] or {}; return FXL[t.idx] end
reaper.GetTrackName = function(t) return true, "piste " .. t.idx end
reaper.TrackFX_GetCount = function(t) return #fxl(t) end
reaper.TrackFX_GetFXName = function(t, fx) return true, fxl(t)[fx + 1] or "" end
reaper.TrackFX_GetInstrument = function(t)
  for i, nm in ipairs(fxl(t)) do if nm:find("VSTi") or nm:find("VST3i") then return i - 1 end end return -1 end
reaper.TrackFX_AddByName = function(t, nm, rec, inst)
  if nm == "JS:NU_MidiTap.jsfx" then local pos = -1000 - inst; table.insert(fxl(t), pos + 1, "JS: Dripsody MIDI Tap (notes...)"); return pos end
  if nm == "JS:NU_Clavier.jsfx" then table.insert(fxl(t), "JS: Dripsody Clavier"); return #fxl(t) - 1 end
  return -1 end
reaper.TrackFX_GetParam = function(t, fx, p) return PAR[t.idx .. ":" .. fx] or 0 end
reaper.TrackFX_SetParam = function(t, fx, p, v) PAR[t.idx .. ":" .. fx] = v; return true end
local fails, n = 0, 0
local function ok(nm, c, d) n = n + 1; if not c then fails = fails + 1 end; print(c and "OK  " or "FAIL", nm, d or "") end
local function q(s) EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. s .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; VL.ext_cmd_poll(); CLOCK = CLOCK + 0.1 end
-- envois IN1 -> L1 et IN1 -> L2 (routing), IN2 -> L1
reaper.CreateTrackSend(TR[2], TR[11]); reaper.CreateTrackSend(TR[2], TR[12]); reaper.CreateTrackSend(TR[3], TR[11])
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK)
ok("tap pose AVANT l'instrument, apres l'arpegiateur (IN1)", FXL[2][2]:find("MIDI Tap") and FXL[2][3] == "VST3i: OB-Xd", table.concat(FXL[2], " | "))
ok("tap pose en tete (IN2)", FXL[3][1]:find("MIDI Tap") ~= nil)
ok("entree sans instrument : rien", #FXL[4] == 1)
ok("tap deja la : pas de double (IN4)", #FXL[5] == 2)
ok("numero du tap = numero de l'entree", PAR["2:1"] == 1 and PAR["3:0"] == 2 and PAR["5:0"] == 4)
ok("pistes hors entrees : pas de tap", not FXL[25] or #FXL[25] == 0)
ok("entree armee par l'utilisateur : inchangee", TR[2].I_RECARM == 1 and TR[3].I_RECARM == 0)
-- mode MIDI
q("inmode_1_midi")
ok("IN1 en MIDI : gmem 129901 = 1", GM[129901] == 1 and GM[129902] == 0)
ok("IN1 en MIDI : envois vers L1 / L2 sur les canaux 5/6", TR[2].sends[1].I_DSTCHAN == 4 and TR[2].sends[2].I_DSTCHAN == 4 and TR[3].sends[1].I_DSTCHAN == 0)
ok("pistes des loopers passees a 6 canaux", TR[11].I_NCHAN == 6 and TR[12].I_NCHAN == 6)
ok("mode garde dans le projet", PEXT["Dripsody_In/mode"]:sub(1, 3) == "1,0")
q("inmode_1_audio"); ok("IN1 repasse en AUDIO : canaux 1/2", TR[2].sends[1].I_DSTCHAN == 0 and GM[129901] == 0)
VL.select_input(2); q("inmode_0_tog"); ok("in midi sans numero = entree selectionnee (IN2)", GM[129902] == 1)
q("inch_2_5"); ok("canal de jeu IN2 = 5", GM[129942] == 5)
-- instru = selection de l'entree
q("instru_4"); ok("instru 4 = IN4 selectionnee", VL.sel_in() == 4)
q("instru_next"); ok("next = entree a instrument suivante (IN1)", VL.sel_in() == 1)
q("instru_prev"); ok("prev depuis IN1 = IN4", VL.sel_in() == 4)
-- claviers
PEXT["Dripsody_Clav/clavs"] = nil; EXT["nowundo_vl/clavs"] = "Arturia KeyStep\t0\nM-Audio Oxygen\t3"
local nt = #TR
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK)
ok("2 pistes Clavier ajoutees en fin de projet", #TR == nt + 2 and TR[nt + 1].ext["P_EXT:dripsody_clav"] == "Arturia KeyStep" and TR[2].idx == 2)
local c1, c2 = TR[nt + 1], TR[nt + 2]
ok("piste Clavier : entree MIDI = son clavier, armee, monitoring, pas de sortie", c1.I_RECINPUT == 4096 + 32 and c2.I_RECINPUT == 4096 + 64 and c1.I_RECARM == 1 and c1.I_RECMON == 1 and c1.B_MAINSEND == 0)
ok("piste Clavier : NU_Clavier numerote", PAR[c1.idx .. ":0"] == 1 and PAR[c2.idx .. ":0"] == 2)
ok("piste Clavier : envoie aux 8 entrees, MIDI seulement", #c1.sends == 8 and c1.sends[1].I_SRCCHAN == -1 and c1.sends[1].P_DESTTRACK == TR[2])
ok("cibles publiees : clavier 1 = selection (0), clavier 2 = IN3, 3 = aucun (-1)", GM[129911] == 0 and GM[129912] == 3 and GM[129913] == -1)
q("clav_1_2"); ok("clav 1 -> IN2", GM[129911] == 2)
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK); ok("pas de double piste Clavier", #TR == nt + 2)
-- clavier partage avec un looper
TR[11].I_RECINPUT = 4096 + 32
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK); ok("clavier aussi sur un looper : 129930 = 1", GM[129930] == 1)
q("clavier_loop"); ok("claviers vers les loopers : pistes Clavier desarmees, 129930 = 0", c1.I_RECARM == 0 and GM[129930] == 0)
q("clavier_inst"); ok("retour aux instruments", c1.I_RECARM == 1)
PEXT["Dripsody_Clav/clavs"] = nil; EXT["nowundo_vl/clavs"] = "M-Audio Oxygen\t3"
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK)
ok("clavier decoche : sa piste est retiree", #TR == nt + 1 and TR[nt + 1].ext["P_EXT:dripsody_clav"] == "M-Audio Oxygen")
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
-- envoi coupe a la main par l'utilisateur : le Launchpad n'y touche plus
local cx = TR[#TR]
cx.sends[1].B_MUTE = 1
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK)
print((cx.sends[1].B_MUTE == 1) and "OK  \tenvoi coupe a la main : respecte" or "FAIL\tenvoi coupe a la main : rouvert")
-- re-tap sur l'entree selectionnee = plus d'entree jouee par le clavier
q("selin_2"); q("selin_2")
print((GM[6062] == 0 and VL.sel_in() == 2) and "OK  \tre-tap IN2 : 6062 = 0 (clavier coupe), IN2 reste la source FX" or ("FAIL\tre-tap : 6062 = " .. tostring(GM[6062])))
q("selin_2"); print(GM[6062] == 2 and "OK  \tnouveau tap : IN2 reselectionnee" or "FAIL\tnouveau tap")
