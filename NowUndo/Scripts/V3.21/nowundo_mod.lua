-- Dripsody : MODULATION de parametres (LFO / side-chain) posee par Dripsody sur la modulation NATIVE de REAPER.
-- 3 dec. 2026. Module charge par dofile (Launchpad = moteur, Twister = reglages) : il n'ouvre aucune fenetre, ne boucle pas.
--
-- * REAPER fait le calcul (fenetre « Parameter modulation ») : aucun cout CPU de plus. Ici on pose / regle / retire.
-- * Registre = ExtState de PROJET  Dripsody_Mod / list  (une ligne par modulation posee par Dripsody). Seules ces modulations
--   sont retirees par un Clear : une modulation faite a la main par l'utilisateur n'est JAMAIS touchee (il est toujours prioritaire).
-- * Proprietaire : "L3" (looper 3), "IN2" (entree 2), "" (autre piste). Le Clear d'un looper arrete celles de ce looper.
-- * Cles REAPER utilisees (TrackFX_Get/SetNamedConfigParm) : param.N.lfo.{active,shape,speed,strength,dir,phase,temposync,free},
--   param.N.acs.{active,chan,stereo,attack,release,dblo,dbhi,strength,dir}, param.N.mod.{active,baseline}.
--   NON VERIFIE dans REAPER : unite de lfo.speed en tempo sync (voir M.beat_speed), numerotation de acs.chan.
local M = {}
M.VERSION = "9dec-byp"                                           -- verifie par NowUndo_ModTest.lua (detecte une ancienne copie du module)
M.SEC = "Dripsody_Mod"
M.SHAPES = { "sine", "square", "saw", "ramp", "tri", "random" }        -- 0..5 (lfo.shape)
M.SHAPE_IDX = { sine = 0, sin = 0, square = 1, sq = 1, saw = 2, ramp = 3, tri = 4, triangle = 4, random = 5, rnd = 5, sh = 5, snh = 5, hold = 5 }
M.DEF = { start = 0, depth = 0.3, hz = 0.5, shape = 0, atk = 10, rel = 150, lo = -40, hi = -6, sidestrength = 0.5 }
M.HZ_MAX = 20                                                    -- 5 dec. : vitesse max en Hz (rush mlfo, knob Vitesse du Twister) ; avant 8
M.SIDE_CHAN = 2                                                       -- voies 3/4 de la piste modulee (index 0 = voies 1/2)

local function rp() return rawget(_G, "reaper") end
local function num(x, d) x = tonumber(x); if x == nil then return d end return x end

