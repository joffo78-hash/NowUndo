"""30 nov. : QUANTIZE REPLACE en Slicer : chaque fragment = une slice entiere, calee sur la slice (Auto-Replace : seulement les slices ou un
signal a ete detecte ; Rec Density = probabilite par slice). Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tqrep.py ."""
import sys, math
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = 'v327.jsfx'
A = load(path, 'tqr'); bench.jsfx_path_of[A] = path
GM = A.GM
fails = [0]; n = [0]
def check(name, ok, info=''):
    n[0] += 1
    if not ok: fails[0] += 1
    print(('OK   ' if ok else 'FAIL ') + name + ('  ' + str(info) if info != '' else ''))
MODE = ['drums']
def sig(k):
    if MODE[0] == 'drums': return sig_drums(k)
    if MODE[0] == 'burst': return 0.5 * math.sin(k * 0.05) if BURST[0] <= k < BURST[1] else 0.0
    return 0.0
BURST = [0, 0]
class R(Run):
    def __init__(s, m, sg, ident):
        bench.jsfx_path_of[m] = path
        Run.__init__(s, m, sg)
        m.v_manual_id = float(ident); m.sec_init(); m.sec_slider()
ra = R(A, sig, 1)
def step(nb=1): ra.run(BLK * nb)
def base(): return 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
def cmd(c):
    GM[base() + 48] = c; step(1)
cmd(1); step(int(1.0 * SR / BLK)); cmd(1); MODE[0] = 'none'; step(40)
A.v_src_auto = 0; A.v_slider56 = 0; A.v_slicer_src = 1; A.v_slider31 = 1; A.v_slicer_mode = 1; A.v_slider13 = 1; A.m = None
cmd(6); step(int(1.0 * SR / BLK))
L = int(A.v_length); tc = int(A.v_trans_count); tm = [A.M[int(A.v_trans_mem) + i] for i in range(tc)]
print('boucle', L, 'slices', tc, 'pas', A.v_samples_per_step)
def snap(): b = int(A.v_left_buf); return [A.M[b + k] for k in range(L)]
def regions(a, b):
    ch = [k for k in range(L) if abs(a[k] - b[k]) > 1e-6]
    if not ch: return []
    out = []; s0 = ch[0]; pr = ch[0]
    for k in ch[1:]:
        if k > pr + 64: out.append((s0, pr)); s0 = k
        pr = k
    out.append((s0, pr)); return out
# Auto-Replace : une salve courte au milieu du temps
cmd(19); step(2)
before = snap()
cmd(10); step(int(0.3 * SR / BLK))
t0 = ra.n if hasattr(ra, 'n') else None
k_now = len(ra.out)
BURST[0] = k_now + int(0.02 * SR); BURST[1] = BURST[0] + int(0.01 * SR); MODE[0] = 'burst'
step(int(0.8 * SR / BLK)); MODE[0] = 'none'
cmd(10); step(int(0.3 * SR / BLK))
after = snap()
rg = regions(before, after)
print('regions ecrites :', rg)
sl = A.v_samples_per_step * max(0.01, A.v_varispeed)
check('une seule slice ecrite (salve courte)', len(rg) == 1, len(rg))
if rg:
    a, b = rg[0]
    near = min(abs(a - t) for t in tm)
    check('debut = debut d une slice', near < 8, near)
    check('longueur = une slice', abs((b - a + 1) - sl) < sl * 0.05 + 8, (b - a + 1, round(sl)))
# Replace (sans Auto) + Rec Density 50 : environ la moitie des slices, chacune entiere
cmd(19); step(2)
A.v_dens_occ = 50.0; A.v_slider28 = 50.0
MODE[0] = 'drums'
before = snap(); cmd(9); step(int(1.5 * SR / BLK)); cmd(9); MODE[0] = 'none'; step(int(0.3 * SR / BLK))
after = snap(); rg = regions(before, after)
print('Replace + Rec Density 50 :', len(rg), 'fragments')
lens = [b - a + 1 for a, b in rg]
check('des fragments ecrits mais pas tous', 0 < len(rg) < 2.0 * SR / sl, len(rg))
check('chaque fragment = un multiple d une slice', all(abs((x / sl) - round(x / sl)) < 0.08 for x in lens), [round(x / sl, 2) for x in lens])
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
