-- 10 dec. : EXCLU / SUPER EXCLU : REC et PLAY sur un autre looper (1er REC de l autre = sortie + stop immediats ; sinon bascule a la fin de la boucle). Usage : python3 tools/luarun.py tools/texcl_prevstop.lua NowUndo/Scripts/V3.21/virtuallaunchpad_main.lua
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
ck(GM[B(5) + 48] == 1, "L5 demarre tout de suite (cmd 1) (" .. tostring(GM[B(5) + 48]) .. ")")
GM[B(2) + 48] = 0
GM[B(2) + 2] = 2; GM[B(2) + 46] = 48000      -- la sortie du REC a eu lieu : L2 joue
for k = 1, 8 do tick() end
ck(GM[B(2) + 48] == 3, "L2 (1er REC termine) s arrete aussitot (cmd 3) (" .. tostring(GM[B(2) + 48]) .. ")")

-- PLAY/STOP en EXCLU : meme bascule que REC mais le looper vise se met en LECTURE
local function dashplay(n) EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. "dashplay_" .. n .. "\t" .. string.format("%.3f", CLOCK) .. "\n" end
for i = 1, 8 do GM[B(i) + 48] = 0; GM[B(i) + 2] = 0; GM[B(i) + 46] = 0 end
S.group_of[1] = 1; S.group_of[5] = 3; S.group_of[2] = 2
GM[B(2) + 2] = 1                                   -- L2 : 1er REC
GM[B(5) + 2] = 0; GM[B(5) + 46] = 96000            -- L5 : ecrit, arrete
for k = 1, 6 do tick() end
VL.select_looper(5); dashplay(5)
for k = 1, 6 do tick() end
ck(GM[B(2) + 48] == 1, "PLAY sur L5 pendant le 1er REC de L2 : L2 sort du REC (" .. tostring(GM[B(2) + 48]) .. ")")
ck(GM[B(5) + 48] == 56, "L5 repart tout de suite DEPUIS LE DEBUT en lecture (cmd 56) (" .. tostring(GM[B(5) + 48]) .. ")")
GM[B(2) + 48] = 0; GM[B(5) + 48] = 0
-- 12 dec. : meme retour avec REC (looper 5 arrete, ecrit) pendant le 1er REC de L2 : overdub depuis le debut (cmd 57)
for i = 1, 8 do GM[B(i) + 48] = 0; GM[B(i) + 2] = 0; GM[B(i) + 46] = 0 end
GM[B(2) + 2] = 1
GM[B(5) + 2] = 0; GM[B(5) + 46] = 96000
for k = 1, 6 do tick() end
VL.select_looper(5); EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. "dashrec_5\t" .. string.format("%.3f", CLOCK) .. "\n"
for k = 1, 6 do tick() end
ck(GM[B(5) + 48] == 57, "REC sur L5 arrete : overdub depuis le debut (cmd 57) (" .. tostring(GM[B(5) + 48]) .. ")")
GM[B(2) + 48] = 0; GM[B(5) + 48] = 0
-- L1 joue (synchro maitre engagee) : PLAY sur L5 = armer (L1 stop arme, L5 depart arme en LECTURE)
for i = 1, 8 do GM[B(i) + 48] = 0; GM[B(i) + 2] = 0; GM[B(i) + 46] = 0 end
GM[B(1) + 2] = 2; GM[B(1) + 46] = 96000
GM[B(5) + 2] = 0; GM[B(5) + 46] = 96000
GM[0] = 1; GM[1] = 777; GM[2] = 96000
for k = 1, 6 do tick() end
VL.select_looper(5); dashplay(5)
for k = 1, 12 do tick() end
ck(GM[B(1) + 48] == 25 and GM[B(5) + 48] == 26, "PLAY avec synchro : L1 arret arme (25), L5 depart arme en LECTURE (26) (" .. tostring(GM[B(1) + 48]) .. "/" .. tostring(GM[B(5) + 48]) .. ")")
print(fails == 0 and 'TOUT OK' or (fails .. ' ECHEC(S)'))
