-- 10 dec. : fxwet = dry/wet commun des 4 slots d effets (looper : slots 1-4, entree : slots 2-5).
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/t9dec.lua virtuallaunchpad_main.lua (lupa)
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 0 end, defer = function() end, atexit = function() end,
  ShowConsoleMsg = function() end, file_exists = function() return false end, EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
local S = VL.S
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function tick() CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
local MX = "NowUndo_Macros/"
local function mtx() return EXT["NowUndo_Scn/mtx"] or "" end
local function mcr() return EXT["NowUndo_Scn/mcr"] or "" end
EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes"; EXT[MX .. "rev"] = "1"
local function mkT(n, cnt) local t = { n = n, wet = {} }; for i = 0, cnt - 1 do t.wet[i] = -1 end return t end
local L3, I2 = mkT(13, 4), mkT(3, 5)
reaper.TrackFX_GetCount = function(tr) return #tr.wet + 1 end
reaper.TrackFX_GetFXName = function(tr, fx) return true, "Container" end
reaper.TrackFX_GetNamedConfigParm = function(tr, fx, k) if k == "container_count" then return true, "0" end return false, "" end
reaper.TrackFX_GetParamFromIdent = function(tr, fx, id) if id == ":wet" then return 7 end return -1 end
reaper.TrackFX_SetParam = function(tr, fx, p, v) if p == 7 then tr.wet[fx] = v end return true end
VL.resolve_tracks = function() return { loopers = { [3] = L3 }, inputs = { [2] = I2 } } end
local function W(t) local o = {}; for i = 0, #t.wet do o[#o + 1] = string.format("%.2f", t.wet[i]) end return table.concat(o, " ") end
ck(VL.fxwet_cmd("fxwet_l_3_500"), "looper 3 : commande acceptee")
ck(W(L3) == "0.50 0.50 0.50 0.50", "looper : 4 slots a 0.5 (" .. W(L3) .. ")")
ck(VL.fxwet_cmd("fxwet_in_2_250"), "entree 2 : commande acceptee")
ck(W(I2) == "-1.00 0.25 0.25 0.25 0.25", "entree : slots 2-5 a 0.25, 1er container (instrument) intact (" .. W(I2) .. ")")
ck(not VL.fxwet_cmd("fxwet_l_5_500"), "looper sans piste : refuse")
VL.fxwet_cmd("fxwet_l_3_1000"); ck(W(L3) == "1.00 1.00 1.00 1.00", "valeur 1")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
