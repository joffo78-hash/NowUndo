"""Table rythmique du looper pour le batteur (gmem 200000 + i*300), 6 dec. 2026 :
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 trythm.py . v327.jsfx"""
import sys, math, re, random
sys.path.insert(0, '.')
import bench
from bench import *
path = sys.argv[2]; bench.HERE = sys.argv[1]
A = load(path, 'rtA'); GM = A.GM
A.v_srate = float(SR); A.v_samplesblock = float(BLK); A.v_tempo = 120.0; A.v_ts_num = 4.0; A.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(A, 'v_' + mm.group(1).lower(), float(mm.group(2)))
A._clock[0] = 100.0; A.v_manual_id = 1.0; A.sec_init(); A.sec_slider()
N = [0]; rnd = random.Random(3)
BEAT = SR * 0.5          # 120 BPM
def sig(n):
    """basse (80 Hz) sur chaque temps, charley (bruit) sur chaque contretemps"""
    t = n % BEAT
    lo = 0.5 * math.sin(2 * math.pi * 80 * n / SR) * math.exp(-t / (SR * 0.05))
    t2 = (n - BEAT / 2) % BEAT
    hi = 0.3 * (rnd.random() * 2 - 1) * math.exp(-t2 / (SR * 0.01))
    return lo + hi
def step(k=1, feed=True):
    for _ in range(k):
        n0 = N[0]; A._clock[0] = 100.0 + n0 / SR
        A.sec_block()
        for i in range(BLK):
            x = sig(n0 + i) if feed else 0.0
            A.v_spl0 = x; A.v_spl1 = x; A.sec_sample()
        N[0] = n0 + BLK
b = 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
T = 200000 + int(A.v_inst_idx) * 300
def cmd(c): GM[b + 48] = c
def secs(t): return int(t * SR / BLK)
ok = True
def check(c, m):
    global ok
    print(('  ok   ' if c else '  FAIL ') + m); ok &= bool(c)
# REC de 2 s (= 4 temps) : on cale le debut sur un temps
while N[0] % int(BEAT) > BLK: step(1)
cmd(1); step(secs(2.0)); cmd(1); step(4)
print('apres REC : etat', GM[b + 2], 'longueur %.3f s' % (A.v_length / SR), '| maitre gmem[0..3]', GM[0], GM[1], GM[2], GM[3])
step(secs(6.0), feed=False)      # 3 cycles de lecture, entree muette : la table ne voit que la boucle
ns = int(GM[T + 1])
lo = [GM[T + 10 + k] for k in range(ns)]; hi = [GM[T + 140 + k] for k in range(ns)]
print('pas du cycle :', ns, '| part', GM[T + 2], '| joue', GM[T + 3], '| cases ecrites', GM[T])
print('graves', ' '.join('%.3f' % v for v in lo))
print('aigus ', ' '.join('%.3f' % v for v in hi))
check(ns == 16, 'cycle de 4 temps = 16 pas')
check(GM[T + 3] == 1, 'looper qui joue')
# le debut de la boucle peut etre decale d'un pas (latence / calage du REC) : on cherche le decalage
best = max(range(4), key=lambda d: sum(lo[(4 * j + d) % 16] for j in range(4)))
lb_ = [lo[(4 * j + best) % 16] for j in range(4)]; lo_other = [lo[k] for k in range(16) if (k - best) % 4 != 0]
check(min(lb_) > 2 * max(lo_other), 'graves : un pic sur chaque temps (decalage %d pas)' % best)
hb_ = [hi[(4 * j + 2 + best) % 16] for j in range(4)]; hi_other = [hi[k] for k in range(16) if (k - best - 2) % 4 != 0 and (k - best - 3) % 4 != 0]
check(min(hb_) > 2 * max(hi_other), 'aigus : un pic sur chaque contretemps')
GM[b + 48] = 37; step(secs(2.2), feed=False)       # mute
check(GM[T + 3] == 0, 'mute : le looper ne compte plus (joue = 0)')
print('RESULTAT', 'OK' if ok else 'ECHEC')
