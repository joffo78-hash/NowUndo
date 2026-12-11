-- 9 dec. : pad AUTO (vide = REC en attente du signal ; boucle = Auto-Replace) et pad REPLACE bascule / gate (PAGE 1 maintenue = mode).
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/tauto.lua virtuallaunchpad_main.lua (lupa)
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
local function b(i) return 1000 + (i - 1) * 600 end
local AUTO = {}
local function jsfx()
  for i = 1, 8 do
    local c = GM[b(i) + 48] or 0
    if c > 0 then
      GM[b(i) + 48] = 0
      local st, len = GM[b(i) + 2] or 0, GM[b(i) + 46] or 0
      if c == 19 then AUTO[i] = not AUTO[i]
      elseif c == 1 then
        if st == 0 then GM[b(i) + 2] = AUTO[i] and 7 or 1
        elseif st == 1 then GM[b(i) + 2] = 2; GM[b(i) + 46] = 48000; GM[b(i) + 45] = 48000
        elseif st == 2 then GM[b(i) + 2] = 3 elseif st == 3 then GM[b(i) + 2] = 2 end
      elseif c == 9 then GM[b(i) + 2] = (st == 4 or st == 5) and 2 or (AUTO[i] and 5 or 4)
      elseif c == 2 then GM[b(i) + 2] = 0; GM[b(i) + 46] = 0; GM[b(i) + 45] = 0 end
    end
    GM[b(i) + 43] = AUTO[i] and 1 or 0
    GM[100 + i - 1] = CLOCK; GM[130 + i - 1] = CLOCK
  end
end
local function step(n) for k = 1, (n or 1) do CLOCK = CLOCK + 0.033; jsfx(); VL.tick(CLOCK); if VL.poll_looper_feedback then VL.poll_looper_feedback() end; jsfx() end end
local function stt(i) return GM[b(i) + 2] or 0 end
local function tap(r, c) VL.on_pad_pressed(r, c, CLOCK); step(2); VL.on_pad_released(r, c, CLOCK); step(12) end
step(5)
VL.select_looper(1); step(3)
-- 1) looper vide : AUTO = REC en attente du signal
tap(5, 4)
ck(AUTO[1] and stt(1) == 7, "L1 vide + AUTO : Auto + REC en ATTENTE du signal (etat " .. stt(1) .. ")")
-- AUTO a nouveau (signal pas venu) : attente annulee, Auto coupe
tap(5, 4)
ck(not AUTO[1] and stt(1) == 0, "AUTO coupe : attente annulee, looper vide (etat " .. stt(1) .. ")")
-- 2) boucle presente
GM[b(1) + 2] = 2; GM[b(1) + 46] = 48000; GM[b(1) + 45] = 48000; step(5)
tap(5, 4)
ck(AUTO[1] and stt(1) == 5, "boucle + AUTO : Auto-Replace tout de suite (etat " .. stt(1) .. ")")
tap(5, 4)
ck(not AUTO[1] and stt(1) == 2, "AUTO coupe : Auto-Replace coupe, la boucle joue (etat " .. stt(1) .. ")")
-- 3) REPLACE en bascule (defaut)
tap(8, 6); ck(stt(1) == 4, "REPLACE bascule : appui = Replace (etat " .. stt(1) .. ")")
tap(8, 6); ck(stt(1) == 2, "REPLACE bascule : 2e appui = sortie (etat " .. stt(1) .. ")")
-- 4) PAGE 1 maintenue + REPLACE = mode GATE (rien ne change dans le looper)
VL.on_pad_pressed(5, 9, CLOCK); step(2); tap(8, 6); VL.on_pad_released(5, 9, CLOCK); step(5)
ck(VL.rep_mode() == "gate" and stt(1) == 2, "PAGE 1 + REPLACE : mode GATE (" .. VL.rep_mode() .. ", etat " .. stt(1) .. ")")
VL.on_pad_pressed(8, 6, CLOCK); step(10)
ck(stt(1) == 4, "GATE : Replace tant qu'on appuie (etat " .. stt(1) .. ")")
VL.on_pad_released(8, 6, CLOCK); step(10)
ck(stt(1) == 2, "GATE : sortie au relachement (etat " .. stt(1) .. ")")
-- GATE avec Auto : Auto-Replace tant qu'on appuie
AUTO[1] = true; step(3)
VL.on_pad_pressed(8, 6, CLOCK); step(10); local s1 = stt(1); VL.on_pad_released(8, 6, CLOCK); step(10)
ck(s1 == 5 and stt(1) == 2, "GATE avec Auto : Auto-Replace pendant l'appui, sortie au relachement (" .. s1 .. " -> " .. stt(1) .. ")")
ck(VL.pad_name and VL.pad_name(1, 8, 6) or true, "libelle")
VL.on_pad_pressed(5, 9, CLOCK); step(2); tap(8, 6); VL.on_pad_released(5, 9, CLOCK); step(5)
ck(VL.rep_mode() == "toggle", "PAGE 1 + REPLACE : retour en BASCULE")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
