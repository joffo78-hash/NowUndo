-- 7 dec. : rush inhib (DROP du Launchpad) : drop = bascule, drop on / off, GATE = ON a l appui / OFF au relachement.
-- Usage : cd tools && python3 luarun.py tdrop_rush.lua ../NowUndo/Scripts/V3.21/NowUndo_Scenario.lua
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
local R = { "pan 0.5", "l2 pan -25%", "in3 pan -1", "all pan 0", "pan -1..1", "pan 2" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, 0, 0, 0 }, "\t") end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
for i = 0, 7 do GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 2 end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; if LOOP then LOOP() end end end
run(5)
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function Q() return (EXT["NowUndo_VLcmd/q"] or ""):gsub("\t[%d%.]+\n", " ") end
local function fire(n) EXT["NowUndo_VLcmd/q"] = ""; EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t\t%.3f\t\n", n, CLOCK); run(25); return Q() end
EXT["nowundo_vl/sel_looper"] = "3"; EXT["nowundo_vl/sel_kind"] = "l"; EXT["nowundo_vl/sel_in"] = "5"
local q = fire(1); ck(q == "pan_l_3_1500 ", "looper choisi pan 0.5 -> " .. q)
EXT["nowundo_vl/sel_kind"] = "in"
q = fire(1); ck(q == "pan_in_5_1500 ", "entree 5 choisie -> " .. q)
EXT["nowundo_vl/sel_kind"] = "l"
q = fire(2); ck(q == "pan_l_2_750 ", "l2 pan -25% -> " .. q)
q = fire(3); ck(q == "pan_in_3_0 ", "in3 pan -1 -> " .. q)
q = fire(4); ck(select(2, q:gsub("pan_l_", "")) == 8 and q:find("pan_l_8_1000", 1, true), "all pan 0 -> " .. q)
print("rush continu -1..1 ->", (fire(5)))
q = fire(6); ck(q:find("pan_l_3_2000", 1, true) ~= nil, "pan 2 -> borne a 1 : " .. q)
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
