-- 1er dec. : ENTREES = container 1 reserve aux instruments (VST + tap) puis 4 containers d'effets ; aux = pistes 20-23.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 -c "import lupa.lua54 as L; l=L.LuaRuntime(); l.globals().arg_path='virtuallaunchpad_main.lua'; l.execute(open('../../../tools/tinstr_cont.lua').read())"
VL_TEST = true; VL_TEST_INSTR = true
EXT = {}; GM = {}; CLOCK = 100; PEXT = {}
local TR = {}
for i = 1, 24 do TR[i] = { idx = i, I_RECARM = 0, I_RECMON = 0, I_NCHAN = 2, sends = {}, ext = {}, fx = {} } end
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  GetProjExtState = function(_, a, k) return 1, PEXT[a .. "/" .. k] or "" end, SetProjExtState = function(_, a, k, v) PEXT[a .. "/" .. k] = v end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/tmp" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  defer = function() end, atexit = function() end, ShowConsoleMsg = function() end, file_exists = function() return false end,
  EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
reaper.EnumProjects = function() return "P1" end
reaper.CountTracks = function() return #TR end
reaper.GetTrack = function(_, i) return TR[i + 1] end
reaper.GetMediaTrackInfo_Value = function(t, k) return t[k] or 0 end
reaper.SetMediaTrackInfo_Value = function(t, k, v) t[k] = v end
reaper.GetSetMediaTrackInfo_String = function(t, k, v, set) if set then t.ext[k] = v return true, v end return t.ext[k] ~= nil, t.ext[k] or "" end
reaper.GetTrackNumSends = function(t) return #t.sends end
reaper.GetTrackName = function(t) return true, "piste " .. t.idx end
reaper.GetNumMIDIInputs = function() return 0 end
-- arbre d'effets : noeud = { name, kids = {...} (container) }, adresses REAPER : 1er niveau = index, enfant n du container c = 0x2000000 + (n+1)*(N+1) + (c+1)
local function C(name, kids) return { name = name, kids = kids or {} } end
local function F(name) return { name = name } end
local function node(t, a)
  local N = #t.fx
  if a < 0x2000000 then return t.fx[a + 1], t.fx, a + 1 end
  local r = a - 0x2000000; local c = (r % (N + 1)) - 1; local n = math.floor(r / (N + 1)) - 1
  local par = t.fx[c + 1]; return par.kids[n + 1], par.kids, n + 1, c, n