-- ---------------------------------------------------------------- registre
local FIELDS = { "id", "tg", "fg", "addr", "p", "kind", "owner", "name", "src", "srcname", "send", "base", "depth", "spv", "spsync", "dir", "chan", "paused", "hx" }   -- hx : GUID du JSFX NU_SH (S&H rapide)
function M.load()
  local L = {}
  local _, v = rp().GetProjExtState(0, M.SEC, "list")
  for line in (v or ""):gmatch("[^\n]+") do
    local f, e = {}, {}
    for x in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = x end
    for i, k in ipairs(FIELDS) do e[k] = f[i] end
    e.addr, e.p, e.base = tonumber(e.addr), tonumber(e.p), tonumber(e.base)
    e.send = tonumber(e.send) or 0
    e.depth, e.spv, e.spsync, e.dir, e.chan, e.paused = tonumber(e.depth), tonumber(e.spv), tonumber(e.spsync), tonumber(e.dir), tonumber(e.chan), tonumber(e.paused)   -- S&H (kind "sh")
    if e.id and e.id ~= "" and e.p then L[#L + 1] = e end
  end
  return L
end
function M.save(L)
  M._shdirty = true
  local o = {}
  for _, e in ipairs(L) do
    local f = {}
    for i, k in ipairs(FIELDS) do f[i] = tostring(e[k] == nil and "" or e[k]):gsub("[\t\n]", " ") end
    o[#o + 1] = table.concat(f, "\t")
  end
  rp().SetProjExtState(0, M.SEC, "list", table.concat(o, "\n"))
end
function M.get_entry(id) for _, e in ipairs(M.load()) do if e.id == id then return e end end end

-- ---------------------------------------------------------------- retrouver piste / effet
local function track_by_guid(g)
  local r = rp()
  for i = 0, r.CountTracks(0) - 1 do
    local tr = r.GetTrack(0, i)
    if r.GetTrackGUID(tr) == g then return tr end
  end
end
local function scan_guid(tr, guid, fx, depth)
  local r = rp()
  local ok, cnt = r.TrackFX_GetNamedConfigParm(tr, fx, "container_count")
  if ok and cnt ~= nil and cnt ~= "" and depth < 3 then
    for n = 0, (tonumber(cnt) or 0) - 1 do
      local _, a = r.TrackFX_GetNamedConfigParm(tr, fx, "container_item." .. n)
      a = tonumber(a)
      if a then
        if r.TrackFX_GetFXGUID(tr, a) == guid then return a end
        local f = scan_guid(tr, guid, a, depth + 1)
        if f then return f end
      end
    end
  end
end
function M.find_fx(tr, guid, addr)
  local r = rp()
  if addr and r.TrackFX_GetFXGUID(tr, addr) == guid then return addr end
  for fx = 0, r.TrackFX_GetCount(tr) - 1 do
    if r.TrackFX_GetFXGUID(tr, fx) == guid then return fx end
    local f = scan_guid(tr, guid, fx, 0)
    if f then return f end
  end
end
-- renvoie piste, effet (nil si l'effet / la piste n'existe plus)
function M.resolve(e)
  local tr = track_by_guid(e.tg)
  if not tr then return nil end
  local fx = M.find_fx(tr, e.fg, e.addr)
  if not fx then return nil end
  e.addr = fx
  return tr, fx
end

local function key(e, k) return string.format("param.%d.%s", e.p, k) end
-- BASE (mod.baseline) : mesure dans REAPER le 3 dec. -> pour un effet JSFX la base est en UNITES DU PARAMETRE (base 2 = 200 % sur Output
-- Volume 0..2), pas en 0..1. Ici « base » est toujours NORMALISEE 0..1 (comme e.base) ; la conversion se fait dans M.get / M.set.
local function is_jsfx(tr, fx)
  local r = rp()
  local _, nm = r.TrackFX_GetFXName(tr, fx, "")
  if tostring(nm or ""):match("^JS:") then return true end
  local ok, id = r.TrackFX_GetNamedConfigParm(tr, fx, "fx_type")
  return ok and tostring(id):upper():find("JS", 1, true) ~= nil
end
local function span(tr, fx, p)
  local ok, v, mn, mx = pcall(rp().TrackFX_GetParamEx, tr, fx, p)
  if ok and mn and mx and mx > mn then return mn, mx end
end
-- S&H (kind "sh") : pas de modulation REAPER, les reglages (profondeur, vitesse, base...) sont ceux du registre ; memes cles que le LFO
-- pour que la page Twister 10 les regle sans rien savoir de la difference
local SHKEY = { ["lfo.strength"] = "depth", ["lfo.speed"] = "spv", ["lfo.temposync"] = "spsync", ["lfo.dir"] = "dir", ["mod.baseline"] = "base" }
local function sh_save(e)
  local L = M.load()
  for i, x in ipairs(L) do if x.id == e.id then L[i] = e end end
  M.save(L)
end
function M.get(e, k)
  if e.kind == "sh" then
    if k == "lfo.shape" then return "5" end
    if k == "lfo.active" or k == "mod.active" then return (e.paused == 1) and "0" or "1" end
    local f = SHKEY[k]
    if f then local v = e[f]; return v ~= nil and tostring(v) or nil end
    return nil
  end
  local tr, fx = M.resolve(e)
  if not tr then return nil end
  local ok, v = rp().TrackFX_GetNamedConfigParm(tr, fx, key(e, k))
  if not ok then return nil end
  if k == "mod.baseline" and tonumber(v) and is_jsfx(tr, fx) then
    local mn, mx = span(tr, fx, e.p)
    if mn then return tostring((tonumber(v) - mn) / (mx - mn)) end
  end
  return v
end
function M.set(e, k, v)
  if e.kind == "sh" then
    if k == "mod.active" or k == "lfo.active" then              -- PAUSE du S&H : le parametre revient a sa base, plus de marches
      e.paused = (tonumber(v) == 0) and 1 or 0
      sh_save(e)
      if e.paused == 1 and e.base then
        local tr, fx = M.resolve(e)
        if tr then rp().TrackFX_SetParamNormalized(tr, fx, e.p, e.base) end
      end
      return true
    end
    local f = SHKEY[k]
    if f then e[f] = tonumber(v); sh_save(e); return true end
    return false
  end
  local tr, fx = M.resolve(e)
  if not tr then return false end
  if k == "mod.baseline" and tonumber(v) and is_jsfx(tr, fx) then
    local mn, mx = span(tr, fx, e.p)
    if mn then v = mn + math.max(0, math.min(1, tonumber(v))) * (mx - mn) end
  end
  return rp().TrackFX_SetNamedConfigParm(tr, fx, key(e, k), tostring(v))
end

-- 3 dec. : la modulation d'un parametre a un INTERRUPTEUR GENERAL (param.N.mod.active) en plus de lfo.active / acs.active :
-- sans lui REAPER ignore le LFO. On l'allume avec la valeur de base (le parametre garde sa valeur d'avant).
function M.enable(e)
  local tr, fx = M.resolve(e)
  if not tr then return end
  local v = rp().TrackFX_GetParamNormalized(tr, fx, e.p)
  M.set(e, "mod.baseline", e.base or v)
  M.set(e, "mod.active", 1)
end
-- Ce que REAPER a REELLEMENT retenu (relu apres la pose) : une ligne pour le journal / le fichier de diagnostic
M.KEYS = { "mod.active", "mod.baseline", "lfo.active", "lfo.shape", "lfo.speed", "lfo.temposync", "lfo.strength", "lfo.dir",
           "acs.active", "acs.chan", "acs.strength", "acs.dblo", "acs.dbhi" }
function M.readback(e)
  local o = {}
  for _, k in ipairs(M.KEYS) do
    local v = M.get(e, k)
    if v ~= nil and v ~= "" then o[#o + 1] = k .. "=" .. tostring(v):sub(1, 8) else o[#o + 1] = k .. "=?" end
  end
  return table.concat(o, " ")
end

-- ---------------------------------------------------------------- vitesse du LFO
-- Tempo sync : valeur = TEMPS par cycle (1/4 = 1, 1/8 = 0,5, 1/2 = 2, 1/1 = 4), comme lfo.speed en tempo sync de REAPER.  Si REAPER attend une
-- autre echelle, c'est LA qu'on corrige (une seule fonction).
function M.beat_speed(div)
  local a, b = tostring(div):match("^(%d+)/(%d+)$")
  a, b = tonumber(a), tonumber(b)
  if not a or not b or a == 0 or b == 0 then return nil end
  return 4 / b / a
end
function M.parse_speed(s)                                            -- "0.5", "2hz", "1/4"  ->  { sync = bool, v = nombre, label }
  s = tostring(s or ""):lower()
  local d = M.beat_speed(s)
  if d then return { sync = true, v = d, label = s } end
  local n = tonumber(s:match("^([%d%.]+)h?z?$"))
  if n and n > 0 then n = math.min(n, M.HZ_MAX); return { sync = false, v = n, label = string.format("%.2g Hz", n) } end
end
function M.apply_speed(e, sp)
  M.set(e, "lfo.temposync", sp.sync and 1 or 0)
  M.set(e, "lfo.speed", sp.v)
end

-- ---------------------------------------------------------------- poser / arreter
local function id_for(tg, fg, p) return (tg .. fg):gsub("[^%w]", ""):sub(-12) .. "_" .. p end
function M.find_entry(tr, fx, p)                                  -- l'entree du registre Dripsody pour ce parametre (nil = modulation a la main / aucune)
  local r = rp()
  return M.get_entry(id_for(r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx), p))
end
local function tn(tr) local _, n = rp().GetTrackName(tr); return n end

-- Dernier parametre touche -> piste, effet, parametre (ou nil + message).
-- 3 dec. : les reglages INTERNES de Dripsody (numero du tap, du clavier...) posent des parametres toutes les 2 s : REAPER les prend pour
-- « le dernier touche ». On les ignore : poll_touched() (appele souvent par le Launchpad) retient le dernier parametre touche qui n'est
-- PAS interne, et c'est lui que les rushes visent.
M.INTERNAL = { "nu_clavier", "nu_miditap", "nu_dropcapture", "dripsody clavier", "dripsody midi tap", "midi tap", "nu_sh", "dripsody s&h" }
local function is_internal(tr, fx)
  local r = rp()
  local _, nm = r.TrackFX_GetFXName(tr, fx, "")
  local ok, id = r.TrackFX_GetNamedConfigParm(tr, fx, "fx_ident")
  local h = (tostring(nm or "") .. " " .. (ok and tostring(id) or "")):lower()
  for _, w in ipairs(M.INTERNAL) do if h:find(w, 1, true) then return true end end
  return false
end
-- 9 dec. : le BYPASS d'un effet (activer / couper un slot FX, un container) n'est pas un reglage a moduler : REAPER le note
-- « dernier touche » des que Dripsody bascule un effet, et mlfo visait « Container : Bypass » au lieu de In / Out.
-- Il ne devient plus la cible par « dernier touche » (il reste choisissable par son nom : NowUndo_ModTarget.lua).
local function is_bypass(tr, fx, p)
  local r = rp()
  if not r.TrackFX_GetParamFromIdent then return false end
  local ok, bp = pcall(r.TrackFX_GetParamFromIdent, tr, fx, ":bypass")
  if not (ok and type(bp) == "number" and bp >= 0 and bp == p) then return false end
  local ok2, _, nm = pcall(r.TrackFX_GetParamName, tr, fx, p, "")   -- et son nom est bien « Bypass »
  return ok2 and tostring(nm or ""):lower():find("bypass", 1, true) ~= nil
end
local function live_touched()
  local r = rp()
  if not r.GetLastTouchedFX then return nil, "REAPER trop ancien (GetLastTouchedFX)" end
  local ok, t, fxn, pn = r.GetLastTouchedFX()
  if not ok then return nil, "aucune cible : bouge un reglage d'un looper (Twister, MIDI, Launchpad) ou touche un parametre dans REAPER, puis relance le rush" end
  if (t >> 16) ~= 0 then return nil, "effet d'item non gere" end
  local tr = (t & 0xFFFF) == 0 and r.GetMasterTrack(0) or r.GetTrack(0, (t & 0xFFFF) - 1)
  if not tr then return nil, "piste introuvable" end
  return tr, fxn, pn
end
-- DETECTION PAR MOUVEMENT (comme le script LFO_GUI de l'utilisateur) : REAPER ne note pas « dernier touche » quand on bouge un VST dans
-- son interface. On surveille donc les valeurs des parametres des effets dont l'INTERFACE EST OUVERTE (hors moteurs Dripsody : eux passent
-- par la detection gmem) : celui qui BOUGE devient la cible. Ignore les parametres deja modules.
local W = { snap = {}, t = 0 }
local function watch_skip(tr, fx)
  if is_internal(tr, fx) then return true end
  local _, nm = rp().TrackFX_GetFXName(tr, fx, "")
  nm = tostring(nm or ""):lower()
  return nm:find("nowundo", 1, true) ~= nil or nm:find("dripsody", 1, true) ~= nil
end
local WATCH_IGNORE = { "^pos %(", "^clock", "interne", "meter", "^vu" }
-- liste des effets dont l'INTERFACE est OUVERTE (fenetre flottante, ou affiche dans la chaine d'effets), containers compris
local function collect_open(r, tr, tg, parent, depth, out)
  local cnt = parent and (tonumber(select(2, r.TrackFX_GetNamedConfigParm(tr, parent, "container_count"))) or 0) or r.TrackFX_GetCount(tr)
  for n = 0, cnt - 1 do
    local fx
    if parent then fx = tonumber(select(2, r.TrackFX_GetNamedConfigParm(tr, parent, "container_item." .. n))) else fx = n end
    if fx then
      local ok, c = r.TrackFX_GetNamedConfigParm(tr, fx, "container_count")
      if ok and tonumber(c) and depth < 4 then collect_open(r, tr, tg, fx, depth + 1, out)
      elseif (r.TrackFX_GetFloatingWindow(tr, fx) ~= nil or r.TrackFX_GetOpen(tr, fx)) and not watch_skip(tr, fx) then
        out[#out + 1] = { tr = tr, fx = fx, tg = tg, fg = r.TrackFX_GetFXGUID(tr, fx) }
      end
    end
  end
end
-- texte de diagnostic de la surveillance (barre d'etat du Launchpad) : combien d'interfaces ouvertes / de parametres surveilles
function M.watch_info()
  return string.format("%d FX ouvert(s), %d params%s%s", W.nfx or 0, W.np or 0, W.big and " (un effet >600 params ignore)" or "",
    W.last and (", dernier mouvement : " .. W.last) or ", aucun mouvement vu")
end
function M.watch_tick()
  local r = rp()
  if not (r.CountTracks and r.TrackFX_GetOpen and r.TrackFX_GetFloatingWindow) then return end
  local now = r.time_precise()
  if now - W.t < 0.1 then return end
  W.t = now
  if now - (W.lt or -9) > 0.6 then                       -- liste des interfaces ouvertes : rafraichie 2 fois par seconde
    W.lt = now
    local list = {}
    for ti = 0, r.CountTracks(0) - 1 do
      local tr = r.GetTrack(0, ti)
      if tr and r.TrackFX_GetCount(tr) > 0 then collect_open(r, tr, r.GetTrackGUID(tr), nil, 0, list) end
    end
    W.list = list
  end
  local live = {}
  W.nfx, W.np = 0, 0
  for _, w in ipairs(W.list or {}) do
    local tr, fx, tg, fg = w.tr, w.fx, w.tg, w.fg
    local n = fg and r.TrackFX_GetNumParams(tr, fx) or 0
    if n > 600 then W.big = true end
    if n > 0 and n <= 600 then
      W.nfx, W.np = W.nfx + 1, W.np + n
      local key = tg .. fg
      live[key] = true
      local st = W.snap[key]
      if not st or st.n ~= n then
        st = { n = n, v = {} }
        for p = 0, n - 1 do st.v[p] = r.TrackFX_GetParamNormalized(tr, fx, p) end
        W.snap[key] = st
      else
        for p = 0, n - 1 do
          local v = r.TrackFX_GetParamNormalized(tr, fx, p)
          if math.abs(v - st.v[p]) > 1e-6 then
            st.v[p] = v
            local ok, m = r.TrackFX_GetNamedConfigParm(tr, fx, "param." .. p .. ".mod.active")
            if not (ok and m == "1") then
              local _, pn = r.TrackFX_GetParamName(tr, fx, p, "")
              local skip = false
              for _, pat in ipairs(WATCH_IGNORE) do if tostring(pn):lower():find(pat) then skip = true end end
              if not skip then
                M._user = { tg = tg, fg = fg, addr = fx, p = p, t = now }; M._dm = nil
                local _, fnm = r.TrackFX_GetFXName(tr, fx, "")
                W.last = tostring(fnm or ""):gsub("^[%w]+i?: ", ""):sub(1, 22) .. " : " .. tostring(pn)
              end
            end
          end
        end
      end
    end
  end
  for k in pairs(W.snap) do if not live[k] then W.snap[k] = nil end end
end

-- Cible choisie PAR SON NOM avec NowUndo_ModTarget.lua (utile pour les VST : REAPER ne note pas « dernier touche » quand on bouge
-- le reglage dans l'interface propre du plugin). ExtState nowundo_vl/mod_target = "pisteGUID|effetGUID|param|heure".
function M.read_target()
  local r = rp()
  if not r.GetExtState then return nil end
  local v = r.GetExtState("nowundo_vl", "mod_target")
  local tg, fg, p, t = tostring(v):match("^(.-)|(.-)|(%d+)|([%d%.]+)$")
  if not tg then return nil end
  local tr = track_by_guid(tg)
  local fx = tr and M.find_fx(tr, fg, nil)
  if not fx then return nil end
  return tr, fx, tonumber(p), tonumber(t), tg, fg
end
function M.poll_touched()
  pcall(M.watch_tick)
  do                                                   -- cible choisie a la main (nom) : elle gagne si elle est plus recente
    local tr, fx, p, t, tg, fg = M.read_target()
    if tr and t and t > (M._tgt_t or 0) then
      M._tgt_t = t
      M._user = { tg = tg, fg = fg, addr = fx, p = p, t = rp().time_precise() }
      M._dm = nil
    end
  end
  local tr, fx, p = live_touched()
  if not tr then return end
  local r = rp()
  local key = r.GetTrackGUID(tr) .. "|" .. tostring(r.TrackFX_GetFXGUID(tr, fx)) .. "|" .. tostring(p)
  if key == M._lk then return end
  M._lk = key
  if not is_internal(tr, fx) and not is_bypass(tr, fx, p) then
    M._user = { tg = r.GetTrackGUID(tr), fg = r.TrackFX_GetFXGUID(tr, fx), addr = fx, p = p, t = r.time_precise() }
  end
end
-- Les reglages automatiques de Dripsody volent le « dernier parametre touche » de REAPER : on le REMET sur celui de l'utilisateur
-- (cle REAPER last_touched : ecrire un numero de parametre = ce parametre redevient le dernier touche). Appele a chaque cycle du Launchpad.
function M.restore_touched()
  local u = M._user
  if not u then return end
  local tr, fx, p = live_touched()
  if not tr or not (is_internal(tr, fx) or is_bypass(tr, fx, p)) then return end
  local utr = track_by_guid(u.tg)
  local ufx = utr and M.find_fx(utr, u.fg, u.addr)
  if not ufx then return end
  rp().TrackFX_SetNamedConfigParm(utr, ufx, "last_touched", tostring(u.p))
  M._lk = u.tg .. "|" .. tostring(u.fg) .. "|" .. tostring(u.p)
end
-- Reglage de looper bouge VIA Dripsody (Twister, Launchpad, MIDI Learn, rushes...) : REAPER ne le compte pas comme « touche ».
-- id Dripsody (gmem +180) -> numero de slider du JSFX (= numero de parametre REAPER, a partir de 0)
M.ID2P = { [3]=0, [4]=1, [69]=1, [72]=29, [71]=73, [70]=72, [5]=2, [6]=3, [7]=4, [10]=8, [13]=11, [19]=17, [20]=18, [21]=19, [22]=20, [26]=24, [27]=25,
  [28]=26, [29]=27, [30]=28, [34]=32, [35]=33, [36]=34, [38]=36, [40]=38, [41]=39, [11]=9, [12]=10, [14]=12, [15]=13, [16]=14, [32]=30, [57]=55,
  [33]=31, [37]=35, [39]=37, [42]=41, [43]=42, [44]=43, [47]=46, [48]=47, [49]=48, [50]=49, [55]=54, [58]=56, [61]=59, [60]=58, [51]=50, [62]=61,
  [63]=62, [64]=63, [65]=65, [66]=66, [67]=67, [68]=68,
  [92]=15, [93]=16, [94]=5, [95]=22, [96]=6, [97]=64, [98]=77,   -- 5 dec. : interrupteurs (rev, ping-pong, slicer / mode, cloud, link, warp, BEAT REPEAT on/off = slider 78)
  [59]=23,                                   -- 5 dec. : fraction du Beat Repeat (slider 24 « Loop Quantize ») : ecrite par le rush brf / pads, manquait
  [90]=75, [91]=76 }     -- 90 = In, 91 = Out (sliders 76 / 77 du JSFX, en % de la boucle ; publies par les commandes d'edition In / Out)
-- 5 dec. : le JSFX n'a PAS de slider 61 (60 -> 62). Si REAPER numerote les parametres sans trou, tout slider >= 62 est decale d'un cran
-- (In = slider 76 serait le parametre 74, pas 75 : In / Out visaient le mauvais parametre, voire un parametre inexistant). On le MESURE
-- une fois par effet d'apres les noms des parametres (In / Out = « In (% de la boucle) » / « Out (% de la boucle) »).
local function jsfx_shift(tr, fx)
  local r = rp()
  local key = tostring(r.TrackFX_GetFXGUID(tr, fx))
  M._shift = M._shift or {}
  if M._shift[key] ~= nil then return M._shift[key] end
  local function nm(p) local ok, a, n = pcall(r.TrackFX_GetParamName, tr, fx, p, ""); return (ok and a and n) and tostring(n):lower() or "" end
  local sh
  if nm(75):find("in (% de la boucle)", 1, true) then sh = 0
  elseif nm(74):find("in (% de la boucle)", 1, true) then sh = -1 end
  if sh ~= nil then M._shift[key] = sh end            -- pas trouve : on ne retient pas (reessai au prochain mouvement)
  return sh or 0
end
function M.note_moved(tr, fx, id, val)
  local p = M.ID2P[id]
  if not (tr and fx and p) then return end
  if p >= 61 then p = p + jsfx_shift(tr, fx) end
  local r = rp()
  local now, tg, fg = r.time_precise(), r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx)
  -- 5 dec. (4) : un pad « br, brf 1/16 » allume le Beat Repeat (98) PUIS ecrit sa fraction (59 = Loop Quantize) : la fraction ne vole
  -- pas la cible au BR si elle arrive moins de 1,5 s apres lui sur le meme looper (sinon mlfo visait Loop Quantize)
  local d = M._dm
  local keep = id == 59 and d and d.id == 98 and d.tg == tg and d.fg == fg and now - (d.t or 0) < 1.5
  -- 1) la cible est retenue D'ABORD (rien ne peut l'empecher)
  M.kept = keep and true or false            -- lu par le Launchpad pour son journal (Dripsody_mod_diag.txt)
  if not keep then
    M._dm = { tg = tg, fg = fg, addr = fx, p = p, t = now, id = id }
    M._user = nil     -- le reglage Dripsody GAGNE tant que tu ne touches pas autre chose DANS REAPER
    pcall(function()
      local ltr, lfx, lp = live_touched()
      if ltr then M._lk = r.GetTrackGUID(ltr) .. "|" .. tostring(r.TrackFX_GetFXGUID(ltr, lfx)) .. "|" .. tostring(lp) end
    end)
  end
  -- 2) tu bouges le reglage pendant qu'il est module PAR NOUS : la base suit (sinon REAPER le remet a l'ancienne base a chaque bloc)
  if val and val > -999990 then
    pcall(function()
      local _, mn, mx = r.TrackFX_GetParamEx(tr, fx, p)
      if not (mn and mx and mx > mn) then return end
      local L, hit = M.load(), false
      for _, e in ipairs(L) do
        if e.tg == M._dm.tg and e.fg == M._dm.fg and e.p == p and e.kind ~= "" then
          local n = math.max(0, math.min(1, (val - mn) / (mx - mn)))
          e.base = n; M.set(e, "mod.baseline", n); hit = true
        end
      end
      if hit then M.save(L) end
    end)
  end
