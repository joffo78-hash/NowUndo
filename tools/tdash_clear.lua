-- 10 dec. : valeur au Clear d un knob (10e champ). Usage depuis la racine du depot : python3 tools/luarun.py tools/tdash_clear.lua NowUndo/Scripts/V3.21/NowUndo_Twister_Web.lua  (ou lupa direct) ;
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
-- disposition : knob pitch L2 -> 0 au clear ; knob volume sur la selection (L3) -> 1 ; knob feedback L4 SANS valeur ; bouton rec (pas concerne)
EXT["nowundo_tw/db_save"] = "P~knob,0,0,4,5,pitch,2,,,0;knob,5,0,4,5,out_vol,s,,,1;knob,10,0,4,5,feedback,4,,;btn,15,0,4,4,rec,2,,,rec"
step(); step()
local function bx(i) return 1000 + (i - 1) * 600 end
for i = 1, 8 do GM[bx(i) + 180] = 0; GM[bx(i) + 195] = 0; GM[bx(i) + 197] = 0 end
step()
GM[112000 + 1 * 60 + 12] = 5   -- clear du looper 2 (compteur)
step()
check("clear L2 : pitch remis a 0 (param 4)", GM[bx(2) + 180] .. "/" .. GM[bx(2) + 181], "4/0")
check("L2 : le volume vise la selection (L3), pas L2", GM[bx(2) + 195], 0)
GM[bx(2) + 180] = 0; GM[bx(2) + 181] = 0
step(); check("pas rejoue sans nouveau clear", GM[bx(2) + 180], 0)
GM[112000 + 2 * 60 + 12] = 1   -- clear de L3 (selection)
step()
check("clear L3 : volume (selection) remis a 1 (param 22)", GM[bx(3) + 180] .. "/" .. GM[bx(3) + 181], "22/1")
GM[bx(3) + 180] = 0; GM[112000 + 3 * 60 + 12] = 1   -- clear de L4 : feedback sans valeur = rien
step()
check("clear L4 : knob sans valeur au clear = rien", GM[bx(4) + 180], 0)
check("clear L4 : rien non plus pour le bouton", GM[bx(4) + 48] or 0, 0)
print(fails == 0 and ("TOUT OK (" .. n .. ")") or (fails .. " ECHEC(S) sur " .. n))
