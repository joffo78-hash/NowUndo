"""Pitch modulé par REAPER : calé sur le Scaler. cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tpitchscale.py . v327.jsfx"""
import sys, math, re
sys.path.insert(0, '.')
import bench
from bench import *
path = sys.argv[2]; bench.HERE = sys.argv[1]
A = load(path, 'psA'); GM = A.GM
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
            A.v_spl0 = 0.0; A.v_spl1 = 0.0; A.sec_sample()
        N[0] = n0 + BLK
fails = 0
def ck(c, m):
    global fails
    print(('OK   ' if c else 'ECHEC') + ' ' + m)
    if not c: fails += 1
step(3)
A.v_pitch_m = 1.4; step(2); ck(abs(A.v_pitch - 1.4) < 1e-6, 'Free : le pitch module reste tel quel (%.3f)' % A.v_pitch)
A.v_pitch_scale = 4.0; A.v_pitch = 0.0; step(2)
for want_in, want_out in ((1.4, 2.0), (3.2, 4.0), (-0.9, -1.0), (5.4, 5.0)):
    A.v_pitch_m = want_in; step(1); ck(abs(A.v_pitch - want_out) < 1e-6, 'Majeure : REAPER pose %.1f -> pitch %.1f (attendu %.1f)' % (want_in, A.v_pitch, want_out))
# un pitch ABSOLU pose par un rush n'est pas recale
b = 1000 + int(A.v_inst_idx) * 600 + (int(A.v_active_part) - 1) * 200
GM[b + 181] = 1.0; GM[b + 180] = 69; step(2)
print('pitch apres rush absolu 1.0 (hors gamme : 1 n est pas dans Majeure ?) :', A.v_pitch)
print('TOUT OK' if fails == 0 else '%d echec(s)' % fails)
