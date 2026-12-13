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
-- 0) pad d'usine (8,3) = ONE-SHOT
local fact = BIND_TEST
local lab0 = VL.pad_label(1, 8, 3)
ck(lab0 ~= nil and lab0 ~= "", "pad d'usine en (8,3) : « " .. tostring(lab0) .. " »")
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(#sent >= 1 and sent[1]:find("one_shot", 1, true), "pad d'usine : one_shot (" .. tostring(sent[1]) .. ")")
-- 1) rush ECRIT sur (8,3)
VL.p1o_set("8,3", "t", "l2 rec", "n", "MON REC", "FF8040"); VL.tick(CLOCK)
ck(VL.pad_label(1, 8, 3) == "MON REC", "pad perso : libelle = nom (" .. tostring(VL.pad_label(1, 8, 3)) .. ")")
sent = {}; EXT["NowUndo_Scn/mtx"] = ""
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(#sent == 0, "pad perso : plus de one_shot d'usine")
ck(mtx():find("l2 rec", 1, true) ~= nil and mtx():find("\tn\n", 1, true) ~= nil, "pad perso : rush ecrit envoye (mode n) " .. mtx():gsub("\t", "|"))
-- 2) persistance : relecture
VL.p1o.raw = nil; VL.p1o.by = {}; VL.tick(CLOCK)
ck(VL.p1o.by["8,3"] and VL.p1o.by["8,3"].v == "l2 rec" and VL.p1o.by["8,3"].color == "FF8040", "relu depuis l'ExtState persistant")
-- 3) allumage par regle + couleur
CLOCK = CLOCK + 1; VL.popt_set(2000 + 7 * 8 + 3, "led", "rec"); S.loopers[1].rec = false
local d = VL.p1o_def(8, 3)
ck(d and d.state() == "idle", "led=rec, pas de REC : eteint (" .. tostring(d and d.state()) .. ")")
S.loopers[1].rec = true
ck(d.state() == "on", "led=rec, REC : allume")
ck(d.hex() == 0xFF8040, "couleur du pad perso (" .. string.format("%X", d.hex() or 0) .. ")")
-- 4) mode gate : appui = on, relachement = off
VL.p1o_set("8,3", "t", "l2 rec", "g"); VL.tick(CLOCK); EXT["NowUndo_Scn/mtx"] = ""
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(mtx():find("\ton\tg\n", 1, true) and mtx():find("\toff\tg\n", 1, true), "gate : on puis off (" .. mtx():gsub("\t", "|"):gsub("\n", " ") .. ")")
-- 5) toggle local
VL.p1o_set("8,3", "t", "l2 rec", "t"); VL.popt_set(2000 + 7 * 8 + 3, "led", ""); VL.tick(CLOCK)
CLOCK = CLOCK + 1; d = VL.p1o_def(8, 3); ck(d.state() == "idle", "toggle : eteint au depart")
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
CLOCK = CLOCK + 1; ck(d.state() == "on", "toggle : allume apres un appui")
-- 6) rush EXISTANT sur (7,5) (usine = cloud)
VL.p1o_set("7,5", "m", 5, "n"); VL.tick(CLOCK)
ck(VL.pad_label(1, 7, 5) == "MON RUSH", "pad perso : libelle d'un rush existant (" .. tostring(VL.pad_label(1, 7, 5)) .. ")")
EXT["NowUndo_Scn/mcr"] = ""; sent = {}
VL.on_pad_pressed(7, 5, CLOCK); VL.tick(CLOCK); VL.on_pad_released(7, 5, CLOCK); VL.tick(CLOCK)
ck(mcr():match("^5\t") ~= nil and #sent == 0, "rush existant : envoye au Scenario (id 5), pas de cloud d'usine (" .. mcr():gsub("\t", "|"):gsub("\n", "") .. ")")
-- 7) long / double
VL.popt_set(2000 + 6 * 8 + 5, "long", "rev"); EXT["NowUndo_Scn/mtx"] = ""
VL.on_pad_pressed(7, 5, CLOCK); for k = 1, 40 do CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end; VL.on_pad_released(7, 5, CLOCK); VL.tick(CLOCK)
ck(mtx():find("rev", 1, true) ~= nil, "appui long sur un pad perso de la page 1")
-- 8) retrait : le pad d'usine revient
VL.p1o_remove("8,3"); VL.tick(CLOCK)
ck(VL.pad_label(1, 8, 3) == lab0, "retire : libelle d'usine revenu (" .. tostring(VL.pad_label(1, 8, 3)) .. ")")
sent = {}; VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(#sent >= 1 and sent[1]:find("one_shot", 1, true), "retire : one_shot d'usine de nouveau")
-- 9) restaurer toute la page
VL.p1o_clear_all(); VL.tick(CLOCK)
ck(next(VL.p1o.by) == nil and VL.pad_label(1, 7, 5) ~= "MON RUSH", "tout restaure")
sent = {}; VL.on_pad_pressed(7, 5, CLOCK); VL.tick(CLOCK); VL.on_pad_released(7, 5, CLOCK); VL.tick(CLOCK)
ck(#sent >= 1 and sent[1]:find("cloud", 1, true), "cloud d'usine revenu (" .. tostring(sent[1]) .. ")")
-- 10) la ligne 1 (statuts) et les pads hors lignes 2-8 ne sont pas remplacables
EXT[MX .. "p1o"] = "1,1\tt\tx\tn\tNON\t\n9,9\tt\ty\tn\tNON\t"; VL.p1o.raw = nil; VL.tick(CLOCK)
ck(next(VL.p1o.by) == nil, "ligne 1 / hors grille ignorees")
-- 11) menu du clic droit : se construit sans erreur, sous-menus fermes, choix = action
local shown
gfx.showmenu = function(m) shown = m; return 0 end
VL.p1o_set("6,6", "t", "rec", "n", "X"); VL.tick(CLOCK)
local okm = pcall(VL.p1o_menu, 6, 6)
ck(okm and shown and shown:find(">Remplacer par un de tes rushes", 1, true) and shown:find("<", 1, true) and shown:find(">Allumage (LED)", 1, true), "menu clic droit construit : " .. tostring(shown):sub(1, 110))
local first = true
gfx.showmenu = function(m) if first then first = false; return 1 end return 0 end     -- 1er choix = 1er rush de la liste
VL.p1o_menu(6, 6); VL.tick(CLOCK)
ck(VL.p1o.by["6,6"] and VL.p1o.by["6,6"].k == "m", "menu : choisir un rush existant remplace le pad")
-- 12) pad d'usine deplace : garde son comportement (bind identique : Auto, Replace, sends aux)
VL.p1o_clear_all(); VL.tick(CLOCK)
local fb = VL.bind1("5,4"); local rb = VL.bind1("8,6"); local ab = VL.bind1("6,6")
VL.p1o_set("2,3", "f", "5,4"); VL.p1o_set("2,4", "f", "8,6"); VL.p1o_set("2,5", "f", "6,6"); VL.tick(CLOCK)
ck(VL.bind1("2,3") == fb and VL.bind1("2,3").short.auto_pad, "Auto deplace : meme bind (auto_pad)")
ck(VL.bind1("2,4") == rb and VL.bind1("2,4").short.rep_pad, "Replace deplace : rep_pad garde")
ck(VL.bind1("2,5") == ab and VL.bind1("2,5").short.aux_slot == 2, "Send aux deplace : aux_slot garde")
ck(VL.pad_label(1, 2, 3) == VL.pad_label(1, 7, 1) or VL.pad_label(1, 2, 3) ~= nil, "etiquette du pad deplace : " .. tostring(VL.pad_label(1, 2, 3)))
VL.p1o_set("5,4", "t", "rec", "n", "X"); VL.tick(CLOCK)
ck(VL.bind1("2,3") == fb, "l'origine remplacee ne change pas la copie")
VL.p1o_remove("5,4"); VL.p1o_remove("2,3"); VL.tick(CLOCK)
ck(VL.bind1("5,4") == fb and VL.bind1("2,3") ~= fb, "retrait : usine remise a sa place, copie retiree")
local sh2; gfx.showmenu = function(m) sh2 = m; return 0 end
VL.p1o_menu(3, 3)
ck(sh2 and sh2:find("Mettre un pad d'usine ici", 1, true) and sh2:find("Ligne 8 d'usine", 1, true), "menu : pads d'usine proposes")
VL.p1o_clear_all(); VL.tick(CLOCK)
-- 13) case videe + echange
VL.p1o_clear_all(); VL.tick(CLOCK)
local f54 = VL.bind1("5,4")
VL.p1o_set("5,4", "x", "-"); VL.tick(CLOCK)
ck(VL.bind1("5,4") == nil, "case videe : plus de pad")
VL.p1o_remove("5,4"); VL.tick(CLOCK)
ck(VL.bind1("5,4") == f54, "vide retire : pad d'usine revient")
VL.p1o_set("2,2", "t", "l2 rec", "t", "R", "FF0000"); VL.popt_set(2002 + 0 * 0 + 8 * 0 + 0, "led", "rec"); VL.tick(CLOCK)
VL.p1o_swap("2,2", "5,4"); VL.tick(CLOCK)
ck(VL.bind1("2,2") == f54 and VL.p1o.by["5,4"] and VL.p1o.by["5,4"].k == "t" and VL.p1o.by["5,4"].mode == "t", "echange : Auto en (2,2), rush en (5,4) avec son mode")
VL.p1o_swap("2,2", "5,4"); VL.tick(CLOCK)
ck(VL.bind1("5,4") == f54 and VL.p1o.by["2,2"] and VL.p1o.by["2,2"].k == "t" and VL.p1o.by["5,4"] == nil, "re-echange : retour a l'etat de depart")
local sh3; gfx.showmenu = function(m) sh3 = m; return 0 end
VL.p1o_menu(3, 3)
ck(sh3 and sh3:find("Vider ce pad", 1, true) and sh3:find("Echanger avec la case", 1, true), "menu : Vider + Echanger")
VL.p1o_clear_all(); VL.tick(CLOCK)
-- 14) structure du menu : chaque ">" ferme avec un "<" ; les entrees du bas restent au niveau 1
do
  local mm; gfx.showmenu = function(m) mm = m; return 0 end
  VL.p1o_menu(3, 3)
  local depth, top = 0, {}
  for it in (mm .. "|"):gmatch("([^|]*)|") do
    local o = it:sub(1, 1) == ">"; local c = it:sub(1, 1) == "<"
    if depth == 0 and not c then top[#top + 1] = it end
    if o then depth = depth + 1 elseif c then depth = depth - 1 end
  end
  local joined = table.concat(top, "/")
  ck(depth == 0, "menu equilibre (profondeur " .. depth .. ")")
  ck(joined:find("Vider", 1, true) and joined:find("Echanger", 1, true) and joined:find("rush ecrit", 1, true), "entrees de niveau 1 visibles : " .. joined)
end
-- 15) page « Launchpad 1 » du Scenario : un rush pose dans la case (ligne 3, col 4) = pad de la page 1, mode de la case (toggle) respecte
VL.p1o_clear_all(); VL.tick(CLOCK)
EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes\nP\t2\tLaunchpad 1\nL\t84\t5\tt"; EXT[MX .. "rev"] = "7"
for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
local before = VL.bind1("3,4")
ck(VL.pad_label(1, 3, 4) == "MON RUSH", "page Launchpad 1 : pad pose par le Scenario (" .. tostring(VL.pad_label(1, 3, 4)) .. ")")
ck(VL.cell_mode(84) == "t", "mode de la case (toggle) vient du Scenario")
EXT["NowUndo_Scn/mcr"] = ""
VL.on_pad_pressed(3, 4, CLOCK); VL.tick(CLOCK); VL.on_pad_released(3, 4, CLOCK); VL.tick(CLOCK)
ck(mcr():find("^5\t") ~= nil, "appui = rush 5 lance : " .. mcr():gsub("\n", "|"))
-- 10 dec. : TON DERNIER GESTE GAGNE : vider / remplacer un pad qui a aussi une case cachee dans la page Launchpad 1 -> la case est retiree, le pad reste vide
VL.p1o_set("3,4", "x", "-"); for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
ck(VL.pad_label(1, 3, 4) == nil, "vider un pad a case cachee : reste vide (" .. tostring(VL.pad_label(1, 3, 4)) .. ")")
ck(not (EXT[MX .. "set"] or ""):find("\nL\t84\t", 1, true), "la case cachee 84 est retiree du Scenario")
EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes\nP\t2\tLaunchpad 1\nL\t84\t5\tt"; EXT[MX .. "rev"] = "7b"
for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
VL.p1o_set("3,4", "t", "clear", "n", "MON CLEAR"); for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
ck(VL.pad_label(1, 3, 4) == "MON CLEAR", "remplacer un pad a case cachee : ton choix gagne (" .. tostring(VL.pad_label(1, 3, 4)) .. ")")
EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes\nP\t2\tLaunchpad 1\nL\t84\t5\tt"; EXT[MX .. "rev"] = "7c"
VL.p1o_remove("3,4"); VL.p1o_clear_all(); for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes\nP\t2\tLaunchpad 1\nL\t84\t5\tt"; EXT[MX .. "rev"] = "7d"
for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
-- rush retire de la case : le pad d'usine revient
EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes\nP\t2\tLaunchpad 1"; EXT[MX .. "rev"] = "8"
for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
ck(VL.pad_label(1, 3, 4) ~= "MON RUSH", "rush retire de la page Scenario : pad d'usine revenu (" .. tostring(VL.pad_label(1, 3, 4)) .. ")")
-- 16) GATE sur un pad d'usine : action a l'appui ET au relachement ; pad special (Auto) non concerne
VL.p1o_clear_all(); VL.tick(CLOCK)
ck(VL.p1o_gateable(VL.bind1("8,3")) and not VL.p1o_gateable(VL.bind1("5,4")), "gateable : ONE SHOT oui, AUTO non")
VL.p1o_set("8,3", "f", "8,3", "g"); VL.tick(CLOCK)
sent = {}
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK)
local n1 = #sent
VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(n1 >= 1 and #sent >= n1 + 1, "gate d'usine : action a l'appui (" .. n1 .. ") et au relachement (" .. #sent .. ")")
ck(VL.cell_band(1, 8, 3) == "g", "gate d'usine : bandeau GATE affiche")
VL.p1o_clear_all(); VL.tick(CLOCK)
sent = {}
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(#sent == 1, "retour en Normal : 1 seule action (" .. #sent .. ")")
local m4; gfx.showmenu = function(m) m4 = m; return 0 end
VL.p1o_menu(8, 3)
ck(m4 and m4:find("Gate (actif", 1, true), "menu : Gate propose sur un pad d'usine")
-- 17) PAGE 1 maintenue + pad = bascule Toggle <-> Gate
VL.p1o_clear_all(); VL.tick(CLOCK)
VL.on_pad_pressed(5, 9, CLOCK); VL.tick(CLOCK)
sent = {}
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(#sent == 0 and VL.cell_band(1, 8, 3) == "g", "page 1 tenue + ONE SHOT : passe en gate, sans lancer l'action")
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(#sent == 0 and VL.cell_band(1, 8, 3) == nil, "re-bascule : retour normal")
VL.p1o_set("3,3", "t", "rec", "n", "X"); VL.tick(CLOCK)
VL.on_pad_pressed(3, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(3, 3, CLOCK); VL.tick(CLOCK)
ck(VL.cell_band(1, 3, 3) == "g", "page 1 tenue + pad rush : normal -> gate")
VL.on_pad_pressed(3, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(3, 3, CLOCK); VL.tick(CLOCK)
ck(VL.cell_band(1, 3, 3) == "t", "page 1 tenue + pad rush : gate -> toggle")
VL.on_pad_released(5, 9, CLOCK); VL.tick(CLOCK)
sent = {}
VL.on_pad_pressed(8, 3, CLOCK); VL.tick(CLOCK); VL.on_pad_released(8, 3, CLOCK); VL.tick(CLOCK)
ck(#sent == 1, "page 1 relachee : le pad agit de nouveau")
VL.p1o_clear_all(); VL.tick(CLOCK)
-- 18) menu : tous les rushes sont proposes (100 rushes -> 4 groupes de 30 max, aucun cache)
do
  local L = { "P\t1\tRushes" }
  for k = 1, 100 do L[#L + 1] = "M\t" .. k .. "\t255\tR" .. k .. "\trec\t0\t0\t0" end
  EXT[MX .. "set"] = table.concat(L, "\n"); EXT[MX .. "rev"] = "20"
  for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
  local mm; gfx.showmenu = function(m) mm = m; return 0 end
  VL.p1o_menu(3, 3)
  local n = 0; for _ in mm:gmatch("R%d+") do n = n + 1 end
  ck(n == 100 and mm:find("1 - 30", 1, true) and mm:find("91 - 100", 1, true), "menu : 100 rushes proposes (" .. n .. ")")
end
-- 19) glisser-deposer depuis le Scenario sur la page 1 -> case de la page « Launchpad 1 »
do
  EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes\nP\t2\tLaunchpad 1"; EXT[MX .. "rev"] = "30"
  for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
  gfx.clienttoscreen = function(x, y) return x, y end; gfx.w, gfx.h = 800, 800
  EXT["NowUndo_Macros/drop"] = "5\t100\t100\t" .. string.format("%.3f", CLOCK)
  VL.drop_poll(function() return 3, 4 end, 1, 0, 0)
  local got = EXT[MX .. "set"]
  CLOCK = CLOCK + 0.1; VL.tick(CLOCK)
  ck(got and got:match("\nL\t(%d+)\t5") and tonumber(got:match("\nL\t(%d+)\t5")) > 64, "depot page 1 : rush range dans la page Launchpad 1 (" .. tostring(got and got:match("\nL\t[^\n]*")) .. ")")
end
-- 20) depot sans page « Launchpad 1 » : pas d'erreur, diagnostic ecrit
do
  EXT[MX .. "set"] = "M\t5\t16711680\tMON RUSH\trec\t0\t0\t0\nP\t1\tRushes"; EXT[MX .. "rev"] = "40"
  for k = 1, 5 do CLOCK = CLOCK + 0.5; VL.tick(CLOCK) end
  EXT["NowUndo_Macros/drop"] = "5\t100\t100\t" .. string.format("%.3f", CLOCK)
  local okd, err = pcall(VL.drop_poll, function() return 3, 4 end, 1, 0, 0)
  ck(okd, "depot sans page Launchpad 1 : pas d'erreur " .. tostring(err))
  ck(EXT[MX .. "set"]:find("P\t2\tLaunchpad 1", 1, true) and EXT[MX .. "set"]:find("L\t", 1, true), "page Launchpad 1 creee par le Launchpad (P 2) et rush pose : " .. EXT[MX .. "set"]:gsub("\n", "|"):sub(-60))
end
-- 21) case videe : plus de libelle (y compris rangees 5-8 aux libelles codes en dur) ; pad perso sur une case « send » : son propre libelle
VL.p1o_clear_all(); VL.tick(CLOCK)
for _, k in ipairs({ "5,4", "6,4", "6,6", "7,1", "8,6", "8,3" }) do
  local r, c = k:match("^(%d+),(%d+)$"); r, c = tonumber(r), tonumber(c)
  ck(VL.pad_label(1, r, c) ~= nil, "avant : libelle d'usine en " .. k)
  VL.p1o_set(k, "x", "-"); VL.tick(CLOCK)
  ck(VL.pad_label(1, r, c) == nil, "case videe " .. k .. " : plus de libelle (" .. tostring(VL.pad_label(1, r, c)) .. ")")
end
VL.p1o_set("6,6", "t", "rec", "n", "MON REC"); VL.tick(CLOCK)
ck(VL.pad_label(1, 6, 6) == "MON REC", "rush ecrit sur une case aux libelles d'usine : son nom (" .. tostring(VL.pad_label(1, 6, 6)) .. ")")
VL.p1o_clear_all(); VL.tick(CLOCK)
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
