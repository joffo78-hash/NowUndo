"""29 nov. : presets du Slicer COMPLETS (reglages + motif par numero de slice), copie entre loopers (commande 41),
relecture du projet (simulee : memoire des presets recopiee dans une instance neuve).
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tslpreset.py ."""
import sys, math
sys.path.insert(0, sys.argv[1])
import bench
from bench import *

path = 'v327.jsfx'
A = load(path, 'spA'); bench.jsfx_path_of[A] = path
B = load(path, 'spB'); bench.jsfx_path_of[B] = path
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
    while (m.v_analysing or m.v_trans_count < 1 or m.v_pp_pend >= 0) and k < lim: step(); k += 1
    return k
def pattern(m, cnt=None):
    tc = int(m.v_trans_count); ln = int(m.f_get_slicer_len()) if cnt is None else cnt
    tm = int(m.v_trans_mem); sq = int(m.v_seq_mem)
    out = []
    for i in range(ln):
        p = m.M[sq + i]
        j = min(range(tc), key=lambda q: abs(m.M[tm + q] - p))
        out.append(j)
    return out
def setpat(m, idx):
    tm = int(m.v_trans_mem); sq = int(m.v_seq_mem); tc = int(m.v_trans_count)
    for i, j in enumerate(idx): m.M[sq + i] = m.M[tm + (j % tc)]

# A et B enregistrent ~2 s
cmd(A, 1); cmd(B, 1); step(int(2.0 * SR / BLK)); cmd(A, 1); cmd(B, 1); step(20)
print('boucles : A %.2f s, B %.2f s' % (A.v_length / SR, B.v_length / SR))
cmd(A, 6); cmd(B, 6); wait_an(A); wait_an(B)
print('slices : A %d, B %d' % (A.v_trans_count, B.v_trans_count))
# preset 1 de A : reglages + motif choisi
par(A, 14, 1); par(A, 47, 8)           # mode Steps (param 14), 8 pas
for i, v in ((15, 2), (16, 40), (61, 0.7), (55, 12), (42, 52)): par(A, i, v)   # rate 15, decay 16
step(4)
DEC1 = A.v_slice_decay_pos   # decay 40 ms (param 16) = position du curseur
P1 = [0, 1, 2, 3, 3, 2, 1, 0]; setpat(A, P1); step(2)
check('A preset 1 : motif pose', pattern(A, 8) == P1, pattern(A, 8))
# preset 2 : vide -> copie du 1, puis reglages et motif differents (Max Slices 8 = nouvelle analyse)
par(A, 49, 2); step(4)
check('preset 2 neuf = copie du 1', pattern(A, 8) == P1 and A.v_slicer_sub == 2)
for i, v in ((15, 4), (16, 90), (61, 0.3), (48, 8)): par(A, i, v)
wait_an(A); step(4)
P2 = [5, 4, 3, 2, 1, 0, 5, 4]; setpat(A, P2); step(2)
print('preset 2 : slices %d, rate %d, decay %.0f, mix %.2f' % (A.v_trans_count, A.v_slicer_sub, A.v_slice_decay_pos, A.v_slx_mix))
# retour au preset 1 : tous les reglages + le motif reviennent (apres la nouvelle analyse a 16 slices)
par(A, 49, 1); wait_an(A); step(4)
check('preset 1 : rate 2', A.v_slicer_sub == 2, A.v_slicer_sub)
check('preset 1 : decay 40 ms', abs(A.v_slice_decay_pos - DEC1) < 1e-9, A.v_slice_decay_pos)
check('preset 1 : decay JOUE = 40 ms (pas seulement le curseur)', abs(A.v_slice_decay_ms - 40) < 0.6, A.v_slice_decay_ms)
check('preset 1 : dry/wet 0.7', abs(A.v_slx_mix - 0.7) < 1e-6, A.v_slx_mix)
check('preset 1 : attack 12', A.v_slice_attack_ms == 12, A.v_slice_attack_ms)
check('preset 1 : root 52', A.v_sampler_root == 52, A.v_sampler_root)
check('preset 1 : max slices 16 (re-analyse)', A.v_max_slices == 16 and A.v_trans_count > 8, (A.v_max_slices, A.v_trans_count))
check('preset 1 : motif rendu', pattern(A, 8) == P1, pattern(A, 8))
step(200)
check('motif garde apres 200 blocs', pattern(A, 8) == P1, pattern(A, 8))
par(A, 49, 2); wait_an(A); step(4)
check('preset 2 : rate 4, max 8, motif', A.v_slicer_sub == 4 and A.v_max_slices == 8 and pattern(A, 8) == P2, (A.v_slicer_sub, A.v_max_slices, pattern(A, 8)))
par(A, 49, 1); wait_an(A); step(4)
# copie du preset courant de A (preset 1) dans le preset courant de B
cmd(A, 42); step(2)                       # COPIER sur A (preset 1)
check('presse-papiers : source L%d preset %d' % (GM[125998], GM[125997]), GM[125998] == int(A.v_inst_idx) + 1 and GM[125997] == 1)
par(A, 49, 2); wait_an(A); step(4)        # A change de preset apres la copie : le presse-papiers garde le preset 1
cmd(B, 43); wait_an(B); step(6)           # COLLER sur B
check('copie A -> B : decay joue 40 ms', abs(B.v_slice_decay_ms - 40) < 0.6, B.v_slice_decay_ms)
check('copie A -> B : rate 2, decay 40, mix 0.7, mode Steps', B.v_slicer_sub == 2 and abs(B.v_slice_decay_pos - DEC1) < 1e-9 and abs(B.v_slx_mix - 0.7) < 1e-6 and B.v_slicer_mode == 1,
      (B.v_slicer_sub, B.v_slice_decay_pos, B.v_slx_mix, B.v_slicer_mode))
