-- Banc du pont Dashboard (NowUndo_Twister_Web.lua). Usage :
-- python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open('tools/tdash_bridge.lua').read())"
GM, EXT, PEXT, CLOCK, LOOPF = {}, {}, {}, 100.0, nil
reaper = {
  gmem_attach = function() end,
  gmem_read = function(a) return GM[a] or 0 end,
  gmem_write = function(a, v) GM[a] = v end,
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end,
  SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  GetProjExtState = function(p, s, k) local v = PEXT[s .. "/" .. k]; return v and 1 or 0, v or "" end,
  SetProjExtState = function(p, s, k, v) PEXT[s .. "/" .. k] = v end,
  time_precise = function() return CLOCK end,
  defer = function(f) LOOPF = f end,
  ShowConsoleMsg = function() end,
  EnumProjects = function() return "P1" end,
  GetProjectName = function() return "proj.rpp" end,
  GetResourcePath = function() return "/tmp/dbres" end,
}
os.execute("mkdir -p /tmp/dbres/Data && rm -f /tmp/dbres/Data/NowUndo_Dashboard_model.txt")
DB_TEST = {}
dofile("NowUndo/Scripts/V3.21/NowUndo_Twister_Web.lua")
local DB = DB_TEST.DB
local fails, n = 0, 0
local function check(name, got, want)
  n = n + 1
  local ok = tostring(got) == tostring(want)
  if not ok then fails = fails + 1 end
  print((ok and "OK   " or "FAIL ") .. name .. " = " .. tostring(got) .. (ok and "" or ("  (attendu " .. tostring(want) .. ")")))
end
-- 8 loopers vivants, partie 1, boucles de 48000
for i = 0, 7 do GM[1000 + i * 600] = 1; GM[130 + i] = CLOCK; GM[1000 + i * 600 + 42] = 1; GM[1000 + i * 600 + 46] = 48000; GM[1000 + i * 600 + 45] = 48000 end
EXT["nowundo_vl/sel_looper"] = "3"
local function step(dt) CLOCK = CLOCK + (dt or 0.1); for i = 0, 7 do GM[130 + i] = CLOCK end; LOOPF() end
step()
check("disposition d'usine publiee", EXT["nowundo_tw/db_layout"]:sub(1, 7), "Page 1~")
check("catalogue publie (Volume)", (EXT["nowundo_tw/db_cat"] or ""):match("K,out_vol,Volume") ~= nil, true)
check("valeurs publiees (sel 3)", (EXT["nowundo_tw/db_vals"] or ""):match("^3,0;") ~= nil, true)
-- reglage sur la selection
EXT["nowundo_tw/db_cmd"] = "@abc;#1:V,s,feedback,0.5"
step()
local b3 = 1000 + 2 * 600
check("feedback L3 (boite +180)", GM[b3 + 180] .. "/" .. GM[b3 + 181], "19/0.5")
check("accuse", EXT["nowundo_tw/db_ack"], "abc:1")
step()
check("meme commande pas rejouee", GM[b3 + 181], 0.5)
-- groupe : L1 et L2 dans le groupe 2, cible L1 -> L1 + L2
GM[6001] = 2; GM[6002] = 2
for k = 0, 7 do GM[1000 + k * 600 + 180] = 0 end
EXT["nowundo_tw/db_cmd"] = "@abc;#1:V,s,feedback,0.5;#2:V,1,out_vol,1.5"
step()
check("Volume L1 (groupe)", GM[1000 + 181], 1.5)
check("Volume L2 (groupe)", GM[1600 + 181], 1.5)
check("L3 pas touche", GM[b3 + 181], 0.5)
-- 2 reglages a la suite sur le meme looper = 2 boites
EXT["nowundo_tw/db_cmd"] = "@abc;#3:V,5,pitch,7;#4:V,5,speed,2"
step()
local b5 = 1000 + 4 * 600
check("pitch L5 boite 1", GM[b5 + 180] .. "/" .. GM[b5 + 181], "4/7")
check("speed L5 boite 2", GM[b5 + 195] .. "/" .. GM[b5 + 196], "3/2")
-- In / Out autonomes
EXT["nowundo_tw/db_cmd"] = "@abc;#5:V,4,in,0.25"
step()
local b4 = 1000 + 3 * 600
check("In L4 = commande 1", GM[b4 + 160] .. "/" .. GM[b4 + 161], "1/12000.0")
EXT["nowundo_tw/db_cmd"] = "@abc;#6:V,4,out,0.5"
step()
check("Out L4 = commande 2", GM[b4 + 160] .. "/" .. GM[b4 + 162], "2/24000.0")

