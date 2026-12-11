-- Banc du miroir Dashboard (NowUndo_DashboardMirror.lua) contre le VRAI pont (NowUndo_Twister_Web.lua), meme etat Lua.
GM, EXT, PEXT, CLOCK, LOOPF = {}, {}, {}, 100.0, nil
MENU, MENUR, INPUT = nil, 0, nil
reaper = {
  gmem_attach = function() end, gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end,
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end, SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  GetProjExtState = function(p, s, k) local v = PEXT[s .. "/" .. k]; return v and 1 or 0, v or "" end,
  SetProjExtState = function(p, s, k, v) PEXT[s .. "/" .. k] = v end,
  time_precise = function() return CLOCK end, defer = function(f) LOOPF = f end, ShowConsoleMsg = function() end,
  EnumProjects = function() return "P1" end, GetProjectName = function() return "proj.rpp" end, GetResourcePath = function() return "/tmp/dbres" end,
  GetUserInputs = function(t, n, c, d) if INPUT then return true, INPUT end return false, "" end,
  ShowMessageBox = function() return 6 end, atexit = function() end,
}
gfx = { w = 900, h = 520, mouse_x = 0, mouse_y = 0, mouse_cap = 0, mouse_wheel = 0, x = 0, y = 0,
  init = function() end, set = function() end, rect = function() end, roundrect = function() end, circle = function() end, arc = function() end,
  line = function() end, setfont = function() end, drawstr = function() end, update = function() end, getchar = function() return 0 end,
  measurestr = function(s) return #s * 7, 14 end, dock = function() return 0, 0, 0, 900, 520 end,
  showmenu = function(s) MENU = s; return MENUR end }
os.execute("mkdir -p /tmp/dbres/Data && rm -f /tmp/dbres/Data/NowUndo_Dashboard_model.txt")
DB_TEST = {}
dofile("NowUndo/Scripts/V3.21/NowUndo_Twister_Web.lua")
DASHMIRROR_TEST = {}
dofile("NowUndo/Scripts/V3.21/NowUndo_DashboardMirror.lua")
local DM = DASHMIRROR_TEST.DM
local S = DM.S
local fails, n = 0, 0
local function check(name, got, want)
  n = n + 1
  local ok = tostring(got) == tostring(want)
  if not ok then fails = fails + 1 end
  print((ok and "OK   " or "FAIL ") .. name .. " = " .. tostring(got) .. (ok and "" or ("  (attendu " .. tostring(want) .. ")")))
end
for i = 0, 7 do GM[1000 + i * 600] = 1; GM[130 + i] = CLOCK; GM[1000 + i * 600 + 42] = 1; GM[1000 + i * 600 + 46] = 48000; GM[1000 + i * 600 + 45] = 48000 end
EXT["nowundo_vl/sel_looper"] = "3"
EXT["NowUndo_Macros/set"] = "NOWUNDO_MACROS 1\nM\t7\t0\tMon rush\tl1 rec\nM\t8\t0\t\tl2 pitch -12..12"
local function step(dt)
  CLOCK = CLOCK + (dt or 0.1); for i = 0, 7 do GM[130 + i] = CLOCK end
  LOOPF(); DM.frame()
