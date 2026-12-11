"""1er dec. : la meme note recue deux fois (deux taps) = une seule note de la bonne longueur.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tmididup.py . v327.jsfx"""
import sys
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, 'tmididup')"))
GM[6011] = 1; GM[129901] = 1
step(1); secs(0.1)
cmd(1)
secs(0.2)
step(1, [(0, 144, 60, 100), (3, 144, 60, 100)]); secs(0.3); step(1, [(0, 128, 60, 0), (3, 128, 60, 0)])
secs(0.1); note(64, 0.2)
secs(1.4 - 0.2 - 0.3 - 0.1 - 0.2 - 4 * BLK / SR)
cmd(1)
if m.v_state == 3: cmd(1)
b = int(m.f_mx_sl0(m.f_mx_ci())); n = int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())])
ns = [(m.M[b + k * 4], m.M[b + k * 4 + 1], int(m.M[b + k * 4 + 2]) & 127) for k in range(n)]
print([(round(s), round(l), k) for s, l, k in ns])
c60 = [x for x in ns if x[2] == 60]
chk(len(c60) == 1, 'note doublee = une seule note')
chk(len(c60) == 1 and abs(c60[0][1] - 0.3 * SR) < 0.02 * SR, 'longueur gardee (0,3 s)')
chk(len([x for x in ns if x[2] == 64]) == 1, 'note simple inchangee')
print('%d OK, %d echecs' % tuple(ok))
