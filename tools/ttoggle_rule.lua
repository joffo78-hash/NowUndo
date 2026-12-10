-- Banc de la regle des toggles (10 dec.) : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='NowUndo/Scripts/V3.21/NowUndo_Scenario.lua'; l.execute(open('tools/ttoggle_rule.lua').read())"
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
local function st(tag) print(string.format("%-34s %s  allume=[%s]", tag, modes(), EXT["NowUndo_Macros/on"] or "")) end
print("== CAS 1 : « all a » (avec cible), loopers melanges, pad en case 3")
EXT["NowUndo_Macros/set"] = "NOWUNDO_MACROS 1\nM\t5\t0\t\tall a\t0\t0\t0\t\t\t\nL\t3\t5\tt"; EXT["NowUndo_Macros/rev"] = "55"; run(10)
for i = 0, 7 do GM[1000 + i * 600 + 159] = 0 end
GM[1000 + 159] = 1; GM[1000 + 2 * 600 + 159] = 1; GM[1000 + 5 * 600 + 159] = 1; run(10)
st("depart (melanges)")
for k = 1, 4 do press(5, 3); st("appui " .. k) end
print("== CAS 1b : meme pad, L4 change ailleurs pendant qu'il est allume")
press(5, 3); st("appui (allume)"); GM[1000 + 3 * 600 + 159] = 1; run(20); st("L4 passe en D ailleurs")
print("== CAS 2 : « a » SANS cible (selection = L2)")
for i = 0, 7 do GM[1000 + i * 600 + 159] = 0 end
EXT["NowUndo_Macros/set"] = "NOWUNDO_MACROS 1\nM\t1\t0\t\ta\t0\t0\t0\t\t\t\nL\t2\t1\tt"; EXT["NowUndo_Macros/rev"] = "77"; run(10)
st("depart (L2 en A)")
press(1, 2); st("appui 1 (L2 -> allume)")
press(1, 2); st("appui 2 (eteint)")
press(1, 2); st("appui 3 (allume)")
EXT["nowundo_vl/sel_looper"] = "5"; run(20); st("selection -> L5 (en A)")
GM[1000 + 4 * 600 + 159] = 1; run(20); st("L5 passe en D ailleurs")
