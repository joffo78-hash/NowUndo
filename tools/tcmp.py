"""Compare la sortie de deux JSFX (1er dec. : allegement sync_eval / rd_tp = meme son). python3 tcmp.py . a.jsfx tagA > a.txt"""
import sys, math
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, sys.argv[3])"))
S = []
_ss = m.sec_sample
def ss():
    _ss(); S.append((m.v_spl0, m.v_spl1))
m.sec_sample = ss
def par(pid, v):
    bb = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[bb + 181] = v; GM[bb + 180] = pid
step(2); cmd(1); secs(1.5); cmd(1); secs(0.3)
par(4, 7); step(2); secs(0.4)
for k in range(60):
    if k % 2 == 0: par(4, 7 + (k % 20) * 0.3)
    step(1)
par(4, 0); step(2); secs(0.3); cmd(6); secs(0.5)
for k in range(80):
    if k % 2 == 0: par(4, (k % 20) * 0.3)
    step(1)
par(3, 1.5); step(2); secs(0.5)
for a, b in S: print('%.9f %.9f' % (a, b))
