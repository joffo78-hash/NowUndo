-- banc Dripsody SL25 : faux REAPER, evenements MIDI simules
local G, ES, OUT, EV, SEQ, TR = {}, {}, {}, {}, 0, {}
local T = 100
local deferred
local function gw(a, v) G[a] = v end
for i = 1, 8 do G[1000 + (i-1)*600] = 1; G[130 + i - 1] = T; G[1000+(i-1)*600+2] = 2; G[1000+(i-1)*600+22] = 1; G[1000+(i-1)*600+46]=48000; G[1000+(i-1)*600+45]=48000 end
for i = 1, 30 do TR[i] = { arm = 0, mon = 0, name = "T" .. i } end
ENA = { [0x2000000 + 1 * 2 + 1] = true }   -- piste 25 : container (effet 0) de 5 instruments, slot 1 actif ; adresse slot i = 0x2000000 + i*2 + 1
local function on(i) return ENA[0x2000000 + i * 2 + 1] == true end
reaper = {
  time_precise = function() return T end,
  gmem_attach = function() end, gmem_read = function(a) return G[a] or 0 end, gmem_write = gw,
  GetExtState = function(s, k) return ES[s .. "/" .. k] or "" end,
  SetExtState = function(s, k, v) ES[s .. "/" .. k] = v end,
  GetNumMIDIOutputs = function() return 1 end, GetMIDIOutputName = function() return true, "SL MkII Port 2" end,
  GetNumMIDIInputs = function() return 1 end, GetMIDIInputName = function() return true, "SL MkII Port 2" end,
  SendMIDIMessageToHardware = function(p, m) OUT[#OUT + 1] = m end,
  MIDI_GetRecentInputEvent = function(i) local e = EV[#EV - i]; if not e then return 0 end return e[1], e[2], 0, 0 end,
  ShowMessageBox = function(m) print("MSG", m) end, ShowConsoleMsg = print,
  defer = function(f) deferred = f end, atexit = function() end,
  CountTracks = function() return 30 end, GetTrack = function(_, i) return TR[i + 1] end,
  TrackFX_GetInstrument = function(tr) return tr.inst end,
  TrackFX_GetCount = function(tr) return tr == TR[25] and 1 or 0 end,
  TrackFX_GetNamedConfigParm = function(tr, c, k) if tr == TR[25] and c == 0 and k == "container_count" then return true, "5" end return false, "" end,
  TrackFX_GetEnabled = function(tr, a) return ENA[a] == true end,
  TrackFX_SetEnabled = function(tr, a, v) ENA[a] = v end,
  TrackFX_GetFXName = function(tr, a) return true, "VSTi: Synth " .. ((a - 0x2000000 - 1) // 2) end,
  GetTrackName = function(tr) return true, tr.name end,
  GetMediaTrackInfo_Value = function(tr, k) if k == "I_RECARM" then return tr.arm elseif k == "I_RECMON" then return tr.mon end return tr[k] or 0 end,
  SetMediaTrackInfo_Value = function(tr, k, v) if k == "I_RECARM" then tr.arm = v elseif k == "I_RECMON" then tr.mon = v else tr[k] = v end end,
  SLIDER2DB = function(x) return (x - 716.2) / 716.2 * 60 end,
}
local function send(a, b, c) SEQ = SEQ + 1; EV[#EV + 1] = { SEQ, string.char(a, b, c) } end
dofile("NowUndo/Scripts/V3.21/NowUndo_SL25.lua")
local function tick() T = T + 0.03; for i = 1, 8 do G[130+i-1] = T end; deferred() end
tick()
local ok = 0
local function check(c, m) if c then ok = ok + 1 else print("ECHEC", m) end end
-- REC sur le looper selectionne (1)
send(0xB0, 0x35, 1); send(0xB0, 0x35, 0); tick()
check(G[1000 + 48] == 1 and G[951] == 1048, "REC -> cmd 1 + heure d'appui")
-- groupe : L1 et L3 dans le groupe 2
G[6001] = 2; G[6003] = 2; G[1048] = 0
send(0xB0, 0x32, 1); tick()
check(G[1048] == 3 and G[1000 + 2*600 + 48] == 3 and (G[1000+600+48] or 0) == 0, "Stop/Play sur le groupe")
-- shift + stop = clear
send(0xB0, 0x37, 1); send(0xB0, 0x32, 1); send(0xB0, 0x37, 0); tick()
check(G[1048] == 37, "Shift+Stop = Mute")
-- encodeur 1 page 1 (Out Vol) +5 crans : L1 et L3 suivent
G[1180] = 0; G[1000+1200+180] = 0
send(0xB0, 0x38, 5); tick()
check(G[1180] == 22 and math.abs(G[1181] - 1.05) < 1e-6 and G[1000+1200+180] == 22, "encodeur Out Vol + groupe : " .. tostring(G[1181]))
-- selection du looper 4
send(0xB0, 0x2B, 1); tick()
check(ES["NowUndo_VLcmd/q"]:find("sel_4"), "selection -> sel_4")
-- shift + select 4 = page SLICER
send(0xB0, 0x37, 1); send(0xB0, 0x2B, 1); send(0xB0, 0x37, 0); tick()
check(ES["NowUndo_VLcmd/q"]:find("sel_4") and not ES["NowUndo_VLcmd/q"]:find("sel_4.*sel_4"), "shift+select ne selectionne pas")
-- fader 5 = Out Vol L5
G[1000+4*600+180] = 0
send(0xB0, 0x14, 127); tick()
check(G[1000+4*600+180] == 22 and G[1000+4*600+181] == 2, "fader 5 -> L5 out vol 2")
-- instrument : petit bouton tap -> slot suivant du container de la piste 25 (les autres bypasses)
send(0xB0, 0x57, 1); send(0xB0, 0x57, 0); tick()
check(on(2) and not on(1) and TR[25].arm == 1, "instrument suivant = slot 2, piste 25 armee")
send(0xB0, 0x57, 1); send(0xB0, 0x2C, 1); send(0xB0, 0x57, 0); tick()
check(on(5) and not on(2), "tenu + selection 5 = slot 5")
send(0xB0, 0x57, 1); send(0xB0, 0x57, 0); tick()
check(on(1) and not on(5), "suivant depuis le dernier = slot 1")
ENA[0x2000000 + 1 * 2 + 1] = false; ENA[0x2000000 + 3 * 2 + 1] = true; T = T + 1; tick()   -- un rush "instru 3" a change le slot
send(0xB0, 0x57, 1); send(0xB0, 0x57, 0); tick()
check(on(4) and not on(3), "suit un changement exterieur (rush) : 3 -> 4")
-- bouton 7 = Clear du looper selectionne
local sl = tonumber(ES["nowundo_vl/sel_looper"] or "1") or 1
local mb = 1000 + (sl - 1) * 600
G[mb + 48] = 0; send(0xB0, 0x36, 1); send(0xB0, 0x36, 0); tick()
check(G[mb + 48] == 2, "bouton 7 = Clear")
-- double appui sur Clear = Clear Full des 8 loopers
for i = 1, 8 do G[1000 + (i-1)*600 + 48] = 0 end
T = T + 1; send(0xB0, 0x36, 1); send(0xB0, 0x36, 0); tick(); send(0xB0, 0x36, 1); send(0xB0, 0x36, 0); tick()
local allf = true; for i = 1, 8 do if G[1000 + (i-1)*600 + 48] ~= 11 then allf = false end end
check(allf, "double Clear = Clear Full des 8")
-- Shift + Rewind = Slicer, Shift + Forward = Cloud
local sb = 1000 + ((tonumber(ES["nowundo_vl/sel_looper"] or "1") or 1) - 1) * 600
G[sb + 48] = 0; send(0xB0, 0x37, 1); send(0xB0, 0x30, 1); tick()
check(G[sb + 48] == 6, "Shift+Rewind = Slicer")
G[sb + 48] = 0; send(0xB0, 0x31, 1); send(0xB0, 0x37, 0); tick()
check(G[sb + 48] == 7, "Shift+Forward = Cloud")
-- bouton 0x55 = Beat Repeat ; BR actif -> encodeur 8 = frequence (param 59, pas de 1)
local bb = 1000 + ((tonumber(ES["nowundo_vl/sel_looper"] or "1") or 1) - 1) * 600
G[bb + 48] = 0; send(0xB0, 0x55, 1); tick()
check(G[bb + 48] == 33, "appui 0x55 = Beat Repeat on")
G[bb + 48] = 0; G[bb + 189] = 1; send(0xB0, 0x55, 0); tick()
check(G[bb + 48] == 33, "relachement 0x55 = Beat Repeat off")
G[bb + 189] = 1; G[bb + 25] = 3; G[bb + 180] = 0
send(0xB0, 0x3F, 2); tick()
check(G[bb + 180] == 59 and G[bb + 181] == 4, "BR actif : encodeur 8 = BR Freq 1/4 -> 1/6")
G[bb + 194] = 0.5; G[bb + 180] = 0; G[bb + 195] = 0; G[bb + 197] = 0
send(0xB0, 0x3E, 10); tick()
check(G[bb + 180] == 60 and math.abs(G[bb + 181] - 0.55) < 1e-6, "BR actif : encodeur 7 = BR Dry/Wet")
G[bb + 189] = 0
-- ecran : un message SysEx Ableton envoye
local sx = 0; for _, m in ipairs(OUT) do if m:sub(1, 10) == "\xF0\x00\x20\x29\x03\x03\x12\x00\x04\x00" then sx = sx + 1 end end
check(sx > 4, "ecran mis a jour")
print("OK " .. ok .. "/20")
-- knob 3 = volume de l'entree 3 (piste 4)
send(0xB0, 0x0A, 127); tick()
check(TR[4].D_VOL and TR[4].D_VOL > 1, "knob 3 -> volume piste 4 (" .. tostring(TR[4].D_VOL) .. ")")
-- page contextuelle : Cloud actif sur le looper selectionne (L4) -> page CLOUD ; coupe -> LOOPER
ES["nowundo_vl/sel_looper"] = "4"; tick()
G[1000+3*600+24] = 1; tick()
send(0xB0, 0x44, 127); tick()
check(G[1000+3*600+180] == 38, "Cloud actif -> page CLOUD (X = Pos)")
G[1000+3*600+24] = 0; G[1000+3*600+180] = 0; tick()
G[1000+3*600+8] = 1; tick()
-- pad XY : page SLICER (4) active par le Slicer ; X = Rate (param 15, 0..5 par pas de 1)
G[1000+3*600+180] = 0
ES["nowundo_vl/sel_looper"] = "4"
send(0xB0, 0x44, 127); tick()
check(G[1000+3*600+180] == 15 and G[1000+3*600+181] == 5, "XY : X = Slicer Rate max sur L4")
print("OK " .. ok .. "/23")
