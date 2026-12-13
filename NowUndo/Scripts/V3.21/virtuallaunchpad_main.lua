pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "nowundo_persist.lua")   -- 10 dec. : blindage des reglages (copie fichier de tout ce qui est persistant)
--[[
  Virtual_Launchpad.lua  -  nowundo
  Phase 0 + 1 : coeur logiciel du Virtual Launchpad.
  Aucune logique metier dans les profils hardware : ils ne font que
     - appeler  VL.on_pad_pressed(row, col) / VL.on_pad_released(row, col)
     - recevoir des ETATS SEMANTIQUES : profile.set_led(row, col, led)
         led.state    : "off" | "idle" | "on" | "warn" | "armed" | "armed_other" | "cursor" | "member_cursor"
         led.hex      : couleur "de famille" (indication, que le materiel limite peut ignorer)
         led.level    : luminosite 0..1 deja resolue (pour le materiel RGB)
         led.blinking : true pour armed / armed_other / member_cursor
     Le coeur ne s'appuie JAMAIS sur la seule luminosite : chaque etat se traduit par une couleur et/ou un
     clignotement distincts selon le profil (VL.profiles.rgb / palette / tricolor), cf. plus bas.

  ADRESSAGE DES PADS (identique sur toutes les pages)
     row 0        : rangee du haut  -> selection looper 1..8          (col 1..8)
     row 1..8     : grille 8x8      -> depend de la page              (col 1..8)
     col 9        : colonne droite  -> row 1..4 groupes, row 5..8 pages
  PAGES : 1 Main | 2 Routing in (IN1-8 -> loopers) | 3 Routing loopers (L -> L)
          4 Page de RUSHES (V3.27) : sous-pages a..z de 64 rushes (menu deroulant de la fenetre, ou rappuyer sur PAGE 4),
              creees / nommees / supprimees dans NowUndo_Scenario (onglet Rushes). Page a par defaut = RC-505 en rushes
              (l1 rec, l1 clear...). Les anciennes couches Effects / Groups / RC-505 sont retirees : rushes e1..e4,
              l3 to g2, g(n), go lp 1 / go 4c / go t1 les remplacent.
            Nouvelle couche = VL.register_layer({ id, name, cell(row, col) -> spec }) sans toucher au coeur.
            (les sequenceurs sont des JSFX MIDI a part, hors de ce script)
  GROUPES : plus de grille d'appartenance : on maintient GROUP n (ou HOLD, ou la touche CTRL du clavier avec
            un groupe selectionne) et on tape les loopers. Chaque groupe a sa couleur (GROUP_COL) : le bouton
            GROUP n et les loopers membres la portent (attenuee au repos, vive quand le groupe est selectionne).
            Selectionner un looper (pad du haut, PREVIOUS / NEXT) active son groupe ; sans groupe : plus de groupe actif.
            Pad GROUP n : tap = selectionne le groupe (re-tap = on en sort, la selection passe au prochain looper sans
            groupe : un membre n'est jamais selectionne seul). Affecter / desaffecter : pad GROUP maintenu, ou Ctrl +
            tap sur GROUP n puis taps sur les loopers, ou Ctrl seul = groupe actif.
            Chord Yamaha (rangee du haut) : maintenir un looper (affectateur) puis appuyer sur d'autres —
              * affectateur deja groupe -> les cibles rejoignent ce groupe (re-appui = retrait)
              * affectateur libre -> premier groupe vide ; les deux y sont places (aucun groupe libre = no-op)

  HOOKS a brancher (phase 2) :
     VL.backend.send(looper, action, value)   -> envoi des actions vers nowundo (gmem / TrackFX_SetParam)
     VL.hooks.routing_changed(edges)          -> applique le routing sur les sends REAPER (mute/vol)
     VL.hooks.fx_changed(slots)               -> bypass des effets (slots = VL.fx_list())
     VL.set_fx_present(kind, id, slot, bool)  -> feedback : le slot contient-il un effet ? (kind "input"|"looper")
     VL.hooks.groups_changed(group_of)
     VL.hooks.fighter_page(n)                 -> page logique du Twister
     VL.update_looper_state(i, patch)         -> feedback nowundo -> etat miroir
]]

local VL = {}
VL.BUILD = "12dec-exclown3"        -- affiche en tete de la barre d'etat : verifie quelle copie du script tourne vraiment

-- 11 dec. (84) : JOURNAL ACTION QUANTIZE (diagnostic, Dripsody_aq_diag.txt, dossier de REAPER, 200 lignes) : le JSFX note chaque evenement de sa file
-- d'actions (mise en file, refus, rejeu, abandon...) dans un anneau gmem 127400 + (looper - 1) * 40 ; on les ecrit ici, avec l'etat du looper.
VL.AQ_NAME = { [1] = "REC/DUB", [3] = "PLAY/STOP", [4] = "REVERSE", [5] = "PING-PONG", [6] = "SLICER", [7] = "CLOUD", [9] = "REPLACE", [10] = "AUTO-REPLACE",
  [13] = "MULTIPLY", [18] = "ONE-SHOT", [20] = "VITESSE pas", [21] = "PITCH pas", [22] = "FULL LOOP", [33] = "BEAT REPEAT", [37] = "MUTE", [38] = "WARP",
  [39] = "DUB A/D", [49] = "AUTO", [50] = "REVERSE+", [51] = "REC LONG", [52] = "OVERDUB", [54] = "PITCH suivant", [55] = "VITESSE suivante" }
VL.aq_seen = {}
function VL.aq_poll(i, st, mask)
  if VL.mirror_mode or not (reaper and reaper.gmem_read) then return end
  local eb = 127400 + (i - 1) * 40
  local cnt = math.floor((reaper.gmem_read(eb) or 0) + 0.5)
  local seen = VL.aq_seen[i]
  if seen == nil then VL.aq_seen[i] = cnt; return end            -- 1er passage : on ignore ce qui est deja arrive
  if cnt == seen then return end
  if cnt < seen then seen = 0 end                                 -- le JSFX a ete recharge (compteur remis a zero)
  local out = {}
  local aq = math.floor((reaper.gmem_read(127000 + i - 1) or 0) + 0.5)
  for n = math.max(seen, cnt - 12), cnt - 1 do
    local k = n % 12
    local code = math.floor((reaper.gmem_read(eb + 1 + k * 3) or 0) + 0.5)
    local a = math.floor((reaper.gmem_read(eb + 2 + k * 3) or 0) + 0.5)
    local b = math.floor((reaper.gmem_read(eb + 3 + k * 3) or 0) + 0.5)
    local nm
    if a >= 2000 then nm = "reglage " .. (a - 2000) elseif a >= 1000 then nm = "In/Out " .. (a - 1000) else nm = VL.AQ_NAME[a] or ("cmd " .. a) end
    local txt
    if code == 1 then txt = string.format("MISE EN FILE %s (file : %d)", nm, b)
    elseif code == 2 then txt = string.format("REFUSE file pleine : %s (file : %d)", nm, b)
    elseif code == 3 then txt = string.format("REFUSE qa_ok faux : %s -> etat %d, act_q %d, boucle %s, rejeu %d", nm, b % 100, math.floor(b / 100) % 100, (math.floor(b / 10000) % 10) == 1 and "oui" or "NON", math.floor(b / 100000))
    elseif code == 4 then txt = string.format("REJOUE %s (reste : %d)", nm, b)
    elseif code == 5 then txt = string.format("CHIEN DE GARDE : %d action(s) abandonnee(s) apres %d s", a, b)
    elseif code == 6 then txt = string.format("FILET DE DUREE : echeance forcee (%d action(s), cycle %d)", a, b)
    elseif code == 8 then txt = string.format("ENTREE ABANDONNEE apres %d s : type %d, part %d, id %d", b, math.floor(a / 10000), math.floor(a / 1000) % 10, a % 1000)
    elseif code == 9 then txt = string.format("FILE : 1re entree restante = type %d, part %d, id %d ; la nouvelle = part %d, type %d", math.floor(a / 10000), math.floor(a / 1000) % 10, a % 1000, math.floor(b / 10), b % 10)
    elseif code == 7 then txt = string.format("ANNULEE par un doublon : %s (file : %d)", nm, b)
    else txt = string.format("code %d a=%d b=%d", code, a, b) end
    out[#out + 1] = string.format("%s L%d %s  [etat %d, act_q %d, voyants %d]", os.date("%H:%M:%S"), i, txt, st or -1, aq, mask or 0)
  end
  VL.aq_seen[i] = cnt
  if #out == 0 then return end
  -- 12 dec. (95) : ECRITURE EN AJOUT seulement (avant : relecture + reecriture du fichier entier a chaque evenement, sur un disque lent) ;
  -- un evenement de modulation (LFO) peut en produire des dizaines par seconde. Reduction a 200 lignes tous les 50 ajouts seulement.
  pcall(function()
    local p = reaper.GetResourcePath() .. "/Dripsody_aq_diag.txt"
    local f = io.open(p, "a"); if f then f:write(table.concat(out, "\n") .. "\n"); f:close() end
    VL.aq_nw = (VL.aq_nw or 0) + 1
    if VL.aq_nw % 50 == 0 then
      f = io.open(p, "r"); local t = f and f:read("*a") or ""; if f then f:close() end
      local lines = {}; for ln in t:gmatch("[^\n]+") do lines[#lines + 1] = ln end
      if #lines > 200 then
        while #lines > 200 do table.remove(lines, 1) end
        f = io.open(p, "w"); if f then f:write(table.concat(lines, "\n") .. "\n"); f:close() end
      end
    end
  end)
end
VL.VERSION = "0.9.0"            -- NE PAS CHANGER : le miroir / la remote web refusent l'etat synchronise si la version differe
-- (ancien build : "0.9.24-op-mute-parent+macros+RGES") -- operationnel + mute AUTOMUTE + parent bleu (depuis 0.9.20)
VL.debug = false                  -- true : messages de diagnostic dans la console REAPER
VL._held_loopers = {}             -- [looper]=t_appui ; chord Yamaha (rangee du haut)
local function dbg(fmt, ...)
  if VL.debug and reaper and reaper.ShowConsoleMsg then reaper.ShowConsoleMsg("[VL] " .. string.format(fmt, ...) .. "\n") end
end
-- (plus de message de demarrage dans la console : la console ne s'ouvre plus au lancement ; VL.debug = true pour la diagnostic)
VL.page_key = "active_page"
VL.heartbeat_key = "heartbeat"
VL.LOADED_FROM = tostring(debug.getinfo(1, "S").source)
dbg("build %s charge depuis : %s", VL.BUILD, VL.LOADED_FROM)

-- Fonctions internes rangees dans une table : le chunk principal etait a la limite Lua de 200 variables locales
-- (199). Meme comportement ; chaque fonction ici libere une place pour de futures evolutions.
local LPF = {}
local NLOOP, NGROUP, NPAGE, NIN, NSLOT, NPRESET = 8, 4, 4, 8, 4, 8   -- NIN : nombre d'inputs (8, ou 4 pour une grille reduite)
local DOUBLE_S = 0.40       -- double clic (CLEAR : double clic = tout effacer)
local LONG_PRESS_S = 1.0     -- appui long (REVERSE/AUTO REV, revert preset ; pas CLEAR/RESET)
local BLINK_HZ     = 2

--------------------------------------------------------------------------
-- DATA : couleurs et libelles, generes depuis NOMENCLATURE_LAUNCHPAD_1.xls
--------------------------------------------------------------------------
local PAD_RGB = {
  [1] = { ["0,1"]=0xFFFF66, ["0,2"]=0xFFFF66, ["0,3"]=0xFFFF66, ["0,4"]=0xFFFF66, ["0,5"]=0xFFFF66, ["0,6"]=0xFFFF66, ["0,7"]=0xFFFF66, ["0,8"]=0xFFFF66, ["1,1"]=0x666666, ["1,2"]=0x666666, ["1,3"]=0x666666, ["1,4"]=0x666666, ["1,5"]=0x666666, ["1,7"]=0xDDDDDD, ["1,8"]=0xDDDDDD, ["1,9"]=0x336600, ["2,1"]=0xDDDDDD, ["2,2"]=0xDDDDDD, ["2,3"]=0xDDDDDD, ["2,4"]=0xDDDDDD, ["2,5"]=0xDDDDDD, ["2,6"]=0xDDDDDD, ["2,7"]=0xDDDDDD, ["2,8"]=0xDDDDDD, ["2,9"]=0x336600, ["3,1"]=0xDDDDDD, ["3,2"]=0xDDDDDD, ["3,3"]=0xDDDDDD, ["3,4"]=0xDDDDDD, ["3,5"]=0xDDDDDD, ["3,6"]=0xDDDDDD, ["3,7"]=0xDDDDDD, ["3,8"]=0xDDDDDD, ["3,9"]=0x336600, ["4,1"]=0x663300, ["4,2"]=0xCC0000, ["4,7"]=0x99FF66, ["4,8"]=0xDDDDDD, ["4,9"]=0x336600, ["5,9"]=0xCC9999, ["6,1"]=0xFF99FF, ["6,2"]=0xFF99FF, ["6,3"]=0xFF99FF, ["6,4"]=0xFF9999, ["6,5"]=0xFF9999, ["6,6"]=0xFF9999, ["6,7"]=0xFF9999, ["6,8"]=0xFF9999, ["6,9"]=0xCC9999, ["7,1"]=0x9999FF, ["7,3"]=0xCCCCCC, ["7,4"]=0xCCCCCC, ["7,5"]=0x66CCFF, ["7,6"]=0xFFD320, ["7,7"]=0xCCCCCC, ["7,8"]=0xCCCCCC, ["7,9"]=0xCC9999, ["8,1"]=0x808080, ["8,2"]=0xCCCCCC, ["8,3"]=0xFFD320, ["8,4"]=0x009933, ["8,5"]=0x9933FF, ["8,6"]=0xFF3300, ["8,7"]=0xFF3333, ["8,8"]=0xFF0000, ["8,9"]=0xCC9999 },
  [2] = { ["0,1"]=0xFFFF66, ["0,2"]=0xFFFF66, ["0,3"]=0xFFFF66, ["0,4"]=0xFFFF66, ["0,5"]=0xFFFF66, ["0,6"]=0xFFFF66, ["0,7"]=0xFFFF66, ["0,8"]=0xFFFF66, ["1,1"]=0x99FF66, ["1,2"]=0x99FF66, ["1,3"]=0x99FF66, ["1,4"]=0x99FF66, ["1,5"]=0x99FF66, ["1,6"]=0x99FF66, ["1,7"]=0x99FF66, ["1,8"]=0x99FF66, ["1,9"]=0x336600, ["2,1"]=0x99FF66, ["2,2"]=0x99FF66, ["2,3"]=0x99FF66, ["2,4"]=0x99FF66, ["2,5"]=0x99FF66, ["2,6"]=0x99FF66, ["2,7"]=0x99FF66, ["2,8"]=0x99FF66, ["2,9"]=0x336600, ["3,1"]=0x99FF66, ["3,2"]=0x99FF66, ["3,3"]=0x99FF66, ["3,4"]=0x99FF66, ["3,5"]=0x99FF66, ["3,6"]=0x99FF66, ["3,7"]=0x99FF66, ["3,8"]=0x99FF66, ["3,9"]=0x336600, ["4,1"]=0x99FF66, ["4,2"]=0x99FF66, ["4,3"]=0x99FF66, ["4,4"]=0x99FF66, ["4,5"]=0x99FF66, ["4,6"]=0x99FF66, ["4,7"]=0x99FF66, ["4,8"]=0x99FF66, ["4,9"]=0x336600, ["5,1"]=0x99FF66, ["5,2"]=0x99FF66, ["5,3"]=0x99FF66, ["5,4"]=0x99FF66, ["5,5"]=0x99FF66, ["5,6"]=0x99FF66, ["5,7"]=0x99FF66, ["5,8"]=0x99FF66, ["5,9"]=0xCC9999, ["6,1"]=0x99FF66, ["6,2"]=0x99FF66, ["6,3"]=0x99FF66, ["6,4"]=0x99FF66, ["6,5"]=0x99FF66, ["6,6"]=0x99FF66, ["6,7"]=0x99FF66, ["6,8"]=0x99FF66, ["6,9"]=0xCC9999, ["7,1"]=0x99FF66, ["7,2"]=0x99FF66, ["7,3"]=0x99FF66, ["7,4"]=0x99FF66, ["7,5"]=0x99FF66, ["7,6"]=0x99FF66, ["7,7"]=0x99FF66, ["7,8"]=0x99FF66, ["7,9"]=0xCC9999, ["8,1"]=0x99FF66, ["8,2"]=0x99FF66, ["8,3"]=0x99FF66, ["8,4"]=0x99FF66, ["8,5"]=0x99FF66, ["8,6"]=0x99FF66, ["8,7"]=0x99FF66, ["8,8"]=0x99FF66, ["8,9"]=0xCC9999 },
  [3] = { ["0,1"]=0xFFFF66, ["0,2"]=0xFFFF66, ["0,3"]=0xFFFF66, ["0,4"]=0xFFFF66, ["0,5"]=0xFFFF66, ["0,6"]=0xFFFF66, ["0,7"]=0xFFFF66, ["0,8"]=0xFFFF66, ["1,1"]=0x333333, ["1,2"]=0xFFFF99, ["1,3"]=0xFFFF99, ["1,4"]=0xFFFF99, ["1,5"]=0xFFFF99, ["1,6"]=0xFFFF99, ["1,7"]=0xFFFF99, ["1,8"]=0xFFFF99, ["1,9"]=0x336600, ["2,1"]=0xFFFF99, ["2,2"]=0x333333, ["2,3"]=0xFFFF99, ["2,4"]=0xFFFF99, ["2,5"]=0xFFFF99, ["2,6"]=0xFFFF99, ["2,7"]=0xFFFF99, ["2,8"]=0xFFFF99, ["2,9"]=0x336600, ["3,1"]=0xFFFF99, ["3,2"]=0xFFFF99, ["3,3"]=0x333333, ["3,4"]=0xFFFF99, ["3,5"]=0xFFFF99, ["3,6"]=0xFFFF99, ["3,7"]=0xFFFF99, ["3,8"]=0xFFFF99, ["3,9"]=0x336600, ["4,1"]=0xFFFF99, ["4,2"]=0xFFFF99, ["4,3"]=0xFFFF99, ["4,4"]=0x333333, ["4,5"]=0xFFFF99, ["4,6"]=0xFFFF99, ["4,7"]=0xFFFF99, ["4,8"]=0xFFFF99, ["4,9"]=0x336600, ["5,1"]=0xFFFF99, ["5,2"]=0xFFFF99, ["5,3"]=0xFFFF99, ["5,4"]=0xFFFF99, ["5,5"]=0x333333, ["5,6"]=0xFFFF99, ["5,7"]=0xFFFF99, ["5,8"]=0xFFFF99, ["5,9"]=0xCC9999, ["6,1"]=0xFFFF99, ["6,2"]=0xFFFF99, ["6,3"]=0xFFFF99, ["6,4"]=0xFFFF99, ["6,5"]=0xFFFF99, ["6,6"]=0x333333, ["6,7"]=0xFFFF99, ["6,8"]=0xFFFF99, ["6,9"]=0xCC9999, ["7,1"]=0xFFFF99, ["7,2"]=0xFFFF99, ["7,3"]=0xFFFF99, ["7,4"]=0xFFFF99, ["7,5"]=0xFFFF99, ["7,6"]=0xFFFF99, ["7,7"]=0x333333, ["7,8"]=0xFFFF99, ["7,9"]=0xCC9999, ["8,1"]=0xFFFF99, ["8,2"]=0xFFFF99, ["8,3"]=0xFFFF99, ["8,4"]=0xFFFF99, ["8,5"]=0xFFFF99, ["8,6"]=0xFFFF99, ["8,7"]=0xFFFF99, ["8,8"]=0x333333, ["8,9"]=0xCC9999 },
  [4] = { ["0,1"]=0xFFFF66, ["0,2"]=0xFFFF66, ["0,3"]=0xFFFF66, ["0,4"]=0xFFFF66, ["0,5"]=0xFFFF66, ["0,6"]=0xFFFF66, ["0,7"]=0xFFFF66, ["0,8"]=0xFFFF66, ["1,1"]=0x99FF66, ["1,2"]=0x99FF66, ["1,3"]=0x99FF66, ["1,4"]=0x99FF66, ["1,5"]=0x99FF66, ["1,6"]=0x99FF66, ["1,7"]=0x99FF66, ["1,8"]=0x99FF66, ["1,9"]=0x336600, ["2,1"]=0x99FF99, ["2,2"]=0x99FF99, ["2,3"]=0x99FF99, ["2,4"]=0x99FF99, ["2,5"]=0x99FF99, ["2,6"]=0x99FF99, ["2,7"]=0x99FF99, ["2,8"]=0x99FF99, ["2,9"]=0x336600, ["3,1"]=0x99FF33, ["3,2"]=0x99FF33, ["3,3"]=0x99FF33, ["3,4"]=0x99FF33, ["3,5"]=0x99FF33, ["3,6"]=0x99FF33, ["3,7"]=0x99FF33, ["3,8"]=0x99FF33, ["3,9"]=0x336600, ["4,1"]=0x66FF00, ["4,2"]=0x66FF00, ["4,3"]=0x66FF00, ["4,4"]=0x66FF00, ["4,5"]=0x66FF00, ["4,6"]=0x66FF00, ["4,7"]=0x66FF00, ["4,8"]=0x66FF00, ["4,9"]=0x336600, ["5,1"]=0xFFFF99, ["5,2"]=0xFFFF99, ["5,3"]=0xFFFF99, ["5,4"]=0xFFFF99, ["5,5"]=0xFFFF99, ["5,6"]=0xFFFF99, ["5,7"]=0xFFFF99, ["5,8"]=0xFFFF99, ["5,9"]=0xCC9999, ["6,1"]=0xFFFF99, ["6,2"]=0xFFFF99, ["6,3"]=0xFFFF99, ["6,4"]=0xFFFF99, ["6,5"]=0xFFFF99, ["6,6"]=0xFFFF99, ["6,7"]=0xFFFF99, ["6,8"]=0xFFFF99, ["6,9"]=0xCC9999, ["7,1"]=0xFFFF99, ["7,2"]=0xFFFF99, ["7,3"]=0xFFFF99, ["7,4"]=0xFFFF99, ["7,5"]=0xFFFF99, ["7,6"]=0xFFFF99, ["7,7"]=0xFFFF99, ["7,8"]=0xFFFF99, ["7,9"]=0xCC9999, ["8,1"]=0xFFFF99, ["8,2"]=0xFFFF99, ["8,3"]=0xFFFF99, ["8,4"]=0xFFFF99, ["8,5"]=0xFFFF99, ["8,6"]=0xFFFF99, ["8,7"]=0xFFFF99, ["8,8"]=0xFFFF99, ["8,9"]=0xCC9999 },
}
local PAD_LABEL = {
  [1] = { ["0,1"]="LOOPER 1", ["0,2"]="LOOPER 2", ["0,3"]="LOOPER 3", ["0,4"]="LOOPER 4", ["0,5"]="LOOPER 5", ["0,6"]="LOOPER 6", ["0,7"]="LOOPER 7", ["0,8"]="LOOPER 8", ["1,1"]="fighter page1 In/out", ["1,2"]="fighter page2 Pitch/shift", ["1,3"]="fighter page3 Groupes", ["1,4"]="fighter page 4 Slicer", ["1,5"]="fighter page 5 Cloud", ["1,7"]="PREVIOUS LOOPER", ["1,8"]="NEXT LOOPER", ["1,9"]="GROUPE 1", ["2,1"]="ROUTING PRESET 1", ["2,2"]="ROUTING PRESET 2", ["2,3"]="ROUTING PRESET 3", ["2,4"]="ROUTING PRESET 4", ["2,5"]="ROUTING PRESET 5", ["2,6"]="ROUTING PRESET 6", ["2,7"]="ROUTING PRESET 7", ["2,8"]="ROUTING PRESET 8", ["2,9"]="GROUPE 2", ["3,1"]="GROUP PRESET 1", ["3,2"]="GROUP PRESET 2", ["3,3"]="GROUP PRESET 3", ["3,4"]="GROUP PRESET 4", ["3,5"]="GROUP PRESET 5", ["3,6"]="GROUP PRESET 6", ["3,7"]="GROUP PRESET 7", ["3,8"]="GROUP PRESET 8", ["3,9"]="GROUPE 3", ["4,1"]="MODE LAUNCH", ["4,2"]="FIRE", ["4,7"]="QUANTISE IN/OUT", ["4,8"]="FULL LOOP", ["4,9"]="GROUPE 4", ["5,9"]="Launchpad PAGE 1 Main", ["6,1"]="MAIN", ["6,2"]="CHORUS", ["6,3"]="BRIDGE", ["6,4"]="SPEED -12", ["6,5"]="SPEED +12", ["6,6"]="PITCH -12", ["6,7"]="PITCH +12", ["6,8"]="LINK PITCH/ SHIFT", ["6,9"]="Launchpad PAGE 2 Routing in", ["7,1"]="AUTO", ["7,3"]="RESTART", ["7,4"]="ONE SHOT", ["7,5"]="CLOUD", ["7,6"]="SLICER", ["7,7"]="REDO", ["7,8"]="UNDO", ["7,9"]="Launchpad PAGE 3 Routing lp", ["8,1"]="CLEAR ALL", ["8,2"]="CLEAR OU PART CLEAR", ["8,3"]="NORMAL/ REVERSE OU AUTO REV", ["8,4"]="STOP / PLAY", ["8,5"]="MULTIPLY", ["8,6"]="REPLACE", ["8,7"]="REREC", ["8,8"]="REC/ OVERDUB", ["8,9"]="PAGE 4" },
  [2] = { ["0,1"]="LOOPER 1", ["0,2"]="LOOPER 2", ["0,3"]="LOOPER 3", ["0,4"]="LOOPER 4", ["0,5"]="LOOPER 5", ["0,6"]="LOOPER 6", ["0,7"]="LOOPER 7", ["0,8"]="LOOPER 8", ["1,1"]="IN 1/ L1", ["1,2"]="IN 1/ L2", ["1,3"]="IN 1/ L3", ["1,4"]="IN 1/ L4", ["1,5"]="IN 1/ L5", ["1,6"]="IN 1/ L6", ["1,7"]="IN 1/ L7", ["1,8"]="IN 1/ L8", ["1,9"]="GROUPE 1", ["2,1"]="IN 2 / L1", ["2,2"]="IN 2 / L2", ["2,3"]="IN 2 / L3", ["2,4"]="IN 2 / L4", ["2,5"]="IN 2 / L5", ["2,6"]="IN 2 / L6", ["2,7"]="IN 2 / L7", ["2,8"]="IN 2 / L8", ["2,9"]="GROUPE 2", ["3,1"]="IN 3 / L1", ["3,2"]="IN 3 / L2", ["3,3"]="IN 3 / L3", ["3,4"]="IN 3 / L4", ["3,5"]="IN 3 / L5", ["3,6"]="IN 3 / L6", ["3,7"]="IN 3 / L7", ["3,8"]="IN 3 / L8", ["3,9"]="GROUPE 3", ["4,1"]="IN 4/ L1", ["4,2"]="IN 4/ L2", ["4,3"]="IN 4/ L3", ["4,4"]="IN 4/ L4", ["4,5"]="IN 4/ L5", ["4,6"]="IN 4/ L6", ["4,7"]="IN 4/ L7", ["4,8"]="IN 4/ L8", ["4,9"]="GROUPE 4", ["5,1"]="FX1/ L1", ["5,2"]="FX1/ L2", ["5,3"]="FX1/ L3", ["5,4"]="FX1/ L4", ["5,5"]="FX1/ L5", ["5,6"]="FX1/ L6", ["5,7"]="FX1/ L7", ["5,8"]="FX1/ L8", ["5,9"]="Launchpad PAGE 1 Main", ["6,1"]="FX2/ L1", ["6,2"]="FX2/ L2", ["6,3"]="FX2/ L3", ["6,4"]="FX2/ L4", ["6,5"]="FX2/ L5", ["6,6"]="FX2/ L6", ["6,7"]="FX2/ L7", ["6,8"]="FX2/ L8", ["6,9"]="Launchpad PAGE 2 Routing in", ["7,1"]="FX3/ L1", ["7,2"]="FX3/ L2", ["7,3"]="FX3/ L3", ["7,4"]="FX3/ L4", ["7,5"]="FX3/ L5", ["7,6"]="FX3/ L6", ["7,7"]="FX3/ L7", ["7,8"]="FX3/ L8", ["7,9"]="Launchpad PAGE 3 Routing lp", ["8,1"]="FX4/ L1", ["8,2"]="FX4/ L2", ["8,3"]="FX4/ L3", ["8,4"]="FX4/ L4", ["8,5"]="FX4/ L5", ["8,6"]="FX4/ L6", ["8,7"]="FX4/ L7", ["8,8"]="FX4/ L8", ["8,9"]="PAGE 4" },
  [3] = { ["0,1"]="LOOPER 1", ["0,2"]="LOOPER 2", ["0,3"]="LOOPER 3", ["0,4"]="LOOPER 4", ["0,5"]="LOOPER 5", ["0,6"]="LOOPER 6", ["0,7"]="LOOPER 7", ["0,8"]="LOOPER 8", ["1,1"]="L1/ L1", ["1,2"]="L1/ L2", ["1,3"]="L1/ L3", ["1,4"]="L1/ L4", ["1,5"]="L1/ L5", ["1,6"]="L1/ L6", ["1,7"]="L1/ L7", ["1,8"]="L1/ L8", ["1,9"]="GROUPE 1", ["2,1"]="L2/ L1", ["2,2"]="L2/ L2", ["2,3"]="L2/ L3", ["2,4"]="L2/ L4", ["2,5"]="L2/ L5", ["2,6"]="L2/ L6", ["2,7"]="L2/ L7", ["2,8"]="L2/ L8", ["2,9"]="GROUPE 2", ["3,1"]="L3/ L1", ["3,2"]="L3/ L2", ["3,3"]="L3/ L3", ["3,4"]="L3/ L4", ["3,5"]="L3/ L5", ["3,6"]="L3/ L6", ["3,7"]="L3/ L7", ["3,8"]="L3/ L8", ["3,9"]="GROUPE 3", ["4,1"]="L4/ L1", ["4,2"]="L4/ L2", ["4,3"]="L4/ L3", ["4,4"]="L4/ L4", ["4,5"]="L4/ L5", ["4,6"]="L4/ L6", ["4,7"]="L4/ L7", ["4,8"]="L4/ L8", ["4,9"]="GROUPE 4", ["5,1"]="L5/ L1", ["5,2"]="L5/ L2", ["5,3"]="L5/ L3", ["5,4"]="L5/ L4", ["5,5"]="L5/ L5", ["5,6"]="L5/ L6", ["5,7"]="L5/ L7", ["5,8"]="L5/ L8", ["5,9"]="Launchpad PAGE 1 Main", ["6,1"]="L6/ L1", ["6,2"]="L6/ L2", ["6,3"]="L6/ L3", ["6,4"]="L6/ L4", ["6,5"]="L6/ L5", ["6,6"]="L6/ L6", ["6,7"]="L6/ L7", ["6,8"]="L6/ L8", ["6,9"]="Launchpad PAGE 2 Routing in", ["7,1"]="L7/ L1", ["7,2"]="L7/ L2", ["7,3"]="L7/ L3", ["7,4"]="L7/ L4", ["7,5"]="L7/ L5", ["7,6"]="L7/ L6", ["7,7"]="L7/ L7", ["7,8"]="L7/ L8", ["7,9"]="Launchpad PAGE 3 Routing lp", ["8,1"]="L8/ L1", ["8,2"]="L8/ L2", ["8,3"]="L8/ L3", ["8,4"]="L8/ L4", ["8,5"]="L8/ L5", ["8,6"]="L8/ L6", ["8,7"]="L8/ L7", ["8,8"]="L8/ L8", ["8,9"]="PAGE 4" },
  [4] = { ["0,1"]="LOOPER 1", ["0,2"]="LOOPER 2", ["0,3"]="LOOPER 3", ["0,4"]="LOOPER 4", ["0,5"]="LOOPER 5", ["0,6"]="LOOPER 6", ["0,7"]="LOOPER 7", ["0,8"]="LOOPER 8", ["1,1"]="L1/ GRP1", ["1,2"]="L2/ GRP1", ["1,3"]="L3/ GRP1", ["1,4"]="L4/ GRP1", ["1,5"]="L5/ GRP1", ["1,6"]="L6/ GRP1", ["1,7"]="L7/ GRP1", ["1,8"]="L8/ GRP1", ["1,9"]="GROUPE 1", ["2,1"]="L1/ GRP2", ["2,2"]="L2/ GRP2", ["2,3"]="L3/ GRP2", ["2,4"]="L4/ GRP2", ["2,5"]="L5/ GRP2", ["2,6"]="L6/ GRP2", ["2,7"]="L7/ GRP2", ["2,8"]="L8/ GRP2", ["2,9"]="GROUPE 2", ["3,1"]="L1/ GRP3", ["3,2"]="L2/ GRP3", ["3,3"]="L3/ GRP3", ["3,4"]="L4/ GRP3", ["3,5"]="L5/ GRP3", ["3,6"]="L6/ GRP3", ["3,7"]="L7/ GRP3", ["3,8"]="L8/ GRP3", ["3,9"]="GROUPE 3", ["4,1"]="L1/ GRP4", ["4,2"]="L2/ GRP4", ["4,3"]="L3/ GRP4", ["4,4"]="L4/ GRP4", ["4,5"]="L5/ GRP4", ["4,6"]="L6/ GRP4", ["4,7"]="L7/ GRP4", ["4,8"]="L8/ GRP4", ["4,9"]="GROUPE 4", ["5,1"]="L1/FX1", ["5,2"]="L2/FX1", ["5,3"]="L3/FX1", ["5,4"]="L4/FX1", ["5,5"]="L5/FX1", ["5,6"]="L6/FX1", ["5,7"]="L7/FX1", ["5,8"]="L8/FX1", ["5,9"]="Launchpad PAGE 1 Main", ["6,1"]="L1/FX2", ["6,2"]="L2/FX2", ["6,3"]="L3/FX2", ["6,4"]="L4/FX2", ["6,5"]="L5/FX2", ["6,6"]="L6/FX2", ["6,7"]="L7/FX2", ["6,8"]="L8/FX2", ["6,9"]="Launchpad PAGE 2 Routing in", ["7,1"]="L1/FX3", ["7,2"]="L2/FX3", ["7,3"]="L3/FX3", ["7,4"]="L4/FX3", ["7,5"]="L5/FX3", ["7,6"]="L6/FX3", ["7,7"]="L7/FX3", ["7,8"]="L8/FX3", ["7,9"]="Launchpad PAGE 3 Routing lp", ["8,1"]="L1/FX4", ["8,2"]="L2/FX4", ["8,3"]="L3/FX4", ["8,4"]="L4/FX4", ["8,5"]="L5/FX4", ["8,6"]="L6/FX4", ["8,7"]="L7/FX4", ["8,8"]="L8/FX4", ["8,9"]="PAGE 4" },
}

PAD_LABEL[1]["4,1"] = "LAUNCH"      -- le libelle d'origine (MODE LAUNCH) debordait du pad
for p = 1, NPAGE do                  -- libelles en anglais + nom complet du bouton page 4
  for key, label in pairs(PAD_LABEL[p]) do PAD_LABEL[p][key] = (label:gsub("GROUPE", "GROUP")) end
end
-- Page 1 : inserer la ligne statut sous la selection (row 1) et decaler l'ancienne grille 1-4 -> 2-5
do
  local function shift_row_map(map)
    local moved = {}
    for key, val in pairs(map) do
      local r, c = key:match("^(%d+),(%d+)$")
      r, c = tonumber(r), tonumber(c)
      if r and r >= 1 and r <= 4 and c >= 1 and c <= 8 then
        moved[(r + 1) .. "," .. c] = val
        map[key] = nil
      end
    end
    for k, v in pairs(moved) do map[k] = v end
  end
  shift_row_map(PAD_LABEL[1])
  shift_row_map(PAD_RGB[1])
  -- Ordre : 2 = selection Twister | 3 = presets routing | 4 = presets groupe | 5 = Launch/Sync/Quantise/Full loop (+ slots FX)
  local function permute_rows(map)
    local to = {}                      -- identite : les presets sont remontes, le Launch descend en ligne 5
    local moved = {}
    for key, val in pairs(map) do
      local r, c = key:match("^(%d+),(%d+)$")
      r, c = tonumber(r), tonumber(c)
      if r and to[r] and c >= 1 and c <= 8 then
        moved[to[r] .. "," .. c] = val
        map[key] = nil
      end
    end
    for k, v in pairs(moved) do map[k] = v end
  end
  permute_rows(PAD_LABEL[1])
  permute_rows(PAD_RGB[1])
  for i = 1, 8 do
    PAD_LABEL[1]["1," .. i] = "L" .. i .. " STATUS"
    PAD_RGB[1]["1," .. i] = 0x444444
  end
end
for row = 1, 8 do for col = 1, 8 do                  -- pages 2 et 4 redefinies (inputs 1-8, effets en insert)
  PAD_LABEL[2][row .. "," .. col] = "IN" .. row .. "/ L" .. col
  PAD_RGB[2][row .. "," .. col] = 0x99FF66
end end
local COL = { looper = 0xFFFF66, group = 0x336600, page = 0xCC9999, feedback = 0xFF8C00, default = 0x808080, member = 0x66FF33 }
-- Une couleur par groupe : utilisee par le bouton GROUP n ET par les loopers qui lui appartiennent
-- (l'orange est reserve au feedback, le jaune aux loopers non groupes)
-- 9 dec. : GROUP 1 orange | 2 bordeaux (choix de l'utilisateur ; avant rouge / bleu, confondus avec REC et les entrees) | 3 vert | 4 magenta
local GROUP_COL = { 0xFF7A00, 0xA0002A, 0x30E060, 0xE040FF }

--------------------------------------------------------------------------
-- Utils + debug
--------------------------------------------------------------------------
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
local function deepcopy(o)
  if type(o) ~= "table" then return o end
  local r = {}
  for k, v in pairs(o) do r[k] = deepcopy(v) end
  return r
end
local function now()
  if reaper and reaper.time_precise then return reaper.time_precise() end
  return os.clock()
end
local function hex_to_rgb(h) return (h >> 16) & 255, (h >> 8) & 255, h & 255 end

local LOG = { level = 3, console = false, ring = {}, max = 300 }
local LEVELS = { error = 1, warn = 2, info = 3, debug = 4 }
local function log(level, fmt, ...)
  if LEVELS[level] > LOG.level then return end
  local ok, msg = pcall(string.format, fmt, ...)
  if not ok then msg = tostring(fmt) end
  local line = string.format("[VL %s] %s", level, msg)
  LOG.ring[#LOG.ring + 1] = line
  if #LOG.ring > LOG.max then table.remove(LOG.ring, 1) end
  if LOG.console and reaper and reaper.ShowConsoleMsg then reaper.ShowConsoleMsg(line .. "\n") end
end
VL.LOG = LOG

--------------------------------------------------------------------------
-- Etat global (UNIQUE endroit ou vit l'etat)
--------------------------------------------------------------------------
local S

local function new_matrix(n, m, v)
  local t = {}
  for i = 1, n do t[i] = {} for j = 1, m do t[i][j] = v end end
  return t
end

local function new_state()
  local s = {
    page = 1,
    sel_looper = 1,                 -- 1..8, toujours un looper selectionne
    sel_input = 1,                  -- derniere entree touchee sur la matrice page 2
    fx_source = NIN + 1,            -- source FX active : 1..NIN = entree, NIN+1.. = looper
    sel_group = 0,                  -- 0..4, 0 = aucun groupe
    exclusive = false,              -- mode EXCLU : un seul groupe joue ; changement au synchro point commun
    super = false,                  -- SUPER EXCLU (appui long) : les loopers seuls se comportent comme des groupes
    group_of = {},                  -- group_of[looper] = 0..4 (un looper ne peut etre que dans UN groupe)
    top_in = false,                 -- 27 nov. : rangee du haut = selection des ENTREES (bascule in/looper)
    in_group_of = {},               -- groupes d'entrees : in_group_of[entree] = 0..4
    sel_in_group = 0,               -- groupe de l'entree selectionnee (0 = aucun)
    launch = false,                 -- mode Launch
    armed = {},                     -- actions armees {action, args, targets, key}
    fighter_page = 1,               -- page logique du Twister
    loopers = {},                   -- miroir de l'etat des loopers (feedback nowundo)
    routing = {                     -- tout ferme par defaut ("on ouvre les vannes")
      in_l = new_matrix(NIN, NLOOP, false),     -- in_l[IN][looper]
      l_l  = new_matrix(NLOOP, NLOOP, false),   -- l_l[src][dst]
    },
    fx = {                          -- effets en insert : true = actif (bypass off)
      input  = new_matrix(NIN, NSLOT, false),   -- input[IN][slot]
      looper = new_matrix(NLOOP, NSLOT, false), -- looper[looper][slot]
    },
    p4_layer = "rp1",               -- couche courante de la page 4 = sous-page de rushes (V3.27 : rp1 = a ... rp26 = z)
    layer_cfg = { interval = 12, vol_sel = 2, nudge = 3 },   -- indices : octave / 1 dB / 1 %   -- selecteurs globaux des couches tune / loop
    fx_present = {                  -- le slot contient-il un effet ? (feedback du backend ; vrai par defaut)
      input  = new_matrix(NIN, NSLOT, true),
      looper = new_matrix(NLOOP, NSLOT, true),
    },
    presets = {
      routing = { active = 1, slots = {} },
      group   = { active = 1, slots = {} },
    },
    cfg = {
      -- 9 dec. : "allow" (avant "attenuate" -6 dB) : en reinjection entre loopers (1 -> 2 -> 3 -> 1, Replace / Auto-Replace), chaque
      -- envoi de la boucle perdait 6 dB -> le son baissait a chaque generation, passait sous Auto Thresh et l'Auto-Replace s'arretait
      -- (le pitch ne bougeait plus). La sortie du looper est deja limitee (soft clip) : pas d'emballement possible au-dela de 0 dB.
      feedback_policy = "allow", feedback_gain_db = -6,   -- "allow" | "attenuate" | "block"
      auto_mute_unrouted_inputs = true,                       -- IN sans aucun send actif vers un looper => piste silencieuse
      -- Index 1-based REAPER (ta structure) : dossier IN=1, IN1..8=2..9, dossier L=10, L1..8=11..18
      in_track_first = 2,
      looper_track_first = 11,
    },
  }
  for i = 1, NLOOP do
    s.group_of[i] = 0
    s.loopers[i] = { playing = false, rev = false, oneshot = false, cloud = false, slicer = false,
                     link = false, rec = false, rec_led = false, overdub = false, wait_sync = false, wait_start = false, state = 0,
                     replace = false, multiply = false, auto = false, pingpong = false, part = 1, pending_part = false, target_part = 1 }
  end
  return s
end

--------------------------------------------------------------------------
-- Hooks / backend (phase 2 les remplacera)
--------------------------------------------------------------------------
-- Mapping actions -> commandes gmem NowUndo (options:gmem=nowundo_sync)
-- Layout par instance (looper 1..8) / part (0=Main,1=Chorus,2=Bridge) :
--   base = 1000 + (looper-1)*600 + part*200
--   base+48 = cmd (ecrit par le controleur, lu puis remis a 0 par le JSFX)
--   base+49 = arg numerique optionnel (speed/pitch step)
--   base+160/161/162 = edition In/Out/Width
--   base+180/181 = write param abs (id, value)
-- Feedback (JSFX -> miroir) : base+2=state, +3=speed, +4=pitch, +8=play_mode,
--   +9=link, +17=rev, +18=pingpong, +24=cloud, +43=auto_on, ...
local GMEM_NAME = "nowundo_sync"
-- NowUndo do_clear(0) = part active seulement | do_clear(1) = les 3 parts
-- cmd 2  = clear part active
-- cmd 11 = clear les 3 parts
local CMD = {
  rec_overdub = 1,   clear = 2,  clear_part = 2,   -- court : part active
  clear_full  = 11,                                -- long  : 3 parts (1 looper)
  stop_play = 3,
  reverse = 4,       auto_rev = 5,               slicer = 6,
  cloud = 7,         link = 8,                   replace = 9,
  auto_rep = 10,     part = 12,
  -- clear_all / clear_all_full : broadcast (pas un cmd unique) — voir backend.send
  clear_all = 2,     clear_all_full = 11,          -- court=part partout | long=3 parts partout
  multiply = 13,     undo = 14,                  redo = 15,
  restart = 16,      rerec = 17,                 one_shot = 18,
  auto = 49,         speed_step = 20,            pitch_step = 21,
  full_loop = 22,    quantise_inout = 23,
  mute = 37,                                   -- V3.25 : mute du looper (bascule ; la boucle tourne sans son)
  reset_params = 24,                           -- RESET : tous les parametres a leur defaut sauf out_vol (JSFX cmd 24)
}

local function gmem_base(looper, part)
  part = part or 1
  return 1000 + (looper - 1) * 600 + (part - 1) * 200
end

local function gmem_write_cmd(looper, cmd, arg, part)
  if not (reaper and reaper.gmem_attach and reaper.gmem_write) then
    log("warn", "gmem indisponible : action %s ignoree", tostring(cmd))
    return false
  end
  local L = S.loopers[looper]
  part = part or (L and L.part) or 1
  local base = gmem_base(looper, part)
  reaper.gmem_attach(GMEM_NAME)
  if arg ~= nil then reaper.gmem_write(base + 49, arg) end
  -- NowUndo V3.22 : heure de l'appui (gmem 950) + cible (951) -> le JSFX cale le REC sur l'appui, pas sur l'arrivee
  reaper.gmem_write(950, VL.press_t or now()); reaper.gmem_write(951, base + 48)
  reaper.gmem_write(base + 48, cmd)   -- ecrit en dernier : le JSFX consomme des que cmd > 0
  return true
end

-- Commandes GLOBALES (comme le Dashboard) : toutes les instances NowUndo vivantes (heartbeat).
-- Utilise pour CLEAR ALL : pas de selection looper/groupe — diffusion a chaque slot actif.
local function gmem_broadcast_cmd(cmd, arg)
  if not (reaper and reaper.gmem_attach and reaper.gmem_write and reaper.gmem_read) then
    log("warn", "gmem indisponible : broadcast %s ignore", tostring(cmd))
    return 0
  end
  reaper.gmem_attach(GMEM_NAME)
  local t = now()
  local n = 0
  for i = 1, NLOOP do
    local alive = reaper.gmem_read(100 + (i - 1)) or 0
    local hb = reaper.gmem_read(130 + (i - 1)) or 0
    if alive > 0 and (t - hb) <= 3.0 then
      local ap = reaper.gmem_read(gmem_base(i, 1) + 42) or 1
      if ap < 1 or ap > 3 then ap = 1 end
      local base = gmem_base(i, math.floor(ap + 0.5))
      if arg ~= nil then reaper.gmem_write(base + 49, arg) end
      reaper.gmem_write(base + 48, cmd)
      n = n + 1
    end
  end
  log("info", "broadcast cmd %s -> %d instance(s)", tostring(cmd), n)
  return n
end

-- 27 nov. : In / Out pre-reglables sur un looper VIDE : le JSFX publie une longueur fictive (112000 + (looper*3 + part)*20 + 4)
-- et la fenetre pre-reglee (+5 In, +6 Width) ; NU_IO(b, 44|45|46) lit la vraie boucle, sinon ces valeurs fictives.
function NU_IO(b, off)
  local v = reaper.gmem_read(b + off) or 0
  if (reaper.gmem_read(b + 46) or 0) > 0 then return v end
  local x = 112000 + math.floor((b - 1000) / 200 + 0.5) * 20
  local pl = reaper.gmem_read(x + 4) or 0
  if pl <= 0 then return v end
  if off == 46 then return pl elseif off == 44 then return reaper.gmem_read(x + 5) or 0 end
  return reaper.gmem_read(x + 6) or pl
end
local function gmem_write_param(looper, param_id, value, part)
  if not (reaper and reaper.gmem_attach and reaper.gmem_write) then return false end
  local L = S.loopers[looper]
  part = part or (L and L.part) or 1
  local base = gmem_base(looper, part)
  reaper.gmem_attach(GMEM_NAME)
  reaper.gmem_write(base + 181, value)
  reaper.gmem_write(base + 180, param_id)
  return true
end

local function gmem_write_edit(looper, edit_cmd, v1, v2, part)
  if not (reaper and reaper.gmem_attach and reaper.gmem_write) then return false end
  local L = S.loopers[looper]
  part = part or (L and L.part) or 1
  local base = gmem_base(looper, part)
  reaper.gmem_attach(GMEM_NAME)
  if v1 ~= nil then reaper.gmem_write(base + 161, v1) end
  if v2 ~= nil then reaper.gmem_write(base + 162, v2) end
  reaper.gmem_write(base + 160, edit_cmd)
  return true
end

VL.backend = {
  -- API publique utilisee par exec()
  send = function(looper, action, value)
    log("debug", "send L%d  %s  %s", looper, action, tostring(value))
    -- CLEAR ALL (court) / CLEAR ALL FULL (long) : GLOBAL, ignore selection — comme le Dashboard
    if action == "clear_all" then
      gmem_broadcast_cmd(CMD.clear_all)        -- cmd 2 : part active partout
      return
    end
    if action == "clear_all_full" then
      gmem_broadcast_cmd(CMD.clear_all_full)   -- cmd 11 : 3 parts partout
      return
    end
    if action == "part" then
      -- bascule de part : cmd 12 sur la part cible (le JSFX switch_part avant d'agir)
      local part = tonumber(value) or 1
      gmem_write_cmd(looper, CMD.part, nil, part)
      return
    end
    if action == "speed_step" or action == "pitch_step" then
      gmem_write_cmd(looper, CMD[action], tonumber(value) or 12)
      return
    end
    if action == "loop_in_step" or action == "loop_out_step" then
      -- value = fraction de la boucle (signe = sens). Utilise length / loop_start / loop_width du feedback.
      local L = S.loopers[looper]
      local len = L.length or 0
      local start = L.loop_start or 0
      local width = L.loop_width or len
      if len <= 0 and reaper and reaper.gmem_read then                    -- 27 nov. : looper vide = fenetre fictive (In / Out pre-regles)
        local bb = gmem_base(looper, L.part or 1)
        len, start, width = NU_IO(bb, 46), NU_IO(bb, 44), NU_IO(bb, 45)
      end
      if len <= 0 then log("debug", "loop step ignore: length inconnue L%d", looper) return end
      local frac = tonumber(value) or 0.01
      local delta = frac * len
      local min_w = math.max(1, len * 0.01)
      if action == "loop_in_step" then
        local new_in = math.max(0, math.min(start + delta, len - min_w))
        local endp = start + width
        start = new_in
        width = math.max(min_w, endp - start)
        width = math.min(width, len - start)
        L.loop_start, L.loop_width = start, width
        gmem_write_edit(looper, 1, start, nil)  -- edit_cmd 1 = set In, keep Out
      else
        local new_out = math.max(start + min_w, math.min(start + width + delta, len))
        width = new_out - start
        L.loop_width = width
        gmem_write_edit(looper, 2, nil, new_out)  -- edit_cmd 2 = set Out absolute
      end
      return
    end
    if action == "volume_step" then
      -- value = dB ; conversion approx vers facteur lineaire sur out_vol
      local L = S.loopers[looper]
      local cur = L.out_vol or 1.0
      local db = tonumber(value) or 0
      local nxt = math.max(0, math.min(2, cur * (10 ^ (db / 20))))
      L.out_vol = nxt
      gmem_write_param(looper, 22, nxt)
      return
    end
    if action == "reset_volume" then
      S.loopers[looper].out_vol = 1.0
      gmem_write_param(looper, 22, 1.0)
      return
    end
    if action == "reset_pitch" then
      S.loopers[looper].pitch = 0
      gmem_write_param(looper, 4, 0)
      return
    end
    if action == "reset_speed" then
      S.loopers[looper].speed = 1
      gmem_write_param(looper, 3, 1)
      return
    end
    if action == "reset_loop_in" then
      S.loopers[looper].loop_start = 0
      gmem_write_edit(looper, 1, 0, nil)             -- edit_cmd 1 = In a 0
      return
    end
    if action == "reset_loop_out" then
      local len = S.loopers[looper].length or 0
      if len > 0 then
        S.loopers[looper].loop_width = len
        gmem_write_edit(looper, 2, nil, len)         -- edit_cmd 2 = Out a la fin
      end
      return
    end
    if action == "volume_pct" then
      local L = S.loopers[looper]
      local cur = L.out_vol or 1.0
      local pct = tonumber(value) or 0
      local nxt = math.max(0, math.min(2, cur + pct * 0.01))
      L.out_vol = nxt
      gmem_write_param(looper, 22, nxt)
      return
    end
    local cmd = CMD[action]
    if not cmd then
      log("warn", "action gmem inconnue : %s", tostring(action))
      return
    end
    -- toggles : value est le nouvel etat desire (true/false). Le JSFX toggle localement ;
    -- on envoie la commande une seule fois (le miroir optimiste est deja a jour dans send()).
    gmem_write_cmd(looper, cmd, nil)
  end,
  -- helpers exposes pour les couches tune / loop
  write_param = gmem_write_param,
  write_edit  = gmem_write_edit,
  broadcast   = gmem_broadcast_cmd,
  gmem_base   = gmem_base,
  CMD         = CMD,
}

-- Feedback gmem NowUndo -> miroir d'etat (appele dans VL.tick / render)
function VL.poll_looper_feedback()
  if not (reaper and reaper.gmem_attach and reaper.gmem_read) then return end
  reaper.gmem_attach(GMEM_NAME)
  for i = 1, NLOOP do
    local L = S.loopers[i]
    -- presence : gmem[100 + i-1] == i (heartbeat instance)
    local alive = reaper.gmem_read(100 + (i - 1))
    if alive and alive > 0 then
      -- part active publiee sur chaque slot (+42) ; on lit depuis Main
      local base0 = gmem_base(i, 1)
      local ap = reaper.gmem_read(base0 + 42) or L.part or 1
      if ap < 1 or ap > 3 then ap = 1 end
      L.part = math.floor(ap + 0.5)
      local part = L.part
      local base = gmem_base(i, part)
      L.pending_part = (reaper.gmem_read(base + 163) or 0) > 0.5
      local tp = reaper.gmem_read(base + 164) or part
      L.target_part = math.max(1, math.min(3, math.floor((tp or part) + 0.5)))
      local st = math.floor((reaper.gmem_read(base + 2) or 0) + 0.5)
      L.state    = st
      -- Rec LED : rec=rouge, overdub=orange (warn), wait-sync=clignote (armed)
      L.overdub   = (st == 3)                 -- DUB
      L.wait_start = (st == 7)                -- bouton Rec enclenche, REC pas encore actif (attente point de sync ou signal)
      L.wait_sync = (st == 7 or st == 8)      -- clignote : attente avant REC (7) ou attente de sortie de rec (8)
      L.rec_led   = (st == 1)                 -- LED rouge : vrai REC
      -- cle toggle "rec" : true tant que on est dans le cycle rec/dub/wait-sync
      L.rec       = (st == 1 or st == 3 or st == 7 or st == 8)
      L.playing   = (st == 2 or st == 3 or st == 4 or st == 5 or st == 6)
      L.replace   = (st == 4 or st == 5)   -- 27 nov. : Replace avec Auto = auto-replace (etat 5)
      L.multiply  = (st == 6)
      L.rev      = (reaper.gmem_read(base + 17) or 0) > 0.5
      L.qa       = math.floor((reaper.gmem_read(127100 + i - 1) or 0) + 0.5)   -- 10 dec. : actions en attente (Action Quantize) : 1 reverse / pp, 2 pitch, 4 vitesse, 8 In / Out
      VL.aq_poll(i, st, L.qa)                  -- 11 dec. (84) : journal Action Quantize (Dripsody_aq_diag.txt)
      L.pingpong = (reaper.gmem_read(base + 18) or 0) > 0.5
      L.cloud    = (reaper.gmem_read(base + 24) or 0) > 0.5
      L.mute     = (reaper.gmem_read(base + 199) or 0) > 0.5   -- V3.25
      local pm   = reaper.gmem_read(base + 8) or 0
      L.slicer   = (pm > 0.5 and pm < 1.5)
      L.oneshot  = (pm > 1.5) or (reaper.gmem_read(112000 + ((i - 1) * 3 + ((L.part or 1) - 1)) * 20 + 7) or 0) > 0.5   -- 30 nov. : One-Shot aussi en Slicer
      L.link     = (reaper.gmem_read(base + 9) or 0) > 0.5
      L.auto     = (reaper.gmem_read(base + 43) or 0) > 0.5
      L.speed    = reaper.gmem_read(base + 3) or L.speed or 1
      L.pitch    = reaper.gmem_read(base + 4) or L.pitch or 0
      L.out_vol  = reaper.gmem_read(base + 22) or L.out_vol or 1
      L.loop_quant = reaper.gmem_read(base + 25) or L.loop_quant or 0
      L.loop_start = reaper.gmem_read(base + 44) or L.loop_start or 0
      L.loop_width = reaper.gmem_read(base + 45) or L.loop_width or 0
      L.length     = reaper.gmem_read(base + 46) or L.length or 0
    end
  end
end

VL.hooks = {
  routing_changed = function(edges) VL.apply_routing(edges) end,
  groups_changed  = function(group_of) end,
  fighter_page    = function(n) end,
  fx_changed      = function(slots) VL.apply_fx(slots) end,
  layer_changed   = function(id) end,
  find_looper_fx  = nil,                 -- (i) -> track, fxindex ; defaut : voir plus bas
}
VL.config = {
  -- Reglages propres a ce script (hors S.cfg : la synchro avec le miroir / la remote web ecrase S.cfg)
  unrouted_mode = "parent",        -- "parent" : coupe l'envoi au parent (B_MAINSEND) | "mute" : mute de piste (B_MUTE)
  follow_aux_sends = true,         -- les sources d'un looper suivent ses sends vers les pistes d'effets auxiliaires
  aux_auto = false,                              -- 27 nov. : sends aux 100 % manuels (true = ancien suivi automatique)
  aux_track_first = 20, aux_track_count = 4,   -- pistes d'effets auxiliaires : numeros REAPER 20 a 23 (1er dec. : corrige, avant 21)
  aux_follow_chain = true,         -- inclut les sources qui atteignent le looper via des routes looper -> looper
  sync_fx_patterns = { "master sync", "master_synchro", "central timebase" },   -- nom du JSFX Master Sync (minuscules)
  sync_inbox = 96,                 -- gmem[96..98] : boite de commandes du JSFX Master Sync (Main / Chorus / Bridge)
  looper_window_fx = 0,            -- index (0 = premier) de l'effet looper dont on ouvre la fenetre
  fx_patterns = { "nowundo", "dripsody", "noundo", "looper", "drop capture" },   -- (drop capture : jamais compte comme slot FX)   -- nom du JSFX a reconnaitre sur les pistes
  -- Noms de secours si les index de piste ne collent pas
  in_name_patterns = { "^in%s*%d+", "^input%s*%d+", "^entree%s*%d+" },
  looper_name_patterns = { "^l%d+", "^looper%s*%d+" },
}

--------------------------------------------------------------------------
-- Routing REAPER : sends IN->L et L->L + mute auto des entrees non routees
-- Ne touche PAS aux parent sends (dossier Inputs / dossier Loopers).
--------------------------------------------------------------------------
function LPF.track_by_index_1based(n)
  if not (reaper and reaper.GetTrack and n and n >= 1) then return nil end
  local tr = reaper.GetTrack(0, n - 1)
  return tr
end

function LPF.track_name(tr)
  if not tr then return "" end
  local _, name = reaper.GetTrackName(tr)
  return name or ""
end

function LPF.match_indexed_name(name, patterns)
  local lower = (name or ""):lower()
  for _, pat in ipairs(patterns or {}) do
    local n = lower:match(pat)
    if n then
      local num = tonumber(lower:match("(%d+)"))
      if num then return num end
    end
  end
  return nil
end

-- Cache leger (invalide si le nombre de pistes change)
local _route_cache = { ntracks = -1, inputs = {}, loopers = {} }

function VL.resolve_tracks(force)
  if not (reaper and reaper.CountTracks) then return _route_cache end
  local n = reaper.CountTracks(0)
  if not force and n == _route_cache.ntracks and _route_cache.inputs[1] then
    return _route_cache
  end
  local inputs, loopers = {}, {}
  local cfg = S.cfg
  -- 1) index fixes (structure projet)
  for i = 1, NIN do
    inputs[i] = LPF.track_by_index_1based((cfg.in_track_first or 2) + (i - 1))
  end
  for i = 1, NLOOP do
    loopers[i] = LPF.track_by_index_1based((cfg.looper_track_first or 11) + (i - 1))
  end
  -- 2) secours par nom si une piste manque
  local named_in, named_l = {}, {}
  for t = 0, n - 1 do
    local tr = reaper.GetTrack(0, t)
    local nm = LPF.track_name(tr)
    local ii = LPF.match_indexed_name(nm, VL.config.in_name_patterns)
    if ii and ii >= 1 and ii <= NIN then named_in[ii] = tr end
    local li = LPF.match_indexed_name(nm, VL.config.looper_name_patterns)
    if li and li >= 1 and li <= NLOOP then named_l[li] = tr end
  end
  for i = 1, NIN do if not inputs[i] then inputs[i] = named_in[i] end end
  for i = 1, NLOOP do if not loopers[i] then loopers[i] = named_l[i] end end
  _route_cache = { ntracks = n, inputs = inputs, loopers = loopers }
  return _route_cache
end

function LPF.find_send(src, dst)
  if not (src and dst) then return nil end
  local ns = reaper.GetTrackNumSends(src, 0)
  for i = 0, ns - 1 do
    local dest = reaper.GetTrackSendInfo_Value(src, 0, i, "P_DESTTRACK")
    if dest == dst then return i end
  end
  return nil
end

-- V3.27 : les envois du Launchpad ne transportent PAS de MIDI (I_MIDIFLAGS = 31). Sinon le MIDI des pistes d'entree
-- (QuNeo, Launchpad...) arrivait dans les loopers par ces envois, sans passer par l'entree MIDI choisie sur la piste du
-- looper -> il transposait le looper. Corrige aussi les envois deja crees.
function LPF.send_nomidi(src, idx)
  if (reaper.GetTrackSendInfo_Value(src, 0, idx, "I_MIDIFLAGS") or 0) % 32 ~= 31 then
    reaper.SetTrackSendInfo_Value(src, 0, idx, "I_MIDIFLAGS", 31)
  end
end
function LPF.ensure_send(src, dst)
  local idx = LPF.find_send(src, dst)
  if idx then LPF.send_nomidi(src, idx) return idx end
  if not (src and dst) then return nil end
  idx = reaper.CreateTrackSend(src, dst)
  if idx and idx >= 0 then
    -- send audio, pas MIDI ; mode post-fader par defaut
    reaper.SetTrackSendInfo_Value(src, 0, idx, "I_SENDMODE", 0)  -- post-fader
    reaper.SetTrackSendInfo_Value(src, 0, idx, "I_SRCCHAN", 0)    -- stereo 1/2
    reaper.SetTrackSendInfo_Value(src, 0, idx, "I_DSTCHAN", 0)
    LPF.send_nomidi(src, idx)
    return idx
  end
  return nil
end

LPF.OLD_FB_VOL = 10 ^ (-6 / 20)   -- 9 dec. : volume que posait l'ancienne attenuation automatique des boucles de feedback
function LPF.set_send_open(src, dst, open, gain_db)
  if not (src and dst) then return false end
  local existed = LPF.find_send(src, dst)
  local idx = open and LPF.ensure_send(src, dst) or existed
  if not idx then return false end
  LPF.send_nomidi(src, idx)
  local was_muted = existed and (reaper.GetTrackSendInfo_Value(src, 0, idx, "B_MUTE") or 0) ~= 0
  -- mute si ferme ; unmute + volume si ouvert
  reaper.SetTrackSendInfo_Value(src, 0, idx, "B_MUTE", open and 0 or 1)
  if open then
    -- 9 dec. : le volume n'est ecrit qu'a l'ouverture (envoi cree ou demute), ou s'il vaut encore l'ancienne attenuation
    -- automatique (-6 dB, projets d'avant) : un volume d'envoi regle a la main dans REAPER n'est plus ecrase a chaque
    -- changement de routing (l'utilisateur est prioritaire).
    local cur = reaper.GetTrackSendInfo_Value(src, 0, idx, "D_VOL") or 1
    if not existed or was_muted or math.abs(cur - LPF.OLD_FB_VOL) < 0.0001 then
      local db = gain_db or 0
      local vol = (db <= -150) and 0 or (10 ^ (db / 20))
      if math.abs(cur - vol) > 0.000001 then reaper.SetTrackSendInfo_Value(src, 0, idx, "D_VOL", vol) end
    end
  end
  return true
end

-- Ecrit une propriete de piste seulement si elle change (retourne true si modifiee)
function LPF.set_track_prop(tr, key, want)
  if reaper.GetMediaTrackInfo_Value(tr, key) ~= want then
    reaper.SetMediaTrackInfo_Value(tr, key, want)
    return true
  end
  return false
end

-- Rend une piste IN silencieuse (aucun send actif) ou audible (au moins un send actif).
-- NE TOUCHE JAMAIS au mute des sends NI a l'envoi au parent (B_MAINSEND) : le parent reste au choix de l'utilisateur.
-- Seul le MUTE de la piste est utilise (visible dans REAPER). Le script ne demute que ce qu'il a lui-meme mute
-- (marqueur persistant dans le projet, P_EXT) : un mute manuel de l'utilisateur est respecte.
local AUTOMUTE_KEY = "P_EXT:nowundo_vl_automute"
function LPF.set_input_silent(tr, silent)
  if not tr then return false end
  local _, mark = reaper.GetSetMediaTrackInfo_String(tr, AUTOMUTE_KEY, "", false)
  local muted = reaper.GetMediaTrackInfo_Value(tr, "B_MUTE") == 1
  if silent then
    if not muted then
      reaper.SetMediaTrackInfo_Value(tr, "B_MUTE", 1)
      reaper.GetSetMediaTrackInfo_String(tr, AUTOMUTE_KEY, "1", true)
      return true
    end
  elseif mark == "1" then
    if muted then reaper.SetMediaTrackInfo_Value(tr, "B_MUTE", 0) end
    reaper.GetSetMediaTrackInfo_String(tr, AUTOMUTE_KEY, "", true)
    return muted
  end
  return false
end

-- V3.27 : MUTE d'une entree (rush "in1 mute") = SORTIE DU PARENT (B_MAINSEND), comme l'appui long de la page 2 :
-- on n'entend plus l'entree en direct, elle continue d'alimenter les loopers. mode = "on" | "off" | "tog"
function VL.input_muted(k) return VL.input_parent_cut(k) end
function VL.set_input_mute(k, mode)
  local on = (mode == "on") or (mode == "tog" and not VL.input_parent_cut(k))
  return VL.set_input_parent(k, not on)
end

-- 9 dec. : MUTE « ISO » d'un looper (rush `iso`) : different du mute (qui coupe la sortie du looper). Ici le looper SORT de sa piste parent
-- (B_MAINSEND = 0) et ses sends vers les pistes AUX sont coupes ; les sends vers d'autres loopers restent (looper -> looper muet) et sa
-- modulation d'amplitude reste utilisable sans qu'on l'entende. On retient ce qu'on a coupe (P_EXT de la piste) : « off » ne remet QUE ca.
VL.ISO_KEY = "P_EXT:nowundo_iso"
function VL.looper_iso(i)
  if not (reaper and reaper.GetSetMediaTrackInfo_String) then return false end
  local tr = VL.resolve_tracks(false).loopers[i]
  if not tr then return false end
  local _, v = reaper.GetSetMediaTrackInfo_String(tr, VL.ISO_KEY, "", false)
  return (v or "") ~= ""
end
function VL.set_looper_iso(i, mode)
  if not (reaper and reaper.SetMediaTrackInfo_Value) then return false end
  local tr = VL.resolve_tracks(false).loopers[i]
  if not tr then return false end
  local cur = VL.looper_iso(i)
  local on = (mode == "on") or (mode == "tog" and not cur)
  if on == cur then return false end
  if on then
    local own = reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND") == 1
    if own then reaper.SetMediaTrackInfo_Value(tr, "B_MAINSEND", 0) end
    local af, ac = VL.config.aux_track_first or 20, VL.config.aux_track_count or 4
    local cut = {}
    for s = 0, (reaper.GetTrackNumSends(tr, 0) or 0) - 1 do
      local dst = reaper.GetTrackSendInfo_Value(tr, 0, s, "P_DESTTRACK")
      local n = dst and dst ~= 0 and reaper.GetMediaTrackInfo_Value(dst, "IP_TRACKNUMBER") or 0
      if n >= af and n < af + ac and reaper.GetTrackSendInfo_Value(tr, 0, s, "B_MUTE") == 0 then
        reaper.SetTrackSendInfo_Value(tr, 0, s, "B_MUTE", 1); cut[#cut + 1] = tostring(math.floor(n))
      end
    end
    reaper.GetSetMediaTrackInfo_String(tr, VL.ISO_KEY, string.format("p=%d;s=%s", own and 1 or 0, table.concat(cut, ",")), true)
  else
    local _, v = reaper.GetSetMediaTrackInfo_String(tr, VL.ISO_KEY, "", false)
    v = v or ""
    if v:match("p=1") then reaper.SetMediaTrackInfo_Value(tr, "B_MAINSEND", 1) end
    local set = {}
    for n in (v:match("s=([%d,]*)") or ""):gmatch("%d+") do set[tonumber(n)] = true end
    for s = 0, (reaper.GetTrackNumSends(tr, 0) or 0) - 1 do
      local dst = reaper.GetTrackSendInfo_Value(tr, 0, s, "P_DESTTRACK")
      local n = dst and dst ~= 0 and reaper.GetMediaTrackInfo_Value(dst, "IP_TRACKNUMBER") or 0
      if set[math.floor(n)] then reaper.SetTrackSendInfo_Value(tr, 0, s, "B_MUTE", 0) end
    end
    reaper.GetSetMediaTrackInfo_String(tr, VL.ISO_KEY, "", true)
  end
  if reaper.UpdateArrange then reaper.UpdateArrange() end
  log("info", "L%d : iso %s", i, on and "actif" or "retire")
  return true
end

-- Retire le mute automatique pose par le script (pas les mutes manuels)
function LPF.clear_input_automute(tr)
  if not tr then return end
  local _, mark = reaper.GetSetMediaTrackInfo_String(tr, AUTOMUTE_KEY, "", false)
  if mark == "1" then
    reaper.SetMediaTrackInfo_Value(tr, "B_MUTE", 0)
    reaper.GetSetMediaTrackInfo_String(tr, AUTOMUTE_KEY, "", true)
  end
end

-- Vrai s'il existe au moins un send NON mute de cette IN vers un looper (etat REEL REAPER)
function LPF.input_has_active_send(tr, loopers)
  local ns = reaper.GetTrackNumSends(tr, 0)
  for s = 0, ns - 1 do
    if reaper.GetTrackSendInfo_Value(tr, 0, s, "B_MUTE") == 0 then
      local dest = reaper.GetTrackSendInfo_Value(tr, 0, s, "P_DESTTRACK")
      for i = 1, NLOOP do
        if loopers[i] == dest then return true end
      end
    end
  end
  return false
end

-- Regle : aucun send actif sur la piste IN -> piste mutee ; au moins un send actif -> piste demutee
-- Source de verite = S.routing.in_l
-- Pistes d'effets auxiliaires (reverb, delay...) : numeros de piste REAPER aux_track_first .. +aux_track_count-1.
-- Quand un looper envoie vers une de ces pistes (send non mute), chaque entree dont le pad IN->looper est allume
-- envoie aussi vers cette piste, avec les memes reglages (volume, pan, mode pre/post).
-- Si plusieurs loopers alimentes par la meme entree envoient vers la meme piste : on prend le volume le plus fort.
-- Quand la condition disparait, le send IN->aux est MUTE (jamais supprime).
local function send_val(tr, idx, key) return reaper.GetTrackSendInfo_Value(tr, 0, idx, key) end
local function set_send_val(tr, idx, key, want)
  if math.abs(send_val(tr, idx, key) - want) > 1e-6 then
    reaper.SetTrackSendInfo_Value(tr, 0, idx, key, want)
    return true
  end
  return false
end

-- Loopers atteints par l'entree k : routes IN->looper allumees, puis (option) routes looper->looper en cascade
function LPF.reachable_loopers(k)
  local seen, queue = {}, {}
  for i = 1, NLOOP do
    if S.routing.in_l[k][i] then seen[i] = true; queue[#queue + 1] = i end
  end
  if VL.config.aux_follow_chain ~= false then
    local L = S.routing.l_l
    local qi = 1
    while qi <= #queue do
      local a = queue[qi]; qi = qi + 1
      for b = 1, NLOOP do
        if L[a][b] and not seen[b] then seen[b] = true; queue[#queue + 1] = b end
      end
    end
  end
  return seen
end

-- 26 nov. 2026 : SENDS vers les pistes AUX (reverb, delay... partagees), voir CLAUDE.md « SENDS VERS LES PISTES AUX ».
--  * envois post-fader (apres les effets d'insert de la piste), MIDI coupe ; jamais supprimes, fermes = mute (le niveau reste)
--  * LOOPER : ses sends = l'etat REEL des envois REAPER (rush "l1 aux2 0.5", table de mixage...)
--  * ENTREE : ses sends « propres » sont memorises dans la piste (P_EXT) ; ils s'appliquent quand aucun looper qui a une
--    boucle ne l'impose. Un looper AVEC BOUCLE impose EXACTEMENT ses sends aux entrees qui l'alimentent (on entend
--    l'overdub avec la reverb de la boucle) ; priorite : looper qui enregistre / overdub > looper selectionne > plus grand niveau.
--  * IN MUTE (entree sortie du parent) : ses sends vers les aux sont coupes aussi (enregistrer en silence) ; ses reglages restent.
--  * COPIE AU REC : quand un looper entre en REC (1er REC ou Re-Rec, pas l'overdub), il prend les sends PROPRES de ses
--    entrees (plus grand niveau par aux) et les garde.
--  * AUX -> LOOPER (rush "l3 from aux2") : envoi de la piste aux vers le looper (reechantillonner une reverb) ; refuse si
--    le looper envoie deja vers cette aux (boucle de feedback).
--  * ouverture / fermeture avec un fondu de ~60 ms (pas de clic) ; les queues continuent sur l'aux.
VL.AUX = VL.AUX or { w = {}, ramps = {}, prev = {}, empty = {}, t = 0, own = {}, own_t = {} }
VL.AUX.KEY = "P_EXT:nowundo_aux_own"
VL.AUX.FADE = 0.06

function LPF.aux_count() return math.max(0, math.min(8, VL.config.aux_track_count or 4)) end
-- 30 nov. (soir, decide par l'utilisateur) : INSTRUMENTS DANS LES ENTREES 2-9 (remplace les pistes d'instruments 25-40).
-- * Chaque entree qui a un instrument recoit un tap NU_MidiTap juste AVANT l'instrument (apres un arpegiateur) ; slider1 = n
--   de l'entree. Mode de l'entree AUDIO / MIDI (projet : Dripsody_In/mode, gmem 129900+n = 1 en MIDI) : en MIDI les loopers
--   routes enregistrent ses NOTES, son audio part sur les canaux 5/6 du looper (bounce), plus sur 1/2.
-- * Canal de jeu de l'entree (Dripsody_In/ch, gmem 129940+n, 0 = canal d'origine).
-- * CLAVIERS : chaque clavier coche (menu CLAV, global : nowundo_vl/clavs = lignes "nom\tcible") a sa piste « Clavier »
--   en fin de projet (NU_Clavier = bus n) qui envoie son MIDI aux 8 entrees. Cible (gmem 129910+n) : 0 = entree selectionnee,
--   k = toujours IN k. nowundo_vl/clav_loop = 1 : les claviers vont aux LOOPERS (pistes Clavier desarmees) ; sinon gmem
--   129930 = 1 si un clavier coche est aussi l'entree MIDI d'une piste de looper (pas de transposition / sampler des loopers).
VL.IN = VL.IN or { t = 0 }
function VL.instr_is_tap(tr, fx)
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  nm = (nm or ""):lower()
  if nm:find("midi tap", 1, true) or nm:find("nu_miditap", 1, true) then return true end
  -- 1er dec. : tap RENOMME par l'utilisateur = reconnu par son fichier
  if reaper.TrackFX_GetNamedConfigParm then
    local ok, id = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_ident")
    if ok and type(id) == "string" and id:lower():find("nu_miditap", 1, true) then return true end
  end
  return false
end
-- 1er dec. : ENTREES = 1er container reserve aux instruments (VST + tap), puis les 4 containers d'effets (slots 1-4).
-- Instrument = type / nom d'effet en ...i (VSTi, VST3i, CLAPi, AUi, LV2i, DXi).
function LPF.fx_is_instr(tr, fx)
  local ok, t = false, nil
  if reaper.TrackFX_GetNamedConfigParm then ok, t = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_type") end
  if ok and type(t) == "string" and t:match("i$") then return true end
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  if (nm or ""):lower():match("^[%w]+i: ") then return true end
  -- 1er dec. : VST RENOMME = son nom d'origine (avec le prefixe VSTi: ...)
  if reaper.TrackFX_GetNamedConfigParm then
    local ok2, on = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_name")
    if ok2 and type(on) == "string" and on:lower():match("^[%w]+i: ") then return true end
  end
  return false
end
-- enfants d'un container (adresses), nil si ce n'est pas un container
function LPF.fx_kids(tr, fx)
  if not reaper.TrackFX_GetNamedConfigParm then return nil end
  local ok, cnt = reaper.TrackFX_GetNamedConfigParm(tr, fx, "container_count")
  if not ok or cnt == nil or cnt == "" then return nil end
  local L = {}
  for n = 0, (tonumber(cnt) or 0) - 1 do
    local _, a = reaper.TrackFX_GetNamedConfigParm(tr, fx, "container_item." .. n)
    a = tonumber(a); if a then L[#L + 1] = a end
  end
  return L
end
-- instrument ou tap, a ce niveau ou dans un container (2 niveaux)
function LPF.fx_has_instr(tr, fx, depth)
  if LPF.fx_is_instr(tr, fx) or VL.instr_is_tap(tr, fx) then return true end
  local kids = (depth or 0) < 2 and LPF.fx_kids(tr, fx)
  if kids then for _, a in ipairs(kids) do if LPF.fx_has_instr(tr, a, (depth or 0) + 1) then return true end end end
  return false
end
-- effets de 1er niveau d'une entree qui ne sont PAS des slots d'effets : container / effet d'instrument, tap ; et, si la piste
-- a 5 containers ou plus sans container d'instrument reconnu, le 1er container (reserve, meme vide)
function LPF.input_skip(tr)
  local skip, conts, found = {}, {}, false
  for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do
    if LPF.fx_has_instr(tr, fx) then skip[fx] = true; found = true end
    if LPF.fx_kids(tr, fx) then conts[#conts + 1] = fx end
  end
  if not found and #conts >= 5 then skip[conts[1]] = true end
  return skip
end
-- instrument de l'entree : adresse, container parent (index de 1er niveau ou nil) et rang dans ce container
function LPF.find_instr(tr)
  for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do
    if LPF.fx_is_instr(tr, fx) then return fx, nil, fx end
    local kids = LPF.fx_kids(tr, fx)
    if kids then for n, a in ipairs(kids) do if LPF.fx_is_instr(tr, a) then return a, fx, n - 1 end end end
  end
  if reaper.TrackFX_GetInstrument then local i = reaper.TrackFX_GetInstrument(tr); if i and i >= 0 then return i, nil, i end end
  return nil
end
-- tap de l'entree : adresse, parent, rang (meme forme que find_instr)
function LPF.find_tap(tr)
  for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do
    if VL.instr_is_tap(tr, fx) then return fx, nil, fx end
    local kids = LPF.fx_kids(tr, fx)
    if kids then for n, a in ipairs(kids) do if VL.instr_is_tap(tr, a) then return a, fx, n - 1 end end end
  end
  return nil
end
function VL.inm_load()
  local function rd(key)
    local t = {}
    local _, v = reaper.GetProjExtState(0, "Dripsody_In", key)
    local k = 0
    for x in (v or ""):gmatch("[^,]+") do k = k + 1; t[k] = tonumber(x) or 0 end
    for i = 1, NIN do t[i] = t[i] or 0 end
    return t
  end
  VL.IN.mode, VL.IN.ch = rd("mode"), rd("ch")
  VL.IN.proj = reaper.EnumProjects and reaper.EnumProjects(-1, "") or 0
end
function VL.inm_save()
  reaper.SetProjExtState(0, "Dripsody_In", "mode", table.concat(VL.IN.mode, ",", 1, NIN))
  reaper.SetProjExtState(0, "Dripsody_In", "ch", table.concat(VL.IN.ch, ",", 1, NIN))
end
function VL.in_cur()                          -- relit si on a change de projet
  local p = reaper.EnumProjects and reaper.EnumProjects(-1, "") or 0
  if not VL.IN.mode or VL.IN.proj ~= p then VL.inm_load() end
  return VL.IN
end
function VL.in_is_midi(k) return (VL.in_cur().mode[k] or 0) == 1 end
-- claviers coches : { {name, tgt}, ... } (ordre = numero du clavier = bus)
-- 9 dec. : un clavier pilote une LISTE d'entrees (ligne "nom\t2,3,5" ; "0" = aucune = suit l'entree selectionnee).
-- Une seule de ses entrees joue a la fois : la derniere selectionnee parmi les siennes (rangee IN du Launchpad) ; les autres
-- claviers ne bougent pas. Entree active par clavier : nowundo_vl/clav_act = "nom\tk" par ligne.
-- 9 dec. : choix des claviers (clavs, clav_act, dev_act) sauves DANS LE PROJET (ProjExtState Dripsody_Clav, enregistre avec le .RPP)
-- en plus de la memoire de REAPER (ecrite seulement a la fermeture). Projet sans valeur (ancien projet) = memoire de REAPER.
-- 7 dec. : les valeurs ont plusieurs lignes (un clavier par ligne) : REAPER coupe au 1er retour a la ligne (reaper-extstate.ini
-- et .RPP) -> seul le 1er clavier revenait. Ecrites maintenant sans retour a la ligne ni tabulation (%0A, %09, %25), relues decodees
-- (les anciennes valeurs, sans %, se relisent telles quelles).
function VL.ckv_enc(v) return (v:gsub("%%", "%%25"):gsub("\n", "%%0A"):gsub("\t", "%%09")) end
function VL.ckv_dec(v) return (v:gsub("%%0A", "\n"):gsub("%%09", "\t"):gsub("%%25", "%%")) end
function VL.ckv_get(key)
  if reaper.GetProjExtState then
    local n, v = reaper.GetProjExtState(0, "Dripsody_Clav", key)
    if n and n > 0 and v and v ~= "" then return v == "-" and "" or VL.ckv_dec(v) end
  end
  return VL.ckv_dec(reaper.GetExtState("nowundo_vl", key) or "")
end
function VL.ckv_set(key, v)
  v = VL.ckv_enc(v or "")
  if reaper.GetExtState("nowundo_vl", key) ~= v then reaper.SetExtState("nowundo_vl", key, v, true) end
  if reaper.SetProjExtState then
    local pv = v == "" and "-" or v                       -- "-" = vide voulu (sinon on relirait la memoire de REAPER)
    local _, cur = reaper.GetProjExtState(0, "Dripsody_Clav", key)
    if cur ~= pv then reaper.SetProjExtState(0, "Dripsody_Clav", key, pv) end
  end
end
function VL.clav_list()
  local L, act = {}, {}
  for line in (VL.ckv_get("clav_act") or ""):gmatch("[^\n]+") do
    local nm, k = line:match("^(.-)\t(%d+)$")
    if nm then act[nm] = tonumber(k) end
  end
  for line in (VL.ckv_get("clavs") or ""):gmatch("[^\n]+") do
    local nm, tg = line:match("^(.-)\t([%-%d,]+)$")
    if nm and nm ~= "" and #L < 15 then
      local c = { name = nm, ins = {}, has = {}, act = act[nm] }   -- ins = liste triee, has[k] = true si IN k est pilotee
      for x in tg:gmatch("%d+") do local k = tonumber(x); if k >= 1 and k <= NIN and not c.has[k] then c.has[k] = true; c.ins[#c.ins + 1] = k end end
      table.sort(c.ins)
      if not (c.act and c.has[c.act]) then c.act = c.ins[1] end
      c.tgt = c.act or 0                                   -- 0 = suit l'entree selectionnee
      L[#L + 1] = c
    end
  end
  return L
end
function VL.clav_save(L)
  local o, a = {}, {}
  for i, c in ipairs(L) do
    local ins = {}
    for _, k in ipairs(c.ins or {}) do ins[#ins + 1] = math.floor(k) end
    o[i] = c.name .. "\t" .. (#ins > 0 and table.concat(ins, ",") or "0")
    if c.act then a[#a + 1] = c.name .. "\t" .. math.floor(c.act) end
  end
  VL.ckv_set("clavs", table.concat(o, "\n"))
  VL.ckv_set("clav_act", table.concat(a, "\n"))
end
-- 9 dec. : entree k selectionnee (rangee IN) : chaque clavier qui pilote k passe sur k (ses autres entrees se taisent)
function VL.clav_follow(k)
  local L, ch = VL.clav_list(), false
  for _, c in ipairs(L) do if c.has[k] and c.act ~= k then c.act = k; ch = true end end
  if ch then VL.clav_save(L); VL.in_publish() end
end
-- 9 dec. (2) : CONTROLEUR d'une entree = le port MIDI choisi DANS REAPER comme entree de la piste IN k (I_RECINPUT, pas
-- « tous les MIDI »). Entrees au meme controleur = un groupe : une seule joue (la derniere affectee page 2 / selectionnee),
-- les autres ignorent ce MIDI ; une entree seule sur son controleur joue toujours (meme non selectionnee).
-- Entree active par controleur : nowundo_vl/dev_act = "nom\tk" par ligne. gmem 129960+k : 0 = pas de controleur propre (regle
-- d'avant : suit l'entree selectionnee), 1 = joue son MIDI, 2 = se tait (une autre entree du meme controleur est active).
function VL.dev_of_inputs()
  local tracks, dv = VL.resolve_tracks(false), {}
  for k = 1, NIN do
    local it = tracks.inputs[k]
    local ri = it and math.floor(reaper.GetMediaTrackInfo_Value(it, "I_RECINPUT") or -1) or -1
    if ri >= 4096 then
      local d = (ri >> 5) & 63
      if d ~= 63 and d ~= 62 then
        local ok, nm = reaper.GetMIDIInputName(d, "")
        dv[k] = (ok and nm ~= "") and nm or ("port " .. d)
      end
    end
  end
  return dv
end
function VL.dev_act_load()
  local A = {}
  for line in (VL.ckv_get("dev_act") or ""):gmatch("[^\n]+") do
    local nm, k = line:match("^(.-)\t(%d+)$")
    if nm then A[nm] = tonumber(k) end
  end
  return A
end
function VL.dev_act_save(A)
  local o = {}
  for nm, k in pairs(A) do o[#o + 1] = nm .. "\t" .. k end
  table.sort(o)
  VL.ckv_set("dev_act", table.concat(o, "\n"))
end
-- etat de jeu de chaque entree (0 / 1 / 2, voir plus haut)
function VL.dev_play(dv)
  dv = dv or VL.dev_of_inputs()
  local A, P, first = VL.dev_act_load(), {}, {}
  for k = 1, NIN do local nm = dv[k]; if nm and not first[nm] then first[nm] = k end end
  for k = 1, NIN do
    local nm = dv[k]
    if not nm then P[k] = 0
    else
      local a = A[nm]
      if not (a and dv[a] == nm) then a = first[nm] end
      P[k] = (a == k) and 1 or 2
    end
  end
  return P
end
-- entree k affectee (page 2) ou selectionnee : elle devient l'entree active de son controleur
function VL.dev_follow(k, dv)
  dv = dv or VL.dev_of_inputs()
  local nm = dv[k]
  if not nm then return end
  local A = VL.dev_act_load()
  if A[nm] ~= k then A[nm] = k; VL.dev_act_save(A); VL.in_publish() end
end
-- diagnostic (dossier de REAPER, 300 lignes au plus par lancement)
function VL.clav_diag(fmt, ...)
  VL._cdn = (VL._cdn or 0) + 1
  if VL._cdn > 300 or rawget(_G, "VL_TEST") then return end
  local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_clav_diag.txt", VL._cdn == 1 and "w" or "a")
  if f then f:write(os.date("%H:%M:%S "), string.format(fmt, ...), "\n"); f:close() end
end
function VL.clav_loop() return VL.ckv_get("clav_loop") == "1" end
function VL.in_publish()
  if VL.mirror_mode or not (reaper.gmem_attach and reaper.gmem_write) then return end
  local I = VL.in_cur()
  reaper.gmem_attach(GMEM_NAME)
  for k = 1, NIN do reaper.gmem_write(129900 + k, I.mode[k] == 1 and 1 or 0); reaper.gmem_write(129940 + k, I.ch[k] or 0) end
  local L = VL.clav_list()
  for n = 1, 15 do reaper.gmem_write(129910 + n, L[n] and L[n].tgt or -1) end   -- -1 = pas de clavier n : ne joue rien
  reaper.gmem_write(129930, VL.IN.kbshare and 1 or 0)
  for k = 1, NIN do reaper.gmem_write(129950 + k, (VL.IN.ownoff and VL.IN.ownoff[k]) and 1 or 0) end
  local okp, P = pcall(VL.dev_play)
  if okp then for k = 1, NIN do reaper.gmem_write(129960 + k, P[k] or 0) end end
end
-- canaux d'arrivee des envois entree k -> loopers : MIDI = 5/6 (bounce), AUDIO = 1/2
function VL.in_apply_chan(k)
  if VL.mirror_mode or rawget(_G, "VL_TEST_NOTRACK") then return end
  local tracks = VL.resolve_tracks(false)
  local src = tracks.inputs[k]
  if not src then return end
  local want = VL.in_is_midi(k) and 4 or 0
  -- 4 dec. : entree en mode MIDI = l'ENTREE AUDIO MATERIELLE de la piste est coupee (I_RECINPUT = aucune), memorisee pour la remettre
  -- en mode AUDIO. Seulement si c'est une entree audio (pas une entree MIDI : rien n'est touche aux entrees MIDI) ; la piste reste armee.
  do
    local KEY = "P_EXT:dripsody_audioin"
    local _, saved = reaper.GetSetMediaTrackInfo_String(src, KEY, "", false)
    local cur = math.floor(reaper.GetMediaTrackInfo_Value(src, "I_RECINPUT") or -1)
    if want == 4 then
      if cur >= 0 and cur < 4096 then
        reaper.GetSetMediaTrackInfo_String(src, KEY, tostring(cur), true)
        reaper.SetMediaTrackInfo_Value(src, "I_RECINPUT", -1)
      end
    elseif saved ~= "" then
      if cur == -1 and tonumber(saved) then reaper.SetMediaTrackInfo_Value(src, "I_RECINPUT", math.floor(tonumber(saved))) end
      reaper.GetSetMediaTrackInfo_String(src, KEY, "", true)
    end
  end
  for i = 1, NLOOP do
    local dst = tracks.loopers[i]
    local idx = dst and LPF.find_send(src, dst)
    if idx then
      if want == 4 and (reaper.GetMediaTrackInfo_Value(dst, "I_NCHAN") or 2) < 6 then reaper.SetMediaTrackInfo_Value(dst, "I_NCHAN", 6) end
      if math.floor(reaper.GetTrackSendInfo_Value(src, 0, idx, "I_DSTCHAN") or 0) ~= want then
        reaper.SetTrackSendInfo_Value(src, 0, idx, "I_DSTCHAN", want)
      end
    end
  end
end
function VL.in_apply_all() for k = 1, NIN do VL.in_apply_chan(k) end end
-- k = 0 : entree selectionnee ; how = midi | audio | tog
function VL.set_in_mode(k, how)
  if k == 0 then k = VL.sel_in() end
  if not (k and k >= 1 and k <= NIN) then return end
  local I = VL.in_cur()
  local v = (how == "midi" and 1) or (how == "audio" and 0) or ((I.mode[k] == 1) and 0 or 1)
  if I.mode[k] == v then return end
  I.mode[k] = v
  VL.inm_save(); VL.in_apply_chan(k); VL.in_publish()
  if VL.update_input_mutes then pcall(VL.update_input_mutes) end   -- 4 dec. : MIDI = protege l instrument, AUDIO = ancienne regle
  log("info", "IN%d en mode %s", k, v == 1 and "MIDI" or "AUDIO")
end
function VL.set_in_ch(k, c)
  if k == 0 then k = VL.sel_in() end
  if not (k and k >= 1 and k <= NIN) then return end
  local I = VL.in_cur()
  I.ch[k] = math.max(0, math.min(16, math.floor(tonumber(c) or 0)))
  VL.inm_save(); VL.in_publish()
end
-- cible d'un clavier (n = numero dans la liste) : 0 = entree selectionnee, k = seulement IN k (rush clav2 in4 / clav2 sel)
function VL.clav_target(n, k)
  local L = VL.clav_list()
  if not L[n] then return end
  k = math.max(0, math.min(NIN, math.floor(tonumber(k) or 0)))
  L[n].ins = (k > 0) and { k } or {}
  L[n].act = (k > 0) and k or nil
  VL.clav_save(L); VL.in_publish()
end
function VL.set_clav_loop(how)
  local v = (how == "loop" and true) or (how == "inst" and false) or not VL.clav_loop()
  VL.ckv_set("clav_loop", v and "1" or "0")
  VL.IN.t = -1e9; VL.instr_tick(reaper.time_precise())
end
-- index d'un port MIDI d'entree par son nom (nil = absent)
function VL.midi_in_index(name)
  for i = 0, (reaper.GetNumMIDIInputs and reaper.GetNumMIDIInputs() or 0) - 1 do
    local ok, nm = reaper.GetMIDIInputName(i, "")
    if ok and nm == name then return i end
  end
end
function VL.clav_track_name(tr)
  local ok, v = reaper.GetSetMediaTrackInfo_String(tr, "P_EXT:dripsody_clav", "", false)
  return ok and v ~= "" and v or nil
end
-- pistes « Clavier » : une par clavier coche, en fin de projet (les numeros des autres pistes ne bougent pas)
function VL.clav_tracks()
  local L, has = VL.clav_list(), {}
  local loopm = VL.clav_loop()
  local tracks = VL.resolve_tracks(false)
  for ti = reaper.CountTracks(0) - 1, 0, -1 do
    local tr = reaper.GetTrack(0, ti)
    local nm = VL.clav_track_name(tr)
    if nm then
      local n
      for i, c in ipairs(L) do if c.name == nm then n = i end end
      if not n or has[n] then reaper.DeleteTrack(tr) else has[n] = tr end
    end
  end
  local devs = {}
  for n, c in ipairs(L) do
    local tr = has[n]
    if not tr then
      reaper.InsertTrackAtIndex(reaper.CountTracks(0), false)
      tr = reaper.GetTrack(0, reaper.CountTracks(0) - 1)
      reaper.GetSetMediaTrackInfo_String(tr, "P_EXT:dripsody_clav", c.name, true)
      reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", "Clavier " .. n .. " - " .. c.name, true)
      reaper.SetMediaTrackInfo_Value(tr, "B_MAINSEND", 0)
      reaper.SetMediaTrackInfo_Value(tr, "I_RECMODE", 2)        -- monitoring seulement (rien n'est enregistre sur cette piste)
    end
    local dev = VL.midi_in_index(c.name)
    if dev then
      devs[dev] = true
      local ri = 4096 + dev * 32
      if reaper.GetMediaTrackInfo_Value(tr, "I_RECINPUT") ~= ri then reaper.SetMediaTrackInfo_Value(tr, "I_RECINPUT", ri) end
    end
    LPF.set_track_prop(tr, "I_RECARM", (loopm or not dev) and 0 or 1)
    LPF.set_track_prop(tr, "I_RECMON", 1)
    local fx
    for f = 0, reaper.TrackFX_GetCount(tr) - 1 do
      local _, fnm = reaper.TrackFX_GetFXName(tr, f, "")
      if (fnm or ""):lower():find("clavier", 1, true) then fx = f end
    end
    if not fx then
      for _, nm in ipairs({ "JS:NU_Clavier.jsfx", "JS:Dripsody/NowUndo/NU_Clavier.jsfx", "JS:NowUndo/NU_Clavier.jsfx", "Dripsody Clavier" }) do
        local r = reaper.TrackFX_AddByName(tr, nm, false, -1)
        if r and r >= 0 then fx = r break end
      end
    end
    if fx and math.floor(reaper.TrackFX_GetParam(tr, fx, 0) + 0.5) ~= n then reaper.TrackFX_SetParam(tr, fx, 0, n) end
    local okp, opv = reaper.GetSetMediaTrackInfo_String(tr, "P_EXT:dripsody_clav_open", "", false)
    local opened = okp and opv == "1"
    for k = 1, NIN do                                           -- MIDI seulement (pas d'audio), bus d'origine garde
      local it = tracks.inputs[k]
      local idx = it and LPF.find_send(tr, it)
      if it and not idx then
        idx = reaper.CreateTrackSend(tr, it)
        if idx and idx >= 0 then
          reaper.SetTrackSendInfo_Value(tr, 0, idx, "I_SRCCHAN", -1)
          reaper.SetTrackSendInfo_Value(tr, 0, idx, "I_MIDIFLAGS", 0)
        else idx = nil end
      end
      -- 30 nov. : les envois arrivaient MUETS dans REAPER (capture de l'utilisateur) : ouverts UNE fois (P_EXT dripsody_clav_open) ;
      -- ensuite on n'y touche plus (l'utilisateur peut en couper un a la main : il est prioritaire)
      if idx and not opened and reaper.GetTrackSendInfo_Value(tr, 0, idx, "B_MUTE") ~= 0 then reaper.SetTrackSendInfo_Value(tr, 0, idx, "B_MUTE", 0) end
      if idx and (math.floor(reaper.GetTrackSendInfo_Value(tr, 0, idx, "I_MIDIFLAGS") or 0) & 31) == 31 then
        reaper.SetTrackSendInfo_Value(tr, 0, idx, "I_MIDIFLAGS", 0)
      end
    end
    if not opened then reaper.GetSetMediaTrackInfo_String(tr, "P_EXT:dripsody_clav_open", "1", true) end
  end
  -- un clavier coche qui est aussi l'entree MIDI d'une piste de looper : les loopers ne le prennent pas (transposition / sampler)
  local share = false
  if not loopm then
    for i = 1, NLOOP do
      local lt = tracks.loopers[i]
      local ri = lt and math.floor(reaper.GetMediaTrackInfo_Value(lt, "I_RECINPUT") or 0) or 0
      if ri & 4096 ~= 0 then
        local d = (ri >> 5) & 63
        if d == 63 or devs[d] then share = true end
      end
    end
  end
  VL.IN.kbshare = share
  -- 9 dec. : entree dont la PROPRE entree MIDI est un clavier coche (ou « tous les MIDI ») : le tap ignore ce MIDI-la (le clavier
  -- arrive deja par l'anneau gmem 147000 avec son numero ; sinon il jouerait aussi l'entree selectionnee, ou 2 fois)
  VL.IN.ownoff = {}
  for k = 1, NIN do
    local it = tracks.inputs[k]
    local ri = it and math.floor(reaper.GetMediaTrackInfo_Value(it, "I_RECINPUT") or -1) or -1
    if not loopm and #L > 0 and ri >= 4096 then
      local d = (ri >> 5) & 63
      if d == 63 or devs[d] then VL.IN.ownoff[k] = true end
    end
  end
end
-- toutes les 2 s (pas en miroir) : taps poses / numerotes sur les entrees, envois, pistes Clavier, publication
function VL.instr_tick(t)
  if VL.mirror_mode or rawget(_G, "VL_TEST") and not rawget(_G, "VL_TEST_INSTR") then return end
  if (t - (VL.IN.t or 0)) < 2 then VL.in_publish() return end
  VL.IN.t = t
  local tracks = VL.resolve_tracks(false)
  for k = 1, NIN do
    local tr = tracks.inputs[k]
    local inst, ipar, ipos
    if tr then inst, ipar, ipos = LPF.find_instr(tr) end
    if tr and inst then
      -- 1er dec. (16h35, corrige) : le tap doit etre AVANT le(s) VST, au meme niveau (dans le container d'instrument : en 1re position,
      -- il filtre alors tous les VST du container). Un tap deja bien place n'est jamais touche. Un tap absent ou mal place est
      -- (re)pose AU PLUS 2 FOIS par piste et par lancement du Launchpad : plus jamais de boucle qui supprime / recree le tap
      -- toutes les 2 s (le VST recevait alors tout le MIDI sans filtre = plus de lien entre l'entree choisie et le son).
      local tap, tpar, tpos = LPF.find_tap(tr)
      VL.IN.tries = VL.IN.tries or {}
      -- 2 dec. (demande de l'utilisateur : « laisse-moi inserer des JS entre le tap et mon synthe ») : le tap est bien place des qu'il
      -- passe AVANT l'instrument dans la chaine, meme dans un autre container ou au 1er niveau, avec n'importe quoi entre les deux.
      local ok_place = false
      if tap then
        local ti, ii = tpar or tap, ipar or inst   -- rang de 1er niveau (container ou effet)
        ok_place = ti < ii or (ti == ii and tpos < ipos)
      end
      if ok_place then
        VL.IN.tries[k] = 0
      elseif (VL.IN.tries[k] or 0) < 2 then
        VL.IN.tries[k] = (VL.IN.tries[k] or 0) + 1
        if tap then reaper.TrackFX_Delete(tr, tap) end
        tap = nil
        for _, nm in ipairs({ "JS:NU_MidiTap.jsfx", "JS:Dripsody/NowUndo/NU_MidiTap.jsfx", "JS:NowUndo/NU_MidiTap.jsfx", "Dripsody MIDI Tap" }) do
          local r = reaper.TrackFX_AddByName(tr, nm, false, ipar and -1 or (-1000 - inst))
          if r and r >= 0 then
            if ipar then   -- ajoute a la fin de la piste puis range en 1re position du container d'instrument
              local cp = ipar
              local dest = 0x2000000 + 1 * (reaper.TrackFX_GetCount(tr) + 1) + (cp + 1)
              reaper.TrackFX_CopyToTrack(tr, r, tr, dest, true)
            else tap = r end
            break
          end
        end
        log("info", "IN%d : tap Dripsody pose (essai %d)", k, VL.IN.tries[k])
      elseif VL.IN.tries[k] == 2 then
        VL.IN.tries[k] = 3
        log("warn", "IN%d : tap APRES le VST, je n'y touche plus (place-le avant le VST)", k)
      else
        tap = tap   -- on laisse le tap ou il est (le numero est quand meme regle)
      end
      if tap and math.floor(reaper.TrackFX_GetParam(tr, tap, 0) + 0.5) ~= k then reaper.TrackFX_SetParam(tr, tap, 0, k) end
    end
  end
  VL.in_apply_all()
  VL.clav_tracks()
  VL.in_publish()
end
-- entrees qui ont un tap (instrument)
function VL.instr_list()
  local L = {}
  local tracks = VL.resolve_tracks(false)
  for k = 1, NIN do
    local tr = tracks.inputs[k]
    if tr then
      local fx = LPF.find_tap(tr)   -- 1er dec. : aussi dans le container d'instrument
      if fx then
        local _, tn = reaper.GetTrackName(tr)
        L[#L + 1] = { tr = tr, fx = fx, name = tn, idx = k }
      end
    end
  end
  return L
end
-- rush "instru 3" = selectionner IN3 (le clavier joue l'entree selectionnee) ; next / prev = entree a instrument suivante
function VL.instr(arg)
  local n = tonumber(arg)
  if n then if n >= 1 and n <= NIN then VL.select_input(n) end return n end
  local L = VL.instr_list()
  if #L < 1 then return end
  local cur, pos = VL.sel_in(), 0
  for i, it in ipairs(L) do if it.idx == cur then pos = i end end
  if arg == "next" then pos = pos + 1 elseif arg == "prev" then pos = (pos <= 1) and #L or pos - 1 else return end
  if pos > #L then pos = 1 end
  VL.select_input(L[pos].idx)
  return L[pos].idx
end
-- menu CLAV de la fenetre du Launchpad : claviers coches, cible de chacun, claviers vers les loopers
function VL.clav_menu()
  local L = VL.clav_list()
  local items, acts = { "#CLAVIERS (jouent les instruments des entrees)" }, { false }
  local function add(txt, act) items[#items + 1] = txt; acts[#acts + 1] = act end
  local nd = reaper.GetNumMIDIInputs and reaper.GetNumMIDIInputs() or 0
  for d = 0, nd - 1 do
    local ok, nm = reaper.GetMIDIInputName(d, "")
    if ok and nm and nm ~= "" then
      local n
      for i, c in ipairs(L) do if c.name == nm then n = i end end
      local c = n and L[n]
      local ins, has = c and c.ins or {}, c and c.has or {}
      items[#items + 1] = ">" .. nm .. (n and ("  (clavier " .. n .. (#ins > 0 and (" -> IN" .. table.concat(ins, ",") .. ", joue IN" .. c.act)
        or " -> entree selectionnee") .. ")") or "")
      add((n and "!" or "") .. "Utiliser ce clavier", { "use", nm })
      add((n and #ins == 0 and "!" or "") .. "Suit l'entree selectionnee (toutes les entrees)", { "tgt", nm, 0 })
      add("#Ou bien : entrees pilotees par ce clavier (une seule joue : la derniere selectionnee)", false)
      for k = 1, NIN do add((k == NIN and "<" or "") .. (has[k] and "!" or "") .. "IN" .. k, { "tin", nm, k }) end
    end
  end
  add((VL.clav_loop() and "!" or "") .. "Claviers vers les LOOPERS (transposition / sampler) au lieu des instruments", { "loop" })
  local pick = gfx.showmenu(table.concat(items, "|"))
  local a = acts[pick]
  if not a then return end
  if a[1] == "loop" then VL.set_clav_loop("tog") return end
  local n
  for i, c in ipairs(L) do if c.name == a[2] then n = i end end
  if a[1] == "use" then
    if n then table.remove(L, n) elseif #L < 15 then L[#L + 1] = { name = a[2], ins = {}, has = {} } end
  else
    if not n and #L < 15 then L[#L + 1] = { name = a[2], ins = {}, has = {} }; n = #L end
    if n and a[1] == "tgt" then L[n].ins = {}; L[n].act = nil end
    if n and a[1] == "tin" then                         -- coche / decoche IN k pour ce clavier
      local c, k, ins = L[n], a[3], {}
      for _, x in ipairs(c.ins) do if x ~= k then ins[#ins + 1] = x end end
      if not (c.has or {})[k] then ins[#ins + 1] = k; c.act = k end
      table.sort(ins)
      c.ins = ins
      local still = false
      for _, x in ipairs(ins) do if x == c.act then still = true end end
      if not still then c.act = ins[1] end
    end
  end
  VL.clav_save(L)
  VL.IN.t = -1e9; VL.instr_tick(reaper.time_precise())
end
function LPF.aux_track(a) return LPF.track_by_index_1based((VL.config.aux_track_first or 20) + a - 1) end

-- etat REEL d'un envoi : ouvert ?, volume (amplitude), index
function LPF.aux_get(src, dst)
  local idx = LPF.find_send(src, dst)
  if not idx then return false, nil, nil end
  if send_val(src, idx, "B_MUTE") ~= 0 then                -- 27 nov. : un 2e envoi vers la meme piste (fait a la main) peut etre ouvert
    local ns = reaper.GetTrackNumSends(src, 0)
    for j = idx + 1, ns - 1 do
      if reaper.GetTrackSendInfo_Value(src, 0, j, "P_DESTTRACK") == dst and send_val(src, j, "B_MUTE") == 0 then
        return true, send_val(src, j, "D_VOL"), idx
      end
    end
  end
  return send_val(src, idx, "B_MUTE") == 0, send_val(src, idx, "D_VOL"), idx
end
-- ferme TOUS les envois src -> dst sauf idx (doublons)
function LPF.aux_mute_dups(src, dst, idx)
  local ns = reaper.GetTrackNumSends(src, 0)
  for j = 0, ns - 1 do
    if j ~= idx and reaper.GetTrackSendInfo_Value(src, 0, j, "P_DESTTRACK") == dst and send_val(src, j, "B_MUTE") == 0 then
      reaper.SetTrackSendInfo_Value(src, 0, j, "B_MUTE", 1)
    end
  end
end
-- 27 nov. : source routee = routing du Launchpad OU envoi REAPER ouvert (routing fait a la main)
function LPF.aux_routed(src_tr, dst_tr, flag)
  if flag then return true end
  if not (src_tr and dst_tr) then return false end
  local idx = LPF.find_send(src_tr, dst_tr)
  return idx ~= nil and send_val(src_tr, idx, "B_MUTE") == 0
end

-- applique l'etat voulu d'un envoi src -> dst (ouvert / ferme + volume), avec fondu a l'ouverture et a la fermeture
function LPF.aux_apply(src, dst, open, vol, key)
  if not (src and dst) then return end
  local A = VL.AUX
  vol = math.max(0, math.min(4, vol or 1))
  local r = A.ramps[key]
  if r then                                            -- fondu en cours : on change juste sa cible
    if open then r.v1 = vol; r.close = false; r.final = vol
    else r.v1 = 0; r.close = true; r.final = r.final or vol end
    A.w[key] = { open = open, vol = vol }
    return
  end
  local cur_open, cur_vol, idx = LPF.aux_get(src, dst)
  if open then
    if not idx then
      idx = LPF.ensure_send(src, dst)                  -- post-fader, stereo, sans MIDI (cree ferme puis fondu)
      if not idx then return end
      reaper.SetTrackSendInfo_Value(src, 0, idx, "B_MUTE", 1)
      cur_open = false
    end
    LPF.send_nomidi(src, idx)
    if not cur_open then
      reaper.SetTrackSendInfo_Value(src, 0, idx, "D_VOL", 0)
      reaper.SetTrackSendInfo_Value(src, 0, idx, "B_MUTE", 0)
      A.ramps[key] = { src = src, dst = dst, v0 = 0, v1 = vol, t0 = reaper.time_precise(), close = false, final = vol }
    elseif math.abs((cur_vol or 0) - vol) > 1e-4 then
      reaper.SetTrackSendInfo_Value(src, 0, idx, "D_VOL", vol)
    end
  elseif idx and cur_open then
    if send_val(src, idx, "B_MUTE") ~= 0 then LPF.aux_mute_dups(src, dst, -1)   -- seul un doublon etait ouvert : ferme
    else A.ramps[key] = { src = src, dst = dst, v0 = cur_vol or 0, v1 = 0, t0 = reaper.time_precise(), close = true, final = vol } end
  end
  A.w[key] = { open = open, vol = vol }
end

-- avance les fondus (appele a chaque tick du Launchpad)
function VL.aux_ramps(t)
  local A = VL.AUX
  for key, r in pairs(A.ramps) do
    local idx = LPF.find_send(r.src, r.dst)
    if not idx then A.ramps[key] = nil
    else
      local x = math.min(1, (t - r.t0) / A.FADE)
      local v = r.v0 + (r.v1 - r.v0) * x
      reaper.SetTrackSendInfo_Value(r.src, 0, idx, "D_VOL", v)
      if x >= 1 then
        if r.close then                                -- ferme : mute, puis on remet le niveau (reouverture au dernier niveau)
          reaper.SetTrackSendInfo_Value(r.src, 0, idx, "B_MUTE", 1)
          reaper.SetTrackSendInfo_Value(r.src, 0, idx, "D_VOL", r.final or r.v0)
          LPF.aux_mute_dups(r.src, r.dst, idx)
        end
        A.ramps[key] = nil
      end
    end
  end
end

-- sends PROPRES d'une entree : { [a] = { on = bool, vol = n } }, memorises dans la piste (survit au projet)
function LPF.aux_own(k, tr)
  local A = VL.AUX
  if A.own[k] then return A.own[k] end
  local own = {}
  local _, s = reaper.GetSetMediaTrackInfo_String(tr, A.KEY, "", false)
  local a = 0
  for on, v in (s or ""):gmatch("(%d):([%d%.]+)") do a = a + 1; own[a] = { on = on == "1", vol = tonumber(v) or 1 } end
  for b = 1, LPF.aux_count() do                        -- rien de memorise : l'etat actuel des envois REAPER
    if not own[b] then
      local aux = LPF.aux_track(b)
      local o, v = false, nil
      if aux then o, v = LPF.aux_get(tr, aux) end
      own[b] = { on = o, vol = v or 1 }
    end
  end
  A.own[k] = own
  return own
end
function LPF.aux_own_save(k, tr)
  local own, p = VL.AUX.own[k], {}
  if not (own and tr) then return end
  for a = 1, LPF.aux_count() do p[a] = (own[a].on and "1" or "0") .. ":" .. string.format("%.4f", own[a].vol) end
  reaper.GetSetMediaTrackInfo_String(tr, VL.AUX.KEY, table.concat(p, " "), true)
end

function LPF.aux_has_loop(i)
  local L = S.loopers[i]
  return L ~= nil and (reaper.gmem_read(100 + i - 1) or 0) > 0 and (L.length or 0) > 0
end
function LPF.aux_any_len(i)
  for p = 0, 2 do if (reaper.gmem_read(1000 + (i - 1) * 600 + p * 200 + 46) or 0) > 0 then return true end end
  return false
end
function LPF.aux_recording(i) local st = S.loopers[i] and S.loopers[i].state return st == 1 or st == 3 or st == 4 or st == 5 or st == 6 end

-- sends qu'un looper impose a l'entree k (nil = aucun looper avec boucle ne l'alimente)
function LPF.aux_imposed(k, tracks)
  local cand = {}
  local reach = LPF.reachable_loopers(k)
  for i = 1, NLOOP do if reach[i] and LPF.aux_has_loop(i) and tracks.loopers[i] then cand[#cand + 1] = i end end
  if #cand == 0 then return nil end
  local pick
  for _, i in ipairs(cand) do if LPF.aux_recording(i) then pick = i break end end
  if not pick then for _, i in ipairs(cand) do if i == S.sel_looper then pick = i break end end end
  local list = pick and { pick } or cand
  local out = {}
  for a = 1, LPF.aux_count() do
    local aux, best = LPF.aux_track(a), nil
    for _, i in ipairs(list) do
      local o, v = false, nil
      if aux then o, v = LPF.aux_get(tracks.loopers[i], aux) end
      if o and (not best or v > best.vol) then best = { on = true, vol = v } end
    end
    out[a] = best or { on = false, vol = 1 }
  end
  return out
end

-- COPIE AU REC : le looper i prend les sends propres de ses entrees (plus grand niveau par aux) et les garde
function VL.aux_copy_on_rec(i, tracks)
  local ltr = tracks.loopers[i]
  if not ltr then return end
  local srcs = {}
  for k = 1, NIN do if S.routing.in_l[k][i] and tracks.inputs[k] then srcs[#srcs + 1] = k end end
  if #srcs == 0 then return end
  local names = {}
  for a = 1, LPF.aux_count() do
    local aux, best = LPF.aux_track(a), nil
    for _, k in ipairs(srcs) do
      local o = LPF.aux_own(k, tracks.inputs[k])[a]
      if o and o.on and (not best or o.vol > best) then best = o.vol end
    end
    if aux then
      local _, cv = LPF.aux_get(ltr, aux)
      LPF.aux_apply(ltr, aux, best ~= nil, best or cv or 1, "l" .. i .. ":" .. a)
      if best then names[#names + 1] = "aux" .. a end
    end
  end
  log("info", "L%d REC : sends des entrees copies (%s)", i, #names > 0 and table.concat(names, " ") or "aucun")
end

-- 27 nov. : sends d'un looper qui n'a pas encore de boucle = ceux de ses sources (plus grand niveau ouvert par aux ; aucune source
-- ouverte = ferme). Sources : entrees routees (reglage propre, le « in mute » ne compte pas) et loopers routes vers lui (send reel).
-- Sans aucune source : on ne touche a rien (reglage a la main garde).
function VL.aux_follow_src(i, tracks, cleared)
  -- 27 nov. 18h : sources = entrees ET loopers routes vers lui ; on n'agit que quand le reglage des sources CHANGE
  -- (ou au Clear) : un reglage fait a la main sur le looper n'est jamais ecrase (l'utilisateur est toujours prioritaire).
  local A = VL.AUX
  A.fsig = A.fsig or {}
  local ltr = tracks.loopers[i]
  local ins = {}
  for k = 1, NIN do if tracks.inputs[k] and LPF.aux_routed(tracks.inputs[k], ltr, S.routing.in_l[k][i]) then ins[#ins + 1] = k end end
  local lps = {}
  for j = 1, NLOOP do
    if j ~= i and tracks.loopers[j] and LPF.aux_routed(tracks.loopers[j], ltr, S.routing.l_l[j] and S.routing.l_l[j][i]) then lps[#lps + 1] = j end
  end
  if #ins == 0 and #lps == 0 and not cleared then A.fsig[i] = nil return end
  local want, sig = {}, {}
  for a = 1, LPF.aux_count() do
    local best
    for _, k in ipairs(ins) do
      local o = LPF.aux_own(k, tracks.inputs[k])[a]
      if o and o.on and (not best or o.vol > best) then best = o.vol end
      sig[#sig + 1] = (o and o.on) and string.format("%.3f", o.vol) or "-"    -- signature = etat de CHAQUE source
    end
    local aux = LPF.aux_track(a)
    for _, j in ipairs(lps) do
      local w = A.w["l" .. j .. ":" .. a]
      local o, v = false, nil
      if aux then o, v = LPF.aux_get(tracks.loopers[j], aux) end
      if w then o, v = w.open, w.vol end
      if o and v and (not best or v > best) then best = v end
      sig[#sig + 1] = (o and v) and string.format("%.3f", v) or "-"
    end
    want[a] = best
  end
  sig = table.concat(sig, ",") .. "|" .. table.concat(ins, ",") .. "|" .. table.concat(lps, ",")
  if A.fsig[i] == sig and not cleared then return end
  A.fsig[i] = sig
  for a = 1, LPF.aux_count() do
    local aux = LPF.aux_track(a)
    if aux and not LPF.aux_get(aux, ltr) then             -- pas si l'aux revient dans ce looper (feedback)
      local key = "l" .. i .. ":" .. a
      local w = A.w[key]
      local co, cv = LPF.aux_get(ltr, aux)
      if w then co, cv = w.open, w.vol end
      local best = want[a]
      if (co and true or false) ~= (best ~= nil) or (best and math.abs((cv or 0) - best) > 1e-4) then
        if best or cv then LPF.aux_apply(ltr, aux, best ~= nil, best or cv or 1, key) end
      end
    end
  end
end

-- 27 nov. (demande) : le LOOPER SELECTIONNE (avec une boucle ou un REC lance) donne ses sends aux entrees qui lui sont routees
-- (ouvert / ferme et niveau, a l'identique) : au moment ou il est selectionne, et chaque fois que ses sends changent.
-- Entre deux, les entrees restent reglables librement.
function VL.aux_sel_give(tracks)
  local A = VL.AUX
  local i = S.sel_looper
  local ltr = i and tracks.loopers[i]
  local st = i and S.loopers[i] and S.loopers[i].state
  if not ltr or not (st == 1 or st == 7 or st == 8 or LPF.aux_has_loop(i)) then A.give = nil return end
  local sig, vals = { tostring(i) }, {}
  for a = 1, LPF.aux_count() do
    local aux = LPF.aux_track(a)
    local o, v = false, nil
    if aux then o, v = LPF.aux_get(ltr, aux) end
    local w = A.w["l" .. i .. ":" .. a]
    if w then o, v = w.open, w.vol end
    vals[a] = { on = o and true or false, vol = v }
    sig[#sig + 1] = (o and "1" or "0") .. string.format("%.3f", v or 0)
  end
  sig = table.concat(sig, ",")
  if A.give == sig then return end
  A.give = sig
  for k = 1, NIN do
    local itr = tracks.inputs[k]
    if S.routing.in_l[k][i] and itr then
      local own = LPF.aux_own(k, itr)
      for a = 1, LPF.aux_count() do
        local x = vals[a]
        own[a] = { on = x.on, vol = x.vol or own[a].vol }      -- les aux que le looper n'a pas sont enlevees (reouvrables a la main)
      end
      LPF.aux_own_save(k, itr)
    end
  end
end

-- coeur : applique les regles a toutes les entrees (appele en continu par VL.tick et a chaque changement de routing)
function VL.update_aux_follow()
  if VL.config.follow_aux_sends == false then return end
  if not (reaper and reaper.CountTracks) or VL.mirror_mode then return end
  local tracks = VL.resolve_tracks(false)
  local A = VL.AUX
  -- 1) 27 nov. (demande de l'utilisateur) : tant que le 1er REC n'est pas sorti (looper vide, attente, 1er REC), les sends du
  --    looper vers les aux SUIVENT ses sources A LA LETTRE (entrees et loopers routes vers lui ; aucune source ouverte = ferme).
  --    Des que le 1er REC est LANCE (attente 7, REC 1, sortie 8) et jusqu'au Clear : on ne touche plus a rien (reglage a la main libre).
  -- 27 nov. 18h15 (decision de l'utilisateur : « on laisse l'utilisateur gerer ses affectations, sans rien automatiser ») :
  -- plus de suivi des sources, plus de don du looper selectionne, plus de coupure des sends au in mute, plus de fermeture auto.
  -- Restent : les commandes (pads C5-C8, rushes, MIDI Learn, 8Waves), les fondus et la publication.
  if VL.config.aux_auto then VL.aux_sel_give(tracks) end
  for i = 1, VL.config.aux_auto and NLOOP or 0 do
    local st = S.loopers[i] and S.loopers[i].state
    -- 27 nov. 18h30 (signale : couper l'aux de IN1 le coupait aussi dans L1 qui tournait) : un looper qui joue, enregistre,
    -- attend ou a quelque chose en memoire (une des 3 parts) n'est PLUS vide, et le reste (drapeau collant A.busy) jusqu'au
    -- vrai Clear (etat 0 et plus aucune longueur sur les 3 parts, looper vivant).
    A.busy = A.busy or {}
    -- 27 nov. 18h40 : un looper vide a l'arret ou en lecture « a vide » (etat 2..6 sans longueur) reste vide ; le REC lance (1, 7, 8)
    -- ou une longueur sur une part = occupe ; retour a vide des qu'il n'y a plus ni REC ni longueur (sans exiger le battement).
    local anylen = LPF.aux_any_len(i) or ((S.loopers[i] and S.loopers[i].length or 0) > 0)
    if st == 1 or st == 7 or st == 8 or anylen then A.busy[i] = true
    else A.busy[i] = false end
    local empty = not A.busy[i]
    if tracks.loopers[i] and empty then VL.aux_follow_src(i, tracks, A.empty[i] == false) end   -- Clear (boucle -> vide) : on enleve tout
    A.empty[i] = empty
    A.prev[i] = st
  end
  -- 2) entrees : in mute > impose par un looper avec boucle > sends propres
  for k = 1, NIN do
    local tr = tracks.inputs[k]
    if tr then
      local own = LPF.aux_own(k, tr)
      local cut = VL.config.aux_auto and reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND") == 0
      local imp = nil                                   -- 27 nov. : plus d'imposition looper -> entree (chaque entree garde ses sends)
      for a = 1, LPF.aux_count() do
        local aux = LPF.aux_track(a)
        if aux then
          local key = "in" .. k .. ":" .. a
          local o, v = LPF.aux_get(tr, aux)
          local w = A.w[key]
          if not cut and not imp and not A.ramps[key] and w and (o ~= w.open or (o and v and math.abs(v - w.vol) > 1e-3)) then
            own[a] = { on = o, vol = v or own[a].vol }   -- reglage manuel dans REAPER pendant que l'entree est libre : devient le sien
            LPF.aux_own_save(k, tr)
          end
          local base = (imp and imp[a]) or own[a]
          local want = cut and { on = false, vol = base.vol } or base   -- in mute : ferme, le niveau voulu reste pret pour la reouverture
          local wvol = (want.on or cut) and want.vol or own[a].vol
          if A.ramps[key] then
            if w and (w.open ~= want.on or math.abs(w.vol - wvol) > 1e-4) then LPF.aux_apply(tr, aux, want.on, wvol, key) end
          elseif o ~= want.on or (want.on and v and math.abs(v - want.vol) > 1e-4) then
            LPF.aux_apply(tr, aux, want.on, wvol, key)   -- impose / in mute : un reglage manuel est remis en place
          end
          A.w[key] = { open = want.on, vol = wvol }
        end
      end
    end
  end
  -- 3) garde-fou : un envoi aux -> looper est coupe si ce looper envoie aussi vers cette aux (boucle de feedback)
  for i = 1, VL.config.aux_auto and NLOOP or 0 do
    local ltr = tracks.loopers[i]
    for a = 1, LPF.aux_count() do
      local aux = ltr and LPF.aux_track(a)
      if aux then
        local rx = LPF.aux_get(aux, ltr)
        if rx and LPF.aux_get(ltr, aux) then
          LPF.aux_apply(aux, ltr, false, 1, "rx" .. i .. ":" .. a)
          log("warn", "aux%d -> L%d coupe : L%d envoie aussi vers aux%d (boucle de feedback)", a, i, i, a)
        end
      end
    end
  end
  VL.aux_publish(tracks)
end

-- 27 nov. : tableau de bord des sends (lu par 8Waves, plus tard le web) : gmem 6098 = 1re piste aux, 6099 = nombre ;
-- 6100 + (i-1)*8 + (a-1) = send du looper i vers l'aux a, 6164 + (k-1)*8 + (a-1) = send REEL de l'entree k
-- (niveau > 0 = ouvert, -niveau = ferme avec ce niveau en memoire, 0 = pas d'envoi) ; 6228 + (i-1)*8 + (a-1) = 1 si aux a -> looper i
-- 27 nov. : diagnostic sans message (fichier Dripsody_aux_diag.txt du dossier de REAPER, 40 dernieres commandes)
function VL.aux_diag(tag, tracks)
  if VL_TEST or not (reaper.GetResourcePath and io and io.open) then return end
  local A, L = VL.AUX, {}
  L[#L + 1] = string.format("== %s  %s  build %s  sel L%s", os.date("%H:%M:%S"), tag, tostring(VL.BUILD), tostring(S.sel_looper))
  for i = 1, NLOOP do
    local ltr = tracks.loopers[i]
    if ltr then
      local ins, lps, ss = {}, {}, {}
      for k = 1, NIN do if tracks.inputs[k] and LPF.aux_routed(tracks.inputs[k], ltr, S.routing.in_l[k][i]) then ins[#ins + 1] = "IN" .. k .. (S.routing.in_l[k][i] and "" or "(reaper)") end end
      for j = 1, NLOOP do if j ~= i and tracks.loopers[j] and LPF.aux_routed(tracks.loopers[j], ltr, S.routing.l_l[j] and S.routing.l_l[j][i]) then lps[#lps + 1] = "L" .. j end end
      for a = 1, LPF.aux_count() do
        local aux = LPF.aux_track(a)
        local o, v = false, nil
        if aux then o, v = LPF.aux_get(ltr, aux) end
        local nd = 0
        if aux then for j = 0, reaper.GetTrackNumSends(ltr, 0) - 1 do if reaper.GetTrackSendInfo_Value(ltr, 0, j, "P_DESTTRACK") == aux then nd = nd + 1 end end end
        ss[#ss + 1] = "aux" .. a .. "=" .. (v == nil and "-" or ((o and "ON" or "off") .. string.format("%.2f", v))) .. (nd > 1 and ("x" .. nd) or "") .. (A.ramps["l" .. i .. ":" .. a] and ((A.ramps["l" .. i .. ":" .. a].close) and "(se ferme)" or "(s'ouvre)") or "")
      end
      local st = S.loopers[i] and S.loopers[i].state
      L[#L + 1] = string.format("L%d etat %s len %s busy %s | sources %s %s | %s", i, tostring(st),
        tostring(S.loopers[i] and S.loopers[i].length), tostring(A.busy and A.busy[i]), table.concat(ins, ","), table.concat(lps, ","), table.concat(ss, " "))
    end
  end
  for k = 1, NIN do
    local own = A.own[k]
    if own then
      local ss = {}
      for a = 1, LPF.aux_count() do ss[#ss + 1] = "aux" .. a .. "=" .. ((own[a] and own[a].on) and "ON" or "off") end
      L[#L + 1] = "IN" .. k .. " propre : " .. table.concat(ss, " ")
    end
  end
  A.diag = A.diag or {}
  A.diag[#A.diag + 1] = table.concat(L, "\n")
  while #A.diag > 40 do table.remove(A.diag, 1) end
  local f = io.open(reaper.GetResourcePath() .. "/Dripsody_aux_diag.txt", "w")
  if f then f:write(table.concat(A.diag, "\n\n"), "\n") f:close() end
end

function VL.aux_publish(tracks)
  if not reaper.gmem_write then return end
  local A = VL.AUX
  local function enc(src, dst, key)
    local w = A.w[key]
    if w then return w.open and math.max(1e-4, w.vol) or -math.max(1e-4, w.vol) end
    local o, v = LPF.aux_get(src, dst)
    if v == nil then return 0 end
    return o and math.max(1e-4, v) or -math.max(1e-4, v)
  end
  reaper.gmem_write(6098, VL.config.aux_track_first or 20); reaper.gmem_write(6099, LPF.aux_count())
  for a = 1, 8 do
    local aux = (a <= LPF.aux_count()) and LPF.aux_track(a) or nil
    for i = 1, NLOOP do
      local ltr = tracks.loopers[i]
      reaper.gmem_write(6100 + (i - 1) * 8 + (a - 1), (aux and ltr) and enc(ltr, aux, "l" .. i .. ":" .. a) or 0)
      reaper.gmem_write(6228 + (i - 1) * 8 + (a - 1), (aux and ltr and LPF.aux_get(aux, ltr)) and 1 or 0)
    end
    for k = 1, NIN do
      local itr = tracks.inputs[k]
      local pv = (aux and itr) and enc(itr, aux, "in" .. k .. ":" .. a) or 0
      if pv == 0 and aux and itr then      -- 10 dec. : pas d envoi REAPER reel -> valeur MEMORISEE de l envoi propre de l entree (sinon le knob d envoi retombait a 0)
        local o = LPF.aux_own(k, itr)[a]
        if o and o.vol and o.vol > 0 then pv = o.on and math.max(1e-4, o.vol) or -math.max(1e-4, o.vol) end
      end
      reaper.gmem_write(6164 + (k - 1) * 8 + (a - 1), pv)
    end
  end
end

-- commandes des rushes (ExtState NowUndo_VLcmd/q) :
--   aux_l_<i>_<a>_<v>  : send du looper i vers l'aux a   | v = niveau en millièmes (500 = 0,5) ou on / off / tog
--   aux_in_<k>_<a>_<v> : send PROPRE de l'entree k vers l'aux a (s'applique quand aucun looper ne l'impose)
--   auxrx_<i>_<a>_<m>  : envoi de l'aux a vers le looper i (on / off / tog)
-- 10 dec. : dry/wet COMMUN des 4 slots d'effets : fxwet_l_<i>_<milliemes> (looper i, slots 1-4) / fxwet_in_<k>_<milliemes> (entree k, slots 2-5)
function VL.fxwet_cmd(name)
  if VL.mirror_mode or not (reaper and reaper.CountTracks) then return false end
  local kind, n, v = name:match("^fxwet_(%a+)_(%d+)_(%d+)$")
  n, v = tonumber(n), tonumber(v)
  if not (kind and n and v) then return false end
  local tracks = VL.resolve_tracks(false)
  local tr = (kind == "in") and tracks.inputs[n] or tracks.loopers[n]
  if not tr then return false end
  local w, done = math.max(0, math.min(1, v / 1000)), 0
  for slot = 1, NSLOT do
    local fx = LPF.fx_index_for_slot(tr, slot, kind ~= "in")
    if fx then
      local pi = reaper.TrackFX_GetParamFromIdent and reaper.TrackFX_GetParamFromIdent(tr, fx, ":wet") or -1
      if pi and pi >= 0 then reaper.TrackFX_SetParam(tr, fx, pi, w); done = done + 1 end
    end
  end
  return done > 0
end
-- 10 dec. : panoramique de la piste : pan_l_<i>_<v> (looper i) / pan_in_<k>_<v> (entree k), v = (pan + 1) * 1000 (0 = gauche, 1000 = centre, 2000 = droite)
function VL.pan_cmd(name)
  local function dg(txt)                                            -- diagnostic sans message : Dripsody_pan_diag.txt (dossier de REAPER, 60 lignes)
    pcall(function()
      local p = reaper.GetResourcePath() .. "/Dripsody_pan_diag.txt"
      local f = io.open(p, "r"); local t = f and f:read("*a") or ""; if f then f:close() end
      local lines = {}; for ln in t:gmatch("[^\n]+") do lines[#lines + 1] = ln end
      lines[#lines + 1] = os.date("%H:%M:%S") .. " [10dec-pan2] " .. name .. " : " .. txt
      while #lines > 60 do table.remove(lines, 1) end
      f = io.open(p, "w"); if f then f:write(table.concat(lines, "\n") .. "\n"); f:close() end
    end)
  end
  if VL.mirror_mode or not (reaper and reaper.CountTracks) then return false end
  local kind, n, v = name:match("^pan_(%a+)_(%d+)_(%d+)$")
  n, v = tonumber(n), tonumber(v)
  if not (kind and n and v) then dg("nom illisible"); return false end
  local tracks = VL.resolve_tracks(false)
  local tr = (kind == "in") and tracks.inputs[n] or tracks.loopers[n]
  if not tr then dg("piste introuvable"); return false end
  local old = reaper.GetMediaTrackInfo_Value and reaper.GetMediaTrackInfo_Value(tr, "D_PAN")
  local want = math.max(-1, math.min(1, v / 1000 - 1))
  reaper.SetMediaTrackInfo_Value(tr, "D_PAN", want)
  if reaper.TrackList_AdjustWindows then reaper.TrackList_AdjustWindows(false) end   -- rafraichit le bouton de pan des pistes
  if reaper.UpdateArrange then reaper.UpdateArrange() end
  local now = reaper.GetMediaTrackInfo_Value and reaper.GetMediaTrackInfo_Value(tr, "D_PAN")
  dg(string.format("%s %d : %s -> voulu %.3f, relu %s", kind, n, tostring(old), want, tostring(now)))
  return true
end
-- 11 dec. : gain (volume) de la piste d'une ENTREE : gain_in_<k>_<milliemes du niveau lineaire> (1000 = 0 dB)
function VL.gain_cmd(name)
  if VL.mirror_mode or not (reaper and reaper.CountTracks) then return false end
  local k, v = name:match("^gain_in_(%d+)_(%d+)$")
  k, v = tonumber(k), tonumber(v)
  if not (k and v) then return false end
  local tr = VL.resolve_tracks(false).inputs[k]
  if not tr then return false end
  reaper.SetMediaTrackInfo_Value(tr, "D_VOL", math.max(0, math.min(4, v / 1000)))
  if reaper.TrackList_AdjustWindows then reaper.TrackList_AdjustWindows(false) end
  return true
end
function VL.aux_cmd(name)
  if not (reaper and reaper.CountTracks) then return false end
  local tracks = VL.resolve_tracks(false)
  local kind, n, a, v = name:match("^aux_(%a+)_(%d+)_(%d+)_(%w+)$")
  n, a = tonumber(n), tonumber(a)
  if kind == "in" and n == 0 then n = VL.sel_in() end            -- 27 nov. : in0 = entree selectionnee
  if kind and a and a >= 1 and a <= LPF.aux_count() then
    local aux = LPF.aux_track(a)
    if not aux then log("warn", "piste aux%d (piste %d) introuvable", a, (VL.config.aux_track_first or 20) + a - 1) return true end
    local lvl = tonumber(v)
    if kind == "l" and n >= 1 and n <= NLOOP and tracks.loopers[n] then
      local ltr = tracks.loopers[n]
      local o, cv = LPF.aux_get(ltr, aux)
      local open, vol = o, cv or 1
      if lvl then vol = lvl / 1000; open = vol > 0; if vol <= 0 then vol = cv or 1 end
      elseif v == "on" then open = true elseif v == "off" then open = false elseif v == "tog" then open = not o end
      if open and LPF.aux_get(aux, ltr) then log("warn", "L%d -> aux%d refuse : aux%d envoie deja vers L%d (feedback)", n, a, a, n) return true end
      LPF.aux_apply(ltr, aux, open, vol, "l" .. n .. ":" .. a)
      log("info", "L%d -> aux%d : %s", n, a, open and string.format("%.2f", vol) or "ferme")
    elseif kind == "in" and n >= 1 and n <= NIN and tracks.inputs[n] then
      local own = LPF.aux_own(n, tracks.inputs[n])
      local o = own[a]
      if lvl then if lvl > 0 then o.vol = lvl / 1000; o.on = true else o.on = false end
      elseif v == "on" then o.on = true elseif v == "off" then o.on = false elseif v == "tog" then o.on = not o.on end
      LPF.aux_own_save(n, tracks.inputs[n])
      log("info", "IN%d -> aux%d : %s", n, a, o.on and string.format("%.2f", o.vol) or "ferme")
      VL.update_aux_follow()
      VL.aux_diag("IN" .. n .. " aux" .. a .. " " .. (o.on and "on" or "off"), tracks)
    end
    return true
  end
  local ri, ra, rm = name:match("^auxrx_(%d+)_(%d+)_(%a+)$")
  ri, ra = tonumber(ri), tonumber(ra)
  if ri and ra and ri >= 1 and ri <= NLOOP and ra >= 1 and ra <= LPF.aux_count() then
    local aux, ltr = LPF.aux_track(ra), tracks.loopers[ri]
    if not (aux and ltr) then return true end
    local o = LPF.aux_get(aux, ltr)
    local open = (rm == "on") or (rm == "tog" and not o)
    if open and LPF.aux_get(ltr, aux) then
      log("warn", "aux%d -> L%d refuse : L%d envoie deja vers aux%d (boucle de feedback)", ra, ri, ri, ra)
      return true
    end
    LPF.aux_apply(aux, ltr, open, 1, "rx" .. ri .. ":" .. ra)
    log("info", "aux%d -> L%d : %s", ra, ri, open and "ouvert" or "ferme")
    return true
  end
  return false
end

-- tick : fondus a chaque passage, regles 10 fois par seconde
-- 30 nov. : PRESETS DU SLICER EN FICHIERS. Export = le looper copie son preset courant dans le presse-papiers gmem (cmd 42,
-- 125000..125539, jeton 125999), puis on l'ecrit dans un fichier choisi (dialogue). Import = fichier -> presse-papiers -> cmd 43
-- (colle dans le preset courant du looper vise). Demandes : boutons i / e du JSFX (gmem 125990 looper, 125991 1 = export /
-- 2 = import, 125992 jeton), page web / rushes (file NowUndo_VLcmd/q : slexp_<n>, slimp_<n>, slclr_<n>).
VL.SLF = { N = 540, ext = "dslicer", tok = nil, job = nil }
function VL.slf_dir()
  local d = reaper.GetResourcePath() .. "/Data/NowUndo_Slicer"
  if reaper.RecursiveCreateDirectory then reaper.RecursiveCreateDirectory(d, 0) end
  return d
end
function VL.slf_export(n)
  if not (n and n >= 1 and n <= NLOOP) then return end
  VL.SLF.job = { n = n, t0 = now(), tok = reaper.gmem_read(125999) or 0 }
  gmem_write_cmd(n, 42)
end
function VL.slf_write(n)
  local F = VL.SLF
  local vals = {}
  for k = 0, F.N - 1 do vals[#vals + 1] = string.format("%.10g", reaper.gmem_read(125000 + k) or 0) end
  local pr = math.floor((reaper.gmem_read(125997) or 1) + .5)
  local dir = VL.slf_dir()
  local def = string.format("L%d preset %d.%s", n, pr, F.ext)
  local path
  if reaper.JS_Dialog_BrowseForSaveFile then
    local ok, f = reaper.JS_Dialog_BrowseForSaveFile("Exporter le preset Slicer du looper " .. n, dir, def,
      "Preset Slicer Dripsody (*." .. F.ext .. ")\0*." .. F.ext .. "\0\0")
    if ok ~= 1 or not f or f == "" then return end
    path = f
  else
    local ok, nm = reaper.GetUserInputs("Exporter le preset Slicer du looper " .. n, 1, "Nom du fichier :,extrawidth=200", def:gsub("%." .. F.ext .. "$", ""))
    if not ok or nm == "" then return end
    path = dir .. "/" .. nm
  end
  if not path:lower():match("%." .. F.ext .. "$") then path = path .. "." .. F.ext end
  local fh = io.open(path, "w"); if not fh then return end
  fh:write("DRIPSODY_SLICER_PRESET 1\n", string.format("looper %d preset %d\n", n, pr), F.N, "\n", table.concat(vals, " "), "\n")
  fh:close()
  log("info", "preset Slicer de L%d exporte : %s", n, path)
end
function VL.slf_import(n)
  if not (n and n >= 1 and n <= NLOOP) then return end
  local F = VL.SLF
  local dir = VL.slf_dir()
  local path
  if reaper.JS_Dialog_BrowseForOpenFiles then
    local ok, f = reaper.JS_Dialog_BrowseForOpenFiles("Importer un preset Slicer dans le looper " .. n, dir, "",
      "Preset Slicer Dripsody (*." .. F.ext .. ")\0*." .. F.ext .. "\0\0", false)
    if ok ~= 1 or not f or f == "" then return end
    path = f
  else
    local ok, f = reaper.GetUserFileNameForRead(dir .. "/", "Importer un preset Slicer dans le looper " .. n, F.ext)
    if not ok or not f or f == "" then return end
    path = f
  end
  local fh = io.open(path, "r"); if not fh then return end
  local txt = fh:read("*a"); fh:close()
  if not txt:match("^DRIPSODY_SLICER_PRESET") then log("warn", "pas un preset Slicer : %s", path); return end
  local vals, i = {}, 0
  local body = txt:gsub("^[^\n]*\n[^\n]*\n[^\n]*\n", "")
  for v in body:gmatch("[^%s]+") do i = i + 1; vals[i] = tonumber(v) or 0 end
  if i < 20 then return end
  for k = 0, F.N - 1 do reaper.gmem_write(125000 + k, vals[k + 1] or 0) end
  reaper.gmem_write(125000, 1)
  reaper.gmem_write(125998, 0)
  reaper.gmem_write(125999, (reaper.gmem_read(125999) or 0) + 1)
  gmem_write_cmd(n, 43)
  log("info", "preset Slicer importe dans L%d : %s", n, path)
end
function VL.slf_tick(t)
  if VL.mirror_mode or not (reaper and reaper.gmem_read) then return end
  local F = VL.SLF
  local tk = reaper.gmem_read(125992) or 0
  if F.tok == nil then F.tok = tk end
  if tk ~= F.tok then                                  -- boutons i / e du JSFX
    F.tok = tk
    local n, what = math.floor((reaper.gmem_read(125990) or 0) + .5), math.floor((reaper.gmem_read(125991) or 0) + .5)
    if what == 1 then VL.slf_export(n) elseif what == 2 then VL.slf_import(n) end
  end
  local J = F.job
  if J then
    if (reaper.gmem_read(125999) or 0) > J.tok and math.floor((reaper.gmem_read(125998) or 0) + .5) == J.n then
      F.job = nil; VL.slf_write(J.n)
    elseif (t or now()) - J.t0 > 2 then F.job = nil; log("warn", "export du preset Slicer : L%d n'a pas repondu", J.n) end
  end
end
function VL.aux_tick(t)
  if VL.mirror_mode or not (reaper and reaper.CountTracks) then return end
  VL.aux_ramps(t)
  if t - (VL.AUX.t or 0) < 0.1 then return end
  VL.AUX.t = t
  local ok, err = pcall(VL.update_aux_follow)
  if not ok and VL._aux_err ~= err then VL._aux_err = err; log("error", "sends aux : %s", tostring(err)) end
end

-- 4 dec. : un looper contient des NOTES (zone 112000 + (i*3+part)*20 + 10) : l'instrument de l'entree les rejoue, on ne le coupe pas
function VL.midi_loops_playing()
  if not (reaper.gmem_read and VL.gmem_ok ~= false) then return false end
  for i = 0, NLOOP - 1 do
    for part = 0, 2 do
      if (reaper.gmem_read(112000 + (i * 3 + part) * 20 + 10) or 0) > 0 then return true end
    end
  end
  return false
end
function VL.update_input_mutes()
  if not (reaper and reaper.CountTracks) then return end
  local ok_aux, err_aux = pcall(VL.update_aux_follow)
  if not ok_aux and VL._aux_err ~= err_aux then VL._aux_err = err_aux; log("error", "sends effets : %s", tostring(err_aux)) end
  if S.cfg.auto_mute_unrouted_inputs == false then return end   -- nil (config ecrasee par la synchro) = actif
  local tracks = VL.resolve_tracks(false)
  local R = S.routing.in_l
  VL._mm = VL._mm or {}
  local changed = false
  for k = 1, NIN do
    local tr = tracks.inputs[k]
    if tr then
      -- ACTIF = au moins un pad IN->looper allume (etat du script). Les sends REAPER ne sont que relus pour comparaison.
      local active = false
      for i = 1, NLOOP do
        if R[k][i] then active = true; break end
      end
      local real = LPF.input_has_active_send(tr, tracks.loopers)
      if real ~= active and VL._mm[k] ~= (tostring(active) .. tostring(real)) then
        VL._mm[k] = tostring(active) .. tostring(real)
        log("warn", "IN%d : pad=%s mais sends REAPER=%s (ecart)", k, tostring(active), tostring(real))
      elseif real == active then
        VL._mm[k] = nil
      end
      -- 30 nov. : une entree qui contient un instrument n'est jamais coupee (les boucles MIDI le jouent meme quand l'entree
      -- n'est plus affectee a un looper)
      -- 4 dec. : cette protection ne vaut QUE si l'entree est en mode MIDI ; en mode AUDIO on revient a l'ancienne regle (entree sans
      -- looper = coupee, meme avec un VST dans le container)
      local inst = (VL.in_is_midi(k) or VL.midi_loops_playing()) and LPF.find_instr(tr) ~= nil   -- 1er dec. : aussi un VST dans le container d'instrument
      local ch = LPF.set_input_silent(tr, not active and not inst)
      if ch then
        changed = true
        log("info", "IN%d : %s", k, active and "demutee (send actif)" or "mutee (aucun send actif)")
      end
      VL._sig = VL._sig or {}
      local sig = tostring(active) .. tostring(real) .. reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND") .. reaper.GetMediaTrackInfo_Value(tr, "B_MUTE")
      if VL._sig[k] ~= sig then
        VL._sig[k] = sig
        local _, nm = reaper.GetTrackName(tr)
        dbg("IN%d '%s' : pad=%s sendsREAPER=%s -> ecrit=%s | lu : parent=%s mute=%s", k, nm, tostring(active), tostring(real),
            tostring(ch), tostring(reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND")), tostring(reaper.GetMediaTrackInfo_Value(tr, "B_MUTE")))
      end
    end
  end
  if changed and reaper.UpdateArrange then reaper.UpdateArrange() end
end

function VL.apply_routing(edges)
  if not (reaper and reaper.CountTracks) then return end
  if VL.mirror_mode or rawget(_G, "VL_TEST") then return end   -- seul le Launchpad principal ecrit sur les pistes (pas le miroir)
  edges = edges or VL.routing_edges()
  local tracks = VL.resolve_tracks(true)
  for _, e in ipairs(edges) do
    local src, dst
    if e.kind == "in_l" then
      src = tracks.inputs[e.a]; dst = tracks.loopers[e.b]
    elseif e.kind == "l_l" then
      src = tracks.loopers[e.a]; dst = tracks.loopers[e.b]
    end
    if src and dst then LPF.set_send_open(src, dst, e.open, e.gain_db or 0) end
  end
  VL.in_apply_all()                                   -- 30 nov. : entrees en mode MIDI -> canaux 5/6 des loopers
  VL.update_input_mutes()
end

function VL.set_auto_mute_unrouted(on)
  S.cfg.auto_mute_unrouted_inputs = not not on
  if not S.cfg.auto_mute_unrouted_inputs then
    local tracks = VL.resolve_tracks(true)
    for k = 1, NIN do LPF.clear_input_automute(tracks.inputs[k]) end
  else
    VL.update_input_mutes()
  end
end

function VL.toggle_auto_mute_unrouted()
  VL.set_auto_mute_unrouted(S.cfg.auto_mute_unrouted_inputs == false)
end

-- Sortie du PARENT d'une entree IN (page 2, appui long sur l'une de ses 8 cases).
-- L'etat est lu directement dans REAPER (B_MAINSEND) : il survit au redemarrage et suit tes changements manuels.
function VL.input_parent_cut(k)
  if not (reaper and reaper.GetMediaTrackInfo_Value) then return false end
  local tr = VL.resolve_tracks(false).inputs[k]
  return tr ~= nil and reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND") == 0
end
function VL.set_input_parent(k, on)            -- on = true : dans le parent | false : sortie du parent
  if not (reaper and reaper.SetMediaTrackInfo_Value) then return false end
  local tr = VL.resolve_tracks(false).inputs[k]
  if not tr then return false end
  local want = on and 1 or 0
  if reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND") == want then return false end
  reaper.SetMediaTrackInfo_Value(tr, "B_MAINSEND", want)
  if reaper.UpdateArrange then reaper.UpdateArrange() end
  log("info", "IN%d : parent %s", k, on and "reactive" or "coupe")
  return true
end

--------------------------------------------------------------------------
-- FX inserts : 4 slots par IN (haut page FX) + 4 slots par looper (bas)
-- Slot N = N-ieme effet "utile" sur la piste (les JSFX nowundo sont ignores sur les L).
--------------------------------------------------------------------------
function LPF.is_nowundo_fx(tr, fx)
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  nm = (nm or ""):lower()
  for _, pat in ipairs(VL.config.fx_patterns or {}) do
    if nm:find(pat, 1, true) then return true end
  end
  return false
end

-- 5 dec. : JSFX NU_SH (S&H rapide, pose / retire par nowundo_mod.lua en fin de chaine) : jamais un slot d'effet, sur aucune piste
function LPF.is_sh_helper(tr, fx)
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  nm = (nm or ""):lower()
  return nm:find("dripsody s&h", 1, true) ~= nil or nm:find("nu_sh", 1, true) ~= nil
end
-- Retourne l'index TrackFX (0-based) du slot logique 1..NSLOT, ou nil si absent
function LPF.fx_index_for_slot(tr, slot, skip_nowundo)
  if not tr or slot < 1 then return nil end
  local n = reaper.TrackFX_GetCount(tr)
  local seen = 0
  local iskip = (not skip_nowundo) and LPF.input_skip(tr) or {}   -- 1er dec. : entree = container d'instrument saute
  for fx = 0, n - 1 do
    if not (skip_nowundo and LPF.is_nowundo_fx(tr, fx)) and not iskip[fx] and not LPF.is_sh_helper(tr, fx) then
      seen = seen + 1
      if seen == slot then return fx end
    end
  end
  return nil
end

-- Identite stable d'un effet : detecte un remplacement sans reprendre son activation par defaut.
function LPF.fx_identity(tr, fx)
  if not tr or fx == nil then return nil end
  if reaper.TrackFX_GetFXGUID then
    local guid = reaper.TrackFX_GetFXGUID(tr, fx)
    if guid and guid ~= "" then return guid end
  end
  local _, name = reaper.TrackFX_GetFXName(tr, fx, "")
  return name or ("FX#" .. tostring(fx))
end

function VL.scan_fx_present()
  if not (reaper and reaper.CountTracks) then return false end
  local tracks = VL.resolve_tracks(false)
  local first_scan = VL._fx_identity == nil
  VL._fx_identity = VL._fx_identity or { input = {}, looper = {} }
  local changed = false
  local function scan_kind(kind, count, track_list, skip_nowundo)
    VL._fx_identity[kind] = VL._fx_identity[kind] or {}
    for id = 1, count do
      VL._fx_identity[kind][id] = VL._fx_identity[kind][id] or {}
      local tr = track_list[id]
      for slot = 1, NSLOT do
        local fx = tr and LPF.fx_index_for_slot(tr, slot, skip_nowundo) or nil
        local identity = fx and LPF.fx_identity(tr, fx) or nil
        local previous = VL._fx_identity[kind][id][slot]
        local present = fx ~= nil
        S.fx_present[kind][id][slot] = present
        if first_scan then
          -- Au demarrage, on reprend l'etat reel deja en place dans REAPER.
          S.fx[kind][id][slot] = present and reaper.TrackFX_GetEnabled(tr, fx) or false
        elseif identity ~= previous then
          changed = true
          if not present then S.fx[kind][id][slot] = false end
        end
        if present then
          -- La matrice page 4 commande aussi l'activation du container lui-meme.
          -- Cela couvre le cas ou le remplacement d'un FX interne reactive le container
          -- sans changer son identite TrackFX externe.
          local wanted = S.fx[kind][id][slot] and true or false
          -- 9 dec. : un MIROIR (routing / secondaire) n'ecrit jamais : il basculait le Bypass des containers a son demarrage
          -- (etat du modele) -> REAPER le notait « dernier parametre touche » et mlfo visait « Container : Bypass »
          if not VL.mirror_mode and not rawget(_G, "VL_TEST") and reaper.TrackFX_GetEnabled(tr, fx) ~= wanted then
            reaper.TrackFX_SetEnabled(tr, fx, wanted)
          end
        end
        VL._fx_identity[kind][id][slot] = identity
      end
    end
  end
  scan_kind("input", NIN, tracks.inputs, false)
  scan_kind("looper", NLOOP, tracks.loopers, true)
  return changed
end

function VL.apply_fx(slots)
  if not (reaper and reaper.CountTracks) then return end
  if VL.mirror_mode or rawget(_G, "VL_TEST") then return end   -- seul le Launchpad principal ecrit sur les pistes (pas le miroir)
  slots = slots or VL.fx_list()
  local tracks = VL.resolve_tracks(true)
  reaper.PreventUIRefresh(1)
  for _, s in ipairs(slots) do
    local tr = (s.kind == "input") and tracks.inputs[s.id] or tracks.loopers[s.id]
    if tr then
      local fx = LPF.fx_index_for_slot(tr, s.slot, s.kind == "looper")
      if not fx then
        if s.present then VL.set_fx_present(s.kind, s.id, s.slot, false) end
      else
        if not s.present then VL.set_fx_present(s.kind, s.id, s.slot, true) end
        -- enabled true = effet actif = bypass OFF
        local on = reaper.TrackFX_GetEnabled(tr, fx)
        if on ~= s.enabled then
          reaper.TrackFX_SetEnabled(tr, fx, s.enabled and true or false)
        end
      end
    end
  end
  reaper.PreventUIRefresh(-1)
end


-- Geste de "peinture" : on pose/retire une cellule, puis on glisse (souris) ou on appuie sur d'autres
-- pads sans lacher le premier (hardware) : toutes prennent la meme valeur. Les hooks (routing, groupes)
-- ne sont appeles qu'UNE fois, a la fin du geste.
local paint = nil
local function notify_routing()
  if paint then
    paint.dirty_routing = true
  else
    -- hooks d'abord (sends), puis mute IN toujours a jour
    local ok, err = pcall(function() VL.hooks.routing_changed(VL.routing_edges()) end)
    if not ok then log("warn", "routing_changed : %s", tostring(err)) end
    if VL.update_input_mutes then
      ok, err = pcall(VL.update_input_mutes)
      if not ok then log("warn", "update_input_mutes : %s", tostring(err)) end
    end
  end
end
local function notify_groups()
  if paint then paint.dirty_groups = true else VL.hooks.groups_changed(S.group_of) end
end
local function notify_fx()
  if paint then paint.dirty_fx = true else VL.hooks.fx_changed(VL.fx_list()) end
end

--------------------------------------------------------------------------
-- Source FX Router : independante de la page affichee.
-- Elle ne change QUE lors d'une selection explicite d'une entree ou d'un looper.
--------------------------------------------------------------------------
function VL.publish_fx_source()
  if not (reaper and reaper.SetExtState) then return end
  local source = clamp(S.fx_source or (NIN + clamp(S.sel_looper or 1, 1, NLOOP)), 1, NIN + NLOOP)
  reaper.SetExtState("nowundo_vl", "fx_source", tostring(source), false)
  if source <= NIN then S.sel_input = source end            -- 27 nov. : derniere entree choisie = ENTREE SELECTIONNEE
  if reaper.gmem_write and not VL.mirror_mode then
    reaper.gmem_write(6062, S.kb_off and 0 or VL.sel_in())   -- 30 nov. : 0 = aucune entree (le clavier ne joue rien)
    reaper.gmem_write(6063, S.top_in and 1 or 0)          -- 27 nov. : 1 = rangee du haut en mode ENTREES
  end
end
-- entree selectionnee (rushes "in aux2 0.5", "in fx 2", "in mute" : n = 0 dans les commandes) ; publiee en gmem 6062
function VL.sel_in() return clamp(S.sel_input or 1, 1, NIN) end

--------------------------------------------------------------------------
-- Selection looper / groupe / page
--------------------------------------------------------------------------
-- INVARIANT : le groupe actif est TOUJOURS le groupe du looper selectionne (0 = aucun) : un looper qui appartient
-- a un groupe n'est jamais selectionne seul, il agit toujours avec son groupe. Sortir d'un groupe ne defait aucune
-- appartenance : la selection passe alors sur un looper sans groupe.
local function follow_group()
  local g = S.group_of[S.sel_looper] or 0
  if g ~= S.sel_group then log("info", "group %d active", g) end
  S.sel_group = g
end
-- V3.27 : selectionner un looper amene le Twister sur sa page 9 « Looper » (reglages principaux), sauf pages verrouillees
-- 12 dec. (98) : page de « retour automatique » du Twister : la page Entree (12) si c'est une entree qui est choisie, sinon la page Looper (9).
-- Une page memorisee qui etait l'une de ces deux pages de selection (9 / 12) est remplacee par celle de la selection du moment.
function VL.tw_home() return (VL.sel_kind == "in") and 12 or 9 end
function VL.tw_back_page(p) p = tonumber(p); if not p or p == 9 or p == 12 then return VL.tw_home() end return p end
function VL.tw_follow_sel(pg)
  if VL.mirror_mode or not VL.tw_locked or VL.tw_locked() then return end
  VL.set_fighter_page(pg or 9)             -- 12 dec. (96) : une ENTREE choisie amene la page 12 (Entree)
end
function VL.select_looper(i)
  VL.sel_kind = "l"
  S.sel_looper = clamp(i, 1, NLOOP)
  VL.tw_follow_sel()
  follow_group()
  if not S.top_in then S.fx_source = NIN + S.sel_looper end   -- 27 nov. : en mode ENTREES, effets / sends restent sur l'entree
  VL.publish_fx_source()
  log("info", "looper %d selectionne", S.sel_looper)
  if VL.follow_looper_window then VL.follow_looper_window() end   -- une fenetre looper ouverte bascule sur le nouveau
end
function VL.step_looper(d)
  S.sel_looper = ((S.sel_looper - 1 + d) % NLOOP) + 1
  VL.tw_follow_sel()
  follow_group()
  if not S.top_in then S.fx_source = NIN + S.sel_looper end   -- 27 nov. : en mode ENTREES, effets / sends restent sur l'entree
  VL.publish_fx_source()
  log("info", "looper %d selectionne", S.sel_looper)
  if VL.follow_looper_window then VL.follow_looper_window() end
end
-- Pad GROUP n (sans Ctrl) : selectionne le groupe (= son premier looper) ; re-appui sur le groupe actif = on en sort,
-- la selection passe au looper SANS groupe suivant (jamais un membre isole). Groupe vide : rien a selectionner.
function VL.select_group(g)
  if S.sel_group == g then
    for d = 1, NLOOP do
      local i = ((S.sel_looper - 1 + d) % NLOOP) + 1
      if (S.group_of[i] or 0) == 0 then VL.select_looper(i) return end
    end
    log("info", "tous les loopers sont groupes : groupe %d reste actif", g)
    return
  end
  local m = VL.group_members(g)
  if #m == 0 then log("info", "groupe %d vide : rien a selectionner", g) return end
  VL.select_looper(m[1])
end
function VL.set_page(p)
  if p == 4 and S.page == 4 then          -- sur page 4 : appui sur PAGE 4 = extension suivante (boucle)
    VL.cycle_layer()
    return
  end
  S.page = clamp(p, 1, NPAGE)
  -- Le changement de page ne modifie jamais la source du FX Router.
  log("info", "page %d", S.page)
  -- Publier immediatement pour le miroir (section fixe : SYNC est local plus bas dans le fichier)
  if not VL.mirror_mode and reaper and reaper.SetExtState then
    reaper.SetExtState("nowundo_vl", "active_page", tostring(S.page), false)
  end
end
function VL.set_fighter_page(n)
  local prev = S.fighter_page
  S.fighter_page = clamp(n, 1, 12)                     -- V3.27 : 9 = page Looper ; 3 dec. : 10 = page MODULATION (contextuelle, go tmod) ; 8 dec. : 11 = EDITION D'EFFET
  if S.fighter_page == 10 and prev ~= 10 and reaper and reaper.SetExtState then reaper.SetExtState("nowundo_vl", "mod_prev", tostring(prev), false) end
  if S.fighter_page == 10 and VL.MOD and #VL.MOD.load() == 0 then log("warn", "page modulation : aucune modulation (touche un parametre puis rush mlfo / mside l3) : le Twister reste sur sa page") end
  VL.hooks.fighter_page(S.fighter_page)
  if reaper and reaper.SetExtState then
    reaper.SetExtState("nowundo_vl", "fighter_page", tostring(S.fighter_page), false)
  end
  log("info", "fighter page %d", S.fighter_page)
end

-- Slot (1..4) du FX Router cible par la selection d'effet (page Twister 6) : exclusif, toujours un slot actif.
-- Stocke dans l'ExtState (lu par le Twister, le FX Router et le miroir) ; defaut = slot 1.
function VL.fx_slot()
  local n = (reaper and reaper.GetExtState) and tonumber(reaper.GetExtState("nowundo_vl", "fx_slot")) or 1
  return clamp(math.floor(n or 1), 1, NSLOT)
end
function VL.set_fx_slot(n)
  n = clamp(n, 1, NSLOT)
  if reaper and reaper.SetExtState then reaper.SetExtState("nowundo_vl", "fx_slot", tostring(n), false) end
  log("info", "slot FX %d", n)
end

function VL.group_members(g)
  local m = {}
  for i = 1, NLOOP do if S.group_of[i] == g then m[#m + 1] = i end end
  return m
end

-- 27 nov. : rangee du haut = selection des ENTREES (bascule « in/looper » : pad B1 de la page 1, MIDI Learn, rush « inputs »).
-- Groupes d'entrees (memes gestes que les loopers : chord, Ctrl / HOLD, pad GROUP maintenu), memorises (nowundo_vl/in_groups).
-- L'entree selectionnee (et son groupe) est la cible des pads d'effets D5-D8 et des pads de sends C5-C8.
function VL.in_load()
  local s = (reaper and reaper.GetExtState) and reaper.GetExtState("nowundo_vl", "in_groups") or ""
  local k = 0
  for v in s:gmatch("%d+") do k = k + 1; if k <= NIN then S.in_group_of[k] = clamp(tonumber(v), 0, NGROUP) end end
  for j = 1, NIN do S.in_group_of[j] = S.in_group_of[j] or 0 end
  S.sel_in_group = S.in_group_of[VL.sel_in()] or 0
end
function VL.in_save()
  if VL.mirror_mode or not (reaper and reaper.SetExtState) then return end
  local p = {}
  for j = 1, NIN do p[j] = tostring(S.in_group_of[j] or 0) end
  reaper.SetExtState("nowundo_vl", "in_groups", table.concat(p, ","), true)
end
function VL.in_members(g)
  local m = {}
  for k = 1, NIN do if g > 0 and S.in_group_of[k] == g then m[#m + 1] = k end end
  return m
end
function VL.in_group_list(k)                    -- 10 dec. : l'entree k, ou tous les membres de son groupe (sauf inhibe groupe)
  local g = S.in_group_of[k] or 0
  if g ~= 0 and not (VL.group_inhibit and VL.group_inhibit()) then
    local m = VL.in_members(g); if #m > 0 then return m end
  end
  return { k }
end
function VL.in_first_empty() for g = 1, NGROUP do if #VL.in_members(g) == 0 then VL._in_chord[g] = nil return g end end end
VL._in_chord = {}
function VL.in_assign(k, g, via_chord)
  if g > 0 and not via_chord then VL._in_chord[g] = nil end
  S.in_group_of[k] = g
  if k == VL.sel_in() then S.sel_in_group = g end
  VL.in_save()
  log("info", "entree %d -> groupe d'entrees %d", k, g)
end
function VL.in_dissolve(g)
  if not g or g <= 0 or not VL._in_chord[g] then return end
  local m = VL.in_members(g)
  if #m > 1 then return end
  VL._in_chord[g] = nil
  if #m == 1 then VL.in_assign(m[1], 0, true) end
end
-- 30 nov. : re-tap sur l'entree deja selectionnee = plus d'entree selectionnee (pad eteint, le clavier ne joue rien) ;
-- elle reste la source des FX / sends. Un tap sur une entree (la meme ou une autre) la reselectionne.
function VL.select_input_tog(k)
  if k == VL.sel_in() and not S.kb_off then
    S.kb_off = true; VL.publish_fx_source(); log("info", "plus d'entree selectionnee (clavier coupe)")
  else VL.select_input(k) end
end
function VL.select_input(k)
  VL.sel_kind = "in"
  S.kb_off = false
  S.sel_input = clamp(k, 1, NIN)
  S.sel_in_group = S.in_group_of[S.sel_input] or 0
  S.fx_source = S.sel_input
  VL.publish_fx_source()
  VL.tw_follow_sel(12)
  if not VL.mirror_mode then pcall(VL.clav_follow, S.sel_input); pcall(VL.dev_follow, S.sel_input) end   -- 9 dec. : les claviers qui pilotent cette entree passent dessus
  log("info", "entree %d selectionnee", S.sel_input)
end
function VL.in_select_group(g)
  if S.sel_in_group == g then                         -- re-appui : on sort du groupe (entree sans groupe suivante)
    for d = 1, NIN do
      local k = ((VL.sel_in() - 1 + d) % NIN) + 1
      if (S.in_group_of[k] or 0) == 0 then VL.select_input(k) return end
    end
    return
  end
  local m = VL.in_members(g)
  if #m > 0 then VL.select_input(m[1]) end
end
-- chord : entree maintenue (anchor) + appui sur une autre = ajoute / retire du groupe (groupe libre si anchor sans groupe)
function VL.in_chord(anchor, target)
  if anchor == target then return end
  local ga, gt = S.in_group_of[anchor] or 0, S.in_group_of[target] or 0
  if ga > 0 then
    if gt == ga then VL.in_assign(target, 0, true); VL.in_dissolve(ga)
    else VL.in_assign(target, ga, true); VL.in_dissolve(gt) end
  else
    local g = VL.in_first_empty()
    if not g then return end
    VL.in_assign(anchor, g, true); VL.in_assign(target, g, true); VL._in_chord[g] = true
    if gt > 0 then VL.in_dissolve(gt) end
  end
  VL.select_input(anchor)
end
function VL.set_top_in(on)
  if on == nil then on = not S.top_in end
  S.top_in = on and true or false
  if S.top_in then VL.select_input(VL.sel_in())
  else VL.sel_kind = "l"; S.fx_source = NIN + clamp(S.sel_looper or 1, 1, NLOOP); VL.publish_fx_source() end
  log("info", "rangee du haut : %s", S.top_in and "ENTREES" or "LOOPERS")
end
-- source des pads d'effets / de sends : (kind, id, liste des cibles {kind, id}) ; le groupe (looper ou entree) suit,
-- sauf pad GROUP maintenu (inhibe groupe)
function VL.src_targets()
  local source = clamp(S.fx_source or (NIN + clamp(S.sel_looper or 1, 1, NLOOP)), 1, NIN + NLOOP)
  local kind, id = (source <= NIN) and "input" or "looper", (source <= NIN) and source or (source - NIN)
  local list = { { kind, id } }
  if not (VL.group_inhibit and VL.group_inhibit()) then
    local m
    if kind == "looper" then local g = S.group_of[id] or 0; m = g ~= 0 and VL.group_members(g)
    else local g = S.in_group_of[id] or 0; m = g ~= 0 and VL.in_members(g) end
    if m and #m > 0 then list = {}; for _, x in ipairs(m) do list[#list + 1] = { kind, x } end end
  end
  return kind, id, list
end
-- pads de sends C5-C8 (aux 1-4) : mode toggle / gate par pad (PAGE 1 maintenue + pad = bascule), comme les pads FX
function VL.aux_pad_mode(a)
  local v = (reaper and reaper.GetExtState) and reaper.GetExtState("VirtualLaunchpad_FX_Mirror", "auxmode_" .. a) or ""
  return v == "gate" and "gate" or "toggle"
end
function VL.aux_pad_set_mode(a, m)
  if reaper and reaper.SetExtState then reaper.SetExtState("VirtualLaunchpad_FX_Mirror", "auxmode_" .. a, m, true) end
end
-- etat du send a de la source : true ouvert, false ferme, nil = pas d'aux (lu dans le tableau de bord publie 10x / s)
function VL.aux_src_open(kind, id, a)
  if a > LPF.aux_count() then return nil end
  if kind == "input" then
    local own = VL.AUX.own[id]
    if own and own[a] then return own[a].on end
    return (reaper.gmem_read and (reaper.gmem_read(6164 + (id - 1) * 8 + (a - 1)) or 0) > 0) or false
  end
  return (reaper.gmem_read and (reaper.gmem_read(6100 + (id - 1) * 8 + (a - 1)) or 0) > 0) or false
end
function VL.aux_pad_apply(list, a, open)
  for _, tg in ipairs(list) do
    if tg[1] == "looper" then VL.aux_cmd("aux_l_" .. tg[2] .. "_" .. a .. "_" .. (open and "on" or "off"))
    else VL.aux_cmd("aux_in_" .. tg[2] .. "_" .. a .. "_" .. (open and "on" or "off")) end
    local key = (tg[1] == "looper" and "l" or "in") .. tg[2] .. ":" .. a
    if tg[1] == "looper" and reaper.gmem_write and not VL.mirror_mode then         -- LED a jour sans attendre la publication
      local w = VL.AUX.w[key]
      if w then reaper.gmem_write(6100 + (tg[2] - 1) * 8 + (a - 1), w.open and math.max(1e-4, w.vol) or -math.max(1e-4, w.vol)) end
    end
  end
end
-- commande externe (MIDI Learn) auxsel_<a>_<on|off|tog> : meme geste que le pad de send
function VL.aux_sel_cmd(a, m)
  local kind, id, list = VL.src_targets()
  local cur = VL.aux_src_open(kind, id, a)
  if cur == nil then return end
  local open = (m == "on") or (m == "tog" and not cur)
  VL.aux_pad_apply(list, a, open)
end

-- cibles d'une action : groupe actif ET non vide -> uniquement les membres du groupe
-- (le looper selectionne n'est PAS inclus s'il n'en fait pas partie) ; sinon looper selectionne
function VL.targets()
  -- Un pad GROUPE maintenu inhibe le principe de groupe : seul le looper selectionne est concerne
  if VL.group_inhibit and VL.group_inhibit() then return { S.sel_looper } end
  if S.sel_group > 0 then
    local m = VL.group_members(S.sel_group)
    if #m > 0 then return m end
  end
  return { S.sel_looper }
end

-- ===================== MODE EXCLU =====================
-- Regles (changer de groupe ne declenche plus rien ; tout se joue a l'ENREGISTREMENT) :
--  * REC sur un groupe : il demarre a la fin du REC. Les AUTRES groupes qui jouent sont stoppes des le debut du REC.
--      - un looper SOLO tourne ET la synchro est verrouillee : la synchro reste, le groupe s'enregistre en SYNC sur le maitre actif
--      - sinon : la synchro est desactivee au debut du REC ; a la fin, elle se verrouille sur le PREMIER looper du groupe (le maitre),
--        les autres membres (meme longueur) adoptent sa reference (JSFX cmd 28)
--  * REC sur un looper SOLO : le groupe en cours continue ; le solo se synchronise sur le maitre actif (ou devient maitre s'il n'y en a pas)
--  * deux solos de synchros differentes : la synchro active s'applique ; pour changer, desactiver la synchro puis la reverrouiller
--    sur le looper voulu (pad SYNC : se verrouille sur le looper selectionne)
-- Regle d'appartenance : meme reference de synchro (uid exporte par le looper, gmem +183 ; survit a la suppression du maitre).
local EXCL = { job = nil, stops = {} }
-- messages EXCLU : journal du Launchpad uniquement (pas de console)
local function elog(level, fmt, ...) log(level, fmt, ...) end
function LPF.excl_alive(i)
  return (reaper.gmem_read(100 + (i - 1)) or 0) > 0 and (now() - (reaper.gmem_read(130 + (i - 1)) or 0)) <= 3.0
end
function LPF.looper_ref(i)       -- uid de la reference du looper (part active), 0 = aucune (pas de boucle)
  if not (reaper and reaper.gmem_attach and reaper.gmem_read) then return 0 end
  reaper.gmem_attach(GMEM_NAME)
  if (reaper.gmem_read(100 + (i - 1)) or 0) <= 0 then return 0 end
  local ap = math.floor((reaper.gmem_read(gmem_base(i, 1) + 42) or 1) + 0.5)
  if ap < 1 or ap > 3 then ap = 1 end
  return math.floor((reaper.gmem_read(gmem_base(i, ap) + 183) or 0) + 0.5)
end
function LPF.group_ref(g, except)
  for i = 1, NLOOP do
    if i ~= except and S.group_of[i] == g then
      local r = LPF.looper_ref(i); if r > 0 then return r end
    end
  end
  return 0
end
function VL.excl_can_join(looper, g)
  if not S.exclusive or g == 0 then return true end
  local r, gr = LPF.looper_ref(looper), LPF.group_ref(g, looper)
  return r == 0 or gr == 0 or r == gr           -- un looper sans boucle (reference inconnue) est accepte
end
-- etat / longueur du looper (part active) : state 0 = stoppe, 7 = attente de depart, 1 = REC
function LPF.looper_info(i)
  reaper.gmem_attach(GMEM_NAME)
  local ap = math.floor((reaper.gmem_read(gmem_base(i, 1) + 42) or 1) + 0.5)
  if ap < 1 or ap > 3 then ap = 1 end
  local b = gmem_base(i, ap)
  return math.floor((reaper.gmem_read(b + 2) or 0) + 0.5), (reaper.gmem_read(b + 46) or 0)
end
function LPF.group_all_empty(g)      -- vrai si le groupe a des loopers vivants et qu'ils sont TOUS vides
  local n = 0
  for i = 1, NLOOP do
    if S.group_of[i] == g and LPF.excl_alive(i) then
      n = n + 1
      local _, len = LPF.looper_info(i)
      if len > 0 then return false end
    end
  end
  return n > 0
end
function LPF.excl_cancel_all()
  EXCL.job = nil
  if reaper and reaper.gmem_attach then
    reaper.gmem_attach(GMEM_NAME)
    for i = 1, NLOOP do if LPF.excl_alive(i) then gmem_write_cmd(i, 27) end end   -- annule les armements en cours
  end
end
function VL.excl_super_toggle()               -- appui long : EXCLU <-> SUPER EXCLU (active le mode si besoin), meme en cours de jeu
  if not S.exclusive then
    VL.excl_toggle()
    S.super = true
  else
    S.super = not S.super
    LPF.excl_cancel_all()
  end
  elog("info", S.super and "SUPER EXCLU ON (loopers seuls = groupes)" or "EXCLU (loopers seuls non concernes)")
end
function VL.excl_toggle()
  S.exclusive = not S.exclusive
  S.super = false
  EXCL.job = nil
  if S.exclusive then
    local changed = false
    for g = 1, NGROUP do                          -- groupes deja constitues : on ejecte les references differentes
      local gr = 0
      for i = 1, NLOOP do
        if S.group_of[i] == g then
          local r = LPF.looper_ref(i)
          if r > 0 then
            if gr == 0 then gr = r elseif r ~= gr then
              S.group_of[i] = 0; changed = true
              elog("warn", "EXCLU : looper %d sorti du groupe %d (autre reference de synchro)", i, g)
            end
          end
        end
      end
    end
    if changed then S.sel_group = S.group_of[S.sel_looper] or 0; notify_groups() end
    elog("info", "EXCLU ON")
  else
    if reaper and reaper.gmem_attach then
      reaper.gmem_attach(GMEM_NAME)
      for i = 1, NLOOP do if LPF.excl_alive(i) then gmem_write_cmd(i, 27) end end   -- annule les armements en cours
    end
    elog("info", "EXCLU OFF")
  end
end
function VL.excl_poll(t)
  if not VL.mirror_mode and reaper and reaper.SetExtState then               -- 9 dec. : etat publie pour le pad du rush "exclu" ("" / "1" / "2" = super)
    local st = S.exclusive and (S.super and "2" or "1") or ""
    if st ~= VL._excl_pub then VL._excl_pub = st; reaper.SetExtState("nowundo_vl", "excl_state", st, false) end
  end
  if not VL.mirror_mode and reaper and reaper.SetExtState and VL.sync_is_on and pcall(VL.sync_is_on, 1) then   -- 10 dec. : etat de synchro publie ("" / bits des parts engagees) pour le bouton SYNC du Dashboard
    local ss = ""
    for p = 1, 3 do if VL.sync_is_on(p) then ss = ss .. p end end
    if ss ~= VL._sync_pub then VL._sync_pub = ss; reaper.SetExtState("nowundo_vl", "sync_state", ss, false) end
  end
  if not VL.mirror_mode and next(EXCL.stops) then VL.excl_stops_tick() end
  if VL.mirror_mode or not S.exclusive then return end
  if VL.excl_job_tick then VL.excl_job_tick(t) end
end
-- 10 dec. : un REC lance sur un NOUVEAU groupe : l'unite precedente encore en REC (1er REC, attente de REC) sort du REC PUIS passe en STOP
-- (avant : elle sortait du REC et continuait de jouer). Le STOP part des qu'elle joue (la sortie du REC peut etre calee sur la synchro).
function LPF.excl_exit_and_stop(list)
  reaper.gmem_attach(GMEM_NAME)
  for _, j in ipairs(list) do
    local st = (S.loopers[j].state or 0)
    if st ~= 7 then LPF.sync_release(S.loopers[j].part or VL.current_part()) end   -- chaque looper a SA propre synchro : pas d'attente d'un point de synchro d'un autre looper
    gmem_write_cmd(j, st == 7 and 2 or 1)          -- 7 = REC en attente : annule (clear) ; 1 / 8 = sortie du REC
    EXCL.stops[j] = { t0 = now(), empty = (st == 7) }
    elog("info", "EXCLU : L%d sort du REC puis passe en STOP (nouveau groupe en REC)", j)
  end
end
function VL.excl_stops_tick()
  for j, e in pairs(EXCL.stops) do
    local L = S.loopers[j]
    local st, len = L.state or 0, L.length or 0
    if e.empty or now() - e.t0 > 15 then EXCL.stops[j] = nil
    elseif st >= 2 and st <= 6 and len > 0 then gmem_write_cmd(j, 3); EXCL.stops[j] = nil
    elseif st == 0 and now() - e.t0 > 1 then EXCL.stops[j] = nil end
  end
end
function VL.excl_led()
  -- libelle court + couleur selon le mode : EXCLU = jaune, SUPER EXCLU = violet
  PAD_LABEL[1]["6,2"] = S.super and "SUPER EXCLU" or "EXCLU"      -- EXCLU est en C2 (ligne 6, colonne 2)
  PAD_RGB[1]["6,2"] = S.super and 0xB040FF or 0xFFD000
  return S.exclusive and (EXCL.job and "armed" or "on") or "idle"
end

VL._chord_group = {}                        -- [g]=true : groupe cree par chord (se dissout quand il ne reste qu'un looper)
function VL.assign_group(looper, g, via_chord)   -- exclusif : un looper = au plus un groupe (g = 0 : aucun)
  if g > 0 and not via_chord then VL._chord_group[g] = nil end   -- ancienne methode (maintien GROUP) : groupe "manuel", jamais dissous
  if S.group_of[looper] == g then return false end
  if g > 0 and not VL.excl_can_join(looper, g) then
    elog("warn", "EXCLU : looper %d refuse dans le groupe %d (reference de synchro differente)", looper, g)
    return false
  end
  S.group_of[looper] = g
  if looper == S.sel_looper then S.sel_group = g end      -- le looper selectionne a change de groupe : le groupe actif suit
  notify_groups()
  log("info", "looper %d -> group %d", looper, g)
  return true
end
function VL.set_membership(looper, g)       -- bascule
  return VL.assign_group(looper, (S.group_of[looper] == g) and 0 or g)
end

-- Premier groupe sans aucun membre (1..NGROUP), ou nil si tous occupes
function VL.first_empty_group()
  for g = 1, NGROUP do
    if #VL.group_members(g) == 0 then VL._chord_group[g] = nil; return g end
  end
  return nil
end

-- Groupe cree par chord qui ne contient plus qu'un looper : le looper restant sort du groupe.
-- Les groupes faits a l'ancienne (maintien du pad GROUP) ne sont jamais dissous.
function VL.dissolve_if_lonely(g)
  if not g or g <= 0 or not VL._chord_group[g] then return false end
  local m = VL.group_members(g)
  if #m > 1 then return false end
  VL._chord_group[g] = nil
  if #m == 1 then
    VL.assign_group(m[1], 0, true)
    log("info", "chord : L%d seul -> sort du groupe %d (groupe libere)", m[1], g)
  end
  return true
end

-- Regroupement type console Yamaha : le premier looper maintenu est l'affectateur (anchor),
-- chaque looper presse ensuite (target) est ajoute / retire du meme groupe.
--   - anchor deja groupe  -> target rejoint ce groupe, ou en sort s'il y etait deja
--   - anchor libre        -> PREMIER GROUPE LIBRE (vide) ; les deux y sont places ; aucun groupe libre = no-op
--   - un groupe cree par chord qui n'a plus qu'un looper est dissous
function VL.looper_chord_group(anchor, target)
  anchor = clamp(anchor, 1, NLOOP)
  target = clamp(target, 1, NLOOP)
  if anchor == target then return false end
  local ga = S.group_of[anchor] or 0
  local gt = S.group_of[target] or 0
  if ga > 0 then
    if gt == ga then
      VL.assign_group(target, 0, true)
      log("info", "chord : L%d retire du groupe %d (affectateur L%d)", target, ga, anchor)
      VL.dissolve_if_lonely(ga)
    else
      if VL.assign_group(target, ga, true) then
        log("info", "chord : L%d ajoute au groupe %d (affectateur L%d)", target, ga, anchor)
        VL.dissolve_if_lonely(gt)          -- l'ancien groupe de target peut se retrouver avec un seul looper
      end
    end
    VL.select_looper(anchor)
    return true
  end
  -- anchor libre : les deux loopers sont regroupes dans un groupe LIBRE (jamais dans un groupe deja occupe)
  local g = VL.first_empty_group()
  if not g then
    log("info", "chord : aucun groupe libre — regroupement ignore (L%d + L%d)", anchor, target)
    return false
  end
  local old_gt = gt
  VL.assign_group(anchor, g, true)
  VL.assign_group(target, g, true)
  VL._chord_group[g] = true
  if old_gt > 0 then VL.dissolve_if_lonely(old_gt) end
  VL.select_looper(anchor)
  log("info", "chord : groupe %d cree avec L%d + L%d", g, anchor, target)
  return true
end

--------------------------------------------------------------------------
-- Actions looper (group-aware)
--------------------------------------------------------------------------
-- kind : trig (declenchement) | toggle (etat booleen, key = champ du miroir) | select (valeur, key)
local ACTIONS = {
  rerec       = { kind = "trig" },  undo      = { kind = "trig" },  redo      = { kind = "trig" },
  restart     = { kind = "trig" },
  quantise_inout = { kind = "trig" }, full_loop = { kind = "trig" },
  speed_step  = { kind = "trig" },  pitch_step = { kind = "trig" },     -- args = demi-tons (+/-12 = octave)
  volume_step = { kind = "trig" },                                      -- args = dB (signe = sens)
  volume_pct  = { kind = "trig" },                                      -- args = % (signe = sens)
  loop_in_step  = { kind = "trig" },                                    -- args = % de la boucle (signe = sens)
  loop_out_step = { kind = "trig" },                                    -- vrais In / Out : l'autre borne ne bouge pas
                                                                        -- (si la boucle est quantisee : une division par appui)
  -- CLEAR :
  --   court (clear / clear_part) = part active seulement (Main|Chorus|Bridge)
  --   double clic (clear_all_full) = les 3 parts de CHAQUE looper vivant
  -- RESET :
  --   court (reset) = remet a zero les loopers cibles
  --   double clic (reset_all) = remet a zero les 8 loopers
  -- RESET : remet tous les parametres (pitch, speed, grain, slicer, cloud, align...) et la boucle In/Out a leur defaut, SAUF le volume
  reset       = { kind = "trig" },
  reset_params = { kind = "trig" },
  reset_all   = { kind = "trig", global = true },   -- double clic sur RESET : les 8 loopers
  reset_volume = { kind = "trig" }, reset_pitch = { kind = "trig" }, reset_speed = { kind = "trig" },
  reset_loop_in = { kind = "trig" }, reset_loop_out = { kind = "trig" },
  clear       = { kind = "trig", reset = "part" },
  clear_part  = { kind = "trig", reset = "part" },
  clear_full  = { kind = "trig", reset = "all" },
  clear_all   = { kind = "trig", reset = "part", global = true },
  clear_all_full = { kind = "trig", reset = "all", global = true },
  -- toggles (allume / eteint) ; excl = actions mutuellement exclusives
  rec_overdub = { kind = "toggle", key = "rec",      excl = { "replace" } },
  replace     = { kind = "toggle", key = "replace",  excl = { "rec_overdub" } },
  multiply    = { kind = "toggle", key = "multiply" },
  auto        = { kind = "toggle", key = "auto" },
  stop_play   = { kind = "toggle", key = "playing" },
  reverse     = { kind = "toggle", key = "rev" },
  mute        = { kind = "toggle", key = "mute" },  -- V3.25
  auto_rev    = { kind = "toggle", key = "pingpong" },                  -- AUTO REV = ping-pong
  one_shot    = { kind = "toggle", key = "oneshot" },
  cloud       = { kind = "toggle", key = "cloud" },
  slicer      = { kind = "toggle", key = "slicer" },
  link        = { kind = "toggle", key = "link" },
  part        = { kind = "select", key = "part" },                       -- args = 1 MAIN, 2 CHORUS, 3 BRIDGE
}

-- Affichage / reference : toujours le looper selectionne s'il est dans les cibles, sinon le 1er.
-- Les toggles de groupe NE resynchronisent plus les etats : chaque membre bascule individuellement
-- (ex. reverse inverse : A->B et B->A, l'inversion relative est conservee).
local function ref_looper(targets)
  for _, t in ipairs(targets) do if t == S.sel_looper then return t end end
  return targets[1]
end

-- etat LED d'un toggle : celui du looper selectionne (s'il est cible), sinon majorite (fallback)
local function toggle_on(key, targets)
  for _, t in ipairs(targets) do
    if t == S.sel_looper then return S.loopers[t][key] end
  end
  local on = 0
  for _, t in ipairs(targets) do if S.loopers[t][key] then on = on + 1 end end
  return on * 2 > #targets
end

local RESET_FLAGS = { "rec", "replace", "multiply", "auto", "rev", "pingpong", "playing", "oneshot", "cloud", "slicer", "link" }
local function reset_looper(t, back_to_main)
  local L = S.loopers[t]
  for _, k in ipairs(RESET_FLAGS) do L[k] = false end
  -- CLEAR remet aussi les parametres de lecture et le volume a leur valeur initiale.
  L.speed, L.pitch, L.out_vol = 1.0, 0.0, 1.0
  if back_to_main then L.part = 1 end
end

-- [SCN] Mode CAPTURE du script NowUndo_Scenario : tant que son heartbeat est vivant, le Launchpad lui signale ce
-- qu'il EXECUTE reellement (par looper, apres resolution des groupes / toggles) et le GO du mode Launch.
-- Rien n'est bloque : le Launchpad agit normalement.
function VL.scn_on()
  local hb = tonumber(reaper.GetExtState("NowUndo_Scn", "hb")) or 0
  return reaper.time_precise() - hb < 0.6
end
function VL.scn_emit_glob(word)             -- [SCN] capture : mot global (r(n), g(n), sync...)
  if VL.scn_on() then VL.scn_emit("glob\t" .. word) end
end
function VL.scn_emit(line)
  reaper.SetExtState("NowUndo_Scn", "q", reaper.GetExtState("NowUndo_Scn", "q") .. line .. "\n", false)
end
function VL.scn_op(action, looper, value)
  if not (reaper and reaper.GetExtState) or not VL.scn_on() then return end
  VL.scn_emit(string.format("op\t%s\t%d\t%s", tostring(action), looper, value ~= nil and tostring(value) or ""))
end
function VL.scn_cmd(name)                   -- commande vers le scenario (file d'attente ExtState NowUndo_Scn/cmd)
  local cur = reaper.GetExtState("NowUndo_Scn", "cmd")
  reaper.SetExtState("NowUndo_Scn", "cmd", cur .. string.format("%s\t%.3f\n", name, reaper.time_precise()), false)
end

local function send(looper, action, value)
  VL.scn_op(action, looper, value)   -- [SCN]
  VL.backend.send(looper, action, value)
  local def = ACTIONS[action]
  if def and def.key and value ~= nil then S.loopers[looper][def.key] = value end   -- miroir optimiste
end

-- loopers vivants (heartbeat gmem) ; sans feedback gmem : tous
function VL.alive_loopers()
  local list = {}
  if reaper and reaper.gmem_attach and reaper.gmem_read then
    reaper.gmem_attach(GMEM_NAME)
    for i = 1, NLOOP do
      if (reaper.gmem_read(100 + (i - 1)) or 0) > 0 then list[#list + 1] = i end
    end
  end
  if #list == 0 then for i = 1, NLOOP do list[i] = i end end
  return list
end

-- ======================================================================================
-- Module JSFX "Nowundo Master Sync" (gmem nowundo_sync) : un slot de synchro par part
--   gmem[0] Main | gmem[10] Chorus | gmem[20] Bridge  :  0 = LIBRE | 1 = MASTER (un looper) | 2 = HOST (Reaper)
--   gmem[slot+1] = alias du looper maitre (etat 1)
--   Host Sync = sliders 1..3 du JSFX (Main / Chorus / Bridge) : on les pilote par parametre FX, et par la
--   boite de commandes gmem[96..98] du JSFX corrige (1 = Host ON, 2 = OFF / unlock).
-- Les loopers qui ont deja une boucle gardent leur synchro : seuls les NOUVEAUX rec sont concernes (gere par le JSFX).
-- ======================================================================================
local SYNCMOD = { mem = {}, tr = nil, fx = nil, warned = false, params = nil }
local function sync_off(p) return (p - 1) * 10 end

function LPF.sync_fx_matches(tr, fx)
  local ok, name = reaper.TrackFX_GetFXName(tr, fx, "")
  if not (ok and type(name) == "string") then return false end
  name = name:lower()
  for _, pat in ipairs(VL.config.sync_fx_patterns) do
    if name:find(pat, 1, true) then return true end
  end
  return false
end

function LPF.sync_find_fx()
  if not (reaper and reaper.CountTracks and reaper.TrackFX_GetCount) then return nil end
  if SYNCMOD.tr and SYNCMOD.fx and reaper.ValidatePtr2 and reaper.ValidatePtr2(0, SYNCMOD.tr, "MediaTrack*")
     and SYNCMOD.fx < reaper.TrackFX_GetCount(SYNCMOD.tr) and LPF.sync_fx_matches(SYNCMOD.tr, SYNCMOD.fx) then
    return SYNCMOD.tr, SYNCMOD.fx
  end
  local list = {}
  if reaper.GetMasterTrack then list[#list + 1] = reaper.GetMasterTrack(0) end
  for i = 0, reaper.CountTracks(0) - 1 do list[#list + 1] = reaper.GetTrack(0, i) end
  for _, tr in ipairs(list) do
    for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do
      if LPF.sync_fx_matches(tr, fx) then
        SYNCMOD.tr, SYNCMOD.fx, SYNCMOD.params = tr, fx, nil
        return tr, fx
      end
    end
  end
  return nil
end

-- index des parametres FX "Host Sync (Main/Chorus/Bridge)" (les sliders caches peuvent ne pas etre exposes)
function LPF.sync_param_index(tr, fx, p)
  if not SYNCMOD.params then
    SYNCMOD.params = {}
    local want = { "main", "chorus", "bridge" }
    for i = 0, reaper.TrackFX_GetNumParams(tr, fx) - 1 do
      local ok, nm = reaper.TrackFX_GetParamName(tr, fx, i, "")
      nm = ok and type(nm) == "string" and nm:lower() or ""
      if nm:find("host sync", 1, true) and not nm:find("meas", 1, true) then
        for k, w in ipairs(want) do if nm:find(w, 1, true) then SYNCMOD.params[k] = i end end
      end
    end
  end
  return SYNCMOD.params[p]
end

local function sync_state(p)
  if not (reaper and reaper.gmem_attach and reaper.gmem_read) then return 0, 0 end
  reaper.gmem_attach(GMEM_NAME)
  return math.floor((reaper.gmem_read(sync_off(p)) or 0) + 0.5), (reaper.gmem_read(sync_off(p) + 1) or 0)
end

-- Host sync ON/OFF d'une part : parametre FX si expose + boite de commandes gmem du JSFX corrige
local function sync_set_host(p, on)
  local tr, fx = LPF.sync_find_fx()
  if not tr then
    if not SYNCMOD.warned then
      SYNCMOD.warned = true
      log("warn", "module Master Sync introuvable (cherche : %s)", table.concat(VL.config.sync_fx_patterns, " / "))
    end
  else
    local pi = LPF.sync_param_index(tr, fx, p)
    if pi then reaper.TrackFX_SetParam(tr, fx, pi, on and 1 or 0) end
  end
  reaper.gmem_attach(GMEM_NAME)
  reaper.gmem_write(VL.config.sync_inbox + p - 1, on and 1 or 2)
end

function LPF.sync_alias_exists(alias)
  if alias <= 0 then return false end
  for si = 0, 4 do
    if (reaper.gmem_read(1000 + si * 600 + 1) or 0) == alias then return true end
  end
  return false
end

-- libere la synchro engagee sur la part p (comme le bouton Unlock) ; se souvient de ce qui etait engage
function LPF.sync_release(p)
  local locked, mid = sync_state(p)
  if locked == 0 then return false end
  SYNCMOD.mem[p] = { mode = locked, mid = mid }
  reaper.gmem_attach(GMEM_NAME)
  reaper.gmem_write(sync_off(p), 0)
  sync_set_host(p, false)
  return true
end

-- verrouille la synchro de la part p sur le looper SELECTIONNE (il doit etre vivant et avoir une boucle dans cette part)
function LPF.sync_lock_selected(p)
  local i = S.sel_looper
  if not i then return false end
  reaper.gmem_attach(GMEM_NAME)
  if (reaper.gmem_read(100 + (i - 1)) or 0) <= 0 then return false end
  local base = 1000 + (i - 1) * 600 + (p - 1) * 200
  local alias = reaper.gmem_read(base + 1) or 0
  if alias <= 0 or (reaper.gmem_read(base + 46) or 0) <= 0 then return false end
  reaper.gmem_write(sync_off(p), 1)
  reaper.gmem_write(sync_off(p) + 1, alias)
  sync_set_host(p, false)
  return true, i
end

-- tous les loopers vivants sont vides (aucune boucle dans aucune part, aucun REC / attente en cours)
function LPF.all_loopers_empty()
  reaper.gmem_attach(GMEM_NAME)
  for i = 1, NLOOP do
    if (reaper.gmem_read(100 + (i - 1)) or 0) > 0 then
      for q = 1, 3 do
        local b = 1000 + (i - 1) * 600 + (q - 1) * 200
        local st = math.floor((reaper.gmem_read(b + 2) or 0) + 0.5)
        if (reaper.gmem_read(b + 46) or 0) > 0 or st == 1 or st == 7 or st == 8 then return false end
      end
    end
  end
  return true
end

-- reengage la synchro : par defaut verrouillage sur le looper selectionne ; a defaut le maitre precedent (s'il existe encore), sinon Host Reaper
-- (tous les loopers vides : Host directement, jamais l'ancien maitre)
function LPF.sync_engage(p)
  local locked = sync_state(p)
  if locked ~= 0 then return false end
  local ok, who = LPF.sync_lock_selected(p)
  if ok then log("info", "SYNC part %d : verrouille sur le looper %d (selectionne)", p, who); return true end
  if LPF.all_loopers_empty() then
    sync_set_host(p, true)
    log("info", "SYNC part %d : tous les loopers sont vides -> Host", p)
    return true
  end
  local m = SYNCMOD.mem[p]
  reaper.gmem_attach(GMEM_NAME)
  if m and m.mode == 1 and LPF.sync_alias_exists(m.mid) then
    reaper.gmem_write(sync_off(p), 1)
    reaper.gmem_write(sync_off(p) + 1, m.mid)
    sync_set_host(p, false)
  else
    sync_set_host(p, true)
  end
  return true
end

-- part en cours = part la plus utilisee parmi les loopers vivants (1 Main, 2 Chorus, 3 Bridge)
function VL.current_part()
  local cnt = { 0, 0, 0 }
  for _, i in ipairs(VL.alive_loopers()) do
    local p = S.loopers[i].part or 1
    if p >= 1 and p <= 3 then cnt[p] = cnt[p] + 1 end
  end
  local best = 1
  for p = 2, 3 do if cnt[p] > cnt[best] then best = p end end
  return best
end

function VL.sync_is_on(p)
  return (sync_state(p or VL.current_part())) ~= 0
end

-- SYNC / UNSYNC : court = part en cours ; long = les 3 parts. Une part engagee -> on libere ; sinon -> on reengage.
function VL.sync_diag(msg)                              -- 10 dec. : journal de la bascule SYNC (Dripsody_sync_diag.txt, dossier de REAPER)
  local ok, f = pcall(io.open, reaper.GetResourcePath() .. "/Dripsody_sync_diag.txt", "a")
  if ok and f then f:write(os.date("%H:%M:%S ") .. tostring(VL.BUILD) .. " " .. msg .. "\n"); f:close() end
end
function VL.sync_toggle(all)
  local parts = all and { 1, 2, 3 } or { VL.current_part() }
  local any = false
  local st = {}
  for _, p in ipairs(parts) do local lk = sync_state(p); st[#st + 1] = p .. ":" .. tostring(lk); if lk ~= 0 then any = true end end
  local n = 0
  local res = {}
  for _, p in ipairs(parts) do
    local ok
    if any then ok = LPF.sync_release(p) else ok = LPF.sync_engage(p) end
    res[#res + 1] = p .. ":" .. tostring(ok and true or false)
    if ok then n = n + 1 end
  end
  VL.sync_diag(string.format("sync_toggle(%s) etat avant [%s] -> %s : %s (looper selectionne %s)", tostring(all and true or false), table.concat(st, " "),
    any and "LIBERER" or "ENGAGER", table.concat(res, " "), tostring(S.sel_looper)))
  log("info", "SYNC %s : %d part(s)%s", any and "OFF (libere)" or "ON", n, all and " (toutes)" or " (en cours)")
  if n > 0 and not VL._scn_quiet then VL.scn_emit_glob((any and "unsync" or "sync") .. (all and "all" or "")) end   -- [SCN] capture
end

-- commande SYNC (on) / UNSYNC (off) sans bascule : part en cours, ou les 3 parts (script Scenario : sync / unsync / syncall / unsyncall)
function VL.sync_set(on, all)
  local parts = all and { 1, 2, 3 } or { VL.current_part() }
  local n = 0
  for _, p in ipairs(parts) do
    if on then if LPF.sync_engage(p) then n = n + 1 end
    else if LPF.sync_release(p) then n = n + 1 end end
  end
  log("info", "SYNC %s : %d part(s)%s", on and "ON" or "OFF (libere)", n, all and " (toutes)" or " (en cours)")
end

-- ===== MODE EXCLU : logique d'enregistrement (apres les fonctions SYNC, avant exec) =====
function LPF.sync_lock_looper(i, p)               -- verrouille la synchro de la part p sur le looper i (vivant, avec boucle)
  reaper.gmem_attach(GMEM_NAME)
  if (reaper.gmem_read(100 + (i - 1)) or 0) <= 0 then return false end
  local base = 1000 + (i - 1) * 600 + (p - 1) * 200
  local alias = reaper.gmem_read(base + 1) or 0
  if alias <= 0 or (reaper.gmem_read(base + 46) or 0) <= 0 then return false end
  reaper.gmem_write(sync_off(p), 1)
  reaper.gmem_write(sync_off(p) + 1, alias)
  sync_set_host(p, false)
  return true
end
function LPF.excl_rec_state(st) return st == 1 or st == 7 or st == 8 end
function LPF.excl_solo_running()                   -- un looper hors groupe, avec boucle, qui joue
  for i = 1, NLOOP do
    local L = S.loopers[i]
    if (S.group_of[i] or 0) == 0 and (L.length or 0) > 0 and LPF.excl_alive(i) then
      local st = L.state or 0
      if st >= 2 and st <= 6 then return true end
    end
  end
  return false
end
-- appele par exec() AVANT l'envoi de REC. Retourne true si le REC est DIFFERE (le looper l'executera au synchro point).
function LPF.excl_cancel_armed()
  reaper.gmem_attach(GMEM_NAME)
  for i = 1, NLOOP do if LPF.excl_alive(i) then gmem_write_cmd(i, 27) end end
end
-- arme le basculement differe : le groupe actif s'arrete a son synchro point, le groupe selectionne passe en REC a cet instant
function LPF.excl_arm_switch(g, p, running, fresh, loops, solo_sync, play)
  reaper.gmem_attach(GMEM_NAME)
  -- 12 dec. : looper(s) AVEC boucle : c'est l'horloge du looper (ou groupe) EN ROUTE qui fait foi : il s'arrete a la fin de SON cycle (25 + arg 1) et
  -- le looper vise part (depuis le debut) quand lui s'arrete (26 / 29 + numero du looper en route). Looper vide (REC arme) : ancien comportement (synchro maitre).
  local own = (#running > 0 and (#fresh == 0 or not solo_sync))      -- looper vide aussi (12 dec. : couplet / refrain : le 2 demarre quand le cycle du 1 finit)
  for _, j in ipairs(running) do gmem_write_cmd(j, 25, own and 1 or 0) end
  if #fresh > 0 then
    for _, t in ipairs(fresh) do
      if own then gmem_write_cmd(t, 58, running[1]) else gmem_write_cmd(t, 30, solo_sync and 0 or 1) end    -- REC arme sur looper vide (58 = part quand le looper en route s'arrete)
    end
    for _, t in ipairs(loops) do gmem_write_cmd(t, 29, own and running[1] or 0) end
    if solo_sync then
      EXCL.job = nil
    else
      EXCL.job = { group = g, members = fresh, p = p, phase = "rec", t0 = now(), seen = false, deferred = true, release_on_start = true }
    end
    elog("info", "EXCLU : groupe %d (vide) en REC au prochain synchro point du groupe actif", g)
  else
    for _, t in ipairs(loops) do gmem_write_cmd(t, play and 26 or 29, own and running[1] or 0) end      -- 26 = depart en LECTURE au point de synchro, 29 = depart en OVERDUB ; arg = looper en route dont on suit la fin de cycle
    EXCL.job = { group = g, members = loops, p = p, phase = "switch", t0 = now(), keep = solo_sync, play = play }
    elog("info", "EXCLU : groupe %d en REC au prochain synchro point du groupe actif", g)
  end
end
function VL.excl_diag(msg)                               -- 10 dec. : journal EXCLU (Dripsody_excl_diag.txt, dossier de REAPER), sans message a l'ecran
  local ok, f = pcall(io.open, reaper.GetResourcePath() .. "/Dripsody_excl_diag.txt", "a")
  if ok and f then f:write(string.format("%.2f %s\n", now(), msg)); f:close() end
end
function VL.excl_before_rec(targets, play)    -- play = vrai : bouton PLAY/STOP (meme bascule que REC, mais le looper vise se met en LECTURE au lieu d'overdub)
  if not S.exclusive then return false end
  do
    local sts = {}
    for j = 1, NLOOP do local Lj = S.loopers[j]; sts[#sts + 1] = string.format("L%d:e%d/l%d/g%d", j, Lj.state or 0, (Lj.length or 0) > 0 and 1 or 0, S.group_of[j] or 0) end
    VL.excl_diag((play and "PLAY" or "REC") .. " cibles=" .. table.concat(targets or {}, ",") .. (S.super and " SUPER " or " EXCLU ") .. table.concat(sts, " ") .. " job=" .. tostring(EXCL.job and EXCL.job.phase))
  end
  local job = EXCL.job
  if job and (job.phase == "switch" or job.phase == "wait_exit" or (job.phase == "rec" and job.deferred and not job.seen)) then   -- 2e appui pendant l'attente : annule
    LPF.excl_cancel_armed(); EXCL.job = nil
    elog("info", "EXCLU : basculement annule")
    return true
  end
  local fresh, loops, recording = {}, {}, false
  for _, t in ipairs(targets or {}) do
    local L = S.loopers[t]; local st = L.state or 0
    if LPF.excl_rec_state(st) or st == 3 then recording = true end
    if play and st ~= 0 then recording = true end                    -- PLAY/STOP : seul un looper ARRETE est bascule ; sinon STOP / PLAY normal
    if (L.length or 0) <= 0 then fresh[#fresh + 1] = t else loops[#loops + 1] = t end
  end
  if play and #fresh > 0 then recording = true end                   -- rien a lire sur un looper vide
  if recording or #targets == 0 then EXCL.note = "NORMAL (fin de REC / overdub)"; return false end          -- fin de REC / overdub en cours : comportement normal
  table.sort(fresh); table.sort(loops)
  local first = (#fresh > 0) and fresh[1] or loops[1]
  local g = S.group_of[first] or 0
  local super = S.super and true or false
  if g == 0 and not super then EXCL.note = "IMMEDIAT (looper solo)"; return false end                              -- looper SOLO : synchro active, le groupe en cours continue
  local p = S.loopers[first].part or VL.current_part()
  local running = {}                                           -- loopers des AUTRES unites (groupes ; en SUPER aussi les loopers seuls) qui jouent
  local tset = {}
  for _, t in ipairs(targets) do tset[t] = true end
  for j = 1, NLOOP do
    local gj = S.group_of[j] or 0
    if not tset[j] and not (g > 0 and gj == g) and (gj > 0 or super) and LPF.excl_alive(j) then
      local st = S.loopers[j].state or 0
      if st >= 2 and st <= 6 then running[#running + 1] = j end
    end
  end
  do   -- 10 dec. : unites precedentes encore en REC (1er REC / attente) : sortie du REC puis STOP
    local prev = {}
    for j = 1, NLOOP do
      local gj = S.group_of[j] or 0
      if not tset[j] and not (g > 0 and gj == g) and (gj > 0 or super) and LPF.excl_alive(j) and LPF.excl_rec_state(S.loopers[j].state or 0) then prev[#prev + 1] = j end
    end
    -- 10 dec. : une autre unite est encore dans son PREMIER enregistrement (1 / 8) ou en attente de REC (7) : elle sort du REC et S'ARRETE
    -- INSTANTANEMENT, et le nouveau looper demarre tout de suite (pas de boucle a finir). Si l'autre unite JOUE (etats 2..6) : voie normale plus bas,
    -- on attend la fin de SA boucle, elle s'arrete et le nouveau looper demarre.
    if #prev > 0 then
      -- le travail de synchro en cours (REC du looper qu'on quitte : verrouillage sur lui a la fin de son REC) n'a plus d'objet : sinon il reverrouille
      -- la synchro sur le looper arrete et le looper qu'on rejoint attend un point de synchro qui ne vient jamais (plus d'enregistrement possible)
      if EXCL.job and (EXCL.job.phase == "rec" or EXCL.job.phase == "adopt") then EXCL.job = nil end
      LPF.excl_exit_and_stop(prev)
    end
  end
  local function stop_now()
    for _, j in ipairs(running) do gmem_write_cmd(j, 3); S.loopers[j].playing = false end
  end
  local solo_sync = (not super) and LPF.excl_solo_running() and sync_state(p) ~= 0   -- en SUPER : pas de looper seul privilegie, synchro independante

  local function start_free_job(deferred)
    if solo_sync then
      elog("info", "EXCLU : REC groupe %d en SYNC sur le maitre actif (looper solo en lecture)", g)
      EXCL.job = nil
    else
      if not deferred then LPF.sync_release(p) end
      EXCL.job = { group = g, members = fresh, p = p, phase = "rec", t0 = now(), seen = false, deferred = deferred, release_on_start = deferred }
      elog("info", "EXCLU : REC groupe %d, synchro desactivee ; verrouillage sur le looper %d a la fin du REC", g, fresh[1])
    end
  end

  local ss = sync_state(p)
  elog("info", "EXCLU REC : groupe %d | vides=%d avec_boucle=%d | autres groupes en lecture=%d | synchro part %d = %s",
      g, #fresh, #loops, #running, p, ss == 1 and "looper maitre" or (ss == 2 and "Host" or "aucune"))
  -- 12 dec. : retour IMMEDIAT sur un looper ARRETE avec boucle (cmd JSFX 56 = lecture / 57 = overdub, depuis le DEBUT) : sinon il repartait de la ou la tete s'etait arretee
  local function start_from_top()
    local did = false
    for _, t in ipairs(loops) do
      if (S.loopers[t].state or 0) == 0 then gmem_write_cmd(t, play and 56 or 57); S.loopers[t].playing = true; did = true end
    end
    -- 12 dec. : le looper qui repart devient SON PROPRE maitre (comme apres un depart arme) : sinon il se recale sur l'ancienne horloge du maitre plus tard
    if did then EXCL.job = { group = g, members = loops, p = p, phase = "lockstart", t0 = now(), keep = solo_sync, play = play } end   -- "lockstart" : pas annulable par un appui, abandon apres 5 s
    return did
  end
  if #running == 0 then                                        -- personne d'autre ne joue : rien a attendre
    EXCL.note = "IMMEDIAT (aucun autre groupe en lecture)"
    if #fresh > 0 then start_free_job(false) end
    if #fresh == 0 and start_from_top() then EXCL.note = "IMMEDIAT depuis le debut"; return true end
    return false
  end
  if ss == 0 then
    -- un groupe joue mais la synchro n'est plus verrouillee : on la remet sur son premier looper, puis on arme (au bloc suivant)
    if LPF.sync_lock_looper(running[1], p) then
      elog("warn", "EXCLU : synchro absente -> reverrouillee sur le looper %d, basculement dans un instant", running[1])
      EXCL.job = { phase = "arm_later", t0 = now(), g = g, p = p, running = running, fresh = fresh, loops = loops, solo_sync = false, play = play }
      EXCL.note = "ATTENTE (synchro reverrouillee)"
      return true
    end
    elog("warn", "EXCLU : pas de synchro active -> basculement IMMEDIAT (rien a attendre)")
    EXCL.note = "IMMEDIAT (aucune synchro)"
    stop_now()
    if #fresh > 0 then start_free_job(false) end
    if #fresh == 0 and start_from_top() then return true end
    return false
  end
  LPF.excl_arm_switch(g, p, running, fresh, loops, solo_sync, play)
  EXCL.note = "ATTENTE du synchro point"
  return true
end
function VL.excl_job_tick(t)
  local job = EXCL.job
  if not job then return end
  if job.phase == "rec" then
    local any_rec, all_done = false, true
    for _, i in ipairs(job.members) do
      local L = S.loopers[i]
      if LPF.excl_rec_state(L.state or 0) then any_rec = true; all_done = false
      elseif (L.length or 0) <= 0 then all_done = false end
    end
    if not job.seen then
      if any_rec then
        job.seen = true
        if job.release_on_start then LPF.sync_release(job.p) end      -- les loopers du groupe enregistrent librement
      elseif t - job.t0 > (job.deferred and 120 or 3.0) then
        if job.deferred then LPF.excl_cancel_armed() end
        EXCL.job = nil
      end
      return
    end
    if all_done then
      local f = job.members[1]
      local fp = S.loopers[f].part or job.p
      if LPF.sync_lock_looper(f, fp) then
        elog("info", "EXCLU : synchro verrouillee sur le looper %d (groupe %d)", f, job.group)
        job.phase, job.t1, job.f, job.p = "adopt", t, f, fp
      else
        EXCL.job = nil
      end
    elseif not any_rec then
      EXCL.job = nil                              -- REC annule (looper vide apres arret)
    end
  elseif job.phase == "wait_exit" then
    local still = false
    for _, j in ipairs(job.prev) do if LPF.excl_alive(j) and LPF.excl_rec_state(S.loopers[j].state or 0) then still = true end end
    if not still then
      EXCL.job = nil
      VL.excl_diag("  -> l'autre a quitte le REC : le retour est relance")
      VL.excl_replay(job.targets)                  -- l'autre unite a quitte le REC : on revient maintenant (bascule normale)
    elseif t - job.t0 > 20 then
      EXCL.job = nil
      VL.excl_diag("  -> bascule abandonnee (20 s)")
    end
  elseif job.phase == "arm_later" then
    if t - job.t0 >= 0.25 then
      EXCL.job = nil
      LPF.excl_arm_switch(job.g, job.p, job.running, job.fresh, job.loops, job.solo_sync, job.play)
    end
  elseif job.phase == "switch" or job.phase == "lockstart" then
    local all_dub = true
    for _, m in ipairs(job.members) do if (S.loopers[m].state or 0) ~= (job.play and 2 or 3) then all_dub = false end end
    if all_dub then
      if not job.keep then                         -- plus de solo : la synchro suit le groupe qui joue (premier looper)
        if LPF.sync_lock_looper(job.members[1], job.p) then
          elog("info", "EXCLU : synchro verrouillee sur le looper %d (groupe %d)", job.members[1], job.group)
        end
      end
      EXCL.job = nil
    elseif job.phase == "lockstart" and t - job.t0 > 5 then
      EXCL.job = nil
    elseif job.phase == "switch" and t - job.t0 > 120 then
      LPF.excl_cancel_armed(); EXCL.job = nil
    end
  elseif job.phase == "adopt" then
    if t - job.t1 > 4.0 then EXCL.job = nil return end
    if t - job.t1 >= 0.08 and LPF.looper_ref(job.f) > 0 then      -- le maitre a cree sa reference : les autres l'adoptent
      for _, m in ipairs(job.members) do
        if m ~= job.f and LPF.excl_alive(m) then gmem_write_cmd(m, 28, job.f) end
      end
      EXCL.job = nil
    end
  end
end

local exec
function VL.excl_replay(tg) exec("rec_overdub", nil, tg) end
function exec(action, args, targets)
  if action == "rec_overdub" and S.exclusive and VL.excl_before_rec(targets) then return end   -- REC differe au synchro point
  if action == "stop_play" and S.exclusive and VL.excl_before_rec(targets, true) then return end   -- PLAY differe au synchro point (meme regle que REC)
  local def = ACTIONS[action]
  if not def then log("error", "action inconnue : %s", tostring(action)) return end
  -- RESET : une operation par parametre, cadencee (un seul slot gmem par type de commande et par looper)
  -- RESET / RESET ALL : une seule commande JSFX (24) par looper. Looper VIDE : tout est remis a zero,
  -- volume compris ; looper contenant une boucle : tout sauf le volume (decide cote JSFX via length).
  if action == "reset" or action == "reset_all" then
    local list = targets
    if action == "reset_all" then list = {}; for i = 1, NLOOP do list[i] = i end end
    for _, t in ipairs(list) do
      VL.queue_op({ action = "reset_params", targets = { t } })
      local L = S.loopers[t]
      L.speed, L.pitch = 1, 0
      if (L.length or 0) <= 0 then L.out_vol = 1.0 end
      for _, k in ipairs({ "rev", "pingpong", "oneshot", "cloud", "slicer", "link" }) do L[k] = false end
    end
    log("info", "%s -> %d looper(s)", action, #list)
    return
  end
  -- CLEAR ALL / CLEAR ALL FULL : global — une seule diffusion + reset miroir de TOUS les loopers
  if action == "clear_all" or action == "clear_all_full" then
    VL.backend.send(1, action, nil)   -- broadcast (looper ignore)
    for i = 1, NLOOP do VL.scn_op(action, i, nil) end   -- [SCN]
    local all_parts = (action == "clear_all_full")
    for i = 1, NLOOP do reset_looper(i, all_parts) end
    log("info", "%s -> toutes les instances", action)
    return
  end
  if def.kind == "toggle" then
    -- Mode A (toggles) : chaque cible bascule depuis SON etat courant.
    -- Les inversions relatives dans un groupe sont conservees (reverse, slicer, cloud, rec...).
    -- Seules les actions ponctuelles (trig : clear, undo, steps...) restent communes absolues.
    for _, t in ipairs(targets) do
      local cur = S.loopers[t][def.key] and true or false
      local want = not cur
      if want and def.excl then                       -- ex. REC <-> REPLACE : l'un coupe l'autre
        for _, ex in ipairs(def.excl) do
          if S.loopers[t][ACTIONS[ex].key] then send(t, ex, false) end
        end
      end
      send(t, action, want)
    end
  else
    for _, t in ipairs(targets) do
      send(t, action, args)
      if def.reset then reset_looper(t, def.reset == "all") end
    end
  end
  log("info", "%s%s -> %s%s", action, args and (" " .. tostring(args)) or "", table.concat(targets, ","), (action == "rec_overdub" and EXCL.note) and ("  [EXCLU : " .. EXCL.note .. "]") or "")
  EXCL.note = nil
end

--------------------------------------------------------------------------
-- Mode Launch / Fire
--------------------------------------------------------------------------
local function armed_key(action, args, targets)
  return action .. ":" .. tostring(args) .. ":" .. table.concat(targets, ",")
end

local function arm(action, args, targets)
  targets = targets or VL.targets()             -- cibles figees a l'armement
  local key = armed_key(action, args, targets)
  local def = ACTIONS[action]
  -- Les actions "trig" (pas de pitch/speed/volume, undo, clear...) s'EMPILENT : chaque appui = une operation a rejouer au fire.
  -- Les toggles / selections se desarment en re-appuyant (sinon deux appuis s'annuleraient au fire).
  if not (def and def.kind == "trig") then
    for i, a in ipairs(S.armed) do
      if a.key == key then table.remove(S.armed, i) log("info", "desarme %s", key) return end
    end
  end
  S.armed[#S.armed + 1] = { action = action, args = args, targets = targets, key = key }
  log("info", "arme %s (%d en file)", key, #S.armed)
end

function VL.toggle_launch()
  S.launch = not S.launch
  if not S.launch then S.armed = {} end         -- quitter Launch annule les actions armees
  log("info", "mode Launch %s", S.launch and "ON" or "OFF")
end

-- LAUNCH / GO sur un seul pad : OFF -> active la memorisation ; ON -> execute tout ce qui est arme (Go) et quitte Launch
function VL.launch_go()
  if not S.launch then
    S.launch, S.armed = true, {}
    log("info", "mode Launch ON : les operations sont memorisees")
  else
    VL.fire()
  end
end

-- appui long : quitte Launch SANS rien executer
function VL.launch_cancel()
  if S.launch then
    S.launch, S.armed = false, {}
    log("info", "mode Launch OFF : operations annulees")
  end
end

-- Chaque looper n'a qu'UN slot de commande gmem : ecrire plusieurs commandes dans le meme cycle ne laisse que la derniere.
-- Le fire met donc les operations en file et les envoie dans l'ordre, au plus UNE par looper tous les FIRE_GAP_S
-- (des loopers differents partent en meme temps).
local FIRE_GAP_S = 0.08
local fire_queue, fire_last = {}, -1e9

function LPF.fire_lanes(a)
  local def = ACTIONS[a.action]
  if def and def.global then
    local all = {}
    for i = 1, NLOOP do all[i] = i end
    return all
  end
  return a.targets
end

function VL.queue_op(a) fire_queue[#fire_queue + 1] = a end

function VL.fire_pump(t)
  if #fire_queue == 0 then return end
  t = t or now()
  if t - fire_last < FIRE_GAP_S then return end
  fire_last = t
  local used = {}
  local i = 1
  while i <= #fire_queue do
    local a = fire_queue[i]
    local lanes, free = LPF.fire_lanes(a), true
    for _, l in ipairs(lanes) do if used[l] then free = false end end
    for _, l in ipairs(lanes) do used[l] = true end     -- meme saute : les suivantes du meme looper ne passent pas devant
    if free then
      table.remove(fire_queue, i)
      if a.fn then pcall(a.fn) else exec(a.action, a.args, a.targets) end
    else
      i = i + 1
    end
  end
  if #fire_queue == 0 then
    log("info", "fire : toutes les operations envoyees")
    if VL.scn_on() then VL.scn_emit("done") end   -- [SCN]
  end
end

function VL.fire()                       -- execute tout ce qui est arme (dans l'ordre), puis quitte le mode Launch
  local list = S.armed
  S.armed = {}
  S.launch = false
  if VL._lp_owner then reaper.SetExtState("nowundo_vl", "launch_go", tostring(reaper.time_precise()), false) end   -- 10 dec. : GO -> le Twister envoie ses valeurs retenues
  if VL.scn_on() then VL.scn_emit("go") end   -- [SCN] capture : le GO valide automatiquement le pas
  for _, a in ipairs(list) do fire_queue[#fire_queue + 1] = a end
  log("info", "fire : %d operation(s), mode Launch OFF", #list)
  VL.fire_pump(now())
end

-- Pedal Board : si un switch du pedalier virtuel est arme (mode PROG), le prochain pad n'execute rien :
-- il publie l'action visee dans ExtState "NowUndo_Pedal/capture".
local function pedal_capture_action(action, args)
  local hb = tonumber(reaper.GetExtState("NowUndo_Pedal", "armed_hb")) or 0
  if reaper.time_precise() - hb > 0.6 then return false end
  reaper.SetExtState("NowUndo_Pedal", "capture", string.format("%.6f\tcmd\t%s\t%s\t\t\t\t%s",
    reaper.time_precise(), tostring(action), args ~= nil and tostring(args) or "", tostring(action)), false)
  return true
end

-- NAVIGATION AUTO du Twister : une action du Launchpad amene le Twister sur la page utile.
-- Valeur = BOUTON de page Twister (v3.3 : 1 Vol/Feedback, 2 Pitch/Speed, 3 In/Out, 4 Slicer, 5 Cloud, 6 Effets).
-- RELACHE -> retour sur Volume (page 1) : couper Slicer / Cloud, pitch qui revient a 0, speed qui revient a 100 %,
-- Reset Pitch / Reset Speed (et desactiver un effet : voir la couche Effects).
-- (champs de VL et non locales : le chunk principal est a la limite Lua de 200 variables locales)
VL.AUTO_TW = { slicer = 4, cloud = 5, speed_step = 2, pitch_step = 2, reset_pitch = 9, reset_speed = 9,     -- V3.27 : 9 = page Looper
               rec_overdub = 9, rerec = 9, clear_all = 9, clear_all_full = 9, quantise_inout = 3 }               -- (avant : 1 = Volume)
-- Verrou des pages (ExtState nowundo_vl/tw_lock = "1") : plus de navigation automatique, seuls les rappels manuels
-- (boutons de page du Launchpad / du Twister, MIDI Learn, web) changent la page
function VL.tw_locked() return reaper and reaper.GetExtState and (reaper.GetExtState("nowundo_vl", "tw_lock") == "1" or reaper.GetExtState("nowundo_vl", "tw_focus") ~= "") end
-- 12 dec. (97) : FOCUS (rush "go focus" / "go focus on" / "go focus off") : verrou TOTAL du Twister = la page ET la cible (looper ou entree)
-- restent figees, quelle que soit la selection faite ensuite (ExtState nowundo_vl/tw_focus = "l4" / "i2" / ""). Fin du focus : le Twister suit a nouveau la selection.
function VL.tw_focus_set(mode)
  if VL.mirror_mode or not (reaper and reaper.SetExtState) then return end
  local cur = reaper.GetExtState("nowundo_vl", "tw_focus")
  local on = (mode == "on") or (mode == "tog" and cur == "")
  if on then
    local tgt = (VL.sel_kind == "in") and ("i" .. VL.sel_in()) or ("l" .. (S.sel_looper or 1))
    reaper.SetExtState("nowundo_vl", "tw_focus", tgt, false)
    log("info", "focus Twister : %s", tgt)
  elseif cur ~= "" then
    reaper.SetExtState("nowundo_vl", "tw_focus", "", false)
    log("info", "focus Twister termine")
    VL.tw_follow_sel((VL.sel_kind == "in") and 12 or 9)
  end
end
function VL.auto_twister(action, targets, args)
  local pg = VL.AUTO_TW[action]
  if not pg or VL.tw_locked() then return end                      -- (le miroir interactif navigue aussi : son etat est synchronise)
  if action == "slicer" or action == "cloud" then
    local def = ACTIONS[action]
    if def and toggle_on(def.key, targets) then pg = 9 end            -- on coupe le mode -> Volume
  elseif action == "pitch_step" or action == "speed_step" then
    local L = S.loopers[ref_looper(targets)] or {}
    local st = tonumber(args) or 12
    if action == "pitch_step" then
      local np = math.max(-48, math.min(48, (L.pitch or 0) + st))
      if math.abs(np) < 0.01 then pg = 9 end                          -- pitch revenu a 0 -> Volume
    else
      local ns = math.max(0.01, math.min(100, (L.speed or 1) * (2 ^ (st / 12))))
      if math.abs(ns - 1) < 0.001 then pg = 9 end                     -- speed revenu a 100 % -> Volume
    end
  end
  VL.set_fighter_page(pg)
end

function VL.trigger(action, args, targets)    -- targets : cibles explicites (couches), sinon looper / groupe actif
  if pedal_capture_action(action, args) then return end
  targets = targets or VL.targets()
  VL.auto_twister(action, targets, args)
  if S.launch then arm(action, args, targets) else exec(action, args, targets) end
end

--------------------------------------------------------------------------
-- Routing (IN1-4 / FX1-4 / L1-8) + garde-fou feedback
--------------------------------------------------------------------------
-- Seuls les loopers peuvent former une boucle (L -> L) : les IN n'ont pas d'entree et les effets sont en insert.
function LPF.compute_feedback()
  local reach = new_matrix(NLOOP, NLOOP, false)
  local R = S.routing
  for a = 1, NLOOP do for b = 1, NLOOP do if R.l_l[a][b] then reach[a][b] = true end end end
  for m = 1, NLOOP do for u = 1, NLOOP do if reach[u][m] then
    for v = 1, NLOOP do if reach[m][v] then reach[u][v] = true end end
  end end end
  local fb = {}
  for a = 1, NLOOP do for b = 1, NLOOP do
    if R.l_l[a][b] and reach[b][a] then fb["l_l:" .. a .. ":" .. b] = true end
  end end
  return fb
end

function VL.routing_edges()
  local fb, out, R = LPF.compute_feedback(), {}, S.routing
  local function add(kind, a, b, src, dst, open)
    local isfb = open and fb[kind .. ":" .. a .. ":" .. b] or false
    out[#out + 1] = { kind = kind, a = a, b = b, src = src, dst = dst, open = open, feedback = isfb,
                      gain_db = (isfb and S.cfg.feedback_policy == "attenuate") and S.cfg.feedback_gain_db or 0 }
  end
  for k = 1, NIN  do for i = 1, NLOOP do add("in_l", k, i, "IN" .. k, "L" .. i, R.in_l[k][i]) end end
  for a = 1, NLOOP do for b = 1, NLOOP do
    if a ~= b then add("l_l", a, b, "L" .. a, "L" .. b, R.l_l[a][b]) end
  end end
  return out
end

-- Effets en insert : activer un effet = retirer son bypass (instantane, sans toucher au routing)
function VL.fx_list()
  local out = {}
  for _, kind in ipairs({ "input", "looper" }) do
    for id = 1, (kind == "input") and NIN or NLOOP do
      for slot = 1, NSLOT do
        out[#out + 1] = { kind = kind, id = id, slot = slot,
                          present = S.fx_present[kind][id][slot], enabled = S.fx[kind][id][slot] }
      end
    end
  end
  return out
end

function VL.set_fx(kind, id, slot, value)
  VL.fx_last = { kind = kind, id = id, slot = slot }   -- 10 dec. : dernier effet touche (focus de « go t11 »)
  if not S.fx_present[kind][id][slot] then log("debug", "fx %s %d slot %d : vide", kind, id, slot) return false end
  if S.fx[kind][id][slot] == value then return false end
  S.fx[kind][id][slot] = value
  notify_fx()
  log("info", "fx %s %d slot %d : %s", kind, id, slot, value and "actif" or "bypass")
  if kind == "looper" and not VL._scn_quiet then VL.scn_op("fx" .. slot, id, tostring(value)) end   -- [SCN] capture : e<slot> on/off
  return true
end
-- 10 dec. : mode Launch = l'activation d'un effet est MEMORISEE (une entree par effet, la derniere valeur gagne) et part au GO
function VL.fx_cur(kind, id, slot)
  local pre = "fx:" .. kind .. ":" .. id .. ":" .. slot .. ":"
  if S.launch then for _, a in ipairs(S.armed) do if a.key:sub(1, #pre) == pre then return a.fxval end end end
  return S.fx[kind][id][slot]
end
function VL.fx_armed(kind, id, slot)
  local pre = "fx:" .. kind .. ":" .. id .. ":" .. slot .. ":"
  for _, a in ipairs(S.armed) do if a.key:sub(1, #pre) == pre then return true end end
  return false
end
function VL.set_fx_launch(kind, id, slot, value)
  VL.fx_last = { kind = kind, id = id, slot = slot }
  if not S.launch then return VL.set_fx(kind, id, slot, value) end
  if not S.fx_present[kind][id][slot] then return false end
  local pre = "fx:" .. kind .. ":" .. id .. ":" .. slot .. ":"
  for i = #S.armed, 1, -1 do if S.armed[i].key:sub(1, #pre) == pre then table.remove(S.armed, i) end end
  if value ~= S.fx[kind][id][slot] then               -- identique a l'etat reel : rien a faire au GO
    S.armed[#S.armed + 1] = { action = "fx", args = value and 1 or 0, targets = {}, key = pre .. tostring(value), fxval = value,
                              fn = function() VL.set_fx(kind, id, slot, value) end }
    log("info", "arme effet %s %d slot %d : %s", kind, id, slot, value and "actif" or "bypass")
  end
  return true
end
function VL.toggle_fx(kind, id, slot) return VL.set_fx_launch(kind, id, slot, not VL.fx_cur(kind, id, slot)) end
-- NAVIGATION AUTO (geste utilisateur sur un pad d'effet) : effet active -> Twister page Effets sur CET effet
-- (source + slot du FX Router). Effet desactive : si un autre effet reste actif sur la MEME source (looper / entree),
-- on reste sur la page Effets, positionne sur un effet encore actif ; plus aucun effet actif -> page Volume.
-- Slot vide : rien.
function VL.fx_nav(kind, id, slot)
  if not S.fx_present[kind][id][slot] then VL.set_fx_slot(slot) return end
  if VL.FXED and VL.FXED.guid and S.fighter_page == VL.FX_EDIT_PAGE then return end   -- 8 dec. : editeur d'effet ouvert : le Twister y reste   -- slot vide : on le selectionne (choix de l'effet au rotatif)
  local on_slot = S.fx[kind][id][slot] and slot or nil
  if not on_slot then
    for k = 1, NSLOT do if S.fx_present[kind][id][k] and S.fx[kind][id][k] then on_slot = k break end end
  end
  if on_slot then
    S.fx_source = (kind == "input") and id or (NIN + id)
    VL.publish_fx_source()
    VL.set_fx_slot(on_slot)
    if not VL.tw_locked() then VL.set_fighter_page(6) end
  elseif not VL.tw_locked() then
    VL.set_fighter_page(VL.tw_home())                      -- V3.27 : plus d'effet actif -> page Looper (12 dec. : page Entree si une entree est choisie)
  end
end

-- 27 nov. (demande) : effet d'insert ACTIVE par une commande (rush de la page 4, scenario, web, MIDI Learn) -> Twister page Effets
-- sur cet effet, comme le pad d'effet (sauf pages verrouillees). Desactiver par une commande ne change pas de page.
function VL.fx_nav_on(kind, id, slot)
  if VL.mirror_mode or not (S.fx[kind] and S.fx[kind][id] and S.fx[kind][id][slot]) then return end
  VL.fx_nav(kind, id, slot)
end

function VL.set_fx_present(kind, id, slot, present)     -- feedback backend : un slot vide ne peut pas etre actif
  S.fx_present[kind][id][slot] = present and true or false
  if not present then S.fx[kind][id][slot] = false end
end

function VL.set_route(kind, a, b, value)
  dbg("set_route %s %s->%s = %s", tostring(kind), tostring(a), tostring(b), tostring(value))
  local m = S.routing[kind]
  if kind == "l_l" and a == b then log("debug", "L%d -> L%d desactive", a, b) return false end
  if m[a][b] == value then return false end
  m[a][b] = value
  if value and S.cfg.feedback_policy == "block" and LPF.compute_feedback()[kind .. ":" .. a .. ":" .. b] then
    m[a][b] = false
    log("warn", "route %s %d->%d refusee : creerait une boucle de feedback", kind, a, b)
    return false
  end
  notify_routing()
  -- 9 dec. : page 2, entrees pilotees par un meme clavier = EXCLUSIVES : affecter INa -> Lb coupe TOUTES les affectations
  -- (vers tous les loopers) des autres entrees de ce clavier, et le clavier joue INa (plus besoin de selectionner l'instrument)
  if kind == "in_l" and value and not VL.mirror_mode and VL.clav_list and not VL._excl then
    VL._excl = true
    local okc, L = pcall(VL.clav_list)
    for _, c in ipairs(okc and L or {}) do
      if c.has[a] then
        for _, x in ipairs(c.ins) do if x ~= a and m[x] then for bb = 1, NLOOP do if m[x][bb] then VL.set_route(kind, x, bb, false) end end end end
      end
    end
    local okd, dv = pcall(VL.dev_of_inputs)                -- 9 dec. (2) : meme controleur choisi dans REAPER (entree MIDI de la piste)
    if okd and dv[a] then
      for x = 1, NIN do if x ~= a and dv[x] == dv[a] and m[x] then for bb = 1, NLOOP do if m[x][bb] then VL.set_route(kind, x, bb, false) end end end end
    end
    pcall(VL.clav_follow, a)
    if okd then pcall(VL.dev_follow, a, dv) end
    VL._excl = nil
    if okd then
      local g = {}
      for x = 1, NIN do if dv[x] then g[#g + 1] = "IN" .. x .. "=" .. dv[x] end end
      VL.clav_diag("IN%d -> L%d affectee ; controleurs des entrees : %s", a, b, #g > 0 and table.concat(g, ", ") or "aucun (entrees MIDI des pistes IN vides ou « tous »)")
    end
  end
  -- 9 dec. : synthe ACTIVE en page 2 (IN a -> L b allume) : son instrument recoit un All Notes Off (tap NU_MidiTap, gmem 129970+a)
  if kind == "in_l" and value and not VL.mirror_mode and reaper.gmem_write then
    reaper.gmem_attach(GMEM_NAME)
    reaper.gmem_write(129970 + a, (reaper.gmem_read(129970 + a) or 0) + 1)
  end
  -- Mute auto : toujours recalculer apres un changement IN->L
  if kind == "in_l" then
    VL.update_input_mutes()
  end
  log("info", "route %s %d->%d : %s", kind, a, b, value and "ouverte" or "fermee")
  return true
end
function VL.toggle_route(kind, a, b) return VL.set_route(kind, a, b, not S.routing[kind][a][b]) end

--------------------------------------------------------------------------
-- Presets : changer de preset valide de facto les modifications du precedent.
--   - le preset actif est toujours "en edition" (S.routing / S.group_of)
--   - appui sur un autre slot : le precedent est sauvegarde, puis le nouveau est charge
--     (slot vide = fork de l'etat courant)
--   - appui long : revert du slot actif a sa derniere version validee
--------------------------------------------------------------------------
local BANKS = {
  routing = { get = function() return deepcopy({ routing = S.routing, fx = S.fx }) end,       -- routing + effets actifs
              set = function(d)
                S.routing = deepcopy(d.routing); S.fx = deepcopy(d.fx)
                VL.hooks.routing_changed(VL.routing_edges()); VL.hooks.fx_changed(VL.fx_list())
              end },
  group   = { get = function() return deepcopy(S.group_of) end,
              set = function(d)
                S.group_of = deepcopy(d)
                S.sel_group = S.group_of[S.sel_looper] or 0
                VL.hooks.groups_changed(S.group_of)
              end },
}

function LPF.init_presets()
  for name, bank in pairs(BANKS) do
    S.presets[name].active = 1
    S.presets[name].slots = { [1] = bank.get() }
  end
end

function VL.preset_press(name, n)
  local p, bank = S.presets[name], BANKS[name]
  if p.active == n then return end
  local existed = p.slots[n] ~= nil
  p.slots[p.active] = bank.get()                       -- validation implicite de l'ancien
  if p.slots[n] then bank.set(p.slots[n]) else p.slots[n] = bank.get() end
  p.active = n
  log("info", "preset %s %d actif", name, n)
  if existed and not VL._scn_quiet and VL.scn_on and VL.scn_on() then   -- [SCN] capture : r(n) / g(n)
    VL.scn_emit("glob\t" .. (name == "routing" and "r" or "g") .. "(" .. n .. ")")
  end
end

function VL.preset_revert(name, n)
  local p, bank = S.presets[name], BANKS[name]
  if p.active == n and p.slots[n] then bank.set(p.slots[n]) log("info", "preset %s %d : revert", name, n) end
end

-- appui long sur le 1er preset : efface TOUS les presets de la banque (apres confirmation) ; le preset 1 garde l'etat actuel
function VL.preset_erase(name)
  local p, bank = S.presets[name], BANKS[name]
  p.slots = { [1] = bank.get() }; p.active = 1
  log("info", "presets %s : tous effaces", name)
end
function VL.preset_erase_confirm(name)
  if VL.mirror_mode then return end
  local what = (name == "routing") and "routing" or "groupe"
  local ok = true
  if reaper and reaper.MB then
    ok = reaper.MB("Effacer tous les presets de " .. what .. " ?\n(le preset 1 est conserve avec l'etat actuel)", "Dripsody - presets de " .. what, 4) == 6
  end
  if ok then VL.preset_erase(name) end
end

--------------------------------------------------------------------------
-- Bindings : (page,row,col) -> { short = ..., long = ... }
--------------------------------------------------------------------------
local function act(action, args) return { kind = "action", action = action, args = args } end
local function act_on(looper, action, args) return { kind = "action", action = action, args = args, targets = { looper } } end
local function fn(f, led)       return { kind = "fn", fn = f, led = led } end

local BIND = {}
for p = 1, NPAGE do BIND[p] = {} end
-- instant = true : l'action courte part a l'appui ; l'action longue s'ajoute au seuil (1 s).
-- Sans instant, un pad qui a une action longue differe son action courte jusqu'au relachement.
-- defer   : l'appui court n'agit qu'au relachement, et seulement si le pad n'a pas servi de "maintien".
-- Exception volontaire : LAUNCH/GO reste differe, car un maintien doit annuler sans executer GO.
-- release : action au RELACHEMENT, seulement si l'appui etait court (l'appui long n'a pas tire)
local function bind(page, row, col, short, long, instant, defer, release)
  BIND[page][row .. "," .. col] = { short = short, long = long, instant = instant, defer = defer, release = release }
end
local function bind_all(row, col, short, long, instant, defer, release)
  for p = 1, NPAGE do bind(p, row, col, short, long, instant, defer, release) end
end

-- global : top row, groupes, pages
-- appui = selection (plus de fenetre a l appui long, 9 dec.)
-- APPUI : selectionne tout de suite ce looper et ferme la fenetre d'un AUTRE looper
-- RELACHEMENT d'un appui court : ferme la fenetre de ce looper si elle est ouverte
-- APPUI LONG : rien (9 dec. : l'ouverture de la fenetre du looper a l'appui long est supprimee, demande de l'utilisateur)
for i = 1, NLOOP do
  bind_all(0, i, fn(function() VL.looper_button_press(i) end, function() return S.sel_looper == i and "on" or "idle" end),
                 nil, true, nil,
                 fn(function() VL.looper_button_release(i) end))
end
-- GROUP n : tap = selectionne / quitte le groupe (cf. VL.select_group). MAINTENU + tap sur un looper (rangee du haut)
-- = ajoute / retire ce looper du groupe. Avec Ctrl enfonce, le tap choisit le groupe edite (cf. VL.group_pad_tap).
for g = 1, NGROUP do
  bind_all(g, 9, fn(function() VL.group_pad_tap(g) end, function() return S.sel_group == g and "on" or "idle" end), nil, false, true)
end
-- PAGE 2 / PAGE 3 : tap = on va sur la page (et on y reste) ; MAINTIEN = page TEMPORAIRE : au relachement on revient a la
-- page de depart (maintien >= 0,4 s, ou un pad touche pendant le maintien).
for p = 1, NPAGE do
  if p == 2 or p == 3 then
    bind_all(NGROUP + p, 9, fn(function() VL.page_press(p) end, function() return S.page == p and "on" or "idle" end),
             nil, true, false, fn(function() VL.page_release(p) end))
  else
    bind_all(NGROUP + p, 9, fn(function() VL.set_page(p) end, function() return S.page == p and "on" or "idle" end))
  end
end
function VL.page_press(p)
  local from = S.page
  VL.set_page(p)
  VL._mom = { p = p, from = from, t = now(), used = false }
end
function VL.page_release(p)
  local m = VL._mom
  VL._mom = nil
  if m and m.p == p and m.from ~= p and S.page == p and (m.used or now() - m.t >= 0.4) then VL.set_page(m.from) end
end

-- Page 1 : Main
-- row 0 = selection loopers | row 1 = statut loopers | rows 2-5 = ancienne grille 1-4 decalee

-- Appui intelligent sur le pad statut (rangee 1) : sort du mode affiche, sinon play/stop
-- Groupes : l'action est decidee d'apres l'etat du looper touche, puis appliquee a tous les membres de son groupe
-- (chacun n'est modifie que s'il n'est pas deja dans l'etat voulu).
function VL.status_pad_tap(i)
  local L = S.loopers[i]
  if not L then return end
  VL.select_looper(i)
  local action, want
  if L.wait_sync or L.rec_led or L.overdub or L.rec then action, want = "rec_overdub", false
  elseif L.replace then action, want = "replace", false
  elseif L.multiply then action, want = "multiply", false
  elseif L.cloud then action, want = "cloud", false
  elseif L.slicer then action, want = "slicer", false
  elseif L.rev then action, want = "reverse", false
  elseif L.playing then action, want = "stop_play", false
  elseif (L.length or 0) > 0 then action, want = "stop_play", true
  end
  if action then
    local targets, g = { i }, S.group_of[i] or 0
    if g ~= 0 and not (VL.group_inhibit and VL.group_inhibit()) then
      local m = VL.group_members(g)
      if #m > 0 then targets = m end
    end
    local def = ACTIONS[action]
    for _, m in ipairs(targets) do
      local Lm = S.loopers[m]
      if Lm and (action ~= "stop_play" or not want or (Lm.length or 0) > 0) then
        local cur = def and def.key and (Lm[def.key] and true or false) or false
        if cur ~= want then send(m, action, want) end
      end
    end
  end
  if VL.sync_out then VL.sync_out() end
end

-- V3.27 : re-appui sur Twister 7 (deja en page 7) = sous-page Custom suivante 7a -> 7b -> 7c -> 7d -> 7a
function VL.tw_cu_sub(k)
  if not (reaper and reaper.SetExtState) then return end
  if not k then k = (math.floor(tonumber(reaper.GetExtState("nowundo_vl", "tw_cu_sub")) or 1) % 4) + 1 end
  reaper.SetExtState("nowundo_vl", "tw_cu_sub", tostring(clamp(k, 1, 4)), true)
end
for n = 1, 8 do bind(1, 2, n, fn(function() if n == 7 and S.fighter_page == 7 then VL.tw_cu_sub() end VL.set_fighter_page(n) end, function() return S.fighter_page == n and "on" or "idle" end)) end   -- 7 Custom, 8 Display (ex Prev / Next looper)

-- Rangee statut (row 1) : appui intelligent play/stop / sortie de mode
for i = 1, NLOOP do
  bind(1, 1, i, fn(function() VL.status_pad_tap(i) end))
end


-- Twister pages (rangee 2 apres decalage statut)
PAD_LABEL[1]["2,1"] = "TW VOLUME"   -- pages 1 et 3 permutees (Twister v3.3) ; 9 dec. : noms sans numeros
PAD_LABEL[1]["2,2"] = "TW PITCH"
PAD_LABEL[1]["2,3"] = "TW IN / OUT"
PAD_LABEL[1]["2,4"] = "TW SLICER"
PAD_LABEL[1]["2,5"] = "TW CLOUD"
PAD_LABEL[1]["2,6"] = "TW EFFETS"
PAD_LABEL[1]["2,7"] = "TW CUSTOM"
PAD_LABEL[1]["2,8"] = "TW AFFICHAGE"
-- 9 dec. (soir) : couleur FIXE de chaque pad TW, toutes differentes : volume rouge, pitch rose, in/out vert, slicer jaune, cloud bleu,
-- effets orange, custom violet, affichage blanc. Eteint = sombre, allume = clair (seule la page Twister affichee s'allume).
VL.TW_COL = { 0xFF3030, 0xFF66B8, 0x30E050, 0xFFE020, 0x3070FF, 0xFF8A20, 0xB060FF, 0xDDDDDD }
function VL.tw_row_hex(col) if col == 5 then return PAD_RGB[1]["7,5"] or 0x66CCFF end return VL.TW_COL[col] end   -- cloud = exactement la couleur du pad CLOUD
for n = 1, 8 do PAD_RGB[1]["2," .. n] = 0xDDDDDD end   -- 9 dec. (soir) : les 8 pads TW de la meme couleur : eteint = sombre, SEULE la page Twister affichee s'allume

-- (pads 2,7 / 2,8 : ex Previous / Next looper -> pages Twister 7 et 8 ; Prev / Next restent dans le MIDI Learn et le pedalier)
for n = 1, NPRESET do
  for r, bank in ipairs({ "routing", "group" }) do
    bind(1, 2 + r, n,   -- routing=row3, group=row4
      fn(function() VL.preset_press(bank, n) end, function()
        local p = S.presets[bank]
        return p.active == n and "on" or (p.slots[n] and "idle" or "off")
      end),
      fn(function() if n == 1 then VL.preset_erase_confirm(bank) else VL.preset_revert(bank, n) end end))
  end
end
-- LAUNCH / GO : un appui active la memorisation, l'appui suivant execute tout (Go) ; appui long = annuler sans executer
VL._lp_rgb = PAD_RGB[1]["5,1"]
bind(1, 5, 1, fn(function() VL.launch_go() end,
                 function()   -- [SCN] pad rouge pendant la capture du scenario
                   if VL.scn_on() then PAD_RGB[1]["5,1"] = 0xFF2020; PAD_LABEL[1]["5,1"] = "GO  CAPTURE"
                   else PAD_RGB[1]["5,1"] = VL._lp_rgb; PAD_LABEL[1]["5,1"] = "LAUNCH / GO" end
                   return S.launch and (#S.armed > 0 and "armed" or "on") or "idle"
                 end),
               fn(function() VL.launch_cancel(); VL.scn_cmd("toggle") end))   -- [SCN] long : capture on/off ; court volontairement differe pour proteger GO
PAD_LABEL[1]["5,1"] = "LAUNCH / GO"
-- SYNC / UNSYNC du module Master Sync : court = part en cours (Main/Chorus/Bridge), long = les 3 parts. Allume = synchro engagee.
bind(1, 5, 2, fn(function() if pedal_capture_action("sync_toggle") then return end VL.sync_toggle(false) end, function() return VL.sync_is_on() and "on" or "idle" end),
               fn(function() if pedal_capture_action("sync_toggle_all") then return end VL.sync_toggle(true) end), true)
PAD_LABEL[1]["5,2"] = "SYNC/UNSYNC"; PAD_RGB[1]["5,2"] = 0x40C0FF   -- court = part en cours, long = 3 parts
-- DROP de groupe (remplace QUANTISE IN/OUT ; pad final B2 apres la permutation [LAYOUT]) : le groupe actif est mixe dans
-- sa boucle la plus longue (voir VL.drop_group). Allume pendant le calcul. Quantise reste dispo par MIDI Learn / Twister.
bind(1, 5, 7, fn(function() if pedal_capture_action("drop_group") then return end VL.drop_group() end,
                 function() local R = VL.DROP.run; return R and ((R.phase == "cap" and not R.exit) and "armed" or "on") or "idle" end),
               fn(function() VL.drop_cancel() end))   -- V3.27 : appui long = annuler le drop en cours
PAD_LABEL[1]["5,7"] = "DROP"   -- 1er appui = capture, 2e = fin au tour en cours (tout est garde), long = annuler; PAD_RGB[1]["5,7"] = 0xFF66CC
-- 27 nov. : ex FULL LOOP (reste au MIDI Learn / Twister) -> IN / LOOPER : la rangee du haut selectionne les entrees
bind(1, 5, 8, fn(function() VL.set_top_in() end, function() return S.top_in and "on" or "idle" end))
-- Miroirs FX : helpers (les binds sont UNIQUEMENT sur D5-D8 = 5,5..5,8 plus bas).
-- Maintenir PAGE 1 (5,9) puis appuyer sur D5-D8 pour changer le mode Toggle/Gate du slot.
local FX_MIRROR_EXT = "VirtualLaunchpad_FX_Mirror"
local function fx_mirror_mode(source, slot)
  local value = reaper.GetExtState(FX_MIRROR_EXT, "mode_" .. source .. "_" .. slot)
  return value == "gate" and "gate" or "toggle"
end
local function fx_mirror_set_mode(source, slot, mode)
  reaper.SetExtState(FX_MIRROR_EXT, "mode_" .. source .. "_" .. slot, mode, true)
  log("info", "FX miroir source %d slot %d : mode %s", source, slot, mode:upper())
end

-- [SCN] ex pads MAIN / CHORUS / BRIDGE (l'action "part" reste disponible, ex. par MIDI learn) -> commandes du scenario
bind(1, 6, 1, fn(function() VL.scn_cmd("validate") end, function() return VL.scn_on() and "on" or "idle" end))
bind(1, 6, 2, fn(function() VL.scn_cmd("prev") end, function() return "idle" end))
bind(1, 6, 3, fn(function() VL.scn_cmd("next") end, function() return "idle" end))
PAD_LABEL[1]["6,1"] = "VALIDER (scenario)"; PAD_LABEL[1]["6,2"] = "PAS PRECEDENT (scenario)"; PAD_LABEL[1]["6,3"] = "PAS SUIVANT (scenario)"
PAD_RGB[1]["6,1"] = 0x33DD66; PAD_RGB[1]["6,2"] = 0x66CCFF; PAD_RGB[1]["6,3"] = 0x66CCFF
-- 27 nov. : speed / pitch -12 / +12 retires (MIDI Learn / Twister), LINK en C4, C5-C8 = sends vers les aux 1-4
bind(1, 6, 4, act("link"))
PAD_RGB[1]["6,4"] = PAD_RGB[1]["6,8"] or PAD_RGB[1]["6,4"]
for a = 1, 4 do
  local sb = fn(function() VL.aux_sel_cmd(a, "tog") end, function()
    local kind, id = VL.src_targets()
    local o = VL.aux_src_open(kind, id, a)
    if o == nil then return "off" end
    return o and "on" or "idle"
  end)
  sb.aux_slot = a
  bind(1, 6, 4 + a, sb)
  PAD_RGB[1]["6," .. (4 + a)] = 0x22D3C5
end
bind(1, 7, 1, act("auto"));    bind(1, 7, 3, act("restart"), fn(function() VL.restart_all() end), true);  bind(1, 7, 4, fn(function() VL.rev_pad_press() end, function() return VL.rev_led() end), fn(function() VL.rev_pad_long() end), true)
bind(1, 7, 5, act("cloud"));   bind(1, 7, 6, act("slicer"));   bind(1, 7, 7, act("redo")); bind(1, 7, 8, act("undo"))
-- EXCLU : un seul groupe joue ; changement de groupe au synchro point commun (ancien pad CLEAR ALL)
bind(1, 8, 1, fn(function() if pedal_capture_action("excl_toggle") then return end VL.excl_toggle() end,
                 function() return VL.excl_led() end),
               fn(function() if pedal_capture_action("excl_super_toggle") then return end VL.excl_super_toggle() end), true)
PAD_LABEL[1]["8,1"] = "EXCLU"; PAD_RGB[1]["8,1"] = 0xFFD000
-- CLEAR : appui simple = partie active des loopers cibles ;
-- appui long = les 3 parties de chacun des loopers cibles (jusqu'a 3 loopers) ;
-- double clic = efface les 3 parties des 8 loopers.
bind(1, 8, 2, act("clear"), act("clear_full"), true)
BIND[1]["8,2"].double = act("clear_all_full")
-- RESET : appui simple = reset des loopers cibles ; double clic = RESET ALL (8 loopers).
-- Pas d'action longue sur RESET.
bind(1, 7, 2, act("reset"), nil, true)
BIND[1]["7,2"].double = act("reset_all")
PAD_LABEL[1]["7,2"] = "RESET"; PAD_RGB[1]["7,2"] = 0xFF8040
bind(1, 8, 3, act("one_shot"))
-- one_shot et reverse ont echange leurs places : couleurs / libelles suivent
PAD_RGB[1]["7,4"], PAD_RGB[1]["8,3"] = PAD_RGB[1]["8,3"], PAD_RGB[1]["7,4"]
PAD_LABEL[1]["7,4"], PAD_LABEL[1]["8,3"] = PAD_LABEL[1]["8,3"], PAD_LABEL[1]["7,4"]
bind(1, 8, 4, act("stop_play")); bind(1, 8, 5, act("multiply")); bind(1, 8, 6, { kind = "action", action = "replace", rep_pad = true })   -- 9 dec. : REPLACE bascule / gate
-- DOUBLE APPUI = la meme action sur les 8 loopers (comme CLEAR / RESET) : STOP/PLAY -> arrete tous ceux qui jouent.
-- 9 dec. (demande) : RESTART n'a plus de double appui (des Restart enchaines vite relancaient les 8 loopers) ;
-- APPUI LONG (1 s) sur RESTART = redemarre toutes les boucles (le 1er appui a deja agi sur le looper / groupe).
BIND[1]["8,4"].double = fn(function()
  for i = 1, NLOOP do local L = S.loopers[i]; if L and L.playing then send(i, "stop_play", false) end end
end)
-- 9 dec. (3) : pad NORMAL / REVERSE / AUTO REV (bascule a 3 etats, comme l'etiquette du pad) :
--   appui court, boucle en Normal ou Reverse      = reverse on / off (a l'appui, comme avant)
--   appui court, boucle en AUTO REV (ping-pong)   = retour en NORMAL (ping-pong off + reverse off) ; l'appui long ne fait rien ensuite
--   appui long (1 s)                              = le reverse de l'appui est annule, puis AUTO REV on
-- Un looper n'a qu'UNE boite de commande (gmem +48) : 2 commandes au meme looper dans le meme cycle = seule la 2e passe.
-- Hors mode Launch, les commandes enchainees passent donc par la file espacee (VL.queue_op / VL.fire_pump, 80 ms par looper).
VL._rev_exit = false
function VL.rev_pad_press()
  local tg = VL.targets()
  local ref = S.loopers[ref_looper(tg)] or {}
  VL._rev_exit = ref.pingpong and true or false
  if not VL._rev_exit then VL.trigger("reverse", nil, tg) return end
  if S.launch then VL.trigger("auto_rev", nil, tg) return end
  local n = 0
  for _, i in ipairs(tg) do
    local L = S.loopers[i]
    if L and L.pingpong then VL.queue_op({ action = "auto_rev", targets = { i } }); n = n + 1 end
    if L and L.rev then VL.queue_op({ action = "reverse", targets = { i } }) end
  end
  log("info", "REVERSE : sortie d'Auto Reverse -> Normal (%d looper(s))", n)
end
function VL.rev_pad_long()
  if VL._rev_exit then return end     -- cet appui a deja servi a sortir de l'Auto Reverse
  local tg = VL.targets()
  if S.launch then
    VL.trigger("reverse", nil, tg)   -- mode Launch : desarme le reverse arme a l'appui
    VL.trigger("auto_rev", nil, tg)
    return
  end
  for _, i in ipairs(tg) do
    local L = S.loopers[i]
    VL.queue_op({ action = "reverse", targets = { i } })                        -- annule le reverse de l'appui
    if not (L and L.pingpong) then VL.queue_op({ action = "auto_rev", targets = { i } }) end
  end
  log("info", "REVERSE long : Auto Reverse -> %s", table.concat(tg, ","))
end
function VL.restart_all()
  for i = 1, NLOOP do local L = S.loopers[i]; if L and (L.length or 0) > 0 then send(i, "restart", nil) end end
end
-- [REC>DUB] Appui long sur REC.
-- REC est toujours declenche IMMEDIATEMENT a l'appui (jamais au relachement).
-- Si le looper etait vide au debut de cet enregistrement, un appui long annule
-- le REC en cours puis CLEAR la prise provisoire. Dans tous les cas (vide ou non),
-- l'appui long bascule le mode REC -> OVERDUB (9 dec.).
VL.rec_dub_rgb = PAD_RGB[1]["8,8"]
VL._rd = { prev = {}, first = {}, len = {} }
function VL.rec_dub_apply()
  PAD_RGB[1]["8,8"] = VL.rec_dub and 0xCC5500 or VL.rec_dub_rgb
end
function VL.rec_dub_toggle()
  VL.rec_dub = not VL.rec_dub
  if reaper and reaper.gmem_write then reaper.gmem_attach(GMEM_NAME); reaper.gmem_write(6090, VL.rec_dub and 1 or 0) end   -- 9 dec. (soir) : le JSFX applique le mode (gmem 6090)
  if reaper and reaper.SetExtState then reaper.SetExtState("nowundo_vl", "rec_dub", VL.rec_dub and "1" or "0", true) end
  VL.rec_dub_apply()
  log("info", "REC -> OVERDUB a la sortie du 1er rec : %s", VL.rec_dub and "ON" or "OFF")
end

-- Geste long sur REC : les loopers vides ont deja commence a enregistrer a l'appui.
-- On arrete donc ce REC immediatement puis on efface la prise temporaire.
-- Puis, vide ou non, le mode REC>DUB bascule (9 dec.).
function VL.rec_pad_long(list)
  local targets = list or VL.targets()   -- 9 dec. : list = loopers vises par un REC appris dans le MIDI Learn
  local handled_empty, handled_existing = false, false
  for _, i in ipairs(targets) do
    local L = S.loopers[i]
    local was_empty = VL._rd.first[i] == true
    if not was_empty then
      was_empty = ((VL._rd.len[i] or L.length or 0) <= 0)
    end
    if was_empty then
      handled_empty = true
      -- La commande REC est un toggle : le second envoi termine le REC demarre a l'appui.
      send(i, "rec_overdub", false)
      send(i, "clear", nil)
      reset_looper(i, false)
      VL._rd.first[i] = false
      log("info", "REC long L%d : prise vide annulee et clear", i)
    else
      handled_existing = true
    end
  end
  -- 9 dec. (demande) : la bascule REC>DUB marche aussi sur un looper VIDE (c'est la que le mode sert : sortie du 1er rec).
  -- Avant, un appui long sur looper vide annulait la prise sans basculer le mode. Maintenant : prise provisoire annulee ET bascule.
  VL.rec_dub_toggle()
end

VL.rec_dub = (reaper and reaper.GetExtState and reaper.GetExtState("nowundo_vl", "rec_dub") == "1") or false
VL.rec_dub_apply()
if reaper and reaper.gmem_write then reaper.gmem_attach(GMEM_NAME); reaper.gmem_write(6090, VL.rec_dub and 1 or 0) end   -- mode sauvegarde -> JSFX
-- surveille chaque looper : fin du PREMIER rec (1 ou 8 -> 2 sur boucle vide au depart) => rec_overdub envoye une fois de plus.
-- Envoi direct au backend (pas d'evenement de capture scenario : la ligne enregistree reste "rec off").
-- 9 dec. : RUSH « overdub » (file recdub_l<i>) = REC>DUB pour CE looper et CETTE prise seulement :
-- looper vide -> REC (sa sortie passera en overdub) ; pendant le 1er REC -> fin du REC et overdub directement ;
-- boucle qui joue -> overdub ; en overdub -> sortie (comme REC). Les groupes sont deja deplies par le Scenario.
function VL.rec_dub_once(i)
  local L = S.loopers[i]
  if not L then return end
  local R = VL._rd
  R.once = R.once or {}
  local st = L.state or 0
  local rec = st == 1 or st == 7 or st == 8
  if (L.length or 0) <= 0 or (rec and R.first[i]) then R.once[i] = true end
  VL.scn_op("rec_overdub", i, nil)               -- [SCN]
  gmem_write_cmd(i, 52)                          -- 9 dec. (soir) : JSFX cmd 52 (overdub pour cette prise)
  log("info", "rush overdub L%d (%s)", i, R.once[i] and "sortie du 1er rec en overdub" or "overdub")
end
-- 9 dec. : AUTO (pad D4 de la page 1). Allumer : looper VIDE = Auto + REC tout de suite, qui ATTEND le signal (etat 7) ;
-- boucle presente = Auto + Auto-Replace tout de suite. Eteindre : Auto-Replace coupe, REC encore en attente annule (rien
-- d'enregistre), Auto coupe ; un REC deja parti (le signal est venu) continue. Decision sur le looper selectionne, appliquee au groupe.
-- 9 dec. (soir) : la decision est dans le JSFX (cmd 49), donc la MEME pour MIDI Learn / Twister / web / pedalier ; rushes / Scenario : cmd 19 brute.
function VL.auto_pad()
  local tg = VL.targets()
  local s0 = S.loopers[tg[1] or 1]
  local want = not (s0 and s0.auto)
  for _, i in ipairs(tg) do
    local L = S.loopers[i]
    if L and (L.auto and true or false) ~= want then VL.queue_op({ action = "auto", targets = { i } }) end   -- le JSFX (cmd 49) decide : REC en attente / Auto-Replace / sortie
  end
  log("info", "AUTO %s -> %s", want and "ON" or "OFF", table.concat(tg, ","))
end
-- 9 dec. : pad REPLACE : mode BASCULE (un appui = on / off) ou GATE (actif tant qu'on appuie) ; PAGE 1 maintenue + REPLACE = change
function VL.rep_mode()
  local v = (reaper and reaper.GetExtState) and reaper.GetExtState("VirtualLaunchpad_FX_Mirror", "repmode") or ""
  return v == "gate" and "gate" or "toggle"
end
function VL.rep_set_mode(m)
  if reaper and reaper.SetExtState then reaper.SetExtState("VirtualLaunchpad_FX_Mirror", "repmode", m, true) end
  log("info", "REPLACE : mode %s", m)
end
function VL.rep_gate(tg, on)                 -- on : Replace (Auto-Replace si Auto) sur les boucles ; off : sortie
  for _, i in ipairs(tg or {}) do
    local L = S.loopers[i]
    if L and (L.length or 0) > 0 then
      if on and not L.replace and not L.rec then     -- pas pendant un REC / overdub (une seule commande par cycle)
        send(i, "replace", true)
      elseif not on and L.replace then send(i, "replace", false) end
    end
  end
end
function VL.rec_dub_tick()
  if VL.mirror_mode then return end
  if reaper and reaper.gmem_read then            -- mode REC>DUB change par un autre envoyeur (MIDI Learn, Twister, web) : LED et sauvegarde
    reaper.gmem_attach(GMEM_NAME)
    local g = (reaper.gmem_read(6090) or 0) > 0.5
    if g ~= VL.rec_dub then
      VL.rec_dub = g
      reaper.SetExtState("nowundo_vl", "rec_dub", g and "1" or "0", true)
      VL.rec_dub_apply()
    end
  end
  local R = VL._rd
  for i = 1, NLOOP do
    local L = S.loopers[i]
    if L then
      local st = L.state or 0
      local prev = R.prev[i] or 0
      if st ~= 1 and st ~= 7 and st ~= 8 then R.len[i] = L.length or 0 end
      if (st == 1 or st == 7 or st == 8) and prev ~= 1 and prev ~= 7 and prev ~= 8 then
        R.first[i] = (R.len[i] or 0) <= 0
      end
      if (prev == 1 or prev == 8) and st == 2 then
        R.first[i] = false      -- 9 dec. (soir) : la sortie du 1er REC en overdub est faite par le JSFX (mode gmem 6090, cmd 52)
        if R.once then R.once[i] = nil end
      end
      if st == 0 and prev ~= 0 and R.once then R.once[i] = nil end   -- 9 dec. : prise annulee / clear : le rush overdub ne vaut plus
      R.prev[i] = st
    end
  end
end
-- ===================== DROP DE GROUPE (JSFX V3.25 + NU_DropCapture) =====================
-- NU_DropCapture, pose temporairement en bout de chaine de la piste du looper cible (les autres loopers du groupe y
-- arrivent par des sends post-fader sur 2 canaux ajoutes), enregistre UN passage de la boucle la plus longue, tel qu'on l'entend :
-- effets des pistes (slots FX), Slicer, Cloud, Beat Repeat, vitesse / pitch, In/Out, volumes, faders.
-- A la fin du passage : la cible joue le mixdown "a plat" (ses effets sont coupes, ils sont dans l'enregistrement ;
-- UNDO sur elle = sa boucle d'avant), les autres loopers qui jouaient sont EFFACES dans le meme bloc, le groupe est supprime.
-- Echanges gmem : 300 + (i-1)*10 = accuse du looper i (+1 horloge, +5 duree), 380 signal final, 381 cible,
-- 393 depart de la capture, 394 fin de capture, 395 gain (1 / volume de la piste cible), 396 latence des effets (PDC).
VL.DROP = { BASE = 300, CAP = 3500000, run = nil, msg = nil, msg_t = 0, tok = 0 }
function VL.drop_note(fmt, ...)
  local ok, m = pcall(string.format, fmt, ...)
  VL.DROP.msg = ok and m or tostring(fmt); VL.DROP.msg_t = now()
  log("info", "DROP : %s", VL.DROP.msg)
end
function VL.drop_rd(i, k) return reaper.gmem_read(VL.DROP.BASE + (i - 1) * 10 + k) or 0 end
-- V3.25 (corrige) : la capture se fait SUR LA PISTE DU LOOPER CIBLE (meme bloc audio que lui : calage exact).
-- On ajoute 2 canaux libres a la piste, les autres loopers y arrivent par des sends post-fader, et NU_DropCapture est pose
-- en bout de chaine (broches 3/4 sur ces 2 canaux). Tout est retire a la fin (ou en cas d'abandon).
function VL.drop_capture_on(tt)
  local n = math.floor(reaper.GetMediaTrackInfo_Value(tt, "I_NCHAN") or 2)
  if n < 2 then n = 2 end
  if n + 2 > 64 then return nil end
  reaper.SetMediaTrackInfo_Value(tt, "I_NCHAN", n + 2)
  local before = reaper.TrackFX_GetCount(tt)
  local fx
  for _, name in ipairs({ "JS:NU_DropCapture.jsfx", "JS:NU_DropCapture", "JS:Dripsody/NowUndo/NU_DropCapture.jsfx", "JS:Dripsody/NowUndo/NU_DropCapture", "NU Drop Capture", "NU_DropCapture" }) do
    local r = reaper.TrackFX_AddByName(tt, name, false, 1)
    if r and r >= 0 then fx = r break end
  end
  if not fx or reaper.TrackFX_GetCount(tt) <= before then
    reaper.SetMediaTrackInfo_Value(tt, "I_NCHAN", n)
    return nil
  end
  -- broches 3/4 (entree et sortie) -> canaux n+1 / n+2 de la piste (index 0 : n, n+1)
  if reaper.TrackFX_SetPinMappings then
    for io = 0, 1 do
      for k = 0, 1 do
        local c = n + k
        reaper.TrackFX_SetPinMappings(tt, fx, io, 2 + k, c < 32 and (1 << c) or 0, c >= 32 and (1 << (c - 32)) or 0)
      end
    end
  end
  reaper.TrackFX_SetEnabled(tt, fx, true)
  return fx, n
end
function VL.drop_unsend(R)
  if not R or R.cleaned then return end
  R.cleaned = true
  local tt = R.tt
  if tt then
    for _, src in ipairs(R.sends or {}) do
      for idx = reaper.GetTrackNumSends(src, 0) - 1, 0, -1 do
        if reaper.GetTrackSendInfo_Value(src, 0, idx, "P_DESTTRACK") == tt
           and math.floor(reaper.GetTrackSendInfo_Value(src, 0, idx, "I_DSTCHAN")) == R.ch then
          reaper.RemoveTrackSend(src, 0, idx); break
        end
      end
    end
    for fx = reaper.TrackFX_GetCount(tt) - 1, 0, -1 do
      local _, nm = reaper.TrackFX_GetFXName(tt, fx, "")
      if (nm or ""):lower():find("drop capture", 1, true) then reaper.TrackFX_Delete(tt, fx) end
    end
    if R.nch then reaper.SetMediaTrackInfo_Value(tt, "I_NCHAN", R.nch) end
  end
  R.sends = nil
end
function VL.drop_abort(R, fmt, ...)
  reaper.gmem_attach(GMEM_NAME)
  reaper.gmem_write(VL.DROP.BASE + 80, VL.DROP.tok + 0.75)
  VL.drop_unsend(R)
  VL.DROP.run = nil
  VL.drop_note(fmt, ...)
end
-- duree entendue d'une boucle (samples) : fenetre In/Out / vitesse de lecture
function VL.drop_period(i)
  local L = S.loopers[i] or {}
  if L.slicer then return L.length or 0 end   -- V3.27 : en Slicer, le JSFX capture un cycle de son horloge (= la longueur)
  local w = (L.loop_width or 0) > 0 and L.loop_width or (L.length or 0)
  local r = L.speed or 1
  if L.link or L.slicer or L.cloud then r = r * 2 ^ ((L.pitch or 0) / 12) end
  return w / math.max(0.01, r)
end
function VL.drop_group()
  local D = VL.DROP
  if VL.mirror_mode or not (reaper and reaper.gmem_attach and reaper.gmem_read and reaper.gmem_write) then return end
  -- V3.27 : DROP ON / OFF. 1er appui = la capture demarre (elle tourne en continu sur un cycle) ; 2e appui = sortie au
  -- prochain debut de cycle (la cible bascule seule, a l'echantillon pres) ; appui long = annuler (VL.drop_cancel).
  if D.run then
    local R = D.run
    if R.phase == "cap" and not R.exit then
      reaper.gmem_attach(GMEM_NAME)
      reaper.gmem_write(D.BASE + 80, D.tok + 0.25)
      R.exit = true
      VL.drop_note("DROP OFF : la boucle se ferme a la fin du tour en cours (tout depuis DROP ON est garde), looper %d", R.tgt)
    else VL.drop_note(R.exit and "bascule en attente du debut de cycle" or "capture en preparation") end
    return
  end
  local g = S.sel_group or 0
  if VL.group_inhibit and VL.group_inhibit() then g = 0 end
  -- V3.27 : sans groupe = DROP SOLO du looper selectionne (il enregistre ce qu'il fait entendre : vitesse, reverse, slicer,
  -- cloud, effets de sa piste... puis le rejoue a plat). Un groupe ou un seul looper joue = drop solo, le groupe reste.
  local members = (g > 0) and VL.group_members(g) or { S.sel_looper or 0 }
  local cand, tgt, tp = {}, nil, -1
  for _, i in ipairs(members) do
    local L = S.loopers[i]
    if L and L.playing and (L.length or 0) > 0 then
      cand[#cand + 1] = i
      local p = VL.drop_period(i)
      if p > tp + 0.5 or (math.abs(p - tp) <= 0.5 and i == S.sel_looper) then tgt, tp = i, p end
    end
  end
  if #cand == 0 then
    if g > 0 then VL.drop_note("aucun looper ne joue dans le groupe %d", g) else VL.drop_note("le looper selectionne ne joue pas") end
    return
  end
  local solo = (#cand == 1)
  if tp > D.CAP - 4800 then VL.drop_note("boucle trop longue pour le drop (max %.0f s)", D.CAP / 48000) return end
  local tracks = VL.resolve_tracks(true)
  for _, i in ipairs(cand) do
    if not tracks.loopers[i] then VL.drop_note("piste du looper %d introuvable", i) return end
  end
  local tt = tracks.loopers[tgt]
  local nch0 = math.floor(reaper.GetMediaTrackInfo_Value(tt, "I_NCHAN") or 2)
  local cfx, ch = VL.drop_capture_on(tt)
  if not cfx then
    VL.drop_note("JSFX 'NU_DropCapture.jsfx' introuvable (dossier Effects de REAPER) ou piste du looper %d pleine", tgt)
    return
  end
  local R = { phase = "arm", g = solo and 0 or g, tgt = tgt, cand = cand, src = {}, tt = tt, ch = ch, nch = nch0, sends = {}, t0 = now() }
  for _, i in ipairs(cand) do if i ~= tgt then R.src[#R.src + 1] = i end end
  -- sends post-fader temporaires des autres loopers vers les 2 canaux ajoutes de la piste cible
  local pdc = 0
  for _, i in ipairs(R.src) do
    local tr = tracks.loopers[i]
    local idx = reaper.CreateTrackSend(tr, tt)
    if idx and idx >= 0 then
      reaper.SetTrackSendInfo_Value(tr, 0, idx, "I_SENDMODE", 0)
      reaper.SetTrackSendInfo_Value(tr, 0, idx, "I_SRCCHAN", 0)
      reaper.SetTrackSendInfo_Value(tr, 0, idx, "I_DSTCHAN", ch)
      LPF.send_nomidi(tr, idx)
      reaper.SetTrackSendInfo_Value(tr, 0, idx, "D_VOL", 1)
      reaper.SetTrackSendInfo_Value(tr, 0, idx, "B_MUTE", 0)
      R.sends[#R.sends + 1] = tr
    end
  end
  local tv = reaper.GetMediaTrackInfo_Value(tt, "D_VOL") or 1
  D.tok = (math.floor(now() * 10) % 1000000) + 1
  if D.tok == D.last_tok then D.tok = D.tok + 1 end
  D.last_tok = D.tok
  reaper.gmem_attach(GMEM_NAME)
  reaper.gmem_write(D.BASE + 80, 0); reaper.gmem_write(D.BASE + 94, 0)
  reaper.gmem_write(D.BASE + 97, 0); reaper.gmem_write(D.BASE + 92, 0); reaper.gmem_write(D.BASE + 90, 0)   -- V3.27 : compteurs de la capture
  reaper.gmem_write(D.BASE + 81, tgt)
  reaper.gmem_write(D.BASE + 95, tv > 0.01 and 1 / tv or 1)
  reaper.gmem_write(D.BASE + 96, pdc)
  gmem_write_cmd(tgt, 34, D.tok)
  for _, i in ipairs(R.src) do gmem_write_cmd(i, 35, D.tok) end
  D.run = R
end
function VL.drop_tick(t)
  local D, R = VL.DROP, VL.DROP.run
  if not R then return end
  reaper.gmem_attach(GMEM_NAME)
  local tok = D.tok
  if R.phase == "arm" then
    local a = VL.drop_rd(R.tgt, 0)
    if a == tok + 0.75 then VL.drop_abort(R, "le looper %d ne peut pas servir de cible (etat change ?)", R.tgt) return end
    local all = (a == tok)
    for _, i in ipairs(R.src) do if VL.drop_rd(i, 0) ~= tok then all = false end end
    if not all then
      if t - R.t0 > 1.5 then VL.drop_abort(R, "un looper ne repond pas (JSFX V3.27 charge partout ?)") end
      return
    end
    if #R.src > 0 and t - R.t0 < 0.15 then return end        -- laisse aux sends le temps d'etre actifs
    reaper.gmem_write(D.BASE + 93, tok)
    R.phase = "cap"; R.t1 = t
    VL.drop_note("DROP ON : capture du looper %d en cours (DROP a nouveau = bascule au prochain cycle, appui long = annuler)", R.tgt)
    return
  end
  if R.phase == "cap" then
    if (reaper.gmem_read(D.BASE + 94) or 0) == tok + 0.75 then VL.drop_abort(R, "la capture a refuse le cycle") return end
    local a = VL.drop_rd(R.tgt, 0)
    if a == tok + 0.75 then VL.drop_abort(R, "drop annule : la boucle du looper %d a change (part, longueur, overdub...)", R.tgt) return end
    if a ~= tok + 0.5 then
      if R.exit and t - R.t1 > 1 and (reaper.gmem_read(D.BASE + 97) or 0) == 0 then
        VL.drop_abort(R, "capture muette : NU_DropCapture ne tourne pas sur la piste ?")
      end
      return
    end
    -- la cible a bascule (a l'echantillon pres, au debut de son cycle) : ses effets sont dans l'enregistrement
    for slot = 1, NSLOT do
      if S.fx.looper[R.tgt][slot] then VL.set_fx("looper", R.tgt, slot, false) end
    end
    if VL.apply_fx then VL.apply_fx() end
    reaper.gmem_write(D.BASE + 80, tok + 0.5)                   -- (anciens JSFX) + fin pour tout le monde
    VL.drop_unsend(R)
    D.run = nil
    if R.g == 0 then
      VL.drop_note("drop solo : le looper %d rejoue a plat ce qu'il faisait entendre (UNDO = sa boucle d'avant)", R.tgt)
      return
    end
    for _, i in ipairs(VL.group_members(R.g)) do VL.assign_group(i, 0) end   -- le groupe est supprime
    VL._chord_group[R.g] = nil
    VL.drop_note("%d boucle(s) enregistree(s) dans le looper %d, les autres sont effacees, groupe %d supprime (UNDO sur le looper %d = sa boucle d'avant)",
      #R.cand, R.tgt, R.g, R.tgt)
  end
end
function VL.drop_cancel()
  local R = VL.DROP.run
  if R then VL.drop_abort(R, "drop annule (rien n'a change)") else VL.drop_note("aucun drop en cours") end
end

-- commandes externes (script MIDI learn) : ExtState NowUndo_VLcmd/q = lignes "nom<TAB>temps"
function VL.ext_cmd_poll()
  if VL.mirror_mode or not (reaper and reaper.GetExtState) then return end
  local c = reaper.GetExtState("NowUndo_VLcmd", "q")
  if c == "" then return end
  reaper.SetExtState("NowUndo_VLcmd", "q", "", false)
  local t = reaper.time_precise()
  for line in c:gmatch("[^\n]+") do
    local name, ts = line:match("^(%a[%w_]*)\t([%d%.]+)")
    if name == "rec_dub_toggle" and ts and t - tonumber(ts) < 2 then VL.rec_dub_toggle() end
    -- 9 dec. : appui long sur un REC appris dans le MIDI Learn = meme geste que l'appui long du pad REC (rec_long_<masque>)
    local rlm = name and tonumber(name:match("^rec_long_(%d+)$"))
    if rlm and ts and t - tonumber(ts) < 2 then
      local list = {}
      for i = 1, NLOOP do if rlm & (1 << (i - 1)) ~= 0 then list[#list + 1] = i end end
      if #list > 0 then VL.rec_pad_long(list) end
    end
    if name == "drop_group" and ts and t - tonumber(ts) < 2 then VL.drop_group() end   -- MIDI Learn / Scenario / web
    local rdl = name and tonumber(name:match("^recdub_l(%d+)$"))                       -- 9 dec. : rush « overdub »
    if rdl and ts and t - tonumber(ts) < 2 then VL.rec_dub_once(rdl) end
    -- 7 dec. : rush « drop on » / « drop off » (et relachement en GATE) : seulement si l'etat n'y est pas deja (un 2e appui basculerait)
    if (name == "drop_on" or name == "drop_off") and ts and t - tonumber(ts) < 2 then
      local R = VL.DROP and VL.DROP.run
      local on = R ~= nil and not R.exit
      if (name == "drop_on") ~= on then VL.drop_group() end
    end
    -- fxsrc_<n> : source choisie a la main dans le FX Router (1..NIN entrees, NIN+1.. loopers) -> pads d'effets D5-D8
    local fsn = name and tonumber(name:match("^fxsrc_(%d+)$"))
    if fsn and ts and t - tonumber(ts) < 2 and fsn >= 1 and fsn <= NIN + NLOOP then
      S.fx_source = fsn
      VL.publish_fx_source()
    end
    if name and ts and t - tonumber(ts) < 2 then
      -- fxg_<looper>_<slot>_tog (boutons d'effet du web) : comme le pad d'effet, le groupe du looper suit
      local gi, gs = name:match("^fxg_(%d+)_(%d+)_tog$")
      gi, gs = tonumber(gi), tonumber(gs)
      if gi and gs and gi >= 1 and gi <= NLOOP and gs >= 1 and gs <= NSLOT then
        local value = not VL.fx_cur("looper", gi, gs)
        local list, g = { gi }, S.group_of[gi] or 0
        if g ~= 0 then
          local m = VL.group_members(g)
          if #m > 0 then list = m end
        end
        for _, li in ipairs(list) do VL.set_fx_launch("looper", li, gs, value) end
        VL.fx_nav_on("looper", gi, gs)
      end
    end
    -- R(n) / G(n) du script Scenario : meme geste qu'un appui sur le pad du slot n, mais RAPPEL seulement (slot vide : rien)
    local pbank, pn = (name or ""):match("^preset_(%a+)_(%d+)$")
    if pbank and ts and t - tonumber(ts) < 2 and (pbank == "routing" or pbank == "group") then
      pn = tonumber(pn)
      if pn >= 1 and pn <= NPRESET and S.presets[pbank].slots[pn] then
        VL._scn_quiet = true; VL.preset_press(pbank, pn); VL._scn_quiet = false
      end
    end
    -- 5 dec. : rushes xtpo / /tpo : tempo de REAPER x2 / divise par 2, quantifie sur la boucle maitre (VL.tpo_tick)
    if (name == "tpo_x2" or name == "tpo_d2") and ts and t - tonumber(ts) < 2 then VL.tpo_cmd(name) end
    -- sync / unsync / syncall / unsyncall du script Scenario (comme le pad SYNC/UNSYNC, sans bascule)
    if (name == "sync_on" or name == "sync_off" or name == "sync_all_on" or name == "sync_all_off") and ts and t - tonumber(ts) < 2 then
      VL._scn_quiet = true
      VL.sync_set(name:find("_on", 1, true) ~= nil, name:find("_all_", 1, true) ~= nil)
      VL._scn_quiet = false
    elseif (name == "sync_tog" or name == "sync_all_tog") and ts and t - tonumber(ts) < 2 then   -- 10 dec. : rush « sync » seul = bascule
      VL.sync_diag("commande recue : " .. name .. (VL.mirror_mode and " (MIROIR : ignore)" or ""))
      VL._scn_quiet = true
      VL.sync_toggle(name == "sync_all_tog")
      VL._scn_quiet = false
    end
    -- e<n> du script Scenario : effet n du looper i (page Effects), comme un appui sur son pad : on / off / tog
    local fi, fs, fa = (name or ""):match("^fx_(%d+)_(%d+)_(%a+)$")
    if fi and ts and t - tonumber(ts) < 2 then
      fi, fs = tonumber(fi), tonumber(fs)
      if fi >= 1 and fi <= NLOOP and fs >= 1 and fs <= NSLOT then
        VL._scn_quiet = true
        if fa == "on" then VL.set_fx("looper", fi, fs, true)
        elseif fa == "off" then VL.set_fx("looper", fi, fs, false)
        elseif fa == "tog" then VL.toggle_fx("looper", fi, fs) end
        VL._scn_quiet = false
        VL.fx_nav_on("looper", fi, fs)
      end
    end
    -- V3.27 (rushes) : grp_<l>_<g> = looper l dans le groupe g (0 = sans groupe) ; grpoff_<l>_<g> = sort du groupe g s'il y est
    --                  lppage_<n> = page n du Launchpad ; p4page_<k> = sous-page k de la page 4 ; twpage_<n> = page n du Twister
    if name and ts and t - tonumber(ts) < 2 then
      local gl, gg = name:match("^grp_(%d+)_(%d+)$")
      local ol, og = name:match("^grpoff_(%d+)_(%d+)$")
      gl, gg, ol, og = tonumber(gl), tonumber(gg), tonumber(ol), tonumber(og)
      if gl and gg and gl >= 1 and gl <= NLOOP and gg >= 0 and gg <= NGROUP then VL.assign_group(gl, gg) end
      if ol and og and ol >= 1 and ol <= NLOOP and S.group_of[ol] == og then VL.assign_group(ol, 0) end
      local lp = tonumber(name:match("^lppage_(%d+)$"))
      if lp and lp >= 1 and lp <= NPAGE and S.page ~= lp then VL.set_page(lp) end
      local pk = tonumber(name:match("^p4page_(%d+)$"))
      if pk and VL.set_layer("rp" .. pk) and S.page ~= 4 then VL.set_page(4) end
      local tim = name:match("^topin_(%a+)$")                              -- 27 nov. : IN / LOOPER (MIDI Learn, rush "inputs")
      if tim then VL.set_top_in((tim == "on") or (tim == "tog" and not S.top_in)) end
      local asa, asm = name:match("^auxsel_(%d+)_(%a+)$")                 -- 27 nov. : send aux a de la selection (pad C5-C8)
      if asa then VL.aux_sel_cmd(tonumber(asa), asm)
      elseif name:match("^aux") then VL.aux_cmd(name) end                   -- 26 nov. : sends aux (rushes)
      if name:match("^gain_") then VL.gain_cmd(name) end                    -- 11 dec. : gain des entrees
      if name:match("^pan_") then VL.pan_cmd(name) end                      -- 10 dec. : panoramique de la piste
      if name:match("^fxwet_") then VL.fxwet_cmd(name) end                  -- 10 dec. : dry/wet commun des 4 slots
      local drn = name:match("^dashrec_(%d+)$")                            -- 10 dec. : REC du Dashboard en mode EXCLU = meme chemin que le pad REC (synchro, groupes)
      if drn and ts and t - tonumber(ts) < 2 and not VL.mirror_mode then
        drn = tonumber(drn)
        local tg
        if drn >= 1 and drn <= NLOOP then
          tg = { drn }
          local g = S.group_of[drn] or 0
          if g > 0 and not (VL.group_inhibit and VL.group_inhibit()) then local m = VL.group_members(g); if #m > 0 then tg = m end end
        else tg = VL.targets() end
        exec("rec_overdub", nil, tg)
      end
      local dpn = name:match("^dashplay_(%d+)$")                           -- 10 dec. : PLAY du Dashboard en mode EXCLU = meme chemin que le pad PLAY/STOP
      if dpn and ts and t - tonumber(ts) < 2 and not VL.mirror_mode then
        dpn = tonumber(dpn)
        local tg
        if dpn >= 1 and dpn <= NLOOP then
          tg = { dpn }
          local g = S.group_of[dpn] or 0
          if g > 0 and not (VL.group_inhibit and VL.group_inhibit()) then local m = VL.group_members(g); if #m > 0 then tg = m end end
        else tg = VL.targets() end
        exec("stop_play", nil, tg)
      end
      if (name == "looper_next" or name == "looper_prev") and t - tonumber(ts) < 2 and not VL.mirror_mode then   -- 10 dec. (51) : rush « sel next / prev », MIDI Learn, Dashboard
        VL.select_looper(((S.sel_looper - 1 + (name == "looper_next" and 1 or -1)) % NLOOP) + 1)
        VL.sel_kind = "l"
      end
      local sk, sn = name:match("^sel_(%a+)_(%d+)$")                       -- 9 dec. : rush « sel » / « in1 » seul = selection looper / entree
      if sk and ts and t - tonumber(ts) < 2 and not VL.mirror_mode then
        sn = tonumber(sn)
        if sk == "lp" and sn >= 1 and sn <= NLOOP then
          VL.top_looper_press(sn)                          -- 10 dec. : rush « lN » en GATE / TOGGLE = pad looper du haut tenu (chord de groupe)
        elseif sk == "lr" and sn >= 1 and sn <= NLOOP then
          VL.top_looper_release(sn)
        elseif sk == "l" and sn >= 1 and sn <= NLOOP then
          VL.select_looper(sn)
        elseif sk == "in" and sn >= 1 and sn <= NIN then
          VL.select_input(sn)
        end
      end
      local lm = name:match("^lnch_(%a+)$")                                  -- 10 dec. : rush « launch » (LAUNCH / GO du pad)
      if lm and ts and t - tonumber(ts) < 2 and not VL.mirror_mode then
        if lm == "go" then VL.launch_go()
        elseif lm == "on" then if not S.launch then VL.launch_go() end
        elseif lm == "fire" then if S.launch then VL.fire() end
        elseif lm == "off" then VL.launch_cancel() end
      end
      local xm = name:match("^excl_(%a+)$")                               -- 9 dec. : rush "exclu" (EXCLU / SUPER EXCLU du pad C2)
      if xm and ts and t - tonumber(ts) < 2 and not VL.mirror_mode then
        local want = (xm == "on" or xm == "super") and true or (xm == "off" and false or nil)
        if xm == "supertog" then
          if S.exclusive and S.super then VL.excl_toggle() else if not S.exclusive then VL.excl_toggle() end; S.super = true end
        elseif xm == "super" then
          if not S.exclusive or not S.super then if not S.exclusive then VL.excl_toggle() end; S.super = true end
        elseif want == nil then VL.excl_toggle()
        elseif want ~= (S.exclusive == true) then VL.excl_toggle()
        elseif want and S.super then S.super = false end                  -- "exclu on" quand SUPER : retour a EXCLU simple
      end
      local ik, im = name:match("^iso_(%d+)_(%a+)$")                      -- 9 dec. : rush "iso" (mute qui sort du parent et des sends aux)
      if ik then VL.set_looper_iso(tonumber(ik), im) end
      local mk, mm = name:match("^inmute_(%d+)_(%a+)$")                    -- V3.27 : rush "in1 mute" / "in1 mute off"
      mk = tonumber(mk); if mk == 0 then mk = VL.sel_in() end
      if mk and mk >= 1 and mk <= NIN then
        local list, mmode = VL.in_group_list(mk), mm                        -- 10 dec. : une entree groupee fait suivre son groupe (sauf inhibe)
        if mm == "tog" and #list > 1 then mmode = VL.input_parent_cut(mk) and "off" or "on" end
        for _, kk in ipairs(list) do VL.set_input_mute(kk, mmode) end
      end
      if name and name:match("^mod_") and ts and t - tonumber(ts) < 2 then VL.mod_cmd(name) end
    if name == "twpage_10t" or name == "twpage_back" then                -- 3 dec. : go tmod en TOGGLE / relache : retour a la page d'avant
      if S.fighter_page == 10 then VL.set_fighter_page(VL.tw_back_page(reaper.GetExtState("nowundo_vl", "mod_prev")))
      elseif name == "twpage_10t" then VL.set_fighter_page(10) end
    end
    local fm = name:match("^twfocus_(%a+)$")
    if fm then VL.tw_focus_set(fm) end
    local tw, tws = name:match("^twpage_(%d+)_?(%d*)$")                  -- twpage_7_2 = page 7, sous-page b (rush "go t7b")
      tw = tonumber(tw)
      if tw == 11 then VL.fx_editor_focus() elseif tw and tw >= 1 and (tw <= 10 or tw == 12) then if tw == 7 and tonumber(tws) then VL.tw_cu_sub(tonumber(tws)) end VL.set_fighter_page(tw) end
      -- V3.27 (8 Waves interactif) : sel_<i> = selectionne L i ; stap_<i> = tap du pad de la 2e rangee (statut) de L i ;
      -- ctrlgrp_<i>_1 = 1er Ctrl+clic (L i libre -> nouveau groupe, groupe -> on edite le sien) ; ctrlgrp_<i>_0 = clics
      -- suivants, Ctrl toujours tenu : L i entre / sort de ce groupe (meme geste que Ctrl + clic sur la rangee du haut)
      local si = tonumber(name:match("^sel_(%d+)$"))
      if si and si >= 1 and si <= NLOOP and S.sel_looper ~= si then VL.select_looper(si) end
      local fe, fn_ = name:match("^sl(%a%a%a)_(%d+)$")                    -- 30 nov. : slexp_n / slimp_n / slclr_n (presets du Slicer)
      fn_ = tonumber(fn_)
      if fe == "exp" then VL.slf_export(fn_) elseif fe == "imp" then VL.slf_import(fn_)
      elseif fe == "clr" and fn_ and fn_ >= 1 and fn_ <= NLOOP then gmem_write_cmd(fn_, 44) end
      local ia = name:match("^instru_(%w+)$")                              -- 30 nov. : rush instru 3 (= selectionner IN3) / next / prev
      if ia and not VL.mirror_mode then VL.instr(ia) end
      local ie = tonumber(name:match("^inst_(%d+)$") or "")                -- 9 dec. : rush inst [in3] / 8Waves = editer l'instrument
      if ie and not VL.mirror_mode then VL.fx_editor("inst", "input", (ie >= 1 and ie <= NIN) and ie or VL.sel_in(), nil, S.fighter_page) end
      if not VL.mirror_mode then                                           -- 30 nov. (soir) : instruments dans les entrees
        local mk, mh = name:match("^inmode_([%dx]+)_(%a+)$")
        if mk and tonumber(mk) == 99 then for kk = 1, NIN do VL.set_in_mode(kk, mh) end    -- 10 dec. : toutes les entrees (all in midi / all in audio)
        elseif mk then for kk in mk:gmatch("%d+") do VL.set_in_mode(tonumber(kk), mh) end end   -- liste « 1x4x7 » (in1/4/7 midi)
        local ck, cc = name:match("^inch_([%dx]+)_(%d+)$")
        if ck then for kk in ck:gmatch("%d+") do VL.set_in_ch(tonumber(kk), cc) end end
        local kn, kt = name:match("^clav_(%d+)_(%d+)$")
        if kn then VL.clav_target(tonumber(kn), kt) end
        local kl = name:match("^clavier_(%a+)$")
        if kl then VL.set_clav_loop(kl) end
      end
      local sk = tonumber(name:match("^selin_(%d+)$"))                    -- 30 nov. (8 Waves) : selectionner l'entree k (source FX)
      if sk and sk >= 1 and sk <= NIN then VL.select_input_tog(sk) end
      local ti = tonumber(name:match("^stap_(%d+)$"))
      if ti and ti >= 1 and ti <= NLOOP then VL.status_pad_tap(ti) end
      local ci, cfirst = name:match("^ctrlgrp_(%d+)_([01])$")
      ci = tonumber(ci)
      if ci and ci >= 1 and ci <= NLOOP then
        if cfirst == "1" or not VL._w8g then
          local g = S.group_of[ci] or 0
          if g == 0 then g = VL.first_empty_group() or 0; if g > 0 then VL.assign_group(ci, g) end end
          VL._w8g = g
          VL.select_looper(ci)
        elseif VL._w8g > 0 then
          VL.assign_group(ci, (S.group_of[ci] == VL._w8g) and 0 or VL._w8g)
        end
      end
    end
    -- fxin_<n>_<slot>_<on|off|tog> : effet d'une ENTREE (page web Twister / Effets)
    local ii, is_, ia = (name or ""):match("^fxin_(%d+)_(%d+)_(%a+)$")
    if ii and ts and t - tonumber(ts) < 2 then
      ii, is_ = tonumber(ii), tonumber(is_); if ii == 0 then ii = VL.sel_in() end
      if ii >= 1 and ii <= NIN and is_ >= 1 and is_ <= NSLOT then
        local fv                                                           -- (pas de « a and false or b » : false retombait sur b)
        if ia == "on" then fv = true elseif ia == "off" then fv = false elseif ia == "tog" then fv = not VL.fx_cur("input", ii, is_) end
        if fv ~= nil then for _, kk in ipairs(VL.in_group_list(ii)) do VL.set_fx_launch("input", kk, is_, fv) end end   -- 10 dec. : le groupe d'entrees suit
        VL.fx_nav_on("input", ii, is_)
      end
    end
  end
end
bind(1, 8, 7, act("rerec"));     bind(1, 8, 8, act("rec_overdub"), fn(function() VL.rec_pad_long() end), true) -- REC + sortie REC immediats a l'appui ; long = bascule REC>DUB (+ annule/clear la prise si vide)

-- [LAYOUT] page 1 final (notation échiquier, A = bas) — permutation SANS toucher D3-D8 :
--   A1 CLEAR | A2 RESET | B1 FULL LOOP | B2 DROP | C2 EXCLU | C3 SYNC
--   D2 PAS PRECEDENT | D3 PAS SUIVANT | D4 AUTO | D5-D8 FX (poses explicitement apres)
do
  local MOVE = {
    ["8,1"] = "6,2",  -- EXCLU -> C2
    ["8,2"] = "8,1",  -- CLEAR -> A1
    ["7,2"] = "8,2",  -- RESET -> A2
    ["5,2"] = "6,3",  -- SYNC -> C3
    ["5,7"] = "7,2",  -- DROP (ex QUANTISE) -> B2
    ["5,8"] = "7,1",  -- FULL LOOP -> B1
    ["6,2"] = "5,2",  -- PAS PRECEDENT -> D2
  }
  for _, map in ipairs({ BIND[1], PAD_LABEL[1], PAD_RGB[1] }) do
    local old = {}
    for from in pairs(MOVE) do old[from] = map[from] end
    for from, to in pairs(MOVE) do map[to] = old[from] end
  end
end

-- === RANGEE D (row 5) : positions FINALES, jamais d'FX sur D3/D4 ===
-- D3 = pas suivant scenario
bind(1, 5, 3, fn(function() VL.scn_cmd("next") end, function() return "idle" end))
PAD_LABEL[1]["5,3"] = "PAS SUIVANT (scenario)"
PAD_RGB[1]["5,3"] = 0x66CCFF
-- D4 = AUTO
bind(1, 5, 4, { kind = "action", action = "auto", auto_pad = true })   -- 9 dec. : VL.auto_pad (vide = REC en attente ; boucle = Auto-Replace)
PAD_LABEL[1]["5,4"] = "AUTO"
PAD_RGB[1]["5,4"] = 0x9999FF
-- D5-D8 = miroirs FX 1..4 uniquement
do
  for n = 1, NSLOT do
    local slot = n
    local function fx_target()
      local source = clamp(S.fx_source or (NIN + clamp(S.sel_looper or 1, 1, NLOOP)), 1, NIN + NLOOP)
      if source <= NIN then return "input", source end
      return "looper", source - NIN
    end
    local function fx_targets() local _, _, list = VL.src_targets() return list end   -- 27 nov. : groupe de loopers OU d'entrees
    local function fx_pad_action()
      local kind, id = fx_target()
      local value = not VL.fx_cur(kind, id, slot)
      for _, tg in ipairs(fx_targets()) do VL.set_fx_launch(tg[1], tg[2], slot, value) end
      VL.fx_nav(kind, id, slot)
    end
    local function fx_pad_state()
      local kind, id = fx_target()
      if not S.fx_present[kind][id][slot] then return "off" end
      if S.launch and VL.fx_armed(kind, id, slot) then return "armed" end   -- 10 dec. : changement memorise par Launch = pad qui clignote
      return S.fx[kind][id][slot] and "on" or "idle"
    end
    local mirror_binding = fn(fx_pad_action, fx_pad_state)
    mirror_binding.fx_mirror_slot = slot
    bind(1, 5, 4 + n, mirror_binding)  -- cols 5..8 seulement
    PAD_LABEL[1]["5," .. (4 + n)] = "FX SLOT " .. n .. " (PAGE 1 + pad = mode)"
    PAD_RGB[1]["5," .. (4 + n)] = 0xFF2DA0
  end
end
-- B1 = IN / LOOPER (pose en 5,8 puis deplace par MOVE)
PAD_LABEL[1]["7,1"] = "IN / LOOPER (rangee du haut)"; PAD_RGB[1]["7,1"] = 0x2D9BFF
-- D2 label (action deja deplacee par MOVE depuis 6,2)
PAD_LABEL[1]["5,2"] = "PAS PRECEDENT (scenario)"
PAD_RGB[1]["5,2"] = 0x66CCFF

-- Pages 2 / 3 / 4 : matrices
local function route_pad(page, row, col, kind, a, b)
  local sh = fn(function() VL.toggle_route(kind, a, b) end)
  sh.paint = { get = function() return S.routing[kind][a][b] end,
               set = function(v) VL.set_route(kind, a, b, v) end }
  if kind == "in_l" then
    -- page 2 : gestes lies au PARENT de l'entree (etat lu dans REAPER)
    --   appui court, case affectee ET entree sortie du parent : desaffecte + remet dans le parent (au relachement)
    --   appui court sinon : bascule seulement l'affectation
    --   appui long, case NON affectee : affecte + sort l'entree du parent
    --   appui long, case affectee : bascule le parent SANS desaffecter du looper
    sh.paint.snap = function() return VL.input_parent_cut(a) end
    sh.paint.after_short = function(prev, was_cut)
      if prev and was_cut then VL.set_input_parent(a, true) end
    end
    sh.paint.on_long = function(prev, was_cut)
      if prev then
        VL.set_route("in_l", a, b, true);  VL.set_input_parent(a, was_cut and true or false)
      else
        VL.set_route("in_l", a, b, true);  VL.set_input_parent(a, false)
      end
    end
  end
  bind(page, row, col, sh)
end
for row = 1, 8 do for col = 1, 8 do
  -- P2 : ligne = INPUT (1..NIN), colonne = looper destination
  if row <= NIN then route_pad(2, row, col, "in_l", row, col) end
  -- P3 : comme la page 2 (9 dec., demande de l'utilisateur) : ligne = looper source, colonne = looper destination ; diagonale desactivee
  if row ~= col then route_pad(3, row, col, "l_l", row, col) end
end end

--------------------------------------------------------------------------
-- Page 4 : page d'EXTENSION de controle a couches
-- Une couche = { id, name, cell(row, col) -> spec ou nil }
-- spec = { short = binding, long = binding?, hex = couleur de famille, state = function() -> etat LED, label = texte|fonction }
-- Les couches pilotent des loopers PRECIS (colonnes) : pas d'adressage par groupe.
--------------------------------------------------------------------------
local LAYERS, LAYER_BY_ID = {}, {}
local main_state                      -- etat LED d'un pad de la page Main (defini avec le rendu) ; reutilise par la couche Groups

function VL.register_layer(def)
  def.cells = {}
  for row = 1, 8 do for col = 1, 8 do
    local spec = def.cell(row, col)
    if spec then
      spec.bind = { short = spec.short, long = spec.long, instant = spec.instant, defer = spec.defer, release = spec.release }
      def.cells[row .. "," .. col] = spec
    end
  end end
  LAYERS[#LAYERS + 1] = def
  LAYER_BY_ID[def.id] = def
end

local function cur_layer() return LAYER_BY_ID[S.p4_layer] or LAYERS[1] end
LPF.npages = function() return math.max(1, math.min(#LAYERS, #((VL.macros and VL.macros.pages) or {}))) end
setmetatable(BIND[4], { __index = function(_, key)               -- la grille de la page 4 vient de la couche courante
  local spec = cur_layer().cells[key]
  return spec and spec.bind
end })

function VL.layers()
  local out = {}
  for k = 1, LPF.npages() do local l = LAYERS[k]; out[#out + 1] = { id = l.id, name = l.name } end   -- V3.27 : pages existantes
  return out
end
function VL.set_layer(id)
  if not LAYER_BY_ID[id] then return false end
  local k = tonumber(id:match("^rp(%d+)$"))
  if k and k > LPF.npages() then return false end
  S.p4_layer = id
  VL.hooks.layer_changed(id)
  log("info", "page 4 : couche %s", id)
  return true
end
function VL.cycle_layer()
  local n = LPF.npages()
  if n == 0 then return end
  local idx = 0
  for i, l in ipairs(LAYERS) do if l.id == S.p4_layer then idx = i; break end end
  if idx == 0 then idx = 1 end            -- couche inconnue : on repart de la premiere
  VL.set_layer(LAYERS[idx % n + 1].id)    -- derniere -> premiere (circulaire)
end

-- libelle d'un pad (fenetre de test) : dynamique pour la page 4 et le bouton PAGE 4

-- Rangee 1 page Main : statut des 8 loopers (affichage + appui intelligent)
local STATUS_HEX = {
  empty     = 0x202020,
  rec       = 0xFF0000,   -- premier rec
  wait_sync = 0xFF0000,   -- attente sortie de rec (clignote)
  play      = 0x00CC44,   -- play
  overdub   = 0xFF8800,   -- overdub
  multiply  = 0x9933FF,   -- multiply (violet, comme le bouton)
  stop      = 0x00CC44,   -- stop avec contenu (vert clignotant)
  cloud     = 0x3399FF,   -- cloud
  slicer    = 0xFFD320,   -- slicer
  reverse   = 0xFF66AA,   -- reverse
  replace   = 0xFF5500,   -- replace (autre orange)
}

local function looper_status0(i)
  local L = S.loopers[i]
  local has = (L.length or 0) > 0
  -- Priorite transport / modes
  if L.wait_start then return "WAIT", STATUS_HEX.wait_sync, "armed" end
  if L.wait_sync then return "WAIT SYNC", STATUS_HEX.wait_sync, "armed" end
  if L.rec_led then return "REC", STATUS_HEX.rec, "on" end
  if L.replace then return "REPLACE", STATUS_HEX.replace, "on" end
  if L.multiply then return "MULT", STATUS_HEX.multiply, "on" end
  if L.overdub then return "DUB", STATUS_HEX.overdub, "on" end
  if L.playing then
    if L.cloud then return "CLOUD", STATUS_HEX.cloud, "on" end
    if L.slicer then return "SLICER", STATUS_HEX.slicer, "on" end
    if L.rev then return "REVERSE", STATUS_HEX.reverse, "on" end
    return "PLAY", STATUS_HEX.play, "on"
  end
  if has then
    -- stop avec boucle : vert clignotant ; reverse/cloud/slicer en stop restent visibles
    if L.cloud then return "CLOUD", STATUS_HEX.cloud, "member_cursor" end
    if L.slicer then return "SLICER", STATUS_HEX.slicer, "member_cursor" end
    if L.rev then return "REVERSE", STATUS_HEX.reverse, "member_cursor" end
    return "STOP", STATUS_HEX.stop, "member_cursor"
  end
  return "EMPTY", STATUS_HEX.empty, "off"
end
local function looper_status(i)   -- 10 dec. : une action Action Quantize en attente = le pad du looper clignote
  local a, b, c = looper_status0(i)
  local L = S.loopers[i]
  if c == "on" and L and (L.qa or 0) > 0 then c = "armed" end
  return a, b, c
end

function VL.pad_label(page, row, col)
  if page == 1 and row and row >= 2 and col and col <= 8 and not VL._p1raw then   -- 9 dec. (soir) : pad perso / vide (avant les libelles d'usine des rangees 5-8)
    local k = row .. "," .. col
    local e = VL.p1o.by and VL.p1o.by[k]
    if e and e.k == "x" and not (VL.p1o.lay and VL.p1o.lay[k]) then return nil end
    local pd = VL.p1o_def(row, col)
    if pd then return type(pd.label) == "function" and pd.label() or pd.label end
  end
  -- Rangée D (row 5) : labels HARDCODÉS — indépendants de PAD_LABEL / MOVE (évite les bugs remote)
  if page == 1 and row == 5 then
    if col == 1 then
      if VL.scn_on and VL.scn_on() then return "GO  CAPTURE" end   -- 9 dec. : textes raccourcis (long = capture scenario)
      return "LAUNCH / GO"
    elseif col == 2 then
      return "PAS PREC."
    elseif col == 3 then
      return "PAS SUIV."
    elseif col == 4 then
      return "AUTO"
    elseif col >= 5 and col <= 8 then
      local slot = col - 4
      local mode = "TOGGLE"
      local source = clamp(S.fx_source or (NIN + clamp(S.sel_looper or 1, 1, NLOOP)), 1, NIN + NLOOP)
      if fx_mirror_mode then
        local ok, m = pcall(fx_mirror_mode, source, slot)
        if ok and m then mode = tostring(m):upper() end
      end
      return "FX SLOT " .. slot .. " " .. mode
    end
  end
  if row == 0 and col >= 1 and col <= NIN and S.top_in then               -- 27 nov. : rangee du haut en mode ENTREES
    local g = S.in_group_of[col] or 0
    return "IN " .. col .. (g > 0 and (" G" .. g) or "")
  end
  if page == 1 and row == 6 and col == 4 then return "LINK PITCH / SPEED" end
  if page == 1 and row == 6 and col >= 5 and col <= 8 then
    local a = col - 4
    local kind, id = VL.src_targets()
    return "SEND " .. a .. " " .. (kind == "input" and "IN" or "L") .. id .. " " .. VL.aux_pad_mode(a):upper()
  end
  if page == 1 and row and row >= 2 and not VL._p1raw and VL.p1o_def(row, col) then                  -- 9 dec. (soir) : pad perso de la page 1
    local pd = VL.p1o_def(row, col)
    return type(pd.label) == "function" and pd.label() or pd.label
  end
  if page == 1 and row == 8 and col == 6 then return "REPLACE " .. (VL.rep_mode() == "gate" and "GATE" or "BASCULE") end
  if page == 1 and row == 7 and col == 1 then return S.top_in and "IN / LOOPER : ENTREES" or "IN / LOOPER : LOOPERS" end
  if row == 8 and col == 9 then return "RUSHES " .. cur_layer().name end   -- 9 dec. : nom, plus de numero
  if page == 1 and row == 1 and col >= 1 and col <= 8 then
    local label = looper_status(col)
    return "L" .. col .. " " .. label
  end
  if page == 4 and row >= 1 and col <= 8 then
    local spec = cur_layer().cells[row .. "," .. col]
    if not spec then return nil end
    return type(spec.label) == "function" and spec.label() or spec.label
  end
  local lab = PAD_LABEL[page] and PAD_LABEL[page][row .. "," .. col]
  return lab and (VL.LBL_SHORT[lab] or lab)
end
-- 9 dec. : pads de page du Launchpad : nom de la page, plus de numero ni de texte en trop
VL.LBL_SHORT = { ["Launchpad PAGE 1 Main"] = "MAIN", ["Launchpad PAGE 2 Routing in"] = "ROUTING IN", ["Launchpad PAGE 3 Routing lp"] = "ROUTING LOOPERS",
                 ["PAGE 4"] = "RUSHES" }

-- 27 nov. : "t" (toggle) / "g" (gate) pour un pad de rush de la page 4, sinon nil
function VL.cell_band(page, row, col)
  if page == 1 and row and row >= 2 and col and col <= 8 then local pd = VL.p1o_def(row, col); return pd and pd.band and pd.band() or nil end
  if page ~= 4 or not row or row < 1 or col > 8 then return nil end
  local spec = cur_layer().cells[row .. "," .. col]
  return spec and spec.band and spec.band() or nil
end

local function p1col(key, fallback) return PAD_RGB[1][key] or fallback or COL.default end
local function ui_sel(fnc) return fn(fnc) end

-- Couche EFFETS : insert, bypass par slot
-- (V3.27 : couche retiree, la page 4 n'a plus que des pages de rushes)

-- Couche GROUPS : affectation des loopers aux groupes (comme la page d'origine), presets de groupe,
-- et rappel des 3 dernieres lignes de la page Main (memes pads : memes cibles looper / groupe actif)
-- (V3.27 : couche retiree, la page 4 n'a plus que des pages de rushes)

-- Couche RC-505 : une colonne par looper, les fonctions majeures de BAS en HAUT (Rec en bas)
local RC_ROWS = {
  { "rec_overdub", "REC",       p1col("8,8") },  { "clear",  "CLEAR",     p1col("8,1") },
  { "replace",     "REPLACE",   p1col("8,6") },  { "restart",  "RESTART",   p1col("7,3") },
  { "reverse",     "REVERSE",   p1col("7,4") },  { "auto_rev", "PING PONG", p1col("7,4") },
  { "slicer",      "SLICER",    p1col("7,6") },  { "cloud",  "CLOUD",     p1col("7,5") },
}
-- (V3.27 : couche retiree, la page 4 n'a plus que des pages de rushes)

-- Pads "-/+" : 2 pads par looper et par parametre ; rangee impaire = loopers 1-4, rangee paire = loopers 5-8
local function pair_cell(row, col)
  return ((row - 1) % 2) * 4 + math.ceil(col / 2), (col % 2 == 1) and -1 or 1
end
local function sign_str(sg) return sg < 0 and "-" or "+" end

local NUDGES = { 0.1, 0.5, 1, 2, 5, 10, 25, 50 }                    -- % de la longueur de la boucle (mode libre)
local function fmtn(v) return (v == math.floor(v)) and tostring(math.floor(v)) or tostring(v) end

-- Couche ACTION MACROS (remplace l'ancienne couche Tune) : 64 pads (8 x 8), un par emplacement du chutier.
-- Les macros se creent / se nomment / se colorent dans NowUndo_Scenario.lua (onglet MACROS) et se glissent ici.
-- Donnees partagees par ExtState "NowUndo_Macros" (set = macros + disposition, rev = numero de version).
-- Un appui envoie la macro au script Scenario (ExtState NowUndo_Scn/mcr) avec les cibles actuelles
-- (looper selectionne ou groupe actif, cf. VL.targets) : le script Scenario doit donc tourner.
local MACRO_EXT = "NowUndo_Macros"
VL.macros = { by_id = {}, layout = {}, rev = nil, last_poll = -1e9, last_rev = -1e9, flash = {}, on = {}, on_s = nil }

function LPF.macros_parse(txt)
  local by_id, layout, pages, lmode = {}, {}, {}, {}
  for line in (txt or ""):gmatch("[^\r\n]+") do
    local f = {}
    for w in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = w end
    if f[1] == "M" and tonumber(f[2]) then
      by_id[math.floor(tonumber(f[2]))] = { id = math.floor(tonumber(f[2])), color = math.floor(tonumber(f[3]) or 0xAAAAAA), name = f[4] or "", text = f[5] or "", toggle = (f[6] == "1"), all = (f[7] == "1"), gate = (f[8] == "1") }
    elseif f[1] == "L" and tonumber(f[2]) and tonumber(f[3]) then
      layout[math.floor(tonumber(f[2]))] = math.floor(tonumber(f[3]))
      if f[4] == "n" or f[4] == "t" or f[4] == "g" then lmode[math.floor(tonumber(f[2]))] = f[4] end   -- 27 nov. : mode de la case
    elseif f[1] == "P" and tonumber(f[2]) then
      pages[math.floor(tonumber(f[2]))] = f[3] or ""
    end
  end
  local np = 0; for k in pairs(pages) do if k > np then np = k end end
  for k = 1, math.min(np, 26) do pages[k] = pages[k] or "" end
  return by_id, layout, pages, lmode
end

function VL.macros_poll(t)
  if not (reaper and reaper.GetExtState) then return end
  t = t or now()
  local M = VL.macros
  if t - M.last_poll < 0.1 then return end
  M.last_poll = t
  local on_s = reaper.GetExtState(MACRO_EXT, "on")             -- macros TOGGLE actuellement actives (publie par NowUndo_Scenario)
  if on_s ~= M.on_s then
    M.on_s, M.on = on_s, {}
    for tok in on_s:gmatch("[^,%s]+") do M.on[tok] = true end      -- 27 nov. : "id" (rush) ou "id@case" (etat propre a un pad)
  end
  local pend_s = reaper.GetExtState(MACRO_EXT, "pend")          -- macros avec une action armee (*) en attente de synchro
  if pend_s ~= M.pend_s then
    M.pend_s, M.pend = pend_s, {}
    for n in pend_s:gmatch("%d+") do M.pend[tonumber(n)] = true end
  end
  if t - M.last_rev < 0.4 then return end
  M.last_rev = t
  local rev = reaper.GetExtState(MACRO_EXT, "rev")
  if rev == M.rev then return end
  M.rev = rev
  M.by_id, M.layout, M.pages, M.lmode = LPF.macros_parse(reaper.GetExtState(MACRO_EXT, "set"))
  if #M.pages == 0 then M.pages = { "Rushes" } end
  for k = 1, 26 do LAYERS[k].name = string.char(96 + k) .. " " .. (M.pages[k] or "") end   -- nom affiche dans le menu
  if not VL.p4_moff() or (VL.p4_moff() // 64 + 1) > #M.pages then S.p4_layer = "rp1" end
end

-- libelle d'un pad : le nom, sinon l'action elle-meme (jamais "Macro 3")
function LPF.macro_label(m)
  local n = m.name or ""
  if n == "" or n:match("^Macro %d+$") then return m.text or "" end
  return n
end

-- Alt + clic sur un pad : retire la macro de ce pad (elle reste dans le chutier du script Scenario, qui recharge la disposition)
function VL.macro_unplace(cell)
  local lines = {}
  for line in (reaper.GetExtState(MACRO_EXT, "set") or ""):gmatch("[^\r\n]+") do
    local kind, c = line:match("^(%a)\t(%d+)")
    if not (kind == "L" and tonumber(c) == cell) then lines[#lines + 1] = line end
  end
  local rev = string.format("%.4f", reaper.time_precise())
  reaper.SetExtState(MACRO_EXT, "set", table.concat(lines, "\n"), true)
  reaper.SetExtState(MACRO_EXT, "rev", rev, false)
  VL.macros.layout[cell] = nil
  VL.macros.rev = rev
  log("info", "macro retiree du pad %d", cell)
end

-- Reecrit la disposition (lignes L) dans l'ExtState partage ; fn(lay) modifie lay : case -> id de macro
function VL.macros_layout_edit(fn)
  local lines, lay = {}, {}
  local lm = {}
  for line in (reaper.GetExtState(MACRO_EXT, "set") or ""):gmatch("[^\r\n]+") do
    local kind, c, id, md = line:match("^(%a)\t(%d+)\t(%d+)\t?([ntg]?)")
    if kind == "L" then lay[tonumber(c)] = tonumber(id); if md ~= "" then lm[tonumber(c)] = md end else lines[#lines + 1] = line end
  end
  fn(lay, lm)
  local cells = {}
  for c in pairs(lay) do cells[#cells + 1] = c end
  table.sort(cells)
  for _, c in ipairs(cells) do lines[#lines + 1] = "L\t" .. c .. "\t" .. lay[c] .. (lm[c] and ("\t" .. lm[c]) or "") end
  local rev = string.format("%.4f", reaper.time_precise())
  reaper.SetExtState(MACRO_EXT, "set", table.concat(lines, "\n"), true)
  reaper.SetExtState(MACRO_EXT, "rev", rev, false)
  VL.macros.layout = lay
  VL.macros.lmode = lm
  VL.macros.rev = rev
end

-- Depose des macros (ids) sur une case : la 1re sur la case visee, les suivantes dans les cases libres qui suivent.
-- Case occupee : echange si la macro deposee etait deja sur le Launchpad, sinon l'occupant va dans la 1re case libre.
function VL.macro_drop(ids, cell)
  -- 27 nov. : deposer un rush depuis le Scenario = un pad DE PLUS (le meme rush peut etre sur plusieurs pads, chacun avec son mode) ;
  -- on ne le retire plus de ses autres pads. Case occupee par un autre rush : l'occupant part dans la 1re case libre de la sous-page.
  VL.macros_layout_edit(function(lay, lm)
    local p0 = ((cell - 1) // 64) * 64                 -- V3.27 : on reste dans la sous-page visee
    local function free_from(c) while c <= p0 + 64 and lay[c] do c = c + 1 end; return c end
    local nextc = cell
    local function dm(id)                             -- 29 nov. : mode par defaut du rush (clic droit dans la liste du Scenario), nil = normal
      local m = VL.macros.by_id[id]
      return m and (m.gate and "g" or (m.toggle and "t" or nil)) or nil
    end
    for n, id in ipairs(ids) do
      if n == 1 then
        local occ, ocm = lay[cell], lm[cell]
        if occ ~= id then
          lay[cell] = id; lm[cell] = dm(id)
          if occ then local c = free_from(p0 + 1); if c <= p0 + 64 then lay[c] = occ; lm[c] = ocm end end
        end
      else
        local c = free_from(nextc + 1)
        if c > p0 + 64 then c = free_from(p0 + 1) end
        if c <= p0 + 64 then lay[c] = id; lm[c] = dm(id); nextc = c end
      end
    end
  end)
  log("info", "macro(s) deposee(s) en case %d", cell)
end

-- Deplace une macro d'une case a une autre (echange si la case visee est occupee)
function VL.macro_move(from, to)
  if from == to then return end
  VL.macros_layout_edit(function(lay, lm)
    local a, b = lay[from], lay[to]
    if not a then return end
    lay[to] = a; lay[from] = b
    lm[to], lm[from] = lm[from], lm[to]
  end)
  log("info", "macro deplacee : case %d -> %d", from, to)
end

function VL.macro_at(cell)
  if cell > 2000 then                                 -- 9 dec. (soir) : pad perso de la page 1 (voir VL.p1o_*)
    local e = VL.p1o_entry(cell)
    if not e then return nil end
    return e.k == "m" and VL.macros.by_id[tonumber(e.v)] or (e.k == "t" and e.pm) or nil
  end
  local id = VL.macros.layout[cell]
  return id and VL.macros.by_id[id] or nil
end
-- 27 nov. : mode d'une case : celui choisi pour la case (clic droit), sinon celui du rush ("n" normal, "t" toggle, "g" gate)
function VL.cell_mode(cell)
  local m = VL.macro_at(cell)
  if not m then return nil end
  if cell > 2000 then local e = VL.p1o_entry(cell); return e and e.mode or "n" end
  return (VL.macros.lmode or {})[cell] or "n"          -- 27 nov. : plus de mode global du rush (le Scenario a recopie l'ancien sur les pads)
end
function VL.set_cell_mode(cell, md)                  -- md = "n" / "t" / "g", ou nil = mode du rush
  VL.macros_layout_edit(function(lay, lm) if lay[cell] then lm[cell] = md end end)
end

-- gst : "on" (appui) / "off" (relachement) pour une macro GATE ; tg : cibles imposees (celles de l'appui)
function VL.macro_fire(cell, gst, tg)
  local m = VL.macro_at(cell)
  if not m then return end
  if cell > 2000 and m.pseudo then                    -- pad perso « rush ecrit » : meme file que les commandes ecrites du Dashboard (mode n / t / g)
    local e, md = m.pseudo, m.pseudo.mode or "n"
    VL.macros.flash[cell] = now() + 0.25
    if md == "t" then e.flip = not e.flip end
    local q = reaper.GetExtState("NowUndo_Scn", "mtx")
    reaper.SetExtState("NowUndo_Scn", "mtx", q .. (e.v:gsub("[\t\r\n]", " ")) .. "\t" .. string.format("%.3f", reaper.time_precise()) .. "\t" .. (gst or "") .. "\t" .. md .. "\n", false)
    log("info", "pad perso '%s' -> %s %s", e.name, e.v, gst or "")
    return
  end
  tg = tg or VL.targets()
  VL.macros.flash[cell] = now() + 0.25
  local hb = tonumber(reaper.GetExtState("NowUndo_Scn", "alive")) or 0
  if reaper.time_precise() - hb > 2 then log("warn", "macro '%s' : le script NowUndo_Scenario ne tourne pas", LPF.macro_label(m)) end
  local cur = reaper.GetExtState("NowUndo_Scn", "mcr")
  if VL.cell_mode(cell) == "t" then                  -- diagnostic des toggles : qui a declenche ce rush (Dripsody_toggle_diag.txt, a la suite des lignes du Scenario)
    pcall(function()
      local tb = debug.traceback("", 2):gsub("\n%s*", " < "):gsub("[^%w%._:<%s%(%)']", ""):sub(1, 260)
      local p = reaper.GetResourcePath() .. "/Dripsody_toggle_diag.txt"
      local f = io.open(p, "a"); if f then f:write(string.format("%s [LP %s] pad %d rush %s mode t gst=%s via %s\n", os.date("%H:%M:%S"), VL.BUILD, cell, tostring(m.id), tostring(gst or ""), tb)); f:close() end
    end)
  end
  reaper.SetExtState("NowUndo_Scn", "mcr", cur .. string.format("%d\t%s\t%.3f\t%s\t%s\t%d\n", m.id, table.concat(tg, ","), reaper.time_precise(), gst or "", VL.cell_mode(cell) or "", cell), false)
  log("info", "macro '%s' -> %s %s", LPF.macro_label(m), table.concat(tg, ","), gst or "")
end

function VL.macro_press(cell)
  local m = VL.macro_at(cell)
  if not m then return end
  if VL.alt_held and VL.alt_held() then                                        -- Alt + clic : retire du Launchpad (page 1 : retour au pad d'usine) ; Ctrl + clic = HOLD du groupe, trop risque pour effacer
    if cell > 2000 then VL.p1o_remove(VL.p1o_key(cell)) else VL.macro_unplace(cell) end
    return
  end
  if VL.cell_mode(cell) == "g" then
    VL.macros.gate_tg = VL.macros.gate_tg or {}
    VL.macros.gate_tg[cell] = VL.targets()            -- le relachement visera les memes loopers
    VL.macro_fire(cell, "on", VL.macros.gate_tg[cell])
  else
    VL.macro_fire(cell)
  end
end

function VL.macro_release(cell)
  local m = VL.macro_at(cell)
  if not m or VL.cell_mode(cell) ~= "g" then return end
  local tg = VL.macros.gate_tg and VL.macros.gate_tg[cell]
  if VL.macros.gate_tg then VL.macros.gate_tg[cell] = nil end
  VL.macro_fire(cell, "off", tg)   -- gate : relachement = tout OFF (pas une bascule)
end
-- 9 dec. (soir) : OPTIONS PAR PAD (propres a la case, ExtState persistant NowUndo_Macros/opt, lignes « case<TAB>led<TAB>long<TAB>double ») :
--   led    = regle d'allumage (etat reel du looper vise : rec, auto, rev...) au lieu de « toujours allume / bascule du rush »
--   long   = rush (texte libre, comme un objet du Dashboard) lance apres 1 s de maintien ; le pad lance toujours son rush a l'appui
--   double = rush lance au double appui (a la place de l'appui court)
-- 10 dec. : famille d'un rush (1 reverse / ping-pong, 2 pitch, 4 vitesse, 8 In / Out) pour faire clignoter son pad tant que l'action est en attente
function VL.qa_kind(t)
  t = (t or ""):lower()
  if t:find(",", 1, true) then return nil end
  t = t:gsub("^%s*all%s+", ""):gsub("^%s*[lgi][n]?[%d/%-%.]+%s+", "")
  local w = t:match("^%s*(%a+)")
  if w == "rev" or w == "reverse" or w == "pp" or w == "autorev" then return 1 end
  if w == "pitch" then return 2 end
  if w == "speed" then return 4 end
  if w == "in" or w == "out" or w == "width" then return 8 end
  local ob = { rec = 16, overdub = 16, play = 32, stop = 32, replace = 64, multiply = 256, oneshot = 512, auto = 1024, mute = 2048,
    a = 4096, d = 4096, link = 8192, warp = 16384, slicer = 32768, cloud = 65536, br = 131072, fullloop = 262144 }
  if ob[w] then return ob[w] end
  return nil
end
-- Texte execute par le script Scenario (file « mtx »), sur la selection / le groupe actif. Pas de long / double sur un pad GATE.
VL.LEDR = {
  { "rec", "REC / Dub", function(L) return L.rec end },           { "overdub", "Overdub", function(L) return L.overdub end },
  { "play", "Play", function(L) return L.playing end },           { "replace", "Replace", function(L) return L.replace end },
  { "multiply", "Multiply", function(L) return L.multiply end },  { "auto", "Auto", function(L) return L.auto end },
  { "rev", "Reverse", function(L) return L.rev end },             { "autorev", "Auto Reverse", function(L) return L.pingpong end },
  { "mute", "Mute", function(L) return L.mute end },              { "slicer", "Slicer", function(L) return L.slicer end },
  { "cloud", "Cloud", function(L) return L.cloud end },           { "link", "Link P/S", function(L) return L.link end },
  { "oneshot", "One-Shot", function(L) return L.oneshot end },    { "recdub", "Mode REC>DUB", function() return VL.rec_dub end },
}
VL.LEDR_BY = {}; for _, r in ipairs(VL.LEDR) do VL.LEDR_BY[r[1]] = r end
VL.popt = { raw = nil, by = {} }
function VL.popt_get(cell)
  local raw = reaper.GetExtState(MACRO_EXT, "opt")
  if raw ~= VL.popt.raw then
    VL.popt.raw, VL.popt.by = raw, {}
    for line in raw:gmatch("[^\n]+") do
      local c, led, lg, db = line:match("^(%d+)\t([^\t]*)\t([^\t]*)\t?([^\t]*)")
      if c then VL.popt.by[tonumber(c)] = { led = led, long = lg, double = db } end
    end
  end
  return VL.popt.by[cell]
end
function VL.popt_set(cell, field, v)
  VL.popt_get(cell)
  local o = VL.popt.by[cell] or { led = "", long = "", double = "" }
  o[field] = (v or ""):gsub("[\t\r\n]", " ")
  VL.popt.by[cell] = o
  local lines = {}
  for c, x in pairs(VL.popt.by) do
    if x.led ~= "" or x.long ~= "" or x.double ~= "" then lines[#lines + 1] = string.format("%d\t%s\t%s\t%s", c, x.led, x.long, x.double) end
  end
  table.sort(lines)
  local txt = table.concat(lines, "\n")
  reaper.SetExtState(MACRO_EXT, "opt", txt, true)
  VL.popt.raw = txt
  if cell > 2000 then VL._p1_snap_t = now() + 3 end
end
function VL.popt_eff(cell, f)                         -- 9 dec. : champ long / double ; un pad « inN » seul garde sa 2e fonction d'origine : appui long = mute de l'entree
  local o = VL.popt_get(cell)
  if o and o[f] ~= "" then return o[f] end
  if f == "long" then                                                      -- 9 dec. : pad « go tmod » (page Modulation du Twister) : appui long = liste des modulations (rush mp)
    local m = VL.macro_at(cell)
    if m and (m.text or ""):match("^%s*go%s+tmod%s*$") then return "mp" end
  end
  return ""
end
-- 9 dec. : pad de rush « inN » seul = EXACTEMENT un pad de la rangee du haut en mode ENTREES (VL.in_top_press : selection / re-tap, GROUP tenu = groupe,
-- HOLD, appui long = in mute ; allumage identique : couleur du groupe, bleu = mute / MIDI, curseur). La rangee du haut physique ne change pas ; exclusif avec les loopers (VL.sel_kind = dernier choix).
function VL.in_rush(cell)
  local m = VL.macro_at(cell)
  local t = m and (m.text or "")
  return t and tonumber(t:match("^%s*in(%d+)%s*$") or t:match("^%s*in(%d+)%s+sel%s*$")) or nil
end
function VL.l_rush(cell)
  local m = VL.macro_at(cell)
  local t = m and (m.text or "")
  return t and tonumber(t:match("^%s*l(%d+)%s*$") or t:match("^%s*l(%d+)%s+sel%s*$")) or nil
end
function VL.in_rush_press(k, key)
  local b = BIND[S.page][key]
  if (VL.sel_kind or (S.top_in and "in" or "l")) ~= "in" then S.kb_off = true end   -- une entree qui n'est pas CHOISIE : le 1er appui la choisit (sinon l'entree 1, « choisie » par defaut, serait coupee)
  VL.in_top_press(k, now(), key, b)
  local d = VL.down_of(key)
  if d and b and b.long then d.in_long = nil end                          -- un appui long defini par l'utilisateur garde la priorite
end
function VL.in_top_led(k)
  local hg = VL.held_group()
  local sg = (S.sel_in_group > 0 and #VL.in_members(S.sel_in_group) > 0) and S.sel_in_group or nil
  local g = S.in_group_of[k] or 0
  local base = (g > 0) and GROUP_COL[g] or 0x99FF66
  if VL.in_is_midi(k) then base = 0x1EC8FF end
  if VL.input_parent_cut and VL.input_parent_cut(k) then base = 0x2D5BFF end
  if (VL.sel_kind or (S.top_in and "in" or "l")) ~= "in" then return base, "idle" end                     -- exclusif avec les loopers : la rangee reste VISIBLE (attenuee), un seul pad allume parmi entrees + loopers
  local sel = VL.sel_in() == k and not S.kb_off
  if hg then return base, (g == hg) and "on" or "idle"
  elseif sg then
    if g == sg then return base, sel and "member_cursor" or "on" end
    return base, sel and "cursor" or "idle"
  end
  return base, sel and "on" or "idle"
end
function VL.popt_long_run(cell)                        -- appui long : le rush libre du pad ; sinon, pad « inN » = BASCULE le mute de l'entree (direct, sans passer par Scenario)
  local o = VL.popt_get(cell)
  if not (o and o.long ~= "") then
    local n = VL.popt_eff(cell, "long"):match("^in(%d+) mute$")
    if n then VL.set_input_mute(tonumber(n), "tog"); return end
  end
  VL.popt_run(VL.popt_eff(cell, "long"))
end
function VL.popt_run(text)                           -- rush libre : meme file que les objets « commande libre » du Dashboard
  if not text or text == "" then return end
  local q = reaper.GetExtState("NowUndo_Scn", "mtx")
  reaper.SetExtState("NowUndo_Scn", "mtx", q .. (text:gsub("[\t\r\n]", " ")) .. "\t" .. string.format("%.3f", reaper.time_precise()) .. "\t\t\n", false)
  log("info", "pad : « %s »", text)
end
function VL.popt_led(cell)                           -- nil = pas de regle ; true / false = etat du looper vise
  local o = VL.popt_get(cell)
  local r = o and VL.LEDR_BY[o.led]
  if not r then return nil end
  local L = S.loopers[ref_looper(VL.targets())]
  return L and r[3](L) and true or false
end
function VL.macro_cell_def(cell)
  return {
    short = fn(function() VL.macro_press(cell) end),
    release = fn(function() VL.macro_release(cell) end),  -- no-op si la macro n'est pas en mode GATE
    instant = true,   -- fire a l'appui (gate = on ; non-gate = declenchement)
    hex = function() local ik = VL.in_rush(cell); if ik then return (VL.in_top_led(ik)) end local lk0 = VL.l_rush(cell); if lk0 then return (VL.l_top_led(lk0)) end local mm = VL.macro_at(cell); return mm and mm.color or 0x222222 end,
    label = function() local mm = VL.macro_at(cell); return mm and LPF.macro_label(mm) or "" end,
    state = function()
      if not VL.macro_at(cell) then return "off" end
      local ik = VL.in_rush(cell); if ik then local _, md = VL.in_top_led(ik); return md end
      local lk = VL.l_rush(cell); if lk then local _, md = VL.l_top_led(lk); return md end   -- 10 dec. : pad « lN » = exactement un pad de la rangee du haut (couleur / etat de groupe, exclusif avec les entrees)
      if (VL.macros.flash[cell] or 0) > now() then return "armed" end
      local mm = VL.macro_at(cell)
      if VL.macros.pend and VL.macros.pend[mm.id] then return "armed" end   -- action(s) en attente du point de synchro : clignote
      do   -- 10 dec. : Action Quantize : l'action de ce pad est en attente sur le looper vise = clignote
        local qk = VL.qa_kind(mm.text)
        if qk then
          local Lq = S.loopers[ref_looper(VL.targets())]
          if Lq and (math.floor((Lq.qa or 0) / qk) % 2) == 1 then return "armed" end
        end
      end
      local lr = VL.popt_led(cell)
      if lr ~= nil then return lr and "on" or "idle" end        -- 9 dec. (soir) : regle d'allumage du pad (etat reel du looper)
      local md = VL.cell_mode(cell)
      if md ~= "g" and not (mm.text or ""):find(",", 1, true) then       -- 9 dec. : pads mside / mlfo (tous modes) : etat lu DIRECTEMENT ici (publie par ce script), sans passer par le Scenario
        local w1, w2 = (mm.text or ""):match("^%s*(%a+)%s*(%S*)")
        if w1 == "mside" or w1 == "mlfo" then
          local st = reaper.GetExtState("nowundo_vl", "mod_state")
          if st == "" then st = reaper.GetExtState("nowundo_vl", "mod_selkind") end   -- le reglage touche n'est pas module : on suit la modulation selectionnee (posee en dernier)
          local on
          if w1 == "mside" then on = st == "side" or (w2 == "" and (reaper.GetExtState("nowundo_vl", "mside_armed") or "") ~= "")
          else on = (st == "lfo" or st == "sh") end
          return on and "on" or "idle"
        end
      end
      if md ~= "g" then                                                  -- 9 dec. : pad « inhib » (toutes modes) : allume = l'inhibe groupe est REELLEMENT actif
        local iv = (mm.text or ""):match("^%s*inhib%s*(%a*)%s*$")
        if iv ~= nil and (iv == "" or iv == "on" or iv == "off") then
          local on = reaper.GetExtState("nowundo_vl", "group_inhibit_ml") == "1"
          if iv == "off" then on = not on end
          return on and "on" or "idle"
        end
      end
      if md == "t" then return (VL.macros.on[mm.id .. "@" .. cell] or VL.macros.on[tostring(mm.id)] or (mm.pseudo and mm.pseudo.flip)) and "on" or "idle" end
      if md == "g" then return (VL.macros.gate_tg and VL.macros.gate_tg[cell]) and "on" or "idle" end   -- gate : allume tant qu'on tient
      local mt = mm.text or ""
      if mt:match("^%s*xgrid%s+%S+%s*$") or (not mt:find(",", 1, true) and (mt:match("^%s*mlfo%f[%A]") or mt:match("^%s*mside%f[%A]"))) then          -- 9 dec. : xgrid <valeur> / mlfo / mside = allume seulement quand c'est vrai (etat publie par le Scenario)
        return (VL.macros.on[mm.id .. "@" .. cell] or VL.macros.on[tostring(mm.id)]) and "on" or "idle"
      end
      return "on"
    end,
    band = function() local md = VL.cell_mode(cell); return (md == "t" or md == "g") and md or nil end }
end
-- V3.27 : page 4 = sous-pages de rushes a..z (id "rp1".."rp26", cases (k-1)*64 + 1..64). Les pages existantes, leurs
-- noms et leur ordre viennent du script Scenario (lignes P de NowUndo_Macros/set) ; seules celles-ci sont proposees.
for k = 1, 26 do
  VL.register_layer({ id = "rp" .. k, name = string.char(96 + k), cell = function(row, col)
    return VL.macro_cell_def((k - 1) * 64 + (row - 1) * 8 + col)
  end })
end
for k = 1, 26 do                                     -- 9 dec. (soir) : long / double presents SEULEMENT si le pad en a (le gate ne doit jamais etre perturbe)
  for key, spec in pairs(LAYER_BY_ID["rp" .. k].cells) do
    local row, col = key:match("^(%d+),(%d+)$")
    local cell = (k - 1) * 64 + (tonumber(row) - 1) * 8 + tonumber(col)
    local st = spec.bind
    local lg = fn(function() VL.popt_long_run(cell) end)
    local db = fn(function() VL.popt_run(VL.popt_eff(cell, "double")) end)
    local ipress = fn(function() local ik = VL.in_rush(cell); if ik then if VL.alt_held and VL.alt_held() then VL.macro_press(cell) else VL.in_rush_press(ik, key) end end end)   -- Alt + clic = retirer, comme tous les pads de rush
    local lpress = fn(function() local lk = VL.l_rush(cell); if lk then if VL.alt_held and VL.alt_held() then VL.macro_press(cell) else VL.l_rush_press(lk, key, cell) end end end)
    spec.bind = setmetatable({}, { __index = function(_, f)
      if f == "short" and VL.in_rush(cell) then return ipress end
      if f == "short" and VL.l_rush(cell) then return lpress end
      if f == "long" or f == "double" then
        if VL.popt_eff(cell, f) ~= "" and VL.cell_mode(cell) ~= "g" then return f == "long" and lg or db end
        return nil
      end
      return st[f]
    end })
  end
end
-- ===========================================================================================================
-- 9 dec. (soir) : PAGE 1 PERSONNALISABLE (pads perso). Un pad de la page 1 (lignes 2 a 8) peut etre REMPLACE par un de tes rushes
-- (« m » : numero) ou par un rush ECRIT (« t » : texte libre, comme les commandes ecrites du Dashboard). Le pad d'usine reste dessous :
-- le retirer le remet, « restaurer » remet toute la page. Stockage : ExtState persistant NowUndo_Macros/p1o, lignes
--   « ligne,col <TAB> m|t <TAB> numero ou texte <TAB> mode n/t/g <TAB> nom <TAB> couleur hex ».
-- Case 2000 + (ligne-1)*8 + col : meme numerotation que les pads de rushes pour le mode, l'allumage (VL.popt_*), long / double.
-- ===========================================================================================================
VL.p1o = { raw = nil, by = {}, defs = {}, fact = {} }
local function p1cell(key) local r, c = key:match("^(%d+),(%d+)$"); return 2000 + (tonumber(r) - 1) * 8 + tonumber(c) end
function VL.p1o_key(cell) local n = cell - 2001; return (n // 8 + 1) .. "," .. (n % 8 + 1) end
function VL.p1o_parse()
  local raw = reaper.GetExtState(MACRO_EXT, "p1o")
  if raw == VL.p1o.raw then return false end
  VL.p1o.raw = raw
  VL.p1o.dirty = true                                -- 10 dec. : « a reappliquer » memorise (un autre appel de parse() ne doit pas le consommer)
  local old = VL.p1o.by
  VL.p1o.by = {}
  for line in raw:gmatch("[^\n]+") do
    local f = {}
    for w in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = w end
    local r, c = (f[1] or ""):match("^(%d+),(%d+)$")
    if r and tonumber(r) >= 2 and tonumber(r) <= 8 and tonumber(c) >= 1 and tonumber(c) <= 8 and (f[2] == "m" or f[2] == "t" or f[2] == "x" or (f[2] == "f" and (f[3] or ""):match("^[2-8],[1-8]$"))) and (f[3] or "") ~= "" then
      local e = { k = f[2], v = f[3], mode = (f[4] == "t" or f[4] == "g") and f[4] or "n", name = f[5] or "", color = f[6] or "" }
      local prev = old[f[1]]
      if prev and prev.v == e.v then e.flip = prev.flip end
      e.pm = (e.k == "t") and { id = -p1cell(f[1]), name = e.name, text = e.v, color = tonumber(e.color, 16) or 0x40C0FF, pseudo = e } or nil
      VL.p1o.by[f[1]] = e
    end
  end
  return true
end
function VL.p1o_entry(cell) VL.p1o_parse(); return VL.p1o.by[VL.p1o_key(cell)] end
function VL.p1o_save()
  local keys = {}
  for k in pairs(VL.p1o.by) do keys[#keys + 1] = k end
  table.sort(keys)
  local lines = {}
  for _, k in ipairs(keys) do
    local e = VL.p1o.by[k]
    lines[#lines + 1] = table.concat({ k, e.k, (tostring(e.v):gsub("[\t\r\n]", " ")), e.mode or "n", (tostring(e.name or ""):gsub("[\t\r\n]", " ")), e.color or "" }, "\t")
  end
  local txt = table.concat(lines, "\n")
  reaper.SetExtState(MACRO_EXT, "p1o", txt, true)
  VL.p1o.raw = nil                                   -- relu (pm / defs reconstruits) au prochain tick
  VL._p1_snap_t = now() + 3                          -- copie de secours de la page 1, 3 s plus tard
end
function VL.p1_pre()                                  -- 10 dec. : etat d'AVANT la modif (une copie par geste, > 2 s d'ecart) -> menu « ANNULER la derniere modif »
  local t = reaper.time_precise()
  if VL._p1_pre_t and t - VL._p1_pre_t < 2 then return end
  VL._p1_pre_t = t
  pcall(function() VL.p1_write("avant_derniere_modif.txt", VL.p1_snapshot_text()) end)
end
function VL.p1o_dropcell(key)                       -- 10 dec. : ton dernier geste gagne : la case cachee de la page « Launchpad 1 » du Scenario sur ce pad est retiree
  local ok, lay = pcall(VL.p1o_lay)
  local lc = ok and lay and lay[key]
  if lc then pcall(VL.macro_unplace, lc) end
end
function VL.p1o_set(key, kind, value, mode, name, color)
  VL.p1_pre()
  VL.p1o_dropcell(key)
  VL.p1o_parse()
  local old = VL.p1o.by[key]
  VL.p1o.by[key] = { k = kind, v = tostring(value), mode = mode or (old and old.mode) or "n", name = name or (old and old.name) or "", color = color or (old and old.color) or "" }
  VL.p1o_save()
end
function VL.p1o_remove(key) VL.p1_pre(); VL.p1o_dropcell(key); VL.p1o_parse(); VL.p1o.by[key] = nil; VL.p1o_save() end
function VL.p1o_clear_all() VL.p1_pre(); VL.p1o.by = {}; VL.p1o_save() end
-- 10 dec. : SAUVEGARDES DE LA PAGE 1 (agencement complet : pads perso, options, rushes de la page « Launchpad 1 ») en fichiers.
-- Auto : une copie 3 s apres chaque modification (Data/NowUndo_Layouts/auto_*.txt, les 40 dernieres) + auto_last.txt ;
-- Nommees : Data/NowUndo_Layouts/page1__<nom>.txt (jamais effacees). Chaque fichier est ecrit AUSSI a cote du script (NowUndo_Layouts/).
function VL.p1_dirs()
  local d = {}
  local rp = (reaper.GetResourcePath and reaper.GetResourcePath()) or ""
  d[#d + 1] = rp .. "/Data/NowUndo_Layouts"
  local sp = (VL.script_dir and VL.script_dir()) or nil
  if not sp then local ok, _, path = pcall(reaper.get_action_context); if ok and type(path) == "string" then sp = path:match("^(.*)[/\\][^/\\]*$") end end
  if sp and sp ~= "" then d[#d + 1] = sp .. "/NowUndo_Layouts" end
  return d
end
function VL.p1_snapshot_text()
  VL.p1o_parse()
  local out = { "NOWUNDO-PAGE1 1" }
  for line in (reaper.GetExtState(MACRO_EXT, "p1o") or ""):gmatch("[^\n]+") do out[#out + 1] = "P1O\t" .. line end
  for line in (reaper.GetExtState(MACRO_EXT, "opt") or ""):gmatch("[^\n]+") do
    local c = tonumber(line:match("^(%d+)\t"))
    if c and c > 2000 then out[#out + 1] = "OPT\t" .. line end
  end
  local lay = VL.p1o_lay()
  local mm = {}
  for key, cell in pairs(lay) do
    local id = VL.macros.layout[cell]
    local m = id and VL.macros.by_id[id]
    local r, c = key:match("^(%d+),(%d+)$")
    out[#out + 1] = "LAY\t" .. r .. "\t" .. c .. "\t" .. tostring(id) .. "\t" .. tostring((VL.macros.lmode or {})[cell] or "n") .. "\t" .. (m and ((m.name or "") .. " = " .. (m.text or "")):gsub("[\t\r\n]", " ") or "")
  end
  table.sort(out)
  return table.concat(out, "\n") .. "\n"
end
function VL.p1_write(fname, text)
  local ok = 0
  for _, dir in ipairs(VL.p1_dirs()) do
    pcall(reaper.RecursiveCreateDirectory, dir, 0)
    local f = io.open(dir .. "/" .. fname, "wb")
    if f then f:write(text); f:close(); ok = ok + 1 end
  end
  return ok
end
function VL.p1_snap_auto()
  local txt = VL.p1_snapshot_text()
  if txt == VL._p1_last_txt then return end
  VL._p1_last_txt = txt
  local nb = (txt:gsub("[^\n]", "")):len()
  if nb <= 1 then return end                        -- page d'usine (rien de perso) : pas de copie vide qui remplacerait les bonnes
  VL.p1_write("auto_last.txt", txt)
  VL.p1_write("auto_" .. os.date("%Y%m%d_%H%M%S") .. ".txt", txt)
  pcall(function()                                  -- ne garde que les 40 dernieres copies auto
    local dir = VL.p1_dirs()[1]
    local list, i = {}, 0
    while i < 2000 do local fn = reaper.EnumerateFiles(dir, i); if type(fn) ~= "string" then break end; i = i + 1; if fn:match("^auto_%d+_%d+%.txt$") then list[#list + 1] = fn end end
    table.sort(list)
    for k = 1, #list - 40 do for _, d in ipairs(VL.p1_dirs()) do os.remove(d .. "/" .. list[k]) end end
  end)
end
function VL.p1_save_named(name)
  name = (name or ""):gsub("[^%w%-_ ]", "_"):gsub("^%s+", ""):gsub("%s+$", "")
  if name == "" then return false end
  name = name .. " " .. os.date("%d-%m %Hh%Mm%S")      -- 10 dec. : l'heure est ajoutee : une sauvegarde nommee n'en ecrase jamais une autre
  local n = VL.p1_write("page1__" .. name .. ".txt", VL.p1_snapshot_text())
  VL.p1o_swaplog("SAUVEGARDE NOMMEE page 1 : " .. name .. " (" .. n .. " dossier(s))", "-", "-")
  return n > 0, n
end
function VL.p1_list_saves()
  local res, seen = {}, {}
  for _, dir in ipairs(VL.p1_dirs()) do
    local i = 0
    while i < 3000 do
      local fn = reaper.EnumerateFiles(dir, i)
      if type(fn) ~= "string" then break end
      i = i + 1
      if (fn:match("^page1__.+%.txt$") or fn:match("^auto_%d+_%d+%.txt$") or fn == "auto_last.txt") and not seen[fn] then seen[fn] = true; res[#res + 1] = { fn = fn, dir = dir } end
    end
  end
  table.sort(res, function(a, b)
    local an, bn = a.fn:match("^page1__"), b.fn:match("^page1__")
    if (an ~= nil) ~= (bn ~= nil) then return an ~= nil end
    return a.fn > b.fn
  end)
  return res
end
function VL.p1_restore(fn, dir)
  local f = io.open(dir .. "/" .. fn, "rb"); if not f then return false end
  local data = f:read("*a"); f:close()
  if not data:match("^NOWUNDO%-PAGE1") then return false end
  VL.p1_write("avant_restauration.txt", VL.p1_snapshot_text())        -- filet : l'etat actuel est garde
  local p1o, opt, lay = {}, {}, {}
  for line in data:gmatch("[^\n]+") do
    local k, rest = line:match("^(%u[%u%d]*)\t(.*)$")
    if k == "P1O" then p1o[#p1o + 1] = rest elseif k == "OPT" then opt[#opt + 1] = rest elseif k == "LAY" then lay[#lay + 1] = rest end
  end
  pcall(function() local l0 = VL.p1o_lay(); for _, cell in pairs(l0) do pcall(VL.macro_unplace, cell) end end)
  reaper.SetExtState(MACRO_EXT, "p1o", table.concat(p1o, "\n"), true)
  VL.p1o.raw = nil
  VL.popt_get(0)
  local keep = {}
  for line in (reaper.GetExtState(MACRO_EXT, "opt") or ""):gmatch("[^\n]+") do local c = tonumber(line:match("^(%d+)\t")); if not (c and c > 2000) then keep[#keep + 1] = line end end
  for _, l in ipairs(opt) do keep[#keep + 1] = l end
  reaper.SetExtState(MACRO_EXT, "opt", table.concat(keep, "\n"), true)
  VL.popt.raw = nil
  local pk = VL.p1o_pageidx()
  if pk and #lay > 0 then
    VL.macros_layout_edit(function(lay2, lm)
      for _, l in ipairs(lay) do
        local r, c, id, md = l:match("^(%d+)\t(%d+)\t(%d+)\t(%a)")
        if r then local cell = (pk - 1) * 64 + (tonumber(r) - 1) * 8 + tonumber(c); lay2[cell] = tonumber(id); lm[cell] = md end
      end
    end)
  end
  VL.p1o.dirty = true
  VL.p1o_parse(); VL.p1o_apply()
  VL.p1o_swaplog("RESTAURATION page 1 depuis " .. fn, "-", "-")
  return true
end
function VL.p1o_reset_all()                          -- 10 dec. : remise a zero complete de la page 1 (perso + page « Launchpad 1 » du Scenario + options des pads)
  pcall(function()
    VL.p1o_parse()
    local lay = VL.p1o_lay()
    for _, cell in pairs(lay) do pcall(VL.macro_unplace, cell) end
  end)
  VL.p1o.by = {}; VL.p1o_save()
  pcall(function() for r = 2, 8 do for c = 1, 8 do
    local pc = 2000 + (r - 1) * 8 + c
    for _, f in ipairs({ "led", "long", "double" }) do VL.popt_set(pc, f, "") end
  end end end)
  VL.p1o.dirty = true
  VL.p1o_apply()
  VL.p1o_swaplog("REMISE A ZERO de la page 1", "-", "-")
end
-- pose / retire les binds : le pad d'usine est garde dans VL.p1o.fact et remis quand le pad perso disparait
VL.P1PAGE = "Launchpad 1"                            -- page du Scenario qui pilote la page 1 du Launchpad (cases lignes 2-8 : glisser un rush = pad)
function VL.drop_poll(pad_at, CELL, OX, OY)
    local dq = reaper.GetExtState("NowUndo_Macros", "drop")
    if dq ~= "" then
      reaper.SetExtState("NowUndo_Macros", "drop", "", false)
      local ids_s, X, Y, ts = dq:match("^([%d,]+)\t(-?%d+)\t(-?%d+)\t([%d%.]+)")
      if ids_s and reaper.time_precise() - tonumber(ts) < 3 then
        local ox, oy = gfx.clienttoscreen(0, 0)
        local _, oy2 = gfx.clienttoscreen(0, gfx.h)
        local cx = tonumber(X) - ox
        local cy = (oy2 < oy) and (oy - tonumber(Y)) or (tonumber(Y) - oy)       -- Mac : axe Y des coordonnees ecran inverse
        if cx >= 0 and cy >= 0 and cx <= gfx.w and cy <= gfx.h then              -- le curseur est bien sur cette fenetre
          local ids = {}
          for n in ids_s:gmatch("%d+") do ids[#ids + 1] = tonumber(n) end
          local r, c = pad_at(cx, cy, CELL, OX, OY)
          local cell
          local moff = VL.p4_moff()
          do                                                                        -- diagnostic du depot (fichier, jamais de message en jeu)
            local f = io.open(reaper.GetResourcePath() .. "/Dripsody_drop_diag.txt", "w")
            if f then
              f:write(string.format("build %s\npage LP %s\nrush(s) %s\nligne %s col %s\npage Scenario 'Launchpad 1' = %s\npages du Scenario : %s\n",
                tostring(VL.BUILD), tostring(S.page), ids_s, tostring(r), tostring(c), tostring(VL.p1o_pageidx()), table.concat((VL.macros and VL.macros.pages) or {}, " | ")))
              f:close()
            end
          end
          if S.page == 1 then                                                       -- 9 dec. : page 1 = page « Launchpad 1 » du Scenario
            local kp = VL.p1o_pageidx() or VL.p1_page_create()
            if kp and r and r >= 2 and c and c <= 8 then cell = (kp - 1) * 64 + (r - 1) * 8 + c
            elseif not kp then log("warn", "rush non pose : relance NowUndo_Scenario (page « Launchpad 1 » absente)")
            else log("warn", "rush non pose : relache-le sur un pad des lignes 2 a 8") end
          elseif S.page == 4 and moff and r and r >= 1 and c <= 8 then cell = moff + (r - 1) * 8 + c
          else                                                                      -- pas sur une case : a la suite,
            local p0 = (S.page == 4 and moff) or 0                                  -- dans la sous-page affichee (sinon a)
            cell = p0 + 1
            while cell <= p0 + 64 and VL.macros.layout[cell] do cell = cell + 1 end
            if cell > p0 + 64 then cell = nil; log("warn", "rush non pose : sous-page pleine (64 pads)") end
          end
          -- V3.27 : 26 sous-pages de 64 (avant : limite 64 = seule la sous-page a acceptait un depot)
          if cell and cell <= 26 * 64 and #ids > 0 then VL.macro_drop(ids, cell) end
        end
      end
    end
end
function VL.p1_page_create()                         -- cree la page « Launchpad 1 » dans le jeu de rushes (ligne P) si le Scenario ne l'a pas fait
  local pg = VL.macros and VL.macros.pages or {}
  local n = #pg
  if n >= 26 then return nil end
  local txt = reaper.GetExtState(MACRO_EXT, "set") or ""
  if txt ~= "" and txt:sub(-1) ~= "\n" then txt = txt .. "\n" end
  reaper.SetExtState(MACRO_EXT, "set", txt .. "P\t" .. (n + 1) .. "\t" .. VL.P1PAGE, true)
  reaper.SetExtState(MACRO_EXT, "rev", string.format("%.4f", reaper.time_precise()), false)
  local np = {}; for k = 1, n do np[k] = pg[k] end; np[n + 1] = VL.P1PAGE
  VL.macros.pages = np
  log("info", "page « %s » creee (page %d du Scenario)", VL.P1PAGE, n + 1)
  return n + 1
end
function VL.p1o_pageidx()                           -- numero de la page « Launchpad 1 » dans le Scenario (nil si elle n'existe pas)
  local pg = VL.macros and VL.macros.pages or {}
  for k = 1, #pg do
    if (pg[k] or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower() == VL.P1PAGE:lower() then return k end
  end
  return nil
end
function VL.p1o_lay()                                -- cle "ligne,col" -> case de la disposition des rushes (page « Launchpad 1 » du Scenario)
  local lay = {}
  local pg = VL.macros and VL.macros.pages or {}
  for k = 1, #pg do
    if (pg[k] or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower() == VL.P1PAGE:lower() then
      for r = 2, 8 do for c = 1, 8 do
        local cell = (k - 1) * 64 + (r - 1) * 8 + c
        local id = VL.macros.layout[cell]
        if id and VL.macros.by_id[id] then lay[r .. "," .. c] = cell end
      end end
      break
    end
  end
  return lay
end
-- 9 dec. : UNE SEULE FACON de manipuler les pads de la page 1 : un pad pilote par la page « Launchpad 1 » du Scenario est d'abord
-- converti en pad perso (meme rush, meme mode, memes reglages allumage / long / double) et retire de cette page ; ensuite echange / remplacement /
-- suppression marchent pareil pour TOUS les pads (rush, rush ecrit, d'usine, vide).
function VL.p1o_unlay(key)
  VL.p1o_parse()
  VL.p1o.lay = VL.p1o_lay()
  local lc = VL.p1o.lay[key]
  if not lc then return false end
  local m = VL.macro_at(lc)
  if not m then return false end
  local md = VL.cell_mode(lc) or "n"
  local po = VL.popt_get(lc) or { led = "", long = "", double = "" }
  local led, lg, db = po.led or "", po.long or "", po.double or ""
  local pc = p1cell(key)
  VL.macro_unplace(lc)
  for _, f in ipairs({ { "led", "" }, { "long", "" }, { "double", "" } }) do VL.popt_set(lc, f[1], f[2]) end
  VL.p1o_set(key, "m", m.id, md, "", "")
  VL.popt_set(pc, "led", led); VL.popt_set(pc, "long", lg); VL.popt_set(pc, "double", db)
  VL.p1o.lay = VL.p1o_lay()
  VL.p1o_apply()
  return true
end
function VL.p1o_gateable(b)                          -- pad d'usine simple (une action) : pas les pads a gestes propres (Auto, Replace, sends, FX)
  local sh = b and b.short
  return type(sh) == "table" and not (sh.auto_pad or sh.rep_pad or sh.aux_slot or sh.fx_mirror_slot)
end
function VL.p1o_install(key, cell, d)                -- pose le pad de rush : meme fonctionnement que la page 4 (mode, allumage, long / double)
  local sh = fn(function() VL.macro_press(cell) end, function() return d.state() end)
  local lg = fn(function() VL.popt_long_run(cell) end)
  local db = fn(function() VL.popt_run(VL.popt_eff(cell, "double")) end)
  local ipress = fn(function() local ik = VL.in_rush(cell); if ik then if VL.alt_held and VL.alt_held() then VL.macro_press(cell) else VL.in_rush_press(ik, key) end end end, function() return d.state() end)   -- Alt + clic = retirer, comme tous les pads de rush
  local lpress = fn(function() local lk = VL.l_rush(cell); if lk then if VL.alt_held and VL.alt_held() then VL.macro_press(cell) else VL.l_rush_press(lk, key, cell) end end end, function() return d.state() end)
  BIND[1][key] = setmetatable({}, { __index = function(_, f)
    if f == "short" then return (VL.in_rush(cell) and ipress) or (VL.l_rush(cell) and lpress) or sh elseif f == "release" then return d.release elseif f == "instant" then return true end
    if f == "long" or f == "double" then
      if VL.popt_eff(cell, f) ~= "" and VL.cell_mode(cell) ~= "g" then return f == "long" and lg or db end
    end
    return nil
  end })
end
-- pose / retire les binds : le pad d'usine est garde dans VL.p1o.fact et remis quand le pad perso disparait
function VL.p1o_err(key, err)                       -- un pad qui plante n'empeche plus les autres (erreur notee dans Dripsody_swap_diag.txt, une fois par message)
  VL.p1o._errs = VL.p1o._errs or {}
  local m = key .. tostring(err)
  if not VL.p1o._errs[m] then VL.p1o._errs[m] = true; VL.p1o_swaplog("ERREUR pad " .. key .. " : " .. tostring(err), key, key) end
end
function VL.p1o_apply()
  VL.p1o_parse(); VL.p1o.dirty = false
  VL.p1o.lay = VL.p1o_lay()
  for key, fb in pairs(VL.p1o.fact) do
    if not VL.p1o.by[key] and not VL.p1o.lay[key] then BIND[1][key] = fb or nil; VL.p1o.fact[key] = nil; VL.p1o.defs[key] = nil end
  end
  if not VL.p1o.orig then                            -- photo des pads d'usine (avant tout remplacement) : sert aux pads « d'usine deplaces »
    VL.p1o.orig = { bind = {}, rgb = {} }
    for r = 2, 8 do for c = 1, 8 do local k = r .. "," .. c; VL.p1o.orig.bind[k] = BIND[1][k]; VL.p1o.orig.rgb[k] = PAD_RGB[1][k] end end
  end
  for key, cell in pairs(VL.p1o.lay) do              -- la page « Launchpad 1 » du Scenario gagne sur les reglages du clic droit
    local okk, err = pcall(function()
      if VL.p1o.fact[key] == nil then VL.p1o.fact[key] = BIND[1][key] or false end
      local d = VL.macro_cell_def(cell)
      VL.p1o.defs[key] = d
      VL.p1o_install(key, cell, d)
    end)
    if not okk then VL.p1o_err(key, err) end
  end
  for key, e in pairs(VL.p1o.by) do
    local okk, err = pcall(function()
    if not VL.p1o.lay[key] then
      local cell = p1cell(key)
      if VL.p1o.fact[key] == nil then VL.p1o.fact[key] = BIND[1][key] or false end
      if e.k == "x" then BIND[1][key] = nil; VL.p1o.defs[key] = nil
      elseif e.k == "f" then                         -- pad d'usine pose ailleurs : meme bind (Auto, Replace, sends aux, Reverse...), meme couleur, meme nom
        local o = e.v
        local orow, ocol = o:match("^(%d+),(%d+)$"); orow, ocol = tonumber(orow), tonumber(ocol)
        VL.p1o.defs[key] = { hex = function() if orow == 2 then return VL.tw_row_hex(ocol) end return VL.p1o.orig.rgb[o] or COL.default end,   -- pads TW : couleur propre a leur colonne d'origine
          label = function() VL._p1raw = true; local ok, l = pcall(VL.pad_label, 1, orow, ocol); VL._p1raw = false; return ok and l or nil end }
        local ob = VL.p1o.orig.bind[o]
        BIND[1][key] = ob
        if e.mode == "g" and VL.p1o_gateable(ob) then            -- GATE sur un pad d'usine : l'action part a l'appui ET au relachement (bascule on puis off)
          VL.p1o.defs[key].band = function() return "g" end
          BIND[1][key] = setmetatable({}, { __index = function(_, f)
            if f == "release" then return ob.short elseif f == "instant" then return true elseif f == "long" or f == "double" then return nil end
            return ob[f]
          end })
        end
      else
        local d = VL.macro_cell_def(cell)
        VL.p1o.defs[key] = d
        VL.p1o_install(key, cell, d)
      end
    end
    end)
    if not okk then VL.p1o_err(key, err) end
  end
end
function VL.p1o_tick()
  local chg = VL.p1o_parse()
  if chg or VL.p1o.dirty or VL.p1o.rev ~= VL.macros.rev then VL.p1o.rev = VL.macros.rev; VL.p1o.dirty = false; VL.p1o_apply() end
  if VL._p1_snap_t and now() >= VL._p1_snap_t then VL._p1_snap_t = nil; pcall(VL.p1_snap_auto) end
  local sc = VL._swapchk
  if sc and now() >= sc.t then                       -- 1 s apres un deplacement : ce qui est REELLEMENT affiche / branche sur les 2 pads
    VL._swapchk = nil
    pcall(function()
      local function st(k) local r, c = k:match("^(%d+),(%d+)$"); r, c = tonumber(r), tonumber(c)
        local okl, lab = pcall(VL.pad_label, 1, r, c)
        local okh, hx = pcall(function() local d = VL.p1o.defs[k]; return d and d.hex and d.hex() end)
        return k .. " : etiquette=" .. tostring(okl and lab or "?") .. " bind=" .. tostring(BIND[1][k] ~= nil) .. " def=" .. tostring(VL.p1o.defs[k] ~= nil) .. " couleur=" .. tostring(okh and hx or "-") end
      VL.p1o_swaplog("1s apres : " .. st(sc.k1) .. " | " .. st(sc.k2), sc.k1, sc.k2)
    end)
  end
end
function VL.bind1(key) return BIND[1][key] end                -- (bancs)
function VL.p1o_hold_mode(key)                      -- vrai si le pad a change de mode (Replace / sends aux gardent leur propre bascule, plus bas)
  local r = tonumber(key:match("^(%d+),")); local c = tonumber(key:match(",(%d+)$"))
  if not r or r < 2 or r > 8 or c > 8 then return false end
  VL.p1o_apply()
  local lc = VL.p1o.lay[key]
  if lc then VL.set_cell_mode(lc, VL.cell_mode(lc) == "g" and "t" or "g"); return true end
  local e = VL.p1o.by[key]
  if e and (e.k == "m" or e.k == "t") then VL.p1o_set(key, e.k, e.v, e.mode == "g" and "t" or "g"); return true end
  local origin = e and e.k == "f" and e.v or (not e) and key or nil
  local ob = origin and VL.p1o.orig and VL.p1o.orig.bind[origin]
  if ob and VL.p1o_gateable(ob) then
    if e and e.mode == "g" then VL.p1o_set(key, "f", origin, "n"); if origin == key then VL.p1o_remove(key) end
    else VL.p1o_set(key, "f", origin, "g") end
    return true
  end
  return false
end
function VL.p1o_def(row, col) return VL.p1o.defs[row .. "," .. col] end
function VL.p1o_has(row, col) return VL.p1o.by[row .. "," .. col] ~= nil end
function VL.p1o_eff(key) VL.p1o_parse(); return VL.p1o.by[key] or { k = "f", v = key, mode = "n", name = "", color = "" } end
function VL.p1o_swaplog(tag, k1, k2)                 -- journal des deplacements (diagnostic : Dripsody_swap_diag.txt, 200 lignes max)
  pcall(function()
    local function d(k) local e = VL.p1o.by[k]; local l = VL.p1o.lay and VL.p1o.lay[k]; return k .. "=" .. (e and (e.k .. ":" .. tostring(e.v) .. "/" .. tostring(e.mode) .. ((e.k == "m" and not VL.macros.by_id[tonumber(e.v)]) and " [RUSH ABSENT DU SCENARIO]" or "")) or "-") .. (l and ("(page Scenario " .. l .. ")") or "") end
    local p = reaper.GetResourcePath() .. "/Dripsody_swap_diag.txt"
    local f = io.open(p, "r"); local t = f and f:read("*a") or ""; if f then f:close() end
    local lines = {}; for ln in t:gmatch("[^\n]+") do lines[#lines + 1] = ln end
    lines[#lines + 1] = os.date("%H:%M:%S") .. " " .. tag .. " " .. d(k1) .. " <-> " .. d(k2)
    while #lines > 200 do table.remove(lines, 1) end
    f = io.open(p, "w"); if f then f:write(table.concat(lines, "\n") .. "\n"); f:close() end
  end)
end
function VL.p1o_swap(k1, k2)                        -- echange le contenu de 2 cases (pad, mode, allumage, appui long / double)
  if k1 == k2 then return end
  VL.p1o_parse(); VL.p1o.lay = VL.p1o_lay(); VL.p1o_swaplog("avant", k1, k2)
  VL.p1o_unlay(k1); VL.p1o_unlay(k2)
  local a, b = VL.p1o_eff(k1), VL.p1o_eff(k2)
  local c1, c2 = p1cell(k1), p1cell(k2)
  local o1, o2 = VL.popt_get(c1) or { led = "", long = "", double = "" }, VL.popt_get(c2) or { led = "", long = "", double = "" }
  local l1, g1, d1, l2, g2, d2 = o1.led, o1.long, o1.double, o2.led, o2.long, o2.double
  local function put(k, e) if e.k == "f" and e.v == k and (e.mode or "n") == "n" then VL.p1o.by[k] = nil else VL.p1o.by[k] = { k = e.k, v = e.v, mode = e.mode or "n", name = e.name or "", color = e.color or "" } end end
  put(k1, b); put(k2, a)
  VL.p1o_save()
  VL.p1o_swaplog("apres", k1, k2)
  VL._swapchk = { t = now() + 1, k1 = k1, k2 = k2 }
  for _, f in ipairs({ { "led", l2, l1 }, { "long", g2, g1 }, { "double", d2, d1 } }) do VL.popt_set(c1, f[1], f[2] or ""); VL.popt_set(c2, f[1], f[3] or "") end
end
function VL.menu_run(items)                          -- items : { text =, fn = } | { text =, sub = { ... } } | { sep = true } ; renvoie rien, lance fn
  local parts, acts = {}, {}
  local function add(list)
    for _, it in ipairs(list) do
      if it.sep then parts[#parts + 1] = ""
      elseif it.sub then
        parts[#parts + 1] = ">" .. it.text
        local last = it.sub[#it.sub]
        if last and last.sub then it.sub[#it.sub + 1] = { text = "(retour)", fn = function() end } end   -- un sous-menu dans un sous-menu : il faut un vrai dernier item pour fermer chaque niveau
        add(it.sub)
        parts[#parts] = "<" .. parts[#parts]
      else
        parts[#parts + 1] = (it.check and "!" or "") .. it.text
        acts[#acts + 1] = it.fn
      end
    end
  end
  add(items)
  local ch = gfx.showmenu(table.concat(parts, "|"))
  if VL._menu_diag then VL.p1o_swaplog("menu page 1 : choix=" .. tostring(ch) .. " sur " .. #acts .. " actions", "-", "-") end
  if ch >= 1 and acts[ch] then acts[ch]() end
end
function VL.p1o_menu(row, col)
  local key = row .. "," .. col
  VL.p1o_parse()
  VL.p1o_unlay(key)                                  -- meme menu pour tous les pads (un pad de la page « Launchpad 1 » du Scenario devient un pad perso)
  local e = VL.p1o.by[key]
  local cell = p1cell(key)
  local items = {}
  local ids = {}
  for id in pairs(VL.macros.by_id or {}) do ids[#ids + 1] = id end
  table.sort(ids)
  local rl = {}
  local flat = {}
  for k = 1, #ids do
    local id = ids[k]
    flat[#flat + 1] = { text = (LPF.macro_label(VL.macros.by_id[id]):gsub("[|!<>#&]", " ")), fn = function() VL.p1o_set(key, "m", id) end }
  end
  if #flat <= 30 then rl = flat
  else                                               -- beaucoup de rushes : groupes de 30 (aucun rush n'est cache)
    for g0 = 1, #flat, 30 do
      local sub = {}
      for k = g0, math.min(#flat, g0 + 29) do sub[#sub + 1] = flat[k] end
      rl[#rl + 1] = { text = g0 .. " - " .. math.min(#flat, g0 + 29), sub = sub }
    end
  end
  if #rl == 0 then rl[1] = { text = "(aucun rush : lance NowUndo_Scenario)", fn = function() end } end
  VL.p1o_apply()
  do                                                 -- pad d'usine : Normal / Gate (comme la page 4)
    local origin = (e and e.k == "f") and e.v or ((not e) and key or nil)
    local ob = origin and VL.p1o.orig and VL.p1o.orig.bind[origin]
    if ob and VL.p1o_gateable(ob) then
      local md = e and e.mode or "n"
      items[#items + 1] = { text = "Normal (un appui = l'action)", check = md ~= "g", fn = function() VL.p1o_set(key, "f", origin, "n"); if origin == key then VL.p1o_remove(key) end end }
      items[#items + 1] = { text = "Gate (actif tant que le pad est tenu)", check = md == "g", fn = function() VL.p1o_set(key, "f", origin, "g") end }
      items[#items + 1] = { sep = true }
    end
  end
  items[#items + 1] = { text = "Remplacer par un de tes rushes", sub = rl }
  local fl = {}                                      -- pads d'usine (Auto, Replace, sends aux, Reverse...) : posables n'importe ou, comportement intact
  VL.p1o_apply()
  for r = 2, 8 do
    local sub = {}
    for c = 1, 8 do
      local k = r .. "," .. c
      if VL.p1o.orig and VL.p1o.orig.bind[k] then
        VL._p1raw = true; local ok, l = pcall(VL.pad_label, 1, r, c); VL._p1raw = false
        sub[#sub + 1] = { text = (((ok and l) or k):gsub("[|!<>#&]", " ")), fn = function() VL.p1o_swaplog("choix pad d'usine " .. k .. " pour la case", key, k); VL.p1o_set(key, "f", k) end }
      end
    end
    if #sub > 0 then fl[#fl + 1] = { text = "Ligne " .. r .. " d'usine", sub = sub } end
  end
  items[#items + 1] = { text = "Mettre un pad d'usine ici", sub = fl }
  items[#items + 1] = { text = e and e.k == "t" and "Modifier le rush ecrit / nom / couleur..." or "Remplacer par un rush ecrit...", fn = function()
    local ok, v = reaper.GetUserInputs("Pad perso (page 1)", 3, "Nom,Rush (ex. l2 rec, l3 rev),Couleur hex (ex. FF8040),extrawidth=260",
      ((e and e.k == "t") and e.name or "") .. "," .. ((e and e.k == "t") and e.v or "") .. "," .. ((e and e.color) or ""))
    if not ok then return end
    local nm, tx, co = v:match("^([^,]*),(.*),([^,]*)$")
    if not nm then return end
    tx = (tx or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if tx == "" then return end
    VL.p1o_set(key, "t", tx, nil, (nm:gsub("^%s+", ""):gsub("%s+$", "")), (co:gsub("^%s+", ""):gsub("%s+$", "")))
  end }
  if e and (e.k == "f" or e.k == "x") then
    items[#items + 1] = { sep = true }
    items[#items + 1] = { text = "Retirer : revenir au pad d'usine de cette case", fn = function() VL.p1o_remove(key) end }
  elseif e and e.k ~= "x" then
    local md = e.mode
    items[#items + 1] = { sep = true }
    items[#items + 1] = { text = "Normal", check = md == "n", fn = function() VL.p1o_set(key, e.k, e.v, "n") end }
    items[#items + 1] = { text = "Toggle", check = md == "t", fn = function() VL.p1o_set(key, e.k, e.v, "t") end }
    items[#items + 1] = { text = "Gate", check = md == "g", fn = function() VL.p1o_set(key, e.k, e.v, "g") end }
    local po = VL.popt_get(cell) or { led = "", long = "", double = "" }
    local lm = { { text = "Aucune regle", check = po.led == "", fn = function() VL.popt_set(cell, "led", "") end } }
    for _, r in ipairs(VL.LEDR) do lm[#lm + 1] = { text = r[2], check = po.led == r[1], fn = function() VL.popt_set(cell, "led", r[1]) end } end
    items[#items + 1] = { text = "Allumage (LED)", sub = lm }
    for _, f in ipairs({ "long", "double" }) do
      items[#items + 1] = { text = ((f == "long") and "Appui long (1 s)" or "Double appui") .. (po[f] ~= "" and (" : " .. po[f]) or "") .. "...", fn = function()
        local ok, v = reaper.GetUserInputs((f == "long") and "Appui long (1 s)" or "Double appui", 1, "Rush (vide = rien) :,extrawidth=320", po[f] or "")
        if ok then VL.popt_set(cell, f, (v:gsub("^%s+", ""):gsub("%s+$", ""))) end
      end }
    end
    items[#items + 1] = { sep = true }
    items[#items + 1] = { text = "Retirer : revenir au pad d'usine", fn = function() VL.p1o_remove(key) end }
  end
  items[#items + 1] = { sep = true }
  if not (e and e.k == "x") then items[#items + 1] = { text = "Vider ce pad (case vide)", fn = function() VL.p1o_set(key, "x", "-") end } end
  items[#items + 1] = { text = "VIDER les 16 pads PRESETS (ROUTING 1-8 / GROUPE 1-8)", fn = function()   -- 10 dec. : un seul geste, annulable
    VL.p1_pre()
    for r = 2, 3 do for c = 1, 8 do
      local k = r .. "," .. c
      VL.p1o_unlay(k)
      VL.p1o_set(k, "x", "-")
    end end
    VL.p1o_apply()
  end }
  items[#items + 1] = { text = "Convertir les 16 pads PRESETS en rushes basiques (R(n) / G(n))", fn = function()
    for r = 2, 3 do for c = 1, 8 do
      local k = r .. "," .. c
      VL.p1o_unlay(k)
      VL.p1o_set(k, "t", (r == 2 and "R(" or "G(") .. c .. ")", "n", (r == 2 and "ROUTING " or "GROUPE ") .. c, "")
    end end
    VL.p1o_apply()
  end }
  local sw = {}
  for r = 2, 8 do
    local sub = {}
    for c = 1, 8 do
      local k = r .. "," .. c
      if k ~= key then
        local ee = VL.p1o_eff(k)
        local nm = (ee.k == "x") and "(vide)" or ee.name ~= "" and ee.name or (ee.k == "m" and ("rush " .. ee.v)) or ee.k == "t" and ee.v or nil
        if not nm then VL._p1raw = true; local ok, l = pcall(VL.pad_label, 1, tonumber(ee.v:match("^(%d+)")), tonumber(ee.v:match(",(%d+)"))); VL._p1raw = false; nm = ok and l or k end
        sub[#sub + 1] = { text = (c .. " : " .. tostring(nm):gsub("[|!<>#&]", " ")), fn = function() VL.p1o_swap(key, k) end }
      end
    end
    sw[#sw + 1] = { text = "Ligne " .. r, sub = sub }
  end
  items[#items + 1] = { text = "Echanger avec la case...", sub = sw }
  items[#items + 1] = { sep = true }
  items[#items + 1] = { text = "ANNULER la derniere modification de la page 1", fn = function()
    local d = VL.p1_dirs()[1]
    if not (d and VL.p1_restore("avant_derniere_modif.txt", d)) then reaper.MB("Rien a annuler (pas de copie d'avant).", "Dripsody", 0) end
  end }
  items[#items + 1] = { text = "SAUVEGARDER cette page 1 sous un nom...", fn = function()
    local ok, v = reaper.GetUserInputs("Sauvegarder la page 1", 1, "Nom,extrawidth=240", "Ma page 1 " .. os.date("%d-%m"))
    if not ok then return end
    local okk, n = VL.p1_save_named(v)
    reaper.MB(okk and ("Sauvegardee dans " .. n .. " dossier(s) :\n" .. table.concat(VL.p1_dirs(), "\n")) or "ECHEC de la sauvegarde (nom vide ou dossier non inscriptible)", "Dripsody", 0)
  end }
  local sv = {}
  for _, it in ipairs(VL.p1_list_saves()) do
    local label = it.fn:gsub("^page1__", "NOM : "):gsub("%.txt$", ""):gsub("^auto_last$", "derniere copie auto"):gsub("^auto_(%d%d%d%d)(%d%d)(%d%d)_(%d%d)(%d%d)(%d%d)$", "auto %3/%2 %4h%5m%6")
    sv[#sv + 1] = { text = (label:gsub("[|!<>#&]", " ")), fn = function()
      if reaper.MB("Remettre la page 1 depuis cette sauvegarde ?\n(l'etat actuel est garde dans avant_restauration.txt)", "Dripsody", 4) == 6 then VL.p1_restore(it.fn, it.dir) end
    end }
    if #sv >= 40 then break end
  end
  if #sv == 0 then sv[1] = { text = "(aucune sauvegarde)", fn = function() end } end
  items[#items + 1] = { text = "RECHARGER une sauvegarde de la page 1", sub = sv }
  items[#items + 1] = { text = "REMETTRE A ZERO la page 1 (page d'usine)", fn = function()
    if reaper.MB("Remettre TOUTE la page 1 comme a l'origine ?\n(pads perso, copies, cases vides et rushes poses par la page \"Launchpad 1\" du Scenario sont retires ; tes rushes restent dans le Scenario)", "Dripsody", 4) ~= 6 then return end
    VL.p1o_reset_all()
  end }
  VL._menu_diag = true
  local okm, em = pcall(VL.menu_run, items)
  VL._menu_diag = false
  if not okm then error(em, 0) end
end
function VL.p4_moff()                       -- 1re case de la sous-page courante - 1 (nil si la couche n'est pas une page de rushes)
  local k = tonumber((S.p4_layer or ""):match("^rp(%d+)$"))
  return k and (k - 1) * 64 or nil
end

-- Couche LOOP : vrais In / Out (le lien In/Width de l'interface du looper n'est pas utilise),
-- quantise in/out, full loop, et selecteur de pas (% de la boucle ; si quantisee : une division par appui)
-- Couche RUSHES 2 (remplace l'ancienne couche Loop, V3.25) : cases 65..128 de la disposition des rushes, meme fonctionnement
-- (V3.27 : couche retiree, la page 4 n'a plus que des pages de rushes)

-- Dispatch (appui court / long)
local function dispatch(b)
  if not b then return end
  if b.kind == "action" then VL.trigger(b.action, b.args, b.targets) else b.fn() end
end

local down = {}
function VL.down_of(key) return down[key] end
local last_rel = {}      -- dernier relachement court par pad (detection du double clic)

-- Maintien virtuel (bouton HOLD de la fenetre) ou clavier (Ctrl) : meme effet tant qu'ils sont actifs.
-- Par defaut ils editent le groupe ACTIF ; un tap sur un pad GROUP n (meme vide) choisit le groupe edite (edit_group).
local vhold, ctrl_hold, edit_group = false, false, nil
function LPF.check_edit_end() if not (vhold or ctrl_hold) then edit_group = nil; VL._ctrl_sess = nil end end   -- fin du maintien = fin de l'edition (et du geste Ctrl)
function VL.set_virtual_hold(on) vhold = on and true or false; LPF.check_edit_end() end
function VL.set_ctrl_hold(on) ctrl_hold = on and true or false; LPF.check_edit_end() end
function VL.ctrl_held() return ctrl_hold end
VL.alt_down = false
function VL.alt_held() return VL.alt_down end        -- Alt maintenu (souris de la fenetre) : retire un pad de rush
-- Tap sur GROUP n : avec HOLD / Ctrl = choisit le groupe a editer (re-tap = retour au groupe actif) ; sinon = selection
function VL.group_pad_tap(g)
  if vhold or ctrl_hold then
    if edit_group == g then edit_group = nil else edit_group = g end   -- (pas de "and nil or" : nil est faux en Lua)
  elseif S.top_in then
    VL.in_select_group(g)                            -- 27 nov. : mode ENTREES = groupes d'entrees
  else
    VL.select_group(g)
  end
end

-- groupe dont le pad est maintenu (mode edition d'appartenance), ou nil
-- renvoie (g, cle du pad maintenu) ; la cle est nil pour un maintien virtuel
local function held_group()
  for g = 1, NGROUP do
    local d = down[g .. ",9"]
    if d then return g, g .. ",9" end
  end
  if (vhold or ctrl_hold) and edit_group then return edit_group, nil end
  local sg = S.top_in and S.sel_in_group or S.sel_group
  if (vhold or ctrl_hold) and sg > 0 then return sg, nil end
end
function VL.held_group() return (held_group()) end

-- Affectateur du chord = looper maintenu le plus ancien, hors `exclude`.
-- Verite = table down[] (pad reellement enfonce) : un _held_loopers peri me (relachement manque) est ignore et purge.
function VL.chord_anchor(exclude)
  local anchor, anchor_t
  for j = 1, NLOOP do
    if j ~= exclude and VL._held_loopers[j] then
      if down["0," .. j] then
        if not anchor or VL._held_loopers[j] < anchor_t then anchor, anchor_t = j, VL._held_loopers[j] end
      else
        VL._held_loopers[j] = nil
      end
    end
  end
  return anchor
end

-- vrai tant qu'un pad GROUPE est maintenu (physiquement, ou via HOLD + groupe choisi a la souris)
local function group_inhibit()
  for g = 1, NGROUP do
    if down[g .. ",9"] then return true end
  end
  return (vhold or ctrl_hold) and edit_group ~= nil
end
function VL.group_inhibit_local() return group_inhibit() end   -- pads GROUP / HOLD du Launchpad seulement
-- 8 dec. : aussi le bouton « Inhibe groupe (maintenir) » du MIDI Learn (ExtState group_inhibit_ml)
function VL.group_inhibit()
  return group_inhibit() or (reaper and reaper.GetExtState and reaper.GetExtState("nowundo_vl", "group_inhibit_ml") == "1")
end

local function membership_pnt(looper, g)
  return { get = function() return S.group_of[looper] == g end,
           set = function(v)
             if v then VL.assign_group(looper, g) elseif S.group_of[looper] == g then VL.assign_group(looper, 0) end
           end }
end

-- pads qu'on peut "maintenir" (utile pour la souris : bouton HOLD) : GROUP 1-4 et cellules de matrice
function VL.is_holdable(row, col)
  local b = BIND[S.page][row .. "," .. col]
  return b ~= nil and (b.short.paint ~= nil or (col == 9 and row >= 1 and row <= NGROUP) or (col == 9 and row >= 5 and row <= 7))
end

local function paint_apply(key, pnt)
  if paint and pnt and not paint.visited[key] then
    paint.visited[key] = true
    pnt.set(paint.value)
  end
end

local function end_paint()
  local p = paint
  paint = nil
  if p.dirty_routing then
    pcall(function() VL.hooks.routing_changed(VL.routing_edges()) end)
    if VL.update_input_mutes then pcall(VL.update_input_mutes) end
  end
  if p.dirty_groups then VL.hooks.groups_changed(S.group_of) end
  if p.dirty_fx then VL.hooks.fx_changed(VL.fx_list()) end
end

-- Execute f avec la page p comme page courante (le Launchpad garde sa page affichee).
function VL.with_page(p, f)
  local real = S.page
  S.page = p
  local ok, err = pcall(f)
  S.page = real
  if not VL.mirror_mode and reaper and reaper.SetExtState then
    reaper.SetExtState("nowundo_vl", "active_page", tostring(real), false)
  end
  if not ok then error(err, 0) end
end
-- 27 nov. : rangee du haut en mode ENTREES. Pad GROUP maintenu = l'entree entre / sort de ce groupe ; Ctrl / HOLD = geste
-- de groupe (1re entree libre -> nouveau groupe) ; entree maintenue + autre entree = chord ; sinon selection de l'entree.
function VL.held_looper_pad()                        -- looper de la rangee du haut actuellement tenu (pas une entree)
  if S.top_in then return nil end
  for i = 1, NLOOP do
    if down["0," .. i] and not VL._held_in[i] then return i end
  end
end
function VL.in_top_press(k, t, key, b)
  local gkey
  for g = 1, NGROUP do if down[g .. ",9"] then gkey = g break end end
  down[key] = { t = t, b = b, short_done = true, long_fired = true, consumed = true }
  if gkey then
    down[gkey .. ",9"].consumed = true
    VL.in_assign(k, (S.in_group_of[k] == gkey) and 0 or gkey)
  elseif vhold or ctrl_hold then
    local ses = VL._ctrl_sess
    if edit_group then VL.in_assign(k, (S.in_group_of[k] == edit_group) and 0 or edit_group)
    elseif not (ses and ses.inp) then
      local g = S.in_group_of[k] or 0
      if g == 0 then g = VL.in_first_empty() or 0; if g > 0 then VL.in_assign(k, g) end end
      VL._ctrl_sess = { g = g, inp = true }
      VL.select_input(k)
    elseif ses.g > 0 then VL.in_assign(k, (S.in_group_of[k] == ses.g) and 0 or ses.g) end
  else
    local hl = VL.held_looper_pad()                  -- 10 dec. (45) : looper tenu + appui sur une entree = routage IN k -> looper (comme la page 2)
    if hl then
      local dl = down["0," .. hl]
      if dl then dl.consumed = true; dl.long_fired = true; dl.routed = true end
      pcall(VL.toggle_route, "in_l", k, hl)
      VL.sync_out()
      return
    end
    local anchor, at
    for j, tj in pairs(VL._held_in) do
      if j ~= k and down["0," .. j] and (not at or tj < at) then anchor, at = j, tj end
    end
    VL._held_in[k] = t
    if anchor then VL.in_chord(anchor, k)
    else VL.select_input_tog(k); down[key].in_long = k; down[key].long_fired = false end   -- appui long = in mute (VL.tick)
  end
  VL.sync_out()
end
VL._held_in = {}
-- 10 dec. : pad de rush « lN » seul = EXACTEMENT le pad LOOPER N de la rangee du haut (meme code : selection / re-tap, GROUP tenu, chord = groupe, HOLD / Ctrl,
-- appui long du pad) ; allumage identique (couleur du groupe, curseur) ; exclusif avec les entrees (VL.sel_kind). Pas de rush Scenario : tout est local.
function VL.l_rush_press(i, key, cell)
  local t = now()
  local keep = S.top_in
  S.top_in = false                                   -- le pad du haut « looper i » est appuye meme si la rangee physique est en mode ENTREES
  local ok, err = pcall(VL.on_pad_pressed, 0, i, t)
  S.top_in = keep
  if not ok then error(err, 0) end
  local d0 = down["0," .. i]
  if d0 and cell and VL.popt_eff(cell, "long") ~= "" then d0.long_fired = true end   -- un appui long defini par l'utilisateur garde la priorite
  down[key] = { t = t, b = BIND[S.page][key], short_done = true, long_fired = true, consumed = true, l_rel = i }
end
function VL.top_looper_press(i)                      -- appui sur le pad looper i de la rangee du haut (meme code que le vrai pad)
  local keep = S.top_in
  S.top_in = false
  local ok = pcall(VL.on_pad_pressed, 0, i, now())
  S.top_in = keep
  if ok then VL.sel_kind = "l" end
end
function VL.top_looper_release(i) pcall(VL.on_pad_released, 0, i, now()) end
function VL.l_top_led(i)
  local hg = held_group()
  local ag = (S.sel_group > 0 and #VL.group_members(S.sel_group) > 0) and S.sel_group or nil
  local g = S.group_of[i] or 0
  local base = (g > 0) and GROUP_COL[g] or COL.looper
  local sel = S.sel_looper == i and VL.sel_kind ~= "in"
  if hg then return base, (g == hg) and "on" or "idle"
  elseif ag then
    if g == ag then return base, sel and "member_cursor" or "on" end
    return base, sel and "cursor" or "idle"
  end
  return base, sel and "on" or "idle"
end

function VL.on_pad_pressed(row, col, t)
  t = t or now()
  if VL._mom and not (col == 9 and row == NGROUP + VL._mom.p) then VL._mom.used = true end   -- page temporaire utilisee
  -- Seuls les pads 1..8 x 1..8 de la matrice d'entrees peuvent changer la source FX.
  -- Les boutons lateraux (colonne 9 : pages/groupes) ne doivent jamais etre lus comme une entree.
  if S.page == 2 and row >= 1 and row <= NIN and col >= 1 and col <= 8 then
    S.kb_off = false
    S.sel_input = row
    S.fx_source = row
    VL.publish_fx_source()
  end
  local key = row .. "," .. col
  local b = BIND[S.page][key]
  if not b then return end
  if row == 0 and S.top_in and col >= 1 and col <= NIN then VL.in_top_press(col, t, key, b) return end

  -- === Chord Yamaha (rangee du haut) : AVANT tout autre traitement ===
  -- Maintenir un looper puis en enfoncer un autre = grouper / degrouper.
  -- Ignore si un pad GROUP physique est deja maintenu (edition classique prioritaire).
  if row == 0 and col >= 1 and col <= NLOOP then
    local group_pad_held = false
    for g = 1, NGROUP do
      if down[g .. ",9"] then group_pad_held = true; break end
    end
    if not group_pad_held then
      local anchor = VL.chord_anchor(col)
      VL._held_loopers[col] = t
      if anchor then
        local da = down["0," .. anchor]
        if da then da.long_fired = true; da.consumed = true end   -- l'affectateur maintenu n'ouvre pas sa fenetre (appui long)
        VL.looper_chord_group(anchor, col)
        down[key] = { t = t, b = b, short_done = true, long_fired = true, consumed = true, chord_group = true }
        VL.sync_out()
        return
      end
    else
      VL._held_loopers[col] = t
    end
  end

  local pnt = b.short and b.short.paint
  if row ~= 0 and not (col == 9 and row >= 1 and row <= NGROUP) then
    for g = 1, NGROUP do                              -- action pendant le maintien d'un GROUP : pas de selection de groupe au relachement
      local d = down[g .. ",9"]
      if d then d.consumed = true end
    end
  end
  -- Ctrl (souris) / HOLD = geste de groupe, comme maintenir un looper sur le Launchpad. Le 1er looper clique depuis
  -- l'appui sur Ctrl decide : libre -> NOUVEAU groupe (lui seul au depart) ; deja groupe -> on edite son groupe.
  -- Les clics suivants (Ctrl toujours tenu) ajoutent / retirent des loopers de ce groupe. Ctrl relache = geste termine.
  -- (Un pad GROUP maintenu, ou un groupe choisi par HOLD + GROUP, garde la priorite.)
  if row == 0 and col >= 1 and col <= NLOOP and (ctrl_hold or vhold) and not edit_group and not VL._ctrl_sess then
    local _, gkey = held_group()
    if not gkey then
      local g = S.group_of[col] or 0
      if g == 0 then
        g = VL.first_empty_group() or 0
        if g > 0 then VL.assign_group(col, g); log("info", "Ctrl : groupe %d cree avec L%d", g, col) end
      end
      VL._ctrl_sess = { g = g }
      VL.select_looper(col)
      VL._held_loopers[col] = nil
      down[key] = { t = t, b = b, short_done = true, long_fired = true, consumed = true }
      VL.sync_out()
      return
    end
  end
  if row == 0 then                                    -- un GROUP n est maintenu : la rangee du haut edite ses membres
    local g, gkey = held_group()
    if not gkey and not edit_group and VL._ctrl_sess and VL._ctrl_sess.g > 0 then g = VL._ctrl_sess.g end   -- geste Ctrl en cours
    if g then pnt = membership_pnt(col, g); if gkey then down[gkey].consumed = true end end
  end
  if pnt then                                         -- cellule de matrice / looper-membre : geste de peinture
    -- 9 dec. : geste FANTOME = son 1er pad n'est plus tenu (relachement perdu, ou erreur pendant l'appui qui avait cree le
    -- geste sans l'enregistrer dans down) : il bloquait TOUT patch des pages 2 / 3 (et des groupes) jusqu'au redemarrage.
    if paint and not down[paint.first] then
      log("warn", "geste de patch bloque (pad %s) : libere", tostring(paint.first))
      pcall(end_paint); paint = nil
    end
    local prev, is_first = nil, false
    down[key] = { b = b, paint = true, short_done = true, key = key, t = t or now(), pnt = pnt }
    local ok, err = pcall(function()
      if paint and paint.page == S.page then
        paint_apply(key, pnt)
        paint.n = (paint.n or 1) + 1
      elseif not paint then
        prev = pnt.get()
        is_first = true
        paint = { page = S.page, value = not prev, visited = { [key] = true }, first = key, n = 1 }
        -- dirty flags for end_paint (routing / groups / fx)
        if S.page == 2 or S.page == 3 then paint.dirty_routing = true end
        pnt.set(paint.value)
      end
    end)
    if not ok then log("warn", "patch %s : erreur %s", key, tostring(err)) end
    local d = down[key]
    if d then
      d.prev, d.first = prev, is_first
      if pnt.snap then local oks, sv = pcall(pnt.snap); if oks then d.snap = sv end end
    end
  else
    local tt = t or now()
    if S.page == 1 and down["5,9"] and VL.p1o_hold_mode(key) then     -- 9 dec. : PAGE 1 maintenue + pad = bascule Toggle <-> Gate de ce pad (tous les pads de la page 1)
      down[key] = { t = tt, b = b, short_done = true, fx_mode_switch = true }
      VL.sync_out()
      return
    end
    if b.short and b.short.auto_pad and not S.launch then   -- 9 dec. : AUTO (voir VL.auto_pad)
      VL.auto_pad()
      down[key] = { t = tt, b = b, short_done = true }
      VL.sync_out()
      return
    end
    if b.short and b.short.rep_pad and not S.launch then    -- 9 dec. : REPLACE bascule / gate (PAGE 1 maintenue = mode), comme les sends
      if down["5,9"] then
        VL.rep_set_mode(VL.rep_mode() == "toggle" and "gate" or "toggle")
        down[key] = { t = tt, b = b, short_done = true, fx_mode_switch = true }
        VL.sync_out()
        return
      end
      local tg, gate = VL.targets(), VL.rep_mode() == "gate"
      down[key] = { t = tt, b = b, short_done = true, rep_pad = true, rep_gate = gate, rep_targets = tg }
      if gate then VL.rep_gate(tg, true) else VL.trigger("replace", nil, tg) end
      VL.sync_out()
      return
    end
    if b.short and b.short.aux_slot then             -- 27 nov. : pads de sends C5-C8 (toggle / gate, PAGE 1 maintenue = mode)
      local a = b.short.aux_slot
      if down["5,9"] then
        VL.aux_pad_set_mode(a, VL.aux_pad_mode(a) == "toggle" and "gate" or "toggle")
        down[key] = { t = tt, b = b, short_done = true, fx_mode_switch = true }
        VL.sync_out()
        return
      end
      local kind, id, list = VL.src_targets()
      local mode = VL.aux_pad_mode(a)
      local cur = VL.aux_src_open(kind, id, a)
      down[key] = { t = tt, b = b, short_done = true, aux_pad = true, aux_slot = a, aux_mode = mode, aux_targets = list,
                    tw0 = S.fighter_page }   -- 8 dec. : page Twister d'avant l'appui (rendue a la fermeture de l'editeur d'effet)
      if cur ~= nil then VL.aux_pad_apply(list, a, mode == "gate" or not cur) end
      VL.sync_out()
      return
    end
    if b.short and b.short.fx_mirror_slot then
      local slot = b.short.fx_mirror_slot
      local source = clamp(S.fx_source or (NIN + clamp(S.sel_looper or 1, 1, NLOOP)), 1, NIN + NLOOP)
      -- PAGE 1 maintenue = commande de configuration : aucun changement d'etat FX.
      if down["5,9"] then
        local old_mode = fx_mirror_mode(source, slot)
        local new_mode = old_mode == "toggle" and "gate" or "toggle"
        fx_mirror_set_mode(source, slot, new_mode)
        down[key] = { t = tt, b = b, short_done = true, fx_mode_switch = true,
                      fx_slot = slot, fx_source = source }
        VL.sync_out()
        return
      end
      local kind, id = (source <= NIN) and "input" or "looper", (source <= NIN) and source or (source - NIN)
      local mode = fx_mirror_mode(source, slot)
      -- cibles : le looper selectionne, ou tous les loopers de son groupe (capturees a l'appui)
      local _, _, targets = VL.src_targets()           -- 27 nov. : groupe de loopers OU d'entrees
      down[key] = { t = tt, b = b, short_done = true, fx_mirror = true, fx_slot = slot,
                    fx_source = source, fx_kind = kind, fx_id = id, fx_mode = mode, fx_targets = targets,
                    tw0 = S.fighter_page }   -- 8 dec. : page Twister d'avant l'appui (fx_nav peut la changer juste apres)
      local newval = (mode == "gate") and true or (not VL.fx_cur(kind, id, slot))
      for _, tg in ipairs(targets) do
        if S.fx_present[tg[1]][tg[2]][slot] then VL.set_fx_launch(tg[1], tg[2], slot, newval) end
      end
      VL.fx_nav(kind, id, slot)
      VL.sync_out()
      return
    end
    if b.double and last_rel[key] and (tt - last_rel[key]) <= DOUBLE_S then      -- double clic
      last_rel[key] = nil
      down[key] = { t = tt, b = b, short_done = true, long_fired = true, consumed = true }
      dispatch(b.double)
      VL.sync_out()
      return
    end
    down[key] = { t = tt, b = b, short_done = false, long_fired = false }
    if (not b.long and not b.defer) or b.instant then dispatch(b.short); down[key].short_done = true end
  end
  VL.sync_out()
end

-- le pointeur (bouton enfonce) entre sur un autre pad pendant un geste de peinture
function VL.on_pad_dragged(row, col)
  if not paint or paint.page ~= S.page then return end
  if row == 0 and S.top_in then return end
  local key = row .. "," .. col
  local b = BIND[S.page][key]
  local pnt = b and b.short.paint
  if row == 0 then
    local g = held_group()
    if g then pnt = membership_pnt(col, g) end
  end
  paint_apply(key, pnt)
  VL.sync_out()
end

function VL.on_pad_released(row, col, t)
  local key = row .. "," .. col
  local d = down[key]
  down[key] = nil
  if d and d.l_rel then                              -- 10 dec. : pad de rush « lN » : relachement = celui du pad LOOPER N de la rangee du haut
    local keep = S.top_in
    S.top_in = false
    pcall(VL.on_pad_released, 0, d.l_rel, t)
    S.top_in = keep
    VL.sync_out()
    return
  end
  -- Toujours liberer le tracker chord, meme si release/long a court-circuite le handler
  if row == 0 and col >= 1 and col <= NLOOP then VL._held_loopers[col] = nil; VL._held_in[col] = nil end
  if not d then return end
  if d.rep_pad then                                  -- 9 dec. : REPLACE en Gate = sortie au relachement (cibles capturees a l'appui)
    if d.rep_gate then VL.rep_gate(d.rep_targets, false) end
    VL.sync_out()
    return
  end
  if d.aux_pad then                                  -- 27 nov. : send en Gate = ferme au relachement (cibles capturees a l'appui)
    if d.aux_mode == "gate" then VL.aux_pad_apply(d.aux_targets, d.aux_slot, false) end
    VL.sync_out()
    return
  end
  if d.fx_mirror then
    -- En Gate, le relachement coupe exactement la source capturee a l'appui,
    -- meme si la selection FX a change entre-temps.
    if d.fx_mode == "gate" and not S.launch then          -- (mode Launch : l'appui est memorise, le relachement ne l'annule pas)
      for _, tg in ipairs(d.fx_targets or { { d.fx_kind, d.fx_id } }) do
        if S.fx_present[tg[1]][tg[2]][d.fx_slot] then VL.set_fx(tg[1], tg[2], d.fx_slot, false) end
      end
      VL.fx_nav(d.fx_kind, d.fx_id, d.fx_slot)
    end
  elseif d.fx_mode_switch then
    -- Le changement de mode a deja ete effectue a l'appui ; rien au relachement.
  elseif d.paint then
    if d.first and not d.long_fired and d.pnt and d.pnt.after_short and paint and paint.first == key and (paint.n or 1) == 1 then
      d.pnt.after_short(d.prev, d.snap)          -- appui court sur une cellule seule
    end
    if paint and paint.first == key then end_paint() end
  elseif not d.short_done and not d.long_fired and not d.consumed
         and not (col == 9 and row >= 1 and row <= NGROUP and d.t and ((t or now()) - d.t) >= LONG_PRESS_S) then
    -- 9 dec. : pad GROUP tenu 1 s ou plus = c'etait un MAINTIEN (inhibe groupe, ex. knob du Twister tourne pendant ce temps) :
    -- pas d'action de « tap » au relachement (avant : la selection de groupe basculait et le looper selectionne changeait)
    dispatch(d.b.short)
  elseif d.b.release and not d.long_fired and not d.consumed then
    dispatch(d.b.release)
  end
  if d.b.double and not d.long_fired and not d.consumed then last_rel[key] = t or now() end
  VL.sync_out()
end

-- 3 dec. : MODULATION (LFO / side-chain) posee sur la modulation native de REAPER, module nowundo_mod.lua.
-- Rushes (Scenario) -> lignes de la file VLcmd : mod_lfo[_hz_0p5|_beat_1x4|_shape_tri|_tog] | mod_side_l3 | mod_off | mod_clr[_l3].
-- CLEAR : le JSFX compte ses clear (gmem 112000 + (looper-1)*60 + 12) : le clear d'un looper arrete SES modulations, d'ou qu'il vienne
-- (pad, Twister, MIDI Learn, web, rush) ; tous les loopers d'un coup (clear all) = tout ce que Dripsody a modulé s'arrete.
VL.MOD = nil
do
  local src = tostring(VL.LOADED_FROM or ""):gsub("^@", "")
  local ok, m = pcall(dofile, (src:match("^(.*[\\/])") or "") .. "nowundo_mod.lua")
  if ok and type(m) == "table" then VL.MOD = m
  else
    VL.MOD_ERR = tostring(m)
    if reaper and reaper.SetExtState then reaper.SetExtState("nowundo_vl", "mod_err", VL.MOD_ERR, false) end
    log("warn", "modulation indisponible : nowundo_mod.lua introuvable ou en erreur (%s) -> a copier a cote de virtuallaunchpad_main.lua", VL.MOD_ERR)
  end
  -- 3 dec. : au DEMARRAGE, une ligne dans Dripsody_mod_diag.txt (dossier de ressources de REAPER) : prouve quelle version tourne, d'ou, et si le module est charge
  pcall(function()
    local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a")
    if not f then log("warn", "diagnostic modulation : impossible d'ecrire %s/Dripsody_mod_diag.txt", tostring(reaper.GetResourcePath())) end
    if f then
      f:write(os.date("%Y-%m-%d %H:%M:%S "), "DEMARRAGE Launchpad (modulation v3) depuis ", src, " | module : ",
        VL.MOD and ("charge v" .. tostring(VL.MOD.VERSION) .. (VL.MOD.touch_probe and VL.MOD.side_pick and " (mside OK)" or " (TROP ANCIEN : mside impossible, recopie nowundo_mod.lua)")) or ("ABSENT " .. tostring(VL.MOD_ERR)), " | REAPER ", tostring(reaper.GetAppVersion and reaper.GetAppVersion() or "?"), "\n")
      f:close()
    end
  end)
end
function VL.mod_owner(tr)
  local tk = VL.resolve_tracks(false)
  for i = 1, NLOOP do if tk.loopers[i] == tr then return "L" .. i end end
  for k = 1, NIN do if tk.inputs[k] == tr then return "IN" .. k end end
  return ""
end
function VL.mod_cmd(name)
  local M = VL.MOD
  if not M then log("warn", "modulation : nowundo_mod.lua absent (%s)", tostring(VL.MOD_ERR)); return end
  local e, err
  if name:match("^mod_lfo") then
    local o = { }
    local hz = name:match("^mod_lfo_hz_(%d+p?%d*)")
    local bt = name:match("^mod_lfo_beat_(%d+x%d+)")
    local sh = name:match("_shape_(%a+)$")
    if hz then o.speed = hz:gsub("p", ".") elseif bt then o.speed = bt:gsub("x", "/") end
    o.shape = sh
    local dpn = tonumber(name:match("_depth_(%d+)"))                          -- 9 dec. : « mlfo 40% » = amplitude
    if dpn then o.depth = math.min(100, dpn) / 100 end
    o.toggle = (name == "mod_lfo_tog")
    e, err = M.lfo_last(o, VL.mod_owner)
  elseif name:match("^mod_sidemode_") then
    local md = name:match("^mod_sidemode_(%a+)$")
    local sm = VL._sm
    if md == "tog" then md = sm and "off" or "on" end
    if md == "on" and not (M.touch_probe and M.side_pick) then
      log("warn", "mside : nowundo_mod.lua trop ancien (recopie-le a cote de virtuallaunchpad_main.lua)")
      pcall(function() local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a"); if f then f:write(os.date("%Y-%m-%d %H:%M:%S "), "mside impossible : nowundo_mod.lua trop ancien (touch_probe / side_pick absents), version ", tostring(M.VERSION), "\n"); f:close() end end)
    elseif md == "on" then
      if not sm then
        local key, val = M.touch_probe()
        VL._sm = { src = "l" .. tostring(S.sel_looper), base = { key = key, val = val } }
        reaper.SetExtState("nowundo_vl", "mside_armed", VL._sm.src, false)
        log("info", "mside : le looper %d est la source. Touche ou bouge le reglage a moduler, puis sors de mside.", S.sel_looper)
      end
    elseif md == "off" and sm then
      VL._sm = nil
      reaper.SetExtState("nowundo_vl", "mside_armed", "", false)
      local r, er = M.side_pick(sm.src, VL.resolve_tracks(false), VL.mod_owner, sm.base)
      if r == "stop" then log("info", "mside : modulation retiree")
      elseif r then e = r
      else err = er end
    end
  elseif name:match("^mod_side_") then
    e, err = M.side_last(name:match("^mod_side_(%w+)$"), VL.resolve_tracks(false), VL.mod_owner)
  elseif name == "mod_off" then
    local ok, er = M.stop_last(); if not ok then err = er end
  elseif name == "mod_win" then
    local ok, er = M.show_window(); if not ok then err = er elseif er then log("info", "modulation : %s", er) end
  elseif name == "mod_clr" then M.clear()
  else
    local l = name:match("^mod_clr_l(%d+)$")
    if l then M.clear("L" .. l) end
  end
  if e then reaper.SetExtState("nowundo_vl", "mod_sel", e.id, false)
    if not VL.mirror_mode and S.fighter_page ~= 10 then VL.set_fighter_page(10) end   -- 9 dec. : la page Modulation du Twister s'ouvre (profondeur a 0 : on la monte au Twister)
    log("info", "modulation : %s -> %s", e.name or "?", M.describe(e))
    -- diagnostic : ce que REAPER a retenu (un "?" = REAPER ne connait pas ce reglage) ; aussi dans Dripsody_mod_diag.txt (dossier de REAPER)
    local rb = M.readback(e)
    log("info", "modulation (relu dans REAPER) : %s", rb)
    local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a")
    if f then f:write(os.date("%H:%M:%S "), name, "  ", e.name or "?", "\n    ", rb, "\n"); f:close() end end
  if name:match("^mod_sidemode_") then                    -- diagnostic : chaque pas de mside (commande recue, mode arme, resultat / erreur)
    pcall(function() local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a")
      if f then f:write(os.date("%H:%M:%S "), "MSIDE ", name, " -> arme = '", tostring(reaper.GetExtState("nowundo_vl", "mside_armed")), "' | resultat = ", e and tostring(e.name or e.id) or "rien", " | erreur = ", tostring(err), " | build ", tostring(VL.BUILD), "\n"); f:close() end end)
  end
  if err then log("warn", "modulation : %s", tostring(err)) end
end
function VL.mod_tick(t)
  local M = VL.MOD
  if not M or not (reaper and reaper.gmem_read) then return end
  if (t - (VL._mod_t or 0)) < 0.15 then return end
  VL._mod_t = t
  pcall(M.poll_touched)                                    -- retient le dernier parametre touche (hors reglages internes)
  do                                                       -- 5 dec. : etat de modulation du parametre vise -> pads toggle mlfo / mside du Scenario
    local okst, st = pcall(M.target_state)
    st = okst and st or ""
    if st ~= VL._mod_state then VL._mod_state = st; reaper.SetExtState("nowundo_vl", "mod_state", st, false) end
    local sk = ""                                          -- 9 dec. : type de la modulation SELECTIONNEE (derniere posee / « Choix » du Twister) : les pads mside / mlfo restent allumes dessus
    pcall(function()
      local sel = reaper.GetExtState("nowundo_vl", "mod_sel")
      local en = sel ~= "" and M.get_entry(sel)
      sk = (en and en.kind) or ""
    end)
    if sk ~= VL._mod_selkind then VL._mod_selkind = sk; reaper.SetExtState("nowundo_vl", "mod_selkind", sk, false) end
    do                                                     -- diagnostic des pads mside / mlfo : chaque changement d'etat est note dans Dripsody_mod_diag.txt (300 lignes par lancement)
      local ar = reaper.GetExtState("nowundo_vl", "mside_armed") or ""
      local sig = st .. "|" .. sk .. "|" .. ar
      if sig ~= VL._mod_sig then
        VL._mod_sig = sig; VL._mod_sign = (VL._mod_sign or 0) + 1
        if VL._mod_sign <= 300 then pcall(function()
          local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a")
          if f then f:write(os.date("%H:%M:%S "), "ETAT pads : reglage touche = '", st, "' | modulation selectionnee = '", sk, "' | mside arme = '", ar, "' | build ", tostring(VL.BUILD), "\n"); f:close() end
        end) end
      end
    end
  end
  reaper.gmem_attach(GMEM_NAME)
  local seen, changed, n = VL._mod_seen, {}, 0
  if not seen then seen = {}; VL._mod_seen = seen end
  for i = 1, NLOOP do
    local mv = reaper.gmem_read(112000 + (i - 1) * 60 + 14) or 0     -- reglage bouge via Dripsody : visee par mlfo
    local pv = VL._mod_mv
    if not pv then pv = {}; VL._mod_mv = pv end
    if pv[i] ~= nil and mv ~= pv[i] then
      local id = reaper.gmem_read(112000 + (i - 1) * 60 + 13) or 0
      local ok, tr, fx = pcall(VL.hooks.find_looper_fx, i)
      if not (ok and tr and fx) then            -- repli : piste du looper i (resolve_tracks) + 1er effet NowUndo / Dripsody
        tr = VL.resolve_tracks(false).loopers[i]; fx = nil
        if tr then for f = 0, reaper.TrackFX_GetCount(tr) - 1 do
          local _, nm = reaper.TrackFX_GetFXName(tr, f, ""); nm = (nm or ""):lower()
          if nm:find("nowundo", 1, true) or nm:find("dripsody", 1, true) then fx = f; break end
        end end
      end
      local okm = tr and fx and pcall(M.note_moved, tr, fx, math.floor(id + 0.5), reaper.gmem_read(112000 + (i - 1) * 60 + 15))
      log(okm and "info" or "warn", "modulation : reglage bouge L%d (id %d) -> %s", i, math.floor(id + 0.5), okm and "retenu comme cible de mlfo" or "PAS retenu (effet du looper introuvable ou reglage non gere)")
      local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a")
      if f then f:write(os.date("%H:%M:%S "), "reglage bouge looper ", i, " id=", tostring(id), okm and (M.kept and " -> ignore (fraction juste apres le Beat Repeat : la cible reste le BR)" or " -> retenu") or " -> PAS retenu (piste/effet introuvable ou id non gere)", "\n"); f:close() end
    end
    pv[i] = mv
    local c = reaper.gmem_read(112000 + (i - 1) * 60 + 12) or 0
    if seen[i] ~= nil and c ~= seen[i] then changed[#changed + 1] = i end
    seen[i] = c
  end
  if #changed == 0 then return end
  local alive = 0
  for i = 1, NLOOP do if (reaper.gmem_read(100 + i - 1) or 0) > 0 then alive = alive + 1 end end
  if alive >= 2 and #changed >= alive then M.clear()           -- clear all : tout s'arrete (entrees comprises)
  else for _, i in ipairs(changed) do M.clear("L" .. i) end end
  if (t - (VL._mod_prune or 0)) > 10 then VL._mod_prune = t; M.prune() end
end

function VL.tick(t)
  t = t or now()
  local MOD = (not VL.mirror_mode) and VL.MOD or nil   -- 9 dec. : modulation SEULEMENT dans le Launchpad principal (un miroir
  -- avait sa propre memoire du « dernier touche » et la remettait dans REAPER : In / Out remplace par « Container : Bypass » ;
  -- il doublait aussi les pas du S&H et les clears)
  if MOD then pcall(MOD.poll_touched) end             -- 3 dec. : retient le dernier parametre touche AVANT nos reglages internes
  if VL._lp_owner then reaper.SetExtState("nowundo_vl", "lp_hb", tostring(reaper.time_precise()), false) end   -- verrou d'instance
  if VL._lp_owner then                                  -- 10 dec. : mode Launch publie pour le Twister (il retient ses knobs jusqu'au GO)
    local lv = S.launch and "1" or ""
    if lv ~= VL._launch_pub then VL._launch_pub = lv; reaper.SetExtState("nowundo_vl", "launch", lv, false) end
  end
  if VL.poll_looper_feedback then VL.poll_looper_feedback() end
  VL.rec_dub_tick(); VL.ext_cmd_poll()   -- [REC>DUB]
  VL.p1o_tick()                           -- 9 dec. (soir) : pads perso de la page 1
  VL.aux_tick(t)                          -- sends vers les pistes aux (26 nov.)
  VL.slf_tick(t)                          -- presets du Slicer en fichiers (30 nov.)
  VL.instr_tick(t)                        -- pistes d'instruments : taps poses / numerotes (30 nov.)
  if MOD then pcall(MOD.restore_touched) end   -- 3 dec. : nos reglages internes ne volent plus le « dernier parametre touche »
  VL.drop_tick(t)                         -- drop de groupe (V3.24)
  if MOD and MOD.sh_tick then pcall(MOD.sh_tick) end   -- sample & hold (3 dec.)
  if MOD then VL.mod_tick(t) end                          -- modulations : clear d'un looper (3 dec.)
  VL.excl_poll(t)
  if VL.macros_poll then VL.macros_poll(t) end
  VL.fire_pump(t)
  local fired = false
  for key, d in pairs(down) do
    -- 8 dec. : appui long (1 s) sur FX SLOT D5-D8 / SEND C5-C8 = editeur d'effet. L'activation a deja eu lieu A L'APPUI
    -- (rien n'est annule). Jamais en mode Gate (le maintien sert au gate) ni pendant un combo (ex. PAGE 1 maintenue).
    if (d.fx_mirror or d.aux_pad) and not d.long_fired and d.t and (t - d.t) >= LONG_PRESS_S then
      d.long_fired = true
      local gate = (d.fx_mirror and d.fx_mode == "gate") or (d.aux_pad and d.aux_mode == "gate")
      if not gate and VL.only_pad_down(key) and not VL.mirror_mode then
        if d.fx_mirror then VL.fx_editor("slot", d.fx_kind, d.fx_id, d.fx_slot, d.tw0)
        else VL.fx_editor("send", nil, nil, d.aux_slot, d.tw0) end
        fired = true
      end
    end
    if d.in_long and not d.long_fired and d.t and (t - d.t) >= LONG_PRESS_S then   -- 27 nov. : appui long sur une entree = in mute
      d.long_fired = true
      VL.set_input_mute(d.in_long, "tog")
      fired = true
    end
    -- appui long sur une cellule de matrice SEULE : annule la bascule, execute l'action longue (parent, etc.)
    if d.paint and d.first and (d.b.long or (d.pnt and d.pnt.on_long)) and not d.long_fired and paint and paint.first == d.key
       and (paint.n or 1) == 1 and d.t and (t - d.t) >= LONG_PRESS_S then
      d.long_fired = true
      if d.pnt and d.pnt.on_long then
        d.pnt.on_long(d.prev, d.snap)
      else
        if d.pnt then d.pnt.set(d.prev) end
        if d.b.long then dispatch(d.b.long) end
      end
      fired = true
    end
    if d.b.long and not d.paint and not d.long_fired and d.t and (t - d.t) >= LONG_PRESS_S then
      d.long_fired = true
      dispatch(d.b.long)
      fired = true
    end
  end
  if fired then VL.sync_out() end
  VL.fx_editor_tick(t)
  do                                                                       -- 9 dec. : diagnostic : l'inhibe groupe venu des rushes / MIDI Learn change (Dripsody_inhib_diag.txt)
    local ml = reaper.GetExtState("nowundo_vl", "group_inhibit_ml")
    if VL._ml_prev ~= nil and ml ~= VL._ml_prev then VL.inh_diag("group_inhibit_ml = %s (avant : %s)", tostring(ml), tostring(VL._ml_prev)) end
    VL._ml_prev = ml
  end
  -- 8 dec. : pad GROUP maintenu = « inhibe groupe » publie pour le Twister, le MIDI Learn et le Twister web
  if not VL.mirror_mode then
    local gi = VL.group_inhibit_local() and "1" or "0"
    if gi ~= VL._gi_pub then
      VL._gi_pub = gi; reaper.SetExtState("nowundo_vl", "group_inhibit", gi, false)
      local held = {}; for g = 1, NGROUP do if down[g .. ",9"] then held[#held + 1] = "G" .. g end end
      VL.inh_diag("publie group_inhibit=%s (pads GROUP tenus : %s ; HOLD=%s Ctrl=%s)", gi, #held > 0 and table.concat(held, ",") or "aucun",
        tostring(vhold), tostring(ctrl_hold))
    end
  end
end

-- 9 dec. : diagnostic sans message de l'inhibe groupe : Dripsody_inhib_diag.txt (dossier de REAPER), 400 lignes par lancement
VL._inhd_n = 0
function VL.inh_diag(fmt, ...)
  if VL._inhd_n >= 400 or not (reaper and reaper.GetResourcePath) then return end
  VL._inhd_n = VL._inhd_n + 1
  local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_inhib_diag.txt", "a")
  if not f then return end
  f:write(string.format("%.3f LAUNCHPAD %s ", reaper.time_precise and reaper.time_precise() or 0, tostring(VL.BUILD)), string.format(fmt, ...), "\n")
  f:close()
end

-- vrai si `key` est le SEUL pad enfonce
function VL.only_pad_down(key)
  for k in pairs(down) do if k ~= key then return false end end
  return true
end

--------------------------------------------------------------------------
-- Fenetre d'un looper (appui long sur la rangee du haut)
-- Une piste porte le looper i si elle s'appelle "L<i>" (L1, L1 drums, Looper 1...) et contient un JSFX nowundo ;
-- a defaut, on prend la i-eme piste (dans l'ordre du projet) qui porte un JSFX nowundo.
--------------------------------------------------------------------------
function LPF.track_looper_index(name)
  local n = (name or ""):lower()
  return tonumber(n:match("^l(%d+)$") or n:match("^l(%d+)[^%d]") or n:match("^looper%s*(%d+)"))
end

function LPF.find_nowundo_fx(tr)
  for fx = 0, reaper.TrackFX_GetFXCount(tr) - 1 do
    local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
    nm = (nm or ""):lower()
    for _, pat in ipairs(VL.config.fx_patterns) do
      if nm:find(pat, 1, true) then return fx end
    end
  end
end

VL.hooks.find_looper_fx = function(i)
  local all, named_any = {}, false
  for t = 0, reaper.CountTracks(0) - 1 do
    local tr = reaper.GetTrack(0, t)
    local fx = LPF.find_nowundo_fx(tr)
    if fx then
      local _, name = reaper.GetTrackName(tr)
      local idx = LPF.track_looper_index(name)
      if idx then named_any = true end
      if idx == i then return tr, fx end
      all[#all + 1] = { tr, fx }
    end
  end
  if not named_any and all[i] then return all[i][1], all[i][2] end   -- aucune piste nommee L<n> : ordre des pistes
end

-- Piste + index d'effet de la fenetre looper i : piste du looper (index fixe, comme le script openlooper), effet looper_window_fx
local function looper_window_target(i)
  local tr = VL.resolve_tracks(false).loopers[i]
  local fx = VL.config.looper_window_fx or 0
  if tr and fx < reaper.TrackFX_GetCount(tr) then return tr, fx end
  return nil
end

local function looper_window_is_open(tr, fx)
  return reaper.TrackFX_GetFloatingWindow(tr, fx) ~= nil or reaper.TrackFX_GetOpen(tr, fx)
end

function LPF.looper_window_close(tr, fx)
  reaper.TrackFX_SetOpen(tr, fx, false)
  if reaper.TrackFX_GetFloatingWindow(tr, fx) then reaper.TrackFX_Show(tr, fx, 2) end
  if reaper.TrackFX_GetFloatingWindow(tr, fx) then            -- plugins qui resistent : astuce ouvrir + refermer
    reaper.TrackFX_Show(tr, fx, 3)
    reaper.TrackFX_Show(tr, fx, 2)
  end
end

-- Ferme toutes les fenetres looper ouvertes (sauf `except`). Retourne true si une fenetre a ete fermee.
function VL.close_looper_windows(except)
  if not (reaper and reaper.CountTracks) then return false end
  local closed = false
  for i = 1, NLOOP do
    if i ~= except then
      local tr, fx = looper_window_target(i)
      if tr and looper_window_is_open(tr, fx) then
        LPF.looper_window_close(tr, fx)
        closed = true
        log("info", "looper %d : fenetre fermee", i)
      end
    end
  end
  if closed and reaper.TrackList_AdjustWindows then reaper.TrackList_AdjustWindows(false) end
  return closed
end

function VL.open_looper_window(i)
  if not (reaper and reaper.CountTracks) then log("warn", "looper %d : pas de REAPER", i) return false end
  VL.close_looper_windows(i)                                   -- un seul looper ouvert a la fois
  local tr, fx = looper_window_target(i)
  if not tr then log("warn", "looper %d : piste ou effet %d introuvable", i, VL.config.looper_window_fx or 0) return false end
  if not looper_window_is_open(tr, fx) then
    reaper.TrackFX_Show(tr, fx, 3)                             -- 3 = fenetre flottante
    log("info", "looper %d : fenetre ouverte", i)
  end
  return true
end

-- Si une fenetre looper est ouverte sur un AUTRE looper que celui selectionne, elle bascule sur le selectionne
function VL.follow_looper_window()
  if not (reaper and reaper.CountTracks) then return end
  local sel = S.sel_looper
  for i = 1, NLOOP do
    if i ~= sel then
      local tr, fx = looper_window_target(i)
      if tr and looper_window_is_open(tr, fx) then VL.open_looper_window(sel) return end
    end
  end
end

-- Appui sur un bouton de selection : selection immediate (la fenetre ouverte suit la selection).
-- On memorise si la fenetre de CE looper etait deja ouverte : un appui court la refermera au relachement.
-- Chord Yamaha : si un autre looper est deja maintenu, le plus ancien sert d'affectateur (voir VL.looper_chord_group).
local was_open = {}
function VL.looper_button_press(i)
  if pedal_capture_action("select_looper", i) then return end
  local tpress = now()
  -- Affectateur = looper maintenu le plus ancien (hors celui qu'on vient d'enfoncer)
  local anchor = VL.chord_anchor(i)
  VL._held_loopers[i] = tpress
  -- Priorite au mode edition GROUP (pad GROUP / HOLD / Ctrl) : pas de chord dans ce cas
  if anchor and not (VL.held_group and VL.held_group()) then
    VL.looper_chord_group(anchor, i)
    was_open[i] = false
    return
  end
  local tr, fx = nil, nil
  if reaper and reaper.CountTracks then tr, fx = looper_window_target(i) end
  was_open[i] = (tr and looper_window_is_open(tr, fx)) and true or false
  VL.select_looper(i)
end

-- Relachement apres un appui court : ferme la fenetre de ce looper si elle etait deja ouverte a l'appui
function VL.looper_button_release(i)
  VL._held_loopers[i] = nil
  if was_open[i] then VL.close_looper_windows() end
  was_open[i] = nil
end

-- Appui long (1 s) : selectionne le looper (en groupe, c'est le looper selectionne qui s'ouvre) et ouvre sa fenetre
-- Pas de chord ici : un appui long reste "ouvrir la fenetre".
function VL.looper_button_long(i)
  VL.select_looper(i)
  VL.open_looper_window(S.sel_looper)
end

--------------------------------------------------------------------------
-- 8 dec. : EDITEUR D'EFFET. Appui long sur FX SLOT (D5-D8) ou SEND (C5-C8) de la page Main, en mode Toggle :
--   fenetre flottante de l'effet + Twister sur la page 11 (16 parametres de CET effet).
--   Fermer la fenetre (ou nouvel appui long sur le meme pad) = le Twister revient a la page d'avant l'appui.
-- Effet vise : slot = 1er effet DANS le container du slot (sinon le slot lui-meme) ; send = 1er effet de la piste aux
-- (1er effet dans son container s'il y en a un). Echange avec le Twister : nowundo_vl/fx_edit = "GUID piste|GUID effet|libelle".
--------------------------------------------------------------------------
VL.FXED = { tr = nil, addr = nil, guid = nil, prev = nil, t_open = 0, t_chk = 0 }
VL.FX_EDIT_PAGE = 11

function LPF.fx_inner(tr, fx)                  -- 1er effet dans un container (recursif), sinon l'effet lui-meme
  local kids = LPF.fx_kids(tr, fx)
  if kids and kids[1] then return LPF.fx_inner(tr, kids[1]) end
  return fx
end
function LPF.fx_find_guid(tr, guid, list)       -- adresse (1er niveau ou dans un container) de l'effet GUID, ou nil
  if not list then
    list = {}
    for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do list[#list + 1] = fx end
  end
  for _, fx in ipairs(list) do
    if reaper.TrackFX_GetFXGUID(tr, fx) == guid then return fx end
    local kids = LPF.fx_kids(tr, fx)
    if kids then local a = LPF.fx_find_guid(tr, guid, kids); if a then return a end end
  end
end
function LPF.fxed_addr()                         -- adresse actuelle de l'effet edite (elle bouge si la chaine change)
  local E = VL.FXED
  if not (E.guid and E.tr and reaper.ValidatePtr2(0, E.tr, "MediaTrack*")) then return nil end
  if E.addr and reaper.TrackFX_GetFXGUID(E.tr, E.addr) == E.guid then return E.addr end
  E.addr = LPF.fx_find_guid(E.tr, E.guid)
  return E.addr
end
function LPF.fx_float_open(tr, fx) return reaper.TrackFX_GetFloatingWindow(tr, fx) ~= nil end

function VL.fx_editor_close(restore)
  local E = VL.FXED
  local fx = LPF.fxed_addr()
  if fx and LPF.fx_float_open(E.tr, fx) then reaper.TrackFX_Show(E.tr, fx, 2) end
  local prev, was = E.prev, E.guid
  E.tr, E.addr, E.guid, E.prev = nil, nil, nil, nil
  reaper.SetExtState("nowundo_vl", "fx_edit", "", false)
  -- la page n'est rendue que si le Twister est encore sur la page d'edition (l'utilisateur a pu en changer)
  if restore ~= false and prev and S.fighter_page == VL.FX_EDIT_PAGE then VL.set_fighter_page(VL.tw_back_page(prev)) end
  if was then log("info", "editeur d'effet ferme") end
end

-- 9 dec. : instrument d'une entree (1er effet VSTi / CLAPi... de la piste, dans un container ou non ; jamais le tap)
function LPF.fx_find_instr(tr, list, depth)
  if not list then
    list = {}
    for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do list[#list + 1] = fx end
  end
  for _, fx in ipairs(list) do
    if LPF.fx_is_instr(tr, fx) and not VL.instr_is_tap(tr, fx) and not LPF.fx_kids(tr, fx) then return fx end
    local kids = (depth or 0) < 3 and LPF.fx_kids(tr, fx)
    if kids then local a = LPF.fx_find_instr(tr, kids, (depth or 0) + 1); if a then return a end end
  end
end
-- what = "slot" (kind, id, slot) | "send" (a = numero d'aux) | "inst" (id = entree) ; tw0 = page Twister avant l'appui
-- 10 dec. : « un seul effet edite » : ferme toutes les fenetres flottantes d'effet des pistes Dripsody (entrees, loopers, aux ; effets dans les containers
-- compris) sauf l'effet cible (tr_keep, addr_keep). Rien d'autre dans le projet n'est touche.
function VL.fx_close_floats(tr_keep, addr_keep)
  local tk = VL.resolve_tracks(false)
  local list = {}
  for _, t in pairs(tk.inputs or {}) do list[#list + 1] = t end
  for _, t in pairs(tk.loopers or {}) do list[#list + 1] = t end
  for sl = 1, NSLOT do local t = LPF.aux_track(sl); if t then list[#list + 1] = t end end
  local n = 0
  local function walk(tr, fxs)
    for _, fx in ipairs(fxs) do
      if not (tr == tr_keep and fx == addr_keep) and LPF.fx_float_open(tr, fx) then reaper.TrackFX_Show(tr, fx, 2); n = n + 1 end
      local kids = LPF.fx_kids(tr, fx)
      if kids then walk(tr, kids) end
    end
  end
  for _, tr in ipairs(list) do
    local top = {}
    for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do top[#top + 1] = fx end
    walk(tr, top)
  end
  pcall(VL.close_looper_windows)
  if n > 0 then log("info", "editeur d'effet : %d fenetre(s) d'effet fermee(s)", n) end
end
function VL.fx_editor(what, kind, id, slot, tw0, keep)
  if not (reaper and reaper.CountTracks) then return false end
  local tr, top, label
  if what == "inst" then
    tr = VL.resolve_tracks(false).inputs[id]
    top = tr and LPF.fx_find_instr(tr)
    label = "IN" .. tostring(id) .. " INST"
  elseif what == "send" then
    tr = LPF.aux_track(slot)
    top = tr and reaper.TrackFX_GetCount(tr) > 0 and 0 or nil
    label = "SEND " .. slot
  else
    local tk = VL.resolve_tracks(false)
    tr = (kind == "input") and tk.inputs[id] or tk.loopers[id]
    top = tr and LPF.fx_index_for_slot(tr, slot, kind == "looper")
    label = ((kind == "input") and ("IN" .. id) or ("L" .. id)) .. " FX" .. slot
  end
  if not (tr and top) then log("warn", "editeur d'effet : %s vide", label) return false end
  local fx = LPF.fx_inner(tr, top)
  local guid = reaper.TrackFX_GetFXGUID(tr, fx)
  if not guid then return false end
  local E = VL.FXED
  if E.guid == guid and keep then VL.set_fighter_page(VL.FX_EDIT_PAGE) return true end   -- go t11 : deja ouvert, on y revient
  if E.guid == guid then                         -- meme effet : 2e appui long = fermer
    VL.fx_editor_close()
    return true
  end
  if E.guid then                                 -- un seul effet edite a la fois (la page a rendre reste la 1re)
    local ofx = LPF.fxed_addr()
    if ofx and LPF.fx_float_open(E.tr, ofx) then reaper.TrackFX_Show(E.tr, ofx, 2) end
  end
  local prev = E.prev
  if not prev then
    prev = tw0 or S.fighter_page
    if prev == VL.FX_EDIT_PAGE then prev = 6 end
  end
  if keep then pcall(VL.fx_close_floats, tr, fx) end                          -- go t11 : un seul effet edite, les autres fenetres sont fermees
  if not LPF.fx_float_open(tr, fx) then reaper.TrackFX_Show(tr, fx, 3) end   -- 3 = fenetre flottante
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  nm = (nm or ""):gsub("^%w+:%s*", "")
  E.tr, E.addr, E.guid, E.prev, E.t_open = tr, fx, guid, prev, now()
  reaper.SetExtState("nowundo_vl", "fx_edit",
    reaper.GetTrackGUID(tr) .. "|" .. guid .. "|" .. ((label .. " : " .. nm):gsub("|", "/")), false)
  VL.set_fighter_page(VL.FX_EDIT_PAGE)
  log("info", "editeur d'effet : %s : %s (retour Twister page %d a la fermeture)", label, nm, prev)
  return true
end

-- 10 dec. (47) : rush « go t11 » = page d'edition de l'effet FOCUS (slot choisi sur la page Effets du Twister, VL.fx_slot) de la source choisie
-- (entree si la rangee du haut / la selection est sur une entree, sinon looper). Deja ouvert : on y revient sans le fermer.
function VL.fx_editor_focus()
  local E = VL.FXED
  local slot = VL.fx_slot()
  local on_in = (VL.sel_kind == "in") or (VL.sel_kind == nil and S.top_in)
  local row = on_in and S.fx.input[VL.sel_in()] or S.fx.looper[S.sel_looper]   -- 10 dec. : l'effet ACTIVE (allume) de la source ; plusieurs : le slot choisi s'il est allume, sinon le 1er allume
  if row and not row[slot] then for sl = 1, NSLOT do if row[sl] then slot = sl break end end end
  local fl = VL.fx_last                                  -- le dernier effet touche (rush fx2, pad, web...) sur CETTE source gagne
  if fl and fl.kind == (on_in and "input" or "looper") and fl.id == (on_in and VL.sel_in() or S.sel_looper) and S.fx_present[fl.kind][fl.id][fl.slot] then slot = fl.slot end
  local ok = on_in and VL.fx_editor("slot", "input", VL.sel_in(), slot, S.fighter_page, true)
             or (not on_in and VL.fx_editor("slot", "looper", S.sel_looper, slot, S.fighter_page, true))
  if not ok then log("warn", "go t11 : pas d'effet dans le slot %d de la source choisie", slot) end
  return ok
end

-- fenetre fermee a la main / effet supprime -> fin de l'edition, Twister rendu (appele par VL.tick, 6x / s)
function VL.fx_editor_tick(t)
  local E = VL.FXED
  if not E.guid or (t - E.t_chk) < 0.15 or (t - E.t_open) < 0.5 then return end
  E.t_chk = t
  local fx = LPF.fxed_addr()
  if not fx or not LPF.fx_float_open(E.tr, fx) then VL.fx_editor_close() end
end

-- compatibilite : bascule ouvre/ferme
function VL.toggle_looper_window(i)
  local tr, fx = looper_window_target(i)
  if tr and looper_window_is_open(tr, fx) then VL.close_looper_windows() else VL.open_looper_window(i) end
end

--------------------------------------------------------------------------
-- Synchronisation entre plusieurs fenetres (plusieurs instances du script)
-- Tout l'etat est partage (selection, groupes, routing, presets, launch...) SAUF la page affichee,
-- propre a chaque fenetre. Les actions envoyees aux loopers ne partent que de la fenetre ou l'on appuie.
--------------------------------------------------------------------------
local SYNC = { enabled = false, section = "nowundo_vl", rev = nil, last = "", id = "", n = 0 }

local function sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    return a < b
  end)
  return keys
end

local function ser(v)
  local tv = type(v)
  if tv == "number" then return math.type(v) == "integer" and tostring(v) or string.format("%.17g", v)
  elseif tv == "boolean" then return tostring(v)
  elseif tv == "string" then return string.format("%q", v)
  elseif tv == "table" then
    local parts = {}
    for _, k in ipairs(sorted_keys(v)) do parts[#parts + 1] = "[" .. ser(k) .. "]=" .. ser(v[k]) end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "nil"
end

local function snapshot()
  local snap = { _v = VL.VERSION }
  for k, v in pairs(S) do if k ~= "page" then snap[k] = v end end
  return ser(snap)
end

--------------------------------------------------------------------------
-- MODELE PERSISTANT : routing, effets actifs, groupes et presets sont sauves dans un fichier
-- a cote du script (nowundo_vl_model.txt) et recharges automatiquement au demarrage.
-- Sauvegarde automatique ~1 s apres le dernier changement. Reinitialiser : supprimer le fichier.
--------------------------------------------------------------------------
local MODEL = { file = "nowundo_vl_model.txt", last = nil, pending = nil, pending_t = 0, t = 0 }
do
  local info = debug.getinfo(1, "S")
  local dir = info and info.source and info.source:match("^@(.*[/\\])")
  if dir then MODEL.file = dir .. "nowundo_vl_model.txt" end
end

function LPF.model_matrix_ok(m, n, c)
  if type(m) ~= "table" then return false end
  for i = 1, n do
    local r = m[i]
    if type(r) ~= "table" then return false end
    for j = 1, c do if type(r[j]) ~= "boolean" then return false end end
  end
  return true
end
function LPF.model_routing_ok(r)
  return type(r) == "table" and LPF.model_matrix_ok(r.in_l, NIN, NLOOP) and LPF.model_matrix_ok(r.l_l, NLOOP, NLOOP)
end
function LPF.model_fx_ok(f)
  return type(f) == "table" and LPF.model_matrix_ok(f.input, NIN, NSLOT) and LPF.model_matrix_ok(f.looper, NLOOP, NSLOT)
end
function LPF.model_groups_ok(g)
  if type(g) ~= "table" then return false end
  for i = 1, NLOOP do
    if type(g[i]) ~= "number" or g[i] < 0 or g[i] > NGROUP then return false end
  end
  return true
end

function LPF.model_table()
  return { _m = 1, routing = S.routing, fx = S.fx, group_of = S.group_of, presets = S.presets }
end

-- 10 dec. : COPIES DE SECOURS du modele (nowundo_vl_model.bak1.txt .. bak5.txt, les plus recentes en premier) : une a chaque demarrage, puis toutes les 30 min
-- si le contenu a change. Une copie identique a la precedente n'est pas refaite (l'historique ne se remplit pas d'un meme etat).
function LPF.model_backup()
  local f = io.open(MODEL.file, "r")
  if not f then return end
  local txt = f:read("*a"); f:close()
  if not txt or txt == "" then return end
  local base = MODEL.file:gsub("%.txt$", "")
  local b1 = io.open(base .. ".bak1.txt", "r")
  if b1 then local o = b1:read("*a"); b1:close(); if o == txt then return end end
  for n = 5, 2, -1 do
    local src = io.open(base .. ".bak" .. (n - 1) .. ".txt", "r")
    if src then
      local d = src:read("*a"); src:close()
      local dst = io.open(base .. ".bak" .. n .. ".txt", "w")
      if dst then dst:write(d); dst:close() end
    end
  end
  local w = io.open(base .. ".bak1.txt", "w")
  if w then w:write(txt); w:close() end
end

function VL.model_load()
  local f = io.open(MODEL.file, "r")
  if not f then return false end
  local txt = f:read("*a"); f:close()
  pcall(LPF.model_backup)
  MODEL.bak_t = now()
  local chunk = load("return " .. txt, "vl_model", "t", {})
  local ok, t = false, nil
  if chunk then ok, t = pcall(chunk) end
  if not ok or type(t) ~= "table" or t._m ~= 1 then       -- fichier ILLISIBLE : on ne l'ecrase JAMAIS (avant : le 1er autosave le remplacait par l'etat vide)
    MODEL.protect = true
    log("warn", "modele illisible : %s (non ecrase ; copies de secours bak1..bak5)", MODEL.file)
    return false
  end
  if LPF.model_routing_ok(t.routing) then S.routing = { in_l = t.routing.in_l, l_l = t.routing.l_l } end
  if LPF.model_fx_ok(t.fx) then S.fx = { input = t.fx.input, looper = t.fx.looper } end
  if LPF.model_groups_ok(t.group_of) then
    for i = 1, NLOOP do S.group_of[i] = math.floor(t.group_of[i]) end
    S.sel_group = S.group_of[S.sel_looper] or 0
  end
  if type(t.presets) == "table" then
    local pr, pg = t.presets.routing, t.presets.group
    local function slots_ok(p, check)
      if type(p) ~= "table" or type(p.slots) ~= "table" or type(p.active) ~= "number" then return false end
      if p.active < 1 or p.active > NPRESET then return false end
      for n, d in pairs(p.slots) do
        if type(n) ~= "number" or n < 1 or n > NPRESET or not check(d) then return false end
      end
      return true
    end
    if slots_ok(pr, function(d) return type(d) == "table" and LPF.model_routing_ok(d.routing) and LPF.model_fx_ok(d.fx) end) then
      S.presets.routing = { active = math.floor(pr.active), slots = pr.slots }
    end
    if slots_ok(pg, LPF.model_groups_ok) then
      S.presets.group = { active = math.floor(pg.active), slots = pg.slots }
    end
  end
  MODEL.last = ser(LPF.model_table())
  log("info", "modele charge : %s", MODEL.file)
  return true
end

-- Appelee a chaque frame par le CONTROLEUR (jamais par le miroir) : ecrit quand l'etat est stable depuis 1 s.
function VL.model_autosave(t)
  if VL.mirror_mode or MODEL.protect then return end
  t = t or now()
  if t - MODEL.t < 0.5 then return end
  MODEL.t = t
  local txt = ser(LPF.model_table())
  if txt == MODEL.last then MODEL.pending = nil; return end
  if txt ~= MODEL.pending then MODEL.pending = txt; MODEL.pending_t = t; return end
  if t - MODEL.pending_t < 1.0 then return end
  if MODEL.bak_t and t - MODEL.bak_t > 1800 then MODEL.bak_t = t; pcall(LPF.model_backup) end
  local f = io.open(MODEL.file, "w")
  if f then
    f:write(txt); f:close()
    MODEL.last = txt; MODEL.pending = nil
    log("info", "modele sauve : %s", MODEL.file)
  end
end

function VL.sync_out(force)
  if not SYNC.enabled then return end
  -- Publier la page active uniquement depuis le controleur (pas depuis le miroir)
  if not VL.mirror_mode then
    reaper.SetExtState(SYNC.section, "active_page", tostring(S.page), false)
  end
  local snap = snapshot()
  if snap == SYNC.last and not force then return end
  SYNC.last = snap
  SYNC.n = SYNC.n + 1
  SYNC.rev = SYNC.id .. ":" .. SYNC.n
  reaper.SetExtState(SYNC.section, "state", snap, false)
  reaper.SetExtState(SYNC.section, "rev", SYNC.rev, false)
end

-- a appeler a chaque cycle : applique l'etat ecrit par une autre fenetre (renvoie true si charge)
function VL.sync_poll(force)
  if not SYNC.enabled then return false end
  local rev = reaper.GetExtState(SYNC.section, "rev")
  if rev == "" or (rev == SYNC.rev and not force) then return false end
  local f = load("return " .. reaper.GetExtState(SYNC.section, "state"), "vl_state", "t", {})
  if not f then return false end
  local ok, t = pcall(f)
  if not ok or type(t) ~= "table" or t._v ~= VL.VERSION then return false end
  t._v = nil
  for k, v in pairs(t) do S[k] = v end
  SYNC.rev = rev
  SYNC.last = snapshot()
  return true
end

function VL.sync_disable() SYNC.enabled = false end

function VL.sync_enable()
  math.randomseed(math.floor(now() * 1000000) % 2147483647)
  SYNC.id = string.format("%06x", math.random(0, 0xFFFFFF))
  SYNC.enabled = true
  if reaper.GetExtState(SYNC.section, "rev") ~= "" and VL.sync_poll(true) then
    log("info", "etat charge depuis une autre fenetre")
    pcall(VL.apply_routing)
  else
    VL.sync_out(true)
  end
end

--------------------------------------------------------------------------
-- Feedback nowundo -> etat miroir (phase 2)
--------------------------------------------------------------------------
function VL.update_looper_state(i, patch)
  for k, v in pairs(patch) do S.loopers[i][k] = v end
end

--------------------------------------------------------------------------
-- Rendu LED : l'etat decide, le profil hardware n'a qu'a afficher
--------------------------------------------------------------------------
local function armed_mode(action, args)
  local cur = armed_key(action, args, VL.targets())
  local other = false
  for _, a in ipairs(S.armed) do
    if a.action == action and a.args == args then
      if a.key == cur then return "armed" end
      other = true
    end
  end
  return other and "armed_other" or nil
end

-- cellule de matrice : fermee = idle, ouverte = on, ouverte dans une boucle de feedback = warn
local function cell_led(open, isfb, base)
  if not open then return base, "idle" end
  if isfb then return COL.feedback, "warn" end
  return base, "on"
end

-- etat LED d'un pad de la page Main (toggle allume, action armee, selecteur...) : aussi utilise par la couche Groups
main_state = function(b)
  local targets = VL.targets()
  local ref = S.loopers[ref_looper(targets)]
  local sh, mode = b.short, "idle"
  if sh.kind == "action" then
    local def = ACTIONS[sh.action]
    if sh.action == "stop_play" and ref and (math.floor((ref.qa or 0) / 32) % 2) == 1 then return "armed" end   -- 10 dec. : depart / arret arme (bascule EXCLU) en attente du point de synchro = clignote
    -- REC : rouge en enregistrement, orange en overdub, clignote en Wait Sync
    if sh.action == "rec_overdub" then
      local function rec_mode_for(L)
        if L.wait_sync or (math.floor((L.qa or 0) / 16) % 2) == 1 then return "armed" end   -- clignote : sorti du rec, sync pas encore atteinte / depart arme en attente du point de synchro
        if L.overdub then return "warn" end      -- orange : overdub
        if L.rec_led then return "on" end        -- rouge (couleur famille du pad) : rec
        return "idle"
      end
      -- Affiche UNIQUEMENT le looper de reference (selectionne), pas un agregat du groupe
      mode = rec_mode_for(ref)
      mode = armed_mode(sh.action, sh.args) or mode
      return mode
    end
    if sh.action == "part" then
      -- Main/Chorus/Bridge : allume si active, clignote si pending (attente fin de cycle)
      local want = sh.args
      if ref.pending_part and ref.target_part == want then mode = "armed"
      elseif ref.part == want and not ref.pending_part then mode = "on"
      else mode = "idle" end
      mode = armed_mode(sh.action, sh.args) or mode
      return mode
    end
    if def.kind == "toggle" and toggle_on(def.key, targets) then mode = "on"
    elseif def.kind == "select" and ref[def.key] == sh.args then mode = "on" end
    mode = armed_mode(sh.action, sh.args) or mode
  elseif sh.led then mode = sh.led() end
  return mode
end


-- 9 dec. (3) : LED du pad NORMAL / REVERSE / AUTO REV : orange = Auto Reverse, allume = Reverse, eteint = Normal
function VL.rev_led()
  local tg = VL.targets()
  local ref = S.loopers[ref_looper(tg)] or {}
  local mode = ref.pingpong and "warn" or (ref.rev and "on" or "idle")
  return armed_mode("reverse", nil) or armed_mode("auto_rev", nil) or mode
end

function VL.build_frame()
  local f, page = {}, S.page
  for row = 0, 8 do for col = 1, 9 do
    if not (row == 0 and col == 9) then f[row .. "," .. col] = { 0, "off" } end
  end end
  local function put(row, col, hex, mode) f[row .. "," .. col] = { hex or COL.default, mode } end
  local rgb = PAD_RGB[page]

  -- global : top row / groupes / pages
  -- Rangee du haut :
  --   edition des membres (maintien)  : membres verts, les autres attenues
  --   groupe actif et non vide        : membres verts ; looper selectionne = "cursor" (non membre) ou
  --                                     "member_cursor" (membre, clignote) ; les autres attenues
  --   sinon                           : looper selectionne allume
  local hg = held_group()
  local ag = (S.sel_group > 0 and #VL.group_members(S.sel_group) > 0) and S.sel_group or nil
  if S.top_in then                                   -- 27 nov. : mode ENTREES (meme logique d'affichage, groupes d'entrees)
    local sg = (S.sel_in_group > 0 and #VL.in_members(S.sel_in_group) > 0) and S.sel_in_group or nil
    for k = 1, NIN do
      local g = S.in_group_of[k] or 0
      local base = (g > 0) and GROUP_COL[g] or 0x99FF66   -- entree sans groupe : vert (loopers : jaune)
      if VL.in_is_midi(k) then base = 0x1EC8FF end                     -- 30 nov. : entree en mode MIDI = bleu ciel
      if VL.input_parent_cut and VL.input_parent_cut(k) then base = 0x2D5BFF end   -- in mute : bleu, comme la page 2
      local sel = VL.sel_in() == k and not S.kb_off      -- 30 nov. : re-tap = plus d'entree jouee par le clavier (pad eteint)
      if hg then put(0, k, base, (g == hg) and "on" or "idle")
      elseif sg then
        if g == sg then put(0, k, base, sel and "member_cursor" or "on") else put(0, k, base, sel and "cursor" or "idle") end
      else put(0, k, base, sel and "on" or "idle") end
    end
    ag, hg = nil, hg
  end
  for i = 1, (S.top_in and 0 or NLOOP) do
    local g = S.group_of[i]
    local base = (g > 0) and GROUP_COL[g] or rgb["0," .. i] or COL.looper   -- looper groupe : couleur de son groupe
    local sel = S.sel_looper == i and VL.sel_kind ~= "in"            -- une entree choisie (pad « inN ») : plus de looper selectionne
    if hg then
      put(0, i, base, (g == hg) and "on" or "idle")                     -- edition : membres du groupe edite en vif
    elseif ag then
      if g == ag then put(0, i, base, sel and "member_cursor" or "on")  -- groupe actif : membres en surbrillance
      else put(0, i, base, sel and "cursor" or "idle") end
    else
      put(0, i, base, sel and "on" or "idle")                           -- aucun groupe actif : membres attenues
    end
  end
  for g = 1, NGROUP do put(g, 9, GROUP_COL[g], ((hg or (S.top_in and S.sel_in_group or S.sel_group)) == g) and "on" or "idle") end
  for p = 1, NPAGE do put(NGROUP + p, 9, rgb[(NGROUP + p) .. ",9"] or COL.page, S.page == p and "on" or "idle") end

  if page == 1 then
    for key, b in pairs(BIND[1]) do
      local row, col = key:match("^(%d+),(%d+)$"); row, col = tonumber(row), tonumber(col)
      if row >= 1 and col <= 8 and row ~= 1 then
        local pd = VL.p1o_def(row, col)                  -- 9 dec. (soir) : pad perso = couleur du rush
        local hx = pd and (type(pd.hex) == "function" and pd.hex() or pd.hex) or nil
        if row == 2 and not hx then hx = VL.tw_row_hex(col) end          -- 9 dec. (soir) : couleurs des pads TW
        put(row, col, hx or rgb[key] or COL.default, main_state(b))
      end
    end
    -- Ligne 1 (sous selection) : statut live des 8 loopers
    for i = 1, NLOOP do
      local label, hex, mode = looper_status(i)
      put(1, i, hex, mode)
    end
  else
    local fb = LPF.compute_feedback()
    for row = 1, 8 do for col = 1, 8 do
      local base = rgb[row .. "," .. col] or COL.default
      if page == 2 then
        if row <= NIN then
          if VL.input_parent_cut(row) then
            -- entree sortie du parent : toute la rangee en bleu ; routes ouvertes = clignotent, fermees = bleu attenue
            put(row, col, 0x2D5BFF, S.routing.in_l[row][col] and "armed" or "idle")
          else
            put(row, col, cell_led(S.routing.in_l[row][col], fb["in_l:" .. row .. ":" .. col], VL.in_is_midi(row) and 0x1EC8FF or base))   -- 30 nov. : entree MIDI = bleu ciel
          end
        else put(row, col, base, "off") end
      elseif page == 3 then
        if row == col then put(row, col, base, "off")
        else put(row, col, cell_led(S.routing.l_l[row][col], fb["l_l:" .. row .. ":" .. col], base)) end
      else                                                         -- page 4 : couche courante
        local spec = cur_layer().cells[row .. "," .. col]
        if spec then put(row, col, type(spec.hex) == "function" and spec.hex() or spec.hex, spec.state()) else put(row, col, base, "off") end
      end
    end end
  end
  return f
end

--------------------------------------------------------------------------
-- Profils hardware : traduisent un etat semantique en ce que l'appareil sait afficher
--
--   etat          sens                                      RGB            3 couleurs (defaut)
--   off           pad inutilise / desactive                 noir           eteint
--   idle          disponible, inactif                       famille x 45%  rouge fixe  (ou eteint : idle = "off")
--   on            actif / selectionne / ouvert              famille x 100% vert fixe
--   warn          cellule ouverte dans une boucle feedback  orange         orange fixe
--   armed         action armee (Launch)                     clignote       orange clignotant
--   armed_other   armee pour d'autres cibles                clignote doux  orange fixe
--   cursor        looper selectionne, hors du groupe actif  famille 100%   orange fixe
--   member_cursor looper selectionne ET membre du groupe    vert clignote  vert clignotant
--   (un looper membre du groupe actif, non selectionne, est simplement "on" en vert)
--
-- Sur du materiel a 3 couleurs la luminosite n'existe pas : "idle" devient une couleur (ou rien),
-- et la teinte de famille (looper jaune, groupe vert...) est perdue : seul l'etat est conserve.
--------------------------------------------------------------------------
VL.profiles = {}

-- RGB complet (fenetre de test, Launchpad RGB...) : set_rgb(row, col, r, g, b)
function VL.profiles.rgb(set_rgb)
  return { caps = { native_blink = false },
    set_led = function(row, col, led)
      local r, g, b = hex_to_rgb(led.hex)
      local k = led.level
      set_rgb(row, col, math.floor(r * k + 0.5), math.floor(g * k + 0.5), math.floor(b * k + 0.5))
    end }
end

-- Palette fixe indexee (ex. Launchpad MK2) : palette = { {r, g, b, index}, ... } ; set_index(row, col, index)
-- opts.off_index (defaut 0). Un etat allume ne tombe jamais sur le noir : on prend la couleur allumee la plus proche.
function VL.profiles.palette(palette, set_index, opts)
  opts = opts or {}
  local off = opts.off_index or 0
  return { caps = { native_blink = opts.native_blink or false },
    set_led = function(row, col, led)
      if led.state == "off" or led.level <= 0 then set_index(row, col, off) return end
      local r, g, b = hex_to_rgb(led.hex)
      local lr, lg, lb = r * led.level, g * led.level, b * led.level
      local best, bd
      for _, e in ipairs(palette) do
        if e[1] + e[2] + e[3] > 0 then
          local d = (e[1] - lr) ^ 2 + (e[2] - lg) ^ 2 + (e[3] - lb) ^ 2
          if not bd or d < bd then best, bd = e[4], d end
        end
      end
      set_index(row, col, best)
    end }
end

-- 3 couleurs + clignotement (ex. QuNeo) : set(row, col, color, blink) avec color = "off"|"green"|"red"|"orange"
-- opts.idle = "off" : les pads inactifs restent eteints (sinon rouge fixe)
-- opts.map = { etat = { couleur, clignote } } : surcharge de la table ci-dessus
-- opts.native_blink = false : le materiel ne sait pas clignoter, le coeur envoie alors les phases
function VL.profiles.tricolor(set, opts)
  opts = opts or {}
  local map = {
    off         = { "off", false },
    idle        = { opts.idle == "off" and "off" or "red", false },
    on          = { "green", false },
    warn        = { "orange", false },
    armed       = { "orange", true },
    armed_other = { "orange", false },
    cursor      = { "orange", false },
    member_cursor = { "green", true },
  }
  if opts.map then for k, v in pairs(opts.map) do map[k] = v end end
  local native = opts.native_blink ~= false
  return { caps = { native_blink = native },
    set_led = function(row, col, led)
      local m = map[led.state] or map.off
      if not native and led.blinking and led.level <= 0.5 then set(row, col, "off", false) return end   -- phase eteinte
      set(row, col, m[1], native and m[2] or false)
    end }
end

local LEVEL = { off = 0.0, idle = 0.45, on = 1.0, warn = 1.0, cursor = 1.0 }   -- idle releve : etats inactifs lisibles (RGB)
-- etats clignotants : { niveau phase allumee, niveau phase eteinte }
local BLINK = { armed = { 1.0, 0.0 }, armed_other = { 0.8, 0.45 }, member_cursor = { 1.0, 0.45 } }

-- accepte un profil semantique (set_led) ou un profil RGB "historique" (set_pad(row, col, r, g, b))
function VL.attach_profile(profile)
  if not profile.set_led and profile.set_pad then profile = VL.profiles.rgb(profile.set_pad) end
  VL.profile = profile
  VL.last = {}
end

-- a appeler a chaque cycle (defer) ; n'envoie au profil que les pads dont l'affichage change
--------------------------------------------------------------------------
-- Publication vers le dashboard NowUndo (gmem "nowundo_sync")
-- Plage 6000+ (au-dela des blocs instances 1000..5800). Index = numero de looper 1..8 :
--   [BASE + i]      groupe du looper i (0 = aucun, 1..4)
--   [BASE + 10 + i] masque binaire des INPUTS qui entrent dans i  (bit k-1 = IN k)
--   [BASE + 20 + i] masque binaire des LOOPERS qui entrent dans i (bit a-1 = L a)
--   [BASE + 30 + i] masque binaire des slots FX actifs du looper i (bit s-1 = FX s)   (affichage 8 Waves)
-- Meme constante (dash_base) a reporter dans le JSFX dashboard.
--------------------------------------------------------------------------
local DASH = { base = 6000, last_sig = "", last_t = -1e9 }
function VL.dash_publish(force, t)
  if not (reaper and reaper.gmem_attach and reaper.gmem_write) then return end
  t = t or now()
  local gm, im, lm, fm = {}, {}, {}, {}
  for i = 1, NLOOP do
    gm[i] = S.group_of[i] or 0
    local f = 0
    for sl = 1, NSLOT do if S.fx.looper[i] and S.fx.looper[i][sl] then f = f | (1 << (sl - 1)) end end
    fm[i] = f
    local m = 0
    for k = 1, NIN do if S.routing.in_l[k][i] then m = m | (1 << (k - 1)) end end
    im[i] = m
    local l = 0
    for a = 1, NLOOP do if a ~= i and S.routing.l_l[a][i] then l = l | (1 << (a - 1)) end end
    lm[i] = l
  end
  local xm = {}                            -- V3.27 : masque des slots FX actifs de chaque ENTREE (gmem 6040+n, rushes "in1 fx 2")
  for k = 1, NIN do
    local f = 0
    for sl = 1, NSLOT do if S.fx.input[k] and S.fx.input[k][sl] then f = f | (1 << (sl - 1)) end end
    xm[k] = f + (VL.input_muted(k) and 1000 or 0)                          -- + 1000 = entree mute (rush "in1 mute")
  end
  local sig = table.concat(gm, ",") .. "|" .. table.concat(im, ",") .. "|" .. table.concat(lm, ",") .. "|" .. table.concat(fm, ",") .. "|" .. table.concat(xm, ",")
  if not force and sig == DASH.last_sig and (t - DASH.last_t) < 1.0 then return end   -- changement, ou rafraichissement 1 Hz
  DASH.last_sig, DASH.last_t = sig, t
  reaper.gmem_attach("nowundo_sync")
  for i = 1, NLOOP do
    reaper.gmem_write(DASH.base + i, gm[i])
    reaper.gmem_write(DASH.base + 10 + i, im[i])
    reaper.gmem_write(DASH.base + 20 + i, lm[i])
    reaper.gmem_write(DASH.base + 30 + i, fm[i])
  end
  for k = 1, NIN do reaper.gmem_write(DASH.base + 40 + k, xm[k] % 1000); reaper.gmem_write(DASH.base + 50 + k, xm[k] >= 1000 and 1 or 0) end
end
-- V3.27 : selection pour le clavier MIDI des loopers : gmem 6060 = masque (bit i-1 = looper i selectionne ou dans le
-- groupe du looper selectionne), 6061 = heure (le JSFX accepte tout si le Launchpad ne publie plus depuis 3 s).
function VL.sel_publish(t)
  if VL.mirror_mode or not (reaper and reaper.gmem_attach and reaper.gmem_write) then return end
  local sl = S.sel_looper or 1
  local g = S.group_of[sl] or 0
  local m = 0
  for i = 1, NLOOP do
    if i == sl or (g > 0 and (S.group_of[i] or 0) == g) then m = m | (1 << (i - 1)) end
  end
  reaper.gmem_attach("nowundo_sync")
  reaper.gmem_write(DASH.base + 60, m)
  reaper.gmem_write(DASH.base + 61, t or now())
end

-- Pedal Board : commandes de selection de looper (ExtState "NowUndo_Pedal/lp_cmd" = ts \t nom \t arg)
local pedal_cmd_ts = nil
function LPF.pedal_poll_cmd()
  if not (reaper and reaper.GetExtState) then return end
  local raw = reaper.GetExtState("NowUndo_Pedal", "lp_cmd")
  local ts, name, arg = raw:match("^([^\t]*)\t([^\t]*)\t?([^\t]*)")
  ts = tonumber(ts)
  if not ts then pedal_cmd_ts = pedal_cmd_ts or 0 return end
  if pedal_cmd_ts == nil then pedal_cmd_ts = ts return end     -- 1er passage : ignore une commande deja ancienne
  if ts <= pedal_cmd_ts then return end
  pedal_cmd_ts = ts
  if name == "next_looper" then VL.step_looper(1)
  elseif name == "prev_looper" then VL.step_looper(-1)
  elseif name == "select_looper" and tonumber(arg) then VL.select_looper(math.floor(tonumber(arg)))
  elseif name == "trigger" and arg ~= "" then VL.trigger(arg)
  elseif name == "excl_toggle" then VL.excl_toggle()
  elseif name == "excl_super_toggle" then VL.excl_super_toggle()
  elseif name == "drop_group" then VL.drop_group()
  elseif name == "sync_toggle" then VL.sync_toggle(false)
  elseif name == "sync_toggle_all" then VL.sync_toggle(true) end
end


--------------------------------------------------------------------------
-- Remote web (NowUndo.html) + QR code d'accès
-- ExtState section "nowundo_vl" :
--   web_frame / web_labels / web_meta / web_status / web_tick / web_cmd
--------------------------------------------------------------------------
local WEB = {
  section = "nowundo_vl",
  last_frame = "",
  last_labels = "",
  last_meta = "",
  last_status = "",
  last_pub = 0,
  last_lbl = 0,
  last_cmd = "",
  acks = {},      -- web v3.9 : dernier numero traite par page web (sid)
  page = nil,     -- web v4.1 : page affichee sur la page web, independante de la fenetre / du Launchpad physique
}
-- Execute f avec la page WEB comme page courante, puis rend sa page au Launchpad. Un changement de page fait
-- pendant f (bouton PAGE du web) ne change que la page web.
function VL.web_with_page(f)
  local real = S.page
  S.page = WEB.page or real
  local ok, err = pcall(f)
  WEB.page = S.page
  S.page = real
  if not VL.mirror_mode and reaper and reaper.SetExtState then
    reaper.SetExtState("nowundo_vl", "active_page", tostring(real), false)
  end
  if not ok then error(err, 0) end
end
local WEB_STATE_CODE = {
  off = "o", idle = "i", on = "n", warn = "w",
  armed = "a", armed_other = "x", cursor = "c", member_cursor = "m",
}

function VL.remote_guess_lan_ip()
  -- 1) Surcharge manuelle (optionnelle)
  local manual = reaper.GetExtState("nowundo_vl", "lan_ip")
  if manual and manual ~= "" and manual ~= "127.0.0.1" then return manual end

  -- 2) Cache court (évite de relancer un shell à chaque clic QR)
  local cached = reaper.GetExtState("nowundo_vl", "lan_ip_auto")
  local cached_t = tonumber(reaper.GetExtState("nowundo_vl", "lan_ip_auto_t")) or 0
  local nowt = reaper.time_precise and reaper.time_precise() or os.clock()
  if cached and cached ~= "" and cached ~= "127.0.0.1" and (nowt - cached_t) < 300 then
    return cached
  end

  local function is_private(ip)
    if not ip or ip == "" or ip == "127.0.0.1" or ip == "0.0.0.0" then return false end
    if ip:match("^192%.168%.") then return true end
    if ip:match("^10%.") then return true end
    local a, b = ip:match("^172%.(%d+)%.")
    if a then a = tonumber(a); if a and a >= 16 and a <= 31 then return true end end
    return false
  end

  local function pick_best(text)
    if not text then return nil end
    local best
    for ip in text:gmatch("(%d+%.%d+%.%d+%.%d+)") do
      if is_private(ip) then
        if ip:match("^192%.168%.") then return ip end -- priorité Wi‑Fi/LAN classique
        best = best or ip
      end
    end
    return best
  end

  -- 3) LuaSocket (si chargé)
  if socket and socket.udp then
    local ok, ip = pcall(function()
      local u = socket.udp()
      u:setpeername("1.1.1.1", 80)
      local ip = u:getsockname()
      u:close()
      return ip
    end)
    if ok and is_private(ip) then
      reaper.SetExtState("nowundo_vl", "lan_ip_auto", ip, false)
      reaper.SetExtState("nowundo_vl", "lan_ip_auto_t", string.format("%.0f", nowt), false)
      return ip
    end
  end

  -- 4) Détection OS via shell → fichier temporaire
  local tmp = (reaper.GetResourcePath() or ".") .. "/nowundo_lan_ip.txt"
  local osname = reaper.GetOS() or ""
  local cmd
  if osname:match("Win") then
    -- ipconfig : simple et toujours dispo ; on parse les IPv4 privées
    cmd = 'cmd.exe /C ipconfig > "' .. tmp:gsub("/", "\\") .. '" 2>nul'
  elseif osname:match("OSX") or osname:match("mac") then
    cmd = '(ipconfig getifaddr en0 || ipconfig getifaddr en1 || route -n get default 2>/dev/null | awk \'/interface:/{print $2}\' | head -1 | xargs -I{} ipconfig getifaddr {}) > "' .. tmp .. '" 2>/dev/null'
  else
    cmd = '(hostname -I 2>/dev/null || ip -4 route get 1.1.1.1 2>/dev/null | awk \'{for(i=1;i<=NF;i++) if($i=="src"){print $(i+1); exit}}\') > "' .. tmp .. '" 2>/dev/null'
  end

  pcall(function()
    if reaper.ExecProcess then
      reaper.ExecProcess(cmd, 3000)
    else
      os.execute(cmd)
    end
  end)

  local ip
  local f = io.open(tmp, "r")
  if f then
    local body = f:read("*a") or ""
    f:close()
    pcall(os.remove, tmp)
    ip = pick_best(body)
  end

  if ip then
    reaper.SetExtState("nowundo_vl", "lan_ip_auto", ip, false)
    reaper.SetExtState("nowundo_vl", "lan_ip_auto_t", string.format("%.0f", nowt), false)
    return ip
  end

  return "127.0.0.1"
end

function VL.remote_web_port()
  local p = tonumber(reaper.GetExtState("nowundo_vl", "web_port"))
  if p and p > 0 and p < 65536 then return math.floor(p) end
  return 8080
end

function VL.remote_open_url(url)
  if not url or url == "" then return end
  if reaper.CF_ShellExecute then
    reaper.CF_ShellExecute(url)
    return
  end
  local osname = reaper.GetOS() or ""
  if osname:match("Win") then
    reaper.ExecProcess('cmd.exe /C start "" "' .. url:gsub('"', "") .. '"', -1)
  elseif osname:match("OSX") or osname:match("mac") then
    os.execute('open "' .. url:gsub('"', '\\"') .. '"')
  else
    os.execute('xdg-open "' .. url:gsub('"', '\\"') .. '" &')
  end
end

function VL.remote_show_qr()
  local ip = VL.remote_guess_lan_ip()
  local port = VL.remote_web_port()
  -- ?v=<horodatage> : adresse unique a chaque QR -> le telephone recharge la page au lieu de garder une ancienne copie en cache
  local remote_url = string.format("http://%s:%d/NowUndo.html?v=%d", ip, port, math.floor(os.time()))
  local enc = remote_url:gsub("([^%w%-_.~])", function(c)
    return string.format("%%%02X", string.byte(c))
  end)
  local qr_url = string.format("http://127.0.0.1:%d/NowUndo_QR.html?u=%s", port, enc)
  VL.remote_open_url(qr_url)
  log("info", "QR Remote : %s", remote_url)
end

function VL.web_publish(t)
  if not (reaper and reaper.SetExtState) then return end
  t = t or now()
  if t - WEB.last_pub < 0.05 then return end   -- ~20 Hz max
  WEB.last_pub = t

  local frame
  VL.web_with_page(function() frame = VL.build_frame() end)
  local parts = {}
  for key, v in pairs(frame) do
    local hex, state = v[1] or 0, v[2] or "off"
    local code = WEB_STATE_CODE[state] or "o"
    parts[#parts + 1] = string.format("%s:%06X:%s", key, hex & 0xFFFFFF, code)
  end
  table.sort(parts)
  local frame_s = table.concat(parts, "|")
  if frame_s ~= WEB.last_frame or reaper.GetExtState(WEB.section, "web_frame") ~= frame_s then
    WEB.last_frame = frame_s
    reaper.SetExtState(WEB.section, "web_frame", frame_s, false)
  end

  -- labels ~3 Hz
  if t - WEB.last_lbl > 0.35 then
    WEB.last_lbl = t
    local labs = {}
    for row = 0, 8 do
      for col = 1, 9 do
        if not (row == 0 and col == 9) then
          local lab = VL.pad_label(WEB.page or S.page, row, col)
          if lab and lab ~= "" then
            lab = tostring(lab):gsub("|", "¦"):gsub(":", "⁚")
            labs[#labs + 1] = row .. "," .. col .. ":" .. lab
          end
        end
      end
    end
    table.sort(labs)
    local lab_s = table.concat(labs, "|")
    if lab_s ~= WEB.last_labels or reaper.GetExtState(WEB.section, "web_labels") ~= lab_s then
      WEB.last_labels = lab_s
      reaper.SetExtState(WEB.section, "web_labels", lab_s, false)
    end
  end

  -- meta
  local layers = {}
  if VL.layers then
    for _, l in ipairs(VL.layers()) do
      layers[#layers + 1] = l.id .. "=" .. (l.name or l.id)
    end
  end
  local hg = held_group and held_group() or 0
  local bands = {}                                   -- 27 nov. : barres toggle / gate des pads de rushes
  for row = 1, 8 do for col = 1, 8 do
    local b = VL.cell_band(WEB.page or S.page, row, col)
    if b then bands[#bands + 1] = row .. "," .. col .. b end
  end end
  local meta = string.format("page=%d;layer=%s;hold=%d;layers=%s;band=%s",
    WEB.page or S.page or 1,
    tostring(S.p4_layer or "fx"),
    tonumber(hg) or 0,
    table.concat(layers, ","), table.concat(bands, "."))
  if meta ~= WEB.last_meta or reaper.GetExtState(WEB.section, "web_meta") ~= meta then
    WEB.last_meta = meta
    reaper.SetExtState(WEB.section, "web_meta", meta, false)
  end

  local st = VL.status and VL.status() or ""
  if st ~= WEB.last_status then
    WEB.last_status = st
    reaper.SetExtState(WEB.section, "web_status", st, false)
  end

  reaper.SetExtState(WEB.section, "web_tick", string.format("%.3f", t), false)
end

function VL.web_poll_cmd()
  if not (reaper and reaper.GetExtState) then return end
  local raw = reaper.GetExtState(WEB.section, "web_cmd")
  if not raw or raw == "" then return end
  -- web v3.9 : "@sid;#n:cmd;#n:cmd..." = commandes numerotees, renvoyees par la page tant qu'elles ne sont
  -- pas acquittees (web_ack) -> plus de commande perdue quand la page ecrit plus vite qu'on ne lit.
  local sid = raw:match("^@([%w]+);")
  if not sid then
    if raw == WEB.last_cmd then return end   -- ancien format
    WEB.last_cmd = raw
  end
  reaper.SetExtState(WEB.section, "web_cmd", "", false)

  local t = now()
  local acked = sid and (WEB.acks[sid] or 0) or 0
  VL.web_with_page(function()
  for item in raw:gmatch("[^;]+") do
    local cmd = item
    if sid then
      local n, c = item:match("^#(%d+):(.*)$")
      n = tonumber(n)
      if n and n > acked then acked = n; cmd = c else cmd = nil end
    end
    local op, a, b
    if cmd then op, a, b = cmd:match("^(%w+),?([^,]*),?(.*)$") end
    if not op then
      -- ignore
    elseif op == "P" then
      local row, col = tonumber(a), tonumber(b)
      if row and col then VL.on_pad_pressed(row, col, t) end
    elseif op == "R" then
      local row, col = tonumber(a), tonumber(b)
      if row and col then VL.on_pad_released(row, col, t) end
    elseif op == "D" then
      local row, col = tonumber(a), tonumber(b)
      if row and col and VL.on_pad_dragged then VL.on_pad_dragged(row, col) end
    elseif op == "H" then
      local on = (a == "1")
      if VL.set_virtual_hold then VL.set_virtual_hold(on) end
    elseif op == "L" and a and a ~= "" then
      if VL.set_layer then VL.set_layer(a) end
    elseif op == "PAGE" and tonumber(a) then
      if VL.set_page then VL.set_page(tonumber(a)) end
    elseif (op == "LP" or op == "LR") and tonumber(a) then   -- 10 dec. : bouton L1..L8 du Dashboard = vrai pad LOOPER du haut (chord de groupe, GROUP tenu, HOLD)
      local i = math.floor(tonumber(a))
      if i >= 1 and i <= NLOOP then
        if op == "LP" then VL.top_looper_press(i) else VL.top_looper_release(i) end
      end
    elseif op == "INSEL" and tonumber(a) then       -- 10 dec. : bouton I1..I8 du Dashboard = selection d entree
      local k = math.floor(tonumber(a))
      if k >= 1 and k <= NIN then VL.select_input(k) end
    elseif op == "SEL" and tonumber(a) then         -- web v4.0 : appeler un looper (onglet Loopers) le selectionne ici
      local i = math.floor(tonumber(a))
      if i >= 1 and i <= NLOOP and S.sel_looper ~= i then VL.select_looper(i) end
    elseif op == "ACT" and b == "drop_group" then             -- bouton DROP de l'onglet Loopers : groupe actif
      VL.drop_group()
    elseif op == "ACT" and tonumber(a) and ACTIONS[b] then   -- ACT,looper,action : bouton de l'onglet Loopers
      local i = math.floor(tonumber(a))                      -- = meme chemin qu'un pad (groupe, etats, page Twister)
      if i >= 1 and i <= NLOOP then
        if S.sel_looper ~= i then VL.select_looper(i) end
        VL.trigger(b)
      end
    end
  end
  end)
  if sid then
    WEB.acks[sid] = acked
    local parts = {}
    for k, v in pairs(WEB.acks) do parts[#parts + 1] = k .. ":" .. v end
    if #parts > 8 then WEB.acks = { [sid] = acked }; parts = { sid .. ":" .. acked } end
    reaper.SetExtState(WEB.section, "web_ack", table.concat(parts, ","), false)
  end
  if VL.sync_out then VL.sync_out() end
end

-- B2 : au Play de REAPER (pas en enregistrement), le curseur saute d'au plus une demi-mesure pour que la grille du projet
-- tombe en phase avec l'horloge du looper maitre (qui tourne en permanence, transport arrete ou non).
-- Desactivable : ExtState NowUndo_Clock / align = "0".
function VL.align_reaper(minjump)
  reaper.gmem_attach(GMEM_NAME)
  local o
  for p = 0, 2 do
    if (reaper.gmem_read(p * 10) or 0) == 1 and (reaper.gmem_read(p * 10 + 2) or 0) > 0 then o = p * 10 break end
  end
  if not o then return end                                   -- pas de looper maitre (ou synchro Host) : rien a faire
  local ph = reaper.gmem_read(o + 3) or 0
  local sr = 48000
  if reaper.GetAudioDeviceInfo then local _, v = reaper.GetAudioDeviceInfo("SRATE", ""); sr = tonumber(v) or sr end
  local X = reaper.GetPlayPosition2()
  local _, meas = reaper.TimeMap2_timeToBeats(0, X)
  meas = math.floor(tonumber(meas) or 0)
  local B = reaper.TimeMap2_beatsToTime(0, 0, meas)
  local M = reaper.TimeMap2_beatsToTime(0, 0, meas + 1) - B
  if not M or M <= 0 then return end
  local P = B + ((ph / sr) % M)
  if P - X > M / 2 then P = P - M elseif X - P > M / 2 then P = P + M end
  if P < 0 then P = P + M end
  if minjump and math.abs(P - X) < minjump then return end   -- 5 dec. : deja cale (tempo x2) : pas de saut inutile
  reaper.SetEditCurPos2(0, P, false, true)
  log("info", "Play REAPER cale sur l'horloge des loopers (%.3f s -> %.3f s)", X, P)
end

-- 6 dec. : PLAY CALE (remplace le recalage du curseur au Play, qui faisait partir REAPER au milieu d'une mesure) : Play de
-- REAPER avec une boucle maitre -> REAPER s'arrete, le curseur revient au DEBUT DE SA MESURE (0 si on est a 0) et REAPER repart
-- au prochain temps 1 de la boucle (attente < 1 mesure ; la boucle fait un nombre entier de mesures au tempo de l'Auto-Tempo).
-- Deja sur un temps 1 (< 30 ms) : pas d'arret. Sans boucle maitre : Play normal. Desactivable : ExtState NowUndo_Clock / align = "0".
local function vl_master_off()
  reaper.gmem_attach(GMEM_NAME)
  for p = 0, 2 do
    if (reaper.gmem_read(p * 10) or 0) == 1 and (reaper.gmem_read(p * 10 + 2) or 0) > 0 then return p * 10 end
  end
end
local function vl_srate()
  local sr = 48000
  if reaper.GetAudioDeviceInfo then local _, v = reaper.GetAudioDeviceInfo("SRATE", ""); sr = tonumber(v) or sr end
  return sr
end
-- 6 dec. : diagnostic horloge, sans message : Dripsody_clock_diag.txt (dossier de REAPER), vide au demarrage du script, 3000 lignes au plus
local function cdiag(fmt, ...)
  if VL_TEST or not (reaper.GetResourcePath and io and io.open) then return end
  local ok, msg = pcall(string.format, fmt, ...)
  if not ok then msg = tostring(fmt) end
  VL._cd_n = (VL._cd_n or 0) + 1
  local fresh = VL._cd_n == 1 or VL._cd_n > 3000
  if VL._cd_n > 3000 then VL._cd_n = 1 end
  local f = io.open(reaper.GetResourcePath() .. "/Dripsody_clock_diag.txt", fresh and "w" or "a")
  if not f then return end
  if fresh then f:write("Dripsody - diagnostic horloge (Launchpad " .. tostring(VL.BUILD) .. ")\n") end
  f:write(string.format("%.3f  %s\n", now(), msg))
  f:close()
end
VL.cdiag = cdiag
-- etat de la boucle maitre pour le diagnostic : longueur (s), phase (s), longueur en temps au tempo de REAPER
local function vl_loopinfo(o, sr)
  local len, ph = (reaper.gmem_read(o + 2) or 0) / sr, (reaper.gmem_read(o + 3) or 0) / sr
  local bpm = reaper.Master_GetTempo and reaper.Master_GetTempo() or 0
  return string.format("boucle %.4f s, phase %.4f s, = %.3f temps a %.3f BPM, AUTO-SYNC %s", len, ph, len * bpm / 60, bpm,
    (reaper.gmem_read(95) or 0) == 1 and "ON" or "OFF")
end
-- debut et longueur (s) de la mesure de REAPER qui contient le temps X
local function vl_measure(X)
  local _, meas = reaper.TimeMap2_timeToBeats(0, X)
  meas = math.floor(tonumber(meas) or 0)
  local B = reaper.TimeMap2_beatsToTime(0, 0, meas)
  local M = reaper.TimeMap2_beatsToTime(0, 0, meas + 1) - B
  return B, M
end
function VL.pq_arm(X, playing)
  local o = vl_master_off()
  if not o then return false end
  local B, M = vl_measure(X)
  if not M or M <= 0 then return false end
  local sr = vl_srate()
  local pin = ((reaper.gmem_read(o + 3) or 0) / sr) % M          -- temps ecoule dans la mesure de la boucle
  cdiag("PLAY (%s) : position %.4f s, mesure de REAPER %.4f s (longueur %.4f s), phase dans la mesure %.4f s | %s",
    playing and "a la main" or "Auto-Tempo", X, B, M, pin, vl_loopinfo(o, sr))
  if pin < 0.03 then                                             -- deja sur un temps 1 : on cale sans arreter
    reaper.SetEditCurPos2(0, B + pin, false, playing)
    if not playing and reaper.CSurf_OnPlay then VL._ps_play = true; VL._own_play = now(); reaper.CSurf_OnPlay() end
    log("info", "Play cale : depart mesure %.3f s (sur le temps 1)", B)
    return true
  end
  if playing and reaper.CSurf_OnStop then reaper.CSurf_OnStop() end
  reaper.SetEditCurPos2(0, B, false, false)
  VL._pq = { B = B, M = M, o = o, sr = sr, pin = pin, t0 = now() }
  log("info", "Play cale : attente du prochain temps 1 de la boucle (%.2f s), depart mesure %.3f s", M - pin, B)
  return true
end
function VL.pq_tick(t)
  local Q = VL._pq
  if not Q then return end
  local ps = reaper.GetPlayState() or 0
  if (ps & 1) == 1 and t - Q.t0 > 0.25 then VL._pq = nil return end   -- relance a la main entre-temps (pas l'arret en cours)
  local pin, ok = 0, true
  if (reaper.gmem_read(Q.o) or 0) == 1 and (reaper.gmem_read(Q.o + 2) or 0) > 0 then
    pin = ((reaper.gmem_read(Q.o + 3) or 0) / Q.sr) % Q.M
    ok = pin < Q.pin                                             -- la mesure de la boucle vient de repartir
    Q.pin = pin
  end
  if ok or t - Q.t0 > 2 * Q.M + 1 then
    VL._pq = nil
    reaper.SetEditCurPos2(0, Q.B + (ok and pin < Q.M / 2 and pin or 0), false, false)
    VL._ps_play = true; VL._own_play = now()                     -- notre Play : pas de nouveau calage
    if reaper.CSurf_OnPlay then reaper.CSurf_OnPlay() end
    log("info", "Play cale : REAPER repart (%.3f s)", Q.B + pin)
    cdiag("  depart cale : curseur %.4f s (%s, phase dans la mesure %.4f s, attente %.3f s) | %s", Q.B + (ok and pin < Q.M / 2 and pin or 0),
      ok and "temps 1 de la boucle" or "secours", pin, t - Q.t0, vl_loopinfo(Q.o, Q.sr))
  end
end

-- 6 dec. : REAPER SUIT LA BOUCLE MAITRE : en lecture (pas en enregistrement), AUTO-SYNC ON (tempo de REAPER = celui de la boucle),
-- toutes les 0,5 s : ecart entre la position de REAPER dans son temps et la phase de la boucle dans un temps (la boucle fait un
-- nombre entier de temps) ; au-dela de 15 ms, REAPER est recale d'un petit saut. GetPlayPosition2 = bloc en cours de traitement,
-- comme la phase publiee par le looper. Desactivable avec le Play cale : ExtState NowUndo_Clock / align = "0".
function VL.lock_tick(t)
  if VL._pq or t - (VL._lk_t or 0) < 0.5 or t - (VL._own_play or -10) < 1 then return end
  VL._lk_t = t
  local ps = reaper.GetPlayState() or 0
  if (ps & 1) == 0 or (ps & 4) ~= 0 then return end
  if reaper.GetExtState("NowUndo_Clock", "align") == "0" then return end
  local o = vl_master_off()
  if not o or (reaper.gmem_read(95) or 0) ~= 1 then return end
  local bpm = reaper.Master_GetTempo and reaper.Master_GetTempo() or 0
  if bpm < 20 then return end
  local Bt = 60 / bpm
  local sr = vl_srate()
  local X = reaper.GetPlayPosition2()
  -- 6 dec. (ck2) : calage sur la MESURE (avant : dans le temps seulement -> une croche = un demi-temps d'ecart pouvait etre
  -- recale du mauvais cote, et un temps entier de decalage n'etait jamais vu). Position de la boucle dans la mesure = (cycles x
  -- temps par boucle + phase) modulo la mesure ; position de REAPER = depuis le debut de sa mesure.
  local L = (reaper.gmem_read(o + 2) or 0) / sr
  if L <= 0 then return end
  local nb = math.floor((reaper.gmem_read(918) or 0) + 0.5)
  if o ~= 0 or nb < 1 then nb = math.max(1, math.floor(L / Bt + 0.5)) end
  local B, M = vl_measure(X)
  if not M or M <= 0 then return end
  local cyc = reaper.gmem_read(o + 4) or 0
  local lbeat = cyc * nb + ((reaper.gmem_read(o + 3) or 0) / sr) / L * nb
  local pl = (lbeat * Bt) % M
  local pr = (X - B) % M
  local err = pr - pl
  if err > M / 2 then err = err - M elseif err < -M / 2 then err = err + M end
  if math.abs(L - nb * Bt) > 0.003 and t - (VL._lk_tw or -10) > 10 then
    VL._lk_tw = t
    cdiag("ATTENTION tempo : boucle %.4f s = %d temps a %.3f BPM, REAPER %.3f BPM (%.1f ms d'ecart par boucle)", L, nb, nb * 60 / L, bpm, (L - nb * Bt) * 1000)
  end
  -- 6 dec. (ck1) : seuil 40 ms et au plus un recalage toutes les 5 s (un ecart constant ~18 ms vu chez l'utilisateur = sans doute
  -- la mesure elle-meme : on ne saute plus pour si peu) ; chaque mesure va dans Dripsody_clock_diag.txt
  local fix = math.abs(err) > 0.04 and t - (VL._lk_fix or -10) > 5
  -- 6 dec. (pf1) : une ligne seulement si l'ecart change (> 2 ms), s'il y a un recalage, ou toutes les 10 s (moins d'ecritures disque)
  if fix or math.abs(err - (VL._lk_le or 99)) > 0.002 or t - (VL._lk_lt or -99) > 10 then
  VL._lk_le = err; VL._lk_lt = t
  cdiag("ecart REAPER - boucle : %+.1f ms (REAPER %.4f s, dans la mesure %.4f / boucle %.4f, mesure %.4f s)%s", err * 1000, X, pr, pl, M, fix and "  -> RECALE" or "")
  end
  if fix then
    reaper.SetEditCurPos2(0, X - err, false, true)
    VL._own_play = t; VL._lk_fix = t
    log("info", "REAPER recale sur la boucle maitre (ecart %.1f ms)", err * 1000)
  end
end

-- 6 dec. (dr1) : BATTEUR EN RETARD D'UNE CROCHE : REAPER calcule a l'avance (~200 ms, « anticipative FX ») les pistes non armees ;
-- le batteur y lit la phase de la boucle « maintenant » (loopers armes = temps reel) mais son son sort ~200 ms plus tard.
-- Toutes les 3 s : piste qui contient « Dripsody Drummer » (et les pistes ou elle envoie) -> I_PERFFLAGS bit 2 (pas de FX
-- anticipatif), une seule fois par piste (si l'utilisateur le remet, on ne le refait qu'au prochain lancement du script).
function VL.drum_tick(t)
  if VL.mirror_mode or t - (VL._dr_t or 0) < 3 then return end
  VL._dr_t = t
  VL._dr_done = VL._dr_done or {}
  local function fix(tr, why)
    local g = reaper.GetTrackGUID(tr)
    if VL._dr_done[g] then return end
    VL._dr_done[g] = true
    local pf = math.floor(reaper.GetMediaTrackInfo_Value(tr, "I_PERFFLAGS") or 0)
    if pf & 2 == 0 then
      reaper.SetMediaTrackInfo_Value(tr, "I_PERFFLAGS", pf | 2)
      local _, nm = reaper.GetTrackName(tr)
      log("info", "Batteur : FX anticipatif coupe sur la piste %s (%s)", tostring(nm), why)
      cdiag("Batteur : FX anticipatif coupe sur la piste %s (%s, flags %d -> %d)", tostring(nm), why, pf, pf | 2)
    end
  end
  -- 7 dec. : le batteur peut etre DANS un container (imbrique aussi) : on parcourt tous les FX adressables de la piste
  local function fxall(tr)
    local out = {}
    local function walk(idx, depth)
      out[#out + 1] = idx
      if depth > 8 or not reaper.TrackFX_GetNamedConfigParm then return end
      local ok, cc = reaper.TrackFX_GetNamedConfigParm(tr, idx, "container_count")
      for j = 0, ((ok and tonumber(cc)) or 0) - 1 do
        local ok2, ci = reaper.TrackFX_GetNamedConfigParm(tr, idx, "container_item." .. j)
        if ok2 and tonumber(ci) then walk(tonumber(ci), depth + 1) end
      end
    end
    for f = 0, reaper.TrackFX_GetCount(tr) - 1 do walk(f, 0) end
    return out
  end
  for i = 0, reaper.CountTracks(0) - 1 do
    local tr = reaper.GetTrack(0, i)
    for _, k in ipairs(fxall(tr)) do
      local _, nm = reaper.TrackFX_GetFXName(tr, k, "")
      if nm and (nm:find("Dripsody Drummer", 1, true) or nm:find("NU_Drummer", 1, true)) then
        fix(tr, "batteur")
        for s = 0, reaper.GetTrackNumSends(tr, 0) - 1 do
          local d = reaper.GetTrackSendInfo_Value(tr, 0, s, "P_DESTTRACK")
          if d then fix(d, "recoit le batteur") end
        end
        break
      end
    end
  end
end

-- 5 dec. : TEMPO x2 / /2 (rushes « xtpo » / « /tpo ») : l'Auto-Tempo a pu choisir le double ou la moitie du bon tempo.
-- Le changement est QUANTIFIE : REAPER en lecture avec une boucle maitre -> applique au prochain debut de la boucle maitre (la phase
-- de l'horloge des loopers repasse par 0), puis le curseur est recale sur l'horloge des loopers (VL.align_reaper) seulement s'il le
-- faut : x2 = la mesure est 2 fois plus courte, deja calee ; /2 = la mesure double, recalage d'une ancienne mesure une fois sur deux.
-- Sans boucle maitre ou REAPER arrete : tout de suite (le calage se fera au Play). Les loopers ne changent pas (horloge en samples).
function VL.tpo_cmd(name)
  VL._tpo = { f = (name == "tpo_x2") and 2 or 0.5, t0 = reaper.time_precise() }
  log("info", "Tempo %s : en attente du debut de la boucle maitre", name == "tpo_x2" and "x2" or "/2")
end
function VL.tpo_apply(T, playing)
  VL._tpo = nil
  local cur = reaper.Master_GetTempo and reaper.Master_GetTempo() or 0
  if cur <= 0 then return end
  local bpm = cur * T.f
  if bpm < 20 or bpm > 960 then log("warn", "Tempo %s : %.2f BPM hors limites (20..960), rien change", T.f == 2 and "x2" or "/2", bpm); return end
  reaper.SetCurrentBPM(0, bpm, true)
  if playing then pcall(VL.align_reaper, 0.003) end
  log("info", "Tempo %s : %.2f -> %.2f BPM", T.f == 2 and "x2" or "/2", cur, bpm)
end
function VL.tpo_tick(t)
  local T = VL._tpo
  if not T or VL.mirror_mode or not (reaper and reaper.SetCurrentBPM and reaper.GetPlayState) then return end
  reaper.gmem_attach(GMEM_NAME)
  local o
  for p = 0, 2 do
    if (reaper.gmem_read(p * 10) or 0) == 1 and (reaper.gmem_read(p * 10 + 2) or 0) > 0 then o = p * 10 break end
  end
  local ps = reaper.GetPlayState() or 0
  local playing = (ps & 1) == 1
  if not o or not playing then VL.tpo_apply(T, playing); return end
  local ph, len = reaper.gmem_read(o + 3) or 0, reaper.gmem_read(o + 2) or 0
  local sr = 48000
  if reaper.GetAudioDeviceInfo then local _, v = reaper.GetAudioDeviceInfo("SRATE", ""); sr = tonumber(v) or sr end
  if (T.ph and ph < T.ph) or t - T.t0 > len / sr + 1 then VL.tpo_apply(T, true); return end   -- la boucle repart (ou securite)
  T.ph = ph
end

-- AUTO-TEMPO (21 nov. 2026, remplace le script "NowUndo Auto-Tempo Sync") : le MSV3 (Master Sync) devine les temps de la
-- boucle maitre et publie le tempo voulu (gmem 917, temps 918, compteur des temps forces 919) ; ici on l'applique, car un
-- JSFX ne peut pas changer le tempo ni lancer Play / Stop. Seulement si AUTO-SYNC est ON (gmem 95, bouton du MSV3).
-- Un looper devient maitre de MAIN (ou change de boucle / de temps forces) -> tempo de REAPER, curseur cale sur la boucle,
-- PLAY si REAPER etait arrete ; Unlock -> STOP. La synchro Host reste au MSV3 (rien n'est ecrit ici).
function VL.autotempo_tick(t)
  if VL.mirror_mode or not (reaper and reaper.gmem_read and reaper.SetCurrentBPM and reaper.GetPlayState) then return end
  local A = VL._at
  if not A then A = { t = 0 }; VL._at = A end
  if t - A.t < 0.05 then return end
  A.t = t
  reaper.gmem_attach(GMEM_NAME)
  local rd = reaper.gmem_read
  local armed = (rd(95) or 0) == 1
  local id, len = rd(1) or 0, rd(2) or 0
  local locked = (rd(0) or 0) == 1 and id > 0
  -- 6 dec. : une boucle devient maitre de MAIN et REAPER est arrete -> PLAY tout de suite, avec le 0 de REAPER = debut de la
  -- boucle (curseur = phase de la boucle, quelques ms) ; avant : PLAY seulement une fois le tempo devine, curseur cale dans la
  -- mesure (REAPER partait au milieu d'une mesure). Le tempo arrive ensuite (REAPER deja en lecture : pas de nouveau calage).
  local just = false
  if armed and locked and not A.locked and len > 0 and (reaper.GetPlayState() or 0) == 0 and reaper.CSurf_OnPlay then
    local sr = 48000
    if reaper.GetAudioDeviceInfo then local _, v = reaper.GetAudioDeviceInfo("SRATE", ""); sr = tonumber(v) or sr end
    local ph = rd(3) or 0
    if ph < 0 or ph >= len then ph = 0 end
    reaper.SetEditCurPos2(0, ph / sr, false, false)
    reaper.CSurf_OnPlay()
    VL._ps_play = true; VL._own_play = now()                    -- pas de calage dans la mesure au passage en lecture
    just = true
    log("info", "Boucle maitre : PLAY de REAPER, 0 = debut de la boucle (curseur %.3f s)", ph / sr)
    cdiag("1RE BOUCLE : PLAY de REAPER a %.4f s | %s", ph / sr, vl_loopinfo(0, sr))
  end
  if armed and locked then
    local bpm, rev = rd(917) or 0, rd(919) or 0
    local need = (not A.locked) or id ~= A.id or len ~= A.len or rev ~= A.rev or not A.done
    if need and len > 0 and bpm >= 20 and bpm <= 960 then
      local cur = reaper.Master_GetTempo and reaper.Master_GetTempo() or 0
      if math.abs(bpm - cur) > 0.01 then reaper.SetCurrentBPM(0, bpm, true) end
      local played = false
      if (reaper.GetPlayState() or 0) == 0 and not just and not VL._pq then
        -- 6 dec. : Play cale (depart au debut de la mesure du curseur, au prochain temps 1 de la boucle)
        local okq, armed_q = pcall(VL.pq_arm, reaper.GetCursorPosition(), false)
        if not (okq and armed_q) and reaper.CSurf_OnPlay then VL._ps_play = true; VL._own_play = now(); reaper.CSurf_OnPlay() end
        played = true
      end
      log("info", "Auto-Tempo : %.2f BPM (%d temps)%s", bpm, math.floor((rd(918) or 0) + 0.5), played and " + PLAY" or "")
      A.id, A.len, A.rev, A.done = id, len, rev, true
    end
  end
  if armed and A.locked and not locked and (reaper.GetPlayState() or 0) ~= 0 and reaper.CSurf_OnStop then
    reaper.CSurf_OnStop()
    log("info", "Auto-Tempo : Unlock -> STOP")
  end
  if not locked then A.done = false; A.id = nil end
  A.locked = locked
end

function VL.render(t)
  t = t or now()
  if not VL.mirror_mode and reaper and reaper.GetPlayState then
    local ps = reaper.GetPlayState() or 0
    local playing = (ps & 1) == 1 and (ps & 4) == 0
    -- (pas pendant 0,5 s apres un Play lance par le script : REAPER peut mettre un cycle a passer en lecture)
    if playing and VL._ps_play == false and t - (VL._own_play or -10) > 0.5 and reaper.GetExtState("NowUndo_Clock", "align") ~= "0" then
      pcall(VL.pq_arm, reaper.GetPlayPosition2(), true)         -- 6 dec. : Play cale (avant : curseur recale au milieu d'une mesure)
    end
    VL._ps_play = playing
    pcall(VL.pq_tick, t)
    pcall(VL.lock_tick, t)
    pcall(VL.drum_tick, t)
    pcall(VL.autotempo_tick, t)
    pcall(VL.tpo_tick, t)
  end
  -- NowUndo V3.23 : latence aller-retour pour les loopers (gmem 955 auto en samples, 956 decalage ms, 957 2 = coupee)
  -- Reglage : script NowUndo_Latency.lua (ExtState NowUndo_Latency : on, offset_ms)
  if t - (VL._lat_t or 0) > 1 and reaper and reaper.gmem_write then
    VL._lat_t = t
    local li, lo = 0, 0
    if reaper.GetInputOutputLatency then li, lo = reaper.GetInputOutputLatency() end
    reaper.gmem_attach(GMEM_NAME)
    reaper.gmem_write(955, (tonumber(li) or 0) + (tonumber(lo) or 0))
    reaper.gmem_write(956, tonumber(reaper.GetExtState("NowUndo_Latency", "offset_ms")) or 0)
    reaper.gmem_write(957, reaper.GetExtState("NowUndo_Latency", "on") == "0" and 2 or 1)
  end
  LPF.pedal_poll_cmd()
  VL.web_poll_cmd()
  VL.web_publish(t)
  -- Toujours publier groupes/routing pour Twister & dashboard (meme en hardware_test)
  VL.dash_publish(false, t)
  VL.sel_publish(t)
  if reaper and reaper.SetExtState then
    reaper.SetExtState("nowundo_vl", "fighter_page", tostring(S.fighter_page or 1), false)
    reaper.SetExtState("nowundo_vl", "sel_looper", tostring(S.sel_looper or 1), false)
    reaper.SetExtState("nowundo_vl", "sel_group", tostring(S.sel_group or 0), false)
    reaper.SetExtState("nowundo_vl", "sel_kind", ((VL.sel_kind == "in") or (VL.sel_kind == nil and S.top_in)) and "in" or "l", false)   -- 10 dec. : sends des rushes / Dashboard visent l entree choisie
    reaper.SetExtState("nowundo_vl", "sel_in", tostring(VL.sel_in()), false)
    reaper.SetExtState("nowundo_vl", "exclusive", S.exclusive and "1" or "0", false)
  end
  -- Garder active_page a jour pour le miroir (chaque frame, cout negligeable)
  if not VL.mirror_mode then VL.model_autosave(t) end
  if SYNC.enabled and not VL.mirror_mode and reaper and reaper.SetExtState then
    reaper.SetExtState(SYNC.section, "active_page", tostring(S.page), false)
    reaper.SetExtState(SYNC.section, "heartbeat", string.format("%.3f", reaper.time_precise and reaper.time_precise() or os.clock()), false)
  end
  local P = VL.profile
  if not P then return end
  local phase = (math.floor(t * BLINK_HZ * 2) % 2 == 0)
  local native = P.caps and P.caps.native_blink
  for key, v in pairs(VL.build_frame()) do
    local hex, state = v[1], v[2]
    local level, blinking = LEVEL[state], false
    local bl = BLINK[state]
    if bl then blinking = true; level = (native or phase) and bl[1] or bl[2] end
    local sig = state .. ":" .. hex .. ":" .. string.format("%.2f", level)
    if VL.last[key] ~= sig then
      VL.last[key] = sig
      local row, col = key:match("^(%d+),(%d+)$")
      P.set_led(tonumber(row), tonumber(col), { state = state, hex = hex, level = level, blinking = blinking })
    end
  end
end

--------------------------------------------------------------------------
-- Debug : une ligne d'etat + fenetre de test (pads cliquables, sans hardware)
--------------------------------------------------------------------------
-- Cible de mlfo / mside (texte, actif?) pour le bandeau permanent ; rafraichie 3 fois par seconde
function VL.target_info()
  local M = VL.MOD
  local t = now()
  if not M then return nil, false, "" end
  if t - (VL._tgt_t or -9) > 0.3 then
    VL._tgt_t = t
    VL._tgt = M.target_label and M.target_label() or nil
    VL._tgt_w = M.watch_info and M.watch_info() or ""
  end
  local lbl = VL._tgt
  return lbl, lbl ~= nil and lbl:find("actif]", 1, true) ~= nil, VL._tgt_w or ""
end
function VL.tap_txt()                                -- 11 dec. : tempo trouve par le rush « tap » (8 s apres le dernier appui)
  local v = reaper.GetExtState("nowundo_vl", "tap_info")
  local bpm, t = v:match("^([%d%.]+)\t([%d%.]+)$")
  if bpm and math.abs(now() - tonumber(t)) < 8 then return " | TAP : " .. bpm .. " BPM" end
  return ""
end
function VL.status()
  local arm = {}
  for _, a in ipairs(S.armed) do arm[#arm + 1] = a.key end
  local hg = held_group()
  return string.format("[" .. VL.BUILD .. "] page %d | looper %d | group %d | launch %s | armed [%s] | fighter p%d%s",
    S.page, S.sel_looper, S.sel_group, S.launch and "ON" or "off", table.concat(arm, " ; "), S.fighter_page,
    hg and (" | EDIT GROUP " .. hg) or "") .. (S.page == 4 and (" | layer " .. cur_layer().name) or "")
    .. (VL.tap_txt and VL.tap_txt() or "")
    .. ((VL.DROP.run and " | DROP en cours...") or ((VL.DROP.msg and now() - VL.DROP.msg_t < 8) and (" | DROP : " .. VL.DROP.msg)) or "")
end

-- ===== NowUndo : persistance du dock / position (ajout) =====
NDDOCK = {}
function NDDOCK.init(title, ext, dw, dh)
  local function ld(k, d) return tonumber(reaper.GetExtState(ext, k)) or d end
  NDDOCK.ext, NDDOCK.last_t, NDDOCK.sig = ext, 0, ""
  local w, h = ld("w", dw), ld("h", dh)
  if w < 100 then w = dw end
  if h < 60 then h = dh end
  gfx.init(title, w, h, ld("dock", 0), ld("x", 100), ld("y", 100))
end
function NDDOCK.tick()
  local t = reaper.time_precise()
  if t - NDDOCK.last_t < 1 then return end
  NDDOCK.last_t = t
  local d, x, y, w, h = gfx.dock(-1, 0, 0, 0, 0)
  d = math.floor(d or 0)
  local sig = d .. "," .. x .. "," .. y .. "," .. w .. "," .. h
  if sig == NDDOCK.sig then return end
  NDDOCK.sig = sig
  local e = NDDOCK.ext
  reaper.SetExtState(e, "dock", tostring(d), true)
  if d & 1 == 0 then   -- flottante : on retient position + taille
    reaper.SetExtState(e, "x", tostring(math.floor(x)), true)
    reaper.SetExtState(e, "y", tostring(math.floor(y)), true)
    reaper.SetExtState(e, "w", tostring(math.floor(w)), true)
    reaper.SetExtState(e, "h", tostring(math.floor(h)), true)
  end
end
-- ===== fin ajout =====

-- ===== Launchpad Mini MK3 : pont MIDI direct pour test autonome =====
-- Le script reste independant de NowUndo : aucun hook metier n'est branche.
VL.hardware_test = true

function LPF.midi_device_name(is_output, index)
  local fn = is_output and reaper.GetMIDIOutputName or reaper.GetMIDIInputName
  if not fn then return "" end
  local ok, name = fn(index, "")
  if ok and type(name) == "string" then return name end      -- retval false = peripherique absent / inactif
  return ""
end

-- Ports actifs uniquement : REAPER reserve des index vides (peripheriques absents) qu'on ne liste pas.
function LPF.list_active_ports(is_output)
  local count_fn = is_output and reaper.GetNumMIDIOutputs or reaper.GetNumMIDIInputs
  local list = {}
  if not count_fn then return list end
  for i = 0, count_fn() - 1 do
    local name = LPF.midi_device_name(is_output, i)
    if name ~= "" then list[#list + 1] = { index = i, name = name } end
  end
  return list
end

function LPF.find_launchpad_device(is_output)
  local count_fn = is_output and reaper.GetNumMIDIOutputs or reaper.GetNumMIDIInputs
  if not count_fn then return nil, "API MIDI indisponible" end
  local list = LPF.list_active_ports(is_output)
  local best, first, fallback, names = nil, nil, nil, {}
  for _, d in ipairs(list) do
    names[#names + 1] = string.format("%d: %s", d.index, d.name)
    local lower = d.name:lower()
    if lower:find("launchpad mini", 1, true) or lower:find("lpminimk3", 1, true) then
      first = first or d
      -- sortie par defaut : le port "MIDIOUT2 (LPMiniMK3 MIDI)"
      if is_output and not best and lower:find("midiout2", 1, true) then best = d end
    elseif lower:find("launchpad", 1, true) or lower:find("lpmini", 1, true) then
      fallback = fallback or d
    end
  end
  local pick = best or first or fallback
  if pick then return pick.index, pick.name end
  return nil, table.concat(names, "\n")
end

-- Ports MIDI : le dernier choix fait dans le menu est memorise PAR NOM (les numeros changent au rebranchement) ;
-- s'il n'est pas branche au demarrage, detection automatique d'un port "Launchpad".
function LPF.pick_port(is_output)
  local saved = reaper.GetExtState and reaper.GetExtState("nowundo_vl", is_output and "lp_out_name" or "lp_in_name") or ""
  if saved ~= "" then
    for _, d in ipairs(LPF.list_active_ports(is_output)) do
      if d.name == saved then return d.index, d.name end
    end
  end
  return LPF.find_launchpad_device(is_output)
end
local LP_OUT, LP_OUT_NAME = LPF.pick_port(true)
local LP_IN, LP_IN_NAME = LPF.pick_port(false)
local LP_LAST_SEQ = 0
local LP_HELD = {}
local LP_IN_ACTIVITY = 0
local LP_OUT_ACTIVITY = 0
local LP_IN_EVENTS = 0
local LP_OUT_EVENTS = 0
local LP_LAST_IN_TEXT = "aucun evenement"
local LP_LAST_OUT_TEXT = "aucun envoi"
local LP_DEVICES_REFRESH = 0
local LP_INPUTS, LP_OUTPUTS = {}, {}

function LPF.lp_refresh_devices()
  LP_INPUTS, LP_OUTPUTS = LPF.list_active_ports(false), LPF.list_active_ports(true)
  LP_DEVICES_REFRESH = now and now() or os.clock()
end
if reaper.MIDI_GetRecentInputEvent then
  local seq = reaper.MIDI_GetRecentInputEvent(0)
  LP_LAST_SEQ = seq or 0 -- ignorer l'historique precedent au lancement
end

local function lp_send(bytes)
  if LP_OUT == nil or not reaper.SendMIDIMessageToHardware then return false end
  local ok, err = pcall(reaper.SendMIDIMessageToHardware, LP_OUT, bytes)
  if not ok then
    if not VL._midi_send_error then
      VL._midi_send_error = true
      -- MIDI send error silenced
    end
    return false
  end
  LP_OUT_ACTIVITY = now()
  LP_OUT_EVENTS = LP_OUT_EVENTS + 1
  LP_LAST_OUT_TEXT = string.format("%d octets", #bytes)
  return true
end

local function lp_sysex(values)
  local bytes = {}
  for _, v in ipairs(values) do bytes[#bytes + 1] = string.char(v & 0xFF) end
  return lp_send(table.concat(bytes))
end

local function lp_led_index(row, col)
  -- Programmer Mode (Mini MK3) : rangee du haut = CC 91..98 ; matrice = notes 11..88 ;
  -- colonne droite = CC 89, 79, ... 19 (meme formule que la matrice avec col = 9).
  if row == 0 then return 90 + col end
  return (9 - row) * 10 + col
end

-- ===== Reglages d'affichage materiel (n'affectent QUE le Launchpad, jamais la fenetre) =====
-- Actif = 100 % (luminosite max de la LED). Deux curseurs en bas de la fenetre, memorises entre les sessions :
--   IDLE       : luminosite reelle des pads inactifs, 0 % (eteint) .. 50 %. Reponse quadratique : precision
--                maximale dans les bas niveaux (les LED paraissent bien plus claires que leur valeur).
--   SATURATION : 0 % = gris, 100 % = couleurs d'origine, 200 % = couleurs poussees (utile : les teintes
--                pastel comme 0xFFFF99 virent au blanc sur les LED).
-- CTRL_RGB : false = rangee du haut + colonne droite en BLANC a intensite variable (non colorables),
--            true  = on y envoie quand meme la couleur RVB (si votre materiel l'accepte).
-- CTRL_CURSOR : intensite de ces 17 touches pour l'etat "curseur" (entre idle et actif).
local HW_EXT      = "VirtualLaunchpad_MK3_TEST"
local HW          = { idle_pos = 0.40, sat = 1.0 }      -- idle_pos 0..1 (0.40 -> 8 %) ; sat 0..2
local CTRL_RGB    = false
local CTRL_CURSOR = 0.35
local HW_BLINK = { armed = { 1.0, 0.0 }, armed_other = { 0.8, 0.30 }, member_cursor = { 1.0, 0.30 } }   -- { phase haute, phase basse }

local function hw_idle() return 0.5 * HW.idle_pos ^ 2 end
function LPF.hw_load()
  local a = tonumber(reaper.GetExtState(HW_EXT, "idle_pos"))
  local b = tonumber(reaper.GetExtState(HW_EXT, "sat"))
  if a then HW.idle_pos = math.max(0, math.min(1, a)) end
  if b then HW.sat = math.max(0, math.min(2, b)) end
end
function LPF.hw_save()
  reaper.SetExtState(HW_EXT, "idle_pos", string.format("%.4f", HW.idle_pos), true)
  reaper.SetExtState(HW_EXT, "sat", string.format("%.4f", HW.sat), true)
end
-- luminosite materielle 0..1 d'un etat (la fenetre garde ses propres niveaux)
function LPF.hw_bright(led, ctrl)
  local st = led.state
  if st == "off" then return 0 end
  if st == "idle" then return hw_idle() end
  local bl = HW_BLINK[st]
  if bl then                                              -- phase deduite du niveau envoye par le coeur
    if led.level > 0.6 then return bl[1] end
    return (bl[2] > 0) and math.max(bl[2], hw_idle()) or 0
  end
  if st == "cursor" and ctrl then return math.max(CTRL_CURSOR, hw_idle()) end
  return 1.0
end
function LPF.hw_saturate(r, g, b)
  if HW.sat == 1 then return r, g, b end
  local y = 0.299 * r + 0.587 * g + 0.114 * b
  local function f(c) return math.max(0, math.min(255, y + (c - y) * HW.sat)) end
  return f(r), f(g), f(b)
end
local function is_ctrl_pad(row, col) return row == 0 or col == 9 end

local function lp_set_rgb(row, col, r, g, b)
  if not LP_OUT then return end
  local idx = lp_led_index(row, col)
  local function scale(v) return math.max(0, math.min(127, math.floor((v or 0) * 127 / 255 + 0.5))) end
  -- Novation Launchpad Mini MK3 RGB lighting SysEx: F0 00 20 29 02 0D 03 03 <LED> R G B F7
  lp_sysex({ 0xF0, 0x00, 0x20, 0x29, 0x02, 0x0D, 0x03, 0x03, idx, scale(r), scale(g), scale(b), 0xF7 })
end

local function lp_set_mode(programmer)
  if LP_OUT then lp_sysex({ 0xF0, 0x00, 0x20, 0x29, 0x02, 0x0D, 0x0E, programmer and 1 or 0, 0xF7 }) end
end

local function lp_dispatch(row, col, is_down, t)
  if row < 0 or row > 8 or col < 1 or col > 9 or (row == 0 and col == 9) then return end
  local key = row .. "," .. col
  if col == 9 and row >= 1 and row <= NGROUP then VL.inh_diag("pad GROUP %d %s (Launchpad materiel)", row, is_down and "appuye" or "relache") end
  if is_down then
    if not LP_HELD[key] then
      LP_HELD[key] = true
      VL.on_pad_pressed(row, col, t)
    end
  elseif LP_HELD[key] then
    LP_HELD[key] = nil
    VL.on_pad_released(row, col, t)
  end
end

local function lp_parse_event(msg, t)
  if type(msg) ~= "string" or #msg < 2 then return end
  LP_IN_ACTIVITY = t
  LP_IN_EVENTS = LP_IN_EVENTS + 1
  local b1, b2, b3 = msg:byte(1) or 0, msg:byte(2) or 0, msg:byte(3) or 0
  LP_LAST_IN_TEXT = string.format("%02X %02X %02X", b1, b2, b3)
  local status = msg:byte(1)
  local d1, d2 = msg:byte(2) or 0, msg:byte(3) or 0
  local kind = status & 0xF0
  if kind == 0x90 or kind == 0x80 then
    local tens, units = math.floor(d1 / 10), d1 % 10
    if tens >= 1 and tens <= 8 and units >= 1 and units <= 9 then
      local row, col = 9 - tens, units
      lp_dispatch(row, col, kind == 0x90 and d2 > 0, t)
    end
  elseif kind == 0xB0 then
    if d1 >= 91 and d1 <= 98 then
      lp_dispatch(0, d1 - 90, d2 > 0, t)
    elseif d1 >= 19 and d1 <= 89 and d1 % 10 == 9 then      -- colonne droite : CC 89 (haut) .. 19 (bas)
      lp_dispatch(9 - math.floor(d1 / 10), 9, d2 > 0, t)
    end
  end
end

local function lp_poll_input(t)
  if LP_IN == nil or not reaper.MIDI_GetRecentInputEvent then return end
  local pending = {}
  -- L'index 0 accroche l'etat recent ; les indices suivants remontent dans l'historique.
  for i = 0, 127 do
    local seq, msg, ts, dev = reaper.MIDI_GetRecentInputEvent(i)
    if not seq or seq == 0 then break end
    if seq <= LP_LAST_SEQ then break end
    if ((dev or 0) & 0xFFFF) == LP_IN then pending[#pending + 1] = { seq = seq, msg = msg } end
  end
  -- L'historique est du plus recent au plus ancien : traiter les nouveaux evenements dans l'ordre.
  -- Heure estimee de l'appui : milieu de l'intervalle depuis la lecture precedente (le script tourne ~30 fois/s)
  local prev = VL._lp_prev_poll or t
  VL._lp_prev_poll = t
  if #pending > 0 then VL.press_t = t - math.min(t - prev, 0.1) * 0.5 end
  for i = #pending, 1, -1 do lp_parse_event(pending[i].msg, t) end
  VL.press_t = nil
  local seq0 = reaper.MIDI_GetRecentInputEvent(0)
  if seq0 and seq0 > LP_LAST_SEQ then LP_LAST_SEQ = seq0 end
end

function LPF.lp_choose_device(is_output)
  LPF.lp_refresh_devices()
  local list = is_output and LP_OUTPUTS or LP_INPUTS
  local current = is_output and LP_OUT or LP_IN
  local menu = { is_output and "#SORTIE MIDI  (vers le Launchpad)" or "#ENTRÉE MIDI  (depuis le Launchpad)",
                 ((current == nil) and "!" or "") .. "Aucun" }
  local indexes = { false, false }
  if #list == 0 then menu[#menu + 1] = "#(aucun port actif dans REAPER)"; indexes[#indexes + 1] = false end
  for _, d in ipairs(list) do
    menu[#menu + 1] = ((d.index == current) and "!" or "") .. d.name
    indexes[#indexes + 1] = d.index
  end
  local pick = gfx.showmenu(table.concat(menu, "|"))
  if pick == 2 then
    if is_output then LP_OUT, LP_OUT_NAME = nil, nil else LP_IN, LP_IN_NAME, LP_LAST_SEQ = nil, nil, 0 end
    reaper.SetExtState("nowundo_vl", is_output and "lp_out_name" or "lp_in_name", "", true)   -- Aucun : retour a la detection auto
  elseif pick and pick > 2 and indexes[pick] ~= nil then
    local idx = indexes[pick]
    if is_output then
      LP_OUT = idx
      LP_OUT_NAME = LPF.midi_device_name(true, idx)
      reaper.SetExtState("nowundo_vl", "lp_out_name", LP_OUT_NAME or "", true)   -- memorise pour les prochains demarrages
      lp_set_mode(true)
      -- Renvoyer les couleurs actuelles vers le nouveau port.
      for key, c in pairs(VL._hw_colors or {}) do
        local row, col = key:match("^(%-?%d+),(%-?%d+)$")
        if row and col then lp_set_rgb(tonumber(row), tonumber(col), c[1], c[2], c[3]) end
      end
    else
      LP_IN = idx
      LP_IN_NAME = LPF.midi_device_name(false, idx)
      reaper.SetExtState("nowundo_vl", "lp_in_name", LP_IN_NAME or "", true)     -- memorise pour les prochains demarrages
      LP_LAST_SEQ = 0
      if reaper.MIDI_GetRecentInputEvent then LP_LAST_SEQ = reaper.MIDI_GetRecentInputEvent(0) or 0 end
      LP_HELD = {}
    end
  end
end

function LPF.lp_status_text()
  local ins = LP_IN_NAME or ("introuvable (index a regler)")
  local outs = LP_OUT_NAME or ("introuvable (index a regler)")
  return "MIDI IN: " .. ins .. " | OUT: " .. outs
end

function VL.run_gfx_test()
  -- INSTANCE UNIQUE : un 2e Launchpad principal renverrait son propre etat aux pistes (effets / routing qui se battent)
  local lp_hb = tonumber(reaper.GetExtState("nowundo_vl", "lp_hb")) or 0
  if reaper.time_precise() - lp_hb < 2 then
    reaper.MB("Le Virtual Launchpad tourne deja.\n\nUne seule instance a la fois : sinon les effets, le routing et la page web se battent.\n(Le miroir Virtual_Launchpad_secondary n'est pas concerne.)", "Virtual Launchpad", 0)
    return
  end
  VL._lp_owner = true
  reaper.SetExtState("nowundo_vl", "lp_hb", tostring(reaper.time_precise()), false)
  reaper.atexit(function()
    reaper.SetExtState("nowundo_vl", "lp_hb", "0", false)
    reaper.SetExtState("nowundo_vl", "group_inhibit", "0", false)   -- jamais d'inhibition bloquee
    if VL.FXED.guid then                           -- 8 dec. : editeur d'effet en cours : le Twister retrouve sa page
      reaper.SetExtState("nowundo_vl", "fx_edit", "", false)
      if VL.FXED.prev and S.fighter_page == VL.FX_EDIT_PAGE then
        reaper.SetExtState("nowundo_vl", "fighter_page", tostring(VL.tw_back_page(VL.FXED.prev)), false)
      end
    end
  end)
  LPF.lp_refresh_devices()
  -- Taille de référence (design)
  local REF_CELL = 56
  local REF_OX   = 12
  local REF_OY   = 76                    -- 3 dec. : +40 pour le bandeau CIBLE DE MODULATION (sous la barre du haut)
  local REF_W    = REF_OX * 2 + REF_CELL * 9
  local REF_H    = REF_OY + REF_CELL * 9 + 48

  local pads, down_pad, last_pad = {}, nil, nil
  local OS = (reaper.GetOS and reaper.GetOS()) or ""
  local CTRL_MASK = 4 | (OS:find("OSX") and 32 or 0)   -- 4 = Ctrl (Win) / Cmd (Mac) ; 32 = Ctrl (Mac)
  local sticky_on, sticky_pad, was_pressed = false, nil, false

  VL._test_pad_colors = pads
  LPF.hw_load()
  local hw = {}
  VL._hw_colors = hw
  VL.attach_profile({ caps = { native_blink = false },
    set_led = function(row, col, led)
      local r, g, b = hex_to_rgb(led.hex)
      local k = led.level
      local key = row .. "," .. col
      -- fenetre : couleur de famille x niveau
      pads[key] = { math.floor(r * k + 0.5), math.floor(g * k + 0.5), math.floor(b * k + 0.5) }
      -- materiel : luminosite par etat (curseur IDLE) + saturation ; rangee du haut / colonne droite = blanc, l'etat se lit a l'intensite
      local hr, hg_, hb
      local ctrl = is_ctrl_pad(row, col)
      local kh = LPF.hw_bright(led, ctrl)
      if ctrl and not CTRL_RGB then
        local v = 255 * kh
        hr, hg_, hb = v, v, v
      else
        local sr, sg, sb = LPF.hw_saturate(r, g, b)
        hr, hg_, hb = sr * kh, sg * kh, sb * kh
      end
      hr, hg_, hb = math.floor(hr + 0.5), math.floor(hg_ + 0.5), math.floor(hb + 0.5)
      hw[key] = { hr, hg_, hb }
      lp_set_rgb(row, col, hr, hg_, hb)
    end })
  -- Purge des donnees web perimees (residu d'anciennes versions : D3/D4 pointant sur FX slot 1/2)
  if reaper and reaper.DeleteExtState then
    for _, k in ipairs({ "web_frame", "web_labels", "web_meta", "web_status", "web_cmd" }) do
      reaper.DeleteExtState("nowundo_vl", k, true)
    end
    WEB.last_frame, WEB.last_labels, WEB.last_meta, WEB.last_status, WEB.last_cmd = "", "", "", "", ""
  end
  VL.mirror_mode = false          -- ce script est le CONTROLEUR : il publie la page active et l'etat pour VirtualLaunchpadDisplay
  VL.sync_enable()
  -- Le Display charge EXACTEMENT ce fichier (meme version du coeur), ou qu'il soit range
  local info = debug.getinfo(1, "S")
  if info and info.source and info.source:sub(1, 1) == "@" then
    reaper.SetExtState("nowundo_vl", "core_path", info.source:sub(2), false)
  end
  NDDOCK.init("Virtual Launchpad - Launchpad Mini MK3 TEST", "VirtualLaunchpad_MK3_TEST", REF_W, REF_H)
  if LP_OUT then
    lp_set_mode(true)
    -- MIDI OUT ok
  else
    -- MIDI OUT missing
  end
  if LP_IN then
    -- MIDI IN ok
  else
    -- MIDI IN missing
  end

  -- Calcule le scale + positions à chaque frame
  local function layout()
    local w, h = gfx.w, gfx.h
    local sx = w / REF_W
    local sy = h / REF_H
    local s  = math.min(sx, sy)          -- garde les proportions
    s = math.max(0.55, math.min(s, 2.2)) -- limites raisonnables

    local CELL = REF_CELL * s
    local OX   = (w - CELL * 9) * 0.5    -- centré horizontalement
    local OY   = 72 * s

local HOLD = {
      x = OX + CELL * 9 - 110 * s,
      y = 6 * s,
      w = 104 * s,
      h = 22 * s
    }
    local QRBTN = {
      x = HOLD.x - 50 * s,
      y = 6 * s,
      w = 46 * s,
      h = 22 * s
    }
    local LAYERBTN = {                     -- a gauche de la barre du haut : ne depend plus du QR ni de HOLD
      x = OX,
      y = 6 * s,
      w = 180 * s,
      h = 22 * s
    }

    return s, CELL, OX, OY, HOLD, LAYERBTN, QRBTN
  end

  local function pad_at(mx, my, CELL, OX, OY)
    local col = math.floor((mx - OX) / CELL) + 1
    local row = math.floor((my - OY) / CELL)
    if col < 1 or col > 9 or row < 0 or row > 8 or (row == 0 and col == 9) then
      return nil
    end
    return row, col
  end

  local drag_slider, hw_dirty, hw_last_push = nil, false, 0
  local function in_rect(r, mx, my) return mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h end

  -- Découpe le libellé pour qu'il tienne dans le pad
  local function layout_label(label, maxw, base_size)
    for _, size in ipairs({ base_size, base_size - 2, base_size - 3, 8 }) do
      if size < 8 then size = 8 end
      gfx.setfont(1, "Arial", size)
      local lines, cur, fits = {}, "", true
      for word in label:gmatch("%S+") do
        local first = true
        for part in word:gmatch("[^/]+/?") do
          local sep = first and " " or ""
          local try = (cur == "") and part or (cur .. sep .. part)
          if cur == "" or gfx.measurestr(try) <= maxw then
            cur = try
          else
            lines[#lines + 1] = cur
            cur = part
          end
          first = false
        end
      end
      if cur ~= "" then lines[#lines + 1] = cur end
      for _, l in ipairs(lines) do
        if gfx.measurestr(l) > maxw then fits = false end
      end
      if fits or size <= 9 then return lines, size end
    end
    return { label }, 8
  end

  local function loop()
    local t = now()
    local ch = gfx.getchar()
    if ch == -1 or ch == 27 then lp_set_mode(false); gfx.quit(); return end
    NDDOCK.tick()
    if VL.sync_poll() then pcall(VL.apply_routing) end   -- etat recu du miroir (Display) : appliquer sends + mutes
    -- Mute auto des IN : verification reguliere de l'etat reel des sends (4 fois par seconde)
    if not VL._last_mute_check or t - VL._last_mute_check > 0.25 then
      VL._last_mute_check = t
      pcall(VL.update_input_mutes)
    end
    -- Surveille les insertions/remplacements d'effets faits depuis le FX Router.
    -- Un nouvel effet reprend l'etat ON/OFF deja defini par la matrice page 4.
    if not VL._last_fx_scan or t - VL._last_fx_scan > 0.10 then
      VL._last_fx_scan = t
      local ok, err = pcall(VL.scan_fx_present)
      if not ok then log("warn", "scan FX : %s", tostring(err)) end
    end

    local s, CELL, OX, OY, HOLD, LAYERBTN, QRBTN = layout()
    local CTRL_Y = OY + CELL * 9 + 5 * s
    local CTRL_H = 20 * s
    local CTRL_W = 54 * s
    local OUTBTN = { x=OX + CELL * 9 - CTRL_W, y=CTRL_Y, w=CTRL_W, h=CTRL_H }     -- en bas a droite, discrets
    local INBTN  = { x=OUTBTN.x - CTRL_W - 6 * s, y=CTRL_Y, w=CTRL_W, h=CTRL_H }
    local KBBTN  = { x=INBTN.x - CTRL_W - 6 * s, y=CTRL_Y, w=CTRL_W, h=CTRL_H }   -- 30 nov. : claviers des instruments
    -- Curseurs de reglage du Launchpad (ligne sous l'aide, dans la marge basse existante)
    local SL_Y, SL_H = OY + CELL * 9 + 33 * s, 13 * s
    local SL_W = (CELL * 9 - 10 * s) / 2
    local SL_IDLE = { x = OX,                 y = SL_Y, w = SL_W, h = SL_H }
    local SL_SAT  = { x = OX + SL_W + 10 * s, y = SL_Y, w = SL_W, h = SL_H }

    VL.tick(t)
    local cap = math.floor(gfx.mouse_cap)
    VL.alt_down = (cap & 16) ~= 0                      -- 16 = Alt
    VL.set_ctrl_hold((cap & CTRL_MASK) ~= 0)          -- Ctrl (Cmd sur Mac) maintenu = HOLD du groupe actif
    local pressed = (cap & 1) == 1
    local edge_down = pressed and not was_pressed
    local edge_up   = (not pressed) and was_pressed
    was_pressed = pressed
    lp_poll_input(t)
    -- 9 dec. (soir) : clic droit sur un pad de la page 1 (lignes 2 a 8) : pad perso (rush existant / rush ecrit / modes / allumage / long / double)
    if (cap & 2) == 2 and not VL._rwas and S.page == 1 then
      local r, c = pad_at(gfx.mouse_x, gfx.mouse_y, CELL, OX, OY)
      if r and r >= 2 and c and c <= 8 then
        gfx.x, gfx.y = gfx.mouse_x, gfx.mouse_y
        VL.p1o_menu(r, c)
      end
    end
    -- V3.27 : clic droit sur un pad de rush (page 4) : case vide = creer un rush ici, case occupee = l'editer (fenetre du Scenario)
    local rpress = (cap & 2) == 2
    if rpress and not VL._rwas and S.page == 4 and VL.p4_moff() then
      local r, c = pad_at(gfx.mouse_x, gfx.mouse_y, CELL, OX, OY)
      if r and r >= 1 and c <= 8 then
        local cell = VL.p4_moff() + (r - 1) * 8 + c
        local edit = true
        local m = VL.macro_at(cell)
        if m then                                    -- 27 nov. : case occupee = menu : editer le rush / mode de CETTE case
          local cm = VL.cell_mode(cell)
          local function ck(x) return (cm == x) and "!" or "" end
          gfx.x, gfx.y = gfx.mouse_x, gfx.mouse_y
          local po = VL.popt_get(cell) or { led = "", long = "", double = "" }
          local lm = ">Allumage (LED)|" .. ((po.led == "") and "!" or "") .. "Aucune regle"
          for _, r in ipairs(VL.LEDR) do lm = lm .. "|" .. ((po.led == r[1]) and "!" or "") .. r[2] end
          lm = lm:gsub("|([^|]*)$", "|<%1")                              -- dernier choix ferme le sous-menu
          local ch = gfx.showmenu("Editer le rush|" .. ck("n") .. "Normal|" .. ck("t") .. "Toggle|" .. ck("g") .. "Gate|" .. lm ..
            "|Appui long (1 s)" .. (po.long ~= "" and " : " .. po.long or "") .. "...|Double appui" .. (po.double ~= "" and " : " .. po.double or "") .. "...")
          edit = (ch == 1)
          if ch >= 2 and ch <= 4 then VL.set_cell_mode(cell, ({ "n", "t", "g" })[ch - 1]) end
          local nl = #VL.LEDR + 1
          if ch >= 5 and ch < 5 + nl then VL.popt_set(cell, "led", (ch == 5) and "" or VL.LEDR[ch - 5][1])
          elseif ch == 5 + nl or ch == 6 + nl then
            local f = (ch == 5 + nl) and "long" or "double"
            local ok, v = reaper.GetUserInputs((f == "long") and "Appui long (1 s)" or "Double appui", 1, "Rush (vide = rien) :,extrawidth=320", po[f] or "")
            if ok then VL.popt_set(cell, f, v:gsub("^%s+", ""):gsub("%s+$", "")) end
          end
        end
        if edit then
          reaper.SetExtState("NowUndo_Scn", "lp_new", string.format("%d\t%d\t%.3f", cell, VL.macros.layout[cell] or 0, reaper.time_precise()), false)
          local hb = tonumber(reaper.GetExtState("NowUndo_Scn", "alive")) or 0
          if reaper.time_precise() - hb > 2 then log("warn", "clic droit : lance le script NowUndo_Scenario pour creer / editer un rush") end
        end
      end
    end
    VL._rwas = rpress

    -- Macros deposees depuis NowUndo_Scenario (glisser-deposer) : ExtState NowUndo_Macros/drop = ids <TAB> x ecran <TAB> y ecran <TAB> temps
    VL.drop_poll(pad_at, CELL, OX, OY)

    if edge_down then
      local mx, my = gfx.mouse_x, gfx.mouse_y
      if mx >= KBBTN.x and mx <= KBBTN.x + KBBTN.w and my >= KBBTN.y and my <= KBBTN.y + KBBTN.h then
        gfx.x, gfx.y = KBBTN.x, KBBTN.y
        VL.clav_menu()
      elseif mx >= INBTN.x and mx <= INBTN.x + INBTN.w and my >= INBTN.y and my <= INBTN.y + INBTN.h then
        gfx.x, gfx.y = INBTN.x, INBTN.y
        LPF.lp_choose_device(false)
      elseif mx >= OUTBTN.x and mx <= OUTBTN.x + OUTBTN.w and my >= OUTBTN.y and my <= OUTBTN.y + OUTBTN.h then
        gfx.x, gfx.y = OUTBTN.x, OUTBTN.y
        LPF.lp_choose_device(true)
      elseif in_rect(SL_IDLE, mx, my) then drag_slider = "idle"
      elseif in_rect(SL_SAT, mx, my) then drag_slider = "sat"
      elseif mx >= LAYERBTN.x and mx <= LAYERBTN.x + LAYERBTN.w
                    and my >= LAYERBTN.y and my <= LAYERBTN.y + LAYERBTN.h then
        local menu, ids = {}, {}
        for i, l in ipairs(VL.layers()) do
          ids[i] = l.id
          menu[i] = (l.id == S.p4_layer and "!" or "") .. l.name
        end
        gfx.x, gfx.y = LAYERBTN.x, LAYERBTN.y + LAYERBTN.h
        local pick = gfx.showmenu(table.concat(menu, "|"))
        if pick and pick > 0 then VL.set_layer(ids[pick]); if S.page ~= 4 then VL.set_page(4) end end

      elseif mx >= QRBTN.x and mx <= QRBTN.x + QRBTN.w
         and my >= QRBTN.y and my <= QRBTN.y + QRBTN.h then
        VL.remote_show_qr()
      elseif mx >= HOLD.x and mx <= HOLD.x + HOLD.w
         and my >= HOLD.y and my <= HOLD.y + HOLD.h then
        sticky_on = not sticky_on
        VL.set_virtual_hold(sticky_on)
        if not sticky_on and sticky_pad then
          VL.on_pad_released(sticky_pad[1], sticky_pad[2], t)
          sticky_pad = nil
        end
      else
        local r, c = pad_at(mx, my, CELL, OX, OY)
        if r and sticky_pad and sticky_pad[1] == r and sticky_pad[2] == c then
          VL.on_pad_released(r, c, t)
          sticky_pad = nil
        elseif r then
          down_pad = { r, c, t }
          last_pad = { r, c }
          VL.on_pad_pressed(r, c, t)
        end
      end

    elseif pressed and down_pad then
      local r, c = pad_at(gfx.mouse_x, gfx.mouse_y, CELL, OX, OY)
      if r and (r ~= last_pad[1] or c ~= last_pad[2]) then
        last_pad = { r, c }
        VL.on_pad_dragged(r, c)
      end

    elseif edge_up and down_pad then
      local r, c = down_pad[1], down_pad[2]
      local moff = VL.p4_moff()
      if S.page == 4 and moff and r >= 1 and c <= 8 and VL.macro_at(moff + (r - 1) * 8 + c) then
        local r2, c2 = pad_at(gfx.mouse_x, gfx.mouse_y, CELL, OX, OY)             -- relache sur un autre pad : on DEPLACE la macro
        if r2 and r2 >= 1 and c2 <= 8 and (r2 ~= r or c2 ~= c) then
          local dd = down[r .. "," .. c]
          if dd then dd.consumed = true end                                       -- ne declenche pas la macro
          VL.macro_move(moff + (r - 1) * 8 + c, moff + (r2 - 1) * 8 + c2)
        end
      end
      if S.page == 1 and r >= 2 and c <= 8 then   -- 9 dec. : page 1, relache sur un autre pad (lignes 2-8) = on ECHANGE les 2 pads
        local r2, c2 = pad_at(gfx.mouse_x, gfx.mouse_y, CELL, OX, OY)
        if r2 and r2 >= 2 and c2 and c2 <= 8 and (r2 ~= r or c2 ~= c) then
          -- 10 dec. : l echange doit etre VOULU (un clic qui glisse d un pad a l autre permutait les cases tout seul) :
          -- appui tenu au moins 0,4 s ET relache bien AU MILIEU du pad cible (pas sur son bord)
          local fx = ((gfx.mouse_x - OX) / CELL) % 1
          local fy = ((gfx.mouse_y - OY) / CELL) % 1
          local held = t - (down_pad[3] or t)
          if held >= 0.4 and fx >= 0.2 and fx <= 0.8 and fy >= 0.2 and fy <= 0.8 then
            local dd = down[r .. "," .. c]
            if dd then dd.consumed = true end
            VL.p1o_swap(r .. "," .. c, r2 .. "," .. c2)
            VL.sync_out()
          else
            VL.p1o_swaplog(string.format("glisser IGNORE (tenu %.2f s, point %.2f/%.2f) : pas d'echange", held, fx, fy), r .. "," .. c, r2 .. "," .. c2)
          end
        end
      end
      if sticky_on and not sticky_pad and VL.is_holdable(r, c)
         and ((c == 9 and r >= 5 and r <= 7) or (S.sel_group == 0 and not (c == 9 and r >= 1 and r <= 4))) then
        sticky_pad = { r, c }
      else
        VL.on_pad_released(r, c, t)
      end
      down_pad = nil
      last_pad = nil
    end

    -- Curseurs : glisser pour regler ; le Launchpad est rafraichi (au plus ~12 fois/s) puis memorise au relachement
    if drag_slider then
      if pressed then
        local sl = (drag_slider == "idle") and SL_IDLE or SL_SAT
        local pos = math.max(0, math.min(1, (gfx.mouse_x - sl.x) / sl.w))
        if drag_slider == "idle" then HW.idle_pos = pos
        else HW.sat = (math.abs(pos - 0.5) < 0.02) and 1.0 or pos * 2 end
        hw_dirty = true
      else
        drag_slider = nil
        LPF.hw_save()
      end
    end
    if hw_dirty and (t - hw_last_push) > 0.08 then
      VL.last = {}                                  -- force le renvoi de tous les pads avec les nouveaux reglages
      hw_dirty, hw_last_push = false, t
    end

    VL.render(t)

    -- Etat de la liaison MIDI (outil de test independant)
    gfx.set(0.07, 0.07, 0.07, 1)
    gfx.rect(0, 0, gfx.w, gfx.h, 1)

    -- Pads
    for row = 0, 8 do
      for col = 1, 9 do
        local c = pads[row .. "," .. col]
        if c then
          local x = OX + (col - 1) * CELL
          local y = OY + row * CELL
          local pad_s = 3 * s          -- marge intérieure
          gfx.set(c[1] / 255, c[2] / 255, c[3] / 255, 1)
          gfx.rect(x + pad_s, y + pad_s, CELL - pad_s * 2, CELL - pad_s * 2, 1)
          local band = VL.cell_band(S.page, row, col)              -- 27 nov. : triangle dans l'angle haut : bleu a gauche = toggle, violet a droite = gate
          if band then
            local ts = math.max(8, math.floor(CELL * 0.28))
            local x0, y0, x1 = x + pad_s, y + pad_s, x + CELL - pad_s - 1
            gfx.set(0, 0, 0, 0.7)                                  -- liseré sombre (lisible sur un pad clair)
            if band == "t" then gfx.triangle(x0, y0, x0 + ts + 1, y0, x0, y0 + ts + 1)
            else gfx.triangle(x1, y0, x1 - ts - 1, y0, x1, y0 + ts + 1) end
            if band == "t" then gfx.set(0.25, 0.55, 1, 1); gfx.triangle(x0, y0, x0 + ts, y0, x0, y0 + ts)
            else gfx.set(0.70, 0.35, 1, 1); gfx.triangle(x1, y0, x1 - ts, y0, x1, y0 + ts) end
          end

          local label = VL.pad_label(S.page, row, col)
          if label then
            local lum = (0.299 * c[1] + 0.587 * c[2] + 0.114 * c[3]) / 255
            if lum > 0.5 then gfx.set(0.05, 0.05, 0.05, 1)
            else gfx.set(0.97, 0.97, 0.97, 1) end

            local maxw = CELL - 8 * s
            local base_size = math.floor(11 * s + 0.5)
            local lines, size = layout_label(label, maxw, base_size)
            local lh = size + 2 * s
            local y0 = y + (CELL - #lines * lh) / 2
            for i, l in ipairs(lines) do
              gfx.x = x + (CELL - gfx.measurestr(l)) / 2
              gfx.y = y0 + (i - 1) * lh
              gfx.drawstr(l)
            end
          end
        end
      end
    end

    -- BANDEAU PERMANENT : parametre vise par mlfo / mside (3 dec.)
    do
      local lbl, active, winfo = VL.target_info()
      local bx, by, bw, bh = OX, 31 * s, CELL * 9, 38 * s
      if not lbl then gfx.set(0.30, 0.14, 0.14, 1) elseif active then gfx.set(0.10, 0.36, 0.22, 1) else gfx.set(0.10, 0.22, 0.40, 1) end
      gfx.rect(bx, by, bw, bh, 1)
      gfx.set(0.55, 0.58, 0.64, 1); gfx.rect(bx, by, bw, bh, 0)
      gfx.set(1, 1, 1, 1)
      gfx.setfont(1, "Arial", math.max(10, math.floor(15 * s)), 98)
      local txt = lbl and ("CIBLE MODULATION  >  " .. lbl) or "CIBLE MODULATION  :  aucune"
      while #txt > 8 and gfx.measurestr(txt) > bw - 12 * s do txt = txt:sub(1, -3) end
      gfx.x, gfx.y = bx + 6 * s, by + 3 * s
      gfx.drawstr(txt)
      gfx.setfont(1, "Arial", math.max(8, math.floor(10 * s)))
      gfx.set(0.75, 0.80, 0.88, 1)
      local wt = "surveillance : " .. winfo
      while #wt > 8 and gfx.measurestr(wt) > bw - 12 * s do wt = wt:sub(1, -3) end
      gfx.x, gfx.y = bx + 6 * s, by + 22 * s
      gfx.drawstr(wt)
    end

    -- Statut + selection des ports MIDI
    local port_tip = nil
    gfx.setfont(1, "Arial", math.max(9, math.floor(11 * s)))
    gfx.set(0.9, 0.9, 0.9, 1)
    do
      local x0 = OX + LAYERBTN.w + 8 * s
      local maxw = QRBTN.x - 6 * s - x0
      local st = VL.status()
      while #st > 4 and maxw > 0 and gfx.measurestr(st) > maxw do st = st:sub(1, -3) end
      gfx.x, gfx.y = x0, 8 * s
      if maxw > 0 then gfx.drawstr(st) end
    end

    -- Ports MIDI : deux petits boutons "IN" / "OUT" (clic = choisir le port).
    -- Pastille : bleu vif = activite, bleu sombre = port OK, rouge sombre = aucun port. Le survol affiche le nom complet.
    local function draw_port_button(rect, label, long_label, name, activity, count)
      local mx, my = gfx.mouse_x, gfx.mouse_y
      local hover = mx >= rect.x and mx <= rect.x + rect.w and my >= rect.y and my <= rect.y + rect.h
      if hover then gfx.set(0.24, 0.26, 0.30, 1) else gfx.set(0.16, 0.17, 0.19, 1) end
      gfx.rect(rect.x, rect.y, rect.w, rect.h, 1)
      gfx.set(0.32, 0.34, 0.37, 1)
      gfx.rect(rect.x, rect.y, rect.w, rect.h, 0)
      if (t - activity) < 0.22 then gfx.set(0.12, 0.55, 1.0, 1)
      elseif name then gfx.set(0.08, 0.22, 0.42, 1)
      else gfx.set(0.45, 0.12, 0.12, 1) end
      gfx.circle(rect.x + 10 * s, rect.y + rect.h / 2, 4 * s, 1, 1)
      gfx.set(0.93, 0.94, 0.96, 1)
      gfx.setfont(1, "Arial", math.max(9, math.floor(11 * s)))
      gfx.x, gfx.y = rect.x + 20 * s, rect.y + (rect.h - gfx.texth) / 2
      gfx.drawstr(label)
      if hover then
        port_tip = long_label .. " : " .. (name or "aucun port") .. "  (" .. tostring(count) .. " evt)  - clic pour changer"
      end
    end
    draw_port_button(KBBTN, "CLAV", "CLAVIERS", (#VL.clav_list() > 0) and (#VL.clav_list() .. " clavier(s) pour les instruments") or nil, -1, #VL.clav_list())
    draw_port_button(INBTN, "IN", "ENTRÉE", LP_IN_NAME, LP_IN_ACTIVITY, LP_IN_EVENTS)
    draw_port_button(OUTBTN, "OUT", "SORTIE", LP_OUT_NAME, LP_OUT_ACTIVITY, LP_OUT_EVENTS)

    -- Curseurs IDLE / SATURATION (n'agissent que sur le Launchpad)
    local function draw_slider(r, frac, text)
      gfx.set(0.16, 0.17, 0.19, 1)
      gfx.rect(r.x, r.y, r.w, r.h, 1)
      gfx.set(0.22, 0.42, 0.78, 1)
      gfx.rect(r.x, r.y, r.w * frac, r.h, 1)
      gfx.set(0.32, 0.34, 0.37, 1)
      gfx.rect(r.x, r.y, r.w, r.h, 0)
      gfx.set(0.95, 0.95, 0.97, 1)
      gfx.setfont(1, "Arial", math.max(8, math.floor(9 * s)))
      gfx.x, gfx.y = r.x + 6 * s, r.y + (r.h - gfx.texth) / 2
      gfx.drawstr(text)
    end
    draw_slider(SL_IDLE, HW.idle_pos, string.format("Idle %.0f %%", hw_idle() * 100))
    draw_slider(SL_SAT, HW.sat / 2, string.format("Saturation %d %%", math.floor(HW.sat * 100 + 0.5)))

    -- Bouton QR Remote
    do
      local mx, my = gfx.mouse_x, gfx.mouse_y
      local hover = mx >= QRBTN.x and mx <= QRBTN.x + QRBTN.w and my >= QRBTN.y and my <= QRBTN.y + QRBTN.h
      if hover then gfx.set(0.20, 0.40, 0.75, 1) else gfx.set(0.18, 0.32, 0.58, 1) end
      gfx.rect(QRBTN.x, QRBTN.y, QRBTN.w, QRBTN.h, 1)
      gfx.set(0.95, 0.95, 0.97, 1)
      gfx.setfont(1, "Arial", math.floor(11 * s))
      local qtxt = "QR"
      local qw = gfx.measurestr(qtxt)
      gfx.x = QRBTN.x + (QRBTN.w - qw) / 2
      gfx.y = QRBTN.y + 4 * s
      gfx.drawstr(qtxt)
    end

    -- Bouton Layer (toutes pages)
    do
      gfx.set(0.28, 0.28, 0.28, 1)
      gfx.rect(LAYERBTN.x, LAYERBTN.y, LAYERBTN.w, LAYERBTN.h, 1)
      gfx.set(0.55, 0.55, 0.60, 1)
      gfx.rect(LAYERBTN.x, LAYERBTN.y, LAYERBTN.w, LAYERBTN.h, 0)
      gfx.set(0.9, 0.9, 0.9, 1)
      gfx.setfont(1, "Arial", math.floor(11 * s))
      local ltxt = "Layer: " .. cur_layer().name .. "  v"
      gfx.x = LAYERBTN.x + 8 * s
      gfx.y = LAYERBTN.y + 4 * s
      gfx.drawstr(ltxt)
    end

    -- Bouton HOLD
    if sticky_on then gfx.set(0.25, 0.85, 0.35, 1)
    else gfx.set(0.28, 0.28, 0.28, 1) end
    gfx.rect(HOLD.x, HOLD.y, HOLD.w, HOLD.h, 1)

    if sticky_on then gfx.set(0.05, 0.05, 0.05, 1)
    else gfx.set(0.9, 0.9, 0.9, 1) end
    gfx.setfont(1, "Arial", math.floor(11 * s))
    local label = "HOLD"
    if sticky_on then
      local eg = VL.held_group()
      if eg then label = "HOLD  GROUP " .. eg
      elseif sticky_pad and sticky_pad[1] == 5 and sticky_pad[2] == 9 then label = "HOLD PAGE 1 : clic FX"
      elseif sticky_pad and sticky_pad[2] == 9 and (sticky_pad[1] == 6 or sticky_pad[1] == 7) then
        label = sticky_pad[1] == 6 and "HOLD PAGE 2 (temporaire)" or "HOLD PAGE 3 (temporaire)"
      elseif sticky_pad then label = "HOLD  (held)"
      else label = "HOLD  pick GROUP" end
    end
    local lw = gfx.measurestr(label)
    gfx.x = HOLD.x + (HOLD.w - lw) / 2
    gfx.y = HOLD.y + 4 * s
    gfx.drawstr(label)

    -- Log + aide
    gfx.set(0.85, 0.85, 0.85, 1)
    gfx.setfont(1, "Arial", math.floor(10 * s))
    gfx.x = OX
    gfx.y = OY + CELL * 9 + 6 * s
    gfx.drawstr(port_tip or LOG.ring[#LOG.ring] or "")

    if VL.ctrl_held() and not sticky_on then
      gfx.x = OX
      gfx.y = OY + CELL * 9 + 20 * s
      local eg = VL.held_group()
      if eg then
        gfx.drawstr("CTRL - EDIT GROUP " .. eg .. " : click loopers (top) to add/remove - click a GROUP pad to switch")
      else
        gfx.drawstr("CTRL : click a GROUP pad, then click loopers (top) to add/remove")
      end
    elseif sticky_on then
      gfx.x = OX
      gfx.y = OY + CELL * 9 + 20 * s
      local eg = VL.held_group()
      if eg then
        gfx.drawstr("EDIT GROUP " .. eg .. " : click loopers (top) to add/remove - click a GROUP pad to switch - HOLD again to exit")
      else
        gfx.drawstr("HOLD : click a GROUP pad (even empty), then click loopers (top) to add/remove")
      end
    end

    gfx.update()
    reaper.defer(loop)
  end

  loop()
end

--------------------------------------------------------------------------
-- Init
--------------------------------------------------------------------------
function VL.reset()
  S = new_state()
  VL.S = S
  LPF.init_presets()
  VL.in_load()
  VL.last = {}
  for k in pairs(down) do down[k] = nil end
  log("info", "Virtual Launchpad %s (build %s) initialise depuis %s", VL.VERSION, VL.BUILD, tostring(({ reaper.get_action_context() })[2]))
end
VL.reset()
VL.model_load()      -- routing / effets / groupes / presets du dernier modele sauve (fichier a cote du script)
-- Au demarrage, la source initiale suit le looper restaure, sans dependre de la page affichee.
S.fx_source = NIN + clamp(S.sel_looper or 1, 1, NLOOP)
VL.publish_fx_source()
-- Applique l'etat de routing initial (tout ferme) + mute auto des IN non routees
if VL.scan_fx_present then VL.scan_fx_present() end
if VL.apply_routing then VL.apply_routing() end
if VL.apply_fx then VL.apply_fx() end

if rawget(_G, "VL_TEST") then return VL end
-- 6 dec. (pf1) : CHRONO. Sur le Ryzen de l'utilisateur, le Launchpad se taisait 1 a 3 s environ toutes les 4 s (trous dans
-- Dripsody_clock_diag.txt) = fil principal de REAPER bloque (curseurs de 8Waves figes). Chaque fonction de VL / LPF / module de
-- modulation est chronometree : un appel > 40 ms -> ligne « LENT » ; un trou > 0,3 s entre deux rendus -> ligne « TROU » avec le
-- temps passe dans le Launchpad pendant ce trou (petit = un AUTRE script ou REAPER bloque). Allumable : ExtState NowUndo_Clock/prof = "1".
VL.PF = { d = 0, own = 0, last = 0 }
function VL.pf_done(t0, nm, ok, ...)
  local P = VL.PF
  P.d = P.d - 1
  local dt = reaper.time_precise() - t0
  if P.d == 0 then P.own = P.own + dt end
  if dt > 0.04 then VL.cdiag("LENT : %s %.0f ms", nm, dt * 1000) end
  if not ok then error((...), 0) end
  return ...
end
function VL.pf_wrap(tbl, tname)
  local names = {}
  for k, f in pairs(tbl) do
    if type(f) == "function" and k ~= "pf_wrap" and k ~= "pf_done" and k ~= "cdiag" then names[#names + 1] = k end
  end
  for _, k in ipairs(names) do
    local f, nm = tbl[k], tname .. "." .. tostring(k)
    local is_render = nm == "VL.render"
    tbl[k] = function(...)
      local P = VL.PF
      local t0 = reaper.time_precise()
      if is_render then
        if P.last > 0 and t0 - P.last > 0.3 then
          VL.cdiag("TROU de %.0f ms entre deux rendus du Launchpad (dont %.0f ms dans le Launchpad lui-meme)", (t0 - P.last) * 1000, P.own * 1000)
        end
        P.last = t0; P.own = 0
      end
      P.d = P.d + 1
      return VL.pf_done(t0, nm, pcall(f, ...))
    end
  end
end
-- 6 dec. (pf2) : cause trouvee (samples du batteur lus sur le cloud) -> chrono COUPE par defaut ; pour le rallumer :
-- ExtState NowUndo_Clock / prof = "1" (persistant), puis relancer le script
if reaper.GetExtState("NowUndo_Clock", "prof") == "1" and reaper.time_precise then
  pcall(VL.pf_wrap, VL, "VL"); pcall(VL.pf_wrap, LPF, "LPF")
  if VL.MOD then pcall(VL.pf_wrap, VL.MOD, "MOD") end
  VL.cdiag("chrono actif (build %s)", VL.BUILD)
end
VL.run_gfx_test()










