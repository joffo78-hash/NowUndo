"""In / Out modulables (sliders 76 / 77) : cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tio.py . v327.jsfx"""
import sys, math, re
sys.path.insert(0, '.')
import bench
from bench import *
path = sys.argv[2]; bench.HERE = sys.argv[1]
A = load(path, 'ioA'); GM = A.GM
A.v_srate = float(SR); A.v_samplesblock = float(BLK); A.v_tempo = 120.0; A.v_ts_num = 4.0; A.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(A, 'v_' + mm.group(1).lower(), float(mm.group(2)))
A._clock[0] = 100.0; A.v_manual_id = 1.0; A.sec_init(); A.sec_slider()
N = [0]
def step(k=1):
    for _ in range(k):
        n0 = N[0]; A._clock[0] = 100.0 + n0 / SR
        A.sec_block()
        for i in range(BLK):
            x = 0.2 * math.sin(2 * math.pi * 220 * (n0 + i) / SR)
            A.v_spl0 = x; A.v_spl1 = x; A.sec_sample()
        N[0] = n0 + BLK
b = 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
def cmd(c): GM[b + 48] = c
def secs(t): return int(t * SR / BLK)
def show(t): print('%-34s start %.3f  width %.3f  len %.0f | slider In %.2f Out %.2f | pub id %s cnt %s val %.2f' % (t, A.v_loop_start / A.v_length * 100 if A.v_length else -1, A.v_loop_width / A.v_length * 100 if A.v_length else -1, A.v_length, A.v_io_in_pct, A.v_io_out_pct, GM[112000+13], GM[112000+14], GM[112000+15]))
step(2); print('looper vide : In', A.v_io_in_pct, 'Out', A.v_io_out_pct)
cmd(1); step(secs(2.0)); cmd(1); step(6); show('boucle enregistree')
A.v_io_in_pct = 25.0; step(3); show('REAPER ecrit In = 25 %')
A.v_io_out_pct = 75.0; step(3); show('REAPER ecrit Out = 75 %')
GM[b + 162] = 0.9 * A.v_length; GM[b + 160] = 2; step(3); show('Twister : Out = 90 %')
GM[b + 161] = 0.1 * A.v_length; GM[b + 160] = 1; step(3); show('Twister : In = 10 %')
for v in (30, 35, 40, 45): A.v_io_in_pct = float(v); step(2); show('LFO simule In = %d' % v)
step(20); show('stable ensuite')
