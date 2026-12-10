--[[
  NowUndo_DashboardMirror.lua  -  Dripsody : fenetre MIROIR du Dashboard web (10 dec.)
  Meme disposition (stockee dans le projet), memes valeurs, memes commandes que l'onglet Dashboard de NowUndo.html :
  tout ce qui est fait ici apparait sur la page web, et inversement. Rien de plus a configurer.

  Necessite : NowUndo_Twister_Web.lua lance (le pont du Dashboard). Scenario lance pour les rushes.
  JOUER : boutons (appui / gate), knobs (glisser vertical, double clic = valeur d'origine), sliders, pages, L1..L8.
  EDITION : glisser = deplacer, coin bas-droit = redimensionner, double clic ou clic droit = reglages (menus),
            clic droit sur une case vide = ajouter (dont TES RUSHES en un clic), Ctrl/Maj + clic = selection multiple,
            Ctrl+C / V / A / Z, Suppr.
  MIDI : bouton MIDI = clic sur un objet puis bouge un controle (comme sur la page web) ; clic droit sur un objet > MIDI Learn.
  Molette = defilement (Maj + molette = horizontal). Zoom : boutons Z- / Z+, + / -, Ctrl + molette (0 = 100 %).
  Ctrl+L (ou Cmd+L) = bascule JOUER / EDITION, seulement quand la souris est au-dessus de la fenetre.
]]
pcall(dofile, (debug.getinfo(1, "S").source:match("^@(.*[\\/])") or "") .. "nowundo_persist.lua")   -- 10 dec. : position sauvee meme apres un plantage
local VERSION = "10dec-dm2"
local SECTION = "nowundo_tw"
local EXT = "NowUndo_DashWin"
local DM = {}
DM.v = VERSION

-- ═══════════ outils ═══════════
local function ld(k, d) return tonumber(reaper.GetExtState(EXT, k)) or d end
local function sv(k, v) reaper.SetExtState(EXT, k, tostring(v), true) end
local function ex(k) return reaper.GetExtState(SECTION, k) end
local function now() return reaper.time_precise() end
local function urlenc(s) return (tostring(s):gsub("[^%w%-_%.!~%*'%(%)]", function(c) return string.format("%%%02X", c:byte()) end)) end
local function udec(s) return (s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function clean(t) return ((tostring(t or ""):gsub("[|~;,\t\r\n]", " ")):match("^%s*(.-)%s*$")) end

-- ═══════════ couleurs (memes que la page) ═══════════
local BCOL = { rec = "FF3030", rerec = "FF3333", stop_play = "2ecc71", clear = "CCCCCC", clear_full = "FF8040", undo = "CCCCCC",
  redo = "CCCCCC", restart = "CCCCCC", replace = "FF6040", multiply = "a55eea", full_loop = "DDDDDD", reverse = "FFD320",
  pingpong = "FFD320", slicer = "FFB020", cloud = "66CCFF", beat_rep = "52C78C", mute = "FF4060", auto = "9999FF" }
local KCOL = { pct = "e74c3c", x = "ff9f43", st = "ff6bcb", ms = "c56cf0", n = "48dbfb", f2 = "feca57" }
local FAMC = { play = "E64040", pitch = "F266B3", inout = "33BF66", slicer = "F2D933", cloud = "408CF2",
  rush = "00D0C0", global = "DDDDDD", drum = "FF9F43", mod = "C56CF0", pages = "66CCFF" }
local KFAM = { out_vol = "play", feedback = "play", mix = "play", stereo = "play", degrad = "play", auto_thr = "play",
  speed = "pitch", pitch = "pitch", grain = "pitch", grain_fade = "pitch", rec_dens = "pitch",
  ["in"] = "inout", out = "inout", width = "inout", fade = "inout", br_mix = "inout",
  sl_mix = "slicer", cl_mix = "cloud", cl_dens = "cloud", cl_size = "cloud", cl_pos = "cloud", cl_spread = "cloud" }
local LCOL = { "E64040", "E6A020", "D0D020", "40C040", "20C0C0", "4080F0", "A060E0", "E060C0" }
local DEF = { btn = { 6, 4, "rec" }, knob = { 6, 8, "out_vol" }, hs = { 12, 3, "in" }, vs = { 3, 12, "out_vol" } }
local TNAME = { btn = "Bouton", knob = "Knob", hs = "Slider horizontal", vs = "Slider vertical" }
local LEDS = { "rec", "overdub", "play", "replace", "multiply", "auto", "rev", "autorev", "mute", "slicer", "cloud" }
local LEDF = {
  rec = function(L) return L.st == 1 or L.st == 3 or L.st == 7 or L.st == 8 end, overdub = function(L) return L.st == 3 end,
  play = function(L) return L.st >= 2 and L.st <= 6 end, replace = function(L) return L.st == 4 or L.st == 5 end,
  multiply = function(L) return L.st == 6 end, auto = function(L) return (L.fl & 64) ~= 0 end,
  rev = function(L) return (L.fl & 1) ~= 0 end, autorev = function(L) return (L.fl & 2) ~= 0 end,
  mute = function(L) return (L.fl & 32) ~= 0 end, slicer = function(L) return (L.fl & 4) ~= 0 end, cloud = function(L) return (L.fl & 8) ~= 0 end }
local function rgb(h) return tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 end

-- ═══════════ etat ═══════════
local S = { cat = { K = {}, B = {}, kl = {}, bl = {}, kg = {}, bg = {} }, catRaw = "", vals = { sel = 1, grp = 0, L = {}, G = {} },
  pages = { { name = "Page 1", objs = {} } }, pg = 1, edit = false, learn = false, learnO = nil, learnSeen = false, learnT = 0, learnMsg = "",
  mm = { on = false, raw = "", wait = "", m = {} }, msel = {}, rev = "", lastSer = nil, hist = {}, saveAt = 0, savePend = nil,
  uid = 0, bv = 0, scroll = 0, zoom = math.max(6, ld("zoom", 20)), sx = 0, unit = 20, clip = {}, err = "", errT = 0, errLast = nil,
  sid = "w" .. string.format("%x", math.floor(now() * 1000) % 1048576), seq = 0, q = {}, sentAt = 0, dirty = false,
  pdown = false, prdown = false, skip = false, drag = nil, taps = {}, edtap = {}, lastLay = "", msg = "", msgT = 0 }
for i = 1, 8 do S.vals.L[i] = { alive = false, st = 0, fl = 0, g = 0, v = {}, bm = -1 } end
DM.S = S

-- ═══════════ catalogue / valeurs / disposition ═══════════
local function split(s, sep)
  local t, i = {}, 1
  while true do
    local a = s:find(sep, i, true)
    if not a then t[#t + 1] = s:sub(i); break end
    t[#t + 1] = s:sub(i, a - 1); i = a + #sep
  end
  return t
end
local function parse_cat(str)
  if str == "" or str == S.catRaw then return end
  S.catRaw = str
  local c = { K = {}, B = {}, kl = {}, bl = {}, kg = {}, bg = {} }
  for _, e in ipairs(split(str, "|")) do
    local f = split(e, ",")
    if f[1] == "K" then
      local k = { id = f[2], lab = f[3], lo = tonumber(f[4]) or 0, hi = tonumber(f[5]) or 1, def = tonumber(f[6]) or 0, cur = f[7], fmt = f[8],
        fam = f[9] or "", step = f[10] == "1", g = f[11] == "g" }
      c.K[k.id] = k
      if k.g then c.kg[#c.kg + 1] = k else c.kl[#c.kl + 1] = k end
    elseif f[1] == "B" then
      local b = { id = f[2], lab = f[3], gate = f[4] == "1", fam = f[5] or "", g = f[6] == "g", modes = f[7] or "", si = #c.bl }
      c.B[b.id] = b
      if b.g then c.bg[#c.bg + 1] = b else c.bl[#c.bl + 1] = b end
    end
  end
  S.cat = c
end
local function parse_vals(str)
  if str == "" then return end
  local parts = split(str, ";")
  local h = split(parts[1], ",")
  S.vals.sel = tonumber(h[1]) or 1; S.vals.grp = tonumber(h[2]) or 0
  for j = 2, #parts do
    local f = split(parts[j], ",")
    if f[1] == "G" then
      local G = {}
      for x = 2, #f do local k = f[x]:match("^(.*):[^:]*$"); if k then G[k] = tonumber(f[x]:match(":([^:]*)$")) or 0 end end
      S.vals.G = G
    else
      local i = tonumber(f[1])
      if i and i >= 1 and i <= 8 then
        local L = S.vals.L[i]
        L.alive = f[2] == "1"; L.st = tonumber(f[3]) or 0; L.fl = math.floor(tonumber(f[4]) or 0); L.g = tonumber(f[5]) or 0
        for n, k in ipairs(S.cat.kl) do local v = tonumber(f[5 + n]); if v then L.v[k.id] = v end end
        local nk = #S.cat.kl
        L.bm = #f > 5 + nk and (tonumber(f[6 + nk]) or 0) or -1
      end
    end
  end
end
local function parse_layout(str)
  local pages = {}
  local k2 = 2
  if str:sub(1, 3) == "#2|" then k2 = 1; str = str:sub(4) end
  for _, pp in ipairs(split(str, "|")) do
    if pp ~= "" then
      local k = pp:find("~", 1, true)
      local name = k and pp:sub(1, k - 1) or pp
      local rest = k and pp:sub(k + 1) or ""
      local objs = {}
      for _, o in ipairs(split(rest, ";")) do
        local f = split(o, ",")
        if #f >= 7 and DEF[f[1]] then
          S.uid = S.uid + 1
          objs[#objs + 1] = { uid = S.uid, t = f[1], x = (tonumber(f[2]) or 0) * k2, y = (tonumber(f[3]) or 0) * k2,
            w = math.max(1, (tonumber(f[4]) or 2) * k2), h = math.max(1, (tonumber(f[5]) or 2) * k2),
            f = f[6], s = (f[7] ~= "" and f[7] or "s"), m = f[8] or "", lab = f[9] or "", led = f[10] or "", n = nil, hold = 0 }
        end
      end
      pages[#pages + 1] = { name = clean(name) ~= "" and clean(name) or ("Page " .. (#pages + 1)), objs = objs }
    end
  end
  if #pages == 0 then pages[1] = { name = "Page 1", objs = {} } end
  return pages
end
local function ser()
  local ps = {}
  for _, p in ipairs(S.pages) do
    local os = {}
    for _, o in ipairs(p.objs) do
      local f = { o.t, o.x, o.y, o.w, o.h, o.f, o.s, o.m, clean(o.lab) }
      if o.led and o.led ~= "" then f[#f + 1] = clean(o.led) end
      os[#os + 1] = table.concat(f, ",")
    end
    ps[#ps + 1] = clean(p.name) .. "~" .. table.concat(os, ";")
  end
  return "#2|" .. table.concat(ps, "|")
end
local function cur() return S.pages[S.pg] or S.pages[1] end

-- ═══════════ regles de la page ═══════════
local function is_txt(id) return tostring(id or ""):sub(1, 2) == "t:" end
local function txt_of(id) return udec(tostring(id):sub(3)) end
local function txt_id(t) return "t:" .. urlenc((t:gsub("[\t\r\n]", " ")):match("^%s*(.-)%s*$")):gsub("~", "%%7E") end
local function txt_fmt(t)
  local a, ua, b, ub = (t or ""):match("(-?%d+%.?%d*)([%a]*%%?)%s*%.%.%s*(-?%d+%.?%d*)([%a]*%%?)")
  if not a then return "pct" end
  return "R:" .. a .. "_" .. b .. "_" .. (((ub ~= "" and ub) or ua or ""):lower())
end
local TXK = { id = "", lab = "", lo = 0, hi = 1, def = 0, cur = "lin", fmt = "pct", fam = "rush", step = false, g = true }
local function kof(o)
  if is_txt(o.f) then
    local k = {}
    for a, b in pairs(TXK) do k[a] = b end
    k.fmt = txt_fmt(txt_of(o.f)); return k
  end
  return S.cat.K[o.f]
end
local function is_g(o)
  if is_txt(o.f) then return true end
  local c = (o.t == "btn") and S.cat.B[o.f] or S.cat.K[o.f]
  return (c and c.g) or o.f:match("^g_") ~= nil or o.f:match("^rush_") ~= nil
end
local QAB = { rec = 16, stop_play = 32, replace = 64, auto_rep = 128, multiply = 256, one_shot = 512, auto = 1024, mute = 2048, dub_ad = 4096, link = 8192, warp = 16384, slicer = 32768, cloud = 65536, beat_rep = 131072, full_loop = 262144, reverse = 1, pingpong = 1, pitch_m1 = 2, pitch_p1 = 2, pitch_m12 = 2, pitch_p12 = 2, speed_m = 4, speed_p = 4 }
local function tgt(o) local n = tonumber(o.s); if n and n >= 1 and n <= 8 then return math.floor(n) end return S.vals.sel end
local function norm(k, v)
  if k.cur == "log" then return clamp(math.log(math.max(v, k.lo) / k.lo) / math.log(k.hi / k.lo), 0, 1) end
  return clamp((v - k.lo) / (k.hi - k.lo), 0, 1)
end
local function real(k, n) if k.cur == "log" then return k.lo * (k.hi / k.lo) ^ n end return k.lo + n * (k.hi - k.lo) end
local function round(v) return math.floor(v + 0.5) end
local function rfmt(f, n)
  local p = split(f:sub(3), "_")
  local a, b, u = tonumber(p[1]), tonumber(p[2]), (p[3] or ""):lower()
  if not a or not b then return round(n * 100) .. "%" end
  local v, span = a + (b - a) * n, math.abs(b - a)
  if u == "db" then
    local function fp(d) if d <= -150 then return 0 end return (10 ^ (d / 20)) ^ (1 / 3) end
    local pp = fp(a) + (fp(b) - fp(a)) * n
    v = pp <= 1e-7 and -150 or 60 * math.log(pp, 10)
    return (v <= -149 and "-inf" or ((v > 0.5 and "+" or "") .. round(v))) .. " dB"
  end
  local t = (span >= 20 or u == "%") and tostring(round(v)) or (span >= 2 and string.format("%.1f", v) or string.format("%.2f", v))
  return ((v > 0 and a < 0) and "+" or "") .. t .. (u == "%" and "%" or (u ~= "" and (" " .. u) or ""))
end
local function fmt(k, v)
  local f = k.fmt
  if f == "pct" then return round(v * 100) .. "%"
  elseif f == "x" then return "x" .. string.format("%.2f", v)
  elseif f == "st" then return (v > 0 and "+" or "") .. string.format("%.1f", v) .. " st"
  elseif f == "ms" then return round(v) .. " ms"
  elseif f == "f2" then return string.format("%.2f", v)
  elseif f == "f3" then return string.format("%.3f", v)
  elseif f and f:sub(1, 2) == "R:" then return rfmt(f, v)
  elseif f and f:sub(1, 2) == "L:" then
    local L = split(f:sub(3), "_")
    return L[clamp(round(v), 0, #L - 1) + 1] or tostring(round(v))
  end
  return tostring(round(v))
end
local function label(o)
  local c = (o.t == "btn") and S.cat.B[o.f] or S.cat.K[o.f]
  if is_txt(o.f) then return (o.lab ~= "" and o.lab) or (txt_of(o.f) ~= "" and txt_of(o.f)) or "COMMANDE" end
  local base = (o.lab ~= "" and o.lab) or (c and c.lab) or (o.f:match("^rush_") and "rush supprimé" or o.f)
  if is_g(o) then return base end
  if o.lab == "" and o.t ~= "btn" and o.f == "out" then
    local L = S.vals.L[tgt(o)]; if L and (L.fl & 128) ~= 0 then base = "Width" end
  end
  local n = tonumber(o.s)
  return base .. ((n and n >= 1 and n <= 8) and (" L" .. math.floor(n)) or (o.s == "a" and " ALL" or ""))
end
local function lit(o, L)
  local st, cb = L.st, S.cat.B[o.f]
  if cb and cb.gate and L.bm >= 0 then return math.floor(L.bm / 2 ^ cb.si) % 2 == 1 end
  local b = ({ reverse = 1, pingpong = 2, slicer = 4, cloud = 8, beat_rep = 16, mute = 32, auto = 64 })[o.f]
  if b then return (L.fl & b) ~= 0 end
  if o.f == "rec" then return st == 1 or st == 3 or st == 8 end
  if o.f == "stop_play" then return st >= 2 and st <= 6 end
  if o.f == "replace" then return st == 4 or st == 5 end
  if o.f == "multiply" then return st == 6 end
  return false
end
local function lkey(o) return o.s .. "~" .. o.f .. "~" .. (o.t == "btn" and (o.m ~= "" and o.m or "n") or "k") end
local function lname(o)
  local n = tonumber(o.s)
  return label(o) .. ((not is_g(o) and not (n and n >= 1) and o.s ~= "a") and " (sélection)" or "")
end

-- ═══════════ commandes vers le pont ═══════════
local function send(key, cmd)
  if key then
    local q = {}
    for _, e in ipairs(S.q) do if e[2] ~= key then q[#q + 1] = e end end
    S.q = q
  end
  S.seq = S.seq + 1
  S.q[#S.q + 1] = { S.seq, key, cmd }
  while #S.q > 80 do table.remove(S.q, 1) end
  S.dirty = true
end
local function flush(t)
  if #S.q == 0 then return end
  if not S.dirty and t - S.sentAt < 0.15 then return end
  if t - S.sentAt < 0.035 then return end
  S.dirty = false; S.sentAt = t
  local out, len = {}, 0
  local first = math.max(1, #S.q - 39)
  for i = first, #S.q do
    local e = "#" .. S.q[i][1] .. ":" .. S.q[i][3]
    if #out > 0 and len + #e > 360 then break end
    out[#out + 1] = e; len = len + #e + 1
  end
  reaper.SetExtState(SECTION, "db_cmd", "@" .. S.sid .. ";" .. table.concat(out, ";"), false)
end
local function ack(val)
  local n = tonumber((("," .. (val or "")):match("," .. S.sid .. ":(%d+)")))
  if not n then return end
  local q = {}
  for _, e in ipairs(S.q) do if e[1] > n then q[#q + 1] = e end end
  S.q = q
end
-- selection d'un looper : meme canal que la page web (web_cmd du Launchpad, section nowundo_vl), renvoye jusqu'a l'accuse web_ack
local function select_looper(i)
  S.vals.sel = i
  S.wseq = (S.wseq or 0) + 1
  S.wq = S.wq or {}
  S.wq[#S.wq + 1] = { S.wseq, "SEL," .. i }
  while #S.wq > 20 do table.remove(S.wq, 1) end
  S.wsent = 0
end
local function wcmd(c)                                   -- 10 dec. : commande brute vers le Launchpad (LP / LR = pad looper du haut tenu / relache)
  S.wseq = (S.wseq or 0) + 1
  S.wq = S.wq or {}
  S.wq[#S.wq + 1] = { S.wseq, c }
  while #S.wq > 20 do table.remove(S.wq, 1) end
  S.wsent = 0
end
local function wflush(t)
  if not S.wq or #S.wq == 0 then return end
  local n = tonumber((("," .. reaper.GetExtState("nowundo_vl", "web_ack")):match("," .. S.sid .. ":(%d+)")))
  if n then
    local q = {}
    for _, e in ipairs(S.wq) do if e[1] > n then q[#q + 1] = e end end
    S.wq = q
    if #q == 0 then return end
  end
  if t - (S.wsent or 0) < 0.15 then return end
  S.wsent = t
  local out = {}
  for _, e in ipairs(S.wq) do out[#out + 1] = "#" .. e[1] .. ":" .. e[2] end
  reaper.SetExtState("nowundo_vl", "web_cmd", "@" .. S.sid .. ";" .. table.concat(out, ";"), false)
end

-- ═══════════ edition de la disposition ═══════════
local function toast(m) S.msg = m; S.msgT = now() end
local function hist_push(str)
  if str == "" or S.hist[#S.hist] == str then return end
  S.hist[#S.hist + 1] = str
  while #S.hist > 30 do table.remove(S.hist, 1) end
end
local function save()
  local c = ser()
  if S.lastSer and S.lastSer ~= c then hist_push(S.lastSer) end
  S.lastSer = c
  S.saveAt = now(); S.savePend = now() + 0.25
end
local function flush_save(t)
  if S.savePend and t >= S.savePend then
    S.savePend = nil; S.saveAt = t
    reaper.SetExtState(SECTION, "db_save", ser(), false)
  end
end
local function free_spot(w, h)
  local objs = cur().objs
  local C = DM.cols or 48
  for y = 0, 399 do for x = 0, C - w do
    local ok = true
    for _, o in ipairs(objs) do
      if x < o.x + o.w and o.x < x + w and y < o.y + o.h and o.y < y + h then ok = false; break end
    end
    if ok then return x, y end
  end end
  return 0, 0
end
local function new_obj(t, x, y, f, w, h)
  local d = DEF[t]
  S.uid = S.uid + 1
  local o = { uid = S.uid, t = t, x = x, y = y, w = w or d[1], h = h or d[2], f = f or d[3], s = "s", m = "", lab = "", led = "", n = nil, hold = 0 }
  cur().objs[#cur().objs + 1] = o
  save()
  return o
end
local function selected()
  local r = {}
  for _, o in ipairs(cur().objs) do if S.msel[o.uid] then r[#r + 1] = o end end
  return r
end
local function copy_sel()
  local sel = selected()
  if #sel == 0 then return end
  local x0, y0 = 1e9, 1e9
  for _, o in ipairs(sel) do x0 = math.min(x0, o.x); y0 = math.min(y0, o.y) end
  S.clip = {}
  for _, o in ipairs(sel) do S.clip[#S.clip + 1] = { t = o.t, x = o.x - x0, y = o.y - y0, w = o.w, h = o.h, f = o.f, s = o.s, m = o.m, lab = o.lab, led = o.led } end
  toast(#sel .. " objet(s) copié(s)")
end
local function paste()
  if #S.clip == 0 then return end
  local objs = cur().objs
  local bw = 0
  for _, c in ipairs(S.clip) do bw = math.max(bw, c.x + c.w) end
  local function fits(px, py)
    for _, c in ipairs(S.clip) do
      local x, y = px + c.x, py + c.y
      for _, o in ipairs(objs) do if x < o.x + o.w and o.x < x + c.w and y < o.y + o.h and o.y < y + c.h then return false end end
    end
    return true
  end
  local ax, ay
  for y = 0, 399 do
    for x = 0, math.max(DM.cols or 48, bw) - bw do if fits(x, y) then ax, ay = x, y; break end end
    if ax then break end
  end
  if not ax then ax, ay = 0, 0; for _, o in ipairs(objs) do ay = math.max(ay, o.y + o.h) end end
  S.msel = {}
  for _, c in ipairs(S.clip) do
    S.uid = S.uid + 1
    objs[#objs + 1] = { uid = S.uid, t = c.t, x = ax + c.x, y = ay + c.y, w = c.w, h = c.h, f = c.f, s = c.s, m = c.m or "", lab = c.lab or "", led = c.led or "", n = nil, hold = 0 }
    S.msel[S.uid] = true
  end
  save()
end
local function del_sel()
  local keep, n = {}, 0
  for _, o in ipairs(cur().objs) do if S.msel[o.uid] then n = n + 1 else keep[#keep + 1] = o end end
  if n == 0 then return end
  cur().objs = keep; S.msel = {}; save()
end
local function undo()
  local h = table.remove(S.hist)
  if not h then toast("rien à annuler"); return end
  local name = cur().name
  S.pages = parse_layout(h)
  S.lastSer = h
  S.pg = 1
  for i, p in ipairs(S.pages) do if p.name == name then S.pg = i end end
  S.msel = {}
  S.saveAt = now(); S.savePend = now() + 0.25
end
local function set_page(i)
  S.pg = clamp(i, 1, #S.pages); S.scroll = 0; S.msel = {}
  reaper.SetExtState(EXT, "page", cur().name, true)
end
local function adopt_layout(str, t)
  if str == "" then return true end
  if str:sub(1, 1) == "@" or not str:find("~", 1, true) then return true end
  if str == ser() then S.lastSer = str; return true end
  if S.savePend or t - S.saveAt < 1.5 then return false end
  if S.drag then return false end
  local want = reaper.GetExtState(EXT, "page")
  local pages = parse_layout(str)
  if S.lastSer and S.lastSer ~= str then hist_push(S.lastSer) end
  S.lastSer = str
  S.pages = pages
  S.pg = clamp(S.pg, 1, #pages)
  for i, p in ipairs(pages) do if p.name == want then S.pg = i end end
  S.msel = {}
  return true
end

-- ═══════════ MIDI Learn ═══════════
local function learn_pick(o)
  if S.learnO == o then
    S.learnO = nil; send("L", "L,-"); S.learnMsg = "Learn annulé"
  else
    S.learnO = o; S.learnSeen = false; S.learnT = now(); S.learnMsg = ""
    send("L", "L," .. o.s .. "," .. o.f .. "," .. (o.t == "btn" and "b" or "k") .. "," .. (o.t == "btn" and o.m or "") .. "," .. urlenc(lname(o)))
  end
end
local function lobj(i)
  S.lobj = S.lobj or {}
  if not S.lobj[i] then S.lobj[i] = { uid = -i, t = "btn", f = txt_id("l" .. i), s = "s", m = "", lab = "L" .. i, led = "" } end
  return S.lobj[i]
end
local function learn_set(on)
  S.learn = on
  if not on and S.learnO then S.learnO = nil; send("L", "L,-") end
  S.learnMsg = ""
end
local function mmap_in(val)
  local p = split(val or "", "|")
  S.mm = { on = p[1] == "1", raw = val or "", wait = p[2] or "", m = {} }
  for j = 3, #p do local k = p[j]:find("=", 1, true); if k and k > 1 then S.mm.m[p[j]:sub(1, k - 1)] = p[j]:sub(k + 1) end end
  if S.learnO then
    local k = lkey(S.learnO)
    if S.mm.wait == k then S.learnSeen = true
    elseif S.learnSeen or now() - S.learnT > 8 then
      S.learnMsg = S.mm.m[k] and ("Appris : « " .. lname(S.learnO) .. " » <- " .. S.mm.m[k])
        or (S.learnSeen and "Learn annulé" or "! le MIDI Learn n'a pas répondu : lance-le (version 9dec-retour ou plus)")
      S.learnO = nil
    end
  end
end

-- ═══════════ valeur d'un objet ═══════════
local function set_n(o, n)
  local k = kof(o); if not k then return end
  o.n = clamp(n, 0, 1); o.hold = now()
  local v = real(k, o.n)
  if k.step then v = round(v) end
  send("v" .. o.uid, "V," .. o.s .. "," .. o.f .. "," .. (math.abs(v) < 1e-4 and "0" or string.format("%.5g", v)))
end
local function refresh_n(o, t)
  local k = kof(o); if not k then return end
  if not o.drag and t - (o.hold or 0) > 0.4 then
    local L = S.vals.L[tgt(o)]
    local v
    if is_g(o) then v = S.vals.G[o.f] else v = L.v[o.f] end
    o.n = (v == nil) and norm(k, k.def) or norm(k, v)
  end
  if o.n == nil then o.n = norm(k, k.def) end
end

-- ═══════════ menus ═══════════
local function mlabel(s)
  s = tostring(s):gsub("|", "/")
  if s:match("^[!#<>%^]") then s = " " .. s end
  return s
end
-- items : { { t = "texte", f = fn, chk = bool, dis = bool, sub = {items} } | { sep = true } }
local function build_menu(items, leaves, out)
  for idx, it in ipairs(items) do
    if it.sep then out[#out + 1] = ""
    elseif it.sub then
      out[#out + 1] = ">" .. mlabel(it.t)
      build_menu(it.sub, leaves, out)
      out[#out] = "<" .. out[#out]
    else
      out[#out + 1] = (it.dis and "#" or "") .. (it.chk and "!" or "") .. mlabel(it.t)
      leaves[#leaves + 1] = it.f or function() end
    end
  end
end
local function show_menu(items)
  local leaves, out = {}, {}
  build_menu(items, leaves, out)
  gfx.x, gfx.y = gfx.mouse_x, gfx.mouse_y
  local r = gfx.showmenu(table.concat(out, "|"))
  S.skip = true
  r = math.floor(r or 0)
  if r > 0 and leaves[r] then leaves[r]() end
end
local FAMS = { { "rush", "Tes rushes" }, { "play", "Lecture / Sortie / Transport" }, { "pitch", "Pitch / Speed / Grain" }, { "inout", "In / Out / Rec" },
  { "slicer", "Slicer" }, { "cloud", "Cloud" }, { "global", "Global (tous les loopers)" }, { "drum", "Batteur" }, { "mod", "Modulation" },
  { "pages", "Pages Launchpad / Twister" }, { "", "Autres" } }
local function fam_known(f) for _, x in ipairs(FAMS) do if x[1] ~= "" and x[1] == f then return true end end return false end
local function ask(title, caption, default)
  local ok, v = reaper.GetUserInputs(title, 1, caption .. ",extrawidth=320", default or "")
  S.skip = true
  if ok then return v end
  return nil
end
local function props_mode(o)
  local b, txt = S.cat.B[o.f], is_txt(o.f)
  if txt and o.t == "btn" then return "ntgx" end
  if o.t == "btn" and b then return b.g and b.modes or (b.gate and "ng" or "") end
  return ""
end
local function changed(o) o.n = nil; o.hold = 0; save() end
local function set_func(o, id)
  o.f = id
  local m = props_mode(o)
  if o.m ~= "" and not m:find(o.m, 1, true) then o.m = "" end
  changed(o)
end
local function func_items(o, fn)
  local list = {}
  local src = o.t == "btn" and { S.cat.bl, S.cat.bg } or { S.cat.kl, S.cat.kg }
  for _, a in ipairs(src) do for _, c in ipairs(a) do list[#list + 1] = c end end
  local items = {}
  for _, fm in ipairs(FAMS) do
    local sub = {}
    for _, c in ipairs(list) do
      local fam = c.fam or ""
      if fam == fm[1] or (fm[1] == "" and not fam_known(fam)) then
        sub[#sub + 1] = { t = c.lab, chk = (o.f == c.id), f = function() fn(c.id) end }
      end
    end
    if #sub == 0 and fm[1] == "rush" then
      sub[1] = { t = o.t == "btn" and "(aucun rush trouvé : lance le Scenario une fois)" or "(aucun rush continu : plage a..b)", dis = true }
    end
    if #sub > 0 then items[#items + 1] = { t = fm[2], sub = sub } end
  end
  items[#items + 1] = { sep = true }
  items[#items + 1] = { t = o.t == "btn" and "Commande écrite (comme un rush)…" or "Commande écrite avec une plage (ex. pitch -12..12)…", f = function()
    local v = ask("Commande écrite", o.t == "btn" and "Commande (ex. l2 rec, l3 rev)" or "Commande avec plage (ex. pitch -12..12)", is_txt(o.f) and txt_of(o.f) or "")
    if v and v ~= "" then fn(txt_id(v)) end
  end }
  return items
end
local function rush_items(btn, fn)
  local items = {}
  local src = btn and S.cat.bg or S.cat.kg
  for _, c in ipairs(src) do if c.fam == "rush" and c.id:match("^rush_") then items[#items + 1] = { t = c.lab, f = function() fn(c.id) end } end end
  if #items == 0 then items[1] = { t = btn and "(aucun rush : lance le Scenario)" or "(aucun rush continu)", dis = true } end
  return items
end
local function obj_menu(o)
  local items = {}
  items[#items + 1] = { t = "MIDI Learn (cet objet)", f = function() if not S.learn then learn_set(true) end; learn_pick(o) end }
  if S.mm.m[lkey(o)] then items[#items + 1] = { t = "MIDI : " .. S.mm.m[lkey(o)], dis = true } end
  items[#items + 1] = { sep = true }
  if not S.edit then
    items[#items + 1] = { t = "Passer en édition", f = function() S.edit = true; S.learn = false end }
  else
    items[#items + 1] = { t = "Tes rushes", sub = rush_items(o.t == "btn", function(id) set_func(o, id) end) }
    items[#items + 1] = { t = "Fonction", sub = func_items(o, function(id) set_func(o, id) end) }
    if not is_g(o) then
      local cs = { { "s", "Sélection (looper / groupe sélectionné)" } }
      for i = 1, 8 do cs[#cs + 1] = { tostring(i), "L" .. i } end
      cs[#cs + 1] = { "a", "Tous les loopers" }
      local sub = {}
      for _, c in ipairs(cs) do sub[#sub + 1] = { t = c[2], chk = o.s == c[1], f = function() o.s = c[1]; changed(o) end } end
      items[#items + 1] = { t = "Cible", sub = sub }
    end
    local modes = props_mode(o)
    if #modes > 1 then
      local names = { n = (is_txt(o.f) or o.f:match("^rush_")) and "Auto (bascule si la fonction a un état)" or "Normal", x = "Normal (toujours un appui)", g = "Gate (tenu)", t = "Bascule" }
      local sub = {}
      for ch in modes:gmatch(".") do sub[#sub + 1] = { t = names[ch] or ch, chk = (o.m == "" and ch == "n") or o.m == ch, f = function() o.m = (ch == "n") and "" or ch; changed(o) end } end
      items[#items + 1] = { t = "Mode", sub = sub }
    end
    if o.t == "btn" and (is_txt(o.f) or o.f:match("^rush_")) then
      local sub = { { t = "Aucun (état du rush)", chk = (o.led == ""), f = function() o.led = ""; changed(o) end } }
      for _, r in ipairs(LEDS) do sub[#sub + 1] = { t = r, chk = (o.led == r), f = function() o.led = r; changed(o) end } end
      items[#items + 1] = { t = "Allumage", sub = sub }
    end
    if o.t ~= "btn" then                                              -- 10 dec. : valeur reprise au Clear du looper (10e champ ; vide = rien)
      local cur = (o.led ~= "" and tonumber(o.led)) and ("Valeur au Clear : " .. o.led) or "Valeur au Clear : aucune"
      items[#items + 1] = { t = cur .. "…", f = function()
        local v = ask("Valeur au Clear", (is_txt(o.f) or o.f:match("^rush_")) and "Position 0..1 (vide = rien)" or "Valeur dans l'unité du réglage (vide = rien)", o.led or "")
        if v ~= nil then v = v:gsub(",", "."); o.led = tonumber(v) and tostring(tonumber(v)) or ""; changed(o) end
      end }
    end
    items[#items + 1] = { t = "Nom…", f = function() local v = ask("Nom de l'objet", "Nom (vide = nom de la fonction)", o.lab); if v then o.lab = clean(v); changed(o) end end }
    if is_txt(o.f) then
      items[#items + 1] = { t = "Modifier la commande écrite…", f = function() local v = ask("Commande écrite", "Commande", txt_of(o.f)); if v and v ~= "" then set_func(o, txt_id(v)) end end }
    end
    items[#items + 1] = { sep = true }
    items[#items + 1] = { t = "Dupliquer", f = function()
      local x, y = free_spot(o.w, o.h)
      local c = new_obj(o.t, x, y, o.f, o.w, o.h); c.s = o.s; c.m = o.m; c.lab = o.lab; c.led = o.led
      S.msel = { [c.uid] = true }
    end }
    items[#items + 1] = { t = "Supprimer", f = function() S.msel = { [o.uid] = true }; del_sel() end }
  end
  show_menu(items)
end
local function add_menu(cx, cy)
  local items = {}
  local function put(t, f, w, h)
    local o = new_obj(t, cx, cy, f, w, h); S.msel = { [o.uid] = true }; return o
  end
  items[#items + 1] = { t = "Un de tes rushes (bouton)", sub = rush_items(true, function(id) put("btn", id, 8, 4) end) }
  items[#items + 1] = { t = "Un rush continu (knob)", sub = rush_items(false, function(id) put("knob", id) end) }
  items[#items + 1] = { sep = true }
  items[#items + 1] = { t = "+ Bouton", f = function() put("btn") end }
  items[#items + 1] = { t = "+ Knob", f = function() put("knob") end }
  items[#items + 1] = { t = "+ Slider horizontal", f = function() put("hs") end }
  items[#items + 1] = { t = "+ Slider vertical", f = function() put("vs") end }
  items[#items + 1] = { t = "+ Commande écrite (bouton)…", f = function()
    local v = ask("Commande écrite", "Commande (ex. l2 rec, l3 rev)", ""); if v and v ~= "" then put("btn", txt_id(v), 8, 4) end end }
  items[#items + 1] = { sep = true }
  items[#items + 1] = { t = "Coller", dis = (#S.clip == 0), f = paste }
  items[#items + 1] = { t = "Tout sélectionner", f = function() for _, o in ipairs(cur().objs) do S.msel[o.uid] = true end end }
  show_menu(items)
end
function DM.zoom_by(f)
  S.zoom = clamp(S.zoom * f, 6, 90); sv("zoom", S.zoom)
end
local function main_menu()
  local items = {}
  items[#items + 1] = { t = "Nouvelle page…", f = function()
    local v = ask("Nouvelle page", "Nom", "Page " .. (#S.pages + 1)); v = clean(v)
    if v ~= "" then S.pages[#S.pages + 1] = { name = v, objs = {} }; save(); set_page(#S.pages) end end }
  items[#items + 1] = { t = "Renommer la page…", f = function()
    local v = ask("Renommer la page", "Nom", cur().name); v = clean(v); if v ~= "" then cur().name = v; save(); set_page(S.pg) end end }
  items[#items + 1] = { t = "Supprimer la page", dis = (#S.pages < 2), f = function()
    if reaper.ShowMessageBox("Supprimer la page « " .. cur().name .. " » ?", "Dashboard", 4) == 6 then
      table.remove(S.pages, S.pg); save(); set_page(math.min(S.pg, #S.pages))
    end
    S.skip = true end }
  items[#items + 1] = { sep = true }
  items[#items + 1] = { t = "Annuler (Ctrl+Z)", dis = (#S.hist == 0), f = undo }
  items[#items + 1] = { t = "Copier (Ctrl+C)", f = copy_sel }
  items[#items + 1] = { t = "Coller (Ctrl+V)", dis = (#S.clip == 0), f = paste }
  items[#items + 1] = { t = "Supprimer la sélection (Suppr)", f = del_sel }
  items[#items + 1] = { sep = true }
  items[#items + 1] = { t = "Enregistrer comme modèle (projets neufs)", f = function()
    if reaper.ShowMessageBox("Enregistrer ce dashboard (toutes ses pages) comme modèle pour les projets neufs ?", "Dashboard", 4) == 6 then
      S.savePend = now(); send(nil, "M"); toast("modèle enregistré")
    end
    S.skip = true end }
  items[#items + 1] = { t = "Zoom +  (+ ou Ctrl + molette)", f = function() DM.zoom_by(1.15) end }
  items[#items + 1] = { t = "Zoom -  (- ou Ctrl + molette)", f = function() DM.zoom_by(1 / 1.15) end }
  items[#items + 1] = { t = "Zoom 100 %  (touche 0)", f = function() S.zoom = 20; sv("zoom", 20) end }
  items[#items + 1] = { t = "Bascule JOUER / EDITION : Ctrl+L (ou Cmd+L) sur la fenêtre", dis = true }
  show_menu(items)
end
local function page_menu()
  local items = {}
  for i, p in ipairs(S.pages) do items[#items + 1] = { t = p.name, chk = (i == S.pg), f = function() set_page(i) end } end
  show_menu(items)
end

-- ═══════════ dessin ═══════════
local TB, FOOT = 30, 18
local function setc(h, a) local r, g, b = rgb(h); gfx.set(r, g, b, a or 1) end
local function font(sz, bold)
  gfx.setfont(bold and 2 or 1, "Arial", math.max(8, math.floor(sz)), bold and 98 or 0)
end
local function text_at(s, x, y) gfx.x, gfx.y = x, y; gfx.drawstr(s) end
local function fit(s, maxw, base, bold)
  local sz = base
  while sz >= 8 do
    font(sz, bold)
    local w = gfx.measurestr(s)
    if w <= maxw then return sz, w end
    sz = sz - 1
  end
  font(8, bold)
  local w = gfx.measurestr(s)
  while #s > 1 and w > maxw do s = s:sub(1, -2); w = gfx.measurestr(s .. "..") end
  return 8, w, s .. ".."
end
local function ctext(s, x, y, w, h, base, bold)
  local sz, tw, cut = fit(s, w, base, bold)
  if cut then s = cut end
  local _, th = gfx.measurestr(s)
  text_at(s, x + (w - tw) * 0.5, y + (h - th) * 0.5)
end
local function geom(o)
  local u = S.unit
  return DM.ox + o.x * u, DM.oy + o.y * u - S.scroll, o.w * u, o.h * u
end
local function draw_obj(o, t)
  local x, y, w, h = geom(o)
  if y + h < TB or y > gfx.h - FOOT then return end
  local gl = is_g(o)
  local L = S.vals.L[tgt(o)]
  local dim = (not gl and o.s ~= "a" and not L.alive)
  local A = dim and 0.35 or 1
  local k = kof(o)
  local col
  if o.t == "btn" then
    local cb = S.cat.B[o.f]
    col = BCOL[o.f] or (cb and FAMC[cb.fam]) or (gl and FAMC.rush or "CCCCCC")
    local on
    if o.down then on = true
    elseif o.led ~= "" and LEDF[o.led] then on = LEDF[o.led](L)
    elseif gl then on = (S.vals.G[o.f:match("^rush_(%d+)$") and ("lit_" .. o.f:sub(6)) or o.f] or 0) > 0.5
    else on = lit(o, L) end
    do   -- 10 dec. : action en attente (Action Quantize) = le bouton clignote
      local qb = QAB[o.f]
      if qb and not gl and (math.floor((S.vals.G["qa" .. tgt(o)] or 0) / qb) % 2) == 1 then on = (math.floor(t * 4) % 2) == 0 end
    end
    setc(col, (on and 1 or 0.13) * A); gfx.roundrect(x + 1, y + 1, w - 2, h - 2, 4, 1)
    gfx.rect(x + 2, y + 2, w - 4, h - 4, 1)
    setc(col, (on and 1 or 0.45) * A); gfx.roundrect(x + 1, y + 1, w - 2, h - 2, 4, 0)
    if on then setc("111111", A) else setc(col, A) end
    ctext(label(o), x + 4, y + 2, w - 8, h - 4, math.min(18, h * 0.42), true)
  else
    setc("1c1c22", A); gfx.rect(x + 1, y + 1, w - 2, h - 2, 1)
    setc("333340", A); gfx.rect(x + 1, y + 1, w - 2, h - 2, 0)
    if not k then
      setc("ff8080", A)
      ctext(o.f:match("^rush_") and "rush introuvable : rechoisis-le (clic droit)" or "fonction inconnue", x + 3, y + 3, w - 6, h - 6, 12, false)
    else
      refresh_n(o, t)
      col = FAMC[(k.fam ~= "" and k.fam) or KFAM[o.f] or ""] or KCOL[k.fmt] or "888888"
      local vt = fmt(k, real(k, o.n))
      if o.t == "knob" then
        local lh = math.min(16, h * 0.18)
        setc("cccccc", A); ctext(label(o), x + 2, y + 1, w - 4, lh, lh * 0.8, false)
        local vh = math.min(18, h * 0.2)
        local r = math.max(6, math.min((w - 8) * 0.5, (h - lh - vh - 4) * 0.5))
        local cx, cy = x + w * 0.5, y + lh + 2 + r
        local a0, a1 = -0.75 * math.pi, 0.75 * math.pi
        setc("2c2c34", A)
        for d = 0, 3 do gfx.arc(cx, cy, r - d, a0, a1, 1) end
        if o.n > 0.002 then
          setc(col, A)
          for d = 0, 3 do gfx.arc(cx, cy, r - d, a0, a0 + (a1 - a0) * o.n, 1) end
        end
        setc("1c1c22", A); gfx.circle(cx, cy, r * 0.62, 1, 1)
        local ang = a0 + (a1 - a0) * o.n
        setc("dddddd", A)
        gfx.line(cx, cy, cx + math.sin(ang) * r * 0.6, cy - math.cos(ang) * r * 0.6)
        setc("ffffff", A); ctext(vt, x + 2, y + h - vh - 1, w - 4, vh, vh * 0.85, true)
      elseif o.t == "hs" then
        local rh = math.min(20, h * 0.5)
        setc("cccccc", A); font(math.min(14, rh * 0.75)); text_at(label(o), x + 5, y + 3)
        setc("ffffff", A); local tw = gfx.measurestr(vt); text_at(vt, x + w - tw - 5, y + 3)
        local th = math.max(6, math.min(16, h * 0.3))
        local ty = y + h - th - 5
        setc("2c2c34", A); gfx.rect(x + 5, ty, w - 10, th, 1)
        setc(col, A); gfx.rect(x + 5, ty, (w - 10) * o.n, th, 1)
      else
        local lh, vh = math.min(16, h * 0.12), math.min(16, h * 0.12)
        setc("cccccc", A); ctext(label(o), x + 2, y + 1, w - 4, lh + 2, lh, false)
        local tw = math.max(6, math.min(w * 0.4, 18))
        local ty, th = y + lh + 5, h - lh - vh - 10
        setc("2c2c34", A); gfx.rect(x + (w - tw) * 0.5, ty, tw, th, 1)
        setc(col, A); gfx.rect(x + (w - tw) * 0.5, ty + th * (1 - o.n), tw, th * o.n, 1)
        setc("ffffff", A); ctext(vt, x + 2, y + h - vh - 3, w - 4, vh + 2, vh, true)
      end
    end
  end
  if S.edit then
    if S.msel[o.uid] then setc("4aa3ff", 1); gfx.rect(x, y, w, h, 0); gfx.rect(x + 1, y + 1, w - 2, h - 2, 0)
    else setc("ffffff", 0.18); gfx.rect(x, y, w, h, 0) end
    setc("4aa3ff", 0.9); gfx.rect(x + w - 9, y + h - 9, 8, 8, 1)
  elseif S.learn then
    local w2 = (S.learnO == o)
    if w2 then setc("4aa3ff", 0.35 + 0.25 * math.sin(t * 8)); gfx.rect(x, y, w, h, 1) end
    setc("4aa3ff", 0.9); gfx.rect(x, y, w, h, 0)
    local m = w2 and "MIDI ?" or (S.mm.m[lkey(o)] or "")
    if m ~= "" then setc("ffffff", 1); font(10); text_at(m, x + 4, y + h - 13) end
  end
end
local TBX = {}
local function tbtn(id, txt, x, on, col)
  font(13, true)
  local w = gfx.measurestr(txt) + 16
  setc(on and (col or "4aa3ff") or "34343e", 1); gfx.roundrect(x, 4, w, TB - 8, 4, 1); gfx.rect(x + 1, 5, w - 2, TB - 10, 1)
  setc(on and "111111" or "dddddd", 1); text_at(txt, x + 8, 4 + (TB - 8 - 13) * 0.5 - 1)
  TBX[#TBX + 1] = { id = id, x = x, w = w }
  return x + w + 4
end
local function draw_top()
  TBX = {}
  setc("18181c", 1); gfx.rect(0, 0, gfx.w, TB, 1)
  local x = 4
  x = tbtn("page", "v " .. cur().name, x, false)
  for i = 1, 8 do
    local on = (S.vals.sel == i) and (((S.vals.G and S.vals.G.selin) or 0) == 0)
    local sx = x
    setc(LCOL[i], S.vals.L[i].alive and 1 or 0.3)
    gfx.rect(sx, 4, 26, TB - 8, 1)
    local gg = S.vals.L[i].g or 0                                   -- 10 dec. : groupe du looper (couleurs du Launchpad)
    if gg >= 1 and gg <= 4 then setc(({"FF7A00", "A0002A", "30E060", "E040FF"})[gg], 1); gfx.rect(sx, TB - 9, 26, 5, 1) end
    if on and gg > 0 and gg == (S.vals.grp or 0) and (now() * 4) % 2 < 1 then setc("000000", 0.45); gfx.rect(sx, 4, 26, TB - 8, 1) end   -- clignote : selectionne dans le groupe actif
    if on then setc("ffffff", 1); gfx.rect(sx, 4, 26, TB - 8, 0); gfx.rect(sx + 1, 5, 24, TB - 10, 0) end
    setc("111111", 1); font(12, true); local tw = gfx.measurestr("L" .. i); text_at("L" .. i, sx + (26 - tw) * 0.5, 8)
    if S.learn then
      local lo = lobj(i)
      setc("4aa3ff", S.learnO == lo and (0.5 + 0.4 * math.sin(now() * 8)) or 0.9); gfx.rect(sx, 4, 26, TB - 8, 0); gfx.rect(sx + 1, 5, 24, TB - 10, 0)
      local m = S.learnO == lo and "?" or (S.mm.m[lkey(lo)] or "")
      if m ~= "" then font(9); setc("ffffff", 1); text_at(m, sx + 1, TB - 12) end
    end
    TBX[#TBX + 1] = { id = "L" .. i, x = sx, w = 26 }
    x = x + 28
  end
  x = x + 4
  for k = 1, 8 do                                                   -- 10 dec. : selection des 8 entrees (sends des rushes)
    local on = ((S.vals.G and S.vals.G.selin) or 0) == k
    setc("7fb2ff", on and 1 or 0.45); gfx.rect(x, 4, 26, TB - 8, 1)
    if on then setc("ffffff", 1); gfx.rect(x, 4, 26, TB - 8, 0); gfx.rect(x + 1, 5, 24, TB - 10, 0) end
    setc("111111", 1); font(12, true); local tw = gfx.measurestr("I" .. k); text_at("I" .. k, x + (26 - tw) * 0.5, 8)
    TBX[#TBX + 1] = { id = "I" .. k, x = x, w = 26 }
    x = x + 28
  end
  x = x + 6
  x = tbtn("mode", S.edit and "JOUER" or "EDITION", x, S.edit, "FFB020")
  x = tbtn("midi", "MIDI", x, S.learn, "4aa3ff")
  if S.edit then x = tbtn("add", "+ Ajouter", x, false) end
  x = tbtn("zm", "Z-", x, false)
  x = tbtn("zp", "Z+", x, false)
  x = tbtn("menu", "MENU", x, false)
end
local function draw_foot()
  setc("18181c", 1); gfx.rect(0, gfx.h - FOOT, gfx.w, FOOT, 1)
  font(12)
  local m, col = "", "888888"
  if S.catRaw == "" then m = "! pas de réponse du pont : lance NowUndo_Twister_Web.lua"; col = "ff9f43"
  elseif S.err ~= "" and now() - S.errT < 10 then m = "Commande refusée " .. S.err:gsub("^[%d%.]+%s*", ""); col = "ff8080"
  elseif S.learn then
    col = "4aa3ff"
    if not S.mm.raw or S.mm.raw == "" then m = "! pas de réponse du pont web (MIDI Learn)"
    elseif not S.mm.on then m = "! lance le script MIDI Learn dans REAPER"
    elseif S.learnO then m = "« " .. lname(S.learnO) .. " » : bouge un contrôle MIDI… (reclique l'objet = annuler)"
    else m = S.learnMsg ~= "" and S.learnMsg or "MIDI LEARN : clique un objet" end
  elseif S.msg ~= "" and now() - S.msgT < 3 then m = S.msg; col = "dddddd"
  elseif S.edit then m = "EDITION : glisser = déplacer · coin = taille · double clic / clic droit = réglages · clic droit sur le vide = ajouter (rushes)"
  end
  setc(col, 1); text_at(m, 6, gfx.h - FOOT + 2)
end

-- ═══════════ interactions ═══════════
local function obj_at(mx, my)
  local objs = cur().objs
  for i = #objs, 1, -1 do
    local o = objs[i]
    local x, y, w, h = geom(o)
    if mx >= x and mx < x + w and my >= y and my < y + h then return o, x, y, w, h end
  end
end
local function slide(o, mx, my)
  local x, y, w, h = geom(o)
  if o.t == "hs" then set_n(o, (mx - (x + 5)) / math.max(1, w - 10))
  else
    local lh, vh = math.min(16, h * 0.12), math.min(16, h * 0.12)
    local ty, th = y + lh + 5, h - lh - vh - 10
    set_n(o, 1 - (my - ty) / math.max(1, th))
  end
end
local function top_click(id)
  if id == "page" then page_menu()
  elseif id == "mode" then
    if not S.edit and S.learn then learn_set(false) end
    S.edit = not S.edit; S.msel = {}
    if not S.edit and S.savePend then S.savePend = now() end
  elseif id == "midi" then
    if not S.learn and S.edit then S.edit = false; S.msel = {} end
    learn_set(not S.learn)
  elseif id == "add" then
    local x, y = free_spot(6, 4); add_menu(x, y)
  elseif id == "zm" then DM.zoom_by(1 / 1.15)
  elseif id == "zp" then DM.zoom_by(1.15)
  elseif id == "menu" then main_menu()
  elseif id:match("^I%d$") then
    local n = tonumber(id:sub(2))
    S.vals.G = S.vals.G or {}; S.vals.G.selin = n; wcmd("INSEL," .. n)
  elseif id:match("^L%d$") then
    local n = tonumber(id:sub(2))
    if S.learn then learn_pick(lobj(n)) else
      S.vals.sel = n; S.ldown = n; if S.vals.G then S.vals.G.selin = 0 end
      S.lctl = (gfx.mouse_cap & (4 | 32)) ~= 0                    -- Ctrl / Cmd = HOLD : grouper / degrouper
      if S.lctl then wcmd("H,1") end
      wcmd("LP," .. n)
    end
  end
end
local function release_L()
  if S.ldown then
    wcmd("LR," .. S.ldown); S.ldown = nil
    if S.lctl then S.lctl = false; wcmd("H,0") end
  end
end
local function release_all()
  release_L()
  for _, p in ipairs(S.pages) do for _, o in ipairs(p.objs) do
    if o.down then o.down = false; send(nil, "B," .. o.s .. "," .. o.f .. ",0," .. (o.m ~= "" and o.m or "n")) end
  end end
end
local function on_press(mx, my, cap, t)
  if my < TB then
    for _, b in ipairs(TBX) do if mx >= b.x and mx < b.x + b.w then top_click(b.id); return end end
    return
  end
  if my > gfx.h - FOOT then return end
  local o, x, y, w, h = obj_at(mx, my)
  local ctrl = (cap & 4) ~= 0 or (cap & 8) ~= 0
  if not o then
    if S.edit and not ctrl then S.msel = {} end
    return
  end
  if S.learn and not S.edit then learn_pick(o); return end
  if S.edit then
    local rs = (mx >= x + w - 11 and my >= y + h - 11)
    S.drag = { ed = rs and "size" or "move", o = o, px = mx, py = my, x = o.x, y = o.y, w = o.w, h = o.h, moved = false, add = ctrl }
    if not rs and S.msel[o.uid] and next(S.msel, next(S.msel)) then
      S.drag.grp = {}
      for _, a in ipairs(cur().objs) do if S.msel[a.uid] then S.drag.grp[#S.drag.grp + 1] = { a, a.x, a.y } end end
    end
    o.drag = true
    return
  end
  if o.t == "btn" then
    o.down = true; send(nil, "B," .. o.s .. "," .. o.f .. ",1," .. (o.m ~= "" and o.m or "n"))
    S.drag = { o = o }
    return
  end
  if t - (S.taps[o.uid] or 0) < 0.32 then
    S.taps[o.uid] = 0
    local k = kof(o); if k then set_n(o, norm(k, k.def)) end
    return
  end
  S.taps[o.uid] = t
  o.drag = true
  S.drag = { o = o, py = my, n0 = o.n or 0 }
  if o.t ~= "knob" then slide(o, mx, my) end
end
local function on_move(mx, my)
  local d = S.drag; if not d then return end
  local o = d.o
  if d.ed then
    local u = S.unit
    local dx, dy = round((mx - d.px) / u), round((my - d.py) / u)
    if math.abs(mx - d.px) > 4 or math.abs(my - d.py) > 4 then d.moved = true end
    if not d.moved then return end
    local C = DM.cols or 48
    if d.ed == "move" and d.grp then
      local mxx, myy = dx, dy
      for _, a in ipairs(d.grp) do mxx = math.max(-a[2], math.min(C - a[1].w - a[2], mxx)); myy = math.max(-a[3], myy) end
      for _, a in ipairs(d.grp) do a[1].x = a[2] + mxx; a[1].y = a[3] + myy end
    elseif d.ed == "move" then
      o.x = math.max(0, math.min(math.max(C, d.x + o.w) - o.w, d.x + dx)); o.y = math.max(0, d.y + dy)
    else
      o.w = math.max(1, math.min(math.max(C, d.x + d.w) - o.x, d.w + dx)); o.h = math.max(1, d.h + dy)
    end
    return
  end
  if o.t == "knob" then if math.abs(d.py - my) > 2 then set_n(o, d.n0 + (d.py - my) / 180) end
  elseif o.t ~= "btn" then slide(o, mx, my) end
end
local function on_release(mx, my, t)
  release_L()
  local d = S.drag; S.drag = nil
  if not d then return end
  local o = d.o
  o.drag = false; o.hold = t
  if d.ed then
    if d.moved then save(); return end
    if d.add then if S.msel[o.uid] then S.msel[o.uid] = nil else S.msel[o.uid] = true end; return end
    local dbl = t - (S.edtap[o.uid] or 0) < 0.4
    S.edtap[o.uid] = dbl and 0 or t
    S.msel = { [o.uid] = true }
    if dbl then obj_menu(o) end
    return
  end
  if o.t == "btn" and o.down then o.down = false; send(nil, "B," .. o.s .. "," .. o.f .. ",0," .. (o.m ~= "" and o.m or "n")) end
end
local function on_rpress(mx, my)
  if my < TB then
    for _, b in ipairs(TBX) do
      if mx >= b.x and mx < b.x + b.w and b.id:match("^L%d$") then
        if not S.learn then S.edit = false; learn_set(true) end
        learn_pick(lobj(tonumber(b.id:sub(2)))); return
      end
    end
    return
  end
  if my > gfx.h - FOOT then return end
  local o = obj_at(mx, my)
  if o then
    if S.edit and not S.msel[o.uid] then S.msel = { [o.uid] = true } end
    obj_menu(o)
  elseif S.edit then
    local cx = clamp(math.floor((mx - DM.ox) / S.unit), 0, (DM.cols or 48) - 1)
    local cy = math.max(0, math.floor((my - DM.oy + S.scroll) / S.unit))
    add_menu(cx, cy)
  end
end
local function over_window() return gfx.mouse_x >= 0 and gfx.mouse_y >= 0 and gfx.mouse_x < gfx.w and gfx.mouse_y < gfx.h end
local function on_key(c)
  if c == 0 then return end
  if over_window() and (c == 12 or ((c == 108 or c == 76) and (gfx.mouse_cap & (4 | 32)) ~= 0)) then    -- Ctrl+L / Cmd+L : JOUER <-> EDITION, seulement souris au-dessus de la fenetre
    top_click("mode"); return
  end
  if S.edit then
    if c == 3 then copy_sel() elseif c == 22 then paste() elseif c == 1 then for _, o in ipairs(cur().objs) do S.msel[o.uid] = true end
    elseif c == 26 then undo() elseif c == 24 then copy_sel(); del_sel()
    elseif c == 6579564 or c == 8 then del_sel() elseif c == 27 then S.msel = {} end
  end
  if c == 43 or c == 61 then DM.zoom_by(1.15)
  elseif c == 45 then DM.zoom_by(1 / 1.15)
  elseif c == 48 then S.zoom = 20; sv("zoom", 20) end
end

-- ═══════════ lecture du pont ═══════════
local last = {}
local function poll(t)
  local function chg(k)
    local v = ex(k)
    if v ~= last[k] then last[k] = v; return v end
  end
  local v = chg("db_cat"); if v then parse_cat(v) end
  v = chg("db_ver"); if v then S.bv = tonumber(v) or 0 end
  v = chg("db_vals"); if v then parse_vals(v) end
  v = chg("db_ack"); if v then ack(v) end
  v = chg("db_mmap"); if v then mmap_in(v) end
  v = chg("db_layout"); if v then S.layRaw = v end
  v = chg("db_rev"); if v then S.revNew = v end
  if S.revNew and S.revNew ~= S.rev and adopt_layout(S.layRaw or "", t) then S.rev = S.revNew end
  if S.revNew and S.revNew == S.rev and S.layRaw and S.layRaw ~= ser() and not S.savePend and t - S.saveAt > 1.5 and not S.drag then
    adopt_layout(S.layRaw, t)
  end
  v = chg("db_err")
  if v then
    if S.errLast == nil then S.errLast = v
    elseif v ~= "" and v ~= S.errLast then S.errLast = v; S.err = v; S.errT = t end
  end
end

-- ═══════════ boucle ═══════════
function DM.frame()
  local t = now()
  poll(t)
  S.unit = S.zoom
  DM.cols = math.max(48, math.floor((gfx.w - 8) / S.unit))
  local mx_x = DM.cols
  for _, o in ipairs(cur().objs) do mx_x = math.max(mx_x, o.x + o.w) end
  local maxx = math.max(0, mx_x * S.unit - (gfx.w - 8))
  S.sx = clamp(S.sx, 0, maxx)
  DM.ox, DM.oy = 4 - S.sx, TB + 4
  local bot = 0
  for _, o in ipairs(cur().objs) do bot = math.max(bot, o.y + o.h) end
  local content = (bot + (S.edit and 6 or 1)) * S.unit
  local maxs = math.max(0, content - (gfx.h - TB - FOOT - 8))
  local cap0 = gfx.mouse_cap
  if gfx.mouse_wheel ~= 0 then
    if (cap0 & 4) ~= 0 or (cap0 & 32) ~= 0 then DM.zoom_by(gfx.mouse_wheel > 0 and 1.1 or 1 / 1.1)
    elseif (cap0 & 8) ~= 0 then S.sx = clamp(S.sx - gfx.mouse_wheel / 120 * S.unit * 3, 0, maxx)
    else S.scroll = clamp(S.scroll - gfx.mouse_wheel / 120 * S.unit * 3, 0, maxs) end
    gfx.mouse_wheel = 0
  end
  if gfx.mouse_hwheel and gfx.mouse_hwheel ~= 0 then S.sx = clamp(S.sx + gfx.mouse_hwheel / 120 * S.unit * 3, 0, maxx); gfx.mouse_hwheel = 0 end
  S.scroll = clamp(S.scroll, 0, maxs)
  DM.ox = 4 - S.sx
  -- souris
  local mx, my, cap = gfx.mouse_x, gfx.mouse_y, gfx.mouse_cap
  local down, rdown = (cap & 1) ~= 0, (cap & 2) ~= 0
  if S.skip then
    if not down and not rdown then S.skip = false end
    S.pdown, S.prdown = down, rdown
  else
    if down and not S.pdown then on_press(mx, my, cap, t)
    elseif down and S.pdown then on_move(mx, my)
    elseif not down and S.pdown then on_release(mx, my, t) end
    if rdown and not S.prdown then on_rpress(mx, my) end
    S.pdown, S.prdown = down, rdown
  end
  on_key(DM.key or 0)
  -- dessin
  setc("101014", 1); gfx.rect(0, 0, gfx.w, gfx.h, 1)
  local page = cur()
  if #page.objs == 0 and not S.edit then
    setc("888888", 1); font(14); text_at("Page vide : passe en EDITION, puis clic droit pour ajouter un objet ou un de tes rushes.", 14, TB + 16)
  end
  for _, o in ipairs(page.objs) do draw_obj(o, t) end
  draw_top(); draw_foot()
  flush(t); flush_save(t); wflush(t)
end
local win_t, win_sig = 0, ""
local function win_save(t)
  if t - win_t < 0.4 then return end
  win_t = t
  local d, x, y, w, h = gfx.dock(-1, 0, 0, 0, 0)
  d = math.floor(d or 0)
  if (w or 0) < 200 or (h or 0) < 100 then return end   -- fenetre en cours de fermeture / reduite : on garde la derniere bonne place
  local sig = d .. "," .. x .. "," .. y .. "," .. w .. "," .. h
  if sig == win_sig then return end
  win_sig = sig
  sv("dock", d)
  if d & 1 == 0 then sv("x", math.floor(x)); sv("y", math.floor(y)); sv("w", math.floor(w)); sv("h", math.floor(h)) end
end
local function loop()
  local c = gfx.getchar()
  if c < 0 then
    release_all(); flush(now() + 1)
    return
  end
  DM.key = c
  local ok, err = pcall(DM.frame)
  if not ok then
    reaper.SetExtState("NowUndo_DashWin", "err", tostring(err), false)
    local f = io.open(reaper.GetResourcePath() .. "/Dripsody_dashmirror_diag.txt", "a")
    if f then f:write(os.date("%H:%M:%S") .. " " .. VERSION .. " " .. tostring(err) .. "\n"); f:close() end
  end
  win_save(now())
  gfx.update()
  reaper.defer(loop)
end
function DM.start()
  local w, h = ld("w", 900), ld("h", 520)
  if w < 300 then w = 900 end
  if h < 200 then h = 520 end
  gfx.init("Dripsody Dashboard (miroir)", w, h, ld("dock", 0), ld("x", 140), ld("y", 140))
  S.pg = 1
  reaper.atexit(function() pcall(release_all); pcall(flush, now() + 1) end)
  loop()
end
if DASHMIRROR_TEST then DASHMIRROR_TEST.DM = DM else DM.start() end
