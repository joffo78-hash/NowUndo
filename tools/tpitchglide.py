"""30 nov. : Scaler Free = Pitch glisse (~50 ms) ; saut > 2 demi-tons = rapide ; gamme = rapide.
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tpitchglide.py ."""
import sys
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = 'v327.jsfx'
A = load(path, 'tpg'); bench.jsfx_path_of[A] = path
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
ra = R(A, lambda k: 0.0, 1)
def par(i, v): b = 1000 + int(A.v_inst_idx) * 600 + 200 * (int(A.v_active_part) - 1); GM[b + 181] = v; GM[b + 180] = i; ra.run(BLK)
ra.run(BLK * 4)
# knob qui avance de 0,38 demi-ton toutes les 33 ms (pas d'un CC sur +-24)
steps = []
for k in range(10):
    par(4, (k + 1) * 0.38); before = A.v_sm_pitch
    ra.run(int(SR * 0.033) - BLK)
    steps.append(A.v_sm_pitch)
inc = [steps[i] - steps[i - 1] for i in range(1, len(steps))]
check('Free : le Pitch avance en continu (pas de marche)', all(0.2 < d < 0.5 for d in inc[3:]), [round(d, 3) for d in inc])
ra.run(int(SR * 0.2)); check('Free : valeur atteinte', abs(A.v_sm_pitch - 3.8) < 0.01, round(A.v_sm_pitch, 3))
par(4, 15.8); ra.run(int(SR * 0.02)); check('saut de 12 : rapide (< 20 ms)', abs(A.v_sm_pitch - 15.8) < 0.1, round(A.v_sm_pitch, 3))
par(70, 4); ra.run(BLK); par(4, 16.0); ra.run(int(SR * 0.03))
check('gamme majeure : rapide comme avant', abs(A.v_sm_pitch - A.v_pitch) < 0.05, (A.v_pitch, round(A.v_sm_pitch, 3)))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
