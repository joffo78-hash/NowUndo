-- 9 dec. : pad GROUP tenu (pas de tap au relachement), REVERSE long = auto rev seul, REC long, RESTART enchaines / long.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/t9dec.lua virtuallaunchpad_main.lua (lupa)
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 0 end, defer = function() end, atexit = function() end,
  ShowConsoleMsg = function() end, file_exists = function() return false end, EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
local VL = dofile(arg_path)
local S = VL.S
local fails = 0
local function ck(c, m) print((c and "OK   " or "ECHEC") .. " " .. m); if not c then fails = fails + 1 end end
local function tick() CLOCK = CLOCK + 0.033; VL.tick(CLOCK) end
VL.assign_group(1, 1); VL.assign_group(2, 1); VL.assign_group(3, 1); VL.select_looper(2)
VL.assign_group(1, 1); VL.assign_group(2, 1); VL.select_looper(2); tick()
-- tap court sur GROUP : comportement inchange
local s0, g0 = S.sel_looper, S.sel_group
VL.on_pad_pressed(1, 9, CLOCK); CLOCK = CLOCK + 0.2; tick(); VL.on_pad_released(1, 9, CLOCK); tick()
ck(S.sel_group ~= g0 or S.sel_looper ~= s0, "tap court sur GROUP : agit toujours (selection change)")
VL.select_looper(2); tick(); s0, g0 = S.sel_looper, S.sel_group
VL.on_pad_pressed(1, 9, CLOCK); CLOCK = CLOCK + 1.5; tick(); VL.on_pad_released(1, 9, CLOCK); tick()
ck(S.sel_group == g0 and S.sel_looper == s0, "GROUP tenu 1,5 s : selection inchangee au relachement")
local sent = {}
local ob = VL.backend.send
VL.backend.send = function(i, a, v) sent[#sent+1] = i..":"..a; return ob(i,a,v) end
VL.on_pad_pressed(7, 4, CLOCK); tick(); local n1 = #sent
CLOCK = CLOCK + 0.3; tick(); VL.on_pad_released(7, 4, CLOCK); tick()
ck(#sent == n1 and n1 >= 1, "REVERSE court : reverse seul (L1 L2) " .. table.concat(sent, " "))
sent = {}
VL.on_pad_pressed(7, 4, CLOCK); for k = 1, 40 do tick() end; VL.on_pad_released(7, 4, CLOCK); tick()
ck(select(2, table.concat(sent, " "):gsub("reverse", "")) == 2 * n1 and select(2, table.concat(sent, " "):gsub("auto_rev", "")) == n1, "REVERSE long : reverse annule + auto rev : " .. table.concat(sent, " "))
-- 9 dec. (3) : faux JSFX : boite de commande +48 (seule la derniere ecrite passe), 4 = reverse, 5 = ping-pong, etat publie en +17 / +18
local JS = {}
for i = 1, 3 do JS[i] = { rev = 0, pp = 0, seq = "" }; GM[1000 + (i - 1) * 600 + 48] = 0; GM[1000 + (i - 1) * 600 + 2] = 2; GM[100 + i - 1] = i end
local function jsfx()
  for i = 1, 3 do local b = 1000 + (i - 1) * 600; local c = GM[b + 48] or 0; local J = JS[i]
    if c > 0 then J.seq = J.seq .. c .. " "; GM[b + 48] = 0
      if c == 4 then J.rev = 1 - J.rev elseif c == 5 then J.pp = 1 - J.pp end end
    GM[b + 17] = J.rev; GM[b + 18] = J.pp; GM[b + 46] = 48000 end
end
local function step() CLOCK = CLOCK + 0.033; VL.tick(CLOCK); if VL.poll_looper_feedback then VL.poll_looper_feedback() end; jsfx() end
local function press(dur) VL.on_pad_pressed(7, 4, CLOCK); jsfx(); local t0 = CLOCK; while CLOCK - t0 < dur do step() end
  VL.on_pad_released(7, 4, CLOCK); for k = 1, 15 do step() end end
local function st(i) return (JS[i].pp == 1 and "AUTO" or (JS[i].rev == 1 and "REV" or "NORMAL")) end
for k = 1, 5 do step() end
press(0.2); ck(st(1) == "REV" and st(2) == "REV", "court : Reverse (" .. st(1) .. ")")
press(0.2); ck(st(1) == "NORMAL", "court : Normal (" .. st(1) .. ")")
press(1.3); ck(st(1) == "AUTO" and JS[1].rev == 0 and st(2) == "AUTO", "long : Auto Reverse, reverse annule (" .. st(1) .. " rev=" .. JS[1].rev .. ")")
ck(VL.rev_led() == "warn", "LED orange en Auto Reverse (" .. tostring(VL.rev_led()) .. ")")
press(0.2); ck(st(1) == "NORMAL" and st(2) == "NORMAL", "court en Auto Reverse : retour Normal (" .. st(1) .. ")")
ck(VL.rev_led() == "idle", "LED eteinte en Normal (" .. tostring(VL.rev_led()) .. ")")
press(0.2); press(1.3); ck(st(1) == "AUTO", "Reverse puis long : Auto Reverse (" .. st(1) .. ", sens d'avant l'appui garde)")
press(1.3); ck(st(1) == "NORMAL", "long en Auto Reverse : sortie, l'appui long ne relance pas (" .. st(1) .. ")")
for i = 1, 3 do local b = 1000 + (i - 1) * 600; GM[b + 2] = 0; GM[b + 46] = 0; GM[b + 17] = 0; GM[b + 18] = 0; GM[100 + i - 1] = 0 end
VL.poll_looper_feedback(); for i = 1, 3 do S.loopers[i].length = 0 end
for i = 1, 8 do VL.assign_group(i, 0) end; tick()
local sent = {}
local ob = VL.backend.send
VL.backend.send = function(i, a, v) sent[#sent+1] = i..":"..a; return ob(i,a,v) end
VL.select_looper(1); tick()
-- REC long sur looper vide : prise annulee + bascule du mode
local m0 = VL.rec_dub
VL.on_pad_pressed(8, 8, CLOCK); for k = 1, 40 do tick() end; VL.on_pad_released(8, 8, CLOCK); tick()
ck(VL.rec_dub ~= m0, "REC long looper vide : mode REC>DUB bascule (" .. tostring(VL.rec_dub) .. ")")
ck(table.concat(sent, " "):find("1:clear", 1, true) ~= nil, "REC long looper vide : prise annulee + clear : " .. table.concat(sent, " "))
-- file MIDI Learn rec_long_<masque>
m0 = VL.rec_dub; EXT["NowUndo_VLcmd/q"] = string.format("rec_long_%d\t%.3f\n", 6, CLOCK); sent = {}; tick()
ck(VL.rec_dub ~= m0, "MIDI Learn rec_long_6 : bascule")
ck(table.concat(sent, " "):find("2:clear", 1, true) and table.concat(sent, " "):find("3:clear", 1, true), "MIDI Learn rec_long_6 : vise L2 et L3 : " .. table.concat(sent, " "))
-- RESTART : appuis enchaines = pas de restart des 8
for i = 1, 8 do S.loopers[i].length = 1000 end
sent = {}
for k = 1, 3 do VL.on_pad_pressed(7, 3, CLOCK); CLOCK = CLOCK + 0.05; tick(); VL.on_pad_released(7, 3, CLOCK); CLOCK = CLOCK + 0.1; tick() end
ck(#sent == 3, "3 RESTART enchaines : 3 envois au looper 1 seul (" .. table.concat(sent, " ") .. ")")
sent = {}
VL.on_pad_pressed(7, 3, CLOCK); for k = 1, 40 do tick() end; VL.on_pad_released(7, 3, CLOCK); tick()
ck(#sent == 9, "RESTART long : 1 + les 8 (" .. #sent .. ")")
print(fails == 0 and "TOUT OK" or (fails .. " echec(s)"))
