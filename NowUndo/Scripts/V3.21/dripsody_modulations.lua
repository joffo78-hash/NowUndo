-- Dripsody – Panneau des modulations (ReaImGui)
-- Liste les paramètres FX modulés (LFO / Audio Control Signal),
-- un switch pour stopper/relancer chacun, et des sliders :
--   LFO  -> Vitesse + Amplitude
--   Audio -> Seuil + Release
-- Nécessite l'extension ReaImGui (ReaPack).

if not reaper.ImGui_GetBuiltinPath then
  reaper.MB('ReaImGui n\'est pas installé (ReaPack > ReaImGui).', 'Dripsody', 0)
  return
end
local old_path = package.path
package.path = reaper.ImGui_GetBuiltinPath() .. '/?.lua'
local ImGui = require 'imgui' '0.9.3'
package.path = old_path

-- moteur de modulation Dripsody (meme dossier) : sert au SAMPLE & HOLD, qui n'existe pas dans REAPER (sa forme Random fait des rampes)
local MOD
do
  local src = (debug.getinfo(1, 'S').source or ''):gsub('^@', '')
  local ok, m = pcall(dofile, (src:match('^(.*[\\/])') or '') .. 'nowundo_mod.lua')
  if ok and type(m) == 'table' then MOD = m end
end
local SHAPE_NAMES = { 'Sine', 'Square', 'Saw down', 'Saw up', 'Triangle', 'Random (rampe)', 'Sample & Hold' }

local ctx = nil          -- cree a l'ouverture (ReaImGui detruit le contexte quand la fenetre est fermee)
local running = false

local list = {}
local last_scan = -math.huge
local REFRESH = 1.0            -- secondes entre deux scans
local only_selected = false
local dragging = false

---------------------------------------------------------------- helpers
local function get(tr, fx, p, k)
  local ok, v = reaper.TrackFX_GetNamedConfigParm(tr, fx, ('param.%d.%s'):format(p, k))
  return ok and v or nil
end

local function getn(tr, fx, p, k, default)
  return tonumber(get(tr, fx, p, k)) or default
end

local function set(tr, fx, p, k, v)
  reaper.TrackFX_SetNamedConfigParm(tr, fx, ('param.%d.%s'):format(p, k), tostring(v))
end

---------------------------------------------------------------- scan
-- parcourt les effets d'une piste, CONTAINERS COMPRIS (les VST des entrees Dripsody sont dans des containers : un scan au 1er niveau
-- seulement ne les voyait pas, donc leurs modulations n'apparaissaient jamais dans la liste)
local function each_fx(tr, parent, depth, f)
  local cnt
  if parent then cnt = tonumber(select(2, reaper.TrackFX_GetNamedConfigParm(tr, parent, 'container_count'))) or 0
  else cnt = reaper.TrackFX_GetCount(tr) end
  for n = 0, cnt - 1 do
    local fx = n
    if parent then fx = tonumber(select(2, reaper.TrackFX_GetNamedConfigParm(tr, parent, 'container_item.' .. n))) end
    if fx then
      f(fx)
      local ok, c = reaper.TrackFX_GetNamedConfigParm(tr, fx, 'container_count')
      if ok and tonumber(c) and depth < 4 then each_fx(tr, fx, depth + 1, f) end
    end
  end
end

