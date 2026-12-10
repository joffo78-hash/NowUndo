-- 8 dec. : appui long FX SLOT (D5-D8) / SEND (C5-C8) = editeur d'effet + Twister page 11 ; fermeture = page d'avant.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tfxedit.lua').read())"
--         (ou : lua5.4 -e "arg_path='virtuallaunchpad_main.lua'" ../../../tools/tfxedit.lua)
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
local TR, FLOAT = {}, {}
for n = 1, 25 do TR[n] = { n = n, guid = "{T" .. n .. "}", sends = {}, info = { B_MAINSEND = 1 }, str = {}, fx = {} } end
local function F(name, guid, kids) return { name = name, guid = guid, en = true, kids = kids } end
-- looper 1 (piste 11) : JSFX looper + 2 containers d'effets (slot 1 = ReaEQ, slot 2 = ReaDelay)
TR[11].fx = { F("JS: NowUndo looper", "{NU}"), F("Container", "{C1}", { F("VST: ReaEQ", "{EQ}") }), F("Container", "{C2}", { F("VST: ReaDelay", "{DL}") }) }
TR[20].fx = { F("VST: ReaVerbate", "{RV}") }                                 -- aux 1 (send 1)
-- 9 dec. : IN3 (piste 4) : container d'instrument = tap + synthe, puis un slot d'effet
TR[4].fx = { F("Container", "{CI}", { F("JS: NU_MidiTap", "{TAP}"), F("VSTi: Synth (Vendor)", "{SY}") }), F("Container", "{C3}", { F("VST: ReaEQ", "{EQ3}") }) }
local function resolve(tr, a)                                              -- adresse -> objet effet (1er niveau ou container)
  if a < 0x2000000 then return tr.fx[a + 1] end
  local r = a - 0x2000000
  local cnt = #tr.fx + 1
  local cidx, n = (r % cnt) - 1, math.floor(r / cnt) - 1
  local c = tr.fx[cidx + 1]
  return c and c.kids and c.kids[n + 1]
