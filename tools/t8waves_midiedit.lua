-- 1er dec. : edition des notes d'un looper dans l'editeur MIDI de REAPER, en direct (8Waves, EDT). Faux REAPER + faux looper.
-- cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='NowUndo_8Waves.lua'; l.execute(open('../../../tools/t8waves_midiedit.lua').read())"
G = {}; EXT = {}; M = {}
gfx = setmetatable({ w = 1400, h = 820, x = 0, y = 0, mouse_x = 0, mouse_y = 0, mouse_cap = 0 }, { __index = function() return function() return 0 end end })
gfx.measurestr = function(s) return 6 * #tostring(s), 12 end
gfx.dock = function() return 0, 0, 0, 1400, 820 end
CH = 0; gfx.getchar = function() local c = CH; CH = 0; return c end
CLOCK = 100
local TR, ATEXIT = {}, nil
local ED = nil       -- take ouverte dans l'editeur MIDI
local SEL = {}
reaper = { gmem_attach = function() end, time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  defer = function(f) G.f = f end, gmem_read = function(a) return M[a] or 0 end, gmem_write = function(a, v) M[a] = v end,
  atexit = function(f) ATEXIT = f end }
for t = 1, 24 do TR[t] = { n = t, ext = {}, name = "", items = {} } end
reaper.CountTracks = function() return #TR end
reaper.GetTrack = function(_, n) return TR[n + 1] end
reaper.GetTrackName = function(tr) return true, tr.name end
reaper.InsertTrackAtIndex = function(n) table.insert(TR, n + 1, { ext = {}, name = "", items = {}, new = true }) end
reaper.DeleteTrack = function(tr) for k, t in ipairs(TR) do if t == tr then table.remove(TR, k); return end end end
reaper.GetSetMediaTrackInfo_String = function(tr, k, v, set)
  if k == "P_NAME" then if set then tr.name = v end return true, tr.name end
  local e = k:match("^P_EXT:(.*)"); if set then tr.ext[e] = v end; return true, tr.ext[e] or ""
