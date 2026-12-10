--[[ NowUndo_RestoreSettings.lua : remet TOUS les reglages Dripsody (MIDI Learn, pads perso, Dashboard, modulations, rushes...)
  tels qu'ils etaient au dernier enregistrement du projet (fichier <projet>.rpp.nowundo.txt a cote du projet,
  sinon copie dans Data/NowUndo_Persist/snapshots/). Ferme les autres scripts Dripsody avant, relance-les apres. ]]
local R = reaper
local function dec(s) return (s:gsub("~(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function readf(p) local f = io.open(p, "rb"); if not f then return nil end local t = f:read("*a"); f:close(); return t end
local _, pf = R.EnumProjects(-1)
pf = pf or ""
local path, data = nil, nil
if pf ~= "" then path = pf .. ".nowundo.txt"; data = readf(path) end
if not data then
  local stem = (pf ~= "" and pf:match("([^/\\]+)$") or "sans_projet"):gsub("[^%w%-_%.]", "_")
  path = R.GetResourcePath() .. "/Data/NowUndo_Persist/snapshots/" .. stem .. ".txt"; data = readf(path)
end
if not data or not data:match("^NOWUNDO%-SETTINGS") then
  R.ShowMessageBox("Aucune sauvegarde de reglages trouvee pour ce projet.\n(Elle est creee a chaque Enregistrement du projet.)", "Dripsody", 0)
  return
end
local n = 0
for line in data:gmatch("[^\n]+") do
  local s, k, v = line:match("^S\t(.-)\t(.-)\t(.*)$")
  if s then n = n + 1 end
end
if R.ShowMessageBox(n .. " reglages trouves dans :\n" .. path .. "\n\nLes remettre (ils remplacent les reglages actuels) ?\nFerme d'abord les scripts Dripsody ; relance-les apres.", "Dripsody - restauration", 4) ~= 6 then return end
for line in data:gmatch("[^\n]+") do
  local s, k, v = line:match("^S\t(.-)\t(.-)\t(.*)$")
  if s then
    s, k, v = dec(s), dec(k), dec(v)
    R.SetExtState(s, k, v, true)
    local f = io.open(R.GetResourcePath() .. "/Data/NowUndo_Persist/ext__" .. s:gsub("[^%w%-_%.]", function(c) return string.format("~%02X", c:byte()) end) .. "__" .. k:gsub("[^%w%-_%.]", function(c) return string.format("~%02X", c:byte()) end) .. ".txt", "wb")
    if f then f:write(v); f:close() end
  end
end
R.ShowMessageBox("Termine : " .. n .. " reglages remis. Relance les scripts Dripsody.", "Dripsody", 0)
