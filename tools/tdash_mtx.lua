-- 7 dec. : rush drop (DROP du Launchpad) : drop = bascule, drop on / off, GATE = ON a l appui / OFF au relachement.
-- Usage : cd tools && python3 luarun.py tdrop_rush.lua ../NowUndo/Scripts/V3.21/NowUndo_Scenario.lua
GM = {}; CLOCK = 100.0; MS = { [5] = 0 }
local EXT = {}
local function gr(i) return GM[i] or 0 end
local LOOP
reaper = setmetatable({
  gmem_attach = function() end, gmem_read = function(i) return gr(i) end, gmem_write = function(i, v) GM[i] = v end,
  time_precise = function() return CLOCK end,
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  HasExtState = function(s, k) return EXT[s .. "/" .. k] ~= nil end,
  GetResourcePath = function() return "/nonexistent" end, get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function(f) LOOP = f end, atexit = function() end,
  JS_Window_Find = function() return nil end,
  CountTracks = function() return 2 end, GetTrack = function(_, i) return { i = i } end, GetMasterTrack = function() return { i = -1 } end,
  TrackFX_GetCount = function(tr) return tr.i == 1 and 1 or 0 end,
  TrackFX_GetNamedConfigParm = function(tr, f, k) if k == "fx_ident" then return true, "NowUndo/aMSV3_local" end return false, "" end,
  TrackFX_GetFXName = function() return true, "JS: Synchro locale" end,
  TrackFX_GetNumParams = function() return 10 end,
  TrackFX_GetParamName = function(_, _, p) return true, p == 5 and "Exit Grid (Loop Sync)" or ("P" .. p) end,
  TrackFX_GetParam = function(_, _, p) return MS[p] or 0 end,
  TrackFX_SetParam = function(_, _, p, v) MS[p] = v; return true end, GetOS = function() return "Win64" end, EnumerateFiles = function() return nil end, file_exists = function() return false end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.getchar = function() return 0 end
gfx.measurestr = function(t) return 8 * #tostring(t), 12 end
gfx.texth = 12
for _, k in ipairs({ 'mouse_wheel', 'mouse_hwheel', 'x', 'y', 'r', 'g', 'b', 'a', 'a2', 'mode', 'clear', 'dest', 'ext_retina' }) do gfx[k] = 0 end
local R = { "drop", "drop on", "drop off", "l3 drop", "drop", "drop zzz" }
EXT["NowUndo_Macros/set"] = "NOWUNDO_MACROS 1"
local LOG = {}
for i = 0, 7 do
  GM[100 + i] = 1; local b = 1000 + i * 600; GM[b + 42] = 1; GM[b + 2] = 2; GM[b + 46] = 96000; GM[b + 45] = 96000
end
local function jsfx()
  for i = 0, 7 do
    local b = 1000 + i * 600
    local c = gr(b + 48)
    if c > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":cmd" .. c; GM[b + 48] = 0 end
    for _, o in ipairs({ 180, 195, 197 }) do
      local p = gr(b + o)
      if p > 0 then LOG[#LOG + 1] = "L" .. (i + 1) .. ":par" .. p .. "=" .. gr(b + o + 1); GM[b + o] = 0 end
    end
  end
end
dofile(arg_path)
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; jsfx(); if LOOP then LOOP() end end end
run(5)
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
-- 9 dec. : lignes du Dashboard (NowUndo_Scn/mtx) : toutes les commandes pretes doivent compiler et agir
local T = { "clearall", "clearallfull", "sync", "unsync", "syncall", "unsyncall", "drop", "xtpo", "/tpo", "inputs", "inst",
  "drum", "drum fill", "moff", "mclear", "mwin", "go lp 1", "go lp 2", "go lp 3", "go lp 4" }
for n = 1, 10 do T[#T + 1] = "go t" .. n end
T[#T + 1] = "l2 rec; l3 rev"; T[#T + 1] = "all mclear"
for _, tx in ipairs(T) do
  LOG = {}; EXT["NowUndo_VLcmd/q"] = ""; EXT["NowUndo_Scn/mtx_err"] = ""
  EXT["NowUndo_Scn/mtx"] = string.format("%s\t%.3f\t\t%s\n", tx, CLOCK, tx == "inputs" and "t" or "n")
  run(20)
  local q = (EXT["NowUndo_VLcmd/q"] or ""):gsub("\t[%d%.]+\n", " ")
  local err = EXT["NowUndo_Scn/mtx_err"] or ""
  local did = q ~= "" or #LOG > 0 or tx:match("^drum") or tx == "mclear" or tx == "moff"
  ck(err == "" and did, string.format("%-16s -> %s %s %s", tx, table.concat(LOG, " "), q, err))
end
LOG = {}; EXT["NowUndo_Scn/mtx_err"] = ""
EXT["NowUndo_Scn/mtx"] = string.format("blabla\t%.3f\t\tn\n", CLOCK); run(5)
ck((EXT["NowUndo_Scn/mtx_err"] or "") ~= "", "texte faux -> erreur (" .. (EXT["NowUndo_Scn/mtx_err"] or "") .. ")")
EXT["NowUndo_Scn/mtx"] = string.format("clearall\t%.3f\t\tn\n", CLOCK - 5); EXT["NowUndo_VLcmd/q"] = ""; LOG = {}; run(5)
ck(#LOG == 0, "ligne trop vieille ignoree")
-- 9 dec. : knob « commande libre » (mode x) : seule la derniere valeur compte, la plage est parcourue
local function kx(tx, x) EXT["NowUndo_Scn/mtx"] = (EXT["NowUndo_Scn/mtx"] or "") .. string.format("%s\t%.3f\t%.4f\tx\n", tx, CLOCK, x) end
LOG = {}; kx("pitch 0..12", 0.2); kx("pitch 0..12", 0.5); run(10)
ck(table.concat(LOG, " "):find("par69=6") ~= nil and not table.concat(LOG, " "):find("par69=2.4"), "knob pitch 0..12 a 50 % -> 6 (" .. table.concat(LOG, " ") .. ")")
LOG = {}; kx("pitch 0..12", 1); run(10)
ck(table.concat(LOG, " "):find("par69=12") ~= nil, "knob a 100 % -> 12 (" .. table.concat(LOG, " ") .. ")")
LOG = {}; kx("aux1 -40..0db", 1); EXT["NowUndo_VLcmd/q"] = ""; run(10)
ck((EXT["NowUndo_VLcmd/q"] or ""):find("aux_") ~= nil, "knob aux1 -40..0db -> " .. (EXT["NowUndo_VLcmd/q"] or ""):gsub("\t[%d%.]+\n", " "))
LOG = {}; EXT["NowUndo_VLcmd/q"] = ""; kx("aux1 -80db..0db", 0.5); run(10)
local qa = (EXT["NowUndo_VLcmd/q"] or ""):match("aux_l_1_1_(%d+)")
ck(qa == "143", "aux1 -80db..0db a mi-course = -17 dB = niveau 0.143 (" .. tostring(qa) .. ")")
LOG = {}; EXT["NowUndo_VLcmd/q"] = ""; kx("aux1 -80db..0db", 0); run(10)
qa = (EXT["NowUndo_VLcmd/q"] or ""):match("aux_l_1_1_(%d+)")
ck(qa == "0", "a 0 = -80 dB (niveau 0.0001 -> 0) (" .. tostring(qa) .. ")")
LOG = {}; EXT["NowUndo_VLcmd/q"] = ""; kx("aux 2 -80db..0db", 0.5); run(10)
ck((EXT["NowUndo_VLcmd/q"] or ""):match("aux_l_1_2_143") ~= nil, "knob « aux 2 -80db..0db » (espace) -> aux2 a -17 dB (" .. (EXT["NowUndo_VLcmd/q"] or ""):gsub("\t[%d%.]+\n", " ") .. ")")
LOG = {}; kx("rev", 0.5); run(10)
ck(#LOG == 0, "knob sur un texte sans plage : rien joue")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
