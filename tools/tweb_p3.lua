-- 9 dec. : page 3 dans le sens de la page 2 (ligne = source, colonne = destination), vue depuis la page WEB.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tweb_p3.lua').read())"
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


local S = VL.S
local n0 = 0
local function web(cmd) n0 = n0 + 1; EXT["nowundo_vl/web_cmd"] = "@t1;#" .. n0 .. ":" .. cmd; VL.web_poll_cmd(); CLOCK = CLOCK + 0.5 end
web("PAGE,3")
web("P,3,5"); web("R,3,5")
ok("web page 3, case ligne 3 / colonne 5 = L3 -> L5", S.routing.l_l[3][5] == true and S.routing.l_l[5][3] ~= true)
VL.web_publish(CLOCK)
local fr = EXT["nowundo_vl/web_frame"] or ""
ok("web : la case 3,5 est allumee", fr:find("3,5:[%x]+:n") ~= nil, fr:match("3,5:[^|]*") or "?")
ok("web : la case 5,3 est eteinte", fr:find("5,3:[%x]+:n") == nil, fr:match("5,3:[^|]*") or "?")
CLOCK = CLOCK + 1; VL.web_publish(CLOCK)
local lb = EXT["nowundo_vl/web_labels"] or ""
ok("web : etiquette de la case 3,5 = L3/ L5", lb:find("3,5:L3/ L5", 1, true) ~= nil, lb:match("3,5:[^|]*") or "?")
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " echec(s)"))
