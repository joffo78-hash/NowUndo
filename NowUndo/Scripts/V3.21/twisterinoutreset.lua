pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "nowundo_persist.lua")   -- 10 dec. : blindage des reglages (copie fichier de tout ce qui est persistant)
-- @description NowUndo Twister Control - Multi pages virtuelles
-- @version 3.7
-- @about
--   Page 1 Vol/Feedback | 2 Pitch/Speed | 3 In/Out | 4 Slicer | 5 Cloud | 6 Effets (FX Router)
--   (v3.3 : pages 1 et 3 permutees ; chaque page garde sa couleur : Vol/Feedback rouge, In/Out vert.
--    En interne les numeros logiques restent 1 = In/Out, 3 = Vol/Feedback : seul le bouton qui les appelle change.)
--   Page 5 Cloud (V3.27) : Pos (push Link/Free) | Density | Size | Agitation / Spread | LFO (Sine/Saw/InvSaw/Random) | Rate |
--     Depth / Width | Diffuse (push = Freeze) | - | Smooth (Random) / - | - | - | Dry/Wet
--   Page 6 : colonne = slot 1..4 de la source courante du FX Router, ligne = parametre 1..4 ; push = valeur par defaut.
--   Page 11 EDITION D'EFFET (8 dec.) : ouverte par un appui long sur FX SLOT / SEND du Launchpad (nowundo_vl/fx_edit) ;
--     16 knobs = 16 parametres de l'effet ouvert (banques de 16 : < > du bandeau) ; push = valeur a l'ouverture.
--   Page 7 Custom (v3.4) : 16 knobs + 16 push assignes dans le MIDI Learn (menus) ; agissent sur le looper selectionne
--     et les membres de son groupe (knobs : meme delta, chacun garde son ecart ; push : chacun selon son etat) ;
--     couleur de chaque encodeur = famille de sa fonction (jaune slicer, rose pitch, vert in/out, bleu cloud, rouge lecture).
--   Page 8 Display (v3.4) : rangees 1-2 = position de lecture des loopers 1..8 (anneau), rangees 3-4 = VU de sortie ;
--     couleurs RGB eteintes sur le vrai Twister.
--   Selection via Launchpad fighter page (ExtState nowundo_vl/fighter_page)
--   Mode A groupes : deltas relatifs pour pages 1-3
--   Pages 4-5 : looper (ou membres du groupe) selectionne
--   MIDI Learn : lit les maps "tw:knob:N" / "tw:btn:N" (ExtState NowUndo_MIDILearn)
--     et applique selon la page active — le hardware suit le soft.
--   LEARN AUX (v3) : maps "aux:P:knob:i" / "aux:P:btn:i" = controleur dedie a la page P,
--     actif en permanence (meme page non active), avec renvoi de valeurs vers sa propre sortie.
--   Le moteur tourne meme fenetre fermee ; relancer le script rouvre la fenetre.
--
-- Couleurs virtuelles : 1 vert, 2 rose, 3 rouge, 4 jaune, 5 bleu
-- Page 6 (Effets) : une teinte douce par colonne (slot)

local SCALE = 1.0
local COLS, ROWS, KNOB_R = 4, 4, 17
local DASH_BASE = 6000
local GMEM = "nowundo_sync"
local VL_SEC = "nowundo_vl"

