"""Pire bloc (1er dec.) : instructions EEL par BLOC (moyenne / max) et lignes du JSFX qui dominent le pire bloc.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tpeak.py . v327.jsfx"""
import sys, collections, re
import eel2py
eel2py.MARKS = True
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, 'tpeak')"))
GEN = '%s/_gen_tpeak.py' % sys.argv[1]
JS = open(path, encoding='utf-8').read().split('\n')
gmap = {}; cur = None
for i, l in enumerate(open(GEN).read().split('\n'), 1):
    if l.startswith('def '): cur = None
    mm = re.match(r'# @(\d+)$', l.strip())
    if mm: cur = int(mm.group(1))
    gmap[i] = cur
bc = collections.Counter(); ON = [False]; W = {}
def lt(frame, ev, arg):
    if ev == 'line': bc[gmap.get(frame.f_lineno)] += 1
    return lt
def gt(frame, ev, arg):
    return lt if (ON[0] and frame.f_code.co_filename.endswith('_gen_tpeak.py')) else None
_sb = m.sec_block; BL = []
def sb():
    if ON[0] and bc: BL.append((sum(bc.values()), dict(bc)))
    bc.clear(); _sb()
m.sec_block = sb
def measure(label, t=0.6, each=None):
    BL.clear(); bc.clear(); ON[0] = True; sys.settrace(gt)
    for k in range(int(round(t * SR / BLK))):
        if each: each(k)
        step(1)
    sys.settrace(None); ON[0] = False
    tots = [b[0] for b in BL]; avg = sum(tots) / len(tots); mx = max(BL, key=lambda b: b[0])
    print('\n=== %s : moyenne %.0f / bloc, pire %.0f (x%.1f)' % (label, avg, mx[0], mx[0] / avg))
    top = collections.Counter(mx[1]).most_common(6)
    for ln, c in top: print('  %7d  L%-5s %s' % (c, ln, (JS[ln - 1].strip() if ln else '?')[:100]))
def par(pid, v):
    bb = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[bb + 181] = v; GM[bb + 180] = pid
step(2); cmd(1); secs(1.5); cmd(1); secs(0.3)
measure('LECTURE')
par(4, 7); step(2); secs(0.3); measure('PITCH +7 tenu')
measure('PITCH tourne (1 changement / 2 blocs)', 0.6, lambda k: par(4, 7 + (k % 20) * 0.3) if k % 2 == 0 else None)
par(4, 0); step(2); secs(0.3)
cmd(6); secs(0.6); measure('SLICER')
measure('SLICER + pitch qui tourne', 0.6, lambda k: par(4, (k % 20) * 0.3) if k % 2 == 0 else None)
