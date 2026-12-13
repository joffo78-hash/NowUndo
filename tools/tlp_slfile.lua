-- 30 nov. : presets du Slicer en fichiers (Launchpad). Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tlp_slfile.lua').read())"
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
SAVE_TO = "/tmp/slf/mon preset"
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/tmp/slf" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 0 end, defer = function() end, atexit = function() end,
  ShowConsoleMsg = function() end, file_exists = function() return false end, EnumerateFiles = function() return nil end,
  RecursiveCreateDirectory = function() return 1 end,
  JS_Dialog_BrowseForSaveFile = function(t, d, f, e) DLG = { t, d, f }; return 1, SAVE_TO end,
  JS_Dialog_BrowseForOpenFiles = function(t, d) return 1, SAVE_TO .. ".dslicer" end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
for i = 0, 7 do local b = 1000 + i * 600; GM[100 + i] = 1; GM[130 + i] = 99; GM[b + 42] = 1; GM[b + 2] = 2; GM[b + 46] = 1000; GM[b + 45] = 1000 end
local VL = dofile(arg_path)
local fails, n = 0, 0
local function ok(nm, c, d) n = n + 1; if not c then fails = fails + 1 end; print(c and "OK  " or "FAIL", nm, d or "") end
local function cmdof(L) local b = 1000 + (L - 1) * 600; local c = GM[b + 48] or 0; GM[b + 48] = 0; return c end
local function q(s) EXT["NowUndo_VLcmd/q"] = (EXT["NowUndo_VLcmd/q"] or "") .. s .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; VL.ext_cmd_poll() end
VL.slf_tick(CLOCK)
-- export depuis la page web / rush : slexp_3
q("slexp_3"); ok("export L3 : cmd 42 envoyee", cmdof(3) == 42)
-- le JSFX repond : presse-papiers rempli
for k = 0, 539 do GM[125000 + k] = (k == 0) and 1 or (k * 0.5) end
GM[125997] = 2; GM[125998] = 3; GM[125999] = (GM[125999] or 0) + 1
CLOCK = CLOCK + .1; VL.slf_tick(CLOCK)
local f = io.open(SAVE_TO .. ".dslicer"); local txt = f and f:read("*a"); if f then f:close() end
ok("fichier ecrit (extension ajoutee)", txt ~= nil and txt:match("^DRIPSODY_SLICER_PRESET 1\nlooper 3 preset 2\n540\n") ~= nil, txt and txt:sub(1, 50))
ok("dialogue : dossier Data/NowUndo_Slicer, nom par defaut", DLG and DLG[2] == "/tmp/slf/Data/NowUndo_Slicer" and DLG[3] == "L3 preset 2.dslicer", DLG and DLG[3])
-- import dans L6 depuis le bouton i du JSFX de L6 (gmem 125990..125992)
for k = 0, 539 do GM[125000 + k] = 0 end
local tok0 = GM[125999]
GM[125990] = 6; GM[125991] = 2; GM[125992] = (GM[125992] or 0) + 1
CLOCK = CLOCK + .1; VL.slf_tick(CLOCK)
ok("import : cmd 43 vers L6", cmdof(6) == 43)
ok("import : valeurs recopiees", GM[125000] == 1 and GM[125000 + 10] == 5 and GM[125000 + 539] == 269.5, GM[125010])
ok("import : jeton du presse-papiers +1", GM[125999] == tok0 + 1)
-- bouton e du JSFX de L1
GM[125990] = 1; GM[125991] = 1; GM[125992] = GM[125992] + 1
CLOCK = CLOCK + .1; VL.slf_tick(CLOCK); ok("bouton e du JSFX : cmd 42 vers L1", cmdof(1) == 42)
CLOCK = CLOCK + 3; VL.slf_tick(CLOCK); ok("pas de reponse : abandon sans dialogue", VL.SLF.job == nil)
q("slclr_4"); ok("slclr_4 : cmd 44 vers L4", cmdof(4) == 44)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S)"))
