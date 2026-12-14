"""MIDI dans le looper (30 nov.) : REC + notes du tap, rejeu, dub, undo, replace, speed, clear.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tmidi.py ."""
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

GM[6011] = 7; GM[6061] = 0; GM[129901] = 1; GM[129902] = 1; GM[129903] = 1   # entrees 1-3 routees vers L1, en mode MIDI
step(1); chk(m.v_mx_live == 1, 'entrees en mode MIDI routees = MIDI enregistre')
secs(0.1)
cmd(1); t_rec = now()                  # REC
secs(0.5); tc = now() - t_rec; note(60, 0.2); secs(0.5); te = now() - t_rec; note(64, 0.3); secs(0.5 - 0.3)
cmd(1)                                  # fin du REC -> dub ? (cmd 1 = rec/dub : fin -> play/dub selon l'etat)
L = m.v_length / SR
print('boucle %.3f s, etat %d, notes %d' % (L, m.v_state, m.v_mx_n and m.M[int(m.v_mx_n) + int(m.f_mx_ci())]))
if m.v_state == 3: cmd(1)
st = m.M[int(m.v_mx_base)]
print('notes : ', [(round(m.M[int(m.v_mx_base) + k * 4] / SR, 3), round(m.M[int(m.v_mx_base) + k * 4 + 1] / SR, 3), int(m.M[int(m.v_mx_base) + k * 4 + 2]) & 127) for k in range(int(m.M[int(m.v_mx_n)]))])
OUT.clear(); t0 = now(); secs(2 * L + 0.05)
o = ons(t0, t0 + 2 * L)
nb = 150000
chk(int(GM[nb + 1]) == 2 and int(GM[nb + 8 + 2]) == 60 and int(GM[nb + 12 + 2]) == 64 and abs(GM[nb + 2] - m.v_length) < 1, 'piano roll : 2 notes publiees (60, 64) + longueur')
print('rejeu (2 tours) :', o)
p60 = [t for t, d in o if d == 60]; p64 = [t for t, d in o if d == 64]
chk(len(p60) == 2 and len(p64) == 2, '2 tours : C et E rejouees 2 fois')
if len(p60) == 2 and len(p64) == 2:
    chk(abs((p64[0] - p60[0]) - (te - tc)) < 0.002, 'ecart C -> E = celui joue (%.4f / %.4f)' % (p64[0] - p60[0], te - tc))
    chk(abs((p60[1] - p60[0]) - L) < 0.003, 'periode = longueur de boucle (%.4f / %.4f)' % (p60[1] - p60[0], L))
offs = [(t, d1) for (t, st, d1, d2, *_r) in OUT if (st & 240) == 128 or ((st & 240) == 144 and d2 == 0)]
dur = [b[0] - a[0] for a in [(t, d) for (t, d) in [(t0 + x, y) for x, y in o]] for b in offs if b[1] == a[1] and 0 < b[0] - a[0] < 1][:1]
chk(len(dur) and abs(dur[0] - 0.2) < 0.02, 'duree de C = 0,2 s (%s)' % (dur and round(dur[0], 3)))
# phase par rapport a la boucle : l'audio du REC a demarre a t_rec ; la note C jouee 0,5 s apres -> position 0,5 s
pos_c = m.M[int(m.v_mx_base)] / SR
chk(abs(pos_c - tc) < 0.0065, 'C rangee la ou elle a ete jouee (%.4f / %.4f)' % (pos_c, tc))

