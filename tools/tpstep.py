"""Scaler + clavier MIDI en lecture + selection (V3.27, 23 nov.).
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tscale.py . v327.jsfx"""
import sys, math, re, importlib.util
sys.path.insert(0, sys.argv[1])
import bench, eel2py
from bench import SR, BLK
path = sys.argv[2]
# midirecv simule : file d'evenements en 13 900 000 (status / d1 / d2)
MQ = 13900000
pat = [("mem_budget = 120000000;", "mem_budget = 12000000;"), ("qa_m = 127900000;", "qa_m = 13950000;"), ("cl_mem = 120000500;", "cl_mem = 11700000;"),
       ("frz_l = 120100000; frz_max = 3600000;", "frz_l = 11800000; frz_max = 1000000;"),
       ("while (midirecv(mo_off, mo_m1, mo_m2, mo_m3)) (",
        "while (mq_i < mq_n ? ( mo_off = 0; mo_m1 = %d[mq_i * 3]; mo_m2 = %d[mq_i * 3 + 1]; mo_m3 = %d[mq_i * 3 + 2]; mq_i += 1; 1; ) : 0) (" % (MQ, MQ, MQ))]
code, al = eel2py.translate(path, patches=pat)
fn = '%s/_gen_tpstep.py' % sys.argv[1]; open(fn, 'w').write(code)
spec = importlib.util.spec_from_file_location('gen_tpstep', fn); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
A = m; GM = m.GM; M = m.M
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
T0 = 100.0; m._clock[0] = T0
m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
N = [0]
def step(k=1, ev=()):
    for j in range(k):
        n0 = N[0]; m._clock[0] = T0 + n0 / SR
        if j == 0 and ev:
            for q, (a, b, c) in enumerate(ev): M[MQ + q * 3] = a; M[MQ + q * 3 + 1] = b; M[MQ + q * 3 + 2] = c
            m.v_mq_n = float(len(ev)); m.v_mq_i = 0.0
        else: m.v_mq_n = 0.0; m.v_mq_i = 0.0
        m.sec_block()
        for i in range(BLK):
            n = n0 + i; m._clock[0] = T0 + n / SR
            x = 0.3 * math.sin(2 * math.pi * 220 * n / SR); m.v_spl0 = x; m.v_spl1 = x; m.sec_sample()
        N[0] = n0 + BLK
def cmd(c):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 48] = c; step(2)
def par(i, v):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 181] = v; GM[b + 180] = i; step(2)
def on(n): return (144, n, 100)
def off(n): return (128, n, 0)

def cmda(c, a):
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[b + 49] = a; GM[b + 48] = c; step(2)
fails = 0
def chk(l, got, want):
    global fails
    ok = abs(got - want) < 1e-6
    if not ok: fails += 1
    print('OK  ' if ok else 'FAUX', l, got, '(attendu %s)' % want)
cmd(1); step(int(2.0 * SR / BLK)); cmd(1); step(4)
m.v_pitch_scale = 0.0; m.v_pitch = 0.0
cmda(54, 1); chk('Free : pas suivant = +12', m.v_pitch, 12.0)
cmda(54, 1); chk('Free : encore = +24', m.v_pitch, 24.0)
cmda(54, -1); cmda(54, -1); cmda(54, -1); chk('Free : 3 pas precedents = -12', m.v_pitch, -12.0)
m.v_pitch_scale = 4.0; m.v_pitch = 0.0   # majeure : 0 2 4 5 7 9 11
cmda(54, 1); chk('Majeure : 0 -> 2', m.v_pitch, 2.0)
cmda(54, 1); cmda(54, 1); chk('Majeure : 2 -> 4 -> 5', m.v_pitch, 5.0)
cmda(54, -1); cmda(54, -1); cmda(54, -1); chk('Majeure : 5 -> 4 -> 2 -> 0', m.v_pitch, 0.0)
cmda(54, -1); chk('Majeure : 0 -> -1', m.v_pitch, -1.0)
m.v_pitch_scale = 9.0; m.v_pitch = 0.0
cmda(54, 1); chk('Octave : 0 -> 12', m.v_pitch, 12.0)
m.v_pitch_scale = 2.0; m.v_pitch = 0.0
cmda(54, 1); chk('Par ton : 0 -> 2', m.v_pitch, 2.0)
m.v_speed = 1.0
cmda(55, 1); chk('speed 1 -> 2', m.v_speed, 2.0)
cmda(55, 1); chk('speed 2 -> 4', m.v_speed, 4.0)
cmda(55, 1); chk('speed 4 reste 4', m.v_speed, 4.0)
cmda(55, -1); cmda(55, -1); cmda(55, -1); chk('speed 4 -> 2 -> 1 -> 0.5', m.v_speed, 0.5)
cmda(55, -1); chk('speed 0.5 -> 0.25', m.v_speed, 0.25)
cmda(55, -1); chk('speed 0.25 reste 0.25', m.v_speed, 0.25)
m.v_speed = 1.3
cmda(55, 1); chk('speed 1.3 -> 2', m.v_speed, 2.0)
m.v_speed = 1.3
cmda(55, -1); chk('speed 1.3 -> 1', m.v_speed, 1.0)
print('TOUT OK' if fails == 0 else '%d ECHEC(S)' % fails)
