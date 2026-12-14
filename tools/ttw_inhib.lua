-- 9 dec. : Twister COMPLET au banc (script charge en entier, faux reaper) : inhibe groupe sur page 9 et pitch page 2, y compris inhibe posee pendant le geste.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/ttw_inhib.lua x
debug.sethook(function() error("BOUCLE") end, "", 200000000)
EXT = {}; GM = {}; CLOCK = 100; DEFER = nil; W = {}
reaper = setmetatable({
  time_precise = function() return CLOCK end, time = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v; W[#W+1] = { a, v } end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/twisterinoutreset.lua" end,
  defer = function(f) DEFER = f end, atexit = function() end, ShowConsoleMsg = function(s) io.write(s) end,
  file_exists = function() return false end, EnumerateFiles = function() return nil end,
  GetNumMIDIInputs = function() return 0 end, GetNumMIDIOutputs = function() return 0 end,
  MIDI_GetRecentInputEvent = function() return 0 end,
}, { __index = function(t, k) return function() return nil end end })
gfx = setmetatable({ w = 800, h = 600, mouse_cap = 0, getchar = function() return -1 end, dock = function() return 0,0,0,0,0 end }, { __index = function() return function() return 0 end end })
dofile("twisterinoutreset.lua")
for k = 1, 5 do if DEFER then local f = DEFER; DEFER = nil; CLOCK = CLOCK + 0.03; f() end end
-- loopers 1..3 vivants, groupe 1 = L1 L2, selection L2
local function base(i) return 1000 + (i - 1) * 600 end
for i = 1, 3 do GM[100 + i - 1] = CLOCK; GM[130 + i - 1] = CLOCK; GM[base(i) + 42] = 1; GM[base(i) + 46] = 48000; GM[base(i)] = i end
GM[6001], GM[6002] = 1, 1
EXT["nowundo_vl/sel_looper"] = "2"; EXT["nowundo_vl/fighter_page"] = "9"
local function run(n) for k = 1, n do CLOCK = CLOCK + 0.03; for i = 1, 3 do GM[100+i-1] = CLOCK; GM[130+i-1] = CLOCK end; if DEFER then local f = DEFER; DEFER = nil; f() end end end
local function who()
  local s = {}
  for _, w in ipairs(W) do local a = w[1]; if a >= 1000 and a < 6000 and (a - 1000) % 600 % 200 == 180 then s[#s+1] = "L" .. (math.floor((a - 1000) / 600) + 1) .. "=" .. w[2] end end
  return table.concat(s, " ")
end
run(3); W = {}
EXT["nowundo_tw/tw_kcmd"] = "K,9,0,0.7"; run(2); print("sans inhibe :", who())
W = {}; EXT["nowundo_vl/group_inhibit"] = "1"; CLOCK = CLOCK + 2
EXT["nowundo_tw/tw_kcmd"] = "K,9,0,0.3"; run(2); print("inhibe      :", who())
W = {}; EXT["nowundo_vl/group_inhibit"] = "0"; CLOCK = CLOCK + 2
EXT["nowundo_tw/tw_kcmd"] = "K,2,1,0.7"; run(2); print("pitch sans inhibe :", who())
W = {}; EXT["nowundo_vl/group_inhibit"] = "1"; CLOCK = CLOCK + 2
EXT["nowundo_tw/tw_kcmd"] = "K,2,1,0.6"; run(2); print("pitch inhibe      :", who())
-- knob tourne en continu, inhibe pose PENDANT le geste
W = {}; EXT["nowundo_vl/group_inhibit"] = "0"; CLOCK = CLOCK + 2
EXT["nowundo_tw/tw_kcmd"] = "K,2,1,0.5"; run(2)
EXT["nowundo_vl/group_inhibit"] = "1"; W = {}
EXT["nowundo_tw/tw_kcmd"] = "K,2,1,0.55"; run(2); print("inhibe pendant le geste :", who())
