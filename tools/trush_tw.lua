-- 29 nov. : rushes glisses sur la page 7 du Twister + suppression d'un rush = retire du Twister.
-- Usage : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open('tools/trush_tw.lua').read())"
local fails = 0
local function check(label, ok) if not ok then fails = fails + 1 end print((ok and "OK   " or "FAUX ") .. label) end
-- (1) Twister : on extrait CU.rush_load .. fin de CU.cells du vrai script
local src = io.open("NowUndo/Scripts/V3.21/twisterinoutreset.lua"):read("*a")
local a = src:find("function CU.rx_get", 1, true)
local b = select(2, src:find("  CU.cache = cells\n  return cells\nend", a, true))
local EXT, T = {}, 100
reaper = setmetatable({ time_precise = function() return T end,
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end },
  { __index = function() return function() return 0 end end })
gfx = { w = 300, h = 400, clienttoscreen = function(x, y) return 1000 + x, 200 + y end }
CU = { K = {}, B = {}, FAM = {}, t = -10, cache = {} }
CU.sub = function() return tonumber(EXT["nowundo_vl/tw_cu_sub"] or "") or 1 end
CU.ext = function(sub) return sub == 1 and "custom" or ("custom" .. sub) end
LEARN_EXT = "NowUndo_MIDILearn"
clamp = function(v, x, y) return math.max(x, math.min(y, v)) end
sel_looper = function() return 1 end
local chunk = src:sub(a, b):gsub("local function", "function")
assert(load(chunk))()
EXT["NowUndo_Macros/set"] = "M\t5\t0\tSWEEP\tl1 fb 0.2..0.9\t0\t0\t0\t\nM\t7\t0\tGO\tl1 rec\t0\t0\t0\t"
EXT["NowUndo_Macros/rev"] = "1"
EXT["NowUndo_MIDILearn/custom2"] = "k0=speed;b5=rec"
EXT["nowundo_vl/tw_cu_sub"] = "2"
-- relache a l'ecran (1000 + 20 + 58*1 + 5, 200 + 28 + 72*1 + 5) = knob ligne 1 colonne 1 = idx 5
EXT["NowUndo_Macros/drop_tw"] = string.format("5,7\t%d\t%d\t%.3f", 1000 + 21 + 58 + 5, 200 + 28 + 72 + 5, T)
CU.drop_poll(7, 21, 28, 58, 72)
local raw = EXT["NowUndo_MIDILearn/custom2"]
check("depot : knob 6 = rush 5, push b5 libere (" .. raw .. ")", raw:find("k5=rush_5", 1, true) and not raw:find("b5=", 1, true))
check("depot : 2e rush sur le knob libre suivant", raw:find("k6=rush_7", 1, true) ~= nil)
check("depot : k0 garde", raw:find("k0=speed", 1, true) ~= nil)
check("accuse pour le Scenario", EXT["NowUndo_Macros/drop_tw_ok"] == "page 7b, knob 6")
T = T + 1
local cells = CU.cells()
check("cellule continue = %", cells["1,1"] and cells["1,1"].disp() == "0%")
check("cellule simple = push", cells["1,2"] and cells["1,2"].disp() == "push")
-- hors fenetre : rien, et la demande reste pour le Launchpad
EXT["NowUndo_Macros/drop_tw"] = string.format("5\t%d\t%d\t%.3f", 50, 50, T)
CU.drop_poll(7, 21, 28, 58, 72)
check("hors de la fenetre : demande laissee", EXT["NowUndo_Macros/drop_tw"] ~= "")
-- rush supprime ailleurs : case vide
EXT["NowUndo_Macros/set"] = "M\t7\t0\tGO\tl1 rec\t0\t0\t0\t"; EXT["NowUndo_Macros/rev"] = "2"; T = T + 1
cells = CU.cells()
check("rush supprime : case vide", cells["1,1"] == nil and cells["1,2"] ~= nil)
-- (2) Scenario : H._tw_unassign (extrait)
local s2 = io.open("NowUndo/Scripts/V3.21/NowUndo_Scenario.lua"):read("*a")
local c = s2:find("function H._tw_unassign", 1, true)
local d = s2:find("local function mac_delete", c, true)
H = {}
assert(load(s2:sub(c, d - 1)))()
EXT["NowUndo_MIDILearn/custom"] = "k0=rush_7;b0=rec;k3=rush_9"
H._tw_unassign({ [7] = true })
check("suppression : rush 7 retire de 7a", EXT["NowUndo_MIDILearn/custom"] == "b0=rec;k3=rush_9")
check("suppression : rush 7 retire de 7b", not EXT["NowUndo_MIDILearn/custom2"]:find("rush_7", 1, true))
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
