-- Colonne des ENTREES de 8Waves (30 nov.) + noms d'effets des sends. Usage : cd NowUndo/Scripts/V3.21 &&
-- python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='NowUndo_8Waves.lua'; l.execute(open('../../../tools/t8waves_inputs.lua').read())"
-- Ecrit aussi /tmp/w8/8waves.svg (dessin de la fenetre) pour verifier la disposition a l'oeil.
G = {}; EXT = {}; M = {}; SVG = {}
local cur = { r = 1, g = 1, b = 1, a = 1, sz = 12 }
gfx = setmetatable({ w = 1400, h = 820, x = 0, y = 0, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.measurestr = function(s) return math.floor(cur.sz * .55 * #tostring(s)), cur.sz end
gfx.dock = function() return 0, 0, 0, 1400, 820 end
gfx.set = function(r, g, b, a) cur.r, cur.g, cur.b, cur.a = r, g, b, a or 1 end
gfx.setfont = function(slot, f, sz) if sz then G.fs = G.fs or {}; G.fs[slot] = sz end; cur.sz = (G.fs and G.fs[slot]) or cur.sz end
local function col() return string.format("rgb(%d,%d,%d)", math.floor(cur.r * 255), math.floor(cur.g * 255), math.floor(cur.b * 255)) end
gfx.rect = function(x, y, w, h, fill)
  if fill == 0 then SVG[#SVG + 1] = string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="none" stroke="%s" opacity="%.2f"/>', x, y, w, h, col(), cur.a)
  else SVG[#SVG + 1] = string.format('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="%s" opacity="%.2f"/>', x, y, w, h, col(), cur.a) end
end
gfx.drawstr = function(s) SVG[#SVG + 1] = string.format('<text x="%.1f" y="%.1f" font-size="%d" font-family="Arial" fill="%s">%s</text>', gfx.x, gfx.y + cur.sz * .85, cur.sz, col(), tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;")) end
CH = 0; gfx.getchar = function() local c = CH; CH = 0; return c end
CLOCK = 100
reaper = { gmem_attach = function() end, time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  defer = function(f) G.f = f end, gmem_read = function(a) return M[a] or 0 end, gmem_write = function(a, v) M[a] = v end }
for i = 0, 7 do local b = 1000 + i * 600; M[b] = 1; M[b + 42] = 1; M[130 + i] = 99; M[b + 2] = 2; M[b + 46] = 1000; M[b + 45] = 600; M[b + 44] = 200; M[b + 22] = 1
  for k = 0, 99 do M[b + 50 + k] = .3 + .3 * math.sin(k * .3 + i) ^ 2 end end
EXT["nowundo_vl/sel_looper"] = "1"
W8_TEST = {}
local TN = { [2] = "Guitare", [3] = "Voix", [4] = "Synth Moog", [5] = "Basse", [6] = "", [7] = "Track 7", [8] = "Batterie", [9] = "Clavier", [21] = "Reverb Hall", [22] = "Delay", [23] = "Aux 3", [24] = "" }
local FX = { [21] = { "VST3: Valhalla Room (Valhalla DSP)" }, [22] = { "JS: Effects/Dripsody/NowUndo/Effects/--bbddelay.jsfx" }, [23] = { "Container", "JS: NU Stutter" }, [24] = {} }
reaper.GetTrack = function(_, n) if n + 1 > 24 then return nil end return { n = n + 1 } end
reaper.GetTrackName = function(tr) return true, TN[tr.n] or "" end
reaper.TrackFX_GetCount = function(tr) return #(FX[tr.n] or {}) end
reaper.TrackFX_GetEnabled = function() return true end
reaper.TrackFX_GetFXName = function(tr, f) return true, (FX[tr.n] or {})[f + 1] or "" end
reaper.TrackFX_GetNamedConfigParm = function(tr, f, k)
  local n = (FX[tr.n] or {})[f + 1]
  if n == "Container" and k == "container_count" then return true, "1" end
  if n == "Container" and k == "container_item.0" then return true, "1" end
  return false, ""
end
reaper.Track_GetPeakInfo = function(tr, c) return ({ [2] = .5, [3] = .05, [8] = .9 })[tr.n] or 0 end
M[6098] = 21; M[6099] = 4
M[6100] = 0.5; M[6101] = -0.3
-- entrees : IN1 -> L1 + L3, IN2 mute -> L2, IN3 FX 2 actif, send aux1 ouvert 70 %, IN5 sans destination ; entree selectionnee = 3
M[6011] = 1; M[6013] = 1; M[6012] = 2; M[6052] = 1; M[6043] = 2; M[6164 + 2 * 8] = .7; M[6164 + 2 * 8 + 1] = -.4; M[6062] = 3
dofile(arg_path)
local fails = 0
local function ok(n, c, d) print(c and "OK  " or "FAIL", n, d or ""); if not c then fails = fails + 1 end end
local function frame(mx, my, cap) gfx.mouse_x, gfx.mouse_y, gfx.mouse_cap = mx, my, cap or 0; CLOCK = CLOCK + .033; SVG = {}; G.f() end
local function q() local s = EXT["NowUndo_VLcmd/q"] or ""; EXT["NowUndo_VLcmd/q"] = ""; return (s:gsub("\t[%d%.]+\n", " ")) end
frame(0, 0); frame(0, 0)
local V = W8_TEST.VIS
ok("noms d'effets des sends", V.AUXN.n[1] == "Valhalla Room" and V.AUXN.n[2] == "bbddelay" and V.AUXN.n[3] == "NU Stutter" and V.AUXN.n[4] == "Send 4",
  table.concat(V.AUXN.n, " | "))
local all = table.concat(SVG, "\n")
ok("titre ENTREES", all:find(">ENTREES<") ~= nil)
ok("destination IN1 -> L1 L3", all:find("%->  ?L1 L3<") ~= nil)
ok("IN5 -> aucun looper", all:find("aucun looper") ~= nil)
ok("IN2 = MUTE", all:find(">MUTE<") ~= nil)
-- les cartes ne sont pas en face des lignes des loopers
local function card(k, kind, a) for _, c in ipairs(V.IN.cards) do if c.k == k and c.kind == kind and (not a or c.a == a or c.slot == a) then return c end end end
local c1, c8 = card(1, "insel"), card(8, "insel")
local R0, R7 = V.R[0], V.R[7]
ok("colonne a gauche des loopers", c1.x + c1.w < R0.x, c1.x .. "/" .. R0.x)
ok("IN8 pas en face de L8", math.abs(c8.y - R7.y) > 20, string.format("IN8 y=%.0f  L8 y=%.0f", c8.y, R7.y))
local function click(c, cap) frame(c.x + 3, c.y + 3, cap or 1); frame(c.x + 3, c.y + 3, 0) end
click(card(4, "insel")); ok("clic nom IN4 = selin_4", q() == "selin_4 ")
click(card(2, "inmute")); ok("clic MUTE IN2 = inmute_2_tog", q() == "inmute_2_tog ")
click(card(3, "infx", 2)); ok("clic FX2 IN3 = fxin_3_2_tog", q() == "fxin_3_2_tog ")
click(card(3, "inaux", 1)); ok("clic send 1 IN3 = aux_in_3_1_tog", q() == "aux_in_3_1_tog ")
local sa = card(3, "inaux", 2)
frame(sa.x + 3, sa.y + 3, 1); for k = 1, 5 do frame(sa.x + 3 + k * 20, sa.y + 3, 1) end; frame(sa.x + 103, sa.y + 3, 0)
local qq = q(); ok("glisser send 2 IN3 = niveau", qq:find("aux_in_3_2_900") ~= nil and not qq:find("tog"), qq)
ok("loopers : sends nommes par l'effet", table.concat(SVG, ""):find("1 Valhal") ~= nil)
frame(0, 0)
local f = io.open("/tmp/w8/8waves.svg", "w")
f:write('<svg xmlns="http://www.w3.org/2000/svg" width="1400" height="820">\n' .. table.concat(SVG, "\n") .. "\n</svg>\n"); f:close()
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
