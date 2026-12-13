"""30 nov. : Replace sur un groupe ou un looper a Auto = Auto-Replace pour tous (pas d effacement en silence).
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
ra = R(A, sig_drums, 1); rb = R(B, sigB, 2)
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
cmd(A, 1); cmd(B, 1); step(int(1.0 * SR / BLK)); cmd(A, 1); cmd(B, 1); step(40)
cmd(A, 19)   # Auto sur A seulement
step(4)
print('auto A', A.v_auto_on, 'auto B', B.v_auto_on)
GM[6001] = 1; GM[6002] = 1   # A et B dans le groupe 1
cmd(A, 9); cmd(B, 9); step(4)
check('A (Auto) passe en Auto-Replace', A.v_state == 5, A.v_state)
check('B (sans Auto, meme groupe) passe aussi en Auto-Replace', B.v_state == 5, B.v_state)
cmd(A, 9); cmd(B, 9); step(4)
GM[6002] = 0                 # B hors groupe
cmd(B, 9); step(4)
check('B seul sans Auto = Replace normal', B.v_state == 4, B.v_state)
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
