"""30 nov. : ONE-SHOT = chaque appui joue la boucle une fois (un cycle) depuis le debut (la fin en reverse, un cycle du Slicer
en Slicer), puis silence ; Play = retour a la boucle, calee sur l'horloge.
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 toneshot.py ."""
import sys, math
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = 'v327.jsfx'
A = load(path, 'tos'); bench.jsfx_path_of[A] = path
GM = A.GM
fails = [0]; n = [0]
def check(name, ok, info=''):
    n[0] += 1
    if not ok: fails[0] += 1
    print(('OK   ' if ok else 'FAIL ') + name + ('  ' + str(info) if info != '' else ''))
LIVE = [True]
def sig(k): return sig_drums(k) if LIVE[0] else 0.0
class R(Run):
    def __init__(s, m, sg, ident):
        bench.jsfx_path_of[m] = path
        Run.__init__(s, m, sg)
        m.v_manual_id = float(ident); m.sec_init(); m.sec_slider()
ra = R(A, sig, 1)
def step(nb=1): ra.run(BLK * nb)
def base(): return 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
def cmd(c, arg=None):
    b = base()
    if arg is not None: GM[b + 49] = arg
    GM[b + 48] = c; step(1)
def rms(a, b):
    seg = ra.out[a:b]
    return math.sqrt(sum(x[0] * x[0] for x in seg) / max(1, len(seg)))
cmd(1); step(int(1.0 * SR / BLK)); cmd(1); LIVE[0] = False; step(40)
L = int(A.v_length); print('boucle %d samples, etat %d' % (L, A.v_state))
loud = rms(len(ra.out) - L, len(ra.out))
# 1) one-shot : une passe puis silence
t0 = len(ra.out); cmd(18)
step(int(L * 0.5 / BLK)); mid = rms(t0 + 200, len(ra.out))
step(int(L * 0.6 / BLK) + 4); t1 = len(ra.out)
step(int(L * 1.0 / BLK)); after = rms(t1 + 400, len(ra.out))
check('1re passe : ca joue', mid > loud * 0.5, (round(mid, 4), round(loud, 4)))
check('apres une passe : silence', after < loud * 0.02, round(after, 5))
check('mode One-Shot publie (+8 = 2)', GM[base() + 8] == 2)
# 2) la passe repart du debut : sortie = celle de la 1re passe
t2 = len(ra.out); cmd(18); step(int(L * 0.4 / BLK))
a = ra.out[t0 + 300:t0 + 300 + 4000]; b2 = ra.out[t2 + 300:t2 + 300 + 4000]
d = max(abs(x[0] - y[0]) for x, y in zip(a, b2))
check('2e appui = meme debut que la 1re passe', d < 0.02, round(d, 4))
# 3) Play = retour a la boucle, calee sur l'horloge
step(int(L * 1.0 / BLK)); cmd(3); step(8)
dev = (A.v_pos - A.v_master_pos) % L; dev = min(dev, L - dev)
check('Play : retour a la boucle, tete = horloge (dephasage garde)', dev < 64 and A.v_os_on == 0 and A.v_state == 2, (round(dev, 1), A.v_os_on, A.v_state))
t3 = len(ra.out); step(int(L * 2.0 / BLK))
check('... et la boucle tourne en continu', rms(t3, len(ra.out)) > loud * 0.5)
# 4) reverse : la passe part de la fin
cmd(4); step(4); cmd(18); step(2)
check('reverse : la passe part de la fin', A.v_pos > L * 0.9, round(A.v_pos / L, 3))
step(int(L * 1.3 / BLK)); t4 = len(ra.out); step(int(L * 0.5 / BLK))
check('reverse : silence apres une passe', rms(t4, len(ra.out)) < loud * 0.02)
cmd(3); cmd(4); step(8)
# 5) depuis l'arret : One-Shot joue quand meme
cmd(3); step(8); check('arret', A.v_state == 0)
t5 = len(ra.out); cmd(18); step(int(L * 0.5 / BLK))
check('depuis l arret : la passe joue', rms(t5 + 200, len(ra.out)) > loud * 0.5 and A.v_state == 2)
step(int(L * 1.0 / BLK)); cmd(3); step(4)
# 6) Slicer : un cycle du Slicer puis silence
cmd(6); step(int(1.5 * L / BLK))
sps = A.v_samples_per_step; nst = A.f_get_slicer_len()
print('slicer : %d pas de %.0f samples' % (nst, sps))
t6 = len(ra.out); cmd(18); step(int(nst * sps * 0.5 / BLK))
check('slicer : ca joue', rms(t6 + 200, len(ra.out)) > loud * 0.2 and A.v_os_play == 1)
step(int(nst * sps * 0.7 / BLK)); t7 = len(ra.out); step(int(L / BLK))
check('slicer : silence apres un cycle', A.v_os_play == 0 and rms(t7 + 400, len(ra.out)) < loud * 0.02, round(rms(t7 + 400, len(ra.out)), 5))
check('slicer + One-Shot publie (112000..+7)', GM[112000 + 7] == 1 and GM[base() + 8] == 1)
cmd(3); step(int(L / BLK))
check('slicer : Play = retour (ca rejoue)', A.v_os_on == 0 and rms(len(ra.out) - L // 2, len(ra.out)) > loud * 0.2)
# 7) commande 45 (rush "oneshot off")
cmd(6); step(4); cmd(18); step(4); cmd(45); step(8)
check('commande 45 : sortie du One-Shot, boucle ARRETEE', A.v_os_on == 0 and A.v_state == 0)
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
