-- 9 dec. : mode mside cote Launchpad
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
-- 9 dec. : mode mside cote Launchpad (VL.mod_cmd) avec un module de modulation simule
-- 9 dec. : rush exclu cote Launchpad
local function cmd(n) EXT["NowUndo_VLcmd/q"] = string.format("%s\t%.3f\n", n, reaper.time_precise()); VL.ext_cmd_poll() end
cmd("sel_in_4"); ck(VL.sel_in() == 4, "sel_in_4 : entree 4")
cmd("sel_l_6"); ck(S.sel_looper == 6, "sel_l_6 : looper 6 (" .. tostring(S.sel_looper) .. ")")
cmd("sel_in_2"); ck(S.top_in == false and VL.sel_in() == 2, "entree choisie : rangee du haut inchangee")
-- pad de rush "in3" (page 4, case 1,1 de la page a) = comme la rangee du haut en mode ENTREES
EXT[MX .. "set"] = "M\t1\t255\tENT3\tin3\t0\t0\t0\nM\t2\t255\tENT4\tin4\t0\t0\t0\nL\t1\t1\nL\t2\t2\nP\t1\tRushes"; EXT[MX .. "rev"] = "7"
S.top_in = false
VL.set_page(4); VL.set_layer("rp1")
for k = 1, 5 do tick() end
local muted
VL.set_input_mute = function(k, m) muted = k .. m end
VL.on_pad_pressed(1, 1, CLOCK); tick()
ck(S.top_in == false, "pad in3 : la rangee du haut ne bascule PAS")
ck(VL.sel_in() == 3, "pad in3 : entree 3 selectionnee (" .. VL.sel_in() .. ")")
local _, md = VL.in_top_led(3); ck(md == "on", "pad in3 allume (" .. md .. ")")
local _, md4 = VL.in_top_led(4); ck(md4 == "idle", "pad in4 eteint (" .. md4 .. ")")
CLOCK = CLOCK + 1.2; tick()
ck(muted == "3tog", "appui long : in mute bascule (" .. tostring(muted) .. ")")
VL.on_pad_released(1, 1, CLOCK); tick()
VL.on_pad_pressed(1, 2, CLOCK); tick(); VL.on_pad_released(1, 2, CLOCK + 0.05); tick()
ck(VL.sel_in() == 4, "pad in4 : entree 4 (" .. VL.sel_in() .. ")")
VL.on_pad_pressed(1, 2, CLOCK + 0.5); tick(); VL.on_pad_released(1, 2, CLOCK + 0.55); tick()
ck(S.kb_off == true, "re-tap sur l'entree choisie : plus d'entree jouee (comme la rangee du haut)")
local fr = VL.build_frame()
ck(fr["1,1"] and fr["1,1"][1] ~= 255, "LED du pad = couleur de la rangee d'entrees (" .. tostring(fr["1,1"] and fr["1,1"][1]) .. ")")
cmd("sel_l_2"); local _, md3 = VL.in_top_led(3); ck(md3 == "idle", "looper choisi : pad in3 attenue, pas allume (" .. md3 .. ")")
EXT[MX .. "set"] = "M\t1\t255\tL3\tl3\t0\t0\t0\nL\t1\t1\nP\t1\tRushes"; EXT[MX .. "rev"] = "8"
CLOCK = CLOCK + 5; for k = 1, 5 do tick() end
VL.select_input(3); local f2 = VL.build_frame(); ck(f2["1,1"][2] == "idle", "pad l3 attenue quand une entree est choisie (" .. tostring(f2["1,1"][2]) .. ")")
VL.select_looper(2); f2 = VL.build_frame(); ck(f2["1,1"][2] == "idle", "pad l3 (looper 2 choisi) : attenue (" .. tostring(f2["1,1"][2]) .. ")")
VL.select_looper(3); f2 = VL.build_frame(); ck(f2["1,1"][2] == "on", "pad l3 allume quand le looper 3 est choisi (" .. tostring(f2["1,1"][2]) .. ")")
-- depart "neuf" : entree 1 choisie par defaut, looper 1 selectionne
VL.sel_kind = nil; S.top_in = false; S.kb_off = false; VL.select_looper(1); VL.sel_kind = nil
EXT[MX .. "set"] = "M\t1\t255\tENT1\tin1\t0\t0\t0\nL\t1\t1\nP\t1\tRushes"; EXT[MX .. "rev"] = "20"
CLOCK = CLOCK + 5; for k = 1, 5 do tick() end
VL.on_pad_pressed(1, 1, CLOCK); tick(); VL.on_pad_released(1, 1, CLOCK + 0.05); tick()
local fr3 = VL.build_frame()
ck(S.kb_off == false and VL.sel_kind == "in", "1er appui sur in1 (deja 'choisie' par defaut) : elle est CHOISIE, pas coupee")
ck(fr3["1,1"][2] == "on", "pad in1 allume (" .. tostring(fr3["1,1"][2]) .. ")")
ck(fr3["0,1"][2] ~= "on" and fr3["0,1"][2] ~= "cursor" and fr3["0,1"][2] ~= "member_cursor", "rangee du haut : plus de looper selectionne (" .. tostring(fr3["0,1"][2]) .. ")")
VL.select_looper(2); fr3 = VL.build_frame()
ck(fr3["1,1"][2] == "idle" and fr3["0,2"][2] == "on", "looper 2 choisi : in1 attenue, looper 2 allume")
local om2 = VL.macro_at; VL.macro_at = function() return { text = "go tmod" } end
ck(VL.popt_eff(9999, "long") == "mp", "pad go tmod : appui long = mp (" .. VL.popt_eff(9999, "long") .. ")")
VL.macro_at = function() return { text = "go tmod" } end; VL.popt_set(9999, "long", "l1 rev"); ck(VL.popt_eff(9999, "long") == "l1 rev", "appui long defini par l'utilisateur : prioritaire")
VL.popt_set(9999, "long", ""); VL.macro_at = om2
-- pad « inhib » en mode NORMAL : allume seulement si l'inhibe groupe est actif
EXT[MX .. "set"] = "M\t1\t255\tINH\tinhib\t1\t0\t0\nL\t1\t1\nP\t1\tRushes"; EXT[MX .. "rev"] = "30"
CLOCK = CLOCK + 5; for k = 1, 5 do tick() end
EXT["nowundo_vl/group_inhibit_ml"] = "0"; local fi = VL.build_frame(); ck(fi["1,1"][2] == "idle", "pad inhib, inhibe OFF : attenue (" .. tostring(fi["1,1"][2]) .. ")")
EXT["nowundo_vl/group_inhibit_ml"] = "1"; fi = VL.build_frame(); ck(fi["1,1"][2] == "on", "pad inhib, inhibe ON : allume (" .. tostring(fi["1,1"][2]) .. ")")
-- pads mside / mlfo en mode NORMAL : suivent l'etat publie par le Scenario (ExtState NowUndo_Macros/on)
EXT[MX .. "set"] = "M\t1\t255\tSIDE\tmside\t0\t0\t0\nM\t2\t255\tLFO\tmlfo 2hz\t0\t0\t0\nL\t1\t1\tn\nL\t2\t2\tn\nP\t1\tRushes"; EXT[MX .. "rev"] = "31"
EXT[MX .. "on"] = ""; CLOCK = CLOCK + 5; for k = 1, 5 do tick() end
local fm = VL.build_frame(); ck(fm["1,1"][2] == "idle" and fm["1,2"][2] == "idle", "mside / mlfo normaux, rien de module : attenues (" .. tostring(fm["1,1"][2]) .. "," .. tostring(fm["1,2"][2]) .. ")")
-- mside / mlfo : etat lu directement (mod_state / mside_armed), meme sans liste du Scenario
EXT[MX .. "on"] = ""; EXT["nowundo_vl/mod_state"] = ""; EXT["nowundo_vl/mside_armed"] = ""
fm = VL.build_frame(); ck(fm["1,1"][2] == "idle", "mside : rien : attenue")
EXT["nowundo_vl/mside_armed"] = "l1"; fm = VL.build_frame(); ck(fm["1,1"][2] == "on", "mside ARME : allume direct (" .. tostring(fm["1,1"][2]) .. ")")
EXT["nowundo_vl/mside_armed"] = ""; EXT["nowundo_vl/mod_state"] = "side"; fm = VL.build_frame(); ck(fm["1,1"][2] == "on" and fm["1,2"][2] == "idle", "side-chain pose : mside allume, mlfo attenue")
EXT["nowundo_vl/mod_state"] = "lfo"; fm = VL.build_frame(); ck(fm["1,2"][2] == "on" and fm["1,1"][2] == "idle", "LFO pose : mlfo allume, mside attenue")
-- reglage touche SANS modulation, mais une modulation side-chain est selectionnee : le pad mside reste allume
EXT["nowundo_vl/mod_state"] = ""; EXT["nowundo_vl/mod_selkind"] = "side"; EXT["nowundo_vl/mside_armed"] = ""
fm = VL.build_frame(); ck(fm["1,1"][2] == "on" and fm["1,2"][2] == "idle", "autre reglage touche : mside reste allume (modulation selectionnee) (" .. tostring(fm["1,1"][2]) .. ")")
EXT["nowundo_vl/mod_selkind"] = ""
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
