-- @noindex
-- Dripsody SL25 : station Novation SL MkII (SL25 / SL37 / SL61) dediee a Dripsody.
-- Modele Ableton (port 2, canal 1) : protocole d'affichage repris du script de l'utilisateur (sl_volumes.lua).
--
-- TRANSPORT (looper selectionne + son groupe)   | avec SHIFT (bouton 8 du transport, maintenu)
--   Rewind  = Undo                              |   Slicer on / off
--   Forward = Redo                              |   Cloud on / off
--   Stop    = Stop / Play                       |   Mute
--   Play    = Restart                           |   Reverse
--   Loop    = Replace (Auto-Replace si Auto)    |   Multiply
--   Rec     = Rec / Overdub                     |   Re-Rec
--   Bouton 7 (a droite du Rec) = CLEAR         |   Clear Full (les 3 parts)
--   Double appui rapide sur Clear = Clear Full des 8 loopers (comme le double appui du MIDI Learn)
-- PETIT BOUTON apres la rangee (CC 0x57) = INSTRUMENT : appui = instrument suivant ; maintenu + bouton de selection n =
--   instrument n ; maintenu + Rewind / Forward = instrument precedent / suivant
-- 8 BOUTONS DE SELECTION = looper 1..8 ; SHIFT + bouton n = page n des encodeurs
-- 8 ENCODEURS = page de reglages du looper selectionne (regle de groupe : le groupe suit du meme ecart)
--   1 LOOPER  2 PITCH  3 IN/OUT  4 SLICER  5 CLOUD  6 CLOUD LFO  7 FX 1-2  8 FX 3-4 (4 premiers reglages de chaque effet)
--   Page CONTEXTUELLE (comme le Twister), d'apres l'etat du looper SELECTIONNE : Cloud actif -> CLOUD, Slicer actif -> SLICER,
--   effet d'insert active -> sa page FX, sinon LOOPER. Shift + bouton n = page choisie a la main (jusqu'au prochain changement).
-- 8 KNOBS = volume des pistes d'entree 1..8 (pistes 2..9, courbe du fader de REAPER)
-- 8 FADERS = volume de sortie des loopers 1..8 (un fader = un looper, sans groupe)
-- BOUTON CC 0x55 = BEAT REPEAT en GATE (appui = on, relachement = off ; looper selectionne + groupe) ; tant que le Beat Repeat est actif, l'ENCODEUR 8
--   regle sa frequence (fraction 1/2 .. 1/64, Free) et l'ENCODEUR 7 son Dry/Wet, quelle que soit la page
-- PAD XY (CC 0x44 = X, 0x45 = Y) = 2 reglages de la page affichee : LOOPER Speed / Feedback, PITCH Pitch / Grain,
--   IN/OUT In / Out, SLICER Rate / Pitch Spread, CLOUD Pos / Density, CLD LFO Rate / Depth, FX = reglages 1 / 2 du 1er effet de la page
-- Clavier : joue l'instrument choisi (piste 25 armee avec monitoring ; slot n du container actif, les autres bypasses).

local GMEM, VL_SEC, DASH_BASE = "nowundo_sync", "nowundo_vl", 6000
local CFG = {
  port = "sl mkii",                 -- nom du port (minuscules, recherche partielle)
  looper_track = 11,                -- piste du looper 1 (loopers 11..18)
  input_track = 2,                  -- piste de l'entree 1 (entrees 2..9)
  instr_track = 25,                 -- 30 nov. : piste des instruments : UN container, instrument n = slot n (21-24 = effets aux)
  leds = true,                      -- allume les boutons de selection / transport (si le SL le gere)
  cc_tr = 0x30, cc_sel = 0x28, cc_fader = 0x10, cc_knob = 0x08, cc_enc = 0x38, cc_ring = 0x70, cc_ringmode = 0x78,
  cc_x = 0x44, cc_y = 0x45, cc_inst = 0x57, cc_br = 0x55,
}
local SL = { out = {}, inp = {}, shift = false, inst_held = false, inst_used = false, page = 1, last = {}, ring = {},
             pop_t = 0, pop = nil, lastseq = 0, prev_t = nil, press_t = nil, acc = {}, inst = 1, led = {} }
local ST_NAME = { [0] = "Stop", "Rec", "Play", "Dub", "Replace", "A-Rep", "Mult", "Attente", "Sync" }

local function clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end