local PAGE_COL = {
  [1] = {0.20, 0.75, 0.40},  -- vert
  [2] = {0.95, 0.40, 0.70},  -- rose
  [3] = {0.90, 0.25, 0.25},  -- rouge
  [4] = {0.95, 0.85, 0.20},  -- jaune
  [5] = {0.25, 0.55, 0.95},  -- bleu
  [6] = {0.20, 0.85, 0.90},  -- cyan (header page 6)
  [7] = {0.85, 0.85, 0.88},  -- Custom (chaque knob a la couleur de sa fonction)
  [8] = {0.55, 0.57, 0.62},  -- Display
  [9] = {0.85, 0.85, 0.88},  -- Looper (V3.27 : reglages principaux du looper selectionne, chaque knob a sa couleur)
  [10] = {0.25, 0.80, 0.90}, -- Modulation (3 dec. : page contextuelle, appelee par go tmod)
  [12] = {0.95, 0.80, 0.20}, -- Entree (12 dec. : reglages de l'entree selectionnee)
  [11] = {1.00, 0.55, 0.15}, -- Edition d'effet (8 dec. : page contextuelle, appui long FX SLOT / SEND du Launchpad)
}
-- Page 6 : couleur par colonne (slot 1..4) — teintes adoucies
local PAGE6_COL = {
  [0] = {0.92, 0.58, 0.28},  -- orange doux
  [1] = {0.72, 0.42, 0.88},  -- violet
  [2] = {0.32, 0.78, 0.55},  -- vert menthe
  [3] = {0.88, 0.38, 0.42},  -- corail / rouge doux
}
-- 9 dec. : couleurs des loopers (slider « Panel Color » du looper, gmem 160+i ; Auto = une par looper), comme 8Waves
-- 9 dec. : couleurs des groupes, comme le Launchpad (GROUP_COL) et 8Waves : 1 orange, 2 bordeaux, 3 vert, 4 magenta
GROUP_RGB = { { 1, 0.48, 0 }, { 0.63, 0, 0.16 }, { 0.19, 0.88, 0.38 }, { 0.88, 0.25, 1 } }
local LOOPER_HUES = {{.82,.22,.22},{.88,.48,.15},{.85,.78,.18},{.22,.78,.34},{.18,.72,.78},{.22,.42,.92},{.68,.30,.88},{.88,.35,.68}}
-- couleur (r, g, b 0..1) du looper l (1..8) : slider « Panel Color » publie en gmem 160+i, Auto = sa couleur par defaut
function LOOPER_RGB(l)
  local hue = math.floor((reaper.gmem_read(160 + l - 1) or 0) + 0.5)
  if hue < 1 or hue > 8 then hue = l end
  return LOOPER_HUES[hue] or LOOPER_HUES[1]
end
local PAGE_NAME = {   -- 9 dec. : noms affiches a la place des numeros de page
  [1] = "IN / OUT", [2] = "PITCH / SPEED", [3] = "VOLUME / FEEDBACK",
  [4] = "SLICER", [5] = "CLOUD", [6] = "EFFETS", [7] = "CUSTOM", [8] = "AFFICHAGE", [9] = "LOOPER", [10] = "MODULATION", [11] = "EDITION FX", [12] = "ENTREE",
}

--------------------------------------------------------------------------
-- Dock
--------------------------------------------------------------------------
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
  if d & 1 == 0 then
    reaper.SetExtState(e, "x", tostring(math.floor(x)), true)
    reaper.SetExtState(e, "y", tostring(math.floor(y)), true)
    reaper.SetExtState(e, "w", tostring(math.floor(w)), true)
    reaper.SetExtState(e, "h", tostring(math.floor(h)), true)
  end
end

--------------------------------------------------------------------------
-- Gmem helpers
--------------------------------------------------------------------------
local function gbase(looper_1, part)
  part = part or 1
  return 1000 + (looper_1 - 1) * 600 + (part - 1) * 200
end

local function looper_alive(i, now_t)
  local base0 = 1000 + (i - 1) * 600
  if (reaper.gmem_read(base0) or 0) <= 0 then return false end
  if (now_t - (reaper.gmem_read(130 + (i - 1)) or 0)) > 3.0 then return false end
  return true
end

local function active_part(i)
  local p = reaper.gmem_read(gbase(i, 1) + 42) or 1
  if p < 1 or p > 3 then p = 1 end
  return math.floor(p + 0.5)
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
-- 10 dec. : MODE LAUNCH du Launchpad (ExtState nowundo_vl/launch = "1", Launchpad vivant) : bouger un knob ne change PAS le looper,
-- la derniere valeur de chaque reglage est retenue (anneau = valeur retenue) ; au GO (launch_go change) tout part, a l'annulation tout est jete.
LAUNCH = { pend = {}, q = {}, go = nil, view = {} }
function LAUNCH.active()
  if reaper.GetExtState("nowundo_vl", "launch") ~= "1" then return false end
  return reaper.time_precise() - (tonumber(reaper.GetExtState("nowundo_vl", "lp_hb")) or 0) < 2   -- Launchpad mort : plus de retenue
end
function LAUNCH.hold_param(b, id, value)
  local p = LAUNCH.pend[b]; if not p then p = {}; LAUNCH.pend[b] = p end
  if p[id] == nil then LAUNCH.q[#LAUNCH.q + 1] = { k = "p", b = b, id = id } end
  p[id] = value
end
function LAUNCH.hold_edit(b, cmd, v1, v2)          -- In / Out / Width : on garde une fenetre VIRTUELLE (In, Largeur) par looper ; envoyee au GO (cmd 5 puis 3)
  local v = LAUNCH.view[b]
  if not v then
    local i0, w0 = NU_IO(b, 44), NU_IO(b, 45)
    v = { i = i0, w = w0, i0 = i0, w0 = w0 }; LAUNCH.view[b] = v
    LAUNCH.q[#LAUNCH.q + 1] = { k = "e", b = b, stage = 1 }
  end
  if cmd == 5 then v.i = v1
  elseif cmd == 1 then local out = v.i + v.w; v.i = v1; v.w = math.max(0, out - v1)
  elseif cmd == 2 then v.w = math.max(0, v2 - v.i)
  elseif cmd == 3 then v.w = v2 end
end
function LAUNCH.edit(b, cmd, v1, v2)                -- ecriture directe In / Out (knobs page 1, souris, pairs de groupe) : retenue en mode Launch
  if LAUNCH.active() then LAUNCH.hold_edit(b, cmd, v1, v2) return end
  if v1 ~= nil then reaper.gmem_write(b + 161, v1) end
  if v2 ~= nil then reaper.gmem_write(b + 162, v2) end
  reaper.gmem_write(b + 160, cmd)
end
function LAUNCH.io(b, off)                         -- In / Largeur : valeur virtuelle tant que Launch retient, sinon la vraie
  local vw = LAUNCH.view[b]
  if vw and (LAUNCH.active() or LAUNCH.releasing) then if off == 44 then return vw.i elseif off == 45 then return vw.w end end
  return NU_IO(b, off)
end
function LAUNCH.publish()                          -- fenetre In / Largeur retenue -> gmem 126000 + (looper*3+part)*4 (+0 present, +1 In, +2 largeur) pour l'affichage de 8Waves
  local want = {}
  for b, v in pairs(LAUNCH.view) do want[math.floor((b - 1000) / 200 + 0.5)] = v end
  for k = 0, 23 do
    local x = 126000 + k * 4
    local v = want[k]
    if v then reaper.gmem_write(x, 1); reaper.gmem_write(x + 1, v.i); reaper.gmem_write(x + 2, v.w); LAUNCH.pub = true
    elseif LAUNCH.pub or (reaper.gmem_read(x) or 0) ~= 0 then reaper.gmem_write(x, 0) end
  end
  if next(want) == nil then LAUNCH.pub = false end
end
function LAUNCH.poll()
  local go = reaper.GetExtState("nowundo_vl", "launch_go")
  if LAUNCH.go == nil then LAUNCH.go = go
  elseif go ~= LAUNCH.go then LAUNCH.go = go; LAUNCH.releasing = true end        -- GO : on envoie tout, un reglage par looper et par cycle (un seul slot gmem)
  if not LAUNCH.releasing and #LAUNCH.q > 0 and not LAUNCH.active() then LAUNCH.pend, LAUNCH.view, LAUNCH.q = {}, {}, {} end   -- annule : tout est jete
  if not LAUNCH.releasing then return end
  local used, left = {}, {}
  for _, it in ipairs(LAUNCH.q) do
    local key = it.k .. it.b
    if used[key] then left[#left + 1] = it
    else
      used[key] = true
      if it.k == "p" then
        local v = LAUNCH.pend[it.b] and LAUNCH.pend[it.b][it.id]
        if LAUNCH.pend[it.b] then LAUNCH.pend[it.b][it.id] = nil end
        if v ~= nil then reaper.gmem_write(it.b + 181, v); reaper.gmem_write(it.b + 180, it.id) end
      else
        local v = LAUNCH.view[it.b]
        if v then
          if it.stage == 1 then
            -- In (cmd 1 : Out reste) puis Out ABSOLU (cmd 2) : la cmd 5 (largeur gardee) bloquait In a 0 quand la fenetre couvrait toute la boucle
            if math.abs(v.i - v.i0) > 1e-6 then reaper.gmem_write(it.b + 161, v.i); reaper.gmem_write(it.b + 160, 1) end
            left[#left + 1] = { k = "e", b = it.b, stage = 2 }
          else
            if math.abs(v.w - v.w0) > 1e-6 or math.abs(v.i - v.i0) > 1e-6 then reaper.gmem_write(it.b + 162, v.i + v.w); reaper.gmem_write(it.b + 160, 2) end
            LAUNCH.view[it.b] = nil
          end
        end
      end
    end
  end
  LAUNCH.q = left
  if #left == 0 then LAUNCH.releasing = false end
end
local function read_fb(i, off)
  local b = gbase(i, active_part(i))
  if LAUNCH.active() or LAUNCH.releasing then
    local hp = LAUNCH.pend[b]; if hp and hp[off] ~= nil then return hp[off] end                -- anneau = valeur retenue
    local vw = LAUNCH.view[b]; if vw and off == 44 then return vw.i elseif vw and off == 45 then return vw.w end
  end
  if off == 44 or off == 45 or off == 46 then return NU_IO(b, off) end   -- 27 nov. : looper vide = fenetre fictive
  return reaper.gmem_read(b + off) or 0
end

local function write_param(i, id, value)
  local b = gbase(i, active_part(i))
  if LAUNCH.active() then LAUNCH.hold_param(b, id, value) return end   -- 10 dec. : mode Launch = retenu jusqu'au GO
  reaper.gmem_write(b + 181, value)
  reaper.gmem_write(b + 180, id)
end

local function write_edit(i, cmd, v1, v2)
  local b = gbase(i, active_part(i))
  if LAUNCH.active() then LAUNCH.hold_edit(b, cmd, v1, v2) return end
  if v1 ~= nil then reaper.gmem_write(b + 161, v1) end
  if v2 ~= nil then reaper.gmem_write(b + 162, v2) end
  reaper.gmem_write(b + 160, cmd)
end

local function group_of(i)
  local g = math.floor((reaper.gmem_read(DASH_BASE + i) or 0) + 0.5)
  if g < 1 or g > 4 then return 0 end
  return g
end

-- 8 dec. : « inhibe groupe » (pad GROUP maintenu sur le Launchpad, ou bouton du MIDI Learn) = le looper seul
local function tw_inhib()
  return reaper.GetExtState(VL_SEC, "group_inhibit") == "1" or reaper.GetExtState(VL_SEC, "group_inhibit_ml") == "1"
end
-- 9 dec. : diagnostic sans message, Dripsody_inhib_diag.txt (dossier de REAPER) : une ligne par DEBUT de geste sur un looper groupe
local INHD = { n = 0, ver = "?" }
function INHD.log(fmt, ...)
  if INHD.n >= 400 then return end
  INHD.n = INHD.n + 1
  local f = io.open((reaper.GetResourcePath() or "") .. "/Dripsody_inhib_diag.txt", "a")
  if not f then return end
  f:write(string.format("%.3f TWISTER v%s ", reaper.time_precise(), tostring(INHD.ver)), string.format(fmt, ...), "\n")
  f:close()
end
local function group_peers(i)
  local g = group_of(i)
  if g == 0 then return {} end
  if tw_inhib() then return {} end
  local t = {}
  for j = 1, 8 do if j ~= i and group_of(j) == g then t[#t + 1] = j end end
  return t
end

-- v3.3 : bouton/page Launchpad 1 = Vol/Feedback, 3 = In/Out (permutation symetrique). Les numeros LOGIQUES utilises dans
-- tout le script (couleurs, contenus, maps aux) restent 1 = In/Out, 3 = Vol/Feedback.
local PAGE_SLOT_SWAP = { [1] = 3, [3] = 1 }
local P10_OK = function() return false end               -- 3 dec. : vrai seulement s'il y a une modulation a regler (defini avec la page 10)
local function fighter_page()
  local p = tonumber(reaper.GetExtState(VL_SEC, "fighter_page")) or 1
  p = math.max(1, math.min(12, math.floor(p)))          -- 10 = page contextuelle MODULATION (go tmod) ; 11 = EDITION D'EFFET
  if p == 11 and reaper.GetExtState(VL_SEC, "fx_edit") == "" then p = 6 end   -- aucun effet ouvert : page Effets
  if p == 10 and not P10_OK() then                      -- rien a moduler : la page ne prend JAMAIS la main, on reste sur la page d'avant
    p = math.max(1, math.min(12, math.floor(tonumber(reaper.GetExtState(VL_SEC, "mod_prev")) or 9)))
    if p == 9 or p == 12 then p = (reaper.GetExtState(VL_SEC, "sel_kind") == "in") and 12 or 9 end   -- 12 dec. (98) : retour = page de la selection (looper / entree)
  end
  return PAGE_SLOT_SWAP[p] or p
end

local function sel_looper()
  local fo = reaper.GetExtState(VL_SEC, "tw_focus")                  -- 12 dec. (97) : FOCUS = le Twister reste sur le looper fige, quelle que soit la selection
  local s = tonumber(fo:match("^l(%d)$")) or tonumber(reaper.GetExtState(VL_SEC, "sel_looper")) or 1
  return math.max(1, math.min(8, math.floor(s)))
end

-- Cibles page 4/5 : membres du groupe du looper selectionne, sinon lui seul
local function page_targets()
  local s = sel_looper()
  local g = group_of(s)
  if g > 0 then
    local t = { s }
    for _, j in ipairs(group_peers(s)) do t[#t + 1] = j end
    return t
  end
  return { s }
end

--------------------------------------------------------------------------
-- Mapping valeurs <-> knob 0..1
--------------------------------------------------------------------------
local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end

-- Pitch -24..24 au knob (30 nov. : plus de valeurs intermediaires ; le JSFX accepte -48..48 par les rushes), centre 0
local function pitch_to_n(p) return clamp((p + 24) / 48, 0, 1) end
local function n_to_pitch(n) return n * 48 - 24 end

-- Speed log 0.01..100 (vraies bornes du JSFX), centre 1 a n = 0.5 (plage symetrique en log)
local SPEED_MIN, SPEED_MAX = 0.01, 100
local SPEED_LOG = math.log(SPEED_MAX) / math.log(10)   -- = 2 decades de chaque cote de 1
local function speed_to_n(s)
  s = clamp(s, SPEED_MIN, SPEED_MAX)
  return clamp((math.log(s) / math.log(10) / SPEED_LOG + 1) / 2, 0, 1)
end
local function n_to_speed(n)
  return clamp(10 ^ ((clamp(n, 0, 1) * 2 - 1) * SPEED_LOG), SPEED_MIN, SPEED_MAX)
end

-- Vol / feedback 0..2, centre 1
local function vol_to_n(v) return clamp(v / 2, 0, 1) end
local function n_to_vol(n) return n * 2 end

-- Generiques 0..1 et plages
local function lin_to_n(v, lo, hi) return clamp((v - lo) / (hi - lo), 0, 1) end
local function n_to_lin(n, lo, hi) return lo + n * (hi - lo) end

--------------------------------------------------------------------------
-- Etat interaction
--------------------------------------------------------------------------
local tw_mode_io = {0,0,0,0,0,0,0,0}  -- width mode page 1
local active_id = -1
local drag_start_y, drag_start_n, has_moved = 0, 0, 0
local last_mouse_down = false
local pending_reset, pending_width = {}, {}
local lock_out = {}
local drag = nil  -- snapshot drag

local function snapshot_peers_io(src)
  local snaps = {}
  for _, peer in ipairs(group_peers(src)) do
    if looper_alive(peer, reaper.time_precise()) then
      local len = read_fb(peer, 46)
      local ins = read_fb(peer, 44)
      local ws = read_fb(peer, 45)
      if len > 0 then
        snaps[peer] = { len = len, in0 = ins, out0 = ins + ws, w0 = ws, part = active_part(peer) }
      end
    end
  end
  return snaps
end

local function apply_peers_io(peers, kind, d_norm)
  if not peers then return end
  for peer, snap in pairs(peers) do
    local len, d = snap.len, d_norm * snap.len
    if len > 0 then
      local b = gbase(peer, snap.part or active_part(peer))
      if kind == "in" then
        local out_pos = math.min(len, snap.out0)
        local new_in = math.max(0, math.min(out_pos, snap.in0 + d))
        LAUNCH.edit(b, 1, new_in, nil)
        -- JSFX cmd1 garde Out ; pas de cmd3 qui ecraserait
      elseif kind == "shift" then
        -- Mode In/Width : la reference du groupe est la position du OUT du looper source (= In + Width constant).
        -- Les pairs decalent donc In ET Out du meme delta, en gardant leur propre largeur (cmd 5 : Width fixe).
        local new_in = math.max(0, math.min(math.max(0, len - snap.w0), snap.in0 + d))
        LAUNCH.edit(b, 5, new_in, nil)
      elseif kind == "out" then
        local new_out = math.max(snap.in0, math.min(len, snap.out0 + d))
        LAUNCH.edit(b, 2, nil, new_out)
      elseif kind == "width" then
        local new_w = math.max(0, math.min(len - snap.in0, snap.w0 + d))
        LAUNCH.edit(b, 3, nil, new_w)
      end
    end
  end
end

-- Snapshot valeurs scalaires pour pages 2-3
local function snapshot_peers_scalar(src, read_fn)
  local snaps = {}
  for _, peer in ipairs(group_peers(src)) do
    if looper_alive(peer, reaper.time_precise()) then
      snaps[peer] = read_fn(peer)
    end
  end
  return snaps
end

--------------------------------------------------------------------------
-- Descripteurs de knobs par page
-- cell(row,col) -> { label, get(i), set(i,v), norm_get, norm_set, def, kind, push? }
--------------------------------------------------------------------------
local function io_cells()
  -- 8 loopers x (In, Out) : row = looper/2, col = (looper%2)*2 + is_out
  -- same layout as before
end

-- Param write IDs (JSFX)
-- Pedal Board : si un switch du pedalier virtuel est arme (mode PROG), le prochain clic sur un knob
-- n'agit pas : il publie le parametre vise dans ExtState "NowUndo_Pedal/capture".
local function pedal_capture(spec)
  if not spec or not spec.pid then return false end
  local hb = tonumber(reaper.GetExtState("NowUndo_Pedal", "armed_hb")) or 0
  if reaper.time_precise() - hb > 0.6 then return false end
  reaper.SetExtState("NowUndo_Pedal", "capture", string.format("%.6f\tpar\t%s\t\t%d\t\t\t%s\t%s",
    reaper.time_precise(), tostring(spec.label or ""), spec.pid, tostring(spec.label or ""), spec.looper and tostring(spec.looper) or ""), false)
  return true
end

local PID = {
  speed = 3, pitch = 4, feedback = 19, out_vol = 22,
  cloud_density = 26, cloud_chaos = 27, cloud_spread = 28,
  slicer_pitch = 34, cloud_pitch = 35, cloud_mix = 36,
  cloud_pos = 38, cloud_lfo_rate = 40, cloud_lfo_depth = 41,
  cloud_size = 62, cloud_freeze = 63, cloud_diffuse = 64, stereo_width = 21,   -- NowUndo V3.21 (Cloud v2)
  -- lecture seule / futurs (offsets feedback)
  trans_sens = 11, trans_hold = 12, grain_fade = 13,
  slicer_mode = 14, slicer_sub = 15, slice_decay = 16,
  slicer_src = 32, grid_sub = 33, cloud_pos_mode = 37, cloud_lfo_shape = 39,
  sampler_root = 150,
  slice_attack = 55, slicer_regen = 56, slicer_link = 58,
}

local function make_scalar_page_pitch_speed()
  -- row 0-1 : pitch L1-8 ; row 2-3 : speed L1-8
  local cells = {}
  for i = 1, 8 do
    local r = math.floor((i - 1) / 4)
    local c = (i - 1) % 4
    cells[r .. "," .. c] = {
      looper = i, pid = PID.pitch, label = "L" .. i .. " Pitch",
      get = function(li) return read_fb(li, 4) end,
      set = function(li, v) write_param(li, PID.pitch, clamp(v, -48, 48)) end,
      to_n = pitch_to_n, from_n = n_to_pitch, def = 0,
      group_delta = function(a, b) return b - a end, -- semitones
      apply_delta = function(li, base, d) write_param(li, PID.pitch, clamp(base + d, -48, 48)) end,
      disp = function(v)
        -- progressif (pas d'arrondi au demi-ton) : resolution ~0.01 st cote JSFX
        if v > 0.005 then return string.format("%+.1fst", v) end
        if v < -0.005 then return string.format("%.1fst", v) end
        return "0.0st"
      end,
    }
  end
  for i = 1, 8 do
    local r = 2 + math.floor((i - 1) / 4)
    local c = (i - 1) % 4
    cells[r .. "," .. c] = {
      looper = i, pid = PID.speed, label = "L" .. i .. " Speed",
      get = function(li) return read_fb(li, 3) end,
      set = function(li, v) write_param(li, PID.speed, clamp(v, 0.01, 100)) end,
      to_n = speed_to_n, from_n = n_to_speed, def = 1,
      group_delta = function(a, b)
        -- ratio multiplicatif en log2
        if a <= 0 then return 0 end
        return math.log(b / a) / math.log(2)
      end,
      apply_delta = function(li, base, d)
        write_param(li, PID.speed, clamp(base * (2 ^ d), 0.01, 100))
      end,
      disp = function(v)
        if v >= 10 then return string.format("%.0fx", v) end
        return string.format("%.2fx", v)
      end,
    }
  end
  return cells
end

local function make_scalar_page_vol_fb()
  local cells = {}
  for i = 1, 8 do
    local r = math.floor((i - 1) / 4)
    local c = (i - 1) % 4
    cells[r .. "," .. c] = {
      looper = i, pid = PID.out_vol, label = "L" .. i .. " Vol",
      get = function(li) return read_fb(li, 22) end,
      set = function(li, v) write_param(li, PID.out_vol, clamp(v, 0, 2)) end,
      to_n = vol_to_n, from_n = n_to_vol, def = 1,
      group_delta = function(a, b) return b - a end,
      apply_delta = function(li, base, d) write_param(li, PID.out_vol, clamp(base + d, 0, 2)) end,
    }
  end
  for i = 1, 8 do
    local r = 2 + math.floor((i - 1) / 4)
    local c = (i - 1) % 4
    cells[r .. "," .. c] = {
      looper = i, pid = PID.feedback, label = "L" .. i .. " Fdbk",
      get = function(li) return read_fb(li, 19) end,
      set = function(li, v) write_param(li, PID.feedback, clamp(v, 0, 2)) end,
      to_n = vol_to_n, from_n = n_to_vol, def = 1,
      group_delta = function(a, b) return b - a end,
      apply_delta = function(li, base, d) write_param(li, PID.feedback, clamp(base + d, 0, 2)) end,
    }
  end
  return cells
end

-- Pages 4/5 : cible = premier target (sel), set applique a tous les targets
local function tgt_set_param(id, value)
  local now_t = reaper.time_precise()
  for _, li in ipairs(page_targets()) do
    if looper_alive(li, now_t) then write_param(li, id, value) end
  end
end
local function tgt_get(off)
  local t = page_targets()
  return read_fb(t[1], off)
end

-- Decay : position knob 0..100 <-> ms (meme courbe que le JSFX, interpolation exponentielle entre points)
local DECAY_K = { {0,4}, {25,20}, {50,45}, {75,150}, {90,300}, {99,500}, {100,2000} }
local function decay_pos_to_ms(pos)
  if pos <= 0 then return 4 end
  for i = 1, #DECAY_K - 1 do
    local x0, m0, x1, m1 = DECAY_K[i][1], DECAY_K[i][2], DECAY_K[i + 1][1], DECAY_K[i + 1][2]
    if pos < x1 then return m0 * (m1 / m0) ^ ((pos - x0) / (x1 - x0)) end
  end
  return 2000
end
local function decay_ms_to_pos(ms)
  if ms > 1950 then return 100 end
  if ms <= 4 then return 0 end
  for i = 1, #DECAY_K - 1 do
    local x0, m0, x1, m1 = DECAY_K[i][1], DECAY_K[i][2], DECAY_K[i + 1][1], DECAY_K[i + 1][2]
    if ms < m1 then return x0 + (x1 - x0) * math.log(ms / m0) / math.log(m1 / m0) end
  end
  return 100
end

-- PAGE 4 SLICER (Twister) : lignes A(haut) B C D(bas), colonnes 1..4 de gauche a droite
--   A : Attack | Decay | Steps | Rate
--   B : Mode | Grid (fractions) | Preset | Max slices
--   C : Detect | Detect Hold | Pitch | Slice Density (push = Link Rate, 30 nov.)
--   D : Root note | Release | - | Dry/Wet
-- Push : remet la valeur d'init, sauf B2 (bascule Trans/Grid), B3 (Regen), D1 (Tape/Pitch si moteur arrete).
-- V3.27 : case SCALER (gamme du Pitch / clavier / Pitch Spread), en ROSE (famille Pitch), posee en D3 des pages Slicer et
-- Cloud. 10 zones egales sur la course du knob ; push = Free. Lu en 112000 + (looper*3 + part)*20 + 3, ecrit par le param 70.
local function scaler_cell()
  local LBL = { [0] = "Free", "1/2 ton", "Ton", "Penta", "Majeure", "MinHarm", "MinMel", "Dimin", "Augm", "Octave" }
  return {
    label = "Scaler", pid = 70, col = { 0.95, 0.40, 0.70 }, twc = 108,
    get = function()
      local li = page_targets()[1]
      return reaper.gmem_read(112000 + ((li - 1) * 3 + active_part(li) - 1) * 20 + 3) or 0
    end,
    set = function(_, v) tgt_set_param(70, clamp(math.floor(v + 0.5), 0, 9)) end,
    to_n = function(v) return (clamp(math.floor(v + 0.5), 0, 9) + 0.5) / 10 end,
    from_n = function(n) return math.min(9, math.floor(clamp(n, 0, 1) * 10)) end,
    def = 0,
    push = function() tgt_set_param(70, 0) end,
    disp = function(v) return LBL[clamp(math.floor(v + 0.5), 0, 9)] or "?" end,
  }
end
local function make_slicer_page()
  local cells = {}
  local function put(r, c, spec) cells[r .. "," .. c] = spec end

  local RATE_LBL = { [0]="1/4", [1]="1/8", [2]="1/12", [3]="1/16", [4]="1/24", [5]="1/32" }
  local GRID_LBL = { [0]="1/4", [1]="1/8", [2]="1/12", [3]="1/16", [4]="1/24",
                     [5]="1/32", [6]="1/48", [7]="1/64", [8]="1/96", [9]="1/128" }
  local MODE_LBL = { [0]="Rnd", [1]="Steps", [5]="All" }
  local NOTE_N = { "C","C#","D","D#","E","F","F#","G","G#","A","A#","B" }
  local function note_name(n)
    n = math.floor(n + 0.5)
    return NOTE_N[(n % 12) + 1] .. tostring(math.floor(n / 12) - 1)
  end
  -- Source slices : 0 = Transitoires, 1 = Grid (param 32)
  local function is_grid_src() return (tgt_get(32) or 0) > 0.5 end
  -- Mode : 0 Random, 1 Steps, 5 All
  local function mode_val() return math.floor((tgt_get(14) or 5) + 0.5) end
  local function is_link() return (tgt_get(177) or 0) > 0.5 end

  -- plage lineaire arrondie a un pas
  local function cell_lin(r, c, label, off, id, lo, hi, def, step, disp, inactive)
    step = step or 1
    put(r, c, {
      label = label, pid = id,
      get = function() return tgt_get(off) end,
      set = function(_, v) tgt_set_param(id, clamp(v, lo, hi)) end,
      to_n = function(v) return lin_to_n(v, lo, hi) end,
      from_n = function(n) return clamp(math.floor((lo + n * (hi - lo)) / step + 0.5) * step, lo, hi) end,
      def = def,
      push = function() tgt_set_param(id, def) end,
      disp = disp or function(v) return string.format("%.0f", v) end,
      inactive = inactive,
    })
  end
  -- liste de valeurs discretes (zones egales sur la course du knob)
  local function cell_list(r, c, label, off, id, vals, def, push, labels, inactive)
    local N = #vals
    put(r, c, {
      label = label, pid = id,
      get = function() return tgt_get(off) end,
      set = function(_, v) tgt_set_param(id, v) end,
      to_n = function(v)
        local best, bi = math.huge, 1
        for i, x in ipairs(vals) do
          local d = math.abs(x - v)
          if d < best then best, bi = d, i end
        end
        return (bi - 0.5) / N
      end,
      from_n = function(n) return vals[math.min(N, math.floor(n * N) + 1)] end,
      def = def,
      push = push or function() tgt_set_param(id, def) end,
      disp = function(v)
        local iv = math.floor(v + 0.5)
        if labels and labels[iv] then return labels[iv] end
        return tostring(iv)
      end,
      inactive = inactive,
    })
  end

  -- ===== Ligne A =====
  cell_lin(0, 0, "Attack", 174, PID.slice_attack, 0, 100, 0, 1,
    function(v) return string.format("%.0f", v) end)
  put(0, 1, {                                             -- Decay : 4 ms .. Infini (courbe expo)
    label = "Decay", pid = 16,
    get = function() return tgt_get(16) end,
    set = function(_, v) tgt_set_param(16, clamp(v, 4, 2000)) end,
    to_n = function(v) return decay_ms_to_pos(v) / 100 end,
    from_n = function(n)
      if n >= 0.999 then return 2000 end
      return math.floor(decay_pos_to_ms(n * 100) + 0.5)
    end,
    def = 150,
    push = function() tgt_set_param(16, 150) end,
    disp = function(v)
      if v >= 1950 then return "∞" end
      if v >= 1000 then return string.format("%.1fs", v / 1000) end
      return string.format("%.0fms", v)
    end,
  })
  -- Steps : utile seulement en mode Steps, et pas en source Grid
  cell_lin(0, 2, "Steps", 167, 47, 1, 32, 8, 1,
    function(v) return string.format("%.0f", v) end,
    function() return mode_val() ~= 1 or is_grid_src() end)
  -- Rate : inactif si Link est ON (la subdiv suit la Grid)
  cell_list(0, 3, "Rate", 15, 15, {0, 1, 2, 3, 4, 5}, 3, nil, RATE_LBL, is_link)

  -- ===== Ligne B =====
  cell_list(1, 0, "Mode", 14, 14, {0, 1, 5}, 5, nil, MODE_LBL)
  cell_list(1, 1, "Grid", 33, 33, {0, 1, 2, 3, 4, 5, 6, 7, 8, 9}, 3,  -- 1/4 .. 1/128
    function()                                              -- push : bascule Transitoires <-> Grid
      tgt_set_param(32, tgt_get(32) > 0.5 and 0 or 1)
    end, GRID_LBL)
  cell_list(1, 2, "Preset", 169, 49, {1, 2, 3, 4}, 1,        -- push : Regen
    function() tgt_set_param(PID.slicer_regen, 1) end)
  -- Max slices detectes : 0..32 (plafond du looper). Courbe : 1ere moitie de la course = 0..4, 2e moitie = 4..32.
  -- Max : utile en detection transitoires seulement (pas en Grid)
  put(1, 3, {
    label = "Max", pid = 48,
    get = function() return tgt_get(168) end,
    set = function(_, v) tgt_set_param(48, clamp(v, 0, 32)) end,
    to_n = function(v)
      v = clamp(v, 0, 32)
      if v <= 4 then return v / 8 end
      return 0.5 + (v - 4) / 56
    end,
    from_n = function(n)
      n = clamp(n, 0, 1)
      if n <= 0.5 then return math.floor(n * 8 + 0.5) end
      return clamp(math.floor(4 + (n - 0.5) * 56 + 0.5), 4, 32)
    end,
    def = 16,
    push = function() tgt_set_param(48, 16) end,
    disp = function(v) return string.format("%.0f", v) end,
    inactive = is_grid_src,
  })

  -- ===== Ligne C =====
  -- Detect / DHold : detection transitoires uniquement
  put(2, 0, {                                              -- Detect (log 0.001..0.8), init 0.002
    label = "Detect", pid = 50,
    get = function() return tgt_get(165) end,
    set = function(_, v) tgt_set_param(50, clamp(v, 0.001, 0.8)) end,
    to_n = function(v) return clamp(math.log(math.max(v, 0.001) / 0.001) / math.log(800), 0, 1) end,
    from_n = function(n) return 0.001 * (800 ^ n) end,
    def = 0.002,
    push = function() tgt_set_param(50, 0.002) end,
    disp = function(v)
      if v < 0.01 then return string.format("%.3f", v) end
      if v < 0.1 then return string.format("%.2f", v) end
      return string.format("%.2f", v)
    end,
    inactive = is_grid_src,
  })
  cell_lin(2, 1, "DHold", 166, 51, 30, 1000, 120, 10,
    function(v)
      if v >= 1000 then return string.format("%.1fs", v / 1000) end
      return string.format("%.0fms", v)
    end,
    is_grid_src)
  put(3, 0, {                                              -- Root (init C3 = 48) ; push = Tape/Pitch si moteur arrete
    label = "Root", pid = 42,
    get = function() return tgt_get(150) end,
    set = function(_, v) tgt_set_param(42, clamp(v, 0, 127)) end,
    to_n = function(v) return lin_to_n(v, 0, 127) end,
    from_n = function(n) return math.floor(n * 127 + 0.5) end,
    def = 48,
    push = function()
      if tgt_get(2) == 0 then                              -- state 0 = looper stoppe -> moteur sampler
        tgt_set_param(43, tgt_get(171) > 0.5 and 0 or 1)
      else
        tgt_set_param(42, 48)
      end
    end,
    disp = function(v) return note_name(v) end,
  })
  put(3, 1, {                                              -- Release 0..3000 ms (courbe quadratique)
    label = "Release", pid = 44,
    get = function() return tgt_get(170) end,
    set = function(_, v) tgt_set_param(44, clamp(v, 0, 3000)) end,
    to_n = function(v) return clamp(math.sqrt(math.max(v, 0) / 3000), 0, 1) end,
    from_n = function(n)
      local r = math.floor(n * n * 3000 + 0.5)
      if r < 5 then r = 0 end
      return r
    end,
    def = 0,
    push = function() tgt_set_param(44, 0) end,
    disp = function(v)
      if v <= 0 then return "0"
      elseif v >= 1000 then return string.format("%.1fs", v / 1000)
      else return string.format("%.0fms", v) end
    end,
  })

  -- ===== Ligne D : D1-D2 libres, D3 = Link Rate (push), D4 = Pitch spread =====
  -- 30 nov. : C4 = SLICE DENSITY (proportion de slices jouees, param 71, lue en 112000 + (looper*3 + part)*20 + 8),
  -- separee de Rec Density (Quantize Replace facon Echoplex) ; push = Link Rate (comme avant : la case ne faisait que le push)
  put(2, 3, {
    label = "S.Dens", pid = 71,
    get = function()
      local li = page_targets()[1]
      return reaper.gmem_read(112000 + ((li - 1) * 3 + active_part(li) - 1) * 20 + 8) or 100
    end,
    set = function(_, v) tgt_set_param(71, clamp(v, 0, 100)) end,
    to_n = function(v) return clamp(v / 100, 0, 1) end,
    from_n = function(n) return math.floor(clamp(n, 0, 1) * 100 + 0.5) end,
    def = 100,
    push = function() tgt_set_param(PID.slicer_link, tgt_get(177) > 0.5 and 0 or 1) end,
    disp = function(v) return string.format("%.0f%%", v) .. (tgt_get(177) > 0.5 and " L" or "") end,
  })
  cell_lin(2, 2, "Pitch", 34, 34, 0, 100, 0, 1,
    function(v) return string.format("%.0fst", v) end)
  -- V3.27 : D3 = SCALER (gamme du Pitch / clavier / Pitch Spread), en ROSE (famille Pitch) pour le distinguer du Slicer.
  -- Lu dans la zone de publication supplementaire du JSFX (112000 + (looper*3 + part)*20 + 3), ecrit par le param 70.
  put(3, 2, scaler_cell())
  cell_lin(3, 3, "Dry/Wet", 193, 61, 0, 1, 1, 0.01,             -- Slicer Dry/Wet : 0 = boucle d'origine, 1 = slicer
    function(v) return string.format("%.0f%%", v * 100) end)
  return cells
end

local function make_cloud_page()
  -- NowUndo V3.27 (disposition de l'utilisateur, 21 nov.). Lignes A(haut) .. D(bas), colonnes 1..4 :
  --   A : Pos (push = Link/Free) | Density | Size (log) | Agitation
  --   B : Spread | LFO forme (Sine / Saw / InvSaw / Random) | Rate | Depth
  --   C : Width (= Stereo de la section Output) | Diffuse (push = Freeze on/off) | PSpread (pitch des grains) | Smooth (lissage du LFO Random)
  --   D : - | - | Scaler (rose, 24 nov.) | Dry/Wet
  -- Push : valeur par defaut, sauf Pos (Link/Free) et Diffuse (Freeze). PSpread (23 nov.) : en C3, aussi page 7 / MIDI Learn.
  local cells = {}
  local function cell(r, c, label, off, id, lo, hi, def, disp)
    cells[r .. "," .. c] = {
      label = label, pid = id,
      get = function() return tgt_get(off) end,
      set = function(_, v) if id then tgt_set_param(id, clamp(v, lo, hi)) end end,
      to_n = function(v) return lin_to_n(v, lo, hi) end,
      from_n = function(n) return n_to_lin(n, lo, hi) end,
      def = def, write_id = id,
      push = function() if id then tgt_set_param(id, def) end end,
      disp = disp,
    }
  end
  local function pct(v) return string.format("%.0f%%", v * 100) end
  -- A
  cell(0, 0, "Pos", 38, PID.cloud_pos, 0, 100, 50, function(v) return string.format("%.0f%%", v) .. (tgt_get(37) > 0.5 and "" or " LINK") end)
  cells["0,0"].push = function()
    local cur = tgt_get(37)
    tgt_set_param(37, cur > 0.5 and 0 or 1)
  end
  cell(0, 1, "Density", 26, PID.cloud_density, 0, 1, 0.5, pct)
  -- Size : 1 .. 1000 ms en echelle log (meme course que le bouton du looper)
  cells["0,2"] = {
    label = "Size", pid = PID.cloud_size,
    get = function() return tgt_get(190) end,
    set = function(_, v) tgt_set_param(PID.cloud_size, clamp(v, 1, 1000)) end,
    to_n = function(v) return clamp(math.log(math.max(v, 1)) / math.log(1000), 0, 1) end,
    from_n = function(n) return clamp(1000 ^ clamp(n, 0, 1), 1, 1000) end,
    def = 80,
    push = function() tgt_set_param(PID.cloud_size, 80) end,
    disp = function(v) if v >= 100 then return string.format("%.0fms", v) end return string.format("%.1fms", v) end,
  }
  cell(0, 3, "Agitation", 27, PID.cloud_chaos, 0, 1, 0, pct)
  -- B
  cell(1, 0, "Spread", 28, PID.cloud_spread, 0, 1, 0.1, pct)
  cells["1,1"] = {
    label = "LFO", pid = 39,
    get = function() return tgt_get(39) end,
    set = function(_, v) tgt_set_param(39, clamp(math.floor(v + 0.5), 0, 3)) end,
    to_n = function(v) return clamp(v / 3, 0, 1) end,
    from_n = function(n) return n * 3 end,
    def = 0,
    push = function() tgt_set_param(39, 0) end,
    disp = function(v) local k = math.floor(v + 0.5); return ({ [0] = "Sine", "Saw", "InvSaw", "Random" })[k] or "Sine" end,
  }
  cell(1, 2, "Rate", 40, PID.cloud_lfo_rate, 0.1, 4, 1, function(v) return string.format("%.1fHz", v) end)
  cell(1, 3, "Depth", 41, PID.cloud_lfo_depth, 0, 100, 0, function(v) return string.format("%.0f%%", v) end)
  -- C
  cell(2, 0, "Width", 21, PID.stereo_width, 0, 1, 0, pct)
  cell(2, 1, "Diffuse", 192, PID.cloud_diffuse, 0, 1, 0, function(v) return pct(v) .. (tgt_get(191) > 0.5 and " FRZ" or "") end)
  cells["2,1"].push = function() tgt_set_param(PID.cloud_freeze, tgt_get(191) > 0.5 and 0 or 1) end   -- push = Freeze
  cell(2, 2, "PSpread", 35, PID.cloud_pitch, 0, 100, 0, function(v) return string.format("%.0f%%", v) end)   -- dispersion de pitch des grains
  cell(2, 3, "Smooth", nil, 68, 0, 1, 0, pct)                     -- lissage du LFO Random (param 68)
  cells["2,3"].get = function()                                    -- relu dans la zone 112000 + (looper*3 + part)*20 (V3.27)
    local i = page_targets()[1]
    return reaper.gmem_read(112000 + ((i - 1) * 3 + active_part(i) - 1) * 20) or 0
  end
  -- D
  cells["3,2"] = scaler_cell()                                    -- V3.27 : Scaler (rose), meme place que sur la page Slicer
  cell(3, 3, "Dry/Wet", 36, PID.cloud_mix, 0, 1, 1, pct)
  return cells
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

-- ===== v3.4 : moteur des pages 7 (Custom) et 8 (Display) — tout dans la table CU (pas de nouvelles locales) =====
local CU = { K = {}, B = {}, raw = nil, cache = {}, t = -10, recolor = false }
for _, k in ipairs(CU_KNOBS) do CU.K[k[1]] = k end
for _, b in ipairs(CU_BTNS) do CU.B[b[1]] = b end
-- famille -> { r, g, b (fenetre), valeur couleur du vrai Twister (meme echelle que TW_PAGE_COLOR) }
CU.FAM = { play = {0.90, 0.25, 0.25, 84}, pitch = {0.95, 0.40, 0.70, 108}, inout = {0.20, 0.75, 0.40, 50},
           slicer = {0.95, 0.85, 0.20, 63}, cloud = {0.25, 0.55, 0.95, 126}, fx = {1.00, 0.18, 0.63, 100},
           mod = {0.25, 0.80, 0.90, 22} }   -- 9 dec. : Modulation (couleur de la page 10)
CU.FRAC = { [0] = "Free", "1/2", "1/3", "1/4", "1/6", "1/8", "1/12", "1/16", "1/32", "1/64" }
function CU.n_of(k, v)
  local lo, hi, c = k[6], k[7], k[9]
  if c == "log" then return clamp(math.log(math.max(v, lo) / lo) / math.log(hi / lo), 0, 1) end
  local n = clamp((v - lo) / (hi - lo), 0, 1)
  if type(c) == "number" then n = n ^ (1 / c) end
  return n
end
function CU.v_of(k, n)
  n = clamp(n, 0, 1)
  local lo, hi, c, st = k[6], k[7], k[9], k[10]
  local v
  if c == "log" then v = lo * (hi / lo) ^ n
  elseif type(c) == "number" then v = lo + (n ^ c) * (hi - lo)
  else v = lo + n * (hi - lo) end
  if st then v = math.floor(v / st + 0.5) * st end
  return clamp(v, lo, hi)
end
-- V3.27 : offset de lecture "xN" = zone de publication supplementaire 112000 + (looper*3 + part)*20 + N
function CU.rd(k, s)
  local x = type(k[5]) == "string" and tonumber(k[5]:match("^x(%d+)$"))
  if x then return reaper.gmem_read(112000 + ((s - 1) * 3 + active_part(s) - 1) * 20 + x) or 0 end
  if k[5] == "z0" then return reaper.gmem_read(127000 + s - 1) or 0 end   -- 10 dec. (53) : Action Quantize (par looper)
  return read_fb(s, k[5])
end
CU.SCALE = { [0] = "Free", "1/2 ton", "Par ton", "Penta", "Majeure", "Min harm", "Min mel", "Dimin.", "Augm.", "Octave" }
-- V3.27 : sous-page de la page 7 (1..4 = 7a..7d), ExtState nowundo_vl/tw_cu_sub ; assignations "custom", "custom2".."custom4"
function CU.sub() return math.max(1, math.min(4, math.floor(tonumber(reaper.GetExtState(VL_SEC, "tw_cu_sub")) or 1))) end
function CU.ext(sub) return sub == 1 and "custom" or ("custom" .. sub) end
-- valeur normalisee 0..1 du knob k sur le looper s
function CU.get_n(k, s)
  if k[11] then
    local len = read_fb(s, 46)
    if len <= 0 then return 0 end
    local i0, w0 = read_fb(s, 44), read_fb(s, 45)
    if k[11] == "in" then return clamp(i0 / len, 0, 1) end
    if k[11] == "out" then return clamp((i0 + w0) / len, 0, 1) end
    return clamp(w0 / len, 0, 1)
  end
  return CU.n_of(k, CU.rd(k, s))
end
function CU.set_n(k, s, n)
  if not looper_alive(s, reaper.time_precise()) then return end
  if k[11] then
    local len = read_fb(s, 46)
    if len <= 0 then return end
    local i0, w0 = read_fb(s, 44), read_fb(s, 45)
    -- REGLE (utilisateur) : mode Width actif = In et Out AIMANTES (In decale la fenetre, l'ecart ne bouge pas : cmd 5) ;
    -- mode Out = In et Out AUTONOMES (In bouge seul, Out reste : cmd 1). Meme mode que la page 1 (tw_mode_io du looper).
    if k[11] == "in" then
      if tw_mode_io[s] == 1 then write_edit(s, 5, math.max(0, math.min(math.max(0, len - w0), n * len)), nil)
      else write_edit(s, 1, math.max(0, math.min(i0 + w0, n * len)), nil) end
    elseif k[11] == "out" then write_edit(s, 2, nil, math.max(i0, math.min(len, n * len)))   -- Out
    else write_edit(s, 3, nil, math.max(0, math.min(len - i0, n * len))) end                  -- Width
    return
  end
  write_param(s, k[4], CU.v_of(k, n))
end
-- Regle de groupe (knobs) : le looper selectionne prend la valeur, les membres de son groupe suivent du MEME DELTA
-- (course normalisee du knob) en gardant leur ecart, comme les pages Pitch / Vol. Instantane pris au debut du geste.
function CU.set_group(k, idx, n)
  local now, s = reaper.time_precise(), sel_looper()
  local g = CU.gs
  local inh = tw_inhib()
  if not g or g.idx ~= idx or g.s ~= s or g.inh ~= inh or (now - g.t) > 0.6 then   -- 9 dec. : inhibe change = nouvel instantane
    g = { idx = idx, s = s, n0 = CU.get_n(k, s), peers = {}, inh = inh }
    for _, li in ipairs(page_targets()) do
      if li ~= s and looper_alive(li, now) then g.peers[li] = CU.get_n(k, li) end
    end
    CU.gs = g
    local np = 0; for _ in pairs(g.peers) do np = np + 1 end
    INHD.log("geste %s L%d : inhibe LP=%q ML=%q -> %d pair(s) suivent", tostring(k[1]), s,
      reaper.GetExtState(VL_SEC, "group_inhibit"), reaper.GetExtState(VL_SEC, "group_inhibit_ml"), np)
  end
  g.t = now
  CU.set_n(k, s, n)
  for li, b0 in pairs(g.peers) do CU.set_n(k, li, clamp(b0 + (n - g.n0), 0, 1)) end
end
function CU.disp(k, s)
  if k[11] then return string.format("%.0f%%", CU.get_n(k, s) * 100) end
  local v = CU.rd(k, s)
  if k[1] == "scale" then return CU.SCALE[math.floor(v + 0.5)] or "?" end
  if k[1] == "speed" then return string.format("%.2fx", v) end
  if k[1] == "pitch" then return string.format("%+.1fst", v) end
  if k[1] == "io_frac" then return CU.FRAC[math.floor(v + 0.5)] or "?" end
  if k[1] == "act_q" then return ({ [0] = "Instant", "1/16", "1/8", "1/4", "1 cycle", "2 cycles", "4 cycles" })[math.floor(v + 0.5)] or "?" end
  if k[1] == "dens_len" then return "1/" .. math.floor(2 ^ math.floor(v + 0.5) + 0.5) end
  if k[10] then return string.format("%.0f", v) end
  if k[7] - k[6] >= 10 then return string.format("%.0f", v) end
  return string.format("%.2f", v)
end
-- Regle de groupe : les push agissent sur le looper selectionne ET les membres de son groupe (chacun selon son etat)
function CU.fire(bid, kid)
  local bb = CU.B[bid]
  if bb and bb[3] == "mod" then CU.mod_btn(bid) return end   -- 9 dec. : Modulation : une fois (pas par looper)
  local now = reaper.time_precise()
  for _, s in ipairs(page_targets()) do
    if looper_alive(s, now) then CU.fire1(bid, kid, s) end
  end
end
function CU.fire1(bid, kid, s)
  local b = CU.B[bid]
  if not b then return end
  if bid == "knob_def" then
    local k = kid and CU.K[kid]
    if k and (k[11] or k[4]) then
      if k[11] then CU.set_n(k, s, (k[11] == "in") and 0 or 1) else write_param(s, k[4], k[8]) end
    end
    return
  end
  if b[4] then
    local base = gbase(s, active_part(s))
    if b[5] ~= nil then reaper.gmem_write(base + 49, b[5]) end
    reaper.gmem_write(base + 48, b[4])
  elseif b[6] then
    if b[7] == "tog" then write_param(s, b[6], read_fb(s, b[8]) > 0.5 and 0 or 1)
    else write_param(s, b[6], b[7]) end
  end
end
-- Page 7 : cellules construites a partir des assignations du MIDI Learn (ExtState NowUndo_MIDILearn / custom)
-- 29 nov. : rushes continus sur la page Custom (id rush_<id>) : valeur 0..1 dans NowUndo_Scn/cx_<id>, lue par le Scenario
function CU.rx_get(rid) return clamp(tonumber(reaper.GetExtState("NowUndo_Scn", "cx_" .. rid)) or 0, 0, 1) end
function CU.rx_set(rid, n) reaper.SetExtState("NowUndo_Scn", "cx_" .. rid, string.format("%.4f", clamp(n, 0, 1)), false) end
function CU.rx_fire(rid)
  local cur = reaper.GetExtState("NowUndo_Scn", "mcr")
  reaper.SetExtState("NowUndo_Scn", "mcr", cur .. string.format("%d\t\t%.3f\t\n", rid, reaper.time_precise()), false)
end
function CU.rush_load()
  local rev = reaper.GetExtState("NowUndo_Macros", "rev")
  if rev ~= CU.rn_rev then
    CU.rn_rev, CU.rn, CU.rc, CU.rn_n = rev, {}, {}, 0
    for line in (reaper.GetExtState("NowUndo_Macros", "set") or ""):gmatch("[^\r\n]+") do
      local id, nm, tx = line:match("^M\t(%d+)\t[^\t]*\t([^\t]*)\t([^\t]*)")
      if id then
        CU.rn[tonumber(id)] = (nm ~= "" and nm) or tx
        CU.rc[tonumber(id)] = tx:find("%d%a*%%?%s*%.%.%s*%-?%.?%d") ~= nil   -- rush continu (plage a..b)
        CU.rn_n = CU.rn_n + 1
      end
    end
    CU.raw = nil                                     -- liste des rushes changee : cellules a refaire
  end
end
function CU.rush_name(rid)
  CU.rush_load()
  return (CU.rn[rid] or ("Rush " .. rid)):sub(1, 12)
end
-- 29 nov. : rush glisse depuis le Scenario et relache sur un knob de la page 7 (ExtState NowUndo_Macros/drop_tw,
-- meme contenu que le depot vers le Launchpad : ids, position ECRAN du curseur, heure) -> knob k<idx> = rush_<id>,
-- son push est libere (push = declenche le rush). Plusieurs rushes : les suivants sur les knobs libres d'apres.
function CU.drop_poll(page, start_x, start_y, cell_w, cell_h)
  local dq = reaper.GetExtState("NowUndo_Macros", "drop_tw")
  if dq == "" then return end
  local ids_s, X, Y, ts = dq:match("^([%d,]+)\t(-?%d+)\t(-?%d+)\t([%d%.]+)")
  if not ids_s or reaper.time_precise() - tonumber(ts) > 3 then reaper.SetExtState("NowUndo_Macros", "drop_tw", "", false) return end
  local ox, oy = gfx.clienttoscreen(0, 0)
  local _, oy2 = gfx.clienttoscreen(0, gfx.h)
  local cx = tonumber(X) - ox
  local cy = (oy2 < oy) and (oy - tonumber(Y)) or (tonumber(Y) - oy)
  if cx < 0 or cy < 0 or cx > gfx.w or cy > gfx.h then return end   -- pas sur cette fenetre (le Launchpad le prendra peut-etre)
  reaper.SetExtState("NowUndo_Macros", "drop_tw", "", false)
  if page ~= 7 then
    reaper.SetExtState("NowUndo_Macros", "drop_tw_ok", "passe le Twister en page 7 (Custom) puis relache sur un knob", false)
    return
  end
  local col = math.floor((cx - start_x) / cell_w)
  local row = math.floor((cy - start_y) / cell_h)
  if col < 0 or col > 3 or row < 0 or row > 3 then return end
  local sub = CU.sub()
  local key = CU.ext(sub)
  local a, order = {}, {}
  for k, id in (reaper.GetExtState(LEARN_EXT, key) or ""):gmatch("([kb]%d+)=([%w_]+)") do a[k] = id end
  local idx, first = row * 4 + col, nil
  for rid in ids_s:gmatch("%d+") do
    while idx <= 15 and first and a["k" .. idx] do idx = idx + 1 end
    if idx > 15 then break end
    a["k" .. idx], a["b" .. idx] = "rush_" .. rid, nil
    first = first or idx
    idx = idx + 1
  end
  for i = 0, 15 do for _, p in ipairs({ "k", "b" }) do if a[p .. i] then order[#order + 1] = p .. i .. "=" .. a[p .. i] end end end
  reaper.SetExtState(LEARN_EXT, key, table.concat(order, ";"), true)
  CU.t, CU.raw = -10, nil
  reaper.SetExtState("NowUndo_Macros", "drop_tw_ok", string.format("page 7%s, knob %d", string.char(96 + sub), (first or 0) + 1), false)
end
function CU.cells()
  local now = reaper.time_precise()
  if now - CU.t < 0.25 then return CU.cache end
  CU.t = now
  CU.rush_load()                                      -- rushes renommes / supprimes : CU.raw remis a nil
  local sub = CU.sub()
  local araw = reaper.GetExtState("NowUndo_MIDILearn", CU.ext(sub)) or ""
  local sraw = reaper.GetExtState("NowUndo_MIDILearn", CU.ext(sub) .. "s") or ""   -- 9 dec. : 2e parametre (push tenu)
  local raw = sub .. "|" .. araw .. "|" .. sraw
  if raw == CU.raw then return CU.cache end
  CU.raw, CU.recolor = raw, true
  CU.held = {}
  local asg, sec = {}, {}
  for key, id in araw:gmatch("([kb]%d+)=([%w_]+)") do asg[key] = id end
  for i, id in sraw:gmatch("s(%d+)=([%w_]+)") do sec[tonumber(i)] = id end
  local cells = {}
  for idx = 0, 15 do
    local kid, bid = asg["k" .. idx], asg["b" .. idx]
    local k, b = kid and CU.K[kid], bid and CU.B[bid]
    local sp = k and kid == "fx_type"
    if sp then   -- Effet du slot choisi (D5-D8) : position dans la bibliotheque du FX Router, nom de l'effet affiche
      local fam = CU.FAM.fx
      cells[math.floor(idx / 4) .. "," .. (idx % 4)] = {
        label = k[2], col = { fam[1], fam[2], fam[3] }, twc = fam[4],
        get = function() return CU.fx_pos and CU.fx_pos() or 0 end,
        set = function(_, n) if CU.fx_move then CU.fx_move(clamp(n, 0, 1), true) end end,
        to_n = function(n) return n end, from_n = function(n) return n end,
        push = function() if bid then CU.fire(bid, kid) end end,
        push_rel = bid and function() CU.fire(bid, kid) end or nil,   -- 9 dec. : push en gate (relachement)
        disp = function() return CU.fx_name and CU.fx_name() or "" end,
      }
      k = nil
    end
    local rid = kid and tonumber(kid:match("^rush_(%d+)$"))   -- 29 nov. : knob = RUSH CONTINU (le knob parcourt ses plages a..b)
    if rid then CU.rush_load() end
    if rid and CU.rn_n > 0 and not CU.rn[rid] then rid = nil; k = nil end   -- rush supprime : case vide
    if rid then
      local cont = CU.rc[rid]
      cells[math.floor(idx / 4) .. "," .. (idx % 4)] = {
        label = CU.rush_name(rid), col = { 0.30, 0.85, 0.90 }, twc = 56,
        get = function() return CU.rx_get(rid) end,
        set = function(_, n) CU.rx_set(rid, n) end,
        to_n = function(n) return n end, from_n = function(n) return n end,
        push = function() if bid then CU.fire(bid, kid) else CU.rx_fire(rid) end end,   -- push = declenche le rush entier
        disp = function() return cont and string.format("%.0f%%", CU.rx_get(rid) * 100) or "push" end,
      }
      k = nil; sp = true
    end
    if (k and k[3] == "mod") or (not k and not sp and b and b[3] == "mod") then
      -- 9 dec. : MODULATION : le knob est celui de la page 10 (meme reglage, meme affichage) ; push = fonction choisie,
      -- sinon le push du knob de la page 10 (Sync = bascule, Choix = arreter...)
      local fam = CU.FAM.mod
      local src = k and CU.mod_cell(CU_MODPOS[kid])
      local cell = { push = function() if bid then CU.fire(bid, kid) elseif src and src.push then src.push() end end,
        push_rel = bid and function() CU.fire(bid, kid) end or nil }
      if src then setmetatable(cell, { __index = src })   -- couleur, libelle, plage : ceux du knob de la page 10
      else
        cell.col, cell.twc = { fam[1], fam[2], fam[3] }, fam[4]
        cell.label = (b and b[2] or "Modulation"):gsub("^Modulation : ", "")
        cell.get, cell.set = function() return 0 end, function() end
        cell.to_n, cell.from_n = function(n) return n end, function(n) return n end
        cell.disp = function() return "push" end
      end
      cells[math.floor(idx / 4) .. "," .. (idx % 4)] = cell
      k = nil; sp = true
    end
    if (k or b) and not sp then
      local fam = CU.FAM[(k and k[3]) or (b and b[3]) or ""]
      cells[math.floor(idx / 4) .. "," .. (idx % 4)] = {
        label = k and k[2] or b[2], col = fam and { fam[1], fam[2], fam[3] } or nil, twc = fam and fam[4] or nil,
        get = function() return k and CU.get_n(k, sel_looper()) or 0 end,
        set = function(_, n) if k then CU.set_group(k, idx, n) end end,
        to_n = function(n) return n end, from_n = function(n) return n end,
        push = function() CU.fire(bid or "knob_def", kid) end,   -- push non assigne = valeur par defaut du knob
        push_rel = bid and function() CU.fire(bid, kid) end or nil,   -- 9 dec. : push en gate (relachement)
        disp = function()
          if k then return CU.disp(k, sel_looper()) end
          if bid == "dub_ad" then return read_fb(sel_looper(), 159) > 0.5 and "D" or "A" end   -- 9 dec. : overdub A / D
          return b and "push" or ""
        end,
      }
    end
  end
  for idx = 0, 15 do                                  -- 9 dec. : knob double (push tenu = 2e parametre)
    local key = math.floor(idx / 4) .. "," .. (idx % 4)
    local p, sc = cells[key], sec[idx] and CU.sec_cell(sec[idx], idx)
    if p and sc then cells[key] = CU.dual_cell(p, sc, idx) end
  end
  CU.cache = cells
  return cells
end
-- 9 dec. : KNOB DOUBLE (vrai Twister, page 7) : tourner = parametre principal ; push TENU + tourner = 2e parametre
-- (choisi dans le MIDI Learn, rangee « Knob N push tenu »). Le 2e garde sa valeur au relachement. Push tape sans tourner =
-- fonction du push (au relachement). Pendant l'appui, l'anneau et la couleur sont ceux du 2e parametre.
CU.held = {}
function CU.sec_cell(kid, idx)
  local k = CU.K[kid]
  if not k or kid == "fx_type" then return nil end
  if k[3] == "mod" then return CU.mod_cell(CU_MODPOS[kid]) end
  local fam = CU.FAM[k[3]]
  return {
    label = k[2], col = fam and { fam[1], fam[2], fam[3] } or nil, twc = fam and fam[4] or nil,
    get = function() return CU.get_n(k, sel_looper()) end,
    set = function(_, n) CU.set_group(k, 200 + idx, n) end,   -- autre instantane de groupe que le principal
    to_n = function(n) return n end, from_n = function(n) return n end,
    disp = function() return CU.disp(k, sel_looper()) end,
  }
end
function CU.dual_cell(p, sc, idx)
  local px = { prim = p, sec = sc }
  px.set = function(a, n)
    local h = CU.held[idx]
    if h then h.turned = true; return sc.set(a, n) end
    return p.set(a, n)
  end
  px.push_rel = nil                                   -- pas de Gate sur un knob double (le push tenu sert au 2e parametre)
  px.label2 = sc.label
  return setmetatable(px, { __index = function(_, f) return (CU.held[idx] and sc or p)[f] end })
end
-- appui d'un push du vrai Twister : knob double de la page 7 -> on attend (tourner = 2e parametre, sinon push au relachement)
function CU.hold_press(idx, page)
  if page ~= 7 then return false end
  local spec = CU.cells()[math.floor(idx / 4) .. "," .. (idx % 4)]
  if not (spec and rawget(spec, "sec")) then return false end
  CU.held[idx] = { turned = false }
  CU.recolor = true                                   -- anneau + couleur du 2e parametre
  return true
end
-- 9 dec. : relachement d'un push du Twister. Page 7 : un push coche « Gate » dans le MIDI Learn (ExtState custom<n>g)
-- refait sa fonction au relachement (bascules : on revient a l'etat d'avant ; ex. Beat Repeat ou Dub A/D tenus).
function CU.btn_release(idx, page)
  local h = CU.held[idx]
  if h then                                           -- knob double : fin du push tenu
    CU.held[idx] = nil
    CU.recolor = true
    return (not h.turned) and "tap" or nil            -- tape sans tourner : l'appelant fait la fonction du push
  end
  if page ~= 7 then return end
  local g = "," .. (reaper.GetExtState("NowUndo_MIDILearn", CU.ext(CU.sub()) .. "g") or "") .. ","
  if not g:find("," .. idx .. ",", 1, true) then return end
  local spec = CU.page_cells(7)[math.floor(idx / 4) .. "," .. (idx % 4)]
  if spec and spec.push_rel then spec.push_rel() end
end
-- Page 8 : affichage (lecture seule). Rangees 1-2 : position de lecture L1..L8 ; rangees 3-4 : VU de sortie L1..L8.
CU.P8 = {}
for i = 1, 8 do
  local r, c = math.floor((i - 1) / 4), (i - 1) % 4
  CU.P8[r .. "," .. c] = {
    label = "L" .. i .. " Pos", looper = i,
    get = function(li) return read_fb(li, 47) end, set = function() end,
    to_n = function(v) return clamp(v / 100, 0, 1) end, from_n = function(n) return n end,
    disp = function(v) return string.format("%.0f%%", v) end,
  }
  CU.P8[(r + 2) .. "," .. c] = {
    label = "L" .. i .. " Out", looper = i,
    get = function(li) return read_fb(li, 173) end, set = function() end,
    to_n = function(v) return clamp((20 * math.log(math.max(v, 0.00001), 10) + 48) / 48, 0, 1) end,
    from_n = function(n) return n end,
    disp = function(v) if v < 0.0001 then return "-inf" end return string.format("%.0fdB", 20 * math.log(v, 10)) end,
  }
end
-- V3.27 : page 9 « LOOPER » = reglages principaux du looper selectionne (et de son groupe, meme regle que la page 7).
-- Appelee par le MIDI Learn / un rush (go t9) et, si les pages ne sont pas verrouillees, a chaque selection d'un looper.
-- Rangees de haut en bas, colonnes A..D :
--   1 : Volume | Feedback | Stereo | Grain (rose)              (rouge sauf Grain)
--   2 : Speed | Pitch | Scaler | Grain Fade                     (rose)
--   3 : In (push = reset In/Out) | Out (push = Out <-> Width) | BR Mix (push = Beat Repeat) | Quantize (push = Full Loop)  (vert)
--   4 : Rec Density (push = REC) | Play (push = Stop/Play) | Clear (push = Clear) | Auto Seuil (push = Auto)  (rouge)
-- Push non precise = valeur par defaut du knob.
CU.RED, CU.PINK, CU.GREEN = { 0.90, 0.25, 0.25, 84 }, { 0.95, 0.40, 0.70, 108 }, { 0.20, 0.75, 0.40, 50 }
function CU.p9_cell(kid, label, fam, bid)
  local k = CU.K[kid]
  return {
    label = label, col = { fam[1], fam[2], fam[3] }, twc = fam[4],
    get = function() return CU.get_n(k, sel_looper()) end,
    set = function(_, n) CU.set_group(k, 900 + (CU.p9idx[kid] or 0), n) end,
    to_n = function(n) return n end, from_n = function(n) return n end,
    push = function() CU.fire(bid or "knob_def", kid) end,
    disp = function() return CU.disp(k, sel_looper()) end,
  }
end
function CU.p9_build()
  local P, R, K, G = {}, CU.RED, CU.PINK, CU.GREEN
  local L = { { "out_vol", "Volume", R }, { "feedback", "Feedback", R }, { "stereo", "Stereo", R }, { "grain", "Grain", K },
              { "speed", "Speed", K }, { "pitch", "Pitch", K, "link" }, { "scale", "Scaler", K }, { "grain_fade", "Grn Fade", K },
              { "in", "In", G, "full_loop" }, { "out", "Out", G }, { "br_mix", "BR Mix", G, "beat_rep" }, { "io_frac", "Quantize", G, "full_loop" },
              { "rec_dens", "Rec Dens", R, "rec" }, nil, nil, { "auto_thr", "Auto Seuil", R, "auto" } }
  CU.p9idx = {}
  for i = 1, 16 do
    local e = L[i]
    if e then CU.p9idx[e[1]] = i; P[math.floor((i - 1) / 4) .. "," .. ((i - 1) % 4)] = CU.p9_cell(e[1], e[2], e[3], e[4]) end
  end
  -- Speed : le push remet Speed a 1 ET Pitch a 0 (Pitch : push = Link P/S on / off, via le bouton "link")
  P["1,0"].push = function()
    local now = reaper.time_precise()
    for _, li in ipairs(page_targets()) do
      if looper_alive(li, now) then
        write_param(li, 3, 1)                                          -- boite 1 (+180/+181) : Speed = 1
        local b = gbase(li, active_part(li))                           -- boite 2 (+195/+196) : Pitch = 0 (meme cycle)
        reaper.gmem_write(b + 196, 0); reaper.gmem_write(b + 195, 4)
      end
    end
  end
  -- Out : le push bascule le knob entre Out et Width (comme la page In/Out)
  local o = P["2,1"]
  -- Out <-> Width = le MEME mode que la page 1 (tw_mode_io du looper selectionne) : In le suit aussi
  local function w_on() return tw_mode_io[sel_looper()] == 1 end
  o.get = function() return CU.get_n(CU.K[w_on() and "width" or "out"], sel_looper()) end
  o.set = function(_, n) CU.set_group(CU.K[w_on() and "width" or "out"], 910, n) end
  o.disp = function() o.label = w_on() and "Width" or "Out"; return (w_on() and "W " or "") .. CU.disp(CU.K[w_on() and "width" or "out"], sel_looper()) end
  o.push = function() local l = sel_looper(); tw_mode_io[l] = 1 - (tw_mode_io[l] or 0); o.label = w_on() and "Width" or "Out" end
  -- Play / Clear : le knob ne fait rien, seul le push agit ; l'anneau montre l'etat
  local function st() return read_fb(sel_looper(), 2) end
  P["3,1"] = { label = "Play", col = { R[1], R[2], R[3] }, twc = R[4],
    get = function() local v = st(); return (v >= 2 and v <= 6) and 1 or 0 end, set = function() end,
    to_n = function(n) return n end, from_n = function(n) return n end,
    push = function() CU.fire("stop_play") end,
    disp = function() local v = st(); return v == 1 and "REC" or ((v >= 2 and v <= 6) and "PLAY" or (v >= 7 and "ATTENTE" or "STOP")) end }
  P["3,2"] = { label = "Clear", col = { R[1], R[2], R[3] }, twc = R[4],
    get = function() return (reaper.gmem_read(gbase(sel_looper(), active_part(sel_looper())) + 46) or 0) > 0 and 1 or 0 end, set = function() end,
    to_n = function(n) return n end, from_n = function(n) return n end,
    push = function() CU.fire("clear") end,
    disp = function() return (reaper.gmem_read(gbase(sel_looper(), active_part(sel_looper())) + 46) or 0) > 0 and "boucle" or "vide" end }
  return P
end
CU.P9 = CU.p9_build()

-- 3 dec. : page 10 « MODULATION » (CONTEXTUELLE : elle ne s'ouvre que sur appel : rush "go tmod" ; le Launchpad retient la page d'avant).
-- Regle la modulation SELECTIONNEE (ExtState nowundo_vl/mod_sel = la derniere posee ; knob 1 = choisir parmi celles du projet).
-- Les modulations sont posees par les rushes (mlfo / mside) ; moteur = nowundo_mod.lua (module partage avec le Launchpad).
--   Rangee 1 : BASE (baseline) | Profondeur | Vitesse (Hz ou division) | Forme          (LFO)
--   Rangee 2 : Phase | Direction | Sync tempo (push = bascule) | Choix (quelle modulation regler ; push = l'arreter)
--   Rangee 3 : Attaque | Relachement | Seuil bas | Seuil haut                                       (side-chain)
--   Rangee 4 : Retour (push = page d'avant) | Tout arreter (push) | - | PARAMETRE MODULE (9 dec. : son nom, sa valeur en direct ;
--              tourner = Base, comme dans REAPER ou bouger un parametre module deplace sa base)
CU.MOD = nil
do
  local src = (debug.getinfo(1, "S").source or ""):gsub("^@", "")
  local ok, m = pcall(dofile, (src:match("^(.*[\\/])") or "") .. "nowundo_mod.lua")
  if ok and type(m) == "table" then CU.MOD = m else CU.MOD_ERR = tostring(m) end
end
function CU.mod_cur()
  local M = CU.MOD
  if not M then return nil, {}, 0 end
  local L = M.load()
  local id = reaper.GetExtState(VL_SEC, "mod_sel")
  for i, e in ipairs(L) do if e.id == id then return e, L, i end end
  if L[1] then return L[1], L, 1 end
  return nil, L, 0
end
function CU.mod_num(e, k, d) local v = e and CU.MOD.get(e, k); return tonumber(v) or d end
function CU.p10_cell(label, twc, kind, spec)                  -- kind : "lfo" | "side" | nil (les deux) ; spec : get/set/disp (valeurs 0..1)
  local function on() local e = CU.mod_cur(); return e and (kind == nil or e.kind == kind or (kind == "lfo" and e.kind == "sh")) and e or nil end   -- 4 dec. : le S&H se regle avec les knobs du LFO
  return {
    label = label, col = { 0.25, 0.80, 0.90 }, twc = twc,
    get = function() local e = on(); return e and clamp(spec.get(e), 0, 1) or 0 end,
    set = function(_, n) local e = on(); if e and spec.set then spec.set(e, clamp(n, 0, 1)) end end,
    to_n = function(n) return n end, from_n = function(n) return n end,
    inactive = (kind ~= nil) and function() local e = CU.mod_cur(); return e ~= nil and not on() end or nil,   -- 9 dec. : knob inutile pour ce type (LFO <-> side-chain) = grise (fenetre, web, anneau eteint)
    push = spec.push and function() local e = on(); if e or spec.always then spec.push(e) end end or nil,
    disp = function() local e = on(); return e and spec.disp(e) or "-" end,
  }
end
-- 9 dec. : plage parcourue par la modulation, dans l'echelle du parametre (0..1) : base, profondeur, direction
-- (REAPER : direction -1 = sous la base, 0 = centree, +1 = au-dessus)
function CU.mod_range(e)
  local side = e.kind == "side"
  local b = CU.mod_num(e, "mod.baseline", e.base or 0)
  local st = CU.mod_num(e, side and "acs.strength" or "lfo.strength", 0)
  local d = CU.mod_num(e, side and "acs.dir" or "lfo.dir", 0)
  local lo, hi
  if d < 0 then lo, hi = b - st, b elseif d > 0 then lo, hi = b, b + st else lo, hi = b - st / 2, b + st / 2 end
  return clamp(lo, 0, 1), clamp(hi, 0, 1), b
end
-- 9 dec. : couleur du parametre module : celle de sa famille (Speed / Pitch = rose, Volume = rouge, Slicer = jaune...) si c'est
-- un reglage du looper Dripsody ; sinon orange (effet / instrument)
CU.MOD_FOREIGN = { 1.00, 0.55, 0.10, 92 }
function CU.mod_color(e, tr, fx)
  if CU._mcol_id == e.id .. ":" .. tostring(e.p) then return CU._mcol end
  local c = CU.MOD_FOREIGN
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  if tostring(nm or ""):lower():find("nowundo", 1, true) and CU.MOD.ID2P then
    for id, p in pairs(CU.MOD.ID2P) do
      if p == e.p then
        for _, k in ipairs(CU_KNOBS) do if k[4] == id and CU.FAM[k[3]] then c = CU.FAM[k[3]] break end end
      end
    end
  end
  CU._mcol_id, CU._mcol = e.id .. ":" .. tostring(e.p), c
  return c
end
-- 9 dec. : texte « dans les unites du parametre » d'une valeur 0..1 (ex. « 2400 Hz », « -3.0 st »)
function CU.mod_fmt(tr, fx, p, v)
  if not reaper.TrackFX_FormatParamValueNormalized then return nil end
  local ok, s = reaper.TrackFX_FormatParamValueNormalized(tr, fx, p, v, "")
  if ok and s and s ~= "" then return s end
end
-- 9 dec. : amplitude de la modulation dans les unites du parametre (« ±1.5 st », « 1200 Hz ») ; nil si le texte n'est pas un nombre
function CU.mod_amp(e)
  local tr, fx = CU.MOD.resolve(e)
  if not tr then return nil end
  local lo, hi = CU.mod_range(e)
  local a, b = CU.mod_fmt(tr, fx, e.p, lo), CU.mod_fmt(tr, fx, e.p, hi)
  local na, ua = tostring(a or ""):match("^%s*([%-%+]?%d*%.?%d+)%s*(.-)%s*$")
  local nb, ub = tostring(b or ""):match("^%s*([%-%+]?%d*%.?%d+)%s*(.-)%s*$")
  if not na or not nb or ua ~= ub then return nil end
  local span = math.abs(tonumber(nb) - tonumber(na))
  local d = CU.mod_num(e, e.kind == "side" and "acs.dir" or "lfo.dir", 0)
  local u = (ua ~= "") and (" " .. ua) or ""
  local function nf(x) return string.format(x >= 100 and "%.0f" or (x >= 10 and "%.1f" or "%.2f"), x) end
  if d == 0 then return "±" .. nf(span / 2) .. u end
  return (d < 0 and "-" or "+") .. nf(span) .. u
end
function CU.p10_build()
  local M, P = CU.MOD, {}
  if not M then return P end
  local C_LFO, C_SIDE, C_OTHER = 22, 126, 63
  local DIVS = { "1/1", "1/2", "1/4", "1/8", "1/16", "1/32" }
  local function lg(n, lo, hi) return lo * (hi / lo) ^ n end
  local function ilg(v, lo, hi) return clamp(math.log(math.max(v, lo) / lo) / math.log(hi / lo), 0, 1) end
  local function str_key(e) return e.kind == "side" and "acs.strength" or "lfo.strength" end
  local function dir_key(e) return e.kind == "side" and "acs.dir" or "lfo.dir" end
  local sync = function(e) return M.get(e, "lfo.temposync") == "1" end
  P["1,3"] = { label = "Choix", col = { 0.25, 0.80, 0.90 }, twc = C_OTHER,
    get = function() local e, L, i = CU.mod_cur(); return (#L > 1) and (i - 1) / (#L - 1) or 0 end,
    set = function(_, n) local _, L = CU.mod_cur(); if #L > 0 then reaper.SetExtState(VL_SEC, "mod_sel", L[math.floor(n * (#L - 1) + 0.5) + 1].id, false) end end,
    to_n = function(n) return n end, from_n = function(n) return n end,
    push = function() local e = CU.mod_cur(); if e then M.stop(e.id) end end,
    disp = function() local e, L, i = CU.mod_cur(); return e and string.format("%d/%d %s", i, #L, (e.name or ""):sub(1, 14)) or "aucune" end }
  P["0,1"] = CU.p10_cell("Profondeur", C_LFO, nil, { get = function(e) return CU.mod_num(e, str_key(e), 0) end,
    set = function(e, n) M.set(e, str_key(e), n) end,
    disp = function(e) return CU.mod_amp(e) or string.format("%.0f%%", CU.mod_num(e, str_key(e), 0) * 100) end })   -- 9 dec. : en unites du parametre
  P["0,2"] = CU.p10_cell("Vitesse", C_LFO, "lfo", {
    get = function(e) local v = CU.mod_num(e, "lfo.speed", 0.5)
      if sync(e) then for i, d in ipairs(DIVS) do if math.abs(M.beat_speed(d) - v) < 1e-6 then return (i - 1) / #DIVS * 1.0 end end return 0 end
      return ilg(v, 0.01, (M.HZ_MAX or 20)) end,
    set = function(e, n)
      if sync(e) then M.apply_speed(e, { sync = true, v = M.beat_speed(DIVS[math.min(#DIVS, math.floor(n * #DIVS) + 1)]) })
      else M.apply_speed(e, { sync = false, v = lg(n, 0.01, (M.HZ_MAX or 20)) }) end end,
    disp = function(e) local v = CU.mod_num(e, "lfo.speed", 0.5)
      if sync(e) then for _, d in ipairs(DIVS) do if math.abs(M.beat_speed(d) - v) < 1e-6 then return d end end return "sync" end
      return string.format("%.2g Hz", v) end })
  -- Forme : crans 0..5 = formes REAPER (sine square saw ramp tri random), cran 6 = SAMPLE & HOLD (marches, pose par Dripsody)
  P["0,3"] = CU.p10_cell("Forme", C_LFO, "lfo", { get = function(e) return (e.kind == "sh" and 6 or CU.mod_num(e, "lfo.shape", 0)) / 6 end,
    set = function(e, n)
      local k = math.floor(n * 6 + 0.5)
      if k >= 6 then M.to_sh(e)
      elseif e.kind == "sh" then M.to_lfo(e, k)
      else M.set(e, "lfo.shape", k) end
    end,
    disp = function(e) if e.kind == "sh" then return "S&H" end return M.SHAPES[math.floor(CU.mod_num(e, "lfo.shape", 0)) + 1] or "?" end })
  P["1,0"] = CU.p10_cell("Phase", C_LFO, "lfo", { get = function(e) return CU.mod_num(e, "lfo.phase", 0) end,
    set = function(e, n) M.set(e, "lfo.phase", n) end, disp = function(e) return string.format("%.0f%%", CU.mod_num(e, "lfo.phase", 0) * 100) end })
  P["1,1"] = CU.p10_cell("Direction", C_OTHER, nil, { get = function(e) return (CU.mod_num(e, dir_key(e), 0) + 1) / 2 end,
    set = function(e, n) M.set(e, dir_key(e), n < 1 / 3 and -1 or (n < 2 / 3 and 0 or 1)) end,
    disp = function(e) local d = CU.mod_num(e, dir_key(e), 0); return d < 0 and "moins" or (d > 0 and "plus" or "+/-") end })
  P["1,2"] = CU.p10_cell("Sync", C_LFO, "lfo", { get = function(e) return sync(e) and 1 or 0 end,
    set = function(e, n) local want = n > 0.5; if want ~= sync(e) then
      local v = CU.mod_num(e, "lfo.speed", 0.5)
      M.apply_speed(e, want and { sync = true, v = M.beat_speed("1/4") } or { sync = false, v = M.DEF.hz }) end end,
    push = function(e) local want = not sync(e); M.apply_speed(e, want and { sync = true, v = M.beat_speed("1/4") } or { sync = false, v = M.DEF.hz }) end,
    disp = function(e) return sync(e) and "tempo" or "libre" end })
  P["0,0"] = CU.p10_cell("Base", C_OTHER, nil, { get = function(e) return CU.mod_num(e, "mod.baseline", e.base or 0) end,   -- BASELINE : valeur du parametre autour de laquelle ca module
    set = function(e, n) e.base = n; M.set(e, "mod.baseline", n); local L = M.load(); for _, x in ipairs(L) do if x.id == e.id then x.base = n end end; M.save(L) end,
    disp = function(e) return string.format("%.0f%%", CU.mod_num(e, "mod.baseline", e.base or 0) * 100) end })
  P["2,0"] = CU.p10_cell("Attaque", C_SIDE, "side", { get = function(e) return ilg(CU.mod_num(e, "acs.attack", 10), 1, 500) end,
    set = function(e, n) M.set(e, "acs.attack", lg(n, 1, 500)) end, disp = function(e) return string.format("%.0f ms", CU.mod_num(e, "acs.attack", 10)) end })
  P["2,1"] = CU.p10_cell("Relache", C_SIDE, "side", { get = function(e) return ilg(CU.mod_num(e, "acs.release", 150), 1, 2000) end,
    set = function(e, n) M.set(e, "acs.release", lg(n, 1, 2000)) end, disp = function(e) return string.format("%.0f ms", CU.mod_num(e, "acs.release", 150)) end })
  P["2,2"] = CU.p10_cell("Seuil bas", C_SIDE, "side", { get = function(e) return (CU.mod_num(e, "acs.dblo", -40) + 60) / 60 end,
    set = function(e, n) M.set(e, "acs.dblo", n * 60 - 60) end, disp = function(e) return string.format("%.0f dB", CU.mod_num(e, "acs.dblo", -40)) end })
  P["2,3"] = CU.p10_cell("Seuil haut", C_SIDE, "side", { get = function(e) return (CU.mod_num(e, "acs.dbhi", -6) + 60) / 60 end,
    set = function(e, n) M.set(e, "acs.dbhi", n * 60 - 60) end, disp = function(e) return string.format("%.0f dB", CU.mod_num(e, "acs.dbhi", -6)) end })
  P["3,0"] = CU.p10_cell("Retour", C_OTHER, nil, { always = true, get = function() return 0 end, set = function() end,
    push = function() local prev = tonumber(reaper.GetExtState(VL_SEC, "mod_prev")) or 9
      if prev == 9 or prev == 12 then prev = (reaper.GetExtState(VL_SEC, "sel_kind") == "in") and 12 or 9 end
      reaper.SetExtState("NowUndo_VLcmd", "q", reaper.GetExtState("NowUndo_VLcmd", "q") .. string.format("twpage_%d\t%.3f\n", prev, reaper.time_precise()), false) end,
    disp = function() return "page d'avant" end })
  P["3,1"] = CU.p10_cell("Tout stop", C_OTHER, nil, { always = true, get = function() return 0 end, set = function() end,
    push = function() M.clear() end, disp = function() local _, L = CU.mod_cur(); return #L .. " active(s)" end })
  -- 9 dec. : dernier knob = le PARAMETRE MODULE : libelle = son nom, texte = sa valeur en direct (elle bouge avec la modulation),
  -- anneau et rotation = sa BASE (un anneau qui suivrait le LFO ferait sauter l'encodeur relatif)
  local base = P["0,0"]
  local pc
  pc = CU.p10_cell("Parametre", C_OTHER, nil, { get = function(e) return CU.mod_num(e, "mod.baseline", e.base or 0) end,
    set = function(e, n) base.set(nil, n) end,
    disp = function(e)
      local tr, fx = M.resolve(e)
      if not tr then pc.label = "Parametre"; return "introuvable" end
      local _, pn = reaper.TrackFX_GetParamName(tr, fx, e.p, "")
      pc.label = ((pn and pn ~= "") and pn or ("param " .. e.p)):sub(1, 14)
      CU.mod_pcol(pc, e, tr, fx)
      local _, fv = reaper.TrackFX_GetFormattedParamValue(tr, fx, e.p, "")
      if fv and fv ~= "" then return fv:sub(1, 12) end
      return string.format("%.0f%%", (M.value(e) or 0) * 100)
    end })
  -- 9 dec. : couleur du parametre (fenetre + vrai Twister) et plage de modulation dessinee sur l'anneau, meme echelle que lui
  local pget = pc.get
  pc.get = function(...)
    local e = CU.mod_cur()
    if e then local tr, fx = M.resolve(e); if tr then CU.mod_pcol(pc, e, tr, fx) end end
    return pget(...)
  end
  pc.band = function()
    local e = CU.mod_cur()
    if not e then return nil end
    local lo, hi = CU.mod_range(e)
    return lo, hi, M.value(e)
  end
  P["3,3"] = pc
  return P
end
CU.P10 = CU.p10_build()
P10_OK = function()                                     -- au plus une lecture du registre toutes les 0,3 s
  local t = reaper.time_precise()
  if t - (CU._p10t or -1) > 0.3 then CU._p10t = t; CU._p10n = CU.MOD and #CU.MOD.load() or 0 end
  return (CU._p10n or 0) > 0
end
function CU.mod_pcol(pc, e, tr, fx)
  local c = CU.mod_color(e, tr, fx)
  if pc.twc ~= c[4] then CU.recolor = true end           -- couleur du vrai Twister renvoyee
  pc.col, pc.twc = { c[1], c[2], c[3] }, c[4]
end
-- 9 dec. : knob n (0..15) de la page 10, pour les fonctions « Modulation » de la page Custom
function CU.mod_cell(n) if not n or not CU.P10 then return nil end return CU.P10[math.floor(n / 4) .. "," .. (n % 4)] end
-- 9 dec. : push « Modulation » (page Custom, MIDI Learn via nowundo_tw/tw_kcmd "M,<id>")
function CU.mod_btn(bid)
  if bid == "mod_page" then                            -- comme le rush « go tmod » en toggle : 2e appui = page d'avant
    reaper.SetExtState("NowUndo_VLcmd", "q", reaper.GetExtState("NowUndo_VLcmd", "q") .. string.format("twpage_10t\t%.3f\n", reaper.time_precise()), false)
  elseif bid == "mod_next" then                        -- modulation suivante (en boucle)
    local _, L, i = CU.mod_cur()
    if #L > 0 then reaper.SetExtState(VL_SEC, "mod_sel", L[(i % #L) + 1].id, false) end
  else
    local c = CU.mod_cell(CU_MODPOS[bid])
    if c and c.push then c.push() end
  end
end
function CU.page_cells(page) if page == 7 then return CU.cells() elseif page == 9 then return CU.P9 elseif page == 10 then return CU.P10 elseif page == 11 then return CU.p11_cells() elseif page == 12 then return CU.P12 end return CU.P8 end

--------------------------------------------------------------------------
-- 8 dec. : page 11 EDITION D'EFFET. Le Launchpad publie l'effet ouvert : nowundo_vl/fx_edit = "GUID piste|GUID effet|libelle".
-- Knob idx 0..15 = parametre (banque * 16 + idx) de l'effet, sans Wet / Bypass / Delta ajoutes par REAPER.
--------------------------------------------------------------------------
CU.FE = { sig = nil, tr = nil, guid = nil, fx = nil, label = "", bank = 0, params = {}, np = -1, init = {}, cells = {}, csig = "" }
function CU.fe_find(tr, guid, list)             -- adresse de l'effet (1er niveau ou dans un container), ou nil
  if not list then list = {}; for fx = 0, reaper.TrackFX_GetCount(tr) - 1 do list[#list + 1] = fx end end
  for _, fx in ipairs(list) do
    if reaper.TrackFX_GetFXGUID(tr, fx) == guid then return fx end
    local ok, cnt = reaper.TrackFX_GetNamedConfigParm(tr, fx, "container_count")
    if ok and tonumber(cnt) then
      local kids = {}
      for n = 0, tonumber(cnt) - 1 do
        local _, a = reaper.TrackFX_GetNamedConfigParm(tr, fx, "container_item." .. n)
        if tonumber(a) then kids[#kids + 1] = tonumber(a) end
      end
      local a = CU.fe_find(tr, guid, kids); if a then return a end
    end
  end
end
function CU.fe_target()                          -- piste, adresse de l'effet edite (nil si aucun)
  local F = CU.FE
  local raw = reaper.GetExtState(VL_SEC, "fx_edit") or ""
  if raw ~= F.sig then
    F.sig, F.tr, F.guid, F.fx, F.bank, F.params, F.np, F.init = raw, nil, nil, nil, 0, {}, -1, {}
    F.fkey, F.favs, F.learn, F.lt = nil, {}, false, nil
    local tg, fg, lbl = raw:match("^([^|]+)|([^|]+)|?(.*)$")
    F.label = lbl or ""
    if tg then
      for t = 0, reaper.CountTracks(0) - 1 do
        local tr = reaper.GetTrack(0, t)
        if reaper.GetTrackGUID(tr) == tg then F.tr = tr; break end
      end
      F.guid = fg
    end
  end
  local tr = F.tr
  if not (tr and F.guid and reaper.ValidatePtr2(0, tr, "MediaTrack*")) then return nil end
  if not (F.fx and reaper.TrackFX_GetFXGUID(tr, F.fx) == F.guid) then F.fx = CU.fe_find(tr, F.guid) end
  if not F.fx then return nil end
  local np = reaper.TrackFX_GetNumParams(tr, F.fx)
  if np ~= F.np then                             -- parametres utiles
    F.np, F.params = np, {}
    local skip = {}
    for _, id in ipairs({ ":wet", ":bypass", ":delta" }) do
      local pi = reaper.TrackFX_GetParamFromIdent and reaper.TrackFX_GetParamFromIdent(tr, F.fx, id)
      if pi and pi >= 0 then skip[pi] = true end
    end
    for pi = 0, np - 1 do if not skip[pi] then F.params[#F.params + 1] = pi end end
    F.skip = skip
    CU.fav_load(tr, F.fx)
    F.bank = (#F.favs > 0) and 0 or 1                 -- 9 dec. : onglet FAVORIS s'il y en a, sinon TOUS
    F.lastb = 1
  end
  return tr, F.fx
end
-- 9 dec. : FAVORIS de la page EDITION FX (instruments, FX SLOT, SEND). Memorises PAR PLUGIN (meme plugin = memes favoris
-- dans tous les projets) : ExtState NowUndo_FXFav/<plugin> = "12,45,3" (16 au plus, dans l'ordre des knobs).
-- Banque 0 = favoris (s'il y en a), puis les banques de 16 parametres. Mode APPRENDRE (etoile de la fenetre) : chaque
-- parametre bouge dans la fenetre du plugin prend le knob libre suivant ; push d'un favori = le retirer.
CU.FAV_EXT = "NowUndo_FXFav"
function CU.fav_key(tr, fx)
  local id
  for _, k in ipairs({ "fx_ident", "fx_name" }) do
    local ok, v = reaper.TrackFX_GetNamedConfigParm(tr, fx, k)
    if ok and type(v) == "string" and v ~= "" then id = v; break end
  end
  if not id then local _, nm = reaper.TrackFX_GetFXName(tr, fx, ""); id = nm or "" end
  id = id:gsub("^.*[/\\]", ""):gsub("[^%w%-%.%(%) ]", "_")   -- nom du fichier du plugin, sans chemin
  return id:sub(1, 120)
end
function CU.fav_load(tr, fx)
  local F = CU.FE
  F.fkey = CU.fav_key(tr, fx)
  F.favs = {}
  for v in (reaper.GetExtState(CU.FAV_EXT, F.fkey) or ""):gmatch("%d+") do
    local pi = tonumber(v)
    if pi < F.np and not F.skip[pi] and #F.favs < 16 then F.favs[#F.favs + 1] = pi end
  end
end
function CU.fav_save()
  local F = CU.FE
  if not F.fkey then return end
  reaper.SetExtState(CU.FAV_EXT, F.fkey, table.concat(F.favs, ","), true)
  F.csig = nil                                         -- knobs reconstruits (l'onglet reste le meme, meme vide)
  CU.recolor = true
end
function CU.fav_has(pi) for i, v in ipairs(CU.FE.favs) do if v == pi then return i end end end
function CU.fav_toggle(pi)
  local F = CU.FE
  local i = CU.fav_has(pi)
  if i then table.remove(F.favs, i)
  elseif #F.favs < 16 and not F.skip[pi] then F.favs[#F.favs + 1] = pi end
  CU.fav_save()
end
-- mode APPRENDRE : le dernier parametre touche dans REAPER (sur CET effet) devient le favori suivant
function CU.fav_tick()
  local F = CU.FE
  if not F.learn or not reaper.GetTouchedOrFocusedFX then return end
  local tr, fx = CU.fe_target()
  if not tr then F.learn = false return end
  local ok, ti, _, _, fxi, pi = reaper.GetTouchedOrFocusedFX(0)
  if not ok then return end
  local key = ti .. ":" .. fxi .. ":" .. pi
  if F.lt == nil then F.lt = key return end            -- ce qui etait touche avant le mode : ignore
  if key == F.lt then return end
  F.lt = key
  local t2 = (ti < 0) and reaper.GetMasterTrack(0) or reaper.GetTrack(0, ti)
  if t2 ~= tr or reaper.TrackFX_GetFXGUID(tr, fxi) ~= F.guid then return end
  if not CU.fav_has(pi) and #F.favs < 16 and not F.skip[pi] then
    F.favs[#F.favs + 1] = pi
    F.bank = 0
    CU.fav_save()
  end
end
-- 9 dec. : banque 0 = onglet FAVORIS (toujours la, meme vide) ; banques 1..n = onglet TOUS (16 parametres chacune)
function CU.fe_nbanks() return 1 + math.max(1, math.ceil(#CU.FE.params / 16)) end
function CU.fe_param(idx)
  local tr, fx = CU.fe_target()
  if not tr then return nil end
  local F, pi = CU.FE, nil
  if F.bank == 0 then pi = F.favs[idx + 1] else pi = F.params[(F.bank - 1) * 16 + idx + 1] end
  if pi then return tr, fx, pi end
end
function CU.fe_get(idx)
  local tr, fx, pi = CU.fe_param(idx)
  if not tr then return 0 end
  local v = reaper.TrackFX_GetParamNormalized(tr, fx, pi) or 0
  if CU.FE.init[pi] == nil then CU.FE.init[pi] = v end   -- valeur a l'ouverture (push = retour)
  return v
end
function CU.fe_set(idx, n)
  local tr, fx, pi = CU.fe_param(idx)
  if not tr then return end
  if CU.FE.init[pi] == nil then CU.FE.init[pi] = reaper.TrackFX_GetParamNormalized(tr, fx, pi) end
  reaper.TrackFX_SetParamNormalized(tr, fx, pi, clamp(n, 0, 1))
end
function CU.p11_cells()                          -- reconstruit seulement si l'effet / la banque / le nb de parametres changent
  local F = CU.FE
  local tr = CU.fe_target()
  local sig = tostring(F.sig) .. "#" .. F.bank .. "#" .. F.np .. "#" .. tostring(tr ~= nil) .. "#" .. table.concat(F.favs or {}, ",")
  if sig == F.csig then return F.cells end
  F.csig, F.cells = sig, {}
  if not tr then return F.cells end
  for idx = 0, 15 do
    local tr2, fx, pi = CU.fe_param(idx)
    if tr2 then
      local _, nm = reaper.TrackFX_GetParamName(tr2, fx, pi, "")
      nm = (nm and nm ~= "") and nm or ("P" .. (pi + 1))
      F.cells[math.floor(idx / 4) .. "," .. (idx % 4)] = {
        label = nm:sub(1, 10), col = (CU.fav_has(pi) and { 1, 0.80, 0.20 }) or PAGE_COL[11], twc = CU.fav_has(pi) and 62 or 72,   -- favori = or
        get = function() return CU.fe_get(idx) end,
        set = function(_, n) CU.fe_set(idx, n) end,
        fav_toggle = function() local t3, _, p3 = CU.fe_param(idx); if t3 then CU.fav_toggle(p3) end end,   -- clic droit
        to_n = function(n) return n end, from_n = function(n) return n end,
        push = function()
          local t3, f3, p3 = CU.fe_param(idx)
          if t3 and F.learn then CU.fav_toggle(p3) return end   -- 9 dec. : APPRENDRE : push = ajouter / retirer des favoris
          if t3 and F.init[p3] ~= nil then reaper.TrackFX_SetParamNormalized(t3, f3, p3, F.init[p3]) end
        end,
        disp = function()
          local t3, f3, p3 = CU.fe_param(idx)
          if not t3 then return "-" end
          local ok, txt = reaper.TrackFX_GetFormattedParamValue(t3, f3, p3, "")
          return (ok and txt and txt ~= "") and txt:sub(1, 10) or string.format("%.0f%%", CU.fe_get(idx) * 100)
        end,
      }
    end
  end
  return F.cells
end

local PAGES = {
  [2] = make_scalar_page_pitch_speed(),
  [3] = make_scalar_page_vol_fb(),
  [4] = make_slicer_page(),
  [5] = make_cloud_page(),
}


--------------------------------------------------------------------------
-- PAGE 6 : EFFETS (FX Router)
-- La source affichee est celle du FX Router (ExtState FXRouter/src).
-- Colonne = slot 1..4, ligne = parametre 1..4. Constantes identiques a celles de FX_Router.
--------------------------------------------------------------------------
local FX_LIB_FOLDER, FX_INPUT_FIRST_TRACK, FX_LOOPER_FIRST_TRACK = "MonRig", 2, 11
local FX_NB_SOURCES, FX_NB_SLOTS, FX_NB_PARAMS = 8, 4, 4
local FX_EXT, FXR_EXT = "NowUndo_FX", "FXRouter"

local function fx_norm(str)
  str = (str or ""):lower():gsub("\\", "/")
  str = str:gsub("^js:%s*", ""):gsub("%.jsfx$", "")
  return str
end

-- Bibliotheque (meme scan / meme tri que le FX Router => memes index)
local fx_lib, fx_lib_t = {}, -100
local function fx_scan(rel)
  local base = reaper.GetResourcePath() .. "/Effects/"
  reaper.EnumerateFiles(base .. rel, -1)
  reaper.EnumerateSubdirectories(base .. rel, -1)
  local i = 0
  while true do
    local f = reaper.EnumerateFiles(base .. rel, i)
    if not f then break end
    local ext = f:match("%.([^%.]+)$")
    if not ext or ext:lower() == "jsfx" then
      local desc
      local fh = io.open(base .. rel .. "/" .. f, "r")
      if fh then
        local n = 0
        for line in fh:lines() do
          n = n + 1
          local d = line:match("^desc:%s*(.-)%s*$")
          if d then desc = d break end
          if n > 40 then break end
        end
        fh:close()
      end
      local ident = (rel .. "/" .. f):gsub("%.jsfx$", "")
      fx_lib[#fx_lib + 1] = { ident = ident, name = desc or f }
    end
    i = i + 1
  end
  local j = 0
  while true do
    local d = reaper.EnumerateSubdirectories(base .. rel, j)
    if not d then break end
    fx_scan(rel .. "/" .. d)
    j = j + 1
  end
end
local function fx_rescan()
  fx_lib = {}
  fx_scan(FX_LIB_FOLDER)
  fx_scan("Dripsody/NowUndo/Effects")             -- effets du paquet ReaPack (NU_Filter, NU_BBD_Delay...)
  table.sort(fx_lib, function(a, b) return a.name:lower() < b.name:lower() end)
  fx_lib_t = reaper.time_precise()
end

local function fx_clean_name(n)
  n = n:gsub("^[%w]+i?: ", "")
  n = n:gsub("%s*%b()%s*$", "")
  n = n:gsub("%s*%b[]%s*$", "")
  return n
end

local function fx_get_containers(tr, is_looper)
  local list = {}
  local fx_count = reaper.TrackFX_GetCount(tr)
  -- 1er dec. : ENTREES = 1er container reserve aux instruments (VST + tap) : pas un slot d'effet. Reconnu s'il contient un
  -- instrument (type / nom en ...i : VSTi, VST3i, CLAPi...) ou le tap ; sinon, avec 5 containers ou plus, le 1er est reserve.
  local function instr(fx, d)
    local ok, t = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_type")
    if ok and type(t) == "string" and t:match("i$") then return true end
    local _, nm = reaper.TrackFX_GetFXName(tr, fx, ""); nm = (nm or ""):lower()
    if nm:match("^[%w]+i: ") or nm:find("midi tap", 1, true) or nm:find("nu_miditap", 1, true) then return true end
    local ok2, on = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_name")   -- 1er dec. : VST / tap renommes
    if ok2 and type(on) == "string" and on:lower():match("^[%w]+i: ") then return true end
    local ok3, id = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_ident")
    if ok3 and type(id) == "string" and id:lower():find("nu_miditap", 1, true) then return true end
    local rv, c = reaper.TrackFX_GetNamedConfigParm(tr, fx, "container_count")
    if d < 2 and rv and c ~= nil and c ~= "" then
      for n = 0, (tonumber(c) or 0) - 1 do
        local _, a = reaper.TrackFX_GetNamedConfigParm(tr, fx, "container_item." .. n)
        if tonumber(a) and instr(tonumber(a), d + 1) then return true end
      end
    end
    return false
  end
  local found = false
  for i = (is_looper and 1 or 0), fx_count - 1 do
    local rv, cnt = reaper.TrackFX_GetNamedConfigParm(tr, i, "container_count")
    if rv and cnt ~= nil then
      if not is_looper and instr(i, 0) then found = true else list[#list + 1] = i end
    end
  end
  if not is_looper and not found and #list >= 5 then table.remove(list, 1) end
  while #list > FX_NB_SLOTS do table.remove(list) end
  return list
end

local function fx_get_children(tr, cidx)
  local children = {}
  local _, cnt = reaper.TrackFX_GetNamedConfigParm(tr, cidx, "container_count")
  cnt = tonumber(cnt) or 0
  for n = 0, cnt - 1 do
    local _, str = reaper.TrackFX_GetNamedConfigParm(tr, cidx, "container_item." .. n)
    local fx = tonumber(str)
    if fx then
      local _, name = reaper.TrackFX_GetFXName(tr, fx, "")
      local _, ident = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_ident")
      children[#children + 1] = { fx = fx, name = fx_clean_name(name), ident = ident }
    end
  end
  return children
end

local function fx_child_addr(tr, cidx, n)
  return 0x2000000 + (n + 1) * (reaper.TrackFX_GetCount(tr) + 1) + (cidx + 1)
end

-- Source courante du FX Router
local function fx_source(force)   -- force : source imposee (1..8 entrees, 9..16 loopers), sinon celle du FX Router
  local cur = force or math.floor(tonumber(reaper.GetExtState(FXR_EXT, "src")) or 1)
  if cur < 1 or cur > 2 * FX_NB_SOURCES then cur = 1 end
  if cur > FX_NB_SOURCES then
    return cur, FX_LOOPER_FIRST_TRACK - 1 + (cur - FX_NB_SOURCES - 1), true, "Looper " .. (cur - FX_NB_SOURCES)
  end
  return cur, FX_INPUT_FIRST_TRACK - 1 + (cur - 1), false, "Entree " .. cur
end

local function fx_slot_sel()
  local n = math.floor(tonumber(reaper.GetExtState(VL_SEC, "fx_slot")) or 1)
  return math.max(1, math.min(FX_NB_SLOTS, n))
end

-- Structure (containers / effets) en cache 150 ms : le feedback lit 16 knobs toutes les 30 ms
local fx_cache, fx_cache_t = nil, -1
local function fx_struct(force)
  local t = reaper.time_precise()
  local cur, track0, is_looper, label = fx_source(force)
  if fx_cache and fx_cache.src == cur and (t - fx_cache_t) < 0.15 then return fx_cache end
  local st = { src = cur, label = label, is_looper = is_looper, slots = {} }
  local tr = reaper.GetTrack(0, track0)
  st.tr = tr
  if tr then
    local containers = fx_get_containers(tr, is_looper)
    for s = 1, FX_NB_SLOTS do
      local cidx = containers[s]
      local slot = { cidx = cidx }
      if cidx then
        slot.child = fx_get_children(tr, cidx)[1]
        slot.inactive = not reaper.TrackFX_GetEnabled(tr, cidx)
          or (slot.child ~= nil and not reaper.TrackFX_GetEnabled(tr, slot.child.fx))
      end
      st.slots[s] = slot
    end
  end
  fx_cache, fx_cache_t = st, t
  return st
end

local function fx_child_of(s)
  local st = fx_struct()
  local slot = st.slots[s]
  if st.tr and slot and slot.child then return st.tr, slot.child end
end

local function fx_set_param(s, p, v)
  local tr, ch = fx_child_of(s)
  if not tr then return end
  if p >= reaper.TrackFX_GetNumParams(tr, ch.fx) then return end
  reaper.TrackFX_SetParamNormalized(tr, ch.fx, p, clamp(v, 0, 1))
end

local function fx_get_param_norm(s, p)
  local tr, ch = fx_child_of(s)
  if not tr or p >= reaper.TrackFX_GetNumParams(tr, ch.fx) then return nil end
  return reaper.TrackFX_GetParamNormalized(tr, ch.fx, p)
end

-- Valeurs par defaut : lues dans le source du JSFX (sliderN:defaut<min,max,pas>Nom).
-- Les sliders caches (nom precede de "-") ne sont pas des parametres. Pas de defaut trouve => rien ne bouge.
local fx_defaults = {}
local function fx_parse_defaults(ident)
  local key = fx_norm(ident)
  if fx_defaults[key] then return fx_defaults[key] end
  local d = { by_index = {}, by_name = {} }
  fx_defaults[key] = d
  local rel = (ident or ""):gsub("\\", "/"):gsub("^[Jj][Ss]:%s*", ""):gsub("%.jsfx$", "")   -- casse conservee (fichiers sensibles a la casse)
  for _, e in ipairs(fx_lib) do
    if fx_norm(e.ident) == key then rel = e.ident break end
  end
  local base = reaper.GetResourcePath() .. "/Effects/" .. rel
  local fh = io.open(base .. ".jsfx", "r") or io.open(base, "r")
  if not fh then return d end
  local n = 0
  for line in fh:lines() do
    if line:match("^@") then break end                      -- fin de l'en-tete : plus de sliders apres
    local num, body = line:match("^slider(%d+):(.*)$")
    if num then
      if line:find("^slider%d+:%s*/") then goto continue end    -- selecteur de fichier
      body = body:gsub("^[%w_%.]+=", "")
      local def, rng, name = body:match("^%s*([%-%+]?[%d%.]+[eE]?[%-%+]?%d*)%s*<([^>]*)>%s*(.-)%s*$")
      if def and name and name:sub(1, 1) ~= "-" then
        n = n + 1
        local v = tonumber(def)
        if v then
          d.by_index[n] = v
          d.by_name[name:lower()] = v
        end
      elseif def == nil and body:find("<") and not body:match(">%s*%-") then
        n = n + 1       -- slider non decodable mais visible : garde l'index aligne
      end
    end
    ::continue::
  end
  fh:close()
  return d
end

local function fx_reset_param(s, p)
  local tr, ch = fx_child_of(s)
  if not tr or p >= reaper.TrackFX_GetNumParams(tr, ch.fx) then return end
  local d = fx_parse_defaults(ch.ident)
  local _, pname = reaper.TrackFX_GetParamName(tr, ch.fx, p)
  local v = d.by_name[(pname or ""):lower()] or d.by_index[p + 1]
  if v ~= nil then reaper.TrackFX_SetParam(tr, ch.fx, p, v) end
end


--------------------------------------------------------------------------
-- 12 dec. (96) : page 12 « ENTREE » = reglages de l'ENTREE selectionnee (s'ouvre a la selection d'une entree, comme la page 9 pour un looper).
--   1 : Gain (push = 0 dB) | Pan (push = centre) | (vide) | Dry/Wet global des 4 effets (push = 0)
--   2 : les 4 effets : knob = dry/wet individuel (container :wet), push = effet on / off
--   3 : Mute (push) | MIDI / Audio (push) | (vide) | Instrument (push = l'ouvre)
--   4 : 4 reglages « touches » dans l'instrument (les 4 derniers touches ; memorises par entree avec le projet)
-- Gain / pan / dry-wet : ecrits directement sur la piste ; mute / mode / on-off / instrument : commandes du Launchpad (file NowUndo_VLcmd).
--------------------------------------------------------------------------
function CU.in_sel() return math.max(1, math.min(FX_NB_SOURCES, math.floor(tonumber(reaper.GetExtState(VL_SEC, "tw_focus"):match("^i(%d)$")) or tonumber(reaper.GetExtState(VL_SEC, "sel_in")) or 1))) end   -- FOCUS : l'entree figee
function CU.in_track(k) return reaper.GetTrack(0, FX_INPUT_FIRST_TRACK - 1 + (k or CU.in_sel()) - 1) end
function CU.in_cmd(name)
  local q = reaper.GetExtState("NowUndo_VLcmd", "q")
  reaper.SetExtState("NowUndo_VLcmd", "q", q .. string.format("%s\t%.3f\n", name, reaper.time_precise()), false)
end
function CU.in_wet(slot)                       -- (piste, fx du container, index du parametre :wet) ou nil
  local k = CU.in_sel()
  local st = fx_struct(k)
  local sl = st.tr and st.slots[slot]
  if not (sl and sl.cidx) then return nil end
  local pi = reaper.TrackFX_GetParamFromIdent and reaper.TrackFX_GetParamFromIdent(st.tr, sl.cidx, ":wet") or -1
  if not pi or pi < 0 then return nil end
  return st.tr, sl.cidx, pi, sl
end
function CU.in_gain_get() local tr = CU.in_track(); local v = tr and reaper.GetMediaTrackInfo_Value(tr, "D_VOL") or 1
  if v <= 0.00001 then return 0 end return clamp((20 * math.log(v, 10) + 60) / 72, 0, 1) end
function CU.in_gain_set(n) local tr = CU.in_track(); if not tr then return end
  reaper.SetMediaTrackInfo_Value(tr, "D_VOL", n <= 0.001 and 0 or 10 ^ ((n * 72 - 60) / 20)) end
function CU.p12_cell(label, fam, get, set, push, disp)
  return { label = label, col = { fam[1], fam[2], fam[3] }, twc = fam[4], get = get, set = set or function() end,
           to_n = function(n) return n end, from_n = function(n) return n end, push = push or function() end, disp = disp }
end
CU.P12K = {}                                   -- reglages touches : [entree] = { {fx, param}, ... } (4 max, le plus ancien sort)
function CU.p12_load(k)
  if CU.P12K[k] then return CU.P12K[k] end
  local L = {}
  local ok, v = reaper.GetProjExtState(0, "NowUndo_TwIn", "p" .. k)
  if ok and ok > 0 and v then for a, b in v:gmatch("(%d+):(%d+)") do L[#L + 1] = { tonumber(a), tonumber(b) } end end
  CU.P12K[k] = L
  return L
end
function CU.p12_touch_tick()                   -- appele quand la page est affichee : un reglage touche dans l'instrument entre dans les 4
  if not reaper.GetLastTouchedFX then return end
  local ok, trn, fxn, prm = reaper.GetLastTouchedFX()
  if not ok then return end
  local k = CU.in_sel()
  if trn ~= FX_INPUT_FIRST_TRACK + k - 1 then return end
  local key = trn .. ":" .. fxn .. ":" .. prm
  if key == CU.p12_lastkey then return end
  CU.p12_lastkey = key
  local st = fx_struct(k)
  for _, sl in ipairs(st.slots) do                 -- pas les effets des 4 slots (seulement l'instrument)
    if sl.cidx == fxn or (sl.child and sl.child.fx == fxn) then return end
  end
  local L = CU.p12_load(k)
  for _, e in ipairs(L) do if e[1] == fxn and e[2] == prm then return end end
  L[#L + 1] = { fxn, prm }
  while #L > 4 do table.remove(L, 1) end
  local t = {}; for _, e in ipairs(L) do t[#t + 1] = e[1] .. ":" .. e[2] end
  reaper.SetProjExtState(0, "NowUndo_TwIn", "p" .. k, table.concat(t, ";"))
  CU.p12_sig = nil
end
function CU.p12_build()
  local P = {}
  local YEL, CYA, BLU, GRN = { 0.95, 0.80, 0.20, 63 }, { 0.20, 0.80, 0.90, 22 }, { 0.30, 0.55, 0.95, 126 }, { 0.20, 0.75, 0.40, 50 }
  P["0,0"] = CU.p12_cell("Gain", YEL, CU.in_gain_get, function(_, n) CU.in_gain_set(n) end, function() CU.in_gain_set((60) / 72) end,
    function() local tr = CU.in_track(); local v = tr and reaper.GetMediaTrackInfo_Value(tr, "D_VOL") or 1
      return v <= 0.00001 and "-inf" or string.format("%+.1f dB", 20 * math.log(v, 10)) end)
  P["0,1"] = CU.p12_cell("Pan", YEL,
    function() local tr = CU.in_track(); return tr and (reaper.GetMediaTrackInfo_Value(tr, "D_PAN") + 1) / 2 or 0.5 end,
    function(_, n) local tr = CU.in_track(); if not tr then return end
      local v = n * 2 - 1; if math.abs(v) < 0.03 then v = 0 end
      reaper.SetMediaTrackInfo_Value(tr, "D_PAN", v) end,
    function() local tr = CU.in_track(); if tr then reaper.SetMediaTrackInfo_Value(tr, "D_PAN", 0) end end,
    function() local tr = CU.in_track(); local v = tr and reaper.GetMediaTrackInfo_Value(tr, "D_PAN") or 0
      if math.abs(v) < 0.005 then return "C" end return string.format("%s%d", v < 0 and "L" or "R", math.floor(math.abs(v) * 100 + 0.5)) end)
  P["0,3"] = CU.p12_cell("Dry/Wet", CYA,
    function() local sum, n = 0, 0; for sl = 1, FX_NB_SLOTS do local tr, fx, pi = CU.in_wet(sl)
      if tr then sum = sum + (reaper.TrackFX_GetParam(tr, fx, pi)); n = n + 1 end end return n > 0 and sum / n or 0 end,
    function(_, n) for sl = 1, FX_NB_SLOTS do local tr, fx, pi = CU.in_wet(sl); if tr then reaper.TrackFX_SetParam(tr, fx, pi, clamp(n, 0, 1)) end end end,
    function() for sl = 1, FX_NB_SLOTS do local tr, fx, pi = CU.in_wet(sl); if tr then reaper.TrackFX_SetParam(tr, fx, pi, 0) end end end,
    function() local sum, n = 0, 0; for sl = 1, FX_NB_SLOTS do local tr, fx, pi = CU.in_wet(sl)
      if tr then sum = sum + (reaper.TrackFX_GetParam(tr, fx, pi)); n = n + 1 end end return string.format("%.0f%%", (n > 0 and sum / n or 0) * 100) end)
  for sl = 1, FX_NB_SLOTS do
    P["1," .. (sl - 1)] = CU.p12_cell("FX " .. sl, CYA,
      function() local tr, fx, pi = CU.in_wet(sl); return tr and clamp(reaper.TrackFX_GetParam(tr, fx, pi), 0, 1) or 0 end,
      function(_, n) local tr, fx, pi = CU.in_wet(sl); if tr then reaper.TrackFX_SetParam(tr, fx, pi, clamp(n, 0, 1)) end end,
      function()
        local k = CU.in_sel()
        local hb = tonumber(reaper.GetExtState("nowundo_vl", "heartbeat")) or 0
        if reaper.time_precise() - hb < 2 then CU.in_cmd(string.format("fxin_%d_%d_tog", k, sl))
        else local tr, fx, pi, slot = CU.in_wet(sl); if tr then reaper.TrackFX_SetEnabled(tr, slot.cidx, not reaper.TrackFX_GetEnabled(tr, slot.cidx)) end end
      end,
      function() local tr, fx, pi, slot = CU.in_wet(sl); if not tr then return "-" end
        return (slot.inactive and "off " or "") .. string.format("%.0f%%", reaper.TrackFX_GetParam(tr, fx, pi) * 100) end)
  end
  P["2,0"] = CU.p12_cell("Mute", BLU,
    function() local tr = CU.in_track(); return (tr and reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND") == 0) and 1 or 0 end, nil,
    function() CU.in_cmd(string.format("inmute_%d_tog", CU.in_sel())) end,
    function() local tr = CU.in_track(); return (tr and reaper.GetMediaTrackInfo_Value(tr, "B_MAINSEND") == 0) and "MUTE" or "actif" end)
  P["2,1"] = CU.p12_cell("MIDI/Audio", BLU,
    function() return (reaper.gmem_read(129900 + CU.in_sel()) or 0) > 0.5 and 1 or 0 end, nil,
    function() CU.in_cmd(string.format("inmode_%d_tog", CU.in_sel())) end,
    function() return (reaper.gmem_read(129900 + CU.in_sel()) or 0) > 0.5 and "MIDI" or "AUDIO" end)
  P["2,3"] = CU.p12_cell("Instrument", GRN, function() return 0 end, nil,
    function() CU.in_cmd(string.format("inst_%d", CU.in_sel())) end, function() return "ouvrir" end)
  for i = 1, 4 do
    local function ent() return CU.p12_load(CU.in_sel())[i] end
    local function prm() local e = ent(); local tr = CU.in_track(); if e and tr and e[2] < reaper.TrackFX_GetNumParams(tr, e[1]) then return tr, e[1], e[2] end end
    P["3," .. (i - 1)] = CU.p12_cell("(touche un reglage)", GRN,
      function() local tr, fx, pi = prm(); return tr and clamp(reaper.TrackFX_GetParamNormalized(tr, fx, pi) or 0, 0, 1) or 0 end,
      function(_, n) local tr, fx, pi = prm(); if tr then reaper.TrackFX_SetParamNormalized(tr, fx, pi, clamp(n, 0, 1)) end end,
      nil,
      function() local tr, fx, pi = prm(); if not tr then return "-" end
        local ok, txt = reaper.TrackFX_GetFormattedParamValue(tr, fx, pi, "")
        local _, nm = reaper.TrackFX_GetParamName(tr, fx, pi, "")
        P["3," .. (i - 1)].label = (nm or ""):sub(1, 10)
        return (ok and txt and txt ~= "") and txt:sub(1, 10) or string.format("%.0f%%", (reaper.TrackFX_GetParamNormalized(tr, fx, pi) or 0) * 100) end)
  end
  return P
end
CU.P12 = CU.p12_build()

-- Cellules de la page (specs STABLES : le drag compare drag.spec == spec)
local fx_specs = {}
local function fx_cells()
  local st = fx_struct()
  local cells = {}
  if not st.tr then return cells end
  for s = 1, FX_NB_SLOTS do
    local ch = st.slots[s] and st.slots[s].child
    if ch then
      local np = math.min(FX_NB_PARAMS, reaper.TrackFX_GetNumParams(st.tr, ch.fx))
      for p = 0, np - 1 do
        local key = p .. "," .. (s - 1)
        local spec = fx_specs[key]
        if not spec then
          local sl, pa = s, p
          spec = {
            get = function() return fx_get_param_norm(sl, pa) or 0 end,
            set = function(_, v) fx_set_param(sl, pa, v) end,
            to_n = function(v) return v end,
            from_n = function(n) return n end,
            push = function() fx_reset_param(sl, pa) end,
          }
          fx_specs[key] = spec
        end
        local _, pname = reaper.TrackFX_GetParamName(st.tr, ch.fx, p)
        spec.label = (pname or ""):sub(1, 9)
        cells[key] = spec
      end
    end
  end
  return cells
end

-- Chargement d'un effet dans un slot (meme logique que le FX Router ; memes memoires de reglages)
local function fx_pkey(s, ident)
  return "P_EXT:FXR_" .. s .. "_" .. (fx_norm(ident):gsub("[^%w]", "_"))
end
local function fx_save_params(tr, fx, s, ident)
  if not ident or ident == "" then return end
  local t = {}
  for p = 0, reaper.TrackFX_GetNumParams(tr, fx) - 1 do
    t[#t + 1] = string.format("%.6f", reaper.TrackFX_GetParamNormalized(tr, fx, p))
  end
  reaper.GetSetMediaTrackInfo_String(tr, fx_pkey(s, ident), table.concat(t, ","), true)
end
local function fx_load_params(tr, fx, s, ident)
  local ok, str = reaper.GetSetMediaTrackInfo_String(tr, fx_pkey(s, ident), "", false)
  if not ok or str == "" then return end
  local p = 0
  for v in str:gmatch("[^,]+") do
    local n = tonumber(v)
    if n then reaper.TrackFX_SetParamNormalized(tr, fx, p, n) end
    p = p + 1
  end
end

local function fx_load(s, entry)      -- entry == nil : slot vide
  local st = fx_struct()
  local tr, slot = st.tr, st.slots[s]
  if not tr or not slot or not slot.cidx then return end
  local cidx = slot.cidx
  local children = fx_get_children(tr, cidx)
  reaper.Undo_BeginBlock()
  reaper.PreventUIRefresh(1)
  for j = #children, 1, -1 do
    fx_save_params(tr, children[j].fx, s, children[j].ident)
    reaper.TrackFX_Delete(tr, children[j].fx)
  end
  if entry then
    local name = "JS:" .. entry.ident
    local addr = fx_child_addr(tr, cidx, 0)
    local idx = reaper.TrackFX_AddByName(tr, name, false, -1000 - addr)
    if idx < 0 then
      local top = reaper.TrackFX_AddByName(tr, name, false, -1)
      if top >= 0 then
        local dest = 0x2000000 + 1 * (reaper.TrackFX_GetCount(tr) + 1) + (cidx + 1)
        reaper.TrackFX_CopyToTrack(tr, top, tr, dest, true)
      else
        reaper.ShowConsoleMsg("Twister FX : impossible de charger " .. name .. "\n")
      end
    end
    local new = fx_get_children(tr, cidx)
    if new[1] then
      fx_load_params(tr, new[1].fx, s, entry.ident)
      reaper.TrackFX_SetEnabled(tr, new[1].fx, true)
    end
    reaper.TrackFX_SetEnabled(tr, cidx, true)
  end
  reaper.PreventUIRefresh(-1)
  reaper.Undo_EndBlock("Twister : changement d'effet (slot " .. s .. ")", -1)
  fx_cache = nil
end

-- Selection d'effet : defilement dans la liste (0 = Aucun, 1..N = bibliotheque).
-- Le chargement n'a lieu qu'apres une courte pause : on peut faire defiler vite sans charger chaque effet.
local FX_APPLY_DELAY = 0.30
local fx_sel = { pending = nil, slot = 1, t = 0 }

local function fx_current_index(s)
  local _, ch = fx_child_of(s)
  if not ch then return 0 end
  local n = fx_norm(ch.ident)
  for i, e in ipairs(fx_lib) do
    if fx_norm(e.ident) == n then return i end
  end
  return 0
end

local function fx_ensure_lib()
  if #fx_lib == 0 or (reaper.time_precise() - fx_lib_t) > 10 then fx_rescan() end
end

local function fx_select_move(delta, absolute)
  fx_ensure_lib()
  local s = fx_slot_sel()
  local base
  if fx_sel.pending and fx_sel.slot == s then base = fx_sel.pending else base = fx_current_index(s) end
  local target
  if absolute then target = math.floor(delta * #fx_lib + 0.5) else target = base + delta end
  fx_sel.slot, fx_sel.pending, fx_sel.t = s, clamp(target, 0, #fx_lib), reaper.time_precise()
end

-- Page Custom 7 : knob "Effet du slot" (position dans la bibliotheque, nom affiche)
CU.fx_move = fx_select_move
function CU.fx_idx()
  fx_ensure_lib()
  local s = fx_slot_sel()
  return (fx_sel.pending and fx_sel.slot == s) and fx_sel.pending or fx_current_index(s)
end
function CU.fx_pos() return #fx_lib > 0 and CU.fx_idx() / #fx_lib or 0 end
function CU.fx_name()
  local i = CU.fx_idx()
  local e = i > 0 and fx_lib[i] or nil
  return e and tostring(e.name or ""):sub(1, 18) or "(aucun)"
end
local function fx_poll()
  -- commandes envoyees par le script Learn
  local st = reaper.GetExtState(FX_EXT, "step")
  if st ~= "" then
    reaper.SetExtState(FX_EXT, "step", "", false)
    local d = tonumber(st)
    if d and d ~= 0 then fx_select_move(math.floor(d), false) end
  end
  local ab = reaper.GetExtState(FX_EXT, "abs")
  if ab ~= "" then
    reaper.SetExtState(FX_EXT, "abs", "", false)
    local v = tonumber(ab)
    if v then fx_select_move(clamp(v, 0, 1), true) end
  end
  -- application differee
  if fx_sel.pending and (reaper.time_precise() - fx_sel.t) > FX_APPLY_DELAY then
    local idx, s = fx_sel.pending, fx_sel.slot
    fx_sel.pending = nil
    if idx ~= fx_current_index(s) then fx_load(s, idx > 0 and fx_lib[idx] or nil) end
  end
end

-- Lecture / ecriture d'un knob physique (idx 0..15) sur la page 6
local function fx_idx_to_slot_param(idx) return (idx % 4) + 1, math.floor(idx / 4) end

--------------------------------------------------------------------------
-- Dessin
--------------------------------------------------------------------------
local function draw_arc(cx, cy, r, a0, a1)
  local n = math.max(1, math.ceil(math.abs(a1 - a0) / 0.12))
  local step = (a1 - a0) / n
  local aa = a0
  for _ = 1, n do
    local bb = aa + step
    gfx.line(cx + math.cos(aa)*r, cy + math.sin(aa)*r, cx + math.cos(bb)*r, cy + math.sin(bb)*r)
    gfx.line(cx + math.cos(aa)*(r-1), cy + math.sin(aa)*(r-1), cx + math.cos(bb)*(r-1), cy + math.sin(bb)*(r-1))
    aa = bb
  end
end

local function draw_knob(cx, cy, r, val, label, col, s, grouped, dim, disp, band)
  local ua = dim and 0.35 or 1
  local led_r = r + 3
  local cr, cg, cb = col[1], col[2], col[3]
  gfx.set(0.15, 0.15, 0.18, ua)
  gfx.circle(cx, cy, led_r, 1)
  gfx.set(0.3, 0.3, 0.35, ua)
  gfx.circle(cx, cy, led_r, 0)
  for i = 0, 15 do
    local t = (i + 0.5) / 16
    local ang = 0.75 * math.pi + t * 1.5 * math.pi
    if t <= val then gfx.set(cr, cg, cb, ua) else gfx.set(0.35, 0.35, 0.4, ua) end
    gfx.circle(cx + math.cos(ang)*led_r, cy + math.sin(ang)*led_r, math.max(1, r*0.07), 1)
  end
  gfx.set(cr, cg, cb, 0.3 * ua)
  draw_arc(cx, cy, led_r + 2, 0.75*math.pi, 0.75*math.pi + 1.5*math.pi)
  if band then                                    -- 9 dec. : plage de modulation (lo..hi) + valeur en direct (point blanc)
    local a0, a1 = 0.75*math.pi + band[1]*1.5*math.pi, 0.75*math.pi + band[2]*1.5*math.pi
    gfx.set(cr, cg, cb, ua)
    for w = 2, 4 do draw_arc(cx, cy, led_r + w, a0, math.max(a1, a0 + 0.02)) end
    if band[3] then
      local al = 0.75*math.pi + band[3]*1.5*math.pi
      gfx.set(1, 1, 1, ua)
      gfx.circle(cx + math.cos(al)*(led_r + 3), cy + math.sin(al)*(led_r + 3), math.max(2, r*0.1), 1)
    end
  end
  gfx.set(0.08, 0.08, 0.1, ua)
  gfx.circle(cx, cy, math.max(3, r-2), 1)
  local ang = 0.75 * math.pi + val * 1.5 * math.pi
  gfx.set(cr, cg, cb, ua)
  gfx.line(cx + math.cos(ang)*(r*0.2), cy + math.sin(ang)*(r*0.2),
           cx + math.cos(ang)*(r-2), cy + math.sin(ang)*(r-2))
  if grouped then   -- 9 dec. : pastille a la couleur du groupe (grouped = numero du groupe 1..4), cerclee de blanc (bordeaux sur fond sombre)
    local gc = GROUP_RGB[grouped] or { 1, 1, 1 }
    local pr = math.max(2, r * 0.18)
    gfx.set(gc[1], gc[2], gc[3], 1)
    gfx.circle(cx + r * 0.7, cy - r * 0.7, pr, 1)
    gfx.set(1, 1, 1, 0.85)
    gfx.circle(cx + r * 0.7, cy - r * 0.7, pr + 1, 0)
  end
  gfx.setfont(1, "Arial", math.floor(9 * s))
  gfx.set(0.85, 0.85, 0.85, 0.9 * ua)
  local tw = gfx.measurestr(label or "")
  gfx.x = cx - tw * 0.5
  gfx.y = cy + r + 6 * s
  gfx.drawstr(label or "")
  local vs = disp or string.format("%.0f%%", val * 100)
  gfx.set(1, 1, 1, 0.85 * ua)
  tw = gfx.measurestr(vs)
  gfx.x = cx - tw * 0.5
  gfx.y = cy + r + 16 * s
  gfx.drawstr(vs)
end

--------------------------------------------------------------------------
-- Init / loop
--------------------------------------------------------------------------
local HB_EXT = "NowUndo_Twister"
local SCRIPT_VERSION = "3.27-rcont"   -- change a chaque version : la nouvelle instance remplace l'ancienne
INHD.ver = SCRIPT_VERSION
local ui_open = true

function init()
  reaper.gmem_attach(GMEM)
  local w = math.floor((COLS * 58 + 16) * SCALE)
  local h = math.floor((ROWS * 72 + 52) * SCALE)
  NDDOCK.init("Dripsody Twister  v" .. SCRIPT_VERSION, "NowUndo_Twister", w, h)
  gfx.clear = 0x0C0C0F
end


--------------------------------------------------------------------------
-- MIDI Learn (maps produites par nowundo_midi_learn.lua)
-- Uniquement tw:knob:0..15 et tw:btn:0..15 — page = fighter_page()
--------------------------------------------------------------------------
local LEARN_EXT = "NowUndo_MIDILearn"
local IGNORE_DEV_SUBSTR = { "lpminimk3", "launchpad", "lpmini" }
-- true : le retour de valeurs vers un controleur n'est envoye QUE si "Return" est coche sur sa ligne
-- (false = ancien comportement : toujours renvoyer aux knobs principaux)
local FB_REQUIRE_RET = true

-- Couleur des encodeurs du VRAI Twister = couleur de la page virtuelle active (sans changer de banque materielle).
-- Le Twister colore le segment RGB d'un encodeur quand il recoit un CC de meme numero sur le canal 2
-- (octet de statut 0xB1 => TW_COLOR_CH = 1). Valeurs 1..126 = echelle de teinte du Twister
-- (1 = bleu ... 126 = rose/rouge). 0 = rend la main a la couleur reglee dans Midi Fighter Utility.
-- Valeurs ESTIMEES : ajuste-les ici si une page ne tombe pas sur la bonne couleur.
local TW_COLORS = true
local TW_COLOR_CH = 1
local TW_PAGE_COLOR = { [1] = 50, [2] = 108, [3] = 84, [4] = 63, [5] = 126, [6] = 22 }  -- vert, rose, rouge, jaune, bleu, cyan
-- Page 6 : une teinte par colonne (enc = row*4 + col) — orange, violet, vert, corail
local TW_PAGE6_COL = { [0] = 92, [1] = 115, [2] = 48, [3] = 100 }
local midi_maps = {}       -- id -> { status, ch, d1, gate, ret, dev }
local sent_log = {}        -- anti-echo : derniers messages envoyes (st/ch/d1 -> {v, t})
local ECHO_WIN = 0.10
local function log_sent(st, ch, d1, v)
  sent_log[(st << 16) | (ch << 8) | d1] = { v = v, t = reaper.time_precise() }
end
local midi_out_res_t = -10

-- Port de sortie resolu par NOM (les index changent au rebranchement) ; jamais de choix automatique.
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
local midi_last_seq = 0
local midi_maps_sig = ""
local midi_maps_t = 0
local midi_out_idx = tonumber(reaper.GetExtState(LEARN_EXT, "midi_out")) or -1
local last_fighter_page = -1

local function midi_reload_maps(force)
  local t = reaper.time_precise()
  if not force and (t - midi_maps_t) < 0.5 then return end
  midi_maps_t = t
  local raw = reaper.GetExtState(LEARN_EXT, "maps") or ""
  local rawd = reaper.GetExtState(LEARN_EXT, "maps_dev") or ""
  local sig = raw .. "#" .. rawd
  if sig == midi_maps_sig and not force then return end
  midi_maps_sig = sig
  midi_maps = {}
  for line in raw:gmatch("[^\n]+") do
    local id, st, ch, d1, d2, ret, gate = line:match("^([^|]+)|(%d+)|(%d+)|(%d+)|(%-?%d+)|(%d+)|(%d+)$")
    if id and (id:match("^tw:knob:%d+$") or id:match("^tw:btn:%d+$")) then
      midi_maps[id] = {
        status = tonumber(st), ch = tonumber(ch), d1 = tonumber(d1),
        gate = gate == "1", ret = ret == "1", dev = "",
      }
    end
  end
  for line in rawd:gmatch("[^\n]+") do
    local id, dev = line:match("^([^|]+)|(.*)$")
    if id and midi_maps[id] then midi_maps[id].dev = dev end
  end
end

-- Applique un slot physique 0..15 selon la page Twister courante

local function midi_send(m, val)
  if not m or midi_out_idx < 0 then return end
  if not reaper.SendMIDIMessageToHardware then return end
  local v = math.max(0, math.min(127, math.floor(val + 0.5)))
  if m.status == 0xB0 then
    log_sent(0xB0, m.ch or 0, m.d1 or 0, v)
    pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0xB0 + (m.ch or 0), m.d1 or 0, v))
  elseif m.status == 0x90 or m.status == 0x80 then
    log_sent(0x90, m.ch or 0, m.d1 or 0, v)
    pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0x90 + (m.ch or 0), m.d1 or 0, v))
  end
end

-- Valeur normalisee 0..1 du knob physique idx pour la page donnee
local function read_knob_norm(page, idx, now_t)
  now_t = now_t or reaper.time_precise()
  if page == 1 then
    local looper = math.floor(idx / 2) + 1
    local is_out = (idx % 2) == 1
    if not looper_alive(looper, now_t) then return 0 end
    local len = read_fb(looper, 46)
    if len <= 0 then return 0 end
    local in_s = read_fb(looper, 44)
    local w_s = read_fb(looper, 45)
    if is_out then
      if tw_mode_io[looper] == 1 then return clamp(w_s / len, 0, 1) end
      return clamp((in_s + w_s) / len, 0, 1)
    end
    return clamp(in_s / len, 0, 1)
  elseif page == 2 then
    local looper = (idx % 8) + 1
    if not looper_alive(looper, now_t) then return 0 end
    if idx < 8 then
      local p = read_fb(looper, 4) -- check offset - pitch might be different
      -- gmem feedback: pitch at base+? use same as write_param id 4 path
      -- published at gmem_base offsets - pitch typically slider
      local b = gbase(looper, active_part(looper))
      local pitch = reaper.gmem_read(b + 4) or 0 -- may need correct offset
      return clamp((pitch + 24) / 48, 0, 1)
    else
      local b = gbase(looper, active_part(looper))
      local speed = reaper.gmem_read(b + 3) or 1
      return speed_to_n(speed)
    end
  elseif page == 3 then
    local looper = (idx % 8) + 1
    if not looper_alive(looper, now_t) then return 0 end
    local b = gbase(looper, active_part(looper))
    if idx < 8 then
      return clamp((reaper.gmem_read(b + 22) or 1) / 2, 0, 1)
    else
      return clamp((reaper.gmem_read(b + 19) or 1) / 2, 0, 1)
    end
  elseif page == 4 then
    -- page Slicer : meme definition que la fenetre (PAGES[4]) ; idx = ligne*4 + colonne
    local spec = PAGES[4][math.floor(idx / 4) .. "," .. (idx % 4)]
    if not spec then return 0 end
    local tg = page_targets()
    local i = tg[1]
    if not i or not looper_alive(i, now_t) then return 0 end
    return clamp(spec.to_n(spec.get()), 0, 1)
  elseif page == 5 then
    -- v3.3 : meme definition que la fenetre (PAGES[5]) ; idx = ligne*4 + colonne
    local spec = PAGES[5][math.floor(idx / 4) .. "," .. (idx % 4)]
    if not spec then return 0 end
    local tg = page_targets()
    local i = tg[1]
    if not i or not looper_alive(i, now_t) then return 0 end
    return clamp(spec.to_n(spec.get()), 0, 1)
  elseif page == 6 then
    local s, p = fx_idx_to_slot_param(idx)
    return clamp(fx_get_param_norm(s, p) or 0, 0, 1)
  elseif page == 7 or page == 8 or page == 9 or page == 10 or page == 11 or page == 12 then
    local spec = CU.page_cells(page)[math.floor(idx / 4) .. "," .. (idx % 4)]
    if not spec then return 0 end
    local li = spec.looper or sel_looper()
    if page < 10 and not looper_alive(li, now_t) then return 0 end
    return clamp(spec.to_n(spec.get(li)), 0, 1)
  end
  return 0
end


local midi_fb_status = ""
local midi_fb_count = 0
local midi_fb_last_t = 0
local midi_fb_last = {}
for i = 0, 15 do midi_fb_last[i] = -1 end
local midi_fb_sync_t = 0

local function midi_out_name()
  if midi_out_idx < 0 or not reaper.GetMIDIOutputName then return "(aucun)" end
  local ok, name = reaper.GetMIDIOutputName(midi_out_idx, "")
  return (ok and name) and name or ("out#" .. tostring(midi_out_idx))
end

local function resolve_midi_out()
  local t = reaper.time_precise()
  if t - midi_out_res_t < 1 then return midi_out_idx end
  midi_out_res_t = t
  midi_out_idx = out_by_name(reaper.GetExtState(LEARN_EXT, "midi_out_name"),
    tonumber(reaper.GetExtState(LEARN_EXT, "midi_out")) or -1)
  return midi_out_idx
end

local function pick_midi_out()
  if not reaper.GetNumMIDIOutputs then return end
  local n = reaper.GetNumMIDIOutputs() or 0
  local menu, idxs = {}, {}
  for i = 0, n - 1 do
    local ok, name = reaper.GetMIDIOutputName(i, "")
    if ok and name then
      menu[#menu + 1] = ((i == midi_out_idx) and "!" or "") .. name
      idxs[#idxs + 1] = i
    end
  end
  menu[#menu + 1] = ""
  menu[#menu + 1] = "Aucun"
  local pick = gfx.showmenu(table.concat(menu, "|"))
  if not pick or pick < 1 then return end
  if pick <= #idxs then
    midi_out_idx = idxs[pick]
    local okn, nm = reaper.GetMIDIOutputName(midi_out_idx, "")
    reaper.SetExtState(LEARN_EXT, "midi_out", tostring(midi_out_idx), true)
    reaper.SetExtState(LEARN_EXT, "midi_out_name", (okn and nm) or "", true)
  else
    midi_out_idx = -1
    reaper.SetExtState(LEARN_EXT, "midi_out", "-1", true)
    reaper.SetExtState(LEARN_EXT, "midi_out_name", "", true)
  end
  midi_out_res_t = -10
  midi_fb_status = "OUT: " .. midi_out_name()
  last_fighter_page = -1  -- force renvoi au prochain cycle
end

local function midi_feedback_page(page)
  midi_reload_maps(true)
  local nmaps = 0
  for id, m in pairs(midi_maps) do
    if id:find("tw:knob:", 1, true) and m.status and m.status > 0 and (m.ret or not FB_REQUIRE_RET) then nmaps = nmaps + 1 end
  end
  if resolve_midi_out() < 0 then
    midi_fb_status = "FB: pas de MIDI OUT (clic header)"
    return
  end
  if nmaps == 0 then
    midi_fb_status = FB_REQUIRE_RET and "FB: aucun knob avec Return coche" or "FB: aucun knob learn (tw:knob)"
    return
  end
  local now_t = reaper.time_precise()
  local sent = 0
  for idx = 0, 15 do
    local id = string.format("tw:knob:%d", idx)
    local m = midi_maps[id]
    if m and m.status and m.status > 0 and (m.ret or not FB_REQUIRE_RET) then
      local n = read_knob_norm(page, idx, now_t)
      midi_send(m, n * 127)
      sent = sent + 1
    end
  end
  midi_fb_count = sent
  midi_fb_last_t = now_t
  midi_fb_status = string.format("FB P%d: %d CC -> %s", page, sent, midi_out_name())
  for idx = 0, 15 do
    local id = string.format("tw:knob:%d", idx)
    if midi_maps[id] then
      midi_fb_last[idx] = math.floor(read_knob_norm(page, idx, now_t) * 127 + 0.5)
    end
  end
end

-- 9 dec. : Speed / Pitch d'un looper en LINK P/S (gmem +9) = encodeur MAGENTA (page 2 : chaque looper ; page 9 : looper selectionne)
CU.LINK_TWC = 115                                      -- couleur du vrai Twister (meme echelle que TW_PAGE_COLOR ; 100 = trop proche du rose 108 de la page 2)
CU.LINK_COL = { 1.00, 0.15, 1.00 }                     -- magenta dans la fenetre et sur le web
CU.LINK_ANIM = 13                                      -- vrai Twister, canal 3 : 9..16 = couleur qui PULSE (lent .. rapide) ; 0 = pas d'animation
CU.link_last = ""
local function tw_linked(li) return li and read_fb(li, 9) > 0.5 end
function CU.link_sig(page)
  if page == 2 then local t = {} for i = 1, 8 do t[i] = tw_linked(i) and "1" or "0" end return "2:" .. table.concat(t) end
  if page == 9 then return "9:" .. sel_looper() .. (tw_linked(sel_looper()) and "1" or "0") end
  return ""
end
function CU.link_twc(page, enc, sp)
  if page == 2 and sp and tw_linked(sp.looper) then return CU.LINK_TWC end
  if page == 9 and (enc == 4 or enc == 5) and tw_linked(sel_looper()) then return CU.LINK_TWC end   -- cases Speed (1,0) / Pitch (1,1)
  return nil
end

-- Colore les 16 encodeurs du Twister selon la page active (envoye au changement de page seulement)
-- Page 6 : une couleur par colonne (enc % 4)
local function twister_send_colors(page)
  if not TW_COLORS then return end
  if resolve_midi_out() < 0 or not reaper.SendMIDIMessageToHardware then return end
  -- v3.4 : luminosite RGB par encodeur (canal 3 du Twister : 17 = eteint ... 47 = plein)
  local function bright(enc, on)
    local v = on and 47 or 17
    log_sent(0xB0, 2, enc, 0)                          -- 9 dec. : arrete une pulsation d'avant (Link P/S)
    pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0xB2, enc, 0))
    log_sent(0xB0, 2, enc, v)
    pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0xB2, enc, v))
  end
  local function pulse(enc)                            -- 9 dec. : Link P/S = la couleur pulse (en plus du magenta)
    log_sent(0xB0, 2, enc, CU.LINK_ANIM)
    pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0xB2, enc, CU.LINK_ANIM))
  end
  if page == 7 or page == 8 or page == 9 or page == 10 or page == 11 or page == 12 then
    local cells = (page ~= 8) and CU.page_cells(page) or {}
    for enc = 0, 15 do
      local spec = cells[math.floor(enc / 4) .. "," .. (enc % 4)]
      local val = spec and spec.twc
      if val then val = CU.link_twc(page, enc) or val end
      if val then
        log_sent(0xB0, TW_COLOR_CH, enc, val)
        pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0xB0 + TW_COLOR_CH, enc, val))
      end
      bright(enc, val ~= nil and not (spec and spec.inactive and spec.inactive()))   -- page 8 / encodeur non assigne / knob inutile (9 dec.) : couleur eteinte
      if val and CU.link_twc(page, enc) then pulse(enc) end
    end
    return
  end
  for enc = 0, 15 do bright(enc, true) end            -- autres pages : couleur rallumee
  if page == 6 then
    for enc = 0, 15 do
      local val = TW_PAGE6_COL[enc % 4] or TW_PAGE_COLOR[6]
      log_sent(0xB0, TW_COLOR_CH, enc, val)
      pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0xB0 + TW_COLOR_CH, enc, val))
    end
  else
    local pv = TW_PAGE_COLOR[page]
    if not pv then return end
    local pc = PAGES[page] or {}
    for enc = 0, 15 do
      local sp = pc[math.floor(enc / 4) .. "," .. (enc % 4)]
      local val = CU.link_twc(page, enc, sp) or (sp and sp.twc) or pv   -- V3.27 : une case peut avoir sa couleur (Scaler rose, page Slicer)
      log_sent(0xB0, TW_COLOR_CH, enc, val)   -- anti-echo : ne pas le prendre pour un appui de push
      pcall(reaper.SendMIDIMessageToHardware, midi_out_idx, string.char(0xB0 + TW_COLOR_CH, enc, val))
      if CU.link_twc(page, enc, sp) then pulse(enc) end
    end
  end
end

-- Feedback continu quand gmem / UI virtuelle change
local function midi_feedback_sync(page, force)
  local t = reaper.time_precise()
  if not force and (t - midi_fb_sync_t) < 0.03 then return end
  midi_fb_sync_t = t
  if resolve_midi_out() < 0 then return end
  midi_reload_maps(false)
  local changed = 0
  for idx = 0, 15 do
    local id = string.format("tw:knob:%d", idx)
    local m = midi_maps[id]
    if m and m.status and m.status > 0 and (m.ret or not FB_REQUIRE_RET) then
      local n = read_knob_norm(page, idx, t)
      local v = math.max(0, math.min(127, math.floor(n * 127 + 0.5)))
      if force or midi_fb_last[idx] ~= v then
        midi_send(m, v)
        midi_fb_last[idx] = v
        changed = changed + 1
      end
    end
  end
  if changed > 0 then
    midi_fb_last_t = t
    midi_fb_status = string.format("FB live x%d | %s", changed, midi_out_name())
  end
end

-- GROUPES en MIDI : un geste sur le knob d'un looper groupe reporte le DELTA sur les pairs
-- (meme logique que le drag souris : pitch/vol/fdbk additif, speed en ratio, In/Out/Width proportionnels a la longueur).
-- Le snapshot des pairs est pris au debut du geste (sans ca, les bornes ecraseraient la proportionnalite).
local gsnap = nil
local GSNAP_TIMEOUT = 0.6
local function gesture(key, now_t, make)
  key = key .. (tw_inhib() and "#solo" or "")   -- 9 dec. : inhibe pose / levee PENDANT le geste = nouvel instantane (groupe suivi ou non)
  if gsnap and gsnap.key == key and (now_t - gsnap.t) < GSNAP_TIMEOUT then
    gsnap.t = now_t
    return gsnap
  end
  gsnap = make()
  gsnap.key, gsnap.t = key, now_t
  local np = 0; for _ in pairs(gsnap.peers or {}) do np = np + 1 end
  INHD.log("geste %s : inhibe LP=%q ML=%q -> %d pair(s) suivent", key,
    reaper.GetExtState(VL_SEC, "group_inhibit"), reaper.GetExtState(VL_SEC, "group_inhibit_ml"), np)
  return gsnap
end
local function scalar_snapshot(src, off, now_t)
  local peers = {}
  for _, pr in ipairs(group_peers(src)) do
    if looper_alive(pr, now_t) then peers[pr] = read_fb(pr, off) end
  end
  return { src0 = read_fb(src, off), peers = peers }
end

-- [SCN] Mode CAPTURE du script NowUndo_Scenario : tant que son heartbeat est vivant, les knobs / push du Twister
-- lui signalent la valeur (native) en plus d'agir normalement. In/Out sont signales meme si le looper est vide
-- (le scenario les stocke en fractions : aucune longueur de boucle necessaire).
local SCN = {}
function SCN.on()
  local hb = tonumber(reaper.GetExtState("NowUndo_Scn", "hb")) or 0
  return reaper.time_precise() - hb < 0.6
end
function SCN.emit(line, prefix)
  local q = reaper.GetExtState("NowUndo_Scn", "q")
  if prefix then                                   -- coalesce : on ne garde que la derniere valeur d'un meme knob
    local last = q:match("([^\n]*)\n$")
    if last and last:sub(1, #prefix) == prefix then q = q:sub(1, #q - #last - 1) end
  end
  reaper.SetExtState("NowUndo_Scn", "q", q .. line .. "\n", false)
end
-- page 5 Cloud (V3.27) : numero du knob (rangee * 4 + colonne) -> mot du scenario ; Size / Width / Diffuse / Dry-Wet : pas de mot
SCN.P5 = { [0] = "cpos", [1] = "cdens", [3] = "cchaos", [4] = "cspread", [5] = "clfoshape", [6] = "clfo", [7] = "clfodepth", [10] = "cpitch" }
SCN.P5R = { [0] = {0,100}, [1] = {0,1}, [3] = {0,1}, [4] = {0,1}, [5] = {0,3}, [6] = {0.1,4}, [7] = {0,100}, [10] = {0,100} }
function SCN.knob(idx, norm, page)
  if not SCN.on() then return end
  norm = clamp(norm, 0, 1)
  local key, looper, v
  if page == 1 then
    looper = math.floor(idx / 2) + 1; key = (idx % 2 == 0) and "in" or "out"; v = norm
  elseif page == 2 then
    looper = (idx % 8) + 1
    if idx < 8 then key = "pitch"; v = norm * 48 - 24 else key = "speed"; v = n_to_speed(norm) end
  elseif page == 3 then
    looper = (idx % 8) + 1; key = (idx < 8) and "vol" or "fb"; v = norm * 2
  elseif page == 5 and SCN.P5[idx] then
    key = SCN.P5[idx]; local r = SCN.P5R[idx]; v = r[1] + norm * (r[2] - r[1]); looper = sel_looper()
  end
  if key then
    SCN.emit(string.format("val\t%s\t%d\t%.6f", key, looper, v), string.format("val\t%s\t%d\t", key, looper))
  end
end
function SCN.btn(idx, page)
  if not SCN.on() then return end
  if page == 1 then
    if idx % 2 == 0 then SCN.emit(string.format("rst\tinout\t%d", math.floor(idx / 2) + 1)) end
  elseif page == 2 or page == 3 then
    local looper = (idx % 8) + 1
    local key = (page == 2) and ((idx < 8) and "pitch" or "speed") or ((idx < 8) and "vol" or "fb")
    SCN.emit(string.format("rst\t%s\t%d", key, looper))
  end
end

local function midi_apply_knob(idx, norm, page)
  page = page or fighter_page()
  norm = math.max(0, math.min(1, norm))
  local now_t = reaper.time_precise()
  if page == 1 then
    -- Mode Out (tw_mode_io==0) : In = cmd1 (Out fixe), Out = cmd2
    -- Mode Width (tw_mode_io==1) : In = cmd5 (Width fixe), Width = cmd3
    local looper = math.floor(idx / 2) + 1
    local is_out = (idx % 2) == 1
    if not looper_alive(looper, now_t) then return end
    local b = gbase(looper, active_part(looper))
    local len = NU_IO(b, 46)
    if len <= 0 then return end
    local in_s = LAUNCH.io(b, 44)
    local w_s = LAUNCH.io(b, 45)
    local is_width = (tw_mode_io[looper] == 1)
    -- snapshot du groupe pris AVANT toute ecriture (debut du geste)
    local g = gesture("p1:" .. idx, now_t, function()
      return { in0 = in_s, out0 = in_s + w_s, w0 = w_s, len0 = len, peers = snapshot_peers_io(looper) }
    end)
    local kind, d_norm
    if is_out then
      if is_width then
        local new_w = math.max(0, math.min(len - in_s, norm * len))
        LAUNCH.edit(b, 3, nil, new_w)
        kind, d_norm = "width", (new_w - g.w0) / g.len0
      else
        local out = math.max(in_s, math.min(len, norm * len))
        LAUNCH.edit(b, 2, nil, out)
        kind, d_norm = "out", (out - g.out0) / g.len0
      end
    else
      local new_in = math.max(0, math.min(len, norm * len))
      kind = "in"
      if is_width then
        -- garder width : cmd 5. Borne reelle : le Out ne peut pas depasser la fin (In <= len - width)
        new_in = math.min(new_in, math.max(0, len - w_s))
        LAUNCH.edit(b, 5, new_in, nil)
        kind = "shift"      -- les pairs suivent la position du Out reel (decalage de fenetre), pas celle du bouton
      else
        -- garder Out : cmd 1 (JSFX recalcule width)
        local out_pos = math.min(len, in_s + w_s)
        new_in = math.max(0, math.min(out_pos, new_in))
        LAUNCH.edit(b, 1, new_in, nil)
      end
      d_norm = (new_in - g.in0) / g.len0
    end
    if kind and g.peers then apply_peers_io(g.peers, kind, d_norm) end
  elseif page == 2 then
    local looper = (idx % 8) + 1
    if not looper_alive(looper, now_t) then return end
    local is_pitch = idx < 8
    local newv = is_pitch and (norm * 48 - 24) or n_to_speed(norm)
    local g = gesture("p2:" .. idx, now_t, function() return scalar_snapshot(looper, is_pitch and 4 or 3, now_t) end)
    write_param(looper, is_pitch and 4 or 3, newv)
    for peer, base in pairs(g.peers) do
      if is_pitch then
        write_param(peer, 4, clamp(base + (newv - g.src0), -48, 48))          -- delta en demi-tons
      elseif g.src0 > 0 then
        write_param(peer, 3, clamp(base * (newv / g.src0), 0.01, 100))        -- ratio de vitesse
      end
    end
  elseif page == 3 then
    local looper = (idx % 8) + 1
    if not looper_alive(looper, now_t) then return end
    local pid = (idx < 8) and 22 or 19
    local newv = norm * 2
    local g = gesture("p3:" .. idx, now_t, function() return scalar_snapshot(looper, pid, now_t) end)
    write_param(looper, pid, newv)
    for peer, base in pairs(g.peers) do
      write_param(peer, pid, clamp(base + (newv - g.src0), 0, 2))
    end
  elseif page == 4 then
    local spec = PAGES[4][math.floor(idx / 4) .. "," .. (idx % 4)]
    if not spec then return end
    if spec.inactive and spec.inactive() then return end  -- knob desactive (mode / source)
    spec.set(nil, spec.from_n(norm))
  elseif page == 5 then
    local spec = PAGES[5][math.floor(idx / 4) .. "," .. (idx % 4)]
    if not spec then return end
    spec.set(nil, spec.from_n(norm))
  elseif page == 6 then
    local s, p = fx_idx_to_slot_param(idx)
    fx_set_param(s, p, norm)
  elseif page == 7 or page == 9 or page == 10 or page == 11 or page == 12 then
    local spec = CU.page_cells(page)[math.floor(idx / 4) .. "," .. (idx % 4)]
    if spec then spec.set(nil, norm) end
  end                                                  -- page 8 : affichage seul
end

local function midi_apply_btn(idx, page)
  page = page or fighter_page()
  SCN.btn(idx, page)   -- [SCN]
  local now_t = reaper.time_precise()
  if page == 1 then
    local looper = math.floor(idx / 2) + 1
    local is_out = (idx % 2) == 1
    if not looper_alive(looper, now_t) then return end
    if is_out then
      -- Push Out : bascule mode In/Out <-> In/Width
      tw_mode_io[looper] = 1 - (tw_mode_io[looper] or 0)
    else
      -- Push In : reset In/Out (boucle pleine) sur le looper ET les membres de son groupe
      local b = gbase(looper, active_part(looper))
      local len = NU_IO(b, 46)
      if len > 0 then
        pending_reset[looper] = { gbase = b, len = len, step = 1 }
      end
      for _, peer in ipairs(group_peers(looper)) do
        if looper_alive(peer, now_t) then
          local plen = read_fb(peer, 46)
          if plen > 0 then
            pending_reset[peer] = { gbase = gbase(peer, active_part(peer)), len = plen, step = 1 }
          end
        end
      end
    end
  elseif page == 2 or page == 3 then
    local looper = (idx % 8) + 1
    if not looper_alive(looper, now_t) then return end
    local pid, def
    if page == 2 then
      if idx < 8 then pid, def = 4, 0 else pid, def = 3, 1 end
    else
      if idx < 8 then pid, def = 22, 1 else pid, def = 19, 1 end
    end
    write_param(looper, pid, def)
    for _, peer in ipairs(group_peers(looper)) do
      if looper_alive(peer, now_t) then write_param(peer, pid, def) end
    end
  elseif page == 4 or page == 5 then
    local spec = PAGES[page][math.floor(idx / 4) .. "," .. (idx % 4)]
    if spec and spec.inactive and spec.inactive() then return end
    if spec and spec.push then spec.push() end   -- v3.3 : push actif aussi sur la page Cloud
  elseif page == 6 then
    local s, p = fx_idx_to_slot_param(idx)
    fx_reset_param(s, p)
  elseif page == 7 or page == 9 or page == 10 or page == 11 or page == 12 then
    local spec = CU.page_cells(page)[math.floor(idx / 4) .. "," .. (idx % 4)]
    if spec and spec.push then spec.push() end
  end
end


--------------------------------------------------------------------------
-- LEARN AUX : controleurs supplementaires par page (maps "aux:P:knob:i")
-- Une page qui a des learns aux est pilotee EN PERMANENCE par ces messages
-- (meme si elle n'est pas la page active du Twister principal).
-- Le Twister principal reste actif dessus sauf si "exclusif" est coche.
--------------------------------------------------------------------------
local aux_maps, aux_by_page = {}, {}
local aux_out, aux_excl = {}, {}
local aux_sig, aux_t, aux_fb_t = "", 0, 0
local aux_fb_last = {}
local dev_cache = {}

-- SOFT TAKEOVER (knobs sans retour) : la valeur entrante est ignoree tant qu'elle n'a pas rejoint
-- (ou croise) la valeur actuelle du parametre. Se rearme si le parametre est modifie ailleurs.
local pk_set = {}
local pk_main, pk_aux = {}, {}
local pk_sl, pk_fp, pk_fsrc = nil, nil, nil
local PK_TOL = 0.02

local function pickup_ok(tbl, id, page, idx, norm)
  local now = reaper.time_precise()
  local st = tbl[id]
  if not st then st = { eng = false }; tbl[id] = st end
  local c = read_knob_norm(page, idx, now)
  if st.eng and st.t_set and (now - st.t_set) > 0.3 and math.abs(c - (st.last or c)) > 0.03 then
    st.eng = false; st.prev = nil          -- valeur changee par un autre controleur / la page / l'UI
  end
  if not st.eng then
    local d = norm - c
    if math.abs(d) <= PK_TOL or (st.prev and st.prev * d < 0) then
      st.eng = true
    end
    st.prev = d
    if not st.eng then return false end
  end
  st.last, st.t_set = norm, now
  return true
end

local function knob_in(tbl, id, page, idx, norm)
  if pk_set[id] and not pickup_ok(tbl, id, page, idx, norm) then return end
  SCN.knob(idx, norm, page)   -- [SCN] signale la valeur (apres soft-takeover) ; le knob agit normalement
  midi_apply_knob(idx, norm, page)
end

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

local function aux_reload(force)
  local t = reaper.time_precise()
  if not force and (t - aux_t) < 0.5 then return end
  aux_t = t
  local raw = reaper.GetExtState(LEARN_EXT, "maps_aux") or ""
  local extra = {}
  for p = 1, 8 do
    extra[#extra + 1] = reaper.GetExtState(LEARN_EXT, "aux_out_" .. p)
    extra[#extra + 1] = reaper.GetExtState(LEARN_EXT, "aux_out_name_" .. p)
    extra[#extra + 1] = reaper.GetExtState(LEARN_EXT, "aux_excl_" .. p)
  end
  local rawpk = reaper.GetExtState(LEARN_EXT, "pickup") or ""
  local sig = raw .. "#" .. table.concat(extra, ";") .. "#" .. rawpk
  if sig == aux_sig and not force then return end
  aux_sig = sig
  aux_maps, aux_by_page = {}, {}
  for line in raw:gmatch("[^\n]+") do
    local id, st, ch, d1, ret, dev = line:match("^([^|]+)|(%d+)|(%d+)|(%d+)|(%d+)|%d+|(.*)$")
    if id then
      local p, kind, idx = id:match("^aux:(%d):(%a+):(%d+)$")
      if p then
        p = tonumber(p)
        aux_maps[#aux_maps + 1] = {
          page = p, kind = kind, idx = tonumber(idx),
          status = tonumber(st), ch = tonumber(ch), d1 = tonumber(d1), dev = dev or "",
          ret = ret == "1",
        }
        aux_by_page[p] = (aux_by_page[p] or 0) + 1
      end
    end
  end
  for p = 1, 8 do
    aux_out[p] = out_by_name(reaper.GetExtState(LEARN_EXT, "aux_out_name_" .. p),
      tonumber(reaper.GetExtState(LEARN_EXT, "aux_out_" .. p)) or -1)
    aux_excl[p] = reaper.GetExtState(LEARN_EXT, "aux_excl_" .. p) == "1"
  end
  pk_set = {}
  for id in rawpk:gmatch("[^,]+") do pk_set[id] = true end
  aux_fb_last = {}  -- force renvoi des valeurs vers les controleurs aux
end

-- Le Twister principal est-il ignore sur la page active ?
local function main_blocked()
  local pg = fighter_page()
  return aux_excl[pg] and (aux_by_page[pg] or 0) > 0
end

-- Retourne true si le message appartient a un learn aux (il est alors "consomme")
local function aux_handle(st, ch, d1, d2, dev)
  if #aux_maps == 0 then return false end
  local dn = nil
  local hit = false
  for _, a in ipairs(aux_maps) do
    if a.status == st and a.ch == ch and a.d1 == d1 then
      if a.dev ~= "" then
        dn = dn or dev_name(dev)
      end
      if a.dev == "" or a.dev == dn then
        hit = true
        if a.kind == "knob" then
          if st == 0xB0 or d2 > 0 then
            knob_in(pk_aux, string.format("aux:%d:knob:%d", a.page, a.idx), a.page, a.idx, d2 / 127)
          end
        elseif a.kind == "btn" then
          if d2 > 0 then midi_apply_btn(a.idx, a.page) end
        end
      end
    end
  end
  return hit
end

local function aux_send(out, a, v)
  if not reaper.SendMIDIMessageToHardware then return end
  if a.status == 0xB0 then
    log_sent(0xB0, a.ch, a.d1, v)
    pcall(reaper.SendMIDIMessageToHardware, out, string.char(0xB0 + a.ch, a.d1, v))
  else
    log_sent(0x90, a.ch, a.d1, v)
    pcall(reaper.SendMIDIMessageToHardware, out, string.char(0x90 + a.ch, a.d1, v))
  end
end

-- Renvoi des valeurs vers chaque controleur aux (page a lui, toujours active)
local function aux_feedback()
  local t = reaper.time_precise()
  if (t - aux_fb_t) < 0.03 then return end
  aux_fb_t = t
  aux_reload(false)
  for _, a in ipairs(aux_maps) do
    local out = aux_out[a.page] or -1
    if a.kind == "knob" and out >= 0 and (a.ret or not FB_REQUIRE_RET) then
      local n = read_knob_norm(a.page, a.idx, t)
      local v = math.max(0, math.min(127, math.floor(n * 127 + 0.5)))
      local last = aux_fb_last[a.page]
      if not last then last = {}; aux_fb_last[a.page] = last end
      if last[a.idx] ~= v then
        aux_send(out, a, v)
        last[a.idx] = v
      end
    end
  end
end

local function midi_process()
  if not reaper.MIDI_GetRecentInputEvent then return end
  midi_reload_maps(false)
  aux_reload(false)
  do
    local sl, fp = sel_looper(), fighter_page()
    if sl ~= pk_sl then pk_sl = sl; pk_main = {}; pk_aux = {} end
    if fp ~= pk_fp then pk_fp = fp; pk_main = {} end
    local fsrc = fx_source()
    if fsrc ~= pk_fsrc then pk_fsrc = fsrc; pk_main = {}; pk_aux = {} end
  end

  -- MIDI_GetRecentInputEvent(0) = le plus RECENT. On collecte puis on traite du plus ancien au plus recent
  -- (avant : plus recent d'abord => la valeur la plus ANCIENNE du lot gagnait, puis le feedback la
  -- renvoyait au controleur : le knob "se battait" contre la main).
  local evs, newest = {}, nil
  for i = 0, 255 do
    local seq, msg, ts, dev = reaper.MIDI_GetRecentInputEvent(i)
    if not seq or seq == 0 then break end
    if i == 0 then newest = seq end
    if midi_last_seq ~= 0 and seq <= midi_last_seq then break end
    evs[#evs + 1] = { msg = msg, dev = dev }
  end
  if newest then midi_last_seq = newest end

  local now = reaper.time_precise()
  for k = #evs, 1, -1 do
    local msg, dev = evs[k].msg, evs[k].dev
    local dn = dev_name(dev)
    local skip = false
    if dn ~= "" then
      local low = dn:lower()
      for _, sub in ipairs(IGNORE_DEV_SUBSTR) do
        if low:find(sub, 1, true) then skip = true; break end
      end
    end

    if not skip and msg and #msg >= 2 then
      local b1 = msg:byte(1)
      local st, ch = b1 & 0xF0, b1 & 0x0F
      local d1, d2 = msg:byte(2) or 0, msg:byte(3) or 0
      if st == 0x80 then st, d2 = 0x90, 0 end
      if st == 0x90 or st == 0xB0 then
        -- Anti-echo : un message identique a ce qu'on vient d'ENVOYER est un renvoi (controleur qui
        -- repete, port en boucle) : on l'ignore, sinon boucle de feedback / derive sur params a pas.
        local sl = sent_log[(st << 16) | (ch << 8) | d1]
        local echo = sl and sl.v == d2 and (now - sl.t) < ECHO_WIN
        if not echo then
          local consumed = aux_handle(st, ch, d1, d2, dev)
          local blocked = consumed or main_blocked()
          if not blocked then
            for id, m in pairs(midi_maps) do
              -- V3.25 : le peripherique appris est respecte ; ancienne map sans peripherique = le Twister seulement
              -- (un autre controleur, ex. QuNeo, qui envoie le meme CC ne declenche plus les boutons / knobs)
              if m.status == st and m.ch == ch and m.d1 == d1
                 and ((m.dev ~= "" and m.dev == dn) or (m.dev == "" and (dn or ""):lower():find("twister", 1, true) or (m.dev == "" and (dn or ""):lower():find("fighter", 1, true)))) then
                local idx = tonumber(id:match(":(%d+)$"))
                -- idx 0 est valide (Knob 1) : ne pas utiliser "if idx then" (0 est falsy en Lua)
                if idx ~= nil then
                  if id:find("knob", 1, true) then
                    if st == 0xB0 or (st == 0x90 and d2 > 0) then
                      knob_in(pk_main, id, fighter_page(), idx, d2 / 127)
                    end
                  elseif id:find("btn", 1, true) then
                    local on = (st == 0x90 and d2 > 0) or (st == 0xB0 and d2 > 0)
                    if on then
                      if not CU.hold_press(idx, fighter_page()) then midi_apply_btn(idx) end
                    elseif CU.btn_release(idx, fighter_page()) == "tap" then midi_apply_btn(idx, 7) end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
end

-- ===== v3.5 : TWISTER WEB (NowUndo.html, onglet Twister) =====
-- Publie la page active (16 knobs : libelle, valeur 0..1, affichage, couleur, etat) dans ExtState nowundo_tw/tw_knobs,
-- et execute les commandes du web (nowundo_tw/tw_kcmd) : "K,bouton,idx,valeur" (knob absolu) | "B,bouton,idx" (push).
-- Memes regles que le vrai Twister (groupes, pickup, pages logiques). La page In/Out reste geree par le bridge (sliders).
CU.web_t, CU.web_sig, CU.web_ex = 0, "", nil
function CU.web_esc(v) return (tostring(v or ""):gsub("[|:;]", function(c) return c == "|" and "¦" or (c == ":" and "⁚" or ",") end)) end
function CU.web_tick()
  local now = reaper.time_precise()
  -- 1) commandes du web
  local raw = reaper.GetExtState("nowundo_tw", "tw_kcmd")
  if raw ~= "" then
    reaper.SetExtState("nowundo_tw", "tw_kcmd", "", false)
    for cmd in raw:gmatch("[^;]+") do
      local xo, xa = cmd:match("^([XF]),(%d+)$")
      if xo then CU.web_extra_cmd(xo, tonumber(xa)) end
      local mb = cmd:match("^M,([%w_]+)$")              -- 9 dec. : push Modulation venu du MIDI Learn
      if mb and CU.B[mb] and CU.B[mb][3] == "mod" then CU.mod_btn(mb) end
      local op, pg, idx, v = cmd:match("^(%a),(%d+),(%d+),?([%d%.]*)$")
      pg, idx, v = tonumber(pg), tonumber(idx), tonumber(v)
      if op and pg and idx and idx >= 0 and idx <= 15 then
        pg = PAGE_SLOT_SWAP[pg] or pg                      -- numero de bouton -> page logique
        if op == "K" and v then midi_apply_knob(idx, clamp(v, 0, 1), pg)
        elseif op == "B" then midi_apply_btn(idx, pg) end
      end
    end
  end
  -- 2) publication de la page active (~15 Hz, seulement si quelque chose a change)
  if now - CU.web_t < 0.066 then return end
  CU.web_t = now
  reaper.SetExtState("nowundo_tw", "tw_ktick", SCRIPT_VERSION .. "@" .. string.format("%.2f", now), false)   -- diagnostic web
  local page = fighter_page()
  local col = PAGE_COL[page] or PAGE_COL[1]
  local cells = {}
  if page == 6 then cells = fx_cells()
  elseif page >= 7 then cells = CU.page_cells(page)
  elseif page ~= 1 then cells = PAGES[page] or {} end
  local head = tostring(PAGE_SLOT_SWAP[page] or page)
  -- 9 dec. : pages 4 / 5 / 6 / 9 : looper selectionne + sa couleur (fond et pastille du web) -> en-tete "page,Ln,RRGGBB"
  local g45 = 0
  if page == 4 or page == 5 or page == 6 or page == 9 then
    local ls = sel_looper(); local lc = LOOPER_RGB(ls)
    head = head .. ",L" .. ls .. "," .. string.format("%02X%02X%02X", math.floor(lc[1] * 255 + 0.5), math.floor(lc[2] * 255 + 0.5), math.floor(lc[3] * 255 + 0.5))
    if page <= 5 and #page_targets() > 1 then g45 = group_of(ls) end
  end
  local out = { head }
  for idx = 0, 15 do
    local r, c = math.floor(idx / 4), idx % 4
    local spec = cells[r .. "," .. c]
    if spec then
      local li = spec.looper
      local alive = (not li) or looper_alive(li, now)
      local raw_v, disp = 0, ""
      if alive then
        local ok, rv = pcall(function() if li then return spec.get(li) end return spec.get() end)
        if ok and rv then raw_v = rv end
        if spec.disp then local ok2, d = pcall(spec.disp, raw_v); if ok2 and d then disp = d end end
      end
      local n = read_knob_norm(page, idx, now)
      if disp == "" then disp = string.format("%.0f%%", n * 100) end
      local kc = (page == 6) and (PAGE6_COL[c] or col) or (spec.col or col)
      if CU.link_twc(page, idx, spec) then kc = CU.LINK_COL end                     -- 9 dec. : Link P/S = magenta
      local hex = string.format("%02X%02X%02X", math.floor(kc[1] * 255 + 0.5), math.floor(kc[2] * 255 + 0.5), math.floor(kc[3] * 255 + 0.5))
      local flags = ((spec.inactive and spec.inactive()) or not alive) and "d" or ""
      if page == 8 then flags = flags .. "r" end                    -- page Display : lecture seule
      if spec.push or page == 2 or page == 3 then flags = flags .. "p" end
      local g = (page == 4 or page == 5) and g45 or (li and group_of(li) or 0)   -- 9 dec. : parametre paire -> pastille du groupe (comme la fenetre)
      if g > 0 then flags = flags .. "g" .. g end
      out[#out + 1] = idx .. ":" .. string.format("%.3f", n) .. ":" .. CU.web_esc(spec.label) .. ":" .. CU.web_esc(disp) .. ":" .. hex .. ":" .. flags
    end
  end
  local sig = table.concat(out, "|")
  if sig ~= CU.web_sig then
    CU.web_sig = sig
    reaper.SetExtState("nowundo_tw", "tw_knobs", sig, false)
  end
  -- boutons de la page web : Slicer on/off (page 4), Cloud on/off (page 5), 4 effets (page 6)
  local ex = ""
  local s1 = sel_looper()
  if page == 4 then ex = "S|" .. ((looper_alive(s1, now) and read_fb(s1, 8) == 1) and 1 or 0)
  elseif page == 5 then ex = "C|" .. ((looper_alive(s1, now) and read_fb(s1, 24) > 0.5) and 1 or 0)
  elseif page == 6 then
    local st = fx_struct(FX_NB_SOURCES + s1)   -- boutons web : toujours le looper selectionne
    local e = { "F", CU.web_esc(st.label) }
    for k = 1, FX_NB_SLOTS do
      local sl = st.slots[k] or {}
      local nm = ""
      if st.tr and sl.child then
        local okn, n2 = reaper.TrackFX_GetFXName(st.tr, sl.child.fx, "")
        nm = (okn and n2 or ""):gsub("^%w+:%s*", ""):sub(1, 18)
      end
      e[#e + 1] = ((sl.child or sl.cidx) and 1 or 0) .. ":" .. ((sl.cidx and not sl.inactive) and 1 or 0) .. ":" .. CU.web_esc(nm)
    end
    ex = table.concat(e, "|")
  end
  if ex ~= CU.web_ex then
    CU.web_ex = ex
    reaper.SetExtState("nowundo_tw", "tw_extra", ex, false)
  end
end
-- X,4 = Slicer on/off ; X,5 = Cloud on/off (looper selectionne + son groupe, chacun selon son etat) ; F,n = effet n
function CU.web_extra_cmd(op, a)
  local now = reaper.time_precise()
  if op == "X" and (a == 4 or a == 5) then
    for _, li in ipairs(page_targets()) do
      if looper_alive(li, now) then
        local b = gbase(li, active_part(li))
        reaper.gmem_write(b + 48, a == 4 and 6 or 7)
      end
    end
  elseif op == "F" and a >= 1 and a <= FX_NB_SLOTS then
    local st = fx_struct(FX_NB_SOURCES + sel_looper())   -- effet du looper selectionne (pas de la source FX Router)
    local id = st.is_looper and (st.src - FX_NB_SOURCES) or st.src
    local hb = tonumber(reaper.GetExtState("nowundo_vl", "heartbeat")) or 0
    if now - hb < 2 then
      -- le Launchpad tourne : c'est lui qui bascule l'effet (son etat et ses LED restent justes)
      local q = reaper.GetExtState("NowUndo_VLcmd", "q")
      reaper.SetExtState("NowUndo_VLcmd", "q", q .. string.format("%s_%d_%d_tog\t%.3f\n", st.is_looper and "fxg" or "fxin", id, a, now), false)
    else
      local sl = st.slots[a]
      if st.tr and sl and sl.cidx then
        local on = not sl.inactive
        reaper.TrackFX_SetEnabled(st.tr, sl.cidx, not on)
        if sl.child then reaper.TrackFX_SetEnabled(st.tr, sl.child.fx, not on) end
      end
    end
    fx_cache = nil
  end
end

-- 30 nov. : mode Out / Width (tw_mode_io) PARTAGE en gmem 6070 + L (1 = Width : In et Out aimantes). Le Twister publie son
-- mode ; si quelqu'un d'autre l'a change (bouton du Dashboard), il le reprend avant de republier.
CU.io_pub = {}
function CU.io_mode_sync()
  for L = 1, 8 do
    local g = math.floor((reaper.gmem_read(6070 + L) or 0) + .5)
    if CU.io_pub[L] ~= nil and g ~= CU.io_pub[L] then tw_mode_io[L] = (g == 1) and 1 or 0 end
    local v = tw_mode_io[L] == 1 and 1 or 0
    if v ~= g then reaper.gmem_write(6070 + L, v) end
    CU.io_pub[L] = v
  end
end
function main()
  -- Une nouvelle version demande a l'ancienne instance de s'arreter (le moteur tourne meme fenetre fermee)
  if reaper.GetExtState(HB_EXT, "quit_req") == "1" then
    reaper.SetExtState(HB_EXT, "quit_req", "", false)
    reaper.SetExtState(HB_EXT, "hb", "0", false)
    if gfx and gfx.quit then gfx.quit() end
    return
  end
  reaper.SetExtState(HB_EXT, "hb", tostring(reaper.time_precise()), false)
  reaper.SetExtState(HB_EXT, "ver", SCRIPT_VERSION, false)
  reaper.gmem_attach(GMEM)
  LAUNCH.poll()
  LAUNCH.publish()
  CU.io_mode_sync()                          -- 30 nov. : mode Out / Width partage (gmem 6070+L) avec le Dashboard
  midi_process()
  fx_poll()

  for i, pr in pairs(pending_reset) do
    if pr.step == 1 then
      reaper.gmem_write(pr.gbase + 161, 0)
      reaper.gmem_write(pr.gbase + 160, 1)
      pr.step = 2
    elseif pr.step == 2 then
      reaper.gmem_write(pr.gbase + 162, pr.len)
      reaper.gmem_write(pr.gbase + 160, 2)
      pending_reset[i] = nil
    end
  end
  for i, pw in pairs(pending_width) do
    reaper.gmem_write(pw.gbase + 162, pw.w)
    reaper.gmem_write(pw.gbase + 160, 3)
    pending_width[i] = nil
  end

  local page = fighter_page()
  if page == 7 then CU.cells() end
  if page == 12 then pcall(CU.p12_touch_tick) end   -- 12 dec. (96) : reglages touches dans l'instrument
  if page == 11 then                                   -- 8 dec. : autre effet / autre banque = renvoi complet (valeurs + couleurs)
    pcall(CU.fav_tick)                                 -- 9 dec. : mode APPRENDRE des favoris
    local k = tostring(CU.FE.sig) .. "#" .. CU.FE.bank .. "#" .. table.concat(CU.FE.favs or {}, ",")
    CU.p11_cells()
    if k ~= CU.FE.fbk then CU.FE.fbk = k; last_fighter_page = -1 end
  end
  if page == 10 then                                   -- 9 dec. : LFO <-> side-chain : les knobs inutiles changent (grises) -> renvoi des couleurs
    local e10 = CU.mod_cur(); local ks = e10 and (e10.id .. ":" .. tostring(e10.kind)) or ""
    if ks ~= CU._p10k then CU._p10k = ks; CU.recolor = true end
  end
  local lsig = CU.link_sig(page)                       -- 9 dec. : Link P/S allume / eteint = couleurs renvoyees
  if page ~= last_fighter_page or ((page == 7 or page == 10) and CU.recolor) or lsig ~= CU.link_last then
    last_fighter_page = page
    CU.link_last = lsig
    CU.recolor = false
    for i = 0, 15 do midi_fb_last[i] = -1 end  -- forcer renvoi complet
    midi_feedback_page(page)
    twister_send_colors(page)
  else
    midi_feedback_sync(page, false)
  end
  aux_feedback()
  local web_ok, web_err = pcall(CU.web_tick)   -- v3.5 : page web Twister (sans risque pour le moteur si une page a un souci)
  if not web_ok then reaper.SetExtState("nowundo_tw", "tw_err", tostring(web_err), false) end

  -- Fenetre : le moteur continue meme si elle est fermee
  if reaper.GetExtState(HB_EXT, "ui_req") == "1" then
    reaper.SetExtState(HB_EXT, "ui_req", "", false)
    if not ui_open then init(); ui_open = true end
  end
  if not ui_open then reaper.defer(main) return end
  local char = gfx.getchar()
  if char < 0 then ui_open = false; gfx.quit(); reaper.defer(main) return end
  NDDOCK.tick()

  local col = PAGE_COL[page] or PAGE_COL[1]
  local w, h = gfx.w, gfx.h
  local s = SCALE * math.min(w / 250, h / 332)
  local mouse_down = (gfx.mouse_cap & 1) == 1
  local mouse_click = mouse_down and not last_mouse_down
  last_mouse_down = mouse_down
  local now_t = reaper.time_precise()

  gfx.set(0.08, 0.08, 0.10)
  gfx.rect(0, 0, w, h, 1)
  -- 9 dec. : pages Slicer (4), Cloud (5), Effets (6) et Looper (9) : fond a la couleur du looper selectionne + son numero en tete
  local lsel, lcol = nil, nil
  if page == 4 or page == 5 or page == 6 or page == 9 then
    lsel = sel_looper()
    lcol = LOOPER_RGB(lsel)
    gfx.set(0.06 + lcol[1] * 0.30, 0.06 + lcol[2] * 0.30, 0.07 + lcol[3] * 0.30, 1)
    gfx.rect(0, 0, w, h, 1)
  end

  -- Header (clic = choix MIDI OUT + renvoi valeurs)
  gfx.setfont(1, "Arial", math.floor(11 * s), "b")
  gfx.set(col[1], col[2], col[3], 1)
  gfx.x, gfx.y = 6 * s, 4 * s
  gfx.drawstr(((page == 11 and CU.FE.tr) and "" or PAGE_NAME[page]) or "")   -- 9 dec. : nom seul ; EDITION FX : ligne 2 (place des onglets)
  if lsel then   -- 9 dec. : numero du looper selectionne, pastille a sa couleur
    local txt = " LOOPER " .. lsel .. " "
    local bx, bw, bh = gfx.x + 6 * s, gfx.measurestr(txt), 12 * s
    gfx.set(lcol[1], lcol[2], lcol[3], 1); gfx.rect(bx, 3 * s, bw, bh, 1)
    gfx.set(0, 0, 0, 1); gfx.x, gfx.y = bx, 4 * s; gfx.drawstr(txt)
    gfx.set(col[1], col[2], col[3], 1)
  end
  -- 9 dec. : version (verifier la copie qui tourne) + SOLO tant que l'inhibe groupe est recue
  if tw_inhib() then gfx.set(1, 0.55, 0.1, 1); gfx.drawstr("   SOLO") end   -- version : dans le titre de la fenetre
  do   -- 9 dec. : loopers que le Twister voit en Link P/S (gmem +9)
    local t = {} for i = 1, 8 do if tw_linked(i) then t[#t + 1] = "L" .. i end end
    if #t > 0 then gfx.set(1, 0.15, 1, 1); gfx.drawstr("   LINK " .. table.concat(t, " ")) end
  end
  gfx.setfont(1, "Arial", math.floor(8 * s))
  gfx.set(0.65, 0.65, 0.7, 1)
  gfx.x, gfx.y = 6 * s, 16 * s
  local fb = midi_fb_status                           -- 9 dec. : n'affiche que les problemes (clic sur la tete = port MIDI)
  if fb:find("pas de MIDI OUT", 1, true) or fb:find("aucun", 1, true) then gfx.set(1, 0.45, 0.35, 1); gfx.drawstr(fb) end
  -- verrou des pages (nowundo_vl/tw_lock) : les actions ne changent plus la page, seuls les rappels manuels
  local lk_on = reaper.GetExtState(VL_SEC, "tw_lock") == "1"
  local lk_txt = lk_on and "VERROU" or "verrou"
  gfx.setfont(1, "Arial", math.floor(8 * s), lk_on and "b" or "")
  local lk_w = gfx.measurestr(lk_txt) + 8 * s
  local lk_x, lk_y = w - lk_w - 4 * s, 15 * s
  if lk_on then gfx.set(0.95, 0.55, 0.1, 1) else gfx.set(0.25, 0.25, 0.3, 1) end
  gfx.rect(lk_x, lk_y, lk_w, 11 * s, 1)
  gfx.set(lk_on and 0 or 0.8, lk_on and 0 or 0.8, lk_on and 0 or 0.85, 1)
  gfx.x, gfx.y = lk_x + 4 * s, lk_y + 1 * s
  gfx.drawstr(lk_txt)
  local lk_hov = gfx.mouse_x >= lk_x and gfx.mouse_y >= lk_y and gfx.mouse_y <= lk_y + 11 * s
  -- 12 dec. (99) : bouton FOCUS sous VERROU (meme effet que le rush "go focus") : la page ET la cible (looper / entree) restent figees
  local fo = reaper.GetExtState(VL_SEC, "tw_focus")
  local fo_txt = (fo ~= "") and ("FOCUS " .. (fo:sub(1, 1) == "l" and "L" or "IN") .. fo:sub(2)) or "focus"
  gfx.setfont(1, "Arial", math.floor(8 * s), fo ~= "" and "b" or "")
  local fo_w = gfx.measurestr(fo_txt) + 8 * s
  local fo_x, fo_y = w - fo_w - 4 * s, 27 * s
  if fo ~= "" then gfx.set(0.95, 0.55, 0.1, 1) else gfx.set(0.25, 0.25, 0.3, 1) end
  gfx.rect(fo_x, fo_y, fo_w, 11 * s, 1)
  gfx.set(fo ~= "" and 0 or 0.8, fo ~= "" and 0 or 0.8, fo ~= "" and 0 or 0.85, 1)
  gfx.x, gfx.y = fo_x + 4 * s, fo_y + 1 * s
  gfx.drawstr(fo_txt)
  local fo_hov = gfx.mouse_x >= fo_x and gfx.mouse_y >= fo_y and gfx.mouse_y <= fo_y + 11 * s
  if mouse_click and fo_hov then
    local hb = tonumber(reaper.GetExtState("nowundo_vl", "heartbeat")) or 0
    if reaper.time_precise() - hb < 2 then CU.in_cmd("twfocus_tog")           -- le Launchpad fige la cible choisie (et rend la page a la fin)
    elseif fo ~= "" then reaper.SetExtState(VL_SEC, "tw_focus", "", false)
    else reaper.SetExtState(VL_SEC, "tw_focus", (reaper.GetExtState(VL_SEC, "sel_kind") == "in") and ("i" .. CU.in_sel()) or ("l" .. sel_looper()), false) end
  elseif mouse_click and lk_hov then
    reaper.SetExtState(VL_SEC, "tw_lock", lk_on and "0" or "1", true)
  elseif mouse_click and gfx.mouse_y < 26 * s and not (page == 7 and CU.sub_hov) and not (page == 11 and CU.FE.bank_hov) then
    pick_midi_out()
  end
  if page == 7 then
    gfx.setfont(1, "Arial", math.floor(9 * s))
    gfx.set(0.7, 0.7, 0.7, 1)
    gfx.x = 6 * s
    gfx.y = 16 * s
    -- V3.27 : 4 sous-pages 7a..7d (clic = choisir ; re-appui sur le pad Twister 7 du Launchpad = suivante)
    local sub, hov = CU.sub(), false
    for k = 1, 4 do
      local bx, by, bw, bh = (6 + (k - 1) * 15) * s, 15 * s, 13 * s, 11 * s
      local hv = gfx.mouse_x >= bx and gfx.mouse_x < bx + bw and gfx.mouse_y >= by and gfx.mouse_y < by + bh
      hov = hov or hv
      if k == sub then gfx.set(0.85, 0.85, 0.88, 1) else gfx.set(hv and 0.4 or 0.25, hv and 0.4 or 0.25, hv and 0.45 or 0.3, 1) end
      gfx.rect(bx, by, bw, bh, 1)
      gfx.set(k == sub and 0 or 0.85, k == sub and 0 or 0.85, k == sub and 0 or 0.9, 1)
      gfx.x, gfx.y = bx + 4 * s, by + 1 * s
      gfx.drawstr(string.char(96 + k))
      if hv and mouse_click then reaper.SetExtState(VL_SEC, "tw_cu_sub", tostring(k), true) end
    end
    CU.sub_hov = hov
    gfx.set(0.7, 0.7, 0.7, 1)
    gfx.x, gfx.y = 68 * s, 16 * s
    gfx.drawstr("→ L" .. table.concat(page_targets(), ",L"))
  elseif (page >= 4 and page <= 5) or page == 9 then
    gfx.setfont(1, "Arial", math.floor(9 * s))
    gfx.set(0.7, 0.7, 0.7, 1)
    gfx.x = 6 * s
    gfx.y = 16 * s
    local tg = page_targets()
    gfx.drawstr("→ L" .. table.concat(tg, ",L"))
  elseif page == 12 then
    gfx.setfont(1, "Arial", math.floor(9 * s))
    gfx.set(0.7, 0.7, 0.7, 1)
    gfx.x, gfx.y = 6 * s, 16 * s
    gfx.drawstr("→ IN" .. CU.in_sel())
  elseif page == 10 then
    gfx.setfont(1, "Arial", math.floor(9 * s))
    gfx.set(col[1], col[2], col[3], 1)
    gfx.x, gfx.y = 6 * s, 16 * s
    local e, L, i = CU.mod_cur()
    if not CU.MOD then gfx.set(1, 0.4, 0.4, 1); gfx.drawstr("MODULATION indisponible : nowundo_mod.lua introuvable (a copier a cote de twisterinoutreset.lua)")
    else gfx.drawstr(e and (e.name .. "  ·  " .. CU.MOD.describe(e)) or "aucune modulation") end
  elseif page == 11 then                               -- 8 dec. : effet edite + banques < >
    local tr = CU.fe_target()
    local rdk = (gfx.mouse_cap & 2) == 2                -- 9 dec. : clic droit sur un knob = favori oui / non
    CU.FE.rclick = rdk and not CU.FE.krd
    CU.FE.krd = rdk
    local F = CU.FE
    local nb = CU.fe_nbanks()
    -- ligne 2 : effet edite, ou l'aide de l'onglet FAVORIS
    gfx.setfont(1, "Arial", math.floor(9 * s))
    gfx.set(col[1], col[2], col[3], 1)
    gfx.x, gfx.y = 6 * s, 16 * s
    local l2 = tr and ("EDITION FX  ·  " .. F.label) or "aucun effet ouvert"
    if tr and F.bank == 0 and F.learn then gfx.set(1, 0.80, 0.20, 1); l2 = "bouge des reglages dans la fenetre du plugin  ·  clic droit sur un knob = retirer"
    elseif tr and F.bank == 0 and #F.favs == 0 then gfx.set(1, 0.80, 0.20, 1); l2 = "aucun favori : clique sur APPRENDRE" end
    gfx.drawstr(l2)
    -- ligne 1, a droite : onglets FAVORIS | TOUS, puis APPRENDRE / EFFACER (favoris) ou < n/N > (tous)
    F.bank_hov = false
    if tr then
      gfx.setfont(1, "Arial", math.floor(9 * s), "b")
      local right = w - 6 * s
      local function btn(txt, on, rgb)               -- bouton a gauche du precedent ; renvoie survol + clic
        local tw = gfx.measurestr(txt) + 8 * s
        local bx = right - tw
        local hv = gfx.mouse_y < 14 * s and gfx.mouse_x >= bx and gfx.mouse_x < bx + tw
        if on then gfx.set(rgb[1], rgb[2], rgb[3], 1) else gfx.set(hv and 0.32 or 0.22, hv and 0.32 or 0.22, hv and 0.36 or 0.26, 1) end
        gfx.rect(bx, 2 * s, tw, 12 * s, 1)
        if on then gfx.set(0, 0, 0, 1) else gfx.set(0.85, 0.85, 0.9, 1) end
        gfx.x, gfx.y = bx + 4 * s, 3 * s
        gfx.drawstr(txt)
        right = bx - 3 * s
        F.bank_hov = F.bank_hov or hv
        return hv and mouse_click
      end
      local fav = F.bank == 0
      if btn("TOUS", not fav, col) and fav then F.bank = F.lastb or 1 end
      if btn("FAVORIS " .. #F.favs, fav, { 1, 0.80, 0.20 }) and not fav then F.lastb = F.bank; F.bank = 0 end
      right = right - 8 * s
      if F.bank == 0 then
        if F.learn and #F.favs > 0 and btn("EFFACER", false) then
          gfx.x, gfx.y = gfx.mouse_x, gfx.mouse_y
          if gfx.showmenu("Effacer les " .. #F.favs .. " favoris de cet effet") == 1 then F.favs = {}; CU.fav_save() end
        end
        if btn("APPRENDRE", F.learn, { 1, 0.80, 0.20 }) then F.learn = not F.learn; F.lt = nil end
      elseif nb > 2 then
        if btn(">", false) then F.bank = (F.bank % (nb - 1)) + 1 end
        gfx.set(col[1], col[2], col[3], 1)
        local txt = F.bank .. "/" .. (nb - 1)
        local tw = gfx.measurestr(txt)
        gfx.x, gfx.y = right - tw, 3 * s; gfx.drawstr(txt); right = right - tw - 3 * s
        if btn("<", false) then F.bank = ((F.bank - 2) % (nb - 1)) + 1 end
      end
    end
  elseif page == 6 then
    local st6 = fx_struct()
    local info = st6.label .. "  ·  slot " .. fx_slot_sel()
    if fx_sel.pending then
      local e = fx_lib[fx_sel.pending]
      info = string.format("S%d → %s", fx_sel.slot, e and e.name or "Aucun")
    end
    gfx.setfont(1, "Arial", math.floor(9 * s))
    gfx.set(col[1], col[2], col[3], 1)
    gfx.x = math.max(6 * s, w - gfx.measurestr(info) - 6 * s)
    gfx.y = 5 * s
    gfx.drawstr(info)
  end

  local cell_w, cell_h = 58 * s, 72 * s
  local start_x = (w - COLS * cell_w) * 0.5
  local start_y = 40 * s
  local kr = KNOB_R * s
  CU.drop_poll(page, start_x, start_y, cell_w, cell_h)
  local tw_id = 0

  ------------------------------------------------------------------
  -- PAGE 1 : In/Out (logique historique)
  ------------------------------------------------------------------
  if page == 1 then
    for row = 0, ROWS - 1 do
      for coln = 0, COLS - 1 do
        local looper_idx = row * 2 + math.floor(coln / 2)
        local looper_1 = looper_idx + 1
        local is_out = (coln % 2) == 1
        local cx = start_x + coln * cell_w + cell_w * 0.5
        local cy = start_y + row * cell_h + 22 * s
        local alive = looper_alive(looper_1, now_t)
        local len = alive and read_fb(looper_1, 46) or 0
        local in_s = alive and read_fb(looper_1, 44) or 0
        local w_s = alive and read_fb(looper_1, 45) or 0
        local out_s = in_s + w_s
        local is_width = tw_mode_io[looper_1] == 1
        local val = 0
        if len > 0 then
          if is_out then val = is_width and (w_s / len) or (out_s / len)
          else val = in_s / len end
        end
        val = clamp(val, 0, 1)
        local label = is_out and (is_width and "Width" or "Out") or "In"
        local hov = alive and gfx.mouse_x >= cx - 20*s and gfx.mouse_x <= cx + 20*s
                         and gfx.mouse_y >= cy - 20*s and gfx.mouse_y <= cy + 20*s

        if mouse_down then
          if mouse_click and hov and active_id < 0 then
            active_id = tw_id
            drag_start_y = gfx.mouse_y
            drag_start_n = val
            has_moved = 0
            drag = {
              kind = "io", looper = looper_1, is_out = is_out, is_width = is_width,
              in0 = in_s, out0 = out_s, w0 = w_s, len0 = len,
              peers = snapshot_peers_io(looper_1),
            }
            if not is_out and not is_width and len > 0 then
              lock_out[tw_id] = math.min(len, out_s)
            else lock_out[tw_id] = nil end
          end
          if active_id == tw_id and alive and len > 0 and drag then
            local dy = drag_start_y - gfx.mouse_y
            if math.abs(dy) > 2 then
              has_moved = 1
              val = clamp(drag_start_n + dy * 0.005, 0, 1)
              local b = gbase(looper_1, active_part(looper_1))
              local kind, d_norm
              if is_out then
                if is_width then
                  local new_w = val * len
                  LAUNCH.edit(b, 3, nil, new_w)
                  kind, d_norm = "width", (drag.len0 > 0) and ((new_w - drag.w0) / drag.len0) or 0
                else
                  local new_out = math.max(in_s, math.min(len, val * len))
                  val = new_out / len
                  LAUNCH.edit(b, 2, nil, new_out)
                  kind, d_norm = "out", (drag.len0 > 0) and ((new_out - drag.out0) / drag.len0) or 0
                end
              else
                -- Mode Out : cmd1 (Out fixe). Mode Width : cmd5 (Width fixe).
                local new_in
                if is_width then
                  new_in = math.max(0, math.min(math.max(0, len - w_s), val * len))
                  val = new_in / len
                  LAUNCH.edit(b, 5, new_in, nil)
                  kind, d_norm = "shift", (drag.len0 > 0) and ((new_in - drag.in0) / drag.len0) or 0
                else
                  local out_pos = lock_out[tw_id] or math.min(len, out_s)
                  new_in = math.max(0, math.min(out_pos, val * len))
                  val = new_in / len
                  LAUNCH.edit(b, 1, new_in, nil)
                  -- pas de pending_width : JSFX garde Out
                  kind, d_norm = "in", (drag.len0 > 0) and ((new_in - drag.in0) / drag.len0) or 0
                end
              end
              if kind then apply_peers_io(drag.peers, kind, d_norm) end
            end
          end
        else
          if active_id == tw_id then
            if has_moved == 0 and alive then
              if is_out then
                tw_mode_io[looper_1] = 1 - tw_mode_io[looper_1]
              elseif len > 0 then
                local b = gbase(looper_1, active_part(looper_1))
                pending_reset[looper_1] = { gbase = b, len = len, step = 1 }
                for _, peer in ipairs(group_peers(looper_1)) do
                  if looper_alive(peer, now_t) then
                    local plen = read_fb(peer, 46)
                    if plen > 0 then
                      pending_reset[peer] = { gbase = gbase(peer, active_part(peer)), len = plen, step = 1 }
                    end
                  end
                end
              end
            end
            active_id = -1
            drag = nil
            lock_out[tw_id] = nil
          end
        end

        if alive then
          draw_knob(cx, cy, kr, val, label, col, s, group_of(looper_1) > 0 and group_of(looper_1) or nil, false)
        else
          gfx.set(0.15, 0.15, 0.18)
          gfx.circle(cx, cy, 16 * s, 1)
        end
        tw_id = tw_id + 1
      end
    end
  else
    ------------------------------------------------------------------
    -- PAGES 2-5 : grille declarative
    ------------------------------------------------------------------
    local cells = (page == 6) and fx_cells() or ((page >= 7) and CU.page_cells(page)) or PAGES[page] or {}
    local fx6 = (page == 6) and fx_struct() or nil
    for row = 0, ROWS - 1 do
      for coln = 0, COLS - 1 do
        local key = row .. "," .. coln
        local spec = cells[key]
        local cx = start_x + coln * cell_w + cell_w * 0.5
        local cy = start_y + row * cell_h + 22 * s
        -- couleur par colonne sur la page 6, sinon couleur de page
        local kcol = (page == 6) and (PAGE6_COL[coln] or col) or ((spec and spec.col) or col)
        if spec and CU.link_twc(page, row * 4 + coln, spec) then          -- 9 dec. : Link P/S = magenta qui pulse (comme le vrai Twister)
          local k = 0.55 + 0.45 * (0.5 + 0.5 * math.sin(reaper.time_precise() * 6))
          kcol = { CU.LINK_COL[1] * k, CU.LINK_COL[2] * k, CU.LINK_COL[3] * k }
        end
        if not spec then
          -- empty cell
          gfx.set(0.12, 0.12, 0.14, 0.5)
          gfx.circle(cx, cy, 14 * s, 1)
        else
          local li = spec.looper
          local alive = (not li) or looper_alive(li, now_t)
          local raw = 0
          if alive then
            if li then raw = spec.get(li) else raw = spec.get() end
          end
          local val = clamp(spec.to_n(raw), 0, 1)
          local off = spec.inactive and spec.inactive() or false
          local hov = alive and (not off) and gfx.mouse_x >= cx - 20*s and gfx.mouse_x <= cx + 20*s
                           and gfx.mouse_y >= cy - 20*s and gfx.mouse_y <= cy + 20*s
          if page == 11 and hov and CU.FE.rclick and spec.fav_toggle then CU.FE.rclick = false; spec.fav_toggle() end

          if mouse_down then
            if mouse_click and hov and active_id < 0 and not pedal_capture(spec) then
              active_id = tw_id
              drag_start_y = gfx.mouse_y
              drag_start_n = val
              has_moved = 0
              local peers_snap = {}
              if li and spec.group_delta then
                for _, peer in ipairs(group_peers(li)) do
                  if looper_alive(peer, now_t) then
                    peers_snap[peer] = spec.get(peer)
                  end
                end
              end
              drag = {
                kind = "scalar", spec = spec, looper = li,
                base = raw, peers = peers_snap,
              }
            end
            if active_id == tw_id and alive and (not off) and drag and drag.spec == spec then
              local dy = drag_start_y - gfx.mouse_y
              if math.abs(dy) > 2 then
                has_moved = 1
                val = clamp(drag_start_n + dy * 0.005, 0, 1)
                local newv = spec.from_n(val)
                if li then
                  spec.set(li, newv)
                  if spec.group_delta and drag.peers then
                    local d = spec.group_delta(drag.base, newv)
                    for peer, pbase in pairs(drag.peers) do
                      spec.apply_delta(peer, pbase, d)
                    end
                  end
                else
                  spec.set(nil, newv)
                end
              end
            end
          else
            if active_id == tw_id then
              if has_moved == 0 and alive and (not off) and spec.push then
                spec.push()
              elseif has_moved == 0 and alive and (not off) and li and spec.def ~= nil then
                -- reset default + peers
                spec.set(li, spec.def)
                if spec.group_delta then
                  for _, peer in ipairs(group_peers(li)) do
                    if looper_alive(peer, now_t) then spec.set(peer, spec.def) end
                  end
                end
              end
              active_id = -1
              drag = nil
            end
          end

          local grouped = li and group_of(li) > 0 and group_of(li) or nil   -- 9 dec. : numero du groupe (couleur de la pastille)
          if page >= 4 and page <= 5 then grouped = (#page_targets() > 1) and group_of(sel_looper()) or nil end
          local dim = (fx6 and fx6.slots[coln + 1] and fx6.slots[coln + 1].inactive) or off or false
          if alive then
            local dstr = (spec.disp and alive) and spec.disp(raw) or nil
            local band
            if spec.band then local lo, hi, lv = spec.band(); if lo then band = { lo, hi, lv } end end   -- 9 dec. : parametre module
            draw_knob(cx, cy, kr, val, spec.label, kcol, s, grouped, dim, dstr, band)
          else
            gfx.set(0.15, 0.15, 0.18)
            gfx.circle(cx, cy, 16 * s, 1)
          end
        end
        tw_id = tw_id + 1
      end
    end
  end

  gfx.update()
  reaper.defer(main)
end

-- Les affectations du MIDI Learn tiennent sur plusieurs lignes : REAPER ne les relit pas entieres au redemarrage
-- (ExtState persistant = une ligne). Le MIDI Learn recharge son modele (nowundo_midi_learn_model.txt) a son lancement ;
-- si on demarre sans lui, le Twister le recharge lui-meme (avant : il fallait ouvrir / fermer le MIDI Learn).
function CU.model_boot()
  local hb = tonumber(reaper.GetExtState(LEARN_EXT, "hb")) or 0
  if reaper.time_precise() - hb < 2 then return end              -- MIDI Learn deja lance : c'est lui qui fait foi
  if reaper.GetExtState(LEARN_EXT, "tpl_open") == "0" then return end
  local src = debug.getinfo(1, "S").source or ""
  local dir = src:match("^@(.*[/\\])")
  if not dir then local _, pth = reaper.get_action_context(); dir = (pth or ""):match("^(.*[/\\])") or "" end
  local f = io.open(dir .. "nowundo_midi_learn_model.txt", "r")
  if not f then return end
  local text = f:read("*a"); f:close()
  if not text or not text:find("^NOWUNDO_MIDI_MODEL") then return end
  local ok = { maps = 1, maps_aux = 1, maps_dev = 1, pickup = 1, custom = 1, custom2 = 1, custom3 = 1, custom4 = 1, maps_kbd = 1, midi_out = 2, midi_out_name = 2 }
  for pg = 1, 8 do ok["aux_out_" .. pg] = 1; ok["aux_out_name_" .. pg] = 1; ok["aux_excl_" .. pg] = 1 end
  for line in text:gmatch("[^\r\n]+") do
    local k, v = line:match("^([^\t]+)\t(.*)$")
    -- le port de sortie choisi dans la fenetre Twister (une seule ligne, bien relue) n'est pas ecrase
    if k and ok[k] and (ok[k] == 1 or reaper.GetExtState(LEARN_EXT, k) == "") then
      v = v:gsub("\\(.)", function(c) if c == "n" then return "\n" end return c end)
      reaper.SetExtState(LEARN_EXT, k, v, true)
    end
  end
end

-- Instance unique : relancer le script ne fait que rouvrir la fenetre
local function boot()
  reaper.atexit(function() reaper.SetExtState(HB_EXT, "hb", "0", false) end)
  init()
  pcall(CU.model_boot)
  if reaper.MIDI_GetRecentInputEvent then midi_last_seq = reaper.MIDI_GetRecentInputEvent(0) or 0 end
  midi_reload_maps(true)
  aux_reload(true)
  resolve_midi_out()
  reaper.SetExtState(FX_EXT, "step", "", false)   -- purge des commandes FX orphelines
  reaper.SetExtState(FX_EXT, "abs", "", false)
  fx_rescan()
  last_fighter_page = -1  -- force FB au 1er cycle
  reaper.defer(main)
end

do
  local hb0 = tonumber(reaper.GetExtState(HB_EXT, "hb")) or 0
  if reaper.time_precise() - hb0 < 2 then
    if reaper.GetExtState(HB_EXT, "ver") == SCRIPT_VERSION then
      reaper.SetExtState(HB_EXT, "ui_req", "1", false)   -- meme version deja en cours : on rouvre juste la fenetre
      return
    end
    -- une AUTRE version tourne encore : on lui demande de s'arreter puis on prend le relais
    reaper.SetExtState(HB_EXT, "quit_req", "1", false)
    local t0 = reaper.time_precise()
    local function takeover()
      local hb = tonumber(reaper.GetExtState(HB_EXT, "hb")) or 0
      if reaper.time_precise() - hb >= 1 then boot() return end
      if reaper.time_precise() - t0 > 4 then
        reaper.SetExtState(HB_EXT, "quit_req", "", false)
        reaper.ShowMessageBox("Une ancienne version du script Twister tourne encore (elle reste active meme fenetre fermee).\n\n"
          .. "Fermez-la : Actions > 'ReaScript: Close all running reascripts', puis relancez ce script.", "Twister", 0)
        return
      end
      reaper.defer(takeover)
    end
    reaper.defer(takeover)
    return
  end
end
boot()




