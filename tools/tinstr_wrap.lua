-- 30 nov. : instru multi = rangement automatique du container (sous-containers [MIDI Canal n + instrument], en parallele).
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tinstr_wrap.lua').read())"
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
local TR = {}
for i = 1, 30 do TR[i] = { idx = i, I_RECARM = 0, I_RECMON = 0 } end
TR[2].I_RECARM = 1
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/tmp" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function() end, atexit = function() end, ShowConsoleMsg = function() end, file_exists = function() return false end,
  EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
reaper.CountTracks = function() return #TR end
reaper.GetTrack = function(_, i) return TR[i + 1] end
reaper.GetTrack = function(_, i) return TR[i + 1] end
reaper.GetMediaTrackInfo_Value = function(t, k) return t[k] or 0 end
reaper.SetMediaTrackInfo_Value = function(t, k, v) t[k] = v end
-- modele d'une chaine d'effets avec containers et adresses REAPER (base mixte)
local function node(name, kids) return { name = name, en = true, kids = kids, par = 0, prm = {} } end
local CH = { node("JS: MIDI Transpose Notes"), node("VST3i: BlueARP"), node("JS: Dripsody MIDI Tap"),
  node("Container", { node("VSTi: PG-8X (x)"), node("VST3i: OB-Xd (x)"), node("VST3i: DX7"), node("JS: Dripsody MIDI Canal (ne laisse...)") }) }
CH[4].kids[2].en = false
local function decode(a)           -- -> liste parent, position (1-based) ; niveau haut : CH, index+1
  if a < 0x2000000 then return CH, a + 1 end
  local v = a - 0x2000000
  local list, n = CH, #CH
  local top = v % (n + 1) - 1; v = math.floor(v / (n + 1))
  local cur = list[top + 1]
  while true do                    -- le chiffre le plus profond n'est pas borne (insertion en fin / container vide)
    local cn = #cur.kids
    if v <= cn + 1 then return cur.kids, v end
    local i = v % (cn + 1); v = math.floor(v / (cn + 1))
    cur = cur.kids[i]
  end
end
local function get(a) local l, p = decode(a) return l[p] end
local function enc_child(path)   -- path = {top0, i1, i2..} -> adresse
  local a, mult, list = path[1] + 1, #CH + 1, CH
  local cur = CH[path[1] + 1]
  for d = 2, #path do a = a + path[d] * mult; mult = mult * (#cur.kids + 1); cur = cur.kids[path[d]] end
  return 0x2000000 + a
end
local function find_path(target)
  local function rec(list, path)
    for i, x in ipairs(list) do
      local p = { table.unpack(path) }; p[#p + 1] = (#path == 0) and (i - 1) or i
      if x == target then return p end
      if x.kids then local r = rec(x.kids, p) if r then return r end end
    end
  end
  return rec(CH, {})
end
reaper.TrackFX_GetCount = function(t) return t.idx == 25 and #CH or 0 end
reaper.TrackFX_GetNamedConfigParm = function(t, a, k)
  local x = get(a); if not x then return false, "" end
  if k == "container_count" then if x.kids then return true, tostring(#x.kids) end return false, "" end
  local j = k:match("^container_item%.(%d+)$")
  if j and x.kids and x.kids[tonumber(j) + 1] then local p = find_path(x); p[#p + 1] = tonumber(j) + 1; return true, tostring(enc_child(p)) end
  return false, ""
end
reaper.TrackFX_SetNamedConfigParm = function(t, a, k, v) local x = get(a); if k == "parallel" then x.par = tonumber(v) elseif k == "renamed_name" then x.ren = v end return true end
reaper.TrackFX_GetFXName = function(t, a) local x = get(a); return x ~= nil, x and (x.ren or x.name) or "" end
reaper.TrackFX_GetEnabled = function(t, a) local x = get(a); return x and x.en end
reaper.TrackFX_SetEnabled = function(t, a, v) get(a).en = v end
reaper.TrackFX_SetParam = function(t, a, p, v) get(a).prm[p] = v; return true end
reaper.TrackFX_Delete = function(t, a) local l, p = decode(a); table.remove(l, p) return true end
reaper.TrackFX_AddByName = function(t, nm, rec, inst)
  local a = -1000 - inst
  local l, p = decode(a)
  local x
  if nm == "Container" then x = node("Container", {}) elseif nm == "JS:NU_MidiChan.jsfx" then x = node("JS: Dripsody MIDI Canal (ne laisse...)") else return -1 end
  table.insert(l, p, x); return a
end
reaper.TrackFX_CopyToTrack = function(t, src, t2, dst, move)
  local ld, pd = decode(dst); local x = get(src)
  local ls, ps = decode(src); table.remove(ls, ps)
  table.insert(ld, pd, x)
end
local fails, n = 0, 0
local function ok(nm, c, d) n = n + 1; if not c then fails = fails + 1 end; print(c and "OK  " or "FAIL", nm, d or "") end
local function q(s) EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. s .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; VL.ext_cmd_poll(); CLOCK = CLOCK + 0.1 end
local function show()
  local r = {}
  for i, s in ipairs(CH[4].kids) do
    local t = (s.par == 1 and "||" or "") .. (s.en and "" or "(off)") .. (s.ren or s.name)
    if s.kids then local u = {} for _, y in ipairs(s.kids) do u[#u + 1] = y.name:sub(1, 12) .. (y.prm[0] and ("=" .. y.prm[0]) or "") .. (y.en and "" or "(off)") end t = t .. "[" .. table.concat(u, " + ") .. "]" end
    r[#r + 1] = t
  end
  return table.concat(r, " | ")
end
print("avant : " .. show())
q("instru_multi")
print("apres : " .. show())
local K = CH[4].kids
ok("3 sous-containers (le filtre seul est retire)", #K == 3, #K)
local good = true
for i, s in ipairs(K) do
  good = good and s.kids and #s.kids == 2 and s.kids[1].name:find("MIDI Canal") and s.kids[1].prm[0] == i and s.kids[2].en and s.en
    and (i == 1 and s.par == 0 or s.par == 1)
end
ok("chaque sous-container = [MIDI Canal n + instrument], parallele, actif", good)
ok("ordre et noms gardes", K[1].ren == "PG-8X" and K[2].ren == "OB-Xd" and K[3].ren == "DX7", (K[1].ren or "") .. "," .. (K[2].ren or "") .. "," .. (K[3].ren or ""))
ok("canal du clavier = instrument courant", GM[130996] == 1, GM[130996])
q("instru_3"); ok("instru 3 : canal 3, tous actifs", GM[130996] == 3 and K[1].en and K[2].en and K[3].en)
q("instru_multi"); ok("instru multi deux fois : rien de plus", #CH[4].kids == 3 and #CH[4].kids[1].kids == 2, show())
q("instru_solo"); ok("solo : seul l'instrument 3 actif, canal 3 garde (range)", (not K[1].en) and (not K[2].en) and K[3].en and GM[130996] == 3, show() .. " ch " .. tostring(GM[130996]))
q("instru_1"); ok("solo, instru 1 : canal 1", K[1].en and not K[3].en and GM[130996] == 1)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
