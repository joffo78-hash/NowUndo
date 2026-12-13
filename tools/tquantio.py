"""30 nov. : changer la fraction (Quantize In/Out) ne bouge plus In / Out ; elle s'applique au prochain reglage.
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tquantio.py ."""
import sys
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = 'v327.jsfx'
A = load(path, 'tqio'); bench.jsfx_path_of[A] = path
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
ra = R(A, sig_drums, 1)
def step(nb=1):
    for _ in range(nb): ra.run(BLK)
def base(): return 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
def cmd(c, arg=None):
    b = base()
    if arg is not None: GM[b + 49] = arg
    GM[b + 48] = c; step(2)
def par(i, v): b = base(); GM[b + 181] = v; GM[b + 180] = i; step(2)
def edit(c, v1=None, v2=None):
    b = base()
    if v1 is not None: GM[b + 161] = v1
    if v2 is not None: GM[b + 162] = v2
    GM[b + 160] = c; step(2)
cmd(1); step(int(2.0 * SR / BLK)); cmd(1); step(20)
L = A.v_length
print('boucle %.0f' % L)
edit(1, L * 0.137); edit(2, None, L * 0.71)
s0, w0 = A.v_loop_start, A.v_loop_width
par(59, 3)                                                       # Quantize 1/4
check('fraction 1/4 : In / Out pas bouges', A.v_loop_start == s0 and A.v_loop_width == w0, (s0 / L, (s0 + w0) / L, A.v_loop_start / L))
cmd(23)                                                          # bouton Quantise (fraction suivante)
check('commande 23 : In / Out pas bouges', A.v_loop_start == s0 and A.v_loop_width == w0)
par(59, 3)
edit(1, L * 0.30)                                                # prochain reglage de In : cale sur 1/4
check('prochain In = cale sur 1/4 (0.25), Out garde', abs(A.v_loop_start / L - 0.25) < 1e-6 and abs((A.v_loop_start + A.v_loop_width) / L - 0.71) < 1e-6,
      (A.v_loop_start / L, (A.v_loop_start + A.v_loop_width) / L))
edit(2, None, L * 0.69)
check('prochain Out = cale sur 1/4 (0.75)', abs((A.v_loop_start + A.v_loop_width) / L - 0.75) < 1e-6, (A.v_loop_start + A.v_loop_width) / L)
cmd(33)                                                          # Beat Repeat : la fraction reste la taille du BR
w_br = A.v_loop_width; par(59, 5); 
check('Beat Repeat : la fraction change toujours la fenetre', A.v_loop_width != w_br, (w_br, A.v_loop_width))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