local function scan()
  local out = {}
  local n = only_selected and reaper.CountSelectedTracks(0) or reaper.CountTracks(0)
  for i = 0, n - 1 do
    local tr = only_selected and reaper.GetSelectedTrack(0, i) or reaper.GetTrack(0, i)
    local _, tname = reaper.GetTrackName(tr)
    each_fx(tr, nil, 0, function(fx)
      local _, fxname = reaper.TrackFX_GetFXName(tr, fx)
      fxname = fxname:gsub('^%w+: ', '')
      for p = 0, reaper.TrackFX_GetNumParams(tr, fx) - 1 do
        local lfo = get(tr, fx, p, 'lfo.active') == '1'
        local acs = get(tr, fx, p, 'acs.active') == '1'
        if lfo or acs then
          local _, pname = reaper.TrackFX_GetParamName(tr, fx, p)
          out[#out + 1] = {
            tr = tr, fx = fx, p = p, lfo = lfo, acs = acs,
            fxname = fxname,
            label = ('%s  ›  %s'):format(tname, pname),
          }
        end
      end
    end)
  end
  if MOD then
    for _, e in ipairs(MOD.load()) do
      if e.kind == 'sh' then
        local tr, fx = MOD.resolve(e)
        if tr and (not only_selected or reaper.IsTrackSelected(tr)) then
          local _, tname = reaper.GetTrackName(tr)
          local _, fxname = reaper.TrackFX_GetFXName(tr, fx)
          local _, pname = reaper.TrackFX_GetParamName(tr, fx, e.p)
          out[#out + 1] = { tr = tr, fx = fx, p = e.p, lfo = false, acs = false, sh = e,
            fxname = fxname:gsub('^%w+: ', ''), label = ('%s  ›  %s'):format(tname, pname) }
        end
      end
    end
  end
  list = out
  last_scan = reaper.time_precise()
end

local function remove_mod(m)
  if m.sh then MOD.stop(m.sh.id); scan(); return end
  reaper.Undo_BeginBlock()
  set(m.tr, m.fx, m.p, 'lfo.active', 0)
  set(m.tr, m.fx, m.p, 'acs.active', 0)
  set(m.tr, m.fx, m.p, 'mod.active', 0)
  reaper.Undo_EndBlock('Dripsody: supprimer la modulation', -1)
  scan()
end

local function set_all(state)
  for _, m in ipairs(list) do
    if reaper.ValidatePtr2(0, m.tr, 'MediaTrack*') then
      if m.sh then MOD.set(m.sh, 'mod.active', state and 1 or 0)
      else set(m.tr, m.fx, m.p, 'mod.active', state and 1 or 0) end
    end
  end
end

