-- Banc du blindage des reglages (nowundo_persist.lua). Usage : python3 tools/luarun.py tools/tpersist.lua NowUndo/Scripts/V3.21/nowundo_persist.lua
local RES = "/tmp/persist_test"

local fails, n = 0, 0
local function check(name, got, want)
  n = n + 1
  local ok = tostring(got) == tostring(want)
  if not ok then fails = fails + 1 end
  print((ok and "OK   " or "FAIL ") .. name .. " = " .. tostring(got) .. (ok and "" or ("  (attendu " .. tostring(want) .. ")")))
end
local INI = {}                                          -- ce que REAPER a ecrit a la derniere fermeture normale
local function new_session(ini, projfn)
  local run, proj = {}, {}
  local R = {
    GetResourcePath = function() return RES end,
    RecursiveCreateDirectory = function(p) mkdirs(p) end,
    EnumerateFiles = function(d, i)
      local t = listdir(d); return t[i + 1]
    end,
    GetExtState = function(s, k) return run[s .. "/" .. k] or "" end,
    SetExtState = function(s, k, v, p) run[s .. "/" .. k] = v end,
    DeleteExtState = function(s, k) run[s .. "/" .. k] = nil end,
    GetProjExtState = function(pj, s, k) local v = proj[s .. "/" .. k]; return v and 1 or 0, v or "" end,
    SetProjExtState = function(pj, s, k, v) proj[s .. "/" .. k] = v; return 0 end,
    EnumProjects = function() return "P", projfn end,
  }
  for k, v in pairs(ini or {}) do run[k] = v end        -- le .ini est relu au demarrage
  reaper = R
  dofile(arg_path)
  return R, run, proj
end
-- session A : on travaille (rien n'est jamais « ferme proprement »)
local R = new_session({ ["Macros/opt"] = "ANCIEN" }, "/p/mon projet.rpp")
R.SetExtState("Macros", "opt", "NOUVEAU", true)
R.SetExtState("MIDILearn", "maps", "a\tb\nc", true)
R.SetExtState("vl", "runtime", "x", false)
R.SetProjExtState(0, "Dripsody_Dash", "layout", "#2|Page 1~btn,0,0,6,4,rec,s,,")
local nf = 0; while listdir(RES .. "/Data/NowUndo_Persist")[nf + 1] do nf = nf + 1 end
check("fichiers de copie ecrits (3)", nf >= 3, true)
-- plantage : le .ini garde l'ANCIENNE valeur, le projet n'a pas ete sauve
local R2, run2, proj2 = new_session({ ["Macros/opt"] = "ANCIEN" }, "/p/mon projet.rpp")
check("apres plantage : valeur recente restauree (le fichier l'emporte au 1er demarrage)", R2.GetExtState("Macros", "opt"), "NOUVEAU")
check("MIDI Learn restaure (retours a la ligne)", R2.GetExtState("MIDILearn", "maps"), "a\tb\nc")
check("valeur non persistante pas restauree", R2.GetExtState("vl", "runtime"), "")
local _, lay = R2.GetProjExtState(0, "Dripsody_Dash", "layout")
check("disposition du projet pas sauve : restauree", lay, "#2|Page 1~btn,0,0,6,4,rec,s,,")
local _, lay2 = (function() reaper = R2; return R2.GetProjExtState(0, "Dripsody_Dash", "layout") end)()
check("2e lecture identique", lay2, lay)
-- 2e script lance dans la meme session REAPER : ne remplace pas une valeur deja presente
R2.SetExtState("Macros", "opt", "ENCORE PLUS RECENT", true)
local R3 = new_session(nil, "/p/mon projet.rpp")
check("1er demarrage suivant : derniere valeur du fichier", R3.GetExtState("Macros", "opt"), "ENCORE PLUS RECENT")
local R3b = new_session({ ["NowUndo_Persist/session"] = "1", ["Macros/opt"] = "VIVANT" }, "/p/mon projet.rpp")
check("script lance plus tard dans la meme session : valeur vivante gardee", R3b.GetExtState("Macros", "opt"), "VIVANT")
-- autre projet : pas de melange
local R4, run4 = new_session(nil, "/p/autre.rpp")
local _, l4 = R4.GetProjExtState(0, "Dripsody_Dash", "layout")
check("autre projet : rien d'emprunte", l4, "")
-- effacement volontaire
R.SetExtState("Macros", "opt", "", true)
local R5 = new_session(nil, "/p/mon projet.rpp")
check("valeur videe volontairement : pas ressuscitee", R5.GetExtState("Macros", "opt"), "")
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S)"))
