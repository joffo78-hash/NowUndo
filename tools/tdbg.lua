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


VL.p1o_set("2,2", "t", "in1", "n", "in1", "55AA55"); CLOCK = CLOCK + 1; VL.tick(CLOCK)
local function show(tag) local fr = VL.build_frame(); local r = {} for key, v in pairs(fr) do local rr, cc = key:match("^(%d+),(%d+)$"); if tonumber(rr) >= 2 and VL.p1o_eff(key).v == "in1" then r[#r+1] = key .. "=" .. tostring(v[1]) .. "/" .. tostring(v[2]) end end print(tag, table.concat(r, " ")) end
show("depart")
for _, mv in ipairs({ { "2,2", "3,2" }, { "3,2", "4,5" }, { "4,5", "2,2" } }) do
  VL.on_pad_pressed(tonumber(mv[1]:match("^(%d+)")), tonumber(mv[1]:match(",(%d+)")), CLOCK); VL.tick(CLOCK)
  local dd = nil
  VL.p1o_swap(mv[1], mv[2]); VL.on_pad_released(tonumber(mv[1]:match("^(%d+)")), tonumber(mv[1]:match(",(%d+)")), CLOCK + 0.1)
  CLOCK = CLOCK + 1; VL.tick(CLOCK); show(mv[1] .. "->" .. mv[2])
end
