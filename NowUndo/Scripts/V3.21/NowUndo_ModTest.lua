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

local okq, csv = r.GetUserInputs("Test modulation du pitch", 1, "Numero du looper (1-8)", "1")
if not okq then return end
local N = tonumber(csv); if not N or N < 1 or N > 8 then return end
N = math.floor(N)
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
local _, pname = r.TrackFX_GetParamName(tr, fx, 1, "")
say("Piste : " .. tostring(tname) .. "   Effet : " .. tostring(fname))
say("Parametre 1 = '" .. tostring(pname) .. "' (doit etre Pitch)")

local e = M.entry_for(tr, fx, 1, function() return "L" .. N end)
local ex = M.get_entry(e.id)
if ex then M.stop(ex.id); say("\nLFO deja pose -> ARRETE."); return finish("arret") end

r.gmem_attach("nowundo_sync")
local base = 112000 + (N - 1) * 60
local c0 = r.gmem_read(base + 14) or 0
say("JSFX : compteur 'reglage bouge' = " .. c0 .. " (id " .. tostring(r.gmem_read(base + 13)) .. ")")
local m, err = M.lfo_last({ speed = "1", depth = 0.6, target = { tr, fx, 1 } }, function() return "L" .. N end)
if not m then say("\nRefus : " .. tostring(err)); return finish("refus") end
say("\nLFO pose sur le pitch du looper " .. N .. " (1 Hz, profondeur 60 %).")
say("Relu dans REAPER : " .. M.readback(m))
-- mesure pendant 4 s : valeur effective du parametre 1
local t0, lo, hi, n = r.time_precise(), 9, -9, 0
local function step()
  local v = r.TrackFX_GetParamNormalized(tr, fx, 1)
  lo, hi, n = math.min(lo, v), math.max(hi, v), n + 1
  if r.time_precise() - t0 < 4 then return r.defer(step) end
  say(string.format("\nPitch (normalise) pendant 4 s : min %.3f  max %.3f  (%d mesures)", lo, hi, n))
  if hi - lo > 0.05 then say("=> Le pitch BOUGE : la modulation fonctionne sur ce parametre.")
  else say("=> Le pitch NE BOUGE PAS malgre le LFO. Envoie-moi ce texte.") end
  say("\nRelance ce script pour arreter le LFO.")
  finish()
end
step()