end
function M.last_touched()
  M.poll_touched()
  local u = M._user
  local d = M._dm
  if d and (not u or (u.t or 0) < d.t) then u = d end   -- le plus recent des deux : touche dans REAPER, ou bouge dans Dripsody
  if u then
    local tr = track_by_guid(u.tg)
    local fx = tr and M.find_fx(tr, u.fg, u.addr)
    if fx then return tr, fx, u.p end
  end
  local tr, fx, p = live_touched()
  if not tr then return nil, fx end
  if is_internal(tr, fx) or is_bypass(tr, fx, p) then return nil, "le dernier parametre touche est un reglage interne de Dripsody (ou un bypass) : touche d'abord le parametre voulu" end
  return tr, fx, p
end

-- owner_of(tr) -> "L3" / "IN2" / "" (fourni par le Launchpad, qui connait les pistes)
function M.entry_for(tr, fx, p, owner_of)
  local r = rp()
  local tg, fg = r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx)
  local id = id_for(tg, fg, p)
  local L = M.load()
  for _, e in ipairs(L) do if e.id == id then return e, L end end
  local _, fname = r.TrackFX_GetFXName(tr, fx, "")
  local _, pname = r.TrackFX_GetParamName(tr, fx, p, "")
  fname = (fname or ""):gsub("^[%w]+i?: ", ""):gsub("%s*%b()%s*$", "")
  local e = { id = id, tg = tg, fg = fg, addr = fx, p = p, kind = "", owner = owner_of and owner_of(tr) or "",
              name = tn(tr) .. " | " .. fname .. " : " .. (pname or ("param " .. p)), src = "", send = 0 }
  return e, L, true