---------------------------------------------------------------- UI
local function draw_row(i, m)
  local tr, fx, p = m.tr, m.fx, m.p
  ImGui.PushID(ctx, tostring(i))
  ImGui.TableNextRow(ctx)

  -- Switch
  ImGui.TableNextColumn(ctx)
  local on
  if m.sh then on = MOD.get(m.sh, 'mod.active') == '1' else on = get(tr, fx, p, 'mod.active') == '1' end
  local ch, v = ImGui.Checkbox(ctx, '##on', on)
  if ch then
    if m.sh then MOD.set(m.sh, 'mod.active', v and 1 or 0) else set(tr, fx, p, 'mod.active', v and 1 or 0) end
  end

  -- Nom
  ImGui.TableNextColumn(ctx)
  if on then ImGui.Text(ctx, m.label)
  else ImGui.TextDisabled(ctx, m.label .. '  (en pause)') end
  if ImGui.IsItemHovered(ctx) then ImGui.SetTooltip(ctx, m.fxname) end
  local tags = {}
  if m.lfo then tags[#tags + 1] = 'LFO' end
  if m.acs then tags[#tags + 1] = 'Audio' end
  if m.sh then tags[#tags + 1] = 'S&H' end
  ImGui.SameLine(ctx)
  ImGui.TextDisabled(ctx, '[' .. table.concat(tags, '+') .. ']')

  -- Colonne 3 : FORME (LFO : sine / square / saw... / random / SAMPLE & HOLD = un mode de plus dans la liste)
  ImGui.TableSetColumnIndex(ctx, 2)
  if m.lfo or m.sh then
    local cur = m.sh and 6 or math.floor(getn(tr, fx, p, 'lfo.shape', 0))
    ImGui.SetNextItemWidth(ctx, -1)
    if ImGui.BeginCombo(ctx, '##shape', SHAPE_NAMES[cur + 1] or '?') then
      for k = 0, 6 do
        local can = k < 6 or (m.sh ~= nil) or (MOD and MOD.find_entry(tr, fx, p) ~= nil)   -- S&H : seulement sur une modulation posee par Dripsody
        if not can then ImGui.BeginDisabled(ctx) end
        if ImGui.Selectable(ctx, SHAPE_NAMES[k + 1], k == cur) and can and k ~= cur then
          if m.sh then MOD.to_lfo(m.sh, k); scan()
          elseif k == 6 then MOD.to_sh(MOD.find_entry(tr, fx, p)); scan()
          else set(tr, fx, p, 'lfo.shape', k) end
        end
        if not can then ImGui.EndDisabled(ctx) end
      end
      ImGui.EndCombo(ctx)
    end
  end

  -- Colonne 4 : vitesse (LFO) / seuil (audio)
  -- Colonne 5 : amplitude (LFO) / release (audio)
  ImGui.TableSetColumnIndex(ctx, 3)

  if m.sh then
    local e = m.sh
    local sync = (e.spsync or 0) == 1
    local speed = e.spv or 2
    local hi = math.max(sync and 16 or 20, speed * 1.5)
    ImGui.SetNextItemWidth(ctx, -1)
    local c, nv = ImGui.SliderDouble(ctx, '##shspeed', speed, 0.01, hi,
      sync and 'Vitesse %.3f beats' or 'Vitesse %.2f Hz', ImGui.SliderFlags_Logarithmic)
    if c then MOD.apply_speed(e, { sync = sync, v = nv }) end
  end
  if m.lfo then
    local sync = get(tr, fx, p, 'lfo.temposync') == '1'
    local speed = getn(tr, fx, p, 'lfo.speed', 1)
    local hi = math.max(sync and 16 or 20, speed * 1.5)
    ImGui.SetNextItemWidth(ctx, -1)
    local c, nv = ImGui.SliderDouble(ctx, '##speed', speed, 0.01, hi,
      sync and 'Vitesse %.3f beats' or 'Vitesse %.2f Hz', ImGui.SliderFlags_Logarithmic)
    if c then set(tr, fx, p, 'lfo.speed', nv) end
  end
  if m.acs then
    local dblo = getn(tr, fx, p, 'acs.dblo', -60)
    local dbhi = getn(tr, fx, p, 'acs.dbhi', 0)
    ImGui.SetNextItemWidth(ctx, -1)
    local c, nv = ImGui.SliderDouble(ctx, '##thr', dblo, -60, 0, 'Seuil %.1f dB')
    if c then
      nv = math.min(nv, dbhi - 0.5)
      set(tr, fx, p, 'acs.dblo', nv)
    end
  end

  ImGui.TableSetColumnIndex(ctx, 4)
  if m.sh then
    local amp = (m.sh.depth or 0.4) * 100
    ImGui.SetNextItemWidth(ctx, -1)
    local c, nv = ImGui.SliderDouble(ctx, '##shamp', amp, 0, 100, 'Amplitude %.0f%%')
    if c then MOD.set(m.sh, 'lfo.strength', nv / 100) end
  end
  if m.lfo then
    local amp = getn(tr, fx, p, 'lfo.strength', 0.5) * 100
    ImGui.SetNextItemWidth(ctx, -1)
    local c, nv = ImGui.SliderDouble(ctx, '##amp', amp, 0, 100, 'Amplitude %.0f%%')
    if c then set(tr, fx, p, 'lfo.strength', nv / 100) end
  end
  if m.acs then
    local rel = getn(tr, fx, p, 'acs.release', 100)
    ImGui.SetNextItemWidth(ctx, -1)
    local c, nv = ImGui.SliderDouble(ctx, '##rel', rel, 1, math.max(2000, rel),
      'Release %.0f ms', ImGui.SliderFlags_Logarithmic)
    if c then set(tr, fx, p, 'acs.release', nv) end
  end

  -- Colonne 5 : supprimer
  ImGui.TableSetColumnIndex(ctx, 5)
  if ImGui.Button(ctx, 'Suppr.') then remove_mod(m) end
  if ImGui.IsItemHovered(ctx) then
    ImGui.SetTooltip(ctx, 'Supprime la modulation de ce paramètre (Ctrl+Z pour annuler)')
  end

  ImGui.PopID(ctx)
end

local close_req = false
local function loop()
  if close_req then close_req = false; ctx = nil; running = false; return end   -- 9 dec. : fermeture demandee (pad « mp » eteint)
  if not ctx then ctx = ImGui.CreateContext('Dripsody – Modulations') end
  if not dragging and reaper.time_precise() - last_scan > REFRESH then
    local ok, err = pcall(scan)
    if not ok then last_scan = reaper.time_precise(); reaper.ShowConsoleMsg('Dripsody modulations : ' .. tostring(err) .. '\n') end
  end

  ImGui.SetNextWindowSize(ctx, 980, 320, ImGui.Cond_FirstUseEver)
  local visible, open = ImGui.Begin(ctx, 'Dripsody – Modulations', true)
  if visible then
    if ImGui.Button(ctx, 'Tout stopper') then set_all(false) end
    ImGui.SameLine(ctx)
    if ImGui.Button(ctx, 'Tout relancer') then set_all(true) end
    ImGui.SameLine(ctx)
    if ImGui.Button(ctx, 'Rafraîchir') then scan() end
    ImGui.SameLine(ctx)
    local c, v = ImGui.Checkbox(ctx, 'Pistes sélectionnées seulement', only_selected)
    if c then only_selected = v; scan() end
    ImGui.SameLine(ctx)
    ImGui.TextDisabled(ctx, ('%d modulation(s)'):format(#list))

    ImGui.Separator(ctx)

    local flags = ImGui.TableFlags_RowBg | ImGui.TableFlags_BordersInnerH
                | ImGui.TableFlags_ScrollY | ImGui.TableFlags_Resizable
    if ImGui.BeginTable(ctx, 'mods', 6, flags) then
      ImGui.TableSetupScrollFreeze(ctx, 0, 1)
      ImGui.TableSetupColumn(ctx, 'On', ImGui.TableColumnFlags_WidthFixed, 36)
      ImGui.TableSetupColumn(ctx, 'Paramètre', ImGui.TableColumnFlags_WidthStretch, 3)
      ImGui.TableSetupColumn(ctx, 'Forme', ImGui.TableColumnFlags_WidthStretch, 2)
      ImGui.TableSetupColumn(ctx, 'Vitesse / Seuil', ImGui.TableColumnFlags_WidthStretch, 2)
      ImGui.TableSetupColumn(ctx, 'Amplitude / Release', ImGui.TableColumnFlags_WidthStretch, 2)
      ImGui.TableSetupColumn(ctx, '', ImGui.TableColumnFlags_WidthFixed, 60)
      ImGui.TableHeadersRow(ctx)
      for i, m in ipairs(list) do
        if reaper.ValidatePtr2(0, m.tr, 'MediaTrack*') then draw_row(i, m) end
      end
      ImGui.EndTable(ctx)
    end
    dragging = ImGui.IsAnyItemActive(ctx)
    ImGui.End(ctx)
  end

  if open then reaper.defer(loop)
  else ctx = nil; running = false end
end

-- Ouvre la fenetre (sans doublon si elle est deja ouverte). Utilise par la commande « mp » de NowUndo_Scenario.
local M = {}
function M.open()
  if running then return end
  running = true
  last_scan = -math.huge
  reaper.defer(loop)
end

function M.close() if running then close_req = true end end
function M.is_open() return running and not close_req end

-- Lance seul : le script ouvre la fenetre. Charge par NowUndo_Scenario (dofile) : il renvoie M et attend « mp ».
if not DRIPSODY_MP_MODULE then M.open() end
return M
