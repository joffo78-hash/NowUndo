-- Banc In/Out modulables : numero de parametre (slider 61 absent) (5 dec.) : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='NowUndo/Scripts/V3.21/nowundo_mod.lua'; l.execute(open('tools/tmod_sh.lua').read())"
local t = io.open("tools/tmod.lua"):read("*a")
t = t:sub(1, t:find("local M = dofile(arg_path)", 1, true) - 1) .. "\nreturn { FXT = FXT, setlast = function(a, b, c) last = { a, b, c } end }"
local F = assert(load(t))()
local EXT, clock, steps = {}, 0, 0
reaper.GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end
reaper.SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end
reaper.time_precise = function() return clock end
reaper.GetResourcePath = function() return "/tmp" end
reaper.Master_GetTempo = function() return 120 end
local M = dofile(arg_path)
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local fx = F.FXT.fx[0]
local function mk(inidx)       -- l'effet declare "In (% de la boucle)" au parametre inidx, "Out ..." juste apres
  fx.params[inidx] = { name = "In (% de la boucle)", v = 0, cfg = {}, mn = 0, mx = 100 }
  fx.params[inidx + 1] = { name = "Out (% de la boucle)", v = 1, cfg = {}, mn = 0, mx = 100 }
end
mk(74)                          -- REAPER numerote SANS trou : In = 74
M.note_moved(F.FXT, 0, 90, nil)
ck(M._dm and M._dm.p == 74, "numerotation compacte : id 90 (In) -> parametre 74 (" .. tostring(M._dm and M._dm.p) .. ")")
M.note_moved(F.FXT, 0, 91, nil)
ck(M._dm and M._dm.p == 75, "id 91 (Out) -> parametre 75 (" .. tostring(M._dm and M._dm.p) .. ")")
M.note_moved(F.FXT, 0, 3, nil)
ck(M._dm and M._dm.p == 0, "un reglage < 61 ne bouge pas (Speed -> 0)")
fx.params[74], fx.params[75] = nil, nil; M._shift = {}
mk(75)                          -- REAPER numerote AVEC trou : In = 75
M.note_moved(F.FXT, 0, 90, nil)
ck(M._dm and M._dm.p == 75, "numerotation avec trou : id 90 -> parametre 75 (" .. tostring(M._dm and M._dm.p) .. ")")
print(fails == 0 and "TOUT OK" or "ECHECS")
