-- 10 dec. (51) : looper_next / looper_prev. Usage : python3 tools/luarun.py tools/tlstep_lp.lua NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua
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
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function tick() CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
local function q(name) EXT["NowUndo_VLcmd/q"] = name .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; for _ = 1, 8 do tick() end end
for _ = 1, 5 do tick() end
VL.select_looper(3)
q("looper_next"); ck(S.sel_looper == 4, "looper_next : 3 -> 4 (" .. S.sel_looper .. ")")
q("looper_prev"); ck(S.sel_looper == 3, "looper_prev : 4 -> 3 (" .. S.sel_looper .. ")")
VL.select_looper(8); q("looper_next"); ck(S.sel_looper == 1, "8 -> 1 (tour complet)")
q("looper_prev"); ck(S.sel_looper == 8, "1 -> 8 (tour complet)")
VL.assign_group(2, 1); VL.assign_group(3, 1); VL.select_looper(1); q("looper_next")
ck(S.sel_looper == 2 and S.sel_group == 1, "groupe suivi (looper 2, groupe " .. tostring(S.sel_group) .. ")")
print(fails == 0 and "TOUT OK" or ("ECHECS " .. fails))