end
reaper.TrackFX_GetCount = function(t) return #t.fx end
reaper.TrackFX_GetFXName = function(t, a) local x = node(t, a); return true, x and x.name or "" end
reaper.TrackFX_GetInstrument = function() return -1 end
reaper.TrackFX_GetNamedConfigParm = function(t, a, k)
  local x = node(t, a); if not x then return false, "" end
  if k == "container_count" then if x.kids then return true, tostring(#x.kids) end return false, "" end
  local n = k:match("^container_item%.(%d+)$")
  if n and x.kids then return true, tostring(0x2000000 + (tonumber(n) + 1) * (#t.fx + 1) + (a + 1)) end
  if k == "fx_type" then return true, ((x.orig or x.name):match("^(%w+): ") or "") end
  if k == "fx_name" then return true, x.orig or x.name end
  if k == "fx_ident" then return true, x.ident or "" end
  return false, ""
end
reaper.TrackFX_AddByName = function(t, nm, rec, inst)
  if nm == "JS:NU_MidiTap.jsfx" then
    if inst == -1 then t.fx[#t.fx + 1] = F("JS: Dripsody MIDI Tap"); return #t.fx - 1 end
    local pos = -1000 - inst; table.insert(t.fx, pos + 1, F("JS: Dripsody MIDI Tap")); return pos
  end
  return -1
end
reaper.TrackFX_CopyToTrack = function(t, src, t2, dest, move)
  local x, lst, i = node(t, src); local N = #t.fx
  local r = dest - 0x2000000; local c = (r % (N + 1)) - 1; local n = math.floor(r / (N + 1)) - 1
  local par = t.fx[c + 1]; table.insert(par.kids, n + 1, x); if move then table.remove(lst, i) end
end
reaper.TrackFX_Delete = function(t, a) local _, lst, i = node(t, a); table.remove(lst, i) end
PAR = {}
reaper.TrackFX_GetParam = function(t, a, p) return PAR[t.idx .. ":" .. a] or 0 end
reaper.TrackFX_SetParam = function(t, a, p, v) PAR[t.idx .. ":" .. a] = v; return true end
reaper.TrackFX_GetEnabled = function(t, a) local x = node(t, a); return x and not x.off end
reaper.TrackFX_SetEnabled = function(t, a, v) local x = node(t, a); if x then x.off = not v end end
local fails, n = 0, 0
local function ok(nm, c, d) n = n + 1; if not c then fails = fails + 1 end; print(c and "OK  " or "FAIL", nm, d or "") end
local function dump(t) local s = {} for _, x in ipairs(t.fx) do local k = {} for _, y in ipairs(x.kids or {}) do k[#k + 1] = y.name end
  s[#s + 1] = x.name .. (x.kids and ("[" .. table.concat(k, ", ") .. "]") or "") end return table.concat(s, " | ") end
-- IN1 (piste 2) : nouvelle disposition, VST dans le container 1, tap pas encore pose
TR[2].fx = { C("Instrument", { F("VST3i: OB-Xd") }), C("FX1", { F("JS: Delay") }), C("FX2"), C("FX3"), C("FX4") }
-- IN2 (piste 3) : nouvelle disposition, ancien tap reste a la fin de la piste (mal place)
TR[3].fx = { C("Synth", { F("VSTi: PG-8X") }), C("FX1"), C("FX2"), C("FX3"), C("FX4"), F("JS: Dripsody MIDI Tap") }
-- IN3 (piste 4) : ancienne disposition (4 containers, puis tap + VST)
TR[4].fx = { C("FX1"), C("FX2"), C("FX3"), C("FX4"), F("JS: Dripsody MIDI Tap"), F("VSTi: DX7") }
-- IN4 (piste 5) : container d'instrument encore vide + 4 containers
TR[5].fx = { C("Instrument"), C("FX1"), C("FX2"), C("FX3"), C("FX4") }
-- IN5 (piste 6) : tout RENOMME (container, VST, tap) : rien ne doit bouger
TR[6].fx = { C("Mon synthe", { { name = "Notes", ident = "C:/REAPER/Effects/Dripsody/NowUndo/NU_MidiTap.jsfx" }, { name = "Lead", orig = "VSTi: Diva (u-he)" } }),
  C("Grain"), C("Echo"), C("Filtre"), C("Verb") }
for pass = 1, 3 do CLOCK = CLOCK + 5; VL.instr_tick(CLOCK) end
print("IN1 : " .. dump(TR[2])); print("IN2 : " .. dump(TR[3])); print("IN3 : " .. dump(TR[4]))
ok("IN1 : tap pose DANS le container 1, juste avant le VST", TR[2].fx[1].kids[1].name:find("MIDI Tap") and TR[2].fx[1].kids[2].name == "VST3i: OB-Xd" and #TR[2].fx == 5)
ok("IN1 : tap numerote 1", PAR["2:" .. (0x2000000 + 1 * 6 + 1)] == 1)
ok("IN2 : ancien tap de fin de piste retire, nouveau dans le container 1", #TR[3].fx == 5 and TR[3].fx[1].kids[1].name:find("MIDI Tap") ~= nil and TR[3].fx[1].kids[2].name == "VSTi: PG-8X")
ok("IN3 (ancienne disposition) : tap inchange devant le VST", #TR[4].fx == 6 and TR[4].fx[5].name:find("MIDI Tap") and TR[4].fx[6].name == "VSTi: DX7")
local LPFslot = function(t, s) return VL._test_fx_slot and VL._test_fx_slot(t, s) end
-- slots d'effets des entrees (Launchpad : pads D5-D8 / page Effets)
VL.set_fx_present = VL.set_fx_present or function() end
local function slot_name(t, s)
  local seen = 0
  return nil
end
-- on passe par apply_fx : activer le slot 1 de chaque entree doit allumer FX1 (pas le container d'instrument)
for _, t in ipairs({ TR[2], TR[3], TR[4], TR[5] }) do for _, x in ipairs(t.fx) do x.off = true end end
rawset(_G, "VL_TEST", nil)
VL.apply_fx({ { kind = "input", id = 1, slot = 1, enabled = true, present = true }, { kind = "input", id = 2, slot = 2, enabled = true, present = true },
  { kind = "input", id = 3, slot = 1, enabled = true, present = true }, { kind = "input", id = 4, slot = 4, enabled = true, present = true } })
rawset(_G, "VL_TEST", true)
local function on(t) local s = {} for _, x in ipairs(t.fx) do if not x.off then s[#s + 1] = x.name end end return table.concat(s, ",") end
print("allumes : IN1 " .. on(TR[2]) .. " ; IN2 " .. on(TR[3]) .. " ; IN3 " .. on(TR[4]) .. " ; IN4 " .. on(TR[5]))
ok("slot 1 de IN1 = FX1 (le container d'instrument est saute)", on(TR[2]) == "FX1")
ok("slot 2 de IN2 = FX2", on(TR[3]) == "FX2")
ok("ancienne disposition : slot 1 = 1er container", on(TR[4]) == "FX1")
ok("container d'instrument vide (5 containers) : slot 4 = FX4", on(TR[5]) == "FX4")
print("IN5 : " .. dump(TR[6]))
ok("IN5 renomme : tap reconnu, pas de 2e tap, rien de deplace", #TR[6].fx == 5 and #TR[6].fx[1].kids == 2 and TR[6].fx[1].kids[1].name == "Notes")
ok("IN5 renomme : tap numerote 5", PAR["6:" .. (0x2000000 + 1 * 6 + 1)] == 5)
for _, x in ipairs(TR[6].fx) do x.off = true end
rawset(_G, "VL_TEST", nil); VL.apply_fx({ { kind = "input", id = 5, slot = 1, enabled = true, present = true } }); rawset(_G, "VL_TEST", true)
ok("IN5 renomme : slot 1 = 2e container (Grain)", on(TR[6]) == "Grain")
-- IN6 (piste 7) : REAPER qui rangerait le tap APRES le VST (cas defavorable) : au plus 2 essais, pas de boucle
TR[7].fx = { C("Inst", { F("VSTi: Pianoteq") }), C("A"), C("B"), C("C"), C("D") }
local cp_ok = reaper.TrackFX_CopyToTrack
reaper.TrackFX_CopyToTrack = function(t, src, t2, dest, move)
  if t ~= TR[7] then return cp_ok(t, src, t2, dest, move) end
  local x, lst, i = node(t, src); table.insert(t.fx[1].kids, x); table.remove(lst, i)
end
local adds = 0; local ab = reaper.TrackFX_AddByName
reaper.TrackFX_AddByName = function(t, ...) if t == TR[7] then adds = adds + 1 end return ab(t, ...) end
for pass = 1, 8 do CLOCK = CLOCK + 5; VL.instr_tick(CLOCK) end
print("IN6 : " .. dump(TR[7]) .. "  (ajouts : " .. adds .. ")")
ok("tap mal range par REAPER : 2 essais maximum, puis on n'y touche plus", adds == 2 and #TR[7].fx[1].kids == 2)
ok("aux = pistes 20 a 23", VL.config.aux_track_first == 20)
print(string.format("%d / %d OK", n - fails, n))
