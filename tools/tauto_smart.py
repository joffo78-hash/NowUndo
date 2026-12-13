"""9 dec. : Auto intelligent (cmd 49) : looper vide = REC en attente, boucle = Auto-Replace, OFF = sortie / annulation.
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 trepgrp.py ."""
import sys, math
sys.path.insert(0, sys.argv[1])
import bench
from bench import *

path = 'v327.jsfx'
A = load(path, 'rgA'); bench.jsfx_path_of[A] = path
B = load(path, 'rgB'); bench.jsfx_path_of[B] = path
B.GM = A.GM; B._clock = A._clock
GM = A.GM
fails = [0]; n = [0]
def check(name, ok, info=''):
    n[0] += 1
    if not ok: fails[0] += 1
    print(('OK   ' if ok else 'FAIL ') + name + ('  ' + str(info) if info != '' else ''))

class R(Run):
    def __init__(s, m, sig, ident):
        bench.jsfx_path_of[m] = path
        Run.__init__(s, m, sig)
        m.v_manual_id = float(ident); m.sec_init(); m.sec_slider()
def sigB(k): return sig_drums(k + 3000)
SILENT = [False]
def sigA(k): return 0.0 if SILENT[0] else sig_drums(k)
ra = R(A, sigA, 1); rb = R(B, sigB, 2)
def step(nb=1):
    for _ in range(nb):
        ra.run(BLK); rb.run(BLK)
def base(m): return 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
def cmd(m, c, arg=None):
    b = base(m)
    if arg is not None: GM[b + 49] = arg
    GM[b + 48] = c; step(2)
def par(m, i, v):
    b = base(m); GM[b + 181] = v; GM[b + 180] = i; step(2)
def wait_an(m, lim=4000):
    k = 0
# A : looper VIDE ; B : boucle enregistree
cmd(B, 1); step(int(1.0 * SR / BLK)); cmd(B, 1); step(40)
check('B a une boucle en lecture', B.v_length > 0 and B.v_state == 2, (B.v_length, B.v_state))
SILENT[0] = True; step(10)
cmd(A, 49); step(4)
check('A vide : Auto ON + REC en attente (etat 7)', A.v_auto_on == 1 and A.v_state == 7, (A.v_auto_on, A.v_state))
cmd(B, 49); step(4)
check('B boucle : Auto ON + Auto-Replace (etat 5)', B.v_auto_on == 1 and B.v_state == 5, (B.v_auto_on, B.v_state))
cmd(A, 49); step(4)
check('A : OFF annule le REC en attente (etat 0, Auto 0)', A.v_auto_on == 0 and A.v_state == 0 and A.v_length <= 0, (A.v_auto_on, A.v_state, A.v_length))
cmd(B, 49); step(4)
check('B : OFF = Auto-Replace coupe (Play), Auto 0', B.v_auto_on == 0 and B.v_state == 2, (B.v_auto_on, B.v_state))
cmd(B, 49, 1); step(4); cmd(B, 49, 1); step(4)
check('arg 1 = ON sans bascule (2 fois de suite : reste ON, Auto-Replace)', B.v_auto_on == 1 and B.v_state == 5, (B.v_auto_on, B.v_state))
cmd(B, 49, 2); step(4)
check('arg 2 = OFF', B.v_auto_on == 0 and B.v_state == 2, (B.v_auto_on, B.v_state))
# pendant un REC : seul Auto s'allume
SILENT[0] = False; cmd(A, 49, 2); step(4); cmd(A, 1); step(20)
check('A en REC (etat 1)', A.v_state == 1, A.v_state)
cmd(A, 49); step(4)
check('pendant un REC : Auto s allume, le REC continue', A.v_auto_on == 1 and A.v_state == 1, (A.v_auto_on, A.v_state))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
