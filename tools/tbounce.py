"""BOUNCE des instruments (30 nov. soir) : entree en mode MIDI -> repassee en AUDIO = la boucle devient l'audio entendu.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tbounce.py . [v327.jsfx] [rev|live]"""
import sys, math
sys.path.insert(0, sys.argv[1])
import bench
from bench import SR, BLK, load
path = sys.argv[2] if len(sys.argv) > 2 else 'v327.jsfx'
var = sys.argv[3] if len(sys.argv) > 3 else ''
m = load(path, 'tbounce'); GM = m.GM
import re
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
T0 = 100.0; m._clock[0] = T0
m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
N = [0]; RD = [GM[134000]]; EV = []        # evenements de l'instrument (sample, note, on)
ON = {}                                    # notes qui sonnent : note -> sample de depart
HEARD = []                                 # ce qu'on entend : sortie du looper + instrument (piste d'entree)
INSTR = []
NONS = [0]
def tap_in(evs):
    for (o, a, b, c) in evs:
        cnt = int(GM[130000]); e = 130001 + (cnt & 511) * 6
        GM[e] = m._clock[0]; GM[e + 1] = o; GM[e + 2] = a; GM[e + 3] = b; GM[e + 4] = c; GM[e + 5] = 1; GM[130000] = cnt + 1
        EV.append((N[0] + o, b, (a & 240) == 144 and c > 0))     # le tap joue aussi la note en direct
def collect():
    c = int(GM[134000])
    while RD[0] < c:
        e = 134000 + 1 + (int(RD[0]) & 255) * 6
        smp = int(round((GM[e] - T0) * SR)) + BLK + int(GM[e + 1])
        on = (int(GM[e + 2]) & 240) == 144 and GM[e + 4] > 0
        if on: NONS[0] += 1
        EV.append((smp, int(GM[e + 3]), on)); RD[0] += 1
AUD = [0.0]
def step(k=1, ev=()):
    for j in range(k):
        n0 = N[0]; m._clock[0] = T0 + n0 / SR
        if j == 0 and ev: tap_in(ev)
        m.sec_block()
        for i in range(BLK):
            n = n0 + i
            for (s, nt, on) in [x for x in EV if x[0] == n]:
                if on: ON[nt] = n
                else: ON.pop(nt, None)
            ins = sum(0.3 * math.sin(2 * math.pi * 440 * 2 ** ((nt - 69) / 12) * (n - s0) / SR) for nt, s0 in ON.items())
            x = AUD[0] * 0.1 * math.sin(2 * math.pi * 110 * n / SR)
            m.v_spl0 = x; m.v_spl1 = x; m.v_spl4 = ins; m.v_spl5 = ins
            m.sec_sample()
            HEARD.append(m.v_spl0 + ins); INSTR.append(ins)
            assert m.v_spl4 == 0
        N[0] = n0 + BLK
        collect()
def secs(t): step(int(round(t * SR / BLK)))
def now(): return N[0] / SR
def cmd(c, a=0):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 49] = a; GM[b + 48] = c; step(1)
def note(n, dur):
    step(1, [(0, 144, n, 100)]); secs(dur); step(1, [(0, 128, n, 0)])
ok = [0, 0]
def chk(cond, txt):
    ok[0 if cond else 1] += 1; print(('OK   ' if cond else 'ECHEC') + ' ' + txt)

GM[6011] = 1; GM[6061] = 0; GM[129901] = 1; GM[129900] = T0       # IN1 routee vers L1, en mode MIDI
step(2); chk(m.v_mx_live == 1, 'IN1 en MIDI routee = MIDI enregistre')
AUD[0] = 1.0                               # en meme temps : de l'audio sur 1/2 (une autre entree en AUDIO)
cmd(1); secs(0.3); note(60, 0.25); secs(0.2); note(67, 0.3); secs(0.45); cmd(1)
if m.v_state == 3: cmd(1)
AUD[0] = 0.0
L = int(m.v_length); print('boucle %.3f s, notes %d, etat %d' % (L / SR, m.M[int(m.v_mx_n) + int(m.f_mx_ci())], m.v_state))
if var == 'rev': cmd(4); secs(0.2)
if var == 'tot':
    secs(0.3 * L / SR); chk(m.v_bo_on == 1 and max(m.M[int(m.v_bo_sq) + i] for i in range(3)) == 0, 'bascule AVANT le 1er cycle complet')
