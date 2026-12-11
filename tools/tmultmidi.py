"""Multiply + MIDI (7 dec.) : les notes de la boucle de base sont recopiees a chaque extension.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tmultmidi.py ."""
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

GM[6011] = 7; GM[6061] = 0; GM[129901] = 1; GM[129902] = 1; GM[129903] = 1
step(1); secs(0.1)
cmd(1); secs(0.3); note(60, 0.15); secs(0.4); note(64, 0.15); secs(0.4)
cmd(1)
if m.v_state == 3: cmd(1)
L0 = m.v_length; L = L0 / SR
print('boucle de base %.3f s, etat %d' % (L, m.v_state))
# MULTIPLY : une note G jouee pendant le 1er tour (ne doit PAS etre dupliquee, comme l'audio)
cmd(13); chk(m.v_state == 6, 'multiply')
secs(0.05); note(67, 0.1)
secs(3 * L)
cmd(13); step(2)
n_ext = m.v_length / L0
print('apres multiply : longueur = %.2f x la base, etat %d' % (n_ext, m.v_state))
chk(n_ext >= 2.9, 'boucle multipliee (%.2f x)' % n_ext)
b = int(m.f_mx_sl0(m.f_mx_ci())); n = int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())])
notes = [(round(m.M[b + k * 4] / L0, 3), int(m.M[b + k * 4 + 2]) & 127) for k in range(n)]
print('notes rangees (position en tours de base, note) :', notes)
K = int(round(n_ext))
OUT.clear(); t0 = now(); secs(m.v_length / SR + 0.05)
o = ons(t0, t0 + m.v_length / SR)
print('rejeu :', o)
chk(len([1 for t, d in o if d == 60]) == K and len([1 for t, d in o if d == 64]) == K, 'C et E rejouees %d fois sur la boucle multipliee' % K)
chk(len([1 for t, d in o if d == 67]) == 1, 'G (jouee pendant le multiply) : une seule fois')
p60 = sorted(t for t, d in o if d == 60)
chk(all(abs((p60[i + 1] - p60[i]) - L) < 0.003 for i in range(len(p60) - 1)), 'C espacees d une boucle de base')
cmd(14); step(2)
chk(abs(m.v_length - L0) < 2 and int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())]) == 2, 'undo : boucle de base et ses 2 notes')
print('%d OK, %d ECHEC' % tuple(ok))
