-- 10 dec. : REC du Dashboard en mode EXCLU = commande dashrec_N executee comme le pad REC. Usage : python3 tools/luarun.py tools/tdashrec_lp.lua NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua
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
for k = 1, 8 do GM[100 + k - 1] = 1 end
for k = 1, 5 do tick() end
VL.select_looper(3)
local function sendq(n) EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. n .. "\t" .. string.format("%.3f", CLOCK) .. "\n" end
local function cmd(i) return GM[1000 + (i - 1) * 600 + 48] or 0 end
for i = 1, 8 do GM[1000 + (i - 1) * 600 + 48] = 0 end
S.exclusive = false
sendq("dashrec_0"); for k = 1, 5 do tick() end
ck(cmd(3) == 1, "dashrec_0 sans exclu : REC (cmd 1) sur le looper selectionne (" .. cmd(3) .. ")")
GM[1000 + 2 * 600 + 48] = 0
S.exclusive = true
sendq("dashrec_5"); for k = 1, 5 do tick() end
ck(cmd(5) == 1, "dashrec_5 : REC sur le looper 5 (looper solo = immediat, " .. cmd(5) .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
