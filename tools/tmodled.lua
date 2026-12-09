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
SCN_TEST = true
local lines = { "NOWUNDO_MACROS 1", table.concat({ "M", 1, 0, "SIDE", "mside", 0, 0, 0 }, "\t"), table.concat({ "M", 2, 0, "LFO", "mlfo 2hz", 0, 0, 0 }, "\t"), "L\t1\t1\tn", "L\t2\t2\tn", "P\t1\tr" }
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; if LOOP then LOOP() end end end
run(10)
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function on() return EXT["NowUndo_Macros/on"] or "" end
EXT["nowundo_vl/mod_state"] = ""; EXT["nowundo_vl/mside_armed"] = ""; run(10)
ck(on() == "", "mside / mlfo (mode normal), rien de module : pads eteints (" .. on() .. ")")
EXT["nowundo_vl/mod_state"] = "side"; run(10); ck(on():find("1@1", 1, true) ~= nil, "side-chain actif : pad mside allume (" .. on() .. ")")
EXT["nowundo_vl/mod_state"] = "lfo"; run(10); ck(on():find("2@2", 1, true) ~= nil and not on():find("1@1", 1, true), "LFO actif : pad mlfo allume, mside eteint (" .. on() .. ")")
EXT["nowundo_vl/mod_state"] = ""; EXT["nowundo_vl/mside_armed"] = "l1"; run(10); ck(on():find("1@1", 1, true) ~= nil, "mside ARME : pad allume (" .. on() .. ")")
EXT["nowundo_vl/mside_armed"] = ""; run(10); ck(on() == "", "mside sorti : pad eteint (" .. on() .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
