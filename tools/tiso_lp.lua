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
-- 9 dec. : set_looper_iso avec fausses pistes
local PX = {}
local function mk(n, main) return { n = n, main = main, sends = {}, ext = "" } end
local L1 = mk(11, 1); local A1 = mk(20, 1); local A2 = mk(21, 1); local L2 = mk(12, 1)
L1.sends = { { dst = A1, mute = 0 }, { dst = A2, mute = 1 }, { dst = L2, mute = 0 } }
reaper.GetSetMediaTrackInfo_String = function(tr, k, v, set) if set then tr.ext = v; return true, v end return true, tr.ext end
reaper.GetMediaTrackInfo_Value = function(tr, k) if k == "B_MAINSEND" then return tr.main elseif k == "IP_TRACKNUMBER" then return tr.n end return 0 end
reaper.SetMediaTrackInfo_Value = function(tr, k, v) if k == "B_MAINSEND" then tr.main = v end return true end
reaper.GetTrackNumSends = function(tr) return #tr.sends end
reaper.GetTrackSendInfo_Value = function(tr, c, s, k) local x = tr.sends[s + 1]; if k == "P_DESTTRACK" then return x.dst elseif k == "B_MUTE" then return x.mute end return 0 end
reaper.SetTrackSendInfo_Value = function(tr, c, s, k, v) if k == "B_MUTE" then tr.sends[s + 1].mute = v end return true end
VL.resolve_tracks = function() return { loopers = { L1, L2 }, inputs = {} } end
VL.set_looper_iso(1, "on")
ck(L1.main == 0, "iso on : sort du parent")
ck(L1.sends[1].mute == 1 and L1.sends[3].mute == 0, "send aux coupe, send looper->looper garde")
ck(VL.looper_iso(1) and not VL.looper_iso(2), "etat lu")
VL.set_looper_iso(1, "tog")
ck(L1.main == 1 and L1.sends[1].mute == 0, "iso off : parent et send remis")
ck(L1.sends[2].mute == 1, "send aux deja coupe a la main : reste coupe (priorite utilisateur)")
L2.main = 0; VL.set_looper_iso(2, "on"); VL.set_looper_iso(2, "off")
ck(L2.main == 0, "parent deja coupe a la main : reste coupe")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
