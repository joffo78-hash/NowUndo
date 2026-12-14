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
local R = { "rec" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, 0, 0, 0 }, "\t") end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
for i = 0, 7 do GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 2 end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; if LOOP then LOOP() end end end
run(5)
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function inh() return EXT["nowundo_vl/group_inhibit_ml"] end
local nb = #EXT["NowUndo_Macros/set"]
SCN_ED.on, SCN_ED.new, SCN_ED.run, SCN_ED.text = true, true, true, "inhib on"
SCN_ED.close(true); run(10)
ck(inh() == "1", "script 'inhib on' lance via l'editeur (" .. tostring(inh()) .. ")")
ck(not SCN_ED.on and not SCN_ED.run, "editeur ferme, drapeau run retombe")
ck(SCN_H._bg == true, "lancer en direct : la fenetre du Scenario se ferme")
ck(#EXT["NowUndo_Macros/set"] == nb, "rien ajoute a la liste des rushes")
SCN_ED.on, SCN_ED.new, SCN_ED.run, SCN_ED.text = true, true, true, "inhib off"
SCN_ED.close(true); run(10)
ck(inh() == "0", "script 'inhib off' (" .. tostring(inh()) .. ")")
SCN_ED.on, SCN_ED.new, SCN_ED.run, SCN_ED.text = true, true, true, "inhib on"
SCN_ED.close(false); run(10)
ck(inh() == "0", "ANNULER : rien lance")
SCN_H._run_script("zzz inconnu"); ck(inh() == "0", "script invalide : rien lance, pas de plantage")
-- MIDI Learn / clavier : commande "script" de la file NowUndo_Scn/cmd = ouvre la fenetre de saisie
SCN_ED.on, SCN_ED.run = false, false
EXT["NowUndo_Scn/cmd"] = string.format("script\t%.3f\n", CLOCK); run(10)
ck(SCN_ED.on and SCN_ED.run and SCN_ED.new, "commande 'script' : fenetre de script ouverte")
SCN_ED.text = "inhib on"; EXT["NowUndo_Scn/cmd"] = string.format("script\t%.3f\n", CLOCK); run(10)
ck(SCN_ED.text == "inhib on", "2e appui : n'efface pas le texte en cours")
SCN_ED.close(false)
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
