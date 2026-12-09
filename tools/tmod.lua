-- Banc du moteur de modulation (nowundo_mod.lua) avec un faux REAPER : python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='NowUndo/Scripts/V3.21/nowundo_mod.lua'; l.execute(open('tools/tmod.lua').read())"
local ext, tracks, sends = {}, {}, {}
local function mk(name, guid) local t = { name = name, guid = guid, fx = {}, nchan = 2 }; tracks[#tracks + 1] = t; return t end
local L3, FXT, IN2 = mk("Looper 3", "{L3}"), mk("Entree 2", "{IN2}"), mk("Autre", "{OT}")
FXT.fx[0] = { guid = "{FXA}", name = "JS: Filtre", params = { [0] = { name = "Cutoff", v = 0.4, cfg = {} } } }
local last = { tracks[2], 0, 0 }
local CLV = mk("Clavier 1", "{CLV}")
CLV.fx[0] = { guid = "{FXI}", name = "JS: Dripsody Clavier", params = { [0] = { name = "Clavier n", v = 0, cfg = {} } } }
local ncalls = 0
reaper = {
  GetProjExtState = function(_, s, k) return 1, ext[s .. k] or "" end,
  SetProjExtState = function(_, s, k, v) ext[s .. k] = v; return 1 end,
  CountTracks = function() return #tracks end, GetTrack = function(_, i) return tracks[i + 1] end, GetMasterTrack = function() return nil end,
  GetTrackGUID = function(t) return t.guid end, GetTrackName = function(t) return 1, t.name end,
  TrackFX_GetCount = function(t) local n = 0; for k in pairs(t.fx) do n = math.max(n, k + 1) end return n end,
  TrackFX_GetFXGUID = function(t, f) return t.fx[f] and t.fx[f].guid end,
  TrackFX_GetFXName = function(t, f) return 1, t.fx[f].name end,
  TrackFX_GetParamName = function(t, f, p) return 1, t.fx[f].params[p].name end,
  TrackFX_GetParamNormalized = function(t, f, p) return t.fx[f].params[p].v end,
  TrackFX_SetParamNormalized = function(t, f, p, v) t.fx[f].params[p].v = v end,
  TrackFX_GetNamedConfigParm = function(t, f, k)
    local pp = k:match("^param%.(%d+)%.") ; local c = pp and t.fx[f].params[tonumber(pp)].cfg
    if c then local v = c[k:gsub("^param%.%d+%.", "")]; if v ~= nil then return true, v end return true, "0" end
    return false, "" end,
  TrackFX_SetNamedConfigParm = function(t, f, k, v)
    if k == "last_touched" then last = { t, f, tonumber(v) }; return true end
    local pp = k:match("^param%.(%d+)%."); t.fx[f].params[tonumber(pp)].cfg[k:gsub("^param%.%d+%.", "")] = v; return true end,
  time_precise = function() return os.clock() end,
  GetLastTouchedFX = function() for i, t in ipairs(tracks) do if t == last[1] then return true, i, last[2], last[3] end end return false end,
  GetMediaTrackInfo_Value = function(t, k) return t.nchan end, SetMediaTrackInfo_Value = function(t, k, v) t.nchan = v end,
  GetTrackNumSends = function(t) return #(t.sends or {}) end,
  GetTrackSendInfo_Value = function(t, _, s, k) local x = t.sends[s + 1]; return k == "P_DESTTRACK" and x.dest or x[k] end,
  CreateTrackSend = function(t, d) t.sends = t.sends or {}; t.sends[#t.sends + 1] = { dest = d }; return #t.sends - 1 end,
  SetTrackSendInfo_Value = function(t, _, s, k, v) t.sends[s + 1][k] = v end,
  RemoveTrackSend = function(t, _, s) table.remove(t.sends, s + 1) end,
}
local M = dofile(arg_path)
local fails = 0
local function ck(c, m) if not c then fails = fails + 1; print("ECHEC : " .. m) end end
local own = function(tr) return tr == L3 and "L3" or "" end
FXT.fx[0].params[0].cfg = {}
last = { FXT, 0, 0 }
local e = M.lfo_last({ speed = "1/4", shape = "tri" }, own)
ck(e and e.kind == "lfo", "lfo pose")
local c = FXT.fx[0].params[0].cfg
ck(c["lfo.active"] == "1" and c["lfo.shape"] == "4" and c["lfo.temposync"] == "1" and tonumber(c["lfo.speed"]) == 1, "reglages lfo 1/4 tri : " .. tostring(c["lfo.speed"]))
ck(#M.load() == 1, "registre = 1")
-- relancer sur le meme parametre : pas de doublon, la profondeur est gardee
local e2 = M.lfo_last({ speed = "2hz" }, own)
ck(#M.load() == 1 and FXT.fx[0].params[0].cfg["lfo.temposync"] == "0", "pas de doublon, passe en Hz")
-- toggle : arret, parametre revient a la base
FXT.fx[0].params[0].v = 0.9
M.lfo_last({ toggle = true }, own)
ck(#M.load() == 0 and FXT.fx[0].params[0].cfg["lfo.active"] == "0", "toggle arrete")
-- modulation faite a la main : on n'y touche pas
FXT.fx[0].params[0].cfg = { ["lfo.active"] = "1" }
local x, err = M.lfo_last({}, own)
ck(x == nil and err:find("main"), "respecte la modulation manuelle")
FXT.fx[0].params[0].cfg = {}
-- side-chain depuis le looper 3
local s = M.side_last("l3", { loopers = { [3] = L3 }, inputs = { [2] = IN2 } }, own)
ck(s and s.kind == "side" and FXT.nchan == 4 and #L3.sends == 1 and L3.sends[1].I_DSTCHAN == 2 and FXT.fx[0].params[0].cfg["acs.active"] == "1", "side-chain l3 + envoi voies 3/4")
ck(select(2, M.side_last("zz", { loopers = {} }, own)) ~= nil, "source inconnue refusee")
-- clear d'un looper : seulement ses modulations
last = { IN2, 0, 0 }
IN2.fx[0] = { guid = "{FXB}", name = "VST: Synth", params = { [0] = { name = "Rev", v = 0.2, cfg = {} } } }
local e3 = M.lfo_last({}, function() return "IN2" end)
ck(#M.load() == 2, "2 modulations")
local l3owner = M.load()[1]; l3owner.owner = "L3"; local Lx = M.load(); Lx[1].owner = "L3"; M.save(Lx)
ck(M.clear("L3") == 1 and #M.load() == 1 and #L3.sends == 0, "clear L3 : retire la modulation ET l'envoi side-chain cree")
ck(M.clear() == 1 and #M.load() == 0, "clear tout")
-- reglage interne (Clavier n) touche apres : on vise toujours le dernier parametre de l'utilisateur
FXT.fx[0].params[0].cfg = {}
last = { FXT, 0, 0 }; M.poll_touched()
last = { CLV, 0, 0 }                                       -- le Launchpad regle « Clavier n » : REAPER le croit touche
local ei = M.lfo_last({}, own)
ck(ei and ei.name:find("Cutoff") and CLV.fx[0].params[0].cfg["lfo.active"] == nil, "reglage interne ignore : le LFO va sur Cutoff, pas sur Clavier n")
M.clear()
M._user = nil; M._lk = nil
local x2, e2 = M.lfo_last({}, own)
ck(x2 == nil and e2:find("interne"), "seulement un reglage interne : refuse avec un message")
last = { FXT, 0, 0 }
-- le Launchpad regle « Clavier n » (vole le dernier touche) : restore_touched remet le parametre de l'utilisateur
last = { FXT, 0, 0 }; M.poll_touched()
last = { CLV, 0, 0 }
M.restore_touched()
ck(last[1] == FXT and last[3] == 0, "restore_touched : le dernier touche redevient le parametre de l'utilisateur")
local before = last
M.restore_touched()
ck(last == before, "rien a restaurer : aucune ecriture inutile")
-- S&H en tempo sync : 1/8 = 2 pas par temps (a 120 bpm : un pas toutes les 0,25 s)
do
  reaper.Master_GetTempo = function() return 120 end
  local e8 = M.lfo_last({ speed = "1/8", shape = "sh", depth = 0.4 }, own)
  local n0 = 0
  local c0, t0 = os.clock(), os.clock()
  local steps, lastv = 0, nil
  while os.clock() - c0 < 1.1 do
    M.sh_tick()
    local v = reaper.TrackFX_GetParamNormalized(M.resolve(e8), 0, e8.p)
    if v ~= lastv then steps = steps + 1; lastv = v end
  end
  ck(steps >= 4 and steps <= 7, "S&H 1/8 a 120 bpm : ~4 pas par seconde (" .. steps .. ")")
  M.stop(e8.id)
end
-- SAMPLE & HOLD : escalier pose par Dripsody (pas de modulation REAPER)
do
  last = { FXT, 0, 0 }; M.poll_touched()
  local es = M.lfo_last({ speed = "20hz", shape = "sh", depth = 0.5 }, own)
  ck(es and es.kind == "sh", "S&H : entree kind sh")
  ck(M.get(es, "lfo.active") == "1" and M.get(es, "lfo.strength") == "0.5", "S&H : get virtuel (profondeur)")
  local vals, seen = {}, {}
  local c0 = os.clock()
  while os.clock() - c0 < 0.4 do
    M.sh_tick()
    local cur = reaper.TrackFX_GetParamNormalized(M.resolve(es), 0, es.p)
    seen[string.format("%.4f", cur)] = true
  end
  local n = 0; for _ in pairs(seen) do n = n + 1 end
  ck(n >= 3 and n <= 14, "S&H : valeurs distinctes en escalier (" .. n .. ")")
  M.stop(es.id)
  local ids = 0; for _, x in ipairs(M.load()) do if x.kind == "sh" then ids = ids + 1 end end
  ck(ids == 0, "S&H : stop retire l entree")
end
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