end
reaper.SetMediaTrackInfo_Value = function(tr, k, v) tr[k] = v end
reaper.Track_GetPeakInfo = function() return 0 end
reaper.TrackFX_GetCount = function() return 0 end
local function newtake() return { notes = {}, ver = 0 } end
reaper.CreateNewMIDIItemInProj = function(tr, a, b)
  local it = { tr = tr, pos = a, len = b - a, take = newtake(), valid = true,
    chunk = "<ITEM\nPOSITION 0\n<SOURCE MIDI\nHASDATA 1 960 QN\nE 0 b0 7b 00\n>\n>" }
  tr.items[#tr.items + 1] = it; return it
end
reaper.GetItemStateChunk = function(it) return true, it.chunk end
reaper.SetItemStateChunk = function(it, c) it.chunk = c; G.chunk = c; G.ign = tonumber(c:match("IGNTEMPO 1 ([%d%.]+)")); return true end
reaper.GetActiveTake = function(it) return it.take end
reaper.SetMediaItemInfo_Value = function(it, k, v) it[k] = v end
reaper.GetSetMediaItemTakeInfo_String = function(tk, k, v) tk.name = v; return true, v end
reaper.UpdateItemInProject = function() end
reaper.UpdateArrange = function() end
reaper.PreventUIRefresh = function() end
reaper.Undo_BeginBlock = function() end
reaper.Undo_EndBlock = function() end
reaper.MIDI_CountEvts = function(tk) return #tk.notes, #tk.notes, 0, 0 end
reaper.MIDI_DeleteNote = function(tk, i) table.remove(tk.notes, i + 1); tk.ver = tk.ver + 1; return true end
reaper.MIDI_InsertNote = function(tk, sel, mu, a, b, ch, p, v) tk.notes[#tk.notes + 1] = { a = a, b = b, ch = ch, p = p, v = v, mu = mu }; tk.ver = tk.ver + 1; return true end
reaper.MIDI_Sort = function(tk) table.sort(tk.notes, function(x, y) return x.a < y.a end) end
reaper.MIDI_GetNote = function(tk, i) local n = tk.notes[i + 1]; if not n then return false end return true, false, n.mu, n.a, n.b, n.ch, n.p, n.v end
reaper.MIDI_GetHash = function(tk) return true, "h" .. tk.ver end
reaper.Main_OnCommand = function(c) if c == 40289 then SEL = {} elseif c == 40153 then ED = SEL[1] and SEL[1].take end end
reaper.SetMediaItemSelected = function(it, s) if s then SEL[#SEL + 1] = it end end
reaper.MIDIEditor_GetActive = function() return ED and "ed" or nil end
reaper.MIDIEditor_GetTake = function() return ED end
reaper.ValidatePtr2 = function(_, it) return it and it.valid end
reaper.GetMediaItem_Track = function(it) return it.tr end
reaper.DeleteTrackMediaItem = function(tr, it) it.valid = false; for k, x in ipairs(tr.items) do if x == it then table.remove(tr.items, k) end end end
reaper.CountTrackMediaItems = function(tr) return #tr.items end
CUR = 7.5; ZOOM = 0
reaper.GetCursorPosition = function() return CUR end
reaper.SetEditCurPos = function(t) CUR = t end
reaper.MIDIEditor_OnCommand = function(_, c) if c == 40466 then ZOOM = ZOOM + 1 end end
-- faux looper L2 (i = 1) : boucle 96000 (2 s a 48 kHz), temps 24000 (120 bpm), notes = {s, l, ky, v}
local SR, LEN, BEAT = 48000, 96000, 24000
local LP = { notes = { { 1000, 12000, 3 * 128 + 60, 100 + 128 * 2 }, { 48000, 6000, 3 * 128 + 64, 90 + 128 * 2 } }, hist = 0, sig = 1 }
local function lp_sig() LP.sig = LP.sig + 1; M[112000 + (1 * 3) * 20 + 11] = LP.sig end
local function lp_out() local w = 0
  for _, n in ipairs(LP.notes) do local o = 180016 + w * 4; M[o], M[o + 1], M[o + 2], M[o + 3] = n[1], n[2], n[3], n[4]; w = w + 1 end
  M[180002] = w; M[180003] = LEN; M[180004] = BEAT; M[180005] = SR end
local function looper()
  local gb = 1000 + 1 * 600
  if M[gb + 48] == 48 then
    local a = M[gb + 49]; M[gb + 48] = 0; LP.cmds = (LP.cmds or 0) + 1
    if a == 1 then LP.hist = LP.hist + 1; lp_out() elseif a == 2 then
      LP.notes = {}
      for k = 0, M[180002] - 1 do local o = 180016 + k * 4; local s = M[o] % LEN; LP.notes[#LP.notes + 1] = { s, M[o + 1], M[o + 2], M[o + 3] } end
      table.sort(LP.notes, function(x, y) return x[1] < y[1] end); lp_sig()
    else lp_out() end
    M[180006] = LP.sig; M[180000] = M[180007]
  end
end
for i = 0, 7 do local b = 1000 + i * 600; M[100 + i] = 1; M[b + 42] = 1; M[130 + i] = 99; M[b + 2] = 2; M[b + 46] = LEN; M[b + 45] = LEN; M[b + 22] = 1 end
lp_sig()
W8_TEST = {}
dofile(arg_path)
local E = W8_TEST.EDT
local fails = 0
local function ok(n, c, d) print(c and "OK  " or "FAIL", n, d or ""); if not c then fails = fails + 1 end end
local function frame(n) for _ = 1, n or 1 do CLOCK = CLOCK + .033; G.f(); looper() end end
E.start(1); frame(3)
ok("ouverture : une couche d'historique dans le looper", LP.hist == 1)
local it = E.item
ok("item cree sur une piste 'Dripsody edition' sans sortie", it and it.tr.name == "Dripsody edition" and it.tr.B_MAINSEND == 0 and it.tr.ext.dripsody_edit == "1")
ok("longueur de l'item = boucle (2 s)", it and math.abs(it.D_LENGTH - 2) < 1e-9)
ok("tempo de l'item = tempo de la boucle (120)", G.ign and math.abs(G.ign - 120) < 1e-6, G.ign)
local tk = it.take
ok("2 notes dans l'item", #tk.notes == 2)
ok("longueur de la source = boucle + marge au tempo de la boucle (4800 ticks)", G.chunk:find("\nE 4800 b0 7b 00") ~= nil)
local n1 = tk.notes[1]
ok("position / longueur en ppq (960 par temps)", math.abs(n1.a - 1000 / BEAT * 960) < 1e-6 and math.abs(n1.b - 13000 / BEAT * 960) < 1e-6)
ok("canal d'origine + velocite", n1.ch == 2 and n1.v == 100 and n1.p == 60)
ok("editeur MIDI ouvert sur l'item", ED == tk)
ok("vue zoomee sur la boucle", ZOOM == 1)
M[1000 + 600 + 47] = 25; frame(2)
ok("tete du looper = curseur d'edition (25 % de 2 s = 0,5 s)", math.abs(CUR - 0.5) < 1e-6, CUR)
M[1000 + 600 + 47] = 80; frame(1)
ok("le curseur suit la tete", math.abs(CUR - 1.6) < 1e-6, CUR)
local c0 = LP.cmds
frame(10); ok("rien n'est renvoye tant qu'on ne touche a rien", LP.cmds == c0)
-- l'utilisateur deplace la 1re note d'un temps et ajoute une note 67
tk.notes[1].a = tk.notes[1].a + 960; tk.notes[1].b = tk.notes[1].b + 960; tk.ver = tk.ver + 1
reaper.MIDI_InsertNote(tk, false, false, 1920, 2400, 2, 67, 80)
frame(6)
ok("modifs renvoyees au looper", #LP.notes == 3, #LP.notes)
local found
for _, n in ipairs(LP.notes) do if n[3] == 3 * 128 + 60 then found = n end end
ok("note deplacee d'un temps, instrument gardé", found and math.abs(found[1] - (1000 + BEAT)) < 1e-6)
local n67; for _, n in ipairs(LP.notes) do if (n[3] & 127) == 67 then n67 = n end end
ok("note ajoutee : instrument du canal (3), velocite + canal", n67 and (n67[3] >> 7) == 3 and n67[4] == 80 + 128 * 2 and math.abs(n67[1] - 48000) < 1e-6)
local c1 = LP.cmds
frame(20); ok("pas de rechargement apres notre propre envoi", LP.cmds == c1 and #tk.notes == 3)
-- note mutee dans l'editeur = pas jouee
tk.notes[3].mu = true; tk.ver = tk.ver + 1; frame(6)
ok("note mutee = retiree du looper", #LP.notes == 2)
-- overdub dans le looper : nouvelle note -> l'item est recharge
table.insert(LP.notes, { 70000, 3000, 3 * 128 + 72, 110 + 128 * 2 }); lp_sig()
frame(30)
local has72 = false; for _, n in ipairs(tk.notes) do if n.p == 72 then has72 = true end end
ok("note ajoutee dans le looper (overdub / undo) = item recharge", has72 and #tk.notes == 3, #tk.notes)
-- fermeture de l'editeur : fin, item et piste retires
ED = nil; frame(50)
ok("editeur ferme = fin de l'edition", not E.on)
ok("curseur de l'utilisateur remis en place", CUR == 7.5, CUR)
ok("item et piste d'edition supprimes", not it.valid and TR[#TR].name ~= "Dripsody edition")
-- looper vide : refus
E.start(1); LEN = 0
do local gb = 1000 + 600; end
M[180002] = 0
local old = lp_out; lp_out = function() M[180002] = -1 end
frame(3)
ok("looper vide : pas d'edition", not E.on and E.item == nil)
lp_out = old
-- avec js_ReaScriptAPI : editeur ouvert mais sans le focus (GetActive = nil) = l'edition continue
LEN = 96000; lp_out = old
reaper.JS_MIDIEditor_ListAll = function() return ED and 1 or 0, ED and "0x1234" or "" end
reaper.JS_Window_HandleFromAddress = function(a) return a == 0x1234 and "h" or nil end
reaper.MIDIEditor_GetActive = function() return nil end
E.start(1); frame(4)
ok("JS : ouverture", E.on and ED == E.item.take)
frame(60); ok("JS : editeur sans le focus = l'edition continue", E.on)
ED = nil; frame(50); ok("JS : editeur ferme = fin", not E.on)
print(fails == 0 and "TOUT OK" or (fails .. " ECHEC(S)"))
