"""Auto-Replace avec une entree qui oscille autour du seuil : compte les sauts (clics) ecrits dans la boucle et entendus en sortie.
Usage : cd tools && python3 tarclick.py . fichier.jsfx [pitch]"""
import sys, math, re
sys.path.insert(0, sys.argv[1])
import bench
from bench import *
path = sys.argv[2]; pitch = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0
A = load(path, 'arc' + str(abs(hash((path, pitch))))); bench.jsfx_path_of[A] = path
GM = A.GM; m = A
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
N = [0]; mode = ['loop']; out = []
def sig(n):
    t = n / SR
    if mode[0] == 'loop': return 0.3 * math.sin(2 * math.pi * 110 * t)
    if mode[0] == 'near': return (0.15 + 0.08 * math.sin(2 * math.pi * 3 * t)) * math.sin(2 * math.pi * 330 * t)
    return 0.0
def step(k=1):
    for _ in range(k):
        n0 = N[0]; A._clock[0] = n0 / SR; m.sec_block()
        for i in range(BLK):
            n = n0 + i; A._clock[0] = n / SR; x = sig(n)
            m.v_spl0 = x; m.v_spl1 = x; m.sec_sample(); out.append(m.v_spl0)
        N[0] = n0 + BLK
b = 1000 + int(m.v_inst_idx) * 600
def cmd(c): GM[b + 48] = c
def secs(t): return int(t * SR / BLK)
cmd(1); step(secs(1.0)); cmd(1); step(4); mode[0] = 'none'; step(secs(0.2))
if pitch: m.v_pitch = pitch; m.sec_slider(); step(secs(0.5))
mode[0] = 'near'; s0 = len(out); cmd(10); step(secs(3.0)); cmd(10); mode[0] = 'none'; step(secs(1.0))
seg = out[s0:]
d2 = [abs(seg[k+1] - 2*seg[k] + seg[k-1]) for k in range(1, len(seg)-1)]
L = int(m.v_length); base = int(m.v_left_buf); buf = [A.M[base + k] for k in range(L)]
b2 = [abs(buf[(k+1) % L] - 2*buf[k] + buf[k-1]) for k in range(L)]
print(path, "pitch", pitch, "| sortie : sauts > 0.02 :", sum(1 for v in d2 if v > 0.02), "max %.3f" % max(d2), "| boucle : sauts > 0.02 :", sum(1 for v in b2 if v > 0.02), "max %.3f" % max(b2))
