--[[
  nowundo_persist.lua  -  BLINDAGE des reglages (10 dec.)
  REAPER n'ecrit les ExtState « persistants » (reaper-extstate.ini) qu'a la FERMETURE normale, et les donnees de PROJET qu'a
  l'enregistrement du projet : un plantage / une fermeture brutale / un projet pas sauve = tout ce qui a ete fait dans la
  journee (MIDI Learn, pads perso, options de pads, disposition du Dashboard, modulations...) etait perdu.

  Ce module, charge en tete de chaque script (dofile), double TOUT ce qui est ecrit en persistant :
    - SetExtState(section, cle, valeur, true)  -> copie immediate dans  <REAPER>/Data/NowUndo_Persist/ext__<section>__<cle>.txt
    - SetProjExtState(proj, section, cle, v)   -> copie immediate dans  <REAPER>/Data/NowUndo_Persist/proj__<projet>__<section>__<cle>.txt
  et RESTAURE au demarrage :
    - ExtState : au 1er script lance apres le demarrage de REAPER, le fichier (plus recent) l'emporte sur le .ini ; ensuite seules
      les valeurs vides sont restaurees ;
    - donnees de projet : lues dans le fichier si le projet n'en a pas (projet pas sauve apres un plantage).
  Chaque ecriture garde la version precedente (.prev). Tout est protege par pcall : en cas de souci, rien ne change pour le script.
]]
local R = reaper
if not R or R.__nu_persist then return end
R.__nu_persist = true

