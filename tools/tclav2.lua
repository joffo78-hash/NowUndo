-- 9 dec. : un clavier pilote une liste d'entrees ; seule la derniere selectionnee parmi les siennes joue (rangee IN du Launchpad).
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tclav2.lua').read())"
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
-- clavier A (KeyStep) -> IN2, IN3, IN5 ; clavier B (Oxygen) -> IN6, IN7 (comme le menu CLAV : cocher IN k)
PEXT["Dripsody_Clav/clavs"] = nil; PEXT["Dripsody_Clav/clav_act"] = nil; EXT["nowundo_vl/clavs"] = "Arturia KeyStep\t2,3,5\nM-Audio Oxygen\t6,7"
CLOCK = CLOCK + 5; VL.instr_tick(CLOCK)
local function A() return GM[129911] end
local function B() return GM[129912] end
ok("depart : A joue sa 1re entree (IN2), B la sienne (IN6)", A() == 2 and B() == 6, A() .. " " .. B())
VL.select_input(3)
ok("IN3 selectionnee : A passe sur IN3, B ne bouge pas", A() == 3 and B() == 6, A() .. " " .. B())
VL.select_input(7)
ok("IN7 selectionnee : B passe sur IN7, A reste sur IN3", A() == 3 and B() == 7, A() .. " " .. B())
VL.select_input(1)
ok("IN1 (a personne) : rien ne change", A() == 3 and B() == 7, A() .. " " .. B())
VL.select_input(5)
ok("IN5 : A sur IN5", A() == 5 and B() == 7, A() .. " " .. B())
ok("entree active gardee (clav_act)", VL.ckv_dec(EXT["nowundo_vl/clav_act"] or ""):find("KeyStep\t5", 1, true) ~= nil, EXT["nowundo_vl/clav_act"])
VL.select_input_tog(5)   -- re-tap : plus d'entree selectionnee
ok("re-tap IN5 : A joue toujours IN5 (pas lie a la selection)", A() == 5, A())
-- relu depuis l'ExtState (relance du script)
local L = VL.clav_list()
ok("liste relue : A = 2,3,5 actif 5", table.concat(L[1].ins, ",") == "2,3,5" and L[1].act == 5)
-- ancien format (une seule entree / 0)
PEXT["Dripsody_Clav/clavs"] = nil; PEXT["Dripsody_Clav/clav_act"] = nil; EXT["nowundo_vl/clavs"] = "Arturia KeyStep\t4\nM-Audio Oxygen\t0"; VL.in_publish()
ok("ancien format : A = IN4, B = suit la selection (0)", A() == 4 and B() == 0, A() .. " " .. B())
-- rush clav2 in6 / clav1 sel
q("clav_2_6"); ok("rush clav2 in6 : B = IN6 seulement", B() == 6 and VL.clav_list()[2].ins[1] == 6)
q("clav_1_0"); ok("rush clav1 sel : A suit la selection", A() == 0)
-- menu CLAV : cocher IN4 puis IN6 pour A (KeyStep), puis decocher IN4
PEXT["Dripsody_Clav/clavs"] = nil; PEXT["Dripsody_Clav/clav_act"] = nil; EXT["nowundo_vl/clavs"] = "Arturia KeyStep\t2\nM-Audio Oxygen\t6,7"
local function pick(dev, label)
  gfx.showmenu = function(str)
    local i, inside = 0, false
    for it in (str .. "|"):gmatch("([^|]*)|") do
      if it:sub(1, 1) ~= ">" then i = i + 1 end        -- REAPER ne numerote pas les lignes qui ouvrent un sous-menu
      if it:find(dev, 1, true) and it:sub(1, 1) == ">" then inside = true
      elseif inside and it:gsub("^[<!]+", "") == label then return i end
      if inside and it:sub(1, 1) == "<" then inside = false end
    end
    return 0
  end
  VL.clav_menu()
