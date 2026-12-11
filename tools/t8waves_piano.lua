-- 30 nov. : piano roll de 8Waves + entree MIDI en bleu. Ecrit /tmp/w8/piano.svg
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
-- L1 : 6 notes (C E G + basse), boucle de 1000 ; la note 64 sonne ; IN1 en MIDI
local nb = 150000
local NT = { {50, 120, 60}, {200, 100, 64}, {350, 150, 67}, {520, 80, 72}, {700, 250, 48}, {950, 120, 64} }   -- la derniere deborde (raccord)
M[nb] = 1; M[nb + 1] = #NT; M[nb + 2] = 1000
for j, n in ipairs(NT) do local o = nb + 8 + (j - 1) * 4; M[o], M[o + 1], M[o + 2], M[o + 3] = n[1], n[2], n[3], 100 end
M[nb + 8 + 1 * 4 + 3] = 1100   -- la 2e note (64) sonne ; la note 60 du debut et celle de la fin non
M[129901] = 1
dofile(arg_path)
local fails = 0
local function ok(n, c, d) print(c and "OK  " or "FAIL", n, d or ""); if not c then fails = fails + 1 end end
local function frame() CLOCK = CLOCK + .033; SVG = {}; G.f() end
frame(); frame()
local all = table.concat(SVG, "\n")
local blue = select(2, all:gsub('fill="rgb%(89,173,255%)"', ""))
local white = select(2, all:gsub('fill="rgb%(255,255,255%)" opacity="1.00"', ""))
ok("7 barres de notes bleues (une note coupee en 2 au raccord, une qui sonne en blanc)", blue >= 6, blue .. " bleues")
ok("une seule barre blanche (la note 64 qui sonne, pas l'autre 64)", select(2, all:gsub('fill="rgb%(255,255,255%)" opacity="1.00"', "")) == 1, select(2, all:gsub('fill="rgb%(255,255,255%)" opacity="1.00"', "")))
ok("etiquette MIDI 6", all:find(">MIDI 6<") ~= nil)
ok("IN1 en MIDI : pastille MIDI", all:find(">MIDI<") ~= nil)
os.execute("mkdir -p /tmp/w8")
local f = io.open("/tmp/w8/piano.svg", "w")
f:write('<svg xmlns="http://www.w3.org/2000/svg" width="1400" height="820"><rect width="1400" height="820" fill="black"/>\n' .. all .. '\n</svg>'); f:close()
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
