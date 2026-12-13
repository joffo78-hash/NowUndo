-- 9 dec. : rush xgrid (grille de sortie du REC synchro = slider 6 « Exit Grid » du MSV3).
-- Usage : cd tools && python3 luarun.py txgrid_rush.lua ../NowUndo/Scripts/V3.21/NowUndo_Scenario.lua
GM = {}; CLOCK = 100.0; MS = { [5] = 0 }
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
  JS_Window_Find = function() return nil end,
  CountTracks = function() return 2 end, GetTrack = function(_, i) return { i = i } end, GetMasterTrack = function() return { i = -1 } end,
  TrackFX_GetCount = function(tr) return tr.i == 1 and 1 or 0 end,
  TrackFX_GetNamedConfigParm = function(tr, f, k) if k == "fx_ident" then return true, "NowUndo/aMSV3_local" end return false, "" end,
  TrackFX_GetFXName = function() return true, "JS: Synchro locale" end,
  TrackFX_GetNumParams = function() return 10 end,
  TrackFX_GetParamName = function(_, _, p) return true, p == 5 and "Exit Grid (Loop Sync)" or ("P" .. p) end,
  TrackFX_GetParam = function(_, _, p) return MS[p] or 0 end,
  TrackFX_SetParam = function(_, _, p, v) MS[p] = v; return true end, GetOS = function() return "Win64" end, EnumerateFiles = function() return nil end, file_exists = function() return false end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 8 * #tostring(t), 12 end
gfx.texth = 12
for _, k in ipairs({ 'mouse_wheel', 'mouse_hwheel', 'x', 'y', 'r', 'g', 'b', 'a', 'a2', 'mode', 'clear', 'dest', 'ext_retina' }) do gfx[k] = 0 end
local R = { "xgrid beat", "xgrid 1/8", "xgrid tri", "xgrid 1/16", "xgrid bar", "xgrid", "xgrid 1/16", "xgrid zzz" }
local TG = { [7] = "g" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, TG[n] == "t" and 1 or 0, 0, TG[n] == "g" and 1 or 0 }, "\t") end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
local LOG = {}
for i = 0, 7 do
  GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 2; GM[b + 46] = 96000; GM[b + 45] = 96000
end
GM[6003] = 1; GM[6005] = 1; GM[6004] = 2; GM[6008] = 2     -- groupe 1 = L3, L5 ; groupe 2 = L4, L8
local function jsfx()
  GM[99] = MS[5] or 0
  for i = 0, 7 do
    local b = 1000 + i * 600
    local c = gr(b + 48)
    if c > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":cmd" .. c .. (c == 47 and ("/" .. gr(b + 49)) or ""); GM[b + 48] = 0 end
    local p = gr(b + 180)
    if p > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":par" .. p .. "=" .. gr(b + 181); if p == 67 then GM[b + 159] = gr(b + 181) end; GM[b + 180] = 0 end
    local e = gr(b + 160)
    if e > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":edit" .. e; GM[b + 160] = 0 end
  end
end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; jsfx(); if LOOP then LOOP() end end end
run(5)
local function fire(n, t, onoff)
  LOG = {}
  EXT["NowUndo_VLcmd/q"] = ""
  EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t\t%.3f\t%s\n", n, CLOCK, onoff)
  run(25)
  local q = (EXT["NowUndo_VLcmd/q"] or ""):gsub("\t[%d%.]+\n", " ")
  local msg = EXT["NowUndo_Scn/last_err"] or ""
  print(string.format("%-28s %-4s -> %s %s", t, onoff, table.concat(LOG, " "), q ~= "" and ("[Launchpad: " .. q .. "]") or ""))
end

local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local want = { 1, 2, 3, 4, 0, 1 }
for n = 1, 6 do fire(n, R[n], "on"); ck(MS[5] == want[n], R[n] .. " -> grille " .. tostring(MS[5])) end
fire(7, "xgrid 1/16 (gate) appui", "on"); ck(MS[5] == 4, "gate appui : 1/16 (" .. tostring(MS[5]) .. ")")
fire(7, "xgrid 1/16 (gate) relache", "off"); ck(MS[5] == 1, "gate relache : grille d'avant (beat) (" .. tostring(MS[5]) .. ")")
fire(8, "xgrid zzz", "on"); ck(MS[5] == 1, "valeur inconnue : rien ne change")
-- exclusivite : 5 pads en mode toggle, un seul allume (celui de la grille du MSV3)
local R2 = { "xgrid bar", "xgrid beat", "xgrid 1/8", "xgrid tri", "xgrid 1/16" }
lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R2) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, 1, 0, 0 }, "\t") end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n"); EXT["NowUndo_Macros/rev"] = "bench2"
MS[5] = 0; run(40)
local function lit()
  local o = {}
  for id in (EXT["NowUndo_Macros/on"] or ""):gmatch("%d+") do o[#o + 1] = tonumber(id) end
  table.sort(o); return table.concat(o, ",")
end
print("allumes au depart :", lit()); ck(lit() == "1", "depart : seul bar allume (" .. lit() .. ")")
for _, n in ipairs({ 3, 5, 2, 4 }) do
  fire(n, R2[n], "on"); run(10); ck(MS[5] == n - 1 and lit() == tostring(n), R2[n] .. " : grille " .. tostring(MS[5]) .. ", allumes " .. lit())
end
fire(4, "xgrid tri (2e appui = toggle off)", "off"); run(10); ck(MS[5] == 1 and lit() == "2", "toggle off : retour beat, allumes " .. lit())
-- pads en mode NORMAL poses sur le Launchpad (cases 1..5) : seul celui de la grille active est publie (jeton id@case)
lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R2) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, 0, 0, 0 }, "\t") end
for n = 1, 5 do lines[#lines + 1] = "L\t" .. n .. "\t" .. n .. "\tn" end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n"); EXT["NowUndo_Macros/rev"] = "bench3"
run(20); print("normal, allumes :", EXT["NowUndo_Macros/on"])
ck(EXT["NowUndo_Macros/on"] == "2@2", "pads normaux : seul beat (2@2) allume")
fire(5, "xgrid 1/16 (normal)", "on"); run(10); ck(MS[5] == 4 and EXT["NowUndo_Macros/on"] == "5@5", "normal 1/16 : allumes " .. EXT["NowUndo_Macros/on"])
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
