-- Page 10 MODULATION du Twister (3 dec.). Usage (depuis la racine) :
--   cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.execute(open('../../../tools/tmod_tw.lua').read())"
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
-- faux REAPER : celui de tmod.lua (jusqu'a la ligne qui charge le module)
local t = io.open("../../../tools/tmod.lua"):read("*a")
t = t:sub(1, t:find("local M = dofile(arg_path)", 1, true) - 1) .. "\nreturn { FXT = FXT, L3 = L3, IN2 = IN2, setlast = function(a, b, c) last = { a, b, c } end, ext = ext }"
local F = assert(load(t))()
local EXT = {}
local base_get, base_set = reaper.GetProjExtState, reaper.SetProjExtState
reaper.GetExtState = function(s, k) return EXT[s .. "/" .. k] or "" end
reaper.SetExtState = function(s, k, v) EXT[s .. "/" .. k] = v end
reaper.time_precise = function() return 5 end
local src = io.open("twisterinoutreset.lua"):read("*a")
local a = src:find("CU.MOD = nil", 1, true)
local b = select(2, src:find("CU.P10 = CU.p10_build()", a, true))
VL_SEC = "nowundo_vl"
clamp = function(v, x, y) return math.max(x, math.min(y, v)) end
CU = {}
assert(load(src:sub(a, b), "=twister"))()
ck(CU.MOD ~= nil, "module charge par le Twister")
local P = CU.P10
local e = CU.MOD.lfo_last({ speed = "0.5" }, function() return "L1" end)
EXT["nowundo_vl/mod_sel"] = e.id
local c = F.FXT.fx[0].params[0].cfg
ck(P["0,1"].disp() == "30%", "profondeur par defaut " .. P["0,1"].disp())
P["0,1"].set(nil, 0.8); ck(math.abs(tonumber(c["lfo.strength"]) - 0.8) < 1e-9 and P["0,1"].disp() == "80%", "knob profondeur -> lfo.strength")
P["0,3"].set(nil, 5 / 6); ck(c["lfo.shape"] == "5" and P["0,3"].disp() == "random", "forme random (cran 5)")
-- cran 6 = SAMPLE & HOLD : meme entree, bascule en kind "sh", les knobs du LFO le reglent encore
P["0,3"].set(nil, 1)
local esh = CU.MOD.get_entry(e.id)
ck(esh and esh.kind == "sh" and P["0,3"].disp() == "S&H" and c["lfo.active"] == "0", "forme S&H : entree sh, LFO REAPER coupe")
P["0,1"].set(nil, 0.5); ck(math.abs((CU.MOD.get_entry(e.id).depth or 0) - 0.5) < 1e-9 and P["0,1"].disp() == "50%", "S&H : profondeur")
P["1,2"].push(); ck(CU.MOD.get_entry(e.id).spsync == 1 and P["1,2"].disp() == "tempo", "S&H : sync tempo")
P["0,3"].set(nil, 2 / 6)
local eb = CU.MOD.get_entry(e.id)
ck(eb.kind == "lfo" and c["lfo.shape"] == "2" and c["lfo.active"] == "1" and math.abs(tonumber(c["lfo.strength"]) - 0.5) < 1e-9, "retour a un LFO REAPER (saw) avec la profondeur gardee")
P["0,3"].set(nil, 5 / 6); P["1,2"].push()            -- on revient a random + sync libre pour la suite
P["0,2"].set(nil, 1); ck(tonumber(c["lfo.speed"]) > 7.9, "vitesse max 8 Hz : " .. tostring(c["lfo.speed"]))
P["1,2"].push(); ck(c["lfo.temposync"] == "1" and P["1,2"].disp() == "tempo" and P["0,2"].disp() == "1/4", "push Sync -> tempo, 1/4")
P["0,2"].set(nil, 0.0); ck(P["0,2"].disp() == "1/1", "division 1/1")
P["1,1"].set(nil, 1); ck(c["lfo.dir"] == "1" and P["1,1"].disp() == "plus", "direction plus")
ck(P["2,0"].disp() == "-" and P["2,2"].get() == 0, "cellules side-chain inactives sur un LFO")
-- side-chain
EXT["nowundo_vl/mod_sel"] = ""
F.FXT.fx[0].params[0].cfg = {}; CU.MOD.stop(e.id)
local s = CU.MOD.side_last("l3", { loopers = { [3] = F.L3 }, inputs = {} }, function() return "" end)
EXT["nowundo_vl/mod_sel"] = s.id
local c2 = F.FXT.fx[0].params[0].cfg
P["2,0"].set(nil, 0.5); ck(math.abs(tonumber(c2["acs.attack"]) - 22.36) < 0.1, "attaque log : " .. tostring(c2["acs.attack"]))
P["2,2"].set(nil, 1 / 3); ck(math.abs(tonumber(c2["acs.dblo"]) + 40) < 1e-6 and P["2,2"].disp() == "-40 dB", "seuil bas -40 dB")
ck(P["0,2"].disp() == "-", "vitesse inactive en side-chain")
-- stop depuis le Twister
P["1,3"].push(); ck(#CU.MOD.load() == 0 and c2["acs.active"] == "0", "push Choix = arrete la modulation")
ck(P["1,3"].disp() == "aucune", "plus de modulation : 'aucune'")
-- retour a la page d'avant
EXT["nowundo_vl/mod_prev"] = "7"; P["3,0"].push()
ck((EXT["NowUndo_VLcmd/q"] or ""):find("twpage_7", 1, true) ~= nil, "Retour : twpage_7 dans la file du Launchpad")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
-- la page 10 ne prend JAMAIS la main sans modulation (sinon : retour a la page d'avant)
do
  local a2 = src:find("local P10_OK = function", 1, true)
  local b2 = src:find("local function sel_looper", a2, true)
  PAGE_SLOT_SWAP = { [1] = 3, [3] = 1 }
  local chunk = src:sub(a2, b2 - 1) .. "\nreturn fighter_page, function(f) P10_OK = f end"
  local fp, setok = assert(load(chunk, "=twister"))()
  EXT["nowundo_vl/fighter_page"] = "10"; EXT["nowundo_vl/mod_prev"] = "7"
  local ok1 = fp() == 7
  print((ok1 and "OK   " or "ECHEC") .. " page 10 sans modulation : le Twister reste sur la page d'avant (7)")
  setok(function() return true end)
  local ok2 = fp() == 10
  print((ok2 and "OK   " or "ECHEC") .. " avec une modulation : page 10")
  EXT["nowundo_vl/fighter_page"] = "3"; ok2 = fp() == 1
  print((ok2 and "OK   " or "ECHEC") .. " les autres pages ne changent pas (3 -> 1 logique)")
end