----------------------------------------------------------------------------------------------------------------
-- Catalogue des reglages (memes ids / plages que CU_KNOBS du Twister)
-- { id, libelle court, wr (id ecriture JSFX), off (lecture gmem, "xN" = 112000 + ... + N), lo, hi, defaut, courbe, pas, io }
----------------------------------------------------------------------------------------------------------------
local K = {}
for _, k in ipairs({
  { "speed", "Speed", 3, 3, 0.01, 100, 1, "log" },          { "pitch", "Pitch", 4, 4, -24, 24, 0 },
  { "scale", "Scaler", 70, "x3", 0, 9, 0, nil, 1 },         { "grain", "Grain", 6, 6, 20, 200, 80 },
  { "grain_fade", "GrnFade", 13, 13, 5, 50, 25 },          { "mix", "Mix", 5, 5, 0, 1, 1 },
  { "out_vol", "Out Vol", 22, 22, 0, 2, 1 },               { "feedback", "Feedbck", 19, 19, 0, 2, 1 },
  { "degrad", "Degrad", 20, 20, 0, 1, 1 },                 { "stereo", "Stereo", 21, 21, 0, 1, 0 },
  { "auto_thr", "AutoThr", 11, 11, 0.01, 0.8, 0.15, "log" },
  { "in", "In", 0, 0, 0, 1, 0, nil, nil, "in" },           { "out", "Out", 0, 0, 0, 1, 1, nil, nil, "out" },
  { "width", "Width", 0, 0, 0, 1, 1, nil, nil, "width" },  { "fade", "Fade", 7, 7, 0, 500, 10, 2 },
  { "rec_dens", "RecDens", 29, 29, 0, 100, 100 },          { "dens_len", "DensLen", 30, 30, 0, 6, 2, nil, 1 },
  { "io_frac", "Quantiz", 59, 25, 0, 9, 0, nil, 1 },
  { "sl_decay", "Decay", 16, 16, 4, 2000, 150, "log" },    { "sl_attack", "Attack", 55, 174, 0, 100, 0, nil, 1 },
  { "sl_steps", "Steps", 47, 167, 1, 32, 8, nil, 1 },      { "sl_rate", "Rate", 15, 15, 0, 5, 3, nil, 1 },
  { "sl_grid", "GridSub", 33, 33, 0, 9, 3, nil, 1 },       { "sl_max", "MaxSlc", 48, 168, 0, 32, 16, nil, 1 },
  { "sl_pitch", "PSpread", 34, 34, 0, 100, 0 },            { "sl_mix", "SlcD/W", 61, 193, 0, 1, 1 },
  { "cl_dens", "Density", 26, 26, 0, 1, 0.5 },             { "cl_agit", "Agitat", 27, 27, 0, 1, 0 },
  { "cl_spread", "Spread", 28, 28, 0, 1, 0.1 },            { "cl_size", "Size", 62, 190, 1, 1000, 80, "log" },
  { "cl_pitch", "PSpread", 35, 35, 0, 100, 0 },            { "cl_mix", "CldD/W", 36, 36, 0, 1, 1 },
  { "cl_pos", "Pos", 38, 38, 0, 100, 50 },                 { "cl_diff", "Diffuse", 64, 192, 0, 1, 0 },
  { "cl_width", "Width", 21, 21, 0, 1, 0 },
  { "cl_lfo_s", "LFO", 39, 39, 0, 3, 0, nil, 1 },          { "cl_lfo_r", "LFORate", 40, 40, 0.1, 4, 1 },
  { "cl_lfo_d", "LFODpth", 41, 41, 0, 100, 0 },            { "cl_smooth", "Smooth", 68, "x0", 0, 1, 0 },
  { "br_mix", "BR D/W", 60, 194, 0, 1, 1 },
  { "br_frac", "BR Freq", 59, 25, 0, 9, 0, nil, 1 },      -- fraction du Beat Repeat (= Quantize In/Out)
}) do K[k[1]] = k end
local SCALE = { [0] = "Free", "1/2ton", "ParTon", "Penta", "Maj", "MinHarm", "MinMel", "Dimin", "Augm", "Octave" }
local FRAC = { [0] = "Free", "1/2", "1/3", "1/4", "1/6", "1/8", "1/12", "1/16", "1/32", "1/64" }
local LFO = { [0] = "Sine", "Saw", "InvSaw", "Random" }

local PAGES = {
  { "LOOPER", xy = { "speed", "feedback" }, { "out_vol", "feedback", "stereo", "degrad", "speed", "pitch", "mix", "auto_thr" } },
  { "PITCH",  xy = { "pitch", "grain" }, { "speed", "pitch", "scale", "grain", "grain_fade", "rec_dens", "dens_len", "fade" } },
  { "IN/OUT", xy = { "in", "out" }, { "in", "out", "width", "io_frac", "fade", "br_mix", "rec_dens", "dens_len" } },
  { "SLICER", xy = { "sl_rate", "sl_pitch" }, { "sl_steps", "sl_rate", "sl_grid", "sl_max", "sl_decay", "sl_attack", "sl_pitch", "sl_mix" } },
  { "CLOUD",  xy = { "cl_pos", "cl_dens" }, { "cl_pos", "cl_dens", "cl_size", "cl_agit", "cl_spread", "cl_pitch", "cl_diff", "cl_mix" } },
  { "CLD LFO",xy = { "cl_lfo_r", "cl_lfo_d" }, { "cl_lfo_s", "cl_lfo_r", "cl_lfo_d", "cl_smooth", "cl_width", "scale", "cl_pitch", "cl_mix" } },
  { "FX 1-2", "fx", 1 },
  { "FX 3-4", "fx", 3 },
}

