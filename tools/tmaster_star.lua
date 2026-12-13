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

-- 2 dec. : looper VIDE + maitre = grille du cycle du MAITRE. L1 = maitre (gmem[0] = 1, periode 96000 = 2 s a 48 kHz).
local R = { "l2 rec, rec off *2", "l3 rev*", "l4 rec, rec off *", "l5 rec off*", "l6 rec, rec off *2, rev" }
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
-- 1 : rec, rec off *2 sur L2 vide : sortie 2 cycles (4 s) apres le depart du REC (un peu avant)
at_phase(0.30); LOG = {}; fire(1); run(700)
local a, b2 = find(2, 1), find(2, 2)
chk(a and b2 and (b2 - a) > 3.85 and (b2 - a) < 4.0, string.format("rec, rec off *2 : sortie %.3f s apres le depart (attendu ~3.97)", (a and b2) and (b2 - a) or -1))
-- 2 : rev* sur L3 vide : part au prochain cycle du maitre
at_phase(0.30); LOG = {}; local t0 = CLOCK; fire(2); run(300)
local r = find(3, 1)
chk(r and math.abs((r - t0) / 2 - 0.70) < 0.03, string.format("l3 rev* vide : part %.3f cycle plus tard (attendu 0.70)", r and (r - t0) / 2 or -1))
-- 3 : REC qui attend (etat 7) : on compte depuis le vrai depart
WAIT7 = true; at_phase(0.30); LOG = {}; fire(3); run(700)
local a4, b4 = find(4, 1), find(4, 2)
local st = recT[3]
chk(type(st) == "number" and b4 and (b4 - st) > 1.85 and (b4 - st) < 2.0, string.format("REC en attente puis rec off * : sortie %.3f s apres le vrai depart (attendu ~1.97)", (type(st) == "number" and b4) and (b4 - st) or -1))
-- 4 : pas de maitre : immediat
GM[0] = 0; WAIT7 = false; GM[1000 + 4 * 600 + 2] = 1; LOG = {}; local t5 = CLOCK; fire(4); run(50)
local r5 = find(5, 1)
chk(r5 and r5 - t5 < 0.1, "sans maitre : immediat")
-- 5 : rec, rec off *2, rev : rev envoye juste apres la sortie (pas abandonne au bout de 3 s)
GM[0] = 1; at_phase(0.30); LOG = {}; fire(5); run(700)
local s1, s2, s3 = find(6, 1), find(6, 2), find(6, 3)
local c3; for _, e in ipairs(LOG) do if e[1] == 6 then c3 = e[2] end end
chk(s2 and s3 and c3 == 4 and s3 - s2 < 0.1 and (s2 - s1) > 3.85, string.format("rec, rec off *2, rev : rev %.3f s apres la sortie", (s2 and s3) and (s3 - s2) or -1))
print(ok and "TOUT OK" or "ECHECS")
