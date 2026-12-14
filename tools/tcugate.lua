-- 9 dec. : Push Custom en GATE (relachement) + Dub A/D. Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open(\"../../../tools/tcugate.lua\").read())"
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
local C = CU.page_cells(7)
print("disp dub_ad (A attendu) :", C["1,1"].disp())
GM[1600 + 159] = 1; print("disp dub_ad (D attendu) :", C["1,1"].disp())
C["1,1"].push(); print("appui :", table.concat(FIRED, " "), "(attendu 1648=39)")
FIRED = {}; CU.btn_release(5, 7); print("relache sans gate :", #FIRED, "(attendu 0)")
EXT["NowUndo_MIDILearn/customg"] = "6,5"
CU.btn_release(5, 7); print("relache avec gate :", table.concat(FIRED, " "), "(attendu 1648=39)")
FIRED = {}; CU.btn_release(5, 1); print("relache page 1 :", #FIRED, "(attendu 0)")
FIRED = {}; CU.btn_release(6, 7); print("relache BR gate :", table.concat(FIRED, " "), "(attendu 1648=33)")