end
pick("KeyStep", "IN4"); ok("menu : IN4 coche -> A = 2,4, joue IN4", table.concat(VL.clav_list()[1].ins, ",") == "2,4" and A() == 4, EXT["nowundo_vl/clavs"])
pick("KeyStep", "IN6"); ok("menu : IN6 coche -> A = 2,4,6", table.concat(VL.clav_list()[1].ins, ",") == "2,4,6" and A() == 6)
pick("KeyStep", "IN6"); ok("menu : IN6 decoche -> A revient sur IN2", table.concat(VL.clav_list()[1].ins, ",") == "2,4" and A() == 2, A())
pick("KeyStep", "Suit l'entree selectionnee (toutes les entrees)"); ok("menu : suit la selection", #VL.clav_list()[1].ins == 0 and A() == 0)
-- clavier jamais utilise : cocher directement IN3 (bug 9 dec. : champ 'has' absent)
PEXT["Dripsody_Clav/clavs"] = nil; PEXT["Dripsody_Clav/clav_act"] = nil; EXT["nowundo_vl/clavs"] = "M-Audio Oxygen\t6,7"
local okc, err = pcall(pick, "KeyStep", "IN3")
ok("menu : clavier neuf, IN3 coche sans erreur", okc and VL.clav_list()[2].ins[1] == 3 and B() == 3, tostring(err))
-- page 2 (routing) : A pilote IN2, IN3, IN5 ; B pilote IN6, IN7
PEXT["Dripsody_Clav/clavs"] = nil; PEXT["Dripsody_Clav/clav_act"] = nil; EXT["nowundo_vl/clavs"] = "Arturia KeyStep\t2,3,5\nM-Audio Oxygen\t6,7"; VL.in_publish()
local R = VL.S.routing.in_l
VL.set_route("in_l", 2, 1, true)
ok("IN2 -> L1 : A joue IN2", R[2][1] and A() == 2, A())
VL.set_route("in_l", 6, 1, true)
ok("IN6 -> L1 (autre clavier) : IN2 -> L1 reste, B joue IN6", R[2][1] and R[6][1] and A() == 2 and B() == 6)
VL.set_route("in_l", 3, 1, true)
ok("IN3 -> L1 : IN2 -> L1 coupe, A joue IN3, IN6 garde", R[3][1] and not R[2][1] and R[6][1] and A() == 3, A())
VL.set_route("in_l", 5, 2, true)
ok("IN5 -> L2 : IN3 -> L1 coupee aussi (tous les loopers), A joue IN5", not R[3][1] and R[5][2] and R[6][1] and A() == 5, A())
VL.set_route("in_l", 1, 1, true)
ok("IN1 -> L1 (a personne) : rien d'autre ne bouge", R[1][1] and R[5][2] and R[6][1] and A() == 5)
VL.toggle_route("in_l", 5, 2)
ok("couper IN5 -> L2 : rien d'autre ne bouge", not R[5][2] and R[6][1] and A() == 5)
-- 9 dec. (2) : controleur choisi DANS REAPER (entree MIDI des pistes IN), sans rien dans le menu CLAV
PEXT["Dripsody_Clav/clavs"] = nil; PEXT["Dripsody_Clav/clav_act"] = nil; EXT["nowundo_vl/clavs"] = ""
for k = 1, 8 do TR[k + 1].I_RECINPUT = 0 end
TR[3].I_RECINPUT = 4096 + 1 * 32; TR[4].I_RECINPUT = 4096 + 1 * 32; TR[6].I_RECINPUT = 4096 + 1 * 32   -- IN2, IN3, IN5 = KeyStep
TR[7].I_RECINPUT = 4096 + 2 * 32                                                                     -- IN6 = Oxygen seul
TR[8].I_RECINPUT = 4096 + 63 * 32                                                                    -- IN7 = tous les MIDI
for k = 1, 8 do for l = 1, 8 do R[k][l] = false end end
VL.in_publish()
local function P(k) return GM[129960 + k] end
ok("depart : IN2 joue (1re du KeyStep), IN3 / IN5 se taisent, IN6 joue, IN1 / IN7 = regle d'avant", P(2) == 1 and P(3) == 2 and P(5) == 2 and P(6) == 1 and P(1) == 0 and P(7) == 0,
  P(1) .. P(2) .. P(3) .. P(5) .. P(6) .. P(7))
VL.set_route("in_l", 2, 1, true)
VL.set_route("in_l", 3, 1, true)
ok("IN3 -> L1 : IN2 -> L1 coupee (meme controleur), IN3 joue, IN2 se tait", R[3][1] and not R[2][1] and P(3) == 1 and P(2) == 2, P(2) .. P(3))
VL.set_route("in_l", 6, 1, true)
ok("IN6 -> L1 (autre controleur) : IN3 -> L1 reste", R[3][1] and R[6][1] and P(3) == 1 and P(6) == 1)
VL.set_route("in_l", 5, 4, true)
ok("IN5 -> L4 : IN3 -> L1 coupee (meme controleur, autre looper), IN6 reste", R[5][4] and not R[3][1] and R[6][1] and P(5) == 1 and P(3) == 2)
VL.set_route("in_l", 7, 1, true)
ok("IN7 (tous les MIDI) -> L1 : rien d'autre ne bouge", R[5][4] and R[6][1] and R[7][1])
VL.select_input(3)
ok("IN3 selectionnee : IN3 joue, IN5 se tait, affectations intactes", P(3) == 1 and P(5) == 2 and R[5][4])
-- 9 dec. : choix sauves dans le PROJET (ProjExtState Dripsody_Clav)
PEXT["Dripsody_Clav/clavs"] = nil; PEXT["Dripsody_Clav/clav_act"] = nil; PEXT["Dripsody_Clav/clavs"] = nil; EXT["nowundo_vl/clavs"] = "Arturia KeyStep\t2"; EXT["nowundo_vl/clav_act"] = ""
VL.clav_target(1, 4)
ok("clav_target ecrit aussi dans le projet", VL.ckv_dec(PEXT["Dripsody_Clav/clavs"] or ""):find("\t4", 1, true) ~= nil, PEXT["Dripsody_Clav/clavs"])
EXT["nowundo_vl/clavs"] = "Arturia KeyStep\t7"                       -- memoire de REAPER differente (autre projet / pas fermee)
ok("le projet prime sur la memoire de REAPER", VL.clav_list()[1].ins[1] == 4, tostring(VL.clav_list()[1] and VL.clav_list()[1].ins[1]))
VL.select_input(3)
ok("entree active par controleur sauvee dans le projet", VL.ckv_dec(PEXT["Dripsody_Clav/dev_act"] or ""):find("\t3", 1, true) ~= nil, PEXT["Dripsody_Clav/dev_act"])
PEXT["Dripsody_Clav/clavs"] = nil
ok("ancien projet sans valeur : memoire de REAPER relue", VL.clav_list()[1].ins[1] == 7)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " echec(s)"))
