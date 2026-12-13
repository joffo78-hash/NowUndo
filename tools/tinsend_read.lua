-- 10 dec. : knobs d envoi aux : lecture du niveau de l ENTREE choisie (et plus du looper). Usage :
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
GM[6099] = 4
GM[6100 + (3 - 1) * 8 + 1] = 0.25      -- looper 3, aux2 = 0.25
GM[6164 + (5 - 1) * 8 + 1] = 0.75      -- entree 5, aux2 = 0.75
GM[6164 + (5 - 1) * 8 + 2] = -0.5      -- entree 5, aux3 = ferme (niveau memorise 0.5)
EXT["nowundo_vl/sel_looper"] = "3"; EXT["nowundo_vl/sel_kind"] = "l"; EXT["nowundo_vl/sel_in"] = "5"
check("looper choisi : aux2 0..1 lit le looper", DB.realx("aux2 0..1"), 0.25)
EXT["nowundo_vl/sel_kind"] = "in"
check("entree choisie : aux2 0..1 lit l ENTREE", DB.realx("aux2 0..1"), 0.75)
check("entree choisie : in aux2 0..1 lit l entree", DB.realx("in aux2 0..1"), 0.75)
check("in5 aux2 0..1 (cible ecrite) inchange", DB.realx("in5 aux2 0..1"), 0.75)
check("l3 aux2 0..1 reste le looper meme si entree choisie", DB.realx("l3 aux2 0..1"), 0.25)
check("envoi ferme = 0", DB.realx("aux3 0..1"), 0)
check("plage a..b : in aux2 0..2", DB.realx("in aux2 0..2"), 0.375)
EXT["nowundo_vl/sel_kind"] = "l"
check("in aux2 sans entree choisie (looper) : entree 5 quand meme (sel_in)", DB.realx("in aux2 0..1"), 0.75)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
