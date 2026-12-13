-- Banc : toggle sur un pad PERSO de la page 1 (cases 2000+) : l allumage doit etre publie (10 dec.)
SCN_TEST = true
SCN_TEST = true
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
gfx = setmetatable({ w = 800, h = 600, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 8 * #tostring(t), 12 end
gfx.texth = 12
for _, k in ipairs({ 'mouse_wheel', 'mouse_hwheel', 'x', 'y', 'r', 'g', 'b', 'a', 'a2', 'mode', 'clear', 'dest', 'ext_retina' }) do gfx[k] = 0 end
local R = { "a", "all a", "rec, a" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "", t, 0, 0, 0 }, "\t") end
lines[#lines + 1] = "L\t1\t2\tt"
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
local set = EXT["NowUndo_Macros/set"]

show("depart (A)")
print("--- loopers MELANGES (L1, L3, L6 en D, les autres en A), rush « all a » en toggle")
GM[1000 + 159] = 1; GM[1000 + 2 * 600 + 159] = 1; GM[1000 + 5 * 600 + 159] = 1
local function modes() local t = {} for i = 0, 7 do t[#t + 1] = (gr(1000 + i * 600 + 159) > 0.5) and "D" or "A" end return table.concat(t, "") end
print("depart:", modes(), " allume:", EXT["NowUndo_Macros/on"] or "")
local function press(id, cell) EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t2\t%.3f\t%s\t%s\t%d\n", id, CLOCK, "", "t", cell); run(40) end
local function st(tag) print(string.format("%-30s %s  allume=[%s]", tag, modes(), EXT["NowUndo_Macros/on"] or "")) end
print("== pad PERSO de la page 1 (case 2035 = ligne 5, col 3), rush 5 « all d » en toggle, AUCUNE case dans la disposition du Scenario")
EXT["NowUndo_Macros/set"] = "NOWUNDO_MACROS 1\nM\t5\t0\t\tall d\t0\t0\t0\t\t\t"; EXT["NowUndo_Macros/p1o"] = "5,3\tm\t5\tt\t\t"; EXT["NowUndo_Macros/rev"] = "88"; run(10)
for i = 0, 7 do GM[1000 + i * 600 + 159] = 0 end
st("depart")
for k = 1, 4 do press(5, 2035); st("appui " .. k) end
