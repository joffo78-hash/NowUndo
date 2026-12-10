-- @description NowUndo 8 Waves - les 8 formes d'onde empilees, pleine largeur (variante du 8 Looper Panel)
-- @version 1.0
-- Meme lecture gmem et memes codes que le 8 Looper Panel : couleur d'etat de la forme d'onde (verte en lecture, bleue
-- en Cloud), zone des grains du Cloud, cadre jaune du Slicer / bleu du Cloud, slices, sync point, In / Out, tete de
-- lecture, cadre de selection (jaune) et de groupe (couleur du groupe, clignote si selectionne).
-- Pas de parametres, pas de sources, pas de boutons. La fenetre se redimensionne librement.
-- Import de fichiers audio (glisser-deposer / clic droit sur une ligne) : voir IMP plus bas.

local MAX_INST = 8
local DASH_BASE = 6000
local SLICE_GMEM_BASE, SLICE_GMEM_STRIDE, SLICE_GMEM_MAX = 100000, 259, 256
local GROUP_RGB = {{1,.48,0},{.63,0,.16},{.19,.88,.38},{.88,.25,1}}   -- 9 dec. : comme le Launchpad (1 orange, 2 bordeaux, 3 vert, 4 magenta)
local HUES = {{.82,.22,.22},{.88,.48,.15},{.85,.78,.18},{.22,.78,.34},{.18,.72,.78},{.22,.42,.92},{.68,.30,.88},{.88,.35,.68}}
local DIM = .42
local EXT = "NowUndo_8Waves"
local STATE_NAME = {[1]="REC",[2]="PLAY",[3]="OVERDUB",[4]="REPLACE",[5]="AUTO-REP",[6]="MULTIPLY",[7]="WAIT",[8]="SYNC"}
local STATE_COL = {[1]={.92,.20,.22},[2]={.95,.55,.82},[3]={.96,.56,.16},[4]={.80,.80,.86},[5]={.82,.70,.50},[6]={.68,.30,.88},[7]={.95,.58,.18},[8]={.95,.58,.18}}
local PART_NAME = {"MAIN","CHORUS","BRIDGE"}
local SEL_LOOPER = 0
local WV_CACHE, SL_CACHE = {}, {}
local EDT = { Z = 180000, on = false }                           -- 1er dec. : edition MIDI dans REAPER (voir EDT.tick)

local function read(base, off) return reaper.gmem_read(base + off) or 0 end
-- Saturation de TOUT le cadre d'un looper (fond, forme d'onde, reperes, etiquettes, VU de sortie) : Out Vol 0 dB (ou
-- plus) = pleine couleur, -40 dB = noir et blanc, courbe marquee (-6 dB ~ 80 %, -12 dB ~ 60 %, -20 dB ~ 35 %) ; MUTE =
-- noir et blanc direct. En gris, le dessin est aussi un peu assombri, mais les textes et la tete de lecture gardent une
-- luminosite minimale (lisibles). Restent en couleur : VU d'entree (independant du volume de sortie) et cadre de groupe.
-- VU-metres verticaux : entree (+172) avant la forme d'onde, sortie (+173) apres.
local VIS = {s = 1, R = {}, NR = {}}   -- NR (30 nov.) : notes MIDI de chaque looper (piano roll)
function VIS.sat(out_vol, muted)
  if muted then return 0 end
  local db = 20 * math.log(math.max(0.000001, out_vol), 10)
  return math.max(0, math.min(1, (db + 40) / 40)) ^ 1.5
end
-- couleur vue a travers la saturation courante VIS.s ; hi = texte / tete : pas assombri, luminosite >= .80 en gris
function VIS.col(r, g, b, hi)
  local s = VIS.s; if s >= 1 then return r, g, b end
  local l = r * .30 + g * .59 + b * .11
  r, g, b = l + (r - l) * s, l + (g - l) * s, l + (b - l) * s
  if hi then
    local nl = l + (math.max(l, .80) - l) * (1 - s)
    if l > .001 then local k = nl / l; r, g, b = math.min(1, r * k), math.min(1, g * k), math.min(1, b * k)
    else r, g, b = nl, nl, nl end
  else local d = .65 + .35 * s; r, g, b = r * d, g * d, b * d end
  return r, g, b
end
local function setc(r, g, b, a) r, g, b = VIS.col(r, g, b); gfx.set(r, g, b, a or 1) end
local function setc_hi(r, g, b, a) r, g, b = VIS.col(r, g, b, true); gfx.set(r, g, b, a or 1) end
local function rect(x, y, w, h, r, g, b, a, fill) setc(r, g, b, a); gfx.rect(x, y, w, h, fill == nil and 1 or fill) end
local FONT_SLOT, FONT_N, CUR_FONT = {}, 9, nil
local function setfont(sz, bold)
  local key = sz * 2 + (bold and 1 or 0); local slot = FONT_SLOT[key]
  if not slot then
    FONT_N = FONT_N + 1; if FONT_N > 120 then FONT_N = 10; FONT_SLOT = {}; CUR_FONT = nil end
    slot = FONT_N; FONT_SLOT[key] = slot; gfx.setfont(slot, "Arial", sz, bold and "b" or ""); CUR_FONT = slot
  elseif CUR_FONT ~= slot then gfx.setfont(slot); CUR_FONT = slot end
end
function VIS.vmeter(x, y, w, h, val)                               -- dB -48 .. 0, du bas vers le haut
  rect(x, y, w, h, .055, .06, .07, 1, 1)
  local db = 20 * math.log(math.max(0.00001, val), 10)
  local ratio = math.max(0, math.min(1, (db + 48) / 48))
  if ratio > 0 then
    local mr, mg, mb = .20, .82, .42
    if ratio > .82 then mr, mg, mb = .95, .30, .20 elseif ratio > .62 then mr, mg, mb = .95, .70, .20 end
    local hh = (h - 2) * ratio
    rect(x + 1, y + h - 1 - hh, w - 2, hh, mr, mg, mb, .95, 1)
  end
end
local function text(x, y, str, size, r, g, b, bold)
  setfont(math.max(7, math.floor(size)), bold); setc_hi(r, g, b, 1); gfx.x = x; gfx.y = y; gfx.drawstr(tostring(str))
end

