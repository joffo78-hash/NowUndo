"""30 nov. : Slicer en grille = l'ordre des slices ne bouge pas apres un overdub (Quantize Replace).
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tslcgrid_keep.py . [auto]"""
import sys
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
AUTO = len(sys.argv) > 2 and sys.argv[2] == 'auto'
path = 'v327.jsfx'
A = load(path, 'tgk'); bench.jsfx_path_of[A] = path
GM = A.GM
fails = [0]; n = [0]
def check(name, ok, info=''):
    n[0] += 1
    if not ok: fails[0] += 1
    print(('OK   ' if ok else 'FAIL ') + name + ('  ' + str(info) if info != '' else ''))
LIVE = [1.0]
class R(Run):
    def __init__(s, m, sg, ident):
        bench.jsfx_path_of[m] = path
        Run.__init__(s, m, sg)
        m.v_manual_id = float(ident); m.sec_init(); m.sec_slider()
ra = R(A, lambda k: sig_drums(k) * LIVE[0], 1)
def step(nb=1): ra.run(BLK * nb)
def base(): return 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
def cmd(c):
    GM[base() + 48] = c; step(1)
def par(i, v):
    GM[base() + 180] = i; GM[base() + 181] = v; step(1)
cmd(1); step(int(1.0 * SR / BLK)); cmd(1); LIVE[0] = 0.0; step(40)
if not AUTO:
    A.v_src_auto = 0; A.v_slider56 = 0; A.v_slicer_src = 1; A.v_slider31 = 1
else:
    LIVE[0] = 0.0
par(14, 1)   # mode Steps (sequence aleatoire)
cmd(6); step(int(1.0 * SR / BLK))
print('source', A.v_slicer_src, 'auto', A.v_src_auto, 'slices', A.v_trans_count, 'mode', A.v_slicer_mode)
def seq(): return [A.M[int(A.v_seq_mem) + i] for i in range(int(A.f_get_slicer_len()))]
s0 = seq(); t0 = [A.M[int(A.v_trans_mem) + i] for i in range(int(A.v_trans_count))]
# overdub d'un signal different (attaques nouvelles), puis sortie et quelques tours
LIVE[0] = 1.0; cmd(1); step(int(1.2 * SR / BLK)); cmd(1); LIVE[0] = 0.0; step(int(2.5 * SR / BLK))
s1 = seq(); t1 = [A.M[int(A.v_trans_mem) + i] for i in range(int(A.v_trans_count))]
check('slices identiques apres overdub', t0 == t1, (len(t0), len(t1)))
check('ordre des slices identique apres overdub', s0 == s1)
cmd(14); step(int(1.0 * SR / BLK))   # undo
check('ordre identique apres undo', seq() == s0)
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
