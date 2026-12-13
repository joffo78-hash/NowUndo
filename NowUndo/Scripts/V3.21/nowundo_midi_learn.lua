pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "nowundo_persist.lua")   -- 10 dec. : blindage des reglages (copie fichier de tout ce qui est persistant)
-- @description NowUndo MIDI Learn — Launchpad + Twister
-- @version 2.8
-- @about
--   v2.8 : clavier ET MIDI cumulables sur une meme fonction (touches dans une table separee : maps_kbd).
--   v2.7 : TOUCHES CLAVIER. Le meme bouton Learn accepte une note / CC MIDI OU une touche du clavier (avec Ctrl / Maj /
--          Alt) : la touche devient un raccourci de la fonction. Necessite l'extension js_ReaScriptAPI (ReaPack) :
--          lecture du clavier dans tout REAPER, et blocage des touches apprises (touche I : bloquer / laisser passer)
--          pour qu'elles ne declenchent plus le raccourci REAPER d'origine. Pas pour les knobs / push du Twister.
--   v2.6 : pages Twister 7 (Custom) et 8 (Display). Groupe "Custom P7" : 16 knobs + 16 push dont la fonction se choisit
--          dans un MENU (colonne Learn -> Menu), parmi les reglages / actions du looper ; s'appliquent au looper selectionne.
--          Assignations : ExtState "custom" (sauvees avec le modele).
--   v2.5 : groupe "Looper" : Rec Density, Rec Density Length, Fade, Mix, Degradation, Stereo, Feedback, Output Volume,
--          Dry/Wet du Slicer, du Cloud et du Beat Repeat (v2.6)
--          (CC absolu ; note / push = valeur par defaut ; Pickup possible) + Full Loop.
--          Navigation auto du Twister : Slicer -> page Slicer, Cloud -> page Cloud, Pitch/Speed -> page Pitch/Speed,
--          Rec / Re-Rec / Clear All -> page Volume, Quantise In/Out -> page In/Out (comme le Launchpad).
--          Relache -> Volume : couper Slicer / Cloud, pitch revenu a 0, speed revenu a 100 %.
--          Pages Twister : bouton 1 = Vol/Fdbk, 3 = In/Out (Twister v3.3).
--   v2.2 : page Twister 6 "Effets" (FX Router) + parametre learn "Selection FX" (+ / - / encodeur / knob absolu).
--   Mapping MIDI pour actions NowUndo + navigation + 16 knobs / 16 boutons Twister.
--
--   Twister : 16 knobs + 16 push appris ici ; le script Twister lit les maps
--   et applique selon fighter_page (page active).
--
--   Actions -> gmem direct. Navigation -> ExtState (VL suit si lance).
--   Ports Launchpad ignores. Zoom UI : + / - ou Ctrl+molette.
--
--   v2 : LEARN AUX par page Twister (1..5) pour d'autres controleurs (2e Twister, BCR32...),
--        navigation +/- et encodeur (loopers, pages Twister, pages Launchpad),
--        moteur actif meme fenetre fermee (relancer le script = rouvrir la fenetre).
--
--   v2.3 : MODELE dans un fichier a cote du script (nowundo_midi_learn_model.txt), charge par defaut
--        au demarrage. Boutons : Sauver modele / Recharger / Exporter / Importer / Demarrer sur modele.
--
--   ExtState "NowUndo_MIDILearn".

local EXT = "NowUndo_MIDILearn"

-- Dossier du script : le modele y est sauve (pas de recherche de fichier)
local SCRIPT_DIR = (function()
  local src = debug.getinfo(1, "S").source or ""
  local d = src:match("^@(.*[/\\])")
  if d then return d end
  local _, p = reaper.get_action_context()
  return (p or ""):match("^(.*[/\\])") or ""
end)()
local MODEL_FILE = SCRIPT_DIR .. "nowundo_midi_learn_model.txt"
local VL_SEC = "nowundo_vl"
local GMEM = "nowundo_sync"
local DASH_BASE = 6000
local IGNORE_DEV_SUBSTR = { "lpminimk3", "launchpad", "lpmini" }

local W, H = 1200, 700
local ui_scale = tonumber(reaper.GetExtState(EXT, "ui_scale")) or 1.25
if ui_scale < 0.85 then ui_scale = 0.85 end
if ui_scale > 2.5 then ui_scale = 2.5 end

local function S(v) return math.floor(v * ui_scale + 0.5) end

local function layout_cols()
  return {
    { id = "name",  x = S(8),   w = S(240), title = "Fonction" },
    { id = "cat",   x = S(252), w = S(90),  title = "Cible" },
    { id = "midi",  x = S(346), w = S(230), title = "MIDI  @ peripherique" },
    { id = "learn", x = S(584), w = S(80),  title = "Learn" },
    { id = "ret",   x = S(672), w = S(60),  title = "Return" },
    { id = "gate",  x = S(738), w = S(55),  title = "Gate" },
    { id = "pick",  x = S(800), w = S(55),  title = "Pickup" },
    { id = "clear", x = S(862), w = S(55),  title = "Clear" },
  }
end

--------------------------------------------------------------------------
-- Catalogue
--------------------------------------------------------------------------
local function A(id, name, cat, action, args, toggle)
  return { id = id, name = name, cat = cat, kind = "action", action = action, args = args, toggle = toggle and true or false }
end
local function U(id, name, cat, ui)
  return { id = id, name = name, cat = cat, kind = "ui", ui = ui }
end

local TARGETS = {}

