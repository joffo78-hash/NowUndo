"""Beat Repeat On/Off modulable (slider 78) + interrupteurs publies (ids 92..98) : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tbrmod.py . v327.jsfx"""
import sys, math, re
sys.path.insert(0, '.')
import bench
from bench import *
path = sys.argv[2]; bench.HERE = sys.argv[1]
A = load(path, 'brA'); GM = A.GM
A.v_srate = float(SR); A.v_samplesblock = float(BLK); A.v_tempo = 120.0; A.v_ts_num = 4.0; A.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(A, 'v_' + mm.group(1).lower(), float(mm.group(2)))
A._clock[0] = 100.0; A.v_manual_id = 1.0; A.sec_init(); A.sec_slider()
N = [0]
def step(k=1):
    for _ in range(k):
        n0 = N[0]; A._clock[0] = 100.0 + n0 / SR
        A.sec_block()
        for i in range(BLK):
            x = 0.2 * math.sin(2 * math.pi * 220 * (n0 + i) / SR)
            A.v_spl0 = x; A.v_spl1 = x; A.sec_sample()
        N[0] = n0 + BLK
b = 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
def cmd(c, a=0): GM[b + 49] = a; GM[b + 48] = c
def secs(t): return int(t * SR / BLK)
ok = True
def chk(c, m):
    global ok; print(('OK    ' if c else 'ECHEC ') + m); ok = ok and c
cmd(1); step(secs(2.0)); cmd(1); step(6)
chk(A.v_br_on == 0 and A.v_br_sl == 0, 'boucle enregistree : BR off, slider 78 = 0')
A.v_br_sl = 1.0; step(3)
chk(A.v_br_on == 1, 'REAPER met le slider a 1 -> Beat Repeat ON (br_on=%s)' % A.v_br_on)
chk(A.v_br_sl == 1.0, 'le slider suit l etat reel (%s)' % A.v_br_sl)
A.v_br_sl = 0.0; step(3)
chk(A.v_br_on == 0, 'REAPER met le slider a 0 -> Beat Repeat OFF')
c0 = GM[112000 + 14]
cmd(33); step(3)
chk(A.v_br_on == 1 and GM[112000 + 13] == 98 and GM[112000 + 14] > c0 and GM[112000 + 15] == 1, 'cmd 33 : id 98 publie (id=%s val=%s)' % (GM[112000 + 13], GM[112000 + 15]))
cmd(33); step(3)
cmd(4); step(3)
chk(GM[112000 + 13] == 92 and GM[112000 + 15] == 1, 'cmd 4 (reverse) : id 92 publie')
cmd(7); step(3)
chk(GM[112000 + 13] == 95 and GM[112000 + 15] == 1, 'cmd 7 (cloud) : id 95 publie')
cmd(8); step(3)
chk(GM[112000 + 13] == 96, 'cmd 8 (link) : id 96 publie')
c1 = GM[112000 + 14]; step(10)
chk(GM[112000 + 14] == c1, 'sans commande : rien n est republie')
print('TOUT OK' if ok else 'ECHECS')
