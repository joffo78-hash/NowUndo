"""9 dec. : REC>DUB (cmd 51-53, gmem 6090) et Reverse intelligent (cmd 50) dans le JSFX.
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
def rec_loop(m):          # REC, ~1 s, REC (fin)
    cmd(m, 1); step(int(1.0 * SR / BLK)); cmd(m, 1); step(40)
# --- Reverse intelligent (50)
cmd(A, 50); check('court : reverse ON', A.v_rev_on == 1 and A.v_pingpong_on == 0, (A.v_rev_on, A.v_pingpong_on))
cmd(A, 50, 1); check('long : reverse annule + AUTO REV on', A.v_rev_on == 0 and A.v_pingpong_on == 1, (A.v_rev_on, A.v_pingpong_on))
cmd(A, 50); check('court en AUTO REV : retour en NORMAL', A.v_rev_on == 0 and A.v_pingpong_on == 0, (A.v_rev_on, A.v_pingpong_on))
cmd(A, 50, 1); check('long juste apres la sortie : rien', A.v_rev_on == 0 and A.v_pingpong_on == 0, (A.v_rev_on, A.v_pingpong_on))
cmd(A, 50); cmd(A, 50); check('court x2 : reverse on puis off', A.v_rev_on == 0 and A.v_pingpong_on == 0, (A.v_rev_on, A.v_pingpong_on))
# --- REC>DUB : mode global
GM[6090] = 0; rec_loop(A)
check('sans mode : fin du 1er REC = PLAY (2)', A.v_state == 2, A.v_state)
cmd(A, 2); step(4)
cmd(A, 53); step(2)
check('53 : mode REC>DUB ON (gmem 6090)', GM[6090] == 1, GM[6090])
GM[6091] = 0; cmd(A, 53); check('53 encore : OFF', GM[6090] == 0, GM[6090])
GM[6091] = 0; cmd(A, 53, 1); check('53 arg 1 : ON', GM[6090] == 1, GM[6090])
rec_loop(A)
check('mode ON : fin du 1er REC = OVERDUB (3)', A.v_state == 3, A.v_state)
cmd(A, 1); step(4)
check('REC suivant sur la boucle : sortie du dub (2)', A.v_state == 2, A.v_state)
cmd(A, 1); step(4)
check('puis dub normal (3), pas de re-bascule', A.v_state == 3, A.v_state)
# --- REC long (51) sur une prise vide : annule + mode
cmd(A, 2); step(4); GM[6090] = 0
cmd(A, 1); step(10)
check('REC en cours (1)', A.v_state == 1, A.v_state)
cmd(A, 51, 1); step(4)
check('REC long : prise annulee (0, vide) + mode ON', A.v_state == 0 and A.v_length <= 0 and GM[6090] == 1, (A.v_state, A.v_length, GM[6090]))
cmd(A, 51, 2); check('REC long arg 2 : mode OFF', GM[6090] == 0, GM[6090])
# --- 52 : overdub pour cette prise seulement
GM[6090] = 0; cmd(A, 52); step(10)
check('52 sur looper vide : REC (1)', A.v_state == 1, A.v_state)
step(int(1.0 * SR / BLK)); cmd(A, 52); step(10)
check('52 pendant le 1er REC : fin du REC directement en OVERDUB (3)', A.v_state == 3, A.v_state)
cmd(A, 1); step(4)
check('52 ne reste pas : mode global toujours OFF', GM[6090] == 0, GM[6090])
cmd(A, 2); step(4); rec_loop(A)
check('apres : REC normal = PLAY (2)', A.v_state == 2, A.v_state)
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
