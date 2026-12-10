-- Modulation (3 dec.) cote Launchpad : commandes mod_* de la file, clear d'un looper / clear all.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tmod_vl.lua').read())"
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
local TR = {}
for n = 1, 25 do TR[n] = { n = n, sends = {}, info = { B_MAINSEND = 1, B_MUTE = 0 }, str = {} } end
local SKEYS = { B_MUTE = 0, D_VOL = 1, D_PAN = 0, I_SENDMODE = 0, I_SRCCHAN = 0, I_DSTCHAN = 0, I_MIDIFLAGS = 0 }
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 25 end, GetTrack = function(_, i) return TR[i + 1] end,
  GetTrackName = function(tr) return true, "T" .. tr.n end,
  GetTrackNumSends = function(tr, cat) return #tr.sends end,
  GetTrackSendInfo_Value = function(tr, cat, i, k)
    local s = tr.sends[i + 1]; if not s then return 0 end
    if k == "P_DESTTRACK" then return s.dst end
    return s[k] or 0
  end,
  SetTrackSendInfo_Value = function(tr, cat, i, k, v) local s = tr.sends[i + 1]; if s then s[k] = v end return true end,
  CreateTrackSend = function(src, dst)
    local s = { dst = dst }; for k, v in pairs(SKEYS) do s[k] = v end
    src.sends[#src.sends + 1] = s; return #src.sends - 1
  end,
  GetMediaTrackInfo_Value = function(tr, k) return tr.info[k] or 0 end,
  SetMediaTrackInfo_Value = function(tr, k, v) tr.info[k] = v return true end,
  GetSetMediaTrackInfo_String = function(tr, k, v, set) if set then tr.str[k] = v return true, v end return true, tr.str[k] or "" end,
  RemoveTrackSend = function(tr, cat, i) table.remove(tr.sends, i + 1) end,
  GetTrackGUID = function(tr) return "{T" .. tr.n .. "}" end,
  GetProjExtState = function(_, s, k) return 1, EXT["P" .. s .. k] or "" end, SetProjExtState = function(_, s, k, v) EXT["P" .. s .. k] = v; return 1 end,
  TrackFX_GetCount = function(tr) return tr.fx and 1 or 0 end,
  TrackFX_GetFXGUID = function(tr, f) return tr.fx and ("{FX" .. tr.n .. "}") or nil end,
  TrackFX_GetFXName = function(tr, f) return 1, "JS: Filtre" end, TrackFX_GetParamName = function() return 1, "Cutoff" end,
  TrackFX_GetParamNormalized = function(tr, f, p) return tr.fx.v end, TrackFX_SetParamNormalized = function(tr, f, p, v) tr.fx.v = v end,
  TrackFX_GetNamedConfigParm = function(tr, f, k) local c = tr.fx and tr.fx.cfg; if not c then return false, "" end
    local kk = k:gsub("^param%.%d+%.", ""); if kk ~= k then return true, c[kk] or "0" end return false, "" end,
  TrackFX_SetNamedConfigParm = function(tr, f, k, v) tr.fx.cfg[(k:gsub("^param%.%d+%.", ""))] = v; return true end,
  GetLastTouchedFX = function() return true, LAST, 0, 0 end,
  defer = function() end, atexit = function() end, UpdateArrange = function() end,
  ShowConsoleMsg = function() end, file_exists = function() return false end, EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
for i = 0, 7 do local b = 1000 + i * 600; GM[100 + i] = 1; GM[130 + i] = 99; GM[b + 42] = 1; GM[b + 2] = 0; GM[b + 46] = 0 end

local VL = dofile(arg_path)
local S = VL.S
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
ck(VL.MOD ~= nil, "module nowundo_mod.lua charge par le Launchpad")
local function LP(i) return TR[10 + i] end
local function IN(k) return TR[1 + k] end
LP(1).fx = { v = 0.4, cfg = {} }; LP(2).fx = { v = 0.5, cfg = {} }; IN(2).fx = { v = 0.6, cfg = {} }
LAST = 11                                                       -- piste 11 = looper 1 (index 1-based)
VL.mod_cmd("mod_lfo_beat_1x4_shape_tri")
local L = VL.MOD.load()
ck(#L == 1 and L[1].owner == "L1" and LP(1).fx.cfg["lfo.shape"] == "4" and LP(1).fx.cfg["lfo.active"] == "1", "LFO pose sur le looper 1, proprietaire L1")
ck(EXT["nowundo_vl/mod_sel"] == L[1].id, "modulation selectionnee pour le Twister")
LAST = 12; VL.mod_cmd("mod_lfo_hz_2")
LAST = 3; VL.mod_cmd("mod_side_l1")                             -- piste 3 = entree 2 module par le looper 1
ck(#VL.MOD.load() == 3 and IN(2).fx.cfg["acs.active"] == "1" and #LP(1).sends == 1, "3 modulations, side-chain l1 -> IN2 (envoi cree)")
-- tick : 1er passage = lecture seule (rien ne s'arrete), puis clear du looper 1
CLOCK = 200; VL.mod_tick(CLOCK)
ck(#VL.MOD.load() == 3, "1re lecture : rien n'est arrete")
CLOCK = 201; GM[112000 + 12] = 1; VL.mod_tick(CLOCK)
local left = VL.MOD.load()
ck(#left == 2 and LP(1).fx.cfg["lfo.active"] == "0", "clear du looper 1 : sa modulation s'arrete")
ck(IN(2).fx.cfg["acs.active"] == "1", "...mais pas celle de l'entree 2 ni du looper 2 (side-chain l1 reste actif : looper 1 n'est que la SOURCE)")
-- clear all : tous les loopers changent d'un coup
CLOCK = 202; for i = 0, 7 do GM[112000 + i * 60 + 12] = (GM[112000 + i * 60 + 12] or 0) + 1 end; VL.mod_tick(CLOCK)
ck(#VL.MOD.load() == 0 and IN(2).fx.cfg["acs.active"] == "0" and #LP(1).sends == 0, "clear all : tout s'arrete, envoi side-chain retire")
-- parametre module a la main : refuse
LP(2).fx.cfg["lfo.active"] = "1"; LAST = 12; VL.mod_cmd("mod_lfo"); ck(#VL.MOD.load() == 0, "modulation manuelle respectee")
-- reglage bouge VIA Dripsody (gmem) : mlfo le vise (pitch du looper 1 = slider2 = parametre 1)
LAST = 99; VL.hooks.find_looper_fx = function(i) return TR[10 + i], 0 end
CLOCK = 300; VL.mod_tick(CLOCK)
CLOCK = 301; GM[112000 + 13] = 4; GM[112000 + 14] = 1; VL.mod_tick(CLOCK)
VL.mod_cmd("mod_lfo")
local ml = VL.MOD.load()
ck(#ml == 1 and ml[1].p == 1 and ml[1].owner == "L1", "mlfo vise le pitch du looper 1 apres l'avoir bouge via Dripsody (p=" .. tostring(ml[1] and ml[1].p) .. ")")
-- BASE : Decay a 75 % (REAPER renvoie mod.baseline = 0.5 tant que rien n'est module) -> la base doit rester 0.75, pas sauter a 0.5
for _, e in ipairs(VL.MOD.load()) do VL.MOD.stop(e.id) end
LP(1).fx.v = 0.75; LP(1).fx.cfg = {}
local gp = reaper.TrackFX_GetNamedConfigParm
reaper.TrackFX_GetNamedConfigParm = function(tr, f, k) if k:match("mod%.baseline$") and not (tr.fx.cfg["mod.active"] == "1") then return true, "0.5" end return gp(tr, f, k) end
reaper.TrackFX_GetParamEx = function() return 0, 0, 100, 50 end   -- JSFX : la base est en UNITES du parametre (0..100) ; pcall -> valeur, min, max
VL.hooks.find_looper_fx = function(i) return TR[10 + i], 0 end
CLOCK = 400; VL.mod_tick(CLOCK)
CLOCK = 401; GM[112000 + 13] = 16; GM[112000 + 14] = (GM[112000 + 14] or 0) + 1; GM[112000 + 15] = 75; VL.mod_tick(CLOCK)
VL.mod_cmd("mod_lfo")
local m2 = VL.MOD.load()
ck(#m2 == 1 and math.abs(m2[1].base - 0.75) < 1e-6 and tonumber(LP(1).fx.cfg["mod.baseline"]) == 75, "Decay : la base reste a 75 % a la pose du LFO (base=" .. tostring(m2[1] and m2[1].base) .. ")")
-- je bouge le reglage pendant que le LFO tourne : la base suit
CLOCK = 402; GM[112000 + 13] = 16; GM[112000 + 14] = GM[112000 + 14] + 1; GM[112000 + 15] = 40; VL.mod_tick(CLOCK)
m2 = VL.MOD.load()
ck(math.abs(m2[1].base - 0.4) < 1e-6 and tonumber(LP(1).fx.cfg["mod.baseline"]) == 40, "bouger Decay a 40 % pendant le LFO : la base suit (" .. tostring(m2[1].base) .. ")")
-- cible choisie par son NOM (NowUndo_ModTarget.lua) : prioritaire, meme sans "dernier parametre touche"
for _, e in ipairs(VL.MOD.load()) do VL.MOD.stop(e.id) end
LAST = 99; LP(2).fx.cfg = {}
EXT["nowundo_vl/mod_target"] = "{T12}|{FX12}|3|999999.0"
VL.mod_cmd("mod_lfo")
local mt = VL.MOD.load()
ck(#mt == 1 and mt[1].p == 3 and mt[1].tg == "{T12}", "cible choisie par son nom -> mlfo vise T12 parametre 3 (p=" .. tostring(mt[1] and mt[1].p) .. ")")
-- DETECTION PAR MOUVEMENT (VST) : piste 13 selectionnee, un de ses parametres bouge -> cible, sans "dernier touche" ni gmem
reaper.TrackFX_GetOpen = function(tr, fx) return tr == TR[13] end                -- interface OUVERTE de l'effet de la piste 13 (pas de selection)
reaper.TrackFX_GetFloatingWindow = function(tr, fx) return nil end
reaper.TrackFX_GetNumParams = function() return 3 end
TR[13].fx = TR[13].fx or { v = 0.5, cfg = {} }
EXT["nowundo_vl/mod_target"] = ""; VL.MOD._tgt_t = 1e12                       -- pas de cible nommee
LAST = 99; VL.MOD._user = nil; VL.MOD._dm = nil
CLOCK = 500; VL.mod_tick(CLOCK)                                                 -- 1er passage = photo des valeurs
TR[13].fx.v = 0.8
CLOCK = 501; VL.mod_tick(CLOCK)
ck(VL.MOD._user and VL.MOD._user.tg == "{T13}", "parametre qui BOUGE sur la interface ouverte -> cible (tg=" .. tostring(VL.MOD._user and VL.MOD._user.tg) .. ")")
local okst, lbl, act, wi = pcall(VL.target_info); ck(okst and lbl and lbl:find("Filtre", 1, true) and wi:find("FX ouvert", 1, true), "bandeau : cible + surveillance (" .. tostring(lbl) .. " / " .. tostring(wi) .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
-- go tmod : la file contient twpage_10 -> page 10 du Twister + page d'avant retenue
S.fighter_page = 7
EXT["NowUndo_VLcmd/q"] = string.format("twpage_10\t%.3f\n", reaper.time_precise())
local okp, errp = pcall(VL.ext_cmd_poll)
print("poll", okp, errp, EXT["nowundo_vl/fighter_page"], EXT["nowundo_vl/mod_prev"])
-- go tmod en TOGGLE : 1er appui -> page 10 ; 2e appui -> retour a la page d'avant (7) ; relachement (gate) -> retour
local function q(n) EXT["NowUndo_VLcmd/q"] = string.format("%s\t%.3f\n", n, reaper.time_precise()); VL.ext_cmd_poll() end
S.fighter_page = 7
q("twpage_10t"); print((S.fighter_page == 10 and "OK   " or "ECHEC") .. " toggle 1 : page 10 (" .. S.fighter_page .. ")")
q("twpage_10t"); print((S.fighter_page == 7 and "OK   " or "ECHEC") .. " toggle 2 : retour a la page 7 (" .. S.fighter_page .. ")")
q("twpage_10t"); q("twpage_back"); print((S.fighter_page == 7 and "OK   " or "ECHEC") .. " gate relache : retour a la page 7 (" .. S.fighter_page .. ")")
q("twpage_11"); print((S.fighter_page == 11 and "OK   " or "ECHEC") .. " go t11 : page 11 (" .. S.fighter_page .. ")")
