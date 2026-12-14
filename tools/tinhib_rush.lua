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
local R = { "inhib", "inhib on", "inhib off", "inhib", "inhib", "inhib zzz" }
local TG = { [4] = "t", [5] = "g" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, TG[n] == "t" and 1 or 0, 0, TG[n] == "g" and 1 or 0 }, "\t") end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
for i = 0, 7 do GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 2 end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; if LOOP then LOOP() end end end
run(5)
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function fire(n, gst) EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t\t%.3f\t%s\n", n, CLOCK, gst); run(25) end
local function inh() return EXT["nowundo_vl/group_inhibit_ml"] end
fire(1, ""); ck(inh() == "1", "inhib (normal) : bascule -> on (" .. tostring(inh()) .. ")")
fire(1, ""); ck(inh() == "0", "inhib (normal) : re-bascule -> off (" .. tostring(inh()) .. ")")
fire(2, ""); ck(inh() == "1", "inhib on")
fire(3, ""); ck(inh() == "0", "inhib off")
fire(5, "on"); ck(inh() == "1", "GATE appui -> on")
fire(5, "off"); ck(inh() == "0", "GATE relachement -> off")
fire(4, ""); ck(inh() == "1", "TOGGLE 1er appui -> on")
fire(4, ""); ck(inh() == "0", "TOGGLE 2e appui -> off")
fire(6, ""); ck(inh() == "0", "valeur inconnue : rien")
-- pad « allume » a tort (etat reel OFF) : l'appui suivant doit ALLUMER l'inhibe, pas rester sur OFF
EXT["nowundo_vl/group_inhibit_ml"] = "0"; fire(4, ""); ck(inh() == "1", "toggle : etat reel OFF, appui -> ON (" .. tostring(inh()) .. ")")
EXT["nowundo_vl/group_inhibit_ml"] = "0"; fire(4, ""); ck(inh() == "1", "pad decale (reel OFF alors que le pad se croit ON) : l'appui rallume (" .. tostring(inh()) .. ")")
fire(4, ""); ck(inh() == "0", "puis eteint")
-- allumage du pad toggle (ExtState NowUndo_Macros/on = ids allumes) : suit l'etat REEL
local function lit() return (EXT["NowUndo_Macros/on"] or ""):find("4", 1, true) ~= nil end
EXT["nowundo_vl/group_inhibit_ml"] = "0"; run(20); ck(not lit(), "inhibe OFF : pad eteint (" .. tostring(EXT["NowUndo_Macros/on"]) .. ")")
EXT["nowundo_vl/group_inhibit_ml"] = "1"; run(20); ck(lit(), "inhibe ON (change ailleurs) : pad allume (" .. tostring(EXT["NowUndo_Macros/on"]) .. ")")
fire(4, ""); run(20); ck(inh() == "0" and not lit(), "appui : OFF et pad ETEINT (" .. tostring(inh()) .. " / " .. tostring(EXT["NowUndo_Macros/on"]) .. ")")
fire(4, ""); run(20); ck(inh() == "1" and lit(), "appui : ON et pad allume")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