-- boutons : REC sur la selection + heure d'appui
EXT["nowundo_tw/db_cmd"] = "@abc;#7:B,s,rec,1,n"
step()
check("REC L3", GM[b3 + 48], 1)
check("heure d'appui 951", GM[951], b3 + 48)
GM[b3 + 48] = 0
EXT["nowundo_tw/db_cmd"] = "@abc;#8:B,s,rec,0,n"
step()
check("relachement normal = rien", GM[b3 + 48], 0)
-- gate Beat Repeat : appui -> cmd 33, relachement avec BR allume -> cmd 33
EXT["nowundo_tw/db_cmd"] = "@abc;#9:B,s,beat_rep,1,g"
step()
check("BR gate appui", GM[b3 + 48], 33)
GM[b3 + 48] = 0; GM[b3 + 189] = 1
EXT["nowundo_tw/db_cmd"] = "@abc;#10:B,s,beat_rep,1,g"
step()
check("BR deja allume : appui ne rebascule pas", GM[b3 + 48], 0)
EXT["nowundo_tw/db_cmd"] = "@abc;#11:B,s,beat_rep,0,g"
step()
check("BR gate relachement", GM[b3 + 48], 33)
-- mute gate = arg 1 / 2
GM[b3 + 48] = 0
EXT["nowundo_tw/db_cmd"] = "@abc;#12:B,s,mute,1,g"
step()
check("mute gate appui (arg 1)", GM[b3 + 48] .. "/" .. GM[b3 + 49], "37/1")
-- tous : looper mort ignore
GM[130 + 7] = 0
for k = 0, 7 do GM[1000 + k * 600 + 48] = 0 end
EXT["nowundo_tw/db_cmd"] = "@abc;#13:B,a,stop_play,1,n"
CLOCK = CLOCK + 0.1; for i = 0, 6 do GM[130 + i] = CLOCK end; LOOPF()
local cnt = 0; for k = 0, 7 do if GM[1000 + k * 600 + 48] == 3 then cnt = cnt + 1 end end
check("tous = 7 loopers vivants", cnt, 7)
-- sauvegarde dans le projet + rev
local rev0 = EXT["nowundo_tw/db_rev"]
EXT["nowundo_tw/db_save"] = "Ma page~knob,0,0,4,5,pitch,2,,Pitch L2"
step()
check("disposition dans le projet", PEXT["Dripsody_Dash/layout"], "Ma page~knob,0,0,4,5,pitch,2,,Pitch L2")
check("db_save vide", EXT["nowundo_tw/db_save"], "")
check("rev change", EXT["nowundo_tw/db_rev"] ~= rev0, true)
-- modele
EXT["nowundo_tw/db_cmd"] = "@abc;#14:M"
step()
local f = io.open("/tmp/dbres/Data/NowUndo_Dashboard_model.txt"); local m = f and f:read("a"); if f then f:close() end
check("modele ecrit", m, "Ma page~knob,0,0,4,5,pitch,2,,Pitch L2")
-- nouveau projet sans disposition -> modele
PEXT = {}
reaper.EnumProjects = function() return "P2" end
CLOCK = CLOCK + 2; step()
check("projet neuf = modele", EXT["nowundo_tw/db_layout"], "Ma page~knob,0,0,4,5,pitch,2,,Pitch L2")
local v = EXT["nowundo_tw/db_vals"]
check("vals : L1 groupe 2 publie", v:match(";1,1,%d+,%d+,2,") ~= nil, true)
-- 30 nov. : mode Width (gmem 6070 + L, publie par le Twister) = In et Out AIMANTES
local b4 = 1000 + 3 * 600; GM[6074] = 1; GM[b4 + 44] = 0; GM[b4 + 45] = 12000
EXT["nowundo_tw/db_cmd"] = "@abc;#91:V,4,in,0.25"
step()
check("Width : In L4 = commande 5 (fenetre decalee)", GM[b4 + 160] .. "/" .. GM[b4 + 161], "5/12000.0")
GM[b4 + 44] = 12000
EXT["nowundo_tw/db_cmd"] = "@abc;#92:V,4,out,0.5"
step()
check("Width : knob Out L4 = largeur (commande 3)", GM[b4 + 160] .. "/" .. GM[b4 + 162], "3/24000.0")
step(); check("Width : drapeau 128 publie", (tonumber(EXT["nowundo_tw/db_vals"]:match(";4,%d+,%d+,(%d+),")) or 0) & 128, 128)
EXT["nowundo_tw/db_cmd"] = "@abc;#93:B,4,io_mode,1,n"
step()
check("bouton OUT / WIDTH : L4 repasse en Out", GM[6074], 0)
EXT["nowundo_tw/db_cmd"] = "@abc;#94:V,4,in,0.1"
step()
check("Out : In L4 = commande 1", GM[b4 + 160], 1)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
