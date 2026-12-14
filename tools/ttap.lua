-- Banc des rushes tap / rtempo (tap tempo -> REAPER, MSV3 se fie au tempo de REAPER). Usage : python3 tools/luarun.py tools/ttap.lua NowUndo/Scripts/V3.21/NowUndo_Scenario.lua
-- (base : startsync) (Start Sync du MSV3, faux FX). Usage : python3 tools/luarun.py tools/tstartsync.lua NowUndo/Scripts/V3.21/NowUndo_Scenario.lua
-- Test de l'interrupteur A / D en toggle (V3.27). Usage : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path=\"NowUndo/Scripts/V3.21/NowUndo_Scenario.lua\"; l.execute(open(\"tools/trush_ad.lua\").read())"
GM = {}; CLOCK = 100.0
local EXT = {}
local function gr(i) return GM[i] or 0 end
local LOOP
reaper = setmetatable({
  gmem_attach = function() end, gmem_read = function(i) return gr(i) end, gmem_write = function(i, v) GM[i] = v end,
  time_precise = function() return CLOCK end,
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  HasExtState = function(s, k) return EXT[s .. "/" .. k] ~= nil end,
  GetResourcePath = function() return "/nonexistent" end, get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function(f) LOOP = f end, atexit = function() end,
  JS_Window_Find = function() return nil end, GetOS = function() return "Win64" end, EnumerateFiles = function() return nil end, file_exists = function() return false end,
}, { __index = function() return function() return 0 end end })

PARAMS = { [6] = 0, [9] = -1, [10] = 0 }
BPM = nil
reaper.SetCurrentBPM = function(p, b) BPM = b end
reaper.CountTracks = function() return 1 end
reaper.GetTrack = function() return "T" end
reaper.GetMasterTrack = function() return "M" end
reaper.TrackFX_GetCount = function(tr) return tr == "T" and 1 or 0 end
reaper.TrackFX_GetFXName = function() return true, "JS: master_synchro" end
reaper.TrackFX_GetNamedConfigParm = function() return false, "" end
reaper.TrackFX_GetNumParams = function() return 11 end
reaper.TrackFX_GetParamName = function(tr, f, p) return true, (p == 6) and "Start Sync (wait grid before REC)" or ((p == 9) and "Auto-Tempo : temps forces (0 = Auto)" or ((p == 10) and "Auto-Tempo : se fier au tempo de REAPER" or ("p" .. p))) end
reaper.TrackFX_GetParam = function(tr, f, p) return PARAMS[p] or 0 end
reaper.TrackFX_SetParam = function(tr, f, p, v) PARAMS[p] = v; if p == 10 then GM[920] = v end end
gfx = setmetatable({ w = 800, h = 600, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 8 * #tostring(t), 12 end
gfx.texth = 12
for _, k in ipairs({ 'mouse_wheel', 'mouse_hwheel', 'x', 'y', 'r', 'g', 'b', 'a', 'a2', 'mode', 'clear', 'dest', 'ext_retina' }) do gfx[k] = 0 end
local R = { "tap", "tap 120", "rtempo", "rtempo off", "rtempo on", "tap 500" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "", t, 0, 0, 0 }, "\t") end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
EXT["nowundo_vl/sel_looper"] = "2"
local LOG = {}
for i = 0, 7 do
  GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 2; GM[b + 46] = 96000; GM[b + 45] = 96000
end
GM[6003] = 1; GM[6005] = 1; GM[6004] = 2; GM[6008] = 2     -- groupe 1 = L3, L5 ; groupe 2 = L4, L8
local function jsfx()
  for i = 0, 7 do
    local b = 1000 + i * 600
    local c = gr(b + 48)
    if c > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":cmd" .. c; GM[b + 48] = 0 end
    local p = gr(b + 180)
    if p > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":par" .. p .. "=" .. gr(b + 181); if p == 67 then GM[b + 159] = gr(b + 181) end; GM[b + 180] = 0 end
    local e = gr(b + 160)
    if e > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":edit" .. e; GM[b + 160] = 0 end
  end
end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; jsfx(); if LOOP then LOOP() end end end
run(5)
local function show(tag)
  print(string.format("%-22s on=[%s]  +159 L2=%d L5=%d", tag, EXT["NowUndo_Macros/on"] or "", gr(1000 + 600 + 159), gr(1000 + 4 * 600 + 159)))
end
local fails=0
local function chk(l, ok) if not ok then fails=fails+1 end print(ok and "OK  " or "FAUX", l) end
local function press(n) EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t2\t%.3f\t\n", n, CLOCK); run(25) end
local function knob(n, x) EXT["NowUndo_Scn/cx_" .. n] = string.format("%.4f", x); run(6) end
press(1); CLOCK = CLOCK; chk("1er tap : pas de tempo", BPM == nil)
CLOCK = CLOCK + 0.5; press(1); chk("2 taps a ~1,25 s -> ~48 BPM (" .. tostring(BPM) .. ")", BPM and math.abs(BPM - 48) < 4)
press(2); chk("tap 120 -> 120", BPM == 120)
press(3); chk("rtempo bascule -> ON", PARAMS[10] == 1)
press(4); chk("rtempo off -> OFF", PARAMS[10] == 0)
press(5); chk("rtempo on -> ON", PARAMS[10] == 1)
chk("pad rtempo allume (lit) quand actif : " .. (EXT["NowUndo_Macros/on"] or ""), (EXT["NowUndo_Macros/on"] or ""):find("3", 1, true) ~= nil or (EXT["NowUndo_Macros/lit"] or ""):find("3", 1, true) ~= nil)
BPM = nil; press(6); chk("tap 500 refuse", BPM == nil)
print(fails == 0 and "TOUT OK" or (fails.." echec(s)"))