local okp = pcall(function()
  local base = ((R.GetResourcePath and R.GetResourcePath()) or "") .. "/Data/NowUndo_Persist"
  local rawSet, rawGet, rawDel = R.SetExtState, R.GetExtState, R.DeleteExtState
  local rawPSet, rawPGet = R.SetProjExtState, R.GetProjExtState
  local made = false
  local function ensure() if not made then made = true; pcall(R.RecursiveCreateDirectory, base, 0) end end
  local function enc(s) return (tostring(s):gsub("[^%w%-_%.]", function(c) return string.format("~%02X", c:byte()) end)) end
  local function dec(s) return (s:gsub("~(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
  local function readf(p) local f = io.open(p, "rb"); if not f then return nil end local t = f:read("*a"); f:close(); return t end
  local function writef(p, v)
    ensure()
    local old = readf(p)
    if old and old ~= "" then local b = io.open(p .. ".prev", "wb"); if b then b:write(old); b:close() end end
    local f = io.open(p, "wb")
    if f then f:write(v); f:close(); return true end
    return false
  end
  local function delf(p) os.remove(p) end
  local last = {}                                   -- derniere valeur ecrite par fichier (rien a refaire si identique)
  local known = {}                                  -- cles ExtState qui ont un fichier : meme une ecriture « non persistante » les met a jour

  local function ext_path(sec, key) return base .. "/ext__" .. enc(sec) .. "__" .. enc(key) .. ".txt" end
  local function mirror_ext(sec, key, val)
    local p = ext_path(sec, key)
    val = tostring(val or "")
    if last[p] == val then return end
    last[p] = val
    if val == "" then delf(p); known[sec .. "\t" .. key] = nil else writef(p, val); known[sec .. "\t" .. key] = true end
  end

  -- ── restauration des ExtState ──
  pcall(function()
    local first = (rawGet("NowUndo_Persist", "session") == "")
    rawSet("NowUndo_Persist", "session", "1", false)
    local i = 0
    while i < 3000 do
      local fn = R.EnumerateFiles(base, i)
      if type(fn) ~= "string" then break end
      i = i + 1
      local s, k = fn:match("^ext__(.-)__(.-)%.txt$")
      if s then
        s, k = dec(s), dec(k)
        local v = readf(base .. "/" .. fn)
        if v and v ~= "" then
          known[s .. "\t" .. k] = true
          last[base .. "/" .. fn] = v
          local cur = rawGet(s, k)
          if cur == "" or (first and cur ~= v) then rawSet(s, k, v, true) end
        end
      end
    end
  end)

  R.SetExtState = function(sec, key, val, persist)
    rawSet(sec, key, val, persist)
    if persist or known[tostring(sec) .. "\t" .. tostring(key)] then pcall(mirror_ext, sec, key, val) end
  end
  if rawDel then
    R.DeleteExtState = function(sec, key, persist)
      rawDel(sec, key, persist)
      pcall(function() local p = ext_path(sec, key); last[p] = ""; known[sec .. "\t" .. key] = nil; delf(p) end)
    end
  end

  -- ── donnees de projet ──
  local function proj_name(proj)
    local ok, p, fn = pcall(R.EnumProjects, -1)
    if proj ~= nil and proj ~= 0 then
      ok, p, fn = pcall(R.EnumProjects, proj)
      if not ok then return "" end
    end
    return (ok and type(fn) == "string") and fn or ""
  end
  local function proj_path(proj, sec, key)
    local nm = proj_name(proj)
    if nm == "" then return nil end
    return base .. "/proj__" .. enc(nm) .. "__" .. enc(sec) .. "__" .. enc(key) .. ".txt"
  end
  if rawPSet then
    R.SetProjExtState = function(proj, sec, key, val)
      local r = rawPSet(proj, sec, key, val)
      pcall(function()
        local p = proj_path(proj, sec, key)
        if not p then return end
        val = tostring(val or "")
        if last[p] == val then return end
        last[p] = val
        if val == "" then delf(p) else writef(p, val) end
      end)
      return r
    end
  end
  if rawPGet then
    local miss = {}
    R.GetProjExtState = function(proj, sec, key)
      local ok, v = rawPGet(proj, sec, key)
      if v and v ~= "" then return ok, v end
      local okr, ret, val = pcall(function()
        local p = proj_path(proj, sec, key)
        if not p then return nil end
        local t = os.clock()
        if miss[p] and t - miss[p] < 5 then return nil end
        local d = readf(p)
        if not d or d == "" then miss[p] = t; return nil end
        pcall(rawPSet, proj, sec, key, d)               -- le projet le reprend (sera enregistre avec lui)
        last[p] = d
        return 1, d
      end)
      if okr and ret then return ret, val end
      return ok, v
    end
  end

  -- ── SAUVEGARDE DU PROJET = TOUT est mis de cote (10 dec.) ──
  -- Quand le projet est enregistre (il passe de « modifie » a « enregistre »), un fichier unique
  -- <projet>.rpp.nowundo.txt est ecrit A COTE du projet avec TOUS les reglages Dripsody (MIDI Learn, pads perso, Dashboard,
  -- modulations, rushes...), + une copie dans Data/NowUndo_Persist/snapshots/. Restauration : script NowUndo_RestoreSettings.lua.
  -- Un seul script a la fois s'en occupe (battement nowundo_vl... « NowUndo_Persist/saver_hb »).
  if R.defer and R.IsProjectDirty and R.time_precise then
    local me = tostring(R.time_precise()) .. tostring(math.random(1e6))
    local was_dirty, last_name, nextchk = nil, nil, 0
    local function bundle()
      local out, i = {}, 0
      while i < 3000 do
        local fn = R.EnumerateFiles(base, i)
        if type(fn) ~= "string" then break end
        i = i + 1
        local s, k = fn:match("^ext__(.-)__(.-)%.txt$")
        if s then
          local v = readf(base .. "/" .. fn)
          if v and v ~= "" then out[#out + 1] = "S\t" .. s .. "\t" .. k .. "\t" .. enc(v) end
        end
      end
      return "NOWUNDO-SETTINGS 1\n" .. table.concat(out, "\n") .. "\n"
    end
    local function do_save(name)
      local data = bundle()
      pcall(R.RecursiveCreateDirectory, base .. "/snapshots", 0)
      local stem = (name ~= "" and name:match("([^/\\]+)$") or "sans_projet"):gsub("[^%w%-_%.]", "_")
      writef(base .. "/snapshots/" .. stem .. ".txt", data)
      if name ~= "" then writef(name .. ".nowundo.txt", data) end
      rawSet("NowUndo_Persist", "last_bundle", os.date("%Y-%m-%d %H:%M:%S") .. "  " .. name, false)
    end
    R.NowUndo_SaveBundle = function() pcall(do_save, proj_name(nil)) end
    local function loop()
      local t = R.time_precise()
      if t >= nextchk then
        nextchk = t + 0.5
        pcall(function()
          local hb = tonumber(rawGet("NowUndo_Persist", "saver_hb")) or 0
          local owner = rawGet("NowUndo_Persist", "saver_id")
          if owner == me or owner == "" or R.time_precise() - hb > 3 or hb > R.time_precise() + 5 then
            rawSet("NowUndo_Persist", "saver_id", me, false)
            rawSet("NowUndo_Persist", "saver_hb", tostring(R.time_precise()), false)
            local d = R.IsProjectDirty(0)
            local nm = proj_name(nil)
            if was_dirty == 1 and d == 0 and nm == last_name then do_save(nm) end
            was_dirty, last_name = d, nm
          end
        end)
      end
      R.defer(loop)
    end
    R.defer(loop)
  end
end)
if not okp then R.__nu_persist = nil end