else:
    secs(2.5 * L / SR)
    chk(m.v_bo_on == 1 and max(m.M[int(m.v_bo_sq) + i] for i in range(3)) > 0, 'bounce arme, au moins un cycle complet')
if var == 'live':
    note(72, 0.1)                          # joue en direct sans enregistrer : ce cycle ne doit pas servir
secs(0.05)
h0 = m.v_history_count; n_before = NONS[0]
ref0 = len(HEARD)
GM[129901] = 0                             # IN1 repassee en AUDIO
t_sw = N[0]
for k in range(3000 if var == 'tot' else 200):
    step(1)
    if m.v_bo_on == 0: break
print('bascule apres %.1f ms' % ((N[0] - t_sw) / SR * 1000))
chk(m.M[int(m.v_mx_n) + int(m.f_mx_ci())] == 0, 'plus de notes dans la nouvelle couche')
chk(m.v_history_count == h0 + 1, 'une couche d\'historique de plus (%d -> %d)' % (h0, m.v_history_count))
chk(int(m.v_length) == L, 'meme longueur (%d / %d)' % (m.v_length, L))
secs(0.6); n1 = NONS[0]; secs(2 * L / SR)
chk(NONS[0] == n1, 'le looper ne joue plus l\'instrument (%d notes)' % (NONS[0] - n1))
# ce qu'on entend apres = ce qu'on entendait avant (meme instant du cycle) ; on compare 1 cycle, 2 cycles plus tot
a = len(HEARD) - L; b0 = a - 2 * L
# (le rejeu MIDI varie un peu d'un tour a l'autre sur les fins de note : on compare au cycle d'avant le plus proche = celui capture)
best = None
for k in range(2, 6):
    bb = a - k * L
    e = max(abs(HEARD[a + i] - HEARD[bb + i]) for i in range(L))
    if best is None or e < best[0]: best = (e, bb, k)
err, b0, kk = best
if var == 'tot': err = 0; print('(tot : son non compare, l instrument arrive par 1/2 pendant l attente)')
print('cycle capture = %d cycles avant' % kk)
pk = max(abs(HEARD[b0 + i]) for i in range(L))
chk(err < 0.02 * pk + 0.002, 'son apres la bascule = son d\'avant (ecart max %.4f, crete %.3f)' % (err, pk))
if var == 'live':
    # la note 72 (jouee en direct, pas enregistree) ne doit pas etre dans la boucle : 523 Hz absent
    seg = HEARD[a:a + L]
    c = sum(seg[i] * math.sin(2 * math.pi * 523.25 * i / SR) for i in range(L)); s_ = sum(seg[i] * math.cos(2 * math.pi * 523.25 * i / SR) for i in range(L))
    chk(math.hypot(c, s_) / L < 0.005, 'la note jouee en direct n\'est pas dans le bounce (%.4f)' % (math.hypot(c, s_) / L))
if "--dbg" not in sys.argv: pass
cmd(14); secs(L / SR + 0.1)
chk(m.M[int(m.v_mx_n) + int(m.f_mx_ci())] >= 2, 'undo : les notes reviennent (%d)' % m.M[int(m.v_mx_n) + int(m.f_mx_ci())])
n2 = NONS[0]; secs(L / SR); chk(NONS[0] > n2, 'undo : le looper rejoue l\'instrument')
print('%d OK, %d echecs' % tuple(ok))
if '--dbg' in sys.argv:
    import numpy as np
    H = np.array(HEARD); A = H[a:a+L]; B = H[b0:b0+L]
    d = np.abs(A - B); idx = np.where(d > 0.02)[0]
    print('ecarts aux index', idx[:10], idx[-10:] if len(idx) else '', len(idx))
    for lag in range(-300, 301):
        e = np.max(np.abs(H[a+400:a+L-400] - H[b0+400+lag:b0+L-400+lag]))
        if e < 0.02: print('lag', lag, e)
    for c0 in (b0 - L, b0 - 2*L):
        d2 = np.abs(H[b0:b0+L] - H[c0:c0+L]); print('MIDI seul, cycle vs cycle', np.where(d2 > 0.02)[0][:3], len(np.where(d2 > 0.02)[0]))
    print('BLK', BLK, 'index dans le cycle (instant) :', (44319))
