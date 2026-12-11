-- 9 dec. : mode mside (touch_probe / side_pick)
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
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local own = function(tr) return tr == L3 and "L3" or "" end
local tk = { loopers = { [3] = L3 }, inputs = { [2] = IN2 } }
-- mside en MODE : sonde a l'armement, puis nouveau reglage -> pose
last = { IN2, 0, 0 }; IN2.fx[0] = { guid = "{FXB}", name = "VST: Synth", params = { [0] = { name = "Rev", v = 0.2, cfg = {} } } }
local k0, v0 = M.touch_probe()
ck(k0 ~= nil, "sonde a l'armement : " .. tostring(k0))
local r, er = M.side_pick("l3", tk, own, { key = k0, val = v0 })
ck(r == nil and er and er:find("nouveau"), "rien touche pendant le mode : annule (" .. tostring(er) .. ")")
last = { FXT, 0, 0 }; FXT.fx[0].params[0].cfg = {}
r, er = M.side_pick("l3", tk, own, { key = k0, val = v0 })
ck(type(r) == "table" and r.kind == "side" and FXT.fx[0].params[0].cfg["acs.active"] == "1", "autre reglage touche : side-chain l3 pose")
-- meme reglage, ENCORE touche (valeur changee) : modulation deja la -> retiree
local k1, v1 = M.touch_probe()
FXT.fx[0].params[0].v = 0.77
r = M.side_pick("l3", tk, own, { key = k1, val = v1 })
ck(r == "stop" and #M.load() == 0 and #L3.sends == 0, "reglage deja module, bouge pendant mside : modulation retiree et envoi supprime")
-- meme reglage sans l'avoir bouge : rien
local k2, v2 = M.touch_probe()
r, er = M.side_pick("l3", tk, own, { key = k2, val = v2 })
ck(r == nil, "meme reglage non bouge : rien")
-- reglage deja module + rien de nouveau touche : appui, appui = arret direct
local e3 = M.side_last("l3", tk, own)
ck(e3 and #M.load() == 1, "side-chain repose")
local k3, v3 = M.touch_probe()
r = M.side_pick("l3", tk, own, { key = k3, val = v3 })
ck(r == "stop" and #M.load() == 0, "modulation du reglage vise + rien touche : arretee")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
