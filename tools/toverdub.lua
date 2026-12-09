-- 9 dec. : rush « overdub » (file recdub_l<i>) : sortie du 1er REC directement en overdub, pour cette prise seulement.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/toverdub.lua virtuallaunchpad_main.lua (lupa)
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
local cmds = {}
local function b(i) return 1000 + (i - 1) * 600 end
for i = 1, 8 do GM[100 + i - 1] = CLOCK end
-- faux JSFX : cmd 1 = rec / ferme le rec / dub ; cmd 52 = pareil + « overdub pour cette prise » ; mode global gmem 6090 ;
-- fin du 1er REC (1 -> 2) avec mode ou prise marquee = OVERDUB (comme le vrai JSFX, banc tools/trecdub.py) ; etats 0 vide, 1 rec, 2 play, 3 dub
local once = {}
local function jsfx()
  for i = 1, 8 do
    local c = GM[b(i) + 48] or 0
    if c > 0 then
      cmds[#cmds + 1] = "L" .. i .. ":" .. c; GM[b(i) + 48] = 0
      local st = GM[b(i) + 2] or 0
      if c == 52 then once[i] = (st == 0 or st == 1) or once[i]; c = 1 end
      if c == 1 then
        if st == 0 then GM[b(i) + 2] = 1
        elseif st == 1 then
          GM[b(i) + 46] = 48000; GM[b(i) + 45] = 48000
          GM[b(i) + 2] = ((GM[6090] or 0) > 0.5 or once[i]) and 3 or 2; once[i] = nil
        elseif st == 2 then GM[b(i) + 2] = 3
        elseif st == 3 then GM[b(i) + 2] = 2 end
      elseif c == 2 then once[i] = nil; GM[b(i) + 2] = 0; GM[b(i) + 46] = 0; GM[b(i) + 45] = 0 end
    end
    GM[100 + i - 1] = CLOCK; GM[130 + i - 1] = CLOCK
  end
end
local function step(n) for k = 1, (n or 1) do CLOCK = CLOCK + 0.033; jsfx(); VL.tick(CLOCK); if VL.poll_looper_feedback then VL.poll_looper_feedback() end; jsfx() end end
local function q(name) EXT["NowUndo_VLcmd/q"] = string.format("%s\t%.3f\n", name, CLOCK); step(4) end
local function stt(i) return GM[b(i) + 2] or 0 end
VL.rec_dub = false
step(5)
-- 1) looper vide : overdub = REC ; puis REC normal pour fermer -> enchaine l'overdub
q("recdub_l2"); ck(stt(2) == 1, "L2 vide : overdub lance le REC (etat " .. stt(2) .. ")")
step(5); VL.backend.send(2, "rec_overdub", nil); step(6)
ck(stt(2) == 3, "fermeture du 1er REC : passe en OVERDUB (etat " .. stt(2) .. ")")
-- 2) REC normal puis rush overdub pendant le REC -> ferme et overdub
VL.backend.send(3, "rec_overdub", nil); step(6); ck(stt(3) == 1, "L3 en REC (normal)")
q("recdub_l3"); step(6)
ck(stt(3) == 3, "rush overdub pendant le 1er REC : boucle fermee puis OVERDUB (etat " .. stt(3) .. ")")
-- 3) la fois suivante, un REC normal sur un autre looper ne passe PAS en overdub (pas de mode global)
VL.backend.send(4, "rec_overdub", nil); step(6); VL.backend.send(4, "rec_overdub", nil); step(6)
ck(stt(4) == 2, "REC normal ensuite (L4) : sortie en PLAY, mode non garde (etat " .. stt(4) .. ")")
-- 4) boucle qui joue : overdub ; en overdub : sortie
q("recdub_l4"); step(3); ck(stt(4) == 3, "L4 joue : overdub (etat " .. stt(4) .. ")")
q("recdub_l4"); step(3); ck(stt(4) == 2, "L4 en overdub : sortie (etat " .. stt(4) .. ")")
-- 5) prise annulee (clear) : le rush ne vaut plus pour la prise suivante
q("recdub_l5"); step(3); VL.backend.send(5, "clear", nil); step(6)
ck(stt(5) == 0, "L5 clear pendant le REC")
VL.backend.send(5, "rec_overdub", nil); step(6); VL.backend.send(5, "rec_overdub", nil); step(6)
ck(stt(5) == 2, "prise suivante de L5 : sortie en PLAY (rush oublie) (etat " .. stt(5) .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
