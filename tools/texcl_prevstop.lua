-- 10 dec. : EXCLU / SUPER EXCLU : REC sur un nouveau groupe = l unite precedente encore en REC sort du REC puis passe en STOP. Usage : python3 tools/luarun.py tools/texcl_prevstop.lua NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua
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
local function tick() CLOCK = CLOCK + 0.033; for k = 1, 8 do GM[130 + k - 1] = CLOCK end; VL.tick(CLOCK) end
local function B(i) return 1000 + (i - 1) * 600 end
for k = 1, 8 do GM[100 + k - 1] = 1 end
for k = 1, 5 do tick() end
S.group_of[1] = 1; S.group_of[3] = 2
S.exclusive = true; S.super = true
GM[B(1) + 2] = 1; GM[B(1) + 46] = 0          -- L1 (groupe 1) en 1er REC
for k = 1, 5 do tick() end
for i = 1, 8 do GM[B(i) + 48] = 0 end
VL.select_looper(3)
EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. "dashrec_3\t" .. string.format("%.3f", CLOCK) .. "\n"
for k = 1, 5 do tick() end
ck(GM[B(1) + 48] == 1, "L1 (groupe precedent en REC) : sortie du REC (cmd 1) (" .. tostring(GM[B(1) + 48]) .. ")")
GM[B(1) + 48] = 0
GM[B(1) + 2] = 2; GM[B(1) + 46] = 96000      -- la sortie du REC a eu lieu : L1 joue
for k = 1, 8 do tick() end
ck(GM[B(1) + 48] == 3, "L1 joue maintenant : STOP (cmd 3) (" .. tostring(GM[B(1) + 48]) .. ")")
GM[B(1) + 48] = 0
for k = 1, 8 do tick() end
ck(GM[B(1) + 48] == 0, "un seul STOP envoye")

-- retour sur un looper DEJA ecrit pendant qu un autre groupe enregistre : attendre la sortie du REC
for i = 1, 8 do GM[B(i) + 48] = 0; GM[B(i) + 2] = 0; GM[B(i) + 46] = 0 end
S.group_of[2] = 1; S.group_of[5] = 3
GM[B(2) + 2] = 1; GM[B(2) + 46] = 0
GM[B(5) + 2] = 2; GM[B(5) + 46] = 96000
for k = 1, 5 do tick() end
EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. "dashrec_5\t" .. string.format("%.3f", CLOCK) .. "\n"
for k = 1, 10 do tick() end
ck(GM[B(2) + 48] == 1, "retour sur L5 ecrit : L2 en REC sort du REC (cmd 1) (" .. tostring(GM[B(2) + 48]) .. ")")
ck(GM[B(5) + 48] == 0, "L5 n attend : rien avant la fin de la boucle de L2 (" .. tostring(GM[B(5) + 48]) .. ")")
GM[B(2) + 48] = 0
GM[B(2) + 2] = 2; GM[B(2) + 46] = 48000      -- la sortie du REC a eu lieu : L2 joue
for k = 1, 8 do tick() end
ck(GM[B(2) + 48] == 3 and GM[B(5) + 48] == 1, "L2 joue : bascule normale (sans synchro au banc : L2 stop, L5 overdub) (" .. tostring(GM[B(2) + 48]) .. "/" .. tostring(GM[B(5) + 48]) .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
