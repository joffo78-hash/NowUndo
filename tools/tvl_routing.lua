-- 9 dec. : miroir ROUTING (Virtual_Launchpad_routing.lua) : pages 2 et 3 empilees, page jamais changee, clic = bon pad.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/tvl_routing.lua x
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
EXT = { ["nowundo_vl/core_path"] = "virtuallaunchpad_main.lua", ["nowundo_vl/active_page"] = "1" }; GM = {}; CLOCK = 100; DEFER = nil
TITLES = {}
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 0 end, defer = function(f) DEFER = f end, atexit = function() end,
  ShowConsoleMsg = function() end, ShowMessageBox = function(m) print("MSG", m) end, file_exists = function() return false end,
  EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 400, h = 760, mouse_x = 0, mouse_y = 0, mouse_cap = 0, x = 0, y = 0,
  getchar = function() return 0 end, dock = function() return 0, 0, 0, 0, 0 end,
  measurestr = function(t) return 6 * #tostring(t), 10 end,
  drawstr = function(t) TITLES[#TITLES + 1] = t end }, { __index = function() return function() return 0 end end })
dofile("Virtual_Launchpad_routing.lua")
local function step() CLOCK = CLOCK + 0.03; local f = DEFER; DEFER = nil; if f then f() end end
step(); step()
local tt = table.concat(TITLES, "|")
ck(tt:find("ROUTING IN", 1, true) and tt:find("ROUTING LOOPERS", 1, true) and not tt:find("MAIN", 1, true) and not tt:find("RUSHES", 1, true), "affiche pages 2 et 3 seulement (noms)")
-- geometrie (meme calcul que le script)
local s = math.max(0.35, math.min(math.min(400 / (10 * 2 + 40 * 8), 760 / (10 + 2 * (22 + 40 * 8) + 10 + 10 + 36)), 2.4))
local CELL, GAP, TITLE, MARGIN = 40 * s, 10 * s, 22 * s, 10 * s
local ox, oy = (400 - CELL * 8) * 0.5, MARGIN + TITLE
local function click(pi, row, col)
  local gy = oy + (pi - 1) * (CELL * 8 + GAP + TITLE)
  gfx.mouse_x, gfx.mouse_y = ox + (col - 0.5) * CELL, gy + (row - 0.5) * CELL
  gfx.mouse_cap = 1; step(); gfx.mouse_cap = 0; step(); step()
end
-- trouver le module VL charge (global via package ? non : on lit l'etat publie)
local function routing() local st = EXT["nowundo_vl/state"] or ""; return st end
local before = routing()
EXT["nowundo_vl/active_page"] = "4"; step()
TITLES = {}; step(); tt = table.concat(TITLES, "|")
ck(tt:find("ROUTING IN", 1, true) and tt:find("ROUTING LOOPERS", 1, true), "Launchpad en page 4 : le miroir reste sur 2 et 3")
click(2, 3, 5)   -- page 3 (grille du bas), ligne 3, colonne 5 = L3 -> L5 (9 dec. : comme la page 2, ligne = source)
local after = routing()
local function ll(a, b) local f = load("return " .. routing(), "s", "t", {}); local t = f and f(); return t and t.routing and t.routing.l_l[a][b] end
local function il(a, b) local f = load("return " .. routing(), "s", "t", {}); local t = f and f(); return t and t.routing and t.routing.in_l[a][b] end
ck(ll(3, 5) == true and ll(5, 3) ~= true, "ligne 3 / colonne 5 = L3 -> L5 (ligne = source, comme la page 2)")
ck(after ~= before, "clic dans la grille du bas : l'etat partage change (patch)")
ck(EXT["nowundo_vl/active_page"] == "4", "la page du Launchpad n'a pas bouge (" .. tostring(EXT["nowundo_vl/active_page"]) .. ")")
click(2, 3, 5)
ck(routing() == before, "2e clic : patch defait (meme pad)")
click(1, 2, 4)   -- page 2 (grille du haut)
ck(routing() ~= before, "clic dans la grille du haut : patch")
ck(il(2, 4) == true, "c'est bien IN 2 / L4 qui s'est allume")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
