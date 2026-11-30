--[[
  NowUndo_Twister_Web.lua
  Bridge gmem nowundo_sync ↔ ExtState pour la page web (NowUndo.html) : onglet Twister (In/Out)
  et onglet Loopers (forme d'onde, In/Out, transport, modes, degradation / output / stereo, VU).

  À lancer en parallèle de Virtual_Launchpad_Web.lua
  (ou après, les deux cohabitent).
]]

local SECTION = "nowundo_tw"
local POLL_HZ = 30
local CMD_HZ = 60

local last_pub = 0
local last_cmd = 0
local last_sig = ""
local pending_reset = {}
local pending_width = {}

reaper.gmem_attach("nowundo_sync")

local function clamp(v, a, b)
  if v < a then return a elseif v > b then return b end
  return v
end

-- Lit l'état In/Out des 8 loopers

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
local function read_state()
  local parts = {}
  local now_t = reaper.time_precise()
  for i = 0, 7 do
    local base0 = 1000 + i * 600
    local alive = (reaper.gmem_read(base0) or 0) > 0
      and (now_t - (reaper.gmem_read(130 + i) or 0)) <= 3.0
    local active_p = reaper.gmem_read(base0 + 42) or 1
    if active_p < 1 or active_p > 3 then active_p = 1 end
    local gbase = base0 + (active_p - 1) * 200
    local len = NU_IO(gbase, 46)
    local in_s = NU_IO(gbase, 44)
    local w_s = NU_IO(gbase, 45)
    local in_n, out_n = 0, 1
    if len > 0 then
      in_n = clamp(in_s / len, 0, 1)
      out_n = clamp((in_s + w_s) / len, 0, 1)
    end
    parts[#parts + 1] = string.format("%d:%d:%.4f:%.4f:%.0f",
      i, alive and 1 or 0, in_n, out_n, len)
  end
  return table.concat(parts, "|")
end

local function publish(force)
  local t = reaper.time_precise()
  if not force and (t - last_pub) < (1 / POLL_HZ) then return end
  last_pub = t
  -- page Twister active (choisie au Launchpad, au MIDI Learn ou au web) : le web la suit
  reaper.SetExtState(SECTION, "tw_page", reaper.GetExtState("nowundo_vl", "fighter_page"), false)
  local sig = read_state()
  if sig == last_sig and not force then
    reaper.SetExtState(SECTION, "tw_tick", string.format("%.3f", t), false)
    return
  end
  last_sig = sig
  reaper.SetExtState(SECTION, "tw_state", sig, false)
  reaper.SetExtState(SECTION, "tw_tick", string.format("%.3f", t), false)
end

-- Applique In/Out normalisés [0..1] pour looper i (0..7)
local function set_io(i, in_n, out_n)
  local base0 = 1000 + i * 600
  local active_p = reaper.gmem_read(base0 + 42) or 1
  if active_p < 1 or active_p > 3 then active_p = 1 end
  local gbase = base0 + (active_p - 1) * 200
  local len = NU_IO(gbase, 46)
  if len <= 0 then return end
  in_n = clamp(in_n, 0, 1)
  out_n = clamp(out_n, in_n, 1)
  local new_in = in_n * len
  local new_out = out_n * len
  local new_w = math.max(0, new_out - new_in)
  -- Frame 1 : set In
  reaper.gmem_write(gbase + 161, new_in)
  reaper.gmem_write(gbase + 160, 1)
  -- Width au cycle suivant (comme le script gfx)
  pending_width[i] = { gbase = gbase, w = new_w }
end

local function reset_all()
  for i = 0, 7 do
    local base0 = 1000 + i * 600
    local active_p = reaper.gmem_read(base0 + 42) or 1
    if active_p < 1 or active_p > 3 then active_p = 1 end
    local gbase = base0 + (active_p - 1) * 200
    local len = NU_IO(gbase, 46)
    if len > 0 then
      pending_reset[i] = { gbase = gbase, len = len, step = 1 }
    end
  end
end

-- Le controleur Launchpad republie "fighter_page" depuis SON etat a chaque image : une simple ecriture d'ExtState
-- etait aussitot ecrasee. On modifie donc l'etat partage du Launchpad (meme methode que le MIDI Learn), qu'il recharge.
local function vl_sorted_keys(t)
  local keys = {}
  for k in pairs(t) do keys[#keys + 1] = k end
  table.sort(keys, function(x, y)
    local tx, ty = type(x), type(y)
    if tx ~= ty then return tx < ty end
    return x < y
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
local function set_fighter_page(p)
  reaper.SetExtState("nowundo_vl", "fighter_page", tostring(p), false)   -- suffit si le Launchpad n'est pas lance
  local raw = reaper.GetExtState("nowundo_vl", "state")
  if raw == "" then return end
  local f = load("return " .. raw, "vl_state", "t", {})
  if not f then return end
  local ok, t = pcall(f)
  if not ok or type(t) ~= "table" then return end
  t.fighter_page = p
  vl_edit_n = vl_edit_n + 1
  reaper.SetExtState("nowundo_vl", "state", vl_ser(t), false)
  reaper.SetExtState("nowundo_vl", "rev", "twweb:" .. vl_edit_n .. ":" .. string.format("%.3f", reaper.time_precise()), false)
end

-- ===== VUES LOOPER (onglet Loopers de NowUndo.html) =====
-- lv_fast (~15 Hz) : par looper "i,vivant,etat,pos%,in,out,vuIn,vuOut,flags,degradation,output,stereo,longueur,part,feedback"
--   flags : 1 reverse | 2 ping-pong | 4 slicer | 8 cloud | 16 beat repeat | 32 one-shot | 64 auto rec
-- lv_wave (~2 Hz, si change) : 8 formes d'onde de 100 points, 1 caractere par point (0..61), separees par "|"
local LV = { t = 0, wt = 0, wsig = "", ALPHA = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ" }
local function lv_base(i)
  local base0 = 1000 + i * 600
  local ap = reaper.gmem_read(base0 + 42) or 1
  if ap < 1 or ap > 3 then ap = 1 end
  return base0 + (math.floor(ap + 0.5) - 1) * 200, math.floor(ap + 0.5)
end
local function lv_publish(t)
  if t - LV.t < 0.066 then return end
  LV.t = t
  local parts = {}
  for i = 0, 7 do
    local base0 = 1000 + i * 600
    local alive = (reaper.gmem_read(base0) or 0) > 0 and (t - (reaper.gmem_read(130 + i) or 0)) <= 3.0
    local b, ap = lv_base(i)
    local function g(o) return reaper.gmem_read(b + o) or 0 end
    local len = g(46)
    local in_n, out_n = 0, 1
    if len > 0 then in_n = clamp(g(44) / len, 0, 1); out_n = clamp((g(44) + g(45)) / len, 0, 1) end
    local pm = math.floor(g(8) + 0.5)
    local fl = (g(17) > 0.5 and 1 or 0) + (g(18) > 0.5 and 2 or 0) + (pm == 1 and 4 or 0) + (g(24) > 0.5 and 8 or 0)
             + (g(189) > 0.5 and 16 or 0) + (pm == 2 and 32 or 0) + (g(43) > 0.5 and 64 or 0)
    parts[#parts + 1] = string.format("%d,%d,%d,%.2f,%.4f,%.4f,%.3f,%.3f,%d,%.3f,%.3f,%.3f,%.0f,%d,%.3f",
      i, alive and 1 or 0, math.floor(g(2) + 0.5), g(47), in_n, out_n, g(172), g(173), fl, g(20), g(22), g(21), len, ap, g(19))
  end
  reaper.SetExtState(SECTION, "lv_fast", table.concat(parts, ";"), false)
  if t - LV.wt >= 0.5 then
    LV.wt = t
    local w = {}
    for i = 0, 7 do
      local b = lv_base(i)
      local c = {}
      for k = 0, 99 do
        local v = math.floor(clamp(reaper.gmem_read(b + 50 + k) or 0, 0, 1) * 61 + 0.5)
        c[#c + 1] = LV.ALPHA:sub(v + 1, v + 1)
      end
      w[#w + 1] = table.concat(c)
    end
    local sig = table.concat(w, "|")
    if sig ~= LV.wsig then LV.wsig = sig; reaper.SetExtState(SECTION, "lv_wave", sig, false) end
  end
end

local function process_cmd(cmd)
  cmd = (cmd or ""):match("^%s*(.-)%s*$")
  if cmd == "" then return end
  local op, a, b, c = cmd:match("^([^,]+),?([^,]*),?([^,]*),?(.*)$")
  if not op then return end
  op = op:upper()
  if op == "IO" then
    local i = tonumber(a)
    local in_n = tonumber(b)
    local out_n = tonumber(c)
    if i and in_n and out_n then set_io(i, in_n, out_n) end
  elseif op == "RESET" then
    reset_all()
  elseif op == "CMD" then                       -- CMD,i,commande[,argument] : commande looper (vue Loopers)
    local i, c, arg = tonumber(a), tonumber(b), tonumber(c)
    if i and c and i >= 0 and i <= 7 then
      local gb = lv_base(i)
      if arg then reaper.gmem_write(gb + 49, arg) end
      reaper.gmem_write(gb + 48, c)
    end
  elseif op == "PAR" then                       -- PAR,i,id,valeur : reglage (degradation 20, stereo 21, output 22)
    local i, id, v = tonumber(a), tonumber(b), tonumber(c)
    if i and id and v and i >= 0 and i <= 7 then
      local gb = lv_base(i)
      reaper.gmem_write(gb + 181, v)
      reaper.gmem_write(gb + 180, id)
    end
  elseif op == "PAGE" then
    local p = tonumber(a)
    if p then
      -- La page web (NowUndo.html a jour) numerote les pages comme les BOUTONS du Launchpad / Twister v3.3+
      -- (1 Volume, 2 Pitch, 3 In/Out, 4 Slicer, 5 Cloud, 6 Effets, 7 Custom, 8 Display).
      p = math.max(1, math.min(8, math.floor(p)))
      set_fighter_page(p)
      -- si le Launchpad tourne, on peut aussi pousser via une cmd dédiée plus tard
    end
  end
end

local function poll_commands()
  local t = reaper.time_precise()
  if (t - last_cmd) < (1 / CMD_HZ) then return end
  last_cmd = t
  local raw = reaper.GetExtState(SECTION, "web_cmd")
  if not raw or raw == "" then return end
  reaper.SetExtState(SECTION, "web_cmd", "", false)
  for cmd in raw:gmatch("[^;]+") do process_cmd(cmd) end
  publish(true)
end

local function tick_pending()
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
end

-- ===== DASHBOARD (onglet Dashboard de NowUndo.html, 29 nov.) =====
-- La page web compose sa surface (objets bouton / knob / slider places sur une grille) ; ce pont :
--  * garde la disposition DANS LE PROJET (ExtState projet Dripsody_Dash/layout), modele par defaut = fichier Data/NowUndo_Dashboard_model.txt ;
--  * publie le catalogue (db_cat), les valeurs des 8 loopers (db_vals), la disposition (db_layout + db_rev) ;
--  * applique les commandes de la page (db_cmd = "@sid;#n:cmd;..." + accuse db_ack) : V = reglage, B = bouton, M = modele.
-- Cible d'un objet : s = selection (looper / groupe selectionne), 1..8 = looper n (+ son groupe, regle de groupe), a = tous.
local DB = { sids = {}, vt = 0, ct = 0, pt = 0, proj = "", lay = "", rev = 0, PQ = {} }
DB.SEC = "Dripsody_Dash"
-- knobs / sliders : id, libelle, id d'ecriture (+180), offset de lecture, min, max, defaut, courbe, format, fenetre (In / Out / Width)
DB.K = {
  { "out_vol", "Volume", 22, 22, 0, 2, 1, nil, "pct" },
  { "feedback", "Feedback", 19, 19, 0, 2, 1, nil, "pct" },
  { "speed", "Speed", 3, 3, 0.25, 4, 1, "log", "x" },
  { "pitch", "Pitch", 4, 4, -24, 24, 0, nil, "st" },
  { "mix", "Mix", 5, 5, 0, 1, 1, nil, "pct" },
  { "stereo", "Stereo", 21, 21, 0, 1, 0, nil, "pct" },
  { "degrad", "Degradation", 20, 20, 0, 1, 1, nil, "pct" },
  { "grain", "Grain", 6, 6, 20, 200, 80, nil, "ms" },
  { "grain_fade", "Grain Fade", 13, 13, 5, 50, 25, nil, "n" },
  { "in", "In", 0, 0, 0, 1, 0, nil, "pct", "in" },
  { "out", "Out", 0, 0, 0, 1, 1, nil, "pct", "out" },
  { "width", "Width", 0, 0, 0, 1, 1, nil, "pct", "width" },
  { "fade", "Fade", 7, 7, 0, 500, 10, nil, "ms" },
  { "br_mix", "BR Dry/Wet", 60, 194, 0, 1, 1, nil, "pct" },
  { "sl_mix", "Slicer Dry/Wet", 61, 193, 0, 1, 1, nil, "pct" },
  { "cl_mix", "Cloud Dry/Wet", 36, 36, 0, 1, 1, nil, "pct" },
  { "cl_dens", "Cloud Density", 26, 26, 0, 1, 0.5, nil, "pct" },
  { "cl_size", "Cloud Size", 62, 190, 1, 1000, 80, "log", "ms" },
  { "cl_pos", "Cloud Pos", 38, 38, 0, 100, 50, nil, "n" },
  { "cl_spread", "Cloud Spread", 28, 28, 0, 1, 0.1, nil, "pct" },
  { "rec_dens", "Rec Density", 29, 29, 0, 100, 100, nil, "n" },
  { "auto_thr", "Auto Seuil", 11, 11, 0.01, 0.8, 0.15, "log", "f2" },
}
-- boutons : id, libelle, commande (+48), bit d'etat dans les drapeaux (bouton a etat : mode GATE possible)
DB.B = {
  { "rec", "REC / DUB", 1 }, { "stop_play", "STOP / PLAY", 3 }, { "clear", "CLEAR", 2 }, { "clear_full", "CLEAR FULL", 11 },
  { "undo", "UNDO", 14 }, { "redo", "REDO", 15 }, { "restart", "RESTART", 16 }, { "rerec", "RE-REC", 17 },
  { "replace", "REPLACE", 9 }, { "multiply", "MULTIPLY", 13 }, { "full_loop", "FULL LOOP", 22 },
  { "reverse", "REVERSE", 4, 1 }, { "pingpong", "PING-PONG", 5, 2 }, { "slicer", "SLICER", 6, 4 }, { "cloud", "CLOUD", 7, 8 },
  { "beat_rep", "BEAT REPEAT", 33, 16 }, { "mute", "MUTE", 37, 32 }, { "auto", "AUTO REC", 19, 64 },
}
DB.KI, DB.BI = {}, {}
for _, k in ipairs(DB.K) do DB.KI[k[1]] = k end
for _, b in ipairs(DB.B) do DB.BI[b[1]] = b end
-- disposition par defaut (projet neuf sans modele) : pages "nom~objets", objets "type,x,y,l,h,fonction,cible,mode,nom"
DB.DEFAULT = "Page 1~knob,0,0,4,5,out_vol,s,,;knob,4,0,4,5,feedback,s,,;knob,8,0,4,5,speed,s,,;knob,12,0,4,5,pitch,s,,;"
  .. "hs,0,5,8,2,in,s,,;hs,8,5,8,2,out,s,,;btn,0,7,4,3,rec,s,,;btn,4,7,4,3,stop_play,s,,;btn,8,7,4,3,clear,s,,;btn,12,7,4,3,undo,s,,"

function DB.alive(i)
  local b0 = 1000 + (i - 1) * 600
  return (reaper.gmem_read(b0) or 0) > 0 and (reaper.time_precise() - (reaper.gmem_read(130 + i - 1) or 0)) <= 3.0
end
function DB.gb(i) return (lv_base(i - 1)) end
function DB.group_of(i)
  local g = math.floor((reaper.gmem_read(6000 + i) or 0) + 0.5)
  return (g >= 1 and g <= 4) and g or 0
end
function DB.sel() return math.max(1, math.min(8, tonumber(reaper.GetExtState("nowundo_vl", "sel_looper")) or 1)) end
function DB.members(i)
  local g = DB.group_of(i)
  if g == 0 or reaper.GetExtState("nowundo_vl", "group_inhibit") == "1" then return { i } end
  local t = {}
  for k = 1, 8 do if DB.group_of(k) == g then t[#t + 1] = k end end
  return #t > 0 and t or { i }
end
-- cible d'un objet -> liste de loopers (1..8) vivants
function DB.targets(sc)
  local t
  if sc == "a" then
    t = {}
    for i = 1, 8 do t[#t + 1] = i end
  elseif tonumber(sc) then
    t = DB.members(math.max(1, math.min(8, math.floor(tonumber(sc)))))
  else                                                -- selection : le groupe selectionne au Launchpad, sinon le looper selectionne
    local g = tonumber(reaper.GetExtState("nowundo_vl", "sel_group")) or 0
    if g >= 1 and g <= 4 and reaper.GetExtState("nowundo_vl", "group_inhibit") ~= "1" then
      t = {}
      for i = 1, 8 do if DB.group_of(i) == g then t[#t + 1] = i end end
    end
    if not t or #t == 0 then t = DB.members(DB.sel()) end
  end
  local out = {}
  for _, i in ipairs(t) do if DB.alive(i) then out[#out + 1] = i end end
  return out
end

-- 3 boites a parametres par looper (+180/+195/+197) et file d'attente, comme le MIDI Learn
function DB.ptry(b, id, v)
  for _, o in ipairs({ 180, 195, 197 }) do
    local cur = reaper.gmem_read(b + o) or 0
    if cur == 0 or cur == id then
      reaper.gmem_write(b + o + 1, v); reaper.gmem_write(b + o, id)
      return true
    end
  end
  return false
end
function DB.pflush()
  if not next(DB.PQ) then return end
  local keep = {}
  for _, e in ipairs(DB.PQ) do if not DB.ptry(e.b, e.id, e.v) then keep[#keep + 1] = e end end
  DB.PQ = keep
end
function DB.param(i, id, v)
  local b = DB.gb(i)
  for _, e in ipairs(DB.PQ) do if e.b == b and e.id == id then e.v = v return end end
  if not DB.ptry(b, id, v) then DB.PQ[#DB.PQ + 1] = { b = b, id = id, v = v } end
end
-- In / Out / Width : AUTONOMES (regle absolue : In = commande 1, Out = commande 2, Width = commande 3)
function DB.io(i, which, n)
  local b = DB.gb(i)
  local len = NU_IO(b, 46)
  if len <= 0 then return end
  local in_s, w_s = NU_IO(b, 44), NU_IO(b, 45)
  if which == "in" then
    reaper.gmem_write(b + 161, math.max(0, math.min(math.min(len, in_s + w_s), n * len))); reaper.gmem_write(b + 160, 1)
  elseif which == "out" then
    reaper.gmem_write(b + 162, math.max(in_s, math.min(len, n * len))); reaper.gmem_write(b + 160, 2)
  else
    reaper.gmem_write(b + 162, math.max(0, math.min(len - in_s, n * len))); reaper.gmem_write(b + 160, 3)
  end
end
function DB.cmd(i, c, arg)
  local b = DB.gb(i)
  if arg then reaper.gmem_write(b + 49, arg) end
  reaper.gmem_write(950, reaper.time_precise()); reaper.gmem_write(951, b + 48)   -- REC cale sur l'appui
  reaper.gmem_write(b + 48, c)
end
function DB.flags(i)
  local b = DB.gb(i)
  local function g(o) return reaper.gmem_read(b + o) or 0 end
  return (g(17) > 0.5 and 1 or 0) + (g(18) > 0.5 and 2 or 0) + (math.floor(g(8) + 0.5) == 1 and 4 or 0) + (g(24) > 0.5 and 8 or 0)
       + (g(189) > 0.5 and 16 or 0) + (g(199) > 0.5 and 32 or 0) + (g(43) > 0.5 and 64 or 0)
end
function DB.kval(i, k)
  local b = DB.gb(i)
  if k[10] then
    local len = NU_IO(b, 46)
    if len <= 0 then return k[7] end
    local s, w = NU_IO(b, 44), NU_IO(b, 45)
    if k[10] == "in" then return clamp(s / len, 0, 1) elseif k[10] == "out" then return clamp((s + w) / len, 0, 1) end
    return clamp(w / len, 0, 1)
  end
  return reaper.gmem_read(b + k[4]) or 0
end
-- une commande de la page : V,cible,id,valeur | B,cible,id,1|0,mode (n|g) | M (enregistrer le modele)
function DB.run(c)
  local op, sc, id, v, md = c:match("^(%a),?([^,]*),?([^,]*),?([^,]*),?([^,]*)$")
  if op == "V" then
    local k, x = DB.KI[id], tonumber(v)
    if not k or not x then return end
    x = clamp(x, math.min(k[5], k[6]), math.max(k[5], k[6]))
    for _, i in ipairs(DB.targets(sc)) do
      if k[10] then DB.io(i, k[10], x) else DB.param(i, k[3], x) end
    end
  elseif op == "B" then
    local b, down = DB.BI[id], v == "1"
    if not b then return end
    for _, i in ipairs(DB.targets(sc)) do
      if md == "g" and b[4] then                     -- GATE : allume a l'appui, eteint au relachement (si l'etat differe)
        local on = (DB.flags(i) & b[4]) ~= 0
        if on ~= down then
          if b[1] == "mute" then DB.cmd(i, 37, down and 1 or 2) else DB.cmd(i, b[3]) end
        end
      elseif down then
        DB.cmd(i, b[3], b[1] == "mute" and 0 or nil)
      end
    end
  elseif op == "C" then                              -- 30 nov. onglet Slicer : COPIER le preset Slicer courant du looper n
    local n = tonumber(sc); if n and n >= 1 and n <= 8 then DB.cmd(n, 42) end
  elseif op == "P" then                              -- COLLER : looper n seul, ou a = tous les vivants
    local n = tonumber(sc)
    if n and n >= 1 and n <= 8 then DB.cmd(n, 43)
    elseif sc == "a" then for i = 1, 8 do if DB.alive(i) then DB.cmd(i, 43) end end end
  elseif op == "R" then                              -- preset k (1..4) du looper n
    local n, k = tonumber(sc), tonumber(id)
    if n and k and n >= 1 and n <= 8 then DB.param(n, 49, math.max(1, math.min(4, math.floor(k)))) end
  elseif op == "O" then                              -- Slicer on / off du looper n
    local n = tonumber(sc); if n and n >= 1 and n <= 8 then DB.cmd(n, 6) end
  elseif op == "M" then
    local f = io.open(reaper.GetResourcePath() .. "/Data/NowUndo_Dashboard_model.txt", "w")
    if f then f:write(DB.lay); f:close() end
  end
end
function DB.poll_cmd()
  local raw = reaper.GetExtState(SECTION, "db_cmd")
  if raw == "" then return end
  local sid = raw:match("^@([%w]+);")
  if not sid then return end
  local last = DB.sids[sid] or 0
  local top = last
  for n, c in raw:gmatch("#(%d+):([^;]+)") do
    n = tonumber(n)
    if n > last then
      local ok = pcall(DB.run, c)
      if not ok then reaper.SetExtState(SECTION, "db_err", c, false) end
      if n > top then top = n end
    end
  end
  if top ~= last then
    DB.sids[sid] = top
    local acks = {}
    for s, n2 in pairs(DB.sids) do acks[#acks + 1] = s .. ":" .. n2 end
    reaper.SetExtState(SECTION, "db_ack", table.concat(acks, ","), false)
  end
end
-- disposition : projet courant ; projet change -> relue (projet sans disposition = modele, sinon disposition d'usine)
function DB.clean(s) return ((s or ""):gsub("[\t\r\n]", " ")) end
function DB.load()
  local _, s = reaper.GetProjExtState(0, DB.SEC, "layout")
  if s and (s:sub(1, 1) == "@" or not s:find("~", 1, true)) then s = "" end   -- 30 nov. : « @id:n » laisse par un ancien pont = pas une disposition
  if not s or s == "" then
    local f = io.open(reaper.GetResourcePath() .. "/Data/NowUndo_Dashboard_model.txt", "r")
    if f then s = f:read("a") or ""; f:close() end
    if not s or s == "" then s = DB.DEFAULT end
  end
  DB.lay = DB.clean(s)
  DB.rev = DB.rev + 1
  reaper.SetExtState(SECTION, "db_layout", DB.lay, false)
  reaper.SetExtState(SECTION, "db_rev", tostring(DB.rev) .. "." .. math.floor(reaper.time_precise() * 1000 % 100000), false)
end
function DB.poll_save()
  local s = reaper.GetExtState(SECTION, "db_save")
  if s == "" then return end
  local id, cnt = s:match("^@([%w]+):(%d+)$")          -- 30 nov. : disposition envoyee en morceaux db_sv_1..n
  if id then
    if DB.svid ~= id then DB.svid = id; DB.svt = reaper.time_precise() end
    local parts = {}
    for k = 1, tonumber(cnt) do
      local v = reaper.GetExtState(SECTION, "db_sv_" .. k)
      local pid, pk, data = v:match("^([%w]+):(%d+):(.*)$")
      if pid ~= id or tonumber(pk) ~= k then
        if reaper.time_precise() - (DB.svt or 0) < 3 then return end   -- morceau pas encore arrive : on attend
        reaper.SetExtState(SECTION, "db_save", "", false); return     -- envoi incomplet abandonne
      end
      parts[k] = data
    end
    s = table.concat(parts)
  end
  DB.svt = nil
  reaper.SetExtState(SECTION, "db_save", "", false)
  s = DB.clean(s)
  if s == DB.lay then return end
  reaper.SetProjExtState(0, DB.SEC, "layout", s)
  DB.lay = s
  DB.rev = DB.rev + 1
  reaper.SetExtState(SECTION, "db_layout", DB.lay, false)
  reaper.SetExtState(SECTION, "db_rev", tostring(DB.rev) .. "." .. math.floor(reaper.time_precise() * 1000 % 100000), false)
end
function DB.cat()
  local p = {}
  for _, k in ipairs(DB.K) do
    p[#p + 1] = table.concat({ "K", k[1], k[2], k[5], k[6], k[7], k[8] or "lin", k[9] }, ",")
  end
  for _, b in ipairs(DB.B) do p[#p + 1] = table.concat({ "B", b[1], b[2], b[4] and 1 or 0 }, ",") end
  return table.concat(p, "|")
end
function DB.tick(t)
  DB.poll_save()                                     -- avant les commandes : « enregistrer comme modele » prend la derniere disposition
  DB.poll_cmd()
  DB.pflush()
  if t - DB.pt > 1 then                                -- projet change (onglet / ouverture) : disposition relue
    DB.pt = t
    local pj = reaper.EnumProjects(-1)
    local key = tostring(pj) .. "|" .. (reaper.GetProjectName and reaper.GetProjectName(pj) or "")
    if key ~= DB.proj then DB.proj = key; DB.load() end
  end
  if t - DB.ct > 2 then DB.ct = t; reaper.SetExtState(SECTION, "db_cat", DB.cat(), false); reaper.SetExtState(SECTION, "db_ver", "2", false) end   -- 2 = disposition en morceaux
  if t - DB.vt < 0.066 then return end
  DB.vt = t
  local p = { DB.sel() .. "," .. (tonumber(reaper.GetExtState("nowundo_vl", "sel_group")) or 0) }
  for i = 1, 8 do
    local b = DB.gb(i)
    local r = { i, DB.alive(i) and 1 or 0, math.floor((reaper.gmem_read(b + 2) or 0) + 0.5), DB.flags(i), DB.group_of(i) }
    for _, k in ipairs(DB.K) do r[#r + 1] = string.format("%.4g", DB.kval(i, k)) end
    p[#p + 1] = table.concat(r, ",")
  end
  reaper.SetExtState(SECTION, "db_vals", table.concat(p, ";"), false)
  -- 30 nov. onglet Slicer : presse-papiers (looper source, preset, jeton) + preset / pas de chaque looper
  local q = { string.format("%d,%d,%d", reaper.gmem_read(125998) or 0, reaper.gmem_read(125997) or 0, reaper.gmem_read(125999) or 0) }
  for i = 1, 8 do
    local b = DB.gb(i)
    q[#q + 1] = string.format("%d,%d,%d", i, math.floor((reaper.gmem_read(b + 169) or 1) + 0.5), math.floor((reaper.gmem_read(b + 167) or 8) + 0.5))
  end
  reaper.SetExtState(SECTION, "sl_vals", table.concat(q, ";"), false)
end
if DB_TEST then DB_TEST.DB = DB end

local function loop()
  tick_pending()
  poll_commands()
  publish(false)
  lv_publish(reaper.time_precise())
  DB.tick(reaper.time_precise())
  reaper.defer(loop)
end

reaper.SetExtState(SECTION, "web_cmd", "", false)
publish(true)
reaper.ShowConsoleMsg("[Dripsody Twister Web] bridge gmem demarre\n")
reaper.defer(loop)
