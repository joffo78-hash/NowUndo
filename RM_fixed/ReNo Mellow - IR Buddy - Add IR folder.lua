-- @noindex
-- ReNo Mellow - IR Buddy : ajoute un dossier personnel (IR .wav, modèles NAM d'ampli ou de matériel) à REAPER/Data
-- Lien : jonction sous Windows (sinon lien symbolique), lien symbolique sous macOS / Linux.
-- Si le lien est impossible (dossier cloud / réseau), le dossier est enregistré dans RMIRIndex/folders.txt et scanné tel quel.
-- Le dossier d'origine n'est jamais copié ni modifié.
local r = reaper
local TITLE = "IR Buddy - Add IR folder"
local EXT = "ReNo_IRBuddy"

local _, script_path, sec_id, cmd_id = r.get_action_context()
if cmd_id and cmd_id > 0 then
  r.SetToggleCommandState(sec_id, cmd_id, 0)
  r.RefreshToolbar2(sec_id, cmd_id)
end

local SEP = package.config:sub(1, 1)
local WIN = r.GetOS():match("Win") ~= nil
local data = r.GetResourcePath() .. SEP .. "Data"

local function msg(s) r.MB(s, TITLE, 0) end
local function strip_sep(p) return (p:gsub("[\\/]+$", "")) end
local function dir_exists(p)
  if r.EnumerateFiles(p, 0) or r.EnumerateSubdirectories(p, 0) then return true end
  local ok, _, code = os.rename(p, p)
  return ok or code == 13
end

-- 0. type de dossier : IR (RM IR), AMP (RM Amp, .nam), HARDWARE (RM Hardware, .nam)
local KINDS = { IR = { "RM IR", "*.wav", "RM1982Verb / RMampsim" }, AMP = { "RM Amp", "*.nam", "RMampsim" }, HARDWARE = { "RM Hardware", "*.nam", "RMHardsim" } }
local last_kind = r.GetExtState(EXT, "lastkind"); if not KINDS[last_kind] then last_kind = "IR" end
local okk, kin = r.GetUserInputs(TITLE, 1, "Folder contains: IR (.wav) / AMP (.nam) / HARDWARE (.nam),extrawidth=160", last_kind)
if not okk then return end
kin = kin:upper():gsub("%s", "")
local K = KINDS[kin] or (kin:sub(1, 1) == "A" and KINDS.AMP) or (kin:sub(1, 1) == "H" and KINDS.HARDWARE) or KINDS.IR
for k, v in pairs(KINDS) do if v == K then kin = k end end
r.SetExtState(EXT, "lastkind", kin, true)
local rm_dir = data .. SEP .. K[1]
r.RecursiveCreateDirectory(rm_dir, 0)

-- 1. choix du dossier (n'importe où : disque local, dossier synchronisé Dropbox / Drive / OneDrive, réseau)
local last = r.GetExtState(EXT, "lastfolder")
local folder
if r.JS_Dialog_BrowseForFolder then
  local rv, path = r.JS_Dialog_BrowseForFolder("Choose your folder (" .. kin .. ")", last ~= "" and last or "")
  if rv ~= 1 or not path or path == "" then return end
  folder = path
else
  local ext = K[2]:sub(3)
  local ok, file = r.GetUserFileNameForRead(last ~= "" and (last .. SEP) or "", "Pick any ." .. ext .. " file INSIDE your folder", ext)
  if not ok or not file or file == "" then return end
  folder = file:match("^(.*)[\\/][^\\/]*$")
end
if not folder or folder == "" then return end
folder = strip_sep(folder)
r.SetExtState(EXT, "lastfolder", folder, true)

-- refus : le dossier cible lui-même ou un de ses sous-dossiers
local lf = folder:lower():gsub("\\", "/")
local lr = rm_dir:lower():gsub("\\", "/")
if lf == lr or lf:sub(1, #lr + 1) == lr .. "/" then
  msg("This folder is already inside REAPER/Data/" .. K[1] .. ": it is listed already.")
  return
end

-- 2. nom affiché dans les navigateurs
local base = folder:match("([^\\/]+)$") or "My files"
local ok, name = r.GetUserInputs(TITLE, 1, "Name in the browser list:,extrawidth=160", base)
if not ok then return end
name = name:gsub('[\\/:%*%?"<>|]', "_"):gsub("^%s+", ""):gsub("%s+$", "")
if name == "" then return end
local link = rm_dir .. SEP .. name
if dir_exists(link) then
  msg("\"" .. name .. "\" already exists in REAPER/Data/" .. K[1] .. ".\nChoose another name, or delete the old link first (use the Open folder actions).")
  return
end

-- 3. lien (jonction / lien symbolique) ; si impossible (dossier cloud / reseau) : le dossier est ENREGISTRE et scanne tel quel
local sdir = script_path:match("^(.*[\\/])") or ""
local okx, IX = pcall(dofile, sdir .. "IRBuddy_index.lua")
local tried = {}
local function attempt(cmd)
  local out = r.ExecProcess(cmd, 10000) or ""
  tried[#tried + 1] = cmd .. "\n" .. out
  return dir_exists(link)
end
local linked
if WIN then
  linked = attempt('cmd.exe /C mklink /J "' .. link .. '" "' .. folder .. '"')
    or attempt('cmd.exe /C mklink /D "' .. link .. '" "' .. folder .. '"')
else
  linked = attempt('/bin/ln -s "' .. folder .. '" "' .. link .. '"')
end

local registered = false
if not linked and okx and IX and IX.add_extra then
  local k = (kin == "AMP") and "AMP" or (kin == "HARDWARE") and "HW" or "IR"
  registered = IX.add_extra(k, name, folder)
end

if linked or registered then
  if okx and IX then IX.rescan() end
  msg("Done: \"" .. name .. "\" " .. (linked and "now points to\n" or "is registered (no link needed, nothing copied):\n") .. folder ..
      "\n\nIn " .. K[3] .. ", click the IR / model name to browse them (\"@" .. name .. "\" folder for a registered one)." ..
      (linked and ("\n\nTo remove it later, delete the \"" .. name .. "\" shortcut in REAPER/Data/" .. K[1] .. ": only the link is removed, your files stay where they are.")
               or "\n\nThe folder is rescanned each time you run \"IR Buddy - Rescan RM IR\". To remove it, delete its line in REAPER/Data/RMIRIndex/folders.txt, then rescan.") ..
      "\n\nTip: a file that is not found is also searched by name in the index, and you can drop a folder on the plug-in window to add a search folder.")
else
  msg("The folder could not be added.\n\n" .. table.concat(tried, "\n\n") ..
      (okx and "" or "\n\nIRBuddy_index.lua could not be loaded: reinstall IR Buddy."))
end
