"""Quantize des notes MIDI (1er dec., commande 47) : notes jouees en retard / en avance, grille 1/16, force 100 / 50 %, fins, undo.
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tqnotes.py . v327.jsfx"""
import sys
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, 'tqnotes')"))
GM[6011] = 1; GM[129901] = 1
step(1); secs(0.1)
m.v_loop_beats = 4.0
cmd(1)
secs(0.23); note(60, 0.2); secs(0.06); note(64, 0.13); secs(1.4 - 0.23 - 0.2 - 0.06 - 0.13 - 2 * BLK / SR)
cmd(1)
if m.v_state == 3: cmd(1)
L = m.v_length; bl = m.f_loop_beat_len(); g = bl / 4
def notes():
    b = int(m.f_mx_sl0(m.f_mx_ci())); n = int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())])
    return [(m.M[b + k * 4], m.M[b + k * 4 + 1], int(m.M[b + k * 4 + 2]) & 127) for k in range(n)]
n0 = notes(); print('boucle %.3f s, temps %.3f s, grille 1/16 = %.4f s' % (L / SR, bl / SR, g / SR))
print('avant :', [(round(s / g, 3), round(l / g, 3), k) for s, l, k in n0])
h0 = m.v_history_count
cmd(47, 1 + 3 * 1000 + 100); step(2)
n1 = notes(); print('1/16 100 % :', [(round(s / g, 3), round(l / g, 3), k) for s, l, k in n1])
chk(all(abs(s / g - round(s / g)) < 1e-6 for s, l, k in n1), 'debuts sur la grille 1/16')
chk(all(abs(a[1] - b[1]) < 1e-6 for a, b in zip(n0, n1)), 'longueurs gardees (debuts seulement)')
chk(m.v_history_count == h0 + 1, 'une couche de plus')
cmd(14); step(2)
chk([round(s) for s, l, k in notes()] == [round(s) for s, l, k in n0], 'undo : notes d\'avant')
cmd(47, 1 + 3 * 1000 + 50); step(2)
n2 = notes()
chk(all(abs(b[0] - (a[0] + 0.5 * (round(a[0] / g) * g - a[0]))) < 1 for a, b in zip(n0, n2)), 'force 50 % : a mi-chemin')
cmd(14); step(2)
cmd(47, 1 + 3 * 1000 + 200 + 100); step(2)
n3 = notes(); print('fins :', [(round(s / g, 3), round((s + l) / g, 3), k) for s, l, k in n3])
chk(all(abs(((s + l) / g) - round((s + l) / g)) < 1e-6 for s, l, k in n3), 'fins sur la grille')
# rejeu : la note C tombe sur la grille
OUT.clear(); t0 = now(); secs(L / SR + 0.05)
chk(len([1 for (t, st, d1, d2, *_r) in OUT if (st & 240) == 144 and d2 > 0]) >= 2, 'rejeu apres quantize')
# pendant un overdub : fait au retour en lecture
cmd(14); step(2); cmd(1); step(2); chk(m.v_state == 3, 'overdub'); cmd(47, 0); step(2)
chk(m.v_qn_pend > 0, 'pendant l\'overdub : en attente'); cmd(1); step(3)
chk(m.v_qn_pend == 0 and all(abs(s / g - round(s / g)) < 1e-6 for s, l, k in notes()), 'fin de l\'overdub : quantize fait (defaut 1/16)')
print('%d OK, %d echecs' % tuple(ok))
