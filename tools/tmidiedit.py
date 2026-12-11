"""Edition des notes dans l'editeur MIDI de REAPER (1er dec., commande 48, zone gmem 180000).
cd tools && cp ../NowUndo/NowUndo_V3.27.jsfx v327.jsfx && python3 tmidiedit.py . v327.jsfx"""
import sys
src = open('tmidi.py').read()
exec(src[:src.index("GM[6011] = 7")].replace("load(path, 'tmidi')", "load(path, 'tmidiedit')"))
GM[6011] = 1; GM[129901] = 1
step(1); secs(0.1)
cmd(1)
secs(0.2); note(60, 0.2); secs(0.1); note(64, 0.15); secs(1.4 - 0.2 - 0.2 - 0.1 - 0.15 - 2 * BLK / SR)
cmd(1)
if m.v_state == 3: cmd(1)
L = m.v_length
def notes():
    b = int(m.f_mx_sl0(m.f_mx_ci())); n = int(m.M[int(m.v_mx_n) + int(m.f_mx_ci())])
    return [tuple(m.M[b + k * 4 + j] for j in range(4)) for k in range(n)]
def pub(): return GM[112000 + 11]
n0 = notes(); print('notes :', [(round(s), round(l), int(k) & 127) for s, l, k, v in n0])
h0 = m.v_history_count
GM[180007] = 77; cmd(48, 1); step(1)
chk(GM[180000] == 77, 'accuse de l\'ouverture')
chk(m.v_history_count == h0 + 1, 'ouverture = une couche d\'historique de plus')
nz = int(GM[180002]); z = [tuple(GM[180016 + k * 4 + j] for j in range(4)) for k in range(nz)]
chk(nz == len(n0) and all(abs(a[0] - b[0]) < 1e-6 and a[2] == b[2] and a[3] == b[3] for a, b in zip(z, n0)), 'notes envoyees au script (cle et velocite completes)')
chk(GM[180003] == L and GM[180004] > 0 and GM[180005] == SR, 'longueur, temps, srate')
sig0 = GM[180006]; chk(pub() == sig0, 'signature publiee = accuse')
# le script : note 1 deplacee, note 2 supprimee, une note 67 ajoutee a 0,9 s
s1, l1, k1, v1 = z[0]
newn = [(s1 + 0.1 * SR, l1, k1, v1), (0.9 * SR, 0.1 * SR, (int(k1) & ~127) | 67, 100), (L + 0.05 * SR, 0.05 * SR, (int(k1) & ~127) | 72, 90)]
for k, nn in enumerate(newn):
    for j in range(4): GM[180016 + k * 4 + j] = nn[j]
GM[180002] = len(newn); GM[180007] = 78; cmd(48, 2); step(1)
chk(GM[180000] == 78, 'accuse de l\'envoi')
n1 = notes(); print('apres :', [(round(s), round(l), int(k) & 127) for s, l, k, v in n1])
chk(len(n1) == 3 and sorted(int(k) & 127 for s, l, k, v in n1) == [60, 67, 72], 'couche remplacee (60 deplacee, 64 supprimee, 67 / 72 ajoutees)')
chk(any((int(k) & 127) == 72 and abs(s - 0.05 * SR) < 1 for s, l, k, v in n1), 'note posee apres la fin = ramenee au debut')
chk(n1 == sorted(n1, key=lambda x: x[0]), 'notes triees')
sig1 = GM[180006]; chk(sig1 != sig0 and pub() == sig1, 'signature changee et publiee tout de suite')
chk(m.v_history_count == h0 + 1, 'envoi : pas de nouvelle couche')
OUT.clear(); secs(L / SR + 0.1)
played = sorted(set(d1 for (t, st, d1, d2, *_r) in OUT if (st & 240) == 144 and d2 > 0))
chk(played == [60, 67, 72], 'rejeu = notes editees ' + str(played))
secs(0.5); chk(pub() == sig1, 'signature stable en lecture')
cmd(14); step(20)
chk(sorted(int(k) & 127 for s, l, k, v in notes()) == [60, 64], 'undo du looper = notes d\'avant l\'edition')
step(20); chk(pub() != sig1, 'signature changee apres undo (le script recharge)')
GM[180007] = 79; cmd(48, 3); step(1)
chk(GM[180000] == 79 and int(GM[180002]) == 2 and pub() == GM[180006], 'renvoi des notes au script')
cmd(2); step(4); cmd(2); step(4)
GM[180007] = 80; cmd(48, 1); step(1)
chk(GM[180000] == 80 and GM[180002] == -1, 'looper vide : refuse')
print('%d OK, %d echecs' % tuple(ok))
