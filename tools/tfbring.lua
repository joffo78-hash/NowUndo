-- 9 dec. : reinjection 1 -> 2 -> 3 -> 1 : envois a 0 dB (plus de -6 dB automatique) et volume regle a la main garde.
-- Usage : cd NowUndo/Scripts/V3.21 && python3 ../../../tools/luarun.py ../../../tools/tfbring.lua virtuallaunchpad_main.lua
VL_TEST = true
EXT = {}; GM = {}; CLOCK = 100
local TR = {}
for n = 1, 25 do TR[n] = { n = n, sends = {}, info = { B_MAINSEND = 1, B_MUTE = 0 }, str = {} } end
local SKEYS = { B_MUTE = 0, D_VOL = 1, D_PAN = 0, I_SENDMODE = 0, I_SRCCHAN = 0, I_DSTCHAN = 0, I_MIDIFLAGS = 0 }
reaper = setmetatable({
  time_precise = function() return CLOCK end,
  GetExtState = function(a, k) return EXT[a .. "/" .. k] or "" end, SetExtState = function(a, k, v) EXT[a .. "/" .. k] = v end,
  HasExtState = function(a, k) return EXT[a .. "/" .. k] ~= nil end, DeleteExtState = function(a, k) EXT[a .. "/" .. k] = nil end,
  gmem_read = function(a) return GM[a] or 0 end, gmem_write = function(a, v) GM[a] = v end, gmem_attach = function() end,
  GetResourcePath = function() return "/nonexistent" end, GetOS = function() return "Win64" end,
  get_action_context = function() return false, "/nonexistent/x.lua" end,
  CountTracks = function() return 25 end, GetTrack = function(_, i) return TR[i + 1] end,
  GetTrackName = function(tr) return true, "T" .. tr.n end,
  GetTrackNumSends = function(tr, cat) return #tr.sends end,
  GetTrackSendInfo_Value = function(tr, cat, i, k)
    local s = tr.sends[i + 1]; if not s then return 0 end
    if k == "P_DESTTRACK" then return s.dst end
    return s[k] or 0
  end,
  SetTrackSendInfo_Value = function(tr, cat, i, k, v) local s = tr.sends[i + 1]; if s then s[k] = v end return true end,
  CreateTrackSend = function(src, dst)
    local s = { dst = dst }; for k, v in pairs(SKEYS) do s[k] = v end
    src.sends[#src.sends + 1] = s; return #src.sends - 1
  end,
  GetMediaTrackInfo_Value = function(tr, k) return tr.info[k] or 0 end,
  SetMediaTrackInfo_Value = function(tr, k, v) tr.info[k] = v return true end,
  GetSetMediaTrackInfo_String = function(tr, k, v, set) if set then tr.str[k] = v return true, v end return true, tr.str[k] or "" end,
  defer = function() end, atexit = function() end, UpdateArrange = function() end,
  ShowConsoleMsg = function() end, file_exists = function() return false end, EnumerateFiles = function() return nil end,
}, { __index = function() return function() return 0 end end })
gfx = setmetatable({ w = 800, h = 600 }, { __index = function() return function() return 0 end end })
for i = 0, 7 do local b = 1000 + i * 600; GM[100 + i] = 1; GM[130 + i] = 99; GM[b + 42] = 1; GM[b + 2] = 0; GM[b + 46] = 0 end
local VL = dofile(arg_path)
local S = VL.S
local function LP(i) return TR[10 + i] end
local function snd(a, b) for _, s in ipairs(LP(a).sends) do if s.dst == LP(b) then return s end end end
local function db(v) return v > 0 and 20 * math.log(v, 10) or -150 end
local ok = true
local function check(c, msg) print((c and "OK   " or "ECHEC ") .. msg); ok = ok and c end
VL_TEST = nil
S.routing.l_l[1][2] = true; S.routing.l_l[2][3] = true; S.routing.l_l[3][1] = true
VL.apply_routing()
for _, e in ipairs({ { 1, 2 }, { 2, 3 }, { 3, 1 } }) do
  local s = snd(e[1], e[2])
  check(s and s.B_MUTE == 0 and math.abs(db(s.D_VOL)) < 0.01, string.format("L%d -> L%d ouvert a %.1f dB", e[1], e[2], s and db(s.D_VOL) or -999))
end
-- volume regle a la main : garde apres un autre changement de routing
snd(2, 3).D_VOL = 10 ^ (-2 / 20)
S.routing.l_l[4][5] = true; VL.apply_routing()
check(math.abs(db(snd(2, 3).D_VOL) + 2) < 0.01, string.format("volume a la main garde : %.1f dB", db(snd(2, 3).D_VOL)))
-- projet d'avant : envoi reste a -6 dB automatique -> remis a 0 dB
snd(3, 1).D_VOL = 10 ^ (-6 / 20); VL.apply_routing()
check(math.abs(db(snd(3, 1).D_VOL)) < 0.01, string.format("ancien -6 dB automatique remis a %.1f dB", db(snd(3, 1).D_VOL)))
-- fermer puis rouvrir : remis a 0 dB
S.routing.l_l[2][3] = false; VL.apply_routing(); check(snd(2, 3).B_MUTE == 1, "L2 -> L3 ferme (mute)")
S.routing.l_l[2][3] = true; VL.apply_routing(); check(snd(2, 3).B_MUTE == 0 and math.abs(db(snd(2, 3).D_VOL)) < 0.01, "rouvert a 0 dB")
-- ancienne politique encore possible
S.cfg.feedback_policy = "attenuate"; S.routing.l_l[1][2] = false; VL.apply_routing(); S.routing.l_l[1][2] = true; VL.apply_routing()
check(math.abs(db(snd(1, 2).D_VOL) + 6) < 0.01, string.format("politique attenuate : %.1f dB a l'ouverture", db(snd(1, 2).D_VOL)))
print(ok and "TOUT OK" or "ECHECS")
