"""30 nov. : Slicer en AUTO : note tenue (1 ou 2 attaques) -> grille ; batterie -> transitoires (Strict ON = defaut).
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tslcauto.py ."""
import sys, math, os
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = os.environ.get('JS', 'v327.jsfx')
fails = [0]; n = [0]
def check(name, ok, info=''):
    n[0] += 1
    if not ok: fails[0] += 1
    print(('OK   ' if ok else 'FAIL ') + name + ('  ' + str(info) if info != '' else ''))
def run(kind):
    A = load(path, 'tsa' + kind); bench.jsfx_path_of[A] = path; GM = A.GM
    MODE = [kind]
    def sig(k):
        if MODE[0] == 'drums': return sig_drums(k)
        if MODE[0] == 'held': return 0.4 * min(1.0, k / 2000.0) * math.sin(k * 0.031) * (1 + 0.1 * math.sin(k * 0.0003))
        if MODE[0] == 'two': return (0.5 if (k % 24000) < 12000 else 0.25) * min(1.0, (k % 24000) / 300.0) * math.sin(k * 0.031)
        return 0.0
    class R(Run):
        def __init__(s, m, sg, i):
            bench.jsfx_path_of[m] = path; Run.__init__(s, m, sg); m.v_manual_id = float(i); m.sec_init(); m.sec_slider()
    ra = R(A, sig, 1)
    def step(nb=1): ra.run(BLK * nb)
    def base(): return 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
    def cmd(c): GM[base() + 48] = c; step(1)
    cmd(1); step(int(1.0 * SR / BLK)); cmd(1); step(40)
    cmd(6); step(int(1.5 * SR / BLK))
    return A
for kind, want in (('held', 1), ('two', 1), ('drums', 0)):
    A = run(kind)
    check('%s -> %s' % (kind, 'grille' if want else 'transitoires'), int(A.v_slicer_src) == want, ('src', A.v_slicer_src, 'auto', A.v_src_auto, 'attaques', A.v_an_ne, 'slices', A.v_trans_count))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