# DUB : ajoute G, puis undo
cmd(1); chk(m.v_state == 3, 'dub')
secs(0.2); note(67, 0.1); secs(L)
cmd(1)
OUT.clear(); t0 = now(); secs(L + 0.05)
chk(len(ons(t0, t0 + L, 67)) == 1, 'dub : G rejouee')
cmd(14); OUT.clear(); t0 = now(); secs(L + 0.05)
chk(len(ons(t0, t0 + L, 67)) == 0 and len(ons(t0, t0 + L, 60)) == 1, 'undo : G partie, C reste')
cmd(15); OUT.clear(); t0 = now(); secs(L + 0.05)
chk(len(ons(t0, t0 + L, 67)) == 1, 'redo : G revient')
# Pitch +5 : notes transposees
b = 1000 + 200 * 0; GM[b + 181] = 5; GM[b + 180] = 4; step(2)
OUT.clear(); t0 = now(); secs(L + 0.05)
chk(len(ons(t0, t0 + L, 65)) == 1 and len(ons(t0, t0 + L, 60)) == 0, 'Pitch +5 : C joue F (%s)' % ons(t0, t0 + L))
GM[b + 181] = 0; GM[b + 180] = 4; step(2)
# Stop : notes coupees, rien ne part
cmd(3); OUT.clear(); secs(L); chk(len(ons(now() - L, now())) == 0, 'stop : plus de notes')
cmd(3)
# REPLACE pendant un tour entier : tout est efface
cmd(9); secs(L + 0.05); cmd(9)
OUT.clear(); t0 = now(); secs(L + 0.05)
chk(len(ons(t0, t0 + L)) == 0, 'replace un tour sans jouer : notes effacees (%s)' % ons(t0, t0 + L))
cmd(14); OUT.clear(); t0 = now(); secs(L + 0.05)
chk(len(ons(t0, t0 + L)) >= 2, 'undo du replace : notes revenues')
# tap traite APRES le looper (bloc de retard) : position corrigee
cmd(1); LATE[0] = 1; secs(0.3); pn72 = m.v_pos; note(72, 0.1); LATE[0] = 0; secs(L); cmd(1)
k = [i for i in range(int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())])) if int(m.M[int(m.f_mx_sl0(m.f_mx_ci())) + i * 4 + 2]) & 127 == 72]
chk(k and abs(m.M[int(m.f_mx_sl0(m.f_mx_ci())) + k[0] * 4] - (pn72 + 1 - BLK)) < 3, 'tap en retard d\'un bloc : note reculee d\'un bloc (%s / %s)' % (k and m.M[int(m.f_mx_sl0(m.f_mx_ci())) + k[0] * 4], pn72 + 1 - BLK))
# Speed x2 (Link) : C et E deux fois plus proches
OUT.clear()
GM[b + 181] = 2; GM[b + 180] = 3; step(2); m.v_link_on = 1.0; m.sec_slider(); secs(0.3)
OUT.clear(); t0 = now(); secs(L)
o = ons(t0, t0 + L); p60 = [t for t, d in o if d == 60]; p64 = [t for t, d in o if d == 64]
print('speed x2 :', o)
if p60 and p64:
    dd = [b2 - a2 for a2 in p60 for b2 in p64 if b2 > a2][:1]
    chk(dd and abs(dd[0] - 0.35) < 0.01, 'speed x2 : ecart C -> E = 0,35 s (%s)' % dd)
else: chk(False, 'speed x2 : notes rejouees')
# Clear : plus rien
cmd(2); OUT.clear(); secs(1); chk(len(ons(now() - 1, now())) == 0 and m.M[int(m.v_mx_n)] == 0, 'clear : plus de notes')
# 2 instruments : chaque note repart vers SON instrument, canal d'origine garde (clavier canal 1 / canal 5)
cmd(1); INS[0] = 2; secs(0.2); note(60, 0.1); INS[0] = 3; secs(0.2); step(1, [(0, 148, 64, 90)]); secs(0.1); step(1, [(0, 132, 64, 0)]); secs(0.4); cmd(1)
if m.v_state == 3: cmd(1)
OUT.clear(); secs(2 * m.v_length / SR)
on2 = set((d1, st, ins) for (t, st, d1, d2, ins) in OUT if (st & 240) == 144 and d2 > 0)
chk((60, 144, 2) in on2 and (64, 148, 3) in on2, 'note de l instrument 2 vers le tap 2 (canal 1), de l instrument 3 vers le tap 3 (canal 5) : %s' % sorted(on2))
offs = set((d1, st, ins) for (t, st, d1, d2, ins) in OUT if (st & 240) == 128)
chk((64, 132, 3) in offs, 'note-off sur le bon canal / instrument')
print('%d OK, %d echecs' % tuple(ok))
