-- @noindex
-- ReNo Mellow - IR Buddy : index des IR (RM1982Verb, RMampsim) et des modèles NAM (RMampsim)
-- Parcourt REAPER/Data/RM IR (sous-dossiers et liens compris, + dossiers supplementaires de RMIRIndex/folders.txt) et écrit REAPER/Data/RMIRIndex/index.txt ;
-- parcourt REAPER/Data/RM Amp et REAPER/Data/RM Hardware (*.nam), convertit chaque modèle A2 en REAPER/Data/RMIRIndex/NAM/*.wav (IRBuddy_nam.lua)
-- et écrit REAPER/Data/RMIRIndex/amps.txt (même format, en-tête RMAMPINDEX 2, chemin absolu = fichier converti) :
--   RMIRINDEX 1
--   D<tab>nom du dossier            (un par dossier contenant des .wav, dans l'ordre ; "(root)" = RM IR lui-même)
--   F<tab>n° du dossier<tab>nom affiché<tab>chemin relatif à RM IR<tab>chemin absolu
local r = reaper
local M = {}
local SEP = package.config:sub(1, 1)

local function lower_sort(a, b) return a:lower() < b:lower() end

local function rescan_dir(sub, ext, header, outname, xform, extras)
  local res = r.GetResourcePath()
  local root = res .. SEP .. "Data" .. SEP .. sub
  r.RecursiveCreateDirectory(root, 0)
  local folders = {}            -- { rel = "A/B", files = { {name, rel, abs} } }
  local seen = 0

  local function scan(dir, rel, depth)
    if depth > 8 then return end
    local files = {}
    local i = 0
    while true do
      local f = r.EnumerateFiles(dir, i)
      if not f then break end
      if f:lower():sub(-#ext) == ext then files[#files + 1] = f end
      i = i + 1
    end
    table.sort(files, lower_sort)
    if #files > 0 then
      local fo = { rel = rel, files = {} }
      for _, f in ipairs(files) do
        local frel = (rel == "") and f or (rel .. "/" .. f)
        local abs = dir .. SEP .. f
        if xform then abs = xform(abs, frel) end
        if abs then
          fo.files[#fo.files + 1] = { name = f:sub(1, #f - #ext), rel = frel, abs = abs }
          seen = seen + 1
        end
      end
      if #fo.files > 0 then folders[#folders + 1] = fo end
    end
    local subs = {}
    i = 0
    while true do
      local d = r.EnumerateSubdirectories(dir, i)
      if not d then break end
      if d:sub(1, 1) ~= "." then subs[#subs + 1] = d end
      i = i + 1
    end
    table.sort(subs, lower_sort)
    for _, d in ipairs(subs) do
      scan(dir .. SEP .. d, (rel == "") and d or (rel .. "/" .. d), depth + 1)
    end
  end

  r.EnumerateFiles(root, -1)            -- vide le cache d'énumération de REAPER
  r.EnumerateSubdirectories(root, -1)
  scan(root, "", 0)
  -- dossiers supplementaires (n'importe ou : disque, dossier cloud, reseau) enregistres par "Add IR folder"
  for _, e in ipairs(extras or {}) do
    r.EnumerateFiles(e.path, -1)
    r.EnumerateSubdirectories(e.path, -1)
    scan(e.path, e.label, 0)
  end

  local idx_dir = res .. SEP .. "Data" .. SEP .. "RMIRIndex"
  r.RecursiveCreateDirectory(idx_dir, 0)
  local f = io.open(idx_dir .. SEP .. outname, "wb")
  if not f then return nil, "Cannot write " .. idx_dir .. SEP .. outname end
  f:write(header, "\n")
  for _, fo in ipairs(folders) do
    f:write("D\t", (fo.rel == "") and "(root)" or fo.rel, "\n")
  end
  for k, fo in ipairs(folders) do
    for _, it in ipairs(fo.files) do
      f:write("F\t", tostring(k - 1), "\t", it.name, "\t", it.rel, "\t", it.abs, "\n")
    end
  end
  f:close()
  return seen, #folders
end

local function fsize(p)
  local f = io.open(p, "rb")
  if not f then return -1 end
  local n = f:seek("end"); f:close()
  return n
end

-- conversion des .nam (avec cache : un modèle déjà converti et de même taille n'est pas refait)
M.skipped = {}
local function nam_xform_factory(sub, cname, pfx)
  local here = debug.getinfo(1, "S").source:match("^@(.*[\\/])") or ""
  local ok, N = pcall(dofile, here .. "IRBuddy_nam.lua")
  if not ok then return nil end
  local res = r.GetResourcePath()
  local cdir = res .. SEP .. "Data" .. SEP .. "RMIRIndex" .. SEP .. sub
  r.RecursiveCreateDirectory(cdir, 0)
  local cache = {}
  local cf = io.open(cdir .. SEP .. cname, "rb")
  if cf then
    for line in cf:lines() do
      local rel, sz = line:match("^(.-)\t(%-?%d+)$")
      if rel then cache[rel] = tonumber(sz) end
    end
    cf:close()
  end
  local newcache = {}
  local function xform(abs, rel)
    local dst = cdir .. SEP .. rel:gsub("[/\\:]", "__") .. ".wav"
    local sz = fsize(abs)
    if cache[rel] == sz and fsize(dst) > 0 then
      newcache[#newcache + 1] = rel .. "\t" .. sz
      return dst
    end
    local okc, why = N.convert(abs, dst)
    if okc then
      newcache[#newcache + 1] = rel .. "\t" .. sz
      return dst
    end
    M.skipped[#M.skipped + 1] = pfx .. rel .. ": " .. tostring(why)
    return nil
  end
  local function save()
    local w = io.open(cdir .. SEP .. cname, "wb")
    if w then w:write(table.concat(newcache, "\n"), "\n"); w:close() end
  end
  return xform, save
end

-- ---------------------------------------------------------------------------------------
-- dossiers supplementaires : REAPER/Data/RMIRIndex/folders.txt, lignes  KIND<tab>etiquette<tab>chemin  (KIND = IR, AMP ou HW)
-- l'etiquette (commence par @) est le nom du dossier dans les navigateurs
local function extras_path() return r.GetResourcePath() .. SEP .. "Data" .. SEP .. "RMIRIndex" .. SEP .. "folders.txt" end
local function read_all_extras()
  local list = {}
  local f = io.open(extras_path(), "rb")
  if f then
    for line in f:lines() do
      local k, l, p = line:match("^(%u+)\t([^\t]+)\t(.-)\r?$")
      if k and p and p ~= "" then list[#list + 1] = { kind = k, label = l, path = p } end
    end
    f:close()
  end
  return list
end
local function write_all_extras(list)
  r.RecursiveCreateDirectory(r.GetResourcePath() .. SEP .. "Data" .. SEP .. "RMIRIndex", 0)
  local f = io.open(extras_path(), "wb")
  if not f then return false end
  for _, e in ipairs(list) do f:write(e.kind, "\t", e.label, "\t", e.path, "\n") end
  f:close()
  return true
end
function M.get_extras(kind)
  local out = {}
  for _, e in ipairs(read_all_extras()) do if e.kind == kind then out[#out + 1] = e end end
  return out
end
function M.add_extra(kind, label, path)
  if label:sub(1, 1) ~= "@" then label = "@" .. label end
  local list = read_all_extras()
  for i = #list, 1, -1 do
    if list[i].kind == kind and (list[i].label == label or list[i].path == path) then table.remove(list, i) end
  end
  list[#list + 1] = { kind = kind, label = label, path = path }
  return write_all_extras(list), label
end
function M.remove_extra(kind, label)
  local list = read_all_extras()
  for i = #list, 1, -1 do if list[i].kind == kind and list[i].label == label then table.remove(list, i) end end
  return write_all_extras(list)
end

function M.rescan()
  local a, b = rescan_dir("RM IR", ".wav", "RMIRINDEX 1", "index.txt", nil, M.get_extras("IR"))
  M.skipped = {}
  -- modèles d'amplis (RMampsim) et de matériel de studio (RMHardsim)
  local function nam_root(dir, sub, cname, idxname, kind)
    r.RecursiveCreateDirectory(r.GetResourcePath() .. SEP .. "Data" .. SEP .. dir, 0)
    local xform, save = nam_xform_factory(sub, cname, dir .. "/")
    if not xform then return 0 end
    local c = rescan_dir(dir, ".nam", "RMAMPINDEX 2", idxname, xform, M.get_extras(kind)) or 0
    save()
    return c
  end
  local c = nam_root("RM Amp", "NAM", "cache3.txt", "amps.txt", "AMP")
  local d = nam_root("RM Hardware", "NAMHW", "cache.txt", "hard.txt", "HW")
  return a, b, c, d
end

return M
