-- 29 nov. : rushes continus (plages a..b pilotees par un knob / CC). Usage : comme trush_tgt.lua
GM = {}; CLOCK = 100.0
local EXT = {}
local function gr(i) return GM[i] or 0 end
local LOOP
SCN_TEST = {}
CLIP = "smix 0..1,\r\ncmix 0..1\n"
reaper = setmetatable({
  CF_GetClipboard = function() return CLIP end,
  gmem_attach = function() end, gmem_read = function(i) return gr(i) end, gmem_write = function(i, v) GM[i] = v end,
  time_precise = function() return CLOCK end,
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  HasExtState = function(s, k) return EXT[s .. "/" .. k] ~= nil end,
  GetResourcePath = function() return "/nonexistent" end, get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function(f) LOOP = f end, atexit = function() end,
  JS_Window_Find = function() return nil end, GetOS = function() return "Win64" end, EnumerateFiles = function() return nil end, file_exists = function() return false end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 8 * #tostring(t), 12 end
gfx.texth = 12
for _, k in ipairs({ 'mouse_wheel', 'mouse_hwheel', 'x', 'y', 'r', 'g', 'b', 'a', 'a2', 'mode', 'clear', 'dest', 'ext_retina' }) do gfx[k] = 0 end

PLAY, POS = 0, 0.0
ITEMS = {}
reaper.GetPlayState = function() return PLAY end
reaper.GetPlayPosition = function() return POS end
reaper.GetCursorPosition = function() return POS end
reaper.CountMediaItems = function() return #ITEMS end
reaper.GetMediaItem = function(_, n) return ITEMS[n + 1] end
reaper.CountTakes = function(it) return it.takes or 0 end
reaper.GetSetMediaItemInfo_String = function(it, k) return true, it.notes end
reaper.GetMediaItemInfo_Value = function(it, k) if k == "D_POSITION" then return it.pos end return it.len end
local lines = { "NOWUNDO_MACROS 1" }
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
EXT["nowundo_vl/sel_looper"] = "2"
LOG = {}
for i = 0, 7 do GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 2; GM[b + 46] = 96000; GM[b + 45] = 96000; GM[b+44]=0 end
local function jsfx()
  for i = 0, 7 do
    local b = 1000 + i * 600
    local c = gr(b + 48); if c > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":cmd" .. c; GM[b + 48] = 0 end
    for _, o in ipairs({ 180, 195, 197 }) do
      local p = gr(b + o); if p > 0 then LOG[#LOG + 1] = string.format("L%d:par%d=%.3f", i + 1, p, gr(b + o + 1)); GM[b + o] = 0 end
    end
  end
end
dofile(arg_path)
local function step(dt) CLOCK = CLOCK + dt; POS = POS + (PLAY == 1 and dt or 0); jsfx(); if LOOP then LOOP() end end
local function run(n) for k = 1, n do step(0.03) end end
run(5)
local fails = 0
local function chk(l, ok) if not ok then fails = fails + 1 end; print(ok and "OK  " or "FAUX", l) end
local function s() return table.concat(LOG, " ") end
-- 1) item ponctuel a 2 s : rush rev (cmd 4) sur L2 une seule fois, pas de saut
ITEMS = { { pos = 2.0, len = 1.0, notes = "rev" } }
PLAY, POS = 1, 0.0; LOG = {}
run(40); chk("avant le debut : rien (" .. s() .. ")", s() == "")
run(40); chk("traverse le debut : rev une fois (" .. s() .. ")", select(2, s():gsub("L2:cmd4", "")) == 1)
-- 2) saut de curseur par-dessus l item : rien
PLAY = 0; run(3); POS = 0.0; PLAY = 1; LOG = {}; run(2); POS = 5.0; run(5)
chk("saut de curseur : rien (" .. s() .. ")", s() == "")
POS = 0.0; run(2); LOG = {}; PLAY = 1; POS = 1.9; run(10)
chk("2e passage en lecture : rev encore (" .. s() .. ")", s():find("L2:cmd4") ~= nil)
-- 3) item continu fb 0.2..0.9 sur 2 s, courbe lin
ITEMS = { { pos = 10.0, len = 2.0, notes = "l1 fb 0.2..0.9" } }
PLAY = 0; run(3); POS = 9.5; PLAY = 1; run(5); LOG = {}
local vals = {}
for k = 1, 80 do step(0.03); for v in s():gmatch("L1:par19=([%d%.]+)") do vals[#vals + 1] = tonumber(v) end; LOG = {} end
chk("continu : debut ~0.2 (" .. tostring(vals[1]) .. ")", vals[1] and math.abs(vals[1] - 0.2) < 0.03)
chk("continu : fin ~0.9 (" .. tostring(vals[#vals]) .. ")", vals[#vals] and math.abs(vals[#vals] - 0.9) < 0.01)
local mono = true; for k = 2, #vals do if vals[k] < vals[k - 1] - 1e-6 then mono = false end end
chk("continu : monte sans reculer (" .. #vals .. " valeurs)", mono and #vals > 10)
-- 4) courbe inv : va de 0.9 a 0.2
ITEMS = { { pos = 20.0, len = 2.0, notes = "l1 fb 0.2..0.9\ncourbe inv" } }
PLAY = 0; run(3); POS = 19.5; PLAY = 1; run(5); LOG = {}
vals = {}
for k = 1, 80 do step(0.03); for v in s():gmatch("L1:par19=([%d%.]+)") do vals[#vals + 1] = tonumber(v) end; LOG = {} end
chk("courbe inv : debut ~0.9 / fin ~0.2 (" .. tostring(vals[1]) .. " -> " .. tostring(vals[#vals]) .. ")", vals[1] and vals[1] > 0.85 and math.abs(vals[#vals] - 0.2) < 0.02)
-- 5) courbe pts 0,1,0 (triangle) : milieu ~0.9
ITEMS = { { pos = 30.0, len = 2.0, notes = "l1 fb 0..1\ncourbe pts 0,1,0" } }
PLAY = 0; run(3); POS = 29.5; PLAY = 1; run(5); LOG = {}
local mx = 0
for k = 1, 80 do step(0.03); for v in s():gmatch("L1:par19=([%d%.]+)") do mx = math.max(mx, tonumber(v)) end; LOG = {} end
chk("courbe pts 0,1,0 : max ~1 (" .. mx .. ")", mx > 0.95)
-- 6) item sans notes / avec prise : ignores
ITEMS = { { pos = 40.0, len = 1, notes = "" }, { pos = 40.0, len = 1, notes = "rev", takes = 1 } }
PLAY = 0; run(3); POS = 39.5; PLAY = 1; LOG = {}; run(40)
chk("sans notes / avec prise : rien (" .. s() .. ")", s() == "")
-- 7) item gate : on au debut (cmd), relache a l arret
ITEMS = { { pos = 50.0, len = 2.0, notes = "inhib\ngate" } }
PLAY = 0; run(3); POS = 49.5; PLAY = 1; run(30)
chk("gate : inhibe actif pendant l item (" .. tostring(EXT["nowundo_vl/group_inhibit_ml"]) .. ")", EXT["nowundo_vl/group_inhibit_ml"] == "1")
run(60)
chk("gate : relache a la fin (" .. tostring(EXT["nowundo_vl/group_inhibit_ml"]) .. ")", EXT["nowundo_vl/group_inhibit_ml"] == "0")
-- 8) texte invalide : pas de plantage
ITEMS = { { pos = 60.0, len = 1, notes = "zzz inconnu" } }
PLAY = 0; run(3); POS = 59.5; PLAY = 1; run(40); chk("texte invalide : pas de plantage", true)
print(fails == 0 and "TOUT OK" or ("ECHECS : " .. fails))
