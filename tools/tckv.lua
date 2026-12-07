-- 7 dec. : choix des claviers relus en entier (REAPER coupe une valeur au 1er retour a la ligne : .ini et .RPP)
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tckv.lua').read())"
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
local ok_n, ko_n = 0, 0
local function chk(c, m) if c then ok_n = ok_n + 1 else ko_n = ko_n + 1; print("ECHEC " .. m) end end
-- REAPER : une valeur garde seulement sa 1re ligne (reaper-extstate.ini, .RPP)
reaper.SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v:match("^[^\n]*") end
reaper.SetProjExtState = function(_, a, k, v) PEXT[a .. "/" .. k] = v:match("^[^\n]*") end
reaper.GetProjExtState = function(_, a, k) local v = PEXT[a .. "/" .. k] or ""; return #v, v end
VL.clav_save({ { name = "Key A", ins = { 2, 3 }, act = 3 }, { name = "SL MkII 50% \"x\"", ins = { 5 }, act = 5 }, { name = "Nano", ins = {} } })
local l = VL.clav_list()
chk(#l == 3, "3 claviers relus (projet) : " .. #l)
chk(l[1] and l[1].name == "Key A" and l[1].act == 3 and l[1].has[2], "clavier 1")
chk(l[2] and l[2].name == "SL MkII 50% \"x\"" and l[2].act == 5, "clavier 2 (nom avec %)")
chk(l[3] and l[3].name == "Nano" and #l[3].ins == 0, "clavier 3")
chk(not PEXT["Dripsody_Clav/clavs"]:find("\n"), "pas de retour a la ligne ecrit")
PEXT = {}
l = VL.clav_list()
chk(#l == 3 and l[2].name == "SL MkII 50% \"x\"", "3 claviers relus (memoire de REAPER)")
EXT["nowundo_vl/clavs"] = "Old\t4"; EXT["nowundo_vl/clav_act"] = ""
l = VL.clav_list()
chk(#l == 1 and l[1].name == "Old" and l[1].act == 4, "ancien format relu")
VL.dev_act_save({ A = 2, B = 6 })
local A = VL.dev_act_load()
chk(A.A == 2 and A.B == 6, "dev_act : 2 controleurs relus")
print(string.format("tckv : %d OK, %d echec(s)", ok_n, ko_n))
