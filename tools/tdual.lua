-- 9 dec. : Knob DOUBLE (push tenu = 2e parametre). Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open(\"../../../tools/tdual.lua\").read())"
local EXT, GM, FIRED = {}, {}, {}
reaper = setmetatable({ GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  time_precise = function() return 10 end, gmem_read = function(i) return GM[i] or 0 end, gmem_write = function(i, v) GM[i] = v; FIRED[#FIRED + 1] = i .. "=" .. v end },
  { __index = function() return function() return 0 end end })
local src = io.open("twisterinoutreset.lua"):read("*a")
local a = src:find("CU_KNOBS = {", 1, true)
local b = src:find("-- Page 8 : affichage", a, true)
VL_SEC = "nowundo_vl"
clamp = function(v, x, y) return math.max(x, math.min(y, v)) end
read_fb = function(s, o) return GM[1000 + (s - 1) * 600 + o] or 0 end
gbase = function(s, p) return 1000 + (s - 1) * 600 + (p - 1) * 200 end
active_part = function() return 1 end
sel_looper = function() return 2 end
looper_alive = function() return true end
page_targets = function() return { 2 } end
local chunk = src:sub(a, b - 1):gsub("\nlocal CU = ", "\nCU = ")
assert(load(chunk, "=tw"))()
EXT["NowUndo_MIDILearn/custom"] = "b5=dub_ad;b6=beat_rep"
EXT["nowundo_vl/tw_cu_sub"] = "1"
CU.page_cells = function() return CU.cells() end
CU.write = CU.write
local ok_all = true
local function chk(c, m) print((c and "OK  " or "ECHEC ") .. m); ok_all = ok_all and c end
-- knob 1 = pitch, push tenu = speed ; push 1 = dub_ad ; gate coche sur 0 (doit etre ignore)
EXT["NowUndo_MIDILearn/custom"] = "k0=pitch;b0=dub_ad"
EXT["NowUndo_MIDILearn/customs"] = "s0=speed"
EXT["NowUndo_MIDILearn/customg"] = "0"
EXT["nowundo_vl/tw_cu_sub"] = "1"
local W = {}
CU.set_group = function(k, idx, n) W[#W + 1] = k[1] .. "@" .. idx end
local C = CU.cells()
local c = C["0,0"]
chk(c.label ~= nil and rawget(c, "sec") ~= nil, "case double creee (libelle " .. tostring(c.label) .. ")")
local l0 = c.label
c.set(nil, 0.5); chk(W[#W] == "pitch@0", "sans push : tourne le principal (" .. tostring(W[#W]) .. ")")
chk(CU.hold_press(0, 7) == true, "appui retenu (pas de push tout de suite)")
local C2 = CU.cells()["0,0"]
chk(C2.label ~= l0, "pendant l'appui : libelle du 2e (" .. tostring(C2.label) .. ")")
C2.set(nil, 0.3); chk(W[#W] == "speed@200", "push tenu : tourne le 2e (" .. tostring(W[#W]) .. ")")
chk(CU.btn_release(0, 7) == nil, "relache apres avoir tourne : pas de push")
chk(CU.cells()["0,0"].label == l0, "apres : libelle du principal")
FIRED = {}
CU.hold_press(0, 7)
chk(CU.btn_release(0, 7) == "tap", "tape sans tourner : push au relachement")
chk(#FIRED == 0, "gate ignore sur le knob double")
CU.cells()["0,0"].push(); chk(table.concat(FIRED, " ") == "1649=0 1648=39", "push = Dub A/D (" .. table.concat(FIRED, " ") .. ")")
chk(CU.hold_press(0, 1) == false, "autre page : pas de push tenu")
EXT["NowUndo_MIDILearn/customs"] = ""; CU.t = -10
chk(rawget(CU.cells()["0,0"], "sec") == nil and CU.hold_press(0, 7) == false, "2e vide : knob normal")
CU.mod_cell = function(n) return { label = "P10 #" .. n, get = function() return 0 end, set = function() end } end
EXT["NowUndo_MIDILearn/customs"] = "s0=mod_depth"; CU.t = -10
chk(CU.cells()["0,0"].sec ~= nil, "2e = Modulation (Profondeur) accepte")
print(ok_all and "TOUT OK" or "ECHECS")