----------------------------------------------------------------------------------------------------------------
-- gmem / loopers
----------------------------------------------------------------------------------------------------------------
local function gbase(i, part) return 1000 + (i - 1) * 600 + ((part or 1) - 1) * 200 end
local function part_of(i)
  local p = math.floor((reaper.gmem_read(gbase(i) + 42) or 1) + 0.5)
  return (p < 1 or p > 3) and 1 or p
end
local function base_of(i) return gbase(i, part_of(i)) end
local function alive(i, now)
  if (reaper.gmem_read(gbase(i)) or 0) <= 0 then return false end
  return (now - (reaper.gmem_read(130 + i - 1) or 0)) <= 3.0
end
local function sel() return clamp(math.floor(tonumber(reaper.GetExtState(VL_SEC, "sel_looper")) or 1), 1, 8) end
local function br_on(i) return (reaper.gmem_read(base_of(i) + 189) or 0) > 0.5 end
local function group_of(i)
  local g = math.floor((reaper.gmem_read(DASH_BASE + i) or 0) + 0.5)
  return (g < 1 or g > 4) and 0 or g
end
local function targets()   -- looper selectionne d'abord, puis les membres de son groupe
  local s, now = sel(), reaper.time_precise()
  local t, g = { s }, group_of(s)
  if g > 0 then for j = 1, 8 do if j ~= s and group_of(j) == g and alive(j, now) then t[#t + 1] = j end end end
  return t
end
-- In / Out d'un looper vide = fenetre fictive (meme fonction que les autres scripts)
function NU_IO(b, off)
  local v = reaper.gmem_read(b + off) or 0
  if (reaper.gmem_read(b + 46) or 0) > 0 then return v end
  local x = 112000 + math.floor((b - 1000) / 200 + 0.5) * 20
  local pl = reaper.gmem_read(x + 4) or 0
  if pl <= 0 then return v end
  if off == 46 then return pl elseif off == 44 then return reaper.gmem_read(x + 5) or 0 end
  return reaper.gmem_read(x + 6) or pl
end

-- 3 boites a parametres (+180, +195, +197) + file d'attente (comme le MIDI Learn)
local PQ = {}
local function pq_try(b, id, v)
  for _, o in ipairs({ 180, 195, 197 }) do
    local cur = reaper.gmem_read(b + o) or 0
    if cur == 0 or cur == id then reaper.gmem_write(b + o + 1, v); reaper.gmem_write(b + o, id) return true end
  end
  return false
end
local function pq_flush()
  local keep = {}
  for _, e in ipairs(PQ) do if not pq_try(e.b, e.id, e.v) then keep[#keep + 1] = e end end
  PQ = keep
end
local function write_param(i, id, v)
  local b = base_of(i)
  for _, e in ipairs(PQ) do if e.b == b and e.id == id then e.v = v return end end
  if not pq_try(b, id, v) then PQ[#PQ + 1] = { b = b, id = id, v = v } end
end
local function write_cmd(i, cmd, arg)
  local b = base_of(i)
  if arg ~= nil then reaper.gmem_write(b + 49, arg) end
  reaper.gmem_write(950, SL.press_t or reaper.time_precise()); reaper.gmem_write(951, b + 48)   -- REC cale sur l'appui
  reaper.gmem_write(b + 48, cmd)
end
local function vl_cmd(name)   -- file de commandes du Launchpad
  local q = reaper.GetExtState("NowUndo_VLcmd", "q")
  reaper.SetExtState("NowUndo_VLcmd", "q", q .. string.format("%s\t%.3f\n", name, reaper.time_precise()), false)
end

-- valeurs
local function k_read(k, i)
  local x = type(k[4]) == "string" and tonumber(k[4]:match("^x(%d+)$"))
  if x then return reaper.gmem_read(112000 + ((i - 1) * 3 + part_of(i) - 1) * 20 + x) or 0 end
  local b = base_of(i)
  if k[4] == 44 or k[4] == 45 or k[4] == 46 then return NU_IO(b, k[4]) end
  return reaper.gmem_read(b + k[4]) or 0
end
local function n_of(k, v)
  local lo, hi, c = k[5], k[6], k[8]
  if c == "log" then return clamp(math.log(math.max(v, lo) / lo) / math.log(hi / lo), 0, 1) end
  local n = clamp((v - lo) / (hi - lo), 0, 1)
  if type(c) == "number" then n = n ^ (1 / c) end
  return n
end
local function v_of(k, n)
  n = clamp(n, 0, 1)
  local lo, hi, c, st = k[5], k[6], k[8], k[9]
  local v
  if c == "log" then v = lo * (hi / lo) ^ n
  elseif type(c) == "number" then v = lo + (n ^ c) * (hi - lo)
  else v = lo + n * (hi - lo) end
  if st then v = math.floor(v / st + 0.5) * st end
  return clamp(v, lo, hi)
end
local function get_n(k, i)
  if k[10] then
    local b = base_of(i)
    local len = NU_IO(b, 46)
    if len <= 0 then return 0 end
    local i0, w0 = NU_IO(b, 44), NU_IO(b, 45)
    if k[10] == "in" then return clamp(i0 / len, 0, 1) end
    if k[10] == "out" then return clamp((i0 + w0) / len, 0, 1) end
    return clamp(w0 / len, 0, 1)
  end
  return n_of(k, k_read(k, i))
end
local function set_n(k, i, n)
  if k[10] then   -- sans notion de mode = In et Out AUTONOMES (commandes d'edition 1 / 2 / 3)
    local b = base_of(i)
    local len = NU_IO(b, 46)
    if len <= 0 then return end
    local i0, w0 = NU_IO(b, 44), NU_IO(b, 45)
    if k[10] == "in" then reaper.gmem_write(b + 161, math.max(0, math.min(i0 + w0, n * len))); reaper.gmem_write(b + 160, 1)
    elseif k[10] == "out" then reaper.gmem_write(b + 162, math.max(i0, math.min(len, n * len))); reaper.gmem_write(b + 160, 2)
    else reaper.gmem_write(b + 162, math.max(0, math.min(len - i0, n * len))); reaper.gmem_write(b + 160, 3) end
    return
  end
  write_param(i, k[3], v_of(k, n))
end
local function disp(k, i)
  if k[10] then return string.format("%.0f%%", get_n(k, i) * 100) end
  local v = k_read(k, i)
  local id = k[1]
  if id == "scale" then return SCALE[math.floor(v + 0.5)] or "?" end
  if id == "io_frac" or id == "br_frac" then return FRAC[math.floor(v + 0.5)] or "?" end
  if id == "cl_lfo_s" then return LFO[math.floor(v + 0.5)] or "?" end
  if id == "speed" then return string.format("%.2fx", v) end
  if id == "pitch" then return string.format("%+.1f", v) end
  if id == "out_vol" or id == "feedback" then
    return v > 0.00001 and string.format("%.1fdB", 20 * math.log(v, 10)) or "-inf"
  end
  if id == "dens_len" then return "1/" .. math.floor(2 ^ math.floor(v + 0.5) + 0.5) end
  if k[9] or k[6] - k[5] >= 10 then return string.format("%.0f", v) end
  if k[6] == 1 and k[5] == 0 then return string.format("%.0f%%", v * 100) end
  return string.format("%.2f", v)
end

-- regle de groupe : le selectionne bouge, les membres suivent du meme ecart (gardent leur difference)
local function nudge(k, dn)
  for _, i in ipairs(targets()) do set_n(k, i, clamp(get_n(k, i) + dn, 0, 1)) end
end
local function absolute(k, n)   -- knob absolu : le selectionne prend la valeur, le groupe suit du meme ecart
  local t = targets()
  local d = n - get_n(k, t[1])
  set_n(k, t[1], n)
  for j = 2, #t do set_n(k, t[j], clamp(get_n(k, t[j]) + d, 0, 1)) end
end

----------------------------------------------------------------------------------------------------------------
-- Effets d'insert du looper selectionne (containers 1..4 apres le looper, 1er effet de chaque container)
----------------------------------------------------------------------------------------------------------------
local FX = { t = -1 }
local function fx_slots()
  local now = reaper.time_precise()
  local s = sel()
  if FX.s == s and now - FX.t < 0.25 then return FX end
  FX = { t = now, s = s, slot = {} }
  local tr = reaper.GetTrack(0, CFG.looper_track - 1 + s - 1)
  FX.tr = tr
  if not tr then return FX end
  for i = 1, reaper.TrackFX_GetCount(tr) - 1 do
    local rv, cnt = reaper.TrackFX_GetNamedConfigParm(tr, i, "container_count")
    if rv and cnt then
      local sl = { c = i, on = reaper.TrackFX_GetEnabled(tr, i) }
      if (tonumber(cnt) or 0) > 0 then
        local _, str = reaper.TrackFX_GetNamedConfigParm(tr, i, "container_item.0")
        sl.fx = tonumber(str)
        if sl.fx then
          local _, nm = reaper.TrackFX_GetFXName(tr, sl.fx, "")
          sl.name = nm:gsub("^[%w]+i?: ", ""):gsub("%s*%b()%s*$", "")
          sl.on = sl.on and reaper.TrackFX_GetEnabled(tr, sl.fx)
        end
      end
      FX.slot[#FX.slot + 1] = sl
      if #FX.slot >= 4 then break end
    end
  end
  return FX
end
local function fx_cell(enc, first)   -- encodeur 1..8 -> slot, numero de parametre
  local slot = first + (enc <= 4 and 0 or 1)
  return slot, (enc - 1) % 4
end

----------------------------------------------------------------------------------------------------------------
-- 30 nov. : Instruments = UNE piste (CFG.instr_track = 25) avec UN container : instrument n = slot n du container (les autres
-- bypasses), comme le rush "instru n". L'instrument courant = 1er slot actif (relu : suit aussi les rushes).
----------------------------------------------------------------------------------------------------------------
local INS = { t = -1 }
local function ins_read(force)
  local now = reaper.time_precise()
  if not force and now - INS.t < 0.3 then return INS end
  INS.t, INS.tr, INS.c, INS.k, INS.cur = now, reaper.GetTrack(0, CFG.instr_track - 1), nil, 0, 0
  if not INS.tr then return INS end
  INS.nfx = reaper.TrackFX_GetCount(INS.tr)
  for c = 0, INS.nfx - 1 do
    local ok, k = reaper.TrackFX_GetNamedConfigParm(INS.tr, c, "container_count")
    k = ok and tonumber(k)
    if k then INS.c, INS.k = c, k break end
  end
  if INS.c then
    INS.multi = reaper.GetExtState("NowUndo_Instr", "multi") == "1"   -- 30 nov. : multitimbral = instrument courant = canal du clavier
    local a1 = 0x2000000 + (INS.nfx + 1) + INS.c + 1                 -- container range par instru multi : [MIDI Canal + instrument]
    local okw, f1 = reaper.TrackFX_GetNamedConfigParm(INS.tr, a1, "container_item.0")
    local _, n1 = reaper.TrackFX_GetFXName(INS.tr, okw and tonumber(f1) or a1, "")
    INS.wrapped = okw and tonumber(f1) and (n1 or ""):lower():find("midi canal", 1, true) and true or false
    INS.multi = INS.multi or (INS.wrapped and reaper.GetExtState("NowUndo_Instr", "multi") ~= "0")   -- range : multitimbral d'office (sauf instru solo)
    local ch = (INS.multi or INS.wrapped) and math.floor((reaper.gmem_read(130996) or 0) + 0.5) or 0
    if ch >= 1 and ch <= INS.k then INS.cur = ch else
      for i = 1, INS.k do if reaper.TrackFX_GetEnabled(INS.tr, 0x2000000 + i * (INS.nfx + 1) + INS.c + 1) then INS.cur = i break end end
    end
  end
  SL.inst = INS.cur
  return INS
end
local function tname(tr)
  if not tr then return "-" end
  local _, n = reaper.GetTrackName(tr)
  return n
end
local function ins_name(i)                    -- nom de l'instrument du slot i (prefixe VST3: / JS: retire)
  local I = ins_read()
  if not I.c or not i or i < 1 or i > I.k then return "-" end
  local _, n = reaper.TrackFX_GetFXName(I.tr, 0x2000000 + i * (I.nfx + 1) + I.c + 1, "")
  return (n:gsub("^%u+i?:%s*", ""))
end
local function pick_instrument(n)
  local I = ins_read(true)
  if not I.c or I.k < 1 then SL.popup("Aucun instrument", "container piste " .. CFG.instr_track) return end
  n = ((n - 1) % I.k) + 1
  reaper.TrackFX_SetEnabled(I.tr, I.c, true)
  for i = 1, I.k do reaper.TrackFX_SetEnabled(I.tr, 0x2000000 + i * (I.nfx + 1) + I.c + 1, I.multi or i == n) end
  reaper.gmem_write(130996, ((I.multi or I.wrapped) and n <= 16) and n or 0)   -- 30 nov. : multitimbral = le clavier joue sur le canal n
  if reaper.GetMediaTrackInfo_Value(I.tr, "I_RECARM") ~= 1 then reaper.SetMediaTrackInfo_Value(I.tr, "I_RECARM", 1) end
  if reaper.GetMediaTrackInfo_Value(I.tr, "I_RECMON") == 0 then reaper.SetMediaTrackInfo_Value(I.tr, "I_RECMON", 1) end
  ins_read(true)
  SL.popup("Instrument " .. n .. "/" .. I.k, ins_name(n))
end

----------------------------------------------------------------------------------------------------------------
-- Ecran / LEDs
----------------------------------------------------------------------------------------------------------------
local HDR = "\xF0\x00\x20\x29\x03\x03\x12\x00\x04\x00"
local function sx(d) for _, p in ipairs(SL.out) do reaper.SendMIDIMessageToHardware(p, HDR .. d .. "\xF7") end end
local function cc(c, v) for _, p in ipairs(SL.out) do reaper.SendMIDIMessageToHardware(p, string.char(0xB0, c, v)) end end
local function cell(s) s = tostring(s or ""):gsub("[^\32-\126]", "?") return string.format("%-9s", s:sub(1, 8)) end
local function line(n, s) return "\x02\x01\x00" .. string.char(n) .. "\x04" .. s .. "\x00" end
-- 29 nov. (retour de l'utilisateur : « je n'ai qu'un demi-ecran actif ») : une ligne = 72 caracteres = 8 cellules de 9
-- (avant : 36). Lignes 1 / 3 = ecran des encodeurs (haut / bas), 2 / 4 = ecran montre apres un fader / bouton.
local function half(s) s = tostring(s or ""):gsub("[^\32-\126]", "?") return string.format("%-72s", s:sub(1, 72)) end
function SL.popup(a, b) SL.pop, SL.pop_t = { a, b }, reaper.time_precise() end
local function status_txt()
  local s = sel()
  local st = math.floor((reaper.gmem_read(base_of(s) + 2) or 0) + 0.5)
  local g = group_of(s)
  return "L" .. s .. " " .. (ST_NAME[st] or "?") .. (g > 0 and (" G" .. g) or "") .. "  " .. PAGES[SL.page][1]
end

-- page contextuelle : suit l'etat du looper selectionne (Cloud / Slicer / effets d'insert)
local function context_tick()
  local s = sel()
  local b = base_of(s)
  local sl = (reaper.gmem_read(b + 8) or 0) == 1
  local cl = (reaper.gmem_read(b + 24) or 0) > 0.5
  local fm = math.floor((reaper.gmem_read(DASH_BASE + 30 + s) or 0) + 0.5)
  local C = SL.ctx
  local function base_page() return cl and 5 or (sl and 4 or 1) end
  if not C or C.s ~= s then
    SL.page = base_page()
  else
    if cl and not C.cl then SL.page = 5
    elseif sl and not C.sl then SL.page = 4
    elseif (C.cl and not cl) or (C.sl and not sl) then SL.page = base_page() end
    local new = fm & ~C.fm
    if new ~= 0 then
      for slot = 1, 4 do if new & (1 << (slot - 1)) ~= 0 then SL.page = slot <= 2 and 7 or 8 break end end
    elseif fm == 0 and C.fm ~= 0 and PAGES[SL.page][2] == "fx" then SL.page = base_page() end
  end
  SL.ctx = { s = s, sl = sl, cl = cl, fm = fm }
end
local function input_track(k) return reaper.GetTrack(0, CFG.input_track - 1 + k - 1) end

local function render()
  local s, now = sel(), reaper.time_precise()
  local pg = PAGES[SL.page]
  local names, vals, rings = {}, {}, {}
  if pg[2] == "fx" then
    local F = fx_slots()
    for e = 1, 8 do
      local si, p = fx_cell(e, pg[3])
      local sl = F.slot[si]
      if F.tr and sl and sl.fx and p < reaper.TrackFX_GetNumParams(F.tr, sl.fx) then
        local _, pn = reaper.TrackFX_GetParamName(F.tr, sl.fx, p, "")
        local _, fv = reaper.TrackFX_GetFormattedParamValue(F.tr, sl.fx, p, "")
        names[e] = cell((p == 0 and not sl.on) and "OFF" or pn)
        vals[e] = cell(fv)
        rings[e] = math.floor(reaper.TrackFX_GetParamNormalized(F.tr, sl.fx, p) * 10 + 1.5)
      else
        names[e] = cell(p == 0 and ("FX" .. si .. " -") or "")
        vals[e], rings[e] = cell(""), 0
      end
    end
  else
    for e = 1, 8 do
      local k = K[pg[2][e]]
      names[e] = cell(k[2])
      if alive(s, now) then
        vals[e] = cell(disp(k, s))
        rings[e] = math.floor(get_n(k, s) * 10 + 1.5)
      else vals[e], rings[e] = cell("--"), 0 end
    end
  end
  if alive(s, now) and br_on(s) then             -- Beat Repeat actif : encodeur 7 = Dry/Wet, 8 = frequence
    for e, k in pairs({ [7] = K.br_mix, [8] = K.br_frac }) do
      names[e], vals[e] = cell(k[2]), cell(disp(k, s))
      rings[e] = math.floor(get_n(k, s) * 10 + 1.5)
    end
  end
  local lst, lvol = {}, {}                       -- ecran de droite : etat et volume de L1..L8
  for i = 1, 8 do
    if alive(i, now) then
      local st = math.floor((reaper.gmem_read(base_of(i) + 2) or 0) + 0.5)
      lst[i] = cell((i == s and ">" or "") .. "L" .. i .. " " .. (ST_NAME[st] or "?"))
      lvol[i] = cell(disp(K.out_vol, i))
    else lst[i], lvol[i] = cell("L" .. i .. " -"), cell("") end
  end
  local top1, top2 = table.concat(names), table.concat(lst)
  if SL.pop and now - SL.pop_t < 1.5 then
    local p = half(string.format("%-36s%s", SL.pop[1] or "", SL.pop[2] or ""))
    top1, top2 = p, p
  elseif SL.shift or SL.inst_held then
    top1 = half(string.format("%-36s%s", status_txt(), "Instr: " .. ins_name(ins_read().cur)))
    top2 = top1
  end
  local L = { top1, top2, table.concat(vals), table.concat(lvol) }
  for n = 1, 4 do
    if SL.last[n] ~= L[n] then SL.last[n] = L[n]; sx(line(n, L[n])) end
  end
  for e = 1, 8 do
    local r = clamp(rings[e] or 0, 0, 11)
    if SL.ring[e] ~= r then SL.ring[e] = r; cc(CFG.cc_ring + e - 1, r) end
  end
  if CFG.leds then
    for e = 1, 8 do
      local v = 0
      if SL.shift then v = (e == SL.page) and 1 or 0
      elseif SL.inst_held then v = (e == SL.inst) and 1 or 0
      else v = (e == s) and 1 or 0 end
      if SL.led[e] ~= v then SL.led[e] = v; cc(CFG.cc_sel + e - 1, v) end
    end
    local st = math.floor((reaper.gmem_read(base_of(s) + 2) or 0) + 0.5)
    local tl = { [3] = (st == 0) and 1 or 0, [4] = (st >= 2 and st <= 6) and 1 or 0,
                 [5] = (st == 4 or st == 5) and 1 or 0, [6] = (st == 1 or st == 3 or st == 7) and 1 or 0,
                 [8] = SL.shift and 1 or 0,
                 [7] = 0 }
    for e, v in pairs(tl) do
      if SL.led[10 + e] ~= v then SL.led[10 + e] = v; cc(CFG.cc_tr + e - 1, v) end
    end
    local bv = br_on(s) and 1 or 0
    if SL.led.br ~= bv then SL.led.br = bv; cc(CFG.cc_br, bv) end
    local iv = SL.inst_held and 1 or 0
    if SL.led.inst ~= iv then SL.led.inst = iv; cc(CFG.cc_inst, iv) end
  end
end

----------------------------------------------------------------------------------------------------------------
-- Controles
----------------------------------------------------------------------------------------------------------------
local function all_cmd(cmd, arg)
  local now = reaper.time_precise()
  for _, i in ipairs(targets()) do if alive(i, now) then write_cmd(i, cmd, arg) end end
end
local function step_looper(d)
  local s, now = sel(), reaper.time_precise()
  for n = 1, 8 do
    local j = ((s - 1 + d * n) % 8) + 1
    if alive(j, now) then vl_cmd("sel_" .. j) SL.popup("Looper " .. j, "") return end
  end
end
-- transport : n = 1..8 (Rewind, Forward, Stop, Play, Loop, Rec, bouton 7, bouton 8)
local function transport(n, down)
  if n == 8 then SL.shift = down return end
  if not down then return end
  if n == 7 then                                                 -- Clear (Shift = Clear Full)
    local now = reaper.time_precise()
    if now - (SL.clr_t or -10) < 0.4 then                         -- double appui = Clear Full des 8 loopers
      SL.clr_t = -10
      for i = 1, 8 do if alive(i, now) then write_cmd(i, 11) end end
      SL.popup("CLEAR FULL", "les 8 loopers")
      return
    end
    SL.clr_t = now
    all_cmd(SL.shift and 11 or 2)
    return
  end
  if SL.inst_held and (n == 1 or n == 2) then SL.inst_used = true; pick_instrument(ins_read(true).cur + (n == 1 and -1 or 1)) return end
  if SL.shift then
    if n == 1 then all_cmd(6) elseif n == 2 then all_cmd(7)       -- Slicer / Cloud (les 8 boutons choisissent le looper)
    elseif n == 3 then all_cmd(37, 0) elseif n == 4 then all_cmd(4)
    elseif n == 5 then all_cmd(13) elseif n == 6 then all_cmd(17) end
    return
  end
  local CMD = { 14, 15, 3, 16, 9, 1 }
  all_cmd(CMD[n])
end
local function inst_btn(down)               -- petit bouton INSTRUMENT (CC 0x57)
  if down then SL.inst_held, SL.inst_used = true, false
  else
    SL.inst_held = false
    if not SL.inst_used then pick_instrument(ins_read(true).cur + 1) end
  end
end
local function select_btn(n, down)
  if not down then return end
  if SL.shift then SL.page = n; SL.popup(status_txt(), "Page " .. n .. " : " .. PAGES[n][1]) return end
  if SL.inst_held then SL.inst_used = true; pick_instrument(n) return end
  vl_cmd("sel_" .. n)
end
local function xy(axis, d2)   -- axis 1 = X, 2 = Y ; valeur absolue 0..127
  local pg, n = PAGES[SL.page], d2 / 127
  if pg[2] == "fx" then
    local F = fx_slots()
    local sl = F.slot[pg[3]]
    if F.tr and sl and sl.fx and axis - 1 < reaper.TrackFX_GetNumParams(F.tr, sl.fx) then
      reaper.TrackFX_SetParamNormalized(F.tr, sl.fx, axis - 1, n)
      local _, pn = reaper.TrackFX_GetParamName(F.tr, sl.fx, axis - 1, "")
      local _, fv = reaper.TrackFX_GetFormattedParamValue(F.tr, sl.fx, axis - 1, "")
      SL.popup((axis == 1 and "X " or "Y ") .. pn, fv)
    end
    return
  end
  local k = K[pg.xy[axis]]
  absolute(k, n)
  SL.popup((axis == 1 and "X " or "Y ") .. "L" .. sel() .. " " .. k[2], disp(k, sel()))
end
local function encoder(e, d2)
  local mag = d2 & 0x3F
  if mag == 0 then mag = 1 end
  local dir = (d2 & 0x40) ~= 0 and -1 or 1
  local pg = PAGES[SL.page]
  local brk = (e >= 7 and br_on(sel())) and (e == 8 and K.br_frac or K.br_mix) or nil
  if pg[2] == "fx" and not brk then
    local F = fx_slots()
    local si, p = fx_cell(e, pg[3])
    local sl = F.slot[si]
    if F.tr and sl and sl.fx and p < reaper.TrackFX_GetNumParams(F.tr, sl.fx) then
      local v = reaper.TrackFX_GetParamNormalized(F.tr, sl.fx, p)
      reaper.TrackFX_SetParamNormalized(F.tr, sl.fx, p, clamp(v + dir * mag * 0.005, 0, 1))
    end
    return
  end
  local k = brk or K[pg[2][e]]
  if k[9] then   -- reglage par pas : 1 cran = 1 pas (accumule pour les petits pas)
    local key = SL.page .. ":" .. e
    SL.acc[key] = (SL.acc[key] or 0) + dir * mag
    if math.abs(SL.acc[key]) < 2 then return end
    local steps = SL.acc[key] > 0 and 1 or -1
    SL.acc[key] = 0
    for _, i in ipairs(targets()) do
      write_param(i, k[3], clamp(k_read(k, i) + steps * k[9], k[5], k[6]))
    end
    return
  end
  nudge(k, dir * mag * 0.005)
end

local function poll_midi()
  local evs, newest = {}, nil
  for idx = 0, 255 do
    local seq, buf, _, dev = reaper.MIDI_GetRecentInputEvent(idx)
    if not seq or seq == 0 then break end
    if idx == 0 then newest = seq end
    if SL.lastseq ~= 0 and seq <= SL.lastseq then break end
    if SL.inp[dev] then evs[#evs + 1] = buf end
  end
  if newest then SL.lastseq = newest end
  local now = reaper.time_precise()
  local prev = SL.prev_t or now
  SL.prev_t = now
  if #evs == 0 then return end
  SL.press_t = now - math.min(now - prev, 0.1) * 0.5
  for k = #evs, 1, -1 do
    local st, d1, d2 = evs[k]:byte(1, 3)
    if st == 0xB0 and d1 and d2 then
      if d1 >= CFG.cc_tr and d1 < CFG.cc_tr + 8 then transport(d1 - CFG.cc_tr + 1, d2 > 0)
      elseif d1 >= CFG.cc_sel and d1 < CFG.cc_sel + 8 then select_btn(d1 - CFG.cc_sel + 1, d2 > 0)
      elseif d1 >= CFG.cc_enc and d1 < CFG.cc_enc + 8 then encoder(d1 - CFG.cc_enc + 1, d2)
      elseif d1 == CFG.cc_inst then inst_btn(d2 > 0)
      elseif d1 == CFG.cc_br then                                       -- Beat Repeat en gate
        for _, i in ipairs(targets()) do
          if alive(i, now) and br_on(i) ~= (d2 > 0) then write_cmd(i, 33) end
        end
      elseif d1 == CFG.cc_x or d1 == CFG.cc_y then xy(d1 == CFG.cc_x and 1 or 2, d2)
      elseif d1 >= CFG.cc_knob and d1 < CFG.cc_knob + 8 then   -- volume de l'entree n (courbe du fader de REAPER)
        local n = d1 - CFG.cc_knob + 1
        local tr = input_track(n)
        if tr then
          local db = d2 == 0 and -150 or reaper.SLIDER2DB(d2 / 127 * 1000)
          reaper.SetMediaTrackInfo_Value(tr, "D_VOL", d2 == 0 and 0 or 10 ^ (db / 20))
          SL.popup("IN" .. n .. " " .. tname(tr), d2 == 0 and "-inf" or string.format("%.1f dB", db))
        end
      elseif d1 >= CFG.cc_fader and d1 < CFG.cc_fader + 8 then
        local i = d1 - CFG.cc_fader + 1
        if alive(i, now) then
          set_n(K.out_vol, i, d2 / 127)
          SL.popup("L" .. i .. " Out Vol", string.format("%.0f%%", v_of(K.out_vol, d2 / 127) * 100))
        end
      end
    end
  end
  SL.press_t = nil
end

----------------------------------------------------------------------------------------------------------------
-- Demarrage
----------------------------------------------------------------------------------------------------------------
for i = 0, reaper.GetNumMIDIOutputs() - 1 do
  local _, n = reaper.GetMIDIOutputName(i, "")
  if n:lower():find(CFG.port, 1, true) then SL.out[#SL.out + 1] = i end
end
for i = 0, reaper.GetNumMIDIInputs() - 1 do
  local _, n = reaper.GetMIDIInputName(i, "")
  if n:lower():find(CFG.port, 1, true) then SL.inp[i] = true end
end
if #SL.out == 0 or not next(SL.inp) then
  reaper.ShowMessageBox("Port SL MkII introuvable (entree et sortie MIDI activees dans les Preferences ?)", "Dripsody SL25", 0)
  return
end
reaper.gmem_attach(GMEM)
SL.lastseq = reaper.MIDI_GetRecentInputEvent(0) or 0
sx("\x01\x01")                                         -- ecran en ligne
for e = 0, 7 do cc(CFG.cc_ringmode + e, 0x00) end     -- anneaux en bande continue
ins_read(true)   -- instrument de depart = slot actif du container
SL.popup("Dripsody SL25", "Shift = bouton 8 du transport")

local function loop()
  reaper.gmem_attach(GMEM)
  context_tick()
  poll_midi()
  pq_flush()
  render()
  reaper.defer(loop)
end
reaper.atexit(function()
  for n = 1, 4 do sx(line(n, half(""))) end
  for e = 0, 7 do cc(CFG.cc_ring + e, 0) end
  sx("\x01\x00")                                       -- ecran hors ligne
end)
loop()
