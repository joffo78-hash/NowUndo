"""30 nov. : Slice Density (param 71, lecture : % de slices jouees) separee de Rec Density (param 29, en Slicer : % de slices
enregistrees en Replace / overdub) = Quantize Replace facon Echoplex.
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tslcdens.py ."""
import sys
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = 'v327.jsfx'
A = load(path, 'tsd'); bench.jsfx_path_of[A] = path
GM = A.GM
fails = [0]; n = [0]
def check(name, ok, info=''):
    n[0] += 1
    if not ok: fails[0] += 1
    print(('OK   ' if ok else 'FAIL ') + name + ('  ' + str(info) if info != '' else ''))
class R(Run):
    def __init__(s, m, sg, ident):
        bench.jsfx_path_of[m] = path
        Run.__init__(s, m, sg)
        m.v_manual_id = float(ident); m.sec_init(); m.sec_slider()
ra = R(A, lambda k: sig_drums(k), 1)
def step(nb=1): ra.run(BLK * nb)
def base(): return 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
def cmd(c):
    GM[base() + 48] = c; step(1)
def par(i, v):
    GM[base() + 180] = i; GM[base() + 181] = v; step(1)
cmd(1); step(int(1.0 * SR / BLK)); cmd(1); step(40)
cmd(6); step(int(1.5 * SR / BLK))
def watch(nblk):
    mut, on, tot, last = 0, 0, 0, A.v_last_slicer_step
    for _ in range(nblk):
        step(1)
        s = A.v_last_slicer_step
        if s != last:
            last = s; tot += 1
            mut += A.v_slice_mute_target < 0.5
            on += A.v_dens_tgt > 0.5
    return tot, mut, on
par(71, 50); par(29, 100); cmd(9)
tot, mut, on = watch(int(3 * SR / BLK))
check('Slice Density 50 : environ la moitie des slices muettes', 0.25 < mut / tot < 0.75, (tot, mut))
check('publie en 112000..+8', GM[112000 + 8] == 50)
check('Rec Density 100 : ecriture pleine (dens_g = 1)', A.v_dens_g > 0.999)
cmd(3); step(4); cmd(3); step(4)
par(71, 100); par(29, 50); cmd(9)
tot, mut, on = watch(int(3 * SR / BLK))
check('Slice Density 100 : aucune slice muette', mut == 0, (tot, mut))
check('Rec Density 50 : environ la moitie des slices enregistrees', 0.25 < on / tot < 0.75, (tot, on))
cmd(3); step(4)
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
