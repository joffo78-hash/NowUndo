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
if not ok or type(M) ~= "table" or M.VERSION ~= "9dec-byp" then say("nowundo_mod.lua absent ou ancien (" .. tostring(ok and M and M.VERSION or M) .. ") dans " .. dir()); return finish("ECHEC") end

local okq, csv = r.GetUserInputs("Test modulation d'un parametre", 2, "Looper (1-8, ou 0 = dernier parametre touche dans REAPER : VST...),Parametre (numero JSFX : 1 speed 2 pitch 3 mix 15 decay 21 volume ; ignore si looper = 0)", "1,21")
if not okq then return end
local a, b = csv:match("^%s*(%d+)%s*,%s*(%d+)%s*$")
local N = tonumber(a); local PI = (tonumber(b) or 2) - 1
if not N or N < 0 or N > 8 then return end
local tr, fx, tname
if N == 0 then                                  -- dernier parametre touche dans REAPER (n'importe quel effet : VST, JSFX...)
  local ttr, tfx, tp = M.read_target()                       -- cible choisie par NowUndo_ModTarget.lua ?
  if ttr then tr, fx, PI = ttr, tfx, tp
  else
    local okt, t, fxn, pn = r.GetLastTouchedFX()
    if not okt or (t >> 16) ~= 0 then say("Aucune cible : lance d'abord NowUndo_ModTarget.lua (choix du parametre par son nom), ou touche un parametre dans REAPER."); return finish("pas de cible") end
    tr = (t & 0xFFFF) == 0 and r.GetMasterTrack(0) or r.GetTrack(0, (t & 0xFFFF) - 1)
    fx, PI = fxn, pn
  end
  _, tname = r.GetTrackName(tr)
  N = 1
else
  for t = 0, r.CountTracks(0) - 1 do
    local x = r.GetTrack(0, t); local _, nm = r.GetTrackName(x); nm = (nm or ""):lower()
    if nm == "l" .. N or nm == "looper " .. N or nm:match("^looper%s*" .. N .. "%f[%D]") then tr = x; break end
  end
  tr = tr or r.GetTrack(0, 10 + N - 1)
  if not tr then say("Piste du looper " .. N .. " introuvable."); return finish("ECHEC") end
  _, tname = r.GetTrackName(tr)
  for f = 0, r.TrackFX_GetCount(tr) - 1 do
    local _, nm = r.TrackFX_GetFXName(tr, f, ""); nm = (nm or ""):lower()
    if nm:find("nowundo", 1, true) or nm:find("dripsody", 1, true) then fx = f; break end
  end
  if not fx then say("Piste '" .. tostring(tname) .. "' : aucun effet NowUndo / Dripsody dessus."); return finish("ECHEC") end
end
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
local pcur, pv, pmn = r.TrackFX_GetParamEx(tr, fx, PI)   -- valeur, min, max
say(string.format("Course du parametre : %s a %s (valeur actuelle %s)", tostring(pv), tostring(pmn), tostring(pcur)))
local v0 = m.base
local function B(x) return function() M.set(m, "mod.baseline", x) end end
local function S(x) return function() M.set(m, "lfo.strength", x) end end
local steps = { { "LFO 60 %, base d'avant " .. string.format("%.2f", v0 or -1), function() end },
  { "LFO 0 %, base 0", function() S(0)(); B(0)() end } }
for _, x in ipairs({ 0.25, 0.5, 0.75, 1 }) do steps[#steps + 1] = { "LFO 0 %, base " .. x, B(x) } end
local si, t0, lo, hi = 0, 0, 9, -9
local function nextstep()
  if si > 0 then
    local bl = M.get(m, "mod.baseline")
    local rw = (pmn - pv) * lo + pv
    say(string.format("  %s -> normalise %.3f..%.3f  (= %.3f en unites du parametre)  relu=%s", steps[si][1], lo, hi, rw, tostring(bl)))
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
  if r.time_precise() - t0 >= 0.8 then nextstep() end
  if si <= #steps then r.defer(loop) end
end
nextstep(); r.defer(loop)
