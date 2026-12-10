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
local R = { "l1 fb 0.2..0.9, l2 pitch 0..12", "l3 cloud, cdens 1..0.3", "l1 out 0.5..1", "smix 0..1, cmix 0..1, brmix 0..1", "par36 0..1, cloudmix 0..1", "rev", "pitch next", "pitch prev", "speed next", "speed prev", "sync", "sync off", "unsync", "syncall on", "syncall" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, 0, 0, 0 }, "\t") end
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
    local e = gr(b + 160); if e > 0 then LOG[#LOG + 1] = string.format("L%d:edit%d(%s,%s)", i + 1, e, tostring(gr(b+161)), tostring(gr(b+162))); GM[b + 160] = 0 end
  end
end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; jsfx(); if LOOP then LOOP() end end end
run(5)
local fails = 0
local function chk(l, ok) if not ok then fails = fails + 1 end; print(ok and "OK  " or "FAUX", l) end
local function has(p) local s = table.concat(LOG, " "); return s:find(p, 1, true) ~= nil, s end
-- 1) knob du rush 1 a 50 % : fdbk 0.55 et pitch 6
LOG = {}; EXT["NowUndo_Scn/cx_1"] = "0.0"; run(3); LOG = {}
EXT["NowUndo_Scn/cx_1"] = "0.5"; run(4)
local ok1, s1 = has("L1:par19=0.550"); local ok2 = has("L2:par69=6.000")
chk("knob 50 % -> L1 fdbk 0.55 + L2 pitch 6 : " .. s1, ok1 and ok2)
-- 2) rush 2 : le knob ne relance PAS 'cloud', seulement size ; la cible l3 est gardee
LOG = {}; EXT["NowUndo_Scn/cx_2"] = "0"; run(3); LOG = {}
EXT["NowUndo_Scn/cx_2"] = "1"; run(4)
local _, s2 = has("x")
chk("knob rush 2 -> seulement size sur L3, pas de cmd cloud : " .. s2, s2:find("L3:par") ~= nil and s2:find("cmd") == nil)
-- 3) declenchement du rush 2 (push / pad) : cloud + size a la valeur du knob
LOG = {}; EXT["NowUndo_Scn/mcr"] = string.format("2\t\t%.3f\t\n", CLOCK); run(10)
local _, s3 = has("x")
chk("declenchement rush 2 -> cloud + size : " .. s3, s3:find("L3:cmd7") ~= nil and s3:find("L3:par") ~= nil)
-- 4) knob qui tourne vite : pas d'accumulation (derniere valeur gagne)
LOG = {}
for k = 1, 10 do EXT["NowUndo_Scn/cx_1"] = string.format("%.2f", k / 10); CLOCK = CLOCK + 0.03; if LOOP then LOOP() end end
run(4)
local last; for _, e in ipairs(LOG) do local v = e:match("^L1:par19=([%d%.]+)") if v then last = tonumber(v) end end
chk("rotation rapide -> derniere valeur fdbk 0.9 : " .. tostring(last), last and math.abs(last - 0.9) < 0.002)
-- 5) rush 3 : out sur une plage (edit 2)
LOG = {}; EXT["NowUndo_Scn/cx_3"] = "0"; run(3); LOG = {}; EXT["NowUndo_Scn/cx_3"] = "0.5"; run(4)
local _, s5 = has("x"); chk("out 0.5..1 a 50 % -> edit2 : " .. s5, s5:find("L1:edit2") ~= nil)
-- 6) rush 4 : dry/wet slicer + cloud + beat repeat ensemble (selection = L2)
LOG = {}; EXT["NowUndo_Scn/cx_4"] = "0"; run(3); LOG = {}; EXT["NowUndo_Scn/cx_4"] = "0.5"; run(4)
local ok61 = has("L2:par61=0.500"); local ok36 = has("L2:par36=0.500"); local ok60, s6 = has("L2:par60=0.500")
chk("smix + cmix + brmix a 50 % -> 61 / 36 / 60 = 0.5 : " .. s6, ok61 and ok36 and ok60)
-- 6b) rush 5 : reglage libre p36 + alias cloudmix
LOG = {}; EXT["NowUndo_Scn/cx_5"] = "0"; run(3); LOG = {}; EXT["NowUndo_Scn/cx_5"] = "0.5"; run(4)
local _, s6b = has("x"); print("EXT err", EXT["NowUndo_Macros/set"]:match("p36[^\n]*") or "?", tostring(EXT["NowUndo_Scn/mtx_err"])); chk("p36 + cloudmix a 50 % : " .. s6b, s6b:find("L2:par36=0.500") ~= nil)
-- 7) Ctrl+V dans la fenetre d'edition
local ED = SCN_TEST.ED
ED.on = true; ED.text = "a "; ED.cur = 2; ED.sug = {}; ED.si = 1
ED.key(22)
chk("Ctrl+V colle (retours a la ligne -> virgule) : [" .. ED.text .. "]", ED.text == "a smix 0..1, cmix 0..1" and ED.cur == #ED.text)
-- 7b) allumage automatique publie (rush 6 = rev ; looper 2 en reverse)
for part = 0, 2 do GM[1000 + 1 * 600 + part * 200 + 17] = 1 end
run(12)
chk("lit publie : " .. tostring(EXT["NowUndo_Macros/lit"]), (("," .. (EXT["NowUndo_Macros/lit"] or "") .. ","):find(",6,", 1, true)) ~= nil)
for part = 0, 2 do GM[1000 + 1 * 600 + part * 200 + 17] = 0 end
run(12)
chk("lit retire : " .. tostring(EXT["NowUndo_Macros/lit"]), (("," .. (EXT["NowUndo_Macros/lit"] or "") .. ","):find(",6,", 1, true)) == nil)
-- 7c) pas suivant / precedent (rushes 7..10)
for k, want in ipairs({ "L2:cmd54", "L2:cmd54", "L2:cmd55", "L2:cmd55" }) do
  LOG = {}; EXT["NowUndo_Scn/mcr"] = string.format("%d\t\t%.3f\t\n", 6 + k, CLOCK); run(8)
  local ok, sl = has(want); chk("rush " .. (6 + k) .. " -> " .. want .. " : " .. sl, ok)
