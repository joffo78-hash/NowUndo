VL_TEST = true; VL_TEST_INSTR = true
EXT = {}; GM = {}; CLOCK = 100; PEXT = {}
local TR = {}
for i = 1, 24 do TR[i] = { idx = i, I_RECARM = 0, I_RECMON = 0, I_NCHAN = 2, sends = {}, ext = {} } end
TR[2].I_RECARM = 1
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  GetProjExtState = function(_, a, k) return 1, PEXT[a .. "/" .. k] or "" end, SetProjExtState = function(_, a, k, v) PEXT[a .. "/" .. k] = v end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/tmp" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function() end, atexit = function() end, ShowConsoleMsg = function() end, file_exists = function() return false end,
  EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
local n, fails = 0, 0
VL.drop_group = function() n = n + 1; if VL.DROP.run then VL.DROP.run.exit = true else VL.DROP.run = { phase = "cap" } end end
local function send(nm) EXT["NowUndo_VLcmd/q"] = nm .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; VL.ext_cmd_poll() end
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
VL.DROP.run = nil
send("drop_off"); ck(n == 0, "drop off sans drop en cours : rien")
send("drop_on"); ck(n == 1 and VL.DROP.run, "drop on : demarre")
send("drop_on"); ck(n == 1, "drop on deja ON : rien")
send("drop_off"); ck(n == 2 and VL.DROP.run.exit, "drop off : sortie")
send("drop_off"); ck(n == 2, "drop off deja en sortie : rien")
send("drop_group"); ck(n == 3, "drop = bascule (toujours transmis)")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
