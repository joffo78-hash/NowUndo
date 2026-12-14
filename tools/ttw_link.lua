-- 9 dec. : Twister COMPLET au banc : encodeurs Speed / Pitch en MAGENTA quand le looper est en Link P/S (pages 2 et 9).
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/ttw_link.lua x
debug.sethook(function() error("BOUCLE") end, "", 200000000)
EXT = { ["NowUndo_MIDILearn/midi_out_name"] = "Midi Fighter Twister" }; GM = {}; COL = {}; ANIM = {}; CLOCK = 100; DEFER = nil; W = {}
reaper = setmetatable({
  time_precise = function() return CLOCK end, time = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v; W[#W+1] = { a, v } end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/twisterinoutreset.lua" end,
  defer = function(f) DEFER = f end, atexit = function() end, ShowConsoleMsg = function(s) io.write(s) end,
  file_exists = function() return false end, EnumerateFiles = function() return nil end,
  GetNumMIDIInputs = function() return 0 end, GetNumMIDIOutputs = function() return 1 end,
  GetMIDIOutputName = function() return true, "Midi Fighter Twister" end,
  SendMIDIMessageToHardware = function(_, m) local s, d1, d2 = m:byte(1, 3); if s == 0xB1 then COL[d1] = d2 elseif s == 0xB2 then ANIM[d1] = d2 end end,
  MIDI_GetRecentInputEvent = function() return 0 end,
}, { __index = function(t, k) return function() return nil end end })
TXT = {}; SETS = {}
gfx = setmetatable({ mouse_x = 0, mouse_y = 0, mouse_wheel = 0, mouse_hwheel = 0, x = 0, y = 0, texth = 10, a = 1, r = 0, g = 0, b = 0, measurestr = function(t) return 6 * #tostring(t), 10 end, drawstr = function(t) TXT[#TXT+1] = t end, set = function(r, g, b) SETS[#SETS+1] = string.format("%.2f,%.2f,%.2f", r, g or 0, b or 0) end, w = 800, h = 600, mouse_cap = 0, getchar = function() return 0 end, dock = function() return 0,0,0,0,0 end }, { __index = function() return function() return 0 end end })
dofile("twisterinoutreset.lua")
for k = 1, 5 do if DEFER then local f = DEFER; DEFER = nil; CLOCK = CLOCK + 0.03; f() end end
-- loopers 1..3 vivants, groupe 1 = L1 L2, selection L2
local function base(i) return 1000 + (i - 1) * 600 end
for i = 1, 3 do GM[100 + i - 1] = CLOCK; GM[130 + i - 1] = CLOCK; GM[base(i) + 42] = 1; GM[base(i) + 46] = 48000; GM[base(i)] = i end
GM[6001], GM[6002] = 1, 1
EXT["nowundo_vl/sel_looper"] = "2"; EXT["nowundo_vl/fighter_page"] = "9"
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; for i = 1, 3 do GM[100+i-1] = CLOCK; GM[130+i-1] = CLOCK end; if DEFER then local f = DEFER; DEFER = nil; f() end end end
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local M = 115
EXT["nowundo_vl/fighter_page"] = "2"; CLOCK = CLOCK + 2; run(3)
ck(COL[0] == 108 and COL[8] == 108, "page 2 sans link : rose (" .. tostring(COL[0]) .. ")")
GM[base(1) + 9] = 1; COL = {}; CLOCK = CLOCK + 2; run(3)
ck(COL[0] == M and COL[8] == M, "L1 en link : pitch L1 (enc 0) + speed L1 (enc 8) magenta (" .. tostring(COL[0]) .. "/" .. tostring(COL[8]) .. ")")
ck(COL[1] == 108 and COL[9] == 108, "L2 pas en link : reste rose (" .. tostring(COL[1]) .. ")")
ck(ANIM[0] == 13 and ANIM[8] == 13 and ANIM[1] == 47, "L1 en link : encodeurs qui pulsent, L2 non (" .. tostring(ANIM[0]) .. "/" .. tostring(ANIM[1]) .. ")")
GM[base(1) + 9] = 0; COL = {}; CLOCK = CLOCK + 2; run(3)
ck(COL[0] == 108 and COL[8] == 108, "link coupe : retour au rose (" .. tostring(COL[0]) .. ")")
ck(ANIM[0] == 47, "link coupe : plus de pulsation (" .. tostring(ANIM[0]) .. ")")
EXT["nowundo_vl/fighter_page"] = "9"; GM[base(2) + 9] = 1; COL = {}; CLOCK = CLOCK + 2; run(3)
ck(COL[4] == M and COL[5] == M and COL[6] ~= M, "page 9, L2 selectionne en link : Speed + Pitch magenta, Scaler non (" .. tostring(COL[4]) .. "/" .. tostring(COL[5]) .. "/" .. tostring(COL[6]) .. ")")
TXT = {}; SETS = {}; run(2)
local hl, mg = false, 0
for _, t in ipairs(TXT) do if t:find("LINK L2", 1, true) then hl = true end end
for _, c in ipairs(SETS) do local r, g, b = c:match("([%d.]+),([%d.]+),([%d.]+)"); r, g, b = tonumber(r), tonumber(g), tonumber(b)
  if r and r > 0.5 and math.abs(r - b) < 0.02 and g < r * 0.2 then mg = mg + 1 end end
ck(hl, "en-tete de la fenetre : LINK L2")
ck(mg >= 3, "fenetre : magenta dessine (" .. mg .. " fois)")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