end
local function put(L, e)
  for i, x in ipairs(L) do if x.id == e.id then L[i] = e; return end end
  L[#L + 1] = e
end

-- ce parametre a-t-il deja une modulation qui n'est pas la notre ? (faite a la main : on n'y touche pas)
local function foreign(tr, fx, p)
  local r = rp()
  for _, k in ipairs({ "lfo.active", "acs.active" }) do
    local ok, v = r.TrackFX_GetNamedConfigParm(tr, fx, string.format("param.%d.%s", p, k))
    if ok and v == "1" then return true end
  end
  return false
end

local drop_send   -- 5 dec. : declare ICI (defini plus bas) : M.lfo_last l'appelle (avant : nil -> erreur ligne 472 sur un side-chain)
-- LFO sur le dernier parametre touche. opts : { speed = "1/4"|"0.5"|nil, shape = "tri"|nil, depth = 0..1|nil, toggle = bool }
function M.lfo_last(opts, owner_of)
  opts = opts or {}
  local tr, fx, p
  if opts.target then tr, fx, p = opts.target[1], opts.target[2], opts.target[3] else tr, fx, p = M.last_touched() end   -- target : cible imposee (script de test)
  if not tr then return nil, fx end
  local e, L, new = M.entry_for(tr, fx, p, owner_of)
  local r = rp()
  if not new and e.kind ~= "" then
    if opts.toggle and (e.kind == "lfo" or e.kind == "sh") then return M.stop(e.id) end
  elseif foreign(tr, fx, p) then return nil, "deja module a la main (je n'y touche pas)" end
  -- BASE = valeur ACTUELLE du parametre (pas mod.baseline : tant que la modulation n'existe pas, REAPER y renvoie 0.5 par defaut,
  -- ce qui faisait sauter Decay & co. a 50 % a la pose du LFO et a l'arret)
  e.base = (not new and e.base) or r.TrackFX_GetParamNormalized(tr, fx, p)
  if e.kind == "side" then M.set(e, "acs.active", 0); drop_send(e, tr) end
  if opts.shape == "sh" then                                   -- SAMPLE & HOLD : valeurs en escalier, pose par Dripsody (REAPER n'a que Random = rampes)
    if e.kind == "lfo" then M.set(e, "lfo.active", 0); M.set(e, "mod.active", 0) end
    local sp = opts.speed and M.parse_speed(opts.speed) or { sync = false, v = 2 }
    e.kind = "sh"
    e.depth = opts.depth or e.depth or M.DEF.start   -- 9 dec. : une modulation neuve part a 0
    e.spv, e.spsync, e.dir = sp.v, sp.sync and 1 or 0, e.dir or 0
    put(L, e); M.save(L)
    return e
  end
  if e.kind == "sh" then M.sh_fast_off(e, true); e.hx = ""; e.kind = "lfo" end   -- retour a un vrai LFO REAPER
  e.kind = "lfo"
  put(L, e); M.save(L)
  M.enable(e)
  M.set(e, "lfo.active", 1)
  M.set(e, "lfo.dir", 0)
  M.set(e, "lfo.phase", 0)
  M.set(e, "lfo.shape", M.SHAPE_IDX[opts.shape or ""] or num(M.get(e, "lfo.shape"), M.DEF.shape))
  M.set(e, "lfo.strength", opts.depth or (new and M.DEF.start) or num(M.get(e, "lfo.strength"), M.DEF.depth))
  local sp = opts.speed and M.parse_speed(opts.speed) or (new and { sync = false, v = M.DEF.hz })
  if sp then M.apply_speed(e, sp) end
  return e
end

-- piste source d'un side-chain : "l3" / "in2" (tracks : table du Launchpad { loopers = {}, inputs = {} })
function M.source_track(src, tracks)
  local a, n = tostring(src or ""):lower():match("^(%a+)(%d+)$")
  n = tonumber(n)
  if a == "l" and n and tracks.loopers then return tracks.loopers[n] end
  if a == "in" and n and tracks.inputs then return tracks.inputs[n] end
end
-- supprime l'envoi side-chain cree par nous (jamais un envoi qui existait deja)
drop_send = function(e, tr)
  local r = rp()
  if e.kind ~= "side" or e.send ~= 1 then return end
  local st = track_by_guid(e.src or "")
  if st and tr then
    for s = r.GetTrackNumSends(st, 0) - 1, 0, -1 do
      if r.GetTrackSendInfo_Value(st, 0, s, "P_DESTTRACK") == tr and
         math.floor(r.GetTrackSendInfo_Value(st, 0, s, "I_DSTCHAN") or 0) == (e.chan or M.SIDE_CHAN) then r.RemoveTrackSend(st, 0, s) end
    end
  end
  e.send = 0
end

-- side-chain : l'audio de la piste src (looper / entree) module le dernier parametre touche
function M.side_last(src, tracks, owner_of)
  local tr, fx, p = M.last_touched()
  if not tr then return nil, fx end
  local st = M.source_track(src, tracks)
  if not st then return nil, "source inconnue : " .. tostring(src) .. " (l1..l8 / in1..in8)" end
  if st == tr then return nil, "la source ne peut pas etre la piste du parametre" end
  local e, L, new = M.entry_for(tr, fx, p, owner_of)
  local r = rp()
  if new and foreign(tr, fx, p) then return nil, "deja module a la main (je n'y touche pas)" end
  -- BASE = valeur ACTUELLE du parametre (pas mod.baseline : tant que la modulation n'existe pas, REAPER y renvoie 0.5 par defaut,
  -- ce qui faisait sauter Decay & co. a 50 % a la pose du LFO et a l'arret)
  e.base = (not new and e.base) or r.TrackFX_GetParamNormalized(tr, fx, p)
  -- VOIES : la 1re paire LIBRE de la piste modulee (3/4 si rien ne les utilise ; les voies deja prises par un envoi entrant sont evitees)
  local chan = (not new and e.chan) or nil
  if not chan then
    local used = {}
    pcall(function()
      for k = 0, r.GetTrackNumSends(tr, -1) - 1 do
        local d = math.floor(r.GetTrackSendInfo_Value(tr, -1, k, "I_DSTCHAN") or 0) % 1024
        used[d] = true; used[d + 1] = true
      end
    end)
    chan = M.SIDE_CHAN
    while (used[chan] or used[chan + 1]) and chan < 62 do chan = chan + 2 end
  end
  e.chan = chan
  if r.GetMediaTrackInfo_Value(tr, "I_NCHAN") < chan + 2 then r.SetMediaTrackInfo_Value(tr, "I_NCHAN", chan + 2) end
  local have = false
  for s = 0, r.GetTrackNumSends(st, 0) - 1 do
    if r.GetTrackSendInfo_Value(st, 0, s, "P_DESTTRACK") == tr and
       math.floor(r.GetTrackSendInfo_Value(st, 0, s, "I_DSTCHAN") or 0) == chan then have = true end
  end
  if not have then
    local s = r.CreateTrackSend(st, tr)
    if s and s >= 0 then
      r.SetTrackSendInfo_Value(st, 0, s, "I_SRCCHAN", 0)
      r.SetTrackSendInfo_Value(st, 0, s, "I_DSTCHAN", chan)
      r.SetTrackSendInfo_Value(st, 0, s, "I_SENDMODE", 3)
      r.SetTrackSendInfo_Value(st, 0, s, "I_MIDIFLAGS", 31)        -- AUCUN MIDI dans cet envoi (sinon le MIDI du looper joue le synthe)
      r.SetTrackSendInfo_Value(st, 0, s, "D_VOL", 1)
      r.SetTrackSendInfo_Value(st, 0, s, "B_MUTE", 0)
      e.send = 1
    else return nil, "REAPER n'a pas pu creer l'envoi vers la piste du reglage" end
  end
  e.src = r.GetTrackGUID(st)
  e.kind = "side"
  e.srcname = M.src_label(src)
  put(L, e); M.save(L)
  M.set(e, "lfo.active", 0)
  M.enable(e)
  M.set(e, "acs.active", 1)
  M.set(e, "acs.chan", chan)
  M.set(e, "acs.stereo", 1)
  M.set(e, "acs.dir", 1)
  if new then
    M.set(e, "acs.attack", M.DEF.atk); M.set(e, "acs.release", M.DEF.rel)
    M.set(e, "acs.dblo", M.DEF.lo); M.set(e, "acs.dbhi", M.DEF.hi); M.set(e, "acs.strength", M.DEF.start)
  end
  return e
end
-- 9 dec. (soir) : MODE mside. touch_probe = (cle, valeur) du dernier parametre touche ; side_pick = fin du mode (base = sonde prise a l'armement) :
-- un reglage NOUVEAU (autre cle, ou meme cle dont la valeur a bouge) est module par l'audio de src ; s'il l'etait deja : la modulation est retiree.
function M.touch_probe()
  local ok, tr, fx, p = pcall(M.last_touched)
  if not ok or not tr then return nil end
  local r = rp()
  return r.GetTrackGUID(tr) .. "|" .. tostring(r.TrackFX_GetFXGUID(tr, fx)) .. "|" .. tostring(p), r.TrackFX_GetParamNormalized(tr, fx, p)
end
function M.side_pick(src, tracks, owner_of, base)
  local key, val = M.touch_probe()
  if not key then return nil, "aucun parametre touche" end
  if base and base.key == key and math.abs((val or 0) - (base.val or 0)) < 1e-6 then
    local tr0, fx0, p0 = M.last_touched()                       -- 9 dec. : rien de nouveau touche mais le reglage VISE est deja module : on l'arrete (appui, appui)
    local id0 = tr0 and id_for(rp().GetTrackGUID(tr0), rp().TrackFX_GetFXGUID(tr0, fx0), p0)
    if id0 and M.get_entry(id0) then M.stop(id0); return "stop", id0 end
    return nil, "aucun nouveau reglage touche : touche ou bouge le reglage voulu PENDANT mside"
  end
  local tr, fx, p = M.last_touched()
  local r = rp()
  local id = id_for(r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx), p)
  if M.get_entry(id) then M.stop(id); return "stop", id end
  return M.side_last(src, tracks, owner_of)
end
function M.src_label(src) local a, n = tostring(src):lower():match("^(%a+)(%d+)$"); return a == "in" and ("IN" .. n) or ("L" .. (n or "?")) end

-- arrete UNE modulation : l'effet est retire, le parametre revient a sa base, l'envoi side-chain cree par nous est supprime
function M.stop(id)
  local r = rp()
  local L = M.load()
  for i, e in ipairs(L) do
    if e.id == id then
      local tr, fx = M.resolve(e)
      if e.kind == "sh" then M.sh_fast_off(e, true) end        -- S&H rapide : lien coupe, JSFX NU_SH retire
      if tr then
        local base = tonumber(M.get(e, "mod.baseline")) or e.base   -- base actuelle (normalisee ; suit les reglages a la main ; S&H : e.base)
        M.set(e, "lfo.active", 0); M.set(e, "acs.active", 0); M.set(e, "mod.active", 0)
        if base then r.TrackFX_SetParamNormalized(tr, fx, e.p, base) end
        drop_send(e, tr)
      end
      table.remove(L, i); M.save(L)
      if M._shn then M._shn[id] = nil end
      return nil, "stop"
    end
  end
end
-- ouvre la fenetre NATIVE de REAPER « Modulation / liaison du parametre » sur la cible. REAPER n'ouvre cette fenetre que pour le
-- DERNIER parametre touche : on tente de le lui faire retenir (ecriture de la meme valeur), sinon message pour le toucher une fois.
M.ACT_MODWIN = 41143                                   -- « FX: Show parameter modulation/link for last touched parameter »
function M.show_window()
  local r = rp()
  local tr, fx, p = M.last_touched()
  if not tr then return nil, fx end
  local function same()
    local ok, tn, f2, p2 = r.GetLastTouchedFX()
    if not ok or p2 ~= p or (f2 & 0xFFFFFF) ~= (fx & 0xFFFFFF) then return false end
    return tn > 0 and r.GetTrack(0, tn - 1) == tr
  end
  local ok0, same0 = pcall(same)
  if not (ok0 and same0) then
    pcall(r.TrackFX_SetParamNormalized, tr, fx, p, r.TrackFX_GetParamNormalized(tr, fx, p))   -- tente de le faire retenir par REAPER
  end
  local ok, ex = pcall(same)
  r.Main_OnCommand(M.ACT_MODWIN, 0)
  if not (ok and ex) then return true, "fenetre ouverte sur le dernier reglage touche dans REAPER : si ce n'est pas la cible, touche-la une fois" end
  return true
end

-- 5 dec. : type de modulation Dripsody du parametre VISE (dernier touche / bouge) : "lfo", "sh", "side" ou "" (aucune).
-- Le Launchpad le publie (nowundo_vl/mod_state) : le pad toggle des rushes mlfo / mside s'allume dessus et l'arrete d'un appui.
function M.target_state()
  local ok, tr, fx, p = pcall(M.last_touched)
  if not ok or not tr then return "" end
  local r = rp()
  local e = M.get_entry(id_for(r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx), p))
  return (e and e.kind) or ""
end
function M.stop_last()
  -- 5 dec. : moff / relachement (GATE) d'un rush : on prend l'ETAT du parametre vise. 1) le dernier parametre touche, s'il a une modulation
  -- Dripsody ; 2) sinon la modulation SELECTIONNEE (Twister « Choix » / derniere posee par un rush) ; 3) sinon un message.
  local r = rp()
  local tr, fx, p = M.last_touched()
  if tr then
    local id = id_for(r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx), p)
    if M.get_entry(id) then M.stop(id); return true end
  end
  local sel = r.GetExtState and r.GetExtState("nowundo_vl", "mod_sel") or ""
  if sel ~= "" and M.get_entry(sel) then M.stop(sel); return true end
  return nil, tr and "pas de modulation Dripsody sur ce parametre" or fx
