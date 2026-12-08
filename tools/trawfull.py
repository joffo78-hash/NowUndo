"""8 dec. : mode D = tete d'ecriture NEUTRE (vitesse 1, pitch 0, In 0 / Out 1, a l'endroit) quel que soit l'etat de la lecture.
Boucle de 1 s, fenetre In/Out reduite (25..50 %), vitesse / reverse au choix ; overdub ou replace d'une impulsion.
Verifie : la case ecrite est collee dans la boucle TOUT DE SUITE (pas au bouclage) ; la tete d'ecriture avance de 1 sample par sample sur TOUT le buffer (pas de recalage au bouclage de la lecture),
l'impulsion atterrit dans le buffer a l'endroit attendu (meme hors de la fenetre), pas de NaN.
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 trawfull.py . <speed> <rev 0|1> <dub|rep>"""
import sys, math, re
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
spd = float(sys.argv[2]); rv = int(sys.argv[3]); how = sys.argv[4]
path = 'v327.jsfx'
A = load(path, 'rawf'); bench.jsfx_path_of[A] = path
GM = A.GM; m = A
imp = {'n': -1}
def sig(n): return 0.02 * math.sin(2 * math.pi * 110 * n / SR) + (0.8 if n == imp['n'] else 0.0)
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
N = [0]
def step(k=1):
    for _ in range(k):
        n0 = N[0]; A._clock[0] = n0 / SR; m.sec_block()
        for i in range(BLK):
            n = n0 + i; A._clock[0] = n / SR
            x = sig(n); m.v_spl0 = x; m.v_spl1 = x; m.sec_sample()
        N[0] = n0 + BLK
def cmd(c):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 48] = c
def secs(t): return int(t * SR / BLK)
cmd(1); step(secs(1.0)); cmd(1); step(4)
L = int(m.v_length)
m.v_dub_raw = 1.0; m.v_slider68 = 1.0
m.v_loop_start = L * 0.25; m.v_loop_width = L * 0.25; m.v_smooth_start = L * 0.25; m.v_smooth_width = L * 0.25
m.v_speed = spd; m.v_slider1 = spd
if rv: cmd(4); step(2)
m.sec_slider(); step(secs(0.5))
fails = []
cmd(1 if how == 'dub' else 9); step(2)
st = m.v_state
r0, n0 = m.v_rw_pos, N[0]
step(secs(0.7))                       # plusieurs bouclages de la lecture (fenetre de 0,25 s)
r1, n1 = m.v_rw_pos, N[0]
adv = (r1 - r0) % L; want = (n1 - n0) % L
if abs(adv - want) > 1: fails.append('tete : avance %d au lieu de %d (recalee ?)' % (adv, want))
# impulsion : doit atterrir a rw_pos + delai (mod L), meme hors de la fenetre In/Out
r2, n2 = m.v_rw_pos, N[0]
for d in range(int(0.05 * SR), L):
    if not (0.25 * L <= (r2 + d) % L < 0.5 * L): break
imp['n'] = n2 + d; exp_idx = int(r2 + d) % L
while N[0] <= imp['n']: step(1)
step(2)                               # ~5 ms apres l'impulsion, overdub / replace toujours en cours
base = int(m.v_left_buf); now = max(abs(A.M[base + (exp_idx + k) % L]) for k in range(-4, 5))
if now < 0.3: fails.append('pas encore dans la boucle 5 ms apres (%.2f) : collee seulement au bouclage ?' % now)
print('  dans la boucle 5 ms apres l\'impulsion : %.2f' % now)
step(secs(0.2)); cmd(1 if how == 'dub' else 9); step(secs(0.3))
base = int(m.v_left_buf); buf = [A.M[base + k] for k in range(L)]
bad = sum(1 for v in buf if v != v or abs(v) > 1.5)
pk = max(range(L), key=lambda k: abs(buf[k]))
in_win = 0.25 * L <= exp_idx < 0.5 * L
print('vitesse %.1f rev %d %s | etat %d | tete +%d (attendu +%d) | impulsion attendue %d (%s fenetre), trouvee %d (%.2f) | NaN %d'
      % (spd, rv, how, st, adv, want, exp_idx, 'dans' if in_win else 'HORS', pk, abs(buf[pk]), bad))
if abs(pk - exp_idx) > 4 or abs(buf[pk]) < 0.3: fails.append('impulsion pas a sa place')
if bad: fails.append('NaN')
print('OK' if not fails else 'ECHEC : ' + ' ; '.join(fails))
