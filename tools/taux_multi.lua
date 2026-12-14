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
local R = { "l1 aux1/4 off", "l1 aux1.2 0.5", "l1 aux1/4 cut", "l1 e1/4 off", "l1 fx 1.3 off", "l1 aux1/9 off", "l1 aux2/3 -6db", "l1 aux1-2 on", "l1 aux1 0.5", "l1 aux1.3.4 off", "in1 aux1/2 0.5", "l3 from aux1/2", "l2 from aux1.3 off", "all fx off", "l1 fx on", "l1 fx 2 off", "fx off", "e2 off" }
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
local want = {
  "aux_l_1_1_off aux_l_1_2_off aux_l_1_3_off aux_l_1_4_off ",
  "aux_l_1_1_500 aux_l_1_2_500 ",
  "aux_l_1_1_off aux_l_1_2_off aux_l_1_3_off aux_l_1_4_off ",
}
for n, w in ipairs(want) do local q = fire(n); ck(q == w, R[n] .. " -> " .. q) end
local q = fire(4); print("e1/4 off ->", q)
q = fire(5); print("fx 1.3 off ->", q)
q = fire(6); ck(q == "", "aux1/9 : refuse (" .. q .. ")")
q = fire(7); ck(q:find("aux_l_1_2_", 1, true) and q:find("aux_l_1_3_", 1, true) and not q:find("aux_l_1_1", 1, true), "aux2/3 -6db : " .. q)
q = fire(8); ck(q:find("aux_l_1_1_on", 1, true) and q:find("aux_l_1_2_on", 1, true), "aux1-2 on : " .. q)
q = fire(9); ck(q == "aux_l_1_1_500 ", "aux1 0.5 intact : " .. q)
q = fire(10); ck(q:find("_1_1_") and q:find("_1_3_") and q:find("_1_4_") and not q:find("_1_2_"), "aux1.3.4 : " .. q)
q = fire(11); print("in1 aux1/2 0.5 ->", q)
q = fire(12); ck(q:find("auxrx_3_1_on",1,true) and q:find("auxrx_3_2_on",1,true), "from aux1/2 : " .. q)
q = fire(13); ck(q:find("auxrx_2_1_off",1,true) and q:find("auxrx_2_3_off",1,true) and not q:find("_2_2_",1,true), "from aux1.3 off : " .. q)
q = fire(14); ck(q:find("fx_1_1_off",1,true) and q:find("fx_8_4_off",1,true), "all fx off : " .. q)
q = fire(15); ck(q == "fx_1_1_on fx_1_2_on fx_1_3_on fx_1_4_on ", "l1 fx on : " .. q)
q = fire(16); ck(q == "fx_1_2_off ", "l1 fx 2 off intact : " .. q)
q = fire(17); print("fx off (sans cible) ->", q, EXT["NowUndo_Scn/err"] or "")
q = fire(18); print("e2 off (sans cible) ->", q)
-- allumage : toutes les aux de la liste doivent etre dans l'etat voulu
for a = 1, 4 do GM[6100 + a - 1] = 0.5 end
EXT["NowUndo_Macros/set"] = EXT["NowUndo_Macros/set"]
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
