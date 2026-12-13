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
-- vrai retour MIDI des learns classiques (case Return)
local function alive() GM[1000] = 1; GM[130] = CLOCK; GM[1042] = 1 end
EXT["NowUndo_MIDILearn/midi_out"] = "2"
EXT["NowUndo_MIDILearn/maps"] = "act:rec|144|0|60|-1|1|0\nact:reverse|144|0|61|-1|1|0\npar:out_vol|176|0|21|-1|1|0\nact:undo|144|0|62|-1|1|0\nact:slicer|144|0|63|-1|0|0"
EXT["NowUndo_MIDILearn/maps_dev"] = "act:rec|Ctrl\nact:reverse|Ctrl\npar:out_vol|Ctrl\nact:undo|Ctrl\nact:slicer|Ctrl"
EXT["NowUndo_MIDILearn/hb"] = ""; LOOP = nil; dofile(arg_path)
alive(); GM[1002] = 0; GM[1017] = 0; GM[1022] = 1.0; run(4)
table.sort(OUT)
check("depart : REC 0, Reverse 0, volume 64 (Undo : rien, Slicer sans Return : rien)", table.concat(OUT, " / "), "2:90 60 0 / 2:90 61 0 / 2:B0 21 64")
OUT = {}; alive(); run(4); check("rien ne change : rien renvoye", #OUT, 0)
GM[1002] = 1; alive(); run(4); check("REC en route -> note 60 allumee", table.concat(OUT, " / "), "2:90 60 127")
OUT = {}; GM[1002] = 2; alive(); run(4); check("PLAY : REC eteint", table.concat(OUT, " / "), "2:90 60 0")
OUT = {}; GM[1017] = 1; GM[1008] = 1; alive(); run(4); check("Reverse allume (Slicer sans Return : rien)", table.concat(OUT, " / "), "2:90 61 127")
OUT = {}; GM[1022] = 2.0; alive(); run(4); check("volume a fond -> CC 21 = 127", table.concat(OUT, " / "), "2:B0 21 127")
-- appui sur Reverse au controleur : plus d'echo 127 (l'etat reel decide)
OUT = {}; CLOCK = CLOCK + 1; alive(); push(0x90, 61, 100); run(2); alive(); run(2)
check("appui sur un bouton a etat : pas d'echo de l'appui", #OUT, 0)
-- Undo (pas d'etat) : l'echo de l'appui reste
OUT = {}; CLOCK = CLOCK + 1; alive(); push(0x90, 62, 100); run(2); alive(); run(2)
check("Undo : echo de l'appui conserve", table.concat(OUT, " / "), "2:90 62 127")
-- knob tourne au controleur : pas d'echo
GM[1022] = 2 * (50 / 127); alive(); run(4); OUT = {}; CLOCK = CLOCK + 1; alive(); push(0xB0, 21, 50); run(2); GM[1022] = 2 * (50 / 127); alive(); run(4)
check("knob tourne : pas d'echo de sa propre valeur", #OUT, 0)
-- appui long (1 s) sur Reverse / REC appris : JSFX cmd 50 arg 1 (Auto Reverse) / cmd 51 (REC>DUB) sans le Launchpad
GM[6090] = 0; GM[1048] = 0; GM[1049] = 0; CLOCK = CLOCK + 1; alive(); push(0x90, 61, 100); run(2)
check("Reverse appris : appui court = cmd 50 (arg 0)", GM[1048] .. "/" .. GM[1049], "50/0")
GM[1048] = 0; for k = 1, 30 do alive(); run(1) end
check("Reverse tenu 1 s : cmd 50 arg 1 (Auto Reverse)", GM[1048] .. "/" .. GM[1049], "50/1")
push(0x80, 61, 0); run(2)
GM[1048] = 0; GM[1049] = 0; CLOCK = CLOCK + 1; alive(); push(0x90, 60, 100); run(2); GM[1048] = 0; for k = 1, 30 do alive(); run(1) end
check("REC tenu 1 s : cmd 51 arg 1 (mode REC>DUB on)", GM[1048] .. "/" .. GM[1049], "51/1")
push(0x80, 60, 0); run(2)
GM[6090] = 1; GM[1048] = 0; GM[1049] = 0; CLOCK = CLOCK + 1; alive(); push(0x90, 60, 100); run(2); GM[1048] = 0; for k = 1, 30 do alive(); run(1) end
check("REC tenu 1 s, mode deja on : arg 2 (off)", GM[1048] .. "/" .. GM[1049], "51/2")
-- looper plus vivant : rien
OUT = {}; GM[130] = 0; run(4); check("looper absent : rien", #OUT, 0)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
