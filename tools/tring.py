"""9 dec. : reinjection 1 -> 2 -> 3 -> 1 en Auto-Replace (mode D), envois a 0 dB : le niveau doit tenir de generation en generation.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tring.py . v327.jsfx [p1 p2 p3] [secondes] [mode d|a]"""
import sys, math, re
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = sys.argv[2]
P = [float(x) for x in sys.argv[3:6]] if len(sys.argv) > 5 else [5.0, -3.0, 2.0]
DUR = float(sys.argv[6]) if len(sys.argv) > 6 else 8.0
MODE = sys.argv[7] if len(sys.argv) > 7 else 'd'
CONT = len(sys.argv) > 8 and sys.argv[8] == "cont"
Ls = [load(path, 'ring%d' % k) for k in range(3)]
A = Ls[0]; GM = A.GM
for m in Ls[1:]: m.GM = A.GM; m._clock = A._clock
T0 = 100.0
src = open(path, encoding='utf-8').read()
for k, m in enumerate(Ls):
    m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
    for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', src, re.M):
        setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
    A._clock[0] = T0; m.v_manual_id = float(k + 1); m.sec_init(); m.sec_slider()
N = [0]; feed = [True]
prev = [[0.0] * BLK, [0.0] * BLK, [0.0] * BLK]
def srcsig(n):
    t = n / SR
    return 0.3 * math.sin(2 * math.pi * 220 * t) + 0.15 * math.sin(2 * math.pi * 331 * t) if (CONT or (n % 12000) < 9000) else 0.0
def step(k=1):
    for _ in range(k):
        n0 = N[0]; A._clock[0] = T0 + n0 / SR
        outs = []
        for j, m in enumerate(Ls):
            m.sec_block()
            o = []
            for i in range(BLK):
                if feed[0]: x = srcsig(n0 + i)
                else: x = outs[j - 1][i] if j > 0 else prev[2][i]   # L1 <- L3 (bloc d'avant), L2 <- L1, L3 <- L2
                m.v_spl0 = x; m.v_spl1 = x; m.sec_sample(); o.append(m.v_spl0)
            outs.append(o)
        for j in range(3): prev[j] = outs[j]
        N[0] = n0 + BLK
    return prev
def cmd(m, c): GM[1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200 + 48] = c
def secs(t): return int(t * SR / BLK)
def bufrms(m):
    b = int(m.v_left_buf); L = int(m.v_length)
    return math.sqrt(sum(m.M[b + k] ** 2 for k in range(0, L, 7)) / max(1, len(range(0, L, 7)))) if L > 0 else 0.0
def db(x): return 20 * math.log10(x) if x > 1e-9 else -180
cmd(A, 1); step(secs(1.0)); cmd(A, 1); step(4)
for m in Ls[1:]: cmd(m, 1)
step(secs(1.0))
for m in Ls[1:]: cmd(m, 1)
step(secs(1.2))
print('longueurs : %s s' % ', '.join('%.3f' % (m.v_length / SR) for m in Ls))
feed[0] = False
for m, p in zip(Ls, P):
    m.v_pitch = p
    if MODE == 'd': m.v_dub_raw = 1.0
    m.sec_slider()
step(secs(0.3))
for m in Ls: cmd(m, 19)
step(2)
for m in Ls: cmd(m, 9)
step(2)
print('pitchs %s, mode %s, etats : %s' % (P, MODE.upper(), [int(m.v_state) for m in Ls]))
r0 = [bufrms(m) for m in Ls]
print('t=0      boucles (dB) : ' + '  '.join('L%d %6.1f' % (k + 1, db(r)) for k, r in enumerate(r0)))
for s in range(int(DUR)):
    acc = [0.0] * 3; n = 0
    for _ in range(secs(1.0)):
        o = step(1)
        for j in range(3): acc[j] += sum(v * v for v in o[j])
        n += BLK
    print('t=%2d s   sortie (dB) : ' % (s + 1) + '  '.join('L%d %6.1f' % (j + 1, db(math.sqrt(acc[j] / n))) for j in range(3))
          + '   | porte ouverte : ' + ' '.join(str(int(m.v_auto_rep_active)) for m in Ls)
          + '   | boucles (dB) : ' + ' '.join('%6.1f' % db(bufrms(m)) for m in Ls))
