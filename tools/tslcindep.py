"""1er dec. : deux loopers en Slicer avec la meme Slice Density ne doivent PAS couper les memes slices (chaque instance a
son propre generateur aleatoire ; au banc, comme sans doute dans REAPER, rand() donne la meme suite dans chaque instance).
Usage : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tslcindep.py . [v327.jsfx]"""
import sys
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = sys.argv[2] if len(sys.argv) > 2 else 'v327.jsfx'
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
mods = []
for k in (1, 2):
    M = load(path, 'tind%d' % k); bench.jsfx_path_of[M] = path
    mods.append((M, R(M, lambda t: sig_drums(t), k)))
def step(nb=1):
    for M, r in mods: r.run(BLK * nb)
def cmd(M, c):
    b = 1000 + int(M.v_inst_idx) * 600 + (int(M.v_active_part) - 1) * 200
    M.GM[b + 48] = c
def par(M, i, v):
    b = 1000 + int(M.v_inst_idx) * 600 + (int(M.v_active_part) - 1) * 200
    M.GM[b + 180] = i; M.GM[b + 181] = v
for M, r in mods: cmd(M, 1)
step(1); step(int(1.0 * SR / BLK))
for M, r in mods: cmd(M, 1)
step(40)
for M, r in mods: cmd(M, 6)
step(int(1.5 * SR / BLK))
for M, r in mods: par(M, 71, 50)
step(2)
seqs = [[], []]; last = [M.v_last_slicer_step for M, r in mods]
for _ in range(int(4 * SR / BLK)):
    step(1)
    for j, (M, r) in enumerate(mods):
        if M.v_last_slicer_step != last[j]:
            last[j] = M.v_last_slicer_step; seqs[j].append(1 if M.v_slice_mute_target < 0.5 else 0)
m = min(len(seqs[0]), len(seqs[1]))
a, b = seqs[0][:m], seqs[1][:m]
same = sum(1 for x, y in zip(a, b) if x == y)
print('L1', ''.join(map(str, a))); print('L2', ''.join(map(str, b)))
check('assez de slices', m >= 16, m)
check('L1 : environ la moitie muettes', 0.25 < sum(a) / m < 0.75, sum(a))
check('L2 : environ la moitie muettes', 0.25 < sum(b) / m < 0.75, sum(b))
check('L1 et L2 ne coupent pas les memes slices', same < m * 0.85, '%d / %d identiques' % (same, m))
print('TOUT OK (%d)' % n[0] if fails[0] == 0 else '%d ECHEC(S) sur %d' % (fails[0], n[0]))
