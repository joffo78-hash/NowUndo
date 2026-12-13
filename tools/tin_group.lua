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
local function prep() for _, k in ipairs({ 2, 4, 5 }) do S.fx_present.input[k][1] = true end end
local function cmd(n) for _ = 1, 3 do tick() end; prep(); EXT["NowUndo_VLcmd/q"] = string.format("%s\t%.3f\n", n, reaper.time_precise()); VL.ext_cmd_poll() end
for k = 1, 3 do tick() end
S.in_group_of[2] = 1; S.in_group_of[4] = 1
for _, k in ipairs({ 2, 4, 5 }) do S.fx_present.input[k][1] = true; S.fx.input[k][1] = false end
local muted = {}
VL.set_input_mute = function(k, m) muted[#muted + 1] = k .. m end
VL.input_parent_cut = function(k) return false end
cmd("fxin_2_1_tog"); ck(S.fx.input[2][1] and S.fx.input[4][1] and not S.fx.input[5][1], "fx 1 sur in2 : in2 et in4 (groupe), pas in5")
cmd("fxin_4_1_off"); ck(not S.fx.input[2][1] and not S.fx.input[4][1], "fx off sur in4 : tout le groupe")
cmd("fxin_5_1_on"); ck(S.fx.input[5][1] and not S.fx.input[2][1], "in5 non groupee : seule")
cmd("inmute_2_on"); ck(table.concat(muted, " ") == "2on 4on", "mute in2 : in2 + in4 (" .. table.concat(muted, " ") .. ")")
muted = {}; cmd("inmute_5_on"); ck(table.concat(muted, " ") == "5on", "mute in5 : seule")
muted = {}; cmd("inmute_2_tog"); ck(table.concat(muted, " ") == "2on 4on", "tog sur groupe : meme etat pour tous")
print(fails == 0 and "TOUT OK" or "ECHECS " .. fails)
