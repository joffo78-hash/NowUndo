-- Quantisation * des rushes (V3.27) : *, *1/4, *2, reverse, 1er REC. Usage : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path=\"NowUndo/Scripts/V3.21/NowUndo_Scenario.lua\"; l.execute(open(\"tools/tstar.lua\").read())"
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

-- 9 dec. : rec*, rec off*2, rev*3 (chaque * attend son tour). Banc : on remplace le texte du rush 5 (L6).
-- 2 dec. : looper VIDE + maitre = grille du cycle du MAITRE. L1 = maitre (gmem[0] = 1, periode 96000 = 2 s a 48 kHz).
local R = { "l2 rec, rec off *2", "l3 rev*", "l4 rec, rec off *", "l5 rec off*", "l6 rec*, rec off*2, rev*3", "l7 rec*, rec off*2, rev*3" }
local lines = { "NOWUNDO_MACROS 1" }
for n, t in ipairs(R) do lines[#lines + 1] = table.concat({ "M", n, 0, "R" .. n, t, 0, 0, 0 }, "\t") end
EXT["NowUndo_Macros/set"] = table.concat(lines, "\n")
local LOG = {}
for i = 0, 7 do
  GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 0; GM[b + 46] = 0; GM[b + 45] = 0; GM[b + 186] = 48000
end
GM[1000 + 2] = 2; GM[1000 + 46] = 96000; GM[1000 + 45] = 96000
GM[0] = 1; GM[2] = 96000
local T0 = CLOCK
local function phase() return ((CLOCK - T0) / 2.0) % 1 end
local WAIT7 = false
local recT = {}
function jsfx()
  GM[3] = phase() * 96000; GM[1000 + 47] = phase() * 100
  for i = 0, 7 do
    local b = 1000 + i * 600
    local c = GM[b + 48] or 0
    if c > 0 then
      LOG[#LOG + 1] = { i + 1, c, CLOCK }; GM[b + 48] = 0
      if c == 1 then
        if GM[b + 2] == 0 then
          if WAIT7 then GM[b + 2] = 7; recT[i] = "w" else GM[b + 2] = 1; recT[i] = CLOCK end
        elseif GM[b + 2] == 1 then GM[b + 2] = 8 end
      end
    end
    if recT[i] == "w" and phase() < 0.02 then GM[b + 2] = 1; recT[i] = CLOCK end
  end
end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.01; jsfx(); if LOOP then LOOP() end end end
run(5)
local function at_phase(p) while math.abs(phase() - p) > 0.006 do run(1) end end
local function fire(n) EXT["NowUndo_Scn/mcr"] = (EXT["NowUndo_Scn/mcr"] or "") .. string.format("%d\t\t%.3f\t\n", n, CLOCK) end
local ok = true
local function chk(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then ok = false end end
local function find(l, nth) local k = 0; for _, e in ipairs(LOG) do if e[1] == l then k = k + 1; if k == nth then return e[3] end end end end
GM[0] = 1; at_phase(0.30); LOG = {}; fire(5); run(1500)
local c1, c2, c4
for _, e in ipairs(LOG) do if e[1] == 6 then if e[2] == 1 then if not c1 then c1 = e[3] else c2 = e[3] end elseif e[2] == 4 then c4 = e[3] end end end
local ok = true
local function chk(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then ok = false end end
chk(c1 and c2 and c2 - c1 > 3.8, string.format("rec*, rec off*2, rev*3 : rec off %.2f s apres le rec (attendu ~3.9)", (c1 and c2) and c2 - c1 or -1))
chk(c4 and c2 and c4 >= c2, string.format("rev*3 part APRES la sortie (%.2f s apres), pas avec rec*", (c4 and c2) and c4 - c2 or -1))
print(ok and "TOUT OK" or "ECHECS")
