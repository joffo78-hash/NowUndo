-- Dripsody : TEST de la modulation du PITCH d'un looper, SANS Launchpad / Twister / rush / "dernier parametre touche" (3 dec. 2026).
-- Action REAPER > Load ReaScript. Aucun redemarrage. 1re fois : pose un LFO sur le pitch du looper choisi et MESURE si le pitch bouge.
-- 2e fois : l'arrete. Resultat : fenetre + console + Dripsody_mod_diag.txt (dossier de ressources de REAPER).
local r = reaper
local function dir() return ((debug.getinfo(1, "S").source or ""):gsub("^@", "")):match("^(.*[\\/])") or "" end
local out = {}
local function say(s) out[#out + 1] = s end
local function finish(title)
  local txt = table.concat(out, "\n")
  r.ShowConsoleMsg("\n== Dripsody TEST PITCH LOOPER (nouveau script) ==\n" .. txt .. "\n")
  local f = io.open(r.GetResourcePath() .. "/Dripsody_mod_diag.txt", "a")
  if f then f:write(os.date("%Y-%m-%d %H:%M:%S "), "NowUndo_ModTest\n", txt, "\n"); f:close() end
  r.ShowMessageBox(txt, title or "Dripsody - TEST PITCH LOOPER (nouveau)", 0)
end
local ok, M = pcall(dofile, dir() .. "nowundo_mod.lua")
if not ok or type(M) ~= "table" or M.VERSION ~= "3dec-10" then say("nowundo_mod.lua absent ou ancien (" .. tostring(ok and M and M.VERSION or M) .. ") dans " .. dir()); return finish("ECHEC") end

local okq, csv = r.GetUserInputs("Test modulation d'un parametre", 2, "Looper (1-8),Parametre (numero JSFX : 1 speed 2 pitch 3 mix 15 decay 21 volume...)", "1,21")
if not okq then return end
local a, b = csv:match("^%s*(%d+)%s*,%s*(%d+)%s*$")
local N = tonumber(a); local PI = (tonumber(b) or 2) - 1
if not N or N < 1 or N > 8 then return end
-- piste du looper : nom "L<N>" / "looper <N>", sinon piste 10+N ; effet : 1er dont le nom contient nowundo / dripsody
local tr
for t = 0, r.CountTracks(0) - 1 do
  local x = r.GetTrack(0, t); local _, nm = r.GetTrackName(x); nm = (nm or ""):lower()
  if nm == "l" .. N or nm == "looper " .. N or nm:match("^looper%s*" .. N .. "%f[%D]") then tr = x; break end
end
tr = tr or r.GetTrack(0, 10 + N - 1)
if not tr then say("Piste du looper " .. N .. " introuvable."); return finish("ECHEC") end
local _, tname = r.GetTrackName(tr)
local fx
for f = 0, r.TrackFX_GetCount(tr) - 1 do
  local _, nm = r.TrackFX_GetFXName(tr, f, ""); nm = (nm or ""):lower()
  if nm:find("nowundo", 1, true) or nm:find("dripsody", 1, true) then fx = f; break end
end
if not fx then say("Piste '" .. tostring(tname) .. "' : aucun effet NowUndo / Dripsody dessus."); return finish("ECHEC") end
local _, fname = r.TrackFX_GetFXName(tr, fx, "")
local _, pname = r.TrackFX_GetParamName(tr, fx, PI, "")
say("Piste : " .. tostring(tname) .. "   Effet : " .. tostring(fname))
say("Parametre " .. (PI + 1) .. " = '" .. tostring(pname) .. "'")

local e = M.entry_for(tr, fx, PI, function() return "L" .. N end)
local ex = M.get_entry(e.id)
if ex then M.stop(ex.id); say("\nLFO deja pose -> ARRETE."); return finish("arret") end

r.gmem_attach("nowundo_sync")
local base = 112000 + (N - 1) * 60
local c0 = r.gmem_read(base + 14) or 0
say("JSFX : compteur 'reglage bouge' = " .. c0 .. " (id " .. tostring(r.gmem_read(base + 13)) .. ")")
local m, err = M.lfo_last({ speed = "1", depth = 0.6, target = { tr, fx, PI } }, function() return "L" .. N end)
if not m then say("\nRefus : " .. tostring(err)); return finish("refus") end
say("\nLFO pose sur le pitch du looper " .. N .. " (1 Hz, profondeur 60 %).")
say("Relu dans REAPER : " .. M.readback(m))
-- sequence de mesures (1,2 s chacune) : valeur EFFECTIVE du parametre (normalisee 0..1) avec le LFO seul, puis base 1.0, base 0.0
local _, pv, pmn, pmx = r.TrackFX_GetParamEx(tr, fx, PI)
say(string.format("Course du parametre : %s a %s (valeur actuelle %s)", tostring(pmn), tostring(pmx), tostring(pv)))
local v0 = m.base
local function B(x) return function() M.set(m, "mod.baseline", x) end end
local function S(x) return function() M.set(m, "lfo.strength", x) end end
local steps = {
  { "LFO 60 %, base d'avant " .. string.format("%.2f", v0 or -1), function() end },
  { "LFO 0 %, base 0.00", function() S(0)(); B(0.0)() end },
  { "LFO 0 %, base 0.25", B(0.25) },
  { "LFO 0 %, base 0.50", B(0.5) },
  { "LFO 0 %, base 0.75", B(0.75) },
  { "LFO 0 %, base 1.00", B(1.0) },
  { "LFO 40 %, base 0.50", function() S(0.4)(); B(0.5)() end },
  { "LFO 40 %, base 1.00", B(1.0) },
}
local si, t0, lo, hi = 0, 0, 9, -9
local function nextstep()
  if si > 0 then
    local bl = M.get(m, "mod.baseline")
    say(string.format("  %s -> min %.3f  max %.3f   (mod.baseline relu = %s)", steps[si][1], lo, hi, tostring(bl)))
  end
  si = si + 1
  if si > #steps then
    M.stop(m.id)
    r.TrackFX_SetParamNormalized(tr, fx, PI, v0 or 0.5)
    say("\nLFO arrete, parametre remis a sa valeur d'avant.")
    say("Lecture : avec LFO 0 %, la valeur doit etre egale a la base (0, .25, .5, .75, 1).")
    return finish("Dripsody - TEST PARAMETRE (nouveau)")
  end
  steps[si][2]()
  t0, lo, hi = r.time_precise(), 9, -9
end
local function loop()
  local v = r.TrackFX_GetParamNormalized(tr, fx, PI)
  lo, hi = math.min(lo, v), math.max(hi, v)
  if r.time_precise() - t0 >= 1.2 then nextstep() end
  if si <= #steps then r.defer(loop) end
end
nextstep(); r.defer(loop)
