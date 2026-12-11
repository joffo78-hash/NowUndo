-- 10 dec. : pad de rush « lN » seul = exactement un pad LOOPER de la rangee du haut. Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/tl_rush_pad.lua virtuallaunchpad_main.lua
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
local MX = "NowUndo_Macros/"
EXT[MX .. "set"] = "M\t1\t255\tL3\tl3\t0\t0\t0\nM\t2\t255\tL5\tl5\t0\t0\t0\nM\t3\t255\tENT2\tin2\t0\t0\t0\nL\t1\t1\nL\t2\t2\nL\t3\t3\nP\t1\tRushes"; EXT[MX .. "rev"] = "1"
S.top_in = false
VL.set_page(4); VL.set_layer("rp1")
for k = 1, 5 do tick() end
-- 1. appui court = selection du looper 3 (pas de commande Scenario)
VL.on_pad_pressed(1, 1, CLOCK); tick(); VL.on_pad_released(1, 1, CLOCK + 0.05); tick()
ck(S.sel_looper == 3 and VL.sel_kind == "l", "pad l3 : looper 3 selectionne (" .. tostring(S.sel_looper) .. ")")
local fr = VL.build_frame()
ck(fr["1,1"][2] == "on", "pad l3 allume (" .. tostring(fr["1,1"][2]) .. ")")
ck(fr["1,2"][2] == "idle", "pad l5 eteint (" .. tostring(fr["1,2"][2]) .. ")")
ck(fr["1,1"][1] == fr["0,3"][1], "meme couleur que le pad looper du haut")
-- 2. groupe : looper 3 dans le groupe 2 -> couleur du groupe
VL.assign_group(3, 2); VL.assign_group(5, 2)
fr = VL.build_frame()
ck(fr["1,1"][1] == fr["0,3"][1] and fr["1,1"][1] ~= 0xFFFF66, "couleur du groupe (" .. string.format("%06X", fr["1,1"][1]) .. ")")
ck(fr["1,2"][1] == fr["1,1"][1], "l5 meme groupe : meme couleur")
-- 3. groupe actif : membres allumes
VL.select_looper(3); fr = VL.build_frame()
ck(fr["1,2"][2] == "on" and fr["1,1"][2] == "member_cursor", "groupe actif : l5 'on', l3 curseur membre (" .. tostring(fr["1,2"][2]) .. "/" .. tostring(fr["1,1"][2]) .. ")")
-- 4. exclusif avec les entrees : pad in2 -> l3 / l5 attenues
VL.on_pad_pressed(1, 3, CLOCK); tick(); VL.on_pad_released(1, 3, CLOCK + 0.05); tick()
fr = VL.build_frame()
ck(VL.sel_kind == "in", "pad in2 : entree choisie")
ck(fr["1,1"][2] == fr["0,3"][2] and fr["1,1"][2] ~= "member_cursor", "pad l3 = meme etat que le pad du haut, plus de curseur (" .. tostring(fr["1,1"][2]) .. ")")
-- 5. pad l5 : revient aux loopers
VL.on_pad_pressed(1, 2, CLOCK); tick(); VL.on_pad_released(1, 2, CLOCK + 0.05); tick()
ck(S.sel_looper == 5 and VL.sel_kind == "l", "pad l5 : looper 5 selectionne et exclusif")
-- 6. GROUP 3 tenu + pad l5 = l5 entre dans le groupe 3
VL.on_pad_pressed(3, 9, CLOCK); tick()
VL.on_pad_pressed(1, 2, CLOCK); tick(); VL.on_pad_released(1, 2, CLOCK + 0.05); tick()
VL.on_pad_released(3, 9, CLOCK + 0.1); tick()
ck(S.group_of[5] == 3, "GROUP 3 tenu + pad l5 : looper 5 dans le groupe 3 (" .. tostring(S.group_of[5]) .. ")")
-- 7. chord : maintenir l3 puis appuyer l5 = meme groupe
VL.assign_group(3, 0); VL.assign_group(5, 0)
VL.on_pad_pressed(1, 1, CLOCK); tick()
VL.on_pad_pressed(1, 2, CLOCK + 0.1); tick()
VL.on_pad_released(1, 2, CLOCK + 0.15); VL.on_pad_released(1, 1, CLOCK + 0.2); tick()
ck((S.group_of[3] or 0) > 0 and S.group_of[3] == S.group_of[5], "chord l3 + l5 : groupe commun (" .. tostring(S.group_of[3]) .. "/" .. tostring(S.group_of[5]) .. ")")
-- 8. pas de release orphelin
ck(next(VL._held_loopers or {}) == nil, "aucun looper reste tenu")
-- 9. rangee du haut physique en mode ENTREES : le pad lN fonctionne quand meme et la rangee reste en ENTREES
S.top_in = true
VL.on_pad_pressed(1, 1, CLOCK); tick(); VL.on_pad_released(1, 1, CLOCK + 0.05); tick()
ck(S.top_in == true and S.sel_looper == 3, "rangee physique en ENTREES : pad l3 selectionne le looper, la rangee reste (" .. tostring(S.top_in) .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
