-- 8 dec. : page 11 EDITION D'EFFET du Twister (16 parametres de l'effet ouvert par un appui long FX SLOT / SEND).
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open('../../../tools/tfxedit_tw.lua').read())"
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local EXT = {}
local P = {}                                       -- 20 parametres + Wet/Bypass/Delta de REAPER
for i = 1, 20 do P[i] = { name = "Param" .. i, v = i / 40 } end
P[21] = { name = "Wet", v = 1 }; P[22] = { name = "Bypass", v = 0 }; P[23] = { name = "Delta", v = 0 }
local TRK = { guid = "{T11}" }
local CONT = 0x2000000 + 1 * 3 + 2                 -- 1er enfant du container (1er niveau index 1, piste a 2 effets)
reaper = {
  GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end,
  SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end,
  TrackFX_GetFXName = function() return true, "VSTi: Synth (Vendor)" end,
  GetTouchedOrFocusedFX = function() return TOUCH ~= nil, 0, -1, -1, TOUCH and TOUCH[1] or 0, TOUCH and TOUCH[2] or 0 end,
  GetMasterTrack = function() return {} end,
  CountTracks = function() return 1 end, GetTrack = function() return TRK end, GetTrackGUID = function(t) return t.guid end,
  ValidatePtr2 = function() return true end,
  TrackFX_GetCount = function() return 2 end,
  TrackFX_GetFXGUID = function(_, a) if a == CONT then return "{EQ}" end return "{TOP" .. a .. "}" end,
  TrackFX_GetNamedConfigParm = function(_, a, k)
    if a == 1 and k == "container_count" then return true, "1" end
    if a == 1 and k == "container_item.0" then return true, tostring(CONT) end
    return false, ""
  end,
  TrackFX_GetNumParams = function() return #P end,
  TrackFX_GetParamFromIdent = function(_, _, id) return ({ [":wet"] = 20, [":bypass"] = 21, [":delta"] = 22 })[id] or -1 end,
  TrackFX_GetParamName = function(_, _, pi) return true, P[pi + 1].name end,
  TrackFX_GetParamNormalized = function(_, _, pi) return P[pi + 1].v end,
  TrackFX_SetParamNormalized = function(_, _, pi, v) P[pi + 1].v = v end,
  TrackFX_GetFormattedParamValue = function(_, _, pi) return true, string.format("%.1f dB", P[pi + 1].v * 10) end,
}
local src = io.open("twisterinoutreset.lua"):read("*a")
local a = src:find("CU.FE = {", 1, true)
local b = select(2, src:find("  return F.cells\nend", a, true))
VL_SEC = "nowundo_vl"
clamp = function(v, x, y) return math.max(x, math.min(y, v)) end
PAGE_COL = { [11] = { 1, 0.55, 0.15 } }
CU = {}
assert(load(src:sub(a, b), "=twister"))()
ck(next(CU.p11_cells()) == nil, "aucun effet ouvert : page vide")
EXT["nowundo_vl/fx_edit"] = "{T11}|{EQ}|L1 FX1 : ReaEQ"
local C = CU.p11_cells()
ck(CU.FE.label == "L1 FX1 : ReaEQ", "libelle de l'effet")
ck(CU.FE.fx == CONT, "effet retrouve DANS le container par son GUID")
ck(#CU.FE.params == 20, "Wet / Bypass / Delta ecartes (" .. #CU.FE.params .. " parametres)")
ck(C["0,0"].label == "Param1" and C["3,3"].label == "Param16", "knobs 1..16 = parametres 1..16")
ck(math.abs(C["0,1"].get() - 2 / 40) < 1e-9 and C["0,1"].disp() == "0.5 dB", "lecture + valeur affichee par REAPER")
C["0,1"].set(nil, 0.9); ck(math.abs(P[2].v - 0.9) < 1e-9, "knob 2 -> parametre 2")
C["0,1"].push(); ck(math.abs(P[2].v - 2 / 40) < 1e-9, "push = valeur a l'ouverture")
ck(CU.fe_nbanks() == 3 and CU.FE.bank == 1, "FAVORIS (vide) + 2 banques de 16, ouvert sur TOUS")
CU.FE.bank = 2; C = CU.p11_cells()
ck(C["0,0"].label == "Param17" and C["0,3"].label == "Param20" and C["1,0"] == nil, "banque 2 : parametres 17..20")
EXT["nowundo_vl/fx_edit"] = ""
ck(next(CU.p11_cells()) == nil and CU.FE.bank == 0, "editeur ferme : page vide, banque remise a 1")
-- 9 dec. : FAVORIS (mode APPRENDRE)
EXT["nowundo_vl/fx_edit"] = "{T11}|{EQ}|IN3 INST : Synth"
C = CU.p11_cells()
local F = CU.FE
F.learn = true; F.lt = nil
TOUCH = { CONT, 4 }; CU.fav_tick()
ck(#F.favs == 0, "ce qui etait touche avant APPRENDRE est ignore")
TOUCH = { CONT, 17 }; CU.fav_tick()
TOUCH = { CONT, 2 }; CU.fav_tick()
TOUCH = { 0, 5 }; CU.fav_tick()
ck(#F.favs == 2 and F.favs[1] == 17 and F.favs[2] == 2, "params touches = favoris dans l'ordre ; autre effet ignore (" .. table.concat(F.favs, ",") .. ")")
TOUCH = { CONT, 21 }; CU.fav_tick()
ck(#F.favs == 2, "Bypass jamais pris")
ck(EXT["NowUndo_FXFav/VSTi_ Synth (Vendor)"] == "17,2", "memorise par plugin : " .. tostring(EXT["NowUndo_FXFav/VSTi_ Synth (Vendor)"]))
C = CU.p11_cells()
ck(F.bank == 0 and C["0,0"].label == "Param18" and C["0,1"].label == "Param3" and C["0,2"] == nil, "banque etoile = les favoris")
ck(CU.fe_nbanks() == 3, "FAVORIS + 2 banques")
F.bank = 1; C = CU.p11_cells(); ck(C["0,0"].label == "Param1", "banque 1 normale apres l'etoile")
F.bank = 0; C = CU.p11_cells()
C["0,0"].push(); C = CU.p11_cells()
ck(#F.favs == 1 and F.favs[1] == 2, "APPRENDRE : push = retire le favori")
F.learn = false
F.bank = 1; C = CU.p11_cells(); C["0,3"].fav_toggle(); F.bank = 0; C = CU.p11_cells()
ck(#F.favs == 2 and F.favs[2] == 3 and C["0,1"].label == "Param4", "clic droit hors APPRENDRE : ajoute (Param4)")
C["0,1"].fav_toggle(); C = CU.p11_cells()
ck(#F.favs == 1 and C["0,1"] == nil, "clic droit sur un favori : retire")
C["0,0"].set(nil, 0.7); ck(math.abs(P[3].v - 0.7) < 1e-9, "hors APPRENDRE : le knob regle le favori")
EXT["nowundo_vl/fx_edit"] = ""; CU.p11_cells()
EXT["nowundo_vl/fx_edit"] = "{T11}|{EQ}|L2 FX1 : Synth"; C = CU.p11_cells()
ck(#F.favs == 1 and F.bank == 0 and C["0,0"].label == "Param3", "rouvert : favoris recharges, onglet FAVORIS")
F.favs = {}; CU.fav_save(); C = CU.p11_cells()
ck(F.bank == 0 and next(C) == nil and CU.fe_nbanks() == 3, "tout efface : l'onglet FAVORIS reste (vide)")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
