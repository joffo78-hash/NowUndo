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

local calls = {}
local orig = VL.sync_toggle
VL.sync_toggle = function(all) calls[#calls + 1] = tostring(all); return orig(all) end
local oset = VL.sync_set
VL.sync_set = function(on, all) calls[#calls + 1] = "set" .. tostring(on); return oset(on, all) end
EXT["NowUndo_VLcmd/q"] = string.format("sync_tog\t%.3f\n", CLOCK); for i = 1, 6 do tick() end
ck(calls[1] == "false", "sync_tog -> VL.sync_toggle(false) : " .. table.concat(calls, ","))
EXT["NowUndo_VLcmd/q"] = string.format("sync_all_tog\t%.3f\n", CLOCK); for i = 1, 6 do tick() end
ck(calls[2] == "true", "sync_all_tog -> VL.sync_toggle(true) : " .. table.concat(calls, ","))
EXT["NowUndo_VLcmd/q"] = string.format("sync_off\t%.3f\n", CLOCK); for i = 1, 6 do tick() end
ck(calls[3] == "setfalse", "sync_off -> VL.sync_set(false) : " .. table.concat(calls, ","))
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
