-- Script NowUndo_ModTest.lua avec un faux REAPER. Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open('../../../tools/tmod_test_script.lua').read())"
local t = io.open("../../../tools/tmod.lua"):read("*a")
t = t:sub(1, t:find("local M = dofile(arg_path)", 1, true) - 1) .. "\nreturn { FXT = FXT, setlast = function(a, b, c) last = { a, b, c } end, tracks = tracks }"
local F = assert(load(t))()
local boxes = {}
ASK = 6
reaper.ShowMessageBox = function(txt, title, ty) boxes[#boxes + 1] = txt; if ty == 4 then return ASK end return 1 end
reaper.ShowConsoleMsg = function() end
reaper.GetResourcePath = function() return "/nonexistent" end
reaper.GetSelectedTrack = function() return F.FXT end
reaper.TrackFX_GetNumParams = function() return 1 end
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local script = io.open("NowUndo_ModTest.lua"):read("*a")
local function run() assert(load(script, "@NowUndo_ModTest.lua"))() end
F.setlast(F.FXT, 0, 0)
run()
ck(boxes[1] and boxes[1]:find("ACCEPTE", 1, true) and boxes[1]:find("Cutoff", 1, true), "1re execution : LFO pose, REAPER l'accepte")
ck(F.FXT.fx[0].params[0].cfg["lfo.active"] == "1" and F.FXT.fx[0].params[0].cfg["mod.active"] == "1", "lfo.active et mod.active = 1")
run()
ck(boxes[2] and boxes[2]:find("ARRETE", 1, true) and F.FXT.fx[0].params[0].cfg["lfo.active"] == "0", "2e execution : arret")
-- rien touche : prend le 1er parametre de la piste selectionnee
reaper.GetLastTouchedFX = function() return false end
run()
local any = false; for _, b in ipairs(boxes) do if b:find("1er parametre", 1, true) then any = true end end
ck(boxes[3] and boxes[3]:find("Tester le LFO", 1, true) and any and F.FXT.fx[0].params[0].cfg["lfo.active"] == "1", "sans parametre touche : DEMANDE d'abord, puis 1er parametre de la piste selectionnee")
-- refus de l'utilisateur : rien n'est modifie
run()                                    -- arrete le LFO du test precedent
F.FXT.fx[0].params[0].cfg = {}; ASK = 7; local nb = #boxes
reaper.GetLastTouchedFX = function() return false end
require = nil
CU_ = nil
local before = F.FXT.fx[0].params[0].cfg["lfo.active"]
-- (l'etat du registre du test precedent est arrete : on relance sur un parametre libre)
run()
ck(F.FXT.fx[0].params[0].cfg["lfo.active"] == before, "reponse NON : le parametre n'est pas modifie")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