end
-- 7d) sync : bascule / on / off (rushes 11..15)
for k, want in ipairs({ "sync_tog", "sync_off", "sync_off", "sync_all_on", "sync_all_tog" }) do
  EXT["NowUndo_VLcmd/q"] = ""; EXT["NowUndo_Scn/mcr"] = string.format("%d\t\t%.3f\t\n", 10 + k, CLOCK); run(8)
  local q = EXT["NowUndo_VLcmd/q"] or ""
  chk("rush " .. (10 + k) .. " -> " .. want .. " : " .. q:gsub("\n", " "), q:find(want .. "\t", 1, true) ~= nil)
end
-- 7e) bouton du Dashboard (file mtx : ligne ecrite) « sync » -> bascule
EXT["NowUndo_VLcmd/q"] = ""; EXT["NowUndo_Scn/mtx"] = string.format("sync\t%.3f\t\tn\n", CLOCK); run(8)
chk("mtx sync -> sync_tog : " .. (EXT["NowUndo_VLcmd/q"] or ""):gsub("\n", " "), (EXT["NowUndo_VLcmd/q"] or ""):find("sync_tog", 1, true) ~= nil)
-- 8) mode AUTO : bascule seulement si la fonction a un etat
local Hh = SCN_TEST.H
local function am(t) return Hh._auto_mode({ text = t }) end
chk("go t11 = twpage_11", Hh._go("go t11") == "twpage_11")
chk("go t12 refuse", Hh._go("go t12") == nil)
chk("auto : clear = n", am("clear") == "n")
chk("auto : l2 clear = n", am("l2 clear") == "n")
chk("auto : e1 = t", am("e1") == "t")
chk("auto : fx1 = t", am("fx1") == "t")
chk("auto : rev = t", am("rev") == "t")
chk("auto : all a = t", am("all a") == "t")
chk("auto : suite d'actions = n", am("rec, rec off *2") == "n")
chk("auto : plage continue = n", am("l1 fb 0.2..0.9") == "n")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
