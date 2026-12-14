"""MIDI : reverse (note partie a sa vraie fin) + note qui couvre la fenetre In/Out (rejouee a chaque tour).
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 trevmidi.py ."""
import sys, math
sys.path.insert(0, sys.argv[1])
import bench
from bench import SR, BLK, load
path = sys.argv[2] if len(sys.argv) > 2 else 'v327.jsfx'
m = load(path, 'tmidi'); GM = m.GM
import re
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
T0 = 100.0; m._clock[0] = T0
m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
N = [0]; OUT = []; RD = [GM[134000]]
LATE = [0]; INS = [1]
def tap_in(evs):            # le tap publie des notes (offset, status, d1, d2) avec l'heure de son bloc
    for (o, a, b, c) in evs:
        cnt = int(GM[130000]); e = 130001 + (cnt & 511) * 6
        GM[e] = m._clock[0] - LATE[0] * BLK / SR; GM[e + 1] = o; GM[e + 2] = a; GM[e + 3] = b; GM[e + 4] = c; GM[e + 5] = INS[0]; GM[130000] = cnt + 1
def collect():
    c = int(GM[134000])
    while RD[0] < c:
        e = 134000 + 1 + (int(RD[0]) & 255) * 6
        # emis par le tap au bloc suivant : temps = heure du bloc + 1 bloc + offset
        OUT.append((GM[e] - T0 + (BLK + GM[e + 1]) / SR, int(GM[e + 2]), int(GM[e + 3]), int(GM[e + 4]), int(GM[e + 5]))); RD[0] += 1
def step(k=1, ev=()):
    for j in range(k):
        n0 = N[0]; m._clock[0] = T0 + n0 / SR
        if j == 0 and ev: tap_in(ev)
        m.sec_block()
        for i in range(BLK):
            n = n0 + i
            x = 0.2 * math.sin(2 * math.pi * 220 * n / SR); m.v_spl0 = x; m.v_spl1 = x; m.sec_sample()
        N[0] = n0 + BLK
        collect()
def secs(t): step(int(round(t * SR / BLK)))
def now(): return N[0] / SR
def cmd(c, a=0):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 49] = a; GM[b + 48] = c; step(1)
def note(n, dur, o=0):
    step(1, [(o, 144, n, 100)]); secs(dur); step(1, [(o, 128, n, 0)])
ok = [0, 0]
def chk(cond, txt):
    ok[0 if cond else 1] += 1; print(('OK   ' if cond else 'ECHEC') + ' ' + txt)
def ons(t0, t1, note=None):
    return [(round(t - t0, 3), d1) for (t, st, d1, d2, *_r) in OUT if t0 <= t < t1 and (st & 240) == 144 and d2 > 0 and (note is None or d1 == note)]


GM[6011] = 1; GM[129901] = 1
step(1); secs(0.1)
cmd(1); t_rec = now()
secs(0.5); note(60, 0.2); secs(0.25); note(64, 0.3); secs(0.25)
cmd(1)
if m.v_state == 3: cmd(1)
L = m.v_length / SR
nt = [(m.M[int(m.v_mx_base) + k * 4] / SR, m.M[int(m.v_mx_base) + k * 4 + 1] / SR, int(m.M[int(m.v_mx_base) + k * 4 + 2]) & 127) for k in range(int(m.M[int(m.v_mx_n)]))]
print('boucle %.3f s, notes' % L, [(round(a, 3), round(b, 3), c) for a, b, c in nt])
sc, lc = nt[0][0], nt[0][1]; se, le = nt[1][0], nt[1][1]
def evs(t0, t1):
    return [(round(t - t0, 3), st & 240, d1) for (t, st, d1, d2, *_r) in OUT if t0 <= t < t1 and (((st & 240) == 144 and d2 > 0) or (st & 240) == 128 or ((st & 240) == 144 and d2 == 0))]
# REVERSE
cmd(4); secs(0.3); OUT.clear(); t0 = now(); secs(2 * L)
e = evs(t0, t0 + 2 * L); print('reverse :', e)
onC = [t for t, s, d in e if s == 144 and d == 60]; onE = [t for t, s, d in e if s == 144 and d == 64]
offC = [t for t, s, d in e if s != 144 and d == 60]
chk(len(onC) >= 2 and len(onE) >= 1, 'reverse : C et E jouees')
if onC and onE:
    c1 = [t for t in onC if t > onE[0]][0]
    want = (se + le) - (sc + lc)
    chk(abs((c1 - onE[0]) - want) < 0.01, 'reverse : E -> C = ecart entre leurs FINS (%.3f / %.3f, avant : %.3f)' % (c1 - onE[0], want, se - sc))
    d = [o - c1 for o in offC if o > c1][:1]
    chk(d and abs(d[0] - lc) < 0.02, 'reverse : C dure sa longueur (%s)' % (d and round(d[0], 3)))
cmd(4); secs(0.3)
# FENETRE In/Out a l'interieur de C (le debut de C est hors de la zone) : C rejouee a chaque tour
b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
GM[b + 161] = (sc + 0.05) * SR; GM[b + 160] = 1; step(1)
GM[b + 162] = (sc + 0.15) * SR; GM[b + 160] = 2; step(1)
print('fenetre %.3f..%.3f' % (m.v_eff_start / SR, m.v_eff_end / SR))
secs(0.3); OUT.clear(); t0 = now(); secs(1.0)
e = evs(t0, t0 + 1.0); onC = [t for t, s, d in e if s == 144 and d == 60]
w = (m.v_eff_end - m.v_eff_start) / SR
print('fenetre : C a', onC[:8])
chk(len(onC) >= int(1.0 / w) - 1, 'fenetre dans C : C rejouee a chaque tour (%d fois en 1 s, tour %.3f s)' % (len(onC), w))
chk(not [t for t, s, d in e if d == 64], 'fenetre : E (hors zone) muette')
# REVERSE dans la fenetre : C rejouee aussi
cmd(4); secs(0.3); OUT.clear(); t0 = now(); secs(1.0)
onC = [t for t, s, d in evs(t0, t0 + 1.0) if s == 144 and d == 60]
chk(len(onC) >= int(1.0 / w) - 1, 'fenetre + reverse : C rejouee a chaque tour (%d fois)' % len(onC))
print('%d OK, %d echecs' % tuple(ok))
