-- Dripsody : CHOISIR par son nom le parametre vise par les rushes mlfo / mside (utile pour les VST, dont REAPER ne note pas le
-- « dernier parametre touche » quand on bouge le reglage dans l'interface du plugin).  3 dec. 2026.
-- Action REAPER > Load ReaScript. Il travaille sur la PISTE SELECTIONNEE (c'est toi qui la choisis, uniquement pour ce menu) :
--   1. menu des effets de la piste  ->  2. (filtre sur le nom, vide = tout)  ->  3. menu des parametres.
-- Le choix est retenu par le Launchpad (ExtState nowundo_vl/mod_target) : le prochain mlfo / mside vise ce parametre.
local r = reaper
local tr = r.GetSelectedTrack(0, 0)
if not tr then r.ShowMessageBox("Selectionne d'abord la piste de l'effet (uniquement pour ce menu).", "Dripsody - cible de modulation", 0); return end
local _, tname = r.GetTrackName(tr)

local function menu(items, title)                       -- items : liste de textes -> index choisi (0 = annule)
  local m = "#" .. title
  for i, t in ipairs(items) do m = m .. "|" .. t:gsub("[|#>!<]", " ") end
  gfx.init("", 0, 0, 0, 0, 0)
  local x, y = r.GetMousePosition()
  gfx.x, gfx.y = x, y
  local c = gfx.showmenu(m)
  gfx.quit()
  return c > 1 and (c - 1) or 0
end

-- 1. effet (les effets dans des containers : parcourus aussi)
local fxs = {}
local function scan(parent_fx, depth)
  local cnt = parent_fx and select(2, r.TrackFX_GetNamedConfigParm(tr, parent_fx, "container_count")) or r.TrackFX_GetCount(tr)
  cnt = tonumber(cnt) or 0
  for n = 0, cnt - 1 do
    local idx
    if parent_fx then idx = tonumber(select(2, r.TrackFX_GetNamedConfigParm(tr, parent_fx, "container_item." .. n))) else idx = n end
    if idx then
      local _, nm = r.TrackFX_GetFXName(tr, idx, "")
      fxs[#fxs + 1] = { idx = idx, label = string.rep("   ", depth) .. tostring(nm) }
      local ok, c = r.TrackFX_GetNamedConfigParm(tr, idx, "container_count")
      if ok and tonumber(c) then scan(idx, depth + 1) end
    end
  end
end
scan(nil, 0)
if #fxs == 0 then r.ShowMessageBox("Cette piste n'a aucun effet.", "Dripsody - cible de modulation", 0); return end
local labels = {}
for i, f in ipairs(fxs) do labels[i] = f.label end
local ci = menu(labels, "Effet de la piste " .. tostring(tname))
if ci == 0 then return end
local fx = fxs[ci].idx

-- 2. filtre
local ok, filt = r.GetUserInputs("Parametre : filtre", 1, "Debut / morceau du nom (vide = tous)", "")
if not ok then return end
filt = (filt or ""):lower()
local list = {}
for p = 0, r.TrackFX_GetNumParams(tr, fx) - 1 do
  local _, pn = r.TrackFX_GetParamName(tr, fx, p, "")
  if filt == "" or tostring(pn):lower():find(filt, 1, true) then list[#list + 1] = { p = p, label = string.format("%d  %s", p, tostring(pn)) } end
end
if #list == 0 then r.ShowMessageBox("Aucun parametre ne contient '" .. filt .. "'.", "Dripsody - cible de modulation", 0); return end

-- 3. parametre (par pages de 30)
local page, PER = 0, 30
local chosen
while true do
  local items = {}
  for i = page * PER + 1, math.min(#list, (page + 1) * PER) do items[#items + 1] = list[i].label end
  local more = (page + 1) * PER < #list
  if more then items[#items + 1] = ">>> suite (" .. #list - (page + 1) * PER .. " autres)" end
  local c = menu(items, "Parametre (" .. #list .. ")")
  if c == 0 then return end
  if more and c == #items then page = page + 1 else chosen = list[page * PER + c]; break end
end

local _, fname = r.TrackFX_GetFXName(tr, fx, "")
r.SetExtState("nowundo_vl", "mod_target", string.format("%s|%s|%d|%.3f", r.GetTrackGUID(tr), r.TrackFX_GetFXGUID(tr, fx), chosen.p, r.time_precise() + 1e-3), false)
r.ShowMessageBox("Cible de modulation :\n\n   " .. tostring(tname) .. " | " .. tostring(fname) .. "\n   " .. chosen.label .. "\n\nLe prochain mlfo / mside vise ce parametre\n(la barre d'etat du Launchpad l'affiche).", "Dripsody - cible de modulation", 0)
