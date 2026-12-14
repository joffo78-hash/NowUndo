-- 9 dec. : 8Waves ecrit « Q 1/8 » (quantisation In / Out, gmem +25) pres du M / S / F ; rien en Free. arg_path = NowUndo_8Waves.lua
G = {}; EXT = {}; M = {}; DRAWN = {}
local function mk(h)
  gfx = setmetatable({ w = 1400, h = h, x = 0, y = 0, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
  gfx.measurestr = function(s) return 7 * #tostring(s), 12 end
  gfx.dock = function() return 0, 0, 0, 1400, h end
  gfx.getchar = function() return 0 end
  gfx.drawstr = function(s) DRAWN[#DRAWN + 1] = { s = tostring(s), x = gfx.x, y = gfx.y } end
end
CLOCK = 100
reaper = { gmem_attach = function() end, time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  defer = function(f) G.f = f end, gmem_read = function(a) return M[a] or 0 end, gmem_write = function(a, v) M[a] = v end,
  -- 2e source : looper 4 (Looper ID = 4) avec « Loop Quantize » = 3 (1/4) dans REAPER, gmem +25 reste a 0
  CountTracks = function() return 1 end, GetTrack = function() return "TR" end, TrackFX_GetCount = function() return 1 end,
  TrackFX_GetFXName = function() return true, "JS: aNowUndo_V3.6" end, TrackFX_GetFXGUID = function() return "{G}" end,
  TrackFX_GetNumParams = function() return 3 end, ValidatePtr2 = function() return true end,
  TrackFX_GetParamName = function(tr, f, k) return true, ({ [0] = "Speed", "Loop Quantize", "Looper ID (0=Auto)" })[k] end,
  TrackFX_GetParam = function(tr, f, k) return k == 1 and 3 or 4 end, GetResourcePath = function() return os.getenv("TMPDIR") or "/tmp" end }
for i = 0, 7 do local b = 1000 + i * 600; M[b] = 1; M[b + 42] = 1; M[130 + i] = 99; M[b + 2] = 2; M[b + 46] = 48000; M[b + 45] = 48000; M[b + 22] = 1 end
M[1000 + 2 * 600 + 25] = 5                                       -- L3 : 1/8
M[1000 + 4 * 600 + 3] = 1.5; M[1000 + 4 * 600 + 4] = 7             -- L5 : x1.50, +7 st
local fails = 0
local function chk(l, got, want) local ok = got == want; if not ok then fails = fails + 1 end; print(ok and "OK  " or "FAUX", l, tostring(got), ok and "" or ("(attendu " .. tostring(want) .. ")")) end
local function count(s) local n = 0; for _, d in ipairs(DRAWN) do if d.s == s then n = n + 1 end end; return n end
local function xof(s) for _, d in ipairs(DRAWN) do if d.s == s then return d.x end end; return -1 end
for _, h in ipairs({ 820, 360 }) do
  mk(h); W8_TEST = {}; dofile(arg_path)
  DRAWN = {}; CLOCK = CLOCK + .05; G.f()
  chk("fenetre " .. h .. " px : « Q 1/8 » une fois (L3)", count("Q 1/8"), 1)
  chk("fenetre " .. h .. " px : « Q 1/4 » lu dans le looper 4 (gmem a 0)", count("Q 1/4"), 1)
  chk("fenetre " .. h .. " px : pas de « Q Free »", count("Q Free"), 0)
  chk("fenetre " .. h .. " px : vitesse x1.50 (L5)", count("x1.50"), 1)
  chk("fenetre " .. h .. " px : pitch +7 st (L5)", count("+7 st"), 1)
  chk("fenetre " .. h .. " px : vitesse / pitch a gauche", xof("x1.50") < 400 and xof("+7 st") < 400, true)
end
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
