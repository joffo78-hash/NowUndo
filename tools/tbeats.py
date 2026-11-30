"""Loop Beats (1er dec.) : Auto = tempo du projet si la boucle en contient un nombre entier de temps, sinon puissance de 2 ;
menu (valeurs proposees) ; param 72. cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tbeats.py . v327.jsfx"""
import sys, re
sys.path.insert(0, sys.argv[1])
from bench import SR, BLK, load
path = sys.argv[2] if len(sys.argv) > 2 else 'v327.jsfx'
m = load(path, 'tbeats'); GM = m.GM
m.v_srate = float(SR); m.v_samplesblock = float(BLK); m.v_tempo = 120.0; m.v_ts_num = 4.0; m.v_play_state = 0.0
for mm in re.finditer(r'^slider\d+:([A-Za-z_][A-Za-z_0-9]*)=([-\d.]+)', open(path, encoding='utf-8').read(), re.M):
    setattr(m, 'v_' + mm.group(1).lower(), float(mm.group(2)))
m._clock[0] = 100.0; m.v_manual_id = 1.0; m.sec_init(); m.sec_slider()
ok = [0, 0]
def chk(c, t): ok[0 if c else 1] += 1; print(('OK   ' if c else 'ECHEC') + ' ' + t)
def nb(sec, tempo):
    m.v_length = round(sec * SR); m.v_tempo = tempo; return int(m.f_auto_nb())
chk(nb(12 * 60 / 117, 117) == 12, '3 mesures a 117 BPM (tempo du projet 117) = 12 temps (%d)' % nb(12 * 60 / 117, 117))
chk(nb(480 * 0.5, 120) == 480, 'boucle de 4 min a 120 (projet 120) = 480 temps (%d)' % nb(480 * 0.5, 120))
chk(nb(8 * 60 / 90, 120) == 8, 'boucle de 8 temps a 90, projet a 120 : devinette = 8 (%d)' % nb(8 * 60 / 90, 120))
chk(nb(480 * 0.5, 97.3) == nb(480 * 0.5, 97.3) and nb(480 * 0.5, 97.3) in (256, 512), 'boucle de 4 min, projet a 97,3 sans rapport : devinette, au-dela de 256 possible (%d)' % nb(480 * 0.5, 97.3))
chk(nb(480 * 0.5 + 0.02, 120) == 480, 'joue au clic avec 20 ms d ecart sur 4 min : 480 (%d)' % nb(480 * 0.5 + 0.02, 120))
m.v_length = round(2.0 * SR)
vals = [v for v in range(1, 2049) if m.f_lb_nice(v) and m.f_lb_ok(v)]
print('menu boucle 2 s :', vals)
chk(vals == [2, 3, 4, 5, 6, 7, 8], 'menu 2 s = 2..8 temps (40..260 BPM)')
m.v_length = round(120.0 * SR)
vals = [v for v in range(1, 2049) if m.f_lb_nice(v) and m.f_lb_ok(v)]
print('menu boucle 2 min :', vals)
chk(vals[0] == 80 and vals[-1] == 512, 'menu 2 min : 80..512 temps')
b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
GM[b + 181] = 12; GM[b + 180] = 72; m.sec_block()
chk(m.v_loop_beats == 12, 'param 72 = 12 -> Loop Beats 12')
m.v_length = round(12 * 0.5 * SR); m.v_tempo = 77
chk(abs(m.f_loop_beat_len() - 0.5 * SR) < 1, 'Loop Beats 12 : un temps = longueur / 12')
GM[b + 181] = 0; GM[b + 180] = 72; m.sec_block(); chk(m.v_loop_beats == 0, 'param 72 = 0 -> Auto')
print('%d OK, %d echecs' % tuple(ok))
