"""1re note mangee au REC MIDI (1er dec.) + velocite = Out Vol.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tmidirec.py . v327.jsfx"""
import sys
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, 'tmidirec')"))
def notes():
    b = int(m.v_mx_base) + int(m.f_mx_ci()) * int(m.v_mx_sz); n = int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())])
    return [(round(m.M[b + k * 4] / SR, 3), round(m.M[b + k * 4 + 1] / SR, 3), int(m.M[b + k * 4 + 2]) & 127, int(m.M[b + k * 4 + 3]) & 127) for k in range(n)]
def rec_pressed(t_press):   # REC venu du Launchpad avec l'heure de l'appui (gmem 950 / 951)
    b = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200
    GM[950] = T0 + t_press; GM[951] = b + 48; GM[b + 49] = 0; GM[b + 48] = 1; step(1)
GM[6011] = 1; GM[129901] = 1
step(2); secs(0.1)
# cas 1 : note jouee 10 ms avant l'appui, appui, le REC n'arrive au looper que 40 ms plus tard
t_note = now(); step(1, [(0, 144, 60, 100)]); secs(0.01); t_press = now(); secs(0.04)
rec_pressed(t_press); secs(0.2); step(1, [(0, 128, 60, 0)])
secs(0.3); step(1, [(0, 144, 64, 90)]); secs(0.2); step(1, [(0, 128, 64, 0)]); secs(0.3)
cmd(1)
if m.v_state == 3: cmd(1)
nn = notes(); print('cas 1 (note 10 ms avant l appui, REC 40 ms apres) :', nn)
chk(any(d == 60 for _, _, d, _ in nn), '1re note (jouee juste avant l appui) gardee')
c = [x for x in nn if x[2] == 60]
chk(c and c[0][0] < 0.005, 'posee au debut de la boucle (%s)' % (c and c[0][0]))
chk(c and abs(c[0][1] - 0.25) < 0.02, 'duree depuis l appui (%s)' % (c and c[0][1]))
# cas 2 : clear, appui, note 20 ms apres l'appui mais AVANT que le REC n'arrive (40 ms)
cmd(2); secs(0.1)
t_press = now(); secs(0.02); t_n = now() - t_press; step(1, [(0, 144, 62, 100)]); secs(0.02)
rec_pressed(t_press); secs(0.2); step(1, [(0, 128, 62, 0)]); secs(0.5); cmd(1)
if m.v_state == 3: cmd(1)
nn = notes(); print('cas 2 (note 20 ms apres l appui, avant l arrivee du REC) :', nn)
d = [x for x in nn if x[2] == 62]
chk(d and abs(d[0][0] - t_n) < 0.004, 'note a sa place (%s / %.3f)' % (d and d[0][0], t_n))
# cas 3 : vieille note (300 ms avant) relachee : pas dans la boucle
cmd(2); secs(0.1)
step(1, [(0, 144, 50, 100)]); secs(0.05); step(1, [(0, 128, 50, 0)]); secs(0.3)
rec_pressed(now()); secs(0.5); step(1, [(0, 144, 55, 100)]); secs(0.1); step(1, [(0, 128, 55, 0)]); secs(0.3); cmd(1)
if m.v_state == 3: cmd(1)
nn = notes(); print('cas 3 :', nn)
chk(not any(x[2] == 50 for x in nn) and any(x[2] == 55 for x in nn), 'note jouee 300 ms avant : pas gardee')
# velocite = Out Vol
L = m.v_length / SR
def vels(ov):
    bb = 1000 + int(m.v_inst_idx) * 600 + (int(m.v_active_part) - 1) * 200; GM[bb + 181] = ov; GM[bb + 180] = 22; step(2)
    OUT.clear(); secs(L + 0.05)
    return [d2 for (t, st, d1, d2, *_r) in OUT if (st & 240) == 144 and d2 > 0 and d1 == 55]
v1 = vels(1.0); v5 = vels(0.5); v0 = vels(0.0); v2 = vels(2.0)
print('velocites Out Vol 1 / 0,5 / 0 / 2 :', v1, v5, v0, v2)
chk(v1 and v1[0] == 100 and v5 and v5[0] == 50 and not v0 and v2 and v2[0] == 127, 'velocite = note x Out Vol (0 = pas de note, plafond 127)')
print('%d OK, %d echecs' % (ok[0], ok[1]))