check('copie A -> B : meme motif (numeros de slices)', pattern(B, 8) == P1, pattern(B, 8))
par(A, 49, 1); wait_an(A); step(4)
check('A inchange', pattern(A, 8) == P1 and A.v_slicer_sub == 2)
# deux cibles a la fois (groupe) : C = B une 2e fois, en parallele d'une 2e demande
par(B, 49, 3); step(4)
cmd(B, 43); wait_an(B); step(6)
check('copie dans le preset 3 de B', B.v_slicer_preset == 3 and pattern(B, 8) == P1)
# relecture du projet (simulee) : une instance neuve recoit la memoire des presets de A
A.f_preset_store(A.v_preset_cur)
mem = [A.M[int(A.v_preset_mem) + i] for i in range(int(A.v_pslot) * 4)]
C = load(path, 'spC'); C.GM = {} if False else A.GM; C._clock = A._clock
rc = R(C, sig_drums, 3)
for i, v in enumerate(mem): C.M[int(C.v_preset_mem) + i] = v
C.v_slicer_preset = 1.0; C.v_preset_cur = -1.0; C.v_sp_ser = 1.0
def stepc(nb=1):
    for _ in range(nb): rc.run(BLK)
stepc(4)
check('projet relu : reglages du preset 1 remis', C.v_slicer_sub == 2 and abs(C.v_slx_mix - 0.7) < 1e-6, (C.v_slicer_sub, C.v_slx_mix))
check('projet relu, pas de boucle : motif en attente', C.v_pp_pend == 0, C.v_pp_pend)
GM[base(C) + 48] = 1; stepc(2); stepc(int(2.0 * SR / BLK)); GM[base(C) + 48] = 1; stepc(20)
GM[base(C) + 48] = 6; stepc(2)
k = 0
while (C.v_analysing or C.v_trans_count < 1 or C.v_pp_pend >= 0) and k < 4000: stepc(); k += 1
check('nouvelle boucle : motif du preset pose', pattern(C, 8) == P1, pattern(C, 8))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
