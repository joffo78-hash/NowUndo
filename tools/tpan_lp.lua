-- 10 dec. : pan = panoramique de la piste du looper / de l entree (pan_l_N_v / pan_in_N_v, v = (pan+1)*1000).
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
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local L3, I2 = { pan = 0 }, { pan = 0 }
reaper.SetMediaTrackInfo_Value = function(tr, k, v) if k == "D_PAN" then tr.pan = v end return true end
VL.resolve_tracks = function() return { loopers = { [3] = L3 }, inputs = { [2] = I2 } } end
ck(VL.pan_cmd("pan_l_3_1500") and math.abs(L3.pan - 0.5) < 1e-9, "looper 3 pan 0.5 (" .. L3.pan .. ")")
ck(VL.pan_cmd("pan_in_2_0") and I2.pan == -1, "entree 2 pan -1 (" .. I2.pan .. ")")
VL.pan_cmd("pan_l_3_1000"); ck(L3.pan == 0, "centre")
VL.pan_cmd("pan_l_3_2000"); ck(L3.pan == 1, "droite")
ck(not VL.pan_cmd("pan_l_5_1000"), "looper sans piste : refuse")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
