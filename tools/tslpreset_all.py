"""30 nov. : TOUS les reglages du preset Slicer reviennent (variable + slider + valeur derivee jouee).
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tslpreset_all.py ."""
import sys
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = 'v327.jsfx'
A = load(path, 'spall'); bench.jsfx_path_of[A] = path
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
def base(m): return 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
def cmd(c, arg=None):
    b = base(A)
    if arg is not None: GM[b + 49] = arg
    GM[b + 48] = c; step(2)
def par(i, v):
    b = base(A); GM[b + 181] = v; GM[b + 180] = i; step(2)
def wait_an(lim=4000):
    k = 0
    while (A.v_analysing or A.v_trans_count < 1 or A.v_pp_pend >= 0) and k < lim: step(); k += 1
cmd(1); step(int(2.0 * SR / BLK)); cmd(1); step(20); cmd(6); wait_an()
# (variable, slider, valeur preset 1, valeur preset 2) : reglages poses comme si on bougeait les curseurs du JSFX
S = [('slicer_sub', 14, 1, 4), ('slice_decay_pos', 15, 40, 90), ('slicer_src', 31, 0, 1), ('grid_sub', 32, 2, 4),
     ('slicer_pitch_spread', 33, 30, 70), ('clk_src', 46, 0, 1), ('max_slices', 48, 12, 6), ('det_thresh', 50, 0.05, 0.2),
     ('det_hold_ms', 51, 40, 120), ('slice_attack_ms', 55, 10, 30), ('src_auto', 56, 1, 0), ('slicer_link', 57, 0, 1),
     ('det_strict', 58, 0, 1), ('slx_mix', 60, 0.7, 0.3), ('sampler_root', 42, 52, 60), ('sampler_release', 44, 200, 900),
     ('slicer_mode', 13, 1, 2), ('slicer_steps', 47, 8, 12)]
def setall(col):
    for v, sl, a, b in S:
        x = a if col == 0 else b
        setattr(A, 'v_' + v, float(x))
    A.sec_slider(); step(4)
par(49, 1); step(4); setall(0); wait_an(); step(4)
ms1 = A.v_slice_decay_ms
par(49, 2); step(4); setall(1); wait_an(); step(4)
ms2 = A.v_slice_decay_ms
print('decay joue : preset 1 %.1f ms, preset 2 %.1f ms' % (ms1, ms2))
par(49, 1); wait_an(); step(8)
for v, sl, a, b in S:
    got = getattr(A, 'v_' + v)
    check('preset 1 : %s = %s' % (v, a), abs(got - a) < 1e-6, got)
check('preset 1 : decay JOUE', abs(A.v_slice_decay_ms - ms1) < 0.6, (A.v_slice_decay_ms, ms1))
check('preset 1 : attack effective', abs(A.v_slice_att_eff_ms - min(10, ms1)) < 0.6, A.v_slice_att_eff_ms)
par(49, 2); wait_an(); step(8)
for v, sl, a, b in S:
    got = getattr(A, 'v_' + v)
    check('preset 2 : %s = %s' % (v, b), abs(got - b) < 1e-6, got)
check('preset 2 : decay JOUE', abs(A.v_slice_decay_ms - ms2) < 0.6, (A.v_slice_decay_ms, ms2))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
# 30 nov. : CLEAR ALL (commande 44) : 4 presets vides + reglages d'origine
cmd(44); wait_an(); step(8)
pm = int(A.v_preset_mem); ps = int(A.v_pslot)
check('clear : 4 presets remplis', all(A.M[pm + k * ps] == 1 for k in range(4)), [A.M[pm + k * ps] for k in range(4)])
ST = pm + 4 + 256 * 2
check('clear : les 4 presets = reglages d\'origine (rate 3, decay 75, mix 1, max 16)', all(A.M[ST + k * ps + 0] == 3 and A.M[ST + k * ps + 1] == 75 and A.M[ST + k * ps + 13] == 1 and A.M[ST + k * ps + 6] == 16 for k in range(4)))
check('clear : reglages d\'origine', A.v_slicer_sub == 3 and A.v_slice_decay_ms == 150 and A.v_slx_mix == 1 and A.v_max_slices == 16 and A.v_slicer_preset == 1,
      (A.v_slicer_sub, A.v_slice_decay_ms, A.v_slx_mix, A.v_max_slices, A.v_slicer_preset))
par(14, 1); par(15, 5); step(4); par(49, 3); wait_an(); step(6)
check('clear puis preset 3 : reglages d\'origine', A.v_slicer_sub == 3 and A.v_slicer_mode == 5, (A.v_slicer_sub, A.v_slicer_mode))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
