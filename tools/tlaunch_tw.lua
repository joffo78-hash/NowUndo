-- banc : retenue du Twister en mode Launch (bloc LAUNCH extrait de twisterinoutreset.lua)
local src = io.open(arg_path):read("*a")
local a = src:find("LAUNCH = { pend", 1, true)
local b = src:find("local function read_fb", 1, true)
local es, gm, t = {}, {}, 100
reaper = { GetExtState = function(sec, k) return es[k] or "" end, time_precise = function() return t end,
           gmem_write = function(i, v) gm[#gm + 1] = i .. "=" .. v end }
local real = { [44] = 10, [45] = 50 }
NU_IO = function(b, off) return real[off] end
assert(load(src:sub(a, b - 1)))()
local fails = 0
local function ck(c, m) if not c then fails = fails + 1; print("ECHEC " .. m) else print("OK    " .. m) end end
es.lp_hb = "100"; LAUNCH.poll()
ck(not LAUNCH.active(), "launch off : pas de retenue")
es.launch = "1"
ck(LAUNCH.active(), "launch on : retenue")
LAUNCH.hold_param(1000, 3, 2); LAUNCH.hold_param(1000, 3, 4); LAUNCH.hold_param(1000, 4, 7); LAUNCH.hold_param(1200, 3, 1)
ck(#LAUNCH.q == 3 and LAUNCH.pend[1000][3] == 4, "derniere valeur gardee, 3 entrees")
es.launch = ""; LAUNCH.poll()
ck(#LAUNCH.q == 0 and #gm == 0, "annulation : tout est jete, rien ecrit")
es.launch = "1"; LAUNCH.hold_param(1000, 3, 4); LAUNCH.hold_param(1000, 4, 7)
LAUNCH.hold_edit(1000, 5, 20); LAUNCH.hold_edit(1000, 2, nil, 90)       -- In -> 20 (aimante), puis Out -> 90 : largeur 70
ck(LAUNCH.view[1000].i == 20 and LAUNCH.view[1000].w == 70, "fenetre virtuelle In 20 / largeur 70")
LAUNCH.hold_edit(1000, 1, 30)                                            -- In seul -> 30, Out reste 90 : largeur 60
ck(LAUNCH.view[1000].i == 30 and LAUNCH.view[1000].w == 60, "In autonome : Out reste")
es.launch = ""; es.launch_go = "x"; LAUNCH.poll()
ck(#gm == 4 and gm[1] == "1181=4" and gm[2] == "1180=3" and gm[3] == "1161=30" and gm[4] == "1160=5", "GO cycle 1 : un reglage + In")
LAUNCH.poll()
ck(gm[5] == "1181=7" and gm[6] == "1180=4" and gm[7] == "1162=60" and gm[8] == "1160=3", "GO cycle 2 : reglage suivant + largeur")
LAUNCH.poll(); ck(#gm == 8 and not LAUNCH.releasing and #LAUNCH.q == 0 and not LAUNCH.view[1000], "fini, plus rien")
es.launch = "1"; t = 110; ck(not LAUNCH.active(), "Launchpad mort (heartbeat vieux) : plus de retenue")
print(fails == 0 and "TOUT OK" or "ECHECS " .. fails)