end
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 25 end, GetTrack = function(_, i) return TR[i + 1] end,
  GetTrackName = function(tr) return true, "T" .. tr.n end, GetTrackGUID = function(tr) return tr.guid end,
  ValidatePtr2 = function() return true end,
  GetTrackNumSends = function() return 0 end,
  GetMediaTrackInfo_Value = function(tr, k) return tr.info[k] or 0 end, SetMediaTrackInfo_Value = function() return true end,
  GetSetMediaTrackInfo_String = function() return true, "" end,
  TrackFX_GetCount = function(tr) return #tr.fx end, TrackFX_GetFXCount = function(tr) return #tr.fx end,
  TrackFX_GetFXName = function(tr, a) local f = resolve(tr, a); return f ~= nil, f and f.name or "" end,
  TrackFX_GetFXGUID = function(tr, a) local f = resolve(tr, a); return f and f.guid end,
  TrackFX_GetEnabled = function(tr, a) local f = resolve(tr, a); return f and f.en or false end,
  TrackFX_SetEnabled = function(tr, a, v) local f = resolve(tr, a); if f then f.en = v end end,
  TrackFX_GetNamedConfigParm = function(tr, a, k)
    local f = resolve(tr, a)
    if not f then return false, "" end
    if k == "container_count" then if f.kids then return true, tostring(#f.kids) end return false, "" end
    local n = k:match("^container_item%.(%d+)$")
    if n and f.kids then return true, tostring(0x2000000 + (tonumber(n) + 1) * (#tr.fx + 1) + a + 1) end
    return false, ""
  end,
  TrackFX_GetFloatingWindow = function(tr, a) local f = resolve(tr, a); return f and FLOAT[f.guid] end,
  TrackFX_Show = function(tr, a, flag) local f = resolve(tr, a); if f then FLOAT[f.guid] = (flag == 3) and "hwnd" or nil end end,
  defer = function() end, atexit = function() end, UpdateArrange = function() end, PreventUIRefresh = function() end,
  ShowConsoleMsg = function() end, file_exists = function() return false end, EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
for i = 0, 7 do local b = 1000 + i * 600; GM[100 + i] = 1; GM[130 + i] = 99; GM[b + 42] = 1 end
local VL = dofile(arg_path)
local S = VL.S
VL.scan_fx_present()
local fails = 0
local function check(label, got, want)
  local ok = got == want
  if not ok then fails = fails + 1 end
  print(string.format("%-4s %-66s %s", ok and "OK" or "FAUX", label, ok and tostring(got) or (tostring(got) .. "  (attendu " .. tostring(want) .. ")")))
end
local function hold(row, col, sec)                 -- appui maintenu `sec` secondes (tick 30 Hz)
  VL.on_pad_pressed(row, col, CLOCK)
  local n = math.floor(sec / 0.033 + 0.5)
  for _ = 1, n do CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
  VL.on_pad_released(row, col, CLOCK)
  for _ = 1, 3 do CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
end
local function run(sec) for _ = 1, math.floor(sec / 0.033 + 0.5) do CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end end

S.page = 1; VL.select_looper(1); VL.set_fighter_page(3)
local on0 = S.fx.looper[1][1]
-- 1) appui court D5 : bascule a l'appui, pas d'editeur
VL.on_pad_pressed(5, 5, CLOCK)
check("D5 appui : FX1 L1 bascule A L'APPUI", S.fx.looper[1][1], not on0)
CLOCK = CLOCK + 0.1; VL.on_pad_released(5, 5, CLOCK); run(0.2)
check("D5 relache : rien de plus", S.fx.looper[1][1], not on0)
check("appui court : pas d'editeur", EXT["nowundo_vl/fx_edit"] or "", "")
local tw_before = S.fighter_page
-- 2) appui long D5 : bascule a l'appui (une seule fois), fenetre + page 11
hold(5, 5, 1.2)
check("D5 long : FX1 rebascule a l'appui seulement", S.fx.looper[1][1], on0)
check("D5 long : fenetre de ReaEQ (dans le container) ouverte", FLOAT["{EQ}"], "hwnd")
check("D5 long : Twister page 11", S.fighter_page, 11)
check("fx_edit publie", EXT["nowundo_vl/fx_edit"], "{T11}|{EQ}|L1 FX1 : ReaEQ")
-- 3) fermeture de la fenetre a la main -> page d'avant l'appui
FLOAT["{EQ}"] = nil; run(0.3)
check("fenetre fermee : Twister revient a sa page d'avant", S.fighter_page, tw_before)
check("fx_edit vide", EXT["nowundo_vl/fx_edit"], "")
-- 4) 2e appui long sur le meme pad = ferme
VL.set_fighter_page(2)
hold(5, 5, 1.2); check("re-ouvert (page 11)", S.fighter_page, 11)
hold(5, 5, 1.2)
check("2e appui long : fenetre fermee", FLOAT["{EQ}"], nil)
check("2e appui long : Twister page 2", S.fighter_page, 2)
-- 5) passage d'un effet a l'autre : la page a rendre reste la 1re
VL.set_fighter_page(4)
hold(5, 5, 1.2); hold(5, 6, 1.2)
check("D6 long : ReaEQ ferme, ReaDelay ouvert", tostring(FLOAT["{EQ}"]) .. "/" .. tostring(FLOAT["{DL}"]), "nil/hwnd")
FLOAT["{DL}"] = nil; run(0.3)
check("fermeture : retour a la page 4 (d'avant le 1er appui)", S.fighter_page, 4)
-- 6) SEND C5 : effet de la piste aux 1
hold(6, 5, 1.2)
check("C5 long : fenetre ReaVerbate", FLOAT["{RV}"], "hwnd")
check("C5 long : Twister page 11", S.fighter_page, 11)
FLOAT["{RV}"] = nil; run(0.3)
check("C5 : fermeture -> page 4", S.fighter_page, 4)
-- 7) PAGE 1 maintenue + D5 (changement de mode) : jamais d'editeur
VL.on_pad_pressed(5, 9, CLOCK); hold(5, 5, 1.2); VL.on_pad_released(5, 9, CLOCK); run(0.1)
check("PAGE 1 + D5 maintenu : pas d'editeur", S.fighter_page, 4)
-- 8) D5 en mode GATE : le maintien = gate, pas d'editeur
check("D5 passe en mode gate", reaper.GetExtState("VirtualLaunchpad_FX_Mirror", "mode_9_1"), "gate")
hold(5, 5, 1.2)
check("D5 gate maintenu : pas d'editeur", EXT["nowundo_vl/fx_edit"] or "", "")
check("D5 gate relache : effet coupe", S.fx.looper[1][1], false)
-- 9) changement de page a la main pendant l'edition : gardee a la fermeture
VL.on_pad_pressed(5, 9, CLOCK); VL.on_pad_pressed(5, 5, CLOCK); VL.on_pad_released(5, 5, CLOCK); VL.on_pad_released(5, 9, CLOCK)
hold(5, 5, 1.2); VL.set_fighter_page(1); FLOAT["{EQ}"] = nil; run(0.3)
check("page choisie a la main pendant l'edition : conservee", S.fighter_page, 1)
-- 10) 9 dec. : rush inst (instrument d'une entree, jamais le tap)
VL.fx_editor_close(false)
local function q(name) EXT["NowUndo_VLcmd/q"] = name .. "\t" .. string.format("%.3f", CLOCK) .. "\n"; run(0.3) end
q("inst_3")
check("inst in3 : le synthe (pas le tap)", (EXT["nowundo_vl/fx_edit"] or ""):match("|({%w+})|"), "{SY}")
check("inst in3 : fenetre du synthe ouverte", FLOAT["{SY}"], "hwnd")
check("inst in3 : Twister en EDITION FX", S.fighter_page, 11)
check("libelle", (EXT["nowundo_vl/fx_edit"] or ""):match("|([^|]*)$"), "IN3 INST : Synth (Vendor)")
q("inst_3")
check("2e inst in3 = ferme", EXT["nowundo_vl/fx_edit"] or "", "")
q("inst_5")
check("inst sur une entree sans instrument : rien", EXT["nowundo_vl/fx_edit"] or "", "")
-- 11) 10 dec. (47) : go t11 = edition de l'effet FOCUS (slot choisi, source choisie)
VL.fx_editor_close(false); VL.select_looper(1); VL.sel_kind = "l"; VL.set_fighter_page(2); FLOAT["{EQ}"] = nil; run(0.3)
q("twpage_11")
check("go t11 : effet du slot choisi ouvert", (EXT["nowundo_vl/fx_edit"] or ""):match("|({%w+})|"), "{EQ}")
check("go t11 : Twister page 11", S.fighter_page, 11)
VL.set_fighter_page(3); q("twpage_11")
check("go t11 deja ouvert : retour page 11, pas ferme", S.fighter_page == 11 and (EXT["nowundo_vl/fx_edit"] or "") ~= "", true)
-- 12) go t11 : l'effet ACTIVE (FX2 allume, FX1 eteint) = FX2
VL.fx_editor_close(false); VL.set_fighter_page(2); run(0.3)
VL.fx_last = nil; S.fx.looper[1][1] = false; S.fx.looper[1][2] = true
q("twpage_11")
check("go t11 : ouvre l'effet active (slot 2)", (EXT["nowundo_vl/fx_edit"] or ""):match("|([^|]*)$"):match("^L1 FX(%d)"), "2")
-- 13) go t11 : le dernier effet touche (fx2 coupe, FX1 allume) = FX2
VL.fx_editor_close(false); VL.set_fighter_page(2); run(0.3)
S.fx.looper[1][1] = true; S.fx.looper[1][2] = true
VL.set_fx_launch("looper", 1, 2, false)
q("twpage_11")
check("go t11 : focus = dernier effet touche (slot 2, meme coupe)", (EXT["nowundo_vl/fx_edit"] or ""):match("|([^|]*)$"):match("^L1 FX(%d)"), "2")
-- 14) rush fx2 (commande fx_1_2_on) puis go t11 = FX2 meme si FX1 est le seul allume
VL.fx_editor_close(false); VL.set_fighter_page(2); run(0.3); VL.fx_last = nil
S.fx.looper[1][1] = true; S.fx.looper[1][2] = false
q("fx_1_2_on"); q("twpage_11")
check("rush fx2 puis go t11 : FX2", (EXT["nowundo_vl/fx_edit"] or ""):match("|([^|]*)$"):match("^L1 FX(%d)"), "2")
-- 15) editeur deja ouvert sur FX2 : fx1 puis go t11 = bascule sur FX1 (pas reste sur FX2)
q("fx_1_1_on"); q("twpage_11")
check("editeur ouvert sur FX2, fx1 + go t11 : passe a FX1", (EXT["nowundo_vl/fx_edit"] or ""):match("|([^|]*)$"):match("^L1 FX(%d)"), "1")
check("page 11 gardee", S.fighter_page, 11)
q("twpage_11")
check("go t11 deux fois : reste ouvert", (EXT["nowundo_vl/fx_edit"] or "") ~= "", true)
-- 16) go t11 ferme les autres fenetres d'effet (un seul effet edite)
VL.fx_editor_close(false); VL.set_fighter_page(2); run(0.3)
FLOAT["{DL}"] = "hwnd"; FLOAT["{RV}"] = "hwnd"; FLOAT["{SY}"] = "hwnd"; FLOAT["{EQ}"] = nil
q("fx_1_1_on"); q("twpage_11")
check("un seul effet edite : EQ ouvert", FLOAT["{EQ}"], "hwnd")
check("un seul effet edite : les autres fermees", tostring(FLOAT["{DL}"]) .. "/" .. tostring(FLOAT["{RV}"]) .. "/" .. tostring(FLOAT["{SY}"]), "nil/nil/nil")
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
