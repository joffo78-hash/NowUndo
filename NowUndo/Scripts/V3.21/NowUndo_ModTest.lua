-- Dripsody : TEST de la modulation, SANS le Launchpad ni le Twister (3 dec. 2026).
-- Lance-le depuis la liste des actions de REAPER (Actions > Show action list > New action > Load ReaScript...), AUCUN redemarrage.
--   1re fois : pose un LFO sur le dernier parametre touche et affiche ce que REAPER a REELLEMENT retenu.
--   2e fois  : l'arrete (le parametre revient a sa valeur d'avant).
-- Il ecrit aussi le resultat dans Dripsody_mod_diag.txt (dossier de ressources de REAPER) et dans la console de REAPER.
local r = reaper
local function dir()
  local src = (debug.getinfo(1, "S").source or ""):gsub("^@", "")
  return src:match("^(.*[\\/])") or ""
end
local out = {}
local function say(s) out[#out + 1] = s end
local function finish(title)
  local txt = table.concat(out, "\n")
  r.ShowConsoleMsg("\n== Dripsody test modulation ==\n" .. txt .. "\n")
  local f = io.open(r.GetResourcePath() .. "/Dripsody_mod_diag.txt", "a")
  if f then f:write(os.date("%Y-%m-%d %H:%M:%S "), "NowUndo_ModTest\n", txt, "\n"); f:close(); txt = txt .. "\n\n(note ecrite dans " .. r.GetResourcePath() .. "/Dripsody_mod_diag.txt)"
  else txt = txt .. "\n\n(impossible d'ecrire Dripsody_mod_diag.txt dans " .. r.GetResourcePath() .. ")" end
  r.ShowMessageBox(txt, title or "Dripsody - test modulation", 0)
end

local ok, M = pcall(dofile, dir() .. "nowundo_mod.lua")
if not ok or type(M) ~= "table" then
  say("nowundo_mod.lua est INTROUVABLE ou en erreur.")
  say("Cherche dans : " .. dir())
  say("Erreur : " .. tostring(M))
  say("-> copie nowundo_mod.lua dans CE dossier.")
  return finish("Dripsody - test modulation : ECHEC")
end

if M.VERSION ~= "3dec-9" then
  say("nowundo_mod.lua est une ANCIENNE version (" .. tostring(M.VERSION or "sans numero") .. ").")
  say("Fichier utilise : " .. dir() .. "nowundo_mod.lua")
  say("-> remplace-le par le dernier nowundo_mod.lua (3dec-9), au meme endroit, puis relance ce script.")
  return finish("Dripsody - test modulation : ancien module")
end

-- cible : le dernier parametre touche s'il n'est pas un reglage interne de Dripsody, sinon le 1er parametre du 1er effet de la piste selectionnee
local tr, fx, p = M.last_touched()
local why
if not tr then
  why = fx
  local st = r.GetSelectedTrack(0, 0)
  if st and r.TrackFX_GetCount(st) > 0 and r.TrackFX_GetNumParams(st, 0) > 0 then tr, fx, p = st, 0, 0; say("(pas de parametre touche utilisable : " .. tostring(why) .. ")\n-> je prends le 1er parametre du 1er effet de la piste selectionnee.") end
end
if not tr then
  say("Aucune cible : " .. tostring(why))
  say("-> touche un parametre d'un effet (bouge-le dans la fenetre de l'effet), puis relance ce script.")
  return finish("Dripsody - test modulation : pas de cible")
end

local e = M.entry_for(tr, fx, p, nil)
local existing = M.get_entry(e.id)
-- cible CHOISIE PAR LE SCRIPT (pas de parametre touche) : on ne modifie jamais un parametre de l'utilisateur sans lui demander
if why and not existing then
  local ans = r.ShowMessageBox("Aucun parametre touche utilisable.\n\nTester le LFO sur :\n   " .. e.name .. "   (piste " .. select(2, r.GetTrackName(tr)) .. ") ?\n\n(OUI = pose un LFO de test sur ce parametre ; relance le script pour l'arreter.\nNON = rien n'est modifie : touche d'abord le parametre voulu, puis relance.)", "Dripsody - test modulation", 4)
  if ans ~= 6 then return end
end
say("Module " .. M.VERSION .. " dans " .. dir())
say("Cible : " .. e.name)
local _, tname = r.GetTrackName(tr)
say("Piste : " .. tostring(tname))
if existing then
  M.stop(existing.id)
  say("\nDeja module par Dripsody -> ARRETE (le parametre revient a sa valeur d'avant).")
  return finish("Dripsody - test modulation : arret")
end
local m, err = M.lfo_last({ speed = "1", depth = 0.6, target = { tr, fx, p } }, nil)
if not m then
  say("\nRefus : " .. tostring(err))
  return finish("Dripsody - test modulation : refus")
end
say("\nLFO pose : sinus, 1 Hz, profondeur 60 %.")
say("\nCe que REAPER a retenu (un ? = REAPER ne connait pas ce reglage) :")
say(M.readback(m))
local la = M.get(m, "lfo.active")
local ma = M.get(m, "mod.active")
say("")
if la == "1" and ma == "1" then
  say("=> REAPER a ACCEPTE la modulation. Le parametre doit bouger en continu (regarde-le dans la fenetre de l'effet).")
else
  say("=> REAPER n'a PAS pris la modulation (lfo.active=" .. tostring(la) .. ", mod.active=" .. tostring(ma) .. "). Envoie-moi ce texte.")
end
say("\nRelance ce script pour l'arreter.")
finish("Dripsody - test modulation")
