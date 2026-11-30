"""MIDI et audio joues au meme instant -> meme position dans la boucle ? (REC puis dub)"""
import sys, math, re
sys.path.insert(0, sys.argv[1])
import bench
from bench import SR, BLK, load
path = 'v327.jsfx'
m = load(path, 'tmidial'); GM = m.GM
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
T0 = 100.0; m._clock[0] = T0
m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
N = [0]; CLK = set()
def step(k=1, ev=(), click=False):
    for j in range(k):
        n0 = N[0]; m._clock[0] = T0 + n0 / SR
        if j == 0 and ev:
            for (o, a, b, c) in ev:
                cnt = int(GM[130000]); e = 130001 + (cnt & 511) * 6
                GM[e] = m._clock[0]; GM[e + 1] = o; GM[e + 2] = a; GM[e + 3] = b; GM[e + 4] = c; GM[e + 5] = 1; GM[130000] = cnt + 1
        m.sec_block()
        for i in range(BLK):
            x = 0.9 if (click and j == 0 and i == 100) else 0.0
            m.v_spl0 = x; m.v_spl1 = x; m.sec_sample()
        N[0] = n0 + BLK
def secs(t): step(int(round(t * SR / BLK)))
def cmd(c):
    b = 1000; GM[b + 48] = c; step(1)
def buf_peak():
    L = int(m.v_length); lb = int(m.v_left_buf)
    best = max(range(L), key=lambda i: abs(m.M[lb + i])); return best
GM[6011] = 1; GM[129901] = 1; secs(0.1); cmd(1); secs(0.4)   # IN1 routee vers L1, en mode MIDI
step(1, [(100, 144, 60, 100)], click=True); secs(0.1); step(1, [(0, 128, 60, 0)]); secs(0.8); cmd(1)
if m.v_state == 3: cmd(1)
pk = buf_peak(); nt = m.M[int(m.v_mx_base)]
print('REC : clic audio a %d, note a %d -> ecart %.2f ms (lat_samps %d)' % (pk, nt, (nt - pk) / SR * 1000, m.v_lat_samps))