for i = 1, 8 do
  TARGETS[#TARGETS + 1] = U("sel:L" .. i, "Select L" .. i, "Selection", { sel_looper = i })
end
for g = 1, 4 do
  TARGETS[#TARGETS + 1] = U("sel:G" .. g, "Select Group " .. g, "Selection", { sel_group = g })
end
-- Bouton a MAINTENIR : tant qu'il est enfonce, le principe de groupe est inhibe (actions sur le looper selectionne seul)
TARGETS[#TARGETS + 1] = U("hold:nogroup", "Inhibe groupe (maintenir)", "Selection", { inhibit = true })
for p = 1, 4 do
  TARGETS[#TARGETS + 1] = U("page:" .. p, "Launchpad Page " .. p, "Pages", { page = p })
end
-- Noms LOGIQUES des pages (contenu) : utilises par les learns aux "aux:P" (P = contenu, inchange)
local FIGHTER_NAMES = { "In/Out", "Pitch/Speed", "Vol/Fdbk", "Slicer", "Cloud", "Effets", "Custom", "Display", "Looper" }
-- v2.5 : nom de la page appelee par chaque BOUTON (Twister v3.3 : pages 1 et 3 permutees)
local SLOT_NAMES = { "Vol/Fdbk", "Pitch/Speed", "In/Out", "Slicer", "Cloud", "Effets", "Custom", "Display", "Looper" }
local NFIGHTER = #FIGHTER_NAMES
for n = 1, NFIGHTER do
  TARGETS[#TARGETS + 1] = U("fighter:" .. n, "Twister page " .. n .. " (" .. SLOT_NAMES[n] .. ")", "Pages", { fighter = n })
end
-- Verrou : les actions ne changent plus la page du Twister (seuls les rappels manuels la font bouger)
-- V3.27 : sous-pages de la page 7 Custom (7a..7d) ; "Twister page 7" quand on y est deja = sous-page suivante
for k = 1, 4 do
  TARGETS[#TARGETS + 1] = U("fighter:7" .. string.char(96 + k), "Twister page 7" .. string.char(96 + k) .. " (Custom)", "Pages", { fighter = 7, cusub = k })
end
TARGETS[#TARGETS + 1] = U("fighter:lock", "Twister : verrou des pages (bascule)", "Pages", { twlock = true })
for i = 1, 8 do
  TARGETS[#TARGETS + 1] = U("status:" .. i, "Status L" .. i .. " (smart)", "Status", { status = i })
end

local acts = {
  A("act:rec", "Rec / Overdub", "Transport", "rec_overdub", nil, true),
  A("act:stop_play", "Stop / Play", "Transport", "stop_play", nil, true),
  A("act:replace", "Replace", "Transport", "replace", nil, true),
  A("act:auto_rep", "Auto-Replace", "Transport", "auto_rep", nil, true),
  A("act:multiply", "Multiply", "Transport", "multiply", nil, true),
  A("act:rerec", "Re-Rec", "Transport", "rerec"),
  A("act:restart", "Restart", "Transport", "restart"),
  A("act:restart_all", "Restart (tous les loopers)", "Transport", "restart_all"),   -- 9 dec. : remplace le double appui sur Restart
  A("act:clear", "Clear (part)", "Transport", "clear"),
  A("act:clear_full", "Clear Full (3 parts)", "Transport", "clear_full"),
  A("act:clear_all", "Clear All", "Transport", "clear_all"),
  A("act:clear_all_full", "Clear All Full", "Transport", "clear_all_full"),
  A("act:undo", "Undo", "Transport", "undo"),
  A("act:redo", "Redo", "Transport", "redo"),
  A("act:reverse", "Reverse", "Modes", "reverse", nil, true),
  A("act:auto_rev", "Auto Reverse", "Modes", "auto_rev", nil, true),
  A("act:slicer", "Slicer", "Modes", "slicer", nil, true),
  A("act:cloud", "Cloud", "Modes", "cloud", nil, true),
  A("act:one_shot", "One-Shot", "Modes", "one_shot", nil, true),
  A("act:beat_rep", "Beat Repeat", "Modes", "beat_repeat", nil, true),
  A("act:link", "Link P/S", "Modes", "link", nil, true),
  A("act:auto", "Auto Rec", "Modes", "auto", nil, true),
  A("act:part1", "Part Main", "Parts", "part", 1),
  A("act:part2", "Part Chorus", "Parts", "part", 2),
  A("act:part3", "Part Bridge", "Parts", "part", 3),
  A("act:speed_m", "Speed -1 oct", "Tune", "speed_step", -12),
  A("act:speed_p", "Speed +1 oct", "Tune", "speed_step", 12),
  A("act:pitch_m", "Pitch -12 st", "Tune", "pitch_step", -12),
  A("act:pitch_p", "Pitch +12 st", "Tune", "pitch_step", 12),
  A("act:full_loop", "Full Loop", "Looper", "full_loop"),
  A("act:quant", "Quantise In/Out", "Tune", "quantise_inout"),
  A("act:reset", "Reset params", "Tune", "reset"),
  A("act:launch_go", "Launch GO", "Launch", "launch_go"),
  A("act:launch_cancel", "Launch Cancel", "Launch", "launch_cancel"),
  A("act:sync", "Sync Toggle", "Launch", "sync_toggle"),
  -- [SCN] commandes du script NowUndo_Scenario (ex pads Main / Chorus / Bridge du Launchpad)
  A("act:scn_validate", "Scenario : Valider le pas", "Scenario", "scn_validate"),
  A("act:scn_prev", "Scenario : Pas precedent", "Scenario", "scn_prev"),
  A("act:scn_next", "Scenario : Pas suivant", "Scenario", "scn_next"),
  A("act:scn_capture", "Scenario : Capture on/off", "Scenario", "scn_capture"),
  A("act:scn_script", "Scenario : Script instantane (ouvre la fenetre de saisie)", "Scenario", "scn_script"),   -- 9 dec. : bouton > SCRIPT du Scenario
  A("act:rec_dub", "Rec -> Overdub (mode, sortie du 1er rec)", "Transport", "rec_dub_toggle"),
  A("act:mute", "Mute (looper, sans couper la piste)", "Transport", "mute"),
  A("act:drop_group", "Drop ON / OFF (1er = capture, 2e = fin au tour en cours, tout est garde ; groupe ou looper seul)", "Transport", "drop_group"),
  A("act:warp", "Warp ON/OFF (attaques calees sur la grille)", "Modes", "warp", nil, true),   -- V3.26
  A("act:dub_raw", "Dub A / D (bascule : A compense / D brut)", "Modes", "dub_raw", nil, true),   -- V3.27
  A("act:looper_next", "Looper suivant (selection, fait le tour L1..L8)", "Pages", "looper_next"),   -- 10 dec. (51)
  A("act:looper_prev", "Looper precedent (selection, fait le tour L1..L8)", "Pages", "looper_prev"),
  A("act:top_in", "IN / LOOPER : rangee du haut du Launchpad = entrees ou loopers (bascule)", "Pages", "top_in"),   -- 27 nov.
  A("act:auxsel_1", "Send aux 1 de la selection (entree ou looper + groupe, bascule)", "Output", "auxsel", 1),
  A("act:auxsel_2", "Send aux 2 de la selection (entree ou looper + groupe, bascule)", "Output", "auxsel", 2),
  A("act:auxsel_3", "Send aux 3 de la selection (entree ou looper + groupe, bascule)", "Output", "auxsel", 3),
  A("act:auxsel_4", "Send aux 4 de la selection (entree ou looper + groupe, bascule)", "Output", "auxsel", 4),
}
for _, a in ipairs(acts) do TARGETS[#TARGETS + 1] = a end

-- v2.5 : reglages continus du looper. CC absolu 0..127 -> plage ; note / push = valeur par defaut.
-- wr = identifiant d'ecriture JSFX (+180/+181), off = offset de lecture (gmem part active), curve = exposant de la course
local function P(id, name, wr, off, lo, hi, def, curve, step)
  return { id = id, name = name, cat = "Looper", kind = "param", wr = wr, off = off,
           lo = lo, hi = hi, def = def, curve = curve or 1, step = step }
end
for _, p in ipairs({
  P("par:density",  "Rec Density (%)",                29, 29, 0, 100, 100),
  P("par:dens_len", "Rec Density Length (1/1..1/64)", 30, 30, 0, 6,   2, 1, 1),
  P("par:io_frac",  "In/Out Fraction (Free..1/64)",   59, 25, 0, 9,   0, 1, 1),
  P("par:fade",     "Fade (ms)",                      7,  7,  0, 500, 10, 2),   -- course quadratique : finesse en bas
  P("par:mix",      "Mix (dry / wet)",                5,  5,  0, 1,   1),
  P("par:degrad",   "Degradation",                    20, 20, 0, 1,   1),
  P("par:stereo",   "Stereo (largeur)",               21, 21, 0, 1,   0),
  P("par:fdbk",     "Feedback",                       19, 19, 0, 2,   1),
  P("par:out_vol",  "Output Volume",                  22, 22, 0, 2,   1),
  P("par:sl_mix",   "Slicer Dry/Wet",                 61, 193, 0, 1,  1),
  P("par:cl_mix",   "Cloud Dry/Wet",                  36, 36, 0, 1,   1),
  P("par:br_mix",   "Beat Repeat Dry/Wet",            60, 194, 0, 1,  1),
  P("par:warp_grid", "Warp : grille (1/4 1/8 1/12 1/16 1/24 1/32)", 65, 157, 0, 5, 3, 1, 1),   -- V3.26
  P("par:warp_force", "Warp : force (%)",               66, 158, 0, 100, 100),
  P("par:dub_raw",   "Dub A / D (0 = A compense, 1 = D brut)", 67, 159, 0, 1, 0, 1, 1),   -- V3.27
}) do TARGETS[#TARGETS + 1] = p end
do   -- V3.25 : un seul controleur pour les 3 Dry/Wet (Slicer + Cloud + Beat Repeat) ; soft takeover lu sur le Slicer
  local p = P("par:fx_mix", "Dry/Wet des effets (Slicer + Cloud + BR)", 61, 193, 0, 1, 1)
  p.also = { 36, 60 }
  TARGETS[#TARGETS + 1] = p
end

-- Restart INDIVIDUEL par looper : agit toujours sur le looper nomme, sans tenir compte de la selection / du groupe
for i = 1, 8 do
  local a = A("act:restart_L" .. i, "Restart L" .. i, "Transport", "restart")
  a.looper = i
  TARGETS[#TARGETS + 1] = a
end

-- Navigation +/- et encodeur relatif (loopers, pages Twister, pages Launchpad)
for _, d in ipairs({
  { "looper",  "Looper" },
  { "fighter", "Twister page" },
}) do
  local k, label = d[1], d[2]
  TARGETS[#TARGETS + 1] = { id = "nav:" .. k .. ":inc", name = label .. "  +  (suivant)", cat = "Navigation", kind = "nav", nav = { what = k, dir = 1 } }
  TARGETS[#TARGETS + 1] = { id = "nav:" .. k .. ":dec", name = label .. "  -  (precedent)", cat = "Navigation", kind = "nav", nav = { what = k, dir = -1 } }
  TARGETS[#TARGETS + 1] = { id = "nav:" .. k .. ":enc", name = label .. "  encodeur (relatif)", cat = "Navigation", kind = "nav", nav = { what = k, rel = true } }
end

-- Selection d'effet (FX Router) : fait defiler la bibliotheque pour le SLOT choisi sur le Launchpad.
-- Execute par le script Twister (ExtState "NowUndo_FX") : step = pas relatifs cumules, abs = valeur 0..1.
for _, d in ipairs({
  { "inc", "Selection FX  +  (suivant)",        { what = "fxsel", dir = 1 } },
  { "dec", "Selection FX  -  (precedent)",      { what = "fxsel", dir = -1 } },
  { "enc", "Selection FX  encodeur (relatif)",  { what = "fxsel", rel = true } },
  { "abs", "Selection FX  knob (absolu)",       { what = "fxsel", abs = true } },
}) do
  TARGETS[#TARGETS + 1] = { id = "nav:fxsel:" .. d[1], name = d[2], cat = "FX", kind = "nav", nav = d[3] }
end

-- Un seul jeu physique Twister : 16 knobs + 16 push (page = fighter active)
for idx = 0, 15 do
  local row, col = math.floor(idx / 4) + 1, (idx % 4) + 1
  TARGETS[#TARGETS + 1] = {
    id = string.format("tw:knob:%d", idx),
    name = string.format("Twister Knob %d (r%d c%d)", idx + 1, row, col),
    cat = "Twister",
    kind = "tw_knob",
    idx = idx,
  }
  TARGETS[#TARGETS + 1] = {
    id = string.format("tw:btn:%d", idx),
    name = string.format("Twister Push %d (r%d c%d)", idx + 1, row, col),
    cat = "Twister",
    kind = "tw_btn",
    idx = idx,
  }
end

-- ===== CATALOGUE page Twister 7 "Custom" (IDENTIQUE dans nowundo_midi_learn.lua et twisterinoutreset.lua) =====
-- Familles (couleur) : play = rouge (lecture / sortie / transport), pitch = rose, inout = vert (fenetre / rec),
--                      slicer = jaune, cloud = bleu.
-- Knobs : { id, libelle, famille, wr (id ecriture JSFX), off (offset lecture gmem), lo, hi, defaut, courbe ("log" | exposant), pas, io }
--   io = "in" | "out" | "width" : fenetre de boucle (edition +160..162), valeurs en fraction de la boucle.
-- Push : { id, libelle, famille, cmd (+48), arg (+49), wr, valeur ("tog" = bascule lue a l'offset tog_off), tog_off }
CU_KNOBS = {
  { "speed",     "Speed",              "pitch",  3,  3,   0.01,  100,  1,    "log" },
  { "pitch",     "Pitch",              "pitch",  4,  4,   -24,   24,   0 },
  { "scale",     "Scaler (gamme)",     "pitch",  70, "x3", 0,     9,    0,    nil, 1 },   -- V3.27 : lu en 112000 + (l*3+part)*20 + 3
  { "grain",     "Grain (ms)",         "pitch",  6,  6,   20,    2000, 80,   "log" },
  { "grain_fade","Grain Fade %",       "pitch",  13, 13,  5,     50,   25 },
  { "mix",       "Mix",                "play",   5,  5,   0,     1,    1 },
  { "out_vol",   "Output Volume",      "play",   22, 22,  0,     2,    1 },
  { "feedback",  "Feedback",           "play",   19, 19,  0,     2,    1 },
  { "degrad",    "Degradation",        "play",   20, 20,  0,     1,    1 },
  { "stereo",    "Stereo",             "play",   21, 21,  0,     1,    0 },
  { "pos",       "Position (%)",       "play",   10, 47,  0,     100,  0 },
  { "auto_thr",  "Auto Seuil",         "play",   11, 11,  0.01,  0.8,  0.15, "log" },
  { "in",        "In",                 "inout",  0,  0,   0,     1,    0,    nil, nil, "in" },
  { "out",       "Out",                "inout",  0,  0,   0,     1,    1,    nil, nil, "out" },
  { "width",     "Width",              "inout",  0,  0,   0,     1,    1,    nil, nil, "width" },
  { "fade",      "Fade (ms)",          "inout",  7,  7,   0,     500,  10,   2 },
  { "rec_dens",  "Rec Density %",      "play",  29, 29,  0,     100,  100 },
  { "dens_len",  "Rec Density Length", "play",  30, 30,  0,     6,    2,    nil, 1 },
  { "io_frac",   "In/Out Fraction",    "inout",  59, 25,  0,     9,    0,    nil, 1 },
  { "act_q",     "Action Quantize",    "inout",  73, "z0", 0,     6,    0,    nil, 1 },
  { "sl_decay",  "Slice Decay",        "slicer", 16, 16,  4,     2000, 150,  "log" },
  { "sl_attack", "Slice Attack",       "slicer", 55, 174, 0,     100,  0,    nil, 1 },
  { "sl_steps",  "Slicer Steps",       "slicer", 47, 167, 1,     32,   8,    nil, 1 },
  { "sl_rate",   "Slicer Rate",        "slicer", 15, 15,  0,     5,    3,    nil, 1 },
  { "sl_grid",   "Grid Sub",           "slicer", 33, 33,  0,     9,    3,    nil, 1 },
  { "sl_max",    "Max Slices",         "slicer", 48, 168, 0,     32,   16,   nil, 1 },
  { "sl_pitch",  "Slicer Pitch Spread","slicer", 34, 34,  0,     100,  0 },
  { "sl_detect", "Detect Thresh",      "slicer", 50, 165, 0.001, 0.8,  0.01, "log" },
  { "cl_dens",   "Cloud Density",      "cloud",  26, 26,  0,     1,    0.5 },
  { "cl_agit",   "Cloud Agitation",    "cloud",  27, 27,  0,     1,    0 },
  { "cl_spread", "Cloud Spread",       "cloud",  28, 28,  0,     1,    0.1 },
  { "cl_size",   "Cloud Size",         "cloud",  62, 190, 1,     1000, 80,   "log" },
  { "cl_pitch",  "Cloud Pitch Spread", "cloud",  35, 35,  0,     100,  0 },
  { "cl_mix",    "Cloud Dry/Wet",      "cloud",  36, 36,  0,     1,    1 },
  { "sl_mix",    "Slicer Dry/Wet",     "slicer", 61, 193, 0,     1,    1 },
  { "sl_dens",   "Slice Density",      "slicer", 71, "x8", 0,     100,  100 },   -- 30 nov. : slices jouees (Rec Density a part)
  { "br_mix",    "Beat Repeat Dry/Wet","inout",  60, 194, 0,     1,    1 },
  { "cl_pos",    "Cloud Pos",          "cloud",  38, 38,  0,     100,  50 },
  { "cl_diff",   "Cloud Diffuse",      "cloud",  64, 192, 0,     1,    0 },
  { "cl_lfo_r",  "Cloud LFO Rate",     "cloud",  40, 40,  0.1,   4,    1 },
  { "cl_lfo_d",  "Cloud LFO Depth",    "cloud",  41, 41,  0,     100,  0 },
  -- Effets (FX Router) : fonctions speciales, executees a part (pas de parametre JSFX)
  { "fx_type",   "Effet du slot (type)", "fx" },
  -- 9 dec. : MODULATION (page Twister 10) : reglent la modulation choisie (memes knobs que la page 10, position dans CU_MODPOS)
  { "mod_base",  "Modulation : Base",       "mod" },
  { "mod_depth", "Modulation : Profondeur", "mod" },
  { "mod_speed", "Modulation : Vitesse",    "mod" },
  { "mod_shape", "Modulation : Forme",      "mod" },
  { "mod_phase", "Modulation : Phase",      "mod" },
  { "mod_dir",   "Modulation : Direction",  "mod" },
  { "mod_sync",  "Modulation : Sync tempo", "mod" },
  { "mod_choice","Modulation : Choix",      "mod" },
  { "mod_atk",   "Modulation : Attaque (side)",    "mod" },
  { "mod_rel",   "Modulation : Relache (side)",    "mod" },
  { "mod_lo",    "Modulation : Seuil bas (side)",  "mod" },
  { "mod_hi",    "Modulation : Seuil haut (side)", "mod" },
  { "mod_param", "Modulation : Parametre module",  "mod" },
}
CU_BTNS = {
  { "rec",        "Rec / Overdub",      "play",   1 },
  { "stop_play",  "Stop / Play",        "play",   3 },
  { "replace",    "Replace",            "play",   9 },
  { "auto_rep",   "Auto-Replace",       "play",   10 },
  { "multiply",   "Multiply",           "play",   13 },
  { "rerec",      "Re-Rec",             "play",   17 },
  { "restart",    "Restart",            "play",   16 },
  { "clear",      "Clear (part)",       "play",   2 },
  { "clear_full", "Clear Full",         "play",   11 },
  { "undo",       "Undo",               "play",   14 },
  { "redo",       "Redo",               "play",   15 },
  { "auto",       "Auto Rec",           "play",   49 },
  { "reverse",    "Reverse",            "play",   50 },   -- 9 dec. (soir) : intelligent (sort de l'Auto Reverse)
  { "pingpong",   "Ping-Pong",          "play",   5 },
  { "one_shot",   "One-Shot",           "play",   18 },
  { "rec_dub",    "REC>DUB (mode)",     "play",   53 },   -- 9 dec. (soir) : sortie du 1er REC en overdub
  { "dub_ad",     "Dub A/D",            "play",   39, 0 },   -- 9 dec. : overdub A (compense) <-> D (brut)
  { "reset",      "Reset params",       "play",   24 },
  { "link",       "Link P/S",           "pitch",  8 },
  { "speed_m",    "Speed -1 oct",       "pitch",  20, -12 },
  { "speed_p",    "Speed +1 oct",       "pitch",  20, 12 },
  { "pitch_m12",  "Pitch -12",          "pitch",  21, -12 },
  { "pitch_p12",  "Pitch +12",          "pitch",  21, 12 },
  { "pitch_m1",   "Pitch -1",           "pitch",  21, -1 },
  { "pitch_p1",   "Pitch +1",           "pitch",  21, 1 },
  { "full_loop",  "Full Loop",          "inout",  22 },
  { "quant",      "Quantise In/Out",    "inout",  23 },
  { "beat_rep",   "Beat Repeat",        "inout",  33 },
  { "slicer",     "Slicer on/off",      "slicer", 6 },
  { "sl_regen",   "Slicer Regen",       "slicer", nil, nil, 56, 1 },
  { "sl_src",     "Slicer Trans/Grid",  "slicer", nil, nil, 32, "tog", 32 },
  { "sl_link",    "Slicer Link",        "slicer", nil, nil, 58, "tog", 177 },
  { "cloud",      "Cloud on/off",       "cloud",  7 },
  { "cl_freeze",  "Cloud Freeze",       "cloud",  nil, nil, 63, "tog", 191 },
  { "cl_posmode", "Cloud Pos Link/Free","cloud",  nil, nil, 37, "tog", 37 },
  { "mod_page",   "Modulation : page Twister",  "mod" },   -- 9 dec. : page 10 (2e appui = page d'avant)
  { "mod_next",   "Modulation : suivante",      "mod" },
  { "mod_sync_t", "Modulation : Sync (bascule)", "mod" },
  { "mod_stop",   "Modulation : arreter la choisie", "mod" },
  { "mod_stopall","Modulation : tout arreter",  "mod" },
  { "mod_back",   "Modulation : retour page d'avant", "mod" },
  { "knob_def",   "Defaut du knob",     "" },
}
-- 9 dec. : position (0..15) dans la page Twister 10 des knobs / push de la famille « mod »
CU_MODPOS = { mod_base = 0, mod_depth = 1, mod_speed = 2, mod_shape = 3, mod_phase = 4, mod_dir = 5, mod_sync = 6, mod_choice = 7,
              mod_atk = 8, mod_rel = 9, mod_lo = 10, mod_hi = 11, mod_param = 15, mod_sync_t = 6, mod_stop = 7, mod_stopall = 13, mod_back = 12 }
CU_FAM_NAME = { { "play", "Lecture / Sortie / Transport" }, { "pitch", "Pitch / Speed / Grain" },
                { "inout", "In / Out / Rec" }, { "slicer", "Slicer" }, { "cloud", "Cloud" }, { "fx", "Effets" }, { "mod", "Modulation" }, { "", "Autre" } }

-- v2.6 : page Twister 7 "Custom" : pas de learn, un MENU par knob / push (assignation lue par le script Twister)
-- V3.27 : 4 sous-pages 7a..7d (ExtState "custom" = 7a, "custom2".."custom4" = 7b..7d)
for sub = 1, 4 do
  local L, pre = string.char(96 + sub), (sub == 1) and "cu:" or ("cu" .. sub .. ":")
  for idx = 0, 15 do
    local row, col = math.floor(idx / 4) + 1, (idx % 4) + 1
    TARGETS[#TARGETS + 1] = { id = pre .. "knob:" .. idx, name = string.format("P7%s Custom - Knob %d (r%d c%d)", L, idx + 1, row, col),
                              cat = "Custom P7" .. L, kind = "cu_knob", idx = idx, sub = sub }
    TARGETS[#TARGETS + 1] = { id = pre .. "btn:" .. idx, name = string.format("P7%s Custom - Push %d (r%d c%d)", L, idx + 1, row, col),
                              cat = "Custom P7" .. L, kind = "cu_btn", idx = idx, sub = sub }
    -- 9 dec. : 2e parametre du knob, regle en TOURNANT AVEC LE PUSH TENU (vrai Twister) ; vide = pas de push tenu
    TARGETS[#TARGETS + 1] = { id = pre .. "knob2:" .. idx, name = string.format("P7%s Custom - Knob %d push tenu (r%d c%d)", L, idx + 1, row, col),
                              cat = "Custom P7" .. L, kind = "cu_knob2", idx = idx, sub = sub }
  end
end
local CUL = { raw = {}, a = {},
  RGB = { play = {0.95, 0.40, 0.38}, pitch = {0.95, 0.55, 0.82}, inout = {0.32, 0.88, 0.52},
          slicer = {0.98, 0.83, 0.22}, cloud = {0.35, 0.70, 1.00}, fx = {1.00, 0.18, 0.63}, mod = {0.25, 0.80, 0.90} } }
function CUL.is(t) return t.kind == "cu_knob" or t.kind == "cu_btn" or t.kind == "cu_knob2" end
function CUL.ext(sub) return (sub or 1) == 1 and "custom" or ("custom" .. sub) end
function CUL.parse(sub)
  sub = sub or 1
  local raw = reaper.GetExtState(EXT, CUL.ext(sub)) or ""
  if raw ~= CUL.raw[sub] then
    CUL.raw[sub], CUL.a[sub] = raw, {}
    for key, id in raw:gmatch("([kb]%d+)=([%w_]+)") do CUL.a[sub][key] = id end
  end
  return CUL.a[sub]
end
function CUL.key(t) return (t.kind == "cu_knob" and "k" or "b") .. t.idx end
-- 9 dec. : Push Custom en GATE (appui = la fonction, relachement = la meme fonction encore : on revient a l'etat d'avant).
-- ExtState custom<n>g = numeros des push en gate, separes par des virgules (lu par le Twister).
function CUL.gate(t)
  return ("," .. (reaper.GetExtState(EXT, CUL.ext(t.sub) .. "g") or "") .. ","):find("," .. t.idx .. ",", 1, true) ~= nil
end
function CUL.set_gate(t, on)
  local l = {}
  for n in (reaper.GetExtState(EXT, CUL.ext(t.sub) .. "g") or ""):gmatch("%d+") do
    if tonumber(n) ~= t.idx then l[#l + 1] = n end
  end
  if on then l[#l + 1] = tostring(t.idx) end
  reaper.SetExtState(EXT, CUL.ext(t.sub) .. "g", table.concat(l, ","), true)
end
-- 9 dec. : 2e parametre (push tenu) : ExtState custom<n>s = "s3=grain;s5=pitch" (lu par le Twister)
function CUL.sget(t) return (reaper.GetExtState(EXT, CUL.ext(t.sub) .. "s") or ""):match("s" .. t.idx .. "=([%w_]+)") end
function CUL.sset(t, id)
  local a = {}
  for i, v in (reaper.GetExtState(EXT, CUL.ext(t.sub) .. "s") or ""):gmatch("s(%d+)=([%w_]+)") do a[tonumber(i)] = v end
  a[t.idx] = (id ~= "" and id) or nil
  local parts = {}
  for i = 0, 15 do if a[i] then parts[#parts + 1] = "s" .. i .. "=" .. a[i] end end
  reaper.SetExtState(EXT, CUL.ext(t.sub) .. "s", table.concat(parts, ";"), true)
end
function CUL.get(t) if t.kind == "cu_knob2" then return CUL.sget(t) end return CUL.parse(t.sub)[CUL.key(t)] end
function CUL.list(t) return (t.kind == "cu_knob" or t.kind == "cu_knob2") and CU_KNOBS or CU_BTNS end
function CUL.find(t, id) for _, e in ipairs(CUL.list(t)) do if e[1] == id then return e end end end
function CUL.set(t, id)
  if t.kind == "cu_knob2" then return CUL.sset(t, id) end
  local a = CUL.parse(t.sub)
  a[CUL.key(t)] = id
  local parts = {}
  for i = 0, 15 do for _, pfx in ipairs({ "k", "b" }) do if a[pfx .. i] then parts[#parts + 1] = pfx .. i .. "=" .. a[pfx .. i] end end end
  local raw = table.concat(parts, ";")
  reaper.SetExtState(EXT, CUL.ext(t.sub), raw, true)
  CUL.raw[t.sub or 1] = raw
end
-- 29 nov. : rushes continus (texte avec une plage a..b) posables sur un knob de la page Custom (id rush_<id>)
function CUL.rushes()
  local out = {}
  for line in (reaper.GetExtState("NowUndo_Macros", "set") or ""):gmatch("[^\r\n]+") do
    local id, nm, tx = line:match("^M\t(%d+)\t[^\t]*\t([^\t]*)\t([^\t]*)")
    if id and tx:find("%d%a*%%?%s*%.%.%s*%-?%.?%d") then out[#out + 1] = { "rush_" .. id, (nm ~= "" and nm or tx) } end
  end
  return out
end
function CUL.text(t)
  local cid = CUL.get(t) or ""
  if cid:match("^rush_%d+$") then
    for _, e in ipairs(CUL.rushes()) do if e[1] == cid then return "Rush : " .. e[2], { 0.30, 0.85, 0.90 } end end
    return "Rush (supprime ?)", { 0.6, 0.4, 0.4 }
  end
  local e = CUL.find(t, CUL.get(t) or "")
  if not e then return (t.kind == "cu_btn") and "— (defaut du knob)" or ((t.kind == "cu_knob2") and "— (pas de push tenu)" or "— (aucune)"), { 0.45, 0.45, 0.5 } end
  return e[2], CUL.RGB[e[3]] or { 0.8, 0.8, 0.85 }
end
function CUL.menu(t)
  local cur = CUL.get(t)
  local items, ids = { (cur and "" or "!") .. ((t.kind == "cu_btn") and "(aucune = defaut du knob)"
    or ((t.kind == "cu_knob2") and "(aucun : pas de push tenu)" or "(aucune)")) }, { "" }
  for _, f in ipairs(CU_FAM_NAME) do
    local sub = {}
    for _, e in ipairs(CUL.list(t)) do
      if e[3] == f[1] and not (t.kind == "cu_knob2" and e[1] == "fx_type") then sub[#sub + 1] = e end   -- 2e parametre : pas l'effet du slot
    end
    for j, e in ipairs(sub) do
      local lab = ((j == #sub) and "<" or "") .. ((cur == e[1]) and "!" or "") .. e[2]
      if j == 1 then lab = ">" .. f[2] .. "|" .. lab end
      items[#items + 1] = lab; ids[#ids + 1] = e[1]
    end
  end
  if t.kind == "cu_knob" then                         -- 29 nov. : rushes continus (plages a..b)
    local rs = CUL.rushes()
    if #rs == 0 then items[#items + 1] = "#Rushes continus (aucun : ecrire une plage a..b dans un rush)"; ids[#ids + 1] = ""
    else
      for j, e in ipairs(rs) do
        local lab = ((j == #rs) and "<" or "") .. ((cur == e[1]) and "!" or "") .. e[2]:gsub("|", "/")
        if j == 1 then lab = ">Rushes continus|" .. lab end
        items[#items + 1] = lab; ids[#ids + 1] = e[1]
      end
    end
  end
  gfx.x, gfx.y = gfx.mouse_x, gfx.mouse_y
  local pick = gfx.showmenu(table.concat(items, "|"))
  if pick and pick >= 1 and ids[pick] then
    CUL.set(t, ids[pick] ~= "" and ids[pick] or nil)
    return true                                    -- (notify est definie plus bas : l'appelant affiche le message)
  end
  return false
end

--------------------------------------------------------------------------
-- V3.27 : ONGLETS par categorie. Chaque fonction a une cible « selection » (looper ou groupe selectionne) et une
-- cible par looper L1..L8 (id = <id>_L<n>) : un looper qui appartient a un groupe fait suivre tout le groupe.
--------------------------------------------------------------------------
local TABS = { "Pages", "Transport", "Playback", "Loop", "Slicer", "Cloud", "Output", "Twister", "Autres", "Modulation", "Dashboard" }   -- 9 dec. : touche 10 = ':' (clic sur l'onglet)
local TAB_SLOTS = { Transport = true, Playback = true, Loop = true, Slicer = true, Cloud = true, Output = true }
local ACT_TAB = {
  rec_overdub = "Transport", stop_play = "Transport", replace = "Transport", auto_rep = "Transport", multiply = "Transport",
  rerec = "Transport", restart = "Transport", clear = "Transport", clear_full = "Transport", clear_all = "Transport",
  clear_all_full = "Transport", undo = "Transport", redo = "Transport", auto = "Transport", part = "Transport",
  rec_dub_toggle = "Transport", drop_group = "Transport", dub_raw = "Transport",
  reverse = "Playback", auto_rev = "Playback", one_shot = "Playback", link = "Playback", warp = "Playback",
  speed_step = "Playback", pitch_step = "Playback", reset = "Playback",
  beat_repeat = "Loop", full_loop = "Loop", quantise_inout = "Loop",
  slicer = "Slicer", cloud = "Cloud", mute = "Output", top_in = "Pages", auxsel = "Output", looper_next = "Pages", looper_prev = "Pages",
}
local PAR_TAB = { density = "Transport", dens_len = "Transport", io_frac = "Loop", fade = "Loop", mix = "Output", degrad = "Output",
  stereo = "Output", fdbk = "Output", out_vol = "Output", sl_mix = "Slicer", cl_mix = "Cloud", br_mix = "Loop",
  warp_grid = "Playback", warp_force = "Playback", dub_raw = "Transport", fx_mix = "Output" }
local FAM_TAB = { play = "Output", pitch = "Playback", inout = "Loop", slicer = "Slicer", cloud = "Cloud" }
local NEW_TAB = { auto_thr = "Transport", pos = "Loop" }
-- actions qui ont une cible par looper (les actions globales : Clear All, Drop, Launch, Scenario... n'en ont pas)
local PER_ACT = { rec_overdub = 1, stop_play = 1, replace = 1, auto_rep = 1, multiply = 1, rerec = 1, clear = 1, clear_full = 1,
  undo = 1, redo = 1, auto = 1, reverse = 1, auto_rev = 1, one_shot = 1, link = 1, warp = 1, speed_step = 1, pitch_step = 1,
  reset = 1, beat_repeat = 1, full_loop = 1, quantise_inout = 1, slicer = 1, cloud = 1, mute = 1, dub_raw = 1 }
local FAM_NAME = { play = "Output", pitch = "Playback", inout = "Loop", slicer = "Slicer", cloud = "Cloud" }

-- 9 dec. : onglet MODULATION = tous les reglages de la page Twister 10 (modulation choisie). Execute par le script Twister
-- (nowundo_tw/tw_kcmd : "K,10,knob,valeur" pour un knob, "M,<id>" pour un push) : le Twister doit tourner.
for _, k in ipairs(CU_KNOBS) do
  if k[3] == "mod" then
    TARGETS[#TARGETS + 1] = { id = "mod:" .. k[1], name = k[2], cat = "Modulation", kind = "mod", knob = true, idx = CU_MODPOS[k[1]] }
  end
end
for _, b in ipairs(CU_BTNS) do
  if b[3] == "mod" then TARGETS[#TARGETS + 1] = { id = "mod:" .. b[1], name = b[2] .. "  (push)", cat = "Modulation", kind = "mod", bid = b[1] } end
end
for _, t in ipairs(TARGETS) do                      -- onglet de chaque cible existante
  if t.kind == "mod" then t.tab = "Modulation"
  elseif t.kind == "tw_knob" or t.kind == "tw_btn" or t.kind == "cu_knob" or t.kind == "cu_btn" or t.kind == "cu_knob2" then t.tab = "Twister"
  elseif t.kind == "nav" and t.nav and t.nav.what == "fxsel" then t.tab = "Autres"
  elseif t.kind == "nav" or t.kind == "ui" then t.tab = "Pages"
  elseif t.kind == "action" then t.tab = ACT_TAB[t.action] or "Autres"
  elseif t.kind == "param" then t.tab = PAR_TAB[t.id:sub(5)] or "Output"
  else t.tab = "Autres" end
  t.fn, t.slot = t.id, 0
  if t.kind == "action" and t.looper then t.fn, t.slot, t.cat = "act:restart", t.looper, "L" .. t.looper end   -- Restart Ln (individuel)
end

do  -- tous les reglages du catalogue Custom qui n'ont pas encore de cible (Speed, Pitch, Slicer, Cloud...) + In / Out / Width
  local have = {}
  for _, t in ipairs(TARGETS) do if t.kind == "param" then have[t.wr] = true end end
  for _, k in ipairs(CU_KNOBS) do
    if k[11] then
      TARGETS[#TARGETS + 1] = { id = "io:" .. k[11], name = k[2] .. "  (fraction de la boucle)", cat = "Loop", kind = "io",
                                io = k[11], def = k[8], tab = "Loop", fn = "io:" .. k[11], slot = 0 }
    elseif type(k[4]) == "number" and k[4] > 0 and not have[k[4]] then
      have[k[4]] = true
      local lo, hi = k[6], k[7]
      if k[1] == "speed" then lo, hi = 0.25, 4 end           -- comme la page 2 du Twister : 1/4 x .. 4 x
      TARGETS[#TARGETS + 1] = { id = "par:" .. k[1], name = k[2], cat = FAM_NAME[k[3]] or "Looper", kind = "param", wr = k[4], off = k[5],
                                lo = lo, hi = hi, def = k[8], curve = k[9] or 1, step = k[10],
                                tab = NEW_TAB[k[1]] or FAM_TAB[k[3]] or "Output", fn = "par:" .. k[1], slot = 0 }
    end
  end
end

local PRIO = { ["io:in"] = -10, ["io:out"] = -9, ["io:width"] = -8, ["par:speed"] = -10, ["par:pitch"] = -9, ["par:scale"] = -8,
               ["par:out_vol"] = -10, ["par:fdbk"] = -9 }
for _, t in ipairs(TARGETS) do t.prio = PRIO[t.id] end

do  -- une cible par looper
  local base = {}
  for _, t in ipairs(TARGETS) do base[#base + 1] = t end
  for _, t in ipairs(base) do
    local per = (t.kind == "param" or t.kind == "io") or (t.kind == "action" and PER_ACT[t.action] and not t.looper)
    if per and TAB_SLOTS[t.tab] then
      t.cat = "Selection"
      for i = 1, 8 do
        local v = {}
        for k, val in pairs(t) do v[k] = val end
        v.id, v.name, v.cat = t.id .. "_L" .. i, t.name .. "  L" .. i, "L" .. i
        v.looper, v.slot, v.grp = i, i, true
        TARGETS[#TARGETS + 1] = v
      end
    end
  end
end

local BY_ID = {}
for _, t in ipairs(TARGETS) do BY_ID[t.id] = t end

-- 9 dec. : LEARN DEPUIS LE DASHBOARD (page web, bouton MIDI). Une cible par objet appris (id "db:<cle>", onglet Dashboard),
-- liste gardee dans NowUndo_MIDILearn/dash_targets (aussi dans le modele) : lignes "cle\tcible\tfonction\tk|b\tmode\tnom".
-- Demande : NowUndo_MIDILearn/db_learn = "cle\tcible\tfonction\tk|b\tmode\tnom\ttemps" (ecrit par le pont web, "" = annuler).
-- Jeu : joue par le pont web (NowUndo_Twister_Web.lua) via nowundo_tw/db_midi : "N,cible,fonction,0..1" / "B,cible,fonction,1|0,mode".
-- Etat pour la page : NowUndo_MIDILearn/db_maps = "<cle en attente>|cle=MIDI|cle=MIDI..."
local DL = { wait = nil, wts = nil, pub = nil, t = -1, fbs = nil, sent = {}, got = {} }
function DL.add(key, s, f, kind, mode, name)
  local id = "db:" .. key
  local t = BY_ID[id]
  if not t then
    t = { id = id, cat = "Dashboard", kind = "dash", tab = "Dashboard", fn = id, slot = 0 }
    TARGETS[#TARGETS + 1] = t
    BY_ID[id] = t
  end
  t.s, t.f, t.knob, t.mode, t.lab = s, f, kind == "k", mode, name
  t.name = ((name ~= "" and name) or f) .. ((kind == "k") and "  (knob)" or ("  (bouton" .. (mode == "g" and " gate" or "") .. ")"))
  return t
end
function DL.save()
  local L = {}
  for _, t in ipairs(TARGETS) do
    if t.kind == "dash" then
      L[#L + 1] = table.concat({ t.id:sub(4), t.s, t.f, t.knob and "k" or "b", t.mode or "", ((t.lab or ""):gsub("[\t\r\n]", " ")) }, "\t")
    end
  end
  reaper.SetExtState(EXT, "dash_targets", table.concat(L, "\n"), true)
end
function DL.remove(id)
  BY_ID[id] = nil
  for k = #TARGETS, 1, -1 do if TARGETS[k].id == id then table.remove(TARGETS, k) end end
  DL.save()
end
function DL.load()
  for k = #TARGETS, 1, -1 do
    if TARGETS[k].kind == "dash" then BY_ID[TARGETS[k].id] = nil; table.remove(TARGETS, k) end
  end
  for line in (reaper.GetExtState(EXT, "dash_targets") or ""):gmatch("[^\r\n]+") do
    local key, s, f, kind, mode, name = line:match("^([^\t]+)\t([^\t]*)\t([^\t]+)\t([kb])\t([^\t]*)\t?(.*)$")
    if key then DL.add(key, s, f, kind, mode, name or "") end
  end
end

local CMD = {
  rec_overdub = 1, clear = 2, clear_part = 2, stop_play = 3,
  reverse = 50, auto_rev = 5, slicer = 6, cloud = 7, link = 8,   -- 50 = Reverse intelligent (JSFX)
  replace = 9, auto_rep = 10, clear_full = 11, part = 12,
  multiply = 13, undo = 14, redo = 15, restart = 16, rerec = 17,
  one_shot = 18, auto = 49, speed_step = 20, pitch_step = 21,
  full_loop = 22, quantise_inout = 23, clear_all = 2, clear_all_full = 11, mute = 37, warp = 38, dub_raw = 39,
  reset = 24, reset_all = 24, beat_repeat = 33, restart_all = 16, stop_all = 3,
}
-- DOUBLE APPUI (touche clavier ou MIDI, < 0,4 s) : la meme action sur les 8 loopers, comme CLEAR / RESET du Launchpad.
-- Le 1er appui a deja agi normalement (selection / groupe) ; le 2e lance la version globale.
local DOUBLE = { clear = "clear_all_full", clear_part = "clear_all_full", clear_full = "clear_all_full",
                 reset = "reset_all", stop_play = "stop_all" }   -- 9 dec. : plus de double appui sur Restart (Restart enchaines = ce looper seul)
local DOUBLE_S, last_on = 0.40, {}

--------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------
local maps = {}
local learn_id, learn_armed_t = nil, 0
local learn_add = false   -- V3.25 : Ctrl + clic sur Learn = AJOUTER cette fonction au controleur (sans retirer les autres)
local scroll, filter = 0, ""
local UIS = { tab = tonumber(reaper.GetExtState(EXT, "ui_tab")) or 2, slot = tonumber(reaper.GetExtState(EXT, "ui_slot")) or -1 }      -- onglet courant, looper affiche (-1 tous, 0 selection, 1..8)
local status_msg, status_t = "", 0
local midi_out_idx, last_seq = -1, 0
local last_cap = 0
local auto_next = true      -- apres un learn aux : passe au suivant (meme type)
local want_scroll_id = nil
local pickup = {}          -- id -> true : soft takeover (knobs sans retour)
local ui_open = true

local function notify(msg)
  status_msg = msg
  status_t = reaper.time_precise()
end

local function sanitize(str)
  return ((str or ""):gsub("[|\r\n]", "/"))
end

local function is_aux_id(id) return id:sub(1, 4) == "aux:" end

-- v2.7 : clavier. status KEYST, d1 = code touche Windows (VK) + modificateurs * 256 (1 Maj, 2 Ctrl, 4 Alt)
-- k[id] = code : touches apprises, SEPAREES des assignations MIDI (une fonction peut avoir les deux)
local KB = { ST = 256, prev = nil, down = {}, icpt = {}, warned = false, sig = nil, k = {} }
KB.NAMES = { [8] = "Retour", [9] = "Tab", [13] = "Entree", [19] = "Pause", [20] = "VerrMaj", [27] = "Echap", [32] = "Espace",
  [33] = "PgPrec", [34] = "PgSuiv", [35] = "Fin", [36] = "Debut", [37] = "Gauche", [38] = "Haut", [39] = "Droite", [40] = "Bas",
  [45] = "Inser", [46] = "Suppr", [106] = "Pav*", [107] = "Pav+", [109] = "Pav-", [110] = "Pav.", [111] = "Pav/",
  [186] = ";", [187] = "=", [188] = ",", [189] = "-", [190] = ".", [191] = "/", [192] = "`", [219] = "[", [220] = "\\", [221] = "]", [222] = "'" }
function KB.name(code)
  local vk, md = code % 256, math.floor(code / 256)
  local n = KB.NAMES[vk]
  if not n then
    if (vk >= 48 and vk <= 57) or (vk >= 65 and vk <= 90) then n = string.char(vk)
    elseif vk >= 96 and vk <= 105 then n = "Pav" .. (vk - 96)
    elseif vk >= 112 and vk <= 135 then n = "F" .. (vk - 111)
    else n = "#" .. vk end
  end
  return ((md & 2) ~= 0 and "Ctrl+" or "") .. ((md & 4) ~= 0 and "Alt+" or "") .. ((md & 1) ~= 0 and "Maj+" or "") .. n
end
local function save_maps()
  local lines, aux = {}, {}
  for id, m in pairs(maps) do
    if is_aux_id(id) then
      aux[#aux + 1] = string.format("%s|%d|%d|%d|%d|%d|%s",
        id, m.status or 0, m.ch or 0, m.d1 or 0,
        m.ret and 1 or 0, m.gate and 1 or 0, sanitize(m.dev))
    else
      lines[#lines + 1] = string.format("%s|%d|%d|%d|%d|%d|%d",
        id, m.status or 0, m.ch or 0, m.d1 or 0, m.d2 or -1,
        m.ret and 1 or 0, m.gate and 1 or 0)
    end
  end
  table.sort(lines)
  table.sort(aux)
  reaper.SetExtState(EXT, "maps", table.concat(lines, "\n"), true)
  reaper.SetExtState(EXT, "maps_aux", table.concat(aux, "\n"), true)
  local kl = {}
  for id, code in pairs(KB.k) do kl[#kl + 1] = id .. "|" .. code end
  table.sort(kl)
  reaper.SetExtState(EXT, "maps_kbd", table.concat(kl, "\n"), true)       -- v2.8 : touches clavier
  local pk = {}
  for id in pairs(pickup) do pk[#pk + 1] = id end
  table.sort(pk)
  reaper.SetExtState(EXT, "pickup", table.concat(pk, ","), true)
  -- peripherique de chaque map principale (aux l'a deja dans sa ligne)
  local devl = {}
  for id, m in pairs(maps) do
    if not is_aux_id(id) and m.dev and m.dev ~= "" then
      devl[#devl + 1] = id .. "|" .. sanitize(m.dev)
    end
  end
  table.sort(devl)
  reaper.SetExtState(EXT, "maps_dev", table.concat(devl, "\n"), true)
  -- NB : "midi_out" n'est PAS reecrit ici (sinon on ecrase le choix fait dans la fenetre Twister)
  reaper.SetExtState(EXT, "ui_scale", tostring(ui_scale), true)
end

local function load_maps()
  maps = {}
  DL.load()                                             -- 9 dec. : objets du Dashboard appris (avant de relire leurs maps)
  local raw = reaper.GetExtState(EXT, "maps") or ""
  for line in raw:gmatch("[^\n]+") do
    local id, st, ch, d1, d2, ret, gate = line:match("^([^|]+)|(%d+)|(%d+)|(%d+)|(%-?%d+)|(%d+)|(%d+)$")
    if id and BY_ID[id] then
      maps[id] = {
        status = tonumber(st), ch = tonumber(ch), d1 = tonumber(d1),
        d2 = tonumber(d2), ret = ret == "1", gate = gate == "1",
      }
    end
  end
  local rawa = reaper.GetExtState(EXT, "maps_aux") or ""
  for line in rawa:gmatch("[^\n]+") do
    local id, st, ch, d1, ret, gate, dev = line:match("^([^|]+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$")
    if id and BY_ID[id] then
      maps[id] = {
        status = tonumber(st), ch = tonumber(ch), d1 = tonumber(d1), d2 = -1,
        ret = ret == "1", gate = gate == "1", dev = dev or "",
      }
    end
  end
  for line in (reaper.GetExtState(EXT, "maps_dev") or ""):gmatch("[^\n]+") do
    local id, dev = line:match("^([^|]+)|(.*)$")
    if id and maps[id] and not is_aux_id(id) then maps[id].dev = dev end
  end
  KB.k = {}
  for line in (reaper.GetExtState(EXT, "maps_kbd") or ""):gmatch("[^\n]+") do
    local id, code = line:match("^([^|]+)|(%d+)$")
    if id and BY_ID[id] then KB.k[id] = tonumber(code) end
  end
  for id, m in pairs(maps) do                           -- v2.7 -> v2.8 : touches qui etaient rangees dans les maps MIDI
    if m.status == KB.ST then KB.k[id] = m.d1; maps[id] = nil end
  end
  pickup = {}
  for id in (reaper.GetExtState(EXT, "pickup") or ""):gmatch("[^,]+") do
    if BY_ID[id] then pickup[id] = true end
  end
  midi_out_idx = tonumber(reaper.GetExtState(EXT, "midi_out")) or -1
end

local function fighter_page()
  local p = tonumber(reaper.GetExtState(VL_SEC, "fighter_page")) or 1
  return math.max(1, math.min(NFIGHTER, math.floor(p)))
end

--------------------------------------------------------------------------
-- MIDI helpers
--------------------------------------------------------------------------
local function fmt_midi(m)
  if not m or not m.status then return "—" end
  local st = m.status
  if st == KB.ST then return "Touche " .. KB.name(m.d1 or 0) end
  if st == 0x90 or st == 0x80 then
    return string.format("Note ch%d n%d", m.ch + 1, m.d1)
  elseif st == 0xB0 then
    return string.format("CC ch%d #%d", m.ch + 1, m.d1)
  end
  return string.format("%02X ch%d %d", st, m.ch + 1, m.d1)
end

-- CSV : id,name,cat,status,ch,d1,d2,return,gate,midi
local function browse_save_csv()
  -- 1) extension js_ReaScriptAPI (recommandee)
  if reaper.JS_Dialog_BrowseForSaveFile then
    local rv, file = reaper.JS_Dialog_BrowseForSaveFile(
      "Exporter MIDI Learn (CSV)", "", "nowundo_midi_learn.csv",
      "CSV files (.csv)\0*.csv\0All files\0*.*\0")
    if rv and file and file ~= "" then
      if not file:lower():match("%.csv$") then file = file .. ".csv" end
      return file
    end
    return nil
  end
  -- 2) SWS
  if reaper.BR_Win32_GetSaveFileName then
    local file = reaper.BR_Win32_GetSaveFileName("Exporter MIDI Learn (CSV)", "", "CSV files|*.csv||")
    if file and file ~= "" then
      if not file:lower():match("%.csv$") then file = file .. ".csv" end
      return file
    end
    return nil
  end
  -- 3) Fallback : chemin complet a taper
  local def = "nowundo_midi_learn.csv"
  local proj = reaper.GetProjectPath("") or ""
  if proj ~= "" then
    if not proj:match("[/\\]$") then proj = proj .. "/" end
    def = proj .. "nowundo_midi_learn.csv"
  end
  local ok, fname = reaper.GetUserInputs("Export CSV — indique le chemin complet", 1,
    "Chemin complet du fichier CSV:,extrawidth=420", def)
  if ok and fname and fname ~= "" then return fname end
  return nil
end

local function export_csv()
  local fname = browse_save_csv()
  if not fname then return end
  local lines = { "id,name,cat,status,ch,d1,d2,return,gate,midi,dev" }
  local ids = {}
  for id in pairs(maps) do ids[#ids + 1] = id end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local m = maps[id]
    local t = BY_ID[id]
    local name = (t and t.name or id):gsub('"', "'")
    local cat = (t and t.cat or ""):gsub('"', "'")
    lines[#lines + 1] = string.format('%s,"%s","%s",%d,%d,%d,%d,%d,%d,"%s","%s"',
      id, name, cat,
      m.status or 0, m.ch or 0, m.d1 or 0, m.d2 or -1,
      m.ret and 1 or 0, m.gate and 1 or 0, fmt_midi(m), ((m.dev or ""):gsub('"', "'")))
  end
  local f = io.open(fname, "w")
  if not f then
    notify("Export impossible: " .. tostring(fname))
    return
  end
  f:write(table.concat(lines, "\n") .. "\n")
  f:close()
  local short = fname:match("([^/\\]+)$") or fname
  notify("Export: " .. short .. " (" .. (#lines - 1) .. " maps)")
end

local function import_csv()
  local rv, fname = reaper.GetUserFileNameForRead("", "Importer MIDI Learn (CSV)", "csv")
  if not rv or not fname or fname == "" then return end
  local f = io.open(fname, "r")
  if not f then
    notify("Import impossible: " .. tostring(fname))
    return
  end
  local content = f:read("*a") or ""
  f:close()
  local n, first = 0, true
  for line in content:gmatch("[^\r\n]+") do
    if first then
      first = false
      if line:lower():find("^id,") then goto cont end
    end
    local id, st, ch, d1, d2, ret, gate = line:match(
      '^([^,]+),"[^"]*","[^"]*",(%d+),(%d+),(%d+),(%-?%d+),(%d+),(%d+)'
    )
    if not id then
      id, st, ch, d1, d2, ret, gate = line:match(
        "^([^,]+),[^,]*,[^,]*,(%d+),(%d+),(%d+),(%-?%d+),(%d+),(%d+)"
      )
    end
    if id and BY_ID[id] then
      local q = {}
      for qs in line:gmatch('"([^"]*)"') do q[#q + 1] = qs end
      maps[id] = {
        status = tonumber(st), ch = tonumber(ch), d1 = tonumber(d1),
        d2 = tonumber(d2), ret = ret == "1", gate = gate == "1",
        dev = (id:sub(1, 4) == "aux:") and (q[4] or "") or ((q[4] and q[4] ~= "") and q[4] or nil),
      }
      n = n + 1
    end
    ::cont::
  end
  save_maps()
  notify(string.format("Import: %d mappings", n))
end


-- Sortie MIDI : on memorise le NOM du port (l'index change quand on branche/debranche un controleur).
-- Nom memorise mais port absent => on n'envoie rien (jamais de port choisi "a la place").
local function out_by_name(name, idx)
  if name and name ~= "" and reaper.GetNumMIDIOutputs then
    for i = 0, (reaper.GetNumMIDIOutputs() or 0) - 1 do
      local ok, nm = reaper.GetMIDIOutputName(i, "")
      if ok and nm == name then return i end
    end
    return -1
  end
  return idx or -1
end

local out_cache = { t = -10, idx = -1 }
local function cur_out()
  local t = reaper.time_precise()
  if t - out_cache.t > 1 then
    out_cache.t = t
    out_cache.idx = out_by_name(reaper.GetExtState(EXT, "midi_out_name"),
      tonumber(reaper.GetExtState(EXT, "midi_out")) or -1)
  end
  return out_cache.idx
end

local function send_return(m, vel_or_val)
  if not m or not m.ret then return end
  local out = cur_out()
  if out < 0 then return end
  if not reaper.SendMIDIMessageToHardware then return end
  local d2 = math.max(0, math.min(127, math.floor(vel_or_val or 0)))
  if m.status == 0x90 or m.status == 0x80 then
    pcall(reaper.SendMIDIMessageToHardware, out, string.char(0x90 + m.ch, m.d1, d2))
  elseif m.status == 0xB0 then
    pcall(reaper.SendMIDIMessageToHardware, out, string.char(0xB0 + m.ch, m.d1, d2))
  end
end

--------------------------------------------------------------------------
-- gmem engine
--------------------------------------------------------------------------
local function gbase(looper, part)
  return 1000 + (looper - 1) * 600 + ((part or 1) - 1) * 200
end

local function alive(i)
  reaper.gmem_attach(GMEM)
  if (reaper.gmem_read(1000 + (i - 1) * 600) or 0) <= 0 then return false end
  if (reaper.time_precise() - (reaper.gmem_read(130 + (i - 1)) or 0)) > 3.0 then return false end
  return true
end

local function sel_looper()
  return math.max(1, math.min(8, tonumber(reaper.GetExtState(VL_SEC, "sel_looper")) or 1))
end

local function sel_group()
  return math.max(0, math.min(4, tonumber(reaper.GetExtState(VL_SEC, "sel_group")) or 0))
end

local function group_of(i)
  reaper.gmem_attach(GMEM)
  local g = math.floor((reaper.gmem_read(DASH_BASE + i) or 0) + 0.5)
  return (g >= 1 and g <= 4) and g or 0
end

-- Inhibition de groupe : pad GROUPE maintenu sur le Launchpad ou bouton "Inhibe groupe" maintenu ici
local function group_inhibited()
  return reaper.GetExtState(VL_SEC, "group_inhibit") == "1"
      or reaper.GetExtState(VL_SEC, "group_inhibit_ml") == "1"
end

local function targets()
  if group_inhibited() then return { sel_looper() } end
  local g = sel_group()
  if g > 0 then
    local t = {}
    for i = 1, 8 do if group_of(i) == g then t[#t + 1] = i end end
    if #t > 0 then return t end
  end
  return { sel_looper() }
end

-- Membres a piloter quand on agit sur le looper i : tout son groupe (sauf si « inhibe groupe » est maintenu)
local function group_members(i)
  if group_inhibited() then return { i } end
  local g = group_of(i)
  if g == 0 then return { i } end
  local t = {}
  for k = 1, 8 do if group_of(k) == g then t[#t + 1] = k end end
  return #t > 0 and t or { i }
end

local function active_part(looper)
  local ap = reaper.gmem_read(gbase(looper, 1) + 42) or 1
  if ap < 1 or ap > 3 then ap = 1 end
  return ap
end

local PRESS = { prev = nil, t = nil }   -- NowUndo V3.22 : heure estimee de l'appui MIDI (REC cale sur l'appui)
local function write_cmd(looper, cmd, arg)
  if not cmd then return end
  reaper.gmem_attach(GMEM)
  local b = gbase(looper, active_part(looper))
  if arg ~= nil then reaper.gmem_write(b + 49, arg) end
  reaper.gmem_write(950, PRESS.t or reaper.time_precise()); reaper.gmem_write(951, b + 48)
  reaper.gmem_write(b + 48, cmd)
end

-- V3.25 : 3 boites a parametres par looper (+180/+181, +195/+196, +197/+198) -> un controleur peut ecrire plusieurs
-- parametres d'un coup (cumul, Dry/Wet des effets). Boites pleines : file d'attente videe aux cycles suivants
-- (une valeur plus recente du meme parametre remplace l'ancienne).
local PQ = { q = {} }
function PQ.try(b, id, value)
  for _, o in ipairs({ 180, 195, 197 }) do
    local cur = reaper.gmem_read(b + o) or 0
    if cur == 0 or cur == id then
      reaper.gmem_write(b + o + 1, value); reaper.gmem_write(b + o, id)
      return true
    end
  end
  return false
end
function PQ.flush()
  if not next(PQ.q) then return end
  reaper.gmem_attach(GMEM)
  local keep = {}
  for _, e in ipairs(PQ.q) do if not PQ.try(e.b, e.id, e.v) then keep[#keep + 1] = e end end
  PQ.q = keep
end
local function write_param(looper, id, value)
  reaper.gmem_attach(GMEM)
  local b = gbase(looper, active_part(looper))
  for _, e in ipairs(PQ.q) do if e.b == b and e.id == id then e.v = value return end end
  if not PQ.try(b, id, value) then PQ.q[#PQ.q + 1] = { b = b, id = id, v = value } end
end

-- In / Out / Width d'un looper, valeur = fraction de la boucle. REGLE ABSOLUE : le MIDI Learn n'a pas de mode, donc
-- In et Out sont AUTONOMES (In = commande 1 : Out reste ; Out = commande 2 : In reste ; Width = commande 3 : In reste).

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
local function io_write(i, which, n)
  reaper.gmem_attach(GMEM)
  local b = gbase(i, active_part(i))
  local len = NU_IO(b, 46)
  if len <= 0 then return end
  local in_s = NU_IO(b, 44)
  local w_s = NU_IO(b, 45)
  if which == "in" then
    local new_in = math.max(0, math.min(math.min(len, in_s + w_s), n * len))
    reaper.gmem_write(b + 161, new_in); reaper.gmem_write(b + 160, 1)
  elseif which == "out" then
    local out = math.max(in_s, math.min(len, n * len))
    reaper.gmem_write(b + 162, out); reaper.gmem_write(b + 160, 2)
  else
    local w = math.max(0, math.min(len - in_s, n * len))
    reaper.gmem_write(b + 162, w); reaper.gmem_write(b + 160, 3)
  end
end

local SCN_CMD = { scn_validate = "validate", scn_prev = "prev", scn_next = "next", scn_capture = "toggle", scn_script = "script" }
local function fire_action(action, args, looper, follow)
  if action == "top_in" or action == "auxsel" then   -- 27 nov. : IN / LOOPER et sends de la selection -> Launchpad
    local c = action == "top_in" and "topin_tog" or ("auxsel_" .. tostring(args or 1) .. "_tog")
    local cur = reaper.GetExtState("NowUndo_VLcmd", "q")
    reaper.SetExtState("NowUndo_VLcmd", "q", cur .. string.format("%s\t%.3f\n", c, reaper.time_precise()), false)
    return
  end
  if action == "rec_dub_toggle" then                 -- 9 dec. (soir) : mode REC>DUB bascule dans le JSFX (cmd 53), sans le Launchpad
    local s = sel_looper(); if alive(s) then write_cmd(s, 53, 0) end
    return
  end
  if action == "drop_group" or action == "looper_next" or action == "looper_prev" then   -- drop / looper suivant-precedent : file de commandes lue par le Launchpad
    local cur = reaper.GetExtState("NowUndo_VLcmd", "q")
    reaper.SetExtState("NowUndo_VLcmd", "q", cur .. string.format("%s\t%.3f\n", action, reaper.time_precise()), false)
    return
  end
  if SCN_CMD[action] then          -- [SCN] file de commandes lue par NowUndo_Scenario.lua
    local cur = reaper.GetExtState("NowUndo_Scn", "cmd")
    reaper.SetExtState("NowUndo_Scn", "cmd", cur .. string.format("%s\t%.3f\n", SCN_CMD[action], reaper.time_precise()), false)
    if action == "scn_script" then                   -- 9 dec. : diagnostic (fichier, jamais de message) : la commande est-elle partie ?
      pcall(function()
        local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_scn_diag.txt", "a")
        if f then f:write(os.date("%H:%M:%S "), "MIDI Learn : commande 'script' envoyee au Scenario\n"); f:close() end
      end)
    end
    return
  end
  if action == "launch_go" or action == "launch_cancel" or action == "sync_toggle" then
    reaper.SetExtState(VL_SEC, "midi_ui", action, false)
    return
  end
  local cmd = CMD[action]
  if looper then   -- action ciblee sur UN looper precis (Restart L3 : lui seul ; les autres L n : tout son groupe)
    for _, i in ipairs(follow and group_members(looper) or { looper }) do
      if alive(i) then write_cmd(i, cmd, args) end
    end
    return
  end
  if action == "clear_all" or action == "clear_all_full" or action == "reset_all" or action == "restart_all" then
    for i = 1, 8 do if alive(i) then write_cmd(i, cmd) end end
    return
  end
  if action == "stop_all" then                       -- arrete les loopers qui jouent (pas de bascule : les arretes restent arretes)
    reaper.gmem_attach(GMEM)
    for i = 1, 8 do
      if alive(i) then
        local st = reaper.gmem_read(gbase(i, active_part(i)) + 2) or 0
        if st >= 2 and st <= 6 then write_cmd(i, cmd) end
      end
    end
    return
  end
  for _, i in ipairs(targets()) do
    if alive(i) then write_cmd(i, cmd, args) end
  end
end

-- Le Launchpad ne lit pas le GMEM pour la selection : on passe par le meme canal que le Display (miroir) :
-- ExtState nowundo_vl/state + rev, que le Launchpad relit a chaque cycle (VL.sync_poll).
local function vl_sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    local ta, tb = type(a), type(b)
    if ta ~= tb then return ta < tb end
    return a < b
  end)
  return keys
end
local function vl_ser(v)
  local tv = type(v)
  if tv == "number" then return math.type(v) == "integer" and tostring(v) or string.format("%.17g", v)
  elseif tv == "boolean" then return tostring(v)
  elseif tv == "string" then return string.format("%q", v)
  elseif tv == "table" then
    local parts = {}
    for _, k in ipairs(vl_sorted_keys(v)) do parts[#parts + 1] = "[" .. vl_ser(k) .. "]=" .. vl_ser(v[k]) end
    return "{" .. table.concat(parts, ",") .. "}"
  end
  return "nil"
end
local vl_edit_n = 0
local function vl_state_edit(fn)
  local raw = reaper.GetExtState(VL_SEC, "state")
  if raw == "" then return false end          -- Launchpad (ou Display) pas lance
  local f = load("return " .. raw, "vl_state", "t", {})
  if not f then return false end
  local ok, t = pcall(f)
  if not ok or type(t) ~= "table" then return false end
  fn(t)
  vl_edit_n = vl_edit_n + 1
  reaper.SetExtState(VL_SEC, "state", vl_ser(t), false)
  reaper.SetExtState(VL_SEC, "rev", "learn:" .. vl_edit_n .. ":" .. string.format("%.3f", reaper.time_precise()), false)
  return true
end

local function fire_ui(ui)
  if ui.sel_looper then
    local i = ui.sel_looper
    vl_state_edit(function(t)
      t.sel_looper = i
      t.sel_group = (type(t.group_of) == "table" and t.group_of[i]) or 0   -- comme follow_group() du Launchpad
    end)
    reaper.SetExtState(VL_SEC, "sel_looper", tostring(i), false)   -- lecture immediate (Twister, pas suivants)
    -- V3.27 : selectionner un looper amene le Twister sur la page 9 « Looper » (sauf pages verrouillees ou page demandee)
    if not ui.fighter and reaper.GetExtState(VL_SEC, "tw_lock") ~= "1" then
      vl_state_edit(function(t) t.fighter_page = 9 end)
      reaper.SetExtState(VL_SEC, "fighter_page", "9", false)
    end
  end
  if ui.sel_group then
    local g = ui.sel_group
    vl_state_edit(function(t) t.sel_group = g end)   -- sinon VL.render (Launchpad) ecrase sel_group a la frame suivante
    reaper.SetExtState(VL_SEC, "sel_group", tostring(ui.sel_group), false)
    reaper.SetExtState(VL_SEC, "midi_ui", "sel_group:" .. ui.sel_group, false)
  end
  if ui.page then reaper.SetExtState(VL_SEC, "midi_ui", "page:" .. ui.page, false) end
  if ui.fighter then
    local n = math.max(1, math.min(NFIGHTER, math.floor(ui.fighter)))
    local was7 = (tonumber(reaper.GetExtState(VL_SEC, "fighter_page")) or 1) == 7
    if ui.cusub or (n == 7 and was7) then
      local sub = ui.cusub or ((math.floor(tonumber(reaper.GetExtState(VL_SEC, "tw_cu_sub")) or 1) % 4) + 1)
      reaper.SetExtState(VL_SEC, "tw_cu_sub", tostring(sub), true)
    end
    vl_state_edit(function(t) t.fighter_page = n end)
    reaper.SetExtState(VL_SEC, "fighter_page", tostring(n), false)
  end
  if ui.status then reaper.SetExtState(VL_SEC, "midi_ui", "status:" .. ui.status, false) end
  if ui.twlock then
    local on = reaper.GetExtState(VL_SEC, "tw_lock") ~= "1"
    reaper.SetExtState(VL_SEC, "tw_lock", on and "1" or "0", true)
    notify(on and "Pages du Twister VERROUILLEES" or "Pages du Twister : suivent les actions")
  end
end

local function wrap(v, lo, hi)
  if v > hi then return lo elseif v < lo then return hi end
  return v
end

-- Encodeur relatif : complement a 2 (1 / 127) ou offset binaire (65 / 63)
local function rel_dir(v)
  if v >= 1 and v <= 32 then return 1 end
  if v >= 96 then return -1 end
  if v >= 33 and v <= 63 then return -1 end
  if v >= 65 and v <= 95 then return 1 end
  return 0
end


local function fire_nav(nav, dir)
  if dir == 0 then return end
  if nav.what == "looper" then
    -- saute les loopers absents ; si aucun n'est vivant, ne fait rien
    local cur = sel_looper()
    local nxt = cur
    for _ = 1, 8 do
      nxt = wrap(nxt + dir, 1, 8)
      if alive(nxt) then break end
    end
    if nxt ~= cur and alive(nxt) then fire_ui({ sel_looper = nxt }) end
  elseif nav.what == "fighter" then
    fire_ui({ fighter = wrap(fighter_page() + dir, 1, NFIGHTER) })
  elseif nav.what == "fxsel" then
    -- pas cumules tant que le script Twister ne les a pas consommes (un tour d'encodeur = plusieurs evenements)
    local cur = tonumber(reaper.GetExtState("NowUndo_FX", "step")) or 0
    reaper.SetExtState("NowUndo_FX", "step", tostring(math.max(-200, math.min(200, cur + dir))), false)
  end
end

-- Page active → parametre pour knob idx 0..15
local function tw_apply_knob(idx, norm)
  local page = fighter_page()
  reaper.gmem_attach(GMEM)
  if page == 1 then
    local looper = math.floor(idx / 2) + 1
    local is_out = (idx % 2) == 1
    if not alive(looper) then return end
    local b = gbase(looper, active_part(looper))
    local len = NU_IO(b, 46)
    if len <= 0 then return end
    local in_s = NU_IO(b, 44)
    local w_s = NU_IO(b, 45)
    if is_out then
      local out = math.max(in_s, math.min(len, norm * len))
      reaper.gmem_write(b + 162, out)
      reaper.gmem_write(b + 160, 2)
    else
      local out = in_s + w_s
      local new_in = math.max(0, math.min(out, norm * len))
      reaper.gmem_write(b + 161, new_in)
      reaper.gmem_write(b + 160, 1)
    end
  elseif page == 2 then
    local looper = (idx % 8) + 1
    if not alive(looper) then return end
    if idx < 8 then write_param(looper, 4, norm * 48 - 24)
    else write_param(looper, 3, 2 ^ (norm * 4 - 2)) end
  elseif page == 3 then
    local looper = (idx % 8) + 1
    if not alive(looper) then return end
    if idx < 8 then write_param(looper, 22, norm * 2)
    else write_param(looper, 19, norm * 2) end
  elseif page == 4 then
    local map = {
      [0] = {50, 0.01, 0.8}, [1] = {51, 30, 1000}, [2] = {16, 10, 2000}, [3] = {34, 0, 100},
      [4] = {47, 1, 32}, [5] = {48, 0, 64}, [6] = {49, 1, 4}, [7] = {14, 0, 5},
      [8] = {15, 0, 5}, [9] = {32, 0, 1},
      [12] = {42, 0, 127}, [13] = {44, 0, 3000}, [15] = {43, 0, 1},
    }
    local spec = map[idx]
    if not spec then return end
    local v = spec[2] + norm * (spec[3] - spec[2])
    for _, i in ipairs(targets()) do if alive(i) then write_param(i, spec[1], v) end end
  elseif page == 5 then
    local map = {
      [0] = {26, 0, 1}, [1] = {27, 0, 1}, [2] = {28, 0, 1}, [3] = {35, 0, 100},
      [4] = {38, 0, 100}, [5] = {40, 0.1, 4}, [6] = {41, 0, 100}, [7] = {39, 0, 2},
    }
    local spec = map[idx]
    if not spec then return end
    local v = spec[2] + norm * (spec[3] - spec[2])
    for _, i in ipairs(targets()) do if alive(i) then write_param(i, spec[1], v) end end
  end
end

local function tw_apply_btn(idx, down)
  if not down then return end
  local page = fighter_page()
  if page == 1 then
    local looper = math.floor(idx / 2) + 1
    local is_out = (idx % 2) == 1
    if not alive(looper) or is_out then return end
    local b = gbase(looper, active_part(looper))
    local len = NU_IO(b, 46)
    if len > 0 then
      reaper.gmem_write(b + 161, 0); reaper.gmem_write(b + 160, 1)
      reaper.gmem_write(b + 162, len); reaper.gmem_write(b + 160, 2)
    end
  elseif page == 2 then
    local looper = (idx % 8) + 1
    if not alive(looper) then return end
    if idx < 8 then write_param(looper, 4, 0) else write_param(looper, 3, 1) end
  elseif page == 3 then
    local looper = (idx % 8) + 1
    if not alive(looper) then return end
    if idx < 8 then write_param(looper, 22, 1) else write_param(looper, 19, 1) end
  end
end

-- v2.5 : reglages continus "param"
local function param_value(t, n)
  n = math.max(0, math.min(1, n))
  local v
  if t.curve == "log" and t.lo > 0 then v = t.lo * (t.hi / t.lo) ^ n
  else v = t.lo + (n ^ (type(t.curve) == "number" and t.curve or 1)) * (t.hi - t.lo) end
  if t.step then v = math.floor(v / t.step + 0.5) * t.step end
  return v
end
local function param_norm(t, v)
  if t.curve == "log" and t.lo > 0 then
    return math.max(0, math.min(1, math.log(math.max(v, t.lo) / t.lo) / math.log(t.hi / t.lo)))
  end
  local n = math.max(0, math.min(1, (v - t.lo) / (t.hi - t.lo)))
  return n ^ (1 / (type(t.curve) == "number" and t.curve or 1))
end
local function param_write(t, v)
  for _, i in ipairs(t.looper and group_members(t.looper) or targets()) do
    if alive(i) then
      write_param(i, t.wr, v)
      if t.also then for _, w in ipairs(t.also) do write_param(i, w, v) end end
    end
  end
end
-- Soft takeover (Pickup coche) : la valeur entrante est ignoree tant qu'elle n'a pas rejoint / croise la valeur actuelle
local pk_par = {}
local function param_pickup_ok(t, n)
  local s = t.looper or sel_looper()
  if not alive(s) or type(t.off) ~= "number" then return true end
  reaper.gmem_attach(GMEM)
  local cur = param_norm(t, reaper.gmem_read(gbase(s, active_part(s)) + t.off) or t.def)
  local now = reaper.time_precise()
  local st = pk_par[t.id]
  if not st then st = { eng = false }; pk_par[t.id] = st end
  if st.eng and st.t_set and (now - st.t_set) > 0.3 and math.abs(cur - (st.last or cur)) > 0.03 then
    st.eng = false; st.prev = nil                    -- modifie ailleurs (UI, Twister...) : on re-attrape
  end
  if not st.eng then
    local d = n - cur
    if math.abs(d) <= 0.02 or (st.prev and st.prev * d < 0) then st.eng = true end
    st.prev = d
    if not st.eng then return false end
  end
  st.last, st.t_set = n, now
  return true
end

-- v2.5 : NAVIGATION AUTO du Twister (meme regle que le Launchpad). Valeur = BOUTON de page (1 Vol, 2 Pitch, 3 In/Out...)
local AUTO_TW = { slicer = 4, cloud = 5, speed_step = 2, pitch_step = 2,               -- V3.27 : 9 = page Looper (avant : 1 = Volume)
                  rec_overdub = 9, rerec = 9, clear_all = 9, clear_all_full = 9, quantise_inout = 3 }
-- Relache -> Volume (page 1) : couper Slicer / Cloud, pitch revenu a 0, speed revenu a 100 %.
local function auto_twister(action, looper, args)
  local pg = AUTO_TW[action]
  if not pg or reaper.GetExtState(VL_SEC, "tw_lock") == "1" then return end   -- pages verrouillees : rappel manuel seulement
  local s = looper or sel_looper()
  if alive(s) then
    reaper.gmem_attach(GMEM)
    local b = gbase(s, active_part(s))
    if action == "slicer" or action == "cloud" then
      local on = (action == "slicer") and ((reaper.gmem_read(b + 8) or 0) == 1) or ((reaper.gmem_read(b + 24) or 0) > 0.5)
      if on then pg = 9 end                                        -- on coupe le mode -> Volume
    elseif action == "pitch_step" then
      local np = math.max(-48, math.min(48, (reaper.gmem_read(b + 4) or 0) + (tonumber(args) or 12)))
      if math.abs(np) < 0.01 then pg = 9 end
    elseif action == "speed_step" then
      local ns = math.max(0.01, math.min(100, (reaper.gmem_read(b + 3) or 1) * (2 ^ ((tonumber(args) or 12) / 12))))
      if math.abs(ns - 1) < 0.001 then pg = 9 end
    end
  end
  fire_ui({ fighter = pg })
end

-- 9 dec. : APPUI LONG (1 s, comme les pads du Launchpad) sur un REC ou un REVERSE appris.
--   REC     : bascule REC>DUB + prise vide en cours annulee (JSFX cmd 51 : arg 1 = mode on, 2 = off) ; REC part toujours a l'appui.
--   REVERSE : AUTO REVERSE (JSFX cmd 50, arg 1) ; l'appui court a deja agi (reverse on / sortie de l'Auto Reverse).
-- (9 dec. soir : plus besoin du Launchpad, tout passe par le JSFX.) CC : seulement si ce bouton a deja envoye un relachement (valeur 0),
-- sinon un bouton sans relachement ferait toujours un appui long.
local RECL = { t = nil, id = nil, mask = 0, act = nil, cc0 = {} }
local function recl_note(tgt, m, velocity, is_on, is_off)
  if tgt.kind ~= "action" or (tgt.action ~= "rec_overdub" and tgt.action ~= "reverse") or m.gate then return end
  local rel = is_off or (m.status == 0xB0 and (velocity or 0) == 0)
  if rel then
    if m.status == 0xB0 then RECL.cc0[tgt.id] = true end
    if RECL.id == tgt.id then RECL.t = nil; RECL.id = nil end
    return
  end
  if not is_on or (m.status == 0xB0 and not RECL.cc0[tgt.id]) then return end
  local list = tgt.looper and (tgt.grp and group_members(tgt.looper) or { tgt.looper }) or targets()
  local mask = 0
  for _, i in ipairs(list) do mask = mask | (1 << (i - 1)) end
  RECL.t = reaper.time_precise(); RECL.id = tgt.id; RECL.mask = mask; RECL.act = tgt.action
end
local function recl_tick(now)
  if RECL.t and now - RECL.t >= 1.0 then
    reaper.gmem_attach(GMEM)
    local want = ((reaper.gmem_read(6090) or 0) > 0.5) and 2 or 1      -- REC>DUB : on si off, off si on
    for i = 1, 8 do
      if RECL.mask & (1 << (i - 1)) ~= 0 and alive(i) then
        if RECL.act == "reverse" then write_cmd(i, 50, 1) else write_cmd(i, 51, want) end
      end
    end
    RECL.t = nil; RECL.id = nil
  end
end
local RT = { t = 0, sent = {}, got = {} }   -- retour MIDI reel des learns classiques (defini plus bas)
local function execute_target(tgt, m, velocity, is_on, is_off)
  recl_note(tgt, m, velocity, is_on, is_off)
  if tgt.kind == "dash" then                         -- 9 dec. : objet du Dashboard, joue par le pont web
    local c
    if tgt.knob then
      if m.status == 0xB0 then c = string.format("N,%s,%s,%.4f", tgt.s, tgt.f, velocity / 127) end
    elseif is_on or is_off then
      c = "B," .. tgt.s .. "," .. tgt.f .. "," .. (is_on and "1" or "0") .. "," .. ((tgt.mode ~= "" and tgt.mode) or "n")
    end
    if c then reaper.SetExtState("nowundo_tw", "db_midi", reaper.GetExtState("nowundo_tw", "db_midi") .. c .. "\n", false) end
    if tgt.knob and m.status == 0xB0 then DL.got[tgt.id] = math.floor(velocity) end   -- retour : ne pas renvoyer ce que le controleur vient d'envoyer
    return
  end
  if tgt.kind == "param" then
    if m.status == 0xB0 then
      local n = velocity / 127
      if pickup[tgt.id] and not param_pickup_ok(tgt, n) then return end
      param_write(tgt, param_value(tgt, n))
      RT.got[tgt.id] = math.floor(velocity)
    elseif is_on then
      param_write(tgt, tgt.def)                      -- note / push : valeur par defaut
    end
    return
  end
  if tgt.kind == "io" then                           -- In / Out / Width : fraction de la boucle, autonomes
    local list = tgt.looper and group_members(tgt.looper) or targets()
    if m.status == 0xB0 then
      for _, i in ipairs(list) do if alive(i) then io_write(i, tgt.io, velocity / 127) end end
    elseif is_on then
      for _, i in ipairs(list) do if alive(i) then io_write(i, tgt.io, tgt.def or 0) end end
    end
    return
  end
  if tgt.kind == "mod" then                          -- 9 dec. : Modulation (page Twister 10), joue par le script Twister
    local c
    if tgt.knob then
      if m.status == 0xB0 then c = string.format("K,10,%d,%.4f", tgt.idx, velocity / 127) end
    elseif is_on then c = "M," .. tgt.bid end
    if c then reaper.SetExtState("nowundo_tw", "tw_kcmd", reaper.GetExtState("nowundo_tw", "tw_kcmd") .. c .. ";", false) end
    return
  end
  -- Twister : applique ET renvoye par le script Twister. Ici on ne fait rien
  -- (avant : "Return" renvoyait 127 a chaque tick de knob => l'anneau sautait a fond).
  if tgt.kind == "tw_knob" or tgt.kind == "tw_btn" then return end
  if tgt.kind == "action" then
    if is_on and not tgt.looper and DOUBLE[tgt.action] then
      local tn = reaper.time_precise()
      if last_on[tgt.id] and tn - last_on[tgt.id] <= DOUBLE_S then
        last_on[tgt.id] = nil
        fire_action(DOUBLE[tgt.action], nil, nil)
        return
      end
      last_on[tgt.id] = tn
    end
    if is_on then auto_twister(tgt.action, tgt.looper, tgt.args) end   -- v2.5 : AVANT l'action (l'etat lu est celui d'avant)
    if m.gate then
      if is_on or is_off then fire_action(tgt.action, tgt.args, tgt.looper, tgt.grp) end
    else
      if is_on then fire_action(tgt.action, tgt.args, tgt.looper, tgt.grp) end
    end
  elseif tgt.kind == "ui" and tgt.ui.inhibit then
    if is_on then reaper.SetExtState(VL_SEC, "group_inhibit_ml", "1", false)
    elseif is_off then reaper.SetExtState(VL_SEC, "group_inhibit_ml", "0", false) end
    return
  elseif tgt.kind == "ui" then
    if is_on then fire_ui(tgt.ui) end
  elseif tgt.kind == "nav" then
    if tgt.nav.abs then
      if m.status == 0xB0 then
        reaper.SetExtState("NowUndo_FX", "abs", string.format("%.4f", math.max(0, math.min(1, velocity / 127))), false)
      end
      return
    end
    if tgt.nav.rel then
      if m.status == 0xB0 then fire_nav(tgt.nav, rel_dir(velocity)) end
      return
    elseif is_on then
      fire_nav(tgt.nav, tgt.nav.dir)
    end
  elseif tgt.kind == "tw_knob" or tgt.kind == "tw_btn" then
    -- Applique par le script Twister (lit les memes maps ExtState)
  end
  if RT.known(tgt) then return end                  -- etat reel renvoye par RT.poll
  if is_on then send_return(m, 127) end
  if is_off then send_return(m, 0) end
end

--------------------------------------------------------------------------
-- MIDI poll
--------------------------------------------------------------------------
local function parse_midi_msg(msg)
  if not msg or #msg < 2 then return nil end
  local b1 = msg:byte(1)
  local st, ch = b1 & 0xF0, b1 & 0x0F
  local d1, d2 = msg:byte(2) or 0, msg:byte(3) or 0
  if st == 0x80 then return { status = 0x90, ch = ch, d1 = d1, d2 = 0, note_off = true } end
  if st == 0x90 or st == 0xB0 then return { status = st, ch = ch, d1 = d1, d2 = d2 } end
  return nil
end

local dev_cache = {}
local function dev_name(dev)
  if type(dev) ~= "number" then return "" end
  local n = dev_cache[dev]
  if n == nil then
    n = ""
    if reaper.GetMIDIInputName then
      local ok, nm = reaper.GetMIDIInputName(math.floor(dev) & 0xFFFF, "")
      if ok and nm then n = nm end
    end
    if n ~= "" then dev_cache[dev] = n end
  end
  return n
end

local function is_ignored_dev(dname)
  local low = dname:lower()
  for _, sub in ipairs(IGNORE_DEV_SUBSTR) do
    if low:find(sub, 1, true) then return true end
  end
  return false
end

-- Le message appartient-il a un learn aux ? (alors les maps principales l'ignorent)
-- V3.25 : une affectation ne repond QU'A l'appareil sur lequel elle a ete apprise. Ancienne affectation sans appareil :
-- lignes Twister (tw:) = Twister seulement ; autres = seulement les appareils deja utilises par au moins une affectation.
-- Un appareil sur lequel rien n'est appris (ex. QuNeo) ne declenche donc plus rien.
local function dev_ok(id, m, dn)
  if m.dev and m.dev ~= "" then return m.dev == dn end
  if not dn or dn == "" then return true end
  local low = dn:lower()
  if id:match("^tw:") then return (low:find("twister", 1, true) or low:find("fighter", 1, true)) ~= nil end
  for _, o in pairs(maps) do if o.dev == dn then return true end end
  return false
end
local function matches_aux(ev, dn)
  for id, m in pairs(maps) do
    if is_aux_id(id) and m.status == ev.status and m.ch == ev.ch and m.d1 == ev.d1
       and dev_ok(id, m, dn) then
      return true
    end
  end
  return false
end

local function advance_learn(from_id)
  local t = BY_ID[from_id]
  if not (auto_next and t and (t.kind == "aux_knob" or t.kind == "aux_btn")) then return end
  local found = false
  for _, x in ipairs(TARGETS) do
    if found and x.cat == t.cat and x.kind == t.kind then
      learn_id = x.id
      learn_armed_t = reaper.time_precise()
      want_scroll_id = x.id
      return
    end
    if x.id == from_id then found = true end
  end
end

-- Flux du dernier message appris : un knob qui continue de tourner ne doit PAS etre appris
-- sur la ligne suivante (auto-suivant) => sinon un meme CC finit assigne a plusieurs fonctions.
local LEARN_QUIET = 0.6   -- le controleur appris doit etre immobile ce temps avant d'apprendre la ligne suivante
local learn_block = nil   -- { dn, st, ch, t } : controleur (peripherique + canal + type) du dernier learn

local function ev_key(ev, dn)
  return ev.status .. ":" .. ev.ch .. ":" .. ev.d1 .. "@" .. (dn or "")
end

-- 1 message (meme peripherique) = 1 seule fonction : on retire les AUTRES assignations identiques.
local function steal_assignment(new_id, ev, dn)
  local removed = {}
  local new_aux = is_aux_id(new_id)
  for id, m in pairs(maps) do
    if id ~= new_id and is_aux_id(id) == new_aux
       and m.status == ev.status and m.ch == ev.ch and m.d1 == ev.d1 then
      local a, b = m.dev or "", dn or ""
      if a == b or a == "" or b == "" then
        maps[id] = nil
        removed[#removed + 1] = BY_ID[id] and BY_ID[id].name or id
      end
    end
  end
  return removed
end

-- V3.27 : MIDI LEARN DES RUSHES. Le learn se fait dans la fenetre Rushes (NowUndo_Scenario) ; le MIDI est range AVEC le
-- rush (9e champ de la ligne M de NowUndo_Macros/set : "status:ch:d1@appareil"). Ce script ecoute et declenche :
-- demande  NowUndo_MIDILearn/rush_learn = "id<TAB>temps"  ->  reponse  rush_learned = "id<TAB>cle<TAB>texte<TAB>temps"
-- declenchement : ligne "id<TAB><TAB>heure de l'appui<TAB>on|off" dans NowUndo_Scn/mcr (cible vide = selection du Launchpad)
-- gate : appui = on, relachement = off ; autres : un appui = un declenchement (CC : passage au-dessus de 63)
local RL = { binds = {}, rev = nil, t = -1e9, learn = nil, learn_t = 0, last = {}, n = 0 }
function RL.poll(now)
  if now - RL.t < 0.3 then return end
  RL.t = now
  local rq = reaper.GetExtState(EXT, "rush_learn")
  local id, ts = rq:match("^(%d+)\t([%d%.]+)")
  if id and now - tonumber(ts) < 120 then
    if RL.learn ~= tonumber(id) then RL.learn = tonumber(id); RL.learn_t = now end
  else RL.learn = nil end
  local rev = reaper.GetExtState("NowUndo_Macros", "rev")
  if rev == RL.rev then return end
  RL.rev = rev
  RL.binds, RL.n = {}, 0
  for line in (reaper.GetExtState("NowUndo_Macros", "set") or ""):gmatch("[^\r\n]+") do
    local f = {}
    for w in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = w end
    if f[1] == "M" and tonumber(f[2]) and (f[9] or "") ~= "" then
      local st, ch, d1, dv = f[9]:match("^(%d+):(%d+):(%d+)@(.*)$")
      if st then
        RL.binds[#RL.binds + 1] = { id = tonumber(f[2]), status = tonumber(st), ch = tonumber(ch), d1 = tonumber(d1), dev = dv,
                                    gate = (f[8] == "1"), cont = (f[5] or ""):find("%d%s*%.%.%s*%-?%d") ~= nil }
        RL.n = RL.n + 1
      end
    end
  end
end
-- message pendant un learn de rush : renvoie true s'il a ete consomme
function RL.try_learn(ev, dn, now)
  if not RL.learn or ev.status == KB.ST then return false end
  if now - RL.learn_t < 0.05 then return true end
  if ev.note_off or ev.d2 == 0 then return true end
  local key = ev.status .. ":" .. ev.ch .. ":" .. ev.d1 .. "@" .. (dn or "")
  local shared = {}
  for mid, m in pairs(maps) do
    if m.status == ev.status and m.ch == ev.ch and m.d1 == ev.d1 and (m.dev == nil or m.dev == "" or m.dev == dn) then
      shared[#shared + 1] = BY_ID[mid] and BY_ID[mid].name or mid
    end
  end
  local txt = fmt_midi(ev) .. (dn ~= "" and (" @" .. dn) or "")
  reaper.SetExtState(EXT, "rush_learned", string.format("%d\t%s\t%s\t%.3f", RL.learn, key,
    txt .. (#shared > 0 and ("   (pilote aussi dans le MIDI Learn : " .. table.concat(shared, ", ") .. ")") or ""), now), false)
  reaper.SetExtState(EXT, "rush_learn", "", false)
  notify("Rush appris ← " .. txt)
  RL.learn = nil
  return true
end
function RL.fire(ev, dn)
  if RL.n == 0 or ev.status == KB.ST then return end
  for _, b in ipairs(RL.binds) do
    if b.cont and ev.status == 0xB0 and b.status == ev.status and b.ch == ev.ch and b.d1 == ev.d1 and b.dev == (dn or "") then
      -- 29 nov. : rush continu appris sur un CC = le CC parcourt les plages a..b (le Scenario lit NowUndo_Scn/cx_<id>)
      reaper.SetExtState("NowUndo_Scn", "cx_" .. b.id, string.format("%.4f", (ev.d2 or 0) / 127), false)
    elseif b.status == ev.status and b.ch == ev.ch and b.d1 == ev.d1 and b.dev == (dn or "") then
      local k = b.id .. "#" .. ev.status .. ":" .. ev.d1
      local on = not ev.note_off and ev.d2 > (ev.status == 0xB0 and 63 or 0)
      local was = RL.last[k]
      RL.last[k] = on
      local gst = nil
      if on and not was then gst = b.gate and "on" or ""
      elseif not on and was and b.gate then gst = "off" end
      if gst then
        local cur = reaper.GetExtState("NowUndo_Scn", "mcr")
        reaper.SetExtState("NowUndo_Scn", "mcr", cur .. string.format("%d\t\t%.3f\t%s\n", b.id, PRESS.t or reaper.time_precise(), gst), false)
      end
    end
  end
end

-- 9 dec. : demande de learn venue du Dashboard + etat publie pour la page
function DL.poll(now)
  if now - DL.t < 0.15 then return end
  DL.t = now
  local rq = reaper.GetExtState(EXT, "db_learn")
  local key, s, f, kind, mode, name, ts = rq:match("^([^\t]+)\t([^\t]*)\t([^\t]+)\t([kb])\t([^\t]*)\t([^\t]*)\t([%d%.]+)$")
  if key and ts ~= DL.wts and now - tonumber(ts) < 120 then
    DL.wts = ts
    if DL.wait and DL.wait ~= "db:" .. key and not maps[DL.wait] and not KB.k[DL.wait] then DL.remove(DL.wait) end
    local t = DL.add(key, s, f, kind, mode, name)
    DL.save()
    learn_id, learn_armed_t, learn_add, learn_block = t.id, now, false, nil
    DL.wait = t.id
    for k, nm in ipairs(TABS) do if nm == "Dashboard" then UIS.tab = k end end
    want_scroll_id = t.id
    notify("Dashboard : bouge un controle MIDI pour « " .. t.name .. " »")
  elseif rq == "" and DL.wait and learn_id == DL.wait then
    learn_id = nil
    notify("Learn annule (Dashboard)")
  end
  if DL.wait and learn_id ~= DL.wait then            -- appris (ou annule) : la page n'attend plus
    if not maps[DL.wait] and not KB.k[DL.wait] then DL.remove(DL.wait) end
    DL.wait = nil
    reaper.SetExtState(EXT, "db_learn", "", false)
  end
  local p = {}
  for _, t in ipairs(TARGETS) do
    if t.kind == "dash" then
      local m = maps[t.id]
      local tx = (m and (m.status or 0) > 0 and fmt_midi(m)) or (KB.k[t.id] and ("Touche " .. KB.name(KB.k[t.id]))) or nil
      if tx then p[#p + 1] = t.id:sub(4) .. "=" .. (tx:gsub("[|=;,\t\r\n]", " ")) end
    end
  end
  local pub = (DL.wait and DL.wait:sub(4) or "") .. "|" .. table.concat(p, "|")
  if pub ~= DL.pub then DL.pub = pub; reaper.SetExtState(EXT, "db_maps", pub, false); DL.sent = {} end
  -- 9 dec. : RETOUR vers le controleur (case Return) : etat reel calcule par le pont web (db_fb), envoye quand il change
  for key, v in reaper.GetExtState(EXT, "db_fb"):gmatch("([^|=]+)=(%d+)") do
    local id, val = "db:" .. key, tonumber(v)
    local m = maps[id]
    if not (m and m.ret) then DL.sent[id] = nil                 -- Return decoche : renvoye des qu'on le recoche
    elseif DL.sent[id] ~= val then
      DL.sent[id] = val
      if DL.got[id] ~= val then send_return(m, val) end
      DL.got[id] = nil
    end
  end
end

-- 9 dec. (soir) : VRAI RETOUR MIDI des learns classiques (case Return) : etat reel du looper vise (selection ou looper nomme),
-- envoye quand il change. Bouton = 127 allume / 0 eteint (REC, PLAY, Reverse, Slicer, Cloud...), knob « param » = valeur 0..127.
-- Actions sans etat connu (Clear, Undo, Restart...) : l'ancien echo de l'appui reste. Twister / Dashboard : gere ailleurs.
RT.ST = {                                              -- action -> etat du looper i (nil = pas d'etat connu)
  rec_overdub = function(st) return st == 1 or st == 3 or st == 8 end,
  stop_play = function(st) return st >= 2 and st <= 6 end,
  replace = function(st) return st == 4 or st == 5 end,
  auto_rep = function(st) return st == 5 end,
  multiply = function(st) return st == 6 end,
}
RT.GM = { reverse = 17, auto_rev = 18, cloud = 24, beat_repeat = 189, mute = 199, auto = 43, link = 9, warp = 156, dub_raw = 159 }
function RT.state(t, i)
  reaper.gmem_attach(GMEM)
  local b = gbase(i, active_part(i))
  if t.kind == "param" then
    if type(t.off) ~= "number" then return nil end
    return math.floor(param_norm(t, reaper.gmem_read(b + t.off) or t.def) * 127 + 0.5)
  end
  if t.kind ~= "action" then return nil end
  local f = RT.ST[t.action]
  local st = math.floor((reaper.gmem_read(b + 2) or 0) + 0.5)
  if f then return f(st) and 127 or 0 end
  if t.action == "slicer" then return math.floor((reaper.gmem_read(b + 8) or 0) + 0.5) == 1 and 127 or 0 end
  local o = RT.GM[t.action]
  if o then return (reaper.gmem_read(b + o) or 0) > 0.5 and 127 or 0 end
  return nil
end
function RT.known(t)
  return t.kind == "param" or (t.kind == "action" and (RT.ST[t.action] or RT.GM[t.action] or t.action == "slicer") and true or false)
end
function RT.poll(now)
  if now - RT.t < 0.1 then return end
  RT.t = now
  for _, t in ipairs(TARGETS) do
    local m = maps[t.id]
    if m and m.ret and (m.status or 0) > 0 and RT.known(t) then
      local i = t.looper or sel_looper()
      local v = alive(i) and RT.state(t, i) or nil
      if v == nil then RT.sent[t.id] = nil
      elseif RT.sent[t.id] ~= v then
        RT.sent[t.id] = v
        if RT.got[t.id] ~= v then send_return(m, v) end    -- pas d'echo de la valeur que le controleur vient d'envoyer
        RT.got[t.id] = nil
      end
    else
      RT.sent[t.id] = nil                                  -- Return decoche : renvoye des qu'on le recoche
    end
  end
end

local function handle_event(msg, dev, kev)
  local dn, ev
  if kev then dn, ev = "clavier", kev                -- v2.7 : evenement clavier (voir process_keys)
  else
    dn = dev_name(dev)
    if dn ~= "" and is_ignored_dev(dn) then return end
    ev = parse_midi_msg(msg)
  end
  if not ev then return end
  local now = reaper.time_precise()
  if RL.try_learn(ev, dn, now) then return end         -- V3.27 : learn d'un rush (fenetre Rushes)

  if learn_id then
    -- Pendant un learn : rien n'est execute, le message sert uniquement a apprendre.
    -- Tant que le controleur qu'on vient d'apprendre continue d'envoyer (meme peripherique, meme canal,
    -- meme type : couvre aussi les sliders 14 bits MSB/LSB ou a messages multiples), on ignore.
    if learn_block and learn_block.dn == dn and learn_block.st == ev.status and learn_block.ch == ev.ch
       and (now - learn_block.t) < LEARN_QUIET then
      learn_block.t = now
      notify("Learn: relache le controleur " .. (BY_ID[learn_id] and ("avant « " .. BY_ID[learn_id].name .. " »") or ""))
      return
    end
    learn_block = nil
    local is_off = ev.note_off or ((ev.status == 0x90 or ev.status == KB.ST) and ev.d2 == 0)
    local lt = BY_ID[learn_id]
    if ev.status == KB.ST and lt and (lt.kind == "tw_knob" or lt.kind == "tw_btn" or lt.kind == "aux_knob" or lt.kind == "aux_btn") then
      if not is_off then notify("Clavier : pas pour les knobs / push du Twister (ils sont lus par le script Twister)") end
      return
    end
    if ev.status == KB.ST and (now - learn_armed_t) > 0.05 and not is_off then
      -- v2.8 : une TOUCHE s'ajoute a l'assignation MIDI (elle ne la remplace pas) ; 1 touche = 1 seule fonction
      local done_id, removed = learn_id, {}
      for id, code in pairs(KB.k) do
        if id ~= done_id and code == ev.d1 and not learn_add then KB.k[id] = nil; removed[#removed + 1] = BY_ID[id] and BY_ID[id].name or id end
      end
      KB.k[done_id] = ev.d1
      local msgtxt = "Learned " .. (BY_ID[done_id] and BY_ID[done_id].name or done_id) .. " ← Touche " .. KB.name(ev.d1)
      if #removed > 0 then msgtxt = msgtxt .. "   (retire de: " .. table.concat(removed, ", ") .. ")" end
      notify(msgtxt)
      learn_id = nil
      learn_block = { dn = dn, st = ev.status, ch = ev.ch, t = now }
      save_maps()
      advance_learn(done_id)
      return
    end
    if ev.status ~= KB.ST and (now - learn_armed_t) > 0.05 and not is_off then
      local done_id = learn_id
      local removed, shared = {}, {}
      if learn_add then                                 -- cumul : on garde les autres fonctions de ce controleur
        for id, m in pairs(maps) do
          if id ~= done_id and m.status == ev.status and m.ch == ev.ch and m.d1 == ev.d1 and is_aux_id(id) == is_aux_id(done_id) then
            shared[#shared + 1] = BY_ID[id] and BY_ID[id].name or id
          end
        end
      else
        removed = steal_assignment(done_id, ev, dn)
      end
      maps[done_id] = {
        status = ev.status, ch = ev.ch, d1 = ev.d1, d2 = -1,
        ret = maps[done_id] and maps[done_id].ret or false,
        gate = maps[done_id] and maps[done_id].gate or false,
        dev = dn,
      }
      local msgtxt = "Learned " .. (BY_ID[done_id] and BY_ID[done_id].name or done_id) .. " ← " .. fmt_midi(maps[done_id])
      if dn ~= "" then msgtxt = msgtxt .. " @" .. dn end
      if #removed > 0 then msgtxt = msgtxt .. "   (retire de: " .. table.concat(removed, ", ") .. ")" end
      if #shared > 0 then msgtxt = msgtxt .. "   (pilote aussi: " .. table.concat(shared, ", ") .. ")" end
      notify(msgtxt)
      learn_id = nil
      learn_block = { dn = dn, st = ev.status, ch = ev.ch, t = now }
      save_maps()
      advance_learn(done_id)
    end
    return
  end

  if ev.status == KB.ST then                            -- v2.8 : touches clavier (table separee)
    for id, code in pairs(KB.k) do
      local tgt = BY_ID[id]
      if tgt and code == ev.d1 then
        local m = maps[id]
        local mk = { status = KB.ST, ch = 0, d1 = code, gate = m and m.gate or false, ret = false }
        execute_target(tgt, mk, ev.d2, ev.d2 > 0, ev.d2 == 0)
      end
    end
    return
  end
  RL.fire(ev, dn)                                       -- V3.27 : rushes appris (independants des maps)
  -- Un message appris en aux (pour CE peripherique) n'est jamais traite par les maps principales.
  if matches_aux(ev, dn) then return end

  for id, m in pairs(maps) do
    if not is_aux_id(id) and m.status == ev.status and m.ch == ev.ch and m.d1 == ev.d1
       and dev_ok(id, m, dn) then
      local tgt = BY_ID[id]
      if tgt then
        local is_on, is_off = false, false
        if ev.status == 0x90 or ev.status == KB.ST then
          if ev.note_off or ev.d2 == 0 then is_off = true else is_on = true end
        elseif ev.status == 0xB0 then
          if m.gate or (tgt.kind == "ui" and tgt.ui.inhibit) or (tgt.kind == "dash" and not tgt.knob) then
            if ev.d2 > 0 then is_on = true else is_off = true end
          else
            if ev.d2 > 0 then is_on = true end
          end
        end
        execute_target(tgt, m, ev.d2, is_on, is_off)
      end
    end
  end
end

local function process_midi()
  if not reaper.MIDI_GetRecentInputEvent then return end
  -- MIDI_GetRecentInputEvent(0) = le plus RECENT. On collecte puis on traite du plus ancien au plus recent
  -- (avant : plus recent d'abord => une valeur de knob ancienne ecrasait la derniere, et le feedback
  -- renvoyait cette vieille valeur au controleur = "le knob se bat contre moi").
  local evs, newest = {}, nil
  for i = 0, 255 do
    local seq, msg, ts, dev = reaper.MIDI_GetRecentInputEvent(i)
    if not seq or seq == 0 then break end
    if i == 0 then newest = seq end
    if last_seq ~= 0 and seq <= last_seq then break end
    evs[#evs + 1] = { msg = msg, dev = dev }
  end
  if newest then last_seq = newest end
  local tnow = reaper.time_precise()
  local prev = PRESS.prev or tnow
  PRESS.prev = tnow
  if #evs > 0 then PRESS.t = tnow - math.min(tnow - prev, 0.1) * 0.5 end
  for k = #evs, 1, -1 do handle_event(evs[k].msg, evs[k].dev) end
  PRESS.t = nil
end

--------------------------------------------------------------------------
-- UI
--------------------------------------------------------------------------
--------------------------------------------------------------------------
-- Modele : instantane de toutes les assignations (principales + aux), pickup, sorties, exclusifs.
-- Fichier : nowundo_midi_learn_model.txt, dans le dossier du script. Charge par defaut au demarrage.
-- Boutons / touches : T sauver | L recharger | E exporter | I importer | M demarrer sur modele on/off
--------------------------------------------------------------------------
local TPL_KEYS = { "maps", "maps_aux", "maps_dev", "pickup", "midi_out", "midi_out_name", "custom", "custom2", "custom3", "custom4", "maps_kbd",
                  "customg", "custom2g", "custom3g", "custom4g", "customs", "custom2s", "custom3s", "custom4s", "dash_targets" }   -- + 2e parametre   -- 9 dec. : Push Custom en Gate
local model_blob = nil          -- contenu du modele tel que sauve/charge (pour detecter les modifications)
local model_dirty_t, model_dirty = -10, false

local function model_all_keys()
  local keys = {}
  for _, k in ipairs(TPL_KEYS) do keys[#keys + 1] = k end
  for p = 1, NFIGHTER do
    for _, k in ipairs({ "aux_out_", "aux_out_name_", "aux_excl_" }) do keys[#keys + 1] = k .. p end
  end
  return keys
end

local function esc(v) return (v:gsub("\\", "\\\\"):gsub("\n", "\\n"):gsub("\r", "")) end
local function unesc(v)
  return (v:gsub("\\(.)", function(c) if c == "n" then return "\n" end return c end))
end

local function model_serialize()
  local out = { "NOWUNDO_MIDI_MODEL 1" }
  for _, k in ipairs(model_all_keys()) do
    out[#out + 1] = k .. "\t" .. esc(reaper.GetExtState(EXT, k) or "")
  end
  return table.concat(out, "\n") .. "\n"
end

local function read_text(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local t = f:read("*a"); f:close()
  return t
end

local function write_text(path, text)
  local f = io.open(path, "w")
  if not f then return false end
  f:write(text); f:close()
  return true
end

local function model_apply(text)
  if not text or not text:find("^NOWUNDO_MIDI_MODEL") then return false end
  local allowed = {}
  for _, k in ipairs(model_all_keys()) do allowed[k] = true end
  for line in text:gmatch("[^\r\n]+") do
    local k, v = line:match("^([^\t]+)\t(.*)$")
    if k and allowed[k] then reaper.SetExtState(EXT, k, unesc(v), true) end
  end
  load_maps()
  learn_id, learn_block = nil, nil
  out_cache.t = -10
  return true
end

local function count_maps()
  local n = 0
  for _ in pairs(maps) do n = n + 1 end
  return n
end

local function save_template()
  save_maps()
  local text = model_serialize()
  if write_text(MODEL_FILE, text) then
    model_blob = text
    model_dirty = false
    notify("Modele sauve (" .. count_maps() .. " maps) : nowundo_midi_learn_model.txt")
    return true
  end
  notify("Sauvegarde impossible : " .. MODEL_FILE)
  return false
end

-- Migration : ancien modele stocke dans les ExtState (versions <= 2.2) -> fichier
local function migrate_old_template()
  if reaper.GetExtState(EXT, "tpl_exists") ~= "1" then return nil end
  local out = { "NOWUNDO_MIDI_MODEL 1" }
  for _, k in ipairs(model_all_keys()) do
    out[#out + 1] = k .. "\t" .. esc(reaper.GetExtState(EXT, "tpl_" .. k) or "")
  end
  local text = table.concat(out, "\n") .. "\n"
  write_text(MODEL_FILE, text)
  return text
end

local function load_template(silent)
  local text = read_text(MODEL_FILE) or migrate_old_template()
  if not text then
    if not silent then notify("Aucun modele : clique 'Sauver modele'") end
    return false
  end
  if not model_apply(text) then
    if not silent then notify("Modele illisible : " .. MODEL_FILE) end
    return false
  end
  model_blob = model_serialize()
  model_dirty = false
  if not silent then notify("Modele charge (" .. count_maps() .. " maps)") end
  return true
end

local function export_model()
  save_maps()
  local text = model_serialize()
  local fname
  if reaper.JS_Dialog_BrowseForSaveFile then
    local rv, file = reaper.JS_Dialog_BrowseForSaveFile("Exporter le modele MIDI Learn", SCRIPT_DIR,
      "nowundo_midi_learn_export.txt", "Modele (.txt)\0*.txt\0All files\0*.*\0")
    if rv and file and file ~= "" then fname = file end
  else
    local ok, f = reaper.GetUserInputs("Exporter le modele — chemin complet", 1,
      "Chemin complet:,extrawidth=420", SCRIPT_DIR .. "nowundo_midi_learn_export.txt")
    if ok and f and f ~= "" then fname = f end
  end
  if not fname then return end
  if not fname:lower():match("%.txt$") then fname = fname .. ".txt" end
  if write_text(fname, text) then
    notify("Exporte : " .. (fname:match("([^/\\]+)$") or fname))
  else
    notify("Export impossible : " .. fname)
  end
end

local function import_model()
  local rv, fname = reaper.GetUserFileNameForRead(SCRIPT_DIR .. "nowundo_midi_learn_export.txt",
    "Importer un modele MIDI Learn", "txt")
  if not rv or not fname or fname == "" then return end
  local text = read_text(fname)
  if not model_apply(text) then
    notify("Fichier invalide : " .. (fname:match("([^/\\]+)$") or fname))
    return
  end
  notify("Importe (" .. count_maps() .. " maps) — 'Sauver modele' pour en faire le modele par defaut")
end

local function filtered_list()
  local out, f = {}, filter:lower()
  if f ~= "" then                                    -- recherche : tout le catalogue, sans onglet
    for _, t in ipairs(TARGETS) do
      if t.name:lower():find(f, 1, true) or t.cat:lower():find(f, 1, true) then out[#out + 1] = t end
    end
    return out
  end
  local tab = TABS[UIS.tab] or TABS[1]
  local groups, order = {}, {}
  for _, t in ipairs(TARGETS) do
    if t.tab == tab then
      local g = groups[t.fn]
      if not g then g = {}; groups[t.fn] = g; order[#order + 1] = t.fn end
      g[#g + 1] = t
    end
  end
  local idx = {}
  for k, fn in ipairs(order) do idx[fn] = k end
  table.sort(order, function(a, b)
    local pa, pb = groups[a][1].prio or 0, groups[b][1].prio or 0
    if pa ~= pb then return pa < pb end
    return idx[a] < idx[b]
  end)
  local slots = TAB_SLOTS[tab]
  for _, fn in ipairs(order) do
    local rows = groups[fn]
    table.sort(rows, function(a, b) return a.slot < b.slot end)
    local pick = {}
    for _, t in ipairs(rows) do
      if not slots or UIS.slot < 0 or t.slot == UIS.slot then pick[#pick + 1] = t end
    end
    if slots and UIS.slot < 0 and #pick > 1 then out[#out + 1] = { hdr = true, name = rows[1].name } end
    for _, t in ipairs(pick) do out[#out + 1] = t end
  end
  return out
end

local function hit_col(x, cols)
  for _, c in ipairs(cols) do
    if x >= c.x and x < c.x + c.w then return c.id end
  end
end

local function mouse_click()
  local cap = gfx.mouse_cap
  local c = (cap & 1) == 1 and (last_cap & 1) == 0
  last_cap = cap
  return c
end

local function set_zoom(delta)
  ui_scale = math.max(0.85, math.min(2.5, ui_scale + delta))
  reaper.SetExtState(EXT, "ui_scale", tostring(ui_scale), true)
  notify(string.format("Zoom %.0f%%", ui_scale * 100))
end

local function draw()
  local w, h = gfx.w, gfx.h
  local ROW_H = S(26)
  local HEADER_H = S(146)
  local COLS = layout_cols()
  local font_title = S(17)
  local font_body = S(13)
  local font_small = S(12)

  gfx.set(0.10, 0.10, 0.12)
  gfx.rect(0, 0, w, h, 1)

  gfx.set(0.14, 0.14, 0.16)
  gfx.rect(0, 0, w, HEADER_H, 1)
  gfx.setfont(1, "Arial", font_title, "b")
  gfx.set(0.95, 0.45, 0.40)
  gfx.x, gfx.y = S(10), S(6)
  gfx.drawstr("Dripsody MIDI Learn  (9dec-retour2)")   -- 9 dec. : version visible (onglet Modulation)

  local nmap = 0
  for _ in pairs(maps) do nmap = nmap + 1 end
  gfx.setfont(1, "Arial", font_small)
  gfx.set(0.7, 0.7, 0.7)
  gfx.x, gfx.y = S(220), S(8)
  gfx.drawstr(string.format("%d maps  |  Twister page %d (%s)  |  zoom %.0f%%",
    nmap, fighter_page(), FIGHTER_NAMES[fighter_page()] or "?", ui_scale * 100))

  if RL.learn then
    gfx.set(1, 0.4, 0.2)
    gfx.x, gfx.y = S(10), S(32)
    gfx.drawstr("LEARN D'UN RUSH (fenetre Rushes) — note ou CC…")
  elseif learn_id then
    gfx.set(1, 0.4, 0.2)
    gfx.x, gfx.y = S(10), S(32)
    gfx.drawstr("LEARNING: " .. (BY_ID[learn_id] and BY_ID[learn_id].name or learn_id) .. " — note ou CC…")
  elseif status_msg ~= "" and reaper.time_precise() - status_t < 3 then
    gfx.set(0.5, 0.9, 0.6)
    gfx.x, gfx.y = S(10), S(32)
    gfx.drawstr(status_msg)
  else
    gfx.set(0.55, 0.55, 0.6)
    gfx.x, gfx.y = S(10), S(32)
    gfx.drawstr((RL.n > 0 and ("Rushes appris : " .. RL.n .. " (fenetre Rushes)  |  ") or "") .. "1-9 onglet  0 tout afficher  |  K pickup en bloc  R return en bloc  I bloque touches  |  F filtre  S sauver  O OUT  |  Esc")
  end

  local y0 = HEADER_H
  gfx.set(0.18, 0.18, 0.20)
  gfx.rect(0, y0, w, ROW_H, 1)
  gfx.setfont(1, "Arial", font_body, "b")
  gfx.set(0.8, 0.8, 0.85)
  for _, c in ipairs(COLS) do
    gfx.x, gfx.y = c.x, y0 + S(5)
    gfx.drawstr(c.title)
  end

  local list = filtered_list()
  local visible = math.floor((h - y0 - ROW_H - S(8)) / ROW_H)
  if visible < 1 then visible = 1 end
  if want_scroll_id then
    for k, tt in ipairs(list) do
      if tt.id == want_scroll_id then
        if k <= scroll + 1 or k > scroll + visible - 1 then scroll = math.max(0, k - 3) end
        break
      end
    end
    want_scroll_id = nil
  end
  if scroll > math.max(0, #list - visible) then scroll = math.max(0, #list - visible) end
  if scroll < 0 then scroll = 0 end

  local mx, my = gfx.mouse_x, gfx.mouse_y
  local clicked = mouse_click()

  -- Barre MODELE : boutons cliquables + etat (modele a jour / modifie)
  do
    local by, bh = S(56), S(24)
    local bx = S(10)
    gfx.setfont(1, "Arial", font_small, "b")
    local startup_on = reaper.GetExtState(EXT, "tpl_open") ~= "0"
    local btns = {
      { "Sauver modele",   save_template, { 0.22, 0.45, 0.28 } },
      { "Recharger modele", function()
          if reaper.MB("Remplacer TOUTES les assignations actuelles par le modele ?", "Dripsody MIDI Learn", 4) == 6 then load_template() end
        end, { 0.25, 0.35, 0.55 } },
      { "Exporter...",     export_model, { 0.30, 0.30, 0.34 } },
      { "Importer...",     import_model, { 0.30, 0.30, 0.34 } },
      { "Demarrer sur modele : " .. (startup_on and "OUI" or "NON"), function()
          reaper.SetExtState(EXT, "tpl_open", startup_on and "0" or "1", true)
          notify(startup_on and "Demarrage : derniere session" or "Demarrage : charge le MODELE")
        end, startup_on and { 0.20, 0.40, 0.40 } or { 0.45, 0.28, 0.20 } },
    }
    for _, b in ipairs(btns) do
      local bw = math.floor(gfx.measurestr(b[1])) + S(20)
      local hov = mx >= bx and mx < bx + bw and my >= by and my < by + bh
      local c = b[3]
      gfx.set(c[1] + (hov and .12 or 0), c[2] + (hov and .12 or 0), c[3] + (hov and .12 or 0))
      gfx.rect(bx, by, bw, bh, 1)
      gfx.set(1, 1, 1)
      gfx.x, gfx.y = bx + S(10), by + math.floor((bh - gfx.texth) / 2)
      gfx.drawstr(b[1])
      if clicked and hov then b[2]() end
      bx = bx + bw + S(6)
    end
    -- etat du modele (recalcule 1 fois par seconde)
    local now = reaper.time_precise()
    if now - model_dirty_t > 1.0 then
      model_dirty_t = now
      model_dirty = (model_blob ~= nil) and (model_serialize() ~= model_blob)
    end
    local txt, col
    if not model_blob then txt, col = "Aucun modele sauve", { 0.9, 0.6, 0.3 }
    elseif model_dirty then txt, col = "Modifie depuis le modele (non sauve)", { 0.95, 0.75, 0.3 }
    else txt, col = "Modele a jour", { 0.45, 0.85, 0.55 } end
    local tw = gfx.measurestr(txt)
    if bx + tw + S(12) < w then
      gfx.set(col[1], col[2], col[3])
      gfx.x, gfx.y = w - tw - S(12), by + math.floor((bh - gfx.texth) / 2)
      gfx.drawstr(txt)
    end
    gfx.setfont(1, "Arial", font_body)
  end

  do  -- onglets (categories) et choix du looper affiche
    local ty, th = S(86), S(26)
    local tx = S(10)
    gfx.setfont(1, "Arial", font_small, "b")
    local pad, gap = S(22), S(4)                     -- 9 dec. : fenetre etroite : onglets resserres (le dernier, Modulation, reste visible)
    local tot = 0
    for _, name in ipairs(TABS) do tot = tot + math.floor(gfx.measurestr(name)) + pad + gap end
    if tot > w - S(20) then pad, gap = S(8), S(2) end
    for k, name in ipairs(TABS) do
      local tw = math.floor(gfx.measurestr(name)) + pad
      local on = (UIS.tab == k) and filter == ""
      local hov = mx >= tx and mx < tx + tw and my >= ty and my < ty + th
      if on then gfx.set(0.28, 0.48, 0.85) elseif hov then gfx.set(0.30, 0.30, 0.36) else gfx.set(0.20, 0.20, 0.24) end
      gfx.rect(tx, ty, tw, th, 1)
      gfx.set(1, 1, 1)
      gfx.x, gfx.y = tx + math.floor(pad / 2), ty + math.floor((th - gfx.texth) / 2)
      gfx.drawstr(name)
      if clicked and hov then
        UIS.tab = k; filter = ""; scroll = 0
        reaper.SetExtState(EXT, "ui_tab", tostring(k), true)
      end
      tx = tx + tw + gap
    end
    local cy, ch = S(116), S(24)
    if filter ~= "" then
      gfx.set(0.95, 0.7, 0.3)
      gfx.x, gfx.y = S(10), cy + math.floor((ch - gfx.texth) / 2)
      gfx.drawstr("Recherche : \"" .. filter .. "\"  (0 ou clic sur un onglet pour revenir)")
    elseif TAB_SLOTS[TABS[UIS.tab] or ""] then
      local cx = S(10)
      gfx.set(0.6, 0.65, 0.7)
      gfx.x, gfx.y = cx, cy + math.floor((ch - gfx.texth) / 2)
      gfx.drawstr("Afficher :")
      cx = cx + math.floor(gfx.measurestr("Afficher :")) + S(8)
      local chips = { { "Tous", -1 }, { "Selection", 0 } }
      for i = 1, 8 do chips[#chips + 1] = { "L" .. i, i } end
      for _, c in ipairs(chips) do
        local cw = math.floor(gfx.measurestr(c[1])) + S(18)
        local on = UIS.slot == c[2]
        local hov = mx >= cx and mx < cx + cw and my >= cy and my < cy + ch
        if on then gfx.set(0.25, 0.6, 0.4) elseif hov then gfx.set(0.30, 0.30, 0.36) else gfx.set(0.20, 0.20, 0.24) end
        gfx.rect(cx, cy, cw, ch, 1)
        gfx.set(1, 1, 1)
        gfx.x, gfx.y = cx + S(9), cy + math.floor((ch - gfx.texth) / 2)
        gfx.drawstr(c[1])
        if clicked and hov then
          UIS.slot = c[2]; scroll = 0
          reaper.SetExtState(EXT, "ui_slot", tostring(c[2]), true)
        end
        cx = cx + cw + S(4)
      end
    end
  end

  gfx.setfont(1, "Arial", font_body)
  for row = 0, visible - 1 do
    local idx = scroll + row + 1
    local t = list[idx]
    if not t then break end
    local y = y0 + ROW_H + row * ROW_H
    local hover = my >= y and my < y + ROW_H
    if learn_id == t.id then gfx.set(0.35, 0.18, 0.12)
    elseif hover then gfx.set(0.16, 0.16, 0.19)
    elseif row % 2 == 0 then gfx.set(0.12, 0.12, 0.14)
    else gfx.set(0.11, 0.11, 0.13) end
    gfx.rect(0, y, w, ROW_H, 1)
    if t.hdr then                                    -- titre de fonction (pas de learn)
      gfx.set(0.16, 0.21, 0.28)
      gfx.rect(0, y, w, ROW_H, 1)
      gfx.setfont(1, "Arial", font_body, "b")
      gfx.set(0.75, 0.88, 1)
      gfx.x, gfx.y = COLS[1].x, y + S(5)
      gfx.drawstr(t.name)
      gfx.setfont(1, "Arial", font_body)
      goto continue
    end

    local m = maps[t.id]
    gfx.set(0.92, 0.92, 0.92)
    gfx.x, gfx.y = COLS[1].x, y + S(5)
    gfx.drawstr(t.name)
    gfx.set(0.6, 0.65, 0.7)
    gfx.x = COLS[2].x
    gfx.drawstr(t.cat)
    gfx.set(m and 0.4 or 0.45, m and 0.85 or 0.45, m and 0.55 or 0.5)
    gfx.x = COLS[3].x
    local midi_txt = fmt_midi(m)
    if m and m.dev and m.dev ~= "" then midi_txt = midi_txt .. "  @" .. m.dev end
    if KB.k[t.id] then                                -- v2.8 : touche en plus (ou a la place) du MIDI
      local kt = "Touche " .. KB.name(KB.k[t.id])
      midi_txt = (m and (m.status or 0) > 0) and (midi_txt .. "  +  " .. kt) or kt
      gfx.set(0.45, 0.8, 0.95)
    end
    if CUL.is(t) then                                 -- v2.6 : Custom P7 = fonction choisie (couleur de sa famille)
      local c
      midi_txt, c = CUL.text(t)
      gfx.set(c[1], c[2], c[3])
    end
    while #midi_txt > 12 and gfx.measurestr(midi_txt) > COLS[3].w - S(6) do
      midi_txt = midi_txt:sub(1, #midi_txt - 2)
    end
    gfx.drawstr(midi_txt)

    local lx, lw = COLS[4].x, COLS[4].w - S(6)
    local learning = learn_id == t.id
    gfx.set(learning and 0.9 or 0.25, learning and 0.35 or 0.25, learning and 0.2 or 0.28)
    gfx.rect(lx, y + S(4), lw, ROW_H - S(8), 1)
    gfx.set(1, 1, 1)
    gfx.x, gfx.y = lx + S(12), y + S(5)
    gfx.drawstr(learning and "..." or (CUL.is(t) and "Menu" or "Learn"))

    local rx = COLS[5].x + S(18)
    local ret_on = m and m.ret
    gfx.set(ret_on and 0.2 or 0.25, ret_on and 0.7 or 0.25, ret_on and 0.4 or 0.28)
    gfx.rect(rx, y + S(6), S(16), S(16), 1)
    if ret_on then gfx.set(1, 1, 1); gfx.x, gfx.y = rx + S(3), y + S(5); gfx.drawstr("✓") end

    local gx = COLS[6].x + S(16)
    local gate_on = m and m.gate
    if CUL.is(t) then gate_on = t.kind == "cu_btn" and CUL.gate(t) end   -- 9 dec. : Push Custom en gate (knob : pas de gate)
    if t.kind ~= "cu_knob" and t.kind ~= "cu_knob2" then
      gfx.set(gate_on and 0.7 or 0.25, gate_on and 0.5 or 0.25, gate_on and 0.2 or 0.28)
      gfx.rect(gx, y + S(6), S(16), S(16), 1)
    end
    if gate_on then gfx.set(1, 1, 1); gfx.x, gfx.y = gx + S(3), y + S(5); gfx.drawstr("✓") end

    if t.kind == "tw_knob" or t.kind == "aux_knob" or t.kind == "param" then
      local px = COLS[7].x + S(18)
      local pk_on = pickup[t.id]
      gfx.set(pk_on and 0.25 or 0.25, pk_on and 0.6 or 0.25, pk_on and 0.9 or 0.28)
      gfx.rect(px, y + S(6), S(16), S(16), 1)
      if pk_on then gfx.set(1, 1, 1); gfx.x, gfx.y = px + S(3), y + S(5); gfx.drawstr("✓") end
    end

    if m or KB.k[t.id] or (CUL.is(t) and CUL.get(t)) then
      local cx = COLS[8].x + S(6)
      gfx.set(0.35, 0.2, 0.2)
      gfx.rect(cx, y + S(4), S(44), ROW_H - S(8), 1)
      gfx.set(1, 0.7, 0.7)
      gfx.x, gfx.y = cx + S(6), y + S(5)
      gfx.drawstr("clr")
    end

    if clicked and hover then
      local col = hit_col(mx, COLS)
      if CUL.is(t) then                               -- v2.6 : Custom P7 : menu / effacer, pas de learn
        if col == "learn" or col == "midi" then
          if CUL.menu(t) then notify(t.name .. "  ->  " .. (CUL.text(t))) end
        elseif col == "gate" and t.kind == "cu_btn" then   -- 9 dec. : gate du Push Custom (lu par le Twister)
          local on = not CUL.gate(t)
          CUL.set_gate(t, on)
          notify((on and "Gate ON : " or "Gate OFF : ") .. t.name .. (on and "  (appui = fonction, relachement = fonction encore)" or ""))
        elseif col == "clear" and CUL.get(t) then CUL.set(t, nil); notify("Cleared " .. t.name) end
      elseif col == "learn" then
        if learn_id == t.id then learn_id = nil; notify("Learn cancelled")
        else
          learn_id = t.id; learn_armed_t = reaper.time_precise()
          learn_add = (gfx.mouse_cap & 4) == 4
          notify((learn_add and "Learning (cumul, Ctrl) " or "Learning ") .. t.name)
        end
      elseif col == "ret" then
        maps[t.id] = maps[t.id] or { status = 0, ch = 0, d1 = 0 }
        maps[t.id].ret = not maps[t.id].ret
        save_maps()
      elseif col == "gate" then
        maps[t.id] = maps[t.id] or { status = 0, ch = 0, d1 = 0 }
        maps[t.id].gate = not maps[t.id].gate
        save_maps()
      elseif col == "pick" and (t.kind == "tw_knob" or t.kind == "aux_knob" or t.kind == "param") then
        if pickup[t.id] then pickup[t.id] = nil else pickup[t.id] = true end
        save_maps()
        notify((pickup[t.id] and "Soft takeover ON : " or "Soft takeover OFF : ") .. t.name)
      elseif col == "clear" and (m or KB.k[t.id]) then
        maps[t.id] = nil; KB.k[t.id] = nil                -- efface MIDI et touche
        if t.kind == "dash" then DL.remove(t.id) end    -- 9 dec. : objet du Dashboard : la ligne disparait aussi
        save_maps()
        notify("Cleared " .. t.name)
      end
    end
    ::continue::
  end

  if #list > visible then
    local sb_h = h - y0 - ROW_H
    local thumb = math.max(S(20), sb_h * visible / #list)
    local max_s = math.max(1, #list - visible)
    local ty = y0 + ROW_H + (sb_h - thumb) * (scroll / max_s)
    gfx.set(0.3, 0.3, 0.35)
    gfx.rect(w - S(10), y0 + ROW_H, S(7), sb_h, 1)
    gfx.set(0.6, 0.4, 0.35)
    gfx.rect(w - S(10), ty, S(7), thumb, 1)
  end
end

--------------------------------------------------------------------------
-- Main
--------------------------------------------------------------------------

local function pick_midi_out()
  if not reaper.GetNumMIDIOutputs then
    notify("API MIDI OUT indisponible")
    return
  end
  local n = reaper.GetNumMIDIOutputs() or 0
  local menu, idxs = {}, {}
  for i = 0, n - 1 do
    local ok, name = reaper.GetMIDIOutputName(i, "")
    if ok and name then
      local mark = (i == midi_out_idx) and "!" or ""
      menu[#menu + 1] = mark .. name
      idxs[#idxs + 1] = i
    end
  end
  if #menu == 0 then notify("Aucune sortie MIDI"); return end
  menu[#menu + 1] = ""
  menu[#menu + 1] = "Aucun (desactiver return)"
  local pick = gfx.showmenu(table.concat(menu, "|"))
  if pick and pick > 0 then
    if pick <= #idxs then
      midi_out_idx = idxs[pick]
      local ok, name = reaper.GetMIDIOutputName(midi_out_idx, "")
      reaper.SetExtState(EXT, "midi_out", tostring(midi_out_idx), true)
      reaper.SetExtState(EXT, "midi_out_name", (ok and name) or "", true)
      out_cache.t = -10
      notify("MIDI OUT: " .. (name or tostring(midi_out_idx)))
    else
      midi_out_idx = -1
      reaper.SetExtState(EXT, "midi_out", "-1", true)
      reaper.SetExtState(EXT, "midi_out_name", "", true)
      out_cache.t = -10
      notify("MIDI OUT desactive")
    end
  end
end

local function out_label(idx)
  if not idx or idx < 0 then return "aucune" end
  local ok, name = reaper.GetMIDIOutputName(idx, "")
  return (ok and name) and name or ("#" .. idx)
end

local function open_ui()
  gfx.init("Dripsody MIDI Learn", W, H, 0, 100, 100)
  gfx.clear = 0x1A1A1E
  ui_open = true
end

local function handle_ui()
  local char = gfx.getchar()
  if char < 0 then
    ui_open = false
    gfx.quit()
    return
  end

  if learn_id and char > 0 and char ~= 27 then char = 0 end   -- v2.7 : pendant un learn, la touche sert a apprendre
  if char == 27 then
    learn_id = nil
  elseif char == string.byte("+") or char == string.byte("=") then
    set_zoom(0.1)
  elseif char == string.byte("-") or char == string.byte("_") then
    set_zoom(-0.1)
  elseif char == string.byte("s") or char == string.byte("S") then
    save_maps(); notify("Saved")
  elseif char == string.byte("e") or char == string.byte("E") then
    export_model()
  elseif char == string.byte("i") or char == string.byte("I") then
    import_model()
  elseif char == string.byte("o") or char == string.byte("O") then
    pick_midi_out()
  elseif char == string.byte("k") or char == string.byte("K") then
    -- soft takeover en bloc sur les knobs appris de la liste affichee
    local rows, any_off = {}, false
    for _, t in ipairs(filtered_list()) do
      if (t.kind == "tw_knob" or t.kind == "aux_knob") and maps[t.id] then
        rows[#rows + 1] = t.id
        if not pickup[t.id] then any_off = true end
      end
    end
    for _, id in ipairs(rows) do pickup[id] = any_off or nil end
    save_maps()
    notify(string.format("Soft takeover %s sur %d knobs", any_off and "ON" or "OFF", #rows))
  elseif char == string.byte("t") or char == string.byte("T") then
    save_template()
  elseif char == string.byte("l") or char == string.byte("L") then
    local ok = reaper.MB("Remplacer TOUTES les assignations actuelles par le modele sauve ?", "Dripsody MIDI Learn", 4)
    if ok == 6 then load_template() end
  elseif char == string.byte("m") or char == string.byte("M") then
    local on = reaper.GetExtState(EXT, "tpl_open") ~= "0"
    reaper.SetExtState(EXT, "tpl_open", on and "0" or "1", true)
    notify(on and "Demarrage : derniere session" or "Demarrage : charge le MODELE")
  elseif char == string.byte("r") or char == string.byte("R") then
    -- Return en bloc sur les knobs appris de la liste affichee (le retour d'anneau du Twister en depend)
    local rows, any_off = {}, false
    for _, t in ipairs(filtered_list()) do
      if (t.kind == "tw_knob" or t.kind == "aux_knob") and maps[t.id] then
        rows[#rows + 1] = t.id
        if not maps[t.id].ret then any_off = true end
      end
    end
    for _, id in ipairs(rows) do maps[id].ret = any_off end
    save_maps()
    notify(string.format("Return %s sur %d knobs", any_off and "ON" or "OFF", #rows))
  elseif char == string.byte("i") or char == string.byte("I") then
    local on = reaper.GetExtState(EXT, "kbd_intercept") == "0"
    reaper.SetExtState(EXT, "kbd_intercept", on and "1" or "0", true)
    notify(on and "Touches apprises BLOQUEES pour REAPER (raccourcis d'origine inactifs)" or "Touches apprises LAISSEES PASSER a REAPER")
  elseif char >= string.byte("1") and char <= string.byte("0") + #TABS then
    UIS.tab = char - string.byte("0"); filter = ""; scroll = 0
    reaper.SetExtState(EXT, "ui_tab", tostring(UIS.tab), true)
  elseif char == string.byte("0") then
    filter = ""; scroll = 0
  elseif char == string.byte("f") or char == string.byte("F") then
    local rv, txt = reaper.GetUserInputs("Filter", 1, "Texte:", filter)
    if rv then filter = txt or ""; scroll = 0 end
  elseif char == 30064 then scroll = math.max(0, scroll - 1)
  elseif char == 30065 then scroll = scroll + 1
  elseif char == 30066 then scroll = math.max(0, scroll - 10)
  elseif char == 30067 then scroll = scroll + 10
  end

  local wheel = gfx.mouse_wheel
  if wheel ~= 0 then
    if (gfx.mouse_cap & 4) ~= 0 then  -- Ctrl + molette = zoom
      set_zoom(wheel > 0 and 0.1 or -0.1)
    else
      scroll = scroll - math.floor(wheel / 20)
    end
    gfx.mouse_wheel = 0
  end

  draw()
  gfx.update()
end

-- Le moteur MIDI tourne en permanence ; la fenetre est facultative.
-- v2.7 : lecture du clavier (js_ReaScriptAPI). Front montant = appui, front descendant = relachement (Gate).
-- Modificateurs : etat REEL au moment de l'appui (JS_Mouse_GetState). La table JS_VKeys garde une touche "enfoncee"
-- tant qu'elle n'a pas vu son relachement : apres un Alt+Tab (relachement parti vers une autre fenetre), Alt y restait
-- coince et R etait lu comme Alt+R.
function KB.mods(st)
  if reaper.JS_Mouse_GetState then
    local m = math.floor(tonumber(reaper.JS_Mouse_GetState(4 + 8 + 16)) or 0)   -- 4 Ctrl, 8 Shift, 16 Alt
    return (((m & 8) ~= 0) and 1 or 0) + (((m & 4) ~= 0) and 2 or 0) + (((m & 16) ~= 0) and 4 or 0)
  end
  local function dn(vk) return st:byte(vk) ~= 0 end
  return (dn(16) and 1 or 0) + (dn(17) and 2 or 0) + (dn(18) and 4 or 0)
end
local function process_keys()
  if not reaper.JS_VKeys_GetState then
    if learn_id and not KB.warned then
      KB.warned = true
      notify("Touches clavier : installez l'extension js_ReaScriptAPI (ReaPack), puis relancez ce script")
    end
    return
  end
  local st = reaper.JS_VKeys_GetState(0)
  if not st or #st < 254 then return end
  -- SAISIE DE TEXTE en cours : raccourcis clavier en pause et touches liberees (sinon taper "r" lancerait REC, ou la
  -- touche bloquee n'arriverait pas au champ). Editeur de macro du Scenario (ExtState NowUndo_Scn/typing) ou champ
  -- texte Windows (boites de dialogue, renommage...).
  local typing = reaper.time_precise() - (tonumber(reaper.GetExtState("NowUndo_Scn", "typing")) or 0) < 0.6
  if not typing then typing = KB.text_focus() end
  if typing then
    if not KB.paused then KB.paused = true; KB.release_all(); KB.sig = nil end
    KB.prev = st
    return
  elseif KB.paused then
    KB.paused = false; KB.sig = nil                    -- fin de saisie : le blocage des touches est remis en place
  end
  local prev = KB.prev or st
  KB.prev = st
  for vk = 8, 254 do
    if not (vk == 16 or vk == 17 or vk == 18 or (vk >= 91 and vk <= 93) or (vk >= 160 and vk <= 165)) then
      local now_dn, was_dn = st:byte(vk) ~= 0, prev:byte(vk) ~= 0
      if now_dn and not was_dn then
        local code = vk + KB.mods(st) * 256
        KB.down[vk] = code
        handle_event(nil, nil, { status = KB.ST, ch = 0, d1 = code, d2 = 127 })
      elseif was_dn and not now_dn then
        local code = KB.down[vk] or vk
        KB.down[vk] = nil
        handle_event(nil, nil, { status = KB.ST, ch = 0, d1 = code, d2 = 0 })
      end
    end
  end
end
-- Blocage des touches apprises SANS modificateur : elles ne declenchent plus le raccourci REAPER d'origine
-- (ExtState kbd_intercept, touche I dans la fenetre). Libere a la sortie du script.
function KB.sync_intercept()
  if not reaper.JS_VKeys_Intercept then return end
  local want = {}
  if reaper.GetExtState(EXT, "kbd_intercept") ~= "0" and not KB.paused then
    for id, code in pairs(KB.k) do
      if code < 256 then want[code] = true end
    end
  end
  for vk in pairs(KB.icpt) do if not want[vk] then reaper.JS_VKeys_Intercept(vk, -1); KB.icpt[vk] = nil end end
  for vk in pairs(want) do if not KB.icpt[vk] then reaper.JS_VKeys_Intercept(vk, 1); KB.icpt[vk] = true end end
end
-- V3.25 : le focus est-il dans un endroit ou l'on tape du texte ? Champ dont la classe contient "edit" (Edit, RichEdit,
-- editeurs de code), ou fenetre d'edition de code (environnement de developpement JSFX / ReaScript de REAPER, fenetre
-- dont le titre contient .jsfx / .lua / .eel). Avant : seuls Edit / RichEdit -> l'editeur JSFX gardait les touches apprises.
function KB.text_focus()
  if not (reaper.JS_Window_GetFocus and reaper.JS_Window_GetClassName) then return false end
  local w = reaper.JS_Window_GetFocus()
  local depth = 0
  while w and depth < 12 do
    local cls = (reaper.JS_Window_GetClassName(w) or ""):lower()
    if cls:find("edit", 1, true) then return true end
    if reaper.JS_Window_GetTitle then
      local t = (reaper.JS_Window_GetTitle(w) or ""):lower()
      if t:find("development environment", 1, true) or t:find("%.jsfx") or t:find("%.lua") or t:find("%.eel") then return true end
    end
    w = reaper.JS_Window_GetParent and reaper.JS_Window_GetParent(w) or nil
    depth = depth + 1
  end
  return false
end
function KB.release_all()
  if not reaper.JS_VKeys_Intercept then return end
  for vk in pairs(KB.icpt) do reaper.JS_VKeys_Intercept(vk, -1) end
  KB.icpt = {}
end

local function main()
  PQ.flush()
  reaper.SetExtState(EXT, "hb", tostring(reaper.time_precise()), false)
  RL.poll(reaper.time_precise())
  DL.poll(reaper.time_precise())
  RT.poll(reaper.time_precise())
  process_midi()
  process_keys()
  recl_tick(reaper.time_precise())                     -- 9 dec. : appui long sur un REC appris
  do                                                   -- v2.7 : blocage des touches apprises (si les maps changent)
    local sig = (reaper.GetExtState(EXT, "maps_kbd") or "") .. "#" .. reaper.GetExtState(EXT, "kbd_intercept")
    if sig ~= KB.sig then KB.sig = sig; KB.sync_intercept() end
  end

  if reaper.GetExtState(EXT, "ui_req") == "1" then
    reaper.SetExtState(EXT, "ui_req", "", false)
    if not ui_open then open_ui() end
  end
  if ui_open then handle_ui() end

  reaper.defer(main)
end

-- Instance unique : relancer le script ne fait que rouvrir la fenetre
do
  local hb0 = tonumber(reaper.GetExtState(EXT, "hb")) or 0
  if reaper.time_precise() - hb0 < 2 then
    reaper.SetExtState(EXT, "ui_req", "1", false)
    return
  end
end
reaper.atexit(function()
  KB.release_all()                                     -- v2.7 : rend toutes les touches a REAPER
notify(string.format("%d fonctions | onglets : touches 1-9", #TARGETS))
  reaper.SetExtState(VL_SEC, "group_inhibit_ml", "0", false)   -- jamais d'inhibition bloquee
end)

reaper.gmem_attach(GMEM)
load_maps()
if reaper.GetExtState(EXT, "tpl_open") ~= "0" then load_template(true) end   -- demarre sur le modele (par defaut)
if not model_blob and read_text(MODEL_FILE) then model_blob = read_text(MODEL_FILE) end
if reaper.MIDI_GetRecentInputEvent then
  last_seq = reaper.MIDI_GetRecentInputEvent(0) or 0
end
open_ui()
notify(string.format("%d fonctions | learn aux : touches 1-6", #TARGETS))
reaper.defer(main)


