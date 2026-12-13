pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "nowundo_persist.lua")   -- 10 dec. : blindage des reglages (copie fichier de tout ce qui est persistant)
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
      -- (1 Volume, 2 Pitch, 3 In/Out, 4 Slicer, 5 Cloud, 6 Effets, 7 Custom, 8 Display, 9 Looper).
      p = math.max(1, math.min(9, math.floor(p)))   -- 9 dec. : + page 9 Looper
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
-- knob : { id, libelle, wr (param +180), lecture (nombre = bloc + n ; "xN" = 112000 + (l*3+part)*20 + N ; "pN" = 110000 + (l*3+part)*60 + N),
--          lo, hi, defaut, courbe, format, io, famille (couleur comme le Twister), pas (1 = entier) }
DB.K = {
  { "out_vol", "Volume", 22, 22, 0, 2, 1, nil, "pct", nil, "play" },
  { "feedback", "Feedback", 19, 19, 0, 2, 1, nil, "pct", nil, "play" },
  { "mix", "Mix", 5, 5, 0, 1, 1, nil, "pct", nil, "play" },
  { "stereo", "Stereo", 21, 21, 0, 1, 0, nil, "pct", nil, "play" },
  { "degrad", "Degradation", 20, 20, 0, 1, 1, nil, "pct", nil, "play" },
  { "auto_thr", "Auto Seuil", 11, 11, 0.01, 0.8, 0.15, "log", "f2", nil, "play" },
  { "speed", "Speed", 3, 3, 0.25, 4, 1, "log", "x", nil, "pitch" },
  { "pitch", "Pitch", 4, 4, -24, 24, 0, nil, "st", nil, "pitch" },
  { "scale", "Scaler", 70, "x3", 0, 9, 0, nil, "L:Free_Demi-ton_Ton_Penta_Majeure_Min harm_Min mel_Diminuee_Augmentee_Octave", nil, "pitch", 1 },
  { "grain", "Grain", 6, 6, 20, 2000, 80, "log", "ms", nil, "pitch" },
  { "grain_fade", "Grain Fade", 13, 13, 5, 50, 25, nil, "n", nil, "pitch" },
  { "rec_dens", "Rec Density", 29, 29, 0, 100, 100, nil, "n", nil, "play" },
  { "dens_len", "Rec Dens Long.", 30, 30, 0, 6, 2, nil, "int", nil, "play", 1 },
  { "in", "In", 0, 0, 0, 1, 0, nil, "pct", "in", "inout" },
  { "out", "Out", 0, 0, 0, 1, 1, nil, "pct", "out", "inout" },
  { "width", "Width", 0, 0, 0, 1, 1, nil, "pct", "width", "inout" },
  { "io_frac", "Quantize In/Out", 59, 25, 0, 9, 0, nil, "L:Free_1/2_1/3_1/4_1/6_1/8_1/12_1/16_1/32_1/64", nil, "inout", 1 },
  { "act_q", "Action Quantize", 73, "z0", 0, 6, 0, nil, "L:Instant_1/16_1/8_1/4_1 cycle_2 cycles_4 cycles", nil, "inout", 1 },
  { "fade", "Fade", 7, 7, 0, 500, 10, nil, "ms", nil, "inout" },
  { "br_mix", "BR Dry/Wet", 60, 194, 0, 1, 1, nil, "pct", nil, "inout" },
  { "warp_grid", "Warp Grille", 65, 157, 0, 5, 3, nil, "L:1/4_1/8_1/12_1/16_1/24_1/32", nil, "inout", 1 },
  { "warp_force", "Warp Force", 66, 158, 0, 100, 100, nil, "n", nil, "inout" },
  { "sl_mix", "Slicer Dry/Wet", 61, 193, 0, 1, 1, nil, "pct", nil, "slicer" },
  { "sl_dens", "Slice Density", 71, "x8", 0, 100, 100, nil, "n", nil, "slicer" },   -- 30 nov. : slices jouees (Rec Density a part)
  { "sl_steps", "Slicer Steps", 47, 167, 1, 32, 8, nil, "int", nil, "slicer", 1 },
  { "sl_rate", "Slicer Rate", 15, 15, 0, 5, 3, nil, "int", nil, "slicer", 1 },
  { "sl_grid", "Slicer Grid", 33, 33, 0, 9, 3, nil, "L:1/4_1/8_1/12_1/16_1/24_1/32_1/48_1/64_1/96_1/128", nil, "slicer", 1 },
  { "sl_decay", "Slice Decay", 16, 16, 4, 2000, 150, "log", "ms", nil, "slicer" },
  { "sl_attack", "Slice Attack", 55, 174, 0, 100, 0, nil, "int", nil, "slicer", 1 },
  { "sl_max", "Max Slices", 48, 168, 0, 32, 16, nil, "int", nil, "slicer", 1 },
  { "sl_pitch", "Slicer PSpread", 34, 34, 0, 100, 0, nil, "n", nil, "slicer" },
  { "sl_detect", "Slicer Detect", 50, 165, 0.001, 0.8, 0.01, "log", "f3", nil, "slicer" },
  { "cl_mix", "Cloud Dry/Wet", 36, 36, 0, 1, 1, nil, "pct", nil, "cloud" },
  { "cl_dens", "Cloud Density", 26, 26, 0, 1, 0.5, nil, "pct", nil, "cloud" },
  { "cl_size", "Cloud Size", 62, 190, 1, 1000, 80, "log", "ms", nil, "cloud" },
  { "cl_pos", "Cloud Pos", 38, 38, 0, 100, 50, nil, "n", nil, "cloud" },
  { "cl_spread", "Cloud Spread", 28, 28, 0, 1, 0.1, nil, "pct", nil, "cloud" },
  { "cl_agit", "Cloud Agitation", 27, 27, 0, 1, 0, nil, "pct", nil, "cloud" },
  { "cl_pitch", "Cloud PSpread", 35, 35, 0, 100, 0, nil, "n", nil, "cloud" },
  { "cl_diff", "Cloud Diffuse", 64, 192, 0, 1, 0, nil, "pct", nil, "cloud" },
  { "cl_lfo_s", "Cloud LFO forme", 39, 39, 0, 3, 0, nil, "L:Sine_Saw_InvSaw_Random", nil, "cloud", 1 },
  { "cl_lfo_r", "Cloud LFO Rate", 40, 40, 0.1, 4, 1, nil, "f2", nil, "cloud" },
  { "cl_lfo_d", "Cloud LFO Depth", 41, 41, 0, 100, 0, nil, "n", nil, "cloud" },
  { "cl_smooth", "Cloud LFO Smooth", 68, "x0", 0, 1, 0, nil, "pct", nil, "cloud" },
}
-- bouton : { id, libelle, cmd (+48), bit de DB.flags (ancien), arg, famille, etat ("pN"/"xN"/n = lu > 0.5 ; "s5" = etat == 5), tog (param a basculer) }
DB.B = {
  { "rec", "REC / DUB", 1, nil, nil, "play" }, { "stop_play", "STOP / PLAY", 3, nil, nil, "play" },
  { "clear", "CLEAR", 2, nil, nil, "play" }, { "clear_full", "CLEAR FULL", 11, nil, nil, "play" },
  { "undo", "UNDO", 14, nil, nil, "play" }, { "redo", "REDO", 15, nil, nil, "play" },
  { "restart", "RESTART", 16, nil, nil, "play" }, { "rerec", "RE-REC", 17, nil, nil, "play" },
  { "replace", "REPLACE", 9, nil, nil, "play" }, { "auto_rep", "AUTO-REPLACE", 10, nil, nil, "play", "s5" },
  { "multiply", "MULTIPLY", 13, nil, nil, "play" }, { "one_shot", "ONE-SHOT", 18, nil, nil, "play" },
  { "reset", "RESET", 24, nil, nil, "play" },
  { "reverse", "REVERSE", 50, 1, nil, "play" }, { "rec_dub", "REC>DUB (mode)", 53, nil, nil, "play", "rd" }, { "pingpong", "PING-PONG", 5, 2, nil, "play" },
  { "mute", "MUTE", 37, 32, nil, "play" }, { "auto", "AUTO REC", 49, 64, nil, "play" },
  { "dub_ad", "DUB A / D", 39, nil, nil, "play", "159" },
  { "link", "LINK P/S", 8, nil, nil, "pitch", "p6" },
  { "speed_m", "SPEED -1 OCT", 20, nil, -12, "pitch" }, { "speed_p", "SPEED +1 OCT", 20, nil, 12, "pitch" },
  { "pitch_m12", "PITCH -12", 21, nil, -12, "pitch" }, { "pitch_p12", "PITCH +12", 21, nil, 12, "pitch" },
  { "pitch_m1", "PITCH -1", 21, nil, -1, "pitch" }, { "pitch_p1", "PITCH +1", 21, nil, 1, "pitch" },
  { "io_mode", "OUT / WIDTH", nil, nil, nil, "inout", "w" },
  { "full_loop", "FULL LOOP", 22, nil, nil, "inout" }, { "quant", "QUANTISE IN/OUT", 23, nil, nil, "inout" },
  { "beat_rep", "BEAT REPEAT", 33, 16, nil, "inout" }, { "warp", "WARP", 38, nil, nil, "inout", "156" },
  { "slicer", "SLICER", 6, 4, nil, "slicer" }, { "sl_link", "SLICER LINK", nil, nil, nil, "slicer", "177", 58 },
  { "sl_src", "SLICER TRANS / GRID", nil, nil, nil, "slicer", "32", 32 },
  { "cloud", "CLOUD", 7, 8, nil, "cloud" }, { "cl_freeze", "CLOUD FREEZE", nil, nil, nil, "cloud", "191", 63 },
  { "cl_posmode", "CLOUD POS LINK", nil, nil, nil, "cloud", "37", 37 },
  -- 5 dec. : rappel d'un preset du Slicer (comme les boutons 1..4 de l'onglet Slicer) ; allume = preset courant du looper
  { "sl_pre1", "PRESET SLICER 1", nil, nil, nil, "slicer", "pre1" }, { "sl_pre2", "PRESET SLICER 2", nil, nil, nil, "slicer", "pre2" },
  { "sl_pre3", "PRESET SLICER 3", nil, nil, nil, "slicer", "pre3" }, { "sl_pre4", "PRESET SLICER 4", nil, nil, nil, "slicer", "pre4" },
}
-- 9 dec. : OBJETS GLOBAUX (pas d'un looper) : commandes pretes (= lignes de rush executees par Scenario, sauf ALL NOTES OFF),
-- tes rushes (boutons ; rushes continus = knobs / sliders) et la COMMANDE LIBRE (bouton « t:<ligne de rush> », tapee dans le Dashboard).
-- { id, libelle, famille, ligne de rush, allume si ("lpN" page Launchpad / "twN" page Twister / "gmN" gmem N > 0.5), mode force }
DB.GC = {
  { "g_clearall", "CLEAR TOUS", "global", "clearall" }, { "g_clearallf", "CLEAR TOUS (3 PARTS)", "global", "clearallfull" },
  -- 10 dec. : SYNC = BASCULE (engage / libere), allume quand la synchro est engagee ; UNSYNC / UNSYNC 3 PARTS gardes (anciennes
  -- dispositions) mais renommes « ancien »
  { "g_startsync", "START SYNC (MSV3)", "global", "startsync", "gm94" },
  { "g_autosync", "AUTO-SYNC (MSV3)", "global", "autosync", "gm95" },
  { "g_launch", "LAUNCH / GO", "global", "launch" },
  { "g_lnext", "LOOPER SUIVANT", "global", "sel next" },
  { "g_lprev", "LOOPER PRECEDENT", "global", "sel prev" },
  { "g_sync", "SYNC (bascule)", "global", "sync", "sy1" }, { "g_unsync", "UNSYNC (ancien : utilise SYNC)", "global", "unsync" },
  { "g_syncall", "SYNC 3 PARTS (bascule)", "global", "syncall", "sy1" }, { "g_unsyncall", "UNSYNC 3 PARTS (ancien)", "global", "unsyncall" },
  { "g_drop", "DROP", "global", "drop" }, { "g_xtpo", "TEMPO x2", "global", "xtpo" }, { "g_dtpo", "TEMPO / 2", "global", "/tpo" },
  { "g_ano", "ALL NOTES OFF", "global", nil },
  { "g_exclu", "EXCLU (double appui = SUPER EXCLU)", "global", "exclu" }, { "g_sexclu", "SUPER EXCLU", "global", "sexclu" },
  { "g_inputs", "RANGEE DU HAUT EN ENTREES", "global", "inputs", "gm6063", "t" }, { "g_inst", "EDITER L'INSTRUMENT", "global", "inst" },
  { "g_drum", "BATTEUR MARCHE / ARRET", "drum", "drum" }, { "g_drumf", "BATTEUR FILL", "drum", "drum fill" },
  { "g_moff", "MODULATION : ARRETER CELLE VISEE", "mod", "moff" }, { "g_mclear", "MODULATION : TOUT ARRETER", "mod", "all mclear" },
  { "g_mwin", "FENETRE MODULATIONS", "mod", "mwin" },
  { "g_lp1", "LAUNCHPAD : MAIN", "pages", "go lp 1", "lp1" }, { "g_lp2", "LAUNCHPAD : ROUTING IN", "pages", "go lp 2", "lp2" },
  { "g_lp3", "LAUNCHPAD : ROUTING LOOPERS", "pages", "go lp 3", "lp3" }, { "g_lp4", "LAUNCHPAD : RUSHES", "pages", "go lp 4", "lp4" },
}
for n, nm in ipairs({ "IN / OUT", "PITCH / SPEED", "VOLUME / FEEDBACK", "SLICER", "CLOUD", "EFFETS", "CUSTOM", "AFFICHAGE", "LOOPER", "MODULATION" }) do
  DB.GC[#DB.GC + 1] = { "g_tw" .. n, "TWISTER : " .. nm, "pages", "go t" .. n, "tw" .. n }
end
DB.GCI = {}
for _, g in ipairs(DB.GC) do DB.GCI[g[1]] = g end
DB.RS = { rev = nil, list = {} }
DB.TXV = {}                                           -- valeur des knobs « commande libre » : TXV[id][cle] (republiee pour les autres appareils)
DB.RXV = {}                                           -- valeur affichee des knobs de rush continu : RXV[id][cle]
-- 9 dec. : cle de memoire d'un knob = looper selectionne (la valeur suit la selection), 0 si le texte vise lui-meme (l3, g2, in1, all)
function DB.tgt(tx)
  tx = (tx or ""):lower()
  return tx:match("^%s*l%d") ~= nil or tx:match("^%s*g%d") ~= nil or tx:match("^%s*in%s*%d") ~= nil or tx:match("^%s*all%f[%A]") ~= nil
end
function DB.vkey(tx) return DB.tgt(tx) and 0 or DB.sel() end
-- 9 dec. : diagnostic des knobs d'envoi aux (fichier Dripsody_dash_diag.txt du dossier de REAPER, reecrit quand il change, 1 fois / 2 s max)
function DB.rdiag_tick()
  local t = reaper.time_precise()
  if t - (DB.rdt or 0) < 2 then return end
  DB.rdt = t
  local L = { "Dashboard : knobs commande libre / rushes continus  (pont 9dec-auxdiag)", "selection L" .. DB.sel() ..
    "  nb d'aux " .. (reaper.gmem_read(6099) or 0) .. "  1re piste aux " .. (reaper.gmem_read(6098) or 0) }
  local function one(lab, tx)
    DB.rdiag = "-"
    local x = DB.realx(tx)
    L[#L + 1] = string.format("%s « %s » -> %s | %s", lab, tx or "?", x and string.format("%.3f", x) or "valeur gardee", DB.rdiag)
  end
  for _, o in ipairs(DB.txk or {}) do one("commande", DB.udec(o:sub(3))) end
  for _, r in ipairs(DB.rushes()) do if r[3] then one("rush " .. r[1], r[6]) end end
  local s = table.concat(L, "\n")
  if s:gsub("%d+%.%d+", "") == (DB.rds or ""):gsub("%d+%.%d+", "") and t - (DB.rdw or 0) < 10 then return end
  DB.rds, DB.rdw = s, t
  local f = io.open(reaper.GetResourcePath() .. "/Dripsody_dash_diag.txt", "w")
  if f then f:write(os.date("%H:%M:%S"), "\n", s, "\n"); f:close() end
end
-- 9 dec. : knob d'un ENVOI AUX (« aux2 -80db..0db », « l3 aux 1 0..1 », « in2 aux3 -40..0db ») : position lue sur le VRAI niveau
-- publie par le Launchpad (gmem 6100 + (i-1)*8 + (a-1) loopers, 6164 + (k-1)*8 + (a-1) entrees ; > 0 ouvert, < 0 ferme, 0 = pas d'envoi)
-- -> le knob suit aussi un « aux cut », le Launchpad, 8Waves... ; nil = texte d'une autre forme (valeur gardee par le pont)
function DB.realx(tx)
  tx = (tx or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local who, n, rest = tx:match("^(%a*)(%d*)%s*(.*)$")
  local base, i = 6100, DB.sel()
  local insel = tonumber(reaper.GetExtState("nowundo_vl", "sel_in")) or 0   -- 10 dec. : entree choisie (derniere selection = entree)
  if insel < 1 or insel > 8 then insel = 0 end
  if who == "l" and n ~= "" then i = tonumber(n)
  elseif who == "in" and n ~= "" then base, i = 6164, tonumber(n)
  elseif who == "in" and n == "" and insel > 0 then           -- « in aux2 0..1 » = ENTREE CHOISIE (comme le Scenario) : avant, aucune lecture -> le knob perdait sa valeur
    base, i = 6164, insel; rest = rest:match("^aux") and rest or ("aux" .. rest)
  elseif who == "" or who == "aux" then                       -- « aux2 ... » ou « aux 2 ... »
    rest = tx
    if reaper.GetExtState("nowundo_vl", "sel_kind") == "in" and insel > 0 then base, i = 6164, insel end   -- sans cible + entree choisie : l envoi de CETTE entree
  else DB.rdiag = "cible non lue (" .. who .. n .. ")"; return nil end   -- g2 / all / autre mot : pas de lecture
  local a, lo, ulo, hi, uhi = rest:match("^aux%s*([1-8])%s+(%-?%d+%.?%d*)(%a*)%s*%.%.%s*(%-?%d+%.?%d*)(%a*)$")
  if not a or not i or i < 1 or i > 8 then DB.rdiag = "pas de la forme « [l3|in2] aux N a..b »"; return nil end
  a, lo, hi = tonumber(a), tonumber(lo), tonumber(hi)
  if a > (reaper.gmem_read(6099) or 0) then DB.rdiag = "aux" .. a .. " inconnue (nb d'aux publie par le Launchpad = " .. (reaper.gmem_read(6099) or 0) .. ")"; return nil end
  local v = reaper.gmem_read(base + (i - 1) * 8 + (a - 1)) or 0
  DB.rdiag = string.format("%s%d aux%d gmem[%d] = %.4f", base == 6100 and "L" or "IN", i, a, base + (i - 1) * 8 + (a - 1), v)
  v = v > 0 and v or 0                                       -- ferme (ou pas d'envoi) = silence
  local x
  if (uhi ~= "" and uhi or ulo) == "db" then                -- courbe de fader (racine cubique du niveau), comme le Scenario
    local function fp(d) return d <= -150 and 0 or (10 ^ (d / 20)) ^ (1 / 3) end
    local pa, pb = fp(lo), fp(hi)
    if pb == pa then return nil end
    x = (v ^ (1 / 3) - pa) / (pb - pa)
  else
    if hi == lo then return nil end
    x = (v - lo) / (hi - lo)
  end
  return math.max(0, math.min(1, x))
end
function DB.rushes()                                  -- tes rushes (liste de Scenario) : { id, nom, continu }
  local rev = reaper.GetExtState("NowUndo_Macros", "rev") .. "#" .. #(reaper.GetExtState("NowUndo_Macros", "set") or "")
  if rev == DB.RS.rev then return DB.RS.list end
  DB.RS.rev, DB.RS.list = rev, {}
  local set = reaper.GetExtState("NowUndo_Macros", "set") or ""
  if not set:find("\nM\t") then                         -- liste pas encore publiee (Scenario jamais lance depuis REAPER) : copie de secours
    local f = io.open(reaper.GetResourcePath() .. "/Data/NowUndo_Macros/_autosave.txt", "r")
    if f then set = f:read("a") or ""; f:close() end
  end
  for line in set:gmatch("[^\r\n]+") do
    local id, nm, tx = line:match("^M\t(%d+)\t[^\t]*\t([^\t]*)\t([^\t]*)")
    if id then
      local lab = ((nm ~= "" and nm) or tx):gsub("[,|;~]", " "):sub(1, 28)
      DB.RS.list[#DB.RS.list + 1] = { tonumber(id), lab, tx:find("%d%a*%%?%s*%.%.%s*%-?%.?%d") ~= nil, DB.rfmt(tx), DB.tgt(tx), tx }
    end
  end
  return DB.RS.list
end
-- 9 dec. : affichage d'un rush continu = VRAIE valeur de sa 1re plage (« R:-80_0_db » : -80 dB .. 0 dB), pas 0..100 %
function DB.rfmt(tx)
  local a, ua, b, ub = tx:match("(%-?%d+%.?%d*)(%a*%%?)%s*%.%.%s*(%-?%d+%.?%d*)(%a*%%?)")
  if not a then return "pct" end
  return "R:" .. a .. "_" .. b .. "_" .. (((ub ~= "" and ub) or ua):lower():gsub("[^%a%%]", ""))
end
function DB.udec(x) return (x:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
function DB.mtx(text, gst, md)                        -- une ligne de rush a executer par Scenario
  local q = reaper.GetExtState("NowUndo_Scn", "mtx")
  reaper.SetExtState("NowUndo_Scn", "mtx", q .. text:gsub("[\t\r\n]", " ") .. "\t" .. string.format("%.3f", reaper.time_precise()) .. "\t" .. (gst or "") .. "\t" .. (md or "") .. "\n", false)
end
function DB.mcr(rid, gst, md)                         -- un de tes rushes, avec le mode du bouton
  local q = reaper.GetExtState("NowUndo_Scn", "mcr")
  reaper.SetExtState("NowUndo_Scn", "mcr", q .. string.format("%d\t\t%.3f\t%s\t%s\t0\n", rid, reaper.time_precise(), gst or "", md or "n"), false)
end
-- bouton global : down = appui (true) / relachement (false) ; md = n | t | g
function DB.gbtn(id, down, md)
  local gst = (md == "g") and (down and "on" or "off") or ""
  if md ~= "g" and not down then return end
  local rid = tonumber(id:match("^rush_(%d+)$") or "")
  if rid then DB.mcr(rid, gst, md) return end
  local tx = id:match("^t:(.+)$")
  if tx then DB.mtx(DB.udec(tx), gst, md) return end
  local g = DB.GCI[id]
  if not g or not down then return end
  if id == "g_ano" then reaper.Main_OnCommand(40345, 0) return end
  if id == "g_exclu" then   -- 10 dec. : 1 appui = EXCLU (bascule), 2e appui dans les 0,4 s = SUPER EXCLU
    local t = reaper.time_precise()
    if DB.XT and t - DB.XT < 0.4 then DB.XT = nil; DB.mtx("sexclu", "", "n") else DB.XT = t; DB.mtx("exclu", "", "n") end
    return
  end   -- REAPER : All notes off (toutes les sorties / plugins)
  DB.mtx(g[4], "", g[6] or "n")
end
function DB.glit(g)                                   -- page affichee = bouton allume
  if not g[5] then                                      -- 10 dec. : sans regle ecrite, allumage = etat reel de la fonction (comme les pads du Launchpad)
    local w = tostring(g[4] or ""):match("^(%S+)")
    local function es(k) return reaper.GetExtState("nowundo_vl", k) or "" end
    if w == "inhib" then return es("group_inhibit_ml") == "1" end
    if w == "launch" then return es("launch") == "1" end
    if w == "exclu" then return es("excl_state") ~= "" end
    if w == "sexclu" then return es("excl_state") == "2" end
    return false
  end
  local kind, n = g[5]:match("^(%a+)(%d+)$")
  if kind == "gm" then return reaper.gmem_read(tonumber(n)) > 0.5 end
  if kind == "sy" then                                  -- 10 dec. : synchro Master Sync engagee sur une des 3 parts (gmem 0 / 10 / 20 = 1 maitre looper, 2 Host)
    if (reaper.GetExtState("nowundo_vl", "sync_state") or "") ~= "" then return true end   -- publie par le Launchpad (meme etat que son pad SYNC)
    for p = 0, 2 do local v = reaper.gmem_read(p * 10) or 0; if v >= 0.5 and v < 2.5 then return true end end
    return false
  end
  if kind == "lp" then return reaper.GetExtState("nowundo_vl", "active_page") == n end
  return reaper.GetExtState("nowundo_vl", "fighter_page") == n
end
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
  if g == 0 or (reaper.GetExtState("nowundo_vl", "group_inhibit") == "1" or reaper.GetExtState("nowundo_vl", "group_inhibit_ml") == "1") then return { i } end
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
    if g >= 1 and g <= 4 and reaper.GetExtState("nowundo_vl", "group_inhibit") ~= "1" and reaper.GetExtState("nowundo_vl", "group_inhibit_ml") ~= "1" then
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
-- In / Out / Width (REGLE ABSOLUE, comme le Twister) : mode Out = AUTONOMES (In = commande 1, Out = commande 2) ;
-- mode Width (gmem 6070 + L publie par le Twister, ou Beat Repeat actif) = AIMANTES : In decale la fenetre (commande 5,
-- In borne a longueur - width), le knob Out regle la largeur (commande 3). L'objet Width regle toujours la largeur (commande 3).
function DB.wmode(i)
  return (reaper.gmem_read(6070 + i) or 0) > 0.5 or (reaper.gmem_read(DB.gb(i) + 189) or 0) > 0.5
end
function DB.io(i, which, n)
  local b = DB.gb(i)
  local len = NU_IO(b, 46)
  if len <= 0 then return end
  local in_s, w_s = NU_IO(b, 44), NU_IO(b, 45)
  local wm = DB.wmode(i)
  if which == "in" and wm then
    reaper.gmem_write(b + 161, math.max(0, math.min(math.max(0, len - w_s), n * len))); reaper.gmem_write(b + 160, 5)
  elseif which == "in" then
    reaper.gmem_write(b + 161, math.max(0, math.min(math.min(len, in_s + w_s), n * len))); reaper.gmem_write(b + 160, 1)
  elseif which == "out" and not wm then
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
       + (DB.wmode(i) and 128 or 0)                      -- 30 nov. : mode Width (In / Out aimantes)
end
function DB.kval(i, k)
  local b = DB.gb(i)
  if k[10] then
    local len = NU_IO(b, 46)
    if len <= 0 then return k[7] end
    local s, w = NU_IO(b, 44), NU_IO(b, 45)
    if k[10] == "in" then return clamp(s / len, 0, 1) elseif k[10] == "out" and not DB.wmode(i) then return clamp((s + w) / len, 0, 1) end
    return clamp(w / len, 0, 1)
  end
  return DB.rd(i, k[4])
end
-- lecture : nombre = bloc du looper + n ; "xN" = zone 112000 ; "pN" = zone des 60 parametres (110000)
function DB.rd(i, off)
  local b, part = lv_base(i - 1)
  if type(off) == "number" then return reaper.gmem_read(b + off) or 0 end
  local z, n = tostring(off):match("^(%a?)(%d+)$"); n = tonumber(n) or 0
  local slot = (i - 1) * 3 + (part or 1) - 1
  if z == "x" then return reaper.gmem_read(112000 + slot * 20 + n) or 0 end
  if z == "z" then return reaper.gmem_read(127000 + i - 1) or 0 end
  if z == "p" then return reaper.gmem_read(110000 + slot * 60 + n) or 0 end
  return reaper.gmem_read(b + n) or 0
end
-- etat d'un bouton (nil = pas d'etat)
function DB.bon(i, b)
  if b[4] then return (DB.flags(i) & b[4]) ~= 0 end
  if not b[7] then return nil end
  if b[7] == "w" then return (reaper.gmem_read(6070 + i) or 0) > 0.5 end   -- mode Width du looper (partage avec le Twister)
  if b[7] == "rd" then return (reaper.gmem_read(6090) or 0) > 0.5 end        -- 9 dec. (soir) : mode REC>DUB (global, gmem 6090)
  local pk = b[7]:match("^pre(%d)$")                   -- preset Slicer courant (gmem bloc + 169)
  if pk then return math.floor((reaper.gmem_read(DB.gb(i) + 169) or 1) + 0.5) == tonumber(pk) end
  local st = b[7]:match("^s(%d+)$")
  if st then return math.floor((reaper.gmem_read(DB.gb(i) + 2) or 0) + 0.5) == tonumber(st) end
  return DB.rd(i, b[7]) > 0.5
end
-- action d'un bouton sur le looper i : want = etat voulu (gate) ou nil (bascule / action) ; on = etat actuel
DB.HELD = {}   -- boutons de pas tenus (remise a zero par accord)
DB.CHORD = { pitch_m1 = { "pitch", -1 }, pitch_p1 = { "pitch", 1 }, pitch_m12 = { "pitch", -1 }, pitch_p12 = { "pitch", 1 },
             speed_m = { "speed", -1 }, speed_p = { "speed", 1 } }
DB.GR, DB.GT = {}, {}                                  -- 5 dec. : relachements GATE differes, heure du dernier appui GATE
function DB.bact(i, b, want, on)
  local pk = b[1]:match("^sl_pre(%d)$")
  if pk then if want ~= false then DB.param(i, 49, tonumber(pk)) end   -- rappel du preset (rien au relachement en GATE)
  elseif b[1] == "io_mode" then reaper.gmem_write(6070 + i, ((want == nil) and not on or want) and 1 or 0)
  elseif b[8] then DB.param(i, b[8], (want == nil) and ((on and 0) or 1) or (want and 1 or 0))
  elseif b[1] == "mute" then DB.cmd(i, 37, want == nil and 0 or (want and 1 or 2))
  elseif b[1] == "warp" and want ~= nil then DB.cmd(i, 38, want and 1 or 2)
  elseif b[1] == "dub_ad" then DB.cmd(i, 39, want == nil and 0 or (want and 1 or 2))   -- 10 dec. : bascule = arg 0 (sans lui un ancien argument 1 / 2 de gmem +49 forcait D : « a/d ne bascule plus »)
  else DB.cmd(i, b[3], b[5]) end
end
function DB.gflush()
  if not next(DB.GR) then return end
  local now = reaper.time_precise()
  for key, r in pairs(DB.GR) do
    if now >= r.t then
      DB.GR[key] = nil
      local on = DB.bon(r.i, r.b)
      if on then DB.bact(r.i, r.b, false, on) end
    end
  end
end
-- une commande de la page : V,cible,id,valeur | B,cible,id,1|0,mode (n|g) | M (enregistrer le modele)
function DB.run(c)
  if c:sub(1, 2) == "L," then                         -- 9 dec. : MIDI Learn d'un objet : L,cible,fonction,k|b,mode,nom (encode) ; L,- = annuler
    local s, f, kind, mode, nm = c:match("^L,([^,]*),([^,]+),([kb]),([^,]*),?(.*)$")
    local q = ""
    if s then
      local key = s .. "~" .. f .. "~" .. (kind == "k" and "k" or ((mode ~= "" and mode) or "n"))
      q = table.concat({ key, s, f, kind, mode, (DB.udec(nm or ""):gsub("[\t\r\n]", " ")), string.format("%.3f", reaper.time_precise()) }, "\t")
    end
    reaper.SetExtState("NowUndo_MIDILearn", "db_learn", q, false)
    return
  end
  local op, sc, id, v, md = c:match("^(%a),?([^,]*),?([^,]*),?([^,]*),?([^,]*)$")
  local rk = op == "V" and tonumber(id:match("^rush_(%d+)$") or "")
  if rk then                                          -- 9 dec. : rush continu (0..1, lu par Scenario)
    local x = tonumber(v)
    if x then
      x = clamp(x, 0, 1)
      reaper.SetExtState("NowUndo_Scn", "cx_" .. rk, string.format("%.4f", x), false)
      local tg = false
      for _, r in ipairs(DB.rushes()) do if r[1] == rk then tg = r[5] end end
      DB.RXV[rk] = DB.RXV[rk] or {}
      DB.RXV[rk][tg and 0 or DB.sel()] = x
    end
    return
  end
  if op == "V" and id:match("^t:.") then              -- 9 dec. : knob « commande libre » (texte avec plage a..b) : x 0..1
    local x = tonumber(v)
    if x then
      x = clamp(x, 0, 1)
      DB.TXV[id] = DB.TXV[id] or {}
      DB.TXV[id][DB.vkey(DB.udec(id:sub(3)))] = x
      DB.mtx(DB.udec(id:sub(3)), string.format("%.4f", x), "x")
    end
    return
  end
  if op == "B" and (DB.GCI[id] or id:match("^rush_%d+$") or id:match("^t:")) then   -- 9 dec. : bouton global
    local mm = (md ~= "" and md) or "n"
    if id:match("^rush_%d+$") or id:match("^t:") then            -- 10 dec. : mode AUTO par defaut (n = Auto, x = Normal explicite)
      if mm == "n" then mm = "a" elseif mm == "x" then mm = "n" end
    end
    DB.gbtn(id, v == "1", mm)
    return
  end
  if op == "V" then
    local k, x = DB.KI[id], tonumber(v)
    if not k or not x then return end
    x = clamp(x, math.min(k[5], k[6]), math.max(k[5], k[6]))
    if k[12] then x = math.floor(x + 0.5) end
    for _, i in ipairs(DB.targets(sc)) do
      if k[10] then DB.io(i, k[10], x) else DB.param(i, k[3], x) end
    end
  elseif op == "B" then
    local b, down = DB.BI[id], v == "1"
    if not b then return end
    local now = reaper.time_precise()
    if down and (b[1] == "clear" or b[1] == "clear_full") and sc ~= "a" then   -- 10 dec. : DOUBLE appui sur CLEAR = clear des 8 loopers (le 1er appui a deja vide la cible)
      local k = "clr:" .. b[1]
      if DB.XT2 and DB.XT2[k] and now - DB.XT2[k] < 0.4 then
        DB.XT2[k] = nil
        DB.mtx(b[1] == "clear" and "clearall" or "clearallfull", "", "n")
        return
      end
      DB.XT2 = DB.XT2 or {}; DB.XT2[k] = now
    end
    if down and b[1] == "rec" and sc ~= "a" and (reaper.GetExtState("nowundo_vl", "excl_state") or "") ~= "" then   -- 10 dec. : mode EXCLU : le REC passe par le Launchpad (differe au point de synchro, groupes qui jouent stoppes)
      local q = reaper.GetExtState("NowUndo_VLcmd", "q")
      reaper.SetExtState("NowUndo_VLcmd", "q", q .. "dashrec_" .. (tonumber(sc) or 0) .. "\t" .. string.format("%.3f", reaper.time_precise()) .. "\n", false)
      return
    end
    if down and b[1] == "stop_play" and sc ~= "a" and (reaper.GetExtState("nowundo_vl", "excl_state") or "") ~= "" then   -- 10 dec. : mode EXCLU, looper ARRETE : PLAY passe par le Launchpad (meme bascule que REC, mais en lecture)
      local i1 = DB.targets(sc)[1]
      if i1 and math.floor((reaper.gmem_read(DB.gb(i1) + 2) or 0) + 0.5) == 0 and (reaper.gmem_read(DB.gb(i1) + 46) or 0) > 0 then
        local q = reaper.GetExtState("NowUndo_VLcmd", "q")
        reaper.SetExtState("NowUndo_VLcmd", "q", q .. "dashplay_" .. (tonumber(sc) or 0) .. "\t" .. string.format("%.3f", reaper.time_precise()) .. "\n", false)
        return
      end
    end
    local ch = DB.CHORD[b[1]]
    if ch then   -- 10 dec. : Pitch -1 + Pitch +1 (ou -12 / +12) tenus ensemble = remise a zero du pitch ; Speed -1 oct + +1 oct = vitesse x1
      local mine, other = ch[1] .. ":" .. ch[2], ch[1] .. ":" .. -ch[2]
      if not down then DB.HELD[mine] = nil
      else
        local to = DB.HELD[other]
        DB.HELD[mine] = now
        if to and now - to < 6 then
          for _, i in ipairs(DB.targets(sc)) do DB.param(i, ch[1] == "pitch" and 4 or 3, ch[1] == "pitch" and 0 or 1) end
          return
        end
      end
    end
    for _, i in ipairs(DB.targets(sc)) do
      local on = DB.bon(i, b)
      local key = i .. ":" .. b[1]
      if md == "g" and on ~= nil then                  -- GATE : allume a l'appui, eteint au relachement
        -- 5 dec. : appui COURT (doigt, clic rapide) : appui et relachement arrivaient dans le MEME cycle -> l'etat relu au relachement
        -- etait encore l'ancien (rien n'etait eteint) et deux commandes ecrites dans le meme cycle s'ecrasaient : le bouton restait
        -- allume. Le relachement est donc differe (>= 80 ms apres l'appui) et applique avec l'etat a jour (DB.gflush).
        if down then
          DB.GR[key] = nil                               -- nouvel appui avant le relachement differe : on garde allume
          if not on then DB.bact(i, b, true, on); DB.GT[key] = now end
        else
          DB.GR[key] = { i = i, b = b, t = math.max(now, (DB.GT[key] or 0) + 0.08) }
        end
      elseif down then
        DB.bact(i, b, nil, on)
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
  elseif op == "X" then                              -- 30 nov. : clear all presets du Slicer du looper n (commande 44)
    local n = tonumber(sc); if n and n >= 1 and n <= 8 then DB.cmd(n, 44) end
  elseif op == "E" or op == "I" then                 -- export / import en fichier : dialogue ouvert par le Launchpad (sur le PC)
    local n = tonumber(sc)
    if n and n >= 1 and n <= 8 then
      local q = reaper.GetExtState("NowUndo_VLcmd", "q")
      reaper.SetExtState("NowUndo_VLcmd", "q", q .. (op == "E" and "slexp_" or "slimp_") .. n .. "\t" .. string.format("%.3f", reaper.time_precise()) .. "\n", false)
    end
  elseif op == "O" then                              -- Slicer on / off du looper n
    local n = tonumber(sc); if n and n >= 1 and n <= 8 then DB.cmd(n, 6) end
  elseif op == "M" then
    local f = io.open(reaper.GetResourcePath() .. "/Data/NowUndo_Dashboard_model.txt", "w")
    if f then f:write(DB.lay); f:close() end
  end
end
-- 9 dec. : objets du Dashboard joues par le MIDI Learn (nowundo_tw/db_midi) : knob = 0..1 (le dernier par objet), bouton = comme la page
function DB.poll_midi()
  local raw = reaper.GetExtState(SECTION, "db_midi")
  if raw == "" then return end
  reaper.SetExtState(SECTION, "db_midi", "", false)
  local last, order = {}, {}
  for line in raw:gmatch("[^\n]+") do
    local s, f, x = line:match("^N,([^,]*),([^,]+),([%d%.]+)$")
    if s then
      local k = s .. "," .. f
      if not last[k] then order[#order + 1] = k end
      last[k] = tonumber(x)
    elseif line:match("^B,") then DB.run(line) end
  end
  for _, k in ipairs(order) do
    local s, f = k:match("^([^,]*),(.+)$")
    local x = math.max(0, math.min(1, last[k] or 0))
    if f:match("^rush_%d+$") or f:match("^t:") then
      DB.run("V," .. s .. "," .. f .. "," .. string.format("%.4f", x))
    else
      local kk = DB.KI[f]
      if kk then
        local lo, hi = kk[5], kk[6]
        local v = (kk[8] == "log") and lo * (hi / lo) ^ x or lo + x * (hi - lo)
        if kk[12] then v = math.floor(v + 0.5) end
        DB.run("V," .. s .. "," .. f .. "," .. string.format("%.6g", v))
      end
    end
  end
end
-- 9 dec. : RETOUR vers le controleur : etat reel des objets appris (lu dans NowUndo_MIDILearn/db_maps), publie pour le MIDI Learn
-- dans NowUndo_MIDILearn/db_fb = "cle=0..127|..." (knob = valeur, bouton = 127 allume / 0 eteint ; rien = pas d'etat connu)
function DB.blit(i, f)
  local b = DB.BI[f]
  local on = b and DB.bon(i, b)
  if on ~= nil then return on end
  local st = math.floor((reaper.gmem_read(DB.gb(i) + 2) or 0) + 0.5)
  if f == "rec" then return st == 1 or st == 3 or st == 8 end
  if f == "stop_play" then return st >= 2 and st <= 6 end
  if f == "replace" then return st == 4 or st == 5 end
  if f == "multiply" then return st == 6 end
  return nil
end
-- 9 dec. (soir) : ALLUMAGE PAR REGLE des boutons de rush / commande ecrite (10e champ de l objet (1-based) dans la disposition) : meme regles que le web
DB.LEDR = {
  rec = function(st) return st == 1 or st == 3 or st == 7 or st == 8 end, overdub = function(st) return st == 3 end,
  play = function(st) return st >= 2 and st <= 6 end, replace = function(st) return st == 4 or st == 5 end,
  multiply = function(st) return st == 6 end, auto = function(_, fl) return fl & 64 ~= 0 end,
  rev = function(_, fl) return fl & 1 ~= 0 end, autorev = function(_, fl) return fl & 2 ~= 0 end,
  mute = function(_, fl) return fl & 32 ~= 0 end, slicer = function(_, fl) return fl & 4 ~= 0 end, cloud = function(_, fl) return fl & 8 ~= 0 end,
}
function DB.ledmap()                                    -- fonction (rush_N / t:...) -> regle, lu dans la disposition (cache tant qu'elle ne change pas)
  if DB._lm_src ~= DB.lay then
    DB._lm_src, DB._lm = DB.lay, {}
    for chunk in (DB.lay or ""):gmatch("[^;|]+") do
      local f = {}
      for w in ((chunk:match("~(.*)$") or chunk) .. ","):gmatch("([^,]*),") do f[#f + 1] = w end
      if f[1] == "btn" and (f[10] or "") ~= "" and DB.LEDR[f[10]] and ((f[6] or ""):match("^rush_") or (f[6] or ""):match("^t:")) then DB._lm[f[6]] = f[10] end
    end
  end
  return DB._lm
end
function DB.fbval(key)
  local s, f, md = key:match("^([^~]*)~([^~]+)~(.+)$")
  if not s then return nil end
  local i = tonumber(s) or DB.sel()
  i = math.max(1, math.min(8, math.floor(i)))
  if md == "k" then
    local x
    if f:match("^t:") then
      local m = DB.TXV[f]; x = DB.realx(DB.udec(f:sub(3))) or (m and m[DB.vkey(DB.udec(f:sub(3)))])
    elseif f:match("^rush_%d+$") then
      local rk = tonumber(f:sub(6))
      local tg = false
      local tx
      for _, r in ipairs(DB.rushes()) do if r[1] == rk then tg, tx = r[5], r[6] end end
      local m = DB.RXV[rk]; x = DB.realx(tx) or (m and m[tg and 0 or DB.sel()])
    else
      local k = DB.KI[f]
      if k then
        local v, lo, hi = DB.kval(i, k), k[5], k[6]
        if k[8] == "log" then x = math.log(math.max(v, lo) / lo) / math.log(hi / lo) else x = (v - lo) / (hi - lo) end
      end
    end
    return x and math.floor(math.max(0, math.min(1, x)) * 127 + 0.5)
  end
  local g, on = DB.GCI[f], nil
  local lr = DB.ledmap()[f]
  if lr then
    local st = math.floor((reaper.gmem_read(DB.gb(i) + 2) or 0) + 0.5)
    return DB.LEDR[lr](st, DB.flags(i)) and 127 or 0
  end
  if g then on = DB.glit(g)
  elseif f:match("^rush_%d+$") then
    local lit = "," .. (reaper.GetExtState("NowUndo_Macros", "lit") or "") .. ","
    on = lit:find("," .. f:match("%d+") .. ",", 1, true) ~= nil
  elseif not f:match("^t:") then on = DB.blit(i, f) end
  if on == nil then return nil end
  return on and 127 or 0
end
function DB.fb_tick()
  local raw = reaper.GetExtState("NowUndo_MIDILearn", "db_maps")
  local out = {}
  for key in raw:gmatch("|([^|=]+)=") do
    local v = DB.fbval(key)
    if v then out[#out + 1] = key .. "=" .. v end
  end
  local s = table.concat(out, "|")
  if s ~= DB.fbs then DB.fbs = s; reaper.SetExtState("NowUndo_MIDILearn", "db_fb", s, false) end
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
    p[#p + 1] = table.concat({ "K", k[1], k[2], k[5], k[6], k[7], k[8] or "lin", k[9], k[11] or "", k[12] or "" }, ",")
  end
  for _, b in ipairs(DB.B) do p[#p + 1] = table.concat({ "B", b[1], b[2], (b[4] or b[7]) and 1 or 0, b[6] or "" }, ",") end
  -- 9 dec. : globaux (6e champ "g" ; 7e = modes permis du bouton)
  for _, g in ipairs(DB.GC) do p[#p + 1] = table.concat({ "B", g[1], g[2], 0, g[3], "g", "" }, ",") end
  for _, r in ipairs(DB.rushes()) do
    p[#p + 1] = table.concat({ "B", "rush_" .. r[1], r[2], 0, "rush", "g", "ntgx" }, ",")
    if r[3] then p[#p + 1] = table.concat({ "K", "rush_" .. r[1], r[2], 0, 1, 0, "lin", r[4] or "pct", "rush", "", "g" }, ",") end
  end
  return table.concat(p, "|")
end
-- 10 dec. : « valeur au clear » d un knob / slider (10e champ de l objet dans la disposition, vide = rien) : quand un looper est vide
-- (compteur de clear du JSFX, 112000 + i*60 + 12), les objets qui le visent reprennent cette valeur (meme chemin qu un geste : DB.run "V").
function DB.clear_vals()
  if DB._cv_src ~= DB.lay then
    DB._cv_src, DB._cv = DB.lay, {}
    for chunk in (DB.lay or ""):gmatch("[^;|]+") do
      local f = {}
      for w in ((chunk:match("~(.*)$") or chunk) .. ","):gmatch("([^,]*),") do f[#f + 1] = w end
      if f[1] ~= "btn" and f[6] and f[6] ~= "" and tonumber(f[10] or "") then DB._cv[#DB._cv + 1] = { s = f[7] ~= "" and f[7] or "s", f = f[6], v = tonumber(f[10]) } end
    end
  end
  return DB._cv
end
function DB.clear_tick()
  DB.CC = DB.CC or {}
  for i = 1, 8 do
    local c = reaper.gmem_read(112000 + (i - 1) * 60 + 12) or 0
    local old = DB.CC[i]
    DB.CC[i] = c
    if old ~= nil and c ~= old and DB.alive(i) then
      local done = {}
      for _, o in ipairs(DB.clear_vals()) do
        local hit = false
        for _, k in ipairs(DB.targets(o.s)) do if k == i then hit = true end end
        local key = o.f
        if hit and (not o.f:match("^t:") and not o.f:match("^rush_") or not done[key]) then
          done[key] = true
          local sc = (o.f:match("^t:") or o.f:match("^rush_")) and o.s or tostring(i)   -- catalogue : CE looper ; commande libre / rush : sa cible
          DB.run("V," .. sc .. "," .. o.f .. "," .. string.format("%.5g", o.v))
        end
      end
    end
  end
end
function DB.tick(t)
  DB.poll_save()                                     -- avant les commandes : « enregistrer comme modele » prend la derniere disposition
  DB.poll_cmd()
  DB.poll_midi()
  DB.gflush()
  DB.pflush()
  DB.clear_tick()
  if t - DB.pt > 1 then                                -- projet change (onglet / ouverture) : disposition relue
    DB.pt = t
    local pj = reaper.EnumProjects(-1)
    local key = tostring(pj) .. "|" .. (reaper.GetProjectName and reaper.GetProjectName(pj) or "")
    if key ~= DB.proj then DB.proj = key; DB.load() end
  end
  if t - DB.ct > 2 then DB.ct = t; reaper.SetExtState(SECTION, "db_cat", DB.cat(), false); reaper.SetExtState(SECTION, "db_ver", "3", false) end   -- 2 = disposition en morceaux ; 3 = objets globaux (9 dec.)
  if t - DB.vt < 0.066 then return end
  DB.vt = t
  local p = { DB.sel() .. "," .. (tonumber(reaper.GetExtState("nowundo_vl", "sel_group")) or 0) }
  for i = 1, 8 do
    local b = DB.gb(i)
    local r = { i, DB.alive(i) and 1 or 0, math.floor((reaper.gmem_read(b + 2) or 0) + 0.5), DB.flags(i), DB.group_of(i) }
    for _, k in ipairs(DB.K) do r[#r + 1] = string.format("%.4g", DB.kval(i, k)) end
    local bm, bit = 0, 1                                 -- 30 nov. : etat des boutons (ordre de DB.B), en dernier
    for _, b in ipairs(DB.B) do if DB.bon(i, b) then bm = bm + bit end; bit = bit * 2 end
    r[#r + 1] = string.format("%d", bm)
    p[#p + 1] = table.concat(r, ",")
  end
  local me = reaper.GetExtState("NowUndo_Scn", "mtx_err")   -- 9 dec. : commande du Dashboard refusee par le Scenario -> bandeau de la page
  if me ~= "" and me ~= DB.lerr then
    DB.lerr = me
    local tx, er, ts = me:match("^([^\t]*)\t([^\t]*)\t?([%d%.]*)")
    if tx then reaper.SetExtState(SECTION, "db_err", (ts ~= "" and ts or "0") .. " « " .. tx .. " » : " .. er, false) end
  end
  do                                                   -- 9 dec. : MIDI Learn du Dashboard : "1|<objet en attente>|cle=MIDI|..." (1er champ : MIDI Learn lance)
    local hb = tonumber(reaper.GetExtState("NowUndo_MIDILearn", "hb")) or -99
    local mm = ((reaper.time_precise() - hb) < 2.5 and "1" or "0") .. "|" .. reaper.GetExtState("NowUndo_MIDILearn", "db_maps")
    if mm ~= DB.mm then DB.mm = mm; reaper.SetExtState(SECTION, "db_mmap", mm, false) end
    DB.fb_tick()
  end
  local gv = { "G" }                                   -- 9 dec. : globaux : rushes continus (valeur) + pages affichees (1)
  for _, r in ipairs(DB.rushes()) do
    if r[3] then                                       -- valeur gardee pour le looper selectionne (rien = jamais regle pour lui)
      local m = DB.RXV[r[1]]
      local x = m and m[r[5] and 0 or DB.sel()]
      if not m and r[5] then x = tonumber(reaper.GetExtState("NowUndo_Scn", "cx_" .. r[1])) end
      x = DB.realx(r[6]) or x                          -- envoi aux : vrai niveau
      if x then gv[#gv + 1] = "rush_" .. r[1] .. ":" .. string.format("%.3f", x) end
    end
  end
  for _, g in ipairs(DB.GC) do if DB.glit(g) then gv[#gv + 1] = g[1] .. ":1" end end
  for qi = 1, 8 do local q = math.floor((reaper.gmem_read(127100 + qi - 1) or 0) + 0.5); if q > 0 then gv[#gv + 1] = "qa" .. qi .. ":" .. q end end   -- 10 dec. : actions en attente (Action Quantize) : boutons qui clignotent
  for id in (reaper.GetExtState("NowUndo_Macros", "lit") or ""):gmatch("%d+") do gv[#gv + 1] = "lit_" .. id .. ":1" end   -- 10 dec. : allumage automatique des rushes
  for id, m in pairs(DB.TXV) do
    local x = m[DB.vkey(DB.udec(id:sub(3)))]
    if x then gv[#gv + 1] = id .. ":" .. string.format("%.3f", x) end
  end
  if DB.lay ~= DB.txl then                               -- knobs « commande libre » de la disposition (relus quand elle change)
    DB.txl, DB.txk = DB.lay, {}
    local seen = {}
    for ty, f in ((DB.lay or "") .. ";"):gmatch("[~;](%a+),[^,;]*,[^,;]*,[^,;]*,[^,;]*,(t:[^,;|~]+)") do
      if ty ~= "btn" and not seen[f] then seen[f] = true; DB.txk[#DB.txk + 1] = f end
    end
  end
  gv[#gv + 1] = "selin:" .. ((reaper.GetExtState("nowundo_vl", "sel_kind") == "in") and (tonumber(reaper.GetExtState("nowundo_vl", "sel_in")) or 0) or 0)   -- 10 dec. : entree choisie (0 = c est un looper)
  DB.rdiag_tick(gv)
  for _, o in ipairs(DB.txk or {}) do                    -- 9 dec. : knobs « envoi aux » de la disposition : vrai niveau (meme jamais tournes)
    local x = DB.realx(DB.udec(o:sub(3)))
    if x then
      for k = #gv, 2, -1 do if gv[k]:sub(1, #o + 1) == o .. ":" then table.remove(gv, k) end end
      gv[#gv + 1] = o .. ":" .. string.format("%.3f", x)
    end
  end
  p[#p + 1] = table.concat(gv, ",")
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
