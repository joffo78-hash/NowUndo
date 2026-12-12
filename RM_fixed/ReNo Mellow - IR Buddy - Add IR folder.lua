-- @noindex
-- ReNo Mellow - IR Buddy : ajoute un dossier personnel (IR .wav, modèles NAM d'ampli ou de matériel) à REAPER/Data
-- Lien : jonction sous Windows (sinon lien symbolique, sinon COPIE), lien symbolique sous macOS / Linux.
-- Le dossier d'origine n'est ni copié ni modifié, sauf si le lien est impossible (dossier cloud / réseau) et que tu acceptes la copie.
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

-- 3. création du lien ; si impossible (dossier cloud / réseau) : lien symbolique, puis copie sur demande
local tried, copied = {}, false
local function attempt(cmd)
  tried[#tried + 1] = cmd
  local out = r.ExecProcess(cmd, 10000) or ""
  tried[#tried] = cmd .. "\n" .. out
  return dir_exists(link)
end
local linked
if WIN then
  linked = attempt('cmd.exe /C mklink /J "' .. link .. '" "' .. folder .. '"')
    or attempt('cmd.exe /C mklink /D "' .. link .. '" "' .. folder .. '"')
else
  linked = attempt('/bin/ln -s "' .. folder .. '" "' .. link .. '"')
end
if not linked then
  local ans = r.MB("A link to this folder is not possible" ..
    (WIN and " (Windows junctions do not work with cloud virtual drives such as Google Drive, OneDrive on-demand files, or network drives)" or "") ..
    ".\n\nCopy the " .. K[2] .. " files into REAPER/Data/" .. K[1] .. "/" .. name .. " instead?\n(The copy is not updated when the original changes: run this action again to refresh it.)", TITLE, 4)
  if ans == 6 then
    r.RecursiveCreateDirectory(link, 0)
    local cmd
    if WIN then cmd = 'cmd.exe /C robocopy "' .. folder .. '" "' .. link .. '" ' .. K[2] .. ' /E /R:1 /W:1'
    else cmd = '/bin/cp -R "' .. folder .. '/." "' .. link .. '/"' end
    tried[#tried + 1] = cmd .. "\n" .. (r.ExecProcess(cmd, 600000) or "")
    copied = r.EnumerateFiles(link, 0) ~= nil or r.EnumerateSubdirectories(link, 0) ~= nil
    linked = copied
  end
end

if linked then
  local sdir = script_path:match("^(.*[\\/])") or ""
  local okx, IX = pcall(dofile, sdir .. "IRBuddy_index.lua")
  if okx and IX then IX.rescan() end
  msg("Done: \"" .. name .. "\" " .. (copied and "was copied from\n" or "now points to\n") .. folder ..
      "\n\nIn " .. K[3] .. ", click the IR / model name to browse them." ..
      (copied and "" or "\n\nTo remove it later, delete the \"" .. name .. "\" shortcut in REAPER/Data/" .. K[1] .. ": only the link is removed, your files stay where they are.") ..
      "\n\nTip: a file that is not found is also searched by name in the index, and you can drop a folder on the plug-in window to add a search folder.")
else
  msg("The link could not be created.\n\n" .. table.concat(tried, "\n\n") ..
      (WIN and "\n\nNote: with Google Drive, use \"Available offline\" folders or a Dropbox / OneDrive local folder, or accept the copy." or ""))
end
