-- 8 dec. : « inhibe groupe » partage. Pad GROUP maintenu sur le Launchpad -> nowundo_vl/group_inhibit = 1 (Twister, MIDI Learn, web) ;
-- bouton « Inhibe groupe » du MIDI Learn (group_inhibit_ml) -> respecte aussi par le Launchpad ; Twister : groupe suivi sauf inhibition.
-- Usage : cd NowUndo/Scripts/V3.21 && lua5.4 -e "arg_path='virtuallaunchpad_main.lua'" ../../../tools/tinhib.lua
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
VL.assign_group(1, 1); VL.assign_group(2, 1); VL.assign_group(3, 1); VL.select_looper(2)
ck(#VL.targets() == 3, "groupe 1 (L1 L2 L3) : une action vise les 3")
tick(); ck(EXT["nowundo_vl/group_inhibit"] == "0", "rien de maintenu : group_inhibit = 0")
VL.on_pad_pressed(1, 9, CLOCK); tick()
ck(EXT["nowundo_vl/group_inhibit"] == "1", "pad GROUP 1 maintenu : group_inhibit = 1 publie")
ck(#VL.targets() == 1 and VL.targets()[1] == 2, "pad GROUP maintenu : seul L2")
VL.on_pad_released(1, 9, CLOCK); tick()
ck(EXT["nowundo_vl/group_inhibit"] == "0", "pad GROUP relache : group_inhibit = 0")
VL.select_looper(2)                                  -- (un tap seul sur GROUP = quitter le groupe : on reselectionne)
ck(#VL.targets() == 3, "relache : de nouveau les 3")
EXT["nowundo_vl/group_inhibit_ml"] = "1"; tick()
ck(#VL.targets() == 1, "bouton Inhibe groupe du MIDI Learn : le Launchpad vise L2 seul")
ck(EXT["nowundo_vl/group_inhibit"] == "0", "... sans republier (pas de verrou croise)")
EXT["nowundo_vl/group_inhibit_ml"] = "0"
-- Twister : group_peers / page_targets
local src = io.open("twisterinoutreset.lua"):read("*a")
local a = src:find("local function group_of(i)", 1, true)
local b = select(2, src:find("  return { s }\nend", a, true))
local chunk = "local DASH_BASE, VL_SEC = 6000, 'nowundo_vl'\n" .. src:sub(a, b) .. "\nreturn group_peers, page_targets"
local peers, targets = assert(load(chunk, "=twister"))()
GM[6001], GM[6002], GM[6003] = 1, 1, 1; EXT["nowundo_vl/sel_looper"] = "2"
ck(#peers(2) == 2 and #targets() == 3, "Twister : L2 groupe -> L1 et L3 suivent")
EXT["nowundo_vl/group_inhibit"] = "1"
ck(#peers(2) == 0 and #targets() == 1, "Twister : pad GROUP maintenu -> L2 seul")
EXT["nowundo_vl/group_inhibit"] = "0"; EXT["nowundo_vl/group_inhibit_ml"] = "1"
ck(#peers(2) == 0 and #targets() == 1, "Twister : bouton du MIDI Learn -> L2 seul")
EXT["nowundo_vl/group_inhibit_ml"] = "0"
ck(#peers(2) == 2, "Twister : rien de maintenu -> groupe de nouveau suivi")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
