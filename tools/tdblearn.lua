-- 9 dec. : MIDI Learn depuis le Dashboard (faux REAPER). arg_path = NowUndo/Scripts/V3.21/nowundo_midi_learn.lua
GM = {}; OUT = {}; local EXT = {}; CLOCK = 100; local LOOP; local Q = {}; local SEQ = 0
local function push(b1, d1, d2, dev) SEQ = SEQ + 1; table.insert(Q, 1, { SEQ, string.char(b1, d1, d2), dev or 1 }) end
reaper = setmetatable({
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  HasExtState = function() return false end, DeleteExtState = function() end,
  time_precise = function() return CLOCK end, GetResourcePath = function() return "/nonexistent" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  gmem_attach = function() end, gmem_read = function(i) return GM[i] or 0 end, gmem_write = function(i, v) GM[i] = v end,
  defer = function(f) LOOP = f end, atexit = function() end,
  MIDI_GetRecentInputEvent = function(i) local e = Q[i + 1]; if not e then return 0 end; return e[1], e[2], 0, e[3] end,
  GetMIDIInputName = function(d) return true, "Ctrl" end,
  GetNumMIDIInputs = function() return 4 end, SendMIDIMessageToHardware = function(o, m) OUT[#OUT + 1] = o .. ":" .. string.format("%02X %d %d", m:byte(1), m:byte(2), m:byte(3)) end, JS_VKeys_GetState = function() return nil end, JS_VKeys_Intercept = function() return 0 end, GetNumMIDIOutputs = function() return 0 end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 900, h = 700, mouse_x = 0, mouse_y = 0, mouse_cap = 0, texth = 12, mouse_wheel = 0, mouse_hwheel = 0, x = 0, y = 0, r = 0, g = 0, b = 0, a = 1, ext_retina = 1 }, { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 7 * #tostring(t), 12 end
EXT["NowUndo_MIDILearn/ui_scale"] = "1"
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.05; if LOOP then LOOP() end end end
local n, fails = 0, 0
local function check(name, got, want)
  n = n + 1
  local ok = got == want
  if not ok then fails = fails + 1 end
  print((ok and "OK   " or "FAIL ") .. name .. " = " .. tostring(got) .. (ok and "" or ("   (attendu " .. tostring(want) .. ")")))
end
run(3)
-- 1) knob Volume (selection)
EXT["NowUndo_MIDILearn/db_learn"] = table.concat({ "s~out_vol~k", "s", "out_vol", "k", "", "Volume (sélection)", string.format("%.3f", CLOCK) }, "\t")
run(4)
check("attente publiee", EXT["NowUndo_MIDILearn/db_maps"], "s~out_vol~k|")
push(0xB0, 21, 64); run(2)
run(4)
check("knob appris (maps)", (EXT["NowUndo_MIDILearn/maps"] or ""):find("db:s~out_vol~k|176|0|21|", 1, true) ~= nil, true)
check("plus d'attente + assignation publiee", EXT["NowUndo_MIDILearn/db_maps"], "|s~out_vol~k=CC ch1 #21")
check("demande effacee", EXT["NowUndo_MIDILearn/db_learn"], "")
check("liste gardee", EXT["NowUndo_MIDILearn/dash_targets"], "s~out_vol~k\ts\tout_vol\tk\t\tVolume (sélection)")
CLOCK = CLOCK + 1; EXT["nowundo_tw/db_midi"] = ""
push(0xB0, 21, 127); run(2)
check("CC joue -> pont (N)", EXT["nowundo_tw/db_midi"], "N,s,out_vol,1.0000\n")
-- 2) bouton REC en gate sur L3 (note)
EXT["NowUndo_MIDILearn/db_learn"] = table.concat({ "3~rec~g", "3", "rec", "b", "g", "REC L3", string.format("%.3f", CLOCK) }, "\t")
run(4); push(0x90, 60, 100); run(2); push(0x80, 60, 0); run(2); run(4)
check("bouton appris", EXT["NowUndo_MIDILearn/db_maps"], "|s~out_vol~k=CC ch1 #21|3~rec~g=Note ch1 n60")
CLOCK = CLOCK + 1; EXT["nowundo_tw/db_midi"] = ""
push(0x90, 60, 100); run(2); push(0x80, 60, 0); run(2)
check("note : appui + relachement (gate)", EXT["nowundo_tw/db_midi"], "B,3,rec,1,g\nB,3,rec,0,g\n")
-- 3) annule depuis la page : la ligne n'est pas gardee
EXT["NowUndo_MIDILearn/db_learn"] = table.concat({ "s~undo~n", "s", "undo", "b", "n", "UNDO", string.format("%.3f", CLOCK) }, "\t")
run(4); check("attente undo", EXT["NowUndo_MIDILearn/db_maps"]:match("^[^|]*"), "s~undo~n")
EXT["NowUndo_MIDILearn/db_learn"] = ""; run(4)
check("annule : rien de garde", EXT["NowUndo_MIDILearn/dash_targets"]:find("undo", 1, true), nil)
-- 4) relance du script : les objets appris sont relus
local maps0 = EXT["NowUndo_MIDILearn/maps"]
EXT["NowUndo_MIDILearn/hb"] = ""; LOOP = nil; dofile(arg_path); run(3)
check("apres relance : assignations publiees", EXT["NowUndo_MIDILearn/db_maps"], "|s~out_vol~k=CC ch1 #21|3~rec~g=Note ch1 n60")
check("maps intactes", EXT["NowUndo_MIDILearn/maps"], maps0)
-- 5) RETOUR (case Return) : etat calcule par le pont (db_fb) -> sortie MIDI 2
EXT["NowUndo_MIDILearn/midi_out"] = "2"
EXT["NowUndo_MIDILearn/maps"] = "db:3~rec~g|144|0|60|-1|1|0\ndb:s~out_vol~k|176|0|21|-1|1|0"
EXT["NowUndo_MIDILearn/hb"] = ""; LOOP = nil; dofile(arg_path); run(3)
EXT["NowUndo_MIDILearn/db_fb"] = "s~out_vol~k=64|3~rec~g=127"; run(4)
table.sort(OUT)
check("retour envoye (CC 21 = 64, note 60 allumee)", table.concat(OUT, " / "), "2:90 60 127 / 2:B0 21 64")
OUT = {}; run(4)
check("rien de renvoye si rien ne change", #OUT, 0)
EXT["NowUndo_MIDILearn/db_fb"] = "s~out_vol~k=64|3~rec~g=0"; run(4)
check("REC eteint -> note 60 a 0", table.concat(OUT, " / "), "2:90 60 0")
OUT = {}; CLOCK = CLOCK + 1
push(0xB0, 21, 100); run(2)
EXT["NowUndo_MIDILearn/db_fb"] = "s~out_vol~k=100|3~rec~g=0"; run(4)
check("knob tourne au controleur : pas d'echo de sa propre valeur", #OUT, 0)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
