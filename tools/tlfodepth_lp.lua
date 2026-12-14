-- 9 dec. : mode mside cote Launchpad
-- 9 dec. (soir) : PAGE 1 PERSONNALISABLE : pads perso (rush existant / rush ecrit), mode, allumage, long / double, retrait, restauration.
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
-- 9 dec. : mode mside cote Launchpad (VL.mod_cmd) avec un module de modulation simule
-- 9 dec. : rush exclu cote Launchpad
local function cmd(n) EXT["NowUndo_VLcmd/q"] = string.format("%s\t%.3f\n", n, reaper.time_precise()); VL.ext_cmd_poll() end
local got; VL.set_fighter_page = function() end
VL.MOD = { lfo_last = function(o) got = o; return nil, "stub" end }
VL.mod_cmd("mod_lfo_hz_2_depth_40_shape_tri")
ck(got and got.depth == 0.4 and got.speed == "2" and got.shape == "tri", "mod_lfo_hz_2_depth_40_shape_tri : depth 0.4 (" .. tostring(got and got.depth) .. ")")
got = nil; VL.mod_cmd("mod_lfo_hz_2_shape_tri"); ck(got and got.depth == nil, "sans depth : inchange")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