end
-- Clear d'un looper : owner = "L3". Sans argument = tout ce que Dripsody a pose.
function M.clear(owner)
  local n = 0
  for _, e in ipairs(M.load()) do
    if owner == nil or e.owner == owner then M.stop(e.id); n = n + 1 end
  end
  return n
end
-- nettoyage : modulations dont l'effet / la piste a disparu (le projet a change)
function M.prune()
  for _, e in ipairs(M.load()) do if not M.resolve(e) then
    if e.kind == "sh" then M.sh_fast_off(e, true) end
    local L = M.load()
    for i, x in ipairs(L) do if x.id == e.id then table.remove(L, i) end end
    M.save(L)
  end end
end

-- ---------------------------------------------------------------- lecture pour l'affichage (Twister, web)
-- valeur courante du parametre module (0..1), pour l'anneau / la courbe animee
function M.value(e)
  local tr, fx = M.resolve(e)
  if not tr then return nil end
  return rp().TrackFX_GetParamNormalized(tr, fx, e.p)
end
-- Texte « piste | effet : parametre » de la cible actuelle de mlfo / mside (affichee en permanence dans la barre d'etat du Launchpad)
function M.target_label()
  local ok, tr, fx, p = pcall(M.last_touched)
  if not ok or not tr then return nil end
  local r = rp()
  local _, fname = r.TrackFX_GetFXName(tr, fx, "")
  local _, pname = r.TrackFX_GetParamName(tr, fx, p, "")
  fname = (fname or ""):gsub("^[%w]+i?: ", ""):gsub("%s*%b()%s*$", "")
  local label = tn(tr) .. " | " .. fname:sub(1, 24) .. " : " .. (pname or ("param " .. p))
  local L = M.load()
  local id = id_for(r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx), p)
  for _, e in ipairs(L) do if e.id == id and e.kind ~= "" then return label .. "  [" .. (e.kind == "side" and "SIDE" or (e.kind == "sh" and "S&H" or "LFO")) .. " actif]" end end
  return label
