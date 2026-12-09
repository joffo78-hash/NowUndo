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
VL.set_page(1); VL.select_looper(1)
for k = 1, 8 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
local sent = {}
local ob = VL.backend.send
VL.backend.send = function(i, a, v) sent[#sent + 1] = i .. ":" .. a; return ob(i, a, v) end

for _, kind in ipairs({ "t", "m" }) do
  if kind == "m" then EXT["NowUndo_Macros/set"] = "M\t7\t255\tin3\tin3\t0\t0\t0\nP\t1\tRushes"; EXT["NowUndo_Macros/rev"] = "9"; CLOCK = CLOCK + 5; VL.tick(CLOCK) end
  VL.p1o_set("2,1", kind, kind == "t" and "in3" or "7", "n", "in3", "55AA55"); CLOCK = CLOCK + 1; VL.tick(CLOCK)
  VL.select_input(1)
  VL.on_pad_pressed(2, 1, CLOCK); VL.tick(CLOCK); VL.on_pad_released(2, 1, CLOCK + 0.05); VL.tick(CLOCK)
  ck(VL.sel_in() == 3, "page 1 kind " .. kind .. " : pad in3 selectionne l'entree 3 (" .. VL.sel_in() .. ")")
end
VL.p1o_set("2,1", "t", "in3", "n", "in3", "55AA55"); CLOCK = CLOCK + 1; VL.tick(CLOCK)
VL.sel_kind = nil; VL.select_looper(1); VL.on_pad_pressed(2, 1, CLOCK); VL.tick(CLOCK); VL.on_pad_released(2, 1, CLOCK + 0.05); VL.tick(CLOCK)
local frp = VL.build_frame()
ck(frp["2,1"][2] == "on", "page 1 : pad in3 ALLUME apres l'appui (" .. tostring(frp["2,1"][2]) .. ")")
VL.select_looper(2); frp = VL.build_frame(); ck(frp["2,1"][2] == "idle", "page 1 : pad in3 attenue quand un looper est choisi (" .. tostring(frp["2,1"][2]) .. ")")
VL.ctrl_held = function() return true end
VL.p1o_set("2,1", "t", "in3", "n", "in3", "55AA55"); CLOCK = CLOCK + 1; VL.tick(CLOCK)
VL.on_pad_pressed(2, 1, CLOCK); VL.tick(CLOCK); VL.on_pad_released(2, 1, CLOCK + 0.05); VL.tick(CLOCK)
ck(VL.p1o.by["2,1"] == nil, "Ctrl + clic sur un pad in : il est retire")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