end
local function mouse(x, y, cap) gfx.mouse_x, gfx.mouse_y, gfx.mouse_cap = x, y, cap end
local function click(x, y, cap) mouse(x, y, cap or 1); step(0.05); mouse(x, y, 0); step(0.05) end
step(); step()
check("catalogue lu", S.catRaw ~= "", true)
check("disposition d'usine lue", #S.pages[1].objs >= 4, true)
local NB = #S.pages[1].objs
check("selection lue (3)", S.vals.sel, 3)
check("looper vivant", S.vals.L[1].alive, true)
-- knob volume : glisser vers le haut
local o = S.pages[1].objs[1]
local x, y, w, h = (function() local u = S.unit; return DM.ox + o.x * u, DM.oy + o.y * u, o.w * u, o.h * u end)()
local b3 = 1000 + 2 * 600
mouse(x + w / 2, y + h / 2, 1); step(0.05)
mouse(x + w / 2, y + h / 2 - 60, 1); step(0.05)
mouse(x + w / 2, y + h / 2 - 60, 0); step(0.05); step(0.1); step(0.1)
check("knob Volume : boite 180 = id", GM[b3 + 180], 22)
check("knob Volume : valeur > 0", GM[b3 + 181] > 0, true)
-- double clic = valeur d'origine
click(x + w / 2, y + h / 2); click(x + w / 2, y + h / 2); step(0.1); step(0.1)
-- selection d'un looper
click(4 + (function() return 0 end)(), 15)  -- bouton page (menu)
MENUR = 0
-- edition : ajout d'un de tes rushes (menu : 1er element = rush 7)
S.edit = true
MENU = nil; MENUR = 1
gfx.h = 2000
step(0.05)
local bot = 0; for _, q in ipairs(S.pages[1].objs) do bot = math.max(bot, q.y + q.h) end
local ey = DM.oy + (bot + 3) * S.unit
mouse(300, ey, 2); step(0.05); mouse(300, ey, 0); step(0.05); step(0.05)
gfx.h = 520
check("menu ajout contient le rush", (MENU or ""):find("Mon rush", 1, true) ~= nil, true)
local ro = S.pages[1].objs[#S.pages[1].objs]
check("objet rush cree", ro.f, "rush_7")
check("type bouton", ro.t, "btn")
-- sauvegarde de la disposition vers le pont
step(0.3); step(0.3); step(0.3)
check("disposition envoyee au projet (contient rush_7)", (PEXT["Dripsody_Dash/layout"] or ""):find("rush_7", 1, true) ~= nil, true)
-- jeu : appui sur le bouton rush
S.edit = false
S.scroll = 0
gfx.h = 2000
local rx, ry, rw, rh = DM.ox + ro.x * S.unit, DM.oy + ro.y * S.unit, ro.w * S.unit, ro.h * S.unit
mouse(rx + 5, ry + 5, 1); step(0.1); mouse(rx + 5, ry + 5, 0); step(0.1); step(0.1)
gfx.h = 520
check("rush 7 lance (file mcr)", (EXT["NowUndo_Scn/mcr"] or ""):match("^7\t") ~= nil, true)
-- miroir : une disposition changee cote web arrive dans la fenetre
EXT["nowundo_tw/db_save"] = "#2|Autre~btn,0,0,6,4,rec,s,,;knob,8,0,6,8,pitch,s,,|Page 2~"
step(0.3); step(0.3); step(0.3)
check("2 pages apres modif web", #S.pages, 2)
check("page 1 renommee", S.pages[1].name, "Autre")
-- bouton REC en jeu
local rb = S.pages[1].objs[1]
mouse(DM.ox + 5, DM.oy + 5, 1); step(0.1); mouse(DM.ox + 5, DM.oy + 5, 0); step(0.1); step(0.1)
check("REC L3 lance", GM[b3 + 48], 1)
-- MIDI Learn
S.learn = true
mouse(DM.ox + 5, DM.oy + 5, 1); step(0.05); mouse(DM.ox + 5, DM.oy + 5, 0); step(0.2)
check("learn : demande ecrite", (EXT["NowUndo_MIDILearn/db_learn"] or ""):match("^s~rec~n") ~= nil, true)
S.learn = false
-- selection d'un looper : web_cmd de nowundo_vl, renvoye jusqu'a l'accuse
local lx
step(0.3)
for _, e in ipairs({}) do end
mouse(0, 0, 0)
local function topL(i) return 4 + 20 end
S.pdown = false
DM.frame()
click(1, 1)  -- (page)
MENUR = 0
-- les boutons L : on retrouve leur x par le dessin (TBX n'est pas expose) : 1er bouton page ~ largeur variable -> on clique sur toute la barre
local found
for x = 5, 600, 3 do
  EXT["nowundo_vl/web_cmd"] = ""
  mouse(x, 15, 1); step(0.05); mouse(x, 15, 0); step(0.05); step(0.2)
  local c = EXT["nowundo_vl/web_cmd"] or ""
  if c:find("LP,5", 1, true) then found = c; break end
end
check("clic L5 : web_cmd LP,5 (appui) puis LR,5 (relachement)", found ~= nil and found:match("^@w%x+;") ~= nil and found:find("LP,5", 1, true) ~= nil, true)
local sid, nn = (found or ""):match("^@(w%x+);"), S.wseq
EXT["nowundo_vl/web_cmd"] = ""; step(0.3); step(0.3)
check("renvoye tant que pas d'accuse", (EXT["nowundo_vl/web_cmd"] or "") ~= "", true)
EXT["nowundo_vl/web_ack"] = sid .. ":" .. nn; EXT["nowundo_vl/web_cmd"] = ""; step(0.3); step(0.3)
check("plus renvoye apres l'accuse", EXT["nowundo_vl/web_cmd"] or "", "")
-- learn d'un bouton L (clic droit sur la barre)
for x = 5, 600, 3 do
  EXT["NowUndo_MIDILearn/db_learn"] = ""
  mouse(x, 15, 2); step(0.05); mouse(x, 15, 0); step(0.1)
  local q = EXT["NowUndo_MIDILearn/db_learn"] or ""
  if q:find("t:l", 1, true) then check("learn bouton L : cle t:lN", q:match("^s~t:l%d~n") ~= nil, true); break end
end
S.learn = false
click(0, 0)
-- echelle stable : deplacer l'objet le plus a droite ne change pas la taille des cases
S.edit = true; S.zoom = 20; S.msel = {}
step(0.1)
local u0 = S.unit
local ob = S.pages[1].objs[#S.pages[1].objs]
local rx2, ry2 = DM.ox + (ob.x + 1) * S.unit, DM.oy + (ob.y + 1) * S.unit - S.scroll
mouse(rx2, ry2, 1); step(0.05); mouse(rx2 + 3 * S.unit, ry2, 1); step(0.05); mouse(rx2 + 40 * S.unit, ry2, 1); step(0.05)
check("echelle gelee pendant le deplacement", S.unit, u0)
mouse(rx2 + 40 * S.unit, ry2, 0); step(0.05); step(0.05)
check("echelle identique apres le deplacement", S.unit, u0)
-- zoom manuel + Ctrl+L
local z0 = S.zoom
DM.zoom_by(1.15); step(0.1)
check("zoom manuel +", S.unit > z0, true)
S.zoom = 20; step(0.1)
S.edit = false; gfx.mouse_x, gfx.mouse_y = 100, 100; gfx.mouse_cap = 4
DM.key = 12; DM.frame(); DM.key = 0
check("Ctrl+L : edition", S.edit, true)
gfx.mouse_x, gfx.mouse_y = -5, 100
DM.key = 12; DM.frame(); DM.key = 0
check("Ctrl+L hors fenetre : rien", S.edit, true)
gfx.mouse_x, gfx.mouse_y = 100, 100
DM.key = 12; DM.frame(); DM.key = 0
check("Ctrl+L : retour jeu", S.edit, false)
gfx.mouse_cap = 0
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