end
-- passage LFO REAPER <-> SAMPLE & HOLD sur la MEME entree (Twister page 10, knob Forme : cran 7 = S&H)
function M.to_sh(e)
  if e.kind == "sh" then return end
  local sync = M.get(e, "lfo.temposync") == "1"
  local v = tonumber(M.get(e, "lfo.speed")) or (sync and 1 or M.DEF.hz)
  local d = tonumber(M.get(e, "lfo.strength")) or M.DEF.depth
  local dir = tonumber(M.get(e, "lfo.dir")) or 0
  if e.kind == "lfo" then M.set(e, "lfo.active", 0); M.set(e, "mod.active", 0) end
  local L = M.load()
  for i, x in ipairs(L) do if x.id == e.id then
    x.kind, x.depth, x.spv, x.spsync, x.dir = "sh", d, v, sync and 1 or 0, dir
    e.kind, e.depth, e.spv, e.spsync, e.dir = x.kind, x.depth, x.spv, x.spsync, x.dir
  end end
  M.save(L)
end
function M.to_lfo(e, shape)
  if e.kind ~= "sh" then return end
  M.sh_fast_off(e, true); e.hx = ""
  local d, v, sync, dir = e.depth or M.DEF.depth, e.spv or M.DEF.hz, (e.spsync or 0) == 1, e.dir or 0
  local L = M.load()
  for i, x in ipairs(L) do if x.id == e.id then x.kind = "lfo"; x.hx = ""; e.kind = "lfo" end end
  M.save(L)
  M.enable(e)
  M.set(e, "lfo.active", 1)
  M.set(e, "lfo.dir", dir)
  M.set(e, "lfo.shape", shape or 0)
  M.set(e, "lfo.strength", d)
  M.apply_speed(e, { sync = sync, v = v })
end

