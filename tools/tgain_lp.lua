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
local I2 = { vol = 1 }
reaper.SetMediaTrackInfo_Value = function(tr, k, v) if k == "D_VOL" then tr.vol = v end return true end
VL.resolve_tracks = function() return { loopers = {}, inputs = { [2] = I2 } } end
ck(VL.gain_cmd("gain_in_2_501") and math.abs(I2.vol - 0.501) < 1e-9, "entree 2 gain 0.501 (" .. I2.vol .. ")")
VL.gain_cmd("gain_in_2_4000"); ck(I2.vol == 4, "borne a 4")
VL.gain_cmd("gain_in_2_0"); ck(I2.vol == 0, "zero")
ck(not VL.gain_cmd("gain_in_5_1000"), "entree sans piste : refuse")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
