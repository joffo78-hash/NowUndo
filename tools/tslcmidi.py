"""Slicer sur une boucle MIDI (1er dec.) : Auto = slices sur les debuts des notes, pitch du pas ajoute aux notes, decay qui coupe les notes.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tslcmidi.py . v327.jsfx"""
import sys
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, 'tslcmidi')").replace("x = 0.2 * math.sin", "x = 0.0 * math.sin"))   # boucle MIDI : audio muet
GM[6011] = 1; GM[129901] = 1
step(1); secs(0.1)
cmd(1); t_rec = now()
T = [0.2, 0.7, 1.1, 1.5]; NT = [60, 62, 64, 65]
last = 0.0
for t, n in zip(T, NT):
    secs(t - last); note(n, 0.25); last = t + 0.25 + 2 * BLK / SR
secs(2.0 - last)
cmd(1)
if m.v_state == 3: cmd(1)
b = int(m.f_mx_sl0(m.f_mx_ci())); nn = int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())])
starts = [m.M[b + k * 4] for k in range(nn)]
print('boucle %.3f s, debuts des notes' % (m.v_length / SR), [round(s / SR, 3) for s in starts])
cmd(6); secs(1.0)
tm = [m.M[int(m.v_trans_mem) + k] for k in range(int(m.v_trans_count))]
print('slices', [round(x / SR, 3) for x in tm], 'source', m.v_slicer_src, 'auto', m.v_src_auto, 'pic audio', round(m.v_ana_max_peak, 4))
chk(len(tm) == 4 and all(abs(a - s) < 2 for a, s in zip(tm, starts)), 'Auto sur boucle MIDI : slices = debuts des notes')
OUT.clear(); t0 = now(); secs(m.v_length / SR * 2)
on = [(round(t - t0, 3), d1) for (t, st, d1, d2, *_r) in OUT if (st & 240) == 144 and d2 > 0]
print('notes jouees en Slicer :', on[:10])
chk(len(on) >= 4 and set(d for _, d in on) <= set(NT), 'Slicer : les notes jouees sont celles de la boucle (%d)' % len(on))
# pitch du pas : +5 partout
for k in range(64): m.M[int(m.v_slice_pitch_mem) + k] = 5.0
secs(m.v_length / SR + 0.1)
OUT.clear(); secs(m.v_length / SR)
on = [d1 for (t, st, d1, d2, *_r) in OUT if (st & 240) == 144 and d2 > 0]
print('avec pitch +5 par pas :', on[:8])
chk(len(on) >= 4 and set(on) <= set(n + 5 for n in NT), 'pitch du pas ajoute aux notes (+5)')
for k in range(64): m.M[int(m.v_slice_pitch_mem) + k] = 0.0
# decay 20 ms : les notes (0,25 s) sont coupees avec la slice
bb = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
GM[bb + 181] = 20; GM[bb + 180] = 16; step(1)
secs(m.v_length / SR)
OUT.clear(); t0 = now(); secs(m.v_length / SR * 2)
ev = [(t, (st & 240) == 144 and d2 > 0, d1) for (t, st, d1, d2, *_r) in OUT if (st & 240) in (128, 144)]
durs = []
for i, (t, isoff, d) in enumerate(ev):
    if isoff:
        nx = [u for (u, o, e) in ev[i + 1:] if not o and e == d]
        if nx: durs.append(round(nx[0] - t, 3))
print('durees avec decay 20 ms :', durs[:8])
chk(durs and max(durs) < 0.045, 'decay 20 ms : notes coupees avec la slice (max %.3f s)' % (max(durs) if durs else -1))
GM[bb + 181] = 2000; GM[bb + 180] = 16; step(1); secs(m.v_length / SR)
OUT.clear(); secs(m.v_length / SR * 2)
ev = [(t, (st & 240) == 144 and d2 > 0, d1) for (t, st, d1, d2, *_r) in OUT if (st & 240) in (128, 144)]
durs = []
for i, (t, isoff, d) in enumerate(ev):
    if isoff:
        nx = [u for (u, o, e) in ev[i + 1:] if not o and e == d]
        if nx: durs.append(round(nx[0] - t, 3))
print('durees decay infini :', durs[:8])
chk(durs and min(durs) > 0.1, 'decay infini : la note sonne jusqu au pas suivant (min %.3f s)' % (min(durs) if durs else -1))
print('%d OK, %d echecs' % tuple(ok))