-- 5 dec. : S&H RAPIDE. Un script Lua n'avance qu'au rythme de REAPER (~33 ms) : au-dessus de 4 Hz les pas deviennent irreguliers.
-- Au-dessus de 4 Hz (periode < M.SH_FAST), le S&H est donc joue par un petit JSFX (NU_SH, pose en fin de chaine de la piste du reglage,
-- au rythme de l'audio) et le reglage lui est LIE (lien de parametre natif de REAPER : base 0, echelle 100 % -> reglage = sortie du JSFX).
-- Transparent : memes reglages (Twister, rushes, panneau mp), bascule automatique dans les deux sens (retour au Lua au-dessus de
-- M.SH_SLOW, ecart = pas de va-et-vient), JSFX retire a l'arret / au retour LFO / au clear. Reglage dans un container : reste en Lua.
M.SH_FAST = 0.25
M.SH_SLOW = 0.30
M.SH_JS = { "JS:NowUndo/NU_SH.jsfx", "JS:NU_SH.jsfx", "NU_SH.jsfx" }
M._shx = {}                                                  -- id -> { hx = GUID du JSFX, tg, sig, fail }
local function cfg(tr, fx, k, v) return rp().TrackFX_SetNamedConfigParm(tr, fx, k, tostring(v)) end
local function sh_period(e, r)
  local v = e.spv or 2
  local period
  -- tempo sync : la vitesse est en TEMPS par cycle (M.beat_speed : 1/4 = 1 temps, 1/8 = 0,5 temps, 1/1 = 4 temps) ; libre : Hz
  if (e.spsync or 0) == 1 then period = v * 60 / math.max(20, (r.Master_GetTempo and r.Master_GetTempo()) or 120) else period = 1 / math.max(0.01, v) end
  return period
end
local function sh_diag(txt)
  pcall(function()
    local r = rp()
    local f = io.open((r.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a")
    if f then f:write(os.date("%H:%M:%S") .. " " .. txt .. "\n"); f:close() end
  end)
end
-- coupe le S&H rapide : lien retire, reglage remis a sa base, JSFX supprime. nosave : ne pas reecrire le registre (l'appelant le fait)
function M.sh_fast_off(e, nosave)
  local r = rp()
  local x = M._shx[e.id]
  local g = (x and x.hx) or e.hx
  if (g == nil or g == "") and not x then return end
  local tr, fx = M.resolve(e)
  if tr and fx then
    cfg(tr, fx, key(e, "plink.active"), 0)
    cfg(tr, fx, key(e, "mod.active"), 0)
    if e.base then r.TrackFX_SetParamNormalized(tr, fx, e.p, e.base) end
  end
  local ht = tr or track_by_guid((x and x.tg) or e.tg or "")
  if ht and g and g ~= "" then
    local h = M.find_fx(ht, g)
    if h and r.TrackFX_Delete then r.TrackFX_Delete(ht, h) end
  end
  M._shx[e.id] = nil
  if x and x.hx then sh_diag(string.format("S&H %s : retour au Lua (lent), JSFX NU_SH retire", e.name or e.id)) end
  if not nosave and (e.hx or "") ~= "" then e.hx = ""; sh_save(e) end
end
-- pose (ou retrouve) le JSFX NU_SH et le lien ; false = impossible (reste en Lua)
local function sh_fast_on(e, tr, fx, now)
  local r = rp()
  if fx >= 0x2000000 then return false end                    -- reglage dans un container : lien de parametre non gere ici
  if not (r.TrackFX_AddByName and r.TrackFX_Delete and r.TrackFX_SetParam) then return false end
  local h = (e.hx or "") ~= "" and M.find_fx(tr, e.hx) or nil
  if not h then
    for _, nm in ipairs(M.SH_JS) do
      h = r.TrackFX_AddByName(tr, nm, false, -1)
      if h and h >= 0 then break end
      h = nil
    end
    if not h then
      M._shx[e.id] = { fail = now }
      sh_diag(string.format("S&H %s : NU_SH.jsfx introuvable (Effects/NowUndo/) -> reste en Lua", e.name or e.id))
      return false
    end
    if r.TrackFX_Show then pcall(r.TrackFX_Show, tr, h, 2) end  -- pas de fenetre flottante
    e.hx = r.TrackFX_GetFXGUID(tr, h)
    sh_save(e)
  end
  local mn = 0
  if is_jsfx(tr, fx) then local a = span(tr, fx, e.p); if a then mn = a end end
  cfg(tr, fx, key(e, "lfo.active"), 0)
  cfg(tr, fx, key(e, "acs.active"), 0)
  cfg(tr, fx, key(e, "mod.baseline"), mn)                     -- base 0 (en unites du parametre pour un JSFX) : reglage = sortie du lien
  cfg(tr, fx, key(e, "plink.effect"), h)
  cfg(tr, fx, key(e, "plink.param"), 0)
  cfg(tr, fx, key(e, "plink.scale"), 1)
  cfg(tr, fx, key(e, "plink.offset"), 0)
  cfg(tr, fx, key(e, "plink.active"), 1)
  cfg(tr, fx, key(e, "mod.active"), 1)
  M._shx[e.id] = { hx = e.hx, tg = e.tg, fg = e.fg, p = e.p, base = e.base, name = e.name, sig = "", h = h }
  sh_diag(string.format("S&H %s : JSFX NU_SH (rapide, %s %s) | lien : plink.effect=%s active=%s",
    e.name or e.id, tostring(e.spv), (e.spsync or 0) == 1 and "temps/cycle" or "Hz",
    tostring(select(2, r.TrackFX_GetNamedConfigParm(tr, fx, key(e, "plink.effect")))), tostring(select(2, r.TrackFX_GetNamedConfigParm(tr, fx, key(e, "plink.active"))))))
  return true
end
-- recopie les reglages du registre dans le JSFX (seulement s'ils ont change) ; verifie le lien 2 fois par seconde
local function sh_fast_push(e, tr, fx, check)
  local r = rp()
  local x = M._shx[e.id]
  local h = x.h
  if check or not h or r.TrackFX_GetFXGUID(tr, h) ~= x.hx then
    h = M.find_fx(tr, x.hx)
    if not h then M._shx[e.id] = nil; e.hx = ""; sh_save(e); return end   -- JSFX supprime a la main : il sera repose au tick suivant
    x.h = h
    local _, pe = r.TrackFX_GetNamedConfigParm(tr, fx, key(e, "plink.effect"))
    local _, pa = r.TrackFX_GetNamedConfigParm(tr, fx, key(e, "plink.active"))
    if tonumber(pe) ~= h or pa ~= "1" then cfg(tr, fx, key(e, "plink.effect"), h); cfg(tr, fx, key(e, "plink.active"), 1); cfg(tr, fx, key(e, "mod.active"), 1) end
  end
  local sync = (e.spsync or 0) == 1
  local dir = (e.dir or 0) > 0 and 1 or ((e.dir or 0) < 0 and -1 or 0)
  local sig = string.format("%.6f|%d|%.5f|%.5f|%d|%d", e.spv or 2, sync and 1 or 0, e.base or 0.5, e.depth or 0.4, dir, e.paused == 1 and 0 or 1)
  if sig == x.sig then return end
  x.sig = sig
  r.TrackFX_SetParam(tr, h, 1, sync and 4 or math.max(0.01, math.min(50, e.spv or 2)))
  r.TrackFX_SetParam(tr, h, 2, sync and 1 or 0)
  r.TrackFX_SetParam(tr, h, 3, sync and math.max(0.01, math.min(64, e.spv or 1)) or 1)
  r.TrackFX_SetParam(tr, h, 4, e.base or 0.5)
  r.TrackFX_SetParam(tr, h, 5, e.depth or 0.4)
  r.TrackFX_SetParam(tr, h, 6, dir)
  r.TrackFX_SetParam(tr, h, 7, e.paused == 1 and 0 or 1)
end

-- 5 dec. (2) : DIAGNOSTIC In / Out modules (LFO REAPER sur « In / Out (% de la boucle) » d'un looper) : toutes les 10 s, une ligne dans
-- Dripsody_mod_diag.txt : valeur que REAPER donne au parametre, valeurs vues par le JSFX (gmem 112000+i*60+17/18), nombre de reglages
-- In / Out appliques depuis REAPER (+16, doit monter si la modulation agit), base et interrupteurs de la modulation.
function M.io_diag_tick(now)
  local r = rp()
  if now - (M._iodt or 0) < 10 or not (r.gmem_read and r.TrackFX_GetParam and r.CountTracks) then return end
  M._iodt = now
  local lines = {}
  for t = 0, r.CountTracks(0) - 1 do                      -- tous les loopers, modulation posee par rush, panneau ou a la main
    local tr = r.GetTrack(0, t)
    for fx = 0, r.TrackFX_GetCount(tr) - 1 do
      -- 5 dec. : pas de filtre sur le NOM de l'effet (le looper de l'utilisateur s'affiche « js fx addons/.../aNowUndo_V3.6 ») :
      -- un parametre nomme « ... (% de la boucle) » entre 70 et 90 suffit
      if r.TrackFX_GetNumParams(tr, fx) > 76 then
        for p = 70, math.min(90, r.TrackFX_GetNumParams(tr, fx) - 1) do
          local _, pn = r.TrackFX_GetParamName(tr, fx, p, "")
          if tostring(pn or ""):find("de la boucle", 1, true) then
            local function g(k) local ok, x = r.TrackFX_GetNamedConfigParm(tr, fx, string.format("param.%d.%s", p, k)); return ok and x or "?" end
            if g("mod.active") == "1" then
              lines[#lines + 1] = string.format("IO piste %d %s (param %d) : REAPER donne %.2f | mod.active=%s lfo.active=%s base=%s force=%s vitesse=%s",
                t + 1, pn, p, r.TrackFX_GetParam(tr, fx, p) or -1, g("mod.active"), g("lfo.active"), g("mod.baseline"), g("lfo.strength"), g("lfo.speed"))
            end
          end
        end
      end
    end
  end
  if #lines == 0 then return end
  local js = {}
  for i = 0, 7 do
    js[#js + 1] = string.format("L%d Out %.1f In %.1f n=%d", i + 1, r.gmem_read(112000 + i * 60 + 17), r.gmem_read(112000 + i * 60 + 18), math.floor(r.gmem_read(112000 + i * 60 + 16)))
  end
  lines[#lines + 1] = "IO vu par les JSFX (n = reglages appliques depuis REAPER, doit monter) : " .. table.concat(js, " | ")
  sh_diag(table.concat(lines, "\n" .. os.date("%H:%M:%S") .. " "))
end
-- 5 dec. (3) : In / Out MODULES = poussés par le script. Diag REAPER : TrackFX_GetParam donne bien la valeur modulee (36..85) mais le
-- JSFX ne la recoit jamais dans slider76 / 77 (il voit 66,5 fixe). A chaque cycle du Launchpad, on lit la valeur modulee de « In / Out
-- (% de la boucle) » de chaque looper dont la modulation est active (posee par Dripsody, le panneau ou a la main) et on la pose dans
-- gmem 112000+i*60+19 (Out % + 1) / +20 (In % + 1) ; 0 = pas de modulation (le JSFX ne fait rien). Liste des parametres relue toutes les 2 s.
M._iop = {}
M._iow = {}
function M.io_push_tick(now)
  local r = rp()
  if not (r.gmem_write and r.TrackFX_GetParam and r.CountTracks) then return end
  if now - (M._iopt or -9) > 2 then
    M._iopt = now
    local L = {}
    for t = 0, r.CountTracks(0) - 1 do
      local tr = r.GetTrack(0, t)
      for fx = 0, r.TrackFX_GetCount(tr) - 1 do
        local np = r.TrackFX_GetNumParams(tr, fx)
        if np > 76 then
          local _, idn = r.TrackFX_GetParamName(tr, fx, 44, "")
          if tostring(idn or ""):find("Looper ID", 1, true) then
            local id = math.floor((r.TrackFX_GetParam(tr, fx, 44) or 0) + 0.5)
            if id < 1 or id > 8 then id = 1 end                    -- 0 = Auto : le JSFX prend 1 (instance_id)
            for p = 70, math.min(90, np - 1) do
              local _, pn = r.TrackFX_GetParamName(tr, fx, p, "")
              pn = tostring(pn or "")
              local slot = pn:find("Out (% de la boucle)", 1, true) and 19 or (pn:find("In (% de la boucle)", 1, true) and 20)
                or (pn:find("Beat Repeat (On / Off)", 1, true) and 21) or nil          -- 21 : Beat Repeat on / off (0..1, seuil 0,5 dans le JSFX)
              if slot then
                local ok, a = r.TrackFX_GetNamedConfigParm(tr, fx, "param." .. p .. ".mod.active")
                if ok and a == "1" then L[#L + 1] = { tr = tr, fx = fx, p = p, a = 112000 + (id - 1) * 60 + slot } end
              end
            end
          end
        end
      end
    end
    M._iop = L
  end
  local w = {}
  for _, e in ipairs(M._iop) do
    if r.ValidatePtr2 == nil or r.ValidatePtr2(0, e.tr, "MediaTrack*") then
      local v = r.TrackFX_GetParam(e.tr, e.fx, e.p)
      if v then r.gmem_write(e.a, math.max(0, math.min(100, v)) + 1); w[e.a] = true end   -- BR : 0..1 -> 1..2
    end
  end
  for a in pairs(M._iow) do if not w[a] then r.gmem_write(a, 0) end end   -- modulation retiree : le JSFX reprend la main
  M._iow = w
end
-- SAMPLE & HOLD : toutes les N secondes (ou N temps) une valeur au hasard autour de la base, TENUE jusqu'au pas suivant (escalier).
-- Appele a chaque cycle du Launchpad (sh_tick) ; la liste des S&H est relue 2 fois par seconde.
math.randomseed(os.time())
M._shn = {}
M._shd = {}
function M.sh_tick()
  local r = rp()
  if not (r and r.time_precise and r.TrackFX_SetParamNormalized) then return end
  local now = r.time_precise()
  pcall(M.io_diag_tick, now)
  pcall(M.io_push_tick, now)
  local check = false
  if M._shdirty or now - (M._sht or -9) > 0.5 then
    M._sht, M._shdirty, M._shl, check = now, false, {}, true
    local seen = {}
    for _, e in ipairs(M.load()) do if e.kind == "sh" then M._shl[#M._shl + 1] = e; seen[e.id] = true end end   -- pauses compris (JSFX)
    for id, x in pairs(M._shx) do                              -- S&H disparu du registre sans passer par M.stop : on range son JSFX
      if not seen[id] then M.sh_fast_off({ id = id, tg = x.tg, hx = x.hx, fg = x.fg or "", p = x.p or 0, base = x.base, name = x.name }, true) end
    end
  end
  for _, e in ipairs(M._shl or {}) do
    -- 5 dec. : bascule Lua <-> JSFX NU_SH selon la vitesse (voir M.SH_FAST)
    local fast = false
    if e.base then
      local x = M._shx[e.id]
      local period = sh_period(e, r)
      local want = period < ((x and x.hx) and M.SH_SLOW or M.SH_FAST)
      if want then
        local tr, fx = M.resolve(e)
        if tr then
          if x and x.hx then fast = true
          elseif not (x and x.fail and now - x.fail < 10) and fx < 0x2000000 then fast = sh_fast_on(e, tr, fx, now) end
          if fast then sh_fast_push(e, tr, fx, check) end
        end
      elseif (x and x.hx) or (e.hx or "") ~= "" then M.sh_fast_off(e) end
    end
    if e.base and not fast and e.paused ~= 1 then
      local period = math.max(0.03, sh_period(e, r))
      -- 5 dec. : le pas est du quand (temps ecoule depuis le dernier pas) >= periode ACTUELLE : un changement de vitesse agit tout de suite
      -- (avant : la nouvelle vitesse n'etait lue qu'a la fin du pas en cours, jusqu'a 20 s avec 0,05 Hz) et la cadence ne derive plus
      -- (avant : prochain = maintenant + periode, donc en retard de la moitie du cycle du Launchpad a chaque pas : 8 Hz sonnait ~6 Hz).
      local ls = M._shn[e.id]
      if not ls or now - ls >= period then
        M._shn[e.id] = (ls and now - ls < period * 2) and (ls + period) or now
        local tr, fx = M.resolve(e)
        if tr then
        -- diagnostic de la VITESSE : intervalles reels entre deux pas, ecrits dans Dripsody_mod_diag.txt toutes les 10 s
        local D = M._shd[e.id]
        if not D then D = { t0 = now, n = 0, mn = 1e9, mx = 0, last = nil }; M._shd[e.id] = D end
        if D.last then local dt = now - D.last; D.n = D.n + 1; D.mn = math.min(D.mn, dt); D.mx = math.max(D.mx, dt) end
        D.last = now
        if now - D.t0 >= 10 and D.n > 0 then
          pcall(function()
            local f = io.open((r.GetResourcePath() or "") .. "/Dripsody_mod_diag.txt", "a")
            if f then
              f:write(string.format("%s S&H %s : regle %s %s (pas voulu %.3f s) | mesure : %d pas en %.1f s, intervalle moyen %.3f s (min %.3f, max %.3f)\n",
                os.date("%H:%M:%S"), e.name or e.id, tostring(e.spv), (e.spsync or 0) == 1 and "temps/cycle" or "Hz", period, D.n, now - D.t0,
                (now - D.t0) / D.n, D.mn, D.mx))
              f:close()
            end
          end)
          D.t0, D.n, D.mn, D.mx = now, 0, 1e9, 0
        end
        local amp, d, rnd = e.depth or 0.4, e.dir or 0, math.random()
        local x = d == 0 and (e.base + (rnd * 2 - 1) * amp * 0.5) or (d > 0 and (e.base + rnd * amp) or (e.base - rnd * amp))
        r.TrackFX_SetParamNormalized(tr, fx, e.p, math.max(0, math.min(1, x)))
        end
      end
    end
  end
end

function M.describe(e)
  if e.kind == "sh" then return "S&H " .. ((e.spsync or 0) == 1 and string.format("sync x%.3g", e.spv or 1) or string.format("%.3g Hz", e.spv or 2)) end
  if e.kind == "side" then return "SIDE " .. (e.srcname or "") .. (e.chan and string.format(" > voies %d/%d de la piste du reglage", e.chan + 1, e.chan + 2) or "") end
  local sp = M.get(e, "lfo.temposync") == "1"
  local v = tonumber(M.get(e, "lfo.speed"))
  local shape = M.SHAPES[(tonumber(M.get(e, "lfo.shape")) or 0) + 1] or "?"
  return "LFO " .. shape .. " " .. (v and (sp and ("sync x" .. string.format("%.3g", v)) or string.format("%.3g Hz", v)) or "")
end

return M