-- 27 nov. : SENDS VERS LES AUX, publies par le Launchpad (gmem 6098 = 1re piste aux, 6099 = nombre,
-- 6100 + (L-1)*8 + (a-1) = send du looper : > 0 ouvert, < 0 ferme (niveau garde), 0 = pas d'envoi ; 6228 + ... = aux -> looper).
-- Une pastille par aux, en colonne a droite de la ligne (apres le VU de sortie), les unes au-dessus des autres : nom de la piste aux + niveau ; < devant le nom (cadre orange) = l'aux revient dans ce looper.
-- Souris : clic = ouvrir / fermer, glisser a gauche / a droite = niveau, clic droit = aux -> ce looper (on / off).
VIS.AUXN = { t = -10, n = {} }
-- 30 nov. : nom de l'EFFET de la piste aux (1er effet actif ; dans un container : son 1er effet) ; sans effet = nom de la piste
function VIS.fx_clean(n)
  n = (n or ""):gsub("^%u+%d?i?:%s*", "")                           -- "VST3: ", "JS: ", "CLAP: "...
  n = n:gsub("%s*%b()%s*$", ""):gsub("^.*[/\\]", ""):gsub("%.jsfx$", ""):gsub("^%-+", "")
  return (n:gsub("^%s+", ""):gsub("%s+$", ""))
end
function VIS.track_fx_name(tr)
  if not reaper.TrackFX_GetCount then return nil end
  local n = reaper.TrackFX_GetCount(tr)
  for f = 0, n - 1 do
    if reaper.TrackFX_GetEnabled(tr, f) then
      local _, nm = reaper.TrackFX_GetFXName(tr, f, "")
      local ok, cc = false, nil
      if reaper.TrackFX_GetNamedConfigParm then ok, cc = reaper.TrackFX_GetNamedConfigParm(tr, f, "container_count") end
      if ok and tonumber(cc) and tonumber(cc) > 0 then
        local ok2, ci = reaper.TrackFX_GetNamedConfigParm(tr, f, "container_item.0")
        if ok2 and tonumber(ci) then local _, n2 = reaper.TrackFX_GetFXName(tr, tonumber(ci), ""); nm = n2 end
      end
      nm = VIS.fx_clean(nm); if nm ~= "" then return nm end
    end
  end
end
function VIS.aux_names(now_t)
  local A = VIS.AUXN
  if now_t - A.t < 1 then return A.n end
  A.t = now_t
  local first, cnt = math.floor(read(6098, 0) + .5), math.floor(read(6099, 0) + .5)
  for a = 1, 8 do A.n[a] = nil end
  for a = 1, math.min(8, cnt) do
    local tr = first > 0 and reaper.GetTrack(0, first + a - 2)
    local nm = tr and VIS.track_fx_name(tr) or ""
    if nm == "" and tr then local _, n = reaper.GetTrackName(tr); nm = (n or ""):gsub("^%s+", ""):gsub("%s+$", "") end
    if nm == "" or nm:match("^Track %d+$") or nm:match("^Piste %d+$") then nm = "Send " .. a end
    A.n[a] = nm
  end
  return A.n
end
-- 9 dec. : COURBE DE FADER des envois (comme une console) : position 0..1 = racine cubique du niveau (1/2 course = -18 dB) ;
-- valeur affichee en dB (avant : % du niveau, illisible)
function VIS.fpos(amp) return math.max(0, math.min(1, amp)) ^ (1 / 3) end
function VIS.famp(p) p = math.max(0, math.min(1, p)); return p * p * p end
function VIS.dbtxt(amp)
  if amp <= 0.00001 then return "-inf" end
  local d = 20 * math.log(amp, 10)
  if math.abs(d) < 0.5 then return "0 dB" end
  return string.format("%d dB", math.floor(d + 0.5))
end
function VIS.aux_badges(i, ds, bx, by0, bw, bht)
  local names = VIS.aux_names(reaper.time_precise())
  local R = VIS.R[i]; R.ab = {}
  local n = #names
  if n == 0 or bw <= 0 then return end
  local gap = 2
  local bh = math.floor((bht - gap * (n - 1)) / n)               -- les n sends les uns au-dessus des autres, sur toute la hauteur
  if bh < 6 then return end
  local bf = math.max(8, math.min(15, bh - 3))
  setfont(bf, false)
  local vs = VIS.s; VIS.s = 1                                     -- les pastilles gardent leur couleur (Out Vol baisse = grise ailleurs)
  for a = 1, n do
    local v = read(6100 + (ds - 1) * 8 + (a - 1), 0)
    local rx = read(6228 + (ds - 1) * 8 + (a - 1), 0) > .5
    local lvl = math.abs(v)
    local by = by0 + (a - 1) * (bh + gap)
    local pct = (v == 0) and "-" or VIS.dbtxt(lvl)
    local nm = (rx and "<" or "") .. a .. " " .. (names[a] or ("Send " .. a))   -- 30 nov. : nom de l'effet de l'aux
    while #nm > 1 and gfx.measurestr(nm .. " " .. pct) > bw - 8 do nm = nm:sub(1, -2) end
    if v > 0 then rect(bx, by, bw, bh, .10, .42, .48, .92, 1); rect(bx, by + bh - 3, bw * VIS.fpos(lvl), 3, .35, .95, 1, 1, 1)
    else rect(bx, by, bw, bh, .12, .12, .14, .80, 1) end
    if rx then rect(bx, by, bw, bh, .98, .70, .25, 1, 0) end
    local th = select(2, gfx.measurestr("A"))
    local ty = by + math.max(0, math.floor((bh - 3 - th) / 2))
    local cr, cg, cb = v > 0 and .90 or .55, v > 0 and 1 or .57, v > 0 and 1 or .62
    text(bx + 4, ty, nm, bf, cr, cg, cb, false)
    text(bx + bw - 4 - gfx.measurestr(pct), ty, pct, bf, cr, cg, cb, false)
    R.ab[#R.ab + 1] = { x = bx, y = by, w = bw, h = bh, a = a, v = v }
  end
  VIS.s = vs
end
-- 27 nov. : FX D'INSERT du looper (slots 1..4 des containers, masque gmem 6030+L publie par le Launchpad) : petits carres
-- « FX n » empiles, roses = actif ; clic = active / coupe le slot (commande fxg_ : le groupe du looper suit, comme le pad d'effet).
function VIS.ins_badges(i, ds, bx, by0, bw, bht)
  local R = VIS.R[i]; R.fb = {}
  local n, gap = 4, 2
  local bh = math.floor((bht - gap * (n - 1)) / n)
  if bh < 6 or bw <= 0 then return end
  local sq = math.min(bh, bw)
  local bf = math.max(7, math.min(12, sq - 4))
  local mask = math.floor(read(DASH_BASE, 30 + ds) + .5)
  local vs = VIS.s; VIS.s = 1
  setfont(bf, false)
  for k = 1, n do
    local on = (mask >> (k - 1)) & 1 == 1
    local by = by0 + (k - 1) * (bh + gap) + math.floor((bh - sq) / 2)
    local x0 = bx + math.floor((bw - sq) / 2)
    if on then rect(x0, by, sq, sq, .98, .45, .78, .95, 1) else rect(x0, by, sq, sq, .14, .12, .15, .85, 1); rect(x0, by, sq, sq, .45, .32, .42, 1, 0) end
    local lb, f2 = "FX" .. k, bf
    setfont(f2, false)
    while f2 > 7 and gfx.measurestr(lb) > sq - 3 do f2 = f2 - 1; setfont(f2, false) end
    if gfx.measurestr(lb) > sq - 2 then lb = tostring(k) end              -- carre trop petit : juste le numero
    local tw, th = gfx.measurestr(lb)
    text(x0 + math.floor((sq - tw) / 2), by + math.floor((sq - th) / 2), lb, f2, on and .12 or .70, on and .05 or .55, on and .10 or .66, false)
    R.fb[#R.fb + 1] = { x = x0, y = by, w = sq, h = sq, slot = k }
  end
  VIS.s = vs
end

-- 30 nov. : COLONNE DES ENTREES (pistes 2..9 = IN1..IN8), a gauche des loopers. Ce sont les 8 ENTREES du projet, pas ce
-- qui entre dans un looper : colonne a part (titre « ENTREES », cadre vert), cartes plus basses que les lignes des loopers et
-- serrees en haut (IN n n'est pas en face de L n), destination ecrite « -> L1 L3 ». Par carte : VU de la piste, nom, OUVERT /
-- MUTE (sortie vers le parent coupee, comme l'appui long du Launchpad, gmem 6050+k), slots FX 1..4 (6040+k), sends 1..4
-- (6164+(k-1)*8+(a-1)) ; cadre jaune = entree selectionnee (6062). Souris : clic sur le nom = selectionner l'entree (source FX),
-- clic sur OUVERT / MUTE = bascule, clic sur un FX = on / off, clic sur un send = ouvrir / fermer, glisser = niveau.
VIS.IN = { n = 8, first = 2, cards = {}, names = {}, nt = -10 }
function VIS.notes(i)
  local nb = 150000 + i * 3000
  local nc = VIS.NR[i]
  local cnt = read(nb, 0)
  if nc and nc.c == cnt then return nc end
  nc = { c = cnt, n = math.max(0, math.min(600, math.floor(read(nb, 1) + .5))), L = read(nb, 2), lo = 127, hi = 0, s = {}, d = {}, k = {}, v = {} }
  for j = 0, nc.n - 1 do
    local o = 8 + j * 4
    nc.s[j], nc.d[j], nc.v[j] = read(nb, o), read(nb, o + 1), read(nb, o + 3)
    local k = math.floor(read(nb, o + 2) + .5); nc.k[j] = k
    if k < nc.lo then nc.lo = k end; if k > nc.hi then nc.hi = k end
  end
  VIS.NR[i] = nc
  return nc
end
function VIS.in_names(now_t)
  local I = VIS.IN
  if now_t - I.nt < 1 then return I.names end
  I.nt = now_t
  for k = 1, I.n do
    local tr = reaper.GetTrack(0, I.first + k - 2)
    local nm = ""
    if tr then local _, n = reaper.GetTrackName(tr); nm = (n or ""):gsub("^%s+", ""):gsub("%s+$", "") end
    if nm:match("^Track %d+$") or nm:match("^Piste %d+$") then nm = "" end
    I.names[k] = tr and nm or nil
  end
  return I.names
end
function VIS.inputs(x, y, w, h, now_t)
  local I = VIS.IN; I.cards = {}
  VIS.s = 1
  local names = VIS.in_names(now_t)
  local aux = VIS.aux_names(now_t)
  local na = #aux
  rect(x, y, w, h, .045, .075, .055, 1, 1)
  rect(x, y, w, h, .25, .62, .35, 1, 0)                             -- cadre vert : c'est un autre monde que les loopers
  text(x + 8, y + 5, "ENTREES", 13, .45, .92, .55, true)
  setfont(10, false); text(x + 8 + gfx.measurestr("ENTREES ") + 18, y + 7, "(pistes " .. I.first .. "-" .. (I.first + I.n - 1) .. ")", 10, .40, .60, .45, false)
  local top, gap = y + 26, 6
  local chh = math.floor(math.min(62, (h - 30 - gap * (I.n - 1)) / I.n))   -- cartes plus basses que les lignes des loopers
  if chh < 22 then return end
  local selk = math.floor(read(6062, 0) + .5)
  for k = 1, I.n do
    local cy = top + (k - 1) * (chh + gap)
    local cx, cw = x + 6, w - 12
    local tr = reaper.GetTrack(0, I.first + k - 2)
    if not names[k] and not tr then
      rect(cx, cy, cw, chh, .07, .08, .075, 1, 1); text(cx + 6, cy + 3, "IN" .. k .. "  (pas de piste)", 10, .40, .45, .42, false)
    else
      local mute = read(DASH_BASE, 50 + k) > .5
      local fxm = math.floor(read(DASH_BASE, 40 + k) + .5)
      local dst = {}
      for L = 1, 8 do if (math.floor(read(DASH_BASE, 10 + L) + .5) >> (k - 1)) & 1 == 1 then dst[#dst + 1] = "L" .. L end end
      local midi = read(129900 + k, 0) > .5                          -- 30 nov. : entree en mode MIDI = carte bleue
      if midi then rect(cx, cy, cw, chh, .05, .10, .22, 1, 1); rect(cx, cy, cw, chh, .25, .55, 1, 1, 0)
      else rect(cx, cy, cw, chh, mute and .07 or .08, mute and .08 or .13, mute and .13 or .09, 1, 1) end
      if k == selk then rect(cx - 1, cy - 1, cw + 2, chh + 2, .98, .83, .22, 1, 0); rect(cx - 2, cy - 2, cw + 4, chh + 4, .98, .83, .22, .5, 0) end
      -- VU de la piste d'entree (pic, avant le mute vers le parent)
      local pk = 0
      if tr and reaper.Track_GetPeakInfo then pk = math.max(reaper.Track_GetPeakInfo(tr, 0) or 0, reaper.Track_GetPeakInfo(tr, 1) or 0) end
      VIS.vmeter(cx + 2, cy + 2, 5, chh - 4, pk)
      local fs = math.max(9, math.min(12, math.floor(chh * .28)))
      local line1 = cy + 2
      -- pastille « INk » verte, puis nom
      setfont(fs, true); local lb = "IN" .. k; local lw = gfx.measurestr(lb) + 8
      if midi then rect(cx + 10, line1, lw, fs + 4, .20, .45, .95, 1, 1) else rect(cx + 10, line1, lw, fs + 4, .16, .55, .26, 1, 1) end
      text(cx + 14, line1 + 2, lb, fs, .92, 1, .92, true)
      -- OUVERT / MUTE a droite
      setfont(fs - 1, true)
      local ms = mute and "MUTE" or "OUVERT"; local mw = gfx.measurestr(ms) + 10
      local mx0 = cx + cw - mw - 2
      if mute then rect(mx0, line1, mw, fs + 4, .18, .36, 1, 1, 1) else rect(mx0, line1, mw, fs + 4, .12, .40, .20, 1, 1) end
      text(mx0 + 5, line1 + 3, ms, fs - 1, 1, 1, 1, true)
      I.cards[#I.cards + 1] = { k = k, kind = "inmute", x = mx0, y = line1, w = mw, h = fs + 4 }
      -- 30 nov. (soir) : mode AUDIO / MIDI de l'entree (ce qui entre dans les loopers) ; clic = bascule
      local ml = midi and "MIDI" or "AUDIO"; local mlw = gfx.measurestr(ml) + 10
      mx0 = mx0 - mlw - 4
      if midi then rect(mx0, line1, mlw, fs + 4, .30, .62, 1, 1, 1) else rect(mx0, line1, mlw, fs + 4, .10, .22, .14, 1, 1); rect(mx0, line1, mlw, fs + 4, .30, .55, .36, 1, 0) end
      text(mx0 + 5, line1 + 3, ml, fs - 1, midi and .10 or .80, midi and .06 or .92, midi and .02 or .82, true)
      I.cards[#I.cards + 1] = { k = k, kind = "inmode", x = mx0, y = line1, w = mlw, h = fs + 4 }
      -- nom de la piste (coupe a la place restante)
      local nx = cx + 14 + lw; local room = mx0 - nx - 6
      local nm = names[k] or ""
      setfont(fs, false)
      while #nm > 0 and gfx.measurestr(nm) > room do nm = nm:sub(1, -2) end
      text(nx, line1 + 2, nm, fs, .80, .88, .82, false)
      I.cards[#I.cards + 1] = { k = k, kind = "insel", x = cx, y = cy, w = mx0 - cx, h = fs + 6 }
      -- ligne 2 : destination
      local line2 = line1 + fs + 6
      local ds = "-> " .. (#dst > 0 and table.concat(dst, " ") or "aucun looper")
      setfont(fs - 1, false)
      text(cx + 10, line2, ds, fs - 1, #dst > 0 and .98 or .50, #dst > 0 and .85 or .52, #dst > 0 and .40 or .50, #dst > 0)
      -- ligne 3 (ou suite de la ligne 2 si la carte est basse) : FX 1..4 puis sends
      local sq = math.max(10, math.min(18, chh - (line2 - cy) - (fs + 2) - 4))
      local ry = cy + chh - sq - 3
      local rx = cx + 10
      if ry < line2 + fs then                                           -- carte basse : carres a droite de la destination
        ry = line2 - 1; sq = math.max(9, fs + 1); rx = cx + 14 + gfx.measurestr(ds) + 8
      end
      setfont(math.max(7, sq - 6), false)
      text(rx, ry + (sq - select(2, gfx.measurestr("FX"))) / 2, "FX", math.max(7, sq - 6), .85, .55, .75, false)   -- slots FX de l'entree
      rx = rx + gfx.measurestr("FX") + 3
      for sl = 1, 4 do
        local on = (fxm >> (sl - 1)) & 1 == 1
        local bx = rx + (sl - 1) * (sq + 2)
        if on then rect(bx, ry, sq, sq, .98, .45, .78, .95, 1) else rect(bx, ry, sq, sq, .14, .12, .15, .85, 1); rect(bx, ry, sq, sq, .45, .32, .42, 1, 0) end
        local tw, th = gfx.measurestr(tostring(sl)); text(bx + (sq - tw) / 2, ry + (sq - th) / 2, sl, math.max(7, sq - 6), on and .12 or .70, on and .05 or .55, on and .10 or .66, false)
        I.cards[#I.cards + 1] = { k = k, kind = "infx", slot = sl, x = bx, y = ry, w = sq, h = sq }
      end
      local sx0 = rx + 4 * (sq + 2) + 8
      local swd = math.floor(math.max(sq, math.min(46, (cx + cw - 4 - sx0 - 2 * math.max(0, na - 1)) / math.max(1, na))))
      for a = 1, na do
        local v = read(6164 + (k - 1) * 8 + (a - 1), 0)
        local bx = sx0 + (a - 1) * (swd + 2)
        if bx + swd > cx + cw - 2 then break end
        if v > 0 then rect(bx, ry, swd, sq, .10, .42, .48, .92, 1); rect(bx, ry + sq - 2, swd * VIS.fpos(math.abs(v)), 2, .35, .95, 1, 1, 1)
        else rect(bx, ry, swd, sq, .12, .12, .14, .80, 1); rect(bx, ry, swd, sq, .30, .36, .38, 1, 0) end
        local lbs = aux[a] or ("S" .. a)
        local f2 = math.max(7, sq - 6); setfont(f2, false)
        while #lbs > 1 and gfx.measurestr(lbs) > swd - 3 do lbs = lbs:sub(1, -2) end
        local tw, th = gfx.measurestr(lbs)
        text(bx + (swd - tw) / 2, ry + (sq - th) / 2, lbs, f2, v > 0 and .90 or .55, v > 0 and 1 or .57, v > 0 and 1 or .62, false)
        I.cards[#I.cards + 1] = { k = k, kind = "inaux", a = a, v = v, x = bx, y = ry, w = swd, h = sq }
      end
    end
  end
end
function VIS.in_hit(mx, my)
  for _, c in ipairs(VIS.IN.cards) do
    if c.kind ~= "insel" and mx >= c.x and mx < c.x + c.w and my >= c.y and my < c.y + c.h then return c end
  end
  for _, c in ipairs(VIS.IN.cards) do
    if c.kind == "insel" and mx >= c.x and mx < c.x + c.w and my >= c.y and my < c.y + c.h then return c end
  end
end

-- Fenetre : position / taille / dock memorises (comme le 8 Looper Panel)
local DOCK = {t = 0, sig = ""}
local function win_init()
  local function ld(k, d) return tonumber(reaper.GetExtState(EXT, k)) or d end
  local w, h = ld("w", 1400), ld("h", 820)
  if w < 300 then w = 1400 end; if h < 200 then h = 820 end
  gfx.init("Dripsody 8 Waves", w, h, ld("dock", 0), ld("x", 100), ld("y", 100))
end
local function win_save()
  local t = reaper.time_precise(); if t - DOCK.t < 1 then return end; DOCK.t = t
  local d, x, y, w, h = gfx.dock(-1, 0, 0, 0, 0); d = math.floor(d or 0)
  local sig = d .. "," .. x .. "," .. y .. "," .. w .. "," .. h; if sig == DOCK.sig then return end; DOCK.sig = sig
  reaper.SetExtState(EXT, "dock", tostring(d), true)
  if (d & 1) == 0 then
    reaper.SetExtState(EXT, "x", tostring(math.floor(x)), true); reaper.SetExtState(EXT, "y", tostring(math.floor(y)), true)
    reaper.SetExtState(EXT, "w", tostring(math.floor(w)), true); reaper.SetExtState(EXT, "h", tostring(math.floor(h)), true)
  end
end

-- 9 dec. : fractions de la quantisation In / Out (comme CU.FRAC du Twister ; 0 = Free)
function VIS.hash(a) local v = math.sin(a * 12.9898 + 78.233) * 43758.5453; return v - math.floor(v) end
function VIS.metal(wx, wy, ww, wh)
  if ww < 4 or wh < 4 then return end
  local pi2 = math.pi * 2
  for y = 0, wh - 1 do
    local t = y / wh
    local sheen = .5 + .5 * math.cos((t - .22) * pi2)                  -- reflet large vers le haut
    local sheen2 = math.max(0, math.cos((t - .78) * pi2 * 1.6)) * .5    -- 2e reflet plus etroit vers le bas
    local a = .045 + .07 * sheen + .05 * sheen2 + .035 * VIS.hash(y)
    local g = .70 + .12 * sheen
    gfx.set(g, g + .01, g + .03, a)
    gfx.line(wx, wy + y, wx + ww - 1, wy + y)
  end
  -- traits de brossage : courts segments horizontaux un peu plus clairs (positions fixes)
  local n = math.floor(ww * wh / 900)
  for k = 1, n do
    local yy = math.floor(VIS.hash(k * 3.1) * wh)
    local x0 = math.floor(VIS.hash(k * 7.7) * ww)
    local ln = math.floor(ww * (.05 + .2 * VIS.hash(k * 5.3)))
    gfx.set(.92, .93, .95, .05 + .05 * VIS.hash(k * 9.1))
    gfx.line(wx + x0, wy + yy, wx + math.min(ww - 1, x0 + ln), wy + yy)
  end
end
VIS.QFRAC = { [0] = "Free", "1/2", "1/3", "1/4", "1/6", "1/8", "1/12", "1/16", "1/32", "1/64" }
-- 9 dec. : 2e source de la quantisation In / Out = le reglage « Loop Quantize » lu dans le looper de REAPER (si gmem +25 reste a 0 :
-- JSFX plus ancien...). Pistes scannees toutes les 3 s, index des parametres gardes par effet (GUID). Diag : Dripsody_8waves_diag.txt
VIS.QFX, VIS.QPI, VIS.qscan_t, VIS.qdiag_t, VIS.qdiag_s = {}, {}, -10, -10, ""
function VIS.qscan(now_t)
  if now_t - VIS.qscan_t < 3 or not reaper.TrackFX_GetParamName then return end
  VIS.qscan_t = now_t
  local m = {}
  for t = 0, reaper.CountTracks(0) - 1 do
    local tr = reaper.GetTrack(0, t)
    for f = 0, reaper.TrackFX_GetCount(tr) - 1 do
      local _, nm = reaper.TrackFX_GetFXName(tr, f, ""); nm = (nm or ""):lower()
      if (nm:find("nowundo", 1, true) or nm:find("dripsody looper", 1, true)) and not nm:find("drop", 1, true) then
        local g = reaper.TrackFX_GetFXGUID and reaper.TrackFX_GetFXGUID(tr, f) or (t .. ":" .. f)
        local pi = VIS.QPI[g]
        if not pi then
          pi = {}
          for k = 0, reaper.TrackFX_GetNumParams(tr, f) - 1 do
            local _, pn = reaper.TrackFX_GetParamName(tr, f, k, "")
            if pn == "Loop Quantize" then pi.q = k elseif pn == "Looper ID (0=Auto)" then pi.id = k end
          end
          VIS.QPI[g] = pi
        end
        if pi.q then
          local id = pi.id and math.floor(reaper.TrackFX_GetParam(tr, f, pi.id) + .5) or 0
          if id < 1 then id = 1 end
          if not m[id] then m[id] = { tr = tr, fx = f, q = pi.q } end
        end
      end
    end
  end
  VIS.QFX = m
end
-- quantisation In / Out du looper i (0 = Free) : gmem +25 sinon le reglage du looper ; garde les 2 pour le diag
function VIS.qval(i, gb, now_t)
  local g = math.floor(read(gb, 25) + .5)
  local e, sv = VIS.QFX[i + 1], -1
  if e and reaper.ValidatePtr2(0, e.tr, "MediaTrack*") then sv = math.floor((reaper.TrackFX_GetParam(e.tr, e.fx, e.q) or 0) + .5) end
  VIS.qd = VIS.qd or {}; VIS.qd[i + 1] = g .. " / " .. sv
  if g >= 1 then return g end
  return sv >= 1 and sv or 0
end
function VIS.qdiag(now_t)
  if not VIS.qd or now_t - VIS.qdiag_t < 2 then return end
  local s = ""
  for k = 1, 8 do s = s .. "looper " .. k .. " : gmem+25 / reglage Loop Quantize = " .. (VIS.qd[k] or "-") .. "\n" end
  if s == VIS.qdiag_s and now_t - VIS.qdiag_t < 10 then return end
  VIS.qdiag_t, VIS.qdiag_s = now_t, s
  local fh = io.open(reaper.GetResourcePath() .. "/Dripsody_8waves_diag.txt", "w")
  if fh then fh:write("8Waves 9dec-q2 (" .. os.date() .. ")\n(-1 = looper introuvable dans REAPER ; 0 = Free)\n" .. s); fh:close() end
end
local function draw_row(i, x, y, w, h, now_t, s)
  VIS.s = 1
  local base0 = 1000 + i * 600
  local ap = math.floor(read(base0, 42) + .5)
  local alive = read(base0, 0) > 0 and (now_t - read(130, i)) <= 3.0 and ap >= 1 and ap <= 3
  local hue = math.floor(read(160, i) + .5); if hue < 1 or hue > 8 then hue = (i % 8) + 1 end
  local hc = HUES[hue]
  local fs = math.max(8, math.min(13, h * .16))                    -- taille du texte suit la hauteur de la ligne
  if not alive then
    rect(x, y, w, h, .06 + hc[1] * .07, .06 + hc[2] * .07, .07 + hc[3] * .07, 1, 1)
    rect(x, y, w, h, hc[1] * .30 + .08, hc[2] * .30 + .08, hc[3] * .30 + .09, 1, 0)
    text(x + 6, y + 4, "LOOPER " .. (i + 1) .. "   INACTIF", fs, hc[1] * .55 + .10, hc[2] * .55 + .10, hc[3] * .55 + .10, true)
    VIS.R[i] = nil
    return
  end
  local p = ap - 1; local gb = base0 + p * 200
  local alias = read(gb, 1); if alias < 1 then alias = i + 1 end
  local state = math.floor(read(gb, 2) + .5)
  local length, ls, lw = read(gb, 46), read(gb, 44), read(gb, 45)
  local sy_pos, sy_id, sy_len, sy_live = read(gb, 182), math.floor(read(gb, 183) + .5), read(gb, 184), read(gb, 185) > .5
  if length <= 0 then sy_pos = -1 end
  if length <= 0 then length, ls, lw = NU_IO(gb, 46), NU_IO(gb, 44), NU_IO(gb, 45) end   -- 27 nov. : looper vide = In / Out pre-regles (fenetre fictive)
  local st_col = STATE_COL[state] or {.035, .035, .04}
  local is_stop = STATE_COL[state] == nil
  local muted = read(gb, 199) > .5                                 -- mute du looper
  VIS.s = VIS.sat(read(gb, 22), muted)                             -- saturation de tout le cadre selon le volume de sortie
  local slicer_on, cloud_on = read(gb, 8) == 1, read(gb, 24) > .5
  -- selection / groupe : teinte legere de tout le fond (couleur du groupe, sinon jaune si selectionne) + cadre
  local ds_i = math.floor(alias + .5); if ds_i < 1 or ds_i > 8 then ds_i = i + 1 end
  local gc = GROUP_RGB[math.floor(read(DASH_BASE, ds_i) + .5)]
  local is_sel = (SEL_LOOPER == ds_i)
  local tc = gc or (is_sel and {.98, .83, .22}) or nil
  local tk = (gc and is_sel) and .24 or .17                       -- groupe + selection : un peu plus soutenu

  -- fond de la ligne (teinte du looper) et fond de la forme d'onde (gris clair a l'arret, comme le panneau)
  if is_stop then rect(x, y, w, h, .07 + hc[1] * .07, .07 + hc[2] * .07, .08 + hc[3] * .07, 1, 1)
  else rect(x, y, w, h, .075 + hc[1] * .13, .075 + hc[2] * .13, .085 + hc[3] * .13, 1, 1) end
  local VW = math.max(4, math.min(8, math.floor(h * .07)))       -- VU d'entree (avant) / de sortie (apres)
  local AW = (read(6099, 0) >= 1) and math.floor(math.max(80, math.min(140, w * .09))) or 0   -- 27 nov. : colonne des SENDS (aux), a droite
  local FW = math.floor(math.max(30, math.min(42, w * .03)))                                  -- 27 nov. : colonne des FX d'insert, juste avant
  local wx, wy, ww, wh = x + 6 + VW, y + 3, w - 12 - 2 * VW - (AW > 0 and AW + 4 or 0) - FW - 4, h - 6
  local vs = VIS.s; VIS.s = 1; VIS.vmeter(x + 5, wy, VW, wh, read(gb, 172)); VIS.s = vs; VIS.vmeter(wx + ww + 4, wy, VW, wh, read(gb, 173))
  -- fond de la forme d'onde teinte de la couleur du looper : a l'arret, et un peu plus sombre en lecture (la forme d'onde ressort)
  local wbg = is_stop and {.05 + hc[1] * .10, .05 + hc[2] * .10, .06 + hc[3] * .10} or {.035 + hc[1] * .11, .035 + hc[2] * .11, .042 + hc[3] * .11}
  rect(wx, wy, ww, wh, wbg[1], wbg[2], wbg[3], 1, 1)
  -- geometrie de la ligne pour la souris (frame suivante) ; zone des grains en echantillons (+178 / +179 = % de la longueur)
  VIS.R[i] = { ds = ds_i, x = x, y = y, w = w, h = h, wx = wx, wy = wy, ww = ww, wh = wh, gb = gb, len = length, ls = ls, lw = lw,
               cloud = cloud_on and length > 0 and lw > 0, z0 = read(gb, 178) * .01 * length, z1 = read(gb, 179) * .01 * length }
  if tc then
    rect(x, y, w, h, tc[1], tc[2], tc[3], tk, 1)                    -- voile de la couleur du groupe / de la selection
    if length > 0 and lw > 0 then                                    -- ... sauf hors de In / Out : fond normal (non selectionne)
      local ix = wx + math.max(0, math.min(1, ls / length)) * ww
      local ox = wx + math.max(0, math.min(1, math.min(ls + lw, length) / length)) * ww
      local br, bg, bb = wbg[1], wbg[2], wbg[3]
      if ix - wx >= 1 then rect(wx, wy, ix - wx, wh, br, bg, bb, 1, 1) end
      if wx + ww - ox >= 1 then rect(ox, wy, wx + ww - ox, wh, br, bg, bb, 1, 1) end
    end
  end
  rect(x, y, 4, h, is_stop and hc[1] * DIM or hc[1], is_stop and hc[2] * DIM or hc[2], is_stop and hc[3] * DIM or hc[3], 1, 1)   -- liseré couleur du looper
  if slicer_on then rect(wx - 1, wy - 1, ww + 2, wh + 2, .96, .78, .12, 1, 0) end
  if cloud_on then rect(wx - 2, wy - 2, ww + 4, wh + 4, .35, .70, 1, 1, 0) end

  -- 9 dec. : DUB D (brut, gmem +159) : fond de la forme d'onde finement hachure en diagonale (lisible sans texte en plus)
  -- 9 dec. (2) : dub D = fond METAL BROSSE gris (au lieu des hachures) : une ligne par pixel, reflet doux en haut et plus bas,
  -- grain fixe (meme dessin a chaque image : hasard tire du numero de ligne), quelques traits de brossage plus clairs
  if read(gb, 159) > .5 then VIS.metal(wx, wy, ww, wh) end

  local wc = (state == 2) and {.20, .82, .38} or st_col
  if cloud_on and state == 2 then wc = {.35, .70, 1} end
  if state == 5 then wc = (read(114000, i * 3 + p) > 1.5) and {.96, .56, .16} or {.20, .82, .38} end   -- 7 dec. : Auto-Replace = vert (rien n'entre) / orange (ca enregistre)
  if is_stop then wc = {hc[1] * .55, hc[2] * .55, hc[3] * .55} end

  -- forme d'onde : 100 points publies par le looper, interpoles sur toute la largeur (colonnes de 2 px)
  local wv = WV_CACHE[i]
  if not wv or wv.g ~= gb or now_t - wv.t > .05 then
    wv = wv or {a = {}}; wv.t = now_t; wv.g = gb
    for k = 0, 99 do wv.a[k] = math.min(1, read(gb, 50 + k)) end
    WV_CACHE[i] = wv
  end
  local a, mid, amp = wv.a, wy + wh * .5, wh * .46
  setc(wc[1], wc[2], wc[3], .95)
  local step = 2
  for px = 0, ww - 1, step do
    local f = px / ww * 99; local k = math.floor(f); local t = f - k
    local v = a[k] * (1 - t) + (a[math.min(99, k + 1)] or 0) * t
    local hh = v * amp
    if hh >= .5 then gfx.rect(wx + px, mid - hh, step - .5, hh * 2, 1) end
  end

  -- zone des grains du Cloud (+178 / +179 en % de la longueur), repliee dans la fenetre In/Out.
  -- Peinte PAR-DESSUS la forme d'onde (pleine largeur, elle la recouvrirait sinon) : voile bleu + bords
  if cloud_on and not is_stop and length > 0 then
    local z0, z1 = read(gb, 178) * .01 * length, read(gb, 179) * .01 * length
    local wl = math.max(1, lw)
    local function band(a, b)
      local x0 = wx + math.max(0, math.min(1, a / length)) * ww; local x1 = wx + math.max(0, math.min(1, b / length)) * ww
      if x1 - x0 >= 1 then
        setc(.35, .70, 1, .28); gfx.rect(x0, wy, x1 - x0, wh, 1)
        local bh = math.max(3, math.floor(wh * .06))                 -- barres pleines haut / bas : visibles quoi qu'il arrive
        setc(.40, .75, 1, 1); gfx.rect(x0, wy, x1 - x0, bh, 1); gfx.rect(x0, wy + wh - bh, x1 - x0, bh, 1)
        setc(.60, .85, 1, 1); gfx.line(x0, wy, x0, wy + wh); gfx.line(x1, wy, x1, wy + wh) end
    end
    if z1 > z0 then
      if z1 - z0 >= wl then band(ls, ls + wl)
      else local a = z0 - ls; a = a - math.floor(a / wl) * wl; local b = a + (z1 - z0)
        if b <= wl then band(ls + a, ls + b) else band(ls + a, ls + wl); band(ls, ls + b - wl) end end
    end
  end

  -- 30 nov. : PIANO ROLL : notes MIDI de la couche jouee (publiees par le looper en 150000 + looper*3000), en bleu par-dessus la
  -- forme d'onde ; hauteur = note (plage de la boucle, 1 octave mini) ; une note qui sonne (rejouee) s'allume en blanc
  local nc = VIS.notes(i)
  if nc.n > 0 and length > 0 and math.abs(nc.L - length) < 2 then
    local lo, hi = nc.lo, nc.hi
    if hi - lo < 11 then local c = math.floor((lo + hi) / 2); lo, hi = c - 6, c + 5 end
    lo, hi = lo - 1, hi + 1
    local rh = wh / (hi - lo + 1)
    local bh = math.max(3, math.min(rh - 1, 10))
    local nb = 150000 + i * 3000
    local function bar(a, b, yy, on)
      local x0 = wx + math.max(0, math.min(1, a / length)) * ww; local x1 = wx + math.max(0, math.min(1, b / length)) * ww
      local bw = math.max(2, x1 - x0)
      gfx.set(0, 0, 0, .65); gfx.rect(x0 - 1, yy - 1, bw + 2, bh + 2, 1)   -- contour sombre : lisible sur la forme d'onde
      if on then setc_hi(1, 1, 1, 1) else setc(.35, .68, 1, 1) end
      gfx.rect(x0, yy, bw, bh, 1)
    end
    for j = 0, nc.n - 1 do
      local k = nc.k[j]
      local yy = wy + wh - (k - lo + 1) * rh + (rh - bh) / 2
      local on = nc.v[j] >= 1000                                 -- c'est cette note-la qui sonne (pas toutes celles de meme hauteur)
      local a, b = nc.s[j], nc.s[j] + nc.d[j]
      if b <= length then bar(a, b, yy, on) else bar(a, length, yy, on); bar(0, b - length, yy, on) end
    end
  end

  -- parties exclues de In / Out : grisees (voile par-dessus la forme d'onde)
  if length > 0 and lw > 0 then
    local gx0 = wx + math.max(0, math.min(1, ls / length)) * ww
    local gx1 = wx + math.max(0, math.min(1, math.min(ls + lw, length) / length)) * ww
    if gx0 - wx >= 1 then rect(wx, wy, gx0 - wx, wh, .13, .13, .15, .72, 1) end
    if wx + ww - gx1 >= 1 then rect(gx1, wy, wx + ww - gx1, wh, .13, .13, .15, .72, 1) end
  end
  if length > 0 and lw > 0 then
    -- slices (jaune), comme le panneau : seulement si l'analyse correspond a la fenetre In/Out actuelle
    local sb = SLICE_GMEM_BASE + ((i * 3) + p) * SLICE_GMEM_STRIDE
    local sc = SL_CACHE[i]
    if not sc or sc.sb ~= sb or now_t - sc.t > .1 then
      sc = sc or {r = {}}; sc.t = now_t; sc.sb = sb
      sc.n = math.max(0, math.min(SLICE_GMEM_MAX, math.floor(read(sb, 0) + .5))); sc.es = read(sb, 1); sc.ew = read(sb, 2)
      for k = 0, sc.n - 1 do sc.r[k] = read(sb, 3 + k) end
      SL_CACHE[i] = sc
    end
    if sc.n > 0 and sc.ew > 0 and math.abs(sc.es - ls) < 2 and math.abs(sc.ew - lw) < 2 then
      setc(1, .83, .12, .40)
      for k = 0, sc.n - 1 do
        local rel = sc.r[k]; local ab = ls + rel
        if rel >= 0 and rel <= lw and ab >= 0 and ab <= length then local sx = wx + (ab / length) * ww; gfx.line(sx, wy + 1, sx, wy + wh - 1) end
      end
    end
    -- sync point (rouge pointille), repete tous les M samples quand la boucle est plus longue que la reference
    if sy_pos >= 0 and sy_id > 0 then
      local al = sy_live and 1 or .45; local k = 0
      while k < 64 and (k == 0 or (sy_len > 1 and sy_pos + k * sy_len < length)) do
        local sx = wx + ((sy_pos + k * sy_len) / length) * ww
        setc(1, .10, .10, k == 0 and al or al * .5)
        for yy = wy, wy + wh - 1, 6 do gfx.line(sx, yy, sx, math.min(yy + 3, wy + wh)) end
        if k == 0 then gfx.triangle(sx, wy + wh, sx + 6, wy + wh, sx, wy + wh - 8) end
        k = k + 1
      end
    end
    local endpos = math.min(ls + lw, length)
    setc(.32, .88, .52, 1); local ix = wx + (ls / length) * ww; gfx.line(ix, wy, ix, wy + wh)
    local hw, hh = math.max(5, math.floor(wh * .06)), math.max(8, math.floor(wh * .16))   -- poignees (souris / doigt)
    gfx.rect(ix, wy, hw, hh, 1); gfx.rect(ix, wy + wh - hh, hw, hh, 1)
    setc(.55, 1, .68, 1); local ox = wx + (endpos / length) * ww; gfx.line(ox, wy, ox, wy + wh)
    gfx.rect(ox - hw + 1, wy, hw, hh, 1); gfx.rect(ox - hw + 1, wy + wh - hh, hw, hh, 1)
    -- 10 dec. : mode Launch, le Twister retient une fenetre In / Out (gmem 126000 + (looper*3+part)*4) : FANTOME gris, applique au GO
    local pg = 126000 + (i * 3 + p) * 4
    if read(pg, 0) > .5 then
      local gi = wx + math.max(0, math.min(1, read(pg, 1) / length)) * ww
      local go = wx + math.max(0, math.min(1, math.min(read(pg, 1) + read(pg, 2), length) / length)) * ww
      setc(.75, .75, .80, .16); gfx.rect(gi, wy, math.max(1, go - gi), wh, 1)
      setc(.85, .85, .90, .95)
      for yy = wy, wy + wh - 1, 6 do gfx.line(gi, yy, gi, math.min(yy + 3, wy + wh)); gfx.line(go, yy, go, math.min(yy + 3, wy + wh)) end
      gfx.rect(gi, wy, hw, hh, 0); gfx.rect(go - hw + 1, wy, hw, hh, 0)
    end
  end
  local px = wx + math.max(0, math.min(100, read(gb, 47))) * .01 * ww
  setc_hi(.95, .55, .82, 1); gfx.line(px, wy, px, wy + wh); gfx.line(px + 1, wy, px + 1, wy + wh)

  -- nom et etat, discrets, en haut a gauche
  -- nom (+ partie seulement si ce n'est pas MAIN) et sources qui entrent dans le looper (I = inputs, L = loopers)
  local nm = "L" .. math.floor(alias + .5) .. ((ap ~= 1) and ("  " .. PART_NAME[ap]) or "")
  do
    local im, lm, src = math.floor(read(DASH_BASE, 10 + ds_i) + .5), math.floor(read(DASH_BASE, 20 + ds_i) + .5), {}
    for k = 0, 7 do if (im >> k) & 1 == 1 then src[#src + 1] = "I" .. (k + 1) end end
    for k = 0, 7 do if (lm >> k) & 1 == 1 then src[#src + 1] = "L" .. (k + 1) end end
    if #src > 0 then nm = nm .. "  (" .. table.concat(src, " ") .. ")" end
  end
  setfont(math.floor(fs), true); local nw = gfx.measurestr(nm)
  -- etiquette : nom, etat, puis modes (REVERSE / SLICE / CLOUD) et effets actifs (FX n, en rose)
  local parts = {{nm, .94, .94, .96}}
  local sn = STATE_NAME[state] or "STOP"
  if muted then parts[#parts + 1] = {"MUTE", .70, .70, .74}
  elseif is_stop then parts[#parts + 1] = {sn, .62, .64, .68} else parts[#parts + 1] = {sn, st_col[1] + .15, st_col[2] + .15, st_col[3] + .15} end
  if read(gb, 18) > .5 then parts[#parts + 1] = {"AUTO REV", 1, .62, .20}        -- 9 dec. : Auto Reverse (ping-pong), orange comme le pad du Launchpad
  elseif read(gb, 17) > .5 then parts[#parts + 1] = {"REVERSE", .82, .78, .95} end
  if slicer_on then parts[#parts + 1] = {"SLICE", .98, .83, .22} end
  if cloud_on then parts[#parts + 1] = {"CLOUD", .45, .75, 1} end
  if nc.n > 0 then parts[#parts + 1] = {"MIDI " .. nc.n, .45, .72, 1} end
  -- 9 dec. : pitch / vitesse = pastilles en haut a droite (a cote du M / S / F), plus de « SP x / PS » ecrits en petit
  -- 27 nov. : plus de « FX n » dans l'etiquette : les FX d'insert ont leur colonne (carres FX1..FX4 a droite)
  local tw, gapw = 0, fs * .9
  for k, pt in ipairs(parts) do pt.w = gfx.measurestr(pt[1]); tw = tw + pt.w + (k > 1 and gapw or 0) end
  local po = 0
  rect(wx + 2 + po, wy + 2, tw + 10, fs + 6, 0, 0, 0, .55, 1)
  VIS.R[i].tag = tw + 12 + po                                      -- etiquette : un clic dessus = selection seule
  local tx = wx + 6 + po
  for _, pt in ipairs(parts) do text(tx, wy + 4, pt[1], fs, pt[2], pt[3], pt[4], true); tx = tx + pt.w + gapw end

  VIS.ins_badges(i, ds_i, x + w - AW - 2 - (AW > 0 and 4 or 0) - FW, wy, FW, wh)   -- 27 nov. : FX d'insert 1..4 (petits carres)
  VIS.aux_badges(i, ds_i, x + w - AW - 2, wy, AW, wh)              -- 27 nov. : sends vers les aux (colonne a droite, apres le VU de sortie)

  -- tout a droite : M (maitre), S (esclave) ou F (libre), meme logique que le 8 Panel
  do
    local sy_master = read(gb, 187) > .5
    local tag, cr, cg, cb = "F", .60, .62, .68
    if sy_id > 0 and sy_pos >= 0 then
      if sy_master then tag, cr, cg, cb = "M", 1, .82, .30
      else tag, cr, cg, cb = "S", .48, .68, .95; if not sy_live then cr, cg, cb = .90, .62, .25 end end
    end
    local bf = math.max(10, math.min(22, h * .26))
    setfont(math.floor(bf), true); local tgw = gfx.measurestr(tag)
    rect(wx + ww - tgw - 12, wy + 2, tgw + 10, bf + 6, 0, 0, 0, .55, 1)
    text(wx + ww - tgw - 7, wy + 4, tag, bf, cr, cg, cb, true)
    -- 9 dec. : PASTILLES a la meme hauteur que M / S / F, seulement quand pas neutres : vitesse (x1.50), pitch (+7 st) en rose,
    -- quantisation In / Out (Q 1/8, gmem +25) en vert. Dessous si la ligne est assez haute, sinon a gauche du M / S / F.
    local pills = {}
    local qv = VIS.qval(i, gb, now_t)
    if qv >= 1 and VIS.QFRAC[qv] then pills[#pills + 1] = { "Q " .. VIS.QFRAC[qv], .55, 1, .68 } end
    if #pills > 0 then
      local below = wh >= 2 * bf + 16
      local qx, qy = wx + ww - 2, below and (wy + bf + 10) or (wy + 2)
      if not below then qx = wx + ww - tgw - 14 end
      for k = #pills, 1, -1 do
        local pl = pills[k]
        local pw = gfx.measurestr(pl[1])
        qx = qx - pw - 10
        rect(qx, qy, pw + 10, bf + 6, 0, 0, 0, .62, 1)
        text(qx + 5, qy + 2, pl[1], bf, pl[2], pl[3], pl[4], true)
        qx = qx - 4
      end
    end
    -- 9 dec. (2) : vitesse / pitch A GAUCHE, juste apres l'etiquette du looper (la ou etaient « SP / PS »), en plus gros (taille du M / S / F)
    local lp = {}
    local spd, pch = read(gb, 3), read(gb, 4)
    if spd > 0 and math.abs(spd - 1) > .005 then lp[#lp + 1] = string.format("x%.2f", spd) end
    if math.abs(pch) > .05 then
      lp[#lp + 1] = (math.abs(pch - math.floor(pch + .5)) < .05) and string.format("%+d st", math.floor(pch + .5)) or string.format("%+.1f st", pch)
    end
    local lx = wx + 2 + (VIS.R[i].tag or 0) + 4
    -- 9 dec. (3) : LINK P/S (gmem +9) = magenta qui ondule, comme le Twister (meme couleur, meme rythme) ; sinon rose fixe
    local pr, pg, pb = .95, .55, .82
    if read(gb, 9) > .5 then
      local k = .55 + .45 * (.5 + .5 * math.sin(now_t * 6))
      pr, pg, pb = 1 * k, .15 * k, 1 * k
    end
    for _, t in ipairs(lp) do
      local pw = gfx.measurestr(t)
      rect(lx, wy + 2, pw + 10, bf + 6, 0, 0, 0, .62, 1)
      text(lx + 5, wy + 4, t, bf, pr, pg, pb, true)
      lx = lx + pw + 14
    end
  end

  -- cadre de selection / groupe (meme code que le Launchpad et le panneau)
  local ol, thick = nil, 2
  if gc then
    local lvl = .85
    if is_sel then lvl = (math.floor(now_t * 4) % 2 == 0) and 1.0 or .45; thick = 3 end
    ol = {gc[1] * lvl, gc[2] * lvl, gc[3] * lvl}
  elseif is_sel then ol = {.98, .83, .22}; thick = 3 end
  if ol then
    -- le cadre entoure la zone In / Out (toute la ligne si la boucle est vide)
    local fx0, fx1 = x, x + w
    if length > 0 and lw > 0 then
      fx0 = wx + math.max(0, math.min(1, ls / length)) * ww - thick
      fx1 = wx + math.max(0, math.min(1, math.min(ls + lw, length) / length)) * ww + thick
      fx0 = math.max(x, fx0); fx1 = math.min(x + w, fx1)
    end
    VIS.s = 1                                                       -- le cadre de groupe garde sa couleur (lisible)
    for k = 0, thick - 1 do rect(fx0 + k, y + k, fx1 - fx0 - 2 * k, h - 2 * k, ol[1], ol[2], ol[3], 1, 0) end
  end
end

-- ============================================================================================================
-- INTERACTION (V3.27) : clic = selection + tap de la 2e rangee du Launchpad (statut : lecture/stop, sortie REC / slicer /
-- reverse / cloud...), clic sur l'etiquette = selection seule, Ctrl + clic = geste de groupe (comme Ctrl + clic sur la
-- rangee du haut du Launchpad), fleches haut / bas = selection, glisser : bords In / Out, milieu = deplacer la fenetre,
-- zone des grains du Cloud (milieu = position, bords = largeur). Commandes vers le Launchpad : NowUndo_VLcmd/q.
-- ============================================================================================================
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
local UI = { down = false, drag = nil, ctrl_sess = false }
function UI.lp(cmd)
  local q = reaper.GetExtState("NowUndo_VLcmd", "q")
  reaper.SetExtState("NowUndo_VLcmd", "q", q .. cmd .. "\t" .. string.format("%.3f", reaper.time_precise()) .. "\n", false)
end
function UI.row_at(mx, my)
  for i = 0, MAX_INST - 1 do
    local R = VIS.R[i]
    if R and mx >= R.x and mx < R.x + R.w and my >= R.y and my < R.y + R.h then return i, R end
  end
end
local function sx(R, smp) return R.wx + smp / R.len * R.ww end           -- echantillon -> x ecran
local function smp_at(R, px) return math.max(0, math.min(R.len, (px - R.wx) / R.ww * R.len)) end
-- zone des grains repliee dans la fenetre In / Out : centre (dans la fenetre) et demi-largeur, en echantillons
function UI.zone(R)
  if not R.cloud or R.z1 <= R.z0 then return nil end
  local wl = math.max(1, R.lw)
  local half = math.min(wl * .5, (R.z1 - R.z0) * .5)
  local c = (R.z0 + R.z1) * .5 - R.ls; c = c - math.floor(c / wl) * wl
  return R.ls + c, half, wl
end
-- distance (echantillons) entre x et le centre de la zone, en tenant compte du repli dans la fenetre
local function zdist(R, smp, c, wl)
  local d = smp - c; d = d - math.floor(d / wl + .5) * wl; return d
end
function UI.badge(R, mx, my)                                         -- 27 nov. : pastille d'un send aux sous la souris
  for _, b in ipairs(R.ab or {}) do
    if mx >= b.x and mx < b.x + b.w and my >= b.y and my < b.y + b.h then return b end
  end
end
function UI.fxbadge(R, mx, my)                                       -- 27 nov. : carre FX d'insert sous la souris
  for _, b in ipairs(R.fb or {}) do
    if mx >= b.x and mx < b.x + b.w and my >= b.y and my < b.y + b.h then return b end
  end
end
function UI.hit(R, mx, my)
  if UI.badge(R, mx, my) then return "aux" end
  if UI.fxbadge(R, mx, my) then return "fxi" end
  if R.tag and mx >= R.wx and mx < R.wx + R.tag and my >= R.wy and my < R.wy + R.wh * .35 then return "tag" end
  if mx < R.wx or mx >= R.wx + R.ww then return "tag" end              -- VU / marges : selection seule
  if R.len <= 0 or R.lw <= 0 then return "row" end
  local tol = math.max(8, math.min(18, R.ww * .012))
  local ix, ox = sx(R, R.ls), sx(R, math.min(R.len, R.ls + R.lw))
  if math.abs(mx - ix) <= tol and math.abs(mx - ix) <= math.abs(mx - ox) then return "in" end
  if math.abs(mx - ox) <= tol then return "out" end
  local c, half, wl = UI.zone(R)
  if c then
    local d = math.abs(zdist(R, smp_at(R, mx), c, wl)) / R.len * R.ww          -- en pixels
    local hp = half / R.len * R.ww
    if math.abs(d - hp) <= tol and hp > tol then return "zedge" end
    if d < hp then return "zmove" end
  end
  if mx > ix and mx < ox then return "win" end
  return "row"
end
local CURSOR = { aux = 32644, ["in"] = 32644, out = 32644, zedge = 32644, win = 32646, zmove = 32646 }   -- <-> / deplacement
function UI.param(gb, box, id, v) reaper.gmem_write(gb + box + 1, v); reaper.gmem_write(gb + box, id) end
function UI.tick(ch)
  local mx, my, cap = gfx.mouse_x, gfx.mouse_y, gfx.mouse_cap
  local down, ctrl = (cap & 1) == 1, (cap & 4) == 4
  if not ctrl then UI.ctrl_sess = false end                           -- Ctrl relache = fin du geste de groupe
  -- fleches haut / bas : looper actif suivant / precedent (ordre des lignes)
  if ch == 30064 or ch == 1685026670 then
    local list, cur = {}, nil
    for i = 0, MAX_INST - 1 do if VIS.R[i] then list[#list + 1] = VIS.R[i].ds; if VIS.R[i].ds == SEL_LOOPER then cur = #list end end end
    if #list > 0 then
      local k = cur and (cur + (ch == 30064 and -1 or 1)) or 1
      k = math.max(1, math.min(#list, k))
      if list[k] ~= SEL_LOOPER then UI.lp("sel_" .. list[k]); SEL_LOOPER = list[k] end
    end
  end
  local D = UI.drag
  if down and not UI.down and VIS.in_hit(mx, my) then                -- 30 nov. : colonne des ENTREES
    local c = VIS.in_hit(mx, my)
    D = { inp = c, x0 = mx, moved = false, v0 = math.abs(c.v or 0) }; D.last = D.v0
    UI.drag = D
  elseif down and not UI.down then                                    -- appui
    local i, R = UI.row_at(mx, my)
    if R then
      if ctrl then
        UI.lp("ctrlgrp_" .. R.ds .. "_" .. (UI.ctrl_sess and "0" or "1")); UI.ctrl_sess = true
      else
        local kind = UI.hit(R, mx, my)
        D = { i = i, ds = R.ds, kind = kind, x0 = mx, t0 = reaper.time_precise(), moved = false, gb = R.gb, len = R.len,
              ls = R.ls, lw = R.lw }
        if kind == "zmove" or kind == "zedge" then D.zc, D.zh, D.zw = UI.zone(R) end
        if kind == "aux" then local b = UI.badge(R, mx, my); D.a = b.a; D.v0 = math.abs(b.v); D.last = D.v0 end
        if kind == "fxi" then D.slot = UI.fxbadge(R, mx, my).slot end
        if R.ds ~= SEL_LOOPER then UI.lp("sel_" .. R.ds); SEL_LOOPER = R.ds end
        UI.drag = D
      end
    end
  elseif down and D and D.inp then                                    -- entree : glisser un send = niveau
    if math.abs(mx - D.x0) > 4 then D.moved = true end
    if D.moved and D.inp.kind == "inaux" then
      local lvl = VIS.famp(VIS.fpos(D.v0) + (mx - D.x0) / 200)        -- 9 dec. : courbe de fader
      local now = reaper.time_precise()
      if math.abs(VIS.fpos(lvl) - VIS.fpos(D.last)) >= .005 and now - (D.st or 0) > .03 or (lvl == 0 and D.last > 0) or (lvl == 1 and D.last < 1) then
        D.last, D.st = lvl, now
        UI.lp(string.format("aux_in_%d_%d_%d", D.inp.k, D.inp.a, math.floor(lvl * 1000 + .5)))
      end
    end
  elseif down and D then                                              -- glisser
    local R = VIS.R[D.i]
    if R and math.abs(mx - D.x0) > 4 then D.moved = true end
    if R and D.moved and D.kind == "aux" then                        -- send aux : glisser a gauche / a droite = niveau (courbe de fader)
      local lvl = VIS.famp(VIS.fpos(D.v0) + (mx - D.x0) / 200)
      local now = reaper.time_precise()
      if math.abs(VIS.fpos(lvl) - VIS.fpos(D.last)) >= .005 and now - (D.st or 0) > .03 or (lvl == 0 and D.last > 0) or (lvl == 1 and D.last < 1) then
        D.last, D.st = lvl, now
        UI.lp(string.format("aux_l_%d_%d_%d", D.ds, D.a, math.floor(lvl * 1000 + .5)))
      end
    elseif R and D.moved and D.len > 0 and (D.lx ~= mx) then
      D.lx = mx
      local s = smp_at(R, mx)
      local ds = (mx - D.x0) / R.ww * D.len
      if D.kind == "in" then
        reaper.gmem_write(D.gb + 161, math.min(s, D.ls + D.lw - 1)); reaper.gmem_write(D.gb + 160, 1)
      elseif D.kind == "out" then
        reaper.gmem_write(D.gb + 162, math.max(s, D.ls + 1)); reaper.gmem_write(D.gb + 160, 2)
      elseif D.kind == "win" then
        reaper.gmem_write(D.gb + 161, math.max(0, math.min(D.len - D.lw, D.ls + ds))); reaper.gmem_write(D.gb + 160, 5)
      elseif D.kind == "zmove" and D.zc then                          -- position des grains (mode Free) en % de la fenetre
        if not D.free then UI.param(D.gb, 195, 37, 1); D.free = true end
        local c = D.zc + ds - D.ls; c = c - math.floor(c / D.zw) * D.zw
        UI.param(D.gb, 180, 38, math.max(0, math.min(100, c / D.zw * 100)))
      elseif D.kind == "zedge" and D.zc then                          -- largeur de la zone = Spread
        local half = math.abs(zdist(R, s, D.zc, D.zw))
        UI.param(D.gb, 180, 28, math.max(0, math.min(1, half / (D.zw * .5))))
      end
    end
  elseif not down and UI.down and D and D.inp then                    -- entree : clic
    local c = D.inp
    if c.kind == "insel" then UI.lp("selin_" .. c.k)
    elseif c.kind == "inmute" then UI.lp("inmute_" .. c.k .. "_tog")
    elseif c.kind == "inmode" then UI.lp("inmode_" .. c.k .. "_tog")
    elseif c.kind == "infx" then UI.lp(string.format("fxin_%d_%d_tog", c.k, c.slot))
    elseif c.kind == "inaux" and not D.moved then UI.lp(string.format("aux_in_%d_%d_tog", c.k, c.a)) end
    UI.drag = nil
  elseif not down and UI.down and D then                              -- relachement : clic rapide = tap de statut
    if not D.moved and D.kind == "aux" then UI.lp(string.format("aux_l_%d_%d_tog", D.ds, D.a))   -- clic = ouvrir / fermer
    elseif D.kind == "fxi" then UI.lp(string.format("fxg_%d_%d_tog", D.ds, D.slot))           -- clic = FX d'insert on / off
    elseif not D.moved and D.kind ~= "tag" and reaper.time_precise() - D.t0 < .4 then UI.lp("stap_" .. D.ds) end
    UI.drag = nil
  end
  if not down then UI.drag = nil end
  UI.down = down
  -- curseur selon ce qui est sous la souris
  local _, R = UI.row_at(mx, my)
  local ic = VIS.in_hit(mx, my)
  local want = (UI.drag and (UI.drag.inp and (UI.drag.inp.kind == "inaux" and 32644 or 32649) or CURSOR[UI.drag.kind])) or (ic and (ic.kind == "inaux" and 32644 or 32649)) or (R and not ctrl and CURSOR[UI.hit(R, mx, my)]) or 32512
  if want ~= UI.cur then UI.cur = want; if gfx.setcursor then gfx.setcursor(want) end end
end

-- ============================================================================================================
-- IMPORT D'UN FICHIER AUDIO (repris du 8 Looper Panel, qui est abandonne) : glisser un son sur la ligne d'un looper,
-- ou clic droit sur la ligne > « Charger un fichier audio... ». Le fichier est decode par REAPER (tous formats lisibles),
-- reechantillonne a la frequence du looper, depose dans gmem, puis copie par le looper dans sa boucle ; le looper reste
-- a l'ARRET. S'il n'y a pas de maitre il le devient (comme un 1er REC) et le fichier fixe le tempo du projet.
-- Si une synchro est active ET qu'une boucle tourne dans un autre looper, le mode choisi (menu du clic droit) s'applique :
--   1 ADAPTER (longueur arrondie au multiple du maitre) | 2 INDEPENDANT (longueur d'origine, sans synchro)
--   3 ETIRER (reechantillonne a la bonne longueur)
-- Meme protocole gmem que le 8 Panel : LD_BASE, commandes +48 = 32 (requete de longueur) puis 31 (copie).
-- ============================================================================================================
local IMP = { LD_BASE = 1000000, LD_MAXN = 3500000, CHUNK = 16384, msg = "", msg_t = 0, rdown = false, job = nil }
IMP.NAMES = { "ADAPTER", "INDEPENDANT", "ETIRER" }
do
  local m = tonumber(reaper.GetExtState(EXT, "load_mode"))
  if not m or m == 0 then m = tonumber(reaper.GetExtState("NowUndo_8Looper_Panel", "load_mode")) end   -- reprend le choix du 8 Panel
  IMP.mode = math.max(1, math.min(3, math.floor(m or 1)))
end
function IMP.say(m) IMP.msg = m; IMP.msg_t = reaper.time_precise() end
function IMP.alive(i, now_t) return read(100, i) > 0 and (now_t - read(130, i)) <= 3.0 end
function IMP.block(i)                                                -- base gmem de la part ACTIVE de l'instance i
  local b0 = 1000 + i * 600; local ap = math.floor(read(b0, 42) + .5); local pp = (ap >= 1 and ap <= 3) and (ap - 1) or 0
  return b0 + pp * 200
end
function IMP.cleanup(J)
  if J.acc then pcall(reaper.DestroyAudioAccessor, J.acc); J.acc = nil end
  if J.tr then pcall(reaper.DeleteTrack, J.tr); J.tr = nil; J.src = nil
  elseif J.src then pcall(reaper.PCM_Source_Destroy, J.src); J.src = nil end
end
function IMP.start(i, path, now_t)
  if IMP.job then IMP.say("Chargement deja en cours"); return end
  if not IMP.alive(i, now_t) then IMP.say("Looper " .. (i + 1) .. " absent : fichier ignore"); return end
  local src = reaper.PCM_Source_CreateFromFile(path)
  if not src then IMP.say("Fichier illisible"); return end
  local D, isqn = reaper.GetMediaSourceLength(src)
  if isqn or not D or D <= 0.01 then reaper.PCM_Source_Destroy(src); IMP.say("Fichier audio invalide"); return end
  local gb = IMP.block(i)
  local sr = read(gb, 186); if sr <= 0 then sr = reaper.GetSetProjectInfo(0, "PROJECT_SRATE", 0, false); if sr <= 0 then sr = 44100 end end
  local N = math.floor(D * sr + .5)
  local qid = math.floor(reaper.time_precise() * 1000) % 1000000 + 1
  IMP.job = { i = i, gb = gb, src = src, D = D, sr = sr, N = N, qid = qid, phase = "query", t0 = now_t, name = path:match("[^/\\]+$") or path }
  reaper.gmem_write(IMP.LD_BASE + 1, N); reaper.gmem_write(IMP.LD_BASE + 2, qid); reaper.gmem_write(IMP.LD_BASE + 3, 0)
  reaper.gmem_write(gb + 49, 0); reaper.gmem_write(gb + 48, 32)          -- cmd 32 : requete de longueur
end
function IMP.step(now_t)
  local J = IMP.job; if not J then return end
  local LB = IMP.LD_BASE
  if J.phase == "query" then
    if read(LB, 3) == J.qid then
      local has_ref = read(LB, 4) > .5; local Nad = math.floor(read(LB, 5) + .5); local cap = math.floor(read(LB, 7) + .5)
      -- 0 = natif : aucune reference (pas de maitre / Host). La reference suffit : l'horloge du maitre tourne meme a l'arret.
      local mode = has_ref and IMP.mode or 0
      J.had_ref = has_ref
      local Nf, refm, stretch = J.N, 0, false
      if mode == 1 then Nf = Nad; refm = 1 elseif mode == 3 then Nf = Nad; refm = 1; stretch = true end
      if cap > 0 and Nf > cap then Nf = cap; IMP.say("Fichier tronque a la capacite du looper") end
      J.Nf = Nf; J.ref = refm; J.stretch = stretch; J.mode = mode
      J.nread = stretch and Nf or math.min(J.N, Nf)
      J.phase = "read"
    elseif now_t - J.t0 > 2.0 then
      IMP.say("Looper " .. (J.i + 1) .. " ne repond pas (JSFX a jour ?)"); IMP.cleanup(J); IMP.job = nil
    end
  elseif J.phase == "read" then
    -- 1) cree la piste / l'item / l'accessor temporaires (rien d'autre dans cette image)
    local ok = pcall(function()
      reaper.PreventUIRefresh(1)
      local n = reaper.CountTracks(0); reaper.InsertTrackAtIndex(n, false); local tr = reaper.GetTrack(0, n); J.tr = tr
      local item = reaper.AddMediaItemToTrack(tr); local take = reaper.AddTakeToMediaItem(item)
      reaper.SetMediaItemTake_Source(take, J.src)               -- la source appartient desormais a la piste temporaire
      reaper.SetMediaItemInfo_Value(item, "D_POSITION", 0); reaper.SetMediaItemInfo_Value(item, "D_LENGTH", J.D)
      J.acc = reaper.CreateTakeAudioAccessor(take)
      J.t0 = reaper.GetAudioAccessorStartTime(J.acc)
      J.sr_req = J.sr                                            -- lecture toujours a la frequence du projet
      J.buf = reaper.new_array(IMP.CHUNK * 2)
      if J.stretch then J.r = J.N / J.Nf; J.bufs = reaper.new_array((IMP.CHUNK * 4 + 16) * 2) end
    end)
    pcall(reaper.PreventUIRefresh, -1)
    if not ok or not J.acc or not J.buf then IMP.cleanup(J); IMP.say("Lecture du fichier impossible"); IMP.job = nil; return end
    J.k = 0; J.phase = "stream"
  elseif J.phase == "stream" then
    -- 2) lecture PAR PETITS BLOCS (jamais tout le fichier d'un coup) et ecriture dans gmem
    local t_end = reaper.time_precise() + 0.008
    local Lb, Rb = LB + 16, LB + 16 + IMP.LD_MAXN
    local ok = pcall(function()
      while J.k < J.Nf and reaper.time_precise() < t_end do
        local k = J.k; local n = math.min(IMP.CHUNK, J.Nf - k)
        local nr = 0
        if J.stretch then
          -- ETIRER : sortie k..k+n-1 <- entree x = sortie * N/Nf (Hermite 4 points), lue par fenetre a la frequence du projet
          local r = J.r
          n = math.max(1, math.min(n, math.floor((IMP.CHUNK * 4) / math.max(r, 0.0001))))
          local i0 = math.max(0, math.floor(k * r) - 1)
          local cnt = math.floor((k + n - 1) * r) + 3 - i0
          reaper.GetAudioAccessorSamples(J.acc, J.sr, 2, J.t0 + i0 / J.sr, cnt, J.bufs)
          local B = J.bufs
          local function g(i, c) local j = i - i0; if j < 0 or j >= cnt then return 0 end return B[2 * j + c] end
          for f = 0, n - 1 do
            local x = (k + f) * r; local i = math.floor(x); local t = x - i
            for c = 1, 2 do
              local y0, y1, y2, y3 = g(i - 1, c), g(i, c), g(i + 1, c), g(i + 2, c)
              local c1 = 0.5 * (y2 - y0); local c2 = y0 - 2.5 * y1 + 2 * y2 - 0.5 * y3; local c3 = 0.5 * (y3 - y0) + 1.5 * (y1 - y2)
              local v = ((c3 * t + c2) * t + c1) * t + y1
              reaper.gmem_write((c == 1 and Lb or Rb) + k + f, v)
            end
          end
          nr = n
        elseif k < J.nread then
          nr = math.min(n, J.nread - k)
          reaper.GetAudioAccessorSamples(J.acc, J.sr_req, 2, J.t0 + k / J.sr_req, nr, J.buf)
        end
        if not J.stretch then
          local buf = J.buf
          for f = 0, nr - 1 do
            reaper.gmem_write(Lb + k + f, buf[2 * f + 1]); reaper.gmem_write(Rb + k + f, buf[2 * f + 2])
          end
          for f = nr, n - 1 do reaper.gmem_write(Lb + k + f, 0); reaper.gmem_write(Rb + k + f, 0) end
        end
        J.k = k + n
      end
    end)
    if not ok then IMP.cleanup(J); IMP.say("Lecture du fichier interrompue"); IMP.job = nil; return end
    if J.k >= J.Nf then J.buf = nil; J.phase = "free_acc" end
  elseif J.phase == "free_acc" then
    -- 3) l'accessor est detruit seul, dans sa propre image
    if J.acc then pcall(reaper.DestroyAudioAccessor, J.acc); J.acc = nil end
    J.phase = "free_track"
  elseif J.phase == "free_track" then
    -- 4) puis la piste temporaire (elle detruit aussi la source) dans une autre image
    if J.tr then pcall(reaper.DeleteTrack, J.tr); J.tr = nil; J.src = nil end
    reaper.gmem_write(LB + 8, J.Nf); reaper.gmem_write(LB + 9, J.ref); reaper.gmem_write(LB + 10, 0)
    reaper.gmem_write(J.gb + 49, 0); reaper.gmem_write(J.gb + 48, 31)   -- cmd 31 : copie dans la boucle
    J.phase = "wait"; J.t1 = now_t
  elseif J.phase == "wait" then
    if read(LB, 10) == J.qid then
      local how = (J.mode == 1) and " (adapte)" or (J.mode == 3 and " (etire)" or (J.mode == 2 and " (independant)" or ""))
      IMP.say(string.format("Looper %d : %s charge, %.2f s%s", J.i + 1, J.name, J.Nf / J.sr, how))
      -- Premier fichier (aucune reference : il devient le maitre) -> il fixe le tempo du projet REAPER
      if not J.had_ref then J.phase = "tempo"; J.t2 = now_t else IMP.job = nil end
    elseif now_t - J.t1 > 30 then
      IMP.say("Looper " .. (J.i + 1) .. " : chargement non termine"); IMP.job = nil
    end
  elseif J.phase == "tempo" then
    -- tempo musical estime par le looper (nombre de temps le plus plausible pour cette longueur), publie a +155
    local bpm = read(J.gb, 155)
    if bpm > 20 and bpm < 400 then
      reaper.SetCurrentBPM(0, bpm, true)
      IMP.say(string.format("Looper %d : %s charge, tempo du projet = %.2f BPM", J.i + 1, J.name, bpm)); IMP.job = nil
    elseif now_t - J.t2 > 1.5 then IMP.job = nil end
  end
end
-- depot de fichiers + clic droit (menu) + etat affiche ; appele a chaque image apres le dessin des lignes
function IMP.tick(now_t, w, h)
  local mx, my = gfx.mouse_x, gfx.mouse_y
  -- glisser-deposer : gfx.getdropfile(idx) renvoie DEUX valeurs (retval, nom) ; retval vaut 0 quand il n'y a (plus) rien
  local rv0 = gfx.getdropfile(0)
  if rv0 and rv0 ~= 0 then
    local files, k = {}, 0
    while k < 64 do
      local rv, f = gfx.getdropfile(k)
      if not rv or rv == 0 or not f or f == "" then break end
      files[#files + 1] = f; k = k + 1
    end
    gfx.getdropfile(-1)
    local i = UI.row_at(mx, my)
    if i and files[1] then
      IMP.start(i, files[1], now_t)
      if #files > 1 then IMP.say("Un seul fichier a la fois : " .. (#files - 1) .. " ignore(s)") end
    else IMP.say("Deposez le fichier sur la ligne d'un looper actif") end
  end
  -- clic droit sur une ligne : charger un fichier / choisir le mode
  local rd = (gfx.mouse_cap & 2) == 2
  if rd and not IMP.rdown then
    local i, R = UI.row_at(mx, my)
    local b = R and UI.badge(R, mx, my)
    local ic = VIS.in_hit(mx, my)
    if ic and ic.k then                                -- 9 dec. : clic droit sur une ENTREE = editer son instrument sur le Twister
      gfx.x, gfx.y = mx, my
      if gfx.showmenu("Editer l'instrument de IN" .. ic.k .. " sur le Twister") == 1 then UI.lp("inst_" .. ic.k) end
    elseif b then UI.lp(string.format("auxrx_%d_%d_tog", R.ds, b.a))   -- 27 nov. : clic droit sur un send = l'aux revient dans ce looper (on / off)
    elseif R then
      -- pas de separateur ni de ligne grisee : la numerotation de gfx.showmenu reste 1, 2, 3, 4
      local items = { "Charger un fichier audio dans le looper " .. (i + 1) .. "...",
                      "Si une boucle tourne deja : ADAPTER la longueur (multiple du maitre)",
                      "Si une boucle tourne deja : fichier INDEPENDANT (longueur d'origine)",
                      "Si une boucle tourne deja : ETIRER a la bonne longueur" }
      items[1 + IMP.mode] = "!" .. items[1 + IMP.mode]
      -- 1er dec. : quantize des notes MIDI (sous-menus : les numeros continuent 5..10 = 100 %, 11..16 = 50 %)
      local QG = { "1/4", "1/8", "1/8T", "1/16", "1/16T", "1/32" }
      for f = 1, 2 do
        for g = 1, 6 do
          local s = QG[g]
          if g == 1 then s = ">Quantiser les notes MIDI" .. (f == 1 and " (100 %)" or " (50 %, plus souple)") .. "|" .. s end
          if g == 6 then s = "<" .. s end
          items[#items + 1] = s
        end
      end
      items[#items + 1] = (EDT.on and EDT.i == i) and "!Editer les notes MIDI dans REAPER (en cours : refermer l'editeur pour finir)"
                          or "Editer les notes MIDI dans REAPER (en direct)"   -- 17
      gfx.x, gfx.y = mx, my
      local c = gfx.showmenu(table.concat(items, "|"))
      if c == 1 then
        local ok, path = reaper.GetUserFileNameForRead("", "Charger un fichier audio dans le looper " .. (i + 1), "")
        if ok and path and path ~= "" then IMP.start(i, path, reaper.time_precise()) end
      elseif c >= 5 and c <= 16 then
        local g, f = (c - 5) % 6, (c <= 10) and 100 or 50
        local gb = IMP.block(i)
        reaper.gmem_write(gb + 49, 1 + g * 1000 + f); reaper.gmem_write(gb + 48, 47)
        IMP.say(string.format("L%d : notes calees sur %s (%d %%) - Undo = notes d'avant", i + 1, QG[g + 1], f))
      elseif c == 17 then
        if EDT.on and EDT.i == i then EDT.stop("Edition MIDI de L" .. (i + 1) .. " finie") else EDT.start(i) end
      elseif c >= 2 and c <= 4 then
        IMP.mode = c - 1; reaper.SetExtState(EXT, "load_mode", tostring(IMP.mode), true)
        IMP.say("Fichier : " .. IMP.NAMES[IMP.mode])
      end
    end
  end
  IMP.rdown = rd
  IMP.step(now_t)
  -- etat du chargement / message (bandeau en haut, au centre)
  local msg
  local J = IMP.job
  if J then
    local pct = J.phase == "stream" and math.floor(100 * (J.k or 0) / math.max(1, J.Nf or 1)) or 0
    msg = string.format("Chargement looper %d : %s  %s", J.i + 1, J.name, J.phase == "stream" and (pct .. "%") or J.phase)
  elseif now_t - IMP.msg_t < 5 and IMP.msg ~= "" then msg = IMP.msg end
  if msg then
    setfont(13, true)
    local tw = gfx.measurestr(msg)
    local bx, by = (w - tw) * .5 - 10, 4
    rect(bx, by, tw + 20, 24, .05, .05, .07, .92, 1); rect(bx, by, tw + 20, 24, 1, .85, .35, 1, 0)
    text(bx + 10, by + 5, msg, 13, 1, .85, .35, true)
  end
end

-- 1er dec. : EDITION des notes d'un looper dans l'editeur MIDI de REAPER, EN DIRECT (clic droit sur une ligne).
-- Le looper envoie ses notes (zone gmem 180000, commande 48, voir mx_edit dans le JSFX) ; le script les met dans un item MIDI
-- (piste "Dripsody edition", sans sortie) dont la grille suit le tempo de la boucle (option d'item "ignorer le tempo du projet") ;
-- chaque changement dans l'editeur est renvoye au looper (~0,1 s apres) ; une note changee DANS le looper (overdub, undo) recharge
-- l'item. Ouverture = nouvelle couche d'historique du looper : UNDO du looper = notes d'avant l'edition. Fermer l'editeur = fin.
function EDT.req(i, arg)
  EDT.tok = (EDT.tok or (math.floor(reaper.time_precise() * 10) % 100000)) + 1
  reaper.gmem_write(EDT.Z + 1, i + 1); reaper.gmem_write(EDT.Z + 7, EDT.tok)
  local gb = IMP.block(i); reaper.gmem_write(gb + 49, arg); reaper.gmem_write(gb + 48, 48)
  EDT.wait = { tok = EDT.tok, arg = arg, t = reaper.time_precise() }
end
function EDT.pubsig(i)
  local ap = math.floor(read(1000 + i * 600, 42) + .5); if ap < 1 or ap > 3 then ap = 1 end
  return reaper.gmem_read(112000 + (i * 3 + ap - 1) * 20 + 11)
end
function EDT.track()
  for t = 0, reaper.CountTracks(0) - 1 do
    local tr = reaper.GetTrack(0, t)
    local _, v = reaper.GetSetMediaTrackInfo_String(tr, "P_EXT:dripsody_edit", "", false)
    if v == "1" then return tr end
  end
  local n = reaper.CountTracks(0)
  reaper.InsertTrackAtIndex(n, false)
  local tr = reaper.GetTrack(0, n)
  reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", "Dripsody edition", true)
  reaper.GetSetMediaTrackInfo_String(tr, "P_EXT:dripsody_edit", "1", true)
  reaper.SetMediaTrackInfo_Value(tr, "B_MAINSEND", 0)
  return tr
end
-- lit les notes envoyees par le looper (zone 180016..)
function EDT.read_zone()
  local n = math.floor(reaper.gmem_read(EDT.Z + 2) + .5)
  local t = {}
  for k = 0, n - 1 do
    local o = EDT.Z + 16 + k * 4
    t[#t + 1] = { s = reaper.gmem_read(o), l = reaper.gmem_read(o + 1), ky = math.floor(reaper.gmem_read(o + 2) + .5), v = math.floor(reaper.gmem_read(o + 3) + .5) }
  end
  return t, reaper.gmem_read(EDT.Z + 3), reaper.gmem_read(EDT.Z + 4), reaper.gmem_read(EDT.Z + 5)
end
-- echantillons du buffer <-> ppq de l'item (tempo propre = 1 temps de la boucle par noire), sinon conversions de REAPER
function EDT.ppq(smp)
  if EDT.ign then return smp / EDT.beat * EDT.ppqn end
  return reaper.MIDI_GetPPQPosFromProjTime(EDT.take, EDT.pos0 + smp / EDT.sr)
end
function EDT.smp(ppq)
  if EDT.ign then return ppq / EDT.ppqn * EDT.beat end
  return (reaper.MIDI_GetProjTimeFromPPQPos(EDT.take, ppq) - EDT.pos0) * EDT.sr
end
-- tempo de l'item = tempo de la boucle (grille du piano roll calee sur la boucle, quel que soit le tempo du projet)
function EDT.set_tempo()
  EDT.ign = false
  local ok, ch = reaper.GetItemStateChunk(EDT.item, "", false)
  if not ok or not ch then return end
  local bpm = 60 * EDT.sr / EDT.beat
  if bpm < 10 or bpm > 960 then return end
  ch = ch:gsub("\nIGNTEMPO [^\n]*", "")
  local c2, nrep = ch:gsub("(<SOURCE MIDI[^\n]*\n)", "%1IGNTEMPO 1 " .. string.format("%.8f", bpm) .. " 4 4\n", 1)
  if nrep ~= 1 then return end
  -- longueur de la SOURCE (dernier evenement "E <ticks> b0 7b 00") : creee au tempo du projet, elle peut etre plus courte que la boucle
  -- au tempo de la boucle -> REAPER coupait les notes qui depassaient a la 1re modification. Source = boucle + marge (notes au raccord).
  local q0 = tonumber(c2:match("HASDATA %d+ (%d+)")) or 960
  local ticks = math.floor((EDT.srclen or EDT.len) / EDT.beat * q0 + 0.5)
  c2 = c2:gsub("\nE %d+ b0 7b 00", "\nE " .. ticks .. " b0 7b 00", 1)
  if reaper.SetItemStateChunk(EDT.item, c2, false) then
    EDT.take = reaper.GetActiveTake(EDT.item)
    local q = c2:match("HASDATA %d+ (%d+)")
    EDT.ppqn = tonumber(q) or 960
    EDT.ign = true
  end
end
-- remplit l'item avec les notes du looper (ouverture et rechargement)
function EDT.fill_in(notes, len, beat, sr)
  local mx = len
  for _, n in ipairs(notes) do mx = math.max(mx, n.s + n.l) end
  mx = math.min(mx, 2 * len) + 0.25 * len
  local newlen = (len ~= EDT.len) or (beat ~= EDT.beat) or (mx > (EDT.srclen or 0))
  EDT.len, EDT.beat, EDT.sr = len, beat, sr
  if newlen then EDT.srclen = mx end
  local _, nn = reaper.MIDI_CountEvts(EDT.take)
  for k = nn - 1, 0, -1 do reaper.MIDI_DeleteNote(EDT.take, k) end
  if newlen then
    reaper.SetMediaItemInfo_Value(EDT.item, "D_LENGTH", len / sr)
    EDT.set_tempo()
    reaper.SetMediaItemInfo_Value(EDT.item, "D_LENGTH", len / sr)
  end
  -- notes doublees (meme cle, debut a moins de 5 ms : deux taps) = une seule, la plus longue. Sinon REAPER (correction des
  -- notes qui se chevauchent) raccourcit / supprime l'une des deux a la 1re modification.
  local keep, near = {}, sr * 0.005
  for _, n in ipairs(notes) do
    local dup
    for _, k in ipairs(keep) do if k.ky == n.ky and math.abs(k.s - n.s) < near then dup = k; break end end
    if dup then if n.l > dup.l then dup.l = n.l; dup.v = n.v end else keep[#keep + 1] = { s = n.s, l = n.l, ky = n.ky, v = n.v } end
  end
  notes = keep
  local cnt, best = {}, nil
  EDT.insch = {}
  for _, n in ipairs(notes) do
    local ins, ch = n.ky >> 7, (n.v >> 7) & 15
    cnt[ins] = (cnt[ins] or 0) + 1; if not best or cnt[ins] > cnt[best] then best = ins end
    EDT.insch[ch] = EDT.insch[ch] or ins
    local a = EDT.ppq(n.s)
    reaper.MIDI_InsertNote(EDT.take, false, false, a, EDT.ppq(n.s + n.l), ch, n.ky & 127, math.max(1, n.v & 127), true)
  end
  EDT.ins0 = best or EDT.ins0 or 0
  reaper.MIDI_Sort(EDT.take)
  reaper.UpdateItemInProject(EDT.item)
  local _, h = reaper.MIDI_GetHash(EDT.take, true, "")
  EDT.hash = h
end
-- 1er dec. : rafraichissement de REAPER TOUJOURS rendu, meme si le remplissage plante (sinon l'affichage de REAPER reste fige / casse
-- jusqu'au redemarrage)
function EDT.fill(notes, len, beat, sr)
  reaper.PreventUIRefresh(1)
  local ok, err = pcall(EDT.fill_in, notes, len, beat, sr)
  reaper.PreventUIRefresh(-1)
  if not ok then EDT.log("ERREUR remplissage : " .. tostring(err)) end
end
-- diagnostic sans message : Dripsody_midiedit_diag.txt (dossier de REAPER), 200 dernieres lignes
function EDT.log(m)
  EDT.LOG = EDT.LOG or {}
  EDT.LOG[#EDT.LOG + 1] = string.format("%.3f %s", reaper.time_precise(), m)
  if #EDT.LOG > 200 then table.remove(EDT.LOG, 1) end
  if not reaper.GetResourcePath then return end
  local f = io.open(reaper.GetResourcePath() .. "/Dripsody_midiedit_diag.txt", "w")
  if f then f:write(table.concat(EDT.LOG, "\n") .. "\n"); f:close() end
end
function EDT.dump(tag)
  local _, nn = reaper.MIDI_CountEvts(EDT.take)
  local t = {}
  for idx = 0, math.min(nn, 24) - 1 do
    local _, _, mu, a, b, ch, p, v = reaper.MIDI_GetNote(EDT.take, idx)
    t[#t + 1] = string.format("%d@%.0f-%.0f%s", p, a or 0, b or 0, mu and "m" or "")
  end
  EDT.log(tag .. " item " .. nn .. " notes : " .. table.concat(t, " "))
end
-- notes de l'item -> looper
function EDT.send()
  local _, nn = reaper.MIDI_CountEvts(EDT.take)
  local k, w = 0, 0
  for idx = 0, nn - 1 do
    local rv, _, muted, a, b, ch, pitch, vel = reaper.MIDI_GetNote(EDT.take, idx)
    if rv and not muted and w < 1200 then
      local s = EDT.smp(a)
      local ins = EDT.insch[ch] or EDT.ins0 or 0
      local o = EDT.Z + 16 + w * 4
      reaper.gmem_write(o, s); reaper.gmem_write(o + 1, math.max(16, EDT.smp(b) - s))
      reaper.gmem_write(o + 2, ins * 128 + pitch); reaper.gmem_write(o + 3, math.max(1, vel) + 128 * ch)
      w = w + 1
    end
  end
  reaper.gmem_write(EDT.Z + 2, w)
  EDT.dump("ENVOI " .. w)
  EDT.req(EDT.i, 2)
  EDT.t_send = reaper.time_precise()
end
function EDT.start(i)
  if EDT.on then EDT.stop() end
  EDT.i = i; EDT.on = true; EDT.phase = "open"; EDT.item = nil; EDT.take = nil; EDT.len = nil; EDT.beat = nil
  EDT.req(i, 1)
end
function EDT.stop(msg)
  if EDT.item and reaper.ValidatePtr2(0, EDT.item, "MediaItem*") then
    reaper.Undo_BeginBlock()
    local tr = reaper.GetMediaItem_Track(EDT.item)
    reaper.DeleteTrackMediaItem(tr, EDT.item)
    if reaper.CountTrackMediaItems(tr) == 0 then reaper.DeleteTrack(tr) end
    reaper.UpdateArrange()
    reaper.Undo_EndBlock("Dripsody : fin de l'edition MIDI", -1)
  end
  if EDT.usercur then reaper.SetEditCurPos(EDT.usercur, false, false); EDT.usercur = nil end
  EDT.on = false; EDT.item = nil; EDT.take = nil; EDT.wait = nil
  if msg then IMP.say(msg) end
end
-- l'item est-il ouvert dans un editeur MIDI ? (js_ReaScriptAPI : tous les editeurs, meme sans le focus ; sinon l'editeur actif)
function EDT.in_editor()
  if reaper.JS_MIDIEditor_ListAll and reaper.JS_Window_HandleFromAddress then
    local n, list = reaper.JS_MIDIEditor_ListAll("")
    if type(list) == "string" then
      for adr in list:gmatch("[^,]+") do
        local h = reaper.JS_Window_HandleFromAddress(tonumber(adr) or 0)
        if h and reaper.MIDIEditor_GetTake(h) == EDT.take then return true end
      end
      return false
    end
  end
  local ed = reaper.MIDIEditor_GetActive()
  return ed ~= nil and reaper.MIDIEditor_GetTake(ed) == EDT.take
end
-- 1er dec. : TETE DU LOOPER dans l'editeur MIDI = curseur d'edition de REAPER, qui tourne dans l'item comme la tete dans la boucle
-- (REAPER peut rester a l'arret : rien n'est joue par l'item). Curseur de l'utilisateur remis en place a la fin de l'edition.
function EDT.head()
  local gb = IMP.block(EDT.i)
  local st = read(gb, 2)
  if st < 1 or st > 6 or not EDT.len or EDT.len <= 0 then return end
  local t = EDT.pos0 + math.max(0, math.min(100, read(gb, 47))) * .01 * EDT.len / EDT.sr
  if EDT.lastcur and math.abs(t - EDT.lastcur) < 0.002 then return end
  EDT.lastcur = t
  reaper.SetEditCurPos(t, false, false)
end
function EDT.tick(now_t)
  if not EDT.on then return end
  local W = EDT.wait
  if W then
    if reaper.gmem_read(EDT.Z) ~= W.tok then
      if now_t - W.t > 2 then EDT.wait = nil; if EDT.phase == "open" then EDT.stop("L" .. (EDT.i + 1) .. " ne repond pas (looper absent ?)") end end
      return
    end
    EDT.wait = nil
    EDT.log(string.format("ACCUSE arg %d : looper %d notes, signature %d", W.arg, reaper.gmem_read(EDT.Z + 2), reaper.gmem_read(EDT.Z + 6)))
    if reaper.gmem_read(EDT.Z + 2) < 0 then EDT.stop("L" .. (EDT.i + 1) .. " : pas de boucle, edition MIDI finie"); return end
    EDT.sig = reaper.gmem_read(EDT.Z + 6)
    if W.arg == 1 then
      local notes, len, beat, sr = EDT.read_zone()
      reaper.Undo_BeginBlock()
      local tr = EDT.track()
      EDT.pos0 = 0
      EDT.item = reaper.CreateNewMIDIItemInProj(tr, 0, len / sr, false)
      if not EDT.item then reaper.Undo_EndBlock("Dripsody : edition MIDI", -1); EDT.stop("Impossible de creer l'item MIDI"); return end
      reaper.SetMediaItemInfo_Value(EDT.item, "B_LOOPSRC", 0)
      EDT.take = reaper.GetActiveTake(EDT.item)
      reaper.GetSetMediaItemTakeInfo_String(EDT.take, "P_NAME", "Dripsody L" .. (EDT.i + 1), true)
      EDT.srclen = nil
      EDT.fill(notes, len, beat, sr)
      EDT.dump(string.format("OUVERTURE L%d (boucle %.3f s, temps %.3f s, tempo item %s)", EDT.i + 1, len / sr, beat / sr, EDT.ign and "oui" or "NON"))
      reaper.Main_OnCommand(40289, 0)                                -- deselectionne les items
      reaper.SetMediaItemSelected(EDT.item, true)
      EDT.usercur = reaper.GetCursorPosition(); EDT.lastcur = nil
      reaper.Main_OnCommand(40153, 0)                                -- ouvre l'item dans l'editeur MIDI
      local me = reaper.MIDIEditor_GetActive()
      if me then reaper.MIDIEditor_OnCommand(me, 40466) end          -- vue = la boucle seulement (View: zoom to content)
      reaper.Undo_EndBlock("Dripsody : edition MIDI de L" .. (EDT.i + 1), -1)
      EDT.phase = "live"; EDT.t_open = now_t; EDT.t_user = 0
      IMP.say(string.format("L%d : notes dans l'editeur MIDI (%d) - en direct, Undo du looper = notes d'avant", EDT.i + 1, #notes))
    elseif W.arg == 3 then
      local notes, len, beat, sr = EDT.read_zone()
      EDT.fill(notes, len, beat, sr)
      EDT.dump("RECHARGE depuis le looper")
    end
    return
  end
  if EDT.phase ~= "live" then return end
  if not (EDT.item and reaper.ValidatePtr2(0, EDT.item, "MediaItem*")) then EDT.stop("Item d'edition supprime : edition MIDI finie"); return end
  EDT.take = reaper.GetActiveTake(EDT.item)
  -- editeur ferme (ou un autre item ouvert) : fin
  if EDT.in_editor() then EDT.t_seen = now_t elseif now_t - (EDT.t_seen or now_t) > 1.0 and now_t - EDT.t_open > 1.5 then
    if EDT.dirty then EDT.send(); return end
    EDT.stop("Editeur MIDI ferme : edition de L" .. (EDT.i + 1) .. " finie"); return
  end
  EDT.head()
  if (EDT.t_poll or 0) + 0.05 > now_t then return end
  EDT.t_poll = now_t
  local _, h = reaper.MIDI_GetHash(EDT.take, true, "")
  if h ~= EDT.hash then EDT.hash = h; EDT.dirty = true; EDT.t_user = now_t end
  if EDT.dirty and (now_t - EDT.t_user >= 0.1 or now_t - (EDT.t_send or 0) >= 0.3) then EDT.dirty = false; EDT.send(); return end
  -- notes changees dans le looper (overdub, undo, clear...) : on recharge l'item (pas pendant qu'on edite)
  if not EDT.dirty and now_t - EDT.t_user > 0.5 and EDT.pubsig(EDT.i) ~= EDT.sig then
    EDT.log(string.format("signature du looper %d <> %d : rechargement", EDT.pubsig(EDT.i), EDT.sig or -1))
    EDT.req(EDT.i, 3)
  end
end

local function main()
  local ch = gfx.getchar(); if ch < 0 then return end
  win_save()
  local w, h = gfx.w, gfx.h
  local now_t = reaper.time_precise()
  SEL_LOOPER = math.floor(tonumber(reaper.GetExtState("nowundo_vl", "sel_looper")) or 0)
  UI.tick(ch)
  rect(0, 0, w, h, .055, .06, .075, 1, 1)
  local m, gap = 6, 4
  local rh = (h - 2 * m - gap * (MAX_INST - 1)) / MAX_INST
  local IW = (w >= 640) and math.floor(math.max(170, math.min(250, w * .17))) or 0   -- 30 nov. : colonne des ENTREES a gauche
  VIS.IN.cards = {}
  if not (reaper.GetTrack and reaper.GetTrackName) then IW = 0 end
  if IW > 0 then VIS.inputs(m, m, IW, h - 2 * m, now_t) end
  local lx = m + (IW > 0 and IW + 10 or 0)
  VIS.qscan(now_t)
  for i = 0, MAX_INST - 1 do draw_row(i, lx, m + i * (rh + gap), w - lx - m, rh, now_t) end
  VIS.qdiag(now_t)
  IMP.tick(now_t, w, h)
  EDT.tick(now_t)
  gfx.update(); reaper.defer(main)
end

reaper.gmem_attach("nowundo_sync")
if reaper.atexit then reaper.atexit(function() if EDT.on then EDT.stop() end end) end
win_init(); gfx.clear = 0x0D0D11
if W8_TEST then W8_TEST.VIS = VIS; W8_TEST.EDT = EDT end                                -- tests (tools/t8waves_aux.lua)
reaper.defer(main)
