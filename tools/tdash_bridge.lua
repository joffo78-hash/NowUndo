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
-- 9 dec. : OBJETS GLOBAUX (commandes pretes, rushes, commande libre)
local AN = 0; reaper.Main_OnCommand = function(c) if c == 40345 then AN = AN + 1 end end
EXT["NowUndo_Macros/set"] = "NOWUNDO_MACROS 1\nM\t7\t0\tMon, rush\tl1 rec\nM\t8\t0\t\tl2 pitch -12..12\nM\t9\t0\t\taux1 -80db..0DB"
EXT["NowUndo_Macros/rev"] = "r1"
CLOCK = CLOCK + 2; step()
local cat = EXT["nowundo_tw/db_cat"]
check("cat : CLEAR TOUS global", cat:match("B,g_clearall,CLEAR TOUS,0,global,g,") ~= nil, true)
check("cat : page Twister nommee", cat:match("B,g_tw3,TWISTER : VOLUME / FEEDBACK,0,pages,g,") ~= nil, true)
check("cat : rush 7 (virgule du nom otee)", cat:match("B,rush_7,Mon  rush,0,rush,g,ntg") ~= nil, true)
check("cat : rush 9 (unite avant ..) continu = knob", cat:match("K,rush_9,aux1 %-80db%.%.0DB,0,1,0,lin,R:%-80_0_db,") ~= nil, true)
check("cat : rush 8 continu = knob", cat:match("K,rush_8,l2 pitch %-12%.%.12,0,1,0,lin,R:%-12_12_,rush,,g") ~= nil, true)
EXT["NowUndo_Scn/mtx"] = ""; EXT["NowUndo_Scn/mcr"] = ""
EXT["nowundo_tw/db_cmd"] = "@abc;#200:B,s,g_xtpo,1,n;#201:B,s,g_xtpo,0,n"
step()
check("TEMPO x2 -> ligne de rush xtpo (une fois)", (EXT["NowUndo_Scn/mtx"]:gsub("\t[%d%.]+\t", "|")), "xtpo|\tn\n")
EXT["nowundo_tw/db_cmd"] = "@abc;#202:B,s,g_ano,1,n"; step()
check("ALL NOTES OFF = action 40345", AN, 1)
EXT["nowundo_tw/db_cmd"] = "@abc;#203:B,s,rush_7,1,g;#204:B,s,rush_7,0,g"; step()
check("rush 7 en GATE : appui + relachement", (EXT["NowUndo_Scn/mcr"]:gsub("\t[%d%.]+\t", "|")), "7\t|on\tg\t0\n7\t|off\tg\t0\n")
EXT["NowUndo_Scn/mtx"] = ""
EXT["nowundo_tw/db_cmd"] = "@abc;#205:B,s,t:l2%20rec%2C%20l3%20rev,1,t"; step()
check("commande libre decodee", (EXT["NowUndo_Scn/mtx"]:gsub("\t[%d%.]+\t", "|")), "l2 rec, l3 rev|\tt\n")
EXT["nowundo_tw/db_cmd"] = "@abc;#206:V,s,rush_8,0.75"; step()
check("rush continu -> cx_8", EXT["NowUndo_Scn/cx_8"], "0.7500")
EXT["nowundo_vl/active_page"] = "3"; EXT["nowundo_vl/fighter_page"] = "9"; GM[6063] = 1
step()
local G = EXT["nowundo_tw/db_vals"]:match(";(G[^;]*)$") or ""
check("vals G : rush 8 + pages + rangee IN", G, "G,rush_8:0.750,g_inputs:1,g_lp3:1,g_tw9:1,selin:0")
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
EXT["NowUndo_Scn/mtx"] = ""
EXT["nowundo_tw/db_cmd"] = "@abc;#300:V,s,t:pitch%200..12,0.5"; step()
check("knob commande libre -> mtx mode x", (EXT["NowUndo_Scn/mtx"]:gsub("\t[%d%.]+\t", "|", 1)), "pitch 0..12|0.5000\tx\n")
step(); check("valeur republiee (G)", EXT["nowundo_tw/db_vals"]:find("t:pitch%200..12:0.500", 1, true) ~= nil, true)
-- 9 dec. : valeur gardee par looper selectionne (sel = 3 ici)
local function gval(id) return EXT["nowundo_tw/db_vals"]:match(";G[^;]*," .. id:gsub("%p", "%%%0") .. ":([%d%.]+)") end
EXT["nowundo_tw/db_cmd"] = "@abc;#301:V,s,rush_9,0.25"; step()
EXT["nowundo_vl/sel_looper"] = "5"; step()
check("sel 5 : commande libre pas reglee ici", gval("t:pitch%200..12"), nil)
check("sel 5 : rush 9 pas regle ici", gval("rush_9"), nil)
check("sel 5 : rush 8 (vise l2) garde sa valeur", gval("rush_8"), "0.750")
EXT["nowundo_tw/db_cmd"] = "@abc;#302:V,s,t:pitch%200..12,0.9"; step()
check("sel 5 : nouvelle valeur", gval("t:pitch%200..12"), "0.900")
EXT["nowundo_vl/sel_looper"] = "3"; step()
check("retour sel 3 : commande libre retrouvee", gval("t:pitch%200..12"), "0.500")
check("retour sel 3 : rush 9 retrouve", gval("rush_9"), "0.250")
EXT["nowundo_tw/db_cmd"] = "@abc;#303:V,s,t:l4%20pitch%200..12,0.3"; step()
EXT["nowundo_vl/sel_looper"] = "6"; step()
check("texte qui vise l4 : meme valeur partout", gval("t:l4%20pitch%200..12"), "0.300")
EXT["nowundo_vl/sel_looper"] = "3"
-- 9 dec. : MIDI Learn depuis le Dashboard
EXT["nowundo_tw/db_cmd"] = "@abc;#400:L,s,out_vol,k,,Volume%20(s%C3%A9lection)"; step()
check("L -> demande au MIDI Learn", (EXT["NowUndo_MIDILearn/db_learn"]:gsub("\t[%d%.]+$", "")), "s~out_vol~k\ts\tout_vol\tk\t\tVolume (sélection)")
EXT["nowundo_tw/db_cmd"] = "@abc;#401:L,-"; step()
check("L,- = annuler", EXT["NowUndo_MIDILearn/db_learn"], "")
for k = 0, 7 do GM[1000 + k * 600 + 180] = 0 end
EXT["nowundo_tw/db_midi"] = "N,3,out_vol,0.2\nN,3,out_vol,0.5\n"; step()
check("knob joue par MIDI (dernier, plage 0..2)", GM[b3 + 180] .. "/" .. GM[b3 + 181], "22/1")
check("file videe", EXT["nowundo_tw/db_midi"], "")
EXT["NowUndo_Scn/mtx"] = ""
EXT["nowundo_tw/db_midi"] = "N,s,t:pitch%200..12,0.25\n"; step()
check("commande libre jouee par MIDI", (EXT["NowUndo_Scn/mtx"]:gsub("\t[%d%.]+\t", "|", 1)), "pitch 0..12|0.2500\tx\n")
GM[b3 + 48] = 0
EXT["nowundo_tw/db_midi"] = "B,3,rec,1,n\n"; step()
check("bouton joue par MIDI", GM[b3 + 48], 1)
EXT["NowUndo_MIDILearn/hb"] = tostring(CLOCK); EXT["NowUndo_MIDILearn/db_maps"] = "|3~rec~n=Note ch1 n60"; step()
check("etat pour la page", EXT["nowundo_tw/db_mmap"], "1||3~rec~n=Note ch1 n60")
GM[b3 + 2] = 1                                         -- L3 en REC
EXT["NowUndo_MIDILearn/db_maps"] = "|3~rec~n=Note ch1 n60|3~stop_play~n=Note ch1 n61|s~t:pitch%200..12~k=CC ch1 #22|s~g_lp3~n=Note ch1 n62"
step()
check("retour calcule par le pont", EXT["NowUndo_MIDILearn/db_fb"], "3~rec~n=127|3~stop_play~n=0|s~t:pitch%200..12~k=32|s~g_lp3~n=127")
GM[b3 + 2] = 2; step()
check("retour : REC fini, PLAY allume", EXT["NowUndo_MIDILearn/db_fb"]:match("^[^|]*|[^|]*"), "3~rec~n=0|3~stop_play~n=127")
CLOCK = CLOCK + 5; step()
check("MIDI Learn arrete", EXT["nowundo_tw/db_mmap"]:sub(1, 1), "0")
EXT["NowUndo_Scn/mtx_err"] = "blabla\t[blabla] mot inconnu : blabla\t123.456"; step()
check("erreur publiee pour la page", EXT["nowundo_tw/db_err"], "123.456 « blabla » : [blabla] mot inconnu : blabla")
-- 9 dec. : knob « envoi aux » = VRAI niveau publie par le Launchpad (suit un « all aux cut »)
GM[6099] = 4
EXT["nowundo_vl/sel_looper"] = "6"
GM[6100 + 5 * 8 + 1] = 10 ^ (-12 / 20)                    -- L6 aux2 ouvert a -12 dB
DB.lay = "#2|Page 1~knob,0,0,6,8,t:aux2%20-80db..0db,s,,;knob,6,0,6,8,t:l6%20aux2%200..1,s,,;btn,0,8,4,4,t:aux2%20-80db..0db,s,,"
step()
local function gv(id) return EXT["nowundo_tw/db_vals"]:match(";G[^;]*," .. id:gsub("%p", "%%%0") .. ":([%d%.]+)") end
local p12 = ((10 ^ (-12 / 20)) ^ (1 / 3) - (10 ^ (-80 / 20)) ^ (1 / 3)) / (1 - (10 ^ (-80 / 20)) ^ (1 / 3))
check("aux2 ouvert -12 dB : position", gv("t:aux2%20-80db..0db"), string.format("%.3f", p12))
check("l6 aux2 0..1 : niveau lineaire", gv("t:l6%20aux2%200..1"), string.format("%.3f", 10 ^ (-12 / 20)))
DB.lay = DB.lay .. ";knob,0,12,6,8,t:aux%202%20-80db..0db,s,,"; step()
check("« aux 2 » (espace) lu aussi", gv("t:aux%202%20-80db..0db"), string.format("%.3f", p12))
GM[6100 + 5 * 8 + 1] = -(10 ^ (-12 / 20)); step()        -- aux cut : ferme
check("aux cut : knob en bas", gv("t:aux2%20-80db..0db"), "0.000")
-- 9 dec. (soir) : allumage par regle d'un bouton de rush / commande ecrite (9e champ de l'objet) -> retour MIDI = etat reel du looper
DB.lay = "#2|Page 1~btn,0,0,4,4,t:l3%20rec,s,,REC,rec;btn,4,0,4,4,rush_7,s,,AR,auto;btn,8,0,4,4,t:clear,s,,CL,"; step()
EXT["NowUndo_MIDILearn/hb"] = tostring(CLOCK); EXT["NowUndo_MIDILearn/db_maps"] = "|3~t:l3%20rec~n=Note ch1 n70|3~rush_7~n=Note ch1 n71|3~t:clear~n=Note ch1 n72"
GM[b3 + 2] = 1; GM[b3 + 43] = 0; step()
check("regle rec : REC en cours = 127, auto = 0, sans regle = rien", EXT["NowUndo_MIDILearn/db_fb"], "3~t:l3%20rec~n=127|3~rush_7~n=0")
GM[b3 + 2] = 2; GM[b3 + 43] = 1; step()
check("regle rec : fini = 0 ; regle auto : allume = 127", EXT["NowUndo_MIDILearn/db_fb"], "3~t:l3%20rec~n=0|3~rush_7~n=127")
EXT["nowundo_vl/sel_looper"] = "3"
-- 10 dec. : Pitch -1 + Pitch +1 tenus ensemble = pitch a 0 ; Speed -1 oct + +1 oct = vitesse a 1
EXT["nowundo_vl/sel_looper"] = "3"; GM[b3 + 48] = 0; GM[b3 + 180] = 0
EXT["nowundo_tw/db_cmd"] = "@abc;#500:B,s,pitch_m1,1,n"; step()
check("pitch -1 seul : cmd 21", GM[b3 + 48] .. "/" .. GM[b3 + 49], "21/-1")
GM[b3 + 48] = 0
EXT["nowundo_tw/db_cmd"] = "@abc;#501:B,s,pitch_p1,1,n"; step()
check("pitch -1 + +1 : reset (param 4 = 0, pas de cmd)", GM[b3 + 180] .. "/" .. GM[b3 + 181] .. "/" .. GM[b3 + 48], "4/0/0")
EXT["nowundo_tw/db_cmd"] = "@abc;#502:B,s,pitch_m1,0,n"; step()
EXT["nowundo_tw/db_cmd"] = "@abc;#503:B,s,pitch_p1,0,n"; step()
GM[b3 + 180] = 0
EXT["nowundo_tw/db_cmd"] = "@abc;#504:B,s,pitch_p1,1,n"; step()
check("apres relachement : +1 seul = cmd 21", GM[b3 + 48] .. "/" .. GM[b3 + 49], "21/1")
EXT["nowundo_tw/db_cmd"] = "@abc;#505:B,s,pitch_p1,0,n"; step()
EXT["nowundo_tw/db_cmd"] = "@abc;#506:B,s,speed_m,1,n"; step()
EXT["nowundo_tw/db_cmd"] = "@abc;#507:B,s,speed_p,1,n"; step()
check("speed -1 oct + +1 oct : reset (param 3 = 1)", GM[b3 + 180] .. "/" .. GM[b3 + 181], "3/1")
EXT["nowundo_tw/db_cmd"] = "@abc;#508:B,s,speed_m,0,n"; step()
EXT["nowundo_tw/db_cmd"] = "@abc;#509:B,s,speed_p,0,n"; step()
-- 10 dec. : actions en attente (Action Quantize) : G contient qa<looper>:<masque>
GM[127100 + 2] = 3; step()
check("G : qa3:3 (actions en attente de L3)", (EXT["nowundo_tw/db_vals"]:match(";(G[^;]*)$") or ""):match("qa3:3") or "", "qa3:3")
GM[127100 + 2] = 0; step()
check("G : plus de qa3", (EXT["nowundo_tw/db_vals"]:match(";(G[^;]*)$") or ""):match("qa3") or "", "")
-- 10 dec. : EXCLU global : 1 appui = exclu, 2 appuis rapides = sexclu
EXT["NowUndo_Scn/mtx"] = ""
EXT["nowundo_tw/db_cmd"] = "@abc;#600:B,s,g_exclu,1,n"; step(0.05)
check("g_exclu 1 appui = exclu", (EXT["NowUndo_Scn/mtx"] or ""):match("^[^\t]+"), "exclu")
EXT["nowundo_tw/db_cmd"] = "@abc;#601:B,s,g_exclu,0,n"; step(0.05)
EXT["nowundo_tw/db_cmd"] = "@abc;#602:B,s,g_exclu,1,n"; step(0.05)
check("g_exclu 2e appui rapide = sexclu", (EXT["NowUndo_Scn/mtx"] or ""):match("sexclu") or "", "sexclu")
EXT["NowUndo_Scn/mtx"] = ""
step(0.6); EXT["nowundo_tw/db_cmd"] = "@abc;#603:B,s,g_exclu,0,n"; step(0.05); EXT["nowundo_tw/db_cmd"] = "@abc;#604:B,s,g_exclu,1,n"; step(0.05)
check("g_exclu : appui isole apres une pause = exclu", (EXT["NowUndo_Scn/mtx"] or ""):match("^[^\t]+"), "exclu")
-- 10 dec. : double CLEAR = clear de tous ; REC en mode EXCLU passe par le Launchpad
EXT["NowUndo_Scn/mtx"] = ""; step(0.6)
EXT["nowundo_tw/db_cmd"] = "@abc;#700:B,s,clear,1,n"; step(0.05)
check("clear 1 appui : rien d'autre que le clear de la cible", EXT["NowUndo_Scn/mtx"] or "", "")
EXT["nowundo_tw/db_cmd"] = "@abc;#701:B,s,clear,0,n"; step(0.05)
EXT["nowundo_tw/db_cmd"] = "@abc;#702:B,s,clear,1,n"; step(0.05)
check("double clear = clearall", (EXT["NowUndo_Scn/mtx"] or ""):match("^[^\t]+"), "clearall")
EXT["nowundo_tw/db_cmd"] = "@abc;#703:B,s,clear,0,n"; step(0.6)
EXT["nowundo_vl/excl_state"] = "1"; EXT["NowUndo_VLcmd/q"] = ""
for i = 0, 7 do GM[1000 + i * 600 + 48] = 0 end
EXT["nowundo_tw/db_cmd"] = "@abc;#704:B,s,rec,1,n"; step(0.05)
check("REC en mode EXCLU : commande dashrec envoyee au Launchpad", (EXT["NowUndo_VLcmd/q"] or ""):match("dashrec_%d+") or "", "dashrec_0")
local anycmd = 0; for i = 0, 7 do anycmd = anycmd + (GM[1000 + i * 600 + 48] or 0) end
check("REC en mode EXCLU : pas d'ecriture directe sur le looper", anycmd, 0)
EXT["nowundo_vl/excl_state"] = ""
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
do local f = io.open("/tmp/dbcat.txt", "w"); f:write(EXT["nowundo_tw/db_cat"]); f:close() end   -- pour tools/tdash.js et tdash_glob.js
