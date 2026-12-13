-- Banc S&H (cadence) + moff (5 dec.) : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='NowUndo/Scripts/V3.21/nowundo_mod.lua'; l.execute(open('tools/tmod_sh.lua').read())"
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
local p = F.FXT.fx[0].params[0]
local orig = reaper.TrackFX_SetParamNormalized
reaper.TrackFX_SetParamNormalized = function(...) steps = steps + 1; return orig(...) end
F.setlast(F.FXT, 0, 0)
local e = M.lfo_last({ speed = "8hz", shape = "sh" }, function() return "" end)
ck(e and e.kind == "sh" and e.spv == 8, "S&H pose a 8 Hz")
-- cycle du Launchpad irregulier (~25 a 45 ms) : 8 Hz doit rester ~8 pas / s
local function run(secs)
  steps = 0; local t0 = clock
  while clock - t0 < secs do clock = clock + 0.025 + math.random() * 0.02; M.sh_tick() end
  return steps / (clock - t0)
end
run(1)
local hz = run(10)
ck(math.abs(hz - 8) < 1.2, string.format("8 Hz : %.2f pas/s", hz))
-- changement de vitesse : 0,05 Hz puis 4 Hz -> doit agir tout de suite
e.spv = 0.05; local L = M.load(); L[1].spv = 0.05; M.save(L); run(1)
L = M.load(); L[1].spv = 4; M.save(L)
local hz2 = run(3)
ck(hz2 > 2.5, string.format("changement 0,05 -> 4 Hz immediat : %.2f pas/s", hz2))
-- moff : le dernier touche n'a plus de modulation -> arrete la modulation SELECTIONNEE
F.setlast(F.FXT, 0, 1)
F.FXT.fx[0].params[1] = F.FXT.fx[0].params[1] or { name = "Autre", v = 0.2, cfg = {} }
EXT["nowundo_vl/mod_sel"] = M.load()[1].id
local ok = M.stop_last()
ck(ok and #M.load() == 0, "moff arrete la modulation selectionnee meme si un autre reglage est touche")
local ok2, err = M.stop_last()
ck(ok2 == nil and err ~= nil, "plus rien a arreter : message")
print(fails == 0 and "TOUT OK" or "ECHECS")
